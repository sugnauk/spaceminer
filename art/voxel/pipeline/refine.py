"""Finer copies of the space models: base structures, landmarks, links,
faction outposts and shipyards. Run from the repo root, after the script that
builds the model (station.py, landmarks.py, outposts.py, links.py ...):

    python3 art/voxel/pipeline/refine.py [name or prefix ...]

Reads the coarse model from art/voxel/source/<name>.vox and writes the game's
PNG + JSON again at twice the voxels ("fine" 0.5, so it draws the same size
and every anchor and part stays where it was):

  * stair-stepped curves are smoothed layer by layer (Scale2x), upper rims
    are bevelled;
  * flat plates get fine seams and rivets, walls get seams and small windows;
  * machinery, cable runs and placed dirt go on the plain areas, clear of
    pads, docks and moving parts.

The .vox in source/ stays the coarse original. Seeds come from the name, so a
rerun gives the same file.
"""
import glob
import json
import math
import os
import re
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402
from spacedock import LOOKS, Piece  # noqa: E402

M = V.M
MODELS = re.compile(r"vx_(struct|lm|link|refinery|crusher|mega)_?|vx_dec_|vx_station(_dish)?$|vx_\w+_(outpost|shipyard)$|vx_hub_|vx_build_")
PARTS = re.compile(r"_(dish|arm|belt_\d|fly|gear|conveyor_\d|fan|drum|crane)$|vx_link_|vx_mega_|vx_build_")
TILED = re.compile(r"vx_link_(bridge|pipe|tube)|vx_mega_|_belt_|_conveyor_")
# the shade a plate's seams and patches take
ALT = {"white": "white2", "white2": "steel", "gunmetal": "gunmetal2", "gunmetal2": "dark", "deck": "deck2", "deck2": "gunmetal2",
       "orange": "orange2", "steel": "steel2", "steel2": "gunmetal", "ivory": "ivory2", "ivory2": "gold2", "gold": "gold2",
       "olive": "olive2", "olive2": "opt_iron2", "ochre": "ochre2", "rusty": "rust2", "rust": "rust2", "red": "red2", "red2": "red_dark",
       "teal": "teal2", "blue": "blue2", "radiator": "steel2"}
WALL = ("white", "white2", "gunmetal", "ivory", "ivory2", "olive", "rusty", "red", "red2")
FLOOR = ("deck", "deck2", "gunmetal", "gunmetal2", "white2", "white", "ivory", "ivory2", "olive", "olive2", "rusty", "red_dark", "red2", "steel2")
PATTERN = [M[k] for k in ("hazard", "hazard_k", "solar", "solar_line", "window", "window_dim")]
ROCK = ("rock1", "rock2", "rock3", "rock4")


def scale2x(a, tiled=False):
    """Scale2x of one layer of material ids: smooth curves, thin lines kept.
    Painted patterns (stripes, solar cells, windows) stay square."""
    out = _scale2x(a, tiled)
    near = a.repeat(2, 0).repeat(2, 1)
    keep = np.isin(near, PATTERN) & (out > 0)
    return np.where(keep | (np.isin(out, PATTERN) & (near > 0)), near, out)


def _scale2x(a, tiled):
    p = np.pad(a, 1, mode="edge" if tiled else "constant")
    e, w, e2, n, s = a, p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, 2:], p[1:-1, :-2]
    ok = (n != s) & (w != e2)
    out = np.zeros((a.shape[0] * 2, a.shape[1] * 2), a.dtype)
    out[0::2, 1::2] = np.where(ok & (w == n), w, e)
    out[1::2, 1::2] = np.where(ok & (n == e2), e2, e)
    out[0::2, 0::2] = np.where(ok & (w == s), w, e)
    out[1::2, 0::2] = np.where(ok & (s == e2), e2, e)
    return out


def ring_in(mask, tiled=False):
    p = np.pad(mask, 1, mode="edge" if tiled else "constant")
    return mask & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]


def upsample(g, tiled=False):
    sx, sy, sz = g.shape
    out = np.zeros((sx * 2, sy * 2, sz * 2), g.dtype)
    fine = [scale2x(g[:, :, z], tiled) for z in range(sz)]
    empty = np.zeros_like(fine[0])
    for z in range(sz):
        lay, up = fine[z], fine[z + 1] if z + 1 < sz else empty
        out[:, :, z * 2] = lay
        s = lay > 0
        core = ring_in(s, tiled)
        # bevel: the open rim of a body at least 6 fine voxels wide
        wide = ring_in(ring_in(core, tiled), tiled)
        for _ in range(3):
            q = np.pad(wide, 1)
            wide = q[1:-1, 1:-1] | q[2:, 1:-1] | q[:-2, 1:-1] | q[1:-1, 2:] | q[1:-1, :-2]
        lit = np.isin(lay, [M[k] for k in ("lamp_red", "lamp_green", "lamp_amber", "lamp_white", "lamp_blue")])
        cut = s & ~core & wide & (up == 0) & ~lit
        out[:, :, z * 2 + 1] = np.where(cut, 0, lay)
    return out


class Fine(Piece):
    """A refined model, dressed with the same helpers as the great stations."""

    def __init__(self, name, g, man):
        self.st, self.k, self.L = "colony", 1.0, dict(LOOKS["colony"])
        self.m = V.Model(*g.shape)
        self.m.g = self.g = g
        self.x, self.y = (a + 0.0 for a in np.broadcast_arrays(*self.m.xy()))
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.sz = g.shape[2]
        self.name, self.man = name, man
        self.L["dirt"] = 2.2 if "rust" in name else 0.5 if "concord" in name else 1.3
        if "vharr" in name:
            self.L.update(dim="red_glow_dim", lit="red_glow", dark="red_dark", alt="red2", dirt=0.8)
        elif "concord" in name:
            self.L.update(alt="ivory2", dark="gunmetal", dim="teal_glow_dim")
        elif "rust" in name:
            self.L.update(alt="rusty", dark="opt_iron", metal2="olive2")

    def tops(self):
        h = self.h()
        i, j = np.indices(h.shape)
        return h, np.where(h > 0, self.g[i, j, np.maximum(h - 1, 0)], 0)

    def flat(self, h, n):
        """Columns whose neighbours out to n share their height."""
        ok = h > 0
        for ax in (0, 1):
            for d in range(1, n + 1):
                ok = ok & (np.roll(h, d, ax) == h) & (np.roll(h, -d, ax) == h)
        return ok

    def seams(self):
        """Fine plating: thin lines in each plate's own darker shade, a few
        replaced plates, rivets where the lines meet."""
        h, t = self.tops()
        ok = self.flat(h, 2)
        row = np.floor((self.y + 512) / 9).astype(int)
        px = self.x + 700 + (row % 3) * 5
        col = np.floor(px / 13).astype(int)
        line = (np.mod(px, 13) < 1) | (np.mod(self.y + 512, 9) < 1)
        rivet = (np.mod(px, 13).astype(int) % 11 == 2) & (np.mod(self.y + 512, 9).astype(int) % 6 == 1)
        patch = np.mod(col * 7919 + row * 104729 + col * row * 31, 100) < 14
        i, j = np.indices(h.shape)
        k = np.maximum(h - 1, 0)
        for a, b in ALT.items():
            m = ok & (t == M[a])
            for q in (m & (line | patch),):
                self.g[i[q], j[q], k[q]] = M[b]
            q = m & rivet & ~patch
            self.g[i[q], j[q], k[q]] = M["steel2" if a not in ("steel2", "deck2", "gunmetal2") else "steel"]

    def walls(self):
        """Seams and rows of small windows on the outer walls."""
        s = self.g > 0
        p = np.pad(s, ((1, 1), (1, 1), (0, 0)))
        edge = s & ~(p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2])
        # plain wall for 3 layers either way
        want = edge & np.isin(self.g, [M[k] for k in WALL])
        tall = want.copy()
        for d in (1, 2, 3):
            tall[:, :, d:] &= want[:, :, :-d]
            tall[:, :, :-d] &= want[:, :, d:]
        tall[:, :, :3] = tall[:, :, -3:] = False
        u = np.floor(self.x + self.y + 1024).astype(int)
        for z in range(self.sz):
            if z % 7 == 3:
                w = tall[:, :, z] & (u % 5 < 3)
                pick = np.mod(u // 5 * 7919 + z * 131, 97) / 97.0
                self.g[w & (pick < 0.16), z] = self.c("lit")
                self.g[w & (pick >= 0.16) & (pick < 0.36), z] = self.c("dim")
                self.g[w & (pick >= 0.36) & (pick < 0.6), z] = M["glass"]
            elif z % 7 == 0:
                for a in WALL:
                    self.g[want[:, :, z] & (self.g[:, :, z] == M[a]), z] = M[ALT[a]]

    def keep_clear(self):
        """Columns that stay plain: pads, docks, conveyors, turning parts."""
        out = np.zeros(self.x.shape, bool)
        A = self.man.get("anchors", {})
        u = V.VOXEL * 0.5                                    # px per fine voxel
        for key in ("pads", "pad", "dock", "docks", "intake", "furnace", "gate", "bay", "bays", "output", "smoke"):
            for a in A.get(key, []):
                out |= self.disc(a[0] / u, -a[1] / u, 16 if key != "smoke" else 6)
        for key in ("lights", "windows", "beacon", "dock_lights"):
            for a in A.get(key, []):
                out |= self.disc(a[0] / u, -a[1] / u, 3)
        for q in self.man.get("parts", {}).values():
            f = os.path.join(V.OUT, str(q.get("sprite", "")) + ".json")
            r = 10.0
            if os.path.exists(f):
                d = json.load(open(f))
                r = max(d["w"], d["h"]) * 0.5 * d.get("fine", 1.0) * 2.0
            if q.get("pos"):
                out |= self.disc(q["pos"][0] / u, -q["pos"][1] / u, r)
        return out

    def machinery(self, amount=1.0):
        """Vents, boxes and hatches on the plain floors; cables at the foot
        of walls."""
        clear = self.keep_clear()
        h, t = self.tops()
        floor = np.isin(t, [M[k] for k in FLOOR]) & ~clear
        area = floor & self.flat(h, 3)
        n = int(area.sum() / 60 * amount)
        mats = ("dark", "metal2", "alt", "metal", "pipe")
        self.greeble(floor & (self.flat(h, 1)), n, mats, (2, 7), 3)
        # single-voxel clutter: bolts, valves, stubs
        spots = np.argwhere(area)
        for k in range(int(len(spots) / 45 * amount)):
            i, j = spots[self.rng.integers(len(spots))]
            z = int(self.h()[i, j])
            if z < self.sz - 1:
                self.g[i, j, z] = self.c(("metal", "trim2", "dark", "metal2")[k % 4])
        # cable and pipe runs hugging a step
        h, t = self.tops()
        floor = np.isin(t, [M[k] for k in FLOOR]) & ~clear
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            foot = floor & (np.roll(h, d, ax) - h >= 3) & (np.roll(h, -d, ax) == h)
            other = 1 - ax
            for ln in range(foot.shape[ax]):
                r = foot[ln, :] if ax == 0 else foot[:, ln]
                run = 0
                for q in range(len(r) + 1):
                    if q < len(r) and r[q]:
                        run += 1
                        continue
                    if run >= 10 and self.rng.random() < 0.7 * amount:
                        mat = self.c(("copper", "pipe", "dark", "copper")[int(self.rng.integers(4))])
                        for c in range(q - run + 1, q - 1):
                            i, j = (ln, c) if ax == 0 else (c, ln)
                            z = int(h[i, j])
                            if z < self.sz - 1:
                                self.g[i, j, z] = self.c("metal2") if (c - q) % 8 == 0 else mat
                    run = 0
            del other

    def rock(self):
        """Break smooth terraces up: pits, ledges, mixed tones."""
        ids = [M[k] for k in ROCK]
        h, t = self.tops()
        r = np.isin(t, ids)
        if r.sum() < 400:
            return
        sx, sy = h.shape
        n = np.zeros((sx, sy))
        for cell, w in ((14, 1.0), (7, 0.6), (3, 0.35)):
            c = self.rng.random((sx // cell + 3, sy // cell + 3))
            fx, fy = np.arange(sx) / cell, np.arange(sy) / cell
            ix, iy = fx.astype(int), fy.astype(int)
            tx, ty = (fx - ix)[:, None], (fy - iy)[None, :]
            tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
            n += w * ((c[ix][:, iy] * (1 - tx) + c[ix + 1][:, iy] * tx) * (1 - ty) + (c[ix][:, iy + 1] * (1 - tx) + c[ix + 1][:, iy + 1] * tx) * ty)
        n = (n - n.min()) / (n.max() - n.min())
        clear = self.keep_clear()
        pit = r & ~clear & (h > 8)
        i, j = np.indices(h.shape)
        for d, lim in ((1, 0.42), (2, 0.3), (3, 0.2)):
            q = pit & (n < lim)
            self.g[i[q], j[q], h[q] - d] = 0
        h, t = self.tops()
        r = np.isin(t, ids)
        tone = (np.mod(n * 23, 4)).astype(int)
        for k in range(4):
            q = r & (tone == k) & (self.rng.random(h.shape) < 0.75)
            self.g[i[q], j[q], h[q] - 1] = ids[k]

    def save(self, src_z):
        name = self.name
        self.m.g = self.g
        while (self.g.shape[0] + 2) * (self.g.shape[2] + 1) > 16384 or not self.g[:, :, -2:].any():
            if self.g[:, :, -2:].any():
                self.g = self.g[:, :, 1:]                    # too wide a sheet: lose a keel layer
            else:
                self.g = self.g[:, :, :-1]
        self.m.g, self.m.sz, self.sz = self.g, self.g.shape[2], self.g.shape[2]
        self.m.ao = self.shade
        man = self.man
        if man.get("true_shade"):
            self.m.extra["true_shade"] = True
        img = self.m.volume_atlas(1)
        Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, name + ".png"), optimize=True)
        man.update(w=self.m.sx + 2, h=self.m.sy + 2, pad=1, depth=self.sz, volume_atlas=True, fine=0.5)
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(man, f, indent=1)
        print(name, self.g.shape, "%d KB" % (os.path.getsize(os.path.join(V.OUT, name + ".png")) // 1024))


def refine(name):
    g = V.read_vox(os.path.join(V.SOURCE, name + ".vox"))
    man = json.load(open(os.path.join(V.OUT, name + ".json")))
    p = Fine(name, upsample(g, bool(TILED.search(name))), man)
    if not PARTS.search(name):
        p.rock()
        p.seams()
        p.walls()
        if name in HOOKS:
            HOOKS[name](p)
        p.machinery(0.6 if name.startswith("vx_dec_") else 1.0)
        p.dirt(1.0, tuple(k for k in ALT))
    p.save(g.shape[2])


def hub(p):
    """Your base's hub: the docking ring gets a roof worth flying over (solar,
    gardens under glass, machinery between the clamps), trusses brace it to
    the middle, and the tower gets its storeys lit."""
    r, a = np.hypot(p.x, p.y), np.arctan2(p.y, p.x)
    R0, R1, TOP = 57.2, 67.2, 14
    ring = (r > R0 + 2) & (r < R1 - 2.5)
    for k in range(12):                                       # bays between the clamps, k * 30 degrees
        c = (k + 0.5) * math.tau / 12
        off = np.angle(np.exp(1j * (a - c)))
        bay = ring & (np.abs(off) < 0.185) & (np.abs(p.h() - TOP) <= 1)
        rim = bay & ~p.inset(bay, 1)
        kind = k % 3
        if kind == 0:
            p.g[bay, TOP] = M["solar"]
            p.g[bay & ((np.mod(r, 3) < 1) | (np.mod(off * 62, 4) < 0.8)), TOP] = M["solar_line"]
            p.g[rim, TOP] = M["steel2"]
        elif kind == 1:
            p.g[bay, TOP - 1:TOP + 1] = 0
            p.top(bay, "ter_grass2")
            p.top(bay & (p.rng.random(r.shape) < 0.3), "ter_grass1")
            p.top(bay & (np.abs(r - 62) < 0.7), "ter_path")
            for q in range(5):
                t = c + (q - 2) * 0.075
                p.dome(math.cos(t) * (60 + 4 * (q % 2)), math.sin(t) * (60 + 4 * (q % 2)), 1.9, TOP - 2, 4, ("leaf1", "leaf3")[q % 2])
            p.g[rim, TOP - 2:TOP + 2] = M["white2"]
            for q in (-1, 0, 1):                               # the glass roof's hoops
                hoop = bay & (np.abs(off - q * 0.11) * r < 0.6)
                p.g[hoop, TOP + 3] = M["steel"]
                p.g[hoop & (rim | (np.abs(r - 62) > 3.6)), TOP:TOP + 3] = M["steel"]
        else:
            p.g[bay, TOP] = M["gunmetal"]
            p.g[rim, TOP] = M["orange2"]
            p.greeble(p.inset(bay, 1), 26, ("metal2", "dark", "white2", "metal"), (2, 5), 4)
    # lattice struts, ring to hub, clear of the pads and the corridors
    for k in range(8):
        c = (k + 0.5) * math.tau / 8
        u = p.x * math.cos(c) + p.y * math.sin(c)
        v = -p.x * math.sin(c) + p.y * math.cos(c)
        on = (u > 34) & (u < 58) & (p.h() == 0)
        p.g[on & (np.abs(np.abs(v) - 2.5) < 0.8), 6:8] = M["steel2"]
        p.g[on & (np.abs(np.abs(np.mod(u, 10) - 5) - np.abs(v + 2.5)) < 0.8) & (np.abs(v) < 2.5), 6] = M["steel"]
        p.g[on & (np.abs(v) < 0.6), 4:6] = M["copper"]
    # storeys on the tower's walls
    wall = (r < 30) & (r > 7)
    for z in range(20, 46, 4):
        s = p.g[:, :, z] > 0
        e = s & ~p.inset(s, 1) & wall & np.isin(p.g[:, :, z], [M["white"], M["white2"]])
        u = np.floor(p.x + p.y + 512).astype(int)
        lit = np.mod(u // 4 * 7919 + z * 131, 97) / 97.0
        w = e & (u % 4 < 3)
        p.g[w & (lit < 0.4), z] = M["window"]
        p.g[w & (lit >= 0.4) & (lit < 0.65), z] = M["window_dim"]
        p.g[w & (lit >= 0.65), z] = M["glass"]


HOOKS = {"vx_station": hub}


if __name__ == "__main__":
    every = sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(V.SOURCE, "vx_*.vox")))
    every = [n for n in every if MODELS.match(n) and not re.search(r"_brk_|_hall", n) and os.path.exists(os.path.join(V.OUT, n + ".json"))]
    want = sys.argv[1:]
    for n in every:
        if not want or any(n == w or n == "vx_" + w or (w.endswith("*") and n.startswith(w[:-1])) for w in want):
            refine(n)
