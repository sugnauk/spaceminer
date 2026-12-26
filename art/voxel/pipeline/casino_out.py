"""The Perihelion from space (the only casino): a golden sunburst with its back
to the star, tiers of lit decks in its shade and a dome of light over the wheel.
Eight pieces and a json like a mothership's (warbases.py).

    python3 art/voxel/pipeline/casino_out.py
"""
import math

import numpy as np

import voxlib as V
from warbases import Mother, smooth

CY = -34.0
FONT = {"T": "111,010,010,010,010", "H": "101,101,111,101,101", "E": "111,100,110,100,111", "P": "111,101,111,100,100", "R": "111,101,110,101,101",
        "I": "1,1,1,1,1", "L": "100,100,100,100,111", "O": "111,101,101,101,111", "N": "1001,1101,1011,1001,1001", " ": "0,0,0,0,0"}


def ray(b, a, r0, r1, w0, w1, z0, z1, skin, line, tip):
    """One blade of the crown: broad at the root, a point at the end, climbing."""
    c, s = math.cos(a), math.sin(a)
    u, v = b.x * c + (b.y - CY) * s, -b.x * s + (b.y - CY) * c
    t = (u - r0) / (r1 - r0)
    on = (t > 0) & (t < 1)
    half = (w0 + (w1 - w0) * np.clip(t / 0.45, 0, 1)) * np.where(t < 0.45, 1, np.clip((1 - t) / 0.55, 0, 1) ** 0.7)
    m = on & (np.abs(v) < half)
    top = z0 + (z1 - z0) * np.clip(t, 0, 1) + 5 * (1 - np.abs(v) / np.maximum(half, 1))
    was = b.h()
    b.raise_to(m, 8, top, skin)
    b.raise_to(m & (t > 0.72), 8, top, "copper")
    i, j = np.nonzero(m & (was < top - 9))                # a blade, not a wall: nothing under it
    z = np.arange(b.g.shape[2])[None, :]
    col = b.g[i, j]
    col[(z >= was[i, j][:, None]) & (z < top[i, j][:, None] - 9 + 4 * np.abs(v[i, j] / np.maximum(half[i, j], 1))[:, None])] = 0
    b.g[i, j] = col
    b.top(m & (np.abs(v) > half - 2.0), "gold")
    b.top(m & (np.abs(v) < 1.6) & (t < 0.9), line)
    b.top(m & (np.mod(u, 15) < 1.1) & (np.abs(v) >= 1.6), "gold2")
    b.top(m & (t > 0.9), tip)


def perihelion():
    b = Mother(808)
    x, y = b.x, b.y
    r = b.rng
    e = lambda cx, cy, rx, ry: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1
    # the crown: its long blades reach round, the short ones stand between
    n = 15
    for i in range(n - 1):
        a = math.radians(1 + (i + 0.5) * 178.0 / (n - 1))
        far = 1 / math.hypot(math.cos(a) / 390, math.sin(a) / 196)
        ray(b, a, 90, far, 7, 11, 22, 40, "gold2", "corv_navy", "ember")
    for i in range(n):
        a = math.radians(1 + i * 178.0 / (n - 1))
        far = 1 / math.hypot(math.cos(a) / 470, math.sin(a) / 246)
        ray(b, a, 90, far, 9, 17, 28, 66, "corv_gold", "lamp_amber" if i % 2 == 0 else "red_dark", "fire_orange")
    # the ring that carries it
    q = np.hypot(x / 1.42, y - CY)
    band = (q < 142) & (q > 126) & (y > CY - 30)
    b.slab(band, 18, 58, "corv_navy", rim="gold")
    b.top(band & (np.abs(q - 134) < 1.6) & (np.mod(np.arctan2(y - CY, x) * 40, 1) < 0.6), "lamp_white")
    # tiers of decks under it, ivory over navy
    for rx, ry, z0, z1, skin, top in ((196, 112, 4, 24, "corv_navy", "corv_navy2"), (182, 101, 20, 40, "ivory2", "fabric_oat"), (156, 85, 36, 54, "corv_navy", "corv_navy2"), (128, 69, 50, 68, "ivory", "fabric_oat"), (98, 53, 64, 82, "corv_navy", "corv_navy2")):
        m = e(0, CY, rx, ry)
        b.slab(m, z0, z1, skin, rim="gold", top=top)
        edge = m & ~b.inset(m, 1)
        ang = np.arctan2((y - CY) / ry, x / rx)
        b.g[edge & (np.mod(ang * rx / 5, 1) < 0.66), z1 - 9:z1 - 5] = V.M["window"]
        b.g[edge & (np.mod(ang * rx / 5, 1) < 0.66), z1 - 15:z1 - 12] = V.M["lamp_amber"]
        ring = b.inset(m, 5) & ~b.inset(m, 6)
        b.top(ring, "neon_amber")
        walk = b.inset(m, 8) & ~b.inset(m, 13)
        b.top(walk & (np.mod(ang * rx / 9, 1) < 0.3), "leaf1" if skin.startswith("ivory") else "red_dark")
    # the dome: panes of light between golden ribs
    d = np.hypot(x / 66, (y - CY) / 44)
    dome = 80 + 40 * np.sqrt(np.clip(1 - d ** 2, 0, 1))
    an = np.arctan2((y - CY) / 44, x / 66)
    b.slab(d < 1.1, 78, 86, "gunmetal", rim="gold")
    b.raise_to(d < 1, 80, dome, "lamp_amber")
    b.raise_to(d < 0.62, 80, dome, "fire_yellow")
    rib = (d < 1) & ((np.mod(an * 16 / math.tau, 1) < 0.10 / np.maximum(d, 0.2)) | (np.abs(d - 0.62) < 0.03) | (np.abs(d - 0.88) < 0.02))
    b.raise_to(rib, 80, dome + 1.5, "gold2")
    b.slab(b.disc(0, CY, 5), 112, 127, "gold")
    # two smaller houses, east and west: the reels and the bar
    for s, lit, glow in ((-1, "neon_red", "red_glow"), (1, "neon_cyan", "teal_glow")):
        cx, cy = s * 236, -70
        b.slab(b.rect(min(s * 150, cx), max(s * 150, cx), cy - 12, cy + 12), 14, 34, "corv_navy", rim="gold")
        for rr, z0, z1, skin in ((62, 6, 26, "corv_navy"), (52, 22, 42, "ivory2"), (38, 38, 54, "corv_navy")):
            m = e(cx, cy, rr, rr * 0.82)
            b.slab(m, z0, z1, skin, rim="gold")
            edge = m & ~b.inset(m, 1)
            b.g[edge & (np.mod(np.arctan2(y - cy, x - cx) * rr / 5, 1) < 0.62), z1 - 9:z1 - 5] = V.M["window"]
            b.top(b.inset(m, 4) & ~b.inset(m, 5) & (b.h() == z1), lit)
        dd = np.hypot((x - cx) / 24, (y - cy) / 20)
        b.raise_to(dd < 1, 52, 54 + 20 * np.sqrt(np.clip(1 - dd ** 2, 0, 1)), glow)
        b.raise_to((dd < 1) & (np.mod(np.arctan2(y - cy, x - cx) * 10 / math.tau, 1) < 0.16), 52, 55 + 20 * np.sqrt(np.clip(1 - dd ** 2, 0, 1)), "gold2")
    # the marquee over the harbour
    word, s = "THE PERIHELION", 6.0
    wide = sum(len(FONT[c].split(",")[0]) + 1 for c in word) * s
    pen, sy = -wide / 2, -152.0
    board = (np.abs(x) < wide / 2 + 8) & (np.abs(y - sy) < 2)
    b.slab((np.abs(x) < wide / 2 + 8) & (np.abs(y - sy) < 2) & (np.mod(x + 200, 44) < 4), 8, 34, "gold2")
    b.slab(board, 32, 74, "umbra_black", rim="gold")
    for c in word:
        rows = FONT[c].split(",")
        for j, row in enumerate(rows):
            for i, bit in enumerate(row):
                if bit == "1":
                    m = (x > pen + i * s) & (x <= pen + (i + 1) * s) & (y > sy - 3.2) & (y < sy - 1)
                    b.g[m, 69 - (j + 1) * 6:69 - j * 6] = V.M["neon_amber"]
        pen += (len(rows[0]) + 1) * s
    # the quay the guests come in on
    bow = np.abs(x) < 262 - ((y + 180) / 34.0) ** 4 * 26
    quay = bow & (y > -217) & (y < -143)
    b.slab(quay, 4, 12, "corv_navy", rim="gold", top="hdeck2")
    b.top(b.inset(quay, 4) & ~b.inset(quay, 5) & (np.mod(x + y, 12) < 7), "lamp_amber")
    for px in (-139, -46, 46, 139):                  # a lit path between the pads, up to the doors
        b.top(b.rect(px - 5, px + 5, -210, -152), "red_dark")
        b.top(b.rect(px - 5, px + 5, -210, -152) & (np.abs(np.abs(x - px) - 4) < 1), "gold2")
        for py in (-206, -182, -158):
            for q in (-9, 9):
                b.slab(b.disc(px + q, py, 1.6), 12, 21, "gold2", top="lamp_white")
    for px in (-232, 232):
        b.slab(b.disc(px, -180, 9), 10, 40, "corv_navy", rim="gold")
        b.slab(b.disc(px, -180, 5), 40, 48, "lamp_amber")
        b.slab(b.disc(px, -180, 7), 48, 51, "gold")
    for px in (-186, -93, 0, 93, 186):
        b.pad(px, -184, 25, 12, "corv_navy2", "gold", "lamp_amber")
    b.top(b.rect(-3, 3, -158, -136), "red")
    b.grime("fabric_oat2", "bare_metal", 0.35)
    b.prune()
    b.write("vx_casino", (186, 25, -184, 36, 12))
    return b


def main():
    b = perihelion()
    for k in range(b.g.shape[0] // 120):             # export() wants something in every piece
        if not b.g[k * 120:(k + 1) * 120].any():
            b.g[k * 120 + 60, 220, 0] = V.M["dark"]
    b.export("vx_casino")


if __name__ == "__main__":
    main()
