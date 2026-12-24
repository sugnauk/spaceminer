"""Galaxy at Large: the hand-drawn decks of the medium ships that go quietly or
go far (vx_sk_<ship>_*). Same rules as ship_decks.py, which builds them;
plans in godot/src/stations/ship_decks_quiet.gd.

| Ship | What she is | Her own pieces |
|---|---|---|
| seeker | an observatory with a library | quilt (table), alcove_a, alcove_b (beds in the wall), globe, jelly (tank), library, scope, probe |
| wraith | silence: everything on springs and felt | nest (cushions round a lantern), cocoon_a, cocoon_b, borer, shrooms, sled, brew (tea) |
| ghostrunner | a smuggler's den | cards, plates, cot_a, cot_b, trap (the hidden hold, open), hide (a hollow crate), brew (bottles) |
| eclipse | dark glass and one ring of light | corona (table and bench), synth, bed_a, bed_b, study, buggy, brew (coffee) |
"""

from ship_decks import HLX, K, M, S, body, cushion, front, line3, model, noise, np, part, rod, rr_mask, shell
from ship_decks_medium import book, bush, cot, frame, mug, stool
from ship_decks_small import grain, small

UMB = S["umb"]


# ================================================================ the Seeker


def seeker_deck():
    """Night-blue carpet with the sky she has charted, and round the scope a
    brass star clock let into the boards."""
    d = small(9, 19, "hdeck3")
    br = d.area(0, 0, 9, 5)
    d.put(br, "hdeck3")
    for k in range(-6, 7):
        d.put(br & (np.abs(d.X - 4.5 - k * 0.75 - (d.Y - 2) * k * 0.09) < 0.02), "hdeck2")
    d.put(br & (np.abs(np.hypot(d.X - 4.5, d.Y - 1) - 3.1) < 0.05), "cyan_dim")
    hab = d.area(0, 5, 9, 10)
    d.put(hab, "corv_navy")
    rnd = np.random.RandomState(21)
    pts = [(rnd.uniform(0.3, 8.7), rnd.uniform(6.3, 9.4)) for _ in range(34)]
    for a, b in ((0, 5), (5, 9), (9, 2), (3, 11), (11, 17), (17, 20), (6, 14), (14, 25), (25, 8), (22, 30), (30, 12)):
        if np.hypot(pts[a][0] - pts[b][0], pts[a][1] - pts[b][1]) < 3.2:
            d.put(hab & d.line(*pts[a], *pts[b], 0.03), "corv_gold2")
    for i, (x, y) in enumerate(pts):
        r = 0.09 if i % 4 == 0 else 0.05
        d.put(hab & (np.abs(d.X - x) + np.abs(d.Y - y) < r), "ivory" if i % 3 else "gold")
    d.put(d.area(0, 5, 3, 6.35), "ivory2")
    d.put(d.area(0, 5, 3, 6.35) & ((d.u + d.v) % 12 < 1), "ter_conc2")
    d.put(d.area(0, 6.35, 3.05, 6.42) | d.area(2.98, 5, 3.05, 6.42), "corv_gold")
    lab = d.area(0, 10, 9, 14)
    d.planks(lab, ("wood_warm2", "wood_warm", "wood_warm2"), "bark", 6, "x", 33)
    cx, cy = 4.7, 12.45
    r = np.hypot(d.X - cx, (d.Y - cy) * 1.0)
    a = np.degrees(np.arctan2(d.Y - cy, d.X - cx))
    d.put(lab & (r < 1.62), "bark2")
    for q in (1.6, 1.34, 0.9):
        d.put(lab & (np.abs(r - q) < 0.03), "corv_gold")
    d.put(lab & (r > 1.36) & (r < 1.56) & (np.mod(a, 15) < 2.4), "corv_gold")
    d.put(lab & (r > 1.4) & (r < 1.53) & (np.mod(a + 22, 90) < 9), "ivory")
    d.put(lab & (r > 0.93) & (r < 1.3) & (np.abs(np.mod(a, 60) - 30) < (1.3 - r) * 22), "corv_navy")
    ho = d.area(0, 14, 9, 19)
    d.put(ho, "hdeck3")
    d.plates(ho, (2.4, 6.6), (15.9, 17.5), "hdeck", "ter_conc2")
    for k in range(5):
        d.put(ho & (np.abs(np.hypot(d.X - 1.15, d.Y - 17.0) - 0.5 - k * 0.32) < 0.02), "cyan_dim")
    d.text("SK-2", 3.55, 16.4, 3, "hdeck")
    d.put(d.area(3.05, 18.7, 5.95, 18.96) & (np.mod((d.X + d.Y) * 3, 1) < 0.5), "helix_cyan")
    d.wear(ho & (d.h == 0), "hdeck2", 14, 5, 0.4)
    return d


def quilt():
    """Supper under a quilt: a low table with the heater under it, floor
    cushions all round, noodles, a lamp."""
    m = model(104, 84, 22)
    X, Y = K.xy(m)
    for x, y, c, c2 in ((-38, 1, "fabric_rust", "ochre"), (38, -2, "teal", "ivory2"), (-12, 33, "ochre", "bark"), (13, -33, "red2", "ivory2")):
        cushion(m, x - 11, y - 9, x + 11, y + 8, 0, 5, c, r=5)
        m.g[np.hypot(X - x, Y - y) < 2, 4] = M[c2]
    e = np.maximum(np.abs(X) / 31.0, np.abs(Y) / 28.0) + 0.03 * np.sin(np.arctan2(Y, X) * 9)
    patch = (np.floor((X + 90) / 9) * 5 + np.floor((Y + 90) / 9) * 3) % 5
    top = np.clip(9 - np.maximum(np.abs(X) - 19, np.abs(Y) - 17) * 1.5, 2, 9)  # it hangs off the table and spreads
    for k, c in enumerate(("red2", "ivory", "corv_navy", "ochre", "fabric_sage")):
        for i, j in zip(*np.nonzero((e < 1) & (patch == k))):
            m.g[i, j, 0:int(top[i, j])] = M[c]
    m.g[(e < 1) & (e > 0.95), 1] = M["fabric_oat"]
    t = rr_mask(m, -19, -17, 19, 17, 4)
    m.g[t, 9:12] = M["wood_warm"]
    m.g[shell(t), 9:12] = M["bark"]
    rod(m, 0, 2, 5.4, 12, 17, "gunmetal")
    rod(m, 0, 2, 4.4, 16, 17, "ochre2")
    m.ellipsoid((1, 3, 17), (1.6, 1.4, 1), "leaf3")
    for x, y, c in ((-12, -4, "ivory"), (12, 6, "teal"), (3, -11, "ivory"), (-8, 11, "red2")):
        rod(m, x, y, 3.4, 12, 14, c)
        rod(m, x, y, 2.4, 13, 14.6, "ochre2")
    mug(m, 13, -9, 12, "ivory")
    mug(m, -14, 5, 12, "teal")
    return m


def alcove(cover, stripe, lit):
    """A bed in the wall behind a round-cornered frame, curtain half drawn,
    books at the foot."""
    m = model(74, 34, 48)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    m.box(-35, -13, 0, 35, 14, 9, "helix_white2")
    front(m, -30, -4, 2, 8, "ivory2")
    front(m, 2, 30, 2, 8, "ivory2")
    m.box(-35, 12, 9, 35, 14, 42, "corv_navy2")
    for x, z in ((-22, 32), (-9, 26), (4, 34), (15, 29), (24, 35)):
        front(m, x, x + 1, z, z + 1, "gold")
    for x0, x1 in ((-35, -31), (31, 35)):
        m.box(x0, -13, 9, x1, 14, 42, "helix_white2")
    cushion(m, -30, -11, 30, 11, 9, 14, "ivory", r=3)
    q = rr_mask(m, -14, -12, 30, 11, 3)
    m.g[q, 13:16] = M[cover]
    m.g[q & (np.floor(X + 60) % 11 < 2), 15] = M[stripe]
    cushion(m, -29, -8, -18, 9, 13, 18, "ivory2", r=3)
    m.box(-35, -13, 40, 35, -10, 45, "helix_white2")
    m.box(-35, 10, 40, 35, 14, 45, "helix_white2")
    front(m, -30, 30, 42, 43, "helix_glow" if lit else "helix_cyan")
    for x in range(20, 31):
        m.box(x, -12 + x % 2, 15, x + 1, -10 + x % 2, 40, stripe if x % 4 < 2 else cover)
    for i, c in enumerate(("red2", "ochre", "teal", "ivory")):
        m.box(12 + i * 2.4, 6, 16, 14 + i * 2.4, 11, 23 - i % 2 * 2, c)
    return m


def globe():
    """A world nobody else has mapped yet, in a brass ring, pins in it."""
    m = model(48, 46, 48)
    rod(m, 0, 0, 13, 0, 3, "bark2")
    rod(m, 0, 0, 3, 3, 10, "brass")
    gx, gy, gz = m._grid()
    r = np.sqrt(gx ** 2 + gy ** 2 + (gz - 26) ** 2)
    ball = r < 15
    m.fill(ball, "teal")
    land = np.sin(gx * 0.31 + 1) + np.sin(gz * 0.36 - gy * 0.2) + np.sin((gx + gz) * 0.22)
    m.fill(ball & (land > 0.55), "ter_sand")
    m.fill(ball & (land > 1.35), "ochre")
    m.fill(ball & (np.abs(gz - 26) > 12.6), "ivory")
    u = gx * 0.94 + (gz - 26) * 0.34
    m.fill((np.abs(u) < 1.2) & (r < 18) & (r > 15.6), "brass")
    for x, y, z in ((-7, -13, 31), (5, -14, 28), (9, -11, 20)):
        m.box(x, y - 2, z, x + 1.6, y, z + 1.6, "red")
    return m


def jelly():
    """The tank: three moon jellies and a light that never goes off."""
    m = model(44, 86, 44)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    p = rr_mask(m, -17, -38, 18, 38, 8)
    m.g[p, 0:12] = M["helix_white2"]
    m.g[shell(p), 9:11] = M["helix_cyan"]
    m.g[K.erode(p, 1), 12:32] = M["blue2"]
    m.g[shell(K.erode(p, 1)), 12:32] = M["teal"]
    m.g[K.erode(p, 1), 31] = M["liq_river"]
    m.g[shell(p), 31:34] = M["ivory2"]
    for x, y, s, c in ((-3, 20, 7, "oru_lilac"), (5, -3, 5.4, "neon_pink"), (-4, -22, 8, "helix_glow")):
        rr = np.hypot(X - x, Y - y)
        m.g[rr < s, 32] = M[c]
        m.g[rr < s * 0.55, 33] = M["ivory"]
        for k in range(6):
            th = k * 1.05 + x
            line3(m, (x + np.cos(th) * s, y + np.sin(th) * s, 32), (x + np.cos(th + 0.5) * s * 1.7, y + np.sin(th + 0.5) * s * 1.6 - 3, 32), c, r=0.7)
    for z, x, s in ((24, -8, 4), (19, 5, 3)):
        m.fill((gy < -36) & (np.hypot(gx - x, gz - z) < s) & (gz > z - 1) & p[:, :, None], "oru_lilac")
    return m


def library():
    """Every survey she ever bound, a ladder on its rail, a cat's cushion."""
    m = model(118, 30, 50)
    m.box(-56, -6, 0, 56, 11, 46, "wood_warm2")
    rnd = np.random.RandomState(14)
    cols = ("red2", "corv_navy", "ochre", "teal2", "ivory2", "bark2", "atlas_green", "fabric_rust")
    for b in range(4):
        x0 = -54 + b * 27.4
        for k, z in enumerate((3, 17, 31)):
            front(m, x0, x0 + 25, z, z + 12, "umbra_black")
            x = x0
            while x < x0 + 23.5:
                w = rnd.choice((2, 2, 3, 3, 4))
                if (b, k) == (2, 1) and x > x0 + 11:
                    break
                hgt = rnd.randint(8, 12)
                front(m, x, min(x + w, x0 + 25), z, z + hgt, cols[rnd.randint(8)], proud=1)
                if w > 2:
                    front(m, x, min(x + w, x0 + 25), z + hgt - 3, z + hgt - 2, "gold2", proud=2)
                x += w
    m.box(18, -9, 17, 24, -6, 25, "brass")
    front(m, 19, 23, 18, 24, "lamp_amber")
    m.box(-56, -7, 44, 56, -5, 46, "brass")
    for x in (-28, -19):
        line3(m, (x, -13, 0), (x, -6, 45), "wood_warm", r=1.1)
    for z in range(6, 44, 7):
        y = -13 + z * 0.155
        line3(m, (-28, y, z), (-19, y, z), "wood_warm", r=0.9)
    return m


def scope():
    """The great scope on its mount, looking out through the roof; a stool,
    a notebook, cold tea."""
    m = model(124, 112, 60)
    gx, gy, gz = m._grid()
    rod(m, 0, 0, 15, 0, 4, "gunmetal2")
    rod(m, 0, 0, 13, 4, 6, "brass")
    rod(m, 0, 0, 7, 6, 22, "helix_white2")
    m.box(-9, -5, 20, 9, 5, 32, "steel2")
    a0, a1 = np.array((-36.0, -26.0, 19.0)), np.array((40.0, 34.0, 36.0))
    ax = (a1 - a0) / np.linalg.norm(a1 - a0)
    t = (gx - a0[0]) * ax[0] + (gy - a0[1]) * ax[1] + (gz - a0[2]) * ax[2]
    dd = np.sqrt(np.maximum((gx - a0[0]) ** 2 + (gy - a0[1]) ** 2 + (gz - a0[2]) ** 2 - t ** 2, 0))
    ln = np.linalg.norm(a1 - a0)
    rad = np.where(t < 16, 3.6, np.where(t < 34, 6.4, 9.6))
    tube = (dd < rad) & (t > 0) & (t < ln)
    m.fill(tube, "ivory")
    m.fill(tube & (t < 16), "gunmetal2")
    for q in (16, 34, 52, ln - 5):
        m.fill((dd < np.where(q < 34, 7.4, 10.6)) & (t > q - 2) & (t < q + 2), "brass")
    m.fill((dd < 8.4) & (t > ln - 1.5) & (t < ln + 1), "helix_glow")
    m.fill((dd < 2.4) & (t > -4) & (t <= 0), "dark")
    line3(m, (-14, 0, 34), (12, 20, 42), "gunmetal", r=2)
    line3(m, (3, -3, 26), (22, -20, 16), "steel2", r=2)                       # the counterweight
    m.ellipsoid((24, -22, 15), (6, 6, 6), "gunmetal")
    stool(m, -44, -22, "red2", 11)
    m.box(-60, -8, 0, -46, 4, 9, "wood_warm2")
    m.box(-58, -6, 9, -50, 1, 10, "ivory")
    mug(m, -49, 1, 9, "teal")
    return m


def probe():
    """A probe on its cradle, half packed: foil, folded panels, one dish."""
    m = model(62, 78, 40)
    X, Y = K.xy(m)
    for y in (-24, 18):
        m.box(-20, y, 0, 20, y + 6, 7, "steel2")
    gx, gy, gz = m._grid()
    b = (np.abs(gx) < 13) & (np.abs(gz - 17) < 11) & (np.abs(gx) + np.abs(gz - 17) < 18) & (np.abs(gy) < 25)
    m.fill(b, "gold2")
    m.fill(b & (noise(m, 4)[:, :, None] > 0.6), "gold")
    m.fill(b & (np.mod(gy + 60, 17) < 2), "gunmetal")
    for s in (-1, 1):
        for k in range(3):
            m.box(min(s * (15 + k * 3), s * (17 + k * 3)), -20, 9, max(s * (15 + k * 3), s * (17 + k * 3)), 18, 26 - k, "corv_navy")
        m.box(min(s * 15, s * 24), -22, 25, max(s * 15, s * 24), -20, 27, "steel")
    r = np.hypot(X, Y - 6)
    for i, j in zip(*np.nonzero(r < 11)):
        z = 29 + int(r[i, j] ** 2 / 24)
        m.g[i, j, z:z + 2] = M["ivory"]
    line3(m, (0, 6, 29), (0, 6, 38), "red", r=0.9)
    m.box(-6, -32, 12, 6, -25, 22, "gunmetal2")
    front(m, -4, 4, 14, 20, "helix_glow")
    return m


# ================================================================ the Wraith


def wraith_deck():
    """Felt, not steel. One violet thread runs through her from the seat to
    the ramp and never crosses itself."""
    d = small(9, 22, "umbra_black2")
    al = d.area(0, 0, 9, 22)
    d.put(al, "floor2")
    br = d.area(0, 0, 9, 5)
    for k in range(-9, 10):                                                   # facets, folded like a dark paper bird
        d.put(br & (np.abs((d.X - 4.5) * 0.8 - k * 0.8 + np.abs(d.Y - 3.1) * 0.7) < 0.025), "umbra_black")
    hab = d.area(0, 5, 9, 9)
    d.put(hab, "gunmetal2")
    n = grain(d, 5)
    d.put(hab & (n > 0.8), "war_gun2")
    for x0, y0, x1, y1 in ((0.0, 5, 4.4, 6.5), (5.9, 6.2, 9, 9)):
        q = d.area(x0, y0, x1, y1)
        d.put(q, "floor2")
        d.put(q & (d.v % 6 < 1), "umbra_black")
    c = np.hypot(d.X - 3.1, (d.Y - 7.65) * 1.05)
    d.put(hab & (c < 1.55), "umbra_black2")
    d.put(hab & (np.abs(c - 1.5) < 0.04), "umbra_violet")
    wd = d.area(0, 9, 9, 14)
    d.put(wd, "umbra_black2")
    hx, hy = np.mod(d.X * 2.2 + (np.floor(d.Y * 2.5) % 2) * 0.5, 1) - 0.5, np.mod(d.Y * 2.5, 1) - 0.5     # rubber studs
    d.put(wd & (np.hypot(hx, hy) < 0.3), "floor2", 1)
    ho = d.area(0, 14, 9, 22)
    d.put(ho, "floor3")
    d.put(ho & (((d.u + d.v) % 14 == 0) | ((d.u - d.v) % 14 == 0)), "floor2")
    for x0 in (0.05, 7.0):
        frame(d, x0, 15.0, x0 + 1.95, 19.0, 0.05, "umbra_violet")
    th = 4.5 + 1.1 * np.sin((d.Y - 3.0) * 0.62) * np.clip((d.Y - 5) / 3, 0, 1) * np.clip((21 - d.Y) / 4, 0, 1)
    slope = np.sqrt(1 + (0.68 * np.cos((d.Y - 3.0) * 0.62)) ** 2)
    d.put((d.Y > 4.4) & (np.abs(d.X - th) < 0.045 * slope) & (c > 1.55), "umbra_violet")
    d.wear(ho & (d.h == 0), "hdeck2", 16, 4, 0.5)
    d.put(d.area(3.05, 21.7, 5.95, 21.94) & (np.mod((d.X + d.Y) * 3, 1) < 0.4), "umbra_violet")
    return d


def nest():
    """Where they sit and say nothing: a heap of cushions round a paper
    lantern, tea on a tray, a lute with a broken string."""
    m = model(110, 98, 26)
    X, Y = K.xy(m)
    for x, y, a, b, c, c2 in ((-32, 14, 14, 12, "umbra_violet", "oru_lilac"), (-10, 30, 15, 11, "gunmetal2", "umbra_violet"), (17, 27, 13, 12, "oru_lilac", "ivory2"),
                              (35, 7, 12, 13, "gunmetal2", "oru_lilac"), (-37, -12, 11, 11, "war_gun2", "umbra_violet"), (27, -17, 13, 11, "umbra_violet", "ivory2"), (-14, -31, 14, 10, "oru_lilac", "gunmetal2")):
        r = ((X - x) / a) ** 2 + ((Y - y) / b) ** 2
        for z in range(0, 8):
            m.g[r < 1 - (z / 9.0) ** 2, z] = M[c]
        m.g[(r < 1) & (np.abs(X - x + (Y - y) * 0.4) < 1), 1:7] = np.where(m.g[(r < 1) & (np.abs(X - x + (Y - y) * 0.4) < 1), 1:7] > 0, M[c2], 0)
    t = np.hypot(X, Y + 1)
    m.g[t < 15, 0:6] = M["umbra_black"]
    m.g[(t < 15) & (t > 13.4), 5] = M["umbra_violet"]
    rod(m, 0, 2, 5, 6, 7, "bark2")
    for z in range(7, 19):
        k = 4.2 + 2.2 * np.sin((z - 7) / 11.0 * 3.14)
        rod(m, 0, 2, k, z, z + 1, "lamp_amber" if z % 3 else "ochre")
    rod(m, 0, 2, 2.6, 19, 20, "bark2")
    for x, y in ((-9, -3), (9, -2), (3, -10)):
        rod(m, x, y, 2.2, 6, 9, "ivory2")
        rod(m, x, y, 1.4, 8, 9, "bark2")
    m.ellipsoid((40, -27, 4), (7, 9, 3.4), "wood_warm")
    rod(m, 40, -26, 2, 6, 8, "dark")
    line3(m, (40, -20, 6), (44, 2, 8), "bark2", r=1.2)
    return m


def cocoon(inner, pillow):
    """A sleeping cocoon: dark felt grown up round a bed, open to one side."""
    m = model(40, 72, 36)
    X, Y = K.xy(m)
    e = np.sqrt((X / 17.0) ** 2 + (Y / 33.0) ** 2)
    ang = np.degrees(np.arctan2(Y / 33.0, X / 17.0))
    m.g[e < 1, 0:7] = M["umbra_black"]
    m.g[e < 0.8, 7:11] = M[inner]
    m.g[(e < 0.8) & (Y < 9), 11:13] = M["gunmetal2"]
    m.g[(e < 0.8) & (Y < 9) & (Y > 5), 12:14] = M[pillow]
    m.g[(e < 0.78) & (Y < 5) & (np.abs(np.mod(X + Y * 0.6, 13) - 6) < 1), 12] = M["umbra_violet"]
    m.ellipsoid((0, 19, 12), (8, 6, 4), pillow)
    rim = (e >= 0.8) & (e < 1)
    top = 12 + 17 * np.clip((Y + 12) / 40.0, 0, 1)
    for i, j in zip(*np.nonzero(rim)):
        if -75 < ang[i, j] < 5:
            continue
        m.g[i, j, 7:int(top[i, j])] = M["war_gun2" if int(ang[i, j] + 360) % 14 < 11 else "umbra_black"]
        m.g[i, j, int(top[i, j]) - 1] = M["oru_lilac" if Y[i, j] > 6 else "umbra_violet"]
    return m


def borer():
    """The quiet drill, hung on springs in a frame and wrapped in blankets.
    You could sleep next to it. They do."""
    m = model(140, 88, 46)
    gx, gy, gz = m._grid()
    m.box(-62, -36, 0, 62, 36, 3, "umbra_black")
    for x in (-58, 54):
        for y in (-32, 28):
            m.box(x, y, 3, x + 4, y + 4, 36, "gunmetal2")
            for z in range(12, 30, 4):
                xx, yy = x * 0.86 + 2, y * 0.62 + 1
                line3(m, (x + 2, y + 2, z + 4), (xx, yy, z), "umbra_violet" if z % 8 else "steel2", r=1)
    for y in (-32, 28):
        m.box(-58, y, 36, 58, y + 4, 40, "gunmetal2")
    for x in (-58, 54):
        m.box(x, -32, 36, x + 4, 32, 40, "gunmetal2")
    r = np.hypot(gy, gz - 20)
    rad = np.where(gx < 18, 15.0, 15.0 * np.clip((56 - gx) / 38.0, 0, 1) ** 0.75)
    core = (r < rad) & (gx > -46) & (gx < 56)
    m.fill(core, "war_gun2")
    th = np.arctan2(gz - 20, gy) / 6.283
    m.fill(core & (gx > 18) & (np.mod(gx * 0.05 + th, 1 / 3.0) < 0.08), "umbra_violet")
    m.fill(core & (gx > 18) & (np.mod(gx * 0.05 + th, 1 / 3.0) > 0.2), "umbra_black2")
    q = (r < rad + 2) & (r >= rad - 1) & (gx > -36) & (gx < 8) & (gz > 13 + 3 * np.sin(gx * 0.3))
    m.fill(q, "gunmetal2")                                                    # quilting
    m.fill(q & ((np.mod(gx + gy, 9) < 1) | (np.mod(gx - gy, 9) < 1)), "umbra_violet")
    for x in (-29, 1):
        m.fill((r < 18) & (r > 15) & (np.abs(gx - x) < 1.6), "ochre2")
    m.fill((r < 9) & (gx <= -46) & (gx > -54), "gunmetal")
    m.fill((r < 5) & (gx <= -54) & (gx > -56), "umbra_seam")
    return m


def shrooms():
    """The garden: beds of moss and glowing mushrooms, because they swallow
    sound and make soup."""
    m = model(50, 124, 40)
    X, Y = K.xy(m)
    for k, (y0, y1, z) in enumerate(((-58, -20, 9), (-18, 20, 15), (22, 58, 21))):
        m.box(-20, y0, 0, 15, y1, z, "umbra_black")
        m.box(-18, y0 + 2, z, 13, y1 - 2, z + 2, "ter_moss")
        front_y = (Y > y0) & (Y < y0 + 1.1) & (X > -20) & (X < 15)
        m.g[front_y, z - 2] = M["umbra_violet"]
        q = (X > -18) & (X < 13) & (Y > y0 + 2) & (Y < y1 - 2) & (noise(m, k) > 0.7)
        m.g[q, z + 1] = M["leaf2"]
        rnd = np.random.RandomState(40 + k)
        for i in range(10):
            x, y, h, s = rnd.uniform(-13, 9), rnd.uniform(y0 + 7, y1 - 7), rnd.randint(3, 10), rnd.uniform(2, 5)
            c = ("oru_lilac", "teal_glow", "umbra_violet", "neon_pink")[(i + k) % 4]
            rod(m, x, y, 1.2, z + 2, z + 2 + h, "ivory2")
            rod(m, x, y, s, z + 2 + h, z + 4 + h, c)
            rod(m, x, y, s * 0.6, z + 4 + h, z + 5 + h, c)
    return m


def sled():
    """Something long under a tarp, tied down twice. Nobody asks."""
    m = model(70, 110, 32)
    X, Y = K.xy(m)
    w = 23 - 9 * np.clip((Y - 6) / 44.0, 0, 1) ** 1.6
    h = 9 + 12 * np.exp(-((Y + 14) / 17.0) ** 2) + 5 * np.exp(-((Y - 24) / 12.0) ** 2) + 1.4 * np.sin(X * 0.4 + Y * 0.2)
    q = (np.abs(X) < w) & (np.abs(Y) < 50)
    for i, j in zip(*np.nonzero(q)):
        e = min(1.0, (w[i, j] - abs(X[i, j])) / 7.0, (50 - abs(Y[i, j])) / 7.0)
        k = 3 + int(max(1, h[i, j] * e ** 0.6))
        m.g[i, j, 3:k + 1] = M["war_gun2" if (int(X[i, j] * 0.5 + Y[i, j] * 0.2 + 90) % 5) else "gunmetal2"]
        for y0 in (-26, 14):
            if abs(Y[i, j] - y0) < 1.4:
                m.g[i, j, k:k + 2] = M["umbra_violet"]
    for x in (-13, 9):
        m.box(x, -53, 0, x + 4, 51, 3, "steel2")
    front(m, -8, 8, 5, 8, "umbra_violet")
    return m


# ================================================================ the Ghostrunner


def ghostrunner_deck():
    """A good carpet, won. In the hold every plate has the same bolts, except
    the ones that lift."""
    d = small(7, 19, "floor2")
    br = d.area(0, 0, 7, 5)
    d.planks(br, ("umbra_black2", "bark2"), "umbra_black", 9, "y", 6)
    d.put(d.area(2.6, 3.7, 4.4, 4.6, 0.1), "red_dark", 1)
    hab = d.area(0, 5, 7, 9)
    d.planks(hab, ("bark2", "bark", "bark2"), "umbra_black", 6, "y", 7)
    q = d.area(0.35, 6.25, 4.35, 8.8)
    d.put(q, "red2", 1)
    d.put(frame(d, 0.45, 6.35, 4.25, 8.7, 0.1, "gold2"), "gold2")
    u, v = np.abs(np.mod(d.X - 0.35, 0.8) - 0.4), np.abs(np.mod(d.Y - 6.3, 0.62) - 0.31)
    inn = d.area(0.75, 6.65, 3.95, 8.4)
    d.put(inn & (np.abs(u + v - 0.27) < 0.035), "corv_navy")
    d.put(inn & (u + v < 0.12), "gold")
    d.put(d.area(0.6, 6.5, 4.1, 8.55) & ~d.area(0.66, 6.56, 4.04, 8.49), "corv_navy")
    for y0 in (6.2, 8.8):
        d.put(d.area(0.35, y0, 4.35, y0 + 0.06) & (d.u % 3 == 0), "ivory2")
    ho = d.area(0, 9, 7, 19)
    d.put(ho, "floor3")
    for i in range(7):
        for j in range(9, 19):
            q = d.area(i, j, i + 1, j + 1)
            d.put(q & ~d.area(i + 0.03, j + 0.03, i + 0.97, j + 0.97), "umbra_black")
            d.bolts([(i + a, j + b) for a in (0.13, 0.87) for b in (0.13, 0.87)], "hdeck2")
    n = grain(d, 3)
    d.put(ho & (d.h == 0) & (n > 0.93), "floor2")
    frame(d, 5.0, 14.98, 7.0, 15.02, 0.03, "umbra_violet")
    d.text("NO ENTRY", 2.4, 18.15, 2, "umbra_violet")
    d.wear(ho & (d.h == 0), "hdeck2", 18, 8, 0.5)
    return d


def cards():
    """The table her deals are done at: green felt, a low lamp, a hand nobody
    should have been dealt, a stack that is still growing."""
    m = model(98, 82, 34)
    X, Y = K.xy(m)
    r = np.hypot(X / 1.22, Y)
    rod(m, 0, 0, 7, 0, 12, "bark2")
    m.g[r < 24, 12:15] = M["wood_warm2"]
    m.g[r < 24, 14] = M["wood_warm"]
    m.g[r < 20.5, 14] = M["atlas_green"]
    m.g[(np.abs(r - 15) < 0.6), 14] = M["atlas_green2"]
    for x0, y0, dx, dy in ((-15, -8, 3.4, -1), (10, 8, 3.4, 1), (-14, 8, 3.4, 0.6)):
        for k in range(4):
            m.box(x0 + k * dx, y0 + k * dy, 15, x0 + k * dx + 2.8, y0 + k * dy + 4.4, 15.8, "ivory" if k % 2 else "ivory2")
    m.box(11.6, -9.6, 15, 14.4, -5.4, 16, "red")
    for x, y, h, c in ((1, 1, 6, "red2"), (5, 3, 4, "corv_navy"), (-3, 3, 3, "gold"), (4, -3, 8, "gold"), (0, -4, 2, "ivory"), (18, -1, 5, "red2"), (-22, 1, 3, "corv_navy")):
        rod(m, x, y, 1.9, 15, 15 + h, c)
        rod(m, x, y, 1.9, 15 + h - 1, 15 + h, "ivory2")
    m.box(-8, -15, 15, -4, -12, 16.6, "gunmetal2")                            # and one small pistol, politely turned away
    m.box(-7, -12, 15, -5, -7, 16.6, "gunmetal")
    rod(m, 16, 13, 2.2, 15, 23, "glass")
    rod(m, 16, 13, 2.2, 15, 19, "ochre2")
    rod(m, -20, -7, 1.8, 15, 18, "ochre2")
    for x, y, c in ((-41, -2, "red2"), (41, 3, "bark"), (-9, 31, "bark"), (12, -32, "red2")):
        rod(m, x, y, 2.2, 0, 9, "gunmetal2")
        rod(m, x, y, 7.4, 9, 12, "bark2")
        rod(m, x, y, 6.6, 12, 13.4, c)
    return m


def plates():
    """Her other names: registry plates from eleven ports, on hooks, with the
    one she is wearing left out."""
    m = model(68, 22, 48)
    m.box(-32, 5, 0, 32, 9, 44, "bark2")
    front(m, -31, 31, 12, 43, "umbra_black2")
    rnd = np.random.RandomState(3)
    cols = (("ivory", "red2"), ("ochre", "dark"), ("corv_navy", "gold"), ("atlas_green", "atlas_cream"), ("helix_white2", "teal2"), ("rusty", "ivory"), ("steel2", "dark"), ("red2", "ivory"), ("ivory2", "corv_navy"))
    k = 0
    for row, z in enumerate((33, 24, 15)):
        for i in range(3):
            x = -29 + i * 20 + row % 2 * 1.5
            if (row, i) == (1, 1):
                front(m, x + 7, x + 9, z + 5, z + 7, "brass", proud=1)
                continue
            a, b = cols[k]
            k += 1
            front(m, x, x + 17, z, z + 7, a, proud=1)
            for q in range(5):
                if rnd.rand() < 0.85:
                    front(m, x + 2 + q * 2.8, x + 4 + q * 2.8, z + 2, z + 5 - rnd.randint(0, 2), b, proud=2)
    m.box(-32, -7, 0, 32, 5, 10, "bark")
    m.box(-28, -5, 10, -12, 3, 13, "gunmetal")
    m.box(-26, -4, 13, -20, 2, 15, "red2")
    rod(m, 4, -1, 3, 10, 16, "ochre")
    for x in (3, 5):
        line3(m, (x, -1, 16), (x + 1, 0, 22), "wood_warm", r=0.6)
    m.box(14, -5, 10, 27, 3, 11, "ivory")
    m.box(17, -3, 11, 24, 0, 12.4, "red2")
    return m


def trap():
    """Two plates up on a strut, a ladder, and what the customs man has never
    seen: gold light on things with no papers."""
    m = model(92, 78, 46)
    X, Y = K.xy(m)
    hole = (np.abs(X) < 25) & (np.abs(Y + 4) < 25)
    m.g[hole, 0] = M["umbra_black"]
    rnd = np.random.RandomState(8)
    for k in range(20):                                                       # drawn flat: it lies below the deck
        x, y, s = rnd.uniform(-21, 14), rnd.uniform(-24, 14), rnd.uniform(3, 6)
        c = ("gold2", "ochre2", "bark", "gold", "oru_lilac", "bark")[k % 6]
        q = hole & (np.abs(X - x) < s) & (np.abs(Y - y) < s * 0.7)
        m.g[q, 0] = M[c]
        m.g[q & (Y < y - s * 0.4), 0] = M["bark2"]
    m.g[hole & (X > 16), 0] = M["dark"]
    for x in (17, 23):
        m.g[hole & (np.abs(X - x) < 1), 0:3] = M["steel2"]
    m.g[hole & (X > 17) & (X < 23) & (np.floor(Y + 60) % 7 < 2), 0:2] = M["steel2"]
    rim = (np.abs(X) < 28) & (np.abs(Y + 4) < 28) & ~hole
    m.g[rim, 0:2] = M["ochre"]
    m.g[rim & (np.floor((X + Y + 200) / 5) % 2 == 0), 0:2] = M["hazard_k"]
    for z in range(0, 34):                                                    # the lid, leaning back
        y = 24 + z * 0.22
        m.box(-25, y, z, 25, y + 3, z + 1, "floor3" if z % 17 else "umbra_black")
    for x, z in ((-21, 4), (20, 4), (-21, 29), (20, 29)):
        front(m, x, x + 2, z, z + 2, "hdeck2")
    line3(m, (-24, 0, 1), (-24, 28, 24), "steel", r=1.1)
    rod(m, 34, -20, 4, 0, 3, "gunmetal2")                                     # a lantern by the edge
    rod(m, 34, -20, 3, 3, 10, "lamp_amber")
    rod(m, 34, -20, 3.4, 10, 12, "gunmetal2")
    m.box(30, 4, 0, 42, 18, 8, "bark")
    m.box(30, 4, 6, 42, 18, 7, "gold2")
    return m


def hide():
    """A crate that isn't: hinged side, a mattress, a book, an air bottle."""
    m = model(66, 72, 40)
    X, Y = K.xy(m)
    m.box(-28, -26, 0, 28, 30, 34, "wood_warm2")
    m.box(-25, -26, 2, 25, 27, 34, 0)
    m.box(-28, 27, 0, 28, 30, 34, "wood_warm")
    for x0 in range(-28, 28, 8):
        m.box(x0, 26.6, 2, x0 + 1, 27, 34, "bark")
    for x in (-28, 25):
        for y in range(-26, 28, 9):
            m.box(x, y, 0, x + 3, y + 1, 34, "bark")
    m.box(-28, -34, 0, 28, -27, 2, "wood_warm")                               # the side, let down
    m.box(-25, -34, 2, 25, -32, 2.8, "bark")
    cushion(m, -23, -20, 8, 24, 2, 6, "ivory2", r=3)
    q = rr_mask(m, -23, -20, 8, 10, 3)
    m.g[q, 6:8] = M["corv_navy"]
    m.g[q & (np.floor(Y + 60) % 8 < 2), 7] = M["ochre"]
    cushion(m, -18, 13, 3, 23, 6, 10, "ivory", r=3)
    rod(m, 17, 18, 4.4, 2, 20, "helix_white2")
    rod(m, 17, 18, 2, 20, 23, "red")
    m.box(12, -2, 2, 22, 7, 6, "red2")
    m.box(13, -14, 2, 21, -8, 3, "ivory")
    m.box(11, 24, 22, 15, 26.6, 28, "lamp_amber")
    front(m, -20, -4, 0, 1, "ochre")
    return m


# ================================================================ the Eclipse


def eclipse_deck():
    """Black glass and ash wood. The lounge floor is the thing she is named
    for: a dark disc with the light coming round it."""
    d = small(11, 24, "umbra_black2")
    br = d.area(0, 0, 11, 5)
    d.put(br, "floor2")
    r = np.hypot(d.X - 5.5, d.Y - 6.4)
    for q in (2.0, 2.9, 3.8, 4.7):
        d.put(br & (np.abs(r - q) < 0.03), "umbra_violet")
    lo = d.area(0, 5, 11, 11)
    n = grain(d, 2)
    a, b = np.floor(d.X * 2.0), np.floor((d.Y - 5) * 2.0)                     # big woven blocks, ash and black
    d.put(lo, "umbra_black2")
    d.planks(lo & ((a + b) % 2 == 0), ("war_gun2", "gunmetal2"), "umbra_black", 4, "x", 3)
    d.planks(lo & ((a + b) % 2 == 1), ("war_gun2", "umbra_black2"), "umbra_black", 4, "y", 5)
    cx, cy = 4.6, 8.35
    r = np.hypot(d.X - cx, d.Y - cy)
    th = np.arctan2(d.Y - cy, d.X - cx)
    ray = 2.34 + 0.14 * np.sin(th * 3 + 1) + 0.05 * np.sin(th * 17) * np.sin(th * 5)
    d.put(lo & (r < ray), "umbra_violet")
    d.put(lo & (r < ray - 0.2) & (n > 0.25), "oru_lilac")
    d.put(lo & (r < 1.98), "ivory")
    d.put(lo & (r < 1.86), "umbra_black")
    d.put(lo & (np.hypot(d.X - cx - 1.33, d.Y - cy + 1.33) < 0.17), "helix_glow")                 # the diamond on the ring
    cr = d.area(0, 11, 11, 15)
    d.put(cr, "gunmetal2")
    d.put(cr & (np.abs(np.mod(d.Y * 2 + 0.3 * np.sin(d.X * 3), 1) - 0.5) < 0.06), "war_gun2")
    d.put(d.area(3.75, 11, 6.75, 15), "bark2")
    d.planks(d.area(3.75, 11, 6.75, 15), ("bark2", "bark"), "umbra_black", 6, "y", 11)
    for x, y, c in ((1.7, 13.1, "umbra_violet"), (9.2, 13.1, "teal2")):
        e = np.hypot((d.X - x) / 1.6, (d.Y - y) / 1.35)
        d.put(cr & (e < 1), c, 1)
        d.put(cr & (np.abs(e - 0.9) < 0.04), "ivory2")
    ho = d.area(0, 15, 11, 24)
    d.put(ho, "floor3")
    d.plates(ho, (3.9, 7.1), (17.2, 19.6, 21.9), "umbra_black", "hdeck2")
    d.put(d.area(4.45, 15, 4.52, 24) | d.area(6.48, 15, 6.55, 24), "helix_cyan")
    frame(d, 0.35, 17.6, 3.6, 21.9, 0.06, "helix_cyan", 0.4)
    frame(d, 8.03, 17.0, 10.95, 21.0, 0.05, "umbra_violet")
    for k in range(9):                                                        # dust the buggy brings home
        y = 22.0 + k * 0.22
        for x in (1.15 + k * 0.36, 2.75 + k * 0.3):
            d.put(ho & (np.abs(d.X - x) < 0.17) & (np.abs(d.Y - y) < 0.12) & (n > 0.5), "ter_sand")
    d.put(d.area(4.05, 23.7, 6.95, 23.95) & (np.mod((d.X + d.Y) * 3, 1) < 0.5), "helix_cyan")
    d.wear(ho & (d.h == 0), "hdeck2", 22, 9, 0.5)
    return d


def corona():
    """A bench round a table of black glass, one bright line under its edge:
    from above, the eclipse again."""
    m = model(126, 126, 26)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    seat = (r > 38) & (r < 55) & ~((a > -62) & (a < -22)) & ~((a > 118) & (a < 152))
    m.g[seat, 0:6] = M["umbra_black"]
    m.g[seat & (r < 40), 4] = M["umbra_seam"]
    m.g[seat, 6:10] = M["gunmetal2"]
    m.g[seat & (np.mod(a, 17) < 1.2), 8:10] = M["umbra_black"]
    bk = seat & (r > 50) & (Y > -12)
    m.g[bk, 10:18] = M["gunmetal2"]
    m.g[bk & (r > 53.6), 10:18] = M["umbra_black"]
    for x, y, c in ((-44, 8, "umbra_violet"), (-16, 42, "oru_lilac"), (33, 30, "ivory2"), (-28, -37, "umbra_violet")):
        m.ellipsoid((x, y, 12), (6, 5, 4), c)
    q = seat & (a > 40) & (a < 74) & (r < 50)
    m.g[q, 10] = M["teal2"]
    m.g[q & (np.floor(a) % 6 < 2), 10] = M["ivory"]
    m.g[r < 9, 0:11] = M["umbra_black"]
    m.g[r < 21, 11] = M["helix_glow"]
    m.g[r < 20, 12:14] = M["umbra_black"]
    m.g[(r < 21) & (r > 19.4), 12] = M["ivory"]
    m.g[(np.abs(X - Y * 0.7 + 4) < 2) & (r < 17), 13] = M["gunmetal2"]        # a reflection
    for x, y in ((-10, -5), (11, 5), (-3, 12)):
        rod(m, x, y, 3.8, 14, 15, "ivory2")
        rod(m, x, y, 2.6, 14, 16, "ochre2" if x < 0 else "red2")
    mug(m, 6, -10, 14, "ivory")
    mug(m, -14, 4, 14, "umbra_violet")
    rod(m, 2, 1, 2, 14, 22, "glass")
    rod(m, 2, 1, 1.2, 22, 26, "ter_flower")
    return m


def synth():
    """Two keyboards, a tape machine and a cello: long nights off the grid."""
    m = model(110, 40, 50)
    m.box(-44, -6, 12, 14, 8, 16, "umbra_black")
    for x in (-42, 10):
        m.box(x, -4, 0, x + 3, 6, 12, "steel2")
    for i in range(27):
        x = -42 + i * 2
        m.box(x, -6, 16, x + 1.6, 1, 17, "ivory")
        if i % 7 not in (2, 6):
            m.box(x + 1.4, -2.4, 17, x + 2.6, 1, 18, "umbra_black")
    for i in range(12):
        rod(m, -40 + i * 4.4, 4.6, 1, 16, 18, ("helix_cyan", "umbra_violet", "ochre")[i % 3])
    m.box(-34, 8, 22, 6, 14, 25, "gunmetal2")
    for i in range(18):
        m.box(-33 + i * 2.1, 7, 25, -31.6 + i * 2.1, 12, 26, "ivory")
    m.box(-38, 13, 26, 8, 16, 44, "umbra_black2")
    for x in (-27, -4):
        for k in range(24):
            th = k * 0.262
            front(m, x + 7 * np.cos(th) - 0.8, x + 7 * np.cos(th) + 0.8, 35 + 6.5 * np.sin(th) - 0.8, 35 + 6.5 * np.sin(th) + 0.8, "steel2", proud=1)
        front(m, x - 2, x + 2, 33, 37, "umbra_violet", proud=1)
    front(m, -18, -13, 29, 32, "lamp_red")
    gx, gy, gz = m._grid()
    body_ = ((((gx - 36) / 9.0) ** 2 + ((gz - 11) / 9.0) ** 2 < 1) | (((gx - 36) / 6.6) ** 2 + ((gz - 23) / 7.0) ** 2 < 1)) & (gy > 5) & (gy < 11)
    m.fill(body_, "wood_warm")
    m.fill(body_ & (np.abs(np.abs(gx - 36) - 4) < 0.8) & (gz > 13) & (gz < 19) & (gy < 6), "dark")
    m.box(35, 4, 14, 37, 7, 46, "bark2")
    m.box(33.6, 4, 44, 38.4, 7, 48, "bark2")
    line3(m, (46, 3, 1), (50, 9, 34), "ivory2", r=0.6)
    stool(m, -14, -14, "umbra_violet", 9, 6)
    return m


def moonbed(cover, fold, side):
    """A round bed with its headboard curved about it."""
    m = model(94, 84, 28)
    X, Y = K.xy(m)
    r = np.hypot(X, Y + 2)
    m.g[r < 34, 0:4] = M["umbra_black"]
    m.g[(r < 35) & (r > 32), 2] = M["umbra_seam"]
    m.g[r < 32, 4:9] = M["ivory2"]
    m.g[r < 30.6, 9] = M["ivory"]
    q = (r < 32.6) & (Y + X * 0.25 * side < 6)
    m.g[q, 8:12] = M[cover]
    m.g[q & (np.mod(r, 9) < 1.2), 11] = M[fold]
    m.g[q & (Y + X * 0.25 * side > 0), 12] = M[fold]
    for x, y, c in ((-10, 19, "ivory"), (9, 20, "ivory"), (0, 14, fold)):
        cushion(m, x - 8, y - 5, x + 8, y + 5, 9, 14, c, r=4)
    hb = (r > 34) & (r < 39) & (Y > 4)
    top = 14 + 9 * np.clip((Y - 4) / 30.0, 0, 1)
    for i, j in zip(*np.nonzero(hb)):
        m.g[i, j, 0:int(top[i, j])] = M["gunmetal2"]
        m.g[i, j, int(top[i, j]) - 1] = M["umbra_violet"]
    x = 41 * side
    rod(m, x, -10, 4.4, 0, 9, "umbra_black")
    rod(m, x, -10, 2.4, 9, 15, "lamp_amber")
    return m


def study():
    """The desk between the cabins: star charts, a model of her, a lamp."""
    m = model(84, 30, 46)
    body(m, UMB, -36, -8, 0, 20, 9, 15, "umbra_black", "bark", r=4, rim="umbra_violet")
    m.box(-36, 9, 0, 20, 12, 40, "umbra_black2")
    front(m, -32, 16, 20, 38, "corv_navy2")
    gx, gy, gz = m._grid()
    for q in (5, 9):
        m.fill((np.abs(np.hypot(gx + 8, gz - 29) - q) < 0.6) & (gy > 8) & (gy < 9.2) & (np.abs(gz - 29) < 8.6), "helix_cyan")
    front(m, -9, -7, 28, 30, "gold", proud=1)
    front(m, -3, -1, 30, 32, "ivory", proud=1)
    front(m, 0, 2, 25, 27, "red", proud=1)
    m.box(-30, -5, 15, -12, 5, 16, "ivory2")
    m.box(-26, -3, 16, -16, 3, 16.6, "teal2")
    for k in range(10):                                                       # her, in small
        m.box(-5 - k, 2 - k * 0.7, 17, 7 + k, 3 - k * 0.7, 19, "umbra_black2")
    front(m, -10, 12, 17, 18, "umbra_seam")
    rod(m, 15, 3, 2, 15, 24, "brass")
    rod(m, 15, 3, 4, 24, 28, "lamp_amber")
    rod(m, 31, 1, 6, 0, 9, "ivory2")
    bush(m, ((31, 1, 16, 8), (28, 2, 24, 5), (35, 1, 23, 5)), 9, ("leaf1", "leaf2", "leaf3"))
    return m


def buggy():
    """The moon buggy: wire wheels, two seats, a rock in the back."""
    m = model(100, 134, 46)
    gx, gy, gz = m._grid()
    X, Y = K.xy(m)
    for x in (-37, 37):
        for y in (-42, 40):
            r = np.hypot(gy - y, gz - 12)
            q = np.abs(gx - x) < 6
            m.fill(q & (r < 12.4) & (r > 9), "steel2")
            m.fill(q & (r < 12.4) & (r > 9) & (np.mod(np.degrees(np.arctan2(gz - 12, gy - y)) + gx * 6, 24) < 12), "gunmetal")
            m.fill((np.abs(gx - x) < 3) & (r < 5), "gold2")
            line3(m, (x * 0.8, y, 12), (x * 0.4, y * 0.8, 15), "steel", r=1.6)
            m.box(x - 7, y - 15, 25, x + 7, y + 15, 27, "ochre")
    m.box(-19, -52, 11, 19, 46, 16, "helix_white2")
    m.box(-17, 34, 16, 17, 54, 22, "helix_white2")
    front(m, -12, 12, 12, 15, "helix_cyan")
    for x, c in ((-10, "umbra_violet"), (10, "umbra_violet")):
        cushion(m, x - 8, -8, x + 8, 10, 16, 20, c, r=3)
        m.box(x - 8, -12, 16, x + 8, -8, 31, "gunmetal2")
        m.box(x - 6, -8, 20, x + 6, -7, 29, c)
    m.box(-4, 20, 16, 4, 26, 27, "gunmetal2")
    m.box(-7, 18, 25, 7, 21, 31, "gunmetal")
    front(m, -5, 5, 26, 30, "helix_glow")
    m.box(-18, -50, 16, 18, -16, 18, "steel2")
    for x in (-19, 17):
        m.box(x, -51, 16, x + 2, -15, 25, "steel2")
    m.ellipsoid((-5, -34, 24), (11, 10, 8), "rock3")
    m.ellipsoid((-2, -36, 29), (4, 4, 3), "crystal")
    m.box(8, -46, 18, 16, -26, 24, "red2")
    r = np.hypot(X - 12, Y - 46)                                              # the dish
    line3(m, (12, 46, 22), (12, 46, 36), "steel", r=1)
    for i, j in zip(*np.nonzero(r < 10)):
        z = 35 + int(r[i, j] ** 2 / 20)
        m.g[i, j, z:z + 2] = M["gold"]
    for x in (-12, -4):
        m.box(x, 54, 17, x + 5, 56, 21, "lamp_white")
    return m


# ================================================================ something hot to drink


def counter(m, top, lit):
    """A narrow dark counter with a lit shelf over it and a first aid bag."""
    body(m, UMB, -44, -8, 0, 44, 9, 15, "umbra_black", top, r=3, rim="umbra_violet")
    for x in (-42, -13, 16):
        front(m, x, x + 26, 2, 12, "war_gun2")
        front(m, x + 11, x + 15, 10, 11, "umbra_violet", proud=1)
    m.box(-44, 9, 0, 44, 12, 42, "umbra_black2")
    front(m, -40, 22, 38, 39, lit)
    m.box(-40, 5, 27, 22, 9, 28, top)
    m.box(27, 5, 22, 41, 9, 35, "red2")
    front(m, 33, 35, 25, 32, "ivory")
    front(m, 30, 38, 27, 30, "ivory")
    return m


def brew_tea():
    """An iron kettle, soup from the garden, bowls nobody made in a hurry."""
    m = counter(model(94, 30, 46), "bark", "lamp_amber")
    m.ellipsoid((-28, 0, 19), (6, 6, 5), "gunmetal")
    line3(m, (-33, 0, 23), (-28, 0, 28), "bark2")
    line3(m, (-28, 0, 28), (-23, 0, 23), "bark2")
    rod(m, -9, 0, 6, 15, 21, "gunmetal2")
    rod(m, -9, 0, 5, 20, 21.6, "ochre2")
    for x, c in ((-8, "oru_lilac"), (-11, "ivory")):
        rod(m, x, 1, 1.2, 21, 22, c)
    for x, c in ((6, "ivory2"), (13, "oru_lilac"), (20, "bark2")):
        rod(m, x, -1, 3, 15, 18, c)
    for i, c in enumerate(("bark", "ochre2", "leaf2", "oru_lilac", "bark", "ochre")):
        rod(m, -35 + i * 9, 7, 2.4, 28, 34 - i % 2 * 2, c)
    return m


def brew_bar():
    """Bottles from every port that threw them out, and a coffee pot."""
    m = counter(model(94, 30, 46), "wood_warm2", "umbra_violet")
    for i, (c, h) in enumerate((("ochre2", 9), ("atlas_green", 8), ("red2", 9), ("ivory", 6), ("ochre", 9), ("blue2", 7), ("atlas_green", 9), ("ochre2", 7), ("red2", 8))):
        x = -36 + i * 6.6
        rod(m, x, 7, 2, 28, 28 + h - 3, c)
        rod(m, x, 7, 1, 28 + h - 3, 28 + h, c)
    m.box(-34, -3, 15, -20, 5, 28, "steel2")
    front(m, -32, -22, 17, 23, "dark", sink=1)
    m.box(-30, -4, 15, -24, 0, 20, "bark2")
    for x, y, c in ((-12, 0, "ivory"), (-5, -3, "red2"), (16, 1, "ivory")):
        mug(m, x, y, 15, c)
    rod(m, 6, 1, 5, 15, 17, "gunmetal2")
    for x, y in ((4, 0), (8, 2), (6, 3)):
        m.ellipsoid((x, y, 18), (2, 2, 1.8), "ochre")
    return m


def brew_press():
    """A machine as polished as she is, six small cups, one orchid."""
    m = counter(model(94, 30, 46), "gunmetal2", "helix_cyan")
    m.box(-34, -5, 15, -10, 6, 29, "helix_white2")
    front(m, -31, -13, 17, 23, "dark", sink=2)
    for x in (-27, -18):
        m.box(x, -6, 22, x + 3, -3, 25, "steel")
        rod(m, x + 1, -5, 1.8, 15, 18, "ivory")
    front(m, -30, -27, 25, 27, "helix_cyan")
    front(m, -17, -14, 25, 27, "lamp_red")
    for i in range(6):
        rod(m, -4 + (i % 3) * 6, -2 + (i // 3) * 5, 2, 15, 18, "ivory" if i % 2 else "umbra_violet")
    rod(m, 19, 0, 3, 15, 20, "ivory2")
    line3(m, (19, 0, 20), (15, -1, 30), "leaf2", r=0.7)
    for x, z in ((15, 30), (17, 27), (13, 27)):
        m.ellipsoid((x, -2, z), (2, 1.6, 2), "oru_lilac")
    return m


PIECES = {
    "seeker": {"quilt": quilt, "alcove_a": lambda: alcove("fabric_sage", "ivory2", True), "alcove_b": lambda: alcove("fabric_rust", "ochre", False),
               "globe": globe, "jelly": jelly, "library": library, "scope": scope, "probe": probe},
    "wraith": {"nest": nest, "cocoon_a": lambda: cocoon("ivory2", "oru_lilac"), "cocoon_b": lambda: cocoon("gunmetal2", "ivory2"), "borer": borer,
               "shrooms": shrooms, "sled": sled, "brew": brew_tea},
    "ghostrunner": {"cards": cards, "plates": plates, "trap": trap, "hide": hide, "brew": brew_bar,
                    "cot_a": lambda: cot(UMB, "bark2", "ivory2", "red2", "gold2", book),
                    "cot_b": lambda: cot(UMB, "umbra_black", "ivory", "corv_navy", "umbra_violet", None, 4)},
    "eclipse": {"part": lambda: part(HLX), "corona": corona, "synth": synth, "bed_a": lambda: moonbed("umbra_violet", "oru_lilac", -1),
                "bed_b": lambda: moonbed("teal2", "ivory2", 1), "study": study, "buggy": buggy, "brew": brew_press},
}
DECKS = {"seeker": seeker_deck, "wraith": wraith_deck, "ghostrunner": ghostrunner_deck, "eclipse": eclipse_deck}
