#!/usr/bin/env bash
# Build a llama.cpp server image for Tesla V100 (Volta, sm_70).
# CUDA 13 dropped Volta, so stay on CUDA 12.x.
#
# Usage: ./scripts/build-image.sh                 # builds current master
#        LLAMA_CPP_REF=<tag> ./scripts/build-image.sh
#   Qwen4 needs llama.cpp from ggml-org/llama.cpp#33626 onwards. Once a working
#   build is found, pin its release tag for reproducible rebuilds.
set -euo pipefail

LLAMA_CPP_REF="${LLAMA_CPP_REF:-master}"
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
