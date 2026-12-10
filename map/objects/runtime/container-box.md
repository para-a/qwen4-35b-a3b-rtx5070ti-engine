---
type: object
cluster: runtime
universe: live
status: verified
verified_date: 2026-12-09
verified_ref: main
entity: container/Containerfile
description: Frozen paru-Syu-immune Ubuntu 24.04 + CUDA 13.0.2 Distrobox, Btrfs NOCOW models/, and gitignored HF auth
---

# container-box

Rootless Podman Distrobox `qwen4-engine` defined by `container/Containerfile` and `container/setup_box.sh`, isolating CUDA `13.0.2` (`TORCH_CUDA_ARCH_LIST=12.0`) and Python `3.12` (`box-home/venv`) from CachyOS rolling updates.

## Why this shape

`nvcc 13.2.78` on `sm_120a` miscompiles `llama.cpp` `IQ1_S`/`IQ2_S`/`IQ3_S` `MUL_MAT` (`ERR > 0.43`), and `Basalt v0.7.2` officially targets Ubuntu 24.04 + CUDA `13.0.2` + GCC 13+. Pinning `nvidia/cuda:13.0.2-devel-ubuntu24.04` inside a dedicated Distrobox with `--home /home/para/qwen4-engine/box-home` lets both engines compile cleanly with zero host CUDA/Python changes.

## Shape

- Base image pin: `FROM docker.io/nvidia/cuda:13.0.2-devel-ubuntu24.04` + `TORCH_CUDA_ARCH_LIST="12.0"` (`container/Containerfile:6,10`)
- Hardcoded Distrobox mounts: `--home /home/para/qwen4-engine/box-home` and `--volume /home/para/qwen4-engine:/home/para/qwen4-engine:rw` (`container/setup_box.sh:25-31`)
- Compiler guard inside setup: verifies `nvcc --version` reports `release 13.0` (`container/setup_box.sh:40-42`)
- Local gitignored runtime mounts: `box-home/` (isolated `venv` + `box-home/.cache/huggingface/{token,stored_tokens}`), `models/` (`chattr +C` Btrfs NOCOW), `engines/`.

Citations: `container/Containerfile:6-13`, `container/setup_box.sh:20-62`

## Connected to

- **owns:** `qwen4-engine` Distrobox, `box-home/venv`, `box-home/.cache/huggingface/`
- **owned-by:** Host Podman + NVIDIA CDI (`nvidia.com/gpu=all`)
- **joins:** [harness-scripts](harness-scripts.md), [llama-cpp-engine](../engines/llama-cpp-engine.md), [basalt-engine](../engines/basalt-engine.md)
- **looks-like-but-is-not:** Sibling `qwen38-engine` container (`/home/para/llm-engine`) or host CachyOS Python

## If you change this

- **Hits:** `box-home/` mount path, all `distrobox enter qwen4-engine` build/launch scripts, and `sm_120` kernel compilation correctness.
- **Does not hit:** Model weights stored in `models/` or exported patches in `patches/`.

## Surfaces

| Surface | Role |
|---|---|
| Host Podman / Distrobox | Mounts `box-home/` and `/home/para/qwen4-engine` into `qwen4-engine` |
| Track B & C build/launch scripts | Compiles and runs `llama-server` and `basalt` inside `qwen4-engine` |

## See

- Source: [container/Containerfile](../../../container/Containerfile)
- Source: [container/setup_box.sh](../../../container/setup_box.sh)
