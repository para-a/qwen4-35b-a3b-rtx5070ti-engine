# objects - noun clusters by editing concern

One job: route to the object card owning a runtime script, engine build/patch series, or quality/serving config. Never slurp all clusters at once.

| Cluster | Generated Index | Owns |
|---|---|---|
| `runtime/` | [_index.md](runtime/_index.md) | `container/`, `scripts/mem_probe.sh`, `power_guard.sh`, `stop_server.sh`, `gpu_lock.sh`, `gpu_microbench.py`, `bench.py` |
| `engines/` | [_index.md](engines/_index.md) | Track B `llama.cpp` patches/scripts and Track C `Basalt v0.7.2` patches/scripts |
| `configs/` | [_index.md](configs/_index.md) | `scripts/quality_gate.py`, `logs/gate_*.json`, `best-config.json`, `bin/qwen4-serve` |
