"""The Black hole nautilus in loose parts (godot/src/galaxy/deep/naut_body.gd
puts them together): a coiled shell lying flat, so its rooms look up at you.

    shell_0..7       the shell in eight blocks, 0-3 its upper half, 4-7 the lower
    room_0..8        the light in one room, the newest first; dim_0..8 the same, shut
    heart            the light in all the older rooms
    head             its hood, eye and beak, looking along +x out of the shell
    arm_0..2         an arm, lying along y; the game bends it (art/bent.gd)
    long_a, _b       one of the two long ones, its root and its club
    world_0..2       pieces of a broken world, falling in (deep/verge.gd)
    chip_0..2        bits of shell that break off

Old bone and rust, dark flesh, one cold
light. Everything counts from the middle of the coil, world voxels.

    python3 art/voxel/pipeline/giant_nautilus.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_leviathan import egg, tube
from giant_ray import Fine
from giant_worm import one_piece

A0 = 137.0                     # how far the shell's mouth reaches from its middle
OPEN = 2.75                    # how much wider it is a turn later
B = math.log(OPEN) / math.tau
END = math.pi / 2              # the mouth is on the +y side, looking along +x
IN = 0.93 / OPEN
MOUTH = A0 * (1 + IN) / 2      # the middle of the mouth, along y
FIRST = 0.95                   # how far back from the mouth its first room starts
ROOMS = 9.2 / math.tau         # rooms in a radian
LIT = 9                        # rooms you can break
TALL = 50.0                    # the coil's middle plane above a block's foot (upper blocks: 0)
UP, LOW = 0.55, 0.62           # cells
CX, CY = (-128.0, -31.0, 67.0), (-91.0, 24.0, 140.0)


def nn(X, Y, sc, seed):
    """Smooth noise that is the same in every block."""
    rng = np.random.default_rng(seed)
    a = rng.random((int(320 / sc) + 4, int(320 / sc) + 4))
    x, y = (X + 160) / sc, (Y + 160) / sc
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    return (a[i, j] * (1 - f) + a[i + 1, j] * f) * (1 - g) + (a[i, j + 1] * (1 - f) + a[i + 1, j + 1] * f) * g


def coil(X, Y):
    """The shell from above at each (x, y): how high it is over its middle plane,
    its colour, which room, and how deep in that room's window it lies."""
    M = V.M
    n1, n2, n3 = nn(X, Y, 18.5, 1), nn(X, Y, 5, 2), nn(X, Y, 43, 3)
    rho, phi = np.hypot(X, Y) + 1e-6, np.arctan2(Y, X)
    rh = rho * (1 + 0.012 * (n1 - 0.5))
    back = (phi - END) % math.tau
    k = np.floor(np.maximum(0, (np.log(A0 / rh) / B - back) / math.tau))
    th = back + math.tau * k
    out = A0 * np.exp(-B * th)
    inn = out * IN
    c = (rh - (out + inn) / 2) / ((out - inn) / 2)
    on = (rh < out) & (th < math.tau * 3.4) & (c > -1)
    half = (out - inn) / 2
    size = np.clip(half / 28, 0.2, 1)
    h = half * 1.02 * np.sqrt(np.clip(1 - np.abs(c) ** 2.3, 0, 1))
    tone = np.full(X.shape, M["nt_shell"], np.uint16)
    tone[(n3 * 0.7 + n1 * 0.3) > 0.56] = M["nt_shell2"]
    tone[(n3 * 0.6 + n2 * 0.4) < 0.40] = M["nt_shell3"]
    st = th * 6.3 + 1.25 * np.clip(c + 0.2, -1, 1.2) ** 2 + 0.8 * (n1 - 0.5) + 2.0 * (n3 - 0.5)
    f = np.abs((st % 1) - 0.5)
    stripe = (f < 0.13 + 0.15 * np.clip(c, -0.4, 1)) & (c > -0.45 + 0.5 * (n1 - 0.3))
    tone[stripe] = M["nt_rust"]
    tone[stripe & (n2 > 0.6)] = M["nt_rust2"]
    w = np.maximum(th - FIRST, 0) * ROOMS + 0.42 * c ** 2
    no = np.floor(w).astype(int)
    fw = w % 1
    room = (th > FIRST) & (np.abs(c) < 0.80 + 0.05 * (n2 - 0.5)) & (th < math.tau * 2.35) & (w > 0.0)
    wall = np.minimum(fw, 1 - fw) * out / ROOMS / 1.6
    frame = room & ((wall < 2.8 * size) | (np.abs(c) > 0.70))
    glass = room & ~frame & on
    deep = np.clip(wall / (half * 0.42 + 1), 0, 1) * np.clip((0.72 - np.abs(c)) * 4, 0, 1) + 0.18 * (n2 - 0.5)
    tone[frame] = M["nt_seam"]
    tone[frame & (n2 > 0.55)] = M["nt_seam2"]
    tone[glass] = np.where(deep > 0.35, M["nt_dead2"], M["nt_dead"])[glass]
    tone[(c < -0.9) | (c > 0.985) | (back + math.tau * k < 0.035)] = M["nt_old"]
    crack = (np.abs(n1 - 0.5 + 0.25 * (n2 - 0.5)) < 0.014) & ~room & (th < 0.9) & (n3 > 0.45)
    tone[crack] = M["nt_seam"]
    grow = np.sin(th * 26 + 3.6 * c ** 2) * 0.55 * np.clip(half / 25, 0.3, 1) * ~room
    top = h + grow + 1.0 * frame - np.where(glass, 6.0 * size, 0) - 0.9 * crack
    low = np.where(stripe, M["nt_rust2"], M["nt_shell2"]).astype(np.uint16)
    return dict(on=on, h=h, top=np.maximum(top, 0.6), tone=tone, low=low, glass=glass, no=no, deep=deep, size=size, th=th)


def block(i):
    lower = i >= 4
    a, b = (i % 4) % 2, (i % 4) // 2
    x0, x1, y0, y1 = CX[a], CX[a + 1], CY[b], CY[b + 1]
    q = LOW if lower else UP
    m = Fine(x1 - x0, y1 - y0, TALL, q)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0] + (x0 + x1) / 2, Y[:, :, 0] + (y0 + y1) / 2)
    s = coil(x, y)
    on = s["on"][:, :, None]
    if lower:
        body = on & (Z > TALL - s["h"][:, :, None] * 0.96) & (Z <= TALL)
        n = noise3(m.g.shape, 9, 40 + i)
        m.g[body] = np.broadcast_to(s["low"][:, :, None], body.shape)[body]
        m.fill(body & (n > 0.66), "nt_old")
    else:
        body = on & (Z < s["top"][:, :, None])
        m.g[body] = np.broadcast_to(s["tone"][:, :, None], body.shape)[body]
        rng = np.random.default_rng(60)
        for th, r in ((1.25, 0.99), (1.9, 0.95), (2.15, 0.97), (2.4, 0.92), (3.6, 0.99), (4.6, 0.95), (4.8, 0.92)):      # rock grown on it
            o = A0 * math.exp(-B * th) * r
            p = (math.cos(END + th) * o - (x0 + x1) / 2, math.sin(END + th) * o - (y0 + y1) / 2, 5.0)
            rad = rng.uniform(4, 9, 3) + (1, 0, 1)
            nz = noise3(m.g.shape, 5, 7)
            rock = (((X - p[0]) / rad[0]) ** 2 + ((Y - p[1]) / rad[1]) ** 2 + ((Z - p[2]) / rad[2]) ** 2) < 0.7 + 0.6 * nz
            m.fill(rock, "nt_rock")
            m.fill(rock & (nz > 0.55), "nt_rock2")
    return m


PANES = {}


def pane(k, dim):
    """The light in room k (LIT and over: all the older ones), as a sheet lying in its window."""
    if "s" not in PANES:
        g = np.arange(-160, 160, UP) + UP / 2
        PANES["g"] = g
        PANES["s"] = coil(*np.meshgrid(g, g, indexing="ij"))
    s, g = PANES["s"], PANES["g"]
    on = s["glass"] & ((s["no"] == k) if k < LIT else (s["no"] >= LIT))
    I = np.argwhere(on)
    lo, hi = I.min(0) - 2, I.max(0) + 3
    c = tuple(slice(p, q) for p, q in zip(lo, hi))
    on, dp = on[c], s["deep"][c]
    top = s["h"][c] - 1.5 * s["size"][c] + 1.6 * np.clip(dp, 0, 1)
    z0 = max(0.0, float((top[on] - 4.5).min()))
    m = Fine((hi[0] - lo[0]) * UP, (hi[1] - lo[1]) * UP, float(top[on].max()) - z0 + 1.5, UP)
    Z = m._grid()[2] + z0
    body = on[:, :, None] & (Z < top[:, :, None]) & (Z > top[:, :, None] - 4.5)
    names = ("nt_dead", "nt_dim", "nt_dim2") if dim else ("nt_dim2", "nt_glow", "nt_hot")
    t = np.where(dp > 0.58, V.M[names[2]], np.where(dp > 0.2, V.M[names[1]], V.M[names[0]])).astype(np.uint16)
    m.g[body] = np.broadcast_to(t[:, :, None], body.shape)[body]
    AT[k] = [round(float((g[lo[0]] + g[hi[0] - 1]) / 2), 2), round(float((g[lo[1]] + g[hi[1] - 1]) / 2), 2), round(z0, 2)]
    return m


AT = {}


def head(shut=False):
    """From the mouth's own middle: x out of the shell, -y towards the coil, z up;
    the middle plane at z = 54, x = 0 at -30."""
    m = Fine(100, 116, 112, 0.84)
    X, Y, Z = m._grid()
    X = X + 30
    x0, z0 = -30, 54
    n, q = noise3(m.g.shape, 14, 3), noise3(m.g.shape, 4, 4)
    P = lambda a, b, c: (a + x0, b, c + z0)  # noqa: E731

    def skin(on, A):
        m.fill(on, A[0])
        m.fill(on & (n + 0.25 * (q - 0.5) > 0.6), A[2])
        m.fill(on & (n < 0.37), A[1])
    FL, HD = ("nt_flesh", "nt_flesh2", "nt_flesh3"), ("nt_hood", "nt_hood2", "nt_hood3")
    skin(egg(m, P(-3, 0, 0), (22, 43, 42), "nt_flesh"), FL)
    skin(egg(m, P(12, 3, -4), (24, 36, 34), "nt_flesh"), FL)
    # the hood: a warty leather lid over the top of its head, on the coil's side
    for a, w in ((0, 1.0), (10, 0.95), (20, 0.82), (29, 0.62)):
        lid = egg(m, P(a, -11, 7), (16, 38 * w, 42 * w), "nt_hood", pw=2.3, only=(Z - z0 > -14 + a * 0.4))
        skin(lid & (q * 0.5 + n * 0.5 > 0.2), HD)
    r = np.random.default_rng(12)
    for i in range(46):
        a, b = r.uniform(-4, 36), r.uniform(-44, 16)
        col = np.argwhere(m.g[int((a + x0 + 50) / 0.84), int((b + 58) / 0.84)] > 0)
        if len(col):
            egg(m, P(a, b, (col.max() + 0.5) * 0.84 - z0), r.uniform(1.8, 4.6, 3), "nt_hood3" if i % 3 else "nt_hood2")
    # the rim of the hood, a torn pale lip
    L = [P(36 - 0.016 * (b + 11) ** 2, b, 23 - 0.013 * (b + 11) ** 2) for b in np.linspace(-46, 22, 12)]
    tube(m, L, [2.6, 3.2, 3.8, 4.2, 4.4, 4.6, 4.6, 4.4, 4.0, 3.6, 3.0, 2.2], "nt_hood2", 60)
    # its eye, under a heavy fold, looking up at you; and its fellow below
    for s in (1, -1):
        c = np.array((19.0, 24.0, 27.0 * s))
        for d, rad, mat in ((0.0, (15.5, 15.5, 11), "nt_flesh2"), (4.0, (13, 13, 9), "nt_tip"), (6.5, (10.8, 10.8, 8), "nt_glow"), (9.0, (7.4, 7.4, 6.6), "nt_hot")):
            egg(m, P(c[0] + 0.3 * d, c[1] + 0.25 * d, c[2] + s * d), rad, mat)
        if shut:                                                             # a wrinkled lid over it
            lid = egg(m, P(c[0] + 1.5, c[1] + 1.2, c[2] + s * 5), (16.5, 16.5, 13), "nt_flesh")
            skin(lid, FL)
            m.fill(lid & (np.abs(Y - c[1] - 1.5 + 0.10 * (X + 30 - 30 - c[0])) < 1.1), "nt_seam")
        else:
            egg(m, P(c[0] + 3.2, c[1] + 2.4, c[2] + s * 13.2), (8.6, 2.0, 4.0), "nt_eye")
        tube(m, [P(4, 34, s * 32), P(9, 20, s * 42), P(22, 12, s * 43), P(33, 17, s * 37)], [2.5, 5.0, 5.2, 2.4], ["nt_hood2", "nt_hood", "nt_hood"], 30)
    # the beak in the middle of its arms
    tube(m, [P(26, 4, 8), P(40, 4, 7), P(47, 4, -3)], [10, 7, 1.2], "nt_beak", 20)
    tube(m, [P(26, 4, -14), P(38, 4, -14), P(43, 4, -7)], [8, 5.5, 1.2], "nt_beak", 20)
    return m


LONG = {"arm": 116.0, "long": 176.0}


def arm(kind, no=0, half=None):
    """Straight, from its root at -y to its tip; ridged, paler underneath."""
    long = kind == "long"
    L = LONG[kind]
    c = 0.62
    m = Fine(26 if long else 15, L + 6 if half is None else L / 2 + 3, 24 if long else 14, c)
    X, Y, Z = m._grid()
    if half is not None:                                                     # a long one comes in two, so that it can double back
        Y = Y + (half - 0.5) * L / 2
    zc = 12.0 if long else 7.0
    t = np.clip((Y + L / 2) / L, 0, 1)
    r = np.interp(t, (0, 0.2, 0.75, 0.97, 1), (4.3, 4.0, 2.9, 2.5, 0.8) if long else (5.4, 4.5, 2.6, 1.1, 0.5))
    if long:
        r = r + 5.2 * np.exp(-((t - 0.90) / 0.055) ** 2)
    ring = np.sin(Y * (2.0 if long else 1.7) + no) * 0.34
    R = np.hypot(X, Z - zc)
    on = (np.abs(Y) < L / 2) & (R < r + ring)
    n = noise3(m.g.shape, 11, 30 + no)
    m.fill(on, ("nt_flesh", "nt_flesh3", "nt_flesh")[no])
    m.fill(on & (n > 0.60), "nt_flesh3")
    m.fill(on & (n < 0.38), "nt_flesh2")
    m.fill(on & (ring < -0.16), "nt_flesh2")
    m.fill(on & (np.abs(X) > r * 0.72) & (Z < zc + 1.5) & (ring > 0), "nt_tip")
    if long:
        for a in np.linspace(0.835, 0.955, 6):                               # lights on the club
            for s in (-1, 1):
                y = (a - 0.5) * L
                egg(m, (s * 3.8, y, zc + 6.2), (2.0, 2.0, 2.2), "nt_glow")
                egg(m, (s * 3.8, y, zc + 7.6), (1.1, 1.1, 1.2), "nt_hot")
    elif no == 1:
        egg(m, (0, L / 2 - 3, zc + 0.6), (1.9, 2.6, 1.9), "nt_glow")
    return m


def chip(no):
    m = Fine(26, 22, 14, 0.7)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 90 + no)
    a = np.arctan2(Y, X)
    r = 9 + 2.5 * np.sin(a * (3 + no) + no) + 3 * (n - 0.5)
    z = 5 + 0.03 * (X ** 2 + Y ** 2)
    on = (np.hypot(X, Y) < r) & (np.abs(Z - z) < 1.7)
    m.fill(on, "nt_shell")
    m.fill(on & (np.sin(X * 0.6 + no) > 0.35), "nt_rust")
    m.fill(on & (Z < z - 0.6), "nt_old")
    return m


def world(no):
    """A piece of a world the hole has pulled apart: its crust on the +x side,
    layers and what is still molten on the broken one."""
    SX, SY, SZ = ((150, 170, 96), (118, 104, 84), (96, 128, 70))[no]
    m = Fine(SX, SY, SZ, 1.15)
    X, Y, Z = m._grid()
    n, q, f = noise3(m.g.shape, 34, 200 + no), noise3(m.g.shape, 11, 210 + no), noise3(m.g.shape, 4, 220 + no)
    R = SX * 0.93
    d = R - np.sqrt((X + SX * 0.46) ** 2 + Y ** 2 + (Z - SZ * 0.42) ** 2) + 5 * (q - 0.5)            # how deep under its ground
    side = np.maximum.reduce([np.abs(Y + 0.12 * X) - SY * (0.44 - 0.16 * (n - 0.5)), np.abs(Z - SZ / 2) - SZ * (0.46 - 0.30 * (n - 0.5)),
                              -(X + SX * 0.30) + 46 * (n - 0.5) + 0.22 * np.abs(Y)]) + 13 * (q - 0.5) + 3 * (f - 0.5)
    on = (d > 0) & (side < 0)
    pit = np.zeros(on.shape, bool)
    rng = np.random.default_rng(230 + no)
    for _ in range(9):                                                      # old craters
        a, b, r = rng.uniform(-0.9, 0.9), rng.uniform(-0.5, 0.7), rng.uniform(7, 17)
        c = (R * math.cos(a) * math.cos(b) - SX * 0.46, R * math.sin(a) * math.cos(b), R * math.sin(b) + SZ * 0.42)
        pit |= (X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2 < r * r
    on &= ~(pit & (d < 5))
    w = d + 5 * (q - 0.5)
    m.fill(on, "nt_deep")
    for lo, hi, c in ((-9, 5, "nt_crust"), (5, 11, "nt_crust2"), (11, 16, "nt_band"), (16, 26, "nt_rock"), (26, 31, "nt_band"), (31, 44, "nt_rock2")):
        m.fill(on & (w >= lo) & (w < hi), c)
    m.fill(on & (w < 5) & (f > 0.62), "nt_crust2")
    m.fill(on & (w < 5) & (q > 0.66), "nt_band")
    vein = np.abs(q - 0.5 + 0.35 * (f - 0.5)) < 0.028 + 0.0012 * np.clip(w, 0, 60)
    m.fill(on & (w > 22) & vein, "nt_lava")
    m.fill(on & (w > 58 + 14 * (n - 0.5)), "nt_lava")
    m.fill(on & (w > 58) & (f + 0.5 * q > 0.92), "nt_lava2")
    m.fill(on & (w > 58) & (q < 0.40), "nt_deep")
    m.fill(on & (w < 9) & (np.abs(n - 0.52) < 0.010) & (q > 0.42), "nt_lava")    # cracks right through its ground
    return m


PARTS = {"head": head, "heart": lambda: pane(LIT, False), "head_shut": lambda: head(True), "long_a": lambda: arm("long", 0, 0), "long_b": lambda: arm("long", 0, 1)}
PARTS.update({"shell_%d" % i: (lambda i=i: block(i)) for i in range(8)})
PARTS.update({"room_%d" % i: (lambda i=i: pane(i, False)) for i in range(LIT)})
PARTS.update({"dim_%d" % i: (lambda i=i: pane(i, True)) for i in range(LIT)})
PARTS.update({"arm_%d" % i: (lambda i=i: arm("arm", i)) for i in range(3)})
PARTS.update({"world_%d" % i: (lambda i=i: world(i)) for i in range(3)})
PARTS.update({"chip_%d" % i: (lambda i=i: chip(i)) for i in range(3)})


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.book = "nautilus"
        if n.split("_")[0] in ("shell", "head", "chip", "world"):
            m.extra["true_shade"] = True
        if n.startswith("head"):
            one_piece(m.g)
        m.export("vx_dp_naut_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)
    if AT:
        print("ROOMS:", [AT[k] for k in sorted(AT)])


if __name__ == "__main__":
    main()
