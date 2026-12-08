from fastapi import APIRouter, Request
from sqlalchemy import select

from ..schemas import HealthResponse
from ..security import Db
from ..services.tutor import resolve_llm_config

router = APIRouter(tags=["Health"])


@router.get("/health")
def health(request: Request, db: Db) -> HealthResponse:
    db.execute(select(1))
    eff = resolve_llm_config(db, request.app.state.settings)
    return HealthResponse(
        tutor_mode="live" if eff.live else "fallback",
        llm_model=eff.model if eff.live else None,
        version=request.app.version,
    )
