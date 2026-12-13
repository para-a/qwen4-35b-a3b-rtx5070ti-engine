# 04_benchmark - run noise-controlled A/B hill-climb

One job: hill-climb Track B (`llama.cpp`) and Track C (`Basalt v0.7.2`) head-to-head using single-lever interleaved A/B experiments across `>= 6` diverse prompts inside VRAM, RAM, and swap caps.

## Inputs
- Working (this run): `../03_engines-and-patches/output/patch-manifest.md`
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../_shared/hardware-ceilings.md`
- Reference (every run): `../../_shared/rejected-levers.md`
- Reference (every run): `../../_templates/experiment-config.json`
- Reference (every run): `../../scripts/bench.py`
- Reference (every run): `../../scripts/gpu_lock.sh`
- Reference (every run): `../../scripts/mem_probe.sh`
- Reference (every run): `../../scripts/power_guard.sh`
- Reference (every run): `../../scripts/stop_server.sh`

Do NOT load: `patches/`, `stages/05`–`06`, or `logs/gate_*.json`.

## Process
1. Confirm `../03_engines-and-patches/output/check.md` starts with `pass` and check `../../_shared/rejected-levers.md` before proposing any experiment.
2. Copy `_templates/experiment-config.json` to `configs/<NNN>-<slug>.json`, changing exactly one lever per config.
3. Under `scripts/gpu_lock.sh`, lock `performance` via `bash scripts/power_guard.sh start` (with guaranteed `EXIT` restore to `balanced`), run interleaved control-candidate-control 6-rep benchmarks via `scripts/bench.py` with `scripts/mem_probe.sh` watchdog, and append telemetry to `output/ledger.jsonl`. Report Thinking OFF and Thinking ON separately.
4. Sweep levers in order: (1) PLE & RAM hygiene (`IQ4_NL` vs `Q8_0` vs `Basalt --ple-io direct` / `ram`), (2) KV/indexer/mmap (`q4_0` vs `q8_0` vs `f16` on Track B; `int8` vs `nvfp4` vs `q4_0` + `--kv-resident 20480` on Track C up to `1,048,576` native 1M context; `LLAMA_KV_MMAP_DIR`), (3) speculation (`MTP k=1..5` + 1-bit Head Proxy vs `RadixArk`/`incoai` `DFlash2` across prose & code; Basalt `--spec` & `--vision dynamic`), (4) prefill `-ub` & Track C crossover, (5) Nsight-profiled `sm_120` kernel work only after config plateau, (6) `+3000 MHz` GDDR7 OC & raised dynamic VRAM/RAM headroom validation.
5. Maintain single-home `output/PLAN.md` with every verdict (keep/reject + reason) and append confirmed dead ends to `../../_shared/rejected-levers.md`. Always stop servers (`scripts/stop_server.sh`) and restore `balanced` (`scripts/power_guard.sh restore`).

## Outputs
- `PLAN.md` -> `output/`
- `ledger.jsonl` -> `output/`
- `check.md` -> `output/`

## Check
Every promoted champion beats both neighbouring controls across `>= 6` reps with `flags: []`, `mem_peak_gib <= 14.0` (or `<= 15.0` dynamic with `gpu_total_mib <= 16,050` in Wave 5), `RAM <= 24.5 GiB` (or `<= 27.0 GiB` dynamic), `SwapUsed <= 64 MiB`, and `powerprofilesctl get` restored to `balanced`. Write `output/check.md` starting with `pass` or `fail: <why>`.
