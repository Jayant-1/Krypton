#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_PY="$SCRIPT_DIR/.venv/bin/python"
FRONTEND_DIR="$SCRIPT_DIR/frontend"

if [ ! -x "$VENV_PY" ] || [ ! -d "$FRONTEND_DIR/node_modules" ]; then
  echo "Project is not set up yet. Run 'bash setup.sh' first." >&2
  exit 1
fi

# Put background jobs in their own process groups so Ctrl+C kills reloader/Vite children too
set -m

BACKEND_PID=""
FRONTEND_PID=""

cleanup() {
  trap - INT TERM EXIT
  echo ""
  echo "==> Stopping Krypton..."
  for pid in "$BACKEND_PID" "$FRONTEND_PID"; do
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    fi
  done
  sleep 0.3
  for pid in "$BACKEND_PID" "$FRONTEND_PID"; do
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
    fi
  done
  wait 2>/dev/null || true
}

trap cleanup INT TERM EXIT

echo "==> Starting Krypton..."
echo "    Frontend:     http://localhost:5173"
echo "    API docs:     http://localhost:8000/docs"
echo "    Health check: http://localhost:8000/api/health"
echo "    Press Ctrl+C to stop both servers."
echo ""

(
  cd "$SCRIPT_DIR"
  exec "$VENV_PY" -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
) &
BACKEND_PID=$!

(
  cd "$FRONTEND_DIR"
  exec npm run dev
) &
FRONTEND_PID=$!

# Exit and clean up both servers as soon as either one exits
if wait -n "$BACKEND_PID" "$FRONTEND_PID" 2>/dev/null; then
  STATUS=0
else
  STATUS=$?
fi

exit "$STATUS"
