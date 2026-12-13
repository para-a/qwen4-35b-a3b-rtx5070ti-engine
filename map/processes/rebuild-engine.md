---
type: process
status: verified
consumes: [../objects/runtime/container-box.md, ../objects/engines/llama-cpp-engine.md, ../objects/engines/basalt-engine.md]
produces: [../objects/engines/llama-cpp-engine.md, ../objects/engines/basalt-engine.md]
description: Rebuild Track B llama.cpp (14 sm_120a patches) or Track C Basalt v0.7.2 inside CUDA 13.0.2, verify kernels, and re-export patches
---

# rebuild-engine

Rebuilds Track B (`engines/llama.cpp` @ `custom-rtx5070ti-qwen4`) and/or Track C (`engines/basalt` @ `07664a9a18`) inside the frozen CUDA `13.0.2` Distrobox (`qwen4-engine`), runs CUDA backend unit tests, and exports clean `git format-patch` diffs under `patches/llama.cpp/`.

## Input -> Movement -> Output

Pinned upstream commit + `patches/llama.cpp/0001`–`0014` or `patches/basalt/UPSTREAM_BASE.txt` -> `scripts/build_{llama,basalt}.sh` inside `qwen4-engine` (`nvcc 13.0.88`, `sm_120a`) -> compiled binaries (`engines/llama.cpp/build/bin/llama-server`, `engines/basalt/bin/basalt`) + verified unit tests + freshly exported patches.

## Why this shape

`engines/` is gitignored and never pushed to GitHub; exporting every `llama.cpp` commit via `git format-patch` under `patches/llama.cpp/` and compiling exclusively with `/usr/local/cuda-13.0/bin/nvcc` avoids `nvcc 13.2.78` `sm_120a` miscompilations and guarantees reproducible rebuilds.

## Steps

1. Confirm `nvcc --version` inside `qwen4-engine` reports `release 13.0` (`container/setup_box.sh:40-42`).
2. Run `bash scripts/build_llama.sh` (`scripts/build_llama.sh:1-47`) and/or `bash scripts/build_basalt.sh` (`scripts/build_basalt.sh:1-72`).
3. Under `scripts/gpu_lock.sh`, run `test-backend-ops` (`MUL_MAT`, `MUL_MAT_ID`, `FLASH_ATTN_EXT`, `DSV4_HC_PRE`) and verify `0` failures and `0` SASS register spills (`stages/03_engines-and-patches/CONTEXT.md`).
4. Re-export any new `llama.cpp` commits into `patches/llama.cpp/` via `git format-patch` and update `stages/03_engines-and-patches/output/patch-manifest.md`.

## If you change this

- **Hits:** [llama-cpp-engine](../objects/engines/llama-cpp-engine.md), [basalt-engine](../objects/engines/basalt-engine.md), Stage 03 unit tests, and `bin/qwen4-serve` binaries.
- **Does not hit:** Local model weights in `models/` or sibling `/home/para/llm-engine`.

## Surfaces

- Executed in Stage 03 (`stages/03_engines-and-patches/CONTEXT.md`) or whenever updating upstream commits / CUDA kernels.

## See

- Source: [scripts/build_llama.sh](../../scripts/build_llama.sh)
- Source: [scripts/build_basalt.sh](../../scripts/build_basalt.sh)
- Source: [patches/llama.cpp/UPSTREAM_BASE.txt](../../patches/llama.cpp/UPSTREAM_BASE.txt)
- Source: [patches/basalt/UPSTREAM_BASE.txt](../../patches/basalt/UPSTREAM_BASE.txt)
