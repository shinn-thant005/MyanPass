from __future__ import annotations

import json
import re
from datetime import date, timedelta
from typing import Any, Dict, List, Optional, Tuple

import httpx

from app.config import settings
from app.schemas import CrossCheckFinding, CrossCheckResponse

_HONORIFICS = {
    "u", "daw", "maung", "mg", "ko", "ma", "saya", "sayama",
    "salai", "mai", "nang", "sai", "ဦး", "ဒေါ်", "မောင်", "ကို", "မ",
}
_MIN_PARENT_AGE_GAP = 14

_SEVERITY_WEIGHT = {"LOW": 6, "MEDIUM": 12, "HIGH": 24, "CRITICAL": 32}
_SEVERITY_RANK = {"LOW": 1, "MEDIUM": 2, "HIGH": 3, "CRITICAL": 4}

_CROSS_CHECK_SYSTEM_PROMPT = """You are a Myanmar civil-registry verification assistant inspecting a Form 66/6 household subgraph.
Review the nodes and deterministic findings for:
- Burmese/English romanization or honorific variations
- Suspicious remarks or cross-household conflicts
- Concise actionable recommendations for township officers

Return ONLY valid JSON:
{
  "summary": "1-2 concise sentences summarizing risk and key anomalies",
  "extraFindings": [
    {
      "code": "LLM_NAME_OR_REMARK_CHECK",
      "severity": "LOW" | "MEDIUM" | "HIGH",
      "title": "short title",
      "description": "specific observation referencing names/HH serials",
      "affectedNodeIds": [1, 2],
      "fieldName": "fullNameMm" | "remark" | "fatherNameRaw" | null,
      "expectedValue": string | null,
      "actualValue": string | null,
      "recommendation": "clear action for officer"
    }
  ],
  "recommendationsByCode": {
    "HONORIFIC_VARIATION": "optional sharper recommendation"
  }
}
Do not invent fake IDs or markdown fences."""


def _norm_ws(value: Optional[str]) -> str:
    return re.sub(r"\s+", " ", (value or "").strip())


_BURMESE_PREFIXES = (
    "ဆရာမ", "ဆရာ", "မောင်", "စိုင်း", "နန်း", "ဦး", "ဒေါ်", "ကို", "စော", "နော်", "မ",
)


def _has_myanmar(text: str) -> bool:
    return any("\u1000" <= ch <= "\u109f" for ch in text)


def _extract_honorific(name: str) -> str:
    parts = name.split(" ")
    if len(parts) > 1 and parts[0].lower() in _HONORIFICS:
        return parts[0]
    if _has_myanmar(name):
        for prefix in _BURMESE_PREFIXES:
            if name.startswith(prefix) and len(name) > len(prefix) + 1:
                return prefix
    return ""


def _strip_honorific(name: str) -> str:
    parts = name.split(" ")
    if len(parts) > 1 and parts[0].lower() in _HONORIFICS:
        return " ".join(parts[1:]).lower()
    if _has_myanmar(name):
        for prefix in _BURMESE_PREFIXES:
            if name.startswith(prefix) and len(name) > len(prefix) + 1:
                return name[len(prefix):].strip()
    return name.lower()


def _levenshtein(a: str, b: str) -> int:
    s1, s2 = a.lower(), b.lower()
    dp = [[0] * (len(s2) + 1) for _ in range(len(s1) + 1)]
    for i in range(len(s1) + 1):
        dp[i][0] = i
    for j in range(len(s2) + 1):
        dp[0][j] = j
    for i in range(1, len(s1) + 1):
        for j in range(1, len(s2) + 1):
            cost = 0 if s1[i - 1] == s2[j - 1] else 1
            dp[i][j] = min(dp[i - 1][j] + 1, dp[i][j - 1] + 1, dp[i - 1][j - 1] + cost)
    return dp[len(s1)][len(s2)]


def _parse_date(raw: Any) -> Optional[date]:
    if not raw or not isinstance(raw, str):
        return None
    try:
        return date.fromisoformat(raw[:10])
    except ValueError:
        return None


def _year_gap(parent: Dict[str, Any], child: Dict[str, Any]) -> Optional[int]:
    p_dob = _parse_date(parent.get("dateOfBirth"))
    c_dob = _parse_date(child.get("dateOfBirth"))
    if p_dob and c_dob:
        years = c_dob.year - p_dob.year
        if (c_dob.month, c_dob.day) < (p_dob.month, p_dob.day):
            years -= 1
        return years
    p_yr = parent.get("dobYear")
    c_yr = child.get("dobYear")
    if isinstance(p_yr, int) and isinstance(c_yr, int):
        return c_yr - p_yr
    return None


def _safe_serial(node: Dict[str, Any]) -> str:
    serial = node.get("serialNumber")
    return serial if serial else f"HH#{node.get('householdId')}"


def _run_deterministic_checks(nodes: List[Dict[str, Any]]) -> List[CrossCheckFinding]:
    by_id: Dict[int, Dict[str, Any]] = {}
    for n in nodes:
        nid = n.get("id")
        if isinstance(nid, int):
            by_id[nid] = n

    findings: List[CrossCheckFinding] = []

    # 1. Parent name honorific/spelling drift & conflicts
    for child in nodes:
        cid = child.get("id")
        for id_key, raw_key, role in (
            ("fatherId", "fatherNameRaw", "father"),
            ("motherId", "motherNameRaw", "mother"),
        ):
            pid = child.get(id_key)
            raw_name = _norm_ws(child.get(raw_key))
            parent = by_id.get(pid) if isinstance(pid, int) else None
            if not parent or not raw_name:
                continue
            use_mm = _has_myanmar(raw_name) and bool(_norm_ws(parent.get("fullNameMm")))
            linked_name = _norm_ws(parent.get("fullNameMm") if use_mm else parent.get("fullNameEn"))
            child_display = _norm_ws(child.get("fullNameMm")) if (use_mm and child.get("fullNameMm")) else child.get("fullNameEn")
            if not linked_name or raw_name.lower() == linked_name.lower():
                continue

            rec_core = _strip_honorific(raw_name)
            link_core = _strip_honorific(linked_name)
            dist = _levenshtein(rec_core, link_core)
            ids = [x for x in (parent.get("id"), cid) if isinstance(x, int)]

            if rec_core == link_core or dist <= 2:
                rec_hon = _extract_honorific(raw_name)
                link_hon = _extract_honorific(linked_name)
                suffix = (
                    f" ({link_hon} vs {rec_hon})"
                    if rec_hon and link_hon and rec_hon.lower() != link_hon.lower()
                    else ""
                )
                findings.append(
                    CrossCheckFinding(
                        code="HONORIFIC_VARIATION",
                        severity="MEDIUM",
                        title=f"{role.capitalize()} name honorific/spelling variation{suffix}",
                        description=(
                            f"{child_display} ({_safe_serial(child)}) lists {role} as "
                            f"'{raw_name}', while linked {role} #{pid} ({_safe_serial(parent)}) "
                            f"is '{linked_name}'."
                        ),
                        affectedNodeIds=ids,
                        fieldName=raw_key,
                        expectedValue=linked_name,
                        actualValue=raw_name,
                        recommendation="Verify honorific and romanization against the physical Form 66/6 sheet.",
                    )
                )
            else:
                code = "FATHER_NAME_CONFLICT" if role == "father" else "MOTHER_NAME_CONFLICT"
                findings.append(
                    CrossCheckFinding(
                        code=code,
                        severity="HIGH",
                        title=f"Conflicting {role}'s name across linked households",
                        description=(
                            f"{child_display} ({_safe_serial(child)}) lists {role} as "
                            f"'{raw_name}', conflicting with linked {role} #{pid} "
                            f"('{linked_name}', {_safe_serial(parent)})."
                        ),
                        affectedNodeIds=ids,
                        fieldName=raw_key,
                        expectedValue=linked_name,
                        actualValue=raw_name,
                        recommendation="Escalate for manual township verification and inspect supporting lineage records.",
                    )
                )

    # 2. Impossible parent-child age gaps (< 14 yrs) & posthumous births
    for child in nodes:
        cid = child.get("id")
        c_dob = _parse_date(child.get("dateOfBirth"))
        for id_key, role in (("fatherId", "father"), ("motherId", "mother")):
            pid = child.get(id_key)
            parent = by_id.get(pid) if isinstance(pid, int) else None
            if not parent:
                continue
            ids = [x for x in (parent.get("id"), cid) if isinstance(x, int)]
            gap = _year_gap(parent, child)
            if gap is not None and gap < _MIN_PARENT_AGE_GAP:
                title = (
                    f"Child born before linked {role}"
                    if gap < 0
                    else "Impossible parent-child age difference"
                )
                findings.append(
                    CrossCheckFinding(
                        code="IMPOSSIBLE_PARENT_AGE_GAP",
                        severity="CRITICAL",
                        title=title,
                        description=(
                            f"{child.get('fullNameEn')} (DOB {child.get('dateOfBirth') or child.get('dobYear')}) "
                            f"is {abs(gap)} year(s) {'older than' if gap < 0 else 'younger than'} linked {role} "
                            f"{parent.get('fullNameEn')} (DOB {parent.get('dateOfBirth') or parent.get('dobYear')})."
                        ),
                        affectedNodeIds=ids,
                        fieldName="dateOfBirth",
                        expectedValue=f">= {_MIN_PARENT_AGE_GAP} years gap",
                        actualValue=f"{gap} years gap",
                        recommendation="Inspect Form 66/6 DOB boxes for OCR or transcription errors.",
                    )
                )

            p_dod = _parse_date(parent.get("dateOfDeath"))
            if c_dob and p_dod:
                if role == "father" and c_dob > p_dod + timedelta(days=366):
                    findings.append(
                        CrossCheckFinding(
                            code="POSTHUMOUS_BIRTH_ANOMALY",
                            severity="HIGH",
                            title="Child born over 1 year after father's recorded death",
                            description=(
                                f"{child.get('fullNameEn')} (DOB {c_dob}) was born more than 12 months "
                                f"after father {parent.get('fullNameEn')}'s death ({p_dod})."
                            ),
                            affectedNodeIds=ids,
                            fieldName="dateOfDeath",
                            expectedValue=f"Child DOB <= {p_dod + timedelta(days=366)}",
                            actualValue=str(c_dob),
                            recommendation="Verify date of death or lineage link on physical Form 66/6.",
                        )
                    )
                elif role == "mother" and c_dob > p_dod:
                    findings.append(
                        CrossCheckFinding(
                            code="POSTHUMOUS_BIRTH_ANOMALY",
                            severity="CRITICAL",
                            title="Child born after mother's recorded death",
                            description=(
                                f"{child.get('fullNameEn')} (DOB {c_dob}) was born after mother "
                                f"{parent.get('fullNameEn')}'s death ({p_dod})."
                            ),
                            affectedNodeIds=ids,
                            fieldName="dateOfDeath",
                            expectedValue=f"Child DOB <= {p_dod}",
                            actualValue=str(c_dob),
                            recommendation="Inspect DOB and date of death entries for transcription error.",
                        )
                    )

    # 3. Cross-household duplicate / honorific drift
    for i in range(len(nodes)):
        a = nodes[i]
        for j in range(i + 1, len(nodes)):
            b = nodes[j]
            if a.get("householdId") == b.get("householdId"):
                continue
            if a.get("sex") != b.get("sex"):
                continue
            if not a.get("dateOfBirth") or a.get("dateOfBirth") != b.get("dateOfBirth"):
                continue
            shared_parent = (
                (a.get("fatherId") is not None and a.get("fatherId") == b.get("fatherId"))
                or (a.get("motherId") is not None and a.get("motherId") == b.get("motherId"))
            )
            if not shared_parent:
                continue
            core_a = _strip_honorific(_norm_ws(a.get("fullNameEn")))
            core_b = _strip_honorific(_norm_ws(b.get("fullNameEn")))
            if core_a != core_b:
                continue
            moved = a.get("recordStatus") == "MOVED_OUT" or b.get("recordStatus") == "MOVED_OUT"
            ids = [x for x in (a.get("id"), b.get("id")) if isinstance(x, int)]
            findings.append(
                CrossCheckFinding(
                    code="CROSS_HOUSEHOLD_HONORIFIC_DRIFT",
                    severity="LOW" if moved else "MEDIUM",
                    title="Cross-household identity match / transfer record",
                    description=(
                        f"{a.get('fullNameEn')} ({_safe_serial(a)}, {a.get('recordStatus')}) and "
                        f"{b.get('fullNameEn')} ({_safe_serial(b)}, {b.get('recordStatus')}) share "
                        f"DOB ({a.get('dateOfBirth')}), core name, and linked parent(s)."
                    ),
                    affectedNodeIds=ids,
                    fieldName="fullNameEn",
                    expectedValue=b.get("fullNameEn"),
                    actualValue=a.get("fullNameEn"),
                    recommendation=(
                        "Expected for MOVED_OUT transfer line; verify e-ID link."
                        if moved
                        else "Confirm whether both active household entries refer to the same citizen."
                    ),
                )
            )

    findings.sort(key=lambda f: (-_SEVERITY_RANK.get(f.severity, 1), f.code))
    return findings


def _score_and_severity(findings: List[CrossCheckFinding]) -> Tuple[int, str]:
    score = min(100, sum(_SEVERITY_WEIGHT.get(f.severity, 6) for f in findings))
    has_crit = any(f.severity == "CRITICAL" for f in findings)
    has_high = any(f.severity == "HIGH" for f in findings)
    has_med = any(f.severity == "MEDIUM" for f in findings)
    if has_crit or score >= 85:
        return score, "CRITICAL"
    if has_high or score >= 60:
        return score, "HIGH"
    if has_med or score >= 25:
        return score, "MEDIUM"
    return score, "LOW"


def _strip_json_fences(raw: str) -> str:
    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    return cleaned.strip()


def _compact_nodes_for_llm(nodes: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    return [
        {
            "id": n.get("id"),
            "serialNumber": n.get("serialNumber"),
            "fullNameEn": n.get("fullNameEn"),
            "fullNameMm": n.get("fullNameMm"),
            "dateOfBirth": n.get("dateOfBirth"),
            "dateOfDeath": n.get("dateOfDeath"),
            "sex": n.get("sex"),
            "fatherNameRaw": n.get("fatherNameRaw"),
            "motherNameRaw": n.get("motherNameRaw"),
            "occupation": n.get("occupation"),
            "remark": n.get("remark"),
            "recordStatus": n.get("recordStatus"),
        }
        for n in nodes[:40]
    ]


async def run_cross_check(subgraph: Dict[str, Any]) -> CrossCheckResponse:
    """
    Hybrid Cross-Check seam:
    1. Runs fast deterministic Python checks.
    2. When Ollama qwen3:8b is reachable, enriches summary/recommendations and checks
       Burmese/English name variations and suspicious remarks.
    3. Degrades cleanly to deterministic findings if Ollama is unavailable.

    # TODO: plug in teammate's custom cross-check logic here
    """
    nodes = subgraph.get("nodes") or []
    household_count = subgraph.get("householdCount") or 0
    valid_ids = {n.get("id") for n in nodes if isinstance(n.get("id"), int)}

    findings = _run_deterministic_checks(nodes)
    summary = (
        f"No identity, honorific, lineage, or age-gap anomalies detected across {len(nodes)} record(s)."
        if not findings
        else f"Detected {len(findings)} linkage finding(s) across {len(nodes)} record(s) in {household_count} household(s)."
    )

    llm_prompt = json.dumps(
        {
            "nodes": _compact_nodes_for_llm(nodes),
            "deterministicFindings": [f.model_dump() for f in findings],
        },
        ensure_ascii=False,
    )
    payload = {
        "model": settings.ollama_text_model,
        "stream": False,
        "think": False,
        "format": "json",
        "messages": [
            {"role": "system", "content": _CROSS_CHECK_SYSTEM_PROMPT},
            {"role": "user", "content": llm_prompt},
        ],
    }

    try:
        async with httpx.AsyncClient(timeout=settings.ollama_timeout_seconds) as client:
            resp = await client.post(
                f"{settings.ollama_base_url}/api/chat",
                json=payload,
            )
            resp.raise_for_status()
            content = resp.json().get("message", {}).get("content", "")
            llm_data = json.loads(_strip_json_fences(content))

            llm_summary = llm_data.get("summary")
            if isinstance(llm_summary, str) and llm_summary.strip():
                summary = llm_summary.strip()

            recs = llm_data.get("recommendationsByCode")
            if isinstance(recs, dict):
                for f in findings:
                    improved = recs.get(f.code)
                    if isinstance(improved, str) and improved.strip():
                        f.recommendation = improved.strip()

            extras = llm_data.get("extraFindings")
            if isinstance(extras, list):
                for raw in extras[:5]:
                    if not isinstance(raw, dict):
                        continue
                    raw_ids = [
                        x for x in (raw.get("affectedNodeIds") or [])
                        if isinstance(x, int) and x in valid_ids
                    ]
                    raw_sev = str(raw.get("severity", "LOW")).upper()
                    if raw_sev not in ("LOW", "MEDIUM", "HIGH", "CRITICAL"):
                        raw_sev = "LOW"
                    title = str(raw.get("title") or "").strip()
                    desc = str(raw.get("description") or "").strip()
                    if title and desc:
                        findings.append(
                            CrossCheckFinding(
                                code=str(raw.get("code") or "LLM_NAME_OR_REMARK_CHECK"),
                                severity=raw_sev,  # type: ignore[arg-type]
                                title=title,
                                description=desc,
                                affectedNodeIds=raw_ids,
                                fieldName=raw.get("fieldName"),
                                expectedValue=raw.get("expectedValue"),
                                actualValue=raw.get("actualValue"),
                                recommendation=raw.get("recommendation"),
                            )
                        )
    except Exception:
        if not settings.allow_mock_fallback:
            raise
        summary = f"{summary} (Deterministic check — Ollama enrichment unavailable.)"

    findings.sort(key=lambda f: (-_SEVERITY_RANK.get(f.severity, 1), f.code))
    risk_score, overall_sev = _score_and_severity(findings)

    return CrossCheckResponse(
        riskScore=risk_score,
        severity=overall_sev,  # type: ignore[arg-type]
        summary=summary,
        findings=findings,
        aiStatus="FASTAPI_AI_CONNECTED",
    )
