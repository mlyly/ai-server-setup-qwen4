#!/usr/bin/env bash
# Host-level GPU settings and sanity checks. Run with sudo on the server.
# Power limits cannot be set from inside containers.
set -euo pipefail

POWER_LIMIT_W="${POWER_LIMIT_W:-200}"

echo "== Driver (Volta needs the 580 branch or older) =="
nvidia-smi --query-gpu=index,name,driver_version --format=csv,noheader

echo "== Persistence mode + power limit ${POWER_LIMIT_W} W =="
nvidia-smi -pm 1
nvidia-smi -pl "${POWER_LIMIT_W}"

echo "== PCIe link width per GPU (expect x1) =="
nvidia-smi --query-gpu=index,pcie.link.gen.current,pcie.link.width.current --format=csv

echo "== Populated DIMMs (8 needed for full 8-channel bandwidth) =="
dmidecode -t memory | grep -E "^\s+(Locator|Size|Configured Memory Speed):" | grep -v "No Module" || true

echo "== Docker GPU runtime =="
docker run --rm --gpus all nvidia/cuda:12.8.1-base-ubuntu22.04 nvidia-smi -L
