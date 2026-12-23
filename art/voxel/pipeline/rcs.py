"""Steering jets: the small nozzles round a ship's nose, flanks and tail that
nudge it about, and the short burst of gas they give.

  vx_rcs_std    a stubby twin-bell block for most ships
  vx_rcs_low    a flat dark slot, flush in a stealth hull
  vx_fx_rcs_0..6  a burst along +x: 0-2 burning, 3-6 dying away once it is shut

Where they sit is read out of each finished hull: `--mounts` finds flat plating
on the flanks at the nose and the tail (and amidships on a long ship), and two
spots facing forward at the bow, and writes them into the hull's manifest as

  "rcs": [[x, y, height, way], ...]   game px at scale 1, way in degrees off
                                      the nose that the nozzle points

with "rcs_k" (their size) and "rcs_low" (the stealth kind) beside it. The hull
scripts rewrite the manifests, so hull_fittings.py --mounts finds the player
hulls' nozzles again as well; the other ships need this script. The game side,
which fires them, is godot/src/art/thrusters.gd.

Run: python3 art/voxel/pipeline/rcs.py [--fast] [--mounts] [names...]
"""
import glob
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import voxlib as V  # noqa: E402
from docking import paint_jet  # noqa: E402
from fine_kit import Hull  # noqa: E402
from wreckage import fbm, points  # noqa: E402

FRAMES = 7
BURN = 3                 # of them with the valve open
CREWS = ("concord", "rust", "war", "vharr", "police", "pirate", "hunter")
NOT_SHIPS = ("pylon", "pdturret", "outpost", "shipyard", "cradle", "mantle")
LOW_CREWS = ("vharr",)   # grown hulls: a slot, not a bolted block
STEALTH = "umbra"


# ------------------------------------------------------------------ models

def std():
    """Bolted to the plating at x = 0, two bells side by side facing +x."""
    m = Hull(8, 7, 5, 0.5)
    z = 2.5
    m.fill((m.X > -3.5) & (m.X < 0.8) & (m.AY < 2.8) & (np.abs(m.Z - z) < 1.8), "white2")
    m.fill((m.X > -3.5) & (m.X < 0.8) & (m.AY < 2.8) & (np.abs(m.Z - z) > 1.3) & (np.abs(m.Z - z) < 1.8), "gunmetal")
    m.fill((m.X > 0.2) & (m.X < 0.8) & (m.AY < 2.8) & (np.abs(m.Z - z) < 1.8), "gunmetal2")
    for s in (1, -1):
        r = np.hypot(m.Y - s * 1.4, m.Z - z)
        m.fill((r < 0.9 + 0.2 * m.X) & (m.X > 0.5) & (m.X < 2.6), "steel")
        m.fill((r < 0.35 + 0.2 * m.X) & (m.X > 1.4), "dark")
        m.fill((r < 0.9 + 0.2 * m.X) & (r > 0.35 + 0.2 * m.X) & (m.X > 2.0) & (m.X < 2.6), "steel2")
    return m


def low():
    """Flush: hardly proud of the skin."""
    m = Hull(6, 7, 3, 0.5)
    z = 1.5
    m.fill((m.X > -2.5) & (m.X < 0.6) & (m.AY < 3.0) & (np.abs(m.Z - z) < 1.0), "gunmetal2")
    m.fill((m.X > 0.0) & (m.X < 0.6) & (m.AY < 2.4) & (np.abs(m.Z - z) < 0.5), "dark")
    return m


def burst(k):
    n, w, f = 44, 16, 0.5
    m = V.Model(n, w, w)
    p = points(m) + np.array([n / 2, 0, -w / 2])
    x = p[..., 0]
    r = np.hypot(p[..., 1], p[..., 2])
    lit = k < BURN
    u = 0.0 if lit else (k - BURN + 1) / (FRAMES - BURN)
    q = fbm(np.stack([x / 4.0 - 3 * k + 40, p[..., 1] / 3.0 + 20, p[..., 2] / 3.0 + 20], -1), 611 + (k if lit else 0))
    reach = [34, 39, 30][k] if lit else 36 + 7 * u
    wide = (1.0 + x * 0.17) * (0.5 + 1.0 * q)
    gas = (x > 34 * u) & (x < reach * (0.72 + 0.4 * q)) & (r < wide) & (q > 0.24 + 0.36 * u + 0.12 * x / n)
    m.fill(gas, "vapour")
    m.fill(gas & (q < 0.45 + 0.2 * u), "vapour2")
    if lit:
        ln = [17, 20, 15][k]
        core = (x < ln) & (r < 2.1 * np.clip(1 - x / ln, 0, 1) ** 0.6)
        paint_jet(m, core, 1.05 - 0.8 * x / ln - 0.12 * r)
    m.extra["fine"] = f
    return m


MODELS = {"vx_rcs_std": std, "vx_rcs_low": low}
for _k in range(FRAMES):
    MODELS["vx_fx_rcs_%d" % _k] = (lambda k: lambda: burst(k))(_k)


# ------------------------------------------------------------------ places

def solid_of(name):
    """The hull as [x, y, z] booleans, and the size of its voxels in game px."""
    from PIL import Image
    man = json.load(open(os.path.join(V.OUT, name + ".json")))
    img = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")))
    w, h, d = int(man["w"]), int(man["h"]), int(man["depth"])
    a = img[:h, w:w * (d + 1), 3] > 127
    return man, a.reshape(h, d, w).transpose(2, 0, 1), V.VOXEL * float(man.get("fine", 1.0))


def fixed_of(man, s):
    """The same hull without its moving parts: a nozzle must not sit on an arm
    that swings away from it. A ring that turns flat keeps its outline, so it
    may carry one."""
    bare = man["name"] + "_bare"
    flat = all(p.get("move") == "spin" and p.get("axis", "z") == "z" for p in man.get("works", []) if "vx_wk_ship" in str(p.get("model")) or "vx_wk_" + man["name"][8:] + "_" in str(p.get("model")) or not man.get("bare"))
    if flat or not os.path.exists(os.path.join(V.OUT, bare + ".json")):
        return s
    return solid_of(bare)[1]


def plating(s, fixed):
    """skin(), only where the outermost hull is part of the hull itself."""
    at, ok = skin(s)
    return at, ok & (skin(fixed)[0] == at)


def skin(s):
    """How far in from the first index the hull starts, for every (b, c), and
    whether there is plating behind it (not an aerial)."""
    at = np.where(s.any(axis=0), s.argmax(axis=0), 9999)
    n = s.shape[0]
    b, c = np.indices(at.shape)
    thick = np.ones(at.shape, bool)
    for i in (1, 2, 3):
        thick &= s[np.clip(at + i, 0, n - 1), b, c]
    return at, thick & (at < 9999)


def rough(at, ok, rb, rc):
    """The unevenness of the skin over a nozzle's foot (9999: no hull there)."""
    hi, lo = np.where(ok, at, 9999), np.where(ok, at, -1)
    for ax, r in ((0, rb), (1, rc)):
        H, L = hi.copy(), lo.copy()
        for i in range(1, r + 1):
            for sh in (i, -i):
                H, L = np.maximum(H, np.roll(hi, sh, ax)), np.minimum(L, np.roll(lo, sh, ax))
        hi, lo = H, L
    return np.where((lo >= 0) & (hi < 9999), hi - lo, 9999)


def find(name):
    man, s, u = solid_of(name)
    f = fixed_of(man, s)
    w, h, d = s.shape
    xs = np.where(s.any(axis=(1, 2)))[0]
    zs = np.where(s.any(axis=(0, 1)))[0]
    ys = np.where(s.any(axis=(0, 2)))[0]
    x0, x1, z0, z1 = xs.min(), xs.max() + 1, zs.min(), zs.max() + 1
    long, tall, beam = x1 - x0, z1 - z0, ys.max() + 1 - ys.min()
    k = float(np.clip(long * u / 140.0, 0.42, 1.25))
    foot, thin = max(1, int(round(2.6 * k / u))), max(1, int(round(1.6 * k / u)))
    out = []
    zz = (np.arange(d) + 0.5 - z0) / tall
    level = (zz > 0.16) & (zz < 0.8)
    # the flanks: one place that suits both sides
    port, okp = plating(s.transpose(1, 0, 2), f.transpose(1, 0, 2))
    star, oks = plating(s[:, ::-1].transpose(1, 0, 2), f[:, ::-1].transpose(1, 0, 2))
    rf = np.maximum(rough(port, okp, foot, thin), rough(star, oks, foot, thin))
    slim = np.where(okp & oks, 6, 9999)      # a needle of a hull: anywhere there is plating
    deep = np.maximum(port, star)
    b0, b1 = x0, x1
    if f is not s:                           # claws reaching past the bow are no part of the hull's length
        xb = np.where(f.any(axis=(1, 2)))[0]
        b0, b1 = xb.min(), xb.max() + 1
    xx = (np.arange(w) + 0.5 - b0) / (b1 - b0) - 0.5
    # with the arms at its flanks ruled out, what is left can lie deep inside
    inset = 0.0 if f is s else np.maximum(0.0, deep - ys.min() - beam * 0.25) * u
    spans = [(0.2, 0.44), (-0.45, -0.22)] + ([(-0.1, 0.12)] if long * u > 150 else [])
    for lo, hi in spans:
        for r in (rf, slim):
            cost = r * u * 1.6 + deep * u * 0.35 + inset + np.abs(zz - 0.45)[None, :] * 7.0 - np.abs(xx)[:, None] * long * u * 0.12
            cost = np.where((r < 9999) & level[None, :] & ((xx > lo) & (xx < hi))[:, None], cost, 1e9)
            if cost.min() < 1e9:
                break
        if cost.min() >= 1e9:
            continue
        x, z = np.unravel_index(cost.argmin(), cost.shape)
        for side, at in ((-1, port), (1, star)):
            y = side * (h / 2.0 - at[x, z]) * u
            out.append([round((x + 0.5 - w / 2.0) * u, 1), round(y, 1), round((z + 0.5) * u, 1), 90 * side])
    # the brakes: facing forward, either side of the bow
    bow, okb = plating(s[::-1], f[::-1])
    rb = rough(bow, okb, foot, thin)
    yy = (np.arange(h) + 0.5 - h / 2.0) / beam
    keep = np.ones((h, d), bool)
    for key in ("muzzle", "seat"):
        for a in man["anchors"].get(key, []):
            keep &= (np.abs((np.arange(h) + 0.5 - h / 2.0) * u - a[1]) > 3.4 * k)[:, None]
    cost = rb * u * 1.2 + bow * u * 0.6 + np.abs(zz - 0.4)[None, :] * 6.0
    cost = np.where(rb < 9999, cost, 1e9)
    cost = np.maximum(cost, cost[::-1])
    for guard in (keep & keep[::-1], np.ones((h, d), bool)):
        c = np.where(guard & level[None, :] & ((yy > 0.07) & (yy < 0.42))[:, None], cost, 1e9)
        if c.min() < 1e9:
            y, z = np.unravel_index(c.argmin(), c.shape)
            for side, yi in ((-1, h - 1 - y), (1, y)):
                out.append([round((w / 2.0 - bow[yi, z]) * u, 1), round((yi + 0.5 - h / 2.0) * u, 1), round((z + 0.5) * u, 1), 0])
            break
    return man, out, round(k, 2)


def ships():
    """Every hull that flies: {model: stealth or grown, so the flat kind}."""
    db = json.load(open(os.path.join(V.REPO, "godot", "content.json")))
    dark = {"vx_ship_" + hl["key"] for hl in db["HULLS"] if STEALTH in str(hl.get("brand", "")).lower()}
    out = {}
    for path in sorted(glob.glob(os.path.join(V.OUT, "vx_*.json"))):
        name = os.path.basename(path)[:-5]
        part = name.split("_")
        if part[1] not in ("ship",) + CREWS or len(part) != 3 or part[2] in NOT_SHIPS:
            continue
        out[name] = name in dark or part[1] in LOW_CREWS
    return out


def write_places(only=()):
    for name, low_kind in ships().items():
        if only and name not in only:
            continue
        man, got, k = find(name)
        man["anchors"]["rcs"] = got
        man["rcs_k"] = k
        man["rcs_low"] = low_kind
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(man, f, indent=1)
        n = [sum(1 for a in got if a[3] == 0), sum(1 for a in got if a[3] != 0)]
        print("%-24s %d side, %d brake, size %.2f%s" % (name, n[1], n[0], k, "" if n[0] == 2 and n[1] >= 4 else "  SHORT"))


def main(args):
    names = [a for a in args if not a.startswith("--")]
    if "--mounts" in args:
        write_places(names)
        return
    for n in names or MODELS:
        m = MODELS[n]()
        m.export(n, blend="--fast" not in args, preview="--fast" not in args)
        print("%-20s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main(sys.argv[1:])
