"""Hand-drawn graffiti letters for tools/graffiti.py: no font has these. Every
letter is a few strokes of an arm (ABC); the same strokes become a tag (one
line of a marker or a can), a throw-up (fat bubbles, filled in a hurry) or a
wildstyle piece (cut bars that lock into each other, with arrows)."""
import math

import numpy as np
from scipy import ndimage as nd

import spray as S

# strokes in a box 1 x 1, y down; a point given twice is a corner
_ = None
ABC = {
    "A": [[(-.05, 1.05), (.2, .5), (.45, -.02), (.45, -.02), (.7, .5), (.88, 1.02)], [(-.02, .72), (.5, .62), (1.05, .66)]],
    "B": [[(.12, -.02), (.1, .5), (.14, 1)], [(-.1, .06), (.45, -.04), (.78, .16), (.6, .42), (.2, .48), (.2, .48), (.7, .5), (.92, .76), (.6, 1), (.0, 1)]],
    "C": [[(.92, .2), (.6, -.02), (.16, .14), (.02, .55), (.24, .95), (.62, 1), (.98, .8)]],
    "D": [[(.14, 0), (.1, .5), (.14, 1)], [(-.12, .06), (.4, -.04), (.88, .24), (.88, .72), (.5, 1), (.02, 1.0)]],
    "E": [[(.9, .02), (.4, .0), (.1, .1), (.1, .1), (.06, .5), (.12, .92), (.12, .92), (.5, 1.02), (.98, .94)], [(.08, .5), (.4, .46), (.76, .48)]],
    "F": [[(.98, -.02), (.5, .02), (.1, .08), (.1, .08), (.1, .5), (.04, 1.1)], [(.1, .5), (.4, .44), (.78, .48)]],
    "G": [[(.9, .16), (.6, -.02), (.16, .14), (.02, .55), (.24, .95), (.66, .98), (.9, .78), (.88, .54), (.88, .54), (.66, .54), (.46, .58)]],
    "H": [[(.1, -.05), (.08, .5), (.02, 1.06)], [(.84, -.05), (.84, .5), (.92, 1.02)], [(-.06, .56), (.4, .48), (1.02, .46)]],
    "I": [[(.2, -.03), (.18, .5), (.2, 1.03)]],
    "J": [[(.1, .0), (.5, .02), (.86, -.04)], [(.6, .0), (.6, .6), (.44, .98), (.1, .94), (-.02, .7)]],
    "K": [[(.12, -.04), (.1, .5), (.08, 1.04)], [(.88, -.02), (.5, .32), (.14, .54), (.14, .54), (.5, .72), (1.0, 1.06)]],
    "L": [[(.14, -.05), (.1, .5), (.1, .94), (.1, .94), (.5, 1.0), (.94, .9)]],
    "M": [[(-.02, 1.06), (.08, .5), (.16, .0), (.16, .0), (.36, .34), (.54, .66), (.54, .66), (.74, .32), (.94, -.02), (.94, -.02), (1.0, .5), (1.12, 1.02)]],
    "N": [[(.04, 1.06), (.08, .5), (.1, .0), (.1, .0), (.46, .5), (.84, .98), (.84, .98), (.86, .5), (.92, -.08)]],
    "O": [[(.5, .0), (.12, .16), (.02, .55), (.24, .94), (.62, .99), (.9, .66), (.84, .2), (.5, .0), (.3, .04)]],
    "P": [[(.12, .0), (.1, .5), (.06, 1.1)], [(-.1, .06), (.44, -.04), (.86, .16), (.74, .48), (.2, .58)]],
    "R": [[(.12, .0), (.1, .5), (.06, 1.05)], [(-.1, .06), (.44, -.04), (.84, .16), (.7, .44), (.2, .52), (.2, .52), (.56, .74), (1.02, 1.05)]],
    "S": [[(.9, .14), (.56, -.03), (.16, .1), (.14, .36), (.5, .5), (.84, .66), (.76, .94), (.36, 1.02), (-.02, .86)]],
    "T": [[(-.08, .1), (.4, .02), (1.0, .04)], [(.48, .03), (.46, .5), (.42, 1.08)]],
    "U": [[(.08, -.04), (.04, .5), (.2, .94), (.56, .98), (.84, .7), (.88, -.02)]],
    "V": [[(.0, -.04), (.2, .5), (.44, 1.02), (.44, 1.02), (.66, .5), (.94, -.08)]],
    "W": [[(-.02, -.02), (.1, .5), (.24, 1), (.24, 1), (.4, .7), (.54, .36), (.54, .36), (.7, .7), (.86, 1), (.86, 1), (1.0, .5), (1.12, -.06)]],
    "X": [[(.02, -.02), (.46, .5), (.96, 1.05)], [(.94, -.05), (.5, .46), (-.04, 1.05)]],
    "Y": [[(.0, -.04), (.2, .36), (.46, .52)], [(.94, -.08), (.62, .46), (.26, 1.12)]],
    "Z": [[(.02, .06), (.5, .0), (.92, .04), (.92, .04), (.5, .5), (.04, .96), (.04, .96), (.5, 1.0), (1.02, .92)]],
    "0": [[(.5, .0), (.12, .16), (.02, .55), (.24, .94), (.62, .99), (.9, .66), (.84, .2), (.5, .0)], [(.78, .1), (.18, .9)]],
    "5": [[(.88, .0), (.2, .04), (.2, .04), (.16, .42), (.16, .42), (.6, .4), (.86, .68), (.6, .98), (.04, .92)]],
    "8": [[(.8, .16), (.46, -.02), (.14, .2), (.44, .46), (.84, .74), (.5, 1.02), (.1, .78), (.48, .48), (.8, .16)]],
    "!": [[(.22, -.1), (.16, .66)], [(.12, .96), (.13, 1.0)]], "?": [[(.02, .22), (.3, -.03), (.74, .12), (.64, .42), (.36, .56), (.34, .72)], [(.31, .98), (.32, 1.02)]],
    ".": [[(.1, .98), (.12, 1.0)]], ",": [[(.14, .92), (.04, 1.2)]], "'": [[(.14, -.08), (.08, .16)]], "-": [[(.0, .52), (.5, .48)]],
}
WIDE = {"I": .42, "M": 1.22, "W": 1.24, "!": .42, ".": .34, ",": .34, "'": .3, " ": .5, "L": .96, "J": .96, "-": .6}


def through(pts, n=10):
    """The run of an arm through points, sharp where one comes twice."""
    parts, cur = [], [pts[0]]
    for p in pts[1:]:
        if p == cur[-1]:
            parts.append(cur)
            cur = [p]
        else:
            cur.append(p)
    parts.append(cur)
    out = []
    for q in parts:
        q = np.array(q, float)
        if len(q) < 3:
            t = np.linspace(0, 1, n)[:, None]
            out.append(q[0] * (1 - t) + q[-1] * t)
            continue
        e = np.concatenate([[2 * q[0] - q[1]], q, [2 * q[-1] - q[-2]]])
        for i in range(1, len(e) - 2):
            t = np.linspace(0, 1, n, endpoint=i == len(e) - 3)[:, None]
            a, b, c, d = e[i - 1], e[i], e[i + 1], e[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(out)


def lay(text, x, y, high, rng, wide=0.8, gap=0.12, slant=0.0, jump=0.08, size=0.1, climb=0.0, tilt=0.0):
    """Letters set out from the left at x, their feet on y: for each its
    strokes on the wall."""
    out, at = [], x
    for c in text:
        if c == " ":
            at += high * wide * WIDE[" "]
            continue
        s = high * (1 + rng.uniform(-size, size * 1.5))
        dy, turn = rng.uniform(-jump, jump) * high, math.radians(rng.uniform(-tilt, tilt))
        one = []
        for q in ABC[c]:
            p = through(q)
            u, v = p[:, 0] * s * wide, (p[:, 1] - 1) * s
            u, v = u * math.cos(turn) - v * math.sin(turn), u * math.sin(turn) + v * math.cos(turn)
            px = at + u - v * slant
            one.append(np.stack([px, y + v + dy - (px - x) * climb], 1))
        out.append(one)
        at += s * wide * (WIDE.get(c, 1.0) + gap)
    return out


def fit(text, long, high, gap=0.12):
    """How wide a letter is if the word is to run `long`."""
    return long / high / sum(WIDE[" "] if c == " " else WIDE.get(c, 1.0) + gap for c in text)


# ------------------------------------------------------------------ the can


def can_line(w, runs, col, r, soft=0.35, speckle=1.0, drip=0, k=0.96, nib=None, long=120):
    """Lines sprayed in one go: thin where the arm is quick, fat and running
    where it slows. runs: arrays of points; nib: the angle of a chisel marker
    in place of a round can."""
    rng = w.rng
    n = []
    for p in runs:
        d = np.hypot(*np.diff(p, axis=0).T)
        s = np.concatenate([[0], np.cumsum(d)])
        if s[-1] < 1:
            n.append((p[:1], np.array([r * 1.25])))
            continue
        t = np.linspace(0, s[-1], max(2, int(s[-1] / max(1.5, r * 0.22))))
        q = np.stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], 1)
        way = np.gradient(q, axis=0)
        ang = np.arctan2(way[:, 1], way[:, 0])
        u = t / s[-1]
        if nib is None:
            wd = r * (0.92 + 0.16 * np.sin(u * 5 + rng.uniform(0, 6)))
            wd *= 1 - 0.45 * np.clip((u - 0.86) / 0.14, 0, 1)        # flicked off the wall
        else:
            wd = r * (0.34 + 0.8 * np.abs(np.sin(ang - nib)))
        n.append((q, wd))
    hard = w.draw(lambda d: [d.dot(x, y, a) for q, wd in n for (x, y), a in zip(q, wd)])
    m = hard if nib is not None else S.blur(hard, max(0.8, r * soft * 0.5))
    if speckle and nib is None:
        spots = []
        for q, wd in n:
            for i in rng.integers(0, len(q), int(len(q) * 0.5 * speckle)):
                a, b = rng.uniform(0, 6.283), wd[min(i, len(wd) - 1)] * (1 + abs(rng.normal()) * 0.9)
                spots.append((q[i, 0] + math.cos(a) * b, q[i, 1] + math.sin(a) * b, rng.uniform(0.6, 1.9)))
        m = np.maximum(m, w.draw(lambda d: [d.dot(*s) for s in spots]) * 0.8)
        w.put(S.blur(hard, r * 1.5), col, 0.22)                       # the mist round it
    if drip:
        ends = [q[j] for q, wd in n for j in (0, -1, int(np.argmax(q[:, 1])))]
        ends += [q[rng.integers(len(q))] for q, wd in n]
        def go(d):
            for i in rng.permutation(len(ends))[:drip]:
                x, y = ends[i]
                z, a = y + r + rng.uniform(0.15, 1) ** 1.5 * long, max(1.6, r * rng.uniform(0.14, 0.26))
                d.line([(x, y), (x, z)], a * 2)
                d.dot(x, z, a * 1.5)
        m = np.maximum(m, w.draw(go))
    w.put(m, col, k)
    return m


def rough(w, mask, r=2.0, sd=0):
    """A mask as a can paints it: soft, its edge wandering, dust beyond it."""
    n = S.cloudy(w.w, w.h, 26, w.sd + 40 + sd) - 0.5
    d = nd.distance_transform_edt(mask > 0.5) - nd.distance_transform_edt(mask <= 0.5)
    m = S.step(d + n * r * 3, -r, r)
    dust = np.random.default_rng(w.sd + sd).random(mask.shape)
    return np.maximum(m, ((dust < 0.35 * np.exp(-np.maximum(-d, 0) / (r * 4))) & (d < 0)) * 0.7).astype(np.float32)


def ring(w, d, at, r, sd=0):
    """A sprayed line that follows an edge at the distance `at` from it."""
    n = S.cloudy(w.w, w.h, 60, w.sd + 50 + sd) - 0.5
    g = S.cloudy(w.w, w.h, 34, w.sd + 60 + sd)
    m = S.step(np.abs(d - at + n * r * 1.6), r * (0.75 + 0.5 * g) + 1.2, r * (0.75 + 0.5 * g) - 1.2)
    dust = np.random.default_rng(w.sd + 9 + sd).random(d.shape)
    return np.maximum(m, (dust < 0.22 * np.exp(-np.maximum(np.abs(d - at) - r, 0) / (r * 1.3))) * 0.7).astype(np.float32)


def signed(mask):
    return (nd.distance_transform_edt(mask > 0.5) - nd.distance_transform_edt(mask <= 0.5)).astype(np.float32)


def tag(w, text, x, y, high, col, r=None, marker=False, under=True, extra="", drip=5, slant=0.22, climb=0.05, k=0.96, gap=0.02, wide=0.74, long=120, to=None):
    """A signature: every letter leaning into the next, a flourish under it.
    extra: any of "crown", "halo", "star", "arrow", "quotes"."""
    rng = w.rng
    wide = fit(text, to - x, high, gap) if to else wide
    r = r or high * 0.055
    L = lay(text, x, y, high, rng, wide, gap, slant, 0.07, 0.14, climb, 5)
    runs = [p for l in L for p in l]
    x1 = max(p[:, 0].max() for p in runs)
    y0 = min(p[:, 1].min() for p in runs)
    y1 = runs[-1][:, 1].max()
    if under:                                 # the arm swings back under the word and off again
        n = x1 - x
        runs.append(through([(x1 + high * .1, y1 + high * .10), (x + n * .5, y1 + high * .22 + n * climb * .4), (x - high * .05, y + high * .3), (x - high * .05, y + high * .3), (x + n * .45, y + high * .30 - n * climb * .4), (x1 + high * .5, y1 + high * .08)], 16))
    if "crown" in extra:
        cx, cy, s = x + high * .5, y0 - high * .12, high * .3
        runs.append(through([(cx - s, cy), (cx - s, cy), (cx - s * 1.1, cy - s), (cx - s * 1.1, cy - s), (cx - s * .4, cy - s * .45), (cx - s * .4, cy - s * .45), (cx, cy - s * 1.25), (cx, cy - s * 1.25), (cx + s * .4, cy - s * .5), (cx + s * .4, cy - s * .5), (cx + s * 1.1, cy - s * 1.1), (cx + s * 1.1, cy - s * 1.1), (cx + s * .9, cy - s * .05), (cx + s * .9, cy - s * .05), (cx - s, cy)]))
    if "halo" in extra:
        cx, cy, s = x + (x1 - x) * .55, y0 - high * .16, high * .36
        runs.append(np.array([(cx + math.cos(t) * s, cy + math.sin(t) * s * .3) for t in np.linspace(-.4, 6.2, 40)]))
    if "star" in extra:
        cx, cy, s = x1 + high * .42, y1 - high * .75, high * .24
        runs.append(np.array([(cx + math.sin(i * 4 * math.pi / 5) * s, cy - math.cos(i * 4 * math.pi / 5) * s) for i in range(6)]))
    if "arrow" in extra:
        a = runs[-1][-1] if under else np.array([x1, y1])
        s = high * .2
        runs.append(np.array([(a[0] - s, a[1] - s * .9), (a[0] + s * .3, a[1] - s * .1), (a[0] - s * .8, a[1] + s * .8)]))
    if "quotes" in extra:
        for q in (0, .1):
            runs.append(np.array([(x - high * (.28 - q), y0 + high * .06), (x - high * (.32 - q), y0 + high * .26)]))
            runs.append(np.array([(x1 + high * (.2 + q), y0 + high * .02), (x1 + high * (.16 + q), y0 + high * .22)]))
    return can_line(w, runs, col, r, nib=-0.7 if marker else None, drip=drip, k=k, long=long)


def throw(w, text, x, y, high, fill="white", line="black", fat=0.21, deep=None, outer=None, shine="white", gaps=0.5, drip=8, wide=0.86, gap=-0.02, second=None, r=None, slant=0.06, jump=0.09, climb=0.0, to=None):
    """A throw-up: bubbles that push each other, filled in a hurry so that the
    wall shows, one fat line round each. outer: a second line round the lot."""
    rng = w.rng
    wide = fit(text, to - x, high, gap) if to else wide
    r = r or high * 0.03
    L = lay(text, x, y, high, rng, wide, gap, slant, jump, 0.1, climb, 8)
    blobs = []
    for l in L:
        m = w.draw(lambda d: [d.line([tuple(a), tuple(b)], high * fat * (1.75 + 0.35 * (b[1] - y + high) / high)) for p in l for a, b in zip(p[:-1], p[1:])] + [d.dot(p[i][0], p[i][1], high * fat * 1.06) for p in l for i in range(0, len(p), 2)])
        m = (S.blur(m, high * 0.05) > 0.52).astype(np.float32)
        holes = (nd.binary_fill_holes(m > 0.5) & (m < 0.5)).astype(np.float32)          # counters shrink to a slit
        blobs.append(np.clip(m + holes * (nd.distance_transform_edt(holes) < high * 0.012), 0, 1))
    full = np.max(blobs, 0)
    D = signed(full)
    if outer:
        w.put(ring(w, D, -high * 0.11, r * 0.9, 3), outer, 0.92)
        w.put(np.exp(-np.maximum(np.abs(D + high * 0.11) - r, 0) / (r * 2.2)), outer, 0.25)
    if deep:
        solid = np.zeros_like(full)
        for i in range(0, int(high * 0.13), 2):
            solid = np.maximum(solid, np.roll(np.roll(full, i, 0), -int(i * 0.8), 1))
        w.put(rough(w, S.grown(solid, r), 1.5, 2), line, 0.96)
        w.put(rough(w, np.clip(solid - full, 0, 1), 1.5, 4), deep, 0.94)
    order = list(range(0, len(blobs), 2)) + list(range(1, len(blobs), 2))                 # every other one in front
    a = 0.62
    for i in order:
        m = blobs[i]
        d = signed(m)
        inner = rough(w, m, 2.4, i)
        stripe = np.sin((w.xx * math.cos(a) + w.yy * math.sin(a)) / (high * 0.034) + 5 * S.cloudy(w.w, w.h, 80, w.sd + i))
        miss = S.step(stripe, 0.45, 0.95) * S.step(S.cloudy(w.w, w.h, 90, w.sd + 20 + i), 0.52, 0.66) * gaps
        t = (w.yy - y + high) / high + (S.cloudy(w.w, w.h, 90, w.sd + 6) - .5) * .5
        c = S.blend((fill, second), S.step(t, 0.35, 0.8)) if second else S.can(fill)
        # (whatever of another letter is under it is painted out)
        w.put(inner * np.clip(1 - miss, 0, 1), np.broadcast_to(c, m.shape + (3,)), 0.95)
        w.put(ring(w, d, -r * 0.2, r, i), line, 0.97)
        if shine:
            up = S.step(np.roll(np.roll(d, int(high * .02), 0), int(high * .015), 1), 0, 1)
            gy, gx = np.gradient(nd.gaussian_filter(d, 3))
            lit = S.step((gx * 0.6 + gy * 0.8), 0.72, 0.9)              # facing the upper left
            cut = S.cloudy(w.w, w.h, 46, w.sd + 70 + i) > 0.5
            w.put(ring(w, d, high * 0.062, r * 0.42, i + 7) * lit * cut * up, shine, 0.95)
    if drip:
        w.runs(full * (D > r), line, drip, high * 0.5, (r * 0.35, r * 0.75))
    return full


def wild(w, text, x, y, high, cols, line="black", deep="plum", outer="white", thick=0.2, wide=0.98, gap=-0.2, slant=0.18, block=0.16, arrows=(), bars=2, marks="white", drip=6, tilt=9, jump=0.1, cloud=None, to=None):
    """A wildstyle piece: letters of cut bars, stretched, locked into each
    other, arrows growing out of them, one deep block behind it all.
    arrows: (letter, stroke, end 0 or -1)."""
    rng = w.rng
    wide = fit(text, to - x, high, gap) if to else wide
    r = high * 0.016
    L = lay(text, x, y, high, rng, wide, gap, slant, jump, 0.16, 0, tilt)

    def bar(d, a, b, w0, w1, cut=0.35):
        """One bar from a to b, its ends cut at a slant."""
        a, b = np.array(a, float), np.array(b, float)
        u = (b - a) / max(1e-3, np.hypot(*(b - a)))
        n = np.array([-u[1], u[0]])
        a, b = a - u * w0 * 0.55, b + u * w1 * 0.55
        d.poly([tuple(a + n * w0 - u * w0 * cut), tuple(b + n * w1 - u * w1 * cut), tuple(b - n * w1 + u * w1 * cut), tuple(a - n * w0 + u * w0 * cut)])

    def head(d, p, u, s):
        n = np.array([-u[1], u[0]])
        d.poly([tuple(p + n * s * 0.42 - u * s * .5), tuple(p + n * s * 0.38), tuple(p + n * s * 1.12 - u * s * .28), tuple(p + u * s * 1.7), tuple(p - n * s * 1.12 - u * s * .28), tuple(p - n * s * 0.38), tuple(p - n * s * 0.42 - u * s * .5)])

    each = []
    for li, l in enumerate(L):
        def go(d):
            for si, p in enumerate(l):
                # few, long, straight cuts in place of the curve
                keep = [0]
                for i in range(1, len(p) - 1):
                    a, b = p[i] - p[keep[-1]], p[min(len(p) - 1, i + 3)] - p[i]
                    if np.hypot(*a) > high * 0.2 and abs(a[0] * b[1] - a[1] * b[0]) > 0.34 * np.hypot(*a) * np.hypot(*b):
                        keep.append(i)
                keep.append(len(p) - 1)
                for i, j in zip(keep[:-1], keep[1:]):
                    flat = abs(p[j][0] - p[i][0]) > abs(p[j][1] - p[i][1])
                    t = high * thick * (0.40 if flat else 0.56)
                    bar(d, p[i], p[j], t * rng.uniform(.85, 1.2), t * rng.uniform(.85, 1.25))
                for a, s, e in arrows:
                    if a == li and s == si:
                        q, back = (p[0], p[min(4, len(p) - 1)]) if e == 0 else (p[-1], p[-5])
                        u = (q - back) / max(1e-3, np.hypot(*(q - back)))
                        u = u + np.array([0, -0.35 if e == 0 else 0.1])
                        u = u / np.hypot(*u)
                        far = q + u * high * 0.36
                        bar(d, q, far, high * thick * .42, high * thick * .36)
                        head(d, far, u, high * 0.17)
        each.append(w.draw(go))
    x1 = max(p[:, 0].max() for l in L for p in l)
    links = []
    for b in range(bars):                     # long bars that tie the letters together, behind them
        yy = y - high * (0.22 + 0.56 * b / max(1, bars - 1)) if bars > 1 else y - high * .5
        a, e = (x - high * .30, yy + high * .1), (x1 + high * .30, yy - high * .12)
        links.append(w.draw(lambda d: (bar(d, a, e, high * .055, high * .075), head(d, np.array(e if b % 2 else a, float), np.array([1.0, -.08]) if b % 2 else np.array([-1.0, .05]), high * .15))))
    full = np.max(each + links, 0)
    fat = S.grown(full, r)
    n = int(high * block)
    solid = fat.copy()
    for i in range(0, n, 2):
        solid = np.maximum(solid, np.roll(np.roll(fat, i, 0), int(i * 0.75), 1))
    if cloud:
        far = signed(solid)
        c2 = S.cloudy(w.w, w.h, 170, w.sd + 90)
        w.put(S.step(far + (c2 - .5) * high * .8, -high * .32, -high * .08), cloud, 0.8)
        dust = np.random.default_rng(w.sd + 91).random(full.shape)
        w.put((dust < 0.25 * np.exp(-np.maximum(-far - high * .2, 0) / (high * .13))).astype(np.float32), cloud, 0.8)
    D = signed(solid)
    if outer:
        w.put(ring(w, D, -r * 3.2, r * 1.5, 5), outer, 0.95)
    w.put(rough(w, S.grown(solid, r * .8), 1.4, 1), line)
    w.put(rough(w, np.clip(solid - fat, 0, 1), 1.2, 2), deep, 0.96)
    # colour goes across all the letters in patches, not letter by letter
    p = (w.xx - x) / (x1 - x) * 1.1 + (w.yy - y) / high * 0.35 + (S.cloudy(w.w, w.h, 150, w.sd + 12) - .5) * 1.5
    col = S.blend(cols, (p % 2.0) / 2.0 * 0 + np.abs((p + 0.2) % 2 - 1))
    for i, m in enumerate(links + [each[j] for j in list(range(1, len(each), 2)) + list(range(0, len(each), 2))]):
        d = signed(m)
        w.put(rough(w, S.grown(m, r * 1.2), 1.2, i), line, 0.98)
        w.put(rough(w, (d > r * .8).astype(np.float32), 1.6, i + 30), np.clip(col * (0.95 if i < len(links) else 1), 0, 1), 0.97)
        gy, gx = np.gradient(nd.gaussian_filter(d, 2))
        w.put(S.step(d, high * .055, 0) * S.step(-(gx * .5 + gy * .8), .3, .8) * m, np.clip(col * .45, 0, 1), 0.75)          # shaded along the lower edges
        if marks:
            lit = S.step(gx * 0.5 + gy * 0.85, 0.7, 0.9) * (S.cloudy(w.w, w.h, 50, w.sd + 80 + i) > .46)
            w.put(ring(w, d, high * .032, r * .42, i + 60) * lit * m, marks, 0.95)
    if marks:                                 # dots, cracks and bubbles in the fill
        spots = [(rng.uniform(x, x1), y - rng.uniform(.1, .9) * high, high * rng.uniform(.008, .03)) for _ in range(46)]
        w.put(w.draw(lambda d: [d.dot(*s) for s in spots]) * (signed(full) > r * 2), marks, 0.85)
    if drip:
        w.runs(solid, line, drip, high * .42, (r * .6, r * 1.3))
        w.runs(full * (np.random.default_rng(w.sd).random() > 0), cols[-1], 3, high * .5, (r * .5, r))
    return solid


def buff(w, x, y, wide, high, col, k=0.9):
    """Where the council rolled over older work: a patch of paint that nearly
    matches the wall, roller marks at its edges."""
    n = S.cloudy(w.w, w.h, 40, w.sd + 33) - .5
    q = w.yy // 34
    side = np.sin(q * 12.9 + w.sd) * 16
    m = S.step(wide / 2 - np.abs(w.xx - x + side) + n * 10, 0, 5) * S.step(high / 2 - np.abs(w.yy - y) + n * 10, 0, 6)
    streak = 0.86 + 0.14 * np.sin(w.yy / 34 * math.pi) ** 2
    w.put(m * (1 - 0.3 * (S.cloudy(w.w, w.h, 14, w.sd + 34) > .66)), S.can(col) * streak[..., None], k)
    return m


def stencil(w, m, x, y, tones, card=26, mist="white", k=0.95, levels=None, soft=1.6):
    """A model() or picture() sprayed through cut card: one flat colour a card,
    a square of overspray where the card's edge was. tones: dark to light;
    None leaves the wall bare."""
    a = w.place(m["a"].astype(np.float32), x, y)
    v = nd.gaussian_filter(nd.median_filter((m["rgb"].max(-1) * .5 + m["rgb"].mean(-1) * .5) * (0.4 + 0.8 * m["lit"] if m["far"] is not None else 0.8 + 0.25 * m["lit"]), 9), soft)
    v = w.place(v, x, y)
    h, wd = m["a"].shape
    far = np.maximum(np.abs(w.xx - x) - wd / 2 - card, np.abs(w.yy - y) - h / 2 - card)      # outside the card
    n = S.cloudy(w.w, w.h, 60, w.sd + 44)
    dust = np.random.default_rng(w.sd + 45).random(a.shape)
    if mist:
        body = S.step(nd.distance_transform_edt(a < .5), 60 + 0, 6)
        w.put(np.where(far > 0, 0, body * (.35 + .6 * n)), mist, .75)
        w.put(((dust < 0.5 * np.exp(-np.abs(far) / 9)) & (n > .42)).astype(np.float32), mist, .6)
    on = v[a > .5]
    cuts = list(np.quantile(on, levels or np.linspace(0, 1, len(tones) + 1)[1:-1])) + [9]
    lo = -9.0
    for i, (c, hi) in enumerate(zip(tones, cuts)):
        if c is not None:
            slip = i * 2                      # the cards never sit quite right
            q = np.roll(np.roll(((v >= lo) & (v < hi)) * a, slip, 1), -slip, 0)
            q = S.step(S.blur(q, 1.8), .42, .6)
            q = q * (1 - 0.5 * (dust < .05)) * np.clip(1.25 - 0.7 * (n > .72), 0, 1)
            w.put(q, c, k)
        lo = hi
    return a


def paper(w, x, y, wide, high, col="cream", turn=0.0, torn=0.35, sd=0):
    """A sheet pasted up, wrinkled and half torn off."""
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    u, v = (w.xx - x) * c + (w.yy - y) * s, -(w.xx - x) * s + (w.yy - y) * c
    n = S.cloudy(w.w, w.h, 70, w.sd + sd + 55)
    m = S.step(wide / 2 - np.abs(u), 0, 2) * S.step(high / 2 - np.abs(v), 0, 2)
    m = m * (n < 1 - torn)
    edge = S.grown(m, 5) * (n < 1 - torn + .03)
    w.put(edge * S.step(wide / 2 + 4 - np.abs(u), 0, 2) * S.step(high / 2 + 4 - np.abs(v), 0, 2), "white", .9)
    crease = nd.gaussian_filter(S.cloudy(w.w, w.h, 40, w.sd + sd + 56), 1)
    gy, gx = np.gradient(crease)
    w.put(m, np.clip(S.can(col) * (0.94 + 2.6 * (gx + gy))[..., None], 0, 1), .96)
    return m
