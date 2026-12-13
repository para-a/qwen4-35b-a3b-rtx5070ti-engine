pass

Stage 04 audited (2026-12-13, incl. Wave 5 `--kv nvfp4`, `--vision dynamic`, raised dynamic VRAM/RAM headroom, & native 1M context):
- `stages/04_benchmark/output/ledger.jsonl` (`94` total runs, `65` clean `ok=true` `flags=[]` runs) and `stages/04_benchmark/output/PLAN.md` verified: all Stage 04 promoted clean runs stay `<= 14.0 GiB` VRAM and all Wave 5 clean runs (`300`–`308`) stay `<= 12.72 GiB` compute VRAM (`<= 15.0 GiB` dynamic cap, `gpu_total <= 16,050 MiB`, `0 MiB` swap), with all configs unified under `configs/` (`001`–`309`) and dead ends recorded in `_shared/rejected-levers.md`.
- Track C2 pack `models/basalt/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS.basalt` verified on disk (`30,236,549,730 B` / `28.160 GiB`, Btrfs NOCOW `C` via `lsattr -d`).
- Host hygiene verified: `powerprofilesctl get == balanced`, `0` LLM GPU compute processes running, `engines/llama.cpp`, `engines/basalt`, and `/home/para/llm-engine` all clean.
