"""The storm the Storm cloud ray lives in (galaxy/deep/eye.gd): the maps of its
eye, a round room of clear air with cloud standing round it, and of the lane that
winds in through the storm. The cloud itself is live, so there is no picture.

    eye.json         how far every place is from the cloud, how high the cloud
                     stands there, the way in, where lightning crosses it

    python3 art/voxel/pipeline/storm_eye.py
"""
import base64
import json
import math
import os

import numpy as np
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
RX, RY = 960.0, 720.0                              # the eye
STEP = 12.0
X0, X1, Y0, Y1 = -3760.0, 1300.0, -1080.0, 1180.0
WAY = [(-3560, 520), (-3180, 470), (-2820, 130), (-2520, -330), (-2120, -480), (-1760, -200), (-1560, 230), (-1280, 420), (-940, 280), (-640, 150)]
WIDE = (150, 150, 165, 175, 160, 165, 160, 165, 190, 200)
GATES = (0.17, 0.31, 0.46, 0.60, 0.74)             # how far along lightning crosses


def spline(P, n):
    P = np.array(P, float)
    P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-2]])


def main():
    gx = np.arange(X0 + STEP / 2, X1, STEP)
    gy = np.arange(Y0 + STEP / 2, Y1, STEP)
    X, Y = np.meshgrid(gx, gy, indexing="ij")
    line = spline([(x, y, w) for (x, y), w in zip(WAY, WIDE)], 24)
    D = np.full(X.shape, 1e9)
    for x, y, w in line:
        D = np.minimum(D, np.hypot(X - x, Y - y) - w)
    a = np.arctan2(Y / RY, X / RX)
    lobes = 0.030 * np.sin(a * 4 + 0.6) + 0.022 * np.sin(a * 7 + 2.0) + 0.012 * np.sin(a * 13)
    D = np.minimum(D, (np.hypot(X / RX, Y / RY) - 1 - lobes) * RY)
    # the cloud stands high behind the open and low before it, where it would hide you
    south = np.zeros_like(D)
    run = np.zeros(len(gx))
    for b in range(len(gy)):
        run = np.where(D[:, b] < 0, 0.0, run + STEP)
        south[:, b] = np.where((D[:, :b + 1] < 0).any(axis=1), run, 9999.0)
    bank = np.clip(D / 300.0, 0, 1) ** 0.7 * 250.0
    bank = gaussian_filter(np.minimum(bank, 14 + south * 0.42), 2.2)
    way = line[::3]
    gates = []
    for f in GATES:
        i = int(f * (len(line) - 1))
        d = line[i + 1][:2] - line[i - 1][:2]
        n = np.array((-d[1], d[0])) / math.hypot(*d)
        c, w = line[i][:2], line[i][2] + 30
        gates.append([round(float(q), 1) for q in (*(c - n * w), *(c + n * w))])
    v = np.clip(np.round(D / 4.0) + 128, 0, 255).astype(np.uint8)
    out = {"rect": [X0, Y0, X1 - X0, Y1 - Y0], "tilt": 38.0, "z0": 0, "tall": 1, "hall": [RX, RY], "holes": [], "way": [[round(float(x), 1), round(float(y), 1), round(float(w))] for x, y, w in way], "gates": gates,
           "sdf": {"x": X0, "y": Y0, "step": STEP, "w": len(gx), "h": len(gy), "d": base64.b64encode(v.T.tobytes()).decode()},
           "bank": base64.b64encode(np.clip(bank, 0, 255).astype(np.uint8).T.tobytes()).decode()}
    json.dump(out, open(OUT + "/eye.json", "w"))
    print("eye", v.shape, "start", WAY[0])


if __name__ == "__main__":
    main()
