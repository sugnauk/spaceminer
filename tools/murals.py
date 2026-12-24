#!/usr/bin/env python3
"""What goes up on walls after your deeds (godot/src/art/aftermath.gd): murals
of the bosses you beat and of you, whole scenes painted like the loading
screens; campaign posters somebody has been at with a spray can; and the
pictures that stand in memorials.

    python3 tools/murals.py [name ...] [--quick] [--paint]

Writes godot/assets/posters/<name>.webp:

  mural_<boss>       a named outlaw (bosses.gd TABLE), in the body you fought
  you_<deed>_back    the scene behind you and
  after_<deed>       a poster put up after something you did
  you_<deed>_front   what stands before you, with the words: the game puts
                     your own likeness in between
  spoiled_<poster>   a poster of posters_ads.py, sprayed over
  mem_<who>          the picture in a memorial

A mural is a scene of the game's own models rendered with Blender, a
sky behind it, a title cut out of voxels and lines of lettering, all
of it brushed on to the wall. The bosses stand as their duel poses them:
godot/tools/pose_dump.gd writes the pose, so Godot has to be on the path.
Scenes and wording are in mural_scenes.py.

--paint keeps the last render (art/brand/posters/) and redoes only the paint;
--quick renders small and rough. Needs what posters.py needs. A new one: a
scene and its rows in mural_scenes.py, its name in a table below, run this, then import with lossy compression
like the other posters (docs/SYSTEMS.md).
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import posters as S  # noqa: E402
import posters_ads as A  # noqa: E402
import graffiti as G  # noqa: E402
from mural_scenes import FRONT, SCENES, WORDS  # noqa: E402

A.S = S
W, H = MURAL = (1212, 1400)      # a mural is painted this big
OUT_W = 768
RIM = 46                         # bare wall round the paint


def paper(size, rim):
    """The next picture is this big, with this much kept clear round it."""
    global W, H, RIM
    W, H = size
    RIM = rim

# ----------------------------------------------------------------- lettering


def cut_title(name):
    """The big words as a block of voxels, like the title of the game."""
    lines = WORDS[name][0]
    M = S.V.M
    rows = []
    for text, tall, face, side, edge in lines:
        f = S.P.exo(200)
        bb = f.getbbox(text)
        im = Image.new("L", (bb[2] - bb[0] + 40, bb[3] - bb[1] + 40), 0)
        ImageDraw.Draw(im).text((20 - bb[0], 20 - bb[1]), text, font=f, fill=255)
        k = 2 * tall / (bb[3] - bb[1])
        a = np.asarray(im.resize((int(im.width * k), int(im.height * k)), Image.BOX)) > 118
        rows.append((np.pad(a, 5)[::-1].T, face, side, edge))
    wide = max(a.shape[0] for a, *_ in rows)
    S.RES = (1400, 760)
    S.stage((0.10, 0.10, 0.14))
    from scipy.ndimage import binary_dilation as grow
    z = 0.0
    for a, face, side, edge in rows[::-1]:            # each line as wide as the widest
        g = np.zeros((*a.shape, 18), np.uint8)
        back = grow(a, iterations=4)
        g[back, 0:5] = M["umbra_black"]
        g[back & ~grow(a, iterations=2), 4] = M[edge]
        g[a, 5:17] = M[side]
        g[a, 17] = M[face]
        g[a & ~grow(~a, iterations=1), 17] = M[face]
        k = wide / a.shape[0]
        ob = S.B.fast_mesh(g, "word")
        ob.rotation_euler = (math.radians(90), 0, 0)
        ob.scale = (k, k, k)
        ob.location = (0, 0, z + a.shape[1] * k / 2)
        z += (a.shape[1] - 8) * k
    span = max(wide, z * 1400 / 760) * 1.10
    d = span * 70 / 36
    mid = (0, 0, z / 2 + 2)
    S.B.light_area((-wide * 0.4, -wide * 0.9, z + wide * 0.5), mid, wide * 0.7, 13.0 * wide * wide, (1, 0.98, 0.95))
    S.B.light_area((wide * 0.7, -wide * 0.3, -wide * 0.2), mid, wide * 0.4, 6.0 * wide * wide, (1, 0.6, 0.5))
    S.B.camera((-d * 0.07, -d, z / 2 - d * 0.13), mid, lens=70)
    S.B.OUT = S.KEEP
    S.B.render("title_" + name, glow=0.25)


def lettering(im, name, foot):
    """The title over its own shadow, the line above it, the lines below."""
    _cut, over, under, ink, dark, _c = WORDS[name]
    t = Image.open(os.path.join(S.KEEP, "title_%s.png" % name)).convert("RGBA")
    t = t.crop(t.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
    wide = W - 2 * RIM - 76
    t = S.P.bloom(t.resize((wide, t.height * wide // t.width), Image.LANCZOS), 0.92, (4, 14), 0.35)
    fonts = [S.fit(S.P.raj, line, W - 2 * RIM - 130, 58) for line in under]
    y = foot - sum(f.size + 4 for f in fonts) - t.height - 16
    s = Image.new("L", im.size, 0)
    s.paste(t.getchannel("A"), (RIM + 38, y))
    s = s.filter(ImageFilter.MaxFilter(15)).resize((W // 4, H // 4)).filter(ImageFilter.GaussianBlur(9)).resize((W, H)).point(lambda v: int(v * 0.86))
    im.paste(Image.new("RGBA", im.size, dark + (255,)), (0, 0), s)
    im.alpha_composite(t, (RIM + 38, y))
    S.TUBES[:] = []
    f = S.fit(S.P.raj, over, W - 2 * RIM - 200, 52)
    S.words(im, over, f, W / 2, y - f.size + 2, ink, dark, 4)
    y += t.height + 12
    for line, f in zip(under, fonts):
        S.words(im, line, f, W / 2, y, ink, dark, 4)
        y += f.size + 4
    return im


# ------------------------------------------------------------------- paint


def render(name, scene):
    S.RES = (W, H)
    air = scene()
    S.B.OUT = S.KEEP
    S.B.render(name, glow=0.35)
    if air:
        import brand_scenes as BS
        S.B.OUT, keep = S.KEEP, S.B.OUT
        BS.depth(name, *air)
        S.B.OUT = keep


def sky(name):
    """What is behind the scene: a graded sky, stars, a planet."""
    _s, stops, planet, stars, _haze, _ring, _sparks = SCENES[name]
    im = S.P.vgrad(W, H, stops).convert("RGBA")
    rng = np.random.default_rng(4)
    dr = ImageDraw.Draw(im)
    for _ in range(stars):
        x, y, s = rng.uniform(0, W), rng.uniform(0, H * 0.62) ** 1.0, rng.integers(1, 4)
        dr.rectangle([x, y, x + s, y + s], fill=(255, 255, 255, 255))
    if planet:
        pic, x, y, d, tint, mix = planet
        p = S.P.render(pic)
        p = p.crop(p.getbbox()).resize((d, d), Image.LANCZOS)
        a = np.asarray(p).astype(np.float32)
        a[..., :3] = a[..., :3] * (1 - mix) + np.array(tint) * mix * (0.35 + 0.65 * a[..., :3].mean(2, keepdims=True) / max(1.0, float(np.quantile(a[..., :3], 0.97))))
        halo = Image.new("L", (W // 4, H // 4), 0)
        ImageDraw.Draw(halo).ellipse([(x * W - d * 0.56) / 4, (y * H - d * 0.56) / 4, (x * W + d * 0.56) / 4, (y * H + d * 0.56) / 4], fill=150)
        im.alpha_composite(G.flat(halo.filter(ImageFilter.GaussianBlur(20)).resize((W, H), Image.BICUBIC), tint))
        lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        lay.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), (int(x * W - d / 2), int(y * H - d / 2)))
        im.alpha_composite(lay)
    return im


def scene(name, pic):
    """The render in its own air, before its sky."""
    top, foot, k = SCENES[name][4]
    r = Image.open(os.path.join(S.KEEP, pic + ".png")).convert("RGBA").resize((W, H), Image.LANCZOS)
    d = Image.open(os.path.join(S.KEEP, pic + "_d.png")).convert("L").resize((W, H), Image.LANCZOS)
    m = (np.asarray(d).astype(np.float32)[..., None] / 255) ** 0.9 * k
    a = np.asarray(r).astype(np.float32).copy()
    a[..., :3] = a[..., :3] * (1 - m) + np.asarray(S.P.vgrad(W, H, [(0, top), (1, foot)])).astype(np.float32) * m
    im = sky(name)
    im.alpha_composite(S.P.bloom(Image.fromarray(a.astype(np.uint8), "RGBA"), 0.80, (5, 18, 50), 0.6))
    return im


def sparks(im, name, sd=2):
    col, n = SCENES[name][6]
    rng = np.random.default_rng(sd)
    m = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(m)
    for _ in range(n):
        x, y, s = rng.uniform(0, W), H * rng.uniform(0.05, 0.95), rng.choice([2, 3, 3, 4, 6])
        dr.rectangle([x, y, x + s, y + s], fill=int(rng.uniform(120, 255)))
    return S.light(im, m, col, tuple(int(v * 0.5 + 127) for v in col), 0.5, (3, 9, 20))


def brushed(sd):
    """The shape a mural has on the wall: broad strokes to a rough edge, runs
    of paint under it and flecks round it."""
    rng = np.random.default_rng(sd)
    m = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(m)
    foot = H - 104
    y = RIM
    while y < foot - 8:
        h = rng.uniform(16, 44)
        dr.rounded_rectangle([RIM - rng.uniform(0, 26), y, W - RIM + rng.uniform(0, 26), min(foot, y + h + 5)], 7, fill=255)
        y += h
    dr.rectangle([RIM + 6, RIM, W - RIM - 6, foot - 4], fill=255)
    m = G.drips(m, 26, sd, 88)
    dr = ImageDraw.Draw(m)
    for _ in range(120):
        side = rng.integers(2)
        x = rng.uniform(4, RIM) if side else W - rng.uniform(4, RIM)
        r = rng.uniform(1, 4.5)
        yy = rng.uniform(20, H - 70)
        dr.ellipse([x - r, yy - r, x + r, yy + r], fill=255)
    return m


def out(im, name, sd, shape=None, worn=0.16):
    """On to the wall: cut to its brushed shape, the wall coming through where
    it is worn, scaled down whole so layers painted apart still fit."""
    a = np.asarray(im).copy().astype(np.float32)
    n = G.noise(W, H, 5, sd) * 0.5 + G.noise(W, H, 44, sd + 1) * 0.5
    a[..., 3] *= np.clip(1.06 - np.clip((n - 0.66) * 3.4, 0, 1) * worn, 0, 1)
    if shape is not None:
        a[..., 3] *= np.asarray(shape).astype(np.float32) / 255
    im = Image.fromarray(a.astype(np.uint8), "RGBA").resize((OUT_W, OUT_W * H // W), Image.LANCZOS)
    im.save(os.path.join(S.OUT, name + ".webp"), quality=90)
    print("painted", name, im.size)


def tube_edge(im, name, sd):
    """A line of neon run round the paint, in two lengths, on the wall itself."""
    c = G.CAN[WORDS[name][5]]
    rng = np.random.default_rng(sd)
    m = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(m)
    a, b = RIM - 14, H - 92
    g = rng.uniform(0.25, 0.4)
    dr.line([(a, H * g), (a, a), (W * (0.5 + g), a)], fill=255, width=9, joint="curve")
    dr.line([(W - a, H * (1 - g)), (W - a, b), (W * (0.5 - g), b)], fill=255, width=9, joint="curve")
    return S.light(im, m, c, tuple(int(v * 0.25 + 190) for v in c), 1.0, (5, 14, 34))


def boss(key):
    paper(MURAL, 46)
    name = "mural_" + key
    if not S.PAINT:
        render(name, SCENES[key][0])
        cut_title(key)
    sd = sum(map(ord, key))
    im = S.P.vignette(sparks(scene(key, name), key), 0.34)
    S.shade(im, (0, H - 700, W, 700), WORDS[key][4], 0.92, "b")
    im = lettering(im, key, H - 128)
    a = np.asarray(im).copy()
    a[..., 3] = np.asarray(brushed(sd))
    out(tube_edge(Image.fromarray(a, "RGBA"), key, sd), name, sd)


def you(key):
    paper(MURAL, 46)
    if not S.PAINT:
        render("you_%s_back" % key, SCENES[key][0])
        render("you_%s_front" % key, FRONT)
        cut_title(key)
    sd = sum(map(ord, key))
    im = S.P.vignette(sparks(scene(key, "you_%s_back" % key), key), 0.30)
    a = np.asarray(im).copy()
    shape = brushed(sd)
    a[..., 3] = np.asarray(shape)
    out(tube_edge(Image.fromarray(a, "RGBA"), key, sd), "you_%s_back" % key, sd)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.alpha_composite(S.P.bloom(Image.open(os.path.join(S.KEEP, "you_%s_front.png" % key)).convert("RGBA").resize((W, H), Image.LANCZOS), 0.8, (5, 16, 40), 0.5))
    S.shade(im, (0, H - 560, W, 560), WORDS[key][4], 0.94, "b")
    out(lettering(im, key, H - 128), "you_%s_front" % key, sd, shape)


def framed(key, name, size, small, tubes):
    """The same kind of picture as a poster behind glass."""
    paper(size, 12)
    if not S.PAINT:
        render(name, SCENES[key][0])
        cut_title(key)
    im = S.P.vignette(sparks(scene(key, name), key), 0.34)
    n = int(H * 0.5)
    S.shade(im, (0, H - n, W, n), WORDS[key][4], 0.92, "b")
    im = lettering(im, key, H - 26)
    if key in MEMORIALS:                       # the black ribbon over one corner
        dr = ImageDraw.Draw(im)
        dr.polygon([(W - 300, 0), (W - 190, 0), (W, 190), (W, 300)], fill=(8, 8, 12, 255))
        for a in (290, 200):
            dr.line([(W - a, 0), (W, a)], fill=(196, 160, 90, 255), width=4)
    S.neon_frame(im.convert("RGB").resize(small, Image.LANCZOS), *tubes).save(os.path.join(S.OUT, name + ".webp"), quality=90)
    print("painted", name)


def poster(key):
    framed(key, key, (768, 1536), (384, 768), A.TUBES[POSTERS[key]])


def memorial(key):
    framed(key, "mem_" + key, (900, 1172), (512, 667), ((255, 190, 90), A.TUBES[MEMORIALS[key]][0]))


YOU = ["home", "lure", "trade", "light"]
BOSSES = ["ivy", "dax", "tinman", "vesna", "king", "keeper", "malo", "vale", "marshal", "greenwing", "thorn", "warden", "worm", "hill", "kraken", "ray", "stilt", "crab"]      # and the giants, by giants.gd KINDS
SPOILED = {                      # picture: (the poster under it, what is sprayed over it, its paint, more of it)
    "vote_concord_3": ("vote_concord_3", "WHAT WAS|IN THE|VAULT?", "lime", [("20 YEARS IN A BOX", 0.80, 0.90, 4, "pink"), ("ASK HOLT", 0.52, 0.10, 6, "cyan")]),
    "lit_concord_3": ("vote_concord_3", "SHE READ|IT ALL|OUT", "yellow", [("STEER BY IT", 0.80, 0.90, 4, "cyan"), ("HIGHBANK", 0.52, 0.10, 6, "pink")]),
}
MEMORIALS = {"roake": "violet", "corran": "ember", "fenn": "teal", "marr": "blood", "teague": "gold", "sorrel": "deep"}     # who: the other light of its frame
POSTERS = {"after_home": "violet", "after_bells": "deep", "after_nolight": "blood", "after_light": "gold"}      # new ones, and their light (posters_ads.py AFTER)


def tube(im, mask, col, power=1.0):
    c = G.CAN[col]
    return S.light(im, mask, c, tuple(int(v * 0.25 + 190) for v in c), power, (6, 18, 52))


def sprayed(im, m, col):
    """Letters somebody sprayed over a poster, still wet."""
    lay = G.flat(m.filter(ImageFilter.GaussianBlur(7)).point(lambda v: int(v * 0.6)), (10, 14, 10))
    lay.alpha_composite(G.flat(m.filter(ImageFilter.MaxFilter(9)), (12, 14, 20)))
    core = np.asarray(tube(lay, m, col, 0.45)).copy()
    core[np.asarray(m) > 128] = (*G.CAN[col], 255)
    im.alpha_composite(Image.fromarray(core, "RGBA"))


def spoiled(key):
    """The poster still hangs, but nobody reads it now."""
    under, text, col, more = SPOILED[key]
    im = Image.open(os.path.join(S.OUT, under + ".webp")).convert("RGBA")
    face = np.asarray(im.getchannel("A"))
    w, h = im.size
    for t, wide, y, turn, c in more:
        m = Image.new("L", (w * 2, h * 2), 0)
        f = S.fit(lambda s: G.font("sedgwick-ave-display", s), t, w * 2 * wide, 150)
        bb = f.getbbox(t)
        lay = Image.new("L", (w * 2, 400), 0)
        ImageDraw.Draw(lay).text((w - (bb[0] + bb[2]) / 2, 200 - (bb[1] + bb[3]) / 2), t, font=f, fill=255, stroke_width=2)
        m.paste(lay.rotate(turn, Image.BICUBIC), (0 if wide > 0.6 else int((0.5 - wide / 2) * w), int(h * 2 * y) - 200))
        sprayed(im, G.drips(m, 4, 3, 70).resize((w, h), Image.LANCZOS), c)
    m = Image.new("L", (w * 2, h * 2), 0)
    dr = ImageDraw.Draw(m)
    for i, t in enumerate(text.split("|")):
        f = S.fit(lambda s: G.font("permanent-marker", s), t, w * 2 - 260, 330)
        bb = f.getbbox(t)
        dr.text((w - (bb[0] + bb[2]) / 2 + (i % 2 * 40 - 20), h * 2 * (0.24 + 0.215 * i) - bb[1]), t, font=f, fill=255)
    sprayed(im, G.drips(m, 14, 5, 170).rotate(5, Image.BICUBIC).resize((w, h), Image.LANCZOS), col)
    a = np.asarray(im).copy()
    a[..., 3] = np.maximum(a[..., 3] * (face > 0), face)
    Image.fromarray(a, "RGBA").save(os.path.join(S.OUT, "spoiled_" + key + ".webp"), quality=90)
    print("painted spoiled_" + key)


ALL = {}
for table, fn, pre in ((BOSSES, boss, "mural_"), (YOU, you, "you_"), (POSTERS, poster, ""), (SPOILED, spoiled, "spoiled_"), (MEMORIALS, memorial, "mem_")):
    for key_ in table:
        ALL[pre + key_] = (fn, key_)

if __name__ == "__main__":
    os.makedirs(S.KEEP, exist_ok=True)
    for nm in [a for a in sys.argv[1:] if not a.startswith("--")] or list(ALL):
        ALL[nm][0](ALL[nm][1])
