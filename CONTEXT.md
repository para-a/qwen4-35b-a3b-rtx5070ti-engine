# Qwen4-35B-A3B Engine - the pipeline

The flow in one line: provision frozen CUDA `13.0.2` & ceilings, audit and lock HF weights, build patched `llama.cpp` + `Basalt v0.7.2` with unit tests, run noise-controlled A/B hill-climb, verify 7/7 quality + full-context needles, and promote `qwen4-serve` safely.

| Stage | Job | Contract |
|---|---|---|
| `01_environment` | Provision frozen CUDA `13.0.2` box, NOCOW storage, HF auth, and harness | [CONTEXT.md](stages/01_environment/CONTEXT.md) |
| `02_model-selection` | Audit live HF repos/SHAs, lock budget, download & `hf cache verify` | [CONTEXT.md](stages/02_model-selection/CONTEXT.md) |
| `03_engines-and-patches` | Build patched `llama.cpp` & `Basalt v0.7.2`, export patches, pass unit tests | [CONTEXT.md](stages/03_engines-and-patches/CONTEXT.md) |
| `04_benchmark` | Run noise-controlled 6-rep A/B hill-climb under VRAM/RAM/swap caps | [CONTEXT.md](stages/04_benchmark/CONTEXT.md) |
| `05_quality-gate` | Verify 7/7 quality gates (dual-mode deflection, Hanzi, 50%/100% needles) | [CONTEXT.md](stages/05_quality-gate/CONTEXT.md) |
| `06_serve-and-publish` | Wire `qwen4-serve`, `best-config.json`, privacy scan, optional publish | [CONTEXT.md](stages/06_serve-and-publish/CONTEXT.md) |

- **Factory (stable, every run):** [_shared/CONTEXT.md](_shared/CONTEXT.md) (`hardware-ceilings.md`, `constraints.md`, `rejected-levers.md`). Single home for ceilings (`_shared/hardware-ceilings.md`; no duplicate `THEORY.md`).
- **Product (new each run):** each stage's `output/` (including `stages/04_benchmark/output/PLAN.md` and `ledger.jsonl`), `logs/gate_*.json`, and `best-config.json`.
- **Code/config edit graph:** [map/AGENTS.md](map/AGENTS.md) — open before changing any runtime script, patch, or config.

Status lives on disk: a stage is complete when its `output/` holds its named artifact and `output/check.md` starts with `pass`.
