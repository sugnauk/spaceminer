"""Rustbanner warships, second wave (scavenger clans, concept sheet
factions_d.png). Run from the repo root:

    python3 art/voxel/pipeline/rust2.py [name ...] [--fast]

--fast skips the Blender .blend and preview render. Same colour language as
rustbanner.py: patched gunmetal / rust hulls with olive, ochre and rust
plates, hazard stripes, green cloth banners with ochre chevrons, ochre
lattice cranes with hanging crates, mismatched containers, green thrusters.

  vx_rust_interceptor  hot-rod: two huge barrel thrusters, blower scoop, tail fins
  vx_rust_corvette     armed salvage tug: big forward pincer on an arm, tow winch
  vx_rust_destroyer    giant harpoon launcher along the spine, cable winch, offset bridge
  vx_rust_cruiser      junk-built from two mismatched hulls, four turrets, outrigger
  vx_rust_battleship   stacked salvage-armour terraces, triple turrets, plough prow
  vx_rust_carrier      open container hangar bays either side of a runway, crane
  vx_rust_repair       repair tender: cranes, welding arms, scrap hopper
  vx_rust_shipyard     scrapyard: cradle with a half-built hull, gantry, junk piles

(vx_rust_capital serves as the dreadnought and vx_rust_raider as the gunship.)
Anchors: engine (one per thruster, rear face), muzzle (weapon tips), lights
(red port, green starboard, white tail); carrier: bays; repair: repair;
shipyard: lights, berth, sparks.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
import lived_in  # noqa: E402
import kit_ships as K  # noqa: E402
import kit_hulls as H  # noqa: E402
import kit_fleet as F  # noqa: E402
import kit_hulls_t45 as C  # noqa: E402
import kit_rust as R  # noqa: E402
import kit_rust2 as R2  # noqa: E402
from kit_hulls import blk, rect  # noqa: E402
from kit_fleet import sym  # noqa: E402


def wedge(m, pts, z0, z1, mat, **kw):
    m.polygon(pts, z0, z1 - 0.01, mat, **kw)
    return C.poly2d(m, pts)


def flames(m, mask, x0, x1, seed=0):
    """Hot-rod flame tongues painted along -x over a masked area."""
    x, y = m.xy()
    rng = np.random.default_rng(seed)
    ph = rng.uniform(0, 6)
    t = (x - x0) / max(x1 - x0, 1e-6)
    wave = np.abs(np.sin(y * 0.9 + ph)) * 3.0 + 1.0
    m.paint_top(mask & (x > x0) & (x - x0 < wave * (1.0 + 2.0 * (1 - t)) + 2), "ochre")
    m.paint_top(mask & (x > x0) & (x - x0 < wave * 0.6 + 1), "rusty")


# --------------------------------------------------------------- interceptor


def interceptor():
    m = V.Model(30, 22, 12)
    # two oversized barrel thrusters (hot-rod drums) flanking the cockpit
    for s in (1, -1):
        R.barrel_engine(m, -14.5, 3, 6.0 * s, 5, 4.4, bands=("ochre", "rusty"))
        # chrome exhaust headers along the drum flank
        for k in range(4):
            K.line(m, [(-1 - 3 * k, 10.3 * s), (-3 - 3 * k, 10.3 * s)], 3, "steel")
    # needle fuselage between the drums
    f = wedge(m, [(14.9, 0.5), (14.9, -0.5), (9, -2.6), (-11, -3.2), (-11, 3.2), (9, 2.6)], 0, 6, "rusty")
    m.paint_top(H.ring(f), "rust2")
    flames(m, f & (m.xy()[0] > 4), 4, 15, seed=3)
    m.paint_top(f & (m.xy()[0] > 12.5), "hazard_k")
    # cockpit bubble
    cp = wedge(m, [(5, 0), (2.5, -1.7), (-1.5, -1.7), (-1.5, 1.7), (2.5, 1.7)], 6, 7, "glass")
    m.paint_top(cp & (m.xy()[0] > 0.5), "green_glow_dim")
    K.paint(m, 3.5, 0.5, "green_glow")
    # supercharger blower behind the cockpit: ochre scoop, dark intake, belts
    blk(m, -8, -2, -2, 2, 6, 9, "gunmetal")
    blk(m, -6, -1, -1.5, 1.5, 9, 11, "ochre")
    blk(m, -2, -1, -1, 1, 9, 11, "dark")
    for xx in (-7, -5, -3):
        K.v(m, xx + 0.5, 1.5, 8, "steel")
        K.v(m, xx + 0.5, -1.5, 8, "steel")
    K.v(m, -5.5, 0.5, 11, "hazard_k")
    # stubby nose guns
    for s in (1, -1):
        K.line(m, [(3, 2.2 * s), (12.5, 2.2 * s)], 3, "gunmetal")
        K.v(m, 12.5, 2.2 * s, 3, "dark")
        K.v(m, 6, 2.2 * s, 3, "ochre")
        m.anchor("muzzle", 13, 2.2 * s)
    # tall raked tail fins on the drums (hot-rod fins)
    for s in (1, -1):
        for k in range(9, 12):
            d = (k - 9) * 1.0
            K.line(m, [(-12 - d, 6 * s), (-8 - d, 6 * s)], k, "ochre" if k < 11 else "hazard_k")
        K.v(m, -9.5, 6 * s, 11, "green_glow")
    # canard spikes at the drum fronts
    for s in (1, -1):
        R2.beam(m, (2, 9.5 * s), (6, 10.5 * s), 4, 6, "ochre2", w=1.4)
    F.nav(m, 0, 10.5, -11.5, 0)
    return m


# ------------------------------------------------------------------ corvette


def corvette():
    m = V.Model(58, 32, 22)
    # aft body: chunky hull and wide engine block
    R.plate(m, -21, 4, -8, 8, 0, 10, base="hazard_k", seed=101, patch=0.6)
    R.plate(m, -27, -18, -12, 12, 0, 13, base="rusty", seed=102)
    R.gbell(m, -29, 6, 6.5, 4.4, length=5)
    R.gbell(m, -29, -6, 6.5, 4.4, length=5)
    # side sponsons with guns
    for s in (1, -1):
        R.plate(m, -17, -1, *sym(s, 8, 12.5), 0, 8, base="olive2", seed=103 + s)
        R.gun_turret(m, -9, 10.3 * s, 8, r=2.3, barrel=6, angle=0.2 * s)
    # forward cab and push bumper
    R.plate(m, 2, 14, -6, 6, 0, 9, base="olive2", seed=105, patch=0.5)
    R.plate(m, 0, 10, -5, 5, 8, 13, base="rusty", seed=106, patch=0.4, under=None)
    cut = rect(m, 7, 10, -4, 4)
    K.cut_above(m, cut, 12)
    R.windscreen(m, cut)
    R.front_skin(m, -4, 4, rows=(10, 11), only=("rusty", "dark", "glass"))
    blk(m, 13, 16, -10, 10, 1, 7, "hazard_k")
    H.wall_x(m, -10, 10, lambda yy, z: "hazard" if (int(np.floor(yy)) + z) % 4 < 2 else None,
             only=("hazard_k",), z0=1, z1=7)
    K.hazard(m, 13, -10, 15.5, 10, period=1)
    for s in (1, -1):
        blk(m, 12, 17, *sym(s, 9, 11), 0, 8, "rusty")
    # articulated claw arm: shoulder on the deck, elbow up, wrist ahead of the bumper
    sh, el, wr = (-8, 0, 11), (3, 0, 19.5), (17, 0, 9)
    blk(m, -11, -5, -3.5, 3.5, 9, 12, "gunmetal")
    R2.joint(m, sh, 2.6, lamp=False)
    R2.banded_rod(m, sh, el, 2.0, "ochre", step=3.0)
    R2.banded_rod(m, el, wr, 1.8, "ochre", step=3.0)
    for s in (1, -1):
        R2.rod(m, (-4, 2.8 * s, 11), (5, 2.8 * s, 16.5), 0.7, "steel")       # hydraulic rams
        R2.rod(m, (-4, 2.8 * s, 11), (0, 2.8 * s, 13.4), 1.0, "gunmetal")
    R2.joint(m, el, 2.4)
    blk(m, 16, 20, -3, 3, 5, 11, "rusty")                  # wrist
    K.v(m, 18.5, 0.5, 11, "green_glow")
    R2.pincer(m, 19, 0, 5, 10, 9.5, 10.0, seed=1)
    # tow winch and salvaged crates on the aft deck
    R2.spool(m, -23, 0, 16, 3.0, 9)
    R.crate(m, -17, -12, 2, 7, 10, 14, body="red2", seed=107)
    R.crate(m, -17, -12, -7, -2, 10, 13, body="steel2", seed=108)
    R.skin(m, -27, 17, seed=109, ports=(5,), hazard_rows=(2,), hazard_x=(-17, -1))
    R.banner(m, -16, -11, -1, -6, -12.6, drop=5, seed=110)
    R.banner(m, -16, -12, 1, 6, 12.6, drop=5, cloth="ochre", trim="ochre2", emblem="rusty", seed=111)
    for (lx, ly) in ((4, 5), (-24, -10), (-4, -7)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, 1, 6.5, -26.5, 0)
    return m


# ------------------------------------------------------------------ destroyer


def destroyer():
    m = V.Model(96, 40, 26)
    # long narrow keel hull, tapered bow under the harpoon
    wedge(m, [(-38, -8), (22, -8), (32, -4), (32, 4), (22, 8), (-38, 8)], 0, 2, "gunmetal")
    hm = wedge(m, [(-37, -7), (21, -7), (31, -3), (31, 3), (21, 7), (-37, 7)], 2, 9, "olive2")
    R.patchwork(m, hm, seed=201)
    # sponsons (starboard one carries the bridge tower)
    for s in (1, -1):
        R.plate(m, -30, 4, *sym(s, 7, 14), 0, 8, base="hazard_k", seed=202 + s)
        R.plate(m, -26, -12, *sym(s, 13, 17), 0, 6, base="rusty", seed=204 + s, under=None)
    R.gun_turret(m, -2, 11 * 1, 8, r=2.4, barrel=6, angle=0.25)
    R.gun_turret(m, -26, 10.5, 8, r=2.4, barrel=6, angle=0.4)
    R.plate(m, -16, -4, -14, -7, 7, 19, base="olive2", seed=206, patch=0.6, under=None)
    R.plate(m, -14, -6, -13, -8, 18, 21, base="rusty", seed=207, patch=0.5, under=None)
    R.skin(m, -16, -4, seed=208, ports=(15, 16), port_step=2, only=("olive2", "dark", "rusty"), sides=(-1,))
    R.front_skin(m, -13.5, -7.5, rows=(15, 16), only=("olive2", "dark"))
    H.mast(m, -10.5, -10.5, 21, 5, lamp="green_glow", bars=((2, 1),), mat="steel2")
    K.dish(m, -13.5, -11.5, 21, r=1.4, mat="ochre")
    # harpoon launcher: rails, coil rings, the harpoon itself
    for yr in (-3.5, 2.5):
        blk(m, -30, 30, yr, yr + 1, 9, 11, "rusty")
        for xx in range(-30, 30, 5):
            K.v(m, xx + 0.5, yr + 0.5, 10, "ochre2")
    R2.harpoon(m, -22, 47.5, 0, 13, head=15, barb=9.0)
    for i, xr in enumerate(range(-20, 30, 8)):
        R2.coil_ring(m, xr, 0, 13, 4.6, w=2.0, mat="ochre" if i % 2 == 0 else "rusty")
        blk(m, xr - 0.5, xr + 2.5, -5, 5, 8, 10, "gunmetal")
    # cable winch at the tail of the launcher
    R2.spool(m, -29, 0, 14, 4.2, 12)
    K.line(m, [(-29, 0.5), (-22, 0.5)], 15, "steel2")
    K.line(m, [(-29, -0.5), (-22, -0.5)], 15, "dark")
    # engines
    R.plate(m, -42, -34, -12, 12, 0, 12, base="rusty", seed=209)
    for (yb, zb, rb) in sorted([(0, 5.5, 4.4), (8.5, 5, 3.6), (-8.5, 5, 3.6)], key=lambda t: t[1]):
        R.gbell(m, -45, yb, zb, rb, length=5)
    R.skin(m, -42, 32, seed=210, ports=(5,), only=R.BASES, hazard_rows=(2,), hazard_x=(-28, 2))
    R.banner(m, -24, -18, -1, -9, -17.6, drop=6, seed=211)
    R.banner(m, -10, -4, 1, 9, 14.6, drop=7, seed=212)
    R.banner(m, -20, -16, 1, 13, 17.6, drop=5, cloth="ochre", trim="ochre2", emblem="rusty", seed=213,
             top_emblem=False)
    for (lx, ly) in ((24, 4), (-36, 10), (-36, -10), (12, -6)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -22, 17.0, -41.5, 0)
    return m


# ------------------------------------------------------------------- cruiser


def cruiser():
    m = V.Model(120, 48, 30)
    # fore segment: a salvaged olive bow welded on, offset to port
    yo = 2.0
    wedge(m, [(10, -10 + yo), (46, -9 + yo), (58, -3 + yo), (58, 3 + yo), (46, 9 + yo), (10, 10 + yo)],
          0, 3, "gunmetal")
    fm = wedge(m, [(10, -9.5 + yo), (45, -8.5 + yo), (56, -2.5 + yo), (56, 2.5 + yo), (45, 8.5 + yo),
                   (10, 9.5 + yo)], 3, 12, "olive2")
    R.patchwork(m, fm, seed=301, density=1.2)
    R.plate(m, 22, 40, -6 + yo, 6 + yo, 11, 15, base="olive", seed=302, patch=0.8)
    # aft segment: wider rusty box hull of a different ship
    R.plate(m, -48, 14, -15, 15, 0, 14, base="hazard_k", seed=303)
    R.plate(m, -44, 8, -11, 11, 13, 17, base="rusty", seed=304, patch=0.8)
    # weld seam: hazard collar where the two hulls meet
    blk(m, 10, 14, -12 + yo, 12 + yo, 0, 15, "ochre")
    H.walls(m, 10, 14, lambda xx, z: "hazard" if z % 4 < 2 else "hazard_k", only=("ochre",))
    K.hazard(m, 10, -12 + yo, 13.9, 12 + yo, period=1)
    # forward cabin
    R.plate(m, 40, 50, -4 + yo, 4 + yo, 11, 15, base="rusty", seed=305, patch=0.5, under=None)
    cut = rect(m, 46, 50, -3 + yo, 3 + yo)
    K.cut_above(m, cut, 14)
    R.windscreen(m, cut)
    # four turrets: two on the bow, two aft (one superfiring)
    R2.big_turret(m, 34, yo, 14, r=3.6, barrels=2, length=10, seed=320)
    R2.big_turret(m, 19, yo, 14, r=3.6, barrels=2, length=9, seed=321)
    R2.big_turret(m, -36, 0, 16, r=3.8, barrels=2, length=9, seed=322)
    R.gun_turret(m, -2, 8, 17, r=3.0, barrel=7, angle=0.5)
    # offset bridge tower and mast
    R.plate(m, -24, -8, -10, 3, 16, 26, base="olive2", seed=306, patch=0.7, under=None)
    R.plate(m, -20, -12, -8, 0, 25, 28, base="ochre2", seed=307, patch=0.5, under=None)
    R.skin(m, -24, -8, seed=308, ports=(22, 23), port_step=2, only=("olive2", "dark", "ochre2"))
    R.front_skin(m, -9, 2, rows=(22, 23), only=("olive2", "dark"))
    H.mast(m, -15.5, -3.5, 28, 7, lamp="green_glow", bars=((3, 2),), mat="steel2")
    R.dish(m, -19, 0, 26, r=2.6)
    # starboard outrigger: a salvaged barrel engine strapped on with girders
    for xg in (-40, -26):
        R2.beam(m, (xg, -14), (xg + 3, -18), 4, 8, "rusty", w=2.0)
    R.barrel_engine(m, -50, -12, -19.5, 6, 4.0)
    R.cannon(m, -14, 6, -19.5, 7, r=1.2)
    # port side: strapped container stack
    rng = np.random.default_rng(309)
    for k, x0 in enumerate((-38, -29, -20)):
        z = 0
        for n in range(2):
            body = R.CRATE_MATS[int(rng.integers(len(R.CRATE_MATS)))]
            R.crate(m, x0, x0 + 8.6, 15, 21, z, z + 6, body=body, seed=310 + k * 3 + n)
            z += 6
    # junk on deck
    R.junk(m, rect(m, -44, 8, -11, 11) & ~rect(m, -26, -6, -12, 5), 8, seed=311)
    # engines
    R.plate(m, -54, -46, -14, 14, 0, 16, base="rusty", seed=312)
    R.skin(m, -54, -46, seed=313, ports=(12,))
    for (yb, zb, rb) in sorted([(6.5, 5.5, 4.2), (-6.5, 5.5, 4.2), (0, 13, 3.6)], key=lambda t: t[1]):
        R.gbell(m, -58, yb, zb, rb, length=5)
    R.skin(m, -48, 58, seed=314, ports=(8,), only=R.BASES + ("olive2",), hazard_rows=(3,), hazard_x=(-6, 8))
    # banners: big green drape at the weld seam, more along the aft hull
    R.banner(m, 0, 9, -1, -4, -15.6, drop=10, seed=315)
    R.banner(m, 0, 9, 1, 4, 15.6, drop=9, seed=316)
    R.banner(m, 24, 30, -1, -3, -6.6, drop=7, seed=317, cloth="ochre", trim="ochre2", emblem="rusty")
    R.banner(m, -44, -40, -1, -8, -15.6, drop=8, seed=318, top_emblem=False)
    R.flag_pole(m, 4, -2, 17, 7, length=5)
    for (lx, ly) in ((52, 2), (-30, 13), (30, -6), (-46, -12)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -30, 15.0, -53.5, 0)
    return m


# --------------------------------------------------------------- battleship


def battleship():
    m = V.Model(144, 58, 40)
    x, y = m.xy()
    # plough prow: wide low wedge
    wedge(m, [(36, -20), (58, -14), (70, -5), (70, 5), (58, 14), (36, 20)], 0, 4, "gunmetal")
    pr = wedge(m, [(36, -19), (57, -13), (68, -4), (68, 4), (57, 13), (36, 19)], 4, 9, "rusty")
    R.patchwork(m, pr, seed=401)
    m.paint_top(pr & (x > 60), "ochre")
    K.chevrons(m, 52, -10, 66, 10, period=2)
    # main hull
    wedge(m, [(-58, -21), (40, -21), (40, 21), (-58, 21)], 0, 3, "gunmetal")
    hm = wedge(m, [(-56, -20), (40, -20), (40, 20), (-56, 20)], 3, 13, "olive2")
    R.patchwork(m, hm, seed=402)
    # stacked salvage-armour terraces
    R.plate(m, -46, 34, -15, 15, 12, 19, base="hazard_k", seed=403)
    R.plate(m, -26, 16, -10, 10, 18, 25, base="rusty", seed=404)
    R.plate(m, -18, 4, -7, 7, 24, 30, base="olive2", seed=405, patch=0.7, under=None)
    R.skin(m, -18, 4, seed=406, ports=(27, 28), port_step=2, only=("olive2", "dark"))
    R.front_skin(m, -6, 6, rows=(27, 28), only=("olive2", "dark"))
    R.skin(m, -26, 16, seed=407, ports=(21,), port_step=2, only=R.BASES)
    R.front_skin(m, -9, 9, rows=(21,), only=R.BASES)
    H.mast(m, -12.5, 3.5, 30, 8, lamp="green_glow", bars=((3, 2), (6, 1)), mat="steel2")
    H.mast(m, -9.5, -3.5, 30, 5, lamp="lamp_red", bars=(), mat="steel2")
    R.dish(m, -3, 0, 30, r=3.0)
    # hung armour slabs on the hull sides: mismatched, riveted, gaps between
    rng = np.random.default_rng(408)
    xs = -54
    while xs < 34:
        w = int(rng.integers(6, 11))
        mat = R.wpick(rng, (("rusty", 3), ("ochre2", 2), ("olive", 2), ("gunmetal", 2), ("ochre", 1)))
        for s in (1, -1):
            zt = int(rng.integers(9, 13))
            blk(m, xs, xs + w - 1, *sym(s, 20, 22), 1, zt, mat)
            K.v(m, xs + 1, 21.5 * s, zt - 1, "dark")
            K.v(m, xs + w - 2.5, 21.5 * s, zt - 1, "dark")
        xs += w
    # broadside sponsons with turrets
    for s in (1, -1):
        for xc in (-30, 6):
            R.plate(m, xc - 7, xc + 7, *sym(s, 21, 27), 2, 12, base="hazard_k", seed=409 + xc + s)
            R.gun_turret(m, xc, 24 * s, 12, r=2.6, barrel=6, angle=0.35 * s)
    # three triple turrets: two forward (superfiring), one aft facing back
    R2.big_turret(m, 44, 0, 9, r=5.0, barrels=3, length=17, seed=410)
    R2.big_turret(m, 24, 0, 19, r=5.0, barrels=3, length=19, seed=411)
    R2.big_turret(m, -38, 0, 19, r=4.6, barrels=2, length=13, angle=np.pi, seed=412)
    # banners: huge drapes over the terrace edges
    R.banner(m, -16, -4, -1, -6, -15.6, drop=13, seed=413)
    R.banner(m, -16, -4, 1, 6, 15.6, drop=12, seed=414)
    R.banner(m, 2, 10, -1, -14, -20.6, drop=9, seed=415, cloth="ochre", trim="ochre2", emblem="rusty")
    R.banner(m, -50, -44, 1, 14, 20.6, drop=8, seed=416, top_emblem=False)
    R.flag_pole(m, 10, 6.5, 25, 8, length=5)
    R.flag_pole(m, 10, -6.5, 25, 8, length=5)
    R.junk(m, rect(m, -46, 34, -15, 15) & ~rect(m, -26, 16, -10, 10) & ~rect(m, -44, -32, -6, 6)
           & ~rect(m, 18, 30, -6, 6), 10, seed=417, hgt=(1, 3))
    # aft engine block
    R.plate(m, -66, -54, -22, 22, 0, 24, base="rusty", seed=418)
    R.skin(m, -66, -54, seed=419, ports=(18,), hazard_rows=(4, 5), hazard_x=(-66, -54))
    R.plate(m, -64, -56, -18, -4, 23, 27, base="hazard_k", seed=421, under=None)
    R.junk(m, rect(m, -66, -54, 2, 21), 5, seed=422, hgt=(1, 3))
    for (sx_, sy_) in ((-60, 12), (-60, -11)):
        m.cylinder((sx_, sy_, 24), 2.2, 9.0, "z", "rusty")
        m.cylinder((sx_, sy_, 28), 2.6, 1.0, "z", "ochre")
        m.cylinder((sx_, sy_, 32), 2.6, 1.0, "z", "hazard_k")
        m.cylinder((sx_, sy_, 33), 1.3, 1.0, "z", "green_glow_dim")
        K.v(m, sx_, sy_, 33, "green_glow")
    bells = [(7.5, 6, 4.8), (-7.5, 6, 4.8), (17.5, 6, 4.0), (-17.5, 6, 4.0), (11, 16.5, 4.4), (-11, 16.5, 4.4),
             (0, 16.5, 4.0)]
    for (by, bz, br) in sorted(bells, key=lambda t: t[1]):
        R.gbell(m, -70, by, bz, br, length=5)
    R.skin(m, -56, 40, seed=420, ports=(8,), only=R.BASES + ("olive2",))
    for (lx, ly) in ((38, 17), (-52, 17), (-52, -17), (20, -14), (-20, 14)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, 20, 27.0, -65.5, 0)
    return m


# ------------------------------------------------------------------- carrier


def carrier():
    m = V.Model(134, 58, 32)
    x, y = m.xy()
    # spine hull with truss frames under the bay racks
    wedge(m, [(-56, -9), (52, -9), (64, -4), (64, 4), (52, 9), (-56, 9)], 0, 8, "olive2")
    R.patchwork(m, rect(m, -56, 64, -9, 9) & (m.heights() == 8), seed=501)
    for yt in (-26.5, -16.5, 15.5, 25.5):
        R.truss(m, -44, 40, yt, 0, 6, step=4)
    blk(m, -44, 40, -27, 27, 6, 7, "gunmetal")
    # central runway deck (raised), launch ramp over the bow
    blk(m, -46, 60, -7, 7, 8, 10, "deck2")
    rw = rect(m, -46, 60, -7, 7)
    R.patchwork(m, rw, seed=509, density=0.9, raise_frac=0.0, size=(3, 7),
                table=(("gunmetal", 3), ("deck", 2), ("olive2", 2), ("rusty", 1), ("gunmetal2", 2)))
    m.paint_top(rw & (np.abs(y) > 5.6), "hazard_k")
    m.paint_top(rw & (np.abs(y) > 5.6) & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard")
    m.paint_top(rw & (np.abs(y) < 0.6) & (np.mod(np.floor(x + m.cx), 4) == 0), "green_glow_dim")
    for xx in range(-44, 60, 8):
        K.paint(m, xx + 0.5, 4.5, "green_glow")
        K.paint(m, xx + 0.5, -4.5, "green_glow")
    K.chevrons(m, 50, -5, 59, 5, period=2)
    blk(m, 58, 64, -5, 5, 6, 9, "ochre2")
    K.hazard(m, 60, -5, 63.5, 5, period=1)
    # open container hangar bays, five each side, opening toward the runway
    rng = np.random.default_rng(502)
    mats = ("red2", "steel2", "olive", "blue2", "ochre", "rust2", "steel", "red2", "olive", "blue2")
    k = 0
    for s in (1, -1):
        for i, x0 in enumerate(range(-40, 36, 15)):
            body = mats[k % len(mats)]
            y0, y1 = sym(s, 7.5, 27.5)
            R2.open_bay(m, x0, x0 + 11, y0, y1, 7, 14, -s, body=body, roof=0.55 + 0.25 * rng.random(),
                        seed=503 + k)
            k += 1
            # a closed container stacked on every other bay's outer half
            if i % 2 == s % 2:
                yy0, yy1 = sym(s, 18, 27.5)
                R.crate(m, x0 + 1, x0 + 10, yy0, yy1, 14, 19, body=mats[(k + 3) % len(mats)], seed=520 + k)
    # bridge island on the starboard quarter
    R.plate(m, -54, -42, -26, -12, 0, 22, base="olive2", seed=530, patch=0.6)
    R.plate(m, -52, -44, -24, -14, 21, 25, base="rusty", seed=531, patch=0.5, under=None)
    R.skin(m, -54, -42, seed=532, ports=(17, 18), port_step=2, only=("olive2", "dark", "rusty"))
    R.front_skin(m, -25, -13, rows=(17, 18), only=("olive2", "dark"))
    H.mast(m, -48.5, -19.5, 25, 6, lamp="green_glow", bars=((3, 2),), mat="steel2")
    R.dish(m, -49, -15, 25, r=2.0)
    # crane on the port quarter swinging over the bays
    R.plate(m, -54, -44, 12, 24, 0, 14, base="rusty", seed=533)
    R.crane(m, (-49, 18), (-22, 22), 29, 15, cable=6, crate_size=5, crate_body="red2", seed=534)
    # bow defence turrets
    for s in (1, -1):
        R.plate(m, 40, 54, *sym(s, 9, 17), 0, 9, base="hazard_k", seed=535 + s)
        R.gun_turret(m, 47, 13 * s, 9, r=2.6, barrel=7, angle=0.15 * s)
    # engines
    R.plate(m, -62, -54, -14, 14, 0, 14, base="hazard_k", seed=537)
    for (yb, zb, rb) in sorted([(7, 5.5, 4.2), (-7, 5.5, 4.2), (0, 11, 3.4)], key=lambda t: t[1]):
        R.gbell(m, -66, yb, zb, rb, length=5)
    R.skin(m, -62, 64, seed=538, ports=(4,), only=R.BASES + ("olive2",))
    # banners down the outer container walls
    R.banner(m, -24, -16, -1, -20, -27.8, drop=8, seed=540)
    R.banner(m, 21, 29, 1, 20, 27.8, drop=8, seed=541)
    R.banner(m, -9, -2, 1, 21, 27.8, drop=6, seed=542, cloth="ochre", trim="ochre2", emblem="rusty")
    R.flag_pole(m, 58, 0, 10, 6, length=4)
    F.nav(m, 50, 17.0, -61.5, 0)
    return m


# -------------------------------------------------------------------- repair


def repair():
    m = V.Model(68, 38, 28)
    # main body + nose cab
    R.plate(m, -26, 14, -10, 10, 0, 10, base="rusty", seed=601)
    R.plate(m, 12, 26, -7, 7, 0, 11, base="olive2", seed=602)
    cut = rect(m, 22, 26, -6, 6)
    K.cut_above(m, cut, 10)
    R.windscreen(m, cut)
    R.front_skin(m, -6, 6, rows=(6, 7), only=("olive2", "dark", "gunmetal2", "glass"))
    blk(m, 14, 22, -5, 5, 10, 13, "hazard_k")
    R.gun_turret(m, 17, 0, 13, r=2.4, barrel=6)
    # scrap hopper amidships
    R2.hopper(m, -16, 2, -9, 9, 10, 19, seed=603)
    R2.beam(m, (2, 0), (7, 0), 14, 15, "ochre2", w=4)                # chute lip
    # welding arms: two at the bow, two out of the flanks
    for s in (1, -1):
        R2.weld_arm(m, (14, 6.5 * s, 11), (22, 13 * s, 15), (31.5, 10.5 * s, 8))
        R2.weld_arm(m, (-4, 9.5 * s, 9), (-1, 15.5 * s, 13), (6, 17.5 * s, 7))
    # cranes: aft port with crate, aft starboard with a claw
    R.crane(m, (-21, 6.5), (-6, 15), 22, 12, cable=7, crate_size=4, crate_body="steel2", seed=604)
    R.crane(m, (-21, -6.5), (-12, -16), 20, 10, cable=7, crate_size=4, seed=605)
    R2.hanging_claw(m, -12, -16, 12, size=2)
    # engines
    R.plate(m, -32, -24, -12, 12, 0, 12, base="hazard_k", seed=606)
    for s in (1, -1):
        R.gbell(m, -35, 6.5 * s, 6, 4.0, length=5)
    R.skin(m, -32, 26, seed=607, ports=(5,), only=R.BASES + ("olive2",), hazard_rows=(2,), hazard_x=(-24, 12))
    R.banner(m, 4, 10, -1, -4, -10.6, drop=6, seed=608)
    R.banner(m, 4, 10, 1, 4, 10.6, drop=6, seed=609, cloth="ochre", trim="ochre2", emblem="rusty")
    for (lx, ly) in ((10, 8), (-24, -8), (24, 5)):
        K.paint(m, lx, ly, "green_glow")
    F.nav(m, -2, 10.5, -31.5, 0)
    return m


# ------------------------------------------------------------------ shipyard


def shipyard():
    m = V.Model(92, 72, 36)
    x, y = m.xy()
    # junk-built platform of overlapping plates (dark, so the hull reads)
    wedge(m, [(-42, -26), (30, -30), (44, -18), (44, 22), (24, 32), (-36, 30), (-44, 8)], 0, 4, "gunmetal")
    R.plate(m, -42, 44, -18, 12, 3, 5, base="gunmetal2", seed=701, patch=0.5)
    R.plate(m, -36, 10, 12, 30, 3, 7, base="hazard_k", seed=702, patch=0.6)
    R.plate(m, 10, 40, 12, 28, 3, 6, base="gunmetal2", seed=703, patch=0.6)
    R.plate(m, -30, 24, -29, -18, 3, 7, base="hazard_k", seed=704, patch=0.6)
    R.skin(m, -46, 46, seed=705, ports=(4,), hazard_rows=(2,), hazard_x=(-46, 0))
    # sunken berth floor with hazard lane edges
    yc = -3.0
    bay = rect(m, -38, 42, yc - 13, yc + 12)
    K.cut_above(m, bay, 3)
    m.paint_top(bay, "deck2")
    lane = bay & ((np.abs(y - (yc - 12)) < 1.0) | (np.abs(y - (yc + 11)) < 1.0))
    m.paint_top(lane, "hazard_k")
    m.paint_top(lane & (np.mod(np.floor(x + m.cx), 4) < 2), "hazard")
    m.paint_top(bay & (np.abs(y - yc) < 0.6) & (np.mod(np.floor(x + m.cx), 6) == 0), "green_glow_dim")
    # cradles
    for xc in (-30, -18, -6, 6, 18, 30):
        R2.cradle(m, xc, yc, 3, 11, 11)
    # half-built salvaged hull: finished bow, skeleton aft
    wedge(m, [(-4, yc - 8), (26, yc - 8), (38, yc - 3), (38, yc + 3), (26, yc + 8), (-4, yc + 8)],
          8, 10, "gunmetal")
    bow = wedge(m, [(-4, yc - 9), (26, yc - 9), (40, yc - 2.5), (40, yc + 2.5), (26, yc + 9), (-4, yc + 9)],
                10, 20, "olive2")
    R.patchwork(m, bow & (m.heights() == 20), seed=706, density=1.4)
    m.paint_top(bow & (x > 33), "ochre")
    K.chevrons(m, 30, yc - 6, 38, yc + 6, yc=yc, period=2)
    R.plate(m, 6, 22, yc - 5, yc + 5, 19, 24, base="rusty", seed=707, patch=0.5, under=None)
    cut = rect(m, 18, 22, yc - 4, yc + 4)
    K.cut_above(m, cut, 23)
    R.windscreen(m, cut)
    R.skin(m, -4, 40, seed=708, ports=(15,), only=("olive2", "gunmetal"), hazard_rows=(11, 12), hazard_x=(-4, 30))
    # unplated end of the bow: dark cavity
    blk(m, -4, -2, yc - 7, yc + 7, 11, 19, "dark")
    R2.ribs(m, -34, -4, yc, 7, 9, 12, step=3, mat="ochre", alt="rusty", sparks=(-29, -20, -11), seed=709)
    # a couple of plates already welded onto the ribs
    blk(m, -14, -7, yc + 7.5, yc + 9, 13, 19, "olive")
    blk(m, -23, -17, yc - 9, yc - 7.5, 12, 18, "rusty")
    # welding arms reaching in from the berth edge
    R2.weld_arm(m, (-24, yc + 13, 5), (-22, yc + 13, 14), (-15, yc + 10, 17), anchor="sparks")
    R2.weld_arm(m, (10, yc - 14, 5), (12, yc - 14, 14), (14, yc - 10, 17), anchor="sparks")
    m.anchor("berth", 2, yc)
    # gantry crane over the skeleton and a lattice crane lifting a plate
    R2.gantry(m, -19, yc - 15, yc + 14, 4, 30, yc + 2, cable=6)
    R.crane(m, (34, -22), (10, -14), 30, 24, cable=6, crate_size=4, crate_body="olive", seed=710)
    R.crane(m, (-38, 22), (-26, 6), 26, 19, cable=12, claw=True, seed=711)
    # junk piles
    R2.junk_pile(m, 26, 22, 13, 7, 6, 8, seed=712)
    R2.junk_pile(m, -10, 22, 10, 6, 7, 7, seed=713)
    R2.junk_pile(m, -30, -24, 8, 5, 7, 6, seed=714, girders=2)
    # control shack with green windows and a dish
    R.plate(m, 30, 42, -30, -18, 6, 14, base="olive2", seed=715, patch=0.7, under=None)
    R.skin(m, 30, 42, seed=716, ports=(10, 11), port_step=2, only=("olive2", "dark"))
    R.dish(m, 36, -24, 14, r=3.0)
    # banners
    R.banner(m, 12, 20, 1, 22, 28.6, drop=5, seed=717)
    R.banner(m, -24, -16, 1, 22, 30.6, drop=5, seed=718, cloth="ochre", trim="ochre2", emblem="rusty")
    R.banner(m, 0, 8, -1, -22, -30, drop=5, seed=719)
    R.flag_pole(m, 42, 10, 5, 10, length=5)
    R.flag_pole(m, -40, -10, 5, 9, length=5)
    R.flag_pole(m, 4, 12, 7, 8, length=4)
    # strut legs with lamps
    for (x0, y0, x1, y1) in ((-40, -24, -44, -33), (-34, 28, -42, 34), (40, 20, 44, 32), (28, -28, 32, -34)):
        R.leg(m, x0, y0, x1, y1, 4, 0)
        m.anchor("lights", x1, y1)
    for (lx, ly) in ((43, -4), (-43, 0), (0, 30), (12, -28)):
        K.stack(m, lx, ly, "steel2")
        K.paint(m, lx, ly, "green_glow")
        m.anchor("lights", lx, ly)
    return m


MODELS = {
    "vx_rust_interceptor": interceptor,
    "vx_rust_corvette": corvette,
    "vx_rust_destroyer": destroyer,
    "vx_rust_cruiser": cruiser,
    "vx_rust_battleship": battleship,
    "vx_rust_carrier": carrier,
    "vx_rust_repair": repair,
    "vx_rust_shipyard": shipyard,
}


def main(args):
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in names or MODELS:
        m = MODELS[n]()
        lived_in.finish(m, n)
        man = m.export(n, blend=not fast, preview=not fast)
        h = m.heights()
        print("%-20s %dx%dx%d voxels, max h %d, anchors %s" % (
            n, m.sx, m.sy, m.sz, h.max(), {k: len(a) for k, a in man["anchors"].items()}))


if __name__ == "__main__":
    main(sys.argv[1:])
