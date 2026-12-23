"""The Patient Light, and what stands round it in the last chapter of a war with
the Concord (galaxy/war_finale.gd, stations/vault_raid.gd, careers/muster.gd).

An older people put lighthouses between the stars and one day put them out. This
one would not go out. Theirs is worn, warm stone with not one straight edge;
everything bolted round it is the Concord's, square and white.

| Model | What |
|---|---|
| vx_light_cradle | in space: the Light in its lantern, on the Concord's tug frame |
| vx_light_case_0, _1 | on foot, in the vault: shutters closed, and open |
| vx_light_lamp | the lantern out of its case, as you carry it |
| vx_light_lock, _open | one of the vault's two locks |
| vx_light_door | a slab of the vault's own door |
| vx_lane_spire_concord | the gun tower that closes a jump lane |

    python3 art/voxel/pipeline/patient_light.py [piece ...]
"""
from boss_kit import Model, main, np, rr

PL, PL2, NA, GO, DA, ST, ST2, LI = "ho_plate", "ho_plate2", "ho_navy", "ho_gold", "ho_dark", "ho_steel", "ho_steel2", "ho_lit"
S1, S2, S3, RU, L1, L2 = "ho_stone", "ho_stone2", "ho_stone3", "ho_rune", "ho_light", "ho_light2"


def lantern(m, z0, k=1.0):
    """The thing itself, z0 its foot: a stone bowl, five arms that lean in like
    fingers, and the light between them."""
    X, Y, Z = m._grid()
    x, y, z = X / k, Y / k, (Z - z0) / k
    r, t = np.hypot(x, y), np.arctan2(y, x)
    bowl = (z > 0) & (z < 6) & (r < np.interp(z, (0, 2, 4, 6), (5.6, 4.4, 6.4, 8.0)))
    m.fill(bowl, S2)
    m.fill(bowl & (z > 4.4), S1)
    m.fill(bowl & (np.abs(z - 3.0) < 0.5) & (np.sin(t * 9) > 0.1), RU)
    for i in range(5):
        a = i * 2 * np.pi / 5 + 0.3
        c, s = np.cos(a), np.sin(a)
        pts = [(7.0, 5.0), (9.2, 10), (8.4, 15.5), (5.2, 20), (2.0, 22)]
        for (r0, h0), (r1, h1) in zip(pts, pts[1:]):
            m.bar((r0 * c * k, r0 * s * k, z0 + h0 * k), (r1 * c * k, r1 * s * k, z0 + h1 * k), 1.5 * k, S1 if i % 2 else S2, 1.2 * k)
        m.bar((8.0 * c * k, 8.0 * s * k, z0 + 8 * k), (8.0 * c * k, 8.0 * s * k, z0 + 16 * k), 0.6 * k, RU)
    m.fill((r < np.interp(z, (21, 23, 26), (3.4, 2.6, 0.4))) & (z > 21) & (z < 26), S1)
    ball = np.sqrt(x ** 2 + y ** 2 + (z - 12) ** 2)
    m.fill(ball < 5.2, L2)
    m.fill(ball < 4.4, L1)
    m.fill((np.abs(ball - 5.4) < 0.45) & (np.abs((z - 12) + 0.6 * x) < 0.7), L1)


def cradle():
    m = Model(88, 58, 41)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    lantern(m, 14, 1.0)
    # the tug: a white frame under it, two pods, four clamps
    m.fill(rr((X, Y, Z - 11), (22, 15, 3.2), 2.0) < 0, PL)
    m.fill(rr((X, Y, Z - 11), (22.6, 15.6, 0.8), 0.6) < 0, NA)
    for s in (-1, 1):
        m.fill(rr((X + 14, Y - 20 * s, Z - 11), (20, 6, 5.4), 2.6) < 0, PL)
        m.fill(rr((X + 14, Y - 20 * s, Z - 11), (20.4, 6.4, 1.0), 0.6) < 0, NA)
        m.fill((np.hypot(Y - 20 * s, Z - 11) < 4.6) & (X < -33) & (X > -40), ST2)
        m.fill((np.hypot(Y - 20 * s, Z - 11) < 3.4) & (X < -38) & (X > -40.6), L2)
        m.fill((np.hypot(Y - 20 * s, Z - 11) < 2.0) & (X > 5.4) & (X < 7.4), LI)
        m.bar((12, 13 * s, 12), (36, 6 * s, 11), 2.2, ST)
        m.fill((np.abs(a - 24.6) < 0.8) & (np.abs(X + 14) < 12) & (np.abs(Z - 13) < 0.8) & (Y * s > 0), GO)
    m.fill(rr((X - 36, Y, Z - 11), (3.4, 8.0, 3.0), 1.4) < 0, PL2)
    for y in (-5, 0, 5):
        m.dot(39.2, y, 11, LI, 1.2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar((12 * sx, 10 * sy, 13), (6.4 * sx, 5.0 * sy, 18), 1.6, ST)
            m.dot(6.4 * sx, 5.0 * sy, 18, GO, 1.6)
    m.anchor("engine", -40, 20)
    m.anchor("engine", -40, -20)
    return m


def case(on):
    """The Senate's box: a round plinth, armoured shutters, a dial in front."""
    m = Model(54, 60, 58)
    X, Y, Z = m._grid()
    r, t = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 23) & (Z < 4), ST2)
    m.fill((np.abs(r - 23) < 1.2) & (Z < 4.6), GO)
    m.fill((r < 19) & (Z < 11), PL)
    m.fill((r < 19.6) & (np.abs(Z - 7.4) < 1.0), NA)
    m.fill((np.abs(r - 19) < 0.9) & (Z > 9.8) & (Z < 11.8), GO)
    m.fill((r < 17) & (Z < 11.8), DA)
    lantern(m, 12, 1.25)
    n = 6
    w = (t / (2 * np.pi) * n + 0.5) % 1
    if on:                                                            # shutters folded down round the rim, like petals
        for i in range(n):
            a = i * 2 * np.pi / n
            c, s = np.cos(a), np.sin(a)
            u, v = X * c + Y * s, -X * s + Y * c
            f = (np.abs(v) < 7.0) & (u > 17) & (u < 24.5) & (np.abs(Z - 12.5 + (u - 17) * 0.8) < 1.3)
            m.fill(f, PL2)
            m.fill(f & (np.abs(np.abs(v) - 5.8) < 0.6), "ho_haz")
    else:
        shell = (np.abs(r - 17.4) < 1.6) & (Z > 11) & (Z < 44)
        m.fill(shell, PL)
        m.fill(shell & (np.abs(w - 0.5) > 0.455), DA)
        m.fill(shell & (np.abs(Z - 27) < 2.0), NA)
        m.fill(shell & (np.abs(Z - 40) < 1.0) & (np.floor(t * 18) % 2 == 0), "ho_haz")
        m.fill((np.abs(r - 17.4) < 1.9) & (Z > 14) & (Z < 41) & (np.abs(w - 0.5) > 0.485), L2)      # it leaks
        m.fill((r < 19 - np.clip(Z - 44, 0, 9) * 0.5) & (Z > 44) & (Z < 47), PL2)
        m.fill((np.abs(r - 18.4) < 0.9) & (np.abs(Z - 45) < 1.2), GO)
        m.fill((r < 6) & (Z > 46) & (Z < 49.5), ST2)
        m.fill((r < 3) & (Z > 46) & (Z < 50.5), "ho_warn")
    # the dial, on the side that faces you (+x is its front)
    m.box(20, -4, 0, 25, 4, 14, ST2)
    m.fill((X > 24) & (X < 26) & (np.hypot(Y, Z - 10) < 3.4), GO)
    m.fill((X > 25) & (X < 26.6) & (np.hypot(Y, Z - 10) < 2.2), L2 if on else LI)
    return m


def lamp():
    m = Model(16, 16, 22)
    lantern(m, 0.5, 0.72)
    m.bar((-4, 0, 18.5), (0, 0, 20.6), 0.6, GO)
    m.bar((4, 0, 18.5), (0, 0, 20.6), 0.6, GO)
    return m


def lock(done):
    """A console with a wheel of bolts behind glass."""
    m = Model(20, 60, 46)
    X, Y, Z = m._grid()
    m.fill(rr((X + 4, Y, Z - 20), (5, 26, 20), 2) < 0, PL2)
    m.fill(rr((X + 3, Y, Z - 20), (5, 24, 18), 2) < 0, PL)
    m.fill((np.abs(Z - 3) < 2.4) & (np.abs(Y) < 27) & (X < 4) & (X > -9), ST2)
    r, t = np.hypot(Y, Z - 23), np.arctan2(Z - 23, Y)
    m.fill((r < 14) & (X > 0) & (X < 2.6), DA)
    m.fill((np.abs(r - 14) < 1.2) & (X > 0) & (X < 4), GO)
    spin = 0.39 if done else 0.0
    wheel = (r < 9.5) & (X > 1) & (X < 4)
    m.fill(wheel & ((r < 4) | (np.abs(r - 8.4) < 1.2) | (np.abs(np.sin((t + spin) * 4)) < 0.24)), ST)
    for i in range(8):
        a = i * np.pi / 4 + spin
        far = 9.0 if done else 12.8
        m.bar((3, 6 * np.cos(a), 23 + 6 * np.sin(a)), (3, far * np.cos(a), 23 + far * np.sin(a)), 1.2, "ho_blade")
    m.fill((r < 2.4) & (X > 2) & (X < 5), L2 if done else "ho_warn")
    for s in (-1, 1):
        for z in (8, 14, 20, 26, 32):
            m.fill((X > 1.6) & (X < 3.0) & (np.abs(Y - 20 * s) < 2.2) & (np.abs(Z - z) < 1.6), LI if done or z < 14 else "ho_warn")
        m.fill((X > 1.4) & (X < 2.8) & (np.abs(Y - 20 * s) < 3.0) & (np.abs(Z - 38) < 0.8), GO)
    return m


def slab():
    m = Model(16, 9, 38)
    X, Y, Z = m._grid()
    on = (np.abs(X) < 8.2) & (np.abs(Y) < 3) & (Z < 36)
    m.fill(on, PL)
    m.fill(on & (np.abs(X) > 7.4), ST2)
    m.fill((np.abs(X) < 8.2) & (np.abs(Y) < 3.4) & (np.abs(Z - 18) < 2.6), NA)
    m.fill((np.abs(X) < 8.2) & (np.abs(Y) < 3.6) & (np.abs(np.abs(Z - 18) - 3.0) < 0.5), GO)
    m.fill((np.abs(X) < 5) & (np.abs(Y) < 3.6) & ((np.abs(Z - 8) < 1.0) | (np.abs(Z - 29) < 1.0)), ST)
    m.fill((np.abs(X) < 1.6) & (np.abs(Y) < 3.8) & (np.abs(Z - 18) < 1.2), L2)
    m.fill((np.abs(X) < 8.2) & (np.abs(Y) < 3.4) & (np.abs(Z - 35.6) < 0.8), ST)
    return m


def tower():
    """Three decks of guns on a white mast, built in a night out of stores."""
    m = Model(64, 64, 63)
    X, Y, Z = m._grid()
    r, t = np.hypot(X, Y), np.arctan2(Y, X)
    oct_ = np.maximum(np.maximum(np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.7071)
    m.fill((oct_ < 7) & (Z > 5) & (Z < 52), PL)
    m.fill((oct_ < 7) & (oct_ > 6) & (np.abs((Z + 2) % 9 - 4.5) < 0.6) & (Z < 52), PL2)
    m.fill((oct_ < 7.4) & (np.abs(t % (np.pi / 2) - np.pi / 4) < 0.12) & (Z > 7) & (Z < 50), NA)
    for z, w in ((12, 22), (28, 17), (43, 12)):
        m.fill((oct_ < w) & (np.abs(Z - z) < 2.2), PL)
        m.fill((oct_ < w + 0.8) & (oct_ > w - 1.2) & (np.abs(Z - z) < 0.8), GO)
        m.fill((oct_ < w - 2) & (np.abs(Z - z - 2.4) < 0.5), ST2)
        for i in range(4):
            a = i * np.pi / 2 + (np.pi / 4 if z == 28 else 0)
            c, s = np.cos(a), np.sin(a)
            p = np.array((c * (w - 4.5), s * (w - 4.5)))
            m.fill((np.hypot(X - p[0], Y - p[1]) < 3.8) & (Z > z + 2) & (Z < z + 7), NA)
            for o in (-1.3, 1.3):
                m.bar((p[0] - s * o, p[1] + c * o, z + 5), (p[0] + c * 9 - s * o, p[1] + s * 9 + c * o, z + 5.6), 0.9, ST)
            m.dot(p[0], p[1], z + 7.2, LI, 1.0)
    for i in range(4):                                                     # struts, and tanks slung between
        a = i * np.pi / 2 + np.pi / 4
        c, s = np.cos(a), np.sin(a)
        m.bar((5 * c, 5 * s, 9), (24 * c, 24 * s, 3), 1.6, ST2)
        m.bar((24 * c, 24 * s, 3), (15 * c, 15 * s, 14), 1.2, ST)
        m.dot(24 * c, 24 * s, 3, "ho_warn", 1.7)
    m.bar((0, 0, 50), (0, 0, 61), 2.4, ST, 0.8)
    m.fill((np.abs(r - 8) < 1.0) & (np.abs(Z - 54) < 0.9), GO)
    for i in range(4):
        a = i * np.pi / 2
        m.bar((0, 0, 54), (8 * np.cos(a), 8 * np.sin(a), 54), 0.7, ST)
    m.dot(0, 0, 60, LI, 2.0)
    return m


PIECES = {"light_cradle": cradle, "light_case_0": lambda: case(0), "light_case_1": lambda: case(1), "light_lamp": lamp, "light_lock": lambda: lock(0),
          "light_lock_open": lambda: lock(1), "light_door": slab, "lane_spire_concord": tower}

if __name__ == "__main__":
    main(PIECES, "vx_", "holt")
