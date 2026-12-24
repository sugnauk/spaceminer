"""Landing gear that comes down out of a ship's belly, a design per maker
(voxel). Drawn by godot/src/art/landing_gear.gd (STYLES there). Run from the
repo root, then import in Godot:

    python3 art/voxel/pipeline/gear_legs.py [opt war hlx atl crv umb tid hal sec gaf ths oru]

vx_gear_<style>_0..11   one foot: 0 folded up in its well, 7 down and hanging,
                        8..11 taking the ship's weight (the hull sinks by SINK
                        and its lights come up on the ground).

  opt  Optimus: a crawler block between two pistons, amber running lights
  war  WarTech: a faceted armour blade with a red slit down it
  hlx  Helix: a white ring round a cyan repulsor, the hull held on its light
  atl  Atlas: twin magnet plates under a square jack, green light bars
  crv  Corvane: a navy sled with gold rails and a blue keel light
  umb  Umbra: black blade skids out of sight, floating on a violet field
  tid  Tidewright: a copper-banded pressure pod on teal jets
  hal  Halcyon: a slender ivory boat with brass rails and a warm light
  sec  System Security: a white wedge skid, red and blue light bars
  gaf  Unregistered: mismatched plates bolted round a stolen repulsor
  oru  the Oruun: a slender plum boat with gold rails and gold light
  ths  the Thessil: a dark green pod bound in copper, on pink light

The foot stands on the middle of the grid, +x out from the ship and y along
it; the same leg serves both sides, so every design is the same fore and aft.
What shows from above is its outer half, past the edge of the hull: that is
where the shape and the lights are. One small `orange` part takes the ship's
own paint.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from docking import rod, smooth  # noqa: E402
from wreckage import points  # noqa: E402

FRAMES, DOWN = 12, 8             # the first 8 bring it down
SINK = 8                         # fine voxels the hull sinks onto its legs
BELLY = 16                       # the same for a hidden design
HULL = 21                        # the underside of the hull once it is parked


class Foot:
    """One frame. e 0..1 how far it is out, s 0..1 how loaded; z off the
    sole, x and y from the middle, both already opened out to size."""

    def __init__(self, k):
        t = min(1.0, k / (DOWN - 1))
        self.s = max(0.0, (k - DOWN + 1) / (FRAMES - DOWN))
        self.e = smooth(0.0, 0.7, t)             # down first, then it opens
        self.o = smooth(0.35, 1.0, t)
        self.m = V.Model(34, 56, 36)
        self.p = points(self.m)
        self.top = HULL + SINK * (1 - self.s)
        self.base = (self.top - 9.0) * (1 - self.e)
        self.x, self.y = self.p[..., 0], self.p[..., 1]
        self.z = self.p[..., 2] - self.base
        self.len = 0.55 + 0.45 * self.o
        self.w = 0.7 + 0.3 * self.o

    def fill(self, where, z0, z1, mat):
        self.m.fill(where & (self.z > z0) & (self.z < z1), mat)

    def piston(self, y, r, z0, mat, sleeve, x=-3.0):
        """A ram from the foot up into the hull, its sleeve sliding down."""
        a, b = [x, y, self.base + z0], [x - 1.0, y, self.top]
        rod(self.m, a, b, r, mat)
        mid = self.top - (self.top - self.base - z0) * (0.45 + 0.2 * self.s)
        rod(self.m, [x - 0.6, y, mid], b, r + 1.4, sleeve)

    def halo(self, shape, mats):
        """Its light on the ground: rings of shape (a distance past the
        sole's edge), bright then dim, broken up as they fade."""
        if self.s <= 0:
            return
        ix, iy = np.floor(self.x), np.floor(self.y)
        near = (shape > 0) & (shape <= 1.0)
        far = (shape > 1.0) & (shape <= 1.0 + 3.0 * self.s) & ((ix + iy) % 2 < 1)
        low = (self.p[..., 2] < 1.0)
        self.m.fill(near & low, mats[0], only_empty=True)
        self.m.fill(far & low, mats[1], only_empty=True)

    def lit(self, on, off):
        return on if self.s > 0 else off

    def done(self):
        self.m.extra.update({"fine": 0.5, "sink": SINK, "foot": [0.0, round(float(self.base), 1)]})
        return self.m


class Hidden:
    """One frame of gear that drops straight out of the belly and stays out of
    sight (HIDDEN in landing_gear.gd): centred on its foot, x out from the ship and y along
    it. e: how far it is out; foot_z: the bottom of its foot, FLOAT over the
    deck once down; sh_z: the belly, which sinks by SINK under the weight."""
    FLOAT = 3.0

    def __init__(self, k):
        t = min(1.0, k / (DOWN - 1))
        self.s = max(0.0, (k - DOWN + 1) / (FRAMES - DOWN))
        self.e = smooth(0.1, 1.0, t)
        self.m = V.Model(20, 50, 48)
        self.p = points(self.m)
        self.sh_z = BELLY + SINK * (1 - self.s)
        self.foot_z = (self.sh_z - 4.0) * (1 - self.e) + self.FLOAT * self.e

    def done(self):
        self.m.extra.update({"fine": 0.5, "sink": SINK, "foot": [0, 0], "shoulder": [0, BELLY]})
        return self.m


def lozenge(x, y, w, h, cut):
    """Distance past the edge of a box w by h with its corners cut."""
    return np.maximum(np.maximum(np.abs(x) - w, np.abs(y) - h), (np.abs(x) + np.abs(y) - (w + h - cut)) * 0.7071)


def boat(x, y, w, h, power=2.0):
    """Distance past the edge of a hull shape, pointed at both ends."""
    wide = w * np.clip(1 - np.clip(np.abs(y) / h, 0, 1) ** power, 0, 1)
    return np.maximum(np.abs(x) - wide, np.abs(y) - h)


def opt(k):
    g = Foot(k)
    w, h = 9.0 * g.w, 17.0 * g.len
    d = lozenge(g.x, g.y, w, h, 5.0)
    g.fill(d < 0, 0, 5, "opt_iron2")
    g.fill((d < 0) & (d > -1.6) & (np.floor((g.y + 60) / 3.0) % 2 < 1), 0, 3, "bare_metal")     # crawler links
    g.fill(d < -1.6, 4, 7, "opt_yellow")
    g.fill((d < -1.6) & (np.abs(g.y) < 7.0 * g.len), 4, 7.1, "opt_iron")
    g.fill((d < -1.6) & (np.abs(np.abs(g.y) - 9.0 * g.len) < 1.1), 4, 7.2, "hazard_k")
    g.fill((np.abs(g.x - w + 3.2) < 1.0) & (np.abs(g.y) < 5.4 * g.len), 6, 8.2, g.lit("lamp_amber", "window_dim"))
    g.fill((np.abs(g.x - 1.0) < 2.0) & (np.abs(g.y) < 2.2), 6, 8.6, "orange")
    for y in (-8.0, 8.0):
        g.piston(y * g.len, 2.2, 5, "bare_metal", "opt_iron2")
    g.halo(d, ("neon_amber", "neon_amber2"))
    return g.done()


def war(k):
    g = Foot(k)
    w, h = 9.5 * g.w, 23.0 * g.len
    d = boat(g.x, g.y, w, h, 1.0)               # a long diamond, all straight edges
    d = np.maximum(d, np.abs(g.x) - w * 0.72)
    up = np.clip(-d * 1.15, 0, 7.0)             # sloped like armour plate
    g.fill((d < 0) & (g.z < 2.0 + up), 0, 10, "war_gun")
    g.fill((d < 0) & (d > -1.3), 0, 2.4, "war_gun2")
    g.fill((d < 0) & (g.z < 2.0 + up) & (np.abs(np.abs(g.y) - h * 0.42) < 0.9), 1, 10, "war_gun2")
    slit = (np.abs(g.x - w * 0.38) < 0.9) & (np.abs(g.y) < h * 0.36)
    g.fill(slit & (g.z < 3.0 + up), 2, 11, g.lit("red_glow", "red_glow_dim"))
    g.fill((np.abs(g.y) > h * 0.86) & (d < 0.6) & (np.abs(g.x) < 1.6), 0, 2.6, "bare_metal")
    g.fill((np.abs(g.x + 1.0) < 1.8) & (np.abs(g.y) < 3.0) & (d < 0), 6, 9.6, "orange")
    g.piston(-5.0 * g.len, 1.8, 6, "gunmetal", "war_gun2")
    g.piston(5.0 * g.len, 1.8, 6, "gunmetal", "war_gun2")
    g.halo(d, ("neon_red", "neon_red2"))
    return g.done()


def hlx(k):
    g = Foot(k)
    R, h = 9.5 * g.w, 6.5 * g.len               # a long ring: straight sides, round ends
    r = np.hypot(g.x, np.maximum(np.abs(g.y) - h, 0))
    d = r - R
    lift = 2.0 * g.s                             # it floats just off the deck
    tube = np.hypot(r - (R - 2.6), g.z - 3.4 - lift)
    g.m.fill(tube < 2.8, "helix_white")
    g.m.fill((tube < 2.8) & (g.z < 2.4 + lift), "helix_white2")
    g.m.fill((tube < 2.9) & (np.abs(g.y) < 1.4) & (g.x > 0), "orange")
    g.fill(d < -5.0, 2.0 + lift, 3.4 + lift, "helix_cyan")
    g.fill((d < -5.0) & (np.floor((g.y + 60) / 2.0) % 2 < 1), 3.0 + lift, 4.4 + lift, g.lit("helix_glow", "neon_cyan2"))
    g.m.fill((np.abs(tube - 2.8) < 0.8) & (np.abs(r - R + 2.6) < 0.8) & (g.z > 5 + lift) & (np.abs(g.y) > 3), g.lit("helix_glow", "helix_cyan"))
    for y in (-1, 1):                            # slim vanes hold it to the hull
        a = [-R + 3.0, y * (h + 1.0), g.base + 5 + lift]
        rod(g.m, a, [-3.0, y * 3.0, g.top], 1.5, "helix_white2")
    g.halo(d, ("neon_cyan", "neon_cyan2"))
    return g.done()


def atl(k):
    g = Foot(k)
    w, h = 9.0 * g.w, 7.6
    gap = 1.6 + 8.4 * g.o                        # two plates that part as it lands
    d = np.minimum(lozenge(g.x, g.y - gap, w, h, 2.6), lozenge(g.x, g.y + gap, w, h, 2.6))
    g.fill(d < 0, 0, 3, "steel2")
    g.fill(d < -1.2, 2, 6, "atlas_green")
    g.fill((d < -1.2) & (d > -2.6), 5, 6.6, "atlas_cream")
    for y in (-gap, gap):                        # the magnet's coil showing through
        q = np.maximum(np.abs(g.x - 1.0), np.abs(g.y - y))
        g.fill(q < 3.4, 5, 7, "steel2")
        g.fill((q < 2.4), 6, 7.8, g.lit("green_glow", "green_glow_dim"))
        g.piston(y, 2.0, 5, "bare_metal", "atlas_green2", x=-5.0)
    g.fill((np.abs(g.y) < gap) & (np.abs(g.x + 2) < 2.4), 2, 7, "atlas_cream2")
    g.fill((np.abs(g.y) < 2.0) & (np.abs(g.x + 2) < 3.0), 2, 8, "orange")
    g.halo(d, ("green_glow_dim", "green_glow_dim"))
    return g.done()


def crv(k):
    g = Foot(k)
    w, h = 8.6 * g.w, 22.0 * g.len
    d = boat(g.x, g.y, w, h, 3.2)
    turn = 3.0 * np.clip(np.abs(g.y) / h - 0.72, 0, 1) / 0.28    # the ends sweep up
    z = g.z - turn
    g.m.fill((d < 0) & (z > 0) & (z < 3.4), "corv_navy2")
    g.m.fill((d < -1.6) & (z > 2) & (z < 5.4), "corv_navy")
    g.m.fill((d < 0) & (d > -1.6) & (z > 2) & (z < 4.4), "corv_gold")
    g.m.fill((d < -1.6) & (np.abs(np.abs(g.y) - h * 0.5) < 0.9) & (z > 3) & (z < 6.0), "corv_gold")
    g.m.fill((np.abs(g.x - w * 0.42) < 0.9) & (np.abs(g.y) < h * 0.36) & (z > 4) & (z < 6.4), g.lit("lamp_blue", "teal_glow_dim"))
    g.m.fill((np.abs(g.x) < 1.6) & (np.abs(g.y) < 1.8) & (z > 4) & (z < 6.8), "orange")
    g.piston(-7.5 * g.len, 1.9, 5, "corv_gold2", "corv_navy")
    g.piston(7.5 * g.len, 1.9, 5, "corv_gold2", "corv_navy")
    g.halo(d, ("neon_cyan", "neon_cyan2"))
    return g.done()


def umb(k):
    """Under the hull: a black blade skid along the ship that never touches
    the deck, held up by the violet field beneath it."""
    g = Hidden(k)
    z = g.foot_z
    top = g.sh_z
    q = g.p
    x, y, h = np.abs(q[..., 0]), np.abs(q[..., 1]), q[..., 2] - z
    # the door it drops out of, and two raked blades down to the skid
    g.m.fill((x < 5) & (y < 13) & (x + y * 0.5 < 9) & (q[..., 2] > top) & (q[..., 2] < top + 3), "umbra_black2")
    if top - z > 4:
        r = np.clip((q[..., 2] - z - 3) / max(top - z - 3, 1.0), 0, 1)
        blade = (np.abs(y - (12.0 - 7.0 * r)) < 2.6) & (h > 3) & (q[..., 2] <= top)
        g.m.fill(blade & (x < 1.8), "umbra_black")
        g.m.fill(blade & (np.abs(y - (12.0 - 7.0 * r)) < 0.6) & (x < 2.4) & (r > 0.1) & (r < 0.8), "neon_violet")
    # the skid: a long faceted blade, pointed at both ends
    half, wide = 23.0, 6.0
    edge = wide * np.clip((half - y) / 13.0, 0, 1)
    g.m.fill((x <= edge) & (h >= 0) & (h < 2), "umbra_black")
    g.m.fill((x <= edge - 1.6) & (h >= 2) & (h < 4), "umbra_black")
    g.m.fill((x <= edge - 3.2) & (h >= 4) & (h < 5), "umbra_black2")
    g.m.fill((x <= edge) & (x > edge - 1.1) & (h >= 1) & (h < 2), "umbra_violet")
    g.m.fill((x < 0.9) & (y > 7) & (y < 19) & (h >= 4) & (h < 5), "neon_violet")
    g.m.fill((x < 1.2) & (y > 3) & (y < 6) & (h >= 4) & (h < 6), "orange")
    if g.e > 0.6:                # the field: emitters, then light on the deck
        g.m.fill((x <= edge - 2.0) & (h >= -1) & (h < 0) & (np.floor(y / 3.0) % 2 < 1), "neon_violet")
        spread = edge + 2.2 * (g.e - 0.6) / 0.4
        g.m.fill((x <= spread) & (y < half + 1) & (q[..., 2] >= 0) & (q[..., 2] < 1), "umbra_violet")
    return g.done()


def tid(k):
    g = Foot(k)
    R, h = 8.4 * g.w, 9.5 * g.len
    r = np.hypot(g.x, np.maximum(np.abs(g.y) - h, 0))
    d = r - R
    dome = np.hypot(r, (g.z - 2.0) * 1.15)
    g.m.fill((dome < R) & (g.z > 1.6), "teal")
    g.fill(d < 0, 0, 2.4, "gunmetal2")
    for y in (-h, 0.0, h):
        g.m.fill((np.hypot(g.x, (g.z - 2.0) * 1.15) < R + 0.9) & (np.abs(g.y - y) < 1.3) & (g.z > 0), "copper")
    port = np.abs(np.abs(g.y) - h * 0.5)         # lit ports along its flank
    g.m.fill((dome < R + 0.5) & (port < 1.5) & (np.abs(g.x - R * 0.62) < 1.5) & (g.z > 2), g.lit("teal_glow", "teal_glow_dim"))
    g.m.fill((dome < R + 0.6) & (np.abs(g.y) < 1.3) & (np.abs(g.x - 2.0) < 1.6) & (g.z > 4), "orange")
    g.piston(0.0, 3.2, 7, "bare_metal", "copper2" if "copper2" in V.M else "copper")
    g.halo(d, ("teal_glow_dim", "teal_glow_dim"))
    return g.done()


def hal(k):
    g = Foot(k)
    w, h = 7.6 * g.w, 25.0 * g.len
    d = boat(g.x, g.y, w, h, 2.0)
    turn = 5.0 * np.clip(np.abs(g.y) / h - 0.6, 0, 1) ** 2 / 0.16
    z = g.z - turn
    g.m.fill((d < 0) & (z > 0) & (z < 2.6), "brass")
    g.m.fill((d < -1.2) & (z > 1) & (z < 3.0 + np.clip(-d, 0, 4) * 0.8), "ivory")
    g.m.fill((np.abs(g.x) < 0.9) & (np.abs(g.y) > h * 0.3) & (d < -1.0) & (z > 2) & (z < 7), "red2")
    g.m.fill((np.abs(g.x - w * 0.36) < 1.0) & (np.abs(g.y) < h * 0.26) & (z > 2) & (z < 6.4), g.lit("window", "window_dim"))
    g.m.fill((np.abs(g.x) < 1.4) & (np.abs(g.y) < 1.6) & (z > 2) & (z < 7.2), "orange")
    for y in (-1, 1):                            # two swept brass stays
        rod(g.m, [-1.5, y * 11.0 * g.len, g.base + 5], [-4.0, y * 4.0, g.top], 1.6, "brass")
    g.halo(d, ("neon_amber", "neon_amber2"))
    return g.done()


def sec(k):
    g = Foot(k)
    w, h = 9.0 * g.w, 19.0 * g.len
    d = lozenge(g.x, g.y, w, h, 8.0)
    up = np.clip(-d * 0.9, 0, 4.2)
    g.fill((d < 0) & (g.z < 2.4 + up), 0, 9, "white")
    g.fill((d < 0) & (d > -1.6), 0, 2.6, "blue")
    g.fill((d < -2) & (np.abs(np.abs(g.y) - h * 0.66) < 1.3) & (g.z < 2.6 + up), 2, 9, "blue2")
    bar = (np.abs(g.x - w * 0.45) < 1.2) & (np.abs(g.y) < h * 0.46)
    g.fill(bar, 3, 7.6, "corv_navy2")
    for i, y in enumerate((-h * 0.3, 0.0, h * 0.3)):
        dot = bar & (np.abs(g.y - y) < h * 0.12)
        mat = ("lamp_red", "lamp_white", "lamp_blue")[i]
        g.fill(dot, 5, 8.6, mat if g.s > 0 or i == 1 else ("red_glow_dim", "", "neon_cyan2")[i])
    g.fill((np.abs(g.x + 2.0) < 1.4) & (np.abs(g.y) < 1.8), 4, 8.4, "orange")
    g.piston(-7.0 * g.len, 2.0, 5, "steel", "white2")
    g.piston(7.0 * g.len, 2.0, 5, "steel", "white2")
    g.halo(d, ("neon_cyan", "neon_cyan2"))
    return g.done()


def gaf(k):
    g = Foot(k)
    R = 7.0 * g.w
    r = np.hypot(g.x, g.y)
    part = 1.5 + 8.5 * g.o
    d = r - R
    for y, w, h, mat, rim in ((-part, 9.0, 7.0, "rust2", "rusty"), (part, 8.0, 7.6, "war_gun2", "bare_metal")):
        q = lozenge(g.x + (1.0 if y > 0 else 0.0), g.y - y, w * g.w, h, 3.4)
        g.fill(q < 0, 0, 4, mat)
        g.fill((q < 0) & (q > -1.3), 2, 4.8, rim)
        bolt = np.hypot(np.abs(g.x) - 4.6, np.abs(g.y - y) - 3.4) < 0.9
        g.fill(bolt, 3, 5.6, "ivory2")
        d = np.minimum(d, q)
    g.fill(r < R, 0, 5, "hazard_k")              # the stolen repulsor between them
    g.fill((r < R) & (r > R - 1.6), 3, 6.4, "bare_metal")
    g.fill(r < R - 2.6, 4, 6.4, g.lit("neon_amber", "neon_amber2"))
    g.fill((np.minimum(np.abs(g.x), np.abs(g.y)) < 0.8) & (r < R - 1), 5, 7.2, "war_gun2")
    g.fill((np.abs(g.x - 4.0) < 1.4) & (np.abs(g.y + part) < 2.4), 3, 5.4, "orange")
    g.piston(-8.0 * g.len, 2.0, 4, "bare_metal", "rusty")
    g.piston(8.0 * g.len, 2.4, 4, "steel2", "war_gun2")
    g.halo(d, ("neon_amber", "neon_amber2"))
    return g.done()


THS_SWAP = {"teal": "th_dark", "teal2": "th_dark2", "copper": "th_copper", "copper2": "th_copper2", "bare_metal": "th_copper2",
            "teal_glow": "th_bloom", "teal_glow_dim": "th_petal2"}


def ths(k):
    """Tidewright's pod in the Thessil's colours."""
    m = tid(k)
    m.book = "thessil"
    swap = np.arange(256, dtype=m.g.dtype)
    for a, b in THS_SWAP.items():
        if a in V.M:
            swap[V.M[a]] = V.M[b]
    m.g = swap[m.g]
    return m


ORU_SWAP = {"brass": "gold", "ivory": "oru_lilac", "red2": "oru_plum2", "window": "oru_glow", "window_dim": "oru_glow2"}


def oru(k):
    """Halcyon's boat in the Oruun's colours."""
    m = hal(k)
    swap = np.arange(256, dtype=m.g.dtype)
    for a, b in ORU_SWAP.items():
        swap[V.M[a]] = V.M[b]
    m.g = swap[m.g]
    return m


STYLES = {"opt": opt, "war": war, "hlx": hlx, "atl": atl, "crv": crv, "umb": umb, "tid": tid, "hal": hal, "sec": sec, "gaf": gaf, "ths": ths, "oru": oru}


def main(only=()):
    for name, fn in STYLES.items():
        if not only or name in only:
            for k in range(FRAMES):
                fn(k).export("vx_gear_%s_%d" % (name, k), blend=False, preview=False)


if __name__ == "__main__":
    main(sys.argv[1:])
