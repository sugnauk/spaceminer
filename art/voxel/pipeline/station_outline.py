"""Straight walls for the inside of each great station: the stepped edge of its
plan (station_plans.py) as a few long sides, each level, upright or at 45
degrees, never anything between.

    python3 art/voxel/pipeline/station_outline.py [--png DIR]

Run it after station_plans.py when a station's body has changed. Writes
godot/src/stations/station_outline.gd: for each shape the corners of its deck in
whole tiles, clockwise. deck_slants.gd lays the floor and raises the walls to them.

The sides are the cheapest way round the plan: a corner costs TURN, and going
wide of the plan's own edge costs a point a tile for every tile it is off.
"""
import heapq
import os
import re
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "godot", "src", "stations")
TURN = 45.0
WIDE = 8                       # tiles a wall may stand outside the plan's edge
DIRS = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]


def masks():
    s = open(os.path.join(OUT, "station_plans.gd")).read()
    for m in re.finditer(r'^\t"(\w+)": \{.*?"rows": \[(.*?)\]', s, re.M):
        rows = re.findall(r'"([^"]*)"', m[2])
        yield m[1], np.array([[c not in " #" for c in r] for r in rows])


def away(a, most):
    """How far each corner of the grid is from the deck's edge: plus outside."""
    a = np.pad(a, most + 2)
    c = np.stack([a[1:, 1:], a[1:, :-1], a[:-1, 1:], a[:-1, :-1]])
    out = np.zeros(c.shape[1:])
    for full, sign in ((c.any(0), 1), (~c.all(0), -1)):
        g = full.copy()
        n = 0
        while n <= most + 1:
            out += np.where(g, 0, sign)
            p = np.pad(g, 1)
            g = p[1:-1, 1:-1] | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]
            if n % 2:
                g |= p[2:, 2:] | p[:-2, :-2] | p[2:, :-2] | p[:-2, 2:]
            n += 1
    return out, most + 1       # and where tile (0, 0) is in it


def outline(m):
    d, o = away(m, WIDE)
    H, W = d.shape
    ok = (d <= WIDE) & (d >= 0)      # never inside: what the plan has stays on the deck
    ok[:o + 1] = ok[:, :o + 1] = ok[o + m.shape[0]:] = ok[:, o + m.shape[1]:] = False
    cost = d + 0.02
    # a cut from the deck's top edge out: the way starts and ends on it
    top = np.array([np.argmax(c) if c.any() else 9999 for c in m.T])
    flat = max(range(5, m.shape[1] - 5), key=lambda x: (top[x] < 9999) * (sum(top[x + k] == top[x] for k in range(-5, 6)) * 100 - top[x]))
    x0 = flat + o
    floor = np.pad(m, WIDE + 4)
    at = lambda x, y: floor[y - o + WIDE + 4, x - o + WIDE + 4]

    def clear(x, y, k):
        """No floor on the outer side of this step (the left: the way runs clockwise)."""
        dx, dy = DIRS[k]
        if dx and dy:
            cx, cy = x + min(dx, 0), y + min(dy, 0)
            return not at(cx + dy, cy) and not at(cx, cy - dx)
        return not (at(x + min(dx, 0), y - (dx > 0)) if dx else at(x - (dy < 0), y + min(dy, 0)))
    best = None
    for y0 in range(top[flat] + o - 1, top[flat] + o + 2):
        if not ok[y0, x0]:
            continue
        start = (x0, y0, 0)
        far, came, q = {start: 0.0}, {}, [(0.0, start)]
        while q:
            c, s = heapq.heappop(q)
            if c > far[s] or best and c >= best[0]:
                continue
            x, y, k = s
            if (x, y) == (x0 - 1, y0) and k == 0 and s in came:
                way = [(x0, y0), (x, y)]
                while s in came:
                    s = came[s]
                    way.append(s[:2])
                best = (c, way[::-1])
                break
            for t in (0, 1, -1, 2, -2):
                k2 = (k + t) % 8
                x2, y2 = x + DIRS[k2][0], y + DIRS[k2][1]
                if not (0 <= x2 < W and 0 <= y2 < H and ok[y2, x2]) or not clear(x, y, k2) or (x2 < x0 <= x and y2 < o + top[flat] + 10):
                    continue
                n = c + cost[y2, x2] * (1.414 if k2 % 2 else 1) + (TURN if t else 0)
                if n < far.get((x2, y2, k2), 1e9):
                    far[(x2, y2, k2)] = n
                    came[(x2, y2, k2)] = s
                    heapq.heappush(q, (n, (x2, y2, k2)))
    way = [(x - o, y - o) for x, y in best[1]]
    way = [p for i, p in enumerate(way) if p != way[i - 1]]
    turn = lambda a, b, c: (b[0] - a[0], b[1] - a[1]) != (c[0] - b[0], c[1] - b[1])
    return [list(map(int, p)) for i, p in enumerate(way) if turn(way[i - 1], p, way[(i + 1) % len(way)])]


def main():
    a = sys.argv[1:]
    lines = []
    for key, m in masks():
        v = outline(m)
        print(key, len(v), "corners", v)
        lines.append('\t"%s": %s,\n' % (key, v))
        if "--png" in a:
            from PIL import Image, ImageDraw
            s, b = 8, 8
            im = Image.fromarray(np.where(np.pad(m, b), 200, 20).astype(np.uint8))
            im = im.resize((im.width * s, im.height * s), 0).convert("RGB")
            ImageDraw.Draw(im).line([((x + b) * s, (y + b) * s) for x, y in v + v[:1]], fill=(255, 60, 40), width=4)
            im.save(os.path.join(a[a.index("--png") + 1], "outline_%s.png" % key))
    with open(os.path.join(OUT, "station_outline.gd"), "w") as f:
        f.write("extends RefCounted\n## Written by art/voxel/pipeline/station_outline.py: don't edit by hand.\n"
                "## The corners of each great station's deck, in tiles, clockwise: its walls run\n## straight from one to the next, level, upright or at 45 degrees (deck_slants.gd).\nconst CORNERS := {\n" + "".join(lines) + "}\n")


if __name__ == "__main__":
    main()
