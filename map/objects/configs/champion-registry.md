---
type: object
cluster: configs
universe: live
status: verified
verified_date: 2026-12-12
verified_ref: main
entity: bin/qwen4-serve
description: Promoted Stage 06 champion registry (best-config.json) and live-auto-fit qwen4-serve / qwen4-stop launchers
---

# champion-registry

Promoted Stage 06 serving surface (`best-config.json`, `bin/qwen4-serve`, `bin/qwen4-stop`, symlinked at `~/.local/bin/qwen4-{serve,stop}`) exposing all 7 verified Qwen4-35B-A3B modes across Track C (`Basalt`) and Track B (`llama.cpp`).

## Why this shape

Desktop VRAM fluctuates between `12.8–15.2 GiB` free under active Hyprland/browser sessions, and CachyOS `vm.swappiness=150` swaps live RAM if stale model page cache accumulates. `bin/qwen4-serve` centralizes live `free_mib` auto-tiering (`~800 MiB` cushion), mutual stop-hook hygiene against sibling `qwen-serve`, `POSIX_FADV_DONTNEED`, and eager 1-token CUDA warmup before reporting `READY`.

## Shape

- Registry: `best-config.json` pins engine commits, HF revisions, all 7 modes (`fast`, `long`, `turbo`, `llama-fast`, `llama-dflash`, `desktop-safe`, `ultra-512k`), Stage 04 OC medians, and Stage 05 `logs/gate_*.json` receipts.
- Launcher: `bin/qwen4-serve:77-273` stops sibling `qwen-serve` (read-only) + `qwen4-engine`, probes `free_mib`, auto-falls back to `desktop-safe` when tight, drops idle file cache, launches via `scripts/launch_{basalt,llama}.sh`, and runs an engine-aware 1-token warmup.
- Stopper: `bin/qwen4-stop:1-11` drains via `scripts/stop_server.sh`, removes `box-home/tmp/kv-mmap`, and restores `powerprofilesctl set balanced`.

Citations: `best-config.json:1-130`, `bin/qwen4-serve:77-273`, `bin/qwen4-stop:1-11`

## Connected to

- **owns:** `best-config.json`, `bin/qwen4-serve`, `bin/qwen4-stop`, `~/.local/bin/qwen4-{serve,stop}`
- **owned-by:** Stage 06 (`stages/06_serve-and-publish/CONTEXT.md`)
- **joins:** [basalt-engine](../engines/basalt-engine.md), [llama-cpp-engine](../engines/llama-cpp-engine.md), [harness-scripts](../runtime/harness-scripts.md), [quality-gates](quality-gates.md)
- **looks-like-but-is-not:** Sibling `/home/para/llm-engine/bin/qwen-serve` (Qwen3.8-27B, NEVER modify!)

## If you change this

- **Hits:** Local serving UX (`qwen4-serve`, `qwen4-stop`), live VRAM auto-fit thresholds, and `README.md` documented modes.
- **Does not hit:** Sibling `/home/para/llm-engine` or engine C++ builds.

## Surfaces

| Surface | Role |
|---|---|
| Host shell (`~/.local/bin/qwen4-serve`, `qwen4-stop`) | Interactive model start/switch/status/stop |
| Local clients & browser | `http://127.0.0.1:8000/` (Web UI) & `http://127.0.0.1:8000/v1` (OpenAI API) |

## See

- Source: [bin/qwen4-serve](../../../bin/qwen4-serve)
- Source: [bin/qwen4-stop](../../../bin/qwen4-stop)
- Source: [best-config.json](../../../best-config.json)
