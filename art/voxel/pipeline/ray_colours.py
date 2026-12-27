"""The Storm ray's armour in the colours of its two cousins: grey stone for the
Stone stingray, near-black for the Spotted eagle ray. Run from the repo root,
after anything that changes a stormray model (stealth.py, carry.py, cloth.py,
arc_pairs.py, giant_suits.py):

    python3 art/voxel/pipeline/ray_colours.py

Every model whose name has `stormray` in it is copied with that part of its
name changed and another book of colours named in its corner (voxlib.py BOOKS
"suitstone", "suitspotted": the ray's own book, line for line, in other colours).
The shapes are the same, so there are no .vox files of these.
"""
import glob
import json
import os

import numpy as np
from PIL import Image

import voxlib

SETS = {"stoneray": "suitstone", "eagleray": "suitspotted"}


def main():
    voxlib.write_palette()
    names = sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(voxlib.OUT, "vx_*stormray*.json")))
    for key, book in SETS.items():
        for n in names:
            to = n.replace("stormray", key)
            a = np.array(Image.open(os.path.join(voxlib.OUT, n + ".png")).convert("RGBA"))
            if a[0, 0, 3] == voxlib.BOOK_NO["ray"]:
                a[0, 0, 3] = voxlib.BOOK_NO[book]
            else:
                print("  no colours of the ray's own in", n)
            Image.fromarray(a, "RGBA").save(os.path.join(voxlib.OUT, to + ".png"))
            with open(os.path.join(voxlib.OUT, n + ".json")) as f:
                man = json.load(f)
            man["name"] = to
            with open(os.path.join(voxlib.OUT, to + ".json"), "w") as f:
                json.dump(man, f, indent=1)
        print(key, len(names), "models")
    path = os.path.join(voxlib.OUT, "carry.json")      # and they carry guns and packs the same way (carry.py)
    with open(path) as f:
        table = json.load(f)
    table.update({key: table["stormray"] for key in SETS})
    with open(path, "w") as f:
        json.dump(table, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
