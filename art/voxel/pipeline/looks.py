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
y -4..4, z 28..38; the rest of the body is the shared figure (figure.py).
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
vx_chr_arms_<key>_<pose> the sleeves that go with them (every arm pose)
vx_chr_legs_<key>_<pose> TROUSERS
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import figure as F  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402
from figure import X, Y, Z, figure  # noqa: E402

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
HATS = ("cap", "beanie", "bandana", "stetson", "tricorn")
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
        m.box(-4, -4, 30, 4, 4, 32, mat)
        m.box(-3, -3, 27, 4, 3, 30, mat)
    elif jaw == "slim":
        m.box(-3, -3, 30, 4, 3, 32, mat)
        m.box(-2, -2, 28, 4, 2, 30, mat)
    elif jaw == "broad":
        m.box(-4, -4, 29, 4, 4, 32, mat)
        m.box(-3, -3, 28, 4, 3, 29, mat)
        sym(m, -2, 4, 29, 3, 5, 32, mat)
    elif jaw == "rugged":
        m.box(-4, -4, 29, 4, 4, 32, mat)
        m.box(-4, -3, 28, 4, 3, 30, mat)
    else:
        m.box(-4, -4, 29, 4, 4, 32, mat)
        m.box(-3, -3, 28, 4, 3, 29, mat)
    m.box(-2, -2, 26, 2, 2, 28, mat)                                # neck


def _mask(m, head=True, torso=False):
    """Fill the empty cells the body takes up with the invisible stand-in."""
    t = _model()
    if head:
        _skull(t, "orange")
    if torso:
        F.put(t, figure("idle").torso(13, 27), "orange")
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
    # features are painted, not built out: a voxel nose throws a shadow
    # that reads as a grey beard
    _face(m, -1, 1, 32, 33, "orange2")                              # nose
    _face(m, -1, 1, 30, 31, "orange2")                              # mouth
    sym(m, -1, 4, 32, 1, 5, 35, "orange2")                          # ears
    if shape == "rugged":
        _face2(m, 1, 4, 35, 36, "orange2")                          # brow ridge
        _face(m, -1, 1, 28, 29, "orange2")                          # a cleft chin
    elif shape == "square":
        _face(m, -2, 2, 30, 31, "orange2")
    elif shape == "slim":
        _face2(m, 3, 4, 31, 32, "orange2")                          # cheekbones
    elif shape == "long":
        _face(m, -1, 1, 32, 34, "orange2")                          # a long nose
    elif shape == "broad":
        _face(m, -2, 2, 32, 33, "orange2")                          # wide nose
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
        m.g[(m.g != 0) & ((np.floor(X) * 2 + np.floor(Y)) % 5 == 0) & (Z > 37) & (X < 3)] = M["white"]
        F.emblem(m, 40, "white", rows=(".####.", "#o##o#", "##oo##", ".#oo#."))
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
    elif k == "tricorn":              # a captain's three-cornered hat
        S.tricorn(m, "orange", "gold", z=37)
    return _mask(m)


# ---------------------------------------------------------------- clothes
# Clothes are drawn on the shared figure (figure.py), one voxel over the
# body, in the same wardrobe as the armour (suits.py): belts, sashes,
# bandoliers, coat tails, collars. SLEEVE says what the arms wear with each.

# key: (sleeve, cuff, cuff length in voxels, epaulettes, glove)
SLEEVE = {
    "jacket": ("orange", "orange2", 2, False, "gunmetal2"),
    "coat": ("orange", "gold", 4, True, "wood_warm2"),
    "hoodie": ("orange", "orange2", 2, False, "gunmetal2"),
    "bomber": ("orange", "gunmetal2", 2, False, "gunmetal2"),
    "flannel": ("ivory", "orange", 5, False, "wood_warm2"),
    "overalls": ("ivory2", "wood_warm2", 4, False, "wood_warm2"),
    "puffer": ("ivory2", "wood_warm2", 4, False, "gunmetal2"),
    "racer": ("orange", "white", 2, False, "gunmetal2"),
    "poncho": ("orange2", "wood_warm2", 4, False, "wood_warm2"),
    "blazer": ("orange", "gold", 3, True, "white"),
}


def _front(m, f, z0, z1, w, shirt, w1=None):
    """An open front showing the shirt, wider at the top (w1) than below."""
    w1 = w if w1 is None else w1
    half = w + (w1 - w) * np.clip((Z - z0) / max(z1 - z0, 1), 0, 1)
    F.put(m, f.torso(z0, z1, g=3, x0=2.9) & (np.abs(Y) < half) & (X > 3), 0)
    F.put(m, f.torso(z0, z1, x0=0) & (np.abs(Y) < half), shirt)


def clothes(k):
    f = figure("idle")
    m = _model()
    body = f.torso(13, 27)
    F.put(m, body, "orange")
    F.put(m, f.neck(), "ivory2")
    if k not in ("poncho",):
        F.put(m, f.torso(14, 27, g=1), "orange")
        F.put(m, f.torso(14, 15, g=1), "orange2")
    if k == "jacket":                 # raider: cropped leather, wide lapels, a bandolier
        F.put(m, f.torso(13, 17, g=1), 0)
        F.put(m, f.torso(13, 17), "ivory2")
        _front(m, f, 15, 28, 1.6, "ivory", 3)
        sym(m, 4, 3, 21, 5.9, 4, 27, "orange2")
        sym(m, 4, 2, 18, 5.9, 3, 22, "orange2")
        F.put(m, f.torso(17, 18, g=1), "orange2", only_solid=True)
        S.collar(m, "orange2", "orange2", z1=30)
        S.bandolier(m, f, 1)
        S.belt(m, f)
    elif k == "coat":                 # captain: gold-edged greatcoat, sash, high collar
        _front(m, f, 14, 28, 1.6, "ivory", 2.6)
        F.put(m, (np.abs(np.abs(Y) - 2.5) < 0.6) & (X > 4) & (Z > 17) & (Z < 27), "gold", only_solid=True)
        for z in (18, 21, 24):
            sym(m, 5, 3, z, 5.9, 5, z + 1, "gold")
        m.box(3, -1, 23, 5, 1, 27, "white")                         # cravat
        m.box(4, -1, 22, 5, 1, 23, "white")
        S.tails(m, "orange", "gold", z0=4)
        S.belt(m, f, pouches=False)
        S.sash(m, f, mat="war_red", mat2="war_red2")
        S.collar(m, "orange", "gold", z1=32)
        F.put(m, (Z > 31) & (Z < 32), "gold", only_solid=True)
    elif k == "hoodie":               # smuggler: hood down, pouch, one strap
        F.put(m, f.torso(16, 19, g=2, gy=1, x0=0, y0=-4, y1=4), "orange2")
        a, b = np.abs(X + 1) - 5, np.abs(Y) - 5
        s = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 30 - (X > 0) * 1.5)
        F.put(m, s & ((a > -2) | (b > -2) | (Z < 27)), "orange")
        F.put(m, s & (Z > 28) & (X < 3), "orange2")
        rbox(m, -8, -4, 23, -4, 4, 29, "orange")                    # the hood behind
        sym(m, 5, 1, 22, 5.9, 2, 26, "ivory")
        S.bandolier(m, f, 1, shot="wood_warm2")
        F.put(m, f.torso(14, 15, g=1), "orange2", only_solid=True)
    elif k == "bomber":               # void-runner: fleece collar, a skull on the back
        F.put(m, f.torso(14, 16, g=1), "gunmetal2")
        F.put(m, f.torso(16, 27, g=1, x0=4, y0=-1, y1=1), "gunmetal2")
        F.put(m, f.torso(16, 27, g=1, x0=4, y0=-1, y1=0), "gold2")
        sym(m, 4, 3, 22, 5.9, 5, 24, "orange2")
        m.box(4, 3, 23, 5.9, 5, 25, "gold")                         # squadron patch
        S.collar(m, "fabric_oat", "fabric_oat2", z1=30)
        F.put(m, (m.g == M["fabric_oat"]) & (np.floor(X + 2 * Y + Z) % 3 == 0), "fabric_oat2")
        F.emblem(m, 25, "ivory", face="back")
    elif k == "puffer":               # corsair's quilted vest over a loose shirt
        for z in range(15, 27, 3):
            F.put(m, f.torso(z, z + 1, g=1), "orange2")
        _front(m, f, 16, 28, 1, "ivory2", 2.4)
        F.put(m, (np.abs(np.abs(Y) - 2.5) < 0.6) & (X > 4) & (Z > 16) & (Z < 27), "wood_warm2", only_solid=True)
        S.belt(m, f)
        S.sash(m, f, mat="war_red2", mat2="red_dark")
    elif k == "flannel":              # deckhand: a striped jersey under an open shirt
        _front(m, f, 14, 28, 2.4, "ivory", 3.4)
        st = f.torso(14, 27, x0=0) & (np.floor(Z) % 2 == 0) & (np.abs(Y) < 4)
        F.put(m, st & (m.g == M["ivory"]), "corv_navy")
        S.scarf(m, "war_red2", "war_red2")
        m.box(-7, 1, 17, -5, 4, 26, 0)
        S.belt(m, f, pouches=False)
        S.sash(m, f, mat="orange", mat2="orange2")
    elif k == "overalls":             # gunner: a leather apron and tool belt
        F.put(m, f.torso(13, 27, g=1), "ivory2")
        F.put(m, f.torso(13, 18, g=1), "orange")
        F.put(m, f.torso(16, 24, g=1, x0=2, y0=-4, y1=4), "orange")
        F.put(m, f.torso(16, 22, g=1, x1=-2, y0=-3, y1=3), "orange")
        F.put(m, f.torso(22, 27, g=1) & (np.abs(np.abs(Y) - 3) < 1), "wood_warm2")
        sym(m, 4, 2, 22, 5.9, 4, 23.9, "gold2")
        m.box(4, -2, 19, 5.9, 2, 21, "orange2")
        m.box(5, 0, 19, 6.9, 1, 24, "steel")                        # a spanner in the bib
        S.belt(m, f)
    elif k == "blazer":               # senate frock: gold frogging, cravat, short tails
        _front(m, f, 20, 28, 1.6, "white", 2.6)
        for z in (17, 19, 21):
            m.box(5, -3, z, 5.9, 3, z + 1, "gold") if z < 20 else sym(m, 4, 2, z, 5.9, 4, z + 1, "gold")
        m.box(3, -1, 22, 5, 1, 27, "white")
        S.tails(m, "orange", "orange2", z0=9)
        S.collar(m, "orange2", "gold", z1=30)
        S.belt(m, f, pouches=False)
    elif k == "racer":                # circuit top: chest bands, a number on the back
        F.put(m, f.torso(20, 24, g=1), "white", only_solid=True)
        F.put(m, f.torso(21, 23, g=1), "dark", only_solid=True)
        F.put(m, f.torso(15, 27, g=1, x0=4, y0=-1, y1=1), "gunmetal")
        a, b = np.abs(X) - 4, np.abs(Y) - 5
        F.put(m, (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & (Z > 26) & (Z < 28), "white")
        F.emblem(m, 25, "ivory", face="back")
        S.belt(m, f, mat="gunmetal2", buckle="steel", pouches=False)
    elif k == "poncho":               # drifter: a striped blanket off the shoulders
        for z in range(11, 27):
            t = (26 - z) / 15.0
            hx, hy = 4.8 + 2.6 * t, 8.6 + 2.0 * min(1.0, t * 2.4)
            zb = 11 + np.maximum(0, np.abs(Y) - 3) * 0.8
            r = (np.abs(X) / hx) ** 3 + (np.abs(Y) / hy) ** 3
            band = "ivory2" if z in (15, 16) else ("orange2" if z in (13, 18) else "orange")
            F.put(m, (r < 1) & (Z > z) & (Z < z + 1) & (Z > zb), band)
        F.put(m, (np.abs(X) < 3) & (np.abs(Y) < 5) & (Z < 14), 0)
        S.scarf(m, "orange2", "orange")
        S.bandolier(m, f, 2)
    m = S._finish(m, k, dapple=0.03)
    return _mask(m, torso=True)


_garment = {}


def sleeves(k, pose):
    """The arms in this garment's sleeves, for one arm pose."""
    if k not in _garment:
        g = clothes(k).g.copy()
        g[g == MASK] = 0
        _garment[k] = g
    sl, cuff, n, gold, hand = SLEEVE[k]
    f = figure(pose)
    m = _model()
    for l in f.arms:
        F.put(m, l.band(9.9, 26.1), sl)
        F.put(m, l.band(18.6, 19.6), "orange2" if sl == "orange" else sl)
        F.put(m, l.band(9.9, 13), hand)
        F.put(m, l.band(12.5, 12.5 + n, g=1), cuff if not gold else sl)
        if gold:
            F.put(m, l.band(12.5 + n - 1, 12.5 + n, g=1), cuff)
        if k != "poncho":
            F.put(m, l.band(23.6, 26.1, g=1, w0=0), sl if sl != "ivory2" else "ivory2")
    if gold:
        d = dict(main="orange", main2="orange2", trim="gold", cls=0)
        for side in (1, -1):
            S._pad(m, f, side, "gold", d)
    m = S._finish(m, "sleeve_" + k, dapple=0.02)
    over = _garment[k]
    m = S.mask_body(m, pose, over)
    if k == "poncho":                 # the blanket hides all but raised arms
        g = over != 0
        if f.drop:
            g = np.concatenate([g[:, :, f.drop:], np.zeros((SX, SY, f.drop), bool)], 2)
        m.g[g] = MASK
    return m


TROUSER = {                           # main, shade, boot, cuff, boot style
    "jeans": ("blue2", "corv_navy", "wood_warm2", "wood_warm", "cuff"),
    "cargos": ("olive", "olive2", "gunmetal2", "wood_warm2", "tall"),
    "track": ("umbra_black2", "dark", "gunmetal2", "orange", "tall"),
    "slacks": ("gunmetal", "gunmetal2", "dark", "gold2", "cuff"),
}


def trousers(k, pose):
    """Trousers tucked into tall boots."""
    main, dark, boot, cuff, kind = TROUSER[k]
    f = figure(pose)
    m = _model()
    for l in f.legs:
        F.put(m, l.band(0, 14.5) & f.gap(), main)
        F.put(m, l.band(8, 11, g=1) & f.gap(), main)                # bloused over the boot
        F.put(m, l.band(8, 9, g=1) & f.gap(), dark)
        if k == "jeans":
            F.put(m, l.band(9.5, 11, g=1, u0=1) & f.gap(), dark)     # worn knees
        elif k == "cargos":
            F.put(m, l.band(9.5, 12.5, g=1, w0=1) & f.gap(), dark)
            F.put(m, l.band(11.5, 12.5, g=1, w0=1) & f.gap(), "gunmetal")
        elif k == "track":
            F.put(m, l.band(8, 14, g=1, w0=1) & f.gap() & (np.abs(l.U) < 1), "orange", only_solid=True)
        elif k == "slacks":
            F.put(m, l.band(8, 14, g=1, w0=1) & f.gap() & (np.abs(l.U) < 1), "gold2", only_solid=True)
    S.boots(m, f, kind, boot, cuff)
    F.put(m, f.torso(12.9, 15), main, only_empty=True)
    F.put(m, f.torso(14, 15, g=1), "wood_warm2")
    dz = f.drop
    m.box(3, -1, 14 - dz, 4, 1, 15 - dz, "gold")
    m = S._finish(m, k, dapple=0.03)
    t = f.torso(15, 27)                                              # the torso stands on them
    m.g[t & (m.g == 0)] = MASK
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
    for _p in F.ARM_POSES:
        MODELS["vx_chr_arms_%s_%s" % (_k, _p)] = (lambda k=_k, p=_p: sleeves(k, p))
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
