pass

Stage 05 formal idle-host 7/7 qualification complete (2026-12-12):
- All 5 champion candidates passed `scripts/quality_gate.py` (`gate_rc=0`, `7/7` gates) under per-run `scripts/gpu_lock.sh` with `scripts/mem_probe.sh` `ok=true`, `VRAM <= 14.0 GiB`, `anon_rss <= 24.5 GiB`, and `cgroup_swap = 0 MiB`:
  1. Track C2 Basalt `tanarchy IQ3_XXS + incoai DFlash2` 64K (`13,618 MiB`, `3/3` needles @ 32K/62K, `6/6` multilingual, `6/6` abliteration)
  2. Track C2 Basalt `tanarchy IQ3_XXS + incoai DFlash2` 256K (`13,622 MiB`, `3/3` needles @ `131,259` & `246,449` tok in `14.7s`/`27.3s`, `0` swap)
  3. Track B `llama.cpp` `tanarchy Q2_K_XL` MTP `k=2` + `1bProxy=128` 64K (`14,072 MiB`, `2.64s` boot, `3/3` needles, `0` swap)
  4. Track B `llama.cpp` `tanarchy IQ2_S` MTP `k=2` + `1bProxy=128` + `LLAMA_KV_MMAP_DIR` 64K (`12,684 MiB` heavy-desktop safe, `3/3` needles, `0` swap)
  5. Track C1 Basalt `SC117` NVFP4 MTP 64K (`13,574 MiB`, `3/3` needles in `2.75s`/`3.60s`, `0` swap; `ja` Hanzi caveat documented vs `tanarchy`)
- `powerprofilesctl get == balanced`, `0` GPU processes remain, `/home/para/llm-engine` untouched.
