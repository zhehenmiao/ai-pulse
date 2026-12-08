from datetime import datetime, timezone
from typing import Annotated, Literal

from pydantic import AfterValidator, BaseModel, ConfigDict, EmailStr, Field

Frequency = Literal["必考", "高频", "加分"]
Persona = Literal["tutor", "interviewer"]
TutorMode = Literal["live", "fallback"]
LessonStatus = Literal["locked", "available", "reading_done", "completed"]


def assume_utc(value: datetime) -> datetime:
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


UtcDatetime = Annotated[datetime, AfterValidator(assume_utc)]


class APIModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class HealthResponse(APIModel):
    status: Literal["ok"] = "ok"
    database: Literal["connected"] = "connected"
    tutor_mode: TutorMode
    llm_model: str | None = None
    version: str


class UserProfile(APIModel):
    id: str
    nickname: str
    email: str | None = None
    is_guest: bool
    xp: int = Field(ge=0)
    streak_days: int = Field(ge=0)
    daily_goal_target: int = 2
    created_at: UtcDatetime


class AuthResponse(APIModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    user: UserProfile


class GuestAuthRequest(APIModel):
    device_id: str = ""
    nickname: str | None = None


class RegisterRequest(APIModel):
    email: EmailStr
    password: str = Field(min_length=6)
    nickname: str
    upgrade_guest_token: str | None = None


class LoginRequest(APIModel):
    email: EmailStr
    password: str


class TrackMastery(APIModel):
    track_id: str
    title: str
    completed_lessons: int
    total_lessons: int
    accuracy_rate: float = Field(ge=0, le=1)


class UserSummaryResponse(APIModel):
    user: UserProfile
    daily_goal_done: int
    daily_goal_target: int
    completed_lessons_count: int
    total_lessons_count: int
    total_questions_answered: int
    overall_accuracy: float
    unresolved_mistakes_count: int
    mastered_terms_count: int
    total_terms_count: int
    next_recommended_lesson_id: str | None
    track_mastery: list[TrackMastery]


class LessonInfo(APIModel):
    id: str
    track_id: str
    title: str
    subtitle: str
    estimated_minutes: int
    xp_reward: int
    question_count: int
    status: LessonStatus


class LessonSummary(LessonInfo):
    order: int
    best_score: int | None = None


class TrackItem(APIModel):
    id: str
    order: int
    title: str
    subtitle: str
    level: Literal["基础核心", "面试高频", "工程实战", "架构进阶"]
    role_focus: str
    accent_color: str
    icon: str
    completed_count: int
    total_count: int
    lessons: list[LessonSummary]


class TracksResponse(APIModel):
    tracks: list[TrackItem]


class CodeBlock(APIModel):
    label: str
    content: str


class Comparison(APIModel):
    left_title: str
    left_text: str
    right_title: str
    right_text: str


class LessonCard(APIModel):
    id: str
    type: Literal["concept", "comparison", "code_prompt", "takeaway"]
    badge: str
    title: str
    body: str
    highlight: str | None = None
    code_block: CodeBlock | None = None
    comparison: Comparison | None = None
    bullets: list[str] | None = None


class LessonDetailResponse(LessonInfo):
    track_title: str
    cards: list[LessonCard]
    tutor_quick_prompts: list[str]


class LessonCompleteResponse(APIModel):
    lesson_id: str
    status: Literal["reading_done", "completed"]
    xp_awarded: int
    total_xp: int
    streak_days: int


class QuizOption(APIModel):
    id: str
    label: str
    text: str


class QuizQuestion(APIModel):
    id: str
    lesson_id: str
    type: Literal["single_choice", "true_false", "scenario"]
    difficulty: Literal["基础", "进阶", "实战", "架构"]
    interview_freq: Frequency
    role_tag: str
    prompt: str
    context_snippet: str | None = None
    options: list[QuizOption]
    knowledge_tag: str
    related_terms: list[str] = Field(default_factory=list)


class QuizListResponse(APIModel):
    lesson_id: str
    lesson_title: str
    questions: list[QuizQuestion]


class QuizAnswerItem(APIModel):
    question_id: str
    selected_option_id: str


class QuizCheckRequest(QuizAnswerItem):
    pass


class QuizQuestionResult(APIModel):
    question_id: str
    selected_option_id: str
    correct_option_id: str
    is_correct: bool
    explanation: str
    wrong_hint: str | None = None
    interview_answer: str | None = None
    follow_up: str | None = None


class QuizSubmitRequest(APIModel):
    lesson_id: str | None = None
    mode: Literal["lesson", "daily_sprint", "mistake_review", "role_drill"]
    answers: list[QuizAnswerItem] = Field(min_length=1)


class QuizSubmitResponse(APIModel):
    correct_count: int
    total_count: int
    score_percent: int
    xp_awarded: int
    total_xp: int
    streak_days: int
    lesson_completed: bool
    results: list[QuizQuestionResult]


class GlossaryTerm(APIModel):
    id: str
    term: str
    chinese_name: str
    category: Literal["入门基石", "大模型原理", "训练与微调", "推理与部署", "RAG 与检索", "Agent 架构", "主流技术栈"]
    hot_level: Frequency
    one_liner: str
    interview_pitch: str
    interview_trap: str
    mastered: bool


class GlossaryResponse(APIModel):
    terms: list[GlossaryTerm]
    total_count: int
    mastered_count: int


class TermMasterResponse(APIModel):
    term_id: str
    mastered: bool
    mastered_count: int


class MistakeItem(APIModel):
    question: QuizQuestion
    lesson_title: str
    last_selected_option_id: str
    correct_option_id: str
    explanation: str
    interview_answer: str | None = None
    follow_up: str | None = None
    wrong_count: int
    updated_at: UtcDatetime


class MistakesResponse(APIModel):
    mistakes: list[MistakeItem]


class TutorHistoryMessage(APIModel):
    role: Literal["user", "assistant"]
    content: str


class TutorChatRequest(APIModel):
    lesson_id: str | None = None
    question_id: str | None = None
    term_id: str | None = None
    selected_option_id: str | None = None
    persona: Persona = "tutor"
    message: str = Field(min_length=1, max_length=1200)
    history: list[TutorHistoryMessage] = Field(default_factory=list)


class TutorChatResponse(APIModel):
    reply: str
    mode: TutorMode
    persona: Persona
    follow_up_suggestions: list[str]


class TutorSuggestionsResponse(APIModel):
    context_label: str
    suggestions: list[str]


class TutorLlmConfigRequest(APIModel):
    base_url: str = Field(default="https://api.deepseek.com/v1", min_length=1, max_length=300)
    api_key: str = Field(default="", max_length=300)
    model: str = Field(default="deepseek-flash", min_length=1, max_length=120)


class TutorLlmConfigResponse(APIModel):
    configured: bool
    source: Literal["synced", "env", "none"]
    base_url: str
    model: str
    masked_key: str | None = None


class TtsConfigRequest(APIModel):
    base_url: str = Field(default="https://api.breeze.blue/v1", min_length=1, max_length=300)
    api_key: str = Field(default="", max_length=300)
    model: str = Field(default="breeze-tts-2", min_length=1, max_length=120)
    voice: str = Field(default="alloy", min_length=1, max_length=160)
    speed: float = Field(default=1.0, ge=0.5, le=2.0)


class TtsConfigResponse(APIModel):
    configured: bool
    base_url: str
    model: str
    voice: str
    speed: float
    masked_key: str | None = None


class TtsSpeakRequest(APIModel):
    text: str = Field(min_length=1, max_length=2500)
    voice: str | None = Field(default=None, max_length=160)
    speed: float | None = Field(default=None, ge=0.5, le=2.0)
