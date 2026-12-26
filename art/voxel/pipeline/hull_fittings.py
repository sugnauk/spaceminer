"""Hull fittings: the parts you fit to a ship, drawn on its voxel hull in flight.
The fixed guns are in ship_guns.py.

  vx_fit_housing_*, vx_fit_barrel_*  the same turret without its barrels, and one barrel
  vx_fit_turret_s/m/l/xl  crewed turrets (the hull's "turrets" list): a ring,
                          an armoured housing and twin barrels; the game turns
                          them to track the fight
  vx_fit_rad_a/b/c        radiator wings from the fitted cooling (passive
                          radiators, sinks and loops, cryo and better)
  vx_fit_dish_a/b/c       sensor mast from the fitted scanner (basic sensor,
                          mid-range scanners, deep and quantum arrays)

Every model faces +x with its pivot at the grid centre. Radiator fins reach
out to -y (the hull's starboard side; the game turns the port wing round).
Anchors (game px): tip = barrel mouths.

Mount points: `--mounts` reads every exported hull (godot/assets/voxel/
vx_ship_*.png + .json), finds flat spots on its top surface clear of the
hull's own fittings (cockpit, mining heads, engines, cargo pods, door), and
writes them into the hull's manifest as anchors with a third value, the hull
height under the spot (game px):

  fit_gun     forward flank spots, in mirrored pairs, then a spine spot
  fit_turret  dorsal spots, high and spread out, centre first then pairs
  fit_rad     a pair of rear flank spots at the hull's edge
  fit_dish    one raised dorsal spot behind the cockpit

The hull scripts rewrite the manifests, so run `--mounts` again after
rebuilding any hull (names after it limit it to those hulls).

Run: python3 art/voxel/pipeline/hull_fittings.py [--fast] [--mounts] [names...]
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
from fine_kit import Hull  # noqa: E402

# ------------------------------------------------------------------ models

F = 0.5                       # fine voxels, like the hulls (fine_kit.py)


TURRET = {"s": (4.2, 6, 0.8), "m": (5.2, 8, 1.0), "l": (6.4, 10, 1.3), "xl": (7.8, 13, 1.6)}


def turret(size, part=""):
    """Turret: a toothed traverse ring, a wedge-fronted armoured housing with
    a paint band and trimmed roof, a lit gunner's sight and twin barrels.
    part: "body" leaves the barrels off, "barrel" is one of them alone on the
    middle line, so the game can throw them back in turn (hull_fit.gd)."""
    r, ln, br = TURRET[size]
    m = Hull(int(r * 2 + ln + 6), int(r * 2 + 4), int(r + 6), F)
    zc, y0 = 2 + r * 0.32, 0.0 if part == "barrel" else r * 0.3
    if part != "barrel":
        house(m, r, br, zc)
    x0, x1 = r * 0.5, r * 0.5 + ln
    if part != "body":
        barrels(m, x0, x1, y0, zc, br, ln)
    for s in (1, -1):
        m.anchor("tip", x1, s * y0)
    return m


def barrels(m, x0, x1, y0, zc, br, ln):
    m.tube((x0, y0, zc), (x1, y0, zc), br * 0.8, "gunmetal")
    m.tube((x0, y0, zc), (x0 + ln * 0.45, y0, zc), br + 0.15, "steel")
    m.tube((x0 + ln * 0.55, y0, zc), (x0 + ln * 0.55 + 0.6, y0, zc), br + 0.2, "steel2")
    m.tube((x1 - 1.8, y0, zc), (x1, y0, zc), br + 0.35, "gunmetal2")
    m.tube((x1 - 1.1, y0, zc), (x1 - 0.6, y0, zc), br + 0.35, "dark")


def house(m, r, br, zc):
    rad = np.hypot(m.X, m.Y)
    ang = np.arctan2(m.Y, m.X)
    m.fill((rad <= r) & (m.Z < 1), "gunmetal2")
    m.fill((rad <= r) & (rad > r - 0.8) & (m.Z < 1) & (np.mod(np.floor(ang * r / 0.9), 2) == 0), "steel2")
    m.fill((rad <= r - 0.7) & (m.Z < 2), "gunmetal")
    q = r - 0.5
    top = 2.0 + r * 0.62
    shape = [(q * 0.95, 0), (q * 0.95, q * 0.42), (q * 0.45, q * 0.85), (-q * 0.55, q * 0.85), (-q * 0.95, q * 0.5), (-q * 0.95, 0)]
    d = m.dist(shape)
    slope = np.minimum(top, top + 0.6 - np.maximum(m.x2 - q * 0.2, 0) * 0.45)
    m.prism(shape, 2.0, slope, "white", bevel=1.1, trim="white2", tw=0.7)
    m.paint((m.Z > 2.4) & (m.Z < 3.5), "orange", only=("white", "white2"))
    m.ink((d > 1.4) & (m.x2 < -q * 0.35) & (np.mod(np.floor(m.x2 / 0.5), 2) == 0), "gunmetal2")
    # gunner's sight, lit, on the port shoulder
    sx, sy = -r * 0.1, r * 0.34
    box = (np.abs(m.X - sx) < r * 0.24) & (np.abs(m.Y - sy) < r * 0.18)
    m.fill(box & (m.Z > top - 1) & (m.Z < top + 1.4), "gunmetal")
    m.fill(box & (m.X > sx + r * 0.24 - 0.5) & (m.Z > top + 0.2) & (m.Z < top + 1.1), "cyan")
    m.fill((m.X > r * 0.3) & (m.X < r * 0.86) & (m.AY < r * 0.58) & (m.Z > 2) & (m.Z < zc + br + 0.6), "gunmetal2")


RAD = {"a": (3, 5, 3.0), "b": (4, 7, 4.0), "c": (5, 9, 5.0)}


def radiator(tier):
    """Radiator wing: a root block on the hull, coolant pipes running out and
    thin framed fins standing up off them, their outer corners cut away. Tier
    c adds a second pipe and lit coolant lamps. The fins are the "radiator"
    material the shader heats with the ship's heat (tint.b)."""
    n, reach, fh = RAD[tier]
    span = n * 2 + 1
    m = Hull(span + 4, reach * 2 + 8, int(fh + 5), F)
    m.fill((np.abs(m.X) < 2) & (m.AY < 1.6) & (m.Z < 3), "gunmetal")
    m.fill((np.abs(m.X) < 1.5) & (m.AY < 1.1) & (m.Z > 3) & (m.Z < 3.6), "orange")
    out = -m.Y                                   # reach out to starboard
    for px in ((0.0,) if tier != "c" else (-1.0, 1.0)):
        m.fill((np.hypot(m.X - px, m.Z - 1.6) < 0.75) & (out > 0) & (out < reach + 2.6), "pipe")
    for k in range(n):
        x0 = -span / 2.0 + 0.5 + k * 2
        zt = fh + 1.7 - np.maximum(out - (reach + 0.6), 0) * 0.9
        fin = (np.abs(m.X - x0) < 0.55) & (out > 1.5) & (out < reach + 3) & (m.Z > 0.5) & (m.Z < zt)
        m.fill(fin, "radiator")
        m.fill(fin & ((m.Z > zt - 0.5) | (out > reach + 2.5) | (out < 2.0)), "gunmetal2")
    if tier == "c":
        for x0 in (-span / 2.0 + 0.5, -span / 2.0 + 0.5 + (n - 1) * 2):
            m.fill((np.abs(m.X - x0) < 0.55) & (np.abs(out - reach - 0.4) < 0.5) & (np.abs(m.Z - fh - 1.9) < 0.3), "cyan")
    return m


DISH = {"a": (2.0, 3), "b": (3.0, 4), "c": (4.2, 5)}


def dish(tier):
    """Sensor mast: a base plate, a jointed mast and a thin-walled dish tilted
    up and forward with a feed horn on struts. Tier c adds a second, smaller
    dish and a lit emitter."""
    r, mast = DISH[tier]
    m = Hull(int(r * 2 + 6), int(r * 2 + 6), int(mast + r * 2 + 4), F)
    m.tube((0, 0, 0), (0, 0, 1), 2.1, "gunmetal", yside=False)
    m.tube((0, 0, 0.9), (0, 0, 1.5), 1.5, "orange", yside=False)
    m.tube((0, 0, 1), (0, 0, mast + 0.6), 0.75, "steel", yside=False)
    zc = mast + r * 0.7
    a = math.radians(40)
    nx, nz = math.sin(a), math.cos(a)
    along = m.X * nx + (m.Z - zc) * nz
    rad = np.sqrt(np.maximum(m.X ** 2 + m.Y ** 2 + (m.Z - zc) ** 2 - along ** 2, 0))
    bowl = along - rad ** 2 / (3.4 * r)
    m.fill((rad <= r + 0.2) & (np.abs(bowl) <= 0.5), "white2")
    m.fill((rad <= r - 0.3) & (bowl > 0) & (bowl <= 0.5), "white")
    m.fill((rad <= r + 0.2) & (rad > r - 0.4) & (np.abs(bowl) <= 0.6), "steel2")
    m.fill((rad <= 0.45) & (along > 0) & (along < r * 0.9), "gunmetal2")
    m.fill((rad <= 0.75) & (np.abs(along - r * 0.9) < 0.5), "lamp_red" if tier != "c" else "cyan")
    if tier == "c":
        ex, ey = -r * 0.9, r * 0.9
        m.tube((ex, ey, 0), (ex, ey, mast * 0.6 + 1), 0.6, "steel", yside=False)
        m.ellipsoid((ex, ey, mast * 0.6 + 1.5), (1.5, 1.5, 0.8), "white2")
        m.ellipsoid((ex, ey, mast * 0.6 + 2.3), (0.6, 0.6, 0.6), "lamp_green")
    return m


MODELS = {}
for _s in TURRET:
    MODELS["vx_fit_turret_" + _s] = (lambda s: lambda: turret(s))(_s)
    MODELS["vx_fit_housing_" + _s] = (lambda s: lambda: turret(s, "body"))(_s)
    MODELS["vx_fit_barrel_" + _s] = (lambda s: lambda: turret(s, "barrel"))(_s)
for _t in RAD:
    MODELS["vx_fit_rad_" + _t] = (lambda t: lambda: radiator(t))(_t)
for _t in DISH:
    MODELS["vx_fit_dish_" + _t] = (lambda t: lambda: dish(t))(_t)

# ------------------------------------------------------------------ mounts

# footprint radius (voxels) each kind needs clear and flat under it
FOOT = {"fit_gun": 2.0, "fit_turret": 4.0, "fit_rad": 2.0, "fit_dish": 2.0}
# keep-out radius (voxels) round the hull's own anchors
AVOID = {"seat": 9, "muzzle": 7, "engine": 7, "door": 5, "cargo": 6, "tractor": 3}


def hull_maps(name):
    from PIL import Image
    man = json.load(open(os.path.join(V.OUT, name + ".json")))
    img = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")))
    w = int(man["w"])
    hmap = img[:, :w, 0].astype(int)
    f = float(man.get("fine", 1.0))
    if f != 1.0:
        # a finer hull: its heights on the old one-unit grid
        nh, nw = int(round(hmap.shape[0] * f)), int(round(w * f))
        r = np.clip(((np.arange(nh) + 0.5) / f).astype(int), 0, hmap.shape[0] - 1)
        c = np.clip(((np.arange(nw) + 0.5) / f).astype(int), 0, w - 1)
        hmap = np.rint(hmap[np.ix_(r, c)] * f).astype(int)
    return man, hmap


def to_px(c, r, w, h):
    return round((c + 0.5 - w / 2.0) * V.VOXEL, 2), round((r + 0.5 - h / 2.0) * V.VOXEL, 2)


def find_mounts(man, hmap, need):
    h, w = hmap.shape
    solid = hmap > 0
    cols = np.where(solid.any(axis=0))[0]
    x0, x1 = cols.min(), cols.max()
    cx = (x0 + x1) / 2.0
    half = (x1 - x0) / 2.0
    cy = h / 2.0 - 0.5
    rr, cc = np.mgrid[0:h, 0:w]
    blocked = np.zeros_like(solid)
    for key, rad in AVOID.items():
        for a in man["anchors"].get(key, []):
            c = a[0] / V.VOXEL + w / 2.0 - 0.5
            r = a[1] / V.VOXEL + h / 2.0 - 0.5
            blocked |= (rr - r) ** 2 + (cc - c) ** 2 <= rad * rad
    taken = []

    def spot_ok(r, c, foot, flat):
        R = int(math.ceil(foot))
        if r - R < 0 or c - R < 0 or r + R >= h or c + R >= w:
            return None
        win = hmap[r - R:r + R + 1, c - R:c + R + 1]
        disk = (np.mgrid[-R:R + 1, -R:R + 1] ** 2).sum(axis=0) <= foot * foot
        vals = win[disk]
        if (vals <= 0).any() or blocked[r, c]:
            return None
        if vals.max() - vals.min() > flat:
            return None
        return int(vals.max())

    def clear(r, c, sep):
        return all((r - tr) ** 2 + (c - tc) ** 2 >= sep * sep for tr, tc in taken)

    def best(kind, score, xlo, xhi, flat, sep, ylo=0.0, yhi=1.0):
        # hulls carry greebles; accept a rougher patch when no smooth one is free
        for f in (flat, flat + 1, flat + 3, flat + 6):
            t = _best(kind, score, xlo, xhi, f, sep, ylo, yhi)
            if t:
                return t
        return None

    def _best(kind, score, xlo, xhi, flat, sep, ylo, yhi):
        foot = FOOT[kind]
        top = None
        for c in range(int(cx + xlo * half), int(cx + xhi * half) + 1):
            for r in range(h):
                dy = abs(r - cy) / max(1.0, h / 2.0)
                if r > cy or dy < ylo or dy > yhi:
                    continue        # search the port half (image top); pairs mirror it
                z = spot_ok(r, c, foot, flat)
                if z is None or not clear(r, c, sep):
                    continue
                mr = int(round(2 * cy - r))
                if abs(mr - r) > 1:
                    zm = spot_ok(mr, c, foot, flat)
                    if zm is None or not clear(mr, c, sep):
                        continue
                    z = max(z, zm)
                s = score(r, c, z)
                if top is None or s > top[0]:
                    top = (s, r, c, z)
        return top

    def add(out, kind, t, pair=True):
        _s, r, c, z = t
        rows = [r]
        mr = int(round(2 * cy - r))
        if pair and abs(mr - r) > 1:
            rows = [mr, r]          # starboard first, then port
        for rw in rows:
            taken.append((rw, c))
            px, py = to_px(c, rw, w, h)
            out.setdefault(kind, []).append([px, py, round(z * V.VOXEL, 2)])

    out = {}
    nt, ng = len(need["turrets"]), len(need["guns"])
    if nt:
        FOOT["fit_turret"] = max(TURRET[sz.lower()][0] for sz in need["turrets"]) - 0.5
    # turrets: an odd one on a high central spot, the rest in pairs out on the shoulders
    if nt % 2:
        t = best("fit_turret", lambda r, c, z: z * 2 - abs(c - cx) * 0.15, -0.55, 0.45, 2, FOOT["fit_turret"] * 2 + 1, 0.0, 0.08)
        # a hull whose back is all hatches or cargo has its pad nearer one end
        t = t or best("fit_turret", lambda r, c, z: z * 2 - abs(c - cx) * 0.15, -0.8, 0.7, 2, FOOT["fit_turret"] * 2 + 1, 0.0, 0.08)
        if t:
            add(out, "fit_turret", t, pair=False)
    for _ in range(nt // 2):
        t = best("fit_turret", lambda r, c, z: z * 2 + abs(r - cy) * 0.3 - abs(c - cx) * 0.05, -0.65, 0.55, 2, FOOT["fit_turret"] * 2 + 1, 0.1, 0.85)
        if t:
            add(out, "fit_turret", t)
    # fixed guns: forward flank pairs as far out as the hull allows, an odd one on the spine
    for _ in range(ng // 2):
        t = best("fit_gun", lambda r, c, z: abs(r - cy) * 1.0 + (c - cx) * 0.25 + z * 0.2, -0.15, 0.6, 2, 6, 0.15, need.get("reach", 0.95))
        if t:
            add(out, "fit_gun", t)
    if ng % 2:
        t = best("fit_gun", lambda r, c, z: z + (c - cx) * 0.2, -0.3, 0.55, 2, 6, 0.0, 0.06)
        if t:
            add(out, "fit_gun", t, pair=False)
    # radiators: the rear flanks, right at the edge so the fins reach out into space
    t = best("fit_rad", lambda r, c, z: abs(r - cy) * 1.5 - (c - cx) * 0.4, -0.9, -0.1, 3, 5, 0.2, 1.0)
    if t:
        add(out, "fit_rad", t)
    # sensor mast: raised, near the centreline, behind the cockpit
    t = best("fit_dish", lambda r, c, z: z * 2 - abs(r - cy) * 0.5 - abs(c - (cx - 0.15 * half)) * 0.1, -0.7, 0.35, 3, 6, 0.0, 0.35)
    if t:
        add(out, "fit_dish", t, pair=False)
    return out


# how far out (share of the half beam) the fixed guns may sit on a flying wing
# or a slim swept hull; everywhere else they go as far out as they can
# ships whose turrets are a ring of their own guns (the "tips" of a moving
# part): nothing else is bolted on for them
OWN_RING = ("castellan", "palatine")
REACH = {"nocturne": 0.5, "duskwing": 0.4, "strix": 0.6, "flint": 0.45}

# hulls with their guns lying on the faces: the guns you fit lie there too,
# this far (px) behind the mouths drawn on the hull
LAID = {"merlin": 9, "goshawk": 12, "gyrfalcon": 17, "buckler": 9, "mace": 13, "claymore": 24}
# (and nothing breaks their outline: their heat goes out under the plates, and
# what they carry stays inside: no pods)
# pads drawn for the turrets of a hull without moving parts (px; the others
# have theirs in ship_parts.PADS)
PADS = {"goshawk": [(-18, 0)], "claymore": [(-16.4, 24.6), (-16.4, -24.6), (-63.2, 24.6), (-63.2, -24.6)],
        "margrave": [(12, 24), (12, -24), (-21.9, 33), (-21.9, -33)], "turbot": [(-6, 0)]}
# a hull drawn round its one gun: nothing more is bolted on for it
DRAWN = ("margrave",)


def hull_needs():
    """Combat guns (mining mounts left out) and turrets per hull key, from content.json."""
    db = json.load(open(os.path.join(V.REPO, "godot", "content.json")))
    out = {}
    for hl in db["HULLS"]:
        out[hl["key"]] = {"guns": [g for g in hl.get("guns", []) if not g.endswith("m")],
                          "turrets": [] if hl["key"] in OWN_RING else list(hl.get("turrets", [])),
                          "reach": REACH.get(hl["key"], 0.95)}
        for k, less in enumerate(hl.get("stages", [])):          # a ship built up step by step (fine_cruiser.py)
            out["%s_%d" % (hl["key"], k)] = dict(out[hl["key"]], guns=[g for g in less.get("guns", hl.get("guns", [])) if not g.endswith("m")])
    return out


def on_top(hmap, x, y):
    """A mount at a place in game px, at the hull's height there."""
    h, w = hmap.shape
    return [round(x, 2), round(y, 2), round(float(hmap[int(y / V.VOXEL + h / 2), int(x / V.VOXEL + w / 2)]) * V.VOXEL, 2)]


def write_mounts(only=()):
    """Mount points for every hull, or just the named ones."""
    import glob
    needs = hull_needs()
    for path in sorted(glob.glob(os.path.join(V.OUT, "vx_ship_*.json"))):
        name = os.path.basename(path)[:-5]
        if only and name not in only:
            continue
        if name.endswith("_bare"):
            continue
        man, hmap = hull_maps(name)
        if os.path.exists(path[:-5] + "_bare.json"):        # nothing is bolted to a part that moves
            hmap = np.where(hull_maps(name + "_bare")[1] == hmap, hmap, 0)
        for k in list(man["anchors"]):
            if k.startswith("fit_"):
                del man["anchors"][k]
        key = name[len("vx_ship_"):]
        need = needs.get(key, {"guns": [], "turrets": []})
        found = find_mounts(man, hmap, need)
        if key in LAID:
            found["fit_gun"] = [on_top(hmap, x - LAID[key], y) for x, y, *_ in man["anchors"]["muzzle"][:len(need["guns"])]]
            found.pop("fit_rad", None)
            man["anchors"].pop("cargo", None)
        if key in DRAWN:
            found.pop("fit_gun", None)
        if key in PADS:
            found["fit_turret"] = [on_top(hmap, x, y) for x, y in PADS[key]]
        man["anchors"].update(found)
        with open(path, "w") as f:
            json.dump(man, f, indent=1)
        short = key not in DRAWN and len(found.get("fit_gun", [])) < len(need["guns"]) or len(found.get("fit_turret", [])) < len(need["turrets"])
        print("%-24s %s%s" % (name, {k: len(a) for k, a in found.items()}, "  SHORT" if short else ""))
    import rcs                   # and the steering jets on the same hulls
    names = [n for n in rcs.ships() if n.startswith("vx_ship_") and (not only or n in only)]
    if names:
        rcs.write_places(names)


def main(args):
    if "--mounts" in args:
        write_mounts([a for a in args if not a.startswith("--")])
        return
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print("%-20s %dx%dx%d, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, m.heights().max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
