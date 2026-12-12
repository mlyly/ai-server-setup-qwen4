#!/usr/bin/env bash
# Download the Qwen4-35B-A3B GGUFs from unsloth/Qwen4-35B-A3B-GGUF into MODELS_DIR.
# Run on the server. Downloads resume if interrupted; re-running skips finished files.
#
# Usage: ./scripts/download-models.sh [quant-folder ...]
#   default: Q8_0 UD-Q4_K_XL  (what profiles split and triple use, ~96 GB)
#   e.g.:    ./scripts/download-models.sh UD-Q5_K_M
set -euo pipefail

REPO="unsloth/Qwen4-35B-A3B-GGUF"
cd "$(dirname "$0")/.."
MODELS_DIR="$(grep -E '^MODELS_DIR=' .env 2>/dev/null | cut -d= -f2- || true)"
MODELS_DIR="${MODELS_DIR:-/srv/models/Qwen4-35B-A3B-GGUF}"

QUANTS=("$@")
[ ${#QUANTS[@]} -eq 0 ] && QUANTS=(Q8_0 UD-Q4_K_XL)

HF_VENV="$HOME/.hf-cli"
if ! command -v hf >/dev/null; then
  if [ ! -x "${HF_VENV}/bin/hf" ]; then
    echo "Installing the Hugging Face CLI into ${HF_VENV} (needs python3-venv)..."
    python3 -m venv "${HF_VENV}"
    "${HF_VENV}/bin/pip" install -q -U "huggingface_hub[hf_transfer]"
  fi
  export PATH="${HF_VENV}/bin:$PATH"
fi
export HF_HUB_ENABLE_HF_TRANSFER=1 # faster parallel downloads

mkdir -p "${MODELS_DIR}"
echo "Free space in ${MODELS_DIR}:"; df -h "${MODELS_DIR}" | tail -1

INCLUDES=("mmproj-BF16.gguf")
for q in "${QUANTS[@]}"; do INCLUDES+=("${q}/*"); done

echo "Downloading ${INCLUDES[*]} from ${REPO} -> ${MODELS_DIR}"
hf download "${REPO}" --include "${INCLUDES[@]}" --local-dir "${MODELS_DIR}"

echo
echo "Done. First split parts (use these paths in .env, relative to MODELS_DIR):"
(cd "${MODELS_DIR}" && ls -1 */*-00001-of-*.gguf 2>/dev/null; ls -1 mmproj-*.gguf)
du -sh "${MODELS_DIR}"
