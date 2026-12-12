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

mkdir -p "${MODELS_DIR}" || {
  echo "Cannot create ${MODELS_DIR}. Run: sudo mkdir -p ${MODELS_DIR} && sudo chown \$USER ${MODELS_DIR}"
  exit 1
}
echo "Free space in ${MODELS_DIR}:"; df -h "${MODELS_DIR}" | tail -1

INCLUDES=("mmproj-BF16.gguf")
for q in "${QUANTS[@]}"; do INCLUDES+=("${q}/*"); done
echo "Downloading ${INCLUDES[*]} from ${REPO} -> ${MODELS_DIR}"
# hf takes one pattern per --include, so repeat the flag
INCLUDE_ARGS=()
for i in "${INCLUDES[@]}"; do INCLUDE_ARGS+=(--include "$i"); done

if command -v hf >/dev/null; then
  hf download "${REPO}" "${INCLUDE_ARGS[@]}" --local-dir "${MODELS_DIR}"
else
  # No local hf CLI: run it in a throwaway container (no apt/pip on the host).
  # Runs as your user so the files are not owned by root. HF_TOKEN is passed if set.
  echo "(hf CLI not found on host; using a temporary python container)"
  docker run --rm \
    --user "$(id -u):$(id -g)" \
    -e HOME=/tmp -e HF_TOKEN \
    -v "${MODELS_DIR}:/models" \
    python:3.12-slim \
    sh -c 'pip install -q --user --no-warn-script-location -U huggingface_hub &&
           /tmp/.local/bin/hf download "$0" "$@" --local-dir /models' \
    "${REPO}" "${INCLUDE_ARGS[@]}"
fi

echo
echo "Done. First split parts (use these paths in .env, relative to MODELS_DIR):"
(cd "${MODELS_DIR}" && ls -1 */*-00001-of-*.gguf 2>/dev/null; ls -1 mmproj-*.gguf)
du -sh "${MODELS_DIR}"
