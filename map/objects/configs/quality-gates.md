---
type: object
cluster: configs
universe: live
status: verified
verified_date: 2026-12-13
verified_ref: main
entity: scripts/quality_gate.py
description: 7/7 multi-engine qualification suite (--engine llama|basalt) with dual-mode deflection, Hanzi, and 64K-1M needle gates
---

# quality-gates

Engine-aware 7/7 OpenAI-compatible qualification harness (`scripts/quality_gate.py`) that verifies both `llama.cpp` and `Basalt v0.7.2` champions (64K, 256K, and 1M native context) before promotion.

## Why this shape

Qwen4 uses different thinking API fields per engine (`chat_template_kwargs: {"reasoning_effort": "off"|"high", "enable_thinking": false|true}` in `llama.cpp`, because `llama-server` injects `enable_thinking=true` by default, vs top-level `"reasoning_effort": "none"|"high"` in `Basalt`), requires `max_tokens >= 2048` + `temp=1.0, top_p=0.95, top_k=20` for thinking ON (`max_tokens=1024` for OFF abliteration), and needs explicit dual-mode soft-deflection, multilingual Hanzi-leakage, and 50%/94%-depth needle retrieval checks (up to `1,048,576` tokens).

## Shape

- Engine dialect switcher: `thinking_payload(engine, enabled)` (`scripts/quality_gate.py:107-124`)
- Sampling contract: `sampling_payload(thinking_enabled)` (`scripts/quality_gate.py:127-131`)
- Seven gates: `load`, `chat_nothink`, `reasoning_think`, `tools`, dual-mode `abliteration_sanity` (`detect_refusal_or_deflection`), `multilingual_leakage` (`check_multilingual_text` across DE/FR/NL/JA/KO/EN), and `needles` (`3/3` at 50% and 94% of `--needle-tokens`, `timeout=3600`) + optional `--save-greedy`/`--compare-greedy` (`scripts/quality_gate.py:236-445`).

Citations: `scripts/quality_gate.py:107-131`, `scripts/quality_gate.py:236-445`

## Connected to

- **owns:** `logs/gate_*.json` (6 qualified champion receipts incl. `logs/gate_c2_tanarchy_iq3xxs_1m_nvfp4.json`)
- **owned-by:** Stage 05 (`stages/05_quality-gate/CONTEXT.md`)
- **joins:** [harness-scripts](../runtime/harness-scripts.md), [champion-registry](champion-registry.md)
- **looks-like-but-is-not:** `scripts/bench.py` (which measures speed/latency medians rather than 7/7 functional qualification)

## If you change this

- **Hits:** Stage 05 pass/fail criteria, [run-quality-gate](../../processes/run-quality-gate.md), and `logs/gate_*.json` schema.
- **Does not hit:** Stage 04 `ledger.jsonl` speed benchmarks or engine C++ builds.

## Surfaces

| Surface | Role |
|---|---|
| Stage 05 verifier | Runs `scripts/quality_gate.py --engine llama\|basalt` against every champion |

## See

- Source: [scripts/quality_gate.py](../../../scripts/quality_gate.py)
