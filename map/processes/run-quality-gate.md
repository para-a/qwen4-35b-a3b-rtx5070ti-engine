---
type: process
status: verified
consumes: [../objects/configs/quality-gates.md, ../objects/runtime/harness-scripts.md]
produces: [../objects/configs/quality-gates.md]
description: Run 7/7 quality_gate.py qualification (64K to 1M needles) under gpu_lock.sh and drain cleanly via stop_server.sh
---

# run-quality-gate

Executes the 7/7 quality suite against a live Track B (`llama`) or Track C (`basalt`) server inside the single-GPU lock and records JSON verdicts under `logs/gate_*.json`.

## Input -> Movement -> Output

Running server + `--engine llama|basalt` + `--needle-tokens <CTX>` -> `scripts/quality_gate.py` -> `logs/gate_<tag>.json` + `stages/05_quality-gate/output/quality-report.md` & `check.md`.

## Why this shape

Serializes GPU usage via `scripts/gpu_lock.sh`, prevents thinking-dialect mismatches between `llama.cpp` and `Basalt`, verifies `3/3` needle retrieval at 50% and 94% context (up to `1,048,576` tokens), and guarantees clean PID-file drain via `scripts/stop_server.sh`.

## Steps

1. Acquire lock via `scripts/gpu_lock.sh` (`scripts/gpu_lock.sh:39-43`) and lock `performance` via `scripts/power_guard.sh start`.
2. Run `python3 scripts/quality_gate.py --engine <llama|basalt> --base-url http://127.0.0.1:8000 --model <MODEL> --needle-tokens <CTX> > logs/gate_<tag>.json` (`scripts/quality_gate.py:218-445`).
3. Drain server with `bash scripts/stop_server.sh` and restore `powerprofilesctl get == balanced` (`scripts/stop_server.sh:1-108`, `scripts/power_guard.sh:1-76`).

## If you change this

- **Hits:** [quality-gates](../objects/configs/quality-gates.md), Stage 05 promotion verdicts.
- **Does not hit:** Stage 04 `ledger.jsonl` speed runs.

## Surfaces

- Executed independently by verifier in Stage 05 (`stages/05_quality-gate/CONTEXT.md`).

## See

- Source: [scripts/quality_gate.py](../../scripts/quality_gate.py)
- Source: [scripts/gpu_lock.sh](../../scripts/gpu_lock.sh)
