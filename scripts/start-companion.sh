#!/bin/bash
# Start palmier-companion if not already running.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPANION_DIR="${PALMIER_COMPANION_DIR:-$(dirname "$ROOT")/palmier-companion}"
PORT="${PALMIER_COMPANION_PORT:-8787}"
HOST="${PALMIER_COMPANION_HOST:-127.0.0.1}"
PID_FILE="$ROOT/.build/palmier-companion.pid"
LOG_FILE="$ROOT/.build/palmier-companion.log"

mkdir -p "$ROOT/.build"

if curl -sf "http://${HOST}:${PORT}/health" >/dev/null 2>&1; then
  echo "==> palmier-companion already running on http://${HOST}:${PORT}"
  exit 0
fi

if [ ! -d "$COMPANION_DIR" ]; then
  echo "!! palmier-companion not found at $COMPANION_DIR" >&2
  echo "   Clone or set PALMIER_COMPANION_DIR" >&2
  exit 1
fi

if [ ! -f "$COMPANION_DIR/.env" ]; then
  echo "!! Missing $COMPANION_DIR/.env — run: cp .env.example .env" >&2
  exit 1
fi

if [ ! -d "$COMPANION_DIR/node_modules" ]; then
  echo "==> Installing palmier-companion dependencies"
  (cd "$COMPANION_DIR" && npm install)
fi

echo "==> Starting palmier-companion from $COMPANION_DIR"
(
  cd "$COMPANION_DIR"
  nohup npm run dev >>"$LOG_FILE" 2>&1 &
  echo $! >"$PID_FILE"
)

for _ in $(seq 1 30); do
  if curl -sf "http://${HOST}:${PORT}/health" >/dev/null 2>&1; then
    echo "==> palmier-companion ready at http://${HOST}:${PORT}"
    exit 0
  fi
  sleep 0.5
done

echo "!! palmier-companion failed to start — see $LOG_FILE" >&2
exit 1
