#!/usr/bin/env bash
# Status: containers, listening ports, OFM reachability.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "== containers =="
docker compose ps || true

echo
echo "== host ports =="
for p in 3000 3456 5678 8000 18900; do
  if (command -v ss >/dev/null && ss -ltn "sport = :$p" 2>/dev/null | grep -q ":$p") \
  || (command -v lsof >/dev/null && lsof -iTCP:$p -sTCP:LISTEN >/dev/null 2>&1); then
    echo "  :$p LISTENING"
  else
    echo "  :$p free"
  fi
done

echo
echo "== OFM models (backend) =="
KEY="$(python3 - <<'PY' 2>/dev/null || true
import json, os
p = os.environ.get("OFM_SETTINGS", "../ofm-docker/data/settings.json")
try:
    print(json.load(open(p)).get("forwardKey", ""))
except Exception:
    print("")
PY
)"
if [[ -n "${KEY:-}" ]]; then
  curl -fsS -m 5 -H "Authorization: Bearer $KEY" http://localhost:18900/v1/models \
    | python3 -c 'import json,sys; d=json.load(sys.stdin); print("  models:", len(d.get("data", [])))' \
    || echo "  OFM not responding yet"
else
  echo "  no OFM key found in ../ofm-docker/data/settings.json"
fi
