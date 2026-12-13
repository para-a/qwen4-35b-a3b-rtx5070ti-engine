# Qwen4-35B-A3B RTX 5070 Ti (`sm_120`) Inference Engine

Reproducible, `paru -Syu`-immune local LLM serving and Blackwell (`sm_120`, 16 GB) optimization workspace for abliterated `Qwen4-35B-A3B` across **Track C** (native `Basalt v0.7.2-174` with custom-packed 100%-GPU-resident `tanarchy` GSQ-RCO `IQ3_XXS` + `incoai` DFlash2 and `SC117` NVFP4) and **Track B** (custom `llama.cpp` with 14 Blackwell `sm_120a` & Qwen4 patches).

## Results Summary (RTX 5070 Ti `sm_120`, `+3000 MHz` GDDR7 OC @ `920.3 GB/s` D2D)

All Stage 04 medians are `>= 6` diverse prompts via `scripts/bench.py` under serialized `scripts/gpu_lock.sh` + `scripts/power_guard.sh` (`balanced` restored) with `VRAM <= 14.0 GiB`, `Anon RSS <= 24.5 GiB`, and `cgroup_swap = 0 MiB`. All promoted champions passed **7/7 independent qualification gates** (`scripts/quality_gate.py`, idle host, `0 MiB` swap).

| Mode (`qwen4-serve --mode`) | Track & Quant | Context | Decode OFF (Median) | Decode Think-ON | Prefill (`pp32k`) | Peak VRAM | Ceiling Reference | 7/7 Quality Gate |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | :--- | :---: |
| *Baseline (`001`)* | *`llama.cpp` `Q2_K_XL` no-spec* | *64K* | *`173.1 tok/s`* | *`170.6 tok/s`* | *`4,120 tok/s`* | *`12.97 GiB`* | *`414–447 tok/s` OC non-spec* | — |
| **`fast`** *(default)* | **C2** Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 | `64K` | **`293.8 tok/s`** (`452` Py) | **`267.1 tok/s`** | **`8,701 tok/s`** | `13.29–13.62 GiB` | `779 tok/s` OC DFlash2 `a=4.2` | **7/7 PASS** (`6/6` Hanzi-clean) |
| **`long`** | **C2** Basalt `tanarchy IQ3_XXS` + `incoai` DFlash2 (`--kv-resident 20480`) | **`256K`** | **`293.6`** (`267.9` @ 105K) | `267.1 tok/s` | **`9,033 tok/s`** (105K) | `13.29–13.62 GiB` | `779 tok/s` OC DFlash2 `a=4.2` | **7/7 PASS** (`3/3` @ `246K` in `27.3s`) |
| **`turbo`** | **C1** Basalt `SC117` NVFP4 + MTP *(see caveat)* | `64K` | **`357.2 tok/s`** (`524` DFlash) | **`321.6 tok/s`** | **`13,252–13,824 tok/s`** | `13.28–13.57 GiB` | `10–19.8K` NVFP4 pp | **7/7 PASS*** (*`ja` Hanzi caveat) |
| **`llama-fast`** | **B** `llama.cpp` `Q2_K_XL` + MTP `k=2` + `1bProxy=128` + `-ub 512` | `64K` | **`279.9 tok/s`** (`+61%`) | **`244.8 tok/s`** | `5,827 tok/s` | `13.64–14.07 GiB` | `727 tok/s` OC MTP `a=2.8` | **7/7 PASS** (`2.6s` boot) |
| **`llama-dflash`** | **B** `llama.cpp` `Q2_K_XL` + `incoai` DFlash2 `n=5` + `1bProxy=128` | `64K/128K` | **`271.3 tok/s`** (`390` Py) | `224.9 tok/s` | `6,897 tok/s` | `13.38–13.87 GiB` | `825 tok/s` OC DFlash2 `a=4.2` | **PASS** (`3/3` @ `64K`/`128K`) |
| **`desktop-safe`** | **B** `llama.cpp` `IQ2_S` + MTP `k=2` + `1bProxy=128` + `KV-mmap` | `64K/256K` | **`262.8 tok/s`** | `229.4 tok/s` | `4,866 tok/s` | **`12.38–12.68 GiB`** | `770 tok/s` OC MTP `a=2.8` | **7/7 PASS** (heavy-desktop safe) |
| **`ultra-512k`** | **B** `llama.cpp` `Q2_K_XL` + `LLAMA_KV_MMAP_DIR` | **`512K`** | `125.4 tok/s` (@ 105K) | — | `3,023 tok/s` | `13.72 GiB` | `414 tok/s` non-spec | `3/3` needles @ `105K` |

*Note: Stage 04 `bench.py` medians (6 prompts) and Stage 05 `quality_gate.py` latencies come from distinct harnesses and are reported separately. Full hardware ceilings live in [_shared/hardware-ceilings.md](_shared/hardware-ceilings.md); full A/B ledger lives in [stages/04_benchmark/output/PLAN.md](stages/04_benchmark/output/PLAN.md).*

## Quick Start

```bash
# Default champion (Track C2 Basalt tanarchy IQ3_XXS + incoai DFlash2, 64K, 0 Hanzi leak)
qwen4-serve

# 256K long-context champion (3/3 needles @ 246,449 tok in 27.3s)
qwen4-serve --mode long

# Fast-boot (~2.6s) custom llama.cpp or heavy-desktop safe (12.4 GiB VRAM)
qwen4-serve --mode llama-fast
qwen4-serve --mode desktop-safe

# Inspect health, VRAM & cgroup memory probe; stop cleanly & restore balanced power profile
qwen4-serve --status
qwen4-stop
```

Both Web UI (`http://127.0.0.1:8000/`) and OpenAI-compatible API (`http://127.0.0.1:8000/v1`) are served after eager 1-token CUDA warmup. `qwen4-serve` live-probes free VRAM (`~800 MiB` cushion), automatically falls back to `desktop-safe` if desktop apps consume heavy VRAM, drains any sibling `qwen-serve` instance read-only, and runs `POSIX_FADV_DONTNEED` on idle weights to prevent CachyOS `vm.swappiness=150` swap pressure.

## What Delivered the Gains

1. **Frozen CUDA `13.0.2` Distrobox (`qwen4-engine`):** Isolates `nvcc 13.0.88` + `gcc 13.3.0` + `box-home/venv` (`torch 2.14.1+cu130`), avoiding the confirmed `nvcc 13.2.78` `sm_120a` IQ miscompilation and CachyOS rolling upgrades.
2. **Custom Track C2 Pack (`tanarchy IQ3_XXS` + `incoai` DFlash2 in `Basalt v0.7.2-174`):** Keeps 99.9–100% of GSQ-RCO `IQ3_XXS` routed experts VRAM-resident (`13.29 GiB`), uses `--ple-io direct` (`0 MiB` swap), converts `BF16` QSA `attn_{k,v}` projections to `Q8_0` (`patches/basalt/quantize_bf16_kv_proj.py`), and retains baked `LPFchan` v3.2 (`0` Hanzi leakage) + `incoai` long-context DFlash2 (`267.9 tok/s` & `9,033 tok/s` prefill at `105K`, `3/3` needles at `246K`).
3. **14 Custom `llama.cpp` Patches (`patches/llama.cpp/0001`–`0014`):** Atop `42db93ea2` (merged deterministic `#33007` + `#34164`), adds PRs `#34202` (shared draft/target buffers), `#33879` (per-draft DFlash feature selector), `#34207` (fused `hc_pre`), `#34174` (`LLAMA_KV_MMAP_DIR` unlocking `512K` context), Blackwell `mmq-few` INT8 MMA (`Q2_K`/`IQ2_*`/`IQ3_XXS`, `L2::256B` prefetch, `0` register spills), native in-place `Q4_0` KV Tensor-Core MMA (`DKQ=256`), and the 1-bit full-vocab INT8 Tensor-Core Draft Head Proxy (`61.57 MiB`, `REG:40 STACK:0`).

## Known Limitations & System Invariants

- **Track C1 (`--mode turbo`, `SC117` NVFP4) Japanese Hanzi caveat:** Lacks `LPFchan` v3.2; earlier Stage 05 testing observed a reproducible Simplified-Chinese slip (`「衝突」发生时`) in Japanese output even with `--script-filter auto`. Prefer `--mode fast` or `--mode long` (`tanarchy` with baked `LPFchan` v3.2) for multilingual workloads.
- **Concurrent large downloads vs `vm.swappiness=150`:** Running multi-GB downloads while serving can push host desktop pages into `zram0`; `qwen4-serve` runs `POSIX_FADV_DONTNEED` on tier switches and `scripts/mem_probe.sh` guards container `memory.swap.current <= 64 MiB`.
- **Thinking API dialect:** `llama-server` injects `enable_thinking=true` by default into `Qwen4-35B-A3B.jinja`; always send paired `{"chat_template_kwargs": {"reasoning_effort": "off"|"high", "enable_thinking": false|true}}` for Track B and top-level `{"reasoning_effort": "none"|"high"}` for Track C (`Basalt`).
- **Sibling isolation:** `/home/para/llm-engine` (`Qwen3.8-27B`) and `~/.local/bin/qwen-{serve,stop}` remain completely untouched.

## Workspace Navigation

Start at [AGENTS.md](AGENTS.md) or [CONTEXT.md](CONTEXT.md) for the 6-stage ICM pipeline, [_shared/CONTEXT.md](_shared/CONTEXT.md) for factory rules/ceilings, and [map/AGENTS.md](map/AGENTS.md) for the code/config change-impact graph.
