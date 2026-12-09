#!/usr/bin/env bash
# Pull the OFM local API key (forwardKey) from the sibling ofm-docker project,
# write it into this project's .env, and reload Open WebUI.
#
#   ./scripts/sync-ofm-key.sh
#
# Override the OFM project location:
#   OFM_PROJECT_DIR=/path/to/ofm-docker ./scripts/sync-ofm-key.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

OFM_DIR="${OFM_PROJECT_DIR:-../ofm-docker}"
SETTINGS="$OFM_DIR/data/settings.json"

KEY=""
if [[ -f "$SETTINGS" ]]; then
  KEY="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("forwardKey",""))' "$SETTINGS" 2>/dev/null || true)"
fi

# Fallback: read it from the running OFM container directly.
if [[ -z "$KEY" ]]; then
  KEY="$(docker compose -f "$OFM_DIR/docker-compose.yml" exec -T ofm node -e \
    'console.log(JSON.parse(require("fs").readFileSync("/data/settings.json","utf8")).forwardKey)' 2>/dev/null || true)"
fi

if [[ -z "$KEY" ]]; then
  echo "[sync] ERROR: no forwardKey found in $SETTINGS and container query failed."
  echo "[sync] Start the OFM stack first (docker compose up -d in $OFM_DIR), then rerun."
  exit 1
fi

[[ -f .env ]] || cp .env.example .env

python3 - "$KEY" <<'PY'
import sys, pathlib
key = sys.argv[1]
p = pathlib.Path(".env")
lines = p.read_text().splitlines() if p.exists() else []
keep, seen = [], set()
for line in lines:
    if line.startswith("OFM_API_KEY="):
        keep.append(f"OFM_API_KEY={key}"); seen.add("OFM_API_KEY")
    elif line.startswith("OFM_BASE_URL="):
        keep.append("OFM_BASE_URL=http://host.docker.internal:18900/v1"); seen.add("OFM_BASE_URL")
    else:
        keep.append(line)
if "OFM_API_KEY" not in seen: keep.append(f"OFM_API_KEY={key}")
if "OFM_BASE_URL" not in seen: keep.append("OFM_BASE_URL=http://host.docker.internal:18900/v1")
p.write_text("\n".join(keep) + "\n")
PY

masked="${KEY:0:6}…${KEY: -4}"
echo "[sync] OFM_API_KEY=$masked written to .env"

# Recreate Open WebUI so it picks up the new key (env changes need a recreate).
docker compose up -d --force-recreate open-webui
echo "[sync] Open WebUI reloaded: http://localhost:3000"
