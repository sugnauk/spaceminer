"""Halcyon Coachworks' wider range in the fine style (fine_works.py): smooth
crimson over ivory, brass lines and glass domes, one hull with nothing bolted
on. Units are hull voxels, x forward, port +y.

  riviera    S   tourer: a disc whose rim turns round a glass cabin
"""
import numpy as np

from fine_small import cargo
from fine_works import Rig
from fine_yards import ball

R, R2, V, B, AM = "red2", "red_dark", "ivory", "brass", "lamp_amber"
EDGE = {R2: R, R: "war_red"}


def hull(m, st, belt, y=0.0, top=2.2, bot=2.2, ribs=0.0):
    """Crimson coachwork over an ivory belly, a brass line between them."""
    on = m.loft(st, R, yc=y, top=top, bot=bot)
    m.paint(on & (m.Z < belt), V, only=(R,))
    m.paint(on & (np.abs(m.Z - belt) < 0.8), B, only=(R, V))
    if ribs:
        m.paint(on & (np.abs(np.mod(m.X, ribs) - ribs / 2) < 0.35) & (m.Z < belt), B, only=(V,))
    return on


def globe(m, x, y, z, r, ribs=8, frame=B):
    """A glass ball in a brass cage."""
    d = np.sqrt((m.X - x) ** 2 + (m.Y - y) ** 2 + (m.Z - z) ** 2)
    on = d < r
    m.fill(on, "glass")
    a = np.arctan2(m.Y - y, m.X - x)
    skin = on & (d > r - 1.5)
    m.paint(skin & (a > 0.2) & (a < 0.75) & (m.Z > z + r * 0.2) & (m.Z < z + r * 0.72), "engine_dim")
    m.paint(skin & (np.mod(a / (2 * np.pi) * ribs, 1.0) * 2 * np.pi / ribs * np.maximum(np.hypot(m.X - x, m.Y - y), 1) < 0.9), frame)
    for q in (0.0, 0.62):
        m.paint(skin & (np.abs(m.Z - z - r * q) < 0.7), frame)
    ball(m, x, y, z + r, 1.3, AM, yside=False)
    return on


def riviera():
    m = Rig(96, 68, 41, 0.5)
    zc = 20.0
    # the rim goes in first, so the hull closes over it fore and aft
    zr = zc - 3
    q = np.hypot(m.X - 1, m.Y)
    t = np.arctan2(m.Y, m.X - 1)
    thick = 1.7 + 8.0 * np.clip(1 - (q / 31.0) ** 2, 0, 1)

    def dress(on):
        # the same panels and brass lines on the disc and on its rim
        for k in range(16):
            a = np.abs(np.mod(t - k * np.pi / 8 + np.pi, 2 * np.pi) - np.pi)
            m.paint(on & (a * q < 0.7), B, only=(R, V))
        m.paint(on & (m.Z < zr - 0.6), V, only=(R,))

    def halo():
        ring = (q > 23.2) & (q < 31) & (np.abs(m.Z - zr) < thick)
        m.fill(ring, R)
        dress(ring)
        m.paint(ring & ((q < 24.6) | (q > 29.6)), B)
        wedge = np.mod(np.floor(t / (np.pi / 8)), 2) == 0
        lip = np.abs(np.mod(t / (np.pi / 8), 1.0) - 0.5) < 0.38
        m.paint(ring & wedge & lip & (q > 25.6) & (q < 28.6) & (m.Z > zr), "engine")
    m.part("vx_wk_riviera_halo", (1, 0, zr), halo, move="spin", axis="z", drive=["thrust", "boost"], rate=2.2, base=0.12, under=True)
    # a boat-tailed coach
    on = hull(m, [(-42, 3, 14, 18, 22), (-32, 8, 9, 18, 26), (-18, 11.4, 6.4, 17.6, 28), (0, 11.0, 6, 17, 27), (16, 10.4, 6.4, 16.6, 25), (30, 7, 9, 16, 21.4), (42, 2.6, 12.6, 15.6, 18), (47, 0.7, 14.6, 15.6, 16.6)], 14.6, ribs=6.0)
    m.paint(on & (m.X > 40), B)
    globe(m, 1, 0, 25, 11.4)
    m.fill((np.hypot(m.X - 1, m.Y) < 11.6) & (m.Z > 22) & (m.Z < 24.6), B)
    m.anchor("seat", 2, 0)
    # a shell, thin at its edge: the rim is drawn under it in flight
    disc = (q < 22.4) & (m.Z - zr < thick) & (m.Z - zr > thick - 1.4 - (22.4 - q) * 1.1) & (m.Z > zr - thick)
    m.fill(disc & ~on, R)
    dress(disc & ~on)
    m.paint(disc & ~on & (q > 21), B)

    m.fin([(-26, 24), (-38, 38.6), (-46, 39.4), (-42, 22)], 0, 0, 1.6, R, trim=B, tw=0.9, tip=V, tiph=2.4)
    m.bell(-46, 0, 18, 4.6, 8, shell=B)
    m.tube((-38, 8, 15), (-26, 9, 15), 3.4, V)
    m.bell(-43, 8, 15, 3.4, 6, shell=B)
    m.barrel(24, 44, 7, 12, 1.0, mat=B, hot=AM)
    m.anchor("door", -12, -12)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(20, 9, -40)
    cargo(m, [(-26, 5), (-18, 6), (14, 5)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (riviera,)}
# paint colour and wear for lived_in.finish
USED = {"riviera": (64, dict(dirt=0.5, chips=0.5))}
