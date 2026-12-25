#!/usr/bin/env python3
"""The places behind the ships on Broadside's cards (src/broadside/edition.gd):
24 pictures of space on one sheet, art/broadside/places.png, in the
same cells as the ships' own pictures. Planets, nebulas and suns are painted
here; the rocks, stations and great ships in them are the game's own models,
photographed onto art/broadside/props.png by godot/tools/broadside_ships.gd
(sheet "props"). Who flies where: PLACES in edition.gd.

    python3 tools/broadside_places.py, then tools/broadside_pack.py
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H, COLS = 240, 144, 6
YY, XX = np.mgrid[0:H, 0:W].astype(float)
PROPS = Image.open(os.path.join(ROOT, "art/broadside/props.png")).convert("RGBA")
ROCKS = [0, 1, 2, 3]
HOT, CRYSTAL = 4, 5
DOME, SPIRE, CROSS, BASTION, FROST, GATE = range(6, 12)
T_CONCORD, T_RUST, T_VHARR, M_CONCORD, M_RUST, M_VHARR = range(12, 18)
B_CONCORD, B_RUST, W_CONCORD, W_RUST, FERMATA = range(18, 23)
SUN = np.array([-0.55, -0.45, 0.7]) / np.linalg.norm([-0.55, -0.45, 0.7])


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def noise(p, seed):
    """Smooth noise 0..1 at points p (..., 3)."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        q = i + o
        n = (q[..., 0] * 374761393 + q[..., 1] * 668265263 + q[..., 2] * 2147483647 + seed * 974711) & 0xffffffff
        n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
        v = ((n ^ (n >> 16)) & 0xffff) / 65535.0
        w = np.prod(np.where(o == 1, f, 1 - f), axis=-1)
        out = out + v * w
    return out


def fbm(p, seed, octaves=5):
    s, a, t = 0.0, 0.5, 0.0
    for k in range(octaves):
        s = s + a * noise(p * 2 ** k, seed + k)
        t += a
        a *= 0.5
    return s / t


def ramp(v, cols):
    """v 0..1 along a list of colours."""
    c = np.array([rgb(q) for q in cols])
    x = np.clip(v, 0, 1) * (len(c) - 1)
    i = np.minimum(x.astype(int), len(c) - 2)
    f = (x - i)[..., None]
    return c[i] * (1 - f) + c[i + 1] * f


class Place:
    def __init__(self, seed, deep, clouds=(), stars=90):
        self.seed = seed
        self.rng = np.random.default_rng(seed)
        self.im = np.ones((H, W, 3)) * rgb(deep)
        flat = np.stack([XX / 62.0, YY / 62.0, np.full_like(XX, seed * 3.7)], -1)
        warp = fbm(flat * 1.3, seed + 50, 3)
        for k, (col, much) in enumerate(clouds):
            n = fbm(flat + (warp * 1.6)[..., None] + k * 9.1, seed + 9 * k)
            self.im += rgb(col) * (np.clip(n * 2.3 - 0.85, 0, 1) ** 1.6 * much)[..., None]
        for _ in range(stars):
            x, y = self.rng.integers(0, W), self.rng.integers(0, H)
            a = self.rng.uniform(0.15, 0.9) ** 2
            self.im[y, x] += a * np.array([0.9, 0.95, 1.0])
            if a > 0.6:
                for d in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    self.im[(y + d[0]) % H, (x + d[1]) % W] += a * 0.25

    def glow(self, x, y, r, col, a, p=2.0):
        d = np.hypot(XX - x, YY - y) / r
        self.im += rgb(col) * (np.clip(1 - d, 0, 1) ** p * a)[..., None]

    def sun(self, x, y, r, col, core="#fff6dc"):
        self.glow(x, y, r * 9, col, 0.55, 2.4)
        self.glow(x, y, r * 3, col, 0.7, 1.6)
        d = np.hypot(XX - x, YY - y)
        m = np.clip(r - d + 0.5, 0, 1)[..., None]
        self.im = self.im * (1 - m) + rgb(core) * 1.05 * m

    def planet(self, x, y, r, cols, kind="rock", air="#88bbff", sun=SUN, ring=None, lights=None, freq=2.2, night=0.03):
        """cols: low ground to high, or the bands of a gas giant."""
        if ring:
            self._ring(x, y, r, ring, back=True)
        nx, ny = (XX - x) / r, (YY - y) / r
        d2 = nx * nx + ny * ny
        nz = np.sqrt(np.clip(1 - d2, 0, 1))
        n = np.stack([nx, ny, nz], -1)
        if kind == "gas":
            tilt = ny * 0.95 + nx * 0.28
            v = tilt * 3.2 + (fbm(np.stack([nx * 1.4 + 5, tilt * 7, nz], -1) * 1.6, self.seed) - 0.5) * 0.9
            v = 0.5 + 0.5 * np.sin(v * 2.4 + self.seed) * 0.8 + (fbm(n * np.array([2, 9, 2]) + 3, self.seed + 3) - 0.5) * 0.5
        else:
            v = np.clip((fbm(n * freq + 11, self.seed, 6) - 0.5) * 2.6 + 0.5, 0, 1)
        col = ramp(v, cols)
        if kind == "sea":                # clouds over it
            c = np.clip(fbm(n * np.array([2.5, 4.5, 2.5]) + 31, self.seed + 7) * 3.0 - 1.55, 0, 1)[..., None]
            col = col * (1 - c) + np.array([0.95, 0.97, 1.0]) * c
        if kind == "rock":
            col = col * (0.72 + 0.56 * fbm(n * 9, self.seed + 5, 3))[..., None]
        lit = np.clip((n * sun).sum(-1) * 1.15 + 0.08, 0, 1)
        out = col * (lit * 0.95 + night)[..., None]
        if lights:                       # cities on the night side
            c = (noise(n * 26, self.seed + 21) > 0.72) & (fbm(n * 3.2, self.seed + 22, 3) > 0.5)
            out += rgb(lights) * (c * np.clip(0.35 - lit, 0, 1) * 2.6)[..., None]
        rim = (1 - nz) ** 3 * np.clip(lit + 0.12, 0, 1)
        out += rgb(air) * (rim * 0.9)[..., None]
        d = np.sqrt(d2)
        halo = np.clip(1 - (d - 1) * r / (r * 0.09 + 3), 0, 1) ** 2 * (d > 1) * np.clip((nx * sun[0] + ny * sun[1]) / np.maximum(d, 1e-3) + 0.55, 0, 1)
        self.im += rgb(air) * (halo * 0.55)[..., None]
        m = np.clip((1 - d) * r + 0.5, 0, 1)[..., None]
        self.im = self.im * (1 - m) + out * m
        if ring:
            self._ring(x, y, r, ring, back=False)

    def _ring(self, x, y, r, ring, back):
        col, a, flat, wide = ring
        c, s = np.cos(a), np.sin(a)
        u = (XX - x) * c + (YY - y) * s
        w = (-(XX - x) * s + (YY - y) * c) / flat
        d = np.hypot(u, w) / r
        k = np.clip((d - 1.3) / wide, 0, 1)
        on = (d > 1.3) * (d < 1.3 + wide) * ((w < 0) if back else (w >= 0))
        bands = 0.45 + 0.55 * noise(np.stack([k * 22, k * 0, k * 0], -1), self.seed + 40)
        shade = np.where((u > 0) & back & (np.abs(w) < r * 1.0) & (u < r * 1.1), 0.35, 1.0)
        m = (on * bands * np.minimum(1, np.minimum(k, 1 - k) * 9) * 0.85)[..., None]
        self.im = self.im * (1 - m) + (rgb(col) * (0.55 + 0.45 * bands * shade)[..., None]) * m

    def prop(self, i, x, y, w, haze="#0a0f1c", far=0.35, turn=0.0, flip=False, light=1.0):
        """A photographed model, its middle at x, y, w wide; far: lost in the haze."""
        p = PROPS.crop((i % COLS * W, i // COLS * H, (i % COLS + 1) * W, (i // COLS + 1) * H))
        p = p.crop(p.getbbox())
        if flip:
            p = p.transpose(Image.FLIP_LEFT_RIGHT)
        if turn:
            p = p.rotate(turn, Image.BICUBIC, expand=True)
        k = w / p.width
        q = np.asarray(p, float) / 255.0
        q[..., :3] *= q[..., 3:]
        p = Image.fromarray((np.clip(q, 0, 1) * 255).astype(np.uint8)).resize((max(1, int(w)), max(1, int(p.height * k))), Image.BOX if k < 0.6 else Image.BICUBIC)
        q = np.asarray(p, float) / 255.0
        x0, y0 = int(x - p.width / 2), int(y - p.height / 2)
        a0, b0, a1, b1 = max(x0, 0), max(y0, 0), min(x0 + p.width, W), min(y0 + p.height, H)
        if a1 <= a0 or b1 <= b0:
            return
        q = q[b0 - y0:b1 - y0, a0 - x0:a1 - x0]
        a = q[..., 3:]
        col = q[..., :3] * light * (1 - far) + rgb(haze) * a * far
        self.im[b0:b1, a0:a1] = self.im[b0:b1, a0:a1] * (1 - a) + col

    def belt(self, n, y, slope, haze, spread=26, small=4, big=17, kinds=ROCKS, light=0.8):
        l = sorted(self.rng.uniform(0, 1, n) ** 2.4)
        for s in l:
            x = self.rng.uniform(-8, W + 8)
            self.prop(kinds[self.rng.integers(len(kinds))], x, y + (x - W / 2) * slope + self.rng.normal(0, spread) * (0.4 + s), small + (big - small) * s, haze, 0.62 - 0.35 * s, self.rng.uniform(0, 360), light=light)

    def dust(self, col, y, slope, a, wide=30):
        d = np.abs(YY - y - (XX - W / 2) * slope) / wide
        n = fbm(np.stack([XX / 40, YY / 22, XX * 0 + 7], -1), self.seed + 70)
        self.im += rgb(col) * (np.clip(1 - d, 0, 1) ** 1.5 * n * a)[..., None]

    def shots(self, n, col, a=0.8):
        for _ in range(n):
            x, y = self.rng.uniform(0, W), self.rng.uniform(0, H)
            an = self.rng.choice([-0.35, 0.2, 2.9])
            for t in range(self.rng.integers(6, 16)):
                i, j = int(y + np.sin(an) * t), int(x + np.cos(an) * t)
                if 0 <= i < H and 0 <= j < W:
                    self.im[i, j] += rgb(col) * a

    def burst(self, x, y, r):
        self.glow(x, y, r * 2.6, "#ff6a20", 0.5)
        n = fbm(np.stack([XX / 9, YY / 9, XX * 0 + x], -1), self.seed + 80)
        d = np.hypot(XX - x, YY - y) / r
        v = np.clip((1.25 - d) * 1.3 * (0.45 + n), 0, 1)
        self.im += ramp(v, ["#000000", "#a0280c", "#ff8a2a", "#fff0b0"]) * (v > 0.12)[..., None]

    def done(self, bright=1.0):
        im = self.im * bright
        im = im / (1 + np.maximum(im.max(-1, keepdims=True) - 0.8, 0) * 0.8)
        return np.clip(np.round(np.clip(im, 0, 1) * 63) / 63, 0, 1)


def places():
    # 0-2 mining: a gold belt, a molten rock, blue crystal in the ice
    p = Place(1, "#120f16", [("#6a3a14", 0.7), ("#38204a", 0.4)])
    p.sun(206, 20, 7, "#ffb04a"); p.dust("#c07a30", 84, -0.18, 0.5); p.belt(46, 84, -0.18, "#3a2418", big=34); yield p
    p = Place(2, "#160c0e", [("#7a2412", 0.8), ("#402018", 0.4)])
    p.planet(28, 122, 74, ["#1c1416", "#3a2220", "#6a3420", "#ff7a28"], air="#ff8a4a"); p.prop(HOT, 194, 38, 58, "#30140e", 0.25, 20); p.belt(16, 60, 0.3, "#30140e", big=14); yield p
    p = Place(3, "#0a1420", [("#1a4a66", 0.8), ("#284080", 0.4)])
    p.planet(200, 24, 46, ["#4a7a94", "#8ab8cc", "#d8eef6", "#ffffff"], air="#a8e8ff", ring=("#bfe6f4", -0.35, 0.24, 1.0)); p.prop(CRYSTAL, 34, 104, 44, "#123048", 0.3, 30); p.belt(22, 100, -0.12, "#1c4058", big=14, kinds=[1, 3, 5]); yield p
    # 3-5 freight: a gas giant with a station, the gate, the green moon
    p = Place(4, "#0c1218", [("#1e4a3a", 0.5), ("#4a3a20", 0.3)])
    p.planet(188, 96, 88, ["#8a5a34", "#d8a468", "#f0dcb0", "#b87848", "#e8c890"], "gas", air="#ffdca0"); p.prop(CROSS, 46, 36, 50, "#1a2420", 0.3); yield p
    p = Place(5, "#0a1024", [("#20407a", 0.7), ("#184a5a", 0.5)])
    p.glow(178, 60, 70, "#4ac8ff", 0.5); p.prop(GATE, 178, 60, 104, "#123050", 0.2); p.glow(178, 60, 34, "#c8f4ff", 0.75, 1.3); p.planet(20, 20, 26, ["#30486a", "#6a88a8", "#c0d0dc"], air="#a0c8ff"); yield p
    p = Place(6, "#081410", [("#1c5a3a", 0.8), ("#14404a", 0.4)])
    p.planet(52, 108, 78, ["#143a5a", "#1c5a6a", "#3a7a3a", "#88a050", "#d8d0a0"], "sea", air="#9affd0"); p.prop(SPIRE, 194, 40, 44, "#12302a", 0.35); yield p
    # 6-8 science and rescue: aurora ice world, a blue star, a frost station
    p = Place(7, "#0a1628", [("#2a6a8a", 0.6), ("#3a3a8a", 0.5)])
    p.planet(120, 206, 142, ["#6a98b8", "#a8d0e4", "#e8f8ff", "#ffffff"], air="#70ffd8"); p.dust("#48ffc0", 58, 0.02, 0.6, 24); yield p
    p = Place(8, "#0a1030", [("#2a50b0", 0.9), ("#7a3a9a", 0.4)])
    p.sun(56, 44, 13, "#6ab8ff", "#eef8ff"); p.planet(206, 112, 22, ["#28304a", "#4a5a7a"], air="#80b8ff", sun=np.array([-0.8, -0.35, 0.45])); yield p
    p = Place(9, "#0c1626", [("#2c5a7a", 0.6)])
    p.planet(214, 126, 80, ["#5a7a94", "#9ac0d4", "#eef8ff"], air="#b0e8ff"); p.prop(FROST, 52, 44, 72, "#1c3048", 0.25); yield p
    # 9-11 shadow: a violet nebula, a dark moon before the sun, a black giant
    p = Place(10, "#120a22", [("#6a2aa0", 1.1), ("#a03a8a", 0.7), ("#2a3a9a", 0.5)], 130); yield p
    p = Place(11, "#0e0a1c", [("#4a2a7a", 0.8)])
    p.glow(172, 58, 92, "#a070ff", 0.8, 1.6); p.glow(172, 58, 50, "#ffe8ff", 0.8, 1.2); p.planet(168, 62, 40, ["#0a0812", "#1a1426"], air="#c8a0ff", night=0.0); yield p
    p = Place(12, "#0c0a1a", [("#30205a", 0.9), ("#5a2a6a", 0.4)])
    p.planet(48, 40, 58, ["#1c1430", "#4a3070", "#2a1c48", "#7a58a0"], "gas", air="#a880ff", ring=("#8a70c0", 0.4, 0.2, 0.9)); yield p
    # 12-14 the fleet and the law: a blue ringed world, home from above, a fortress
    p = Place(13, "#0a1026", [("#24407a", 0.7)])
    p.planet(180, 62, 52, ["#1c3a7a", "#3a68b8", "#90b8e8", "#2a50a0"], "gas", air="#90c0ff", ring=("#d8c898", -0.42, 0.26, 1.1)); yield p
    p = Place(14, "#080e1c", [("#1c3a5a", 0.5)])
    p.planet(110, 230, 170, ["#123a6a", "#1c5a94", "#3a7a4a", "#8a8a50", "#c8b888"], "sea", air="#8cc8ff"); p.sun(34, 32, 6, "#ffd8a0"); yield p
    p = Place(15, "#0c1220", [("#2a4a70", 0.6), ("#5a3a2a", 0.3)])
    p.prop(BASTION, 184, 50, 104, "#1a2438", 0.25); p.planet(20, 130, 52, ["#4a3a34", "#8a6a50", "#c0a080"], air="#ffc890"); yield p
    # 15-17 war: a burning front, a broken titan, the war base
    p = Place(16, "#160a0c", [("#7a2018", 0.9), ("#3a1a30", 0.5)])
    p.prop(T_CONCORD, 176, 36, 120, "#2a1014", 0.35); p.prop(T_RUST, 60, 114, 108, "#2a1014", 0.35); p.burst(120, 30, 12); p.burst(30, 100, 8); p.shots(16, "#ff8a4a"); yield p
    p = Place(17, "#140e10", [("#6a3a1c", 0.8), ("#2a2030", 0.5)])
    p.planet(210, 130, 66, ["#3a2420", "#6a4030", "#a07050"], air="#ff9a60"); p.prop(W_CONCORD, 84, 52, 180, "#2a1a16", 0.3); p.burst(118, 40, 9); p.belt(18, 60, -0.3, "#2a1a16", big=8); yield p
    p = Place(18, "#0e1018", [("#4a4028", 0.7), ("#24304a", 0.5)])
    p.sun(28, 22, 6, "#ffe0a0"); p.prop(B_CONCORD, 168, 62, 150, "#242630", 0.25); p.belt(14, 110, 0.05, "#242630", big=12); yield p
    # 18 the seas, 19 a city world at night, 20 a gold star
    p = Place(19, "#06161c", [("#14606a", 0.8), ("#1c3a6a", 0.4)])
    p.planet(70, 60, 92, ["#0a4a5a", "#108090", "#30b0a8", "#a0e0c0"], "sea", air="#8affee"); p.prop(DOME, 206, 104, 48, "#0c3038", 0.3); yield p
    p = Place(20, "#120a12", [("#7a2a3a", 0.6), ("#8a5a20", 0.4)])
    p.planet(150, 176, 126, ["#1a1420", "#30242c", "#4a3834"], air="#ff9a70", sun=np.array([-0.9, -0.35, -0.12]), lights="#ffd070"); p.sun(24, 60, 8, "#ff9a5a"); yield p
    p = Place(21, "#181006", [("#8a6420", 0.9), ("#6a3a1a", 0.5)])
    p.sun(170, 50, 25, "#ffc850", "#fff4d0"); p.prop(M_CONCORD, 58, 112, 104, "#3a2810", 0.4); yield p
    # 21 the clans' scrap, 22 the hive, 23 lavender: the Oruun and the Thessil
    p = Place(22, "#140e0a", [("#6a3a14", 1.0), ("#2a3a28", 0.5)])
    p.prop(W_RUST, 176, 44, 130, "#30200f", 0.4); p.prop(M_RUST, 52, 112, 118, "#30200f", 0.4); p.belt(26, 70, 0.2, "#30200f", big=10); p.glow(210, 8, 60, "#ffa040", 0.5); yield p
    p = Place(23, "#18060c", [("#9a1430", 1.0), ("#4a1040", 0.6)])
    p.planet(186, 40, 58, ["#2a0810", "#6a1020", "#c02a30", "#ff8a50"], air="#ff5a70"); p.prop(M_VHARR, 60, 112, 120, "#300814", 0.4); yield p
    p = Place(24, "#1a1230", [("#9a6ad0", 1.0), ("#4aa090", 0.6), ("#e0a0c0", 0.4)])
    p.sun(44, 30, 7, "#ffe8b0"); p.sun(66, 46, 4, "#b0fff0"); p.planet(200, 118, 60, ["#5a4a8a", "#a890d0", "#e8d8f0", "#b8e0c8"], air="#e8c8ff"); yield p


def main():
    sheet = np.zeros((H * 4, W * COLS, 3))
    n = 0
    for p in places():
        sheet[n // COLS * H:(n // COLS + 1) * H, n % COLS * W:(n % COLS + 1) * W] = p.done()
        n += 1
    assert n == 24, n
    out = os.path.join(ROOT, "art/broadside/places.png")
    Image.fromarray((sheet * 255).astype(np.uint8)).save(out)
    print("saved", n, "places,", os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__":
    main()
