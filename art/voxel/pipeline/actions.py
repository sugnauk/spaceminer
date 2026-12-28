"""Galaxy at Large ACTIONS kit: everything people do on foot as real voxel
models, played by godot/src/onfoot/acts.gd. Run from the repo root:

    python3 art/voxel/pipeline/actions.py [names...]

People (on figure.py's ACT poses, so every outfit and armour set has them):
  vx_act_body_<arms>[_<legs>]   the flight suit
  vx_act_legs_<legs>_<kneel|slide>, vx_act_arms_<torso>_<arms>
  vx_act_foe_<look>_<fall0|fall1|down>   an enemy going over backwards; the
                                manifest's "off" is how far behind their feet
                                the middle of the model is (world units)
  vx_act_foe_<look>_<up|bound>  bosses: on their knees, hands up, then tied
  vx_act_set_<key>_<fall0|fall1|down>   a named boss (onfoot/bosses.gd) going
                                over in the armour set they wear
In the hands (same space as the figure, drawn on the person's own spot):
  vx_act_tool_<cutter|drill|ext>, vx_act_low_<torch|blade>_<0|1>, vx_act_baton_<0|1>,
  vx_act_medpen, vx_act_snack, vx_act_slate, vx_act_cuffs,
  vx_act_<can|cup|snack>[_low|_lap]   what you bought off a machine or a stall
                                (onfoot/everyday.gd): at your mouth, in the
                                hand at your side, and on your knee, seated
Effects: muzzle flashes, rounds, strikes, puffs of smoke and dust, torch
flames, slag, electric arcs, holograms, magazines, casings, open crates.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import characters as C  # noqa: E402
import enemies as E  # noqa: E402
import figure as F  # noqa: E402
import heads as H  # noqa: E402
import looks as L  # noqa: E402
import props as P  # noqa: E402
import suits as S  # noqa: E402
import voxlib as V  # noqa: E402
from wreckage import fbm, paint_heat, points  # noqa: E402

M = V.M
MASK = S.MASK
WALKS = ("walk0", "walk0h", "walk1", "walk1h")
SLIDE_ARMS = ("swing1", "rifle", "aim", "low", "lowp")
UP_ARMS = tuple(a for a in F.ACT_ARMS if a not in F.LOW_ARMS)
# a gun's or a round's colour: the hot middle, the body, the dim edge
HUES = {
    "gold": ("fire_white", "fire_yellow", "fire_orange"),
    "red": ("plasma", "red_glow_dim", "war_red2"),
    "cyan": ("engine_hot", "cyan_dim", "engine_dim"),
    "violet": ("plasma", "umbra_seam", "umbra_violet"),
}


def fine(sx, sy, sz):
    m = V.Model(sx, sy, sz)
    m.extra["fine"] = 0.5
    return m


# ---------------------------------------------------------------- people


def solid(m):
    """A model's own cells, without the invisible stand-in."""
    return np.where(m.g == MASK, 0, m.g)


def tip(g, deg, sag=0.0):
    """A standing figure g tipped over backwards by deg about its heels and
    laid on the floor. sag: how far the hips have given way, in voxels."""
    n = 120
    a = math.radians(deg)
    m = fine(n, F.SY, 60)
    x, y, z = np.broadcast_arrays(*m._grid())
    lift = 0.0
    out = None
    for _ in range(2):
        # standing cell (X, Z) lands at (X cos - Z sin, X sin + Z cos)
        zz = z - lift
        u = x * math.cos(a) + zz * math.sin(a)
        w = -x * math.sin(a) + zz * math.cos(a)
        u = u + sag * np.sin(np.clip(w / 27.0, 0, 1) * math.pi)
        i = np.floor(u + F.SX / 2.0).astype(int)
        j = np.floor(y + F.SY / 2.0).astype(int)
        k = np.floor(w).astype(int)
        ok = (i >= 0) & (i < g.shape[0]) & (k >= 0) & (k < g.shape[2])
        out = np.zeros(m.g.shape, np.uint8)
        out[ok] = g[i[ok], j[ok], k[ok]]
        # nothing goes through the floor: raise it by what does
        full = np.argwhere(g != 0)
        low = ((full[:, 0] + 0.5 - F.SX / 2.0) * math.sin(-a) * -1.0 + (full[:, 2] + 0.5) * math.cos(a)).min()
        lift = max(0.0, -low + 0.5)
    m.g[:] = out
    used = np.nonzero((out != 0).any(axis=(1, 2)))[0]
    top = np.nonzero((out != 0).any(axis=(0, 1)))[0][-1] + 1
    x0, x1 = used[0], used[-1] + 1
    if (x1 - x0) % 2:
        x1 += 1
    c = fine(x1 - x0, F.SY, int(top))
    c.g = out[x0:x1, :, :top].astype(np.uint8)
    c.extra["off"] = round((n / 2.0 - (x0 + x1) / 2.0) * V.VOXEL * 0.5, 2)
    c.extra["facing"] = "+x"
    return c


FALLS = {"fall0": ("idle", 24, 3.0), "fall1": ("walk0h", 58, 4.0), "down": ("walk0", 88, 0.0)}


def foe(look, how):
    if how in FALLS:
        pose, deg, sag = FALLS[how]
        return tip(solid(E.enemy(look, pose)), deg, sag)
    d = dict(E.LOOKS[look])
    S.LOOSE[look] = d
    try:
        m, top, arms = S.legs(look, "kneel"), S.torso(look), S.arms(look, how)
    finally:
        del S.LOOSE[look]
    idle = F.figure("idle")
    if d["sash"]:
        S.sash(top, idle, mat=d["sash"][0], mat2=d["sash"][1])
    E._shoulder_extra(top, idle, d)
    E._wear_extra(top, d)
    E._trophies(top, look, idle)
    getattr(E, "head_" + look)(top)
    m.g[:] = solid(m)
    low = np.zeros(top.g.shape, np.uint8)                 # the trunk sits lower on bent legs
    low[:, :, :-F.SIT_DROP] = solid(top)[:, :, F.SIT_DROP:]
    for part in (low, solid(arms)):
        m.g[part != 0] = part[part != 0]
    for slot in ("orange", "orange2"):
        m.g[m.g == M[slot]] = M[d["trim"]]
    if how == "bound":
        cuffs(m)
    return m


# The sets named bosses wear (godot/src/onfoot/bosses.gd TABLE: keep in step;
# rerun for these names after changing one of the sets in suits.py).
BOSS_SETS = ("strategos", "oni", "vector", "colossus", "kestrel", "dread", "revenant", "bull", "shade", "mirage", "mantis", "talon", "carapace",
             "scrapmail", "wisp", "courier", "slagplate", "shinobi", "marine", "ram", "ronin", "bulwark", "brace")      # and the pit's own (careers/pit.gd)


def fallen_set(key, how):
    """Someone in a whole armour set, going over backwards."""
    pose, deg, sag = FALLS[how]
    m = C.body(pose)
    m.g[:] = solid(m)
    for part in (S.legs(key, pose), S.torso(key), S.arms(key, pose), S.helmet(key)):
        g = solid(part) if part.g.shape == m.g.shape else _half(part)
        m.g[g != 0] = g[g != 0]
    return tip(m.g, deg, sag)


def _half(m):
    """A head layer (four times the body's voxels) at the figure's own size."""
    g = solid(m)
    sx, sy, sz = (s // 2 * 2 for s in g.shape)
    g = g[:sx, :sy, :sz]
    q = np.stack([g[a::2, b::2, c::2] for a in (0, 1) for b in (0, 1) for c in (0, 1)], -1)
    full = (q != 0).sum(-1) >= 4
    out = np.where(full, q.max(-1), 0)
    big = np.zeros((F.SX, F.SY, F.SZ), np.uint8)
    ox, oy = (F.SX - out.shape[0]) // 2, (F.SY - out.shape[1]) // 2
    z0 = int(m.extra.get("base", 0)) // 2                            # a cropped layer starts higher up
    k = min(F.SZ - z0, out.shape[2])
    big[ox:ox + out.shape[0], oy:oy + out.shape[1], z0:z0 + k] = out[:, :, :k]
    return big


def cuffs(m):
    """Glowing binders round the wrists of the bound arms."""
    for l in F.figure("bound").arms:
        F.put(m, l.band(11.5, 13.5, g=1), "steel")
        F.put(m, l.band(12, 13, g=2), "cyan")
    m.box(-7, -2, 9, -5, 2, 11, "cyan")
    return m


# ---------------------------------------------------------- in the hands


def hand(pose, side=-1):
    """Where a hand is (fine figure coordinates)."""
    q = F.Figure._act_arm(pose, side)[-1]
    return q[1], q[2], q[3]


def tool_cutter():
    """A plasma cutter: tank, yellow body, ribbed neck and a hot nozzle, held
    like a rifle."""
    m = fine(60, 24, 34)
    m.box(-4, -5, 19, 6, 1, 25, "opt_yellow")
    m.box(-3, -5, 25, 5, 1, 26, "opt_yellow2")
    m.box(-4, -5, 21, 6, 1, 22, "hazard_k")
    m.cylinder((-2, -2, 28), 2.6, 9, "x", "steel")
    m.cylinder((0, -2, 28), 2.8, 1, "x", "war_red")
    m.cylinder((4, -2, 28), 2.8, 1, "x", "war_red")
    m.box(7, -2, 17, 9, 0, 21, "gunmetal2")
    m.cylinder((6, -2, 22.5), 1.7, 12, "x", "gunmetal")
    for x in (8, 11, 14):
        m.cylinder((x, -2, 22.5), 2.4, 1, "x", "copper")
    m.box(13, -3, 18, 15, -1, 21, "gunmetal2")
    m.cylinder((18, -2, 22.5), 2.2, 4, "x", "steel2", r2=1.3)
    m.cylinder((22, -2, 22.5), 1.3, 1, "x", "engine_hot")
    m.box(5, -6, 22, 7, -5, 24, "lamp_green")
    return m


def tool_ext():
    """A fire extinguisher under the arm, its horn held out in front."""
    m = fine(60, 24, 38)
    m.cylinder((-2, -3, 14), 4.2, 15, "z", "war_red")
    m.cylinder((-2, -3, 29), 3.0, 2, "z", "red2")
    m.cylinder((-2, -3, 20), 4.5, 4, "z", "ivory")
    m.box(-3, -4, 31, 0, -1, 34, "gunmetal")
    m.box(-5, -4, 34, 3, -2, 35, "umbra_black")
    m.box(0, -3, 32, 8, -1, 33, "umbra_black")
    m.box(7, -3, 23, 9, -1, 33, "umbra_black")
    m.cylinder((8, -2, 23), 1.6, 4, "x", "gunmetal2")
    m.cylinder((12, -2, 23), 1.6, 9, "x", "umbra_black", r2=3.4)
    return m


def tool_drill(k):
    """A hand drill with a fluted bit, two frames of its turn."""
    m = fine(64, 24, 34)
    m.box(-5, -6, 18, 6, 2, 26, "opt_yellow")
    m.box(-5, -6, 18, 6, 2, 19, "opt_iron")
    m.box(-7, -4, 20, -5, 0, 24, "opt_iron2")
    m.box(-2, -4, 26, 4, 0, 28, "opt_iron")
    m.box(-3, -5, 23, 4, -4, 24, "hazard_k")
    m.box(6, -5, 19, 13, 1, 25, "gunmetal")
    m.box(8, -6, 18, 9, 2, 26, "steel2")
    m.box(11, -6, 18, 12, 2, 26, "steel2")
    m.box(7, -3, 15, 9, -1, 19, "gunmetal2")
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.hypot(y + 2, z - 22)
    rad = np.interp(x, (13, 15, 27), (3.6, 3.6, 0.7))
    bit = (x > 13) & (x < 27) & (r < rad)
    m.fill(bit, "steel")
    a = np.arctan2(z - 22, y + 2)
    fl = np.floor((a / (2 * np.pi) * 2 + x / 5.0 + k * 0.5) * 2) % 2 == 0
    m.fill(bit & fl & (r > rad - 1.4), "gunmetal2")
    m.fill(bit & (x > 24), "fire_orange")
    return m


def low_tool(kind, k):
    """A small torch or a knife in the right hand of the work poses."""
    hx, hy, hz = hand("work%d" % k)
    m = F.model()
    if kind == "torch":
        m.box(hx - 1, hy - 1, hz - 1, hx + 5, hy + 1, hz + 1, "opt_yellow")
        m.box(hx - 1, hy - 1, hz + 1, hx + 1, hy + 1, hz + 3, "war_red")
        m.box(hx + 5, hy - 1, hz - 1, hx + 6, hy + 1, hz + 1, "engine_hot")
    elif kind == "blade":
        m.box(hx - 1, hy - 1, hz - 1, hx + 2, hy + 1, hz + 1, "umbra_black")
        m.box(hx + 2, hy - 0.5, hz - 1, hx + 6, hy + 0.5, hz + 1, "helix_glow")
    return m


def baton(k):
    """A shock baton in the striking hand."""
    hx, hy, hz = hand("swing%d" % k)
    m = fine(72, 32, 64)
    x, y, z = np.broadcast_arrays(*m._grid())
    way = np.array([-0.75, 0.0, 0.66]) if k == 0 else np.array([0.94, 0.3, -0.1])
    d = np.stack([x - hx, y - hy, z - hz], -1)
    t = d @ way
    r = np.linalg.norm(d - t[..., None] * way, axis=-1)
    m.fill((t > -3) & (t < 2) & (r < 1.5), "umbra_black")
    m.fill((t >= 2) & (t < 3) & (r < 2.2), "gold")
    m.fill((t >= 3) & (t < 15) & (r < 1.3), "gunmetal")
    m.fill((t >= 3) & (t < 15) & (r < 1.9) & (np.floor(t) % 3 == 0), "cyan")
    m.fill((t >= 14) & (t < 16) & (r < 1.7), "engine_hot")
    return m


def medpen():
    hx, hy, hz = hand("heal")
    m = F.model()
    m.box(hx - 2, hy - 1, hz, hx + 0, hy + 5, hz + 2, "helix_white")
    m.box(hx - 2, hy + 1, hz, hx + 0, hy + 3, hz + 2, "green_glow")
    m.box(hx - 2, hy - 3, hz, hx + 0, hy - 1, hz + 2, "lamp_red")
    return m


def held(at):
    """Where the right hand is: at your mouth, at your side, on your knee."""
    return {"": hand("heal"), "low": (1.0, -7.5, 9.0), "lap": (9.0, -7.5, 11.0)}[at]


def can(at=""):
    """A cold can: a printed band, a bright lid with its ring."""
    hx, hy, hz = held(at)
    m = F.model()
    x, y, z = m._grid()
    r = np.hypot(x - hx - 1, y - hy)
    m.fill((r < 2.2) & (z > hz - 1) & (z < hz + 5), "war_red")
    m.fill((r < 2.2) & (z > hz + 1) & (z < hz + 3), "helix_white")
    m.fill((r < 1.7) & (z > hz + 4) & (z < hz + 5), "steel2")
    return m


def cup(at=""):
    """A paper cup with a sleeve and a lid."""
    hx, hy, hz = held(at)
    m = F.model()
    x, y, z = m._grid()
    r = np.hypot(x - hx - 1, y - hy)
    m.fill((r < 2.2) & (z > hz - 1) & (z < hz + 4), "helix_white")
    m.fill((r < 2.3) & (z > hz) & (z < hz + 2), "wood_warm")
    m.fill((r < 2.3) & (z > hz + 4) & (z < hz + 5), "wood_warm2")
    return m


def snack(at=""):
    hx, hy, hz = held(at)
    m = F.model()
    m.box(hx - 1, hy - 2, hz - 1, hx + 2, hy + 2, hz + 2, "opt_yellow")
    m.box(hx - 1, hy - 1, hz + 2, hx + 2, hy + 1, hz + 4, "wood_warm")
    m.box(hx - 1, hy - 2, hz, hx + 2, hy + 2, hz + 1, "war_red")
    return m


def slate():
    """A data slate held up in the left hand, its screen lit."""
    m = F.model()
    m.box(10, 0, 19, 11, 7, 25, "gunmetal2")
    m.box(9, 1, 20, 10, 6, 24, "cyan")
    m.box(9, 2, 21, 10, 4, 22, "engine_hot")
    return m


# --------------------------------------------------------------- effects


def flash(hue, k):
    """A muzzle flash: a white core, one long tongue of fire down the barrel
    and a star of ragged shorter ones, torn to embers by the last frame."""
    hot, mid, dim = HUES[hue]
    m = fine(44, 32, 32)
    p = points(m) - np.array([-19, 0, 16])
    n = fbm(p / 2.6 + 20 + k * 7, 21, 2)
    rng = np.random.default_rng(33)
    tongues = [((1, 0, 0), 39, 5.2)]
    for i in range(7):
        a = 2 * np.pi * (i + 0.3 * rng.random()) / 7
        fw = rng.uniform(0.35, 1.1)
        tongues.append(((fw, np.cos(a), np.sin(a)), rng.uniform(13, 19), 2.6))
    for d, length, w in tongues:
        d = np.array(d, float) / np.linalg.norm(d)
        length *= (0.75, 1.0, 1.0)[k]
        t = (p @ d) / length
        r = np.linalg.norm(p - (p @ d)[..., None] * d, axis=-1)
        rad = w * (1 - np.clip(t, 0, 1)) ** 0.8 * (0.45 + 1.1 * n)
        s = (t > (0, 0, 0.3)[k]) & (t < 1) & (r < rad)
        if k == 2:
            s &= n > 0.5
        m.fill(s & (m.g != M[hot]) & (m.g != M[mid]), dim)
        m.fill(s & (r < rad * 0.62) & (t < 0.75), mid)
        m.fill(s & (r < rad * 0.4) & (t < 0.45) & (k < 2), hot)
    if k < 2:
        m.fill(np.linalg.norm(p, axis=-1) < (4.6, 3.4)[k] * (0.7 + 0.6 * n), hot)
    return m


def round_(kind, hue):
    """A shot in flight, flying +x, its nose at the model's front."""
    hot, mid, dim = HUES[hue]
    n = {"tracer": 40, "needle": 30, "slug": 26, "pellet": 14, "beam": 40, "bolt": 34, "plasma": 18}[kind]
    m = fine(n, 12, 12)
    x, y, z = np.broadcast_arrays(*m._grid())
    x = x + n / 2.0                                # 0 at the tail
    z = z - 6
    r = np.hypot(y, z)
    u = x / n
    if kind == "tracer":
        # a long thin streak: embers at the tail, white at the nose
        m.fill((np.maximum(abs(y), abs(z)) < 1) & ((u > 0.3) | (np.floor(x) % 4 < 2)), dim)
        m.fill((r < 1.6) & (u > 0.5) & (u < 0.97), mid)
        m.fill((r < 1.3) & (u > 0.68), hot)
    elif kind == "needle":
        m.fill((np.maximum(abs(y), abs(z)) < 1) & (np.floor(x) % 5 > 0), dim)
        m.fill((np.maximum(abs(y), abs(z)) < 1) & (u > 0.5), mid)
        m.fill((np.maximum(abs(y), abs(z)) < 1) & (u > 0.8), hot)
    elif kind == "slug":
        m.fill(r < 2.5 * np.sqrt(np.clip(u * 1.4, 0, 1)) * (u < 0.92), dim)
        m.fill((r < 2.1) & (u > 0.45) & (u < 0.96), mid)
        m.fill((r < 1.5) & (u > 0.62), hot)
        m.fill((r < 2.5) & (np.abs(u - 0.6) < 0.05), "copper")
    elif kind == "pellet":
        m.fill(np.maximum(abs(y), abs(z)) < 1, dim)
        m.fill((np.maximum(abs(y), abs(z)) < 1) & (u > 0.4), mid)
        m.fill((r < 1.3) & (u > 0.7), hot)
    elif kind == "beam":
        a = x / 40 * 2 * np.pi
        for q in (0, np.pi):
            m.fill(np.hypot(y - 2.6 * np.cos(a + q), z - 2.6 * np.sin(a + q)) < 1.1, dim)
        m.fill(r < 1.5, mid)
        m.fill(r < 1.0, hot)
    elif kind == "bolt":
        w = np.floor(x / 5)
        cy = 2.6 * (np.abs((x / 5) % 2 - 1) * 2 - 1)
        cz = 1.6 * np.sin(w * 2.1)
        m.fill(np.hypot(y - cy, z - cz) < 2.0, dim)
        m.fill(np.hypot(y - cy, z - cz) < 1.4, mid)
        m.fill((np.hypot(y - cy, z - cz) < 1.2) & (u > 0.6), hot)
    else:                                         # a ball of plasma and its wake
        q = np.hypot(r, x - 12)
        b = fbm(points(m) / 2.5 + 40, 31, 2)
        m.fill((q < 5.8) & (b > 0.42), dim)
        m.fill(q < 4.2, mid)
        m.fill(q < 2.4, hot)
        m.fill((x < 9) & (r < x * 0.3) & (b > 0.48), dim)
    return m


def hit(k):
    """A shot striking metal: a star of hot splinters thrown back at -x."""
    m = fine(26, 26, 26)
    p = points(m) - np.array([0, 0, 13])
    rng = np.random.default_rng(12)
    for i in range(16):
        d = rng.normal(size=3)
        d[0] = -abs(d[0]) - 0.35
        d /= np.linalg.norm(d)
        sp = rng.uniform(0.55, 1.0)
        a, b = ((0, 7), (3.5, 11), (8, 12.8))[k]
        t = p @ d
        r = np.linalg.norm(p - t[..., None] * d, axis=-1)
        s = (t > a * sp) & (t < b * sp) & (r < (1.4, 1.1, 0.9)[k])
        m.fill(s, ("fire_yellow", "fire_orange", "fire_red")[k])
        m.fill(s & (t > (a + b) / 2 * sp), ("fire_white", "fire_yellow", "fire_orange")[k])
    if k == 0:
        m.fill(np.linalg.norm(p, axis=-1) < 3.6, "fire_white")
    return m


def puff(k, dust):
    """Smoke or kicked-up dust, five frames: a tight roll that opens out and
    comes apart."""
    u = k / 4.0
    m = fine(30, 30, 24)
    p = points(m) - np.array([0, 0, 9 + 3 * u])
    if dust:                                        # low, wide and ragged
        p = points(m) - np.array([0, 0, 2 + 2 * u])
    r = np.linalg.norm(p * np.array([1, 1, 2.2 if dust else 1.25]), axis=-1)
    d = p / np.maximum(r, 1e-3)[..., None]
    edge = (6 + 8.5 * (1 - (1 - u) ** 2)) * (0.55 + 0.75 * fbm(d * 2.2 + 30 + u * 0.4, 51 + dust, 2))
    n = fbm(p / 4.5 + 30 - d * u * 1.6, 61 + dust)
    s = (r < edge) & (n > (0.44 if dust else 0.26) + (0.2 if dust else 0.34) * u)
    cols = ("ter_rego3", "ter_rego2", "ter_rego1") if dust else ("ter_conc2", "steel2", "smoke")
    m.fill(s, cols[2])
    m.fill(s & (p[..., 2] > -1) & (n > 0.45), cols[1])
    m.fill(s & (p[..., 2] > 3) & (n > 0.5), cols[0])
    return m


def slash(k):
    """The sweep of a strike: a crescent blade of light in front (+x),
    chasing round from right to left."""
    m = fine(64, 72, 7)
    x, y, z = np.broadcast_arrays(*m._grid())
    x = x + 30
    a = np.arctan2(y, x)
    r = np.hypot(x, y)
    lo, hi = ((-1.0, 0.1), (-0.7, 0.75), (0.15, 1.0))[k]
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    w = np.sin(np.sqrt(t) * np.pi) * (4.6, 5.6, 3.2)[k]
    tilt = 3.5 + 2.4 * np.sin(a)
    s = (a > lo) & (a < hi) & (r < 33.5) & (r > 33.5 - w)
    m.fill(s & (np.abs(z - tilt) < 1.5), "cyan_dim")
    m.fill(s & (np.abs(z - tilt) < 1.5) & (r > 33.5 - w * 0.6), "cyan")
    m.fill(s & (np.abs(z - tilt) < 1.0) & (r > 32), "engine_hot")
    return m


def ward(k):
    """A shield taking a hit: a curved patch of hexagons, facing +x."""
    m = fine(14, 34, 34)
    x, y, z = np.broadcast_arrays(*m._grid())
    z = z - 17
    r = np.hypot(y, z)
    front = 6 - r * r / 34.0
    q = y / 6.0
    row = np.round(z / 5.2)
    off = (row % 2) * 0.5
    cx, cz = (np.round(q - off) + off) * 6.0, row * 5.2
    h = np.maximum(np.abs(y - cx), np.abs(y - cx) * 0.5 + np.abs(z - cz) * 0.87)
    rad = (8, 13, 16)[k]
    s = (np.abs(x - front) < 0.9) & (r < rad) & (r > (0, 3, 10)[k])
    m.fill(s & (h > 2.2), "cyan")
    m.fill(s & (h <= 2.2) & ((np.round(q - off) + row) % 3 == k % 3), "cyan_dim")
    m.fill(s & (r < 3.5) & (k == 0), "engine_hot")
    return m


def torch(k):
    """A cutting flame along +x: blue-white core, an orange skirt that
    flickers, spreading where it meets the plate."""
    m = fine(26, 16, 16)
    p = points(m) - np.array([-13, 0, 8])
    x, r = p[..., 0], np.hypot(p[..., 1], p[..., 2])
    n = fbm(p / 3.0 + 20 + np.array([-k * 1.7, 0, 0]), 71, 2)
    rad = np.where(x < 17, 1.4 + 0.13 * x, 3.6 + (x - 17) * 0.9)
    s = (r < rad * (0.55 + 0.8 * n)) & (x < 25 - 2 * (k % 2))
    m.fill(s, "fire_orange")
    m.fill(s & (r < rad * 0.62), "fire_yellow")
    m.fill((r < 1.5) & (x < 19), "engine")
    m.fill((r < 1.0) & (x < 15), "engine_hot")
    return m


def slag(k):
    """A bead of molten metal on a cut: white hot, orange, then cold."""
    m = fine(7, 7, 7)
    m.ellipsoid((0, 0, 3), (3, 3, 2.6), ("fire_orange", "fire_deep", "soot")[k])
    m.ellipsoid((0.5, 0, 3.5), (2, 2, 2.2), ("fire_white", "fire_orange", "gunmetal2")[k])
    return m


def arc(k):
    """Electricity crawling up a panel, four frames."""
    m = fine(34, 10, 34)
    rng = np.random.default_rng(90 + k)
    p = points(m)
    for i in range(3):
        a = np.array([rng.uniform(-9, 9), 0, 2.0])
        for _s in range(5):
            b = a + np.array([rng.uniform(-6, 6), rng.uniform(-2, 2), rng.uniform(4, 7)])
            ab = b - a
            t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
            d = np.linalg.norm(p - a - t[..., None] * ab, axis=-1)
            m.fill(d < 1.5, "cyan", only_empty=True)
            m.fill(d < 0.9, "engine_hot")
            a = b
    return m


def holo(k):
    """A hologram terminal page standing in the air, facing -y (the screen
    towards the camera): a frame, scrolling code and a filling ring."""
    m = fine(36, 4, 30)
    x, y, z = np.broadcast_arrays(*m._grid())
    thin = np.abs(y + 0.5) < 0.6
    edge = (np.abs(x) > 16) | (z < 1) | (z > 29)
    m.fill(thin & edge & ((np.abs(x) > 12) | ((np.abs(z - 15) > 14) & (np.abs(x) < 4))), "cyan")
    if k == 4:                                    # accepted: a tick
        for (x0, z0, x1, z1) in ((-8, 14, -3, 8), (-3, 8, 9, 22)):
            d = np.array([x1 - x0, z1 - z0], float)
            t = np.clip(((x - x0) * d[0] + (z - z0) * d[1]) / (d @ d), 0, 1)
            m.fill(thin & (np.hypot(x - x0 - t * d[0], z - z0 - t * d[1]) < 1.8), "green_glow_dim")
        return m
    rng = np.random.default_rng(5)
    rows = [rng.integers(3, 13) for _ in range(16)]
    for i in range(6):
        w = rows[(i + k * 2) % 16]
        zz = 26 - i * 4
        m.fill(thin & (np.abs(z - zz) < 1) & (x > -14) & (x < -14 + w), "cyan" if (i + k) % 3 else "engine_hot")
    a = (np.arctan2(z - 15, x - 7) / (2 * np.pi)) % 1.0
    r = np.hypot(x - 7, z - 15)
    m.fill(thin & (np.abs(r - 6.5) < 1.1), "cyan_dim")
    m.fill(thin & (np.abs(r - 6.5) < 1.1) & (a < (k + 1) / 4.0), "engine_hot")
    m.fill(thin & (np.abs(x - 7) < 2) & (np.abs(z - 15) < 2), "cyan")
    return m


def sign(kind):
    """Small floating marks: heal plus, wounded cross, cargo tag, data bit."""
    if kind == "bit":
        m = fine(4, 4, 4)
        m.box(-1, -1, 1, 1, 1, 3, "cyan")
        return m
    if kind == "bit_ok":
        m = fine(4, 4, 4)
        m.box(-1, -1, 1, 1, 1, 3, "green_glow")
        return m
    if kind == "tag":
        m = fine(16, 16, 22)
        x, y, z = np.broadcast_arrays(*m._grid())
        d = np.abs(x) + np.abs(y) + np.abs(z - 11) * 0.72
        m.fill(d < 7.5, "cyan_dim")
        m.fill((d < 7.5) & ((np.abs(x) < 1) | (np.abs(y) < 1) | (np.abs(z - 11) < 1)), "cyan")
        return m
    col, dim = ("green_glow_dim", "atlas_green") if kind == "plus" else ("red_glow_dim", "war_red2")
    n = 5 if kind == "plus" else 8
    w = n / 3.0
    m = fine(2 * n, 2 * n, 2 * n)
    x, y, z = np.broadcast_arrays(*m._grid())
    z = z - n
    s = (np.abs(y) < w * 0.7) & (((np.abs(x) < w) & (np.abs(z) < n)) | ((np.abs(z) < w) & (np.abs(x) < n)))
    m.fill(s, col)
    m.fill(s & (np.abs(y) > w * 0.7 - 1) & (np.maximum(np.abs(x), np.abs(z)) > n - 1.2), dim)
    return m


def small(kind):
    if kind == "mag":
        m = fine(6, 4, 10)
        m.box(-2, -1, 0, 2, 1, 8, "gunmetal")
        m.box(-2, -1, 2, 2, 1, 3, "steel2")
        m.box(-1, -1, 8, 2, 1, 9, "brass")
    elif kind == "casing":
        m = fine(5, 2, 2)
        m.box(-2, -1, 0, 1, 1, 2, "gold")
        m.box(1, -1, 0, 2, 1, 2, "copper")
    elif kind == "shell":
        m = fine(6, 3, 3)
        m.box(-3, -1.5, 0, -1, 1.5, 3, "brass")
        m.box(-1, -1.5, 0, 3, 1.5, 3, "war_red")
    elif kind == "cuff":
        m = fine(7, 7, 4)
        x, y, z = np.broadcast_arrays(*m._grid())
        r = np.hypot(x, y)
        m.fill((r < 3.4) & (r > 1.7) & (x > -1) & (z < 3), "steel")
        m.fill((r < 3.4) & (r > 2.4) & (x > -1) & (z > 1) & (z < 2), "cyan")
    elif kind == "pin":
        m = fine(5, 5, 2)
        m.box(-2, -2, 0, 2, 2, 1, "steel")
        m.box(-1, -1, 0, 1, 1, 1, 0)
    elif kind == "chip":                            # ore, in its own colour
        m = fine(6, 6, 6)
        m.ellipsoid((0, 0, 3), (2.9, 2.2, 2.6), "crystal")
        m.box(-3, -1, 2, -1, 1, 4, "vein")
    elif kind in ("spark", "spark_cold"):
        m = fine(5, 3, 3)
        cold = kind == "spark_cold"
        m.box(-2.5, -0.5, 1, 1.5, 0.5, 2, "cyan_dim" if cold else "fire_orange")
        m.box(-0.5, -0.5, 1, 2.5, 0.5, 2, "engine_hot" if cold else "fire_yellow")
    elif kind == "stone":
        m = fine(6, 6, 6)
        m.ellipsoid((0, 0, 3), (2.7, 2.4, 2.4), "rock2")
        m.box(-1, -2, 3, 2, 1, 5, "rock4")
    elif kind == "pock":                           # a bullet hole: blown out paint round a dark pit
        m = fine(8, 4, 8)
        m.box(-2, -1, 2, 2, 0, 5, "steel")
        m.box(-1, -1, 1, 1, 0, 6, "steel2")
        m.box(-1, 0, 2, 1, 1, 5, "gunmetal2")
        m.box(-2, 0, 3, 2, 1, 4, "gunmetal")
    elif kind == "plate":                          # armour, chipped off
        m = fine(5, 5, 3)
        m.box(-2, -1, 0, 1, 2, 1, "steel2")
        m.box(-1, -2, 1, 2, 1, 2, "gunmetal")
    elif kind == "ichor":                          # what husks have instead of blood
        m = fine(4, 4, 4)
        m.ellipsoid((0, 0, 2), (1.8, 1.4, 1.6), "umbra_violet")
        m.box(0, -1, 2, 1, 1, 3, "umbra_seam")
    else:                                          # part: a component cut free
        m = fine(18, 14, 14)
        m.box(-7, -5, 1, 7, 5, 10, "steel2")
        m.box(-8, -4, 3, 8, 4, 8, "gunmetal")
        m.box(-5, -3, 10, 5, 3, 12, "copper")
        m.box(-5, -6, 4, -2, -5, 8, "cyan")
        m.box(2, -6, 4, 5, -5, 8, "lamp_amber")
        m.box(-7, -5, 1, -5, 5, 2, "fire_orange")
        m.box(5, -5, 1, 7, 5, 2, "fire_orange")
    return m


def crate(rare, deg):
    """The strongbox of props.py with its lid swung up on the back hinge and
    the light of what is inside."""
    src = P.loot_crate(rare)
    m = V.Model(src.sx, src.sy + 8, src.sz + 14)
    m.extra.update(src.extra)
    m.extra.pop("base", None)
    g = np.zeros(m.g.shape, np.uint8)
    lid = src.g.copy()
    lid[:, :, :12] = 0
    base = src.g.copy()
    base[:, :, 12:] = 0
    g[:, 4:4 + src.sy, :src.sz] = base
    # hollow, lined and glowing inside
    x, y, z = np.broadcast_arrays(*m._grid())
    inner = (np.abs(x) < 12) & (np.abs(y) < 7)
    g[inner & (z > 6) & (z < 12) & (g != 0)] = 0
    glow = "corv_gold" if rare else "cyan_dim"
    g[inner & (z > 5) & (z < 6)] = M["umbra_seam" if rare else "cyan"]
    ring = (np.abs(x) < 13) & (np.abs(y) < 8) & ~inner & (z > 9) & (z < 12) & (g != 0)
    g[ring] = M[glow]
    a = math.radians(deg)
    hy, hz = 8.5, 12.0
    dy, dz = y - hy, z - hz
    # undo the swing (the front edge comes up and over the back)
    sy = dy * math.cos(a) - dz * math.sin(a) + hy
    sz = dy * math.sin(a) + dz * math.cos(a) + hz
    i = np.floor(x + src.sx / 2.0).astype(int)
    j = np.floor(sy + src.sy / 2.0).astype(int)
    k = np.floor(sz).astype(int)
    ok = (j >= 0) & (j < src.sy) & (k >= 12) & (k < src.sz)
    out = np.zeros(g.shape, np.uint8)
    out[ok] = lid[i[ok], j[ok], k[ok]]
    g = np.where(out != 0, out, g)
    m.g = g
    return m


# --------------------------------------------------------------- the list


def _all():
    out = {}
    for a in F.LOW_ARMS:
        out["vx_act_body_%s_kneel" % a] = lambda q=a + "_kneel": C.body(q)
    for a in SLIDE_ARMS:                             # tumble.gd: a hand trailing, or a gun in both
        for l in F.ACT_LEGS:
            out["vx_act_body_%s_%s" % (a, l)] = lambda q=a + "_" + l: C.body(q)
    for a in UP_ARMS:
        for l in ("",) + WALKS:
            q = a + ("_" + l if l else "")
            out["vx_act_body_" + q] = lambda q=q: C.body(q)
    for k in S.SETS:
        for p in F.ACT_LEGS:
            out["vx_act_legs_%s_%s" % (k, p)] = lambda k=k, p=p: S.legs(k, p)
    for k in L.TROUSERS:
        for p in F.ACT_LEGS:
            out["vx_act_legs_%s_%s" % (k, p)] = lambda k=k, p=p: L.trousers(k, p)
    for p in F.ACT_ARMS:
        for k in list(S.SETS) + list(S.LOOSE):
            out["vx_act_arms_%s_%s" % (k, p)] = lambda k=k, p=p: S.arms(k, p)
        for k in L.CLOTHES:
            out["vx_act_arms_%s_%s" % (k, p)] = lambda k=k, p=p: _sleeves(k, p)
    for k in E.LOOKS:
        for h in FALLS:
            out["vx_act_foe_%s_%s" % (k, h)] = lambda k=k, h=h: foe(k, h)
        if k.endswith("_boss") and E.LOOKS[k]["hold"]:
            for h in ("up", "bound"):
                out["vx_act_foe_%s_%s" % (k, h)] = lambda k=k, h=h: foe(k, h)
    for k in BOSS_SETS:
        for h in FALLS:
            out["vx_act_set_%s_%s" % (k, h)] = lambda k=k, h=h: fallen_set(k, h)
    out["vx_act_tool_cutter"] = tool_cutter
    out["vx_act_tool_ext"] = tool_ext
    for k in (0, 1):
        out["vx_act_tool_drill_%d" % k] = lambda k=k: tool_drill(k)
        out["vx_act_baton_%d" % k] = lambda k=k: baton(k)
        for t in ("torch", "blade"):
            out["vx_act_low_%s_%d" % (t, k)] = lambda t=t, k=k: low_tool(t, k)
    out["vx_act_medpen"] = medpen
    out["vx_act_body_heal_sit"] = lambda: C.body("heal_sit")
    for n, f in (("can", can), ("cup", cup), ("snack", snack)):
        for at in ("", "low", "lap"):
            out["vx_act_" + n + ("_" + at if at else "")] = lambda f=f, at=at: f(at)
    out["vx_act_slate"] = slate
    out["vx_act_cuffs"] = lambda: cuffs(F.model())
    for h in HUES:
        for k in range(3):
            out["vx_act_flash_%s_%d" % (h, k)] = lambda h=h, k=k: flash(h, k)
        for r in ("tracer", "needle", "slug", "pellet", "beam", "bolt", "plasma"):
            out["vx_act_rnd_%s_%s" % (r, h)] = lambda r=r, h=h: round_(r, h)
    for k in range(3):
        out["vx_act_hit_%d" % k] = lambda k=k: hit(k)
        out["vx_act_slash_%d" % k] = lambda k=k: slash(k)
        out["vx_act_ward_%d" % k] = lambda k=k: ward(k)
        out["vx_act_slag_%d" % k] = lambda k=k: slag(k)
    for k in range(5):
        out["vx_act_smoke_%d" % k] = lambda k=k: puff(k, 0)
        out["vx_act_dust_%d" % k] = lambda k=k: puff(k, 1)
        out["vx_act_holo_%d" % k] = lambda k=k: holo(k)
    for k in range(4):
        out["vx_act_torch_%d" % k] = lambda k=k: torch(k)
        out["vx_act_arc_%d" % k] = lambda k=k: arc(k)
    for k in ("plus", "cross", "tag", "bit", "bit_ok"):
        out["vx_act_" + k] = lambda k=k: sign(k)
    for k in ("mag", "casing", "shell", "cuff", "pin", "chip", "stone", "part", "spark", "spark_cold", "pock", "plate", "ichor"):
        out["vx_act_" + k] = lambda k=k: small(k)
    for r in (False, True):
        for n, d in (("half", 48), ("open", 104)):
            out["vx_act_crate_%s%s" % ("rare_" if r else "", n)] = lambda r=r, d=d: crate(r, d)
    return out


def _sleeves(k, p):
    if k not in L._garment:
        L.clothes(k)
    return L.sleeves(k, p)


MODELS = _all()


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        m = MODELS[n]()
        if not m.g.any():
            raise SystemExit("empty model " + n)
        m.export(n, blend=False, preview=False)
    print("built", len(todo))


if __name__ == "__main__":
    main()
