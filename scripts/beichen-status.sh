#!/usr/bin/env bash
set -uo pipefail

API_URL="https://api.beichenapi.com/v1"
API_KEY="" # Fill this or set env var BEICHEN_API_KEY

# Colors
B=$'\033[1m' G=$'\033[32m' Y=$'\033[33m' R=$'\033[31m' C=$'\033[36m' M=$'\033[35m' N=$'\033[0m'
ok() { printf "${G}[✓]${N} %-30s %s\n" "$1" "$2"; }
warn() { printf "${Y}[⚠]${N} %-30s %s\n" "$1" "$2"; }
down() { printf "${R}[✗]${N} %-30s %s\n" "$1" "$2"; }
info() { printf "${C}[i]${N} %s\n" "$*"; }

# Load key
if [[ -z "$API_KEY" ]]; then
  API_KEY="${BEICHEN_API_KEY:-}"
fi
if [[ -z "$API_KEY" ]]; then
  echo ""
  echo "${B}BeichenAPI — Channel & Model Manager${N}"
  echo "========================================"
  echo ""
  read -s -p "Enter your BeichenAPI key (sk-...): " API_KEY
  echo ""
fi

echo ""
echo "${B}╔══════════════════════════════════════════════════════════════╗${N}"
echo "${B}║          BeichenAPI — Model Status & Selector                ║${N}"
echo "${B}╚══════════════════════════════════════════════════════════════╝${N}"
echo ""
info "Endpoint: $API_URL"
info "Fetching models..."

MODELS=$(curl -s -H "Authorization: Bearer $API_KEY" "$API_URL/models")

if ! echo "$MODELS" | grep -q '"id"'; then
  down "Connection failed" "Check API key or network"
  exit 1
fi

# Parse and group models
echo ""
echo "${B}📋 AVAILABLE MODELS BY PROVIDER:${N}"
echo "----------------------------------------"

# Claude
echo "${M}Anthropic / Claude:${N}"
echo "$MODELS" | python3 -c "
import sys, json
data = json.load(sys.stdin)
ids = [m['id'] for m in data['data'] if 'claude' in m['id'].lower()]
for i in ids: print(f'  ✓ {i}')
" 2>/dev/null || echo "  (check manually)"

# OpenAI / GPT
echo ""
echo "${G}OpenAI / GPT:${N}"
echo "$MODELS" | python3 -c "
import sys, json
data = json.load(sys.stdin)
ids = [m['id'] for m in data['data'] if any(x in m['id'].lower() for x in ['gpt', 'dall-e', 'o1', 'o3'])]
for i in ids: print(f'  ✓ {i}')
" 2>/dev/null || echo "  (check manually)"

echo ""
info "💡 TIPS FROM YOUR MONITOR PAGE:"
echo "  • ✅ [CC3] 富哥专属满血CC — Claude Opus — OK, Avail: 91.51% — PREFERRED"
echo "  • ✅ [G2] GPT稳定分组024 — GPT-4.2 — OK, Avail: 90.59% — PREFERRED"
echo "  • ✅ [G3] GPTpromax号池 — GPT-4.1 — OK, Avail: 99.55% — FASTEST"
echo "  • ⚠️ [CC1/CC2] — Currently DOWN — avoid these for now"
echo ""
info "📌 RECOMMENDATION:"
echo "  Daily driver: claude-opus-4-8  (via CC3 channel)"
echo "  Fast backup:  gpt-4.1         (via G3 channel, 99.55% uptime)"
echo "  Budget:       gpt-6.1-sol     (via G1 channel, 82.88% avail)"
echo ""
info "🔗 Add to Open WebUI anytime — just use:"
echo "  API URL: $API_URL"
echo "  Key:     your sk-... key"
echo ""
info "Monitor status anytime: https://beichenapi.com/monitor"
echo ""
