#!/usr/bin/env python3
"""Measure and draw what battle_paths.gd recorded.

  python3 godot/tools/battle_paths.py paths.json [out.png] [from_s] [to_s]

Prints, per row of ships: the share of the time a ship's hull lies over
another ship's, the share it stands still, its mean speed, how much it turns,
and the share of the time fighters spend on one enemy's tail for 2 s or more. The picture shows
the paths flown between from_s and to_s with the hulls at the end.
"""
import json, math, sys
from collections import defaultdict

ROW = ["fighters", "frigates and destroyers", "heavy ships"]


def corners(p, i):
    c, s = math.cos(p[3]), math.sin(p[3])
    return [(p[1] + x * c - y * s, p[2] + x * s + y * c)
            for x, y in ((i["hx"], i["hy"]), (i["hx"], -i["hy"]), (-i["hx"], -i["hy"]), (-i["hx"], i["hy"]))]


def over(a, ia, b, ib):
    """Do two hulls (boxes a tenth smaller than the models) overlap?"""
    dx, dy = b[1] - a[1], b[2] - a[2]
    if math.hypot(dx, dy) > math.hypot(ia["hx"], ia["hy"]) + math.hypot(ib["hx"], ib["hy"]):
        return False
    for ang in (a[3], a[3] + math.pi / 2, b[3], b[3] + math.pi / 2):
        ux, uy = math.cos(ang), math.sin(ang)
        r = 0.0
        for p, i in ((a, ia), (b, ib)):
            r += abs(i["hx"] * math.cos(p[3] - ang)) + abs(i["hy"] * math.sin(p[3] - ang))
        if abs(dx * ux + dy * uy) > r * 0.9:
            return False
    return True


def wrap(a):
    return (a + math.pi) % (2 * math.pi) - math.pi


def measure(d):
    info = {int(k): v for k, v in d["info"].items()}
    n, lap, still, dist, turn = (defaultdict(float) for _ in range(5))
    run, chases = {}, []           # (chaser, chased) -> samples so far; those that ended
    big_pairs = frames = 0
    last = {}
    for row in d["rows"]:
        frames += 1
        hit, now = set(), set()
        for i, a in enumerate(row):
            for b in row[i + 1:]:
                ia, ib = info[a[0]], info[b[0]]
                # a fighter crossing over a big ship is not a pile-up: like on like, and heavies on anything big
                if (ia["row"] == 0) != (ib["row"] == 0):
                    continue
                if over(a, ia, b, ib):
                    hit |= {a[0], b[0]}
                    big_pairs += ia["row"] > 0
        by = {a[0]: a for a in row}
        for a in row:
            r = info[a[0]]["row"]
            n[r] += 1
            lap[r] += a[0] in hit
            if a[0] in last:
                p = last[a[0]]
                v = math.hypot(a[1] - p[1], a[2] - p[2]) / d["dt"]
                dist[r] += v
                still[r] += v < 4.0
                turn[r] += abs(wrap(a[3] - p[3])) / d["dt"]
            for t in row:
                if t[0] == a[0] or info[t[0]]["side"] == info[a[0]]["side"] or info[t[0]]["row"] != 0 or r != 0:
                    continue
                to = math.atan2(t[2] - a[2], t[1] - a[1])
                if math.hypot(t[1] - a[1], t[2] - a[2]) < 330 and abs(wrap(to - a[3])) < 0.7 and abs(wrap(t[3] - a[3])) < 1.4:
                    now.add((a[0], t[0]))
        for k in [k for k in run if k not in now]:
            chases.append(run.pop(k))
        for k in now:
            run[k] = run.get(k, 0) + 1
        last = by
    long = [c for c in chases + list(run.values()) if c * d["dt"] >= 2.0]
    for r in sorted(n):
        k = n[r]
        print("%-24s %4.0f in the air  over another %4.0f%%  still %4.0f%%  speed %4.0f  turning %.2f rad/s%s" % (
            ROW[r], k / frames, 100 * lap[r] / k, 100 * still[r] / k, dist[r] / k, turn[r] / k,
            "  in a chase of 2 s or more %.0f%%" % (100 * sum(long) / k) if r == 0 else ""))
    print("strength left: attackers %.2f, defenders %.2f  %s" % (*d.get("left", [0, 0]), d.get("stats", "")))
    print("pairs of big ships over each other at any moment: %.1f" % (big_pairs / frames))


def draw(d, out, t0, t1):
    from PIL import Image, ImageDraw
    info = {int(k): v for k, v in d["info"].items()}
    k = 0.9
    W, H = 1700, 1150
    im = Image.new("RGB", (W * 2, H * 2), (10, 13, 24))
    dr = ImageDraw.Draw(im, "RGBA")

    def at(x, y):
        return (W + x * k * 2, H + y * k * 2)
    rows = d["rows"][int(t0 / d["dt"]):int(t1 / d["dt"]) + 1]
    col = {}
    sides = sorted({v["side"] for v in info.values()})
    for i, v in info.items():
        a = v["side"] == sides[0]
        col[i] = ((90, 190, 255) if a else (255, 90, 110)) if v["row"] == 0 else ((190, 235, 255) if a else (255, 180, 150))
    path = defaultdict(list)
    for row in rows:
        for s in row:
            path[s[0]].append(s)
    for i, ps in path.items():
        r = info[i]["row"]
        for j in range(1, len(ps)):
            f = j / len(ps)
            dr.line([at(*ps[j - 1][1:3]), at(*ps[j][1:3])], fill=col[i] + (int(50 + 190 * f),), width=(3, 6, 9)[r])
    for s in sorted(rows[-1], key=lambda s: -info[s[0]]["row"]):
        c = col[s[0]]
        dr.polygon([at(*q) for q in corners(s, info[s[0]])], fill=c + (110,), outline=c + (255,))
    im.resize((W, H), Image.LANCZOS).save(out)


if __name__ == "__main__":
    data = json.load(open(sys.argv[1]))
    measure(data)
    if len(sys.argv) > 2:
        draw(data, sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 20, float(sys.argv[4]) if len(sys.argv) > 4 else 32)
