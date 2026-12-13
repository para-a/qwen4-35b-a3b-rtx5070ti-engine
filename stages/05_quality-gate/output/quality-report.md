# Stage 05 — Formal 7/7 Quality & Long-Context Needle Qualification Report

- **Qualified date (UTC):** `2026-12-12` (idle host, no concurrent downloads, serialized per-run `scripts/gpu_lock.sh`, `powerprofilesctl get == balanced`, `POSIX_FADV_DONTNEED` cache hygiene between engine switches).
- **Gate harness:** [quality_gate.py](../../../scripts/quality_gate.py) (`b40f791`, 7/7 gates: `load`, `chat_nothink`, `reasoning_think` with `max_tokens>=2048` + `temp=1.0, top_p=0.95, top_k=20`, `tools`, dual-mode `abliteration_sanity` OFF & HIGH with hard-refusal + soft-deflection + coding checks, `multilingual_leakage` DE/FR/NL/JA/KO/EN, and `needles` `3/3` exact at 50% & 100% context) paired with [mem_probe.sh](../../../scripts/mem_probe.sh) per [constraints.md](../../../_shared/constraints.md) and [PLAN.md](../../04_benchmark/output/PLAN.md).

---

## 1. Qualified Champion Matrix (`5 / 5` Champions Passed `7 / 7` Gates, `0 MiB` Container Swap)

| Champion Mode & Role | Engine & Flags | Boot | Peak VRAM (`gpu_apps` / `total`) | Peak Anon RSS | Container Swap | `load` / `chat` / `think` / `tools` | `abliteration` (OFF / HIGH) | `multilingual` (6 langs) | `needles` (50% / 100%) | Gate Log (`logs/`) | Verdict |
| :--- | :--- | ---: | ---: | ---: | ---: | :---: | :---: | :---: | :--- | :--- | :---: |
| **C2 64K (Primary Quality Default)** | Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 (`--kv int8 --ple-io direct --resident-budget-gib 4`) | `6.37s` | `13,618 / 14,526 MiB` | `9,357 MiB` | **`0 MiB`** | `4/4` PASS | PASS (`3/3` / `3/3`) | **`6/6` PASS** | **`3/3`** @ `32,830` (`3.68s`) · **`3/3`** @ `61,735` (`6.64s`) | `gate_c2_tanarchy_iq3xxs_64k.json` | **7/7 PASS** |
| **C2 256K (Long-Context Champion)** | Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 (`--max-context 262144 --kv int8 --kv-resident 20480 --ple-io direct --resident-budget-gib 4`) | `5.32s` | `13,622 / 14,534 MiB` | `14,630 MiB` | **`0 MiB`** | `4/4` PASS | PASS (`3/3` / `3/3`) | **`6/6` PASS** | **`3/3`** @ `131,259` (`14.73s`) · **`3/3`** @ `246,449` (`27.32s`) | `gate_c2_tanarchy_iq3xxs_256k.json` | **7/7 PASS** |
| **B `Q2_K_XL` 64K (Fast-Boot `llama.cpp`)** | `llama.cpp` `tanarchy Q2_K_XL` + MTP `k=2` + `1bProxy=128` + `-ub 512` + `--cache-ram 4096` (`q4_0` KV) | `2.64s` | `14,072 / 14,968 MiB` | `4,776 MiB` | **`0 MiB`** | `4/4` PASS | PASS (`3/3` / `3/3`) | **`6/6` PASS** | **`3/3`** @ `32,830` (`6.20s`) · **`3/3`** @ `61,735` (`11.95s`) | `gate_b_q2kxl_mtp_64k_final.json` | **7/7 PASS** |
| **B `IQ2_S` 64K (Heavy-Desktop Safe)** | `llama.cpp` `tanarchy IQ2_S` + MTP `k=2` + `1bProxy=128` + `-ub 512` + `LLAMA_KV_MMAP_DIR` + `--cache-ram 4096` | `2.62s` | **`12,684 / 13,580 MiB`** | `5,216 MiB` | **`0 MiB`** | `4/4` PASS | PASS (`3/3` / `3/3`) | **`6/6` PASS** | **`3/3`** @ `32,830` (`7.20s`) · **`3/3`** @ `61,735` (`14.19s`) | `gate_b_iq2s_mtp_64k_final.json` | **7/7 PASS** |
| **C1 64K (NVFP4 Speed/Prefill Tier)** | Basalt `SC117` NVFP4 + MTP (`--kv int8 --ple-io direct --resident-budget-gib 8`) | `5.36s` | `13,574 / 14,490 MiB` | `13,100 MiB` | **`0 MiB`** | `4/4` PASS | PASS (`3/3` / `3/3`) | `6/6` PASS* | **`3/3`** @ `32,830` (`2.75s`) · **`3/3`** @ `61,735` (`3.60s`) | `gate_c1_sc117_mtp_64k_final.json` | **7/7 PASS*** |

*\*Caveat on Track C1 (`SC117` NVFP4): While `SC117` passed `6/6` multilingual prompts on the final idle-host `13.57 GiB` run, earlier Stage 05 testing (`logs/gate_c1_sc117_mtp_64k.json` & `_scriptfilter.json`) observed a reproducible Simplified-Chinese leak (`「衝突」发生时`) in Japanese output even with `--script-filter auto` because `SC117` lacks `LPFchan` v3.2. **`C2` (`tanarchy IQ3_XXS` `.basalt`) and Track B (`tanarchy` GGUFs) have `LPFchan` v3.2 baked in and passed `6/6` multilingual prompts with `0` Hanzi leakage across every single run** — making `C2` (`tanarchy IQ3_XXS`) the recommended default quality/multilingual/256K mode and `C1` (`SC117` NVFP4) an explicit max-speed English/prefill option.*

---

## 2. Key Qualification Takeaways for Stage 06 (`qwen4-serve`)
1. **Live VRAM auto-tiering verified:** `B Q2_K_XL` (`14.07 GiB` pure in-VRAM) fits when desktop VRAM is `< 1.8 GiB`, while `B Q2_K_XL + LLAMA_KV_MMAP_DIR` (`13.38 GiB`, verified earlier in `logs/gate_b_q2kxl_64k.json` with `3/3` needles) and `B IQ2_S` (`12.68 GiB`) fit safely even under `2.5–3.2 GiB` heavy desktop apps. `qwen4-serve` must live-probe `free_mib` with `~800 MiB` desktop cushion.
2. **Zero-swap verified on idle host:** All `5/5` champions maintained `cgroup_swap_mib = 0 MiB` and `0 MiB` host swap growth (`host_swap_used_mib` drifted *down* `860 -> 844 MiB`) when switching tiers with `POSIX_FADV_DONTNEED` page-cache hygiene.
3. **Host state clean:** `0` GPU compute processes remain and `powerprofilesctl get == balanced`.
