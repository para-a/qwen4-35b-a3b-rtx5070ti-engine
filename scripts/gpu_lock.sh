#!/usr/bin/env bash
# Serialized single-GPU execution lock for /home/para/qwen4-engine.
# Uses `flock -o` (--close) so spawned daemons (e.g. rootless Podman `conmon`)
# never inherit the lock file descriptor and stall subsequent GPU jobs.
# Usage:
#   scripts/gpu_lock.sh [--timeout SECONDS] [--] <command> [args...]
set -euo pipefail

ROOT="/home/para/qwen4-engine"
LOCK_FILE="${GPU_LOCK_FILE:-$ROOT/logs/gpu.lock}"
TIMEOUT=""

while [ $# -gt 0 ]; do
  case "$1" in
    --timeout)
      TIMEOUT="${2:?--timeout requires seconds}"
      shift 2
      ;;
    --)
      shift
      break
      ;;
    -h|--help)
      echo "Usage: $0 [--timeout SECONDS] [--] <command> [args...]"
      exit 0
      ;;
    *)
      break
      ;;
  esac
done

if [ $# -eq 0 ]; then
  echo "ERROR: no command provided to gpu_lock.sh" >&2
  exit 2
fi

mkdir -p "$(dirname "$LOCK_FILE")"
if [ -n "$TIMEOUT" ]; then
  exec flock -o -E 75 -w "$TIMEOUT" "$LOCK_FILE" "$@"
else
  exec flock -o "$LOCK_FILE" "$@"
fi
