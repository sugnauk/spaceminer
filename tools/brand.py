#!/usr/bin/env python3
"""Build the game's brand art: logo, loading screens, boot picture and icons.

1. `python3 tools/brand_logo.py` (logo and icon) and `python3 tools/brand_scenes.py`
   (loading screens and their title) render HD voxel scenes from the game's own
   models with Blender (art/brand/renders/*.png). Need `pip install bpy scipy`.
2. `python3 tools/brand.py` (Pillow + numpy) composites those renders with sky,
   planets, bloom and the title into godot/assets/brand/:
   logo.png, boot.png (the engine's own first picture), splash.json (progress
   bar, colours and glowing spots of each loading screen), icon.png, icon.ico,
   and web/ (splash-*.jpg, which the game and the web page both show, and the
   web icons). It also writes the screens into godot/web/shell.html.
   `brand.py logo` does only the logo, boot picture and icons, `brand.py
   screens` only the loading screens.

A loading screen is a function in SCREENS that returns the picture and what
the game draws over it: the bar (x, y, width) and its lit and unlit colours,
the specks that drift by, and the pulse on the spots the render marked.
"sides" is for a picture whose edges are plain sky: a wide window shows all of
its height, with the edges mirrored to fill the sides. The others lose some of
their foot in a wide window, never the title at the top.
The game shows one at random.
"""
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
FONTS = os.path.join(ROOT, "godot", "assets", "fonts")
OUT = os.path.join(ROOT, "godot", "assets", "brand")
RENDERS = os.path.join(ROOT, "art", "brand", "renders")
WEB = os.path.join(OUT, "web")

W, H = 1920, 1080
# Two lines: the big word and the smaller, letter-spaced line under it.
NAME = "GALAXY"
SUBNAME = "AT LARGE"
TAGLINE = "EXPLORE   ·   TRADE   ·   FIGHT   ·   GO ROGUE"
SPACE = [(0, (5, 8, 18)), (0.55, (12, 20, 40)), (1, (5, 8, 16))]


def exo(size, wght=900):
    f = ImageFont.truetype(os.path.join(FONTS, "Exo2-Italic.ttf"), size)
    try:
        f.set_variation_by_axes([wght])
    except Exception:
        pass
    return f


def raj(size, bold=True):
    return ImageFont.truetype(os.path.join(FONTS, "Rajdhani-Bold.ttf" if bold else "Rajdhani-SemiBold.ttf"), size)


def vgrad(w, h, stops):
    """Vertical gradient image from [(t, (r,g,b)), ...]."""
    ys = np.linspace(0, 1, h)
    cols = np.zeros((h, 3))
    for c in range(3):
        cols[:, c] = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])
    arr = np.repeat(cols[:, None, :], w, axis=1).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def bloom(img, thresh=0.72, radii=(8, 24, 60), gain=1.0):
    """Add a glow around the bright (emissive) pixels of an RGBA image."""
    a = np.asarray(img).astype(np.float32) / 255.0
    rgb, al = a[..., :3], a[..., 3:4]
    lum = rgb.max(axis=2, keepdims=True)
    hot = np.clip((lum - thresh) / (1 - thresh), 0, 1) * rgb * al
    src = Image.fromarray((hot * 255).astype(np.uint8), "RGB")
    acc = np.zeros_like(rgb)
    for i, r in enumerate(radii):
        acc += np.asarray(src.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255.0 * (1.6 / (i + 1))
    acc *= gain
    out_rgb = 1 - (1 - rgb * al) * (1 - np.clip(acc, 0, 1))          # screen
    out_a = np.clip(np.maximum(al, acc.max(axis=2, keepdims=True)), 0, 1)
    out_rgb = np.where(out_a > 0, out_rgb / np.maximum(out_a, 1e-4), 0)
    return Image.fromarray((np.concatenate([np.clip(out_rgb, 0, 1), out_a], 2) * 255).astype(np.uint8), "RGBA")


def nebula(W, H, seed=5):
    """Soft teal and ember clouds for behind the key art."""
    rng = np.random.default_rng(seed)
    neb = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(neb)
    for _ in range(18):
        x, y = rng.uniform(0, W), rng.uniform(0, H * 0.75)
        r = rng.uniform(W * 0.06, W * 0.2)
        col = (30, 90, 120, 34) if rng.random() < 0.6 else ((120, 60, 30, 26) if rng.random() < 0.6 else (70, 40, 110, 24))
        d.ellipse([x - r, y - r * 0.55, x + r, y + r * 0.55], fill=col)
    return neb.filter(ImageFilter.GaussianBlur(W * 0.04))


def vignette(img, strength=0.55):
    W, H = img.size
    ys, xs = np.mgrid[0:H, 0:W]
    r = np.sqrt(((xs - W / 2) / (W / 2)) ** 2 + ((ys - H / 2) / (H / 2)) ** 2) / 1.42
    k = 1 - strength * np.clip(r, 0, 1) ** 2.2
    a = np.asarray(img.convert("RGB")).astype(np.float32) * k[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def render(name):
    return Image.open(os.path.join(RENDERS, name + ".png")).convert("RGBA")


def title_mask(width, main=None, sub=None):
    """Mask of the two-line title: MAIN in the heavy italic, SUB beneath in
    the condensed bold, letter-spaced to the width of MAIN. Returns
    (mask, main box, sub box, main size)."""
    main = main or NAME
    sub = SUBNAME if sub is None else sub
    size = int(width * 0.22 * min(1.0, 7.0 / max(4, len(main))))
    f = exo(size)
    bb = f.getbbox(main)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    pad = int(size * 0.5)
    fs = raj(int(size * 0.46))
    sb = fs.getbbox(sub) if sub else (0, 0, 0, 0)
    sh = sb[3] - sb[1]
    gap = int(size * 0.16)
    W, H = tw + pad * 2, th + (gap + sh if sub else 0) + pad * 2
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.text((pad - bb[0], pad - bb[1]), main, font=f, fill=255)
    sub_box = None
    if sub:
        # track the letters out so the line spans most of the main word,
        # slanted to match the italic above
        chars = list(sub)
        widths = [fs.getlength(c) for c in chars]
        span = tw * 0.66
        track = (span - sum(widths)) / max(1, len(chars) - 1)
        x = pad + (tw - span) / 2 + th * 0.06
        y = pad + th + gap
        layer = Image.new("L", (W, H), 0)
        dl = ImageDraw.Draw(layer)
        for c, w in zip(chars, widths):
            dl.text((x - sb[0], y - sb[1]), c, font=fs, fill=255)
            x += w + track
        layer = layer.transform((W, H), Image.AFFINE, (1, 0.18, -0.18 * (y + sh), 0, 1, 0), Image.BICUBIC)
        mask = Image.fromarray(np.maximum(np.asarray(mask), np.asarray(layer)))
        sub_box = (pad + (tw - span) / 2, y, pad + (tw + span) / 2, y + sh)
    return mask, (pad, pad, pad + tw, pad + th), sub_box, size


def sky(stops):
    return vgrad(W, H, stops).convert("RGBA")


def stars(img, fade_y, n, seed=1):
    """Square stars that thin out towards fade_y."""
    rng = np.random.default_rng(seed)
    d = ImageDraw.Draw(img)
    for _ in range(n):
        x, y = int(rng.uniform(0, W - 3)), int(rng.uniform(0, min(fade_y, H) - 3))
        v = rng.uniform(0.3, 1) * (1 - y / fade_y)
        s = 1 if rng.random() < 0.7 else (2 if rng.random() < 0.8 else 3)
        c = img.getpixel((x, y))[:3]
        d.rectangle([x, y, x + s - 1, y + s - 1], fill=tuple(int(a + (255 - a) * v) for a in c) + (255,))


def planet(img, name, cx, cy, dia, alpha=1.0, tint=None, mix=0.0):
    p = render(name)
    p = p.crop(p.getbbox()).resize((dia, dia), Image.LANCZOS)
    a = np.asarray(p).astype(np.float32)
    if tint:
        a[..., :3] = a[..., :3] * (1 - mix) + np.array(tint) * mix
    a[..., 3] *= alpha
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    layer.paste(Image.fromarray(a.astype(np.uint8), "RGBA"), (cx - dia // 2, cy - dia // 2))
    img.alpha_composite(layer)


def glow(img, x, y, rx, ry, col, a):
    m = Image.new("L", (W // 4, H // 4), 0)
    ImageDraw.Draw(m).ellipse([(x - rx) / 4, (y - ry) / 4, (x + rx) / 4, (y + ry) / 4], fill=int(255 * a))
    layer = Image.new("RGBA", img.size, col + (0,))
    layer.putalpha(m.filter(ImageFilter.GaussianBlur(min(rx, ry) * 0.45 / 4)).resize(img.size, Image.BICUBIC))
    img.alpha_composite(layer)


def haze(img, depth, top, bottom, k, power=1.0):
    """Fade a render into the air by its depth pass."""
    m = (np.clip(np.asarray(layer(depth))[..., :1].astype(np.float32) / 255, 0, 1) ** power) * k
    a = np.asarray(img).astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - m) + np.asarray(vgrad(W, H, [(0, top), (1, bottom)])).astype(np.float32) * m
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def title(img, word, x, y, w, shadow, tag, centre, k):
    """The voxel title and the strapline under it, on a soft dark halo."""
    t = render("title_" + word)
    t = t.crop(t.getbbox())
    h = int(t.height * w / t.width)
    t = bloom(t.resize((w, h), Image.LANCZOS), 0.85, (4, 15), 0.5)
    x0 = x - w // 2 if centre else x
    s = Image.new("L", img.size, 0)
    s.paste(t.getchannel("A"), (x0, y))
    s = s.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(27)).point(lambda v: v * k)
    img.paste(Image.new("RGBA", img.size, shadow + (255,)), (0, 0), s)
    img.alpha_composite(t, (x0, y))
    f = raj(28)
    d = ImageDraw.Draw(img)
    tx = x - d.textlength(TAGLINE, font=f) / 2 if centre else x0 + 6
    d.text((tx + 2, y + h + 20), TAGLINE, font=f, fill=(0, 0, 0, 180))
    d.text((tx, y + h + 18), TAGLINE, font=f, fill=tag + (255,))


def layer(name):
    """A scene's render at the size of the screen (a --quick one is half)."""
    r = render(name)
    return r if r.size == (W, H) else r.resize((W, H), Image.LANCZOS)


def sun(img, x, y, r, col):
    """A sun as the game draws it: a white disc in a wide warm glow."""
    for k, a in ((9, 0.30), (4.5, 0.40), (2.1, 0.75)):
        glow(img, x, y, r * k, r * k, col, a)
    glow(img, x, y, r * 1.35, r * 1.35, (255, 250, 236), 1.0)


def shafts(img, scene, x, y, col, k, reach=0.9, wide=620, seed=2):
    """Light streaming from a sun at x, y past whatever stands before it, as
    space and the woods have it in the game: the sun's glow, cut by the
    scene's outline and by a few rays, smeared away from its middle."""
    w, h, q = W // 4, H // 4, 4.0
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xs - x / q, ys - y / q
    d = np.hypot(dx, dy)
    rng = np.random.default_rng(seed)
    a = np.arctan2(dy, dx)
    ray = sum(np.sin(a * n + rng.uniform(0, 6.28)) for n in (7, 13, 23, 37)) / 4
    src = np.clip(1 - d / (wide / q), 0, 1) ** 1.5 * (0.62 + 0.55 * ray)
    src *= 1 - np.asarray(scene.getchannel("A").resize((w, h), Image.BOX)).astype(np.float32) / 255
    out = np.zeros_like(src)
    n = 48
    for i in range(n):
        z = 1 - reach * i / n
        sx = np.clip(x / q + dx * z, 0, w - 1).astype(int)
        sy = np.clip(y / q + dy * z, 0, h - 1).astype(int)
        out += src[sy, sx] * (1 - i / n)
    out = np.clip(out / (n * 0.36), 0, 1) * k
    m = Image.fromarray((out * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5)).resize((W, H), Image.BICUBIC)
    add = np.asarray(m).astype(np.float32)[..., None] / 255 * np.array(col, np.float32) / 255
    c = np.asarray(img).astype(np.float32)
    c[..., :3] = 255 - (255 - c[..., :3]) * (1 - add)
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGBA")


def aurora(img, bands, seed=4):
    """Curtains of northern light: (y, height, colour, strength)."""
    rng = np.random.default_rng(seed)
    x = np.arange(W // 2)
    a = np.asarray(img).astype(np.float32)
    for y, tall, col, k in bands:
        foot = y / 2 + sum(np.sin(x / rng.uniform(60, 260) + rng.uniform(0, 6.28)) * rng.uniform(8, 26) for _ in range(4))
        fold = 0.55 + 0.45 * np.sin(x / 9.0 + 3 * np.sin(x / 47.0)) * np.sin(x / 31.0 + seed)
        ys = np.arange(H // 2)[:, None]
        up = (foot[None] - ys) / (tall / 2)
        m = np.where(up < 0, np.exp(up * 14), np.exp(-up * 2.6)) * (0.35 + 0.65 * fold[None]) * k
        m = np.asarray(Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)).resize((W, H), Image.BICUBIC))
        a[..., :3] = 255 - (255 - a[..., :3]) * (1 - m[..., None] / 255 * np.array(col) / 255)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def camp():
    """Sunset camp: a crew in armour round the fire, their ship, a gas giant."""
    img = sky([(0, (28, 26, 66)), (0.25, (84, 62, 128)), (0.42, (206, 112, 130)), (0.56, (255, 190, 140)), (1, (255, 210, 170))])
    stars(img, 345, 450)
    planet(img, "planet_gas", 1530, 215, 430, 0.9, (240, 170, 170), 0.35)
    sun(img, 786, 404, 40, (255, 186, 110))
    r = layer("camp")
    img.alpha_composite(bloom(haze(r, "camp_d", (244, 160, 136), (214, 130, 140), 0.75, 1.25), 0.8, (6, 21, 54), 0.6))
    img = shafts(img, r, 786, 404, (255, 190, 120), 0.6, wide=900)
    img = vignette(img, 0.32)
    title(img, "warm", 84, 48, 720, (46, 26, 60), (255, 240, 225), False, 0.6)
    return img, {"bar": [96, 990, 840], "col": "#82be8c", "dark": "#34383e", "motes": "#ffc070", "drift": [14, -60], "glow_col": "#ffb060", "glow_r": 110}


def belt():
    """The Bride and her shoal among the asteroids of the Veil."""
    img = sky([(0, (10, 8, 26)), (0.55, (30, 22, 60)), (1, (12, 10, 28))])
    stars(img, 3300, 700, 5)
    img.alpha_composite(nebula(W, H, 9))
    glow(img, 700, 640, 900, 300, (120, 60, 190), 0.30)
    planet(img, "planet_frozen", 1570, 850, 1040, 1.0, (120, 90, 170), 0.16)
    sun(img, 1090, 105, 34, (255, 214, 160))
    r = layer("belt")
    img.alpha_composite(bloom(haze(r, "belt_d", (60, 44, 110), (40, 30, 80), 0.6), 0.8, (6, 21, 60), 0.6))
    img = shafts(img, r, 1090, 105, (255, 214, 170), 0.62, wide=1000)
    img = vignette(img, 0.42)
    title(img, "ice", 84, 56, 720, (6, 4, 18), (214, 220, 245), False, 0.75)
    return img, {"bar": [96, 990, 840], "col": "#c58cff", "dark": "#241a3a", "motes": "#cdb4f0", "drift": [-26, 8], "glow_col": "#d9a8ff", "glow_r": 90}


def maw():
    """The Vharr mothership, all of it, head on, a dying sun behind it."""
    img = sky(SPACE)
    stars(img, 3300, 700, 5)
    glow(img, 960, 570, 840, 450, (150, 14, 30), 0.55)
    glow(img, 960, 495, 390, 300, (255, 60, 50), 0.35)
    stars(img, 1080, 420, 4)
    r = layer("maw")
    img.alpha_composite(bloom(r, 0.8, (6, 21, 60), 0.7))
    img = shafts(img, r, 960, 430, (255, 84, 60), 0.6, wide=760)
    img = vignette(img, 0.6)
    title(img, "red", 960, 30, 700, (10, 0, 4), (240, 215, 215), True, 0.95)
    return img, {"bar": [540, 990, 840], "col": "#e12836", "dark": "#301016", "motes": "#ff6a5a", "drift": [0, -34], "glow_col": "#ff4a4a", "glow_r": 160, "sides": True}


def kraken():
    """Four against the Ice kraken, under the northern lights."""
    img = sky([(0, (6, 12, 34)), (0.4, (14, 52, 78)), (0.62, (52, 118, 128)), (1, (90, 150, 160))])
    stars(img, 620, 500, 7)
    img = aurora(img, [(430, 520, (70, 255, 170), 0.55), (330, 420, (90, 160, 255), 0.40), (520, 300, (120, 255, 220), 0.45)])
    r = layer("kraken")
    img.alpha_composite(bloom(haze(r, "kraken_d", (40, 110, 120), (120, 180, 190), 0.70, 1.1), 0.8, (6, 21, 54), 0.6))
    img = vignette(img, 0.40)
    title(img, "ice", 84, 48, 720, (4, 14, 26), (205, 240, 245), False, 0.7)
    return img, {"bar": [96, 990, 840], "col": "#5fe6c0", "dark": "#16323a", "motes": "#e4f6ff", "drift": [-70, 60], "glow_col": "#8ff0ff", "glow_r": 90}


def street():
    """A crew in armour on a capital's high street at night, in the rain's shine."""
    img = sky([(0, (14, 8, 38)), (0.45, (70, 24, 96)), (0.7, (190, 60, 130)), (1, (90, 40, 110))])
    r = layer("street")
    img.alpha_composite(bloom(haze(r, "street_d", (74, 34, 110), (150, 60, 140), 0.72, 1.1), 0.72, (6, 21, 60), 0.8))
    img = vignette(img, 0.42)
    title(img, "ice", 938, 34, 600, (10, 4, 24), (235, 220, 250), True, 0.9)
    return img, {"bar": [540, 990, 840], "col": "#ff5fb4", "dark": "#2c1636", "motes": "#8fdcff", "drift": [-10, 150], "glow_col": "#ff8fd0", "glow_r": 90}


def worm():
    """The Great worm out of the dunes at noon."""
    img = sky([(0, (52, 116, 158)), (0.35, (128, 186, 196)), (0.56, (238, 222, 178)), (1, (246, 214, 160))])
    planet(img, "planet_gas", 1500, 250, 620, 0.40, (150, 200, 205), 0.6)
    r = layer("worm")
    img.alpha_composite(bloom(haze(r, "worm_d", (190, 206, 190), (240, 208, 156), 0.55, 1.3), 0.9, (6, 21, 54), 0.35))
    img = vignette(img, 0.32)
    title(img, "warm", 1116, 48, 720, (60, 40, 30), (255, 246, 226), False, 0.6)
    return img, {"bar": [96, 990, 840], "col": "#ff9a3c", "dark": "#4a3626", "motes": "#fff0c8", "drift": [-120, -14], "glow_col": "#ffc070", "glow_r": 90}


def leviathan():
    """The Nebula leviathan out of its sea of cloud."""
    img = sky([(0, (14, 10, 40)), (0.3, (52, 30, 96)), (0.55, (178, 84, 140)), (1, (240, 150, 140))])
    stars(img, 640, 600, 6)
    img.alpha_composite(nebula(W, H, 4))
    sun(img, 700, 470, 38, (255, 190, 150))
    r = layer("leviathan")
    img.alpha_composite(bloom(haze(r, "leviathan_d", (150, 70, 140), (220, 130, 160), 0.72, 1.6), 0.8, (6, 21, 60), 0.6))
    img = shafts(img, r, 700, 470, (255, 190, 160), 0.6, wide=1000)
    img = vignette(img, 0.38)
    title(img, "ice", 84, 48, 720, (18, 8, 40), (236, 224, 250), False, 0.7)
    return img, {"bar": [96, 990, 840], "col": "#ffb45a", "dark": "#38204a", "motes": "#ffc8dc", "drift": [-50, -10], "glow_col": "#ffd08a", "glow_r": 90}


def battle():
    """The Concord's line against the Vharr's."""
    img = sky([(0, (8, 14, 34)), (0.5, (30, 40, 66)), (1, (60, 34, 44))])
    stars(img, 3300, 700, 13)
    img.alpha_composite(nebula(W, H, 14))
    glow(img, 1500, 520, 900, 420, (200, 70, 40), 0.36)
    glow(img, 300, 700, 800, 380, (40, 110, 160), 0.34)
    sun(img, 1060, 330, 34, (255, 190, 130))
    r = layer("battle")
    img.alpha_composite(bloom(haze(r, "battle_d", (56, 48, 84), (84, 44, 60), 0.34, 1.4), 0.76, (6, 21, 60), 0.8))
    img = shafts(img, r, 1060, 330, (255, 170, 110), 0.42, wide=1000)
    img = vignette(img, 0.45)
    title(img, "ice", 84, 48, 720, (6, 10, 22), (216, 230, 245), False, 0.8)
    return img, {"bar": [96, 990, 840], "col": "#5fd8ff", "dark": "#1e2c3c", "motes": "#ffb080", "drift": [-40, 10], "glow_col": "#ffb060", "glow_r": 90}


def hangar():
    """A crew and their robots getting a ship ready, the bay open to space."""
    img = sky(SPACE)
    stars(img, 3300, 700, 8)
    img.alpha_composite(nebula(W, H, 3))
    planet(img, "planet_gas", 700, 560, 640, 1.0, (120, 150, 220), 0.35)
    sun(img, 1010, 380, 26, (190, 220, 255))
    r = layer("hangar")
    img.alpha_composite(bloom(haze(r, "hangar_d", (50, 74, 120), (60, 90, 140), 0.55, 1.2), 0.8, (6, 21, 60), 0.7))
    img = shafts(img, r, 1010, 380, (150, 190, 255), 0.42, wide=800)
    img = vignette(img, 0.42)
    title(img, "ice", 84, 48, 720, (4, 8, 18), (214, 232, 250), False, 0.75)
    return img, {"bar": [96, 990, 840], "col": "#4db4ff", "dark": "#1c2c40", "motes": "#cfe6ff", "drift": [8, -14], "glow_col": "#ffd08a", "glow_r": 80}


def table():
    """A game of Broadside at home, the window full of space."""
    img = sky([(0, (10, 8, 34)), (0.5, (44, 26, 84)), (1, (96, 50, 110))])
    stars(img, 3300, 900, 5)
    img.alpha_composite(nebula(W, H, 9))
    planet(img, "planet_gas", 1480, 200, 420, 1.0, (170, 110, 190), 0.3)
    img.alpha_composite(bloom(layer("table"), 0.8, (6, 21, 60), 0.6))
    img = vignette(img, 0.45)
    title(img, "warm", 84, 48, 620, (12, 8, 22), (255, 238, 218), False, 0.7)
    return img, {"bar": [96, 990, 840], "col": "#ffb060", "dark": "#33263a", "motes": "#ffd9a0", "drift": [6, -10], "glow_col": "#ffb060", "glow_r": 120}


SCREENS = {"camp": camp, "belt": belt, "maw": maw, "kraken": kraken, "street": street,
           "worm": worm, "leviathan": leviathan, "battle": battle, "hangar": hangar, "table": table}


def fit(img, w):
    return img.resize((w, int(img.height * w / img.width)), Image.LANCZOS)


def cut_out(name):
    """A render cropped to what is in it, its faintest haze dropped."""
    t = render(name)
    t.putalpha(t.getchannel("A").point(lambda v: 0 if v < 8 else v))
    return t.crop(t.getbbox())


def logo():
    """The Cruiser over the name, her lower wing tucked behind the words,
    which get a navy outline so they read on top of her white hull."""
    img = Image.new("RGBA", (1920, 1080))
    s = fit(cut_out("logo_ship"), 1600)
    img.alpha_composite(s, (960 - s.width // 2, max(0, 440 - s.height // 2)))
    img.paste((0, 0, 0, 0), (0, 745, 1920, 1080))       # nothing of her shows between the two lines
    t = fit(cut_out("logo_words"), 1500)
    w = Image.new("RGBA", (t.width + 160, t.height + 160))
    w.paste(t, (80, 80))
    line = w.getchannel("A").point(lambda v: 255 if v > 120 else 0).filter(ImageFilter.MaxFilter(19))
    soft = line.filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.8))
    back = Image.new("RGBA", w.size, (3, 7, 20, 255))
    back.putalpha(Image.fromarray(np.maximum(np.asarray(line), np.asarray(soft))))
    back.alpha_composite(w)
    img.alpha_composite(back, (960 - w.width // 2, 800 - w.height // 2))
    img = bloom(img, 0.9, (4, 15), 0.35)
    return img.crop(img.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox())


def boot():
    """What the engine shows before the game can run: the logo on empty
    space, so any of the loading screens can fade in over it."""
    img = sky(SPACE)
    stars(img, 3300, 500, 5)
    lg = fit(logo(), 1000)
    img.alpha_composite(lg, (960 - lg.width // 2, 500 - lg.height // 2))
    return img


def round_mask(S, r=0.22):
    m = Image.new("L", (S * 2, S * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, S * 2 - 1, S * 2 - 1], int(S * 2 * r), fill=255)
    return m.resize((S, S), Image.LANCZOS)


def icon_art(S=1024, zoom=1.0, stars=True):
    """App icon: the Cruiser from above on deep blue. No frame. zoom
    brings the ship closer for the small sizes."""
    bg = vgrad(S, S, [(0, (8, 14, 40)), (1, (34, 60, 140))]).convert("RGBA")
    if stars:
        rng = np.random.default_rng(1)
        d = ImageDraw.Draw(bg)
        for _ in range(170):
            x, y = int(rng.uniform(0, S)), int(rng.uniform(0, S * 0.85))
            v, s = rng.uniform(0.3, 1) * (1 - y / S), 1 if rng.random() < 0.8 else 2
            c = bg.getpixel((x, y))
            d.rectangle([x, y, x + s, y + s], fill=tuple(int(q + (255 - q) * v) for q in c[:3]) + (255,))
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).ellipse([S * 0.16, S * 0.14, S * 0.84, S * 0.82], fill=125)
    bg.paste(Image.new("RGBA", (S, S), (70, 150, 255, 255)), (0, 0), glow.filter(ImageFilter.GaussianBlur(S * 0.13)))
    r = Image.open(os.path.join(RENDERS, "icon.png")).convert("RGBA").resize((S, S), Image.LANCZOS)
    r = bloom(r, 0.8, (S // 128, S // 36, S // 13), 0.7)
    if zoom != 1.0:
        k = S / zoom / 2
        r = r.crop((int(S / 2 - k), int(S / 2 - k), int(S / 2 + k), int(S / 2 + k))).resize((S, S), Image.LANCZOS)
    bg.alpha_composite(r)
    bg.putalpha(round_mask(S))
    return bg


def icon_mark(S=256):
    """Small icon (favicon, taskbar): the same ship, closer, with a dark
    outline and more contrast so its outline survives at 16 px."""
    big = S * 4
    r = Image.open(os.path.join(RENDERS, "icon.png")).convert("RGBA")
    a = r.getchannel("A").point(lambda v: 255 if v > 200 else 0)
    r = r.crop(a.getbbox())
    k = big * 0.94 / max(r.size)
    r = r.resize((int(r.width * k), int(r.height * k)), Image.LANCZOS)
    c = np.asarray(r).astype(np.float32)
    c[..., :3] = np.clip((c[..., :3] - 128) * 1.15 + 175, 0, 255)
    r = Image.fromarray(c.astype(np.uint8), "RGBA")
    out = vgrad(big, big, [(0, (14, 30, 84)), (1, (40, 84, 190))]).convert("RGBA")
    al = Image.new("L", (big, big), 0)
    at = ((big - r.width) // 2, (big - r.height) // 2)
    al.paste(r.getchannel("A").point(lambda v: 255 if v > 200 else 0), at)
    out.paste((5, 9, 26, 255), (0, 0), al.filter(ImageFilter.GaussianBlur(big * 0.02)).point(lambda v: min(255, v * 2)))
    out.alpha_composite(r, at)
    out.putalpha(round_mask(big, 0.16))
    return out.resize((S, S), Image.LANCZOS)


def patch_shell(meta):
    """Give the web page the same screens as the game."""
    p = os.path.join(ROOT, "godot", "web", "shell.html")
    s = open(p).read()
    s, n = re.subn(r"(const SCREENS = ).*?;", lambda m: m.group(1) + json.dumps(meta) + ";", s, count=1)
    assert n == 1, "SCREENS not found in shell.html"
    open(p, "w").write(s)


def screens():
    meta = {}
    for name, fn in SCREENS.items():
        img, m = fn()
        img.convert("RGB").save(os.path.join(WEB, "splash-%s.jpg" % name), quality=90)
        m["glow"] = json.load(open(os.path.join(RENDERS, name + ".json")))["glow"]
        meta[name] = m
    with open(os.path.join(OUT, "splash.json"), "w") as f:
        json.dump(meta, f, indent=1)
    patch_shell(meta)


def logos():
    """The logo, the engine's first picture and every icon."""
    fit(logo(), 1200).save(os.path.join(OUT, "logo.png"))
    boot().convert("RGB").save(os.path.join(OUT, "boot.png"))
    art = icon_art(1024)
    mark = icon_mark(256)
    big = art.resize((256, 256), Image.LANCZOS)
    big.save(os.path.join(OUT, "icon.png"))
    big.save(os.path.join(ROOT, "godot", "icon.png"))
    # Windows .ico: the readable mark at small sizes, the art from 64 px up
    frames = [mark.resize((s, s), Image.LANCZOS) for s in (16, 24, 32, 48)] + [art.resize((s, s), Image.LANCZOS) for s in (64, 128, 256)]
    frames[-1].save(os.path.join(OUT, "icon.ico"), format="ICO", sizes=[f.size for f in frames], append_images=frames[:-1])
    # web: favicon and PWA / home-screen icons
    for s in (16, 32):
        mark.resize((s, s), Image.LANCZOS).save(os.path.join(WEB, "favicon-%d.png" % s))
    for s in (144, 180, 192, 512):
        art.resize((s, s), Image.LANCZOS).save(os.path.join(WEB, "icon-%d.png" % s))


def main():
    os.makedirs(WEB, exist_ok=True)
    parts = sys.argv[1:] or ["logo", "screens"]
    if "logo" in parts:
        logos()
    if "screens" in parts:
        screens()
    print("brand art written to", OUT)


if __name__ == "__main__":
    main()
