from typing import Annotated

from fastapi import APIRouter, Depends, Request

from ..schemas import (
    Persona,
    TutorChatRequest,
    TutorChatResponse,
    TutorLlmConfigRequest,
    TutorLlmConfigResponse,
    TutorSuggestionsResponse,
)
from ..security import CurrentUser, Db, WritableUser, WriteDb
from ..services.tutor import (
    EffectiveLlmConfig,
    TutorContext,
    chat,
    get_runtime_llm_config,
    get_suggestions,
    load_context,
    resolve_llm_config,
    save_runtime_llm_config,
)

router = APIRouter(prefix="/tutor", tags=["Tutor"])


@router.get("/suggestions")
def suggestions(
    db: Db,
    _user: CurrentUser,
    lesson_id: str | None = None,
    question_id: str | None = None,
    term_id: str | None = None,
    persona: Persona = "tutor",
) -> TutorSuggestionsResponse:
    return get_suggestions(load_context(db, lesson_id, question_id, term_id), persona)


@router.get("/llm-config")
def get_llm_config(request: Request, db: Db, _user: CurrentUser) -> TutorLlmConfigResponse:
    return get_runtime_llm_config(db, request.app.state.settings)


@router.put("/llm-config")
def update_llm_config(
    request: Request,
    payload: TutorLlmConfigRequest,
    db: WriteDb,
    _user: WritableUser,
) -> TutorLlmConfigResponse:
    return save_runtime_llm_config(db, payload, request.app.state.settings)


def prepare_chat(
    request: Request, payload: TutorChatRequest, db: Db, _user: CurrentUser
) -> tuple[TutorContext, EffectiveLlmConfig]:
    context = load_context(
        db, payload.lesson_id, payload.question_id, payload.term_id, payload.selected_option_id
    )
    llm_cfg = resolve_llm_config(db, request.app.state.settings)
    # Release the SQLite read transaction before making the external call.
    db.close()
    return context, llm_cfg


@router.post("/chat")
async def tutor_chat(
    request: Request,
    payload: TutorChatRequest,
    prepared: Annotated[tuple[TutorContext, EffectiveLlmConfig], Depends(prepare_chat)],
) -> TutorChatResponse:
    context, llm_cfg = prepared
    return await chat(
        payload,
        context,
        request.app.state.settings,
        request.app.state.llm_client,
        llm_config=llm_cfg,
    )
