---
type: process
status: verified
consumes: [../objects/configs/champion-registry.md, ../objects/engines/basalt-engine.md, ../objects/engines/llama-cpp-engine.md]
produces: [../objects/configs/champion-registry.md]
description: Audit privacy/links and push clean patches, configs, scripts, and ICM docs to GitHub
---

# publish-github

Verifies zero leaked secrets/binaries, checks all ICM relative links and indexes, and pushes `main` to `https://github.com/para-a/qwen4-35b-a3b-rtx5070ti-engine` (GitHub-only; model weights remain local-only).

## Input -> Movement -> Output

Takes local workspace edits (launchers, configs, patches, ICM docs) -> regenerates `_index.md` files via `_tools/index.py` -> validates every relative link and stage contract via `_tools/links.py` -> audits all `git ls-files` for secrets, personal emails, private IPs, binaries, and excluded paths (`box-home/`, `models/`, `engines/`) -> commits as `para-a <para-a@users.noreply.github.com>` -> pushes `origin main`.

## Why this shape

`box-home/` stores Hugging Face tokens and shell state, and `models/` holds ~113 GiB of local weights. Running `.gitignore` enforcement + automated secret/binary scanning + `_tools/links.py` before every push prevents credential leaks, oversized pushes, and broken ICM graphs.

## Steps

1. Re-export any new commits from `engines/llama.cpp` into `patches/llama.cpp/` (`git format-patch`).
2. Regenerate map indexes: `python3 -I _tools/index.py map/objects/runtime map/objects/engines map/objects/configs map/processes`.
3. Validate ICM link/input graph: `python3 -I _tools/links.py`.
4. Audit all tracked files (`git ls-files`) for secrets, personal emails, private IPs, binary blobs, or excluded paths (`box-home/`, `models/`, `engines/`, `.env`).
5. Commit as `para-a <para-a@users.noreply.github.com>` and run `git push origin main`.

## If you change this

- **Hits:** Public GitHub repository `para-a/qwen4-35b-a3b-rtx5070ti-engine` and `.gitignore` rules.
- **Does not hit:** Local live inference server, container runtime, or sibling `/home/para/llm-engine`.

## Surfaces

- `gh` / `git` (`origin` -> `https://github.com/para-a/qwen4-35b-a3b-rtx5070ti-engine.git`)
- `_tools/links.py` & `_tools/index.py`

## See

- Objects: [champion-registry](../objects/configs/champion-registry.md), [llama-cpp-engine](../objects/engines/llama-cpp-engine.md), [basalt-engine](../objects/engines/basalt-engine.md)
- Source: [.gitignore](../../.gitignore), [_shared/constraints.md](../../_shared/constraints.md)
