# Qwen4-35B-A3B RTX 5070 Ti Inference Engine

Personalized Blackwell (`sm_120`, 16 GB) local LLM serving and kernel-optimization workspace for abliterated `Qwen4-35B-A3B` across custom `llama.cpp` (Track B, ISTA-DASLab GSQ-RCO GGUF) and native `Basalt v0.7.2` (Track C, NVFP4 & 100%-resident GSQ-RCO `IQ3_XXS`).

Recipe: **Pipeline + System Map** (6 gated stages in `stages/` + code/config edit graph in `map/`, over held runtime anchors).

## Where things live

| Folder | Role |
|---|---|
| `stages/` | 6-stage optimization, verification, and publishing pipeline (`01_`–`06_`) |
| `map/` | System map: live/leftover/ghost nouns, verbs, and change-impact index |
| `_shared/` | Factory: stable hardware ceilings, hard constraints, and rejected levers |
| `_templates/` | Blank starters for stages, map cards, and experiment configs |
| `_tools/` | ICM verifiers (`links.py`, `index.py`, `viz.py`, `quotes.py`) and `ceiling.py` |
| `bin/`, `scripts/`, `configs/`, `patches/`, `container/`, `logs/` | Held runtime anchors (pointed to by host symlinks, Distrobox, and harness scripts) |

## Route by task

| If you are... | Open | Then stop at |
|---|---|---|
| Starting or continuing an optimization stage | [CONTEXT.md](CONTEXT.md) | the current stage's `## Check` |
| Changing code, kernels, configs, or launchers | [map/AGENTS.md](map/AGENTS.md) | [map/effects/CONTEXT.md](map/effects/CONTEXT.md) |
| Checking hardware ceilings, caps, or dead ends | [_shared/CONTEXT.md](_shared/CONTEXT.md) | the specific rule file you need |
| Running or switching the live local server | [bin/qwen4-serve](bin/qwen4-serve) or [README.md](README.md) | `qwen4-serve --status` |
| Checking current workspace status | scan `stages/*/output/` and `stages/*/output/check.md` | report disk verdicts |

## Deliberate invariant exception

Runtime folders (`bin/`, `scripts/`, `configs/`, `patches/`, `container/`, `logs/`, plus gitignored `box-home/`, `models/`, `engines/`) remain at repo root rather than inside `stages/` because external host symlinks (`~/.local/bin/qwen4-serve`, `~/.local/bin/qwen4-stop`), Podman Distrobox `--home`/`--volume` mounts, and benchmark/harness scripts reference fixed paths. Stages and `map/` cite them in place.

## The one rule

Nothing advances past a stage until its `## Check` passes (and writes `pass` to `output/check.md`), and nothing edits a runtime file without checking [map/effects/CONTEXT.md](map/effects/CONTEXT.md) first. Never touch sibling `/home/para/llm-engine` or `~/.local/bin/qwen-serve` / `qwen-stop`.
