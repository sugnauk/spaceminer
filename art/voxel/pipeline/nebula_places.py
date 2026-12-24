"""Where the Nebula leviathan lives (godot/src/galaxy/deep/): the skeleton of an
older one, which is the way in; how high the banks of cloud stand round its
sea; and the inside of the living one, for when it swallows you. Great scenes
of voxels like moon_hollow.py's, drawn here from the game's own angle and lit
again in the game (godot/shaders/hollow.gdshader). The cloud itself is live:
godot/shaders/cloud_sea.gdshader, from the tile that "puff" makes.

    python3 art/voxel/pipeline/nebula_places.py [puff] [reef] [gullet] [outside]

Writes godot/assets/deep/ reef_lit, reef_geo, reef.json, gullet_lit, _geo,
.json, cloud_puff.webp and nebula_on, _off.webp (outside). World units, y down the screen, 0, 0 the middle of
its sea (or, inside it, its heart), the ships' plane at height 0.
"""
import base64
import heapq
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy.ndimage import distance_transform_edt, gaussian_filter  # noqa: E402

import scene3d as s3  # noqa: E402
from moon_hollow import _draw, _tubes  # noqa: E402
from scene3d import M, Scene, aim, noise2, smooth  # noqa: E402
from space_giants import FL, LB, OLD, lev_head  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
TILT = 38.0
C = 1.25
SDF = 12.0
SEA = -80.0                       # the cloud's face
RX, RY = 930.0, 700.0             # its open water
# the way in: x, y. The dead one's back lies under it.
SPINE = [(-3560, 760), (-3380, 700), (-3180, 590), (-2960, 420), (-2700, 230), (-2420, 130), (-2130, 170), (-1880, 330), (-1640, 500), (-1370, 560), (-1110, 480), (-880, 330)]
START, END = (-3440, 715), (-760, 270)     # and between these you find a way (route())
# ribs that have fallen across it: [how far along the back 0..1, side, how far over]
FALLEN = [(0.262, 1, 0.50), (0.372, -1, 0.46), (0.50, 1, 0.52), (0.615, -1, 0.46), (0.742, 1, 0.50), (0.86, -1, 0.42)]


class Place:
    def __init__(self, x0, x1, y0, y1, z0, tall):
        self.x0, self.y1, self.z0 = x0, y1, z0
        self.nx, self.ny, self.nz = int((x1 - x0) / C), int((y1 - y0) / C), int(tall / C)
        self.s = Scene(self.nx, self.ny, self.nz)

    def p(self, x, y, z=0.0):
        return np.array(((x - self.x0) / C, (self.y1 - y) / C, (z + self.z0) / C), float)

    def grid(self):
        X, Y = np.mgrid[0:self.nx, 0:self.ny].astype(np.float32)
        return X * C + self.x0, self.y1 - Y * C

    def save(self, name, rock, sun, sunc, amb, fill, over_from, extra, step=SDF, quality=93, cut=0):
        """cut: cells left off either end, for a picture that meets itself."""
        s, nx, ny, nz = self.s, self.nx, self.ny, self.nz
        x0 = self.x0 + cut * C
        t = math.radians(TILT)
        st, ct = math.sin(t), math.cos(t)
        oy = float(ny) + 2
        H = int(oy * ct) + 1
        sun = np.array(sun) / np.linalg.norm(sun)
        f = lambda c: np.array(c, float)  # noqa: E731
        z0 = self.z0 / C
        lit, geo, over = _draw(s.g, nx, H, oy, st, ct, sun, f(sunc), f(amb), f(fill), np.ones((nx, ny), np.float32), s3.RGB.astype(float), s3.EMIT.astype(float),
                               np.array(s.lights, float).reshape(-1, 7), z0 + over_from / C + 6)
        if cut:
            lit, geo, over, rock = lit[:, cut:nx - cut], geo[:, cut:nx - cut], over[:, cut:nx - cut], rock[cut:nx - cut]
            nx -= cut * 2
        col = 1.12 * lit / (1 + 0.16 * lit)
        col = np.clip(col, 0, 1) ** 0.86
        hit = geo[..., 3] > 0
        px = np.zeros((H, nx, 4), np.uint8)
        px[..., :3] = col * 255
        px[..., 3] = np.where(~hit, 0, np.where(over > 0, 255, 128))
        # what is not there takes its neighbour's colour, or its edge would be dark
        i = distance_transform_edt(~hit, return_distances=False, return_indices=True)
        px[..., :3] = px[..., :3][i[0], i[1]]
        Image.fromarray(px).save(OUT + "/%s_lit.webp" % name, quality=quality, method=5, exact=True)
        q = np.zeros((H, nx, 4), np.uint8)
        q[..., 0] = np.clip(geo[..., 0] * 127 + 128, 0, 255)
        q[..., 1] = np.clip(geo[..., 1] * 127 + 128, 0, 255)
        q[..., 2] = np.clip(geo[..., 2] / nz * 255, 0, 255)
        q[..., 3] = np.clip(geo[..., 3] * 254 + 1, 1, 255)
        q = q[i[0], i[1]]
        Image.fromarray(q).save(OUT + "/%s_geo.webp" % name, quality=quality - 5, method=5, exact=True)
        d = {"rect": [x0, (self.y1 / C - oy + z0 * st / ct) * C, nx * C, H * C / ct], "tilt": TILT, "cell": C, "z0": self.z0, "tall": nz * C}
        d.update(extra)
        n = int(step / C)
        d["sdf"] = pack(rock[n // 2::n, ::-1][:, n // 2::n], x0, self.y1 - ny * C, n * C)
        json.dump(d, open(OUT + "/%s.json" % name, "w"))
        prev = Image.fromarray(np.where(hit[..., None], px[..., :3], (38, 34, 62)).astype(np.uint8))
        prev.thumbnail((1800, 1400))
        prev.save("/tmp/%s_prev.png" % name)
        print(name, (nx, ny, nz), "picture", (nx, H), flush=True)


def pack(G, x, y, step):
    """A map of distances, x right and y down: 4 units a level, 128 the edge."""
    v = np.clip(np.round(G / 4.0) + 128, 0, 255).astype(np.uint8)
    return {"x": x, "y": y, "step": step, "w": int(v.shape[0]), "h": int(v.shape[1]), "d": base64.b64encode(v.T.tobytes()).decode()}


def solid_at(s, a, b):
    """How far each place is from what stands between heights a and b (cells)."""
    on = (s.g[:, :, int(a):int(b)] != 0).any(axis=2)
    return on, distance_transform_edt(~on).astype(np.float32) * C - distance_transform_edt(on).astype(np.float32) * C


# ---------------------------------------------------------------- the dead one


def reef():
    P = Place(-3760.0, -560.0, -600.0, 1180.0, 170.0, 440.0)
    s = P.s
    r = np.random.default_rng(6)
    K = 420
    low = -78.0                                                        # its back, just out of the cloud
    B, _ = smooth([P.p(x, y, low) for x, y in SPINE], 1, K)
    first = int(K * 0.085)                                              # its skull is before that
    for i in range(first, K - 12, 8):
        d = B[min(i + 2, K - 1)] - B[i - 2]
        A = aim(d)
        k = 1.0 - 0.35 * max(0.0, (i / K - 0.75) / 0.25)
        s.blob(B[i], (15 * k, 25 * k, 19 * k), OLD, A, pw=2.8, rough=3)
        s.blob(B[i] - (0, 0, 8), (8, 46 * k, 7), OLD, A, pw=2.6, rough=2)
        s.blob(B[i] + (0, 0, 17 * k), (5, 6, 20 * k), OLD, A, pw=2.4, rough=1.5)
        s.bar(B[i - 3], B[i], 13 * k, OLD, rough=2)
    # its skull: you come in over it, between its antlers
    before = s.g[: int(900), :, :].copy()
    d = B[first - 4] - B[first + 4]
    d = d / np.linalg.norm(d)
    lit = len(s.lights)
    o = B[first] + d * 40 + np.array((0, 0, -46.0))
    lev_head(s, o, d, 78, up=(0, 0.05, 1), gape=0.8, feelers=False)
    del s.lights[lit:]
    lut = np.arange(1024, dtype=np.uint16)
    for a, b in (("lv_hide", "old"), ("lv_hide2", "old2"), ("lv_hide3", "old3"), ("lv_bone", "old"), ("lv_bone2", "old2"), ("lv_bone3", "old3"), ("fl", "old2"), ("fl2", "old2"), ("fl3", "old"),
                 ("lv_gold", "coral2"), ("lv_hot", "coral"), ("lv_dark", "lv_dark")):
        lut[M[a]] = M[b]
    g = s.g[:900]
    new = g != before
    g[new] = lut[g[new]]
    del before, new
    A = aim(d)
    for sd in (-1, 1):
        s.light(o + A @ np.array((60, sd * 100, 100)), 150, "#34e0c0", 1.9)
    s.light(o + A @ np.array((150, 0, 30)), 260, "#34e0c0", 0.9)

    def coral(p, thick, n=6, big=1.0):
        for _ in range(n):
            w = np.array((0.4 * r.normal(), 0.4 * r.normal(), 1)) + r.normal(0, 0.55, 3)
            w /= np.linalg.norm(w)
            L = (10 + 20 * r.random()) * big
            s.tube([p + w * thick * 0.7, p + w * (thick + L * 0.5) + r.normal(0, 2.5, 3), p + w * (thick + L)], [2.8, 2.1, 1.4], ("coral2", "coral", "coral2"), n=9)
            s.blob(p + w * (thick + L), 2.7, "coral3")

    tips = []
    ribs = list(range(first + 22, K - 26, 21))
    for k, i in enumerate(ribs):
        d = B[min(i + 2, K - 1)] - B[i - 2]
        A = aim(d)
        u = i / K
        sz = (1.02 + 0.16 * math.sin(math.pi * u)) * (1.0 - 0.30 * max(0.0, (u - 0.80) / 0.2))
        for sd in (-1, 1):
            j = r.uniform(0.94, 1.07)
            v = lambda y, z, x=0: B[i] + A @ np.array((x, sd * y * sz * j, z * sz), float)  # noqa: E731
            lean = r.uniform(-14, 14)
            J = [v(14, 4), v(100, -8, 6), v(168, 44, 4 + lean * 0.4), v(180, 128, -8 + lean), v(146, 204, -34 + lean), v(98, 252, -66 + lean)]
            full = 0.42 + 0.3 * r.random() if r.random() < 0.30 else 1.0
            E, W = smooth(J, [19, 17, 14.5, 11.5, 8, 1.6], 90)
            m = int(89 * full)
            for q in range(m):
                s.bar(E[q], E[q + 1], W[q] * 1.05, OLD, r2=W[q + 1] * 1.05, rough=0.7, sc=20)
            for b in range(16, m - 6, 9):
                if r.random() < 0.34:
                    coral(E[b], W[b])
                    if r.random() < 0.75:
                        s.light(E[b] + np.array((0, -10, 26)), 95, "#34e0c0", 1.6)
            tips.append(E[m])
    ship = P.p(0, 0, 0)[2]
    for u, sd, over in FALLEN:                                            # lying at the height you fly
        i = int(first + u * (K - first))
        A = aim(B[min(i + 2, K - 1)] - B[i - 2])
        c = np.array((B[i][0], B[i][1], ship))
        a = c + A @ np.array((-26, sd * 200, -34.0))
        b = c + A @ np.array((30, sd * 200 * (1 - 2 * over), 6.0))
        E, W = smooth([a, a * 0.62 + b * 0.38 + A @ np.array((14, 0, 16)), a * 0.25 + b * 0.75 + A @ np.array((8, 0, 10)), b], [17, 16, 12, 5], 60)
        for q in range(58):
            s.bar(E[q], E[q + 1], W[q], OLD, r2=W[q + 1], rough=0.8, sc=20)
        for b in (12, 26, 41):
            coral(E[b], W[b], 5, 0.8)
        s.light(E[40] + (0, -14, 34), 130, "#34e0c0", 2.0)
    # hulls that did not fit, caught in the ribs
    q = P.p(-2560, 372, -30)
    s.stamp("vx_ship_packhorse", q[0], q[1], q[2], 205, k=0.62)
    q = P.p(-1760, 180, -40)
    s.stamp("vx_ship_stevedore", q[0], q[1], q[2], 128, k=0.60)
    q = P.p(-1290, 742, -44)
    s.stamp("vx_ship_packhorse", q[0], q[1], q[2], 74, k=0.55)
    for x, y, c in ((-2560, 330, "#ff5a3a"), (-1760, 150, "#ff5a3a")):
        s.light(P.p(x, y, 46), 90, c, 1.6)                                # a lamp still burning on each

    # how far every place is from bone or from the banks of cloud
    X, Y = P.grid()
    _, bone = solid_at(s, ship - 12 / C, ship + 18 / C)
    D = open_water(X, Y)
    rock = np.maximum(D, -bone)
    # its own sea is far bigger than the picture: the maps cover all of it
    step = 12.0
    gx = np.arange(-3760.0 + step / 2, 1240.0, step)
    gy = np.arange(-1000.0 + step / 2, 1180.0, step)
    GX, GY = np.meshgrid(gx, gy, indexing="ij")
    full = open_water(GX.astype(np.float32), GY.astype(np.float32))
    rk = full.copy()
    for a in range(len(gx)):
        i = int((gx[a] - P.x0) / C)
        if i < P.nx:
            j = ((P.y1 - gy) / C).astype(int)
            ok = (j >= 0) & (j < P.ny)
            rk[a, ok] = np.maximum(rk[a, ok], -bone[i, j[ok]])
    way = route(rk, -3760.0, -1000.0, step)
    # the banks: high to the north, low towards you, where they would hide you
    south = np.zeros_like(full)
    run = np.zeros(len(gx))
    for b in range(len(gy)):
        run = np.where(full[:, b] < 0, 0.0, run + step)
        south[:, b] = np.where((full[:, :b + 1] < 0).any(axis=1), run, 9999.0)
    bank = np.clip(full / 330.0, 0, 1) ** 0.8 * 250.0
    bank = np.minimum(bank, 20 + south * 0.42)
    bank = gaussian_filter(bank, 2.2)
    extra = {"way": way, "holes": [], "bores": [], "hall": [RX, RY], "sea": SEA, "ribs": [[*(np.round([(B[i][0] * C + P.x0), P.y1 - B[i][1] * C], 1))] for i in ribs]}
    P.save("reef", rock, (-0.55, 0.45, 0.7), (0.98, 0.95, 1.22), (0.15, 0.16, 0.34), (0.15, 0.17, 0.34), 14.0, extra)
    d = json.load(open(OUT + "/reef.json"))
    d["sdf"] = pack(rk, -3760.0, -1000.0, step)
    v = np.clip(bank, 0, 255).astype(np.uint8)
    d["bank"] = base64.b64encode(v.T.tobytes()).decode()
    json.dump(d, open(OUT + "/reef.json", "w"))


def route(rock, x0, y0, step):
    """The way through that keeps well off the bones, every 60 units or so."""
    w, h = rock.shape
    a, b = ((int((q[0] - x0) / step), int((q[1] - y0) / step)) for q in (START, END))
    best, was, todo = {a: 0.0}, {}, [(0.0, a)]
    while todo:
        c, n = heapq.heappop(todo)
        if n == b:
            break
        if c > best[n]:
            continue
        for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            m = (n[0] + i, n[1] + j)
            if not (0 <= m[0] < w and 0 <= m[1] < h) or rock[m] > -30:
                continue
            e = c + math.hypot(i, j) * (1 + (70.0 / -rock[m]) ** 3)
            if e < best.get(m, 1e18):
                best[m] = e
                was[m] = n
                heapq.heappush(todo, (e, m))
    if b not in was:
        x = max(best)
        raise SystemExit("no way through: it gets as far as %.0f, %.0f" % (x0 + x[0] * step, y0 + x[1] * step))
    q = [b]
    while q[-1] != a:
        q.append(was[q[-1]])
    q = np.array(q[::-1], float)
    for k in range(2):
        q = np.stack([gaussian_filter(q[:, k], 2.0, mode="nearest") for k in (0, 1)], 1)
    room = min(-rock[int(i), int(j)] for i, j in q)
    print("least room along the way in: %.0f units" % room)
    q = q[::5]
    return [[round(x0 + (i + 0.5) * step, 1), round(y0 + (j + 0.5) * step, 1), 120] for i, j in q]


def open_water(X, Y):
    """Under 0 where there is only sea: along the bones, and all over the hall."""
    W, _ = smooth([(x, y, 0) for x, y in SPINE + [(-600, 200)]], 1, 260)
    D = np.full(X.shape, 1e9, np.float32)
    # (_tubes wants cells of one grid; the maps are two sizes)
    for x, y, _ in W[::2]:
        D = np.minimum(D, np.hypot(X - x, Y - y))
    D = D - 262.0
    a = np.arctan2(Y / RY, X / RX)
    lobes = 0.045 * np.sin(a * 3 + 0.8) + 0.03 * np.sin(a * 5 + 2.1) + 0.018 * np.sin(a * 9)
    hall = (np.hypot(X / RX, Y / RY) - 1 - lobes) * RY
    return np.minimum(D, hall).astype(np.float32)


# ------------------------------------------------------------- inside it


GX0, GX1, GY0, GY1 = -2560.0, 760.0, -640.0, 620.0


def gmid(x):
    """The middle of its throat, world units."""
    k = np.clip((np.asarray(x, float) + 620) / 420.0, 0, 1)
    return (1 - k * k * (3 - 2 * k)) * (96 * np.sin(np.asarray(x, float) / 300.0 + 0.6) + 40 * np.sin(np.asarray(x, float) / 137.0))


def gwide(x):
    """And how wide it is either side of that."""
    x = np.asarray(x, float)
    r = 178 + 24 * np.cos(x / 260.0 + 1.0)
    q = np.clip(1 - (x / 560.0) ** 2, 0, None)
    room = 430 * np.sqrt(q)
    return np.maximum(np.where(x < 300, r, r * np.clip((700 - x) / 400, 0, 1)), room)


def gullet():
    P = Place(GX0, GX1, GY0, GY1, 150.0, 372.0)
    s, nx, ny, nz = P.s, P.nx, P.ny, P.nz
    X, Y = P.grid()
    rib = 108.0
    mid, wid = gmid(X), gwide(X)
    q = np.abs(Y - mid)
    fold = np.cos(X * math.tau / rib)
    edge = wid + 12 * fold + noise2(nx, ny, 40, 3) * 26 - 13
    D = (q - edge).astype(np.float32)
    t = np.clip((D + 92) / 190.0, 0, 1.25)
    far = Y < mid                                                       # up the picture
    skin = 9 * fold + noise2(nx, ny, 26, 3) * 13 + 4.5 * np.sin(q * 0.17 + 4 * noise2(nx, ny, 60, 5))
    H = 26 + skin + np.where(far, 330, 150) * t ** 1.7
    s.ground(np.clip(H / C, 1, nz - 14), FL, "fl2", sc=40)
    r = np.random.default_rng(9)
    at = lambda x, y: s.at(int(np.clip((x - P.x0) / C, 1, nx - 2)), int(np.clip((P.y1 - y) / C, 1, ny - 2)))  # noqa: E731
    k = 0
    for x in np.arange(GX0 + 40, 520, rib):                               # ribs lying on the walls, their tips free over the way
        w = float(gwide(x)) * 1.08
        for sd in (-1, 1):                                               # -1: up the picture
            J, j = [], r.uniform(0.92, 1.08)
            for a in np.linspace(0.42, 1.0, 12):
                y = float(gmid(x)) + sd * a * w
                xx = x + 34 * j - 66 * a * a
                c = P.p(xx, y)
                J.append((c[0], c[1], at(xx, y) + 5))
            e = np.array(J[-1])
            if sd < 0:
                J += [tuple(e + (-3, 5, 44)), tuple(e + (-8, -18, 92)), tuple(e + (-14, -58, 126))]
            else:
                J += [tuple(e + (-4, -6, 26)), tuple(e + (-9, 10, 48))]
            n = len(J)
            s.tube(J, [3 + 9 * math.sin(math.pi * min(1, 0.1 + 0.9 * i / (n - 1))) ** 0.7 for i in range(n)], LB, n=110, rough=0.6, sc=18)
        k += 1
    for i in range(6):                                                # lit veins, all running to its heart
        a = -0.78 + 1.5 * i / 5
        for x in np.arange(GX0 + 4, -120, 1.9):
            y = float(gmid(x)) + a * float(gwide(min(x, -560))) * (1 - 0.9 * max(0.0, (x + 700) / 580.0) ** 1.6 if x > -700 else 1) + 7 * math.sin(x / 57 + i * 2) + 2.5 * math.sin(x / 17 + i)
            c = P.p(x, y)
            z = at(x, y)
            s.blob((c[0], c[1], z), (2.0, 2.2, 2.2), "lv_dim")
            if math.sin(x / 31 + i * 1.7) + 0.7 * math.sin(x / 13.0 + i) > 0.1:
                s.blob((c[0], c[1], z + 1.4), (1.8, 1.1, 1.5), "lv_gold")
    for x in np.arange(GX0 + 60, -500, 190):
        c = P.p(x, float(gmid(x)) + 50, -20)
        s.light(c, 190, "#ff9a3a", 0.75)
    # the cords its heart hangs from: they go down into the walls, under you
    for i in range(9):
        a = i * math.tau / 9 + 0.25
        v = np.array((math.cos(a), math.sin(a)))
        J = [P.p(v[0] * 60, v[1] * 60, -34), P.p(v[0] * 190, v[1] * 170, -62), P.p(v[0] * 340, v[1] * 290, -70), P.p(v[0] * 520, v[1] * 420, -26)]
        s.tube(J, [17, 9, 11, 17], ("fl3", "fl_rim", "fl"), n=70, rough=1.5)
    s.light(P.p(0, 0, 60), 520, "#ffa038", 1.0)
    s.light(P.p(0, 40, -40), 330, "#ff7a30", 1.0)
    for i in range(12):
        a = i * math.tau / 12
        s.light(P.p(math.cos(a) * 480, math.sin(a) * 370, 30), 190, "#c0486a", 0.8)
    ship = P.p(0, 0, 0)[2]
    _, solid = solid_at(s, ship - 10 / C, ship + 10 / C)
    rock = np.maximum(D + 18, np.where(D > -60, -solid, -999))
    rock = np.maximum(rock, (GX0 + 90 - X))
    way = [[float(x), float(gmid(x)), float(gwide(x))] for x in np.arange(GX0 + 170, -280, 130)]
    near = min(-rock[int((x - P.x0) / C), int((P.y1 - y) / C)] for x, y, _ in way)
    print("least room in its throat: %.0f units" % near)
    P.save("gullet", rock, (-0.4, 0.4, 0.82), (0.36, 0.32, 0.42), (0.15, 0.11, 0.18), (0.15, 0.11, 0.18), 34.0, {"way": way, "holes": [], "bores": [], "hall": [540, 410]})


# ---------------------------------------------------------------- the cloud


def puff():
    """A tile of cloud from above, soft heaps on heaps: height, normal x, y. It
    has no edge: it meets itself."""
    n = 1024

    def cells(k, seed):
        """How near the middle of the nearest heap, on a k x k lattice that wraps."""
        q = np.random.default_rng(seed)
        P = (np.stack(np.meshgrid(np.arange(k), np.arange(k), indexing="ij"), -1) + 0.5 + q.uniform(-0.42, 0.42, (k, k, 2))) * n / k
        S = q.uniform(0.75, 1.15, (k, k))
        X, Y = np.mgrid[0:n, 0:n].astype(np.float32)
        ox, oy = warp(k)
        X, Y = X + ox, Y + oy
        ci, cj = np.floor(X / n * k).astype(int), np.floor(Y / n * k).astype(int)
        out = np.zeros((n, n), np.float32)
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                i, j = ci + a, cj + b
                p = P[i % k, j % k]
                dx = X - p[..., 0] - np.floor(i / k) * n
                dy = Y - p[..., 1] - np.floor(j / k) * n
                d = np.hypot(dx, dy) / (n / k * S[i % k, j % k])
                out = np.maximum(out, np.sqrt(np.clip(1 - d * d, 0, 1)) * S[i % k, j % k])
        return out

    def soft(sc, seed):
        return gaussian_filter(np.random.default_rng(seed).normal(0, 1, (n, n)), sc, mode="wrap") * sc * 3.545

    def warp(k):
        w = n / k
        return soft(w * 0.55, 300 + k) * w * 0.26, soft(w * 0.55, 400 + k) * w * 0.26
    h = 0.50 * cells(6, 1) + 0.27 * cells(13, 2) + 0.15 * cells(29, 3) + 0.07 * cells(61, 4) + 0.10 * soft(70, 5)
    h = gaussian_filter(h, 1.3, mode="wrap")
    h = (h - np.percentile(h, 0.5)) / (np.percentile(h, 99.7) - np.percentile(h, 0.5))
    h = np.clip(h, 0, 1)
    gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 34
    gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 34
    q = np.sqrt(gx * gx + gy * gy + 1)
    px = np.stack([h, -gx / q * 0.5 + 0.5, -gy / q * 0.5 + 0.5], -1).transpose(1, 0, 2)
    px = (np.clip(px, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(px).save(OUT + "/cloud_puff.webp", quality=92, method=5)
    Image.fromarray(px[..., 0]).save("/tmp/puff_prev.png")
    print("puff", px.shape, flush=True)


def outside():
    """The way in from space (careers/deep_hunts.gd look()): a bank of cloud with
    the dead one's skull and ribs standing out of it, lit from below while the
    living one is about, and with that light out."""
    N, T = 560, 230
    W, H, R = 520, 440, 206.0
    for q, c in (("nb", "#2b2b4e"), ("nb2", "#212342"), ("nb3", "#3b375f"), ("nb4", "#544c78")):
        s3.mat(q, c)
    c = N / 2.0
    x = np.arange(N, dtype=np.float32) + 0.5 - c
    X, Y = np.meshgrid(x, x, indexing="ij")
    ang = np.arctan2(Y, X)
    edge = R * (1 + 0.16 * np.sin(ang * 2 + 2.6) + 0.10 * np.sin(ang * 3 + 1.0) + 0.07 * np.sin(ang * 5 + 0.3) + 0.05 * np.sin(ang * 9 + 2.0))
    d = np.hypot(X, Y * 1.12) / edge
    tile = np.asarray(Image.open(OUT + "/cloud_puff.webp")).astype(np.float32)[..., 0] / 255.0
    pick = lambda k, o: tile[((x[:, None] * k + o).astype(int)) % 1024, ((x[None, :] * k + o * 2).astype(int)) % 1024]  # noqa: E731
    heap = gaussian_filter(0.70 * pick(0.95, 90) + 0.30 * pick(2.3, 410), 2.6)
    high = (26 + 92 * heap) * np.sqrt(np.clip(1 - d ** 3, 0, 1)) - 46 * np.exp(-(((X + 40) / 90) ** 2 + ((Y + 40) / 66) ** 2)) + 34 * np.exp(-(((X - 52) / 26) ** 2 + ((Y - 46) / 24) ** 2))      # hollow round the mouth
    for name, alive in (("on", True), ("off", False)):
        s = Scene(N, N, T)
        Z = np.arange(T)[None, None, :]
        on = Z < high[..., None]
        body = np.where(heap > 0.62, M["nb4"], np.where(heap > 0.50, M["nb3"], np.where(heap > 0.34, M["nb"], M["nb2"])))
        s.g[...] = np.where(on, body[..., None], 0)
        before = s.g.copy()
        lev_head(s, np.array((c - 8.0, c + 6.0, 50.0)), np.array((-0.72, -0.66, 0.10)), 46, up=(0, 0, 1), gape=0.9, feelers=False)
        s.lights.clear()
        lut = np.arange(1024, dtype=np.uint16)
        for a, b in (("lv_hide", "old"), ("lv_hide2", "old2"), ("lv_hide3", "old3"), ("lv_bone", "old"), ("lv_bone2", "old2"), ("lv_bone3", "old3"), ("fl", "old2"), ("fl2", "old2"), ("fl3", "old"), ("lv_gold", "coral2"), ("lv_hot", "coral")):
            lut[M[a]] = M[b]
        new = s.g != before
        s.g[new] = lut[s.g[new]]
        B, _ = smooth([(c + 30, c + 30, 50), (c + 78, c + 58, 46), (c + 130, c + 52, 44), (c + 184, c + 20, 38)], 1, 120)
        for i in range(8, 116, 5):
            s.blob(B[i], (7, 9, 8), OLD, aim(B[min(i + 2, 119)] - B[i - 2]), pw=2.6, rough=2)
        for i in range(12, 112, 14):
            A = aim(B[i + 2] - B[i - 2])
            k = 1.0 - 0.35 * i / 120
            for sd in (-1, 1):
                E, wd = smooth([B[i] + A @ np.array(q, float) * k for q in ((0, sd * 6, 2), (3, sd * 40, 14), (2, sd * 58, 50), (0, sd * 40, 88), (-3, sd * 16, 104))], [7, 6.5, 5.5, 4, 1.4], 40)
                for q in range(39):
                    s.bar(E[q], E[q + 1], wd[q], OLD, r2=wd[q + 1], rough=0.6, sc=12)
        s.light((c + 70, c + 10, 96), 90, "#34e0c0", 1.1)
        if alive:
            for q in ((-62, -62, 30, 190, 7.0), (-10, -70, 40, 150, 4.5), (76, 12, 60, 130, 6.0), (150, 10, 56, 120, 5.0), (-120, 40, 80, 120, 4.0)):
                s.light((c + q[0], c + q[1], q[2] + 26), q[3], "#ffa53a", q[4])
        t = math.radians(TILT)
        mid = c + 40 * math.tan(t)
        kw = dict(tilt=TILT)
        img = np.asarray(s.render(None, 1, (c, mid), (W, H), (-0.62, 0.42, 0.62), (1.05, 1.0, 1.15), (0.20, 0.20, 0.32), (0.13, 0.13, 0.22), bloom=0.3 if alive else 0.0, **kw))
        hit = np.asarray(s.render(None, 1, (c, mid), (W, H), amb=(3, 3, 3), fill=(3, 3, 3), bloom=0.0, **kw)).max(axis=2) > 2
        # its rim comes apart into wisps
        yy, xx = np.mgrid[0:H, 0:W]
        far = distance_transform_edt(hit)
        a = np.clip((far - 3) / 20.0 + (tile[(yy * 2) % 1024, (xx * 2) % 1024] - 0.62) * 1.5, 0, 1) * hit
        a = np.floor(a * 5 + 0.5) / 5
        s.g[(s.g == before) & on] = 0                                    # (but no bone does)
        bone = np.asarray(s.render(None, 1, (c, mid), (W, H), amb=(3, 3, 3), fill=(3, 3, 3), bloom=0.0, **kw)).max(axis=2) > 2
        a = np.maximum(a, bone)
        Image.fromarray(np.dstack([img, (a * 255).astype(np.uint8)])).save("%s/nebula_%s.webp" % (OUT, name), quality=93, method=5, exact=True)
        bg = Image.new("RGB", (W, H), (8, 9, 18))
        bg.paste(Image.fromarray(img), (0, 0), Image.fromarray((a * 255).astype(np.uint8)))
        bg.save("/tmp/nebula_%s.png" % name)
        print("outside", name, flush=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    what = [a for a in sys.argv[1:] if not a.startswith("--")] or ["puff", "reef", "gullet", "outside"]
    for w in what:
        {"reef": reef, "gullet": gullet, "puff": puff, "outside": outside}[w]()
