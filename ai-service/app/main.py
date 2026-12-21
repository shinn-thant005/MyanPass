from __future__ import annotations

from typing import List

import httpx
from fastapi import FastAPI, File, Form, HTTPException, UploadFile

from app.config import settings
from app.crosscheck import run_cross_check
from app.parser import parse_query
from app.schemas import (
    CrossCheckResponse,
    DocumentExtractionResponse,
    DocumentType,
    QueryParseResponse,
    QueryRequest,
)
from app.vision import extract_document_with_ollama

app = FastAPI(
    title="MyanPass Local AI Service",
    version="0.1.0",
    description="Stateless FastAPI wrapper over Ollama (qwen3:8b text + qwen2.5vl:7b vision).",
)


def _model_present(model_name: str, tags: List[str]) -> bool:
    target = model_name.strip().lower()
    base = target.split(":", 1)[0]
    for tag in tags:
        t = tag.strip().lower()
        if t == target or t.startswith(base + ":"):
            return True
    return False


@app.get("/health")
async def health() -> dict:
    available_models: List[str] = []
    ollama_reachable = False
    error_detail = None

    try:
        async with httpx.AsyncClient(timeout=4.0) as client:
            resp = await client.get(f"{settings.ollama_base_url}/api/tags")
            resp.raise_for_status()
            payload = resp.json()
            available_models = [
                m.get("name", "") for m in payload.get("models", []) if m.get("name")
            ]
            ollama_reachable = True
    except Exception as exc:
        error_detail = str(exc)

    text_ready = _model_present(settings.ollama_text_model, available_models)
    vision_ready = _model_present(settings.ollama_vision_model, available_models)
    overall = "ok" if (ollama_reachable and text_ready and vision_ready) else "degraded"

    return {
        "status": overall,
        "ollama_reachable": ollama_reachable,
        "ollama_base_url": settings.ollama_base_url,
        "text_model": settings.ollama_text_model,
        "text_model_ready": text_ready,
        "vision_model": settings.ollama_vision_model,
        "vision_model_ready": vision_ready,
        "available_models": available_models,
        "fallback_mode": settings.ai_fallback_mode,
        "error": error_detail,
    }


@app.post("/api/ai/query", response_model=QueryParseResponse)
async def ai_query(request: QueryRequest) -> QueryParseResponse:
    if not request.query.strip():
        raise HTTPException(status_code=400, detail="query must not be empty")
    return await parse_query(request.query)


@app.post("/ai/v1/cross-check", response_model=CrossCheckResponse)
async def ai_cross_check(subgraph: dict) -> CrossCheckResponse:
    return await run_cross_check(subgraph)


@app.post("/api/ai/extract-document", response_model=DocumentExtractionResponse)
async def extract_document(
    file: UploadFile = File(...),
    docType: DocumentType = Form("AUTO"),
) -> DocumentExtractionResponse:
    raw_bytes = await file.read()
    if not raw_bytes:
        raise HTTPException(status_code=400, detail="Uploaded image file is empty")
    file_name = file.filename or "document.jpg"
    return await extract_document_with_ollama(raw_bytes, file_name, docType)
