# Stage 03 — Verified Engines, Patches & Unit-Test Manifest

- **Verified date (UTC):** `2026-12-11`
- **Container & compiler:** Frozen `qwen4-engine` Distrobox (`Ubuntu 24.04`, `nvcc` `release 13.0, V13.0.88`, `gcc 13.3.0`, `cmake 3.28.3`, `ninja 1.11.1`, `TORCH_CUDA_ARCH_LIST=12.0`) per [env-report.md](../../01_environment/output/env-report.md) and [constraints.md](../../../_shared/constraints.md).
- **Verified inputs:** [env-report.md](../../01_environment/output/env-report.md) (`pass`) and [model-selection.md](../../02_model-selection/output/model-selection.md) (`pass`).

---

## 1. Track B — Custom `llama.cpp` (`custom-rtx5070ti-qwen4`, Blackwell `sm_120a`)

- **Pinned upstream base:** `ggml-org/llama.cpp` @ `42db93ea2bf0b25015d3daa2013a007dd565610b` ([UPSTREAM_BASE.txt](../../../patches/llama.cpp/UPSTREAM_BASE.txt)), already containing merged deterministic PR `#33007` (QSA `kv_rows` row lists) and PR `#34164` (direct PLE conv).
- **Verified branch HEAD:** `custom-rtx5070ti-qwen4` @ `4b57c87f357827519dc239b2442300acff87a794` (`git status` clean; `14` commits matching `14` exported `git format-patch` files `0001`–`0014` in `patches/llama.cpp/`).
- **Build & launch scripts:** [build_llama.sh](../../../scripts/build_llama.sh) (`/usr/local/cuda-13.0/bin/nvcc`, `-DCMAKE_CUDA_ARCHITECTURES=120a`, `-DGGML_CUDA_FA_QUANTS=all`) and [launch_llama.sh](../../../scripts/launch_llama.sh) (PID-file managed, compatible with `scripts/stop_server.sh`).

### Exported Patch Series (`patches/llama.cpp/0001`–`0014`)
1. `0001`: PR `#34202` (`bfc89072a`) — share draft & target compute buffers.
2. `0002`–`0003`: PR `#33879` (`5a3e86204`) — per-draft DFlash layer-input source selector + hardened self-test.
3. `0004`: PR `#34207` (`e21d61d3f`) — fused `hc_pre` weights inside `hc_pre` kernel.
4. `0005`–`0006` + `0013`: PR `#34174` (`1e2b0649f`) — `LLAMA_KV_MMAP_DIR` host-mmap QSA K/V cache + empty-env guard.
5. `0007`–`0008`: Blackwell `mmq-few` INT8 MMA half-LUT `IQ2_*`/`IQ3_XXS`/`Q2_K` decoders, RTX 5070 Ti `min_ncols` thresholds, and `L2::256B` `cp.async` prefetch.
6. `0009`–`0010`: `dflash2` anchor-row skip + `GGML_CUDA_FA_VEC_QUANT_MAX_Q` knob.
7. `0011`: `fattn-mma-f16` native in-place `Q4_0` KV Tensor-Core MMA (`DKQ=256, DV=256`), skipping `#33007` `-1` sentinels.
8. `0012`: `LLAMA_DRAFT_HEAD_PROXY` 1-bit full-vocab INT8 Tensor Core draft head proxy extended to `qwen4exp.cpp` `graph_mtp` and `dflash2.cpp` (`61.57 MiB` on `CUDA0`).
9. `0014`: `test-backend-ops` coverage for custom `mmq-few` `Q2_K`/`IQ2_*`/`IQ3_XXS`.

### Independent Verification Receipts (`@verifier`)
- **`cuobjdump` register-spill audit:**
  - `head-proxy.cu.o`: `2` kernels, max `REG:40`, `STACK:0`, `LOCAL:0`, `0` SASS `STL`/`LDL`.
  - `dsv4-hc.cu.o`: `16` kernels, max `REG:48`, `STACK:0`, `LOCAL:0`, `0` SASS `STL`/`LDL`.
  - `mmq-few.cu.o`: all `73` Blackwell INT8 MMA `mul_mat_q_few` kernels have `STACK:0`, `LOCAL:0`, `0` SASS `STL`/`LDL` (only the `8` unused upstream `mul_mat_q_few_wmma` fallback stubs have `STACK:40`).
  - `fattn-mma-f16-instance-q4_0-q4_0-256.cu.o`: `LOCAL:0` across all `74` kernels; Qwen4 GQA-8 (`ncols1=8, ncols2=8`) `STACK:16` (`5.5×` below upstream F16 `STACK:88`).
- **Serialized `test-backend-ops` (`scripts/gpu_lock.sh`):** `MUL_MAT` (`OK`), `MUL_MAT_ID` (`OK`), `FLASH_ATTN_EXT` (`OK`), `DSV4_HC_PRE` (`OK`) — `0` failures.
- **Live smoke & `temp=0` equivalence (`tanarchy Q2_K_XL` + `ngram-IQ4_NL`, 64K, `q4_0` KV):**
  - Non-speculative: `1.59s` boot, `gpu_apps=13,224/14,336 MiB`, `anon_rss=424/25,088 MiB`, `cgroup_swap=0/64 MiB`, self-deterministic at `temp=0`.
  - MTP (`--spec-draft-n-max 3`, `LLAMA_DRAFT_HEAD_PROXY=128`): `1.50s` boot, `gpu_apps=13,962/14,336 MiB`, `anon_rss=1,434/25,088 MiB`, `cgroup_swap=0/64 MiB`, `362.8 tok/s` (`94.4%` Python accept).
  - DFlash2 `Q4_K_M` (`--spec-draft-n-max 7`, `LLAMA_DRAFT_HEAD_PROXY=128`): `3.00s` boot, PR `#33879` auto-selected `attn_mix` (`1.852` vs `1.037`), `gpu_apps=13,868/14,336 MiB`, `anon_rss=1,587/25,088 MiB`, `cgroup_swap=0/64 MiB`, `424.2 tok/s`.
  - MTP & DFlash2 agreed `3/3` bit-for-bit at `temp=0` (`2/3` vs `c=1` `mmvq`, expected FP32 `mmq-few` vs FP16 `mmvq` tiebreaker); `stop_server.sh` drained cleanly to `0` GPU compute processes.

---

## 2. Track C — Native `Basalt v0.7.2` (`v0.7.2-174`, Blackwell `sm_120`)

- **Pinned commit:** `jesdga95/basalt` @ `07664a9a18107ba4938b1ceb0098806622f50642` (`v0.7.2-174-g07664a9a1`, `git status` clean; [UPSTREAM_BASE.txt](../../../patches/basalt/UPSTREAM_BASE.txt), [NOTES.md](../../../patches/basalt/NOTES.md)).
- **Build & launch scripts:** [build_basalt.sh](../../../scripts/build_basalt.sh) (`/usr/local/cuda-13.0/bin/nvcc`, `-DBASALT_MODELS=qwen4exp`, `-DCMAKE_CUDA_ARCHITECTURES=120`, isolated `engines/basalt/.venv` Python `3.12.16`) and [launch_basalt.sh](../../../scripts/launch_basalt.sh) (strict `--ple-io direct` enforcement, `--health-loading 503`, live `--vram-reserve-mib`, `POSIX_FADV_DONTNEED` hygiene, PID-file drain).
- **Custom packing readiness:** `tools/convert/convert.py --gguf --sections-from --compat-bf16` verified (`test_convert_qwen4exp_gguf.py` `13/13` OK; `0` mixed `gate!=up` layers on `tanarchy`) for local 100%-resident, Hanzi-clean `tanarchy IQ3_XXS + incoai-hf` `.basalt` packing.

### Independent Verification Receipts (`@verifier`)
- **`--ple-io ram` safety guard:** `scripts/launch_basalt.sh --ple-io ram` rejected cleanly (`rc=2`).
- **Serialized Track C1 smoke (`SC117` NVFP4, 64K, `--kv int8 --ple-io direct --resident-budget-gib 8 --drafter mtp`, `BASALT_WAIT_READY=1`):**
  - Ready in `16.65s` (`/health` `loaded=true`, `/v1/models` -> `Qwen4-35B-A3B`).
  - `scripts/mem_probe.sh --json`: PASS post-load (`gpu_apps=12,656/14,336 MiB`, `gpu_total=15,023/16,050 MiB`, `anon_rss=11,243/25,088 MiB`, `cgroup_swap=0/64 MiB`) and post-warmup (`gpu_apps=12,678`, `anon_rss=11,513`, `cgroup_swap=0`, `tripped=[]`).
  - API smoke: `reasoning_effort="none"` -> `'391'` (`reasoning_len=0`); `reasoning_effort="high"` -> `'391'` (`reasoning_len=14`).
  - `scripts/stop_server.sh` drained cleanly to `0` Basalt GPU processes; `powerprofilesctl get == balanced`.
