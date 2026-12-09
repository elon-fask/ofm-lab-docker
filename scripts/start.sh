#!/usr/bin/env bash
# Start the unified OFM + Lab stack.
#   ./scripts/start.sh          OFM + chat (Open WebUI) + tasks (Vikunja)
#   ./scripts/start.sh --all     also start n8n + Windmill (automation profile)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "[start] created .env from .env.example"
fi

echo "[start] building + starting OFM + lab services..."
if [[ "${1:-}" == "--all" || "${1:-}" == "-a" ]]; then
  docker compose --profile automation up -d
else
  docker compose up -d
fi

sleep 4
echo
docker compose ps
echo
cat <<'URLS'
─────────────────────────────────────────────────────────────────────
  OFM API (backend)   http://localhost:18900/v1
  Open WebUI (chat)   http://localhost:3000
  Vikunja (tasks)     http://localhost:3456
  n8n (automation)    http://localhost:5678   (--all)
  Windmill (scripts)  http://localhost:8000   (--all)
─────────────────────────────────────────────────────────────────────
URLS
