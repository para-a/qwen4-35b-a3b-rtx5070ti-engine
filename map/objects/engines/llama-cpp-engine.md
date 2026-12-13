---
type: object
cluster: engines
universe: live
status: verified
verified_date: 2026-12-12
verified_ref: main
entity: patches/llama.cpp/UPSTREAM_BASE.txt
description: Track B custom Blackwell sm_120a llama.cpp (14 patches atop 42db93ea2) and build/launch scripts
---

# llama-cpp-engine

Track B custom Blackwell `sm_120a` `llama.cpp` engine (`branch custom-rtx5070ti-qwen4 @ 4b57c87f35` atop upstream `master @ 42db93ea2b`), exported as `patches/llama.cpp/0001`–`0014` and managed by `scripts/build_llama.sh` and `scripts/launch_llama.sh`.

## Why this shape

Upstream `llama.cpp` lacked Blackwell `mmq-few` INT8 MMA decoders for `Q2_K`/`IQ2_*`/`IQ3_XXS`, in-place `Q4_0` KV Tensor-Core MMA (`DKQ=256`), the 1-bit full-vocab INT8 draft head proxy (`61.57 MiB`), and unmerged Qwen4 PRs (`#34202`, `#33879`, `#34207`, `#34174`). Keeping `engines/llama.cpp/` gitignored while exporting clean `git format-patch` diffs to `patches/llama.cpp/` guarantees reproducible CUDA `13.0.2` rebuilds.

## Shape

- Upstream base pin: `patches/llama.cpp/UPSTREAM_BASE.txt` (`42db93ea2bf0b25015d3daa2013a007dd565610b`, includes merged deterministic `#33007` + `#34164`).
- Exported patches: `patches/llama.cpp/0001`–`0014` (`0` SASS `STL`/`LDL` register spills on custom kernels; `0` failures across `MUL_MAT`, `MUL_MAT_ID`, `FLASH_ATTN_EXT`, `DSV4_HC_PRE`).
- Build & launch: `scripts/build_llama.sh` (`/usr/local/cuda-13.0/bin/nvcc`, `-DCMAKE_CUDA_ARCHITECTURES=120a`, `-DGGML_CUDA_FA_QUANTS=all`) and `scripts/launch_llama.sh` (forwards `GGML_CUDA_FA_VEC_QUANT_MAX_Q`, `LLAMA_DRAFT_HEAD_PROXY`, `LLAMA_KV_MMAP_DIR`; writes `logs/{inner,server}.pid`).

Citations: `patches/llama.cpp/UPSTREAM_BASE.txt:1-25`, `scripts/build_llama.sh:1-40`, `scripts/launch_llama.sh:1-36`

## Connected to

- **owns:** `patches/llama.cpp/0001`–`0014`, `scripts/build_llama.sh`, `scripts/launch_llama.sh`
- **owned-by:** Stage 03 (`stages/03_engines-and-patches/output/patch-manifest.md`)
- **joins:** [container-box](../runtime/container-box.md), [harness-scripts](../runtime/harness-scripts.md), [champion-registry](../configs/champion-registry.md)
- **looks-like-but-is-not:** [basalt-engine](basalt-engine.md) (Track C native `.basalt` engine)

## If you change this

- **Hits:** `bin/qwen4-serve` Track B modes (`llama-fast`, `llama-dflash`, `desktop-safe`, `ultra-512k`), `patches/llama.cpp/`, and Stage 03 unit tests.
- **Does not hit:** Track C `Basalt` binaries or `.basalt` packs.

## Surfaces

| Surface | Role |
|---|---|
| `bin/qwen4-serve` | Invokes `scripts/launch_llama.sh` for Track B modes |
| `qwen4-engine` Distrobox | Compiles and runs `engines/llama.cpp/build/bin/llama-server` |

## See

- Source: [patches/llama.cpp/UPSTREAM_BASE.txt](../../../patches/llama.cpp/UPSTREAM_BASE.txt)
- Source: [scripts/build_llama.sh](../../../scripts/build_llama.sh)
- Source: [scripts/launch_llama.sh](../../../scripts/launch_llama.sh)
