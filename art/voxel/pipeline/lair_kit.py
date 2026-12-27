"""What the pieces of the criminal bases are drawn with (lair_decks.py,
lair_yard.py, lair_club.py): fine voxels (finer.py) written in world voxels.
A quick Model, worn iron, chains, rivets, bottles and small letters."""
import math
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import voxlib  # noqa: E402
from mother_decks import fit  # noqa: E402

M = voxlib.M
TAU = math.tau
# where a thing has been rubbed, and what colour it is there: patches, never speckle
WORN = {"opt_iron2": "soot", "gunmetal2": "opt_iron2", "grime": "soot", "rust_streak": "bark2", "bare_metal": "opt_iron", "corv_navy": "corv_navy2",
        "olive2": "soot", "ter_rego2": "grime", "red2": "red_dark", "ochre2": "rust_streak", "copper": "rust_streak", "war_red2": "red_dark"}
RUNS = ("opt_iron2", "gunmetal2", "grime", "olive2", "corv_navy", "ter_conc")


class Model(F.Model):
    """finer.Model, touching only the cells a small shape can reach."""

    def _near(self, lo, hi):
        half = np.array((self.sx / 4.0, self.sy / 4.0, 0.0))
        a = np.clip(np.floor((np.asarray(lo, float) + half) * 2) - 1, 0, None).astype(int)
        b = np.minimum(np.ceil((np.asarray(hi, float) + half) * 2) + 1, self.g.shape).astype(int)
        if (b <= a).any():
            return None
        X, Y, Z = (np.arange(p, q) * 0.5 + 0.25 - h for p, q, h in zip(a, b, half))
        return tuple(slice(p, q) for p, q in zip(a, b)), X[:, None, None], Y[None, :, None], Z[None, None, :]

    def _set(self, cut, on, mat, only_empty=False, only_solid=False):
        g = self.g[cut]
        on = np.broadcast_to(on, g.shape)
        if only_empty:
            on = on & (g == 0)
        if only_solid:
            on = on & (g != 0)
        g[on] = F.mat_id(mat)
        return self

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        n = self._near((x0, y0, z0), (x1, y1, z1))
        if n:
            cut, X, Y, Z = n
            self._set(cut, (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (Z >= z0) & (Z <= z1), mat, **kw)
        return self

    def ellipsoid(self, c, r, mat, **kw):
        c, r = np.asarray(c, float), np.asarray(r, float)
        n = self._near(c - r, c + r)
        if n:
            cut, X, Y, Z = n
            self._set(cut, ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1, mat, **kw)
        return self

    def dot(self, x, y, z, mat, r=0.5):
        return self.ellipsoid((x, y, z), (r, r, r), mat)

    def cylinder(self, c, r, length, axis, mat, r2=None, **kw):
        far = max(r, r2 or 0)
        ax = "xyz".index(axis)
        lo, hi = np.asarray(c, float) - far, np.asarray(c, float) + far
        lo[ax], hi[ax] = c[ax], c[ax] + length
        n = self._near(lo, hi)
        if n:
            cut, X, Y, Z = n
            p = [X - c[0], Y - c[1], Z - c[2]]
            a = p.pop(ax)
            rr = r if r2 is None else r + (r2 - r) * np.clip(a / length, 0, 1)
            self._set(cut, (a >= 0) & (a <= length) & (p[0] ** 2 + p[1] ** 2 <= rr * rr), mat, **kw)
        return self


def grid(m):
    return np.broadcast_arrays(*m._grid())


def disc(m, x, y, r, z0, z1, mat, r0=0.0):
    """A round slab, or a ring from r0 to r."""
    n = m._near((x - r, y - r, z0), (x + r, y + r, z1))
    if n:
        cut, X, Y, Z = n
        d = np.hypot(X - x, Y - y)
        m._set(cut, (d <= r) & (d >= r0) & (Z >= z0) & (Z <= z1), mat)


def studs(m, x, y, r, z, n, mat="bare_metal", s=0.6, off=0.0):
    """Rivet heads in a round."""
    for k in range(n):
        a = (k + off) * TAU / n
        m.dot(x + r * math.cos(a), y + r * math.sin(a), z, mat, s)


def rivets(m, a, b, n, mat="bare_metal", s=0.6):
    """n rivet heads in a row from a to b."""
    for t in np.linspace(0, 1, n):
        m.dot(*(p + (q - p) * t for p, q in zip(a, b)), mat, s)


def band(m, x, y, r, z0, z1, mat, n=0, bolt="bare_metal"):
    """A hoop round something r thick, with n bolts in it."""
    disc(m, x, y, r + 0.6, z0, z1, mat, r - 2)
    if n:
        studs(m, x, y, r + 0.6, (z0 + z1) / 2, n, bolt, 0.6, 0.5)


def tube(m, pts, mat, r=1.0, clamp=None):
    """A pipe or cable through 3D points, a collar at the bends."""
    for a, b in zip(pts, pts[1:]):
        m.bar(a, b, max(r, 0.4), mat)
    if clamp:
        for p in pts[1:-1]:
            m.dot(*p, clamp, r + 0.5)


def chain(m, a, b, r=0.9):
    """Links from a to b, every second one seen edge on."""
    a, b = np.array(a, float), np.array(b, float)
    v = b - a
    L = float(np.linalg.norm(v))
    v /= L
    if not hasattr(m, "bar"):                                      # a model in whole voxels (line_decks.py)
        import deck_kit
        n = max(2, int(L / 4.0))
        for k in range(n):
            deck_kit.line3(m, tuple(a + v * L * k / n), tuple(a + v * L * (k + 0.72) / n), "opt_iron" if k % 2 else "bare_metal", r=r if k % 2 else r * 0.55)
        return
    side = np.cross(v, (0.0, 1.0, 0.0))
    side /= max(np.linalg.norm(side), 1e-6)
    n = max(2, int(L / (r * 3.6)))
    step = L / n
    w = max(0.5, r * 0.42)
    for k in range(n):
        p, q = a + v * step * (k - 0.12), a + v * step * (k + 1.12)
        if k % 2:
            m.bar(p, q, w, "bare_metal")
        else:
            for s in (-1, 1):
                m.bar(p + side * s * r + v * r * 0.6, q + side * s * r - v * r * 0.6, w, "opt_iron")
            for e in (p + v * r * 0.4, q - v * r * 0.4):
                m.bar(e - side * r, e + side * r, w, "opt_iron")


def bottle(m, x, y, z, mat, tall=4):
    """A round bottle with a shoulder, a neck and a cork."""
    m.cylinder((x + 1, y + 1, z), 1.15, tall - 0.5, "z", mat)
    m.cylinder((x + 1, y + 1, z + tall - 0.5), 0.6, 1, "z", mat)
    m.cylinder((x + 1, y + 1, z + tall + 0.5), 0.6, 0.5, "z", "bark")


def crate(m, x, y, z, w, d, h, mat, trim):
    """A box with an iron edge, corner plates and a hasp."""
    m.box(x, y, z, x + w, y + d, z + h, mat)
    for a in (x, x + w - 0.5):
        m.box(a, y, z, a + 0.5, y + 0.5, z + h, trim)
        m.box(a, y, z + h - 0.5, a + 0.5, y + d, z + h, trim)
    for b in (z, z + h - 0.5):
        m.box(x, y, b, x + w, y + 0.5, b + 0.5, trim)
    m.box(x, y + d - 0.5, z + h - 0.5, x + w, y + d, z + h, trim)
    m.box(x + 0.5, y, z + h * 0.6, x + w - 0.5, y + 0.5, z + h * 0.6 + 0.5, trim)
    m.box(x + w / 2 - 1, y - 0.5, z + h * 0.45, x + w / 2 + 1, y, z + h * 0.8, "bare_metal")


def plate(m, x0, x1, z0, z1, y, mat, seam="soot", bolt="bare_metal"):
    """A plate riveted to the south face that stands at y."""
    m.box(x0, y - 0.5, z0, x1, y, z1, seam)
    m.box(x0 + 0.5, y - 1, z0 + 0.5, x1 - 0.5, y, z1 - 0.5, mat)
    if bolt:
        for x in (x0 + 1.5, x1 - 2):
            for z in (z0 + 1.5, z1 - 2):
                m.box(x, y - 1.5, z, x + 0.5, y - 1, z + 0.5, bolt)


def lamp(m, x, y, z, w=2.0, h=1.5, mat="lamp_red", case="soot"):
    """A caged lamp on a south face at y."""
    m.box(x - w - 0.5, y - 1.5, z - h - 0.5, x + w + 0.5, y, z + h + 0.5, case)
    m.box(x - w, y - 2, z - h, x + w, y - 0.5, z + h, mat)
    for q in np.arange(x - w + 1, x + w - 0.4, 1.5):
        m.box(q, y - 2.5, z - h - 0.5, q + 0.5, y - 2, z + h + 0.5, case)
    m.box(x - w - 0.5, y - 3, z + h + 0.5, x + w + 0.5, y, z + h + 1, case)


def wheel(m, x, y, z, r, mat, spoke=None):
    """A hand wheel facing south."""
    n = m._near((x - r, y - 1, z - r), (x + r, y, z + r))
    cut, X, Y, Z = n
    d = np.hypot(X - x, Z - z)
    m._set(cut, (d <= r) & (d > r - 1) & (Y > y - 1) & (Y < y), mat)
    for k in range(3):
        a = math.pi / 2 + k * TAU / 3
        m.bar((x, y - 0.5, z), (x + (r - 0.5) * math.cos(a), y - 0.5, z + (r - 0.5) * math.sin(a)), 0.4, spoke or mat)
    m.dot(x, y - 0.5, z, spoke or mat, 0.9)


FONT = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789' -.%", (
    "010101111101101 110101110101110 011100100100011 110101101101110 111100110100111 111100110100100 011100101101011 101101111101101 111010010010111 001001001101010 "
    "101101110101101 100100100100111 101111111101101 110101101101101 010101101101010 110101110100100 010101101110011 110101110101101 011100010001110 111010010010010 "
    "101101101101111 101101101101010 101101111111101 101101010101101 101101010010010 111001010100111 010101101101010 010110010010111 110001010100111 110001010001110 "
    "101101111001001 111100110001110 011100111101111 111001010010010 111101010101111 111101111001110 010010000000000 000000000000000 000000111000000 000000000000010 "
    "101001010100101").split()))


def letters(m, x, y, z, text, mat, worn=None, lost=0.0, px=0.5, tall=False):
    """Words on a south face at y, 5 pixels high, their feet at z. worn and
    lost: a random.Random and the share of the paint that has come off. Set into
    the face where there is one: letters that stand out fill their own gaps in
    the game's view, and R and D read as blots. tall: 7 pixels high, with the gaps two pixels deep."""
    x, z = math.floor(x * 2 + 0.5) / 2, math.floor(z * 2 + 0.5) / 2              # on whole cells, or strokes come out double
    rows = [(6, 1), (4, 2), (3, 1), (1, 2), (0, 1)] if tall else [(4 - q, 1) for q in range(5)]
    for i, c in enumerate(text.upper()):
        for k, on in enumerate(FONT.get(c, FONT[" "])):
            if on == "1" and not (worn and worn.random() < lost):
                low, high = rows[k // 3]
                a, b = x + (i * 4 + k % 3) * px, z + low * px
                i0, j0, k0 = round(a * 2) + m.sx // 2, round(y * 2) + m.sy // 2, round(b * 2)
                back = y if m.g[i0, j0, k0] else y - 0.5
                m.box(a, back, b, a + px, back + 0.5, b + high * px, mat)


def width(text, px=0.5):
    return (len(text) * 4 - 1) * px


def done(m, seed, much=0.3, run=0.22, soft=True):
    """Rubbed patches with clean edges and rust that has run; the border cut off."""
    if much or run:
        n = F.noise3(m.g.shape, 11, seed)
        s = F.noise3((m.sx, m.sy, max(3, m.sz // 6)), 3.4, seed + 1)
        s = np.repeat(s, 7, axis=2)[:, :, :m.sz]
        was = m.g.copy()
        for a, b in WORN.items():
            m.g[(was == M[a]) & (n > 1 - much)] = M[b]
        for a in RUNS:
            m.g[(was == M[a]) & (s > 1 - run) & (n < 0.5)] = M["rust_streak"]
    m.soft = soft
    return fit(m)


def save(pieces, name_of, args, whole=()):
    """Write the pieces asked for (all without args). `whole`: those the game
    turns, which must stay one sheet."""
    want = [a for a in args if not a.startswith("--")]
    total = 0.0
    for n, fn in pieces.items():
        if want and n not in want:
            continue
        m = fn()
        if not isinstance(m, F.Model):                             # the hall kit, still interior.py's
            m.export(name_of(n), blend=False, preview=False)
            continue
        total += F.export_cut(m, name_of(n), 0 if n in whole else 5)
    print("%.0f MB" % total)
