#!/usr/bin/env python3
"""What goes up on walls after your deeds (godot/src/art/aftermath.gd): murals
of the bosses you beat, the painted parts of the mural of you, campaign posters
somebody has been at with a spray can, and the pictures that stand in memorials.

    python3 tools/murals.py [name ...] [--quick] [--paint]

Writes godot/assets/posters/<name>.webp:

  mural_<boss>       a named outlaw (bosses.gd TABLE) in the armour they wore
  you_<deed>_back    behind you and
  you_<deed>_front   before you: the game paints your own likeness in between
  spoiled_<poster>   a poster of posters_ads.py, sprayed over
  mem_<who>          the picture in a memorial, a face of assets/cast

--paint keeps the last render (art/brand/posters/) and redoes only the paint.
Needs what posters.py needs. A new one: a row below, run this, then import with
lossy compression like the other posters (docs/SYSTEMS.md).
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

W, H = 1180, 1240                # a mural is painted this big
OUT_W = 640
FIG = 860                        # the figure on it is this high
FOOT = 1010                      # and ends here
# paint for the figure, dark to light, then the cloud, the neon and the words
COATS = {
    "blood": (["black", "plum", "red", "orange", "yellow", "white"], "teal", "cyan", ("yellow", "red")),
    "forge": (["black", "navy", "plum", "red", "orange", "cream"], "yellow", "orange", ("white", "orange")),
    "night": (["black", "navy", "violet", "pink", "orange", "cream"], "blue", "pink", ("cyan", "pink")),
    "home": (["navy", "plum", "violet", "pink", "orange", "cream"], "teal", "yellow", ("yellow", "orange")),
}
TONES = [0.0, 0.16, 0.36, 0.58, 0.78, 0.92]      # where on the way from dark to light each coat starts

BOSSES = {                       # boss: (armour, coat, words, turned)
    "ivy": ("oni", "blood", "DUG HER OWN", -80),
    "tinman": ("colossus", "forge", "SCRAP NOW", -102),
}
YOU = {                          # deed: (coat, words)
    "home": ("home", "BROUGHT HER HOME"),
}
SPOILED = {                      # poster: (what is sprayed over it, its paint)
    "vote_concord_3": ("WHAT WAS|IN THE|VAULT?", "lime"),
}
MEMORIALS = {                    # who: (name, the line under it, light)
    "roake": (["SELA", "ROAKE"], "SHE HEARD IT FIRST", "violet"),
}


def tube(im, mask, col, power=1.0):
    c = G.CAN[col]
    return S.light(im, mask, c, tuple(int(v * 0.25 + 190) for v in c), power, (6, 18, 52))


def dots(size, col, sd):
    """Print dots that fade out from one corner."""
    w, h = size
    m = Image.new("L", size, 0)
    dr = ImageDraw.Draw(m)
    for j in range(0, h, 22):
        for i in range(0, w, 22):
            x = i + (j // 22 % 2) * 11
            r = 9.5 * max(0.0, 1 - math.hypot((x - w * 0.80) / w, (j - h * 0.24) / h) * 1.7)
            if r > 1:
                dr.ellipse([x - r, j - r, x + r, j + r], fill=200)
    return G.flat(m, G.CAN[col])


def back(coat, sd):
    """The wall behind the figure: a cloud of paint with rays and dots in it, a
    ring of light."""
    tones, cloud, neon, _ink = COATS[coat]
    im = G.splat((W, H), (290, 300, W - 290, 880), G.CAN[cloud], sd, 44)
    al = im.getchannel("A")
    on = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dr = ImageDraw.Draw(on)
    cx, cy = W / 2, 520
    for k in range(20):
        a = math.tau * k / 20 + 0.1
        dr.polygon([(cx, cy)] + [(cx + math.cos(a + e) * W, cy + math.sin(a + e) * W) for e in (-0.075, 0.075)], fill=G.CAN[tones[1]] + (96,))
    on.alpha_composite(dots((W, H), tones[0], sd))
    low = np.linspace(0, 1, H)[:, None] ** 2 * 190      # darker towards the foot
    on.alpha_composite(G.flat(Image.fromarray(np.repeat(low, W, 1).astype(np.uint8), "L"), G.CAN[tones[0]]))
    on.putalpha(Image.fromarray((np.asarray(on.getchannel("A")).astype(int) * np.asarray(al) // 255).astype(np.uint8), "L"))
    im.alpha_composite(on)
    for r, w, c in ((400, 24, neon), (352, 8, tones[3])):
        ring = Image.new("L", (W, H), 0)
        ImageDraw.Draw(ring).ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=w)
        im = tube(im, G.drips(ring, 5, sd + w, 120) if w > 10 else ring, c, 0.9)
    return im


def front(words, coat, sd):
    """The words across the foot of it, in tubes over a slab of wet paint."""
    tones, _cloud, _neon, ink = COATS[coat]
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    f = S.fit(lambda s: G.font("bangers", s), words, W - 190, 230)
    bb = f.getbbox(words)
    lay = Image.new("L", (W, 420), 0)
    ImageDraw.Draw(lay).text((W / 2 - (bb[0] + bb[2]) / 2, 210 - (bb[1] + bb[3]) / 2), words, font=f, fill=255)
    lay = lay.rotate(3.5, Image.BICUBIC)
    m = Image.new("L", (W, H), 0)
    m.paste(lay, (0, 810))
    fat = m.filter(ImageFilter.MaxFilter(33)).filter(ImageFilter.GaussianBlur(2))
    im.alpha_composite(G.flat(G.drips(fat, 12, sd, 110), G.CAN["black"]))
    grad = np.asarray(G.fade((W, 260), [ink[0], ink[1]]).resize((W, 260)))
    lay = np.zeros((H, W, 3), np.uint8)
    lay[890:1150] = grad
    lay = Image.fromarray(lay, "RGB").convert("RGBA")
    lay.putalpha(m)
    im.alpha_composite(lay)
    rim = Image.fromarray(np.clip(np.asarray(m.filter(ImageFilter.MaxFilter(9))).astype(int) - np.asarray(m), 0, 255).astype(np.uint8), "L")
    return tube(im, rim, ink[1], 0.8)


def figure(pic, coat, neon):
    """A render in six coats of paint, dark to light, with a thick outline, its
    shadow in one flat colour and a line of neon round it."""
    tones = COATS[coat][0]
    pic = pic.crop(pic.getchannel("A").point(lambda v: 255 if v > 60 else 0).getbbox())
    k = min(FIG / pic.height, (W - 300) / pic.width)
    pic = pic.resize((int(pic.width * k), int(pic.height * k)), Image.LANCZOS)
    at = ((W - pic.width) // 2, FOOT - pic.height)
    al, lum = Image.new("L", (W, H), 0), Image.new("L", (W, H), 0)
    al.paste(pic.getchannel("A"), at)
    lum.paste(pic.convert("RGB").convert("L"), at)
    on = np.asarray(al) > 128
    g = np.asarray(lum.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(1.6))).astype(np.float32)
    by = Image.fromarray(np.where(on, g, g[on].mean()).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(46))
    g = g - 0.62 * np.asarray(by).astype(np.float32)      # each part told from its neighbours, however bright it is
    lo, hi = np.quantile(g[on], [0.04, 0.985])
    g = np.clip((g - lo) / (hi - lo), 0, 1)
    body = np.zeros((H, W, 4), np.uint8)
    for t, c in zip(TONES, tones):
        body[on & (g >= t)] = (*G.CAN[c], 255)
    rgb = np.asarray(pic.convert("RGB").filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32)      # ink where one part ends
    e = np.maximum(np.abs(rgb - np.roll(rgb, 4, 0)).max(2), np.abs(rgb - np.roll(rgb, 4, 1)).max(2))
    ink = Image.new("L", (W, H), 0)
    ink.paste(Image.fromarray(np.clip((e - 58) * 6, 0, 255).astype(np.uint8), "L"), at)
    solid = Image.fromarray((on * 255).astype(np.uint8), "L")
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wide = solid.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(1.5))
    sh = Image.new("L", (W, H), 0)
    sh.paste(wide, (-34, 20))
    im.alpha_composite(G.flat(sh, G.CAN[tones[1]]))
    line = Image.fromarray(np.clip(np.asarray(wide.filter(ImageFilter.MaxFilter(13))).astype(int) - np.asarray(wide), 0, 255).astype(np.uint8), "L")
    im = tube(im, line, neon, 0.8)
    im.alpha_composite(G.flat(wide, G.CAN["black"]))
    im.alpha_composite(Image.fromarray(body, "RGBA").filter(ImageFilter.GaussianBlur(0.7)))
    im.alpha_composite(G.flat(Image.fromarray(np.minimum(np.asarray(ink), on * 215).astype(np.uint8), "L"), G.CAN[tones[0]]))
    return im


def out(im, name, sd=1, worn=0.22):
    """Scaled down whole, so layers painted apart still fit each other."""
    n = G.noise(W, H, 5, sd) * 0.55 + G.noise(W, H, 38, sd + 1) * 0.45
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] * np.clip(1.1 - np.clip((n - 0.62) * 3.2, 0, 1) * worn, 0, 1)).astype(np.uint8)
    im = Image.fromarray(a, "RGBA").resize((OUT_W, OUT_W * H // W), Image.LANCZOS)
    im.save(os.path.join(S.OUT, name + ".webp"), quality=90)
    print("painted", name, im.size)


def boss(key):
    armour, coat, words, yaw = BOSSES[key]
    name = "mural_" + key
    if not S.PAINT:
        S.RES = (900, 1000)
        S.stage((0.16, 0.16, 0.18), cam=(0, -34, 15.5), look=(0, 0, 12.6), lens=86)
        A.suited(armour, (0, 0, 0), yaw, 18)
        S.B.light_area((-22, -22, 26), (0, 0, 12), 7, 2.6e4, (1, 1, 1))
        S.B.light_area((26, 12, 20), (0, 0, 12), 6, 3.2e4, (1, 1, 1))
        S.B.OUT = S.KEEP
        S.B.render(name, glow=0.2)
    pic = Image.open(os.path.join(S.KEEP, name + ".png")).convert("RGBA")
    sd = sum(map(ord, key))
    im = back(coat, sd)
    im.alpha_composite(figure(pic, coat, COATS[coat][2]))
    im.alpha_composite(front(words, coat, sd))
    out(im, name, sd)


def you(key):
    coat, words = YOU[key]
    sd = sum(map(ord, key))
    out(back(coat, sd), "you_%s_back" % key, sd)
    out(front(words, coat, sd), "you_%s_front" % key, sd)


def spoiled(key):
    """The poster still hangs, but nobody reads it now."""
    text, col = SPOILED[key]
    im = Image.open(os.path.join(S.OUT, key + ".webp")).convert("RGBA")
    w, h = im.size
    m = Image.new("L", (w * 2, h * 2), 0)
    dr = ImageDraw.Draw(m)
    lines = text.split("|")
    for i, t in enumerate(lines):
        f = S.fit(lambda s: G.font("permanent-marker", s), t, w * 2 - 260, 330)
        bb = f.getbbox(t)
        dr.text((w - (bb[0] + bb[2]) / 2 + (i % 2 * 40 - 20), h * 2 * (0.24 + 0.215 * i) - bb[1]), t, font=f, fill=255)
    m = G.drips(m, 14, 5, 170).rotate(5, Image.BICUBIC).resize((w, h), Image.LANCZOS)
    face = im.getchannel("A")
    soft = m.filter(ImageFilter.GaussianBlur(7)).point(lambda v: int(v * 0.6))
    lay = G.flat(soft, (10, 14, 10))
    lay.alpha_composite(G.flat(m.filter(ImageFilter.MaxFilter(9)), (12, 24, 10)))
    lay = tube(lay, m, col, 0.45)
    core = np.asarray(lay).copy()
    core[np.asarray(m) > 128] = (*G.CAN[col], 255)
    im.alpha_composite(Image.fromarray(core, "RGBA"))
    a = np.asarray(im).copy()
    a[..., 3] = np.maximum(a[..., 3] * (np.asarray(face) > 0), np.asarray(face))
    Image.fromarray(a, "RGBA").save(os.path.join(S.OUT, "spoiled_" + key + ".webp"), quality=90)
    print("painted spoiled_" + key)


def memorial(key):
    """A face by candlelight in a dark frame, with a mourning band."""
    name, line, mood = MEMORIALS[key]
    w, h = 768, 1000
    im = S.P.vgrad(w, h, [(0, (10, 8, 26)), (0.6, (52, 28, 70)), (1, (150, 74, 34))]).convert("RGBA")
    c1, c2 = A.TUBES[mood]
    halo = Image.new("L", (w, h), 0)
    ImageDraw.Draw(halo).ellipse([w / 2 - 250, 90, w / 2 + 250, 590], outline=255, width=7)
    im = S.light(im, halo, c1, tuple(int(v * 0.3 + 178) for v in c1), 1.0)
    f = Image.open(os.path.join(S.ROOT, "godot", "assets", "cast", key + ".png")).convert("RGBA")
    f = f.crop(f.getbbox())
    k = min(620 / f.width, 600 / f.height)
    f = f.resize((int(f.width * k), int(f.height * k)), Image.NEAREST)
    q = np.asarray(f).astype(np.float32)
    grey = q[..., :3].mean(2, keepdims=True)
    warm = np.linspace(0, 1, f.height)[:, None, None] ** 1.5
    q[..., :3] = np.clip((q[..., :3] * 0.55 + grey * 0.45) * (0.92 + 0.35 * warm * np.array([1.5, 0.7, -0.2])), 0, 255)
    x, y = (w - f.width) // 2, 706 - f.height
    im.alpha_composite(Image.fromarray(q.astype(np.uint8), "RGBA"), (x, y))
    dr = ImageDraw.Draw(im)
    dr.rectangle([0, 700, w, h], fill=(9, 8, 16, 255))
    dr.rectangle([0, 700, w, 706], fill=(236, 190, 96, 255))
    ink, edge = (255, 240, 212), (40, 20, 48)
    t = " ".join(name)
    S.TUBES[:] = []
    S.words(im, t, S.fit(S.P.exo, t, w - 90, 130), w / 2, 742, ink, edge, 6)
    S.words(im, line, S.fit(S.P.raj, line, w - 110, 72), w / 2, 878, (236, 190, 96), edge, 2)
    band = Image.new("RGBA", (w, h), (0, 0, 0, 0))      # the black ribbon over one corner
    dr = ImageDraw.Draw(band)
    dr.polygon([(w - 300, 0), (w - 190, 0), (w, 190), (w, 300)], fill=(8, 8, 12, 255))
    dr.line([(w - 290, 0), (w, 290)], fill=(70, 66, 84, 255), width=5)
    dr.line([(w - 200, 0), (w, 200)], fill=(70, 66, 84, 255), width=5)
    im.alpha_composite(band)
    im = S.P.vignette(im, 0.3).convert("RGB").resize((384, 500), Image.LANCZOS)
    S.neon_frame(im, (255, 190, 90), c1).save(os.path.join(S.OUT, "mem_%s.webp" % key), quality=90)
    print("painted mem_" + key)


ALL = {}
for table, fn, pre in ((BOSSES, boss, "mural_"), (YOU, you, "you_"), (SPOILED, spoiled, "spoiled_"), (MEMORIALS, memorial, "mem_")):
    for key_ in table:
        ALL[pre + key_] = (fn, key_)

if __name__ == "__main__":
    os.makedirs(S.KEEP, exist_ok=True)
    for nm in [a for a in sys.argv[1:] if not a.startswith("--")] or list(ALL):
        ALL[nm][0](ALL[nm][1])
