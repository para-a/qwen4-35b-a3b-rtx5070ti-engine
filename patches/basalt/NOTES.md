# Track C — Basalt (`jesdga95/basalt`) Phase A Audit Notes

## 1. Pinned Upstream & Build Verification
- **Pinned commit:** `07664a9a18107ba4938b1ceb0098806622f50642` (`v0.7.2-174-g07664a9a1`, see `UPSTREAM_BASE.txt`).
- **Why post-`v0.7.2` `main`:** Keeps `PROJECT_VERSION=0.7.2` while picking up major 16 GB `qwen4exp` optimizations & fixes:
  - `80b9e531f` + `bdd1e361a`: NVFP4 decode experts on CUDA0 run on 16-bit tensor-core tiles even when other experts spill to RAM, with Blackwell PDL kernel chaining.
  - `631600e40` + `ade36f677`: NVFP4 verify & batch windows on tensor-core attention, plus wide-window `Q8_0` MMA kernel for `dense_tc`.
  - `cc48d62c6` + `a4851c19e`: Streamed `q4_0`/`nvfp4` KV cache with fused decode prelude and PDL-linked resolve.
  - `--health-loading 503` (`e4c59959f`, aligns `/health` loading contract with `llama-server`: `503` while loading, `200` when ready).
  - Batched DFlash 2 CUDA graph capture & tight-VRAM graph reserve (`cc674b300`, `b3477363d`), STQ-Trellis `v8` support (`ea11eeeec`), `qwen4exp` serving read-race fixes, per-request thinking temperature, and control-vector 65536 chunk launch fix.
- **CUDA `13.0.2` / Ubuntu 24.04 Build Flags:**
  - `CMakeLists.txt` requires CMake `>= 3.24`, CUDA `>= 13.0`, C++20 (GCC 13+ on Ubuntu 24.04), Python `>= 3.12`.
  - `cmake/target_arch.cmake` auto-selects `CMAKE_CUDA_ARCHITECTURES=120` on x86-64 and `BASALT_CUDA_ARCH_A=120a-real` for FP4 / block-scaled tensor-core targets.
  - Lean build flags: `-DBASALT_MODELS=qwen4exp -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_COMPILER=/usr/local/cuda-13.0/bin/nvcc`.
  - Binaries (`basalt`, `basalt-bench`, `basalt-probe`, `basalt-vision`) are placed in `engines/basalt/bin/`.
  - `basalt-vision` loads FFmpeg via `dlopen` at runtime (`src/vision/ffmpeg_api.cpp`); no extra compile-time apt packages needed.
  - `basalt serve` (`src/program/cli/serve.cpp`) `exec`s `<install_root>/.venv/bin/python` (fallback `python3`) with `-m serve.server --engine-bin <exe>`. Installing `requirements.txt` into `engines/basalt/.venv` keeps dependencies isolated from `box-home/venv`.
  - `SIGTERM` to the `serve.server` PID triggers graceful `QUIT` to the child C++ `basalt --serve` process and `lifeline.reap()` cleanup (`serve/server.py` L771–815).

## 2. Verified OpenAI API & CLI Parameters
- **Thinking Toggle (`serve/frontend.py` L111–128, `serve/models/qwen4.py` L130–135):**
  - Top-level `"reasoning_effort": "none"` (or `"off"`) → `{"enable_thinking": False}` (thinking OFF, `<think></think>`).
  - Top-level `"reasoning_effort": "high"` → `{"reasoning_effort": "high"}` (thinking HIGH via `Qwen4ChatEncoder`).
  - `"xhigh"` / `"max"` → `"xhigh"`.
- **Critical Memory Hygiene Flags for 16 GB VRAM / 30.89 GiB RAM Host (`vm.swappiness=150`):**
  - `--ple-io direct`: **Mandatory.** Reads `10.73 GiB` PLE n-gram table via 4 KiB direct SSD reads (0 host RAM). `launch_basalt.sh` enforces `--ple-io direct` and rejects `--ple-io ram`.
  - `--kv int8`: Recommended KV quantization (half of `fp16` VRAM); `--kv q4_0` / `nvfp4` also supported.
  - `--kv-resident N`: KV streaming (min `20480` cells in VRAM, full KV in pinned RAM; freed VRAM goes to expert slots).
  - `--vram-reserve-mib N`: Default `700` on `qwen4exp` (shrinks down to `300` if needed); tune so `VRAM <= 14.0 GiB` and total GPU `<= 16,050 MiB`.
  - `--ram-reserve-mib N` (default `2048`) & `--checkpoint-pool-mib N` (default `4096`): Important for keeping host anon RSS `<= 24.5 GiB` and `SwapUsed <= 64 MiB` on 30.89 GiB RAM.
  - `--drafter dflash2|mtp|dmtp`, `--spec N` (default `8`, `0` = no speculation).
  - `--health-loading 503`: Returns HTTP `503` on `/health` until weights finish loading.
  - `--script-filter auto`: Built-in zero-repack cross-lingual CJK leakage guard (`-10` logit penalty with adaptive unlock).
  - `--control-vector-scaled FILE:SCALE` + `--cvec-mode project`: Built-in orthogonal projection control vectors.

## 3. Custom `.basalt` Packing Audit (`tools/convert/convert.py`)
- **Can we pack `tanarchy` GSQ-RCO `IQ3_XXS` + `DFlash2` into a 100%-resident `.basalt` pack with baked `LPFchan` v3.2?**
  - **Yes — natively supported** via:
    ```bash
    engines/basalt/.venv/bin/python engines/basalt/tools/convert/convert.py \
      --gguf <tanarchy-IQ3_XXS-00001-of-00002.gguf> \
      --sections-from <SC117-or-base.basalt> \
      --compat-bf16 \
      --name "Qwen4-35B-A3B tanarchy GSQ-RCO IQ3_XXS" \
      --out <out.basalt>
    ```
  - **Verified behavior (`tools/convert/arch/qwen4exp.py`, `model_sections.py`, `src/kernels/cuda/iq_kernels.cu`):**
    1. `expand_shards()` loads shard-1 (backbone) + shard-2 (`ngram-IQ4_NL`, either matching `-00002-of-00002.gguf` or passed via repeated `--gguf`).
    2. `Qwen4Exp.split_source()` drops `blk.40` (`nextn_predict_layers=1`) and splits merged GGUF weights (`attn_qkv_gate`, `ssm_beta_alpha`, `hc_*_down_inject`).
    3. `Experts()` packs all 40 × 256 routed experts byte-for-byte. `GU_FMTS` / `D_FMTS` / `MMVQ_FMTS` in `iq_kernels.cu` natively support all ISTA GSQ-RCO formats (`IQ2_XXS`, `IQ2_XS`, `IQ2_S`, `IQ3_XXS`, `IQ3_S`, `IQ4_XS`, `IQ4_NL`, `Q2_K`, `Q3_K`, `Q4_K`, `Q5_K`, `Q6_K`, `Q8_0`, `Q2_0`).
    4. `--compat-bf16` converts any quantized `hc_*` / `indexer.*` / `ssm_*` tensors to BF16 once (`hc8` is then built automatically).
    5. `--sections-from` copies `dflash2`, `mtp/draft_vocab`, and `vision/mmproj` byte-for-byte (dropping `SC117`'s `--one-copy` `hc_fp8`-dependent MTP layer cleanly). Alternatively, `--drafter <DFlash2_safetensors_dir> --into <pack.basalt> --undo-dir <dir>` attaches `RadixArk` or `incoai` DFlash2 directly.
  - **Live dry-run verified (`2026-12-10` on `tanarchy` `Q2_K_XL` + `ngram-IQ4_NL` + `incoai-hf`):**
    - `convert.py --gguf ...Q2_K_XL-00001-of-00002.gguf --compat-bf16 --no-vision --dry-run` exited `0` (`12` sections, `25.847 GiB`, `experts=10.320 GiB`, `dense=1.740 GiB`, `hc8=0.339 GiB`, `gguf=13.415 GiB`, cleanly dropped `blk.40` next-n layer).
    - **0** layers have mixed `gate != up` quant types (`mixed=[]`); all per-layer expert quant types (`IQ1_S`, `IQ2_XXS`, `IQ2_XS`, `IQ2_S`, `IQ3_XXS`, `IQ3_S`) are natively in `GU_FMTS`/`D_FMTS` — zero `GU_MIX` patch needed.
    - `dflash2_attach.dflash2_record()` passed cleanly on `models/dflash2/incoai-hf` (`layers=5, block=8, target_layers=[19, 23, 27, 31, 35], window=2048, rank=256, top_k=16`), confirming we can attach either `SC117`'s `RadixArk` DFlash2 (`--sections-from`) or `incoai` long-context DFlash2 (`--drafter --into --undo-dir`) with zero patches.
  - **Zero-repack fallback:** Before packing, Stage 05 can also test Basalt's built-in `--script-filter auto` if `SC117`/`raghualgt` shows Hanzi leakage.

## 4. Stage 03 C1 Smoke Result & CachyOS `vm.swappiness=150` RAM Hygiene Finding
- **Track C1 (`SC117` NVFP4, `Qwen4-35B-A3B-abliterated-NVFP4.basalt`, `64K`, `--kv int8 --ple-io direct --resident-budget-gib 8 --ram-reserve-mib 8192 --checkpoint-pool-mib 512`):**
  - Ready in `5s` (`3.2s` weight load: `cuda0=12.0 GiB`, `ram=7.6 GiB`, `0.0 GiB` on SSD).
  - `mem_probe.sh` **PASS** post-load and post-warmup: `gpu_apps_mib=13600/14336`, `gpu_total_mib=14328/16050`, `anon_rss_mib=12183/25088`, `mmap_file_cache_mib=3434`, `cgroup_swap_mib=6/64` (`0` delta), `tripped=[]`.
  - Smoke completions (balanced profile, pre-OC): `warmup-1tok` OK, `think-off` (`reasoning_effort="none"`) -> `'391'` (`reasoning_len=0`), `code-off` (`256` tok Python) -> `501.1 tok/s` (`acc=80%`, `dl=5.0`, `hit=90.7%`, `pcie=0.0%`), `think-high` (`reasoning_effort="high"`) -> `'391'` (`reasoning_len=14`, `633.3 tok/s`, `acc=97%`, `dl=6.7`). `stop_server.sh` drained cleanly (`0` GPU processes).
- **CachyOS `vm.swappiness=150` swap-spill root cause & fix:**
  - Leaving `16–17 GiB` of stale `llama.cpp` `mmap` GGUF page cache in `qwen4-engine`'s cgroup alongside `12–20 GiB` of Basalt pinned/anon RAM pushes `file_cache + anon_rss` near `30.89 GiB`, causing CachyOS `vm.swappiness=150` to swap `~1.0–1.1 GiB` of Basalt's unpinned anon RAM into `zram0` instead of evicting dead GGUF file cache.
  - Fixed directly in `scripts/launch_basalt.sh`: (1) non-root `posix_fadvise(POSIX_FADV_DONTNEED)` on idle `models/gguf/**/*.gguf` files after `stop_server.sh`; (2) live-probed `--vram-reserve-mib` floor (`max(700, total - used - 14150)`) keeping `gpu_apps_mib <= 14.0 GiB`; (3) default `--ram-reserve-mib 8192 --checkpoint-pool-mib 512`.

## 5. Track C2 Custom Pack (`tanarchy` `IQ3_XXS` + `incoai-hf` DFlash2 + `Q8_0` `attn_k/v`)
- **Artifact:** `models/basalt/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS.basalt` (`28.160 GiB`, 16 sections SHA-256 verified, Btrfs NOCOW `C`).
- **Root-cause fix for ISTA GSQ-RCO GGUFs in Basalt:** ISTA's `IQ3_XXS` GGUF stores the 20 small `blk.*.attn_{k,v}.weight` projections as `BF16` (`40 MiB`), which Basalt's `qwen4exp` verify graph (`record_qsa.cpp` L40) requires as quantized native tensors (`native_data != nullptr`). `patches/basalt/quantize_bf16_kv_proj.py` converts those 20 tensors once to `Q8_0` (`ggml` reference rounding) and updates `dense.index` to native kind-0 without touching upstream `engines/basalt`.
- **Verified results (`200`–`205`, `0` swap, `flags: []`):** `99.9–100.0%` GPU expert hit rate (`13.29 GiB` VRAM, `8.1–12.0 GiB` anon RSS), 4/4 DE/FR/JA/EN Hanzi clean, `293.8 tok/s` 64K OFF / `267.1 tok/s` 64K Think-HIGH, **`3/3` needles @ `63,115` tok (`8,841` pp / `249.9` dec)** at 128K and **`3/3` needles @ `105,107` tok (`9,033` pp / `267.9` dec)** at 256K (`--kv int8 --kv-resident 20480`).
- **Operational note:** If `qwen4-engine` starts cold inside `scripts/gpu_lock.sh`, `conmon` inherits FD 9 on `logs/gpu.lock` until the container restarts; start/ensure `qwen4-engine` is running outside `gpu_lock.sh` (or use `flock -o` in `gpu_lock.sh`).
