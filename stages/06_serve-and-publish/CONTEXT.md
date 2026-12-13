# 06_serve-and-publish - wire qwen4-serve, verify live, and audit publish

One job: promote Stage 05 qualified champions into `best-config.json` and `bin/qwen4-serve` / `bin/qwen4-stop` (with mutual stop-hook hygiene against `qwen-serve`), verify live warmup serving, pass ICM link and privacy scans, and prepare optional user-approved GitHub/HF release artifacts.

## Inputs
- Working (this run): `../05_quality-gate/output/quality-report.md`
- Working (this run): `../03_engines-and-patches/output/patch-manifest.md`
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../map/effects/CONTEXT.md`

Do NOT load: `configs/*.json`, `stages/04_benchmark/output/ledger.jsonl`, or `stages/01`–`02`.

## Process
1. Confirm `../05_quality-gate/output/check.md` starts with `pass` and read `../../map/effects/CONTEXT.md` before editing runtime scripts or launchers.
2. Write `best-config.json`, `bin/qwen4-serve` (live VRAM auto-fit with `--vram-reserve-mib 350` on Track C and fallback to `desktop-safe` below `11.5 GiB` free VRAM, 1-token warmup, Web UI + OpenAI API, `--vision dynamic`, optional `--disk-cache`, cross-stop with `qwen-serve` without modifying `/home/para/llm-engine` or `~/.local/bin/qwen-serve`), `bin/qwen4-stop`, and `README.md`; symlink `~/.local/bin/qwen4-serve` and `~/.local/bin/qwen4-stop`.
3. Update `map/` cards and regenerate indexes (`python3 -I _tools/index.py map/objects/runtime map/objects/engines map/objects/configs map/processes`).
4. Verify live `bin/qwen4-serve` startup + 1-token warmup + `/v1/chat/completions`, then stop cleanly and verify `powerprofilesctl get == balanced`.
5. Run `python3 -I _tools/links.py` and a full privacy/secret scan across `git ls-files` (`0` tokens, `0` personal emails, `0` `box-home/`/`models/`/`engines/`). Never push to GitHub or Hugging Face without explicit user approval. Record release state in `output/release-record.md`.

## Outputs
- `release-record.md` -> `output/`
- `check.md` -> `output/`

## Check
`python3 -I _tools/links.py` exits `0`, privacy scan reports `0` secret hits, `/home/para/llm-engine` remains unmodified, live `qwen4-serve` passes warmup within `total_gpu <= 16,050 MiB` (`>= 350 MiB` free VRAM), and `powerprofilesctl get` reports `balanced`. Write `output/check.md` starting with `pass` or `fail: <why>`.
