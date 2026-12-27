"""Shield pylons (voxel): the three generators round a flagship in a capital
duel, drawn by godot/src/galaxy/battle_goals.gd through combat_view.gd. Run
from the repo root:

    python3 art/voxel/pipeline/shield_pylon.py

vx_war_pylon_concord / _rust / _vharr: a three-armed emitter platform with a
tall core mast and a glowing crown, in each fleet's own materials.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402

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
    m = finer.Model(N, N, H + 2)
    x, y, z = np.broadcast_arrays(*m._grid())
    d = np.hypot(x, y)
    a = np.arctan2(y, x)
    # the base drum: eight plates bevelled top and foot, a lit seam round it
    seam = np.abs(np.mod(a * 8 / np.pi, 2) - 1) * d * np.pi / 8 < 0.35
    roll = np.maximum(np.abs(z - 10) - 2.6, 0)
    drum = (d < 10.6 - roll) & (z > 6) & (z < 14)
    m.fill(drum, dark)
    plate = drum & (d > 7.4) & ~seam
    m.fill(plate, hull)
    m.fill(plate & (z > 12.4), hull2)
    m.fill(drum & (d > 9.6) & (np.abs(z - 9.75) < 0.8), dark)
    m.fill(drum & (d > 9.6) & (np.abs(z - 9.75) < 0.3) & ~seam, dim)
    m.fill((d < 7.4) & (d > 6.4) & (z > 12) & (z < 14.5), trim)
    for k in range(16):                                       # bolts round the lid
        t = (k + 0.5) * np.pi / 8
        m.dot(8.6 * np.cos(t), 8.6 * np.sin(t), 14, trim if k % 2 else dark, 0.45)
    m.fill((d < 6) & (z > 3.5 + d * 0.3) & (z < 7), dark)      # what hangs under it
    m.fill((d < 1.6) & (z > 1.5) & (z < 5), trim)
    # three arms out to emitter pods, pipes along them
    for k in range(3):
        c = k * 2 * np.pi / 3
        u = x * np.cos(c) + y * np.sin(c)
        v = -x * np.sin(c) + y * np.cos(c)
        arm = (u > 8) & (u < 17) & (np.abs(v) < 2.6 - (u - 8) * 0.08) & (np.abs(z - 9.5) < 1.8)
        m.fill(arm, dark)
        m.fill(arm & (z > 10.5) & (np.abs(v) < 1.3), hull2)
        m.fill(arm & (z > 10.5) & (np.abs(v) < 1.3) & (np.mod(u, 2.5) < 0.5), trim)
        for s in (-1, 1):
            m.fill((u > 8) & (u < 15) & (np.hypot(v - s * 2.0, z - 11.3) < 0.55), "pipe" if look != "vharr" else dark)
        e = ((u - 17.0) / 3.8) ** 2 + (v / 4.8) ** 2
        cap = 1 - np.maximum(np.abs(z - 10) - 4.0, 0) * 0.32
        pod = (e <= cap) & (z > 4.5) & (z < 15.5)
        m.fill(pod, hull)
        m.fill(pod & (e > 0.55) & (np.abs(z - 8.5) < 0.6), dark)
        m.fill(pod & (z > 13.8), trim)
        m.fill(pod & (e > 0.55) & (np.mod(v + 20, 2.4) < 0.5) & (z > 9.8) & (z < 13), hull2)
        q = np.hypot(u - 17.0, v)
        m.fill((q < 2.6) & (z > 14.5) & (z < 16.5), dark)
        m.fill((q < 1.9) & (z > 14.5) & (z < 19 - q * 0.9), glow)
        for t in range(3):                                    # claws round each emitter
            g = c + t * 2 * np.pi / 3
            px, py = 17 * np.cos(c), 17 * np.sin(c)
            m.bar((px + 2.6 * np.cos(g), py + 2.6 * np.sin(g), 15), (px + 2.2 * np.cos(g), py + 2.2 * np.sin(g), 18.4), 0.5, trim, 0.35)
        # fins between the arms, raked back (the Swarm's are long spines)
        w = -u
        if look == "vharr":
            tip = (-15.5 * np.cos(c), -15.5 * np.sin(c), 24)
            m.bar((-8 * np.cos(c), -8 * np.sin(c), 9), (-12.5 * np.cos(c), -12.5 * np.sin(c), 14), 1.9, hull2, 1.3)
            m.bar((-12.5 * np.cos(c), -12.5 * np.sin(c), 14), tip, 1.3, hull2, 0.4)
            m.dot(*tip, glow, 0.6)
        else:
            fin = (w > 8) & (w < 13.5) & (np.abs(v) < 0.8) & (z > 7.5) & (z < 13 + (w - 8) * 0.8)
            m.fill(fin, hull2)
            m.fill(fin & ((w > 12.8) | (z > 12.2 + (w - 8) * 0.8)), trim)
    # the mast: stacked coils, and the emitter held in a cage
    m.fill((d < 4.2 - (z - 13) * 0.08) & (z > 13) & (z < 26), dark)
    for zz in (15, 18, 21):
        m.fill((d < 6.2 - np.abs(z - zz - 1) * 0.5) & (np.abs(z - zz - 1) < 1.05), trim)
        m.fill((d < 5.2) & (np.abs(z - zz - 2.4) < 0.3), dim)
    m.fill((d < 4.8) & (np.mod(a * 6 / np.pi, 2) < 0.5) & (z > 14) & (z < 25), dark)
    m.ellipsoid((0, 0, 28.5), (4.4, 4.4, 4.8), glow)
    m.fill((d > 5.2) & (d < 7.0) & (np.abs(z - 27.8) < 0.8), hull)
    m.fill((d > 6.4) & (d < 7.0) & (np.abs(z - 27.8) < 0.3), dim)
    for k in range(6):
        t = (k + 0.5) * np.pi / 3
        c, s = np.cos(t), np.sin(t)
        m.bar((4 * c, 4 * s, 24), (6 * c, 6 * s, 27.6), 0.6, trim)
        m.bar((6 * c, 6 * s, 27.6), (3.2 * c, 3.2 * s, 33), 0.5, hull2 if look != "vharr" else dark, 0.35)
    m.anchor("lights", 0, 0, 28)
    m.extra["true_shade"] = True
    return m


def main():
    for look in LOOKS:
        pylon(look).export("vx_war_pylon_" + look, blend=False, preview=False)


if __name__ == "__main__":
    main()
