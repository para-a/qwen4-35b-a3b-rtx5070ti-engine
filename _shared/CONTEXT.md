# _shared - factory constraints and reference

One job: hold stable hardware measurements, byte-verified ceilings, hard engineering constraints, and rejected levers shared by every pipeline run. Never store per-run artifacts here.

## Shelves

| File | Load when |
|---|---|
| [hardware-ceilings.md](hardware-ceilings.md) | Computing theoretical decode/prefill ceilings, VRAM fit, or KV/PLE budgets (single home; no `THEORY.md`) |
| [constraints.md](constraints.md) | Checking hard VRAM/RAM/swap caps, compiler pins, model geometry, process locks, or privacy rules |
| [rejected-levers.md](rejected-levers.md) | Planning a new experiment or model swap (prevent rerunning verified dead ends) |

Do NOT slurp all of `_shared/` blindly: each stage's `CONTEXT.md` names the exact file(s) it needs under `## Inputs`.
