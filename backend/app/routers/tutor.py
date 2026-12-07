from typing import Annotated

from fastapi import APIRouter, Depends, Request

from ..schemas import Persona, TutorChatRequest, TutorChatResponse, TutorSuggestionsResponse
from ..security import CurrentUser, Db
from ..services.tutor import TutorContext, chat, get_suggestions, load_context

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


def prepare_chat(payload: TutorChatRequest, db: Db, _user: CurrentUser) -> TutorContext:
    context = load_context(db, payload.lesson_id, payload.question_id, payload.term_id, payload.selected_option_id)
    # Release the SQLite read transaction before making the external call.
    db.close()
    return context


@router.post("/chat")
async def tutor_chat(
    request: Request,
    payload: TutorChatRequest,
    context: Annotated[TutorContext, Depends(prepare_chat)],
) -> TutorChatResponse:
    return await chat(payload, context, request.app.state.settings, request.app.state.llm_client)
