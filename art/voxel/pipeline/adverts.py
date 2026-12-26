"""Galaxy at Large: ADVERTS, posters, graffiti and news screens. The game
composes each one from three things made here (godot/src/art/adverts.gd):

  vx_ad_<frame>     an empty frame: a hoarding, a pillar, a wall panel, a paper
                    poster, a news wall, a television... Its picture is a flat
                    sheet of cells in the colour "void", and the manifest says
                    where they are ("face")
  assets/ui/adverts.png + .json
                    the pictures, a texel a cell, red = the number of the
                    colour (voxlib AD_COLOURS): every ship on sale, every dish
                    and gun, the shops' emblems, the faces of the people in
                    the news, graffiti
  the lettering     on the same sheet, in a few heights

Run from the repo root (after adding a ship, a dish, a gun or a face):
    python3 art/voxel/pipeline/adverts.py [frames|pictures]
"""
import glob
import json
import math
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

import finer as V  # noqa: E402
import voxlib  # noqa: E402

REPO = voxlib.REPO
UI = os.path.join(REPO, "godot", "assets", "ui")
VX = os.path.join(REPO, "godot", "assets", "voxel")
FONTS = os.path.join(REPO, "godot", "assets", "fonts")
NAMES = [n for n, _c in voxlib.AD_COLOURS]
C = {n: i for i, n in enumerate(NAMES)}
RGB = np.array([voxlib.hex_rgb(c) for _n, c in voxlib.AD_COLOURS[:-1]], float)
NONE = 255


# ================================================================== frames


def _face(m, x0, x1, z0, z1, y, pre):
    m.box(x0, y, z0, x1, y + 0.5, z1, pre + "void")


def _rim(m, x0, x1, z0, z1, y0, y1, mat, t=1.0):
    for a in ((x0 - t, z0 - t, x1 + t, z0), (x0 - t, z1, x1 + t, z1 + t), (x0 - t, z0, x0, z1), (x1, z0, x1 + t, z1)):
        m.box(a[0], y0, a[1], a[2], y1, a[3], mat)


def _lean(m, per=3):
    """Tip it back a cell for every `per` up, so it looks up at the camera."""
    n = m.sz // per + 1
    out = V.Model(m.sx / 2.0, (m.sy + n + (m.sy + n) % 2) / 2.0, m.sz / 2.0)
    for k in range(m.sz):
        out.g[:, k // per:k // per + m.sy, k] = m.g[:, :, k]
    out.book, out.soft = m.book, False
    return out


def _lamps(m, xs, z, y):
    for x in xs:
        m.bar((x, y + 2, z), (x, y - 1.5, z + 1.6), 0.5, "steel2")
        m.block(x - 2.4, y - 3, z + 1.0, x + 2.4, y - 0.8, z + 2.0, "gunmetal", 0.4)
        m.box(x - 1.8, y - 2.6, z + 0.6, x + 1.8, y - 1.2, z + 1.0, "fire_white")


def board():
    """A big hoarding on two braced legs."""
    w, h, z = 72, 38, 9
    m = V.Model(w + 6, 12, z + h + 4)
    m.book = "ads"
    for s in (-1, 1):
        x = s * 25
        m.block(x - 3.5, -2, 0, x + 3.5, 5, 1.5, "gunmetal2", 1.0)
        m.block(x - 1.4, 0, 1, x + 1.4, 2.8, z + h - 4, "gunmetal", 0.5)
        m.bar((x, 1, 3), (x - s * 9, 1, z), 0.7, "steel2")
        m.box(x - 0.5, -0.5, 3, x + 0.5, 0, 7, "cyan")
    m.block(-w / 2 - 1, -1, z - 1, w / 2 + 1, 1.5, z + h + 1, "gunmetal2", 0.8)
    _rim(m, -w / 2, w / 2, z, z + h, -2.5, 1.5, "steel2")
    m.box(-w / 2, -2.5, z, w / 2, -1, z + h, 0)
    _face(m, -w / 2, w / 2, z, z + h, -1.5, "ad_")
    m.box(-w / 2 + 1, -3, z - 1, w / 2 - 1, -2.5, z - 0.5, "cyan")
    _lamps(m, (-24, 0, 24), z + h + 1, 0)
    return _lean(m)


def pillar():
    """A tall lit case on a foot, as at a tram stop."""
    w, h, z = 30, 42, 5
    m = V.Model(w + 6, 10, z + h + 4)
    m.book = "ads"
    m.block(-9, -3.5, 0, 9, 3.5, 1.5, "gunmetal2", 1.5)
    m.block(-6, -1.5, 1, 6, 2.5, z, "gunmetal", 0.8)
    m.block(-w / 2 - 1.5, -1.5, z - 1, w / 2 + 1.5, 3, z + h + 2, "gunmetal2", 1.2)
    _rim(m, -w / 2, w / 2, z, z + h, -2.5, 0, "steel2")
    m.box(-w / 2, -2.5, z, w / 2, -1, z + h, 0)
    _face(m, -w / 2, w / 2, z, z + h, -1.5, "ad_")
    m.block(-w / 2 - 1.5, -2.5, z + h + 1, w / 2 + 1.5, 3, z + h + 3, "gunmetal", 1.0)
    m.box(-w / 2, -3, z + h + 1.6, w / 2, -2.4, z + h + 2.2, "fire_white")
    return _lean(m)


def wall():
    """A lit panel for a wall, one storey high."""
    w, h = 42, 20
    m = V.Model(w + 3, 5, h + 3)
    m.book = "ads"
    m.box(-w / 2 - 1, -0.5, 0, w / 2 + 1, 2, h + 2, "gunmetal2")
    _rim(m, -w / 2, w / 2, 1, h + 1, -1.5, 1, "steel2")
    m.box(-w / 2, -1.5, 1, w / 2, -0.5, h + 1, 0)
    _face(m, -w / 2, w / 2, 1, h + 1, -0.5, "ad_")
    m.soft = False
    return m


def banner():
    """A tall lit banner down a two-storey wall."""
    w, h = 20, 42
    m = V.Model(w + 4, 6, h + 5)
    m.book = "ads"
    m.box(-w / 2 - 1, -0.5, 1, w / 2 + 1, 1.5, h + 3, "gunmetal2")
    _rim(m, -w / 2, w / 2, 2, h + 2, -1.5, 1, "steel2")
    m.box(-w / 2, -1.5, 2, w / 2, -0.5, h + 2, 0)
    _face(m, -w / 2, w / 2, 2, h + 2, -0.5, "ad_")
    for z in (1, h + 2.5):
        m.box(-w / 2 - 1.5, -2, z, w / 2 + 1.5, 2.5, z + 1, "gunmetal")
    m.soft = False
    return m


def poster():
    """A sheet of paper pasted on a wall."""
    w, h = 17, 23
    m = V.Model(w + 1, 1, h)
    m.book = "prints"
    _face(m, -w / 2, w / 2, 0, h, -0.5, "pr_")
    m.soft = False
    return m


def easel():
    """The same sheet on a standing board, for where there is no wall."""
    w, h, z = 20, 27, 3
    m = V.Model(w + 4, 8, z + h + 2)
    m.book = "prints"
    for s in (-1, 1):
        m.bar((s * (w / 2 - 2), 0.5, 0), (s * (w / 2 - 2), 0.5, z + h), 0.8, "wood_warm")
        m.bar((s * (w / 2 - 2), 3.5, 0), (s * (w / 2 - 2), 0.5, z + h - 4), 0.7, "wood_warm2")
    m.box(-w / 2 - 1, -0.5, z - 1, w / 2 + 1, 0.5, z + h + 1, "wood_warm")
    _rim(m, -w / 2, w / 2, z, z + h, -1, 0.5, "wood_warm2")
    m.box(-w / 2, -1, z, w / 2, -0.5, z + h, 0)
    _face(m, -w / 2, w / 2, z, z + h, -0.5, "pr_")
    return _lean(m)


def news():
    """A news wall: a wide screen on a plinth, a ticker slot under it."""
    w, h, z = 72, 36, 10
    m = V.Model(w + 4, 14, z + h + 3)
    m.book = "ads"
    m.block(-30, -4, 0, 30, 5, 2, "gunmetal2", 2.0)
    m.block(-w / 2 - 2, -1, z - 8, w / 2 + 2, 3, z + h + 1, "gunmetal2", 1.2)
    _rim(m, -w / 2, w / 2, z, z + h, -2.5, 1, "steel2")
    m.box(-w / 2, -2.5, z, w / 2, -1, z + h, 0)
    _face(m, -w / 2, w / 2, z, z + h, -1.5, "ad_")
    _rim(m, -w / 2, w / 2, z - 7, z - 1, -2.5, 1, "steel2")                  # the ticker runs in here (vx_ad_ticker)
    m.box(-w / 2, -2.5, z - 7, w / 2, -1, z - 1, "umbra_black")
    m.box(-w / 2, -2.5, z - 7, w / 2, -1.5, z - 1, 0)
    m.block(-6, -1.5, z + h + 1, 6, 3, z + h + 3, "gunmetal", 1.0)
    m.dot(0, -1.6, z + h + 2, "neon_red", 0.8)
    m.box(-w / 2, -1.5, z - 7, w / 2, -1, z - 1, "umbra_seam")                # marks the slot for frames()
    return _lean(m)


def tv():
    """A television on a bracket, for a wall, a bar or a waiting room."""
    w, h = 36, 21
    m = V.Model(w + 4, 7, h + 4)
    m.book = "ads"
    m.block(-w / 2 - 1.5, -0.5, 0, w / 2 + 1.5, 1.5, h + 3, "gunmetal2", 0.8)
    _rim(m, -w / 2, w / 2, 1.5, h + 1.5, -1.5, 0.5, "gunmetal")
    m.box(-w / 2, -1.5, 1.5, w / 2, -0.5, h + 1.5, 0)
    _face(m, -w / 2, w / 2, 1.5, h + 1.5, -0.5, "ad_")
    m.box(-4, 1.5, 6, 4, 3, 14, "gunmetal")
    m.dot(w / 2 - 1, -1.6, 0.8, "neon_red", 0.5)
    m.soft = False
    return m


def ticker():
    """The strip of running text under a news wall, leaning as it does."""
    m = V.Model(73, 1, 6)
    m.book = "ads"
    _face(m, -36, 36, 0, 6, -0.5, "ad_")
    return _lean(m)


def tag():
    """Paint on a wall: nothing but what is sprayed."""
    m = V.Model(49, 1, 22)
    m.book = "prints"
    _face(m, -24, 24, 0, 22, -0.5, "pr_")
    m.extra["clear"] = True
    m.soft = False
    return m


def ground():
    """Paint on the ground. Its face lies flat: rows run south."""
    m = V.Model(81, 45, 1)
    m.book = "prints"
    m.box(-40, -22, 0, 40, 22, 0.5, "pr_void")
    m.extra["clear"] = True
    m.soft = False
    return m


FRAMES = {f.__name__: f for f in (board, pillar, wall, banner, poster, easel, news, tv, ticker, tag, ground)}


def frames():
    void = voxlib.M["ad_void"]
    for name, f in FRAMES.items():
        m = f()
        img = m_export(m, "vx_ad_" + name)
        w = json.load(open(os.path.join(VX, "vx_ad_%s.json" % name)))["w"]
        n = img.shape[1] // w
        cells = [np.nonzero(img[:, w * k:w * (k + 1), 0] == void) for k in range(1, n)]
        rows = []                                                             # [layer, texel row, first texel], from the top row of the picture
        if name == "ground":
            ys, xs = cells[0]
            rows = [[0, int(y), int(xs.min())] for y in range(ys.min(), ys.max() + 1)]
            wide = int(xs.max() - xs.min() + 1)
        else:
            for k in range(n - 2, -1, -1):
                ys, xs = cells[k]
                if len(xs):
                    assert ys.min() == ys.max(), (name, k)
                    rows.append([k, int(ys[0]), int(xs.min())])
                    wide = int(xs.max() - xs.min() + 1)
        path = os.path.join(VX, "vx_ad_%s.json" % name)
        man = json.load(open(path))
        if name == "news":                                                    # where the ticker runs: [height, texel row of its foot]
            seam = voxlib.M["umbra_seam"]
            k = next(k for k in range(1, n) if (img[:, w * k:w * (k + 1), 0] == seam).any())
            man["ticker"] = [(k - 1) / 2.0, int(np.nonzero(img[:, w * k:w * (k + 1), 0] == seam)[0][0])]
        man["face"] = {"w": wide, "h": len(rows), "rows": rows}
        json.dump(man, open(path, "w"))
        print(name, wide, len(rows), img.shape)


def m_export(m, name):
    m.export(name, blend=False, preview=False)
    return np.asarray(Image.open(os.path.join(VX, name + ".png")))


# ================================================================ pictures

_pal = None


def model(name):
    """(solid material grid [x, y, z], colours, glow) of a finished model."""
    global _pal
    if _pal is None:
        _pal = np.asarray(Image.open(os.path.join(VX, "palette.png"))).astype(float)
    man = json.load(open(os.path.join(VX, name + ".json")))
    a = np.asarray(Image.open(os.path.join(VX, name + ".png")))
    w, d = man["w"], man["depth"]
    book = int(a[0, 0, 3])
    g = np.stack([np.where(a[:, w * (k + 1):w * (k + 2), 3] > 127, a[:, w * (k + 1):w * (k + 2), 0], 0) for k in range(d)], 2)
    g = g.transpose(1, 0, 2)[:, ::-1]
    col = _pal[0, :, :3].copy()
    glow = _pal[1, :, 0] * 4 / 255.0
    if book:
        col[192:224] = _pal[book * 2, 192:224, :3]
        glow[192:224] = _pal[book * 2 + 1, 192:224, 0] * 4 / 255.0
    return g, col, glow


def shoot(g, col, glow, yaw, pitch, w, h, crop=None, boost=1.25):
    """The model seen from yaw round and pitch above, as w x h colours and
    cover, four samples a cell each way."""
    s = np.pad(g > 0, 1)
    n = np.zeros(g.shape + (3,), np.float32)
    for ax in range(3):
        for sg in (-1, 1):
            n[..., ax] += sg * ~np.roll(s, -sg, ax)[1:-1, 1:-1, 1:-1]
    skin = (g > 0) & (np.abs(n).sum(3) > 0)
    p = np.argwhere(skin).astype(np.float32)
    mat = g[skin]
    nn = n[skin]
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-6)
    cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    right = np.array((cy, sy, 0))
    look = np.array((-sy * cp, cy * cp, -sp))                                 # into the picture
    up = np.array((-sy * sp, cy * sp, cp))
    u, v, z = p @ right, p @ up, p @ look
    W, H = w * 4, h * 4
    k = min((W - 6) / (np.ptp(u) + 1.5), (H - 6) / (np.ptp(v) + 1.5))
    px = (u - (u.max() + u.min()) / 2) * k + W / 2
    py = H / 2 - (v - (v.max() + v.min()) / 2) * k
    sun = np.array(right * -0.45 + up * 0.75 - look * 0.5)
    sun /= np.linalg.norm(sun)
    lit = 0.42 + 0.85 * np.clip(nn @ sun, 0, 1) + 0.12 * np.clip(nn @ right, 0, 1)
    e = glow[mat]
    c = np.clip(col[mat] * np.maximum(lit, np.minimum(e, 1.1))[:, None] * boost, 0, 255)
    o = np.argsort(-z)
    img = np.zeros((H, W, 3), np.float32)
    on = np.zeros((H, W), np.float32)
    r = int(math.ceil(k * 0.95))
    offs = np.arange(-(r // 2), r - r // 2 + 1)                                # a square a voxel, far to near
    zb = np.full((H, W), np.inf, np.float32)
    for dy in offs:
        for dx in offs:
            x = np.clip(np.round(px[o] + dx).astype(int), 0, W - 1)
            y = np.clip(np.round(py[o] + dy).astype(int), 0, H - 1)
            t = np.full((H, W), -1, int)
            t[y, x] = np.arange(len(o))                                        # the nearest wins
            q = t >= 0
            i = o[t[q]]
            near = z[i] < zb[q]
            yy, xx = np.nonzero(q)
            yy, xx, i = yy[near], xx[near], i[near]
            img[yy, xx], zb[yy, xx], on[yy, xx] = c[i], z[i], 1
    return shrink(img, on, w, h)


def shrink(img, on, w, h):
    q = img.shape[0] // h
    a = on.reshape(h, q, w, q).mean((1, 3))
    b = (img * on[..., None]).reshape(h, q, w, q, 3).mean((1, 3)) / np.maximum(a, 1e-6)[..., None]
    return b, a


def ink(rgb, a, cover=0.45, edge=None):
    """To the numbers of the advert colours; NONE where nothing is."""
    wt = np.array((0.9, 1.2, 0.8))
    d = (((rgb[:, :, None, :] - RGB[None, None]) * wt) ** 2).sum(3)
    out = d.argmin(2).astype(np.uint8)
    out[a < cover] = NONE
    if edge is not None:
        s = np.pad(out != NONE, 1)
        ring = (s[2:, 1:-1] | s[:-2, 1:-1] | s[1:-1, 2:] | s[1:-1, :-2]) & (out == NONE)
        out[ring] = C[edge]
    return out


def trim(a):
    ys, xs = np.nonzero(a != NONE)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def photo(path, w, h, box=None, boost=1.0):
    im = Image.open(path).convert("RGBA")
    if box:
        im = im.crop(box)
    bb = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    im = im.crop(bb)
    k = min((w - 2) / im.width, (h - 2) / im.height)
    pre = np.asarray(im).astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255.0
    ch = [np.asarray(Image.fromarray(pre[..., i]).resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.BOX)) for i in range(4)]
    a = ch[3] / 255.0
    rgb = np.stack(ch[:3], 2) / np.maximum(a, 1e-3)[..., None] * boost
    return np.pad(np.clip(rgb, 0, 255), ((1, 1), (1, 1), (0, 0))), np.pad(a, 1)


# --------------------------------------------------------------- graffiti


def spray(words, face, tall, fill, line, shine, seed, slant=0.18, drip=0.5, back=None):
    """A sprayed piece: fat overlapping letters, an outline, a glint, drips."""
    rnd = random.Random(seed)
    f = ImageFont.truetype(os.path.join(FONTS, face), tall * 4)
    W, H = 4 * 260, 4 * 60
    big = np.full((H // 4, W // 4), NONE, np.uint8)
    x = 40
    for n, ch in enumerate(words):
        im = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(im)
        up = rnd.uniform(-1, 1) * tall * 0.3
        d.text((x, H * 0.72 + up), ch, font=f, fill=255, anchor="ls", stroke_width=max(2, tall // 3), stroke_fill=255)
        im = im.rotate(rnd.uniform(-7, 7), center=(x + tall, H * 0.6), resample=Image.BILINEAR)
        im = im.transform((W, H), Image.AFFINE, (1, slant, -slant * H * 0.72, 0, 1, 0), Image.BILINEAR)
        body = np.asarray(im.resize((W // 4, H // 4), Image.BOX)) > 120
        p = np.pad(body, 1)
        ring = (p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2] | p[2:, 2:] | p[:-2, 2:] | p[2:, :-2] | p[:-2, :-2]) & ~body
        big[ring] = C[line]
        ys = np.nonzero(body.any(1))[0]
        if len(ys):
            for y in ys:
                t = (y - ys[0]) / max(1, len(ys) - 1)
                k = min(len(fill) - 1, int(t * len(fill) + ((y % 2) * 0.22)))
                big[y][body[y]] = C[fill[k]]
            top = body & ~np.roll(body, 1, 0) & (np.roll(body, 1, 1))
            big[np.roll(top, 1, 0) & body] = C[shine]
        x += int(f.getlength(ch) + tall * 0.55)
    if drip > 0:
        ys, xs = np.nonzero(big != NONE)
        for _ in range(int(len(words) * drip) + 1):
            c = rnd.choice(list(xs))
            y = ys[xs == c].max()
            big[y:min(big.shape[0], y + rnd.randint(3, 8)), c] = C[line] if rnd.random() < 0.5 else C[fill[-1]]
    if back:                                                                  # a cloud of overspray behind it
        ys, xs = np.nonzero(big != NONE)
        for _ in range(9):
            cx, cy, r = rnd.uniform(xs.min(), xs.max()), rnd.uniform(ys.min(), ys.max()), rnd.uniform(5, 9)
            Y, X = np.ogrid[:big.shape[0], :big.shape[1]]
            on = (np.hypot(X - cx, Y - cy) < r) & (big == NONE) & (((X + Y) % 2 == 0) | (np.hypot(X - cx, Y - cy) < r - 2.5))
            big[on] = C[back]
    return trim(big)


def scrawl(words, col, seed, tall=9):
    """A quick line in marker."""
    rnd = random.Random(seed)
    f = ImageFont.truetype(os.path.join(FONTS, "Exo2-Italic.ttf"), tall * 4)
    im = Image.new("L", (1200, 240), 0)
    d = ImageDraw.Draw(im)
    x = 30
    for ch in words:
        d.text((x, 130 + rnd.uniform(-1, 1) * tall * 0.35), ch, font=f, fill=255, anchor="ls", stroke_width=2)
        x += f.getlength(ch) + 3
    im = im.rotate(rnd.uniform(1, 4), resample=Image.BILINEAR)
    a = np.asarray(im.resize((300, 60), Image.BOX)) > 95
    out = np.full(a.shape, NONE, np.uint8)
    out[a] = C[col]
    return trim(out)


def stencil(draw, w, h, col):
    """A stencil: draw(ImageDraw) in white at 4 px a cell."""
    im = Image.new("L", (w * 4, h * 4), 0)
    draw(ImageDraw.Draw(im))
    a = np.asarray(im.resize((w, h), Image.BOX)) > 120
    out = np.full(a.shape, NONE, np.uint8)
    out[a] = C[col]
    rnd = np.random.default_rng(w * h)
    out[(rnd.random(a.shape) < 0.05) & a] = NONE
    return trim(out)


def _skull(d):
    d.ellipse((20, 8, 132, 112), fill=255)
    d.rectangle((48, 96, 104, 136), fill=255)
    for x in (40, 84):
        d.ellipse((x, 48, x + 30, 82), fill=0)
    d.polygon(((76, 84), (68, 100), (84, 100)), fill=0)
    for x in (58, 74, 90):
        d.rectangle((x, 112, x + 4, 136), fill=0)


def _eye(d):                                                                  # the swarm's eye, struck out
    d.ellipse((8, 40, 168, 120), fill=255)
    d.ellipse((58, 48, 118, 112), fill=0)
    d.ellipse((78, 50, 98, 110), fill=255)
    d.line((14, 144, 162, 16), fill=0, width=22)
    d.line((14, 144, 162, 16), fill=255, width=11)


def _fist(d):
    d.rounded_rectangle((40, 48, 116, 112), 14, fill=255)
    for k in range(4):
        d.rounded_rectangle((38 + k * 20, 16, 55 + k * 20, 66), 7, fill=255)
        d.line((56 + k * 20, 24, 56 + k * 20, 62), fill=0, width=4)
    d.rounded_rectangle((26, 60, 74, 82), 9, fill=255)
    d.line((30, 84, 80, 84), fill=0, width=4)
    d.rectangle((52, 112, 104, 152), fill=255)


def _pick(d):                                                                 # crossed picks under a star
    for s in (1, -1):
        c = 80
        d.line((c - s * 46, 148, c + s * 40, 40), fill=255, width=11)
        d.arc((c + s * 38 - 56, 24, c + s * 38 + 56, 120), 200 if s > 0 else 235, 305 if s > 0 else 340, fill=255, width=12)
    d.polygon([(80 + math.sin(a) * r, 26 - math.cos(a) * r) for a, r in ((k * math.pi / 5, 22 if k % 2 == 0 else 9) for k in range(10))], fill=255)


def _rocket(d):
    d.polygon(((80, 6), (108, 60), (108, 112), (52, 112), (52, 60)), fill=255)
    d.ellipse((68, 48, 92, 72), fill=0)
    d.polygon(((52, 84), (26, 128), (52, 118)), fill=255)
    d.polygon(((108, 84), (134, 128), (108, 118)), fill=255)
    d.polygon(((62, 118), (98, 118), (80, 156)), fill=255)


FAST, FAT = "Exo2-Italic.ttf", "Rajdhani-Bold.ttf"
PIECES = {
    # who sprays it: anywhere; under the Concord; in Clan country; where outlaws run things
    "any": [
        lambda: spray("DRIFT", FAST, 17, ("pink", "coral", "yellow"), "black", "white", 3, back="violet"),
        lambda: spray("VOID", FAT, 21, ("cyan", "sky", "violet"), "black", "white", 5),
        lambda: spray("KEPLR", FAST, 15, ("lime", "green", "teal"), "black", "white", 8, back="navy"),
        lambda: spray("ZERO G", FAST, 14, ("white", "ice", "sky"), "navy", "white", 12),
        lambda: spray("BELT KIDS", FAST, 11, ("yellow", "orange", "red"), "black", "white", 15),
        lambda: spray("ORE", FAT, 22, ("orange", "coral", "pink"), "plum", "yellow", 19, back="teal"),
        lambda: spray("LOST", FAST, 17, ("lilac", "violet", "plum"), "black", "white", 23),
        lambda: spray("9-LIVES", FAST, 13, ("coral", "pink", "violet"), "black", "white", 27),
        lambda: scrawl("gravity is a lie", "white", 1), lambda: scrawl("call your mother", "yellow", 2), lambda: scrawl("Juno was here", "cyan", 3),
        lambda: scrawl("who ate my rations", "pink", 4), lambda: scrawl("look up", "lime", 5), lambda: scrawl("sell high dig deep", "orange", 6),
        lambda: stencil(_rocket, 40, 40, "white"), lambda: stencil(_eye, 44, 40, "red"), lambda: stencil(_pick, 40, 40, "yellow")],
    "concord": [
        lambda: spray("NO TOLLS", FAST, 13, ("white", "silver"), "red", "white", 31),
        lambda: spray("FREE BELT", FAST, 12, ("yellow", "orange"), "black", "white", 33),
        lambda: scrawl("the Senate eats first", "red", 7), lambda: scrawl("customs owes me a ship", "yellow", 8),
        lambda: stencil(_fist, 40, 40, "red")],
    "rust": [
        lambda: spray("OUR ROCK", FAST, 14, ("orange", "red", "maroon"), "black", "yellow", 41),
        lambda: spray("HOLD FAST", FAST, 12, ("cream", "orange", "rust"), "bark", "white", 43, back="maroon"),
        lambda: scrawl("no kings no tolls", "orange", 9), lambda: scrawl("share the ale", "yellow", 10), lambda: stencil(_fist, 40, 40, "orange")],
    "outlaw": [
        lambda: spray("SNITCH", FAST, 14, ("red", "maroon"), "black", "coral", 51),
        lambda: spray("PAY UP", FAST, 15, ("lime", "green"), "black", "white", 53),
        lambda: scrawl("debts float", "red", 11), lambda: scrawl("no badges past here", "white", 12), lambda: stencil(_skull, 40, 40, "white"),
        lambda: stencil(_skull, 40, 40, "red")],
}


# --------------------------------------------------------------- the sheet


def emblem(slug):
    """The emblem off a shop's sign (shop_signs.py): the left end of it."""
    g, col, glow = model("vx_sg_" + slug)
    g = g[2:2 + 58].copy()
    g[:, :, :7] = 0
    return trim(ink(*shoot(g, col, glow, 0.0, 0.05, 46, 46, boost=1.1)))


def pictures():
    out = {}
    data = json.load(open(os.path.join(REPO, "godot", "content.json")))
    for h in data["HULLS"]:
        n = "vx_ship_" + h["key"]
        if os.path.exists(os.path.join(VX, n + ".json")):
            g, col, glow = model(n)
            out["ship:" + h["key"]] = trim(ink(*shoot(g, col, glow, math.radians(28), math.radians(33), 92, 52), edge="black"))
    for p in sorted(glob.glob(os.path.join(VX, "vx_int_food_*.json"))):
        n = os.path.basename(p)[:-5]
        out["food:" + n[12:]] = trim(ink(*shoot(*model(n), math.radians(20), math.radians(38), 50, 44), edge="black"))
    guns = json.load(open(os.path.join(UI, "guns.json")))
    for i, k in enumerate(guns["names"]):
        x, y = i % guns["cols"] * guns["w"], i // guns["cols"] * guns["h"]
        out["gun:" + k] = trim(ink(*photo(os.path.join(UI, "guns.png"), 92, 40, (x, y, x + guns["w"], y + guns["h"]), 1.25), edge="black"))
    for p in sorted(glob.glob(os.path.join(REPO, "godot", "assets", "cast", "*.png"))):
        out["face:" + os.path.basename(p)[:-4]] = trim(ink(*photo(p, 58, 58, None, 1.08)))
    named = open(os.path.join(REPO, "godot", "src", "onfoot", "bosses.gd")).read()     # the named outlaws, by the helmet they wear
    for k in re.findall(r'"name": .*?"set": "(\w+)"', named):
        out["bill:" + k] = trim(ink(*shoot(*model("vx_chr_helmet_" + k), math.radians(62), math.radians(12), 52, 46), edge="black"))
    import shop_signs
    for row in shop_signs.SIGNS:
        s = shop_signs.slug(shop_signs.full_name(row[0]))
        out["shop:" + s] = emblem(s)
    for who, fs in PIECES.items():
        for i, f in enumerate(fs):
            out["tag:%s:%d" % (who, i)] = f()
    return out


SIZES = {5: "Rajdhani-Bold.ttf", 7: "Rajdhani-Bold.ttf", 9: "Rajdhani-Bold.ttf", 12: "Rajdhani-Bold.ttf", 16: "Rajdhani-Bold.ttf", 21: "Rajdhani-Bold.ttf"}
CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:;!?'\"-+&/%()#*"


def credit(cap):
    """The credits sign (tools/credit_sign.py) in cells, drawn by rule so its
    box stays open at the smallest height. As tall as the letters."""
    s = max(1, round(cap * 0.15))
    arm = max(1, round(cap * 0.24))                 # the long lines past the box
    wide = max(3 * s, round(cap * 0.56))
    a = np.full((cap + 2, wide + 2 * s), NONE, np.uint8)
    white = C["white"]
    a[arm:cap, s:2 * s] = white                     # left side, on down
    a[0:cap - arm, wide:wide + s] = white           # right side, on up
    a[arm:arm + s, s:] = white
    a[cap - arm - s:cap - arm, :wide + s] = white
    return a


def letters(cap, face):
    """Every letter cap cells high: {char: cells}, all as tall as the tallest."""
    path = os.path.join(FONTS, face)
    size = cap
    while True:
        f = ImageFont.truetype(path, size)
        b = f.getbbox("H")
        if b[3] - b[1] >= cap:
            break
        size += 1
    out = {}
    for ch in CHARS:
        w = int(math.ceil(f.getlength(ch))) + 4
        im = Image.new("L", (w, cap + 8), 0)
        ImageDraw.Draw(im).text((2, 2 - b[1]), ch, font=f, fill=255)
        a = np.asarray(im) > (105 if cap < 9 else 118)
        xs = np.nonzero(a.any(0))[0]
        a = a[2:2 + cap + 2, xs[0]:xs[-1] + 1] if len(xs) else np.zeros((cap + 2, 1), bool)
        out[ch] = np.where(a, C["white"], NONE).astype(np.uint8)
    out["₢"] = credit(cap)
    return out


def add_credit():
    """Put only the credits sign on the finished sheet, in a row at the foot."""
    man = json.load(open(os.path.join(UI, "adverts.json")))
    img = np.asarray(Image.open(os.path.join(UI, "adverts.png")).convert("RGBA"))
    at = {k: v for k, v in man["at"].items() if not k.endswith(":₢")}
    foot = max(v[1] + v[3] for v in at.values())
    row = np.zeros((max(SIZES) + 3, img.shape[1], 4), np.uint8)
    x = 0
    for cap in SIZES:
        a = credit(cap)
        h, w = a.shape
        row[1:1 + h, x:x + w, 0] = np.where(a == NONE, 0, a)
        row[1:1 + h, x:x + w, 3] = np.where(a == NONE, 0, 255)
        at["abc:%d:₢" % cap] = [x, foot + 1, w, h]
        x += w + 1
    Image.fromarray(np.vstack([img[:foot], row]), "RGBA").save(os.path.join(UI, "adverts.png"))
    json.dump({"at": {k: at[k] for k in sorted(at)}}, open(os.path.join(UI, "adverts.json"), "w"), separators=(",", ":"))


def sheet():
    out = pictures()
    for cap, face in SIZES.items():
        for ch, a in letters(cap, face).items():
            out["abc:%d:%s" % (cap, ch)] = a
    W = 1024
    order = sorted(out, key=lambda k: (-out[k].shape[0], k))
    at, x, y, row = {}, 0, 0, 0
    for k in order:
        h, w = out[k].shape
        if x + w + 1 > W:
            x, y, row = 0, y + row + 1, 0
        at[k] = [x, y, w, h]
        x, row = x + w + 1, max(row, h)
    img = np.zeros((y + row, W, 4), np.uint8)
    for k, (x, y, w, h) in at.items():
        a = out[k]
        img[y:y + h, x:x + w, 0] = np.where(a == NONE, 0, a)
        img[y:y + h, x:x + w, 3] = np.where(a == NONE, 0, 255)
    Image.fromarray(img, "RGBA").save(os.path.join(UI, "adverts.png"))
    json.dump({"at": {k: at[k] for k in sorted(at)}}, open(os.path.join(UI, "adverts.json"), "w"), separators=(",", ":"))
    print("sheet", img.shape, len(at))


def main():
    what = sys.argv[1:] or ["frames", "pictures"]
    if "frames" in what:
        frames()
    if "pictures" in what:
        sheet()
    if "credit" in what:
        add_credit()


if __name__ == "__main__":
    main()
