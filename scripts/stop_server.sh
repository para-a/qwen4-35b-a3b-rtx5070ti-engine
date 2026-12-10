#!/usr/bin/env bash
# Gracefully stops any running model server (llama-server or basalt) inside `qwen4-engine`
# by exact PID files (NEVER uses pkill -f), waits for in-flight drain, and verifies
# 0 qwen4-engine GPU compute processes remain on GPU 0.
set -euo pipefail

ROOT="/home/para/qwen4-engine"
CONTAINER="${QWEN4_CONTAINER:-qwen4-engine}"
PID_FILES=(
  "$ROOT/logs/inner.pid"
  "$ROOT/logs/server.pid"
  "$ROOT/logs/llama.pid"
  "$ROOT/logs/basalt.pid"
)

kill_host_pid_graceful() {
  local pid="$1"
  [ -z "$pid" ] && return 0
  if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
    return 0
  fi
  if kill -0 "$pid" 2>/dev/null; then
    kill -TERM "$pid" 2>/dev/null || true
    for _ in $(seq 1 40); do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.5
    done
    if kill -0 "$pid" 2>/dev/null; then
      kill -KILL "$pid" 2>/dev/null || true
      sleep 0.5
    fi
  fi
}

kill_container_pid_graceful() {
  local pid="$1"
  [ -z "$pid" ] && return 0
  if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
    return 0
  fi
  command -v podman >/dev/null 2>&1 || return 0
  if podman exec "$CONTAINER" kill -0 "$pid" 2>/dev/null; then
    podman exec "$CONTAINER" kill -TERM "$pid" 2>/dev/null || true
    for _ in $(seq 1 40); do
      podman exec "$CONTAINER" kill -0 "$pid" 2>/dev/null || break
      sleep 0.5
    done
    if podman exec "$CONTAINER" kill -0 "$pid" 2>/dev/null; then
      podman exec "$CONTAINER" kill -KILL "$pid" 2>/dev/null || true
      sleep 0.5
    fi
  fi
}

kill_pid_graceful() {
  local pid="$1"
  [ -z "$pid" ] && return 0
  if kill -0 "$pid" 2>/dev/null; then
    kill_host_pid_graceful "$pid"
  else
    kill_container_pid_graceful "$pid"
  fi
}

for pf in "${PID_FILES[@]}"; do
  if [ -f "$pf" ]; then
    pid=$(tr -dc '0-9' < "$pf" 2>/dev/null || true)
    kill_pid_graceful "$pid"
    rm -f "$pf"
  fi
done

# Collect host PIDs currently running inside the qwen4-engine container (if running)
container_hpids=""
if command -v podman >/dev/null 2>&1; then
  container_hpids=$(podman top "$CONTAINER" -eo hpid 2>/dev/null | grep -E '^[0-9]+$' || true)
fi

# Fallback: inspect exact GPU 0 compute PIDs; stop ONLY llama-server / basalt / strata belonging to qwen4-engine
for gpid in $(nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | tr -dc '0-9\n' | sort -u); do
  [ -z "$gpid" ] && continue
  cmd=$(tr '\0' ' ' < "/proc/$gpid/cmdline" 2>/dev/null || true)
  if ! echo "$cmd" | grep -qE "(llama-server|basalt|strata)"; then
    continue
  fi
  in_box=0
  if [ -n "$container_hpids" ] && echo "$container_hpids" | grep -qx "$gpid"; then
    in_box=1
  fi
  if [ "$in_box" -eq 1 ] || echo "$cmd" | grep -q "qwen4-engine"; then
    echo "Draining lingering qwen4-engine GPU PID $gpid"
    kill_host_pid_graceful "$gpid"
  fi
done

# Wait briefly for NVIDIA driver VRAM release
for _ in $(seq 1 20); do
  apps=$(nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -E '[0-9]' || true)
  [ -z "$apps" ] && break
  sleep 0.5
done

apps=$(nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader 2>/dev/null || true)
if [ -n "$apps" ]; then
  echo "Remaining GPU compute apps: $apps"
else
  echo "GPU 0 compute apps: idle (0 processes)"
fi
