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
  vx_int_pillar         tall structural column, hazard foot, amber strips
  vx_int_bar            bar: counter facing -y, back shelf of lit bottles; "seats"
  vx_int_mission_board  big contract board on two legs
  vx_int_showroom_gate  grand arch into the ship sales hall
  vx_int_lift_floor     glass floor lift with a amber header (between levels)
  vx_int_service_bay    service bay set into a mezzanine facade
  vx_int_shopfront_low  low open front for the atrium's front row of shops
  vx_int_floor_plaza/_walk  atrium plaza and walkway floor tiles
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
import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


def build_wayfinder():
    """Pylon 14 x 6 x 40: dark sign face (-y) with four lit destination
    rows and arrow tabs, amber frame, livery cap, hazard foot."""
    m = F.Model(14, 6, 40)
    m.block(-7, -3, 0, 7, 3, 2, "gunmetal2", r=0.5)
    HB.stripes(m, HB.ring(m, -7, -3, 7, 3, 1), period=3)
    HB.face_stripes(m, -7, 7, 1, 2, -3, period=3)
    m.block(-6, -2, 2, 6, 2, 38, "gunmetal", r=0.5)
    m.block(-6, -2, 36.5, 6, 2, 40, "orange", r=0.5)
    m.box(-5, -2.5, 37.5, 5, -2, 38.5, "orange2")
    m.box(-5.5, -3, 5, 5.5, -2, 36.5, "steel2")
    m.box(-5, -3, 5.5, 5, -2.5, 36, "dark")
    m.box(-4.5, -3, 5.5, 4.5, -2.5, 6, "lamp_amber")
    m.box(-4.5, -3, 35.5, 4.5, -2.5, 36, "lamp_amber")
    for k, z in enumerate((30, 24, 18, 12)):
        lit = "window_dim" if k % 2 else "lamp_amber"
        m.box(-4.5, -3, z - 1.5, 4.5, -2.5, z - 1, "gunmetal2")               # a rule between two rows
        for x0, x1, dz in ((-4, -1.5, 1.5), (-1, 1, 1.5), (-4, -0.5, 0)):      # two lines of words
            m.box(x0, -3, z + dz, x1, -2.5, z + dz + 1, lit)
        for q in range(3):                                                     # an arrow
            m.box(2 + q * 0.5, -3, z + q * 0.5, 2.5 + q * 0.5, -2.5, z + 2.5 - q * 0.5, "cyan")
    for x in (-6.5, 5.5):
        m.box(x, -2.5, 4, x + 1, -1.5, 37, "steel2")
        HB.dots(m, [(x + 0.25, -2.5, z) for z in (6, 20, 34)], "steel")
    m.anchor("lights", -0.5, -2.5)
    m.anchor("lights", 0.5, -2.5)
    return m


def build_holo_globe():
    """Projector plinth (diameter 22) with amber ring lights and a holo
    planet hovering above it, 22 x 22 x 34. room_moves.py turns the planet."""
    m = F.Model(22, 22, 34)
    m.soft = False
    HB.disc(m, 0, 0, 11, 0, 1, "gunmetal2")
    HB.disc(m, 0, 0, 10.5, 1, 1.5, "gunmetal")
    HB.disc(m, 0, 0, 9.5, 1.5, 4.5, "gunmetal")
    HB.disc(m, 0, 0, 10, 2, 2.5, "gunmetal2")
    HB.disc(m, 0, 0, 10.5, 4.5, 5, "gunmetal2")
    HB.disc(m, 0, 0, 11, 5, 5.5, "steel2")
    HB.disc(m, 0, 0, 10.5, 5.5, 6, "steel2", r0=8.5)
    HB.disc(m, 0, 0, 8, 5, 6, "dark")
    HB.disc(m, 0, 0, 7, 6, 6.5, "gunmetal2", r0=3)
    HB.disc(m, 0, 0, 6.6, 6, 7, "cyan", r0=5.6)
    HB.disc(m, 0, 0, 2, 5, 6.5, "cyan_dim")
    for k in range(12):                                       # the emitters round the lens
        a = k * math.tau / 12
        m.box(math.cos(a) * 4.3 - 0.5, math.sin(a) * 4.3 - 0.5, 6, math.cos(a) * 4.3 + 0.5, math.sin(a) * 4.3 + 0.5, 7, "steel2")
    for k in range(10):
        a = k * math.tau / 10
        x, y = math.cos(a) * 9.6, math.sin(a) * 9.6
        m.box(x - 0.75, y - 0.75, 5.5, x + 0.75, y + 0.75, 6, "lamp_amber")
        m.anchor("lights", x, y)
    for k in range(20):
        a = (k + 0.5) * math.tau / 20
        m.box(math.cos(a) * 9.4 - 0.5, math.sin(a) * 9.4 - 0.5, 2.5, math.cos(a) * 9.4 + 0.5, math.sin(a) * 9.4 + 0.5, 4, "hazard" if k % 5 == 0 else "gunmetal2")
    # the holo planet: a hollow shell drawn in scan lines, its land denser than its sea, and a ring
    x, y, z = m._grid()
    cz = 22.0
    d = np.sqrt(x ** 2 + y ** 2 + (z - cz) ** 2)
    shell = (d < 7.5) & (d > 6.8)
    land = F.noise3(m.g.shape, 7, 5) > 0.52
    line = np.mod(z, 1.0) < 0.5
    m.fill(shell & land, "cyan_dim")
    m.fill(shell & land & line & (F.noise3(m.g.shape, 4, 8) > 0.62), "cyan")
    m.fill(shell & ~land & line, "teal_glow_dim")
    lon = np.abs(np.mod(np.arctan2(y, x) / (math.tau / 12), 1.0) - 0.5) * (math.tau / 12) * np.hypot(x, y)
    m.fill(shell & ~land & (lon < 0.3), "teal_glow_dim")
    q = np.hypot(x, y)
    tilt = np.abs(z - cz - x * 0.15)
    m.fill((tilt < 0.3) & (q > 9.0) & (q < 10.4), "cyan", only_empty=True)
    m.fill((tilt < 0.3) & (q > 10.6) & (q < 10.95), "cyan_dim", only_empty=True)
    for k in range(7):                                        # the beam
        zz = 7 + k
        HB.disc(m, 0, 0, 0.6 + k * 0.32, zz, zz + 0.5, "cyan_dim", r0=max(0.0, 0.1 + k * 0.32))
    m.anchor("lights", 0.5, -6.5)
    return m


def build_pillar():
    """Structural column 10 x 10 x 64: hazard-striped foot, gunmetal shaft
    with recessed amber light strips on the -y face, a flared cap."""
    m = F.Model(10, 10, 64)
    m.block(-5, -5, 0, 5, 5, 6, "gunmetal2", r=1, top="steel2")
    X, Y, Z = m._grid()
    foot = (Z > 1) & (Z < 5) & ((np.abs(X) > 4.5) | (np.abs(Y) > 4.5))
    s = np.mod(X + Y + Z, 4) < 2
    m.fill(foot & s, "hazard", only_solid=True)
    m.fill(foot & ~s, "hazard_k", only_solid=True)
    m.block(-4, -4, 6, 4, 4, 58, "gunmetal", r=1)
    m.box(-3, -4.5, 8, 3, -4, 56, "gunmetal2")
    for x in (-2, 1):                                        # two light strips in their channels
        m.box(x - 0.5, -4.5, 9.5, x + 1.5, -4, 54.5, "dark")
        m.box(x, -4.5, 10, x + 1, -4, 54, "lamp_amber")
        for z in (21, 43):
            m.box(x - 0.5, -4.5, z, x + 1.5, -4, z + 0.5, "gunmetal2")
    for sx in (-1, 1):                                       # the side plates, bolted
        for z0, z1 in ((8, 28), (32, 56)):
            m.box(sx * 4 - 0.5, -2.5, z0, sx * 4 + 0.5, 2.5, z1, "gunmetal2")
        HB.dots(m, [(sx * 3.5 - 0.25, -4, z) for z in (8, 18, 27, 33, 44, 55)], "steel2")
    m.block(-4.5, -4.5, 29, 4.5, 4.5, 32, "gunmetal2", r=1)
    m.block(-5, -5, 30, 5, 5, 31, "orange", r=1)
    m.block(-4.5, -4.5, 57, 4.5, 4.5, 58, "steel2", r=1)
    m.block(-5, -5, 58, 5, 5, 64, "gunmetal2", r=1)
    m.box(-4, -5, 60, 4, -4.5, 61, "lamp_amber")
    m.box(-4, -5, 62.5, 4, -4.5, 63, "gunmetal")
    for _z in (12, 52):
        m.anchor("lights", -1.5, -4.5)
    return m


def _bottle(m, x, y, z, h, mat, stout=False):
    r = 0.85 if stout else 0.7
    HB.disc(m, x, y, r, z, z + h * 0.62, mat)
    HB.disc(m, x, y, 0.45, z + h * 0.62, z + h, mat)
    m.box(x - 0.25, y - 0.25, z + h - 0.5, x + 0.25, y + 0.25, z + h, "brass")
    m.box(x - 0.5, y - r - 0.1, z + 0.5, x + 0.5, y - 0.4, z + 1, "ivory2")


def build_bar():
    """Bar 56 x 16 x 26: back wall shelves of glowing bottles and a big
    amber light box, a long counter facing -y with brass rail and six stools."""
    m = F.Model(56, 16, 26)
    rnd = random.Random(9)
    # back shelving (north)
    m.box(-28, 5, 0, 28, 8, 24, "gunmetal2")
    m.box(-27, 5, 2, 27, 6, 20, "dark")
    for x in (-27.5, -14, -0.25, 13.5, 27):                  # uprights
        m.box(x, 3.5, 2, x + 0.5, 5, 20, "gunmetal")
    for z in (6, 11, 16):
        m.box(-27, 3, z - 1, 27, 5, z - 0.5, "brass")
        m.box(-27, 3, z - 0.5, 27, 3.5, z, "gold2")          # a rail that keeps them on it
        m.box(-27, 4.5, z - 0.5, 27, 5, z, "window_dim")     # lit from behind
        for k in range(30):
            x = -26 + k * 1.8
            if rnd.random() < 0.86:
                mat = rnd.choice(("lamp_amber", "window", "teal_glow_dim", "red_glow_dim", "lamp_green_dim", "ochre"))
                _bottle(m, x, 4.25, z - 0.5, rnd.choice((2.5, 3, 3.5, 4)), mat, rnd.random() < 0.3)
    m.box(-28, 4, 20, 28, 8, 26, "orange")
    m.box(-25, 3.5, 20.5, 25, 4, 25, "orange2")
    m.box(-24, 3.5, 21, 24, 4, 24, "lamp_amber")             # the light box, in panes
    for x in range(-18, 24, 6):
        m.box(x - 0.25, 3.5, 21, x + 0.25, 4, 24, "orange2")
    # back counter with taps
    m.box(-26, 1, 0, 26, 4, 6.5, "gunmetal")
    m.box(-26, 1, 6.5, 26, 4, 7, "steel2")
    for x in (-12, -6, 0, 6, 12):
        HB.disc(m, x + 0.5, 2.5, 0.6, 7, 10, "brass")
        m.box(x, 1, 9, x + 1, 2.5, 9.5, "gold2")
        m.box(x + 0.25, 2, 10, x + 0.75, 3, 11.5, rnd.choice(("war_red", "ivory", "teal2")))
    # front counter
    m.box(-26, -4.5, 0, 26, -2, 8, "gunmetal2")
    m.box(-25.5, -5, 0.5, 25.5, -4.5, 1.5, "lamp_amber")
    X, Y, Z = m._grid()
    front = (np.abs(X) < 25) & (Y > -5) & (Y < -4.5) & (Z > 2.5) & (Z < 7.5)
    m.fill(front, "rusty")
    m.fill(front & (np.mod(X, 6) > 0.75) & (np.mod(X, 6) < 5.25) & (Z > 3) & (Z < 7), "rust2")     # framed panels
    m.fill(front & (np.mod(X, 6) > 1.25) & (np.mod(X, 6) < 4.75) & (Z > 3.5) & (Z < 6.5), "rusty")
    for x in range(-24, 25, 6):
        m.box(x - 0.25, -5, 2.5, x + 0.25, -4.5, 7.5, "brass")
    m.bar((-26, -5.75, 2.2), (26, -5.75, 2.2), 0.45, "brass")            # the foot rail
    for x in (-24, -8, 8, 24):
        m.box(x - 0.25, -5.5, 2, x + 0.25, -4.5, 2.5, "gold2")
    m.box(-27, -6, 8, 27, -1, 9, "brass")
    m.box(-26.5, -5.5, 8.5, 26.5, -1.5, 9, "rust")
    for y, x0, x1 in ((-4.5, -22, -2), (-3, 3, 24), (-2, -18, 5)):       # the grain of its top
        m.box(x0, y, 8.5, x1, y + 0.5, 9, "rusty")
    for x in (-18, -4, 10):                                  # glasses
        for dx, mat in ((0.5, "lamp_amber"), (3.5, "window")):
            HB.disc(m, x + dx, -3.5, 0.8, 9, 10, mat)
            HB.disc(m, x + dx, -3.5, 0.8, 10, 10.5, "solar_line", r0=0.45)
    # stools
    for sx in range(-20, 21, 8):
        HB.disc(m, sx, -8 + 1.1, 1.1, 0, 0.5, "gunmetal")
        HB.disc(m, sx, -8 + 0.9, 0.5, 0.5, 4, "steel2")
        HB.disc(m, sx, -8 + 1.5, 1.5, 4, 4.5, "gunmetal")
        HB.disc(m, sx, -8 + 1.5, 1.3, 4.5, 5, "orange2")
        m.anchor("seats", sx, -8)
    for x in (-20.5, 0.5, 20.5):
        m.anchor("lights", x, 3.5)
    return m


def build_mission_board():
    """Contract board 44 x 6 x 36 on two legs: dark frame, a grid of lit
    job cards (amber, cyan, one red for bounties), a header bar."""
    m = F.Model(44, 6, 36)
    for x0 in (-20, 17):
        m.block(x0 - 1, -3, 0, x0 + 4, 3, 1.5, "gunmetal2", r=0.5)
        HB.stripes(m, HB.rect(m, x0 - 1, -3, x0 + 4, -2), period=2)
        HB.face_stripes(m, x0 - 1, x0 + 4, 0.5, 1.5, -3, period=2)
        m.block(x0, -2, 1.5, x0 + 3, 2, 30, "gunmetal", r=0.5)
        m.box(x0 + 1, -2, 2.5, x0 + 2, -1.5, 8, "gunmetal2")
    m.box(-22, -1, 8, 22, 2, 34, "gunmetal2")
    m.box(-21.5, -1.5, 8.5, 21.5, -1, 31, "steel2")
    m.box(-21, -2, 9, 21, -1, 31, 0)
    m.box(-21, -1.5, 9, 21, -1, 31, "dark")
    rnd = random.Random(3)
    for r, z in enumerate((25, 19, 13)):
        for c, x in enumerate(range(-19, 19, 8)):
            mat = rnd.choice(("lamp_amber", "cyan_dim", "cyan_dim", "window_dim"))
            if r == 1 and c == 2:
                mat = "red_glow"
            m.box(x - 0.5, -1.5, z - 1, x + 6.5, -1, z + 4.5, "gunmetal2")       # the card's holder
            m.box(x, -2, z - 0.5, x + 6, -1.5, z + 4, mat)
            m.box(x + 0.5, -2, z + 1.5, x + 2.5, -1.5, z + 3.5, "dark")           # its picture and two lines
            m.box(x + 1, -2, z + 2, x + 2, -1.5, z + 3, mat)
            m.box(x + 3, -2, z + 3, x + 5.5, -1.5, z + 3.5, "dark")
            m.box(x + 3, -2, z + 2, x + 4.5, -1.5, z + 2.5, "dark")
            m.box(x + 0.5, -2, z + 0.5, x + 5, -1.5, z + 1, "dark")
    m.box(-22, -2, 31, 22, 2, 36, "orange")
    m.box(-19, -2.5, 31.5, 19, -2, 34.5, "orange2")
    m.box(-18, -2.5, 32, 18, -2, 34, "lamp_amber")
    for x in range(-15, 18, 3):
        m.box(x - 0.25, -2.5, 32, x + 0.25, -2, 34, "window_dim")
    HB.dots(m, [(x, -2.5, 33) for x in (-21, 20.5)], "steel")
    m.anchor("lights", 0.5, -1.5)
    m.anchor("lights", -14.5, -1.5)
    m.anchor("lights", 14.5, -1.5)
    return m


def build_showroom_gate():
    """Grand arch 112 x 12 x 64 into the ship sales hall: twin pylons with
    amber light columns, glass doors with a lit seam, a deep header in the
    livery with a big chevron, hazard sill."""
    m = F.Model(112, 12, 64)
    m.soft = False
    m.box(-56, -6, 0, 56, 6, 1, "gunmetal2")
    HB.stripes(m, HB.rect(m, -48, -6, 48, -4), period=4)
    for x0 in (-56, 44):
        m.box(x0, -5, 0, x0 + 12, 5, 56, "gunmetal")
        m.box(x0 + 1, -5.5, 2, x0 + 11, -5, 54, "gunmetal2")
        for z0, z1 in ((3, 15), (16, 33), (34, 53)):         # plates either side of the light
            for a, b in ((1.5, 4), (8, 10.5)):
                m.box(x0 + a, -6, z0, x0 + b, -5.5, z1, "gunmetal")
                HB.dots(m, [(x0 + a + 0.25, -6, z0 + 0.5), (x0 + b - 0.75, -6, z1 - 1)], "steel2")
        m.box(x0 + 4.5, -6, 3.5, x0 + 7.5, -5.5, 52.5, "dark")
        m.box(x0 + 5, -6, 4, x0 + 7, -5.5, 52, "lamp_amber")
        for z in (15.5, 33.5):
            m.box(x0 + 4.5, -6, z, x0 + 7.5, -5.5, z + 0.5, "steel2")
        HB.face_stripes(m, x0, x0 + 12, 0.5, 2, -5.5, period=3)
        HB.face_stripes(m, x0, x0 + 12, 1, 2, -5, period=3)
    # doors
    m.box(-44, 1, 1, 44, 3, 44, "glass")
    X, Y, Z = m._grid()
    pane = (np.abs(X) < 44) & (Y > 1) & (Y < 1.5) & (Z > 3) & (Z < 42)
    m.fill(pane & (np.mod(X - Z * 0.6, 30) < 1.0), "solar_line")          # light caught in the glass
    m.fill(pane & (np.mod(X - Z * 0.6 - 2.5, 30) < 0.5), "solar_line")
    for z in (1, 21, 43):
        m.box(-44, 0.5, z, 44, 3, z + 1, "steel2")
    for x in (-30, -15, 14, 29):
        m.box(x, 0.5, 1, x + 1, 3, 44, "steel2")
    m.box(-1.5, 0.5, 1, 1.5, 3, 44, "steel2")
    m.box(-0.5, 0.5, 1, 0.5, 3, 44, "cyan")
    for x in (-3.5, 2.5):                                    # long handles
        m.box(x, 0, 15, x + 1, 0.5, 29, "steel")
    # header
    m.box(-56, -5, 44, 56, 5, 64, "orange")
    m.box(-56, -5.5, 44, 56, -5, 45, "orange2")
    m.box(-56, -5.5, 63, 56, -5, 64, "orange2")
    m.box(-50.5, -6, 45.5, 50.5, -5, 62.5, "steel2")
    m.box(-50, -6, 46, 50, -5.5, 62, "dark")
    for z in (47, 60):
        m.box(-48, -6, z, 48, -5.5, z + 1, "lamp_amber")
    for q in range(5):                                       # the chevron, in two strokes
        for dz, mat in ((0, "cyan"), (-3, "cyan_dim")):
            for s in (-1, 1):
                x = s * q * 1.5
                m.box(x - 1, -6, 57 - q + dz, x + 1, -5.5, 58 - q + dz, mat)
    for x0 in (-46, 12):                                     # louvres either side of it
        for x in range(0, 34, 2):
            m.box(x0 + x, -6, 50, x0 + x + 1, -5.5, 58, "gunmetal2")
    for x in (-50.5, 50.5):
        m.anchor("lights", x, -5.5)
    m.anchor("lights", 0.5, -5.5)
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


def build_service_bay():
    """Service bay 96 x 8 x 24 set into a mezzanine facade (stands on the
    ground, top flush with the deck): hazard frame, a half-raised shutter,
    a lift bench with a drone on it, amber warning lights."""
    m = F.Model(96, 8, 24)
    m.soft = False
    m.box(-48, -2, 0, 48, 4, 24, "gunmetal")
    m.box(-40, -2, 0, 40, 3, 20, 0)
    m.box(-40, 3, 0, 40, 4, 20, "gunmetal2")
    for x in range(-38, 39, 7):                              # ribs of the back wall, a dim pipe along it
        m.box(x, 2.5, 1, x + 0.5, 3, 20, "gunmetal")
    m.bar((-40, 2.5, 11.5), (40, 2.5, 11.5), 0.5, "copper")
    m.box(-40, -2, 0, 40, 4, 1, "deck2")
    for x0 in (-44, 40):
        m.box(x0, -4, 0, x0 + 4, -2, 22, "gunmetal2")
        HB.face_stripes(m, x0 + 0.5, x0 + 3.5, 0.5, 20, -4, period=4)
    for x0 in (-48, 44):                                     # side plates
        HB.panel(m, x0 + 0.5, x0 + 3.5, 2, 10, -2, "gunmetal2")
        HB.panel(m, x0 + 0.5, x0 + 3.5, 11, 19, -2, "gunmetal2")
        HB.screws(m, x0 + 0.5, x0 + 3.5, 2, 10, -2.5, "steel2")
    m.box(-48, -4, 20, 48, 2, 24, "gunmetal2")
    m.box(-40, -4, 21, 40, -3.5, 22, "lamp_amber")
    for x in range(-32, 40, 8):
        m.box(x - 0.25, -4, 21, x + 0.25, -3.5, 22, "dark")
    m.box(-48, -4, 23.5, 48, -3.5, 24, "steel2")
    for k in range(6):                                       # half-raised shutter
        z = 14 + k
        m.box(-40, -1, z, 40, 0, z + 1, "steel")
        m.box(-40, -1, z, 40, 0, z + 0.5, "steel2")
        m.box(-40, -1, z, 40, -0.5, z + 0.5, 0)
    m.box(-40, -1.5, 13, 40, 0, 14, "gunmetal2")
    HB.face_stripes(m, -40, 40, 13, 14, -1.5, period=3)
    m.box(-28, 0, 1, 28, 3, 2, "gunmetal2")                  # lift bench on its two scissors
    for x in (-18, 18):
        m.bar((x - 5, 0.7, 1.5), (x + 5, 0.7, 3.6), 0.4, "steel2")
        m.bar((x + 5, 0.7, 1.5), (x - 5, 0.7, 3.6), 0.4, "steel")
    m.box(-28, 0, 3.5, 28, 3, 4.5, "steel2")
    HB.face_stripes(m, -28, 28, 3.5, 4.5, 0, period=3)
    m.box(-27, 0.5, 4.5, 27, 3, 5, "gunmetal")
    m.ellipsoid((0, 1.5, 7), (10.5, 1.6, 2.3), "white")     # a drone on the bench
    m.box(-9, 0, 6, 9, 1, 6.5, "white2")
    m.box(-3, 0, 7, 3, 0.5, 8, "gunmetal2")
    for s in (-1, 1):
        m.box(s * 12 - 2, 0, 6, s * 12 + 2, 3, 7, "orange")
        HB.disc(m, s * 13, 1.5, 1.4, 7, 7.5, "steel2")
        m.box(s * 13 - 3, 1, 7.5, s * 13 + 3, 2, 8, "bare_metal")
    m.dot(0.5, 0.5, 9.3, "cyan", 0.6)
    m.box(30, 0, 1, 36, 3, 12, "gunmetal2")                  # tool cabinet
    for z in (2, 4, 6, 8, 10):
        m.box(30.5, -0.5, z, 35.5, 0, z + 1.5, "orange")
        m.box(32, -0.5, z + 0.5, 34, 0, z + 1, "steel2")
    m.box(-37, 1, 1, -32, 3, 7, "red2")                      # an oil drum rack
    for x in (-36, -33.5):
        HB.wheel(m, x + 0.4, 3, 1.1, 0.5, 1, "steel2")
        HB.wheel(m, x + 0.4, 5.6, 1.1, 0.5, 1, "ochre")
    for x in (-42.5, 42.5):
        m.box(x - 1, -3.5, 23, x + 1, -1.5, 24, "lamp_amber")
        m.anchor("lights", x, -3.5)
    m.anchor("lights", 0.5, 1.5)
    return m


def _panels(m, a, b, seam="gunmetal2"):
    """Four 8x8 plates in two tones, a groove round each and a screw in its corners."""
    m.box(-8, -8, 0, 8, 8, 2, a)
    X, Y = HB.xy(m)
    alt = np.mod(np.floor((X + 8) / 8) + np.floor((Y + 8) / 8), 2) == 1
    m.paint_top(alt, b)
    lu, lv = np.mod(X + 8, 8), np.mod(Y + 8, 8)
    outer = HB.rect(m, -8, -8, -7.5, 8) | HB.rect(m, -8, -8, 8, -7.5)
    m.paint_top(((lu < 0.5) | (lv < 0.5)) & ~outer, b if a == "steel2" else seam, 0.5)
    m.paint_top(outer, seam, 0.5)
    at = [p + q for p in (-8, 0) for q in (1.5, 6.5)]
    HB.dots(m, [(x, y, 1.5) for x in at for y in at], seam)
    return X, Y


def build_floor_plaza():
    """Atrium plaza tile: four 8x8 panels in two steel tones, dark seams,
    a bolt in each panel corner (reads warm under the amber lamps)."""
    m = HB.tile()
    _panels(m, "steel2", "deck", seam="deck2")
    return m


def build_floor_walk():
    """Walkway tile: deck plating, one fine seam per joint and a screw in two
    corners (the lanes people walk along)."""
    m = HB.tile()
    m.box(-8, -8, 0, 8, 8, 2, "deck")
    m.paint_top(HB.rect(m, -8, -8, -7.5, 8) | HB.rect(m, -8, -8, 8, -7.5), "deck2", 0.5)
    HB.dots(m, [(-6.5, 6, 1.5), (6, -6.5, 1.5)], "deck2")
    return m


def build_shopfront_low():
    """Low open shopfront for the atrium's front row (seen from behind by
    the camera, so it stays low): livery posts with amber lamps at both
    ends, a lit livery sill along the shop's edge, 112 x 12 x 14."""
    m = F.Model(112, 12, 14)
    m.soft = False
    for x0 in (-56, 51):
        m.block(x0, -2, 0, x0 + 5, 2, 12, "orange", r=0.5)
        m.box(x0, -2, 0, x0 + 5, 2, 1, "gunmetal2")
        m.box(x0 + 1, -2, 2, x0 + 4, -1.5, 10, "gunmetal2")
        for z in (3, 5, 7):
            m.box(x0 + 1.5, -2, z, x0 + 3.5, -1.5, z + 1, "dark")
        m.box(x0 + 0.5, -2, 10.5, x0 + 4.5, -1.5, 11, "orange2")
        m.block(x0, -2, 12, x0 + 5, 2, 13, "gunmetal", r=0.5)
        m.block(x0 + 1, -1.5, 13, x0 + 4, 1.5, 14, "lamp_amber", r=0.5)
        m.anchor("lights", x0 + 2.5, -1.5)
    m.box(-51, -1, 0, 51, 1, 1.5, "gunmetal2")
    m.box(-51, -0.5, 1.5, 51, 0.5, 2, "steel2")
    m.box(-51, -2, 0, 51, -1, 1, "gunmetal2")
    m.box(-51, -2, 1, 51, -1, 2, "orange2")
    for x in range(-44, 45, 22):
        m.box(x - 1, -2, 1, x + 2, -1, 2, "gunmetal")
        m.box(x - 0.5, -2, 1, x + 1.5, -1, 2, "lamp_amber")
        m.anchor("lights", x + 0.5, -1.5)
    return m


MODELS = {
    "vx_int_wayfinder": build_wayfinder,
    "vx_int_holo_globe": build_holo_globe,
    "vx_int_pillar": build_pillar,
    "vx_int_bar": build_bar,
    "vx_int_mission_board": build_mission_board,
    "vx_int_showroom_gate": build_showroom_gate,
    "vx_int_lift_floor": build_lift_floor,
    "vx_int_service_bay": build_service_bay,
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
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
