"""Great stations with walls: raises the flat body station_bodies.py lays out.

    python3 art/voxel/pipeline/station_walls.py [shape ...]

The plan stays exactly as station_bodies.py has it (docks, avenues, tower,
collisions and the inside all hang on it). This stands every block of it on
storeys of lit windows, lays terraces under them, and gives the hull a deep
keel with decks of rooms, so a station reads from the side like the casino
(casino_out.py) and the motherships.

Nothing may hide what the game draws over the body (docks, avenues with their
trams, the tower's podium, the tube): `sight()` works out how high each column
may go, seen from the south at the camera's own angle.

Writes the same tiles, vx_xs_<shape>_body_<i>, and the shape's entry in
station_shapes.gd, with "keel": how far the hull reaches below the deck's zero.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import station_bodies as S  # noqa: E402
import voxlib as V  # noqa: E402

U, DECK, PODIUM = S.U, S.DECK, S.PODIUM
TAN = 0.55              # the camera's angle by a station (game.gd play_angle)
DEPTH = {"": 52}        # voxels of hull below the old one
TOP = 104               # the tallest a roof may stand over the deck

# wall, pier, band, roof edge, terrace floor, lit panes, dark pane
# plant: what stands along a terrace; rib: uprights down the hull
WALLS = {
    "concord": dict(walls=("ivory", "ivory2", "ivory"), pier="ivory2", band="gold2", rim="gold", floor="ter_conc2", dark="glass", terrace=("ivory2", "ivory", "ivory"),
                    walk="fabric_oat2", lit=("window", "lamp_amber", "window", "window_dim", "window"), share=0.62, step=6, col=5, keel="ivory2", under="gunmetal", plant="trees", dome="teal_glow_dim"),
    "free_port": dict(walls=("corv_navy", "corv_navy2", "umbra_black"), pier="corv_navy2", band="corv_gold2", rim="corv_gold", floor="war_gun2", dark="glass", terrace=("corv_navy2", "corv_navy", "umbra_black"),
                      walk="fabric_oat2", lit=("window", "lamp_amber", "window", "umbra_seam", "window_dim", "window"), share=0.62, step=6, col=5, keel="corv_navy2", under="gunmetal", plant="trees", dome="cyan_dim"),
    "colony": dict(walls=("white", "white2", "steel"), pier="white2", band="orange2", rim="orange", floor="hdeck2", dark="glass", terrace=("white2", "white", "white2"),
                   walk="hdeck3", lit=("window", "lamp_amber", "window", "window_dim"), share=0.55, step=6, col=6, keel="white2", under="gunmetal", plant="trees", dome="cyan_dim"),
    "clans": dict(walls=("rusty", "olive", "opt_iron", "olive2"), pier="opt_iron2", band="ochre2", rim="ochre", floor="opt_iron2", dark="dark", terrace=("olive2", "rusty", "olive"),
                  walk="opt_iron", lit=("lamp_amber", "window", "window_dim", "lamp_amber", "ember"), share=0.46, step=7, col=7, keel="rusty", under="opt_iron2", plant="tanks", dome="ember"),
    "swarm": dict(walls=("umbra_black", "red_dark", "umbra_black"), pier="umbra_black", band="red_dark", rim="red", floor="red_dark", dark="dark", terrace=("umbra_black", "red_dark", "umbra_black"),
                  walk="umbra_black", lit=("red_glow", "red_glow_dim", "red_glow_dim"), share=0.42, step=9, col=9, keel="umbra_black", under="dark", plant="spines", dome="red_glow", hive=True),
}


def share_of(W, share):
    return W["share"] if share is None else share


def facade(p, g, W, mask, z0, z1, share=None, wall="ivory"):
    """Storeys of windows on the outer wall of mask."""
    if z1 - z0 < 3:
        return
    e = p.rim(mask)
    step, col = W["step"], W["col"]
    if W.get("hive"):                                # cells that glow between ribs of bone, no panes
        run = p.x + p.y + 4000
        g[e, z0:z1] = p.c(wall)
        for z in range(z0, z1):
            n = (z - z0) // step
            u = np.mod(run + n % 2 * col / 2.0, col) - col / 2.0
            v = (z - z0) % step - step / 2.0
            c = np.floor((run + n % 2 * col / 2.0) / col)
            h = (np.sin(c * 12.9898 + n * 78.233 + z0 * 1.7) * 43758.5453) % 1
            cell = e & (np.abs(u) + np.abs(v) * 0.7 < 3.1)
            g[cell, z] = p.c(W["dark"])
            g[cell & (h < share_of(W, share)), z] = p.c("red_glow_dim")
            g[cell & (h < share_of(W, share) * 0.5) & (np.abs(u) + np.abs(v) * 0.7 < 2), z] = p.c("red_glow")
        g[e & (np.mod(run, 36) < 2.2), z0:z1] = p.c("ivory2")
        g[e, z1 - 1] = p.c(W["band"])
        return
    run = p.x + p.y + 4000
    c = np.floor(run / col).astype(int)
    pane = np.mod(run, col) >= 1.4
    lit = [p.c(q) for q in W["lit"]]
    share = W["share"] if share is None else share
    g[e, z0:z1] = p.c(wall)
    for n, z in enumerate(range(z0 + 1, z1 - 3, step)):
        h = (np.sin(c * 12.9898 + n * 78.233 + z0 * 1.7) * 43758.5453) % 1
        g[e & pane, z:z + 4] = p.c(W["dark"])
        for i, q in enumerate(lit):
            g[e & pane & (h < share) & (np.floor(h / share * len(lit)) == i), z:z + 4] = q
        g[e, z + 4] = p.c(W["band"] if n % 3 == 2 else W["pier"])


def sight(p, m, keep):
    """How high above the deck each column may stand without covering anything
    in keep that lies north of it."""
    n = keep.shape[1]
    cap = np.full(keep.shape, 999.0)
    run = np.full(keep.shape[0], 1e9)
    for j in range(n - 1, -1, -1):              # from north to south
        run = np.where(keep[:, j], 0, run + 1)
        cap[:, j] = run / TAN
    return cap


def RISE_AT(p, i0, j0, a, b):
    """How far the block under a footprint stands over the main deck."""
    lab = S.cells(p)[i0 + a // 2, j0 + b // 2]
    return S.RISE[p.shape][int(lab) % 8] if p.shape in S.RISE else 0


class Tall:
    def __init__(self, shape):
        self.p, self.m, self.trams = S.body(shape)
        p = self.p
        self.W = WALLS[p.st]
        self.K = DEPTH.get(shape, DEPTH[""])
        self.old = p.g.copy()
        self.h0 = p.h().copy()
        self.x, self.y, self.X, self.Y = p.x, p.y, p.X, p.Y
        self.rng = np.random.default_rng(p.d["seed"] + 100)
        self.sz = self.K + DECK + TOP + 50
        self.g = np.zeros(p.g.shape[:2] + (self.sz,), np.uint8)
        self.c = p.c

    def facade(self, mask, z0, z1, share=None, wall="ivory"):
        facade(self.p, self.g, self.W, mask, z0, z1, share, wall)

    def solid(self, mask, z0, z1, wall, rim=None, floor=None, share=None):
        self.g[mask, z0:z1] = self.c(wall)
        self.facade(mask, z0, z1 - 1, share, wall)
        if floor:
            self.g[mask, z1 - 1] = self.c(floor)
        self.g[self.p.rim(mask), z1 - 1] = self.c(rim or self.W["rim"])

    # ------------------------------------------------------------- hull
    def hull(self):
        """The old body lifted onto a deep keel: decks of rooms down its side."""
        p, m, K, W = self.p, self.m, self.K, self.W
        self.g[:, :, K:K + self.old.shape[2]] = self.old
        lay = [(0, 12, 16, W["under"]), (10, 26, 9, W["keel"]), (24, K - 8, 3, W["keel"]), (K - 10, K + DECK - 5, 0, W["keel"])]
        for z0, z1, inn, mat in lay:
            q = p.inset(m, inn) if inn else m
            self.g[q, z0:z1] = self.c("dark2")
            self.facade(q, z0, z1, 0.25 if mat == W["under"] else 0.62, mat)
            self.g[p.rim(q), z1 - 1] = self.c("trim")
        self.g[p.rim(m), K + DECK - 5] = self.c("glow")
        # buttresses down the wall, every so often
        e = p.rim(m)
        rib = e & (np.mod(self.x + self.y + 4000, 60) < 4)
        self.g[rib, 24:K + DECK] = self.c("trim2")

    # ----------------------------------------------------------- the town
    def town(self):
        p, K, W = self.p, self.K, self.W
        old, h0 = self.old, self.h0
        keep = self.keep()
        cap = self.cap = sight(p, self.m, keep)
        blocks = []                              # footprints in voxels, from the packing
        for kind, i, X, Y, a, b in p.placed:
            cx, cy = p.vox(X, Y)
            i0, j0 = int(round(cx + p.m.cx - a / U / 2)), int(round(cy + p.m.cy - b / U / 2))
            blocks.append((i0, j0, int(round(a / U)), int(round(b / U)), kind))
        for i0, j0, a, b in p.small:
            blocks.append((i0, j0, a, b, "s"))
        want = self.want()
        row = self.crescent(keep)
        near = ~p.inset(~row, 3)
        for i0, j0, a, b, kind in blocks:        # make room for the long terrace
            s = np.s_[i0:i0 + a, j0:j0 + b]
            if near[s].any():
                z = K + DECK + RISE_AT(p, i0, j0, a, b)
                self.g[s][:, :, z:] = 0
                top = self.g[s][:, :, z - 1]
                top[top > 0] = self.c("deck")
        blocks = [q for q in blocks if not near[q[0]:q[0] + q[2], q[1]:q[1] + q[3]].any()]
        self.terrace(row)
        for i0, j0, a, b, kind in sorted(blocks, key=lambda q: -q[1]):
            s = np.s_[i0:i0 + a, j0:j0 + b]
            if kind == "d":                      # a dry dock lies open on its deck
                continue
            cont = old[s]
            z0 = DECK + S.RISE.get(p.shape, (0,))[0]
            base = int(np.min(h0[max(i0 - 2, 0):i0 + a + 2, max(j0 - 2, 0):j0 + b + 2]))
            base = max(base, DECK)
            tall = int(np.max(h0[s])) - base
            lim = float(np.min(cap[s])) - tall - (base - DECK)
            w = float(want[s].mean()) * self.rng.uniform(0.7, 1.25)
            if kind == "s":
                w *= 0.8 if a * b > 110 else 0.45
            t = int(min(lim, w, TOP - tall) // W["step"]) * W["step"]
            if t < W["step"]:
                continue
            box = np.zeros(self.m.shape, bool)
            box[s] = True
            # what stood here goes up on the roof
            top = cont[:, :, base:base + tall + 1].copy()
            self.g[s][:, :, K + base:] = 0
            wall = W["walls"][int(self.rng.integers(len(W["walls"])))]
            z = K + base
            done = 0
            foot = box
            # a wide foot, and a setback on tall ones
            if t >= 30 and min(a, b) > 20:
                lo = int(t * self.rng.uniform(0.45, 0.65)) // W["step"] * W["step"]
                self.solid(foot, z, z + lo + 1, wall, floor=W["floor"])
                self.green(p.rim(foot, 3) & ~p.rim(foot, 1), z + lo + 1)
                foot = p.inset(foot, 4)
                done = lo + 1
            self.solid(foot, z + done, z + t + 1, wall, floor="alt")
            r = p.inset(foot, 1)
            ri, rj = np.nonzero(r)
            n = min(top.shape[2], self.sz - (z + t + 1))
            col = top[ri - i0, rj - j0, :n]
            dst = self.g[ri, rj, z + t + 1:z + t + 1 + n]
            dst[col > 0] = col[col > 0]
            self.g[ri, rj, z + t + 1:z + t + 1 + n] = dst

    # ------------------------------------------------------ the long terrace
    def crescent(self, keep):
        """A street of houses that follows the shell's back wall, where no dock is."""
        p = self.p
        X, Y = self.X, self.Y
        if p.shape != "concord":
            return self.back_street(keep)
        t = np.mod(np.degrees(np.arctan2(Y, X)) - 45, 360) / 360.0
        self.back = 300 + 320 * t - np.hypot(X, Y)
        self.back = np.minimum(self.back, (700 - X - Y) / 1.414)
        wide = ~p.inset(~keep, 5)
        for kind, i, x, y, a, b in p.placed:     # the landmarks stay: the inside has them too
            if kind in "de":
                wide |= p.box(x - a / 2 - 12, x + a / 2 + 12, y - b / 2 - 12, y + b / 2 + 12)
        return p.inset(self.m, 5) & (self.back > 14) & (self.back < 112) & (Y < -120) & ~wide

    def back_street(self, keep):
        """The same along the far edge of any other shape."""
        p = self.p
        depth = np.zeros(self.m.shape)
        q = np.pad(self.m, 1)
        for k in range(50):                          # in from the edge, by turns square and diamond
            r = q.copy()
            for ax in (0, 1):
                r &= np.roll(q, 1, ax) & np.roll(q, -1, ax)
            if k % 2:
                for a in (1, -1):
                    for b in (1, -1):
                        r &= np.roll(np.roll(q, a, 0), b, 1)
            q = r
            depth += q[1:-1, 1:-1]
        self.back = depth * U
        run = np.zeros(self.m.shape[0])
        far = np.zeros(self.m.shape)
        for j in range(self.m.shape[1] - 1, -1, -1):
            run = np.where(self.m[:, j], run + 1, 0)
            far[:, j] = run * U
        wide = ~p.inset(~keep, 5)
        for kind, i, x, y, a, b in p.placed:
            if kind in "defghij":
                wide |= p.box(x - a / 2 - 10, x + a / 2 + 10, y - b / 2 - 10, y + b / 2 + 10)
        row = (self.back > 14) & (self.back < 100) & (far < 175) & ~wide
        # the gaps make separate houses of it
        self.part = np.zeros(row.shape, int)
        n = 0
        for i, j in np.argwhere(row)[::7]:
            if self.part[i, j]:
                continue
            n += 1
            todo = [(i, j)]
            self.part[i, j] = n
            size = 0
            while todo:
                a, b = todo.pop()
                size += 1
                for c, d in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                    if row[c, d] and not self.part[c, d]:
                        self.part[c, d] = n
                        todo.append((c, d))
            if size < 900:
                self.part[self.part == n] = 0
                row &= ~((self.part == 0) & (self.back < 0))
        return self.part > 0

    def terrace(self, row):
        """It climbs in steps toward the middle of each stretch, gardens on every one."""
        p, K, W = self.p, self.K, self.W
        self.g[row, K + DECK:] = 0
        if p.shape == "concord":
            stretches = [row & (self.X > lo) & (self.X < hi) for lo, hi in ((-900, 0), (0, 900))]
        else:
            stretches = [self.part == n for n in range(1, int(self.part.max()) + 1) if (self.part == n).any()]
        crown = min(stretches, key=lambda q: self.Y[q].min() if q.sum() >= 1500 else 1e9)     # the farthest carries the name
        if p.shape == "clans":                        # a dock stands before the farthest: the old warship's bow has room
            crown = min(stretches, key=lambda q: self.X[q].min())
        most = max([q.sum() for q in stretches] + [0])
        for part in stretches:
            if part.sum() < 500:
                continue
            if p.shape == "concord":
                a = np.degrees(np.arctan2(self.Y, self.X))
                big = self.X[part].max() > 0
            else:
                a = self.X
                big = part.sum() == most
            a0, a1 = a[part].min(), a[part].max()
            off = np.abs(a - (a0 + a1) / 2) / max((a1 - a0) / 2, 1)
            steps = ((14, 112, 1.1, 24), (14, 98, .84, 48), (14, 86, .64, 72), (14, 74, .52, 96)) if big else ((14, 112, 1.1, 24), (14, 98, .74, 42), (14, 84, .46, 66))
            z = K + DECK - 1
            for n, (d0, d1, wide, top) in enumerate(steps):
                q = part & (self.back > d0) & (self.back < d1) & (off < wide)
                q &= self.cap > top + 4                  # low enough before the north dock to show its bays
                z1 = K + DECK + top + 1
                self.solid(q, z, z1, W["terrace"][n % 3], floor=W["walk"])
                nxt = steps[n + 1] if n + 1 < len(steps) else None
                open_ = p.inset(q, 2)
                if nxt:
                    open_ = open_ & ~((self.back < nxt[1] + 5) & (off < nxt[2] + .03))
                    self.green(open_, z1)
                else:
                    self.g[open_ & (np.abs(self.back - 44) < 9) & (np.mod(self.x, 16) < 10), z1 - 1] = self.c("red_glow_dim" if W.get("hive") else "window_dim")
                    if not q.any():
                        continue
                    for cx, cy in self.along_roof(q, a0, a1):    # low glass domes along the roof
                        d = np.hypot(self.x - cx, self.y - cy)
                        if q[d < 9].all() and (d < 9).any():
                            for u in range(6):
                                self.g[d < 9 * math.sqrt(max(1 - (u / 6.0) ** 2, 0)), z1 + u] = self.c(W["band"] if u % 3 == 0 else W["dome"])
                    if part is crown if p.shape != "concord" else big:       # the name stands on the highest roof
                        # just behind the roof's far corner, so it covers none of the building
                        x0, y0 = self.on_shell((a0 + a1) / 2 - (a1 - a0) / 2 * wide, 0) if p.shape == "concord" else (self.X[q].min(), self.Y[q].min() - 14)
                        self.sign_spot = [round(max(x0 + 105, 340.0) if p.shape == "concord" else float(self.X[q].mean()) + {"colony_b": 55, "clans": -25}.get(p.shape, 0), 1), round(y0 - 6, 1), round((z1 - K - LEG - 8) * U, 1)]
                z = z1 - 1

    def along_roof(self, q, a0, a1):
        if self.p.shape == "concord":
            return [self.p.vox(*self.on_shell(k, 46)) for k in np.arange(a0 + 6, a1 - 4, 9)]
        out = []
        for x in np.arange(self.X[q].min() + 40, self.X[q].max() - 20, 72):
            s = q & (np.abs(self.X - x) < 3)
            if s.any():
                out.append(self.p.vox(x, float(self.Y[s].mean())))
        return out

    @staticmethod
    def on_shell(deg, back):
        """The point so far in from the shell's back wall, on a bearing."""
        r = 300 + 320 * ((deg - 45) % 360 / 360.0) - back
        return r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg))

    def parks(self):
        """Lawns and trees on the open deck, clear of the avenues."""
        p, K = self.p, self.K
        h = p.m.heights() if False else np.where(self.g.any(2), self.sz - np.argmax(self.g[:, :, ::-1] > 0, axis=2), 0)
        flat = p.inset(self.m, 9) & (h >= K + DECK) & (h <= K + DECK + 10) & ~self.avenues
        i, j = np.nonzero(flat)
        ok = np.isin(self.g[i, j, h[i, j] - 1], [self.c(q) for q in ("deck", "deck2", "dark2")])
        flat[:] = False
        flat[i[ok], j[ok]] = True
        flat = p.inset(flat, 1)
        for k in range(9 if self.W["plant"] == "trees" else 0):      # ponds in the widest lawns
            q = np.argwhere(p.inset(flat, 13))
            if not len(q):
                break
            i, j = q[self.rng.integers(len(q))]
            d = np.hypot((self.x - self.x[i, j]) / 1.25, self.y - self.y[i, j])
            z = int(h[i, j])
            edge = (d < 11) & (h == z)
            self.g[edge, z - 1:z + 1] = self.c("ivory")
            self.g[edge & (d < 9), z] = 0
            self.g[edge & (d < 9), z - 1] = self.c("liq_lit")
            self.g[d < 1.5, z:z + 5] = self.c("ivory2")
            flat &= d > 13
        for z in np.unique(h[flat]):
            q = flat & (h == z)
            self.green(q, int(z))
            if self.W["plant"] == "trees":
                self.g[q & (np.mod(self.x + self.y, 23) < 2), z - 1] = self.c("fabric_oat2")

    def green(self, mask, z):
        """What stands along a terrace: hedges and small trees, or the style's own."""
        plant = self.W["plant"]
        if plant != "trees":
            q = np.argwhere(self.p.inset(mask, 1))
            for k in range(len(q) // (150 if plant == "tanks" else 90)):
                i, j = q[self.rng.integers(len(q))]
                d = np.hypot(self.x - self.x[i, j], self.y - self.y[i, j])
                if plant == "tanks":
                    if k % 3 == 0:
                        self.g[(d < 4) & mask, z:z + 9] = self.c(("rusty", "ochre2", "olive")[k // 3 % 3])
                        self.g[(d < 4) & mask, z + 8] = self.c("ochre")
                    else:
                        s = np.s_[i:i + 9, j:j + 4]
                        m = np.zeros(mask.shape, bool)
                        m[s] = True
                        self.g[m & mask, z:z + 4 * (1 + k % 2)] = self.c(self.p.L["box"][k % len(self.p.L["box"])])
                else:
                    tall = int(self.rng.integers(6, 15))
                    for u in range(tall):
                        self.g[(d < 2.6 * (1 - u / tall)) & mask, z + u] = self.c("ivory2" if k % 4 else "red_glow_dim")
            return
        self.g[mask, z - 1] = self.c("leaf1")
        q = np.argwhere(mask)
        for k in range(len(q) // 26):
            i, j = q[self.rng.integers(len(q))]
            r = self.rng.uniform(1.6, 2.6)
            d = np.hypot(self.x - self.x[i, j], self.y - self.y[i, j])
            for q2 in range(3):
                self.g[(d < r - q2 * 0.7) & (self.g[:, :, z - 1 + q2] > 0), z + q2] = self.c(("leaf1", "leaf3", "leaf2")[k % 3])

    def keep(self):
        """What must stay in sight: avenues, podium, docks, dry docks, tube."""
        p = self.p
        tx, ty = p.d["tower"]
        k = p.wdisc(tx, ty, 158)
        self.avenues = k.copy()
        for pts, (deg, x, y), w in zip(self.trams, p.d["docks"], S.DOCK_W):
            for (ax, ay), (bx, by) in zip([(tx, ty)] + pts[1:], pts[1:] + [(x, y)]):
                L = max(math.hypot(bx - ax, by - ay), 1.0)
                u = ((p.X - ax) * (bx - ax) + (p.Y - ay) * (by - ay)) / L
                v = (-(p.X - ax) * (by - ay) + (p.Y - ay) * (bx - ax)) / L
                k |= (u > -9) & (u < L + 9) & (np.abs(v) < 20)
            u, v = p.along(x, y, deg)
            back = math.sin(math.radians(deg)) < -0.3      # the body is drawn in front: its rear offices may be hidden
            k |= (u > ((70 if w == S.DOCK_W[1] else 10) if back else -20)) & (np.abs(v) < w + 12)
        self.avenues |= k
        for x, y, r in self.tube():
            k |= p.wdisc(x, y, r)
        return k

    def tube(self):
        import re
        key = {"concord": "concord_prime"}.get(self.p.shape)
        if not key:
            return []
        t = open(os.path.join(V.REPO, "godot", "src", "stations", "tube_plans.gd")).read()
        pl = re.search(r'"' + key + r'": \{.*?"at": (\[[^\]]*\]).*?"line": (\[\[.*?\]\])', t, re.S)
        at, line = json.loads(pl.group(1)), json.loads(pl.group(2))
        return [(at[0] + q[0] * 2.2, at[1] + q[1] * 2.2 + 10, 20) for q in line[::4]]

    def want(self):
        """How high the town would like to be: a crown behind the tower that
        falls away along the shell."""
        X, Y = self.X, self.Y
        tx, ty = self.p.d["tower"]
        r = np.hypot((X - tx) / 1.1, (Y - ty))
        north = np.clip((ty - Y) / 380.0, -1, 1)
        return np.clip(46 + 50 * north, 14, 96) * np.clip(1.25 - r / 900.0, 0.4, 1)

    def finish(self):
        p = self.p
        p.g = p.m.g = self.g
        zs = np.nonzero(self.g.any(axis=(0, 1)))[0]
        p.g = p.m.g = self.g[:, :, :int(zs.max()) + 2]
        p.sz = p.m.sz = p.g.shape[2]
        return p


def build(shape):
    t = Tall(shape)
    t.hull()
    t.town()
    t.parks()
    return t


# --------------------------------------------------------------- the name

FONT = {"A": "010,101,111,101,101", "B": "110,101,110,101,110", "C": "111,100,100,100,111", "D": "110,101,101,101,110", "E": "111,100,110,100,111",
        "F": "111,100,110,100,100", "G": "1111,1000,1011,1001,1111", "H": "101,101,111,101,101", "I": "1,1,1,1,1", "J": "001,001,001,101,111",
        "K": "101,101,110,101,101", "L": "100,100,100,100,111", "M": "10001,11011,10101,10001,10001", "N": "1001,1101,1011,1001,1001",
        "O": "111,101,101,101,111", "P": "111,101,111,100,100", "Q": "1110,1010,1010,1110,0001", "R": "111,101,110,101,101", "S": "111,100,111,001,111",
        "T": "111,010,010,010,010", "U": "101,101,101,101,111", "V": "101,101,101,101,010", "W": "10001,10001,10101,11011,10001", "X": "101,101,010,101,101",
        "Y": "101,101,010,010,010", "Z": "111,001,010,100,111", "'": "1,1,0,0,0", "-": "00,00,11,00,00", " ": "0,0,0,0,0"}
# station: (style, the lines of its name)
SIGNS = {"concord_prime": ("concord", ("CONCORD", "PRIME")), "ember": ("concord", ("EMBER", "VERGE")), "glacier": ("concord", ("GLACIER", "DRIFT")),
         "aurora": ("concord", ("AURORA", "EXPANSE")), "highbank": ("concord", ("HIGHBANK",)), "free_port": ("free_port", ("CENTRAL", "FREE PORT")),
         "clan_hold": ("clans", ("CLAN", "HOLD")), "anvil": ("clans", ("ANVIL",)), "cinder": ("clans", ("CINDER",)), "ironwake": ("clans", ("IRONWAKE",)),
         "foundry": ("clans", ("FOUNDRY",)), "vharr_hive": ("swarm", ("VHARR", "HIVE")), "keth": ("swarm", ("KETH",)), "silith": ("swarm", ("SILITH",)),
         "broodfall": ("swarm", ("BROODFALL",)), "vharr_gate": ("swarm", ("VHARR", "GATE")), "kepler": ("colony", ("KEPLER", "REACH")),
         "eidolon": ("colony", ("EIDOLON", "RIFT")), "haven": ("colony", ("HAVEN",)), "crossroads": ("colony", ("CROSSROADS",)), "outlaw_port": ("colony", ("GALLOWS", "ROCK")),
         "narrows": ("colony", ("THE", "NARROWS")), "abandoned_works": ("colony", ("ABANDONED", "WORKS")), "pale_reach": ("colony", ("PALE", "REACH")), "farwatch": ("colony", ("FARWATCH",))}
# letters, board, frame, legs
INK = {"concord": ("teal_glow", "gunmetal2", "gold", "ivory2"), "free_port": ("cyan", "umbra_black", "corv_gold", "corv_navy2"), "colony": ("window", "gunmetal2", "orange", "steel"),
       "clans": ("lamp_amber", "opt_iron2", "rusty", "opt_iron"), "swarm": ("red_glow", "umbra_black", "ivory2", "ivory2")}


LEG = 40                # how far under the board its posts reach


def sign(key, cw=4, ch=5):
    """The station's name in lights on a board that stands on a roof and faces south: vx_xs_sign_<key>."""
    style, lines = SIGNS[key]
    ink, board, frame, legs = INK[style]
    cells = [sum(len(FONT[c].split(",")[0]) + 1 for c in w) - 1 for w in lines]
    if max(cells) > 30:
        cw = 3
    wide = (max(cells) * cw + 13) // 2 * 2           # even: a letter's edges fall between voxels
    leg = LEG
    high = leg + len(lines) * (5 * ch + ch) + ch + 2
    p = S.Piece(style, wide + 4, 18, high + 8, S.K, 7, U)
    x, y = p.x, p.y
    m = p.rect(-wide / 2, wide / 2, 0, 3)
    p.slab(m, leg, high, board)
    p.g[m & (np.abs(x) > wide / 2 - 1.6), leg:high] = p.c(frame)
    p.g[m, leg:leg + 2] = p.g[m, high - 2:high] = p.c(frame)
    ends = (-wide * 0.42, -wide * 0.2, wide * 0.02)       # it stands on the west half, the rest is held by a brace
    for q in ends:
        p.slab(p.rect(q - 2, q + 2, 0, 4), 0, leg, legs)
        p.g[p.rect(q - 2, q + 2, 3, 5), leg:high - 6] = p.c(legs)
    for z in range(4, leg, 1):
        q = ends[2] + (z - 4) / (leg - 4.0) * (wide * 0.46 - ends[2])
        p.g[p.rect(q - 2, q + 2, 1, 4), z] = p.c(frame)
    for z in range(8, leg - 4, 12):
        p.g[p.rect(ends[0], ends[2], 1, 3), z:z + 2] = p.c(legs)
    for n, w in enumerate(lines):
        pen, z0 = -(cells[n] * cw // 2), high - 2 - (n + 1) * (5 * ch + ch) + 1
        for c in w:
            rows = FONT[c].split(",")
            for j, row in enumerate(rows):
                for i, q in enumerate(row):
                    if q == "1":
                        p.g[(x > pen + i * cw) & (x < pen + (i + 1) * cw) & (y > -2) & (y < 0), z0 + (4 - j) * ch:z0 + (5 - j) * ch] = p.c(ink)
            pen += (len(rows[0]) + 1) * cw
    for s in (-1, 1):
        p.slab(p.disc(s * (wide / 2 - 2), 1.5, 1.6), high, high + 3, frame, top="lamp_red")
        p.anchor("blink", s * (wide / 2 - 2), 1.5, high + 3)
    return p


# ------------------------------------------------------------ dock hulls

KEELS = {"hangar_m": 42, "hangar_xl": 48, "pads": 26}      # how deep, in the dock's own voxels


def dock_keel(style, piece, deep):
    """Decks of rooms under a dock, vx_xs_<style>_<piece>_keel: a model of its
    own, since one sheet can't hold a long dock any taller."""
    from PIL import Image
    name = "vx_xs_%s_%s" % (style, piece)
    img = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")))
    with open(os.path.join(V.OUT, name + ".json")) as f:
        man = json.load(f)
    foot = img[1:man["h"] - 1, 1:man["w"] - 1, 3][::-1].T > 0
    k = {"hangar_xl": 2.6}.get(piece, 2.0)
    p = S.Piece(style, *foot.shape, deep + 1, k, 3, man["fine"] * V.VOXEL * k)
    W = WALLS[style]
    foot = p.inset(~p.inset(~foot, 2), 3)
    lay = [(0, 10, 12, W["under"]), (9, 21, 6, W["keel"]), (20, deep, 1, W["keel"])] if deep > 30 else [(0, 10, 7, W["under"]), (9, deep, 1, W["keel"])]
    for z0, z1, inn, mat in lay:
        q = p.inset(foot, inn)
        p.g[q, z0:z1] = p.c("dark2")
        facade(p, p.g, W, q, z0, z1, 0.25 if mat == W["under"] else None, mat)
        p.g[p.rim(q), z1 - 1] = p.c("trim")
    rib = p.rim(p.inset(foot, 1)) & (np.mod(p.x + p.y + 4000, 55) < 4)
    p.g[rib, lay[-1][0]:deep] = p.c("trim2")
    p.export(name + "_keel", 1)
    with open(os.path.join(V.OUT, name + "_keel.json")) as f:
        man = json.load(f)
    man["keel"] = round(deep * p.wu, 1)                    # world units it reaches down
    with open(os.path.join(V.OUT, name + "_keel.json"), "w") as f:
        json.dump(man, f, indent=1)


def main():
    V.write_palette()
    new = {}
    for s in [q for q in sys.argv[1:] if q in S.SHAPES] or ([] if sys.argv[1:] else list(S.SHAPES)):
        t = build(s)
        solid = S.entry(s, t.p, t.m, t.trams, [])
        for q in t.p.m.anchors.get("blink", []):
            q[2] = round(q[2] + t.K * U / S.K, 2)
        p = t.finish()
        solid["tiles"] = S.cut(p, 16384 // (p.sz + 2) - 3, 1)
        solid["keel"] = round(t.K * U, 1)
        solid["sign"] = t.sign_spot
        new[s] = solid
        for piece, deep in (() if s == "colony_b" else KEELS.items()):
            dock_keel(t.p.st, piece, deep)
    S.save(new)
    for k in SIGNS:
        if not sys.argv[1:] or k in sys.argv[1:]:
            sign(k).export("vx_xs_sign_" + k, 1)


if __name__ == "__main__":
    main()
