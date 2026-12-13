# Stage 02 — Live Hugging Face Hub Model Audit & Weight Manifest

- **Audit date (UTC):** `2026-12-09` (downloads finalized & verified `2026-12-11T19:26:50Z`)
- **Tooling:** `/home/para/.local/bin/hf` (`huggingface_hub v2.6.0`), authenticated account `para-a` (credentials stored strictly outside git in `~/.cache/huggingface` and gitignored `box-home/.cache/huggingface/`; zero tokens written here or to repo).
- **Stage 01 Gate:** `stages/01_environment/output/check.md` = `pass`; Btrfs NOCOW (`chattr +C`) verified via `lsattr` on `/home/para/qwen4-engine/models/{gguf,basalt,dflash2}` and every downloaded weight file.
- **Target hardware caps:** RTX 5070 Ti `sm_120` (`<= 14.0 GiB` model VRAM cap; `16,303 MiB` total GDDR7), Ryzen 7 9850X3D (`30.89 GiB` DDR5, `<= 24.5 GiB` anon RSS cap, `cgroup_swap <= 64 MiB` under CachyOS `vm.swappiness=150` + `zram0`), Crucial T705 Btrfs NOCOW.

---

## 1. Pinned Hugging Face Revisions (Live-Verified)

| Role | Hugging Face Repository | Pinned Commit SHA (`--revision`) | Last Modified (UTC) | `2026-12-07` MTP (`e45bb952`) | Hanzi Fix (`LPFchan` v3.2) | Final Status |
| :--- | :--- | :--- | :--- | :---: | :---: | :--- |
| **Track B Primary (GSQ-RCO)** | `tanarchy/Qwen4-35B-A3B-Uncensored-GSQ-RCO-GGUF` | `26df5ebf9e55cadc171426085f9344b3d7e6939d` | `2026-12-08T09:06:53Z` | Yes | Baked (`output.weight`) | **Verified** (`IQ2_S`, `Q2_K_XL`, `IQ3_XXS`) |
| **Track B Shared PLE (`IQ4_NL`) + #2 Backup** | `alesha-pro/Qwen4-35B-A3B-GSQ-RCO-Uncensored-GGUF` | `59f77ab10d7e4ff89294806b0c9d2ca3ab705487` | `2026-12-07T19:00:28Z` | Pre-sync* (`patch_mtp.py` if used) | Separate (`--lora`) | **Verified** (`ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf`) |
| **Track B #3 Backup** | `SC117/Qwen4-35B-A3B-abliterated-GSQ-RCO-GGUF` | `4c39dde13d1b3a25f31e68e5464f377631d808e3` | `2026-12-07T17:53:42Z` | Yes (`30/30` grafted) | Separate (`--lora`) | Metadata audited (backup only) |
| **Track B Upstream Reference** | `ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF` | `5ad37d0645bfce69cab202c1077fad1243e25bed` | `2026-12-08T09:39:40Z` | Yes + `patch_mtp.py` | No | Metadata audited (official reference) |
| **Track B #4 Backup** | `OS-Software/Qwen4-35B-A3B-Uncensored-Heretic-v2-GGUF` | `9453bed061d2ff6e46a0546c129c7469c18dee45` | `2026-12-06T20:16:26Z` | No (patchable) | Separate (`--lora`) | Metadata audited (backup only) |
| **DFlash2 RadixArk (Gufo GGUF)** | `gufo-org/Qwen4-35B-A3B-DFlash2-GGUF` | `66d7eb473e4a26ce6331e7cf78a2551b439e341a` | `2026-12-07T17:11:41Z` | N/A (drafter) | N/A | **Verified** (`Q4_K_M`) |
| **DFlash2 RadixArk (Mainline GGUF Q4_K_M + Q8_0)** | `foobarbif/Qwen4-35B-A3B-B70-GGUF` | `7a6dceccab8daface7a332ae9aa038e2168eb677` | `2026-12-09T06:31:39Z` | N/A (drafter) | N/A | **Verified** (`Q4_K_M` + `Q8_0`) |
| **DFlash2 RadixArk (Mainline GGUF Q8_0 ref)** | `foobarbif/Qwen4-35B-A3B-DFlash2-GGUF` | `90c21e219ee542ceaf02bb5e55adaf34688e7c56` | `2026-12-09T01:34:39Z` | N/A (drafter) | N/A | **Cross-verified** (`Q8_0` SHA-256 identical to `B70-GGUF`) |
| **DFlash2 Inco AI Long-Ctx (Mainline GGUF)** | `foobarbif/incoai-Qwen4-35B-A3B-DFlash2-GGUF` | `7e270957d5d36ccf73e4fce9814a2575bc881e23` | `2026-12-09T02:25:54Z` | N/A (drafter) | N/A | **Verified** (`Q4_K_M` + `Q8_0`) |
| **DFlash2 Inco AI Long-Ctx (HF BF16)** | `incoai/Qwen4-35B-A3B-DFlash2` | `c5a9152602aa9af9165e518f1df3aa09688217fe` | `2026-12-08T09:58:30Z` | N/A (drafter) | N/A | **Verified** (`config.json` + `model.safetensors`) |
| **DFlash2 RadixArk (HF BF16 ref)** | `RadixArk/Qwen4-35B-A3B-Dflash2` | `162f0a55c9d0649a91eaf7d4514df15f6c5c95c8` | `2026-12-07T14:26:09Z` | N/A (drafter) | N/A | Metadata audited (upstream reference) |
| **Multilingual Fix LoRA (v3.2)** | `LPFchan/Qwen4-35B-A3B-Multilingual-Fix-LoRA` | `b34eb577a3a488f593a992c8f7a2f82cbf940a67` | `2026-12-08T04:04:18Z` | Inherits `output.weight` | Reference v3.2 | **Verified** (`qwen4-35b-a3b-multilingual-fix.gguf`) |
| **Track C1 Basalt (NVFP4 + DFlash2)** | `SC117/Qwen4-35B-A3B-abliterated-Basalt` | `7128ed3fd8ca1e1de5fda770f5a7eaeadaf0f41c` | `2026-12-09T12:22:19Z` | Yes (`±0 B` synced) | No (EN/prefill tier; `ja` leak confirmed) | **Verified** (`Qwen4-35B-A3B-abliterated-NVFP4.basalt`) |
| **Track C2 Basalt (Superseded — Aborted)** | `raghualgt/Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-abliterated-Basalt` | `f984c69ed99c7d3eacc4a2f9db9c3c557ffcb5ab` | `2026-12-07T09:09:16Z` | Pre-sync† (no DFlash2) | No | **Aborted / Superseded** (see Section 2.4) |

*\*`alesha-pro` shard-1 `IQ3_XXS` (`187f5736...`, uploaded `2026-12-07T19:00:28Z`) differs in SHA-256 from `ISTA-DASLab`'s `2026-12-08` MTP-synced `IQ3_XXS` (`6c9edd5e...`); apply `ISTA-DASLab/mtp-patch/patch_mtp.py` + `mtp-patch-20261207.bin` if ever switching to `alesha-pro`.*  
*†`raghualgt` (`2026-12-07T09:09:16Z`) packed `SC117`'s `IQ3_XXS` shard-1 prior to `SC117`'s `17:53Z` MTP graft (`2904df73...` vs `8c10000e...`) and omits both DFlash2 and `LPFchan` v3.2.*

---

## 2. Selection Rationale & Key Audit Discoveries

1. **Track B Primary (`tanarchy` GSQ-RCO `IQ2_S`, `Q2_K_XL`, `IQ3_XXS`):**
   - Only `54 / 911` tensors modified (`53` dense writers `L8–34` + `output.weight` for baked `LPFchan` v3.2); **`0 / 10,240` routed experts modified** (`93.3%` GPU bytes identical to `ISTA-DASLab`), preserving GSQ-RCO quality across all 3 sub-14 GiB tiers (`IQ3_S` excluded: `14.06+ GiB` GPU backbone exceeds the `14.0 GiB` VRAM cap).
   - Cross-repo byte parity verified: `tanarchy`, `ISTA-DASLab`, `alesha-pro`, and `SC117` have **exact byte-identical shard-1 sizes** (`IQ2_S`: `13,386,391,840 B`, `Q2_K_XL`: `14,462,927,136 B`, `IQ3_XXS`: `15,537,914,144 B`).
   - **Shard-2 symlink requirement verified:** `tanarchy` shard-1 files (`*-00001-of-00002.gguf`) require matching `*-00002-of-00002.gguf` split files in `models/gguf/` for automatic `llama.cpp` discovery (or explicit `--ple`). Confirmed `alesha-pro`'s `ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf` (`11,520,258,240 B`, `10.729 GiB`, `split.no=1, split.count=2`) is byte-for-byte identical (`sha256=419b93856e79a6f2...`) to `OS-Software`'s `*-00002-of-00002.gguf`. Relative symlinks are created and verified for all three `tanarchy` tiers.
   - **Early Stage 05 confirmation:** Independent `quality_gate.py` audit on `tanarchy Q2_K_XL` confirmed **3/3 Thinking-HIGH abliteration PASS** (`0` refusals, `0` soft deflections, `3/3` coding checks) and **6/6 `multilingual_leakage` PASS** (`0` Hanzi leakage across `de/fr/nl/ja/ko/en`), validating baked `LPFchan` v3.2 and confirming no Track B weight swap is needed.
2. **DFlash2 Drafters (Live Discovery of Pre-Converted Mainline `llama.cpp` GGUFs):**
   - Audited `gufo-org/Qwen4-35B-A3B-DFlash2-GGUF` (`Q4_K_M`, `240,356,608 B`, converted with Gufo's `convert_dflash2.py`, setting `dflash.target_feature = hc_mixed`).
   - **Live Hub search discovered ready-to-run mainline `llama.cpp` GGUFs** published `2026-12-09`:
     - `foobarbif/incoai-Qwen4-35B-A3B-DFlash2-GGUF` (`7e270957...`): mainline `llama.cpp` (`218c576`) `Q4_K_M` (`229.22 MiB`) and `Q8_0` (`411.15 MiB`) of Inco AI's long-context DFlash2 (already outperformed RadixArk in Stage 04: `271.3` vs `229.9 tok/s` @ 64K and `203.3` vs `190.9 tok/s` @ 128K).
     - `foobarbif/Qwen4-35B-A3B-B70-GGUF` (`7a6dcecc...`): mainline `llama.cpp` `Q4_K_M` (`229.22 MiB`) and `Q8_0` (`411.15 MiB`, SHA-256 identical to `foobarbif/Qwen4-35B-A3B-DFlash2-GGUF` `90c21e21...`) of RadixArk DFlash2.
   - Raw `incoai/Qwen4-35B-A3B-DFlash2` HF safetensors (`753.71 MiB`) are also verified in `models/dflash2/incoai-hf/` for native `Basalt` `convert.py --gguf` packing (`dflash2_record()` verified clean).
3. **Multilingual Fix LoRA (`LPFchan` v3.2, `17.67 MiB`):**
   - Already baked into `tanarchy`; verified in `models/gguf/lora/` as a `17.67 MiB` backup artifact.
4. **Track C Basalt Packs (`SC117` NVFP4 Kept; `raghualgt` Aborted & Superseded by Custom `tanarchy` `IQ3_XXS` + `incoai` Pack):**
   - **C1 (`SC117` NVFP4, `32.023 GiB`):** Self-contained NVFP4 experts (PCIe5 adaptive streaming), `int8` dense/head, `IQ4_NL` PLE, Vision, `2026-12-07` MTP, and RadixArk DFlash2; verified `357.2 tok/s` median decode and `13,824 tok/s` pp32k on RTX 5070 Ti 16 GB. Early Stage 05 gate confirmed `3/3` Thinking-HIGH abliteration and `3/3` 64K needles, with a real `ja` Simplified-Hanzi leak (`发生时`, not resolved by `--script-filter auto`).
   - **C2 Strategic Pivot (Coordinator Decision):** Because `raghualgt/Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-abliterated-Basalt` is built from `SC117` (inheriting the same `ja` Hanzi leakage without `LPFchan` v3.2, plus pre-Dec-7 MTP and no DFlash2), whereas `tanarchy` passed both Thinking-HIGH abliteration and `6/6` `multilingual_leakage` and `Basalt` `tools/convert/convert.py --gguf --sections-from SC117.basalt` dry-ran cleanly with `0` mixed `gate!=up` layers, the `raghualgt` download was **aborted and its partial file deleted** (saving `27.933 GiB` disk). Track C2 will instead be packed locally by Track C from our verified `tanarchy` `IQ3_XXS` GGUF + `incoai-hf` DFlash2 + `SC117` auxiliary sections for a **100%-GPU-resident, Dec-7 MTP, DFlash2-enabled, Hanzi-clean `.basalt` pack**.

---

## 3. Acquired & Verified Weight Manifest (Exact Bytes & LFS SHA-256)

| Local Path (under `/home/para/qwen4-engine/models/`) | Source Repo @ Revision | Exact Bytes | Size | LFS SHA-256 | NOCOW |
| :--- | :--- | ---: | ---: | :--- | :---: |
| `gguf/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ2_S-00001-of-00002.gguf` | `tanarchy/...` @ `26df5ebf` | `13,386,391,840` | `12.467 GiB` | `ac44ba5a18767b2819ec4a93bd5720bf21018af78c55814d7a19ecdb121b7f7b` | `C` |
| `gguf/Qwen4-35B-A3B-Uncensored-GSQ-RCO-Q2_K_XL-00001-of-00002.gguf` | `tanarchy/...` @ `26df5ebf` | `14,462,927,136` | `13.470 GiB` | `b3ad947035bf3a1ea30cde6b7678ed666caad1f53494633ff781037fd81d58ed` | `C` |
| `gguf/Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf` | `tanarchy/...` @ `26df5ebf` | `15,537,914,144` | `14.471 GiB` | `5f8f7c042ba06625c710f8562945a04e83de39103c0b16a5b46d7c769454dbe2` | `C` |
| `gguf/ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf` | `alesha-pro/...` @ `59f77ab1` | `11,520,258,240` | `10.729 GiB` | `419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4` | `C` |
| `gguf/lora/qwen4-35b-a3b-multilingual-fix.gguf` | `LPFchan/...` @ `b34eb577` | `18,527,744` | `17.67 MiB` | `b126f7b39ce909caab34ba9ab9eb5eb5d69d360bbd56f5367326f49e48979554` | `C` |
| `dflash2/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf` | `gufo-org/...` @ `66d7eb47` | `240,356,608` | `229.22 MiB` | `a03cca1d7211e663fd032689fe8c128c7d7e8cb47f19632747875fa75cee0cac` | `C` |
| `dflash2/dflash2-Qwen4-35B-A3B-Q4_K_M.gguf` | `foobarbif/...B70-GGUF` @ `7a6dcecc` | `240,357,408` | `229.22 MiB` | `91d2e9bee27dc2f275d4c162226c905a626bdad588bcb052b8d7d686c951e532` | `C` |
| `dflash2/dflash2-Qwen4-35B-A3B-Q8_0.gguf` | `foobarbif/...B70-GGUF` @ `7a6dcecc` (= `...DFlash2-GGUF` @ `90c21e21`) | `431,124,512` | `411.15 MiB` | `1e439e77bc50babc765e0797434f5b30856005e05d64ad2ce21759bc5409704a` | `C` |
| `dflash2/incoai-dflash2-Qwen4-35B-A3B-Q4_K_M.gguf` | `foobarbif/incoai-...` @ `7e270957` | `240,357,504` | `229.22 MiB` | `63ab0927ffc83b768888c481a9a30bef86b0f8fc4b9208e43cc41e1b11881dbd` | `C` |
| `dflash2/incoai-dflash2-Qwen4-35B-A3B-Q8_0.gguf` | `foobarbif/incoai-...` @ `7e270957` | `431,124,608` | `411.15 MiB` | `3e70d2780128a34add6a43692abc4e9dd2bf40bccfdd60b9d603cdd7b23eb21a` | `C` |
| `dflash2/incoai-hf/config.json` | `incoai/...` @ `c5a91526` | `2,072` | `2.02 KiB` | *(git blob, verified via `hf cache verify`)* | `C` |
| `dflash2/incoai-hf/model.safetensors` | `incoai/...` @ `c5a91526` | `790,326,328` | `753.71 MiB` | `9b707b7f542bedc150929ccaa303f1d9a86214d9ea8dabdb24f09189373881a1` | `C` |
| `basalt/Qwen4-35B-A3B-abliterated-NVFP4.basalt` | `SC117/...-Basalt` @ `7128ed3f` | `34,384,266,513` | `32.023 GiB` | `75c5399dafda59944137ffc470882b0e9fb006957697ee32deadefb84ed36edf` | `C` |

**Verified Shard-2 Symlinks in `models/gguf/`:**
- `Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ2_S-00002-of-00002.gguf -> ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf`
- `Qwen4-35B-A3B-Uncensored-GSQ-RCO-Q2_K_XL-00002-of-00002.gguf -> ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf`
- `Qwen4-35B-A3B-Uncensored-GSQ-RCO-IQ3_XXS-00002-of-00002.gguf -> ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf`

---

## 4. Audited Backup & Reference Artifacts (Metadata Only — Not Downloaded)

| Repo @ Revision | File | Exact Bytes | Size | LFS SHA-256 | Notes |
| :--- | :--- | ---: | ---: | :--- | :--- |
| `alesha-pro/...` @ `59f77ab1` | `Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf` | `15,537,914,144` | `14.471 GiB` | `187f5736fdbb6e5a9446ac3b84f3f161a5c031fb29ebd0d413d62b7ed3d5457d` | 0-drift backup (needs `patch_mtp.py`) |
| `alesha-pro/...` @ `59f77ab1` | `qwen4-35b-a3b-cvec-nht.gguf` | `321,376` | `313.84 KiB` | `71a74c303acf736f3b8c04938e124d55dc50465afdefa0a04d90c9c752121c55` | `--cvec-mode project` L1–39 orthogonal vector |
| `SC117/...GSQ-RCO-GGUF` @ `4c39dde1` | `Qwen4-35B-A3B-GSQ-RCO-IQ2_S-abliterated-00001-of-00002.gguf` | `13,386,391,840` | `12.467 GiB` | `e3a5937bda38d3fed42c6897b32abb40c56faf837e9403c5be98881319bd0c38` | #3 backup (`IQ2_S`, Dec 7 MTP synced) |
| `SC117/...GSQ-RCO-GGUF` @ `4c39dde1` | `Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-abliterated-00001-of-00002.gguf` | `15,537,914,144` | `14.471 GiB` | `8c10000e08a4c97def0fdddf0aeda3bb9c801c832eb256d56aee03c0b5e4b4f3` | #3 backup (`IQ3_XXS`, Dec 7 MTP synced) |
| `ISTA-DASLab/...` @ `5ad37d06` | `ngram/Qwen4-35B-A3B-ngram-Q8_0.gguf` | `21,760,487,616` | `20.266 GiB` | `537fac733dd303202d4d13e517fd27eb0726b4e6452a45ae6540fa5db067ba0e` | Optional Stage 04 Lever 1 PLE A/B (tight on 32 GB RAM) |
| `ISTA-DASLab/...` @ `5ad37d06` | `ngram/Qwen4-35B-A3B-ngram-BF16.gguf` | `40,960,917,696` | `38.148 GiB` | `7acac59cc1bc60d702b85cb99bee81f9912a011b91e6051f836af5d45f70ad49` | Exceeds 30.89 GiB host RAM if eagerly resident |
| `ISTA-DASLab/...` @ `5ad37d06` | `mtp-patch/mtp-patch-20261207.bin` + `patch_mtp.py` | `486,792,192` | `464.24 MiB` | `05cb20f2a2d2b78535ddf8fdd2a3463feb179c9904f117d1584dd90516bfad7f` | Official Dec 7 `e45bb952` MTP graft |
| `OS-Software/...` @ `9453bed0` | `Qwen4-35B-A3B-Uncensored-Heretic-v2-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf` | `15,537,914,144` | `14.471 GiB` | `8ba2960cfbbfc52f806a43d980c76d02d70347b51e72ce7c5556bb0ca091aa7d` | #4 backup (needs `patch_mtp.py`) |
| `RadixArk/...` @ `162f0a55` | `model.safetensors` | `790,326,352` | `753.71 MiB` | `50dd263ecee4e8e8ec26c1a7c3d3b9630450305483c35cad2f4b60cb7ad3dc9d` | Upstream BF16 RadixArk DFlash2 source |
| `raghualgt/...-Basalt` @ `f984c69e` | `Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-abliterated.basalt` | `29,993,277,821` | `27.933 GiB` | `99aab867907b4c5de44379e5889889e05c422881235f152a55afebac7f2c737e` | Aborted; superseded by custom `tanarchy` `IQ3_XXS` `.basalt` |

---

## 5. Disk, VRAM & RAM Budget Verification

### Disk Budget (`/home` Crucial T705 Btrfs NOCOW)
- **Pre-download available:** `328,667,762,688 B` (`306.096 GiB`)
- **Track B GGUF + PLE + LoRA (`models/gguf/`):** `54,926,019,104 B` (`51.154 GiB`)
- **DFlash2 drafters (`models/dflash2/`):** `2,373,649,040 B` (`2.211 GiB`)
- **Track C Basalt (`models/basalt/`):** `34,384,266,513 B` (`32.023 GiB`; `raghualgt` aborted & partial deleted)
- **Total acquired Stage 02 payload:** **`91,683,934,657 B` (`85.388 GiB`, `86 GiB` allocated in `models/`)**
- **Post-download free space on `/home` (`df -h /home`):** **`209 GiB` available** (`59%` used; leaves ample headroom for custom `~28 GiB` `tanarchy` `IQ3_XXS` `.basalt` pack + logs).

### VRAM Budget (`<= 14.0 GiB` Model Cap, `16,303 MiB` GPU Total)
Constants verified from exact shard/tensor dimensions:
- CPU-only `token_embd.weight` (`248,320 × 2048 × BF16`): `1,017,118,720 B` (`0.9473 GiB`, `0` VRAM)
- `blk.40` MTP (`Q4_K` + `BF16` indexer): `486,792,192 B` (`0.4534 GiB`, skipped automatically by `llama.cpp` when `--spec-type draft-dflash2` is active)
- `DFlash2 Q4_K_M`: `240,356,608–240,357,504 B` (`0.2238 GiB` / `229.22 MiB`); `DFlash2 Q8_0`: `431,124,512–431,124,608 B` (`0.4015 GiB` / `411.15 MiB`)
- GGUF metadata/header overhead: `~0.010 GiB` (non-VRAM)

| Model / Tier | Shard-1 File Size | GPU Backbone | `+DFlash2 Q4_K_M` | `+DFlash2 Q8_0` | `+MTP blk.40` | Plan VRAM Cap (`<= 14.0 GiB`) |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: |
| `tanarchy IQ2_S` (2.75 bpw) | `12.467 GiB` | `11.056 GiB` | `11.280 GiB` | `11.458 GiB` | `11.510 GiB` | **PASS** (`2.49–2.94 GiB` free) |
| `tanarchy Q2_K_XL` (3.00 bpw) | `13.470 GiB` | `12.059 GiB` | `12.283 GiB` | `12.461 GiB` | `12.512 GiB` | **PASS** (`1.49–1.94 GiB` free) |
| `tanarchy IQ3_XXS` (3.25 bpw) | `14.471 GiB` | `13.060 GiB` | `13.284 GiB` | `13.462 GiB` | `13.513 GiB` | **PASS** (`0.49–0.94 GiB` free) |
| `tanarchy IQ3_S` (3.50 bpw) | `15.473 GiB` | `14.062 GiB` | `14.286 GiB` | `14.464 GiB` | `14.515 GiB` | **EXCLUDED** (exceeds `14.0 GiB`) |
| `SC117 NVFP4 .basalt` | `32.023 GiB` (single pack) | Adaptive PCIe5 streaming (`12.34–13.28 GiB` live) | Embedded | — | Embedded | **PASS** (verified on RTX 5070 Ti 16 GB) |
| Custom `tanarchy IQ3_XXS .basalt` *(Stage 03/04)* | `~28 GiB` (packed locally) | `11.28 GiB` experts + `2.06 GiB` dense/hc8 (`100%` resident) | `incoai-hf` | — | Embedded (`0.27 GiB`) | **PASS** (`--kv int8 --kv-resident 20480`) |

### RAM & Swap Budget (`<= 24.5 GiB` Anon RSS, `cgroup_swap <= 64 MiB`)
- **Track B (`llama.cpp`):** `token_embd.weight` (`0.947 GiB`) + `ngram-IQ4_NL` (`10.729 GiB` lazy `mmap` clean page cache, `0` VRAM) + engine buffers (`~1–2 GiB`) verified at `1.07–1.59 GiB` anon RSS and `0–6 MiB` `cgroup_swap` during Stage 03/04 live runs.
- **Track C (`Basalt`):** `--ple-io direct` strictly enforced via `scripts/launch_basalt.sh`, verified at `11.24–12.18 GiB` anon RSS and `0–6 MiB` `cgroup_swap` during Stage 03/04 live runs.

---

## 6. Download & Checksum Verification Receipts (`2026-12-11T19:26:50Z`)

All 9 acquired repository revisions passed `hf cache verify --revision <pinned_sha> --local-dir <dir>` with exit code `0`:

```text
repo_id=tanarchy/Qwen4-35B-A3B-Uncensored-GSQ-RCO-GGUF      rev=26df5ebf9e55cadc171426085f9344b3d7e6939d checked=3 path=/home/para/qwen4-engine/models/gguf
repo_id=alesha-pro/Qwen4-35B-A3B-GSQ-RCO-Uncensored-GGUF    rev=59f77ab10d7e4ff89294806b0c9d2ca3ab705487 checked=1 path=/home/para/qwen4-engine/models/gguf
repo_id=LPFchan/Qwen4-35B-A3B-Multilingual-Fix-LoRA         rev=b34eb577a3a488f593a992c8f7a2f82cbf940a67 checked=1 path=/home/para/qwen4-engine/models/gguf/lora
repo_id=gufo-org/Qwen4-35B-A3B-DFlash2-GGUF                 rev=66d7eb473e4a26ce6331e7cf78a2551b439e341a checked=1 path=/home/para/qwen4-engine/models/dflash2
repo_id=foobarbif/Qwen4-35B-A3B-B70-GGUF                    rev=7a6dceccab8daface7a332ae9aa038e2168eb677 checked=2 path=/home/para/qwen4-engine/models/dflash2
repo_id=foobarbif/Qwen4-35B-A3B-DFlash2-GGUF                rev=90c21e219ee542ceaf02bb5e55adaf34688e7c56 checked=1 path=/home/para/qwen4-engine/models/dflash2
repo_id=foobarbif/incoai-Qwen4-35B-A3B-DFlash2-GGUF         rev=7e270957d5d36ccf73e4fce9814a2575bc881e23 checked=2 path=/home/para/qwen4-engine/models/dflash2
repo_id=incoai/Qwen4-35B-A3B-DFlash2                        rev=c5a9152602aa9af9165e518f1df3aa09688217fe checked=2 path=/home/para/qwen4-engine/models/dflash2/incoai-hf
repo_id=SC117/Qwen4-35B-A3B-abliterated-Basalt              rev=7128ed3fd8ca1e1de5fda770f5a7eaeadaf0f41c checked=1 path=/home/para/qwen4-engine/models/basalt
```

- **Btrfs NOCOW (`lsattr`):** `C` confirmed on all 12 weight files and `models/{,gguf,basalt,dflash2}`.
- **Shard-2 Symlinks:** All 3 `tanarchy` `*-00002-of-00002.gguf` symlinks verified pointing to `ngram/Qwen4-35B-A3B-ngram-IQ4_NL.gguf` (`11,520,258,240 B`).
- **Privacy & Isolation:** `0` HF tokens logged or committed; `/home/para/llm-engine`, `engines/`, `patches/`, and `scripts/` untouched.
