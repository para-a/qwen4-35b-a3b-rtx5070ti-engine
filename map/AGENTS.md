# System Map - Qwen4-35B-A3B RTX 5070 Ti Engine

Edit graph for agents modifying container tooling, harness scripts, CUDA kernel patches, or serving configs. Cite source files directly; this map never replaces source code.

## Where things live

| Folder | Role |
|---|---|
| `objects/` | Noun cards (`runtime/`, `engines/`, `configs/`), each with a generated `_index.md` |
| `processes/` | Verb cards for real movements (`provision-container`, `rebuild-engine`, `run-quality-gate`, `serve-mode`, `publish-github`) |
| `effects/` | Change-impact index: what to open before editing X, plus external consumers pointing in |
| `_meta/` | Closed node schema and verification rules |

## Route

| Question | Go to |
|---|---|
| What breaks if I change file or subsystem X? | [effects/CONTEXT.md](effects/CONTEXT.md) |
| How is a noun shaped and what owns it? | [objects/CONTEXT.md](objects/CONTEXT.md) |
| How does an operational movement run step by step? | [processes/CONTEXT.md](processes/CONTEXT.md) |
| How do I walk or update this map? | [CONTEXT.md](CONTEXT.md) and [_meta/schema.md](_meta/schema.md) |
| Returning to the optimization pipeline | [../AGENTS.md](../AGENTS.md) |

## Name collisions (read before opening any card)

| Product / CLI Name | Actual Component | Look-alike (Different Component!) |
|---|---|---|
| `Track B` | `llama.cpp` (`custom-rtx5070ti-qwen4`, GGUF + `ngram-IQ4_NL`) | `Track C` = `jesdga95/basalt` `v0.7.2` (`.basalt` NVFP4 & GSQ-RCO `IQ3_XXS`) |
| `llama` thinking toggle | `chat_template_kwargs: {"reasoning_effort": "off"\|"high", "enable_thinking": false\|true}` | `basalt` thinking toggle = top-level `"reasoning_effort": "none"\|"high"` |
| `qwen4-engine` | This workspace & CUDA `13.0.2` Distrobox (`/home/para/qwen4-engine`) | `qwen38-engine` = sibling untouched workspace (`/home/para/llm-engine`) |
| `qwen4-serve` / `qwen4-stop` | Stage 06 launchers for Qwen4-35B-A3B (`~/.local/bin/qwen4-*` -> `bin/qwen4-*`) | `qwen-serve` / `qwen-stop` = sibling Qwen3.8-27B launchers (NEVER modify!) |
| `Anon RSS` vs `mmap cache` | Anonymous RAM (`RssAnon+RssShmem`, `<= 24.5 GiB` base / `<= 27.0 GiB` dynamic) | Clean `mmap` file page cache (`RssFile`, reclaimable, not charged to cap) |
