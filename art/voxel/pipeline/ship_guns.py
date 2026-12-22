"""Ship guns: a model for each gun type (godot/src/flight/ship_guns.gd TYPES)
in every hardpoint size, bolted to the hull by hull_fit.gd, and the same gun
shown bigger in the Ordnance Depot. Fine style (fine_kit.py).

  vx_fit_gun_<type>_<s|m|l|xl>          laser, cannon, scatter, rail, distort
  vx_fit_gun_rail_<size>_c1..c3         the railgun charging: cells light up
                                        from the breech to the muzzle
  vx_sh_sgun_<type>                     on the shop stands

Every gun faces +x with its pivot at the grid centre. Anchor (game px):
tip = barrel mouths.

Run: python3 art/voxel/pipeline/ship_guns.py [--fast] [names...]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from fine_kit import Hull  # noqa: E402

# length, barrel radius and housing width by hardpoint size (old voxels)
SIZE = {"s": (9, 1.0, 3), "m": (11, 1.3, 4), "l": (13.5, 1.6, 5.4), "xl": (17, 2.0, 7)}
F = 0.4
CELLS = 6                     # railgun charge cells


def base(size, k, high=6.0, wide=4.0):
    """Empty grid and the pivot plate every gun turns on."""
    ln, r, w = (v * k for v in SIZE[size])
    m = Hull(int(ln * 2 + 4), int(w * 2 + wide * k), int(r * 2 + high * k), F)
    hw, zc = w / 2.0, 1.6 * k + r
    a, b = -ln * 0.45, ln * 0.2
    m.prism([(b, 0), (b, hw - 0.3 * k), (b - 1.2 * k, hw + 0.8 * k), (a + k, hw + 0.8 * k), (a, hw - 0.2 * k), (a, 0)], 0, 1.7 * k, "gunmetal", bevel=0.6 * k, trim="gunmetal2")
    for x in (a + 1.0 * k, b - 1.2 * k):
        m.fill((np.hypot(m.X - x, m.AY - hw) < 0.5 * k) & (m.Z < 2.1 * k), "steel")
    return m, ln, r, hw, zc


def housing(m, x0, x1, hw, z0, z1, mat, trim, k, nose=0.35):
    c = min((x1 - x0) * nose, hw * 0.6)
    m.prism([(x1, 0), (x1, hw - c), (x1 - c, hw), (x0 + 0.5 * k, hw), (x0, hw - 0.5 * k), (x0, 0)], z0, z1, mat, bevel=0.7 * k, under=0.3 * k, trim=trim, tw=0.5 * k)


def big(size):
    return size in ("l", "xl")


def laser(size, k=1.0, charge=0):
    """Repeater: slim emitters in a finned jacket, amber lenses."""
    m, ln, r, hw, zc = base(size, k)
    housing(m, -ln * 0.42, ln * 0.08, hw, 1.3 * k, zc + r + 0.7 * k, "steel2", "steel", k)
    m.ink(m.rect(-ln * 0.38, -ln * 0.27, -1, hw - 0.3), "orange")
    m.sheet(m.rect(-ln * 0.2, -ln * 0.02, -1, hw * 0.3), "gunmetal2", 1)
    m.paint((np.abs(m.Z - zc) < 0.45 * k) & (m.AY > hw - 0.6) & (m.X > -ln * 0.3) & (m.X < -ln * 0.04), "laser")
    end, rr = ln * 0.86, max(r * 0.62, 0.62)
    y = max(hw * 0.55, rr + 0.25)
    for z in ((zc - r * 0.55, zc + r * 0.75) if big(size) else (zc,)):
        m.tube((0, y, z), (end, y, z), rr * 0.8, "gunmetal")
        m.tube((ln * 0.05, y, z), (ln * 0.4, y, z), rr + 0.2 * k, "steel")
        for q in np.arange(0.46, 0.76, 0.075):
            m.tube((ln * q, y, z), (ln * q + 0.42 * k, y, z), rr + 0.35 * k, "steel2")
        m.tube((end - 1.3 * k, y, z), (end, y, z), rr + 0.2 * k, "gunmetal2")
        m.fill((m.X > end - 0.7 * k) & (np.hypot(m.AY - y, m.Z - z) < rr * 0.85), "laser", only_solid=True)
    for s in (1, -1):
        m.anchor("tip", end + 0.4 * k, y * s)
    return m


def cannon(size, k=1.0, charge=0):
    """Autocannon: a fat stepped barrel, slotted brake, belt and drum."""
    m, ln, r, hw, zc = base(size, k)
    housing(m, -ln * 0.44, ln * 0.12, hw, 1.3 * k, zc + r + 0.6 * k, "olive", "olive2", k, 0.2)
    m.ink(m.rect(-ln * 0.4, -ln * 0.32, -1, hw - 0.4), "hazard")
    m.sheet(m.rect(-ln * 0.24, ln * 0.04, -1, hw * 0.5), "gunmetal", 1)
    # drum on the port side, belt over the top
    yd = hw + 0.4 * k
    q = np.hypot(m.X + ln * 0.17, m.Z - zc)
    m.fill((q < r + 0.8 * k) & (m.Y > hw - 0.6 * k) & (m.Y < yd + 0.9 * k), "gunmetal")
    m.fill((q < r + 0.1 * k) & (m.Y > yd) & (m.Y < yd + 1.3 * k), "ochre")
    m.fill((np.abs(m.X + ln * 0.17) < 0.9 * k) & (m.Y > hw * 0.2) & (m.Y < hw + 0.6 * k) & (np.abs(m.Z - zc - r - 0.8 * k) < 0.5 * k), "ochre")
    m.paint((np.abs(m.X + ln * 0.17) < 0.9 * k) & (m.Z > zc + r) & (np.mod(np.floor(m.Y / F), 2) == 0), "gunmetal2", only=("ochre",))
    two = big(size)
    y, rr = (r * 1.0, r * 0.85) if two else (0.0, r * 1.1)
    end = ln * 0.84
    m.tube((0, y, zc), (end, y, zc), rr * 0.75, "gunmetal")
    m.tube((0, y, zc), (ln * 0.36, y, zc), rr + 0.25 * k, "steel2")
    m.tube((ln * 0.36, y, zc), (ln * 0.42, y, zc), rr + 0.45 * k, "olive2")
    m.tube((ln * 0.55, y, zc), (ln * 0.59, y, zc), rr * 0.75 + 0.3 * k, "steel2")
    m.tube((end - 2.4 * k, y, zc), (end, y, zc), rr + 0.45 * k, "gunmetal2")
    for x in (end - 1.8 * k, end - 0.9 * k):
        m.tube((x, y, zc), (x + 0.42 * k, y, zc), rr + 0.45 * k, "dark")
    m.tube((end - 0.4 * k, y, zc), (end + 0.1, y, zc), rr * 0.6, "dark")
    for s in ((1, -1) if two else (1,)):
        m.anchor("tip", end + 0.4 * k, y * s)
    return m


def scatter(size, k=1.0, charge=0):
    """Scattergun: a fan of short wide barrels in a clamp, shells on top."""
    m, ln, r, hw, zc = base(size, k)
    housing(m, -ln * 0.44, ln * 0.14, hw + 0.2 * k, 1.3 * k, zc + r + 0.3 * k, "ochre", "ochre2", k, 0.1)
    m.ink(m.rect(-ln * 0.41, -ln * 0.35, -1, hw), "dark")
    for x in np.arange(-0.27, 0.05, 0.09):          # shells in clips
        m.tube((ln * x, 0, zc + r + 0.5 * k), (ln * x, hw * 0.62, zc + r + 0.5 * k), 0.42 * k, "rust")
        m.fill((np.abs(m.X - ln * x) < 0.45 * k) & (np.abs(m.AY - hw * 0.68) < 0.35 * k) & (np.abs(m.Z - zc - r - 0.5 * k) < 0.5 * k), "gold")
    n = 2 if big(size) else 1
    end, rr = ln * 0.62, r * 0.72
    for j in range(n + 1):
        y0, y1 = hw * 0.7 * j / n, (hw + 0.7 * k) * j / n
        ex = end - 0.7 * k * j
        for z, dz in ((zc - r * 0.5, -0.1 * k), (zc + r * 0.55, 0.35 * k)):
            m.tube((ln * 0.05, y0, z), (ex, y1, z + dz), rr, "steel2")
            m.tube((ex - 1.2 * k, y1, z + dz), (ex, y1, z + dz), rr + 0.25 * k, "gunmetal2")
            m.tube((ex - 0.6 * k, y1, z + dz), (ex + 0.1, y1, z + dz), rr * 0.65, "dark")
        for s in ((1, -1) if j else (1,)):
            m.anchor("tip", ex + 0.4 * k, y1 * s)
    m.fill((np.abs(m.X - ln * 0.34) < 0.6 * k) & (m.AY < hw + 0.7 * k) & (m.Z > zc - r - 0.7 * k) & (m.Z < zc + r + 0.9 * k), "gunmetal")
    m.fill((np.abs(m.X - ln * 0.34) < 0.7 * k) & (np.abs(m.AY - hw - 0.3 * k) < 0.35 * k) & (np.abs(m.Z - zc) < 0.5 * k), "steel")
    return m


def rail(size, k=1.0, charge=0):
    """Railgun: two long rails in copper coils; the cells between them light
    up as it charges (charge 0..3)."""
    m, ln, r, hw, zc = base(size, k)
    housing(m, -ln * 0.46, ln * 0.02, hw, 1.3 * k, zc + r + 0.7 * k, "white2", "steel", k)
    m.sheet(m.rect(-ln * 0.36, -ln * 0.12, -1, hw * 0.45), "gunmetal", 1)
    lit = round(CELLS * charge / 3.0)
    m.ink(m.rect(-ln * 0.33, -ln * 0.15, -1, hw * 0.25), ("dark", "engine_dim", "engine", "engine_hot")[charge])
    m.paint((np.abs(m.Z - zc) < 0.45 * k) & (m.AY > hw - 0.6) & (m.X > -ln * 0.36) & (m.X < -ln * 0.08), "engine_dim" if charge < 2 else "engine")
    y, end = max(r * 0.95, 1.0), ln * 0.95
    m.fill((m.X > 0) & (m.X < end) & (np.abs(m.AY - y) < 0.55 * k) & (np.abs(m.Z - zc) < r * 0.85), "steel")
    m.fill((m.X > end - 1.5 * k) & (m.X < end) & (np.abs(m.AY - y) < 0.75 * k) & (np.abs(m.Z - zc) < r * 1.05), "white2")
    step = (end - 1.6 * k - ln * 0.05) / CELLS
    for i in range(CELLS):
        x = ln * 0.05 + step * (i + 0.5)
        if i % 2 == 0 or big(size):
            m.fill((np.abs(m.X - x - step * 0.5) < step * 0.2) & (m.AY < y + 1.0 * k) & (np.abs(m.Z - zc) < r + 0.6 * k), "orange2")
        c = "gunmetal2" if i >= lit else ("engine_hot" if charge == 3 else "engine")
        m.fill((np.abs(m.X - x) < step * 0.33) & (m.AY < y - 0.3 * k) & (np.abs(m.Z - zc) < r * (0.5 if i >= lit else 0.8)), c)
    if charge == 3:
        m.fill((m.X > end - 1.5 * k) & (m.X < end + 0.4 * k) & (m.AY < y - 0.5 * k) & (np.abs(m.Z - zc) < r * 0.6), "engine_hot")
    m.anchor("tip", end + 0.5 * k, 0)
    return m


def distort(size, k=1.0, charge=0):
    """Distortion cannon: matte black, shrinking field discs, a violet orb
    held in a claw."""
    m, ln, r, hw, zc = base(size, k)
    housing(m, -ln * 0.44, ln * 0.04, hw, 1.3 * k, zc + r + 0.6 * k, "umbra_black", "umbra_violet", k, 0.45)
    m.ink(m.rect(-ln * 0.36, -ln * 0.06, -1, 0.4 * k), "umbra_violet")
    m.paint((np.abs(m.Z - zc) < 0.45 * k) & (m.AY > hw - 0.6) & (m.X > -ln * 0.34) & (m.X < -ln * 0.1), "umbra_seam")
    m.tube((0, 0, zc), (ln * 0.6, 0, zc), r * 0.55, "umbra_violet", yside=False)
    for i, q in enumerate((0.1, 0.22, 0.34, 0.46)):
        rr = (r + 1.1 * k) * (1.0 - 0.13 * i)
        m.tube((ln * q, 0, zc), (ln * q + 0.5 * k, 0, zc), rr, "steel2", yside=False)
        m.tube((ln * q + 0.5 * k, 0, zc), (ln * q + 0.95 * k, 0, zc), rr * 0.72, "umbra_violet", yside=False)
    o = ln * 0.72
    m.fill(np.sqrt((m.X - o) ** 2 + m.Y ** 2 + (m.Z - zc) ** 2) < r * 0.95, "umbra_seam")
    m.tube((ln * 0.54, r * 0.7, zc), (o, r * 1.65, zc), 0.5 * k, "umbra_black")
    m.tube((o, r * 1.65, zc), (o + r * 1.5, r * 0.8, zc), 0.45 * k, "steel2")
    m.tube((ln * 0.54, 0, zc + r * 0.7), (o, 0, zc + r * 1.6), 0.5 * k, "umbra_black", yside=False)
    m.tube((o, 0, zc + r * 1.6), (o + r * 1.4, 0, zc + r * 0.9), 0.45 * k, "steel2", yside=False)
    m.anchor("tip", o + r * 1.6, 0)
    return m


GUNS = {"laser": laser, "cannon": cannon, "scatter": scatter, "rail": rail, "distort": distort}
MODELS = {}
for _k, _fn in GUNS.items():
    for _s in SIZE:
        MODELS["vx_fit_gun_%s_%s" % (_k, _s)] = (lambda fn, s: lambda: fn(s))(_fn, _s)
    MODELS["vx_sh_sgun_" + _k] = (lambda fn: lambda: fn("m", 1.1))(_fn)
for _s in SIZE:
    for _c in (1, 2, 3):
        MODELS["vx_fit_gun_rail_%s_c%d" % (_s, _c)] = (lambda s, c: lambda: rail(s, 1.0, c))(_s, _c)


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print("%-24s %dx%dx%d, anchors %s" % (n, m.sx, m.sy, m.sz, {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
