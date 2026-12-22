"""Galaxy at Large: HEADS kit, everything from the neck up that the character
creator (godot/src/stations/creator.gd) changes about you: faces, eyes,
brows, hair, beards, face marks, accessories and hats.

Run from the repo root:
    python3 art/voxel/pipeline/heads.py [names...] [--fast]

Layers on the body like suits.py (same pivot, feet at z = 0, facing +x),
but built at FOUR times the body's voxel resolution (manifest "fine": 0.25):
a face is 16 voxels wide, room for eyes with whites, lids and lashes, a nose
and lips. Each model is cropped to what it fills; the manifest's "base" says
how high its lowest slice sits (voxel.gd put).

"orange" / "orange2" is the layer's own colour slot and its shade: skin on
heads, hair colour on hair, brows and beards, the hat colour on hats.

MASK: every layer also carries the head (hair: the trunk too) as an
invisible stand-in (material 239), so hair down your back is hidden by your
face and chest when you face the camera, whichever way you turn.

Landmarks (x forward, y left, z up): head x, y -8..8, z 56..76; eyes 65..68;
shoulders 52. Everything above z 64 is the same on every head, so any hair,
brow or hat fits any face.

vx_chr_head_<shape> HEADS     vx_chr_eyes_<colour> EYES
vx_chr_brow_<style> BROWS     vx_chr_hair_<style>  HAIR
vx_chr_beard_<style> BEARDS   vx_chr_mark_<key>    MARKS
vx_chr_extra_<key>  EXTRAS    vx_chr_helmet_<hat>  HATS
"""
import functools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
SX, SY, SZ = F.SX * 2, F.SY * 2, F.SZ * 2
_x = np.arange(SX) + 0.5 - SX / 2.0
_y = np.arange(SY) + 0.5 - SY / 2.0
_z = np.arange(SZ) + 0.5
X, Y, Z = np.meshgrid(_x, _y, _z, indexing="ij")
AY = np.abs(Y)

HEADS = ("round", "square", "long", "slim", "broad", "rugged")
# colour: (iris, its lower, brighter half); "odd" has one of each
EYES = {
    "brown": ("wood_warm2", "wood_warm"), "dark": ("umbra_black", "wood_warm2"), "hazel": ("wood_warm", "ochre"),
    "honey": ("wood_warm", "gold"), "green": ("atlas_green2", "atlas_green"), "moss": ("olive2", "leaf2"),
    "teal": ("teal2", "teal"), "blue": ("blue2", "blue"), "ice": ("blue", "rock_ice"), "grey": ("steel2", "steel"),
    "violet": ("umbra_violet", "umbra_seam"), "crimson": ("war_red2", "red"), "odd": ("blue2", "blue", "wood_warm", "gold"),
    "amber": ("wood_warm2", "opt_yellow"), "cyan": ("teal2", "cyan_dim"), "red": ("red_dark", "red_glow_dim"),
    "neon": ("atlas_green2", "green_glow_dim"),
}
BROWS = ("straight", "arched", "heavy", "stern", "thin", "slit")
HAIR = ("buzz", "crop", "mohawk", "long", "bun", "braids", "fade", "slick", "side", "spikes", "curls", "afro", "bob", "pony",
        "dreads", "topknot", "undercut", "pomp", "mullet", "captain", "waves", "cornrows", "pigtails", "curtains", "liberty")
BEARDS = ("stubble", "tash", "goatee", "chops", "short", "full", "long", "handlebar", "braided", "forked")
MARKS = ("scar", "freckles", "warpaint", "stripes", "tattoo", "circuit", "plate", "claw", "kohl", "skull")
EXTRAS = ("glasses", "shades", "patch", "optic", "headset", "respirator", "hoops", "lens")
HATS = ("cap", "beanie", "bandana", "stetson", "tricorn", "cavalier")


# ------------------------------------------------------------- the skull


def model():
    m = V.Model(SX, SY, SZ)
    m.extra["facing"] = "+x"
    m.extra["fine"] = 0.25
    m.extra["true_shade"] = True
    return m


def put(m, sel, mat, only=None):
    """Fill cells. only: just where this material (or any, True) already is."""
    if only is True:
        sel = sel & (m.g != 0)
    elif only is not None:
        sel = sel & (m.g == M[only])
    m.g[sel] = 0 if mat in (0, None) else (M[mat] if isinstance(mat, str) else mat)


def box(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)


def both(x0, x1, y0, y1, z0, z1):
    """A box and its mirror (y measured outward from the nose)."""
    return (X > x0) & (X < x1) & (AY > y0) & (AY < y1) & (Z > z0) & (Z < z1)


def ball(c, r):
    r = (r, r, r) if np.isscalar(r) else r
    return ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1.0


def rod(pts, r, r1=None):
    """Cells within r of a line through points (tapering to r1)."""
    r1 = r if r1 is None else r1
    s = np.zeros(X.shape, bool)
    n = len(pts) - 1
    for i in range(n):
        a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
        d = b - a
        t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / max(d @ d, 1e-6), 0, 1)
        q = (X - a[0] - d[0] * t) ** 2 + (Y - a[1] - d[1] * t) ** 2 + (Z - a[2] - d[2] * t) ** 2
        rr = r + (r1 - r) * (i + t) / n
        s |= q <= rr * rr
    return s


# height: half width of the jaw below the cheekbones, by head shape
JAW = {
    "round": ((55, 57, 59, 61, 63), (4.0, 5.6, 6.9, 7.6, 8.0)),
    "square": ((55, 56.4, 57, 59, 63), (5.0, 6.8, 7.6, 8.0, 8.0)),
    "long": ((53, 54, 57, 60, 63), (3.2, 4.4, 5.6, 6.8, 8.0)),
    "slim": ((55, 56, 58, 60, 63), (2.4, 3.4, 4.8, 6.2, 8.0)),
    "broad": ((55, 56, 57, 59, 63), (5.6, 7.0, 8.0, 8.8, 8.4)),
    "rugged": ((54, 55, 57, 59, 63), (4.6, 6.0, 7.6, 8.0, 8.0)),
}
FOOT = {"round": 56, "square": 56, "long": 54, "slim": 55, "broad": 56, "rugged": 55}


@functools.lru_cache(maxsize=None)
def skull(g=0.0, jaw="round", power=3.6):
    """The head's volume, grown by g all round."""
    zs, ws = JAW[jaw]
    top = 76.0
    hw = np.interp(Z, zs + (71.0, 73.0, 74.5, top), ws + (8.0, 7.6, 6.9, 5.6))
    front = np.interp(Z, (FOOT[jaw], 58, 62, 72, 74, top), (7.0, 7.9, 8.0, 8.0, 7.4, 5.8))
    back = np.interp(Z, (55, 58, 62, 66, 72, 74, top), (3.0, 5.0, 7.0, 8.0, 8.0, 7.4, 5.8))
    if g:                         # above the crown the shell keeps closing in
        over = np.clip((Z - top) / max(g, 0.5), 0, 1)
        k = np.sqrt(np.clip(1 - over ** 2, 0, 1)) * 0.75 + 0.25
        hw, front, back = (hw + g) * k, (front + g) * k, (back + g) * k
    hx = np.where(X > 0, front, back)
    s = (np.abs(X) / hx) ** power + (AY / hw) ** power < 1.0
    return s & (Z > FOOT[jaw] - g) & (Z < top + g)


@functools.lru_cache(maxsize=None)
def nose(kind="round"):
    w = {"broad": 3, "rugged": 3}.get(kind, 2)
    lo = 61 if kind == "long" else 62
    s = box(6, 9, -1, 1, lo, 68) | box(6, 9, -w, w, lo, 64) | box(6, 10, -1, 1, lo, 64.1)
    if kind == "rugged":                                            # broken once
        s |= box(6, 9, 0, 2, 64, 66)
    return s


@functools.lru_cache(maxsize=None)
def ears():
    return both(-2, 2, 7, 9, 63, 68) & ~both(1, 2, 7, 9, 63, 64)


@functools.lru_cache(maxsize=None)
def person(jaw="round"):
    """Skin: skull, nose, ears and neck."""
    neck = (np.hypot(X + 0.5, Y) < 4.2) & (Z > 52) & (Z < 60)
    return skull(0.0, jaw) | nose(jaw) | ears() | neck


@functools.lru_cache(maxsize=None)
def trunk():
    t = F.figure("idle").torso(13, 26.9)
    return t.repeat(2, 0).repeat(2, 1).repeat(2, 2)


def mask(m, body=False):
    s = person()
    if body:
        s = s | trunk()
    m.g[s & (m.g == 0)] = MASK
    return m


@functools.lru_cache(maxsize=None)
def _front(jaw):
    """True on the foremost skin cell of every (y, z), nose left out."""
    s = skull(0.0, jaw)
    top = s.shape[0] - 1 - np.argmax(s[::-1], axis=0)
    i = np.arange(s.shape[0])[:, None, None]
    return s & (i == top[None]) & (X > 0)


def face(m, y0, y1, z0, z1, mat, jaw="round", mirror=True):
    """Paint the skin of the face between y0..y1 (both sides) and z0..z1."""
    y = AY if mirror else Y
    put(m, _front(jaw) & (y > y0) & (y < y1) & (Z > z0) & (Z < z1), mat)


def crop(m, body=False):
    """Cut the grid down to what is drawn, keeping the pivot in the middle."""
    solid = (m.g != 0) & (m.g != MASK)
    ii, jj, kk = np.nonzero(solid)
    hx = int(np.ceil(np.abs(_x[[ii.min(), ii.max()]]).max())) + 1
    hy = int(np.ceil(np.abs(_y[[jj.min(), jj.max()]]).max())) + 1
    if body:                      # enough of the chest to hide what hangs behind
        hx, hy = max(hx, 9), max(hy, 13)
    hx, hy = min(hx, SX // 2), min(hy, SY // 2)
    # the stand-in in front of or over a layer still has to hide it
    z0, z1 = int(kk.min()), min(SZ, int(max(kk.max() + 1, 78 if (m.g == MASK).any() else 0)))
    if (m.g == MASK).any():
        hx, hy = max(hx, 11), max(hy, 10)
    cx, cy = SX // 2, SY // 2
    out = V.Model(hx * 2, hy * 2, z1 - z0)
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, z0:z1].copy()
    out.extra = dict(m.extra, base=z0)
    return out


# ------------------------------------------------------------------ faces


def head(jaw):
    m = model()
    put(m, person(jaw), "orange")
    put(m, (np.hypot(X + 0.5, Y) < 4.2) & (Z < FOOT[jaw] + 0.5) & (Z > 52), "orange2")   # under the jaw
    put(m, both(-1, 1, 8, 9, 64, 67), "orange2", True)              # the bowl of the ear
    f = lambda *a, **k: face(m, *a, jaw=jaw, **k)
    f(2, 6, 65, 68, "white")                                        # the eyes
    f(2, 6, 68, 69, "dark")                                         # lashes
    f(6, 7, 67, 68, "dark")
    f(3, 6, 64, 65, "orange2")                                      # lower lid
    w = {"broad": 3, "rugged": 3}.get(jaw, 2)
    lo = 61 if jaw == "long" else 62
    put(m, nose(jaw) & (Z < lo + 1) & (X > 8), "orange2")           # under the nose
    mz = 58 if jaw in ("long", "slim") else 59
    f(0, 3, mz, mz + 1, "orange2")                                  # the mouth
    if jaw in ("square", "broad"):
        f(3, 4, mz, mz + 1, "orange2")
    if jaw == "slim":
        f(5, 7, 61, 62, "orange2")                                  # cheekbones
        f(0, 2, mz - 1, mz, "orange2")                              # full lips
    elif jaw == "round":
        f(0, 1, mz - 2, mz - 1, "orange2")
    elif jaw == "rugged":
        f(0, 1, 55, 57, "orange2")                                  # a cleft chin
        f(w, w + 1, 61, 63, "orange2")                              # hard lines by the nose
        f(3, 4, 60, 61, "orange2")
    elif jaw == "long":
        f(5, 6, 59, 62, "orange2")                                  # hollow cheeks
    return m


def eyes(col):
    c = EYES[col]
    m = model()
    for side in (0, 1):
        dark, lit = c[2:] if side and len(c) > 2 else c[:2]
        s = (lambda a, b: (a, b)) if side == 0 else (lambda a, b: (-b, -a))
        y0, y1 = s(3, 5)
        face(m, y0, y1, 65, 68, dark, mirror=False)
        face(m, y0, y1, 65, 66, lit, mirror=False)
        y0, y1 = s(3, 4)
        face(m, y0, y1, 65, 67, lit, mirror=False)
        if col in ("amber", "cyan", "red", "neon"):                 # an implant's ring
            y0, y1 = s(3, 5)
            face(m, y0, y1, 65, 68, lit, mirror=False)
            put(m, _front("round") & (Y > y0) & (Y < y1) & (Z > 66) & (Z < 67), dark)
            continue
        else:
            face(m, y0, y1, 66, 67, "dark", mirror=False)           # the pupil
        face(m, *s(4, 5), 67, 68, "white", mirror=False)            # a glint
    return mask(m)


def brow(st):
    m = model()
    if st == "arched":
        face(m, 2, 4, 70, 71, "orange")
        face(m, 4, 6, 71, 72, "orange")
        face(m, 6, 7, 70, 71, "orange2")
    elif st == "heavy":
        s = skull(1.0) & ~skull() & (X > 4) & (AY > 1) & (AY < 7) & (Z > 69) & (Z < 72)
        put(m, s & ~((AY > 5) & (Z > 71)), "orange")
        put(m, s & (Z < 70), "orange2")
    elif st == "stern":
        face(m, 1, 3, 69, 71, "orange")
        face(m, 3, 5, 70, 71.9, "orange")
        face(m, 5, 7, 71, 72, "orange2")
    elif st == "thin":
        face(m, 2, 6, 70, 71, "orange2")
    else:
        face(m, 1.9, 7, 70, 71, "orange")
        face(m, 2, 5, 71, 72, "orange")
        face(m, 6, 7, 70, 71, "orange2")
        if st == "slit":
            face(m, 4, 5, 70, 72, 0, mirror=False)
    return mask(m)


# ------------------------------------------------------------------- hair


def _rnd(name, k=0):
    s = 2166136261
    for ch in name:
        s = ((s ^ ord(ch)) * 16777619) & 0xFFFFFFFF
    return np.random.RandomState((s + k * 7919) & 0x7FFFFFFF)


def comb(m, sel, across, rnd, deep=0.34, dark=0.34):
    """Draw locks: cells of sel are split into strands by `across` (a number
    that changes from one lock to the next). Some strands are darker and
    some sink a voxel, so hair has grooves instead of being one lump."""
    put(m, sel, "orange")
    a = np.floor(across).astype(int) % 97
    d = rnd.rand(97)
    # no two dark strands side by side
    for i in range(1, 97):
        if d[i - 1] < dark:
            d[i] = max(d[i], 0.5)
    put(m, sel & (d[a] < dark), "orange2")
    sk = np.zeros_like(sel)
    for ax in range(3):
        for s in (1, -1):
            sk |= ~np.roll(sel, s, ax)
    put(m, sel & sk & (d[a] < deep * 0.6) & ~skull(1.0), 0)        # never down to the skin


def scalp(g=1.6, line=71, side=66, nape=60, top=None, sideburn=0):
    """A shell of hair on the skull. line: the hairline over the brow, side:
    where it ends over the ears, nape: how low it falls behind."""
    s = skull(g) & ~person()
    lo = np.where(X > 5, line, np.where(X > 2, side + 2, np.where(X > -3, side, nape)))
    s &= Z > lo
    if sideburn:
        s |= skull(g) & ~person() & (X > 2) & (X < 4) & (Z > sideburn) & (Z < 72)
    if top is not None:
        s &= Z < top
    return s


def _flow(m, st, sel, part=None):
    """Comb a scalp: from the front back over the crown, down at the sides.
    part: the parting's y; hair falls to either side of it."""
    r = _rnd(st)
    crown = sel & (Z > 74)
    rest = sel & ~crown
    if part is None:
        comb(m, crown, Y + 40 + np.sin(X * 0.4) * 0.8, r)
    else:
        comb(m, crown, X * 1.0 + 40 - np.abs(Y - part) * 0.5, r)
    comb(m, rest, np.where(np.abs(X) > np.abs(Y), Y, X + 30) + 40 + np.sin(Z * 0.5) * 0.7, r)
    if part is not None:
        put(m, sel & (np.abs(Y - part) < 0.6) & (Z > 74) & (X > -5), "orange2")


def _fall(x0, x1, y0, y1, zb, zt, r, k=3.0):
    """Hair hanging in a sheet with a ragged hem."""
    hem = r.rand(97)[(np.floor(X * 0.5 + Y * 0.5) + 40).astype(int) % 97] * k
    return (X > x0) & (X < x1) & (AY > y0) & (AY < y1) & (Z > zb + hem) & (Z < zt)


def _plait(m, a, b, r, tie="gold"):
    """A plait from a down to b: fat links, dark between."""
    a, b = np.array(a, float), np.array(b, float)
    n = max(3, int(np.linalg.norm(b - a) / (r * 1.7)))
    for i in range(n + 1):
        c = a + (b - a) * i / n
        rr = r * (1.0 - 0.3 * i / n)
        put(m, ball(c, (rr, rr * 1.15, rr * 0.95)), "orange")
    for i in range(n):
        c = a + (b - a) * (i + 0.5) / n
        put(m, ball(c, (r * 0.95, r * 0.95, 0.6)), "orange2")
    if tie:
        put(m, ball(b + (0, 0, 0.6), (r * 0.95, r * 0.95, 0.9)), tie)


def hair(st):
    m = model()
    r = _rnd(st, 1)
    body = False
    out = ~person()
    if st in ("buzz", "mohawk", "liberty", "topknot", "undercut", "fade", "cornrows"):
        # clipped sides: stubble, one voxel deep
        s = scalp(1.3, line=72, side=66, nape=60, sideburn=65)
        put(m, s, "orange2")
        dots = (np.floor(X) * 2 + np.floor(Y) + np.floor(Z) * 3) % 5 == 0
        put(m, s & dots, "orange")
    if st == "buzz":
        put(m, scalp(1.3, line=72, side=70, nape=66), "orange")
        put(m, scalp(1.3, line=72, side=70, nape=66) & ((np.floor(X) + np.floor(Y) * 2 + np.floor(Z)) % 4 == 0), "orange2")
    elif st == "crop":
        s = scalp(2.4, line=72, side=68, nape=62, sideburn=65)
        s |= skull(2.6) & out & (X > 5) & (Z > 70 + (np.floor(Y / 2) % 2)) & (AY < 7)
        _flow(m, st, s)
        for _ in range(26):
            c = (r.uniform(-7, 7), r.uniform(-7, 7), 77.6)
            put(m, ball(c, (1.9, 1.1, 1.2)) & out, "orange" if r.rand() < 0.7 else "orange2")
    elif st == "mohawk":
        for i, x in enumerate(np.arange(-9, 9, 2.0)):
            h = 86 - abs(x - 1) * 0.55 + (i % 2) * 1.6
            z0 = 66 if x < -7 else 74
            put(m, box(x, x + 2, -2, 2, z0, h) & out, "orange")
            put(m, box(x, x + 1, -2, 2, z0, h - 1) & out, "orange2")
            put(m, box(x, x + 2, -1, 1, h - 1, h + 1) & out, "orange")
        put(m, box(-10, -7, -2, 2, 60, 76) & out, "orange")
    elif st == "liberty":             # five long spikes in a fan
        for a in (-50, -20, 10, 40, 70):
            t = np.radians(a)
            d = np.array([np.sin(t), 0.0, np.cos(t)])
            p = np.array([-1.0, 0.0, 68.0]) + d * 7
            put(m, rod([p, p + d * 14], 2.9, 0.6) & out, "orange")
            put(m, rod([p, p + d * 5], 2.4, 2.0) & out & (np.floor(X + Z) % 2 == 0), "orange2")
    elif st == "long":
        body = True
        s = scalp(2.0, line=72, side=62, nape=50)
        _flow(m, st, s, part=0)
        comb(m, _fall(-11, -7, -1, 9.5, 38, 72, r) & out, Y + 40 + np.sin(Z * 0.35), r)
        comb(m, _fall(-8, 3, 8, 11, 46, 73, r) & out, X + 60 + np.sin(Z * 0.35), r)
        for side in (1, -1):                                         # curtains either side of the face
            comb(m, rod([(8.0, side * 1.5, 76), (8.6, side * 6.0, 73), (6.5, side * 9.2, 66), (4.5, side * 9.6, 52)], 1.7, 1.3) & out, Z * 0 + X + Y + 60, r)
    elif st == "waves":               # a mane swept over one shoulder
        body = True
        s = scalp(2.4, line=72, side=62, nape=52)
        _flow(m, st, s, part=-4)
        wob = np.sin(Z * 0.55) * 1.3
        comb(m, _fall(-12, -7, -1, 9.5, 42, 72, r) & out, Y + 40 + wob, r)
        for i in range(5):
            y = 7.5 + i * 0.9
            pts = [(7.0 - i * 2.2, y - 1, 74), (6.0 - i * 2.0, y + 2.2, 66), (5.4 - i * 1.6, y + 1.2, 58), (6.4 - i * 1.8, y + 2.0, 50), (6.6 - i * 1.8, y + 0.4, 42 + i)]
            put(m, rod(pts, 1.8, 1.0) & out, "orange" if i % 2 == 0 else "orange2")
        comb(m, rod([(8.4, -4, 76), (9.2, 1, 75), (8.6, 6, 72)], 2.1, 1.6) & out, Z + 40, r)
        comb(m, _fall(-8, 1, 8, 10.4, 56, 73, r) & (Y < 0) & out, X + 60, r)
    elif st == "bun":
        _flow(m, st, scalp(1.6, line=72, side=66, nape=62))
        c = (-9.0, 0.0, 77.5)
        put(m, ball(c, (4.6, 4.8, 4.6)) & out, "orange")
        swirl = np.floor(np.arctan2(Z - c[2], Y) * 1.6 + np.hypot(Y, Z - c[2]) * 0.8) % 2 == 0
        put(m, ball(c, (4.7, 4.9, 4.7)) & swirl & out, "orange2")
        put(m, (np.abs(X + 6.8) < 0.8) & (np.hypot(Y, Z - 76) < 3.4) & out, "war_red2")
        put(m, rod([(-9, -7, 74), (-9, 7, 81.5)], 0.75), "gold")     # a pin through it
    elif st == "braids":
        body = True
        _flow(m, st, scalp(1.7, line=72, side=64, nape=60), part=0)
        for side in (1, -1):
            _plait(m, (2.0, side * 9.8, 68), (5.0, side * 9.5, 40), 2.1)
            put(m, ball((4.4, side * 9.6, 52), (2.2, 2.2, 0.9)), "gold")
    elif st == "cornrows":
        body = True
        for y in (-6, -3, 0, 3, 6):
            s = skull(2.0) & out & (np.abs(Y - y) < 1.1) & (Z > np.where(X > 5, 72, 66)) & ((Z > 72) | (X < -2))
            put(m, s, "orange")
            put(m, s & (np.floor(X + Z) % 3 == 0), "orange2")
            _plait(m, (-8.8, y * 1.1, 66), (-9.2, y * 1.25, 49 + abs(y) * 0.6), 1.35, "gold" if y % 2 else "steel")
    elif st == "fade":
        s = skull(1.4) & out & (Z > 72)
        top = (np.abs(X) < 8.6) & (AY < 8.6) & (Z > 74) & (Z < 81) & ~((np.abs(X) > 7.6) & (AY > 7.6))
        s |= top
        comb(m, s, np.floor(X * 0.5) * 7 + np.floor(Y * 0.5) + 60, r, deep=0.25)
        put(m, scalp(1.2, line=72, side=70, nape=68, top=73), "orange")
    elif st == "slick":
        s = scalp(1.8, line=73, side=66, nape=56, sideburn=64)
        s |= rod([(7.0, -5, 77), (7.0, 5, 77)], 2.2) & out
        _flow(m, st, s)
        put(m, rod([(8, -1, 74), (9.4, 1.4, 72.4), (9.0, 2.2, 70.5)], 0.75, 0.5) & out, "orange")  # a loose lock
    elif st == "side":
        s = scalp(2.0, line=73, side=66, nape=60, sideburn=64)
        _flow(m, st, s, part=5)
        for i, x in enumerate((-6, -3, 0, 3, 6)):
            pts = [(x, 5, 76.5), (x + 0.6, 0, 78), (x + 0.9, -6, 77), (x + 2.0, -9.4, 74 - (i == 4) * 3)]
            put(m, rod(pts, 2.2, 1.3) & out, "orange" if i % 2 == 0 else "orange2")
    elif st == "undercut":            # long on top, over one eye
        for i, x in enumerate((-7, -4, -1, 2, 5, 7.4)):
            pts = [(x, 5, 76), (x + 0.4, 0, 77.8), (x + 0.6, -6, 76.4), (x + 1.0, -9.6, 72), (x + 1.4 - (x > 6) * 1.6, -9.6 + (x > 6) * 1.6, 66 - (i > 3) * 4)]
            put(m, rod(pts, 1.9, 1.0) & out, "orange" if i % 2 == 0 else "orange2")
        put(m, skull(1.6) & out & (Z > 74), "orange", None)
    elif st == "spikes":
        _flow(m, st, scalp(1.8, line=72, side=67, nape=62, sideburn=65))
        for (x, y) in ((7, -5), (7, 0), (7, 5), (3, -7), (3, -2.5), (3, 2.5), (3, 7), (-2, -7), (-2, 0), (-2, 7), (-7, -5), (-7, 0), (-7, 5)):
            b = (x * 0.85, y * 0.85, 74.5)
            t = (x * 1.45 + 1.5, y * 1.45, 84.5 - (abs(x) + abs(y)) * 0.25)
            put(m, rod([b, t], 2.3, 0.45) & out, "orange")
            put(m, rod([b, t], 1.5, 0.3) & (Y < y * 1.15) & out, "orange2")
    elif st == "curls":
        put(m, scalp(1.8, line=73, side=64, nape=58), "orange2")
        for _ in range(150):
            a, b = r.uniform(0, 6.28), r.uniform(-0.5, 1.45)
            c = np.array([np.cos(a) * np.cos(b) * 9.6 - 0.6, np.sin(a) * np.cos(b) * 9.8, 70.5 + np.sin(b) * 9.0])
            if c[0] > 4.5 and c[2] < 73.5 or c[0] > 1 and c[2] < 67:
                continue
            put(m, ball(c, r.uniform(1.6, 2.3)) & out, "orange")
            put(m, ball(c - np.array([0, 0, 1.4]), 1.1) & out, "orange2")
    elif st == "afro":
        s = ball((-1.5, 0.0, 76.0), (13.6, 14.4, 13.0)) & out & (Z > 62)
        s &= ~((X > 4.5) & (Z < 73) & (AY < 11))
        s &= ~((X > 1.5) & (Z < 70))
        put(m, s, "orange")
        lump = np.sin(X * 1.35 + 0.6) + np.sin(Y * 1.25) + np.sin(Z * 1.3 + X * 0.3)
        put(m, s & (lump < -0.7), "orange2")
        edge = s & ~ball((-1.5, 0.0, 76.0), (12.6, 13.4, 12.0))
        put(m, edge & (lump < 0.15), 0)
    elif st == "bob":
        s = scalp(2.2, line=70, side=60, nape=54)
        _flow(m, st, s)
        comb(m, _fall(-10, -6, -1, 9, 53, 74, r, 1) & out, Y + 40, r)
        comb(m, _fall(-9, 4.5, 8, 11, 54, 74, r, 1) & out, X + 60, r)
        fr = skull(2.2) & out & (X > 5) & (Z > 70) & (Z < 77)
        comb(m, fr, Y + 40, r)
    elif st == "pony":
        body = True
        _flow(m, st, scalp(1.7, line=72, side=66, nape=62, sideburn=63))
        put(m, ball((-9.6, 0, 75), (2.0, 2.6, 2.6)), "war_red2")
        pts = [(-10, 0, 76), (-14, 0, 76), (-16, 0.6, 68), (-15, 1.0, 56), (-13.5, 0.4, 44)]
        comb(m, rod(pts, 3.1, 1.2) & out, Y + 40 + np.sin(Z * 0.4), r)
    elif st == "captain":             # tied low with a bow, two loose locks
        body = True
        _flow(m, st, scalp(1.9, line=73, side=62, nape=57, sideburn=60))
        put(m, rod([(7.0, -5, 76.6), (7.0, 5, 76.6)], 1.9) & out, "orange")
        put(m, rod([(-8.5, 0, 60), (-11, 0, 54), (-11.4, 0, 42)], 2.4, 1.1) & out, "orange")
        put(m, rod([(-8.7, 1, 60), (-11.2, 1, 54), (-11.6, 0.6, 43)], 0.8, 0.5) & out, "orange2")
        for side in (1, -1):
            put(m, rod([(-10.5, 0, 59), (-11, side * 4.5, 61.5), (-11, side * 5, 57.5), (-10.5, 0, 58.5)], 1.0), "war_red2")
            put(m, rod([(-11, side * 0.8, 58), (-12, side * 2.6, 50)], 0.8, 0.6), "war_red2")
            put(m, rod([(6.5, side * 8.4, 74), (7.0, side * 9.6, 66), (6.0, side * 9.0, 58)], 1.1, 0.6) & out, "orange")
    elif st == "dreads":
        body = True
        _flow(m, st, scalp(2.0, line=73, side=66, nape=62))
        spots = [(-9.6, y, 40 + 3 * (i % 3)) for i, y in enumerate((-8, -5, -2, 1, 4, 7))]
        for side in (1, -1):
            spots += [(x, side * 10.2, 46 + 4 * (i % 2) + (x > 1) * 2) for i, x in enumerate((-6.5, -3.5, -0.5, 2.5))]
        for i, (x, y, zb) in enumerate(spots):
            pts = [(x * 0.8, y * 0.85, 75), (x, y, 68), (x * 1.06, y * 1.05, zb)]
            put(m, rod(pts, 1.6, 1.2) & out, "orange")
            put(m, rod(pts, 1.6, 1.2) & out & (np.floor(Z + i) % 4 == 0), "orange2")
            if i % 2 == 0:
                put(m, ball((x * 1.05, y * 1.04, zb + 5), (1.9, 1.9, 1.0)), "gold" if i % 4 == 0 else "steel")
        for i, y in enumerate((-6, -3, 0, 3, 6)):
            put(m, rod([(8, y * 0.8, 76), (0, y, 78.6), (-7, y, 76)], 1.5) & out, "orange" if i % 2 else "orange2")
    elif st == "topknot":
        s = skull(1.7) & out & (Z > 72)
        _flow(m, st, s)
        put(m, rod([(-3, 0, 78), (-3, 0, 81)], 2.2), "war_red2")
        put(m, ball((-3, 0, 84.0), (3.9, 3.9, 3.5)), "orange")
        put(m, ball((-3, 0, 84.0), (4.0, 4.0, 3.6)) & (np.floor(np.arctan2(Y, X + 3) * 2.2) % 2 == 0), "orange2")
        put(m, rod([(-4, 0, 86), (-8, 0, 88), (-11, 0, 84)], 1.6, 0.6), "orange")
    elif st == "pomp":                # a high quiff, tight sides
        put(m, scalp(1.2, line=73, side=66, nape=60, sideburn=62), "orange2")
        for i, y in enumerate((-6.4, -3.9, -1.3, 1.3, 3.9, 6.4)):
            h = 85.5 - abs(y) * 0.45
            pts = [(6.5, y, 75), (9.8, y * 0.95, 79), (8.0, y * 0.9, h), (0, y * 0.9, h - 3.5), (-8, y * 0.85, 76), (-9, y * 0.8, 68)]
            put(m, rod(pts, 1.9, 1.3) & out, "orange" if i % 2 == 0 else "orange2")
        put(m, box(-6, 7, -6, 6, 74, 80) & out, "orange", None)
    elif st == "mullet":
        body = True
        s = scalp(2.3, line=72, side=68, nape=60, sideburn=62)
        _flow(m, st, s)
        comb(m, _fall(-11, -5, -1, 8.5, 44, 70, r, 4) & out, Y + 40 + np.sin(Z * 0.5), r)
        for _ in range(16):
            c = (r.uniform(-5, 8), r.uniform(-6, 6), 78)
            put(m, rod([c, (c[0] + 1.5, c[1] * 1.25, 81)], 1.4, 0.6) & out, "orange" if r.rand() < 0.6 else "orange2")
    elif st == "pigtails":
        body = True
        _flow(m, st, scalp(1.7, line=71, side=66, nape=64), part=0)
        for side in (1, -1):
            put(m, ball((-3, side * 9.8, 74), 2.3), "war_red2")
            comb(m, rod([(-3, side * 11, 75), (-3.5, side * 15, 74), (-4, side * 16, 66), (-3, side * 14, 54)], 3.0, 1.0) & out, X + 60, r)
    elif st == "curtains":            # parted in the middle, to the cheekbones
        _flow(m, st, scalp(2.2, line=73, side=64, nape=58), part=0)
        for side in (1, -1):
            for k in range(4):
                pts = [(7.5 - k * 2.6, side * 0.8, 78.4), (9.4 - k * 2.6, side * 4.6, 77), (8.8 - k * 2.6, side * 8.6, 71), (6.8 - k * 2.4, side * 9.8, 64 + k)]
                put(m, rod(pts, 1.8, 0.9) & out, "orange" if k % 2 == 0 else "orange2")
    return crop(mask(m, body), body)


# ----------------------------------------------------------------- beards


def beard(st):
    m = model()
    r = _rnd(st, 3)
    out = ~person("slim")
    lip = both(5, 10, 0, 3, 58, 60)
    cheek = lambda g, lo: skull(g) & ~skull(0.0, "slim") & (Z > lo) & (Z < np.where(X > 5, 61, 65)) & (X > 0)

    def tash(w=5, drop=0, th=1.0):
        s = skull(1.6) & (X > 5) & (AY < w) & (Z > 60) & (Z < 62) & ~nose()
        put(m, s, "orange")
        put(m, s & (AY < 0.9) & (Z < 61), 0)
        if drop:
            put(m, skull(1.6) & (X > 4) & (AY > w - 1.6) & (AY < w) & (Z > 60 - drop) & (Z < 62), "orange")

    if st == "stubble":
        s = skull(0.0) & ~skull(-0.9) & (Z < np.where(X > 5, 62, 65)) & (X > 0) & (Z > 55.5)
        s &= ~(both(4, 12, 0, 3, 59, 60)) & ~(both(4, 12, 0, 2, 61, 62))
        put(m, s & ((np.floor(Z) % 2 == 0) & ((np.floor(X) + np.floor(Y) + np.floor(Z / 2)) % 2 == 0)), "orange2")
        return mask(m)
    if st == "tash":
        tash(5, 1)
        put(m, skull(1.6) & (X > 5) & (AY > 4) & (AY < 6) & (Z > 59) & (Z < 61), "orange2")
    elif st == "handlebar":           # waxed tips
        tash(5)
        for side in (1, -1):
            put(m, rod([(9, side * 4, 60.6), (9.2, side * 6.8, 60.2), (8.8, side * 8.6, 62.0), (8.4, side * 8.4, 63.6)], 1.15, 0.6), "orange")
    elif st == "goatee":
        tash(4, 5)
        put(m, skull(1.8) & out & (X > 4) & (AY < 4) & (Z < 58), "orange")
        put(m, rod([(8.4, 0, 57), (8.8, 0, 51)], 2.4, 0.8) & out, "orange")
        put(m, rod([(9.6, 0.6, 58), (9.6, 0.6, 53)], 0.8, 0.5) & out, "orange2")
    elif st == "chops":
        s = skull(1.6) & ~skull(0.0, "slim") & (Z > 56) & (Z < 68) & (X > 0) & (AY > 4) & ((X < 4) | (Z < 62))
        comb(m, s, X - Z * 0.4 + 60, r)
    else:
        lo = {"short": 55, "full": 53, "long": 53, "braided": 53, "forked": 53}[st]
        g = 1.4 if st == "short" else 2.4
        comb(m, cheek(g, lo) | (skull(g) & (X > 0) & (X < 3.5) & (Z > 62) & (Z < 68) & (AY > 6)), np.where(X > 5, Y, X + 30) + 40, r, deep=0.2)
        put(m, skull(g) & out & (X > 1) & (Z < 57), "orange")
        tash(5, 3)
        if st == "full":
            comb(m, ball((5.0, 0, 55.5), (6.2, 6.8, 5.4)) & out & (X > 1) & (Z < 59), Y + 40, r, deep=0.2)
        elif st == "long":
            s = np.zeros(X.shape, bool)
            for y in np.arange(-5, 6, 2.0):
                s |= rod([(7.6, y, 58), (9.6, y * 0.9, 50), (9.6, y * 0.35, 37 + abs(y) * 1.4)], 2.2, 1.0)
            comb(m, s & out, Y + 40 + np.sin(Z * 0.4) * 0.7, r)
            put(m, s & out & (Z > 43) & (Z < 45), "gold")
        elif st == "braided":         # three plaits with beads
            comb(m, ball((5.0, 0, 55.5), (6.0, 6.6, 4.6)) & out & (X > 1) & (Z < 59), Y + 40, r, deep=0.2)
            for y, zb in ((-4, 45), (0, 39), (4, 45)):
                _plait(m, (9.4, y, 54), (10.4, y * 1.1, zb), 1.7, "gold")
        elif st == "forked":
            for side in (1, -1):
                comb(m, rod([(8.0, side * 2.0, 57), (9.8, side * 3.0, 50), (10.6, side * 4.6, 42)], 3.0, 0.8) & out, Y + 40, r)
                put(m, ball((10.2, side * 3.7, 46.5), (2.5, 2.5, 0.9)), "steel")
        put(m, lip & (Z > 58) & (Z < 60) & (AY < 2.1), 0)           # the mouth
    return crop(mask(m, True), True)


# ------------------------------------------------------ marks and extras


def mark(k):
    m = model()
    pix = lambda pts, mat, mirror=False: [face(m, y, y + 1, z, z + 1, mat, mirror=mirror) for (y, z) in pts]
    if k == "scar":                   # brow to cheek, over one eye
        pix([(6, 73), (6, 72), (5, 71), (5, 70), (5, 69), (4, 64), (4, 63), (3, 62), (3, 61)], "war_red2")
        pix([(5, 72), (4, 70), (3, 63), (2, 61)], "ivory")
        pix([(2, 71), (6, 63)], "war_red2")                          # stitch marks
    elif k == "freckles":
        pix([(2, 63), (4, 63), (6, 63), (3, 62), (5, 62), (7, 62), (4, 61)], "wood_warm", True)
        put(m, box(8, 9, 0, 1, 66, 67) | box(8, 9, -1, 0, 64.1, 65), "wood_warm")
    elif k == "warpaint":             # a band over the eyes, two bars on the chin
        s = _front("round") & (Z > 64) & (Z < 70)
        s |= skull() & ~skull(-0.9) & (X > 0) & (Z > 65) & (Z < 69)
        put(m, s, "war_red")
        put(m, nose() & (Z > 64), "war_red")
        face(m, 2, 6, 65, 68, 0)
        pix([(1, 56), (1, 57), (3, 57), (3, 58), (1, 58)], "war_red", True)
    elif k == "stripes":
        for z, a, b in ((63, 3, 8), (61, 4, 8), (59, 5, 8)):
            face(m, a, b, z, z + 1, "white")
        face(m, 0, 1, 71, 76, "white")
        put(m, nose() & (Z > 65), "white")
    elif k == "tattoo":               # ink from temple to jaw
        pix([(7, 72), (6, 71), (7, 70), (6, 64), (7, 63), (5, 63), (6, 62), (4, 62), (5, 61), (6, 60), (5, 59), (6, 58), (4, 58)], "corv_navy2")
        s = skull() & ~skull(-0.9) & (Y > 6) & (X < 6) & (X > -4) & (Z > 57) & (Z < 72)
        put(m, s & (np.abs(np.sin((X + Z) * 0.65) * 2.2 + (X - 1) * 0.9) < 0.9), "corv_navy2")
    elif k == "circuit":
        pix([(-7, 71), (-6, 71), (-6, 72), (-6, 73), (-7, 63), (-6, 63), (-5, 62), (-5, 61), (-5, 60), (-4, 59), (-4, 58)], "cyan_dim")
        s = skull() & ~skull(-0.9) & (Y < -6)
        tr = (box(0, 6, -9, -6, 63, 64) | box(-3, 0, -9, -6, 61, 62) | box(-1, 0, -9, -6, 61, 64) | box(0, 6, -9, -6, 71, 72) | box(-1, 0, -9, -6, 69, 74))
        put(m, s & tr, "cyan_dim")
        put(m, s & box(-4, -2, -9, -6, 73, 75), "teal_glow")
    elif k == "plate":                # a machine jaw
        s = skull(0.9) & ~skull(-1.0) & (Y > 1) & (X > -3) & (Z < 63) & (Z > 55)
        put(m, s, "steel")
        put(m, s & (np.abs(Z - 59.5) < 0.6), "gunmetal")
        put(m, s & (np.abs(Y - 4.5) < 0.6) & (X > 5), "gunmetal")
        put(m, skull(1.2) & ~skull() & box(-3, 0, 7, 11, 60, 73), "steel2")
        put(m, box(0, 3, 7, 10.1, 60, 63), "brass")
        face(m, 5, 6, 61, 62, "lamp_red_dim", mirror=False)
    elif k == "claw":
        for d in (0, 2, 4):
            for z in range(58, 74):
                y = -7 + int(d) + (z - 58) // 6
                if not 65 <= z < 68:
                    face(m, y, y + 1, z, z + 1, "war_red2", mirror=False)
    elif k == "kohl":                 # a deckhand's smudged eye black
        face(m, 1.9, 7, 64, 65, "umbra_black")
        face(m, 6, 8, 65, 68, "umbra_black")
        face(m, 2, 7, 69, 70, "umbra_black2")
        pix([(4, 63), (4, 62), (5, 63), (4, 61)], "umbra_black", True)
    elif k == "skull":                # the flag, painted on
        put(m, skull() & ~skull(-0.9) & (X > 2) & (Z > 55.5) & (Z < 74), "ivory")
        put(m, nose(), "ivory")
        put(m, nose() & (Z < 64.5), "umbra_black")
        face(m, 1, 7.4, 64, 70, "umbra_black")
        face(m, 2, 6, 65, 68, 0)
        face(m, 0, 7, 59, 60, "umbra_black")
        for y in (0, 2, 4, 6):
            face(m, y, y + 1, 57.5, 61.5, "umbra_black")
        face(m, 6, 8, 60, 63, "umbra_black")
    m = mask(m)
    if k == "skull":                  # leave the eyes themselves showing
        m.g[_front("round") & (AY > 2) & (AY < 6) & (Z > 65) & (Z < 68)] = MASK
    return m


def extra(k):
    m = model()
    if k == "glasses":                # round wire frames
        for side in (1, -1):
            d = np.hypot(Y - side * 4, Z - 66.5)
            put(m, (X > 9) & (X < 10) & (d < 3.6) & (d > 2.5), "gold")
            put(m, box(0, 9.5, side * 9 - 0.6 * (side > 0) - 0.4, side * 9 + 0.6 * (side < 0) + 0.4, 67, 68), "gold")
            put(m, box(8, 10, min(side * 7, side * 9), max(side * 7, side * 9), 67, 68), "gold")
        put(m, box(9, 10, -1, 1, 67, 68), "gold")
    elif k == "shades":               # swept, one red glint
        s = both(8, 10, 1, 8, 65, 69) & ~both(8, 10, 1, 2, 65, 66) & ~both(8, 10, 6, 8, 65, 66)
        put(m, s, "umbra_black")
        put(m, both(8, 10, 1, 8, 68, 69) | box(8, 10, -1, 1, 67, 69), "gunmetal")
        put(m, both(0, 9, 8, 9, 67, 69), "gunmetal")
        put(m, both(9, 10, 5, 7, 67, 68), "red_glow_dim")
    elif k == "patch":                # leather, a strap across the brow, a stud skull
        put(m, skull(1.6) & ~skull(0.8) & box(5, 11, 1.4, 7, 64, 70) & ~box(5, 11, 1.4, 2.5, 64, 65) & ~box(5, 11, 6, 7, 64, 65), "umbra_black")
        face_z = 69.5 + (4 - Y) * 0.32
        put(m, skull(0.9) & ~skull(0) & (X > 0) & (np.abs(Z - face_z) < 0.8), "wood_warm2")
        bz = np.where(Y > 0, 68.2, 72.1)
        put(m, skull(0.9) & ~skull(0) & (X < 0.1) & (np.abs(Z - bz) < 0.8), "wood_warm2")
    elif k == "optic":                # a wraparound visor
        s = skull(2.0) & ~skull(0.4) & (X > -1) & (Z > 64) & (Z < 70)
        put(m, s, "gunmetal")
        put(m, s & (X > 2) & (Z > 65) & (Z < 69), "cyan_dim")
        put(m, s & (X > 2) & (Z > 65) & (Z < 66), "teal")
        put(m, s & (AY < 0.9), "gunmetal")
        put(m, both(-2, 2, 8, 11, 63, 70), "gunmetal2")
        put(m, both(-1, 1, 10, 11, 65, 67), "lamp_red_dim")
    elif k == "headset":
        for side in (1, -1):
            d = np.hypot(X, Z - 66)
            a, b = min(side * 8, side * 11.5), max(side * 8, side * 11.5)
            put(m, (d < 4.4) & (Y > a) & (Y < b), "gunmetal2")
            put(m, (d < 3.0) & (AY > 10) & (AY < 12) & (Y * side > 0), "orange")
        band = (np.hypot(Y / 11.0, (Z - 68) / 12.0) < 1) & (np.hypot(Y / 9.9, (Z - 68) / 10.9) >= 1) & (np.abs(X) < 1.5) & (Z > 68)
        put(m, band, "gunmetal")
        put(m, rod([(2, -10.5, 63), (8, -9, 59), (11, -3, 58.5)], 0.7), "gunmetal")
        put(m, ball((11, -2.6, 58.6), 1.5), "umbra_black")
    elif k == "respirator":
        s = skull(2.4) & (X > 2) & (Z > 55) & (Z < 64) & (AY < 7) & ~nose()
        put(m, s, "gunmetal")
        put(m, box(8, 12, -3, 3, 56, 63), "gunmetal2")
        put(m, box(11, 13, -2, 2, 57, 62) & (np.floor(Z) % 2 == 0), "umbra_black")
        for side in (1, -1):
            put(m, rod([(8, side * 5, 58), (11.5, side * 7.5, 56.5)], 2.5), "steel2")
            put(m, rod([(11.5, side * 7.5, 56.5), (12.4, side * 8.1, 56.2)], 1.8), "orange")
        put(m, skull(0.9) & ~skull(0) & (X < 3) & (np.abs(Z - 61.5) < 1.1), "umbra_black")
        put(m, both(9, 12, 0, 1, 62, 63), "lamp_green_dim")
    elif k == "hoops":                # gold in both ears
        for side in (1, -1):
            d = np.hypot(X, Z - 60.4)
            put(m, (d < 2.7) & (d > 1.4) & (np.abs(Y - side * 9.0) < 0.6), "gold")
            put(m, box(-1, 1, min(side * 8, side * 10), max(side * 8, side * 10), 66, 67), "gold")
    elif k == "lens":                 # a targeting eye on a rail
        put(m, rod([(8.0, 4, 66.5), (12.4, 4, 66.5)], 2.7), "gunmetal")
        put(m, (np.hypot(Y - 4, Z - 66.5) < 1.9) & (X > 11) & (X < 15), "red_glow_dim")
        put(m, (X > 11) & (np.hypot(Y - 4, Z - 66.5) > 1.9) & (X < 13) & (np.hypot(Y - 4, Z - 66.5) < 3.0), "brass")
        put(m, rod([(9, 6, 69), (4, 9.6, 70), (-2, 9.6, 69)], 1.1), "gunmetal2")
        put(m, box(-4, 0, 8, 11, 65, 72), "gunmetal")
        put(m, box(-3, -1, 10, 12, 69, 71), "lamp_red_dim")
        put(m, rod([(-3, 9.5, 72), (-3, 9.5, 82)], 0.6), "steel2")
    return crop(mask(m))


# ------------------------------------------------------------------- hats


def crown(g, z0, power=2.6, top=None):
    s = skull(g, "round", power) & (Z > z0)
    return s if top is None else s & (Z < top)


def _seams(m, sel, n=6):
    """Panel seams meeting at the top."""
    a = (np.arctan2(Y, X) / (2 * np.pi) * n + 0.5) % 1.0
    rr = np.hypot(X, Y)
    put(m, sel & (np.minimum(a, 1 - a) * 2 * np.pi * rr / n < 0.75) & (rr > 1.5), "orange2")


def _emblem(m, z, mat="ivory", rows=("..####..", ".######.", ".#.##.#.", ".######.", "..#..#..", "..####..")):
    """A skull stitched on the front, on whatever is foremost there."""
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            if ch != "#":
                continue
            j = int(SY / 2 - len(row) / 2 + c)
            k = int(z - r)
            col = np.nonzero(m.g[:SX // 2 + 12, j, k])[0]
            if len(col):
                m.g[col.max(), j, k] = M[mat]


def hat(k):
    m = model()
    if k == "cap":
        s = crown(2.6, 71)
        put(m, s, "orange")
        _seams(m, s)
        put(m, ball((0, 0, 78.6), (1.6, 1.6, 1.2)), "orange2")
        droop = 72.4 - (AY / 8.0) ** 2 * 2.0 - np.clip(X - 9, 0, 9) * 0.12
        peak = (X > 4) & ((np.clip(X - 6, 0, 99) / 12.0) ** 2 + (AY / 9.2) ** 2 < 1) & (Z < droop + 0.9) & (Z > droop - 0.9)
        put(m, peak & ~skull(), "orange2")
        put(m, crown(2.7, 71, top=72.5), "orange2")
        _emblem(m, 78)
    elif k == "beanie":
        s = crown(3.0, 70, 2.4)
        put(m, s | (ball((-3, 0, 77), (9, 9.5, 5.2)) & (Z > 74)), "orange")
        rib = np.floor(np.arctan2(Y, X) * 9.0) % 2 == 0
        put(m, rib & (Z > 74), "orange2", "orange")
        cuff = crown(3.9, 69, 2.6, top=74)
        put(m, cuff, "orange")
        put(m, cuff & (np.floor(np.arctan2(Y, X) * 9.0) % 2 == 0), "orange2")
        put(m, box(11, 13, 3, 6, 70, 73), "wood_warm", True)         # a leather tag
    elif k == "bandana":
        s = crown(2.2, 71 , 2.8) | (skull(2.0) & ~skull() & (X < 2) & (Z > 69))
        put(m, s, "orange")
        fold = np.abs(np.sin(X * 0.55 + AY * 0.35)) < 0.22
        put(m, s & fold & (Z > 74), "orange2")
        put(m, crown(2.4, 71, 2.8, top=72.6), "orange2")
        dots = (np.floor(X / 2) + np.floor(Y / 2)) % 4 == 0
        put(m, s & dots & (np.floor(X) % 2 == 0) & (np.floor(Y) % 2 == 0) & (Z > 75) & (X < 4), "ivory")
        _emblem(m, 78)
        put(m, ball((-10.5, 0, 70.5), (2.2, 2.6, 2.2)), "orange2")
        for side in (1, -1):
            put(m, rod([(-11, side * 0.8, 70), (-13, side * 3.0, 64), (-12.4, side * 3.6, 55 + side * 2)], 1.6, 1.2), "orange" if side > 0 else "orange2")
    elif k == "stetson":
        e = np.hypot(X / 18.5, Y / 15.5)
        curl = 72.5 + np.clip(AY - 8, 0, 9) ** 1.55 * 0.28 - np.clip(np.abs(X) - 9, 0, 9) * 0.16
        brim = (e < 1) & (Z > curl - 0.9) & (Z < curl + 0.9)
        put(m, brim, "orange")
        put(m, brim & (e > 0.93), "orange2")
        s = ((np.abs(X) / (10.2 - (Z - 73) * 0.16)) ** 3 + (AY / (9.4 - (Z - 73) * 0.2)) ** 3 < 1) & (Z > 72) & (Z < 87)
        dent = 87 - np.clip(3.4 - AY, 0, 4) * 1.1 + np.clip(X - 2, 0, 9) * 0.1
        pinch = (X > 4) & (AY > 5.2 - (X - 4) * 0.12) & (Z > 81)
        s &= (Z < dent) & ~pinch
        put(m, s, "orange")
        put(m, s & (Z < 76.5), "umbra_black2")
        put(m, s & (Z < 76.5) & (np.floor(np.arctan2(Y, X) * 6.4) % 3 == 0), "steel")
        put(m, box(9, 11.5, -2, 2, 73.5, 77), "gold", True)
    elif k in ("tricorn", "cavalier"):
        r, th = np.hypot(X + 1, Y), np.arctan2(Y, X + 1)
        if k == "tricorn":            # turned up on three sides, braided, a skull
            c = np.cos(3 * th)
            rad = 16.6 + 5.6 * c
            lift = 3.0 + 5.4 * (1 - c) / 2.0
            z0 = 73.0
        else:                         # wide, pinned up on one side, a long plume
            c = np.clip(np.sin(th), 0, 1) ** 2
            rad = 19.0 - 5.0 * c
            lift = 1.2 + 10.0 * c
            z0 = 73.0
        brim = (r < rad) & (Z > z0) & (Z < z0 + 1.6)
        lean = np.clip(Z - z0, 0, 12) * 0.22
        wall = (r < rad + lean) & (r > rad + lean - 2.1) & (Z > z0) & (Z < z0 + 1 + lift)
        put(m, brim & ~skull(), "orange")
        put(m, wall, "orange")
        put(m, brim & (r < rad - 2.0) & (np.floor(r) % 4 == 0), "orange2", True)
        put(m, wall & (Z > z0 + lift - 0.6), "gold")
        s = crown(2.6, 72, 3.0) | (((np.abs(X) / 9.4) ** 3 + (AY / 9.0) ** 3 < 1) & (Z > 73) & (Z < 83))
        put(m, s, "orange")
        put(m, s & (Z > 82), "orange2")
        put(m, crown(2.8, 74, 3.0, top=77) | (s & (Z > 73) & (Z < 77)), "war_red2" if k == "tricorn" else "umbra_black2")
        if k == "tricorn":
            for side in (1, -1):                                     # cockades on the two front flaps
                a = np.radians(60 * side)
                cx, cy = np.cos(a) * 11.6 - 1, np.sin(a) * 11.6
                put(m, ball((cx, cy, 78.0), 2.0) & (r > 11.4), "gold" if side > 0 else "ivory")
        else:
            put(m, ball((3, 11.6, 77.5), 2.2), "gold")
            for i in range(9):
                t = i / 8.0
                p = np.array([4 - 22 * t, 12.0 + 1.5 * np.sin(t * 3.1), 78 + 11 * np.sin(t * 2.5)])
                put(m, ball(p, (3.0 - t, 1.5, 2.7 - 1.0 * t)), "white" if i % 2 == 0 else "ivory")
            put(m, rod([(4, 12, 78), (-7, 13.4, 88.2), (-18, 12.4, 84.6)], 0.6) , "ivory2")
    return crop(mask(m))


MODELS = {}
for _name, _keys, _fn in (("head", HEADS, head), ("eyes", EYES, eyes), ("brow", BROWS, brow), ("hair", HAIR, hair), ("beard", BEARDS, beard),
                          ("mark", MARKS, mark), ("extra", EXTRAS, extra), ("helmet", HATS, hat)):
    for _k in _keys:
        MODELS["vx_chr_%s_%s" % (_name, _k)] = (lambda fn=_fn, k=_k: (lambda m: m if "base" in m.extra else crop(m))(fn(k)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        MODELS[n]().export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
