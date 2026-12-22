"""Galaxy at Large: HEADS kit, everything from the neck up that the character
creator (godot/src/stations/creator.gd) changes about you: faces, eyes,
brows, hair, beards, face marks, accessories and hats, and the pieces a set
of armour adds round a bare head (GEAR).

Run from the repo root:
    python3 art/voxel/pipeline/heads.py [names...] [--fast]

Layers on the body like suits.py (same pivot, feet at z = 0, facing +x) and
in the same voxels as the armour (manifest "fine": 0.5), so head and body
read as one figure. They are DRAWN on a grid twice as fine and turned into
those voxels at the end (blocks()): faces, beards and gear in whole blocks
(B(), BB(), art()), hair and hats as smooth shapes. Each model is cropped to
what it fills; the manifest's "base" says how high its lowest slice sits
(voxel.gd put).

"orange" / "orange2" is the layer's own colour slot and its shade: skin on
heads, hair colour on hair, brows and beards, the hat colour on hats.

MASK: every layer also carries the head (hair: the trunk too) as an
invisible stand-in (material 239), so hair down your back is hidden by your
face and chest when you face the camera, whichever way you turn.

Landmarks in blocks (x forward, y left, z up; twice that on the grid): head
x, y -4..4, z 28..38; eyes 33, lids 34, brows 35, nose 32..35, mouth 30;
shoulders 26. Everything from block 32 up is the same on every head, so any
hair, brow or hat fits any face.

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

vx_chr_gear_<set>, vx_chr_band_<set>: GEAR, what each armour adds to a head
with its helmet off (neck guard, jaw and ears; the band over the brow).
"""
import functools
import itertools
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


# The bare head is cut from the armour's own voxels ("blocks", two cells of
# this grid): half width in blocks at block heights 27 (chin) to 31, by shape.
# From block 32 up every head is the same, 8 blocks wide and deep.
JAW = {
    "round": (0, 2, 3, 4, 4), "square": (0, 4, 4, 4, 4), "long": (2, 3, 3, 4, 4), "slim": (0, 2, 3, 3, 4),
    "broad": (0, 5, 5, 5, 4), "rugged": (0, 3, 4, 4, 4), "oval": (1, 3, 3, 4, 4), "heart": (0, 1, 2, 3, 4),
    "diamond": (0, 1, 2, 4, 4), "chiselled": (0, 3, 4, 4, 4), "heavy": (4, 5, 5, 5, 5), "gaunt": (2, 2, 3, 3, 3),
}


def B(x0, x1, y0, y1, z0, z1):
    """A box in blocks."""
    return box(x0 * 2, x1 * 2, y0 * 2, y1 * 2, z0 * 2, z1 * 2)


def BB(x0, x1, y0, y1, z0, z1):
    """A box in blocks and its mirror."""
    return both(x0 * 2, x1 * 2, y0 * 2, y1 * 2, z0 * 2, z1 * 2)


@functools.lru_cache(maxsize=None)
def skull(g=0.0, jaw="round", power=3.6):
    """The head's volume. Grown by g it is the rounded shell that hair and
    hats are drawn on, the same for every head."""
    if g:
        top = 76.0
        hw = np.interp(Z, (55, 57, 59, 61, 63, 71, 73, 74.5, top), (4.0, 5.6, 6.9, 7.6, 8.0, 8.0, 7.6, 6.9, 5.6))
        front = np.interp(Z, (56, 58, 62, 72, 74, top), (7.0, 7.9, 8.0, 8.0, 7.4, 5.8))
        back = np.interp(Z, (55, 58, 62, 66, 72, 74, top), (3.0, 5.0, 7.0, 8.0, 8.0, 7.4, 5.8))
        over = np.clip((Z - top) / max(g, 0.5), 0, 1)
        k = np.sqrt(np.clip(1 - over ** 2, 0, 1)) * 0.75 + 0.25          # above the crown it keeps closing in
        hw, front, back = (hw + g) * k, (front + g) * k, (back + g) * k
        hx = np.where(X > 0, front, back)
        s = (np.abs(X) / hx) ** power + (AY / hw) ** power < 1.0
        return s & (Z > 56 - g) & (Z < top + g)
    s = B(-4, 4, -4, 4, 32, 38) & ~BB(-4, -3, 3, 4, 32, 38) & ~BB(3, 4, 3, 4, 36, 38) & ~B(-4, -3, -4, 4, 37, 38) & ~B(3, 4, -4, 4, 37, 38) & ~BB(-4, 4, 3, 4, 37, 38)
    for i, w in enumerate(JAW[jaw]):
        if w:
            back = (-1, -2, -3, -3, -4)[i]
            s |= BB(back, 4, 0, w, 27 + i, 28 + i) & ~BB(3, 4, 4, 9, 20, 40)
    return s


@functools.lru_cache(maxsize=None)
def nose(kind="round"):
    return B(4, 5, -1, 1, 32, 35)


@functools.lru_cache(maxsize=None)
def ears():
    return BB(-1, 1, 4, 5, 32, 34)


@functools.lru_cache(maxsize=None)
def person(jaw="round"):
    """Skin: skull, nose, ears and neck."""
    return skull(0.0, jaw) | nose(jaw) | ears() | neck()


@functools.lru_cache(maxsize=None)
def neck():
    return B(-2, 2, -2, 2, 26, 30)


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


def art(m, rows, mats, top=38, nose_too=False, side=False):
    """Paint the face from a picture: rows from block height `top` down, 8
    letters across, y 4 to -4 (the character's left is on the left); "." is
    bare skin. nose_too: the nose takes the colour of the skin behind it.
    side: the outer letters run on round the side of the head."""
    on = skull() | skull(0.0, "square")
    for r, row in enumerate(rows):
        z = top - r
        for c, ch in enumerate(row):
            if ch == ".":
                continue
            y = 3 - c
            put(m, B(3, 4, y, y + 1, z - 1, z) & on, mats[ch])
            if nose_too and 2 < c < 5 and 32 < z <= 35:
                put(m, B(4, 5, y, y + 1, z - 1, z), mats[ch])
            if side and c in (0, 7):
                put(m, B(-1, 3, y, y + 1, z - 1, z) & on, mats[ch])


def crop(m, body=False):
    """Cut the grid down to what is drawn, keeping the pivot in the middle
    and the blocks whole."""
    solid = (m.g != 0) & (m.g != MASK)
    ii, jj, kk = np.nonzero(solid)
    hx = int(np.ceil(np.abs(_x[[ii.min(), ii.max()]]).max())) + 1
    hy = int(np.ceil(np.abs(_y[[jj.min(), jj.max()]]).max())) + 1
    if body:                      # enough of the chest to hide what hangs behind
        hx, hy = max(hx, 9), max(hy, 13)
    # the stand-in in front of or over a layer still has to hide it
    z0, z1 = int(kk.min()), min(SZ, int(max(kk.max() + 1, 78 if (m.g == MASK).any() else 0)))
    if (m.g == MASK).any():
        hx, hy = max(hx, 11), max(hy, 10)
    hx, hy = min((hx + 1) // 2 * 2, SX // 2), min((hy + 1) // 2 * 2, SY // 2)
    z0, z1 = z0 // 2 * 2, min((z1 + 1) // 2 * 2, SZ)
    cx, cy = SX // 2, SY // 2
    out = V.Model(hx * 2, hy * 2, z1 - z0)
    out.g = m.g[cx - hx:cx + hx, cy - hy:cy + hy, z0:z1].copy()
    out.extra = dict(m.extra, base=z0)
    return out


def _crumbs(g, least=5):
    """Clear bits smaller than `least` voxels that hang in the air."""
    todo = (g != 0) & (g != MASK)
    nb = [d for d in itertools.product((-1, 0, 1), repeat=3) if any(d)]
    while todo.any():
        stack = [tuple(np.argwhere(todo)[0])]
        todo[stack[0]] = False
        part = []
        while stack:
            c = stack.pop()
            part.append(c)
            for d in nb:
                n = (c[0] + d[0], c[1] + d[1], c[2] + d[2])
                if all(0 <= n[i] < g.shape[i] for i in range(3)) and todo[n]:
                    todo[n] = False
                    stack.append(n)
        if len(part) < least:
            for c in part:
                g[c] = 0


def blocks(m, need=3, tidy=False):
    """The finished model: every 2 x 2 x 2 cells become one voxel of the
    armour's size (manifest "fine" 0.5), in the colour most of them have.
    need: how many cells it takes to fill one. tidy: drop loose crumbs."""
    if "base" not in m.extra:
        m = crop(m)
    g = m.g
    q = np.stack([g[a::2, b::2, c::2] for a in (0, 1) for b in (0, 1) for c in (0, 1)], -1)
    real = (q != 0) & (q != MASK)
    votes = np.where(real, (q[..., :, None] == q[..., None, :]).sum(-1), 0)
    best = np.take_along_axis(q, votes.argmax(-1)[..., None], -1)[..., 0]
    n = real.sum(-1)
    out = V.Model(*q.shape[:3])
    out.g = np.where(n >= need, best, np.where((q == MASK).sum(-1) >= 4, MASK, 0)).astype(np.uint8)
    if tidy:
        _crumbs(out.g)
    out.extra = dict(m.extra, base=int(m.extra["base"]) // 2, fine=0.5)
    return out


# ------------------------------------------------------------------ faces


def _shape_marks(m, jaw):
    """What sets a head shape apart besides its outline."""
    S = "orange2"
    if jaw == "rugged":
        art(m, ["...SS...", ".S....S."][::-1], {"S": S}, 31)
    elif jaw == "chiselled":
        art(m, ["S......S", "........", "...SS..."], {"S": S}, 31)
    elif jaw == "gaunt":
        art(m, [".S....S.", ".S....S."], {"S": S}, 32)
    elif jaw == "diamond":
        art(m, ["S......S"], {"S": S}, 32)
    elif jaw == "heavy":
        put(m, BB(3, 4, 0, 3, 27, 28), S)


def skin(jaw):
    """The head on its own, for a face built part by part (personal.gd
    draw_head): no nose, ears or mouth, just the whites of the eyes."""
    m = model()
    put(m, neck(), "orange2")
    put(m, skull(0.0, jaw), "orange")
    put(m, BB(3, 4, 1, 3, 33, 34), "white")
    _shape_marks(m, jaw)
    return m


def head(jaw):
    """A whole plain face in one model, for shop dummies and crowds."""
    m = skin(jaw)
    put(m, nose() | ears(), "orange")
    put(m, B(4, 5, -1, 1, 32, 33) | BB(-1, 0, 4, 5, 32, 33), "orange2")
    art(m, ["DDD..DDD"], {"D": "dark"}, 35)
    put(m, BB(3, 4, 2, 3, 33, 34), "wood_warm2")
    put(m, BB(3, 4, 0, 2, 30, 31), "orange2")
    return m


def lid(k):
    """Eye shape: lids and lashes, over the iris. Block 33 is the eye (the
    iris in the middle letter), 34 the lid."""
    m = model()
    rows = {
        "open": ["DDD..DDD", "........"],
        "wide": ["DWW..WWD", "........"],
        "narrow": ["SSS..SSS", "D.D..D.D"],
        "almond": [".DD..DD.", "D......D"],
        "sleepy": ["SSS..SSS", "D.S..S.D"],
        "stern": ["DD....DD", "..D..D.."],
        "sad": ["..D..D..", "D......D"],
        "lashes": ["DDD..DDD", "D......D"],
        "wink": ["SSS..DDD", "DDD....."],
    }[k]
    art(m, rows, {"D": "dark", "S": "orange2", "W": "white"}, 35)
    if k == "lashes":
        put(m, BB(3, 4, 4, 5, 34, 35), "dark")
    return mask(m)


def nose_part(k):
    m = model()
    bridge = B(4, 5, -1, 1, 33, 35)
    s, low = {
        "straight": (bridge | B(4, 5, -1, 1, 32, 33), None),
        "button": (B(4, 5, -1, 1, 32, 34), None),
        "long": (bridge | B(4, 5, -1, 1, 31, 33) | B(5, 6, -1, 1, 31, 32), None),
        "broad": (bridge | B(4, 5, -2, 2, 32, 33), None),
        "hooked": (bridge | B(5, 6, -1, 1, 33, 34) | B(4, 5, -1, 1, 32, 33), None),
        "broken": (B(4, 5, 0, 2, 33, 35) | B(4, 5, -1, 1, 32, 33), B(4, 5, 0, 1, 33, 34)),
        "upturned": (B(4, 5, -1, 1, 32, 34) | B(5, 6, -1, 1, 33, 34), None),
        "sharp": (bridge | B(4, 6, -1, 1, 32, 33), None),
        "flat": (B(4, 5, -2, 2, 32, 33), None),
        "bulb": (bridge | B(4, 6, -1, 1, 32, 33) | BB(4, 5, 1, 2, 32, 33), B(5, 6, -1, 1, 32, 33)),
    }[k]
    put(m, s, "orange")
    z = np.where(s, Z, 999).min()
    put(m, s & (Z < z + 2), "orange2")
    if k in ("sharp", "upturned", "button"):                         # lit tips
        put(m, s & (Z < z + 2) & (X > 8 + 2 * (k != "button")), "orange")
    if low is not None:
        put(m, low, "orange2")
    return mask(m)


def mouth(k):
    m = model()
    rows = {                      # blocks 31, 30, 29
        "level": ["........", "..SSSS..", "........"],
        "smile": [".S....S.", "..SSSS..", "........"],
        "smirk": [".S......", "..SSSS..", "........"],
        "frown": ["........", "..SSSS..", ".S....S."],
        "full": ["........", "..RRRR..", "...SS..."],
        "thin": ["........", "...SS...", "........"],
        "wide": ["........", ".SSSSSS.", "........"],
        "grin": [".S....S.", "..WWWW..", "........"],
        "gritted": ["........", ".WGWGWG.", "........"],
        "goldtooth": [".S....S.", "..WOWW..", "........"],
        "open": ["........", "..WWWW..", "..RRRR.."],
    }[k]
    art(m, rows, {"S": "orange2", "R": "red_dark" if k == "open" else "fabric_rust", "W": "white2", "G": "steel2", "O": "gold"}, 32)
    return mask(m)


def ear(k):
    m = model()
    s = {"round": ears(), "small": BB(-1, 0, 4, 5, 33, 34), "large": BB(-2, 1, 4, 5, 31, 35), "notched": ears() | BB(-1, 0, 4, 5, 34, 35),
         "chrome": BB(-2, 1, 4, 5, 32, 35)}.get(k)
    if k == "pointed":
        s = ears() | BB(-2, 0, 4, 5, 34, 35) | BB(-2, -1, 5, 6, 35, 36)
    elif k == "long":
        s = ears() | BB(-2, 0, 5, 6, 33, 35) | BB(-3, -1, 6, 7, 34, 35) | BB(-3, -2, 7, 8, 34, 36)
    put(m, s, "orange")
    if k not in ("small", "chrome"):
        put(m, BB(-1, 0, 4, 5, 32, 33), "orange2")
    if k == "notched":
        put(m, B(0, 1, 4, 5, 32, 33) | B(-1, 0, -5, -4, 33, 34), 0)
    elif k == "chrome":
        put(m, s, "steel")
        put(m, BB(-1, 0, 4, 5, 33, 34), "cyan_dim")
        put(m, BB(-2, 1, 4, 5, 34, 35), "gunmetal")
    bare = (m.g == 0) & ears()
    m = mask(m)
    if k in ("pointed", "long", "chrome"):       # drawn over the hair: the head still hides the far ear
        m.g[skull(1.6) & (m.g == 0)] = MASK
    m.g[bare] = 0                  # the stand-in must not leave an ear's shape behind
    return m


def skin_detail(k):
    m = model()
    mats = {"S": "orange2", "M": "wood_warm2", "I": "ivory", "G": "gunmetal2", "C": "cyan_dim"}
    rows, side = {                # from block 37 down; the eyes are the fifth row
        "lines": (["........", ".SSSSSS.", "........", "........", "........", "........", "S......S"], False),
        "weathered": (["..SSSS..", "S......S", "........", "........", "........", "S......S", ".S....S.", "S......S"], False),
        "tired": (["........"] * 5 + [".SS..SS."], False),
        "dimples": (["........"] * 7 + ["S......S"], False),
        "hollow": (["........"] * 5 + ["S......S", "SS....SS", ".S....S."], False),
        "moles": (["......M.", "........", "........", "........", "........", "M.......", ".....M.."], False),
        "blush": (["........"] * 5 + ["SS....SS"], False),
        "vitiligo": (["III.....", "II......", "I.......", "........", "........", ".....III", "......II", "II....I.", ".II....."], True),
        "scales": (["S.S..S.S", ".S.SS.S.", "S......S", "........", "S......S", "........", "S......S", ".S....S.", "S.S..S.S"], True),
        "seams": (["CGGGGGGC", "G......G", "G......G", "........", "........", "GG....GG", "G......G", "G......G", "...GG..."], False),
    }[k]
    art(m, rows, mats, side=side)
    return mask(m)


def paint(k):
    """Make-up: over the skin, under the lashes and lips' own shape."""
    m = model()
    lips = {"redlip": ("war_red", "war_red2"), "plumlip": ("umbra_violet", "umbra_black2"), "blacklip": ("umbra_black", "dark"), "pearl": ("ivory", "ivory2")}
    shadow = {"azure": "blue", "violet": "umbra_violet", "gilt": "gold", "smoke": "umbra_black2"}
    if k in lips:
        art(m, ["..PPPP..", "...QQ..."], {"P": lips[k][0], "Q": lips[k][1]}, 31)
        return mask(m)
    c = {"P": shadow.get(k, "umbra_black"), "I": "ivory", "G": "gold"}
    rows = {                      # blocks 35, 34, 33 (the eye), 32
        "liner": ["........", "........", "P......P", ".PP..PP."],
        "wing": ["P......P", "P......P", "P......P", "........"],
        "raccoon": ["PPP..PPP", "PPPPPPPP", "P..PP..P", "PPP..PPP"],
        "glitter": ["GIG..GIG", "........", "I......I", ".G....G."],
        "smoke": ["PPP..PPP", "........", "P......P", "PPP..PPP"],
    }.get(k, ["PPP..PPP", "........", "P......P", "........"])
    art(m, rows, c, 36)
    return mask(m)


def jewel(k):
    m = model()
    P = lambda s, c: put(m, s, c)
    if k == "hoops":
        P(BB(-1, 0, 5, 6, 30, 32), "gold")
    elif k == "bighoops":
        P(BB(-2, 1, 5, 6, 28, 32) & ~BB(-1, 0, 5, 6, 29, 31), "gold")
    elif k == "stud":
        P(BB(-1, 0, 5, 6, 32, 33), "ivory")
    elif k == "cuffs":
        P(BB(-1, 1, 5, 6, 34, 35) | BB(-1, 1, 5, 6, 32, 33), "steel")
    elif k == "nosering":
        P(B(4, 5, 1, 2, 32, 33), "gold")
    elif k == "septum":
        P(B(4, 5, -1, 1, 31, 32), "steel")
    elif k == "browring":
        P(B(4, 6, 2, 3, 35, 36), "gold")
    elif k == "lipring":
        P(B(4, 5, 1, 2, 29, 30), "steel")
    elif k == "chain":                # nose to ear
        P(B(4, 5, 1, 2, 32, 33) | B(4, 5, 2, 4, 31, 32) | B(1, 4, 4, 5, 31, 32) | B(-1, 1, 5, 6, 31, 33), "gold")
    elif k == "spikes":               # through the brows, chin and ears
        P(BB(4, 6, 3, 4, 36, 37) | B(4, 6, -1, 1, 28, 29) | BB(-1, 0, 5, 7, 33, 34), "steel")
    elif k == "tusks":                # through the lower lip
        P(BB(4, 5, 1, 2, 29, 30) | BB(5, 6, 1, 2, 29, 32), "ivory")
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
        y0, y1 = (2, 3) if side == 0 else (-3, -2)
        put(m, B(3, 4, y0, y1, 33, 34), "umbra_black" if col == "dark" else "bark2" if col == "brown" else lit)
        if col in ("amber", "cyan", "red", "neon"):                 # an implant glows from lid to lid
            put(m, B(3, 4, min(y0, y0 + (1 if side else -1)), max(y1, y1 + (1 if side else -1)), 33, 34), lit)
    return mask(m)


def brow(st):
    """Brows stand a block proud of the face, so the eyes sit in their shade."""
    m = model()
    if st == "arched":
        put(m, BB(3, 5, 1, 3, 35, 36), "orange")
        put(m, BB(3, 5, 3, 4, 34, 35), "orange2")
    elif st == "heavy":
        put(m, BB(3, 5, 0, 4, 35, 36), "orange")
        put(m, BB(3, 5, 2, 4, 36, 37), "orange2")
    elif st == "stern":
        put(m, BB(3, 5, 0, 2, 35, 36), "orange")
        put(m, BB(3, 5, 2, 4, 36, 37), "orange")
        put(m, BB(3, 4, 2, 4, 35, 36), "orange2")
    elif st == "thin":
        put(m, BB(3, 4, 1, 4, 35, 36), "orange2")
    else:
        put(m, BB(3, 5, 1, 4, 35, 36), "orange")
        put(m, BB(3, 5, 3, 4, 35, 36), "orange2")
        if st == "slit":
            put(m, B(3, 5, 2, 3, 35, 36), 0)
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
    """Beards in slabs, in blocks: the lip is 31, the mouth 30, the chin 28."""
    m = model()
    out = ~skull(0.0, "slim")
    P = lambda s, c="orange": put(m, s, c)
    if st == "stubble":
        P(skull() & (X > 0) & (Z < 62) & (Z > 56) & ((X > 6) | (AY > 6)) & ((np.floor(X / 2) + np.floor(Y / 2) + np.floor(Z / 2)) % 2 == 0) & ~B(3, 4, -2, 2, 30, 31), "orange2")
        return mask(m)
    lip = B(4, 5, -3, 3, 31, 32)
    side = BB(0, 4, 4, 5, 29, 33) | BB(3, 5, 2, 4, 29, 32)            # cheek to jaw
    jaw = side | B(3, 5, -4, 4, 28, 30) | BB(0, 3, 3, 5, 28, 30)

    def slab(s, step=3, off=1):
        P(s)
        P(s & (np.floor(Y / 2 + off) % step == 0), "orange2")

    if st == "tash":
        P(lip)
        P(BB(4, 5, 2, 3, 30, 31), "orange2")
    elif st == "handlebar":           # waxed tips
        P(lip)
        P(BB(4, 5, 3, 5, 31, 32) | BB(4, 5, 4, 5, 32, 33))
        P(B(4, 5, -1, 1, 31, 32), "orange2")
    elif st == "goatee":
        P(lip & (AY < 4))
        P(BB(4, 5, 2, 3, 29, 32) | B(3, 5, -2, 2, 27, 29) | B(4, 5, -1, 1, 25, 27))
        P(B(4, 5, 0, 1, 25, 29), "orange2")
    elif st == "chops":
        P(BB(-1, 4, 4, 5, 29, 34) | BB(3, 5, 3, 4, 29, 32))
        P(BB(1, 2, 4, 5, 29, 34), "orange2")
    elif st == "soulpatch":
        P(B(4, 5, -1, 1, 28, 30))
    elif st in ("anchor", "circle"):
        P(lip & (AY < 4))
        P(B(4, 5, -2 if st == "circle" else -3, 2 if st == "circle" else 3, 28, 29) | B(4, 5, -1, 1, 29, 30))
        if st == "circle":
            P(BB(4, 5, 2, 3, 28, 32))
        else:
            P(B(4, 5, -1, 1, 26, 28), "orange2")
    else:
        slab(jaw)
        P(lip)
        P(B(4, 5, -1, 1, 31, 32), "orange2")
        if st != "short":
            slab(B(3, 5, -3, 3, 26, 28) | BB(1, 3, 3, 5, 27, 28))
        if st == "long":
            slab(B(4, 6, -3, 3, 23, 28))
            slab(B(4, 6, -2, 2, 19, 23))
            P(B(4, 6, -2, 2, 22, 23), "gold")
        elif st == "braided":         # three plaits with beads
            for y, z in ((-3, 22), (-1, 19), (2, 22)):
                w = 2 if y == -1 else 1
                P(B(4, 6, y, y + w, z, 27))
                P(B(4, 6, y, y + w, z + 1, 27) & (np.floor(Z / 2) % 2 == 0), "orange2")
                P(B(4, 6, y, y + w, z, z + 1), "gold")
        elif st == "wizard":          # to the belt
            for z0, z1, w in ((23, 28, 4), (18, 23, 3), (14, 18, 2), (12, 14, 1)):
                slab(B(4, 6, -w, w, z0, z1))
        elif st == "forked":
            P(BB(4, 6, 1, 3, 23, 27) | BB(4, 6, 2, 3, 20, 23))
            P(BB(4, 6, 1, 2, 23, 27), "orange2")
            P(BB(4, 6, 2, 3, 22, 23), "steel")
        P(B(3, 6, -2, 2, 30, 31), 0)                                 # the mouth
    m.g[skull(0.0, "slim") & B(3, 4, -2, 2, 30, 31)] = 0
    return crop(mask(m, True), True)


# ------------------------------------------------------ marks and extras


def mark(k):
    m = model()
    N, T = True, "umbra_black"
    rows, mats, nose_too, side = {       # from block 37 down; the eyes are the fifth row
        "scar": (["..R.....", "..R.....", "..R.....", "........", "........", "..R.....", "..RI....", "...R...."], {"R": "war_red2", "I": "ivory"}, False, False),
        "freckles": (["........"] * 5 + ["F.F..F.F", ".F....F."], {"F": "wood_warm"}, False, False),
        "warpaint": (["........", "........", "........", "RRRRRRRR", "R..RR..R", "........", "........", "........", ".R.RR.R."], {"R": "war_red"}, N, N),
        "stripes": (["...WW...", "...WW...", "........", "........", "...WW...", "WW....WW", "........", "WW....WW"], {"W": "white"}, N, N),
        "tattoo": (["TT......", "T.......", "T.......", "........", "........", "T.......", "TT......", ".T......", "TT......"], {"T": "corv_navy2"}, False, N),
        "circuit": (["......CC", "......C.", "........", "........", "........", "......CC", "......C.", ".....CC.", ".....C.."], {"C": "cyan_dim"}, False, False),
        "plate": ([], {}, False, False),
        "claw": (["....R.RR", "...R.RR.", "...R.R..", "........", "........", "R.R.....", "R.R.....", ".R......"], {"R": "war_red2"}, False, False),
        "kohl": (["........", "........", "........", "K......K", "K......K", "KKK..KKK", ".K....K."], {"K": T}, False, False),
        "skull": (["IIIIIIII", "IIIIIIII", "KKKIIKKK", "KKKIIKKK", "K..II..K", "KKKKKKKK", "IIIIIIII", "KIKIKIKI", "IKIKIKIK", ".IIIIII."], {"I": "ivory", "K": T}, N, False),
        "cross": (["........"] * 5 + ["......R.", ".R.R....", "..R.....", ".R.R...."], {"R": "war_red2"}, False, False),
        "burn": (["RB......", "BR......", "B.......", "R.......", "B.......", "BRB.....", "RBB.....", "BR......", ".B......"], {"B": "fabric_rust", "R": "war_red2"}, False, N),
        "tribal": (["K..KK..K", "KK.KK.KK", "K......K", "........", "K......K", "KK....KK", ".K....K.", "K......K", "..K..K.."], {"K": T}, False, False),
        "barcode": (["........"] * 5 + ["K.KK....", "K.KK...."], {"K": T}, False, False),
        "star": (["........"] * 5 + [".G......", "GGG.....", ".G......"], {"G": "gold"}, False, False),
        "web": (["K.K.....", ".K......", "K.......", "........", "K.......", "KKK.....", "K.K.....", ".K......", "K......."], {"K": T}, False, N),
        "halfred": (["....RRRR"] * 4 + ["....R..R"] + ["....RRRR"] * 5, {"R": "war_red"}, N, N),
        "tears": (["........"] * 5 + [".T....T.", "........", ".T....T."], {"T": "corv_navy2"}, False, False),
        "visorband": (["........", "........", "........", "WWWWWWWW", "W..WW..W", "KKKKKKKK"], {"W": "ivory", "K": T}, N, N),
        "runes": (["...TT...", ".T.TT.T.", "...TT...", "........", "........", "T......T", ".T....T.", "T......T"], {"T": "teal_glow_dim"}, False, False),
    }[k]
    art(m, rows, mats, nose_too=nose_too, side=side)
    if k == "plate":                  # a machine jaw
        put(m, B(-1, 4, 1, 5, 28, 32) & (skull(1.0, "round") | skull()) | B(3, 5, 1, 4, 28, 31), "steel")
        put(m, B(-1, 5, 1, 5, 29, 30), "gunmetal", True)
        put(m, B(-2, 0, 4, 5, 30, 37), "steel2")
        put(m, B(0, 1, 4, 5, 30, 31), "brass")
        put(m, B(3, 4, 3, 4, 31, 32), "lamp_red_dim")
    m.g[BB(3, 4, 1, 3, 33, 34)] = 0   # the eyes themselves always show
    return mask(m)


def extra(k):
    m = model()
    P = lambda s, c: put(m, s, c)
    if k == "glasses":                # wire frames
        P(BB(4, 6, 0, 5, 32, 36) & (X > 10) & ~BB(4, 6, 1, 4, 33, 35), "gold")
        P(BB(5, 6, 0, 1, 32, 34), 0)
        P(BB(0, 5, 4, 5, 34, 35), "gold")
    elif k == "shades":               # swept, one red glint
        P(BB(4, 6, 0, 5, 33, 35) & ~BB(4, 6, 0, 1, 33, 34), "umbra_black")
        P(BB(0, 4, 4, 5, 34, 35), "gunmetal")
        P(BB(5, 6, 3, 4, 34, 35), "red_glow_dim")
    elif k == "patch":                # leather, a strap across the brow
        P(B(4, 5, 1, 4, 32, 35), "umbra_black")
        P(B(4, 5, 3, 4, 35, 36) | B(4, 5, -1, 3, 35, 36) | B(4, 5, -4, -1, 36, 37), "wood_warm2")
        P(B(-4, 4, 4, 5, 34, 35) | B(-4, 4, -5, -4, 36, 37) | B(-5, -4, -4, 4, 35, 36), "wood_warm2")
    elif k == "optic":                # a wraparound visor
        P(B(4, 5, -4, 4, 32, 35) | BB(0, 4, 4, 5, 32, 35), "gunmetal")
        P(BB(4, 5, 0, 4, 33, 35) | BB(1, 4, 4, 5, 33, 35), "cyan_dim")
        P(BB(-1, 1, 4, 6, 32, 36), "gunmetal2")
        P(BB(-1, 0, 5, 6, 33, 34), "lamp_red_dim")
    elif k == "headset":
        P(BB(-2, 2, 4, 6, 31, 35), "gunmetal2")
        P(BB(-1, 1, 5, 6, 32, 34), "orange")
        P(BB(-1, 1, 5, 6, 35, 39) | B(-1, 1, -5, 5, 39, 40), "gunmetal")
        P(B(2, 5, -5, -4, 30, 31) | B(5, 6, -5, -2, 30, 31), "gunmetal")
        P(B(5, 6, -2, -1, 30, 31), "umbra_black")
    elif k == "respirator":
        P(B(3, 5, -4, 4, 28, 32) | BB(1, 3, 4, 5, 29, 32), "gunmetal")
        P(B(5, 6, -2, 2, 28, 32), "gunmetal2")
        P(B(5, 6, -1, 1, 29, 31), "umbra_black")
        P(BB(4, 7, 2, 4, 28, 30), "steel2")
        P(BB(6, 7, 2, 4, 28, 30), "orange")
        P(B(5, 6, 0, 1, 31, 32), "lamp_green_dim")
        P(BB(-4, 1, 4, 5, 30, 31) | B(-5, -4, -4, 4, 30, 31), "umbra_black")
    elif k == "monocle":
        P(B(5, 6, 0, 5, 32, 36) & ~B(5, 6, 1, 4, 33, 35), "gold")
        P(B(4, 5, 4, 5, 28, 32) & (np.floor(Z / 2) % 2 == 0), "gold")
    elif k == "goggles":              # pushed up on the brow
        P(skull(2.6) & (Z > 72) & (Z < 74) & ~skull(), "wood_warm2")
        P(BB(4, 6, 0, 4, 36, 39) & ~BB(4, 6, 0, 1, 38, 39), "brass")
        P(BB(5, 6, 1, 3, 37, 38), "cyan_dim")
        P(B(4, 6, -1, 1, 36, 38), "gunmetal")
    elif k == "scarf":                # pulled up over the nose
        s = (B(3, 5, -4, 4, 27, 32) | BB(-4, 4, 4, 5, 27, 32) | B(-5, -4, -4, 4, 27, 32) | B(4, 6, -2, 2, 31, 33))
        P(s, "orange")
        P(s & (np.floor(Z / 2 + np.floor(AY / 6)) % 3 == 0), "orange2")
        P(B(-6, -5, 0, 2, 22, 29), "orange2")
        P(B(-7, -6, 0, 2, 22, 25), "orange")
    elif k == "lens":                 # a targeting eye on a rail
        P(B(4, 7, 1, 4, 32, 35), "gunmetal")
        P(B(6, 7, 1, 4, 32, 35), "brass")
        P(B(6, 7, 2, 3, 33, 34), "red_glow_dim")
        P(B(0, 4, 4, 5, 34, 35), "gunmetal2")
        P(B(-2, 0, 4, 6, 32, 36), "gunmetal")
        P(B(-1, 0, 5, 6, 34, 35), "lamp_red_dim")
        P(B(-2, -1, 4, 5, 36, 41), "steel2")
    return crop(mask(m))


# ------------------------------------------------- what armour adds to a head
# Each set brings its own frame for a bare head: a raised neck guard, cheek or
# jaw plates and ear pieces ("gear"), and a band over the brow ("band", left
# off under a hat and over tall hair). Colours come from suits.py SETS.

GEAR = {                          # set: (neck, cheeks or jaw, ears, band)
    "dockhand": ("low", "strap", "muffs", "lamp"), "scav": ("low", "wrap", "", "goggles"), "wisp": ("ring", "mic", "disc", "visor"),
    "courier": ("ring", "mic", "disc", "circlet"), "shade": ("low", "mask", "", "wrap"), "kestrel": ("ring", "cheek", "fin", "beak"),
    "imp": ("low", "grin", "", "horns"), "stag": ("low", "cheek", "", "antlers"),
    "brace": ("ring", "cheek", "muffs", "visor"), "scrapmail": ("ring", "grille", "", "rivets"), "marine": ("ring", "cheek", "disc", "crest"),
    "warden": ("ring", "strap", "disc", "visor"), "talon": ("ring", "teeth", "stud", "bone"), "vector": ("ring", "mic", "fin", "circlet"),
    "ram": ("ring", "cheek", "curl", "rivets"), "oni": ("ring", "fangs", "", "horns"),
    "bulwark": ("high", "cheek", "muffs", "rivets"), "slagplate": ("high", "grille", "", "crest"), "bastion": ("high", "breather", "muffs", "crest"),
    "aegis": ("high", "cheek", "wing", "crest"), "colossus": ("high", "breather", "muffs", "lamp"), "carapace": ("high", "fangs", "stud", "horns"),
    "bull": ("high", "ring", "", "horns"), "dread": ("high", "teeth", "", "crown"),
}


def _set(key):
    import suits                  # it draws on figure.py too; only needed here
    return suits.SETS[key]


def gear(key):
    d = _set(key)
    main, main2, trim, glow, cloth = d["main"], d["main2"], d["trim"], d["glow"], d["cloth"]
    main2 = "gunmetal2" if main2 == "dark" else main2
    kneck, jaw, ear_, _ = GEAR[key]
    m = model()
    P = lambda s, c: put(m, s, c)
    # the neck guard: open at the throat, higher behind
    hi = {"low": 28, "ring": 29, "high": 30}[kneck]
    r = (B(-6, 5, -5, 5, 26, hi)) & ~BB(4, 5, 4, 5, 26, hi) & ~BB(-6, -5, 4, 5, 26, hi) & ~B(-4, 4, -4, 4, 26, hi)
    r &= (X < 2) | (Z < 54)
    P(r, cloth if kneck == "low" else main)
    P(r & (((X < 2) & (Z > hi * 2 - 2)) | ((X > 2) & (Z > 52))), trim)
    if jaw in ("cheek", "teeth", "fangs"):
        P(BB(1, 4, 4, 5, 29, 33) | BB(3, 5, 4, 5, 29, 32), main if jaw == "cheek" else main2)
        P(BB(1, 4, 4, 5, 29, 30), trim)
    if jaw == "teeth":            # a bone jaw over the mouth
        bone, gap = ("ivory2", "ivory") if key != "dread" else ("steel2", "steel")
        P(B(3, 5, -4, 4, 28, 32), bone)
        P(B(4, 5, -3, 3, 30, 31), "dark" if key != "dread" else glow)
        P(B(4, 5, -4, 4, 29, 32) & (np.floor(Y / 2) % 2 == 0), gap)
    elif jaw == "fangs":          # a lacquered half mask with tusks
        P(B(3, 5, -4, 4, 28, 32), "war_red" if key == "oni" else main)
        P(B(4, 5, -3, 3, 30, 31), "umbra_black")
        P(BB(5, 6, 1, 2, 29, 32) | BB(4, 5, 1, 2, 29, 31), "ivory")
        P(B(4, 5, -4, 4, 28, 29), trim)
    elif jaw == "grin":           # a dark half mask, a glowing grin
        P(B(3, 5, -4, 4, 28, 32) | BB(1, 3, 4, 5, 29, 32), main)
        P(B(4, 5, -2, 2, 29, 30) | BB(4, 5, 2, 3, 30, 31), glow)
    elif jaw == "mask":           # a cloth half mask
        P(B(3, 5, -4, 4, 28, 33) | BB(-3, 4, 4, 5, 29, 32), main2)
        P(B(4, 5, -4, 4, 32, 33) | BB(-3, 4, 4, 5, 31, 32), main)
        P(B(4, 5, -1, 1, 29, 30), trim)
    elif jaw == "wrap":           # a red scarf round the chin
        P(B(3, 5, -4, 4, 27, 30) | BB(-4, 4, 4, 5, 27, 30) | B(-5, -4, -4, 4, 27, 30), "war_red2")
        P(B(3, 5, -4, 4, 28, 29) | BB(-4, 4, 4, 5, 28, 29), "war_red")
        P(B(-7, -5, 0, 2, 22, 29), "war_red2")
    elif jaw == "grille":         # riveted bars
        P(B(3, 5, -4, 4, 28, 32) | BB(1, 4, 4, 5, 28, 33), main2)
        P(BB(4, 5, 0, 1, 29, 31) | BB(4, 5, 2, 3, 29, 31), "dark" if glow != "ember" else glow)
        P(B(4, 5, -4, 4, 31, 32), trim)
    elif jaw == "breather":
        P(B(3, 5, -3, 3, 28, 32) | BB(1, 4, 4, 5, 29, 32), main2)
        P(B(5, 6, -1, 1, 28, 31), "gunmetal")
        P(BB(4, 6, 2, 4, 28, 30), "steel2")
        P(B(5, 6, -1, 1, 29, 30), glow)
        P(B(4, 5, -3, 3, 31, 32), trim)
    elif jaw == "ring":           # the bull's nose ring over iron cheeks
        P(BB(1, 4, 4, 5, 28, 34) | BB(3, 5, 3, 5, 28, 31), main2)
        P(BB(1, 4, 4, 5, 28, 29), trim)
        P(B(5, 6, -2, 2, 30, 33) & ~B(5, 6, -1, 1, 31, 33), "gold")
    elif jaw == "strap":
        P(BB(0, 1, 4, 5, 28, 32) | BB(1, 3, 4, 5, 28, 29), "dark" if key == "dockhand" else main2)
    elif jaw == "mic":
        P(B(1, 5, -5, -4, 31, 32), main2)
        P(B(4, 5, -5, -3, 30, 32), "gunmetal2")
        P(B(5, 6, -4, -3, 30, 31), glow)
    if ear_ == "muffs":
        P(BB(-2, 2, 5, 6, 31, 36), main2)
        P(BB(-1, 1, 6, 7, 32, 35), main)
        P(BB(-1, 1, 6, 7, 33, 34), glow)
    elif ear_ == "disc":
        P(BB(-2, 1, 5, 6, 31, 36), main if key != "marine" else main2)
        P(BB(-1, 0, 5, 6, 32, 35), trim if key != "marine" else glow)
    elif ear_ == "stud":
        P(BB(-1, 1, 5, 6, 32, 35), main)
        P(BB(-1, 1, 6, 7, 34, 35), trim)
    elif ear_ == "fin":
        P(BB(-2, 1, 5, 6, 32, 35), main2)
        P(BB(-4, -1, 5, 6, 35, 37) | BB(-6, -4, 5, 6, 36, 38), trim)
    elif ear_ == "wing":
        P(BB(-2, 1, 5, 6, 32, 35), main)
        P(BB(-3, 0, 5, 6, 35, 40) | BB(-4, -2, 5, 6, 38, 42), trim)
    elif ear_ == "curl":          # small ram's horns
        P(BB(-3, 1, 5, 7, 35, 37) | BB(-4, -2, 5, 7, 32, 36) | BB(-3, 1, 5, 7, 31, 33) | BB(0, 2, 5, 7, 32, 34), "ivory2")
        P(BB(0, 2, 5, 7, 33, 34) | BB(-4, -2, 5, 7, 34, 35), "fabric_oat2")
    return crop(mask(m, True), True)


def band(key):
    d = _set(key)
    main, main2, trim, glow = d["main"], d["main2"], d["trim"], d["glow"]
    main2 = "gunmetal2" if main2 == "dark" else main2
    k = GEAR[key][3]
    m = model()
    P = lambda s, c: put(m, s, c)
    ring = lambda z0, z1: (B(-5, 5, -5, 5, z0, z1) & ~B(-4, 4, -4, 4, z0, z1) & ~BB(-5, -4, 4, 5, z0, z1) & ~BB(4, 5, 4, 5, z0, z1))
    if k == "crest":
        P(ring(36, 37), main)
        P(ring(36, 37) & (X > 8), trim)
        P(B(4, 6, -1, 1, 36, 39 + (key == "aegis")), trim)
    elif k == "rivets":
        P(ring(36, 38), main if key != "ram" else main2)
        P(ring(36, 37) & ((np.floor(Y / 2) % 3 == 0) | (AY > 8) & (np.floor(X / 2) % 3 == 0)), trim)
        P(B(4, 6, -1, 1, 35, 38), trim)
    elif k == "circlet":
        P(ring(36, 37), trim)
        P(B(4, 6, -1, 1, 36, 38), trim)
        P(B(5, 6, -1, 1, 37, 38), glow)
    elif k == "visor":            # pushed up on the brow
        P(ring(36, 37), trim)
        P(B(4, 6, -4, 4, 37, 40), main)
        P(B(5, 6, -3, 3, 38, 39), glow)
        P(BB(-1, 4, 4, 5, 37, 38), main2)
    elif k == "lamp":
        P(ring(36, 37), main2)
        P(B(4, 6, -2, 2, 36, 39), "gunmetal")
        P(B(5, 6, -1, 1, 37, 38), glow)
    elif k == "goggles":
        P(ring(36, 37), "wood_warm2")
        P(BB(4, 6, 0, 4, 36, 39) & ~BB(4, 6, 0, 1, 38, 39), "brass")
        P(BB(5, 6, 1, 3, 37, 38), glow)
    elif k == "wrap":
        P(ring(36, 38), main)
        P(ring(36, 37), trim)
        P(B(-7, -5, 0, 1, 31, 37) | B(-6, -5, -2, 0, 33, 37), main)
    elif k == "beak":
        P(ring(36, 37), main)
        P(B(4, 6, -2, 2, 36, 38) | B(6, 7, -1, 1, 36, 37), trim)
    elif k == "bone":
        P(ring(36, 37) & (X > -4), "ivory2")
        P(B(4, 6, -1, 1, 36, 38), "ivory")
    elif k == "horns":
        P(ring(36, 37), main if key != "oni" else trim)
        big = key == "bull"
        c0, c1 = {"imp": ("rust", "ivory"), "oni": ("gold", "ivory")}.get(key, ("ivory2", "ivory"))
        if big:
            P(BB(-1, 1, 5, 8, 36, 38) | BB(0, 2, 8, 9, 37, 41), c0)
            P(BB(1, 2, 8, 9, 40, 42), c1)
        else:
            P(BB(4, 6, 2, 3, 36, 39) | BB(4, 5, 2, 4, 37, 39), c0)
            P(BB(5, 6, 3, 4, 39, 42 if key != "carapace" else 43), c1)
    elif k == "antlers":
        P(ring(36, 37), "wood_warm2")
        P(BB(0, 1, 5, 6, 36, 40) | BB(0, 1, 6, 7, 39, 43) | BB(1, 3, 6, 7, 41, 42), "wood_warm")
        P(BB(0, 1, 6, 7, 43, 45) | BB(2, 3, 6, 7, 42, 44), "ivory")
    elif k == "crown":
        P(ring(36, 38), main)
        P(ring(36, 37), glow)
        for y in (0, 3):
            P(BB(4, 5, y, y + 1, 38, 41 + (y == 0)), "dark")
            P(BB(4, 5, y, y + 1, 40 + (y == 0), 41 + (y == 0)), glow)
        P(BB(-1, 1, 4, 5, 38, 42), "dark")
        P(BB(-1, 1, 4, 5, 41, 42), glow)
    m.g[(m.g == 0) & (person() | (skull(1.6) & (Z > 74)))] = MASK
    return crop(m)



# ------------------------------------------------------------------- hats


def crown(g, z0, power=2.6, top=None):
    s = skull(g, "round", power) & (Z > z0)
    return s if top is None else s & (Z < top)


def _seams(m, sel, n=6):
    """Panel seams meeting at the top."""
    a = (np.arctan2(Y, X) / (2 * np.pi) * n + 0.5) % 1.0
    rr = np.hypot(X, Y)
    put(m, sel & (np.minimum(a, 1 - a) * 2 * np.pi * rr / n < 0.75) & (rr > 1.5), "orange2")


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
                          ("mark", MARKS, mark), ("extra", EXTRAS, extra), ("skin", HEADS, skin), ("lid", LIDS, lid), ("nose", NOSES, nose_part),
                          ("mouth", MOUTHS, mouth), ("ear", EARS, ear), ("detail", SKINS, skin_detail), ("paint", PAINTS, paint), ("jewel", JEWELS, jewel), ("eyer", EYES, eye_right), ("gear", GEAR, gear), ("band", GEAR, band), ("helmet", HATS, hat)):
    for _k in _keys:
        MODELS["vx_chr_%s_%s" % (_name, _k)] = (lambda fn=_fn, k=_k: blocks(fn(k), need=2 if fn is hair else 3, tidy=fn is hair))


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
