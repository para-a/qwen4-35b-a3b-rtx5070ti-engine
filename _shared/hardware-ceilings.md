# Hardware Ceilings - RTX 5070 Ti roof-lines and Qwen4-35B-A3B byte-verified budgets

Single home for hardware ceilings and theoretical performance bounds in `/home/para/qwen4-engine` (no duplicate `THEORY.md`). Re-verify with `scripts/gpu_microbench.py` and recompute custom scenarios with `_tools/ceiling.py`.

## 1. Measured Host & GPU Microbenchmarks (RTX 5070 Ti `sm_120`, 70 SMs)

| Metric | Measured (Median) | Measured (Peak) | Notes |
| :--- | ---: | ---: | :--- |
| **GPU** | RTX 5070 Ti (`sm_120`, 70 SMs) | — | `16,303 MiB` GDDR7; desktop-free `12.81–14.21 GiB`; model cap `<= 14.0 GiB` |
| **GDDR7 Copy Bandwidth (stock)** | **754.7 GB/s** | 765.1 GB/s | 512 MiB D2D copy @ `14,001 MHz` |
| **GDDR7 Copy Bandwidth (`+3000 MHz` OC)** | **915.2 GB/s** | **927.3 GB/s** | `+21.3%` (`16,801 MHz` CUDA P1, `0` bit errors) |
| **BF16 GEMV Read Bandwidth (`+3000 MHz` OC)** | **989.9 GB/s** | **997.3 GB/s** | 92.7% of `1,075.3 GB/s` P1 spec |
| **BF16 GEMM (`4096³` / `8192³`)** | **97.39 / 96.47 TFLOPS** | 97.77 / 97.15 TFLOPS | `< 1%` thermal drop under sustained load |
| **Quantized Prefill (`test-backend-ops`, `n=512`)** | **117–128 TFLOPS** (`INT8` `q4_K`/`iq4_xs`) | **237.37 TFLOPS** (`NVFP4` W4A4) | `NVFP4` doubles compute-bound prefill; decode remains bandwidth-bound |
| **PCIe Gen 5 × 16 Pinned H2D / D2H** | **52.06 / 58.10 GB/s** | — | Supports cold expert streaming (`Basalt` NVFP4) & fast host KV offload |
| **Crucial T705 Btrfs NOCOW Read / Write** | **7.31 / 4.36 GB/s** | — | `models/` with `chattr +C`; fast `O_DIRECT`/`mmap` PLE lookups |
| **CPU, DDR5 & Swap** | Ryzen 7 9850X3D · `30.89 GiB` DDR5 | — | Cap `<= 24.5 GiB` anon RSS; `vm.swappiness=150` + `zram0` → `SwapUsed <= 64 MiB` |

## 2. Qwen4-35B-A3B Verified Memory Constants (911-Tensor ISTA-DASLab RCO Layout)

Verified from `Qwen/Qwen4-35B-A3B/config.json`, `llama.cpp` (`qwen4exp.cpp`, `llama-memory-hybrid-idx.cpp`), and ISTA-DASLab `.rco-allocation.txt`:

- **Layers (40, 3:1 hybrid):** `30 × Gated DeltaNet` (`16` K / `32` V heads, `d=128`; **FP32** state = `60.0 MiB` + `2.81 MiB` conv + `0.28 MiB` PLE conv = **`63.1 MiB`**) + `10 × QSA` (`16` Q / `2` KV heads, `d=256`; block indexer `4` Q / `1` K head, `d=128`, `compress_ratio=4`, top-`2,048` budget).
- **Hyper-Connections (`hc_count=4, hc_lowrank=256`):** `Q8_0` in ISTA RCO → **`370.34 MB/tok`** (part of `1,443–1,497 MB` dense trunk; **dense + LM head = 84–85% of `c=1` decode bytes**).
- **LM Head (`output.weight`, `248,320 × 2048`, untied):** `349.63 MB` (`Q5_K` in `IQ2_S`) / `417.18 MB` (`Q6_K` in `Q2_K_XL` & `IQ3_XXS`) = **`87.9–89.7%`** of an MTP step (`47.96 MB` `blk.40` active + head). The 1-bit Head Proxy (`0007`, `D=2048` = 4 exact 512-wide tiles) shrinks to **`61.57 MiB` (`64.6 MB`)**, cutting MTP draft bytes **`3.56×–4.17×`**.
- **KV + Block-Indexer Footprint (`10` QSA trunk layers; `+10%` ONLY for `--spec-type draft-mtp`; `0%` extra for DFlash2, whose sliding-window `2048` KV is constant `~10–20 MiB`):**
  - `F16`: `20,480` (KV) + `5,120` (idx) = **`25,600 B/tok`** (`3.13 GiB @ 128K`, `6.25 GiB @ 256K`)
  - `Q8_0`: `10,880` (KV) + `2,720` (idx) = **`13,600 B/tok`** (`1.66 GiB @ 128K`, `3.32 GiB @ 256K`)
  - `Q4_0`: `5,760` (KV) + `1,440` (idx) = **`7,200 B/tok`** (**`0.44 GiB @ 64K`**, **`0.88 GiB @ 128K`**, **`1.76 GiB @ 256K`**, **`3.52 GiB @ 512K`**)
- **PLE N-gram Table (`blk.2`, `160M × 128`, 16 random row lookups/tok, `0` VRAM):** `IQ4_NL` = **`10.73 GiB`** (`+0.004 KLD` vs `Q8_0`), `Q8_0` = `20.27 GiB`, `BF16` = `38.15 GiB` (disqualified on 32 GB RAM).

## 3. Byte-Verified VRAM Fit & `c=1` Decode Ceilings

Bandwidth bases: **`754.7 GB/s`** stock D2D / **`915.2 GB/s`** `+3000 MHz` OC D2D / **`989.9 GB/s`** OC BF16 GEMV.

| GSQ-RCO Tier | GPU Weights: Backbone / `+DFlash2 Q4_K_M`* / `+MTP blk.40` (GiB) | Free Under `14.0 GiB` (No-Spec / DFlash2 / MTP) | Exact `c=1` Active Bytes (Dense+Head / Exps) | Non-Spec Ceiling (Stock / OC D2D–GEMV) | MTP `k=3` Round (`no-proxy` → `1bProxy`) & `a=2.8` Ceiling (Stock / OC) | DFlash2 `n=8` Round (`Q4_K_M`+`1bProxy`, 57.4/256 exps) & `a=4.2` Ceiling (Stock / OC) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| **`IQ2_S`** (2.75 bpw) | `11.056` / `11.280` / `11.510` | `2.94` / `2.72` / `2.49 GiB` | **`2.108 GB`** (`1.793` / `0.315`) | **`358`** / **`434–470 tok/s`** | `4.19 → 3.33 GB` (`-20.5%`) → **`635`** / **`770 tok/s`** | `4.358 GB` (`4.643` no-proxy) → **`727`** / **`882 tok/s`** |
| **`Q2_K_XL`** (3.00 bpw) | `12.059` / `12.283` / `12.512` | `1.94` / `1.72` / `1.49 GiB` | **`2.213 GB`** (`1.867` / `0.346`) | **`341`** / **`414–447 tok/s`** | `4.58 → 3.52 GB` (`-23.1%`) → **`600`** / **`727 tok/s`** | `4.657 GB` (`5.010` no-proxy) → **`681`** / **`825 tok/s`** |
| **`IQ3_XXS`** (3.25 bpw) | `13.060` / **`13.284`** / `13.513` | `0.94` / **`0.72`** / `0.49 GiB` | **`2.292 GB`** (`1.914` / `0.378`) | **`329`** / **`399–432 tok/s`** | `4.75 → 3.69 GB` (`-22.3%`) → **`572`** / **`694 tok/s`** | `4.935 GB` (`5.288` no-proxy) → **`642`** / **`779 tok/s`** |

*\*Upstream `llama.cpp` sets `mparams.load_mtp = false` whenever `--spec-type draft-dflash2` is active, skipping `blk.40` (`0.453 GiB`), so `IQ3_XXS + DFlash2` (`13.284 GiB`) uses `235 MiB` less VRAM than `IQ3_XXS + MTP` (`13.513 GiB`).*

## 4. Context Drag, Speculation Crossover & Prefill Ceilings

- **Working-context QSA bandwidth drag:** Per decode step, QSA reads `11.8 MB` (`2,048` selected `Q4_0` KV rows) + pooled indexer scan (`10L × 128d × n_ctx/4`): **`+23.6 MB` @ 128K**, **`+47.2 MB` @ 256K**, **`+188.7 MB` @ 1M** (`Q4_0`) vs `+83.9 / +167.8 / +671.1 MB` (`F16`, `3.6×` heavier). At `256K` (`Q4_0`), total drag is `~59 MB/tok` (`-2.6%` on `c=1`).
- **MoE speculation crossover:** DFlash2 `n=8` verify touches `57.4 / 256` unique experts (`1.92×–2.02×` `c=1` bytes), dominating code/JSON/math (`a >= 4.0`), whereas on open prose (`a ~ 1.6–2.3`) MTP `k=2..3` + 1-bit Head Proxy can tie or beat it.
- **Prefill ceiling (~6 GFLOPs/tok):** Practical 50% MFU = **`8,000–9,750 tok/s`** (`llama.cpp` BF16/INT8) and **`10,000–19,800 tok/s`** (`Basalt` NVFP4; empirically `9,603 tok/s` pp16k / `10,147` peak on RTX 5070 Ti).
- **Track C (`Basalt v0.7.2`) reference ceilings:**
  - **C1 (`SC117` NVFP4 `.basalt`, `32.02 GiB`):** Streams ~25% cold experts over PCIe5 (`52.1 GB/s`), measured `9,603 tok/s` pp16k and `200.7–337.8 tok/s` MTP (`220–332.5` DFlash2).
  - **C2 (`raghualgt` GSQ-RCO `IQ3_XXS` `.basalt`, `27.93 GiB`):** All `10,240` experts (`11.3 GiB`) 100% VRAM-resident; measured `181.5 tok/s` mean / `224.2 tok/s` reasoning @ `256K–400K` with `--kv int8 --kv-resident 20480 --ple-io direct`.
