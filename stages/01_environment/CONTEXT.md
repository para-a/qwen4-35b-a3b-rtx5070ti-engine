# 01_environment - provision container, storage, auth, and harness

One job: scaffold `/home/para/qwen4-engine`, provision the frozen CUDA `13.0.2` `qwen4-engine` Distrobox, verify Btrfs NOCOW `models/`, propagate Hugging Face credentials into gitignored `box-home/`, install the upgraded harness scripts, and confirm hardware baselines.

## Inputs
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../_shared/hardware-ceilings.md`
- Reference (every run): `../../container/Containerfile`
- Reference (every run): `../../container/setup_box.sh`

Do NOT load: `stages/02`–`06`, `configs/`, `patches/`, or `logs/`.

## Process
1. Confirm `container/Containerfile` pins `nvidia/cuda:13.0.2-devel-ubuntu24.04` and `TORCH_CUDA_ARCH_LIST="12.0"` (never `nvcc 13.2.78`).
2. Ensure `models/` has Btrfs NOCOW (`chattr +C models/ && lsattr -d models/`) before creating subdirs or downloading weights.
3. Run `bash container/setup_box.sh` to create `qwen4-engine` (`--home /home/para/qwen4-engine/box-home`) and `box-home/venv`, keeping host CUDA and host Python untouched.
4. Propagate host HF credentials cleanly into gitignored `box-home/.cache/huggingface/{token,stored_tokens}` (`0600`) and verify with `hf auth whoami` (username only; never print tokens).
5. Run `bash scripts/gpu_lock.sh distrobox enter qwen4-engine -- /home/para/qwen4-engine/box-home/venv/bin/python scripts/gpu_microbench.py` and verify `python3 -I _tools/links.py` exits `0`.
6. Write verified versions, paths, and microbench numbers into `output/env-report.md` and `output/check.md`.

## Outputs
- `env-report.md` -> `output/`
- `check.md` -> `output/`

## Check
Inside `qwen4-engine`, `nvcc --version` reports `13.0` (not `13.2.78`), PyTorch detects RTX 5070 Ti `sm_120`, `lsattr -d models/` shows `C`, `hf auth whoami` succeeds with zero token leaks, `git ls-files` contains zero secrets, and `python3 -I _tools/links.py` exits `0`. Write `output/check.md` starting with `pass` or `fail: <why>`.
