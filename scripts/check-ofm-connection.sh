#!/usr/bin/env bash
# Diagnose why OFM models are not showing in the Open WebUI selector:
#   key -> host reachability -> container reachability -> .env values.
# Usage: ./scripts/check-ofm-connection.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

OFM_DIR="${OFM_PROJECT_DIR:-../ofm-docker}"
ok()  { printf '  \033[32m[PASS]\033[0m %s\n' "$*"; }
bad() { printf '  \033[31m[FAIL]\033[0m %s\n' "$*"; }
info(){ printf '  \033[36m[..]\033[0m %s\n' "$*"; }

echo "== 1. OFM forwardKey =="
KEY=""
if [[ -f "$OFM_DIR/data/settings.json" ]]; then
  KEY="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("forwardKey",""))' \
      "$OFM_DIR/data/settings.json" 2>/dev/null || true)"
fi
if [[ -z "$KEY" ]]; then
  KEY="$(docker compose -f "$OFM_DIR/docker-compose.yml" exec -T ofm node -e \
    'console.log(JSON.parse(require("fs").readFileSync("/data/settings.json","utf8")).forwardKey)' 2>/dev/null || true)"
fi
if [[ -n "$KEY" ]]; then
  ok "key found: ${KEY:0:6}…${KEY: -4}"
else
  bad "no forwardKey. Start OFM first:  cd $OFM_DIR && docker compose up -d"
  exit 1
fi

echo
echo "== 2. Host: curl localhost:18900/v1/models =="
code="$(curl -s -o /tmp/ofm-models.json -w '%{http_code}' -m 5 \
  -H "Authorization: Bearer $KEY" http://localhost:18900/v1/models || true)"
if [[ "$code" == "200" ]]; then
  n="$(python3 -c 'import json;print(len(json.load(open("/tmp/ofm-models.json")).get("data",[])))' 2>/dev/null || echo "?")"
  ok "HTTP 200 — $n models listed by OFM"
else
  bad "HTTP $code (empty/non-200). OFM container: cd $OFM_DIR && docker compose ps"
fi

echo
echo "== 3. Open WebUI container -> host.docker.internal:18900 =="
if docker compose ps -q open-webui >/dev/null 2>&1 && [[ -n "$(docker compose ps -q open-webui)" ]]; then
  docker compose exec -T open-webui python3 - "$KEY" <<'PY' || true
import sys, json, urllib.request
key = sys.argv[1]
req = urllib.request.Request(
    "http://host.docker.internal:18900/v1/models",
    headers={"Authorization": f"Bearer {key}"})
try:
    with urllib.request.urlopen(req, timeout=5) as r:
        d = json.load(r)
    print(f"  \033[32m[PASS]\033[0m container reaches OFM via host-gateway: {len(d.get('data', []))} models")
except Exception as e:
    print(f"  \033[31m[FAIL]\033[0m container cannot reach host.docker.internal:18900 -> {e}")
    print("  Fix: put the host LAN IP in .env, e.g.")
    print("    OFM_BASE_URL=http://<LAN-IP>:18900/v1   (get it with: hostname -I)")
    print("  then: docker compose up -d open-webui")
PY
else
  info "open-webui container not running yet; start it: ./scripts/start.sh"
fi

echo
echo "== 4. Lab .env values =="
if [[ -f .env ]]; then
  grep -E '^OFM_(BASE_URL|API_KEY)=' .env | sed 's/OFM_API_KEY=.*/OFM_API_KEY=<set>/'
else
  bad ".env missing: cp .env.example .env && ./scripts/sync-ofm-key.sh"
fi

echo
echo "== Browser side, if tests above PASS but the selector is empty =="
cat <<'HINTS'
  1. Open WebUI -> avatar (bottom-left) -> Settings -> Connections
     (or Admin Settings -> External Connections -> OpenAI API).
  2. URL: http://host.docker.internal:18900/v1   Key: <forwardKey>
     Save, then hard-refresh the chat page (Ctrl+Shift+R).
  3. Still empty? Admin Settings -> Models -> confirm the external models'
     access is not restricted, and retry sync: ./scripts/sync-ofm-key.sh
HINTS
