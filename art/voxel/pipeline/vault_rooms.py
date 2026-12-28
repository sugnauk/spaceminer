"""Pieces for the places built round vaulting (stations/site_rides.gd,
site_glass.gd, site_furnish.gd): the ends of a factory's moving belts, a mine
track and its stops, trench posts, low desks and the glass on them.

    python3 art/voxel/pipeline/vault_rooms.py [names...] [--fast]

Coordinates as in props.py: fine voxels, x east, +y north.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from props import block, screen  # noqa: E402
from atelier import model  # noqa: E402


def tunnel():
    """The booth a belt comes out of and goes into, a curtain at both ends."""
    m = model(74, 62, 60)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(x) < 34) & (np.abs(y) < 28) & (z < 54), "orange")
    m.fill((np.abs(x) < 34.1) & (np.abs(y) < 28.1) & (z < 8), "gunmetal")
    m.fill((np.abs(x) < 36) & (np.abs(y) < 30) & (z >= 48) & (z < 55), "gunmetal")
    m.fill((np.abs(x) < 30) & (np.abs(y) < 24) & (z >= 53) & (z < 57), "steel2")
    m.fill((np.floor(x) % 5 == 0) & (np.abs(x) < 27) & (np.abs(y) < 20) & (z >= 55) & (z < 57), "dark")
    for c in (-20, 20):                       # beacons
        m.fill((np.hypot(x - c, y + 21) < 3) & (z >= 55) & (z < 59), "hazard")
    # the way through, and the strips that hang in it
    m.fill((np.abs(y) < 23) & (z >= 8) & (z < 44), 0)
    m.fill((np.abs(np.abs(x) - 31) < 1.2) & (np.abs(y) < 23) & (z >= 12) & (z < 44) & (np.floor(y + 23) % 5 != 0), "dark")
    # striped sill and a window in the side you see
    stripe = np.floor((x + z) / 4) % 2 == 0
    m.fill((np.abs(x) < 34) & (y < -26.6) & (y > -29) & (z >= 8) & (z < 14), "hazard")
    m.fill((np.abs(x) < 34) & (y < -26.6) & (y > -29) & (z >= 8) & (z < 14) & stripe, "hazard_k")
    m.fill((np.abs(x) < 20) & (y < -26) & (y > -29) & (z >= 20) & (z < 40), "gunmetal2")
    screen(m, -17, 17, 23, 37, -28, 3)
    return m


def belt(k):
    """One tile of a factory belt, k of 4 moments of it going east."""
    m = model(32, 38, 10)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(y) < 15) & (z >= 3) & (z < 8), "gunmetal2")
    m.fill((np.abs(y) < 15) & (z >= 7) & (z < 8) & (np.floor(x + 32 - k * 2) % 8 < 1), "steel2", only_solid=True)
    m.fill((np.abs(np.abs(y) - 16.5) < 1.6) & (z >= 2) & (z < 9.4), "orange")
    m.fill((np.abs(y + 17.6) < 0.7) & (z >= 4) & (z < 7) & (np.floor(x + 16) % 16 < 6), "steel2", only_solid=True)
    m.fill((np.abs(np.abs(x) - 11) < 2) & (np.abs(y) < 16) & (z < 3), "gunmetal")
    return m


def rail():
    """One tile of narrow track: two rails on sleepers."""
    m = model(32, 38, 4)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(np.floor(x) % 11 - 5) < 2.6) & (np.abs(y) < 16) & (z < 2), "wood_warm2")
    m.fill((np.abs(np.abs(y) - 9) < 1.4) & (z < 4), "rust")
    m.fill((np.abs(np.abs(y) - 9) < 0.8) & (z >= 3) & (z < 4), "bare_metal")
    return m


def stop():
    """Timbers across the end of a track."""
    m = model(16, 40, 18)
    x, y, z = np.broadcast_arrays(*m._grid())
    for c in (-11, 11):
        block(m, 0, c, 9, 6, 0, 15, "wood_warm", 0)
    block(m, 0, 0, 6, 36, 8, 15, "wood_warm2", 0)
    m.fill((np.abs(x) < 3.2) & (np.abs(y) < 18) & (z >= 9) & (z < 14) & (np.floor((y + z) / 4) % 2 == 0), "hazard")
    return m


def post():
    """A poured block in a trench field, tall enough to stand behind."""
    m = model(32, 26, 48)
    x, y, z = np.broadcast_arrays(*m._grid())
    k = np.where(z < 5, 1.6, 0) - np.maximum(z - 38, 0) * 0.22
    m.fill((np.abs(x) < 12.5 + k) & (np.abs(y) < 9.5 + k) & (z < 46), "ter_conc")
    m.fill((np.floor(z) % 12 == 0) & (z > 4) & (z < 40) & (np.abs(x) < 13) & (y < -8.6), "gunmetal2", only_solid=True)
    m.fill((np.abs(x) < 9) & (y < -8.6) & (z > 27) & (z < 35), "hazard", only_solid=True)
    m.fill((np.abs(x) < 9) & (y < -8.6) & (z > 27) & (z < 35) & (np.floor((x + z) / 3) % 2 == 0), "hazard_k", only_solid=True)
    for cx, cz, r in ((-7, 41, 4.6), (10, 18, 3.4), (3, 9, 2.6)):      # shot away
        m.fill(np.sqrt((x - cx) ** 2 + (y + 10) ** 2 + (z - cz) ** 2) < r, 0)
    for c in (-6, 5):                          # bars left standing out of the top
        m.fill((np.hypot(x - c, y - 2) < 0.9) & (z >= 44) & (z < 48), "rust")
    return m


def desk(k):
    """A company desk, its things lying flat: low enough to go over."""
    m = model(52, 26, 18)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(x) < 24) & (np.abs(y) < 11) & (z >= 12) & (z < 14.4), "white2")
    m.fill((np.abs(x) < 24.6) & (np.abs(y) < 11.6) & (z >= 12) & (z < 13), "steel2")
    for c in (-17, 17):
        block(m, c, 0, 11, 19, 0, 12, "gunmetal2", 0)
    s = 1 if k else -1
    for q in (3, 7):
        m.fill((np.abs(x - 17 * s) < 4.4) & (y < -8.8) & (z >= q) & (z < q + 3), "steel2", only_solid=True)
    m.fill((np.abs(x) < 23) & (y > 7) & (y < 9) & (z >= 2) & (z < 12), "gunmetal")
    # a keyboard and a flat screen let into the top, papers, a mug
    m.fill((np.abs(x + 3 * s) < 6) & (np.abs(y + 5.5) < 2.4) & (z >= 14) & (z < 15.2), "dark")
    m.fill((np.abs(x + 3 * s) < 8) & (np.abs(y - 2) < 4) & (z >= 14) & (z < 15.4), "gunmetal")
    m.fill((np.abs(x + 3 * s) < 7) & (np.abs(y - 2) < 3) & (z >= 15) & (z < 15.4), "cyan_dim")
    m.fill((np.abs(x + 3 * s) < 5) & (np.floor(y) % 2 == 0) & (np.abs(y - 2) < 3) & (z >= 15) & (z < 15.4), "cyan")
    m.fill((np.abs(x - 13 * s) < 4) & (np.abs(y + 3) < 3) & (z >= 14) & (z < 15.2), "white")
    m.fill((np.hypot(x - 17 * s, y - 5) < 1.8) & (z >= 14) & (z < 17.4), "orange")
    return m


def glass(broken):
    """The screen along the back of a desk, whole or in stumps."""
    m = model(52, 6, 30)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill((np.abs(x) < 24.5) & (np.abs(y) < 1.8) & (z < 2.4), "steel2")
    for c in (-23.5, 0, 23.5):
        m.fill((np.abs(x - c) < 1.2) & (np.abs(y) < 1.6) & (z < (6 if broken else 27)), "steel2")
    top = np.full(x.shape, 26.0)
    if broken:
        top = 3.4 + 2.6 * np.abs(np.sin(x * 0.9) * np.sin(x * 0.37 + 1))
    m.fill((np.abs(x) < 23) & (np.abs(y) < 0.9) & (z >= 2) & (z < top) & (m.g == 0), "glass")
    if not broken:
        m.fill((np.abs(x) < 24.5) & (np.abs(y) < 1.4) & (z >= 26) & (z < 27.4), "steel2")
        m.fill((np.abs(np.abs(x) - 11 - (z - 14) * 0.5) < 1.1) & (np.abs(y) < 1) & (z > 4) & (z < 25), "white", only_solid=True)
    return m


MODELS = {**{"vx_vr_belt_%d" % k: (lambda k=k: belt(k)) for k in range(4)}, "vx_vr_tunnel": tunnel, "vx_vr_rail": rail, "vx_vr_stop": stop, "vx_vr_post": post,
          "vx_vr_desk_0": lambda: desk(0), "vx_vr_desk_1": lambda: desk(1),
          "vx_vr_glass": lambda: glass(False), "vx_vr_glass_cut": lambda: glass(True)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    fast = "--fast" in sys.argv
    for n in [k for k in MODELS if not args or k in args]:
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
