"""Capital player hulls in the fine style (fine_kit.py); built and exported
by fine_hulls.py. Units are old hull voxels, x forward, port +y.

  bastion        Optimus x WarTech: a star fort on a mining keel
  monarch        Corvane: a carrier, two lit flight decks and an island
  leviathan      Atlas: ribs over rows of round tanks, a castle astern
  worldbreaker   Optimus: a formation breaker behind a toothed drum
"""
import numpy as np

from fine_kit import Hull, SKULL, auger
from fine_large import bridge, ports, tiers
from fine_small import cargo, drone, drum, heap

Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
G, G2, P, LT, R, R2 = "steel2", "war_gun2", "steel", "radiator", "war_red", "war_red2"
N, N2, AU, AU2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
AG, AG2, C, C2 = "atlas_green", "atlas_green2", "atlas_cream", "atlas_cream2"


def ngon(cx, cy, r, n=8, turn=0.5):
    return [(cx + r * np.cos((k + turn) * 2 * np.pi / n), cy + r * np.sin((k + turn) * 2 * np.pi / n)) for k in range(n)]


def bastion():
    """A fortress that digs: four gun towers at the corners of an iron keep,
    curtain walls between them, two great drills under the bow."""
    m = Hull(120, 86, 34, 0.515)
    # keel
    keel = [(48, 0), (48, 13), (40, 19), (-44, 21), (-54, 17), (-54, 0)]
    m.prism(keel, 0.5, 13, I2, bevel=1.6, under=3.0)
    ports(m, 5.4, 6, -48, 40, (I2,), 14)
    # curtain walls: iron with a yellow walk along the top
    for pts in ([(40, 17), (40, 22), (-46, 25), (-46, 17)],):
        m.prism(pts, 3, 15.6, I, bevel=1.0, under=1.6, trim=Yl, tw=1.0)
    for x in (12, 2, -8, -18):          # buttresses
        m.prism([(x + 2.4, 20), (x + 1.6, 28), (x - 1.6, 28), (x - 2.4, 20)], 2, 13.4, Yl, bevel=1.6, trim=Y2, tw=0.7)
        m.fill((np.abs(m.X - x) < 0.8) & (np.abs(m.AY - 27.4) < 1.4) & (m.Z > 4) & (m.Z < 9), "steel2")
    m.chevrons(m.rect(-23, 16, 21.4, 23.6), w=2.0)
    # corner towers: octagons with a skirt, red band and a turret ring
    for cx, cy in ((29, 30), (-31, 31)):
        m.prism([(cx + 6, 16), (cx + 4, cy), (cx - 4, cy), (cx - 6, 16)], 4, 14, I2, bevel=0.8)
        skirt, tower, crown = ngon(cx, cy, 12.4), ngon(cx, cy, 11.4), ngon(cx, cy, 9.4)
        m.prism(skirt, 1.0, 10.0, Yl, bevel=2.4, under=2.4, trim=Y2, tw=0.9)
        m.prism(tower, 8, 17.0, G2, bevel=1.4, trim=P, tw=0.9)
        d = m.dist(tower)
        m.paint((np.abs(m.Z - 13.4) < 0.9) & (d < 1.4)[:, :, None] & (d > -0.4)[:, :, None], R, only=(G2,))
        ports(m, 11.4, 5, cx - 12, cx + 12, (G2,), cy - 2)
        m.prism(crown, 16, 20.0, G, bevel=1.0, trim=P, tw=0.8)
        ang = np.arctan2(m.a2 - cy, m.x2 - cx)
        rad = np.hypot(m.a2 - cy, m.x2 - cx)
        m.sheet((rad > 7.8) & (rad < 9.4) & (np.mod(np.floor(ang / 0.262 + 0.5), 2) == 0), G2, 2)      # battlements
        m.pad(cx, cy, 7.0, 20.4, G2, R)
        s = 1 if cx > 0 else -1
        m.chevrons((d < -0.2) & (m.dist(skirt) > 2.0) & ((m.x2 - cx) * s > 5), w=2.0)
    # deck: yellow walk round an iron well, ore bins forward
    deck = [(44, 0), (44, 11), (38, 16), (-44, 17), (-50, 13), (-50, 0)]
    m.prism(deck, 11, 17.6, I, bevel=1.4, trim=Yl, tw=1.8)
    for x0, x1 in ((22, 35),):
        pts = [(x1, 3.4), (x1, 13), (x0, 14), (x0, 3.4)]
        m.prism(pts, 16, 21.4, Yl, trim=Y2, tw=1.2, bevel=0.6)
        pit = m.dist(pts) > 1.6
        m.cut(pit, 7, "dark")
        for s in (1, -1):
            heap(m, pit & (m.y2 * s > 0), (x0 + x1) / 2, 8.6 * s, 6, 5, 15, 21.4, seed=4 + s)
    m.fill((m.X > 20) & (m.X < 40) & (m.AY < 1.6) & (m.Z > 16) & (m.Z < 20.6), I2)      # conveyor to the bins
    m.ink((m.x2 > 20) & (m.x2 < 40) & (m.a2 < 1.2), "ore_grey")
    m.ink((m.x2 > 20) & (m.x2 < 40) & (m.a2 < 1.2) & (np.mod(np.floor(m.x2 / 1.5), 3) == 0), "copper")
    # keep: grey citadel in two tiers with a red-roofed bridge
    keep = [(17, 0), (13, 9.4), (8, 12.6), (-24, 12.6), (-30, 9), (-30, 0)]
    m.prism(keep, 16, 24.0, G, bevel=2.0, trim=P, tw=1.0)
    ports(m, 20.4, 5, -26, 10, (G,), 6, on=3)
    m.vent(-27, -17, 3.4, 10, slat="gunmetal2", gap="ember", step=1.0, axis="y")
    m.decal(SKULL, -10.4, 0, "stencil", px=0.8, dark="war_gun2")
    bridge(m, [(14, 0), (12, 5.4), (8, 8.0), (-1, 8.0), (-3, 6), (-3, 0)], 24, G2, 4.4, 1.8, trim=R)
    m.sheet(m.rect(1, 9, 1.4, 5.0), R, 1)
    m.anchor("seat", 10, 0)
    # bow: hazard glacis, laser pair and the drills
    m.prism([(53, 0), (53, 7), (48, 15), (40, 18), (38, 0)], 2, 14.4, Yl, bevel=2.6, under=2.0, trim=Y2, tw=0.9)
    m.chevrons(m.dist([(52, 0), (52, 6), (47, 13), (42, 15), (42, 0)]) > 0.6, w=2.2)
    m.tube((44, 10.5, 6.4), (50, 10.5, 6.4), 6.2, I)
    m.tube((48, 10.5, 6.4), (49.4, 10.5, 6.4), 6.5, "hazard")
    auger(m, 50, 10.5, 6.4, 5.4, 9.4)
    m.barrel(40, 56, 3.0, 14.6, 1.4, mat=I, sleeve=Y2, brake="steel2", hot="laser")
    # landing apron aft
    ap = m.rect(-48, -33, -1, 13)
    m.ink(ap, "gunmetal")
    r = np.hypot(m.x2 + 40.5, m.y2)
    m.ink(ap & (np.abs(r - 5.4) < 0.6), "hazard")
    m.ink(ap & (np.abs(m.a2 - 1.6) < 0.5) & (np.abs(m.x2 + 40.5) < 3.0), "hazard")
    m.ink(ap & (m.a2 < 1.6) & (np.abs(m.x2 + 40.5) < 0.5), "hazard")
    for q in (-47, -34):
        m.lamp(q, 11.8, "lamp_amber", 0.5)
        m.lamp(q, -11.8, "lamp_amber", 0.5)
    # engines
    m.prism([(-46, 0), (-46, 18), (-50, 20.4), (-55, 18.4), (-55, 0)], 1, 18.4, Yl, bevel=1.6, under=2.0, trim=Y2, tw=1.0)
    m.vent(-53, -48, 3, 16, slat=I2, step=1.0, axis="y")
    m.bell(-60.5, 5.2, 6.4, 4.6, 6.0, shell=I, band=I2)
    m.bell(-60.5, 14.6, 6.4, 4.6, 6.0, shell=I, band=I2)
    m.bell(-60, 9.9, 13.8, 3.4, 6.0, shell=I, band=I2)
    m.anchor("door", -18.5, 25.5)
    m.anchor("tractor", 0, 0)
    m.nav(-46, 24, -53.6)
    m.edges({I2: I, G2: G}, 1.2)
    cargo(m, [(-15, 29), (-3, 29), (9, 29)])
    return m


def monarch():
    """A queen with ten attendants: a broad navy hull carrying two sunken
    flight decks lined in light, a gold spine and an island off to starboard."""
    m = Hull(141, 86, 41, 0.62)
    hull = [(68, 5), (62, 14), (48, 25), (28, 33), (0, 35.4), (-52, 35.4), (-62, 30), (-65, 22), (-65, 0), (68, 0)]
    m.prism(hull, 1, 9, N2, bevel=1.0, under=5.0)
    m.prism(hull, 7.6, 17.0, N, bevel=2.0, trim=AU, tw=1.4)
    ports(m, 5.6, 7, -58, 52, (N2,), 10, on=3)
    ports(m, 12.0, 5, -60, 50, (N,), 14, on=2)
    # launch tunnels through the flanks
    for x in (18, 2, -14, -30, -46):
        m.fill((np.abs(m.X - x) < 4.6) & (m.AY > 33.6) & (m.Z > 8.4) & (m.Z < 14.4), "dark", only_solid=True)
        m.paint((np.abs(m.X - x) < 4.6) & (m.AY > 32) & (np.abs(m.Z - 14.8) < 0.6), "teal_glow", only=(N,))
    # flight decks: outer and inner lane either side of the spine
    lane = [(52, 12.6), (44, 19.6), (26, 27.6), (0, 30.4), (-58, 30.4), (-58, 12.6)]
    d = m.dist(lane)
    m.cut(d > 0, 5, "gunmetal")
    m.sheet((d > 0) & (np.mod(np.floor(m.x2 / 1.24), 6) == 0), "gunmetal2", 1)
    m.ink((d > 0) & (d < 1.0), "teal_glow")
    m.sheet((d > 0) & (np.abs(m.a2 - 21.4) < 1.3), N, 4, trim=None)
    m.ink((d > 0) & (np.abs(m.a2 - 21.4) < 0.6), AU)
    for y in (17.0, 26.0):
        m.ink((d > 1.4) & (np.abs(m.a2 - y) < 0.5) & (np.mod(np.floor(m.x2 / 1.6), 3) < 2), "hazard")
    m.chevrons((d > 1.4) & (m.x2 < -52), w=2.2, fwd=1)
    for x, y in ((30, 16.8), (12, 16.8), (-6, 16.8), (-24, 16.8), (-42, 16.8)):
        drone(m, x, y, 13.6, 11.0)
    for x, y in ((14, 26), (-14, 26), (-32, 26)):
        drone(m, x, y, 13.6, 9.0)
    # spine: stepped gold-edged deckhouse with lifts and turret rings
    tiers(m, [([(66, 0), (58, 5.4), (46, 10), (-54, 10), (-60, 7), (-60, 0)], 15, 21.6),
              ([(44, 0), (38, 6.0), (28, 7.4), (-44, 7.4), (-48, 5), (-48, 0)], 21, 25.4)], N, AU, tw=1.2)
    ports(m, 18.6, 4, -50, 46, (N,), 5)
    for x in (30, 14, -2, -18):
        r = m.rect(x - 5.4, x + 5.4, -1, 5.0)
        m.cut(r, 1, "gunmetal")
        m.ink(r & ((np.abs(m.x2 - x) > 4.4) | (m.a2 > 4.0)), AU2)
        m.ink(r & (np.abs(m.a2) < 0.5) & (np.abs(m.x2 - x) < 3), "teal_glow")
        m.lamp(x + 4.6, 5.8, "lamp_amber", 0.5)
        m.lamp(x + 4.6, -5.8, "lamp_amber", 0.5)
    m.vent(-44, -30, 1.4, 6.0, slat="steel2", step=1.24)
    for x in (58, 53, 48):
        m.ink((np.abs(m.x2 + m.a2 * 0.8 - x) < 0.8) & (m.a2 < 9), AU, only=(N,))
    m.sheet(m.rect(34, 42, 1.0, 4.6), "orange", 1)
    # bow crown: gold ram with swept tusks
    m.loft([(56, 7.6, 4, 9, 14.4), (64, 4.6, 5, 9, 13), (70, 0.8, 8, 9.4, 10.8)], AU, top=2.6, bot=2.6)
    m.paint((m.X > 60) & (np.mod(np.floor(m.X / 1.3), 3) == 0), AU2, only=(AU,))
    m.prism([(66, 9), (60, 14.6), (49, 24.4), (45, 24), (54, 14.6), (60, 8)], 13, 19.6, AU, bevel=1.4, trim=AU2, tw=0.7)
    # turret sponsons, two a side, standing out over the outer lane
    for x, y in ((31, 25.4), (-49, 25.6)):
        m.prism(ngon(x, y, 9.0), 8, 20.0, N, bevel=1.2, trim=AU, tw=1.0)
        m.pad(x, y, 7.0, 21.0, N2, AU)
    # the island, starboard: stepped decks, raked bridge, mast
    isl = lambda pts: m.dist(pts, both=False)                                     # noqa: E731
    base = [(16, -31), (16, -39), (11, -41.6), (-16, -41.6), (-20, -39), (-20, -31)]
    m.prism(base, 6, 24.0, N, bevel=1.4, under=2.0, trim=AU, tw=1.0, both=False)
    mid = [(12, -32), (12, -38), (8, -40.4), (-10, -40.4), (-13, -38), (-13, -32)]
    m.prism(mid, 23, 29.0, N, bevel=1.0, trim=AU, tw=0.9, both=False)
    top = [(10, -32.6), (10, -37.4), (7, -39.6), (-3, -39.6), (-5, -38), (-5, -32.6)]
    m.prism(top, 28.6, 33.6, N2, bevel=0.5, both=False)
    for pts, z0, z1, k in ((base, 13, 15, 5), (base, 18.4, 20.4, 4), (mid, 25.6, 27.2, 4)):
        e = isl(pts)
        m.paint((m.Z > z0) & (m.Z < z1 - 0.7) & ((e < 0.9) & (e > -0.3))[:, :, None] & (np.mod(np.floor((m.X + m.Y) / 1.24), k) < 2), "window", only=(N,))
    e = isl(top)
    m.paint((m.Z > 30) & (m.Z < 32.6) & ((e < 0.9) & (e > -0.3))[:, :, None], "glass", only=(N2,))
    m.paint((m.Z > 30.4) & (m.Z < 32.0) & ((e < 0.9) & (e > -0.3))[:, :, None] & (np.mod(np.floor((m.X + m.Y) / 1.24), 4) != 0), "window", only=("glass",))
    m.prism([(11, -32), (11, -38), (7.4, -40.4), (-4, -40.4), (-6, -38.4), (-6, -32)], 33.4, 35.4, N, bevel=0.8, trim=AU, tw=0.9, both=False)
    m.tube((-9, -36, 28), (-9, -36, 39.4), 1.0, "steel2", yside=False)
    for z, w in ((37.0, 3.4), (33.0, 2.6)):
        m.fill((np.abs(m.X + 9) < 0.9) & (np.abs(m.Y + 36) < w) & (np.abs(m.Z - z) < 0.6), "steel")
    m.anchor("seat", 6, -35)
    # guns in the bow, engines
    m.barrel(56, 68, 8.4, 11.0, 1.4, sleeve=AU2, hot="laser")
    m.anchor("muzzle", 50, 0)
    m.prism([(-56, 0), (-56, 29), (-61, 31), (-66.5, 28), (-66.5, 0)], 2, 19.4, N, bevel=1.8, under=2.2, trim=AU, tw=1.4)
    m.vent(-64, -58.4, 3, 26, slat="steel2", step=1.24, axis="y")
    m.bell(-71, 0, 9.0, 5.6, 6.0, band=AU2)
    m.bell(-71, 12.4, 8.6, 5.4, 6.0, band=AU2)
    m.bell(-70.6, 23.4, 8.6, 4.4, 6.0, band=AU2)
    m.bell(-70, 6.2, 15.6, 3.0, 5.0, band=AU2, key=False)
    m.anchor("engine", -70, 0)
    m.anchor("door", -38, 34.5)
    m.anchor("tractor", 0, 0)
    m.nav(24, 32.0, -63.4)
    m.edges({N: "blue2", N2: N}, 1.86)
    cargo(m, [(-50, 38), (-10, 40), (30, 38)])
    return m


def leviathan():
    """A rib cage full of cargo: six rows of round tanks under great steel
    ribs, a hammer head with docking jaws, a crane on rails and a castle
    astern where the crew lives."""
    m = Hull(156, 74, 41, 0.64)
    # keel and hold floor
    m.loft([(-70, 24, 1.4, 6, 11), (-56, 32, 0.8, 6, 11), (46, 33, 0.8, 6, 11), (58, 27, 1.4, 6, 11), (68, 17, 2.2, 6, 10)], "gunmetal2", top=4.0, bot=2.4)
    m.paint((np.abs(m.Z - 5.0) < 0.5) & (np.mod(np.floor(m.X / 1.92), 6) == 0) & (np.abs(m.X) < 60), "lamp_amber", only=("gunmetal2",))
    # tanks: outer, middle, inner rows, mixed liveries
    coats = ((C, C2, AG), (AG, AG2, C), ("steel", "steel2", AG), (C, C2, "orange"), (AG, AG2, "hazard"), ("rusty", "rust2", "steel2"))
    X = ((29, 47), (9.4, 27.4), (-10.2, 7.8), (-29.8, -11.8))
    k = 0
    for c, (x0, x1) in enumerate(X):
        for r, (y, w, z0, zm, z1) in enumerate(((28.4, 6.6, 6, 13, 21), (15.4, 6.4, 7, 16, 26.4))):
            a = coats[(c * 2 + r * 3 + c * r) % len(coats)]
            drum(m, x0, x1, w, z0, zm, z1, *a, yc=y)
            xm = (x0 + x1) / 2
            rad = np.hypot(m.x2 - xm, m.a2 - y)
            m.sheet(np.where(rad < 2.6, 2.6 - rad, -1.0), "steel2", 1, trim="steel", tw=0.8)
            k += 1
    # keel beam and crane rails down the middle, a lit walkway between
    m.prism([(50, 0), (50, 8), (-33, 8), (-33, 0)], 8, 24.0, AG, bevel=1.0, trim=AG2, tw=0.8)
    m.ink(m.rect(-32, 49, 5.4, 6.8), "steel")
    m.ink(m.rect(-32, 49, -1, 2.6), "gunmetal")
    m.ink(m.rect(-32, 49, -1, 2.6) & (np.mod(np.floor(m.x2 / 1.3), 3) == 0), "gunmetal2")
    ports(m, 18.0, 5, -30, 48, (AG,), 7)
    # ribs over the lot
    for x in (48.4, 28.2, 8.6, -11.0, -30.8):
        w, z = (34.6, 30.0) if abs(x) < 40 else (33.4, 28.4)
        e = (m.AY / w) ** 2.7 + (np.maximum(m.Z - 6, 0) / (z - 6)) ** 2.7
        m.fill((np.abs(m.X - x) < 1.7) & (e < 1.0) & (e > 0.80) & (m.Z > 2.4), "steel2")
        m.fill((np.abs(m.X - x) < 0.8) & (e < 1.05) & (e > 0.86) & (m.Z > 3), C)
        m.chevrons((np.abs(m.x2 - x) < 1.7) & (np.abs(m.a2 - 21.8) < 2.4), w=1.9)
        for s in (1, -1):
            m.lamp(x, 12 * s, "lamp_amber", 0.6)
    # travelling crane between ribs, holding a tank lid
    cx = 18.4
    m.prism([(cx + 3.4, 0), (cx + 3.4, 26), (cx - 3.4, 26), (cx - 3.4, 0)], 30.0, 32.4, Yl, bevel=0.6, trim=Y2, tw=0.9)
    m.cut(m.rect(cx - 1.4, cx + 1.4, 2, 24), 9, None)
    for y in (6.0, 25.0):
        m.fill((np.abs(m.X - cx) < 2.6) & (np.abs(m.AY - y) < 1.2) & (m.Z > 20) & (m.Z < 32), "steel2", only_empty=True)
    m.prism([(cx + 4.6, 8), (cx + 4.6, 17), (cx - 4.6, 17), (cx - 4.6, 8)], 31, 35.0, I, bevel=0.8, trim=Yl, tw=0.9, both=False)
    m.lamp(cx, 12, "lamp_red", 0.8)
    # head: a domed cab between two docking jaws
    m.loft([(48, 20, 2, 11, 22), (56, 22, 1.6, 11, 24), (64, 19, 1.8, 10, 21), (71, 11, 3, 9, 15.6), (74.6, 4, 5, 9, 11.6)], AG, top=2.6, bot=2.6)
    m.paint((m.X > 50) & (m.Z > 1) & (m.Z < 6.0) & (np.mod(np.floor((m.X + m.Z) / 2), 2) == 0), "hazard", only=(AG,))
    m.paint((m.X > 50) & (m.Z > 1) & (m.Z < 6.0), "hazard_k", only=(AG,))
    m.sheet(m.dist([(69, 0), (68, 7), (62, 14.6), (54, 16.4), (54, 9), (61, 6), (62, 0)]), C, 1, trim=C2, tw=0.9)
    ports(m, 13.4, 4, 50, 72, (AG,), 4, on=2)
    rr = np.hypot(m.x2 - 55.6, m.y2)
    m.sheet(np.where(rr < 5.4, 5.4 - rr, -1.0), "steel2", 2, trim=C, tw=0.9)         # bow docking port
    m.ink(rr < 2.4, "dark")
    m.ink((rr > 2.4) & (rr < 3.2), "teal_glow")
    jaw = [(50, 19), (52, 29), (60, 33.4), (69, 30), (74.6, 23), (74.6, 17.6), (70, 18.4), (66, 24), (59, 25.4), (57, 19)]
    m.prism(jaw, 3, 13.4, "steel2", bevel=1.4, under=1.4)
    m.prism([(53, 21), (55, 29), (60.4, 31.6), (68, 28.4), (71, 24.4), (67.6, 25.6), (59, 27.4), (57, 21)], 12, 16.0, AG, bevel=1.0, trim=C, tw=0.8)
    for x, y in ((73, 18.6), (70, 20.4), (67, 24.6)):
        m.fill((np.abs(m.X - x) < 0.9) & (np.abs(m.AY - y) < 0.9) & (m.Z > 6) & (m.Z < 10), "lamp_amber", only_solid=True)
    m.tube((55, 26, 12), (55, 26, 18.0), 3.6, "steel2")
    m.tube((55, 26, 17), (55, 26, 19.0), 2.0, "hazard")
    m.barrel(58, 68, 16.4, 8.6, 1.2, hot="laser")
    # stern castle: rounded green tiers with cream bands, bridge on top
    m.loft([(-70, 27, 2, 10, 22), (-62, 31, 1.4, 10, 24), (-44, 31.6, 1.4, 10, 24), (-34, 28, 2, 10, 22)], AG, top=3.4, bot=2.6)
    m.sheet(np.where((np.abs(m.x2 + 37.4) < 2.2) & (m.a2 < 27), 1.0, -1.0), C, 1)
    ports(m, 13.0, 5, -66, -36, (AG,), 14, on=3)
    ports(m, 18.0, 4, -64, -38, (AG,), 14)
    m.prism([(-37, 0), (-37, 9), (-41, 12.4), (-58, 12.4), (-62, 9.6), (-62, 0)], 22, 29.0, C, bevel=1.6, trim=C2, tw=1.0)
    ports(m, 25.6, 4, -60, -39, (C,), 5, on=2)
    bridge(m, [(-38.4, 0), (-39, 6.4), (-43, 9.0), (-51, 9.0), (-54, 7), (-54, 0)], 29, AG, 4.8, 2.0, trim=C)
    m.anchor("seat", -44, 0)
    m.decal(["..###..", ".#####.", "##...##", "##...##", "##...##", ".#####.", "..###.."], -47.6, 0, "stencil", px=0.64)
    for x, y in ((-57.4, 7.6),):
        m.tube((x, y, 26), (x, y, 34.4), 1.9, "steel2")
        m.tube((x, y, 31.4), (x, y, 32.8), 2.3, "orange")
        m.fill((np.hypot(m.X - x, m.AY - y) < 1.2) & (m.Z > 33), "empty")
    m.tube((-56, 0, 30), (-56, 0, 39), 0.8, "steel2", yside=False)
    m.fill((np.abs(m.X + 56) < 0.8) & (m.AY < 5) & (np.abs(m.Z - 37) < 0.7), "steel")
    # point defence: pads on the castle's shoulders and on the first tank row
    m.pad(-46, 21.6, 5.0, 25.4, AG2, C)
    m.pad(38, 15.4, 5.0, 28.0, AG2, C)
    # engines
    m.prism([(-62, 0), (-62, 24), (-67, 26), (-72, 23), (-72, 0)], 2, 19.0, AG2, bevel=1.8, under=2.0, trim=C, tw=1.2)
    m.vent(-70, -64, 3, 20, slat="steel2", step=1.28, axis="y")
    m.bell(-77.6, 0, 9.6, 6.2, 7.0, band=AG)
    m.bell(-77.6, 12.4, 9.0, 5.6, 7.0, band=AG)
    m.bell(-77, 21.6, 8.0, 3.8, 6.0, band=AG)
    m.anchor("door", -34, 24.5)
    m.anchor("tractor", 10, 0)
    m.nav(-52, 31.0, -70)
    m.edges({"gunmetal2": "gunmetal"}, 1.3)
    cargo(m, [(-27, 12), (10, 12), (46, 12)])
    return m


def worldbreaker():
    """Eats moons: a drum of teeth the width of the ship on two huge arms,
    a belt from its maw to a lake of molten metal, smelter stacks and nine
    bells to push it all."""
    m = Hull(151, 98, 44, 0.655)
    # iron hull
    base = [(44, 0), (44, 18), (34, 27), (-52, 33), (-66, 28), (-66, 0)]
    m.prism(base, 0, 15, I2, bevel=2.0, under=4.0)
    ports(m, 6.0, 6, -60, 36, (I2,), 18)
    # arms: jointed, plated, with the rams that swing them
    arm = [(-6, 27), (-10, 38), (2, 45), (40, 47.4), (62, 47.4), (66, 44), (66, 39), (40, 37), (22, 34), (14, 25)]
    m.prism(arm, 3, 14, I2, bevel=1.8, under=2.4)
    for pts in ([(38, 38.4), (38, 46.4), (20, 45.4), (4, 43), (6, 34), (20, 35)], [(62, 40), (62, 46.4), (41, 46.4), (41, 38.4)]):
        m.prism(pts, 12, 18.0, Yl, bevel=1.8, trim=Y2, tw=1.1)
    m.chevrons(m.rect(56, 61, 40.6, 46), w=2.4)
    m.tube((2, 36, 10), (2, 36, 20.4), 7.4, I)
    m.tube((2, 36, 19), (2, 36, 21.4), 5.4, "steel")
    m.tube((2, 36, 19), (2, 36, 22.4), 2.6, "hazard")
    for y0, y1, z in ((21, 34, 17.4), (17, 30.6, 21.0)):
        m.tube((8, y0, z), (30, (y0 + y1) / 2 + 3, z), 2.4, I)
        m.tube((28, (y0 + y1) / 2 + 2.6, z), (50, y1 + 6.6, z - 3), 1.4, "bare_metal")
    # the drum: axle, spiral rows of teeth, end bosses
    dx, dz = 61.0, 13.5
    rad = np.hypot(m.X - dx, m.Z - dz)
    ang = np.arctan2(m.Z - dz, m.X - dx)
    on = m.AY < 38.6
    m.fill(on & (rad < 8.2), I2)
    m.fill(on & (rad < 8.8) & (np.mod(np.floor(m.AY / 1.31), 5) == 0), I)
    phase = np.mod(ang / (2 * np.pi) * 6 + m.AY / 19.0, 1.0)
    m.fill(on & (rad < 9.6) & (phase < 0.5), Yl)
    pick = np.mod(m.AY + 1.31, 7.86) < 3.95
    m.fill(on & (rad < 12.4) & (phase < 0.27) & pick, "steel")
    m.fill(on & (rad < 13.0) & (rad > 10.8) & (phase < 0.18) & pick, "bare_metal")
    m.fill((m.AY > 38) & (m.AY < 40.2) & (rad < 8.4), "hazard")
    m.fill((m.AY > 39) & (m.AY < 48) & (rad < 6.2), I)
    m.fill((m.AY > 46) & (m.AY < 48.2) & (rad < 3.4), "steel")
    # maw: funnel and glowing throat behind the drum
    m.prism([(50, 0), (50, 30), (44, 32), (30, 20), (30, 0)], 1, 10, I2, bevel=1.2, under=1.6)
    m.prism([(48.6, 14), (48.6, 31), (45, 31.6), (31, 19.4), (31, 13)], 9, 13.6, Yl, bevel=1.4, trim=Y2, tw=0.9)
    m.chevrons(m.rect(45.2, 48.6, 14, 30), w=2.2)
    m.fill((m.X > 28) & (m.AY < 11) & (m.X < 48) & (m.Z > 5) & (m.Z < 9.9), "ember")
    m.ink(m.rect(30, 49, -1, 11) & (np.mod(np.floor((m.x2 + m.a2 * 0.6) / 1.4), 3) == 0), "gunmetal2")
    m.ink(m.rect(30, 49, -1, 11) & (np.mod(np.floor((m.x2 + m.a2 * 0.6) / 1.4), 3) == 1), "furnace")
    # upper hull and side slabs
    up = [(34, 0), (34, 11), (26, 21), (-50, 26), (-58, 21), (-58, 0)]
    m.prism(up, 12, 20.4, I, bevel=1.6, trim=Yl, tw=2.0)
    for x0, x1 in ((-20, -3), (-39, -22), (-56, -41)):
        m.prism([(x1, 24), (x1, 34), (x1 - 3, 37), (x0 + 3, 37), (x0, 34), (x0, 24)], 4, 15.4, Yl, bevel=2.0, under=2.4, trim=Y2, tw=1.0)
        xm = (x0 + x1) / 2          # an ore silo standing on each slab
        m.tube((xm, 30, 12), (xm, 30, 22.0), 5.2, I)
        m.tube((xm, 30, 21), (xm, 30, 24.4), 5.4, Yl, r2=2.6)
        m.tube((xm, 30, 17), (xm, 30, 18.4), 5.5, "hazard")
        m.tube((xm, 30, 24), (xm, 30, 25.4), 1.6, "steel")
    # crucible: a lake of metal in an iron ring, fed by a chute from the maw
    cr = ngon(-2, 0, 14.4, 12)
    m.prism(cr, 18, 25.4, I2, bevel=1.4, trim="hazard", tw=1.4)
    dc = m.dist(cr)
    rng = np.random.default_rng(11)
    crust = rng.random((m.sx // 4 + 2, m.sy // 4 + 2)).repeat(4, 0).repeat(4, 1)[:m.sx, :m.sy]
    crust = (crust + np.roll(crust, 2, 0) + np.roll(crust, 2, 1)) / 3
    m.cut(dc > 2.4, 4, "ember")
    m.ink((dc > 2.4) & (crust > 0.38), "furnace")
    m.ink((dc > 2.4) & (crust > 0.62), "molten")
    m.ink((dc > 2.4) & (crust < 0.26), "fire_dark")
    m.ink((dc > 0) & (dc < 1.4) & (np.mod(np.floor(np.arctan2(m.y2, m.x2 + 2) / 0.196), 2) == 0), "hazard_k")
    m.prism([(28, 0), (28, 4.4), (8, 4.4), (8, 0)], 19, 26.4, I, bevel=0.8, trim=Yl, tw=1.0)
    m.cut(m.rect(8, 27, -1, 2.8), 3, "ember")
    m.ink(m.rect(8, 27, -1, 2.8) & (crust > 0.45), "furnace")
    # gantry over the lake with its ladle
    for x in (-10.4, 6.4):
        m.fill((np.abs(m.X - x) < 1.3) & (np.abs(m.AY - 17) < 1.4) & (m.Z > 18) & (m.Z < 33), I)
    m.fill((np.abs(m.X + 2) < 10) & (np.abs(m.AY - 17) < 1.6) & (m.Z > 32) & (m.Z < 35), Yl)
    m.fill((np.abs(m.X + 6) < 1.8) & (m.AY < 18) & (m.Z > 33) & (m.Z < 36), Yl)
    m.chevrons((np.abs(m.x2 + 6) < 1.8) & (m.a2 < 18), w=2.2)
    m.prism([(-2, -7), (-2, -1), (-10, -1), (-10, -7)], 34, 39.0, I, bevel=0.9, trim=Yl, tw=0.9, both=False)
    # bridge: a yellow brow over the maw
    m.prism([(36, 5), (35, 14), (29, 19), (20, 19), (18, 16), (18, 5)], 19, 25.4, Yl, bevel=1.6, trim=Y2, tw=1.0)
    m.prism([(33, 0), (33, 6), (30, 9), (20, 9), (18, 7), (18, 0)], 24, 29.0, Yl, bevel=1.0, trim=Y2, tw=0.9)
    bridge(m, [(32, 0), (31.4, 5.4), (28, 8), (19, 8), (17, 6.4), (17, 0)], 29, I2, 5.0, 2.2, trim=Yl)
    m.sheet(m.rect(20, 28, 1.6, 5.4), "orange", 1)
    m.anchor("seat", 19, 0)
    for y in (7.6, -7.6):
        m.mast(18.6, y, 5.6, "lamp_red")
    # turret pads, on iron drums behind the crucible
    m.pad(-26, 12.6, 9.0, 25.0, I2, "hazard")
    # smelter and stacks
    m.prism([(-37, 0), (-37, 15), (-40, 19), (-55, 19), (-58, 15), (-58, 0)], 19, 28.0, I2, bevel=1.6, trim=Yl, tw=1.2)
    ports(m, 24.0, 3, -54, -40, (I2, I), 12, "ember", 2, h=1.6)
    m.vent(-55, -40, 11.6, 16.0, slat=I, gap="furnace", step=1.31)
    for x, y in ((-43, 0), (-51.5, 5.6), (-51.5, -5.6)):
        m.tube((x, y, 26), (x, y, 40.0), 4.2, I, r2=3.4, yside=False)
        m.tube((x, y, 34), (x, y, 36.0), 4.2, Yl, yside=False)
        m.tube((x, y, 39), (x, y, 41.4), 4.0, I2, yside=False)
        q = np.hypot(m.X - x, m.Y - y)
        m.fill((q < 2.7) & (m.Z > 38.6), "empty")
        m.fill((q < 2.7) & (m.Z > 37.4) & (m.Z < 38.8), "ember")
        m.fill((q < 1.4) & (m.Z > 37.4) & (m.Z < 38.8), "furnace")
    # beam emitters on the arms
    m.barrel(46, 74, 18, 21.6, 2.4, mat=I, sleeve=Y2, brake="steel2", hot="laser")
    m.fill((m.X > 34) & (m.X < 50) & (np.abs(m.AY - 18) < 3.0) & (m.Z > 12) & (m.Z < 22), I)
    for s in (1, -1):
        m.anchor("muzzle", 74, 41 * s)
    # engines
    m.prism([(-58, 0), (-58, 30), (-63, 33), (-68.5, 30), (-68.5, 0)], 1, 24.0, I, bevel=2.0, under=2.0, trim=Yl, tw=1.6)
    m.chevrons(m.rect(-66.4, -61, 0, 28), w=2.6, fwd=-1)
    m.bell(-74.6, 0, 8.4, 6.8, 7.0, shell=I, band=I2)
    m.bell(-74.6, 14.4, 8.4, 6.8, 7.0, shell=I, band=I2)
    m.bell(-74, 26, 8.4, 4.4, 6.6, shell=I, band=I2)
    m.bell(-74, 7.2, 19.0, 4.4, 6.6, shell=I, band=I2)
    m.bell(-74, 18.6, 18.4, 3.6, 6.6, shell=I, band=I2)
    m.anchor("door", -45.5, 34.5)
    m.anchor("tractor", 0, 0)
    m.nav(-57, 34.0, -67)
    m.edges({I2: I}, 1.4)
    cargo(m, [(-50, 40), (-30, 40), (-10, 40)])
    return m


MODELS = {"vx_ship_bastion": bastion, "vx_ship_monarch": monarch, "vx_ship_leviathan": leviathan, "vx_ship_worldbreaker": worldbreaker}
