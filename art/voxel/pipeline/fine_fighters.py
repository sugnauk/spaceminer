"""Light fighters and hunters in the fine style (fine_kit.py); built and
exported by fine_hulls.py. Units are old hull voxels, x forward, port +y.

  hound    WarTech bounty hunter: a jawed cab between two long booms
  talon    WarTech interceptor: forward-swept wings round one huge engine
  gemini   WarTech x Corvane: two gun fuselages and a gold-edged centre wing
  swift    Helix racer: a white canard delta
  vesper   Umbra arrowhead: black facets, violet seams, no visible engines
"""
import numpy as np

from fine_kit import Hull, SKULL
from fine_small import cargo, pod

G, G2, P, LT, R, R2 = "steel2", "war_gun2", "steel", "radiator", "war_red", "war_red2"
W, W2, CY, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"
N, N2, AU, AU2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
K, K2, VI, SE = "umbra_black", "umbra_black2", "umbra_violet", "umbra_seam"


def claw(m, x, y, only=None):
    """Three raked claw marks, a hunter's tally."""
    for q in (-1.6, 0, 1.6):
        u, v = m.x2 - x, m.a2 - y - q
        m.ink((np.abs(u) < 2.6) & (np.abs(v - u * 0.3) < 0.45), "stencil", only)


def hound():
    m = Hull(78, 54, 26, 0.45)
    # booms: long armoured engines, red cheek on the outside
    pod(m, -35, 20, 16.5, 8.0, 5.0, G, G2, bands=((-30.5, -28.5, P), (4, 6, P)), nose=R)
    m.prism([(12, 13), (12, 20), (8, 21.4), (-24, 21.4), (-27, 19), (-27, 13)], 9.6, 14.2, P, bevel=1.4, trim=G, tw=0.8)
    m.ink(m.rect(-6, 9, 18.6, 20.0), R)
    m.vent(-23, -12, 14.6, 18.6, slat=G, step=0.9)
    claw(m, 2, 15.8)
    m.fill((m.X > 18.2) & (np.hypot(m.AY - 16.5, m.Z - 8) < 1.6), "dark", only_solid=True)
    m.bell(-39, 16.5, 8.0, 4.8, 5.5, band=R2)
    # outriggers with the tracking lights
    m.prism([(4, 19), (2, 25.6), (-2, 26.6), (-7, 25.4), (-12, 19)], 5, 8.4, G2, bevel=1.0, trim=R, tw=0.7)
    m.prism([(4, 24.6), (3, 26.8), (-9, 26.8), (-11, 24.6)], 3.6, 9.6, P, bevel=0.8)
    # wing roots tying it together
    m.prism([(10, 0), (4, 13), (-22, 13), (-26, 0)], 5, 9.4, G2, bevel=0.8)
    m.vent(-18, -2, 9.2, 11.6, slat=G, step=0.9)
    # body: prisoner module behind, jawed cab ahead
    m.prism([(-3, 0), (-3, 7.4), (-5, 9), (-29, 9), (-33, 7), (-33, 0)], 2, 15.0, G, bevel=1.6, under=1.0, trim=P, tw=0.9)
    m.loft([(-6, 8.4, 1.5, 6, 13), (6, 8.8, 1.2, 6, 14), (18, 7.6, 1.4, 6, 12.4), (28, 5.2, 2, 6, 9.4), (33, 4.0, 2.6, 5.6, 8)], G2, top=2.8, bot=2.4)
    m.sheet(m.dist([(32, 0), (31, 3.6), (24, 6.0), (21, 6.6), (21, 0)]), R, 1, trim=R2, tw=0.6)
    m.sheet(m.dist([(20, 4.6), (18, 7.0), (0, 8.2), (-3, 8.0), (-3, 5.6), (10, 5.8)]), P, 1, trim=G, tw=0.6)
    # jaws: two prongs with the guns inside
    m.prism([(35.4, 2.2), (35.4, 5.0), (31, 7.4), (22, 8.0), (22, 2.2)], 2.6, 6.6, P, bevel=1.0, trim=R, tw=0.7)
    m.barrel(28, 38.5, 3.0, 4.6, 1.2, hot="lamp_red_dim")
    for q in (1.4, 0.4):
        m.fill((np.abs(m.X - 34.6 - q) < 0.5) & (np.abs(m.AY - 5.4 + q) < 0.5) & (m.Z > 5) & (m.Z < 7.6), "stencil")
    m.canopy([(6, 4.4, 10, 12, 15.4), (12, 5.4, 9, 11.6, 17.4), (19, 5.0, 8, 10.6, 16.0), (26, 2.8, 7, 9, 11.4), (29, 1.0, 6, 8.4, 9.0)], P, bows=(11.4, 19.4), rim=0.7)
    m.anchor("seat", 17, 0)
    # cell module: barred roof light, wolf-tag stripe
    m.cut(m.rect(-22, -9.5, -1, 4.6), 2, "dark")
    for x in np.arange(-21, -10, 1.8):
        m.sheet(m.rect(x - 0.45, x + 0.45, -1, 4.6), "bare_metal", 1)
    m.ink(m.rect(-22, -9.5, -1, 0.5) & (np.mod(np.floor(m.x2), 4) == 0), "lamp_red_dim")
    m.ink(m.rect(-25.6, -23.8, 0, 7.6), R)
    m.sheet(m.rect(-31, -27, -1, 3.6), "orange", 1)
    # tracking dish on a post behind the cab
    m.tube((-5.6, 0, 14), (-5.6, 0, 18.6), 1.2, P, yside=False)
    rr = np.hypot(m.X + 5.6, m.Y)
    m.fill((rr < 4.6) & (np.abs(m.Z - 18.4 - rr ** 2 * 0.09 - (m.X + 5.6) * 0.18) < 0.55), P)
    m.fill((rr < 4.6) & (rr > 3.9) & (np.abs(m.Z - 18.4 - rr ** 2 * 0.09 - (m.X + 5.6) * 0.18) < 0.6), R)
    m.tube((-5.6, 0, 18), (-5.0, 0, 21.6), 0.5, LT, yside=False)
    m.bell(-39, 0, 7.0, 3.4, 6.5, band=R2)
    m.anchor("door", 6, -8.5)
    m.edges({G2: "war_gun", G: P, P: LT, R2: R}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(1.5, 25.6, -29.5)
    cargo(m, [(-26, 12), (-6, 12), (6, 22)])
    return m


def talon():
    m = Hull(86, 58, 24, 0.48)
    # forward-swept wings, layered, with blade tips
    wing = [(-10, 5), (-3, 15), (5, 26.4), (0.5, 28), (-6, 26), (-16, 15), (-27, 8), (-27, 0), (-10, 0)]
    m.prism(wing, 3.6, 7.0, G2, bevel=1.2, under=1.2)
    m.prism([(-11.6, 7.6), (-5, 16), (-1.4, 20.6), (-7, 22.6), (-15, 14.4), (-22, 9.4), (-22, 7.6)], 5, 8.4, P, bevel=1.0, trim=G, tw=0.8)
    m.prism([(-0.4, 21.8), (2.8, 25.8), (-2, 26.0), (-5.6, 23.6)], 5, 8.0, P, bevel=0.8, trim=G, tw=0.6)
    d = m.dist(wing)
    m.ink((d > 0) & (d < 1.5) & (m.a2 > 8) & (m.x2 > -m.a2 * -0.72 - 17), R)
    m.ink((np.abs(m.x2 - m.a2 * 0.72 + 21.5) < 1.1) & (m.a2 > 10) & (m.a2 < 20), R)
    m.prism([(14, 27.6), (10, 28.5), (-4, 28.6), (-9, 27.6), (-4, 26.0), (6, 26.2)], 4.4, 8.0, P, bevel=0.7)
    m.ink(m.rect(8, 15, 26, 29), R)
    # canards
    can = [(29, 4), (27, 6), (17.6, 14.6), (15.4, 14.6), (15.4, 4)]
    m.prism(can, 6.4, 8.8, G, bevel=0.8, trim=R, tw=0.9)
    # tail planes
    m.prism([(-29, 5), (-33, 13), (-39.4, 14.6), (-39.4, 5)], 5.6, 8.0, G, bevel=0.8, trim=R, tw=0.9)
    # fuselage: a gun barrel with a pilot on it
    m.loft([(-36, 6.6, 2, 7.6, 14), (-24, 6.8, 1.4, 7.4, 14.6), (-4, 6.4, 1.2, 7, 14), (10, 5.8, 1.6, 7, 13), (24, 4.4, 2.2, 6.4, 10.4),
            (34, 3.0, 3, 6, 8.4), (39, 2.0, 3.8, 5.8, 7.4)], G2, top=2.6, bot=2.3)
    m.sheet(m.dist([(38.6, 0), (38.0, 1.9), (31, 3.4), (28.6, 3.9), (28.6, 0)]), R, 1)
    m.ink(m.rect(37, 40, 0, 3), G2)
    # gill intakes down the flanks
    m.prism([(9, 4.6), (8, 8.2), (5, 9.4), (-16, 9.4), (-20, 7.6), (-20, 4.6)], 4, 11.4, P, bevel=1.4, trim=G, tw=0.8)
    m.fill((m.X > 6.6) & (m.X < 9.4) & (m.AY > 5.6) & (m.AY < 8.6) & (m.Z > 5.4) & (m.Z < 10), "dark", only_solid=True)
    m.vent(-15, 1, 6.6, 8.6, slat=G, step=0.96)
    # spine
    m.prism([(3, 0), (3, 2.4), (-6, 3.6), (-26, 4.4), (-31, 3), (-31, 0)], 11, 16.6, G, bevel=1.2, trim=P, tw=0.8)
    m.sheet(m.rect(-15, 2, -1, 1.1), R, 1)
    m.decal(SKULL, -21.5, 0, "stencil", px=0.5, dark=G2)
    m.canopy([(3.5, 3.2, 10, 12.4, 16), (10, 4.2, 9, 12, 18), (18, 4.2, 8, 11, 17), (26, 2.8, 7, 9, 12), (31, 1.0, 6, 7.8, 8.8)], P, bows=(9.4, 19), rim=0.7)
    m.anchor("seat", 19, 0)
    m.barrel(26, 42.5, 2.5, 4.4, 1.1, hot="lamp_red_dim")
    # wing-root cannon humps and missiles under the wings
    m.tube((-12, 12.2, 3.4), (3, 12.2, 3.4), 1.1, "steel")
    m.tube((3, 12.2, 3.4), (5, 12.2, 3.4), 1.1, R, r2=0.3)
    # the engine: far too big for it
    m.prism([(-23, 0), (-23, 8), (-27, 10), (-36, 10), (-38, 8.6), (-38, 0)], 1.6, 15.6, G, bevel=2.2, under=1.6, trim=P, tw=0.9)
    m.vent(-35, -28, 4.6, 8.4, slat=P, step=0.96)
    m.sheet(m.rect(-36, -28.5, -1, 2.8), "orange", 1)
    m.fin([(-22, 14), (-34, 23), (-40, 23.4), (-40, 14)], 6.2, 0.22, 1.2, P, trim=G, tw=0.6, tip=R, tiph=2.4)
    m.bell(-43, 0, 8.4, 7.4, 7.0, band=R2)
    m.anchor("door", 5, -7.5)
    m.edges({G2: "war_gun", G: P, P: LT, R2: R}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-1.5, 26.6, -35.5)
    cargo(m, [(-22, 12), (-12, 16), (6, 12)])
    return m


def gemini():
    m = Hull(88, 64, 26, 0.5)
    # outer winglets
    m.prism([(-1, 18), (-6, 25), (-12, 31), (-20, 31), (-24, 25), (-25, 18)], 4, 7.4, G2, bevel=1.0, under=1.0)
    m.prism([(-3.4, 18), (-7.6, 24.4), (-13, 29.2), (-18, 29.2), (-21.6, 24), (-22.4, 18)], 5.4, 8.4, P, bevel=0.9, trim=G, tw=0.8)
    m.ink((np.abs(m.x2 + m.a2 * 0.8 - 9) < 1.2) & (m.a2 > 20) & (m.a2 < 29), R)
    m.prism([(-8, 30.4), (-10, 31.8), (-24, 31.8), (-26, 30.4)], 3, 9, G2, bevel=0.6)
    # centre wing: navy with gold edges
    cen = [(16, 0), (16, 5), (12, 10), (-25, 10), (-25, 0)]
    m.prism(cen, 4, 9.6, N, bevel=1.0, under=1.0, trim=AU, tw=0.9)
    m.vent(-17, -7, 5.8, 8.8, slat=N2, step=1.0)
    m.ink(m.rect(0, 8, 6.6, 8.4), AU2)
    # tail bridge between the fuselages
    m.prism([(-31, 0), (-31, 14), (-38, 14), (-38, 0)], 7, 12.0, N, bevel=1.0, trim=AU, tw=1.0)
    m.sheet(m.rect(-36, -33, -1, 3), "orange", 1)
    m.chevrons(m.rect(-36, -33, 4.4, 9), a=AU, b=N2, w=1.6)
    # gun fuselages
    m.loft([(-39, 4.4, 1.6, 6.6, 12), (-26, 4.9, 1, 6.6, 13), (0, 4.9, 1, 6.4, 12.6), (18, 4.2, 1.4, 6.2, 11), (30, 2.8, 2.6, 6, 9)], G2, yc=14, top=3.0, bot=2.6)
    m.prism([(20, 11.4), (22, 14), (20, 16.6), (-10, 17.4), (-12, 14), (-10, 10.6)], 9, 14.2, P, bevel=1.4, trim=G, tw=0.8)
    m.sheet(m.rect(-5, 17, 13.2, 14.8), R, 1)
    m.vent(-9, -6, 11.4, 16.6, slat=G, step=1.0)
    m.prism([(-13, 11), (-13, 17), (-29, 17), (-29, 11)], 9, 15.4, N, bevel=1.2, trim=AU, tw=0.9)
    m.vent(-27, -15, 12.6, 15.4, slat=AU2, step=1.0)
    m.barrel(24, 43.5, 14, 6.2, 1.9, hot="lamp_red_dim")
    m.tube((22.6, 14, 6.2), (24.6, 14, 6.2), 3.2, AU)
    m.bell(-44, 14, 7.0, 4.6, 6.0, band=AU2)
    # tail blades, gold tipped
    m.fin([(-24, 12), (-35, 21), (-41, 21), (-39, 11)], 17.4, 0.26, 1.2, N, trim=AU2, tw=0.7, tip=AU, tiph=2.0)
    # cockpit pod
    m.loft([(-28, 4, 3, 7, 12), (-14, 5.2, 2.4, 7, 14), (6, 5.2, 2.4, 7, 13.6), (18, 3.6, 3, 6.6, 10.4), (26, 1.4, 4, 6, 7.4)], G, top=2.6, bot=2.4)
    m.sheet(m.dist([(25.4, 0), (24.6, 1.4), (19, 3.0), (17, 0)]), AU, 1)
    m.sheet(m.rect(-22, -3, -1, 3.0), N, 1)
    m.sheet(m.rect(-21, -10, -1, 1.8), AU2, 1)
    m.vent(-20, -11, 0, 1.4, slat=N2, step=1.0, depth=1)
    m.canopy([(-2, 3.0, 11, 13, 16), (4, 4.2, 10, 12.6, 18), (11, 4.0, 9, 11.4, 16.4), (18, 2.4, 7, 9, 11.6), (22, 0.8, 6, 8, 8.8)], AU2, bows=(3.6, 11.4), rim=0.7)
    m.anchor("seat", 11, 0)
    m.bell(-28, 0, 7.4, 2.8, 4.5, band=AU2)
    m.anchor("door", -7, -18.5)
    m.edges({G2: "war_gun", G: P, P: LT, N2: N, AU2: AU}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-13.5, 30.6, -37.4)
    cargo(m, [(-18, 8), (-12, 24), (-8, 8)])
    return m


def swift():
    m = Hull(80, 54, 22, 0.45)
    delta = [(9, 4), (4, 8), (-22, 25.4), (-30, 26.6), (-34, 25), (-33, 6), (-33, 0), (9, 0)]
    d = m.dist(delta)
    crown = 5.0 + 3.0 * np.clip(d / 10.0, 0, 1)
    m.prism(delta, 3.4, crown, D, under=1.4)
    for p in ([(6.6, 5.2), (3.6, 7.6), (-11.4, 17.4), (-11.4, 5.2)], [(-12.4, 5.2), (-12.4, 18.2), (-22, 24.4), (-29, 25.2), (-29, 5.2)]):
        ds = m.dist(p)
        m.sheet(np.where(ds > 0, ds, -1.0), W, 2)
        m.ink((ds > 0) & (ds < 0.5), W2)
    m.ink((d > 1.4) & (d < 2.5) & (m.x2 > -28) & (m.a2 > 6), CY)
    # racing slashes and elevons
    for q in (0, 3.4):
        m.ink((np.abs(m.x2 + m.a2 * 0.55 + 12 + q) < 0.9) & (d > 3.4) & (m.a2 > 7) & (m.a2 < 20), "red" if q == 0 else CY, only=(W, W2))
    for a, b in ((8, 14.4), (15.2, 21.6)):
        m.cut(m.rect(-33, -29.6, a - 0.4, b + 0.4), 1, D)
        m.sheet(m.rect(-33, -30, a, b), W2, 1)
    m.ink(m.rect(-27, -23, 17, 20.6), "orange")
    # canards
    can = [(25.6, 3), (17.4, 12.6), (14.6, 12.6), (14.6, 3)]
    m.prism(can, 6.6, 8.8, W, bevel=0.7, trim=CY, tw=0.8)
    # needle body
    m.loft([(-37, 5.4, 2, 7, 12), (-24, 6.2, 1.2, 6.8, 13), (-4, 5.6, 1.2, 6.6, 12.8), (10, 4.4, 1.8, 6.4, 11.4), (22, 2.8, 3, 6.2, 9.0),
            (32, 1.4, 4.4, 6.2, 7.8), (40, 0.45, 5.6, 6.2, 6.8)], W, top=2.3, bot=2.2)
    m.paint((m.Z < 4.6) & (m.AY < 7) & (m.X > -36) & (m.X < 26), W2, only=(W,))
    m.paint((np.abs(m.Z - 6.4) < 0.4) & (m.AY < 7) & (m.X > -35) & (m.X < 34), CY, only=(W, W2))
    m.paint(m.X > 33, CY, only=(W, W2))
    # shoulder intakes
    m.prism([(9, 4), (8, 7.0), (4, 8.2), (-16, 8.4), (-22, 6), (-22, 4)], 5, 11.8, W, bevel=1.4, trim=W2, tw=0.7)
    m.fill((m.X > 6.6) & (m.X < 9.6) & (m.AY > 4.8) & (m.AY < 7.4) & (m.Z > 6.2) & (m.Z < 10.4), "dark", only_solid=True)
    m.vent(-14, -5, 5.6, 7.4, slat=W2, step=0.9)
    m.ink((m.a2 < 0.9) & (m.x2 < 2) & (m.x2 > -18), "red", only=(W, W2))
    m.ink((np.abs(m.a2 - 1.9) < 0.3) & (m.x2 < 2) & (m.x2 > -18), CY, only=(W, W2))
    m.canopy([(2, 2.6, 9, 11.4, 14), (7, 3.4, 8, 11, 15.6), (13, 3.2, 7, 10, 14.4), (19, 2.0, 6, 8.6, 10.8), (23, 0.7, 5, 7.8, 8.4)], W2, bows=(6.4, 13.6), rim=0.6)
    m.anchor("seat", 10.5, 0)
    m.barrel(9, 20, 6.5, 5.2, 0.95, sleeve=W2, brake=CY, hot="helix_glow")
    # single tall tail
    m.fin([(-14, 11), (-27, 20.4), (-33, 20.4), (-36, 17), (-35, 11)], 0, 0, 2.0, W, trim=W2, tw=0.6, tip=CY, tiph=2.4)
    m.bell(-41, 0, 7.4, 4.8, 6.0, shell="steel2", band=W2)
    m.bell(-38, 5.0, 5.0, 2.0, 3.5, shell="steel2", band=W2)
    m.anchor("door", -2.5, -6.5)
    m.edges({D: "blue2", W2: W}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-30.5, 24.0, -35.6)
    cargo(m, [(-24, 18), (-14, 14), (-4, 10)])
    return m


def slot(m, x0, y, z, w, h, depth=3.0, key=True):
    """Umbra engine: a flat louvred slot that glows deep inside."""
    a = np.abs((m.AY if y else m.Y) - y)
    m.fill((m.X > x0) & (m.X < x0 + 5) & (a < w + 1) & (np.abs(m.Z - z) < h + 0.9), K2)
    m.fill((m.X >= x0 - 1) & (m.X < x0 + depth) & (a < w) & (np.abs(m.Z - z) < h), "empty")
    m.fill((m.X >= x0 + depth - 0.6) & (m.X < x0 + depth + 0.8) & (a < w) & (np.abs(m.Z - z) < h), "engine_ring")
    m.fill((m.X >= x0 + depth - 0.6) & (m.X < x0 + depth + 0.8) & (a < w * 0.6) & (np.abs(m.Z - z) < h * 0.6), "engine")
    m.fill((m.X > x0) & (m.X < x0 + depth - 1) & (a < w) & (np.abs(m.Z - z) < h) & (np.mod(np.floor(m.AY / m.f), 4) == 0), VI)
    if key:
        for s in ((1, -1) if y else (1,)):
            m.anchor("engine", x0, y * s)


def facet(m, pts, ridge, z0, mat=K, alt=K2, slope=0.5, top=12.0):
    """Faceted slab: rises from its rim at `slope` up to `top`, in planes
    `ridge` wide of two close blacks."""
    d = m.dist(pts)
    q = np.floor(np.clip(d, 0, None) / ridge)
    hz = np.minimum(z0 + 2.4 + d * slope, top)
    m.fill((d > 0)[:, :, None] & (m.Z < hz[:, :, None]) & (m.Z > (z0 + np.maximum(1.6 - d, 0))[:, :, None]), mat)
    m.ink((d > 0) & (np.mod(q, 2) == 1), alt)
    return d


def vesper():
    m = Hull(84, 58, 22, 0.47)
    body = [(41.5, 0), (38, 1.6), (22, 5), (4, 9), (-8, 14), (-20, 27), (-27, 28.4), (-27, 23), (-32, 15), (-38, 11), (-40, 6), (-40, 0)]
    d = facet(m, body, 4.2, 2.6, slope=0.62, top=9.6)
    # blade edge: a thin seam on the leading edge only
    lead = (d > 0) & (d < 0.8) & (m.x2 > -20)
    m.ink(lead, VI)
    m.ink(lead & (np.mod(np.floor(m.x2 / 1.5), 12) == 0), SE)
    # folded planes: creases across each wing
    for a, b, c in ((1.0, 0.95, 4.0), (1.0, 0.45, -14.0)):
        m.ink((np.abs(m.x2 * a + m.a2 * b - c) < 0.42) & (d > 1.4) & (m.a2 > 5), VI)
    # spine: two long planes meeting on a ridge
    m.fill((m.Z < (15.0 - m.AY * 1.0)) & (m.Z > 6) & (m.AY < 7 - np.abs(m.X + 14) * 0.08) & (m.X > -37) & (m.X < 8), K)
    m.fill((m.Z < (15.0 - m.AY * 1.0) - np.maximum(m.X - 8, 0) * 0.42) & (m.Z > 6) & (m.AY < 5) & (m.X >= 8) & (m.X < 33), K)
    m.ink((m.a2 < 0.5) & (m.x2 > -34) & (m.x2 < -1), VI)
    m.ink((np.abs(m.a2 - 5.0) < 0.35) & (m.x2 > -30) & (m.x2 < 0) & (np.mod(np.floor(m.x2 / 2), 5) < 3), VI)
    for x in (-10, -22):
        m.cut((np.abs(m.x2 - x + m.a2 * 0.5) < 0.35) & (m.a2 < 6), 1, K2)
    # canopy: violet glass in facets
    m.canopy([(4, 2.8, 10, 12, 14.8), (11, 3.8, 9, 11.4, 16.4), (20, 3.4, 8, 10, 14.4), (28, 1.8, 6, 8, 10.4), (32, 0.6, 5, 7.2, 8)], K2, bows=(10.4, 20.6), rim=0.7)
    m.paint((m.X > 4) & (m.X < 32) & (m.Z > 11.4), VI, only=("engine_dim",))
    m.anchor("seat", 19.5, 0)
    # hidden guns: two slits under the nose
    m.fill((m.X > 24) & (m.X < 33) & (np.abs(m.AY - 2.5) < 0.9) & (m.Z > 2.4) & (m.Z < 5.4), K2)
    m.fill((m.X > 30) & (m.X < 33.4) & (np.abs(m.AY - 2.5) < 0.5) & (m.Z > 3.2) & (m.Z < 4.6), SE)
    for s in (1, -1):
        m.anchor("muzzle", 32, 2.5 * s)
    # canted tails
    m.fin([(-18, 7), (-32, 17.4), (-38, 17.4), (-37, 7)], 8.0, 0.5, 1.2, K, trim=VI, tw=0.5)
    # owner's mark
    m.ink(m.dist([(-13, 14.4), (-17, 18.4), (-20, 18.4), (-17, 14.4)]) > 0, "orange")
    m.vent(-34, -28, 8.6, 11.4, slat=K2, gap="dark", step=0.94)
    slot(m, -40.4, 2.5, 6.0, 1.9, 1.8)
    m.anchor("door", 4.5, -7.5)
    m.edges({K2: K, K: "war_gun2"}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-22.5, 26.4, -39)
    cargo(m, [(-18, 14), (-10, 10), (-4, 5)])
    return m


MODELS = {"vx_ship_hound": hound, "vx_ship_talon": talon, "vx_ship_gemini": gemini, "vx_ship_swift": swift, "vx_ship_vesper": vesper}
