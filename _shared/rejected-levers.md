# Rejected Levers - verified dead ends never to rerun blindly

Do not re-test any entry below unless an underlying kernel, compiler, model revision, or hardware constraint actually changes.

| Lever / Candidate | Track | Measured / Verified Outcome | Root Cause & Replacement |
| :--- | :--- | :--- | :--- |
| `nvcc 13.2.78` on `sm_120a` | Track B | `MUL_MAT` `ERR = 0.43–1.07` on `IQ1_S`/`IQ2_S`/`IQ3_S` | Confirmed Blackwell compiler miscompilation. Pin CUDA `13.0.2` in `qwen4-engine` Distrobox. |
| Eager `BF16` PLE (`38.15 GiB`) or `Basalt --ple-io ram` | Track B / C | OOM / `zram0` swap storm on `30.89 GiB` DDR5 host (`vm.swappiness=150`) | Use `ngram-IQ4_NL` (`10.73 GiB`, `+0.004 KLD` vs `Q8_0`) with `--load-mode mmap --lazy-mode on` for Track B, and `--ple-io direct` for Track C (`Basalt`). |
| `FP16`/`BF16` Gated DeltaNet recurrent state | Track B / C | Degrades PPL `8.55 -> 8.71–8.80` | Keep GDN recurrent state in `FP32` (`63.1 MiB` total — negligible VRAM). |
| `Abiray` (`b2c89d15`) & `AtomicChat` (`9e54cba7`) GGUFs | Track B | `Abiray` `IQ3_XXS` = `14.27 GiB` GPU (OOMs `14.0 GiB` cap); `AtomicChat` embeds PLE (`23–26 GiB`) & incomplete GSQ | Use `tanarchy` (`26df5ebf`), `alesha-pro` (`59f77ab1`), or `SC117` (`4c39dde1`) GSQ-RCO GGUFs. |
| `catonooka` abliterated checkpoint | Track A / B | Soft-deflects `20/30` prompts | Disqualified; use `tanarchy`/`SC117`/`alesha-pro` (or `OBLITERATUS` in Phase 2). |
| `chat_template_kwargs: {"reasoning_effort": "off"}` alone on `llama-server` | Track B | HTTP 500 (`Conflicting thinking settings: enable_thinking=true with reasoning_effort=off`) | `llama-server` injects `enable_thinking=true` by default. Always pair `{"reasoning_effort": "off", "enable_thinking": false}` / `{"reasoning_effort": "high", "enable_thinking": true}` for `llama.cpp`; top-level `"reasoning_effort": "none"|"high"` for `Basalt`. |
| `--draft-max` flag on modern `llama.cpp` | Track B | CLI flag removed upstream | Use `--spec-draft-n-max` (and comma-separated `-ot 'per_layer_token_embd=CPU,token_embd\.weight=CPU'`). |
| `DFlash2` `NVFP4`/`MXFP4` quantization in `llama.cpp` | Track B | `2.94×–3.38×` slower at `n=8` than `Q4_K` `mmq-few` (`54.84/62.96 us` vs `18.63 us`) | Keep `DFlash2` `Q4_K_M` (`229.2 MiB`) or `Q8_0` (`411.2 MiB`). |
| Static vocab-pruned draft LM head (`LLAMA_DRAFT_SHORTLIST_FILE`) | Track B | `-10%` to `-37%` crash on domain/multilingual prompts | Replaced by full-vocab 1-bit Blackwell INT8 MMA Head Proxy (`0007`, `61.57 MiB` on `D=2048`, `0%` truncation). |
| `--no-mmap` flag on modern `llama.cpp` | Track B | CLI flag removed upstream | Use `--load-mode mmap --lazy-mode on` (or `--load-mode none`). |
