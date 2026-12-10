---
type: process
status: verified
consumes: [../objects/runtime/container-box.md]
produces: [../objects/runtime/container-box.md]
description: Build and verify the frozen CUDA 13.0.2 qwen4-engine Distrobox, Btrfs NOCOW models/, and HF auth
---

# provision-container

Builds the frozen Ubuntu 24.04 + CUDA `13.0.2` Podman Distrobox `qwen4-engine`, sets up `box-home/venv`, verifies Btrfs NOCOW `models/`, and checks `hf auth whoami`.

## Input -> Movement -> Output

`container/Containerfile` + `container/setup_box.sh` -> Podman image build + Distrobox create + `uv` Python 3.12/PyTorch/HF install -> verified `qwen4-engine` box and `stages/01_environment/output/env-report.md`.

## Why this shape

Keeps all CUDA `13.0.2` and Python dependencies isolated inside `qwen4-engine` (`box-home/`), immune to CachyOS `paru -Syu` upgrades and free of the `nvcc 13.2.78` `sm_120a` miscompilation bug.

## Steps

1. Verify `chattr +C models/` (`lsattr -d models/` shows `C`) before weight downloads.
2. Run `bash container/setup_box.sh` (`container/setup_box.sh:10-62`).
3. Confirm `nvcc --version` reports `release 13.0`, PyTorch detects RTX 5070 Ti `sm_120`, and `hf auth whoami` prints username only (`container/setup_box.sh:40-61`).

## If you change this

- **Hits:** [container-box](../objects/runtime/container-box.md), all Stage 03 builds.
- **Does not hit:** Sibling `/home/para/llm-engine` or host Python/CUDA.

## Surfaces

- Executed by Stage 01 (`stages/01_environment/CONTEXT.md`).

## See

- Source: [container/setup_box.sh](../../container/setup_box.sh)
