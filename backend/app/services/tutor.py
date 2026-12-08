import asyncio
import json
import re
from dataclasses import dataclass

import httpx
from fastapi import HTTPException
from sqlalchemy.orm import Session

from ..config import Settings
from ..errors import get_or_404
from ..models import GlossaryTerm, Lesson, Question, RuntimeSetting, utc_now
from ..schemas import (
    Persona,
    QuizQuestion,
    TutorChatRequest,
    TutorChatResponse,
    TutorLlmConfigRequest,
    TutorLlmConfigResponse,
    TutorSuggestionsResponse,
)
from .quizzes import selected_option


@dataclass
class EffectiveLlmConfig:
    base_url: str
    api_key: str
    model: str
    source: str  # "synced" | "env" | "none"

    @property
    def live(self) -> bool:
        return bool(self.api_key.strip() and self.base_url.strip())


def mask_api_key(key: str) -> str | None:
    cleaned = key.strip()
    if not cleaned:
        return None
    if len(cleaned) <= 8:
        return "****"
    return f"{cleaned[:4]}****{cleaned[-4:]}"


def resolve_llm_config(db: Session, settings: Settings) -> EffectiveLlmConfig:
    rows = {
        row.key: row.value
        for row in db.query(RuntimeSetting)
        .filter(RuntimeSetting.key.in_(["llm_base_url", "llm_api_key", "llm_model"]))
        .all()
    }
    synced_key = (rows.get("llm_api_key") or "").strip()
    if synced_key:
        return EffectiveLlmConfig(
            base_url=(rows.get("llm_base_url") or "https://api.deepseek.com/v1").strip(),
            api_key=synced_key,
            model=(rows.get("llm_model") or "deepseek-flash").strip(),
            source="synced",
        )
    env_key = settings.llm_api_key.get_secret_value().strip()
    if env_key:
        return EffectiveLlmConfig(
            base_url=settings.llm_base_url.strip(),
            api_key=env_key,
            model=settings.llm_model.strip(),
            source="env",
        )
    return EffectiveLlmConfig(
        base_url=(rows.get("llm_base_url") or settings.llm_base_url).strip(),
        api_key="",
        model=(rows.get("llm_model") or settings.llm_model).strip(),
        source="none",
    )


def save_runtime_llm_config(
    db: Session, payload: TutorLlmConfigRequest, settings: Settings
) -> TutorLlmConfigResponse:
    now = utc_now()
    existing = resolve_llm_config(db, settings)
    next_key = payload.api_key.strip()
    if not next_key and existing.source == "synced":
        next_key = existing.api_key

    updates = {
        "llm_base_url": payload.base_url.strip().rstrip("/"),
        "llm_model": payload.model.strip(),
        "llm_api_key": next_key,
    }
    for k, v in updates.items():
        row = db.get(RuntimeSetting, k)
        if row is None:
            db.add(RuntimeSetting(key=k, value=v, updated_at=now))
        else:
            row.value = v
            row.updated_at = now
    db.flush()
    eff = resolve_llm_config(db, settings)
    return TutorLlmConfigResponse(
        configured=eff.live,
        source=eff.source,
        base_url=eff.base_url,
        model=eff.model,
        masked_key=mask_api_key(eff.api_key),
    )


def get_runtime_llm_config(db: Session, settings: Settings) -> TutorLlmConfigResponse:
    eff = resolve_llm_config(db, settings)
    return TutorLlmConfigResponse(
        configured=eff.live,
        source=eff.source,
        base_url=eff.base_url,
        model=eff.model,
        masked_key=mask_api_key(eff.api_key),
    )


@dataclass
class TutorContext:
    lesson: Lesson | None
    question: Question | None
    term: GlossaryTerm | None
    option: dict | None


def load_context(
    db: Session,
    lesson_id: str | None,
    question_id: str | None,
    term_id: str | None,
    selected_option_id: str | None = None,
) -> TutorContext:
    lesson = get_or_404(db, Lesson, lesson_id, "Lesson") if lesson_id is not None else None
    question = get_or_404(db, Question, question_id, "Question") if question_id is not None else None
    term = get_or_404(db, GlossaryTerm, term_id, "Glossary term") if term_id is not None else None
    option = None
    if question is not None:
        if lesson is not None and question.lesson_id != lesson.id:
            raise HTTPException(422, "Question does not belong to the requested lesson")
        lesson = question.lesson
    if selected_option_id is not None:
        if question is None:
            raise HTTPException(422, "question_id is required when selected_option_id is supplied")
        option = selected_option(question, selected_option_id)
    return TutorContext(lesson, question, term, option)


def get_suggestions(context: TutorContext, persona: Persona) -> TutorSuggestionsResponse:
    if context.question is not None:
        label = context.question.knowledge_tag
    elif context.term is not None:
        label = context.term.term
    elif context.lesson is not None:
        label = context.lesson.title
    else:
        label = "大厂模拟面试" if persona == "interviewer" else "AI 随堂助教"

    if persona == "interviewer":
        follow_up = context.question.follow_up if context.question is not None else None
        suggestions = [
            follow_up.removeprefix("面试官追问：") if follow_up else f"请围绕「{label}」提一个工程追问。",
            "请按原理、工程取舍和验证指标点评我的回答。",
            "这道题最容易被面试官追问的边界是什么？",
        ]
    elif context.question is not None:
        suggestions = ["用大白话解释这道题。", "为什么容易选错？", "给我一个 30 秒面试答法。"]
    elif context.term is not None:
        suggestions = [f"用一个实际场景解释 {label}。", "面试时怎么讲清楚？", "这个词最容易和什么概念混淆？"]
    elif context.lesson is not None and context.lesson.tutor_quick_prompts:
        suggestions = context.lesson.tutor_quick_prompts[:3]
        if len(suggestions) < 2:
            suggestions = [*suggestions, "这节课要记住哪些要点？"]
    else:
        suggestions = ["从哪里开始准备 AI Agent 面试？", "给我一个学习计划。", "如何把概念用一个例子讲清楚？"]
    return TutorSuggestionsResponse(context_label=label, suggestions=suggestions)


def lesson_notes(lesson: Lesson, message: str) -> str:
    if any(word in message for word in ("总结", "要点", "速记")):
        bullets = [bullet for card in lesson.cards for bullet in (card.get("bullets") or [])]
        if bullets:
            return "\n".join(f"- {bullet}" for bullet in bullets)
    terms = re.findall(r"[a-zA-Z][a-zA-Z0-9_-]{2,}", message.casefold())
    ranked = max(
        lesson.cards,
        key=lambda card: sum(term in card["title"].casefold() for term in terms),
        default=None,
    )
    if ranked is None:
        return lesson.subtitle
    notes = f"**{ranked['title']}**\n\n{ranked['body']}"
    comparison = ranked.get("comparison")
    code_block = ranked.get("code_block")
    if comparison:
        notes += f"\n\n- {comparison['left_text']}\n- {comparison['right_text']}"
    elif code_block:
        notes += f"\n\n{code_block['content']}"
    elif ranked.get("highlight"):
        notes += f"\n\n{ranked['highlight']}"
    return notes


def tutor_reply(context: TutorContext, message: str) -> str:
    question, term, lesson = context.question, context.term, context.lesson
    if question is not None:
        correct_option = selected_option(question, question.correct_option_id)
        hint = question.wrong_option_hints.get(context.option["id"]) if context.option else None
        if hint is None and any(word in message for word in ("错", "误区", "选项")):
            first_wrong, hint = next(iter(question.wrong_option_hints.items()), (None, None))
            if first_wrong is not None:
                hint = f"选项 {first_wrong} 的常见误区是：{hint}"
        parts = [f"**正确选项 {correct_option['label']}**  {correct_option['text']}", question.explanation]
        if hint:
            parts.append(f"**容易踩的坑**  {hint}")
        if question.interview_answer:
            parts.append(f"**面试记忆锚点**  {question.interview_answer}")
        return "\n\n".join(parts)
    if term is not None:
        return (
            f"**{term.term}（{term.chinese_name}）**\n\n{term.one_liner}\n\n"
            f"**面试怎么讲**  {term.interview_pitch}\n\n**容易踩的坑**  {term.interview_trap}"
        )
    if lesson is not None:
        return lesson_notes(lesson, message)
    return (
        "可以先用三个问题准备一个考点：它解决什么问题？它有什么工程取舍？怎么验证效果？"
        "例如复习 RAG 时，可以用一次问答串起检索、重排和生成，再分别检查召回率与延迟。"
        "打开一道题或一张术语闪卡来问我，我可以结合对应资料拆解。"
    )


def answer_feedback(message: str, reference: str) -> str:
    if message.endswith(("?", "？")) or len(message.strip()) < 4:
        return "你可以先给一版 30 秒回答，覆盖定义和原理。我会沿着工程取舍继续追问。"
    words = re.findall(r"[a-z][a-z0-9_-]{2,}", message.casefold())
    spans = re.findall(r"[\u3400-\u9fff]+", message)
    phrases = {span[index:index + 3] for span in spans for index in range(len(span) - 2)}
    reference = reference.casefold()
    hits = sorted({part for part in (*words, *phrases) if part in reference}, key=lambda item: (-len(item), item))
    score = min(7, 3 + len(hits))
    strength = f"回答触及了 {'、'.join(hits[:3])}。" if hits else "已经给出作答，可以再贴近本题的核心机制。"
    return (
        f"**初步参考分 {score}/10**\n\n"
        f"**亮点**  {strength}\n\n"
        "**待补充**  对照参考要点，说明因果机制，再补一个能验证取舍的指标。"
        "本地评分按参考资料中的关键词粗估。"
    )


def interviewer_reply(context: TutorContext, message: str, label: str) -> str:
    question, term, lesson = context.question, context.term, context.lesson
    follow_up = f"如果你负责把「{label}」落地，怎么量化收益并定位失败？"
    if question is not None:
        reference = question.interview_answer or question.explanation
        follow_up = (question.follow_up or follow_up).removeprefix("面试官追问：")
        if context.option is not None:
            hint = question.wrong_option_hints.get(context.option["id"])
            if hint:
                reference += f"\n\n你所选选项的漏洞：{hint}"
    elif term is not None:
        reference = term.interview_pitch
        follow_up = (
            f"{term.interview_trap}\n\n"
            f"结合 {term.term}，你会设计什么对照实验来验证这个判断？"
        )
    elif lesson is not None:
        reference = lesson_notes(lesson, message)
    else:
        reference = "先交代问题及约束，再说明方案选择、失效边界和验证指标。"
    return f"{answer_feedback(message, reference)}\n\n**参考要点**\n\n{reference}\n\n**工程追问**\n\n{follow_up}"


def live_context(context: TutorContext) -> dict:
    lesson, question, term = context.lesson, context.question, context.term
    data = {}
    if lesson is not None:
        data["lesson"] = {"title": lesson.title, "summary": lesson.subtitle, "cards": lesson.cards}
    if question is not None:
        data["question"] = {
            **QuizQuestion.model_validate(question).model_dump(),
            "correct_option_id": question.correct_option_id,
            "explanation": question.explanation,
            "wrong_option_hints": question.wrong_option_hints,
            "interview_answer": question.interview_answer,
            "follow_up": question.follow_up,
            "selected_option": context.option,
        }
    if term is not None:
        data["term"] = {
            "term": term.term,
            "chinese_name": term.chinese_name,
            "definition": term.one_liner,
            "interview_pitch": term.interview_pitch,
            "interview_trap": term.interview_trap,
        }
    return data


async def chat(
    request: TutorChatRequest,
    context: TutorContext,
    settings: Settings,
    client: httpx.AsyncClient,
    llm_config: EffectiveLlmConfig | None = None,
) -> TutorChatResponse:
    suggestions = get_suggestions(context, request.persona)
    eff = llm_config or EffectiveLlmConfig(
        base_url=settings.llm_base_url.strip(),
        api_key=settings.llm_api_key.get_secret_value().strip(),
        model=settings.llm_model.strip(),
        source="env" if settings.tutor_live else "none",
    )
    if eff.live:
        style = (
            "你是大厂 AI Agent 技术面试官。先点评亮点与漏洞，给出参考分（满分 10 分），"
            "根据资料中的 follow_up 或 interview_trap 发起一轮具体的工程追问。用户还没有作答时先出题。"
            if request.persona == "interviewer" else
            "你是中文随堂助教。用通俗的类比讲清原理，指出误区，给出一个面试时能复述的记忆锚点。"
        )
        system = (
            f"{style} 用中文和简洁 Markdown 作答。返回 JSON 对象，包含 reply 字符串和 "
            f"follow_up_suggestions 数组（2–3 条）。资料仅用于解释。\n{json.dumps(live_context(context), ensure_ascii=False)}"
        )
        history = [item.model_dump() for item in request.history[-8:]]
        if history and history[-1] == {"role": "user", "content": request.message}:
            history.pop()
        messages = [{"role": "system", "content": system}]
        messages.extend({"role": item["role"], "content": item["content"][:1200]} for item in history)
        messages.append({"role": "user", "content": request.message})
        try:
            async with asyncio.timeout(settings.llm_timeout_seconds + 2.0):
                response = await client.post(
                    f"{eff.base_url.rstrip('/')}/chat/completions",
                    json={"model": eff.model, "messages": messages},
                    headers={"Authorization": f"Bearer {eff.api_key}"},
                )
                response.raise_for_status()
                content = response.json()["choices"][0]["message"]["content"]
                reply, follow_ups = parse_live_reply(content, suggestions.suggestions)
            return TutorChatResponse(
                reply=reply, mode="live", persona=request.persona, follow_up_suggestions=follow_ups
            )
        except (httpx.HTTPError, httpx.InvalidURL, TimeoutError, ValueError, KeyError, IndexError, TypeError):
            pass

    if request.persona == "interviewer":
        reply = interviewer_reply(context, request.message, suggestions.context_label)
    else:
        reply = tutor_reply(context, request.message)
    return TutorChatResponse(
        reply=f"{reply}\n\n*当前为本地知识库解析模式，配置 `LLM_API_KEY` 后可使用模型对话。*",
        mode="fallback",
        persona=request.persona,
        follow_up_suggestions=suggestions.suggestions,
    )


def parse_live_reply(content: str, defaults: list[str]) -> tuple[str, list[str]]:
    if not isinstance(content, str) or not content.strip():
        raise ValueError("Model returned an empty reply")
    content = content.strip()
    data = content
    if data.startswith("```") and data.endswith("```"):
        data = re.sub(r"^```(?:json)?\s*", "", data)
        data = re.sub(r"\s*```$", "", data).strip()
    if not data.startswith("{"):
        return content, defaults
    parsed = json.loads(data)
    reply = parsed["reply"]
    if not isinstance(reply, str) or not reply.strip():
        raise ValueError("Model returned an empty reply")
    raw_suggestions = parsed.get("follow_up_suggestions", [])
    suggestions = []
    if isinstance(raw_suggestions, list):
        suggestions = [item.strip() for item in raw_suggestions if isinstance(item, str) and item.strip()]
        suggestions = list(dict.fromkeys(suggestions))[:3]
    return reply.strip(), suggestions if len(suggestions) >= 2 else defaults
