"""Small player hulls in the fine style (fine_kit.py); built and exported by
fine_hulls.py. Units are old hull voxels, x forward, port +y.

  skiff, prospector, cutter   Optimus: yellow slabs over black iron
  mule                        Atlas: a round-backed hauler, three drums in hoops
  sparrow                     Helix: a white teardrop with a cyan edge
  pilgrim                     Corvane: a drone tender with two cradles
"""
import numpy as np

from fine_kit import Hull

Yl, Y2, I, I2 = "opt_yellow", "opt_yellow2", "opt_iron", "opt_iron2"
G, G2, C, C2 = "atlas_green", "atlas_green2", "atlas_cream", "atlas_cream2"
W, W2, CY, D = "helix_white", "helix_white2", "helix_cyan", "corv_navy"


def cargo(m, pts):
    for x, y in pts:
        for s in (1, -1):
            m.anchor("cargo", x, y * s)


def heap(m, mask, cx, cy, rx, ry, z0, z1, seed=3):
    """Raw ore piled in a bin: grey lumps with copper and amber among them."""
    rng = np.random.default_rng(seed)
    lump = rng.random((m.sx // 3 + 2, m.sy // 3 + 2)).repeat(3, 0).repeat(3, 1)[:m.sx, :m.sy]
    hp = z1 - ((m.x2 - cx) / rx) ** 2 * 2.2 - ((m.y2 - cy) / ry) ** 2 * 2.2 + lump * 1.7
    m.fill(mask[:, :, None] & (m.Z < hp[:, :, None]) & (m.Z > z0), "ore_grey", only_empty=True)
    m.ink(mask & (lump < 0.25), "rock3")
    m.ink(mask & (lump > 0.74), "copper")
    m.ink(mask & (lump > 0.92), "lamp_amber")


def pod(m, x0, x1, y, z, r, mat, dark, bands=(), nose=None):
    """Round engine pod with banded cowling, both sides."""
    L = x1 - x0
    m.loft([(x0, r * 0.86, z - r * 0.9, z, z + r * 0.9), (x0 + L * 0.25, r, z - r, z, z + r), (x0 + L * 0.7, r, z - r, z, z + r),
            (x1, r * 0.45, z - r * 0.5, z, z + r * 0.5)], mat, yc=y, top=2.2, bot=2.2)
    near = np.abs(m.AY - y) < r + 0.6
    m.paint(near & (m.Z < z - r * 0.45) & (m.X > x0) & (m.X < x1), dark, only=(mat,))
    if nose:
        m.paint(near & (m.X > x1 - L * 0.16) & (m.X < x1 + 0.5), nose, only=(mat, dark))
    for a, b, c in bands:
        m.paint(near & (m.X > a) & (m.X < b) & (m.Z > z - r * 0.5), c, only=(mat,))


def bubble(m, x0, x1, w, zb, z1, frame, bows):
    """Round cab glazing with a heavy frame."""
    L = x1 - x0
    m.canopy([(x0, w * 0.72, zb - 3, zb, z1 - (z1 - zb) * 0.35), (x0 + L * 0.3, w, zb - 3, zb, z1), (x0 + L * 0.65, w * 0.92, zb - 3, zb, z1 - 0.8),
              (x0 + L * 0.9, w * 0.55, zb - 3, zb - 0.5, zb + (z1 - zb) * 0.45), (x1, w * 0.2, zb - 3, zb - 1, zb + 0.6)],
             frame, bows=bows, rim=0.9)


def skiff():
    """Tug-sized runabout: bubble cab on a bumper, one ore skip, two fat
    engine pods on stub arms."""
    m = Hull(58, 34, 20, 0.42)
    tub = [(24, 0), (24, 5), (18, 9.6), (-20, 9.6), (-24.4, 6.5), (-24.4, 0)]
    m.prism(tub, 0.5, 7.5, I2, bevel=1.2, under=2.0)
    # yellow side slabs with an iron gap for the door
    for x0, x1 in ((5.6, 17), (-9.5, 0.6), (-20.5, -10.7)):
        m.prism([(x1, 6), (x1, 9.6), (x1 - 1.2, 11), (x0 + 1.2, 11), (x0, 9.6), (x0, 6)], 2.6, 9.0, Yl, bevel=1.1, trim=Y2, tw=0.7)
    m.paint((np.abs(m.Z - 2.0) < 0.3) & (m.AY > 7) & (np.mod(np.floor(m.X), 5) == 0) & (np.abs(m.X) < 18), "window", only=(I2,))
    # bumper and the chin laser
    m.prism([(27, 0), (27, 4.6), (21, 9.4), (18.6, 8.2), (23.4, 3.6), (23.4, 0)], 2.0, 6.2, Yl, bevel=0.8)
    m.chevrons(m.dist([(27, 0), (27, 4.6), (21, 9.4), (18.6, 8.2), (23.4, 3.6), (23.4, 0)]) > 0.2, w=1.6)
    m.barrel(19, 29, 0, 7.6, 1.2, mat=I, sleeve="steel", brake="steel2", hot="laser")
    # cab
    m.prism([(21, 0), (20, 4.8), (15, 7.8), (5, 7.8), (4, 6), (4, 0)], 7, 10.6, Yl, bevel=1.0, trim=Y2, tw=0.8)
    bubble(m, 5, 22, 6.4, 10.6, 17.0, Y2, (10.6,))
    m.fill((m.X > 3.6) & (m.X < 10.2) & (m.AY < 6.4) & (m.Z > 10) & (m.Z < 15.6), Yl, only_solid=True)
    m.sheet(m.rect(5.6, 9.4, -1, 3.2), "orange", 1)
    m.anchor("seat", 17, 0)
    # skip: bolted yellow tub, orange rim, heaped ore
    sk = [(2.6, 0), (2.6, 6.6), (0.8, 8.4), (-16.2, 8.4), (-18, 6.6), (-18, 0)]
    m.prism(sk, 7, 13.0, Yl, bevel=0.4)
    d = m.dist(sk)
    m.ink((d > 0) & (d < 1.4), "orange")
    m.ink((d > 0) & (d < 1.4) & (np.mod(np.floor((m.x2 + m.a2) / 1.4), 5) == 0), "orange2")
    m.paint((m.Z > 9) & (m.Z < 11.6) & (m.AY > 7.4) & (np.mod(np.floor(m.X / 0.84), 4) == 0) & (m.X < 2) & (m.X > -18), Y2, only=(Yl,))
    pit = d > 1.4
    m.cut(pit, 9, "dark")
    heap(m, pit, -7.7, 0, 9, 7, 8, 13.4)
    # stub arms and pods
    m.prism([(-9.5, 8), (-10.5, 14), (-17.5, 14), (-18.5, 8)], 5.4, 8.4, I, bevel=0.8)
    pod(m, -22.5, -6, 13.6, 6.8, 3.0, Yl, I2, bands=((-13.6, -11.6, "orange"), (-19.4, -18.6, Y2)), nose=Y2)
    m.bell(-26, 13.6, 6.8, 2.9, 4.0, shell=I, band=I2)
    # stern: grille and the middle bell
    m.vent(-23.4, -19, 0, 6.4, slat=I, step=0.84, axis="y")
    m.bell(-27, 0, 4.4, 2.8, 4.0, shell=I, band=I2)
    m.paint((np.abs(m.X - 3.1) < 1.8) & (m.Y < -8.5) & (m.Z > 1) & (m.Z < 7), "steel2", only=(I2,))
    m.anchor("door", 2, -13)
    m.mast(4.4, 5.6, 4.0, "lamp_amber")
    m.edges({I2: I, Y2: Yl}, 1.0)
    m.anchor("tractor", -4, 0)
    m.nav(-19.4, 10, -24)
    cargo(m, [(-18, 12.5), (-9, 12.5), (0, 12.5)])
    return m


def prospector():
    """The skiff grown up: a wide cab with roof lamps, a deep two-bay ore
    skip under a crane arm, armoured flanks and long engine booms."""
    m = Hull(84, 48, 26, 0.5)
    tub = [(37, 0), (37, 7), (29, 14.5), (-30, 14.5), (-36.6, 10), (-36.6, 0)]
    m.prism(tub, 0.5, 9.5, I2, bevel=1.5, under=2.5)
    for x0, x1 in ((15, 28.5), (-8, 0), (-18.6, -9.4), (-31, -20)):
        m.prism([(x1, 10), (x1, 15), (x1 - 1.6, 16.6), (x0 + 1.6, 16.6), (x0, 15), (x0, 10)], 3.4, 12.0, Yl, bevel=1.4, trim=Y2, tw=0.9)
    # tool bay either side of the door: iron rack with a vent
    m.prism([(14, 10), (14, 15.4), (1, 15.4), (1, 10)], 3, 10.6, I, bevel=0.8)
    m.vent(7.5, 13, 11.8, 14.6, slat="steel2", step=0.5)
    m.paint((np.abs(m.Z - 2.8) < 0.3) & (m.AY > 10) & (np.mod(np.floor(m.X), 6) == 0) & (np.abs(m.X) < 29), "window", only=(I2,))
    # bull bar with chevrons
    bar = [(41, 0), (41, 7), (32.5, 14.4), (29.5, 12.8), (36.4, 5.6), (36.4, 0)]
    m.prism(bar, 2.0, 7.6, Yl, bevel=1.0)
    m.chevrons(m.dist(bar) > 0.3, w=2.2)
    for y in (4.0,):
        m.fill((m.X > 40) & (np.abs(m.AY - y) < 1.4) & (m.Z > 3.6) & (m.Z < 5.8), "lamp_white", only_solid=True)
    m.barrel(28, 42, 0, 9.6, 1.6, mat=I, sleeve="steel", brake="steel2", hot="laser")
    # cab
    cab = [(33, 0), (31.5, 7), (25, 11.6), (12, 11.6), (10, 9.4), (10, 0)]
    m.prism(cab, 9, 14.0, Yl, bevel=1.2, trim=Y2, tw=0.9)
    m.chevrons(m.rect(10.6, 13.0, 0, 11), w=1.8)
    bubble(m, 13, 34.5, 9.4, 13.6, 22.4, Y2, (20.4, 27))
    m.fill((m.X > 12.6) & (m.X < 20) & (m.AY < 9.4) & (m.Z > 13) & (m.Z < 20.6), Yl, only_solid=True)
    m.sheet(m.rect(14, 19, -1, 3.0), "orange", 1)
    m.ink(m.rect(16.2, 16.8, -1, 3.0), "orange2")
    for y in (4.8, 6.6):
        for s in (1, -1):
            m.lamp(19.0, y * s, "lamp_amber", 0.6)
    m.anchor("seat", 25, 0)
    # skip in two bays
    sk = [(8.6, 0), (8.6, 9.6), (6, 12.2), (-26, 12.2), (-29, 9.2), (-29, 0)]
    m.prism(sk, 9, 17.0, Yl, bevel=0.5)
    d = m.dist(sk)
    rim = (d > 0) & (d < 1.7)
    m.paint((m.Z > 11) & (m.Z < 15) & (m.AY > 10.6) & (np.mod(np.floor(m.X / 1.0), 5) == 0) & (m.X < 6) & (m.X > -27), Y2, only=(Yl,))
    m.ink(rim, "orange")
    m.ink(rim & (np.mod(np.floor((m.x2 + m.a2) / 1.5), 6) == 0), "orange2")
    wall = np.abs(m.x2 + 10) < 0.9
    m.ink((d > 0) & wall, Y2)
    for x0, x1 in ((-9.1, 6.9), (-27.3, -10.9)):
        pit = (d > 1.7) & (m.x2 > x0) & (m.x2 < x1)
        m.cut(pit, 10, "dark")
        heap(m, pit, (x0 + x1) / 2, 0, 9, 10, 9, 17.4 if x0 > -20 else 15.6, seed=int(x1 + 20))
    # crane arm folded along the port rim with its grab
    m.tube((-30, 9.6, 12), (-30, 9.6, 19.5), 2.4, I, yside=False)
    m.tube((-30, 9.6, 18), (-30, 9.6, 20.4), 2.9, Yl, yside=False)
    m.tube((-30, 9.6, 20), (-11, 11.4, 21.4), 1.3, Yl, yside=False)
    m.tube((-24, 10.2, 18.4), (-14, 11.1, 20.2), 0.8, "bare_metal", yside=False)
    m.tube((-11, 11.4, 21.4), (0, 8.6, 19.6), 1.1, I, yside=False)
    m.tube((-11, 9.8, 21.4), (-11, 13.0, 21.4), 1.5, "steel", yside=False)
    m.fill((np.hypot(m.X - 0.6, m.Y - 8.2) < 2.2) & (m.Z > 16.6) & (m.Z < 20.4), "steel2")
    m.fill((np.hypot(m.X - 0.6, m.Y - 8.2) < 1.3) & (m.Z > 19) & (m.Z < 20.9), "hazard")
    # booms and pods
    for x in (-12.5, -25):
        m.prism([(x + 2.4, 13), (x + 1.6, 21), (x - 1.6, 21), (x - 2.4, 13)], 7, 10.6, I, bevel=0.8)
    pod(m, -35, -5, 20.2, 9.2, 3.7, Yl, I2, bands=((-16, -13.4, "orange"), (-29.6, -28.4, Y2), (-20.6, -20.0, Y2)), nose=Y2)
    m.vent(-27.4, -21.6, 19, 21.4, slat=I, step=0.5, depth=1)
    m.bell(-39.5, 20.2, 9.2, 3.6, 5.0, shell=I, band=I2)
    # stern
    m.prism([(-28.6, 0), (-28.6, 8), (-33, 10.4), (-37, 9), (-37, 0)], 4, 13.0, I, bevel=1.2, trim=Yl, tw=1.0)
    m.vent(-35.4, -31, 0, 7.4, slat="steel2", step=1.0, axis="y")
    m.bell(-40.5, 0, 6.0, 3.8, 5.0, shell=I, band=I2)
    m.paint((np.abs(m.X - 3.4) < 2) & (m.Y < -13) & (m.Z > 1.5) & (m.Z < 9), "steel2", only=(I2, I))
    m.lamp(3.4, -14.6, "lamp_amber", 0.6)
    m.anchor("door", 3, -19)
    m.mast(11.2, -10, 5.0, "lamp_red")
    m.edges({I2: I, I: "steel2", Y2: Yl}, 1.0)
    m.anchor("tractor", -6, 0)
    m.nav(-30, 15, -36)
    cargo(m, [(-27, 18.5), (-14, 18.5), (-1, 18.5)])
    return m


def drum(m, x0, x1, w, z0, zm, z1, body, dark, rib, yc=0.0):
    """Fat round cargo drum lying along the hull: swollen middle, domed ends,
    ribs round it."""
    L = x1 - x0
    near = (m.X > x0) & (m.X < x1) & (np.abs((m.AY if yc else m.Y) - yc) < w + 1) & (m.Z > zm - 3)
    m.loft([(x0, w * 0.80, z0 + 2, zm, z1 - 3.2), (x0 + L * 0.16, w * 0.96, z0 + 0.4, zm, z1 - 0.7), (x0 + L * 0.5, w, z0, zm, z1),
            (x0 + L * 0.84, w * 0.96, z0 + 0.4, zm, z1 - 0.7), (x1, w * 0.80, z0 + 2, zm, z1 - 3.2)], body, yc=yc, top=2.3, bot=2.6)
    for q in (0.2, 0.8):
        m.paint(near & (np.abs(m.X - x0 - L * q) < 0.6), rib, only=(body,))
    m.paint(near & ((m.X < x0 + 1.4) | (m.X > x1 - 1.4)), dark, only=(body,))


def mule():
    """Pack animal of the belt: a rounded cab like a beetle's head, three fat
    cargo drums on its back held by hoops, a tapering rump with four bells."""
    m = Hull(110, 58, 30, 0.5)
    # belly: one smooth keel under everything
    m.loft([(-50, 11, 1.5, 5, 9), (-38, 15.5, 0.6, 5, 11), (-10, 17.6, 0.4, 5, 11), (18, 16.4, 0.4, 5, 11), (34, 11.6, 1, 5, 10), (46, 8, 2, 5, 9)],
           "gunmetal2", top=3.0, bot=2.2)
    m.paint((np.abs(m.Z - 4.6) < 0.4) & (np.mod(np.floor(m.X / 1.5), 6) == 0) & (m.X < 26) & (m.X > -36), "lamp_amber", only=("gunmetal2",))
    # drums, the middle one in green
    for x0, x1, w, a, b, c in ((11.6, 29, 14.6, C, C2, G), (-7.4, 11.0, 16.6, G, G2, C), (-27, -8.0, 16.0, C, C2, G)):
        drum(m, x0, x1, w, 4, 11.5, 24.4 if w > 16.2 else 23.4, a, b, c)
        xm = (x0 + x1) / 2
        m.sheet(np.where(np.hypot(m.x2 - xm, m.y2) < 4.6, 4.6 - np.hypot(m.x2 - xm, m.y2), -1.0), b, 1, trim="steel2", tw=0.8)
        m.sheet(np.hypot(m.x2 - xm, m.y2) < 1.6, "steel", 1)
        for y in (9.4,):
            m.sheet(np.where((np.abs(m.x2 - xm) < 3.4) & (np.abs(m.a2 - y) < 1.9), 1.0, -1.0), c, 1)
    m.ink((np.abs(m.x2 - 20.3) < 1.7) & (m.a2 > 5.4) & (m.a2 < 7.0), "orange")
    m.ink((np.abs(m.x2 + 17.5) < 5.4) & (m.a2 > 5.2) & (m.a2 < 6.4), "orange")
    # hoops that hold the drums down
    for x, w, z in ((30.0, 13.6, 20.4), (11.3, 16.4, 23.4), (-7.7, 17.4, 24.6), (-27.6, 16.0, 22.6)):
        e = ((m.AY / w) ** 2.3 + (np.maximum(m.Z - 7, 0) / (z - 7)) ** 2.3)
        m.fill((np.abs(m.X - x) < 1.2) & (e < 1.0) & (e > 0.68) & (m.Z > 3), "steel2")
        m.fill((np.abs(m.X - x) < 0.5) & (e < 1.06) & (e > 0.8) & (m.Z > 4), "steel")
        m.ink((np.abs(m.x2 - x) < 1.2) & (np.abs(m.a2 - w * 0.72) < 1.6), "hazard")
    # cab: a domed head with a wraparound screen and two lamp cheeks
    m.loft([(29, 10.6, 2, 9, 18.4), (36, 11.4, 1.6, 9, 20), (43, 10.4, 1.6, 8.6, 18.4), (49, 7.4, 2, 7.6, 13), (52.6, 3.6, 3.4, 6.6, 9)], G, top=2.4, bot=2.6)
    m.sheet(m.dist([(38, 0), (38, 6.4), (35, 8.6), (30.4, 8.2), (30.4, 0)]), C, 1, trim=C2, tw=0.7)
    m.vent(32, 36, 1.4, 5.6, slat="steel2", step=0.5, depth=2)
    m.canopy([(38, 7.0, 10, 14, 19.4), (42, 9.2, 9, 12.6, 19.8), (46.4, 8.0, 8, 10.6, 16.6), (50.4, 4.8, 6, 8.6, 11.6), (52.4, 2.0, 5, 7.6, 8.6)], C2, bows=(42.2,), rim=0.8)
    m.anchor("seat", 40, 0)
    for y in (3.0, 5.4):
        for s in (1, -1):
            m.lamp(37.2, y * s, "lamp_amber", 0.5)
    # snout: round bumper, lamps, chin laser
    m.loft([(44, 9.6, 1, 3.4, 6), (50, 8.6, 1, 3.4, 6), (54, 4.0, 1.6, 3.4, 5)], "steel2", top=2.6, bot=2.6)
    m.paint((m.X > 45) & (m.Z > 1) & (m.Z < 6.2) & (np.mod(np.floor((m.AY + m.Z) / 1.8), 2) == 0), "hazard", only=("steel2",))
    m.paint((m.X > 45) & (m.Z > 1) & (m.Z < 6.2), "hazard_k", only=("steel2",))
    m.fill((np.hypot(m.AY - 8.6, m.Z - 8.4) < 1.8) & (m.X > 44) & (m.X < 48.4), "steel")
    m.fill((np.hypot(m.AY - 8.6, m.Z - 8.4) < 1.2) & (m.X > 47.6) & (m.X < 48.8), "lamp_white")
    m.barrel(46, 54.5, 0, 9.4, 1.0, hot="laser")
    # loading arm folded along the port side
    m.tube((-29.4, 13, 8), (-29.4, 13, 22.6), 1.9, G2, yside=False)
    m.tube((-29.4, 13, 22.4), (-8, 14.6, 23.4), 1.2, "hazard", yside=False)
    m.tube((-8, 12.8, 23.4), (-8, 16.4, 23.4), 1.6, "steel", yside=False)
    m.tube((-8, 14.6, 23.4), (8, 13.8, 22.8), 0.9, "steel2", yside=False)
    m.fill((np.hypot(m.X - 9, m.Y - 13.8) < 1.9) & (m.Z > 20.6) & (m.Z < 23.6), "hazard")
    # rump: a green shell over the engines
    m.loft([(-51.4, 9.8, 2, 8, 13.4), (-44, 13.4, 1.4, 8, 17), (-34, 15, 1.4, 8, 19), (-28.6, 14.4, 2, 8, 19)], G, top=2.5, bot=2.6)
    m.sheet(m.dist([(-30, 0), (-30, 9.4), (-42, 8.4), (-46, 6), (-46, 0)]), C, 1, trim=C2, tw=0.8)
    m.vent(-43, -32, 1.6, 6.6, slat="steel2", step=1.0)
    m.ink((np.abs(m.x2 + 48.4) < 0.8) & (m.a2 < 9), C)
    # nacelles on stubby arms
    m.prism([(-33, 13), (-35, 24), (-43, 24), (-46, 12)], 7.4, 11.6, "gunmetal", bevel=1.2, under=1.0)
    pod(m, -49.4, -27, 24.0, 9.8, 4.3, C, "gunmetal2", bands=((-35.4, -33.4, G), (-47, -45.4, G)), nose=G)
    m.vent(-43, -37.4, 22.6, 25.4, slat="steel2", step=0.5, depth=1)
    m.bell(-54, 24.0, 9.8, 4.2, 5.5, shell="gunmetal", band=G2)
    m.bell(-54, 8.0, 7.6, 4.8, 5.5, shell="gunmetal", band=G2)
    # side door behind the cab
    m.paint((np.abs(m.X - 33.4) < 1.8) & (m.AY > 9) & (m.Z > 4) & (m.Z < 12), "steel2", only=(G, G2))
    m.lamp(33.4, -9.0, "lamp_amber", 0.5)
    m.anchor("door", 26, -15)
    m.mast(31.4, 6.4, 5.0, "lamp_red")
    m.edges({"gunmetal2": "gunmetal"}, 1.0)
    m.anchor("tractor", -8, 0)
    m.nav(-32.5, 24, -48.5)
    cargo(m, [(0, 22), (-18, 22), (30, 17)])
    return m


def cutter():
    """Two drill booms round an ore belt: the smallest ship that eats rock."""
    from fine_hulls import auger
    m = Hull(100, 52, 26, 0.5)
    # booms: iron with stepped yellow armour, a drill in each fist
    boom = [(36, 9), (36, 21.6), (30, 23.4), (-42, 23.4), (-46, 20.5), (-46, 7.5), (-10, 7.5)]
    m.prism(boom, 0.8, 8.6, I2, bevel=1.4, under=2.2)
    for x0, x1, h in ((20, 34.6, 13.0), (4.6, 18.8, 12.0), (-21, 3.4, 11.4), (-43, -22.2, 12.4)):
        m.prism([(x1, 9.4), (x1, 21.2), (x1 - 2, 23.4), (x0 + 2, 23.4), (x0, 21.2), (x0, 9.4)], 3.8, h, Yl, bevel=1.5, trim=Y2, tw=0.9)
    m.chevrons(m.rect(30.4, 34.0, 10, 22), w=2.0)
    m.vent(-17, -1, 12.4, 20.4, slat=I, step=1.0)
    m.sheet(m.rect(6.4, 17, 12, 20.6), I, 1)
    for y in (13.6, 16.2, 18.8):
        m.ink(m.rect(7.4, 16, y - 0.5, y + 0.5), "dark")
    m.sheet(m.rect(-40.5, -34, 13, 19.6), "orange", 1)
    m.ink(m.rect(-37.8, -36.8, 13, 19.6), "orange2")
    m.chevrons(m.rect(-32, -24, 13, 19.6), w=2.2)
    m.paint((np.abs(m.Z - 2.8) < 0.3) & (m.AY > 20) & (np.mod(np.floor(m.X), 6) == 0), "window", only=(I2,))
    # rams beside the drills
    m.tube((8, 9.0, 13.2), (22, 9.6, 13.0), 1.3, I)
    m.tube((20, 9.6, 13.0), (33, 11.6, 11.4), 0.8, "bare_metal")
    m.tube((35, 15, 6.8), (39.6, 15, 6.8), 5.8, I)
    m.tube((36.6, 15, 6.8), (38.2, 15, 6.8), 6.1, "hazard")
    auger(m, 39.4, 15, 6.8, 5.2, 9.6)
    # keel between the booms and the intake mouth
    m.prism([(24, 0), (24, 8), (-45, 8), (-45, 0)], 1.4, 8.6, I2, bevel=0.6)
    m.fill((m.X > 18) & (m.X < 24.4) & (m.AY < 6.6) & (m.Z > 2.4) & (m.Z < 6.4), "empty")
    m.fill((m.X > 17) & (m.X < 18.4) & (m.AY < 6.6) & (m.Z > 2.4) & (m.Z < 6.4), "ember")
    m.fill((np.hypot(m.X - 23, m.Z - 4.2) < 1.5) & (m.AY < 7) & (np.mod(np.floor(m.AY), 2) == 0), "steel")
    m.fill((np.hypot(m.X - 23, m.Z - 4.2) < 1.1) & (m.AY < 7), "steel2")
    # cab
    m.prism([(26, 0), (26, 5), (23.6, 7.4), (7, 7.4), (7, 0)], 8, 12.6, Yl, bevel=1.0, trim=Y2, tw=0.8)
    cab = [(25, 0), (25, 4.8), (22.6, 7), (9, 7), (9, 0)]
    m.prism(cab, 12, 18.4, I2, bevel=0.5)
    m.fill((m.Z > 13) & (m.Z < 17.4) & (m.X > 13) & (m.dist(cab) < 0.8)[:, :, None], "glass", only_solid=True)
    m.paint((m.Z > 13) & (m.Z < 17.4) & (m.X > 24) & (np.abs(m.AY - 1.8) < 0.4), I2, only=("glass",))
    m.paint((m.Z > 14.4) & (m.Z < 15.6) & (m.X > 13) & (np.mod(np.floor(m.X + m.Y), 6) < 3), "engine_dim", only=("glass",))
    m.prism([(26.4, 0), (26.4, 5.2), (23.4, 7.9), (8, 7.9), (8, 0)], 18, 20.4, Yl, bevel=0.9, trim=Y2, tw=0.8)
    m.chevrons(m.rect(22.8, 25.4, 0, 6), w=1.6)
    m.sheet(m.rect(11, 19, 1.4, 5.0), I, 1)
    m.ink(m.rect(11.8, 18.2, 2.2, 4.2), "glass")
    for y in (6.0, 4.0):
        for s in (1, -1):
            m.lamp(21.4, y * s, "lamp_amber", 0.5)
    m.anchor("seat", 20, -2)
    # belt and hopper
    m.prism([(6.4, 0), (6.4, 7.6), (-33, 7.6), (-33, 0)], 8, 13.8, Yl, bevel=0.4)
    r = m.rect(-31.6, 5.0, -1, 6.2)
    m.cut(r, 6, "dark")
    slat = r & (np.mod(np.floor(m.x2 / 1.0), 4) == 0)
    m.sheet(r & (m.x2 > -13), I, 2)
    m.ink(slat & (m.x2 > -13), "steel")
    pile = r & (m.a2 < 4.6) & (m.x2 > -12) & (m.x2 < 4)
    heap(m, pile, -4, 0, 9, 4.6, 9, 12.6, seed=9)
    heap(m, r & (m.x2 < -14.4), -23, 0, 9, 6.4, 9, 15.4, seed=4)
    m.fill((np.abs(m.X + 13.6) < 0.9) & (m.AY < 7.4) & (m.Z > 8) & (m.Z < 15), Yl)
    for x in (-13.6, 5.7, -32.3):
        m.chevrons((np.abs(m.x2 - x) < 0.8) & (m.a2 < 7.6), w=1.6)
    # stern block and stacks
    m.prism([(-33.6, 0), (-33.6, 7.4), (-45, 8.4), (-47, 7), (-47, 0)], 6, 15.6, I, bevel=1.2, trim=Yl, tw=1.0)
    for y in (3.6, -3.6):
        m.tube((-37.4, y, 15), (-37.4, y, 21.4), 1.9, I2, yside=False)
        m.tube((-37.4, y, 19), (-37.4, y, 20.2), 2.2, Yl, yside=False)
        m.fill((np.hypot(m.X + 37.4, m.Y - y) < 1.2) & (m.Z > 19.6), "empty")
        m.fill((np.hypot(m.X + 37.4, m.Y - y) < 1.2) & (m.Z > 19) & (m.Z < 19.8), "ember")
    m.vent(-45.6, -41, 0, 6.6, slat="steel2", step=1.0, axis="y")
    m.bell(-50, 15, 7.6, 5.0, 5.5, shell=I, band=I2)
    m.bell(-48, 0, 7.4, 3.8, 5.0, shell=I, band=I2)
    m.anchor("door", 7, -9)
    m.mast(8.6, 6.0, 4.6, "lamp_red")
    m.edges({I2: I, I: "steel2", Y2: Yl}, 1.0)
    m.anchor("tractor", 10, 0)
    m.nav(-40.5, 21.6, -46.4)
    cargo(m, [(-28, 24), (-14, 24), (-40, 24)])
    return m


def sparrow():
    """A white dart: teardrop body flowing into short wings, a slim engine
    pod with a gun on each tip, one long canopy."""
    m = Hull(66, 46, 20, 0.42)
    wing = [(14, 0), (11, 5), (1, 12), (-3, 19), (-16, 19), (-22, 13), (-24, 7), (-27, 0)]
    d = m.dist(wing)
    crown = 5.4 + 3.6 * np.clip(d / 9.0, 0, 1)
    m.prism(wing, 3.0, crown, D, under=1.6)
    for p in ([(12.4, 5.4), (1.4, 12.6), (-0.8, 16.4), (-6.6, 16.4), (-7.6, 5.4)], [(-8.8, 5.4), (-7.8, 16.4), (-15.4, 16.4), (-20.4, 12), (-22, 6.6)]):
        ds = m.dist(p)
        m.sheet(np.where(ds > 0, ds, -1.0), W, 2)
        m.ink((ds > 0) & (ds < 0.5), W2)
    m.ink((d > 1.2) & (d < 2.1) & (m.x2 > -4), CY)
    m.ink(m.rect(-19.6, -10.4, 9.0, 9.9), CY)
    m.ink(m.rect(-14, -10.4, 11.4, 14.8), "orange")
    # body
    m.loft([(-29, 3.0, 2.6, 6.4, 9.6), (-22, 4.6, 1.6, 6.2, 12.0), (-8, 5.8, 1.0, 6.0, 13.4), (6, 5.8, 1.0, 6.0, 12.6), (18, 4.0, 1.8, 5.6, 9.6),
            (27, 1.9, 2.8, 5.0, 7.0), (33, 0.4, 4.0, 4.6, 5.2)], W, top=2.3, bot=2.2)
    m.paint((m.Z < 4.4) & (m.AY < 6.4) & (m.X > -28) & (m.X < 24), W2, only=(W,))
    m.paint((np.abs(m.Z - 5.6) < 0.35) & (m.X > -26) & (m.X < 30) & (m.AY < 6.6), CY, only=(W, W2))
    body = m.top() > 9
    for x in (-4.6, -20):
        m.cut((np.abs(m.x2 - x) < 0.35) & (m.a2 < 6) & body, 1, D)
    m.ink((m.a2 < 1.0) & (m.x2 > -19) & (m.x2 < -5.4), "red")
    m.ink((np.abs(m.a2 - 1.8) < 0.3) & (m.x2 > -19) & (m.x2 < -5.4), W2)
    m.vent(-18, -12, 2.8, 4.2, slat=W2, step=0.42, depth=1)
    m.paint((m.X > 25.4), CY, only=(W, W2))
    m.canopy([(-4, 2.6, 9, 11, 13.6), (2, 3.8, 8, 10.4, 15.6), (8, 3.7, 7, 9.4, 14.4), (14, 2.6, 6, 8, 11.0), (19, 0.8, 5, 7.2, 8.2)], W2, bows=(1.4, 8.6), rim=0.6)
    m.anchor("seat", 4, 0)
    # tail blade pair
    m.fin([(-15, 11), (-25, 18.4), (-29.5, 18.4), (-27, 9), (-15, 9)], 3.4, 0.36, 1.1, W, trim=W2, tw=0.5, tip=CY, tiph=1.8)
    # wingtip pods: engine behind, gun ahead
    pod(m, -25.6, -2.4, 19.0, 6.6, 3.0, W, D, bands=((-22.4, -21.2, CY), (-8.0, -7.0, CY)), nose=W2)
    m.ink(m.rect(-18.6, -11, 18.4, 19.6), W2)
    m.barrel(-6, 0, 19, 6.6, 1.0, sleeve=W2, brake=CY, hot="helix_glow")
    m.bell(-29, 19.0, 6.6, 2.8, 4.0, shell="steel2", band=W2)
    m.bell(-33, 0, 6.4, 3.2, 5.0, shell="steel2", band=W2)
    m.paint((np.abs(m.X + 8.5) < 1.7) & (m.Y < -4.8) & (m.Z > 6.6) & (m.Z < 10.6), W2, only=(W,))
    m.anchor("door", -8.5, -9.5)
    m.edges({D: "blue2", W2: W}, 1.0)
    m.anchor("tractor", -2, 0)
    m.nav(-11.5, 20.6, -26.5)
    cargo(m, [(-4, 22), (-18, 22), (14, 13)])
    return m


def drone(m, x, y, z, L=9.0):
    """A parked survey drone: white shell, gold band, one cold eye."""
    m.loft([(x - L / 2, 0.9, z, z + 1.0, z + 2.0), (x - L * 0.1, 1.7, z - 0.3, z + 1.1, z + 2.8), (x + L * 0.3, 1.4, z, z + 1.0, z + 2.4),
            (x + L / 2, 0.5, z + 0.5, z + 1.0, z + 1.6)], "white2", yc=y, top=2.2, bot=2.2)
    m.prism([(x + 1.5, y - 3.4), (x + 0.2, y + 3.4), (x - 2.4, y + 3.4), (x - 2.4, y - 3.4)], z + 0.6, z + 1.5, "steel")
    m.paint((np.abs(m.X - x + 1) < 0.5) & (np.abs(m.AY - y) < 2) & (m.Z > z + 0.8), "corv_gold", only=("white2",))
    m.paint((m.X > x + L * 0.36) & (m.X < x + L * 0.56) & (np.abs(m.AY - y) < 1.4) & (m.Z > z) & (m.Z < z + 3), "helix_glow")


def pilgrim():
    """Drone tender: a stepped navy barge edged in gold with an open cradle
    on each flank."""
    N, N2, AU, AU2 = "corv_navy", "corv_navy2", "corv_gold", "corv_gold2"
    m = Hull(94, 56, 28, 0.5)
    # cradle arms and trays, a drone in each
    m.prism([(2, 8), (-2, 18), (-18, 18), (-26, 8)], 5, 9, N2, bevel=1.0, trim=AU2, tw=0.7)
    tray = [(0.6, 15), (0.6, 25.4), (-1.6, 27.4), (-15, 27.4), (-17.4, 25.4), (-17.4, 15)]
    m.prism(tray, 3.4, 10.4, N, bevel=0.8, trim=AU, tw=1.4)
    dt = m.dist(tray)
    m.cut(dt > 2.0, 9, "gunmetal2")
    m.ink((dt > 2.0) & (dt < 2.8) & (np.mod(np.floor((m.x2 + m.a2) / 1.5), 3) == 0), "teal_glow")
    for x in (-13.5, -3.6):
        m.fill((np.abs(m.X - x) < 0.8) & (np.abs(m.AY - 21.2) < 4.6) & (m.Z > 5) & (m.Z < 7.4), "steel")
    drone(m, -8.6, 21.2, 7.6, 11)
    m.bell(-27, 21.5, 6.6, 3.0, 7.0, band=AU2)
    m.prism([(-17, 18), (-17, 25), (-21, 24.6), (-21, 18.4)], 3.6, 9.6, N2, bevel=0.8)
    # hull
    base = [(44, 0), (43, 5), (34, 9.6), (8, 12), (-30, 12), (-41, 9.6), (-41, 0)]
    m.prism(base, 1, 9.0, N2, bevel=1.4, under=2.0, trim=AU2, tw=0.8)
    m.paint((np.abs(m.Z - 5.4) < 0.4) & (m.AY > 7) & (np.mod(np.floor(m.X / 1.5), 4) < 2) & (m.X > -36) & (m.X < 30), "window", only=(N2,))
    mid = [(40, 0), (39, 4), (32, 8), (6, 10), (-28, 10), (-36, 8), (-36, 0)]
    m.prism(mid, 8, 13.6, N, bevel=1.6, trim=AU, tw=1.0)
    # armour scales over the shoulders
    for x in (2, -8, -18):
        m.prism([(x + 1.5, 6.4), (x - 1, 11.2), (x - 8.4, 11.2), (x - 6, 6.4)], 8, 14.8, N, bevel=1.0, trim=AU2, tw=0.7)
    # spine deck with a control cabin and grille
    m.prism([(8, 0), (8, 3.4), (5, 5), (-29, 5), (-32, 3.4), (-32, 0)], 12, 17.6, N, bevel=1.2, trim=AU, tw=0.9)
    m.vent(-27.6, -16, 0, 3.4, slat=N2, step=1.0)
    m.sheet(m.rect(-13, -8, -1, 3.2), "orange", 1)
    m.ink(m.rect(-10.9, -10.1, -1, 3.2), "orange2")
    m.chevrons(m.rect(-5.4, 0.4, 0, 3.4), a=AU, b=N2, w=1.8)
    m.tube((4, 0, 17), (4, 0, 20.4), 1.9, "steel2", yside=False)
    m.tube((4, 0, 19.6), (4, 0, 21.2), 2.7, AU, yside=False)
    m.tube((4, 0, 21), (4, 0, 21.8), 1.6, "teal_glow", yside=False)
    # two-seat glasshouse
    m.canopy([(9, 5.0, 10, 13, 17), (16, 6.6, 9, 12.4, 19.4), (26, 6.4, 8, 11.6, 18.4), (35, 4.4, 7, 9.6, 13.6), (41, 1.8, 5, 8, 9.6)], AU2, bows=(15.6, 24.4, 33), rim=0.9)
    m.anchor("seat", 27.5, 0)
    # nose guns
    m.barrel(36, 47, 3.5, 5.6, 1.1, sleeve=AU2, hot="teal_glow")
    # stern
    m.prism([(-34, 0), (-34, 9), (-42, 10), (-43, 8.6), (-43, 0)], 2, 14.6, N2, bevel=1.4, under=1.0, trim=AU, tw=1.0)
    m.fin([(-29, 13), (-38, 22), (-43, 22), (-42, 13)], 6.6, 0.24, 1.2, N, trim=AU2, tw=0.7, tip=AU, tiph=1.6)
    m.bell(-47, 6.0, 7.6, 3.9, 5.0, band=AU2)
    m.bell(-46, 0, 11.6, 2.0, 4.0, band=AU2)
    m.paint((np.abs(m.X - 6) < 2) & (m.Y < -9) & (m.Z > 2.4) & (m.Z < 8), "steel2", only=(N2, N, AU2))
    m.anchor("door", 6, -12.5)
    m.mast(-31, 3.0, 5.0, "lamp_red")
    m.edges({N2: N, AU2: AU}, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(-6.5, 26.4, -42)
    cargo(m, [(-34, 15), (8, 15), (22, 13)])
    return m


MODELS = {"vx_ship_pilgrim": pilgrim, "vx_ship_skiff": skiff, "vx_ship_prospector": prospector, "vx_ship_mule": mule, "vx_ship_cutter": cutter, "vx_ship_sparrow": sparrow}
