# MyanPass Integration Handoff

Spring Boot owns all PostgreSQL reads and writes, graph traversal, audit logging, and verification history persistence. The Python FastAPI service (`ai-service/`) is strictly stateless and returns structured JSON.

## Database Migrations (Current State)

Applied Flyway migrations in `backend/src/main/resources/db/migration/`:

- `V1__init_schema.sql` — `households`, `household_members`, `audit_logs`
- `V2__seed_form_66_6_data.sql` — 4 linked synthetic Myanmar households + intentional anomaly cases
- `V3__allow_unassigned_members.sql` — nullable `household_id` for standalone citizens
- `V4__add_relationship_and_household_history.sql` — `household_membership_history`, `marital_relationship_history`
- `V5__add_vital_status_and_death_info.sql` — `date_of_death`, `death_remark`
- `V6__add_verification_history_and_record_indexes.sql` — `verification_history` + record search/filter indexes

> **Important:** Do **not** modify `V1`–`V6`. Any future schema change must start at **`V7`**.

## Integration Seams (`ai-service/` ↔ `backend/`)

| Endpoint | Seam in `ai-service/` | Spring Boot Consumer |
| --- | --- | --- |
| `POST /api/ai/query` | `parse_query(user_input: str)` in `ai-service/app/parser.py` | `FastApiHttpAiClient.parseIntent()` |
| `POST /ai/v1/cross-check` | `ai-service/app/crosscheck.py` | `FastApiHttpAiClient.crossCheck()` |
| `POST /api/ai/extract-document` | `ai-service/app/vision.py` | `DocumentExtractionService` |
| `GET /health` | `ai-service/app/main.py` | Docker / local health checks |

Fallback behavior:
- When `APP_AI_MODE=mock` or FastAPI is unreachable/times out, Spring Boot automatically falls back to `MockRuleBasedAiClient` (`aiStatus: "DEGRADED"`).
- Both `FastApiHttpAiClient` and `MockRuleBasedAiClient` normalize identifiers through `com.myanpass.ai.IdentifierNormalizer`:
  - NRCs: strips whitespace and normalizes `(Naing)`→`(N)`, `(Ei)`→`(E)`, `(Pye)`→`(P)`, `(Tha)`→`(T)` case-insensitively.
  - Household serials: translates Myanmar digits (`၀`–`၉`) to ASCII digits (`0`–`9`) and normalizes `"101"`, `"HH101"`, `"HH 101"`, `"၁၀၁"` → `"HH-101"`.

## Teammate Drop-In Checklist (`POST /api/ai/query`)

Drop your local Ollama `qwen3:8b` hybrid parser into `parse_query(user_input: str)` in `ai-service/app/parser.py`.

Request payload sent by Spring Boot:
```json
{ "query": "<English / Myanmar / mixed prompt>" }
```

Exact JSON fields Spring Boot now consumes from the response:
- `action` (`string`, optional; defaults to `"family_tree"`):
  - When `"cross_check"`, `NaturalLanguageQueryService` automatically invokes `VerificationService.runCrossCheck()` (degree clamped to `1..2`) and attaches the report to `NlQueryResponseDto.crossCheck`.
  - Other values such as `"family_tree"`, `"attribute_hierarchy"`, and `"origin_lookup"` return the graph tree.
- `target_type` (`"household" | "nrc" | "uid" | "citizen" | null`): guides identifier resolution.
- `target_value` (`string | null`): normalized via `IdentifierNormalizer` (supports spaces, `(Naing)` tokens, and Myanmar digits like `"၁၀၁"`).
- `degree` (`1 | 2 | 3 | null`): clamped to `1..3` (defaults to `2` when `null`).
- `display_fields` (`string[] | null`): preserved on `ParsedIntentDto` and passed into `HouseholdGraphMapper.toNodeDto(...)` for dynamic single- or multi-field projection of `primaryLabel` and `secondaryLabel` (e.g., `["city", "origin_city"]`). Recognized keys: `profession`/`occupation`, `city`/`current_city`, `origin_city`, `race`, `religion`, `nationality`, `nrc`/`nrc_number`, `dob`/`date_of_birth`, `age`, `relationship`/`relationship_to_head`, `status`/`record_status`, `remark`.
- `clarification_reason` (`string | null`): surfaced as `explanation` when present (confidence `0.45`).
- `filters` (`object | null`): optional attribute-value highlight filter (`profession`, `current_city`, `origin_city`, `sex`, `record_status`). Spring Boot keeps the full connecting family tree intact and populates `matchedNodeIds` + `filterSummary`.

Quick check before handing back:
- Keep `"think": false` in Ollama `/api/chat` requests so `qwen3:8b` responds quickly within `APP_AI_TIMEOUT_MS` (default `45000` ms).
- Run `python -m py_compile ai-service/app/*.py` and `mvn test -o` in `backend/`.
