# 03_engines-and-patches - build llama.cpp and Basalt v0.7.2 and unit-test

One job: build custom Blackwell `sm_120` `llama.cpp` (Track B) and native `Basalt v0.7.2` (Track C) inside the frozen CUDA `13.0.2` container, export clean patch series, and pass unit, spill, equivalence, and memory-probe smoke tests.

## Inputs
- Working (this run): `../01_environment/output/env-report.md`
- Working (this run): `../02_model-selection/output/model-selection.md`
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../scripts/gpu_lock.sh`
- Reference (every run): `../../scripts/mem_probe.sh`
- Reference (every run): `../../scripts/stop_server.sh`

Do NOT load: `stages/04`–`06`, `configs/`, or `logs/gate_*.json`.

## Process
1. Confirm Stage 01 and Stage 02 `output/check.md` files start with `pass`.
2. **Track B (`llama.cpp`):** Pin upstream base SHA in `patches/llama.cpp/UPSTREAM_BASE.txt`, cherry-pick unmerged Qwen4 PRs (`#33007`, `#34202`, `#33879`/`#33695`, `#34174`), rebase Blackwell patches `0001`–`0007` (extending `0007` to `qwen4exp.cpp` `graph_mtp` and `dflash2.cpp`), compile inside `qwen4-engine` with `/usr/local/cuda-13.0` (`-DCMAKE_CUDA_ARCHITECTURES=120a`), and export `git format-patch` series to `patches/llama.cpp/`.
3. **Track C (`Basalt v0.7.2`):** Pin commit SHA in `patches/basalt/UPSTREAM_BASE.txt`, compile `-DBASALT_MODELS=qwen4exp -G Ninja -DCMAKE_BUILD_TYPE=Release` inside `qwen4-engine` (CUDA `13.0.2`), and enforce `--ple-io direct` in `scripts/launch_basalt.sh`.
4. Under `scripts/gpu_lock.sh`, run `test-backend-ops` (`MUL_MAT`, `MUL_MAT_ID`, `FLASH_ATTN_EXT`), `cuobjdump` register-spill verification (`0` spills), greedy `temp=0` equivalence against upstream `master`, and `scripts/mem_probe.sh` load/warmup smoke tests for Track B and Track C.
5. Record pinned SHAs, patches, test counts, and smoke-test readings in `output/patch-manifest.md`.

## Outputs
- `patch-manifest.md` -> `output/`
- `check.md` -> `output/`
- Exported patches -> `../../patches/llama.cpp/` and `../../patches/basalt/`

## Check
All `test-backend-ops` suites pass with `0` failures, `cuobjdump` shows `0` register spills on custom kernels, engine repos have clean `git status` matching exported `patches/`, Track B passes greedy `temp=0` equivalence, and both tracks pass `mem_probe.sh` (`VRAM <= 14.0 GiB`, `RAM <= 24.5 GiB`, `SwapUsed <= 64 MiB`). Write `output/check.md` starting with `pass` or `fail: <why>`.
