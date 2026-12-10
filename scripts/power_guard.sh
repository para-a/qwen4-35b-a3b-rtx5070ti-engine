#!/usr/bin/env bash
# Power & environment guard for noise-controlled inference benchmarks in /home/para/qwen4-engine.
# Usage:
#   power_guard.sh start    # saves current profile, switches to performance, checks AC & GPU idle
#   power_guard.sh status   # prints profile, governor, swap, GPU clocks/power/temp/VRAM
#   power_guard.sh restore  # restores saved power profile (defaulting to balanced if --force-balanced)
set -euo pipefail

ROOT="/home/para/qwen4-engine"
STATE_FILE="$ROOT/logs/.saved_power_profile"
SWAP_BASE_FILE="$ROOT/logs/.swap_baseline_mib"
CMD="${1:-status}"

show_status() {
  echo "power_profile=$(powerprofilesctl get 2>/dev/null || echo unknown)"
  echo "cpu_governor=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo unknown)"
  swap_mib=$(awk '/^SwapTotal:/{t=$2}/^SwapFree:/{f=$2}END{u=t-f;if(u<0)u=0;printf "%d",int((u+512)/1024)}' /proc/meminfo 2>/dev/null || echo 0)
  echo "swap_used_mib=${swap_mib}"
  nvidia-smi --query-gpu=name,temperature.gpu,power.draw,power.limit,clocks.sm,clocks.mem,pcie.link.gen.current,pcie.link.width.current,memory.used,memory.free --format=csv,noheader 2>/dev/null || true
}

check_ac() {
  local found=0 online=0 p
  for p in /sys/class/power_supply/*/online; do
    [ -e "$p" ] || continue
    found=1
    if [ "$(cat "$p" 2>/dev/null || echo 0)" = "1" ]; then
      online=1
    fi
  done
  if [ "$found" -eq 1 ] && [ "$online" -eq 0 ]; then
    echo "ERROR: system is running on battery; refusing to start controlled benchmark." >&2
    exit 1
  fi
}

case "$CMD" in
  start)
    mkdir -p "$(dirname "$STATE_FILE")"
    check_ac
    if [ ! -f "$STATE_FILE" ]; then
      powerprofilesctl get > "$STATE_FILE" 2>/dev/null || echo "balanced" > "$STATE_FILE"
    fi
    awk '/^SwapTotal:/{t=$2}/^SwapFree:/{f=$2}END{u=t-f;if(u<0)u=0;printf "%d\n",int((u+512)/1024)}' /proc/meminfo > "$SWAP_BASE_FILE" 2>/dev/null || true
    powerprofilesctl set performance 2>/dev/null || true
    busy=$(nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -c '[0-9]' || true)
    if [ "${busy:-0}" -gt 0 ]; then
      echo "WARN: $busy GPU compute process(es) currently running:" >&2
      nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv 2>/dev/null >&2
    fi
    show_status
    ;;
  restore)
    rm -f "$SWAP_BASE_FILE"
    if [ -f "$STATE_FILE" ]; then
      prev=$(tr -d '[:space:]' < "$STATE_FILE")
      prev="${prev:-balanced}"
      powerprofilesctl set "$prev" 2>/dev/null || true
      rm -f "$STATE_FILE"
      echo "Restored power profile to: $prev"
    elif [ "${2:-}" = "--force-balanced" ]; then
      powerprofilesctl set balanced 2>/dev/null || true
      echo "Forced power profile to: balanced"
    else
      echo "No saved power profile state file found."
    fi
    show_status
    ;;
  status)
    show_status
    ;;
  *)
    echo "Usage: $0 {start|status|restore [--force-balanced]}" >&2
    exit 1
    ;;
esac
