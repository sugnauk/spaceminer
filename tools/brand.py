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
    m = (np.clip(np.asarray(render(depth))[..., :1].astype(np.float32) / 255, 0, 1) ** power) * k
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


def camp():
    """Sunset camp: a landed ship and a fire under a gas giant."""
    img = sky([(0, (28, 26, 66)), (0.25, (84, 62, 128)), (0.45, (196, 112, 140)), (0.62, (255, 190, 150)), (1, (255, 210, 170))])
    stars(img, 345, 450)
    planet(img, "planet_gas", 1515, 255, 495, 0.9, (240, 170, 170), 0.35)
    glow(img, 450, 630, 630, 135, (255, 215, 170), 0.6)
    img.alpha_composite(bloom(haze(render("camp"), "camp_d", (238, 160, 150), (200, 130, 150), 0.62, 1.3), 0.8, (6, 21, 54), 0.6))
    img = vignette(img, 0.32)
    title(img, "warm", 96, 60, 780, (46, 26, 60), (255, 240, 225), False, 0.6)
    return img, {"bar": [96, 990, 840], "col": "#82be8c", "dark": "#34383e", "motes": "#ffc070", "drift": [14, -60], "glow_col": "#ffb060", "glow_r": 110}


def belt():
    """Asteroid belt: mining over an ice world."""
    img = sky(SPACE)
    stars(img, 3300, 700, 5)
    img.alpha_composite(nebula(W, H, 9))
    planet(img, "planet_frozen", 1515, 960, 1350)
    img.alpha_composite(bloom(render("belt"), 0.8, (6, 21, 60), 0.6))
    img = vignette(img, 0.45)
    title(img, "ice", 96, 84, 780, (2, 4, 10), (190, 225, 240), False, 0.75)
    return img, {"bar": [96, 990, 840], "col": "#5ad7f0", "dark": "#162a3a", "motes": "#a8d4e0", "drift": [-26, 8], "glow_col": "#8ff0ff", "glow_r": 90}


def maw():
    """The Vharr mothership, all of it, head on."""
    img = sky(SPACE)
    stars(img, 3300, 700, 5)
    glow(img, 960, 570, 840, 450, (150, 14, 30), 0.55)
    glow(img, 960, 495, 390, 300, (255, 60, 50), 0.25)
    stars(img, 1080, 420, 4)
    img.alpha_composite(bloom(render("maw"), 0.8, (6, 21, 60), 0.7))
    img = vignette(img, 0.6)
    title(img, "red", 960, 39, 750, (10, 0, 4), (240, 215, 215), True, 0.95)
    return img, {"bar": [540, 990, 840], "col": "#e12836", "dark": "#301016", "motes": "#ff6a5a", "drift": [0, -34], "glow_col": "#ff4a4a", "glow_r": 160, "sides": True}


SCREENS = {"camp": camp, "belt": belt, "maw": maw}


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
