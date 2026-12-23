"""What the powers of the other Relic sets are drawn with
(godot/src/onfoot/powers.gd and powers/): light, in the same hologram style as
the energy blades, and your arms for the poses no sleeve model has.

    <set>_arm, _fore      your arms
    <set>_<part>          the light of its power
    ring                  a ring on the floor, 44 fine voxels in radius

    python3 art/voxel/pipeline/set_powers.py [part ...]

Measures and paints are arc_pairs.py's: fine voxels, light at half that size,
painted EDGE to FAINT for how solid it is; the game gives it its colour. It
uses the shared colours only, so it needs no palette book.
"""
import arc_pairs
from arc_pairs import EDGE, FAINT, HOT, LINE, WEB, cells, main, np

# sleeve radius, sleeve, joint, trim, plate, hand
ARMS = {"colossus": (1.6, "opt_iron", "dark", "opt_yellow", "opt_iron2", "dark"),
        "bull": (1.55, "wood_warm2", "dark", "brass", "gunmetal2", "dark"),
        }


def light(l, w, h, at=(0, 0, 0)):
    m, x, y, z = cells(l, w, h, at, True)
    return (m,) + tuple(np.broadcast_arrays(x, y, z))


def shell(on, n=1):
    """The skin of a solid shape."""
    keep = on.copy()
    for ax in range(3):
        for s in (-1, 1):
            keep &= np.roll(on, s * n, axis=ax)
    return on & ~keep


def horn(x, y, z, pts, r0, r1):
    """A bent, tapering bar through points: where it is, and how far along."""
    on, along = np.zeros(x.shape, bool), np.zeros(x.shape)
    n = len(pts) - 1
    for i in range(n):
        a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
        d = b - a
        u = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / (d @ d), 0, 1)
        r = np.sqrt((x - a[0] - d[0] * u) ** 2 + (y - a[1] - d[1] * u) ** 2 + (z - a[2] - d[2] * u) ** 2)
        k = (i + u) / n
        new = (r < r0 + (r1 - r0) * k) & ~on
        along[new] = k[new]
        on |= new
    return on, along


def curve(a, b, c, n=9):
    """Points along a bend from a to c, pulled towards b."""
    a, b, c = (np.array(q, float) for q in (a, b, c))
    return [tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c) for t in np.linspace(0, 1, n)]


def ring():
    m, x, y, z = light(90, 90, 2)
    r, a = np.hypot(x, y), np.degrees(np.arctan2(y, x)) % 360
    on = np.abs(z) < 0.5
    m.fill(on & (r > 30) & (r < 43), FAINT)
    m.fill(on & (r > 36) & (r < 43) & (np.floor(r) % 2 == 0), WEB)
    m.fill(on & (np.abs(r - 36) < 0.5) & (a % 12 > 4), LINE)
    m.fill(on & (r > 40.6) & (r < 43), EDGE)
    m.fill(on & (r > 41.8) & (r < 43) & (a % 30 > 6), HOT)
    return m


# ---------------------------------------------------------------- Colossus


def colossus_fist():
    """A closed right fist, knuckles along +x, the back of the hand up."""
    m, x, y, z = light(26, 22, 24, (0, 0, 0))

    def box(cx, cy, cz, hx, hy, hz, p=4.0):
        return (np.abs((x - cx) / hx) ** p + np.abs((y - cy) / hy) ** p + np.abs((z - cz) / hz) ** p) < 1

    palm = box(-2, 0, 0.5, 6.5, 7.6, 7.0)
    fingers = np.zeros(x.shape, bool)
    for k in range(4):
        cy = -5.7 + 3.8 * k
        long = (0.0, 0.8, 0.6, -0.4)[k]
        fingers |= box(4.5 + long, cy, 0.6, 4.8, 1.75, 6.6)
    thumb = box(6.2, -4.0, -4.6, 3.4, 5.4, 2.6)
    cuff = (np.hypot(y, z) < 7.8) & (np.hypot(y, z) > 5.6) & (np.abs(x + 9.8) < 1.6)
    body = palm | fingers | thumb
    skin = shell(body, 1)
    m.fill(body, FAINT)
    m.fill(skin & (np.floor(z) % 4 == 0), WEB)
    m.fill(skin & palm & ~fingers & (np.abs(np.abs(y) - 4.6) < 0.4), LINE)
    gap = np.abs(((y + 5.7 + 1.9) % 3.8) - 1.9)
    m.fill(fingers & skin & (np.abs(gap - 1.4) < 0.4), LINE)                    # each finger drawn round
    m.fill(fingers & skin & (np.abs(z - 1.6) < 0.4) & (x > 6), LINE)
    m.fill(fingers & skin & (z > 5.2) & (x > 6.6), EDGE)                        # the knuckles
    m.fill(fingers & skin & (z > 5.8) & (x > 5.0) & (gap < 0.9), HOT)
    m.fill(thumb & skin & (x > 6) & ((np.abs(z + 2.8) < 0.5) | (y > -0.2)), EDGE)
    plate = box(-2.5, 0, 7.0, 4.2, 5.0, 1.7)                                    # and a plate on the back of it
    m.fill(plate, WEB)
    m.fill(shell(plate) & (np.maximum(np.abs(x + 2.5) / 4.2, np.abs(y) / 5.0) > 0.86), EDGE)
    m.fill(plate & (np.abs(np.abs(x + 2.5) + np.abs(y) - 2.2) < 0.5), HOT)
    m.fill(cuff, WEB)
    m.fill(cuff & (np.abs(x + 9.8) > 0.9), EDGE)
    return m


def colossus_crack():
    """What a slam leaves in the floor."""
    m, x, y, z = light(90, 90, 2)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    on = np.abs(z) < 0.5
    rng = np.random.RandomState(4)
    got = np.zeros(x.shape, bool)
    hot = got.copy()
    for k in range(9):
        a0 = k * 2 * np.pi / 9 + rng.uniform(-0.2, 0.2)
        far = rng.uniform(26, 43)
        p, q = np.zeros(2), a0
        while np.hypot(*p) < far:
            q = a0 + rng.uniform(-0.7, 0.7)
            to = p + np.array([np.cos(q), np.sin(q)]) * rng.uniform(4, 8)
            d = to - p
            u = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1]) / (d @ d), 0, 1)
            away = np.hypot(x - p[0] - d[0] * u, y - p[1] - d[1] * u)
            wide = 1.5 * (1 - np.hypot(*p) / 50.0)
            got |= away < wide
            hot |= away < wide * 0.45
            p = to
    m.fill(on & (r < 11), FAINT)
    m.fill(on & (np.abs(r - 10.5) < 0.5) & (np.sin(a * 7) > -0.4), LINE)
    m.fill(on & got, LINE)
    m.fill(on & hot, EDGE)
    m.fill(on & hot & (r < 14), HOT)
    return m


# ---------------------------------------------------------------- Minotaur


def bull_head():
    """A bull's skull with its head down: x the way it charges."""
    m, x, y, z = light(52, 66, 30, (8, 0, 0))
    a = np.abs(y)
    half = np.interp(x, (-12, -6, 2, 9, 13), (4, 8.4, 6.6, 4.4, 3.2))
    top = np.interp(x, (-12, -5, 6, 13), (3, 6.8, 3.6, 0.6))
    low = np.interp(x, (-12, -5, 6, 13), (-2, -5.5, -6, -5))
    skull = (x > -12) & (x < 13) & ((a / half) ** 2.6 + (np.abs(z - (top + low) / 2) / ((top - low) / 2)) ** 2.6 < 1)
    skin = shell(skull, 1)
    m.fill(skull, FAINT)
    m.fill(skin & (np.floor(x) % 4 == 0), WEB)
    m.fill(skin & (np.abs(a - half * 0.55) < 0.45) & (z > 0), LINE)
    m.fill(skin & (a < 0.6) & (z > 0), EDGE)
    brow = (np.abs(x - (0.5 - a * 0.35)) < 1.1) & (a > 1.5) & (a < 7.6) & (z > 2.4) & skin
    m.fill(brow, EDGE)
    m.fill(skin & (np.hypot(x - 2.6 + a * 0.3, a - 4.6) < 1.7) & (z > 0), HOT)     # eyes
    m.fill(skin & (np.hypot(x - 11.5, a - 1.8) < 1.1), HOT)                       # and breath
    for s in (-1, 1):
        ear, _ = horn(x, y, z, [(-6, s * 7, 1), (-9, s * 14, -1)], 1.9, 0.5)
        m.fill(ear, LINE)
        on, k = horn(x, y, z, curve((-5, s * 6, 4.5), (-4, s * 33, 1), (31, s * 17, 9)), 3.5, 0.6)
        sk = shell(on, 1)
        m.fill(on, WEB)
        m.fill(sk & (np.floor(k * 22) % 2 == 0), LINE)
        m.fill(sk & (z > np.interp(k, (0, 1), (6.8, 9.6)) - 0.7), EDGE)
        m.fill(on & (k > 0.8), EDGE)
        m.fill(on & (k > 0.9), HOT)
    return m


def bull_print():
    m, x, y, z = light(12, 10, 2)
    on = (np.abs(z) < 0.5) & (np.hypot(x / 1.25, np.abs(y) - 1.6) < 2.6) & (np.abs(y) > 0.6)
    m.fill(on, EDGE)
    m.fill(on & (x > 0.5), HOT)
    return m


# ------------------------------------------------------------------- parts

arc_pairs.ARMS.update(ARMS)
PARTS = {"ring": ring}
for _k in ARMS:
    PARTS[_k + "_arm"] = lambda key=_k: arc_pairs.upper(key)
    PARTS[_k + "_fore"] = lambda key=_k: arc_pairs.fore(key)
for _n in ("colossus_fist", "colossus_crack", "bull_head", "bull_print"):
    PARTS[_n] = globals()[_n]

if __name__ == "__main__":
    main(PARTS, "vx_pw_", None)
