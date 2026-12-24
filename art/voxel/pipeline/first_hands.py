"""What the war with the Clans needs beside Kell and her foundry (boss_kell.py):
the last chapter's hulks, chains and containers (galaxy/war_finale.gd,
stations/dock_raid.gd, careers/muster.gd). Colours: book "kell".

| Model | What |
|---|---|
| vx_lane_spire_rust | three dead ships welded nose to tail and hung with guns: closes a jump lane |
| vx_hands_lash, _cut | a chain over the sixth ship's back; and what is left on the deck |
| vx_hands_winch_0, _1 | the winch that holds one; let go |
| vx_hands_lever_0, _1 | the yard crane's stand; thrown |
| vx_hands_helm | the old ship's wheel, a rail worn to the shape of a hand |
| vx_hands_stack | two containers end on, one tile wide: shut the foundry's door |
| vx_hands_box_0.._2 | a container, as it comes down |

    python3 art/voxel/pipeline/first_hands.py [piece ...]
"""
from boss_kell import (BR, BR2, CM, CR, DA, EM, HI, HI2, HZ, IR, IR2, LA, ME, ME2, RE, RE2, ST, ST2, WA, WO, bolts, stripes)
from boss_kit import Model, main, noise3, np, rr, rub


def seam(m, a, b, r=1.5):
    """A weld nobody ground down."""
    a, b = np.array(a, float), np.array(b, float)
    n = int(np.linalg.norm(b - a) / 1.6) + 1
    for i in range(n + 1):
        p = a + (b - a) * i / n
        m.dot(p[0], p[1], p[2], (ST, WO, ST2)[i % 3], r)


def gun(m, x, y, z, t, k=1.0):
    c, s = np.cos(t), np.sin(t)
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y - y) < 4.2 * k) & (Z > z - 1) & (Z < z + 1.4), IR2)
    m.fill((np.hypot(X - x, Y - y) < 3.4 * k) & (Z > z) & (Z < z + 5.4 * k), RE2)
    for o in (-1.4, 1.4):
        m.bar((x - s * o, y + c * o, z + 3.4 * k), (x + c * 11 * k - s * o, y + s * 11 * k + c * o, z + 4.6 * k), 0.95, ST)
        m.dot(x + c * 11 * k - s * o, y + s * 11 * k + c * o, z + 4.6 * k, DA, 1.1)
    m.dot(x - c * 1.5, y - s * 1.5, z + 5.8 * k, LA, 0.9)


def hulks():
    """A freighter on its tail, a tug across it, half a gunship on top."""
    m = Model(63, 74, 62)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8, 5)
    # the freighter, stood on its engines and leaning
    x, y = X + 4 - (Z - 28) * 0.10, Y - 2
    hull = (rr((x, y), (9.0, 11.0), 3.0) < 0) & (Z > 3) & (Z < 46 + 4 * np.sin(Y * 0.5))
    m.fill(hull, IR)
    m.fill(hull & (np.abs((Z + 1) % 9 - 4.5) > 3.9), IR2)
    m.fill(hull & (np.abs(y) < 4) & (Z > 9) & (Z < 41), RE2)
    m.fill(hull & (np.abs(y) < 4) & (np.abs((Z % 9) - 4.5) < 1.6) & (Z > 9) & (Z < 41) & (x > 0), CM)          # what is left of a name
    m.fill(hull & (n > 0.70), WO)
    hole = hull & (np.sqrt((x - 8) ** 2 + ((y + 6) * 0.8) ** 2 + ((Z - 34) * 0.8) ** 2) < 6.5)
    m.fill(hole, 0)
    m.fill(hull & (np.sqrt((x - 5) ** 2 + ((y + 6) * 0.8) ** 2 + ((Z - 34) * 0.8) ** 2) < 7.6) & (x < 4), DA)
    for s in (-1, 1):
        m.fill((np.hypot(X + 7, Y - 2 - 6 * s) < 4.0) & (Z < 6), ST2)
        m.fill((np.hypot(X + 7, Y - 2 - 6 * s) < 2.6) & (Z < 1.4), CR)
    # the tug, rammed through it crossways
    u, v = X * 0.94 + Y * 0.34, -X * 0.34 + Y * 0.94
    tug = (rr((v, u, Z - 18), (30, 7.0 - np.clip(np.abs(v) - 18, 0, 20) * 0.25, 6.0), 2.4) < 0)
    m.fill(tug, RE)
    m.fill(tug & (np.abs(np.abs(v) - 14) < 0.9), BR2)
    m.fill(tug & (np.abs(Z - 18) < 1.0), IR2)
    stripes(m, tug & (np.abs(v) > 25), v + Z, 4)
    m.fill(tug & (v > 17) & (v < 23) & (Z > 21.4) & (np.abs(u) < 4), LA)
    for s in (-1, 1):
        m.fill((np.hypot(v + 24, u - 6.5 * s) < 3.0) & (np.abs(Z - 18) < 7), ST2)
        m.bar((-9 + 3 * s, -24, 12), (0, -7, 6), 1.4, IR)
    # a gunship's front half, its cut end down
    g = (np.abs(Y + 1) < 13 - np.abs(X + 2) * 0.35) & (np.abs(X + 2) < 17) & (Z > 41) & (Z < 50 - np.abs(X + 2) * 0.16)
    m.fill(g, IR2)
    m.fill(g & (Z > 47.4 - np.abs(X + 2) * 0.16), RE2)
    m.fill(g & (np.abs(Y + 1) < 1.8), HZ)
    m.fill(rr((X - 6, Y + 1, Z - 51), (5, 4, 3), 1.6) < 0, IR)
    m.fill((rr((X - 9.6, Y + 1, Z - 51.6), (1.6, 3.2, 1.4), 0.6) < 0), LA)
    m.fill((np.abs(Z - 42) < 1.2) & g & (n > 0.45), EM)                       # still warm from the torch
    seam(m, (-13, -10, 41.6), (9, -11, 41.6))
    seam(m, (9, -11, 41.6), (12, 11, 41.6))
    seam(m, (5, -9, 12), (6, -9, 24))
    seam(m, (4, 13, 12), (5, 13, 24))
    # chains and struts that hold the lot together
    for a, b in (((-20, 18, 14), (-4, 11, 38)), ((20, -18, 14), (10, -8, 40)), ((-26, -16, 6), (-12, -8, 22)), ((24, 20, 8), (4, 13, 26))):
        m.bar(a, b, 1.2, IR)
        m.dot(*a, BR, 2.2)
        m.dot(*b, BR, 1.8)
    for px, py, pz in ((-26, -16, 6), (24, 20, 8)):                          # fuel drums slung off it
        m.fill((np.hypot(X - px, Y - py) < 5.0) & (np.abs(Z - pz) < 5.4), HZ)
        m.fill((np.hypot(X - px, Y - py) < 5.3) & (np.abs(np.abs(Z - pz) - 2.6) < 0.7), DA)
    # and guns off six other ships
    gun(m, -8.6, 24.0, 24, 1.9)
    gun(m, 9.4, -22.0, 24, -1.3)
    gun(m, -14, -3, 49, np.pi)
    gun(m, -2, 8, 50, 1.4, 0.9)
    gun(m, 1, -10, 50, -1.4, 0.9)
    gun(m, 14, 5, 12, 0.3)
    m.bar((-3, -1, 50), (-4, -1, 60), 1.4, ST, 0.6)
    m.fill((np.abs(Y + 1) < 0.6) & (X > -13) & (X < -4) & (Z > 53) & (Z < 59 - (X + 13) * 0.2), RE)       # their flag
    m.dot(-4, -1, 60.4, WA, 1.5)
    return rub(m, (IR,), WO, 12, 0.6)


def links(m, pts, r=2.4, w=0.95):
    """A chain along these points, every other link turned."""
    p = [np.array(q, float) for q in pts]
    i = 0
    for a, b in zip(p, p[1:]):
        d = b - a
        l = np.linalg.norm(d)
        d /= l
        side = np.cross(d, (0, 0, 1.0))
        side = side / np.linalg.norm(side) if np.linalg.norm(side) > 0.1 else np.array((1.0, 0, 0))
        up = np.cross(side, d)
        k = max(1, int(round(l / (r * 2.1))))
        for j in range(k):
            c = a + d * l * (j + 0.5) / k
            q = side if i % 2 else up
            e = d * r * 1.35
            for s in (-1, 1):
                m.bar(c - e + q * s * r * 0.72, c + e + q * s * r * 0.72, w, IR if i % 2 else IR2)
            m.bar(c - e - q * r * 0.72, c - e + q * r * 0.72, w, ST2)
            m.bar(c + e - q * r * 0.72, c + e + q * r * 0.72, w, ST2)
            i += 1


def lash(cut=False):
    """Across the ship's back in y, down to a ring in the dock floor either side."""
    m = Model(20, 88, 40 if not cut else 12)
    X, Y, Z = m._grid()
    for s in (-1, 1):
        m.fill((rr((X, Y - 39 * s, Z - 1.6), (6.4, 4.4, 1.6), 0.8) < 0), IR2)
        m.fill((np.abs(np.hypot(Y - 39 * s, Z - 4) - 3.0) < 1.0) & (np.abs(X) < 1.4), BR)
        bolts(m, [(x, 39 * s + y, 3.4) for x in (-4.6, 4.6) for y in (-2.6, 2.6)], ST)
    if cut:
        for s in (-1, 1):
            links(m, [(0, 37 * s, 4), (3 * s, 27 * s, 2.6), (-3 * s, 19 * s, 2.6), (1, 11 * s, 2.6)])
            m.dot(1, 9.4 * s, 2.8, EM, 1.6)
        return m
    links(m, [(0, -38, 5), (0, -28, 19), (0, -17, 30), (0, 0, 34.5), (0, 17, 30), (0, 28, 19), (0, 38, 5)], 2.6, 1.1)
    m.fill(rr((X, Y, Z - 35), (4.0, 4.4, 2.2), 0.9) < 0, RE)                     # their mark, wired to it
    m.fill((np.abs(X) < 2.8) & (np.abs(Y) < 1.0) & (Z > 36) & (Z < 37.6), CM)
    m.fill((np.abs(X - 1.6) < 1.2) & (np.abs(Y) < 2.6) & (Z > 36) & (Z < 37.6), CM)
    return m


def winch(free):
    m = Model(26, 60, 40)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 2), (10, 27, 2), 1.0) < 0, IR2)
    stripes(m, (rr((X, Y, Z - 3.4), (10.2, 27.2, 0.8), 0.4) < 0) & (np.abs(X) > 8.4), Y, 3)
    for s in (-1, 1):
        m.fill((np.abs(Y - 19 * s) < 2.0) & (np.hypot(X, Z - 17) < 13 - np.clip(17 - Z, 0, 20) * 0.1) & (Z > 3), RE)
        m.fill((np.abs(Y - 19 * s) < 2.6) & (np.abs(np.hypot(X, Z - 17) - 11.6) < 1.0), BR2)
        m.fill((np.abs(Y - 19 * s) < 3.0) & (np.hypot(X, Z - 17) < 3.4), BR)
    drum = (np.abs(Y) < 17) & (np.hypot(X, Z - 17) < 6)
    m.fill(drum, ST2)
    if not free:
        coil = (np.abs(Y) < 16) & (np.hypot(X, Z - 17) < 9.6 + 0.9 * np.sin(Y * 2 * np.pi / 4))
        m.fill(coil, IR)
        m.fill(coil & (np.sin(Y * 2 * np.pi / 4 + X * 0.5) > 0.5), IR2)
        links(m, [(9, 0, 22), (11, 0, 12), (12, 0, 3)], 2.2, 1.0)
        m.bar((2, 23, 17), (8, 23, 31), 1.2, ST)                              # the brake, on
        m.dot(8.6, 23, 32, WA, 2.0)
    else:
        links(m, [(6, -4, 3.4), (10, 4, 3.0), (4, 12, 3.0), (10, 20, 3.0)], 2.2, 1.0)
        m.bar((2, 23, 17), (11, 23, 9), 1.2, ST)
        m.dot(11.6, 23, 8.4, LA, 2.0)
        m.fill((np.hypot(X, Z - 17) < 6.4) & (np.abs(Y - 6) < 0.8), EM)
    m.fill((np.abs(Y + 25) < 2.0) & (np.abs(X) < 5) & (Z > 3) & (Z < 15), IR)
    m.fill((np.abs(Y + 25) < 2.4) & (np.abs(X) < 3) & (Z > 9) & (Z < 13), LA if free else WA)
    return rub(m, (RE,), WO, 6, 0.55)


def lever(thrown):
    """Three levers on a plate, and a seat somebody has sat in for years."""
    m = Model(24, 40, 44)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 1.4), (9, 17, 1.4), 1.0) < 0, IR2)
    m.fill(rr((X + 4, Y, Z - 11), (3.4, 14, 10), 1.6) < 0, RE)
    m.fill(rr((X + 4, Y, Z - 21), (4.2, 14.8, 1.4), 0.8) < 0, IR)
    m.fill((np.abs(X - 0.2) < 0.9) & (np.abs(Y) < 11) & (Z > 6) & (Z < 16), CM)
    m.fill((np.abs(X - 0.6) < 0.9) & (np.abs(np.hypot(Y + 5, Z - 11) - 3.4) < 0.6), DA)
    m.fill((np.abs(X - 0.6) < 0.9) & (np.abs(np.hypot(Y - 5, Z - 11) - 3.4) < 0.6), DA)
    for i, y in enumerate((-9, 0, 9)):
        k = -7.0 if (thrown and i == 1) else 5.0 - i
        m.bar((-4, y, 21), (-4 + k, y, 33), 1.0, ST)
        m.dot(-4 + k * 1.05, y, 34, (HZ, WA, HZ)[i], 2.2)
    m.bar((-6, -15, 20), (-6, -15, 41), 1.0, IR)
    m.fill((np.hypot(X + 6, Y + 15) < 2.6) & (Z > 38) & (Z < 43), LA if thrown else WA)
    m.fill(rr((X - 7, Y - 2, Z - 6), (3.4, 4.4, 1.6), 1.0) < 0, HI)
    m.bar((7, 2, 0), (7, 2, 5), 1.2, IR)
    return rub(m, (RE,), WO, 9, 0.55)


def helm():
    """A rail you walk round rather than a wheel you turn: grown, not made, and
    worn through to the bright in one place."""
    m = Model(34, 34, 26)
    X, Y, Z = m._grid()
    r, t = np.hypot(X, Y), np.arctan2(Y, X)
    grown, dark, lit = "ke_tank2", "ke_tank", "ke_water"
    m.fill((r < 7 - Z * 0.35) & (Z < 9), dark)
    m.bar((0, 0, 6), (0, 0, 15), 2.2, grown, 1.6)
    for i in range(3):
        a = i * 2 * np.pi / 3 + 0.5
        m.bar((0, 0, 12), (7 * np.cos(a), 7 * np.sin(a), 11), 1.3, grown)
        m.bar((7 * np.cos(a), 7 * np.sin(a), 11), (12.5 * np.cos(a), 12.5 * np.sin(a), 16), 1.3, grown)
    rail = (np.abs(r - 13) < 2.0) & (np.abs(Z - 17) < 1.8)
    m.fill(rail, dark)
    m.fill(rail & (Z > 18), grown)
    m.fill((np.abs(r - 13) < 0.5) & (np.abs(Z - 19) < 0.6) & (np.abs(t - np.pi / 2) > 0.6), lit)
    for i in range(4):                                                    # four fingers and a thumb, facing you
        f = np.abs(t - np.pi / 2 + (i - 1.5) * 0.17) < 0.055
        m.fill(f & (r > 11.4) & (np.abs(Z - 18.4) < 1.6), 0)
        m.fill(f & (r > 11.0) & (r < 13.8) & (np.abs(Z - 17.2) < 0.5), CM)
    th = np.abs(t - np.pi / 2 + 0.52) < 0.07
    m.fill(th & (r < 13.4) & (np.abs(Z - 18.4) < 1.6), 0)
    m.fill(th & (r > 11) & (r < 13.4) & (np.abs(Z - 17.2) < 0.5), CM)
    m.dot(0, 0, 15.5, lit, 2.2)
    return m


COATS = ((RE, RE2), ("ke_tank", "ke_tank2"), (HZ, BR2))


def box(k):
    """Corrugated, dented, somebody's number on the side; long in x."""
    m = Model(46, 22, 23)
    X, Y, Z = m._grid()
    a, b = COATS[k]
    on = rr((X, Y, Z - 10.5), (21, 9, 10), 0.6) < 0
    m.fill(on, a)
    m.fill(on & (np.abs(X % 3 - 1.5) > 0.9) & ((np.abs(Y) > 8.2) | (Z > 19.6)), b)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.fill((np.abs(X - 20.4 * sx) < 1.3) & (np.abs(Y - 8.6 * sy) < 1.3) & (Z < 21.4) & (Z > 0), IR2)
    for z in (1.0, 20.4):
        m.fill((rr((X, Y), (21.6, 9.6), 0.8) < 0) & (rr((X, Y), (20.0, 8.0), 0.8) > 0) & (np.abs(Z - z) < 1.0), IR2)
    m.fill((np.abs(np.abs(Y) - 9.2) < 0.9) & (np.abs(X + 6) < 6) & (np.abs(Z - 11) < 3.4), CM)
    m.fill((np.abs(np.abs(Y) - 9.6) < 0.9) & (np.abs((X + 40) % 4 - 2) < 0.8) & (np.abs(X + 6) < 5) & (np.abs(Z - 11) < 2.0), DA)
    m.fill((X > 20.6) & (X < 22) & (np.abs(np.abs(Y) - 3) < 0.6) & (Z > 2) & (Z < 19), ST)
    return rub(m, (a,), WO, 3 + k, 0.5)


def stack():
    m = Model(17, 17, 44)
    X, Y, Z = m._grid()
    for i, (a, b) in enumerate((COATS[1], COATS[0])):
        z = Z - i * 21 - (0.4 if i else 0)
        on = (np.abs(X - 0.4 * i) < 8.2) & (np.abs(Y) < 8.0) & (z > 0) & (z < 20.6)
        m.fill(on, a)
        m.fill(on & (np.abs((X + 30) % 3 - 1.5) > 0.9), b)
        m.fill(on & ((z < 1.6) | (z > 19)), IR2)
        m.fill(on & (np.abs(np.abs(X) - 7.6) < 0.8), IR2)
        m.fill(on & (np.abs(np.abs(X) - 2.6) < 0.6) & (np.abs(Y) > 7), ST)
        m.fill(on & (np.abs(Z % 21 - 10) < 1.4) & (np.abs(X) < 4) & (np.abs(Y) > 7), CM if i else HZ)
    return rub(m, (RE,), WO, 14, 0.5)


PIECES = {"lane_spire_rust": hulks, "hands_lash": lash, "hands_lash_cut": lambda: lash(True), "hands_winch_0": lambda: winch(0), "hands_winch_1": lambda: winch(1),
          "hands_lever_0": lambda: lever(0), "hands_lever_1": lambda: lever(1), "hands_helm": helm, "hands_stack": stack,
          "hands_box_0": lambda: box(0), "hands_box_1": lambda: box(1), "hands_box_2": lambda: box(2)}

if __name__ == "__main__":
    main(PIECES, "vx_", "kell")
