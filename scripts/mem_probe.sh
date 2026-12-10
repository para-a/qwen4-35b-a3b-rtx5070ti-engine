#!/usr/bin/env bash
# Memory watchdog probe for /home/para/qwen4-engine on CachyOS + rootless Podman + RTX 5070 Ti.
# Default mode prints peak-checked VRAM in BYTES to stdout (for scripts/bench.py MemWatch).
# Use `--verbose` or `--json` for human/machine breakdown and non-zero exit on cap breach.
#
# Enforces FOUR hard limits:
#   1) Model compute-app VRAM (llama-server|basalt|strata|python|tabby|exllama) <= VRAM_CAP_MIB (14,336 MiB = 14.0 GiB)
#   2) Total GPU 0 VRAM used <= GPU_TOTAL_CAP_MIB (16,050 MiB out of 16,303 MiB)
#   3) Anonymous host RSS (EXCLUDING clean mmap page cache!) <= RAM_CAP_MIB (25,088 MiB = 24.5 GiB)
#   4) Container cgroup v2 `memory.swap.current` (or process VmSwap fallback) <= SWAP_CAP_MIB (64 MiB),
#      plus optional host-swap delta guard (host SwapTotal-SwapFree minus baseline <= HOST_SWAP_DELTA_CAP_MIB)
#      when `HOST_SWAP_BASE_MIB` or `logs/.swap_baseline_mib` is set (never false-trips on static pre-existing host zram0).
#
# Usage:
#   scripts/mem_probe.sh [CONTAINER] [--verbose|--json]
set -euo pipefail

ROOT="/home/para/qwen4-engine"
CONTAINER="qwen4-engine"
MODE="bytes"

for arg in "$@"; do
  case "$arg" in
    --verbose|-v) MODE="verbose" ;;
    --json) MODE="json" ;;
    -h|--help)
      echo "Usage: $0 [CONTAINER] [--verbose|--json]"
      exit 0
      ;;
    *) CONTAINER="$arg" ;;
  esac
done

VRAM_CAP_MIB="${VRAM_CAP_MIB:-14336}"                 # 14.0 GiB model compute VRAM cap
GPU_TOTAL_CAP_MIB="${GPU_TOTAL_CAP_MIB:-16050}"       # Total GPU 0 hard ceiling (16,303 MiB card)
RAM_CAP_MIB="${RAM_CAP_MIB:-25088}"                   # 24.5 GiB anonymous RSS cap (excludes clean mmap cache)
SWAP_CAP_MIB="${SWAP_CAP_MIB:-64}"                    # 64 MiB max container cgroup swap
HOST_SWAP_DELTA_CAP_MIB="${HOST_SWAP_DELTA_CAP_MIB:-$SWAP_CAP_MIB}"
SWAP_BASE_FILE="${SWAP_BASE_FILE:-$ROOT/logs/.swap_baseline_mib}"

# 1 & 2. GPU VRAM accounting (matches llama-server, basalt, strata, python, tabby, exllama)
gpu_total_mib=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -dc '0-9' || true)
gpu_total_mib="${gpu_total_mib:-0}"

gpu_apps_mib=$(nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader,nounits 2>/dev/null | awk -F',' '
  tolower($1) ~ /(llama-server|basalt|strata|python|tabby|exllama)/ {
    gsub(/[^0-9]/, "", $2)
    if ($2 != "") s += $2
  }
  END { print s + 0 }
' || echo 0)
gpu_apps_mib="${gpu_apps_mib:-0}"

# 3 & 4a. Separate Anonymous RSS (anon + shmem) from clean mmap file cache,
# and read exact container cgroup v2 `memory.swap.current` (with /proc/<pid>/status VmSwap fallback).
read -r anon_rss_mib mmap_file_mib cgroup_swap_mib ram_source swap_source < <(python3 - "$CONTAINER" <<'PY'
import os, re, subprocess, sys

container = sys.argv[1]
anon_bytes = 0
file_bytes = 0
swap_bytes = 0
ram_source = "none"
swap_source = "none"

def read_cgroup_stats(pid):
    cg_path = f"/proc/{pid}/cgroup"
    if not os.path.isfile(cg_path):
        return None
    rel = None
    with open(cg_path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("0::"):
                rel = line[3:].lstrip("/")
                break
    if not rel:
        return None
    candidates = [
        os.path.join("/sys/fs/cgroup", rel),
        os.path.join("/sys/fs/cgroup", os.path.dirname(rel)),
    ]
    for cg_dir in candidates:
        stat_file = os.path.join(cg_dir, "memory.stat")
        if os.path.isfile(stat_file):
            stats = {}
            with open(stat_file, "r", encoding="utf-8", errors="replace") as sf:
                for line in sf:
                    parts = line.split()
                    if len(parts) == 2 and parts[1].isdigit():
                        stats[parts[0]] = int(parts[1])
            if "anon" in stats:
                s_bytes = 0
                s_src = "cgroup:unavailable"
                swap_file = os.path.join(cg_dir, "memory.swap.current")
                if os.path.isfile(swap_file):
                    try:
                        val = open(swap_file, "r", encoding="utf-8").read().strip()
                        if val.isdigit():
                            s_bytes = int(val)
                            s_src = f"cgroup:{swap_file}"
                    except OSError:
                        pass
                return (
                    stats.get("anon", 0) + stats.get("shmem", 0),
                    stats.get("file", 0),
                    s_bytes,
                    f"cgroup:{stat_file}",
                    s_src,
                )
    return None

def sum_proc_status(pids):
    anon_kb = 0
    file_kb = 0
    swap_kb = 0
    for pid in pids:
        try:
            with open(f"/proc/{pid}/status", "r", encoding="utf-8", errors="replace") as f:
                for line in f:
                    if line.startswith(("RssAnon:", "RssShmem:")):
                        anon_kb += int(line.split()[1])
                    elif line.startswith("RssFile:"):
                        file_kb += int(line.split()[1])
                    elif line.startswith("VmSwap:"):
                        swap_kb += int(line.split()[1])
        except OSError:
            continue
    return anon_kb * 1024, file_kb * 1024, swap_kb * 1024

# Attempt 1: cgroup v2 memory.stat + memory.swap.current via container init PID
try:
    out = subprocess.run(
        ["podman", "inspect", "--format", "{{.State.Pid}}", container],
        capture_output=True, text=True, timeout=5
    )
    pid_s = out.stdout.strip()
    if out.returncode == 0 and pid_s.isdigit() and int(pid_s) > 0:
        res = read_cgroup_stats(int(pid_s))
        if res is not None:
            anon_bytes, file_bytes, swap_bytes, ram_source, swap_source = res
except Exception:
    pass

# Attempt 2: podman top host PIDs -> /proc/<pid>/status RssAnon+RssShmem, RssFile, VmSwap
if ram_source == "none":
    try:
        out = subprocess.run(
            ["podman", "top", container, "-eo", "hpid"],
            capture_output=True, text=True, timeout=5
        )
        if out.returncode == 0:
            hpids = [int(x) for x in out.stdout.split() if x.isdigit()]
            if hpids:
                anon_bytes, file_bytes, swap_bytes = sum_proc_status(hpids)
                ram_source = "podman-top-proc"
                swap_source = "podman-top-vmswap"
    except Exception:
        pass

# Attempt 3: host /proc scan for matching inference server processes
if ram_source == "none":
    pat = re.compile(r"(llama-server|basalt|strata|tabby|exllama)", re.I)
    pids = []
    my_pid = os.getpid()
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        pid = int(entry)
        if pid == my_pid:
            continue
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                cmd = f.read().replace(b"\x00", b" ").decode("utf-8", "replace")
            if pat.search(cmd) and "mem_probe.sh" not in cmd:
                pids.append(pid)
        except OSError:
            continue
    if pids:
        anon_bytes, file_bytes, swap_bytes = sum_proc_status(pids)
        ram_source = "proc-scan"
        swap_source = "proc-scan-vmswap"

print(
    int(anon_bytes // 1048576),
    int(file_bytes // 1048576),
    int((swap_bytes + 524288) // 1048576),
    ram_source,
    swap_source,
)
PY
)

# 4b. Host-wide swap accounting (SwapTotal - SwapFree from /proc/meminfo):
# Always reported; only trips if a baseline (HOST_SWAP_BASE_MIB or logs/.swap_baseline_mib) is active
# AND host swap grew above baseline by > HOST_SWAP_DELTA_CAP_MIB.
host_swap_used_mib=$(awk '
  /^SwapTotal:/ { total = $2 }
  /^SwapFree:/  { free  = $2 }
  END {
    used = total - free
    if (used < 0) used = 0
    printf "%d\n", int((used + 512) / 1024)
  }
' /proc/meminfo)

host_swap_base="${HOST_SWAP_BASE_MIB:-}"
if [ -z "$host_swap_base" ] && [ -f "$SWAP_BASE_FILE" ]; then
  host_swap_base=$(tr -dc '0-9' < "$SWAP_BASE_FILE" 2>/dev/null || true)
fi

host_swap_delta_mib=""
if [ -n "$host_swap_base" ]; then
  host_swap_delta_mib=$(( host_swap_used_mib - host_swap_base ))
  if [ "$host_swap_delta_mib" -lt 0 ]; then
    host_swap_delta_mib=0
  fi
fi

tripped=()
if [ "$gpu_apps_mib" -gt "$VRAM_CAP_MIB" ]; then
  tripped+=("gpu_apps_mib:${gpu_apps_mib}>${VRAM_CAP_MIB}")
fi
if [ "$gpu_total_mib" -gt "$GPU_TOTAL_CAP_MIB" ]; then
  tripped+=("gpu_total_mib:${gpu_total_mib}>${GPU_TOTAL_CAP_MIB}")
fi
if [ "$anon_rss_mib" -gt "$RAM_CAP_MIB" ]; then
  tripped+=("anon_rss_mib:${anon_rss_mib}>${RAM_CAP_MIB}")
fi
if [ "$cgroup_swap_mib" -gt "$SWAP_CAP_MIB" ]; then
  tripped+=("cgroup_swap_mib:${cgroup_swap_mib}>${SWAP_CAP_MIB}")
fi
if [ -n "$host_swap_delta_mib" ] && [ "$host_swap_delta_mib" -gt "$HOST_SWAP_DELTA_CAP_MIB" ]; then
  tripped+=("host_swap_delta_mib:${host_swap_delta_mib}>${HOST_SWAP_DELTA_CAP_MIB}")
fi

ok=true
if [ "${#tripped[@]}" -gt 0 ]; then
  ok=false
fi

if [ "$MODE" = "json" ]; then
  python3 - "$CONTAINER" "$gpu_apps_mib" "$gpu_total_mib" "$anon_rss_mib" "$mmap_file_mib" "$cgroup_swap_mib" "$host_swap_used_mib" "${host_swap_delta_mib:-null}" "$VRAM_CAP_MIB" "$GPU_TOTAL_CAP_MIB" "$RAM_CAP_MIB" "$SWAP_CAP_MIB" "$HOST_SWAP_DELTA_CAP_MIB" "$ram_source" "$swap_source" "$ok" "${tripped[*]:-}" <<'PY'
import json, sys
c, ga, gt, ar, mf, csw, hsw, hsd, vc, gtc, rc, sc, hsdc, rsrc, ssrc, ok_s, tr = sys.argv[1:18]
print(json.dumps({
    "container": c,
    "ok": ok_s == "true",
    "gpu_apps_mib": int(ga),
    "gpu_total_mib": int(gt),
    "anon_rss_mib": int(ar),
    "mmap_file_cache_mib": int(mf),
    "cgroup_swap_mib": int(csw),
    "host_swap_used_mib": int(hsw),
    "host_swap_delta_mib": None if hsd == "null" else int(hsd),
    "ram_source": rsrc,
    "swap_source": ssrc,
    "caps_mib": {
        "vram_apps": int(vc),
        "vram_total": int(gtc),
        "anon_rss": int(rc),
        "cgroup_swap": int(sc),
        "host_swap_delta": int(hsdc),
    },
    "tripped": tr.split() if tr else [],
}, indent=2))
PY
  [ "$ok" = "true" ] && exit 0 || exit 1
elif [ "$MODE" = "verbose" ]; then
  echo "container=$CONTAINER ok=$ok gpu_apps_mib=${gpu_apps_mib}/${VRAM_CAP_MIB} gpu_total_mib=${gpu_total_mib}/${GPU_TOTAL_CAP_MIB} anon_rss_mib=${anon_rss_mib}/${RAM_CAP_MIB} mmap_file_cache_mib=${mmap_file_mib} cgroup_swap_mib=${cgroup_swap_mib}/${SWAP_CAP_MIB} host_swap_used_mib=${host_swap_used_mib} host_swap_delta_mib=${host_swap_delta_mib:-n/a}/${HOST_SWAP_DELTA_CAP_MIB} ram_source=${ram_source} swap_source=${swap_source} tripped=${tripped[*]:-none}"
  [ "$ok" = "true" ] && exit 0 || exit 1
fi

# Default bytes mode for bench.py MemWatch
if [ "$ok" != "true" ]; then
  echo "MEM_PROBE_TRIPPED: ${tripped[*]} (gpu_apps=${gpu_apps_mib}MiB gpu_total=${gpu_total_mib}MiB anon_rss=${anon_rss_mib}MiB mmap_cache=${mmap_file_mib}MiB cgroup_swap=${cgroup_swap_mib}MiB host_swap=${host_swap_used_mib}MiB delta=${host_swap_delta_mib:-n/a}MiB)" >&2
  echo $((999 * 1073741824))
  exit 0
fi

echo $(( gpu_apps_mib * 1048576 ))
