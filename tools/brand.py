#!/usr/bin/env python3
"""Build the Beltbreaker brand art: logo, boot/loading splash and app icons.

Run `python3 tools/brand.py` (needs Pillow and numpy). Writes
godot/assets/brand/{logo.png, splash.png, icon.png, icon.ico} and
godot/icon.png. Everything is drawn here from the bundled OFL fonts and the
voxel preview renders in art/voxel/previews, in the colour language of the
concept sheets: white/light grey armour, gunmetal structure, orange safety
accents, amber glow and blue/cyan emissives.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
FONTS = os.path.join(ROOT, "godot", "assets", "fonts")
OUT = os.path.join(ROOT, "godot", "assets", "brand")
PREV = os.path.join(ROOT, "art", "voxel", "previews")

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


def logo(width=1600):
    """BELTBREAKER wordmark: heavy italic, brushed-steel fill, dark keyline,
    orange swoosh and a spark, on a transparent background."""
    text = "BELTBREAKER"
    size = int(width * 0.135)
    f = exo(size)
    pad = int(size * 0.5)
    bbox = f.getbbox(text)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    W, H = tw + pad * 2, th + pad * 2
    org = (pad - bbox[0], pad - bbox[1])
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).text(org, text, font=f, fill=255)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # orange swoosh under the word: a tapered band that sweeps up to the right
    sw = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(sw)
    y0 = pad + th * 1.10
    top, bot = [], []
    for k in range(80):
        t = k / 79.0
        x = pad * 0.35 + t * (tw + pad * 1.1)
        y = y0 + th * 0.04 * (1 - t) - th * 0.30 * t ** 3
        r = th * (0.015 + 0.11 * np.sin(np.pi * min(1.0, t * 1.1)) ** 0.9)
        top.append((x, y - r))
        bot.append((x, y + r))
    d.polygon(top + bot[::-1], fill=255)
    sw = sw.filter(ImageFilter.GaussianBlur(1.0))
    glow = sw.filter(ImageFilter.GaussianBlur(size * 0.08))
    img.paste(Image.new("RGBA", (W, H), ORANGE + (255,)), (0, 0), glow.point(lambda v: v * 0.6))
    img.paste(Image.new("RGBA", (W, H), ORANGE + (255,)), (0, 0), sw)
    # keyline and drop shadow
    stroke = mask.filter(ImageFilter.MaxFilter(int(size * 0.07) | 1))
    shadow = stroke.filter(ImageFilter.GaussianBlur(size * 0.04))
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    img.paste(sh, (int(size * 0.03), int(size * 0.05)), shadow.point(lambda v: v * 0.8))
    img.paste(Image.new("RGBA", (W, H), (18, 22, 30, 255)), (0, 0), stroke)
    # thin orange inner rim on the keyline's lower edge
    rim = mask.filter(ImageFilter.MaxFilter(int(size * 0.035) | 1))
    rim_img = vgrad(W, H, [(0, (90, 96, 108)), (0.6, (60, 64, 74)), (1, ORANGE)]).convert("RGBA")
    img.paste(rim_img, (0, 0), rim)
    # brushed steel fill: bright top, grey band, bright lower lip
    fy0, fy1 = (pad) / H, (pad + th) / H
    steel = vgrad(W, H, [(0, WHITE), (fy0, (252, 253, 255)), (fy0 + (fy1 - fy0) * 0.45, (206, 212, 222)),
                         (fy0 + (fy1 - fy0) * 0.52, (150, 158, 172)), (fy0 + (fy1 - fy0) * 0.8, (222, 228, 236)),
                         (fy1, (176, 184, 198)), (1, (176, 184, 198))])
    noise = (np.random.default_rng(7).normal(0, 5, (H, W))).astype(np.int16)
    sa = np.clip(np.asarray(steel).astype(np.int16) + noise[:, :, None], 0, 255).astype(np.uint8)
    img.paste(Image.fromarray(sa, "RGB").convert("RGBA"), (0, 0), mask)
    # spark: a four-point star on the swoosh tip
    sp = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(sp)
    cx, cy, r = pad + tw + pad * 0.42, y0 - th * 0.30, th * 0.34
    d.polygon([(cx, cy - r), (cx + r * 0.12, cy - r * 0.12), (cx + r, cy), (cx + r * 0.12, cy + r * 0.12),
               (cx, cy + r), (cx - r * 0.12, cy + r * 0.12), (cx - r, cy), (cx - r * 0.12, cy - r * 0.12)], fill=255)
    img.paste(Image.new("RGBA", (W, H), AMBER + (255,)), (0, 0), sp.filter(ImageFilter.GaussianBlur(size * 0.05)))
    img.paste(Image.new("RGBA", (W, H), (255, 246, 220, 255)), (0, 0), sp)
    return img.crop(img.getbbox())


def keyed(path, box, thresh=14):
    """Crop a voxel preview render and turn its near-black backdrop clear."""
    im = Image.open(path).convert("RGB").crop(box)
    a = np.asarray(im).astype(np.int16)
    lum = a.max(axis=2)
    alpha = np.clip((lum - thresh) * 12, 0, 255).astype(np.uint8)
    out = im.convert("RGBA")
    out.putalpha(Image.fromarray(alpha, "L"))
    return out.crop(out.getbbox())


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


def splash(W=1920, H=1080):
    """Boot / web loading screen: voxel ship mining a rock under the logo."""
    img = starfield(W, H)
    ship = keyed(os.path.join(PREV, "vx_ship_prospector.png"), (0, 60, 560, 440))
    rock = keyed(os.path.join(PREV, "vx_rock_03.png"), (100, 20, 540, 400))
    rock2 = keyed(os.path.join(PREV, "vx_rock_06.png"), (100, 20, 540, 420)) if os.path.exists(os.path.join(PREV, "vx_rock_06.png")) else rock
    rock2 = keyed(os.path.join(PREV, "vx_rock_01.png"), (100, 20, 540, 420))
    # pixel-crisp upscale of the voxel renders
    def up(im, s):
        return im.resize((int(im.width * s), int(im.height * s)), Image.NEAREST)
    r1 = up(rock, 1.55)
    r2 = up(rock2, 0.7)
    sh = up(ship, 1.25)
    rx, ry = int(W * 0.63), int(H * 0.42)
    img.alpha_composite(r1, (rx, ry))
    sx, sy = int(W * 0.22), int(H * 0.50)
    # mining beam from the ship's nose to the rock, amber core with glow
    beam = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(beam)
    a = (sx + sh.width * 0.97, sy + sh.height * 0.18)
    b = (rx + r1.width * 0.22, ry + r1.height * 0.45)
    d.line([a, b], fill=ORANGE + (255,), width=26)
    beam = beam.filter(ImageFilter.GaussianBlur(14))
    for _ in range(3):
        img.alpha_composite(beam)
    d = ImageDraw.Draw(img)
    d.line([a, b], fill=(255, 226, 160, 255), width=6)
    hit = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(hit).ellipse([b[0] - 46, b[1] - 46, b[0] + 46, b[1] + 46], fill=AMBER + (220,))
    img.alpha_composite(hit.filter(ImageFilter.GaussianBlur(18)))
    img.alpha_composite(sh, (sx, sy))
    # logo and strapline
    lg = logo(1400)
    lw = int(W * 0.62)
    lg = lg.resize((lw, int(lg.height * lw / lg.width)), Image.LANCZOS)
    img.alpha_composite(lg, ((W - lw) // 2, int(H * 0.10)))
    d = ImageDraw.Draw(img)
    f = raj(int(H * 0.034))
    tag = "INDUSTRIAL  ASTEROID  MINING   //   DEEP-BELT  OPERATIONS"
    tw = d.textlength(tag, font=f)
    ty = int(H * 0.10) + lg.height + int(H * 0.025)
    d.text(((W - tw) / 2, ty), tag, font=f, fill=(170, 182, 198, 255))
    # hazard stripe frame top and bottom, thin rules like the concept sheets
    for y in (int(H * 0.035), H - int(H * 0.035)):
        d.line([(W * 0.04, y), (W * 0.96, y)], fill=(70, 80, 96, 255), width=2)
    for i in range(10):
        x = W * 0.04 + i * 22
        d.polygon([(x, H * 0.035 - 10), (x + 12, H * 0.035 - 10), (x + 4, H * 0.035 - 2), (x - 8, H * 0.035 - 2)], fill=ORANGE + (255,))
    return img.convert("RGB")


def icon(S=512):
    """App icon: chamfered gunmetal badge, orange safety rim, steel B, cyan core."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = S * 0.16
    poly = [(c, 0), (S - 1, 0), (S - 1, S - 1 - c), (S - 1 - c, S - 1), (0, S - 1), (0, c)]
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    img.paste(vgrad(S, S, [(0, (58, 66, 80)), (1, (20, 25, 34))]).convert("RGBA"), (0, 0), m)
    d = ImageDraw.Draw(img)
    w = int(S * 0.045)
    inset = [(c + w * 0.4, w), (S - 1 - w, w), (S - 1 - w, S - 1 - c - w * 0.4), (S - 1 - c - w * 0.4, S - 1 - w), (w, S - 1 - w), (w, c + w * 0.4)]
    d.line(inset + [inset[0]], fill=ORANGE + (255,), width=w, joint="curve")
    # hazard ticks on the lower-left
    for i in range(4):
        x = S * 0.12 + i * S * 0.07
        d.polygon([(x, S * 0.87), (x + S * 0.04, S * 0.87), (x + S * 0.015, S * 0.92), (x - S * 0.025, S * 0.92)], fill=AMBER + (255,))
    # cyan emissive core behind the letter
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([S * 0.28, S * 0.26, S * 0.78, S * 0.76], fill=CYAN + (120,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(S * 0.09)))
    f = exo(int(S * 0.78))
    bb = f.getbbox("B")
    lm = Image.new("L", (S, S), 0)
    ox = (S - (bb[2] - bb[0])) / 2 - bb[0] + S * 0.01
    oy = (S - (bb[3] - bb[1])) / 2 - bb[1] - S * 0.03
    ImageDraw.Draw(lm).text((ox, oy), "B", font=f, fill=255)
    key = lm.filter(ImageFilter.MaxFilter(int(S * 0.04) | 1))
    img.paste(Image.new("RGBA", (S, S), (14, 18, 26, 255)), (0, 0), key)
    img.paste(vgrad(S, S, [(0, (255, 255, 255)), (0.45, (214, 220, 230)), (0.52, (150, 158, 172)), (0.8, (226, 232, 240)), (1, (170, 178, 192))]).convert("RGBA"), (0, 0), lm)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    lg = logo(1600)
    lg.save(os.path.join(OUT, "logo.png"))
    splash().save(os.path.join(OUT, "splash.png"))
    ic = icon(512)
    ic.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "icon.png"))
    ic.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, "godot", "icon.png"))
    ic.save(os.path.join(OUT, "icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("brand art written to", OUT)


if __name__ == "__main__":
    main()
