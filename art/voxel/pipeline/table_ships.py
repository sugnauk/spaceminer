"""The twelve Broadside ships as they fly over a card table (broadside/watch.gd):
the ships of the game at a third of their voxels or less, so eight of them at
once cost a phone little. Read from the finished models: run it again when one
of those hulls changes.

    python3 table_ships.py [ship id ...]
"""
import json
import math
import os
import re
import sys

import numpy as np
from PIL import Image

import voxlib

SHIPS = os.path.join(voxlib.OUT, "..", "..", "src", "broadside", "ships.gd")
LONG = {"S": 30.0, "M": 36.0, "L": 43.0, "XL": 52.0}     # world units, stem to stern
CELLS = {"S": 60, "M": 66, "L": 72, "XL": 80}            # and voxels
FULL = 0.17                                              # hulls are shells one voxel thick
LIGHTS = {voxlib.M[k] for k in ("lamp_red", "lamp_green", "lamp_amber", "lamp_white", "lamp_blue", "cyan", "umbra_seam", "red_glow", "teal_glow", "helix_glow")}


def grid(name):
    """A finished model's voxels [x, y, z], and its cell in world voxels."""
    man = json.load(open(os.path.join(voxlib.OUT, name + ".json")))
    if "w" not in man:                                   # comes in pieces, stern to bow
        parts = [grid("%s_%d" % (name, i)) for i in range(man["pieces"])]
        tall = max(p.shape[2] for p, _ in parts)
        fine = parts[0][1]
        step = int(round(man["piece"] / voxlib.VOXEL / fine))
        out = np.zeros((step * len(parts), parts[0][0].shape[1], tall), np.uint8)
        for i, (p, _) in enumerate(parts):
            off = (p.shape[0] - step) // 2               # neighbours share their edge
            out[i * step:(i + 1) * step, :, :p.shape[2]] = p[off:off + step]
        return out, fine
    im = np.array(Image.open(os.path.join(voxlib.OUT, name + ".png")).convert("RGBA"))
    w, pad = man["w"], man["pad"]
    lay = [im[:, w * (1 + z):w * (2 + z)] for z in range(man["depth"])]
    g = np.stack([np.where(s[..., 3] == 255, s[..., 0], 0)[::-1].T for s in lay], axis=2)
    return g[pad:-pad, pad:-pad], man.get("fine", 1.0)


def coarse(g, cells):
    """The same shape, `cells` long: a voxel stands where enough of its place
    was filled, in the paint most of it had; a light wins from less."""
    xs, ys, zs = np.nonzero(g)
    g = g[xs.min():xs.max() + 1, ys.min():ys.max() + 1, zs.min():zs.max() + 1]
    f = g.shape[0] / cells
    n = [int(math.ceil(s / f - 1e-6)) for s in g.shape]
    n[1] += n[1] % 2
    o = [0.0, (n[1] * f - g.shape[1]) * 0.5, 0.0]        # even about the keel
    at = np.nonzero(g)
    mat = g[at].astype(int)
    q = [np.minimum(((at[i] + 0.5 + o[i]) / f).astype(int), n[i] - 1) for i in range(3)]
    cell = np.ravel_multi_index(q, n)
    size = int(np.prod(n))
    full = np.bincount(cell, minlength=size)
    votes = np.where(np.isin(mat, list(LIGHTS)), 3.0, 1.0)
    pair, inv = np.unique(cell * 256 + mat, return_inverse=True)
    much = np.bincount(inv, votes)
    order = np.argsort(much, kind="stable")              # the most votes is written last
    out = np.zeros(size, np.uint8)
    out[pair[order] // 256] = pair[order] % 256
    out[full < f ** 3 * FULL] = 0
    return out.reshape(n)


def build(key, model, cls):
    g = coarse(grid(model)[0], CELLS[cls])
    m = voxlib.Model(g.shape[0], g.shape[1], g.shape[2] + 1)
    m.g[:, :, :-1] = g
    m.extra["fine"] = round(LONG[cls] / (g.shape[0] * voxlib.VOXEL), 4)
    m.extra["true_shade"] = True
    m.export("vx_table_" + key.replace(".", "_"), blend=False, preview=False)
    print(key, m.g.shape)


if __name__ == "__main__":
    src = open(SHIPS).read()
    for key, model, cls in re.findall(r'^\t"([\w.]+)": \{"name": .*?"model": "(\w+)".*?"cls": "(\w+)"', src, re.M):
        if len(sys.argv) < 2 or key in sys.argv[1:]:
            build(key, model, cls)
