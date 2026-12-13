---
type: object
cluster: runtime
universe: live
status: verified
verified_date: 2026-12-13
verified_ref: main
entity: scripts/mem_probe.sh
description: Single-GPU flock -o lock, anon-vs-mmap + swap watchdog, power guard, graceful PID drain, and GPU microbench
---

# harness-scripts

Host-side operational guardrails (`scripts/mem_probe.sh`, `scripts/power_guard.sh`, `scripts/stop_server.sh`, `scripts/gpu_lock.sh`, `scripts/gpu_microbench.py`, `scripts/bench.py`) enforcing configurable VRAM/RAM/swap caps, single-GPU serialization, power-profile hygiene, and graceful drain for both `llama-server` and `basalt`.

## Why this shape

CachyOS runs `vm.swappiness=150` with `30.9 GiB` `/dev/zram0`, while Qwen4 Track B uses `mmap` PLE (`10.73 GiB`) and Track C uses `Basalt --ple-io direct` + pinned KV streaming. Separating anonymous RSS (`RssAnon+RssShmem` / cgroup `anon+shmem`) from clean `mmap` page cache avoids false positives while enforcing container cgroup v2 `memory.swap.current <= 64 MiB` (plus optional host-swap delta above baseline during `power_guard.sh` runs) and configurable VRAM/RAM caps.

## Shape

- `scripts/mem_probe.sh:34-281`: enforces compute-app VRAM (`VRAM_CAP_MIB`, default `14,336 MiB`, Wave 5 dynamic `15,360 MiB`), total GPU (`GPU_TOTAL_CAP_MIB`, `16,050 MiB`), anon RSS (`RAM_CAP_MIB`, default `25,088 MiB`, Wave 5 dynamic `27,648 MiB`, excluding `file`/`RssFile`), and container cgroup v2 `memory.swap.current <= 64 MiB` + optional `host_swap_delta_mib <= 64 MiB` (`logs/.swap_baseline_mib`).
- `scripts/gpu_lock.sh:39-43`: exclusive `flock -o` (`--close`, `-E 75` on timeout) over `logs/gpu.lock` serializing single-GPU jobs without leaking the lock FD to spawned daemons (`conmon`).
- `scripts/stop_server.sh:1-108`: graceful `SIGTERM` drain by PID files (`logs/{inner,server,llama,basalt}.pid`) and scoped `qwen4-engine` GPU PID fallback; never uses `pkill -f`.
- `scripts/power_guard.sh:1-76`: locks `performance` (refusing battery), records swap baseline, and restores saved profile (`balanced`).
- `scripts/gpu_microbench.py:33-122`: measures GDDR7 D2D, BF16 GEMV, FP16/BF16 GEMM, PCIe5 H2D/D2H, and NOCOW NVMe speeds.

Citations: `scripts/mem_probe.sh:34-281`, `scripts/gpu_lock.sh:39-43`, `scripts/stop_server.sh:1-108`, `scripts/power_guard.sh:1-76`, `scripts/gpu_microbench.py:33-122`

## Connected to

- **owns:** `logs/gpu.lock`, `logs/.saved_power_profile`, `logs/.swap_baseline_mib`, `logs/{inner,server,llama,basalt}.pid`
- **owned-by:** Workspace harness layer (`scripts/`)
- **joins:** [container-box](container-box.md), [quality-gates](../configs/quality-gates.md), [champion-registry](../configs/champion-registry.md)
- **looks-like-but-is-not:** Sibling `/home/para/llm-engine/scripts/*` (which lacks `SwapUsed <= 64 MiB`, anon/mmap separation, and `basalt` detection)

## If you change this

- **Hits:** Stage 03 smoke tests, Stage 04 `bench.py` watchdog & A/B controls, Stage 05 gate execution, and Stage 06 `qwen4-serve` lifecycle.
- **Does not hit:** Model weights in `models/` or engine C++/CUDA source patches.

## Surfaces

| Surface | Role |
|---|---|
| `scripts/bench.py` | Polls `scripts/mem_probe.sh` (bytes stdout) and calls `scripts/stop_server.sh` |
| `bin/qwen4-serve` / `bin/qwen4-stop` | Calls `scripts/stop_server.sh` and `scripts/mem_probe.sh --verbose` |

## See

- Source: [scripts/mem_probe.sh](../../../scripts/mem_probe.sh)
- Source: [scripts/gpu_lock.sh](../../../scripts/gpu_lock.sh)
- Source: [scripts/stop_server.sh](../../../scripts/stop_server.sh)
- Source: [scripts/power_guard.sh](../../../scripts/power_guard.sh)
- Source: [scripts/gpu_microbench.py](../../../scripts/gpu_microbench.py)
