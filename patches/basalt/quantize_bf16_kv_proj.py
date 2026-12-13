#!/usr/bin/env python3
"""Convert BF16 attn_k.weight / attn_v.weight in a GGUF-derived qwen4exp .basalt pack to Q8_0
so Basalt's verify graph serves all QSA projections natively (w->native_data != nullptr).
Every other section and tensor is copied byte-for-byte. Keeps upstream engines/basalt clean.
"""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

import numpy as np

BASALT_ROOT = Path("/home/para/qwen4-engine/engines/basalt")
sys.path.insert(0, str(BASALT_ROOT / "tools"))
sys.path.insert(0, str(BASALT_ROOT / "tools/convert"))

import model_sections as S  # noqa: E402
from model_file import ModelFile, TENSOR_ALIGN  # noqa: E402

TARGET_RE = re.compile(r"^blk\.\d+\.attn_[kv]\.weight$")


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(f"Usage: {sys.argv[0]} <IN.basalt> <OUT.basalt>")
    src, out = Path(sys.argv[1]), Path(sys.argv[2])
    base = ModelFile(str(src))
    meta = json.loads(base.read("meta"))
    tens = meta["tensors"]

    targets = sorted(
        n for n, info in tens.items()
        if TARGET_RE.match(n) and info.get("type") == "BF16"
    )
    if not targets:
        raise SystemExit(f"No BF16 blk.*.attn_{{k,v}}.weight tensors found in {src}")
    print(f"Quantizing {len(targets)} BF16 attn_k/attn_v tensors to Q8_0: {targets[:4]} ...", flush=True)

    g_off, _ = base.section("gguf")
    d_off, _ = base.section("dense")
    idx_lines = base.read("dense.index").decode("utf-8").splitlines()
    head = [l for l in idx_lines if l.startswith("#")]
    rows = [l.split() for l in idx_lines if l and not l.startswith("#")]
    align = int(head[1].split()[2]) if len(head) > 1 and head[1].startswith("# align") else 64

    # Prepare Q8_0 bytes for target tensors
    q8_blobs: dict[str, bytes] = {}
    with open(src, "rb") as f:
        for n in targets:
            info = tens[n]
            f.seek(g_off + info["offset"])
            raw = np.frombuffer(f.read(info["bytes"]), dtype="<u2")
            f32 = (raw.astype(np.uint32) << 16).view(np.float32)
            blob = S.q8_0(f32)
            ne0, ne1 = int(info["shape"][0]), int(info["shape"][1])
            expected = (ne0 // 32) * 34 * ne1
            assert len(blob) == expected, f"{n}: got {len(blob)} expected {expected}"
            q8_blobs[n] = blob

    # Update dense.index rows: mark target rows as native (kind 0, served from gguf)
    new_rows = []
    for r in rows:
        if r[0] in q8_blobs:
            ne0, ne1 = r[7], r[8]
            new_rows.append([r[0], "0", "0", "0", "0", "0", "0", ne0, ne1, "8", "0", "32"] + ["0"] * 7)
        else:
            new_rows.append(r)

    partial, w = S.stage_pack(out)
    ok = False
    try:
        gguf_order = sorted(
            (n for n, info in tens.items() if info.get("section", "gguf") == "gguf"),
            key=lambda n: tens[n]["offset"],
        )
        moved = {}
        for name in base.names():
            if name in ("meta", "dense.index"):
                continue
            off, size = base.section(name)
            if name == "dense":
                byte_rows = [r for r in new_rows if int(r[4]) > 0]
                offs = w.add_parts(
                    "dense",
                    [(str(src), d_off + int(r[3]), int(r[4])) for r in byte_rows],
                    align,
                )
                for r, o in zip(byte_rows, offs):
                    r[3] = str(o)
                at = 0
                for r in new_rows:
                    r[5] = str(at)
                    at += (int(r[6]) + align - 1) // align * align
                text = [
                    "# dense index v3\n",
                    f"# align {align} pool {at} tensors {len(new_rows)}\n",
                ] + [" ".join(r) + "\n" for r in new_rows]
                w.add_bytes("dense.index", "".join(text).encode("utf-8"))
            elif name == "gguf":
                parts = [
                    q8_blobs[n] if n in q8_blobs else (str(src), g_off + tens[n]["offset"], tens[n]["bytes"])
                    for n in gguf_order
                ]
                offs = w.add_parts("gguf", parts, TENSOR_ALIGN)
                moved = dict(zip(gguf_order, offs))
            else:
                w.add_file(name, str(src), off, size)

        new_tens = {}
        for n, info in tens.items():
            d = dict(info)
            if n in moved:
                d["offset"] = moved[n]
            if n in q8_blobs:
                d["type"] = "Q8_0"
                d["type_id"] = 8
                d["bytes"] = len(q8_blobs[n])
            new_tens[n] = d
        meta["tensors"] = new_tens
        meta.setdefault("conversions", {}).setdefault("tensors", []).append(
            {"names": targets, "src_type": "BF16", "dst_type": "Q8_0", "method": "q8_0 for qwen4exp native QSA verify"}
        )
        w.add_bytes("meta", json.dumps(meta, ensure_ascii=False, separators=(",", ":")).encode("utf-8"))
        w.close()
        ok = True
    finally:
        if not ok:
            try:
                w.f.close()
            except OSError:
                pass
            partial.unlink(missing_ok=True)

    S.publish_pack(partial, out, force=True)
    mf = ModelFile(str(out))
    for s in ("meta", "dense.index", "experts.layout", "dflash2", "mtp/draft_vocab"):
        assert mf.verify(s), f"verify failed for {s}"
    print(f"DONE: {out} ({out.stat().st_size / (1 << 30):.3f} GiB, {len(mf.names())} sections, verified)", flush=True)


if __name__ == "__main__":
    main()
