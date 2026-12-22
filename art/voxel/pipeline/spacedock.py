"""Great exchange stations as seen from space (voxel), one kit of pieces per
station style, so the outside matches the halls inside (faction_style.gd
STATIONS). Run from the repo root:

    python3 art/voxel/pipeline/spacedock.py [style ...] [piece ...]

Styles: colony, concord, clans, swarm, free_port. Pieces, drawn by
godot/src/stations/exchange_dock.gd as vx_xs_<style>_<piece>:

    ring_a, ring_b, ring_c   ring segments (homes, industry, gardens), cut as
                             wedges so 28 of them close with no gaps
    spoke                    one of four lengths of a transit spoke
    core                     the round plaza at the centre
    halo                     a ring that turns at the tower's foot
    tower                    what stands on the plaza (drawn TOWER_Z up)
    hangar_m, hangar_xl      docks; ships park on their open decks
    gantry_m, gantry_xl      cranes over those decks, drawn above the ships
    gate                     a sliding leaf of the blast gate at a dock's mouth
    pads, arm                small craft pads; the class X mooring arm

A voxel is WU world units. Each manifest's "fine" undoes the scale the game
draws a piece at (K), so anchors stay in the units the docking code uses.
House rule (Angus, Dec 2026): clean plates and clear shapes, but busy
machinery and real dirt on top of them.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402

TAU = math.tau
WU = 2.0                         # world units per voxel
RING_R, RING_N = 1350.0, 28      # as in exchange_dock.gd
TOWER_Z = 34                     # height of the plaza the tower stands on
CORE_K, XS_K, XL_K = 2.6, 2.0, 2.6

# Materials by role. orange / orange2 is the livery (tinted per system).
LOOKS = {
    "colony": dict(hull="white", alt="white2", trim="orange", trim2="orange2", dark="gunmetal", dark2="gunmetal2", deck="hdeck", deck2="hdeck2",
                   metal="steel", metal2="steel2", lit="window", dim="window_dim", glow="cyan", glow2="cyan_dim", seam="steel2",
                   box=("teal", "rust", "white2", "blue", "ochre"), leaf=("leaf1", "leaf3"), dirt=1.0, lamp="lamp_amber"),
    "concord": dict(hull="ivory", alt="ivory2", trim="gold", trim2="gold2", dark="gunmetal", dark2="gunmetal2", deck="ter_conc2", deck2="hdeck3",
                    metal="steel", metal2="steel2", lit="window", dim="teal_glow_dim", glow="teal_glow", glow2="teal_glow_dim", seam="gold2",
                    box=("ivory2", "teal2", "gold2", "white2"), leaf=("leaf3", "leaf1"), dirt=0.45, lamp="lamp_white"),
    "clans": dict(hull="olive", alt="rusty", trim="ochre", trim2="ochre2", dark="opt_iron", dark2="opt_iron2", deck="grime", deck2="opt_iron2",
                  metal="opt_iron", metal2="steel2", lit="window", dim="window_dim", glow="green_glow", glow2="green_glow_dim", seam="olive2",
                  box=("rusty", "olive2", "ochre2", "rust", "war_red2"), leaf=("olive", "banner"), dirt=2.4, lamp="lamp_amber"),
    "swarm": dict(hull="red2", alt="red_dark", trim="red", trim2="red2", dark="gunmetal2", dark2="dark", deck="umbra_black", deck2="gunmetal2",
                  metal="gunmetal", metal2="gunmetal2", lit="red_glow", dim="red_glow_dim", glow="red_glow", glow2="red_glow_dim", seam="red_dark",
                  box=("umbra_violet", "red_dark", "red2"), leaf=("umbra_violet", "red2"), dirt=0.6, lamp="lamp_red"),
    "free_port": dict(hull="corv_navy", alt="corv_navy2", trim="corv_gold", trim2="corv_gold2", dark="gunmetal", dark2="gunmetal2", deck="war_gun", deck2="war_gun2",
                      metal="steel", metal2="steel2", lit="window", dim="window_dim", glow="umbra_seam", glow2="cyan_dim", seam="corv_navy2",
                      box=("war_red", "corv_gold2", "teal", "atlas_cream2", "umbra_violet"), leaf=("leaf1", "leaf3"), dirt=1.2, lamp="lamp_amber"),
}


class Piece:
    """A voxel grid worked in 2D masks. x, y: column centres (y up / left)."""

    def __init__(self, style, sx, sy, sz, k, seed):
        self.st, self.k, self.L = style, k, LOOKS[style]
        self.m = V.Model(int(sx), int(sy), int(sz))
        self.g = self.m.g
        self.x, self.y = (a + 0.0 for a in np.broadcast_arrays(*self.m.xy()))
        self.r, self.a = np.hypot(self.x, self.y), np.arctan2(self.y, self.x)
        self.rng = np.random.default_rng(seed)
        self.sz = int(sz)

    def c(self, role):
        return V.M[self.L.get(role, role) if isinstance(role, str) else role]

    # -------------------------------------------------------------- masks
    def rect(self, x0, x1, y0, y1):
        return (self.x > x0) & (self.x < x1) & (self.y > y0) & (self.y < y1)

    def disc(self, cx, cy, r, r0=-1.0):
        d = np.hypot(self.x - cx, self.y - cy)
        return (d < r) & (d > r0)

    def ngon(self, cx, cy, r, n, rot=0.0):
        a = np.arctan2(self.y - cy, self.x - cx) - rot
        d = np.hypot(self.x - cx, self.y - cy)
        s = TAU / n
        return d * np.cos(np.mod(a + s / 2, s) - s / 2) < r

    def turned(self, cx, cy, a, hu, hv):
        """Rectangle hu x hv (half sizes) turned by a about (cx, cy)."""
        u = (self.x - cx) * math.cos(a) + (self.y - cy) * math.sin(a)
        v = -(self.x - cx) * math.sin(a) + (self.y - cy) * math.cos(a)
        return (np.abs(u) < hu) & (np.abs(v) < hv)

    @staticmethod
    def inset(mask, n=1):
        for _ in range(int(n)):
            p = np.pad(mask, 1)
            mask = p[1:-1, 1:-1] & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
        return mask

    def rim(self, mask, n=1):
        return mask & ~self.inset(mask, n)

    def h(self):
        return self.m.heights()

    # ------------------------------------------------------------- solids
    def slab(self, mask, z0, z1, mat="hull", top=None, rim=None, bevel=False):
        z0, z1 = int(max(z0, 0)), int(min(z1, self.sz - 1))
        if z1 <= z0:
            return mask
        self.g[mask, z0:z1] = self.c(mat)
        if top:
            self.g[mask, z1 - 1] = self.c(top)
        if rim or bevel:
            e = self.rim(mask)
            if bevel and z1 - z0 > 2:
                self.g[e, z1 - 1] = 0
                self.g[e, z1 - 2] = self.c(rim or mat)
            else:
                self.g[e, z1 - 1] = self.c(rim or mat)
        return mask

    def pit(self, mask, z, mat=None):
        """Cut columns down to height z and floor them."""
        self.g[mask, int(z):] = 0
        if mat:
            self.g[mask, int(z) - 1] = self.c(mat)

    def top(self, mask, mat, only=None):
        h = self.h()
        i, j = np.nonzero(mask & (h > 0))
        k = h[i, j] - 1
        if only is not None:
            ok = np.isin(self.g[i, j, k], [self.c(o) for o in only])
            i, j, k = i[ok], j[ok], k[ok]
        self.g[i, j, k] = self.c(mat)

    def raise_(self, mask, n, mat):
        """Lay n voxels on whatever is there."""
        h = self.h()
        i, j = np.nonzero(mask & (h > 0) & (h + n < self.sz))
        for q in range(n):
            self.g[i, j, h[i, j] + q] = self.c(mat)

    def dome(self, cx, cy, r, z0, ht, mat, ribs=0, rib="metal2", shell=True):
        d = np.hypot(self.x - cx, self.y - cy) / r
        zt = z0 + ht * np.sqrt(np.clip(1 - d * d, 0, 1))
        z = np.arange(self.sz)[None, None, :]
        body = (d < 1)[:, :, None] & (z >= z0) & (z < zt[:, :, None])
        self.g[body] = self.c(mat)
        if ribs:
            a = np.arctan2(self.y - cy, self.x - cx)
            q = (np.abs(np.sin(a * ribs / 2)) * d * r < 0.8) | (np.abs(d - 0.62) * r < 0.6) | (d > 1 - 1.3 / r)
            self.top(q & (d < 1), rib)

    def tank_x(self, x0, x1, cy, zc, r, mat, band="trim"):
        """A round tank lying along x."""
        zz = np.arange(self.sz) + 0.5
        w = (self.x > x0) & (self.x < x1)
        end = np.minimum(self.x - x0, x1 - self.x)
        rr = np.where(end < r * 0.5, r * np.sqrt(np.clip(1 - (1 - end / (r * 0.5)) ** 2 * 0.6, 0, 1)), r)
        d2 = (self.y - cy)[:, :, None] ** 2 + (zz - zc)[None, None, :] ** 2
        body = w[:, :, None] & (d2 < (rr ** 2)[:, :, None])
        self.g[body] = self.c(mat)
        for q in (0.25, 0.75):
            b = np.abs(self.x - x0 - (x1 - x0) * q) < 1.1
            self.g[body & b[:, :, None]] = self.c(band)
        for q in (x0 + 2, x1 - 3):
            self.slab(self.rect(q - 1, q + 2, cy - r * 0.8, cy + r * 0.8), 0, zc - r * 0.5, "dark")

    def tube_x(self, x0, x1, cy, zc, r, mat, half=False):
        zz = np.arange(self.sz) + 0.5
        d2 = (self.y - cy)[:, :, None] ** 2 + (zz - zc)[None, None, :] ** 2
        w = ((self.x > x0) & (self.x < x1))[:, :, None]
        self.g[w & (d2 < r * r) & (zz[None, None, :] > (zc if half else -9))] = self.c(mat)

    def torus(self, cx, cy, cz, R, r, mat, squash=1.0, seg=None, segmat=None):
        zz = np.arange(self.sz) + 0.5
        d = np.hypot(self.x - cx, self.y - cy)
        q = ((d - R)[:, :, None]) ** 2 + ((zz - cz)[None, None, :] / squash) ** 2 < r * r
        self.g[q] = self.c(mat)
        if seg:
            s = np.mod(np.arctan2(self.y - cy, self.x - cx) / TAU * seg, 1) < 0.25
            self.g[q & s[:, :, None]] = self.c(segmat)

    # ------------------------------------------------------------- detail
    def plates(self, mask, w=11, d=8, alt="alt", seam="seam", share=0.36, polar=None, sink=False):
        """Armour plates: a share of them a shade off, seams between."""
        if polar:
            n, d = polar, d
            v, u = self.r, (self.a + math.pi) / TAU * n
            row = np.floor(v / d).astype(int)
            uu = u + (row % 2) * 0.5
            col = np.floor(uu).astype(int) % n
            seam_m = (np.mod(v, d) < 1) | (np.mod(uu, 1) * TAU * v / n < 1)
        else:
            row = np.floor((self.y + 500) / d).astype(int)
            px = self.x + 700 + (row % 3) * w / 3.0
            col = np.floor(px / w).astype(int)
            seam_m = (np.mod(px, w) < 1) | (np.mod(self.y + 500, d) < 1)
        tone = np.mod(col * 7919 + row * 104729 + col * row * 31, 100) / 100.0
        self.top(mask & (tone < share), alt)
        if sink:
            h = self.h()
            i, j = np.nonzero(mask & seam_m & (h > 1))
            self.g[i, j, h[i, j] - 1] = 0
        self.top(mask & seam_m, seam)

    def greeble(self, mask, n, mats=("dark", "metal2", "alt", "metal"), size=(2, 7), tall=4, lit="dim"):
        """Machinery standing on a deck: boxes, some capped, some lit."""
        ok = np.argwhere(self.inset(mask, 1))
        if len(ok) == 0:
            return
        h = self.h().copy()
        for k in range(int(n)):
            i, j = ok[self.rng.integers(len(ok))]
            a, b = self.rng.integers(size[0], size[1], 2)
            s = np.s_[i:i + a, j:j + b]
            if not mask[s].all() or h[s].size < a * b or h[s].max() - h[s].min() > 1:
                continue
            base, t = int(h[s].min()), 0
            t = min(base + int(self.rng.integers(1, tall + 1)), self.sz - 1)
            self.g[s][:, :, base:t] = self.c(mats[k % len(mats)])
            if a > 3 and b > 3 and t < self.sz - 2:
                q = np.s_[i + 1:i + a - 1, j + 1:j + b - 1]
                kind = k % 5
                if kind == 0:                                 # a vent: sunk slats
                    self.g[q][:, :, t - 1] = self.c("dark2")
                    self.g[i + 1:i + a - 1:2, j + 1:j + b - 1, t - 1] = self.c("metal")
                elif kind == 1:                               # a lit hatch
                    self.g[q][:, :, t - 1] = self.c(lit)
                elif kind == 2:                               # a stepped cap
                    self.g[q][:, :, t] = self.c("alt")
                    t += 1
            h[s] = t

    def pipe(self, pts, z, mat="pipe", w=1.0, flange="metal2", every=9):
        """Pipe run along a polyline, w its half width."""
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            L = max(math.hypot(x1 - x0, y1 - y0), 1e-6)
            u = ((self.x - x0) * (x1 - x0) + (self.y - y0) * (y1 - y0)) / L
            v = (-(self.x - x0) * (y1 - y0) + (self.y - y0) * (x1 - x0)) / L
            on = (u > -w) & (u < L + w) & (np.abs(v) < w)
            self.g[on, int(z):int(z) + 2] = self.c(mat)
            self.g[(u > 0) & (u < L) & (np.abs(v) < w + 1) & (np.mod(u, every) < 1.5), int(z):int(z) + 2] = self.c(flange)

    def windows(self, z0, z1, step=4, only=("hull", "alt"), share=0.6, every=4, where=None):
        """Storeys of lit windows on every outer wall between z0 and z1."""
        want = [self.c(o) for o in only]
        u = np.floor(self.x + self.y).astype(int)
        for z in range(int(z0), int(z1), step):
            s = self.g[:, :, z] > 0
            p = np.pad(s, 1)
            edge = s & np.isin(self.g[:, :, z], want) & ~(p[1:-1, 2:] & p[1:-1, :-2] & p[2:, 1:-1] & p[:-2, 1:-1])
            if where is not None:
                edge &= where
            grp = np.mod(u // every * 7919 + z * 31, 97) / 97.0
            on = edge & (np.mod(u, every) != 0)
            self.g[on & (grp < share * 0.45), z] = self.c("lit")
            self.g[on & (grp >= share * 0.45) & (grp < share), z] = self.c("dim")
            self.g[on & (grp >= share), z] = self.c("glass")

    def ledge(self, z, mat="trim", only=("hull", "alt")):
        """A painted band round every wall at layer z."""
        s = self.g[:, :, z] > 0
        self.g[self.rim(s) & np.isin(self.g[:, :, z], [self.c(o) for o in only]), z] = self.c(mat)

    def lamps(self, pts, mat=None, blink=False, glow=True):
        h = self.h()
        for px, py in pts:
            i, j = int(px + self.m.cx), int(py + self.m.cy)
            if 0 <= i < self.m.sx and 0 <= j < self.m.sy and 0 < h[i, j] < self.sz - 1:
                self.g[i, j, h[i, j]] = self.c(mat or "lamp")
                self.anchor("blink" if blink else "lights", px, py, h[i, j])

    def anchor(self, name, x, y, z=0):
        """In the units the docking code scales by K. blink also keeps its height."""
        u = WU / self.k
        p = [round(x * u, 2), round(-y * u, 2)]
        if name == "blink":
            p.append(round((z + 0.5) * u, 2))
        self.m.anchors.setdefault(name, []).append(p)

    def mast(self, x, y, n, lamp="lamp_red", mat="metal", foot=2, bars=1):
        z = int(self.h()[int(x + self.m.cx), int(y + self.m.cy)])
        n = min(n, self.sz - z - 2)
        self.slab(self.disc(x, y, foot), z, z + 2, "dark")
        i, j = int(x + self.m.cx), int(y + self.m.cy)
        self.g[i, j, z:z + n] = self.c(mat)
        for q in range(bars):
            zz = z + n - 3 - q * 4
            if zz > z + 2:
                self.g[max(i - 2, 0):i + 3, j, zz] = self.c(mat)
        self.g[i, j, z + n] = self.c(lamp)
        self.anchor("blink", x, y, z + n)

    def dish(self, cx, cy, r, stalk=4):
        """An antenna dish looking up and toward the viewer."""
        z = int(self.h()[int(cx + self.m.cx), int(cy + self.m.cy)])
        self.slab(self.disc(cx, cy, r * 0.35), z, z + stalk, "dark")
        d = np.hypot(self.x - cx, self.y - cy)
        lift = (d / r) ** 2 * r * 0.55 + (self.y - cy) * 0.35 + r * 0.35
        for q, mat in ((0, "metal2"), (1, "alt")):
            zz = (z + stalk + lift + q).astype(int)
            i, j = np.nonzero((d < r) & (zz < self.sz - 1))
            self.g[i, j, zz[i, j]] = self.c(mat)
        e = (d < r) & (d > r - 1.2)
        i, j = np.nonzero(e & (zz < self.sz - 1))
        self.g[i, j, zz[i, j]] = self.c("trim")
        self.g[int(cx + self.m.cx), int(cy + self.m.cy), z:min(self.sz - 2, int(z + stalk + r * 0.9))] = self.c("metal")

    def boxes(self, x0, x1, y0, y1, z, rows=2, lx=9, ly=4, skip=0.15):
        """Stacked freight containers."""
        cols = self.L["box"]
        x = x0
        while x + lx <= x1:
            y = y0
            while y + ly <= y1:
                for q in range(int(self.rng.integers(1, rows + 1))):
                    if self.rng.random() < skip:
                        break
                    m = self.rect(x, x + lx, y, y + ly)
                    mat = cols[int(self.rng.integers(len(cols)))]
                    self.slab(m, z + q * 4, z + q * 4 + 4, mat)
                    self.g[m & (np.mod(np.floor(self.x - x), 2) == 0) & ~self.rim(m), z + q * 4 + 3] = self.c("dark")
                    self.g[self.rim(m), z + q * 4] = self.c("dark2")
                y += ly + 1
            x += lx + 1

    def garden(self, mask, z, trees=0.05):
        """Planting: soil, grass and round trees, a path of lamps."""
        self.top(mask, "ter_grass2")
        self.top(mask & (self.rng.random(mask.shape) < 0.3), "ter_grass1")
        ok = np.argwhere(self.inset(mask, 2))
        for k in range(int(len(ok) * trees)):
            i, j = ok[self.rng.integers(len(ok))]
            cx, cy = self.x[i, j], self.y[i, j]
            r = self.rng.uniform(1.6, 3.1)
            self.dome(cx, cy, r, z + 1, r * 1.7, self.L["leaf"][k % 2])

    def solar(self, mask, z, cell=5):
        self.slab(mask, z, z + 2, "solar")
        g = (np.mod(self.x + 500, cell) < 1) | (np.mod(self.y + 500, cell) < 1)
        self.top(mask & g, "solar_line")
        self.top(self.rim(mask), "metal")

    def hazard(self, mask, p=3):
        i = np.mod(np.floor((self.x + self.y) / p), 2) == 0
        self.top(mask & i, "hazard")
        self.top(mask & ~i, "hazard_k")

    def dirt(self, amount=1.0, only=("hull", "alt", "trim", "deck", "deck2")):
        """Placed wear: soot and grime runs trailing off steps and vents,
        chipped rims, the odd scorched or replaced plate. Never noise."""
        amount *= self.L["dirt"]
        h = self.h()
        want = [self.c(o) for o in only]
        topm = np.where(h > 0, self.g[np.arange(h.shape[0])[:, None], np.arange(h.shape[1])[None, :], np.maximum(h - 1, 0)], 0)
        ok = np.isin(topm, want)
        step = np.zeros(h.shape, bool)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            step |= (np.roll(h, d, ax) - h >= 2) & ok
        foot = np.argwhere(step)
        streaks = ("grime", "rust_streak", "soot", "grime")
        for k in range(int(len(foot) * 0.05 * amount)):
            i, j = foot[self.rng.integers(len(foot))]
            # run away from the wall it starts at
            best, way = 0, (0, -1)
            for w in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                a, b = i - w[0], j - w[1]
                if 0 <= a < h.shape[0] and 0 <= b < h.shape[1] and h[a, b] - h[i, j] > best:
                    best, way = h[a, b] - h[i, j], w
            mat = self.c(streaks[k % 4] if self.L["dirt"] > 0.8 else "grime")
            wide = int(self.rng.integers(1, 4))
            for s in range(wide):
                L = int(self.rng.integers(2, 9))
                a, b = i + way[1] * s, j + way[0] * s
                for q in range(L):
                    u, v = a + way[0] * q, b + way[1] * q
                    if not (0 <= u < h.shape[0] and 0 <= v < h.shape[1]) or h[u, v] != h[i, j] or not ok[u, v]:
                        break
                    self.g[u, v, h[u, v] - 1] = mat
        # chipped rims
        edge = np.zeros(h.shape, bool)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            edge |= (h - np.roll(h, d, ax) >= 2) & ok
        e = np.argwhere(edge)
        for k in range(int(len(e) * 0.025 * amount)):
            i, j = e[self.rng.integers(len(e))]
            for q in range(int(self.rng.integers(1, 4))):
                a, b = i + (q if edge[min(i + 1, h.shape[0] - 1), j] else 0), j + (0 if edge[min(i + 1, h.shape[0] - 1), j] else q)
                if a < h.shape[0] and b < h.shape[1] and edge[a, b]:
                    self.g[a, b, h[a, b] - 1] = self.c("bare_metal")
        # sooty patches round a few spots, broken into blocks
        spots = np.argwhere(ok)
        for k in range(int(len(spots) / 2600.0 * amount)):
            i, j = spots[self.rng.integers(len(spots))]
            r = self.rng.uniform(2, 6)
            d = np.hypot(self.x - self.x[i, j], (self.y - self.y[i, j]) * 1.5)
            blk = np.mod(np.floor(self.x / 2) * 7 + np.floor(self.y / 2) * 13, 5) / 5.0
            m = ok & (h == h[i, j]) & (d < r * (0.6 + blk * 0.6))
            self.top(m, "grime")
            self.top(m & (d < r * 0.4), "soot")

    # ------------------------------------------------------------- export
    def shade(self):
        """Openness of each column's top, near and far: small steps darken
        their foot, tall structures the decks round them."""
        h = self.h().astype(np.float32)
        out = np.ones(h.shape, np.float32)
        for r, w in ((1, 0.22), (3, 0.3), (9, 0.4)):
            b = h
            for ax in (0, 1):
                p = np.pad(b, [(r + 1, r) if k == ax else (0, 0) for k in (0, 1)])
                s = np.cumsum(p, axis=ax)
                b = (np.take(s, np.arange(2 * r + 1, s.shape[ax]), ax) - np.take(s, np.arange(0, s.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)
            out -= w * np.clip((b - h) / (r * 1.6), 0, 1)
        return np.clip(out, 0.2, 1)

    def export(self, name):
        name = "vx_xs_%s_%s" % (self.st, name)
        zs = np.nonzero(self.g.any(axis=(0, 1)))[0]
        self.g = self.m.g = self.g[:, :, :int(zs.max()) + 1]
        self.m.sz = self.sz = self.g.shape[2]
        self.m.ao = self.shade
        w = (self.m.sx + 2) * (self.sz + 1)
        assert w <= 16384, "%s: atlas %d wide" % (name, w)
        img = self.m.volume_atlas(1)
        Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, name + ".png"), optimize=True)
        man = {"name": name, "voxel": V.VOXEL, "w": self.m.sx + 2, "h": self.m.sy + 2, "pad": 1, "depth": self.sz, "volume_atlas": True,
               "fine": round(WU / (V.VOXEL * self.k), 5), "anchors": self.m.anchors, "parts": {}}
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(man, f, indent=1)
        print(name, self.g.shape, "%d KB" % (os.path.getsize(os.path.join(V.OUT, name + ".png")) // 1024))


# =================================================================== ring

def ring(style, kind):
    """Ring segment, +y out. a: homes, b: industry, c: gardens and solar."""
    p = Piece(style, 164, 100, 58, XS_K, {"a": 3, "b": 5, "c": 8}[kind])
    t = math.tan(math.pi / RING_N)
    half = (RING_R / WU + p.y) * t + 0.75              # a wedge: no gap at the joints
    seg = np.abs(p.x) < half
    x, y = p.x, p.y
    e = half - np.abs(x)                               # distance in from the joint
    u = x / half                                       # -1..1 along the ring at any depth
    # keel, hull and the tram trench along the inner side
    p.slab(seg & (y > -43) & (y < 43), 0, 5, "dark2")
    p.slab(seg & (y > -45) & (y < 40), 5, 14, "dark", top="dark2")
    p.slab(seg & (y > -45) & (y < -41), 5, 18, "hull", rim=None, top="alt")
    p.slab(seg & (y > -25) & (y < 38), 14, 18, "hull", top="hull")
    p.plates(seg & (y > -25) & (y < 38), 13, 9)
    p.top(seg & (np.abs(y + 33) < 5.5), "deck2")
    p.top(seg & (np.abs(np.abs(y + 33) - 2.5) < 0.6), "metal")
    p.top(seg & (np.abs(y + 33) < 0.6) & (np.mod(x, 7) < 4), "glow2")
    p.top(seg & (np.abs(np.abs(y + 33) - 5.5) < 0.6) & (np.mod(x, 10) < 2), "glow")
    p.greeble(seg & (y > -41) & (y < -39), 30, size=(1, 3), tall=3)
    # outer flank: radiators and pipework under a lip
    fins = seg & (y >= 38) & (y < 47) & (np.mod(np.floor(x + 400), 5) < 2) & (e > 8)
    p.slab(fins, 3, 14, "radiator", top="alt")
    p.slab(seg & (y >= 38) & (y < 40), 5, 16, "trim2")
    p.pipe([(-90, 42.5), (90, 42.5)], 4, "copper")
    p.g[~seg] = 0
    mid = seg & (e > 13)
    lamps = []

    if style == "swarm":
        # a spine of vertebrae: ribs arching over a glowing marrow
        p.top(seg & (np.abs(y - 6) < 30), "alt")
        for k in range(9):
            c = (k - 4) / 4.0 * 0.86
            d = np.abs(u - c - ((y - 6) / 44.0) ** 2 * 0.10 * np.sign(c + 0.01)) * half
            prof = 18 + 26 * np.sqrt(np.clip(1 - ((y - 6) / 33.0) ** 2, 0, 1)) * (0.8 + 0.2 * math.cos(k * 1.7))
            z = np.arange(p.sz)[None, None, :]
            rib = (seg & (d < 5.5) & (np.abs(y - 6) < 32))[:, :, None] & (z >= 16) & (z < (prof - np.maximum(d - 2.5, 0) * 2.2)[:, :, None])
            p.g[rib] = p.c("hull")
            p.top(seg & (d < 1.3) & (np.abs(y - 6) < 31), "trim")
            for s in (1, -1):
                sp = p.turned((c * half[82, 50]), 6 + s * 34, s * 0.2, 2.0, 7)
                p.slab(sp & seg, 14, 26, "trim", top="alt")
        p.top(seg & (np.abs(y - 6) < 26) & (p.h() == 18), "deck")
        p.top(seg & (np.abs(y - 6) < 3) & (p.h() == 18), "glow")
        p.top(seg & (np.abs(np.abs(y - 6) - 9) < 1) & (p.h() == 18), "glow2")
        p.greeble(mid & (p.h() == 18), 90, ("dark", "alt", "metal2"), (2, 6), 6, "glow2")
        if kind != "a":
            for cx in ((-34, 34) if kind == "b" else (0,)):
                r = 13 if kind == "b" else 19
                p.dome(cx, 6, r, 16, r * 1.5, "alt", 10, "trim")
                p.top(p.disc(cx, 6, r * 0.35), "glow")
                p.top(p.disc(cx, 6, r * 0.6, r * 0.5), "glow2")
        p.windows(20, 44, 5, ("hull",), 0.35, 5)
    elif kind == "a":
        # homes: three terraced blocks with glazed courts between them
        for k, (c, w, top) in enumerate(((-0.58, 19, 40), (0.0, 21, 48), (0.58, 19, 36))):
            cx = c * 76
            for q, (iw, y0, y1, z) in enumerate(((0, -20, 34, 26), (3, -14, 31, 33), (6, -6, 27, 40), (10, 4, 22, 48))):
                if z > top:
                    break
                m = p.rect(cx - w + iw, cx + w - iw, y0, y1) & seg
                p.slab(m, 18, z, "hull", rim="trim" if q % 2 == 0 else "alt", bevel=True)
                p.plates(p.inset(m, 2), 9, 7)
                last = (m, z)
            p.greeble(p.inset(last[0], 1), 16, size=(2, 6), tall=4)
            for s in (-1, 1):
                p.slab(p.rect(cx + s * (w - 3) - 1.5, cx + s * (w - 3) + 1.5, -21, -19), 18, 30, "trim")
            lamps += [(cx, -18.5), (cx - w + 2, 32), (cx + w - 2, 32)]
        for cx in (-22, 22):
            m = p.rect(cx - 3.5, cx + 3.5, -18, 32)
            p.slab(m, 18, 21, "dark", top="glass")
            p.top(m & (np.mod(y, 5) < 1), "metal")
            p.top(m & (np.mod(y + 2, 10) < 3), "dim")
        p.windows(20, 47, 3, share=0.62)
        p.ledge(24, "trim2")
        p.mast(0, 13, 9)
    elif kind == "b":
        # industry: tank farm, freight yard, a power house with stacks
        p.top(mid & (y > -22) & (y < 36), "deck")
        p.plates(mid & (y > -22) & (y < 36), 12, 12, "deck2", "dark2")
        for q, cy in enumerate((-12, 3, 18)):
            p.tank_x(-66 + q * 2, -30, cy, 26, 6.6, "hull" if q != 1 else "alt")
        p.pipe([(-28, -18), (-28, 28), (-8, 28)], 18, "copper", 1.5)
        p.pipe([(-24, -20), (-24, 20), (-6, 20)], 18, "pipe", 1.2)
        m = p.rect(-14, 20, -8, 32)
        p.slab(m, 18, 32, "hull", rim="trim", bevel=True)
        p.plates(p.inset(m, 2), 8, 8)
        p.slab(p.rect(-9, 14, 0, 24), 32, 38, "alt", rim="trim2", bevel=True)
        for cx in (-3, 8):
            p.slab(p.disc(cx, 24, 5), 32, 50, "dark", top="trim")
            p.slab(p.disc(cx, 24, 5), 42, 45, "trim")
            p.pit(p.disc(cx, 24, 3.2), 47, "ember")
        p.greeble(p.rect(-12, 18, -7, 14), 34, size=(2, 7), tall=5)
        p.slab(p.rect(-14, 20, -20, -10), 18, 21, "dark", top="deck2")
        p.hazard(p.rim(p.rect(-14, 20, -20, -10), 1))
        p.boxes(26, 68, -20, 34, 18, 3)
        for cx in (34, 58):
            p.slab(p.rect(cx, cx + 2.5, -22, 36), 34, 37, "trim")
            for cy in (-21, 35):
                p.slab(p.rect(cx, cx + 2.5, cy - 1.5, cy + 1.5), 14, 35, "trim2")
        p.slab(p.rect(38, 46, 4, 9), 33, 39, "hull", top="dark")
        p.windows(21, 38, 4, share=0.4)
        lamps += [(-14, -20), (20, -20), (47, 6), (-68, 30), (68, 30)]
    else:
        # gardens under glass, a solar roof either side
        m = p.rect(-30, 30, -20, 34)
        p.slab(m, 18, 22, "hull", rim="trim")
        q = p.disc(0, 7, 25)
        p.slab(q, 18, 26, "hull", rim="trim")
        p.pit(p.disc(0, 7, 22.5), 23, "ter_grass2")
        p.garden(p.disc(0, 7, 22), 22, 0.03)
        p.top(p.disc(0, 7, 22) & ((np.abs(x) < 1.5) | (np.abs(y - 7) < 1.5)), "ter_path")
        p.slab(p.disc(0, 7, 5), 22, 24, "alt", top="tractor_dim")
        p.slab(p.disc(0, 7, 1.6), 22, 33, "metal", top="lit")
        # the dome's frame only: open hoops, so the garden shows
        zz = np.arange(p.sz)[None, None, :]
        d3 = np.sqrt((x ** 2 + (y - 7) ** 2)[:, :, None] + ((zz - 23) * 1.15) ** 2)
        sh = (np.abs(d3 - 24) < 0.75) & (zz >= 23)
        hoop = np.abs(np.sin(np.arctan2(y - 7, x) * 4)) * np.hypot(x, y - 7) < 0.7
        p.g[sh & hoop[:, :, None]] = p.c("metal")
        p.g[sh & (np.abs(zz - 34) < 0.6)] = p.c("trim")
        for s in (-1, 1):
            for cy in (-9, 12):
                m = p.turned(s * 51, cy + 2, 0, 15, 8.5)
                p.slab(p.rect(s * 51 - 2, s * 51 + 2, cy, cy + 4), 18, 24, "dark")
                p.solar(m, 24)
            p.greeble(p.rect(*sorted((s * 34, s * 67)), 24, 35), 26, size=(2, 6), tall=6)
            p.dish(s * 38, 29, 6)
            p.slab(p.rect(*sorted((s * 33, s * 68)), -21, -16), 18, 24, "hull", rim="trim", bevel=True)
        p.windows(19, 24, 3, share=0.7)
        lamps += [(-29, -19), (29, -19), (-29, 33), (29, 33)]

    # bulkheads: a tall armoured collar closes each joint
    if style != "swarm":
        col = seg & (e < 9) & (y > -44) & (y < 41)
        p.slab(col & (y > -24), 14, 24, "hull", top="alt")
        p.slab(col & (e < 6) & (y > -21) & (y < 38), 22, 29, "alt", top="trim")
        p.slab(col & (e < 3), 14, 31, "dark", top="metal2")
        p.slab(col & (y > -44) & (y < -40), 14, 31, "trim")
        p.slab(col & (y > -41) & (y < -24), 27, 31, "trim", top="alt")       # the tram's portal
        p.top(col & (np.abs(e - 7.5) < 0.7) & (y > -22), "trim")
    else:
        col = seg & (e < 5) & (np.abs(y - 6) < 34)
        p.slab(col, 14, 30, "dark", top="trim")
    p.lamps(lamps)
    p.lamps([(0, -43), (-50, -43), (50, -43)], "lamp_red" if style == "swarm" else "lamp_green", True)
    p.greeble(seg & (p.h() == 18) & (e > 10) & (y > -23), 46, size=(2, 6), tall=5)
    p.dirt()
    p.g[~seg] = 0
    p.export("ring_" + kind)


# ================================================================== spoke

def spoke(style):
    """A quarter of a spoke: a glazed transit tube over an open truss."""
    p = Piece(style, 135, 56, 42, XS_K, 11)
    x, y = p.x, p.y
    ay = np.abs(y)
    if style == "swarm":
        w = 13 + 4 * np.cos(x * TAU / 27.0)
        z = np.arange(p.sz)[None, None, :]
        body = (ay < w)[:, :, None] & (z < (8 + 20 * np.sqrt(np.clip(1 - (y / w) ** 2, 0, 1)))[:, :, None])
        p.g[body] = p.c("hull")
        p.top((np.mod(x, 27) < 4) & (ay < w), "trim")
        p.top((ay < 1.5) & (np.mod(x, 27) > 6), "glow")
        p.top((np.abs(ay - 7) < 1) & (np.mod(x, 9) < 5), "glow2")
        for k in range(5):
            cx = -54 + k * 27
            for s in (1, -1):
                sp = (np.abs(x - cx - (y * s - 10) * 0.7) < np.interp(y * s, [10, 27], [3.5, 0.6])) & (y * s > 10) & (y * s < 27)
                p.slab(sp, 6, 16, "trim", top="alt")
        p.greeble((ay < 12) & (ay > 8), 40, size=(1, 4), tall=3)
        p.lamps([(-40, 12), (14, -12), (40, 12)], blink=True)
        p.dirt()
        return p.export("spoke")
    # truss
    for s in (1, -1):
        p.slab(np.abs(y - s * 19) < 2, 2, 7, "dark", top="metal2")
        zig = np.abs(np.mod(x, 18) - 9) * 1.55
        p.slab((np.abs((y * s) - 5 - zig) < 1.4) & (y * s > 4) & (y * s < 19), 3, 6, "metal2")
    p.slab((ay < 20) & (np.mod(x + 4, 27) < 5), 2, 9, "dark", top="trim")
    # the tube, half glazed, with a lit tram inside
    p.slab(ay < 11, 5, 11, "hull", top="deck")
    p.tube_x(-68, 68, 0, 11, 10.5, "hull", True)
    p.plates(ay < 10, 14, 6)
    glass = (ay < 6) & (np.mod(x + 67.5, 27) > 6)
    p.pit(glass, 15, "deck2")
    p.top(glass & (np.abs(ay - 2) < 0.6), "metal")
    p.top(glass & (ay < 0.6) & (np.mod(x, 6) < 3), "glow")
    for cx in (-27, 27):
        p.slab(p.rect(cx - 8, cx + 8, -3, 3), 15, 19, "alt", top="trim")
        p.top(p.rect(cx - 6, cx + 6, -1.5, 1.5), "dim")
    p.slab((ay < 6) & (np.mod(x + 67.5, 27) > 6) & (np.mod(x + 67.5, 9) < 1.2), 21, 23, "metal")
    collar = (np.mod(x + 67.5, 27) < 6)
    p.tube_x(-68, 68, 0, 11, 0, "hull")
    zz = np.arange(p.sz)[None, None, :]
    d2 = (y ** 2)[:, :, None] + (zz - 10) ** 2
    p.g[collar[:, :, None] & (d2 < 13.5 ** 2) & (zz > 4)] = p.c("trim")
    p.g[(np.mod(x + 67.5, 27) < 1.5)[:, :, None] & (d2 < 14.5 ** 2) & (zz > 4)] = p.c("dark")
    # service lines, tanks and boxes hung on the truss
    p.pipe([(-68, 15), (68, 15)], 8, "copper", 1.2)
    p.pipe([(-68, -14.5), (68, -14.5)], 8, "pipe", 1.5)
    p.tank_x(-20, 6, 21, 10, 4.5, "alt")
    p.tank_x(12, 36, -21.5, 10, 4.2, "hull")
    p.solar(p.rect(-56, -34, -27, -20), 9)
    p.solar(p.rect(36, 58, 20, 27), 9)
    if style == "clans":
        p.boxes(-62, 62, 12, 26, 9, 2, 8, 4, 0.5)
        p.boxes(-62, 62, -26, -12, 9, 2, 8, 4, 0.5)
    elif style == "free_port":
        for k in range(6):
            cx = -56 + k * 22
            s = 1 if k % 2 else -1
            m = p.rect(cx, cx + 12, *sorted((s * 12, s * 14)))
            p.slab(m, 10, 27, "dark")
            q = m & (np.abs(x - cx - 6) < 5)
            p.g[q, 16:26] = p.c(("umbra_seam", "cyan", "lamp_amber")[k % 3])
    p.greeble((ay > 11) & (ay < 18) & (p.h() > 4), 36, size=(1, 5), tall=4)
    p.windows(7, 13, 3, share=0.6)
    p.lamps([(-54, 19), (0, -19), (54, 19), (-27, 0), (27, 0)])
    p.dirt()
    p.export("spoke")


# =================================================================== core

def core(style):
    """The plaza: terraces stepping up to the foot of the tower."""
    p = Piece(style, 254, 254, 60, CORE_K, 21)
    x, y, r, a = p.x, p.y, p.r, p.a
    L = p.L
    s4 = np.abs(np.mod(a, TAU / 4) - TAU / 8)           # angle off the nearest spoke (45 degrees)
    sw = s4 * r
    if style == "swarm":
        lobes = 1 + 0.045 * np.cos(a * 16)
    elif style == "clans":
        lobes = np.where(p.ngon(0, 0, 118, 8, TAU / 16), 1.0, 0.0) * 1.0 + 1e-9
    else:
        lobes = np.ones_like(r)
    if style == "clans":
        deck0, deck1, deck2 = p.ngon(0, 0, 117, 8, TAU / 16), p.ngon(0, 0, 88, 8, TAU / 16), p.ngon(0, 0, 60, 8, TAU / 16)
    elif style == "free_port":
        deck0, deck1, deck2 = p.ngon(0, 0, 120, 12), p.ngon(0, 0, 90, 12), p.ngon(0, 0, 60, 12)
    else:
        deck0, deck1, deck2 = r < 124 * lobes, r < 92 * lobes, r < 61 * lobes
    p.slab(p.inset(deck0, 5), 0, 6, "dark2")
    p.slab(deck0, 6, 14, "hull", rim="trim", top="deck")
    p.g[p.rim(deck0, 1), 9] = p.c("glow2")
    n0 = 48
    p.plates(p.inset(deck0, 3), 11, 9, "deck2", "dark2", 0.3, polar=n0)
    p.slab(deck1, 14, 24, "hull", rim="trim", bevel=True)
    p.plates(p.inset(deck1, 3), 11, 8, polar=36)
    p.slab(deck2, 24, TOWER_Z, "hull", rim="trim", bevel=True)
    p.plates(p.inset(deck2, 3), 11, 8, polar=24)
    # lower ring: a sunken canal of light with bridges over it
    canal = p.inset(deck0, 8) & ~p.inset(deck0, 13) if style in ("clans", "free_port") else (r > 111 * lobes) & (r < 116 * lobes)
    p.pit(canal, 9, "dark2")
    p.top(canal & (np.mod(np.floor((a + math.pi) / TAU * 120), 3) > 0), "glow2")
    p.slab(canal & (np.mod((a + math.pi) / TAU * 24, 1) * TAU * r / 24 < 5), 9, 15, "alt", top="trim2")
    # spoke gates: an armoured causeway running in to the tower
    for k in range(4):
        q = TAU / 8 + k * TAU / 4
        cx, cy = math.cos(q), math.sin(q)
        way = p.turned(cx * 90, cy * 90, q, 38, 13)
        p.slab(way, 6, 20, "dark", top="deck2")
        for s in (1, -1):
            v = -(x) * cy + y * cx
            u = x * cx + y * cy
            p.slab(way & (np.abs(v - s * 11) < 2), 6, 25, "hull", top="trim")
            p.top(way & (np.abs(v - s * 7) < 0.7), "glow2")
        p.slab(p.turned(cx * 118, cy * 118, q, 9, 17), 0, 27, "hull", rim="trim", bevel=True)
        p.slab(p.turned(cx * 118, cy * 118, q, 6, 12), 27, 32, "alt", rim="trim2", bevel=True)
        p.slab(p.turned(cx * 96, cy * 96, q, 3, 14), 24, 31, "trim", top="alt")
        p.lamps([(cx * 118 - cy * 14, cy * 118 + cx * 14), (cx * 118 + cy * 14, cy * 118 - cx * 14)])
        p.lamps([(cx * 118, cy * 118)], "lamp_red", True)
    free0 = p.inset(deck0, 14) & ~deck1 & (sw > 17)
    lamps = []
    # quarters between the gates: what each people builds there
    for k in range(4):
        q = k * TAU / 4
        ca, sa = math.cos(q), math.sin(q)
        at = lambda u, v: (u * ca - v * sa, u * sa + v * ca)     # noqa: E731
        if style == "concord":
            # petals: garden courts under ribbed gold hoops, domed halls
            cx, cy = at(103, 0)
            p.slab(p.disc(cx, cy, 9), 14, 20, "hull", rim="trim")
            p.dome(cx, cy, 8, 19, 10, "alt", 8, "trim")
            p.top(p.disc(cx, cy, 1.5), "glow")
            for v in (-0.36, 0.36):
                cx, cy = 102 * math.cos(q + v), 102 * math.sin(q + v)
                m = p.disc(cx, cy, 8)
                p.slab(m, 14, 16, "hull", rim="trim")
                p.garden(p.disc(cx, cy, 6.5), 15, 0.05)
        elif style == "clans":
            cx, cy = at(103, -18)
            p.slab(p.turned(cx, cy, q, 11, 13), 14, 28, "alt", rim="trim", bevel=True)
            p.plates(p.turned(cx, cy, q, 9, 11), 7, 6, "hull", "dark")
            p.greeble(p.turned(cx, cy, q, 9, 11), 16, size=(2, 6), tall=7)
            for v in (6, 16, 26):
                cx, cy = at(102, v)
                p.slab(p.disc(cx, cy, 4.6), 14, 30 - (v % 5), "rusty", top="dark")
                p.pit(p.disc(cx, cy, 3), 27 - (v % 5), "furnace" if v == 16 else "soot")
        elif style == "swarm":
            for v in (-0.42, 0.0, 0.42):
                cx, cy = 104 * math.cos(q + v), 104 * math.sin(q + v)
                p.dome(cx, cy, 10 if v == 0 else 7.5, 13, 20 if v == 0 else 13, "alt", 8, "trim")
                p.top(p.disc(cx, cy, 2.5), "glow")
        elif style == "free_port":
            for i, v in enumerate((-30, -17, -4, 9, 22)):
                cx, cy = at(105, v + 4)
                m = p.turned(cx, cy, q, 7, 5)
                zt = 24 + (i * 5 + k * 3) % 11
                p.slab(m, 14, zt, ("hull", "alt", "dark")[i % 3], rim="trim")
                sign = p.turned(*at(112.5, v + 4), q, 1.2, 4)
                p.slab(sign, 14, zt + 5, "dark")
                p.g[sign, zt - 5:zt + 4] = p.c(("umbra_seam", "cyan", "lamp_amber", "red_glow", "teal_glow")[(i + k) % 5])
        else:
            cx, cy = at(103, -17)
            p.slab(p.turned(cx, cy, q, 9, 12), 14, 26, "hull", rim="trim", bevel=True)
            p.greeble(p.turned(cx, cy, q, 7, 10), 14, size=(2, 6), tall=4)
            cx, cy = at(103, 1)
            p.dome(cx, cy, 6.5, 14, 11, "alt", 6, "metal2")
            cx, cy = at(103, 19)
            p.slab(p.disc(cx, cy, 9), 14, 17, "dark", top="deck2")
            p.top(p.disc(cx, cy, 8, 6.6), "hazard")
            p.top(p.disc(cx, cy, 2), "alt")
            p.lamps([at(103 + 8, 19), at(103 - 8, 19)], "lamp_green")
    p.greeble(free0 & (p.h() == 14), 170, size=(2, 7), tall=5)
    # second terrace: glazed market halls in a ring, light wells between
    for k in range(12):
        q = (k + 0.5) * TAU / 12
        if abs(math.sin(2 * q)) > 0.95:
            continue
        cx, cy = 76 * math.cos(q), 76 * math.sin(q)
        m = p.turned(cx, cy, q, 9, 13)
        if style == "swarm":
            p.dome(cx, cy, 11, 22, 11, "hull", 6, "trim")
            p.top(p.disc(cx, cy, 2), "glow2")
            continue
        p.slab(m, 24, 31, "hull" if k % 2 else "alt", rim="trim")
        gl = p.inset(m, 2)
        p.pit(gl, 30, "glass")
        v = -(x - cx) * math.sin(q) + (y - cy) * math.cos(q)
        p.top(gl & (np.mod(np.floor(v + 50), 8) < 4), "dim")
        p.slab(gl & (np.mod(np.floor(v + 50), 4) == 0), 30, 32, "metal2")
        lamps.append((cx * 0.86, cy * 0.86))
    p.greeble(p.inset(deck1, 4) & ~deck2 & (p.h() == 24), 120, size=(2, 6), tall=4)
    # buttresses running up to the tower
    for k in range(8):
        q = k * TAU / 8 + TAU / 16
        for u, z in ((66, 30), (58, 38), (52, 42)):
            p.slab(p.turned(math.cos(q) * u, math.sin(q) * u, q, 5, 3.2), 20, z, "alt" if style != "swarm" else "trim", top="trim")
    p.greeble(deck2 & (r > 44) & (p.h() == TOWER_Z), 50, size=(2, 5), tall=3)
    p.windows(8, 13, 4, share=0.7)
    p.windows(16, 23, 3, share=0.6)
    p.windows(25, 33, 3, share=0.6)
    for k in range(16):
        q = (k + 0.5) * TAU / 16
        if abs(math.sin(2 * q)) < 0.93:
            lamps.append((119 * math.cos(q) * (0.98 if style in ("clans", "free_port") else 1), 119 * math.sin(q) * (0.98 if style in ("clans", "free_port") else 1)))
    p.lamps(lamps)
    p.dirt()
    p.export("core")


def halo(style):
    """Turns at the tower's foot."""
    p = Piece(style, 128, 128, 12, CORE_K, 31)
    r, a = p.r, p.a
    seg = np.mod((a + math.pi) / TAU * 12, 1)
    if style == "swarm":
        blades = (np.mod(a + r * 0.035, TAU / 7) * r < np.interp(r, [48, 62], [11, 1])) & (r > 47) & (r < 62)
        p.slab(blades, 2, 7, "trim", top="alt")
        p.slab((r > 45) & (r < 50), 1, 6, "dark", top="glow2")
    else:
        band = (r > 54) & (r < 62) & ((seg < 0.86) if style == "clans" else (seg < 2))
        p.slab(band, 1, 6, "hull", top="hull")
        p.top(band & (seg < 0.08), "trim")
        p.top(band & (np.mod(seg * 2, 1) < 0.5) & (seg >= 0.08), "alt")
        p.slab((r > 53) & (r < 55), 2, 7, "trim")
        p.slab((r > 61) & (r < 63), 2, 7, "trim2")
        p.top((r > 57.3) & (r < 59) & (np.mod(seg * 4, 1) < 0.55), "glow")
        for k in range(6):
            q = k * TAU / 6
            p.slab(p.turned(math.cos(q) * 50, math.sin(q) * 50, q, 5, 1.5), 2, 5, "metal")
            p.slab(p.turned(math.cos(q) * 58, math.sin(q) * 58, q, 5.5, 4), 1, 9, "alt", top="trim")
    p.dirt()
    p.export("halo")


def tower(style):
    p = Piece(style, 112, 112, 122, CORE_K, 41)
    x, y, r, a = p.x, p.y, p.r, p.a
    zz = np.arange(p.sz)[None, None, :]
    if style == "concord":
        # a temple of spires: fluted drum, ring of pillars, needles
        for rr, z0, z1 in ((44, 0, 12), (36, 12, 26), (27, 26, 44), (19, 44, 62), (12, 62, 78), (7, 78, 96)):
            flute = rr - 1.2 * (np.mod((a + math.pi) / TAU * 32, 1) < 0.35)
            m = r < flute
            p.slab(m, z0, z1, "hull", rim="trim", bevel=True)
            p.plates(p.inset(m, 2) & (p.h() == z1), 9, 6, polar=24)
        for k in range(8):
            q = k * TAU / 8
            cx, cy = 39 * math.cos(q), 39 * math.sin(q)
            zt = 50 if k % 2 else 38
            p.slab(p.disc(cx, cy, 4), 0, zt - 10, "hull", rim="trim")
            p.slab(p.disc(cx, cy, 2.6), zt - 10, zt - 3, "alt", top="trim")
            p.slab(p.disc(cx, cy, 1.4), zt - 3, zt + 5, "trim", top="glow")
            p.slab(p.turned(math.cos(q) * 31, math.sin(q) * 31, q, 7, 1.6), 16, 21, "trim")
        p.torus(0, 0, 54, 31, 2.6, "hull", 0.8, 16, "trim")
        p.torus(0, 0, 54, 28.6, 0.9, "glow")
        p.torus(0, 0, 84, 17, 1.9, "hull", 0.8, 12, "trim")
        p.torus(0, 0, 84, 15.2, 0.8, "glow")
        for k in range(4):
            q = k * TAU / 4 + 0.4
            p.g[p.turned(math.cos(q) * 24, math.sin(q) * 24, q, 6, 1.0), 53:55] = p.c("trim2")
            p.g[p.turned(math.cos(q) * 11, math.sin(q) * 11, q, 5, 0.8), 83:85] = p.c("trim2")
        p.slab(r < 3, 96, 108, "trim")
        p.slab(r < 1.6, 108, 118, "glow")
    elif style == "clans":
        # welded hulks round a derrick; stacks, cranes and war banners
        p.slab(p.ngon(0, 0, 43, 8, TAU / 16), 0, 11, "dark", top="deck", rim="trim")
        for cx, cy, q, hu, hv, z0, z1, mat in ((-14, 6, 0.3, 24, 14, 11, 30, "hull"), (14, -8, -0.4, 20, 15, 11, 38, "alt"), (8, 17, 1.2, 15, 11, 11, 26, "hull"),
                                               (-10, -16, 0.1, 16, 11, 11, 24, "alt"), (0, 0, 0.6, 15, 13, 28, 56, "hull"), (-4, 3, 0.2, 11, 10, 54, 72, "alt")):
            m = p.turned(cx, cy, q, hu, hv)
            p.slab(m, z0, z1, mat, rim="trim2", bevel=True)
            p.plates(p.inset(m, 2) & (p.h() == z1), 7, 6, "alt" if mat == "hull" else "hull", "dark")
            p.greeble(p.inset(m, 2) & (p.h() == z1), 14, size=(2, 6), tall=5)
        for cx, cy, zt in ((30, 14, 58), (25, 24, 50), (-32, -12, 54), (-30, 20, 44)):
            p.slab(p.disc(cx, cy, 5.5), 8, zt, "rusty", top="dark")
            for b in range(16, zt - 3, 12):
                p.g[p.rim(p.disc(cx, cy, 5.5)), b:b + 2] = p.c("dark2")
            p.pit(p.disc(cx, cy, 3.8), zt - 4, "furnace")
        # derrick
        for z in range(70, 112):
            w = np.interp(z, [70, 112], [9, 1.5])
            f = (np.maximum(np.abs(x + 4), np.abs(y - 3)) < w) & (np.maximum(np.abs(x + 4), np.abs(y - 3)) > w - 1.5)
            corner = np.minimum(np.abs(x + 4), np.abs(y - 3)) > w - 2.2
            p.g[f & (corner | (z % 8 < 1)), z] = p.c("trim" if (z // 8) % 2 else "metal2")
        # crane booms
        for q, z, ln in ((0.5, 60, 42), (2.8, 66, 34)):
            b = p.turned(math.cos(q) * ln / 2 - 4, math.sin(q) * ln / 2 + 3, q, ln / 2 + 4, 1.8)
            p.g[b & (np.mod(np.floor(x + y), 4) > 0), z:z + 3] = p.c("trim")
            ex, ey = math.cos(q) * (ln - 2) - 4, math.sin(q) * (ln - 2) + 3
            p.g[p.disc(ex, ey, 0.9), z - 22:z] = p.c("dark")
            p.g[p.turned(ex, ey, q, 4, 3), z - 28:z - 22] = p.c("war_red2")
        for cx, cy, zt in ((-36, 2, 40), (12, -31, 46), (36, -4, 40)):
            p.slab(p.disc(cx, cy, 0.9), 8, zt, "metal")
            p.g[p.rect(cx - 7, cx + 7, cy - 0.9, cy + 0.9), zt - 20:zt - 2] = p.c("war_red")
            p.g[p.rect(cx - 3, cx + 3, cy - 0.9, cy + 0.9), zt - 14:zt - 8] = p.c("ivory")
        p.slab(p.disc(-4, 3, 1.5), 110, 114, "trim")
        p.dish(16, -8, 9, 5)
    elif style == "swarm":
        # a hive crown: claws curling in round a burning eye
        prof = np.interp(r, [0, 14, 26, 38, 44], [40, 44, 34, 14, 2])
        p.g[(zz < (prof * (1 + 0.10 * np.cos(a * 10)))[:, :, None]) & (r < 45)[:, :, None]] = p.c("hull")
        p.top((np.cos(a * 10) > 0.75) & (r > 14) & (r < 44), "trim")
        p.top((np.cos(a * 10) < -0.85) & (r > 16) & (r < 40), "glow2")
        p.pit(r < 13, 30, "glow")
        p.top((r < 13) & (r > 9), "glow2")
        p.slab(r < 5, 28, 36, "dark", top="glow")
        for k in range(9):
            q = k * TAU / 9
            tall = 70 + 34 * (k % 3 == 0) + 12 * (k % 3 == 1)
            for z in range(14, tall):
                t = (z - 14) / (tall - 14.0)
                rad = 34 + 12 * math.sin(t * math.pi * 0.75) - 30 * t ** 2.2
                w = 4.6 * (1 - t) ** 0.7 + 0.7
                c = p.disc(rad * math.cos(q + t * 0.35), rad * math.sin(q + t * 0.35), w)
                p.g[c, z] = p.c("trim" if z % 9 < 7 else "alt")
                if t > 0.93:
                    p.g[c, z] = p.c("glow")
        for k in range(18):
            q = (k + 0.5) * TAU / 18
            p.dome(46 * math.cos(q), 46 * math.sin(q), 4.5, 0, 12, "alt")
        p.greeble((r > 16) & (r < 34), 50, ("dark", "alt"), (1, 4), 3, "glow")
    elif style == "free_port":
        # a downtown on a plinth: glass towers, gold caps, neon
        p.slab(p.ngon(0, 0, 44, 12), 0, 9, "hull", rim="trim", bevel=True)
        p.top(p.ngon(0, 0, 41, 12), "deck")
        p.top(p.ngon(0, 0, 40, 12) & ((np.mod(x + 56, 18) < 1) | (np.mod(y + 56, 18) < 1)), "glow2")
        neon = ("umbra_seam", "cyan", "lamp_amber", "red_glow", "teal_glow")
        bl = [(0, 2, 11, 11, 96), (-22, 4, 8, 9, 62), (21, 8, 8, 8, 72), (-8, -20, 9, 7, 48), (13, -17, 8, 7, 58), (-18, 23, 8, 7, 44), (6, 26, 9, 6, 54),
              (-33, -10, 5, 7, 34), (33, -7, 5, 8, 38), (27, 25, 5, 5, 30), (-26, -24, 6, 5, 28), (2, -35, 7, 4, 24)]
        for k, (cx, cy, hu, hv, zt) in enumerate(sorted(bl, key=lambda b: -b[1])):
            m = p.rect(cx - hu, cx + hu, cy - hv, cy + hv) if k % 3 else p.ngon(cx, cy, min(hu, hv), 8, 0.39)
            p.slab(m, 9, zt, ("hull", "dark", "alt")[k % 3], rim="trim", bevel=True)
            e = p.rim(m)
            for z in range(12, zt - 3, 4):
                on = e & (np.mod(np.floor(x * 1.0 + y) + z * 3, 7) > 1) & (np.mod(np.floor((x + y) / 3) * 31 + z * 17, 10) < 7)
                p.g[on, z:z + 2] = p.c("dim" if (z + k) % 3 else "glass")
            for z in range(20, zt - 4, 22):
                p.g[e, z] = p.c("trim")
            if zt > 40:
                q = p.inset(m, 3)
                p.slab(q, zt - 1, zt + 5, "trim", top="alt")
                p.slab(p.disc(cx, cy, 1.2), zt + 4, zt + 14, "metal", top="lamp_red")
            sg = p.rect(cx - 2, cx + 2, cy - hv - 1.6, cy - hv + 0.2)
            p.g[sg, zt - 24 if zt > 40 else zt - 12:zt - 4] = p.c(neon[k % 5])
        p.torus(0, 2, 82, 19, 2.0, "trim", 0.7, 10, "glow")
        for q in (0.3, 0.3 + TAU / 3, 0.3 + 2 * TAU / 3):
            p.g[p.turned(math.cos(q) * 13, 2 + math.sin(q) * 13, q, 6, 0.9), 81:83] = p.c("trim2")
        p.greeble(p.ngon(0, 0, 40, 12) & (p.h() == 9), 60, ("box0", "dark", "alt") if False else ("dark", "alt", "metal2"), (2, 5), 5)
    else:
        # colony: a working control tower over stacked decks
        for rr, z0, z1, n in ((43, 0, 10, 16), (34, 10, 24, 16), (25, 24, 38, 12)):
            m = p.ngon(0, 0, rr, n)
            p.slab(m, z0, z1, "hull", rim="trim", bevel=True)
            p.plates(p.inset(m, 2) & (p.h() == z1), 9, 6, polar=20)
        p.slab(p.ngon(0, 0, 11, 8), 38, 74, "hull")
        for z in (46, 58, 70):
            p.g[p.rim(p.ngon(0, 0, 11, 8), 1), z:z + 2] = p.c("trim")
        for k in range(4):
            q = k * TAU / 4 + 0.78
            p.slab(p.turned(math.cos(q) * 13, math.sin(q) * 13, q, 4, 1.6), 24, 66, "alt", top="trim")
            p.slab(p.disc(math.cos(q) * 30, math.sin(q) * 30, 5), 10, 40, "alt", rim="trim")
            p.dome(math.cos(q) * 30, math.sin(q) * 30, 5, 39, 5, "hull")
        # the control cab: a flared glass collar
        for z in range(74, 88):
            w = np.interp(z, [74, 80, 88], [12, 20, 18])
            p.g[p.ngon(0, 0, w, 16), z] = p.c("hull" if z < 79 or z > 85 else "glass")
        c = p.ngon(0, 0, 19, 16)
        p.g[p.rim(c, 1) & (np.mod((a + math.pi) / TAU * 32, 1) < 0.28), 79:86] = p.c("trim")
        p.g[p.rim(c, 1) & (np.mod((a + math.pi) / TAU * 32, 1) > 0.55), 80:83] = p.c("lit")
        p.slab(p.ngon(0, 0, 18, 16), 87, 90, "hull", rim="trim", bevel=True)
        p.plates(p.ngon(0, 0, 15, 16), 8, 5, polar=16)
        p.dish(-6, 6, 9, 5)
        p.greeble(p.ngon(0, 0, 14, 16) & (p.h() == 90), 14, size=(2, 5), tall=4)
        p.slab(p.disc(8, -6, 1.8), 90, 104, "metal", top="metal")
        p.slab(p.disc(8, -6, 0.9), 104, 116, "metal2", top="lamp_red")
        for z in (96, 102, 108):
            p.g[p.rect(4, 13, -6.9, -5.1), z] = p.c("metal")
        p.greeble(p.ngon(0, 0, 41, 16) & (r > 36), 40, size=(2, 6), tall=6)
        p.greeble(p.ngon(0, 0, 32, 16) & (r > 27) & (p.h() == 24), 26, size=(2, 5), tall=5)
        p.pipe([(-24, -33), (24, -33)], 10, "copper", 1.4)
    if style != "free_port":
        p.windows(3, 100, 4, share=0.55)
    top = int(p.h().max())
    i, j = np.unravel_index(np.argmax(p.h()), r.shape)
    p.anchor("beacon", x[i, j], y[i, j])
    p.anchor("blink", x[i, j], y[i, j], top - 1)
    for k in range(6):
        q = k * TAU / 6
        p.anchor("lights", 40 * math.cos(q), 40 * math.sin(q))
    p.dirt(0.7)
    p.export("tower")


# ================================================================== docks

def back_block(p, hx, hy, back, z):
    """The roofed back of a dock: workshops, control rooms, machinery."""
    st = p.st
    m = p.rect(-hx, back, -hy, hy)
    if st == "swarm":
        for k in range(5):
            cy = (k - 2) * hy * 0.4
            p.dome((-hx + back) / 2, cy, hy * 0.27, 5, z * 0.9, "hull", 10, "trim")
            p.top(p.disc((-hx + back) / 2, cy, 3), "glow")
        p.slab(m & (p.h() < 12), 0, 12, "alt", top="deck")
        p.greeble(m & (p.h() == 12), 60, ("dark", "alt", "trim"), (2, 6), 7, "glow2")
        return
    p.slab(m, 5, z - 8, "hull", rim="trim", bevel=True)
    p.plates(p.inset(m, 2), 12, 9)
    n = 3
    w = 2 * hy / n
    for k in range(n):
        cy = -hy + w * (k + 0.5)
        b = p.rect(-hx + 6, back - 5, cy - w / 2 + 4, cy + w / 2 - 4)
        zt = z - (0 if k == 1 else 3)
        p.slab(b, z - 8, zt, "alt" if k == 1 else "hull", rim="trim2" if k == 1 else "trim", bevel=True)
        gl = p.rect(-hx + 11, back - 10, cy - w / 2 + 9, cy + w / 2 - 9)
        if k == 1:
            p.plates(p.inset(b, 2), 9, 7)
            p.greeble(gl, 26, size=(3, 8), tall=6)
            p.slab(p.disc((-hx + back) / 2 - 6, cy, 6), zt - 1, zt + 6, "dark", top="metal2")
            p.pit(p.disc((-hx + back) / 2 - 6, cy, 4.5), zt + 2, "dark2")
            p.slab(p.disc((-hx + back) / 2 - 6, cy, 4.5) & (np.abs(np.sin(np.arctan2(p.y - cy, p.x - (-hx + back) / 2 + 6) * 2.5)) < 0.3), zt + 2, zt + 4, "metal")
        else:
            # sawtooth skylights
            p.pit(gl, zt - 2, "glass")
            row = np.mod(np.floor(p.x + 400), 8)
            for q in range(1, 5):
                p.g[gl & (row >= q) & (row < 6), zt - 3 + q] = p.c("dim" if q == 4 else "metal2")
            p.top(gl & (row < 2), "lit" if k == 0 else "dim")
    p.slab(p.rect(back - 3, back + 3, -hy, hy), 5, z + 2, "dark", top="trim")
    for z2 in (z - 9, z - 4):
        w2 = p.rect(back + 1, back + 3.5, -hy + 8, hy - 8)
        p.g[p.rim(p.rect(back - 3, back + 3, -hy + 5, hy - 5)) & (np.mod(np.floor(p.y), 5) > 0) & (p.x > back), z2] = p.c("lit")
    p.mast(-hx + 4, hy - 5, 16)
    p.mast(-hx + 4, -hy + 5, 12)


def hangar(style, name, sx, sy, k, bays, pads, z, seed, cls):
    """A dock open to space at +x. bays: (centre y, half width) lanes, pads:
    (x, y, half size), all in voxels; walls stand along both sides."""
    p = Piece(style, sx, sy, z + 20, k, seed)
    x, y = p.x, p.y
    hx, hy = sx / 2.0, sy / 2.0
    back = -hx + sx * 0.3
    # a thick floor on keel beams, plated, gutters of light down each lane
    p.slab((np.abs(y) < hy - 3) & (np.abs(x) < hx - 3), 0, 3, "dark2")
    p.slab((np.abs(y) < hy) & (x > -hx) & (x < hx - 1), 2, 7, "dark", top="deck", rim="metal2")
    fl = p.rect(back, hx - 1, -hy + 9, hy - 9)
    p.plates(fl, 16, 12, "deck2", "dark2", 0.4)
    wt = 9
    for s in (1, -1):
        w = p.rect(back, hx - 4, *sorted((s * hy, s * (hy - wt))))
        if style == "swarm":
            for q in range(int((hx - back) // 13)):
                cx = back + 9 + q * 13
                p.dome(cx, s * (hy - 5), 7.5, 3, z * 0.75 - q * 0.8, "hull", 6, "trim")
            p.slab(w & (p.h() < 14), 3, 14, "alt", top="trim")
            continue
        p.slab(w, 5, z - 9, "hull", rim="trim", bevel=True)
        p.plates(p.inset(w, 1), 13, 20)
        p.slab(p.rect(back + 8, hx - 14, *sorted((s * (hy - 2.5), s * (hy - wt + 2.5)))), z - 10, z - 6, "alt", top="dark")
        p.greeble(p.inset(w, 1), 30, size=(2, 6), tall=5)
        for cx in np.arange(back + 16, hx - 10, 24):
            p.slab(p.rect(cx, cx + 4, *sorted((s * hy, s * (hy - wt - 2)))), 5, z - 4, "alt", top="trim")
        # the mouth's pylons
        p.slab(p.rect(hx - 12, hx - 1, *sorted((s * hy, s * (hy - wt - 3)))), 2, z, "hull", rim="trim", bevel=True)
        p.slab(p.rect(hx - 9, hx - 4, *sorted((s * (hy - 2), s * (hy - wt)))), z, z + 4, "trim", top="alt")
    back_block(p, hx, hy, back, z)
    px = (back + hx) / 2.0
    for cy, hw in bays:
        lane = p.rect(back + 3, hx - 1, cy - hw, cy + hw)
        p.top(lane, "deck2", only=("deck", "dark2", "deck2"))
        for s in (1, -1):
            p.hazard(p.rect(back + 3, hx - 1, *sorted((cy + s * hw, cy + s * (hw - 1.6)))), 4)
            g = p.rect(back + 3, hx - 3, *sorted((cy + s * (hw - 3), cy + s * (hw - 5))))
            p.pit(g, 5, "dark2")
            p.top(g & (np.mod(np.floor(x + 400), 8) < 5), "glow2")
        d = np.hypot(x - px, y - cy)
        R = hw * 0.66
        ring_ = lane & (np.abs(d - R) < 1.0)
        p.top(ring_, "white" if style not in ("swarm",) else "trim")
        ang = np.arctan2(y - cy, x - px)
        p.top(lane & (np.abs(d - R * 0.8) < 1.6) & (np.abs(np.mod(ang / TAU * 8, 1) - 0.5) < 0.16), "trim")
        # clamps and service pits round the parked ship
        for s in (1, -1):
            for ox in (-0.45, 0.0, 0.45):
                cx = px + ox * (hx - back)
                q = p.rect(cx - 4, cx + 4, *sorted((cy + s * (hw - 7), cy + s * (hw - 11))))
                p.slab(q, 6, 10, "alt", top="trim")
                p.top(p.inset(q, 1), "dark")
        for ox in (-0.22, 0.22):
            q = p.rect(px + ox * (hx - back) - 5, px + ox * (hx - back) + 5, cy - 3, cy + 3)
            p.pit(q, 5, "dark2")
            p.top(q & (np.mod(np.floor(x), 2) == 0), "metal2")
        for cx in np.arange(back + 14, hx - 8, 14):
            ch = lane & (np.abs(np.abs(y - cy) - (x - cx) * 1.0) < 1.2) & (x - cx > 0) & (x - cx < 5)
            p.top(ch, "trim")
        p.lamps([(hx - 5, cy - hw + 4), (hx - 5, cy + hw - 4)], "lamp_green")
        p.anchor("bays", px, cy)
        p.anchor("bay_size", hw * 2.0, -(hx - back))
    for a_, b_ in zip(bays, bays[1:]):
        lo, hi = a_[0] + a_[1], b_[0] - b_[1]
        m = p.rect(back, hx - 8, min(lo, hi) - 1, max(lo, hi) + 1)
        p.slab(m, 6, 14, "alt", top="trim")
    for cx, cy, hs in pads:
        m = p.ngon(cx, cy, hs, 8, 0.39)
        p.slab(m, 6, 10, "dark", top="deck2", rim="trim")
        p.top(m & (np.abs(np.hypot(x - cx, y - cy) - hs * 0.62) < 0.9), "hazard")
        p.top(m & (np.abs(y - cy) < hs * 0.35) & (np.abs(np.abs(x - cx) - hs * 0.22) < 0.8), "white")
        p.top(m & (np.abs(x - cx) < hs * 0.22) & (np.abs(y - cy) < 0.8), "white")
        p.lamps([(cx + hs * 0.8 * math.cos(q), cy + hs * 0.8 * math.sin(q)) for q in (0.8, 2.4, 3.9, 5.5)], "lamp_green")
        p.anchor("pads", cx, cy)
    # freight and gear along the back wall
    for cy, hw in bays:
        p.boxes(back + 4, back + 14, cy - hw + 7, cy - hw * 0.45, 7, 2, 9, 4)
        p.greeble(p.rect(back + 4, back + 12, cy + hw * 0.4, cy + hw - 6), 8, size=(2, 5), tall=5)
    # the mouth: a glowing field sill
    sill = p.rect(hx - 4, hx, -hy + 8, hy - 8)
    p.slab(sill, 2, 7, "dark", top="glow2")
    p.top(sill & (np.abs(x - hx + 2) < 1), "tractor" if style != "swarm" else "glow")
    p.lamps([(hx - 6.5, hy - 5), (hx - 6.5, -hy + 5)], "lamp_red" if style == "swarm" else "lamp_green", True)
    for cx in np.arange(back + 18, hx - 12, 24):
        p.lamps([(cx, hy - 10.5), (cx, -hy + 10.5)])
    if style == "clans":
        for s in (1, -1):
            for cx in (back + 26, hx - 30):
                p.g[p.rect(cx - 5, cx + 5, *sorted((s * (hy - wt - 1), s * (hy - wt - 2.5)))), 9:z - 8] = p.c("war_red")
    elif style == "free_port":
        for i, cx in enumerate(np.arange(back + 14, hx - 18, 20)):
            m = p.rect(cx, cx + 12, hy - wt - 2.5, hy - wt - 0.5)
            p.g[m, 10:z - 7] = p.c(("umbra_seam", "cyan", "lamp_amber", "red_glow")[i % 4])
    p.windows(9, z - 6, 4, share=0.5)
    p.dirt(1.2)
    p.anchor("mouth", hx, 0)
    p.export(name)


def gantry(style, name, sy, k, wide):
    """A travelling crane spanning a dock, its trolley hung in the middle."""
    p = Piece(style, 26, sy, 20, k, 71)
    x, y = p.x, p.y
    hy = sy / 2.0
    for s in (1, -1):
        p.slab((np.abs(x - s * 6) < 2.2) & (np.abs(y) < hy), 6, 11, "trim", top="trim")
        p.top((np.abs(x - s * 6) < 0.6) & (np.abs(y) < hy) & (np.mod(np.floor(y), 6) < 4), "dark")
        p.slab(p.rect(-11, 11, *sorted((s * hy, s * (hy - 9)))), 2, 13, "alt" if style != "swarm" else "hull", rim="trim2", bevel=True)
        p.lamps([(0, s * (hy - 4))], "lamp_amber", True)
    lace = np.abs(np.abs(np.mod(y + 400, 14) - 7) * 1.2 - (x + 4.2)) < 0.9
    p.slab(lace & (np.abs(x) < 4.5) & (np.abs(y) < hy), 7, 9, "metal")
    for cy in ((0,) if not wide else (-hy * 0.45, hy * 0.35)):
        m = p.rect(-9, 9, cy - 8, cy + 8)
        p.slab(m, 9, 15, "hull", rim="trim", bevel=True)
        p.slab(p.rect(-5, 5, cy - 4, cy + 4), 15, 18, "dark", top="metal2")
        p.slab(p.rect(-9, -5, cy - 5, cy + 5), 9, 13, "glass")
        p.slab(p.rect(-2.5, 2.5, cy - 2.5, cy + 2.5), 0, 9, "dark")
        p.hazard(p.rim(m, 1))
    p.dirt(1.5)
    p.export(name)


def gate(style):
    """One leaf of a dock's blast gate. Three a side stand across the mouth
    and slide into each other behind its pylon."""
    p = Piece(style, 9, 27, 24, XS_K, 75)
    x, y = p.x, p.y
    m = (np.abs(x) < 3.5) & (np.abs(y) < 13)
    p.slab(m, 0, 20, "hull", rim="trim", bevel=True)
    for z in range(3, 17, 5):
        p.g[p.rim(m) & (np.abs(y) < 11), z:z + 2] = p.c("dark")
    for cy in (-9, 0, 9):
        p.slab((np.abs(x) < 4.5) & (np.abs(y - cy) < 1.6), 0, 18, "alt" if style != "swarm" else "trim", top="trim")
    p.g[p.rim(m) & (np.abs(y) < 11), 11:13] = p.c("glow2")
    p.top(m & (np.abs(x) < 1) & (np.mod(np.floor(y + 40), 4) < 2), "hazard")
    p.dirt(1.5)
    p.export("gate")


def pads(style):
    p = Piece(style, 159, 170, 54, XS_K, 61)
    x, y = p.x, p.y
    out = (np.abs(x) < 79) & (np.abs(y) < 84) & (np.abs(x) + np.abs(y) < 146)
    p.slab(p.inset(out, 4), 0, 4, "dark2")
    p.slab(out, 3, 8, "dark", top="deck", rim="trim")
    p.plates(p.inset(out, 2), 15, 12, "deck2", "dark2", 0.4)
    # a cross of taxiways with a light gutter
    for m in (p.rect(-50, 78, -5, 5), p.rect(-8, 14, -80, 80)):
        p.top(m & p.inset(out, 2), "deck2")
    g = p.rect(-48, 77, -1.5, 1.5)
    p.pit(g, 6, "dark2")
    p.top(g & (np.mod(np.floor(x + 400), 8) < 5), "glow")
    for cx, cy in ((-27, -39), (39, -39), (-27, 39), (39, 39)):
        m = p.ngon(cx, cy, 21, 8, TAU / 16)
        p.slab(m, 5, 13, "hull", rim="trim", bevel=True)
        q = p.ngon(cx, cy, 18, 8, TAU / 16)
        p.top(q, "deck2")
        d = np.hypot(x - cx, y - cy)
        p.top(q & (np.abs(d - 14) < 1), "hazard")
        p.top(q & (np.abs(x - cx) < 6) & (np.abs(y - cy) < 0.9), "white")
        p.top(q & (np.abs(np.abs(x - cx) - 5) < 1) & (np.abs(y - cy) < 6), "white")
        p.lamps([(cx + 18.5 * math.cos(k * TAU / 8 + 0.39), cy + 18.5 * math.sin(k * TAU / 8 + 0.39)) for k in range(8)], "lamp_red" if style == "swarm" else "lamp_green")
        p.anchor("pads", cx, cy)
        s = 1 if cy > 0 else -1
        p.slab(p.rect(cx - 9, cx + 9, *sorted((s * 64, s * 80))), 7, 20, "hull", rim="trim", bevel=True)
        p.greeble(p.rect(cx - 8, cx + 8, *sorted((s * 65, s * 79))), 12, size=(2, 6), tall=5)
        p.pipe([(cx + 12, s * 72), (cx + 12, s * 58)], 8, "copper", 1.2)
        p.boxes(cx - 25, cx - 12, *sorted((s * 65, s * 80)), 8, 2, 9, 4)
    # control tower and sheds at the back
    if style == "swarm":
        p.dome(-64, 0, 16, 4, 34, "hull", 10, "trim")
        p.top(p.disc(-64, 0, 4), "glow")
        for s in (1, -1):
            p.dome(-65, s * 34, 11, 4, 18, "alt", 8, "trim")
    else:
        p.slab(p.rect(-78, -52, -26, 26), 7, 18, "hull", rim="trim", bevel=True)
        p.plates(p.rect(-76, -54, -24, 24), 9, 8)
        p.slab(p.ngon(-65, 0, 9, 8), 18, 34, "alt", rim="trim2")
        p.slab(p.ngon(-65, 0, 12, 8), 34, 42, "hull", rim="trim", bevel=True)
        p.g[p.rim(p.ngon(-65, 0, 12, 8)), 36:39] = p.c("lit")
        p.greeble(p.ngon(-65, 0, 9, 8), 8, size=(2, 5), tall=4)
        p.greeble(p.rect(-76, -54, 12, 25) | p.rect(-76, -54, -25, -12), 24, size=(2, 6), tall=5)
        p.dish(-66, 19, 6)
        p.mast(-65, 6, 10)
    p.greeble(p.inset(out, 3) & (p.h() == 8) & (np.abs(y) > 8) & (np.abs(x - 3) > 13), 60, size=(2, 5), tall=3)
    p.windows(9, 40, 4, share=0.5)
    e = [(77, 0.0), (77, 60), (77, -60)]
    p.lamps([(75, 20), (75, -20)], "lamp_red" if style == "swarm" else "lamp_green", True)
    p.dirt(1.2)
    p.anchor("mouth", 79, 0)
    p.export("pads")


def arm(style):
    p = Piece(style, 236, 76, 46, XS_K, 81)
    x, y = p.x, p.y
    ay = np.abs(y)
    hx = 118
    if style == "swarm":
        w = np.interp(x, [-118, -60, 60, 100, 118], [18, 12, 10, 16, 6]) + 2 * np.cos(x / 5.0)
        z = np.arange(p.sz)[None, None, :]
        p.g[(ay < w)[:, :, None] & (z < (6 + 22 * np.sqrt(np.clip(1 - (y / w) ** 2, 0, 1)))[:, :, None])] = p.c("hull")
        p.top((np.mod(x, 16) < 3) & (ay < w), "trim")
        p.top((ay < 1.4) & (np.mod(x, 16) > 4), "glow")
        for s in (1, -1):
            t = np.clip((x - 70) / 46.0, 0, 1)
            c = 14 + 22 * np.sin(t * math.pi * 0.62)
            m = (np.abs(y * s - c) < 5.5 * (1 - t * 0.75)) & (x > 68) & (x < 117)
            p.slab(m, 5, 18, "trim", top="alt")
            p.top(m & (np.abs(y * s - c) < 1), "glow2")
            for k in range(6):
                sp = (np.abs(x + 96 - k * 27 - (y * s - 10) * 0.6) < np.interp(y * s, [10, 26], [3, 0.6])) & (y * s > 10) & (y * s < 26)
                p.slab(sp, 6, 14, "trim")
    else:
        for s in (1, -1):
            p.slab((np.abs(y - s * 17) < 2.2) & (x < 98), 3, 9, "dark", top="trim2")
            zig = np.abs(np.mod(x, 20) - 10) * 1.2
            p.slab((np.abs(y * s - 4.5 - zig) < 1.3) & (y * s > 4) & (y * s < 17) & (x < 98), 4, 7, "metal2")
        p.slab((ay < 19) & (np.mod(x + 118, 39) < 6) & (x < 98), 2, 13, "alt", top="trim")
        p.slab((ay < 9) & (x < 104), 4, 14, "hull")
        p.tube_x(-118, 104, 0, 13, 8.8, "hull", True)
        p.plates((ay < 8) & (x < 104), 16, 6)
        p.top((ay < 1.5) & (np.mod(x, 13) > 3) & (x < 100), "dim")
        p.pipe([(-118, 13), (96, 13)], 8, "copper", 1.2)
        p.pipe([(-118, -13), (96, -13)], 8, "pipe", 1.4)
        p.slab(p.rect(-118, -94, -24, 24), 3, 26, "hull", rim="trim", bevel=True)
        p.plates(p.rect(-116, -96, -22, 22), 8, 8)
        p.greeble(p.rect(-116, -96, -22, 22), 22, size=(2, 6), tall=6)
        for cx in (-56, -17, 22):
            s = 1 if cx != -17 else -1
            p.slab(p.rect(cx - 10, cx + 10, *sorted((s * 19, s * 31))), 5, 14, "alt", rim="trim", bevel=True)
            p.greeble(p.rect(cx - 9, cx + 9, *sorted((s * 20, s * 30))), 12, size=(2, 5), tall=6)
        # clamp head: a crossbar with padded jaws
        p.slab(p.rect(92, 112, -37, 37), 2, 18, "hull", rim="trim", bevel=True)
        p.plates(p.rect(94, 110, -35, 35), 8, 8)
        for s in (1, -1):
            p.slab(p.rect(100, 117, *sorted((s * 37, s * 23))), 2, 24, "alt", rim="trim", bevel=True)
            p.hazard(p.rect(112, 118, *sorted((s * 36, s * 24))))
            p.slab(p.disc(101, s * 14, 6), 17, 23, "dark", top="metal2")
            p.top(p.disc(101, s * 14, 3.5), "tractor")
        p.slab(p.ngon(100, 0, 8, 8, 0.39), 17, 27, "alt", rim="trim2", bevel=True)
        p.g[p.rim(p.ngon(100, 0, 8, 8, 0.39)), 21:24] = p.c("lit")
        p.mast(98, 3, 12)
    p.windows(6, 24, 4, share=0.55)
    p.lamps([(-78, 18), (-39, -18), (0, 18), (39, -18), (78, 18)])
    p.lamps([(108, 31), (108, -31)], "lamp_red", True)
    p.dirt()
    p.anchor("mouth", hx, 0)
    p.export("arm")


def build(style, only):
    hw = 66 / WU
    jobs = {
        "ring_a": lambda: ring(style, "a"), "ring_b": lambda: ring(style, "b"), "ring_c": lambda: ring(style, "c"),
        "spoke": lambda: spoke(style), "core": lambda: core(style), "halo": lambda: halo(style), "tower": lambda: tower(style),
        "hangar_m": lambda: hangar(style, "hangar_m", 177, 162, XS_K, [(-34.5, hw - 1), (34.5, hw - 1)], (), 34, 51, "L"),
        "hangar_xl": lambda: hangar(style, "hangar_xl", 308, 250, XL_K, [(-23.5, 78)], ((36, 90, 16), (104, 90, 16)), 32, 55, "XL"),
        "gantry_m": lambda: gantry(style, "gantry_m", 162, XS_K, False), "gantry_xl": lambda: gantry(style, "gantry_xl", 250, XL_K, True),
        "gate": lambda: gate(style), "pads": lambda: pads(style), "arm": lambda: arm(style),
    }
    for n, fn in jobs.items():
        if not only or n in only:
            fn()


if __name__ == "__main__":
    V.write_palette()
    args = sys.argv[1:]
    styles = [a for a in args if a in LOOKS] or list(LOOKS)
    for s_ in styles:
        build(s_, [a for a in args if a not in LOOKS])
