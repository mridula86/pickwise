from pydantic_settings import BaseSettings
from pathlib import Path


class Settings(BaseSettings):
    groq_api_key: str = ""
    secret_key: str = "change-this-in-production-min-32-chars!!"
    algorithm: str = "HS256"
    access_token_expire_minutes: int = 480
    storage_dir: str = "./storage"
    chroma_dir: str = "./chroma_db"
    allowed_origins: str = "http://localhost:3000,http://localhost:8080"

    class Config:
        env_file = ".env"
        extra = "ignore"

    @property
    def origins_list(self) -> list[str]:
        return [o.strip() for o in self.allowed_origins.split(",")]


settings = Settings()

# Ensure storage directories exist
Path(settings.storage_dir).mkdir(parents=True, exist_ok=True)
Path(settings.chroma_dir).mkdir(parents=True, exist_ok=True)
