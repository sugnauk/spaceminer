"""Menu icons: 52+ little voxel objects, lit and rendered like the loading art.

Each icon is a real voxel model: the game's own where there is one (ships,
guns, armour, crates, ore, food) and a purpose-built one here otherwise.
Blender (pip install bpy) renders each from the front, above and to the left,
twice: once with the tint slots black and once white. The difference says how
much of the tint each pixel takes, so ui_style.gd can draw any icon in a
faction's or a vendor's colour.

    python3 art/voxel/pipeline/icons.py [name ...] [--sheet out.png]

Writes godot/assets/ui/icons.png (colour cells, then tint cells below) and
icons.json (names in cell order). Naming some icons redraws only those.
Build models in a 28 unit cube centred on 0, y toward the back: u() below.
"orange" and "orange2" are the tint slots.
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools"))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

M = V.M
OUT = os.path.join(V.REPO, "godot", "assets", "ui")
CELL = 112                 # px of one icon in the sheet
COLS = 12
N = 56                     # voxels a side: half a unit each
ax = (np.arange(N) + 0.5) / 2.0 - N / 4.0
X, Y, Z = np.meshgrid(ax, ax, ax, indexing="ij")


class B:
    """A 28 unit cube of half-unit voxels."""

    def __init__(self):
        self.g = np.zeros((N, N, N), np.uint8)

    def fill(self, mask, mat):
        self.g[mask] = M[mat] if mat else 0
        return self

    def box(self, x0, x1, y0, y1, z0, z1, mat, r=0.0):
        if r:
            d = np.sqrt((X - np.clip(X, x0 + r, x1 - r)) ** 2 + (Y - np.clip(Y, y0 + r, y1 - r)) ** 2 + (Z - np.clip(Z, z0 + r, z1 - r)) ** 2)
            return self.fill(d <= r, mat)
        return self.fill((X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1), mat)

    def ball(self, c, r, mat):
        r = np.broadcast_to(r, 3)
        return self.fill(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1, mat)

    def cyl(self, c, r, l, axis, mat, r2=None, hole=0.0):
        """A round bar centred on c along axis ("x", "y", "z"), r at its low end."""
        P = {"x": (X - c[0], Y - c[1], Z - c[2]), "y": (Y - c[1], X - c[0], Z - c[2]), "z": (Z - c[2], X - c[0], Y - c[1])}[axis]
        t = P[0] / l + 0.5
        rr = r + ((r if r2 is None else r2) - r) * np.clip(t, 0, 1)
        d = np.hypot(P[1], P[2])
        return self.fill((t > 0) & (t < 1) & (d <= rr) & (d >= hole), mat)

    def bar(self, a, b, r, mat, r2=None):
        a, b = np.array(a, float), np.array(b, float)
        v = b - a
        t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / (v @ v), 0, 1)
        d = np.sqrt((X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2)
        return self.fill(d <= r + ((r if r2 is None else r2) - r) * t, mat)

    def face(self, pts, y0, y1, mat, puff=0):
        """A front-facing polygon (x, z points) from y0 back to y1; its front
        rim steps back `puff` voxels, so a plate reads as cut from a block."""
        m = poly(pts)
        for k in range(puff + 1):
            y = y0 + (puff - k) * 0.5
            self.fill(m[:, None, :] & (Y > y) & (Y < (y1 if k == 0 else y + 0.5)), mat)
            m = shrink(m)
        return self

    def ring(self, c, r, tube, axis, mat, arc=None):
        P = {"y": (X - c[0], Z - c[2], Y - c[1]), "z": (X - c[0], Y - c[1], Z - c[2]), "x": (Y - c[1], Z - c[2], X - c[0])}[axis]
        m = np.hypot(np.hypot(P[0], P[1]) - r, P[2]) <= tube
        if arc:
            a = np.degrees(np.arctan2(P[1], P[0])) % 360
            m &= (a >= arc[0]) & (a <= arc[1])
        return self.fill(m, mat)

    def spin(self, deg, about=(0, 0)):
        """Turn the front view by deg (anticlockwise)."""
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        px, pz = X - about[0], Z - about[1]
        i = np.round((px * c + pz * s + about[0]) * 2 + N / 2 - 0.5).astype(int)
        k = np.round((-px * s + pz * c + about[1]) * 2 + N / 2 - 0.5).astype(int)
        ok = (i >= 0) & (i < N) & (k >= 0) & (k < N)
        j = np.broadcast_to(np.arange(N)[None, :, None], ok.shape)
        out = np.zeros_like(self.g)
        out[ok] = self.g[i[ok], j[ok], k[ok]]
        self.g = out
        return self


def poly(pts):
    x, z = np.meshgrid(ax, ax, indexing="ij")
    m = np.zeros(x.shape, bool)
    n = len(pts)
    for i in range(n):
        (x0, z0), (x1, z1) = pts[i], pts[(i + 1) % n]
        if z0 != z1:
            m ^= ((z0 > z) != (z1 > z)) & (x < (x1 - x0) * (z - z0) / (z1 - z0) + x0)
    return m


def shrink(m):
    p = np.pad(m, 1)
    return m & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]


def star(n, r0, r1, turn=90.0, c=(0, 0)):
    return [(c[0] + (r0 if k % 2 == 0 else r1) * math.cos(math.radians(turn + 180.0 * k / n)),
             c[1] + (r0 if k % 2 == 0 else r1) * math.sin(math.radians(turn + 180.0 * k / n))) for k in range(2 * n)]


def ngon(n, r, turn=90.0, c=(0, 0)):
    return [(c[0] + r * math.cos(math.radians(turn + 360.0 * k / n)), c[1] + r * math.sin(math.radians(turn + 360.0 * k / n))) for k in range(n)]


def vox(name, **kw):
    """One of the game's own models. kw: rot, loc, scale, tint (materials that
    take the icon's tint)."""
    g = V.read_vox(os.path.join(V.SOURCE, name + ".vox"))
    for t in kw.pop("tint", []):
        g[g == M[t]] = M["orange"]
    skin = kw.pop("skin", None)              # heads: the skin slots are not for tinting
    if skin:
        g[(g == M["orange"]) | (g == M["orange2"])] = M[skin]
    if kw.pop("plain", False):
        g[g == M["orange"]] = M["gold"]
        g[g == M["orange2"]] = M["gold2"]
    return dict(g=g, **kw)


FRONT = (0, 0, 0)
FACING = (0, 0, -90)        # people and what they wear look along +x

# ------------------------------------------------------------------ icons
# Each returns a B, or a list of vox() parts. VIEW holds other camera angles.


def ship():
    return [vox("vx_ship_sparrow", rot=(0, 0, 128))]


def fleet():
    return [vox("vx_ship_sparrow", rot=(0, 0, 128)), vox("vx_ship_sparrow", rot=(0, 0, 128), loc=(118, 60, 10), scale=0.8),
            vox("vx_ship_sparrow", rot=(0, 0, 128), loc=(-66, 120, 10), scale=0.8)]


def industry():
    b = B()
    b.box(-12, 12, -6, 7, -11, 1, "white", 0.8)
    for k in range(3):                       # saw-tooth roof
        x = -12 + k * 8
        b.face([(x, 0.5), (x + 8, 0.5), (x + 8, 6.5)], -6, 7, "orange")
        b.face([(x + 7, 0.5), (x + 8, 0.5), (x + 8, 6)], -6.5, 7, "steel2")
    for x in (-8.5, -2.5):
        b.cyl((x, 3, 5), 2.2, 16, "z", "gunmetal", 1.7).cyl((x, 3, 11), 2.1, 2, "z", "orange")
    for x in (-9.5, -4.5, 5.5):
        b.box(x, x + 3.5, -6.6, -5.5, -5, -1.5, "cyan")
    b.box(0.5, 4, -6.6, -5, -11, -4, "gunmetal2")
    b.box(-13, 13, -8, 8, -12.5, -11, "steel2")
    return b


def research():
    b = B()
    b.cyl((0, 0, -5), 9, 12, "z", "white", 4.5)
    b.ball((0, 0, -9), (9.4, 9.4, 4), "white")
    b.cyl((0, 0, -4.8), 8.2, 9, "z", "cyan", 5)
    b.fill((np.hypot(X, Y) > 5) & (np.abs(X) < 1.1) & (Y < 0) & (Z < 1) & (b.g > 0), "white")
    b.cyl((0, 0, 5), 3.2, 9, "z", "white2").cyl((0, 0, 9.5), 4.4, 2, "z", "orange")
    b.cyl((0, 0, -12), 8, 2, "z", "gunmetal")
    b.ball((-3, -7, -4), 1.1, "white").ball((2, -7.5, -7.5), 0.9, "white").ball((8, 0, 7), 1.6, "cyan")
    return b


def factions():
    b = B()
    b.bar((-9.5, 0, -13), (-9.5, 0, 12), 1.2, "steel").ball((-9.5, 0, 12.5), 1.9, "gold")
    m = (X > -8.5) & (X < 11) & (np.abs(Z - 4.5 - 0.9 * np.sin((X + 8) * 0.42)) < 6.5) & (np.abs(Y - 1.6 * np.sin((X + 8) * 0.42)) < 1)
    b.fill(m & ~((X > 7) & (np.abs(Z - 4.5) < (X - 7) * 1.1)), "orange")
    q = m & (np.abs(X + 0.5) + np.abs(Z - 4.5 - 0.9 * np.sin((X + 8) * 0.42)) < 4)
    b.fill(q, "white")
    return b


def galaxy():
    b = B()
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    for k, mat in ((0, "orange"), (math.pi, "orange")):
        d = np.abs((a - k - r * 0.36 + math.pi) % (2 * math.pi) - math.pi)
        b.fill((d < 0.62 - r * 0.02) & (r < 13.5) & (np.abs(Z) < 1.7 - r * 0.07), mat)
        b.fill((d < 0.2) & (r < 12.5) & (np.abs(Z) < 2.2 - r * 0.08), "cyan")
    b.ball((0, 0, 0), (4, 4, 3), "white")
    for p in ((9, 7, 2), (-10, -5, 2), (3, -12, 1), (-5, 11, 1)):
        b.ball(p, 0.9, "white")
    return b


def exchange():
    b = B()
    b.box(-11, 11, -6, 6, -10, 2, "white", 1)
    for k in range(6):
        x = -12 + k * 4
        z = np.clip((-Y - 2) * 0.45, 0, 9)
        b.fill((X > x) & (X < x + 4) & (Y > -10) & (Y < 7) & (np.abs(Z - (7.5 - z)) < 1.3), "orange" if k % 2 == 0 else "white")
        b.cyl((x + 2, -9, 2.8), 2, 2, "y", "orange" if k % 2 == 0 else "white")
    b.box(-10, 0, -7, -5, -6, 1, "cyan").box(-10.5, 0.5, -8, -5, -7.5, -6, "gunmetal")
    b.box(3, 9, -6.8, -5, -10, 1, "gunmetal2").box(4, 8, -7.2, -6, -5, 0, "cyan_dim")
    b.box(-13, 13, -10, 8, -12, -10, "steel2")
    return b


def tram():
    """A tram's front, on its rails."""
    b = B()
    b.box(-9, 9, -8, 11, -9, 11, "white", 2.5)
    b.box(-9.5, 9.5, -8.5, 11, -5, -1.5, "orange")
    b.box(-7, 7, -9, -7, 0.5, 8, "cyan", 0.8).box(-0.5, 0.5, -9.5, -7, 0, 8.5, "gunmetal2")
    b.box(-5, 5, -9, -7, 9, 10.5, "orange")
    for s in (-1, 1):
        b.ball((s * 6, -8.5, -6.8), 1.5, "cyan")
        b.box(s * 6 - 1, s * 6 + 1, -13, 13, -13, -11.5, "steel2")
        b.box(s * 6 - 2, s * 6 + 2, -6, 8, -11.5, -9, "gunmetal")
    return b


def lift():
    """A lift: its two doors in their frame, and which way it goes."""
    b = B()
    b.box(-10, 10, -4, 6, -13, 13, "steel2", 1)
    b.box(-7.5, 7.5, -5, 0, -12, 4.5, "gunmetal")
    for s in (-1, 1):
        b.box(min(s * 0.5, s * 7), max(s * 0.5, s * 7), -5.5, -3, -11.5, 4, "white")
        t = (Z - 6.5) if s > 0 else (11.5 - Z)
        b.fill((Y > -6.5) & (Y < -3) & (t > 0) & (t < 5) & (np.abs(X - s * 4) < (5 - t) * 0.75), "orange")
    return b


def records():
    b = B()
    for s in (-1, 1):
        z0 = -9 + np.abs(X) * 0.05
        lift = 1.8 * np.sin(np.clip(np.abs(X) / 12, 0, 1) * math.pi)
        on = (s * X > 0.4) & (np.abs(X) < 12.5) & (np.abs(Z) < 10)
        b.fill(on & (np.abs(Y - 1.5 + lift * 0.6) < 1), "orange")
        on = (s * X > 0.4) & (np.abs(X) < 11.5) & (np.abs(Z) < 9)
        b.fill(on & (Y - 0.8 + lift < 0) & (Y + 1.5 + lift > 0), "white")
        for z in (5.5, 2.5, -0.5, -3.5):
            b.fill((s * X > 2.5) & (np.abs(X) < (9.5 if z > -3 else 6.5)) & (np.abs(Z - z) < 0.6) & (np.abs(Y + 1.6 + lift) < 0.6), "gunmetal")
    b.box(-0.8, 0.8, -1, 2.5, -10, 10, "orange2")
    b.box(4.5, 7, -3.8, -1, -11.5, -4, "cyan")
    return b


def menu():
    b = B()
    for k, z in enumerate((6.5, 0, -6.5)):
        b.box(-6, 11.5, -2, 2, z - 1.9, z + 1.9, "white", 1.2).box(-12, -8, -2, 2, z - 1.9, z + 1.9, "orange", 1.2)
    return b


def race():
    b = B()
    b.bar((-10, 0, -13), (-10, 0, 13), 1.1, "orange")
    wave = 1.5 * np.sin((X + 9) * 0.4)
    m = (X > -9) & (X < 12) & (Z > -2.5 + wave * 0.5) & (Z < 11.5 + wave * 0.5) & (np.abs(Y - wave) < 1)
    chk = (np.floor((X + 9) / 3.5) + np.floor((Z - wave * 0.5 + 2.5) / 3.5)) % 2 == 0
    return b.fill(m & chk, "white").fill(m & ~chk, "dark")


def jobs():
    b = B()
    b.box(-9.5, 9.5, -0.5, 2, -13, 11, "orange", 0.8).box(-8, 8, -1.3, 0, -11.5, 9, "white")
    b.box(-4, 4, -2.5, 1, 8.5, 12.5, "gunmetal", 0.8).cyl((0, -1, 12.5), 1.6, 3, "y", "steel")
    for z, l in ((4.5, 6), (0.5, 4), (-3.5, 6)):
        b.box(-6.5, -4, -2, 0, z - 1.2, z + 1.2, "cyan").box(-2.5, l, -1.9, 0, z - 0.6, z + 0.6, "gunmetal")
    b.cyl((4, -1.5, -8), 2.6, 1.6, "y", "orange")
    return b


def alert():
    b = B()
    b.face([(-13, -10.5), (13, -10.5), (12.6, -9), (1.2, 12), (-1.2, 12), (-12.6, -9)], -2.5, 2.5, "orange", 2)
    b.face([(-1.6, 6), (1.6, 6), (1, -2.5), (-1, -2.5)], -4, 0, "dark").cyl((0, -2.6, -5.8), 1.7, 2.4, "y", "dark")
    return b


def overlay():
    b = B()
    for s in (0, 90, 180, 270):
        b.ring((0, 0, 0), 9.5, 1.3, "y", "orange", (s + 18, s + 72))
    b.ball((0, 0, 0), 3.2, "white").ring((0, 0, 0), 5.5, 0.7, "y", "cyan")
    for x, z in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        b.bar((x * 8, 0, z * 8), (x * 13, 0, z * 13), 1, "steel")
    return b


def home():
    b = B()
    b.box(-9, 9, -6, 7, -11, 3, "white", 0.6)
    b.face([(-13, 2), (13, 2), (0, 13)], -8, 8, "orange", 1)
    b.face([(-8, 3), (8, 3), (0, 9.5)], -8.6, -7, "white")
    b.cyl((0, -8.4, 5), 1.6, 1.4, "y", "cyan")
    b.box(-6.5, -1.5, -7, -5, -11, -2.5, "gunmetal").box(-5.7, -2.3, -7.4, -6, -10, -3.5, "orange2")
    b.box(1.5, 7, -7, -5, -6.5, -1, "gunmetal").box(2.2, 6.3, -7.4, -6, -5.8, -1.7, "window")
    b.box(5.5, 8.5, 1, 4, 5, 12, "steel2")
    b.box(-11, 11, -9, 9, -12.5, -11, "steel2")
    return b


def map_():
    b = B()
    fold = 1.6 * np.abs((X + 13) % 13 - 6.5) / 6.5
    b.fill((np.abs(X) < 13) & (Y > -8) & (Y < 9) & (np.abs(Z + 9.5 - fold) < 0.8), "white")
    b.fill((np.abs(X + 6 + 2 * np.sin(Y * 0.4)) < 1.3) & (Y > -8) & (Y < 9) & (np.abs(Z + 9 - fold) < 0.7), "cyan")
    b.fill((np.hypot(X - 7, Y - 3) < 3.5) & (np.abs(Z + 9 - fold) < 0.7), "atlas_green")
    b.cyl((0, 0, -3.5), 0.4, 10, "z", "orange", 6)
    b.ball((0, 0, 5), 7, "orange").cyl((0, -6, 5.5), 3.1, 4, "y", "white")
    return b


def inventory():
    return [vox("vx_cb_crate_2x2", rot=(0, 0, 0))]


def corp():
    b = B()
    b.box(-11, -1.5, -4, 6, -12, 3, "white", 0.5).box(-0.5, 9.5, -6, 6, -12, 12, "orange", 0.5)
    b.box(1, 8, -4, 4, 12, 13, "gunmetal")
    for z in range(-8, 11, 4):
        for x in (1.2, 5.2):
            b.box(x, x + 2.6, -6.6, -5.5, z, z + 2, "window" if (z + int(x)) % 3 else "cyan")
        for y in (-3.5, 1):
            b.box(9, 10, y, y + 2.6, z, z + 2, "window")
    for z in (-7, -3, 1):
        b.box(-9.5, -3, -4.6, -3, z - 1, z + 0.8, "cyan")
    b.bar((-7, 2, 3), (-7, 2, 9), 0.6, "steel").ball((-7, 2, 9.5), 1.1, "lamp_red")
    b.box(-13, 12, -8, 8, -13.2, -12, "steel2")
    return b


def craft():
    """A hammer over a wrench."""
    a = B().box(-1.6, 1.6, -1.6, 1.6, -13, 7, "orange", 1).box(-7.5, 6, -3, 3, 5, 11, "steel", 1)
    a.box(-8.5, -6.5, -3.5, 3.5, 4.5, 11.5, "gunmetal", 0.5).face([(6, 11), (6, 6), (10.5, 5)], -2, 2, "steel").spin(38)
    w = B().box(-1.5, 1.5, 3.5, 5.5, -9, 8, "white").cyl((0, 4.5, 9), 4.8, 2.4, "y", "white").box(-1.9, 1.9, 3, 6, 9, 14, None)
    w.cyl((0, 4.5, -10), 3.8, 2.4, "y", "white").cyl((0, 4.5, -10), 1.8, 3, "y", None).spin(-40)
    a.g = np.where(a.g > 0, a.g, w.g)
    return a


def combat():
    b = B()
    b.ring((0, 0, 0), 8.5, 1.7, "y", "orange")
    for x, z in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        b.bar((x * 5, 0, z * 5), (x * 13, 0, z * 13), 1.1, "white")
    return b.ball((0, -0.5, 0), 1.8, "red_glow")


def onfoot():
    """A pilot in the marine suit, from the waist up."""
    parts = ["torso_marine", "arms_marine_idle", "helmet_combat"]
    return [vox("vx_chr_" + p, tint=["war_red", "red"], raw=True, rot=FACING) for p in parts]


def salvage():
    """A horseshoe magnet with a scrap of plate on it."""
    b = B()
    b.ring((0, 0, -2), 8.5, 3.4, "y", "orange", (180, 360))
    for s in (-1, 1):
        x = s * 8.5
        b.box(x - 3.3, x + 3.3, -3.3, 3.3, -2, 4, "orange", 0.6)
        b.box(x - 3.4, x + 3.4, -3.4, 3.4, 4, 8.5, "white", 0.5)
    b.box(-13, 11, -2.5, 2.5, 9, 11.5, "gunmetal", 0.4)
    b.cyl((-3, -2.6, 10.2), 0.9, 1.5, "y", "steel2").cyl((5, -2.6, 10.2), 0.9, 1.5, "y", "steel2")
    return b


def backroom():
    """A skull card: work nobody admits to."""
    b = B()
    b.ball((0, 0, 3), (9, 7, 8), "white").box(-5.5, 5.5, -6, 3, -9, -1, "white", 1.5)
    for s in (-1, 1):
        b.ball((s * 3.9, -6, 2), (2.6, 3.5, 2.8), "dark").ball((s * 3.9, -4.6, 2), 1.3, "orange")
        b.ball((s * 8.5, 0, -2), (1.5, 3, 2.5), "white2")
    b.face([(-1.2, -3.5), (1.2, -3.5), (0, -0.5)], -8, -4, "dark")
    for x in (-3, 0, 3):
        b.box(x - 0.5, x + 0.5, -7, -4, -9, -5.5, "dark")
    return b


def rescue():
    b = B()
    b.ring((0, 0, 0), 8.8, 3.4, "y", "white")
    a = np.degrees(np.arctan2(Z, X)) % 90
    b.fill((b.g > 0) & (np.abs(a - 45) < 15), "orange")
    return b


def gun():
    """A chunky sidearm, muzzle to the left."""
    b = B()
    b.box(-12, 11, -2.6, 2.6, 3, 9, "steel", 0.8).box(-12.5, -9, -2.8, 2.8, 2.6, 9.3, "orange", 0.5)
    b.cyl((-12.6, 0, 6.6), 1.3, 1.6, "x", "gunmetal2")
    b.box(-9.5, 10, -2.2, 2.2, 0, 3.4, "gunmetal", 0.5).box(-7, -1, -2.9, 2.9, 4.6, 6.2, "helix_cyan", 0.3)
    for k in range(4):
        b.box(5 + k * 1.4, 5.6 + k * 1.4, -2.9, 2.9, 4, 8.2, "gunmetal")
    b.face([(4, 1), (11, 1), (13, -11), (6.5, -11)], -2.4, 2.4, "orange", 1)
    b.box(6.2, 13.4, -2.7, 2.7, -12.2, -10.6, "gunmetal", 0.5)
    b.ring((1, 0, -1), 3.4, 0.8, "y", "gunmetal", (180, 360)).box(1.2, 2.2, -0.8, 0.8, -3, 0.4, "steel")
    b.box(-10.5, -9, -0.6, 0.6, 9, 10.4, "gunmetal").box(8, 9.6, -1.4, 1.4, 9, 10.4, "gunmetal")
    return b


def armour():
    return [vox("vx_chr_torso_marine", tint=["war_red", "red"], rot=FACING)]


def helmet():
    return [vox("vx_chr_helmet_marine", tint=["war_red", "red"], rot=FACING)]


def legs():
    b = B()
    b.box(-8, 8, -4, 4, 7, 11.5, "gunmetal", 1).box(-2, 2, -5, 0, 7.5, 11, "gold")
    for s in (-1, 1):
        b.box(min(s * 0.6, s * 8), max(s * 0.6, s * 8), -4, 4, -6, 8, "orange", 1.6)
        b.box(s * 4.4 - 3, s * 4.4 + 3, -5.4, 0, -3, 3, "white", 1.4)
        b.box(s * 4.6 - 3.6, s * 4.6 + 3.6, -7, 4, -12.5, -6, "gunmetal2", 1.2).box(s * 4.6 - 3.7, s * 4.6 + 3.7, -7.2, 4.2, -8, -6.6, "orange2")
    return b


def backpack():
    b = B()
    b.box(-9, 9, -4, 6, -12, 8, "orange", 3).box(-7, 7, -7, 0, -11, -1, "orange2", 1.8)
    b.box(-9.4, 9.4, -5, 6.4, 3, 9.5, "white", 2.5).ring((0, 1, 9.5), 3, 0.9, "y", "gunmetal")
    for s in (-1, 1):
        b.box(s * 5 - 1, s * 5 + 1, -8, 0, -6, 6, "gunmetal").box(s * 5 - 1.6, s * 5 + 1.6, -8.4, -5, 0.3, 3, "gold")
        b.box(s * 10.5 - 1.8, s * 10.5 + 1.8, -3, 4, -11, -2, "gunmetal", 1.2)
    b.cyl((0, 0, 11), 2.6, 18, "x", "gunmetal")
    return b


def food():
    return [vox("vx_int_food_burger")]


def medpen():
    b = B()
    b.box(-3, 3, -3, 3, -7, 7, "white", 1.4).cyl((0, 0, 9), 2.2, 5, "z", "orange").box(-3.4, 3.4, -3.4, 3.4, 5.5, 7.5, "gunmetal", 0.6)
    b.cyl((0, 0, -9), 2, 5, "z", "gunmetal", 1.4).cyl((0, 0, -12), 0.6, 4, "z", "steel")
    b.box(-1.8, 1.8, -3.6, -2, -5.5, -1, "green_glow")
    b.box(-0.7, 0.7, -3.7, -2, 0.5, 4.5, "lamp_red").box(-2, 2, -3.7, -2, 1.9, 3.1, "lamp_red")
    return b.spin(-32)


def grenade():
    b = B()
    b.ball((0, 0, -3), (8, 8, 9), "orange")
    r = np.hypot(X, Y)
    b.fill((b.g > 0) & ((np.abs((Z + 3) % 5 - 2.5) > 2) | (np.abs((np.degrees(np.arctan2(Y, X)) + 22) % 45 - 22.5) > 19)) & (((X / 8) ** 2 + (Y / 8) ** 2 + ((Z + 3) / 9) ** 2) > 0.78), "orange2")
    b.cyl((0, 0, 7), 3.6, 5, "z", "steel").box(-2, 2, -2, 2, 9, 11.5, "gunmetal")
    b.bar((1, 0, 11), (9, 0, 8), 1, "steel").bar((9, 0, 8), (10.5, 0, -2), 1, "steel").ring((-6, 0, 9), 3, 0.7, "y", "gold")
    return b


def mag():
    b = B()
    for k in range(40):
        z = -12 + k * 0.5
        dx = 4.5 * ((k - 20) / 20.0) ** 2 * (1 if k < 20 else 0.1) - 1
        b.box(-4.5 + dx, 4.5 + dx, -2.6, 2.6, z, z + 0.6, "gunmetal" if k % 6 < 5 else "steel2")
    b.box(-4.2, 3, -3, 3, -4, 3, "orange", 0.6)
    for k in range(2):
        b.cyl((-1.2, 0, 9.5 + k * 3), 1.6, 8, "x", "brass").cyl((-6.2, 0, 9.5 + k * 3), 0.6, 3, "x", "copper", 1.6)
    return b


def crate():
    return [vox("vx_cb_crate_1x1")]


def gem():
    b = B()
    r = np.maximum(np.maximum(np.hypot(X, Y) * 0 + np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.72)
    b.fill((Z > 3) & (Z < 9) & (r < 12 - (Z - 3) * 0.75), "orange").fill((Z <= 3) & (Z > -11) & (r < 12 * (Z + 11.5) / 14.5), "orange")
    b.fill((b.g > 0) & (Z > 8) & (r < 6), "white").fill((b.g > 0) & (np.abs(Z - 3) < 0.5), "white")
    return b.fill((b.g > 0) & (Z < 3) & (np.abs(X + 3 + (Z - 3) * 0.2) < 0.8) & (Y < 0), "white")


def ore():
    return [vox("vx_ore_chunk_2_0")]


def module():
    b = B()
    b.box(-10, 10, -5, 5, -10, 10, "gunmetal", 1.5).box(-8, 8, -6.5, 0, -8, 8, "white", 1.2)
    b.cyl((0, -6.5, 0), 5.6, 2.5, "y", "gunmetal2").ring((0, -7.5, 0), 4.6, 1.1, "y", "orange").cyl((0, -7, 0), 2.4, 3, "y", "cyan")
    for x in (-1, 1):
        for z in (-1, 1):
            b.cyl((x * 6.3, -6.6, z * 6.3), 0.9, 1, "y", "steel2")
        for z in (-5.5, 0, 5.5):
            b.box(x * 12 - 2.4, x * 12 + 2.4, -2, 2, z - 1.4, z + 1.4, "orange2")
    return b


def coin():
    b = B()
    for x, y, z, n in ((-4, 4, -11.5, 4), (5, 0, -11.5, 2)):
        for k in range(n):
            b.cyl((x, y, z + k * 2.4), 6.5, 1.9, "z", "gold").cyl((x, y, z + k * 2.4), 6, 2.4, "z", "gold2")
    b.cyl((2, -3, 2), 9.5, 3, "y", "orange").cyl((2, -4.5, 2), 7.8, 1.2, "y", "orange2")
    b.face([(2, 8.5), (6, 2), (2, -4.5), (-2, 2)], -6, -4, "orange")
    return b


def hide():
    b = B()
    p = [(-5, 11), (-2, 9), (2, 9), (5, 11), (7, 8), (12, 9), (12, 5), (8, 2), (8, -4), (12, -8), (10, -11), (5, -8), (1.5, -9), (0, -13), (-1.5, -9), (-5, -8), (-10, -11), (-12, -8), (-8, -4), (-8, 2), (-12, 5), (-12, 9), (-7, 8)]
    b.face(p, -1.5, 1.5, "orange", 1)
    for x, z, r in ((-3, 4, 1.8), (3, 1, 2.2), (-3.5, -3, 1.6), (2, -5, 1.3), (4, 6, 1.2)):
        b.ball((x, -1.6, z), (r, 0.9, r), "orange2")
    return b


def horn():
    b = B()
    for k in range(60):
        t = k / 59.0
        a = math.radians(200 - 165 * t)
        b.ball((1 + 9.5 * math.cos(a), 0, -5 + 12.5 * math.sin(a) + 1.5), 4.4 * (1 - t) ** 0.7 + 0.5, "ivory" if k % 7 else "ivory2")
    return b.cyl((-8, 0, -8.5), 5, 4, "z", "orange")


def meat():
    b = B()
    b.ball((1, 0, 2), (10, 5, 8.5), "orange").ball((2, -4, 3), (6.5, 2.5, 5), "red").ball((2.5, -5.8, 3), (2.6, 1.5, 2), "ivory")
    b.fill((b.g == M["red"]) & (np.abs((X + Z) % 5 - 2.5) < 0.5), "ivory2")
    b.bar((-6, 0, -4), (-10, 0, -9), 1.6, "ivory").ball((-11, 0, -9), 2, "ivory").ball((-9.5, 0, -11), 2, "ivory")
    return b


def drop():
    b = B().ball((0, 0, -4), 8, "orange")
    b.fill((Z > -3) & (Z < 13) & (np.hypot(X, Y) < 8 * (1 - (Z + 3) / 16) ** 0.8), "orange")
    return b.ball((-3.5, -6, -4), (1.4, 2.2, 3), "white")


def cloud():
    b = B()
    for c, r, m in (((-6, 0, -2), 6, "white"), ((1, 1, 3), 7.5, "white"), ((7, 0, -1), 5.5, "white"), ((0, -3, -4), 5.5, "white2")):
        b.ball(c, r, m)
    b.fill(Z < -7, None)
    for x, z in ((-6, -10), (0, -11.5), (6, -10)):
        b.ball((x, -1, z), 1.4, "orange")
    return b


def leaf():
    b = B()
    d = (np.abs(X) < 6.8 * np.sin(np.clip((Z + 9) / 21.5, 0, 1) * math.pi) ** 0.8) & (Z > -9) & (Z < 12.5)
    f = 0.35 * np.abs(X)
    b.fill(d & (np.abs(Y + 1 - f) < 1.1), "orange")
    b.fill(d & (np.abs(Y + 1.2 - f) < 1.2) & (np.abs((Z - np.abs(X) * 0.8) % 4.5 - 2) < 0.5), "orange2")
    b.bar((0, -1.4, 11), (0, -1.2, -13), 0.9, "white")
    return b.spin(-38)


def canister():
    b = B()
    b.cyl((0, 0, -2), 7, 17, "z", "orange").ball((0, 0, 6), (7, 7, 3.5), "orange").cyl((0, 0, -11.5), 7.6, 2.5, "z", "gunmetal")
    b.cyl((0, 0, -1), 7.4, 5, "z", "white").box(-2.4, 2.4, -8, -6, -3, 1, "cyan")
    b.cyl((0, 0, 10), 2.4, 4, "z", "steel").cyl((0, 0, 12.5), 3.8, 1.6, "z", "gunmetal").ring((0, 0, 9), 6, 0.9, "z", "steel2")
    return b


def ingot():
    b = B()
    for x, z in ((-6.6, -6), (6.6, -6), (0, 1.6)):
        for k in range(13):
            w = 6 - k * 0.14
            b.box(x - w, x + w, -7 + k * 0.14, 7 - k * 0.14, z - 3.5 + k * 0.5, z - 2.9 + k * 0.5, "orange")
        b.box(x - 3, x + 3, -3, 3, z + 2.6, z + 3.6, "orange2")
    return b


def gear():
    b = B()
    r, a = np.hypot(X, Z), np.degrees(np.arctan2(Z, X))
    tooth = np.abs((a + 22.5) % 45 - 22.5) < 11.5 - np.clip(r - 9, 0, 9) * 0.9
    b.fill((np.abs(Y) < 3) & ((r < 9) | ((r < 12.5) & tooth)), "orange")
    b.fill((np.abs(Y) < 3.6) & (r < 7.4), "orange2").fill((np.abs(Y) < 4) & (r < 5.8), "steel").fill(r < 3.2, None)
    return b


def cloth():
    b = B()
    for k, m in enumerate(("white", "orange", "orange2")):
        b.box(-10 + k * 0.4, 10 - k * 0.4, -7, 7, -9 + k * 5.6, -4 + k * 5.6, m, 2.2)
        b.box(-10 + k * 0.4, 10 - k * 0.4, -7.2, -5.5, -6.9 + k * 5.6, -6.2 + k * 5.6, "gunmetal")
    return b


def chip():
    b = B()
    for t in (-7.5, -2.5, 2.5, 7.5):
        b.box(t - 0.9, t + 0.9, -1, 1, -13, 13, "gold").box(-13, 13, -1, 1, t - 0.9, t + 0.9, "gold")
    b.box(-10, 10, -2.5, 2.5, -10, 10, "orange", 0.8).box(-6, 6, -4, 0, -6, 6, "gunmetal2", 0.8).box(-3.4, 3.4, -4.8, -1, -3.4, 3.4, "cyan", 0.5)
    for x, z in ((-8, 8), (8, -8)):
        b.cyl((x, -2.6, z), 0.9, 1, "y", "white")
    return b


def shield():
    p = [(-11, 10), (0, 13), (11, 10), (11, 0), (7.5, -7.5), (0, -13), (-7.5, -7.5), (-11, 0)]
    b = B().face(p, -2, 2.5, "steel", 1)
    q = [(x * 0.82, z * 0.82) for x, z in p]
    b.face(q, -3.5, 1, "orange", 1)
    return b.face([(0, 9.5), (2, 9), (2, -8), (0, -10), (-2, -8), (-2, 9)], -4.6, -2, "white")


def people():
    return [vox("vx_folk_head_hardhat0", loc=(-9, -6, 0), skin="ter_sand", rot=FACING), vox("vx_folk_head_3", loc=(9, 6, 3), skin="wood_warm", rot=FACING)]


def news():
    """A holo tablet with a story and its picture."""
    b = B()
    b.box(-12, 12, -1.5, 2, -10, 10, "gunmetal", 1.5).box(-10.5, 10.5, -2.4, 0, -8.5, 8.5, "white")
    b.box(-9, 9, -3.2, -1, 4.5, 7.2, "orange").box(-9, -0.5, -3, -1, -7, 3, "cyan")
    b.fill((Y > -4) & (Y < -2) & (X > -9) & (X < -0.5) & (Z > -7) & (Z < -3 + 2.5 * np.sin(X * 0.9)), "engine_dim")
    for z in (2, -0.7, -3.4, -6.1):
        b.box(1, 9 if z > -6 else 6, -3, -1, z - 0.7, z + 0.7, "steel2")
    return b


def law():
    b = B()
    b.cyl((0, 0, -11.5), 6.5, 2.5, "z", "gunmetal").cyl((0, 0, 0), 1.1, 22, "z", "steel").ball((0, 0, 11.5), 2, "orange")
    b.box(-11, 11, -1, 1, 7.6, 9.6, "orange", 0.8)
    for s in (-1, 1):
        for d in (-1, 1):
            b.bar((s * 9.5, 0, 8), (s * 9.5 + d * 3.4, 0, -2), 0.5, "steel2")
        b.fill((((X - s * 9.5) ** 2 + Y ** 2) / 20 + ((Z + 2) / 4) ** 2 < 1) & (Z < -1.6), "white")
    return b


def cuffs():
    """Open handcuffs on a short chain."""
    b = B()
    for s, z in ((-1, -2), (1, 2)):
        b.ring((s * 7.4, 0, z), 5.0, 1.7, "y", "steel2")
        b.box(s * 7.4 - 2.6, s * 7.4 + 2.6, -2.8, 2.8, z + 3.6, z + 8, "orange", 1).box(s * 7.4 - 0.6, s * 7.4 + 0.6, -3.4, 0, z + 5, z + 6.8, "dark")
    b.ring((-1.3, 0, -0.8), 1.7, 0.7, "y", "gunmetal2").ring((1.3, 0, 0.8), 1.7, 0.7, "z", "gunmetal2")
    return b


def badge():
    """A police star: one lit per wanted level."""
    b = B()
    b.face(star(5, 13.5, 6.2, c=(0, -1)), -2, 2.5, "orange", 2)
    b.cyl((0, -2.4, -1), 4.2, 2.4, "y", "steel2").cyl((0, -3.4, -1), 2.6, 2, "y", "orange")
    return b


def scan():
    """A crate in a scanner's brackets, the beam across it."""
    b = B()
    b.box(-6, 6, -3, 6, -6, 6, "gunmetal2", 1).box(-6.4, 6.4, -3.4, 6.4, -1.2, 0.2, "gunmetal")
    b.box(-2, 2, -3.8, 0, 1.4, 4.4, "white")
    for x in (-1, 1):
        for z in (-1, 1):
            b.box(min(x * 12, x * 5.5), max(x * 12, x * 5.5), -5, -3, min(z * 12, z * 10), max(z * 12, z * 10), "orange")
            b.box(min(x * 12, x * 10), max(x * 12, x * 10), -5, -3, min(z * 12, z * 5.5), max(z * 12, z * 5.5), "orange")
    return b.box(-12.5, 12.5, -6, -4.6, -0.7, 0.7, "cyan")


def find():
    """A magnifying glass, its rim in the tint."""
    b = B()
    b.bar((4.2, 0, -4.2), (12, 0, -12), 1.9, "gunmetal2", 2.5).bar((3.2, 0, -3.2), (5.4, 0, -5.4), 2.1, "steel2")
    b.cyl((-3, 0, 3), 7.6, 1.4, "y", "cyan").ring((-3, 0, 3), 8, 1.9, "y", "orange")
    return b.box(-6.4, -4.8, -1.4, -0.4, 4.4, 7.6, "white").box(-8, -6.4, -1.4, -0.4, 2.8, 4.4, "white")


def cell():
    """A barred cell door with its lock."""
    b = B()
    b.box(-10.5, 10.5, -2, 2.5, -12.5, 12.5, "gunmetal", 1).fill((np.abs(X) < 8) & (np.abs(Z) < 10), None)
    for x in (-6, -2, 2, 6):
        b.cyl((x, 0, 0), 0.95, 21, "z", "steel2")
    b.box(-8.5, 8.5, -1.4, 1.4, 4.4, 5.8, "steel2").box(-8.5, 8.5, -1.4, 1.4, -5.8, -4.4, "steel2")
    return b.box(3.4, 9.4, -4, 2, -3.4, 3.4, "orange", 1).cyl((6.4, -4, 0.6), 1, 1.4, "y", "dark").box(6, 6.8, -4.6, -3, -1.8, 0.6, "dark")


def play():
    return B().face([(-8, 11.5), (-8, -11.5), (11.5, 0)], -3, 3, "orange", 2)


def save():
    """A data cartridge."""
    b = B()
    b.face([(-10, 11), (7, 11), (11, 7), (11, -11), (-10, -11)], -2.2, 2.2, "orange", 1)
    b.box(-6, 6, -3.4, 0, 4, 11, "steel").box(1.5, 4.2, -4, 0, 5, 10, "gunmetal2")
    b.box(-7, 8, -3.2, 0, -9.5, 0.5, "white")
    for z in (-2, -4.8, -7.4):
        b.box(-5.5, 6.5, -3.8, -2, z - 0.5, z + 0.5, "steel2")
    return b


def power():
    b = B().ring((0, 0, -1), 9, 2, "y", "orange", (0, 360))
    b.fill((np.abs(X) < 4.5) & (Z > 3), None)
    return b.bar((0, 0, 1), (0, 0, 12), 1.9, "white")


def trophy():
    return [vox("vx_decor_trophy", tint=["gold", "gold2"])]


def pick():
    """A pickaxe: the mining trigger."""
    b = B()
    b.bar((-10, 0, -11), (3.4, 0, 2.6), 1.6, "wood_warm").bar((-10.6, 0, -11.6), (-7, 0, -8), 2.1, "gunmetal")
    r = np.hypot(X + 9, Z + 9)
    a = np.degrees(np.arctan2(Z + 9, X + 9))
    b.fill((np.abs(r - 18) < 3.0 * np.clip(1 - np.abs(a - 45) / 50, 0, 1) + 0.3) & (np.abs(Y) < 2.4) & (np.abs(a - 45) < 47), "orange")
    return b.fill((np.abs(r - 18) < 3.4) & (np.abs(Y) < 3) & (np.abs(a - 45) < 8), "steel2")


def missile():
    b = B()
    b.cyl((0, 0, -1), 3.4, 15, "z", "white").cyl((0, 0, 9), 3.4, 6, "z", "orange", 0.7).cyl((0, 0, 1.6), 3.7, 1.8, "z", "gunmetal")
    for a, c in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        for k in range(12):
            w = 7.4 - max(0, k - 5) * 0.62
            b.box(min(a * 3, a * w) - 0.7 * abs(c), max(a * 3, a * w) + 0.7 * abs(c), min(c * 3, c * w) - 0.7 * abs(a), max(c * 3, c * w) + 0.7 * abs(a), -9.5 + k * 0.5, -8.9 + k * 0.5, "orange")
    b.cyl((0, 0, -9.4), 2.2, 2, "z", "gunmetal").cyl((0, 0, -12), 0.6, 4, "z", "lamp_amber", 2)
    return b.spin(-38)


def flare():
    """Three decoys burning away on their smoke."""
    b = B()
    for a, r in ((-50, 11), (0, 13), (50, 11)):
        x, z = math.sin(math.radians(a)), math.cos(math.radians(a))
        b.bar((x * 1.5, 0, z * 1.5 - 7), (x * (r - 2), 0, z * (r - 2) - 5), 0.7, "orange", 1.9)
        b.ball((x * r, 0, z * r - 5), 3.4, "orange").ball((x * r, -1.4, z * r - 5), 2.7, "white")
    return b.box(-5, 5, -3.5, 3.5, -12.5, -6.5, "gunmetal", 1).box(-3.4, 3.4, -4, 0, -10.4, -8.6, "steel2")


def boost():
    """An engine bell with its flame."""
    b = B()
    f = [(-6, 1), (6, 1), (5.4, -4), (3, -9), (0, -13.5), (-3, -9), (-5.4, -4)]
    b.face(f, -2.4, 2.4, "engine", 1)
    b.cyl((0, 0, 9.5), 5.6, 7, "z", "gunmetal2", 3.8).cyl((0, 0, 4), 8, 5, "z", "steel2", 5.6)
    return b.cyl((0, 0, 7.4), 6.2, 1.8, "z", "orange", 5.8).spin(-38)


def roll():
    """A tumble: an arrow turning round on itself."""
    b = B().ring((0, 0, 0), 9, 2.2, "y", "orange", (75, 360))
    b.face([(8.4, 8.5), (0.5, 13.8), (0.5, 3.6)][::-1], -2.6, 2.6, "orange")
    return b.ball((0, 0, 0), 3.4, "white")


def fist():
    b = B()
    b.box(-8, 7, -4.5, 5, -5, 6, "gunmetal2", 2)
    for k in range(4):
        b.box(-8.4 + k * 3.8, -4.9 + k * 3.8, -6.6, 0, -1.5, 7, "orange", 1.4)
    b.box(-6, 5, -7.6, -3, -4.6, -1, "steel2", 1.5)
    return b.box(-5.6, 5, -3.6, 4.2, -12.5, -5.5, "gunmetal").box(-6.4, 5.8, -4.4, 5, -9, -6.6, "orange", 0.6)


def hand():
    """An open glove: use what is in front of you."""
    b = B()
    b.box(-6, 6, -2.6, 2.6, -6.5, 3.5, "orange", 2)
    for k, z in enumerate((9.5, 12.6, 11.6, 8.4)):
        b.bar((-4.6 + k * 3.05, 0, 1), (-5.2 + k * 3.5, 0, z - 1.3), 1.45, "orange")
    b.bar((-4.6, 0, -4), (-10.6, 0, 1.6), 1.7, "orange")
    b.box(-3.6, 3.6, -3.4, 0, -4, 1.2, "white", 1)
    return b.box(-5.4, 5.4, -3.2, 3.2, -12.5, -6.6, "gunmetal", 0.8).box(-5.8, 5.8, -3.6, 3.6, -8.6, -7.2, "steel2", 0.4)


def wrist():
    """The Wristlink: a screen on a cuff."""
    b = B()
    b.box(-5.5, 5.5, -1, 5, -13, 13, "gunmetal", 1.4)
    for z in (-11, -8.6, 8.6, 11):
        b.box(-4, 4, -1.8, 0, z - 0.5, z + 0.5, "steel2")
    b.box(-9.5, 9.5, -3.6, 2.4, -7.5, 7.5, "orange", 1.4).box(-7.6, 7.6, -4.6, 0, -5.6, 5.6, "dark").box(-6, 6, -5.2, -3, -4.2, 4.2, "cyan")
    return b.box(-4.6, 1, -5.8, -3, 1, 2.4, "white").box(-4.6, 4.4, -5.8, -3, -1.6, -0.2, "white")


def bolt():
    return B().face([(3, 13), (-8, -1.5), (-1.2, -1.5), (-4, -13), (8, 2.8), (1.2, 2.8), (6.6, 13)], -2.8, 2.8, "orange", 2)


def burst():
    """A blast: a hot core throwing out shards."""
    b = B().face(star(8, 13.5, 6.6), -1.6, 2.4, "orange", 1)
    return b.face(star(8, 8.4, 4.6, 112.5), -3.4, 0, "white", 1).ball((0, -3.4, 0), 2.4, "lamp_amber")


def dash():
    b = B()
    for k in range(3):
        x = -10 + k * 7
        b.face([(x, 10.5), (x + 4.6, 10.5), (x + 11.6, 0), (x + 4.6, -10.5), (x, -10.5), (x + 6.6, 0)], -2.2, 2.2, "orange" if k else "steel2", 1)
    return b


def mine():
    """A proximity mine with its horns."""
    b = B().ball((0, 0, 0), 7.6, "gunmetal2").fill((np.abs(Z) < 1.6) & (X ** 2 + Y ** 2 + Z ** 2 < 66), "orange")
    for x, y, z in ((0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0), (0.7, 0, 0.7), (-0.7, 0, 0.7), (0.7, 0, -0.7), (-0.7, 0, -0.7)):
        b.bar((x * 7, y * 7, z * 7), (x * 11, y * 11, z * 11), 1.2, "steel").ball((x * 11.8, y * 11.8, z * 11.8), 1.8, "orange")
    return b.ball((0, -7, 3.6), 1.9, "red_glow")


def drone():
    b = B().box(-5, 5, -5, 5, -3, 4, "gunmetal2", 2).box(-3, 3, -6, 0, -1.6, 2, "dark", 0.6).ball((0, -5.4, 0.2), 1.6, "cyan")
    for s in (-1, 1):
        b.bar((s * 4, 0, 1), (s * 10, 0, 3), 1, "steel").cyl((s * 10, 0, 3.4), 3.6, 5, "z", "orange").cyl((s * 10, 0, 3.4), 2.4, 5.6, "z", "dark")
        b.cyl((s * 10, 0, -1.4), 0.8, 4.6, "z", "lamp_amber", 2.2)
    return b.bar((2.6, 0, 3), (4.4, 0, 9.6), 0.5, "steel").ball((4.4, 0, 9.8), 1.1, "orange")


def ghost():
    """Half a ship: the cloak."""
    g = V.read_vox(os.path.join(V.SOURCE, "vx_ship_sparrow.vox"))
    x, y, z = np.indices(g.shape)
    on = g > 0
    far = y > g.shape[1] * 0.5
    g[on & far & ((x + y + z) % 3 != 0)] = 0
    g[(g > 0) & far] = M["orange"]
    return [dict(g=g, rot=(0, 0, 128))]


NAMES = ["ship", "fleet", "industry", "research", "factions", "galaxy", "exchange", "records", "menu", "race", "jobs", "alert",
         "overlay", "home", "map", "inventory", "corp", "craft", "combat", "onfoot", "salvage", "backroom", "rescue", "gun",
         "armour", "helmet", "legs", "backpack", "food", "medpen", "grenade", "mag", "crate", "gem", "ore", "module",
         "coin", "hide", "horn", "meat", "drop", "cloud", "leaf", "canister", "ingot", "gear", "cloth", "chip",
         "shield", "people", "news", "law", "play", "save", "power", "trophy", "cuffs", "badge", "scan", "cell",
         "pick", "missile", "flare", "boost", "roll", "fist", "hand", "wrist", "bolt", "burst", "dash", "mine", "drone", "ghost", "tram", "lift", "find"]
VIEW = {"galaxy": (52, -20), "map": (34, -24), "ship": (48, 0), "fleet": (48, 0), "gun": (14, -16), "salvage": (14, -14),
        "onfoot": (14, -20), "armour": (14, -20), "helmet": (14, -28), "people": (12, -22), "combat": (14, -24), "overlay": (14, -24),
        "ore": (28, -24), "crate": (30, -30), "inventory": (30, -30), "gem": (24, -14),
        "ghost": (48, 0), "roll": (14, -20), "dash": (14, -20), "bolt": (14, -24), "burst": (14, -20), "hand": (14, -18), "fist": (16, -20)}


# ----------------------------------------------------------------- render


def render(name):
    """Both passes of one icon: (colour, tint share) as float RGBA arrays."""
    import bpy
    from mathutils import Euler, Matrix, Vector
    import brand_render as R
    fn = {"map": map_}.get(name) or globals()[name]
    made = fn()
    s = R.reset((CELL * 2, CELL * 2), 40)
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.cycles.max_bounces = 3
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.6, 0.8, 1)
    s.world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    pts = []
    for k, p in enumerate([dict(g=made.g)] if isinstance(made, B) else made):
        g = p["g"]
        if not p.get("raw"):                 # crop, so turning is about its middle
            i = np.nonzero(g)
            g = g[tuple(slice(a.min(), a.max() + 1) for a in i)]
        ob = R.fast_mesh(g, "icon%d" % k)
        mat = Matrix.Translation(Vector(p.get("loc", (0, 0, 0)))) @ Euler([math.radians(a) for a in p.get("rot", FRONT)], "XYZ").to_matrix().to_4x4() @ Matrix.Scale(p.get("scale", 1.0), 4)
        ob.data.transform(mat)
        co = np.empty(len(ob.data.vertices) * 3, np.float32)
        ob.data.vertices.foreach_get("co", co)
        pts.append(co.reshape(-1, 3))
    pts = np.concatenate(pts)
    # camera: frame what is there
    el, yaw = (math.radians(a) for a in VIEW.get(name, (22, -26)))
    back = np.array([math.sin(yaw) * math.cos(el), -math.cos(yaw) * math.cos(el), math.sin(el)])
    right = np.array([math.cos(yaw), math.sin(yaw), 0])
    up = np.cross(back, right)
    u, v = pts @ right, pts @ up
    span = max(np.ptp(u), np.ptp(v)) * 1.1
    mid = right * (u.max() + u.min()) / 2 + up * (v.max() + v.min()) / 2 + back * (pts @ back).mean()
    cam = R.camera(mid + back * span * 4, mid, ortho=span)
    cam.rotation_euler = Matrix((right, up, back)).transposed().to_euler()
    # key from the top left, a soft fill from the right and a cool rim behind
    for d, e, col, ang in ((-right * 0.8 + up * 1.1 + back * 0.9, 3.4, (1, 0.96, 0.9), 12), (right + back * 0.5, 0.7, (0.6, 0.75, 1), 40), (up * 0.8 - back + right * 0.6, 1.6, (0.6, 0.8, 1), 20)):
        L = R.light_sun((0, 0, 0), e, col, ang)
        L.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()
    tint = {}
    for m in bpy.data.materials:
        p = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
        idx = int(m.name.split("_")[1]) if m.name.startswith("vox_") else -1
        if p is None:
            continue
        p.inputs["Roughness"].default_value = 0.6
        p.inputs["Metallic"].default_value *= 0.35
        if idx in (M["orange"], M["orange2"]) or idx >= 240:
            tint[m.name] = 0.62 if idx in (M["orange2"], 242) else 1.0
            p.inputs["Emission Strength"].default_value = 0
        elif p.inputs["Emission Strength"].default_value > 0:
            p.inputs["Emission Strength"].default_value = 0.8
    out = []
    from PIL import Image
    for k in (0.0, 1.0):
        for n, w in tint.items():
            p = bpy.data.materials[n].node_tree.nodes["Principled BSDF"]
            p.inputs["Base Color"].default_value = (k * w, k * w, k * w, 1)
            p.inputs["Metallic"].default_value = 0
        f = "/tmp/_icon_%s_%d.png" % (name, int(k))
        s.render.filepath = f
        bpy.ops.render.render(write_still=True)
        out.append(np.asarray(Image.open(f).convert("RGBA").resize((CELL, CELL), Image.LANCZOS)).astype(float))
        os.remove(f)
    return out


def finish(a, b):
    """(colour cell, tint cell): a crisp dark edge under the colour, and the
    tint's share of each pixel as grey."""
    from PIL import Image, ImageFilter
    al = Image.fromarray(np.maximum(a[..., 3], b[..., 3]).astype(np.uint8))
    edge = np.asarray(al.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2))).astype(float) / 255 * 0.8
    k = np.asarray(al).astype(float) / 255
    oa = k + edge * (1 - k)
    rgb = a[..., :3] * (k / np.maximum(oa, 1e-4))[..., None]
    col = np.dstack([rgb, oa * 255])
    share = np.clip(b[..., :3] - a[..., :3], 0, 255).mean(axis=2) * k / np.maximum(oa, 1e-4)
    return np.clip(col, 0, 255).astype(np.uint8), np.dstack([share, share, share, np.full_like(share, 255)]).clip(0, 255).astype(np.uint8)


def main():
    from PIL import Image
    args = sys.argv[1:]
    sheet = args[args.index("--sheet") + 1] if "--sheet" in args else None
    want = [a for a in args if a in NAMES] or NAMES
    rows = (len(NAMES) + COLS - 1) // COLS
    size = (COLS * CELL, rows * 2 * CELL)
    path = os.path.join(OUT, "icons.png")
    im = Image.open(path).convert("RGBA") if os.path.exists(path) and len(want) < len(NAMES) else Image.new("RGBA", size, (0, 0, 0, 0))
    if im.size != size:
        im2 = Image.new("RGBA", size, (0, 0, 0, 0))
        old = im.height // 2                 # new rows: the tint cells move down
        im2.paste(im.crop((0, 0, im.width, old)), (0, 0))
        im2.paste(im.crop((0, old, im.width, im.height)), (0, rows * CELL))
        im = im2
    for n in want:
        k = NAMES.index(n)
        col, share = finish(*render(n))
        at = (k % COLS * CELL, k // COLS * CELL)
        im.paste(Image.fromarray(col, "RGBA"), at)
        im.paste(Image.fromarray(share, "RGBA"), (at[0], at[1] + rows * CELL))
    im.save(path)
    with open(os.path.join(OUT, "icons.json"), "w") as f:
        json.dump({"cell": CELL, "cols": COLS, "rows": rows, "names": NAMES}, f)
    if sheet:
        a = np.asarray(im).astype(float)
        top, low = a[:rows * CELL], a[rows * CELL:]
        t = np.array([240, 138, 36]) / 255.0
        rgb = np.clip(top[..., :3] + low[..., :3] * t, 0, 255)
        al = top[..., 3:] / 255
        big = Image.fromarray((rgb * al + np.array([16, 24, 36]) * (1 - al)).astype(np.uint8))
        out = Image.new("RGB", (big.width, big.height + rows * 40), (16, 24, 36))
        out.paste(big, (0, 0))
        for k in range(len(NAMES)):          # and at menu size
            c = big.crop((k % COLS * CELL, k // COLS * CELL, k % COLS * CELL + CELL, k // COLS * CELL + CELL)).resize((28, 28), Image.LANCZOS)
            out.paste(c, (k % COLS * CELL + 40, big.height + k // COLS * 40 + 6))
        out.save(sheet)


if __name__ == "__main__":
    main()
