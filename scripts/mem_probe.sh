#!/usr/bin/env bash
# Memory watchdog probe for /home/para/qwen4-engine on CachyOS + rootless Podman + RTX 5070 Ti.
# Default mode prints peak-checked VRAM in BYTES to stdout (for scripts/bench.py MemWatch).
# Use `--verbose` or `--json` for human/machine breakdown and non-zero exit on cap breach.
#
# Enforces FOUR hard limits:
#   1) Model compute-app VRAM (llama-server|basalt|strata|python|tabby|exllama) <= VRAM_CAP_MIB (14,336 MiB = 14.0 GiB)
#   2) Total GPU 0 VRAM used <= GPU_TOTAL_CAP_MIB (16,050 MiB out of 16,303 MiB)
#   3) Anonymous host RSS (EXCLUDING clean mmap page cache!) <= RAM_CAP_MIB (25,088 MiB = 24.5 GiB)
#   4) Host swap used (SwapTotal - SwapFree from /proc/meminfo) <= SWAP_CAP_MIB (64 MiB — catches CachyOS zram0 spill)
#
# Usage:
#   scripts/mem_probe.sh [CONTAINER] [--verbose|--json]
set -euo pipefail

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

VRAM_CAP_MIB="${VRAM_CAP_MIB:-14336}"         # 14.0 GiB model compute VRAM cap
GPU_TOTAL_CAP_MIB="${GPU_TOTAL_CAP_MIB:-16050}" # Total GPU 0 hard ceiling (16,303 MiB card)
RAM_CAP_MIB="${RAM_CAP_MIB:-25088}"           # 24.5 GiB anonymous RSS cap (excludes clean mmap cache)
SWAP_CAP_MIB="${SWAP_CAP_MIB:-64}"            # 64 MiB max swap spill (CachyOS vm.swappiness=150 + zram0)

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

# 3. Separate Anonymous RSS (anon + shmem) from clean mmap file cache.
# Prefer kernel cgroup v2 memory.stat for the container; fall back to /proc/<pid>/status RssAnon+RssShmem.
read -r anon_rss_mib mmap_file_mib ram_source < <(python3 - "$CONTAINER" <<'PY'
import os, re, subprocess, sys

container = sys.argv[1]
anon_bytes = 0
file_bytes = 0
source = "none"

def read_cgroup_stat(pid):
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
    # Walk up at most 1 level if container process sits in a child leaf cgroup (e.g. container/init)
    candidates = [
        os.path.join("/sys/fs/cgroup", rel, "memory.stat"),
        os.path.join("/sys/fs/cgroup", os.path.dirname(rel), "memory.stat"),
    ]
    for stat_file in candidates:
        if os.path.isfile(stat_file):
            stats = {}
            with open(stat_file, "r", encoding="utf-8", errors="replace") as sf:
                for line in sf:
                    parts = line.split()
                    if len(parts) == 2 and parts[1].isdigit():
                        stats[parts[0]] = int(parts[1])
            if "anon" in stats:
                return stats.get("anon", 0) + stats.get("shmem", 0), stats.get("file", 0), stat_file
    return None

def sum_proc_status(pids):
    anon_kb = 0
    file_kb = 0
    for pid in pids:
        try:
            with open(f"/proc/{pid}/status", "r", encoding="utf-8", errors="replace") as f:
                for line in f:
                    if line.startswith(("RssAnon:", "RssShmem:")):
                        anon_kb += int(line.split()[1])
                    elif line.startswith("RssFile:"):
                        file_kb += int(line.split()[1])
        except OSError:
            continue
    return anon_kb * 1024, file_kb * 1024

# Attempt 1: cgroup v2 memory.stat via container init PID
try:
    out = subprocess.run(
        ["podman", "inspect", "--format", "{{.State.Pid}}", container],
        capture_output=True, text=True, timeout=5
    )
    pid_s = out.stdout.strip()
    if out.returncode == 0 and pid_s.isdigit() and int(pid_s) > 0:
        res = read_cgroup_stat(int(pid_s))
        if res is not None:
            anon_bytes, file_bytes, stat_file = res
            source = f"cgroup:{stat_file}"
except Exception:
    pass

# Attempt 2: podman top host PIDs -> /proc/<pid>/status RssAnon + RssShmem vs RssFile
if source == "none":
    try:
        out = subprocess.run(
            ["podman", "top", container, "-eo", "hpid"],
            capture_output=True, text=True, timeout=5
        )
        if out.returncode == 0:
            hpids = [int(x) for x in out.stdout.split() if x.isdigit()]
            if hpids:
                anon_bytes, file_bytes = sum_proc_status(hpids)
                source = "podman-top-proc"
    except Exception:
        pass

# Attempt 3: host /proc scan for matching inference server processes
if source == "none":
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
        anon_bytes, file_bytes = sum_proc_status(pids)
        source = "proc-scan"

print(int(anon_bytes // 1048576), int(file_bytes // 1048576), source)
PY
)

# 4. Explicit host swap accounting: SwapTotal - SwapFree (catches CachyOS vm.swappiness=150 zram0 spill)
swap_used_mib=$(awk '
  /^SwapTotal:/ { total = $2 }
  /^SwapFree:/  { free  = $2 }
  END {
    used = total - free
    if (used < 0) used = 0
    printf "%d\n", int((used + 512) / 1024)
  }
' /proc/meminfo)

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
if [ "$swap_used_mib" -gt "$SWAP_CAP_MIB" ]; then
  tripped+=("swap_used_mib:${swap_used_mib}>${SWAP_CAP_MIB}")
fi

ok=true
if [ "${#tripped[@]}" -gt 0 ]; then
  ok=false
fi

if [ "$MODE" = "json" ]; then
  python3 - "$CONTAINER" "$gpu_apps_mib" "$gpu_total_mib" "$anon_rss_mib" "$mmap_file_mib" "$swap_used_mib" "$VRAM_CAP_MIB" "$GPU_TOTAL_CAP_MIB" "$RAM_CAP_MIB" "$SWAP_CAP_MIB" "$ram_source" "$ok" "${tripped[*]:-}" <<'PY'
import json, sys
c, ga, gt, ar, mf, sw, vc, gtc, rc, sc, src, ok_s, tr = sys.argv[1:14]
print(json.dumps({
    "container": c,
    "ok": ok_s == "true",
    "gpu_apps_mib": int(ga),
    "gpu_total_mib": int(gt),
    "anon_rss_mib": int(ar),
    "mmap_file_cache_mib": int(mf),
    "swap_used_mib": int(sw),
    "ram_source": src,
    "caps_mib": {
        "vram_apps": int(vc),
        "vram_total": int(gtc),
        "anon_rss": int(rc),
        "swap_used": int(sc),
    },
    "tripped": tr.split() if tr else [],
}, indent=2))
PY
  [ "$ok" = "true" ] && exit 0 || exit 1
elif [ "$MODE" = "verbose" ]; then
  echo "container=$CONTAINER ok=$ok gpu_apps_mib=${gpu_apps_mib}/${VRAM_CAP_MIB} gpu_total_mib=${gpu_total_mib}/${GPU_TOTAL_CAP_MIB} anon_rss_mib=${anon_rss_mib}/${RAM_CAP_MIB} mmap_file_cache_mib=${mmap_file_mib} swap_used_mib=${swap_used_mib}/${SWAP_CAP_MIB} ram_source=${ram_source} tripped=${tripped[*]:-none}"
  [ "$ok" = "true" ] && exit 0 || exit 1
fi

# Default bytes mode for bench.py MemWatch
if [ "$ok" != "true" ]; then
  echo "MEM_PROBE_TRIPPED: ${tripped[*]} (gpu_apps=${gpu_apps_mib}MiB gpu_total=${gpu_total_mib}MiB anon_rss=${anon_rss_mib}MiB mmap_cache=${mmap_file_mib}MiB swap=${swap_used_mib}MiB)" >&2
  echo $((999 * 1073741824))
  exit 0
fi

echo $(( gpu_apps_mib * 1048576 ))
