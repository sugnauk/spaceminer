#!/usr/bin/env python3
"""The capitals' own houses, trees, posts and stalls, small, for the flight
down to a city (godot/src/planets/fly_tiles.gd).

Each model is cut at 8 blocks to a tile seen from above (colour, and in alpha
its height) and drawn once from the front at 16 points to a tile, so a house
you fly past has its own roof, windows and door. Reads the finished models in
godot/assets/voxel; writes godot/assets/fly/<group>_top.png, _front.png and
.json: a group for what every city uses and one for each look's houses.

Run it after changing a model a city stands on, or adding a house design:
    python3 art/voxel/pipeline/fly_kit.py

Top: r, g, b, height in small blocks (0..127), +128 if the colour is its own;
without, it tints the house's paint. Front: r, g, b, then 0 nothing there, 64
paint, 128 and up its own colour, brighter the more it glows.
"""
import glob
import json
import os
import re

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(HERE, "..", "..", "..", "godot")
VOX = os.path.join(GODOT, "assets", "voxel")
OUT = os.path.join(GODOT, "assets", "fly")
TILE = 24.0                      # world units to a tile
N = 8                            # small blocks to a tile
C = 16                           # points to a tile, from the front
LOOKS = ["neon", "hive", "rust", "ice", "sand", "glass"]
# What stands about in a city, and how much bigger than its model.
COMMON = {"vx_city_tower_%d" % i: 2.19 for i in range(8)} | {
    "vx_city_arcology": 2.0, "vx_city_ctower": 1.0, "vx_city_departures": 1.0, "vx_city_billboard": 1.0, "vx_city_canopy": 1.0,
    "vx_city_rail_y": 1.5, "vx_city_rail_y_side": 1.5, "vx_city_neonpost": 1.0, "vx_city_sign_v": 1.0, "vx_city_foodcart": 1.0,
    "vx_city_stall": 1.0, "vx_city_fueltruck": 1.0, "vx_city_crawler": 1.0, "vx_city_fountain": 1.0, "vx_city_bench": 1.0, "vx_city_shop_shell": 1.0}
MORE = ["vx_cb_*", "vx_cd_booth", "vx_cd_column", "vx_cd_mast", "vx_cd_planter*", "vx_cd_pole", "vx_cd_stack*", "vx_cd_stall*", "vx_cd_tree*", "vx_cd_steamer",
    "vx_cd_trolley", "vx_cd_spec", "vx_cd_globe_base", "vx_fl_*", "vx_ter_tree_*", "vx_ter_boulder_[01]", "vx_ter_tanks", "vx_om_*", "vx_dw_*", "vx_ld_*",
    "vx_int_vending", "vx_int_clut_*", "vx_int_shopfront_low", "vx_int_kiosk_brand", "vx_int_fuel_cart", "vx_int_planter_big", "vx_int_platform_hero",
    "vx_sd_room_*", "vx_we_bin", "vx_we_bags*", "vx_we_tub", "vx_we_skip", "vx_we_drum", "vx_we_bar", "vx_we_wok", "vx_we_table", "vx_hs_*", "vx_rn_*",
    "vx_decor_tree_small", "vx_ph_tank", "vx_ob_*", "vx_vn_*", "vx_sm_vat*", "vx_gh_reactor", "vx_lab_reactor_*", "vx_hr_furnace_0", "vx_ltn_*"]


def models_in_use():
    """The models city maps really place: every name the generators mention."""
    src = ""
    for p in glob.glob(os.path.join(GODOT, "src", "planets", "c*.gd")) + [os.path.join(GODOT, "src", "planets", f) for f in ("surface_gen.gd", "flora.gd", "capitals.gd", "biomes.gd")]:
        if os.path.exists(p):
            src += open(p, encoding="utf-8").read()
    return src


def palette():
    im = np.array(Image.open(os.path.join(VOX, "palette.png")).convert("RGBA")).astype(np.float32) / 255.0
    return im


def load(name):
    """A model's voxels as material numbers [z, y, x], and its size of voxel."""
    j = json.load(open(os.path.join(VOX, name + ".json")))
    im = np.array(Image.open(os.path.join(VOX, name + ".png")).convert("RGBA"))
    w, h, d = j["w"], j["h"], j["depth"]
    v = np.zeros((d, h, w), np.uint8)
    for z in range(d):
        s = im[:h, (z + 1) * w:(z + 2) * w]
        v[z] = np.where(s[..., 3] > 127, s[..., 0], 0)
    v[(v == 238) | (v == 239)] = 0
    a = int(im[0, 0, 3])
    return j, v, a if a < 128 else 0


def whole(name):
    """The same with the pieces a tall model is cut into put back together:
    voxels, world units to one, where its middle lies in y, its colour book."""
    j, v, book = load(name)
    u = j["voxel"] * j.get("fine", 1.0)
    if "cuts" not in j:
        return v, u, v.shape[1] * 0.5, book
    parts = [(load(c[0])[1], c[1] / u, c[2] / u, int(c[3])) for c in j["cuts"]]
    lo = min(y - p.shape[1] * 0.5 for p, _, y, _ in parts)
    hi = max(y + p.shape[1] * 0.5 for p, _, y, _ in parts)
    side = max(abs(x) + p.shape[2] * 0.5 for p, x, _, _ in parts)
    deep = max(z + p.shape[0] for p, _, _, z in parts)
    wide = int(np.ceil(side * 2))
    out = np.zeros((deep, int(np.ceil(hi - lo)) + 1, wide), np.uint8)
    for p, x, y, z in parts:
        at = int(round(y - p.shape[1] * 0.5 - lo))
        ax = max(0, int(round(wide * 0.5 + x - p.shape[2] * 0.5)))
        part = out[z:z + p.shape[0], at:at + p.shape[1], ax:ax + p.shape[2]]
        p = p[:, :part.shape[1], :part.shape[2]]
        part[:] = np.where(p > 0, p, part)
    return out, u, -lo, book


SHELL = "vx_city_shop_shell"
# awning stripes, sign, wall, roof slabs, what stands on the roof
SHOPS = {SHELL: ((54, 59), 52, 34, (39, 5), "skylight"), SHELL + "_v2": ((43, 59), 11, 33, (35, 34), "garden"), SHELL + "_v3": ((23, 59), 73, 36, (38, 40), "solar")}
SHIPS = ("vx_ship_harrow", "vx_ship_badger", "vx_ship_albatross")
PADS = (15, 24)                 # surface_gen.gd PAD and PAD_L
SHIP_LONG = 0.92                # of its pad: fly_tiles.gd


def shop(style):
    """The walk-in shops have no roof and no front, so that you see into them on
    foot. From the air they get both: lit windows under an awning and a roof
    with something on it."""
    v, u, mid, book = whole(SHELL)
    awning, sign, wall, slabs, roof = SHOPS[style]
    d, h, w = v.shape
    v = np.concatenate([v[:27], np.zeros((17, h, w), np.uint8)])
    v = np.concatenate([v, np.zeros((44, 6, w), np.uint8)], axis=1)
    zz, yy, xx = np.mgrid[0:44, 0:h + 6, 0:w]
    s = h - 3                   # the front wall
    v[:28, s, :] = wall
    v[:28, 2:s, :4] = v[:28, 2:s, -4:] = wall
    glass = (yy == s) & (zz >= 5) & (zz < 19) & (xx >= 5) & (xx < w - 5)
    v[glass] = np.where((zz[glass] - 5) % 7 == 0, 45, np.where((xx[glass] * 7 + zz[glass] // 7 * 5) % 11 < 4, 11, 18))
    r = np.random.RandomState(len(style))
    for x in range(7, w - 10, 7):               # wares on the shelves
        for z in (6, 13):
            v[z:z + 2 + r.randint(4), s, x:x + 2 + r.randint(3)] = (45, 46, 35, 22, 43)[r.randint(5)]
    v[glass & ((xx - 5) % 15 == 0)] = 20
    door = (yy == s) & (zz >= 1) & (zz < 18) & (abs(xx - w // 2) < 7)
    v[door] = np.where((abs(xx[door] - w // 2) == 6) | (xx[door] == w // 2) | (zz[door] > 15), 20, 11)
    hood = (yy > s) & (yy < s + 7) & (zz == 23 - (yy - s) // 2) & (xx >= 3) & (xx < w - 3)
    v[hood] = np.where(xx[hood] // 5 % 2 == 0, awning[0], awning[1])
    v[24:30, s + 1, 30:w - 30] = 20
    for x in range(34, w - 34):  # letters
        if x % 7 < 5:
            v[25:29, s + 1, x] = np.where(np.arange(4) == x // 7 * 3 % 4, 20, sign)
    v[27, :s + 1, :] = np.where((yy[0, :s + 1] // 12 + xx[0, :s + 1] // 12) % 2 == 0, slabs[0], slabs[1])
    for part in (np.s_[27:30, :3, :], np.s_[27:30, s - 2:s + 1, :], np.s_[27:30, :s, :3], np.s_[27:30, :s, -3:]):
        v[part] = 36 if wall != 36 else 32

    def box(x, y, z, a, b, c, m):
        v[27:27 + z + c, y:y + b, x:x + a] = m
    if roof == "skylight":
        v[27:31, 20:56, 34:96] = 7
        panes = np.where((xx[0, 22:54, 36:94] % 10 == 0) | (yy[0, 22:54, 36:94] % 11 == 0), 7, np.where(xx[0, 22:54, 36:94] // 10 % 3 == 1, 18, 11))
        v[30, 22:54, 36:94] = panes
        for x in (8, 104):
            box(x, 16, 2, 16, 14, 4, 26)
            box(x + 3, 19, 6, 10, 8, 1, 6)
        box(106, 46, 0, 12, 12, 9, 7)
    elif roof == "garden":
        for x, y, a, b in ((8, 10, 46, 16), (8, 52, 46, 14), (76, 52, 46, 14)):
            box(x, y, 0, a, b, 4, 33)
            r = np.random.RandomState(x + y)
            for _ in range(a * b // 9):
                px, py = x + 2 + r.randint(a - 5), y + 2 + r.randint(b - 5)
                v[27:32 + r.randint(5), py:py + 3, px:px + 3] = (51, 51, 43, 51, 54, 19)[r.randint(6)]
        for x in range(8, 122, 8):      # a string of lamps
            box(x, 38, 0, 2, 2, 8, 18)
        box(80, 10, 0, 34, 20, 8, 45)
        box(84, 14, 8, 26, 12, 2, 59)
    else:
        for x in (10, 34, 58):
            for y in (12, 42):
                box(x, y, 0, 20, 24, 4, 24)
                v[30, y + 1:y + 23, x + 1:x + 19] = np.where((xx[0, y + 1:y + 23, x + 1:x + 19] % 6 == 0) | (yy[0, y + 1:y + 23, x + 1:x + 19] % 8 == 0), 24, 13)
        box(90, 12, 0, 26, 26, 12, 22)
        box(94, 16, 12, 18, 18, 1, 45)
        box(92, 50, 0, 24, 14, 5, 26)
        box(95, 53, 5, 7, 8, 1, 6)
        box(106, 53, 5, 7, 8, 1, 6)
    return v, u, mid, book


def ship_sides(pal, name, pad):
    """A ship on a pad seen from behind, then from its side, a pad's width
    each; the side begins half a tile on (planet_fly.gdshader's corners)."""
    v, _, _, book = whole(name)
    long = int(pad * N * SHIP_LONG)
    k = v.shape[2] / long       # voxels to a small block
    pp = k * N / C              # to a point
    rows = int(v.shape[0] / pp) + 6
    out = np.zeros((rows, pad * C * 2, 4), np.uint8)
    for side in (0, 1):
        w = v.swapaxes(1, 2)[:, :, :] if side == 0 else v       # [z, away from you, across]
        first = np.argmax(w > 0, axis=1)
        face = np.take_along_axis(w, first[:, None], axis=1)[:, 0]
        if side:
            face = face[:, ::-1]                                # its nose is up the page
        rgb, _, glow = colours(pal, face, book, False)
        n = int(face.shape[1] / pp)
        x0 = (pad * C - n) // 2 + side * (pad * C + C // 2)
        for y in range(rows - 5):
            for x in range(n):
                z, i = int((y + 0.5) * pp), int((x + 0.5) * pp)
                if z < face.shape[0] and face[z, i] and x0 + x < out.shape[1]:
                    out[rows - 5 - y, x0 + x, :3] = np.clip(rgb[z, i] * 255.0, 0, 255)
                    out[rows - 5 - y, x0 + x, 3] = 128 + int(min(127, glow[z, i] * 60))
    return out


def colours(pal, mat, book, house):
    """Colour, paint (0 own, 1 wall, 2 trim) and glow of every material."""
    row = np.where((mat >= 192) & (mat < 224), book * 2, 0)
    rgb = pal[row, mat][..., :3].copy()
    glow = np.minimum(pal[row + 1, mat][..., 0] * 4.0, 2.0)
    paint = np.zeros(mat.shape, np.uint8)
    if house:
        paint[mat == 3] = 1
        paint[mat == 4] = 2
        rgb[mat == 3] = 0.5
        rgb[mat == 4] = 0.33
    return rgb, paint, glow


def bake(pal, name, k, house):
    v, u, mid, book = shop(name) if name in SHOPS else whole(name)
    u *= k
    d, h, w = v.shape
    if not v.any():
        return None
    foot = v.max(axis=0) > 0
    low = np.argmax(v.max(axis=(1, 2)) > 0) * u
    if low > 14.0 or d * u < 13.0:          # hangs over the street, or lies flat on it
        return None
    if house:
        tw, th = 5, 3 if "_low_" in name else 4
    else:
        ys, xs = np.where(foot)
        tw = max(1, int(round((xs.max() - xs.min() + 1) * u / TILE)))
        th = max(1, int(round((ys.max() - ys.min() + 1) * u / TILE)))
    # from above
    top = np.zeros((th * N, tw * N, 4), np.uint8)
    zs = np.arange(1, d + 1)[:, None, None]
    high = (np.where(v > 0, zs, 0)).max(axis=0)
    topm = np.take_along_axis(v, np.maximum(high - 1, 0)[None], axis=0)[0]
    rgb, paint, glow = colours(pal, topm, book, house)
    if not house and d * u > 30.0 and max(np.ptp(np.where(foot)[1]), np.ptp(np.where(foot)[0])) * u < min(42.0, d * u * 0.6):      # a post: its arm hangs free
        high = np.where((v > 0).sum(axis=0) * (6 if d * u > 100.0 else 3) >= high, high, 0)
    fit = 1.0 if house else min(1.15, max(0.6, (tw * TILE) / max(1.0, (np.ptp(np.where(foot)[1]) + 1) * u)))
    s = TILE / N / u / fit
    for y in range(th * N):
        y0 = (y - th * N * 0.5) * s + mid
        ya, yb = max(0, int(round(y0))), min(h, max(int(round(y0 + s)), int(round(y0)) + 1))
        for x in range(tw * N):
            x0 = (x - tw * N * 0.5) * s + w * 0.5
            xa, xb = max(0, int(round(x0))), min(w, max(int(round(x0 + s)), int(round(x0)) + 1))
            if ya >= yb or xa >= xb:
                continue
            hh = high[ya:yb, xa:xb]
            m = hh.max()
            if m == 0 or (hh > 0).sum() * 3 < hh.size:
                continue
            at = hh >= m - 1
            p = paint[ya:yb, xa:xb][at]
            own = (p == 0).sum() * 2 >= p.size
            c = rgb[ya:yb, xa:xb][at][(p == 0) == own].mean(axis=0)
            top[y, x, :3] = np.clip(c * 255.0, 0, 252 if own else 255)
            top[y, x, 3] = min(127, max(1, int(round(m * u / TILE * N)))) + (128 if own else 0)
    if not (top[..., 3] % 128).any():
        return None
    # from the front
    fh = int(np.ceil(d * u / TILE * C))
    fw = tw * C
    from_south = v[:, ::-1]
    first = np.argmax(from_south > 0, axis=1)
    face = np.take_along_axis(from_south, first[:, None], axis=1)[:, 0]
    rgb, paint, glow = colours(pal, face, book, house)
    front = np.zeros((fh, fw, 4), np.uint8)
    s = TILE / C / u
    for z in range(fh):
        zi = min(d - 1, int((z + 0.5) * s))
        for x in range(fw):
            xi = int(((x + 0.5) - fw * 0.5) * s / fit + w * 0.5)
            if xi < 0 or xi >= w or face[zi, xi] == 0:
                continue
            front[fh - 1 - z, x, :3] = np.clip(rgb[zi, xi] * 255.0, 0, 255)
            front[fh - 1 - z, x, 3] = 64 if paint[zi, xi] else 128 + int(min(127, glow[zi, xi] * (15 if name in SHOPS else 60)))
    return top, front


def pack(items, across):
    """Shelves: name -> (x, y), and how tall the sheet is."""
    at, x, y, tall = {}, 0, 0, 0
    for n, w, h in sorted(items, key=lambda i: (-i[2], i[0])):
        if x + w > across:
            x, y, tall = 0, y + tall, 0
        at[n] = (x, y)
        x += w
        tall = max(tall, h)
    return at, y + tall


def write(pal, group, names):
    got = {}
    for n, k, house in names:
        b = bake(pal, n, k, house)
        if b:
            got[n] = b
    if group == "common":
        for n in SHIPS:
            for pad in PADS:
                got["%s@%d" % (n, pad)] = np.zeros((N, N, 4), np.uint8), ship_sides(pal, n, pad)
    ta, th = pack([(n, b[0].shape[1], b[0].shape[0]) for n, b in got.items()], 512)
    fa, fh = pack([(n, b[1].shape[1], b[1].shape[0]) for n, b in got.items()], 1024)
    top = np.zeros((th, 512, 4), np.uint8)
    front = np.zeros((fh, 1024, 4), np.uint8)
    out = {}
    for n in sorted(got):
        t, f = got[n]
        (x, y), (fx, fy) = ta[n], fa[n]
        top[y:y + t.shape[0], x:x + t.shape[1]] = t
        front[fy:fy + f.shape[0], fx:fx + f.shape[1]] = f
        out[n] = [x // N, y // N, t.shape[1] // N, t.shape[0] // N, fx, fy, f.shape[1], f.shape[0]]
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(top).save(os.path.join(OUT, group + "_top.png"), optimize=True)
    Image.fromarray(front).save(os.path.join(OUT, group + "_front.png"), optimize=True)
    with open(os.path.join(OUT, group + ".json"), "w") as f:
        json.dump(out, f, separators=(",", ":"), sort_keys=True)
        f.write("\n")
    print(group, len(out), "models", top.shape[:2], front.shape[:2])


def main():
    pal = palette()
    src = models_in_use()
    names = dict(COMMON)
    for pat in MORE:
        for p in glob.glob(os.path.join(VOX, pat + ".json")):
            n = os.path.basename(p)[:-5]
            if n in names or re.search(r"_s\d+$", n) or n.endswith("_bare") or re.match(r"vx_cb_(block|low)_", n):
                continue
            stem = re.sub(r"(_v\d+)?(_\d+)?(_[lr])?$", "", n)
            if n in src or stem in src or n.rsplit("_", 1)[0] in src:
                names[n] = 1.0
    names.update({n: 1.0 for n in SHOPS})
    write(pal, "common", [(n, k, False) for n, k in sorted(names.items())])
    for look in LOOKS:
        houses = [os.path.basename(p)[:-5] for p in glob.glob(os.path.join(VOX, "vx_ho_%s_*.json" % look))]
        write(pal, look, [(n, 1.0, True) for n in sorted(houses) if not re.search(r"_s\d+$", n)])


if __name__ == "__main__":
    main()
