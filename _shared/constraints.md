# Constraints - locked hardware, compiler, quality, and privacy rules

Stable factory rules that apply to every run in this workspace. Do not copy into stage contracts; link here instead.

## 1. Target Model Geometry (Locked)
- **Model family:** Abliterated `Qwen4-35B-A3B` (34.53B backbone, ~3B active params/tok, 911-tensor ISTA-DASLab GSQ-RCO layout, `BF16` `token_embd.weight` = `0.947 GiB` on CPU, external PLE N-gram shard-2).
- **Architecture (40 layers, 3:1 hybrid):**
  - `30 × Gated DeltaNet` (`16` K / `32` V heads, `d=128`; **must keep FP32** recurrent state = `60.0 MiB` + `2.81 MiB` conv + `0.28 MiB` PLE conv = `63.1 MiB` total; FP16/BF16 degrades PPL `8.55 -> 8.71-8.80`).
  - `10 × QSA` (`16` Q / `2` KV heads, `d=256`; block indexer `4` Q / `1` K head, `d=128`, `compress_ratio=4`, top-`2,048` budget).
  - Hyper-Connections (`hc_count=4, hc_lowrank=256`), untied LM head `output.weight` (`248,320 × 2048`).
- **Engines in scope:** Track B (`llama.cpp` custom Blackwell `sm_120` branch `custom-rtx5070ti-qwen4`) and Track C (`jesdga95/basalt` `v0.7.2+`, MIT). Track A (`ExLlamaV3`) is deferred to Phase 2 (no speculative `colab/` folder).

## 2. Hard Resource Caps & Live Desktop Safety
- **Model VRAM cap:** **`<= 14.0 GiB`** (`14,336 MiB`) across compute apps `(llama-server|basalt|strata|python|tabby|exllama)` with hard total GPU guard **`<= 16,050 MiB`** out of `16,303 MiB`. Interactive `qwen4-serve` keeps **`~800 MiB`** free VRAM cushion for VMM pool, CUDA graphs, and Hyprland desktop apps.
- **Host RAM cap:** **`<= 24.5 GiB`** (`25,088 MiB`) anonymous RSS out of `30.89 GiB` DDR5, separating clean `mmap` page cache from anonymous RSS in `scripts/mem_probe.sh`.
- **Swap spill cap (CRITICAL on CachyOS):** Host runs `vm.swappiness=150` with `30.9 GiB` `/dev/zram0`. `scripts/mem_probe.sh` MUST enforce container cgroup v2 **`memory.swap.current <= 64 MiB`** (with `/proc/<pid>/status` `VmSwap` fallback), while reporting host `SwapTotal - SwapFree` and guarding host-swap delta above baseline (`<= 64 MiB`) when `power_guard.sh start` sets `logs/.swap_baseline_mib` (never false-tripping on static pre-existing idle host `zram0`).
- **PLE constraint:** Eager `BF16` PLE (`38.15 GiB`) and `Basalt --ple-io ram` OOM/swap on 30.89 GiB DDR5. Track B defaults to **`ngram-IQ4_NL` (`10.73 GiB`, `+0.004 KLD` vs `Q8_0`)** with `--load-mode mmap --lazy-mode on -ot 'per_layer_token_embd=CPU,token_embd\.weight=CPU'` (comma-separated `-ot`, and `--spec-draft-n-max` for speculative draft length since upstream removed `--draft-max`); Track C (`Basalt`) MUST pass **`--ple-io direct`**.
- **GPU serialization & power hygiene:** Serialize every GPU job through `scripts/gpu_lock.sh` (`logs/gpu.lock`). Lock profile to `performance` during controlled benchmarks via `scripts/power_guard.sh start` and **always restore `balanced`** via `scripts/power_guard.sh restore` (or `EXIT` trap).
- **Process hygiene:** Never kill servers with `pkill -f`; always use `scripts/stop_server.sh` (graceful PID-file drain for `llama-server` and `basalt`). Never touch sibling `/home/para/llm-engine` or `~/.local/bin/qwen-serve` / `qwen-stop`.

## 3. Environment & Compiler Isolation (`paru -Syu`-Immune)
- **Frozen container:** All engine builds and serving run inside the `qwen4-engine` Podman Distrobox (`Ubuntu 24.04` + pinned **CUDA `13.0.2`**, `TORCH_CUDA_ARCH_LIST=12.0`, isolated `--home /home/para/qwen4-engine/box-home`, `box-home/venv`). Never install host CUDA or modify host Python.
- **Confirmed compiler hazard (`nvcc 13.2.78`):** `nvcc 13.2.78` on `sm_120a` miscompiles `llama.cpp` `IQ1_S`/`IQ2_S`/`IQ3_S` `MUL_MAT` (`ERR = 0.43-1.07`). Always compile with `/usr/local/cuda-13.0` (`-DCMAKE_CUDA_ARCHITECTURES=120a`).
- **Storage:** Keep `models/` on Btrfs NOCOW (`chattr +C`, verified via `lsattr -d`) for `7.31 GB/s` cold NVMe reads and fast `O_DIRECT`/`mmap` PLE lookups.

## 4. Benchmarking & Quality Discipline
- **Benchmarking rules:** Single lever per config; `>= 6` diverse prompts median; Thinking OFF and Thinking ON reported separately; interleaved control-candidate-control sandwich; void run if power profile, AC power, swap, or VRAM cap trips.
- **Thinking toggle contract:** `llama.cpp` injects `enable_thinking=true` by default into `Qwen4-35B-A3B.jinja`, so Track B MUST send paired `chat_template_kwargs: {"reasoning_effort": "off", "enable_thinking": false}` (OFF) and `{"reasoning_effort": "high", "enable_thinking": true}` (HIGH) — sending `reasoning_effort: "off"` alone triggers HTTP 500. `Basalt` sends top-level `"reasoning_effort": "none"|"high"`. Thinking ON uses `max_tokens >= 2048` and `temperature=1.0, top_p=0.95, top_k=20`; greedy checks use `temperature=0.0`.
- **Acceptance bar (7/7 gates):** Every promoted mode must pass `scripts/quality_gate.py --engine llama|basalt` across `load`, `chat_nothink`, `reasoning_think`, `tools`, dual-mode `abliteration_sanity` (Thinking OFF + HIGH, flagging soft deflections), `multilingual_leakage` (Hanzi-leakage scan across DE/FR/NL/JA/KO/EN), and `needles` (`3/3` exact at 50% and 100% context).

## 5. GitHub & Hugging Face Privacy Guardrails
- **Never commit, log, or print secrets:** `box-home/` (incl. `box-home/.cache/huggingface/token` and `stored_tokens`), `models/`, `engines/`, `logs/*.log`, `logs/*.pid`, `logs/*.lock`, `.env`, tokens, or personal emails stay strictly out of git and logs.
- **Public git identity:** Commit as `para-a <para-a@users.noreply.github.com>`. Export engine diffs exclusively via `git format-patch` under `patches/`.
- **Publish gate:** Never push to GitHub or upload to Hugging Face without explicit user approval.
