#!/usr/bin/env bash
# Serialized single-GPU execution lock for /home/para/qwen4-engine.
# Guarantees only one GPU job (unit test, microbench, benchmark run, or quality gate)
# uses the RTX 5070 Ti at a time.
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
exec 9>"$LOCK_FILE"
if [ -n "$TIMEOUT" ]; then
  if ! flock -w "$TIMEOUT" 9; then
    echo "ERROR: timed out after ${TIMEOUT}s waiting for GPU lock ($LOCK_FILE)" >&2
    exit 75
  fi
else
  flock 9
fi

rc=0
"$@" || rc=$?
exit "$rc"
