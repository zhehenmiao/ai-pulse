import json

import httpx
import pytest
from fastapi.testclient import TestClient
from pydantic import SecretStr

from app.main import create_app
from conftest import auth_headers

CHAT = "/api/v1/tutor/chat"
SUGGESTIONS = "/api/v1/tutor/suggestions"


def test_two_personas_use_seed_context_in_local_mode(client, headers, seed, assert_contract):
    question = seed["tracks"][0]["lessons"][0]["questions"][0]
    payload = {"question_id": question["id"], "selected_option_id": "A", "message": "请讲讲我选错的原因"}
    tutor = assert_contract(client.post(CHAT, headers=headers, json=payload), CHAT, "post")
    assert (tutor["persona"], tutor["mode"]) == ("tutor", "fallback")
    assert question["explanation"] in tutor["reply"]
    assert question["wrong_option_hints"]["A"] in tutor["reply"]
    assert "面试记忆锚点" in tutor["reply"]
    assert len(tutor["follow_up_suggestions"]) == 3

    interviewer = assert_contract(client.post(CHAT, headers=headers, json={
        **payload, "persona": "interviewer", "message": "高维点积方差增大可能引发梯度消失。",
    }), CHAT, "post")
    assert (interviewer["persona"], interviewer["mode"]) == ("interviewer", "fallback")
    assert question["interview_answer"] in interviewer["reply"]
    assert question["follow_up"].removeprefix("面试官追问：") in interviewer["reply"]
    assert "/10" in interviewer["reply"]
    assert "亮点" in interviewer["reply"]
    assert "待补充" in interviewer["reply"]


def test_tutor_suggestions_and_term_or_lesson_context(client, headers, seed, assert_contract):
    lesson = seed["tracks"][0]["lessons"][0]
    term = seed["glossary"][0]
    course = assert_contract(client.get(SUGGESTIONS, headers=headers, params={"lesson_id": lesson["id"]}), SUGGESTIONS)
    assert course["context_label"] == lesson["title"]
    assert course["suggestions"] == lesson["tutor_quick_prompts"]
    recap = assert_contract(client.post(CHAT, headers=headers, json={
        "lesson_id": lesson["id"], "message": "请总结要点",
    }), CHAT, "post")
    assert lesson["cards"][-1]["bullets"][0] in recap["reply"]
    term_options = assert_contract(client.get(SUGGESTIONS, headers=headers, params={
        "term_id": term["id"], "persona": "interviewer",
    }), SUGGESTIONS)
    assert term_options["context_label"] == term["term"]
    assert any(term["term"] in option for option in term_options["suggestions"])
    term_chat = assert_contract(client.post(CHAT, headers=headers, json={
        "term_id": term["id"], "persona": "interviewer", "message": "Transformer 建模依赖自注意力。",
    }), CHAT, "post")
    assert term["interview_pitch"] in term_chat["reply"]
    assert term["interview_trap"] in term_chat["reply"]
    generic = assert_contract(client.post(CHAT, headers=headers, json={"message": "从哪里开始？"}), CHAT, "post")
    assert generic["mode"] == "fallback"


@pytest.mark.parametrize(
    "fields,status",
    [
        ({"message": ""}, 422),
        ({"message": "中" * 1201}, 422),
        ({"term_id": "missing"}, 404),
        ({"question_id": "missing"}, 404),
        ({"lesson_id": "lesson-rope-norm-moe", "question_id": "q-tf-1"}, 422),
        ({"selected_option_id": "A"}, 422),
        ({"history": [{"role": "system", "content": "invalid"}]}, 422),
    ],
)
def test_tutor_validation(client, headers, assert_contract, fields, status):
    response = client.post(CHAT, headers=headers, json={"message": "解释一下", **fields})
    assert_contract(response, CHAT, "post", status)


def test_live_tutor_uses_openai_compatible_context_and_history(settings, seed, assert_contract):
    question = seed["tracks"][0]["lessons"][0]["questions"][0]
    message = "我的理解是高维点积必须缩放。"
    calls = []

    def provider(request):
        calls.append(request)
        assert str(request.url) == "https://provider.example/v1/chat/completions"
        assert request.headers["Authorization"] == "Bearer fake-api-key"
        payload = json.loads(request.content)
        assert payload["model"] == "test-model"
        system, earlier, current = payload["messages"]
        assert system["role"] == "system"
        for text in ("技术面试官", question["prompt"], question["explanation"], question["follow_up"], "selected_option"):
            assert text in system["content"]
        assert earlier == {"role": "assistant", "content": "请开始作答"}
        assert current == {"role": "user", "content": message}
        return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps({
            "reply": "参考得分 7/10。请继续讲训练稳定性。",
            "follow_up_suggestions": ["解释方差增长", "比较不同缩放"],
        }, ensure_ascii=False)}}]})

    settings.llm_api_key = SecretStr("fake-api-key")
    app = create_app(settings, llm_transport=httpx.MockTransport(provider))
    with TestClient(app) as client:
        headers = auth_headers(client.post("/api/v1/auth/guest").json()["access_token"])
        assert client.get("/api/v1/health").json()["tutor_mode"] == "live"
        assert client.get("/api/v1/health").json()["llm_model"] == "test-model"
        result = assert_contract(client.post(CHAT, headers=headers, json={
            "question_id": question["id"],
            "selected_option_id": "A",
            "term_id": "term-transformer",
            "persona": "interviewer",
            "message": message,
            "history": [{"role": "assistant", "content": "请开始作答"}, {"role": "user", "content": message}],
        }), CHAT, "post")
    assert len(calls) == 1
    assert result == {
        "reply": "参考得分 7/10。请继续讲训练稳定性。",
        "mode": "live",
        "persona": "interviewer",
        "follow_up_suggestions": ["解释方差增长", "比较不同缩放"],
    }


@pytest.mark.parametrize("failure", ["timeout", "status", "malformed", "empty_reply"])
def test_provider_failures_return_local_response(settings, assert_contract, failure):
    def provider(request):
        if failure == "timeout":
            raise httpx.ReadTimeout("timed out", request=request)
        if failure == "status":
            return httpx.Response(429)
        if failure == "malformed":
            return httpx.Response(200, text="invalid response")
        return httpx.Response(200, json={"choices": [{"message": {"content": ""}}]})

    settings.llm_api_key = SecretStr("fake-api-key")
    with TestClient(create_app(settings, llm_transport=httpx.MockTransport(provider))) as client:
        headers = auth_headers(client.post("/api/v1/auth/guest").json()["access_token"])
        result = assert_contract(client.post(CHAT, headers=headers, json={
            "term_id": "term-transformer", "message": "这是什么？",
        }), CHAT, "post")
    assert (result["mode"], result["persona"]) == ("fallback", "tutor")
    assert "Transformer" in result["reply"]



def test_tts_breezeblue_and_openai_protocols(settings):
    captured = []

    def provider(request):
        captured.append((str(request.url), dict(request.headers), json.loads(request.content)))
        return httpx.Response(200, content=b"ID3fake-mp3", headers={"content-type": "audio/mpeg"})

    app = create_app(settings, llm_transport=httpx.MockTransport(provider))
    with TestClient(app) as client:
        headers = auth_headers(client.post("/api/v1/auth/guest").json()["access_token"])

        # 1. BreezeBlue native protocol (POST /v1/text-to-speech/{voice} + xi-api-key + voice_settings)
        client.put("/api/v1/tts/config", headers=headers, json={
            "base_url": "https://api.breeze.blue/v1",
            "api_key": "brz_test_secret_1234",
            "model": "breeze-tts-2",
            "voice": "voc_8rsb3nhb7645",
            "speed": 1.25,
        }).raise_for_status()
        r1 = client.post("/api/v1/tts/speak", headers=headers, json={"text": "你好，老师"})
        assert r1.status_code == 200
        assert r1.content == b"ID3fake-mp3"

        # 2. OpenAI-compatible protocol (POST /v1/audio/speech + Authorization: Bearer)
        client.put("/api/v1/tts/config", headers=headers, json={
            "base_url": "https://api.siliconflow.cn/v1",
            "api_key": "sk_sf_test_5678",
            "model": "FunAudioLLM/CosyVoice2-0.5B",
            "voice": "FunAudioLLM/CosyVoice2-0.5B:anna",
            "speed": 1.0,
        }).raise_for_status()
        r2 = client.post("/api/v1/tts/speak", headers=headers, json={"text": "测试硅基流动"})
        assert r2.status_code == 200
        assert r2.content == b"ID3fake-mp3"

    url1, hdrs1, body1 = captured[0]
    assert url1 == "https://api.breeze.blue/v1/text-to-speech/voc_8rsb3nhb7645"
    assert hdrs1.get("xi-api-key") == "brz_test_secret_1234"
    assert "authorization" not in {k.lower() for k in hdrs1}
    assert body1 == {"text": "你好，老师", "model_id": "breeze-tts-2", "voice_settings": {"speed": 1.25}}

    url2, hdrs2, body2 = captured[1]
    assert url2 == "https://api.siliconflow.cn/v1/audio/speech"
    assert hdrs2.get("authorization") == "Bearer sk_sf_test_5678"
    assert body2["model"] == "FunAudioLLM/CosyVoice2-0.5B"
    assert body2["input"] == "测试硅基流动"
    assert body2["voice"] == "FunAudioLLM/CosyVoice2-0.5B:anna"
