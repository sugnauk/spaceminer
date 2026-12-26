"""Undersides of ships: the kit undersides.py draws with.

A Belly is a finished hull laid on its back: its x still points forward and
its z now points out of the underside, so everything in fine_kit.Hull (ink,
sheet, dist, chevrons, decal ...) and fine_wear works on the belly as it does
on a deck. Lengths are hull units, as in the hull's own script. Shapes are
mirrored across the keel unless both=False; y2 is positive to starboard.

Most bellies stand on the lowest layer of their model, so nothing can be added
below them: a raised piece is what is left when the plating round it is dug
in. dig() never goes through: it leaves at least LEAVE voxels of hull.
"""
import numpy as np

import fine_wear
import voxlib as V
from fine_kit import Hull

LEAVE = 4                # voxels of hull that stay behind anything dug in
REACH = 5.0              # hull units up from the lowest voxel that a belly may touch
FONT = {
    "0": "### #.# #.# #.# ###", "1": ".#. ##. .#. .#. ###", "2": "### ..# ### #.. ###", "3": "### ..# .## ..# ###",
    "4": "#.# #.# ### ..# ..#", "5": "### #.. ### ..# ###", "6": "### #.. ### #.# ###", "7": "### ..# .#. .#. .#.",
    "8": "### #.# ### #.# ###", "9": "### #.# ### ..# ###", "-": "... ... ### ... ...", " ": "... ... ... ... ...",
    "A": ".#. #.# ### #.# #.#", "B": "##. #.# ##. #.# ##.", "C": "### #.. #.. #.. ###", "D": "##. #.# #.# #.# ##.",
    "E": "### #.. ##. #.. ###", "F": "### #.. ##. #.. #..", "G": "### #.. #.# #.# ###", "H": "#.# #.# ### #.# #.#",
    "I": "### .#. .#. .#. ###", "K": "#.# #.# ##. #.# #.#", "L": "#.. #.. #.. #.. ###", "M": "#.# ### ### #.# #.#",
    "N": "##. #.# #.# #.# #.#", "O": "### #.# #.# #.# ###", "P": "### #.# ### #.. #..", "R": "##. #.# ##. #.# #.#",
    "S": "### #.. ### ..# ###", "T": "### .#. .#. .#. .#.", "U": "#.# #.# #.# #.# ###", "V": "#.# #.# #.# #.# .#.",
    "W": "#.# #.# ### ### #.#", "X": "#.# #.# .#. #.# #.#", "Y": "#.# #.# .#. .#. .#.", "Z": "### ..# .#. #.. ###",
}


class Belly(Hull):
    def __init__(self, g, f):
        super().__init__(g.shape[0] * f, g.shape[1] * f, g.shape[2] * f, f)
        self.g = g[:, ::-1, ::-1].copy()

    def back(self):
        """The hull the right way up again."""
        return self.g[:, ::-1, ::-1]

    # ------------------------------------------------------------- relief

    def depth(self):
        """How many voxels of hull lie behind the skin before the first gap."""
        h = self.heights()
        k = np.arange(self.sz)[None, None, :]
        air = np.where((self.g == 0) & (k < h[:, :, None]), k, -1).max(axis=2)
        return h - 1 - air

    def dig(self, mask, n=1, mat=None):
        """Sink the masked skin n voxels, as far as there is hull to spare."""
        h = self.heights()
        n = np.clip(np.minimum(n, self.depth() - LEAVE), 0, None)
        k = np.arange(self.sz)[None, None, :]
        self.g[(mask & (h > 0))[:, :, None] & (k >= (h - n)[:, :, None])] = 0
        if mat:
            self.ink(mask, mat)

    def line(self, d, w=None, mat="dark", n=1):
        """A groove along the zero of a distance field."""
        self.dig(np.abs(d) < (w or self.f) * 0.51 + 1e-6, n, mat)

    def box(self, x0, x1, y0, y1, both=True):
        """Distance field of a rectangle."""
        y = self.a2 if both else self.y2
        return np.minimum(np.minimum(self.x2 - x0, x1 - self.x2), np.minimum(y - y0, y1 - y))

    def disc(self, x, y, r, both=True):
        return r - np.hypot(self.x2 - x, (self.a2 if both and y else self.y2) - y)

    def every(self, step, w, axis="x", at=0.0):
        """Stripes w wide, one each `step`."""
        c = {"x": self.x2, "y": self.y2, "a": self.a2}[axis]
        return np.mod(c - at, step) < w

    # -------------------------------------------------------------- parts

    def plate(self, d, mat, trim=None, tw=1.0, gap=1.0, n=2, base="dark"):
        """An armour plate that stands out of a sunk, dark seam all round it."""
        self.dig((d <= 0) & (d > -gap), n, base)
        self.ink(d > 0, mat)
        if trim:
            self.ink((d > 0) & (d < tw), trim)

    def doors(self, d, mat, cut, rib=None, frame=None, n=1, seam="dark"):
        """A closed door: a framed opening, leaves sunk n, ribs left standing.
        cut: mask of the seams between the leaves; rib: mask of the ribs."""
        f = self.f
        if frame:
            self.ink((d > -2.2 * f) & (d <= 0), frame)
        self.dig((d > 0) & (d <= 1.01 * f), n + 2, seam)
        leaf = d > 1.01 * f
        self.dig(leaf if rib is None else leaf & ~rib, n, None)
        self.ink(leaf, mat)
        self.dig(leaf & cut, n + 1, seam)
        return leaf

    def gear(self, x, y, l, w, mat, edge, lamp="lamp_amber_dim", both=True, mark=None):
        """The doors a landing leg comes out of: two long leaves, hinges on
        the outer sides, clipped by whatever hull there is."""
        d = self.box(x - l, x + l, y - w, y + w, both)
        c = (self.a2 if both else self.y2) - y
        self.doors(d, mat, np.abs(c) < self.f * 0.6, frame=edge)
        self.ink((d > self.f) & (np.abs(c) > w - 1.6 * self.f - self.f) & self.every(l * 0.5, self.f * 2, at=x - l * 0.25), "steel")
        if mark:
            self.ink((d > self.f) & (np.abs(self.x2 - x) > l - 1.8), mark)
        return d

    def grille(self, d, slat, gap="dark", step=1.0, axis="x", n=3, frame=None):
        """A sunk vent with slats across it."""
        if frame:
            self.ink((d > -1.0) & (d <= 0), frame)
        self.dig(d > 0, n, gap)
        s = (d > 0) & self.every(step * 2, step, axis)
        self.sheet(s, slat, n - 1)

    def lens(self, x, y, r, glow, core=None, ring="steel", rim="gunmetal2", n=3):
        """A round emitter in a stepped well."""
        d = self.disc(x, y, r)
        self.ink((d > -self.f * 2) & (d <= 0), rim)
        self.dig(d > 0, 1, ring)
        self.dig(d > r * 0.3, n - 1, "dark")
        self.ink(d > r * 0.42, glow)
        if core:
            self.ink(d > r * 0.72, core)
        a = np.arctan2(self.y2 - np.where(self.y2 > 0, y, -y), self.x2 - x)
        self.ink((d > 0) & (d < r * 0.3) & (np.mod(a, np.pi / 3) < 0.35), rim)

    def nozzle(self, x, y, r, n=5, rim="steel", glow=("engine_halo", "engine_ring", "engine_dim")):
        """A lift thruster let into the hull: a stepped bore with a stator."""
        d = self.disc(x, y, r)
        self.ink((d > -1.0) & (d <= 0), "gunmetal2")
        self.ink((d > 0) & (d < 1.0), rim)
        self.dig(d >= 1.0, 2, "heat_blue")
        for k, q in enumerate((0.42, 0.6, 0.78)):
            self.dig(d > max(1.0 + self.f, r * q), 1 if k else n - 3, glow[k])
        a = np.mod(np.arctan2(self.y2 - np.where(self.y2 > 0, y, -y), self.x2 - x), np.pi / 2)
        self.ink((d >= 1.0) & (d < r - self.f) & (np.minimum(a, np.pi / 2 - a) * (r - d) < self.f * 0.7), "gunmetal")

    def run(self, pts, w, mat, clamp="gunmetal2", step=4.0, bed="dark", n=2, both=True):
        """A pipe along pts, lying in a trench so that it stands level with
        the plating round it."""
        d = np.full(self.x2.shape, 1e9)
        y = self.a2 if both else self.y2
        way = np.zeros(self.x2.shape)
        far = 0.0
        for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
            L = max(np.hypot(x2 - x1, y2 - y1), 1e-6)
            t = np.clip(((self.x2 - x1) * (x2 - x1) + (y - y1) * (y2 - y1)) / L ** 2, 0, 1)
            e = np.hypot(self.x2 - x1 - t * (x2 - x1), y - y1 - t * (y2 - y1))
            way = np.where(e < d, far + t * L, way)
            d = np.minimum(d, e)
            far += L
        self.dig((d > w) & (d < w + self.f * 1.6), n, bed)
        self.dig((d <= w) & (d > w - self.f), 1, mat)
        self.ink(d <= w, mat)
        self.ink((d <= w + self.f) & (np.mod(way, step) < self.f * 2), clamp)
        return d

    def hatch(self, x, y, a, b, mat=None, both=True, bar="steel"):
        """A small service hatch: a groove round it and a handle."""
        d = self.box(x - a, x + a, y - b, y + b, both)
        if mat:
            self.ink(d > 0, mat)
        self.dig((d > 0) & (d <= self.f), 1, "dark")
        c = (self.a2 if both else self.y2) - y
        self.ink((np.abs(self.x2 - x) < a * 0.4) & (np.abs(c) < self.f), bar)

    def text(self, s, x, y, px, mat, along=False):
        """Lettering, read with the nose up, or along the hull (nose to the right)."""
        rows = [".".join(FONT[c].split()[r] for c in s) for r in range(5)]
        if along:
            rows = ["".join(row[i] for row in rows) for i in range(len(rows[0]))][::-1]
        self.decal(rows, x, y, mat, px=px)

    def dot(self, x, y, mat, r=0.5, both=True):
        self.ink((np.abs(self.x2 - x) <= r) & (np.abs((self.a2 if both else self.y2) - y) <= r), mat)

    def age(self, seed, dirt=0.8, chips=0.8, rust=0.6, pitch=7.0):
        """The years, as on the rest of the ship, with no loose fittings."""
        fine_wear.wear(self, seed, dirt=dirt, chips=chips, rust=rust, soot=0.0, panels=True, pitch=pitch)
