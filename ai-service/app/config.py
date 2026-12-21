from __future__ import annotations

import os


class Settings:
    def __init__(self) -> None:
        self.ollama_base_url: str = os.getenv(
            "OLLAMA_BASE_URL", "http://host.docker.internal:11434"
        ).rstrip("/")
        self.ollama_text_model: str = os.getenv("OLLAMA_TEXT_MODEL", "qwen3:8b")
        self.ollama_vision_model: str = os.getenv("OLLAMA_VISION_MODEL", "qwen2.5vl:7b")
        self.ollama_timeout_seconds: float = float(
            os.getenv("OLLAMA_TIMEOUT_SECONDS", "120")
        )
        self.ai_fallback_mode: str = os.getenv("AI_FALLBACK_MODE", "mock").lower()

    @property
    def allow_mock_fallback(self) -> bool:
        return self.ai_fallback_mode == "mock"


settings = Settings()
