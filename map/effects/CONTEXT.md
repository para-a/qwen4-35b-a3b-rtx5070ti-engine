# effects - change-impact index

One job: name which cards to open *before* editing a file or subsystem. Does not copy waterfalls; if this index and a card disagree, fix the card.

## If you are changing... (open these cards first)

| Target you plan to edit | Open these object & process cards |
|---|---|
| `container/Containerfile`, `setup_box.sh`, or CUDA `13.0.2` pin | [container-box](../objects/runtime/container-box.md), [provision-container](../processes/provision-container.md) |
| `scripts/mem_probe.sh`, `gpu_lock.sh`, `stop_server.sh`, or `power_guard.sh` | [harness-scripts](../objects/runtime/harness-scripts.md), [run-quality-gate](../processes/run-quality-gate.md) |
| `scripts/quality_gate.py` or `logs/gate_*.json` | [quality-gates](../objects/configs/quality-gates.md), [run-quality-gate](../processes/run-quality-gate.md) |
| Track B `llama.cpp` patches or `scripts/{build,launch}_llama.sh` | [llama-cpp-engine](../objects/engines/llama-cpp-engine.md), [rebuild-engine](../processes/rebuild-engine.md), [container-box](../objects/runtime/container-box.md) |
| Track C `Basalt` patches or `scripts/{build,launch}_basalt.sh` | [basalt-engine](../objects/engines/basalt-engine.md), [rebuild-engine](../processes/rebuild-engine.md), [container-box](../objects/runtime/container-box.md) |
| `best-config.json`, `bin/qwen4-serve`, or `bin/qwen4-stop` | [champion-registry](../objects/configs/champion-registry.md), [serve-mode](../processes/serve-mode.md), [harness-scripts](../objects/runtime/harness-scripts.md) |
| `.gitignore`, `patches/`, `README.md`, or GitHub publishing | [publish-github](../processes/publish-github.md), [../../_shared/constraints.md](../../_shared/constraints.md) |

## External consumers pointing INTO `/home/para/qwen4-engine` (backwards walk)

Nothing inside the repo lists these automatically; breaking any path below fails silently outside the repo:

| External Consumer (Outside Repo) | Hardcoded Path Inside Repo | Owning Card |
|---|---|---|
| Podman Distrobox `qwen4-engine` (`--home`) | `box-home/` *(gitignored)* | [container-box](../objects/runtime/container-box.md) |
| Podman Distrobox `qwen4-engine` (`--volume`) | `/home/para/qwen4-engine` root | [container-box](../objects/runtime/container-box.md) |
| Btrfs NOCOW (`chattr +C`) weights & optional NVMe `--disk-cache` | `models/`, `models/conv-cache/` *(gitignored)* | [container-box](../objects/runtime/container-box.md) |
| Host PATH symlinks `~/.local/bin/qwen4-serve` & `qwen4-stop` | `bin/qwen4-serve`, `bin/qwen4-stop` | [champion-registry](../objects/configs/champion-registry.md) |
| Local clients & browser bookmarks | `http://127.0.0.1:8000/` & `/v1` | [champion-registry](../objects/configs/champion-registry.md) |
| Public GitHub remote (`origin`) | `https://github.com/para-a/qwen4-35b-a3b-rtx5070ti-engine` | [publish-github](../processes/publish-github.md) |
