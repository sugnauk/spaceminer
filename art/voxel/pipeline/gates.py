"""Jump gate portals (voxel), drawn by godot/src/galaxy/gates.gd. Run from the
repo root:

    python3 art/voxel/pipeline/gates.py [--fast]

vx_gate_frame  the gate's fixed structure: a plated torus with eight emitter
               nodes, radiator fins, four docking pylons with nav lights
vx_gate_ring   the inner coil ring (drawn separately so it spins: slow at
               idle, racing as the gate spools)

Both are put at scale 2 (3 world units a voxel): the frame's torus runs at
225 world units, the portal's event horizon inside the coils at ~170.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

N = 176          # grid size (x, y)
R_TORUS = 75.0   # torus centre line, voxels
NODES = 8


def _polar(m):
    x, y, z = m._grid()
    d = np.hypot(x, y)
    a = np.arctan2(y, x)
    return x, y, z, d, a


def _ang_near(a, centre, half):
    return np.abs(np.angle(np.exp(1j * (a - centre)))) <= half


def frame():
    m = V.Model(N, N, 22)
    x, y, z, d, a = _polar(m)
    rng = np.random.default_rng(7)
    # torus: oval cross-section, white hull plates over a gunmetal core
    tor = ((d - R_TORUS) / 9.0) ** 2 + ((z - 9.0) / 6.5) ** 2 <= 1.0
    m.fill(tor, "gunmetal")
    shell = tor & (((d - R_TORUS) / 9.0) ** 2 + ((z - 9.0) / 6.5) ** 2 > 0.55)
    panel = np.floor((a + np.pi) / (np.pi / 36)).astype(int)
    m.fill(shell & (panel % 2 == 0), "white")
    m.fill(shell & (panel % 2 == 1), "white2")
    # panel seams and a band round the crown
    seam = np.abs(((a + np.pi) % (np.pi / 36)) - 0.0) < 0.012
    m.fill(shell & seam, "gunmetal", only_solid=True)
    m.fill(tor & (np.abs(d - R_TORUS) < 1.2) & (z > 13), "steel2", only_solid=True)
    # inner lip: a dark channel the coils sit in
    lip = (d > 63) & (d < 68) & (z >= 3) & (z <= 14)
    m.fill(lip & ~tor, "steel")
    m.fill((d > 64.5) & (d < 66.5) & (z >= 12) & (z <= 14), "gunmetal")
    # radiator fins on the outside
    fin_a = ((a + np.pi) % (np.pi / 48)) < 0.018
    m.fill((d > 83) & (d < 90) & (z >= 5) & (z <= 12) & fin_a, "steel")
    # emitter nodes: heavy housings straddling the torus, hazard bands,
    # an emitter lens facing in and a beacon lamp on top
    for k in range(NODES):
        c = np.pi / NODES + k * 2 * np.pi / NODES
        u = x * np.cos(c) + y * np.sin(c)          # radial
        v = -x * np.sin(c) + y * np.cos(c)         # tangential
        house = (u > 66) & (u < 90) & (np.abs(v) < 8.5) & (z >= 1) & (z <= 17)
        bevel = (np.abs(v) - 8.5) + (z - 17) * 0.8 > -2.5
        m.fill(house & ~bevel, "gunmetal")
        m.fill(house & ~bevel & (z >= 15), "steel2", only_solid=True)
        m.fill((u > 74) & (u < 80) & (np.abs(v) < 8.6) & (z >= 15) & (z <= 16)
               & (np.mod(np.floor(v + u), 2) == 0), "hazard")
        m.fill((u > 74) & (u < 80) & (np.abs(v) < 8.6) & (z >= 15) & (z <= 16)
               & (np.mod(np.floor(v + u), 2) == 1), "hazard_k")
        m.fill((u > 66) & (u < 68.5) & (np.abs(v) < 4.5) & (z >= 6) & (z <= 12), "cyan")
        m.fill((u > 68.5) & (u < 70) & (np.abs(v) < 5.5) & (z >= 5) & (z <= 13), "steel")
        m.fill((u > 84) & (u < 87) & (np.abs(v) < 1.6) & (z >= 17) & (z <= 19), "lamp_white")
        m.fill((u > 89.5) & (u < 91) & (np.abs(v) < 6) & (z >= 4) & (z <= 12), "steel2")
        for vv in (-5.5, 5.5):
            m.fill((u > 86) & (u < 88) & (np.abs(v - vv) < 1) & (z >= 2) & (z <= 4), "lamp_amber")
    # docking pylons on the four quarters, red to port and green to starboard
    for k, lamp in enumerate(["lamp_green", "lamp_white", "lamp_red", "lamp_white"]):
        c = k * np.pi / 2
        u = x * np.cos(c) + y * np.sin(c)
        v = -x * np.sin(c) + y * np.cos(c)
        m.fill((u > 82) & (u < 100) & (np.abs(v) < 2.2) & (z >= 6) & (z <= 10), "steel")
        m.fill((u > 96) & (u < 101) & (np.abs(v) < 3.5) & (z >= 4) & (z <= 12), "gunmetal")
        m.fill((u > 100) & (u < 102) & (np.abs(v) < 1.5) & (z >= 7) & (z <= 9), lamp)
    # wear: grime and scorch on the plating
    solid = m.g != 0
    h = m.heights()
    grime = (rng.random((N, N)) < 0.05) & (h > 0)
    m.paint_top(grime & (np.hypot(*m.xy()) > 70), "steel2")
    scorch = (rng.random((N, N)) < 0.02) & (h > 0)
    m.paint_top(scorch & (np.abs(np.hypot(*m.xy()) - 68) < 4), "gunmetal")
    del solid
    m.anchor("lights", 0, 0, 18)
    return m


def ring():
    m = V.Model(N, N, 22)
    x, y, z, d, a = _polar(m)
    band = (d > 57) & (d < 64) & (z >= 5) & (z <= 12)
    m.fill(band, "gunmetal")
    seg = np.floor((a + np.pi) / (2 * np.pi / 24)).astype(int)
    frac = ((a + np.pi) % (2 * np.pi / 24)) / (2 * np.pi / 24)
    coil = band & (frac > 0.12) & (frac < 0.88) & (d > 58) & (d < 63)
    # coils: glowing windings, every third a darker clamp
    winding = np.mod(np.floor(frac * 14), 2) == 0
    m.fill(coil & winding & (seg % 3 != 0), "cyan")
    m.fill(coil & ~winding & (seg % 3 != 0), "cyan_dim")
    m.fill(coil & (seg % 3 == 0), "steel2")
    m.fill(band & ((frac <= 0.12) | (frac >= 0.88)) & (z >= 11), "white")
    # an inner emitter lip that faces the horizon
    m.fill((d > 56) & (d <= 57.5) & (z >= 7) & (z <= 10) & (seg % 2 == 0), "lamp_blue")
    return m


def main():
    fast = "--fast" in sys.argv
    frame().export("vx_gate_frame", blend=not fast, preview=not fast)
    ring().export("vx_gate_ring", blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
