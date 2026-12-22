"""Medium player hulls in the fine style (fine_kit.py); built and exported
by fine_hulls.py. Units are old hull voxels, x forward, port +y.

  seeker, lifeline      Helix: long-range scanner, hospital ship
  eclipse               Helix x Umbra: a white spine in a black delta
  wraith, ghostrunner   Umbra: pronged miner, smuggler
  nightjar              Umbra: flying-wing bomber
  halberd, lancer       WarTech: gunship, armoured heavy fighter
  packhorse, lodestar   Atlas: tank freighter, ring collector
  scrapjaw              Optimus x Atlas: salvager with claws
"""
import numpy as np

from fine_fighters import facet, slot
from fine_kit import Hull, SKULL
from fine_small import cargo, drum, heap, pod

G, G2, P, LT, R, R2 = "steel2", "war_gun2", "steel", "radiator", "war_red", "war_red2"
W, W2, CY, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"
K, K2, VI, SE = "umbra_black", "umbra_black2", "umbra_violet", "umbra_seam"
AG, AG2, C, C2 = "atlas_green", "atlas_green2", "atlas_cream", "atlas_cream2"
Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"


def dish(m, x, y, z, r, lean=(0.42, 0.3), rim=CY, both=False, post=3.0):
    """Survey dish at (x, y, z) leaning by (dx, dy), on a post; both: a
    mirrored pair."""
    ax = np.array([lean[0], lean[1], 1.0])
    ax /= np.linalg.norm(ax)
    yy = m.AY if both else m.Y
    m.tube((x, y, z - post), (x, y, z + 0.6), max(0.9, r * 0.17), "steel2", yside=both)
    px, py, pz = m.X - x, yy - y, m.Z - z
    al = px * ax[0] + py * ax[1] + pz * ax[2]
    rad = np.sqrt(np.maximum(px ** 2 + py ** 2 + pz ** 2 - al ** 2, 0))
    bowl = 0.42 / r * rad ** 2
    m.fill((rad < r) & (al > bowl - 0.9) & (al < bowl + 0.3), W)
    m.fill((rad < r - 0.7) & (al > bowl - 0.1) & (al < bowl + 0.4), "steel")
    m.fill((rad < r + 0.1) & (rad > r - 0.7) & (al > bowl - 0.9) & (al < bowl + 0.5), rim)
    m.fill((rad < 0.5) & (al > 0) & (al < r * 0.62), "steel2")
    m.fill((rad < 0.95) & (al > r * 0.52) & (al < r * 0.7), "helix_glow")


def seeker():
    """All ears: a slim white hull behind a sensor boom, one great dish on
    its shoulders and two more out on the wings."""
    m = Hull(96, 58, 32, 0.5)
    # wings to the outer dishes
    wing = [(8, 5), (3, 12), (-4, 19), (-3, 25), (-9, 28), (-17, 27), (-20, 19), (-24, 11), (-30, 5)]
    m.prism(wing, 5, 9.4, D, bevel=1.4, under=1.4)
    d = m.dist(wing)
    m.sheet(np.where(d > 1.4, d - 1.4, -1.0), W, 2)
    m.ink((d > 2.4) & (d < 3.4), CY, only=(W, W2))
    sol = m.rect(-16, -6, 9.5, 17)
    m.cut(sol, 1, D)
    m.ink(sol, "solar")
    m.ink(sol & ((np.mod(m.x2, 2.5) < 0.5) | (np.mod(m.a2, 2.5) < 0.5)), "solar_line")
    dish(m, -10, 22.5, 14.5, 5.4, (0.35, 0.4), both=True, post=5)
    # hull
    m.loft([(-44, 8.0, 2, 7.6, 13), (-34, 10.4, 1.2, 7.6, 15.4), (-14, 10.8, 1, 7.6, 16), (6, 9.0, 1.4, 7.4, 15), (18, 7.0, 2, 7, 13.6),
            (28, 4.6, 3, 6.6, 10.6), (36, 2.2, 4.4, 6.6, 8.8), (46, 1.3, 5.2, 6.6, 8.0)], W, top=2.5, bot=2.3)
    m.paint((m.Z < 5) & (m.AY < 11.5) & (m.X < 30) & (m.X > -44), W2, only=(W,))
    m.paint((np.abs(m.Z - 7.6) < 0.45) & (m.AY < 11.5) & (m.X > -43) & (m.X < 40), CY, only=(W, W2))
    m.paint((np.abs(m.Z - 11.4) < 0.6) & (m.AY > 5) & (m.AY < 12) & (m.X > -32) & (m.X < 4), "glass", only=(W,))
    m.paint((np.abs(m.Z - 11.4) < 0.3) & (m.AY > 5) & (m.AY < 12) & (m.X > -31) & (m.X < 3) & (np.mod(np.floor(m.X / 1.5), 4) < 2), "window")
    top = m.top() > 11
    for x in (5.4, -21, -33):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 < 10.6) & top, 1, D)
    # sensor boom: ringed mast with a little dish at the tip
    for x in (33, 37, 41):
        m.fill((np.abs(m.X - x) < 0.8) & (np.hypot(m.AY, m.Z - 6.8) < 3.4 - (x - 33) * 0.1), "steel2")
        m.fill((np.abs(m.X - x) < 0.35) & (np.hypot(m.AY, m.Z - 6.8) < 3.8 - (x - 33) * 0.1), CY)
    rr = np.hypot(m.AY, m.Z - 6.8)
    m.fill((np.abs(m.X - 44.4 - rr ** 2 * 0.12) < 0.7) & (rr < 4.4), W)
    m.fill((np.abs(m.X - 45.2 - rr ** 2 * 0.12) < 0.4) & (rr < 3.8), "steel")
    m.fill((np.abs(m.X - 44.6 - rr ** 2 * 0.12) < 0.9) & (rr < 4.5) & (rr > 3.8), CY)
    m.fill((m.X > 44) & (m.X < 48) & (rr < 0.7), "helix_glow")
    # cockpit
    m.canopy([(12, 4.4, 10, 13, 16), (17, 5.4, 9, 12.4, 18), (23, 4.8, 8, 11.0, 16.4), (29, 2.8, 7, 9, 12), (32.4, 1.0, 6, 8, 9)], W2, bows=(16.6, 23.4), rim=0.7)
    m.anchor("seat", 20.5, 0)
    # the great dish on its turntable
    m.tube((-9, 0, 14), (-9, 0, 17.6), 6.0, W2, yside=False)
    m.tube((-9, 0, 17), (-9, 0, 18.2), 6.5, "steel2", yside=False)
    dish(m, -9, 0, 22.0, 11.4, (0.34, 0.22), post=5)
    # drum of the long-range core, lit, and the owner's panel
    m.prism([(-22.4, 0), (-22.4, 5), (-25, 6.8), (-31, 6.8), (-32, 5), (-32, 0)], 14, 18.0, W2, bevel=1.0, trim=CY, tw=0.7)
    m.vent(-30.6, -23.8, 0, 4.8, slat="steel2", gap="helix_glow", step=1.0)
    m.sheet(m.rect(-41, -35, -1, 3.6), "orange", 1)
    m.barrel(24, 32, 4.0, 4.6, 0.9, sleeve=W2, brake=CY, hot="helix_glow")
    # tail and engines
    m.fin([(-31, 13), (-40, 22), (-45, 22), (-44, 13)], 6.6, 0.24, 1.2, W, trim=W2, tw=0.6, tip=CY, tiph=2.4)
    pod(m, -42.6, -24, 8.5, 5.4, 3.6, W2, D, bands=((-39, -37.6, CY),))
    m.bell(-46, 8.5, 6.0, 3.6, 4.6, shell="steel2", band=W2)
    m.bell(-47, 0, 7.4, 4.2, 5.0, shell="steel2", band=W2)
    m.anchor("door", -2.5, 7.5)
    m.lamp(-2.5, 8.4, "lamp_amber", 0.5)
    m.edges({D: "blue2", W2: W}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-5.5, 24.4, -41.8)
    cargo(m, [(-36, 20), (-28, 14), (2, 13)])
    return m


def lifeline():
    """A clinic between two long engine booms: rounded white ward, red star,
    light bars, a rear ramp for stretchers."""
    m = Hull(104, 58, 30, 0.5)
    # cross spars
    for x in (22, -4, -32):
        m.prism([(x + 4, 6), (x + 3, 19), (x - 3, 19), (x - 4, 6)], 6, 10.0, "steel2", bevel=1.0)
    # booms: guns ahead, bells behind
    m.loft([(-46, 4.6, 3.6, 8, 12.4), (-34, 5.8, 2.4, 8, 14), (-6, 5.8, 2.4, 8, 14), (16, 5.0, 3, 8, 13), (32, 3.4, 4.6, 8, 11.4), (41, 1.4, 6.4, 8, 9.4)],
           W, yc=18, top=2.4, bot=2.4)
    near = np.abs(m.AY - 18) < 7
    m.paint(near & (m.Z < 5.6), W2, only=(W,))
    m.paint(near & (np.abs(m.Z - 8) < 0.45) & (m.X > -44) & (m.X < 36), CY, only=(W, W2))
    for a, b, c in ((-41, -38.6, "red"), (-37.4, -36.4, "red"), (24, 25.4, CY)):
        m.paint(near & (m.X > a) & (m.X < b) & (m.Z > 5), c, only=(W, W2))
    for y in (18,):
        m.sheet(m.rect(-14, 12, y - 2.0, y + 2.0), W2, 1)
        m.ink(m.rect(-13, 11, y - 1.0, y + 1.0) & (np.mod(np.floor(m.x2), 3) < 2), "solar")
    m.sheet(m.rect(-33, -27, 16.4, 19.6), "orange", 1)
    m.vent(-24.6, -17, 16.2, 19.8, slat=W2, step=1.0)
    m.barrel(33, 42, 18, 8, 0.9, sleeve=W2, brake=CY, hot="helix_glow")
    # ward: one big soft shell
    m.loft([(-47, 9.4, 1.4, 8, 14.6), (-40, 12.0, 0.8, 8.4, 19), (-20, 12.8, 0.6, 8.4, 20.6), (0, 12.4, 0.6, 8.4, 20.4), (12, 10.4, 1, 8, 18),
            (22, 7.6, 1.6, 7.4, 15.4), (36, 5.0, 2.6, 7, 11.4), (47, 2.0, 4.4, 6.4, 8), (51.4, 0.5, 5.4, 6.2, 6.8)], W, top=2.7, bot=2.6)
    core = m.AY < 13.4
    m.paint(core & (m.Z < 4.4) & (m.X < 44) & (m.X > -47), W2, only=(W,))
    m.paint(core & (np.abs(m.Z - 5.4) < 0.5) & (m.X > -45) & (m.X < 46), "red", only=(W, W2))
    m.paint(core & (m.AY > 6) & (np.abs(m.Z - 11.6) < 0.9) & (m.X > -36) & (m.X < 8), "glass", only=(W,))
    m.paint(core & (m.AY > 6) & (np.abs(m.Z - 11.6) < 0.5) & (m.X > -35) & (m.X < 7) & (np.mod(np.floor(m.X / 1.5), 5) < 3), "window")
    top = m.top() > 14
    for x in (9, -26, -38):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 < 12.4) & top, 1, D)
    # roof: a cyan ring round the red star, light bars fore and aft
    rad = np.hypot(m.x2 + 9.5, m.y2)
    m.sheet(np.where(rad < 10.2, 10.2 - rad, -1.0), W, 1, trim=CY, tw=1.0)
    for a in (0, np.pi / 3, -np.pi / 3):
        u, v = (m.x2 + 9.5) * np.cos(a) + m.y2 * np.sin(a), m.y2 * np.cos(a) - (m.x2 + 9.5) * np.sin(a)
        m.sheet((np.abs(u) < 7.4) & (np.abs(v) < 1.5), "red", 0)
    for x in (5.6, -29.5):
        m.sheet(m.rect(x - 1.4, x + 1.4, -1, 9.0), "steel2", 2)
        q = np.floor(m.y2 / 1.5)
        b = (np.abs(m.x2 - x) < 0.8) & (m.a2 < 8.4)
        m.ink(b, "lamp_white")
        m.ink(b & (np.mod(q, 3) == 0), "lamp_red")
        m.ink(b & (np.mod(q, 3) == 1), "lamp_blue")
    m.canopy([(18, 5.0, 10, 13.4, 17), (24, 6.0, 9, 12.4, 18.6), (31, 5.4, 8, 10.8, 17), (38, 3.4, 7, 8.8, 12.4), (43, 1.2, 6, 7.6, 8.6)], W2, bows=(23.6, 31.4), rim=0.7)
    m.anchor("seat", 32, 0)
    # stern ramp between lit posts
    m.paint((m.X < -44) & (m.AY < 6.4) & (m.Z > 1.6) & (m.Z < 11), "steel2", only=(W, W2, "red"))
    m.paint((m.X < -44) & (m.AY < 6.4) & (m.Z > 1.6) & (m.Z < 11) & (np.mod(np.floor(m.Z / 1.0), 3) == 0), "dark", only=("steel2",))
    m.paint((m.X < -43) & (np.abs(m.AY - 7.2) < 0.7) & (m.Z > 2) & (m.Z < 11.4), "lamp_amber", only=(W, W2))
    m.anchor("door", -44, 0)
    m.bell(-50, 18, 8, 5.0, 6.0, shell="steel2", band=W2)
    m.mast(14, 4.0, 4.0, "lamp_red", W2)
    m.edges({W2: W}, 1.0)
    m.anchor("tractor", -10, 0)
    m.nav(-31.5, 23, -42.6)
    cargo(m, [(-34, 26), (-14, 26), (14, 26)])
    return m


def eclipse():
    """A white blade sheathed in night: Helix spine and cockpit, Umbra
    facets for wings."""
    m = Hull(118, 70, 24, 0.5)
    wing = [(58, 0), (46, 5), (18, 14), (-16, 24), (-41, 34), (-48, 34.4), (-46, 26), (-38, 20), (-46, 13), (-52, 8), (-54, 0)]
    d = facet(m, wing, 4.6, 3.0, slope=0.42, top=9.4)
    edge = (d > 0) & (d < 1.0) & (m.x2 > -41)
    m.ink(edge, VI)
    m.ink(edge & (np.mod(np.floor(m.x2 / 2), 12) == 0), SE)
    for a, c in ((0.9, 6.0), (0.9, -12.0), (0.4, -26.0)):
        m.ink((np.abs(m.x2 + m.a2 * a - c) < 0.5) & (d > 1.6) & (m.a2 > 8), VI)
    # sensor scales let into the wings
    for x, y in ((2, 11), (-8, 14.6), (-18, 18), (-28, 22), (-30, 13)):
        q = m.dist([(x + 3, y), (x, y + 2.6), (x - 4, y + 2.6), (x - 1, y)])
        m.cut(q > 0, 1, K2)
        m.ink(q > 0.6, "steel2")
    m.ink(m.dist([(-34, 26.4), (-37.4, 29.8), (-41, 29.8), (-38, 26.4)]) > 0, "orange")
    # the spine
    m.loft([(-52, 5.4, 3, 8, 12.4), (-38, 8.0, 2, 8, 15.4), (-10, 8.6, 1.6, 8, 16.4), (14, 7.8, 2, 7.8, 15.4), (30, 5.6, 2.6, 7, 12.6),
            (46, 2.6, 3.6, 6, 8.6), (58, 0.5, 4.8, 5.6, 6.4)], W, top=2.4, bot=2.4)
    sp = m.AY < 9.4
    m.paint(sp & (np.abs(m.Z - 9.6) < 0.45) & (m.X > -50) & (m.X < 42), CY, only=(W, W2))
    m.paint(sp & (m.AY > 4) & (np.abs(m.Z - 12.0) < 0.6) & (m.X > -34) & (m.X < 10), "glass", only=(W,))
    m.paint(sp & (m.AY > 4) & (np.abs(m.Z - 12.0) < 0.3) & (m.X > -33) & (m.X < 9) & (np.mod(np.floor(m.X / 1.5), 5) < 2), "window")
    top = m.top() > 11
    for x in (12, -16, -36):
        m.cut((np.abs(m.x2 - x) < 0.5) & (m.a2 < 8.4) & top, 1, K2)
    m.sheet(m.dist([(10, 0), (10, 2.4), (-14, 3.4), (-14, 0)]), K, 1, trim=VI, tw=0.6)
    m.vent(-32, -20, 1.6, 5.0, slat=W2, step=1.0)
    m.ink((m.a2 < 0.8) & (m.x2 > -34) & (m.x2 < -18), "red", only=(W, W2))
    dish(m, 2, 0, 19.4, 3.8, (0.3, 0.2), post=3.4)
    m.canopy([(16, 3.8, 10, 12.8, 16), (22, 5.0, 9, 12, 17.6), (30, 4.4, 8, 10.4, 15.6), (38, 2.6, 6, 8, 11), (43, 0.9, 5, 6.8, 7.8)], K, bows=(21.6, 30.4), rim=0.8)
    m.anchor("seat", 29, 0)
    m.prism([(14, 11.4), (13, 14.4), (-2, 16.4), (-3, 11.4)], 4, 9.6, K2, bevel=1.0, trim=VI, tw=0.6)
    m.barrel(10, 20, 13, 6.4, 0.95, mat="gunmetal2", sleeve=K, brake=VI, hot="helix_glow")
    m.fin([(-34, 8), (-47, 18.4), (-53, 18.4), (-51, 8)], 8.4, 0.42, 1.2, K, trim=VI, tw=0.6, tip=W, tiph=1.6)
    slot(m, -57, 3.5, 7.4, 2.8, 2.4, depth=4)
    m.anchor("engine", -57, 0)
    m.prism([(-49, 0), (-49, 7.4), (-53.4, 7.4), (-53.4, 0)], 4, 11.4, W2, bevel=1.0)
    m.anchor("door", 5, 8.5)
    m.edges({K2: K, K: "war_gun2", W2: W}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-41, 32.4, -51)
    cargo(m, [(-22, 11), (-10, 11), (8, 10)])
    return m


def wraith():
    """A black manta with two long tines: it slides them round a rock and
    cuts in silence."""
    m = Hull(110, 60, 22, 0.5)
    body = [(30, 0), (30, 5), (54, 7.4), (54, 10.8), (30, 13), (17, 15.6), (-4, 23), (-20, 29), (-28, 29.4), (-31, 26), (-38, 21), (-43, 13), (-44, 0)]
    d = facet(m, body, 4.4, 2.2, slope=0.5, top=9.8)
    edge = (d > 0) & (d < 0.9)
    m.ink(edge & (m.x2 > -26), VI)
    m.ink(edge & (m.x2 > -20) & (np.mod(np.floor(m.x2 / 2), 11) == 0), SE)
    # tines: cutting emitters glowing along their inner faces
    m.prism([(53, 7.8), (53, 10.2), (26, 12.4), (26, 6.4)], 3, 9.4, K, bevel=1.4, under=1.0, trim=VI, tw=0.6)
    m.paint((m.X > 32) & (m.X < 53) & (m.AY > 5) & (m.AY < 8) & (np.abs(m.Z - 5.8) < 0.6) & (np.mod(np.floor(m.X / 1.5), 3) < 2), SE, only=(K, K2, VI))
    for q in (32, 38, 44, 49):
        m.cut((np.abs(m.x2 - q) < 0.4) & (m.a2 > 5) & (m.a2 < 13), 1, K2)
    m.fill((m.X > 52.4) & (m.X < 54.4) & (np.abs(m.AY - 9) < 1.4) & (np.abs(m.Z - 5.8) < 1.3), "gunmetal")
    m.fill((m.X > 53.4) & (m.X < 55) & (np.abs(m.AY - 9) < 0.8) & (np.abs(m.Z - 5.8) < 0.8), "laser")
    for s in (1, -1):
        m.anchor("muzzle", 54, 9 * s)
    # wing creases and flush cells
    for a, c in ((0.8, 6.0), (0.8, -12.0)):
        m.ink((np.abs(m.x2 + m.a2 * a - c) < 0.45) & (d > 1.4) & (m.a2 > 9), VI)
    for x, y in ((-10, 13.6), (-19, 18.4), (-26, 14)):
        q = m.dist([(x + 3.4, y), (x + 0.4, y + 3), (x - 4, y + 3), (x - 1, y)])
        m.cut(q > 0, 1, K2)
        m.ink((q > 0) & (q < 0.5), VI)
    m.ink(m.dist([(-20, 23.6), (-23, 26.6), (-26.4, 26.6), (-24, 23.6)]) > 0, "orange")
    # back: three long planes
    m.fill((m.Z < 16.4 - np.maximum(m.AY - 3.4, 0) * 1.05 - np.maximum(m.X - 14, 0) * 0.2) & (m.Z > 6) & (m.AY < 10.5) & (m.X > -40) & (m.X < 33), K)
    m.ink((np.abs(m.a2 - 3.6) < 0.45) & (m.x2 > -38) & (m.x2 < 14), VI)
    m.vent(-36, -26, 0, 2.8, slat=K2, step=1.0)
    m.sheet(m.rect(-22, -4, -1, 2.4), K2, 1)
    m.ink(m.rect(-20, -6, -1, 0.5) & (np.mod(np.floor(m.x2 / 1.5), 4) == 0), SE)
    for x in (0, -24):
        m.cut((np.abs(m.x2 - x + m.a2 * 0.4) < 0.4) & (m.a2 < 9), 1, K2)
    m.canopy([(13, 3.8, 10, 13, 16.4), (18, 4.8, 9, 12, 17.6), (26, 4.2, 8, 10.4, 15.4), (33, 2.4, 6, 8, 10.8), (37, 0.8, 5, 6.8, 7.6)], K2, bows=(17.6, 26), rim=0.8)
    m.anchor("seat", 24.5, 0)
    m.barrel(34, 47, 0, 4.4, 1.2, mat="gunmetal2", sleeve=K, brake=VI, hot=SE)
    m.prism([(38, 0), (36, 3), (28, 4), (28, 0)], 2, 7.0, K2, bevel=0.8)
    m.fin([(-24, 8), (-37, 15.4), (-42, 15.4), (-41, 8)], 11.5, 0.55, 1.2, K, trim=VI, tw=0.6)
    slot(m, -46, 2.5, 6.4, 1.7, 1.9, depth=3)
    slot(m, -46, 6.5, 6.4, 1.7, 1.9, depth=3)
    m.anchor("door", 7, 9)
    m.edges({K2: K, K: "war_gun2"}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-21.5, 27.4, -42)
    cargo(m, [(-28, 20), (-11, 15), (6, 14)])
    return m


def ghostrunner():
    """A knife with a false belly: slim black hull, swept wings, plates that
    slide open where no scanner looks."""
    m = Hull(96, 48, 22, 0.48)
    wing = [(10, 5), (3, 21.6), (-1, 23.4), (-6, 23), (-14, 12), (-24, 6)]
    d = facet(m, wing, 3.6, 4.0, slope=0.4, top=8.4)
    m.ink((d > 0) & (d < 0.9) & (m.x2 > -8), VI)
    m.ink((np.abs(m.x2 + m.a2 * 0.5 - 4) < 0.45) & (d > 1), VI)
    m.ink(m.dist([(0, 16), (-2.6, 19.4), (-5, 19.4), (-4.4, 16)]) > 0, "orange")
    tail = [(-28, 5), (-37, 15), (-44, 16.4), (-46, 14), (-45, 5)]
    d2 = facet(m, tail, 3.0, 4.0, slope=0.4, top=8.0)
    m.ink((d2 > 0) & (d2 < 0.8), VI)
    can = [(33, 4), (28, 9.4), (24.6, 9.6), (24.6, 4)]
    m.prism(can, 6, 8.4, K, bevel=0.7, trim=VI, tw=0.6)
    # hull: flat-topped and eight-sided
    body = [(47.5, 0), (42, 2.2), (32, 5.2), (18, 7.4), (-30, 8.4), (-44, 6.4), (-44, 0)]
    dd = m.dist(body)
    hz = np.minimum(5.5 + dd * 1.5, 14.4 - np.maximum(m.x2 - 22, 0) * 0.28)
    m.fill((dd > 0)[:, :, None] & (m.Z < hz[:, :, None]) & (m.Z > (1.0 + np.maximum(2.6 - dd, 0))[:, :, None]), K)
    m.paint((np.abs(m.Z - 5.4) < 0.4) & (m.AY < 9) & (m.X > -42) & (m.X < 38), VI, only=(K,))
    m.ink((np.abs(m.a2 - 3.2) < 0.4) & (m.x2 > -40) & (m.x2 < 14), VI)
    # the hold nobody finds: two false plates a hair out of line
    for x0, x1 in ((-23, -13), (-11.6, -1.6)):
        r = m.rect(x0, x1, -1, 5.4)
        m.sheet(r, K2, 1)
        m.ink(r & ((m.x2 < x0 + 0.6) | (m.x2 > x1 - 0.6) | (m.a2 > 4.8)), "gunmetal2")
        m.ink(m.rect(x0 + 4, x1 - 4, -1, 0.6), VI)
    m.vent(-40, -28, 0, 2.6, slat=K2, step=0.96)
    m.canopy([(12, 3.6, 10, 12.4, 15), (17, 4.6, 9, 11.6, 16.4), (25, 4.0, 8, 10.2, 14.4), (32, 2.4, 6, 8, 10.6), (37, 0.8, 5, 6.8, 7.6)], K2, bows=(16.6, 25), rim=0.8)
    m.anchor("seat", 22.5, 0)
    m.fill((m.X > 22) & (m.X < 32) & (np.abs(m.AY - 6) < 1.2) & (m.Z > 2.4) & (m.Z < 5.2), K2)
    m.fill((m.X > 31) & (m.X < 33.6) & (np.abs(m.AY - 6) < 0.6) & (m.Z > 3.2) & (m.Z < 4.6), SE)
    for s in (1, -1):
        m.anchor("muzzle", 33, 6 * s)
    m.fin([(-30, 8), (-41, 18), (-46, 18), (-45, 8)], 6.4, 0.32, 1.2, K, trim=VI, tw=0.6)
    slot(m, -45, 3.0, 7.0, 2.4, 2.0, depth=3, key=False)
    for s in (1, -1):
        m.anchor("engine", -44, 3 * s)
    m.anchor("door", 5, 7)
    m.edges({K2: K, K: "war_gun2"}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(0, 21.8, -41)
    cargo(m, [(-18, 3), (-12, 3), (-6, 3)])
    return m


def halberd():
    """A gunship built round two cannons: armoured hull, broad shoulders, a
    gun house on each arm."""
    m = Hull(110, 72, 34, 0.5)
    # arms and gun houses
    m.prism([(26, 8), (22, 24), (4, 24), (-8, 10)], 6, 12, G2, bevel=1.4, under=1.4)
    m.prism([(22, 12), (19.6, 24), (8, 24), (0, 12)], 10, 14.6, P, bevel=1.4, trim=G, tw=0.9)
    m.vent(8, 17, 14.4, 21, slat=G, step=1.0)
    house = [(28, 25.4), (28, 33), (24.6, 35.4), (-4, 35.4), (-8, 33), (-8, 25.4), (-5, 23.6), (24, 23.6)]
    m.prism(house, 3, 15.0, G, bevel=2.0, under=1.6, trim=P, tw=1.0)
    m.prism([(20, 26), (20, 33), (3, 33), (3, 26)], 13, 18.0, P, bevel=1.4, trim=G, tw=0.9)
    m.sheet(m.rect(5, 18, 28.6, 30.4), R, 1)
    m.vent(-6, 1, 26.4, 32.6, slat=G2, step=1.0)
    m.barrel(24, 52.5, 30, 9, 2.6, hot="lamp_red_dim")
    m.tube((26, 30, 9), (29.4, 30, 9), 4.0, R2)
    # hull
    m.loft([(-52, 10.6, 1.6, 8, 15), (-38, 13.6, 0.8, 8, 17.4), (-10, 14, 0.6, 8, 18), (16, 13, 1, 8, 17.4), (32, 9.4, 1.6, 7.6, 14.6),
            (44, 5.6, 2.6, 6.8, 10.6), (52, 2.4, 3.8, 6.4, 8.2)], G2, top=3.0, bot=2.4)
    m.sheet(m.dist([(51.4, 0), (50, 2.6), (43, 5.4), (38, 7.0), (38, 0)]), R, 1, trim=R2, tw=0.7)
    for x0, x1, w in ((14, 31, 11), (-4.6, 12.8, 13), (-23.4, -6, 13.4), (-40, -24.8, 13)):
        m.prism([(x1, 5.4), (x1 - 1.6, w - (1.6 if x1 > 30 else 0)), (x0, w), (x0, 5.4)], 12, 18.6 if x1 < 30 else 16.8, P, bevel=1.6, trim=G, tw=0.9)
    m.paint((np.abs(m.Z - 7) < 0.5) & (m.AY > 6) & (m.AY < 14.6) & (m.X > -44) & (m.X < 44), R2, only=(G2, G))
    # spine with stripe, skull and turret ring
    m.prism([(14, 0), (14, 4.4), (8, 6), (-42, 6), (-45, 4), (-45, 0)], 15, 21.4, G, bevel=1.4, trim=P, tw=0.9)
    m.pad(5, 0, 7.4, 22.6, G2, R)
    m.anchor("muzzle", 18.5, 0)
    m.decal(SKULL, -14.5, 0, "stencil", px=0.75, dark=G2)
    m.sheet(m.rect(-31, -22, -1, 1.6), R, 1)
    m.vent(-41, -33, 0, 4.4, slat=G2, step=1.0)
    m.canopy([(24, 5.4, 11, 14.6, 18.4), (30, 6.6, 10, 13.4, 20), (38, 5.8, 8, 11.4, 17.4), (45, 3.4, 6, 8.8, 12), (49, 1.2, 5, 7.6, 8.6)], P, bows=(29.4, 38), rim=0.9)
    m.anchor("seat", 38, 0)
    # stern: tail planes and four bells
    m.prism([(-36, 11), (-43, 23), (-52, 25), (-52, 11)], 7, 11.4, G, bevel=1.2, trim=R, tw=1.0)
    m.fin([(-41, 10), (-47, 20), (-53.4, 20), (-53.4, 8), (-43, 8)], 24, 0.12, 1.8, P, trim=G, tw=0.8, tip=R, tiph=2.6)
    m.prism([(-42, 0), (-42, 13), (-51, 14), (-52.4, 12), (-52.4, 0)], 1.4, 19.0, G, bevel=1.8, under=1.6, trim=P, tw=1.0)
    m.sheet(m.rect(-50, -44.6, 6.4, 11), "orange", 1)
    m.bell(-55, 7.5, 5.8, 4.0, 5.5, band=R2)
    m.bell(-55, 7.5, 14.2, 4.0, 5.5, band=R2)
    m.anchor("door", 8, 13.5)
    m.edges({G2: "war_gun", G: P, P: LT, R2: R}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-48.5, 23.4, -47.5)
    cargo(m, [(-38, 20), (-20, 18), (6, 22)])
    return m


def lancer():
    """Heavy fighter: a cannon with armour bolted round it, twin nacelles
    and a gun pod out on each short wing."""
    m = Hull(100, 76, 28, 0.48)
    wing = [(4, 12), (0, 30), (-6, 36), (-20, 36), (-24, 30), (-28, 12)]
    m.prism(wing, 6, 9.8, G2, bevel=1.2, under=1.2)
    m.prism([(1, 21), (-2, 29.4), (-20, 29.4), (-24, 21)], 8, 11.8, P, bevel=1.2, trim=G, tw=0.9)
    m.vent(-18, -5, 22.6, 27.6, slat=G, step=0.96)
    m.prism([(0, 31), (-3, 37), (-26, 37), (-29, 35), (-29, 31.6), (-26, 31)], 4, 12.4, G, bevel=1.4, under=1.0, trim=P, tw=0.8)
    m.sheet(m.rect(-23, -6, 33.4, 35), R, 1)
    m.barrel(-6, 6, 34.5, 8, 1.3, hot="lamp_red_dim")
    # nacelles
    m.loft([(-46, 5.0, 2.4, 9, 15.4), (-34, 6.4, 1.6, 9, 17.4), (-8, 6.4, 1.6, 9, 17), (8, 5.0, 3, 9, 14.6), (14, 3.4, 5, 9, 12.6)], G, yc=16, top=2.8, bot=2.6)
    m.fill((m.X > 11) & (np.hypot(m.AY - 16, m.Z - 9) < 2.8), "dark", only_solid=True)
    m.fill((m.X > 12.6) & (np.abs(np.hypot(m.AY - 16, m.Z - 9) - 3.2) < 0.6), R, only_solid=True)
    m.prism([(5, 13), (5, 19), (-13, 20), (-13, 12)], 13, 18.4, P, bevel=1.6, trim=G, tw=0.9)
    m.prism([(-14.6, 12), (-14.6, 20), (-34, 20), (-36, 18), (-36, 14), (-34, 12)], 13, 19.0, P, bevel=1.6, trim=G, tw=0.9)
    m.ink(m.rect(-9, 3, 15, 17), R)
    m.vent(-33, -18, 13.6, 18.4, slat=G2, step=0.96)
    m.bell(-50, 16, 9, 5.8, 7.0, band=R2)
    # body
    m.loft([(-42, 8, 1.6, 8, 15), (-30, 10.4, 0.8, 8, 17), (-4, 10.8, 0.6, 8, 17.4), (12, 9.4, 1, 8, 16), (26, 6.6, 1.8, 7.4, 12.6),
            (36, 4.4, 2.6, 6.8, 10), (43, 2.8, 3.6, 6.4, 8.8)], G2, top=2.9, bot=2.3)
    m.sheet(m.dist([(42, 0), (41, 2.6), (34, 4.6), (31, 5.4), (31, 0)]), R, 1, trim=R2, tw=0.6)
    m.sheet(m.dist([(29, 4.4), (24, 7.0), (10, 9.4), (-2, 10.2), (-2, 6.8), (12, 6.4)]), P, 1, trim=G, tw=0.7)
    m.prism([(4, 0), (4, 4.8), (-2, 6.8), (-34, 6.8), (-38, 4.6), (-38, 0)], 13, 20.0, G, bevel=1.6, trim=P, tw=0.9)
    m.sheet(m.rect(-11, 2.6, -1, 1.5), R, 1)
    m.decal(SKULL, -20, 0, "stencil", px=0.72, dark=G2)
    m.sheet(m.rect(-34, -28, -1, 3.6), "orange", 1)
    m.canopy([(5.6, 4.4, 12, 14.8, 18.6), (12, 5.8, 10, 13.8, 20.4), (21, 5.4, 9, 12, 19), (30, 3.4, 7, 9.6, 13.4), (35, 1.2, 6, 8.4, 9.4)], P, bows=(11.6, 21.4), rim=0.9)
    m.anchor("seat", 22, 0)
    m.barrel(36, 49.5, 0, 6.2, 2.4, hot="lamp_red_dim")
    m.tube((36, 0, 6.2), (39, 0, 6.2), 3.2, R2, yside=False)
    m.fin([(-29, 15), (-41, 25), (-46.4, 25), (-46, 15)], 17, 0.26, 1.3, P, trim=G, tw=0.7, tip=R, tiph=2.6)
    m.vent(-41, -38.6, 0, 5, slat=P, step=0.96, axis="y")
    m.anchor("door", 2, 10.5)
    m.edges({G2: "war_gun", G: P, P: LT, R2: R}, 1.0)
    m.anchor("tractor", -8, 0)
    m.nav(-14.5, 36.2, -40.4)
    cargo(m, [(-30, 24), (-14, 26), (10, 24)])
    return m


def nightjar():
    """One wing, no tail, nothing to see: blended black facets with buried
    engines and a long bomb bay."""
    m = Hull(104, 96, 20, 0.52)
    wing = [(51.5, 0), (44, 6), (14, 26), (-12, 41), (-24, 47.4), (-30, 47.4), (-27, 41), (-20, 31), (-34, 22.4), (-26, 14.6), (-44, 7), (-50, 0)]
    d = facet(m, wing, 5.0, 2.6, slope=0.36, top=9.0)
    edge = (d > 0) & (d < 1.1)
    m.ink(edge & (m.x2 > -25), VI)
    m.ink(edge & (m.x2 > -20) & (np.mod(np.floor(m.x2 / 2), 13) == 0), SE)
    for a, c in ((1.05, 34.0), (1.05, 18.0), (1.05, 2.0)):
        m.ink((np.abs(m.x2 + m.a2 * a - c) < 0.5) & (d > 1.8) & (m.a2 > 10), VI)
    # centre body
    body = [(46, 0), (38, 4.6), (22, 8.6), (-24, 10.4), (-40, 6), (-46, 0)]
    dd = m.dist(body)
    m.fill((dd > 0)[:, :, None] & (m.Z < np.minimum(7 + dd * 0.95, 14.6 - np.maximum(m.x2 - 26, 0) * 0.28)[:, :, None]) & (m.Z > 4), K)
    m.ink((dd > 0) & (dd < 0.6), VI)
    # bomb bay doors, a hazard hairline round them
    r = m.rect(-19, 9, -1, 4.8)
    m.sheet(r, K2, 1)
    m.ink(r & ((m.x2 < -18.2) | (m.x2 > 8.2) | (m.a2 > 4.2)), VI)
    m.ink(m.rect(-18, 8, -1, 0.4), "dark")
    for x in (-11.5, -4.5, 2.5):
        m.ink((np.abs(m.x2 - x) < 0.4) & (m.a2 < 4.2), "dark")
    m.anchor("muzzle", 0, 0)
    # guns under the leading edge
    m.prism([(36, 8.0), (36, 11.0), (20, 13.4), (20, 6.8)], 2.4, 8.0, K2, bevel=0.8, trim=VI, tw=0.5)
    m.fill((m.X > 35) & (m.X < 37.4) & (np.abs(m.AY - 9.5) < 0.9) & (np.abs(m.Z - 5) < 0.9), SE)
    for s in (1, -1):
        m.anchor("muzzle", 37, 9.5 * s)
    # engine humps: intakes ahead, glow buried in the trailing edge
    hump = [(8, 14.6), (5, 20.6), (-18, 23), (-29, 21.6), (-25, 15.4), (-16, 13)]
    dh = m.dist(hump)
    m.fill((dh > 0)[:, :, None] & (m.Z < np.minimum(8.4 + dh * 1.1, 12.2)[:, :, None]) & (m.Z > 4), K)
    m.ink((dh > 0) & (dh < 0.6), VI)
    m.fill((m.X > 3.4) & (m.X < 8.4) & (m.AY > 14.8) & (m.AY < 20) & (m.Z > 8) & (m.Z < 10.8), "dark", only_solid=True)
    m.vent(-15, -5, 15.6, 20.6, slat=K2, step=1.04)
    for x, y in ((-31.2, 19.5), (-24.6, 14.0)):
        g = (np.abs(m.X - x - 5) < 5) & (np.abs(m.AY - y) < 2.4)
        m.fill(g & (m.Z > 7.4), "empty")
        m.fill(g & (m.Z > 6.4) & (m.Z < 7.6), "soot")
        for q in (1.4, 3.4, 5.4):
            m.fill((np.abs(m.X - x - q) < 0.5) & (np.abs(m.AY - y) < 2.4) & (m.Z > 6.4) & (m.Z < 7.8), VI)
        m.fill((np.abs(m.X - x - 7.8) < 1.0) & (np.abs(m.AY - y) < 1.7) & (m.Z > 6.4) & (m.Z < 7.6), "engine_halo")
        m.fill((np.abs(m.X - x - 9.4) < 0.7) & (np.abs(m.AY - y) < 1.9) & (m.Z > 7) & (m.Z < 9.6), "engine_ring")
        for s in (1, -1):
            m.anchor("engine", x, y * s)
    m.ink(m.dist([(-14, 34), (-18, 38), (-22, 38), (-19, 34)]) > 0, "orange")
    m.canopy([(15, 3.8, 10, 12.4, 15.4), (21, 4.8, 9, 11.6, 16.6), (29, 4.2, 8, 10.2, 14.8), (37, 2.4, 6, 8.2, 10.8), (42, 0.8, 5, 7, 7.8)], K2, bows=(20.4, 29), rim=0.8)
    m.anchor("seat", 27.5, 0)
    m.vent(-38, -26, 1.0, 4.6, slat=K2, step=1.04)
    m.anchor("door", 5, 11.5)
    m.edges({K2: K, K: "war_gun2"}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-25, 45.6, -46.5)
    cargo(m, [(-24, 26), (-8, 18), (6, 28)])
    return m


def packhorse():
    """Freighter of the belt: a long green spine with fat tanks slung down
    both sides under steel hoops, a round head, a cluster of bells."""
    m = Hull(126, 68, 36, 0.55)
    # keel and rack floor
    m.loft([(-56, 16, 1.6, 5, 9), (-46, 26, 0.8, 5, 8.6), (24, 27, 0.8, 5, 8.6), (38, 16, 1.4, 5, 9), (50, 9, 2, 5, 9)], "gunmetal2", top=3.6, bot=2.4)
    m.paint((np.abs(m.Z - 4.4) < 0.45) & (np.mod(np.floor(m.X / 1.65), 6) == 0) & (m.X < 30), "lamp_amber", only=("gunmetal2",))
    # tanks: an inner and an outer row
    X = ((14, 34), (-7, 13), (-28, -8), (-49, -29))
    for k, (x0, x1) in enumerate(X):
        a, b = ((C, C2, AG), (AG, AG2, C)), ((AG, AG2, C), ("steel", "steel2", AG))
        o = b if k % 2 else a
        drum(m, x0, x1, 7.4, 5, 12.5, 21.4, *o[0], yc=25.4)
        drum(m, x0, x1, 7.4, 6, 15.0, 25.0, *o[1], yc=11.8)
        for y in (25.4, 11.8):
            xm = (x0 + x1) / 2
            rad = np.hypot(m.x2 - xm, m.a2 - y)
            m.sheet(np.where(rad < 2.4, 2.4 - rad, -1.0), "steel2", 1, trim="steel", tw=0.7)
        m.ink((np.abs(m.x2 - (x0 + x1) / 2 - 5) < 0.7) & (np.abs(m.a2 - 25.4) < 3), "hazard" if k != 1 else "orange")
    # hoops over both rows
    for x in (35, 13.5, -7.5, -28.5, -49.6):
        w, z = (31.4, 27.4) if abs(x) < 48 else (29, 25)
        w = 29 if x > 30 else w
        e = (m.AY / w) ** 2.6 + (np.maximum(m.Z - 6, 0) / (z - 6)) ** 2.6
        m.fill((np.abs(m.X - x) < 1.3) & (e < 1.0) & (e > 0.8) & (m.Z > 3), "steel2")
        m.fill((np.abs(m.X - x) < 0.6) & (e < 1.06) & (e > 0.86) & (m.Z > 4), "steel")
        m.ink((np.abs(m.x2 - x) < 1.3) & (np.abs(m.a2 - 18.6) < 1.5), "hazard")
    # spine: walkway, pipes, dorsal turret pad
    m.prism([(38, 0), (38, 3.2), (-47, 3.2), (-47, 0)], 6, 27.6, AG, bevel=1.0, trim=AG2, tw=0.7)
    m.ink(m.rect(-46, 36, -1, 1.1), "steel2")
    m.ink(m.rect(-46, 36, -1, 1.1) & (np.mod(np.floor(m.x2 / 1.1), 3) == 0), "gunmetal2")
    m.pad(3, 0, 7.2, 29.4, AG2, C)
    # head: rounded cab
    m.loft([(34, 12.4, 2, 10, 22), (43, 13.4, 1.6, 10, 24), (51, 12.0, 1.8, 9.6, 21), (57, 8.4, 2.6, 8.4, 14.6), (61.4, 3.8, 4.4, 7.6, 10)], AG, top=2.5, bot=2.6)
    m.sheet(m.dist([(46, 0), (46, 7.4), (43, 10), (36, 9.4), (36, 0)]), C, 1, trim=C2, tw=0.8)
    m.vent(37.6, 43, 2, 7, slat="steel2", step=1.1)
    m.canopy([(46, 8.0, 12, 17, 23.4), (50, 10.6, 11, 15, 23.6), (54.6, 9.0, 9, 12.6, 19.4), (58.6, 5.4, 7, 9.8, 13.4), (61, 2.0, 6, 8.4, 9.6)], C2, bows=(50.4, 55.6), rim=0.9)
    m.anchor("seat", 50, 0)
    for y in (3, 6):
        for s in (1, -1):
            m.lamp(45.2, y * s, "lamp_amber", 0.6)
    m.loft([(48, 12.6, 0.8, 3.6, 6.6), (56, 11.4, 0.8, 3.6, 6.6), (61.5, 6, 1.6, 3.6, 5.6)], "steel2", top=2.6, bot=2.6)
    m.paint((m.X > 49) & (m.Z > 0.6) & (m.Z < 7) & (np.mod(np.floor((m.AY + m.Z) / 2), 2) == 0), "hazard", only=("steel2",))
    m.paint((m.X > 49) & (m.Z > 0.6) & (m.Z < 7), "hazard_k", only=("steel2",))
    m.fill((np.hypot(m.AY - 9.4, m.Z - 9.6) < 1.7) & (m.X > 50) & (m.X < 56.4), "lamp_white")
    m.barrel(50, 62.5, 11.5, 6.0, 1.0, hot="laser")
    # stern block
    m.loft([(-57.6, 18, 2, 9, 17), (-54, 21, 1.4, 9, 20), (-49, 21.6, 1.4, 9, 20.4)], AG, top=3.2, bot=2.6)
    m.sheet(m.rect(-56, -51.6, 5, 17), C, 1)
    m.ink(m.rect(-56, -51.6, 5, 17) & (np.mod(np.floor((m.x2 + m.a2) / 2), 2) == 0), AG2)
    for y, z in ((7.0, 6.0), (7.0, 14.4), (16.0, 9.6)):
        m.bell(-63, y, z, 4.0 if y < 10 else 4.8, 6.5, shell="gunmetal", band=AG2)
    m.anchor("door", 40, 15.5)
    m.mast(37, 6, 5.0, "lamp_red")
    m.edges({"gunmetal2": "gunmetal"}, 1.0)
    m.anchor("tractor", -4, 0)
    m.nav(-17, 31.4, -53)
    cargo(m, [(-31, 26), (-1, 26), (28, 26)])
    return m


def lodestar():
    """A collector that carries its own gate: the great tractor ring ahead,
    a round-shouldered hull and an open hopper behind."""
    m = Hull(140, 84, 36, 0.57)
    # hull: rounded, wide at the hips
    m.loft([(-63, 19, 1.6, 8, 14), (-52, 23.4, 0.8, 8, 17), (-30, 24, 0.6, 8, 17.6), (-12, 19.6, 1, 8, 17), (2, 11.6, 2, 8, 14.6), (9, 6.6, 3.4, 8, 12)], AG, top=2.8, bot=2.6)
    m.paint((np.abs(m.Z - 5) < 0.5) & (np.mod(np.floor(m.X / 1.7), 6) == 0) & (m.X < 0), "lamp_amber", only=(AG,))
    # cream shoulder plates following the curve
    for p in ([(-14, 12), (-14, 18.6), (-29, 22.6), (-29, 12)], [(-31, 12), (-31, 22.6), (-46, 22.4), (-46, 12)]):
        ds = m.dist(p)
        m.sheet(np.where(ds > 0, ds, -1.0), C, 2, trim=C2, tw=0.9)
    m.vent(-44, -33, 14.4, 20, slat="steel2", step=1.14)
    m.sheet(m.rect(-26, -17, 14.4, 17), "orange", 1)
    # hopper with collected ore under a rolling frame
    hop = [(-13, 0), (-13, 8.4), (-15, 10.8), (-43, 10.8), (-46, 8), (-46, 0)]
    m.prism(hop, 12, 21.6, AG, bevel=0.6, trim=C, tw=1.4)
    pit = m.dist(hop) > 1.6
    m.cut(pit, 14, "dark")
    heap(m, pit, -29, 0, 15, 9, 14, 21.8, seed=8)
    for x in (-22, -36):
        m.fill((np.abs(m.X - x) < 1.0) & (m.AY < 11.6) & (m.Z > 21) & (m.Z < 23.4), "steel2")
        m.ink((np.abs(m.x2 - x) < 1.0) & (np.mod(np.floor(m.a2 / 2), 2) == 0) & (m.a2 < 11.6), "hazard")
    # arms sweeping from the hips to the ring
    m.tube((-10, 16, 9), (16, 25, 9), 4.4, AG)
    m.tube((0, 19.4, 9), (6, 21.6, 9), 5.0, C)
    # the ring
    rx, R0, R1 = 35.0, 27.0, 34.4
    rad = np.hypot(m.X - rx, m.Y)
    ang = np.arctan2(m.Y, m.X - rx)
    tor = ((rad - (R0 + R1) / 2) / 3.7) ** 2 + ((m.Z - 9) / 5.4) ** 2
    m.fill(tor < 1, C)
    seg = np.mod((ang + np.pi) / (2 * np.pi) * 16 + 0.5, 1.0)
    m.fill((tor < 1.0) & ((seg < 0.08) | (seg > 0.92)), "steel2")
    m.fill((tor < 1.0) & (seg > 0.34) & (seg < 0.66) & (m.Z > 8), AG)
    m.fill((tor < 1.32) & (np.abs(seg - 0.5) < 0.05) & (m.Z > 5), "steel2")
    m.paint((rad < R0 + 1.6) & (rad > R0 - 1) & (np.abs(m.Z - 9) < 2.6), "helix_cyan", only=(C, AG, "steel2"))
    m.paint((rad < R0 + 1.6) & (rad > R0 - 1) & (np.abs(m.Z - 9) < 1.3) & (seg > 0.14) & (seg < 0.86), "helix_glow", only=("helix_cyan",))
    m.ink((np.abs((rad - 30.7)[:, :, 0]) < 0.6) & (np.abs(seg[:, :, 0] - 0.5) > 0.2) & (np.abs(seg[:, :, 0] - 0.5) < 0.38), "helix_cyan", only=(C,))
    # hub on three spokes, the tractor lens in it
    for a in (np.pi, np.pi / 3.2, -np.pi / 3.2):
        m.tube((rx, 0, 8.4), (rx + np.cos(a) * 28, np.sin(a) * 28, 9), 1.3, "steel2", yside=False)
        for q in (0.45, 0.72):
            c = (rx + np.cos(a) * 28 * q, np.sin(a) * 28 * q)
            m.tube((c[0] - np.cos(a), c[1] - np.sin(a), 8.8), (c[0] + np.cos(a), c[1] + np.sin(a), 8.8), 2.0, "hazard", yside=False)
    m.tube((rx, 0, 3), (rx, 0, 12.6), 5.4, AG2, yside=False)
    m.tube((rx, 0, 12), (rx, 0, 14.4), 4.2, C, yside=False)
    m.tube((rx, 0, 13.6), (rx, 0, 15.6), 2.6, "helix_glow", yside=False)
    # lasers on the ring's shoulders
    m.prism([(66, 12.6), (66, 17.4), (57, 21), (56, 14)], 9, 16.4, AG2, bevel=1.2, trim=C, tw=0.8)
    m.barrel(60, 69.5, 15, 13.0, 1.3, sleeve="steel", hot="laser")
    # bridge: a dome looking into the ring
    m.loft([(-13, 9.4, 12, 15, 22), (-6, 10.4, 10, 14.6, 23.6), (1, 9, 8, 13.6, 21), (7, 5, 7, 11.4, 15)], C, top=2.4, bot=3)
    m.canopy([(-5, 6.4, 14, 18, 24.4), (-1, 8.2, 12, 16.6, 25), (4, 6.8, 10, 14, 20.4), (8.4, 3.4, 8, 11.6, 14)], C2, bows=(-1.4, 4), rim=0.9)
    m.anchor("seat", -1, 0)
    for y in (4, 6.6):
        for s in (1, -1):
            m.lamp(-8, y * s, "lamp_amber", 0.6)
    # engines
    m.loft([(-64.6, 20.4, 2, 9, 16.4), (-60, 21.6, 1.6, 9, 18.6), (-50, 21, 1.6, 9, 19.4)], AG2, top=3.2, bot=2.6)
    m.vent(-61, -52, 3, 17, slat="steel2", step=1.14, axis="y")
    for y, z, q in ((7.0, 5.6, 4.0), (7.0, 13.6, 3.6), (15.0, 9.2, 5.2)):
        m.bell(-69, y, z, q, 6.0, shell="gunmetal", band=AG2)
    m.anchor("door", -9, 16.5)
    m.mast(-49, 6.4, 5.0, "lamp_red")
    m.edges({AG2: AG, C2: C}, 1.0)
    m.anchor("tractor", 35, 0)
    m.nav(-50, 23, -63)
    cargo(m, [(-48, 15), (-36, 15), (-24, 15)])
    return m


def claw3(m, x, y, z, L):
    """Grab: three hooked fingers round a palm, both sides, mirrored."""
    m.tube((x - 2.4, y, z), (x + 1.4, y, z), 3.6, I)
    m.tube((x - 0.6, y, z), (x + 0.8, y, z), 3.9, "hazard")
    for a in (np.pi / 2, np.pi * 7 / 6, -np.pi / 6):
        c, s = np.cos(a), np.sin(a)
        pts = [(x + 1, 2.4), (x + L * 0.42, 6.0), (x + L * 0.8, 5.2), (x + L, 2.6)]
        for (x0, r0), (x1, r1) in zip(pts, pts[1:]):
            m.tube((x0, y + c * r0, z + s * r0), (x1, y + c * r1, z + s * r1), 1.15, "steel" if x1 < x + L else "bare_metal", r2=0.9 if x1 < x + L else 0.4)
        m.tube((x + L * 0.42 - 0.6, y + c * 6, z + s * 6), (x + L * 0.42 + 0.6, y + c * 6, z + s * 6), 1.7, I)


def scrapjaw():
    """Junkyard crab: a hunched yellow head, long green arms ending in
    claws, salvage drums on its flanks and a scrap pit on its back."""
    m = Hull(118, 72, 36, 0.53)
    m.loft([(-54, 23, 1.4, 6, 12), (-44, 27.4, 0.6, 6, 12.4), (-4, 28, 0.6, 6, 12.4), (12, 22, 1, 6, 12), (26, 13, 1.4, 6, 12)], I2, top=3.0, bot=2.4)
    m.paint((np.abs(m.Z - 4.6) < 0.45) & (np.mod(np.floor(m.X / 1.6), 6) == 0) & (m.X < 10), "window", only=(I2,))
    # drums: whatever it found, whatever colour it was
    for k, (x0, x1) in enumerate(((-12, 2.4), (-28, -13.4), (-44, -29.4))):
        a = ((C, C2, "steel2"), (AG, AG2, C), ("steel", "steel2", "rust2"))[k]
        drum(m, x0, x1, 7.2, 5, 13, 21.6, *a, yc=21.6)
        rad = np.hypot(m.x2 - (x0 + x1) / 2, m.a2 - 21.6)
        m.sheet(np.where(rad < 3.0, 3.0 - rad, -1.0), "steel2", 1, trim=Yl, tw=0.8)
    for x in (3.4, -12.7, -28.7, -45):
        e = ((m.AY - 21.6) / 8.6) ** 2 + ((m.Z - 12) / 10.8) ** 2
        m.fill((np.abs(m.X - x) < 1.1) & (e < 1.0) & (e > 0.7) & (m.Z > 4), "steel2")
    # shoulders and arms
    m.tube((9, 20.6, 4), (9, 20.6, 16.4), 7.0, AG)
    m.tube((9, 20.6, 15), (9, 20.6, 17.6), 4.8, "steel")
    m.tube((9, 20.6, 16), (9, 20.6, 18.6), 2.4, "hazard")
    m.tube((11, 21, 11), (27, 26.4, 13.4), 3.4, AG)
    m.tube((15, 22.4, 11.6), (18, 23.4, 12.2), 3.9, C)
    m.tube((12, 17, 15.6), (26, 23.8, 16.2), 1.0, "bare_metal")
    m.tube((27.4, 26.4, 8.4), (27.4, 26.4, 18.0), 4.0, I)
    m.tube((27.4, 26.4, 17), (27.4, 26.4, 19), 2.4, "hazard")
    m.tube((28, 26, 12.6), (43, 20.6, 10.6), 2.7, C)
    m.tube((33, 24.2, 12), (36, 23.2, 11.5), 3.2, AG)
    claw3(m, 45, 20, 10.4, 13)
    for s in (1, -1):
        m.anchor("muzzle", 53.7, 20 * s)
    # pit walls and scrap
    pitp = [(8, 0), (8, 10), (5.4, 12.6), (-41, 12.6), (-44, 10), (-44, 0)]
    m.prism(pitp, 8, 21.6, Yl, bevel=0.6, trim=Y2, tw=0.9)
    pit = m.dist(pitp) > 1.6
    m.ink((m.dist(pitp) > 0) & ~pit & (np.mod(np.floor((m.x2 + m.a2) / 2), 4) == 0), "hazard_k")
    m.cut(pit, 16, "dark")
    rng = np.random.default_rng(12)
    for _ in range(150):
        x, y, z = rng.uniform(-41, 5), rng.uniform(-9.6, 9.6), rng.uniform(9, 17.6)
        a, b, c = rng.uniform(1.2, 4.6), rng.uniform(0.8, 2.6), rng.uniform(0.6, 1.8)
        m.fill((np.abs(m.X - x) < a) & (np.abs(m.Y - y) < b) & (np.abs(m.Z - z) < c) & pit[:, :, None],
               ("steel2", "rusty", "gunmetal", "steel", "rust2", AG2, "copper", W2, "war_red2", "gunmetal2")[rng.integers(10)])
    # crane over the pit
    for x in (-8, -30):
        m.fill((np.abs(m.X - x) < 1.2) & (np.abs(m.AY - 13.4) < 1.3) & (m.Z > 12) & (m.Z < 27), I)
        m.fill((np.abs(m.X - x) < 1.2) & (m.AY < 14.6) & (m.Z > 25.6) & (m.Z < 28.4), Yl)
        m.chevrons((np.abs(m.x2 - x) < 1.2) & (m.a2 < 14.6), w=2.0)
    m.fill((np.abs(m.Y + 4) < 1.1) & (m.X > -31) & (m.X < -7) & (m.Z > 28) & (m.Z < 30), "steel2")
    m.fill((np.abs(m.X + 17) < 2.6) & (np.abs(m.Y + 4) < 2.4) & (m.Z > 28.6) & (m.Z < 32), "hazard")
    m.tube((-17, -4, 19.6), (-17, -4, 29), 0.5, "dark", yside=False)
    m.tube((-17, -4, 17), (-17, -4, 20), 2.6, "war_red2", yside=False)
    # head
    m.loft([(9, 11.4, 2, 10, 21), (18, 12.8, 1.6, 10, 23.4), (27, 11.6, 1.6, 9.6, 21), (35, 8.0, 2.4, 8.6, 15), (40, 4.6, 4, 7.4, 10.6)], Yl, top=2.5, bot=2.6)
    m.paint((m.Z < 5.4) & (m.X > 9) & (m.X < 41) & (m.AY < 13.6), I2, only=(Yl,))
    m.chevrons(m.rect(10, 13.4, 0, 9), w=2.0)
    m.sheet(m.rect(15, 20, 1.4, 6.4), "orange", 1)
    m.canopy([(20.6, 7.4, 13, 17.4, 23), (25, 9.4, 11, 15.4, 23.4), (31, 7.8, 9, 12.4, 18.6), (36, 4.4, 7, 9.8, 12.6), (38.6, 1.8, 6, 8.6, 9.6)], Y2, bows=(25, 31), rim=1.0)
    m.anchor("seat", 25, 0)
    for y in (3, 5.4, 7.8):
        for s in (1, -1):
            m.lamp(20.0, y * s, "lamp_amber", 0.55)
    # stripping beam: a ringed horn
    m.tube((38, 0, 7), (43, 0, 7), 2.6, I, yside=False)
    for q, r in ((40, 3.4), (42, 3.9), (44, 4.4)):
        m.fill((np.abs(m.X - q) < 0.55) & (np.hypot(m.Y, m.Z - 7) < r) & (np.hypot(m.Y, m.Z - 7) > r - 1.6), "copper")
    m.tube((42, 0, 7), (45.4, 0, 7), 1.2, "laser", yside=False)
    m.anchor("muzzle", 46, 0)
    # stern
    m.loft([(-56, 16, 2, 9, 17), (-52, 18.4, 1.4, 9, 20), (-45, 18.4, 1.4, 9, 20)], Yl, top=3.4, bot=2.6)
    m.chevrons(m.rect(-55, -51, 0, 15), w=2.2, fwd=-1)
    m.vent(-50.4, -46.4, 1, 15, slat=I, step=1.06, axis="y")
    m.bell(-58, 5.5, 8.4, 4.2, 6.0, shell=I, band=I2)
    m.bell(-58, 12.0, 8.4, 3.0, 5.0, shell=I, band=I2)
    m.anchor("door", 5, 25)
    m.mast(14, -8, 5.0, "lamp_red")
    m.edges({I2: I, Y2: Yl}, 1.0)
    m.anchor("tractor", 8, 0)
    m.nav(-45, 26, -54.6)
    cargo(m, [(-40, 19.5), (-25, 19.5), (-10, 19.5)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (seeker, lifeline, eclipse, wraith, ghostrunner, nightjar, halberd, lancer, packhorse, lodestar, scrapjaw)}
