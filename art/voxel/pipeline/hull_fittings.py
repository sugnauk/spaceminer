"""Hull fittings: the parts you fit to a ship, drawn on its voxel hull in flight.

  vx_fit_gun_s/m/l/xl     fixed combat guns (the hull's "guns" list, mining
                          mounts excluded), by gun size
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
rebuilding any hull.

Run: python3 art/voxel/pipeline/hull_fittings.py [--fast] [--mounts] [names...]
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
import kit_ships as K  # noqa: E402
from kit_hulls import blk  # noqa: E402

# ------------------------------------------------------------------ models

GUN = {"s": (9, 1.0, 3), "m": (11, 1.3, 4), "l": (13, 1.6, 5), "xl": (16, 2.0, 6)}


def gun(size):
    """Fixed gun: a low armoured cradle bolted to the hull, a breech block
    and a long barrel with a muzzle brake. Bigger guns get twin barrels."""
    ln, r, w = GUN[size]
    m = V.Model(ln * 2 + 4, w * 2 + 4, int(r * 2 + 6))
    hw = w / 2.0
    # cradle: gunmetal plate with an orange safety band (takes the paint)
    blk(m, -ln * 0.45, ln * 0.15, -hw - 0.5, hw + 0.5, 0, 1, "gunmetal")
    blk(m, -ln * 0.45, -ln * 0.3, -hw - 0.5, hw + 0.5, 1, 2, "orange")
    # breech block
    blk(m, -ln * 0.4, ln * 0.05, -hw, hw, 1, 2 + r * 2, "gunmetal2")
    blk(m, -ln * 0.35, 0, -hw + 0.5, hw - 0.5, 2 + r * 2, 2.6 + r * 2, "steel2")
    K.v(m, -ln * 0.4 + 0.5, hw - 0.5, int(1 + r * 2), "hazard_k")
    zc = 1.5 + r
    ys = (0.0,) if size in ("s", "m") else (-r * 0.9, r * 0.9)
    for y in ys:
        rr = r if len(ys) == 1 else r * 0.75
        m.cylinder((0, y, zc), rr, ln * 0.85, "x", "steel")
        # cooling rings and a muzzle brake
        m.cylinder((ln * 0.25, y, zc), rr + 0.4, 0.8, "x", "gunmetal")
        m.cylinder((ln * 0.85 - 1.2, y, zc), rr + 0.5, 1.2, "x", "gunmetal2")
        m.cylinder((ln * 0.85, y, zc), max(0.5, rr - 0.4), 0.5, "x", "dark")
        m.anchor("tip", ln * 0.85 + 0.5, y)
    return m


TURRET = {"s": (4.2, 6, 0.8), "m": (5.2, 8, 1.0), "l": (6.4, 10, 1.3), "xl": (7.8, 13, 1.6)}


def turret(size):
    """Turret: a gunmetal traverse ring, a sloped armoured housing in white
    with an orange band, a gunner's sight and twin barrels."""
    r, ln, br = TURRET[size]
    m = V.Model(int(r * 2 + ln + 6), int(r * 2 + 4), int(r + 6))
    m.cylinder((0, 0, 0), r, 1.0, "z", "gunmetal")
    m.cylinder((0, 0, 1), r - 0.3, 1.0, "z", "gunmetal2")
    # housing: a squashed dome, flattened on top, front cut back a little
    m.ellipsoid((-0.4, 0, 2), (r - 0.6, r - 1.0, r * 0.62), "white", only_empty=True)
    x, y, z = m._grid()
    m.fill((z > 2 + r * 0.5) & (x == x) & (y == y), 0)
    m.fill((z >= 2) & (z < 3) & ((x + 0.4) ** 2 + y ** 2 <= (r - 0.6) ** 2), V.M["orange"], only_solid=True)
    # roof plate and a gunner's sight block with a glowing slit
    top = int(2 + r * 0.5)
    blk(m, -r * 0.5, r * 0.25, -r * 0.45, r * 0.45, top - 1, top, "white2")
    blk(m, -r * 0.35, r * 0.05, r * 0.15, r * 0.5, top, top + 1, "gunmetal")
    K.v(m, r * 0.05 - 0.5, r * 0.3, top, "lamp_amber")
    # mantlet and twin barrels
    zc = 2 + r * 0.32
    blk(m, r * 0.3, r * 0.75, -r * 0.55, r * 0.55, 2, zc + br + 1, "gunmetal2")
    for s in (1, -1):
        y0 = s * r * 0.3
        m.cylinder((r * 0.5, y0, zc), br, ln, "x", "steel")
        m.cylinder((r * 0.5 + ln * 0.45, y0, zc), br + 0.35, 0.8, "x", "gunmetal")
        m.cylinder((r * 0.5 + ln - 1, y0, zc), br + 0.4, 1.0, "x", "gunmetal2")
        m.anchor("tip", r * 0.5 + ln, y0)
    return m


RAD = {"a": (3, 5, 3.0), "b": (4, 7, 4.0), "c": (5, 9, 5.0)}


def radiator(tier):
    """Radiator wing: a root block on the hull, a coolant pipe running out and
    a row of fins standing up off it. Tier c adds a second pipe and lit
    coolant lamps. The fins are the "radiator" material the shader heats
    with the ship's heat (tint.b)."""
    n, reach, fh = RAD[tier]
    span = n * 2 + 1
    m = V.Model(span + 4, reach * 2 + 8, int(fh + 5))
    blk(m, -2, 2, -1.5, 1.5, 0, 3, "gunmetal")
    blk(m, -1.5, 1.5, -1, 1, 3, 3.6, "orange")
    pipes = (0.0,) if tier != "c" else (-1.0, 1.0)
    for px in pipes:
        m.cylinder((px, 0, 1.5), 0.7, reach + 1.5, "y", "pipe")
    # in voxlib y is port; reach out to -y (starboard) by mirroring after build
    for k in range(n):
        x0 = -span / 2.0 + 0.5 + k * 2
        blk(m, x0 - 0.5, x0 + 0.5, 1.5, reach + 2, 0.5, fh + 1.5, "radiator")
        blk(m, x0 - 0.5, x0 + 0.5, reach + 2, reach + 3, 0.5, fh + 2, "gunmetal2")
    if tier == "c":
        K.v(m, -span / 2.0 + 0.5, reach + 2, int(fh + 2), "cyan")
        K.v(m, span / 2.0 - 1.5, reach + 2, int(fh + 2), "cyan")
    m.g = m.g[:, ::-1, :].copy()
    return m


DISH = {"a": (2.0, 3), "b": (3.0, 4), "c": (4.2, 5)}


def dish(tier):
    """Sensor mast: a base plate, a mast and a dish tilted up and forward with
    a feed horn. Tier c adds a second, smaller dish and a lit emitter."""
    r, mast = DISH[tier]
    m = V.Model(int(r * 2 + 6), int(r * 2 + 6), int(mast + r * 2 + 4))
    m.cylinder((0, 0, 0), 2.0, 1.0, "z", "gunmetal")
    m.cylinder((0, 0, 1), 0.9, mast, "z", "steel")
    K.v(m, 0, 0, 1, "orange")
    zc = mast + r
    x, y, z = m._grid()
    # dish: a shallow bowl facing up and forward (+x), 40 degrees off vertical
    a = math.radians(40)
    nx, nz = math.sin(a), math.cos(a)
    px, pz = x - 0.0, z - zc
    along = px * nx + pz * nz
    rad2 = px ** 2 + y ** 2 + pz ** 2 - along ** 2
    bowl = along - (rad2 / (4.0 * r)) - 0.0
    m.fill((rad2 <= r * r) & (np.abs(bowl) <= 0.6), V.M["white2"])
    m.fill((rad2 <= (r * 0.35) ** 2) & (np.abs(bowl) <= 0.6), V.M["white"])
    # feed horn on a strut
    hx, hz = nx * r * 0.9, zc + nz * r * 0.9
    m.cylinder((hx, 0, hz), 0.6, 1.0, "z", "gunmetal2")
    K.v(m, hx, 0, int(hz + 1), "lamp_red" if tier != "c" else "cyan")
    if tier == "c":
        m.cylinder((-r * 0.9, r * 0.9, 1), 0.6, mast * 0.6, "z", "steel")
        m.ellipsoid((-r * 0.9, r * 0.9, mast * 0.6 + 1.5), (1.4, 1.4, 0.7), "white2")
        K.v(m, -r * 0.9, r * 0.9, int(mast * 0.6 + 2), "lamp_green")
    return m


MODELS = {}
for _s in GUN:
    MODELS["vx_fit_gun_" + _s] = (lambda s: lambda: gun(s))(_s)
for _s in TURRET:
    MODELS["vx_fit_turret_" + _s] = (lambda s: lambda: turret(s))(_s)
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
    return man, img[:, :w, 0].astype(int)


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
        if t:
            add(out, "fit_turret", t, pair=False)
    for _ in range(nt // 2):
        t = best("fit_turret", lambda r, c, z: z * 2 + abs(r - cy) * 0.3 - abs(c - cx) * 0.05, -0.65, 0.55, 2, FOOT["fit_turret"] * 2 + 1, 0.1, 0.85)
        if t:
            add(out, "fit_turret", t)
    # fixed guns: forward flank pairs as far out as the hull allows, an odd one on the spine
    for _ in range(ng // 2):
        t = best("fit_gun", lambda r, c, z: abs(r - cy) * 1.0 + (c - cx) * 0.25 + z * 0.2, -0.15, 0.6, 2, 6, 0.15, 0.95)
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


def hull_needs():
    """Combat guns (mining mounts left out) and turrets per hull key, from content.json."""
    db = json.load(open(os.path.join(V.REPO, "godot", "content.json")))
    out = {}
    for hl in db["HULLS"]:
        out[hl["key"]] = {"guns": [g for g in hl.get("guns", []) if not g.endswith("m")],
                          "turrets": list(hl.get("turrets", []))}
    return out


def write_mounts():
    import glob
    needs = hull_needs()
    for path in sorted(glob.glob(os.path.join(V.OUT, "vx_ship_*.json"))):
        name = os.path.basename(path)[:-5]
        man, hmap = hull_maps(name)
        for k in list(man["anchors"]):
            if k.startswith("fit_"):
                del man["anchors"][k]
        need = needs.get(name[len("vx_ship_"):], {"guns": [], "turrets": []})
        found = find_mounts(man, hmap, need)
        man["anchors"].update(found)
        with open(path, "w") as f:
            json.dump(man, f, indent=1)
        short = len(found.get("fit_gun", [])) < len(need["guns"]) or len(found.get("fit_turret", [])) < len(need["turrets"])
        print("%-24s %s%s" % (name, {k: len(a) for k, a in found.items()}, "  SHORT" if short else ""))


def main(args):
    if "--mounts" in args:
        write_mounts()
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
