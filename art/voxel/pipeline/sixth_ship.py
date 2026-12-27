"""Galaxy at Large: the sixth ship, for the last act of the main story
(galaxy/war_finale.gd, stations/heart_raid.gd, careers/muster.gd).

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/sixth_ship.py [piece ...]

| Model | What |
|---|---|
| vx_sixth_ship | the lost Oruun choir ship, free: a long hull that ends in two tines |
| vx_sixth_ship_grown | the same hull with four hundred years of the Broodcrown grown over it |
| ..._c1 to _c4 | the other lengths of those two: slabs() |
| vx_sixth_binding | the root that holds a singer's vault shut; you cut three |
| vx_sixth_binding_cut | what is left of one |
| vx_sixth_veil | a curtain of living hull across the way to the heart |
| vx_sixth_spike | a root that breaks up through the deck |
| vx_oruun_skiff | the little ships the Oruun fly beside you |
| vx_lane_spire_vharr | the thorn the Swarm plants in a jump lane to close it |

Oruun shapes are shells and arches, never boxes; their light is gold.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import voxlib as V  # noqa: E402

L = 146.0                                    # half the ship's length


def prof(x, pts):
    xs, ys = zip(*pts)
    return np.interp(x, xs, ys)


def tube(m, pts, r, mat, r1=None, only_empty=False):
    """A limb through 3D points that thins from r to r1, on either grid."""
    X, Y, Z = m._grid()
    n = len(pts) - 1
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        a, b = np.asarray(a, float), np.asarray(b, float)
        q0 = r + ((r1 if r1 is not None else r) - r) * i / n
        q1 = r + ((r1 if r1 is not None else r) - r) * (i + 1) / n
        lo, hi = np.minimum(a, b) - max(q0, q1) - 1, np.maximum(a, b) + max(q0, q1) + 1
        ix, iy, iz = (np.nonzero((c.ravel() >= lo[k]) & (c.ravel() <= hi[k]))[0] for k, c in enumerate((X, Y, Z)))
        if not (len(ix) and len(iy) and len(iz)):
            continue
        s = np.s_[ix[0]:ix[-1] + 1, iy[0]:iy[-1] + 1, iz[0]:iz[-1] + 1]
        x, y, z = X[s[0]], Y[:, s[1]], Z[:, :, s[2]]
        v = b - a
        t = np.clip(((x - a[0]) * v[0] + (y - a[1]) * v[1] + (z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
        d2 = (x - a[0] - t * v[0]) ** 2 + (y - a[1] - t * v[1]) ** 2 + (z - a[2] - t * v[2]) ** 2
        sel = d2 <= (q0 + (q1 - q0) * t) ** 2
        g = m.g[s]
        g[sel & (g == 0) if only_empty else sel] = V.M[mat]


def aged(m, seed, dark=0.3, light=0.3):
    """Four hundred years on the shell: soft clouds a shade up or down, never specks."""
    n = finer.noise3(m.g.shape, 22, seed) * 0.7 + finer.noise3(m.g.shape, 6, seed + 1) * 0.3
    face = m.g != 0
    p = np.pad(face, 1)
    face &= ~(p[2:, 1:-1, 1:-1] & p[:-2, 1:-1, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 1:-1, 2:])
    lo, hi = np.quantile(n[face], (light, 1 - dark))
    was = m.g.copy()
    for a, up, down in (("oru_pale", "ivory", "ivory2"), ("oru_lilac", "oru_lilac2", "oru_plum"), ("oru_lilac2", "oru_pale", "oru_lilac"), ("oru_plum", "oru_lilac", "oru_plum2"), ("gold2", "gold", "ca_brass"),
                        ("umbra_black", "umbra_black2", "umbra_black"), ("umbra_black2", "umbra_violet", "umbra_black"), ("umbra_violet", "umbra_violet", "umbra_black2")):
        on = face & (was == V.M[a])
        m.g[on & (n < lo)] = V.M[up]
        m.g[on & (n > hi)] = V.M[down]
    return m


def slabs(m, name, n=5):
    """The ship is too long for one sheet: lengths of her, each no bigger than
    what is in it. The first is `name` and lists them all ("cuts"), and
    voxel.gd put() draws them as one."""
    m.g[:, :, -1] = 0
    out = []
    ends = np.linspace(0, m.sx, n + 1).astype(int)
    for i, (a, b) in enumerate(zip(ends, ends[1:])):
        b = min(m.sx, b + 2)                                    # laps under the next: end to end shows a dark seam
        on = m.g[a:b] != 0
        x, y, z = (np.nonzero(on.any(axis=q))[0] for q in ((1, 2), (0, 2), (0, 1)))
        x0, x1, y0, y1, z0, z1 = a + x[0], a + x[-1] + 1, y[0], y[-1] + 1, z[0], z[-1] + 1
        c = V.Model(int(x1 - x0), int(y1 - y0), int(z1 - z0) + 1)
        c.g = m.g[x0:x1, y0:y1, z0:z1 + 1].copy()
        c.g[:, :, -1] = 0
        c.extra = {"fine": 0.5, "true_shade": True}
        u = V.VOXEL * 0.5
        out.append((c, [name if i == 0 else "%s_c%d" % (name, i), round(float((x0 + x1 - m.sx) / 2) * u, 2), round(float(m.sy - y0 - y1) / 2 * u, 2), round(float(z0) * u, 2)]))
    out[0][0].extra["cuts"] = [at for _c, at in out]
    out[0][0].extra["whole"] = [m.sx + 2, m.sy + 2]              # voxel.gd dims(): the size of all of them
    out[0][0].anchors = m.anchors
    size = 0.0
    for c, at in out:
        man = c.export(at[0], blend=False, preview=False)
        size += man["w"] * man["h"] * (man["depth"] + 1) * 4 / 1e6
    V.write_vox(m.g[::2, ::2, ::2], os.path.join(V.SOURCE, name + ".vox"))       # the whole of her, small, for pictures
    print(name, "%d lengths, %.1f MB" % (n, size))


def hull():
    m = finer.Model(300, 104, 46)
    x, y, z = np.broadcast_arrays(*m._grid())
    ay = np.abs(y)
    # the belly: one long shell, fullest a third of the way back
    w = prof(x, [(-L, 5), (-128, 15), (-90, 25), (-30, 32), (20, 30), (62, 22), (92, 15), (100, 13)])
    h = prof(x, [(-L, 5), (-120, 11), (-60, 16), (0, 18), (60, 13), (100, 9)])
    zc = 17.0
    e = (ay / w) ** 2.2 + (np.abs(z - zc) / np.where(z > zc, h, 13)) ** 2.2
    body = (e <= 1) & (x > -L) & (x < 100)
    m.fill(body, "oru_pale")
    m.fill(body & (z < 13), "oru_plum2")
    m.fill(body & (z >= 13) & (z < 16), "oru_plum")
    # its bow is a tuning fork
    c = 13.5 + 5.0 * np.sin(np.clip((x - 60) / 86, 0, 1) * math.pi)
    tw = prof(x, [(58, 8), (100, 7), (138, 4.6), (L, 2.4)])
    tine = (x > 58) & (x < L) & (((ay - c) / tw) ** 2 + ((z - 18) / (tw * 1.15)) ** 2 <= 1)
    m.fill(tine, "oru_pale")
    m.fill(tine & (z < 15), "oru_plum")
    m.fill(tine & (np.abs(ay - c) < 1.1) & (z > 18), "oru_glow")
    m.fill((x > 97) & (x < 112) & (ay < 6.4) & ((x - 97) < 13 - ay * 1.6) & (np.abs(z - 18) < 4), "oru_glow2")
    # three swept lobes at the stern, the crest every Oruun roof carries
    for k, (q, sp) in enumerate(((0, 0), (-1, 1), (1, 1))):
        t = np.clip((-x - 70) / 74, 0, 1)
        cy = q * (12 + 30 * t ** 1.3)
        cz = 24 + (17 if sp == 0 else 5) * t ** 1.2
        r = 8.5 * np.sqrt(np.clip(np.sin(np.clip((-x - 62) / 84, 0, 1) * math.pi), 0, 1)) + 0.01
        lobe = (x < -62) & (((y - cy) / (r * (0.62 if sp == 0 else 1.25))) ** 2 + ((z - cz) / (r * (1.0 if sp == 0 else 0.5))) ** 2 <= 1)
        m.fill(lobe, "oru_lilac")
        m.fill(lobe & (np.abs(y - cy) < 1.2) & (z > cz), "gold")
    # plates: courses along the shell, a gold seam between them
    solid = m.g != 0
    top = solid & (np.roll(m.g, -1, 2) == 0) & (z > 19)
    lane = np.floor((x + 6 * np.sin(y * 0.11)) / 15).astype(int)
    m.fill(top & body & (lane % 3 == 0), "oru_lilac")
    m.fill(top & body & (lane % 3 == 1) & (ay > 15), "oru_lilac2")
    m.fill(top & body & (np.abs((x + 6 * np.sin(y * 0.11)) % 15) < 1.0), "gold2")
    # nine vaults down the spine, a singer's light in each
    for i in range(9):
        cx = -78 + i * 18.5
        r = 8.6 - abs(i - 4) * 0.55
        zt = float(prof(cx, [(-L, 5), (-120, 11), (-60, 16), (0, 18), (60, 13), (100, 9)])) + zc - 3
        d = ((x - cx) / r) ** 2 + (y / (r * 1.25)) ** 2 + ((z - zt) / (r * 0.95)) ** 2
        v = (d <= 1) & (z > zt - 2)
        m.fill(v, "oru_lilac2")
        m.fill(v & (np.abs(np.abs(y) - r * 0.55) < 1.0), "gold")
        m.fill(v & (np.abs(x - cx) < 1.4), "gold")
        m.fill(v & (d > 0.7) & (np.abs(y) < r * 0.4) & (np.abs(x - cx) > 1.4) & (np.abs(x - cx) < r * 0.62), "oru_glow")
    # ports down both sides, and ribs that show through the shell
    shell = m.g != 0
    edge = shell & ((np.roll(m.g, 1, 1) == 0) | (np.roll(m.g, -1, 1) == 0))
    m.fill(edge & (np.abs(z - 20) < 1.1) & (x > -120) & (x < 88) & (np.mod(x, 11) < 4), "oru_glow")
    m.fill(edge & (z < 19) & (z > 5) & (np.mod(x + 3, 22) < 2.2) & (x < 96), "gold2")
    # the choir drives her: three horns where another ship has engines
    for q in (-9, 0, 9):
        horn = (x < -134) & (x > -149) & (((y - q) ** 2 + (z - 17) ** 2) <= (2.4 + (-134 - x) * 0.24) ** 2)
        m.fill(horn, "gold2")
        m.fill(horn & (((y - q) ** 2 + (z - 17) ** 2) <= (1.0 + (-134 - x) * 0.2) ** 2), "oru_glow")
    m.anchor("engine", -147, 0)
    return m


def ship():
    return aged(hull(), 6, 0.16, 0.2)


def grown():
    m = hull()
    x, y, z = np.broadcast_arrays(*m._grid())
    # its lights are nearly out, its shell has gone dark
    n = finer.noise3(m.g.shape, 52, 11)
    dark = (m.g != 0) & (n > 0.5)
    glow = np.isin(m.g, [V.M["oru_glow"], V.M["oru_glow2"]])
    m.fill(dark & ~glow, "umbra_violet")
    m.fill(dark & ~glow & (n > 0.62), "umbra_black")
    m.fill(glow & (n > 0.45), "oru_glow2")
    rnd = random.Random(60)
    # roots over the back, from one flank to the other
    for i in range(15):
        cx = -128 + i * 16.5 + rnd.uniform(-4, 4)
        lean = rnd.uniform(-22, 22)
        pts = []
        for k in range(11):
            t = k / 10
            a = math.pi * t
            half = float(prof(cx, [(-L, 9), (-90, 30), (-30, 37), (20, 35), (62, 28), (104, 24)]))
            hh = float(prof(cx, [(-L, 14), (-60, 21), (0, 23), (60, 19), (104, 12)]))
            pts.append((cx + lean * (t - 0.5) + 3 * math.sin(t * 9 + i), -half * math.cos(a), max(1, 15 + hh * math.sin(a) ** 0.8 - 13 * abs(math.cos(a)))))
        tube(m, pts, rnd.uniform(2.4, 4.0), "umbra_black2" if i % 3 else "umbra_violet", rnd.uniform(1.2, 2.4))
        for p in pts[1:-1:2]:
            tube(m, [p, (p[0] + 1, p[1], p[2] + 1)], 1.3, "red_glow" if i % 2 else "red_glow_dim")
    for q in (-1, 1):                         # and two along it, thick as a corridor
        pts = [(-140 + k * 23, q * (24 + 7 * math.sin(k * 1.1)), 9 + 4 * math.sin(k * 0.8 + q)) for k in range(11)]
        tube(m, pts, 6.5, "umbra_black", 3.5)
        tube(m, [(a, b + q * 4.5, c + 4) for a, b, c in pts], 1.2, "red_glow_dim")
    return aged(m, 7, 0.3, 0.2)


def binding(cut=False):
    """A clenched root round a singer's vault; cut, it lies open and gold shows."""
    m = finer.Model(46, 30, 48)
    x, y, z = np.broadcast_arrays(*m._grid())
    rnd = random.Random(5)
    m.fill(((x / 21) ** 2 + (y / 13) ** 2 + (z / 4.5) ** 2) <= 1, "umbra_black")
    d = (x / 10.5) ** 2 + (y / 8) ** 2 + ((z - 17) / 16) ** 2
    pod = d <= 1
    m.fill(pod, "oru_lilac2")
    m.fill(pod & (np.mod(np.arctan2(y, x) * 9 / math.pi, 3) < 0.7), "gold")
    m.fill(pod & (d > 0.7) & (np.abs(x) < 4.6) & (y < 0) & (np.abs(z - 19) < 9), "oru_glow" if cut else "oru_glow2")
    m.fill((np.abs(d - 0.95) < 0.12) & (np.abs(np.abs(x) - 5.4) < 0.7) & (y < 0) & (np.abs(z - 19) < 10), "gold")
    n = 9
    for i in range(n):
        a = i * math.tau / n + 0.2
        c, s = math.cos(a), math.sin(a)
        if cut:
            q = [(15 * c, 9 * s, 2), (17 * c, 11 * s, 7), (20 * c, 12 * s, 9 + 3 * (i % 2)), (21 * c, 12.5 * s, 5)]
            tube(m, q, 2.4, "umbra_black2" if i % 2 else "umbra_violet", 1.0)
            tube(m, [q[-1], (q[-1][0], q[-1][1], 4)], 1.1, "red_dark")
        else:
            tw = 0.9
            q = [(18 * c, 11 * s, 1)]
            for k in range(1, 8):
                b = a + tw * k / 7
                r = 12.5 - 4.5 * (k / 7) ** 2
                q.append((r * math.cos(b), r * 0.78 * math.sin(b), 1 + k * 5.6))
            q.append((1.5 * math.cos(a), 1.5 * math.sin(a), 45))
            tube(m, q, 2.7, "umbra_black2" if i % 2 else "umbra_violet", 1.3)
            for k in (2, 4, 6):
                m.dot(q[k][0] * 1.16, q[k][1] * 1.16, q[k][2], "red_glow", 1.0 + 0.4 * rnd.random())
    return m


def veil():
    m = finer.Model(28, 12, 52)
    rnd = random.Random(12)
    for i in range(6):
        px = -11 + i * 4.4
        pts = [(px + 2.2 * math.sin(k * 1.3 + i * 2), 2.4 * math.cos(k * 1.7 + i), k * 6.2) for k in range(9)]
        tube(m, pts, 2.5, "umbra_black" if i % 2 else "umbra_violet", 1.7)
        for k in (1, 3, 5, 7):
            if rnd.random() < 0.7:
                m.dot(pts[k][0], pts[k][1] - 2.2, pts[k][2], "red_glow_dim" if rnd.random() < 0.6 else "red_glow", 0.9)
    for z0 in (9, 22, 36):
        tube(m, [(-13, 1, z0), (0, -1.5, z0 + 3), (13, 1, z0 - 1)], 1.3, "umbra_black2")
    return m


def spike():
    m = finer.Model(34, 30, 44)
    rnd = random.Random(3)
    for i in range(7):
        a = i * math.tau / 7
        c, s = math.cos(a), math.sin(a)
        r, h = (3, 40) if i == 0 else (rnd.uniform(6, 11), rnd.uniform(18, 31))
        tube(m, [(r * c, r * s * 0.8, 0), (r * 1.1 * c, r * 0.85 * s, h * 0.55), (r * 0.7 * c, r * 0.5 * s, h)], 3.1, "umbra_black2" if i % 2 else "umbra_violet", 0.5)
        m.dot(r * 1.1 * c, r * 0.85 * s - 2, h * 0.5, "red_glow", 1.0)
    x, y, z = np.broadcast_arrays(*m._grid())
    m.fill(((x / 16) ** 2 + (y / 13) ** 2 + (z / 3) ** 2 <= 1) & (m.g == 0), "umbra_black")
    return m


def skiff():
    """One singer, one friend, and room for a kettle."""
    m = finer.Model(46, 34, 16)
    x, y, z = np.broadcast_arrays(*m._grid())
    ay = np.abs(y)
    w = prof(x, [(-20, 1.5), (-10, 5.5), (0, 6), (9, 4)])
    b = (x > -20) & (x < 10) & ((ay / w) ** 2 + ((z - 6.5) / 4.4) ** 2 <= 1)
    m.fill(b, "oru_pale")
    m.fill(b & (z < 5.2), "oru_plum2")
    for q in (-1, 1):
        m.bar((4, q * 3.4, 6.5), (21.5, q * 2.8, 6.5), 1.7, "oru_pale", 0.8)
        m.bar((8, q * 3.3, 7.7), (20, q * 2.8, 7.2), 0.45, "oru_glow")
        t = np.clip((3 - x) / 19, 0, 1)
        wing = (x < 3) & (x > -18) & (np.abs(ay - (5 + 9.5 * t ** 0.8)) < 3.6 - 2.0 * t) & (np.abs(z - 6.2 - 2.4 * t) < 0.9) & (y * q > 0)
        m.fill(wing, "oru_lilac")
        m.fill(wing & (np.abs(ay - (5 + 9.5 * t ** 0.8)) < 0.5), "gold")
        m.bar((-19, q * 3.2, 6), (-14, q * 3.2, 6), 1.5, "gold2")
        m.dot(-19.4, q * 3.2, 6, "oru_glow", 1.2)
    c = ((x - 1) / 5.4) ** 2 + (y / 3.2) ** 2 + ((z - 9.6) / 3.2) ** 2 <= 1
    m.fill(c, "oru_glow2")
    m.fill(c & (np.mod(x, 3.4) < 0.9), "gold")
    fin = (x < -8) & (x > -19) & (ay < 0.8) & (z > 8) & (z < 9 + (-8 - x) * 0.55)
    m.fill(fin, "oru_lilac2")
    m.anchor("engine", -20, 3.2)
    m.anchor("engine", -20, -3.2)
    return m


def spire():
    m = finer.Model(56, 56, 69)
    x, y, z = np.broadcast_arrays(*m._grid())
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    stem = r < 6.5 + 3.5 * np.cos(z * 0.11) + 0.9 * np.sin(a * 5 + z * 0.3)
    m.fill(stem & (z > 8) & (z < 58), "umbra_black")
    m.fill(stem & (z > 8) & (z < 58) & (np.abs(np.sin(a * 2.5 + z * 0.16)) < 0.2), "red_glow_dim")
    for i in range(6):
        t = i * math.tau / 6
        c, s = math.cos(t), math.sin(t)
        tube(m, [(5 * c, 5 * s, 24), (17 * c, 17 * s, 20), (26 * c, 26 * s, 6)], 3.0, "red2", 0.8)
        tube(m, [(5 * c, 5 * s, 40), (13 * c, 13 * s, 52), (9 * c, 9 * s, 66)], 2.4, "umbra_violet", 0.6)
        m.dot(26 * c, 26 * s, 6.5, "red_glow", 1.6)
        m.dot(9 * c, 9 * s, 66, "red_glow", 1.2)
    m.fill((r / 6) ** 2 + ((z - 58) / 8) ** 2 <= 1, "red_glow")
    m.fill(((r / 6.4) ** 2 + ((z - 58) / 8.4) ** 2 <= 1) & (np.abs(np.sin(a * 3)) < 0.3), "umbra_black2")
    return m


PIECES = {"vx_sixth_ship": ship, "vx_sixth_ship_grown": grown, "vx_sixth_binding": binding, "vx_sixth_binding_cut": lambda: binding(True),
          "vx_sixth_veil": veil, "vx_sixth_spike": spike, "vx_oruun_skiff": skiff, "vx_lane_spire_vharr": spire}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in PIECES.items():
        if not want or n in want or n[3:] in want:
            m = fn()
            if n in ("vx_sixth_ship", "vx_sixth_ship_grown"):
                slabs(m, n)
                continue
            man = m.export(n, blend=False, preview=False)
            print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
