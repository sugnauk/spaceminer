"""The two auction houses (stations/auction_house.gd): The Round, a wood and
brass room with seats round a turning stage, and The Drop, a dock where the ship
hangs over open space.

  python3 art/voxel/pipeline/auction.py

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel =
NORTH, z = up; the camera sees top and SOUTH (-y) faces.

| Model | What |
|---|---|
| vx_au_stage | the turning stage |
| vx_au_tier0..2, _aisle | a row of seats, 20 degrees of the ring, and one with steps through it; "b" is its seat backs, drawn over whoever sits there |
| vx_au_rostrum | the auctioneer's desk |
| vx_au_wall | panelling with an arched window on space |
| vx_au_board, _b | the board over the stage, for each house |
| vx_au_paddle, _hot | a bidder's paddle, and one just raised |
| vx_au_gantry | a stretch of raised walkway |
| vx_au_cab | the crane cab The Drop is called from |
| vx_au_flood | a mast of floodlights |
| vx_au_edge | the rim of the open doors |
| vx_au_door, _b | the way in from the station, for each house |
"""

import math

import numpy as np

import finer as FN
import voxlib as V

rng = np.random.default_rng(3)


class Model(V.Model):
    """A coarse model whose masks may be of fewer axes than its grid."""

    def fill(self, mask, mat, **k):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **k)


class Fine(FN.Model):
    def fill(self, mask, mat, **k):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **k)


def grid(m):
    return m._grid()


def tier(name, ri, step, cloth, cloth2, aisle=False, deg=20, wood=("wood_warm2", "bark"), trim="brass", lamp="lamp_amber", part=0):
    W = 26
    ro = ri + W
    mid = ri + W / 2
    half = ro * math.sin(math.radians(deg / 2)) + 2
    zt = 5 + 6 * step
    m = Model(W + 12, int(2 * half) + 2, zt + 14)
    X, Y, Z = grid(m)
    R = np.hypot(X + mid, Y)
    A = np.degrees(np.arctan2(Y, X + mid))
    S = A / 180 * np.pi * mid
    on = (R >= ri) & (R < ro) & (np.abs(A) <= deg / 2 + 0.12)
    m.fill(on & (Z < zt), "bark2")
    # riser: panels with a lit line under the nosing
    m.fill(on & (R < ri + 1) & (Z < zt), wood[1])
    m.fill(on & (R < ri + 1) & (np.mod(np.floor(S / 1), 12) == 0) & (Z < zt), "bark2")
    m.fill(on & (R < ri + 1) & (Z >= zt - 3) & (Z < zt - 2), lamp)
    # boards run round the ring
    b = np.floor(R - ri)
    top = on & (Z >= zt - 1) & (Z < zt)
    m.fill(top, wood[0])
    m.fill(top & (np.mod(b, 5) == 4), wood[1])
    m.fill(top & (np.mod(np.floor(S) + b // 5 * 9, 23) == 0), wood[1])
    m.fill(top & (b < 2), trim)
    n = 5
    pitch = deg / n
    if aisle:
        # three steps up through the row, a rail with a globe either side
        w = np.abs(S) < 13
        for k in range(3):
            m.fill(on & w & (R < ri + 3 + 3 * k) & (R >= ri + 3 * k) & (Z >= zt - 6 + 2 * k), "empty")
        m.fill(on & w & (Z >= zt - 1) & (Z < zt), "red_dark")
        m.fill(on & w & (np.abs(S) > 11.4) & (Z >= zt - 1) & (Z < zt), "gold2")
        for s in (-1, 1):
            d = np.hypot(R - ri - 3, S - s * 15)
            m.fill((d < 1.1) & (Z >= zt) & (Z < zt + 9), trim)
            m.fill(((R - ri - 3) ** 2 + (S - s * 15) ** 2 + (Z - zt - 10.5) ** 2 < 4.6), "lamp_white")
    for i in range(n):
        a0 = (i + 0.5) * pitch - deg / 2
        sc = a0 / 180 * np.pi * mid
        if aisle and abs(sc) < 20:
            continue
        s = S - sc
        c = cloth if (i + step) % 4 else cloth2
        seat = (np.abs(s) < 4.2) & (R >= ri + 10) & (R < ri + 18)
        m.fill(on & seat & (Z >= zt) & (Z < zt + 3), "dark")
        m.fill(on & seat & (Z >= zt + 3) & (Z < zt + 5), c)
        back = (np.abs(s) < 4.2) & (R >= ri + 18) & (R < ri + 20.5)
        m.fill(on & back & (Z >= zt) & (Z < zt + 12), c)
        m.fill(on & back & (Z >= zt + 11) & (Z < zt + 12), trim)
        m.fill(on & back & (R >= ri + 19.5) & (Z < zt + 11) & (Z >= zt), wood[1])
        for q in (-1, 1):
            m.fill(on & (np.abs(s - q * 5) < 0.9) & (R >= ri + 11) & (R < ri + 20) & (Z >= zt) & (Z < zt + 7), wood[0])
    BK = np.broadcast_to((R >= ri + 17.99) & (R < ri + 20.5) & (Z >= zt) & ~((np.abs(S) < 17) if aisle else (R < 0)), m.g.shape)
    m.g = np.where(BK, m.g, 0) if part else np.where(BK, 0, m.g)
    m.export(name, blend=False, preview=False)


def stage(name, r):
    m = Model(2 * r + 4, 2 * r + 4, 8)
    X, Y, Z = grid(m)
    R = np.hypot(X, Y)
    A = np.arctan2(Y, X)
    m.fill((R < r) & (Z < 5), "war_gun2")
    m.fill((R < r) & (R > r - 3) & (Z < 6), "brass")
    m.fill((R < r - 3) & (R > r - 5) & (Z < 5), "fire_yellow")
    top = (Z >= 4) & (Z < 5)
    in_ = R < r - 5
    m.fill(top & in_, "corv_navy2")
    seg = np.floor((A + np.pi) / (np.pi / 12))
    fr = (A + np.pi) / (np.pi / 12) - seg
    m.fill(top & in_ & (R > r * 0.56) & (np.mod(seg, 2) == 0), "corv_navy")
    m.fill(top & in_ & (R > r * 0.56) & (np.abs(fr - 0.0) * R * (np.pi / 12) < 1), "gold2")
    m.fill((R < r * 0.56) & (R > r * 0.56 - 3) & (Z < 6), "gunmetal")
    m.fill(top & (R < r * 0.56 - 3), "steel2")
    m.fill(top & (R < r * 0.56 - 3) & (np.mod(np.floor(R / 9), 2) == 0), "gunmetal")
    m.fill(top & (R < r * 0.56 - 3) & (np.abs(fr) * R * (np.pi / 12) < 1), "dark")
    m.fill(top & (R < 15), "brass")
    m.fill(top & (R < 11), "corv_navy2")
    # a gavel laid into the hub
    m.fill(top & (np.abs(X - Y) < 2) & (np.abs(X + Y) < 13), "gold")
    m.fill(top & (np.abs(X - Y) < 7) & (X + Y > 4) & (X + Y < 13), "gold")
    for k in range(24):
        a = k * np.pi / 12 + np.pi / 24
        m.fill((np.hypot(X - (r - 10) * np.cos(a), Y - (r - 10) * np.sin(a)) < 1.6) & (Z < 6), "lamp_white")
    m.export(name, blend=False, preview=False)


def board(name, rough=False, w=150, h=62):
    m = Model(w, 8, h + 6)
    X, Y, Z = grid(m)
    frame = "gunmetal" if rough else "wood_warm2"
    trim = "rust2" if rough else "brass"
    m.fill((np.abs(X) < w / 2 - 1) & (Z < h), frame)
    m.fill((np.abs(X) < w / 2 - 2) & (Z < h - 1) & (Z > 1) & (Y < -2), trim)
    m.fill((np.abs(X) < w / 2 - 5) & (Z > 4) & (Z < h - 4) & (Y < -2), "empty")
    m.fill((np.abs(X) < w / 2 - 5) & (Z > 4) & (Z < h - 4) & (Y >= -2) & (Y < -1), "dark")
    m.fill((np.abs(X) < w / 2 - 5) & (Z > 4) & (Z < h - 4) & (Y >= -2) & (Y < -1) & (np.mod(np.floor(Z), 9) == 0), "gunmetal2")
    if rough:
        m.fill((np.abs(X) < w / 2) & (Z < 5) & (Y < -2) & (np.mod(np.floor((X + Z) / 4), 2) == 0), "hazard")
    for x in range(-60, 61, 20):
        m.fill((np.abs(X - x) < 2) & (Z >= h) & (Z < h + 3) & (Y < 0), "lamp_amber" if not rough else "lamp_red")
    m.export(name, blend=False, preview=False)


def rostrum(name):
    m = Fine(56, 36, 40)
    X, Y, Z = m._grid()
    # two round steps, a bowed front in panels, a sloped desk with the block and gavel
    for r, z in ((26, 2), (23, 4)):
        m.fill((np.hypot(X, (Y - 4) * 1.5) < r) & (Z < z), "wood_warm2")
        m.fill((np.hypot(X, (Y - 4) * 1.5) < r) & (np.hypot(X, (Y - 4) * 1.5) > r - 1) & (Z >= z - 1) & (Z < z), "brass")
    q = np.hypot(X, (Y - 6) * 1.25)
    a = np.arctan2(Y - 6, X)
    wall = (q < 19) & (q > 16) & (Y < 6)
    m.fill(wall & (Z >= 4) & (Z < 20), "wood_warm")
    rib = np.mod(np.floor((a + np.pi) / (np.pi / 14)), 2) == 0
    m.fill((q < 19.4) & (q >= 18.2) & (Y < 6) & (Z >= 6) & (Z < 17) & ~rib, "wood_warm2")
    m.fill((q < 20) & (q > 15.5) & (Y < 6) & (Z >= 19) & (Z < 21), "brass")
    m.fill((q < 20) & (q > 17) & (Y < 6) & (Z >= 4) & (Z < 6), "bark2")
    m.fill((q < 19.6) & (q >= 18.4) & (Y < 6) & (Z >= 17.5) & (Z < 18.5), "lamp_amber")
    # crest: a gold gavel on navy
    m.fill((np.hypot(X, Z - 12) < 5.5) & (q < 20) & (q > 18) & (Y < 0), "corv_navy")
    m.fill((np.hypot(X, Z - 12) < 5.5) & (np.hypot(X, Z - 12) > 4.6) & (q < 20.5) & (q > 18) & (Y < 0), "gold")
    m.fill((np.abs(X - Z + 12) < 1) & (np.hypot(X, Z - 12) < 4) & (q < 20.5) & (q > 18) & (Y < 0), "gold")
    m.fill((np.abs(X - Z + 12) < 2.6) & (X + Z - 12 > 1.4) & (X + Z - 12 < 4.6) & (q < 20.5) & (q > 18) & (Y < 0), "gold")
    m.fill((np.abs(X) < 9) & (Y > -9) & (Y < -2) & (Z >= 20) & (Z < 22 + (Y + 9) * 0.25), "wood_warm2")
    m.fill((np.abs(X + 3) < 4) & (Y > -8) & (Y < -3) & (Z >= 22 + (Y + 9) * 0.25) & (Z < 22.6 + (Y + 9) * 0.25), "fabric_oat")
    m.fill((np.hypot(X - 6, Y + 5) < 2) & (Z >= 20) & (Z < 24), "bark")
    m.bar((4, -5, 25.5), (9, -5, 25.5), 1.4, "wood_warm")
    m.bar((6.5, -5, 25.5), (12, -1, 26), 0.6, "brass")
    for s in (-1, 1):
        m.bar((s * 17, 4, 20), (s * 17, 4, 30), 0.6, "brass")
        m.ellipsoid((s * 17, 4, 31.5), (2.2, 2.2, 2.2), "lamp_white")
    m.export(name, blend=False, preview=False)


def wall(name, window=True):
    m = Fine(48, 12, 74)
    X, Y, Z = m._grid()
    m.fill((Y > -1) & (Z < 72), "corv_navy2")
    m.fill((Y > -3) & (Z < 16), "wood_warm2")
    m.fill((Y > -4) & (Z < 16) & (Z >= 14.5), "brass")
    m.fill((Y > -3.6) & (Z < 13) & (Z > 2) & (np.mod(np.abs(X) + 2, 8) > 2), "wood_warm")
    arch = (np.abs(X) < 17) & (Z >= 20) & ((Z < 48) | (np.hypot(X, Z - 48) < 17))
    arch2 = (np.abs(X) < 19) & (Z >= 18) & ((Z < 48) | (np.hypot(X, Z - 48) < 19))
    if window:
        m.fill(arch2 & (Y > -2.4), "brass")
        m.fill(arch & (Y < 1.5), "empty")
        m.fill(arch & (Y >= 1.5), "umbra_black2")
        r = rng.random(m.g.shape[::2])
        st = rng.random((m.g.shape[0], m.g.shape[2]))
        yi = np.nonzero(m._grid()[1][0, :, 0] >= 1.5)[0][0]
        x, z = X[:, 0, 0][:, None], Z[0, 0, :][None, :]
        ar = (np.abs(x) < 17) & (z >= 20) & ((z < 48) | (np.hypot(x, z - 48) < 17))
        pl = np.hypot(x - 10, z - 14) < 26
        L = m.g[:, yi, :]
        L[ar & (st > 0.985)] = V.M["fire_white"]
        L[ar & (st > 0.975) & (st < 0.985)] = V.M["corv_navy"]
        L[ar & pl] = V.M["blue"]
        L[ar & pl & (np.hypot(x - 15, z - 8) < 24)] = V.M["corv_navy"]
        L[ar & pl & (np.hypot(x - 10, z - 14) > 25)] = V.M["cyan"]
        m.g[:, yi, :] = L
        m.fill((np.abs(X) < 0.6) & (Z >= 20) & (Z < 65) & (Y > -1) & (Y < 1.5), "brass")
        m.fill((np.abs(Z - 47) < 0.6) & (np.abs(X) < 17) & (Y > -1) & (Y < 1.5), "brass")
    for s in (-1, 1):
        m.fill((np.abs(X - s * 22.5) < 1.6) & (Y > -4.5) & (Z < 68), "wood_warm2")
        m.fill((np.abs(X - s * 22.5) < 1.6) & (Y > -5) & (Z < 69) & (Z > 65), "gold")
    m.fill((Y > -4) & (Z >= 69), "corv_navy2")
    m.fill((Y > -5) & (Z >= 69) & (Z < 71), "brass")
    m.export(name, blend=False, preview=False)


# --------------------------------------------------- the drop
def gantry(name):
    m = Fine(64, 26, 34)
    X, Y, Z = m._grid()
    m.fill((Z >= 14) & (Z < 16) & (np.abs(Y) < 12), "gunmetal2")
    m.fill((Z >= 15) & (Z < 16) & (np.abs(Y) < 11) & (np.mod(np.floor(X * 2), 4) > 0) & (np.mod(np.floor(Y * 2), 4) > 0), "steel2")
    m.fill((Z >= 12) & (Z < 16.5) & (np.abs(np.abs(Y) - 12) < 1), "rust2")
    m.fill((Z >= 12) & (Z < 16.5) & (Y < -11) & (np.mod(np.floor((X + Z) / 4), 2) == 0), "hazard")
    for x in (-28, 0, 28):
        for y in (-11, 11):
            m.bar((x, y, 0), (x, y, 13), 1.3, "gunmetal")
            m.fill((np.abs(X - x) < 2.4) & (np.abs(Y - y) < 2) & (Z < 1.5), "steel2")
    for x in (-28, 0):
        m.bar((x, -11, 1), (x + 28, -11, 12), 0.7, "rust")
        m.bar((x + 28, -11, 1), (x, -11, 12), 0.7, "rust")
    for y in (-11.5, 11.5):
        for z in (21, 26):
            m.bar((-31.5, y, z), (31.5, y, z), 0.6, "steel")
        for x in range(-30, 31, 12):
            m.bar((x, y, 16), (x, y, 26), 0.6, "steel2")
    for x in (-20, 8):
        m.fill((np.abs(X - x) < 4) & (Y < -12) & (Z >= 20) & (Z < 25.5), "lamp_amber")
    m.export(name, blend=False, preview=False)


def cab(name):
    m = Fine(48, 42, 50)
    X, Y, Z = m._grid()
    b = (np.abs(X) < 18) & (np.abs(Y) < 14)
    m.fill(b & (Z < 4), "gunmetal2")
    m.fill(b & (Z >= 4) & (Z < 14), "opt_yellow")
    m.fill(b & (Z >= 14) & (Z < 16), "gunmetal")
    m.fill((np.abs(X) < 17) & (np.abs(Y) < 13) & (Z >= 6) & (Z < 32), "empty")
    m.fill(b & (Z < 8) & (Z >= 5) & (Y < -13) & (np.mod(np.floor((X + Z) / 4), 2) == 0), "hazard_k")
    for x in (-17, -6, 6, 17):
        for y in (-13, 13):
            m.bar((x, y, 15), (x, y, 30), 0.8, "opt_yellow")
    # open front, a roof you see past, horns and a lamp
    m.fill((np.abs(X) < 19) & (Y > 2) & (Y < 15) & (Z >= 30) & (Z < 33), "opt_yellow")
    m.fill((np.abs(X) < 19) & (Y > 2) & (Y < 15) & (Z >= 32) & (Z < 33), "opt_yellow2")
    for s in (-1, 1):
        m.bar((s * 19, -6, 22), (s * 19, -14, 22), 1.6, "steel", r2=4)
        m.bar((s * 16, 9, 33), (s * 4, 9, 48), 0.7, "gunmetal")
    m.bar((-6, -15, 12), (6, -15, 12), 1, "bark")
    m.fill((np.hypot(X, Y - 9) < 3) & (Z >= 33) & (Z < 37), "lamp_amber")
    m.fill((np.abs(X) < 7) & (Y > -13) & (Y < -8) & (Z >= 4) & (Z < 17), "wood_warm2")
    m.fill((np.hypot(X + 3, Y + 10) < 2) & (Z >= 17) & (Z < 19), "bark")
    m.bar((0, -10, 19.4), (4, -10, 19.4), 1.3, "steel")
    m.export(name, blend=False, preview=False)


def flood(name):
    m = Fine(34, 20, 84)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 6) & (np.abs(Y) < 6) & (Z < 4), "gunmetal2")
    for s in (-1, 1):
        for q in (-1, 1):
            m.bar((s * 3, q * 3, 3), (s * 3, q * 3, 68), 0.7, "rust2")
    for z in range(6, 66, 8):
        m.bar((-3, -3, z), (3, -3, z + 8), 0.5, "gunmetal")
        m.bar((3, 3, z), (-3, 3, z + 8), 0.5, "gunmetal")
    m.fill((np.abs(X) < 15) & (np.abs(Y + 2) < 3) & (Z >= 66) & (Z < 82), "gunmetal")
    for x in (-10, 0, 10):
        for z in (70, 78):
            m.fill((np.hypot(X - x, Z - z) < 3.6) & (Y < -4.4), "lamp_white")
    m.export(name, blend=False, preview=False)


def edge(name):
    m = Fine(16, 16, 8)
    X, Y, Z = m._grid()
    m.fill(Z < 4, "gunmetal2")
    m.fill((Z >= 3) & (Z < 4) & (np.mod(np.floor((X + Y) / 4), 2) == 0), "hazard")
    m.fill((Z >= 3) & (Z < 4) & (np.mod(np.floor((X + Y) / 4), 2) != 0), "hazard_k")
    m.fill((X > 5) & (Z < 5.5), "steel2")
    m.fill((X > 6.5) & (Z >= 4) & (Z < 5.5) & (np.abs(np.mod(Y, 8) - 4) < 2), "lamp_amber")
    m.export(name, blend=False, preview=False)


def paddle(name, c):
    m = Fine(10, 6, 16)
    X, Y, Z = m._grid()
    m.bar((0, 0, 0), (0, 0, 7), 0.6, "wood_warm")
    m.fill((np.hypot(X, Z - 10.5) < 4.6) & (np.abs(Y) < 1), "brass")
    m.fill((np.hypot(X, Z - 10.5) < 3.8) & (np.abs(Y) < 1), c)
    m.export(name, blend=False, preview=False)


def door(name, rough=False):
    m = Fine(64, 18, 54)
    X, Y, Z = m._grid()
    ax = np.abs(X)
    frame = "gunmetal" if rough else "wood_warm2"
    trim = "rust2" if rough else "brass"
    way = (ax < 21) & (Z < 46)
    m.fill((ax < 30) & (Y > -5) & (Z < 52), frame)
    m.fill((ax < 31.5) & (Y > -6.5) & (Z >= 49) & (Z < 52), trim)
    m.fill((ax < 31) & (ax > 21) & (Y > -5.6) & (Z < 4), "gunmetal2" if rough else "bark2")
    m.fill((ax < 23) & (Z < 48) & (Y < -4), trim)
    m.fill(way & (Y < 1), "empty")
    if rough:
        # a yellow shutter half up, red light under it
        m.fill(way & (Y >= 1) & (Y < 2), "dark")
        m.fill(way & (Z > 26) & (Y > -3) & (Y < 1), "opt_yellow")
        m.fill(way & (Z > 26) & (Y > -3) & (Y < 1) & (np.mod(np.floor(Z), 5) == 0), "opt_yellow2")
        m.fill(way & (Z > 26) & (Z < 30) & (Y > -4) & (Y < 1), "hazard_k")
        m.fill(way & (Z > 26) & (Z < 30) & (Y > -4) & (Y < 1) & (np.mod(np.floor((X + Z) / 4), 2) == 0), "hazard")
        m.fill(way & (Z < 26) & (Z > 23) & (ax < 18) & (Y >= 1) & (Y < 2), "lamp_red")
        m.fill((ax > 24) & (ax < 30) & (Y < -4) & (Z > 6) & (Z < 44) & (np.mod(np.floor((X + Z) / 4), 2) == 0), "hazard")
    else:
        # two panelled doors with long brass handles, a lit fan over them
        m.fill(way & (Y >= 0) & (Y < 1), "wood_warm")
        m.fill(way & (ax < 0.6) & (Y >= -0.5) & (Y < 1), "bark")
        for z0, z1 in ((4, 16), (19, 33)):
            m.fill((np.abs(ax - 10.5) < 7) & (Z > z0) & (Z < z1) & (Y >= -0.6) & (Y < 1), "wood_warm2")
            m.fill((np.abs(ax - 10.5) < 5.6) & (Z > z0 + 1.5) & (Z < z1 - 1.5) & (Y >= -1) & (Y < 1), "wood_warm")
        m.fill((np.abs(ax - 2.4) < 0.7) & (Z > 12) & (Z < 27) & (Y >= -2) & (Y < 1), "brass")
        m.fill(way & (Z > 36) & (Y >= -0.6) & (Y < 1), "lamp_amber")
        m.fill(way & (Z > 36) & (np.mod(np.floor(X + 21), 7) < 1) & (Y >= -1) & (Y < 1), "brass")
        m.fill(way & (Z > 35) & (Z < 36.6) & (Y >= -1.4) & (Y < 1), "brass")
        m.fill((np.abs(ax - 27) < 3.4) & (Z > 8) & (Z < 44) & (Y < -4.4) & (Y > -6), "wood_warm")
    # a lamp either side; the house's sign stands over it (shop_signs.py)
    for s in (-1, 1):
        m.bar((s * 27, -6, 34), (s * 27, -8, 38), 0.8, trim)
        m.ellipsoid((s * 27, -8, 40.5), (2.6, 2.6, 2.6), "lamp_red" if rough else "lamp_white")
    m.export(name, blend=False, preview=False)


def main():
    for i, r in enumerate((112, 138, 164)):
        for q in (0, 1):
            tier("vx_au_tier%d%s" % (i, "b" * q), r, i, "teal2", "teal2", part=q)
            tier("vx_au_tier%d_aisle%s" % (i, "b" * q), r, i, "teal2", "teal2", aisle=True, part=q)
    stage("vx_au_stage", 104)
    rostrum("vx_au_rostrum")
    wall("vx_au_wall")
    board("vx_au_board")
    board("vx_au_board_b", True)
    gantry("vx_au_gantry")
    cab("vx_au_cab")
    flood("vx_au_flood")
    edge("vx_au_edge")
    door("vx_au_door")
    door("vx_au_door_b", True)
    paddle("vx_au_paddle", "ivory")
    paddle("vx_au_paddle_hot", "neon_amber")


if __name__ == "__main__":
    main()
