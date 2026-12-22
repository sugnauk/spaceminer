#!/usr/bin/env python3
"""Build the game's brand art: logo, boot/loading splash and app icons.

Two steps:

1. `python3 tools/brand_render.py` renders HD voxel scenes from the game's own
   models with Blender (art/brand/renders/*.png). Needs `pip install bpy`.
2. `python3 tools/brand.py` (Pillow + numpy) composites those renders with a
   starfield, bloom and the wordmark into
   godot/assets/brand/{logo.png, splash.png, splash.json, icon.png, icon.ico},
   godot/icon.png and the web icons in godot/assets/brand/web/, and points the
   web shell's animated overlays at the new splash.

Colour language of the concept sheets: white/light grey armour, gunmetal
structure, orange safety accents, amber glow and blue/cyan emissives.
`--options` also writes the logo candidates to art/brand/options/.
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
OPTIONS = os.path.join(ROOT, "art", "brand", "options")
WEB = os.path.join(OUT, "web")

# The game title as the wordmark spells it, and the strapline under it.
# Two lines: the big word and the smaller, letter-spaced line under it.
NAME = "GALAXY"
SUBNAME = "AT LARGE"
MONOGRAM = "G"
TAGLINE = "EXPLORE  //  TRADE  //  FIGHT  //  GO ROGUE"

NAVY = (9, 14, 22)
GUN = (46, 54, 66)
ORANGE = (240, 138, 36)
AMBER = (255, 190, 80)
CYAN = (70, 214, 255)
WHITE = (236, 240, 244)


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


def starfield(W, H, seed=3):
    rng = np.random.default_rng(seed)
    bg = vgrad(W, H, [(0, (6, 10, 18)), (0.55, (12, 20, 34)), (1, (5, 8, 14))]).convert("RGBA")
    neb = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(neb)
    for _ in range(14):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        r = rng.uniform(W * 0.08, W * 0.25)
        col = (20, 60, 90, 40) if rng.random() < 0.7 else (90, 50, 20, 30)
        d.ellipse([x - r, y - r * 0.6, x + r, y + r * 0.6], fill=col)
    bg = Image.alpha_composite(bg, neb.filter(ImageFilter.GaussianBlur(W * 0.05)))
    d = ImageDraw.Draw(bg)
    for _ in range(int(W * H / 2500)):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        v = int(rng.uniform(80, 230))
        s = 1 if rng.random() < 0.9 else 2
        d.rectangle([x, y, x + s - 1, y + s - 1], fill=(v, v, min(255, v + 20), 255))
    return bg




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


def logo_steel(text=None, width=1600):
    """Title wordmark: brushed-steel GALAXY with a dark keyline, AT LARGE in
    orange beneath, an orange swoosh and a spark, on a transparent
    background. Returns (image, spark centre)."""
    mask, mb, sbx, size = title_mask(width, text)
    W, H = mask.size
    th = mb[3] - mb[1]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # orange swoosh sweeping up behind the lower edge of the main word
    sw = Image.new("L", (W, H), 0)
    top, bot = [], []
    y0 = mb[3] + th * 0.02
    for k in range(80):
        t = k / 79.0
        x = mb[0] - size * 0.3 + t * (mb[2] - mb[0] + size * 0.7)
        y = y0 + th * 0.04 * (1 - t) - th * 0.42 * t ** 3
        r = th * (0.012 + 0.07 * np.sin(np.pi * min(1.0, t * 1.1)) ** 0.9)
        top.append((x, y - r))
        bot.append((x, y + r))
    ImageDraw.Draw(sw).polygon(top + bot[::-1], fill=255)
    sw = sw.filter(ImageFilter.GaussianBlur(1.0))
    img.paste(Image.new("RGBA", (W, H), ORANGE + (255,)), (0, 0), sw.filter(ImageFilter.GaussianBlur(size * 0.08)).point(lambda v: v * 0.5))
    img.paste(Image.new("RGBA", (W, H), ORANGE + (255,)), (0, 0), sw)
    stroke = mask.filter(ImageFilter.MaxFilter(int(size * 0.07) | 1))
    shadow = stroke.filter(ImageFilter.GaussianBlur(size * 0.04))
    img.paste(Image.new("RGBA", (W, H), (0, 0, 0, 255)), (int(size * 0.03), int(size * 0.05)), shadow.point(lambda v: v * 0.85))
    img.paste(Image.new("RGBA", (W, H), (14, 18, 26, 255)), (0, 0), stroke)
    rim = mask.filter(ImageFilter.MaxFilter(int(size * 0.035) | 1))
    img.paste(vgrad(W, H, [(0, (90, 96, 108)), (mb[3] / H, (60, 64, 74)), (1, (60, 64, 74))]).convert("RGBA"), (0, 0), rim)
    fy0, fy1 = mb[1] / H, mb[3] / H
    steel = vgrad(W, H, [(0, WHITE), (fy0, (252, 253, 255)), (fy0 + (fy1 - fy0) * 0.45, (206, 212, 222)),
                         (fy0 + (fy1 - fy0) * 0.52, (150, 158, 172)), (fy0 + (fy1 - fy0) * 0.8, (222, 228, 236)),
                         (fy1, (176, 184, 198)), (1, (176, 184, 198))])
    noise = (np.random.default_rng(7).normal(0, 5, (H, W))).astype(np.int16)
    sa = np.clip(np.asarray(steel).astype(np.int16) + noise[:, :, None], 0, 255).astype(np.uint8)
    main_m = mask.copy()
    if sbx:
        ImageDraw.Draw(main_m).rectangle([0, int(sbx[1] - size * 0.04), W, H], fill=0)
    img.paste(Image.fromarray(sa, "RGB").convert("RGBA"), (0, 0), main_m)
    if sbx:
        sub_m = Image.fromarray(np.where(np.asarray(main_m) > 0, 0, np.asarray(mask)).astype(np.uint8))
        img.paste(vgrad(W, H, [(0, AMBER), (sbx[1] / H, (255, 196, 96)), (sbx[3] / H, ORANGE), (1, ORANGE)]).convert("RGBA"), (0, 0), sub_m)
    cx, cy, r = mb[2] + size * 0.18, mb[1] + th * 0.08, th * 0.30
    spark(img, cx, cy, r, size)
    bb = img.getbbox()
    return img.crop(bb), (cx - bb[0], cy - bb[1])


def spark(img, cx, cy, r, soft):
    """Four-point star glint."""
    W, H = img.size
    sp = Image.new("L", (W, H), 0)
    ImageDraw.Draw(sp).polygon([(cx, cy - r), (cx + r * 0.12, cy - r * 0.12), (cx + r, cy), (cx + r * 0.12, cy + r * 0.12),
                                (cx, cy + r), (cx - r * 0.12, cy + r * 0.12), (cx - r, cy), (cx - r * 0.12, cy - r * 0.12)], fill=255)
    img.paste(Image.new("RGBA", (W, H), AMBER + (255,)), (0, 0), sp.filter(ImageFilter.GaussianBlur(soft * 0.05)))
    img.paste(Image.new("RGBA", (W, H), (255, 246, 220, 255)), (0, 0), sp)


def logo_voxel(style):
    """Wordmark built from voxels and rendered in Blender (brand_render.py
    word_<style>), with a soft dark halo so it reads over busy art.
    Returns (image, spark centre at the end of the word)."""
    im = Image.open(os.path.join(RENDERS, "word_%s.png" % style)).convert("RGBA")
    a = np.asarray(im).copy()
    a[a[..., 3] < 24] = 0          # denoiser leaves faint alpha over empty sky
    im = Image.fromarray(a, "RGBA")
    im = im.crop(im.getbbox())
    pad = int(im.height * 0.25)
    W, H = im.width + pad * 2, im.height + pad * 2
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    a = im.getchannel("A")
    halo = Image.new("L", (W, H), 0)
    halo.paste(a, (pad, pad))
    halo = halo.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(pad * 0.35))
    out.paste(Image.new("RGBA", (W, H), (4, 6, 12, 255)), (0, 0), halo.point(lambda v: v * 0.7))
    out.alpha_composite(bloom(im, 0.92 if style == "armour" else 0.8, (4, 14), 0.5), (pad, pad))
    sx, sy = pad + im.width + pad * 0.3, pad + im.height * 0.15
    spark(out, sx, sy, im.height * 0.28, im.height)
    bb = out.getbbox()
    return out.crop(bb), (sx - bb[0], sy - bb[1])


LOGOS = {"steel": logo_steel,
         "voxel_armour": lambda t=None: logo_voxel("armour"), "voxel_neon": lambda t=None: logo_voxel("neon")}
LOGO_STYLE = "voxel_neon"     # Angus picked the voxel stealth title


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


# HD planets behind the battle: (render, centre x, centre y, diameter), as
# fractions of the splash width (x, size) and height (y)
PLANETS = [("planet_gas", 0.13, 0.30, 0.30), ("planet_frozen", 0.60, 0.40, 0.05),
           ("planet_temperate", 0.84, 1.08, 0.74)]


def place_planet(img, name, cx, cy, d):
    W, H = img.size
    pl = Image.open(os.path.join(RENDERS, name + ".png")).convert("RGBA")
    pl = pl.crop(pl.getbbox())
    s = int(W * d)
    pl = pl.resize((s, s), Image.LANCZOS)
    img.alpha_composite(pl, (int(W * cx - s / 2), int(H * cy - s / 2)))


def key_art(W, H, scene="battle"):
    """Stars, nebula, the game's HD planets and the voxel battle render
    (cover-fitted) with bloom. Returns (image, overlay points in px)."""
    img = starfield(W, H)
    img.alpha_composite(nebula(W, H))
    for name, cx, cy, d in PLANETS:
        place_planet(img, name, cx, cy, d)
    hero = Image.open(os.path.join(RENDERS, scene + ".png")).convert("RGBA")
    meta = json.load(open(os.path.join(RENDERS, scene + ".json")))
    sc = max(W / hero.width, H / hero.height)
    if sc != 1:
        hero = hero.resize((round(hero.width * sc), round(hero.height * sc)), Image.LANCZOS)
    off = ((W - hero.width) // 2, (H - hero.height) // 2)
    sc = hero.width / meta.pop("size")[0]       # points are in full-size render px
    img.alpha_composite(bloom(hero, 0.78, (5, 16, 50), 0.8), off)
    pts = {k: (v[0] * sc + off[0], v[1] * sc + off[1]) for k, v in meta.items()}
    ix, iy = pts["impact"]
    fl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(fl).ellipse([ix - 40, iy - 40, ix + 40, iy + 40], fill=(255, 120, 60, 70))
    img.alpha_composite(fl.filter(ImageFilter.GaussianBlur(20)))
    return img, pts


def splash(W=1920, H=1080, style=None, name=None):
    """Boot / web loading screen. Returns (image, overlay points in px)."""
    img, pts = key_art(W, H)
    # darken the top band so the wordmark sits on calm space
    top = vgrad(W, H, [(0, (0, 0, 0)), (0.42, (0, 0, 0)), (0.62, (0, 0, 0))]).convert("L")
    shade = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shade).rectangle([0, 0, W, H * 0.42], fill=175)
    shade = shade.filter(ImageFilter.GaussianBlur(H * 0.12))
    img.paste(Image.new("RGBA", (W, H), (3, 5, 10, 255)), (0, 0), shade)
    del top
    img = vignette(img, 0.5)
    lg, sp = LOGOS[style or LOGO_STYLE](name)
    lw = int(W * 0.56)
    k = lw / lg.width
    lh = int(lg.height * k)
    if lh > H * 0.26:
        lh = int(H * 0.26)
        k = lh / lg.height
        lw = int(lg.width * k)
    lg = lg.resize((lw, lh), Image.LANCZOS)
    lx, ly = (W - lw) // 2, int(H * 0.07)
    img.alpha_composite(lg, (lx, ly))
    pts["star"] = (lx + sp[0] * k, ly + sp[1] * k)
    d = ImageDraw.Draw(img)
    f = raj(int(H * 0.032))
    tw = d.textlength(TAGLINE, font=f)
    ty = ly + lh + int(H * 0.018)
    d.text(((W - tw) / 2 + 2, ty + 2), TAGLINE, font=f, fill=(0, 0, 0, 200))
    d.text(((W - tw) / 2, ty), TAGLINE, font=f, fill=(190, 202, 218, 255))
    # thin rules and hazard ticks top and bottom, like the concept sheets
    for y in (int(H * 0.035), H - int(H * 0.035)):
        d.line([(W * 0.04, y), (W * 0.96, y)], fill=(70, 80, 96, 255), width=2)
    for i in range(10):
        x = W * 0.04 + i * 22
        d.polygon([(x, H * 0.035 - 10), (x + 12, H * 0.035 - 10), (x + 4, H * 0.035 - 2), (x - 8, H * 0.035 - 2)], fill=ORANGE + (255,))
    return img.convert("RGB"), pts


def chamfer_mask(S, c=0.16):
    c = S * c
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).polygon([(c, 0), (S - 1, 0), (S - 1, S - 1 - c), (S - 1 - c, S - 1), (0, S - 1), (0, c)], fill=255)
    return m


def badge_frame(img, S, n=64):
    """The badge's rim, built from voxels like the ships: a gunmetal bed with
    a raised orange rail (lit from the top left) and hazard blocks. n cells
    across."""
    c = n * 0.16
    ys, xs = np.mgrid[0:n, 0:n]
    # cells in from the chamfered outline
    d = np.minimum.reduce([xs, ys, n - 1 - xs, n - 1 - ys,
                           np.floor((xs + ys - c) / 1.414), np.floor(((n - 1 - xs) + (n - 1 - ys) - c) / 1.414)]).astype(int)
    hgt = np.full((n, n), -1)          # how proud each cell stands; -1 is open
    hgt[(d >= 0) & (d <= 4)] = 0
    hgt[(d >= 1) & (d <= 3)] = 2
    col = np.zeros((n, n, 3))
    col[:] = GUN
    col[hgt == 2] = ORANGE
    lamp = (hgt == 2) & (d == 2) & ((xs + ys) % 16 < 2)
    col[lamp] = (255, 226, 160)
    for i in range(4):                 # hazard blocks, bottom left
        for y in range(4):
            x0 = 11 + i * 5 - y
            hgt[n - 10 + y, x0:x0 + 3] = 1
            col[n - 10 + y, x0:x0 + 3] = AMBER
    px = S // n
    out = np.zeros((n * px, n * px, 4), np.uint8)
    pad = np.pad(hgt, 1, constant_values=-1)
    rng = np.random.default_rng(4)
    for y, x in zip(*np.nonzero(hgt >= 0)):
        h = hgt[y, x]
        k = 1.0 + rng.uniform(-0.04, 0.04) + (0.1 if h == 2 and not lamp[y, x] else 0) - 0.18 * (x + y) / (2 * n)
        cell = np.empty((px, px, 3))
        cell[:] = col[y, x] * k
        e = max(1, px // 5)
        if pad[y, x + 1] < h:
            cell[:e] = cell[:e] * 0.55 + 115
        if pad[y + 1, x] < h:
            cell[:, :e] = cell[:, :e] * 0.7 + 70
        if pad[y + 2, x + 1] < h:
            cell[-e:] *= 0.45
        if pad[y + 1, x + 2] < h:
            cell[:, -e:] *= 0.6
        out[y * px:(y + 1) * px, x * px:(x + 1) * px, :3] = np.clip(cell, 0, 255)
        out[y * px:(y + 1) * px, x * px:(x + 1) * px, 3] = 255
    fr = Image.fromarray(out, "RGBA")
    sh = Image.new("RGBA", fr.size, (0, 0, 0, 0))
    sh.paste((0, 0, 0, 150), (0, 0), fr.getchannel("A"))
    sh = sh.filter(ImageFilter.GaussianBlur(px * 0.6))
    img.alpha_composite(sh.crop((0, 0, S - px // 2, S - px // 2)), (px // 2, px // 2))
    img.alpha_composite(fr)
    # clear of the chamfered corners
    a = np.asarray(img).copy()
    big = np.kron(d < 0, np.ones((px, px), bool))
    a[:big.shape[0], :big.shape[1]][big] = 0
    img.paste(Image.fromarray(a, "RGBA"))


def icon_art(S=1024):
    """Large app icon: the voxel Nightjar over the limb of an HD planet, in
    the badge."""
    bg = starfield(S, S, seed=9)
    bg.alpha_composite(nebula(S, S, seed=2))
    pl = Image.open(os.path.join(RENDERS, "planet_temperate.png")).convert("RGBA")
    pl = pl.crop(pl.getbbox())
    d = int(S * 1.5)
    bg.alpha_composite(pl.resize((d, d), Image.LANCZOS), (int(-S * 0.95), int(S * 0.5)))
    r = Image.open(os.path.join(RENDERS, "icon.png")).convert("RGBA").resize((S, S), Image.LANCZOS)
    bg.alpha_composite(bloom(r, 0.78, (S // 170, S // 50, S // 18), 0.8))
    bg = vignette(bg, 0.45)
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(bg, (0, 0), chamfer_mask(S))
    badge_frame(out, S)
    return out


def icon_mark(S=256, letter=None):
    """Small icon (favicon, taskbar): gunmetal badge, steel initial, cyan core.
    Detailed art turns to mush below ~64 px, so tiny sizes use this."""
    letter = letter or NAME[0]
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    img.paste(vgrad(S, S, [(0, (58, 66, 80)), (1, (20, 25, 34))]).convert("RGBA"), (0, 0), chamfer_mask(S))
    badge_frame(img, S)
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([S * 0.28, S * 0.26, S * 0.78, S * 0.76], fill=CYAN + (120,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(S * 0.09)))
    f = exo(int(S * 0.78))
    bb = f.getbbox(letter)
    lm = Image.new("L", (S, S), 0)
    ox = (S - (bb[2] - bb[0])) / 2 - bb[0] + S * 0.01
    oy = (S - (bb[3] - bb[1])) / 2 - bb[1] - S * 0.03
    ImageDraw.Draw(lm).text((ox, oy), letter, font=f, fill=255)
    key = lm.filter(ImageFilter.MaxFilter(int(S * 0.04) | 1))
    img.paste(Image.new("RGBA", (S, S), (14, 18, 26, 255)), (0, 0), key)
    img.paste(vgrad(S, S, [(0, (255, 255, 255)), (0.45, (214, 220, 230)), (0.52, (150, 158, 172)), (0.8, (226, 232, 240)), (1, (170, 178, 192))]).convert("RGBA"), (0, 0), lm)
    return img


def patch_shell(pts, W=1920, H=1080):
    """Point the web shell's animated impact flare and star glint at the new
    splash (CSS percentages of the 1920 x 1080 picture)."""
    p = os.path.join(ROOT, "godot", "web", "shell.html")
    s = open(p).read()
    for sel, key in (("#bb-impact", "impact"), ("#bb-star", "star")):
        x, y = pts[key]
        s = re.sub(r"(%s \{\s*position: absolute;\s*left: )[0-9.]+%%;(\s*top: )[0-9.]+%%;" % re.escape(sel),
                   lambda m: "%s%.2f%%;%s%.2f%%;" % (m.group(1), x / W * 100, m.group(2), y / H * 100), s)
    open(p, "w").write(s)


def options(name=None):
    """Logo candidates on the loading screen, for review."""
    os.makedirs(OPTIONS, exist_ok=True)
    for k, fn in LOGOS.items():
        try:
            lg, _ = fn(name)
        except FileNotFoundError as e:
            print("skip", k, e)
            continue
        lg.save(os.path.join(OPTIONS, "logo_%s.png" % k))
        im, _ = splash(style=k, name=name)
        im.save(os.path.join(OPTIONS, "splash_%s.jpg" % k), quality=90)
    print("logo options written to", OPTIONS)


def main():
    if "--options" in sys.argv:
        options()
        return
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(WEB, exist_ok=True)
    lg, _ = LOGOS[LOGO_STYLE](None)
    if lg.width > 1600:
        lg = lg.resize((1600, int(lg.height * 1600 / lg.width)), Image.LANCZOS)
    lg.save(os.path.join(OUT, "logo.png"))
    sp, pts = splash()
    sp.save(os.path.join(OUT, "splash.png"))
    with open(os.path.join(OUT, "splash.json"), "w") as f:
        json.dump({k: [round(v[0], 1), round(v[1], 1)] for k, v in pts.items()}, f, indent=1)
    patch_shell(pts)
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
    print("brand art written to", OUT)


if __name__ == "__main__":
    main()
