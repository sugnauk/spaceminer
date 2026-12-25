"""Two ships laid out after the films everyone knows, each built from its own
yard's parts. Angus chose both from stills (Dec 2026): thick working hulls, no
smooth empty skins, thin wings or needle noses.
Units are hull voxels, x forward, port +y.

  margrave  XL  Corvane dreadnought: a dagger in stacked decks round one long gun
  turbot    M   Tidewright smuggler: a flat round hull with two stubby prongs, the cockpit out on its side, flat containers let into the rim

Neither has parts that move, so the game carries one sheet a ship.
"""
import numpy as np

import fine_corvane as CV
import fine_tidewright as TW
from fine_large import AU, AU2, N, N2, ports
from fine_small import cargo
from fine_works import Rig

W, G, G2, P, TG = "white2", "gunmetal", "gunmetal2", "steel2", "teal_glow"
T, C, V, S = TW.T, TW.C, TW.V, TW.S


def stripes(m, q, only, step=2.2):
    """Hazard paint on the faces of a 3D mask."""
    m.paint(q, "hazard", only=only)
    m.paint(q & (np.mod(np.floor((m.AY + m.Z) / step), 2) == 0), "hazard_k", only=("hazard",))


def edge(x):
    """Half width of the Margrave at x."""
    return 13 + (62 - x) * 0.272


def margrave():
    m = Rig(166, 94, 62, 0.86)
    for y, z, r in ((0, 17, 10.5), (22, 16, 9)):
        CV.engine(m, -68, y, z, r, 24)
    CV.engine(m, -62, 39, 15, 6.4, 22)
    m.paint((m.AY > 28) & (m.g != 0), N, only=(W,))
    # keel, a dark band of machinery, the main deck
    m.prism([(72, 0), (70, 9), (58, 13), (-52, 40), (-60, 34), (-60, 0)], 2, 13, N2, bevel=1, under=5, trim=AU2, tw=1.1)
    m.prism([(70, 0), (67, 8), (56, 11.4), (-50, 39), (-56, 34), (-56, 0)], 12, 18, G2)
    band = (m.Z > 12.6) & (m.Z < 17.4) & (m.g != 0)
    m.paint(band & (np.mod(m.X, 9) < 1.2), P, only=(G2,))
    m.paint(band & (np.abs(m.Z - 15) < 0.8) & (np.mod(m.X, 9) > 3) & (np.mod(m.X, 9) < 7), "window", only=(G2,))
    m.prism([(76, 0), (74, 8), (62, 13), (-50, 43.5), (-58, 38), (-58, 0)], 17, 28, N, bevel=2.8, trim=AU, tw=1.4)
    ports(m, 20.6, 6, -46, 60, (N,), 8, on=3)
    # white bow plates and gold bars
    m.paint((m.X > 47) & (m.Z > 17) & (m.Z < 27) & (m.g != 0), W, only=(N,))
    m.ink((m.x2 > 49) & (m.a2 > 7.6), W, only=(N,))
    for x in (47, 41):
        m.ink((np.abs(m.x2 - x + (m.a2 - 8) * 0.6) < 1) & (m.a2 > 7) & (m.a2 < edge(m.x2) - 2), AU)
    # a drone bay in each flank, two drones on its floor
    e = edge(m.X)
    bay = (np.abs(m.X + 24) < 11) & (m.AY > e - 13) & (m.Z > 11) & (m.Z < 22)
    m.g[bay] = 0
    m.fill(bay & (m.AY < e - 11.6), G)
    m.fill(bay & (m.AY < e - 11) & (np.abs(m.Z - 19.6) < 0.7) & (np.abs(m.X + 24) < 9.6), TG)
    m.fill(bay & (m.Z < 12.6) & (m.AY < e - 1.6), G)
    lip = bay & (m.Z < 12.8) & (m.AY < e - 1.4) & (m.AY > e - 3.2)
    m.fill(lip, "hazard")
    m.fill(lip & (np.mod(np.floor(m.X / 2), 2) == 0), "hazard_k")
    for x in (-29.6, -18.4):
        on = (m.AY > e - 10) & (m.AY < e - 3)
        m.fill(on & (np.abs(m.X - x) < 3.4 - np.maximum(m.AY - e + 5, 0) * 0.7) & (m.Z > 12.6) & (m.Z < 16.4), W)
        m.fill(on & (np.abs(m.X - x) < 1) & (m.Z >= 16.4) & (m.Z < 17.4), AU)
    for x in (-35.4, -12.6):
        m.fill((np.abs(m.X - x) < 1.1) & (m.AY > e - 6) & (m.AY < e + 0.6) & (m.Z > 10.6) & (m.Z < 22.6), AU)
    # armour in stepped blocks down both edges, a hatch in each
    for x0, x1 in ((39, 17), (14, -10), (-13, -46)):
        y0, y1 = edge(x0) - 2.4, edge(x1) - 2.4
        m.prism([(x0, y0 - 6), (x0 - 1, y0), (x1, y1), (x1, y1 - 10), (x0 - 4, y0 - 9)], 27, 32.5, N2, bevel=1.5, trim=AU, tw=1.1)
        x = (x0 + x1) / 2
        hatch = (np.abs(m.x2 - x) < 3.4) & (np.abs(m.a2 - edge(x) + 7.4) < 2.2)
        m.ink(hatch, "orange" if x0 == 14 else P)
        if x0 != 14:
            m.ink(hatch & (np.mod(np.floor(m.x2 / 1.2), 2) == 0), G2)
    # the long gun in its open trench: coils, cradle, muzzle past the bow
    z = 20
    m.g[(m.X > -8) & (m.AY < 6.6) & (m.Z > 13)] = 0
    m.fill((m.X > -8) & (m.X < 70) & (m.AY < 6.6) & (m.Z > 11) & (m.Z < 13.6), G2)
    m.ink((m.a2 > 5) & (m.a2 < 6) & (m.x2 > -7) & (m.x2 < 66), TG)
    m.tube((-8, 0, z), (76, 0, z), 3.4, G, yside=False)
    for i, x in enumerate(range(-2, 62, 9)):
        m.fill((np.abs(m.X - x) < 1.6) & (np.hypot(m.Y, m.Z - z) < 5.4), P if i % 2 else AU)
        m.fill((np.abs(m.X - x) < 1) & (m.AY < 6.6) & (m.Z > 13) & (m.Z < 18), P)
    m.tube((70, 0, z), (80, 0, z), 4.6, AU2, yside=False)
    m.tube((74, 0, z), (75.6, 0, z), 5, P, yside=False)
    m.tube((78, 0, z), (80.8, 0, z), 3.3, G2, yside=False)
    m.tube((78, 0, z), (81.4, 0, z), 1.9, TG, yside=False)
    m.anchor("muzzle", 81, 0)
    # citadel and tower
    m.prism([(-6, 0), (-9, 8), (-18, 14), (-44, 17), (-52, 12), (-52, 0)], 26, 37, N, bevel=2, trim=AU, tw=1.3)
    ports(m, 32, 5, -48, -6, (N,), 4, on=3)
    m.prism([(-12, 0), (-15, 7), (-22, 10.4), (-41, 11), (-46, 7), (-46, 0)], 36, 41, N2, bevel=1.2, trim=AU, tw=1)
    CV.tower(m, -26, 41, 1.45)
    m.sheet(m.rect(-45, -40, -1, 5), "orange", 1)
    m.vent(-56, -53, 3, 30, axis="y")
    # the turrets you fit stand here (hull_fittings.PADS)
    for x, y in MARGRAVE_PADS:
        m.pad(x, y, 6.2, 29.2, N2, AU)
    m.barrel(48, 68, 15.4, 10, 1.7, sleeve=AU2, hot=TG)
    m.edges(CV.EDGE, 1.0)
    m.anchor("seat", -24, 0)
    m.anchor("door", -40, -36)
    m.anchor("tractor", 0, 0)
    m.nav(-46, 40, -56)
    cargo(m, [(-46, 26), (-34, 26), (-2, 14)])
    return m


MARGRAVE_PADS = ((8, 16), (-14.6, 22))
R, CX = 39.0, -4.0          # the Turbot's round: its radius and middle


def rim_box(m, deg, col, rib):
    """A flat container let into the Turbot's port rim, flush with the round."""
    t = np.radians(deg)
    x, y, r = m.X - CX, m.Y, np.hypot(m.X - CX, m.Y)
    u, v = x * np.cos(t) + y * np.sin(t), np.abs(-x * np.sin(t) + y * np.cos(t))
    slot = (u > 28) & (v < 9) & (m.Z > 7.6) & (m.Y > 0)
    m.g[slot] = 0
    m.fill(slot & (r < R - 1) & (m.Z < 9), G)
    q = (u > 29.4) & (r < R + 0.4) & (v < 8) & (m.Z > 9) & (m.Z < 18.4)
    m.fill(q, col)
    m.paint(q & (np.mod(v + 0.5, 2.8) < 0.9), rib, only=(col,))
    rims = ((u < 30.4) | (r > R - 0.8)).astype(int) + (v > 7).astype(int) + ((m.Z < 10) | (m.Z > 17.4)).astype(int)
    m.paint(q & (rims > 1), P)
    m.fill((np.abs(u - 34) < 0.9) & (v < 9) & (m.Z > 9) & (m.Z < 19.4) & ((v > 8) | (m.Z > 18.4)), G2)
    m.fill((np.abs(u - 34) < 1.4) & (v < 1.4) & (m.Z >= 18.4) & (m.Z < 20), "hazard")


def turbot():
    m = Rig(118, 96, 46, 0.7)
    H, H2, K, K2 = V, "ivory2", G2, G
    r, r2, an = np.hypot(m.X - CX, m.Y), np.hypot(m.x2 - CX, m.y2), np.arctan2(m.y2, m.x2 - CX)
    body = m.X > -33
    # shallow slopes above and below a dark band of machinery
    m.fill((r < R) & body & (m.Z < 18 + np.minimum((R - r) * 0.42, 8.4)) & (m.Z > 10 - np.minimum((R - r) * 0.36, 7)), H)
    m.paint((r < R) & (m.Z < 10), H2, only=(H,))
    band = (r < R + 1) & (m.Z > 10) & (m.Z < 17.4)
    m.fill(band & body & (r > R - 5), "empty")
    m.fill(band & body & (r < R - 1.6), K2)
    run = np.arctan2(m.Y, m.X - CX) * R
    face = band & (r < R - 1) & (r > R - 4)
    m.paint(face & (np.mod(run, 6) < 1.2), P, only=(K2,))
    m.paint(face & (np.abs(m.Z - 13.6) < 0.7) & (np.mod(run, 12) > 4) & (np.mod(run, 12) < 9), "window", only=(K2,))
    m.ink((r2 < R) & (r2 > R - 1.4) & (m.x2 > -33), C)
    # two stubby prongs of hull: flat wedges, straight sides, a chisel edge
    t = np.clip((m.x2 - 12) / 44, 0, 1)
    m.prism([(57, 8.6), (57, 11.6), (12, 37), (12, 7.4)], 7 + t * 4.4, 23 - t * 6.4, H, bevel=1, trim=C, tw=1.2)
    side = (m.X > 20) & (m.AY > 14)
    m.paint(side & (m.X < 46) & (m.Z > 11.4) & (m.Z < 15) & (np.mod(m.X, 4.4) < 2.8), K2, only=(H,))
    seam = (np.abs(m.x2 - 44) < 0.5) | (np.abs(m.x2 - 34) < 0.5) & (m.a2 > 17)
    m.ink(seam & (m.a2 > 8.4) & (m.a2 < 36), "ochre2", only=(H,))
    plate = (m.x2 > 35.4) & (m.x2 < 42.6) & (m.a2 > 10.4) & (m.a2 < 37 - (m.x2 - 12) * 0.565 - 3.4)
    m.ink(plate, H2, only=(H,))
    m.fill((m.X > 24) & (m.AY < 8) & (m.Z > -1), "empty")
    m.fill((m.X > 22) & (m.X < 27) & (m.AY < 8.6) & (m.Z > 6) & (m.Z < 21), K2)
    door = (m.X > 26) & (m.X < 28) & (m.Z > 8) & (m.Z < 18)
    m.paint(door & (m.AY < 5.6), P, only=(K2,))
    m.paint(door & (m.AY < 5.6) & (np.mod(m.Z, 2.8) < 0.9), K, only=(P,))
    m.paint(door & (m.AY > 5.8) & (m.AY < 7.4), "lamp_amber", only=(K2,))
    m.prism([(36, 0), (36, 7.8), (26, 8.4), (26, 0)], 5.4, 7.8, P)
    m.ink((np.abs(m.a2 - 6.6) < 0.7) & (m.x2 > 27.6) & (m.x2 < 36), "hazard")
    # plates in rings, a few of them from another ship
    deck = (r2 < R) & (m.x2 > -32)
    m.ink(deck & (r2 > 17) & (np.abs(np.mod(an, np.pi / 6) - np.pi / 12) * r2 < 0.5), "ochre2", only=(H,))
    m.ink(deck & (np.abs(r2 - 27) < 0.5), "ochre2", only=(H,))
    deg = np.degrees(an)
    for a0, a1, r0, r1, col in ((100, 140, 18.6, 26, H2), (-140, -100, 18.6, 26, H2), (-104, -76, 28, 36, H2), (-75, -46, 18.6, 26, T),
                                (10, 34, 18.6, 26, H2), (-34, -10, 18.6, 26, H2)):
        q = deck & (deg > a0 + 2) & (deg < a1 - 2) & (r2 > r0 + 0.8) & (r2 < r1 - 0.8)
        m.sheet(q, col, 1)
        if col == T:
            m.keep |= q
    m.prism([(24, 0), (24, 7), (16, 8.4), (8, 8.4), (8, 0)], 20, 28, H2, bevel=1.4, trim=C, tw=1)
    # gun ring in the middle: the turret you fit stands on it (hull_fittings.PADS)
    m.fill((r < 15.4) & (m.Z > 20) & (m.Z < 28.4), K2)
    m.fill((r < 16) & (r > 13.4) & (m.Z > 25) & (m.Z < 29.2), C)
    m.ink((r2 < 13.4) & (np.mod(an + np.pi / 16, np.pi / 8) < 0.12), K)
    m.fill((r < 7.2) & (m.Z > 27) & (m.Z < 29.2), K)
    m.ink((r2 < 7.2) & (r2 > 6), C)
    m.keep |= r2 < 9
    for y0, y1 in ((1.6, 7), (9, 14.4)):                                                      # louvres over the engines
        q = (m.x2 > -29) & (m.x2 < -21) & (m.a2 > y0) & (m.a2 < y1)
        m.cut(q, 2, K)
        m.ink(q & (np.mod(m.x2, 2.4) < 1.1), S)
        m.ink((m.x2 > -30) & (m.x2 < -20) & (m.a2 > y0 - 1) & (m.a2 < y1 + 1) & ~q, C)
        m.keep |= q
    # the round is cut off square at the stern: four bells in one row, let into it
    stern = np.sqrt(R * R - 29.0 ** 2)
    m.fill((r < R) & body & (m.X < -23) & (np.abs(m.Z - 14) < 7.6), H2)
    m.fill((m.X > -35) & (m.X <= -33) & (m.AY < stern) & (np.abs(m.Z - 14) < 7.6), C)
    m.fill((m.X > -36) & (m.X <= -35) & (m.AY < stern - 1.6) & (np.abs(m.Z - 14) < 6.2), K)
    for y in (6.1, 18.3):
        m.tube((-39, y, 14), (-34, y, 14), 6, H2)
        m.bell(-45, y, 14, 5.6, 7, shell=C)
    cockpit(m, H, K2)
    for d, col, rib in ((60, "teal2", "atlas_green2"), (89, "rusty", "rust2"), (118, S, P)):
        rim_box(m, d, col, rib)
    m.g[(m.Y > 0) & (np.hypot(m.X - CX, m.Y) > 31) & (m.X > -29) & (m.X < 20) & (m.Z < 7.6)] = 0
    # a gun along the inside of each prong
    m.fill((m.X > 30) & (m.X < 38) & (m.AY > 5) & (m.AY < 9) & (m.Z > 10.6) & (m.Z < 15.4), K2)
    m.barrel(37, 53, 6.4, 13, 1.3, hot="lamp_amber")
    m.mast(-20, -24, 7)
    m.edges({K: P, H2: V}, 1.0)
    m.anchor("door", -18, -36)
    m.anchor("tractor", 0, 0)
    m.nav(34, 22, -36)
    cargo(m, [(-14, 24), (0, 26), (12, 24)])
    return m


def cockpit(m, hull, frame):
    """The Turbot's cab: a framed glass barrel hard against the starboard rim,
    square to the ship and level with the band round it."""
    y1, z1 = -40, 14
    ay, az = np.abs(m.Y - y1), np.abs(m.Z - z1)
    m.fill((m.X > -2) & (m.X < 14) & (m.Y < -28) & (m.Y > y1) & (az < 5.6), hull)            # its passage, straight across
    m.paint((np.abs(m.X - 6) < 1) & (m.Y < -28) & (m.Y > y1) & (az < 5.6), C, only=(hull,))
    w = 7 - np.clip((m.X - 16) / 18, 0, 1) * 2
    e = np.maximum(np.maximum(ay, az), (ay + az) * 0.74)
    body = (m.X > -6) & (m.X < 33) & (e < w)
    m.fill(body, hull)
    nose = body & (m.X > 15)
    m.paint(nose & (m.Z > 9.6), "glass", only=(hull,))
    m.fill(body & (m.X > 31.8), frame)
    m.fill(body & (m.X > 31.8) & (e < 3.2), "glass")
    for x in (15, 23, 30.6):
        m.fill((np.abs(m.X - x) < 0.8) & (e < w + 0.5) & (e > w - 1.4), C)
    pane = nose & (m.X < 30)
    m.paint(pane & ((np.abs(ay - w * 0.36) < 0.6) | (az < 0.6)), frame, only=("glass",))
    m.paint(pane & (m.X > 24.6) & (m.X < 27) & (m.Z > 15), "engine_dim", only=("glass",))
    m.paint(body & (np.abs(m.X + 3) < 1), C)
    m.fill((m.X > -8) & (m.X <= -5.6) & (e < 5), frame)
    m.fill((m.X > 3) & (m.X < 10) & (ay < 2.6) & (m.Z > 19.6) & (m.Z < 22), T)
    m.anchor("seat", 20, y1)
    m.keep |= (m.y2 < -31) | (m.y2 > 31)          # fittings come in mirrored pairs: none where the sides differ


MODELS = {"vx_ship_margrave": margrave, "vx_ship_turbot": turbot}
USED = {"margrave": (140, dict(dirt=1.0, chips=1.0, rust=0.5)), "turbot": (46, dict(dirt=0.8, chips=1.0))}
