# MyanPass — Privacy-First Household Linkage & Family Tree Verification

MyanPass is a privacy-first, local-AI **read-only analytical, visualization, and verification layer** sitting on top of existing Myanmar **e-ID / Form 66/6** civil-registry records. It does **not** add, edit, delete, or mutate citizen or household records — keeping data integrity strictly governed by official e-ID approval workflows while running 100% on local infrastructure so citizen records never leave the government network.

---

## Core Features

1. **National & Regional Dashboard (`ပင်မစာမျက်နှာ`)**
   - Lightweight server-side `GROUP BY` aggregation (`GET /api/v1/dashboard/stats`) designed to scale cleanly without loading raw household/citizen lists on startup.
   - Displays total recorded households, total recorded citizens, and a breakdown across all **15 official Myanmar administrative divisions** (14 States/Regions + Naypyitaw Union Territory) using performant pure-Flutter split-flap counters.
2. **Natural-Language AI Chat (`AI ဖြင့်ရှာဖွေမည်`)**
   - Burmese, English, and mixed-language query interface backed by local Ollama (`qwen3:8b` or a fine-tuned `myanpass-qwen3` model) via FastAPI, with automatic deterministic fallback when offline.
   - Supports household serial lookups (e.g., `တမန-၀၁၄၈၂၅`, `12/TMN-004512`, `HH-101`), NRC lookups (`12/TaMaNa(N)142856`), attribute filtering (`profession`, `current_city`, `origin_city`, `race`, `nationality`, `religion`, `sex`, `record_status`), and cross-check routing.
3. **Interactive Read-Only Linkage Graph / Genogram (`ဆက်စပ်မှုပြဇယား`)**
   - Unified server-side debounced search across Household Serial, NRC, e-ID UID, and Burmese/English citizen names (no full-table dropdown loading).
   - Parameterized PostgreSQL `WITH RECURSIVE` traversal (1–3 degrees) with grouped `ViewMode` dropdown supporting 7 modes: `STANDARD`, `PROFESSION`, `CITY`, `ORIGIN_CITY`, `RACE`, `NATIONALITY`, and `RELIGION`.
   - Clean civil-registry **Genogram** and **Cards** views with orthogonal couple U-brackets, shared sibling buses, vital status (`Alive` / `Deceased` with `X` marker and age-at-death), divorced spouse markers (`//`), and previous household history.
   - Single-household exports: clean diagram **PNG**, landscape A4 **PDF**, and official **17-column Form 66/6 Excel (`.xlsx`)**.
4. **Automated Cross-Check & Verification History (`တိုက်ဆိုင်စစ်ဆေးမှု` / `စစ်ဆေးမှုမှတ်တမ်း`)**
   - Hybrid verification detecting honorific/spelling drift (`U` vs `Maung`), conflicting parent names across linked households, impossible parent-child age gaps (`< 14` years), posthumous birth anomalies, and cross-household duplicates.
   - Every run is persisted as an immutable snapshot in `verification_history` for fast paginated audit review.

---

## Architecture

```text
Flutter Web / Desktop Workstation (http://localhost:3000)
        │  REST/JSON only (http://localhost:8080/api/v1/*)
        ▼
Spring Boot 3.5 (Java 21)
  ├── Controller → Service → Repository (PostgreSQL WITH RECURSIVE CTE + GROUP BY)
  ├── Flyway migrations (V1–V8: 17-col official Form 66/6 schema, history, vital status, 6 HH / 28 citizens)
  └── AiClientPort  ◄── controlled by APP_AI_MODE=mock|http
        ├── MockRuleBasedAiClient   (deterministic Java rules & fallback)
        └── FastApiHttpAiClient     (45s timeout + auto DEGRADED fallback)
                │  HTTP/JSON (http://ai-service:8000)
                ▼
FastAPI AI Service (ai-service/, port 8000)
  ├── POST /api/ai/query
  ├── POST /ai/v1/cross-check
  └── GET  /health
        │
        ▼
Ollama Local LLM (http://host.docker.internal:11434 — qwen3:8b or myanpass-qwen3)
        ▲
PostgreSQL 16 (port 5432, indexed Form 66/6 + e-ID + history tables)
```

### Seeded Demo Data (`V7__replace_demo_seed_data_burmese.sql`)

6 realistic Burmese Form 66/6 households (**28 citizens**, zero real personal data):

| Serial | Township / Division | Role in Demo |
| --- | --- | --- |
| `တမန-၀၁၄၈၂၅` | တာမွေ၊ ရန်ကုန်တိုင်းဒေသကြီး | Root 3-generation household (includes deceased grandparents & legacy `MOVED_OUT` entries) |
| `မအမ-၀၁၂၃၀၄` | မဟာအောင်မြေ၊ မန္တလေးတိုင်းဒေသကြီး | Eldest son's household (minors without NRC, **Anomaly A**: honorific variation) |
| `ပမန-၀၀၈၇၁၁` | ပျဉ်းမနား၊ နေပြည်တော်ပြည်ထောင်စုနယ်မြေ | Married daughter's household (history records, **Anomaly B**: conflicting father name) |
| `တကက-၀၀၃၂၉၀` | တောင်ကြီး၊ ရှမ်းပြည်နယ် | Maternal uncle's household (**Anomaly C**: impossible parent-child age gap) |
| `ပခန-၀၀၆၁၄၅` | ပဲခူး၊ ပဲခူးတိုင်းဒေသကြီး | Independent standalone household |
| `မလမ-၀၀၉၈၂၃` | မော်လမြိုင်၊ မွန်ပြည်နယ် | Independent standalone household (ready for live linking demos) |

---

## Quick Start

### 1. Prepare Environment Config

```powershell
Copy-Item .env.example .env
```

Key settings in `.env`:
- `APP_AI_MODE=http` — connect Spring Boot to `ai-service` + Ollama (set to `mock` to run deterministic Java rules only).
- `OLLAMA_TEXT_MODEL=qwen3:8b` — or set to your fine-tuned local model name (e.g., `myanpass-qwen3`).
- `APP_AI_TIMEOUT_MS=45000` — HTTP timeout from Spring Boot to FastAPI (falls back automatically if exceeded).

### 2. Pull the Local LLM Model (Host Ollama)

```powershell
ollama pull qwen3:8b
# Or use your custom fine-tuned model:
# OLLAMA_TEXT_MODEL=myanpass-qwen3
```

### 3. Start PostgreSQL, AI Service & Backend via Docker Compose

```powershell
docker compose up -d --build
docker compose ps
```

Check service health:
- Backend: `http://localhost:8080/api/v1/health`
- AI Service: `http://localhost:8000/health`

*(To run the backend locally outside Docker: start `postgres`, set `JAVA_HOME` to JDK 21, and run `cd backend; mvn spring-boot:run`. Run tests with `mvn test -o`.)*

### 4. Build & Serve Flutter Web (`:3000`)

```powershell
cd frontend
flutter pub get
flutter build web
```

Serve the built app on port `3000` (or run directly in Chrome during development):

```powershell
# Development
flutter run -d chrome --web-port 3000 --dart-define=API_BASE_URL=http://localhost:8080

# Or serve the production web build
python -m http.server 3000 -d build/web
```

---

## Key API Endpoints

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/api/v1/health` | Backend health, configured AI mode, and record counts |
| `GET` | `/api/v1/dashboard/stats` | Lightweight national totals + 15-region household counts (`GROUP BY`) |
| `GET` | `/api/v1/households/search?q=...&page=0&size=20` | Debounced server-side household search (unified registry lookup) |
| `GET` | `/api/v1/households/records` | Paginated read-only Form 66/6 household records browser |
| `GET` | `/api/v1/households/{id}/export/excel` | Export one household as an official 17-column Form 66/6 `.xlsx` workbook |
| `GET` | `/api/v1/households/tree?nrc=...&uid=...&serialNumber=...&degree=0..3&viewMode=STANDARD&includeHistory=false` | Parameterized PostgreSQL `WITH RECURSIVE` family-tree traversal |
| `GET` | `/api/v1/citizens/{id}/relations?direction=UP\|DOWN\|LEFT\|RIGHT\|ALL&includeHistory=false` | Lightweight 1-hop directional branching |
| `GET` | `/api/v1/citizens/lookup?q=...` | Autocomplete citizen search (NRC, Burmese/English name, UID, household serial) |
| `GET` | `/api/v1/citizens/records` | Paginated read-only citizen records browser |
| `GET` | `/api/v1/citizens/{id}/history` | Fetch previous households and former spouses for a citizen |
| `POST` | `/api/v1/query/nl` | Natural-language query via `AiClientPort` (returns graph, filters, optional cross-check) |
| `POST` | `/api/v1/verify/cross-check` | Run 1–2 degree cross-check audit and persist snapshot to `verification_history` |
| `GET` | `/api/v1/verify/history?severity=...&q=...&from=...&to=...&page=0&size=20` | Paginated verification history list |
| `GET` | `/api/v1/verify/history/{id}` | Detailed immutable snapshot of a past cross-check run |

> **Read-Only Civil-Registry Policy:** All civil-registry write/edit/delete/link/move/divorce/vital-status endpoints have been removed. Only system audit writes (`audit_logs`) and verification snapshots (`verification_history`) are persisted.

### AI Service Endpoints (`ai-service/`, internal)

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/health` | Checks `ollama_reachable` and `text_model_ready` |
| `POST` | `/api/ai/query` | Parses Burmese/English query into structured target, action, degree, `display_fields`, and `filters` |
| `POST` | `/ai/v1/cross-check` | Hybrid deterministic + LLM anomaly inspection for a family subgraph |
