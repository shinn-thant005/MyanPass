from __future__ import annotations

import json
import re
from typing import List, Optional

import httpx

from app.config import settings
from app.schemas import QueryFilters, QueryParseResponse

_MM_FORM66_HH_REGEX = re.compile(r"([\u1000-\u109F]{2,6}\s*-\s*[0-9၀-၉]{4,10})")
_SLASH_HH_REGEX = re.compile(r"\b(\d{1,2}/[A-Za-z]{2,6}-[0-9၀-၉]{3,10})\b")
_HH_REGEX = re.compile(r"\b(?:HH[-\s]?)(\d{2,6})\b", re.IGNORECASE)
_HH_MM_REGEX = re.compile(r"အိမ်ထောင်စုအမှတ်\s*([0-9၀-၉]{2,6})")
_NRC_REGEX = re.compile(
    r"\b(\d{1,2}\s*/\s*[A-Za-z]{3,10}\s*\(\s*(?:Naing|Ei|Pye|Tha|N|E|P|T)\s*\)\s*\d{5,7})\b",
    re.IGNORECASE,
)
_UID_REGEX = re.compile(r"\b(UID[-\s]?[A-Za-z0-9]+|EID-MM-\d{4}-\d{4,8})\b", re.IGNORECASE)
_DEGREE_REGEX = re.compile(r"\b([1-3])\s*(?:-|°)?\s*(?:degree|deg|ဆင့်)\b", re.IGNORECASE)
_QUOTED_PROFESSION_REGEX = re.compile(
    r"(?:profession|occupation|job)\s*(?:is|=|:)?\s*['\"]([^'\"]+)['\"]",
    re.IGNORECASE,
)
_LIVING_IN_REGEX = re.compile(
    r"\b(?:living\s+in|lives\s+in|residing\s+in|current\s+city(?:\s+is|\s*[:=])?)\s+([A-Za-z][A-Za-z\s]{1,30}?)(?=\s+(?:for|in|with|from|and|of)\b|[.,?!]|$)",
    re.IGNORECASE,
)
_ORIGIN_REGEX = re.compile(
    r"\b(?:origin\s+city(?:\s+is|\s*[:=])?|hometown(?:\s+is|\s*[:=])?|originally\s+from|from)\s+([A-Za-z][A-Za-z\s]{1,30}?)(?=\s+(?:for|in|with|and|of)\b|[.,?!]|$)",
    re.IGNORECASE,
)

_KNOWN_PROFESSIONS = (
    "electrical engineer",
    "civil engineer",
    "software engineer",
    "school teacher",
    "teacher",
    "engineer",
    "nurse",
    "doctor",
    "housewife",
    "student",
    "merchant",
    "driver",
    "farmer",
    "clerk",
    "lawyer",
    "pharmacist",
)

_MM_DIGIT_TABLE = str.maketrans("၀၁၂၃၄၅၆၇၈၉", "0123456789")
_NRC_TOKEN_MAP = {
    "naing": "N",
    "ei": "E",
    "pye": "P",
    "tha": "T",
    "n": "N",
    "e": "E",
    "p": "P",
    "t": "T",
}


def _normalize_nrc(raw: str) -> str:
    compact = re.sub(r"\s+", "", raw)
    return re.sub(
        r"\((Naing|Ei|Pye|Tha|N|E|P|T)\)",
        lambda m: f"({_NRC_TOKEN_MAP[m.group(1).lower()]})",
        compact,
        flags=re.IGNORECASE,
    )

_SYSTEM_PROMPT = """You parse Myanmar household linkage queries (English, Myanmar, or mixed).
Return ONLY valid JSON with these exact keys:
{
  "action": "family_tree" | "attribute_hierarchy" | "origin_lookup" | "cross_check",
  "target_type": "household" | "nrc" | "uid" | null,
  "target_value": string | null,
  "degree": 1 | 2 | 3 | null,
  "display_fields": array of strings (e.g. ["profession"], ["city"], ["origin_city"], ["race"], ["nationality"], ["religion"]),
  "clarification_reason": string | null,
  "filters": {
    "profession": string | null,
    "current_city": string | null,
    "origin_city": string | null,
    "sex": "M" | "F" | null,
    "record_status": "ACTIVE" | "MOVED_OUT" | "DECEASED" | null
  } | null
}
Rules:
- If user mentions a Myanmar NRC number containing parentheses like 12/TaMaNa(N)142856, 9/MaHaMa(N)118342, or 12/TaMaNa(Naing)142856, ALWAYS set target_type="nrc" and keep the full NRC in target_value (do NOT classify NRCs as household).
- Preserve full Burmese Form 66/6 household serial numbers including township prefix and dash: if user mentions e.g. တမန-၀၁၄၈၂၅, မအမ-၀၁၂၃၀၄, ပမန-၀၀၈၇၁၁, တကက-၀၀၃၂၉၀, ပခန-၀၀၆၁၄၅, or မလမ-၀၀၉၈၂၃, set target_type="household" and keep the FULL serial in target_value (e.g. target_value="တမန-၀၁၄၈၂၅"). Do NOT strip the Burmese township prefix.
- For slash-format household serials like 12/TMN-004512, set target_type="household" and keep the FULL string in target_value (e.g. target_value="12/TMN-004512").
- For legacy HH-101 or အိမ်ထောင်စုအမှတ် ၁၀၁ (digits only with no township prefix), set target_type="household" and target_value="101".
- When user filters for a specific occupation (e.g. "teacher", "ဆရာမ", "engineer"), set filters.profession to the English lowercase keyword (e.g. "teacher") and include "profession" in display_fields.
- When user filters for a city (e.g. "living in Mandalay"), set filters.current_city="Mandalay" and include "city" in display_fields.
- When user filters for origin city (e.g. "from Taunggyi"), set filters.origin_city="Taunggyi" and include "origin_city" in display_fields.
- When user asks about ethnicity/race ("လူမျိုး", "race", "ethnicity"), include "race" in display_fields.
- When user asks about citizenship/nationality ("နိုင်ငံသား", "nationality", "citizenship"), include "nationality" in display_fields.
- When user asks about religion ("ဘာသာ", "religion", "faith"), include "religion" in display_fields.
- If user asks about deceased/alive/moved out members, set filters.record_status accordingly.
- If no attribute-value filter is requested, set "filters": null.
Do not include markdown fences or extra prose."""


def _extract_filters(text: str) -> Optional[QueryFilters]:
    lower = text.lower()
    profession: Optional[str] = None
    current_city: Optional[str] = None
    origin_city: Optional[str] = None
    sex: Optional[str] = None
    record_status: Optional[str] = None

    quoted = _QUOTED_PROFESSION_REGEX.search(text)
    if quoted:
        profession = quoted.group(1).strip().lower()
    else:
        for prof in _KNOWN_PROFESSIONS:
            if re.search(rf"\b{re.escape(prof)}s?\b", lower):
                profession = prof
                break
        if profession is None:
            if "ဆရာမ" in text or "ဆရာ" in text:
                profession = "teacher"
            elif "အင်ဂျင်နီယာ" in text:
                profession = "engineer"
            elif "သူနာပြု" in text:
                profession = "nurse"
            elif "ဆရာဝန်" in text:
                profession = "doctor"
            elif "ကျောင်းသား" in text or "ကျောင်းသူ" in text:
                profession = "student"

    living = _LIVING_IN_REGEX.search(text)
    if living:
        current_city = living.group(1).strip()

    origin = _ORIGIN_REGEX.search(text)
    if origin:
        candidate = origin.group(1).strip()
        if not candidate.lower().startswith("hh"):
            origin_city = candidate

    if re.search(r"\b(female|women|woman|daughters?|sisters?|wives|wife)\b", lower):
        sex = "F"
    elif re.search(r"\b(male|men|man|sons?|brothers?|husbands?|husband)\b", lower):
        sex = "M"

    if any(k in lower for k in ("deceased", "passed away", "dead")) or "ကွယ်လွန်" in text:
        record_status = "DECEASED"
    elif "moved out" in lower or "moved_out" in lower:
        record_status = "MOVED_OUT"
    elif re.search(r"\balive\b", lower):
        record_status = "ACTIVE"

    filters = QueryFilters(
        profession=profession,
        current_city=current_city,
        origin_city=origin_city,
        sex=sex,
        record_status=record_status,
    )
    return filters if filters.has_any() else None


def _regex_fallback(user_input: str) -> QueryParseResponse:
    text = user_input.strip()
    lower = text.lower()

    target_type: Optional[str] = None
    target_value: Optional[str] = None

    nrc_match = _NRC_REGEX.search(text)
    mm_form66_hh_match = _MM_FORM66_HH_REGEX.search(text)
    slash_hh_match = _SLASH_HH_REGEX.search(text)
    hh_match = _HH_REGEX.search(text)
    hh_mm_match = _HH_MM_REGEX.search(text)
    uid_match = _UID_REGEX.search(text)

    if nrc_match:
        target_type = "nrc"
        target_value = _normalize_nrc(nrc_match.group(1))
    elif mm_form66_hh_match:
        target_type = "household"
        target_value = re.sub(r"\s*-\s*", "-", mm_form66_hh_match.group(1))
    elif slash_hh_match:
        target_type = "household"
        target_value = slash_hh_match.group(1).translate(_MM_DIGIT_TABLE).upper()
    elif hh_match:
        target_type = "household"
        target_value = hh_match.group(1)
    elif hh_mm_match:
        target_type = "household"
        target_value = hh_mm_match.group(1).translate(_MM_DIGIT_TABLE)
    elif uid_match:
        target_type = "uid"
        target_value = uid_match.group(1).upper()

    degree: Optional[int] = None
    deg_match = _DEGREE_REGEX.search(text)
    if deg_match:
        degree = int(deg_match.group(1))
    elif "၂-ဆင့်" in text or "2-degree" in lower:
        degree = 2
    elif "၁-ဆင့်" in text or "1-degree" in lower:
        degree = 1
    elif "၃-ဆင့်" in text or "3-degree" in lower:
        degree = 3

    filters = _extract_filters(text)

    display_fields: List[str] = []
    if (filters and filters.profession) or any(
        k in lower for k in ("profession", "occupation", "job")
    ) or "အလုပ်အကိုင်" in text:
        display_fields.append("profession")
    elif any(k in lower for k in ("race", "ethnicity", "ethnic")) or "လူမျိုး" in text:
        display_fields.append("race")
    elif any(k in lower for k in ("nationality", "citizenship")) or "နိုင်ငံသား" in text:
        display_fields.append("nationality")
    elif any(k in lower for k in ("religion", "faith")) or "ဘာသာ" in text:
        display_fields.append("religion")
    elif (filters and filters.origin_city) or any(
        k in lower for k in ("origin", "hometown")
    ) or "မူလ" in text or "ဇာတိ" in text:
        display_fields.append("origin_city")
    elif (filters and filters.current_city) or re.search(
        r"\b(?:city|town|location|living)\b", lower
    ) or "မြို့" in text:
        display_fields.append("city")

    if "cross-check" in lower or "verify" in lower or "ကွဲလွဲ" in text:
        action = "cross_check"
    elif display_fields:
        action = "attribute_hierarchy"
    else:
        action = "family_tree"

    clarification_reason = None
    if target_value is None:
        clarification_reason = (
            "Please include a household serial (e.g. HH-101) or NRC number."
        )

    return QueryParseResponse(
        action=action,
        target_type=target_type,
        target_value=target_value,
        degree=degree,
        display_fields=display_fields,
        clarification_reason=clarification_reason,
        filters=filters,
    )


def _strip_json_fences(raw: str) -> str:
    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    return cleaned.strip()


async def parse_query(user_input: str) -> QueryParseResponse:
    """
    Main NL query parser seam matching the teammate's FastAPI contract.

    # TODO: drop in teammate's hybrid parser here
    # Call the teammate's existing parse_query(user_input) directly once copied into ai-service/.
    """
    payload = {
        "model": settings.ollama_text_model,
        "stream": False,
        "think": False,
        "format": "json",
        "messages": [
            {"role": "system", "content": _SYSTEM_PROMPT},
            {"role": "user", "content": user_input},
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
            validated = QueryParseResponse.model_validate(parsed)
            # Guardrail: if target_value matches a Myanmar NRC, force target_type="nrc"
            # even if the LLM misclassified it as "household".
            if validated.target_value:
                nrc_target = _NRC_REGEX.search(validated.target_value)
                if nrc_target:
                    validated.target_type = "nrc"
                    validated.target_value = _normalize_nrc(nrc_target.group(1))
            # Guardrail: if the LLM stripped a Burmese Form 66/6 prefix (returning
            # digits-only or blank target_value), restore the full serial from input.
            mm_match = _MM_FORM66_HH_REGEX.search(user_input)
            if mm_match and validated.target_type in (None, "household"):
                tv = (validated.target_value or "").strip()
                if not tv or re.fullmatch(r"[0-9၀-၉]+", tv):
                    validated.target_type = "household"
                    validated.target_value = re.sub(r"\s*-\s*", "-", mm_match.group(1))
                    validated.clarification_reason = None
            # Clean empty filters object to None for consistent downstream handling.
            if validated.filters is not None and not validated.filters.has_any():
                validated.filters = None
            return validated
    except Exception:
        if settings.allow_mock_fallback:
            return _regex_fallback(user_input)
        raise
