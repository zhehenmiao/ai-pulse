from fastapi import APIRouter, Request
from sqlalchemy import select

from ..schemas import HealthResponse
from ..security import Db

router = APIRouter(tags=["Health"])


@router.get("/health")
def health(request: Request, db: Db) -> HealthResponse:
    db.execute(select(1))
    settings = request.app.state.settings
    return HealthResponse(
        tutor_mode="live" if settings.tutor_live else "fallback",
        llm_model=settings.llm_model if settings.tutor_live else None,
        version=request.app.version,
    )
