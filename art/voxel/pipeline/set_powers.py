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
        "oni": (1.55, "corv_navy2", "dark", "gold", "umbra_black", "dark"),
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


# ----------------------------------------------------------------- Kestrel


def kestrel_body():
    """A hawk without its wings: beak along +x, tail along -x."""
    m, x, y, z = light(58, 24, 22, (-6, 0, 0))
    a = np.abs(y)
    r = np.interp(x, (-16, -8, 2, 9, 13), (1.6, 4.4, 5.4, 4.2, 2.6))
    body = (x > -16) & (x < 13) & ((a / r) ** 2 + ((z + 0.5) / (r * 0.95)) ** 2 < 1)
    head = np.sqrt((x - 14) ** 2 + y ** 2 + (z - 2.2) ** 2) < 4.3
    beak, _ = horn(x, y, z, [(16, 0, 2.4), (20, 0, 1.6), (21, 0, -1.6)], 2.0, 0.5)
    u = np.clip((-x - 13) / 20.0, 0, 1)
    tail = (x < -13) & (x > -33 + 0.035 * y ** 2) & (a < 2.2 + 8.4 * u) & (np.abs(z - 0.6 + 0.02 * y ** 2) < 0.9)
    legs = np.zeros(x.shape, bool)
    toes = legs.copy()
    for s in (-1, 1):
        on, _ = horn(x, y, z, [(-3, s * 2.6, -4), (-1, s * 3.2, -8)], 1.3, 0.9)
        legs |= on
        for q in (-1.6, 0, 1.6):
            on, _ = horn(x, y, z, [(-1, s * 3.2, -8), (3, s * 3.2 + q, -8.4), (4.2, s * 3.2 + q * 1.3, -10)], 0.9, 0.4)
            toes |= on
    solid = body | head
    skin = shell(solid, 1)
    m.fill(solid, FAINT)
    m.fill(skin, WEB)
    m.fill(skin & ((np.floor(x) + np.floor(a * 0.7)) % 4 == 0) & (x < 9), LINE)      # breast feathers
    m.fill(skin & (a < 0.6) & (z > 0), EDGE)
    m.fill(tail, WEB)
    m.fill(tail & (np.abs((a / (2.2 + 8.4 * u) * 3) % 1 - 0.5) > 0.4), LINE)
    m.fill(tail & (np.abs(x + 27) < 1.2), EDGE)
    m.fill(tail & (x < -31.4 + 0.035 * y ** 2), EDGE)
    m.fill(legs, LINE)
    m.fill(toes, HOT)
    m.fill(beak, HOT)
    m.fill(skin & head & (np.hypot(x - 15.6, z - 3.4) < 1.0), HOT)
    m.fill(skin & head & (np.abs(z - 4.8) < 0.6) & (x > 12) & (a > 1.2), EDGE)       # a hard brow
    return m


def kestrel_wing():
    """Its left wing, spread along +y from the hinge at y 0."""
    m, x, y, z = light(38, 50, 8, (-3, 25, 0))
    lead = np.interp(y, (0, 8, 19, 34, 48), (6.5, 8.5, 13.5, 8.0, -7.0))
    trail = np.interp(y, (0, 10, 22, 34, 48), (-10.5, -13.5, -13.0, -16.5, -15.0))
    n = np.where(y < 22, y / 3.6, 6.1 + (y - 22) / 4.6 + (lead - x) * 0.025)
    f = n % 1                                                                    # which feather, and where in it
    trail = trail + np.where(y < 22, 2.2, 3.0 + (y - 22) * 0.22) * (np.abs(f - 0.5) * 2) ** 2
    mid = 1.6 * np.sin(np.clip(y / 48, 0, 1) * np.pi) - 0.4
    on = (y > 0) & (y < 48) & (x < lead) & (x > trail) & (np.abs(z - mid) < 0.8 + 0.7 * (x > lead - 4))
    m.fill(on, FAINT)
    arm = on & (x > lead - 3.6)
    cov = on & (x > lead - 9 + np.abs(f - 0.5) * 2)
    m.fill(on & (np.floor(x) % 3 == 0), WEB)
    m.fill(cov, WEB)
    m.fill(on & (np.abs(f - 0.5) > 0.4) & ~cov, LINE)
    m.fill(cov & (x < lead - 8 + np.abs(f - 0.5) * 2), LINE)
    m.fill(on & (x < trail + 1.6), EDGE)
    m.fill(arm, LINE)
    m.fill(on & (x > lead - 1.6), EDGE)
    m.fill(on & (x > lead - 1.6) & (np.abs(y - 19) < 3), HOT)
    m.fill(on & (x < trail + 1.2) & (y > 30), HOT)
    return m


def kestrel_mark():
    """Round the feet of whoever the hawk has seen: three talons, closing."""
    m, x, y, z = light(50, 50, 2)
    r, a = np.hypot(x, y), np.degrees(np.arctan2(y, x)) % 120
    on = np.abs(z) < 0.5
    m.fill(on & (np.abs(r - 18) < 0.6) & (a > 20) & (a < 100), LINE)
    wide = np.interp(r, (11, 23), (0, 11))
    hook = on & (r > 11) & (r < 23.5) & (np.abs(a - 60 + (r - 11) * 1.6) < wide)
    m.fill(hook, EDGE)
    m.fill(hook & (r < 15), HOT)
    return m


# ---------------------------------------------------------------- Revenant


def revenant_hook():
    """A grapnel, point along +x."""
    m, x, y, z = light(44, 34, 34, (0, 0, 0))
    r = np.hypot(y, z)
    shaft = (x > -18) & (x < 14) & (r < 1.9)
    tip = (x >= 12) & (x < 21) & (r < (21 - x) * 0.42)
    eye = (np.abs(np.hypot(x + 18, z) - 2.6) < 1.1) & (np.abs(y) < 1.1)
    m.fill(shaft, WEB)
    m.fill(shaft & (np.floor((x + np.degrees(np.arctan2(z, y)) / 60) * 0.5) % 3 == 0), LINE)
    m.fill(eye, EDGE)
    m.fill(tip, EDGE)
    m.fill(tip & (x > 16), HOT)
    for k in range(3):
        a = np.pi / 2 + k * 2 * np.pi / 3
        c, s = np.cos(a), np.sin(a)
        on, u = horn(x, y, z, curve((11, 0, 0), (13, c * 19, s * 19), (-9, c * 14.5, s * 14.5)), 2.3, 0.5)
        m.fill(on, WEB)
        m.fill(shell(on), LINE)
        m.fill(on & (u > 0.55), EDGE)
        m.fill(on & (u > 0.85), HOT)
    m.fill((np.abs(x - 10) < 1.6) & (r < 3.4), EDGE)
    return m


def revenant_link():
    m, x, y, z = light(16, 10, 4)
    d = np.hypot(np.maximum(np.abs(x) - 3.4, 0), y)
    on = (np.abs(d - 3.0) < 1.0) & (np.abs(z) < 1.1)
    m.fill(on, LINE)
    m.fill(on & (d > 3.1), EDGE)
    return m


def revenant_skull():
    """The one that gets up again: a hooded skull, looking along +x."""
    m, x, y, z = light(44, 44, 56)
    a = np.abs(y)
    dome = ((x + 1) / 12) ** 2 + (y / 11) ** 2 + ((z - 7) / 11.5) ** 2 < 1
    jaw = (np.abs(x - 3) < 7 - (a / 4.5) ** 2) & (a < np.interp(z, (-14, -4), (4.6, 7.4))) & (z > -14) & (z <= 1)
    face = dome | jaw
    skin = shell(face)
    m.fill(face, FAINT)
    m.fill(skin & (np.floor(z) % 3 == 0), WEB)
    eye = np.hypot((a - 4.9) / 1.2, z - 3.0 + (a - 4.9) * 0.25)                  # deep eyes, turned down at the ends
    m.fill(skin & (x > 1) & (eye < 4.4), EDGE)
    m.fill(face & (x > 1) & (eye < 3.2), 0)
    m.fill(face & (np.abs(x - 3) < 1.6) & (eye < 1.5), HOT)
    m.fill(skin & (x > 4) & (a < 1.7) & (np.abs(z + 1.6) < 1.8 - a * 0.7), HOT)
    teeth = skin & (x > 4) & (z < -4.4) & (z > -11.6) & (a < 5.6)
    m.fill(teeth, LINE)
    m.fill(teeth & (np.floor(y + 50.5) % 3 != 0) & (np.abs(z + 8) > 0.6), EDGE)
    hr = np.interp(z, (-26, -10, 8, 22), (19, 16.5, 16.5, 5))                     # the hood, open at the front
    h = np.sqrt((x + 3) ** 2 + y ** 2)
    hood = (np.abs(h - hr) < 0.9) & (x < 2 + (z - 4) * 0.12) & (z > -26 + 5 * np.abs(np.sin(np.arctan2(y, x + 3) * 6))) & (z < 22)
    m.fill(hood, WEB)
    m.fill(hood & (np.floor(np.degrees(np.arctan2(y, x + 3)) / 9) % 3 == 0), LINE)
    m.fill(hood & (x > 0.4 + (z - 4) * 0.12), EDGE)
    m.fill(hood & (z < -24.4 + 5 * np.abs(np.sin(np.arctan2(y, x + 3) * 6))), EDGE)
    return m


# --------------------------------------------------------------------- Oni


def oni_claw():
    """Three burning blades off the back of a right hand, along +x."""
    m, x, y, z = light(52, 28, 22, (12, 0, 0))
    for k in range(3):
        s = (k - 1) * 6.0
        far = (33, 37, 32)[k]
        on, u = horn(x, y, z, curve((-6, s * 0.7, 2), (16, s * 1.25, 9), (far, s * 1.05, -6)), 2.5, 0.4)
        sk = shell(on)
        m.fill(on, WEB)
        m.fill(sk & (np.floor(u * 16) % 2 == 0), LINE)
        under = on & (z < np.interp(u, np.linspace(0, 1, 5), (2, 4.6, 4.4, 0.8, -6)) - 0.3)
        m.fill(under | (on & (u > 0.72)), EDGE)
        m.fill(on & (u > 0.86), HOT)
        m.fill(under & (np.floor(u * 20) % 3 == 0), HOT)
    bar = (np.abs(x + 5) < 2.4) & (np.abs(y) < 7.4) & (np.abs(z - 2) < 2.2)
    m.fill(bar, WEB)
    m.fill(shell(bar) & (np.abs(y) > 6), EDGE)
    return m


def oni_mask():
    """A demon's face, looking along +x."""
    m, x, y, z = light(40, 60, 60, (0, 0, 6))
    a = np.abs(y)
    wide = np.interp(z, (-16, -8, 2, 12, 17), (6, 11, 13.5, 12, 6))
    deep = 9.5 * np.sqrt(np.clip(1 - (a / wide) ** 2, 0, 1)) + 2.5 * np.exp(-((a / 3.5) ** 2) - ((z + 1) / 4.5) ** 2)
    face = (a < wide) & (z > -16) & (z < 17) & (x < deep) & (x > deep - 2.6)
    m.fill(face, FAINT)
    m.fill(face & (np.floor(z) % 3 == 0), WEB)
    front = face & (x > deep - 1.3)
    m.fill(front & (a > wide - 1.4), EDGE)
    tilt = z - 5.2 - (a - 5.5) * 0.45
    m.fill(front & (np.abs(tilt) < 1.9) & (np.abs(a - 6) < 3.6), HOT)                # slanted eyes
    m.fill(front & (np.abs(tilt - 3.6) < 1.0) & (a > 1.2) & (a < 11.4), EDGE)       # under heavy brows
    m.fill(front & (np.abs(z - 13 + a * 0.5) < 0.7) & (a < 6), LINE)
    m.fill(front & (np.abs(np.hypot(a - 2.2, z + 1.6) - 1.2) < 0.6), EDGE)
    grin = np.abs(z + 8.6 - (a / 8.6) ** 2 * 3.2)
    m.fill(front & (grin < 3.4) & (a < 8.8), LINE)
    m.fill(front & (grin < 2.4) & (a < 8.2) & (np.floor(y + 60.5) % 3 != 0), EDGE)
    for s in (-1, 1):
        for q, zz, to in ((6.4, -9.5, -1.0), (3.4, -6.4, -13.5)):                     # tusks up, fangs down
            on, _ = horn(x, y, z, [(8, s * q, zz), (12.5, s * q * 1.08, (zz + to) / 2), (12, s * q * 1.1, to)], 1.6, 0.4)
            m.fill(on, HOT)
        on, u = horn(x, y, z, curve((3, s * 8, 14), (6, s * 25, 17), (7, s * 17, 34)), 3.2, 0.5)
        m.fill(on, WEB)
        m.fill(shell(on) & (np.floor(u * 18) % 2 == 0), LINE)
        m.fill(on & (u > 0.7), EDGE)
        m.fill(on & (u > 0.87), HOT)
    return m


def oni_slash():
    """What a swipe leaves in the air, round your middle."""
    m, x, y, z = light(90, 90, 2)
    r, a = np.hypot(x, y), np.degrees(np.arctan2(y, x))
    on = np.abs(z) < 0.5
    u = (a + 62) / 124
    for k in range(3):
        mid = 25 + 7.5 * k
        w = 2.5 * np.sin(np.clip(u, 0, 1) ** 1.6 * np.pi)
        got = on & (u > 0) & (u < 1) & (np.abs(r - mid) < w)
        m.fill(got, WEB)
        m.fill(got & (r > mid - w * 0.3), LINE)
        m.fill(got & (r > mid + w * 0.2), EDGE)
        m.fill(got & (np.abs(r - mid - w * 0.5) < 0.6) & (u > 0.35), HOT)
    return m


# ------------------------------------------------------------------- Talon


def talon_spear():
    """A barbed hunting spear, point along +x."""
    m, x, y, z = light(92, 18, 12, (0, 0, 0))
    r, a = np.hypot(y, z), np.abs(y)
    shaft = (x > -40) & (x < 22) & (r < 1.7)
    m.fill(shaft, WEB)
    m.fill(shaft & (np.floor((x + np.degrees(np.arctan2(z, y)) / 45) * 0.5) % 4 == 0), LINE)
    for c in (-16, 2, 20):
        m.fill((np.abs(x - c) < 1.8) & (r < 2.5), EDGE)
    wide = np.interp(x, (15, 21, 27, 45), (1.0, 8.4, 6.4, 0.2))
    head = (x > 15) & (x < 45) & (a < wide) & (np.abs(z) < 1.7 * (1 - a / 8.0))
    m.fill(head, LINE)
    m.fill(head & (a > wide - 1.8), EDGE)
    m.fill(head & (a < 0.6), EDGE)
    m.fill(head & (x > 37), HOT)
    for s in (-1, 1):
        for c, far in ((19, 7.6), (11, 5.4)):                                     # barbs, swept back
            on, _ = horn(x, y, z, [(c + 3, s * 1.4, 0), (c - 1, s * far * 0.7, 0), (c - 7, s * far, 0)], 1.5, 0.4)
            m.fill(on, EDGE)
            m.fill(on & (a > far * 0.75), HOT)
        fin = (x > -44) & (x < -28) & (y * s > 1) & (a < np.interp(x, (-44, -39, -28), (6.5, 5.6, 1.2))) & (np.abs(z) < 0.8)
        m.fill(fin, WEB)
        m.fill(fin & (np.floor(x - a * 0.8) % 3 == 0), LINE)
        m.fill(fin & (a > np.interp(x, (-44, -39, -28), (6.5, 5.6, 1.2)) - 1.2), EDGE)
    return m


# ----------------------------------------------------------- Hive carapace


def carapace_bug(k):
    """A biter, jaws along +x; k: which feet are forward."""
    m, x, y, z = light(30, 28, 16, (0, 0, 0))
    a = np.abs(y)
    back = ((x + 4) / 8.5) ** 2 + (y / 6.2) ** 2 + ((z - 1.5) / 5.0) ** 2 < 1
    head = ((x - 6) / 4.2) ** 2 + (y / 4.0) ** 2 + ((z - 0.4) / 3.2) ** 2 < 1
    for s in (-1, 1):
        for i in range(3):
            fwd = (2.4 if (i + k + (s > 0)) % 2 else -2.0)
            x0 = 3 - i * 5.0
            on, u = horn(x, y, z, [(x0, s * 4, 0), (x0 + fwd * 0.5, s * 9.5, 4.0), (x0 + fwd - i * 1.0 + 1, s * 12.6, -6.5)], 1.15, 0.5)
            m.fill(on, LINE)
            m.fill(on & (u > 0.75), EDGE)
        jaw, u = horn(x, y, z, curve((8, s * 2.4, -0.5), (13, s * 6, -0.5), (14.4, s * 0.8, -1)), 1.3, 0.4)
        m.fill(jaw, HOT)
    m.fill(back, FAINT)
    skin = shell(back)
    m.fill(skin, WEB)
    m.fill(skin & (np.floor(x) % 4 == 0) & (z > 0), LINE)
    m.fill(skin & (a < 0.6) & (z > 0), EDGE)
    m.fill(skin & (z > 3) & (np.hypot(x + 5, a - 2.8) < 1.3), HOT)                  # lights on its shell
    m.fill(head, WEB)
    m.fill(shell(head) & (np.hypot(x - 7.5, a - 2.4) < 1.4) & (z > 0), HOT)
    return m


# -------------------------------------------------------------- Great worm


def greatworm_seg():
    """A joint of its back: rings of shell and a spine, +x the way it goes."""
    m, x, y, z = light(22, 36, 38, (0, 0, 3))
    out = np.interp(x, (-10, -3, 8), (15.5, 14.6, 11.6))
    r = np.hypot(y, z * 1.1)
    a = np.degrees(np.arctan2(z, y))
    on = (x > -10) & (x < 8) & (r < out) & (r > out - 2.2) & (z > -13)
    m.fill(on, FAINT)
    m.fill(on & (np.floor(x) % 3 == 0), WEB)
    m.fill(on & (np.abs((a + 180) % 30 - 15) < 1.8), LINE)
    m.fill(on & (x < -8.6), EDGE)
    for s in (-1, 0, 1):
        q = np.radians(90 + s * 38)
        c, d = np.cos(q), np.sin(q)
        sp, u = horn(x, y, z, [(2, c * 11, d * 10), (-4, c * 17, d * 15.5), (-9.5, c * 20.5, d * (20 if s == 0 else 17))], 2.3, 0.4)
        m.fill(sp, LINE)
        m.fill(sp & (u > 0.5), EDGE)
        m.fill(sp & (u > 0.8), HOT)
    return m


def greatworm_maw():
    """Its head straight up out of the floor, mouth open."""
    m, x, y, z = light(56, 56, 54, (0, 0, 27))
    x, y, z = x / 0.74, y / 0.74, z / 0.74                                       # drawn small, shown big: a sheet has its limits
    r, a = np.hypot(x, y), np.arctan2(y, x)
    out = np.interp(z, (0, 30, 48, 56), (17, 18.5, 24, 25.5))
    wall = (r < out) & (r > out - 2.4) & (z < 56)
    ringed = z % 9
    m.fill(wall, FAINT)
    m.fill(wall & (np.floor(z) % 3 == 0), WEB)
    m.fill(wall & (ringed < 1.2), EDGE)
    m.fill(wall & (np.abs(((np.degrees(a) + (np.floor(z / 9) % 2) * 12) % 24) - 12) < 1.6), LINE)
    m.fill(wall & (z > 54), HOT)
    for k in range(12):
        q = 2 * np.pi * k / 12
        c, s = np.cos(q), np.sin(q)
        big = k % 2 == 0
        far, top = (34, 69) if big else (29, 63)
        on, u = horn(x, y, z, curve((c * 24, s * 24, 52), (c * far * 1.06, s * far * 1.06, 58), (c * (far - 8), s * (far - 8), top)), 3.0 if big else 2.2, 0.4)
        m.fill(on, LINE)
        m.fill(on & (u > 0.4), EDGE)
        m.fill(on & (u > 0.7), HOT)
        on, u = horn(x, y, z, [(c * 21, s * 21, 44), (c * 13, s * 13, 49)], 1.8, 0.4)     # a second ring inside
        m.fill(on, EDGE)
    return m


# ------------------------------------------------------------------- parts

arc_pairs.ARMS.update(ARMS)
PARTS = {"ring": ring}
for _k in ARMS:
    PARTS[_k + "_arm"] = lambda key=_k: arc_pairs.upper(key)
    PARTS[_k + "_fore"] = lambda key=_k: arc_pairs.fore(key)
for _n in ("colossus_fist", "colossus_crack", "bull_head", "bull_print", "kestrel_body", "kestrel_wing", "kestrel_mark",
           "revenant_hook", "revenant_link", "revenant_skull", "oni_claw", "oni_mask", "oni_slash", "talon_spear", "greatworm_seg", "greatworm_maw"):
    PARTS[_n] = globals()[_n]
for _k in range(2):
    PARTS["carapace_bug_%d" % _k] = lambda k=_k: carapace_bug(k)

if __name__ == "__main__":
    main(PARTS, "vx_pw_", None)
