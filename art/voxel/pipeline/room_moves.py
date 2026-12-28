"""Galaxy at Large: WHAT MOVES IN ROOMS AND STREETS. The machines and furniture
of stations, hangars, your base, cities and outposts, moving as the insides of
the ships do. ship_moves.py explains a row (cut, keys, spin, drive ...); this
one has the table for everything that is not a ship's, and takes the parts out
of the finished models in art/voxel/source, so nothing has to be rebuilt first.

Run from the repo root, after a row is added or one of these models is redrawn:
    python3 art/voxel/pipeline/room_moves.py [models...]      (roofs: the fans on the houses)

It writes NAME_bare, NAME_m0 ... and godot/room_moves.json, which
godot/src/stations/room_moves.gd plays wherever a room draws NAME as a prop.
Lengths are the model's own voxels (fine ones for most, see "fine" in its
manifest). One more drive than the ships have:

  once   k runs to 1 while somebody stands in `reach`, stays, and is back at 0
         when they have gone (a tin that drops, a hatch that serves you)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import ship_moves as S  # noqa: E402
import voxlib as V  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
OUT = os.path.join(ROOT, "godot", "room_moves.json")
STEEL = {"k": "steel", "k2": "dark"}


def door(x0, x1, z0, z1, face, deep=8, right=False, s=STEEL):
    """A cupboard door (a drawer when it is low) whose front is at y = face."""
    rows = S.p_door(None, (s, x0, x1, z0, z1), {"face": face, "deep": deep + 3})
    if right and z1 - z0 > 9:
        rows[0]["pv"] = (x1 - 0.5, face, z0)
        rows[0]["keys"] = [[k[0]] + [-v for v in k[1:]] for k in rows[0]["keys"]]
    return rows


def sway(deg, axis=2):
    """There and back about where it hangs: roll (2) or pitch (0)."""
    def at(k, v):
        r = [0, 0, 0]
        r[axis] = v
        return [k] + r
    return [at(0.0, -deg), at(0.5, deg), at(1.0, -deg)]


def rest(k0, k1, key, back=None):
    """Still until k0, at `key` by the middle, still again from k1."""
    mid = (k0 + k1) / 2.0
    return [[0.0], [k0], [mid] + key, [back or k1], [1.0]]


def hung(xs, wide, z1, deg=6.0, slow=2.6, z0=0, top=None):
    """Things that hang in a row, each swinging on its own string."""
    return [dict(cut=[(x - wide, -20, z0, x + wide, 20, z1 if top is None else top[i])], pv=(x, 0, z1 if top is None else top[i]), keys=sway(deg - (i * 7) % 3), drive="loop",
                 time=slow + 0.31 * ((i * 5) % 4), ord=0.05) for i, x in enumerate(xs)]


SHIP = [n for n in ("white", "white2", "lamp_white", "orange", "orange2", "gunmetal", "gunmetal2", "cyan", "cyan_dim", "engine_dim", "engine_halo", "engine_core", "engine_rim") if n in V.M]


def heal(m, p):
    """What a flat picture shows once the part has left: its own row, carried on."""
    mask = np.zeros(m.g.shape, bool)
    for c in p["cut"]:
        mask |= S.region(m, c)
    mask &= np.isin(m.g, [V.M[n] for n in p["only"]])
    name = {i: n for n, i in V.M.items()}
    out = []
    for i, j, k in zip(*np.nonzero(mask)):
        for d in range(1, m.sx):
            q = next((a for a in (i - d, i + d) if 0 <= a < m.sx and not mask[a, j, k]), None)
            if q is not None and not m.g[q, j, k]:
                break
            if q is not None:
                x, y = i - m.cx, j - m.cy
                out.append((x, y, k, x + 1, y + 1, k + 1, name[int(m.g[q, j, k])]))
                break
    return out


# ------------------------------------------------------------------ the table

MOVES = {
    # --- stations, hangars, your base
    "vx_int_vending": [
        dict(cut=[(-6.2, -6, 15, -2.6, -1, 18.6)], drive="once", time=1.5, snd="can",
             keys=[[0.0], [0.25], [0.45, 0, 0, 0, 0, 3.4], [0.62, 0, 0, 0, 0, 3.4, -9.6], [0.7, 0, 0, 0, 0, 3.4, -9], [0.78, 0, 0, 0, 0, 3.4, -9.6], [1.0, 0, 0, 0, 0, 3.4, -9.6]]),
        dict(cut=[(-9, -8.6, 9.6, 5, -6.4, 12.2)], pv=(-2, -7, 12), drive="once", time=1.5, ord=0.2, keys=[[0.0], [0.55], [0.64, -34], [0.8, 8], [0.9], [1.0]])],
    "vx_int_arcade": [
        dict(cut=[("z", -4, -7, 0, 1.9, 21, 26)], pv=(-4, -7, 21), drive="work", time=1.7, ord=0.2,
             keys=[[0.0], [0.15, 0, 0, 22], [0.35, 14, 0, -18], [0.5, 0, 0, -24], [0.7, -14, 0, 12], [0.85, 0, 0, 20], [1.0]]),
        dict(cut=[(-1.7, -8, 23, 1.7, 2, 25)], only=["lamp_white"], drive="work", time=3.1, keys=[[0.0], [0.25, 0, 0, 0, 5], [0.45, 0, 0, 0, 1], [0.6, 0, 0, 0, -5], [0.8, 0, 0, 0, -2], [1.0]]),
        dict(cut=[(-7.4, -6, 26, 7.4, 4, 30.6)], only=["cyan", "lamp_red", "lamp_amber", "lamp_green"], drive="loop", time=3.0,
             keys=[[0.0, 0, 0, 0, -1], [0.5, 0, 0, 0, 1], [1.0, 0, 0, 0, -1]])],
    "vx_int_locker": door(-13, -0.6, 4.6, 40.6, -8, 8) + door(0.6, 13, 4.6, 40.6, -8, 8, right=True),
    "vx_sh_food_fridge": [
        dict(cut=[(-13.2, -9, 6, 13.2, -5, 43.5)], pv=(-12.6, -5.5, 6), keys=[[0.0], [0.8, 0, 104], [1.0, 0, 96]], drive="near", time=0.45, ord=0.3, snd="cupboard")],
    "vx_sh_med_cabinet": door(-15, 15, 3, 7.4, -7, 9),
    "vx_sh_kitchen_noodles": [
        dict(cut=[(c - 2, -3, 32, c + 6, 3, 40)], only=["wood_warm"], pv=(c, -1, 30), spin=[0, 95 + 14 * i, 0], drive="loop", time=1.0, ord=0.2) for i, c in enumerate((-18, 0, 18))] + [
        dict(cut=[(c - 4, -7, 40, c + 4, 0, 50.4)], only=["ember", "corv_gold2", "war_red"], pv=(c, -3, 50), keys=sway(5 + i % 3), drive="loop", time=3.1 + 0.37 * i)
        for i, c in enumerate((-68, -53, -38, 38, 53, 68))],
    "vx_sh_kitchen_cafe": [
        dict(cut=[(c - 1, -10, 28, c + 5, -6.6, 31)], only=["bark2"], pv=(c, -7.6, 29), keys=rest(0.1 + 0.25 * i, 0.4 + 0.25 * i, [0, 52]), drive="loop", time=7.0, ord=0.2)
        for i, c in enumerate((-12, 0, 12))] + [
        dict(cut=[("z", c, -1.4, 0, 3.2, 26, 31)], only=["bark"], drive="loop", time=0.32, keys=[[0.0, 0, 0, 0, -0.4], [0.5, 0, 0, 0, 0.4], [1.0, 0, 0, 0, -0.4]]) for c in (-33, 32.6)],
    "vx_sh_kitchen_bar": [
        dict(cut=[(c - 1.8, -5, 37, c + 1.8, 0, 46)], only=["war_red", "atlas_green", "corv_navy", "umbra_violet", "corv_gold"], pv=(c, -1.4, 37), drive="loop", time=9.0 + i, ord=0.2,
             keys=rest(0.1 + 0.2 * i, 0.32 + 0.2 * i, [38])) for i, c in enumerate((-10, -3.4, 3.4, 10))],
    "vx_ch_servers": [
        dict(cut=[(-10.4, -9, 33, 10.4, 5, 38)], fill=[(-10.4, -6, 33, 10.4, 5, 38, "empty"), (-10.4, 4, 33, 10.4, 5, 38, "dark")], keys=[[0.0], [1.0, 0, 0, 0, 0, 7]], drive="near", time=0.7, ord=0.2, snd="drawer")],
    "vx_int_fuel_cart": [
        dict(cut=[("y", 10, 12, 0, 5.2, -9, -5)], ink=[(9, -9, 14, 11, -5, 18, "ivory")], pv=(10, -7, 12), spin=[0, 0, 210], drive="work", time=1.0, ord=0.1, reach=[-20, -46, 22, -6])],
    "vx_int_loader_bot": [
        dict(cut=[(7, -10, 0, 20, 10, 4)], drive="loop", time=8.0, ord=0.2, keys=[[0.0], [0.45], [0.55, 0, 0, 0, 0, 0, 7], [0.85, 0, 0, 0, 0, 0, 7], [0.95], [1.0]])],
    "vx_int_terminal": [
        dict(cut=[(-9, -9, 12, 9, 9, 30)], fill=[(-2, -2, 12, 3, 3, 16, "steel2")], keys=[[0.0], [1.0, 0, 0, 0, 0, 0, 3]], drive="near", time=0.5, ord=0.1, snd="screens")],
    "vx_int_bay_console": [
        dict(cut=[(-10, -10, 17, 10, 10, 40)], fill=[(-3, -3, 17, 3, 3, 21, "steel2")], keys=[[0.0], [1.0, 0, 0, 0, 0, 0, 3]], drive="near", time=0.5, ord=0.1, snd="screens")],
    "vx_int_kiosk_brand": [
        dict(cut=[(-7, -9, 5, 7, -3.4, 12)], keys=[[0.0], [1.0, 0, 0, 0, 0, 2]], drive="near", time=0.4, ord=0.2, snd="drawer")],
    "vx_int_holo_globe": [dict(cut=[(-24, -24, 14, 24, 24, 80)], pv=(0, 0, 14), spin=[0, 46, 0], drive="loop", time=1.0)],
    "vx_int_screen": [
        dict(cut=[(-48, -8, 30, 8, 0.8, 47.2), (-14, -8, 46, 2, 0.8, 52)], only=SHIP, heal=True, drive="loop", time=26.0, ord=0.05,
             keys=[[0.0, 0, 0, 0, -12], [0.5, 0, 0, 0, 48, 0, 2], [1.0, 0, 0, 0, -12]])],
    # --- your base
    "vx_at_kitchen": door(-43, -22.4, 25.4, 59, -13, 9, s={"k": "white", "k2": "steel2"}),
    "vx_at_tool_cart": door(-11, 10, 18.6, 23.4, -7, 9) + door(-11, 10, 9.6, 13.4, -7, 9),
    "vx_at_music": [
        dict(cut=[(-10 + 4.2 * i, -4, 20.5, -6.2 + 4.2 * i, 8, 30)], drive="loop", time=0.7 + 0.13 * ((i * 3) % 5), sink=20,
             keys=[[0.0], [0.3, 0, 0, 0, 0, 0, -4], [0.55, 0, 0, 0, 0, 0, -1], [0.75, 0, 0, 0, 0, 0, -5], [1.0]]) for i in range(5)],
    "vx_at_telescope": [
        dict(cut=[(-12, -16, 28.4, 16, 16, 60)], pv=(0, 0, 28), drive="loop", time=24.0, ord=0.1,
             keys=[[0.0, 0, -12], [0.3, 0, -12], [0.42, 0, 26], [0.7, 0, 26], [0.8, 0, 6], [0.9, 0, 6], [1.0, 0, -12]])],
    "vx_bh_globe": [
        dict(cut=[("z", 0, 0, 0, 11.9, 21, 46)], pv=(0, 0, 21), spin=[0, 24, 0], drive="loop", time=1.0),
        dict(cut=[(9, -12, 42, 19, -2, 51)], pv=(0, 0, 42), spin=[0, 40, 0], drive="loop", time=1.0, ord=0.3)],
    "vx_bh_drinks": [
        dict(cut=[(-4, -12, 28.4, 0, 0, 34.6)], only=["steel2", "steel", "bare_metal"], drive="once", time=1.8, ord=0.1, snd="drawer",
             keys=[[0.0], [0.3, 0, 0, 0, 0, 0, -4], [0.75, 0, 0, 0, 0, 0, -4], [1.0]])],
    # --- what hangs over the counters of shops, on stations and in cities
    "vx_sd_hang_tile": hung((-101, -75.4, -49.8, -24.2, 1.4, 27, 52.6, 78.2, 103.8), 8.6, 41.8, 7),
    "vx_sd_hang_timber": [dict(p, only=["orange", "orange2", "fabric_oat", "fabric_oat2"]) for p in hung((-95, -57, -19, 19, 57, 95), 17.2, 41.8, 3, 4.1)],
    "vx_sd_hang_works": hung((-94, -56.4, -18.8, 18.8, 56.4, 94), 10.6, 35.8, 4, 3.8),
    "vx_sd_hang_steel": hung((-82, -16.8, 15.8, 81), 9.2, 41.8, 5, 3.4),
    "vx_sd_hang_stone": hung((-102, -72.8, -43.6, -14.4, 14.8, 44, 73.2, 102.4), 13.9, 41.8, 4, 3.9),
    "vx_sd_hang_office": hung((-97, -31.8, 33.4, 98.6), 7.8, 41.8, 6),
    "vx_cd_festoon": hung((-67, -40.5, -14, 12.5, 38.5, 65), 8, 0, 7, 2.9, top=(33, 25, 21, 21, 25, 32)),
    # --- cities and outposts
    "vx_city_foodcart": [dict(cut=[(-33, -20, 37, 33, -15.6, 43.4)], pv=(0, -16, 43), keys=sway(10, 0), drive="loop", time=3.3, ord=0.1)],
    "vx_city_stall": [dict(cut=[(-33, -21, 37.6, 33, -17.4, 43.4)], pv=(0, -18, 43), keys=sway(10, 0), drive="loop", time=3.6, ord=0.1)],
    "vx_cd_stall": [dict(cut=[(-50, -30, 48, 50, -23.6, 55)], pv=(0, -24, 54), keys=sway(8, 0), drive="loop", time=3.4, ord=0.1)],
    "vx_ter_tanks": [
        dict(cut=[("y", -10, 12, 0, 5.4, -26, -18.5)], only=["red", "red2", "war_red", "lamp_red"], pv=(-10, -21, 12), drive="loop", time=14.0, ord=0.2,
             keys=[[0.0], [0.3], [0.5, 0, 0, 180], [0.75, 0, 0, 180], [0.9], [1.0]])],
    "vx_ter_mast": [dict(cut=[(-10, -10, 94, 10, 10, 105)], pv=(0, 0, 94), spin=[0, 55, 0], drive="loop", time=1.0, ord=0.1)],
    "vx_rf_dish": [dict(cut=[(-40, -40, 26, 40, 40, 70)], pv=(0, 3, 26), drive="loop", time=30.0, ord=0.1,
                        keys=[[0.0, 0, -20], [0.35, 0, -20], [0.5, 0, 34], [0.8, 0, 34], [1.0, 0, -20]])],
    "vx_ob_wellhead": [
        dict(cut=[("y", 0, 14, 0, 8.4, -12, -7)], only=["red", "red2", "war_red", "lamp_red"], pv=(0, -9, 14), drive="loop", time=17.0, ord=0.2, keys=[[0.0], [0.4], [0.6, 0, 0, 240], [0.8, 0, 0, 240], [0.95], [1.0]])],
    "vx_wd_rig": [
        dict(cut=[("z", 0, 0, 0, 4.4, 8, 48)], ink=[(-5, -5, 8, 0, 0, 48, "gunmetal")], pv=(0, 0, 8), spin=[0, 260, 0], drive="loop", time=1.0, ord=-0.1),
        dict(cut=[("z", 0, 0, 3.5, 9.2, 64, 84)], drive="loop", time=6.0, ord=-0.05, keys=[[0.0], [0.7, 0, 0, 0, 0, 0, 28], [0.85, 0, 0, 0, 0, 0, 28], [1.0]])],
    "vx_hs_drill": [
        dict(cut=[("z", 0, 0, 2.4, 7.6, 28, 36.8)], drive="loop", time=4.0, ord=0.1, keys=[[0.0], [0.6, 0, 0, 0, 0, 0, 18], [0.72, 0, 0, 0, 0, 0, 18], [1.0]])],
}


# ------------------------------------------------------- the finished models

def load(name):
    man = json.load(open(os.path.join(V.OUT, name + ".json")))
    g = V.read_vox(os.path.join(V.SOURCE, name + ".vox"))
    g = np.pad(g, [(n % 2, n % 2) for n in g.shape[:2]] + [(0, 0)])      # parts are cut an even number wide: leave room
    m = V.Model(*g.shape)
    m.g = g.copy()
    m.anchors = man["anchors"]
    m.extra = {k: v for k, v in man.items() if k in ("fine", "true_shade")}
    from PIL import Image
    corner = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")).convert("RGBA"))[0, 0, 3]
    if corner:
        m.book = next(k for k, n in V.BOOK_NO.items() if n == corner)
    return m


def write(m, name, src):
    if m is not src:
        m.extra = {k: v for k, v in src.extra.items() if k in ("fine", "true_shade")}
        m.book = src.book
    m.export(name, blend=False, preview=False)


S.write = write


# ------------------------------------------------- the fans on the roofs


def rotor(r):
    """The blades of a house's air plant, on a dark plate flush with its rim."""
    n = r * 2
    m = V.Model(n, n, 3)
    X, Y = m._grid()[:2]
    d, a = np.hypot(X, Y)[:, :, 0], np.arctan2(Y, X)[:, :, 0]
    m.g[d < r - 1.6, 0] = V.M["dark"]
    off = np.abs(np.mod(a / (np.pi / 2), 1.0) - 0.5) * (np.pi / 2) * d       # from the middle line of a blade
    m.g[(d < r - 2) & (off < 0.8 + d * 0.16), 1] = V.M["steel"]
    m.g[(d < r - 2) & (off < 0.7), 1] = V.M["white2"]
    m.g[d < 1.6, 1:3] = V.M["steel2"]
    m.extra["fine"] = round(2.0 / 3.0, 6)
    return m


def roofs():
    """Every fan a house was built with (buildkit.fan) and that shows: its rows."""
    import buildkit
    import city_houses
    at = []
    was = buildkit.Build.fan

    def fan(self, x, y, z, r=8):
        at.append((x, y, z, r))
        was(self, x, y, z, r)

    buildkit.Build.fan = fan
    rows, sizes = {}, set()
    for name, f in city_houses.MODELS.items():
        at.clear()
        b = f()
        see = b._seen() if at else None
        parts = []
        for x, y, z, r in at:
            q = r * 0.6
            pts = [(x, y), (x - q, y), (x + q, y), (x, y - q), (x, y + q)]
            if not all(see[int(u) + b.ox, int(v) + b.oy, z + 8:z + 11].any() for u, v in pts):
                continue
            sizes.add(r)
            parts.append({"m": "vx_rm_rotor_%d" % r, "at": [x, -y, z + 11], "pv": [0, 0, 0], "drive": "loop", "time": 1.0, "ord": 0.02, "spin": [0, 250 - 12 * r + 20 * (len(parts) % 3), 0]})
        if parts:
            rows[name] = {"bare": False, "parts": parts, "fine": round(2.0 / 3.0, 6)}
    for r in sorted(sizes):
        rotor(r).export("vx_rm_rotor_%d" % r, blend=False, preview=False)
    return rows


def main():
    want = sys.argv[1:]
    table = json.load(open(OUT)) if want and os.path.exists(OUT) else {}
    for name, parts in MOVES.items():
        if want and name not in want and name[3:] not in want:
            continue
        m = load(name)
        parts = [dict(p, fill=heal(m, p)) if p.get("heal") else p for p in parts]
        row = S.take(name, m, parts)
        if len(row["parts"]) != len(parts):
            sys.exit("%s: a cut misses" % name)
        if m.extra.get("fine", 1.0) != 0.5:
            row["fine"] = m.extra.get("fine", 1.0)
        table[name] = row
    if not want or "roofs" in want:
        for k in [k for k in table if k.startswith("vx_ho_")]:
            table.pop(k)
        table.update(roofs())
    with open(OUT, "w") as fh:
        fh.write("{\n" + ",\n".join("%s: %s" % (json.dumps(k), json.dumps(table[k], separators=(",", ":"))) for k in sorted(table)) + "\n}\n")
    print(len(table), "pieces,", sum(len(v["parts"]) for v in table.values()), "parts")


if __name__ == "__main__":
    main()
