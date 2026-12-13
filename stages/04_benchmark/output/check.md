pass

Stage 04 independently audited (2026-12-12):
- `stages/04_benchmark/output/ledger.jsonl` (`85` total runs, `58` clean `ok=true` `flags=[]` runs) and `stages/04_benchmark/output/PLAN.md` verified: `0` promoted clean runs exceed `14.0 GiB` VRAM, all decode A/B runs use `>= 6` diverse prompts median (only long-context needle runs `025`/`026`/`028`/`034` use single long prompts), Thinking OFF and Thinking ON reported separately, and confirmed dead ends logged in `_shared/rejected-levers.md`.
- Track C2 pack `models/basalt/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS.basalt` verified on disk (`30,236,549,730 B` / `28.160 GiB`, Btrfs NOCOW `C` via `lsattr -d`).
- Host hygiene verified: `powerprofilesctl get == balanced`, `0` GPU compute processes running, `engines/llama.cpp`, `engines/basalt`, and `/home/para/llm-engine` all have clean `git status`, `cgroup_swap = 0 MiB`.
