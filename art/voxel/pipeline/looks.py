"""Galaxy at Large: LOOKS kit, everything the character creator
(godot/src/stations/creator.gd) changes about you: faces, eyes, brows,
hair, beards, face marks and accessories, hats, clothes and trousers.

Run from the repo root:
    python3 art/voxel/pipeline/looks.py [names...] [--fast]

Layers on the body, like suits.py: same pivot (feet at z = 0, facing +x),
built at twice the body's voxel resolution (manifest "fine": 0.5), so a
face has room for a nose, brows and a beard. "orange" / "orange2" is the
layer's own colour slot: skin on heads, hair colour on hair, brows and
beards, the clothes colour on clothes, trousers and hats.

MASK: a layer drawn over the body also carries the part of the body it
wraps as an invisible stand-in (material id 239; the voxel shader stops a
ray there and draws nothing). So hair falling down your back is hidden by
your face when you face the camera, whichever way you turn.

Fine-scale landmarks (x forward, y left, z up, centred): head x -4..4,
y -4..4, z 28..38; torso x -4..4, y -6..6, z 14..28; arms y +-6..8.
Every head shares the skull above z 32, so any hair fits any face.

vx_chr_head_<shape>      HEADS
vx_chr_eyes_<colour>     the irises (EYES)
vx_chr_brow_<style>      BROWS
vx_chr_hair_<style>      HAIR
vx_chr_beard_<style>     BEARDS
vx_chr_mark_<key>        MARKS: scars, paint, tattoos, implants
vx_chr_extra_<key>       EXTRAS: glasses, a patch, a headset ...
vx_chr_helmet_<hat>      HATS (they sit in the helmet slot)
vx_chr_torso_<key>       CLOTHES over the torso
vx_chr_sleeves_<pose>    the arms again, a half voxel thicker, for clothes
                         with sleeves (every arm pose)
vx_chr_legs_<key>_<pose> TROUSERS
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import characters as C  # noqa: E402
import kit_rough as KR  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
MASK = 239                       # kept in step with voxel.gdshader MASK
SX, SY, SZ = S.SX, S.SY, S.SZ
sym, seg, rbox = S.sym, S.seg, S.rbox

HEADS = ("round", "square", "long", "slim", "broad", "rugged")
EYES = {"brown": "wood_warm2", "hazel": "ochre2", "green": "atlas_green", "blue": "blue", "grey": "steel2", "violet": "umbra_violet",
        "amber": "lamp_amber", "cyan": "cyan", "red": "red_glow"}
BROWS = ("straight", "arched", "heavy", "stern")
HAIR = ("buzz", "crop", "mohawk", "long", "bun", "braids", "fade", "slick", "side", "spikes", "curls", "afro", "bob", "pony",
        "dreads", "topknot", "undercut")
BEARDS = ("stubble", "tash", "goatee", "chops", "short", "full", "long")
MARKS = ("scar", "freckles", "warpaint", "stripes", "tattoo", "circuit", "plate")
EXTRAS = ("glasses", "shades", "patch", "optic", "headset", "respirator")
HATS = ("cap", "beanie", "bandana", "stetson")
CLOTHES = ("jacket", "coat", "hoodie", "bomber", "puffer", "flannel", "overalls", "blazer", "racer", "poncho")
TROUSERS = ("jeans", "cargos", "track", "slacks")


def _model():
    return S._model()


def _grid(m):
    return S._grid(m)


def _seed(n):
    return S._seed(n)


# ------------------------------------------------------------------ masks


def _skull(m, mat, jaw="round"):
    """The head's bare volume: a shared skull over a jaw of its own."""
    rbox(m, -4, -4, 32, 4, 4, 38, mat)
    if jaw == "square":
        m.box(-4, -4, 28, 4, 4, 32, mat)
    elif jaw == "long":
        m.box(-3, -4, 30, 4, 4, 32, mat)
        m.box(-3, -3, 28, 4, 3, 30, mat)
    elif jaw == "slim":
        m.box(-3, -3, 30, 4, 3, 32, mat)
        m.box(-2, -2, 28, 4, 2, 30, mat)
    elif jaw == "broad":
        m.box(-4, -4, 29, 4, 4, 32, mat)
        m.box(-3, -3, 28, 4, 3, 29, mat)
        sym(m, -2, 4, 29, 3, 5, 32, mat)
    elif jaw == "rugged":
        m.box(-4, -4, 29, 4, 4, 32, mat)
        m.box(-3, -3, 28, 5, 3, 30, mat)
    else:
        m.box(-4, -4, 30, 4, 4, 32, mat)
        m.box(-3, -3, 28, 4, 3, 30, mat)
    m.box(-2, -2, 26, 2, 2, 28, mat)                                # neck


def _mask(m, head=True, torso=False):
    """Fill the empty cells the body takes up with the invisible stand-in."""
    t = _model()
    if head:
        _skull(t, "orange")
    if torso:
        t.box(-4, -6, 14, 4, 6, 26, "orange")
    m.g[(t.g != 0) & (m.g == 0)] = MASK
    return m


def _face(m, y0, y1, z0, z1, mat):
    """Paint cells of the face's front surface (x 3..4)."""
    m.box(3, y0, z0, 4, y1, z1, mat)


def _face2(m, y0, y1, z0, z1, mat):
    _face(m, y0, y1, z0, z1, mat)
    _face(m, -y1, -y0, z0, z1, mat)


# ------------------------------------------------------------------ faces


def head(shape):
    m = _model()
    _skull(m, "orange", shape)
    # sockets: the white on the outside, a dark iris (the eyes layer
    # recolours it) on the inside
    _face2(m, 2, 3, 33, 35, "white")
    _face2(m, 1, 2, 33, 35, "dark")
    m.box(4, -1, 32, 5, 1, 34, "orange")                            # nose
    m.box(4, -1, 32, 5, 1, 33, "orange2")
    _face(m, -1, 1, 30, 31, "orange2")                              # mouth
    sym(m, -1, 4, 32, 1, 5, 35, "orange2")                          # ears
    if shape == "rugged":
        m.box(4, -3, 35, 5, 3, 36, "orange")                        # brow ridge
        m.box(4, -2, 28, 5, 2, 30, "orange")
    elif shape == "square":
        _face(m, -2, 2, 30, 31, "orange2")
    elif shape == "slim":
        sym(m, 3, 3, 31, 4, 4, 32, "orange2")                       # cheekbones
    elif shape == "long":
        m.box(4, -1, 28, 5, 1, 29, "orange")                        # chin
    elif shape == "broad":
        m.box(4, -1, 32, 5, 1, 33, "orange")
        sym(m, 4, 1, 32, 5, 2, 33, "orange")                        # wide nose
    # a shade under the jaw
    m.box(-3, -3, 27, 3, 3, 28, "orange2", only_solid=True)
    return m


def eyes(col):
    m = _model()
    _face2(m, 1, 2, 33, 35, EYES[col])
    return _mask(m)


def brow(style):
    m = _model()
    if style == "arched":
        _face2(m, 1, 2, 35, 36, "orange2")
        _face2(m, 2, 3, 36, 37, "orange2")
    elif style == "heavy":
        sym(m, 4, 1, 35, 5, 4, 36, "orange")
        _face2(m, 1, 4, 35, 36, "orange2")
    elif style == "stern":
        _face(m, -1, 1, 35, 36, "orange2")
        _face2(m, 1, 2, 35, 36, "orange2")
        _face2(m, 2, 4, 36, 37, "orange2")
    else:
        _face2(m, 1, 3, 35, 36, "orange2")
    return _mask(m)


# ------------------------------------------------------------------- hair


def _cap(m, z0=36, back=32, side=34, top=39):
    """The usual base: a shell over the skull, down the back and sides."""
    rbox(m, -5, -5, z0, 4, 5, top, "orange")
    m.box(-5, -4, back, -4, 4, z0 + 1, "orange")
    sym(m, -4, 4, side, 0, 5, z0 + 1, "orange")


def _tufts(m, seed, n, zmin=37, h=1):
    """Loose locks proud of the top."""
    rnd = np.random.RandomState(seed)
    top = m.heights()
    ii, jj = np.nonzero(top > zmin)
    for t in rnd.permutation(len(ii))[:n]:
        i, j = ii[t], jj[t]
        k = top[i, j]
        for q in range(h):
            if k + q < m.sz:
                m.g[i, j, k + q] = M["orange"]


def _strands(m, seed, k=3):
    """Combed streaks: every few rows across the head a shade darker."""
    X, Y, Z = _grid(m)
    rnd = np.random.RandomState(seed)
    row = rnd.permutation(SY)
    sel = (m.g == M["orange"]) & (row[np.floor(Y + SY / 2).astype(int)] % k == 0)
    m.g[sel] = M["orange2"]


def hair(st):
    m = _model()
    sd = _seed(st)
    X, Y, Z = _grid(m)
    if st == "buzz":
        rbox(m, -5, -4, 37, 3, 4, 39, "orange2")
        m.box(-5, -4, 33, -4, 4, 38, "orange2")
        sym(m, -4, 4, 35, 1, 5, 37, "orange2")
        dots = (m.g == M["orange2"]) & ((np.floor(X) + np.floor(Y) + np.floor(Z)) % 3 == 0)
        m.g[dots] = M["orange"]
        return _mask(m)
    if st == "crop":
        _cap(m, top=40)
        m.box(3, -4, 37, 5, 4, 39, "orange")                        # fringe
        m.box(4, -3, 36, 5, 0, 37, "orange")
        _tufts(m, sd, 16)
    elif st == "mohawk":
        sym(m, -4, 4, 35, 0, 5, 37, "orange2")
        m.box(-5, -1, 32, -4, 1, 38, "orange")
        for x in range(-5, 5):
            zt = 43 - abs(x) * 0.5 + (x % 2)
            m.box(x, -1, 37, x + 1, 1, zt, "orange")
    elif st == "long":
        _cap(m, top=40)
        m.box(-6, -5, 20, -4, 5, 38, "orange")
        sym(m, -4, 4, 24, 0, 6, 37, "orange")
        m.box(3, 1, 36, 5, 5, 39, "orange")                         # parted fringe
        m.box(3, -5, 36, 5, -1, 39, "orange")
    elif st == "bun":
        _cap(m)
        m.box(3, -4, 37, 4, 4, 39, "orange")
        m.ellipsoid((-6.0, 0.0, 38.5), (2.6, 2.6, 2.6), "orange")
        m.box(-5, -1, 37, -4, 1, 40, "steel2")                      # the tie
    elif st == "braids":
        _cap(m, top=40)
        m.box(3, -4, 37, 5, 4, 39, "orange")
        for z in range(18, 37):
            w = 2 if z % 3 else 1
            sym(m, -4, 4, z, -4 + w + 1, 4 + w, z + 1, "orange" if z % 3 else "orange2")
        sym(m, -4, 4, 18, -2, 6, 19, "gold")
    elif st == "fade":
        rbox(m, -4, -4, 37, 4, 4, 41, "orange")
        m.box(4, -3, 37, 5, 3, 40, "orange")
        m.box(-5, -4, 34, -4, 4, 38, "orange2")
        sym(m, -4, 4, 35, 1, 5, 37, "orange2")
    elif st == "slick":
        _cap(m, back=30, top=39)
        m.box(-6, -4, 30, -5, 4, 37, "orange")
        m.box(3, -4, 38, 5, 4, 40, "orange")                        # swept up front
        m.box(1, -4, 39, 3, 4, 40, "orange")
    elif st == "side":
        _cap(m, top=39)
        m.box(-4, -5, 38, 5, 2, 41, "orange")                       # swept to one side
        m.box(3, -5, 35, 5, -1, 39, "orange")
        m.box(-4, 3, 38, 4, 5, 39, "orange2")
    elif st == "spikes":
        _cap(m, top=39)
        for (x, y) in ((3, -3), (3, 0), (3, 3), (0, -4), (0, -1), (0, 2), (-3, -3), (-3, 0), (-3, 3)):
            seg(m, (x, y, 38.0), (x * 1.5 + 1.0, y * 1.35, 42.5), 0.95, "orange")
    elif st == "curls":
        rnd = np.random.RandomState(sd)
        _cap(m, back=30, side=32)
        for _ in range(46):
            a, b = rnd.uniform(0, 6.28), rnd.uniform(0.0, 1.35)
            c = (np.cos(a) * np.cos(b) * 5.0 - 0.6, np.sin(a) * np.cos(b) * 5.0, 35.5 + np.sin(b) * 4.6)
            if c[0] > 2.5 and c[2] < 37.5:
                continue
            m.ellipsoid(c, (1.4, 1.4, 1.4), "orange" if rnd.rand() < 0.7 else "orange2")
    elif st == "afro":
        m.ellipsoid((-0.8, 0.0, 38.0), (7.2, 7.8, 7.0), "orange")
        m.g[(X > 2.6) & (Z < 37.0) & (np.abs(Y) < 6.0)] = 0
        m.g[(Z < 31.0)] = 0
        rnd = np.random.RandomState(sd)
        sel = (m.g != 0) & (rnd.rand(*m.g.shape) < 0.3)
        m.g[sel] = M["orange2"]
        return _mask(m)
    elif st == "bob":
        _cap(m, top=40)
        m.box(-6, -5, 28, -4, 5, 38, "orange")
        sym(m, -5, 4, 28, 2, 6, 38, "orange")
        m.box(3, -5, 36, 5, 5, 39, "orange")                        # straight fringe
    elif st == "pony":
        _cap(m)
        m.box(3, -4, 37, 4, 4, 39, "orange")
        m.box(-6, -1, 36, -5, 1, 38, "steel2")
        for z in range(20, 38):
            x = -8.0 + (z < 24) * 1.0
            m.box(x, -1.5 if z > 22 else -1, z, x + 2, 1.5 if z > 22 else 1, z + 1, "orange")
    elif st == "dreads":
        _cap(m, top=40)
        rnd = np.random.RandomState(sd)
        for y in range(-5, 5, 2):
            zb = int(rnd.randint(21, 26))
            m.box(-6, y, zb, -4, y + 1.0, 38, "orange")
            m.box(-6, y, zb + 2, -4, y + 1.0, zb + 3, "gold2")
        for x in range(-3, 1, 2):
            sym(m, x, 4, int(rnd.randint(24, 29)), x + 1, 6, 38, "orange")
        _tufts(m, sd, 14)
        return _mask(m)
    elif st == "topknot":
        sym(m, -4, 4, 34, 1, 5, 37, "orange2")
        m.box(-5, -4, 33, -4, 4, 38, "orange2")
        rbox(m, -4, -4, 37, 4, 4, 39, "orange")
        m.box(-2, -1, 39, 0, 1, 40, "steel2")
        m.ellipsoid((-1.0, 0.0, 41.6), (2.2, 2.2, 2.2), "orange")
    elif st == "undercut":
        sym(m, -4, 4, 35, 1, 5, 37, "orange2")
        m.box(-5, -4, 33, -4, 4, 37, "orange2")
        rbox(m, -5, -4, 37, 4, 4, 41, "orange")
        m.box(3, -4, 35, 5, 0, 41, "orange")                        # long fringe over one eye
        m.box(2, -6, 33, 5, -4, 39, "orange")
    _strands(m, sd)
    return _mask(m)


# ----------------------------------------------------------------- beards


def beard(st):
    m = _model()
    if st == "stubble":
        X, Y, Z = _grid(m)
        _skull(m, "orange2")
        keep = (Z < 32.0) & (Z >= 28.0) & (X > -1.0) & ((np.floor(X) + np.floor(Y) * 2 + np.floor(Z)) % 2 == 0)
        keep &= ~((np.abs(Y) < 1.0) & (Z > 30.0) & (Z < 31.0))
        m.g[~keep] = 0
    elif st == "tash":
        m.box(4, -2, 31, 5, 2, 32, "orange")
        sym(m, 4, 2, 30, 5, 3, 32, "orange")
    elif st == "goatee":
        m.box(4, -2, 31, 5, 2, 32, "orange")
        sym(m, 4, 1, 29, 5, 2, 32, "orange")
        m.box(4, -1, 26, 5, 1, 30, "orange")
        m.box(4, -2, 28, 5, 2, 30, "orange")
    elif st == "chops":
        sym(m, -1, 4, 29, 3, 5, 35, "orange")
        sym(m, 2, 3, 29, 5, 5, 32, "orange")
    else:
        lo = {"short": 28, "full": 26, "long": 26}[st]
        sym(m, -1, 4, 30, 3, 5, 34, "orange")                       # sideburns
        sym(m, -1, 3, 28, 4, 5, 31, "orange")
        m.box(4, -4, lo, 5, 4, 32, "orange")
        m.box(3, -4, lo, 4, 4, 28, "orange")
        if st != "short":
            m.box(4, -3, 26, 6, 3, 31, "orange")
            m.box(1, -4, 26, 4, 4, 28, "orange")
        if st == "long":
            for z in range(18, 26):
                w = 1 + (z - 18) * 0.3
                m.box(4, -w, z, 6, w, z + 1, "orange")
            m.box(4, -1, 20, 6, 1, 21, "gold2")
        m.box(4, -1, 30, 6, 1, 31, 0)                               # the mouth
        _face(m, -1, 1, 30, 31, 0)
        _strands(m, _seed(st), 4)
    return _mask(m)


# ------------------------------------------------------ marks and extras


def mark(k):
    m = _model()
    if k == "scar":
        for (y, z) in ((3, 36), (2, 35), (2, 32), (1, 31)):
            _face(m, y, y + 1, z, z + 1, "war_red2")
        _face(m, 2, 3, 36, 37, "ivory")
    elif k == "freckles":
        _face2(m, 1, 2, 32, 33, "wood_warm")
        _face2(m, 3, 4, 32, 33, "wood_warm")
        _face2(m, 2, 3, 31, 32, "wood_warm")
    elif k == "warpaint":
        m.box(3, -4, 33, 4, 4, 35, "war_red")
        sym(m, 0, 3, 33, 4, 4, 35, "war_red")
        _face2(m, 1, 3, 33, 35, 0)
        _face(m, -1, 1, 28, 30, "war_red")
    elif k == "stripes":
        _face2(m, 1, 4, 31, 32, "white")
        _face2(m, 2, 4, 29, 30, "white")
        _face(m, -1, 1, 36, 38, "white")
    elif k == "tattoo":
        for (y, z) in ((3, 32), (3, 31), (2, 30), (3, 29)):
            _face(m, y, y + 1, z, z + 1, "corv_navy2")
        for (x, z) in ((2, 32), (1, 31), (2, 30), (1, 33), (0, 30), (2, 29)):
            m.box(x, 3, z, x + 1, 4, z + 1, "corv_navy2")
    elif k == "circuit":
        for (y, z) in ((-4, 32), (-3, 32), (-3, 31), (-2, 30), (-3, 36), (-3, 37)):
            _face(m, y, y + 1, z, z + 1, "cyan")
        for (x, z) in ((2, 32), (1, 32), (0, 31), (-1, 30), (2, 36), (1, 36)):
            m.box(x, -4, z, x + 1, -3, z + 1, "cyan")
    elif k == "plate":
        m.box(1, 3, 29, 5, 5, 33, "steel")                          # a jaw implant
        m.box(-2, 4, 31, 1, 5, 36, "steel2")
        m.box(4, 3, 31, 5, 4, 32, "lamp_red")
    return _mask(m)


def extra(k):
    m = _model()
    if k in ("glasses", "shades"):
        lens = "cyan_dim" if k == "glasses" else "dark"
        for (y0, y1) in ((1, 4), (-4, -1)):
            m.box(4, y0, 33, 5, y1, 35, lens)
            m.box(4, y0, 35, 5, y1, 36, "gunmetal2")
        m.box(4, -1, 34, 5, 1, 35, "gunmetal2")
        sym(m, 0, 4, 34, 4, 5, 35, "gunmetal2")
        if k == "glasses":
            for (y0, y1) in ((1, 4), (-4, -1)):
                m.box(4, y0, 33, 5, y1, 35, 0)
                m.box(4, y0, 32, 5, y1, 33, "gunmetal2")
                m.box(4, y0 if y0 < 0 else y1 - 1, 33, 5, y0 + 1 if y0 < 0 else y1, 35, "gunmetal2")
    elif k == "patch":
        m.box(4, 1, 32, 5, 4, 36, "dark")
        for i, y in enumerate(range(-4, 5)):
            m.box(3.5, y, 35 + (4 - y) // 3, 4.5, y + 0.9, 36 + (4 - y) // 3, "dark")
        sym(m, -4, 4, 36, 4, 5, 37, "dark")
        m.box(-5, -4, 36, -4, 4, 37, "dark")
    elif k == "optic":
        m.box(4, -4, 33, 5, 4, 35, "cyan")                          # a wraparound band
        m.box(4, -4, 35, 5, 4, 36, "gunmetal")
        sym(m, -1, 4, 33, 4, 5, 36, "gunmetal")
    elif k == "headset":
        sym(m, -2, 4, 31, 2, 6, 36, "gunmetal2")
        sym(m, -1, 5, 32, 1, 6, 35, "orange")
        sym(m, -1, 4, 36, 1, 5, 41, "gunmetal")
        m.box(-1, -5, 40, 1, 5, 41, "gunmetal")
        seg(m, (2.0, -5.0, 31.5), (5.0, -2.0, 30.0), 0.6, "gunmetal2")
        m.box(4, -2, 29, 6, 0, 31, "dark")
    elif k == "respirator":
        rbox(m, 2, -3, 28, 6, 3, 32, "gunmetal")
        m.box(5, -1, 29, 7, 1, 31, "dark")
        sym(m, 3, 3, 28, 6, 5, 31, "steel2")
        sym(m, 5, 3, 29, 6, 5, 30, "lamp_green")
        sym(m, -4, 4, 31, 3, 5, 32, "dark")
    return _mask(m)


# ------------------------------------------------------------------- hats


def hat(k):
    m = _model()
    if k == "cap":
        rbox(m, -5, -5, 36, 5, 5, 41, "orange")
        m.box(4, -4, 36, 9, 4, 37, "orange2")                       # peak
        m.box(8, -4, 36, 9, -3, 37, 0)
        m.box(8, 3, 36, 9, 4, 37, 0)
        m.box(5, -2, 38, 6, 2, 40, "white")                         # badge
        m.box(-5, -5, 36, 5, 5, 37, "orange2", only_solid=True)
    elif k == "beanie":
        rbox(m, -5, -5, 35, 5, 5, 42, "orange")
        m.box(-6, -5, 35, 6, 5, 38, "orange2")                      # turned-up cuff
        sym(m, -5, 5, 35, 5, 6, 38, "orange2")
        X, Y, Z = _grid(m)
        rib = (m.g == M["orange2"]) & ((np.floor(X) + np.floor(Y)) % 3 == 0)
        m.g[rib] = M["orange"]
        m.box(-1, -1, 41, 1, 1, 43, "white2")                       # bobble
    elif k == "bandana":
        rbox(m, -5, -5, 36, 5, 5, 40, "orange")
        X, Y, Z = _grid(m)
        m.g[(m.g != 0) & ((np.floor(X) * 2 + np.floor(Y)) % 5 == 0) & (Z > 37)] = M["white"]
        m.box(-7, -1, 35, -5, 1, 38, "orange2")                     # knot and tails
        m.box(-8, -2, 29, -6, 0, 36, "orange2")
        m.box(-8, 1, 31, -6, 2, 36, "orange2")
    elif k == "stetson":
        m.ellipsoid((0.0, 0.0, 36.5), (10.0, 8.6, 1.0), "orange")
        sym(m, -6, 7, 37, 6, 9, 38, "orange")                       # curled brim
        rbox(m, -5, -4, 37, 5, 4, 43, "orange")
        m.box(-3, -1, 42, 4, 1, 43, 0)                              # crease
        m.box(-5, -4, 37, 5, 4, 39, "dark", only_solid=True)        # band
        m.box(5, -4, 37, 5.6, 4, 39, "dark")
        m.box(4, 1, 37, 5, 2, 39, "gold")
    return _mask(m)


# ---------------------------------------------------------------- clothes


def _shell(m, z0, z1, mat, t=1):
    """A garment: the torso box grown by t (y grows half: arms hang there)."""
    m.box(-4 - t, -6, z0, 4 + t, 6, z1, mat)


def _open(m, z0, z1, w, shirt):
    """An open front: a shirt showing between the two sides."""
    m.box(4, -w, z0, 6, w, z1, 0)
    m.box(3, -w, z0, 4, w, z1, 0)
    m.box(3, -w, z0, 4.0, w, z1, shirt)


def clothes(k):
    m = _model()
    X, Y, Z = _grid(m)
    if k == "jacket":                 # leather: lapels, zip, belt, a white tee
        _shell(m, 15, 27, "orange")
        _open(m, 15, 28, 2, "white")
        sym(m, 5, 2, 22, 6, 4, 27, "orange2")                       # lapels
        sym(m, 4, 2, 15, 5, 3, 22, "steel")                         # the zip
        m.box(-5, -6, 14, 5, 6, 16, "gunmetal2", only_empty=True)
        m.box(-5, -6, 14, 5, 6, 15, "gunmetal2")
        m.box(-5, -4, 26, -3, 4, 29, "orange2")                     # collar
        sym(m, -3, 3, 26, 3, 5, 29, "orange2")
        sym(m, -3, 6, 25, 3, 7, 27, "orange2")                      # epaulettes
        sym(m, 5, 4, 17, 6, 6, 18, "steel")                         # pocket zips
    elif k == "coat":                 # long coat: belted, brass buttons, split tails
        _shell(m, 5, 27, "orange")
        m.box(3, -1, 4, 6, 1, 14, 0)
        m.box(-6, -1, 4, -3, 1, 12, 0)
        m.box(-3, -5, 4, 3, 5, 14, 0)                               # hollow round the legs
        _open(m, 22, 28, 2, "ivory")
        m.box(4, -1, 22, 4.6, 1, 27, "war_red2")                    # scarf
        sym(m, 5, 2, 21, 6, 5, 27, "orange2")
        m.box(-5, -6, 14, 5, 6, 16, "gunmetal2", only_solid=True)
        m.box(5, -1, 14, 6, 1, 16, "gold")
        for z in (17, 19):
            sym(m, 5, 1, z, 6, 2, z + 1, "gold")
        m.box(-6, -5, 25, -3, 5, 31, "orange2")                     # stood-up collar
        sym(m, -4, 4, 26, 2, 6, 30, "orange2")
        m.box(-6, -6, 5, 6, 6, 6, "orange2", only_solid=True)
    elif k == "hoodie":               # hood down, drawstrings, pouch
        _shell(m, 14, 27, "orange")
        m.box(-5, -6, 14, 5, 6, 16, "orange2", only_solid=True)
        m.box(5, -4, 16, 6, 4, 20, "orange2")
        m.box(5, -3, 17, 6, 3, 20, "orange")
        rbox(m, -8, -5, 24, -3, 5, 32, "orange")
        m.box(-6, -3, 28, -3, 3, 32, "orange2")                     # inside of the hood
        sym(m, -3, 4, 26, 4, 6, 29, "orange")
        m.box(3, -4, 26, 5, 4, 28, "orange2")
        sym(m, 5, 1, 22, 6, 2, 27, "white")
    elif k == "bomber":               # flight jacket: ribbed collar and hem, patch
        _shell(m, 15, 27, "orange")
        m.box(-5, -6, 14, 5, 6, 17, "gunmetal2")
        rbox(m, -5, -5, 26, 5, 5, 29, "gunmetal2")
        m.box(5, -1, 17, 6, 1, 27, "gunmetal2")
        m.box(5, 0, 17, 6, 0.9, 27, "gold2")
        m.box(5, 2, 23, 6, 5, 25, "opt_yellow")                     # name patch
        m.box(-6, -3, 19, -5, 3, 25, "white")                       # back print
        m.box(-6, -1, 20, -5, 1, 24, "war_red")
    elif k == "puffer":               # quilted, sleeveless, tall collar
        for i, z in enumerate(range(14, 26, 3)):
            _shell(m, z, z + 3, "orange")
            m.box(-6, -6, z + 1, 6, 6, z + 3, "orange")
            m.box(-6, -6, z, 6, 6, z + 1, "orange2", only_solid=True)
        m.box(-5, -5, 26, 5, 5, 31, "orange")
        m.box(-3, -4, 26, 3, 4, 31, 0)
        m.box(2, -2, 26, 6, 2, 31, 0)
        m.box(5, -1, 14, 6, 1, 26, "gunmetal2")
        m.box(-5, -5, 28, 5, 5, 29, "orange2", only_solid=True)
    elif k == "flannel":              # checked shirt, open over a tee
        _shell(m, 12, 27, "orange")
        a = np.floor(Y + 60) % 4 < 2
        b = np.floor(Z) % 4 < 2
        bx = np.floor(X + 60) % 4 < 2
        flat = np.abs(X) > 4.0
        cross = np.where(flat, a & b, bx & b)
        line = np.where(flat, a ^ b, bx ^ b)
        sol = m.g != 0
        m.g[sol & line] = M["orange2"]
        m.g[sol & cross] = M["umbra_black2"]
        _open(m, 12, 28, 1.6, "ivory")
        m.box(-4, -5, 14, 4, 5, 12, 0)
        sym(m, 3, 2, 25, 6, 4, 28, "orange")
        m.box(-5, -4, 26, -3, 4, 28, "orange")
    elif k == "overalls":             # denim bib and straps over a work shirt
        _shell(m, 14, 27, "orange")
        m.box(-5, -6, 14, 5, 6, 19, "corv_navy")
        m.box(5, -4, 14, 6, 4, 24, "corv_navy")
        m.box(-6, -3, 14, -5, 3, 21, "corv_navy")
        sym(m, 5, 2, 24, 6, 4, 27, "corv_navy")
        sym(m, -5, 2, 26, 5, 4, 28, "corv_navy")
        for z in range(19, 27):
            y = 1 + (z - 19) * 0.3
            sym(m, -6, y - 1, z, -5, y + 1, z + 1, "corv_navy")
        sym(m, 6, 2, 23, 6.9, 3.9, 24, "gold")
        m.box(6, -2, 19, 7, 2, 22, "corv_navy2")
        m.box(6, 1, 21, 7, 2, 24, "steel")                          # a spanner in the bib
    elif k == "blazer":               # sharp: lapels, white shirt, dark tie
        _shell(m, 13, 27, "orange")
        _open(m, 18, 28, 2, "white")
        m.box(4, -0.9, 18, 4.9, 0.9, 27, "umbra_black")
        sym(m, 5, 2, 20, 6, 4, 27, "orange2")
        sym(m, 5, 1, 18, 6, 3, 21, "orange2")
        m.box(5, -1, 16, 6, 0, 17, "gold")
        m.box(5, 4, 23, 6, 6, 24, "white")                          # pocket square
        rbox(m, -4, -4, 26, 4, 4, 29, "white")
        m.box(-5, -4, 26, -4, 4, 29, "orange2")
    elif k == "racer":                # race suit top: chest bands, a number
        _shell(m, 14, 27, "orange")
        m.box(-5, -6, 21, 5, 6, 24, "white", only_solid=True)
        m.box(-5, -6, 22, 5, 6, 23, "dark", only_solid=True)
        rbox(m, -5, -5, 26, 5, 5, 29, "white")
        m.box(5, -0.9, 14, 6, 0.9, 27, "gunmetal")
        m.box(5, 2, 17, 6, 5, 20, "opt_yellow")
        m.box(5, -5, 18, 6, -2, 19, "cyan")
        m.box(-6, -3, 15, -5, 3, 21, "white")
        for (y, z) in ((1, 16), (1, 17), (1, 18), (1, 19), (0, 19), (-1, 16), (0, 16), (-2, 16), (-2, 17), (-2, 18), (-2, 19), (-1, 19)):
            m.box(-7, y, z, -6, y + 1, z + 1, "dark")
    elif k == "poncho":               # a striped blanket over the shoulders
        for z in range(9, 28):
            f = (27 - z) / 18.0
            hx, hy = 5.0 + 2.0 * f, 6.0 + 3.0 * min(1.0, f * 2.0)
            if z > 25:
                hx, hy = 5.0, 6.5
            cut = np.abs(X) / hx + np.abs(Y) / hy
            band = "orange2" if z in (11, 12, 17) else ("ivory2" if z in (14, 15) else "orange")
            zb = 9 + np.maximum(0, np.abs(Y) - 3) * 1.0
            m.fill((np.abs(X) <= hx) & (np.abs(Y) <= hy) & (cut < 1.75) & (Z > z) & (Z < z + 1) & (Z > zb), band)
        m.box(-3, -5, 9, 3, 5, 14, 0)
        rbox(m, -5, -5, 26, 5, 5, 30, "orange2")                    # rolled scarf
        m.box(4, 1, 22, 6.5, 3, 28, "orange2")
    m = KR.finish(m, seed=_seed(k), dapple=0.1, light=0.35, livery=0.12, shade=0.4, bump=0.0,
                  keep=("white", "ivory", "gold", "dark", "opt_yellow", "cyan"))
    return _mask(m, torso=True)


def _arm_cells(pose):
    """The body's sleeves (not the gloves) for a pose at fine scale."""
    if pose == "sit":
        m = C._model()
        for (y0, y1) in ((3, 4), (-4, -3)):
            m.box(-1, y0, 6, 1, y1, 10, "hazard")
            m.box(1, y0, 5, 3, y1, 7, "hazard")
        body = __import__("station_hall").build_body_sit()
    else:
        pal = dict(boot="gunmetal", shin="white2", thigh="orange", belt="gunmetal", torso="orange", arm="hazard", hand="gunmetal", pad="hazard")
        m = C.body(pose, pal)
        body = m

    def up(g):
        g = g.repeat(2, 0).repeat(2, 1).repeat(2, 2)
        out = np.zeros((SX, SY, SZ), bool)
        oi, oj = (SX - g.shape[0]) // 2, (SY - g.shape[1]) // 2
        out[oi:oi + g.shape[0], oj:oj + g.shape[1], :g.shape[2]] = g
        return out
    return up(m.g == M["hazard"]), up(body.g != 0)


def sleeves(pose):
    arm, body = _arm_cells(pose)
    m = _model()
    X, Y, Z = _grid(m)
    fat = S._dilate(arm, dx=(1, 1), dy=(0, 0)) | arm
    out = np.where(Y > 0, S._dilate(arm, dx=(0, 0), dy=(0, 1)), S._dilate(arm, dx=(0, 0), dy=(1, 0)))
    fat |= out
    m.g[fat & (~body | arm)] = M["orange"]
    if pose != "sit":
        # a cuff where each sleeve meets its glove
        lo = _dn(fat) & (m.g != 0)
        m.g[lo] = M["orange2"]
    m.g[body & (m.g == 0)] = MASK
    return m


def _dn(mask):
    out = np.zeros(mask.shape, bool)
    out[:, :, 1:] = mask[:, :, 1:] & ~mask[:, :, :-1]
    return out


def trousers(k, pose):
    legm, hip = S._leg_mask(pose)
    m = _model()
    X, Y, Z = _grid(m)
    sit = pose == "sit"
    boot = Z < (2.0 if sit else 4.0)
    shell = (S._dilate(legm & ~boot, dx=(1, 1), dy=(1, 1)) | legm) & ~boot & (Z < hip)
    shell &= ~((np.abs(Y) < 1.0) & (Z > 2.0) & (Z < hip - 2))
    main, dark, trim = {"jeans": ("blue2", "corv_navy", "ochre"), "cargos": ("olive", "olive2", "gunmetal"),
                        "track": ("umbra_black2", "umbra_black", "white"), "slacks": ("gunmetal", "gunmetal2", "gunmetal2")}[k]
    m.g[shell] = M[main]
    outer = shell & (np.abs(Y) > 5.0)
    if k == "track":
        m.g[outer & (np.abs(X) < 6)] = M["orange"]
        cuff = shell & (Z < 5.0) & (not sit)
        m.g[cuff] = M[dark]
    elif k == "jeans":
        m.g[shell & (Z < 5.0) & (Z > 3.0) & (not sit)] = M["helix_white2"]       # turn-ups
        m.g[outer & (np.floor(X) == 0)] = M[dark]
    elif k == "cargos" and not sit:
        pk = S._dilate(shell & (np.abs(Y) > 5.0) & (Z > 7.0) & (Z < 11.0), dy=(1, 1), dx=(0, 0)) & ~shell & ~legm & (np.abs(Y) > 5.0)
        m.g[pk] = M[dark]
        m.g[pk & (Z > 10.0)] = M[trim]
        m.g[shell & (Z < 5.0)] = M[dark]
    elif k == "slacks":
        m.g[shell & (X > 0) & (np.floor(np.abs(Y)) == 3)] = M["steel2"]          # the crease
    m.box(-5, -6, hip - 2, 5, 6, hip + 1, main, only_empty=True)
    m.box(-5, -6, hip, 5, 6, hip + 1, 0)
    m.box(-5, -6, hip, 5, 6, hip + 1, "wood_warm2" if k in ("jeans", "slacks") else "dark")
    m.box(4, -1, hip, 5.9, 1, hip + 1, "gold" if k in ("jeans", "slacks") else "steel")
    m.box(-4, -6, hip, 4, 6, hip + 1, 0)
    m = KR.finish(m, seed=_seed(k + pose.rstrip("h")), dapple=0.12, livery=0.1, shade=0.4, bump=0.0, keep=("gold", "white", "orange"))
    t = _model()                                                    # the torso stands on them
    t.box(-4, -6, hip, 4, 6, hip + 12, "orange")
    m.g[(legm | (t.g != 0)) & (m.g == 0)] = MASK
    return m


MODELS = {}
for _k in HEADS:
    MODELS["vx_chr_head_" + _k] = (lambda k=_k: head(k))
for _k in EYES:
    MODELS["vx_chr_eyes_" + _k] = (lambda k=_k: eyes(k))
for _k in BROWS:
    MODELS["vx_chr_brow_" + _k] = (lambda k=_k: brow(k))
for _k in HAIR:
    MODELS["vx_chr_hair_" + _k] = (lambda k=_k: hair(k))
for _k in BEARDS:
    MODELS["vx_chr_beard_" + _k] = (lambda k=_k: beard(k))
for _k in MARKS:
    MODELS["vx_chr_mark_" + _k] = (lambda k=_k: mark(k))
for _k in EXTRAS:
    MODELS["vx_chr_extra_" + _k] = (lambda k=_k: extra(k))
for _k in HATS:
    MODELS["vx_chr_helmet_" + _k] = (lambda k=_k: hat(k))
for _k in CLOTHES:
    MODELS["vx_chr_torso_" + _k] = (lambda k=_k: clothes(k))
for _k in ["sit"] + [p for p in C.POSES if p != "aim"] + [a + ("_" + b if b else "") for a in C.ARM_POSES for b in ("",) + C.ARM_LEGS]:
    MODELS["vx_chr_sleeves_" + _k] = (lambda k=_k: sleeves(k))
for _k in TROUSERS:
    for _p in S.LEG_POSES:
        MODELS["vx_chr_legs_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: trousers(k, p))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        m = MODELS[n]()
        m.export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
