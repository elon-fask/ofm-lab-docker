#!/usr/bin/env bash
# Recovery: stop -> fix ./data ownership/permissions from inside the containers
# (host chmod fails on files created by the container uid) -> start.
#   ./scripts/reset.sh          OFM + chat + tasks
#   ./scripts/reset.sh --all    also automation profile
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "[reset] stopping..."
docker compose --profile automation down || true

mkdir -p ./data/ofm ./data/open-webui ./data/vikunja ./data/n8n ./data/windmill ./data/windmill-pg

echo "[reset] fixing permissions inside containers..."
docker compose run --rm --entrypoint sh ofm \
  -c 'chmod -R a+rwx /data 2>/dev/null || true' || true
docker compose run --rm --entrypoint sh open-webui \
  -c 'chmod -R a+rwx /app/backend/data 2>/dev/null || true' || true
docker compose run --rm --user root --entrypoint sh n8n \
  -c 'chown -R node:node /home/node/.n8n 2>/dev/null || true; chmod -R u+rwX /home/node/.n8n 2>/dev/null || true' || true
docker compose run --rm --user root --entrypoint sh vikunja \
  -c 'touch /app/vikunja.db; chmod 666 /app/vikunja.db 2>/dev/null || true' || true
docker compose run --rm --user root --entrypoint sh windmill-db \
  -c 'chown -R 999:999 /var/lib/postgresql/data 2>/dev/null || true; chmod -R u+rwX /var/lib/postgresql/data 2>/dev/null || true' || true

if [[ "${1:-}" == "--all" || "${1:-}" == "-a" ]]; then
  echo "[reset] starting with automation profile..."
  docker compose --profile automation up -d
else
  echo "[reset] starting OFM + chat + tasks..."
  docker compose up -d
fi

sleep 5
echo
docker compose ps || true
