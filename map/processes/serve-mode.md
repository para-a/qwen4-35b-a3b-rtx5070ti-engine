---
type: process
status: verified
consumes: [../objects/configs/champion-registry.md, ../objects/engines/basalt-engine.md, ../objects/engines/llama-cpp-engine.md, ../objects/runtime/harness-scripts.md]
produces: [../objects/configs/champion-registry.md]
description: Launch, live-fit, warm up, and cleanly stop all 8 qualified Qwen4-35B-A3B serving modes (64K to 1M) via qwen4-serve / qwen4-stop
---

# serve-mode

Starts any of the 8 verified Qwen4-35B-A3B serving modes (`fast`, `long`, `1m`, `turbo`, `llama-fast`, `llama-dflash`, `desktop-safe`, `ultra-512k`) via `qwen4-serve` with mutual stop-hook hygiene, live VRAM auto-fit, page-cache eviction, `--vision dynamic`, optional `--disk-cache`, and 1-token CUDA warmup, then drains cleanly via `qwen4-stop`.

## Input -> Movement -> Output

`--mode <mode>` + optional `--ctx`/`--disk-cache`/`--no-vision` + live `nvidia-smi memory.free` -> stop sibling/active servers -> evict idle weight page cache -> launch Track C (`Basalt`) or Track B (`llama.cpp`) -> eager 1-token warmup -> `READY` on `http://127.0.0.1:8000/`.

## Why this shape

Prevents desktop VRAM OOMs across varying Hyprland/browser/Discord GPU loads, eliminates sibling port-8000 conflicts with `qwen-serve`, and suppresses CachyOS `vm.swappiness=150` swap storms during tier switches and `1M` context runs.

## Steps

1. Drain sibling `/home/para/llm-engine/scripts/stop_server.sh` (read-only) and `scripts/stop_server.sh` (`bin/qwen4-serve:83-87`).
2. Probe live `memory.free` and auto-tier to `desktop-safe` if headroom is below mode floors (`11,500 MiB` for Track C dynamic modes; `13,600–13,800 MiB` for fixed Track B modes) (`bin/qwen4-serve:89-116`).
3. Evict clean page cache on idle model files via `POSIX_FADV_DONTNEED`, launch server via `scripts/launch_{basalt,llama}.sh`, and execute engine-aware 1-token warmup before printing `READY` (`bin/qwen4-serve:290-360`).
4. Stop via `qwen4-stop` to drain PIDs, clear `box-home/tmp/kv-mmap`, and restore `balanced` (`bin/qwen4-stop:1-11`).

## If you change this

- **Hits:** [champion-registry](../objects/configs/champion-registry.md), local clients on port `8000`.
- **Does not hit:** Historical Stage 04 `ledger.jsonl` or Stage 05 `logs/gate_*.json`.

## Surfaces

- Invoked by user via `~/.local/bin/qwen4-serve` and `~/.local/bin/qwen4-stop`.

## See

- Source: [bin/qwen4-serve](../../bin/qwen4-serve)
- Source: [bin/qwen4-stop](../../bin/qwen4-stop)
