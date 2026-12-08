from contextlib import asynccontextmanager
from zoneinfo import ZoneInfo

import httpx
import yaml
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.orm import sessionmaker

from .config import API_CONTRACT, Settings
from .database import build_engine
from .errors import register_error_handlers
from .models import Base
from .routers import auth, curriculum, glossary, health, mistakes, profile, quizzes, tts, tutor
from .security import load_signing_key
from .seed import import_seed


def create_app(settings: Settings | None = None, *, llm_transport: httpx.AsyncBaseTransport | None = None) -> FastAPI:
    settings = settings if settings is not None else Settings()
    contract = yaml.safe_load(API_CONTRACT.read_text(encoding="utf-8"))

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        engine = build_engine(settings.database_url)
        try:
            with engine.connect().execution_options(sqlite_immediate=True) as connection, connection.begin():
                Base.metadata.create_all(connection)
                import_seed(connection)
                app.state.signing_key = load_signing_key(connection, settings.jwt_secret.get_secret_value())
            app.state.sessions = sessionmaker(bind=engine, expire_on_commit=False)
            async with httpx.AsyncClient(
                timeout=httpx.Timeout(settings.llm_timeout_seconds, connect=10.0),
                transport=llm_transport,
            ) as llm_client:
                app.state.llm_client = llm_client
                yield
        finally:
            engine.dispose()

    app = FastAPI(title=contract["info"]["title"], version=contract["info"]["version"], lifespan=lifespan)
    app.openapi = lambda: contract
    app.state.settings = settings
    app.state.learning_timezone = ZoneInfo(settings.learning_timezone)
    app.add_middleware(
        CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"]
    )
    register_error_handlers(app)
    for router in (health, auth, profile, curriculum, quizzes, glossary, mistakes, tutor, tts):
        app.include_router(router.router, prefix="/api/v1")
    return app


app = create_app()
