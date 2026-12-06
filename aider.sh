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

if [[ -f "$ROOT_DIR/.env" ]]; then
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
fi

LLAMA_SWAP_PORT="${LLAMA_SWAP_PORT:-8080}"
AIDER_IMAGE="${AIDER_IMAGE:-paulgauthier/aider}"
AIDER_MODEL="${AIDER_MODEL:-openai/coder}"

MODEL_ARGS=()
HAS_MODEL=false
for arg in "$@"; do
  if [[ "$arg" == "--model" || "$arg" == --model=* ]]; then
    HAS_MODEL=true
    break
  fi
done
if [[ "$HAS_MODEL" == false ]]; then
  MODEL_ARGS=(--model "$AIDER_MODEL")
fi

exec docker run -it --rm \
  --user "$(id -u):$(id -g)" \
  --add-host=host.docker.internal:host-gateway \
  -v "$WORK_DIR:/app" \
  -e "OPENAI_API_BASE=http://host.docker.internal:${LLAMA_SWAP_PORT}/v1" \
  -e "OPENAI_API_KEY=local" \
  "$AIDER_IMAGE" \
  "${MODEL_ARGS[@]}" \
  "$@"
