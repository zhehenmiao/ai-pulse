from pathlib import Path
from zoneinfo import ZoneInfo

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[1]
PROJECT_DIR = BACKEND_DIR.parent
API_CONTRACT = PROJECT_DIR / "contracts" / "openapi.yaml"
SEED_FILE = PROJECT_DIR / "content" / "curriculum.seed.json"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env", env_file_encoding="utf-8", extra="ignore"
    )

    database_url: str = f"sqlite:///{(BACKEND_DIR / 'data' / 'aipulse.db').as_posix()}"
    jwt_secret: SecretStr = SecretStr("")
    learning_timezone: str = "Asia/Shanghai"
    llm_base_url: str = "https://api.openai.com/v1"
    llm_api_key: SecretStr = SecretStr("")
    llm_model: str = "gpt-4o-mini"
    llm_timeout_seconds: float = 45.0

    @field_validator("learning_timezone")
    @classmethod
    def validate_timezone(cls, value: str) -> str:
        ZoneInfo(value)
        return value

    @property
    def tutor_live(self) -> bool:
        return bool(self.llm_api_key.get_secret_value().strip())
