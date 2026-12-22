"""Large player hulls in the fine style (fine_kit.py); built and exported by
fine_hulls.py. Units are old hull voxels, x forward, port +y.

  forge     Optimus: a boiler on engines, plasma lance, finned heat sinks
  tender    Corvane: a drone tender with six open cradles on its flanks
  harrow    WarTech x Corvane: a dropship with a bay open to its stern ramp
  paragon   WarTech x Corvane: a split-bowed flagship with a stepped citadel
"""
import numpy as np

from fine_kit import Hull, SKULL
from fine_small import bubble, cargo, drone

Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
G, G2, P, LT, R, R2 = "steel2", "war_gun2", "steel", "radiator", "war_red", "war_red2"
N, N2, AU, AU2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"


def tiers(m, steps, mat, trim, bevel=1.2, tw=1.0):
    """Stepped decks: a list of (outline, z0, z1), each trimmed at its rim."""
    for pts, z0, z1 in steps:
        m.prism(pts, z0, z1, mat, bevel=bevel, trim=trim, tw=tw)


def ports(m, z, gap, x0, x1, only, y0=0.0, mat="window", on=2, h=0.42):
    """A row of lit windows along the sides at height z."""
    m.paint((np.abs(m.Z - z) < h) & (np.mod(np.floor(m.X / 1.2), gap) < on) & (m.X > x0) & (m.X < x1) & (m.AY > y0), mat, only=only)


def bridge(m, pts, z, frame, h=4.6, roof=1.8, pane="window", trim=None):
    """Command bridge: a raked band of lit glass under a flat roof."""
    m.prism(pts, z - 1, z + h, frame, bevel=0.4)
    d = m.dist(pts)
    m.fill(((d < 0.9) & (d > -0.3))[:, :, None] & (m.Z > z + h * 0.3) & (m.Z < z + h * 0.85), "glass", only_solid=True)
    m.paint((m.Z > z + h * 0.42) & (m.Z < z + h * 0.8) & (d < 1.2)[:, :, None] & (d > -0.2)[:, :, None]
            & (np.mod(np.floor((m.X + m.AY) / 1.2), 4) != 0), pane, only=("glass",))
    big = [(x + (0.9 if x > np.mean([p[0] for p in pts]) else -0.6), y + (0.9 if y > 0 else 0)) for x, y in pts]
    m.prism(big, z + h, z + h + roof, frame, bevel=0.8, trim=trim, tw=0.8)


def sink(m, x0, x1, y, z, r):
    """Heat sink: a fat round stack of fins glowing between, both sides."""
    m.tube((x0, y, z), (x1, y, z), r * 0.72, "fire_dark")
    m.tube((x0, y, z), (x1, y, z), r * 0.6, "ember")
    near = np.hypot(m.AY - y, m.Z - z)
    k = np.mod(np.floor((m.X - x0) / 0.96), 3)
    L = x1 - x0
    e = np.clip(np.minimum(m.X - x0, x1 - m.X) / (L * 0.2), 0, 1)
    rr = r * (0.82 + 0.18 * np.sqrt(np.maximum(1 - (1 - e) ** 2, 0)))
    m.fill((m.X > x0) & (m.X < x1) & (near < rr) & (k != 0), "opt_iron")
    m.fill((m.X > x0) & (m.X < x1) & (near < rr) & (near > rr - 0.7) & (k == 1), "steel")
    for a in (x0 - 0.6, x1 - 1.4):
        m.tube((a, y, z), (a + 2.0, y, z), r * 0.9, Yl)
        m.tube((a + 0.5, y, z), (a + 1.4, y, z), r * 0.94, I)
    # clamp over the top, holding it to the arm
    m.fill((np.abs(m.X - (x0 + x1) / 2) < 1.6) & (near < r + 0.7) & (near > r - 1.2) & (m.Z > z - 2), Yl)
    m.fill((np.abs(m.X - (x0 + x1) / 2) < 0.6) & (near < r + 1.1) & (near > r - 0.6) & (m.Z > z), I2)


def forge():
    """A furnace that flies: a riveted boiler banded in yellow with fire
    behind its fins, a plasma lance for a nose and four heat sinks."""
    m = Hull(108, 60, 34, 0.5)
    # keel and arms to the heat sinks
    m.prism([(34, 0), (34, 8), (28, 13), (-44, 13), (-49, 9), (-49, 0)], 1, 9, I2, bevel=1.2, under=2.0)
    for x in (4.0, -24.0):
        m.prism([(x + 4, 8), (x + 2.6, 22), (x - 2.6, 22), (x - 4, 8)], 6, 11, I, bevel=1.0, trim=Yl, tw=0.8)
        m.tube((x, 11, 17), (x, 20, 13), 1.3, "bare_metal")
        m.tube((x, 9, 18), (x, 15, 15.2), 2.0, I2)
    sink(m, -6.5, 14.5, 22.6, 9.0, 6.6)
    sink(m, -35.5, -12.5, 22.6, 9.0, 7.2)
    # boiler: iron barrel, sunken fire, fins
    m.loft([(-49, 11, 4, 14, 24), (-42, 14.6, 1.6, 14, 27.6), (-10, 15.2, 1, 14, 28.6), (18, 14.6, 1.6, 14, 27.6), (28, 11.6, 3.6, 14, 24.6)], I2, top=2.1, bot=2.1)
    rr = np.hypot(m.Y, m.Z - 14)
    fins = ((m.X > -36) & (m.X < -14)) | ((m.X > -3) & (m.X < 17))
    m.fill(fins & (rr > 12.2) & (m.Z > 8), "empty")
    m.fill(fins & (rr < 12.8) & (rr > 11.2) & (m.Z > 8), "ember", only_solid=True)
    m.fill(fins & (rr < 12.6) & (rr > 11.2) & (m.Z > 8) & (m.AY < 4), "furnace", only_solid=True)
    fin = np.mod(np.floor((m.X + 60) / 1.0), 3) != 0
    m.fill(fins & fin & (rr < 14.6) & (rr > 11) & (m.Z > 7), "steel2")
    m.fill(fins & (np.mod(np.floor((m.X + 60) / 1.0), 3) == 1) & (rr < 14.6) & (rr > 13.9) & (m.Z > 7), "radiator")
    # yellow collars with bolt heads, spine rail over the fins
    for x0, x1, r in ((-46.5, -36, 15.0), (-14, -3, 15.8), (17, 24, 15.0)):
        on = (m.X > x0) & (m.X < x1) & (rr < r) & (m.Z > 4)
        m.fill(on & (rr > r - 2.6), Yl)
        m.fill(on & (rr > r - 2.6) & ((m.X < x0 + 1) | (m.X > x1 - 1)), Y2)
        ang = np.arctan2(m.Z - 14, m.Y)
        m.fill((m.X > x0 + 1.4) & (m.X < x0 + 2.4) & (rr < r + 0.5) & (rr > r - 1) & (m.Z > 6) & (np.mod(np.floor(ang / 0.075), 4) == 0), "steel")
    m.fill((m.X > -40) & (m.X < 20) & (np.abs(m.AY - 6.4) < 1.1) & (m.Z > 25.2) & (m.Z < 28.4), I)
    m.chevrons((m.x2 > -45) & (m.x2 < -41) & (m.a2 < 12), w=2.0)
    # view port into the fire: the crucible hatch between the fin banks
    d = np.hypot(m.x2 + 8.5, m.y2)
    m.fill((d < 6.2)[:, :, None] & (m.Z > 26) & (m.Z < 31), I)
    m.ink((d < 6.2) & (d > 5.2), "hazard")
    m.ink((d < 6.2) & (d > 5.2) & (np.mod(np.floor(np.arctan2(m.y2, m.x2 + 8.5) / 0.39), 2) == 0), "hazard_k")
    m.fill((d < 4.4)[:, :, None] & (m.Z > 28.4), "empty")
    m.ink(d < 4.4, "ember")
    m.ink(d < 3.4, "furnace")
    m.ink(d < 1.8, "molten")
    for a in (-1.5, 1.5):
        m.fill((np.abs(m.X + 8.5 - a) < 0.35) & (d < 4.6)[:, :, None] & (m.Z > 29.6) & (m.Z < 30.4), I2)
    # flues
    for x, y in ((-31, 9.8), (-22, 9.8)):
        m.tube((x, y, 21), (x - 2.5, y + 1.6, 31.4), 2.1, I)
        m.tube((x - 1.5, y + 1.0, 27.4), (x - 1.8, y + 1.2, 28.8), 2.5, Yl)
        m.fill((np.hypot(m.X - x + 2.5, m.AY - y - 1.6) < 1.3) & (m.Z > 29.8), "empty")
        m.fill((np.hypot(m.X - x + 2.4, m.AY - y - 1.5) < 1.3) & (m.Z > 28.8) & (m.Z < 29.9), "ember")
    # head: armoured cab hunched behind the lance
    m.loft([(17, 13.4, 3, 12, 26), (27, 12.0, 3.4, 12, 25), (35, 9.0, 4.2, 11, 20), (40, 6.4, 5, 10, 15.4)], Yl, top=2.6, bot=2.6)
    m.paint((m.X > 16) & (m.Z < 8.5), I2, only=(Yl,))
    m.sheet(m.dist([(27.4, 5.4), (25.4, 8.4), (19, 10), (19, 4.4), (26, 4.0)]), I, 1, trim=Y2, tw=0.7)
    m.canopy([(22, 5.0, 19, 23, 28.0), (27, 6.4, 17, 21.4, 28.4), (32, 5.8, 15, 18.4, 24.6), (36.6, 3.4, 13, 15.6, 18.6)], I, bows=(26.4, 31.4), rim=0.9)
    m.sheet(m.rect(18.2, 21.6, 0, 3.4), "orange", 1)
    m.anchor("seat", 25, 0)
    # plasma lance: coils round a white-hot core, tip caged by prongs
    m.tube((36, 0, 9.4), (46, 0, 9.4), 4.6, I, r2=3.4, yside=False)
    for x in (38.0, 41.0, 44.0):
        m.tube((x, 0, 9.4), (x + 1.3, 0, 9.4), 5.0 - (x - 38) * 0.16, "copper", yside=False)
    m.tube((44, 0, 9.4), (51.6, 0, 9.4), 1.5, "furnace", yside=False)
    m.tube((49, 0, 9.4), (52.4, 0, 9.4), 0.9, "plasma", yside=False)
    for y, z in ((2.7, 11.4), (2.7, 7.4)):
        m.tube((44, y, z), (50.6, y * 0.72, 9.4 + (z - 9.4) * 0.72), 0.75, "steel")
    m.anchor("muzzle", 51, 0)
    # two cutting torches under the cheeks
    m.prism([(36, 7), (34, 14), (24, 15.4), (18, 13), (18, 7)], 3, 9, Y2, bevel=1.2, trim=I, tw=0.8)
    m.barrel(28, 41, 12, 6.4, 1.9, mat=I, sleeve=Yl, brake="steel2", hot="laser")
    # pipes from boiler to sinks and lance
    m.tube((14, 12.4, 19.5), (30, 9.6, 15.6), 0.9, "copper")
    m.tube((-38, 13.6, 18), (-38, 19, 12.4), 1.1, "copper")
    m.tube((16, 13.6, 17), (13, 19, 12), 1.1, "copper")
    # engines
    m.loft([(-52, 13.2, 1.4, 13, 24.6), (-44, 14.4, 1, 13, 26)], Yl, top=2.6, bot=2.6)
    m.paint((m.X < -44) & (m.X > -47), I, only=(Yl,))
    m.bell(-54, 6.6, 7.0, 5.4, 6.4, shell=I, band=I2)
    m.bell(-54, 6.6, 18.4, 5.4, 6.4, shell=I, band=I2)
    m.lamp(-33, 0, "lamp_amber", 0.6)
    m.anchor("door", 19, 9)
    m.anchor("tractor", 6, 0)
    m.nav(-32, 25.0, -48.5)
    m.edges({I2: I}, 1.0)
    cargo(m, [(-38, 20), (-22, 8), (4, 8)])
    return m


def tender():
    """Mother hen: a stately stepped navy hull edged in gold, three open
    cradles on each flank, a drone asleep in every one."""
    m = Hull(124, 72, 38, 0.565)
    # spars and cradles
    spar = [(46, 10), (43, 19.6), (-46, 19.6), (-50, 10)]
    m.prism(spar, 5, 12, N2, bevel=1.0, under=1.5, trim=AU2, tw=0.7)
    for x in (27.5, 1.5, -24.5):
        tray = [(x + 11.4, 17), (x + 11.4, 31.4), (x + 8, 35.4), (x - 8, 35.4), (x - 11.4, 31.4), (x - 11.4, 17)]
        m.prism(tray, 2.6, 13.0, N, bevel=1.0, under=1.6, trim=AU, tw=1.6)
        dt = m.dist(tray)
        m.cut(dt > 2.4, 12, "gunmetal2")
        m.ink((dt > 2.4) & (dt < 3.3) & (np.mod(np.floor((m.x2 + m.a2) / 1.7), 3) == 0), "teal_glow")
        m.chevrons((dt > 3.3) & (m.a2 > 29.8), w=2.0)
        for q in (-3.6, 3.6):
            m.fill((np.abs(m.X - x - q) < 0.9) & (np.abs(m.AY - 26) < 6) & (m.Z > 6) & (m.Z < 8.8), "steel")
        drone(m, x, 26, 8.6, 14.0)
        # grab arm reaching over the drone
        m.tube((x - 7, 19, 13.6), (x - 7, 19, 17.4), 1.8, "gunmetal")
        m.tube((x - 7, 19, 17), (x - 5.4, 26, 16.4), 1.0, "steel")
        m.tube((x - 5.6, 26, 17), (x - 5.6, 26, 13), 0.7, "bare_metal")
        ports(m, 5.2, 4, x - 9, x + 9, (N, N2), 30, "teal_glow", 2)
    # keel, then stepped decks
    m.loft([(-55, 12, 1.4, 8, 16), (-44, 15, 0.6, 8, 17), (20, 15.4, 0.6, 8, 17), (40, 11, 1.4, 8, 15), (53, 5, 3, 8, 12), (61, 1.0, 6, 8.4, 9.8)], N2, top=3.2, bot=2.4)
    ports(m, 8.0, 5, -50, 48, (N2,), 6)
    main = [(58, 0), (52, 4.4), (38, 10.6), (22, 14.6), (-44, 14.6), (-51, 11), (-51, 0)]
    tiers(m, [(main, 12, 19.0), ([(41, 0), (36, 6.2), (24, 11.0), (-14, 11.0), (-20, 8), (-20, 0)], 18, 23.4)], N, AU)
    ports(m, 15.4, 6, -46, 40, (N,), 6, on=3)
    ports(m, 20.6, 4, -14, 34, (N,), 4)
    # bow: gold ram and layered chevrons of plate
    for x in (50, 45, 40):
        m.ink((np.abs(m.x2 + m.a2 * 0.9 - x) < 0.6) & (m.a2 < 9), AU, only=(N,))
    m.fill((m.X > 54) & (m.AY < 3.4 - (m.X - 54) * 0.4) & (m.Z > 7.4) & (m.Z < 13.6), AU, only_solid=True)
    m.sheet(m.rect(28, 35, 1.6, 6.4), "orange", 1)
    # citadel and bridge
    tiers(m, [([(23, 0), (20, 7.4), (14, 9.6), (-7, 9.6), (-11, 7), (-11, 0)], 23, 27.0)], N, AU)
    bridge(m, [(18, 0), (17, 4.4), (12, 7.4), (0, 7.4), (-3, 5.6), (-3, 0)], 27, N2, 4.4, 1.6, trim=AU)
    m.anchor("seat", 0, 0)
    m.tube((-7, 0, 26), (-7, 0, 36.4), 0.9, "steel2", yside=False)
    m.fill((np.abs(m.X + 7) < 0.8) & (m.AY < 5.4) & (np.abs(m.Z - 33.4) < 0.7), "steel")
    m.fill((np.abs(m.X + 7) < 1.0) & (np.abs(m.AY - 5) < 0.9) & (np.abs(m.Z - 34) < 1.0), "teal_glow")
    # launch lane aft, lit, one drone away
    lane = m.rect(-50.4, -21.5, -1, 4.6)
    m.cut(lane, 7, "gunmetal2")
    m.ink(lane & (m.a2 > 3.6), "teal_glow")
    m.ink(lane & (m.a2 < 0.6) & (np.mod(np.floor(m.x2 / 1.6), 2) == 0), "hazard")
    drone(m, -31, 0, 16.0, 9.0)
    m.pad(-29.5, 9.6, 5.6, 21.6, N2, AU)
    m.vent(-49, -38, 6.6, 11.8, slat="steel2", step=1.13)
    # guns and lasers
    m.barrel(36, 48, 16.4, 10.6, 1.5, mat="gunmetal", sleeve=AU2, hot="laser")
    m.barrel(24, 40.4, 0, 25.0, 1.1, mat="gunmetal", sleeve=AU2, hot="laser")
    # engines
    m.prism([(-46, 0), (-46, 13.4), (-52, 14.6), (-57, 12), (-57, 0)], 1.4, 18.4, N, bevel=1.4, under=1.4, trim=AU, tw=1.0)
    m.bell(-62, 6.4, 6.2, 5.0, 6.0, band=AU2)
    m.bell(-62, 6.4, 14.6, 3.4, 6.0, band=AU2)
    m.bell(-52, 18.8, 8.6, 4.2, 6.0, band=AU2)
    m.anchor("door", -2, 14.5)
    m.anchor("tractor", 8, 0)
    m.nav(39, 17.2, -56.2)
    m.edges({N: "blue2", N2: N}, 1.6)
    cargo(m, [(-48, 24), (-2, 36), (44, 24)])
    return m


def harrow():
    """Assault dropship: a shark-nosed grey hull with its hold cut open at
    the stern, long gun pods and drive pods hung off gold-edged shoulders."""
    m = Hull(102, 66, 34, 0.475)
    # shoulders carrying the pods
    m.prism([(20, 8), (15, 20), (8, 26), (-26, 26), (-32, 20), (-32, 8)], 8, 14, N, bevel=1.4, under=1.5, trim=AU, tw=1.0)
    m.vent(-8, 6, 13.6, 17.0, slat="steel2", step=0.95)
    m.sheet(m.rect(9, 14, 14.6, 18.4), "orange", 1)
    # drive pods: slab-sided, louvred
    pod = [(4, 17), (4, 24.4), (0, 27.4), (-40, 27.4), (-45, 24.6), (-45, 17)]
    m.prism(pod, 3, 19.4, G2, bevel=1.8, under=2.0, trim=P, tw=0.8)
    m.prism([(-2, 18.6), (-2, 25.6), (-36, 25.6), (-39, 23.6), (-39, 18.6)], 18, 21.4, G, bevel=1.2, trim=P, tw=0.7)
    m.vent(-34, -10, 20, 24.2, slat="gunmetal2", gap="engine_dim", step=0.95)
    m.ink(m.rect(-8, -4, 18.8, 25.4), R)
    m.chevrons(m.rect(-44, -41, 18, 25), a=R, b=G2, w=1.6, fwd=-1)
    m.bell(-50, 22.2, 7.4, 4.6, 6.0, band=R2)
    m.bell(-50, 22.2, 15.4, 4.0, 6.0, band=R2)
    # gun pods out wide, barrels reaching past the nose
    gp = [(20, 24.5), (17, 31), (11, 32.6), (-10, 32.6), (-15, 30), (-15, 24.5)]
    m.prism(gp, 5, 14.4, G, bevel=1.5, under=1.6, trim=P, tw=0.8)
    m.prism([(8, 26.6), (8, 30.8), (-8, 30.8), (-10, 29), (-10, 26.6)], 13, 16.2, R, bevel=0.9, trim=R2, tw=0.6)
    m.barrel(12, 41, 28.6, 9.6, 1.9, hot="lamp_red_dim")
    m.tube((13, 28.6, 5.8), (25, 28.6, 5.8), 1.1, "gunmetal2")
    # body: iron keel, layered armour, shark nose
    m.loft([(-47, 11.4, 1.4, 6, 10), (-20, 13, 0.6, 6, 12), (20, 12.4, 0.8, 6, 12), (36, 8.6, 1.8, 6, 10.6), (47, 3.4, 3.6, 6, 8)], G2, top=3.0, bot=2.6)
    body = [(47, 0), (45.4, 2.4), (36, 7.6), (24, 11.6), (-30, 11.6), (-33, 9.6), (-33, 0)]
    m.prism(body, 8, 17.4, G, bevel=2.2, trim=P, tw=0.8)
    m.prism([(30, 0), (28, 6.6), (22, 9.4), (-26, 9.4), (-29, 7.4), (-29, 0)], 16, 22.4, G, bevel=1.6, trim=P, tw=0.8)
    m.paint((np.abs(m.Z - 13.2) < 0.4) & (m.AY > 9) & (np.mod(np.floor(m.X / 1.4), 5) < 2) & (m.X > -28) & (m.X < 20), "window", only=(G, G2))
    # overlapping cheek plates, red war paint on the snout
    for x in (18, 6, -6, -18):
        m.sheet(m.dist([(x + 5.2, 9.6), (x + 4, 11.4), (x - 4.6, 11.4), (x - 5.4, 9.6)]), P, 1, trim=G2, tw=0.5)
    m.sheet(m.dist([(46, 0), (44.6, 2.0), (38, 5.6), (34.6, 6.0), (36.6, 0)]), R, 1, trim=R2, tw=0.7)
    for q in range(4):          # teeth painted along the snout
        m.paint((np.abs(m.X - 43.4 + q * 2.4) < (m.Z - 8.2) * 0.42) & (m.Z > 8.2) & (m.Z < 11.2) & (m.AY > 1), "stencil", only=(G, G2, P))
    m.canopy([(24, 6.0, 17, 22, 26.4), (30, 7.0, 14, 19, 26.0), (36.4, 5.6, 12, 15.6, 21.4), (41.4, 2.4, 11, 13.4, 15.6)], P, bows=(28.4, 34.4), rim=0.9)
    m.sheet(m.rect(24.2, 27.4, 0, 3.4), N, 1)
    m.anchor("seat", 35, 0)
    # roof: turret pad, skull, gold-edged command box
    m.pad(-12, 0, 6.4, 24.2, G2, R)
    m.decal(SKULL, 2.4, 0, "stencil", px=0.95, dark="war_gun2")
    m.prism([(20, 1.4), (20, 6.4), (12, 6.4), (11, 5.4), (11, 1.4)], 22, 24.4, N, bevel=0.7, trim=AU, tw=0.7)
    # troop bay: open to the sky aft, seats down both sides, ramp out the back
    bay = m.rect(-46.6, -30, -1, 8.4)
    m.fill((m.rect(-46.6, -30, -1, 11.6))[:, :, None] & (m.Z > 2) & (m.Z < 17), G, only_empty=True)
    m.fill(bay[:, :, None] & (m.Z > 4.4), "empty")
    m.ink(bay, "gunmetal2")
    m.ink(bay & (np.mod(np.floor(m.x2 / 1.0), 3) == 0), "gunmetal")
    m.fill((m.rect(-44, -31, 6.0, 8.4))[:, :, None] & (m.Z > 4) & (m.Z < 7.4), "war_red2")
    m.fill((m.rect(-44, -31, 6.0, 8.4) & (np.mod(np.floor(m.x2 / 0.95), 3) == 0))[:, :, None] & (m.Z > 4) & (m.Z < 8.4), "steel2")
    m.ink(bay & (np.abs(m.a2 - 5.0) < 0.5), "teal_glow")
    m.chevrons(m.rect(-46.6, -30, 8.6, 11.6), w=1.9)
    ramp = m.rect(-50.8, -46.4, -1, 8.6)
    m.fill(ramp[:, :, None] & (m.Z > 0.4) & (m.Z < (1.4 + np.clip(m.x2 + 50.8, 0, 5) * 0.72)[:, :, None]), "steel2")
    m.ink(ramp & (np.mod(np.floor(m.x2 / 0.95), 2) == 0), "gunmetal")
    m.ink(ramp & (m.a2 > 7.4), "hazard")
    for x in (-34, -41):        # roll bars over the bay
        m.fill((np.abs(m.X - x) < 0.8) & (m.AY < 10.4) & (m.Z > 17.6) & (m.Z < 19.4), P)
        m.fill((np.abs(m.X - x) < 0.8) & (np.abs(m.AY - 9.6) < 0.8) & (m.Z > 15) & (m.Z < 19.4), P)
    m.barrel(36, 49.4, 0, 4.4, 1.0, hot="laser")
    m.anchor("door", -49, 0)
    m.anchor("tractor", 0, 0)
    m.nav(0, 31.6, -29)
    m.edges({G2: G}, 1.2)
    cargo(m, [(-38, 30), (-20, 16), (8, 24)])
    return m


def paragon():
    """Fist of the fleet: a dagger hull whose bow splits round a spinal gun,
    red-toothed armour on its shoulders and a gold-edged citadel behind."""
    m = Hull(146, 80, 42, 0.635)
    # lower hull
    low = [(66, 9), (62, 13.4), (40, 21), (16, 26.4), (-52, 27.4), (-64, 22), (-64, 0), (30, 0), (30, 4), (60, 4)]
    m.prism(low, 1, 13, G2, bevel=2.0, under=4.0)
    ports(m, 8.0, 6, -58, 56, (G2,), 14)
    # shoulder batteries: an armoured slab a side, stepped out in blades
    for k, (x0, x1, y1) in enumerate(((-2, 22, 32.4), (-27, -4, 35.4), (-54, -29, 38.4))):
        c = 5.0
        m.prism([(x1, 20), (x1 - 2, y1 - c), (x1 - 2 - c, y1), (x0 + 1, y1), (x0, y1 - 2), (x0, 20)], 5, 17.4 - k * 0.6, G, bevel=2.0, under=2.6, trim=P, tw=1.0)
        m.sheet(m.dist([(x1 - 4.6, 23), (x1 - 5.4, y1 - 4.4), (x0 + 4, y1 - 4.4), (x0 + 4, 23)]), G2, 1, trim=P, tw=0.6)
        m.ink((np.abs((m.x2 - x1) + (m.a2 - 20) * 0.9 + 6) < 0.9) & (m.a2 > 21) & (m.a2 < y1 - 1), R, only=(G, G2, P))
        ports(m, 10.4, 5, x0 + 2, x1 - 6, (G,), y1 - 5, on=2)
    m.barrel(12, 36, 29.0, 11.0, 2.0, hot="lamp_red_dim")
    m.chevrons(m.rect(-53, -49.6, 21, 36), a=R, b=G2, w=2.2, fwd=-1)
    # upper hull, split bow: two prongs with the big gun lying between
    up = [(68, 8.4), (64, 11.4), (42, 18), (18, 22), (-50, 22.4), (-58, 18), (-58, 0), (24, 0), (28, 5.4), (64, 5.4)]
    m.prism(up, 11, 19.6, G, bevel=2.4, trim=P, tw=1.0)
    d = m.dist(up)
    m.sheet(np.where((m.x2 > 45) & (d > 1.2), d - 1.2, -1.0), R, 1, trim=R2, tw=0.8)
    m.chevrons((m.x2 > 41.6) & (m.x2 < 45) & (d > 1.4), a="stencil", b=G2, w=2.0)
    for q in range(5):          # bow teeth
        m.fill((np.abs(m.X - 62 + q * 3.6) < (4.6 - m.AY) * 0.9) & (m.AY > 2.9) & (m.AY < 5.6) & (m.Z > 14) & (m.Z < 16.6), "stencil")
    m.tube((20, 0, 11), (69, 0, 11), 1.9, "gunmetal", yside=False)
    m.tube((20, 0, 11), (38, 0, 11), 3.8, "steel2", yside=False)
    for x in (39, 44, 49, 54, 59):
        m.tube((x, 0, 11), (x + 1.8, 0, 11), 3.0, "gunmetal2", yside=False)
        m.tube((x + 0.6, 0, 11), (x + 1.3, 0, 11), 3.2, "lamp_red_dim", yside=False)
    m.tube((65, 0, 11), (70, 0, 11), 2.8, "gunmetal2", yside=False)
    m.anchor("muzzle", 70, 0)
    # deck armour plates and vents along the shoulders
    for x0, x1 in ((22, 38), (4, 20), (-14, 2)):
        m.sheet(m.dist([(x1, 14.4), (x1 - 2, 16.6 if x1 > 30 else 19), (x0, 19), (x0, 14.4)]), P, 1, trim=G2, tw=0.6)
    # citadel: navy tiers in gold
    tiers(m, [([(26, 0), (20, 8), (12, 12), (-38, 12), (-44, 9), (-44, 0)], 18, 25.6), ([(12, 0), (8, 6.8), (2, 9.4), (-33, 9.4), (-37, 7), (-37, 0)], 25, 30.0)], N, AU, tw=1.2)
    ports(m, 22.4, 5, -40, 18, (N,), 6, on=3)
    ports(m, 27.6, 4, -34, 6, (N,), 4)
    m.decal(SKULL, 18.2, 0, "stencil", px=0.7, dark="corv_navy2")
    bridge(m, [(-10, 0), (-11, 5), (-15, 7.6), (-28, 7.6), (-31, 5.6), (-31, 0)], 30, N2, 5.0, 2.0, trim=AU)
    m.anchor("seat", -20, 0)
    m.tube((-26, 3.6, 36), (-26, 3.6, 41), 0.9, "steel2")
    m.fill((np.abs(m.X + 26) < 0.9) & (m.AY < 7) & (np.abs(m.Z - 39.4) < 0.8), "steel")
    m.pad(3, 0, 5.0, 32.0, N2, AU)
    # turret pads abreast of the citadel
    m.pad(-26, 17.2, 7.0, 22.4, G2, R)
    # engine block
    m.prism([(-50, 0), (-50, 23), (-56, 25.6), (-65, 24), (-65, 0)], 2, 21.4, G2, bevel=2.0, under=2.0, trim=P, tw=1.2)
    m.vent(-61, -53, 3, 20, slat="gunmetal2", gap="ember", step=1.27, axis="y")
    m.bell(-71, 7.0, 7.4, 6.4, 7.0, band=R2)
    m.bell(-71, 20.0, 9.0, 5.6, 7.0, band=R2)
    m.bell(-70, 12.6, 16.6, 3.8, 6.0, band=R2)
    m.barrel(6, 14, 24.4, 19.4, 1.1, hot="laser")
    m.anchor("door", 2, 26.5)
    m.anchor("tractor", 0, 0)
    m.nav(-40, 36.4, -64)
    m.edges({G2: G, N: "blue2"}, 1.6)
    cargo(m, [(-40, 38), (-20, 38), (10, 24)])
    return m


MODELS = {"vx_ship_forge": forge, "vx_ship_tender": tender, "vx_ship_harrow": harrow, "vx_ship_paragon": paragon}
