"""Shield pylons (voxel): the three generators round a flagship in a capital
duel, drawn by godot/src/galaxy/battle_goals.gd through combat_view.gd. Run
from the repo root:

    python3 art/voxel/pipeline/shield_pylon.py [--fast]

vx_war_pylon_concord / _rust / _vharr: a three-armed emitter platform with a
tall core mast and a glowing crown, in each fleet's own materials.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

N = 44
H = 34
# hull, second hull, dark, trim, glow, dim glow
LOOKS = {
    "concord": ("ivory", "ivory2", "steel2", "gold", "teal_glow", "teal_glow_dim"),
    "rust": ("olive", "rusty", "gunmetal", "hazard", "green_glow", "green_glow_dim"),
    "vharr": ("red", "red2", "red_dark", "gunmetal2", "red_glow", "red_glow_dim"),
}


def pylon(look):
    hull, hull2, dark, trim, glow, dim = LOOKS[look]
    m = V.Model(N, N, H)
    x, y, z = m._grid()
    d = np.hypot(x, y)
    # base drum: a dark core with plated panels and a lit seam
    a = np.arctan2(y, x)
    panel = np.floor((a + np.pi) / (np.pi / 6)).astype(int)
    drum = (d < 10.5) & (z >= 6) & (z <= 13)
    m.fill(drum, dark)
    m.fill(drum & (d > 7.5) & (panel % 2 == 0), hull)
    m.fill(drum & (d > 7.5) & (panel % 2 == 1), hull2)
    m.fill(drum & (d > 9.3) & (z >= 9) & (z <= 10), dim, only_solid=True)
    # three arms out to emitter pods
    for k in range(3):
        c = k * 2 * np.pi / 3
        u = x * np.cos(c) + y * np.sin(c)
        v = -x * np.sin(c) + y * np.cos(c)
        arm = (u > 8) & (u < 17) & (np.abs(v) < 2.2) & (z >= 8) & (z <= 11)
        m.fill(arm, dark)
        m.fill(arm & (z == 11) & (np.abs(v) < 1.0), trim, only_solid=True)
        pod = (((u - 17.0) / 3.6) ** 2 + (v / 4.6) ** 2 <= 1.0) & (z >= 5) & (z <= 15)
        m.fill(pod, hull)
        m.fill(pod & (z >= 14), trim, only_solid=True)
        m.fill(((u - 17.0) ** 2 + v ** 2 < 4.0) & (z >= 14) & (z <= 18), glow)
        # fins between the arms, angled up (the Swarm's are longer spines)
        w = -u
        top = 13 + (w - 8) * (1.4 if look == "vharr" else 0.6)
        m.fill((w > 8) & (w < (15 if look == "vharr" else 12.5)) & (np.abs(v) < 1.0) & (z >= 8) & (z <= top), hull2)
    # the mast and its crown: stacked coils under a bright emitter
    m.fill((d < 4.2) & (z >= 13) & (z <= 25), dark)
    for zz in (15, 18, 21):
        m.fill((d < 6.0) & (z >= zz) & (z <= zz + 1), trim)
        m.fill((d < 5.0) & (z == zz + 2), dim)
    m.fill((d / 5.0) ** 2 + ((z - 28.0) / 5.0) ** 2 <= 1.0, glow)
    m.fill((d > 5.2) & (d < 7.2) & (z >= 27) & (z <= 28), hull)
    # wear
    rng = np.random.default_rng(11)
    grime = (rng.random((N, N)) < 0.06) & (m.heights() > 0) & (np.hypot(*m.xy()) > 7.5)
    m.paint_top(grime, dark)
    m.anchor("lights", 0, 0, 28)
    return m


def main():
    fast = "--fast" in sys.argv
    for look in LOOKS:
        pylon(look).export("vx_war_pylon_" + look, blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
