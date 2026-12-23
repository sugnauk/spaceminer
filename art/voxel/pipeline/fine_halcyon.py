"""Halcyon Coachworks' wider range in the fine style (fine_works.py): long
crimson coachwork over ivory, brass lines and lit glass. Units are hull voxels, x forward, port +y.

  mistral    S   racer: two fans of five blades that open when it boosts
  aurelia    M   cruiser: a glass bell with long ribbons that stream behind
"""
import numpy as np

from fine_small import cargo
from fine_works import Rig

R, R2, V, B, AM, W = "red2", "red_dark", "ivory", "brass", "lamp_amber", "window"
EDGE = {R2: R, R: "war_red"}


def hull(m, st, belt, y=0.0, top=2.2, bot=2.2, ribs=0.0):
    """Crimson coachwork over an ivory belly, a brass line between them."""
    on = m.loft(st, R, yc=y, top=top, bot=bot)
    m.paint(on & (m.Z < belt), V, only=(R,))
    m.paint(on & (np.abs(m.Z - belt) < 0.8), B, only=(R, V))
    if ribs:
        m.paint(on & (np.abs(np.mod(m.X, ribs) - ribs / 2) < 0.35) & (m.Z < belt), B, only=(V,))
    return on


def portholes(m, on, z, x0, x1, y0=0.0, step=4.0):
    m.paint(on & (np.hypot(np.mod(m.X, step) - step / 2, m.Z - z) < 1.15) & (m.X > x0) & (m.X < x1) & (m.AY > y0), W, only=(R, V))


def mistral():
    m = Rig(118, 74, 30, 0.5)

    hx, hy = 6.0, 10.4

    def blade(k):
        def draw():
            a, d = np.arctan2(m.AY - hy, -(m.X - hx)), np.hypot(m.X - hx, m.AY - hy)
            c, L, z = 0.05 + k * 0.035, 46 - k * 3.4, 14.6 + k * 1.1
            on = (np.abs(a - c) < 0.115) & (d < L) & (d > 2)
            m.fill(on & (np.abs(m.Z - z) < 0.75), R if k % 2 else V)
            m.fill(on & (np.abs(a - c) * d < 0.6) & (np.abs(m.Z - z) < 1.0), B)
            m.fill(on & (d > L - 2.4) & (np.abs(m.Z - z) < 0.9), B)
            m.fill(on & (d > L - 6) & (d < L - 4.6) & (np.abs(m.Z - z) < 0.9), "engine")
            m.fill((d < 3.4) & (np.abs(m.Z - z) < 0.75), B)
        return draw
    for k in range(5):
        m.pair("vx_wk_mistral_blade%d" % k, (hx, hy, 14.6 + k * 1.1), blade(k), flip=("sweep",), move="turn", axis="z", drive=["boost"], sweep=0.06 + k * 0.23)
    # the shoulder the fan is hinged on, drawn out of the hull
    m.loft([(-10, 0.8, 10, 11, 12), (0, 3.4, 8, 11, 13.6), (6, 4.2, 7.6, 11, 14), (14, 2.8, 8.4, 10.8, 13), (24, 0.6, 9.8, 10.4, 11)], R, yc=8.6, top=2.2, bot=2.2)
    on = hull(m, [(-44, 2.6, 8, 12, 15), (-30, 6, 4.6, 12, 18), (-8, 7.6, 3.4, 11.6, 20), (12, 7.4, 3.4, 11, 18.6), (30, 5, 5, 10.6, 15.6), (46, 2.4, 7, 10, 12.6), (57, 0.7, 8.8, 9.8, 10.8)], 9.4)
    m.paint(on & (m.X > 48), B)
    m.sheet(m.rect(14, 48, -1, 0.9), B, 1)
    for x in (24, 28, 32):
        m.paint(on & (np.abs(m.X - x - (m.Z - 11) * 0.6) < 0.6) & (m.Z > 10), B, only=(R,))
    m.canopy([(-12, 2.6, 16, 18, 21), (-5, 4.6, 15, 17.6, 24.6), (3, 4.6, 14, 17, 24), (11, 3.0, 13, 15.8, 20), (16, 1.0, 12, 15, 16.8)], B, bows=(-4, 5), rim=0.7)
    m.anchor("seat", 0, 0)
    m.fin([(-24, 15), (-40, 29), (-46, 29), (-40, 14)], 2.4, 0.42, 1.2, R, trim=B, tw=0.8, tip=V, tiph=2)
    m.tube((-40, 5.4, 11), (-20, 7.4, 11), 3.6, V)
    m.tube((-34, 6, 11), (-32, 6.2, 11), 4.2, B)
    m.bell(-46, 5.4, 11, 3.7, 6, shell=B)
    m.bell(-50, 0, 11.6, 3.4, 7, shell=B)
    m.barrel(10, 40, 7.4, 7, 1.0, mat=B, hot=AM)
    m.anchor("door", -6, -8)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(8, 7, -43)
    cargo(m, [(-24, 4), (-16, 4), (-8, 4)])
    return m


def aurelia():
    m = Rig(150, 88, 54, 0.72)
    cx, zc = 34.0, 24.0

    def ribbon(y0, z0, L, w, col):
        def draw():
            s = (cx - 22 - m.X) / L
            y = y0 + 5.4 * np.sin(s * 5.2) * np.clip(s, 0, 1)
            z = z0 + 2.4 * np.sin(s * 7.0)
            wide = w * (1 - 0.55 * np.clip(s, 0, 1)) * (1 + 0.16 * np.sin(m.X * 0.9))
            on = (s > 0) & (s < 1) & (np.abs(m.AY - y) < wide) & (np.abs(m.Z - z) < 1.1)
            m.fill(on, col)
            m.fill(on & (np.abs(m.AY - y) > wide - 1.1), B)
            m.fill(on & (np.mod(np.floor(m.X / 2.4), 3) == 0) & (np.abs(m.AY - y) < 1.0), "engine")
        return draw
    how = dict(flip=("sweep", "amp"), move="turn", axis="z", drive=["idle"], under=True)      # they come out from under the bell
    m.pair("vx_wk_aurelia_outer", (cx - 20, 21, 20), ribbon(21, 20, 72, 4.4, V), sweep=0.04, amp=0.11, wave=1.5, side=True, **how)
    m.pair("vx_wk_aurelia_inner", (cx - 20, 12.4, 14), ribbon(12.4, 14, 84, 3.4, R), sweep=0.0, amp=0.08, wave=1.9, **how)
    # the bell: a lit glass dome, deepest at the front, with a scalloped brim
    q = np.sqrt(((m.X - cx) / 1.0) ** 2 + (m.Y / 1.12) ** 2)
    e = ((m.X - cx + 8) / 36.0) ** 2 + (m.Y / 33.0) ** 2 + ((m.Z - zc) / 21.0) ** 2
    a = np.arctan2(m.Y, m.X - cx + 14)
    bell = (e < 1) & (m.X > cx - 26 + 2.4 * np.cos(a * 16))
    m.fill(bell, "glass")
    skin = bell & (e > 0.86)
    yz = np.arctan2(m.Z - zc, m.Y)
    spoke = np.abs(np.mod(yz / (2 * np.pi) * 12 + 0.5, 1.0) - 0.5) / 12 * 2 * np.pi * np.hypot(m.Y, m.Z - zc)
    m.paint(skin & (spoke < 1.1), B)
    m.paint(skin & (np.mod(yz / (2 * np.pi) * 6, 1.0) < 0.5) & (spoke > 1.1), R, only=("glass",))
    m.paint(skin & (m.X > cx + 24.4), B)
    m.paint(skin & (np.abs(m.X - cx - 10) < 1.0), B)
    m.paint(skin & (m.X < cx - 21.4), V)
    m.paint(skin & (np.abs(m.X - cx + 18) < 1.2), B)
    m.paint(skin & (np.abs(m.X - cx + 14) < 1.3) & (np.mod(yz / (2 * np.pi) * 48, 1.0) < 0.55), W)
    # saloon windows glow round the middle
    m.paint(skin & (np.abs(m.X - cx + 4) < 1.4) & (np.mod(yz / (2 * np.pi) * 36, 1.0) < 0.6), W, only=("glass", R))
    # the body behind it that carries the engine
    on = m.loft([(-40, 5, 16, 22, 28), (-24, 8.4, 13, 22, 32), (0, 10, 11.4, 22, 34), (16, 11, 11, 22, 35)], R, top=2.2, bot=2.2)
    m.paint(on & (np.abs(m.Z - 22) < 0.9), B, only=(R,))
    portholes(m, on, 26.4, -34, 8, 4)
    m.canopy([(12, 4, 38, 40, 44), (20, 7.4, 38, 41, 49), (30, 7.4, 38, 41, 49.6), (39, 5, 37, 40, 47), (45, 2, 34, 38, 42)], B, bows=(20, 30), rim=0.9)
    m.anchor("seat", 30, 0)
    m.bell(-50, 0, 22, 7.2, 11, shell=B)
    m.fin([(-14, 28), (-34, 47), (-44, 47), (-34, 26)], 0, 0, 1.8, R, trim=B, tw=1.0, tip=V, tiph=3)
    m.barrel(30, 66, 21, 14, 1.5, mat=B, hot=AM)
    m.anchor("door", 4, -11)
    m.edges(EDGE, 1.0)
    m.anchor("tractor", 0, 0)
    m.nav(20, 30, -40)
    cargo(m, [(-20, 5), (-10, 6), (0, 6)])
    return m


MODELS = {"vx_ship_" + f.__name__: f for f in (mistral, aurelia)}
# paint colour and wear for lived_in.finish
USED = {"mistral": (63, dict(dirt=0.5, chips=0.5)), "aurelia": (66, dict(dirt=0.5, chips=0.5))}
