import asyncio
import re

import httpx
from fastapi import APIRouter, HTTPException, Request, Response
from sqlalchemy.orm import Session

from ..models import RuntimeSetting, utc_now
from ..schemas import TtsConfigRequest, TtsConfigResponse, TtsSpeakRequest
from ..security import CurrentUser, Db, WritableUser, WriteDb
from ..services.tutor import mask_api_key

router = APIRouter(prefix="/tts", tags=["TTS"])

TTS_KEYS = ("tts_base_url", "tts_api_key", "tts_model", "tts_voice", "tts_speed")


def _load_tts_settings(db: Session) -> dict[str, str]:
    rows = {
        row.key: row.value
        for row in db.query(RuntimeSetting).filter(RuntimeSetting.key.in_(TTS_KEYS)).all()
    }
    return {
        "base_url": (rows.get("tts_base_url") or "https://api.breeze.blue/v1").strip().rstrip("/"),
        "api_key": (rows.get("tts_api_key") or "").strip(),
        "model": (rows.get("tts_model") or "breeze-tts-2").strip(),
        "voice": (rows.get("tts_voice") or "alloy").strip(),
        "speed": (rows.get("tts_speed") or "1.0").strip(),
    }


def _to_response(cfg: dict[str, str]) -> TtsConfigResponse:
    try:
        spd = float(cfg["speed"])
    except ValueError:
        spd = 1.0
    return TtsConfigResponse(
        configured=bool(cfg["api_key"]),
        base_url=cfg["base_url"],
        model=cfg["model"],
        voice=cfg["voice"],
        speed=max(0.5, min(2.0, spd)),
        masked_key=mask_api_key(cfg["api_key"]),
    )


def _clean_for_speech(text: str) -> str:
    cleaned = re.sub(r"```[\s\S]*?```", " ", text)
    cleaned = re.sub(r"`([^`]+)`", r"\1", cleaned)
    cleaned = re.sub(r"\*\*([^*]+)\*\*", r"\1", cleaned)
    cleaned = re.sub(r"\*([^*]+)\*", r"\1", cleaned)
    cleaned = re.sub(r"[#>*_~]+", " ", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip()
    return cleaned[:1500]


@router.get("/config")
def get_tts_config(db: Db, _user: CurrentUser) -> TtsConfigResponse:
    return _to_response(_load_tts_settings(db))


@router.put("/config")
def update_tts_config(
    payload: TtsConfigRequest,
    db: WriteDb,
    _user: WritableUser,
) -> TtsConfigResponse:
    now = utc_now()
    existing = _load_tts_settings(db)
    next_key = payload.api_key.strip() or existing["api_key"]
    updates = {
        "tts_base_url": payload.base_url.strip().rstrip("/"),
        "tts_api_key": next_key,
        "tts_model": payload.model.strip(),
        "tts_voice": payload.voice.strip(),
        "tts_speed": f"{payload.speed:.2f}",
    }
    for key, value in updates.items():
        row = db.get(RuntimeSetting, key)
        if row is None:
            db.add(RuntimeSetting(key=key, value=value, updated_at=now))
        else:
            row.value = value
            row.updated_at = now
    db.flush()
    return _to_response(_load_tts_settings(db))


@router.post("/speak")
async def speak_tts(
    request: Request,
    payload: TtsSpeakRequest,
    db: Db,
    _user: CurrentUser,
) -> Response:
    cfg = _load_tts_settings(db)
    db.close()

    if not cfg["api_key"]:
        raise HTTPException(400, "Server TTS API key is not configured yet")

    clean_text = _clean_for_speech(payload.text)
    if not clean_text:
        raise HTTPException(422, "Speech text is empty")

    voice = (payload.voice or cfg["voice"]).strip()
    try:
        speed = payload.speed if payload.speed is not None else float(cfg["speed"])
    except ValueError:
        speed = 1.0

    base = cfg["base_url"].rstrip("/")
    url = base if base.endswith("/audio/speech") else f"{base}/audio/speech"
    body = {
        "model": cfg["model"],
        "input": clean_text,
        "voice": voice,
        "response_format": "mp3",
        "speed": max(0.5, min(2.0, speed)),
    }
    headers = {
        "Authorization": f"Bearer {cfg['api_key']}",
        "Content-Type": "application/json",
    }

    try:
        async with asyncio.timeout(30.0):
            resp = await request.app.state.llm_client.post(url, json=body, headers=headers)
        if resp.status_code >= 400:
            detail = resp.text[:220]
            raise HTTPException(502, f"TTS upstream returned {resp.status_code}: {detail}")
        media = resp.headers.get("content-type", "audio/mpeg").split(";")[0].strip() or "audio/mpeg"
        return Response(content=resp.content, media_type=media)
    except HTTPException:
        raise
    except (httpx.HTTPError, TimeoutError) as exc:
        raise HTTPException(502, f"TTS upstream error: {exc}") from exc
