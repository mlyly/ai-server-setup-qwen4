#!/usr/bin/env bash
# Build a llama.cpp server image for Tesla V100 (Volta, sm_70).
# CUDA 13 dropped Volta, so stay on CUDA 12.x.
#
# Usage: LLAMA_CPP_REF=<release-tag> ./scripts/build-image.sh
#   LLAMA_CPP_REF must be a llama.cpp release that supports the Qwen4 architecture.
set -euo pipefail

LLAMA_CPP_REF="${LLAMA_CPP_REF:?set LLAMA_CPP_REF to a llama.cpp release tag with Qwen4 support}"
CUDA_VERSION="${CUDA_VERSION:-12.8.1}"
IMAGE="${LLAMA_IMAGE:-llama-cpp-volta:server}"

docker build \
  -t "${IMAGE}" \
  -f .devops/cuda.Dockerfile \
  --target server \
  --build-arg CUDA_VERSION="${CUDA_VERSION}" \
  --build-arg CUDA_DOCKER_ARCH=70 \
  "https://github.com/ggml-org/llama.cpp.git#${LLAMA_CPP_REF}"

echo "Built ${IMAGE} from llama.cpp ${LLAMA_CPP_REF} (CUDA ${CUDA_VERSION}, sm_70)"
