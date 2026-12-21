"""Beltbreaker planet outpost modules (voxel), v0.83. Run from the repo root:

    python3 art/voxel/pipeline/homestead.py [--fast]

The buildings you place on your land claim (godot/src/planets/outposts.gd,
surface_gen.gd "claim"), at the same 1.5 wu voxel as the rest of the ground
kit (terrain.py). The hab and solar array reuse vx_ter_hab and vx_ter_solar.

vx_hs_terminal   claim terminal: a prefab shed with a screen, beacon and flag mast
vx_hs_drill      ore drill: a derrick over a bore head with a hopper
vx_hs_silo       silo: a tall ribbed bin on legs with a chute
vx_hs_refinery   ground refinery: crusher hall, furnace stack and conveyor (2 cells)
vx_hs_geo        geothermal tap: a capped wellhead with steam stacks
vx_hs_lifesup    life support: scrubber tanks and a fan housing
vx_hs_garage     vehicle garage: a wide shed with a roller door (2 cells)
vx_hs_turret     turret: a twin-gun mount on a sandbagged plinth
vx_hs_uplink     comms uplink: a dish on a lattice tower
vx_hs_lab        drug lab (base revamp stage 8): a patched prefab with
                 sealed grow vats under green lamps, a cook still and a
                 tarp-covered crate stack (2 cells)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402


def grid(m):
    x, y, z = m._grid()
    return np.broadcast_arrays(x, y, z)


def pad(m, hx, hy, mat="ter_conc2", h=1.5):
    m.box(-hx, -hy, 0, hx, hy, h, mat)


def terminal():
    m = V.Model(44, 28, 40)
    pad(m, 21.5, 13.5)
    m.box(-16, -10, 1.5, 12, 10, 16, "white")
    m.box(-16, -10, 1.5, 12, -9, 3, "gunmetal")
    m.box(-17, -11, 16, 13, 11, 17.5, "orange")
    # door and a lit screen beside it
    m.box(-12, -10.6, 1.5, -6, -9.5, 12, "dark")
    m.box(-12, -10.8, 12, -6, -9.5, 13, "lamp_amber")
    m.box(-2, -10.6, 6, 8, -9.5, 12, "gunmetal2")
    m.box(-1, -10.9, 7, 7, -10.4, 11, "teal_glow")
    # roof dish box and a flag mast with a beacon
    m.box(-8, -2, 17.5, 2, 6, 20, "steel")
    m.box(16, -1, 1.5, 17.5, 0.5, 36, "steel2")
    m.box(17.5, -1, 28, 19.5, 0.5, 35, "orange")
    m.box(15.5, -1.5, 36, 18, 1, 38, "lamp_red")
    m.anchor("lamp", 17, 0, 37)
    return m


def drill():
    m = V.Model(42, 34, 44)
    x, y, z = grid(m)
    pad(m, 20.5, 16.5, "ter_conc")
    # a derrick: four legs tapering to the crown, cross braces in orange
    for sx in (-1, 1):
        for sy in (-1, 1):
            for zz in range(2, 36):
                k = 1.0 - (zz - 2) / 44.0
                px, py = sx * 11.0 * k, sy * 9.0 * k
                m.box(px - 0.7, py - 0.7, zz, px + 0.7, py + 0.7, zz + 1, "steel")
    for zz in range(8, 36, 8):
        k = 1.0 - (zz - 2) / 44.0
        rx, ry = 11.0 * k, 9.0 * k
        ring = (((np.abs(x) <= rx + 0.6) & (np.abs(np.abs(y) - ry) < 0.6)) | ((np.abs(y) <= ry + 0.6) & (np.abs(np.abs(x) - rx) < 0.6))) & (np.abs(z - zz) < 0.6)
        m.fill(ring, "orange")
    m.box(-4, -4, 35, 4, 4, 38, "gunmetal")
    m.box(-1, -1, 38, 1, 1, 41, "lamp_red")
    # the drill string and the bore head in the middle
    m.cylinder((0, 0, 1.5), 3.0, 4, "z", "gunmetal2")
    m.cylinder((0, 0, 5.5), 1.2, 30, "z", "bare_metal")
    m.box(-3, -3, 14, 3, 3, 18, "hazard")
    # a hopper and motor housing on one side
    m.box(10, -14, 1.5, 19, -6, 10, "olive")
    m.box(9, -15, 10, 20, -5, 12, "olive2")
    m.box(-19, 6, 1.5, -11, 14, 8, "gunmetal")
    m.box(-18, 5.5, 3, -12, 6, 6, "lamp_amber")
    m.anchor("lamp", 0, 0, 40)
    return m


def silo():
    m = V.Model(34, 34, 50)
    pad(m, 15.5, 15.5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box(sx * 9 - 1, sy * 9 - 1, 1.5, sx * 9 + 1, sy * 9 + 1, 12, "steel2")
    m.cylinder((0, 0, 10), 12, 4, "z", "steel", r2=12)
    m.cylinder((0, 0, 4), 4, 6, "z", "gunmetal", r2=11)
    m.cylinder((0, 0, 14), 12, 28, "z", "white")
    for zz in range(17, 42, 6):
        m.cylinder((0, 0, zz), 12.3, 1, "z", "white2")
    m.cylinder((0, 0, 26), 12.4, 1.6, "z", "orange")
    m.cylinder((0, 0, 42), 12, 4, "z", "steel", r2=3)
    m.box(-1.5, -13, 14, 1.5, -12, 40, "steel2")
    m.box(-2, -14, 2, 2, -10, 8, "dark")
    m.box(-1, -1, 46, 1, 1, 48, "lamp_amber")
    return m


def refinery():
    m = V.Model(150, 40, 46)
    pad(m, 74.5, 19.5)
    # crusher hall
    m.box(-70, -14, 1.5, -20, 16, 22, "steel")
    m.box(-71, -15, 22, -19, 17, 24, "gunmetal2")
    m.box(-62, -14.6, 1.5, -48, -13.5, 16, "dark")
    m.box(-62, -14.8, 16, -48, -13.5, 17, "hazard")
    for wx in range(-44, -22, 6):
        m.box(wx, -14.6, 12, wx + 3, -13.5, 16, "window_dim")
    # furnace with a tall stack, glowing mouth
    m.box(-14, -12, 1.5, 22, 14, 18, "rust")
    m.box(-15, -13, 18, 23, 15, 20, "gunmetal")
    m.box(-4, -12.6, 3, 10, -11.5, 10, "molten")
    m.cylinder((14, 6, 20), 4.5, 22, "z", "gunmetal2")
    m.cylinder((14, 6, 40), 5, 2, "z", "orange")
    # conveyor to the output bins
    m.box(22, -3, 12, 50, 3, 14, "dark")
    for bx in range(24, 50, 4):
        m.box(bx, -3.5, 10, bx + 1, 3.5, 12, "steel2")
    for i, bx in enumerate((48, 62)):
        m.box(bx - 6, -12, 1.5, bx + 6, 12, 14, "olive" if i == 0 else "ochre")
        m.box(bx - 6.5, -12.5, 14, bx + 6.5, 12.5, 15.5, "steel")
    m.anchor("lights", 0, -13, 16)
    return m


def geo():
    m = V.Model(38, 30, 44)
    pad(m, 18.5, 14.5, "ter_basalt")
    m.cylinder((0, 0, 1.5), 9, 6, "z", "gunmetal")
    m.cylinder((0, 0, 7.5), 6, 5, "z", "rust")
    m.box(-2, -10, 3, 2, -6, 8, "molten")
    for sx in (-11, 11):
        m.cylinder((sx, 4, 1.5), 3.2, 30 if sx < 0 else 24, "z", "white2")
        m.cylinder((sx, 4, 31.5 if sx < 0 else 25.5), 3.6, 1.5, "z", "orange")
    m.box(-11, 3, 10, 11, 5, 12, "pipe")
    m.box(-1, -1, 12.5, 1, 1, 15, "lamp_red")
    return m


def lifesup():
    m = V.Model(36, 26, 26)
    pad(m, 17.5, 12.5)
    for cx in (-9, 2):
        m.cylinder((cx, 3, 1.5), 5.5, 16, "z", "white")
        m.cylinder((cx, 3, 8), 5.7, 1.2, "z", "teal")
        m.cylinder((cx, 3, 17.5), 5.5, 1.5, "z", "steel", r2=2.5)
    m.box(9, -9, 1.5, 16, 9, 12, "gunmetal")
    m.cylinder((12.5, 0, 12), 4, 1.5, "z", "dark")
    m.box(-15, -10, 3, 9, -8.5, 5, "pipe")
    m.box(10, -9.6, 7, 15, -9, 9, "green_glow")
    return m


def garage():
    m = V.Model(150, 44, 34)
    x, y, z = grid(m)
    pad(m, 74.5, 21.5)
    # an arched shed
    body = ((x / 62.0) ** 4 < 1.0) & ((np.maximum(y, -18) / 1.0) <= 18) & (y >= -18) & (z >= 1.5) & ((z - 1.5) <= 22 - 8 * (np.abs(y) / 18.0) ** 2)
    m.fill(body, "steel")
    m.fill(body & (np.mod(np.floor(y + 100), 6) < 1), "steel2")
    m.box(-60, -18.5, 1.5, 60, -17.5, 4, "gunmetal")
    # two roller doors with hazard frames
    for dx in (-30, 30):
        m.box(dx - 18, -19, 1.5, dx + 18, -17.5, 16, "hazard_k")
        m.box(dx - 16, -19.4, 1.5, dx + 16, -17.5, 14, "gunmetal2")
        m.fill((np.abs(x - dx) < 16) & (y < -17.5) & (y > -19.4) & (z < 14) & (np.mod(np.floor(z), 2) == 0), "gunmetal")
        m.box(dx - 2, -19.6, 15, dx + 2, -18, 16.5, "lamp_amber")
    m.box(52, -6, 21, 60, 6, 25, "gunmetal")
    m.anchor("lights", 0, -19, 15)
    return m


def turret():
    m = V.Model(30, 30, 24)
    pad(m, 13.5, 13.5)
    m.cylinder((0, 0, 1.5), 11, 3, "z", "olive")
    m.cylinder((0, 0, 4.5), 9, 3, "z", "olive2")
    m.cylinder((0, 0, 7.5), 3.2, 4, "z", "gunmetal")
    m.box(-6, -6, 11, 6, 6, 17, "war_gun")
    m.box(-5, -6.6, 14, 5, -6, 15.5, "red_glow")
    for sx in (-3, 3):
        m.cylinder((sx, -6, 13.5), 1.2, 9, "y", "war_gun2")
    m.anchor("muzzle", 0, -15, 13)
    return m


def uplink():
    m = V.Model(30, 30, 56)
    x, y, z = grid(m)
    pad(m, 13.5, 13.5)
    for sx in (-1, 1):
        for sy in (-1, 1):
            for zz in range(2, 34):
                k = 1.0 - (zz - 2) / 50.0
                m.box(sx * 9 * k - 0.6, sy * 9 * k - 0.6, zz, sx * 9 * k + 0.6, sy * 9 * k + 0.6, zz + 1, "steel")
    m.box(-4, -4, 33, 4, 4, 36, "gunmetal")
    dish = ((x ** 2 + (y + 2) ** 2) <= 100) & (np.abs(z - 42 - 0.06 * (x ** 2 + (y + 2) ** 2) + 0.5 * (y + 2)) < 1.0)
    m.fill(dish, "white2")
    m.cylinder((0, -2, 36), 1, 10, "z", "steel2")
    m.box(-1, -3, 46, 1, -1, 48, "teal_glow")
    m.box(-1, -1, 52, 1, 1, 54, "lamp_red")
    return m


def lab():
    m = V.Model(150, 40, 40)
    x, y, z = grid(m)
    pad(m, 74.5, 19.5, "ter_conc")
    # a patched prefab: mismatched wall panels, blacked-out windows
    m.box(-68, -13, 1.5, -10, 15, 18, "gunmetal")
    for i, wx in enumerate(range(-68, -10, 10)):
        m.box(wx, -13.6, 1.5, wx + 9, -12.5, 17, "rust" if i % 2 else "olive2")
    m.box(-69, -14, 18, -9, 16, 19.5, "dark")
    m.box(-60, -14, 4, -52, -13.4, 12, "dark")
    m.box(-46, -14, 9, -36, -13.4, 13, "umbra_black")
    m.box(-30, -14, 9, -20, -13.4, 13, "umbra_black")
    m.box(-45, -14.2, 12.5, -37, -13.8, 13, "green_glow")
    # vents and a crooked exhaust stack
    m.box(-62, -4, 19.5, -54, 4, 23, "steel2")
    m.cylinder((-24, 6, 19.5), 3, 14, "z", "gunmetal2")
    m.cylinder((-24, 6, 33.5), 3.6, 1.5, "z", "umbra_violet")
    # sealed grow vats in a row under lamp bars
    for vx in (-2, 14, 30):
        m.cylinder((vx, 0, 1.5), 6.5, 14, "z", "white2")
        m.cylinder((vx, 0, 5), 6.7, 6, "z", "umbra_violet")
        m.cylinder((vx, 0, 15.5), 6.5, 1.5, "z", "steel", r2=3)
        m.box(vx - 1, -6.9, 6, vx + 1, -6.6, 10, "green_glow")
    m.box(-8, -1, 22, 38, 1, 23.5, "steel2")
    for lx in (-2, 14, 30):
        m.box(lx - 4, -2, 20.5, lx + 4, 2, 22, "green_glow")
    for px in (-8, 38):
        m.box(px - 0.8, -0.8, 1.5, px + 0.8, 0.8, 22, "steel")
    # the cook still: a copper-dark boiler and coil
    m.cylinder((50, -2, 1.5), 5, 12, "z", "rust")
    m.cylinder((50, -2, 13.5), 2, 6, "z", "gunmetal2")
    m.box(50, -3, 18, 60, -1, 19.5, "pipe")
    m.box(57, -8, 1.5, 63, 4, 8, "gunmetal")
    m.box(52, -8.4, 4, 55, -7.8, 6, "red_glow")
    # a crate stack under a tarp
    m.box(62, 2, 1.5, 72, 14, 8, "olive")
    m.box(64, 4, 8, 72, 14, 13, "olive2")
    m.box(61.5, 1.5, 12.5, 72.5, 14.5, 14, "umbra_black")
    m.anchor("lights", 0, -13, 16)
    return m


def main():
    fast = "--fast" in sys.argv
    kw = dict(blend=not fast, preview=not fast)
    terminal().export("vx_hs_terminal", **kw)
    drill().export("vx_hs_drill", **kw)
    silo().export("vx_hs_silo", **kw)
    refinery().export("vx_hs_refinery", **kw)
    geo().export("vx_hs_geo", **kw)
    lifesup().export("vx_hs_lifesup", **kw)
    garage().export("vx_hs_garage", **kw)
    turret().export("vx_hs_turret", **kw)
    uplink().export("vx_hs_uplink", **kw)
    lab().export("vx_hs_lab", **kw)


if __name__ == "__main__":
    main()
