#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$SCRIPT_DIR/.venv"
VENV_PY="$VENV_DIR/bin/python"
ENV_FILE="$SCRIPT_DIR/.env"
ENV_EXAMPLE="$SCRIPT_DIR/.env.example"
FRONTEND_DIR="$SCRIPT_DIR/frontend"
START_AFTER=0

for arg in "$@"; do
  case "$arg" in
    --start)
      START_AFTER=1
      ;;
    -h|--help)
      echo "Usage: bash setup.sh [--start]"
      echo "  --start   Start both backend and frontend right after setup."
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: bash setup.sh [--start]" >&2
      exit 1
      ;;
  esac
done

echo "==> Krypton setup (Linux)"

# 1. Find Python 3.11+ (prefer 3.11/3.12 for best wheel compatibility)
PYTHON_BIN=""
for candidate in python3.11 python3.12 python3.13 python3 python; do
  if command -v "$candidate" >/dev/null 2>&1; then
    if "$candidate" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 11) else 1)' >/dev/null 2>&1; then
      PYTHON_BIN="$(command -v "$candidate")"
      break
    fi
  fi
done

if [ -z "$PYTHON_BIN" ]; then
  echo "Error: Python 3.11+ is required but was not found on PATH." >&2
  echo "Install it via your package manager, e.g.:" >&2
  echo "  Ubuntu/Debian: sudo apt update && sudo apt install python3 python3-venv python3-pip" >&2
  echo "  Fedora:        sudo dnf install python3" >&2
  echo "  Arch:          sudo pacman -S python" >&2
  exit 1
fi

PY_VERSION="$("$PYTHON_BIN" -c 'import sys; print(f"{sys.version_info[0]}.{sys.version_info[1]}")')"
PY_MINOR="$("$PYTHON_BIN" -c 'import sys; print(sys.version_info[1])')"
echo "    Using Python $PY_VERSION ($PYTHON_BIN)"
if [ "$PY_MINOR" -ge 14 ]; then
  echo "    Note: Python 3.11 or 3.12 is recommended for best package compatibility."
fi

# Ensure venv + ensurepip are available
if ! "$PYTHON_BIN" -c 'import venv, ensurepip' >/dev/null 2>&1; then
  echo "Error: Python venv support (ensurepip) is missing for $PYTHON_BIN." >&2
  echo "Install it and re-run setup:" >&2
  echo "  Ubuntu/Debian: sudo apt update && sudo apt install python3-venv" >&2
  echo "  Fedora:        sudo dnf install python3-pip" >&2
  echo "  Arch:          sudo pacman -S python" >&2
  exit 1
fi

# 2. Check Node.js and npm
if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
  echo "Error: Node.js (20+) and npm are required but were not found on PATH." >&2
  echo "Install Node.js LTS from https://nodejs.org/ or your package manager." >&2
  exit 1
fi

NODE_VERSION="$(node --version)"
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
echo "    Using Node.js $NODE_VERSION and npm $(npm --version)"
if [ "$NODE_MAJOR" -lt 20 ]; then
  echo "    Warning: Node.js 20+ is recommended (found $NODE_VERSION)."
fi

# 3. Create or repair root .venv
if [ -d "$VENV_DIR" ]; then
  if ! [ -x "$VENV_PY" ] || ! "$VENV_PY" -c 'import sys' >/dev/null 2>&1; then
    echo "==> Existing .venv looks broken; recreating..."
    rm -rf "$VENV_DIR"
  fi
fi

if [ ! -d "$VENV_DIR" ]; then
  echo "==> Creating virtual environment at .venv..."
  "$PYTHON_BIN" -m venv "$VENV_DIR"
else
  echo "==> Reusing existing .venv"
fi

# 4. Install backend dependencies
echo "==> Installing backend dependencies..."
"$VENV_PY" -m pip install --disable-pip-version-check --upgrade pip
if ! "$VENV_PY" -m pip install --disable-pip-version-check -r "$SCRIPT_DIR/requirements.txt"; then
  echo "" >&2
  echo "Error: Failed to install Python dependencies from requirements.txt." >&2
  if [ "$PY_MINOR" -ge 14 ]; then
    echo "Tip: Python $PY_VERSION may lack prebuilt wheels for pinned packages (e.g., bcrypt==4.0.1)." >&2
    echo "     Install Python 3.11 or 3.12 and re-run 'bash setup.sh'." >&2
  fi
  exit 1
fi

# 5. Create .env from .env.example (never overwrite existing .env)
if [ ! -f "$ENV_FILE" ]; then
  echo "==> Creating .env from .env.example with a generated SECRET_KEY..."
  cp "$ENV_EXAMPLE" "$ENV_FILE"
  "$VENV_PY" - "$ENV_FILE" <<'PY'
from pathlib import Path
import secrets
import sys

env_path = Path(sys.argv[1])
text = env_path.read_text(encoding="utf-8")
placeholder = "SECRET_KEY=replace-with-a-random-secret"
new_line = f"SECRET_KEY={secrets.token_hex(32)}"
if placeholder in text:
    text = text.replace(placeholder, new_line, 1)
env_path.write_text(text, encoding="utf-8")
PY
else
  echo "==> Keeping existing .env"
fi

# 6. Install frontend dependencies
echo "==> Installing frontend dependencies..."
(cd "$FRONTEND_DIR" && npm install --no-audit --no-fund)

echo ""
echo "Setup complete!"
echo "  Frontend:     http://localhost:5173"
echo "  API docs:     http://localhost:8000/docs"
echo "  Health check: http://localhost:8000/api/health"
echo ""
echo "Optional: add GEMINI_API_KEY in .env to enable AI summaries, insights, gaps, and topics."

if [ "$START_AFTER" -eq 1 ]; then
  echo ""
  exec bash "$SCRIPT_DIR/start.sh"
fi

echo "Start the app anytime with: bash start.sh"
