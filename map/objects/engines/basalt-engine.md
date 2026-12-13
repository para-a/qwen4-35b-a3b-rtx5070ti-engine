---
type: object
cluster: engines
universe: live
status: verified
verified_date: 2026-12-13
verified_ref: main
entity: patches/basalt/UPSTREAM_BASE.txt
description: Track C native Blackwell sm_120 Basalt v0.7.2-174 engine, --ple-io direct launcher, nvfp4 KV 1M serving, and BF16 QSA KV helper
---

# basalt-engine

Track C native Blackwell `sm_120` `jesdga95/basalt` (`v0.7.2-174` @ `07664a9a18`, unmodified upstream repo) with build/launch scripts (`scripts/build_basalt.sh`, `scripts/launch_basalt.sh`) and custom packing helper (`patches/basalt/quantize_bf16_kv_proj.py`).

## Why this shape

`Basalt` achieves native Blackwell NVFP4 prefill (`14.1K tok/s` pp32k on `SC117` with `--kv nvfp4`) and custom-packed `tanarchy` GSQ-RCO `IQ3_XXS` + `incoai` DFlash2 + `--kv nvfp4` + `--vision dynamic` serving from `64K` (`282–294 tok/s`) through **native `1,048,576` (1M) context** (`3/3` needles at `524K` in `68.4s` & `986K` in `145.7s`, `6.7–7.7K tok/s` prefill, `171–216 tok/s` decode). Enforcing `--ple-io direct` by default and running `POSIX_FADV_DONTNEED` before launch and after load prevents swap thrash on `30.89 GiB` DDR5.

## Shape

- Upstream pin & notes: `patches/basalt/UPSTREAM_BASE.txt` (`07664a9a18107ba4938b1ceb0098806622f50642`) and `patches/basalt/NOTES.md`.
- Build: `scripts/build_basalt.sh:1-72` (`/usr/local/cuda-13.0/bin/nvcc`, `-DBASALT_MODELS=qwen4exp -G Ninja -DCMAKE_BUILD_TYPE=Release`).
- Launch guardrails: `scripts/launch_basalt.sh:55-350` enforces `--ple-io direct` by default (only permits `--ple-io ram` when `BASALT_ALLOW_PLE_RAM=1` and `MemAvailable >= 16,384 MiB`), injects `--health-loading 503`, passes explicit `--vram-reserve-mib` / `--ram-reserve-mib` / `--checkpoint-pool-mib` through, and runs `POSIX_FADV_DONTNEED` on model files before launch (`260-273`) and immediately once `loaded=true` (`324-338`).
- Custom pack helper: `patches/basalt/quantize_bf16_kv_proj.py:1-145` converts ISTA's 20 `BF16` QSA `attn_{k,v}.weight` tensors to `Q8_0` for `convert.py --gguf`.

Citations: `patches/basalt/UPSTREAM_BASE.txt:1-15`, `scripts/build_basalt.sh:1-72`, `scripts/launch_basalt.sh:55-350`, `patches/basalt/quantize_bf16_kv_proj.py:1-145`

## Connected to

- **owns:** `patches/basalt/`, `scripts/build_basalt.sh`, `scripts/launch_basalt.sh`
- **owned-by:** Stage 03 (`stages/03_engines-and-patches/output/patch-manifest.md`)
- **joins:** [container-box](../runtime/container-box.md), [harness-scripts](../runtime/harness-scripts.md), [champion-registry](../configs/champion-registry.md)
- **looks-like-but-is-not:** [llama-cpp-engine](llama-cpp-engine.md) (Track B GGUF engine)

## If you change this

- **Hits:** `bin/qwen4-serve` Track C modes (`fast`, `long`, `1m`, `turbo`), `--ple-io direct` swap safety, and [rebuild-engine](../../processes/rebuild-engine.md).
- **Does not hit:** Track B `llama.cpp` patches or GGUF weights.

## Surfaces

| Surface | Role |
|---|---|
| `bin/qwen4-serve` | Invokes `scripts/launch_basalt.sh` for `fast`, `long`, `1m`, and `turbo` modes |
| `qwen4-engine` Distrobox | Compiles and runs `engines/basalt/bin/basalt` |

## See

- Source: [patches/basalt/UPSTREAM_BASE.txt](../../../patches/basalt/UPSTREAM_BASE.txt)
- Source: [patches/basalt/NOTES.md](../../../patches/basalt/NOTES.md)
- Source: [scripts/launch_basalt.sh](../../../scripts/launch_basalt.sh)
