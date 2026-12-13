---
type: object
cluster: configs
universe: live
status: verified
verified_date: 2026-12-13
verified_ref: main
entity: bin/qwen4-serve
description: Promoted champion registry (best-config.json) and live-auto-fit 8-mode qwen4-serve / qwen4-stop launchers
---

# champion-registry

Promoted serving surface (`best-config.json`, `bin/qwen4-serve`, `bin/qwen4-stop`, symlinked at `~/.local/bin/qwen4-{serve,stop}`) exposing all 8 verified Qwen4-35B-A3B modes across Track C (`Basalt`, up to `1,048,576` native 1M context with `--kv nvfp4` & `--vision dynamic`) and Track B (`llama.cpp`).

## Why this shape

Desktop VRAM fluctuates between `12.5–15.5 GiB` free under active Hyprland/browser/Discord sessions, and CachyOS `vm.swappiness=150` swaps live RAM if stale model page cache accumulates. `bin/qwen4-serve` centralizes dynamic Track C VRAM scaling (`--vram-reserve-mib 350`, `--ram-reserve-mib 3072`, fallback to `desktop-safe` below `11.5 GiB` free), mutual stop-hook hygiene against sibling `qwen-serve`, `POSIX_FADV_DONTNEED`, optional `--disk-cache` / `--no-vision`, and eager 1-token CUDA warmup before reporting `READY`.

## Shape

- Registry: `best-config.json` (schema v2) pins engine commits, HF revisions, all 8 modes (`fast`, `long`, `1m`, `turbo`, `llama-fast`, `llama-dflash`, `desktop-safe`, `ultra-512k`), Stage 04 + Wave 5 OC medians, and 7/7 `logs/gate_*.json` receipts.
- Launcher: `bin/qwen4-serve:83-365` stops sibling `qwen-serve` (read-only) + `qwen4-engine`, probes `free_mib`, auto-falls back to `desktop-safe` when VRAM is very tight, drops idle file cache, launches via `scripts/launch_{basalt,llama}.sh`, and runs an engine-aware 1-token warmup.
- Stopper: `bin/qwen4-stop:1-11` drains via `scripts/stop_server.sh`, removes `box-home/tmp/kv-mmap`, and restores `powerprofilesctl set balanced`.

Citations: `best-config.json:1-185`, `bin/qwen4-serve:83-365`, `bin/qwen4-stop:1-11`

## Connected to

- **owns:** `best-config.json`, `bin/qwen4-serve`, `bin/qwen4-stop`, `~/.local/bin/qwen4-{serve,stop}`
- **owned-by:** Stage 06 (`stages/06_serve-and-publish/CONTEXT.md`)
- **joins:** [basalt-engine](../engines/basalt-engine.md), [llama-cpp-engine](../engines/llama-cpp-engine.md), [harness-scripts](../runtime/harness-scripts.md), [quality-gates](quality-gates.md)
- **looks-like-but-is-not:** Sibling `/home/para/llm-engine/bin/qwen-serve` (Qwen3.8-27B, NEVER modify!)

## If you change this

- **Hits:** Local serving UX (`qwen4-serve`, `qwen4-stop`), live VRAM auto-fit thresholds, `README.md` documented modes, and [serve-mode](../../processes/serve-mode.md).
- **Does not hit:** Sibling `/home/para/llm-engine` or engine C++ builds.

## Surfaces

| Surface | Role |
|---|---|
| Host shell (`~/.local/bin/qwen4-serve`, `qwen4-stop`) | Interactive model start/switch/status/stop (`--mode`, `--ctx`, `--disk-cache`, `--no-vision`) |
| Local clients & browser | `http://127.0.0.1:8000/` (Web UI w/ vision) & `http://127.0.0.1:8000/v1` (OpenAI API) |

## See

- Source: [bin/qwen4-serve](../../../bin/qwen4-serve)
- Source: [bin/qwen4-stop](../../../bin/qwen4-stop)
- Source: [best-config.json](../../../best-config.json)
