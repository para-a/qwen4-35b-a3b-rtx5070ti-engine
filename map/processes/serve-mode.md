---
type: process
status: verified
consumes: [../objects/configs/champion-registry.md, ../objects/engines/basalt-engine.md, ../objects/engines/llama-cpp-engine.md, ../objects/runtime/harness-scripts.md]
produces: [../objects/configs/champion-registry.md]
description: Launch, live-fit, warm up, and cleanly stop qualified Qwen4-35B-A3B serving modes via qwen4-serve / qwen4-stop
---

# serve-mode

Starts any of the 7 verified Qwen4-35B-A3B serving modes via `qwen4-serve` with mutual stop-hook hygiene, live VRAM auto-fit, page-cache eviction, and 1-token CUDA warmup, then drains cleanly via `qwen4-stop`.

## Input -> Movement -> Output

`--mode <mode>` + live `nvidia-smi memory.free` -> stop sibling/active servers -> evict idle weight page cache -> launch Track C (`Basalt`) or Track B (`llama.cpp`) -> eager 1-token warmup -> `READY` on `http://127.0.0.1:8000/`.

## Why this shape

Prevents desktop VRAM OOMs, sibling port-8000 conflicts with `qwen-serve`, and CachyOS `vm.swappiness=150` swap storms during tier switches.

## Steps

1. Drain sibling `/home/para/llm-engine/scripts/stop_server.sh` (read-only) and `scripts/stop_server.sh` (`bin/qwen4-serve:78-82`).
2. Probe live `memory.free` and auto-tier to `desktop-safe` if desktop headroom is tight (`bin/qwen4-serve:84-112`).
3. Evict clean page cache on idle model files via `POSIX_FADV_DONTNEED`, launch server, and execute engine-aware 1-token warmup (`bin/qwen4-serve:220-273`).
4. Stop via `qwen4-stop` to drain PIDs, clear `box-home/tmp/kv-mmap`, and restore `balanced` (`bin/qwen4-stop:1-11`).

## If you change this

- **Hits:** [champion-registry](../objects/configs/champion-registry.md), local clients on port `8000`.
- **Does not hit:** Historical Stage 04 `ledger.jsonl` or Stage 05 `logs/gate_*.json`.

## Surfaces

- Invoked by user via `~/.local/bin/qwen4-serve` and `~/.local/bin/qwen4-stop`.

## See

- Source: [bin/qwen4-serve](../../bin/qwen4-serve)
- Source: [bin/qwen4-stop](../../bin/qwen4-stop)
