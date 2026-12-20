# MyanPass — Privacy-First Myanmar Household Linkage & Family Tree Verification

Competition prototype built around **Form 66/6** + **e-ID extensions**, designed so an upcoming **Python FastAPI + local LLM microservice** can be plugged in later with **zero refactoring** to Flutter or core Spring Boot business logic.

---

## Architecture

```text
Flutter Workstation (desktop/web)
        │  REST/JSON only (http://localhost:8080/api/v1/*)
        ▼
Spring Boot 3.5 (Java 21)
  ├── Controller → Service → Repository (PostgreSQL WITH RECURSIVE CTE)
  ├── Flyway migrations (V1 schema + V2 4-household / 18-citizen seed)
  └── AiClientPort  ◄── controlled by app.ai.mode=mock|http
        ├── MockRuleBasedAiClient   (default, deterministic Java rules)
        └── FastApiHttpAiClient     (5s timeout + auto DEGRADED fallback)
                │  contracts/ai-contract.json
                ▼
        [Upcoming Python FastAPI + local LLM @ http://localhost:8000]
```

### Workspace Layout

- `contracts/ai-contract.json` — Exact JSON schemas & examples for `/ai/v1/parse-intent` and `/ai/v1/cross-check`.
- `docker-compose.yml` — PostgreSQL 16 service with healthcheck (+ commented FastAPI profile placeholder).
- `backend/` — Java 21, Spring Boot 3.5.10, Spring Data JPA, Flyway, PostgreSQL 16 driver, validation, tests.
- `frontend/` — Minimal draw.io-style Flutter desktop/web canvas (`dio` + `provider`, separate Structured Lookup vs. `"Ask AI..."` NL bar, draggable cards with live dynamic connectors, 4-way click-to-branch expand buttons, collapsible Form 66/6 & Cross-Check drawer, Burmese font fallback, `SelectionArea`).

---

## Quick Start

### 1. Start PostgreSQL 16

```powershell
docker compose up -d
```

Wait until `myanpass-postgres` reports healthy (`docker compose ps`).

### 2. Run Spring Boot 3 Backend

Flyway automatically creates the schema (`V1__init_schema.sql`) and seeds the 4 synthetic households / 18 citizens (`V2__seed_form_66_6_data.sql`).

```powershell
cd backend
mvn spring-boot:run
```

*(Or with a specific JDK 21: set `JAVA_HOME` to your JDK 21 install. To run unit tests: `mvn test`.)*

### 3. Run Flutter Frontend (Desktop or Web)

```powershell
cd frontend
flutter pub get
flutter run -d chrome      # or -d windows / -d macos / -d linux
```

To point Flutter at another backend URL:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
```

> **Note on Myanmar fonts:** `main.dart` configures a Burmese-friendly fallback chain (`Noto Sans Myanmar`, `Myanmar Text`, `Padauk`, `Pyidaungsu`, `Myanmar Sangam MN`). See `frontend/assets/fonts/README.md` if you want to bundle `NotoSansMyanmar-Regular.ttf` for offline demos.

---

## Seeded Demo Data & 3 Intentional Anomalies

4 synthetic linked Myanmar households (**18 citizens**, zero real citizen data):

| Serial | Township / Region | Highlights |
| --- | --- | --- |
| `HH-101` | Tamwe, Yangon | Root household (5 members, 3 generations, mixed race `Bamar / Shan`, legacy `MOVED_OUT` lines) |
| `HH-102` | Mahaaungmye, Mandalay | Son's household (5 members, **2 minors without NRC**, **Anomaly (a)**) |
| `HH-103` | Zabuthiri, Naypyitaw | Daughter's married household (4 members, **1 minor without NRC**, `Bamar / Shan / Karen`, **Anomaly (b)**) |
| `HH-104` | Taunggyi, Shan State | Maternal uncle's household (4 members, **Anomaly (c)**) |

Cross-checking **`HH-101` (degree 2)** surfaces all 3 intentional anomalies:

1. **(a) Honorific/spelling variation (`U` vs `Maung`)** — `U Kyaw Zin` (`HH-102`) lists father as `Maung Aung Min` vs linked father `#1` (`U Aung Min`, `HH-101`); also flags the `MOVED_OUT` legacy line `Maung Kyaw Zin` vs `U Kyaw Zin`.
2. **(b) Conflicting father's name across linked households** — `Daw Su Myat Noe` (`HH-103`) lists father as `U Tint Lwin` vs linked father `#1` (`U Aung Min`, `HH-101`).
3. **(c) Impossible parent-child age difference** — `Maung Sai Lin` (`HH-104`, DOB `1978-11-30`, suspected OCR typo for `1998`) is only 8 years younger than mother `Daw Nang Seng` (`1970-08-22`) and 13 years younger than father `U Sai Kyaw Thu` (`1965-03-10`).

---

## REST API Reference

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/api/v1/health` | Backend health, active AI mode, household/member counts |
| `GET` | `/api/v1/households` | Summary list of households for quick-pick UI chips |
| `GET` | `/api/v1/households/tree?nrc=...&uid=...&serialNumber=...&degree=0..3&viewMode=STANDARD` | Parameterized PostgreSQL `WITH RECURSIVE` graph traversal (`degree=0` drops a single NRC node or single household only) |
| `GET` | `/api/v1/citizens/{id}/relations?direction=UP|DOWN|LEFT|RIGHT|ALL&viewMode=STANDARD` | Lightweight 1-hop directional branching (`UP` = parents, `DOWN` = children, `LEFT` = spouse/siblings, `RIGHT` = same/linked household) |
| `GET` | `/api/v1/citizens/lookup?q=...` | Autocomplete lookup by NRC, Burmese/English name, or household serial |
| `POST` | `/api/v1/households` | Create a Form 66/6 household (optionally attaching `existingMemberIds[]`) |
| `PUT` | `/api/v1/households/{id}` | Update household header details |
| `POST` | `/api/v1/citizens` | Create a Form 66/6 citizen (`householdId`, `nrcNumber`, `uidNumber` all optional) |
| `PUT` | `/api/v1/citizens/{id}` | Update an existing citizen's Form 66/6 details |
| `POST` | `/api/v1/citizens/link` | Link `sourceMemberId` as `FATHER`, `MOTHER`, or symmetric `SPOUSE` of `targetMemberId` |
| `DELETE` | `/api/v1/citizens/{id}/link?relationType=FATHER|MOTHER|SPOUSE` | Unlink relationship cleanly (symmetric for `SPOUSE`) without deleting citizen records |
| `POST` | `/api/v1/citizens/{id}/move-household` | Move/assign an existing citizen to another household (`targetHouseholdId`, `relationshipToHead`, optional `reason`), archiving the prior membership as `PREVIOUS` |
| `POST` | `/api/v1/citizens/{id}/divorce` | Symmetrically clear `spouse_id` and record `DIVORCED` in `marital_relationship_history` (preserving shared children's parent links) |
| `GET` | `/api/v1/citizens/{id}/history` | Fetch a citizen's `previousHouseholds[]` and `formerSpouses[]` history |
| `PATCH` | `/api/v1/citizens/{id}/vital-status` | Toggle Alive / Deceased with optional `dateOfDeath` & `deathRemark` (`MARK_DECEASED` / `MARK_ALIVE` audited) |
| `POST` | `/api/v1/query/nl` | Body `{ "prompt": "Show profession hierarchy for HH-101" }` — parses intent via `AiClientPort`, returns graph + `viewMode` + `explanation` + `aiStatus` |
| `POST` | `/api/v1/verify/cross-check` | Body `{ "serialNumber": "HH-101", "degree": 2, "viewMode": "STANDARD" }` — audits 1..2° subgraph, returns `riskScore`, `severity`, `findings[]`, `aiStatus` |

---

## Switching to FastAPI + Local LLM (`app.ai.mode=http`)

1. Implement the two endpoints documented in [`contracts/ai-contract.json`](contracts/ai-contract.json):
   - `POST /ai/v1/parse-intent`
   - `POST /ai/v1/cross-check`
   Both accept/return camelCase JSON matching Spring Boot DTOs directly (in Pydantic v2, use `alias_generator=to_camel` and `populate_by_name=True`).
2. Start the FastAPI microservice on `http://localhost:8000`.
3. Launch Spring Boot in HTTP mode via environment variable (no code change required):

```powershell
$env:APP_AI_MODE = "http"
$env:APP_AI_BASE_URL = "http://localhost:8000"
$env:APP_AI_TIMEOUT_MS = "5000"
# Optional shared secret header (sent as X-Internal-Service-Key):
# $env:APP_AI_SERVICE_KEY = "change-me"
mvn spring-boot:run
```

Or edit `backend/src/main/resources/application.yml`:

```yaml
app:
  ai:
    mode: http
    base-url: http://localhost:8000
    timeout-ms: 5000
```

4. **Automatic Degraded Fallback:** If FastAPI is stopped, unreachable, returns HTTP 5xx, or exceeds the 5-second timeout, `FastApiHttpAiClient` automatically falls back to `MockRuleBasedAiClient` and sets `aiStatus: "DEGRADED"`. The Flutter workstation displays the amber **`DEGRADED`** badge automatically with zero UI refactoring.
