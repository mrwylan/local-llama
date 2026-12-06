# local-llama

Developer-first local LLM inference stack built on **llama-swap** and **llama-server** (`llama.cpp`), tuned for **16 GB VRAM** GPUs in WSL2 / Linux.

Exposes a single OpenAI-compatible endpoint (`http://localhost:8080/v1`) that automatically hot-swaps local GGUF models on demand and routes cloud fallback models (e.g. OpenRouter) through the same API.

## Architecture

- **Single container:** Uses `ghcr.io/mostlygeek/llama-swap:cuda` (includes both `llama-swap` and `llama-server`).
- **Modular configuration:**
  - `config/base.yaml` — Global settings and reusable 16 GB VRAM flags (Flash Attention, Q8_0 KV-cache, Jinja tool-calling).
  - `config/models.yaml` — Local model definitions (auto-downloaded via Hugging Face `-hf` or local `.gguf` files in `models/`).
  - `config/peers.yaml` — External OpenAI-compatible endpoints (OpenRouter, remote LAN servers).
- **Zero-downtime config updates:** `./start.sh --sync` rebuilds `generated/config.yaml`, and `--watch-config` hot-reloads `llama-swap`.

## Prerequisites (WSL2 + NVIDIA)

1. Latest NVIDIA Windows driver installed on the host.
2. Docker Desktop with **WSL2 backend** enabled (or native Docker Engine + NVIDIA Container Toolkit inside WSL2).
3. Verify GPU access from WSL:
   ```bash
   docker run --rm --gpus all nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi
   ```

## Quick Start

```bash
git clone https://github.com/mrwylan/local-llama.git
cd local-llama
chmod +x start.sh aider.sh

# Optional: configure port or OPENROUTER_API_KEY
cp .env.example .env

# Build config and start container
./start.sh
```

Verify the API and loaded model list:

```bash
curl http://localhost:8080/v1/models
```

Open the built-in Web UI and request inspector at `http://localhost:8080/ui`.

## Extending the Setup

### Add a Local Model
Edit `config/models.yaml` and add a new entry using the `${llama-16gb-coder}` macro:

```yaml
  my-new-coder:
    ttl: 600
    cmd: >
      ${llama-16gb-coder}
      -hf org/model-GGUF:Q4_K_M
      -c 32768
```

Apply without restarting the container:

```bash
./start.sh --sync
```

> **Note:** On the first request to a `-hf` model, `llama-server` downloads the weights into `./models/hf-cache`. Subsequent loads start in seconds.

### Add External Endpoints (OpenRouter, etc.)
1. Set `OPENROUTER_API_KEY=sk-or-...` in `.env`.
2. Add model IDs under `peers.openrouter.models` in `config/peers.yaml`.
3. Run `./start.sh --sync` (or `./start.sh` if `.env` changed so the container picks up the new env var).

## Connecting Coding Agents

Point any OpenAI-compatible coding agent to:

- **Base URL:** `http://localhost:8080/v1`
- **API Key:** `local` (any non-empty string)
- **Model ID:** Any key/alias from `config/models.yaml` (e.g. `coder`, `reasoning`) or any peer model from `config/peers.yaml` (e.g. `anthropic/claude-sonnet-4`).

| Tool | Where to configure |
| :--- | :--- |
| **Cline / Roo Code** | API Provider: `OpenAI Compatible` → Base URL: `http://localhost:8080/v1` |
| **Continue.dev** | `config.yaml` → `provider: openai`, `apiBase: http://localhost:8080/v1` |
| **Aider (Docker)** | Run `./aider.sh` (or `./start.sh aider`) — see [Aider (Docker)](#aider-docker) below |

### Aider (Docker)

Run [Aider](https://aider.chat/) in Docker against your local `llama-swap` endpoint using the included helper script:

```bash
# Uses default model (openai/coder) and mounts the current directory into /app
./aider.sh

# Override the model or pass additional Aider flags/files
./aider.sh --model openai/reasoning src/app.py

# Use the full image (includes Browser GUI, voice input, and Playwright for web scraping)
./aider.sh --full

# Launch Aider's Browser GUI (exposes port 8501 on localhost)
./aider.sh --full --browser
```

#### Image Variants

| Image | Description |
| :--- | :--- |
| `paulgauthier/aider` *(default)* | Lightweight core CLI image |
| `paulgauthier/aider-full` | Includes optional extras such as Browser GUI (`--browser`), voice input, and Playwright for web scraping |

You can switch to `paulgauthier/aider-full` permanently by setting `AIDER_IMAGE=paulgauthier/aider-full` in `.env`, or per run via `./aider.sh --full`.

To launch Aider from **any** project directory on your machine, symlink `aider.sh` into your `PATH`:

```bash
ln -s "$(pwd)/aider.sh" ~/.local/bin/local-aider
cd /path/to/your-project
local-aider
```

Or run the standalone Docker command directly in any repository (replace `paulgauthier/aider` with `paulgauthier/aider-full` for the full variant, and add `-p 8501:8501` when using `--browser`):

```bash
docker run -it --rm \
  --user "$(id -u):$(id -g)" \
  --add-host=host.docker.internal:host-gateway \
  -v "$(pwd):/app" \
  -e OPENAI_API_BASE=http://host.docker.internal:8080/v1 \
  -e OPENAI_API_KEY=local \
  paulgauthier/aider \
  --model openai/coder
```

## Day-to-Day Commands

| Command | Action |
| :--- | :--- |
| `./start.sh` | Merge configs and start (or recreate) the container |
| `./start.sh --sync` | Merge configs and hot-reload `llama-swap` |
| `./start.sh --logs` | Tail live `llama-swap` and `llama-server` logs |
| `./start.sh --down` | Stop and remove the container |
| `./aider.sh [--full] [args...]` | Launch Aider in Docker mounted to the current directory (use `--full` for `aider-full`; also via `./start.sh aider`) |
