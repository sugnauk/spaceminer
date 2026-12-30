"""The storm that never moves, from space (godot/src/careers/deep_hunts.gd,
"storm"): a great drum of cloud turning round an open eye, and lightning in
its throat for as long as the Storm cloud ray lives there. Two pictures: the
storm with the light on, and what is left once the ray is dead, coming apart
in banks with a clear lane between them.

    python3 art/voxel/pipeline/storm_outside.py

Writes godot/assets/deep/storm_on.webp and storm_off.webp; the eye is the
middle of the picture.
"""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
W, H = 540, 420
SX, SY = 0.80, 0.60                 # seen from in front and above: height up the picture, depth down it
N = 560
EYE = 52.0
SUN = np.array((-0.55, -0.45, 0.70)) / np.linalg.norm((-0.55, -0.45, 0.70))
RAMP = [(0.0, (9, 12, 24)), (0.30, (24, 32, 54)), (0.55, (52, 68, 96)), (0.78, (118, 142, 168)), (1.0, (204, 220, 230))]


def noise(seed, *sizes):
    r = np.random.default_rng(seed)
    out = np.zeros((N, N))
    for k, s in enumerate(sizes):
        n = gaussian_filter(r.random((N, N)), s, mode="wrap")
        out += (n - n.mean()) / n.std() * 0.5 ** k
    return out / sum(0.5 ** k for k in range(len(sizes)))


def ground():
    y, x = np.mgrid[0:N, 0:N] - N / 2.0
    d = np.hypot(x, y) + 1e-6
    a = np.arctan2(y, x)
    # the cloud is wound round the eye: read the noise along a spiral
    turn = a + 2.5 * np.log(d / EYE + 0.35)
    n = map_coordinates(noise(5, 15, 7, 3), [turn / (2 * np.pi) * N, d * 0.85], order=1, mode="wrap")
    puff = map_coordinates(noise(9, 9, 4), [y + N / 2 + 9 * n, x + N / 2], order=1, mode="wrap")
    arms = 0.5 + 0.5 * np.cos(3 * turn)
    rim = 205 + 26 * np.cos(3 * turn + 0.6) + 15 * n
    wall = np.clip((d - EYE + 6 * n) / 34.0, 0, 1) ** 0.6
    edge = np.clip((rim - d) / 95.0, 0, 1) ** 0.75
    h = wall * edge * (56 + 30 * arms + 20 * n + 9 * puff) - 46 * (1 - np.clip((d - EYE * 0.45) / 40, 0, 1))
    return h, np.clip((rim - d) / 26.0 + 0.3 * n, 0, 1), d, turn


def apart(h, there, d):
    """The storm with nobody to hold it together: lower, torn, the lane open from side to side."""
    y, x = np.mgrid[0:N, 0:N] - N / 2.0
    n = noise(17, 26, 12, 5)
    lane = np.abs(y - 0.10 * x - 20 * np.sin(x / 85.0))
    keep = np.clip((lane - 34 + 9 * n) / 44.0, 0, 1) * np.clip(0.80 + 1.0 * n, 0, 1) * np.clip((250 - d) / 60.0, 0, 1)
    h = np.maximum(h, 14 + 8 * n) * (0.25 + 0.55 * keep)
    return h * keep ** 0.4, np.minimum(np.where(d < 90, 1.0, there) * np.clip(1.4 + n, 0, 1), keep * 1.5)


def main():
    for what in ("off", "on"):
        h, there, d, turn = ground()
        if what == "off":
            h, there = apart(h, there, d)
        picture(what, h, there, d)


def picture(what, h, there, d):
    gy, gx = np.gradient(gaussian_filter(h, 0.7))
    n = np.stack([-gx, -gy, np.ones_like(h) * 1.1], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lit = np.clip(n @ SUN, 0, 1) * 0.90 + 0.14 + 0.0022 * h
    lit *= 0.45 + 0.55 * np.clip((h - gaussian_filter(h, 14)) / 26 + 0.75, 0, 1)      # the furrows lie in shade
    lit = np.floor(np.clip(lit, 0, 1) * 13) / 13
    ks = [k for k, _ in RAMP]
    base = np.stack([np.interp(lit, ks, [c[i] for _, c in RAMP]) for i in range(3)], -1)
    bolt = np.zeros((N, N))
    r = np.random.default_rng(3)
    for k in range(5):                                   # forks that climb the wall of the eye
        a, q = k * 1.257 + r.random() * 0.5, 14.0
        while q < 118 + 40 * r.random():
            i, j = int(N / 2 + np.sin(a) * q), int(N / 2 + np.cos(a) * q)
            bolt[i:i + 2, j:j + 2] = 1
            q += 0.7
            a += r.normal(0, 0.034)
    glow = np.exp(-(d / 66.0) ** 2) + 0.9 * gaussian_filter(bolt, 7) * 3
    c = base.copy()
    if what == "on":
        face = 0.45 + 0.75 * np.clip(1 - h / 70.0, 0, 1)
        c += (glow * face)[..., None] * np.array((66, 196, 226))
        c = np.where(bolt[..., None] > 0, np.array((226, 252, 255)), c)
    img = np.zeros((H, W, 4))
    foot = np.round(H / 2 + (np.arange(N)[:, None] - N / 2) * SX * 0.92 - h * SY).astype(int)
    foot = np.vstack([foot[1:], foot[-1:]])
    for i in range(N):                               # from the back to the front, each row down to the next one's foot
        row = h[i]
        y0 = np.round(H / 2 + (i - N / 2) * SX * 0.92 - row * SY).astype(int)
        for j in range(N):
            x = j - N // 2 + W // 2
            if there[i, j] <= 0 or x < 0 or x >= W:
                continue
            a, b = max(0, y0[j]), min(H, max(foot[i, j] + 1, y0[j] + 2) + int(max(0.0, row[j]) * SY * (1 if there[i, j] > 0.8 else 0.15)))
            if b > a:
                k = there[i, j]
                k = k if k > 0.85 or (i * 7 + j * 3) % 5 / 5.0 < k else 0.0      # its rim frays
                if k > 0:
                    img[a:b, x, :3] = c[i, j]
                    img[a:b, x, 3] = 255
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "storm_%s.webp" % what), lossless=True, quality=90)


if __name__ == "__main__":
    main()
