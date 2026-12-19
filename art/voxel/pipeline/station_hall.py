"""Beltbreaker v0.25 STATION HALL props: the big multi-floor landing-zone
station (food court, outfitters, shipworks, concourse). Gunmetal with
hazard trim and warm amber light, holo displays and wayfinding.

Run from the repo root:
    python3 art/voxel/pipeline/station_hall.py [names...] [--fast]
names: any model below (or the short form without vx_int_ / vx_chr_); none = all.
--fast skips Blender (.blend + preview renders).

Axes as the other interior models: x = east, +y voxel = north (away from
the camera), z = up; detailed faces point -y (toward the camera). Anything
painted "orange"/"orange2" takes the prop's livery slot.

Models:
  vx_int_wayfinder      standing wayfinding pylon (the game writes the text)
  vx_int_holo_globe     holo projector plinth with a slowly lit planet
  vx_int_arcade         arcade cabinet, screen facing -y
  vx_int_vending        vending machine, lit front facing -y
  vx_int_pillar         tall structural column, hazard foot, amber strips
  vx_int_bar            bar: counter facing -y, back shelf of lit bottles; "seats"
  vx_int_mission_board  big contract board on two legs
  vx_int_showroom_gate  grand arch into the ship sales hall
  vx_int_lift_floor     glass floor lift with a amber header (between levels)
  vx_int_service_bay    service bay set into a mezzanine facade
  vx_int_shopfront_low  low open front for the atrium's front row of shops
  vx_int_floor_plaza/_walk  atrium plaza and walkway floor tiles
  vx_int_food_*         small dishes for the food court displays
  vx_chr_body_sit       seated body for the crowd (same layer box as the
                        other body poses; draw head layers 3 voxels lower)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import characters as C  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


def build_wayfinder():
    """Pylon 14 x 6 x 40: dark sign face (-y) with four lit destination
    rows and arrow tabs, amber frame, livery cap, hazard foot."""
    m = V.Model(14, 6, 40)
    L = KL.Lights()
    m.box(-7, -3, 0, 7, 3, 2, "gunmetal2")
    K.hazard(m, K.ring_of_rect(m, -7, -3, 7, 3))
    m.box(-6, -2, 2, 6, 2, 38, "gunmetal")
    m.box(-6, -2, 36, 6, 2, 40, "orange")
    m.box(-5, -3, 6, 5, -2, 35, "dark")
    for k, z in enumerate((30, 24, 18, 12)):
        KI.face_cells(m, -4, 3, z, z + 3, "window_dim" if k % 2 else "lamp_amber")
        KI.face_cells(m, 3.2, 4.8, z + 1, z + 2, "cyan")
    KI.face_cells(m, -5, 5, 35, 36, "lamp_amber")
    KI.face_cells(m, -5, 5, 5, 6, "lamp_amber")
    for x in (-6, 5):
        m.box(x, -3, 4, x + 1, -2, 37, "steel2")
    L.add(m, -0.5, -2.5, 35, "lamp_amber")
    L.add(m, 0.5, -2.5, 5, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_holo_globe():
    """Projector plinth (diameter 22) with amber ring lights and a holo
    planet hovering above it, 22 x 22 x 34."""
    m = V.Model(22, 22, 34)
    L = KL.Lights()
    KI.disc_slab(m, 0, 0, 11, 0, 2, "gunmetal2")
    KI.disc_slab(m, 0, 0, 10, 2, 5, "gunmetal")
    KI.disc_slab(m, 0, 0, 11, 5, 6, "steel2", r0=9.0)
    KI.disc_slab(m, 0, 0, 7, 5, 7, "dark")
    KI.disc_layer(m, 0, 0, 5.5, 7, 6, "cyan")
    for k in range(10):
        a = k * math.tau / 10
        L.add(m, math.cos(a) * 10.0, math.sin(a) * 10.0, 5, "lamp_amber")
    for k in range(4):
        a = k * math.tau / 4 + 0.4
        K.vox(m, math.cos(a) * 9.4, math.sin(a) * 9.4, 3, "hazard")
    # the holo planet: a hollow shell of cyan/glass with bands and a ring
    x, y, z = m._grid()
    cz = 22.0
    d = np.sqrt(x ** 2 + y ** 2 + (z - cz) ** 2)
    shell = (d < 7.5) & (d > 6.2)
    band = (np.floor((z - cz + x * 0.4) / 2.0) % 3 == 0)
    m.g[shell & band] = M["cyan_dim"]
    m.g[shell & ~band & ((x + y + z) % 3 == 0)] = M["teal_glow_dim"]
    m.g[shell & band & ((x + z) % 5 == 0)] = M["cyan"]
    ring = (np.abs(z - cz - x * 0.15) < 0.6) & (np.sqrt(x ** 2 + y ** 2) > 9.0) & (np.sqrt(x ** 2 + y ** 2) < 10.4)
    m.g[ring & (m.g == 0)] = M["cyan"]
    # beam
    for zz in range(7, 14):
        if zz % 2:
            K.vox(m, 0.5, 0.5, zz, "cyan_dim")
    L.add(m, 0.5, -6.5, 22, "cyan")
    L.finish(m, beacon=False)
    return m


def build_arcade():
    """Arcade cabinet 10 x 8 x 22: violet/teal neon body, a bright game
    screen and control deck facing -y, marquee on top."""
    m = V.Model(10, 8, 22)
    L = KL.Lights()
    m.box(-5, -2, 0, 5, 4, 20, "umbra_black")
    m.box(-5, -2, 0, 5, -1, 8, "umbra_black2")
    for x0 in (-5, 4):
        m.box(x0, -2, 1, x0 + 1, 4, 20, "umbra_violet")
    m.box(-4, -4, 8, 4, -1, 10, "gunmetal")                  # control deck
    m.paint_top(K.rect_mask(m, -4, -4, 4, -1), "gunmetal2")
    K.vox(m, -2.5, -2.5, 10, "red_glow")
    K.vox(m, 1.5, -2.5, 10, "lamp_green")
    K.vox(m, 2.5, -2.5, 10, "lamp_blue")
    m.box(-4, -2, 10, 4, -1, 17, "dark")
    rows = ["..cc..", ".c..m.", "..gg..", "m....c", ".hhhh."]
    cmap = {"c": "helix_glow", "m": "red_glow", "g": "lamp_green", "h": "lamp_amber"}
    KI.pixel_face(m, -3, 16, rows, cmap, j=2)
    m.box(-5, -2, 17, 5, 3, 20, "umbra_violet")
    KI.face_cells(m, -4, 4, 18, 19, "helix_glow", j=2)
    m.box(-5, -2, 20, 5, 4, 22, "umbra_black2")
    L.add(m, 0.5, -1.5, 18, "helix_glow")
    L.add(m, -0.5, -1.5, 13, "helix_glow")
    L.finish(m, beacon=False)
    return m


def build_vending():
    """Vending machine 12 x 7 x 22: livery side panels, lit glass front
    with rows of packs, a pickup slot."""
    m = V.Model(12, 8, 22)
    L = KL.Lights()
    m.box(-6, -2, 0, 6, 4, 21, "gunmetal")
    m.box(-6, -2, 21, 6, 4, 22, "gunmetal2")
    for x0 in (-6, 5):
        m.box(x0, -3, 0, x0 + 1, 4, 21, "orange")
    m.box(-5, -3, 6, 5, -2, 20, "window_dim")
    rnd = random.Random(4)
    packs = ("red", "teal", "lamp_amber", "white", "orange2", "blue", "olive")
    for z in (8, 11, 14, 17):
        KI.face_cells(m, -5, 5, z - 1, z, "steel2", j=1)
        for x in range(-4, 4, 2):
            KI.face_cells(m, x, x + 1, z, z + 2, rnd.choice(packs), j=1)
    m.box(-5, -3, 2, 5, -2, 5, "dark")
    KI.face_cells(m, -3, 3, 3, 4, "gunmetal2", j=1)
    KI.face_cells(m, -5, 5, 20, 21, "lamp_amber", j=1)
    L.add(m, 0.5, -2.5, 20, "lamp_amber")
    L.add(m, -0.5, -2.5, 12, "window")
    L.finish(m, beacon=False)
    return m


def build_pillar():
    """Structural column 10 x 10 x 64: hazard-striped foot, gunmetal shaft
    with recessed amber light strips on the -y face, a flared cap."""
    m = V.Model(10, 10, 64)
    L = KL.Lights()
    m.box(-5, -5, 0, 5, 5, 6, "gunmetal2")
    for z in range(1, 6):
        X, Y = K.xy(m)
        ring = K.ring_of_rect(m, -5, -5, 5, 5)
        stripe = ((np.floor(X + Y + z) % 4) < 2) & ring
        m.g[stripe, z] = M["hazard"]
        m.g[ring & ~stripe, z] = M["hazard_k"]
    m.box(-4, -4, 6, 4, 4, 58, "gunmetal")
    m.box(-4, -4, 6, 4, -3, 58, "gunmetal2")
    for x in (-2, 1):
        m.box(x, -5, 10, x + 1, -4, 54, "lamp_amber")
    KI.face_cells(m, -4, 4, 30, 31, "orange", j=1)
    m.box(-5, -5, 58, 5, 5, 64, "gunmetal2")
    KI.face_cells(m, -5, 5, 60, 61, "lamp_amber")
    for z in (12, 52):
        L.add(m, -1.5, -4.5, z, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_bar():
    """Bar 56 x 16 x 26: back wall shelves of glowing bottles and a big
    amber light box, a long counter facing -y with brass rail and six stools."""
    m = V.Model(56, 16, 26)
    L = KL.Lights()
    rnd = random.Random(9)
    # back shelving (north)
    m.box(-28, 5, 0, 28, 8, 24, "gunmetal2")
    m.box(-27, 4, 2, 27, 5, 22, "dark")
    for z in (6, 11, 16):
        m.box(-27, 3, z - 1, 27, 5, z, "brass")
        for x in range(-26, 26, 2):
            if rnd.random() < 0.8:
                mat = rnd.choice(("lamp_amber", "window", "teal_glow_dim", "red_glow_dim", "lamp_green_dim", "ochre"))
                m.box(x, 3.5, z, x + 1, 4.5, z + rnd.randint(2, 4), mat)
    m.box(-28, 4, 20, 28, 8, 26, "orange")
    KI.face_cells(m, -24, 24, 21, 24, "lamp_amber", j=12)
    # back counter with taps
    m.box(-26, 1, 0, 26, 4, 7, "gunmetal")
    m.paint_top(K.rect_mask(m, -26, 1, 26, 4), "steel2")
    for x in (-12, -6, 0, 6, 12):
        m.box(x, 2, 7, x + 1, 3, 10, "brass")
    # front counter
    m.box(-26, -5, 0, 26, -2, 8, "gunmetal2")
    KI.face_cells(m, -26, 26, 1, 2, "lamp_amber", j=3)
    KI.face_cells(m, -25, 25, 3, 7, "rusty", j=3)
    for x in range(-24, 25, 6):
        KI.face_cells(m, x, x + 1, 3, 7, "brass", j=3)
    m.box(-27, -6, 8, 27, -1, 9, "brass")
    m.paint_top(K.rect_mask(m, -26, -5, 26, -2), "rust")
    for x in (-18, -4, 10):
        K.vox(m, x + 0.5, -3.5, 9, "lamp_amber")             # glasses
        K.vox(m, x + 3.5, -3.5, 9, "window")
    # stools
    for k, sx in enumerate(range(-20, 21, 8)):
        m.box(sx - 0.5, -8.5, 0, sx + 0.5, -7.5, 4, "steel2")
        KI.disc_slab(m, sx, -8, 1.6, 4, 5, "gunmetal")
        KI.disc_layer(m, sx, -8, 0, 1.6, 4, "orange2")
        m.anchor("seats", sx, -8)
    for x in (-20.5, 0.5, 20.5):
        L.add(m, x, 3.5, 22, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_mission_board():
    """Contract board 44 x 6 x 36 on two legs: dark frame, a grid of lit
    job cards (amber, cyan, one red for bounties), a header bar."""
    m = V.Model(44, 6, 36)
    L = KL.Lights()
    for x0 in (-20, 17):
        m.box(x0, -2, 0, x0 + 3, 2, 30, "gunmetal")
        m.box(x0 - 1, -3, 0, x0 + 4, 3, 2, "gunmetal2")
        K.hazard(m, K.rect_mask(m, x0 - 1, -3, x0 + 4, -2))
    m.box(-22, -1, 8, 22, 2, 34, "gunmetal2")
    m.box(-21, -2, 9, 21, -1, 31, "dark")
    rnd = random.Random(3)
    for r, z in enumerate((25, 19, 13)):
        for c, x in enumerate(range(-19, 19, 8)):
            mat = rnd.choice(("lamp_amber", "cyan_dim", "cyan_dim", "window_dim"))
            if r == 1 and c == 2:
                mat = "red_glow"
            KI.face_cells(m, x, x + 6, z, z + 4, mat, j=1)
            KI.face_cells(m, x + 1, x + 4, z + 2, z + 3, "dark", j=1)
    m.box(-22, -2, 31, 22, 2, 36, "orange")
    KI.face_cells(m, -18, 18, 32, 34, "lamp_amber", j=1)
    L.add(m, 0.5, -1.5, 33, "lamp_amber")
    L.add(m, -14.5, -1.5, 27, "cyan")
    L.add(m, 14.5, -1.5, 15, "cyan")
    L.finish(m, beacon=False)
    return m


def build_showroom_gate():
    """Grand arch 112 x 12 x 64 into the ship sales hall: twin pylons with
    amber light columns, glass doors with a lit seam, a deep header in the
    livery with a big chevron, hazard sill."""
    m = V.Model(112, 12, 64)
    L = KL.Lights()
    m.box(-56, -6, 0, 56, 6, 1, "gunmetal2")
    K.hazard(m, K.rect_mask(m, -48, -6, 48, -4))
    for x0 in (-56, 44):
        m.box(x0, -5, 0, x0 + 12, 5, 56, "gunmetal")
        m.box(x0 + 1, -6, 2, x0 + 11, -5, 54, "gunmetal2")
        m.box(x0 + 5, -6, 4, x0 + 7, -5, 52, "lamp_amber")
        KI.stripes(m, K.rect_mask(m, x0, -5, x0 + 12, 5), "hazard", "hazard_k", period=4, z=1)
    # doors
    m.box(-44, 1, 1, 44, 3, 44, "glass")
    m.box(-1, 1, 1, 1, 3, 44, "cyan")
    for x in (-30, -15, 15, 30):
        m.box(x, 1, 1, x + 1, 3, 44, "steel2")
    # header
    m.box(-56, -5, 44, 56, 5, 64, "orange")
    m.box(-50, -6, 46, 50, -5, 62, "dark")
    KI.face_cells(m, -48, 48, 47, 48, "lamp_amber")
    KI.face_cells(m, -48, 48, 60, 61, "lamp_amber")
    chev = ["....CC....", "...CCCC...", "..CC..CC..", ".CC....CC.", "CC......CC"]
    KI.pixel_face(m, -5, 58, chev, {"C": "cyan"}, j=0)
    for x in (-50.5, 50.5):
        L.add(m, x, -5.5, 30, "lamp_amber")
    L.add(m, 0.5, -5.5, 55, "cyan")
    L.finish(m, beacon=False)
    return m


def build_lift_floor():
    """Floor lift 32 x 24 x 60: the hangar lift's glass shaft in gunmetal
    with an amber header and amber chase lights (the hangar lift is cyan)."""
    m = C.build_lift()
    g = m.g
    swap = {"white": "gunmetal", "cyan_dim": "lamp_amber", "cyan": "lamp_amber", "lamp_blue": "lamp_amber"}
    old = g.copy()
    for a, b in swap.items():
        g[old == M[a]] = M[b]
    m.box(-15, -12, 54, 15, -11, 55, "orange")
    return m


def build_body_sit():
    """Seated body: thighs forward, shins down, torso and arms 3 voxels
    lower than standing (draw head, hair, helmet and torso layers at
    lift - 3 voxels). Suit panels orange (suit colour slot)."""
    s = dict(boot="gunmetal", shin="white2", thigh="orange", belt="gunmetal", torso="orange",
             arm="orange", hand="gunmetal", pad="white")
    m = C._model()
    for (y0, y1) in ((1, 3), (-3, -1)):
        m.box(-1, y0, 3, 4, y1, 5, s["thigh"])
        m.box(3, y0, 1, 5, y1, 4, s["shin"])
        m.box(3, y0, 0, 6, y1, 1, s["boot"])
    m.box(-2, -3, 4, 2, 3, 5, s["belt"])
    m.box(-2, -3, 5, 2, 3, 10, s["torso"])
    m.box(1, -1, 6, 2, 1, 9, "white2")
    m.box(-1, -1, 10, 1, 1, 11, "ivory2")
    for (y0, y1) in ((3, 4), (-4, -3)):
        m.box(-1, y0, 6, 1, y1, 10, s["arm"])
        m.box(1, y0, 5, 3, y1, 7, s["arm"])
        m.box(3, y0, 5, 4, y1, 6, s["hand"])
    for yy in ((-4, -3), (3, 4)):
        m.box(-1, yy[0], 9, 1, yy[1], 10, s["pad"])
    m.extra["facing"] = "+x"
    return m


def build_service_bay():
    """Service bay 96 x 8 x 24 set into a mezzanine facade (stands on the
    ground, top flush with the deck): hazard frame, a half-raised shutter,
    a lift bench with a drone on it, amber warning lights."""
    m = V.Model(96, 8, 24)
    L = KL.Lights()
    m.box(-48, -2, 0, 48, 4, 24, "gunmetal")
    m.box(-40, -2, 0, 40, 3, 20, "empty")
    m.box(-40, 3, 0, 40, 4, 20, "gunmetal2")
    m.box(-40, -2, 0, 40, 4, 1, "deck2")
    for x0 in (-44, 40):
        m.box(x0, -4, 0, x0 + 4, -2, 22, "gunmetal2")
        for z in range(0, 22):
            if (z // 2) % 2 == 0:
                m.box(x0, -4, z, x0 + 4, -3, z + 1, "hazard")
            else:
                m.box(x0, -4, z, x0 + 4, -3, z + 1, "hazard_k")
    m.box(-48, -4, 20, 48, 2, 24, "gunmetal2")
    KI.face_cells(m, -40, 40, 21, 22, "lamp_amber")
    for z in range(14, 20):                                  # half-raised shutter
        m.box(-40, -1, z, 40, 0, z + 1, "steel2" if z % 2 else "steel")
    m.box(-28, 0, 1, 28, 3, 4, "steel2")                    # lift bench
    m.box(-26, 0, 4, 26, 3, 5, "hazard")
    m.box(-10, 0, 5, 10, 3, 9, "white")                     # a drone on the bench
    m.box(-14, 0, 6, -10, 3, 7, "orange")
    m.box(10, 0, 6, 14, 3, 7, "orange")
    K.vox(m, 0.5, 0.5, 9, "cyan")
    m.box(30, 0, 1, 36, 3, 12, "gunmetal2")                 # tool cabinet
    KI.face_cells(m, 31, 35, 4, 11, "orange", j=2)
    for x in (-42.5, 42.5):
        L.add(m, x, -3.5, 23, "lamp_amber")
    L.add(m, 0.5, 1.5, 19, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def _food_base(m):
    KI.disc_slab(m, 0, 0, 3.6, 0, 1, "white2")


def build_food_bowl():
    """Noodle bowl 8 x 8 x 6 with chopsticks."""
    m = V.Model(8, 8, 7)
    KI.disc_slab(m, 0, 0, 3.4, 0, 1, "red2")
    KI.disc_slab(m, 0, 0, 3.8, 1, 4, "red")
    KI.disc_layer(m, 0, 0, 0, 3.0, 3, "ochre")
    K.vox(m, 1.5, 0.5, 4, "olive")
    K.vox(m, -1.5, -0.5, 4, "white")
    for z in range(3, 7):
        K.vox(m, -1.5 + (z - 3) * 0.6, 1.5, z, "rusty")
    return m


def build_food_cup():
    """Steaming cup 6 x 6 x 8."""
    m = V.Model(6, 6, 9)
    KI.disc_slab(m, 0, 0, 2.4, 0, 5, "white")
    KI.disc_layer(m, 0, 0, 0, 1.6, 4, "rusty")
    m.box(2, -1, 1, 3, 1, 4, "white2")
    KI.disc_slab(m, 0, 0, 2.5, 2, 3, "orange")
    for z, dx in ((6, 0), (7, 0.6), (8, -0.4)):
        K.vox(m, dx + 0.5, 0.5, z, "white2")
    return m


def build_food_burger():
    """Burger 8 x 8 x 6."""
    m = V.Model(8, 8, 7)
    KI.disc_slab(m, 0, 0, 3.2, 0, 1, "ochre")
    KI.disc_slab(m, 0, 0, 3.4, 1, 2, "rust")
    KI.disc_slab(m, 0, 0, 3.6, 2, 3, "olive")
    KI.disc_slab(m, 0, 0, 3.3, 3, 4, "opt_yellow")
    KI.disc_slab(m, 0, 0, 3.2, 4, 6, "ochre2")
    K.vox(m, 0.5, 0.5, 6, "ivory")
    return m


def build_food_box():
    """Ration box 10 x 8 x 5, lid open on hot food."""
    m = V.Model(10, 8, 6)
    m.box(-5, -3, 0, 5, 3, 3, "orange")
    m.box(-4, -2, 2, 4, 2, 3, "dark")
    m.box(-4, -2, 2, 0, 2, 3, "ochre")
    m.box(0, -2, 2, 4, 0, 3, "olive2")
    m.box(0, 0, 2, 4, 2, 3, "red2")
    m.box(-5, 3, 2, 5, 4, 6, "orange2")
    return m


def build_food_skewer():
    """Two grill skewers on a plate 10 x 6 x 4."""
    m = V.Model(10, 6, 5)
    m.box(-5, -3, 0, 5, 3, 1, "white2")
    for y in (-1, 1):
        m.box(-5, y, 1, 5, y + 1, 2, "steel2")
        for x in (-3, 0, 3):
            m.box(x - 1, y, 1, x + 1, y + 1, 3, "rust" if x else "olive")
    return m


def build_food_mug():
    """Glowing pint 6 x 6 x 9."""
    m = V.Model(6, 6, 10)
    KI.disc_slab(m, 0, 0, 2.4, 0, 7, "glass")
    KI.disc_slab(m, 0, 0, 1.8, 1, 6, "lamp_amber")
    KI.disc_slab(m, 0, 0, 2.4, 7, 9, "white")
    m.box(2, -1, 2, 3, 1, 6, "glass")
    return m


def _panels(m, a, b, seam="gunmetal2"):
    m.box(-8, -8, 0, 8, 8, 2, a)
    X, Y = K.xy(m)
    alt = ((np.floor((X + 8) / 8) + np.floor((Y + 8) / 8)) % 2) == 1
    m.paint_top(alt, b)
    seam_m = K.rect_mask(m, -8, -8, -7, 8) | K.rect_mask(m, -8, -8, 8, -7)
    m.g[seam_m, 1] = M[seam]
    return X, Y


def build_floor_plaza():
    """Atrium plaza tile: four 8x8 panels in two steel tones, dark seams,
    a bolt in each panel corner (reads warm under the amber lamps)."""
    m = V.Model(16, 16, 2)
    _panels(m, "steel2", "deck", seam="deck2")
    return m


def build_floor_walk():
    """Walkway tile: deck plating, one seam per joint, a faint centre
    groove (the lanes people walk along)."""
    m = V.Model(16, 16, 2)
    m.box(-8, -8, 0, 8, 8, 2, "deck")
    seam = K.rect_mask(m, -8, -8, -7, 8) | K.rect_mask(m, -8, -8, 8, -7)
    m.g[seam, 1] = M["deck2"]
    return m


def build_shopfront_low():
    """Low open shopfront for the atrium's front row (seen from behind by
    the camera, so it stays low): livery posts with amber lamps at both
    ends, a lit livery sill along the shop's edge, 112 x 12 x 14."""
    m = V.Model(112, 12, 14)
    L = KL.Lights()
    for x0 in (-56, 51):
        m.box(x0, -2, 0, x0 + 5, 2, 12, "orange")
        m.box(x0 + 1, -2, 2, x0 + 4, -1, 10, "gunmetal2")
        m.box(x0, -2, 12, x0 + 5, 2, 14, "gunmetal")
        L.add(m, x0 + 2.5, -1.5, 13, "lamp_amber")
    m.box(-51, -1, 0, 51, 1, 2, "gunmetal2")
    m.box(-51, -2, 1, 51, -1, 2, "orange2")
    for x in range(-44, 45, 22):
        L.add(m, x + 0.5, -1.5, 1, "lamp_amber")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_int_wayfinder": build_wayfinder,
    "vx_int_holo_globe": build_holo_globe,
    "vx_int_arcade": build_arcade,
    "vx_int_vending": build_vending,
    "vx_int_pillar": build_pillar,
    "vx_int_bar": build_bar,
    "vx_int_mission_board": build_mission_board,
    "vx_int_showroom_gate": build_showroom_gate,
    "vx_int_lift_floor": build_lift_floor,
    "vx_chr_body_sit": C._finish_person(build_body_sit, seed=77),
    "vx_int_service_bay": build_service_bay,
    "vx_int_food_bowl": build_food_bowl,
    "vx_int_food_cup": build_food_cup,
    "vx_int_food_burger": build_food_burger,
    "vx_int_food_box": build_food_box,
    "vx_int_food_skewer": build_food_skewer,
    "vx_int_food_mug": build_food_mug,
    "vx_int_floor_plaza": build_floor_plaza,
    "vx_int_floor_walk": build_floor_walk,
    "vx_int_shopfront_low": build_shopfront_low,
}

# v0.29 rough finish: worn, uneven floor plating with variants
KR.add_floor_variants(MODELS, "vx_int_floor_walk", build_floor_walk, 21, plates=0,
                      features=("hatch", "vent", "cable", "scuff"))
KR.add_floor_variants(MODELS, "vx_int_floor_plaza", build_floor_plaza, 23, plates=0, plain=1, features=("drain", "scuff"))


# task 5.7: the atrium plating in each regional hall kit (interior.py
# REGION_KITS: rusted Clan plate, Swarm resin, free-port navy)
import interior as _INT  # noqa: E402
_PLATING = [n for n in MODELS if n.startswith(("vx_int_floor_walk", "vx_int_floor_plaza"))]
for _kit, _swap in _INT.REGION_KITS.items():
    for _n in _PLATING:
        MODELS[_n + "_" + _kit] = _INT.recolour(MODELS[_n], {k: v for k, v in _swap.items() if k.startswith("floor")})


def resolve(a):
    if a in MODELS:
        return a
    for p in ("vx_int_", "vx_chr_", "vx_"):
        if p + a in MODELS:
            return p + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"],
              {k: len(v) for k, v in man["anchors"].items()})


if __name__ == "__main__":
    main()
