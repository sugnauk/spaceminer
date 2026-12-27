"""Galaxy at Large: every hull as a toy, for the shelves of the museum at your
home base (stations/museum_hall.gd): vx_mu_ship_<hull>.

Run from the repo root, after a hull is built or changed:
    python3 art/voxel/pipeline/museum_ships.py [hulls...] [--big]

A hull's own sheet is some 2 megapixels, far too much to load a hundred of for
one room. A toy is the same hull with its voxels merged into blocks: a block
is solid when enough of it is, and takes the commonest colour of the skin in it.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import finer  # noqa: E402
import voxlib as V  # noqa: E402

Image.MAX_IMAGE_PIXELS = None
LONG = {"S": 27, "M": 30, "L": 33, "XL": 36, "X": 36}      # its longest side, in half voxels
WIDE = 25
BIG = {"S": 50, "M": 56, "L": 61, "XL": 66, "X": 66}       # --big: vx_mu_big_<hull>, for the great hall's own shelves
BIG_WIDE = 44
FULL = 0.45
BY_NO = {n: k for k, n in V.BOOK_NO.items()}


def grid(name):
    """A model back out of its sheet, with whose colours it uses."""
    a = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")))
    j = json.load(open(os.path.join(V.OUT, name + ".json")))
    w, p = j["w"], j["pad"]
    book = BY_NO.get(int(a[0, 0, 3])) if p else None
    layers = [a[:, w * (z + 1):w * (z + 2)] for z in range(j["depth"])]
    return np.stack([np.where(s[..., 3] > 0, s[..., 0], 0)[::-1].T for s in layers], 2), book


def toy(name, cls, big=False):
    g, book = grid(name)
    at = np.nonzero(g)
    g = g[tuple(slice(i.min(), i.max() + 1) for i in at)]
    k = max(g.shape[0] / (BIG if big else LONG)[cls], g.shape[1] / (BIG_WIDE if big else WIDE), 1.0)
    n = [max(1, int(np.ceil(s / k))) for s in g.shape]
    p = np.pad(g > 0, 1)
    deep = p[2:, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:] & p[1:-1, 1:-1, :-2]
    i = np.nonzero(g)
    to = np.ravel_multi_index([np.minimum((a / k).astype(int), m - 1) for a, m in zip(i, n)], n)
    full = np.bincount(to, minlength=np.prod(n)) / k ** 2                 # big hulls are hollow: count skin, not body
    votes = np.zeros((np.prod(n), 256), np.int32)
    np.add.at(votes, (to, g[i]), np.where(deep[i], 1, 40))
    out = np.where(full >= FULL, votes.argmax(1), 0).astype(np.uint8).reshape(n)
    m = finer.Model((n[0] + n[0] % 2) / 2, (n[1] + n[1] % 2) / 2, n[2] / 2)
    m.g[:n[0], :n[1], :n[2]] = out
    m.soft = False
    m.book = book
    return m


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    big = "--big" in sys.argv
    for h in json.load(open(os.path.join(os.path.dirname(V.OUT.rstrip("/")), "..", "content.json")))["HULLS"]:
        if want and h["key"] not in want:
            continue
        m = toy("vx_ship_" + h["key"], h["cls"], big)
        man = m.export(("vx_mu_big_" if big else "vx_mu_ship_") + h["key"], blend=False, preview=False)
        print(h["key"], m.sx, m.sy, m.sz, man["w"])


if __name__ == "__main__":
    main()
