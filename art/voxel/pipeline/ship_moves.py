"""Galaxy at Large: WHAT MOVES INSIDE THE SHIPS. Doors that open, drawers that
slide, fans, drills, looms, clocks: this takes the moving part out of a
finished piece of furniture, voxel for voxel, and says how it moves. The game
draws and moves the parts (godot/src/stations/ship_moves.gd); the tables here
are all there is to write for a new one.

Run from the repo root, after a piece is rebuilt or a row is added:
    python3 art/voxel/pipeline/ship_moves.py [ships, makers or pieces...]

For a model NAME it writes NAME_bare (the piece without its parts, with what is
behind a door), NAME_m0, NAME_m1... (the parts), and its rows in
godot/ship_moves.json. The whole piece stays as it was, for every other place
that shows it (motherships, menus). Doors made with ship_cabin.door(), and the
machines of ship_decks_kit.py (lathe, pillar drill, grinder, press, hoist,
table saw), are found by themselves wherever a piece has one (HELPERS).

A part is a dict. Lengths are fine voxels, x east, y NORTH, z up, from the
piece's middle and foot, as in the scripts that draw it:

  cut    [region, ...] what to take out. A region is a box (x0, y0, z0, x1, y1,
         z1) or a cylinder ("x" | "y" | "z", u, v, r0, r1, from, to), u and v its
         middle across that axis in x, y, z order. "all": the whole piece
  only   [materials]: take nothing else.  skip: leave these
  make   or a model of its own: a function, its middle and foot at `pos`
  ink    [(box..., material)] painted on the part (a mark, so a wheel is seen to turn)
  fill   [(box..., material)] put into the piece once the part is out
  pv     the point it hangs or turns on (the middle of its foot if left out)
  on     the number of the part it hangs on; pv is still given in the piece
  keys   [[k, pitch, yaw, roll, dx, dy, dz], ...] over k 0 to 1, degrees and
         voxels, dy AFT (south); eased from key to key
  spin   [pitch, yaw, roll] degrees a second, on top
  drive  near   k runs to 1 for somebody standing at it, and back (doors)
         away   the same the other way round
         loop   k runs round and round for ever, once in `time` seconds
         work   as loop, but only while somebody stands at it
  time   seconds from 0 to 1 (0.35 for a door)
  reach  [x0, y0, x1, y1] where to stand for it (in front of the part, if left out)
  but    but not for whoever is this near the piece's own middle (sitting in it)
  sink   z under which nothing of it shows: it goes down into the piece
  ord    how much nearer than the piece it is drawn (0.1)
  fly    true: turns slowly in port, fast under way
  snd    the sound when it starts to open
"""
import importlib
import json
import multiprocessing
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import ship_cabin as C  # noqa: E402
import ship_decks_kit as KIT  # noqa: E402
import ship_decks as D  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402

M = V.M
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "ship_moves.json")

# ------------------------------------------------------------ what helpers drew

CALLS = []          # [helper, model, arguments...] of the piece being built


def _hook(name, home):
    was = getattr(home, name)

    def told(m, *a, **k):
        if name == "mirrored":
            r = was(m, *a, **k)
            for c in CALLS:
                if c[1] is m:
                    c[3]["flip"] = not c[3].get("flip", False)
            return r
        note = [name, m, a, dict(k)]
        if name == "door":                      # the face it is on, before it is drawn
            x0, x1, z0, z1 = a[1:5]
            i, z = int((x0 + x1) / 2 + m.cx), int((z0 + z1) / 2)
            col = np.nonzero(m.g[min(max(i, 0), m.sx - 1), :, min(z, m.sz - 1)])[0]
            note[3]["face"] = float(col[0] - m.cy) if len(col) else None
            note[3]["deep"] = int(len(col))
        CALLS.append(note)
        return was(m, *a, **k)
    told.__name__ = name
    return was, told


HOOKED = ("door", "lathe", "drillpress", "grinder", "press", "hoist", "tablesaw", "bench", "mirrored")


def hook():
    """Every script that draws ship furniture calls the listening helpers."""
    for n in D.MORE:
        mod = importlib.import_module(n)
        D.PIECES.update(mod.PIECES)
    mods = [C, KIT, D] + [importlib.import_module(n) for n in D.MORE]
    for name in HOOKED:
        home = {"door": C, "mirrored": D}.get(name, KIT)
        was, told = _hook(name, home)
        for m in mods:
            if getattr(m, name, None) is was:
                setattr(m, name, told)


# ------------------------------------------------------------ parts of helpers


def tray(w, d, h, mat, things, seed):
    """The box of a drawer, open on top, with something in it."""
    def make():
        m = model(w + 2, d + 2, h + 2)
        m.box(-w / 2, -d / 2, 0, w / 2, d / 2, 1, mat)
        for x in (-w / 2, w / 2 - 1):
            m.box(x, -d / 2, 0, x + 1, d / 2, h, mat)
        m.box(-w / 2, d / 2 - 1, 0, w / 2, d / 2, h, mat)
        rnd = np.random.RandomState(seed)
        x = -w / 2 + 1.0
        while x < w / 2 - 2:
            n = rnd.randint(2, 4)
            m.box(x, -d / 2 + 1, 1, min(x + n, w / 2 - 1), d / 2 - 1 - rnd.randint(0, 2), 2 + rnd.randint(0, max(1, h - 2)), things[rnd.randint(len(things))])
            x += n + rnd.randint(0, 2)
        return m
    return make


THINGS = ("red2", "ochre", "ivory", "teal2", "steel2", "blue2", "copper", "fabric_oat")


def p_door(m, a, k):
    """A cupboard: the leaf swings, a low one is a drawer and slides."""
    s, x0, x1, z0, z1 = a[:5]
    f = k.get("face")
    deep = min(k.get("deep", 0) - 3, 8)
    if f is None or deep < 3 or x1 - x0 < 6:
        return []
    w, h, mid = x1 - x0, z1 - z0, (x0 + x1) / 2.0
    seed = int(abs(x0 * 7 + z0 * 13)) % 97
    leaf = [(x0, f - 2, z0, x1, f + 1, z1)]
    dark = s["k2"]
    if h <= 9:
        inner = [(x0 + 1, f + 1, z0 + 1, x1 - 1, f + 1 + deep, z1 - 1, "empty"), (x0 + 1, f + deep, z0 + 1, x1 - 1, f + 1 + deep, z1 - 1, dark)]
        slide = min(deep - 1, 7)
        go = [[0.0], [1.0, 0, 0, 0, 0, slide]]
        return [dict(cut=leaf, fill=inner, keys=go, drive="near", time=0.4, ord=0.2, snd="drawer"),
                dict(make=tray(int(w - 2), deep - 1, int(min(h - 2, 5)), s["k"], THINGS, seed), pos=(mid, f + 1 + (deep - 1) / 2.0, z0 + 1), keys=go, drive="near", time=0.4, ord=0.15)]
    inner = [(x0 + 1, f + 1, z0 + 1, x1 - 1, f + 1 + deep, z1 - 1, "empty"), (x0 + 1, f + deep, z0 + 1, x1 - 1, f + 1 + deep, z1 - 1, dark)]
    rnd = np.random.RandomState(seed)
    for z in [z0 + 1] + ([z0 + 1 + h // 2] if h > 18 else []):      # shelves, and what is on them
        if z > z0 + 1:
            inner.append((x0 + 1, f + 2, z - 1, x1 - 1, f + 1 + deep, z, s["k"]))
        x = x0 + 2
        while x < x1 - 3:
            n = rnd.randint(2, 5)
            inner.append((x, f + 3, z, min(x + n, x1 - 2), f + deep, z + rnd.randint(3, max(4, min(h - 4, 10))), THINGS[rnd.randint(len(THINGS))]))
            x += n + rnd.randint(1, 3)
    return [dict(cut=leaf, fill=inner, pv=(x0 + 0.5, f, z0), keys=[[0.0], [0.8, 0, 112], [1.0, 0, 104]], drive="near", time=0.38, ord=0.2, snd="cupboard")]


def p_drill(m, a, k):
    x, y = a[:2]
    return [dict(cut=[("z", x, y - 3, 0, 2, 18, 31)], ink=[(x - 2, y - 5, 18, x, y - 3, 31, "gunmetal2")], pv=(x, y - 3, 18), spin=[0, 700, 0], drive="work", time=2.6,
                 keys=[[0.0], [0.35, 0, 0, 0, 0, 0, -1], [0.7, 0, 0, 0, 0, 0, -1], [1.0]], reach=[x - 14, y - 40, x + 14, y - 8]),
            dict(cut=[(x + 5, y - 9, 27, x + 13, y - 1, 36)], pv=(x + 5, y - 2, 35), keys=[[0.0], [0.35, 46], [0.7, 46], [1.0]], drive="work", time=2.6, ord=0.2, reach=[x - 14, y - 40, x + 14, y - 8])]


def p_grinder(m, a, k):
    x, y = a[:2]
    return [dict(cut=[("x", y, 20, 0, 5.4, x + s, x + s + 3)], ink=[(x + s - 1, y - 6, 19, x + s + 4, y, 21, "steel2")], pv=(x + s + 1.5, y, 20), spin=[900, 0, 0], drive="work", time=1.0,
                 reach=[x - 14, y - 40, x + 14, y - 4]) for s in (-8, 6)]


def p_lathe(m, a, k):
    x, y = a[:2]
    at = [x - 26, y - 42, x + 26, y - 6]
    return [dict(cut=[("x", y + 1, 23, 0, 5, x - 11, x + 15)], ink=[(x - 12, y - 5, 22, x - 7, y + 2, 24, "dark"), (x - 8, y - 2, 22.5, x + 16, y + 1, 24, "steel")], pv=(x + 2, y + 1, 23),
                 spin=[1000, 0, 0], drive="work", time=1.0, reach=at),
            dict(cut=[(x - 3, y - 7, 17, x + 4, y - 2, 21), (x - 1, y - 10, 19, x + 3, y - 6, 21)], keys=[[0.0, 0, 0, 0, -3], [0.8, 0, 0, 0, 8], [1.0, 0, 0, 0, -3]], drive="work", time=4.0, ord=0.2, reach=at)]


def p_press(m, a, k):
    x, y = a[:2]
    h = k.get("h", a[3] if len(a) > 3 else 50)
    down = -(h - 22 - 14)
    return [dict(cut=[("z", x, y, 0, 4.9, h - 20, h - 8), (x - 6, y - 5, h - 22, x + 6, y + 5, h - 19)], pv=(x, y, h - 22), drive="loop", time=5.0, ord=-0.05,
                 keys=[[0.0], [0.3], [0.42, 0, 0, 0, 0, 0, down], [0.56, 0, 0, 0, 0, 0, down], [0.8], [1.0]])]


def p_bench(m, a, k):
    """The two drawers of a workshop's bench."""
    x0, y0, x1 = a[0], a[1], a[2]
    dark = k.get("leg", a[6] if len(a) > 6 else "gunmetal2")
    out = []
    for z in (4, 9):
        q = [(x1 - 22, y0 + 3, z, x1 - 6, y0 + 9, z + 3, "empty"), (x1 - 22, y0 + 9, z, x1 - 6, y0 + 10, z + 3, "dark")]
        go = [[0.0], [1.0, 0, 0, 0, 0, 6]]
        out.append(dict(cut=[(x1 - 23, y0 - 2, z, x1 - 5, y0 + 3, z + 4)], fill=q, keys=go, drive="near", time=0.4 + z * 0.02, ord=0.2, snd="drawer"))
        out.append(dict(make=tray(15, 6, 3, dark, THINGS, z), pos=(x1 - 14, y0 + 6, z), keys=go, drive="near", time=0.4 + z * 0.02, ord=0.15))
    return out


def p_hoist(m, a, k):
    x, y = a[:2]
    h = k.get("h", 52)
    r = k.get("reach", a[4] if len(a) > 4 else 30)
    return [dict(cut=[(x + r - 2, y - 2, h - 18, x + r + 2, y + 2, h - 5)], pv=(x + r, y, h - 4), keys=[[0.0, 0, 0, -9], [0.5, 0, 0, 9], [1.0, 0, 0, -9]], drive="loop", time=3.4)]


def p_saw(m, a, k):
    x, y = a[:2]
    return [dict(cut=[(x - 1, y - 8, 15, x + 1, y + 12, 23)], only=["steel"], ink=[(x - 1, y - 8, 17, x + 1, y - 4, 19, "gunmetal2"), (x - 1, y + 4, 19, x + 1, y + 6, 23, "gunmetal2")], pv=(x, y + 2, 13), sink=15,
                 spin=[-1000, 0, 0], drive="work", time=1.0, reach=[x - 20, y - 46, x + 20, y - 12])]


HELPERS = {"door": p_door, "lathe": p_lathe, "drillpress": p_drill, "grinder": p_grinder, "press": p_press, "hoist": p_hoist, "tablesaw": p_saw, "bench": p_bench}


# ------------------------------------------------------------ taking them out


def region(m, r):
    x, y, z = np.broadcast_arrays(*m._grid())
    if isinstance(r[0], str):
        ax, u, v, r0, r1, a, b = r[:7]
        along, p, q = {"x": (x, y, z), "y": (y, x, z), "z": (z, x, y)}[ax]
        d = np.hypot(p - u, q - v)
        return (d >= r0) & (d <= r1) & (along >= a) & (along <= b)
    x0, y0, z0, x1, y1, z1 = r[:6]
    return (x >= x0) & (x <= x1) & (y >= y0) & (y <= y1) & (z >= z0) & (z <= z1)


def flipped(p):
    """A part of a piece that was mirrored after it was drawn."""
    def box(b):
        if isinstance(b[0], str):
            ax, u, v, r0, r1, a, c = b[:7]
            return ((ax, u, v, r0, r1, -c, -a) if ax == "x" else (ax, -u, v, r0, r1, a, c)) + tuple(b[7:])
        return (-b[3], b[1], b[2], -b[0]) + tuple(b[4:])
    q = dict(p)
    for k in ("cut", "ink", "fill"):
        if isinstance(q.get(k), list):
            q[k] = [box(b) for b in q[k]]
    for k in ("pv", "pos"):
        if k in q:
            q[k] = (-q[k][0],) + tuple(q[k][1:])
    if "reach" in q:
        a, b, c, d = q["reach"]
        q["reach"] = [-c, b, -a, d]
    q["keys"] = [[n[0]] + [(-v if i in (1, 2, 3) else v) for i, v in enumerate(n[1:])] for n in q.get("keys", [])]
    if "spin" in q:
        q["spin"] = [q["spin"][0], -q["spin"][1], -q["spin"][2]]
    return q


def write(m, name, src):
    m.extra["fine"] = 0.5
    m.book = src.book
    m.export(name, blend=False, preview=False)


def tight(m, mask, name, src, ink=()):
    """The voxels of a mask as a model of their own: (its middle x, y, foot z)."""
    g = np.where(mask, m.g, 0)
    for b in ink:
        q = region(m, b) & (g != 0)
        g[q] = M[b[-1]]
    i, j, k = np.nonzero(g)
    lo, hi = [int(v.min()) for v in (i, j, k)], [int(v.max()) + 1 for v in (i, j, k)]
    # an even size keeps the middle on a voxel edge, as the piece's own is
    for q, n in ((0, m.sx), (1, m.sy)):
        if (hi[q] - lo[q]) % 2:
            if hi[q] < n:
                hi[q] += 1
            else:
                lo[q] -= 1
    # and a layer of air on top: the shader takes a top that ends with its model for a wall in the shade
    p = model(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2] + 1)
    p.g[:, :, :-1] = g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
    write(p, name, src)
    return (lo[0] + hi[0]) / 2.0 - m.cx, (lo[1] + hi[1]) / 2.0 - m.cy, float(lo[2]), p


def r2(v):
    return round(float(v), 2)


def take(name, m, parts):
    """Writes the bare piece and its parts; returns the game's rows."""
    rows, clear, held = [], [], []
    base = m.g.copy()
    for n, p in enumerate(parts):
        nm = "%s_m%d" % (name, n)
        if "make" in p:
            q = p["make"]()
            if q.g[:, :, -1].any():              # air on top, as in tight()
                q.g = np.pad(q.g, ((0, 0), (0, 0), (0, 1)))
                q.sz += 1
            write(q, nm, m)
            mx, my, mz = p["pos"]
        else:
            if p["cut"] == "all":
                mask = m.g != 0
            else:
                mask = np.zeros(m.g.shape, bool)
                for r in p["cut"]:
                    mask |= region(m, r)
                mask &= m.g != 0
            for c in p.get("skip", ()):
                mask &= m.g != M[c]
            if "only" in p:
                mask &= np.isin(m.g, [M[c] for c in p["only"]])
            if not mask.any():
                print("  %s: part %d takes nothing" % (name, n))
                rows.append(None)
                held.append(None)
                continue
            mx, my, mz, q = tight(m, mask, nm, m, p.get("ink", ()))
            clear.append(mask)
            m.g = np.where(mask, 0, m.g).astype(base.dtype)       # the next part doesn't take it again
        pv = p.get("pv", (mx, my, mz))
        at = pv
        if "on" in p:
            h = held[p["on"]]
            at = (pv[0] - h[0], pv[1] - h[1], pv[2] - h[2])
        held.append(pv)
        keys = [[k[0]] + [r2(v) for v in k[1:]] for k in p.get("keys", [])]
        row = {"m": nm, "at": [r2(at[0]), r2(-at[1]), r2(at[2])], "pv": [r2(pv[0] - mx), r2(my - pv[1]), r2(pv[2] - mz)], "drive": p.get("drive", "loop")}
        if keys:
            row["keys"] = keys
        if row["drive"] in ("near", "away", "work"):
            x0, y0, x1, y1 = p.get("reach") or (mx - q.sx / 2.0 - 4, my - 44, mx + q.sx / 2.0 + 4, my + 4)
            row["reach"] = [r2(x0), r2(-y1), r2(x1), r2(-y0)]
        for k in ("spin", "time", "ord", "sink", "fly", "snd", "but"):
            if k in p:
                row[k] = p[k]
        if "on" in p:
            row["on"] = p["on"]
        rows.append(row)
    for p in parts:
        for b in p.get("fill", ()):
            q = region(m, b)
            m.g[q & ((base != 0) | (M[b[-1]] != 0))] = M[b[-1]]
    if any(r is None for r in rows):
        rows = [r for r in rows if r]
    bare = bool(clear) or any(p.get("fill") for p in parts)
    if bare:
        write(m, name + "_bare", m)
    return {"bare": bare, "parts": rows}


def found(m):
    """What the helpers drew in this model."""
    out = []
    for name, on, a, k in CALLS:
        if on is not m or name not in HELPERS:
            continue
        k = dict(k)
        flip = k.pop("flip", False)
        for p in HELPERS[name](m, a, k):
            out.append(flipped(p) if flip else p)
    return out


# ------------------------------------------------------------ the tables


from ship_moves_ships import SHIPS  # noqa: E402
from ship_moves_table import CABIN, vent  # noqa: E402


# the machines that stand alone, which no listening helper drew
SOLO = {"lathe": p_lathe, "drill": p_drill, "press": p_press, "press_b": lambda m, a, k: p_press(m, a, {"h": 46}), "grinder": p_grinder, "saw": p_saw,
        "hoist": lambda m, a, k: p_hoist(m, (-14, 0), k)}


def pieces():
    """model name: [how to build it, its own rows]"""
    out = {}
    for b, s in C.S.items():
        for p, rows in CABIN.items():
            out["vx_sc_%s_%s" % (b, p)] = (C.MODELS["vx_sc_%s_%s" % (b, p)], rows(s) if callable(rows) else rows)
    for ship, ps in D.PIECES.items():
        for p, f in ps.items():
            out["vx_sk_%s_%s" % (ship, p)] = (f, SHIPS.get(ship, {}).get(p, []) + (SOLO[p](None, (0, 0), {}) if ship == "large" and p in SOLO else []))
    return out


def one(name):
    f, rows = EVERY[name]
    CALLS.clear()
    m = f()
    parts = list(rows) + found(m)
    return name, take(name, m, parts) if parts else None


EVERY = {}


def main():
    want = sys.argv[1:]
    hook()
    EVERY.update(pieces())
    for ship, ps in SHIPS.items():
        for p in ps:
            if "vx_sk_%s_%s" % (ship, p) not in EVERY:
                sys.exit("no piece %s of %s" % (p, ship))
    for b, s in C.S.items():
        if not want or b in want or "vent" in want:
            v = vent(s)
            if b in ("ths", "oru"):
                v = C.thessil(v) if b == "ths" else C.oruun(v)
            v.export("vx_sm_vent_" + b, blend=False, preview=False)
    table = json.load(open(OUT)) if want and os.path.exists(OUT) else {}
    names = [n for n in EVERY if not want or n in want or n.split("_", 3)[2] in want or n.split("_", 3)[3] in want]
    with multiprocessing.get_context("fork").Pool() as pool:
        for name, got in pool.imap_unordered(one, names, 4):
            table.pop(name, None)
            if got:
                table[name] = got
    with open(OUT, "w") as fh:
        fh.write("{\n" + ",\n".join("%s: %s" % (json.dumps(k), json.dumps(table[k], separators=(",", ":"))) for k in sorted(table)) + "\n}\n")
    print(len(table), "pieces,", sum(len(v["parts"]) for v in table.values()), "parts")


if __name__ == "__main__":
    main()
