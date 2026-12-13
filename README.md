# Qwen4-35B-A3B RTX 5070 Ti Engine (`sm_120`)

A self-contained, update-proof local inference stack for abliterated **`Qwen4-35B-A3B`** on an **RTX 5070 Ti (16 GB GDDR7)** + **Ryzen 7 9850X3D** (CachyOS Linux).

Combines native Blackwell **`Basalt v0.7.2-174`** (custom-packed 100%-GPU-resident **`tanarchy` GSQ-RCO `IQ3_XXS`** + `incoai` DFlash2 + `LPFchan` v3.2 multilingual fix, plus `SC117` NVFP4) and custom-patched **`llama.cpp`** (14 Blackwell `sm_120a` & Qwen4 patches) inside a frozen CUDA `13.0.2` Distrobox (`paru -Syu`-immune) — scaling from a `173.1 tok/s` baseline to **`293.8 tok/s` default (`452` Py) / `357.2 tok/s` turbo (`524` Py)** and up to **256K–512K context**, strictly under `14.0 GiB` VRAM and `0 MiB` container swap.

---

## Quick Start

```bash
qwen4-serve                    # Default `fast` mode (Track C2 Basalt IQ3_XXS + DFlash2, 64K)
qwen4-serve --mode long        # 256K long-context champion (3/3 needles @ 246K in 27.3s)
qwen4-serve --mode turbo       # Max English/code speed (Track C1 Basalt SC117 NVFP4, 64K)
qwen4-serve --mode llama-fast  # Fast-boot (~2.6s) custom llama.cpp (Q2_K_XL + MTP + 1bProxy)
qwen4-serve --mode llama-dflash # Custom llama.cpp Q2_K_XL + incoai DFlash2 (64K/128K)
qwen4-serve --mode desktop-safe # Heavy-desktop safe (12.4 GiB VRAM, IQ2_S + KV-mmap)
qwen4-serve --mode ultra-512k  # 512K context via host-mmap QSA KV (PR #34174)
qwen4-serve --status           # Live health, VRAM & cgroup memory probe
qwen4-stop                     # Stop server & restore `balanced` host power profile
```

* **Browser Chat UI:** `http://127.0.0.1:8000/` (works across all 7 modes)
* **OpenAI API:** `http://127.0.0.1:8000/v1` (Track C `Basalt`: top-level `{"reasoning_effort": "none"|"high"}`; Track B `llama.cpp`: paired `{"chat_template_kwargs": {"reasoning_effort": "off"|"high", "enable_thinking": false|true}}`)
* Live-probes free desktop VRAM (`~800 MiB` cushion), auto-falls back to `desktop-safe` when VRAM is tight, drains any sibling `qwen-serve` instance read-only, runs `POSIX_FADV_DONTNEED` on idle model files to prevent CachyOS `vm.swappiness=150` swap spikes, and runs eager 1-token CUDA warmup before printing `READY`.

---

## Serving Modes & Benchmarks

All Stage 04 medians are `>= 6` diverse prompts via [`scripts/bench.py`](scripts/bench.py) under serialized [`scripts/gpu_lock.sh`](scripts/gpu_lock.sh) + [`scripts/power_guard.sh`](scripts/power_guard.sh) (`+3000 MHz` GDDR7 OC @ `920.3 GB/s` D2D, `VRAM <= 14.0 GiB`, `Anon RSS <= 24.5 GiB`, `cgroup_swap = 0 MiB`). All 5 promoted champions passed **7/7 independent qualification gates** ([`scripts/quality_gate.py`](scripts/quality_gate.py), idle host, `0 MiB` swap).

| Mode (`qwen4-serve --mode`) | Track & Quant | Max Ctx | Decode OFF (Median) | Decode Think-ON | Prefill (`pp32k`) | Peak VRAM | Ceiling Reference | Qualification |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | :--- | :---: |
| *Baseline (`001`)* | *`llama.cpp` `Q2_K_XL` no-spec* | *64K* | *`173.1 tok/s`* | *`170.6 tok/s`* | *`4,120 tok/s`* | *`12.97 GiB`* | *`414–447 tok/s` OC non-spec* | — |
| **`fast`** *(default)* | **C2** Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 | **`64K`** | **`293.8 tok/s`** (`452` Py) | **`267.1 tok/s`** | **`8,701 tok/s`** | `13.29–13.62 GiB` | `779 tok/s` OC DFlash2 `a=4.2` | **7/7 PASS** (`6/6` Hanzi-clean) |
| **`long`** | **C2** Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 (`--kv-resident 20480`) | **`256K`** | **`293.6`** (`267.9` @ 105K) | `267.1 tok/s` | **`9,033 tok/s`** (105K) | `13.29–13.62 GiB` | `779 tok/s` OC DFlash2 `a=4.2` | **7/7 PASS** (`3/3` @ `246K` in `27.3s`) |
| **`turbo`** | **C1** Basalt `SC117` NVFP4 + MTP *(see caveat)* | `64K` | **`357.2 tok/s`** (`524` DFlash) | **`321.6 tok/s`** | **`13,252–13,824 tok/s`** | `13.28–13.57 GiB` | `10–19.8K` NVFP4 pp | **7/7 PASS*** (*`ja` Hanzi caveat) |
| **`llama-fast`** | **B** `llama.cpp` `Q2_K_XL` + MTP `k=2` + `1bProxy=128` + `-ub 512` | `64K` | **`279.9 tok/s`** (`+61%`) | **`244.8 tok/s`** | `5,827 tok/s` | `13.64–14.07 GiB` | `727 tok/s` OC MTP `a=2.8` | **7/7 PASS** (`2.6s` boot) |
| **`llama-dflash`** | **B** `llama.cpp` `Q2_K_XL` + `incoai` DFlash2 `n=5` + `1bProxy=128` | `64K/128K` | **`271.3 tok/s`** (`390` Py) | `224.9 tok/s` | `6,897 tok/s` | `13.38–13.87 GiB` | `825 tok/s` OC DFlash2 `a=4.2` | Stage 04 PASS (`3/3` @ `64K`/`128K`) |
| **`desktop-safe`** | **B** `llama.cpp` `IQ2_S` + MTP `k=2` + `1bProxy=128` + `KV-mmap` | `64K/256K` | **`262.8 tok/s`** | `229.4 tok/s` | `4,866 tok/s` | **`12.38–12.68 GiB`** | `770 tok/s` OC MTP `a=2.8` | **7/7 PASS** (heavy-desktop safe) |
| **`ultra-512k`** | **B** `llama.cpp` `Q2_K_XL` + `LLAMA_KV_MMAP_DIR` | **`512K`** | `125.4 tok/s` (@ 105K) | — | `3,023 tok/s` | `13.72 GiB` | `414 tok/s` non-spec | Stage 04 PASS (`3/3` @ `105K`) |

*\*Stage 04 `bench.py` medians (6 prompts) and Stage 05 `quality_gate.py` latencies come from distinct harnesses and are reported separately.*

---

## Hardware & `+3000 MHz` GDDR7 Overclock

| Metric | Measured (`scripts/gpu_microbench.py`, `+3000 MHz` GDDR7 OC) |
| :--- | :--- |
| **GPU & Memory Bandwidth** | RTX 5070 Ti (`sm_120`, 70 SMs, `16,303 MiB` GDDR7) — **`920.3 GB/s`** D2D median (`927.0 GB/s` peak, `754.7 GB/s` stock) |
| **Tensor Compute** | **`102.10 TFLOPS`** BF16 (`4096³`) · **`100.79 TFLOPS`** BF16 (`8192³`) · **`100.47 TFLOPS`** FP16 (`8192³`) |
| **Host Bus & Storage** | Ryzen 7 9850X3D + `30.89 GiB` DDR5 · PCIe Gen 5 × 16 **`52.84 / 58.10 GB/s`** H2D/D2H · Crucial T705 Btrfs NOCOW **`10.87 / 7.28 GB/s`** R/W |
| **Frozen Toolchain** | Rootless Podman Distrobox `localhost/qwen4-cuda130-ubuntu2404:pinned` (`nvcc 13.0.88`, `gcc 13.3.0`, `torch 2.14.1+cu130`) |

---

## What's Under the Hood

All 14 `llama.cpp` patches and the Basalt helper live under [`patches/`](patches/):

* **Track C2 — Custom `tanarchy` GSQ-RCO `IQ3_XXS` + `incoai` DFlash2 in [`Basalt v0.7.2-174`](https://github.com/jesdga95/basalt) (`07664a9a`):**
  * Packs `tanarchy/Qwen4-35B-A3B-Uncensored-GSQ-RCO-GGUF` (`IQ3_XXS`, with baked `LPFchan` v3.2 multilingual fix), `alesha-pro` `ngram-IQ4_NL` PLE (`--ple-io direct`, `0 MiB` swap), `incoai` long-context DFlash2, and [`patches/basalt/quantize_bf16_kv_proj.py`](patches/basalt/quantize_bf16_kv_proj.py) (`Q8_0` QSA `attn_{k,v}` projections) into a `28.16 GiB` Btrfs-NOCOW `.basalt` file.
  * Keeps **99.9–100.0%** of routed experts VRAM-resident (`13.29 GiB`), beating `llama.cpp` `IQ3_XXS` (which exceeds `14.0 GiB` at `14.13 GiB`) and delivering `267.9 tok/s` decode + `9,033 tok/s` prefill at `105K` and `3/3` needles at `246K` (`27.3s`, `0 MiB` swap).
* **Track C1 — `SC117` NVFP4 in `Basalt v0.7.2-174` (`--mode turbo`):**
  * Streams NVFP4 experts over PCIe Gen 5 (`52.8 GB/s`) with `--ple-io direct` and `int8` KV, hitting **`357.2 tok/s`** MTP / **`524.4 tok/s`** DFlash2 Python peak and **`13,824 tok/s`** `pp32k`.
* **Track B — Custom [`llama.cpp`](https://github.com/ggml-org/llama.cpp) (`patches/llama.cpp/0001`–`0014` atop `42db93ea2`):**
  * Upstream Qwen4 PRs `#34202` (shared draft/target buffers), `#33879` (per-draft DFlash feature tap selector), `#34207` (fused `hc_pre`), and `#34174` (`LLAMA_KV_MMAP_DIR` host-mmap QSA KV unlocking `512K` context).
  * Rebased Blackwell `sm_120a` kernels (`0` SASS register spills, `9,300+` `test-backend-ops` tests `0` failures): `mmq-few` INT8 Tensor-Core decoders for `Q2_K`/`IQ2_*`/`IQ3_XXS` + `L2::256B` prefetch, native in-place `Q4_0` KV Tensor-Core MMA (`DKQ=256`), and the **1-bit full-vocab INT8 Tensor-Core Draft Head Proxy** (`61.57 MiB`, `REG:40 STACK:0`) extended to `qwen4exp.cpp` `graph_mtp` + `dflash2.cpp`.
* **Frozen CUDA `13.0.2` Container:** Avoids the confirmed `nvcc 13.2.78` `sm_120a` IQ miscompilation and isolates the entire build from rolling host updates.

---

## Known Limitations & System Invariants

* **Track C1 (`--mode turbo`, `SC117` NVFP4) Japanese Hanzi caveat:** Lacks `LPFchan` v3.2; earlier Stage 05 testing observed a reproducible Simplified-Chinese slip (`「衝突」发生时`) in Japanese output even with `--script-filter auto`. Prefer `--mode fast` or `--mode long` (`tanarchy` with baked `LPFchan` v3.2) for multilingual workloads.
* **Concurrent multi-GB downloads vs `vm.swappiness=150`:** Large background downloads can push desktop pages into `zram0`; `qwen4-serve` runs `POSIX_FADV_DONTNEED` on tier switches and [`scripts/mem_probe.sh`](scripts/mem_probe.sh) guards container `memory.swap.current <= 64 MiB`.
* **Thinking API dialect:** `llama-server` injects `enable_thinking=true` by default into `Qwen4-35B-A3B.jinja`; send paired `{"chat_template_kwargs": {"reasoning_effort": "off"|"high", "enable_thinking": false|true}}` for Track B and top-level `{"reasoning_effort": "none"|"high"}` for Track C (`Basalt`).
* **Sibling isolation:** `/home/para/llm-engine` (`Qwen3.8-27B`) and `~/.local/bin/qwen-{serve,stop}` remain completely untouched.

---

## Documentation & Workspace Map (ICM)

This repo uses the **ICM (Interpretable Context Methodology)** Pipeline + System Map layout for fast human & agent navigation:

* **Start / Router:** [`AGENTS.md`](AGENTS.md) · [`CONTEXT.md`](CONTEXT.md) · [`map/AGENTS.md`](map/AGENTS.md)
* **Hardware, Constraints & Dead Ends:** [`_shared/hardware-ceilings.md`](_shared/hardware-ceilings.md) · [`_shared/constraints.md`](_shared/constraints.md) · [`_shared/rejected-levers.md`](_shared/rejected-levers.md)
* **Full Audits, Patch Manifest, Benchmarks & Gates:** [`env-report.md`](stages/01_environment/output/env-report.md) · [`model-selection.md`](stages/02_model-selection/output/model-selection.md) · [`patch-manifest.md`](stages/03_engines-and-patches/output/patch-manifest.md) · [`PLAN.md`](stages/04_benchmark/output/PLAN.md) · [`quality-report.md`](stages/05_quality-gate/output/quality-report.md) · [`release-record.md`](stages/06_serve-and-publish/output/release-record.md) · [`best-config.json`](best-config.json) · [`ledger.jsonl`](stages/04_benchmark/output/ledger.jsonl)

---

## Contributors & Credits

* **[`para-a`](https://github.com/para-a)** — Hardware provisioning, OC tuning, direction & project ownership
* **Antigravity (Google DeepMind)** — AI Systems Engineering co-author (Blackwell `sm_120` kernels, patches, custom Basalt packing, benchmarks & docs) — all done with **Gemini 4 Neon xhigh**
* **Built on / Inspired by:** [`ggml-org/llama.cpp`](https://github.com/ggml-org/llama.cpp) · [`jesdga95/basalt`](https://github.com/jesdga95/basalt) · [`sybil-solutions/inference-optimisation-skill`](https://github.com/sybil-solutions/inference-optimisation-skill) · [`tanarchy/Qwen4-35B-A3B-Uncensored-GSQ-RCO-GGUF`](https://huggingface.co/tanarchy/Qwen4-35B-A3B-Uncensored-GSQ-RCO-GGUF) · [`alesha-pro`](https://huggingface.co/alesha-pro) · [`incoai/Qwen4-35B-A3B-DFlash2`](https://huggingface.co/incoai/Qwen4-35B-A3B-DFlash2) · [`foobarbif`](https://huggingface.co/foobarbif) · [`SC117`](https://huggingface.co/SC117) · [`LPFchan`](https://huggingface.co/LPFchan)
