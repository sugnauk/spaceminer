"""The stations of the old freight line from space, shut and open.
Built on warbases.py's Mother, but smaller: each has to stay under 40 MB of
graphics memory (width x height x layers x 4 bytes), for phones.
    python3 line_stations.py [works trade gate works_slip works_round works_frame] [--shut | --open]

vx_line_<name>_<shut|open>_0..n   the pieces, harbour mouth at +x
vx_line_<name>_<shut|open>.json   harbour, solid parts, lights
"""
import sys

import numpy as np

import voxlib as V
from titans import Big, PIECE
from warbases import Mother, smooth

PLATE = ["ter_conc", "ter_conc2", "white2", "ter_rego2", "steel2"]
MACHINES = ["steel2", "gunmetal", "opt_iron", "ter_conc2", "blue2"]
LAMPS = ("window", "window_dim", "lamp_amber", "lamp_white", "lamp_blue", "lamp_green", "neon_cyan", "ember", "furnace", "engine_ring")


class Line(Mother):
    def __init__(self, seed, pieces=4, sy=250, sz=84):
        Big.__init__(self, PIECE * pieces, sy, sz, seed)
        self.map = {"lamps": []}

    # ---------------------------------------------------- what they share

    def body(self, m, z, skin="ter_conc", w=24, d=16):
        """A slab of station: dark keel, plated deck, the company's blue line round it."""
        self.slab(self.inset(m, 9), 0, 4, "gunmetal2")
        self.slab(self.inset(m, 4), 3, 8, "gunmetal")
        self.slab(m, 7, z, skin, rim="steel2")
        side = m & ~self.inset(m, 1)
        if z > 14:
            self.g[side, z - 5:z - 3] = V.M["blue"]
        self.g[side & (np.mod(self.x + self.y, 14) < 1), 8:z - 5] = V.M["gunmetal"]
        self.plates(self.inset(m, 2), "ter_conc2", "steel2", w, d)
        return m

    def stripe(self, m, wide=1.0):
        """The company's blue line, painted across whatever stands there: white, blue, white."""
        keep = self.lit_top()
        self.top(m & ~keep, "white2")
        self.top(self.inset(m, 1) & ~keep, "blue")

    def shed(self, x0, x1, y0, y1, z0, z1, teeth=0, skin="ter_conc2", stripe=True):
        """A workshop hall. teeth: a saw-tooth roof with north lights, so many across."""
        m = self.rect(x0, x1, y0, y1)
        self.slab(m, z0, z1, skin, rim="steel")
        if stripe:
            self.g[m & ~self.inset(m, 1), z1 - 5:z1 - 3] = V.M["blue"]
        # doors and pilasters on the south face
        s = m & (self.y < y0 + 1.2)
        self.g[s & (np.mod(self.x - x0, 13) < 1.6), z0:z1 - 5] = V.M["steel"]
        self.g[s & (np.mod(self.x - x0, 13) > 4) & (np.mod(self.x - x0, 13) < 11), z0 + 1:z0 + (z1 - z0) * 6 // 10] = V.M["window_dim"]
        in_ = self.inset(m, 2)
        if teeth:
            w = (x1 - x0) / teeth
            u = np.mod(self.x - x0, w) / w
            self.raise_to(in_, z1 - 1, z1 + 1 + u * 7, "steel2")
            self.top(in_ & (np.mod(self.y, 6) < 1), "gunmetal")
            self.top(in_ & (u > 0.80), "window")
            self.top(in_ & (u > 0.80) & (np.mod(self.y, 4) < 1), "gunmetal")
            if stripe:
                self.stripe(in_ & (np.abs(self.y - y0 - (y1 - y0) * 0.42) < 4.5))
        else:
            self.top(in_, "steel2")
            self.plates(in_, "ter_conc2", "gunmetal", 12, 9)
            self.greeble(in_, max(4, int((x1 - x0) * (y1 - y0) / 90)), MACHINES, "lamp_amber", size=(2, 6), tall=4)
        return m

    def tank(self, cx, cy, r, z0, z1, mat="white2", band="blue"):
        d = np.hypot(self.x - cx, self.y - cy)
        self.raise_to(d < r, z0, z1 - 3 + 5 * np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1)), mat)
        self.g[(d < r) & (d > r - 1.2), z1 - 8:z1 - 5] = V.M[band]
        self.top(d < 1.4, "gunmetal")
        self.top((d < r) & (np.abs(self.y - cy) < 0.6), "steel")

    def boxes(self, x0, x1, y0, y1, z, share=0.8, high=3):
        """Freight containers in rows, the line's own among other people's."""
        r = self.rng
        for cx in np.arange(x0, x1 - 11, 14):
            for cy in np.arange(y0, y1 - 5, 7.5):
                n = int(r.integers(1, high + 1)) if r.random() < share else 0
                for k in range(n):
                    m = self.rect(cx, cx + 12.5, cy, cy + 6)
                    c = ["blue2", "blue", "white2", "ter_conc2", "rusty", "ochre2"][int(r.choice(6, p=[.26, .2, .2, .14, .1, .1]))]
                    self.slab(m, z + k * 6, z + k * 6 + 6, c, rim="steel2")
                    self.g[m & (np.mod(self.x - cx, 2) < 1) & ~self.inset(m, 1), z + k * 6 + 1:z + k * 6 + 5] = V.M["gunmetal"]
                    if c in ("white2", "ter_conc2"):
                        self.top(m & (np.abs(self.y - cy - 3) < 1.1), "blue")

    def portal(self, cx, y0, y1, z, wide=9, cab=0.0):
        """A travelling gantry crane astride the slip: legs on rails, a lattice
        beam, a cab, and a hook on its falls."""
        for yy in (y0, y1):
            self.slab(self.rect(cx - wide, cx + wide, yy - 3, yy + 3), 9, 15, "gunmetal", rim="hazard_k")
            for o in (-1, 1):
                self.slab(self.rect(cx + o * (wide - 3) - 1.6, cx + o * (wide - 3) + 1.6, yy - 2, yy + 2), 14, z, "ochre", rim="hazard_k")
        for o in (-1, 1):
            xx = cx + o * (wide - 3)
            m = self.rect(xx - 1.7, xx + 1.7, y0 - 8, y1 + 8)
            self.slab(m, z - 1, z + 4, "ochre")
            self.g[m & (np.mod(self.y, 8) < 5) & (np.abs(self.x - xx) < 1.0), z:z + 4] = 0
            self.top(m & (np.mod(self.y, 24) < 2), "lamp_amber")
        yc = y0 + (y1 - y0) * (0.5 + cab)
        c = self.rect(cx - wide - 1, cx + wide + 1, yc - 5, yc + 5)
        self.slab(c, z + 3, z + 7, "steel2", rim="hazard")
        self.greeble(c, 8, MACHINES, "lamp_amber", size=(2, 4), tall=2)
        for o in (-3, 3):
            self.g[self.rect(cx + o - 0.6, cx + o + 0.6, yc - 0.6, yc + 0.6), z - 16:z + 3] = V.M["dark"]
        self.slab(self.rect(cx - 5, cx + 5, yc - 2, yc + 2), z - 20, z - 16, "hazard", rim="hazard_k")

    def cradle(self, x0, x1, y0, half, z):
        """Keel blocks and side shores for a hull."""
        for cx in np.arange(x0, x1, 15):
            self.slab(self.rect(cx, cx + 4, y0 - 5, y0 + 5), z, z + 3, "wood_warm2", rim="gunmetal")
            for o in (-1, 1):
                self.slab(self.rect(cx, cx + 4, *sorted((y0 + o * (half - 10), y0 + o * (half - 4)))), z, z + 7, "steel2", rim="hazard")

    def tower(self, cx, cy, z0, z1, r=11):
        """Dock control: a shaft, a glazed cab that overhangs it, masts."""
        def sq(q):
            return np.maximum(np.abs(self.x - cx), np.abs(self.y - cy)) + 0.4 * np.minimum(np.abs(self.x - cx), np.abs(self.y - cy)) < q
        self.slab(sq(r + 5), z0, z0 + 8, "ter_conc", rim="steel")
        self.slab(sq(r - 2), z0 + 8, z1 - 9, "ter_conc2")
        self.g[sq(r - 2) & ~sq(r - 3.2), z0 + 14:z0 + 17] = V.M["blue"]
        self.slab(sq(r + 3), z1 - 9, z1 - 7, "steel2")
        self.slab(sq(r + 2), z1 - 7, z1 - 2, "window")
        self.g[sq(r + 2) & (np.mod(self.x - cx + 40, 5) < 1) & (np.mod(self.y - cy + 40, 5) < 6), z1 - 7:z1 - 2] = V.M["gunmetal"]
        self.slab(sq(r + 3.5), z1 - 2, z1, "ter_conc", rim="blue")
        self.greeble(sq(r), 8, MACHINES, "lamp_amber", size=(2, 5), tall=3)
        self.slab(self.disc(cx + 4, cy + 3, 0.9), z1, min(z1 + 13, 83), "steel")

    def bells(self, x0, x1, cy, z):
        """Engine bells stood in a rack, waiting for a ship."""
        for cx in np.arange(x0, x1, 15):
            d = np.hypot(self.x - cx, self.y - cy)
            r = 5.8
            self.raise_to(d < r, z, z + 3 + d * 1.2, "opt_iron")
            self.top((d < r) & (d > r - 1.3), "copper")
            self.g[d < 3.4, z + 4:] = 0
            self.top(d < 3.4, "dark")

    def radiators(self, x0, x1, y0, y1, z):
        m = self.rect(x0, x1, y0, y1)
        self.slab(m, z, z + 2, "gunmetal", rim="steel")
        self.top(self.inset(m, 1) & (np.mod(self.x - x0, 5) < 3), "radiator")
        self.top(self.inset(m, 1) & (np.abs(self.y - (y0 + y1) / 2) < 1), "steel2")

    def solar(self, x0, x1, y0, y1, z):
        m = self.rect(x0, x1, y0, y1)
        self.slab(m, z, z + 2, "gunmetal2", rim="steel2")
        q = self.inset(m, 1)
        self.top(q, "solar")
        self.top(q & ((np.mod(self.x - x0, 9) < 1) | (np.mod(self.y - y0, 7) < 1)), "solar_line")

    # --------------------------------------------------- thirty years shut

    def shut(self):
        """The same station after thirty years: dark, dusty, plates gone, only
        the guard machines' red lamps lit."""
        r = self.rng
        lit = np.isin(self.g, [V.M[k] for k in LAMPS])
        self.g[lit] = V.M["dark"]
        h = self.h()
        lut = np.arange(256, dtype=self.g.dtype)
        for k, q in {"blue": "blue2", "white2": "ter_rego3", "hazard": "ochre2", "ochre": "ochre2", "copper": "rust_streak"}.items():
            lut[V.M[k]] = V.M[q]
        self.g[:] = lut[self.g]
        # panels fallen in, ribs showing
        n = smooth(r, h.shape, 26, 3)
        gone = (n > 0.685) & (h > 14)
        i, j = np.nonzero(gone)
        z = np.arange(self.g.shape[2])[None, :]
        cols = self.g[i, j]
        cols[z >= (h[i, j] - 4)[:, None]] = 0
        self.g[i, j] = cols
        self.top(gone, "gunmetal2")
        self.top(gone & (np.mod(self.x, 7) < 1.3), "opt_iron")
        self.top(smooth(r, h.shape, 38, 3) > 0.60, "ter_rego2")
        self.grime("rust_streak", "bare_metal", 1.5)
        self.grime("grime", "opt_iron", 1.6)
        # guard lamps
        for x, y, z in [(p[0], p[1], p[2]) for p in self.peaks(9, 46)]:
            m = self.disc(x / self.wu, -y / self.wu, 1.6)
            self.on_top(m, "lamp_red", 2)

    def done(self, name, state, harbour):
        if state == "shut":
            self.shut()
        else:
            self.grime("grime", "bare_metal", 0.35)
        self.prune()
        self.export("vx_line_%s_%s" % (name, state))
        self.write("vx_line_%s_%s" % (name, state), harbour)

    def write(self, name, harbour):
        super().write(name, harbour)
        import json, os
        p = os.path.join(V.OUT, name + ".json")
        d = json.load(open(p))
        d["pieces"] = self.g.shape[0] // PIECE
        json.dump(d, open(p, "w"), separators=(",", ":"))


# ---------------------------------------------------------------- The Works

def works_slip(state):
    """A long repair slip open to space, workshops along its north side and
    three travelling gantries over the ship."""
    b = Line(811)
    x, y = b.x, b.y
    dy, half = -46.0, 42
    m = (b.rect(-222, 214, -8, 96) & (x + y * 0.55 < 236) & (y - x * 0.7 < 236)) | b.rect(-222, -140, -96, 10) | b.rect(-150, 196, -112, -86)
    b.body(m, 20)
    b.slipway(-140, 214, dy, half, "ter_conc2", "hdeck2", ["hdeck", "hdeck2", "hdeck3", "steel2"], "steel", "lamp_white", "lamp_blue", 21)
    b.cradle(-118, 90, dy, half, 9)
    b.pad(176, dy, 29, 9, "hdeck", "hazard", "lamp_white")
    b.stripe(m & (y > 80) & (y < 89) & (x > -212))
    b.stripe(b.rect(-222, -148, -8, 1) | b.rect(146, 214, 1, 10))
    # the halls: hull shop, engine shop, paint shop
    b.shed(-128, -20, 18, 66, 20, 42, teeth=6)
    b.shed(-12, 74, 18, 58, 20, 36, teeth=5)
    b.shed(82, 142, 16, 52, 20, 33)
    b.shed(-128, 40, 74, 92, 20, 30)
    b.bells(58, 140, 70, 20)
    for k in range(4):
        b.tank(160 + (k % 2) * 21, 26 + (k // 2) * 22, 9.5, 20, 40 - (k // 2) * 4)
    b.tower(-160, 34, 20, 72)
    b.shed(-214, -178, -4, 40, 20, 34)
    b.boxes(-212, -150, -92, -12, 20)
    b.boxes(-206, -142, 52, 78, 20, 0.7, 2)
    b.radiators(-60, 40, -109, -90, 20)
    b.radiators(50, 150, -109, -90, 20)
    # a plate store beside the slip, and its rails
    for k in range(7):
        q = b.rect(-120 + k * 16, -108 + k * 16, 3, 13)
        b.slab(q, 20, 23 + (k * 5) % 4, ["steel", "bare_metal", "ter_conc", "blue2"][k % 4], rim="gunmetal")
    for cx, c in ((-86, -0.1), (12, 0.16), (112, 0.3)):
        b.portal(cx, dy - half - 3, dy + half + 3, 58, cab=c)
    b.ports([12, 25, 30, 36, 46, 54], ("ter_conc", "ter_conc2", "steel2"), "window", "window_dim", every=4)
    b.done("works_slip", state, (214, 176, dy, half, 9))


def works_round(state):
    """A roundhouse: a turntable in the middle swings a ship to any of the
    workshops that stand round it in a fan."""
    b = Line(812, sy=270)
    x, y = b.x, b.y
    cx, cy = -26.0, 0.0
    d = np.hypot(x - cx, y - cy)
    a = np.arctan2(y - cy, x - cx)
    arm = b.rect(cx, 222, -44, 44)
    m = (d < 128) | b.rect(cx, 214, -58, 58) | b.rect(-226, -120, -46, 46)
    b.body(m, 18)
    # the way in and the turntable
    b.g[(arm | (d < 66)), 0:] = 0
    b.slab(arm | (d < 66), 4, 9, "gunmetal", top="hdeck2")
    b.plates(arm & (d > 68), "hdeck3", "gunmetal2", 17, 13)
    b.top(arm & (np.abs(y) < 0.8) & (d > 68) & (np.mod(x, 14) < 8), "lamp_white")
    b.top(arm & (np.abs(np.abs(y) - 40) < 0.9) & (np.mod(x, 10) < 4), "lamp_blue")
    b.top(arm & (x > 208), "hazard")
    b.top(arm & (x > 208) & (np.mod(y + 300, 8) < 4), "hazard_k")
    b.top((d < 66) & (d > 63), "dark")
    b.slab(d < 63, 8, 11, "hdeck3", rim="hazard")
    b.plates(d < 60, "hdeck", "gunmetal", 15, 11)
    b.top((d < 58) & (d > 56.4), "ter_paint")
    b.top((d < 40) & (d > 38.8) & (np.mod(a * 12 / np.pi, 2) < 1.2), "ter_paint")
    b.top((np.abs(y) > 11) & (np.abs(y) < 13.5) & (d < 58), "steel")
    b.cradle(cx - 48, cx + 46, 0, 32, 11)
    # nine workshops in a fan, a gap where the ships come in
    n = 11
    step = np.pi * 2 / n
    k = np.round(a / step)
    off = a - k * step
    v = d * np.sin(off)
    u = d * np.cos(off)
    for q in range(-5, 6):
        if q == 0:
            continue
        me = (np.abs(k - q) < 0.1) | ((abs(q) == 5) & (np.abs(np.abs(k) - 5) < 0.1) & (np.sign(k) == np.sign(q)))
        wide = 15.5 + (u - 72) * 0.24
        bay = me & (u > 72) & (u < 122) & (np.abs(v) < wide)
        z = [34, 38, 32, 40, 36][abs(q) - 1]
        b.slab(bay, 18, z, "ter_conc2", rim="steel")
        b.g[bay & ~b.inset(bay, 1), z - 5:z - 3] = V.M["blue"]
        in_ = b.inset(bay, 2)
        t = np.mod(u - 72, 12.5) / 12.5
        b.raise_to(in_, z - 1, z + 1 + t * 6, "steel2")
        b.top(in_ & (t > 0.76), "window")
        b.top(in_ & (np.mod(v + 60, 5) < 1), "gunmetal")
        b.stripe(in_ & (np.abs(u - 101) < 4.5))
        # its door on to the turntable, a rail into it
        door = me & (u > 71) & (u < 75) & (np.abs(v) < 10)
        b.g[door, 11:z - 7] = V.M["window_dim"]
        b.top(me & (u > 66) & (u < 72) & (np.abs(np.abs(v) - 6) < 1), "steel")
        for o in (-1, 1):
            b.slab(me & (np.abs(u - 124) < 2.4) & (np.abs(v - o * 12) < 3), 18, z - 6, "gunmetal", rim="hazard")
    b.top((d < 71) & (d > 66) & (np.mod(a * 24 / np.pi, 2) < 0.4), "lamp_amber")
    # the slewing crane that serves them all
    for (px, py, an) in ((cx - 4, 66, -0.95), (cx - 4, -66, 0.75)):
        b.slab(b.disc(px, py, 6), 12, 60, "ochre2", rim="hazard_k")
        ex, ey = px + np.cos(an) * 60, py + np.sin(an) * 60
        b.girder((px - np.cos(an) * 16, py - np.sin(an) * 16), (ex, ey), 4.2, 58, 63, "ochre", "lamp_amber")
        b.slab(b.disc(px, py, 7), 58, 66, "steel2", rim="hazard")
        b.g[b.disc(ex, ey, 1), 36:58] = V.M["dark"]
        b.slab(b.disc(ex, ey, 3.5), 32, 37, "hazard", rim="hazard_k")
    b.stripe((d < 128) & (d > 123.5) & (np.abs(y) > 58))
    b.stripe(m & (x > 40) & (np.abs(np.abs(y) - 51) < 4))
    # tail: stores, tanks, control
    b.tower(-172, 0, 18, 72)
    b.boxes(-222, -190, -42, 42, 18)
    for s in (-1, 1):
        b.tank(-168, s * 32, 9, 18, 34)
        b.shed(118, 206, *sorted((s * 47, s * 57)), 18, 24, stripe=False)
        b.radiators(120, 204, *sorted((s * 60, s * 84)), 12)
        b.girder((160, s * 56), (160, s * 72), 5, 8, 12, "steel2", "lamp_amber")
    b.ports([12, 23, 28], ("ter_conc", "ter_conc2", "steel2"), "window", "window_dim", every=4)
    b.done("works_round", state, (214, cx, 0.0, 40, 11))


def works_frame(state):
    """An open floating dock: a lattice frame round the ship, pressure hulls,
    solar wings and container racks hung on it. No walls it doesn't need."""
    b = Line(813, sy=280)
    x, y = b.x, b.y
    dy, half = -40.0, 42
    # keel deck under the ship: a grid you see space through
    dk = b.rect(-120, 214, dy - half, dy + half)
    b.slab(dk, 4, 9, "gunmetal", top="hdeck2")
    hole = dk & (np.mod(x + 120, 28) > 6) & (np.abs(np.abs(y - dy) - 24) < 11) & (x < 150)
    b.g[hole] = 0
    b.slab(hole & ((np.mod(x + y, 12) < 1.6) | (np.mod(x - y, 12) < 1.6)), 5, 7, "steel2")
    b.top(dk & (np.abs(y - dy) < 0.8) & (np.mod(x, 14) < 8), "lamp_white")
    b.top(dk & (np.abs(np.abs(y - dy) - half + 2) < 1) & (np.mod(x, 10) < 4), "lamp_blue")
    b.top(dk & (x > 208), "hazard")
    b.top(dk & (x > 208) & (np.mod(y + 300, 8) < 4), "hazard_k")
    b.cradle(-104, 120, dy, half, 9)
    # the spine: a box truss, north of the slip
    b.girder((-226, 16), (206, 16), 11, 6, 30, "ter_conc2", "lamp_amber")
    b.slab(b.rect(-226, 206, 14, 18), 28, 32, "blue")
    b.girder((-130, dy - half - 5), (206, dy - half - 5), 5, 5, 14, "ter_conc2", "lamp_amber")
    b.slab(b.rect(-138, -118, dy - half - 8, 28), 4, 16, "ter_conc2", rim="steel")
    # ribs over the ship
    for cx in (-96, -26, 44, 114):
        for yy in (dy - half - 4, 16):
            b.slab(b.rect(cx - 4, cx + 4, yy - 4, yy + 4), 6, 56, "ter_conc", rim="steel")
            b.g[b.rect(cx - 4, cx + 4, yy - 4, yy + 4) & ~b.rect(cx - 3, cx + 3, yy - 3, yy + 3), 44:47] = V.M["blue"]
        b.girder((cx, dy - half - 6), (cx, 20), 5, 54, 59, "ter_conc", "lamp_white")
        b.slab(b.rect(cx - 7, cx + 7, dy - 4 + cx * 0.06, dy + 8 + cx * 0.06), 58, 62, "ochre", rim="hazard_k")
        b.slab(b.rect(cx - 1, cx + 1, dy + 1 + cx * 0.06, dy + 3 + cx * 0.06), 36, 56, "dark")
        b.slab(b.rect(cx - 4, cx + 4, dy - 1 + cx * 0.06, dy + 5 + cx * 0.06), 32, 37, "hazard", rim="hazard_k")
    # pressure hulls lying along the spine
    for k, (x0, x1, yy, r) in enumerate(((-120, -40, 44, 14), (-30, 34, 44, 14), (44, 100, 42, 12), (-100, 10, 78, 13), (22, 84, 74, 11))):
        w = np.sqrt(np.clip(1 - ((y - yy) / r) ** 2, 0, 1))
        e = np.minimum(np.minimum(x - x0, x1 - x) / 7.0, 1)
        q = (np.abs(y - yy) < r * np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1))) & (x > x0) & (x < x1)
        b.raise_to(q, np.maximum(0, 22 - r), 22 + r * w * np.sqrt(np.clip(e, 0.1, 1)), "white2" if k % 2 == 0 else "ter_conc")
        b.top(q & (np.mod(x - x0, 13) < 1.4), "steel2")
        b.top(q & (np.abs(y - yy - 3) < 1.6), "blue")
        b.top(q & (np.abs(y - yy + r * 0.55) < 1.4) & (np.mod(x - x0, 13) > 4) & (np.mod(x - x0, 13) < 10), "window")
        b.slab(b.rect((x0 + x1) / 2 - 5, (x0 + x1) / 2 + 5, yy - r - 6, yy - r + 4), 14, 28, "steel2", rim="gunmetal")
    b.slab(b.rect(-60, -52, 54, 70), 14, 28, "steel2")
    b.slab(b.rect(50, 58, 50, 66), 14, 28, "steel2")
    # wings on their own booms
    for x0, x1 in ((-222, -150), (130, 206)):
        xm = (x0 + x1) / 2
        b.girder((xm, 16), (xm, 130), 4, 14, 20, "steel2", "lamp_red")
        for y0 in (38, 86):
            b.slab(b.rect(x0 + 2, x1 - 2, y0 + 19, y0 + 23), 13, 17, "steel2")
            b.solar(x0, xm - 5, y0, y0 + 42, 16)
            b.solar(xm + 5, x1, y0, y0 + 42, 16)
    b.tower(-156, 6, 20, 74, 9)
    # container racks at the back, tanks underneath
    b.slab(b.rect(-226, -142, -88, -8), 4, 12, "gunmetal", top="hdeck2")
    b.girder((-184, 16), (-184, -10), 7, 5, 14, "steel2", "lamp_amber")
    b.boxes(-222, -146, -84, -12, 12, 0.85, 3)
    for k in range(3):
        b.tank(124 + k * 22, 44, 9, 8, 32)
    b.ports([12, 24, 40], ("ter_conc", "ter_conc2"), "window", "window_dim", every=4)
    b.done("works_frame", state, (214, 60, dy, half, 9))


def works(state, cut=False):
    """The one that was built: the long slip hung in an open frame. Arched
    ribs stand over the ship like a whale's, workshops ride the spine, a plate
    forge burns at the head and two long arms hold the way in."""
    b = Line(814, pieces=5, sy=276, sz=78)
    x, y = b.x, b.y
    dy, half = -42.0, 43
    x0, x1 = -168, 214                      # the slip; the arms reach on to 292
    # the floor: a keel road and two side roads, and space between them
    dk = b.rect(x0, x1, dy - half, dy + half)
    b.slab(dk, 4, 9, "gunmetal", top="hdeck2")
    b.plates(dk, "hdeck3", "gunmetal2", 17, 13)
    v = np.abs(y - dy)
    bay = np.mod(x - x0, 34)
    hole = dk & (bay > 7) & (v > 11) & (v < 34) & (x < 150)
    b.g[hole] = 0
    b.slab(hole & (np.abs(np.abs(bay - 20.5) - (v - 11) * 0.56) < 1.5), 5, 8, "steel2")
    b.top(dk & (v < 0.8) & (np.mod(x, 14) < 8), "lamp_white")
    b.top(dk & (np.abs(v - half + 2) < 1) & (np.mod(x, 10) < 4), "lamp_blue")
    b.cradle(x0 + 16, 120, dy, half, 9)
    b.pad(182, dy, 27, 9, "hdeck", "hazard", "lamp_white")
    b.top(dk & (x > x1 - 6), "hazard")
    b.top(dk & (x > x1 - 6) & (np.mod(y + 300, 8) < 4), "hazard_k")
    # the frame: a deep spine north of the ship, a lighter rail south of it
    b.girder((-286, 13), (292, 13), 10, 5, 26, "ter_conc2", "lamp_amber")
    b.slab(b.rect(-280, 286, 10.5, 15.5), 24, 28, "white2")
    b.slab(b.rect(-280, 286, 11.5, 14.5), 24, 29, "blue")
    b.girder((-176, dy - half - 7), (292, dy - half - 7), 6, 5, 15, "ter_conc2", "lamp_amber")
    b.top(b.rect(-176, 290, dy - half - 8.2, dy - half - 5.8), "blue")
    # two arms past the mouth, lamps running in along them
    for yy, z in ((13, 26), (dy - half - 7, 15)):
        b.slab(b.rect(276, 296, yy - 9, yy + 9), 4, z + 6, "ter_conc", rim="blue")
        b.greeble(b.rect(277, 295, yy - 8, yy + 8), 10, MACHINES, "lamp_amber", size=(2, 5), tall=4)
        for k in range(5):
            q = b.disc(222 + k * 12, yy, 2.2)
            b.slab(q, z, z + 3, "gunmetal")
            b.top(q, "lamp_blue")
    # ribs: lattice arches from rail to spine, highest over the head of the slip
    ya, yb = dy - half - 7, 13.0
    ym, r = (ya + yb) / 2, (yb - ya) / 2
    for k, cx in enumerate(() if cut else (-146, -78, -10, 58, 126)):      # from inside they are models of their own
        top = 67 - k * 3
        t = np.clip((y - ym) / r, -1, 1)
        zc = 14 + (top - 14) * np.sqrt(np.clip(1 - np.abs(t) ** 2.4, 0, 1))
        rib = (np.abs(x - cx) < 5) & (np.abs(y - ym) < r + 3)
        edge = np.abs(np.abs(x - cx) - 3.6) < 1.5
        web = np.abs(np.mod(y - x * 1.4 + cx * 1.4, 12) - 6) < 1.5
        zz = np.arange(b.g.shape[2])[None, :]
        for m, mat, lo, hi in ((rib & edge, "ter_conc", -5, 1), (rib & web & ~edge, "steel2", -4, -1)):
            i, j = np.nonzero(m)
            c = b.g[i, j]
            c[(zz >= (zc[i, j] + lo)[:, None]) & (zz < (zc[i, j] + hi)[:, None])] = V.M[mat]
            b.g[i, j] = c
        b.top(rib & edge & (np.mod(y - ya, 17) < 6), "blue")
        b.top(rib & edge & (np.abs(y - ym) < 1.5), "lamp_white")
        for yy in (ya, yb):
            b.slab(b.rect(cx - 8, cx + 8, yy - 6, yy + 6), 4, 24 if yy > 0 else 18, "ter_conc2", rim="hazard")
    for cx, c in () if cut else ((-112, -0.12), (24, 0.15)):
        b.portal(cx, dy - half + 2, dy + half - 2, 46, wide=8, cab=c)
    # workshops riding the spine, each on its own feet, truss between them
    for a0, a1, y1, z, teeth in ((-164, -66, 76, 44, 7), (-54, 24, 66, 38, 5)):
        b.slab(b.rect(a0 - 4, a1 + 4, 20, y1 + 5), 8, 20, "ter_conc", rim="steel2")
        b.shed(a0, a1, 25, y1, 20, z, teeth=teeth)
        b.greeble(b.rect(a0 - 3, a1 + 3, 20, 25), 12, MACHINES, "lamp_amber", size=(2, 5), tall=4)
    # and pressure hulls, where people live
    for k, (a0, a1, yy, q) in enumerate(((38, 122, 38, 13), (134, 204, 37, 12), (60, 150, 68, 12), (-140, -40, 96, 12))):
        w = np.sqrt(np.clip(1 - ((y - yy) / q) ** 2, 0, 1))
        e = np.clip(np.minimum(x - a0, a1 - x) / 7.0, 0, 1)
        m = (np.abs(y - yy) < q * np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1))) & (x > a0) & (x < a1)
        b.raise_to(m, 21 - q, 21 + q * w * np.sqrt(np.clip(e, 0.1, 1)), "white2" if k % 2 == 0 else "ter_conc")
        b.top(m & (np.mod(x - a0, 13) < 1.4), "steel2")
        b.top(m & (np.abs(y - yy - 3) < 1.6), "blue")
        b.top(m & (np.abs(y - yy + q * 0.55) < 1.4) & (np.mod(x - a0, 13) > 4) & (np.mod(x - a0, 13) < 10), "window")
    for a0, a1, y0, y1 in ((76, 84, 48, 60), (104, 112, 48, 60), (-108, -100, 78, 88), (-70, -62, 78, 88), (160, 168, 20, 28), (90, 98, 20, 28)):
        b.slab(b.rect(a0, a1, y0, y1), 12, 27, "steel2", rim="blue")
    for k in range(3):
        b.tank(222 + k * 21, 36, 9, 8, 34)
    b.slab(b.rect(210, 276, 20, 29), 6, 14, "gunmetal", rim="steel2")
    # the head: the plate forge, open to space, its slag glowing
    fx, fy = -226.0, -34.0
    d = np.hypot(x - fx, y - fy)
    a = np.arctan2(y - fy, x - fx)
    b.slab(d < 50, 4, 14, "gunmetal", rim="steel2")
    b.slab(d < 45, 12, 28, "ter_conc2", rim="steel")
    b.g[(d < 45) & (d > 43.6), 20:23] = V.M["blue"]
    b.top((d < 43) & (np.mod(a * 12 / np.pi, 2) < 0.25), "gunmetal")
    b.slab((d < 34) & (d > 24), 26, 44, "opt_iron", rim="hazard")
    b.g[d < 24, 18:] = 0
    b.top(d < 24, "furnace")
    b.top((d < 24) & (smooth(b.rng, x.shape, 9, 2) > 0.52), "ember")
    b.top((d < 24) & (d > 21), "ember")
    for k in range(6):
        an = k * np.pi / 3 + 0.3
        q = b.disc(fx + np.cos(an) * 38, fy + np.sin(an) * 38, 4.5)
        b.slab(q, 26, 50, "steel2", rim="copper")
    b.girder((fx, fy - 40), (fx, fy + 40), 4, 52, 57, "ochre", "lamp_amber")
    b.slab(b.rect(fx - 6, fx + 6, fy - 2, fy + 10), 56, 61, "steel2", rim="hazard")
    b.slab(b.rect(-182, -164, -52, -32), 5, 20, "opt_iron", rim="hazard")       # plates roll out into the slip
    b.top(b.rect(-180, -166, -46, -38), "ember")
    b.slab(b.rect(fx - 9, fx + 9, 6, 16), 6, 26, "ter_conc2", rim="steel")
    b.tower(-206, 40, 24, 65, 10)
    b.slab(b.rect(-224, -186, 20, 60), 6, 24, "ter_conc", rim="blue")
    # freight racks under the head
    b.slab(b.rect(-280, -182, -128, -88), 4, 11, "gunmetal", top="hdeck2")
    b.girder((-226, -92), (-226, -76), 8, 5, 12, "steel2", "lamp_amber")
    b.girder((-190, -100), (-164, -92), 5, 5, 12, "steel2", "lamp_amber")
    b.boxes(-277, -184, -126, -90, 11, 0.85, 3)
    # wings: long solar blades on two booms, radiators hung under the rail
    for xm, w, n in ((-250, 38, 3), (246, 40, 3)):
        b.girder((xm, 13), (xm, 134), 4, 14, 20, "steel2", "lamp_red")
        for k in range(n):
            y0 = 50 + k * 29
            s = w - k * 6                         # blades taper outwards
            b.slab(b.rect(xm - s + 1, xm + s - 1, y0 + 10, y0 + 14), 13, 17, "steel2")
            b.solar(xm - s, xm - 5, y0, y0 + 25, 16)
            b.solar(xm + 5, xm + s, y0, y0 + 25, 16)
    for k in range(5):
        a0 = -140 + k * 66
        b.radiators(a0, a0 + 50, -128 + abs(k - 2) * 5, -100, 7)
        b.slab(b.rect(a0 + 21, a0 + 29, -104, -96), 5, 11, "steel2")
    b.bells(-40, 20, 76, 20)
    b.ports([12, 17, 25, 30, 36, 46, 54, 62], ("ter_conc", "ter_conc2", "steel2"), "window", "window_dim", every=4)
    b.done("works", state, (x1, 182, dy, half, 9))
    return b


# ---------------------------------------------------------- The Trade House

ORES = ["rusty", "copper", "teal", "gold2", "ter_rego2", "blue2", "brass", "rock_metal"]


def silo(b, cx, cy, r, z0, z1, ore, lit=True):
    """A storage silo: plated drum, hoops, a coned cap with a hatch, a band in the colour of its ore."""
    x, y = b.x, b.y
    d = np.hypot(x - cx, y - cy)
    a = np.arctan2(y - cy, x - cx)
    m = d < r
    b.slab(d < r + 3, z0 - 2, z0 + 3, "gunmetal", rim="steel2")
    b.slab(m, z0 + 3, z1, "ter_conc")
    side = m & (d > r - 1.3)
    b.g[side & (np.mod(a * r, 9) < 1), z0 + 3:z1] = V.M["steel2"]
    for z in range(z0 + 10, z1 - 12, 9):
        b.g[side, z:z + 1] = V.M["gunmetal"]
    b.g[side, z1 - 11:z1 - 5] = V.M[ore]
    b.g[side, z1 - 3:z1 - 1] = V.M["blue"]
    b.raise_to(m, z1 - 1, z1 + (r - d) * 0.42, "ter_conc2")
    b.top(m & (d > r - 2), "white2")
    b.top(m & (np.mod(a * 8 / np.pi, 2) < 0.16) & (d < r - 2), "steel2")
    b.top((d < r * 0.72) & (d > r * 0.72 - 2.2), ore)
    b.slab(d < 5.5, z1 + r * 0.42 - 3, z1 + r * 0.42 + 3, "steel2", rim="hazard")
    # a stair round the drum
    if lit:
        b.top(m & (d > r - 2) & (np.mod(a * r, 14) < 1.2), "lamp_amber")


def gallery(b, p, q, w, z0, z1, mat="ter_conc2"):
    """An enclosed belt on trestles from p to q, climbing z0 to z1."""
    x, y = b.x, b.y
    vx, vy = q[0] - p[0], q[1] - p[1]
    n = np.hypot(vx, vy)
    u = ((x - p[0]) * vx + (y - p[1]) * vy) / n
    v = np.abs((x - p[0]) * vy - (y - p[1]) * vx) / n
    m = (u > 0) & (u < n) & (v < w)
    zz = z0 + (z1 - z0) * np.clip(u / n, 0, 1)
    gz = np.arange(b.g.shape[2])[None, :]
    legs = m & (np.mod(u, 30) < 3) & (v > w - 2)
    i, j = np.nonzero(legs)
    c = b.g[i, j]; c[(gz >= 5) & (gz < zz[i, j][:, None]) & (c == 0)] = V.M["steel2"]; b.g[i, j] = c
    i, j = np.nonzero(m)
    c = b.g[i, j]; lo = zz[i, j][:, None]
    c[(gz >= lo) & (gz < lo + 8)] = V.M[mat]
    c[(gz >= lo + 3) & (gz < lo + 5) & (np.mod(u[i, j], 8) < 4)[:, None]] = V.M["window"]
    b.g[i, j] = c
    top = m & (b.h() <= zz + 9)
    b.top(top & (v < w), "steel2")
    b.top(top & (v < 1.6), "blue")
    b.top(top & (np.mod(u, 10) < 1), "gunmetal")


def hull(b, a0, a1, yy, q, z, skin="white2"):
    x, y = b.x, b.y
    w = np.sqrt(np.clip(1 - ((y - yy) / q) ** 2, 0, 1))
    e = np.clip(np.minimum(x - a0, a1 - x) / 7.0, 0, 1)
    m = (np.abs(y - yy) < q * np.sqrt(np.clip(1 - (1 - e) ** 2, 0, 1))) & (x > a0) & (x < a1)
    b.raise_to(m, max(2, z - q), z + q * w * np.sqrt(np.clip(e, 0.1, 1)), skin)
    b.top(m & (np.mod(x - a0, 13) < 1.4), "steel2")
    b.top(m & (np.abs(y - yy - 3) < 1.6), "blue")
    b.top(m & (np.abs(y - yy + q * 0.55) < 1.4) & (np.mod(x - a0, 13) > 4) & (np.mod(x - a0, 13) < 10), "window")


def berth(b, x0, x1, dy, half, px):
    x, y = b.x, b.y
    dk = b.rect(x0, x1, dy - half, dy + half)
    b.g[dk] = 0
    b.slab(dk, 4, 9, "gunmetal", top="hdeck2")
    b.plates(dk, "hdeck3", "gunmetal2", 17, 13)
    v = np.abs(y - dy)
    b.top(dk & (v < 0.8) & (np.mod(x, 14) < 8), "lamp_white")
    b.top(dk & (np.abs(v - half + 2) < 1) & (np.mod(x, 10) < 4), "lamp_blue")
    b.pad(px, dy, 27, 9, "hdeck", "hazard", "lamp_white")
    b.top(dk & (x > x1 - 6), "hazard")
    b.top(dk & (x > x1 - 6) & (np.mod(y + 300, 8) < 4), "hazard_k")


def trade(state, cut=False):
    """The Trade House, an ore terminal: eight great silos in two rows, belts
    over their tops, a round stockpile at the head and loading arms over the
    berth. Cut, what stands on its deck is left to line_decks.py."""
    b = Line(821, sy=276)
    x, y = b.x, b.y
    dy, half = -56.0, 40
    base = b.rect(-92, 204, -12, 92) & (x - y < 206) & (x + y < 282)
    b.body(base, 16)
    berth(b, -92, 214, dy, half, 178)
    b.girder((-92, dy - half - 6), (214, dy - half - 6), 6, 5, 14, "ter_conc2", "lamp_amber")
    b.top(b.rect(-92, 214, dy - half - 7.2, dy - half - 4.8), "blue")
    # silos, back row taller
    k = 0
    for row, (yy, z) in enumerate(((66, 54), (18, 44))):
        for i in () if cut else range(4):
            silo(b, -60 + i * 50 + row * 6, yy, 22, 16, z - (i % 2) * 3, ORES[k]); k += 1
    # belts between the rows and up from the pile
    if not cut:
        gallery(b, (-88, 42), (176, 42), 5, 63, 63.5)
        for k in range(4):                       # vents: a piece whose top is flat draws it in shade
            b.slab(b.rect(-72 + k * 62, -66 + k * 62, 38.5, 41), 70, 76, "steel2", rim="hazard")
    for i in () if cut else range(4):
        gallery(b, (-60 + i * 50, 42), (-60 + i * 50, 58), 3.4, 63, 60)
        gallery(b, (-54 + i * 50, 40), (-54 + i * 50, 24), 3.4, 62, 53)
    # the stockpile: a round pit with ore heaped in a crescent, and the boom that works it
    cx, cy = -160.0, 26.0
    d = np.hypot(x - cx, y - cy); a = np.arctan2(y - cy, x - cx)
    b.slab(d < 64, 4, 14, "gunmetal", rim="steel2")
    b.slab(d < 60, 12, 18, "ter_conc2", rim="steel")
    b.slab((d < 60) & (d > 54), 16, 26, "ter_conc", rim="blue")
    b.top((d < 60) & (d > 54) & (np.mod(a * 30 / np.pi, 2) < 0.3), "lamp_amber")
    n = smooth(b.rng, x.shape, 12, 3)
    ring = np.clip(1 - np.abs(d - 33) / 20, 0, 1)
    ends = np.clip((np.pi - np.abs(np.angle(np.exp(1j * (a - 2.6)))) - 0.55) * 2.2, 0, 1)
    pile = ring * ends * (0 if cut else 30) * (0.8 + n * 0.45)
    q = (d < 54) & (pile > 1.5)
    b.raise_to(q, 17, 18 + pile, "rust2")
    b.top(q & (n > 0.5), "rusty"); b.top(q & (n > 0.62), "copper"); b.top(q & (n < 0.38), "rock2")
    if not cut:
        b.slab(d < 9, 17, 58, "steel2", rim="hazard"); b.slab(d < 12, 50, 60, "ter_conc", rim="blue")
        an = 2.2
        b.girder((cx, cy), (cx + np.cos(an) * 50, cy + np.sin(an) * 50), 4.5, 52, 57, "ochre", "lamp_amber")
        b.girder((cx, cy), (cx + np.cos(-1.9) * 46, cy + np.sin(-1.9) * 46), 4.5, 48, 53, "ochre", "lamp_amber")
        gallery(b, (cx + 8, cy + 4), (-84, 42), 5, 50, 63)
    if not cut:
        b.boxes(124, 164, -4, 34, 16, 0.85, 2)
    b.shed(124, 160, 58, 86, 16, 30, teeth=3)
    # transfer tower at the far end, spouts out over the ship
    b.shed(168, 200, 24, 62, 16, 72)
    b.tower(178, -2, 16, 58, 8)
    for cx2 in () if cut else (-58, 2, 62, 112):
        b.slab(b.rect(cx2 - 7, cx2 + 7, -12, -1), 9, 46, "steel2", rim="hazard")
        b.girder((cx2, 2), (cx2, dy + 6), 4.5, 42, 48, "ochre", "lamp_white")
        b.slab(b.rect(cx2 - 5, cx2 + 5, dy + 2, dy + 12), 30, 50, "ochre2", rim="hazard_k")
        b.slab(b.disc(cx2, dy + 7, 3), 22, 30, "dark")
    pl = b.rect(-214, -100, -112, -44)
    b.slab(pl, 4, 12, "gunmetal", top="hdeck2", rim="steel2")
    b.boxes(-210, -102, -108, -46, 12, 0.88, 3)
    b.slab(b.rect(-172, -148, -50, -30), 6, 14, "steel2")
    for xx in (-60, 12, 84):
        b.radiators(xx, xx + 56, -126, -108, 7)
    b.girder((80, 88), (80, 125), 4, 12, 18, "steel2", "lamp_red")
    b.slab(b.rect(21, 139, 108, 112), 11, 15, "steel2")
    b.solar(20, 75, 98, 122, 14)
    b.solar(85, 140, 98, 122, 14)
    hull(b, -84, 30, 108, 12, 20); hull(b, -196, -112, 104, 12, 20, "ter_conc")
    b.slab(b.rect(-40, -30, 88, 100), 12, 24, "steel2"); b.slab(b.rect(-158, -148, 84, 96), 10, 24, "steel2"); b.slab(b.rect(-114, -82, 103, 109), 14, 24, "steel2")
    b.ports([20, 24], ("ter_conc", "ter_conc2", "steel2"), "window", "window_dim", every=4)
    b.done("trade", state, (214, 176, dy, half, 9))
    return b


# ----------------------------------------------------------- The Gatehouse

def dish(b, cx, cy, r, z, deep=12, skin="white2", lean=0.0):
    """A radio dish looking up: ribbed bowl, rim, a horn on three legs."""
    x, y = b.x, b.y
    d = np.hypot(x - cx, y - cy); a = np.arctan2(y - cy, x - cx)
    m = d < r
    b.slab(b.disc(cx, cy, r * 0.3), z - 10, z + 1, "steel2", rim="hazard")
    b.raise_to(m, z, z + 2 + deep * (d / r) ** 2, "ter_conc2")
    b.top(m, skin)
    b.top(m & (np.mod(a * 12 / np.pi, 2) < 0.14 + 1.2 / np.maximum(d, 4)), "steel2")
    for q in (0.38, 0.7):
        b.top(m & (np.abs(d - r * q) < 0.7), "steel2")
    b.top(m & (d > r - 2), "blue")
    b.top(m & (d > r - 1.1) & (np.mod(a * 10 / np.pi, 2) < 0.12), "lamp_amber")
    for k in range(3):
        an = k * 2.094 + 0.5
        for q in np.linspace(0.05, 0.96, 40):
            px, py = cx + np.cos(an) * r * q, cy + np.sin(an) * r * q
            zz = z + deep + 14 - 13 * q
            p = b.disc(px, py, 0.9)
            b.g[p, int(zz):int(zz) + 2] = V.M["steel2"]
    b.slab(b.disc(cx, cy, 3.4), z + deep + 9, z + deep + 17, "steel2", rim="lamp_amber")


def cross(b, cx, cy, s, z=None):
    """The hospital's mark, green on white."""
    x, y = b.x, b.y
    m = b.disc(cx, cy, s * 1.55)
    b.top(m, "white2"); b.top(m & (np.hypot(x - cx, y - cy) > s * 1.38), "teal")
    b.top((np.abs(x - cx) < s * 0.32) & (np.abs(y - cy) < s) | (np.abs(y - cy) < s * 0.32) & (np.abs(x - cx) < s), "atlas_green")


def ward(b, x0, x1, y0, y1, z0, z1):
    """A hospital wing: white, a glazed ridge, a row of lit windows."""
    m = b.rect(x0, x1, y0, y1)
    b.slab(m, z0, z1, "white2", rim="steel2")
    s = m & (b.y < y0 + 1.2)
    b.g[s & (np.mod(b.x - x0, 7) > 2), z0 + (z1 - z0) // 2:z1 - 4] = V.M["window"]
    b.g[m & ~b.inset(m, 1), z1 - 3:z1 - 2] = V.M["teal"]
    r = b.rect(x0 + 5, x1 - 5, (y0 + y1) / 2 - 4, (y0 + y1) / 2 + 4)
    b.slab(r, z1, z1 + 4, "steel2", top="glass", rim="ter_conc")
    b.top(b.inset(r, 1) & (np.mod(b.x, 6) < 1), "gunmetal")
    b.top(b.inset(r, 1) & (np.mod(b.x, 18) < 5), "window")


def beacon(b, cx, cy, z0, z1, r=9):
    """A lighthouse: a banded shaft and a great lamp under a cap."""
    x, y = b.x, b.y
    d = np.hypot(x - cx, y - cy)
    b.slab(d < r + 6, z0, z0 + 6, "ter_conc", rim="steel")
    b.slab(d < r, z0 + 6, z1 - 12, "white2")
    for z in range(z0 + 10, z1 - 14, 12):
        b.g[d < r, z:z + 5] = V.M["blue"]
    b.slab(d < r + 3, z1 - 12, z1 - 9, "steel2", rim="hazard")
    b.slab(d < r, z1 - 9, z1 - 1, "lamp_amber")
    a = np.arctan2(y - cy, x - cx)
    b.g[(d < r + 0.8) & (d > r - 1.5) & (np.mod(a * 6 / np.pi, 2) < 0.3), z1 - 9:z1] = V.M["steel2"]
    b.slab(d < r * 0.62, z1 - 1, z1 + 3, "ter_conc", rim="blue")
    b.slab(d < 2, z1 + 3, z1 + 6, "steel2")


def gate(state, cut=False):
    """The Gatehouse, a harbour of refuge: two curved arms round the berth, a
    lamp at the mouth, dishes at the head, the hospital on the north arm and
    the boat houses on the south one. Cut, what stands on its deck is left to
    line_decks.py."""
    b = Line(833, sy=284)
    x, y = b.x, b.y
    cx, cy = 20.0, -6.0
    d = np.hypot((x - cx) * 0.72, y - cy)
    a = np.arctan2(y - cy, (x - cx) * 0.72)
    arc = (d < 124) & (d > 82) & (np.abs(a) > 0.55)
    b.body(arc, 18)
    b.top(arc & (np.abs(d - 116) < 1.8), "blue")
    b.slab(arc & (d > 119.5), 18, 26, "ter_conc2", rim="steel")          # the sea wall
    b.top(arc & (d > 119.5) & (np.mod(a * 44 / np.pi, 2) < 0.12), "lamp_amber")
    for s in (-1, 1):                                                    # a round head at the end of each arm
        hx, hy = cx + np.cos(0.55) * 103 / 0.72, cy + np.sin(0.55 * s) * 103
        q = np.hypot(x - hx, y - hy)
        b.slab(q < 32, 4, 20, "ter_conc", rim="steel2")
        b.top((q < 29) & (q > 26), "blue")
        if s > 0 and not cut:
            beacon(b, hx, hy, 20, 70, 12)
        elif s < 0:
            b.slab(q < 20, 20, 32, "ter_conc2", rim="blue")
            b.pad(hx, hy, 17, 32, "hdeck", "hazard", "lamp_white")
    # the berth between them, on struts, its floor open to space at the head
    dy, half = -6.0, 40
    berth(b, -112, 206, dy, half, 60)
    v = np.abs(y - dy)
    bay = np.mod(x + 112, 34)
    hole = b.rect(-108, 24, dy - half, dy + half) & (bay > 7) & (v > 11) & (v < 32)
    b.g[hole] = 0
    b.slab(hole & (np.abs(np.abs(bay - 20.5) - (v - 11) * 0.6) < 1.5), 5, 8, "steel2")
    for xx in (-70, -10, 50):
        for s in (-1, 1):
            b.girder((xx, dy + s * half), (xx, dy + s * 84), 4, 5, 12, "steel2", "lamp_amber")

    def on(an, r=102):
        return cx + np.cos(an) * r / 0.72, cy + np.sin(an) * r

    px, py = on(np.pi)
    b.slab(b.disc(px, py, 36), 16, 20 if cut else 38, "ter_conc", rim="steel")
    b.top(b.disc(px, py, 33) & ~b.disc(px, py, 30), "blue")
    if not cut:
        dish(b, px, py, 33, 46, 12)
        for an in (2.42, -2.42):
            dish(b, *on(an), 17, 30, 7)
        ward(b, -62, 26, 82, 108, 18, 34)
        cross(b, 44, 96, 9)
        for k in range(3):                                               # the boat houses
            x0 = -58 + k * 42
            b.shed(x0, x0 + 34, -120, -96, 18, 30, stripe=True)
            b.top(b.rect(x0 + 4, x0 + 30, -95, -85) & (np.mod(x, 6) < 3), "hazard")
        b.tower(74, 92, 18, 54, 8)
    b.girder((-164, 0), (-216, 0), 5, 8, 14, "steel2", "lamp_red")
    for s in (-1, 1):
        b.slab(b.rect(-206, -200, *sorted((s * 4, s * 74))), 9, 13, "steel2")
        b.solar(-222, -184, *sorted((s * 10, s * 74)), 12)
    b.ports([12, 15, 22], ("ter_conc", "ter_conc2", "steel2"), "window", "window_dim", every=4)
    b.done("gate", state, (206, 60, dy, half, 9))
    return b


ALL = {"works": works, "trade": trade, "gate": gate, "works_slip": works_slip, "works_round": works_round, "works_frame": works_frame}

if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or list(ALL)
    states = [s for s in ("shut", "open") if "--" + s in sys.argv] or ["shut", "open"]
    for n in names:
        for s in states:
            ALL[n](s)
