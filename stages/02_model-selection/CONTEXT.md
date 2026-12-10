# 02_model-selection - audit Hub repos, lock SHAs, and verify downloads

One job: audit live Hugging Face repositories for Track B (GSQ-RCO GGUF + PLE + DFlash2) and Track C (Basalt `.basalt` packs), confirm disk and VRAM/RAM budgets, lock commit SHAs, download approved weights into NOCOW `models/`, and verify every checksum with `hf cache verify`.

## Inputs
- Working (this run): `../01_environment/output/env-report.md`
- Reference (every run): `../../_shared/constraints.md`
- Reference (every run): `../../_shared/hardware-ceilings.md`
- Reference (every run): `../../_shared/rejected-levers.md`

Do NOT load: `stages/03`–`06`, `configs/`, `patches/`, or `logs/`.

## Process
1. Confirm `../01_environment/output/check.md` starts with `pass` and `models/` has Btrfs NOCOW (`C`).
2. Query live HF Hub metadata (`hf models info`, `hf models card`, `hf models list --tree`) for `tanarchy`, `alesha-pro`, `SC117`, `ISTA-DASLab`, `gufo-org`/`RadixArk`/`incoai` DFlash2, `LPFchan` v3.2, and Track C `Basalt` packs (`SC117` NVFP4 and `raghualgt` GSQ-RCO `IQ3_XXS`).
3. Verify total download size fits free disk on `/home` and every selected quant fits `VRAM <= 14.0 GiB` and `RAM <= 24.5 GiB` (`SwapUsed <= 64 MiB`).
4. Write exact pinned commit SHAs, filenames, byte sizes, and selection rationale to `output/model-selection.md`.
5. Download pinned artifacts via `hf download --revision <sha>` into `models/{gguf,basalt,dflash2}/` and verify checksums via `hf cache verify`.

## Outputs
- `model-selection.md` -> `output/`
- `check.md` -> `output/`

## Check
`output/model-selection.md` lists pinned SHAs and byte sizes matching VRAM/RAM/disk budgets, all downloaded artifacts pass `hf cache verify`, and no HF token was logged or committed. Write `output/check.md` starting with `pass` or `fail: <why>`.
