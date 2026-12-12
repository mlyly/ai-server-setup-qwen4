#!/usr/bin/env bash
# Print fresh secrets for .env. Paste them in; don't regenerate LITELLM_SALT_KEY later.
set -euo pipefail

echo "POSTGRES_PASSWORD=$(openssl rand -hex 24)"
echo "LITELLM_MASTER_KEY=sk-$(openssl rand -hex 24)"
echo "LITELLM_SALT_KEY=sk-$(openssl rand -hex 24)"
echo "LITELLM_UI_PASSWORD=$(openssl rand -hex 12)"
echo "WEBUI_SECRET_KEY=$(openssl rand -hex 32)"
