"""The Sun moth in loose parts (godot/src/galaxy/deep/moth_body.gd puts them
together), and the peaceful sun butterflies built the same way
(godot/src/flight/flutter.gd).

    fore, hind         a wing lying flat, its root at -y, front at +x: the game
                       bends it along its span (art/bent.gd) and mirrors it
    fore_x, hind_x     the same with its eye torn out
    eye_f, eye_h       the light in the eye of a wing, open; dim_f, dim_h: narrowed
    slit               the pupil of any of them, which follows you
    head               looking along +x: fur, fangs, two dead eyes
    lamp               the light in one eye of its head
    chest              with its ruff of fur; ring: a length of its belly; tuft: the end
    horn               a feathered antenna, along y, bent like a wing
    leg, claw          along +x from the joint
    shred_0..2         torn wing, adrift
    scale_0..1         a scale of its wings, alight
    bf_wings, bf_body  a butterfly: both wings as one skin, and what is between them

Style (Angus: the first design, "bit scarier"): dark as soot against the star,
heavy fur, and eyes that are the only thing alight.

    python3 art/voxel/pipeline/giant_moth.py [part ...] [--fast]
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, label

from finer import V, noise3
from giant_leviathan import egg, tube
from giant_ray import Fine

CELL = 0.75
K = 0.70                         # of the size it was designed at (space-boss-two)
MID = 5.0                        # height of a wing's middle in its model
# middle of a wing's model from its root: forward, out. moth_body.gd has the same.
FORE = dict(at=(48.0, 104.0), size=(246.0, 220.0))
HIND = dict(at=(-94.0, 80.0), size=(246.0, 176.0))
# each wing's eye: how far round it (0 its front edge), how far out, its size
EYE = {"fore": (0.42, 0.56, 21.0), "hind": (0.40, 0.60, 18.0)}


def nn(X, Y, sc, seed):
    r = np.random.default_rng(seed)
    a = r.random((int(700 / sc) + 4, int(700 / sc) + 4))
    x, y = (X + 350) / sc, (Y + 350) / sc
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    return (a[i, j] * (1 - f) + a[i + 1, j] * f) * (1 - g) + (a[i, j + 1] * (1 - f) + a[i + 1, j + 1] * f) * g


def shape(kind):
    """Angles of a wing's front and back edge from straight out, and how far it reaches at each k between."""
    if kind == "fore":
        return math.radians(34), math.radians(-24), lambda k: K * np.interp(k, [0, .10, .28, .5, .75, 1], [312, 318, 268, 226, 196, 168]), .06
    return math.radians(6), math.radians(-86), lambda k: K * np.interp(k, [0, .25, .5, .68, .80, .9, 1], [170, 214, 226, 236, 300, 232, 150]), .07


def lay(kind, X, Y):
    """For each place (forward, out from the root): is it wing, how far round and out it is, and so on."""
    a0, a1, L, sc = shape(kind)
    n1 = nn(X, Y, 18, 1)
    r = np.hypot(X, Y) + 1e-6
    t = (np.arctan2(X, np.maximum(Y, -r)) - a0) / (a1 - a0)
    k = np.clip(t, 0, 1)
    edge = L(k) * (1 + sc * np.abs(np.sin(k * math.pi * 7 + .3)) - sc + .05 * (n1 - .5) * 2)
    q = r / edge
    on = (t > 0) & (t < 1) & (q < 1) & (Y > -3)
    for nt, w, dp in ((.52, .035, .24), (.83, .03, .15)) if kind == "fore" else ((.33, .045, .24), (.58, .03, .17)):          # old tears
        on &= ~((np.abs(k - nt) < w * (q - (1 - dp)) / dp) & (q > 1 - dp))
    return on, k, q, r, edge, abs(a1 - a0), t


def eye_at(kind):
    a0, a1, L, _ = shape(kind)
    k, q, _ = EYE[kind]
    a, r = a0 + (a1 - a0) * k, float(L(np.array(k))) * q
    return r * math.sin(a), r * math.cos(a), a


def almond(kind, X, Y):
    """How far out of a wing's eye a place is: 1 at its rim. Longer than wide, drawn out to a corner, tipped towards the head."""
    ex, ey, a = eye_at(kind)
    b = a + (0.55 if kind == "fore" else 0.35)
    dx, dy = X - ex, Y - ey
    u, v = dx * math.sin(b) + dy * math.cos(b), dx * math.cos(b) - dy * math.sin(b)
    er = EYE[kind][2]
    long = np.abs(u) / (er * 1.36)
    return np.hypot(long, np.abs(v) / (er * 0.94 * np.clip(1.06 - 0.42 * long ** 2, 0.3, 2))), u / er, v / er


def wing(kind, torn=False):
    c = FORE if kind == "fore" else HIND
    m = Fine(c["size"][0], c["size"][1], 11.0, CELL)
    GX, GY, Z = m._grid()
    X, Y = np.broadcast_arrays(GX[:, :, 0] + c["at"][0], GY[:, :, 0] + c["at"][1])
    M = V.M
    on, k, q, r, edge, wide, t = lay(kind, X, Y)
    n1, n2, n3 = nn(X, Y, 18, 1), nn(X, Y, 6, 2), nn(X, Y, 42, 3)
    vein = np.abs(((k * 7 + .5) % 1) - .5) * edge * wide * q / 7
    fine = np.abs(((k * 28 + .5) % 1) - .5)
    tone = np.full(X.shape, M["sm_a"], np.uint16)
    tone[(n3 + .25 * n2) > .70] = M["sm_c"]
    tone[(n3 + .25 * n2) < .40] = M["sm_b"]
    tone[(fine < .10) & (n2 > .42)] = M["sm_b"]                     # rows of scales
    tone[q > .82] = M["sm_b"]
    w = q + .05 * np.sin(k * 21) + .05 * (n1 - .5)
    tone[(w > .27) & (w < .295)] = M["sm_band"]
    tone[(w > .55) & (w < .635) & (n2 > .22)] = M["sm_band"]
    tone[((w > .515) & (w < .54)) | ((w > .652) & (w < .667))] = M["sm_band2"]
    zig = q + .035 * np.abs(((k * 14) % 1) - .5) * 4
    tone[(zig > .875) & (zig < .905)] = M["sm_band"]
    tone[(vein < 1.05) & (q > .12)] = M["sm_vein"]
    rim = (q > .955) & (q < .99)
    tone[rim] = M["sm_dim"]
    tone[rim & (np.abs(((k * 14) % 1) - .5) < .26)] = M["sm_glow"]
    tone[q >= .99] = M["sm_vein"]
    e, eu, ev = almond(kind, X, Y)
    e = e + .06 * (n2 - .5)
    for lim, mat in ((1.95, "sm_vein"), (1.72, "sm_b"), (1.50, "sm_vein"), (1.36, "sm_bone"), (1.20, "sm_bone2"), (1.13, "sm_vein")):
        tone[e < lim] = M[mat]
    tone[(e > 1.13) & (e < 1.36) & (ev > .35)] = M["sm_vein"]            # a heavy brow over it
    tone[(e < 1.0)] = M["sm_dead"]
    lead = (np.clip(t, 0, 1) * wide * r < 3.4) if kind == "fore" else np.zeros_like(on)
    tone[lead & on] = M["sm_bone2"]
    tone[lead & on & (n2 > .6)] = M["sm_bone"]
    fur = (r < 30 + 18 * (n2 - .5)) & on                                 # it grows out over the roots
    tone[fur] = M["sm_c"]
    tone[fur & (n2 > .60)] = M["sm_band"]
    if torn:
        # the eye burnt out, a crack from there to the rim, holes round it: as broad as ever, and worse to look at
        g = e + .55 * (n1 - .5) + .30 * (n2 - .5)
        rip = (np.abs(k - EYE[kind][0] - .10 * np.sin(q * 9)) < (.036 if kind == "fore" else .034) * np.clip((q - .50) / .25, 0, 1) * (.5 + 1.1 * n2))
        gone = (g < 1.16) | (rip & (q > .5))
        for i in range(9):
            hk, hq, hr = (.13 + .618 * i) % .86 + .07, .40 + .5 * ((.37 * i) % 1), 2.6 + 4.6 * ((.71 * i) % 1)
            spot = np.hypot(k - hk, 0)                                       # (round holes, wherever the wing lies there)
            near_ = np.argmin(np.where(on, spot * 3 + np.abs(q - hq), 9.0))
            cx, cy = X.ravel()[near_], Y.ravel()[near_]
            gone |= np.hypot(X - cx, Y - cy) < hr * (.6 + .9 * n2)
        for nt, dp, wd in (((.75, .16, .022), (.18, .12, .018)) if kind == "fore" else ((.72, .18, .024), (.90, .12, .02))):
            gone |= (np.abs(k - nt + .03 * (n2 - .5)) < wd * np.clip((q - (1 - dp)) / dp, 0, 1)) & (q > 1 - dp)
        near = distance_transform_edt(~gone) * CELL
        char = (near < 6 + 6 * (n2 - .5)) & on
        tone[char] = M["sm_vein"]
        tone[(near < 2.4) & on] = M["sm_dim"]
        tone[(near < 1.2) & on & (n2 > .5)] = M["sm_glow"]
        on = on & ~gone
        bits, _ = label(on)                                              # nothing hangs in the air
        on = bits == np.argmax(np.bincount(bits.ravel())[1:]) + 1
    fold = 1.3 * np.cos(k * math.pi * 14) * q
    thick = 1.2 + 1.5 * lead + 1.0 * (vein < 1.4) * (1 - .5 * q) + .8 * ((e > 1.13) & (e < 1.42)) + 2.5 * fur * (.6 + n2)
    lo, hi = MID + fold - 1.3, MID + fold + thick
    body = on[:, :, None] & (Z >= lo[:, :, None]) & (Z < hi[:, :, None])
    m.g[body] = np.broadcast_to(tone[:, :, None], body.shape)[body]
    m.fill(body & (Z < (lo + .9)[:, :, None]) & (Z < MID - .5), "sm_b")
    return m


def eye(kind, dim):
    """A bulge of light, its corners drawn to points."""
    ex, ey, _ = eye_at(kind)
    er = EYE[kind][2]
    m = Fine(er * 3.0, er * 3.0, 7.0, 0.62)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0] + ex, Y[:, :, 0] + ey)
    e, u, v = almond(kind, x, y)
    n = noise3((m.sx, m.sy, 1), 4, 9)[:, :, 0]
    a = np.arctan2(v, u)
    ray = .5 + .5 * np.sin(a * 23 + 4 * n)                               # threads of its iris
    on = e < 1.0
    if dim:
        on = on & (np.abs(v + .10) < .30 * np.sqrt(np.clip(1 - e ** 2, 0, 1)) + .05)
    hot = e + .16 * (ray - .5) + .10 * (n - .5)
    t = np.where(hot < .40, V.M["sm_hot"], np.where(hot < .82, V.M["sm_glow"], V.M["sm_dim"])).astype(np.uint16)
    if dim:
        t = np.where(hot < .45, V.M["sm_glow"], V.M["sm_dim"]).astype(np.uint16)
    top = 1.2 + 4.4 * np.sqrt(np.clip(1 - e ** 2, 0, 1)) * (.5 if dim else 1)
    body = on[:, :, None] & (Z < top[:, :, None])
    m.g[body] = np.broadcast_to(t[:, :, None], body.shape)[body]
    return m


def slit():
    m = Fine(10, 30, 5, 0.62)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 3.0 * np.clip(1 - np.abs(Y / 13.5) ** 1.6, 0, 1)) & (Z < 3), "sm_eye")
    return m


FUR = ("sm_fur", "sm_fur3", "sm_fur2")


def strand(m, p, w, l, r0, mat, r=1.5):
    w = np.asarray(w, float)
    m.bar(p, np.asarray(p) + w / np.linalg.norm(w) * l, r, mat, r2=r0)


def coat(m, on, n, A):
    m.fill(on, A[0])
    m.fill(on & (n > .60), A[2])
    m.fill(on & (n < .38), A[1])


def head():
    m = Fine(72, 78, 66, 0.62)
    n = noise3(m.g.shape, 9, 3)
    r = np.random.default_rng(4)
    zc = 38.0
    HD = ("sm_a", "sm_b", "sm_c")
    coat(m, egg(m, (-4, 0, zc), (20, 20, 18), "sm_a"), n, HD)
    coat(m, egg(m, (9, 0, zc - 5), (13, 13, 12), "sm_a"), n, HD)
    for s in (1, -1):                                                 # the sockets, and eyes with no light in them
        egg(m, (6, s * 14, zc + 4), (14.5, 11.5, 14), "sm_vein")
        egg(m, (9, s * 16, zc + 6), (11.5, 9.5, 11.5), "sm_dead")
        tube(m, [(-9, s * 20, zc + 15), (4, s * 19, zc + 18), (15, s * 12, zc + 14.5), (24, s * 4, zc + 6)], [2.0, 4.4, 4.6, 1.6], ["sm_c", "sm_a", "sm_b"], 24)
        tube(m, [(-7, s * 20, zc + 17.5), (5, s * 19, zc + 21), (16, s * 11.5, zc + 17.5)], [.8, 1.7, 1.0], ["sm_bone2", "sm_bone", "sm_bone2"], 20)      # brow
        # fangs, and the feelers beside them
        tube(m, [(14, s * 6, zc - 10), (24, s * 9, zc - 15), (31, s * 7.5, zc - 26), (28, s * 3, zc - 37)], [4.6, 4.2, 3.0, .7], ["sm_bone2", "sm_bone", "sm_bone", "sm_fur3"], 24)
        tube(m, [(10, s * 12, zc - 10), (22, s * 17, zc - 17), (27, s * 15, zc - 27)], [4.0, 3.4, 1.2], ["sm_c", "sm_a"], 18)
    egg(m, (17, 0, zc - 12), (7, 6, 5), "sm_vein")
    egg(m, (18, 0, zc - 13), (6, 4.5, 3), "sm_dim")                   # heat in its throat
    for i in range(330):                                              # its mane, laid back between the eyes
        th = r.uniform(-1.9, 1.9)
        x = r.uniform(-20, 8)
        R = 18.5 * math.sqrt(max(.05, 1 - ((x + 4) / 21) ** 2))
        if abs(math.sin(th)) > .45 and x > -7:
            continue
        p = (x, math.sin(th) * R, zc + math.cos(th) * R * .9)
        strand(m, p, (-1.2 + r.normal(0, .2), math.sin(th) * .7, math.cos(th) * .7), r.uniform(6, 11), .5, (FUR + ("sm_c", "sm_a"))[int(r.integers(5))], 1.2)
    return m


def lamp():
    m = Fine(28, 24, 26, 0.62)
    n = noise3(m.g.shape, 4, 6)
    X, Y, Z = m._grid()
    q = np.sqrt((X / 11.6) ** 2 + (Y / 9.6) ** 2 + ((Z - 12.5) / 11.6) ** 2)
    m.fill(q < 1, "sm_glow")
    cells = (np.abs(((Y + Z) * .30 % 1) - .5) < .10) | (np.abs(((Y - Z) * .30 % 1) - .5) < .10)       # facets
    m.fill((q < 1) & cells, "sm_dim")
    f = np.sqrt(((X - 5) / 8) ** 2 + (Y / 5.6) ** 2 + ((Z - 15.5) / 7.5) ** 2)
    m.fill((q < 1) & (f + .3 * (n - .5) < .72), "sm_hot")
    return m


def chest():
    m = Fine(112, 100, 74, 0.75)
    n = noise3(m.g.shape, 12, 7)
    r = np.random.default_rng(3)
    zc = 34.0
    HD = ("sm_a", "sm_b", "sm_c")
    coat(m, egg(m, (-6, 0, zc), (36, 29, 27), "sm_a"), n, HD)
    for i in range(900):                                              # short dark fur down its back
        th, x = r.uniform(-1.7, 1.7), r.uniform(-38, 8)
        R = 27 * math.sqrt(max(.05, 1 - ((x + 6) / 37) ** 2))
        strand(m, (x, math.sin(th) * R, zc + math.cos(th) * R * .93), (-1.6, math.sin(th) * .6, math.cos(th) * .6), r.uniform(6, 11), .5, ("sm_a", "sm_c", "sm_b", "sm_band")[int(r.integers(4))], 1.3)
    for row, (x0, l0, l1) in enumerate(((2, 13, 20), (11, 14, 22), (19, 12, 19), (26, 8, 14))):            # the ruff, row over row
        for i in range(190):
            th = r.uniform(-2.5, 2.5)
            x = x0 + r.normal(0, 2.2)
            R = 28 - .012 * (x + 4) ** 2
            mat = FUR[int(r.integers(3))] if r.random() < .86 else "sm_band2"
            strand(m, (x, math.sin(th) * R, zc + math.cos(th) * R * .9), (-1.05 + .35 * row + r.normal(0, .16), math.sin(th) + r.normal(0, .12), math.cos(th) + r.normal(0, .12)), r.uniform(l0, l1), .5, mat, 1.7)
    return m


def ring():
    """One length of its belly: a band of fur, and a seam in front of it with heat inside."""
    m = Fine(38, 62, 60, 0.75)
    X, Y, Z = m._grid()
    zc = 28.0
    n = noise3(m.g.shape, 9, 12)
    r = np.random.default_rng(8)
    R = np.hypot(Y, (Z - zc) / .92)
    m.fill((np.abs(X - 9) < 5) & (R < 20.5), "sm_dim")
    m.fill((np.abs(X - 9) < 2.6) & (R < 21.0), "sm_glow")
    on = (np.abs((X + 2) / 10) ** 2.4 + (R / 23.5) ** 2.4) < 1
    coat(m, on, n, ("sm_a", "sm_b", "sm_c"))
    m.fill(on & (np.abs(X + 1) < 1.7 + 1.6 * (n - .5)) & (R > 21), "sm_band")
    for i in range(420):
        th = r.uniform(-2.0, 2.0)
        x = r.uniform(-9, 5)
        q = 22.5 * (1 - .012 * abs(x + 2) ** 1.5)
        strand(m, (x, math.sin(th) * q, zc + math.cos(th) * q * .92), (-1.7, math.sin(th) * .75, math.cos(th) * .75), r.uniform(5, 9.5), .45, ("sm_a", "sm_c", "sm_b", "sm_c", "sm_fur2")[int(r.integers(5))], 1.1)
    return m


def tuft():
    m = Fine(46, 40, 40, 0.75)
    r = np.random.default_rng(9)
    zc = 19.0
    egg(m, (10, 0, zc), (11, 9, 8.5), "sm_b")
    for i in range(330):
        a, b = r.uniform(-math.pi, math.pi), r.uniform(0, 1) ** .5
        strand(m, (12 - r.uniform(0, 6), math.cos(a) * 8 * b, zc + math.sin(a) * 7.5 * b), (-1.5, math.cos(a) * b * .75, math.sin(a) * b * .75), r.uniform(12, 27), .5, FUR[int(r.integers(3))], 1.5)
    return m


HORN = 132.0


def horn():
    """Its feeler: a stem along y, root at -y, combed on both sides."""
    m = Fine(52, HORN + 6, 9, 0.62)
    for i in range(int(HORN / 4.4)):
        y = -HORN / 2 + 8 + i * 4.4
        u = (y + HORN / 2) / HORN
        h = 17 * math.sin(math.pi * min(1, (u * .97) ** .75)) ** .8 + 1.5
        for s in (-1, 1):
            m.bar((0, y, 4.2), (s * h * .55, y + h * .42, 3.8), .85, "sm_bone2", r2=.7)
            m.bar((s * h * .55, y + h * .42, 3.8), (s * h, y + h * 1.0, 2.6), .7, "sm_band2" if i % 3 == 0 else "sm_bone2", r2=.5)
    tube(m, [(0, -HORN / 2, 4.5), (0, 0, 4.5), (0, HORN / 2 - 2, 4)], [3.1, 2.1, .9], ["sm_bone", "sm_bone", "sm_bone2"], 30)
    return m


def leg():
    """Thigh and shin of a limb, furred, root at -x."""
    m = Fine(66, 18, 20, 0.62)
    r = np.random.default_rng(5)
    tube(m, [(-30, 0, 9), (-8, 0, 10.5), (30, 0, 9)], [4.6, 4.4, 2.6], ["sm_a", "sm_c", "sm_a"], 24)
    for i in range(130):
        a, x = r.uniform(-2.4, 2.4), r.uniform(-28, 22)
        strand(m, (x, math.sin(a) * 3.4, 9.5 + math.cos(a) * 3.4), (.9, math.sin(a), math.cos(a)), r.uniform(4, 7), .4, ("sm_c", "sm_a", "sm_fur2")[int(r.integers(3))], .9)
    return m


def claw():
    m = Fine(66, 14, 24, 0.62)
    tube(m, [(-30, 0, 13), (0, 0, 16), (22, 0, 12), (31, 0, 3)], [2.9, 2.5, 1.9, .6], ["sm_c", "sm_a", "sm_bone2", "sm_bone"], 30)
    for x in np.linspace(-22, 12, 7):
        for s in (-1, 1):
            m.bar((x, s * 1.4, 14), (x + 5, s * 5, 11), .9, "sm_bone2", r2=.4)
    return m


def shred(no):
    """A piece torn from a wing, its edges still hot."""
    kind = "fore" if no != 1 else "hind"
    w = wing(kind)
    c = FORE if kind == "fore" else HIND
    ex, ey, _ = eye_at(kind)
    size = ((96, 84), (88, 90), (54, 60))[no]
    m = Fine(size[0], size[1], 11, CELL)
    ox, oy = (0, 14) if no == 0 else (-20, 6) if no == 1 else (-34, -8)
    i0 = int((ex + ox - c["at"][0]) / CELL + w.sx / 2 - m.sx / 2)
    j0 = int((ey + oy - c["at"][1]) / CELL + w.sy / 2 - m.sy / 2)
    i0, j0 = max(0, min(i0, w.sx - m.sx)), max(0, min(j0, w.sy - m.sy))
    cut = w.g[i0:i0 + m.sx, j0:j0 + m.sy]
    m.g[:cut.shape[0], :cut.shape[1], :cut.shape[2]] = cut
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0], Y[:, :, 0])
    a, n = np.arctan2(y, x), nn(x, y, 8, 20 + no)
    q = np.hypot(x / size[0], y / size[1]) * 2 + .13 * np.sin(a * 3 + no) + .10 * np.sin(a * 7 + 2 * no) + .5 * (n - .5)
    keep = q < .86
    near = distance_transform_edt(keep) * CELL
    m.g[~keep] = 0
    m.g[(near < 5)[:, :, None] & (m.g > 0)] = V.M["sm_vein"]
    m.g[(near < 1.7)[:, :, None] & (m.g > 0)] = V.M["sm_dim"]
    return m


def flake(no):
    m = Fine(12, 9, 5, 0.62)
    X, Y, Z = m._grid()
    on = (np.abs(Y) < 3.4 * np.clip(1 - (X / 5.4) ** 2, 0, 1) ** .6) & (np.abs(Z - 1.6 - .06 * X ** 2) < .9)
    m.fill(on, "sm_glow" if no else "sm_dim")
    m.fill(on & (np.abs(Y) < .5), "sm_hot" if no else "sm_dead")
    return m


# ------------------------------------------------------------ the butterflies


BF = 0.46                                      # of the size it was drawn at
F = [(4, 32), (100, 112), (188, 166), (256, 190), (278, 172), (258, 118), (228, 60), (194, 16), (120, -8), (60, -8), (4, -6)]
H = [(4, 10), (90, 0), (160, -18), (198, -60), (190, -104), (168, -136), (172, -190), (196, -240), (190, -264), (166, -256), (148, -200), (126, -164), (94, -172), (60, -160), (32, -100), (8, -34)]


def curve(pts, n=40):
    P = np.array(pts, float)
    N = len(P)
    out = []
    for i in range(N):
        a, b, c, d = P[i - 1], P[i], P[(i + 1) % N], P[(i + 2) % N]
        for t in np.arange(n) / n:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def pane(pts, disc, marg, nv, seed):
    """One wing on a sheet, 2 px a drawn unit: is it wing, how far from its edge, how far from a vein."""
    S, ox, oy = 2, 10, 280
    W, Hh = 300 * S, 490 * S
    C = curve(pts)
    px = lambda p: ((p[0] + ox) * S, (p[1] + oy) * S)  # noqa: E731
    im = Image.new("L", (W, Hh), 0)
    ImageDraw.Draw(im).polygon([px(p) for p in C], fill=255)
    on = np.asarray(im) > 0
    ve = Image.new("L", (W, Hh), 0)
    D = ImageDraw.Draw(ve)
    root = (np.array(pts[0], float) + np.array(pts[-1])) / 2
    d0, d1 = np.array(disc[0], float), np.array(disc[1], float)
    r = np.random.default_rng(seed)

    def ln(a, b, k, w):
        L = [a + (b - a) * t + np.array((-(b - a)[1], (b - a)[0])) * k * math.sin(math.pi * t) for t in np.linspace(0, 1, 14)]
        D.line([px(p) for p in L], fill=255, width=int(w * S), joint="curve")
    ln(root, d0, .07, 6)
    ln(root, d1, -.05, 5.4)
    ln(d0, d1, .14, 4.6)
    for j in range(nv + 1):
        t = float(np.clip((j + r.uniform(-.12, .12)) / nv, 0, 1))
        ln(d0 + (d1 - d0) * t, C[int((marg[0] + (marg[1] - marg[0]) * t) * 40) % len(C)], .05 - .1 * t, 4.2)
    return on, distance_transform_edt(on) / S, distance_transform_edt(~(np.asarray(ve) > 0)) / S, (S, ox, oy)


def bf_wings():
    c = 0.62
    m = Fine(480 * BF, 566 * BF, 8, c)
    X, Y, Z = m._grid()
    x, y = np.broadcast_arrays(X[:, :, 0] / BF - 38, np.abs(Y[:, :, 0]) / BF)
    n, n2 = nn(x * .5, y * .5, 30, 5), nn(x * .5, y * .5, 7, 6)
    M = V.M
    for part, pts, disc, mg, nv, z0 in (("h", H, ((88, -40), (66, -78)), (2.2, 13.2), 7, 2.2), ("f", F, ((118, 96), (118, 42)), (3.4, 8.0), 7, 3.6)):
        on, ed, vd, (S, ox, oy) = pane(pts, disc, mg, nv, 3)
        i, j = ((x + oy) * S).astype(int), ((y + ox) * S).astype(int)
        ok = (i >= 0) & (i < on.shape[0]) & (j >= 0) & (j < on.shape[1])
        i, j = np.clip(i, 0, on.shape[0] - 1), np.clip(j, 0, on.shape[1] - 1)
        o, e0, v = on[i, j] & ok & (y > 3), ed[i, j], vd[i, j]
        e = e0 + 6 * (n - .5)
        t = np.full(x.shape, M["sb_dark"], np.uint16)
        t[n > .62] = M["sb_dark2"]
        lo, hi = (30, 72) if part == "f" else (34, 78)
        q = (v > 1.4) & (e > lo) & (e < hi + 26)
        g = 1.05 - np.abs(e - (lo + hi) / 2) / (hi - lo) * 1.2 + .3 * (n2 - .5)
        for lim, mat in ((-9, "sb_deep"), (.45, "sb_blue"), (.85, "sb_sky"), (1.06, "sb_pale")):
            t[q & (g > lim)] = M[mat]
        t[(v > 3) & (np.abs(e0 - 9 + .05 * v ** 2) < 2.8)] = M["sb_sky"]
        t[(v > 3) & (np.abs(e0 - 21) < 3.2)] = M["sb_amber" if part == "h" else "sb_deep"]
        t[v < .6] = M["sb_vein"]
        t[e0 < 2.4] = M["sb_vein"]
        z = z0 + .5 * np.cos(v * .35)
        body = o[:, :, None] & (Z >= z[:, :, None] - .8) & (Z < (z + .9 + .6 * (v < 1.5))[:, :, None])
        m.g[body] = np.broadcast_to(t[:, :, None], body.shape)[body]
    return m


def bf_body():
    s = BF
    m = Fine(300 * s, 190 * s, 70 * s, 0.62)
    P = lambda x, y, z: ((x + 6) * s, y * s, (z + 34) * s)  # noqa: E731
    r = np.random.default_rng(3)
    for i in range(10):
        x, w, z = -30 - 13.2 * i, 14.5 * math.sin(math.pi * (.30 + .62 * i / 9.6)) + 3, 3 - .12 * i * i
        egg(m, P(x - 6, 0, z), (4.2 * s, w * .97 * s, w * .97 * s), "sb_blue")
        egg(m, P(x, 0, z), (7.4 * s, w * s, w * s), "sb_dark2")
    egg(m, P(6, 0, 5), (37 * s, 21 * s, 21 * s), "sb_dark2")
    egg(m, P(48, 0, 5), (16 * s, 15 * s, 14 * s), "sb_dark2")
    for i in range(420):
        th, x = r.uniform(-1.6, 1.6), r.uniform(-26, 36)
        R = 21 * math.sqrt(max(.05, 1 - ((x - 6) / 38) ** 2))
        strand(m, P(x, math.sin(th) * R, 5 + math.cos(th) * R), (-1, math.sin(th) * .6, math.cos(th) * .6), r.uniform(3, 5.4), .35, ("sb_dark", "sb_fur", "sb_dark2")[int(r.integers(3))], .75)
    for q in (-1, 1):
        egg(m, P(54, q * 12, 9), (11 * s, 9 * s, 11 * s), "sb_vein")
        egg(m, P(57, q * 13.5, 13), (7 * s, 6 * s, 7 * s), "sb_sky")
        T = [P(58, q * 6, 16), P(92, q * 24, 27), P(122, q * 50, 31), P(138, q * 74, 30)]
        tube(m, T, [1.2, .95, .85, .9], "sb_dark2", 40)
        tube(m, [T[2], T[3]], [.8, 2.1], ["sb_dark2", "sb_dark2", "sb_blue", "sb_sky"], 12)
    return m


PARTS = {"fore": lambda: wing("fore"), "hind": lambda: wing("hind"), "fore_x": lambda: wing("fore", True), "hind_x": lambda: wing("hind", True),
         "eye_f": lambda: eye("fore", False), "eye_h": lambda: eye("hind", False), "dim_f": lambda: eye("fore", True), "dim_h": lambda: eye("hind", True), "slit": slit,
         "head": head, "lamp": lamp, "chest": chest, "ring": ring, "tuft": tuft, "horn": horn, "leg": leg, "claw": claw,
         "shred_0": lambda: shred(0), "shred_1": lambda: shred(1), "shred_2": lambda: shred(2), "scale_0": lambda: flake(0), "scale_1": lambda: flake(1),
         "bf_wings": bf_wings, "bf_body": bf_body}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.book = "sunmoth"
        if n in ("head", "chest", "ring", "tuft"):
            m.extra["true_shade"] = True
        m.export("vx_dp_moth_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)
    print("EYES", {k: [round(q, 2) for q in eye_at(k)] for k in EYE})


if __name__ == "__main__":
    main()
