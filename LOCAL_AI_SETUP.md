# Local AI Setup (Ollama + FastAPI + Spring Boot)

MyanPass keeps **all PostgreSQL reads and writes inside Spring Boot**. The Python FastAPI service (`ai-service/`) is strictly stateless — it only returns structured JSON.

## Models Required on Host Ollama

Text queries and photo extraction use **two separate Ollama models**:

1. **Text / NL Query Parsing (`POST /api/ai/query`):**
   ```bash
   ollama pull qwen3:8b
   ```
   Plug your teammate's hybrid parser directly into `parse_query(user_input: str)` in `ai-service/app/parser.py` (marked with `# TODO: drop in teammate's hybrid parser here`).

2. **Photo Extraction — "Scan & Add" (`POST /api/ai/extract-document`):**
   Text-only `qwen3:8b` cannot read Form 66/6 or NRC images. Pull a vision model separately:
   ```bash
   ollama pull qwen2.5vl:7b
   # Or alternatively:
   # ollama pull qwen3-vl:8b
   # and set OLLAMA_VISION_MODEL=qwen3-vl:8b in .env
   ```

## Environment Variables

Copy `.env.example` to `.env`:
- `APP_AI_MODE=http` (set `mock` to bypass FastAPI completely)
- `APP_AI_FASTAPI_BASE_URL=http://ai-service:8000` (use `http://localhost:8000` when running Spring Boot outside Docker)
- `OLLAMA_BASE_URL=http://host.docker.internal:11434`
- `OLLAMA_TEXT_MODEL=qwen3:8b`
- `OLLAMA_VISION_MODEL=qwen2.5vl:7b`
- `OLLAMA_TIMEOUT_SECONDS=120` (Spring Boot proxy timeout matches via `APP_AI_EXTRACT_TIMEOUT_MS=120000`)

## Running the Full Stack

```bash
docker compose up --build -d
```

Check health:
- FastAPI + Ollama model readiness: `GET http://localhost:8000/health`
- Spring Boot + DB + AI mode: `GET http://localhost:8080/api/v1/health`

## Graceful Fallback Behavior

- **Text queries:** If FastAPI/Ollama is unreachable or times out, Spring Boot falls back to `MockRuleBasedAiClient` and returns `aiStatus: "DEGRADED"`.
- **Scan & Add:** If `APP_AI_MODE=mock`, FastAPI is down, or the vision model is missing, both FastAPI and Spring Boot return a clearly labeled `DEGRADED_MOCK` draft with `warnings[]`. Extracted drafts are **never auto-saved** — officials review and edit fields first before clicking **Save to Records**.
