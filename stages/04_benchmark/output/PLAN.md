# Stage 04 Benchmark Plan & Experiment Ledger (`llama.cpp` Track B + `Basalt` Track C)

Single home for all Stage 04 A/B hill-climb runs, verdicts, and reasoning (raw JSON rows in [ledger.jsonl](file:///home/para/qwen4-engine/stages/04_benchmark/output/ledger.jsonl); theoretical ceilings in [hardware-ceilings.md](file:///home/para/qwen4-engine/_shared/hardware-ceilings.md)).

## Environment & Measurement Conditions
- **Host / GPU:** Ryzen 7 9850X3D (`30.89 GiB` DDR5), RTX 5070 Ti (`sm_120`, 70 SMs, `16,303 MiB` GDDR7).
- **Active GPU Clock State:** `+3000 MHz` GDDR7 OC active (`16,801 MHz` CUDA P1 = `915.2 GB/s` D2D / `989.9 GB/s` BF16 GEMV ceiling; SM steady `2,992 MHz`, `42–55 °C`, `230–250 W` / `300 W`).
- **Caps enforced per run (`scripts/mem_probe.sh`):** `gpu_apps_mib <= 14,336 MiB` (`14.0 GiB`), `gpu_total_mib <= 16,050 MiB`, `anon_rss_mib <= 25,088 MiB` (`24.5 GiB`), `cgroup_swap_mib <= 64 MiB`, `host_swap_delta_mib <= 64 MiB`, AC power, `powerprofilesctl = performance` during run (restored to `balanced` via `EXIT` trap; `scripts/stop_server.sh` after every run; `scripts/gpu_lock.sh` acquired/released per individual run).
- **Engine pin (Track B):** `engines/llama.cpp` branch `custom-rtx5070ti-qwen4` @ `4b57c87f3` (built inside `qwen4-engine` Distrobox with CUDA `13.0.2` / `nvcc 13.0.88`, `sm_120a`).
- **Thinking OFF protocol:** `scripts/bench.py --reps 6` (`PROMPTS[0..5]`, `max_tokens=512`, `temperature=0.6`, `chat_template_kwargs: {"reasoning_effort": "off", "enable_thinking": false}`), cold prefill `~4096` (`2,810 tok`) and `~32768` (`21,544 tok`).
- **Thinking ON protocol:** Measured separately across the same 6 prompts (`max_tokens=2048`, `temperature=1.0`, `top_p=0.95`, `top_k=20`, `chat_template_kwargs: {"reasoning_effort": "high", "enable_thinking": true}`).

---

## Track B (`tanarchy Q2_K_XL` + `ngram-IQ4_NL`) — Summary vs Theoretical Ceilings

Ceilings (`915.2 GB/s` OC D2D): Non-spec `414 tok/s`; MTP `k=3` (`1bProxy`) `a=2.8` → `727 tok/s`; DFlash2 `n=8` (`Q4_K_M`+`1bProxy`) `a=4.2` → `825 tok/s`; Prefill 50% MFU → `8,000–9,750 tok/s`.

| Mode (all `flags: []`, `<= 14.0 GiB` VRAM, `cgroup_swap <= 6 MiB`) | Thinking OFF `c1` Median (Range) | Thinking ON `c1` Median (Range) | `pp32k` (tok/s) | Long-Ctx Retrieval & Decode | VRAM (GiB) |
|:---|---:|---:|---:|:---|---:|
| **Baseline** (`001`, 64K, `q4_0` KV, `ub=256`, no-spec) | `173.1 tok/s` (`172.6–173.7`) | `170.6 tok/s` (`170.5–171.1`) | `4,120` | — | `12.97` |
| **Prefill `-ub 1024 / 2048`** (`023` / `024`, 64K, no-spec) | `173.1 / 173.3 tok/s` | — | **`6,897` / `7,218`** (`+67% / +75%`) | — | `13.29 / 13.71` |
| **MTP Champion (`009`)**: `k=2`, `LLAMA_DRAFT_HEAD_PROXY=128`, `-ctkd/v q4_0`, 64K | **`272.1–279.9 tok/s`** (`222.4–333.0`, `+61%`) | **`244.8 tok/s`** (`232.2–277.5`, `+44%`) | `3,914` (`ub=256`; `+ub=512` → `~5,800` in Wave 4) | — | `13.64` |
| **DFlash2 Champion (`018`)**: **Inco AI `Q4_K_M`**, `n_max=5`, `proxy=128`, `--spec-draft-n-ubatch 32`, 64K | **`271.3 tok/s`** (`192.9–390.0`, `+57%`; code `390.0`) | `197.1 tok/s` (`016` `n=7`; `n=5` in Wave 4) | `4,030` (`ub=256`; `+ub=1024` → `~6,900` in Wave 4) | — | **`13.38`** (`-266 MiB` vs MTP!) |
| **128K In-VRAM (`025`)**: Inco AI DFlash2 `Q4_K_M` `n=7`, `proxy=128`, `n-ubatch 32`, 128K | `328.5 tok/s` (2-prompt) | — | `3,999` | **`3/3` exact @ `63,115` tok (`203.3 tok/s`, `+6.5%` vs RadixArk `190.9`)** | `13.87` |
| **512K KV-Mmap (`028`)**: `PR #34174` `LLAMA_KV_MMAP_DIR`, 512K | `151.6 tok/s` (2-prompt) | — | `3,666` | **`3/3` exact @ `105,107` tok (`125.4 tok/s`, `3,023 tok/s` prefill)** | `13.72` |

---

## Wave 1: Baseline, KV Dtype, Prefix Caching, MTP `k=1..5` & 1-bit Head Proxy (Thinking OFF)

| Run # | Config | Lever Changed | `c1` Median (tok/s) | `c1` Range | `pp4k` | `pp32k` | TTFT (ms) | VRAM (GiB) | Flags | Verdict & Reason |
|---:|:---|:---|---:|:---|---:|---:|---:|---:|:---|:---|
| 1 | `001-llama-q2kxl-baseline-64k-q4kv` | Control A (`64K`, `q4_0` KV, `ub=256`, `cache-ram=0`) | `170.34` | `169.1–173.1` | `4,101` | `4,081` | `32.6` | `12.97` | `[]` | **BASELINE** (cold boost ramp) |
| 2 | `002-llama-q2kxl-kv-q8-64k` | `-ctk q8_0 -ctv q8_0` | `173.09` | `172.8–173.9` | `4,336` | `4,251` | `32.5` | `13.47` | `[]` | **REJECT (64K spec default)** — decode flat; `+4.1%` pp32k, but `+508 MiB` VRAM blocks MTP/DFlash2 under `14.0 GiB`. |
| 3 | `003-llama-q2kxl-cacheram-4096` | `--cache-ram 4096` | `173.41` | `172.9–174.1` | `4,207` | `4,083` | `34.9` | `12.97` | `[]` | **KEEP** — `0 MiB` VRAM; warm-prefix probe hit **`5,312/5,328 cached_tokens`**, prompt eval `1,762.9 → 33.7 ms` (**`52.3×`**). |
| 4 | `001-llama-q2kxl-baseline-64k-q4kv` | Control B | `172.95` | `172.7–173.3` | `4,193` | `4,083` | `32.3` | `12.97` | `[]` | Warm control (`41.8%` OC D2D ceiling). |
| 5 | `004-llama-q2kxl-mtp-k3-noproxy` | `+ draft-mtp k=3 -ctkd/v q4_0` (no proxy) | `233.99` | `178.8–311.3` | `4,012` | `3,885` | `35.3` | `13.58` | `[]` | **KEEP (MTP base)** — `+35.3%` over warm control (`-ctkd/v q4_0` saves `124 MiB` VRAM). |
| 6 | `005-llama-q2kxl-mtp-k3-proxy128` | `+ LLAMA_DRAFT_HEAD_PROXY=128` | `254.45` | `205.4–344.3` | `4,101` | `3,913` | `35.1` | `13.64` | `[]` | **KEEP** — beats both `004` controls (`233.99/232.34`) by **`+9.1%`**, `+62 MiB` VRAM. |
| 7 | `006-llama-q2kxl-mtp-k3-proxy64` | `LLAMA_DRAFT_HEAD_PROXY=64` | `268.08` | `211.2–360.5` | `4,044` | `3,902` | `35.4` | `13.64` | `[]` | Strong at `k=3`; superseded by `k=2`. |
| 8 | `007-llama-q2kxl-mtp-k3-proxy256` | `LLAMA_DRAFT_HEAD_PROXY=256` | `277.86` | `211.1–345.3` | `3,979` | `3,845` | `35.6` | `13.64` | `[]` | Strong at `k=3`; tested vs `128` at `k=2` in Wave 2. |
| 9 | `008-llama-q2kxl-mtp-k1-proxy128` | `--spec-draft-n-max 1` | `248.91` | `228.9–273.3` | `4,048` | `3,854` | `35.4` | `13.64` | `[]` | **REJECT vs `k=2`** — caps code upside (`273.3`). |
| 10 | `009-llama-q2kxl-mtp-k2-proxy128` | `--spec-draft-n-max 2` | **`279.86`** | `227.5–330.1` | `4,043` | `3,899` | `35.6` | `13.64` | `[]` | **KEEP (MTP CHAMPION)** — **`+61.4%`** over baseline, highest prose floor (`227.5`). |
| 11 | `010-llama-q2kxl-mtp-k4-proxy128` | `--spec-draft-n-max 4` | `259.19` | `182.0–355.5` | `4,104` | `3,914` | `35.3` | `13.64` | `[]` | **REJECT** — prose drops to `182.0` on heavier verify batch. |
| 12 | `011-llama-q2kxl-mtp-k5-proxy128` | `--spec-draft-n-max 5` | `239.70` | `166.3–365.2` | `4,093` | `3,913` | `35.7` | `13.65` | `[]` | **REJECT** — prose drops to `166.3` (below non-spec!). |
| 13 | `004-llama-q2kxl-mtp-k3-noproxy` | Control B (`MTP k=3 no-proxy`) | `232.34` | `185.1–303.8` | `4,074` | `3,890` | `35.2` | `13.58` | `[]` | Confirms `±0.35%` repeatability. |
| 14 | `001-llama-q2kxl-baseline-64k-q4kv` | Control C (`baseline`) | `173.76` | `173.4–174.3` | `4,244` | `4,084` | `32.3` | `12.97` | `[]` | Confirms zero thermal/clock drift. |

---

## Waves 2 & 3: MTP Proxy Sandwich, DFlash2 (`RadixArk` vs `Inco AI`, `Q4_K_M` vs `Q8_0`, `n=3/5/7`), Prefill `-ub`, Long Context (`128K` & `512K`), & Thinking ON

*Note on voided `MEM_CAP` rows in `ledger.jsonl` (rows 18–19, 22–25, 27–34, 48–50): every single trip was transient `host_swap_delta_mib > 64` caused by concurrent Stage 02 `28 GiB` downloads under CachyOS `vm.swappiness=150` while container `cgroup_swap_mib` remained `6/64 MiB` and VRAM remained `<= 13.87 GiB`. All levers below have clean `flags: []` runs.*

| Run # | Config | Lever Changed | `c1` Median (tok/s) | `c1` Range | `pp4k` | `pp32k` | VRAM (GiB) | Flags | Verdict & Reason |
|---:|:---|:---|---:|:---|---:|---:|---:|:---|:---|
| 15 | `009-llama-q2kxl-mtp-k2-proxy128` | Control A (`MTP k=2, proxy=128`) | `272.13` | `222.4–333.0` | `4,094` | `3,914` | `13.64` | `[]` | Control A |
| 16 | `012-llama-q2kxl-mtp-k2-proxy256` | `LLAMA_DRAFT_HEAD_PROXY=256` at `k=2` | `272.04` | `234.9–335.5` | `3,904` | `3,892` | `13.64` | `[]` | **REJECT (`proxy=256` vs `128`)** — decode tied (`272.0` vs `272.1/268.3`), slower `pp4k` & higher TTFT (`38.9` vs `35.5 ms`). |
| 17 | `009-llama-q2kxl-mtp-k2-proxy128` | Control B (`MTP k=2, proxy=128`) | `268.34` | `227.2–329.0` | `4,103` | `3,907` | `13.64` | `[]` | Confirms `MTP k=2 + proxy=128` champion. |
| 26 | `013-llama-q2kxl-df2-radix-q4km-n7-noproxy` | RadixArk DFlash2 `Q4_K_M`, `n=7`, **`--spec-draft-n-ubatch 32`**, no proxy | `236.54` | `157.2–374.8` | `3,960` | `3,958` | **`13.32`** | `[]` | **KEEP (`--spec-draft-n-ubatch 32`)** — slashes DFlash2 VRAM **`-762 MiB`** (`14.13 → 13.32 GiB`!). |
| 20 | `015-llama-q2kxl-df2-radix-q8-n7-proxy128` | RadixArk DFlash2 `Q8_0` (`411 MiB`) + `proxy=128` | `229.58` | `148.4–368.8` | `3,998` | `3,976` | `13.56` | `[]` | **REJECT (`Q8_0` drafter)** — `+246 MiB` VRAM, slower than `Q4_K_M` (`229.6` vs `238.3–247.4`). |
| 35 | `014-llama-q2kxl-df2-radix-q4km-n7-proxy128` | RadixArk `Q4_K_M`, `n=7`, `proxy=128` | `229.94` | `156.2–414.1` | `4,080` | `4,033` | `13.38` | `[]` | Peaked `414.1` on Python code, but prose floor `156.2` drags median below Inco AI. |
| 21/39 | `016-llama-q2kxl-df2-incoai-q4km-n7-proxy128` | **Inco AI `Q4_K_M`**, `n=7`, `proxy=128` (2 clean runs) | `238.26 / 247.39` | `161.2–394.6` | `3,948 / 4,084` | `3,946 / 3,988` | `13.38` | `[]` | **KEEP (Inco AI > RadixArk)** — beats RadixArk on median (`238–247` vs `230`) & long ctx (`+6.5%`). |
| 36 | `018-llama-q2kxl-df2-incoai-q4km-n5-proxy128` | **Inco AI `Q4_K_M`, `n_max=5`, `proxy=128`** | **`271.25`** | **`192.9–390.0`** | `4,081` | `4,030` | **`13.38`** | `[]` | **KEEP (DFLASH2 CHAMPION)** — **`+28.4 tok/s`** over `n=7` (`238–247`), raises prose floor `161 → 193`, keeps `390.0` code peak, ties MTP `k=2` median with **`-266 MiB` VRAM**! |
| 37 | `019-llama-q2kxl-df2-incoai-q4km-n3-proxy128` | Inco AI `Q4_K_M`, `n_max=3`, `proxy=128` | `267.83` | `212.9–344.0` | `4,023` | `3,969` | `13.38` | `[]` | Runner-up (`+20` prose floor vs `n=5`, `-46` code peak). |
| 38 | `020-llama-q2kxl-df2-incoai-q4km-n7-proxy256` | Inco AI `Q4_K_M`, `n=7`, `proxy=256` | `218.56` | `161.1–374.1` | `3,973` | `3,982` | `13.38` | `[]` | **REJECT (`proxy=256` on DFlash2)** — `-24 tok/s` vs `proxy=128` (`238–247`). |
| 40 | `001-llama-q2kxl-baseline-64k-q4kv` | Control A (`-ub 256`) | `173.06` | `172.6–173.5` | `4,287` | `4,120` | `12.97` | `[]` | Control A |
| 41 | `021-llama-q2kxl-ub128-64k` | `-ub 128` | `173.11` | `172.8–173.6` | `3,335` | `3,191` | `12.94` | `[]` | **REJECT (`-ub 128`)** — `-22.5%` prefill for only `-30 MiB` VRAM. |
| 42 | `022-llama-q2kxl-ub512-64k` | **`-ub 512`** | `173.07` | `172.7–173.6` | **`5,588`** | **`5,827`** | `13.08` | `[]` | **KEEP (MTP tier)** — **`+41.4%` pp32k** for only `+110 MiB` VRAM (fits MTP `k=2` @ `~13.75 GiB`). |
| 43 | `023-llama-q2kxl-ub1024-64k` | **`-ub 1024`** | `173.11` | `172.5–173.8` | **`6,629`** | **`6,897`** | `13.29` | `[]` | **KEEP (DFlash2 tier)** — **`+67.4%` pp32k** for `+328 MiB` VRAM (fits DFlash2 `n=5` @ `~13.70 GiB`!). |
| 44 | `024-llama-q2kxl-ub2048-64k` | **`-ub 2048`** | `173.25` | `172.7–173.6` | **`6,797`** | **`7,218`** | `13.71` | `[]` | **KEEP (non-spec / `IQ2_S`)** — **`+75.2%` pp32k** (`74–90%` of practical ceiling!), `+758 MiB` VRAM. |
| 45 | `001-llama-q2kxl-baseline-64k-q4kv` | Control B (`-ub 256`) | `173.16` | `172.7–173.7` | `4,285` | `4,120` | `12.97` | `[]` | `±0.03%` control precision across `-ub` sweep! |
| 46 | `025-llama-q2kxl-df2-incoai-128k` | **128K in-VRAM** + Inco AI DFlash2 `n=7`, `--long 96000` | `328.48` (2p) | `297.7–359.3` | — | `3,999` | `13.87` | `[]` | **KEEP (128K leader)** — **`3/3` needles @ `63,115` tok, `203.3 tok/s` decode (`+6.5%` vs RadixArk)**, `0` KV mmap needed! |
| 47 | `026-llama-q2kxl-df2-radix-128k` | 128K in-VRAM + RadixArk DFlash2 `n=7`, `--long 96000` | `301.08` (2p) | `259.5–342.7` | — | `4,028` | `13.87` | `[]` | `3/3` needles @ `63,115` tok, `190.9 tok/s` decode — loses to Inco AI (`025`). |
| 51 | `028-llama-q2kxl-kvmmap-512k` | **512K** + `PR #34174` `LLAMA_KV_MMAP_DIR`, `--long 160000` | `151.64` (2p) | `151.2–152.1` | — | `3,666` | `13.72` | `[]` | **KEEP (512K verified!)** — **`3/3` needles @ `105,107` tok (`3,023 tok/s` pp, `125.4 tok/s` dec)**, `13.72 GiB` VRAM, `cgroup_swap=6/64 MiB`. |
| 52 | `001-q2kxl-baseline-thinkon` | **Thinking ON** (`max_tokens=2048, temp=1.0, top_p=0.95, top_k=20`) | `170.60` | `170.5–171.1` | — | — | `12.96` | `[]` | Thinking ON baseline (`rchars: 2,264–8,014`). |
| 53 | `009-q2kxl-mtp-k2-p128-thinkon` | **Thinking ON** + `MTP k=2, proxy=128` | **`244.83`** | **`232.2–277.5`** | — | — | `13.64` | `[]` | **THINKING-ON CHAMPION** — **`+43.5%`** over Thinking ON baseline (`rchars: 1,484–7,857`). |
| 54 | `016-q2kxl-df2-incoai-n7-p128-thinkon` | **Thinking ON** + `Inco AI DFlash2 n=7, proxy=128` | `197.12` | `174.7–242.1` | — | — | `13.38` | `[]` | `+15.5%` over baseline; `n=7` over-drafts on CoT reasoning (`n=5` to be tested in Wave 4). |

---

## Wave 4: M2 Cross-Tier Sweep (`tanarchy IQ2_S` + Combined `Q2_K_XL` & `IQ3_XXS`) & Track B Status

*All 7 `IQ2_S` runs (`030`–`034`, `031`/`032` Think-ON) completed cleanly with `flags: []`, `cgroup_swap = 0/64 MiB`, `host_swap_used = 0 MiB`, `host_swap_delta = 0/64 MiB`. Back-to-back multi-GGUF loading (`IQ2_S` → `Q2_K_XL` → `IQ3_XXS`) accumulated `26.6–28.6 GiB` of clean GGUF page cache under CachyOS `vm.swappiness=150`, causing transient `host_swap_delta` (`200–391 MiB`) while `cgroup_swap` stayed `0/64 MiB` — Stage 06 `qwen4-serve` should apply `POSIX_FADV_DONTNEED` to idle GGUFs on tier switch (matching `scripts/launch_basalt.sh`).*

| Run # | Config | Tier & Lever | `c1` Median (tok/s) | `c1` Range | `pp4k` | `pp32k` | VRAM (GiB) | Flags | Verdict & Reason |
|---:|:---|:---|---:|:---|---:|---:|---:|:---|:---|
| 72 | `030-llama-iq2s-baseline-64k-kvmmap` | `IQ2_S` Control A (`64K`, `ub=256`, `KV-mmap`, `cache-ram 4096`) | `163.62` | `163.1–164.3` | `3,737` | `3,671` | **`11.65`** | `[]` | Fits even under `4.0 GiB` active desktop (`0` swap). |
| 73 | `031-llama-iq2s-df2-incoai-n5-p128-64k-kvmmap` | **`IQ2_S` + Inco AI DFlash2 `n=5`, `proxy=128`, `-ub 512`, `KV-mmap`** | **`254.12`** | `176.4–360.6` | `4,754` | **`4,903`** | **`12.17`** | `[]` | **KEEP (Heavy-Desktop Code/Long-Ctx Tier)** — `360.6` Python / `352.8` Bash, `12.17 GiB` VRAM, `0` swap. |
| 74 | `032-llama-iq2s-mtp-k2-p128-64k-kvmmap` | **`IQ2_S` + MTP `k=2`, `proxy=128`, `-ub 512`, `KV-mmap`** | **`262.75`** | `208.6–312.7` | **`4,833`** | `4,866` | **`12.38`** | `[]` | **KEEP (Heavy-Desktop General Tier)** — **`+64%`** over `IQ2_S` controls (`163.6 / 155.8`), `0` swap. |
| 75 | `030-llama-iq2s-baseline-64k-kvmmap` | `IQ2_S` Control B | `155.84` | `155.1–156.3` | `3,864` | `3,649` | `11.65` | `[]` | Clean sandwich (`0` swap). |
| 76 | `034-llama-iq2s-df2-incoai-n5-p128-256k-kvmmap` | **`IQ2_S` 256K** + Inco AI DFlash2 `n=5`, `ub=512`, `KV-mmap`, `--long 160000` | **`331.92`** (2p) | `266.9–396.9` | — | `4,957` | **`12.68`** | `[]` | **KEEP (Heavy-Desktop 256K)** — **`3/3` needles @ `105,107` tok (`24.9s`, `4,221` pp, `128.6` dec)**, `0` swap. |
| 77 | `031-iq2s-df2-n5-thinkon` | `IQ2_S` **Thinking ON** + Inco AI DFlash2 `n=5` | `223.47` | `193.7–298.5` | — | — | `12.13` | `[]` | Clean Thinking ON (`0` swap). |
| 78 | `032-iq2s-mtp-k2-thinkon` | `IQ2_S` **Thinking ON** + MTP `k=2` | **`229.40`** | `210.2–260.2` | — | — | `12.35` | `[]` | Heavy-desktop Thinking-ON leader (`0` swap). |
| 82 | `036-q2kxl-champ-df2-n5-thinkon` | `Q2_K_XL` **Thinking ON** + Inco AI DFlash2 `n=5`, `ub=1024` | `224.87` | `192.8–282.1` | — | — | `13.62` | `MEM_CAP`* | Confirms `n=5` beats `n=7` (`197.1`) by **`+27.8 tok/s`** on Thinking ON and fits `13.62 GiB` (`cgroup_swap=0`, only multi-GGUF `host_swap_delta`). |
| 85 | `038-iq3xxs-df2-n5-thinkon` | `IQ3_XXS` **Thinking ON** + Inco AI DFlash2 `n=5`, `ub=512`, `KV-mmap` | `216.69` | `185.1–283.3` | — | — | `14.13` | `MEM_CAP` | **REJECT (`IQ3_XXS` in `llama.cpp` @ `-ub 512`)** — exceeds `14.0 GiB` cap (`14.13 GiB`) and trails Track C2 `Basalt` `IQ3_XXS` (`267.1` Think-HIGH, `293.8` OFF, `13.29 GiB`). |

### Track B Plateau & Cross-Track Role Summary
- **Track B config plateau reached:** Further `llama.cpp` gains would require invasive Lever 5 `MMVQ` (`MUL_MAT_ID`) kernel rewrites, which are **not warranted** because Track C2 (`Basalt` `tanarchy IQ3_XXS` + `incoai` DFlash2) already delivers higher quality (`3.25 bpw`), higher decode (`293.8` OFF / `267.1` Think-HIGH), `3×` faster 256K prefill (`9,033` vs `3,023–4,221 tok/s`), and `2.1×` faster 256K decode (`267.9` vs `128.6 tok/s`) inside `13.29 GiB` VRAM with `0` swap and `0` Hanzi leakage.
- **Track B's unique promoted roles for Stage 05/06 (`qwen4-serve`):**
  1. **Fast-Boot GGUF Champion (`Q2_K_XL`):** `1.5–3.1s` cold boot (`3×–5×` faster than Basalt), `272–280 tok/s` OFF / `244.8` Think-ON (`009` MTP `k=2` + `1bProxy`, `13.64 GiB`) or `271.3` median / `390.0` code / `6,897` pp32k (`018`/`036` Inco AI DFlash2 `n=5` + `1bProxy` + `n-ubatch 32` + `ub=1024`, `13.38–13.62 GiB`).
  2. **Heavy-Desktop Resilient Tier (`IQ2_S`, `031`/`032`/`034`):** `12.17–12.68 GiB` VRAM (`0` swap), `262.8` OFF / `229.4` Think-ON, `3/3` needles @ `105K` (`256K` ctx) — fits cleanly even when desktop apps occupy `3.0–3.5 GiB` VRAM.
  3. **512K Ultra-Long-Context Tier (`Q2_K_XL` `028`):** `PR #34174` `LLAMA_KV_MMAP_DIR` verified `3/3` needles @ `105,107` tok inside `13.72 GiB` VRAM (`512K` window).

---

## Track C1 — Basalt (`v0.7.2-174-g07664a9a1`, `SC117` NVFP4, 64K, `--kv int8`, `--ple-io direct`)

Built cleanly inside frozen `qwen4-engine` (`CUDA 13.0.88`, `sm_120`/`120a-real`, `-DBASALT_MODELS=qwen4exp`). Enforces `--ple-io direct`, `--resident-budget-gib 8`, `--ram-reserve-mib 8192`, `--checkpoint-pool-mib 512`, live-probed `--vram-reserve-mib`, and non-root `POSIX_FADV_DONTNEED` page-cache hygiene on idle model files in `scripts/launch_basalt.sh`.

> **Desktop VRAM sensitivity note (NVFP4 partial residency):** `SC117` NVFP4 holds `16.9 GiB` of routed experts, so GPU VRAM directly governs GPU-resident expert hit rate. Runs `101`–`103` ran with light desktop (`700 MiB` used → `13.28 GiB` Basalt VRAM, `~58%` experts in VRAM), whereas `100`/`104-r2`/`105`–`107` ran with active desktop apps (`2.34–2.43 GiB` used → `12.34 GiB` Basalt VRAM). Both matched groups are reported explicitly below.

| Config | Regime / Desktop VRAM | Spec / KV Settings | `c1` Median (tok/s) | Min–Max (6 prompts) | `pp4k` (tok/s) | `pp32k` (tok/s) | Peak VRAM (GiB) | Anon RSS / cgroup Swap (MiB) | Flags | Verdict |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | :--- | :--- |
| `101-basalt-c1-dflash2-off` | Light desktop (`700 MiB`) · Think OFF | `--drafter dflash2`, `--kv int8` | **`335.80`** | `267.6–524.4` | `6,498` | **`13,824`** | `13.28` | `12,313 / 6` | `[]` | **PREFILL & CODE LEADER** (`524.4` Python, `484.6` Bash, **`1.92×`** `llama.cpp` pp32k) |
| `102-basalt-c1-dflash2-on` | Light desktop (`700 MiB`) · **Think HIGH** | `--drafter dflash2`, `--kv int8`, `temp=1.0` | **`321.60`** | `305.3–440.0` | — | — | `13.28` | `12,186 / 6` | `[]` | **THINK-HIGH CHAMPION** (`+31.4%` vs `llama.cpp` `Q2_K_XL` MTP Think-ON `244.8`) |
| `103-basalt-c1-mtp-off` | Light desktop (`700 MiB`) · Think OFF | `--drafter mtp`, `--kv int8` | **`357.19`** | `276.8–462.3` | **`7,807`** | `13,252` | `13.25` | `12,080 / 6` | `[]` | **OVERALL C1 DECODE LEADER** (`+27.6%` vs `llama.cpp` `Q2_K_XL` MTP `279.9`) |
| `100-basalt-c1-nospec-off` | Heavy desktop (`2.43 GiB`) · Think OFF | `--spec 0`, `--kv int8` | `173.39` | `170.0–182.4` | `7,843` | `13,533` | `12.40` | `11,902 / 0` | `[]` | Matched-VRAM non-spec baseline (`12.4 GiB` budget) |
| `105-basalt-c1-dflash2-off-c2` | Heavy desktop (`2.43 GiB`) · Think OFF | `--drafter dflash2`, `--kv int8` | **`289.38`** | `236.3–402.9` | — | — | `12.34` | `12,833 / 0` | `[]` | `+66.9%` vs no-spec (`100`); beats MTP (`107`) under tighter `12.3 GiB` VRAM |
| `107-basalt-c1-mtp-off-c2` | Heavy desktop (`2.34 GiB`) · Think OFF | `--drafter mtp`, `--kv int8` | `264.25` | `217.3–373.9` | — | — | `12.38` | `12,522 / 0` | `[]` | `+52.4%` vs no-spec (`100`); `-1.0 GiB` VRAM sensitivity confirmed |
| `104-basalt-c1-mtp-on-r2` | Heavy desktop (`2.43 GiB`) · **Think HIGH** | `--drafter mtp`, `--kv int8`, `temp=1.0` | **`291.41`** | `255.6–381.6` | — | — | `12.29` | `12,620 / 0` | `[]` | Strong Thinking-HIGH floor even under `2.43 GiB` desktop VRAM |
| `106-basalt-c1-mtp-kvq4-off` | Heavy desktop (`2.43 GiB`) · Think OFF | `--drafter mtp`, **`--kv q4_0`** | `234.83` | `191.0–301.3` | `4,873` | `4,720` | `12.35` | `11,720 / 744` | `[]`* | **REJECT (`--kv q4_0`)** — `-19%` decode, **`-65%` pp32k** (`13,533 → 4,720`), post-probe swap breach |
| `108-basalt-c1-mtp-128k-off` | Heavy desktop (`2.34 GiB`) · 128K | `--kv int8 --kv-resident 20480 --max-context 131072` | — | — | — | — | `999.0` | `0 / 0` (`host_swap_delta=1491`) | `["MEM_CAP","REQ_FAIL"]` | **REJECT on C1 w/ `8 GiB` RAM experts** — pinned 128K KV + `7.6 GiB` RAM experts pushed host pages to `zram0` during concurrent download. Re-test 128K on 100%-GPU-resident Track C2 (`raghualgt` `IQ3_XXS`, `0 GiB` RAM experts). |

*(Note: `104-basalt-c1-mtp-on` prior ledger entry was aborted by host server restart and cleanly re-run as `104-basalt-c1-mtp-on-r2`. Track C2 `raghualgt` GSQ-RCO `IQ3_XXS` `.basalt` smoke + 6-rep sweep pending `@model-scout` download completion.)*

---

## Track C2 — Custom Packed Basalt (`tanarchy` GSQ-RCO `IQ3_XXS` + `incoai-hf` DFlash2 + `Q8_0` `attn_k/v`, `100%` VRAM-Resident, Hanzi-Clean)

- **Artifact:** `models/basalt/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS.basalt` (`28.160 GiB`, 16 sections SHA-256 verified, Btrfs NOCOW `C`).
- **Build pipeline (zero upstream `engines/basalt` modifications):**
  1. `convert.py --gguf tanarchy-IQ3_XXS-00001-of-00002.gguf --sections-from SC117.basalt --compat-bf16` (packs `11.277 GiB` `IQ3_XXS` routed experts, `10.729 GiB` `ngram-IQ4_NL` PLE, `hc8`, copies `mtp/draft_vocab` + `vision/mmproj`, drops `blk.40` & `SC117`'s `--one-copy` `hc_fp8`-only MTP).
  2. `convert.py --splice ... --drafter models/dflash2/incoai-hf` (swaps in Inco AI long-context DFlash 2 while preserving `mtp/draft_vocab` & `vision`).
  3. `patches/basalt/quantize_bf16_kv_proj.py` (converts the 20 `BF16` `blk.*.attn_{k,v}.weight` tensors to `Q8_0` so Basalt's `qwen4exp` verify graph serves all QSA projections natively).
- **Smoke & Hanzi Check (`basalt-c2-smoke`, `64K`, `--kv int8 --ple-io direct --resident-budget-gib 4`):** Ready in `7s` (`3.5s` weight load: `cuda0=12.1 GiB`, `ram=1.9 GiB`, **`99.9–100.0%` GPU expert hit rate**), `ALL_SMOKE_ASSERTIONS_PASS` (`391` OFF/HIGH), **4/4 DE/FR/JA/EN Hanzi clean (`0` bad hits; clean JA `「衝突」が発生する可能性があります`)**, `gpu_apps=13610/14336 MiB`, `anon_rss=8183/25088 MiB`, `cgroup_swap=0/64 MiB`.
- **Stage 04 Controlled 6-Rep & Long-Context Needle Sweep (`+3000 MHz` GDDR7 OC @ `17,001 MHz`, `~984 MiB` desktop VRAM, `--kv int8 --ple-io direct --resident-budget-gib 4`, `gpu_lock.sh` + `power_guard.sh` restored `balanced`):**

| Config | Context / Regime | Spec / KV Settings | `c1` Median (tok/s) | Min–Max (6 prompts) | `pp4k` / `pp32k` (tok/s) | Long-Context Needle (`--long`) | Peak VRAM (GiB) | Anon RSS / Swap (MiB) | Flags | Verdict |
| :--- | :--- | :--- | ---: | ---: | ---: | :--- | ---: | ---: | :--- | :--- |
| `200-basalt-c2-iq3xxs-nospec-off` | 64K · Think OFF | `--spec 0`, `--kv int8` | **`204.84`** | `199.5–205.0` | `7,588` / **`9,358`** | — | `13.26` | `8,101 / 0` | `[]` | Clean non-spec baseline (`+18.3%` decode & `+29.6%` pp32k vs `llama.cpp` `Q2_K_XL` `-ub 2048`) |
| `201-basalt-c2-iq3xxs-dflash2-off` | 64K · Think OFF | `--drafter dflash2` (Inco AI) | **`293.81`** | `223.1–452.3` | `7,425` / `8,701` | — | `13.29` | `8,305 / 0` | `[]` | **`+43.4%` vs no-spec** (`452.3` Python, `375.9` Bash), Hanzi-clean, `IQ3_XXS` (`100.2%` BF16) |
| `203-basalt-c2-iq3xxs-dflash2-off-c2` | 64K · Think OFF (ctl-2) | `--drafter dflash2` (Inco AI) | `265.83` | `209.7–410.4` | — | — | `13.29` | `8,188 / 0` | `[]` | Control-2 (`410.4` Python, `388.3` Bash, `0` swap) |
| `202-basalt-c2-iq3xxs-dflash2-on` | 64K · **Think HIGH** | `--drafter dflash2`, `temp=1.0` | **`267.09`** | `240.9–357.0` | — | — | `13.29` | `8,187 / 0` | `[]` | **HANZI-CLEAN THINK-HIGH LEADER** (`+9.1%` vs `llama.cpp` `Q2_K_XL` MTP `244.8`, at `IQ3_XXS`!) |
| `204-basalt-c2-iq3xxs-dflash2-128k-off` | **128K** · Think OFF | `--kv int8 --kv-resident 20480` | **`290.35`** | `222.8–428.7` | — | **`3/3` @ `63,115` tok (`7.1s`, `8,841` pp, `249.9` dec)** | `13.29` | `9,994 / 0` | `[]` | **128K CHAMPION** (`2.2×` pp & `+22.9%` 63K decode vs `llama.cpp` `025`, `0` swap!) |
| `205-basalt-c2-iq3xxs-dflash2-256k-off` | **256K** · Think OFF | `--kv int8 --kv-resident 20480` | **`293.62`** | `211.0–408.2` | — | **`3/3` @ `105,107` tok (`11.6s`, `9,033` pp, `267.9` dec)** | `13.29` | `12,038 / 0` | `[]` | **256K CHAMPION** (**`3.0×` pp & `2.14×` 105K decode** vs `llama.cpp` `028`, `0` cgroup & host swap!) |

---

## Wave 5: Blackwell `--kv nvfp4`, Raised Dynamic Headroom (`--vram-reserve-mib 350`), `--ple-io ram`, `--vision dynamic`, & Native `1,048,576` (1M) Context

*Measured under active desktop GPU load (`2.42–3.21 GiB` desktop VRAM used; `VRAM_CAP_MIB=15360`, `RAM_CAP_MIB=27648`, `GPU_TOTAL_CAP_MIB=16050`, `--ram-reserve-mib 3072`).*

| Config | Track & Context | Lever Tested | `c1` Median (tok/s) | Min–Max (6 prompts) | `pp4k` / `pp32k` (tok/s) | Peak VRAM (GiB) | Anon RSS / Swap (MiB) | Flags | Verdict & Reason |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: | :--- | :--- |
| `300-basalt-c2-ctl-int8-direct` | C2 `IQ3_XXS` `64K` | Control (`--kv int8`, `--ple-io direct`, `--vram-reserve-mib 350`) | `272.38` | `209.4–381.5` | `6,703` / `7,836` | `12.66` | `8,321 / 0` | `[]` | Heavy-desktop matched control (`hit=99.8–100.0%`, `kv=0.8 GiB`). |
| `301-basalt-c2-kv-nvfp4-direct` | C2 `IQ3_XXS` `64K` | **`--kv nvfp4`** (Hadamard-rotated E2M1 + E4M3) | **`281.87`** | `210.1–366.4` | **`6,843`** / **`8,525`** | `12.72` | `8,306 / 0` | `[]` | **KEEP (`fast` upgrade)** — **`+3.5%` dec, `+8.8%` pp32k, `-38%` KV VRAM** (`0.5` vs `0.8 GiB`), `0` swap. |
| `302-basalt-c2-kv-nvfp4-pleram` | C2 `IQ3_XXS` `64K` | `--ple-io ram` (`10.73 GiB` PLE locked in DDR5) | `259.84` | `191.8–368.1` | `6,359` / `7,469` | `12.63` | `16,717 / 0` | `[]` | **REJECT** — `-7.8%` dec, `-12.4%` pp32k, `+8.4 GiB` RAM wasted vs Crucial T705 `--ple-io direct`. |
| `304-basalt-c1-turbo-nvfp4kv-vram350` | C1 `SC117` NVFP4 `64K` | **`--kv nvfp4 --vram-reserve-mib 350 --resident-budget-gib 12`** | **`309.65`** | `242.9–420.8` | **`11,230`** / **`14,062`** | `12.62` | `16,081 / 0` | `[]` | **KEEP (`turbo` upgrade)** — **`+17.2%` dec** (`264.3 -> 309.7` matched heavy desktop, `hit=93.6–96.9%`), **`+43.2%` pp4k**, record `14,062` pp32k, `0` swap. |
| `305-basalt-c2-iq3xxs-1m-nvfp4kv` | **C2 `IQ3_XXS` `1,048,576` (1M)** | **`--max-context 1048576 --kv nvfp4 --kv-resident 20480`** | **`261.45`** | `194.5–331.1` | `4,855` / **`8,369`** | **`12.60`** | `13,844 / 0` | `[]` | **KEEP (`1m` CHAMPION!)** — `slots=1x1048576`, `hit=99.5–100.0%`, `0` swap; verified **7/7 PASS** w/ **`3/3` needles @ `524K` (`68.4s`, `7,666` pp, `201` dec) & `986K` (`145.7s`, `6,765` pp, `171–216` dec)**! |
| `306-basalt-c2-iq3xxs-1m-int8kv` | C2 `IQ3_XXS` `1,048,576` (1M) | `--kv int8 --kv-resident 20480` | `254.77` | `204.0–368.8` | `3,592` / — | `999.0` | `14,828 / 0` (`host_delta=106`) | `["MEM_CAP"]` | **REJECT at 1M** — extra `+4.8 GiB` pinned KV vs `nvfp4` tripped host swap delta. |
| `307-basalt-c2-kv-nvfp4-spec6-vision` | C2 `IQ3_XXS` `64K` | `--spec 6` + **`--vision dynamic`** | `249.44` | `206.2–353.2` | `6,476` / `8,336` | `12.60` | `9,288 / 0` | `[]` | **REJECT `--spec 6`** (`-11.5%` vs adaptive `--spec 8`); **KEEP `--vision dynamic`** (`0 MiB` idle VRAM). |
| `308-basalt-c2-iq3xxs-256k-nvfp4kv` | **C2 `IQ3_XXS` `256K`** | **`--kv nvfp4 --kv-resident 20480 --vision dynamic`** | **`273.85`** | `204.5–391.1` | `6,618` / **`8,341`** | `12.61` | **`10,707 / 0`** | `[]` | **KEEP (`long` upgrade)** — `-1.33 GiB` RAM vs `int8`, `hit=99.8–100.0%`, `vision=gpu0`, `0` swap. |
| `309-llama-iq2s-1m-kvmmap` | B `IQ2_S` `1,048,576` (1M) | `-c 1048576` + `LLAMA_KV_MMAP_DIR` | — | — | — | `0.0` | — | `["OOM"]` | **REJECT under heavy desktop** — `13.42 GiB` needed (`945 MiB` compute graph + `1.41 GiB` indexer + `11.06 GiB` weights) OOM'd `13.04 GiB` free; Track C2 `--mode 1m` fits cleanly at `12.2–12.6 GiB`. |
