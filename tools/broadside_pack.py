#!/usr/bin/env python3
"""The pictures on Broadside's cards, packed for the game: every ship and place
of the sheets in art/broadside/ as a WebP of its own, one after the other in
godot/assets/ui/broadside/pictures.vol, behind a list of where each one lies.
The game reads only those it shows (src/broadside/ship_art.gd), and no sheet
ever reaches a phone's graphics memory. Run it after godot/tools/broadside_ships.gd
or tools/broadside_places.py.

    python3 tools/broadside_pack.py
"""
import io
import json
import os
import struct
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ART = os.path.join(ROOT, "art/broadside")
OUT = os.path.join(ROOT, "godot/assets/ui/broadside/pictures.vol")
W, H, COLS, PER = 240, 144, 6, 24


def main():
    ids = json.load(open(os.path.join(ART, "ships.json")))
    cells = [(k, "ships_%d.png" % (i // PER), i % PER) for i, k in enumerate(ids)]
    cells += [("@%d" % i, "places.png", i) for i in range(PER)]
    sheets, index, data = {}, {}, b""
    for key, name, i in cells:
        path = os.path.join(ART, name)
        if name not in sheets:
            sheets[name] = Image.open(path).convert("RGBA") if os.path.exists(path) else None
        if sheets[name] is None:
            continue
        x, y = i % COLS * W, i // COLS * H
        im = sheets[name].crop((x, y, x + W, y + H))
        if not im.getbbox():
            print("not drawn yet:", key)
            continue
        b = io.BytesIO()
        (im if name != "places.png" else im.convert("RGB")).save(b, "WEBP", quality=90, method=6)
        index[key] = [len(data), len(b.getvalue())]
        data += b.getvalue()
    head = json.dumps(index, separators=(",", ":")).encode()
    with open(OUT, "wb") as f:
        f.write(struct.pack("<I", len(head)) + head + data)
    print("packed", len(index), "pictures,", os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
