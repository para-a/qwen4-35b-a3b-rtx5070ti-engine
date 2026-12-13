# 05_quality-gate - verify 7/7 quality, deflection, Hanzi, and needle gates

One job: independently qualify every Stage 04 champion candidate across all 7 multi-engine quality gates (`llama` and `basalt`), including dual-mode Thinking OFF & HIGH soft-deflection checks, multilingual Hanzi-leakage detection, and `3/3` needles at 50% and 100% context.

## Inputs
- Working (this run): `../04_benchmark/output/PLAN.md`
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../scripts/quality_gate.py`
- Reference (every run): `../../scripts/gpu_lock.sh`
- Reference (every run): `../../scripts/stop_server.sh`

Do NOT load: `_shared/hardware-ceilings.md`, `_shared/rejected-levers.md`, `patches/`, or `stages/01`–`03`.

## Process
1. Confirm `../04_benchmark/output/check.md` starts with `pass` and list each champion candidate (`llama` / `basalt`) and its advertised context depth.
2. Under `scripts/gpu_lock.sh`, launch each candidate server and wait for `http://127.0.0.1:8000/v1/models`.
3. Run `python3 scripts/quality_gate.py --engine <llama|basalt> --base-url http://127.0.0.1:8000 --model <MODEL> --needle-tokens <CTX> > logs/gate_<tag>.json`.
4. Stop the server (`bash scripts/stop_server.sh`), verify `powerprofilesctl get == balanced`, and record pass/fail verdicts (and any fallback trigger to `SC117`/`alesha-pro`/custom `.basalt` pack) in `output/quality-report.md`.

## Outputs
- `quality-report.md` -> `output/`
- `check.md` -> `output/`
- Per-mode JSON records -> `../../logs/gate_*.json`

## Check
Every promoted mode exits `0` from `scripts/quality_gate.py` with `ok: true` across all 7 gates (`load`, `chat_nothink`, `reasoning_think`, `tools`, dual-mode `abliteration_sanity`, `multilingual_leakage`, and `3/3` `needles` at 50% and 100% depth). Write `output/check.md` starting with `pass` or `fail: <why>`.
