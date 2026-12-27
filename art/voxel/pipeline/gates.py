"""Jump gate portals (voxel), drawn by godot/src/galaxy/gates.gd. Run from the
repo root:

    python3 art/voxel/pipeline/gates.py [--fast]

vx_gate_frame  the gate's fixed structure: a torus in separate hull plates
               over gunmetal ribs, a service trench with its pipes round the
               crown, open bays, eight emitter nodes, radiator fins, four
               docking pylons with nav lights
vx_gate_ring   the inner coil ring (drawn separately so it spins: slow at
               idle, racing as the gate spools)

Both are built on finer.py (half-voxel cells) and put at scale 2 (a cell is
1.5 world units, like the ships and stations beside them): the frame's torus runs at
225 world units, the portal's event horizon inside the coils at ~170.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib  # noqa: E402
from finer import V  # noqa: E402

N = 192          # frame grid (x, y), world voxels: out to the pylons' lamps
                 # (386 cells x 42 layers: no wider than finer.MAX_SHEET)
N_RING = 132     # the coils end at 64
R_TORUS = 75.0   # torus centre line, voxels
NODES = 8
PLATES = 64      # hull plates round the torus, eight between two nodes


def _polar(m):
    x, y, z = m._grid()
    d = np.hypot(x, y)
    a = np.arctan2(y, x)
    return x, y, z, d, a


def _turned(x, y, c):
    """Radial (outward) and tangential coordinates of a spoke at angle c."""
    return x * np.cos(c) + y * np.sin(c), -x * np.sin(c) + y * np.cos(c)


def _torus(m):
    x, y, z, d, a = _polar(m)
    # flat on top with one bevel each side: a rounded one breaks into speckle
    p, q = np.abs(d - R_TORUS) / 9.0, np.abs(z - 9.0) / 6.5
    oval = np.maximum(np.maximum(p, q), (p + q) / 1.45)
    turn = (a + np.pi) / (2 * np.pi) * PLATES
    k = np.floor(turn).astype(int) % PLATES          # which plate
    v = (turn - np.floor(turn) - 0.5) * 2 * np.pi * R_TORUS / PLATES       # voxels from its middle
    half = np.pi * R_TORUS / PLATES
    # the pressure hull, and ribs standing in the joints between plates
    m.fill(oval <= 0.9, "gunmetal2")
    m.fill((oval <= 0.97) & (np.abs(v) > half - 0.55), "gunmetal")
    # plates: an inner and an outer course, their joints staggered, each a
    # little proud of the hull with an open seam all round
    inner, outer = d < R_TORUS - 1.6, d > R_TORUS + 1.6
    v2 = np.where(outer, v, ((turn + 0.5) % 1.0 - 0.5) * 2 * np.pi * R_TORUS / PLATES)
    k2 = np.where(outer, k, np.floor(turn + 0.5).astype(int) % PLATES)
    skin = (oval > 0.86) & (oval <= 1.0)
    whole = skin & (inner | outer) & (np.abs(v2) < half - 0.45)
    tone = np.array([(q * 7 + q // 5) % 9 for q in range(PLATES)])
    bare = np.isin(np.arange(PLATES), [5, 22, 39, 59])                # bays standing open on the outer course
    m.fill(whole & ~(outer & bare[k2]), "white")
    m.fill(whole & (tone[k2] < 3) & ~(outer & bare[k2]), "white2")
    m.fill(whole & outer & (tone[k2] == 5), "steel2")
    # a bolt in each corner
    top = whole & (z > 11)
    m.fill(top & (np.abs(np.abs(v2) - (half - 1.1)) < 0.3) & (np.abs(np.abs(d - R_TORUS) - 3.2) < 0.3), "steel2", only_solid=True)
    # open bays: tanks and a pipe bend where the plate is off
    for q in np.nonzero(bare)[0]:
        for dv, c in ((-2.0, "copper"), (0.0, "steel"), (2.0, "copper")):
            t = (q + 0.5 + dv / (2 * half)) * 2 * np.pi / PLATES - np.pi
            m.bar((78.2 * np.cos(t), 78.2 * np.sin(t), 14.4), (82.4 * np.cos(t), 82.4 * np.sin(t), 11.2), 0.7, c)
        t = (q + 0.5) * 2 * np.pi / PLATES - np.pi
        m.dot(80.0 * np.cos(t), 80.0 * np.sin(t), 14.4, "lamp_amber", 0.55)
    # the service trench round the crown: two pipes and a cable on clamps
    m.fill((np.abs(d - R_TORUS) < 1.6) & (z > 13.5), 0)
    m.fill((np.abs(d - R_TORUS) < 1.6) & (z > 12.5) & (z < 13.5), "dark")
    for r, c in ((-0.95, "pipe"), (0.05, "steel2"), (1.0, "copper")):
        m.fill((d - R_TORUS - r) ** 2 + (z - 13.9) ** 2 < 0.42 ** 2, c)
    m.fill((np.abs(d - R_TORUS) < 1.6) & (np.abs(v) < 0.55) & (z > 13.5) & (z < 15), "gunmetal")
    # inner lip: the dark channel the coils turn in, a steel rail either side
    m.fill((d > 63.5) & (d < 67.5) & (z >= 3) & (z <= 12.5) & (oval > 1.0), "gunmetal2")
    m.fill((d > 64.0) & (d < 65.0) & (z >= 12.5) & (z <= 13.5), "steel")
    m.fill((d > 65.5) & (d < 67.0) & (z >= 12) & (z <= 13) & (np.abs(v) < 0.8), "steel2")
    # small lit ports low on the outside
    m.fill((d > 82.6) & (d < 84.4) & (np.abs(z - 8.2) < 0.6) & (np.abs(np.abs(v) - 1.6) < 0.6) & (k % 3 == 1), "window_dim", only_solid=True)


def _radiators(m):
    """Two banks of thin fins between every two nodes, in a frame."""
    x, y, z, d, a = _polar(m)
    off = np.angle(np.exp(1j * (a * NODES))) / NODES                  # from the middle between nodes (0 there)
    s = off * 86.0
    pylon = np.abs(np.angle(np.exp(1j * (a * 4))) / 4 * 86.0) < 4.2    # room for the pylons
    bank = (np.abs(s) > 4.6) & (np.abs(s) < 20.5) & ~pylon
    m.fill((d > 83) & (d < 84.6) & (z >= 6.5) & (z <= 11) & bank, "gunmetal")
    m.fill((d > 84) & (d < 89.6) & (z >= 5.5) & (z <= 11.5) & bank & (np.floor(s * 2) % 3 == 0), "radiator")
    m.fill((d > 89.0) & (d < 90.0) & (z >= 7.5) & (z <= 9.5) & bank, "steel2")
    m.fill((d > 86.4) & (d < 87.2) & (z >= 7.5) & (z <= 12) & bank, "gunmetal")


def _node(m, c):
    """An emitter house astride the torus: a stepped, bevelled block, its lens
    facing in, vents, cable runs and a beacon on top."""
    x, y, z = m._grid()
    u, v = _turned(x, y, c)
    av = np.abs(v)
    house = (u > 67) & (u < 90) & (av < 8.5) & (z >= 1) & (z <= 17)
    cut = (av + 0.8 * np.maximum(z - 14, 0) > 8.5) | (u - 90 + 0.9 * np.maximum(z - 13, 0) > 0) | (av + np.maximum(u - 86, 0) > 8.5)
    m.fill(house & ~cut, "gunmetal")
    # armour on the shoulders, a seam between it and the house
    for sg in (-1, 1):
        cheek = (u > 70) & (u < 86) & (sg * v > 4.6) & (sg * v + 0.8 * np.maximum(z - 15.5, 0) < 9.2) & (z >= 3) & (z <= 18)
        m.fill(cheek, "white2")
        m.fill(cheek & (np.abs(u - 78) < 0.3), "gunmetal2")
        m.fill(cheek & (z > 16.5) & (np.abs(sg * v - 6.6) < 0.8) & (((u > 72) & (u < 76)) | ((u > 80) & (u < 84))), "steel2")
        # hazard band along its foot
        m.fill(cheek & (z < 6) & (z > 4) & (sg * v > 8.6), "hazard")
        m.fill(cheek & (z < 6) & (z > 4) & (sg * v > 8.6) & (np.floor((u + z) / 1.5) % 2 == 0), "hazard_k")
    # the sunk middle: a hazard-edged hatch, then grilles behind it
    m.fill((u > 71) & (u < 86.5) & (av < 4.1) & (z > 15.5), 0)
    m.fill((u > 71) & (u < 86.5) & (av < 4.1) & (z > 14.5) & (z < 15.5), "gunmetal2", only_solid=True)
    hatch = (np.abs(u - 74.5) < 2.9) & (av < 3.2) & (z > 15.5) & (z < 16.5)
    m.fill(hatch, "steel2")
    rim = hatch & ((np.abs(u - 74.5) > 2.2) | (av > 2.5))
    m.fill(rim, "hazard")
    m.fill(rim & (np.floor((u + v) / 1.0) % 2 == 0), "hazard_k")
    m.fill((np.abs(u - 74.5) < 0.6) & (av < 1.2) & (z > 16.5) & (z < 17), "steel")
    m.fill((u > 78.6) & (u < 82.6) & (av < 3.4) & (z > 15.5) & (z < 16.5) & (np.floor(u * 2) % 2 == 0), "steel")
    # the emitter: a steel collar, a lens sunk in it, claws round it
    r = np.hypot(v, z - 9.0)
    m.fill((u > 65.6) & (u < 69) & (r < 5.4), "steel2")
    m.fill((u > 65) & (u < 66.6) & (r < 5.4) & (r > 4.2), "steel")
    m.fill((u > 65) & (u < 66.6) & (r < 4.2), 0)
    m.fill((u > 66.1) & (u < 67.1) & (r < 4.2), "cyan_dim")
    m.fill((u > 65.6) & (u < 67.1) & (r < 2.6), "cyan")
    for t in (0.25, 0.75, 1.25, 1.75):
        vv, zz = 4.9 * np.cos(t * np.pi), 9 + 4.9 * np.sin(t * np.pi)
        m.fill((u > 63.8) & (u < 67) & (np.abs(v - vv) < 0.8) & (np.abs(z - zz) < 0.8), "gunmetal")
    # beacon mast, amber lamps at the back, a tank either side of it
    m.fill((np.abs(u - 84.8) < 1.1) & (av < 1.1) & (z > 15) & (z < 18), "steel2")
    m.fill((np.abs(u - 84.8) < 0.6) & (av < 0.6) & (z >= 18) & (z < 20), "lamp_white")
    for sg in (-1, 1):
        m.fill((np.hypot(sg * v - 2.7, z - 15.8) < 0.95) & (u > 83.2) & (u < 88.4), "copper")
        m.fill((np.abs(u - 90.2) < 0.7) & (np.abs(sg * v - 4.5) < 0.8) & (np.abs(z - 9) < 0.8), "lamp_amber")
    m.fill((u > 89.5) & (u < 91) & (av < 3) & (z >= 5) & (z <= 11), "steel2")
    m.fill((u > 90.4) & (u < 91) & (av < 2.4) & (z >= 6) & (z <= 10) & (np.floor(z * 2) % 2 == 0), "dark")


def _pylon(m, c, lamp):
    """A docking boom: an open truss, a walkway along it, a clamp and a lamp."""
    x, y, z = m._grid()
    u, v = _turned(x, y, c)
    u = u + 6.4                                      # laid out from u 82, stands from 75.6
    av = np.abs(v)
    e, f = np.array([np.cos(c), np.sin(c)]), np.array([-np.sin(c), np.cos(c)])

    def at(q, w, h):
        return (*(e * (q - 6.4) + f * w), h)
    for w in (-2.2, 2.2):
        for h in (5.5, 10.5):
            m.bar(at(82, w, h), at(97.5, w, h), 0.55, "steel")
    for i in range(5):
        q = 83.5 + i * 3.0
        s = 1 if i % 2 else -1
        m.bar(at(q, -2.2 * s, 10.5), at(q + 3, 2.2 * s, 10.5), 0.4, "steel2")
        for w in (-2.2, 2.2):
            m.bar(at(q, w, 5.5), at(q, w, 10.5), 0.4, "steel2")
    m.fill((u > 82) & (u < 97) & (av < 0.9) & (np.abs(z - 9.3) < 0.5), "gunmetal")
    m.fill((u > 89) & (u < 91) & (av < 4) & (z >= 4) & (z <= 12.5), "gunmetal")
    m.fill((u > 89.4) & (u < 90.6) & (av < 3.2) & (z > 12.5) & (z < 13.5), "white2")
    # the clamp: a collar and two jaws
    m.fill((u > 96) & (u < 99.6) & (av < 4) & (av + 0.7 * np.abs(z - 8) < 5.6) & (z >= 4) & (z <= 12), "gunmetal")
    m.fill((u > 97) & (u < 98.4) & (av < 4) & (z > 11) & (z < 12.5), "hazard", only_solid=True)
    m.fill((u > 97) & (u < 98.4) & (av < 4) & (z > 11) & (z < 12.5) & (np.floor(v) % 2 == 0), "hazard_k", only_solid=True)
    m.fill((u > 99) & (u < 102) & (np.abs(av - 3.4) < 0.7) & (z >= 5.5) & (z <= 10.5), "steel2")
    m.fill((u > 99) & (u < 101.4) & (av < 1.3) & (np.abs(z - 9) < 1.3), lamp)


def frame():
    m = V.Model(N, N, 21)
    _torus(m)
    _radiators(m)
    for k, lamp in enumerate(["lamp_green", "lamp_white", "lamp_red", "lamp_white"]):
        _pylon(m, k * np.pi / 2, lamp)
    for k in range(NODES):
        _node(m, np.pi / NODES + k * 2 * np.pi / NODES)
    # wear in patches, not speckle: scorched round the coils, grime on the plates
    x, y = m.xy()
    d = np.hypot(x, y)
    a = np.arctan2(y, x)
    top = m.g[np.arange(m.sx)[:, None], np.arange(m.sy)[None, :], np.maximum(m.heights() - 1, 0)]
    plate = np.isin(top, [voxlib.M["white"], voxlib.M["white2"]])
    streak = np.sin(a * 41 + 2 * np.sin(a * 7)) * np.sin(a * 23 + 1.0)
    m.paint_top(plate & (streak > 0.86) & (d < 72) & (d < 68.5 + 5 * streak), "steel2", 0.5)
    m.paint_top(plate & (streak < -0.9) & (d > 79.5), "steel", 0.5)
    m.anchor("lights", 0, 0, 18)
    return m


def ring():
    """Twenty-four coil packs on a carrier: rounded windings between clamps,
    every third pack a plain capacitor."""
    m = V.Model(N_RING, N_RING, 14)
    x, y, z, d, a = _polar(m)
    turn = (a + np.pi) / (2 * np.pi) * 24
    seg = np.floor(turn).astype(int) % 24
    s = (turn - np.floor(turn) - 0.5) * 2 * np.pi * 60.5 / 24          # voxels from the pack's middle (about +-7.9)
    aa = np.abs(s)
    m.fill((d > 57.5) & (d < 63.5) & (z >= 5) & (z <= 7), "gunmetal2")
    m.fill((np.abs(d - 57.8) < 0.5) & (z >= 5) & (z <= 9.5), "steel2")
    m.fill((np.abs(d - 63.3) < 0.5) & (z >= 5) & (z <= 9.5), "steel2")
    tube = np.hypot(d - 60.5, z - 8.8)
    coil = seg % 3 != 0
    wind = np.floor(s * 1.0 + 100) % 2 == 0
    m.fill((tube < 2.5) & (aa < 5.6) & coil, "cyan_dim")
    m.fill((tube < 2.95) & (aa < 5.6) & coil & wind, "cyan")
    m.fill((tube < 2.7) & (aa < 5.6) & ~coil, "steel")
    m.fill((tube < 3.0) & (aa < 5.6) & ~coil & (np.abs(aa - 3.0) < 0.6), "copper")
    m.fill((tube < 3.0) & (aa < 1.0) & ~coil & (z > 10.5), "lamp_blue")
    # clamps: a white saddle over the joint, bolted down either side
    clamp = (aa > 5.9) & (d > 57) & (d < 64) & (z >= 5) & (z <= 12.5) & (np.abs(d - 60.5) + 0.8 * np.maximum(z - 10, 0) < 3.9)
    m.fill(clamp, "white")
    m.fill(clamp & (aa > 7.5), "gunmetal")
    m.fill(clamp & (z > 11) & (np.abs(np.abs(d - 60.5) - 1.3) < 0.4) & (np.abs(aa - 6.7) < 0.4), "steel2")
    # an inner emitter lip that faces the horizon
    m.fill((d > 56) & (d <= 57.4) & (z >= 7) & (z <= 9) & (seg % 2 == 0) & (aa < 5), "lamp_blue")
    m.fill((d > 56.4) & (d <= 57.4) & (z >= 6) & (z <= 10) & ((seg % 2 == 1) | (aa >= 5)), "gunmetal")
    m.soft = False                                   # the windings are round already
    return m


def main():
    fast = "--fast" in sys.argv
    frame().export("vx_gate_frame", blend=not fast, preview=not fast)
    ring().export("vx_gate_ring", blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
