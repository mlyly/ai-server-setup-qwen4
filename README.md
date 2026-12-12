# Qwen4-35B-A3B on 3× Tesla V100 32GB

Docker Compose setup for serving Qwen4-35B-A3B (MoE) with llama.cpp on a
Gigabyte G431-MM1: 3× V100 32GB on PCIe Gen3 **x1** links, AMD EPYC 7352, 128 GB RAM.

## Design constraints

- **x1 PCIe links (~1 GB/s):** no tensor or expert parallelism. Only layer split
  (small activations cross the bus) or independent per-GPU instances.
- **Volta (sm_70):** no BF16/FP8/FlashAttention-2/Marlin, so llama.cpp GGUF is the
  best-performing engine here. CUDA 13 dropped Volta: the image is built on CUDA 12.x,
  and the host driver must stay on the 580 branch.
- **EPYC 7352 (24 cores, 8-channel DDR4):** CPU expert offload is usable for small
  amounts, but only with all 8 memory channels populated.

## Profiles (run one at a time)

| Profile | GPU 0 | GPU 1 | GPU 2 | Endpoint models |
|---|---|---|---|---|
| `split` | Q8_0, layer split | (same) | Q5_K_M fast lane | `qwen4-q8`, `qwen4-fast` |
| `triple` | Q8_0 + CPU experts | Q8_0 + CPU experts | Q8_0 + CPU experts | `qwen4` (load-balanced) |

`split` is the default recommendation. Use `triple` for many concurrent users.

## Setup

```bash
# 1. Host: driver 580 branch, nvidia-container-toolkit, then
sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker
sudo ./scripts/host-setup.sh                      # checks + power limit
sudo cp scripts/qwen4-gpu-tune.service /etc/systemd/system/
sudo systemctl enable --now qwen4-gpu-tune        # persist power limit across reboots

# 2. Image (pick a llama.cpp release that supports Qwen4)
LLAMA_CPP_REF=<tag> ./scripts/build-image.sh

# 3. Config: put GGUFs in MODELS_DIR, set filenames
cp .env.example .env && $EDITOR .env

# 4. Run
docker compose --profile split up -d              # or: --profile triple
docker compose logs -f
curl localhost:4000/v1/models
```

To switch profiles, bring the current one down first:
`docker compose --profile split down`.

## Tuning

- `TRIPLE_CPU_MOE`: raise until each Q8 copy loads without CUDA OOM, then stop.
  Every extra layer of experts on the CPU costs generation speed.
- `--no-op-offload` (in `triple`) stops llama.cpp from copying CPU experts to the GPU
  for prompt batches, which would take seconds per batch over x1.
- `cpuset` in `triple` assumes cores 0–23 are physical; check with `lscpu -e`.
- Benchmark before committing to a profile:
  `docker run --rm --gpus '"device=2"' -v /srv/models:/models --entrypoint /app/llama-bench llama-cpp-volta:server -m /models/<file>.gguf -fa 1`
  (the `server` image may not include `llama-bench`; build with `--target full` if so).

## Security

Only LiteLLM publishes a port (4000). The llama.cpp backends are reachable only inside
the Compose network. If port 4000 is reachable beyond this machine, set
`LITELLM_MASTER_KEY` in `.env` and uncomment the `environment` block in
`docker-compose.yml`.

## Status

Not yet tested on the target hardware. Model filenames, context sizes and offload counts
are starting points.
