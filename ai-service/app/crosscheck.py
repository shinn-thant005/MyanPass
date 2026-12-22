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

_CROSS_CHECK_SYSTEM_PROMPT = """You are a Myanmar civil-registry verification assistant inspecting a Form 66/6 household subgraph for township immigration officers.
Review the nodes and deterministic findings for:
- Burmese/English romanization or honorific variations
- Suspicious remarks or cross-household conflicts
- Concise actionable recommendations for township officers

IMPORTANT LANGUAGE REQUIREMENT:
Write "summary", "extraFindings[].title", "extraFindings[].description", "extraFindings[].recommendation", and all values in "recommendationsByCode" strictly in natural, formal Burmese (မြန်မာဘာသာ). Prefer Burmese names (fullNameMm) over English names. Keep "code", "severity", and "fieldName" in their exact English schema values.

Return ONLY valid JSON:
{
  "summary": "အန္တရာယ်အဆင့်နှင့် အဓိက ကွဲလွဲချက်များကို အကျဉ်းချုပ် မြန်မာဘာသာ စာကြောင်း ၁–၂ ကြောင်း",
  "extraFindings": [
    {
      "code": "LLM_NAME_OR_REMARK_CHECK",
      "severity": "LOW" | "MEDIUM" | "HIGH",
      "title": "မြန်မာဘာသာ ခေါင်းစဉ်အတို",
      "description": "အမည်နှင့် အိမ်ထောင်စုအမှတ်စဉ် ပါဝင်သော တိကျသည့် မြန်မာဘာသာ စစ်ဆေးတွေ့ရှိချက်",
      "affectedNodeIds": [1, 2],
      "fieldName": "fullNameMm" | "remark" | "fatherNameRaw" | null,
      "expectedValue": string | null,
      "actualValue": string | null,
      "recommendation": "မြို့နယ်ဦးစီးမှူးအတွက် ရှင်းလင်းသော မြန်မာဘာသာ အကြံပြုချက်"
    }
  ],
  "recommendationsByCode": {
    "HONORIFIC_VARIATION": "မြန်မာဘာသာ အကြံပြုချက်"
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
    if not raw:
        return None
    if isinstance(raw, (list, tuple)) and len(raw) >= 3:
        try:
            return date(int(raw[0]), int(raw[1]), int(raw[2]))
        except (TypeError, ValueError):
            return None
    if isinstance(raw, str):
        try:
            return date.fromisoformat(raw.strip()[:10])
        except ValueError:
            return None
    return None


def _format_date(raw: Any, fallback_year: Any = None) -> str:
    parsed = _parse_date(raw)
    if parsed is not None:
        return parsed.isoformat()
    if isinstance(fallback_year, int):
        return str(fallback_year)
    if isinstance(raw, str) and raw.strip():
        return raw.strip()
    return "မသိရှိ"


def _display_name(node: Dict[str, Any]) -> str:
    mm = _norm_ws(node.get("fullNameMm"))
    if mm:
        return mm
    en = _norm_ws(node.get("fullNameEn"))
    if en:
        return en
    return f"#{node.get('id')}"


def _role_mm(role: str) -> str:
    return "မိခင်" if role == "mother" else "ဖခင်"


def _status_mm(status: Optional[str]) -> str:
    return {
        "ACTIVE": "လက်ရှိနေထိုင်",
        "MOVED_OUT": "ပြောင်းရွှေ့ထွက်ခွာ",
        "DECEASED": "ကွယ်လွန်",
    }.get((status or "").upper(), "မသိရှိ")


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
            child_display = _display_name(child)
            if not linked_name or raw_name.lower() == linked_name.lower():
                continue

            rec_core = _strip_honorific(raw_name)
            link_core = _strip_honorific(linked_name)
            dist = _levenshtein(rec_core, link_core)
            ids = [x for x in (parent.get("id"), cid) if isinstance(x, int)]
            role_mm = _role_mm(role)

            if rec_core == link_core or dist <= 2:
                rec_hon = _extract_honorific(raw_name)
                link_hon = _extract_honorific(linked_name)
                suffix = (
                    f" ({link_hon} နှင့် {rec_hon})"
                    if rec_hon and link_hon and rec_hon.lower() != link_hon.lower()
                    else ""
                )
                findings.append(
                    CrossCheckFinding(
                        code="HONORIFIC_VARIATION",
                        severity="MEDIUM",
                        title=f"{role_mm}အမည် ဂုဏ်ထူးဝိသေသ / စာလုံးပေါင်း ကွဲလွဲမှု{suffix}",
                        description=(
                            f"{child_display} ({_safe_serial(child)}) ၏ မှတ်တမ်းတွင် {role_mm}အမည်ကို "
                            f"'{raw_name}' ဟု ဖော်ပြထားသော်လည်း ချိတ်ဆက်ထားသော {role_mm} #{pid} "
                            f"({_safe_serial(parent)}) ၏ အမည်မှာ '{linked_name}' ဖြစ်နေပါသည်။"
                        ),
                        affectedNodeIds=ids,
                        fieldName=raw_key,
                        expectedValue=linked_name,
                        actualValue=raw_name,
                        recommendation="မူရင်း ပုံစံ ၆၆/၆ စာရွက်နှင့် တိုက်ဆိုင်၍ အမည်ရှေ့ဆက်နှင့် စာလုံးပေါင်း ကိုက်ညီမှုကို စစ်ဆေးပါ။",
                    )
                )
            else:
                code = "FATHER_NAME_CONFLICT" if role == "father" else "MOTHER_NAME_CONFLICT"
                findings.append(
                    CrossCheckFinding(
                        code=code,
                        severity="HIGH",
                        title=f"ဆက်စပ်အိမ်ထောင်စုများအကြား {role_mm}အမည် မကိုက်ညီမှု",
                        description=(
                            f"{child_display} ({_safe_serial(child)}) ၏ မှတ်တမ်းတွင် {role_mm}အမည်ကို "
                            f"'{raw_name}' ဟု ဖော်ပြထားပြီး ချိတ်ဆက်ထားသော {role_mm} #{pid} "
                            f"('{linked_name}', {_safe_serial(parent)}) နှင့် ကွဲလွဲနေပါသည်။"
                        ),
                        affectedNodeIds=ids,
                        fieldName=raw_key,
                        expectedValue=linked_name,
                        actualValue=raw_name,
                        recommendation="မြို့နယ် လူဝင်မှုကြီးကြပ်ရေး တာဝန်ခံမှ ဆက်စပ်မိသားစုမှတ်တမ်းများနှင့် လူကိုယ်တိုင် တိုက်ဆိုင်စစ်ဆေးပါ။",
                    )
                )

    # 2. Impossible parent-child age gaps (< 14 yrs) & posthumous births
    for child in nodes:
        cid = child.get("id")
        c_dob = _parse_date(child.get("dateOfBirth"))
        c_dob_text = _format_date(child.get("dateOfBirth"), child.get("dobYear"))
        for id_key, role in (("fatherId", "father"), ("motherId", "mother")):
            pid = child.get(id_key)
            parent = by_id.get(pid) if isinstance(pid, int) else None
            if not parent:
                continue
            ids = [x for x in (parent.get("id"), cid) if isinstance(x, int)]
            role_mm = _role_mm(role)
            p_dob_text = _format_date(parent.get("dateOfBirth"), parent.get("dobYear"))
            gap = _year_gap(parent, child)
            if gap is not None and gap < _MIN_PARENT_AGE_GAP:
                title = (
                    f"ဆက်စပ်{role_mm} မွေးဖွားချိန်ထက် သား/သမီး မွေးဖွားချိန် စောနေပါသည်"
                    if gap < 0
                    else "မဖြစ်နိုင်သော မိဘနှင့် သား/သမီး အသက်ကွာဟချက်"
                )
                relation_clause = (
                    f"ထက် အသက် {abs(gap)} နှစ် ကြီးနေပါသည်။"
                    if gap < 0
                    else f"ထက် အသက် {gap} နှစ်သာ ငယ်နေပါသည်။"
                )
                findings.append(
                    CrossCheckFinding(
                        code="IMPOSSIBLE_PARENT_AGE_GAP",
                        severity="CRITICAL",
                        title=title,
                        description=(
                            f"{_display_name(child)} (မွေးသက္ကရာဇ် {c_dob_text}, {_safe_serial(child)}) သည် "
                            f"ဆက်စပ်{role_mm} {_display_name(parent)} "
                            f"(မွေးသက္ကရာဇ် {p_dob_text}, {_safe_serial(parent)}) {relation_clause}"
                        ),
                        affectedNodeIds=ids,
                        fieldName="dateOfBirth",
                        expectedValue=f"အနည်းဆုံး {_MIN_PARENT_AGE_GAP} နှစ် ကွာဟရမည်",
                        actualValue=f"{gap} နှစ် ကွာဟမှု",
                        recommendation="မူရင်း ပုံစံ ၆၆/၆ မွေးသက္ကရာဇ် အကွက်များတွင် OCR သို့မဟုတ် စာရင်းသွင်း မှားယွင်းမှု ရှိ/မရှိ စစ်ဆေးပါ (ဥပမာ - 1978 နှင့် 1998)။",
                    )
                )

            p_dod = _parse_date(parent.get("dateOfDeath"))
            if c_dob and p_dod:
                if role == "father" and c_dob > p_dod + timedelta(days=366):
                    latest = p_dod + timedelta(days=366)
                    findings.append(
                        CrossCheckFinding(
                            code="POSTHUMOUS_BIRTH_ANOMALY",
                            severity="HIGH",
                            title="ဖခင် ကွယ်လွန်ပြီး ၁ နှစ်ကျော်မှ မွေးဖွားထားသည့် မှတ်တမ်း",
                            description=(
                                f"{_display_name(child)} (မွေးသက္ကရာဇ် {c_dob.isoformat()}) သည် ဆက်စပ်ဖခင် "
                                f"{_display_name(parent)} ကွယ်လွန်သည့်ရက် ({p_dod.isoformat()}) ပြီးနောက် "
                                f"၁၂ လကျော်မှ မွေးဖွားထားပါသည်။"
                            ),
                            affectedNodeIds=ids,
                            fieldName="dateOfDeath",
                            expectedValue=f"မွေးသက္ကရာဇ် {latest.isoformat()} သို့မဟုတ် ယင်းထက်စောရမည်",
                            actualValue=c_dob.isoformat(),
                            recommendation="မူရင်း ပုံစံ ၆၆/၆ ရှိ ကွယ်လွန်သည့်ရက် သို့မဟုတ် မိဘဆက်စပ်မှု ချိတ်ဆက်ချက်ကို စစ်ဆေးပါ။",
                        )
                    )
                elif role == "mother" and c_dob > p_dod:
                    findings.append(
                        CrossCheckFinding(
                            code="POSTHUMOUS_BIRTH_ANOMALY",
                            severity="CRITICAL",
                            title="မိခင် ကွယ်လွန်ပြီးမှ မွေးဖွားထားသည့် မှတ်တမ်း",
                            description=(
                                f"{_display_name(child)} (မွေးသက္ကရာဇ် {c_dob.isoformat()}) သည် ဆက်စပ်မိခင် "
                                f"{_display_name(parent)} ကွယ်လွန်သည့်ရက် ({p_dod.isoformat()}) နောက်ပိုင်းမှ မွေးဖွားထားပါသည်။"
                            ),
                            affectedNodeIds=ids,
                            fieldName="dateOfDeath",
                            expectedValue=f"မွေးသက္ကရာဇ် {p_dod.isoformat()} သို့မဟုတ် ယင်းထက်စောရမည်",
                            actualValue=c_dob.isoformat(),
                            recommendation="မွေးသက္ကရာဇ်နှင့် ကွယ်လွန်သည့်ရက် စာရင်းသွင်းချက်များ မှားယွင်းမှု ရှိ/မရှိ စစ်ဆေးပါ။",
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
            a_dob = _parse_date(a.get("dateOfBirth"))
            b_dob = _parse_date(b.get("dateOfBirth"))
            if not a_dob or a_dob != b_dob:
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
            hon_a = _extract_honorific(_norm_ws(a.get("fullNameEn")))
            hon_b = _extract_honorific(_norm_ws(b.get("fullNameEn")))
            moved = a.get("recordStatus") == "MOVED_OUT" or b.get("recordStatus") == "MOVED_OUT"
            ids = [x for x in (a.get("id"), b.get("id")) if isinstance(x, int)]
            title = (
                f"အိမ်ထောင်စုချင်း အမည်ရှေ့ဆက် ကွဲလွဲသည့် တူညီနိုင်ချေမှတ်တမ်း ({hon_a} နှင့် {hon_b})"
                if hon_a.lower() != hon_b.lower()
                else "အိမ်ထောင်စုချင်း ထပ်နေနိုင်သည့် သို့မဟုတ် ပြောင်းရွှေ့မှတ်တမ်း"
            )
            findings.append(
                CrossCheckFinding(
                    code="CROSS_HOUSEHOLD_HONORIFIC_DRIFT",
                    severity="LOW" if moved else "MEDIUM",
                    title=title,
                    description=(
                        f"{_display_name(a)} ({_safe_serial(a)}, {_status_mm(a.get('recordStatus'))}) နှင့် "
                        f"{_display_name(b)} ({_safe_serial(b)}, {_status_mm(b.get('recordStatus'))}) တို့သည် "
                        f"မွေးသက္ကရာဇ် ({a_dob.isoformat()})၊ အမည်အရင်းနှင့် ဆက်စပ်မိဘများ တူညီနေပါသည်။"
                    ),
                    affectedNodeIds=ids,
                    fieldName="fullNameEn",
                    expectedValue=_display_name(b),
                    actualValue=_display_name(a),
                    recommendation=(
                        "ပြောင်းရွှေ့ထွက်ခွာမှတ်တမ်းဟောင်းအတွက် ဖြစ်နိုင်ပြီး နှစ်ဖက်စလုံး၏ e-ID UID ချိတ်ဆက်မှု မှန်ကန်ကြောင်း အတည်ပြုပါ။"
                        if moved
                        else "လက်ရှိအိမ်ထောင်စု စာရင်းနှစ်ခုစလုံးသည် နိုင်ငံသားတစ်ဦးတည်းအား ရည်ညွှန်းခြင်း ဟုတ်/မဟုတ် စစ်ဆေးပါ။"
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
            "dateOfBirth": _format_date(n.get("dateOfBirth"), n.get("dobYear")),
            "dateOfDeath": _format_date(n.get("dateOfDeath")) if n.get("dateOfDeath") else None,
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
        f"မှတ်တမ်း {len(nodes)} ခုအတွင်း အမည်၊ ဂုဏ်ထူးဝိသေသ၊ မိဘဆက်စပ်မှုနှင့် အသက်ကွာဟချက် ကွဲလွဲမှု မတွေ့ရှိပါ။"
        if not findings
        else f"အိမ်ထောင်စု {household_count} စုရှိ မှတ်တမ်း {len(nodes)} ခုအတွင်း ဆက်စပ်မှု ကွဲလွဲချက် {len(findings)} ခု တွေ့ရှိပါသည်။"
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
        "options": {"num_predict": 600, "temperature": 0.2},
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
        summary = f"{summary} (Ollama AI သို့ မချိတ်ဆက်နိုင်သဖြင့် စည်းမျဉ်းအခြေခံ စစ်ဆေးမှုကို အသုံးပြုထားပါသည်။)"

    findings.sort(key=lambda f: (-_SEVERITY_RANK.get(f.severity, 1), f.code))
    risk_score, overall_sev = _score_and_severity(findings)

    return CrossCheckResponse(
        riskScore=risk_score,
        severity=overall_sev,  # type: ignore[arg-type]
        summary=summary,
        findings=findings,
        aiStatus="FASTAPI_AI_CONNECTED",
    )
