"""Where the Ring eel lives (godot/src/galaxy/deep/ring.gd): the lane it keeps
open through the rings of a gas giant. You race along it, so the ice is a
picture that meets itself, going by for ever; the mountain of ice it burns
through is another, going by once. Drawn like nebula_places.py, lit again in
the game (godot/shaders/hollow.gdshader).

    python3 art/voxel/pipeline/ring_places.py [lane] [mountain] [sky] [outside]

Writes godot/assets/deep/ ring_lit, ring_geo, ring.json; berg_lit, berg_geo,
berg.json; ring_sky.webp (the planet behind it); ring_on, ring_off.webp (from
space). World units, x along the lane, y down the screen, the ships' plane at
height 0. Previews in /tmp.
"""
import math
import sys

import numba as nb
import numpy as np
from PIL import Image

import ice_rocks
import nebula_places as np_
import ring_eel
import scene3d as s3
from nebula_places import OUT, Place, solid_at
from scene3d import M, smooth

ICE = ("ice", "ice2", "ice_d", "ice3")
SUN = dict(sun=(-0.55, 0.45, 0.70), sunc=(1.10, 1.14, 1.30), amb=(0.10, 0.15, 0.27), fill=(0.10, 0.16, 0.30))
HALF = 380.0                      # the lane, either side of its middle
LOOP = 4096.0                     # how long the ice is before it comes round again


def lane():
    np_.C = C = 1.6
    pad = 160
    P = Place(-pad * C, LOOP + pad * C, -1010.0, 1010.0, 170.0, 330.0)
    r = np.random.default_rng(4)
    m = [M[q] for q in ICE]
    big = []

    def put(x, y, z, rad):
        k, turn = int(r.integers(6)), int(r.integers(1 << 30))
        for o in (-LOOP, 0, LOOP):
            if -rad * 1.4 < x + o + pad * C and x + o < LOOP + pad * C + rad * 1.4:
                ice_rocks.cast(P.s.g, P.p(x + o, y, z), rad / C, np.random.default_rng(turn), m, kind=k)

    def free(x, y, rad, k=0.86):
        return all(math.hypot(min(abs(x - a), LOOP - abs(x - a)), y - b) > (rad + q) * k for a, b, q in big)

    for n, lo, hi, far, zs in ((70, 85, 150, 380, 26), (150, 40, 80, 520, 46), (420, 14, 38, 560, 60), (1500, 4, 12, 600, 74)):
        for sd in (-1, 1):
            made = tries = 0
            while made < n // 2 and tries < n * 30:
                tries += 1
                rad = lo + (hi - lo) * r.random() ** 1.3
                x = r.random() * LOOP
                edge = HALF + 26 * math.sin(x / LOOP * math.tau * 3 + sd) + 18 * math.sin(x / LOOP * math.tau * 7 + sd * 2)
                y = sd * (edge + rad * 0.95 + far * r.random() ** (1.9 if lo > 30 else 1.2))
                z = r.normal(-18 if lo > 30 else -10, zs)
                if sd > 0:
                    z = min(z, 10)                                  # towards you: never over the lane
                z = min(max(z, -165 + rad * 0.72), 150 - rad * 0.72)
                if lo > 12 and not free(x, y, rad, 0.86 if lo > 60 else 0.7):
                    continue
                if lo > 12:
                    big.append((x, y, rad))
                put(x, y, z, rad)
                made += 1
    X, Y = P.grid()
    ship = P.p(0, 0, 0)[2]
    _, solid = solid_at(P.s, ship - 14 / C, ship + 14 / C)
    rock = np.maximum(-solid, np.abs(Y) - (HALF + 60))
    P.save("ring", rock.astype(np.float32), over_from=30.0, extra={"way": [[0, 0, 1], [100, 0, 1]], "holes": [], "hall": [900, HALF], "loop": LOOP}, step=12.8, cut=pad, **SUN)


@nb.njit(cache=True, parallel=True)
def _burn(G, W, R, m):
    """The way it went: a trench with a round floor, veins of melt still running
    in its walls. W: x, y, z of its middle, a cell or two apart."""
    n = W.shape[0]
    for x in nb.prange(G.shape[0]):
        a = 0
        best = 1e18
        for i in range(n):
            q = abs(W[i, 0] - x)
            if q < best:
                best, a = q, i
        lo, hi = max(0, a - 90), min(n, a + 90)
        for y in range(G.shape[1]):
            b, zc = 1e18, 0.0
            for i in range(lo, hi):
                q = (x - W[i, 0]) ** 2 + (y - W[i, 1]) ** 2
                if q < b:
                    b, zc = q, W[i, 2]
            if b > (R + 30) ** 2:
                continue
            for z in range(G.shape[2]):
                if G[x, y, z] == 0:
                    continue
                dz = min(z - zc, 0.0) * 1.15
                k = 0.75 * s3.vn(x / 27.0, y / 27.0, z / 46.0, 4) + 0.25 * s3.vn(x / 9.0, y / 9.0, z / 15.0, 6)
                d = math.sqrt(b + dz * dz) - R - max(0.0, z - zc) * 0.16 - (k - 0.5) * 18
                if d < 0:
                    G[x, y, z] = 0
                elif d < 3.5:
                    e = abs(k - 0.5)
                    if e < 0.050:
                        G[x, y, z] = m[2] if e < 0.012 else (m[0] if e < 0.030 else m[1])


def way(x):
    """The middle of the hole it burns, by how far in: never steeper than a
    small ship can follow at the speed it goes by (ring_eel.gd SLOW)."""
    k = np.clip(np.minimum(x + 400, 5600 - x) / 900.0, 0, 1)
    return k * (190 * np.sin(x / 780.0) + 40 * np.sin(x / 420.0 + 1.0))


def mountain():
    np_.C = C = 2.0
    L = 5200.0
    P = Place(-120.0, L + 120.0, -1010.0, 1010.0, 190.0, 330.0)
    r = np.random.default_rng(21)
    m = [M[q] for q in ICE]
    k = 0
    for x in np.arange(330, L - 200, 390):
        for y in (-820, -330, 180, 690):
            rad = r.uniform(400, 470)
            xx = float(np.clip(x + r.uniform(-70, 70) + (190 if k % 2 else 0), rad * 0.80, L - rad * 0.80))
            top = r.uniform(62, 108)                              # it never stands high over the way
            a = r.uniform(0, 6.283)
            turn = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1.0]])
            ice_rocks.cast(P.s.g, P.p(xx, y + r.uniform(-50, 50), top - rad * 0.52), rad / C, r, m, kind=int(r.integers(6)), turn=turn)
            k += 1
    xs = np.arange(-300, L + 300, 5.0)
    W, _ = smooth([tuple(P.p(x, float(way(x)), 0.0)) for x in np.arange(-300, L + 301, 60.0)], 1, 2200)
    _burn(P.s.g, W, 150.0 / C, np.array([M["el_glow"], M["el_dim"], M["el_hot"]], np.int64))
    for x in np.arange(60, L, 230):
        P.s.light(P.p(x, float(way(x)), -70), 150, "#ff4a26", 0.8)
    X, Y = P.grid()
    ship = P.p(0, 0, 0)[2]
    _, solid = solid_at(P.s, ship - 14 / C, ship + 14 / C)
    P.save("berg", (-solid).astype(np.float32), over_from=30.0, extra={"way": [[float(x), float(way(x)), 150] for x in xs[::10]], "holes": [], "hall": [900, HALF], "long": L}, step=12.0, **SUN)


def sky():
    W, H = 960, 620
    o = ring_eel.giant(0.46, 0.98, 0.80, seed=9, rot=-7, k=0.72, shadow=((-0.55, 0.05, 0.6), (-0.42, 0.035, 0.45)))(W, H)
    o = 1.12 * o / (1 + 0.16 * o)
    px = (np.clip(o, 0, 1) ** 0.86 * 255).astype(np.uint8)
    Image.fromarray(px).save(OUT + "/ring_sky.webp", quality=92, method=5)
    Image.fromarray(px).save("/tmp/ring_sky.png")


def outside():
    for name, alive in (("on", True), ("off", False)):
        im = ring_eel.rings(660, 480, alive, True)
        im = im.crop(im.getbbox())
        im.save(OUT + "/ring_%s.webp" % name, quality=93, method=5, exact=True)
        bg = Image.new("RGB", im.size, (8, 9, 18))
        bg.paste(im, (0, 0), im)
        bg.save("/tmp/ring_%s.png" % name)
        print("outside", name, im.size, flush=True)


if __name__ == "__main__":
    for w in [a for a in sys.argv[1:] if not a.startswith("--")] or ["lane", "mountain", "sky", "outside"]:
        {"lane": lane, "mountain": mountain, "sky": sky, "outside": outside}[w]()
