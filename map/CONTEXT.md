# map - how to walk and maintain the edit graph

One job: let an editor answer "what owns X" and "what moves if I change X" in `<= 2` hops (`< 8,000` tokens), without loading the whole repo.

## Universes

| Universe | Meaning in this repo |
|---|---|
| `live` | Active production and harness path (`container/`, `scripts/`, `_shared/`, `stages/`, and Stage 03–06 outputs once verified) |
| `leftover` | Historical or superseded experiment configs retained for repro, not on the active serving path |
| `ghost` | Planned but not yet wired (e.g., deferred Phase 2 Track A `ExLlamaV3` / Colab quantizer; never implement against unbuilt targets as if wired) |

## Walking protocol
1. Start at [AGENTS.md](AGENTS.md) for name collisions.
2. Jump to [effects/CONTEXT.md](effects/CONTEXT.md) before any edit; open only the cards it names.
3. Follow `See` links directly to source files; if a card disagrees with source code, source code wins — fix the card.
4. After adding or editing cards, regenerate indexes from workspace root:
   `python3 -I _tools/index.py map/objects/runtime map/objects/engines map/objects/configs map/processes`
   and verify links: `python3 -I _tools/links.py`.
