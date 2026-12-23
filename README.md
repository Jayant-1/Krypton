# Krypton

Krypton is an AI research assistant that searches **arXiv** and **OpenAlex**, ranks papers, and generates plain-English summaries, structured insights, research gap analysis, and topic suggestions using **Google Gemini**.

## Prerequisites

- **Python 3.11+** (3.11 or 3.12 recommended)
- **Node.js 20+** (includes `npm`)

## Quick Start (One Command)

Run from the project root to install the backend, create `.env`, install the frontend, and start both servers:

### Linux

```bash
bash setup.sh --start
```

### Windows (PowerShell)

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Start
```

> Want to install without starting? Drop `--start` (Linux) or `-Start` (Windows).

## Starting Later

| OS | Command |
| --- | --- |
| **Linux** | `bash start.sh` |
| **Windows (PowerShell)** | `powershell -ExecutionPolicy Bypass -File .\start.ps1` |

Press `Ctrl+C` in the terminal to stop both servers.

## Open in Browser

| Service | URL |
| --- | --- |
| Frontend | http://localhost:5173 |
| API Docs (Swagger) | http://localhost:8000/docs |
| Health Check | http://localhost:8000/api/health |

## Enable AI Features (Optional)

Search, ranking, accounts, profiles, and history work immediately **without** any API key.

To enable AI summaries, structured insights, research gap analysis, and topic suggestions, open `.env`, set your key, and restart the app:

```env
GEMINI_API_KEY=your_gemini_api_key
```

`SEMANTIC_SCHOLAR_API_KEY` is optional (Krypton falls back to OpenAlex for free). `SECRET_KEY` is generated automatically during setup.

<details>
<summary><strong>Manual Setup (optional)</strong></summary>

### Backend

```bash
python3 -m venv .venv
source .venv/bin/activate        # Windows PowerShell: .\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
cp .env.example .env             # Windows PowerShell: Copy-Item .env.example .env
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Replace `SECRET_KEY` in `.env` with a random value (for example: `python -c "import secrets; print(secrets.token_hex(32))"`).

### Frontend

```bash
cd frontend
npm install
npm run dev
```

No `frontend/.env` is needed locally; the frontend defaults to `http://localhost:8000`.

</details>

## Docker (Backend Only)

```bash
docker compose up --build
```

The containerized backend listens on http://localhost:8000 (`http://localhost:8000/api/health`).

## Troubleshooting

- **`python3-venv` / `ensurepip` missing (Linux):** Install it with `sudo apt update && sudo apt install python3-venv` (Debian/Ubuntu), then re-run `bash setup.sh`.
- **PowerShell blocks running scripts (Windows):** Use `powershell -ExecutionPolicy Bypass -File .\setup.ps1 -Start` (exact command above).
- **Python `pip install` fails on Python 3.14:** Install Python 3.12 (`winget install Python.Python.3.12` on Windows or via your distro on Linux) and re-run setup.
- **Port `8000` or `5173` already in use:** Stop the other process using that port before starting Krypton.
- **"Gemini unavailable" in UI:** Add a valid `GEMINI_API_KEY` to `.env` and restart the server.

## Overview

### Core Features
- Unified search across arXiv and OpenAlex with citation enrichment
- Weighted ranking (TF-IDF relevance, recency, citations, optional profile interests)
- On-demand Gemini summaries, structured insights (`problem`, `method`, `result`, `limitation`), gap clusters, and topic suggestions
- JWT auth, persisted user profiles, in-memory TTL cache, and SQLite history (`research_agent.db`)

### Tech Stack
- **Backend:** FastAPI, SQLAlchemy (async) + SQLite, scikit-learn, `google-genai`
- **Frontend:** React 19 (Vite), Tailwind CSS, Framer Motion

### Ranking Logic
- Default: `0.40 * relevance + 0.30 * recency + 0.30 * citation`
- Personalized (with user interests): `0.30 * relevance + 0.25 * recency + 0.20 * citation + 0.25 * interest_match`
- When `prefer_recent=true`, recency weight is boosted.

### Project Structure
```text
Krypton/
├── app/                 # FastAPI backend (routers, services, models, DB)
├── frontend/            # React + Vite frontend
├── setup.sh / start.sh    # Linux setup & start scripts
├── setup.ps1 / start.ps1  # Windows PowerShell setup & start scripts
├── .env.example           # Environment variable template
├── requirements.txt       # Backend dependencies
├── Dockerfile
└── docker-compose.yml     # Backend container (port 8000)
```
