#!/usr/bin/env bash
set -euo pipefail

WORK_DIR="$(pwd)"
SCRIPT_PATH="${BASH_SOURCE[0]}"
while [[ -L "$SCRIPT_PATH" ]]; do
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
  SCRIPT_PATH="$(readlink "$SCRIPT_PATH")"
  [[ "$SCRIPT_PATH" != /* ]] && SCRIPT_PATH="$SCRIPT_DIR/$SCRIPT_PATH"
done
ROOT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"

ENV_LLAMA_SWAP_PORT="${LLAMA_SWAP_PORT:-}"
ENV_AIDER_IMAGE="${AIDER_IMAGE:-}"
ENV_AIDER_MODEL="${AIDER_MODEL:-}"
ENV_AIDER_BROWSER_PORT="${AIDER_BROWSER_PORT:-}"

if [[ -f "$ROOT_DIR/.env" ]]; then
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
fi

LLAMA_SWAP_PORT="${ENV_LLAMA_SWAP_PORT:-${LLAMA_SWAP_PORT:-8080}}"
AIDER_IMAGE="${ENV_AIDER_IMAGE:-${AIDER_IMAGE:-paulgauthier/aider}}"
AIDER_MODEL="${ENV_AIDER_MODEL:-${AIDER_MODEL:-openai/coder}}"
AIDER_BROWSER_PORT="${ENV_AIDER_BROWSER_PORT:-${AIDER_BROWSER_PORT:-8501}}"

AIDER_ARGS=()
DOCKER_EXTRA_ARGS=()
HAS_MODEL=false
HAS_BROWSER=false

for arg in "$@"; do
  case "$arg" in
    --full)
      AIDER_IMAGE="paulgauthier/aider-full"
      continue
      ;;
    --model|--model=*)
      HAS_MODEL=true
      ;;
    --browser)
      HAS_BROWSER=true
      ;;
  esac
  AIDER_ARGS+=("$arg")
done

if [[ "$HAS_BROWSER" == true ]]; then
  DOCKER_EXTRA_ARGS+=(-p "${AIDER_BROWSER_PORT}:8501")
fi

MODEL_ARGS=()
if [[ "$HAS_MODEL" == false ]]; then
  MODEL_ARGS=(--model "$AIDER_MODEL")
fi

exec docker run -it --rm \
  --user "$(id -u):$(id -g)" \
  --add-host=host.docker.internal:host-gateway \
  "${DOCKER_EXTRA_ARGS[@]}" \
  -v "$WORK_DIR:/app" \
  -e "OPENAI_API_BASE=http://host.docker.internal:${LLAMA_SWAP_PORT}/v1" \
  -e "OPENAI_API_KEY=local" \
  "$AIDER_IMAGE" \
  "${MODEL_ARGS[@]}" \
  "${AIDER_ARGS[@]}"
