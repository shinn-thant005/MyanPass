from __future__ import annotations

import base64
import io
import json
import re
from datetime import date
from typing import Tuple

import httpx
from PIL import Image

from app.config import settings
from app.schemas import (
    DocumentExtractionResponse,
    DocumentType,
    ExtractedHousehold,
    ExtractedMember,
)

_MAX_IMAGE_EDGE = 1600

_VISION_PROMPT = """Extract structured fields from this Myanmar identity document ({doc_type}).
It may be a Form 66/6 household registration sheet or a National Registration Card (NRC).
Return ONLY valid JSON with this exact shape:
{{
  "docType": "FORM_66_6" | "NRC",
  "household": {{
    "serialNumber": string | null,
    "thaKaSaBlock": string | null,
    "laWaSheetNo": string | null,
    "dateOfEntry": "YYYY-MM-DD" | null,
    "houseNo": string | null,
    "street": string | null,
    "ward": string | null,
    "town": string | null,
    "township": string | null,
    "stateDivision": string | null,
    "policeStation": string | null
  }},
  "members": [
    {{
      "fullNameEn": string | null,
      "fullNameMm": string | null,
      "sex": "M" | "F" | null,
      "dateOfBirth": "YYYY-MM-DD" | null,
      "nrcNumber": string | null,
      "occupation": string | null,
      "currentCity": string | null,
      "originCity": string | null,
      "relationshipToHead": string | null,
      "race": string | null,
      "religion": string | null,
      "nationality": string | null,
      "fatherNameRaw": string | null,
      "motherNameRaw": string | null,
      "uidNumber": string | null,
      "remark": string | null
    }}
  ],
  "rawSummary": string,
  "warnings": [string],
  "confidence": number
}}
Use null for unreadable fields. Do not invent values. Do not include markdown fences."""


def _resize_image_to_jpeg_base64(raw_bytes: bytes) -> Tuple[str, int, int]:
    """Safely decodes, converts to RGB, downscales large photos, and encodes as base64 JPEG."""
    with Image.open(io.BytesIO(raw_bytes)) as img:
        if img.mode not in ("RGB", "L"):
            img = img.convert("RGB")
        elif img.mode == "L":
            img = img.convert("RGB")
        img.thumbnail((_MAX_IMAGE_EDGE, _MAX_IMAGE_EDGE), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        img.save(buf, format="JPEG", quality=85)
        encoded = base64.b64encode(buf.getvalue()).decode("ascii")
        return encoded, img.width, img.height


def _strip_json_fences(raw: str) -> str:
    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    return cleaned.strip()


def build_degraded_mock_response(
    doc_type: DocumentType, file_name: str, reason: str
) -> DocumentExtractionResponse:
    effective_type: DocumentType = "FORM_66_6" if doc_type == "AUTO" else doc_type
    warnings = [
        reason,
        "Returned DEGRADED_MOCK draft — review every field carefully before saving.",
    ]
    if effective_type == "NRC":
        return DocumentExtractionResponse(
            docType="NRC",
            household=ExtractedHousehold(),
            members=[
                ExtractedMember(
                    fullNameEn="U Zaw Min Htike",
                    fullNameMm="ဦးဇော်မင်းထိုက်",
                    sex="M",
                    dateOfBirth="1984-06-11",
                    nrcNumber="9/MaYaMa(N)098412",
                    occupation="Civil Engineer",
                    currentCity="Mandalay",
                    originCity="Sagaing",
                    relationshipToHead="Member",
                    race="Bamar",
                    religion="Buddhist",
                    nationality="Myanmar",
                    fatherNameRaw="U Tun Lin",
                    remark=f"Mock NRC draft from {file_name}",
                )
            ],
            rawSummary=f"Simulated NRC extraction (DEGRADED_MOCK) for {file_name}",
            warnings=warnings,
            aiStatus="DEGRADED_MOCK",
            confidence=0.5,
        )

    return DocumentExtractionResponse(
        docType="FORM_66_6",
        household=ExtractedHousehold(
            serialNumber="HH-205",
            thaKaSaBlock="TKS-4B",
            laWaSheetNo="LW-019",
            dateOfEntry=date.today().isoformat(),
            houseNo="42",
            street="62nd Street",
            ward="Chanayethazan",
            town="Mandalay",
            township="Chanayethazan",
            stateDivision="Mandalay Region",
            policeStation="No. 8 Police Station",
        ),
        members=[
            ExtractedMember(
                fullNameEn="U Zaw Min Htike",
                fullNameMm="ဦးဇော်မင်းထိုက်",
                sex="M",
                dateOfBirth="1984-06-11",
                nrcNumber="9/MaYaMa(N)098412",
                occupation="Civil Engineer",
                currentCity="Mandalay",
                originCity="Sagaing",
                relationshipToHead="Head",
                race="Bamar",
                religion="Buddhist",
                nationality="Myanmar",
                fatherNameRaw="U Tun Lin",
                motherNameRaw="Daw Hlaing",
                remark=f"Mock extraction from {file_name}",
            ),
            ExtractedMember(
                fullNameEn="Daw Su Mon",
                fullNameMm="ဒေါ်စုမွန်",
                sex="F",
                dateOfBirth="1987-09-24",
                nrcNumber="9/MaYaMa(N)104218",
                occupation="School Teacher",
                currentCity="Mandalay",
                originCity="Mandalay",
                relationshipToHead="Wife",
                race="Bamar",
                religion="Buddhist",
                nationality="Myanmar",
                fatherNameRaw="U Myint Swe",
                motherNameRaw="Daw Aye",
            ),
        ],
        rawSummary=f"Simulated Form 66/6 extraction (DEGRADED_MOCK) for {file_name}",
        warnings=warnings,
        aiStatus="DEGRADED_MOCK",
        confidence=0.5,
    )


async def extract_document_with_ollama(
    raw_bytes: bytes, file_name: str, doc_type: DocumentType
) -> DocumentExtractionResponse:
    try:
        image_b64, width, height = _resize_image_to_jpeg_base64(raw_bytes)
    except Exception as exc:
        if settings.allow_mock_fallback:
            return build_degraded_mock_response(
                doc_type,
                file_name,
                f"Could not decode image with Pillow ({exc.__class__.__name__}).",
            )
        raise

    prompt = _VISION_PROMPT.format(doc_type=doc_type)
    payload = {
        "model": settings.ollama_vision_model,
        "stream": False,
        "format": "json",
        "messages": [
            {
                "role": "user",
                "content": prompt,
                "images": [image_b64],
            }
        ],
    }

    try:
        async with httpx.AsyncClient(timeout=settings.ollama_timeout_seconds) as client:
            resp = await client.post(
                f"{settings.ollama_base_url}/api/chat",
                json=payload,
            )
            resp.raise_for_status()
            data = resp.json()
            content = data.get("message", {}).get("content", "")
            parsed = json.loads(_strip_json_fences(content))
            validated = DocumentExtractionResponse.model_validate(parsed)
            validated.aiStatus = "FASTAPI_AI_CONNECTED"
            if not validated.rawSummary:
                validated.rawSummary = (
                    f"Extracted via {settings.ollama_vision_model} ({width}x{height}px)."
                )
            return validated
    except Exception as exc:
        if settings.allow_mock_fallback:
            return build_degraded_mock_response(
                doc_type,
                file_name,
                (
                    f"Ollama vision model '{settings.ollama_vision_model}' unavailable "
                    f"({exc.__class__.__name__})."
                ),
            )
        raise
