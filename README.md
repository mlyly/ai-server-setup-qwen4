# Qwen4-35B-A3B on 3× Tesla V100 32GB

Docker Compose stack for serving Qwen4-35B-A3B (MoE) on a Gigabyte G431-MM1:
3× V100 32GB on PCIe Gen3 **x1** links, AMD EPYC 7352, 128 GB RAM.

```
Tailscale (HTTPS) ──► Open WebUI :3000 ──┐
                 └──► LiteLLM :4000 ◄────┘──► PostgreSQL (keys, usage, spend logs)
                           │
                           ▼
             llama.cpp backends (profile split | triple)
```

## Design constraints

- **x1 PCIe links (~1 GB/s):** no tensor or expert parallelism. Only layer split
  (small activations cross the bus) or independent per-GPU instances.
- **Volta (sm_70):** no BF16/FP8/FlashAttention-2/Marlin, so llama.cpp GGUF is the
  best-performing engine here. CUDA 13 dropped Volta: the image is built on CUDA 12.x,
  and the host driver must stay on the 580 branch.
- **EPYC 7352 (24 cores, 8-channel DDR4):** CPU expert offload is usable for small
  amounts, but only with all 8 memory channels populated.

## GPU profiles

Set `COMPOSE_PROFILES` in `.env` to exactly one value. It picks both the backends and
the matching LiteLLM config.

| Profile | GPU 0 | GPU 1 | GPU 2 | Model names |
|---|---|---|---|---|
| `split` | Q8_0, layer split | (same) | Q5_K_M fast lane | `qwen4-q8`, `qwen4-fast` |
| `triple` | Q8_0 + CPU experts | Q8_0 + CPU experts | Q8_0 + CPU experts | `qwen4` (load-balanced) |

`split` is the default recommendation. Use `triple` for many concurrent users.

## Setup (on the server)

```bash
# 1. Host: driver 580 branch, nvidia-container-toolkit, Tailscale; then
sudo nvidia-ctk runtime configure --runtime=docker && sudo systemctl restart docker
sudo ./scripts/host-setup.sh                      # checks + power limit
sudo cp scripts/qwen4-gpu-tune.service /etc/systemd/system/
sudo systemctl enable --now qwen4-gpu-tune        # persist power limit across reboots

# 2. llama.cpp image (pick a release that supports Qwen4)
LLAMA_CPP_REF=<tag> ./scripts/build-image.sh

# 3. Config
cp .env.example .env
./scripts/gen-secrets.sh                          # paste output into .env
$EDITOR .env                                      # model filenames, WEBUI_URL, profile

# 4. Start everything
docker compose up -d
docker compose ps                                 # backends take a few minutes to load

# 5. Expose on the tailnet (HTTPS via Tailscale certs)
sudo ./scripts/tailscale-serve.sh
```

Then:

1. Open `https://<host>.<tailnet>.ts.net/` and **sign up immediately**: the first
   account becomes the Open WebUI admin. Then set `OPENWEBUI_ENABLE_SIGNUP=false` in
   `.env` and run `docker compose up -d` (or invite users from the admin panel).
2. Give Open WebUI its own LiteLLM key so its usage is tracked separately:
   ```bash
   ./scripts/create-litellm-key.sh open-webui     # put output in OPENWEBUI_LITELLM_KEY
   docker compose up -d open-webui
   ```
   Note: Open WebUI stores connection settings in its DB after first start. If the key
   doesn't change, update it in Admin Settings → Connections.
3. Create one key per other client the same way (`create-litellm-key.sh laptop`) and
   use the master key only for administration.

## Endpoints (tailnet only)

| URL | What |
|---|---|
| `https://<host>.<tailnet>.ts.net/` | Open WebUI |
| `https://<host>.<tailnet>.ts.net:8443/v1` | OpenAI-compatible API (LiteLLM), use a virtual key |
| `https://<host>.<tailnet>.ts.net:8443/ui` | LiteLLM admin UI: keys, usage, spend logs |

Nothing listens on the LAN: Docker publishes ports only on `127.0.0.1`, and
`tailscale serve` forwards tailnet traffic to them. Postgres and the llama.cpp
backends are reachable only inside the Compose network.

Example client call:
```bash
curl https://<host>.<tailnet>.ts.net:8443/v1/chat/completions \
  -H "Authorization: Bearer sk-<virtual-key>" -H "Content-Type: application/json" \
  -d '{"model": "qwen4-q8", "messages": [{"role": "user", "content": "Hello"}]}'
```

## Usage analytics

LiteLLM writes every request (key, model, prompt/completion tokens, latency) to
PostgreSQL. View it in the LiteLLM admin UI, or query directly:

```bash
docker compose exec postgres psql -U litellm -d litellm -c '
  SELECT date_trunc($$day$$, "startTime") AS day, model, api_key,
         count(*) AS requests, sum(prompt_tokens) AS prompt, sum(completion_tokens) AS completion
  FROM "LiteLLM_SpendLogs" GROUP BY 1,2,3 ORDER BY 1 DESC;'
```

Per-user attribution: Open WebUI forwards `X-OpenWebUI-User-Email`, and LiteLLM records
it as the end user (`user_header_name` in the LiteLLM configs). Costs are set to 0 since
the models are local; token counts are what matter.

Backup: `docker compose exec postgres pg_dump -U litellm litellm > litellm-$(date +%F).sql`

## Switching profiles

```bash
docker compose down                               # volumes (DB, Open WebUI data) are kept
$EDITOR .env                                      # COMPOSE_PROFILES=triple
docker compose up -d
```

## Tuning

- `TRIPLE_CPU_MOE`: raise until each Q8 copy loads without CUDA OOM, then stop.
  Every extra layer of experts on the CPU costs generation speed.
- `--no-op-offload` (in `triple`) stops llama.cpp from copying CPU experts to the GPU
  for prompt batches, which would take seconds per batch over x1.
- `cpuset` in `triple` assumes cores 0–23 are physical; check with `lscpu -e`.
- Benchmark before committing to a profile:
  `docker run --rm --gpus '"device=2"' -v /srv/models:/models --entrypoint /app/llama-bench llama-cpp-volta:server -m /models/<file>.gguf -fa 1`
  (the `server` image may not include `llama-bench`; build with `--target full` if so).

## Status

Compose config validated for both profiles. Not yet run on the target hardware. Model
filenames, context sizes and offload counts are starting points.
