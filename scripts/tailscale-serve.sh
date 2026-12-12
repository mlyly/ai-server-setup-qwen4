#!/usr/bin/env bash
# Expose Open WebUI and LiteLLM on the tailnet only, with HTTPS certs from Tailscale.
# Requires MagicDNS and HTTPS certificates enabled in the Tailscale admin console.
# The config persists across reboots (--bg). Undo with: tailscale serve reset
#
#   https://<host>.<tailnet>.ts.net/       -> Open WebUI   (127.0.0.1:3000)
#   https://<host>.<tailnet>.ts.net:8443/  -> LiteLLM API + /ui (127.0.0.1:4000)
set -euo pipefail

OPENWEBUI_PORT="${OPENWEBUI_PORT:-3000}"
LITELLM_PORT="${LITELLM_PORT:-4000}"

tailscale serve --bg --https=443  "http://127.0.0.1:${OPENWEBUI_PORT}"
tailscale serve --bg --https=8443 "http://127.0.0.1:${LITELLM_PORT}"
tailscale serve status
