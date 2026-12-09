#!/usr/bin/env bash
# Stop all lab + OFM containers (data kept under ./data).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
docker compose --profile automation stop
echo "[stop] containers stopped; data kept in ./data"
docker compose ps || true
