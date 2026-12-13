#!/usr/bin/env bash
# Launches Basalt server (`engines/basalt/bin/basalt serve`) inside frozen `qwen4-engine`
# Distrobox on 127.0.0.1:${BASALT_PORT:-8000}.
#
# Hard safety invariants for our 30.89 GiB RAM / CachyOS vm.swappiness=150 host:
#   - STRICTLY enforces `--ple-io direct` (rejects `--ple-io ram` on CLI or in --config JSON)
#     so the 10.73 GiB PLE table never consumes host RAM or triggers zram swap.
#   - Writes container-side PID to logs/inner.pid and logs/basalt.pid (basalt serve execs
#     serve.server in-place, so SIGTERM triggers clean QUIT to the C++ engine) and host
#     wrapper PID to logs/server.pid for scripts/stop_server.sh compatibility.
#   - Defaults `--health-loading 503` so /health returns 503 while loading and 200 when ready.
#
# Optional env:
#   BASALT_HOST (default 127.0.0.1), BASALT_PORT (default 8000),
#   BASALT_LOG_FILE (default logs/basalt-server.log), BASALT_BIN,
#   BASALT_WAIT_READY (1 to block until /health reports loaded=true, default 0),
#   BASALT_READY_TIMEOUT (seconds, default 300).
set -euo pipefail

ROOT="/home/para/qwen4-engine"
BOX_NAME="${QWEN4_CONTAINER:-qwen4-engine}"
HOST="${BASALT_HOST:-127.0.0.1}"
PORT="${BASALT_PORT:-8000}"
LOG_FILE="${BASALT_LOG_FILE:-$ROOT/logs/basalt-server.log}"
BASALT_BIN="${BASALT_BIN:-$ROOT/engines/basalt/bin/basalt}"
WAIT_READY="${BASALT_WAIT_READY:-0}"
READY_TIMEOUT="${BASALT_READY_TIMEOUT:-300}"

if [ "$#" -eq 0 ]; then
  echo "Usage: $0 <MODEL.basalt | --model FILE | --config FILE> [basalt serve/engine args...]" >&2
  exit 2
fi

# Parse and validate arguments: enforce --ple-io direct and capture host/port overrides
norm_args=()
has_ple_io=0
has_host=0
has_port=0
has_health_loading=0
has_vram_reserve=0
has_ram_reserve=0
has_checkpoint_pool=0
config_file=""

args=("$@")
i=0
while [ "$i" -lt "${#args[@]}" ]; do
  a="${args[$i]}"
  if [ "$i" -eq 0 ] && [[ "$a" != -* ]]; then
    norm_args+=("--model" "$a")
    i=$((i + 1))
    continue
  fi
  case "$a" in
    --ple-io)
      if [ $((i + 1)) -ge "${#args[@]}" ]; then
        echo "ERROR: --ple-io requires a value ('direct', or 'ram' with BASALT_ALLOW_PLE_RAM=1)" >&2
        exit 2
      fi
      val="${args[$((i + 1))]}"
      if [ "$val" != "direct" ]; then
        if [ "$val" = "ram" ] && [ "${BASALT_ALLOW_PLE_RAM:-0}" = "1" ]; then
          avail_mib=$(awk '/^MemAvailable:/ {printf "%d\n", int($2/1024)}' /proc/meminfo)
          if [ "${avail_mib:-0}" -lt 16384 ]; then
            echo "ERROR: --ple-io ram refused: MemAvailable=${avail_mib} MiB (< 16,384 MiB floor for 10.73 GiB PLE table)." >&2
            exit 2
          fi
        else
          echo "ERROR: --ple-io $val is forbidden on this 30.89 GiB RAM host (causes OOM/zram swap); use --ple-io direct (or set BASALT_ALLOW_PLE_RAM=1 for 100%-GPU-resident packs)." >&2
          exit 2
        fi
      fi
      has_ple_io=1
      norm_args+=("--ple-io" "$val")
      i=$((i + 2))
      ;;
    --ple-io=*)
      val="${a#--ple-io=}"
      if [ "$val" != "direct" ]; then
        if [ "$val" = "ram" ] && [ "${BASALT_ALLOW_PLE_RAM:-0}" = "1" ]; then
          avail_mib=$(awk '/^MemAvailable:/ {printf "%d\n", int($2/1024)}' /proc/meminfo)
          if [ "${avail_mib:-0}" -lt 16384 ]; then
            echo "ERROR: --ple-io=ram refused: MemAvailable=${avail_mib} MiB (< 16,384 MiB floor for 10.73 GiB PLE table)." >&2
            exit 2
          fi
        else
          echo "ERROR: --ple-io=$val is forbidden on this 30.89 GiB RAM host (causes OOM/zram swap); use --ple-io direct (or set BASALT_ALLOW_PLE_RAM=1 for 100%-GPU-resident packs)." >&2
          exit 2
        fi
      fi
      has_ple_io=1
      norm_args+=("--ple-io" "$val")
      i=$((i + 1))
      ;;
    --config)
      if [ $((i + 1)) -ge "${#args[@]}" ]; then
        echo "ERROR: --config requires a file path" >&2
        exit 2
      fi
      config_file="${args[$((i + 1))]}"
      norm_args+=("--config" "$config_file")
      i=$((i + 2))
      ;;
    --config=*)
      config_file="${a#--config=}"
      norm_args+=("--config" "$config_file")
      i=$((i + 1))
      ;;
    --host)
      has_host=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        HOST="${args[$((i + 1))]}"
        norm_args+=("--host" "$HOST")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --host=*)
      has_host=1
      HOST="${a#--host=}"
      norm_args+=("--host" "$HOST")
      i=$((i + 1))
      ;;
    --port)
      has_port=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        PORT="${args[$((i + 1))]}"
        norm_args+=("--port" "$PORT")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --port=*)
      has_port=1
      PORT="${a#--port=}"
      norm_args+=("--port" "$PORT")
      i=$((i + 1))
      ;;
    --health-loading)
      has_health_loading=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        norm_args+=("--health-loading" "${args[$((i + 1))]}")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --health-loading=*)
      has_health_loading=1
      norm_args+=("--health-loading" "${a#--health-loading=}")
      i=$((i + 1))
      ;;
    --vram-reserve-mib)
      has_vram_reserve=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        norm_args+=("--vram-reserve-mib" "${args[$((i + 1))]}")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --vram-reserve-mib=*)
      has_vram_reserve=1
      norm_args+=("--vram-reserve-mib" "${a#--vram-reserve-mib=}")
      i=$((i + 1))
      ;;
    --ram-reserve-mib)
      has_ram_reserve=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        norm_args+=("--ram-reserve-mib" "${args[$((i + 1))]}")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --ram-reserve-mib=*)
      has_ram_reserve=1
      norm_args+=("--ram-reserve-mib" "${a#--ram-reserve-mib=}")
      i=$((i + 1))
      ;;
    --checkpoint-pool-mib)
      has_checkpoint_pool=1
      if [ $((i + 1)) -lt "${#args[@]}" ]; then
        norm_args+=("--checkpoint-pool-mib" "${args[$((i + 1))]}")
        i=$((i + 2))
      else
        norm_args+=("$a")
        i=$((i + 1))
      fi
      ;;
    --checkpoint-pool-mib=*)
      has_checkpoint_pool=1
      norm_args+=("--checkpoint-pool-mib" "${a#--checkpoint-pool-mib=}")
      i=$((i + 1))
      ;;
    *)
      norm_args+=("$a")
      i=$((i + 1))
      ;;
  esac
done

# Reject --config JSON if it requests ple-io=ram anywhere
if [ -n "$config_file" ]; then
  if [ ! -f "$config_file" ]; then
    echo "ERROR: Basalt config file not found: $config_file" >&2
    exit 2
  fi
  python3 - "$config_file" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1], encoding="utf-8"))
sections = [cfg.get("engine") or {}] + list(cfg.get("models") or [])
for sec in sections:
    if not isinstance(sec, dict):
        continue
    for k, v in sec.items():
        if k.strip().lower().replace("_", "-").removeprefix("--") == "ple-io":
            if str(v).strip().lower() != "direct":
                print(f"ERROR: config sets {k}={v!r}, forbidden on this 30.89 GiB RAM host; must be 'direct'", file=sys.stderr)
                sys.exit(2)
PY
fi

# Inject safe defaults when not explicitly provided
if [ "$has_host" -eq 0 ]; then
  norm_args+=("--host" "$HOST")
fi
if [ "$has_port" -eq 0 ]; then
  norm_args+=("--port" "$PORT")
fi
if [ "$has_health_loading" -eq 0 ]; then
  norm_args+=("--health-loading" "503")
fi
if [ "$has_ple_io" -eq 0 ]; then
  norm_args+=("--ple-io" "direct")
fi
if [ "$has_ram_reserve" -eq 0 ]; then
  norm_args+=("--ram-reserve-mib" "${BASALT_RAM_RESERVE_MIB:-8192}")
fi
if [ "$has_checkpoint_pool" -eq 0 ]; then
  norm_args+=("--checkpoint-pool-mib" "${BASALT_CHECKPOINT_POOL_MIB:-512}")
fi

if [ ! -x "$BASALT_BIN" ]; then
  echo "ERROR: Basalt binary not executable: $BASALT_BIN (run scripts/build_basalt.sh first)" >&2
  exit 1
fi

mkdir -p "$ROOT/logs"
"$ROOT/scripts/stop_server.sh" >/dev/null 2>&1 || true

# Drop stale clean page cache on idle model files (non-root POSIX_FADV_DONTNEED) so
# CachyOS vm.swappiness=150 does not swap live Basalt anon RAM to keep dead page cache.
python3 - "$ROOT/models" <<'PY' >/dev/null 2>&1 || true
import glob, os, sys
for pat in ("gguf/**/*.gguf", "basalt/*.basalt"):
    for p in glob.glob(os.path.join(sys.argv[1], pat), recursive=True):
        if os.path.isfile(p) and not os.path.islink(p):
            try:
                fd = os.open(p, os.O_RDONLY)
                try:
                    os.posix_fadvise(fd, 0, 0, os.POSIX_FADV_DONTNEED)
                finally:
                    os.close(fd)
            except OSError:
                pass
PY

# Auto-size --vram-reserve-mib from live GPU free VRAM so compute VRAM stays <= 14.0 GiB (14336 MiB)
if [ "$has_vram_reserve" -eq 0 ]; then
  gpu_used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -dc '0-9' || true)
  gpu_total=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -dc '0-9' || true)
  vram_reserve=700
  if [ -n "$gpu_used" ] && [ -n "$gpu_total" ] && [ "$gpu_total" -gt 0 ]; then
    calc=$(( gpu_total - gpu_used - 14150 ))
    if [ "$calc" -gt "$vram_reserve" ]; then
      vram_reserve="$calc"
    fi
  fi
  norm_args+=("--vram-reserve-mib" "$vram_reserve")
fi

args_quoted=$(printf '%q ' "${norm_args[@]}")
bin_quoted=$(printf '%q' "$BASALT_BIN")

setsid nohup distrobox enter "$BOX_NAME" -- bash -c "
  export CUDA_HOME=\"/usr/local/cuda-13.0\"
  export PATH=\"/usr/local/cuda-13.0/bin:\$HOME/.local/bin:\$PATH\"
  export LD_LIBRARY_PATH=\"/usr/local/cuda-13.0/lib64:\${LD_LIBRARY_PATH:-}\"
  echo \$\$ > '$ROOT/logs/inner.pid'
  echo \$\$ > '$ROOT/logs/basalt.pid'
  exec $bin_quoted serve $args_quoted
" > "$LOG_FILE" 2>&1 < /dev/null &
host_pid=$!
echo "$host_pid" > "$ROOT/logs/server.pid"

if [ "$WAIT_READY" = "1" ]; then
  deadline=$(( $(date +%s) + READY_TIMEOUT ))
  url="http://${HOST}:${PORT}/health"
  while true; do
    if ! kill -0 "$host_pid" 2>/dev/null; then
      echo "ERROR: Basalt exited prematurely during startup. Last log lines:" >&2
      tail -n 40 "$LOG_FILE" >&2 || true
      exit 1
    fi
    if python3 - "$url" <<'PY'
import json, sys, urllib.request
try:
    with urllib.request.urlopen(sys.argv[1], timeout=3) as r:
        if r.status != 200:
            sys.exit(1)
        data = json.loads(r.read() or b"{}")
        sys.exit(0 if data.get("loaded") is True and not data.get("loading") else 1)
except Exception:
    sys.exit(1)
PY
    then
      # Evict clean startup file cache of .basalt files now that weights are in VRAM/RAM
      # (PLE uses O_DIRECT). Prevents CachyOS vm.swappiness=150 from swapping live anon/KV RAM.
      python3 - "$ROOT/models" <<'PY' >/dev/null 2>&1 || true
import glob, os, sys
for pat in ("basalt/*.basalt", "gguf/**/*.gguf"):
    for p in glob.glob(os.path.join(sys.argv[1], pat), recursive=True):
        if os.path.isfile(p) and not os.path.islink(p):
            try:
                fd = os.open(p, os.O_RDONLY)
                try:
                    os.posix_fadvise(fd, 0, 0, os.POSIX_FADV_DONTNEED)
                finally:
                    os.close(fd)
            except OSError:
                pass
PY
      exit 0
    fi
    if [ "$(date +%s)" -ge "$deadline" ]; then
      echo "ERROR: Basalt did not become ready within ${READY_TIMEOUT}s ($url). Last log lines:" >&2
      tail -n 40 "$LOG_FILE" >&2 || true
      exit 1
    fi
    sleep 1
  done
fi
