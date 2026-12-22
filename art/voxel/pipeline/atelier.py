"""Galaxy at Large: ATELIER kit, the furniture of the hub base
(stations/home_base.gd, v0.178 cosy pass). White panels and soft light,
warm wood, cream fabric and plants: a home that feels lived in, with the
holo mission table at its heart.

Run from the repo root:
    python3 art/voxel/pipeline/atelier.py [names...] [--fast]

Every model here is built at twice the world's voxel resolution: a deck
tile is 32 x 32 fine voxels and the manifest's "fine": 0.5 makes the game
draw it at half scale (as guns.py and suits.py do). x = east, +y voxel =
NORTH, z = up; the camera sees top faces and SOUTH (-y) faces, so every
piece is built facing south and turned with `turn()` for the other ways.
Orange paint (materials 3, 4) takes the room's accent colour in the game.

vx_at_holo_table   the hub's holo mission table: a white drum on a dark
                   plinth, a ring of glass console panels round the rim and
                   the emitter disc the game projects the galaxy from
vx_at_console      standing holo console (base planner, galaxy map)
vx_at_chair_e/_w/_n  armchair facing east / west / north: oat fabric, a cushion
vx_at_lamp         arc floor lamp with a warm glowing shade
vx_at_plant        tall white vase with a leafy plant
vx_at_rug          oval rug (drawn under everything)
vx_at_sofa_w/_n    three-seat sofa facing west / north, a throw over one arm
vx_at_coffee       low oval coffee table: books, a mug, a little plant
vx_at_bed          double bed against a north wall with nightstands and
                   their lamps; vx_at_bed_sleep has you asleep in it
vx_at_kitchen      kitchen run against a north wall: fridge, counters,
                   sink, hob and oven, upper cupboards lit beneath
vx_at_dining       round dining table for four, a fruit bowl and a candle
vx_at_wardrobe_e   wardrobe with a full-length mirror, facing east
vx_at_workbench    (v0.181 workshop) a white bench against a north wall,
                   a lit pegboard of tools over it, a parts tray
vx_at_projector    the workshop's hologram projector: a low oval drum, a dark
                   glass well with a stepped lens, a key deck in front
vx_at_paint_arm_e/_w  robot paint arm on a round white base, its spray
                   head held out east / west
vx_at_paint_rack   shelves of paint tins in every colour, against a north wall
vx_at_tool_cart    rolling tool cart: drawers, a toolbox, a cable reel
(v0.184 the warm pass: the south wing in natural wood, more to live with)
vx_at_floor_wood   a deck tile of warm wooden planks (normal voxels)
(the wooden walls of the south wing are in walls.py)
vx_at_bookshelf    tall wooden bookcase against a north wall: books, a
                   little plant, a model ship, a lamp
vx_at_tree         an indoor olive tree in a big wooden planter
vx_at_planter      a long wooden planter of ferns and flowers
vx_at_aquarium     a lit fish tank on a wooden cabinet
vx_at_hearth       a dark hearth with a long bed of flame under a wooden mantel
vx_at_media        a low console with its holo screen up, against a sofa's view
vx_at_music        a music deck on a low console, to stand along a sofa's back
vx_at_side         a round side table with a glowing lamp, between two chairs
vx_at_beanbag      a big soft floor cushion and a knitted pouf
vx_at_telescope    a white telescope on a powered mount
vx_at_ship_case    a model of your first ship under a glass case
vx_at_art          a framed nebula painting (hung on a back wall)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
def model(sx, sy, sz):
    m = V.Model(sx, sy, sz)
    m.extra["fine"] = 0.5
    return m


def turn(m, k):
    """Turn a south-facing model: k=1 east, 2 north, 3 west."""
    if k % 4 == 0:
        return m
    g = np.rot90(m.g, k, axes=(0, 1)).copy()
    t = model(g.shape[0], g.shape[1], g.shape[2])
    t.g = g
    return t


def rr_mask(m, x0, y0, x1, y1, r):
    """Rounded rectangle columns (corner radius r)."""
    X, Y = K.xy(m)
    cx = np.clip(X, x0 + r, x1 - r)
    cy = np.clip(Y, y0 + r, y1 - r)
    return (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (np.hypot(X - cx, Y - cy) <= r)


def slab(m, mask2d, z0, z1, mat):
    m.g[mask2d, int(z0):int(z1)] = KI.mat_id(mat)


def cushion(m, x0, y0, x1, y1, z0, z1, mat, seam=None):
    """A soft block: rounded corners, the top edge rolled off."""
    slab(m, rr_mask(m, x0, y0, x1, y1, 2.5), z0, z1 - 1, mat)
    slab(m, rr_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1, 2.0), z1 - 1, z1, mat)
    if seam:
        m.g[K.ring_of_rect(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1) & (m.g[:, :, z1 - 1] != 0), z1 - 1] = M[seam]


def leaves(m, blobs, seed, mats=("leaf1", "leaf2", "leaf3"), holes=0.2):
    """Leafy clusters: ellipsoids broken up, three greens, a lit top."""
    for (c, r) in blobs:
        m.ellipsoid(c, r, mats[0], only_empty=True)
    x, y, z = m._grid()
    leaf = m.g == M[mats[0]]
    noise = np.random.RandomState(seed).rand(*m.g.shape)
    m.g[leaf & (noise < holes)] = 0
    leaf = m.g == M[mats[0]]
    m.g[leaf & (noise > 0.7)] = M[mats[1]]
    h = m.heights()
    top = np.random.RandomState(seed + 1).rand(m.sx, m.sy) < 0.4
    for (i, j) in zip(*np.nonzero(top & (h > 0))):
        if m.g[i, j, h[i, j] - 1] in (M[mats[0]], M[mats[1]]):
            m.g[i, j, h[i, j] - 1] = M[mats[2]]


# ------------------------------------------------------------ the hub


def build_holo_table():
    """The holo mission table, 3.75 tiles across: a dark plinth with a light
    ring, a white drum with light slits, a thick white rim of console
    panels and the glass emitter disc with its rings and lens."""
    R = 60
    m = model(2 * R + 4, 2 * R + 4, 26)
    x, y, z = m._grid()
    r = np.hypot(x, y)
    ang = np.degrees(np.arctan2(y, x)) % 360
    # plinth, its light ring and a white lip
    m.fill((r < 44) & (z < 3), "umbra_black")
    m.fill((r >= 41) & (r < 43) & (z >= 1) & (z < 2), "cyan")
    m.fill((r >= 43) & (r < 44) & (z < 1), "helix_white2")
    # drum: white, tapering out to the rim, vertical light slits
    for k in range(3, 14):
        rad = 30 + (k - 3) * 0.9
        m.fill((r < rad) & (z >= k) & (z < k + 1), "helix_white2")
    slit = (np.abs(((ang + 7.5) % 30) - 7.5) < 1.6) & (r > 26) & (z >= 5) & (z < 12)
    m.fill(slit & (m.g != 0), "cyan_dim")
    m.fill((r >= 28) & (r < 40) & (z >= 12) & (z < 13), "umbra_black")
    # the rim: a thick white ring of console panels
    rim = (r >= 40) & (r < R) & (z >= 13) & (z < 20)
    m.fill(rim, "helix_white")
    m.fill((r >= R - 1.5) & (r < R) & (z >= 15) & (z < 16), "cyan")          # light line round the edge
    m.fill((r >= R - 1.5) & (r < R) & (z >= 13) & (z < 14), "helix_white2")
    m.fill((r >= 38) & (r < 41) & (z >= 13) & (z < 18), "helix_white2")      # inner lip
    # console panels in the rim top: eight dark glass screens with UI light
    top = (z >= 19) & (z < 20)
    for k in range(8):
        a0 = k * 45 + 6
        pan = (((ang - a0) % 360) < 33) & (r >= 44) & (r < R - 4) & top
        m.fill(pan, "umbra_black")
        # UI: a lit bar, a few readouts
        m.fill(pan & (((ang - a0) % 360) < 3) & (r < R - 6), "cyan")
        m.fill(pan & (np.abs(r - 50) < 0.7) & (((ang - a0) % 360) > 6) & (((ang - a0) % 360) < 26), "cyan_dim")
        m.fill(pan & (np.abs(r - 53) < 0.7) & (((ang - a0) % 360) > 6) & (((ang - a0) % 360) < 16), "lamp_white")
        m.fill(pan & (np.abs(r - 47) < 0.7) & (((ang - a0) % 360) > 18) & (((ang - a0) % 360) < 28), "orange")
    # seams between the panels
    for k in range(8):
        seam = (np.abs(((ang - k * 45 + 180) % 360) - 180) < 1.2) & (r >= 41) & (r < R) & top
        m.fill(seam, "helix_white2")
    # the emitter: dark glass sunk inside the rim, rings of light, the lens
    m.fill((r < 40) & (z >= 13) & (z < 17), "umbra_black")
    m.fill((r < 38) & (z >= 16) & (z < 17), "glass")
    for (a, b, mat) in ((8, 9.5, "cyan"), (18, 19, "cyan_dim"), (27, 28.5, "cyan"), (35, 36, "cyan_dim")):
        m.fill((r >= a) & (r < b) & (z >= 16) & (z < 17), mat)
    for k in range(12):
        sp = (np.abs(((ang - k * 30 + 180) % 360) - 180) < 1.0) & (r >= 10) & (r < 27) & (z >= 16) & (z < 17)
        m.fill(sp, "cyan_dim")
    m.fill((r < 5) & (z >= 16) & (z < 19), "helix_white2")
    m.fill((r < 3.5) & (z >= 18) & (z < 19), "lamp_white")
    # four little holo projectors standing on the rim
    for a in (45, 135, 225, 315):
        px, py = 42 * math.cos(math.radians(a)), 42 * math.sin(math.radians(a))
        d = np.hypot(x - px, y - py)
        m.fill((d < 2.2) & (z >= 20) & (z < 22), "helix_white2")
        m.fill((d < 1.2) & (z >= 22) & (z < 23), "cyan")
    return m


def build_console():
    """Standing holo console: a white curved pedestal, a slanted glass desk
    with lit UI and a holo screen floating over the back."""
    m = model(40, 24, 48)
    x, y, z = m._grid()
    # foot: a dark oval with an accent light
    m.fill((((x / 18.0) ** 2 + (y / 9.0) ** 2) < 1) & (z < 2), "umbra_black")
    m.fill((np.abs(((x / 18.0) ** 2 + (y / 9.0) ** 2) - 0.92) < 0.08) & (z >= 1) & (z < 2), "orange")
    # pedestal: white, narrowing in the middle
    for k in range(2, 22):
        w = 10 - 4 * math.sin((k - 2) / 20.0 * math.pi)
        m.fill((np.abs(x) < w) & (np.abs(y - 2) < 5) & (z >= k) & (z < k + 1), "helix_white")
    m.fill((np.abs(x) < 1) & (y < -2.5) & (z >= 4) & (z < 20) & (m.g != 0), "cyan_dim")
    # the desk: slanted towards you
    for k in range(22, 28):
        y0 = -10 + (k - 22) * 1.6
        m.fill((np.abs(x) < 18) & (y >= y0) & (y < 9) & (z >= k) & (z < k + 1), "helix_white")
    desk_top = m.heights()
    X, Y = K.xy(m)
    scr = (np.abs(X) < 15.5) & (Y > -8) & (Y < 7) & (desk_top > 22)
    m.paint_top(scr, "umbra_black")
    m.paint_top(scr & (np.abs(Y + 1) < 0.6) & (np.abs(X) < 12), "cyan")
    m.paint_top(scr & (np.abs(Y - 3) < 0.6) & (X > -12) & (X < 2), "cyan_dim")
    m.paint_top(scr & (np.abs(Y + 5) < 0.6) & (X > 3) & (X < 12), "orange")
    m.paint_top(scr & (np.hypot(X + 8, Y - 3.5) < 2.2), "lamp_white")
    m.paint_top(K.ring_of_rect(m, -18, -10, 18, 9) & (desk_top > 22), "helix_white2")
    # the floating screen over the back: a thin pane of light
    m.fill((np.abs(x) < 16) & (y >= 8) & (y < 9) & (z >= 31) & (z < 46), "glass")
    m.fill((np.abs(x) < 16) & (y >= 8) & (y < 9) & (z >= 31) & (z < 46) &
           ((np.abs(x) > 15) | (z < 32) | (z >= 45)), "cyan")
    for (zz, x0, x1) in ((42, -13, 6), (39, -13, -2), (36, -13, 10), (33, 2, 13)):
        m.fill((x >= x0) & (x < x1) & (y >= 8) & (y < 9) & (z >= zz) & (z < zz + 1), "cyan_dim")
    m.fill((np.hypot(x - 9, z - 40) < 3.2) & (y >= 8) & (y < 9), "lamp_white")
    return m


def build_sofa():
    """Three-seat sofa: a wooden plinth, cream seat and back cushions,
    rounded arms, throw pillows and a blanket over one arm."""
    m = model(96, 36, 26)
    slab(m, rr_mask(m, -46, -15, 46, 15, 2), 0, 3, "bark2")
    slab(m, rr_mask(m, -44, -14, 44, 14, 2), 0, 1, "umbra_black")
    # base and arms
    cushion(m, -46, -15, 46, 15, 3, 9, "fabric_oat2")
    for x0 in (-48, 38):
        cushion(m, x0, -15, x0 + 10, 15, 3, 17, "fabric_oat")
    # back cushions
    cushion(m, -38, 6, 38, 16, 9, 24, "fabric_oat2")
    for k in range(3):
        x0 = -38 + k * 25.3
        cushion(m, x0 + 0.5, 4, x0 + 25, 12, 9, 22, "fabric_oat")
        # seat cushions
        cushion(m, x0 + 0.5, -14, x0 + 25, 6, 9, 13, "fabric_oat", seam="fabric_oat2")
    # throw pillows
    for (cx, mat) in ((-31, "fabric_rust"), (-22, "fabric_sage"), (28, "fabric_rust")):
        m.ellipsoid((cx, 3, 16), (5, 3, 5), mat)
    m.ellipsoid((22, 3, 15.5), (4, 3, 4.5), "corv_navy")
    # a knitted blanket over the east arm
    m.box(37, -16, 10, 47, 6, 17, "corv_navy")
    X, Y = K.xy(m)
    stripe = (np.abs(X - 42) < 5) & (np.floor(Y) % 6 < 1)
    m.paint_top(stripe & (m.heights() == 17), "ivory")
    m.box(38, -17, 8, 46, -16, 16, "corv_navy2")
    return m


def build_chair():
    """Armchair to match the sofa."""
    m = model(36, 36, 26)
    slab(m, rr_mask(m, -16, -15, 16, 15, 2), 0, 3, "bark2")
    cushion(m, -16, -15, 16, 15, 3, 9, "fabric_oat2")
    for x0 in (-18, 9):
        cushion(m, x0, -15, x0 + 9, 15, 3, 17, "fabric_oat")
    cushion(m, -10, 6, 10, 16, 9, 24, "fabric_oat2")
    cushion(m, -9, -14, 9, 6, 9, 13, "fabric_oat", seam="fabric_oat2")
    m.ellipsoid((0, 4, 16), (5, 3, 5), "fabric_rust")
    return m


def build_coffee():
    """Low oval coffee table: white legs, a warm wood top, books, a mug and
    a little plant."""
    m = model(48, 30, 16)
    x, y, z = m._grid()
    e = (x / 22.0) ** 2 + (y / 12.0) ** 2
    m.fill((e < 0.45) & (z < 6), "helix_white2")
    m.fill((e < 1) & (z >= 6) & (z < 8), "wood_warm2")
    m.fill((e < 0.86) & (z >= 7) & (z < 8), "wood_warm")
    m.fill((np.abs(e - 0.93) < 0.07) & (z >= 6) & (z < 7), "helix_white")
    # books
    for k, mat in enumerate(("corv_navy", "red_dark", "teal2")):
        m.box(-14 + k * 0.6, -5 + k * 0.4, 8 + k, -4 + k * 0.6, 2 + k * 0.4, 9 + k, mat)
        m.box(-14 + k * 0.6, -5 + k * 0.4, 8 + k, -4 + k * 0.6, -4.5 + k * 0.4, 9 + k, "ivory")
    # mug with a lit warm drink
    m.fill((np.hypot(x - 6, y + 3) < 2.2) & (z >= 8) & (z < 12), "helix_white")
    m.fill((np.hypot(x - 6, y + 3) < 1.2) & (z >= 11) & (z < 12), "ochre2")
    m.fill((x >= 8) & (x < 9) & (np.abs(y + 3) < 0.6) & (z >= 9) & (z < 11), "helix_white")
    # a little plant in a white pot
    m.fill((np.hypot(x - 14, y - 3) < 2.8) & (z >= 8) & (z < 11), "helix_white")
    leaves(m, [((14, 3, 13), (3.6, 3.6, 2.6))], 5)
    return m


def build_lamp():
    """Arc floor lamp: round white base, a slim stem that bows over and a
    warm drum shade glowing underneath."""
    m = model(28, 20, 60)
    x, y, z = m._grid()
    m.fill((np.hypot(x + 8, y) < 5) & (z < 2), "helix_white2")
    m.fill((np.hypot(x + 8, y) < 4) & (z >= 2) & (z < 3), "helix_white")
    # stem: up, then arcing east
    for k in range(3, 56):
        t = (k - 3) / 52.0
        cx = -8 + 14 * (t ** 2.2)
        m.fill((np.hypot(x - cx, y) < 0.9) & (z >= k) & (z < k + 1), "steel")
    # the shade, glowing under and through
    m.fill((np.hypot(x - 6, y) < 6.5) & (z >= 44) & (z < 52), "ivory")
    m.fill((np.hypot(x - 6, y) < 5.5) & (z >= 44) & (z < 51), "window")
    m.fill((np.hypot(x - 6, y) < 6.5) & (z >= 51) & (z < 52), "ivory2")
    m.fill((np.hypot(x - 6, y) < 6.6) & (np.hypot(x - 6, y) >= 5.6) & (z >= 46) & (z < 50) & (y < -2), "fabric_oat")
    m.fill((np.hypot(x - 6, y) < 4) & (z >= 44) & (z < 45), "lamp_amber")
    return m


def build_plant():
    """Tall white vase with an orange band and a leafy plant (a fiddle
    leaf fig: a slim trunk and broad leaf clusters)."""
    m = model(32, 32, 60)
    x, y, z = m._grid()
    r = np.hypot(x, y)
    for k in range(0, 18):
        rad = 6.5 + 2.5 * math.sin(k / 17.0 * math.pi * 0.85)
        m.fill((r < rad) & (z >= k) & (z < k + 1), "helix_white")
    m.fill((r < 9.5) & (z >= 3) & (z < 5) & (m.g != 0), "orange")
    m.fill((r < 7.2) & (z >= 17) & (z < 18), "bark2")
    for k in range(17, 40):
        dx = math.sin(k * 0.3) * 1.2
        m.fill((np.hypot(x - dx, y) < 1.1) & (z >= k) & (z < k + 1), "bark")
    blobs = [((0, 0, 50), (9, 9, 7)), ((6, -4, 42), (7, 6, 5)), ((-7, 3, 40), (7, 7, 5)),
             ((-3, -6, 33), (6, 5, 4)), ((5, 6, 34), (6, 6, 4)), ((1, 1, 56), (5, 5, 3))]
    leaves(m, blobs, 11, holes=0.24)
    return m


def build_rug():
    """An oval rug: cream with a wide ochre border and a woven pattern."""
    m = model(112, 72, 1)
    x, y, z = m._grid()
    e = np.sqrt((x / 55.0) ** 2 + (y / 35.0) ** 2)
    m.fill(e < 1, "fabric_oat")
    m.fill((e < 0.84) & (e >= 0.74), "fabric_rust")
    m.fill((e < 0.96) & (e >= 0.9), "wood_warm2")
    m.fill((e < 0.62) & ((np.floor(x / 4) + np.floor(y / 4)) % 2 < 1), "fabric_oat2")
    m.fill((e < 0.3) & (e >= 0.26), "fabric_sage")
    return m


# ------------------------------------------------------------ quarters


def _bed(sleeper):
    """Double bed with its head on a north wall: a padded white headboard
    with a warm light behind, a wooden frame, a navy duvet folded back over
    an ivory sheet, pillows, a blanket at the foot; nightstands with lamps
    and a book either side."""
    m = model(98, 92, 34)
    x, y, z = m._grid()
    # frame and mattress
    slab(m, rr_mask(m, -32, -44, 32, 38, 2), 0, 6, "wood_warm2")
    slab(m, rr_mask(m, -31, -43, 31, 37, 2), 0, 1, "umbra_black")
    cushion(m, -30, -42, 30, 36, 6, 12, "helix_white")
    # duvet: folded back a third of the way, hanging over the sides
    cushion(m, -31.5, -43, 31.5, 12, 10, 14, "corv_navy", seam="corv_navy2")
    m.box(-31.5, 10, 11, 31.5, 15, 14, "ivory")
    m.box(-32, -43, 7, -31, 12, 13, "corv_navy2")
    m.box(31, -43, 7, 32, 12, 13, "corv_navy2")
    m.box(-31, -44, 7, 31, -43, 13, "corv_navy2")
    # a quilted line pattern
    X, Y = K.xy(m)
    h = m.heights()
    quilt = (np.floor(Y + 43) % 9 < 1) & (Y < 9) & (np.abs(X) < 30)
    m.paint_top(quilt & (h == 14), "corv_navy2")
    # blanket at the foot
    m.box(-31.5, -40, 14, 31.5, -30, 15, "fabric_rust")
    m.box(-31.5, -40, 14, 31.5, -39, 15, "wood_warm2")
    # pillows
    for px in (-14, 14):
        m.ellipsoid((px, 26, 14), (12, 6, 3.5), "ivory")
    m.ellipsoid((-6, 20, 15), (6, 3, 3), "fabric_rust")
    m.ellipsoid((6, 20, 15), (6, 3, 3), "fabric_sage")
    if sleeper:
        # you, asleep: head on the pillow, the duvet pulled up over a body
        m.ellipsoid((-12, 24, 18), (4, 4, 4), "ivory2")
        m.fill((((x + 12) / 4.2) ** 2 + ((y - 25.5) / 3.2) ** 2 + ((z - 19.5) / 3.2) ** 2 < 1) & (y > 24), "bark2")
        m.ellipsoid((-12, -6, 14), (9, 22, 4.5), "corv_navy")
        m.box(-22, 10, 11, 0, 15, 17, "ivory")
        m.ellipsoid((-12, -6, 14), (9, 22, 4.5), "corv_navy", only_empty=True)
    # headboard: white padded panels, a warm light behind
    m.box(-34, 38, 0, 34, 44, 30, "helix_white2")
    for k in range(4):
        x0 = -32 + k * 16
        cushion_mask = rr_mask(m, x0 + 0.5, 36, x0 + 15.5, 38, 1.5)
        slab(m, cushion_mask, 13, 28, "helix_white")
    m.box(-34, 43, 28, 34, 45, 31, "lamp_amber")
    m.box(-34, 44, 31, 34, 46, 32, "helix_white2")
    # nightstands with lamps and a book
    for sx in (-41, 41):
        slab(m, rr_mask(m, sx - 7, 22, sx + 7, 40, 1.5), 0, 13, "helix_white")
        m.box(sx - 7, 21, 6, sx + 7, 22, 7, "wood_warm")
        m.box(sx - 7, 21, 7, sx + 7, 22, 12, "helix_white2")
        m.box(sx - 1, 21, 9, sx + 1, 22, 10, "steel")
        d = np.hypot(x - sx, y - 33)
        m.fill((d < 2.5) & (z >= 13) & (z < 15), "brass")
        m.fill((d < 0.8) & (z >= 15) & (z < 21), "brass")
        m.fill((d < 4.6) & (z >= 20) & (z < 26), "window")
        m.fill((d < 4.6) & (z >= 25) & (z < 26), "ivory")
        m.fill((d < 2.5) & (z >= 20) & (z < 21), "lamp_amber")
        m.box(sx - 5, 24, 13, sx + 1, 29, 14, "corv_navy" if sx < 0 else "red_dark")
    return m


def build_bed():
    return _bed(False)


def build_bed_sleep():
    return _bed(True)


def build_kitchen():
    """A kitchen run against a north wall, 2.8 tiles: a tall fridge, base
    cupboards with a stone counter, a sink and tap, a glowing hob with a pot
    and the oven under it, upper cupboards with a warm light beneath, a
    kettle, a chopping board and pots of herbs."""
    W = 90
    m = model(W, 30, 64)
    x, y, z = m._grid()
    x0, x1 = -W / 2 + 1, W / 2 - 1
    # back wall panel (the splashback)
    m.box(x0, 10, 0, x1, 14, 62, "helix_white2")
    m.box(x0 + 24, 9, 23, x1, 10, 36, "fabric_oat")
    # the fridge at the west end
    fx0, fx1 = x0, x0 + 22
    slab(m, rr_mask(m, fx0, -12, fx1, 13, 1.5), 0, 60, "helix_white")
    m.box(fx0 + 0.5, -13, 24, fx1 - 0.5, -12, 25, "helix_white2")                # freezer below
    m.box(fx1 - 4, -14, 28, fx1 - 3, -13, 50, "steel")                            # handles
    m.box(fx1 - 4, -14, 10, fx1 - 3, -13, 21, "steel")
    m.box(fx0 + 3, -13.5, 44, fx0 + 11, -13, 50, "umbra_black")                   # its little display
    m.box(fx0 + 4, -14, 46, fx0 + 8, -13.5, 47, "cyan")
    m.box(fx0 + 4, -14, 48, fx0 + 6, -13.5, 49, "orange")
    m.box(fx0 + 4, -14, 34, fx0 + 7, -13.5, 37, "ochre")                          # a note on the door
    # base cupboards and the counter
    bx0 = fx1 + 1
    n = 4
    cw = (x1 - bx0) / float(n)
    m.box(bx0, -11, 0, x1, 9, 2, "umbra_black")
    m.box(bx0, -10, 2, x1, 9, 21, "helix_white")
    for k in range(n):
        cx0 = bx0 + k * cw + 0.5
        cx1 = cx0 + cw - 1
        m.box(cx0, -11, 3, cx1, -10, 20, "helix_white")
        m.box((cx0 + cx1) / 2 - 3, -12, 17, (cx0 + cx1) / 2 + 3, -11, 18, "steel")
    m.box(bx0, -13, 21, x1, 9, 23, "umbra_black")
    m.box(bx0, -13.5, 21, x1, -13, 23, "steel2")
    # sink and tap
    sx = bx0 + 9
    m.box(sx - 7, -8, 21, sx + 7, 5, 23, "steel")
    m.box(sx - 6, -7, 22, sx + 6, 4, 23, "steel2")
    m.box(sx - 1, 6, 23, sx + 1, 8, 32, "steel")
    m.box(sx - 1, 1, 30, sx + 1, 8, 32, "steel")
    # oven under the hob
    ox0, ox1 = bx0 + 19, bx0 + 39
    m.box(ox0, -12, 4, ox1, -10, 18, "umbra_black")
    m.box(ox0 + 3, -12.5, 7, ox1 - 3, -12, 13, "ember")
    m.box(ox0 + 2, -12.5, 15, ox1 - 2, -12, 16, "steel")
    # hob: four rings, two glowing, a pot on one
    for (hx, hy, hot) in ((ox0 + 5, -6, True), (ox1 - 5, -6, False), (ox0 + 5, 3, False), (ox1 - 5, 3, True)):
        d = np.hypot(x - hx, y - hy)
        m.fill((d >= 2.6) & (d < 4) & (z >= 22) & (z < 23), "furnace" if hot else "steel2")
    d = np.hypot(x - (ox1 - 5), y - 3)
    m.fill((d < 5) & (z >= 23) & (z < 30), "steel")
    m.fill((d < 4) & (z >= 29) & (z < 30), "fabric_rust")
    m.fill((d < 5.5) & (d >= 5) & (z >= 28) & (z < 29), "steel2")
    m.box(ox1 - 12, 2.5, 27, ox1 - 10, 3.5, 28, "gunmetal")
    # chopping board with veg, and a kettle at the east end
    bx = ox1 + 2
    m.box(bx, -9, 23, bx + 12, 0, 24, "wood_warm")
    for (vx, vy, mat) in ((bx + 3, -6, "leaf3"), (bx + 5, -3, "leaf3"), (bx + 8, -6, "furnace"), (bx + 10, -3, "red")):
        m.fill((np.hypot(x - vx, y - vy) < 1.4) & (z >= 24) & (z < 26), mat)
    kx = x1 - 4
    m.fill((np.hypot(x - kx, y - 4) < 3.5) & (z >= 23) & (z < 30), "helix_white")
    m.fill((np.hypot(x - kx, y - 4) < 1.8) & (z >= 30) & (z < 31), "umbra_black")
    m.fill((np.hypot(x - kx, y - 4) < 3.6) & (z >= 23) & (z < 24), "cyan_dim")
    # herbs on the back of the counter
    for k, hx in enumerate((bx + 2, bx + 8)):
        m.fill((np.hypot(x - hx, y - 6) < 2.4) & (z >= 23) & (z < 27), "orange" if k == 1 else "helix_white2")
        leaves(m, [((hx, 6, 29), (3.2, 2.8, 2.6))], 20 + k, holes=0.1)
    # upper cupboards, the warm light under them, a hood over the hob
    m.box(bx0, 0, 38, x1, 10, 56, "helix_white")
    for k in range(n):
        cx0 = bx0 + k * cw + 0.5
        cx1 = cx0 + cw - 1
        m.box(cx0, -1, 39, cx1, 0, 55, "helix_white")
        m.box((cx0 + cx1) / 2 - 3, -2, 40, (cx0 + cx1) / 2 + 3, -1, 41, "steel")
    m.box(bx0, -1, 37, x1, 9, 38, "helix_white2")
    m.box(bx0 + 1, 1, 36.5, x1 - 1, 8, 37, "lamp_amber")
    m.box(ox0 - 1, -6, 36, ox1 + 1, 10, 39, "steel2")
    m.box(ox0 + 1, -6.5, 36, ox1 - 1, -6, 37, "lamp_white")
    # jars and mugs on the cupboards
    for k in range(5):
        jx = bx0 + 5 + k * 12
        m.fill((np.hypot(x - jx, y - 4) < 2.2) & (z >= 56) & (z < 60), ("ivory", "ochre", "helix_white2", "fabric_sage", "copper")[k])
    return m


def build_dining():
    """Round dining table for four: a white pedestal, a wood top, chairs,
    plates, a fruit bowl and a candle."""
    m = model(72, 70, 26)
    x, y, z = m._grid()
    r = np.hypot(x, y)
    m.fill((r < 6) & (z < 2), "helix_white2")
    m.fill((r < 3) & (z >= 2) & (z < 14), "helix_white")
    m.fill((r < 20) & (z >= 14) & (z < 16), "wood_warm2")
    m.fill((r < 19) & (z >= 15) & (z < 16), "wood_warm")
    m.fill((r < 20) & (r >= 19) & (z >= 14) & (z < 15), "helix_white")
    # chairs on all four sides, each with its back away from the table
    for (cx, cy, k) in ((-27, 0, 1), (27, 0, 3), (0, 25, 0), (0, -25, 2)):
        ch = turn(_dining_chair(), k)
        ox, oy = int(m.sx / 2 + cx - ch.sx / 2), int(m.sy / 2 + cy - ch.sy / 2)
        sub = m.g[ox:ox + ch.sx, oy:oy + ch.sy, :ch.sz]
        m.g[ox:ox + ch.sx, oy:oy + ch.sy, :ch.sz] = np.where(ch.g != 0, ch.g, sub)
    # plates, the fruit bowl, a candle
    for a in (0, 90, 180, 270):
        px, py = 12 * math.cos(math.radians(a)), 12 * math.sin(math.radians(a))
        m.fill((np.hypot(x - px, y - py) < 3.2) & (z >= 16) & (z < 17), "helix_white")
    m.fill((r < 5) & (z >= 16) & (z < 18), "helix_white2")
    for (fx, fy, mat) in ((-2, -1, "furnace"), (1.5, 1, "red"), (0, -2.5, "leaf3"), (2, -1.5, "ochre")):
        m.fill((np.hypot(x - fx, y - fy) < 1.6) & (z >= 18) & (z < 20), mat)
    m.fill((np.hypot(x - 6, y + 6) < 1.0) & (z >= 16) & (z < 20), "ivory")
    m.fill((np.hypot(x - 6, y + 6) < 0.8) & (z >= 20) & (z < 21), "lamp_amber")
    return m


def _dining_chair():
    m = model(16, 16, 24)
    slab(m, rr_mask(m, -6, -6, 6, 6, 1.5), 9, 11, "helix_white")
    slab(m, rr_mask(m, -5.5, -5.5, 5.5, 5.5, 1.5), 11, 12, "fabric_oat")
    for (lx, ly) in ((-5, -5), (5, -5), (-5, 5), (5, 5)):
        m.box(lx - 0.5, ly - 0.5, 0, lx + 0.5, ly + 0.5, 9, "bark")
    m.box(-6, 5, 11, 6, 7, 22, "helix_white")
    m.box(-5, 4.5, 14, 5, 5, 20, "ochre")
    # the same pad shows between the slats from behind
    for sx in (-4, -1, 2):
        m.box(sx, 6, 13, sx + 2, 7, 20, "ochre")
    return m


def build_wardrobe():
    """Wardrobe against a north wall: white doors, a full-length mirror,
    a hanging rail of clothes through a glass panel, warm light inside."""
    m = model(48, 20, 62)
    m.box(-23, -6, 0, 23, 9, 60, "helix_white")
    m.box(-23, -7, 0, 23, 9, 2, "umbra_black")
    m.box(-24, -7, 59, 24, 9, 61, "helix_white2")
    # mirror door (west)
    m.box(-21, -7, 4, -3, -6, 57, "helix_white2")
    m.box(-20, -7.5, 5, -4, -7, 56, "glass")
    m.box(-18, -8, 30, -15, -7.5, 50, "lamp_blue")      # a glint in the glass
    m.box(-20, -8, 5, -19, -7.5, 56, "lamp_white")
    # glass door (east) with clothes on a rail behind
    m.box(3, -7, 4, 21, -6, 57, "helix_white2")
    m.box(4, -7.5, 5, 20, -7, 56, "umbra_black")
    rnd = random.Random(2)
    for k in range(7):
        cx = 5.5 + k * 2.2
        m.box(cx, -7.6, 28 - rnd.randint(0, 6), cx + 1.8, -7.5, 52, rnd.choice(("corv_navy", "ochre2", "ivory2", "teal2", "red_dark")))
    m.box(4, -7.6, 53, 20, -7.5, 54, "lamp_amber")
    m.box(-3, -7, 4, 3, -6, 57, "helix_white")
    m.box(-2, -8, 26, -1, -7, 36, "steel")
    m.box(1, -8, 26, 2, -7, 36, "steel")
    return m


def build_workbench():
    """Workbench against a north wall, 2 tiles: white cabinets, a warm wood
    top with a parts tray and a laptop, a dark pegboard of tools lit by an
    amber strip."""
    m = model(64, 22, 60)
    m.box(-31, -9, 0, 31, 9, 2, "umbra_black")
    m.box(-30, -8, 2, 30, 9, 22, "helix_white")
    for x0 in (-29, -9, 11):
        m.box(x0, -9, 4, x0 + 18, -8, 20, "helix_white2")
        m.box(x0 + 7, -9.5, 15, x0 + 11, -9, 16, "steel")
    m.box(-31, -10, 22, 31, 9, 24, "wood_warm")
    m.box(-31, -10, 22, 31, -9, 23, "wood_warm2")
    # the pegboard and its tools
    m.box(-30, 7, 24, 30, 9, 56, "umbra_black")
    m.box(-30, 6, 54, 30, 9, 56, "helix_white")
    m.box(-28, 6.5, 52, 28, 7, 53, "lamp_amber")
    rnd = random.Random(5)
    for k in range(9):
        cx = -26 + k * 6.3
        top = 48 - rnd.randint(0, 6)
        kind = k % 3
        if kind == 0:     # spanner
            m.box(cx, 6, top - 14, cx + 1.5, 7, top, "steel")
            m.box(cx - 1, 6, top - 2, cx + 2.5, 7, top, "steel")
        elif kind == 1:   # driver: an orange handle
            m.box(cx, 6, top - 6, cx + 2, 7, top, "orange")
            m.box(cx + 0.5, 6, top - 14, cx + 1.5, 7, top - 6, "steel")
        else:             # hammer
            m.box(cx + 0.5, 6, top - 14, cx + 1.5, 7, top, "wood_warm2")
            m.box(cx - 1.5, 6, top - 2, cx + 3.5, 7, top + 1, "steel")
    m.box(-27, 6, 28, -12, 7, 33, "cyan_dim")           # a lit schematic pinned up
    m.box(-26, 5.5, 29, -13, 6, 32, "glass")
    # on the top: a parts tray, a laptop, a mug
    m.box(-22, -6, 24, -8, 3, 26, "steel")
    rnd2 = random.Random(9)
    for k in range(10):
        px, py = rnd2.uniform(-21, -10), rnd2.uniform(-5, 2)
        m.box(px, py, 26, px + 1.5, py + 1.5, 27, rnd2.choice(("gold", "steel", "orange", "red2")))
    m.box(4, -5, 24, 16, 3, 25, "umbra_black")
    m.box(4, 3, 24, 16, 4, 32, "umbra_black")
    m.box(5, 3.5, 25, 15, 4, 31, "cyan")
    m.box(22, -4, 24, 25, -1, 28, "helix_white2")
    return m


def build_paint_arm():
    """Robot paint arm: a round white base with an accent ring, a turret,
    the shoulder and elbow segments in white with dark joints, and the spray
    head held out south with a cyan guide light."""
    m = model(40, 48, 72)
    x, y, z = m._grid()
    yb = y - 12
    m.fill((np.hypot(x, yb) < 15) & (z < 3), "umbra_black")
    m.fill((np.hypot(x, yb) < 14) & (z >= 3) & (z < 8), "helix_white")
    m.fill((np.abs(np.hypot(x, yb) - 13.5) < 0.8) & (z >= 6) & (z < 7), "orange")
    m.fill((np.hypot(x, yb) < 8) & (z >= 8) & (z < 16), "helix_white2")
    m.fill((np.hypot(x, yb) < 5) & (z >= 16) & (z < 22), "umbra_black")
    # the shoulder: up and leaning south
    for k in range(0, 34):
        cy = 12 - k * 0.45
        cz = 22 + k
        m.fill((np.abs(x) < 4.5) & (np.abs(y - cy) < 4) & (np.abs(z - cz) < 1), "helix_white")
    m.fill((np.abs(x) < 5) & (np.hypot(y + 3.5, z - 56) < 5.5), "umbra_black")      # elbow
    # the forearm: out south and down a little
    for k in range(0, 22):
        cy = -4 - k
        cz = 56 - k * 0.4
        m.fill((np.abs(x) < 3.5) & (np.abs(y - cy) < 1) & (np.abs(z - cz) < 3.2), "helix_white")
    m.fill((np.abs(x) < 3) & (y > -27) & (y < -24) & (z > 44) & (z < 52), "orange")
    m.fill((np.abs(x) < 2) & (y > -30) & (y < -26) & (z > 45) & (z < 50), "steel")
    m.fill((np.abs(x) < 1) & (y > -31) & (y < -29) & (z > 46) & (z < 49), "cyan")
    m.fill((np.abs(x) < 4.6) & (np.abs(y - 6) < 0.6) & (z > 30) & (z < 44), "cyan_dim")
    return m


def build_paint_rack():
    """Paint shelves against a north wall: a white frame, three shelves of
    tins in every colour, colour swatch cards along the top."""
    m = model(60, 16, 56)
    m.box(-29, -6, 0, 29, 7, 2, "umbra_black")
    m.box(-29, 3, 2, 29, 7, 54, "helix_white2")
    for x0 in (-29, 27):
        m.box(x0, -6, 2, x0 + 2, 7, 54, "helix_white")
    cols = ("red", "gold", "teal", "blue", "atlas_green", "orange", "ivory2", "corv_navy", "war_red", "opt_yellow", "teal2", "red_dark")
    rnd = random.Random(4)
    for zz in (2, 18, 34):
        m.box(-27, -6, zz, 27, 3, zz + 1.5, "helix_white")
        for k in range(8):
            cx = -25 + k * 6.6
            c = cols[rnd.randrange(len(cols))]
            h = rnd.choice((7, 9, 11))
            m.box(cx, -4, zz + 1.5, cx + 5, 1, zz + 1.5 + h, c)
            m.box(cx, -4, zz + 1.5 + h, cx + 5, 1, zz + 2.5 + h, "steel")
            m.box(cx + 1, -4.5, zz + 3, cx + 4, -4, zz + 6, "ivory2")
    for k in range(12):
        m.box(-27 + k * 4.5, 2, 48, -24 + k * 4.5, 3, 53, cols[k])
    m.box(-28, -6, 54, 28, 7, 56, "helix_white")
    return m


def build_tool_cart():
    """A rolling tool cart: red drawers, a white top with a toolbox and a
    cable reel, small dark wheels."""
    m = model(28, 18, 34)
    for wx in (-11, 10):
        for wy in (-6, 5):
            m.box(wx - 1, wy - 1, 0, wx + 2, wy + 2, 3, "umbra_black")
    m.box(-12, -7, 3, 12, 7, 24, "war_red")
    for k in range(4):
        m.box(-11, -7.5, 5 + k * 4.8, 11, -7, 8.5 + k * 4.8, "war_red2")
        m.box(-3, -8, 6.5 + k * 4.8, 3, -7.5, 7.5 + k * 4.8, "steel")
    m.box(-13, -8, 24, 13, 8, 26, "helix_white")
    m.box(-10, -5, 26, 2, 4, 31, "orange")
    m.box(-9, -1, 31, 1, 0, 33, "umbra_black")
    m.fill((np.hypot(m._grid()[0] - 7, m._grid()[2] - 30) < 4) & (np.abs(m._grid()[1]) < 3), "umbra_black")
    return m


def build_floor_wood():
    """(v0.184 natural theme) a deck tile of warm wooden planks running east
    to west, staggered joints, a darker seam between boards. Normal (not
    fine) voxels: it is a floor tile like vx_int_floor."""
    m = V.Model(16, 16, 2)
    rnd = random.Random(11)
    for k in range(4):
        y0 = -8 + k * 4
        mat = ("wood_warm", "wood_warm2", "wood_warm", "ochre2")[k]
        m.box(-8, y0, 0, 8, y0 + 4, 2, mat)
        m.box(-8, y0, 1, 8, y0 + 0.6, 2, "wood_warm2")       # the seam
        j = -8 + (k * 5 + rnd.randint(0, 4)) % 16
        m.box(j, y0, 1, j + 0.6, y0 + 4, 2, "wood_warm2")      # a joint
    return m


# ------------------------------------------------------------ v0.184 warm pass


def build_bookshelf():
    """Tall wooden bookcase against a north wall, 2 tiles: four shelves of
    books in every colour, a trailing plant, a model ship, a reading lamp."""
    m = model(64, 16, 72)
    rnd = random.Random(21)
    m.box(-31, -7, 0, 31, 7, 70, "wood_warm2")
    m.box(-29, -8, 2, 29, 5, 68, 0)                  # open front
    m.box(-29, 5, 2, 29, 7, 68, "bark2")             # back board
    cols = ["corv_navy", "red_dark", "teal2", "fabric_sage", "ochre2", "ivory", "fabric_rust", "corv_gold", "umbra_violet"]
    for k, zz in enumerate((2, 19, 36, 53)):
        m.box(-29, -8, zz, 29, 5, zz + 1, "wood_warm")
        x0 = -28
        while x0 < 27:
            if k == 1 and -6 < x0 < 8:
                x0 += 2
                continue
            w = rnd.choice((2, 2, 3))
            h = rnd.choice((9, 10, 11, 12)) if rnd.random() > 0.1 else 6
            c = cols[rnd.randrange(len(cols))]
            dy = rnd.choice((-6, -5, -4))
            m.box(x0, dy, zz + 2, x0 + w - 0.5, 4, zz + 1 + h, c)
            m.box(x0, dy, zz + 1 + h - 1, x0 + w - 0.5, dy, zz + 1 + h, "ivory2")
            x0 += w + (3 if rnd.random() < 0.1 else 0)
    # a model ship on the second shelf
    m.ellipsoid((1, -1, 24), (6, 3, 2.5), "helix_white")
    m.box(-1, -2, 24, 3, 0, 28, "orange")
    m.box(-7, -1.5, 23, -4, -0.5, 24, "cyan")
    # a trailing plant on top and a lamp
    m.fill((np.hypot(m._grid()[0] + 20, m._grid()[1]) < 5) & (m._grid()[2] >= 70) & (m._grid()[2] < 72), "helix_white")
    leaves(m, [((-20, 0, 74), (6, 5, 3)), ((-25, -6, 66), (3, 2, 6))], 31)
    x, y, z = m._grid()
    m.fill((np.hypot(x - 20, y) < 2) & (z >= 70) & (z < 72), "brass")
    return m


def build_tree():
    """An indoor olive tree, 1.6 tiles across, in a wooden planter."""
    m = model(52, 52, 96)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 13) & (np.abs(y) < 13) & (z < 16), "wood_warm2")
    m.fill((np.abs(x) < 12) & (np.abs(y) < 12) & (z < 16) & ((np.floor(z) % 5) == 4), "bark")
    m.fill((np.abs(x) < 11) & (np.abs(y) < 11) & (z >= 15) & (z < 16), "ter_soil")
    m.fill((np.hypot(x - 6, y + 5) < 2) & (z >= 16) & (z < 17), "ter_moss")
    # a twisting trunk forking into two boughs
    for k in range(16, 58):
        t = (k - 16) / 42.0
        for (bx, by) in ((-1, 0), (1, 0.5)):
            cx = math.sin(t * 3.2 + bx) * 3 + (bx * 10 * max(0, t - 0.55))
            cy = math.cos(t * 2.1) * 2 + by * 4 * max(0, t - 0.6)
            m.fill((np.hypot(x - cx, y - cy) < 2.4 - t) & (z >= k) & (z < k + 1), "bark")
    blobs = [((-9, 0, 70), (15, 13, 10)), ((10, 3, 68), (14, 12, 9)), ((0, -4, 82), (14, 13, 9)),
             ((2, 8, 76), (11, 9, 8)), ((-6, -10, 62), (9, 7, 5)), ((14, -6, 60), (8, 7, 5))]
    leaves(m, blobs, 41, mats=("olive", "olive2", "leaf3"), holes=0.32)
    return m


def build_planter():
    """A long wooden planter, 2 tiles: ferns, a few flowers, trailing ivy."""
    m = model(64, 18, 30)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 31) & (np.abs(y) < 8) & (z < 11), "wood_warm2")
    m.fill((np.abs(x) < 31) & (np.abs(y) < 8) & (z < 11) & ((np.floor(x + 31) % 8) < 1), "bark2")
    m.fill((np.abs(x) < 30) & (np.abs(y) < 7) & (z >= 10) & (z < 11), "ter_soil")
    m.fill((np.abs(x) < 31.5) & (np.abs(y) < 8.5) & (z >= 10) & (z < 11) & ~((np.abs(x) < 30) & (np.abs(y) < 7)), "wood_warm")
    blobs = [((-22, 0, 16), (8, 6, 6)), ((-8, 1, 18), (8, 6, 8)), ((7, 0, 16), (8, 6, 6)), ((22, 1, 19), (8, 6, 8))]
    leaves(m, blobs, 51, mats=("pine1", "leaf1", "leaf3"), holes=0.3)
    rnd = random.Random(5)
    for k in range(14):
        fx, fy = rnd.uniform(-28, 28), rnd.uniform(-5, 5)
        h = m.heights()
        i, j = K.idx(m, fx, fy)
        if h[i, j] > 10:
            m.g[i, j, h[i, j] - 1] = M[rnd.choice(("ter_flower", "fabric_rust", "ivory", "corv_gold"))]
    # ivy over the front edge
    for fx in (-26, -12, 3, 18):
        m.box(fx, -9, 3, fx + 2, -8, 11, "leaf2")
    return m


def build_aquarium():
    """A lit fish tank, 2 tiles, on a wooden cabinet: blue water, sand,
    weed and a few bright fish."""
    m = model(64, 22, 54)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 31) & (np.abs(y) < 10) & (z < 20), "wood_warm2")
    m.fill((np.abs(x) < 30) & (y < -9) & (z >= 3) & (z < 18) & ((np.floor(x + 30) % 20) > 0), "wood_warm")
    m.fill((np.abs(x) < 31) & (np.abs(y) < 10) & (z >= 19) & (z < 20), "bark")
    tank = (np.abs(x) < 30) & (np.abs(y) < 9) & (z >= 20) & (z < 50)
    m.fill(tank, "liq_lit")
    m.fill(tank & (z < 24), "ter_sand")
    m.fill(tank & (z >= 46), "glass")
    rnd = random.Random(9)
    for k in range(7):
        wx = rnd.uniform(-26, 26)
        for zz in range(24, 24 + rnd.randint(10, 20)):
            m.fill((np.hypot(x - wx - math.sin(zz * 0.4) * 1.5, y - rnd.uniform(-3, 5)) < 1.2) & (z >= zz) & (z < zz + 1), "leaf2")
    for k in range(6):
        fx, fz = rnd.uniform(-24, 24), rnd.uniform(28, 42)
        c = rnd.choice(("orange", "corv_gold", "red", "lamp_amber"))
        m.ellipsoid((fx, -8.5, fz), (2.4, 1, 1.3), c)
        m.box(fx + 2, -9, fz - 1, fx + 3, -8, fz + 1, c)
    m.fill((np.abs(x) < 31) & (np.abs(y) < 10) & (z >= 50) & (z < 52), "bark")
    m.fill((np.abs(x) < 20) & (np.abs(y) < 3) & (z >= 52) & (z < 53), "lamp_white")
    return m


def build_hearth():
    """A hearth against a north wall, 2.2 tiles: a dark breast with a wooden
    mantel and, behind a low glass rim, a long bed of slow flame."""
    m = model(72, 30, 40)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 26) & (y > 6) & (z < 34), "gunmetal2")
    m.fill((np.abs(x) < 26) & (y > 6) & (z >= 33) & (z < 34), "gunmetal")
    for px in (-13, 0, 13):                                   # panel joints
        m.fill((np.abs(x - px) < 0.6) & (y > 6) & (y < 7) & (z >= 24) & (z < 33), "umbra_black")
    m.fill((np.abs(x) < 30) & (y > 4) & (z >= 20) & (z < 23), "wood_warm")
    m.fill((np.abs(x) < 30) & (y > 4) & (y < 6) & (z >= 20) & (z < 22), "wood_warm2")
    m.fill((np.abs(x) < 28) & (y > 4) & (y < 7) & (z >= 19) & (z < 20), "lamp_amber")
    m.fill((np.abs(x + 20) < 3) & (np.abs(y - 9) < 2.4) & (z >= 23) & (z < 27), "helix_white")
    leaves(m, [((-20, 9, 30), (4, 3.4, 3.6))], 9)
    m.box(12, 8, 23, 24, 11, 24, "steel")                     # a little ship on the mantel
    m.box(14, 8.6, 26, 23, 10.4, 28, "helix_white")
    m.box(17, 7, 26, 20, 12, 27, "orange")
    m.box(18, 9, 24, 19, 10, 26, "steel")
    # the fire bed: a white plinth, dark stones, flame behind a glass rim
    slab(m, rr_mask(m, -30, -13, 30, 7, 3), 0, 5, "helix_white2")
    slab(m, rr_mask(m, -30, -13, 30, 7, 3), 0, 1, "umbra_black")
    bed = rr_mask(m, -24, -9, 24, 4, 3)
    slab(m, bed, 4, 5, "umbra_black")
    slab(m, bed & ~rr_mask(m, -23, -8, 23, 3, 2), 5, 9, "glass")
    rnd = random.Random(3)
    for _ in range(26):
        m.ellipsoid((rnd.uniform(-21, 21), rnd.uniform(-6, 1), 5), (2, 1.8, 1.4), rnd.choice(("gunmetal", "soot", "rock2")))
    for k in range(9):
        fx, fy = -18 + k * 4.5, -2.5 + math.sin(k * 2.1) * 2
        fh = 9 + 4 * math.sin(k * 1.7 + 0.6)
        d = np.hypot(x - fx, y - fy)
        m.fill((d < 3.0 * (1 - (z - 5) / (fh + 1))) & (z >= 5) & (z < 5 + fh), "ember")
        m.fill((d < 1.9 * (1 - (z - 5) / (fh * 0.8))) & (z >= 5) & (z < 5 + fh * 0.8), "molten")
    return m


def build_media():
    """A low media console, 1.6 tiles, its holo screen up: what the sofa in
    the quarters looks at."""
    m = model(56, 20, 44)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -26, -8, 26, 8, 3), 3, 13, "helix_white")
    slab(m, rr_mask(m, -24, -6, 24, 6, 3), 0, 3, "umbra_black")
    slab(m, rr_mask(m, -26, -8, 26, 8, 3), 12, 13, "wood_warm")
    m.fill((np.abs(x) < 23) & (y < -7) & (z >= 5) & (z < 11) & (m.g != 0), "helix_white2")
    m.fill((np.abs(x) < 22) & (y > 1) & (y < 4) & (z >= 13) & (z < 14), "cyan")
    scr = (np.abs(x) < 23) & (y >= 2) & (y < 3) & (z >= 17) & (z < 41)
    m.fill(scr, "corv_navy2")
    m.fill(scr & ((np.abs(x) > 22) | (z < 18) | (z >= 40)), "cyan_dim")
    inn = scr & (np.abs(x) < 21) & (z >= 19) & (z < 39)
    m.fill(inn & (np.hypot(x - 8, z - 20) < 13), "blue2")     # a planet rising
    m.fill(inn & (np.abs(np.hypot(x - 8, z - 20) - 13) < 0.8), "cyan_dim")
    for (sx, sz) in ((-17, 35), (-11, 30), (-15, 24), (-5, 36), (2, 37), (17, 36), (-19, 28)):
        m.fill(inn & (np.abs(x - sx) < 0.6) & (np.abs(z - sz) < 0.6), "lamp_white")
    m.fill((np.hypot(x + 19, y + 2) < 2.4) & (z >= 13) & (z < 16), "helix_white2")
    leaves(m, [((-19, -2, 18), (3.2, 3.2, 3))], 4)
    m.box(12, -5, 13, 19, -1, 14, "umbra_black")
    return m


def build_music():
    """A low console that stands along a sofa's back: a music deck with its
    bars of light, books, a plant."""
    m = model(72, 18, 30)
    x, y, z = m._grid()
    slab(m, rr_mask(m, -34, -7, 34, 7, 2), 3, 17, "helix_white")
    slab(m, rr_mask(m, -32, -5, 32, 5, 2), 0, 3, "umbra_black")
    slab(m, rr_mask(m, -34, -7, 34, 7, 2), 16, 17, "wood_warm")
    for k in range(4):                                         # doors
        m.fill((np.abs(x + 25.5 - k * 17) < 7.6) & (y < -6) & (z >= 5) & (z < 15) & (m.g != 0), "helix_white2")
        m.fill((np.abs(x + 25.5 - k * 17) < 2) & (y < -6) & (z >= 13) & (z < 14) & (m.g != 0), "gunmetal")
    m.box(-12, -4, 17, 12, 5, 20, "umbra_black")
    m.fill((np.abs(x) < 11) & (y < -3) & (y > -5) & (z >= 18) & (z < 19), "teal_glow_dim")
    for k, h in enumerate((3, 6, 8, 5, 7, 4, 6, 3)):
        m.box(-9.6 + k * 2.5, 0, 21, -8 + k * 2.5, 1.6, 21 + h, "teal_glow_dim")
    for k, mat in enumerate(("corv_navy", "fabric_rust", "teal2", "ochre2")):
        m.box(20 + k * 2.4, -3, 17, 22 + k * 2.4, 3, 25 - k % 2, mat)
    m.fill((np.hypot(x + 24, y) < 3) & (z >= 17) & (z < 21), "helix_white2")
    leaves(m, [((-24, 0, 24), (4.4, 4.4, 3.8))], 6)
    return m


def build_side():
    """A little round side table with a glowing lamp and a mug: what makes a
    pair of armchairs a corner to sit in."""
    m = model(22, 22, 28)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q < 5) & (z < 1), "umbra_black")
    m.fill((q < 1.6) & (z < 12), "helix_white2")
    m.fill((q < 8.4) & (z >= 12) & (z < 14), "wood_warm")
    m.fill((q < 8.4) & (q > 7.4) & (z >= 12) & (z < 13), "helix_white")
    d = np.hypot(x + 1.5, y - 2)
    m.fill((d < 2) & (z >= 14) & (z < 16), "gunmetal")
    m.ellipsoid((-1.5, 2, 20), (4, 4, 4.4), "window")
    m.fill((np.hypot(x - 4, y + 3.6) < 1.7) & (z >= 14) & (z < 17), "helix_white")
    return m


def build_telescope():
    """A white telescope on a slim powered mount, aimed up at the window,
    its star chart lit beside the eyepiece."""
    m = model(30, 32, 54)
    x, y, z = m._grid()
    m.fill((np.hypot(x, y) < 9) & (z < 3), "gunmetal2")
    m.fill((np.hypot(x, y) < 9) & (np.hypot(x, y) > 8) & (z >= 2) & (z < 3), "teal_glow_dim")
    m.fill((np.hypot(x, y) < 2.6) & (z >= 3) & (z < 30), "helix_white2")
    m.box(-6, -2, 28, 6, 2, 31, "gunmetal")
    for sx in (-6, 5):
        m.box(sx, -2.5, 29, sx + 1.6, 2.5, 39, "gunmetal")
    for k in range(-15, 16):
        r = 4.6 if k > -6 else 3.0
        m.fill((np.hypot(x, z - 38 - k * 0.5) < r) & (np.abs(y - k * 0.85) < 0.6), "orange" if k in (-5, 10) else "helix_white")
    m.ellipsoid((0, 13, 46), (3.8, 0.9, 3.8), "cyan_dim")
    m.box(7, -6, 24, 14, -5, 32, "umbra_black")
    m.box(8, -6.6, 25, 13, -6, 31, "cyan_dim")
    m.box(2, -4, 26, 8, -3, 27, "gunmetal")
    return m


def build_beanbag():
    """A big floor cushion and a knitted pouf."""
    m = model(40, 30, 16)
    m.ellipsoid((-6, 0, 5), (12, 11, 7), "fabric_sage")
    m.ellipsoid((-6, 4, 9), (10, 6, 6), "fabric_sage", only_empty=True)
    m.ellipsoid((-7, -3, 11), (6, 5, 2), "olive2", only_solid=True)
    x, y, z = m._grid()
    m.fill((np.hypot(x - 13, y + 4) < 6) & (z < 9), "fabric_oat")
    m.fill((np.hypot(x - 13, y + 4) < 6) & (z < 9) & ((np.floor(z) % 3) == 0), "fabric_oat2")
    return m


def build_ship_case():
    """A model of your first ship under a glass case on a white plinth."""
    m = model(30, 26, 40)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 12) & (np.abs(y) < 10) & (z < 20), "helix_white")
    m.fill((np.abs(x) < 12) & (np.abs(y) < 10) & (z >= 19) & (z < 20), "wood_warm")
    m.fill((np.abs(x) < 11) & (y < -9.5) & (z >= 8) & (z < 10), "brass")
    m.fill((np.abs(x) < 12) & (np.abs(y) < 10) & (z >= 20) & (z < 38) &
           ((np.abs(x) > 11) | (np.abs(y) > 9) | (z >= 37)), "glass")
    m.ellipsoid((0, 0, 27), (4, 8, 2.6), "helix_white")
    m.box(-9, -2, 26, 9, 2, 27, "helix_white2")
    m.box(-1.5, -7, 28, 1.5, -3, 30, "cyan")
    m.box(-3, 6, 25, 3, 8, 28, "orange")
    m.box(-1, -1, 20, 1, 1, 25, "steel")
    return m


def build_art():
    """A framed painting of a nebula over a planet, for a back wall."""
    m = model(40, 4, 28)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 19) & (y < 0) & (z < 26), "wood_warm2")
    inner = (np.abs(x) < 16) & (y < -1) & (z >= 3) & (z < 23)
    m.fill((np.abs(x) < 16) & (y < 0) & (z >= 3) & (z < 23), "dark")
    m.fill(inner & (((x + 4) / 12.0) ** 2 + ((z - 15) / 6.0) ** 2 < 1), "umbra_violet")
    m.fill(inner & (((x - 6) / 8.0) ** 2 + ((z - 11) / 4.0) ** 2 < 1), "teal2")
    m.fill(inner & (np.hypot(x - 8, z + 4) < 12), "blue2")
    m.fill(inner & (np.hypot(x - 8, z + 4) < 12) & (np.hypot(x - 8, z + 4) > 10.8), "lamp_blue")
    for (sx, sz) in ((-12, 20), (-6, 8), (2, 21), (11, 19), (-14, 6), (14, 13)):
        m.fill(inner & (np.abs(x - sx) < 0.6) & (np.abs(z - sz) < 0.6), "lamp_white")
    m.fill((np.abs(x) < 6) & (y >= -2) & (y < 0) & (z >= 26) & (z < 28), "brass")
    return m


def build_projector():
    """What the workshop's ship hologram stands on (holo_ship.gd). Dark and
    plain on top, so the ship over it is what you see: the light comes only
    from the lens in the middle and a thin line under the rim."""
    m = F.Model(76, 46, 16)
    m.soft = False
    X, Y, Z = m._grid()
    Y = Y - 2
    a = np.mod(np.arctan2(Y * 1.75, X) / (2 * math.pi), 1)
    r = np.hypot(X, Y * 1.75)            # an oval, measured along its length
    m.fill((r < 31) & (Z < 1.5), "gunmetal2")
    m.fill((r < 28) & (Z > 1.5) & (Z < 7), "gunmetal")
    seg = np.mod(a * 20, 1)
    m.fill((r > 27) & (r < 29) & (seg > 0.12) & (seg < 0.88) & (Z > 2) & (Z < 6.5), "ivory2")
    m.fill((r > 28.2) & (r < 29.4) & (np.mod(a * 20, 5) < 1) & (seg > 0.3) & (seg < 0.7) & (Z > 3) & (Z < 5.5), "gunmetal2")
    m.fill((r < 31.5) & (Z > 7) & (Z < 7.5), "neon_cyan2")          # a line of light under the rim
    m.fill((r < 34) & (Z > 7.5) & (Z < 10), "steel2")
    m.fill((r < 34) & (r > 33) & (Z > 9.5) & (Z < 10), "gunmetal")
    m.fill((r > 30) & (r < 32.6) & (Z > 9.5) & (Z < 10) & (np.mod(a * 12, 1) < 0.04), "gunmetal2")
    m.fill((r < 29.5) & (Z > 8), 0)                                  # the well, stepping down to the lens
    m.fill((r < 29.5) & (Z > 7.5) & (Z < 8.5), "umbra_black2")
    m.fill((np.abs(r - 28.8) < 0.7) & (Z > 8.5) & (Z < 9), "gunmetal2")
    m.fill((r < 21) & (r > 19.6) & (Z > 8.5) & (Z < 9), "gunmetal2")
    rr = np.hypot(X, Y)
    m.fill((rr < 7.5) & (Z > 8.5) & (Z < 9.5), "gunmetal")
    m.fill((rr < 6) & (Z > 9) & (Z < 10), "steel2")
    m.fill((rr < 4.6) & (Z > 9) & (Z < 10), "neon_cyan2")
    m.fill((rr < 2.4) & (Z > 9.5) & (Z < 10.5), "neon_cyan")
    for i in range(6):                   # small emitters round the well
        t = (i + 0.5) / 6 * 2 * math.pi
        ex, ey = 24.6 * math.cos(t), 24.6 * math.sin(t) / 1.75
        q = np.hypot(X - ex, Y - ey)
        m.fill((q < 1.8) & (Z > 8.5) & (Z < 9.5), "steel2")
        m.fill((q < 0.9) & (Z > 9) & (Z < 10), "neon_cyan")
    # the key deck in front
    yy = Y + 2
    m.fill((np.abs(X) < 15) & (yy < -15.5) & (yy > -22) & (Z > 5) & (Z < 8 + (yy + 22) * 0.2), "gunmetal2")
    top = m.g.copy()
    deck = (np.abs(X) < 13.5) & (yy < -17) & (yy > -21) & (Z > 7.5) & (Z < 9.5) & (top > 0)
    m.fill(deck & (np.mod(X, 3) > 0.6) & (np.mod(yy, 2) > 0.6), "steel2")
    m.fill(deck & (np.abs(X - 9) < 2.4) & (np.mod(X, 3) > 0.6) & (np.mod(yy, 2) > 0.6), "neon_cyan2")
    return m


MODELS = {
    "vx_at_holo_table": build_holo_table,
    "vx_at_console": build_console,
    "vx_at_sofa_w": lambda: turn(build_sofa(), 3),
    "vx_at_sofa_n": lambda: turn(build_sofa(), 2),
    "vx_at_chair_e": lambda: turn(build_chair(), 1),
    "vx_at_chair_w": lambda: turn(build_chair(), 3),
    "vx_at_chair_n": lambda: turn(build_chair(), 2),
    "vx_at_side": build_side,
    "vx_at_coffee": build_coffee,
    "vx_at_lamp": build_lamp,
    "vx_at_plant": build_plant,
    "vx_at_rug": build_rug,
    "vx_at_bed": build_bed,
    "vx_at_bed_sleep": build_bed_sleep,
    "vx_at_kitchen": build_kitchen,
    "vx_at_dining": build_dining,
    "vx_at_wardrobe_e": lambda: turn(build_wardrobe(), 1),
    "vx_at_workbench": build_workbench,
    "vx_at_floor_wood": build_floor_wood,
    "vx_at_projector": build_projector,
    "vx_at_paint_arm_e": lambda: turn(build_paint_arm(), 1),
    "vx_at_paint_arm_w": lambda: turn(build_paint_arm(), 3),
    "vx_at_paint_rack": build_paint_rack,
    "vx_at_tool_cart": build_tool_cart,
    "vx_at_bookshelf": build_bookshelf,
    "vx_at_tree": build_tree,
    "vx_at_planter": build_planter,
    "vx_at_aquarium": build_aquarium,
    "vx_at_hearth": build_hearth,
    "vx_at_media": build_media,
    "vx_at_music": build_music,
    "vx_at_beanbag": build_beanbag,
    "vx_at_telescope": build_telescope,
    "vx_at_ship_case": build_ship_case,
    "vx_at_art": build_art,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_at_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        mdl = MODELS[n]()
        man = mdl.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (mdl.sx, mdl.sy, mdl.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
