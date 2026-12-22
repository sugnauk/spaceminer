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

vx_chr_head_* is a whole face in one model (crowds, dummies). Your own face
is built part by part instead (personal.gd draw_head):
vx_chr_skin_<shape> HEADS     vx_chr_lid_<key>     LIDS, the eye's shape
vx_chr_eyer_<colour> EYES     vx_chr_nose_<key>    NOSES
vx_chr_mouth_<key>  MOUTHS    vx_chr_ear_<key>     EARS
vx_chr_detail_<key> SKINS     vx_chr_paint_<key>   PAINTS, make-up
vx_chr_jewel_<key>  JEWELS
"""
import functools
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
SX, SY, SZ = F.SX * 2, F.SY * 2, F.SZ * 2
_x = np.arange(SX) + 0.5 - SX / 2.0
_y = np.arange(SY) + 0.5 - SY / 2.0
_z = np.arange(SZ) + 0.5
X, Y, Z = np.meshgrid(_x, _y, _z, indexing="ij")
AY = np.abs(Y)

HEADS = ("round", "square", "long", "slim", "broad", "rugged", "oval", "heart", "diamond", "chiselled", "heavy", "gaunt")
LIDS = ("open", "wide", "narrow", "almond", "sleepy", "stern", "sad", "lashes", "wink")
NOSES = ("straight", "button", "long", "broad", "hooked", "broken", "upturned", "sharp", "flat", "bulb")
MOUTHS = ("level", "smile", "smirk", "frown", "full", "thin", "wide", "grin", "gritted", "goldtooth", "open")
EARS = ("round", "small", "large", "pointed", "long", "notched", "chrome")
SKINS = ("lines", "weathered", "tired", "dimples", "hollow", "moles", "blush", "vitiligo", "scales", "seams")
PAINTS = ("liner", "wing", "smoke", "azure", "violet", "gilt", "redlip", "plumlip", "blacklip", "pearl", "raccoon", "glitter")
JEWELS = ("hoops", "bighoops", "stud", "cuffs", "nosering", "septum", "browring", "lipring", "chain", "spikes", "tusks")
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
        "dreads", "topknot", "undercut", "pomp", "mullet", "captain", "waves", "cornrows", "pigtails", "curtains", "liberty",
        "pixie", "shag", "bowl", "emo", "hime", "spacebuns", "highpony", "halfup", "sidebraid", "viking", "fauxhawk", "twists", "ringlets",
        "wolf", "flow", "receding", "tonsure", "crown", "warhawk", "bigwave")
BEARDS = ("stubble", "tash", "goatee", "chops", "short", "full", "long", "handlebar", "braided", "forked", "soulpatch", "anchor", "circle", "wizard")
MARKS = ("scar", "freckles", "warpaint", "stripes", "tattoo", "circuit", "plate", "claw", "kohl", "skull",
         "cross", "burn", "tribal", "barcode", "star", "web", "halfred", "tears", "visorband", "runes")
EXTRAS = ("glasses", "shades", "patch", "optic", "headset", "respirator", "lens", "monocle", "goggles", "scarf")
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
    "oval": ((54, 55.4, 58, 60, 63), (3.6, 5.0, 6.6, 7.4, 7.9)),
    "heart": ((55, 56, 58, 60.5, 63), (2.0, 3.2, 5.2, 7.2, 8.4)),
    "diamond": ((54, 55, 57.5, 60, 63), (2.6, 3.6, 5.2, 7.0, 8.6)),
    "chiselled": ((54, 55, 56.5, 58, 63), (4.8, 6.4, 7.6, 8.0, 7.9)),
    "heavy": ((54, 55, 57, 59, 63), (6.2, 7.6, 8.9, 9.2, 8.6)),
    "gaunt": ((54, 55, 57, 60, 63), (3.4, 4.6, 5.6, 6.2, 8.0)),
}
FOOT = {"round": 56, "square": 56, "long": 54, "slim": 55, "broad": 56, "rugged": 55, "oval": 54, "heart": 55, "diamond": 54, "chiselled": 54,
        "heavy": 54, "gaunt": 54}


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


def skin(jaw):
    """The head on its own, for a face built part by part (personal.gd
    draw_head): no nose, ears or mouth, just the whites of the eyes."""
    m = model()
    neck = (np.hypot(X + 0.5, Y) < 4.2) & (Z > 52) & (Z < 60)
    put(m, skull(0.0, jaw) | neck, "orange")
    put(m, neck & (Z < FOOT[jaw] + 0.5), "orange2")
    f = lambda *a, **k: face(m, *a, jaw=jaw, **k)
    f(2, 6, 65, 68, "white")
    if jaw == "rugged":
        f(0, 1, 55, 57, "orange2")
    elif jaw == "chiselled":
        f(5, 7, 60, 61, "orange2")
        f(0, 1, 54, 56, "orange2")
    elif jaw == "gaunt":
        f(5, 6, 58, 62, "orange2")
    elif jaw == "diamond":
        f(6, 8, 61, 62, "orange2")
    elif jaw == "heavy":
        f(0, 4, 55, 56, "orange2")
    return m


def lid(k):
    """Eye shape: lids and lashes, over the iris."""
    m = model()
    f = lambda *a, **q: face(m, *a, **q)
    lower = lambda: f(3, 6, 64, 65, "orange2")
    if k == "open":
        f(2, 6, 68, 69, "dark")
        f(6, 7, 67, 68, "dark")
        lower()
    elif k == "wide":
        f(2, 6, 68, 69, "white")
        f(2, 6, 69, 70, "dark")
        f(6, 7, 67, 69, "dark")
        f(2, 6, 64, 65, "white")
        f(3, 6, 63, 64, "orange2")
    elif k == "narrow":
        f(2, 7, 67, 68, "dark")
        f(2, 6, 68, 69, "orange2")
        lower()
    elif k == "almond":
        f(2, 3, 67, 68, "dark")
        f(3, 6, 68, 69, "dark")
        f(6, 8, 68, 69, "dark")
        f(6, 7, 67, 68, "white")
        f(2, 3, 65, 66, "orange")
        lower()
    elif k == "sleepy":
        f(2, 6, 67, 69, "orange2")
        f(2, 6, 66.9, 68, "dark")
        f(2, 6, 68, 69, "orange2")
        f(3, 6, 63, 65, "orange2")
    elif k == "stern":
        f(2, 4, 67, 68, "dark")
        f(4, 7, 68, 69, "dark")
        f(2, 4, 68, 69, "orange2")
        lower()
    elif k == "sad":
        f(2, 4, 68, 69, "dark")
        f(4, 6, 67, 68, "dark")
        f(6, 7, 66, 67, "dark")
        f(4, 6, 68, 69, "orange2")
        lower()
    elif k == "lashes":
        f(2, 7, 68, 69, "dark")
        f(6, 7, 69, 70, "dark")
        f(4, 5, 69, 70, "dark")
        f(6, 8, 67, 68, "dark")
        f(5, 6, 64, 65, "dark")
        f(3, 5, 64, 65, "orange2")
    elif k == "wink":                 # the left eye shut
        f(-6, -2, 68, 69, "dark", mirror=False)
        f(-7, -6, 67, 68, "dark", mirror=False)
        f(-6, -3, 64, 65, "orange2", mirror=False)
        f(2, 6, 65, 68, "orange", mirror=False)
        f(2, 6, 67, 68, "orange2", mirror=False)
        f(2, 6, 65.9, 67, "dark", mirror=False)
        f(6, 7, 66.9, 68, "dark", mirror=False)
    return mask(m)


def nose_part(k):
    m = model()
    b = lambda *a: box(*a)
    tip, wing, bridge, dark = {
        "straight": (b(7, 10, -1, 1, 62, 64.1), b(7, 9, -2, 2, 62, 64), b(7, 9, -1, 1, 64, 68), None),
        "button": (b(7, 10, -1, 1, 62, 64), b(7, 9, -2, 2, 62, 64), b(7, 9, -1, 1, 64, 65), None),
        "long": (b(7, 11, -1, 1, 60, 62), b(7, 9, -2, 2, 60, 62), b(7, 10, -1, 1, 62, 66) | b(7, 9, -1, 1, 66, 69), None),
        "broad": (b(7, 10, -2, 2, 62, 64), b(7, 9, -3, 3, 62, 64), b(7, 9, -1, 1, 64, 67), None),
        "hooked": (b(7, 11, -1, 1, 62, 65) | b(9, 11, -1, 1, 61, 62), b(7, 9, -2, 2, 62, 64), b(7, 10, -1, 1, 65, 68), None),
        "broken": (b(7, 10, -2, 1, 62, 64), b(7, 9, -3, 2, 62, 64), b(7, 9, 0, 2, 64, 66) | b(7, 9, -1, 1, 66, 68), b(8, 9, 0, 2, 66, 67)),
        "upturned": (b(7, 10, -1, 1, 63, 65), b(7, 9, -2, 2, 62, 64), b(7, 9, -1, 1, 64, 67), b(7, 9, -2, 2, 62, 63)),
        "sharp": (b(7, 11, -1, 1, 62, 63) | b(7, 10, -1, 1, 63, 65), b(7, 9, -1, 1, 62, 64), b(7, 9, -1, 1, 65, 69), None),
        "flat": (b(7, 9, -2, 2, 62, 64), b(7, 9, -3, 3, 62, 63), b(7, 8, -1, 1, 64, 66), None),
        "bulb": (b(7, 11, -2, 2, 62, 64) | b(7, 10, -2, 2, 61, 65), b(7, 9, -3, 3, 62, 64), b(7, 9, -1, 1, 64, 68), None),
    }[k]
    s = tip | wing | bridge
    put(m, s, "orange")
    low = np.where(s, Z, 999).min()
    put(m, s & (Z < low + 0.6), "orange2")
    if dark is not None:
        put(m, dark, "orange2")
    if k == "bulb":
        put(m, tip & (X > 9), "orange2")
    return mask(m)


def mouth(k):
    m = model()
    f = lambda *a, **q: face(m, *a, **q)
    if k == "level":
        f(0, 3, 59, 60, "orange2")
        f(0, 1, 57, 58, "orange2")
    elif k == "smile":
        f(0, 3, 58, 59, "orange2")
        f(3, 4, 59, 60, "orange2")
        f(4, 5, 60, 61, "orange2")
    elif k == "smirk":
        f(-3, 2, 58, 59, "orange2", mirror=False)
        f(2, 4, 59, 60, "orange2", mirror=False)
        f(4, 5, 60, 61, "orange2", mirror=False)
    elif k == "frown":
        f(0, 3, 59, 60, "orange2")
        f(3, 4, 58, 59, "orange2")
        f(4, 5, 57, 58, "orange2")
    elif k == "full":
        f(0, 3, 58, 60, "orange2")
        f(0, 2, 57, 58, "orange2")
        f(1, 2, 60, 61, "orange2")
        f(0, 3, 59, 59.9, "red_dark")
    elif k == "thin":
        f(0, 2, 59, 60, "orange2")
    elif k == "wide":
        f(0, 5, 59, 60, "orange2")
        f(0, 2, 57, 58, "orange2")
    elif k in ("grin", "goldtooth", "gritted"):
        f(0, 4, 58, 60, "white2")
        f(4, 5, 59.9, 61, "orange2")
        f(0, 4, 57, 58, "orange2")
        f(0, 4, 60, 61, "red_dark")
        if k == "gritted":
            f(0, 4, 60, 61, "orange2")
            f(1, 2, 58, 60, "steel2")
            f(3, 4, 58, 60, "steel2")
            f(4, 5, 59.9, 61, 0)
        elif k == "goldtooth":
            f(1, 2, 58.9, 60, "gold", mirror=False)
            f(-3, -2, 58, 59, "umbra_black", mirror=False)
    elif k == "open":
        f(0, 2, 57, 60, "red_dark")
        f(0, 2, 59, 60, "white2")
        f(2, 3, 57, 60, "orange2")
        f(0, 2, 56, 57, "orange2")
    return mask(m)


def ear(k):
    m = model()
    s = {"round": ears(), "small": both(-1, 1, 7, 9, 64, 67), "large": both(-2, 2, 7, 10, 62, 69) & ~both(1, 2, 7, 10, 62, 64),
         "notched": ears() | both(-2, 2, 7, 9, 68, 69), "chrome": both(-3, 2, 7, 10, 63, 69)}.get(k)
    if k in ("pointed", "long"):
        s = ears().copy()
        n = 6 if k == "pointed" else 10
        for i in range(n):            # sweeps up, back and clear of the hair
            t = i / float(n)
            out, up = (0.45, 0.75) if k == "pointed" else (0.85, 0.35)
            s |= both(-2 - i * 0.3, 2 - i * 0.3 - t * 2.6, 7 + i * out, 9 + i * out, 64 + t * 2 + i * up, 68 + i * up - t)
    put(m, s, "orange")
    put(m, s & both(-1, 1, 8, 12, 64, 67), "orange2")
    if k == "notched":
        put(m, box(-1, 1, -10, -7, 67, 70) | box(0, 2, 7, 10, 63, 65), 0)
    elif k == "chrome":
        put(m, s, "steel")
        put(m, s & (np.hypot(X + 0.5, Z - 66) < 2) & (AY > 9), "gunmetal")
        put(m, s & (np.hypot(X + 0.5, Z - 66) < 1) & (AY > 9), "cyan_dim")
        put(m, both(-1, 0, 8, 9, 69, 73), "steel2")
    m2 = m.g.copy()
    m = mask(m)
    if k in ("pointed", "long", "chrome"):       # drawn over the hair: the head still hides the far ear
        m.g[skull(1.6) & (m.g == 0)] = MASK
    if k in ("small", "notched"):     # the stand-in must not leave an ear's shape behind
        m.g[ears() & (m2 == 0)] = 0
    return m


def skin_detail(k):
    m = model()
    pix = lambda pts, mat, mirror=True: [face(m, y, y + 1, z, z + 1, mat, mirror=mirror) for (y, z) in pts]
    if k == "lines":
        pix([(3, 61), (4, 60), (7, 65), (7, 63)], "orange2")
        face(m, 0, 5, 73, 74, "orange2")
    elif k == "weathered":
        pix([(3, 61), (4, 60), (4, 59), (7, 65), (7, 63), (3, 63), (4, 63), (1, 69), (4, 57)], "orange2")
        face(m, 0, 6, 73, 74, "orange2")
        face(m, 1, 5, 71.9, 73, "orange2")
    elif k == "tired":
        face(m, 2, 6, 63, 65, "orange2")
    elif k == "dimples":
        pix([(5, 60), (5, 59)], "orange2")
    elif k == "hollow":
        pix([(5, 61), (6, 62), (5, 60), (6, 61), (5, 59), (4, 59), (7, 63)], "orange2")
    elif k == "moles":
        pix([(4, 61), (-6, 64), (-3, 57), (6, 71)], "wood_warm2", False)
    elif k == "blush":
        face(m, 4, 7, 62, 64, "orange2")
    elif k in ("vitiligo", "scales", "seams"):
        s = person("round") & ~skull(-0.9)
        if k == "vitiligo":
            n = np.sin(X * 0.62 + 1.3) + np.sin(Y * 0.55 + 0.4) + np.sin(Z * 0.6 + Y * 0.25)
            put(m, s & (n > 1.25) & (Z > 55), "ivory")
        elif k == "scales":
            t = (np.floor(Z / 2) % 2) * 1.5
            put(m, s & ((np.floor(Y + t) % 3 == 0) | (np.floor(Z) % 2 == 0)) & ((AY > 4) | (Z > 71)) & (np.floor(Z + Y) % 2 == 0), "orange2")
        else:                         # synthetic skin, panel by panel
            front = _front("round")
            put(m, front & (np.abs(AY - 6.5) < 0.6) & (Z < 65) & (Z > 56), "gunmetal2")
            put(m, front & (np.abs(Z - 62.5) < 0.6) & (AY > 4) & (AY < 7), "gunmetal2")
            put(m, front & (np.abs(Z - 72.5) < 0.6), "gunmetal2")
            put(m, front & (AY < 0.9) & (Z < 58), "gunmetal2")
            put(m, front & (np.abs(AY - 6.5) < 0.6) & (np.abs(Z - 72.5) < 0.6), "cyan_dim")
        m.g[nose() | ears()] = 0
        put(m, _front("round") & (AY > 2) & (AY < 6) & (Z > 65) & (Z < 68), 0)
    return mask(m)


def paint(k):
    """Make-up: over the skin, under the lashes and lips' own shape."""
    m = model()
    f = lambda *a, **q: face(m, *a, **q)
    lips = {"redlip": ("war_red", "war_red2"), "plumlip": ("umbra_violet", "umbra_black2"), "blacklip": ("umbra_black", "dark"), "pearl": ("ivory", "ivory2")}
    lid_c = {"azure": "blue", "violet": "umbra_violet", "gilt": "gold", "smoke": "umbra_black2", "glitter": "ivory"}
    if k in lips:
        a, b = lips[k]
        f(0, 3, 58, 60, a)
        f(1, 2, 60, 61, a)
        f(0, 2, 57, 58, a)
        f(0, 3, 59, 60, b)
    elif k == "liner":
        f(2, 7, 64, 65, "umbra_black")
        f(6, 7, 65, 68, "umbra_black")
    elif k == "wing":
        f(2, 6, 69, 70, "umbra_black")
        f(6, 8, 68, 70, "umbra_black")
        f(7, 8.5, 70, 71, "umbra_black")
    elif k == "raccoon":
        f(1, 8, 63, 70, "umbra_black2")
        f(2, 6, 65, 68, 0)
    elif k in lid_c:
        f(2, 7, 69, 70, lid_c[k])
        f(5, 8, 68, 70, lid_c[k])
        f(6, 8, 70, 71, lid_c[k])
        if k == "smoke":
            f(2, 7, 64, 65, lid_c[k])
        elif k == "glitter":
            f(3, 7, 63, 64, "ivory")
            f(4, 6, 62, 63, "gold")
            f(5, 6, 69, 70, "gold")
    return mask(m)


def jewel(k):
    m = model()
    def ring(side, z, r, mat="gold", y=9.0):
        d = np.hypot(X, Z - z)
        put(m, (d < r) & (d > r - 1.3) & (np.abs(Y - side * y) < 0.6), mat)
        put(m, box(-1, 1, min(side * 8, side * 10), max(side * 8, side * 10), 63, 64), mat)
    if k == "hoops":
        for sd in (1, -1):
            ring(sd, 61.4, 2.7)
    elif k == "bighoops":
        for sd in (1, -1):
            ring(sd, 58.6, 4.6)
    elif k == "stud":
        put(m, both(-1, 1, 8, 10, 63, 65), "ivory")
        put(m, both(-1, 0, 9, 10, 64, 65), "cyan_dim")
    elif k == "cuffs":
        for z in (64, 66, 68):
            put(m, both(-2, 2, 8, 10, z, z + 1) & ~both(-1, 1, 7, 9, z, z + 1), "steel")
        ring(1, 61.4, 2.7, "steel")
    elif k == "nosering":
        put(m, box(8, 10, 1, 3, 61, 64) & ~box(8, 9, 1, 2, 62, 63), "gold")
    elif k == "septum":
        put(m, box(9, 11, -2, 2, 60, 63) & ~box(8, 12, -1, 1, 61, 63), "steel")
    elif k == "browring":
        put(m, box(7, 9.5, 5, 6, 69, 73), "gold")
        put(m, box(7, 9.5, 4.9, 6, 70, 72), "steel")
    elif k == "lipring":
        put(m, box(8, 10, 1, 3, 57, 60) & ~box(8, 9, 1, 2, 58, 59), "steel")
    elif k == "chain":                # nose to ear
        put(m, box(8, 10, 1, 3, 61, 64) & ~box(8, 9, 1, 2, 62, 63), "gold")
        put(m, rod([(9.4, 2.4, 62), (8.4, 6, 59.5), (3, 9.2, 61), (0, 9.4, 64)], 0.75) & (np.floor(X + Z + Y) % 3 != 0), "gold")
        ring(1, 62, 2.0)
    elif k == "spikes":               # a row through the bridge and chin
        for (y, z) in ((3, 71), (-3, 71)):
            put(m, box(8, 11, y - 1, y, z, z + 1), "steel")
        put(m, box(8, 11, -0.9, 1, 55.9, 57), "steel")
        put(m, both(-1, 1, 8, 12, 65, 66), "steel")
    elif k == "tusks":                # through the lower lip
        for sd in (1, -1):
            put(m, rod([(8.4, sd * 2.6, 58), (10.2, sd * 3.4, 59), (10.4, sd * 3.8, 62.4)], 0.95, 0.5), "ivory")
    return crop(mask(m))


def eye_right(col):
    """One eye's iris only (the right one), over the pair."""
    m = eyes(col)
    m.g[(Y > 0) & (m.g != 0) & (m.g != MASK)] = MASK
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
    elif st == "pixie":               # short, feathered forward
        _flow(m, st, scalp(1.9, line=71, side=66, nape=62, sideburn=62))
        for i, y in enumerate((-7, -5, -3, -1, 1, 3, 5)):
            put(m, rod([(0, y, 78), (7, y + 0.6, 77), (9.2, y + 1.6, 73.4 - (i % 3))], 1.5, 0.7) & out, "orange" if i % 2 else "orange2")
    elif st in ("shag", "wolf"):
        body = st == "wolf"
        _flow(m, st, scalp(2.4, line=72, side=64, nape=56, sideburn=60), part=0)
        for i in range(30):
            a = r.uniform(0.7, 5.6)
            x, y = np.cos(a) * 9.4, np.sin(a) * 9.8
            zt = r.uniform(66, 76)
            put(m, rod([(x * 0.9, y * 0.9, zt + 2), (x * 1.1, y * 1.1, zt - 3), (x * 1.2, y * 1.16, zt - (8 if x < 2 else 5))], 1.5, 0.5) & out, "orange" if i % 3 else "orange2")
        if body:
            comb(m, _fall(-11, -6, -1, 8, 42, 68, r, 7) & out, Y + 40, r)
            for sd in (1, -1):
                put(m, rod([(2, sd * 9.5, 68), (4, sd * 10.4, 58), (5.4, sd * 9.4, 50)], 1.6, 0.6) & out, "orange")
        for i, y in enumerate((-6, -3, 0, 3, 6)):
            put(m, rod([(4, y, 78), (8.8, y, 76), (9.4, y * 1.1, 70.6 + (i % 2))], 1.7, 0.7) & out, "orange" if i % 2 else "orange2")
    elif st == "bowl":
        s = scalp(2.6, line=70, side=68, nape=66)
        comb(m, s, np.arctan2(Y, X) * 9 + 60, r, deep=0.2)
        put(m, scalp(1.2, line=72, side=65, nape=61, top=69), "orange2")
    elif st == "emo":                 # a long fringe right across
        body = True
        _flow(m, st, scalp(2.0, line=73, side=62, nape=54), part=5)
        for i, x in enumerate((-4, -1, 2, 5, 7.6)):
            put(m, rod([(x, 6, 77), (x + 0.6, 0, 78), (x + 1.4, -6, 74.5), (x + 1.6 - (i > 3) * 1.4, -9.2 + (i > 3) * 2.4, 66 - i)], 2.1, 0.9) & out, "orange" if i % 2 else "orange2")
        for sd in (1, -1):
            put(m, rod([(3, sd * 9.4, 70), (4.6, sd * 9.6, 60), (5.4, sd * 9.0, 50)], 1.7, 0.7) & out, "orange")
        comb(m, _fall(-10, -6, -1, 9, 48, 72, r) & out, Y + 40, r)
    elif st == "hime":                # a level fringe, cheek locks, straight down the back
        body = True
        _flow(m, st, scalp(2.0, line=70, side=62, nape=52))
        comb(m, skull(2.2) & out & (X > 5) & (Z > 70) & (Z < 78), Y + 40, r)
        comb(m, _fall(2, 6.5, 8, 10.6, 57, 74, r, 0.5) & out, X + 60, r)
        comb(m, _fall(-11, -7, -1, 10, 34, 72, r, 0.8) & out, Y + 40, r)
        comb(m, _fall(-8, 1, 8, 10.6, 38, 72, r, 0.8) & out, X + 60, r)
    elif st in ("spacebuns", "halfup"):
        body = st == "halfup"
        _flow(m, st, scalp(1.8, line=71, side=64, nape=(50 if body else 60)), part=(0 if st == "spacebuns" else None))
        cs = [(-1.0, 7.5, 80.0), (-1.0, -7.5, 80.0)] if st == "spacebuns" else [(-6.0, 0.0, 81.0)]
        for c in cs:
            put(m, ball(c, (4.2, 4.2, 4.0)) & out, "orange")
            sw = np.floor(np.arctan2(Y - c[1], X - c[0]) * 1.6 + (Z - c[2]) * 0.8) % 2 == 0
            put(m, ball(c, (4.3, 4.3, 4.1)) & sw & out, "orange2")
            put(m, (np.hypot(X - c[0], Y - c[1]) < 3.4) & (np.abs(Z - c[2] + 3.4) < 0.8) & out, "war_red2")
        for sd in (1, -1):
            put(m, rod([(8, sd * 5, 75), (8, sd * 8.4, 70), (6.6, sd * 9, 60)], 1.0, 0.5) & out, "orange")
        if body:
            comb(m, _fall(-11, -7, -1, 9.5, 42, 70, r) & out, Y + 40, r)
            comb(m, _fall(-8, 0, 8, 10.4, 46, 70, r) & out, X + 60, r)
    elif st == "highpony":
        body = True
        _flow(m, st, scalp(1.6, line=72, side=65, nape=61, sideburn=62))
        put(m, rod([(-4, 0, 78), (-5, 0, 81)], 2.6), "gold")
        pts = [(-5, 0, 82), (-9, 0, 86), (-14, 0.5, 82), (-16, 1.0, 68), (-14.5, 0.6, 50)]
        comb(m, rod(pts, 3.4, 1.2) & out, Y + 40 + np.sin(Z * 0.4), r)
    elif st == "sidebraid":
        body = True
        _flow(m, st, scalp(2.0, line=72, side=62, nape=57, sideburn=62), part=-5)
        put(m, rod([(7.6, -5, 77), (9.2, 1, 75.6), (8.0, 7, 71)], 2.0, 1.4) & out, "orange")
        _plait(m, (0.0, 10.0, 60), (7.4, 8.6, 38), 2.5)
        put(m, rod([(-8.8, -3, 60), (-7.5, 5, 58), (0, 9.8, 60)], 2.4) & out, "orange")
    elif st == "viking":              # clipped sides, a fat plait from the brow to the back
        body = True
        put(m, scalp(1.3, line=72, side=66, nape=60, sideburn=65), "orange2")
        s = skull(1.8) & out & (AY < 5.4) & (Z > 72)
        _flow(m, st, s)
        _plait(m, (7, 0, 77.5), (-7, 0, 77.5), 2.6, None)
        _plait(m, (-9.6, 0, 74), (-11.0, 0, 42), 2.5, "steel")
        for sd in (1, -1):
            _plait(m, (3, sd * 7.0, 76), (-8.4, sd * 7.4, 71), 1.4, None)
    elif st == "fauxhawk":
        put(m, scalp(1.3, line=72, side=66, nape=60, sideburn=64), "orange2")
        for i, x in enumerate(np.arange(-8, 9, 2.0)):
            h = 82.5 - abs(x - 5) * 0.42
            for y in (-2.6, 0, 2.6):
                put(m, rod([(x, y, 74), (x + 1.0, y * 0.5, h - abs(y) * 0.5)], 1.6, 0.7) & out, "orange" if (i + int(y)) % 2 else "orange2")
    elif st == "twists":
        put(m, scalp(1.3, line=72, side=66, nape=61, sideburn=64), "orange2")
        for i, x in enumerate(np.arange(-8, 9, 2.7)):
            for j, y in enumerate(np.arange(-8, 9, 2.7)):
                if np.hypot(x, y) > 10.5:
                    continue
                z = 77.5 - 0.09 * (x * x + y * y) * 0.6
                q = r.uniform(-0.8, 0.8, 2)
                pts = [(x, y, z - 1.5), (x * 1.1 + q[0], y * 1.1 + q[1], z + 3.4)]
                put(m, rod(pts, 1.15, 0.85) & out, "orange")
                put(m, rod(pts, 1.15, 0.85) & out & (np.floor(Z + X) % 3 == 0), "orange2")
    elif st == "ringlets":
        body = True
        _flow(m, st, scalp(1.9, line=72, side=63, nape=58), part=0)
        spots = [(-9.4, y) for y in (-7.5, -4.5, -1.5, 1.5, 4.5, 7.5)] + [(x, sd * 9.8) for sd in (1, -1) for x in (-6, -3, 0, 3.4)]
        for i, (x, y) in enumerate(spots):
            zb = 46 + r.randint(0, 5) + (x > 0) * 4
            zz = np.clip(Z, zb, 70)
            c = (np.hypot(X - x * 1.06 - np.cos(zz * 1.3 + i) * 0.8, Y - y * 1.06 - np.sin(zz * 1.3 + i) * 0.8) < 1.5) & (Z > zb) & (Z < 70)
            put(m, c & out, "orange")
            put(m, c & out & (np.floor(Z * 0.9 + np.arctan2(Y - y, X - x)) % 3 == 0), "orange2")
    elif st in ("flow", "bigwave"):   # swept back past the collar / a tall surf wave
        _flow(m, st, scalp(2.2, line=74, side=62, nape=53))
        for i, y in enumerate((-7.4, -4.6, -1.6, 1.6, 4.6, 7.4)):
            if st == "flow":
                pts = [(7.8, y, 75.6), (6, y * 1.05, 79), (-4, y * 1.08, 79), (-10, y * 1.06, 70), (-10.6, y * 1.05, 58), (-12.6, y * 1.1, 53)]
                put(m, rod(pts, 1.8, 1.1) & out, "orange" if i % 2 else "orange2")
            else:
                h = 87 - abs(y - 3) * 0.7
                pts = [(-6, y, 77), (2, y, 82), (7, y, h), (11, y, h - 1.5), (11.6, y, h - 4.6)]
                put(m, rod(pts, 1.9, 1.0) & out, "orange" if i % 2 else "orange2")
                put(m, rod([(7.4, y, 75), (6.2, y, h - 2)], 1.7) & out, "orange2" if i % 2 else "orange")
    elif st == "receding":
        s = scalp(1.5, line=77, side=66, nape=60, sideburn=62)
        s &= ~((X > 0) & (Z > 73) & (AY > 2.6))
        s |= skull(1.4) & out & (X > 4) & (Z > 73) & (AY < 2.4)
        _flow(m, st, s)
    elif st == "tonsure":             # bald on top, a fringe round the back
        s = scalp(2.0, line=90, side=65, nape=58, sideburn=62) & (Z < 73) & (X < 4)
        comb(m, s, np.where(np.abs(X) > np.abs(Y), Y, X + 30) + 40, r)
    elif st == "crown":               # a plait worn round the head
        _flow(m, st, scalp(1.6, line=72, side=65, nape=61))
        for i in range(26):
            a = i / 26.0 * 6.283
            c = (np.cos(a) * 9.2 - 0.4, np.sin(a) * 9.2, 75.0 + np.cos(a) * 0.8)
            put(m, ball(c, (1.9, 1.9, 1.9)) & out, "orange" if i % 2 else "orange2")
            if i % 4 == 0:
                put(m, ball((c[0] * 1.14, c[1] * 1.14, c[2] + 0.6), 0.9), "ivory" if i % 8 else "gold")
    elif st == "warhawk":             # a mohawk plaited into bone rings
        body = True
        put(m, scalp(1.2, line=73, side=67, nape=61), "orange2")
        for i, x in enumerate(np.arange(-8, 9, 2.0)):
            put(m, box(x, x + 2, -2.2, 2.2, 74, 83 - abs(x - 2) * 0.35 + (i % 2)) & out, "orange" if i % 2 else "orange2")
            if i % 3 == 0:
                put(m, box(x, x + 1, -3, 3, 76, 78) & out, "ivory")
        for y in (-3, 0, 3):
            _plait(m, (-9.6, y, 74), (-11, y * 1.6, 46 + abs(y)), 1.5, "ivory")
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
    elif st == "soulpatch":
        put(m, skull(1.0) & out & (X > 5) & (AY < 1.6) & (Z > 55) & (Z < 58.5), "orange")
    elif st in ("anchor", "circle"):
        tash(4, 4 if st == "circle" else 0)
        s = skull(1.3) & out & (X > 3) & (Z < 57.6)
        put(m, s & (AY < (4.2 if st == "circle" else 6.4)), "orange")
        put(m, skull(1.3) & out & (X > 5) & (AY < 1.1) & (Z < 58.6), "orange2")
        if st == "anchor":
            put(m, rod([(8.4, 0, 55), (9.2, 0, 52)], 1.8, 0.7) & out, "orange")
    else:
        lo = {"short": 55, "full": 53, "long": 53, "braided": 53, "forked": 53, "wizard": 53}[st]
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
        elif st == "wizard":          # to the belt
            s = np.zeros(X.shape, bool)
            for y in np.arange(-6, 7, 2.0):
                s |= rod([(7.6, y, 58), (10, y, 48), (10.6, y * 0.6, 36), (10.6, y * 0.2, 26 + abs(y))], 2.2, 0.9)
            comb(m, s & out, Y + 40 + np.sin(Z * 0.33) * 1.2, r)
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
    elif k == "cross":                # two old cuts, stitched
        for i in range(6):
            face(m, -7 + i, -6 + i, 58 + i, 59 + i, "war_red2", mirror=False)
            face(m, -2 - i, -1 - i, 58 + i, 59 + i, "war_red2", mirror=False)
    elif k == "burn":
        s = person() & ~skull(-0.9) & (Y > 1.5) & (Z > 56)
        n = np.sin(X * 0.7) + np.sin(Y * 0.8 + 1) + np.sin(Z * 0.55)
        put(m, s & (n > -0.3), "fabric_rust")
        put(m, s & (n > 0.9), "war_red2")
        face(m, 2, 6, 65, 68, 0, mirror=False)
        m.g[nose()] = 0
    elif k == "tribal":
        pix([(6, 72), (5, 71), (7, 71), (6, 70), (7, 69), (6, 64), (5, 63), (6, 63), (4, 62), (5, 62), (3, 61), (4, 60), (5, 59), (6, 60), (4, 57), (3, 56)], "umbra_black")
        face(m, 0, 1, 70, 75, "umbra_black")
        face(m, 1, 2, 72, 74, "umbra_black")
    elif k == "barcode":
        for i, h in enumerate((3, 2, 3, 3, 1, 3)):
            face(m, 2 + i, 2.95 + i, 63 - h, 63, "umbra_black" if i % 2 == 0 else "gunmetal2", mirror=False)
    elif k == "star":
        pix([(5, 63), (4, 62), (5, 62), (6, 62), (5, 61), (3, 62), (7, 62), (4, 60), (6, 60)], "gold")
    elif k == "web":                  # ink spun out from one ear
        s = skull() & ~skull(-0.9) & (Y > 2) & (Z > 56)
        d = np.hypot(np.hypot(X, Y - 8), Z - 66)
        a = np.arctan2(Z - 66, X)
        put(m, s & (d < 10) & ((np.abs(d % 3.2 - 1.6) < 0.45) | (np.abs((a * 1.3) % 1.0 - 0.5) < 0.1)), "umbra_black")
        face(m, 2, 6, 65, 68, 0, mirror=False)
    elif k == "halfred":              # one half of the face, straight down the middle
        s = person() & ~skull(-0.9) & (Y < 0) & (X > -2) & (Z > 55) & (Z < 77)
        put(m, s, "war_red")
        face(m, -6, -2, 65, 68, 0, mirror=False)
        face(m, 0, 1, 56, 60, "umbra_black", mirror=False)
    elif k == "tears":
        pix([(4, 63), (4, 62), (3, 62), (5, 62), (4, 61), (4, 59)], "corv_navy2", True)
    elif k == "visorband":            # a stripe of white across the eyes
        s = person() & ~skull(-0.9) & (Z > 64) & (Z < 69) & (X > -1)
        put(m, s, "ivory")
        put(m, s & (Z < 65), "umbra_black")
        face(m, 2, 6, 65, 68, 0)
    elif k == "runes":
        pix([(0, 71), (0, 72), (0, 73), (0, 74), (1, 73), (3, 72), (4, 71), (4, 73), (5, 72), (6, 63), (6, 62), (6, 61), (5, 62), (5, 59), (4, 58)], "teal_glow_dim", True)
    m = mask(m)
    if k == "halfred":
        m.g[_front("round") & (AY > 2) & (AY < 6) & (Z > 65) & (Z < 68)] = MASK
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
    elif k == "monocle":
        d = np.hypot(Y - 4, Z - 66.5)
        put(m, (X > 9) & (X < 10) & (d < 3.6) & (d > 2.5), "gold")
        put(m, rod([(9.4, 7, 64), (9.0, 8.4, 58), (8, 8.6, 53)], 0.6) & (np.floor(Z) % 2 == 0), "gold")
    elif k == "goggles":              # pushed up on the brow
        band = skull(2.6) & ~skull(1.4) & (Z > 72) & (Z < 75)
        put(m, band, "wood_warm2")
        for side in (1, -1):
            d = np.hypot(Y - side * 4.0, Z - 74)
            put(m, (X > 7) & (X < 12) & (d < 3.7), "brass")
            put(m, (X > 11) & (X < 13) & (d < 2.6), "cyan_dim")
            put(m, (X > 12) & (X < 13) & (np.hypot(Y - side * 4 - 1, Z - 75) < 0.9), "white")
        put(m, box(8, 11, -1, 1, 73, 75), "gunmetal")
    elif k == "scarf":                # pulled up over the nose
        s = skull(1.9) & (Z < 64.5) & (Z > 53)
        put(m, s, "orange")
        put(m, s & (np.abs(np.sin(Z * 0.9 + AY * 0.35)) < 0.3), "orange2")
        put(m, rod([(-9, 1, 60), (-12, 2, 54), (-12, 3, 46)], 1.8, 1.2), "orange2")
        put(m, box(6, 11, -3, 3, 61, 65) & skull(2.6), "orange")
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
            for i in range(9) if "plume" not in S.LEFT_OFF else ():      # the plume swings (cloth.py)
                t = i / 8.0
                p = np.array([4 - 22 * t, 12.0 + 1.5 * np.sin(t * 3.1), 78 + 11 * np.sin(t * 2.5)])
                put(m, ball(p, (3.0 - t, 1.5, 2.7 - 1.0 * t)), "white" if i % 2 == 0 else "ivory")
            if "plume" not in S.LEFT_OFF:
                put(m, rod([(4, 12, 78), (-7, 13.4, 88.2), (-18, 12.4, 84.6)], 0.6) , "ivory2")
    return crop(mask(m))


MODELS = {}
for _name, _keys, _fn in (("head", HEADS, head), ("eyes", EYES, eyes), ("brow", BROWS, brow), ("hair", HAIR, hair), ("beard", BEARDS, beard),
                          ("mark", MARKS, mark), ("extra", EXTRAS, extra), ("skin", HEADS, skin), ("lid", LIDS, lid), ("nose", NOSES, nose_part),
                          ("mouth", MOUTHS, mouth), ("ear", EARS, ear), ("detail", SKINS, skin_detail), ("paint", PAINTS, paint), ("jewel", JEWELS, jewel), ("eyer", EYES, eye_right), ("helmet", HATS, hat)):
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
