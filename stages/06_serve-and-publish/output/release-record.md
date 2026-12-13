# Stage 06 — Release Record & Qualification Summary

- **Release date (UTC):** `2026-12-13`
- **Workspace:** `/home/para/qwen4-engine` (git identity `para-a <para-a@users.noreply.github.com>`, public GitHub repo `https://github.com/para-a/qwen4-35b-a3b-rtx5070ti-engine`; Hugging Face weights remain local-only)
- **Sibling isolation:** `/home/para/llm-engine` (`git status` clean) and `~/.local/bin/qwen-{serve,stop}` confirmed 100% untouched.

## 1. Pinned Artifacts & Commits
- **Frozen container:** `localhost/qwen4-cuda130-ubuntu2404:pinned` (`docker.io/nvidia/cuda:13.0.2-devel-ubuntu2404`, `nvcc` `release 13.0, V13.0.88`, `box-home/venv` Python `3.12.16` + `torch 2.14.1+cu130`)
- **Track B (`llama.cpp`):** Upstream base `42db93ea2bf0b25015d3daa2013a007dd565610b`, branch `custom-rtx5070ti-qwen4` @ `4b57c87f357827519dc239b2442300acff87a794`, 14 exported patches `patches/llama.cpp/0001`–`0014` (`0` register spills, `0` unit-test failures).
- **Track C (`Basalt v0.7.2-174`):** Pinned commit `07664a9a18107ba4938b1ceb0098806622f50642` (unmodified upstream repo) + helper `patches/basalt/quantize_bf16_kv_proj.py`.
- **Verified weights:** All 9 acquired Hugging Face revisions verified via `hf cache verify` ([model-selection.md](../../02_model-selection/output/model-selection.md)) plus custom-packed 100%-GPU-resident `models/basalt/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS.basalt` (`28.160 GiB`, Btrfs NOCOW `C`).

## 2. Promoted Serving Surface
- **Launchers & symlinks:**
  - [bin/qwen4-serve](../../../bin/qwen4-serve) <- `~/.local/bin/qwen4-serve`
  - [bin/qwen4-stop](../../../bin/qwen4-stop) <- `~/.local/bin/qwen4-stop`
  - [best-config.json](../../../best-config.json) & [README.md](../../../README.md)
  - Updated `scripts/gpu_lock.sh` to `flock -o` (`--close`, verified `open_fds: [0, 1, 2, 3]`, zero leaked lock FD).
- **8 promoted modes:** `fast` *(default, Track C2 `tanarchy IQ3_XXS` + `incoai` DFlash2 + `--kv nvfp4` + `--vision dynamic` 64K)*, `long` *(C2 256K `--kv nvfp4 --kv-resident 20480 --vision dynamic`)*, `1m` *(C2 `1,048,576` native 1M `--kv nvfp4 --kv-resident 20480 --vision dynamic`, 7/7 PASS w/ `3/3` needles @ `524K` & `986K`)*, `turbo` *(C1 `SC117` NVFP4 MTP + `--kv nvfp4` + `--vram-reserve-mib 350` 64K, documented `ja` caveat)*, `llama-fast` *(Track B `Q2_K_XL` MTP `k=2` + `1bProxy=128` 64K)*, `llama-dflash` *(Track B `Q2_K_XL` `incoai` DFlash2 `n=5` 64K/128K)*, `desktop-safe` *(Track B `IQ2_S` MTP `k=2` + `LLAMA_KV_MMAP_DIR`, `12.4 GiB`)*, and `ultra-512k` *(Track B `Q2_K_XL` 512K `LLAMA_KV_MMAP_DIR`)*. Plus optional `--disk-cache` (16 GiB NVMe conversation cache) and `--no-vision`.

## 3. Live Smoke, Link, & Privacy Audit Receipts
- **Live `qwen4-serve --mode fast` verification:**
  - Booted `Qwen4-35B-A3B-tanarchy-IQ3_XXS` (`64K`, Track C2 Basalt) with eager 1-token warmup: `Model VRAM = 13,610 MiB / 14,336 MiB`, `Free GPU = 1,312 MiB` (`>= 500 MiB`), `anon_rss = 8,220 / 25,088 MiB`, `cgroup_swap = 0 / 64 MiB`, `host_swap_used = 0 MiB`.
  - Web UI `http://127.0.0.1:8000/` returned HTTP `200`; `/v1/chat/completions` returned `"PONG"` (`finish_reason=stop`, `reasoning_tokens=0`, DFlash2 `draft_n=6, draft_n_accepted=3`).
  - `qwen4-stop` drained cleanly to `0` GPU compute processes and restored `powerprofilesctl get == balanced`.
- **ICM Link & Index Check:** `python3 -I _tools/index.py` refreshed all 4 map indexes; `python3 -I _tools/links.py` exited `0` (`0 broken`).
- **Privacy & Secret Scan (`git ls-files`):** `0` HF/GitHub/AWS tokens, `0` personal emails, `0` tracked files under `box-home/`, `models/`, `engines/`, or `.env`.
- **External Push Status:** Public GitHub repo `https://github.com/para-a/qwen4-35b-a3b-rtx5070ti-engine` (`main` pushed after explicit user confirmation; configs, patches, scripts, and ICM docs only — zero weights, zero secrets). Nothing uploaded to Hugging Face (local-only per user preference).
