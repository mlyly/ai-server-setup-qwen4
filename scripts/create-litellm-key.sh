#!/usr/bin/env bash
# Create a LiteLLM virtual key, so each client (Open WebUI, scripts, a laptop)
# shows up separately in usage analytics and can be revoked on its own.
#
# Usage: ./scripts/create-litellm-key.sh <alias>    e.g. open-webui
# Run on the server from the repo root (reads LITELLM_MASTER_KEY from .env).
set -euo pipefail

ALIAS="${1:?usage: $0 <alias>}"
cd "$(dirname "$0")/.."
MASTER_KEY="$(grep -E '^LITELLM_MASTER_KEY=' .env | cut -d= -f2-)"
PORT="$(grep -E '^LITELLM_PORT=' .env | cut -d= -f2- || true)"
PORT="${PORT:-4000}"

curl -sf -X POST "http://127.0.0.1:${PORT}/key/generate" \
  -H "Authorization: Bearer ${MASTER_KEY}" \
  -H "Content-Type: application/json" \
  -d "{\"key_alias\": \"${ALIAS}\"}" |
  python3 -c 'import json,sys; print(json.load(sys.stdin)["key"])'
