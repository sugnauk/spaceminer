"""Wild animals (vx_an_*), in fine voxels (see finer.py): godot/src/planets/
wildlife.gd moves them, godot/src/planets/biomes.gd says which live where.

Run from the repo root:
    python3 art/voxel/pipeline/fauna.py [names...] [--fast]

Every animal faces +x. Walkers have `_w0`..`_w3` (a full stride), the bare
name (standing) and `_e` (head down: grazing, pecking, basking, a hunter
crouched to spring); the grazers and the foxes also `_r` (lying down). Animals you can hunt also have `_d` (lying dead: on its
side, `_d2` on the other, or on its back for the low armoured ones). Flyers and swimmers have
`_w0`..`_w3` only.

| Model | What |
|---|---|
| antler, loper, woolback, tapir | grazers: horned forest deer, long-necked plains runner, shaggy tundra ox, striped jungle browser |
| hopper, hopper_v2 | long-eared hopper, brown and winter white |
| lizard, crab, beetle, snail, frog, waddler | the small ones: desert lizard, shore crab, armoured beetle, crystal snail, marsh frog, ice waddler |
| stalker, _v2, _v3 | lean pack hunter: tawny, winter white, and the black alpha |
| ravager, ravager_v2 | big plated hunter with tusks, and its pale alpha |
| cat, cat_v2 | city cats, ginger and black |
| dog, dog_v2 | thin city strays, sandy and grey |
| rat | what lives behind the bins |
| fox, fox_v2, fox_v3 | out at dawn and dusk: red, winter white, big-eared desert one |
| bat | swarms at dusk (`_w0`..`_w3`) |
| bird, bird_v2, bird_v3 | ground birds: gull, bright jungle bird, city pigeon |
| fly_bird, _v2, _v3 | the same on the wing (`_g` gliding) |
| moth, moth_v2 | butterfly, glowing moth |
| jelly | a drifting air jelly |
| fish | a stream fish |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
import armour_blocks as blocks  # noqa: E402
from nature import noise, tops  # noqa: E402

TAU = math.tau
POSES = ("", "_e", "_w0", "_w1", "_w2", "_w3")


def stride(pose):
    return int(pose[2]) * TAU / 4 if pose.startswith("_w") else None


def beast(pose, L, W, H, leg, neck, head, coat, belly, dark, step=2.6, lw=0.95, hump=0.0, shag=0.0, eat=None):
    """A four-legged animal. L, W, H: body; leg: its height off the ground;
    neck: (forward, up); head: (length, width, height). Returns the model and
    where the head is."""
    m = V.Model(L + 30, W + 14, leg + H + max(8, neck[1] + 9))
    ph = stride(pose)
    rests = pose == "_r"
    if rests:                                               # lying down, its legs folded under it
        leg, neck = 0.6, (neck[0] * 0.9, neck[1] * 0.72)
    bob = 0.0 if ph is None else 0.5 * math.cos(ph * 2)
    X, Y, Z = m._grid()
    zb = leg + H * (0.5 if not rests else 0.42) + bob
    for k, (fx, fy) in enumerate(((1, 1), (1, -1), (-1, 1), (-1, -1))):
        if rests:
            y = fy * W * 0.36
            knee = (fx * L * 0.34 + 3.4, y + fy * 0.7, 1.3)
            m.bar((fx * L * 0.30, y * 0.8, zb - H * 0.12), knee, lw * 1.5, coat, r2=lw * 1.1)
            m.bar(knee, (knee[0] - 5.4, y + fy * 1.1, 0.8), lw * 0.9, dark, r2=lw * 0.8)
            continue
        a = 0.0 if ph is None else ph + (0 if fx * fy > 0 else math.pi)
        dx = 0.0 if ph is None else math.sin(a) * step
        dz = 0.0 if ph is None else max(0.0, math.cos(a)) * leg * 0.22
        hip = (fx * L * 0.34, fy * W * 0.28, zb - H * 0.1)
        knee = (hip[0] + dx * 0.55 - fx * 0.3, hip[1], leg * 0.52 + dz)
        foot = (hip[0] + dx, hip[1], 0.5 + dz)
        m.bar(hip, knee, lw * 1.5, coat, r2=lw)
        m.bar(knee, foot, lw * 0.9, dark, r2=lw * 0.8)
    n = noise(m, 1.4, 3)
    d = (X / (L / 2)) ** 2 + (Y / (W / 2)) ** 2 + ((Z - zb - hump * np.clip(1 - np.abs(X - L * 0.2) / (L * 0.4), 0, 1)) / (H / 2)) ** 2
    d = np.minimum(d, ((X - L * 0.27) / (L * 0.27)) ** 2 + (Y / (W * 0.52)) ** 2 + ((Z - zb - hump) / (H * 0.56)) ** 2)
    on = d < 1 + (n - 0.5) * shag
    m.fill(on, coat)
    m.fill(on & (Z < zb - H * 0.22), belly)
    if shag:
        m.fill(on & (n > 0.58), belly)
        m.fill((d < 1.25) & (Z < zb - H * 0.1) & (Z > leg * 0.35) & (n > 0.4), coat)
    s = (L * 0.40, 0, zb + H * 0.18 + hump * 0.6)
    down = pose == "_e"
    if down:
        h = eat or (s[0] + abs(neck[0]) * 0.9 + neck[1] * 0.35, 0, head[2] * 0.6 + 0.6)
    else:
        h = (s[0] + neck[0], 0, s[2] + neck[1])
    m.bar(s, h, H * 0.27, coat, r2=head[2] * 0.42)
    tip = (h[0] + head[0] * (0.62 if down else 0.92), 0, h[2] - head[0] * (0.36 if down else 0.16))
    m.bar((h[0] - 0.4, 0, h[2]), tip, head[1] * 0.5, coat, r2=head[1] * 0.33)
    m.dot(tip[0] + 0.5, 0, tip[2], dark, head[1] * 0.3)
    for sd in (-1, 1):
        m.dot(h[0] + head[0] * 0.28, sd * head[1] * 0.46, h[2] + 0.6, "dark", 0.45)
    return m, h, zb


def antler(pose):
    m, h, zb = beast(pose, 20, 8, 8, 10, (4.5, 7.5), (5, 3.4, 3.6), "wood_warm", "fabric_oat", "bark2")
    X, Y, Z = m._grid()
    for sd in (-1, 1):
        m.bar((h[0] - 0.5, sd * 1.4, h[2] + 0.6), (h[0] - 1.6, sd * 3.2, h[2] + 1.6), 0.7, "wood_warm2")
        a, b = (h[0], sd * 0.8, h[2] + 1.4), (h[0] - 2.4, sd * 3.6, h[2] + 5.6)
        m.bar(a, b, 0.55, "ivory2")
        m.bar(b, (b[0] + 1.6, b[1] + sd * 0.8, b[2] + 2.6), 0.45, "ivory")
        m.bar(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), (h[0] + 1.6, sd * 3.0, h[2] + 4.6), 0.42, "ivory")
    m.fill((m.g == V.M["wood_warm"]) & (Z > zb + 1.5) & (np.abs(X) < 9) & (np.mod(X * 0.9 + np.abs(Y) * 1.7, 4.0) < 0.9), "ivory2")
    m.ellipsoid((-10.4, 0, zb + 1.5), (1.4, 1.2, 1.9), "ivory")
    return m


def loper(pose):
    m, h, zb = beast(pose, 19, 7.6, 8, 15, (5.5, 15), (5.4, 3.0, 3.2), "ochre", "fabric_oat", "wood_warm2", step=4.2, eat=(15.5, 0, 6))
    X, Y, Z = m._grid()
    n = noise(m, 2.0, 8)
    m.fill((m.g == V.M["ochre"]) & (n > 0.6), "rusty")
    s = (7.6, 0, zb + 2.5)
    for k in range(9):                                      # a mane down the neck
        t = k / 8.0
        m.dot(s[0] + (h[0] - s[0]) * t - 1.6, 0, s[2] + (h[2] - s[2]) * t + 1.2, "bark2", 0.8)
    for sd in (-1, 1):
        m.bar((h[0], sd * 0.9, h[2] + 1), (h[0] - 0.6, sd * 1.1, h[2] + 3.4), 0.45, "wood_warm2")
        m.dot(h[0] - 0.6, sd * 1.1, h[2] + 3.6, "dark", 0.65)
    m.bar((-9, 0, zb + 1.5), (-11.6, 0, zb - 5), 0.55, "ochre")
    m.dot(-11.7, 0, zb - 5.6, "bark2", 1.1)
    return m


def woolback(pose):
    m, h, zb = beast(pose, 24, 13, 12, 6.5, (5.5, -0.5), (6, 5.4, 5.4), "wood_warm2", "bark", "ivory2", step=2.0, lw=1.5, hump=2.6, shag=0.5)
    for sd in (-1, 1):
        a = (h[0], sd * 2.2, h[2] + 1.8)
        b = (h[0] + 0.6, sd * 5.6, h[2] + 0.8)
        m.bar(a, b, 1.0, "ivory2", r2=0.8)
        m.bar(b, (h[0] + 3.0, sd * 6.2, h[2] + 3.8), 0.75, "ivory", r2=0.4)
    X, Y, Z = m._grid()
    m.fill((m.g == V.M["wood_warm2"]) & tops(m.g > 0) & (noise(m, 1.5, 6) > 0.62) & (Z > zb), "fabric_oat2")
    return m


def tapir(pose):
    m, h, zb = beast(pose, 19, 9.5, 9, 6, (4.5, 1), (5.5, 4.2, 4.2), "war_gun2", "war_gun2", "war_gun2", step=1.9, lw=1.25)
    X, Y, Z = m._grid()
    body = m.g == V.M["war_gun2"]
    m.fill(body & (X < 2) & (X > -8) & (Z > zb - 3), "ivory2")
    m.fill(body & (X < 2) & (X > -8) & (Z > zb - 3) & (np.mod(X, 3.2) < 1.1), "war_gun2")
    m.bar((h[0] + 4, 0, h[2] - 0.6), (h[0] + 6.8, 0, h[2] - 3.0), 0.9, "war_gun", r2=0.6)
    for sd in (-1, 1):
        m.dot(h[0] - 0.6, sd * 1.8, h[2] + 2.0, "ivory2", 0.9)
    return m


def hopper(pose, white=False):
    fur, pale, dark = ("white", "helix_white", "smoke") if white else ("fabric_oat2", "ivory", "wood_warm2")
    m = V.Model(22, 11, 17)
    ph = stride(pose)
    z = 0.0 if ph is None else (0, 3.4, 4.4, 1.6)[int(pose[2])]
    reach = 0.0 if ph is None else (0, 2.6, 1.0, -1.0)[int(pose[2])]
    low = 1.6 if pose == "_e" else 0
    m.ellipsoid((-2.4, 0, 4.0 + z), (4.3, 3.2, 3.6), fur)
    m.ellipsoid((1.2, 0, 3.8 + z), (3.4, 2.5, 2.7), fur)
    m.ellipsoid((-6.4, 0, 4.2 + z), (1.3, 1.3, 1.3), "helix_white")
    m.ellipsoid((4.8, 0, 6.4 + z - low), (2.4, 1.9, 2.0), fur)
    m.dot(7.0, 0, 6.0 + z - low, "fabric_rust", 0.5)
    for sd in (-1, 1):
        m.bar((4.0, sd * 0.9, 7.8 + z - low), (2.0, sd * 1.6, 12.6 + z - low), 0.8, fur, r2=0.55)
        m.bar((4.3, sd * 0.9, 8.4 + z - low), (2.5, sd * 1.6, 11.8 + z - low), 0.4, "fabric_rust")
        m.dot(5.7, sd * 1.6, 7.0 + z - low, "dark", 0.5)
        m.bar((-3.2, sd * 2.2, 3 + z), (-1.6 - reach, sd * 2.5, 0.6 + z * 0.4), 1.1, fur, r2=0.8)
        m.bar((2.0, sd * 1.4, 3 + z), (2.8 + reach, sd * 1.4, 0.5 + z * 0.5), 0.65, pale)
    X, Y, Z = m._grid()
    m.fill((m.g == V.M[fur]) & (Z < 2.4 + z) & (np.abs(Y) < 1.7), pale)
    m.fill((m.g == V.M[fur]) & tops(m.g > 0) & (noise(m, 1.2, 4) > 0.66), dark if not white else pale)
    return m


def lizard(pose):
    m = V.Model(30, 14, 7)
    ph = stride(pose) or 0.0
    p = None
    for k in range(25):                                     # one long S from nose to tail
        t = k / 24.0
        x = 9 - 21 * t
        y = math.sin(t * 6 - ph) * (0.4 + 1.8 * t)
        r = 1.5 if t < 0.12 else (1.95 * math.sin(math.pi * min(1, 0.25 + t * 1.2)) + 0.35 if t < 0.62 else 1.35 * (1 - t) / 0.38 + 0.3)
        q = (x, y, 1.6 + (0.9 if pose == "_e" and t < 0.25 else 0))
        if p:
            m.bar(p, q, r, "teal2" if k % 4 < 2 else "ochre", r2=r)
        p = q
    for k, (x, sd) in enumerate(((5, 1), (5, -1), (-1.5, 1), (-1.5, -1))):
        a = math.sin(ph + (0 if k in (0, 3) else math.pi)) * 1.6
        m.bar((x, sd * 1.2, 1.4), (x + a * 0.6, sd * 3.6, 1.6), 0.6, "ochre")
        m.bar((x + a * 0.6, sd * 3.6, 1.6), (x + a + 0.8, sd * 4.6, 0.4), 0.5, "ochre2")
    for sd in (-1, 1):
        m.dot(8.6, sd * 1.2, 2.9, "dark", 0.5)
    for k in range(8):
        m.dot(5.5 - k * 1.6, math.sin((3.5 + k * 1.6) / 21 * 6 - ph) * 0.8, 3.4, "war_red", 0.5)
    return m


def crab(pose):
    m = V.Model(20, 24, 9)
    ph = stride(pose)
    m.ellipsoid((0, 0, 3.4), (4.4, 6.0, 2.4), "fabric_rust")
    m.ellipsoid((-0.6, 0, 4.6), (3.0, 4.2, 1.6), "rust")
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (Z < 2.6), "ivory2")
    m.fill(tops(m.g > 0) & (noise(m, 0.9, 3) > 0.68), "ivory")
    for sd in (-1, 1):
        for k in range(3):
            a = 0 if ph is None else math.sin(ph + k * 2.1 + (sd > 0) * math.pi) * 1.3
            x = 1.4 - k * 2.0
            m.bar((x, sd * 4.8, 3.2), (x + a * 0.5, sd * 8.0, 4.6), 0.6, "rust")
            m.bar((x + a * 0.5, sd * 8.0, 4.6), (x + a, sd * 10.4, 0.3), 0.55, "fabric_rust", r2=0.36)
        up = 2.4 if pose == "_e" else 0
        m.bar((3, sd * 4.6, 3.2), (6.2, sd * 6.2, 3.6 + up * 0.5), 0.8, "rust")
        m.ellipsoid((7.4, sd * 5.0, 3.8 + up), (2.2, 1.5, 1.5), "fabric_rust")
        m.box(8.0, sd * 5.0 - 0.3, 3.4 + up, 10, sd * 5.0 + 0.3, 4.4 + up, 0)
        m.bar((3.6, sd * 1.4, 4.4), (4.4, sd * 1.6, 6.8), 0.4, "rust")
        m.dot(4.5, sd * 1.6, 7.0, "dark", 0.7)
    return m


def beetle(pose):
    m = V.Model(26, 19, 11)
    ph = stride(pose)
    X, Y, Z = m._grid()
    n = noise(m, 1.3, 5)
    d = (X / 8.4) ** 2 + (Y / 5.6) ** 2 + ((Z - 2.6) / 5.8) ** 2
    on = (d < 1) & (Z > 1.8)
    m.fill(on, "opt_iron")
    m.fill(on & (n > 0.55), "opt_iron2")
    m.fill(on & (np.mod(X + np.abs(Y) * 0.6 + 20, 3.4) < 0.7), "rusty")
    m.fill(on & (np.abs(Y) < 0.5), "ember")
    m.ellipsoid((9.0, 0, 3.4), (2.6, 3.0, 2.0), "opt_iron2")
    dz = -1.0 if pose == "_e" else 0.0
    m.bar((10.6, 0, 3.6), (13, 0, 7.0 + dz * 3), 0.7, "copper", r2=0.4)
    for sd in (-1, 1):
        m.dot(10.6, sd * 1.8, 4.4, "lamp_amber", 0.5)
        m.bar((10.8, sd * 1.2, 2.6), (12.8, sd * 0.6, 1.8), 0.55, "copper")
        for k in range(3):
            a = 0 if ph is None else math.sin(ph + k * math.pi + (sd > 0) * math.pi) * 1.5
            x = 4.8 - k * 4.6
            m.bar((x, sd * 4.4, 2.6), (x + a * 0.5, sd * 7.0, 3.8), 0.7, "war_gun")
            m.bar((x + a * 0.5, sd * 7.0, 3.8), (x + a, sd * 8.6, 0.3), 0.6, "war_gun2", r2=0.4)
    return m


def snail(pose):
    m = V.Model(28, 14, 17)
    ph = stride(pose) or 0.0
    X, Y, Z = m._grid()
    s = 0.8 * math.sin(ph)
    q = (np.abs(X + 0.5) / (10.0 + s)) ** 2 + (Y / 3.0) ** 2
    foot = (q < 1) & (Z < 2.4 - 1.6 * q)
    m.fill(foot, "helix_white2")
    m.fill(foot & (Z < 0.8), "teal")
    lo = 3 if pose == "_e" else 0
    m.bar((7, 0, 1.6), (10.0, 0, 4.0 - lo * 0.4), 1.6, "helix_white2", r2=1.3)
    for sd in (-1, 1):
        m.bar((10, sd * 0.8, 4.6 - lo * 0.4), (11.8, sd * 1.7, 8.2 - lo), 0.4, "helix_white2")
        m.dot(11.9, sd * 1.7, 8.5 - lo, "teal_glow", 0.7)
    r = np.hypot(X + 1.6, Z - 6.8)
    a = np.arctan2(Z - 6.8, X + 1.6)
    on = (r < 6.0) & (np.abs(Y) < 3.9 * np.sqrt(np.clip(1 - (r / 6.2) ** 2, 0, 1)) + 0.4) & (Z > 1.2)
    m.fill(on, "umbra_violet")
    m.fill(on & (np.mod(r - a * 0.95, 3.0) < 1.1), "helix_cyan")
    for k in range(6):                                      # crystals grown on its shell
        b = 0.5 + k * 0.42
        p = np.array((-1.6 + math.cos(b) * 5.4, (-1) ** k * 1.1, 6.8 + math.sin(b) * 5.4))
        m.bar(p, p + np.array((math.cos(b), 0, math.sin(b))) * (2.2 + k % 2), 0.9, "blue2", r2=0.36)
    return m


def frog(pose):
    m = V.Model(18, 15, 13)
    k = int(pose[2]) if pose.startswith("_w") else 0
    z = (0, 3.0, 4.2, 1.6)[k]
    out = (0, 1, 1, 0)[k]
    m.ellipsoid((-0.8, 0, 3.2 + z), (4.6, 3.4, 2.6), "atlas_green")
    m.ellipsoid((3.2, 0, 4.0 + z), (2.8, 3.0, 2.0), "atlas_green")
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (Z < 2.8 + z), "atlas_cream")
    if pose == "_e":
        m.ellipsoid((4.6, 0, 2.6), (1.8, 2.2, 1.8), "atlas_cream")
    for i in range(7):
        m.dot(-4 + i * 1.2, (i % 3 - 1) * 1.8, 5.4 + z, "corv_gold", 0.7)
    for sd in (-1, 1):
        m.ellipsoid((3.8, sd * 1.9, 6.0 + z), (1.1, 1.0, 1.1), "atlas_green2")
        m.dot(4.6, sd * 2.2, 6.3 + z, "corv_gold", 0.5)
        if out:
            m.bar((-3, sd * 2.6, 2.6 + z), (-7.4, sd * 4.0, 1.6 + z * 0.6), 0.9, "atlas_green2", r2=0.6)
        else:
            m.bar((-3, sd * 2.8, 2.6 + z), (0.2, sd * 5.0, 1.4 + z), 1.1, "atlas_green2")
            m.bar((0.2, sd * 5.0, 1.2 + z), (-2.4, sd * 5.8, 0.5 + z), 0.7, "atlas_green2")
        m.bar((2.8, sd * 2.4, 2.6 + z), (4.4 + out, sd * 3.6, 0.5 + z * 0.7), 0.65, "atlas_green2")
    return m


def waddler(pose):
    m = V.Model(15, 17, 19)
    ph = stride(pose)
    s = 0 if ph is None else math.sin(ph)
    X, Y, Z = m._grid()
    ry = Y - s * 0.10 * Z
    m.fill((X / 4.0) ** 2 + (ry / 4.3) ** 2 + ((Z - 7.4) / 6.8) ** 2 < 1, "corv_navy2")
    m.fill(((X - 1.4) / 3.3) ** 2 + (ry / 3.3) ** 2 + ((Z - 6.8) / 5.8) ** 2 < 1, "white")
    hy = s * 1.4
    lo = 1.2 if pose == "_e" else 0
    m.ellipsoid((0.9 + lo, hy, 14.6 - lo), (2.7, 2.6, 2.5), "corv_navy2")
    m.bar((3, hy, 14.2 - lo), (5.6 + lo, hy, 13.6 - lo * 1.8), 0.8, "opt_yellow", r2=0.4)
    for sd in (-1, 1):
        m.dot(2.6 + lo, hy + sd * 1.7, 15.2 - lo, "white", 0.8)
        m.dot(3.0 + lo, hy + sd * 1.8, 15.3 - lo, "dark", 0.4)
        m.dot(1.4, sd * 3.6 + s, 12, "corv_gold", 0.9)
        m.bar((0, sd * 3.8 + s * 0.8, 10.6), (-0.8 + s * sd, sd * (6.0 + (1 if ph is not None else 0)), 5), 1.0, "corv_navy", r2=0.6)
        m.bar((0.4, sd * 1.9, 0.6 + max(0, s * sd) * 1.2), (2.9, sd * 2.2, 0.5 + max(0, s * sd) * 1.2), 1.0, "opt_yellow")
    return m


def cat(pose, black=False):
    coat, pale, mark = ("umbra_black", "smoke_dark", "smoke_dark") if black else ("rust", "ivory", "rust2")
    m, h, zb = beast(pose, 12.5, 5.0, 4.8, 4.6, (2.6, 2.6), (2.0, 3.4, 3.4), coat, coat, pale, step=1.8, lw=0.72)
    X, Y, Z = m._grid()
    m.ellipsoid((h[0] + 0.4, 0, h[2] + 0.4), (2.1, 2.1, 1.9), coat)
    for sd in (-1, 1):
        m.bar((h[0] - 0.2, sd * 1.3, h[2] + 1.6), (h[0] - 0.4, sd * 1.6, h[2] + 3.6), 0.85, coat, r2=0.36)
        m.dot(h[0] + 2.1, sd * 1.0, h[2] + 0.8, "lamp_green" if black else "lamp_amber", 0.42)
    m.fill((m.g == V.M[coat]) & (np.mod(X, 2.6) < 0.8) & (Z > zb), mark)
    ph = stride(pose) or 0.0
    p = (-6, 0, zb + 1)
    for k in range(1, 9):
        t = k / 8.0
        q = (-6 - 4.5 * math.sin(t * 1.9), math.sin(ph + t * 3) * 1.4 * t, zb + 1 + 6.5 * t * t)
        m.bar(p, q, 0.75, coat if k % 3 else mark)
        p = q
    m.dot(p[0], p[1], p[2], pale, 0.8)
    return m


def dog(pose, grey=False):
    coat, pale, mark = ("smoke", "smoke_dark", "umbra_black") if grey else ("wood_warm", "fabric_oat", "bark2")
    m, h, zb = beast(pose, 15, 5.6, 5.8, 7.2, (4.2, 3.6), (4.6, 3.0, 3.2), coat, pale, mark, step=2.6, lw=0.85)
    X, Y, Z = m._grid()
    n = noise(m, 2.2, 17)
    m.fill((m.g == V.M[coat]) & (n > 0.62) & (Z > zb), mark)
    m.fill((m.g == V.M[coat]) & (np.abs(X) < 5) & (np.mod(X, 1.8) < 0.5) & (Z < zb + 1) & (Z > zb - 1.6), mark)      # you can count its ribs
    for sd in (-1, 1):
        m.bar((h[0] - 0.4, sd * 1.3, h[2] + 1.2), (h[0] - 0.6, sd * 1.9, h[2] + 3.0), 0.8, mark, r2=0.5)
        m.bar((h[0] - 0.6, sd * 1.9, h[2] + 3.0), (h[0] + 0.8, sd * 2.4, h[2] + 2.6), 0.55, mark)       # one fold in each ear
    ph = stride(pose) or 0.0
    p = (-7.2, 0, zb + 1.4)
    for k in range(1, 7):
        t = k / 6.0
        q = (-7.2 - 4.6 * t, math.sin(ph + t * 2) * 1.5 * t, zb + 1.4 + 3.6 * t * t)
        m.bar(p, q, 0.8 - 0.3 * t, coat if k < 5 else mark)
        p = q
    return m


def fox(pose, v=0):
    """Comes out at dawn and dusk: brush, tall ears, black stockings. 0 red, 1
    winter white, 2 a pale desert one with ears twice the size."""
    coat, pale, mark, socks = (("rust", "ivory", "rust2", "umbra_black"), ("white", "helix_white", "helix_white2", "helix_white2"),
                               ("ochre", "fabric_oat", "ochre2", "wood_warm2"))[v]
    m, h, zb = beast(pose, 14.5, 5.0, 5.0, 5.4, (3.4, 2.6), (4.8, 2.9, 3.0), coat, pale, socks, step=2.5, lw=0.72)
    X, Y, Z = m._grid()
    m.ellipsoid((h[0] + 0.3, 0, h[2] + 0.2), (1.9, 1.9, 1.7), coat)
    m.fill((m.g == V.M[coat]) & (Z > zb + 1.2) & (np.abs(Y) < 1.1) & (X < 6), mark)
    low = pose == "_e"
    for sd in (-1, 1):
        big = 1.7 if v == 2 else 1.0
        m.bar((h[0] - 0.4, sd * 1.1, h[2] + 1.0), (h[0] - 0.9, sd * (1.5 + 0.5 * big), h[2] + 1.6 + 2.1 * big), 0.85 * big ** 0.4, coat, r2=0.36)
        m.dot(h[0] - 0.9, sd * (1.5 + 0.5 * big), h[2] + 1.7 + 2.1 * big, socks, 0.42)
        m.dot(h[0] + 1.6, sd * 1.35, h[2] - (0.9 if not low else 1.3), pale, 0.8)              # white cheeks
        m.dot(h[0] + 1.5, sd * 1.25, h[2] + 0.7, "dark", 0.42)
    ph = stride(pose)
    n = 12
    for k in range(n):                                      # the brush, thickest two thirds down, white at the tip
        t = k / (n - 1)
        if pose == "_r":                                    # round its feet
            a = math.pi * (0.95 + 0.62 * t)
            c = (math.cos(a) * 7.6 + 1.0, math.sin(a) * 4.6, 1.8)
        else:
            sway = 0.0 if ph is None else math.sin(ph + t * 2) * 1.1 * t
            c = (-7.0 - 8.4 * t, sway, zb + 1.0 - 2.6 * math.sin(t * 2.2) + (1.4 if ph is not None else 0.0) * t)
        r = 0.7 + 1.25 * math.sin(math.pi * min(1.0, 0.12 + t * 0.86)) ** 0.8
        m.ellipsoid(c, (r * 1.15, r, r), pale if t > 0.78 else coat)
        if t < 0.78:
            m.dot(c[0], c[1], c[2] + r - 0.3, mark, 0.5)
    return m


def bat(pose):
    """Small and dark, seen from above in a swarm: a furred body between two
    skin wings with bent wrists and scalloped trailing edges."""
    m = V.Model(13, 25, 13)
    X, Y, Z = m._grid()
    up = (0.62, 0.08, -0.55, 0.0)[int(pose[2])]
    out = (0.92, 1.0, 0.9, 0.72)[int(pose[2])]
    z0 = 6.0
    m.ellipsoid((0.2, 0, z0), (2.5, 1.35, 1.3), "wood_warm2")
    m.ellipsoid((2.6, 0, z0 + 0.4), (1.2, 1.1, 1.0), "wood_warm2")
    a = np.abs(Y)
    span = 10.6 * out
    u = (a - 0.7) / span
    zz = z0 + 0.5 + np.sin(np.clip(u, 0, 1) * 1.7) * up * 5.4
    lead = 1.9 + 1.7 * np.clip(u / 0.42, 0, 1) - np.clip((u - 0.42) / 0.58, 0, 1) ** 1.4 * 5.2
    back = -3.4 + 3.0 * np.clip(u, 0, 1) ** 1.5 + 1.15 * np.abs(np.sin(u * math.pi * 3.0))
    on = (u > 0) & (u < 1) & (X < lead) & (X > back) & (np.abs(Z - zz) < 0.42 + 0.35 * abs(up))
    m.fill(on, "wood_warm")
    m.fill(on & (X > lead - 0.9), "bark2")
    for q in (0.33, 0.66):
        m.fill(on & (np.abs(u - q) < 0.03), "bark2")
    for sd in (-1, 1):
        m.bar((2.6, sd * 0.6, z0 + 1.0), (2.4, sd * 1.0, z0 + 2.6), 0.5, "bark2", r2=0.32)
    m.soft = False
    return m


def rat(pose):
    m = V.Model(18, 7, 7)
    ph = stride(pose)
    s = 0 if ph is None else math.sin(ph)
    low = pose == "_e"
    m.ellipsoid((-1, 0, 2.3), (3.6, 1.7, 1.8), "gunmetal")
    hx, hz = (3.0, 1.5) if low else (3.0, 2.5)
    m.bar((1.5, 0, 2.4), (hx, 0, hz), 1.2, "gunmetal", r2=0.9)
    m.bar((hx, 0, hz), (hx + 1.6, 0, hz - 0.5), 0.7, "gunmetal", r2=0.4)
    m.dot(hx + 1.9, 0, hz - 0.5, "oru_orchid", 0.4)
    for sd in (-1, 1):
        m.dot(hx - 0.5, sd * 0.9, hz + 0.9, "fabric_rust", 0.45)
        m.dot(hx + 0.7, sd * 0.7, hz + 0.3, "lamp_red_dim", 0.35)
        for fx in (1.4, -2.8):
            k = s * sd * (1 if fx > 0 else -1)
            m.bar((fx, sd * 1.1, 1.4), (fx + k * 1.1, sd * 1.4, 0.3), 0.42, "fabric_rust")
    p = (-4.2, 0, 1.6)
    for k in range(1, 6):
        q = (-4.2 - k * 0.8, math.sin((ph or 0.6) + k * 0.9) * 0.9, 1.6 - 0.2 * k)
        m.bar(p, q, 0.36, "fabric_rust")
        p = q
    return m


# What makes each bird itself. Colours: body, belly, mantle (back and folded
# wing), bar (the band across the wing), tips, their spots, neck, hood, beak, beak
# tip, legs, tail, tail band. Shape: fat, neck (how high the head is held), head,
# beak (length, droop), leg, tail (length, width), span and chord on the wing.
GULL = dict(body="helix_white", belly="white", mantle="ter_conc2", bar="helix_white2", tips="dark", spots="helix_white", neck="helix_white", hood="helix_white",
            beak="opt_yellow", tip="war_red", legs="fabric_rust", tail="helix_white", band="helix_white2",
            fat=1.0, high=11.2, head=1.85, bill=(2.5, 0.9), leg=3.6, tails=(4.0, 1.5), span=20.0, chord=5.0, point=1.0)
PARROT = dict(body="war_red", belly="war_red2", mantle="war_red", bar="opt_yellow", tips="blue2", spots="blue", neck="war_red", hood="war_red",
              beak="atlas_cream", tip="dark", legs="deck", tail="war_red2", band="blue",
              fat=0.9, high=11.8, head=2.15, bill=(2.0, 2.0), leg=2.9, tails=(9.5, 0.9), span=16.5, chord=5.6, point=0.5)
PIGEON = dict(body="hdeck3", belly="radiator", mantle="radiator", bar="deck2", tips="deck2", spots="deck2", neck="teal2", hood="hdeck",
              beak="floor3", tip="ter_dust", legs="fabric_rust", tail="hdeck3", band="floor2",
              fat=1.12, high=10.6, head=1.6, bill=(1.7, 0.3), leg=2.9, tails=(3.8, 1.7), span=15.5, chord=5.6, point=0.6)
BIRDS = [GULL, PARROT, PIGEON]


def bird_head(m, h, b, down=0.0):
    """A head at h with its beak, eyes and what marks its face; down tips it."""
    c, s = math.cos(down), math.sin(down)

    def at(x, z, y=0.0):
        return (h[0] + x * c + z * s, y, h[2] - x * s + z * c)
    r = b["head"]
    m.ellipsoid(h, (r * 1.12, r * 0.92, r), b["hood"])
    n, droop = b["bill"]
    if b is PARROT:                                   # a bare white face and a hooked beak
        for sd in (-1, 1):
            m.dot(*at(r * 0.62, -0.1, sd * r * 0.62), "atlas_cream", 0.95)
        m.bar(at(r * 0.8, 0.4), at(r + 1.1, 0.1), 1.05, b["beak"], r2=0.9)
        m.bar(at(r + 1.1, 0.1), at(r + 1.3, -droop), 0.85, b["beak"], r2=0.42)
        m.bar(at(r * 0.8, -0.9), at(r + 0.4, -1.2), 0.6, b["tip"], r2=0.4)
    else:
        a, e = at(r * 0.85, -0.1), at(r + n, -droop * 0.6)
        m.bar(a, e, 0.62, b["beak"], r2=0.4)
        if b is GULL:
            m.dot(*at(r + n - 0.4, -droop), "war_red", 0.5)
            m.dot(*at(r + n, -droop * 0.75), b["beak"], 0.45)
        else:
            m.dot(*at(r + 0.35, 0.4), b["tip"], 0.5)       # the pale lump over a pigeon's beak
    for sd in (-1, 1):
        y = sd * r * 0.88
        m.dot(*at(r * 0.42, r * 0.34, y), "dark", 0.44)
        if b is PIGEON:
            m.dot(*at(r * 0.42, r * 0.34, y * 1.02), "orange", 0.3)


def bird(pose, v):
    """Standing: a keeled chest, folded wings that cross over the tail, thighs,
    jointed legs and spread toes. Drawn at 0.6, so its blocks match the frog's."""
    b = BIRDS[v]
    tl, tw = b["tails"]
    m = V.Model(max(26, 2 * (tl + 8)), 12, 17)
    ph = stride(pose)
    leg, f = b["leg"], b["fat"]
    z0 = leg + 2.9 * f
    lean = 0.9 if pose == "_e" else 0.0               # tips forward to peck
    rise = 0.0 if ph is None else abs(math.sin(ph)) * 0.5
    z0 += rise
    # legs: the shin leans back from the ankle, three toes and a spur
    for sd in (-1, 1):
        go = 0.0 if ph is None else math.sin(ph) * sd * 2.0
        up = 0.0 if ph is None else max(0.0, math.cos(ph) * sd) * 1.1
        hip, knee, foot = (0.3, sd * 1.3, z0 - 1.6 * f), (-0.5 + go * 0.4, sd * 1.35, leg * 0.62 + up), (0.3 + go, sd * 1.35, 0.3 + up)
        m.bar(hip, knee, 1.05, b["belly"], r2=0.5)
        m.bar(knee, foot, 0.36, b["legs"])
        for q in (-0.5, 0.0, 0.5):
            m.bar(foot, (foot[0] + 1.7, foot[1] + q * 1.7, foot[2]), 0.32, b["legs"])
        m.bar(foot, (foot[0] - 0.9, foot[1], foot[2]), 0.32, b["legs"])
    # tail: a flat fan under the wing tips
    X, Y, Z = m._grid()
    t0 = -4.0
    fall = 0.16 if b is not PARROT else 0.42
    t = (t0 - X) / tl
    on = (t > -0.3) & (t < 1) & (np.abs(Y) < tw * (0.75 + 0.35 * t if b is not PARROT else 1.25 - 0.8 * t)) & (np.abs(Z - (z0 + 0.4 + lean + (X - t0) * fall)) < 0.55)
    m.fill(on, b["tail"])
    m.fill(on & (t > (0.72 if b is not PARROT else 0.5)), b["band"])
    # body: narrow at the vent, deepest at the breast
    rump, mid, chest = (-4.2, 0, z0 + 0.7 + lean), (-0.4, 0, z0 + lean * 0.3), (2.9, 0, z0 + 0.7 - lean)
    m.bar(rump, mid, 1.2, b["body"], r2=2.65 * f)
    m.bar(mid, chest, 2.65 * f, b["body"], r2=2.35 * f)
    m.fill((m.g > 0) & (np.abs(X) < 6) & (Z < z0 - 1.1 * f) & (Z > leg * 0.8 + rise), b["belly"])
    # neck and head
    nod = 0.0 if ph is None else math.cos(ph * 2) * 0.8
    if pose == "_e":
        h, down = (7.0, 0, 3.4 + b["head"] * 0.3), 0.85
    else:
        h, down = (4.7 + nod, 0, b["high"] + rise), 0.0
    m.bar(chest, h, 2.05 * f, b["neck"], r2=b["head"] * 0.86)
    if b is PIGEON:                                   # the shine on its neck: green over violet
        a = np.asarray(chest), np.asarray(h)
        d = a[1] - a[0]
        k = ((X - a[0][0]) * d[0] + (Z - a[0][2]) * d[2]) / float(d @ d)
        m.fill((m.g == V.M["teal2"]) & (k < 0.38), "umbra_violet")
    bird_head(m, h, b, down)
    # folded wings: shoulder, coverts, a bar, long flight feathers crossed over the tail
    for sd in (-1, 1):
        c = (-0.9, sd * 2.0 * f, z0 + 0.9 + lean * 0.4)
        q = ((X - c[0]) / 4.9) ** 2 + ((Y - c[1]) / 1.15) ** 2 + ((Z - c[2] - (X - c[0]) * -0.05) / (2.05 * f)) ** 2
        w = q < 1
        m.fill(w, b["mantle"])
        low = Z < c[2] - 0.9 + (X - c[0]) * 0.12
        m.fill(w & low, b["bar"])
        if b is PIGEON:                               # two dark bars on a pale wing
            m.fill(w & low, b["mantle"])
            m.fill(w & ((np.abs(X + 1.6 - (Z - c[2]) * 0.5) < 0.45) | (np.abs(X + 3.6 - (Z - c[2]) * 0.5) < 0.45)), b["bar"])
        if b is PARROT:                               # red shoulder, yellow band, blue flight feathers
            m.fill(w & (X < 0.6 + (Z - c[2]) * 0.5), b["bar"])
            m.fill(w & (X < -1.2 + (Z - c[2]) * 0.5), b["spots"])
        end = (-8.6 if b is GULL else -6.9, sd * 0.5, z0 + 1.0 + lean)
        m.bar((-3.6, sd * 1.7 * f, z0 + 1.0 + lean * 0.8), end, 0.95, b["tips"], r2=0.42)
        if b is GULL:
            m.dot(-7.4, sd * 1.15, z0 + 1.2 + lean, b["spots"], 0.42)
            m.dot(-5.8, sd * 1.6, z0 + 1.25 + lean, b["spots"], 0.42)
    m.soft = False
    return m


# On the wing: how far the arm and the hand are lifted (radians), how much of
# the span is out, how far the hand sweeps back. _g glides.
BEATS = {"_w0": (0.62, 0.30, 0.95, 0.10), "_w1": (0.10, -0.12, 1.0, 0.0), "_w2": (-0.42, -0.62, 0.97, 0.06), "_w3": (0.34, -0.55, 0.74, 0.42), "_g": (0.13, -0.05, 1.0, 0.12)}


def fly_bird(pose, v):
    """In the air: an arm and a hand with a wrist between, slotted flight
    feathers, a fanned tail, feet tucked under."""
    b = BIRDS[v]
    tl, tw = b["tails"]
    arm, hand, out, sweep = BEATS[pose]
    span = b["span"]
    m = V.Model(max(24, 2 * (tl + 7)), 2 * span + 3, 26)
    X, Y, Z = m._grid()
    z0, f = 11.0, b["fat"]
    m.bar((-4.6, 0, z0 + 0.2), (-0.6, 0, z0), 1.0, b["body"], r2=2.1 * f)
    m.bar((-0.6, 0, z0), (3.0, 0, z0 + 0.2), 2.1 * f, b["body"], r2=1.7 * f)
    m.fill((m.g > 0) & (Z < z0 - 0.9), b["belly"])
    h = (5.6, 0, z0 + 0.7)
    m.bar((2.8, 0, z0 + 0.3), h, 1.6 * f, b["neck"], r2=b["head"] * 0.8)
    bird_head(m, h, b, 0.12)
    for sd in (-1, 1):
        m.bar((-2.4, sd * 0.8, z0 - 1.5), (-4.8, sd * 0.8, z0 - 1.0), 0.36, b["legs"])
    # tail
    t = (-4.0 - X) / tl
    fan = tw * (0.8 + 1.0 * t) if b is not PARROT else tw * (1.4 - 0.95 * t)
    on = (t > -0.2) & (t < 1.0 - 0.1 * (np.abs(Y) / max(tw, 1)) ** 2) & (np.abs(Y) < fan) & (np.abs(Z - z0 - 0.2) < 0.5)
    m.fill(on, b["tail"])
    m.fill(on & (t > (0.74 if b is not PARROT else 0.5)), b["band"])
    # wings: u runs out along the feathers, 0 at the shoulder to 1 at the tip
    a = np.abs(Y)
    wrist = 0.42 * span * out
    ya = 0.8 + wrist * math.cos(arm)
    za = z0 + 0.9 + wrist * math.sin(arm)
    inner = a <= ya
    lh = 0.58 * span * out * math.cos(hand)
    u = np.where(inner, 0.42 * (a - 0.8) / max(ya - 0.8, 0.1), 0.42 + 0.58 * (a - ya) / max(lh, 0.1))
    zz = np.where(inner, z0 + 0.9 + (a - 0.8) * math.tan(arm), za + (a - ya) * math.tan(hand))
    k = np.clip((u - 0.42) / 0.58, 0, 1)
    lead = 2.3 + 1.5 * np.clip(u / 0.42, 0, 1) - k ** 1.5 * (4.6 * b["point"] + 1.2) - k * sweep * 9.0
    chord = b["chord"] * (1.12 - 0.18 * np.clip(u / 0.42, 0, 1) - 0.62 * k ** 1.4)
    back = lead - X
    ragged = np.where(k > 0.25, (np.floor(a / 1.5) % 2) * 1.0 * k, 0.0)             # gaps between the fingers
    thick = 0.42 + 0.35 * np.clip(1 - back / 2.0, 0, 1) * (1 - k) + 0.5 * abs(math.tan(arm if pose != "_w2" else hand)) * 0.6
    on = (u < 1) & (a > 0.6) & (back > 0) & (back < chord - ragged) & (np.abs(Z - zz) < thick)
    m.fill(on, b["mantle"])
    m.fill(on & (back > chord * 0.72) & (k < 0.35), b["bar"] if b is not PARROT else b["spots"])
    if b is PARROT:
        m.fill(on & (back > chord * 0.34) & (back <= chord * 0.62), b["bar"])
        m.fill(on & ((back > chord * 0.62) | (k > 0.3)), b["spots"])
        m.fill(on & (k > 0.72), b["tips"])
    elif b is GULL:
        m.fill(on & (k > 0.62), b["tips"])
        m.fill(on & (k > 0.84) & (k < 0.93), b["spots"])
    else:
        m.fill(on & (back > chord * 0.45) & (back < chord * 0.58) & (k < 0.3), b["bar"])
        m.fill(on & (k > 0.6), b["tips"])
    m.soft = False
    return m


def moth(pose, v):
    wing, spot, glow = (("fabric_rust", "corv_gold", "ivory") if v == 0 else ("cyan_dim", "helix_cyan", "cyan"))
    m = V.Model(9, 12, 9)
    X, Y, Z = m._grid()
    ang = (1.15, 0.35, -0.45, 0.35)[int(pose[2])]
    m.bar((-1.6, 0, 4), (1.6, 0, 4), 0.55, "dark")
    u = np.abs(Y) * math.cos(ang) + (Z - 4.2) * math.sin(ang)
    w = -np.abs(Y) * math.sin(ang) + (Z - 4.2) * math.cos(ang)
    fore = ((X - 0.9) / 1.9) ** 2 + ((u - 2.6) / 2.5) ** 2 < 1
    hind = ((X + 1.5) / 1.6) ** 2 + ((u - 1.9) / 1.9) ** 2 < 1
    on = (fore | hind) & (np.abs(w) < 0.4) & (u > 0)
    m.fill(on, wing)
    m.fill(on & hind & ~fore, spot)
    m.fill(on & (((X - 1.0) ** 2 + (u - 3.2) ** 2) < 0.6), glow)
    m.soft = False
    return m


def jelly(pose):
    m = V.Model(18, 18, 26)
    X, Y, Z = m._grid()
    k = int(pose[2])
    sq = (1.0, 0.86, 0.78, 0.92)[k]
    R, H, zc = 7.6 * sq, 6.2 / sq ** 0.6, 15.5
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    bell = ((q / R) ** 2 + ((Z - zc) / H) ** 2 < 1) & (Z > zc - 0.6)
    core = ((q / (R * 0.74)) ** 2 + ((Z - zc) / (H * 0.72)) ** 2 < 1)
    m.fill(bell & ~core, "umbra_violet")
    m.fill(bell & ~core & (np.cos(a * 8) > 0.55), "helix_cyan")
    m.fill(bell & (Z > zc + H * 0.78), "helix_cyan")
    m.ellipsoid((0, 0, zc + 0.6), (2.4, 2.4, 2.0), "cyan_dim")
    for i in range(8):
        b = i * TAU / 8
        x, y = math.cos(b) * R * 0.88, math.sin(b) * R * 0.88
        p = (x, y, zc)
        for j in range(1, 8):
            t = j / 7.0
            e = (x * (1 - 0.3 * t) + math.sin(t * 5 + k * TAU / 4 + i) * 1.0 * t, y * (1 - 0.3 * t), zc - (12 if i % 2 else 8) * t)
            m.bar(p, e, 0.45, "umbra_violet" if j < 4 else "helix_cyan")
            p = e
        m.dot(p[0], p[1], p[2], "cyan", 0.55)
    return m


def fish(pose):
    m = V.Model(18, 9, 5)
    X, Y, Z = m._grid()
    ph = stride(pose)
    c = np.sin(ph - X * 0.42) * np.clip((4 - X) * 0.14, 0, 1.6)
    w = np.where(X > -5, 2.0 * np.sqrt(np.clip(1 - ((X - 1.2) / 6.6) ** 2, 0, 1)), (-X - 4) * 0.75)
    on = (np.abs(Y - c) < w) & (X > -7.8) & (np.abs(Z - 2) < np.where(X > -5, 1.6, 0.6))
    m.fill(on, "heat_blue")
    m.fill(on & (np.abs(Y - c) < w * 0.45), "steel")
    m.fill(on & (X < -5), "fabric_rust")
    for sd in (-1, 1):
        m.fill((np.abs(X - 1.5 + np.abs(Y) * 0.6) < 0.9) & (sd * Y > 1.2) & (sd * Y < 3.6) & (np.abs(Z - 1.8) < 0.4), "fabric_rust")
    m.soft = False
    return m


def stalker(pose, v=0):
    coat, belly, dark, spine, eye = (("ochre", "fabric_oat", "bark2", "bark2", "lamp_amber"), ("white", "helix_white", "steel", "heat_blue", "lamp_blue"),
                                     ("umbra_black", "smoke_dark", "smoke_dark", "war_red", "lamp_red"))[v]
    m, h, zb = beast(pose, 21, 7.6, 7.4, 7.6, (5.0, 2.4), (6.2, 4.0, 3.9), coat, belly, dark, step=3.4, lw=1.15, hump=1.4)
    X, Y, Z = m._grid()
    n = noise(m, 1.2, 9)
    m.fill((m.g == V.M[coat]) & (Z > zb) & (np.mod(X + np.abs(Y) * 0.8, 4.2) < 1.1) & (n > 0.3), dark if v != 2 else spine)
    low = pose == "_e"
    dx, dz = (4.4, -0.8) if low else (5.2, -1.2)
    m.bar((h[0] + 0.6, 0, h[2] - 1.6), (h[0] + dx, 0, h[2] + dz - 1.6), 1.25, belly, r2=0.8)       # the lower jaw, a little open
    for sd in (-1, 1):
        m.bar((h[0] + dx - 1.0, sd * 1.2, h[2] + dz + 0.6), (h[0] + dx - 0.6, sd * 1.3, h[2] + dz - 2.2), 0.46, "ivory", r2=0.36)
        m.bar((h[0] - 0.6, sd * 1.4, h[2] + 1.4), (h[0] - 3.2, sd * 2.4, h[2] + 3.6), 0.95, coat, r2=0.4)      # ears laid back
        m.dot(h[0] + 2.0, sd * 1.75, h[2] + 1.0, eye, 0.62)
        for fx in (1, -1):
            m.bar((fx * 21 * 0.31, sd * 2.4, zb + 0.5), (fx * 21 * 0.34, sd * 2.4, zb - 3.0), 2.1, coat, r2=1.4)      # shoulder and haunch
    for k in range(8):                                                          # quills down the back
        x = 7.4 - k * 2.0
        t = 1.0 - abs(k - 2.5) / 7.0
        m.bar((x, 0, zb + 3.6 + (1.2 if k < 5 else 0)), (x - 1.8, 0, zb + 4.6 + 3.2 * t), 0.62, spine, r2=0.36)
    ph = stride(pose) or 0.0
    p = (-9.6, 0, zb + 1.4)
    for k in range(1, 9):
        t = k / 8.0
        q = (-9.6 - 11 * t, math.sin(ph + t * 3) * 1.8 * t, zb + 1.4 - 3.4 * math.sin(t * 2.4) + 3.0 * t * t)
        m.bar(p, q, 1.05 - 0.55 * t, coat if k < 7 else spine)
        p = q
    return m


def ravager(pose, pale=False):
    hide, belly, dark, plate, rim, eye = (("fabric_oat", "ivory2", "smoke_dark", "ivory", "war_red", "lamp_red") if pale
                                          else ("war_gun", "rust", "war_gun2", "opt_iron", "ember", "lamp_amber"))
    m, h, zb = beast(pose, 29, 14.5, 13, 9.0, (6.8, 0.6), (8.0, 7.0, 6.6), hide, belly, dark, step=2.8, lw=2.1, hump=3.0)
    X, Y, Z = m._grid()
    for k in range(6):                                                          # overlapping back plates, the middle ones tallest
        x = 10.0 - k * 4.2
        w = 6.6 - abs(k - 1.5) * 0.9
        top = zb + 6.4 + (3.0 - abs(k - 1) * 0.9 if k < 4 else 0.0)
        d = ((X - x + (Z - zb - 4) * 0.35) / 2.3) ** 2 + (Y / w) ** 2 + ((Z - zb - 2.2) / max(3.0, top - zb - 2.2)) ** 2
        m.fill((d < 1) & (Z > zb + 1.5), plate)
        m.fill((d < 1) & (d > 0.72) & (Z > zb + 1.5) & (X < x - 0.6), rim)
        for sd in (-1, 1):
            m.bar((x, sd * w * 0.72, zb + 4.2), (x - 2.4, sd * (w * 0.72 + 2.6), zb + 6.6), 0.9, plate, r2=0.4)
    low = pose == "_e"
    ex, ez = (4.6, -2.2) if low else (6.6, -1.4)
    for sd in (-1, 1):
        a = (h[0] + ex - 1.8, sd * 2.6, h[2] + ez - 0.4)
        b = (h[0] + ex + 1.2, sd * 4.6, h[2] + ez - 0.6)
        m.bar(a, b, 1.0, "ivory2", r2=0.8)
        m.bar(b, (h[0] + ex + 4.4, sd * 4.0, h[2] + ez + 3.0), 0.8, "ivory", r2=0.38)
        m.bar((h[0] - 0.4, sd * 2.8, h[2] + 2.4), (h[0] - 3.8, sd * 5.0, h[2] + 5.2), 1.3, plate, r2=0.5)
        m.dot(h[0] + 2.6, sd * 2.9, h[2] + 1.6, eye, 0.8)
    m.bar((h[0] + 0.4, 0, h[2] - 2.6), (h[0] + ex, 0, h[2] + ez - 2.6), 2.2, belly, r2=1.5)
    for k in range(5):
        m.dot(h[0] + ex - 0.4 - k * 1.0, 1.7, h[2] + ez - 1.0, "ivory", 0.5)
        m.dot(h[0] + ex - 0.4 - k * 1.0, -1.7, h[2] + ez - 1.0, "ivory", 0.5)
    ph = stride(pose) or 0.0
    p = (-13, 0, zb)
    for k in range(1, 6):
        t = k / 5.0
        q = (-13 - 8.6 * t, math.sin(ph + t * 2) * 1.6 * t, zb - 3.4 * t)
        m.bar(p, q, 2.6 - 1.7 * t, hide)
        p = q
    m.dot(p[0], p[1], p[2], plate, 1.7)
    return m


def lying(m, back=False, left=False):
    """The same animal dead: rolled onto its side (left: the other one, for
    a head to the west, so the legs never point at the camera), or its back."""
    g = m.g
    k = np.argwhere(g > 0)
    (x0, y0, z0), (x1, y1, z1) = k.min(0), k.max(0) + 1
    g = g[x0:x1, y0:y1, z0:z1]
    g = g[:, ::-1, ::-1] if back else np.transpose(g, (0, 2, 1))[:, ::1 if left else -1, :]
    sx, sy, sz = (n + 4 for n in g.shape)
    out = V.Model(math.ceil(sx / 2), math.ceil(sy / 2), math.ceil(sz / 2))
    ox, oy = (out.g.shape[0] - g.shape[0]) // 2, (out.g.shape[1] - g.shape[1]) // 2
    out.g[ox:ox + g.shape[0], oy:oy + g.shape[1], 0:g.shape[2]] = g
    # no lamps in a dead eye
    for lamp in ("lamp_amber", "lamp_red", "lamp_blue", "lamp_green"):
        out.g[out.g == V.M[lamp]] = V.M["dark"]
    return out


WALK, FLAP = POSES, POSES[2:]
REST = POSES + ("_r",)
WING = FLAP + ("_g",)
ON_BACK = ("crab", "beetle", "snail")
ALIVE = ("cat", "cat_v2", "dog", "dog_v2", "rat", "bird", "bird_v2", "bird_v3")           # in towns: small_animals.py makes their dead
# drawn smaller than modelled, as SIZE in wildlife.gd: made in bigger cells (armour_blocks.py)
SIZE = {"beetle": 0.62, "frog": 0.6, "crab": 0.62, "waddler": 0.7, "lizard": 0.8, "snail": 0.7, "hopper": 0.85, "hopper_v2": 0.85, "moth": 0.7, "moth_v2": 0.7, "jelly": 0.85, "fish": 0.75, "bat": 0.62}
SIZE.update({f + "bird" + t: 0.6 for f in ("", "fly_") for t in ("", "_v2", "_v3")})
MODELS = {
    "antler": (antler, REST), "loper": (loper, REST), "woolback": (woolback, REST), "tapir": (tapir, REST),
    "hopper": (hopper, WALK), "hopper_v2": (lambda p: hopper(p, True), WALK),
    "lizard": (lizard, WALK), "crab": (crab, WALK), "beetle": (beetle, WALK), "snail": (snail, WALK), "frog": (frog, WALK), "waddler": (waddler, WALK),
    "stalker": (stalker, WALK), "stalker_v2": (lambda p: stalker(p, 1), WALK), "stalker_v3": (lambda p: stalker(p, 2), WALK),
    "ravager": (ravager, WALK), "ravager_v2": (lambda p: ravager(p, True), WALK),
    "cat": (cat, WALK), "cat_v2": (lambda p: cat(p, True), WALK),
    "dog": (dog, WALK), "dog_v2": (lambda p: dog(p, True), WALK), "rat": (rat, WALK),
    "fox": (fox, REST), "fox_v2": (lambda p: fox(p, 1), REST), "fox_v3": (lambda p: fox(p, 2), REST), "bat": (bat, FLAP),
    "moth": (lambda p: moth(p, 0), FLAP), "moth_v2": (lambda p: moth(p, 1), FLAP), "jelly": (jelly, FLAP), "fish": (fish, FLAP),
}
for _v in range(3):
    _t = "_v%d" % (_v + 1) if _v else ""
    MODELS["bird" + _t] = (lambda p, v=_v: bird(p, v), WALK)
    MODELS["fly_bird" + _t] = (lambda p, v=_v: fly_bird(p, v), WING)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    for n, (make, poses) in MODELS.items():
        if args and n not in args:
            continue
        blocks.S = SIZE.get(n, 1.0)
        for pose in poses + (() if poses not in (WALK, REST) or n in ALIVE else ("_d",) if n.split("_")[0] in ON_BACK else ("_d", "_d2")):
            m = blocks.whole(lying, make(""), n.split("_")[0] in ON_BACK, pose == "_d2") if pose[:2] == "_d" else make(pose)
            m.extra["true_shade"] = True
            m.export("vx_an_" + n + pose, **kw)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
