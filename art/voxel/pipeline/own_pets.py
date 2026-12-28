"""Cats and dogs (vx_own_<build>*): your own, and those of stations, outposts
and cities, in blocks the size of a suit's (0.75 world units, block()).

A pose is a list of limbs (`Body.limb`) melted together. Every cell also
knows where on the animal it is (along the spine, how high, which side), so a
coat's stripes and patches stay put from pose to pose.

A model holds no colours. Its cells are codes: which part of the animal
(`ZONES`), and whether it lies in a stripe, a patch or a streak of second tone,
or an eye, a nose, the inside of an ear (`SPECIAL`). Every collar's cells are
in its manifest. The game colours them as it needs them (godot/src/art/
pet_coats.gd) from the tables written here to pet_coats.json, so a new coat
(`COATS`), collar colour or bed colour needs no new models.

Run from the repo root:
    python3 art/voxel/pipeline/own_pets.py [names...] [--fast]
"""
import base64
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V, noise3  # noqa: E402

S = 1.0                          # cells to a drawn half voxel: the size the game draws it at (block())
ZONES = ("back", "flank", "belly", "face", "muzzle", "ear", "sock", "tip")
# after the 128 codes of the coat
SPECIAL = {"eye": 129, "nose": 130, "ear_in": 131, "shut": 132}
TAU = math.tau
_NOISE = {}


def vec(*a):
    return np.array(a, float)


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def field(u, a, h, scale, seed):
    """Smooth noise by where on the animal a cell is, 0 to 1."""
    if seed not in _NOISE:
        _NOISE[seed] = noise3((96, 64, 64), 4.0, seed)
    n = _NOISE[seed]
    i = np.clip((u * scale * 16 + 24).astype(int), 0, 95)
    j = np.clip((a * scale * 9 + 32).astype(int), 0, 63)
    k = np.clip((h * scale * 9 + 32).astype(int), 0, 63)
    return n[i, j, k]


class Body(V.Model):
    def __init__(self, sx, sy, sz):
        super().__init__(*(2 * math.ceil(q * S / 2) for q in (sx, sy, sz)))
        self.extra["fine"] = 0.5 / S
        self.extra["true_shade"] = True
        self.soft = False
        self.book = "pets"
        g = super()._grid()
        self.P = [q / S for q in np.broadcast_arrays(*g)]
        self.d = np.full(self.g.shape, 9.0)            # how far outside the body
        self.near = np.full(self.g.shape, 9.0)
        self.zone = np.zeros(self.g.shape, np.uint8)
        self.u, self.a, self.h = (np.zeros(self.g.shape, np.float32) for _ in range(3))
        self.after = []                                # eyes, nose, collar: over the coat

    def _grid(self):
        return self.P

    def limb(self, a, b, ra, rb=None, zone="flank", u=(0, 0), k=0.8, up=(0, 0, 1), flat=None):
        """A tapering limb from a to b, melted in over k. zone: a name, or
        "body" (back, flank and belly by height) or "leg" (its foot a sock).
        flat: (direction, how much thinner that way)."""
        a, b = vec(*a), vec(*b)
        rb = ra if rb is None else rb
        ra, rb = max(ra, 0.38 / S), max(rb, 0.38 / S)      # never thinner than a cell
        X, Y, Z = self.P
        v = b - a
        L = max(float(v @ v), 1e-9)
        t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / L, 0, 1)
        w = [X - a[0] - t * v[0], Y - a[1] - t * v[1], Z - a[2] - t * v[2]]
        if flat:
            n, thin = unit(vec(*flat[0])), flat[1]
            q = (w[0] * n[0] + w[1] * n[1] + w[2] * n[2]) * (thin - 1.0)
            w = [w[i] + q * n[i] for i in range(3)]
        r = ra + (rb - ra) * t
        d = np.sqrt(w[0] ** 2 + w[1] ** 2 + w[2] ** 2) - r
        nv = unit(v)
        top = vec(*up)
        top = unit(top - nv * (top @ nv)) if abs(unit(top) @ nv) < 0.98 else unit(vec(-1, 0, 0.01))
        side = np.cross(top, nv)
        hh = (w[0] * top[0] + w[1] * top[1] + w[2] * top[2]) / np.maximum(r, 0.1)
        aa = (w[0] * side[0] + w[1] * side[1] + w[2] * side[2]) / np.maximum(r, 0.1)
        on = d < self.near
        self.near[on] = d[on]
        uu = u[0] + (u[1] - u[0]) * t
        self.u[on], self.a[on], self.h[on] = uu[on], aa[on], hh[on]
        if zone == "body":
            zz = np.where(hh > 0.25, 0, np.where(hh < -0.5, 2, 1))
        elif zone == "leg":
            zz = np.where(uu > 1.62, 6, 1)
        elif zone == "tail":
            zz = np.where(uu > 0.72, 7, 0)
        else:
            zz = np.full(d.shape, ZONES.index(zone))
        self.zone[on] = zz[on]
        q = np.clip(0.5 + 0.5 * (self.d - d) / k, 0, 1)
        self.d = self.d * (1 - q) + d * q - k * q * (1 - q)
        return self

    def chain(self, pts, radii, zone="flank", u=(0, 1), k=0.8, **kw):
        n = len(pts) - 1
        for i in range(n):
            self.limb(pts[i], pts[i + 1], radii[i], radii[i + 1], zone, (u[0] + (u[1] - u[0]) * i / n, u[0] + (u[1] - u[0]) * (i + 1) / n), k, **kw)

    def ball(self, p, r, mat):
        if r < 0.42 / S:                               # smaller than a cell: the one it is in
            k = [int(np.clip(math.floor(p[i] * 2 * S + (self.g.shape[i] / 2 if i < 2 else 0)), 0, self.g.shape[i] - 1)) for i in range(3)]
            self.after.append(lambda _on: self.g.__setitem__(tuple(k), SPECIAL[mat]))
        else:
            self.after.append((p, r, SPECIAL[mat]))

    def skin(self, a, b, mat):
        """Colour the outermost cell of the body on the way from a through b."""
        def put(on):
            best = None
            for t in np.linspace(0, 2.5, 60):
                p = a + (b - a) * t
                k = tuple(int(math.floor(p[i] * 2 * S + (self.g.shape[i] / 2 if i < 2 else 0))) for i in range(3))
                if all(0 <= k[i] < self.g.shape[i] for i in range(3)) and self.g[k]:
                    best = k
            if best:
                self.g[best] = SPECIAL[mat]
        self.after.append(put)

    def paint(self, kind, shag=0.0):
        """Turn the melted body into cells: a code each (see lut())."""
        d = self.d
        if shag:                                       # tufts, not fuzz
            d = d - shag * (field(self.u, self.a, self.h, 2.6, 71) - 0.45) * 2.0 * (self.zone != 4) * (self.zone != 3)
        on = d < 0
        wob = field(self.u, self.a, self.h, 1.1, 5)
        f, w = STRIPES[kind]
        wave = np.mod(self.u * f + (wob - 0.5) * 0.8 + 0.22 * np.abs(self.a), 1.0)
        stripe = (wave < np.where(self.u > 1, w * 0.62, w)) & (self.zone != 4) & (self.zone != 2)
        stripe |= (self.zone == 0) & (np.abs(self.a) < 0.2) & (self.h > 0)
        one, two = (field(self.u, self.a, self.h, 0.75, q[0]) for q in PATCHES[kind])
        patch = np.where(one > PATCHES[kind][0][1], 1, 0) + np.where(two * PATCHES[kind][1][2] > PATCHES[kind][1][1], 2, 0)
        tone = field(self.u, self.a, self.h, 3.1, 29) > 0.76       # hair is never one flat colour
        code = 1 + self.zone.astype(int) + 8 * stripe + 16 * patch + 64 * tone
        self.g[on] = code[on].astype(np.uint8)
        X, Y, Z = self.P
        for f in self.after:
            f(on) if callable(f) else self.fill((X - f[0][0]) ** 2 + (Y - f[0][1]) ** 2 + (Z - f[0][2]) ** 2 <= f[1] ** 2, f[2])
        return self


# how stripes run (how many to a body, how wide), and two sorts of patches
# (seed, from where on, 1 or -1: the high or the low places)
STRIPES = {"cat": (6.0, 0.36), "dog": (13.0, 0.4)}
PATCHES = {"cat": ((11, 0.56, 1), (11, -0.40, -1)), "dog": ((37, 0.52, 1), (11, 0.54, 1))}


# ------------------------------------------------------------------- coats
def coat(back, flank=None, belly=None, face=None, muzzle=None, ear=None, sock=None, tip=None, **kw):
    flank = flank or back
    z = dict(back=back, flank=flank, belly=belly or flank, face=face or flank, muzzle=muzzle or belly or flank, ear=ear or back, sock=sock or flank, tip=tip or back)
    return dict(zones=z, **kw)


def lut(c):
    """What colour each code is in this coat: 256 material rows."""
    out = [0] * 256
    for k in range(128):
        row = c["zones"][ZONES[k % 8]]
        row = row if isinstance(row, tuple) else (row,)
        patch = k >> 4 & 3
        has = patch & c.get("patches", 0)                          # plain, stripe, patch, the other patch
        mi = (3 if has == 2 and c["patches"] == 3 else 2) if has else (k >> 3 & 1) if c.get("stripes") else 0
        mat = row[mi] if mi < len(row) and row[mi] else row[0]
        out[k + 1] = V.M[TONES.get(mat, mat) if k >> 6 & 1 else mat]
    iris = c["eye"]
    out[SPECIAL["eye"]] = V.M["pt_pupil" if iris == "pt_eye_brown" else iris]
    out[SPECIAL["nose"]] = V.M[c.get("nose", "pt_pink")]
    ear = c["zones"]["ear"]
    out[SPECIAL["ear_in"]] = V.M["pt_pink2" if c.get("pink", True) else ear if isinstance(ear, str) else ear[0]]
    out[SPECIAL["shut"]] = V.M["pt_ink2"]
    return out


_g, _s, _b = ("pt_ginger", "pt_ginger3"), ("pt_silver", "pt_slate"), ("pt_tan", "pt_brown2")
_c = ("pt_white", None, "pt_ginger", "pt_ink")
_w = ("pt_white", None, "pt_white", "pt_white")
_h = ("pt_white", None, "pt_ink", "pt_white")
COATS = {
    # cats
    "ginger": coat(_g, belly="pt_cream", muzzle="pt_cream", sock="pt_cream", stripes=True, eye="pt_eye_amber"),
    "silver": coat(_s, belly="pt_white", muzzle="pt_white", stripes=True, eye="pt_eye_green"),
    "brown": coat(_b, belly="pt_cream2", muzzle="pt_cream", stripes=True, tip="pt_ink", eye="pt_eye_green"),
    "black": coat("pt_ink", pink=False, eye="pt_eye_amber", nose="pt_nose"),
    "tuxedo": coat("pt_ink", belly="pt_white", muzzle="pt_white", sock="pt_white", eye="pt_eye_green"),
    "calico": coat(_c, belly=_w, muzzle="pt_white", sock="pt_white", ear=("pt_ginger", None, "pt_ink", "pt_ginger"), tip="pt_ink", patches=3, eye="pt_eye_amber"),
    "points": coat("pt_cream", belly="pt_cream", face="pt_choc", muzzle="pt_brown2", ear="pt_brown2", sock="pt_brown2", tip="pt_brown2", eye="pt_eye_blue", nose="pt_nose"),
    "blue": coat("pt_slate2", eye="pt_eye_amber", nose="pt_nose"),
    "white": coat("pt_white", eye="pt_eye_blue"),
    # dogs
    "saddle": coat("pt_ink", "pt_tan2", "pt_tan", face="pt_tan2", muzzle="pt_ink", ear="pt_ink", sock="pt_tan", tip="pt_ink", eye="pt_eye_brown", nose="pt_nose"),
    "golden": coat("pt_gold", "pt_gold", "pt_cream2", muzzle="pt_gold", ear="pt_tan2", eye="pt_eye_brown", nose="pt_nose"),
    "red": coat("pt_red", "pt_red", "pt_cream2", muzzle="pt_cream2", sock="pt_cream", tip="pt_cream", eye="pt_eye_amber", nose="pt_nose"),
    "choc": coat("pt_choc", ear="pt_brown2", eye="pt_eye_brown", nose="pt_brown2"),
    "fawn": coat("pt_tan2", "pt_tan", "pt_tan", muzzle="pt_ink", ear="pt_ink", eye="pt_eye_brown", nose="pt_nose"),
    "wolf": coat("pt_slate", "pt_silver", "pt_white", face="pt_slate", muzzle="pt_white", ear="pt_slate", sock="pt_white", tip="pt_ink", eye="pt_eye_blue", nose="pt_nose"),
    "piebald": coat(_h, _h, "pt_white", face=("pt_white", None, "pt_ink", "pt_white"), muzzle="pt_white", ear="pt_ink", sock="pt_white", patches=1, eye="pt_eye_brown", nose="pt_nose"),
    "tanpatch": coat(("pt_white", None, "pt_tan2"), ("pt_white", None, "pt_tan2"), "pt_white", face="pt_tan2", muzzle="pt_white", ear="pt_brown2", sock="pt_white", tip="pt_white", patches=2, eye="pt_eye_brown", nose="pt_nose"),
    "brindle": coat(("pt_brown", "pt_ink"), belly="pt_white", muzzle="pt_ink", sock="pt_brown", stripes=True, eye="pt_eye_brown", nose="pt_nose"),
    "inkdog": coat("pt_ink", belly="pt_ink", eye="pt_eye_brown", nose="pt_nose"),
}
TONES = {"pt_ginger": "pt_ginger2", "pt_silver": "pt_silver2", "pt_tan": "pt_tan3", "pt_tan2": "pt_tan4", "pt_ink": "pt_ink2", "pt_white": "pt_white2", "pt_gold": "pt_gold3", "pt_gold3": "pt_tan3",
         "pt_cream": "pt_cream2", "pt_choc": "pt_choc3", "pt_slate2": "pt_slate", "pt_red": "pt_ginger3", "pt_brown": "pt_brown2"}


# ------------------------------------------------------------------ frames
class At:
    """A place and a way to face, so a head is drawn once for every pose."""
    def __init__(self, p, yaw=0.0, pitch=0.0, roll=0.0, k=1.0):
        cy, sy, cp, sp, cr, sr = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll)
        f = vec(cp * cy, cp * sy, sp)
        l0 = vec(-sy, cy, 0)
        u0 = np.cross(f, l0)
        self.p, self.f, self.l, self.t, self.k = vec(*p), f, l0 * cr + u0 * sr, u0 * cr - l0 * sr, k

    def __call__(self, x, y, z):
        return self.p + (self.f * x + self.l * y + self.t * z) * self.k


def eye(m, h, x, y, z, shut):
    """An eye on the side of the face: one block, in the face and not on it."""
    if shut:
        for k in (-1, 0, 1):
            m.ball(h(x + 0.05 - 0.28 * abs(k) * 0.4, y + 0.3 * k * (1 if y > 0 else -1), z - 0.12), 0.2 * h.k, "shut")
        return
    sd = 1 if y > 0 else -1
    m.skin(h(0, y * 0.35, z), h(x + 0.2, y + sd * 0.1, z), "eye")


# -------------------------------------------------------------------- cats
CATS = {
    "short": dict(fat=1.0, leg=1.0, face=1.0, ear=1.0, tail=0.62, fur=0.0),
    "long": dict(fat=1.17, leg=0.97, face=1.08, ear=0.95, tail=1.45, fur=0.3),
    "slim": dict(fat=0.80, leg=1.14, face=0.88, ear=1.38, tail=0.42, fur=0.0),
}


def cat_head(m, b, h, shut=False):
    f = b["face"]
    m.limb(h(-0.25, 0, 0.1), h(0.35, 0, 0.0), 1.72 * f, 1.6 * f, "face", (0.02, 0.12), 0.9)
    for sd in (-1, 1):
        m.limb(h(0.55, sd * 0.8 * f, -0.6), h(0.9, sd * 0.6 * f, -0.65), 0.95 * f, 0.8, "face", (0.1, 0.14), 0.7)
        m.limb(h(1.55, sd * 0.36, -0.62), h(1.95, sd * 0.33, -0.7), 0.62, 0.52, "muzzle", k=0.45)
        e = b["ear"]
        a, tip = h(-0.25, sd * 0.98 * f, 1.0), h(-0.35, sd * (1.35 + 0.2 * e) * f, 1.3 + 1.75 * e)
        m.limb(a, tip, 0.98 * (0.6 + 0.4 * e), 0.12, "ear", k=0.4, flat=(h.f, 1.9))
        m.ball(a + (tip - a) * 0.42 + h.f * 0.33 * h.k, 0.36, "ear_in")
        if b["fur"]:                                   # lynx tips
            m.limb(tip, h(-0.4, sd * 1.75, 1.9 + 1.95 * e), 0.2, 0.1, "ear", k=0.1)
        eye(m, h, 1.12, sd * 0.86 * f, 0.18, shut)
    m.limb(h(1.0, 0, 0.1), h(1.95, 0, -0.35), 0.62, 0.42, "face", (0.12, 0.16), 0.5)
    m.limb(h(1.5, 0, -1.05), h(1.7, 0, -1.1), 0.5, 0.4, "muzzle", k=0.4)
    m.ball(h(2.38, 0, -0.28), 0.27, "nose")


def cat(pose, build):
    b = CATS[build]
    m = Body(36, 18, 20)
    F, Lg, T = b["fat"], b["leg"], b["tail"]
    shut = pose in ("curl",)
    if pose in ("stand", "eat") or pose.startswith("walk"):
        ph = int(pose[4:]) * TAU / 4 if pose.startswith("walk") else None
        z = 7.1 * Lg
        hip, mid, sh = (-4.4, 0, z + 0.1), (-0.3, 0, z - 0.25), (3.7, 0, z)
        m.limb(hip, mid, 2.0 * F, 1.95 * F, "body", (0.85, 0.5), 1.4)
        m.limb(mid, sh, 1.95 * F, 1.95 * F, "body", (0.5, 0.2), 1.4)
        for sd in (-1, 1):
            for front in (True, False):
                a = 0.0 if ph is None else ph + (0.0 if (sd > 0) == front else math.pi)
                dx = (0.5 * sd if ph is None else math.sin(a) * 2.1)
                up = 0.0 if ph is None else max(0.0, math.cos(a)) * 1.1
                y = sd * (1.0 * F + 0.05)
                if front:
                    pts = [(3.5, y, z - 0.9), (2.9 + dx * 0.3, y * 1.05, z * 0.56), (3.4 + dx * 0.85, y, 1.5 + up), (3.8 + dx, y, 0.62 + up)]
                    m.chain(pts, (1.2 * F, 0.82, 0.56, 0.6), "leg", (1.0, 1.85), 0.7)
                    m.limb(pts[-1], (pts[-1][0] + 0.55, y, 0.55 + up), 0.62, 0.55, "sock", k=0.3)
                else:
                    pts = [(-4.2, y, z - 0.5), (-3.1 + dx * 0.4, y * 1.2, z * 0.58), (-5.2 + dx * 0.8, y * 1.1, z * 0.33 + up), (-4.7 + dx, y * 1.1, 0.7 + up)]
                    m.chain(pts, (1.7 * F, 1.12, 0.6, 0.52), "leg", (1.0, 1.85), 0.7)
                    m.limb(pts[-1], (pts[-1][0] + 0.8, y * 1.1, 0.55 + up), 0.6, 0.55, "sock", k=0.3)
        n0, hd = (3.9, 0, z + 0.5), (6.5, 0, z + 2.7)
        head = At(hd, 0.0, -0.05)
        if pose == "eat":                              # its nose in the bowl
            n0, hd = (4.3, 0, z - 0.6), (7.2, 0, 3.5)
            head = At(hd, 0.0, -0.7)
        tl = [(-6.0 - 2.2 * math.sin(q * 2.1), (0.4 if ph is None else 0.5 * math.sin(ph)) * q * q * 1.6, z + 0.8 + 8.2 * q ** 1.25) for q in np.linspace(0, 1, 8)]
        tl[-1] = (tl[-1][0] + 0.7, tl[-1][1], tl[-1][2])
    elif pose in ("sit", "wash"):
        m.limb((-2.3, 0, 2.5), (-0.7, 0, 4.9), 2.45 * F, 2.15 * F, "body", (0.85, 0.5), 1.4)
        m.limb((-0.7, 0, 4.9), (1.2, 0, 7.0 + Lg - 1), 2.1 * F, 1.7 * F, "body", (0.5, 0.2), 1.4)
        for sd in (-1, 1):
            m.limb((-1.9, sd * 1.5 * F, 2.1), (-0.3, sd * 1.85 * F, 1.7), 1.85 * F, 1.3, "flank", (1.0, 1.3), 0.7)
            m.limb((-0.3, sd * 1.9 * F, 0.6), (1.5, sd * 1.95 * F, 0.55), 0.62, 0.62, "sock", k=0.4)
            if pose == "wash" and sd > 0:              # a paw up to its cheek
                m.chain([(1.3, 0.95, 5.8), (2.9, 1.7, 5.2), (4.3, 1.5, 6.6), (4.9, 1.1, 7.6)], (1.1 * F, 0.8, 0.62, 0.66), "leg", (1.0, 1.85), 0.5)
                continue
            m.chain([(1.3, sd * 0.85, 5.6), (1.9, sd * 0.95, 3.4), (2.3, sd * 0.8, 1.3), (2.6, sd * 0.78, 0.62)], (1.1 * F, 0.78, 0.56, 0.58), "leg", (1.0, 1.85), 0.6)
            m.limb((2.6, sd * 0.78, 0.6), (3.15, sd * 0.78, 0.55), 0.62, 0.55, "sock", k=0.3)
        n0, hd = (1.3, 0, 7.3), (2.7, 0, 10.0 + (Lg - 1) * 5)
        head = At(hd, 0.0, -0.08)
        if pose == "wash":
            hd = (2.9, 0, 9.4 + (Lg - 1) * 5)
            head = At(hd, 0.5, -0.5, -0.3)
        tl = [(-4.2 + 7.0 * q, 1.6 + 2.2 * math.sin(q * 2.6), 0.7 + 0.2 * T) for q in np.linspace(0, 1, 8)]
    elif pose == "stretch":                            # chest to the floor, rump in the air
        z = 6.6 * Lg
        m.limb((-4.0, 0, z), (-0.6, 0, z - 1.5), 2.0 * F, 1.9 * F, "body", (0.85, 0.5), 1.4)
        m.limb((-0.6, 0, z - 1.5), (3.0, 0, 3.1), 1.9 * F, 1.85 * F, "body", (0.5, 0.2), 1.4)
        for sd in (-1, 1):
            y = sd * (1.0 * F + 0.05)
            m.chain([(-3.9, y, z - 0.5), (-3.0, y * 1.2, z * 0.56), (-4.9, y * 1.1, z * 0.32), (-4.4, y * 1.1, 0.7)], (1.7 * F, 1.12, 0.6, 0.52), "leg", (1.0, 1.85), 0.7)
            m.limb((-4.4, y * 1.1, 0.6), (-3.6, y * 1.1, 0.55), 0.6, 0.55, "sock", k=0.3)
            m.chain([(3.0, y, 2.4), (5.0, y * 1.1, 1.0), (7.4, y * 1.1, 0.62)], (1.15 * F, 0.72, 0.6), "leg", (1.0, 1.75), 0.6)
            m.limb((7.4, y * 1.1, 0.6), (8.1, y * 1.1, 0.55), 0.64, 0.58, "sock", k=0.3)
        n0, hd = (3.4, 0, 3.6), (5.7, 0, 5.4)
        head = At(hd, 0.0, 0.1)
        tl = [(-5.4 - 2.4 * math.sin(q * 2.0), 0.5 * q, z + 0.6 + 7.0 * q) for q in np.linspace(0, 1, 8)]
    elif pose == "loaf":
        m.limb((-3.5, 0, 2.5), (0, 0, 2.7), 2.45 * F, 2.5 * F, "body", (0.85, 0.5), 1.4)
        m.limb((0, 0, 2.7), (2.9, 0, 2.7), 2.4 * F, 2.05 * F, "body", (0.5, 0.2), 1.4)
        for sd in (-1, 1):
            m.limb((-3.0, sd * 1.6 * F, 1.7), (-1.2, sd * 1.9 * F, 1.5), 1.6, 1.3, "flank", (1.0, 1.3), 0.7)
            m.limb((2.6, sd * 1.1, 1.0), (4.3, sd * 0.75, 0.75), 0.95, 0.75, "sock", k=0.5)
        n0, hd = (3.1, 0, 3.4), (4.9, 0, 5.5)
        head = At(hd, 0.0, -0.05)
        tl = [(-5.0 + 7.0 * q, 1.5 + 1.8 * math.sin(q * 2.4) * F, 0.7 + 0.2 * T) for q in np.linspace(0, 1, 8)]
    else:                                              # curl: asleep, nose on its tail
        ring = [(3.3 * math.cos(a), 2.7 * math.sin(a), 2.0) for a in np.linspace(1.15, 5.1, 9)]
        m.chain(ring, [1.7, 1.9, 2.0, 2.05, 2.1, 2.2, 2.2, 2.0, 1.7] if F < 1.1 else [2.0, 2.2, 2.3, 2.3, 2.4, 2.4, 2.4, 2.2, 1.9], "body", (0.2, 0.85), 1.2)
        m.limb((0, 0, 1.0), (0.6, 0, 1.0), 2.2, 2.2, "belly", k=1.0)
        m.chain([(1.5, -1.8, 1.3), (3.2, -0.6, 0.8), (3.4, 0.9, 0.7)], (1.2, 0.7, 0.6), "leg", (1.0, 1.85), 0.5)
        n0, hd = (1.6, 2.6, 2.4), (3.4, 1.7, 2.6)
        head = At(hd, -1.15, -0.18, 0.28)
        tl = [(4.3 * math.cos(a), 3.9 * math.sin(a), 0.75 + 0.25 * T) for a in np.linspace(-1.2, 0.35, 8)]
    m.limb(n0, hd, 1.55 * F, 1.25, "body", (0.2, 0.05), 1.1, up=(-0.6, 0, 1) if pose != "curl" else (0, 0, 1))
    if b["fur"]:                                       # the ruff, and skirts
        nn = vec(*n0) * 0.55 + vec(*hd) * 0.45
        m.limb(nn, nn + unit(vec(hd[0] - n0[0], hd[1] - n0[1], 0) + 1e-6) * 0.9 - vec(0, 0, 1.3), 1.95, 1.35, "belly" if pose != "curl" else "body", (0.2, 0.1), 0.8)
    r = [T * q for q in ((0.9, 1.0, 1.0, 1.0, 1.0, 0.95, 0.9, 0.7) if not b["fur"] else (0.55, 0.8, 0.95, 1.05, 1.05, 1.0, 0.85, 0.35))]
    m.chain(tl, r, "tail", (0.0, 1.0), 0.45)
    cat_head(m, b, head, shut)
    m.neck = (n0, hd, 0.52 if not b["fur"] else 0.6, 1.0, 2.7 * max(F, 1.0))
    return m.paint("cat", b["fur"])


# -------------------------------------------------------------------- dogs
# L half length, leg, chest and waist radius, r leg thickness, neck, head size, muzzle length, ear, tail, fur
DOGS = {
    "shep": dict(L=5.9, leg=7.0, chest=2.55, waist=1.95, r=0.78, neck=(2.9, 3.0), head=1.85, muz=2.7, thick=0.62, ear="up", tail="low", T=1.0, fur=0.25),
    "retr": dict(L=5.8, leg=6.5, chest=2.7, waist=2.25, r=0.86, neck=(2.7, 2.7), head=2.1, muz=1.95, thick=0.95, ear="drop", tail="flag", T=1.25, fur=0.32),
    "terr": dict(L=3.9, leg=4.1, chest=2.05, waist=1.7, r=0.64, neck=(1.7, 2.3), head=1.65, muz=1.9, thick=0.62, ear="fold", tail="short", T=0.55, fur=0.0),
    "husk": dict(L=5.4, leg=6.4, chest=2.6, waist=2.2, r=0.82, neck=(2.4, 2.9), head=1.95, muz=2.05, thick=0.68, ear="up", tail="curl", T=1.35, fur=0.32),
    "hound": dict(L=6.2, leg=8.2, chest=2.35, waist=1.35, r=0.6, neck=(2.7, 3.7), head=1.4, muz=2.7, thick=0.5, ear="back", tail="low", T=0.45, fur=0.0),
    "mast": dict(L=6.3, leg=6.8, chest=3.3, waist=2.6, r=1.08, neck=(2.6, 2.4), head=2.5, muz=1.8, thick=1.05, ear="drop", tail="low", T=0.75, fur=0.0),
}


def dog_head(m, d, h, shut=False):
    r, z, q = d["head"], d["muz"], d["thick"]
    m.limb(h(-0.3 * r, 0, 0.1), h(0.25 * r, 0, 0.0), r * 0.95, r * 0.85, "face", (0.02, 0.1), 0.9)
    for sd in (-1, 1):
        m.limb(h(0.25 * r, sd * 0.42 * r, -0.42 * r), h(0.9 * r, sd * 0.25 * r, -0.45 * r), r * 0.5, r * 0.38, "face", (0.1, 0.13), 0.6)
        x, y, t = -0.3 * r, sd * r * 0.62, r * 0.55
        if d["ear"] == "up":
            m.limb(h(x, y, t), h(x - 0.05, y + sd * 0.55, t + 2.5), 0.95, 0.16, "ear", k=0.4, flat=(h.f, 1.8))
            m.ball(h(x + 0.33, y + sd * 0.25, t + 1.12), 0.2, "ear_in")
        elif d["ear"] == "fold":
            m.limb(h(x, y, t), h(x, y + sd * 0.4, t + 1.15), 0.8, 0.62, "ear", k=0.4, flat=(h.f, 1.6))
            m.limb(h(x, y + sd * 0.4, t + 1.2), h(x + 1.25, y + sd * 0.7, t + 0.55), 0.6, 0.25, "ear", k=0.25)
        elif d["ear"] == "back":
            m.limb(h(x - 0.1, y, t), h(x - 1.6, y + sd * 0.45, t + 0.35), 0.5, 0.2, "ear", k=0.3)
        else:
            m.limb(h(x + 0.1, y * 1.0, t - 0.25), h(x + 0.25, y + sd * 0.95, t - 0.9), 0.6, 0.85, "ear", k=0.3)
            m.limb(h(x + 0.25, y + sd * 0.95, t - 0.9), h(x + 0.55, y + sd * 1.0, t - 0.5 - 1.05 * r), 0.95, 0.6, "ear", k=0.2, flat=(h.l, 1.7))
        eye(m, h, 0.72 * r, sd * 0.47 * r, 0.24 * r, shut)
    a, b = h(0.75 * r, 0, -0.22 * r), h(0.75 * r + z, 0, -0.34 * r)
    m.limb(a, b, r * 0.5, q * 0.95, "muzzle", (0.1, 0.0), 0.7)
    m.limb(h(0.7 * r, 0, -0.6 * r), h(0.6 * r + z * 0.9, 0, -0.34 * r - q * 0.75), r * 0.32, q * 0.6, "muzzle", k=0.4)
    m.ball(h(0.75 * r + z + q * 0.75, 0, -0.34 * r + q * 0.5), (0.2 + 0.42 * q) * 0.8, "nose")


def dog(pose, build):
    d = DOGS[build]
    L, G, C, W, r, T = d["L"], d["leg"], d["chest"], d["waist"], d["r"], d["T"]
    m = Body(int(L * 2 + 24), 20, int(G + C * 2 + 14))
    side = C * 0.52
    shut = pose == "curl"
    if pose in ("stand", "nose") or pose.startswith("walk"):
        ph = int(pose[4:]) * TAU / 4 if pose.startswith("walk") else None
        z = G + C * 0.45
        m.limb((-L * 0.78, 0, z + 0.35), (-L * 0.1, 0, z + 0.3), W, W * 0.97, "body", (0.85, 0.5), 1.6)
        m.limb((-L * 0.1, 0, z + 0.25), (L * 0.5, 0, z - 0.1), W * 1.03, C, "body", (0.5, 0.2), 1.6)
        m.limb((L * 0.45, 0, z - 0.5), (L * 0.72, 0, z + 0.2), C * 0.88, C * 0.75, "body", (0.3, 0.2), 1.2)
        for sd in (-1, 1):
            for front in (True, False):
                a = 0.0 if ph is None else ph + (0.0 if (sd > 0) == front else math.pi)
                dx = 0.35 * sd if ph is None else math.sin(a) * G * 0.4
                up = 0.0 if ph is None else max(0.0, math.cos(a)) * G * 0.18
                y = sd * side
                if front:
                    pts = [(L * 0.62, y, G + 0.4), (L * 0.5 + dx * 0.3, y * 1.05, G * 0.62), (L * 0.6 + dx * 0.85, y, G * 0.24 + up), (L * 0.63 + dx, y, 0.75 + up)]
                    m.chain(pts, (r * 1.9, r * 1.25, r * 0.85, r * 0.85), "leg", (1.0, 1.85), 0.7)
                else:
                    pts = [(-L * 0.76, y, G + 0.6), (-L * 0.58 + dx * 0.4, y * 1.15, G * 0.66), (-L * 1.0 + dx * 0.8, y * 1.1, G * 0.36 + up), (-L * 0.92 + dx, y * 1.1, 0.8 + up)]
                    m.chain(pts, (r * 2.4, r * 1.6, r * 0.85, r * 0.8), "leg", (1.0, 1.85), 0.8)
                e = pts[-1]
                m.limb((e[0], e[1], e[2] - 0.1), (e[0] + r * 1.0, e[1], 0.65 + up), r * 0.95, r * 0.85, "sock", k=0.3)
        n0 = (L * 0.72, 0, z + C * 0.3)
        hd = (n0[0] + d["neck"][0], 0, n0[2] + d["neck"][1])
        head = At(hd, 0.0, -0.1)
        if pose == "nose":                             # a smell worth stopping for
            n0 = (L * 0.8, 0, z - C * 0.1)
            hd = (n0[0] + d["neck"][0] * 0.95, 0, max(d["head"] + 1.6, n0[2] - 1.25 * float(np.hypot(*d["neck"]))))
            head = At(hd, 0.0, -0.75)
        s0 = (-L * 0.78 - W * 0.75, 0, z + W * 0.45)
        w = 0.0 if ph is None else math.sin(ph) * 0.7
        q = np.linspace(0, 1, 8)
        tl = {"low": [(s0[0] - 2.4 * t - 1.5 * t * t, w * t, s0[2] - 5.4 * t + 2.6 * t ** 3) for t in q],
              "flag": [(s0[0] - 5.6 * t, w * t, s0[2] - 0.8 * t + 1.9 * t * t) for t in q],
              "short": [(s0[0] - 1.0 * t, w * t, s0[2] + 2.9 * t) for t in q],
              "curl": [(s0[0] - 0.9 + 2.3 * math.cos(2.9 - 3.9 * t) + 2.2, 0.25 + 0.6 * t, s0[2] + 1.7 + 2.0 * math.sin(3.6 - 4.1 * t) + 0.9) for t in q]}[d["tail"]]
        tl[0] = (s0[0] + 0.5, 0, s0[2] - 0.1)
    elif pose == "sit":
        top = (L * 0.4, 0, G + C * 0.6)
        m.limb((-L * 0.6, 0, W * 1.05), (-L * 0.15, 0, G * 0.68), W * 1.15, W * 1.08, "body", (0.85, 0.5), 1.6)
        m.limb((-L * 0.15, 0, G * 0.68), top, W * 1.08, C * 0.92, "body", (0.5, 0.2), 1.6)
        for sd in (-1, 1):
            m.limb((-L * 0.5, sd * side * 1.2, C * 0.85), (-L * 0.05, sd * side * 1.5, C * 0.8), C * 0.78, r * 1.5, "flank", (1.0, 1.3), 0.8)
            m.limb((-L * 0.12, sd * side * 1.55, r * 0.85), (L * 0.24, sd * side * 1.55, r * 0.8), r * 0.9, r * 0.9, "sock", k=0.4)
            m.chain([(L * 0.5, sd * side * 0.85, G * 0.95), (L * 0.52, sd * side * 0.9, G * 0.6), (L * 0.64, sd * side * 0.85, G * 0.24), (L * 0.66, sd * side * 0.85, 0.8)], (r * 1.8, r * 1.25, r * 0.9, r * 0.85), "leg", (1.0, 1.85), 0.7)
            m.limb((L * 0.66, sd * side * 0.85, 0.7), (L * 0.66 + r, sd * side * 0.85, 0.65), r * 0.95, r * 0.85, "sock", k=0.3)
        n0 = top
        hd = (top[0] + d["neck"][0] * 0.72, 0, top[2] + d["neck"][1] * 1.12)
        head = At(hd, 0.0, -0.06)
        n = 5.2 if d["tail"] != "short" else 1.8
        tl = [(-L * 0.75 - n * t, 1.9 * t * t, 1.1 + 0.2 * T) for t in np.linspace(0, 1, 8)]
    elif pose == "lie":
        z = C * 0.9
        m.limb((-L * 0.75, 0, z), (0, 0, z), W * 1.05, W, "body", (0.85, 0.5), 1.6)
        m.limb((0, 0, z), (L * 0.6, 0, z * 1.12), W * 1.03, C * 0.96, "body", (0.5, 0.2), 1.6)
        for sd in (-1, 1):
            m.limb((-L * 0.68, sd * side * 1.3, C * 0.75), (-L * 0.15, sd * side * 1.75, C * 0.62), C * 0.72, r * 1.35, "flank", (1.0, 1.3), 0.8)
            m.limb((-L * 0.35, sd * side * 1.95, r * 0.8), (L * 0.05, sd * side * 1.95, r * 0.8), r * 0.85, r * 0.9, "sock", k=0.4)
            m.chain([(L * 0.6, sd * side * 0.95, z * 0.85), (L * 0.75, sd * side * 1.1, r * 1.1), (L * 1.45, sd * side, r)], (r * 1.7, r * 1.15, r * 0.95), "leg", (1.0, 1.75), 0.6)
            m.limb((L * 1.45, sd * side, r * 0.85), (L * 1.45 + r, sd * side, r * 0.8), r * 0.95, r * 0.85, "sock", k=0.3)
        n0 = (L * 0.7, 0, z * 1.35)
        hd = (n0[0] + d["neck"][0] * 0.85, 0, n0[2] + d["neck"][1])
        head = At(hd, 0.25, -0.08)
        n = 5.2 if d["tail"] != "short" else 1.8
        tl = [(-L * 0.95 - n * t, 1.7 * t * t, 1.1 + 0.2 * T) for t in np.linspace(0, 1, 8)]
    else:
        R = L * 0.82
        ring = [(R * math.cos(a), R * 0.8 * math.sin(a), W * 0.95) for a in np.linspace(1.2, 5.0, 9)]
        m.chain(ring, [C * 0.85, C * 0.92, C * 0.92, C * 0.88, W * 0.98, W, W * 1.08, W * 1.08, W * 0.9], "body", (0.2, 0.85), 1.4)
        m.limb((0, 0, 0.9), (0.8, 0, 0.9), W * 0.95, W * 0.95, "belly", k=1.0)
        m.chain([(R * 0.3, -R * 0.55, 1.4), (R * 0.85, -R * 0.2, 0.95), (R * 0.75, R * 0.35, 0.85)], (r * 1.8, r * 1.1, r * 0.9), "leg", (1.0, 1.85), 0.5)
        m.chain([(R * 0.2, R * 0.6, 1.4), (-R * 0.1, R * 0.05, 1.7), (R * 0.45, -R * 0.1, 1.4)], (r * 1.6, r * 1.1, r * 0.9), "leg", (1.0, 1.85), 0.5)
        n0, hd = (R * 0.45, R * 0.85, W * 1.1), (R * 1.0, R * 0.62, W * 0.95)
        head = At(hd, -1.45, -0.12, 0.15)
        tl = [((R + W * 0.8) * math.cos(a), (R * 0.8 + W * 0.9) * math.sin(a), 0.8 + 0.25 * T) for a in np.linspace(-1.15, -0.05 if d["tail"] != "short" else -0.8, 8)]
    m.limb(n0, hd, C * 0.72, d["head"] * 0.72, "body", (0.2, 0.05), 1.3, up=(-0.7, 0, 1) if pose != "curl" else (0, 0, 1))
    if d["fur"] > 0.3 and pose != "curl":              # a full chest
        nn = vec(*n0) * 0.6 + vec(*hd) * 0.4
        m.limb(nn, nn + vec(0.5, 0, -2.6), C * 0.72, C * 0.6, "belly", (0.2, 0.1), 1.0)
    prof = {"low": (0.8, 0.95, 1.05, 1.1, 1.05, 0.95, 0.75, 0.4), "flag": (0.6, 0.75, 0.95, 1.1, 1.1, 1.0, 0.8, 0.3), "short": (1, 1, 1, 1, 0.95, 0.9, 0.85, 0.7), "curl": (0.7, 0.9, 1.0, 1.05, 1.05, 1.0, 0.85, 0.5)}[d["tail"]]
    m.chain(tl, [T * p for p in prof], "tail", (0.0, 1.0), 0.5)
    dog_head(m, d, head, shut)
    m.neck = (n0, hd, 0.5, 1.15 if build != "terr" else 0.95, C * 1.35)
    return m.paint("dog", d["fur"])


# ----------------------------------------------------------------- collars
COLLARS = {                                            # what is on it, in what
    "band": "brass", "bell": "gold", "studs": "steel2", "lit": "helix_cyan", "kerchief": "fabric_oat"}
COLLAR_COLOURS = {"red": "war_red", "teal": "teal2", "navy": "corv_navy", "black": "umbra_black", "rust": "fabric_rust", "green": "atlas_green", "violet": "umbra_violet", "cream": "ivory2"}
MAIN, METAL = 250, 251                                 # a collar's own colour, and what is on it


def band(m, style):
    """The cells of what goes round its neck: [[x, y, z, which]]."""
    a, b, at, wide, reach = m.neck
    a, b = vec(*a), vec(*b)
    n = unit(b - a)
    q = a + (b - a) * at
    X, Y, Z = m.P
    main, metal = MAIN, METAL
    was = m.g.copy()
    s = (X - q[0]) * n[0] + (Y - q[1]) * n[1] + (Z - q[2]) * n[2]
    far = np.sqrt(np.maximum((X - q[0]) ** 2 + (Y - q[1]) ** 2 + (Z - q[2]) ** 2 - s * s, 0))
    down = unit(vec(0, 0, -1) + n * n[2]) if abs(n[2]) < 0.95 else unit(vec(1, 0, 0) - n * n[0])
    if down[0] < -0.2:
        down = -down
    front = ((X - q[0]) * down[0] + (Y - q[1]) * down[1] + (Z - q[2]) * down[2]) / np.maximum(far, 0.01)

    near = (far < reach) & (m.near < 1.4)
    shell = near & (m.d < 0.36) & ((m.zone < 3) | (m.zone == 3) & (m.d < 0.2))
    w = 0.42 * wide
    if style.startswith("kerchief"):
        tri = shell & (front > 0.35) & (s < w) & (s > -w - 3.4 * wide * np.clip((front - 0.35) / 0.65, 0, 1) ** 1.5)
        m.g[tri] = main
        m.g[tri & (s < -w - 2.9 * wide * np.clip((front - 0.35) / 0.65, 0, 1) ** 1.5)] = metal
        m.g[tri & (np.mod(np.floor(s * 1.2) + np.floor(np.arctan2(Y - q[1], 1.0) * 5), 4) == 0) & (np.mod(np.floor(s * 2.4), 2) == 0)] = metal
    ring = shell & (np.abs(s) < w)
    m.g[ring] = main
    if style == "studs":
        ang = np.arctan2(Y - q[1], front * far)
        m.g[ring & (np.abs(s) < 0.2 * wide) & (np.mod(ang * 14 / TAU, 1.0) < 0.42)] = metal
    if style == "lit":
        m.g[ring & (np.abs(s) < 0.2 * wide)] = metal
    if not style.startswith("kerchief"):           # what hangs from it
        on_ = ring & (front > 0.9)
        if on_.any():
            k = np.argwhere(on_)[np.argmax(far[on_])]
            p = vec(*(axis[tuple(k)] for axis in m.P)) + down * 0.35 - n * 0.45
            m.fill((X - p[0]) ** 2 + (Y - p[1]) ** 2 + (Z - p[2]) ** 2 <= ((0.8 if style == "bell" else 0.55) * wide) ** 2, metal)
    cells = np.argwhere((m.g != was) & (m.g >= MAIN))
    out = [[*map(int, k), int(m.g[tuple(k)])] for k in cells]
    m.g[:] = was
    return out


# -------------------------------------------------------------------- beds
def bed(kind, big):
    """Somewhere of its own to sleep. `lie` says how high the animal lies."""
    R = 9.2 if big else 6.6                            # outside
    m = V.Model(26, 26, 24 if kind == "tree" else 12)
    X, Y, Z = m._grid()
    far = np.hypot(X, Y)
    ang = np.arctan2(Y, X)
    lie = 1.5
    if kind == "nest":                                 # a plush ring, stitched into puffs
        puff = 0.35 * np.abs(np.sin(ang * 6))
        ring = np.hypot(far - (R - 1.9), (Z - 1.7) * 1.0) < 1.95 - 0.35 + puff
        m.fill((far < R - 1.5) & (Z < 1.5), "fabric_oat")
        m.fill(ring, "fabric_sage")
        m.fill(ring & (puff < 0.07), "olive")
        m.fill((far < R - 2.4) & (Z >= 1.0) & (Z < 1.5) & (noise3(m.g.shape, 3, 4) > 0.55), "ivory")
    elif kind == "basket":                             # woven, low at the front, a cushion in it
        rim = 3.9 - 1.7 * np.clip((-Y / R - 0.45) / 0.35, 0, 1)
        wall = (far < R) & (far > R - 1.0) & (Z < rim)
        weave = (np.floor(ang * 30 / TAU * 1.0) + np.floor(Z)) % 2 == 0
        m.fill((far < R) & (Z < 0.8), "bark2")
        m.fill(wall, "wood_warm")
        m.fill(wall & weave, "wood_warm2")
        lip = (np.abs(far - (R - 0.5)) < 0.8) & (Z > rim - 0.5) & (Z < rim + 0.6)
        m.fill(lip, "wood_warm")
        m.fill(lip & (np.floor(ang * 44 / TAU) % 2 == 0), "ochre2")
        m.fill((far < R - 1.0) & (Z < 1.7 - 0.5 * (far / R) ** 6), "fabric_sage")
        m.fill((far < R - 1.0) & (Z < 1.8) & (np.mod(X + Y, 4.0) < 0.6), "fabric_oat")
        m.soft = False
        lie = 1.6
    elif kind == "crate":                              # an old cargo crate with a side cut down
        w, d = R + 0.4, R - 0.9
        m.box(-w, -d, 0, w, d, 1.0, "deck2")
        for a, b, h_ in (((-w, d - 1), (w, d), 5.6), ((-w, -d), (-w + 1, d), 5.6), ((w - 1, -d), (w, d), 5.6), ((-w, -d), (w, -d + 1), 2.4)):
            m.box(a[0], a[1], 0, b[0], b[1], h_, "ochre")
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * (w - 0.7), sy * (d - 0.7)
                m.box(x - 0.95, y - 0.95, 0, x + 0.95, y + 0.95, 6.1, "gunmetal")
        m.fill((Y > d - 1.01) & (Y < d) & (np.abs(X) < w) & (Z > 5.0) & (Z < 5.7), "gunmetal")
        m.fill((np.abs(X) > w - 1.01) & (np.abs(X) < w) & (np.abs(Y) < d) & (Z > 5.0) & (Z < 5.7), "gunmetal")
        n = noise3(m.g.shape, 4, 9)
        m.fill((m.g == V.M["ochre"]) & (n > 0.72), "rusty")
        m.fill((Y < -d + 0.51) & (Y > -d) & (np.abs(X) < 2.6) & (np.mod(X + Z, 1.6) < 0.8) & (Z > 0.6) & (Z < 1.9), "hazard_k")
        soft = (np.abs(X) < w - 1) & (np.abs(Y) < d - 1) & (Z < 1.6 + 0.9 * n)
        m.fill(soft, "fabric_sage")
        m.fill(soft & (np.mod(X, 3.5) < 0.7), "fabric_oat")
        m.fill((np.abs(X - 1.2) < 3.2) & (Y < -d + 1.0) & (Y > -d - 0.5) & (Z > 0.9) & (Z < 3.0), "fabric_sage")      # a corner hung over the side
        m.fill((np.abs(X - 1.2) < 3.2) & (Y < -d + 1.0) & (Y > -d - 0.5) & (Z > 0.9) & (Z < 1.5), "fabric_oat")
        lie = 1.9
    elif kind == "cot":                                # canvas slung in a steel frame
        w, d, z = R + 0.6, R - 1.4, 3.2
        for sx in (-1, 1):
            for sy in (-1, 1):
                m.bar((sx * w, sy * d, 0), (sx * w, sy * d, z + 0.6), 0.6, "steel2")
                m.dot(sx * w, sy * d, 0.4, "dark", 0.75)
        sag = 0.9 * (1 - (X / w) ** 2) * (1 - (Y / d) ** 2)
        cloth = (np.abs(X) < w) & (np.abs(Y) < d) & (Z > z - 0.5 - sag) & (Z < z + 0.1 - sag)
        m.fill(cloth, "fabric_sage")
        m.fill(cloth & (np.abs(np.abs(X) - w + 1.6) < 0.4), "ochre2")
        for sy in (-1, 1):
            m.bar((-w, sy * d, z), (w, sy * d, z), 0.5, "steel2")
        for sx in (-1, 1):
            m.bar((sx * w, -d, z), (sx * w, d, z), 0.5, "steel2")
        m.soft = False
        lie = 2.5
    else:                                              # a climbing post: rope, a box to hide in, a shelf on top
        m.box(-6.5, -5, 0, 6.5, 5, 1.0, "wood_warm2")
        m.block(-5.6, -4.2, 1.0, 1.6, 4.4, 7.0, "fabric_oat2", r=1.0, top="fabric_oat")
        hole = np.hypot(X + 2.0, Z - 3.6)
        m.fill((hole < 2.9) & (Y < 1.0) & (Y > -4.0), "dark")
        m.fill((hole < 2.9) & (Y <= -3.7) & (Y > -4.21), "wood_warm2")
        m.fill((hole < 2.3) & (Y < 0.0) & (Y > -5), 0)
        for x, y, z0, z1 in ((4.2, 2.2, 1.0, 16.5), (4.2, -2.4, 1.0, 11.0)):
            post = (np.hypot(X - x, Y - y) < 1.2) & (Z > z0) & (Z < z1)
            m.fill(post, "ochre")
            m.fill(post & (np.mod(Z, 1.0) < 0.5), "ochre2")
        m.block(-0.5, -5.2, 11.0, 7.5, 0.4, 12.0, "wood_warm2", r=1.2, top="fabric_oat")
        top = np.hypot(X - 1.4, Y - 2.0)
        m.fill((top < 6.2) & (Z > 16.5) & (Z < 17.4), "wood_warm2")
        m.fill((np.hypot(top - 5.2, Z - 18.0) < 1.15), "fabric_sage")
        m.fill((top < 5.0) & (Z > 17.3) & (Z < 18.0), "fabric_oat")
        m.bar((-3.4, -0.4, 16.5), (-3.4, -0.4, 13.4), 0.25, "fabric_oat")
        m.dot(-3.4, -0.4, 12.8, "war_red", 0.95)
        lie = 18.0
    m.extra["lie"] = lie
    m.extra["true_shade"] = True
    return m


def bowl(full):
    """What they eat out of, in the colour of their bed."""
    m = V.Model(8, 8, 5)
    X, Y, Z = m._grid()
    far = np.hypot(X, Y)
    wide = 2.7 + 0.35 * (Z < 0.6) - 0.12 * Z
    m.fill((far < wide) & (Z < 1.9), "fabric_sage")
    m.fill((far < wide) & (Z < 0.5), "olive")
    m.fill((far < 1.8) & (Z > 0.9), 0)
    m.fill((far < 2.0) & (far > 1.7) & (Z > 1.3) & (Z < 1.9), "steel2")
    m.fill((far < 1.8) & (Z > 0.4) & (Z < 1.0), "steel2")
    if full:
        n = noise3(m.g.shape, 2, 3)
        heap = (far < 1.8) & (Z > 0.9) & (Z < 2.1 - 0.25 * far)
        m.fill(heap, "bark2")
        m.fill(heap & (n > 0.55), "ochre2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def ball():
    """A rubber ball, its seam worn pale."""
    m = V.Model(5, 5, 5)
    X, Y, Z = m._grid()
    r = np.sqrt(X * X + Y * Y + (Z - 1.5) ** 2)
    m.fill(r < 1.55, "war_red")
    m.fill((r < 1.55) & (np.abs(X + Z - 1.5) < 0.4), "ivory2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


BEDS = {"nest": "ab", "basket": "ab", "crate": "ab", "cot": "ab", "tree": "a"}      # a small, b large
CLOTH = ("fabric_sage", "olive")                       # what a bed's colour takes the place of
BED_COLOURS = {"sage": CLOTH, "rust": ("fabric_rust", "rusty"), "blue": ("blue2", "corv_navy"), "olive": ("olive", "olive2"), "oat": ("fabric_oat2", "ochre2"),
               "red": ("war_red2", "umbra_black"), "violet": ("oru_plum2", "oru_plum3"), "black": ("smoke", "smoke_dark")}


# ------------------------------------------------------------------ export
def block(build):
    """Sets the cells to the size a suit's are once the game draws the animal
    at its scale (onfoot/pets.gd KINDS)."""
    global S
    S = 0.62 if build in CATS else 0.72 if build == "terr" else 0.78


# the endings pets.gd knows them by
WALKS = {"": "stand", "_w0": "walk0", "_w1": "walk1", "_w2": "walk2", "_w3": "walk3"}
CAT_POSES = {**WALKS, "_e": "eat", "_s": "sit", "_g": "wash", "_l": "loaf", "_z": "curl", "_t": "stretch"}
DOG_POSES = {**WALKS, "_s": "sit", "_l": "lie", "_z": "curl", "_e": "nose"}


def dead(m, left):
    """The same animal dead, collar and all: rolled onto its side as fauna.py
    lying() has it (left: the other one, for a head to the west)."""
    worn = {k: np.array(band(m, k)) for k in COLLARS}
    k = np.concatenate([np.argwhere(m.g > 0)] + [q[:, :3] for q in worn.values()])
    lo, hi = k.min(0), k.max(0) + 1
    size = (hi - lo)[[0, 2, 1]]
    out = V.Model(*(int(n + 6) // 2 for n in size))
    off = np.array([(out.g.shape[0] - size[0]) // 2, (out.g.shape[1] - size[1]) // 2, 0])

    def laid(q):
        q = (q - lo)[:, [0, 2, 1]]
        if not left:
            q[:, 1] = size[1] - 1 - q[:, 1]
        return q + off
    at = np.argwhere(m.g > 0)
    out.g[tuple(laid(at).T)] = m.g[tuple(at.T)]
    out.g[out.g == SPECIAL["eye"]] = SPECIAL["shut"]
    out.extra, out.book = m.extra, m.book
    return out, {n: np.column_stack([laid(q[:, :3]), q[:, 3]]).tolist() for n, q in worn.items()}


def snug(m, worn=None):
    """The model in the smallest box round its middle, with its collars' cells
    written small: x, y, z and which of the two, a byte each."""
    worn = worn or {k: band(m, k) for k in COLLARS}
    k = np.concatenate([np.argwhere(m.g > 0)] + [np.array(q)[:, :3] for q in worn.values()])
    c = np.array(m.g.shape[:2]) // 2
    hx, hy = (int(max(c[i] - k[:, i].min(), k[:, i].max() + 1 - c[i])) for i in (0, 1))
    assert k[:, :2].min() > 0, "it stands out of its box"
    x, y = c[0] - hx, c[1] - hy
    out = V.Model(hx, hy, (int(k[:, 2].max()) + 3) // 2)
    body = m.g[x:x + 2 * hx, y:y + 2 * hy, :out.g.shape[2]]
    out.g[:, :, :body.shape[2]] = body
    out.soft = False
    out.extra = {**m.extra, "coded": True, "collars": {n: base64.b64encode(bytes(b for q in l for b in (q[0] - x, q[1] - y, q[2], q[3] - MAIN))).decode() for n, l in worn.items()}}
    out.book = m.book
    return out


def tables():
    """pet_coats.json: a colour for each code, coat by coat; collars and beds."""
    rows = {"coats": {k: base64.b64encode(bytes(lut(c))).decode() for k, c in COATS.items()},
            "collars": {k: V.M[m] for k, m in COLLARS.items()},
            "collar_colours": {k: V.M[m] for k, m in COLLAR_COLOURS.items()},
            "cloth": [V.M[k] for k in CLOTH], "bed_colours": {k: [V.M[m] for m in q] for k, q in BED_COLOURS.items()}}
    with open(os.path.join(V.OUT, "pet_coats.json"), "w") as f:
        json.dump(rows, f, indent=1)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    tables()
    for make, builds, poses in ((cat, CATS, CAT_POSES), (dog, DOGS, DOG_POSES)):
        for b in builds:
            if args and b not in args:
                continue
            block(b)
            for end, pose in poses.items():
                snug(make(pose, b)).export("vx_own_" + b + end, **kw)
            for end in ("_d", "_d2"):
                snug(*dead(make("stand", b), end == "_d2")).export("vx_own_" + b + end, **kw)
            print(b)
    if not args or "bed" in args:
        for kind, sizes in BEDS.items():
            for q in sizes:
                bed(kind, q == "b").export("vx_own_bed_%s_%s" % (kind, q), **kw)
        for q in (0, 1):
            bowl(q).export("vx_own_bowl_%d" % q, **kw)
        ball().export("vx_own_ball", **kw)


if __name__ == "__main__":
    main()
