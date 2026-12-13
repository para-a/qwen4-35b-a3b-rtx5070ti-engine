#!/usr/bin/env bash
# Launches llama-server inside frozen `qwen4-engine` Distrobox on 127.0.0.1:${LLAMA_PORT:-8000}.
# Writes exact container-side PID to logs/inner.pid and host wrapper PID to logs/server.pid
# so scripts/stop_server.sh drains cleanly via SIGTERM.
# Optional forwarded env:
#   GGML_CUDA_FA_VEC_QUANT_MAX_Q, LLAMA_DRAFT_HEAD_PROXY, LLAMA_KV_MMAP_DIR,
#   LLAMA_PORT, LLAMA_LOG_FILE, LLAMA_BIN
set -euo pipefail

ROOT="/home/para/qwen4-engine"
BOX_NAME="${QWEN4_CONTAINER:-qwen4-engine}"
PORT="${LLAMA_PORT:-8000}"
LOG_FILE="${LLAMA_LOG_FILE:-$ROOT/logs/llama-server.log}"
LLAMA_BIN="${LLAMA_BIN:-$ROOT/engines/llama.cpp/build/bin/llama-server}"

mkdir -p "$ROOT/logs"
"$ROOT/scripts/stop_server.sh" >/dev/null 2>&1 || true

extra_env=""
for var in GGML_CUDA_FA_VEC_QUANT_MAX_Q LLAMA_DRAFT_HEAD_PROXY LLAMA_KV_MMAP_DIR; do
  if [ -n "${!var:-}" ]; then
    extra_env+="export ${var}=$(printf '%q' "${!var}"); "
  fi
done

args_quoted=$(printf '%q ' "$@")
bin_quoted=$(printf '%q' "$LLAMA_BIN")
port_quoted=$(printf '%q' "$PORT")

setsid nohup distrobox enter "$BOX_NAME" -- bash -c "
  export LD_LIBRARY_PATH=\"/usr/local/cuda-13.0/lib64:\${LD_LIBRARY_PATH:-}\"
  $extra_env
  echo \$\$ > '$ROOT/logs/inner.pid'
  exec $bin_quoted --host 127.0.0.1 --port $port_quoted $args_quoted
" > "$LOG_FILE" 2>&1 < /dev/null &
echo $! > "$ROOT/logs/server.pid"
