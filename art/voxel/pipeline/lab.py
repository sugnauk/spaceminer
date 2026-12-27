"""Galaxy at Large: BEAM RELAY kit (stations/site_beam.gd). The laser mirror
chambers of field engineering jobs: a calm, clean test-bay look, warm
brass and ivory over gunmetal, so it reads as a workshop, not a fight.

Run from the repo root:
    python3 art/voxel/pipeline/lab.py [names...] [--fast]

Same grid and axes as interior.py: a floor tile is 16x16 voxels, x = east,
+y voxel = NORTH, z = up. One puzzle cell is two tiles (32x32 voxels). Built
in fine voxels (finer.py), so the cells are half that size.

vx_lb_emitter       beam emitter housing, lens facing +x (the game turns it)
vx_lb_recv_<c>      receiver pedestal with a crystal, band colour c (w, r, b)
vx_lb_recv_<c>_on   the same lit
vx_lb_recv_br       two-tone receiver, red and blue halves (and _on)
vx_lb_cube_split    splitter cube you carry: a steel and teal frame round a
                    half mirror, its line showing on top
vx_lb_cube          mirror cube you carry: a frame round a mirror on the
                    '/' diagonal (the game turns it 90 degrees for '\\')
vx_lb_mirror        fixed mirror on a turntable, '/' diagonal
vx_lb_split         half mirror (splitter), '/' diagonal
vx_lb_filter_r      colour filter frame, red pane (and _b blue)
vx_lb_glass_ew      glass wall across a cell, running east-west (and _ns)
vx_lb_field         cube field: a floor grid that turns cubes away
vx_lb_plate         pressure plate (and _on pressed)
vx_lb_console       uplink console: desk, screens and a small dish
vx_lb_reset         reset lever panel
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import KL, V  # noqa: E402


def _diag(m, z0, z1, mat, half=1.2, reach=11.5, **kw):
    """A slab along the '/' diagonal (x == y) between z0 and z1."""
    x, y, z = m._grid()
    mask = (abs(x - y) <= half * 1.42) & (abs(x + y) <= reach * 1.42) & (z >= z0) & (z <= z1)
    m.fill(mask, mat, **kw)


def _base(m, r, top="steel2"):
    """A bolted square foot with cut corners, two steps high."""
    m.block(-r, -r, 0, r, r, 1.4, "gunmetal2", 1.5)
    m.block(-r + 0.8, -r + 0.8, 1.4, r - 0.8, r - 0.8, 2, top, 1.5)
    for x in (-r + 2, r - 2):
        for y in (-r + 2, r - 2):
            m.dot(x, y, 2, "bare_metal", 0.5)


def _posts(m, r, z0, z1, mat, cap="gunmetal"):
    for x in (-r, r):
        for y in (-r, r):
            m.block(x - 1, y - 1, z0, x + 1, y + 1, z1, mat, 0.4)
            m.block(x - 1.3, y - 1.3, z0, x + 1.3, y + 1.3, z0 + 1, cap, 0.4)
            m.block(x - 1.3, y - 1.3, z1 - 1, x + 1.3, y + 1.3, z1, cap, 0.4)


def _pane(m, mat, line, z0, z1, reach=10.6):
    """Glass on the diagonal, held top and foot, with a slant of glare."""
    x, y, z = m._grid()
    _diag(m, z0, z1, mat, half=0.5, reach=reach)
    along = (x + y) / 1.42
    on = (abs(x - y) <= 0.9) & (abs(along) < reach - 1) & (z > z0 + 1.5) & (z < z1 - 1.5)
    m.fill(on & (abs(along - (z - (z0 + z1) / 2) * 0.7 + 3) < 0.6), line)
    m.fill(on & (abs(along - (z - (z0 + z1) / 2) * 0.7 - 1) < 0.35), line)


def build_emitter():
    m = V.Model(28, 28, 22)
    L = KL.Lights()
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.block(-12, -12, 0, 12, 12, 1.6, "gunmetal2", 1.5)
    edge = (np.maximum(np.abs(X), np.abs(Y)) > 10.8) & (Z > 1) & (Z < 1.6)
    m.fill(edge, "hazard", only_solid=True)
    m.fill(edge & (np.mod(X + Y + 80, 4) < 2), "hazard_k", only_solid=True)
    m.block(-9.6, -8.6, 1.6, 6, 8.6, 15.6, "ivory2", 1.0)
    m.block(-9, -8, 15.6, 5.4, 8, 16.6, "gunmetal", 1.0)             # the lid: cooling fins
    for x in np.arange(-7.5, 5, 1.5):
        m.box(x, -7, 16.6, x + 0.5, 7, 18, "steel2")
    m.box(-9.8, -8.8, 12.8, 6.2, 8.8, 13.8, "brass", only_solid=True)
    m.block(-11, -9.4, 1.6, -8.6, 9.4, 16.4, "gunmetal", 0.6)        # the back plate and its cables
    for y in (-5, 0, 5):
        m.bar((-11.4, y, 1.8), (-11.4, y, 11), 0.7, ("copper", "pipe", "copper")[int(y / 5) + 1])
    for s in (-1, 1):                                                # vents in both flanks
        for x in (-6, -3.6, -1.2, 1.2):
            m.box(x, s * 8.7 - 0.5, 4, x + 1, s * 8.7 + 0.5, 10.6, "dark", only_solid=True)
    m.cylinder((6, 0, 10), 6.6, 1.4, "x", "gunmetal2")               # the lens barrel
    for k in range(8):
        a = (k + 0.5) * np.pi / 4
        m.dot(7.4, np.cos(a) * 5.8, 10 + np.sin(a) * 5.8, "bare_metal", 0.5)
    m.cylinder((7, 0, 10), 5, 4.6, "x", "gunmetal")
    m.cylinder((9, 0, 10), 5.5, 1, "x", "brass")
    m.cylinder((11.4, 0, 10), 5.3, 1.2, "x", "steel2")
    m.cylinder((11.6, 0, 10), 3.8, 1.4, "x", "gunmetal2")
    m.cylinder((11.6, 0, 10), 3, 1.0, "x", "laser")
    L.add(m, -6.5, 6.5, 18, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def _pedestal(m):
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r, a = np.hypot(X, Y), np.arctan2(Y, X) / (2 * np.pi)
    m.cylinder((0, 0, 0), 11, 1.6, "z", "gunmetal2")
    m.cylinder((0, 0, 1.6), 10, 1, "z", "gunmetal")
    for k in range(8):
        t = (k + 0.5) * np.pi / 4
        m.dot(np.cos(t) * 9.4, np.sin(t) * 9.4, 2.6, "bare_metal", 0.5)
    m.cylinder((0, 0, 2.6), 7.6, 7, "z", "steel2")
    m.fill((r < 7.7) & (r > 6.8) & (Z > 3.4) & (Z < 8.4) & (np.mod(a * 16, 1) < 0.4), "gunmetal", only_solid=True)
    m.cylinder((0, 0, 11.4), 7.8, 0.8, "z", "brass")
    return X, Y, Z, r, a


def _claws(m, n=4):
    """Brass fingers that hold the crystal."""
    for k in range(n):
        t = (k + 0.5) * 2 * np.pi / n
        c, s = np.cos(t), np.sin(t)
        m.bar((c * 6.8, s * 6.8, 11.6), (c * 6.6, s * 6.6, 16), 0.65, "brass", 0.5)
        m.bar((c * 6.6, s * 6.6, 16), (c * 5.2, s * 5.2, 18.4), 0.5, "brass", 0.4)


def _facets(X, Y, Z, c=17.0, r=6.0):
    """A cut crystal: which cells it fills, and which lie on an edge of it."""
    a = np.arctan2(Y, X)
    w = np.mod(a / (np.pi / 4) + 0.5, 1) - 0.5                       # -0.5..0.5 across a face
    q = np.hypot(X, Y) * np.cos(w * np.pi / 4)
    d = Z - c
    girdle = np.where(d > 0, r - np.maximum(d - 1.4, 0) * 1.02, r + np.minimum(d + 1, 0) * 0.9)
    on = (q < girdle) & (np.abs(d) < 6)
    return on, on & (np.abs(w) > 0.4)


def build_recv(col="w", lit=False):
    band = {"w": "ivory2", "r": "red", "b": "blue"}[col]
    glow = {"w": "window", "r": "red_glow", "b": "engine"}[col]
    m = V.Model(26, 26, 24)
    m.soft = False
    L = KL.Lights()
    X, Y, Z, r, a = _pedestal(m)
    m.cylinder((0, 0, 9), 9, 2.4, "z", band)
    m.fill((r < 9.1) & (r > 8.2) & (np.abs(Z - 10.2) < 0.3), "gunmetal", only_solid=True)
    on, line = _facets(X, Y, Z)
    m.fill(on, glow if lit else "glass")
    m.fill(line, {"w": "lamp_white", "r": "red_glow_dim", "b": "lamp_blue"}[col] if lit else {"w": "ice_blue", "r": "red_dark", "b": "blue2"}[col])
    _claws(m)
    if lit:
        L.add(m, 0, 0, 22, glow)
    L.finish(m, beacon=False)
    return m


def build_recv_two(lit=False):
    """Red west half, blue east half: it needs both colours at once."""
    m = V.Model(26, 26, 24)
    m.soft = False
    L = KL.Lights()
    X, Y, Z, r, a = _pedestal(m)
    ring = (r < 9) & (Z > 9) & (Z < 11.4)
    on, line = _facets(X, Y, Z)
    for side, band, glow, dim in ((X < 0, "red", "red_glow", "red_dark"), (X >= 0, "blue", "engine", "blue2")):
        m.fill(ring & side, band)
        m.fill(on & side, glow if lit else band)
        m.fill(line & side, glow + "_dim" if lit else dim)
    m.fill((r < 9.1) & (r > 8.2) & (np.abs(Z - 10.2) < 0.3), "gunmetal", only_solid=True)
    m.fill((on | ring) & (np.abs(X) < 0.6), "brass")
    _claws(m)
    if lit:
        L.add(m, -2, 0, 21, "red_glow")
        L.add(m, 2, 0, 21, "engine")
    L.finish(m, beacon=False)
    return m


def _cube(post, lid, inner, mark, handle):
    """The frame both cubes share: a foot, four posts, a lid that shows on top
    which way the mirror inside faces, and grips to carry it by."""
    m = V.Model(26, 26, 24)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.block(-11, -11, 0, 11, 11, 2, "gunmetal2", 1.2)
    m.block(-9.4, -9.4, 1.6, 9.4, 9.4, 2.4, "steel2", 1.0)
    m.box(-8.4, -8.4, 1.9, 8.4, 8.4, 2.5, "dark")
    _posts(m, 9.6, 1.6, 20, post)
    m.block(-11, -11, 19.4, 11, 11, 21.4, lid, 1.2)
    m.block(-9, -9, 21, 9, 9, 22, inner, 1.0)
    m.box(-8.4, -8.4, 21.4, 8.4, 8.4, 22, inner)
    _diag(m, 21.5, 22, "gunmetal2", half=1.7, reach=8.4, only_solid=True)
    _diag(m, 21.5, 22, mark, half=0.9, reach=7.9, only_solid=True)
    for s in (-1, 1):                                                # grips on two sides
        m.box(-3, s * 11 - 0.5, 19.8, 3, s * 11 + 0.5, 21, handle)
        m.box(s * 11 - 0.5, -3, 19.8, s * 11 + 0.5, 3, 21, handle)
    return m


def build_cube_split():
    m = _cube("steel", "cyan_dim", "gunmetal", "cyan", "steel2")
    _pane(m, "glass", "cyan", 2.4, 19.4, 9.6)
    _diag(m, 18, 19.4, "steel2", half=0.9, reach=9.6)
    return m


def build_cube():
    m = _cube("brass", "ivory2", "atlas_cream2", "steel", "brass")
    _pane(m, "helix_white2", "ice_blue", 2.4, 19.4, 9.6)
    _diag(m, 18, 19.4, "brass", half=0.9, reach=9.6)
    return m


def _turntable(m, ring):
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r, a = np.hypot(X, Y), np.arctan2(Y, X) / (2 * np.pi)
    m.cylinder((0, 0, 0), 12, 1.6, "z", "gunmetal2")
    m.cylinder((0, 0, 1.6), 11, 1.4, "z", ring)
    m.fill((r < 11.1) & (r > 9.6) & (Z > 2.4) & (np.mod(a * 24, 1) < 0.25), "gunmetal", only_solid=True)     # a notch every step
    m.cylinder((0, 0, 3), 8.8, 0.6, "z", "gunmetal")
    m.fill((r < 8) & (r > 7.4) & (Z > 3) & (Z < 3.7), "steel2", only_solid=True)


def _held(m, z0, z1, mat, reach=11):
    """The frame of a standing pane: a sill, a head and a post at each end."""
    _diag(m, z0 - 1.5, z0, mat, half=1.3, reach=reach)
    _diag(m, z1, z1 + 1, mat, half=1.3, reach=reach)
    for s in (-1, 1):
        q = s * reach * 0.71
        m.bar((q, q, z0 - 1), (q, q, z1 + 1), 1.2, mat)
        m.dot(q, q, z1 + 1.6, "gunmetal", 0.9)


def build_mirror():
    m = V.Model(28, 28, 22)
    L = KL.Lights()
    _turntable(m, "brass")
    m.cylinder((0, 0, 3.6), 3.6, 1.6, "z", "steel2")
    _pane(m, "helix_white2", "ice_blue", 6, 18.6, 10.4)
    _held(m, 6, 18.6, "brass", 10.4)
    L.add(m, 0, -10.5, 3, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_split():
    m = V.Model(28, 28, 22)
    _turntable(m, "cyan_dim")
    m.cylinder((0, 0, 3.6), 3.6, 1, "z", "steel2")
    _pane(m, "glass", "cyan", 5, 18.6, 10.4)
    _held(m, 5, 18.6, "steel", 10.4)
    return m


def build_filter(col="r"):
    pane, line, trim = {"r": ("red_glow_dim", "red_glow", "red_dark"), "b": ("engine_dim", "engine", "blue2")}[col]
    m = V.Model(28, 28, 24)
    X, Y, Z = np.broadcast_arrays(*m._grid())
    _base(m, 12)
    _posts(m, 10.4, 2, 21.4, "steel")
    m.block(-8.6, -8.6, 2, 8.6, 8.6, 19.6, pane, 1.2)                # a block of coloured glass
    skin = (np.maximum(np.abs(X), np.abs(Y)) > 8) & (Z > 4) & (Z < 18)
    for d in (-4, 2.6):
        u = np.where(np.abs(Y) > np.abs(X), X, Y)
        m.fill(skin & (np.abs(u - (Z - 11) * 0.6 - d) < 0.5), line, only_solid=True)
    m.block(-9.2, -9.2, 2, 9.2, 9.2, 3, "gunmetal", 1.2)
    m.block(-12, -12, 20.8, 12, 12, 22.4, "gunmetal", 1.5)
    m.block(-10.4, -10.4, 22, 10.4, 10.4, 23, "steel2", 1.2)
    m.box(-7, -7, 22.4, 7, 7, 23, trim)
    m.box(-6, -6, 22.4, 6, 6, 23, pane)
    return m


def build_glass(along="x"):
    """Stands end to end with its neighbours: every rail runs right through."""
    m = V.Model(32, 8, 26) if along == "x" else V.Model(8, 32, 26)
    m.soft = False
    X, Y, Z = np.broadcast_arrays(*m._grid())
    u, w = (X, np.abs(Y)) if along == "x" else (Y, np.abs(X))
    m.fill((w < 2) & (Z < 2.4), "gunmetal2")
    m.fill((w < 1.6) & (Z > 2.4) & (Z < 3), "steel2")
    m.fill((w < 0.6) & (Z > 3) & (Z < 22), "glass")
    for d in (-9, -7.4, 5):                                          # glare
        m.fill((w < 0.6) & (Z > 5) & (Z < 19.6) & (np.abs(u - (Z - 12) * 0.6 - d) < 0.35), "ice_deep")
    m.fill((w < 1.6) & (Z > 21.6) & (Z < 23), "brass")
    m.fill((w < 1.0) & (Z > 23) & (Z < 23.6), "gunmetal")
    post = np.abs(np.mod(u + 16, 16) - 8) > 7.2                      # a post at each end and in the middle
    m.fill((w < 1.6) & post & (Z > 2.4) & (Z < 22), "steel2")
    m.fill((w < 1.7) & (w > 1.0) & post & (np.abs(np.mod(Z, 6) - 3) < 0.3) & (Z < 22), "bare_metal", only_solid=True)
    return m


def build_field():
    m = V.Model(32, 32, 2)
    m.soft = False
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.box(-16, -16, 0, 16, 16, 1, "gunmetal2")
    e = np.maximum(np.abs(X), np.abs(Y))
    m.fill((e > 14.6) & (Z > 1) & (Z < 1.5), "gunmetal")
    gx, gy = np.abs(np.mod(X + 18, 6) - 3), np.abs(np.mod(Y + 18, 6) - 3)
    m.fill(((gx > 2.5) | (gy > 2.5)) & (Z > 0.5) & (Z < 1) & (e < 14.6), "tractor_dim")
    m.fill((gx > 2.0) & (gy > 2.0) & (Z > 1) & (Z < 1.5) & (e < 14.6), "steel2")
    m.fill((gx > 2.5) & (gy > 2.5) & (Z > 1) & (Z < 1.5) & (e < 14.6), "tractor")
    m.fill((np.abs(Y) > 15) & (np.abs(X) < 14) & (Z > 1) & (Z < 1.5), "tractor")
    return m


def build_plate(on=False):
    m = V.Model(28, 28, 4)
    m.soft = False
    X, Y, Z = np.broadcast_arrays(*m._grid())
    r, a = np.hypot(X, Y), np.arctan2(Y, X) / (2 * np.pi)
    m.cylinder((0, 0, 0), 13, 1, "z", "hazard")
    m.fill((r < 13) & (Z < 1) & (np.mod(a * 20 + r * 0.03, 1) < 0.5), "hazard_k", only_solid=True)
    m.cylinder((0, 0, 0), 11.4, 1.5, "z", "gunmetal2")
    m.fill((r < 11) & (r > 10) & (Z > 1) & (Z < 1.5), "steel2", only_solid=True)
    top = 1.5 if on else 2.5
    m.cylinder((0, 0, 1), 9, top - 1, "z", "green_glow" if on else "brass")
    face = (Z > top - 0.5) & (Z < top)
    m.fill(face & (r > 8.2) & (r < 9), "gunmetal", only_solid=True)
    m.fill(face & (r > 5.6) & (r < 6.4), "teal2" if on else "gold2", only_solid=True)
    m.fill(face & (r < 3.4) & (r > 2.6), "teal2" if on else "gunmetal", only_solid=True)
    m.fill(face & (r > 6.6) & (r < 8) & (np.abs(np.mod(a * 4 + 0.5, 1) - 0.5) < 0.05), "teal2" if on else "gunmetal", only_solid=True)
    return m


def build_console():
    m = V.Model(30, 22, 30)
    L = KL.Lights()
    X, Y, Z = np.broadcast_arrays(*m._grid())
    m.block(-14, -9, 0, 14, 9, 1.6, "gunmetal2", 1.2)
    m.block(-12, -2, 1.6, 12, 8, 11.6, "ivory2", 1.0)
    for x in (-8.4, 0, 8.4):                                         # drawers and a grille
        m.sink(x - 3.4, x + 3.4, 3, 9, -2, 0.5, "white2" if x else "gunmetal2")
        m.box(x - 1.2, -2.4, 7, x + 1.2, -1.4, 7.6, "brass")
    for z in np.arange(3.6, 6.6, 1):
        m.box(-3, -1.9, z, 3, -1.2, z + 0.5, "steel2")
    slope = (np.abs(X) < 12) & (Y > -6.4) & (Y < 0) & (Z > 9.4 + (Y + 6.4) * 0.12) & (Z < 11 + (Y + 6.4) * 0.3)
    m.fill(slope, "gunmetal")                                        # the desk tilts to you
    m.fill(slope & (np.abs(X) > 11.2), "brass")
    for r, y in enumerate((-5.2, -3.9, -2.6)):
        for k in range(14):
            x = -9.8 + k * 1.1
            if x > 5:
                break
            z = 11 + (y + 6.4) * 0.3
            m.box(x, y - 0.35, z - 0.6, x + 0.6, y + 0.4, z + 0.4, "orange" if (k + r * 5) % 9 == 0 else "ivory")
    m.cylinder((8, -3.6, 11.2), 1.8, 1.6, "z", "steel2")              # a dial
    m.cylinder((8, -3.6, 12.6), 1.2, 0.8, "z", "gunmetal2")
    for x in range(-9, 9, 6):
        L.add(m, x + 0.5, -0.5, 12, "lamp_amber")
    m.block(-11.4, 4, 11.6, 7, 7, 24, "gunmetal", 0.8)               # the big screen
    m.box(-10.4, 3.4, 13, 6, 4.4, 23, "gunmetal2")
    m.box(-9.8, 3.2, 13.6, 5.4, 4, 22.4, "teal_glow_dim")
    wave = np.abs(Z - 18 - np.sin(X * 0.9) * 2.4 * np.exp(-((X + 2) / 5.0) ** 2)) < 0.5
    m.fill(wave & (X > -9.4) & (X < 5) & (Y > 2.9) & (Y < 3.6), "teal_glow")
    m.box(-9.2, 2.9, 14.2, -4, 3.6, 14.7, "teal_glow")
    m.box(1.6, 2.9, 20.8, 4.8, 3.6, 21.3, "teal_glow")
    m.bar((10.4, 5, 11), (10.4, 5, 25), 0.7, "steel2")               # the dish on its mast
    q = np.hypot(X - 10, Z - 25.5)
    m.fill((q < 3.7) & (np.abs(Y - 4.6 + q * q * 0.11) < 0.6), "white2")
    m.fill((q < 3.8) & (q > 3.2) & (np.abs(Y - 4.6 + q * q * 0.11) < 0.8), "steel")
    m.bar((10, 4.4, 25.5), (10, 1.6, 25.5), 0.35, "steel2")
    m.dot(10, 1.4, 25.5, "lamp_red", 0.6)
    L.finish(m, beacon=False)
    return m


def build_reset():
    m = V.Model(16, 14, 22)
    L = KL.Lights()
    m.block(-7, -1, 0, 7, 4, 1.6, "gunmetal2", 0.6)
    m.block(-6, -1, 1.6, 6, 4, 18, "ivory2", 0.8)
    m.sink(-4.6, 4.6, 3, 14.6, -1, 0.7, "gunmetal2")
    m.box(-4.6, -1.2, 14.6, 4.6, -0.4, 15.2, "brass")
    for x in (-5.3, 5.3):
        for z in (2.8, 15.8):
            m.dot(x, -1, z, "bare_metal", 0.45)
    m.box(-0.8, -1, 4, 0.8, -0.2, 13.6, "dark")                      # the slot, marked at both ends
    m.box(2, -0.6, 12, 3.6, 0, 12.6, "lamp_green")
    m.box(2, -0.6, 5, 3.6, 0, 5.6, "stencil")
    for s in (-1, 1):
        m.bar((s * 1.9, -0.6, 7), (s * 1.9, -4.8, 11.2), 0.5, "steel")
    m.cylinder((-2.6, -0.8, 7), 1.1, 5.2, "x", "steel2")
    m.bar((-3, -5, 11.4), (3, -5, 11.4), 1.1, "red")
    m.bar((-3.4, -5, 11.4), (-3, -5, 11.4), 1.1, "gunmetal")
    m.bar((3, -5, 11.4), (3.4, -5, 11.4), 1.1, "gunmetal")
    L.add(m, 0.5, 0.5, 18, "lamp_red")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_lb_emitter": build_emitter,
    "vx_lb_recv_w": lambda: build_recv("w"),
    "vx_lb_recv_w_on": lambda: build_recv("w", True),
    "vx_lb_recv_r": lambda: build_recv("r"),
    "vx_lb_recv_r_on": lambda: build_recv("r", True),
    "vx_lb_recv_b": lambda: build_recv("b"),
    "vx_lb_recv_b_on": lambda: build_recv("b", True),
    "vx_lb_recv_br": build_recv_two,
    "vx_lb_recv_br_on": lambda: build_recv_two(True),
    "vx_lb_cube_split": build_cube_split,
    "vx_lb_cube": build_cube,
    "vx_lb_mirror": build_mirror,
    "vx_lb_split": build_split,
    "vx_lb_filter_r": lambda: build_filter("r"),
    "vx_lb_filter_b": lambda: build_filter("b"),
    "vx_lb_glass_ew": lambda: build_glass("x"),
    "vx_lb_glass_ns": lambda: build_glass("y"),
    "vx_lb_field": build_field,
    "vx_lb_plate": build_plate,
    "vx_lb_plate_on": lambda: build_plate(True),
    "vx_lb_console": build_console,
    "vx_lb_reset": build_reset,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_lb_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
