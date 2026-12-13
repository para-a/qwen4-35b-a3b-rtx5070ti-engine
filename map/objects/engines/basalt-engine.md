---
type: object
cluster: engines
universe: live
status: verified
verified_date: 2026-12-12
verified_ref: main
entity: patches/basalt/UPSTREAM_BASE.txt
description: Track C native Blackwell sm_120 Basalt v0.7.2-174 engine, --ple-io direct launcher, and BF16 QSA KV quant helper
---

# basalt-engine

Track C native Blackwell `sm_120` `jesdga95/basalt` (`v0.7.2-174` @ `07664a9a18`, unmodified upstream repo) with build/launch scripts (`scripts/build_basalt.sh`, `scripts/launch_basalt.sh`) and custom packing helper (`patches/basalt/quantize_bf16_kv_proj.py`).

## Why this shape

`Basalt` achieves native Blackwell NVFP4 prefill (`13.8K tok/s` pp32k on `SC117`) and 100%-GPU-resident GSQ-RCO `IQ3_XXS` serving (`293.8 tok/s` OFF / `267.1` ON, `256K` `3/3` needles in `27.3s` on custom-packed `tanarchy` + `incoai` DFlash2). Enforcing `--ple-io direct` in `scripts/launch_basalt.sh` prevents OOM/swap on 30.89 GiB DDR5.

## Shape

- Upstream pin & notes: `patches/basalt/UPSTREAM_BASE.txt` (`07664a9a18107ba4938b1ceb0098806622f50642`) and `patches/basalt/NOTES.md`.
- Build: `scripts/build_basalt.sh` (`/usr/local/cuda-13.0/bin/nvcc`, `-DBASALT_MODELS=qwen4exp -G Ninja -DCMAKE_BUILD_TYPE=Release`).
- Launch guardrails: `scripts/launch_basalt.sh:55-234` strictly rejects `--ple-io ram` (`rc=2`), injects `--ple-io direct --health-loading 503 --ram-reserve-mib 8192 --checkpoint-pool-mib 512`, runs `POSIX_FADV_DONTNEED`, and auto-sizes `--vram-reserve-mib`.
- Custom pack helper: `patches/basalt/quantize_bf16_kv_proj.py` converts ISTA's 20 `BF16` QSA `attn_{k,v}.weight` tensors to `Q8_0` for `convert.py --gguf`.

Citations: `patches/basalt/UPSTREAM_BASE.txt:1-15`, `scripts/launch_basalt.sh:55-287`, `patches/basalt/quantize_bf16_kv_proj.py:1-40`

## Connected to

- **owns:** `patches/basalt/`, `scripts/build_basalt.sh`, `scripts/launch_basalt.sh`
- **owned-by:** Stage 03 (`stages/03_engines-and-patches/output/patch-manifest.md`)
- **joins:** [container-box](../runtime/container-box.md), [harness-scripts](../runtime/harness-scripts.md), [champion-registry](../configs/champion-registry.md)
- **looks-like-but-is-not:** [llama-cpp-engine](llama-cpp-engine.md) (Track B GGUF engine)

## If you change this

- **Hits:** `bin/qwen4-serve` Track C modes (`fast`, `long`, `turbo`) and `--ple-io direct` swap safety.
- **Does not hit:** Track B `llama.cpp` patches or GGUF weights.

## Surfaces

| Surface | Role |
|---|---|
| `bin/qwen4-serve` | Invokes `scripts/launch_basalt.sh` for `fast`, `long`, and `turbo` modes |
| `qwen4-engine` Distrobox | Compiles and runs `engines/basalt/bin/basalt` |

## See

- Source: [patches/basalt/UPSTREAM_BASE.txt](../../../patches/basalt/UPSTREAM_BASE.txt)
- Source: [patches/basalt/NOTES.md](../../../patches/basalt/NOTES.md)
- Source: [scripts/launch_basalt.sh](../../../scripts/launch_basalt.sh)
