"""The harbour round your home base (godot/src/stations/harbour_view.gd lays it
out and draws it): one set for each kind of base, in base_hull.py's materials.

  python3 harbour.py [yard|frost|forge|rock ...] [--only=quay,tower]

vx_hb_<style>_quay            a length of quay along x, 240 world units, a walk under glass on it
vx_hb_<style>_knee            the round corner between two quays, and the end of the last one
vx_hb_<style>_tower           an eight-sided tower between two stretches of the ring, over a spoke
vx_hb_<style>_arm_<s,m,l,xl><l,r>  a berth's left and right arm, out along +y, with clamps for the ship between them
vx_hb_<style>_tram            the car that runs along the ring
"""
import sys, math
import numpy as np
import base_hull            # its LOOKS: yard, frost, forge, rock
import spacedock
from spacedock import Piece

D = 13                      # the deck, as high as the base's own body
KNEE = 21
ARMS = {"s": 50, "m": 84, "l": 126, "xl": 176}      # how long


def quay(st):
    n = 120
    p = Piece(st, n, 40, 50, 1.0, 1, 2.0)
    W = n / 2
    ay = np.abs(p.y)
    c = ay < 15
    p.slab(ay < 8, 0, 5, "dark2")
    p.slab(ay < 12, 3, 9, "dark", top="metal2")
    p.slab(c, 8, D, "hull", top="deck")
    p.g[c & (ay > 14), 10] = p.c("glow2")
    p.top(c & (ay > 12), "trim")
    p.top(c & (ay > 12) & (ay < 13), "trim2")
    p.plates(ay < 12, 12, 8, alt="deck2", seam="dark", share=0.5)
    # the covered walk down the middle
    p.slab(ay < 5, D, D + 5, "hull", rim="trim2", bevel=True)
    d = ay / 4.2
    r = d < 1
    z = (D + 5 + 4 * np.sqrt(np.clip(1 - d ** 2, 0, 1))).astype(int)
    i, j = np.nonzero(r)
    p.g[i, j, z[i, j]] = p.c("glass")
    p.g[i, j, z[i, j] - 1] = p.c("glow2")
    i, j = np.nonzero(r & (np.mod(np.floor(p.x + 300), 10) < 1.5))
    p.g[i, j, z[i, j]] = p.c("alt")
    # the tram's rails on the inner side, plant and pipes on the outer
    for v in (7.6, 10.4):
        p.slab((np.abs(p.y - v) < 0.6), D, D + 1, "metal")
    side = (p.y < -6.5) & (p.y > -11.5)
    p.greeble(side, 16, size=(2, 6), tall=4)
    p.pipe([(-W, -10.5), (W, -10.5)], D)
    p.lamps([(x, s * 13.3) for x in np.arange(-W + 10, W, 20) for s in (-1, 1)])
    p.dirt(0.5, ("deck", "deck2"))
    p.export("vx_hb_%s_quay" % st, 1)


def knee(st):
    p = Piece(st, 48, 48, 40, 1.0, 3, 2.0)
    p.slab(p.disc(0, 0, 11), 0, 5, "dark2")
    p.slab(p.disc(0, 0, 16), 3, 9, "dark", top="metal2")
    a = p.disc(0, 0, KNEE)
    p.slab(a, 8, D + 1, "hull", top="deck")
    p.g[p.rim(a), 10] = p.c("glow2")
    p.top(p.rim(a, 3), "trim")
    p.top(p.disc(0, 0, KNEE - 2, KNEE - 3), "trim2")
    p.plates(p.disc(0, 0, KNEE - 3), 9, 7, alt="deck2", seam="dark", share=0.5)
    p.slab(p.disc(0, 0, 12), D + 1, D + 6, "hull", rim="trim2", bevel=True)
    p.dome(0, 0, 10, D + 6, 6, "glass", 6, "alt")
    p.lamps([(math.cos(t) * (KNEE - 2), math.sin(t) * (KNEE - 2)) for t in np.arange(6) * math.tau / 6])
    p.dirt(0.5, ("deck", "deck2"))
    p.export("vx_hb_%s_knee" % st, 1)


def tower(st):
    p = Piece(st, 72, 72, 90, 1.0, 5, 2.0)
    t8 = math.pi / 8
    a = p.ngon(0, 0, 33, 8, t8)
    p.slab(p.inset(a, 6), 0, 5, "dark2")
    p.slab(p.inset(a, 3), 3, 9, "dark", top="metal2")
    p.slab(a, 8, D + 1, "hull", top="deck")
    p.g[p.rim(a), 10] = p.c("glow2")
    p.top(p.rim(a, 3), "trim")
    p.plates(p.inset(a, 3), 11, 9, alt="deck2", seam="dark", share=0.5)
    for r, z0, z1, m in ((20, D + 1, 24, "hull"), (14, 24, 40, "alt"), (17, 40, 48, "hull")):
        q = p.ngon(0, 0, r, 8, t8)
        p.slab(q, z0, z1, m, rim="trim", bevel=True)
        p.plates(p.inset(q, 2), 9, 7)
    p.g[p.rim(p.ngon(0, 0, 17, 8, t8)), 42:46] = p.c("lit")
    p.dome(0, 0, 9, 48, 6, "alt", 8, "trim2")
    p.mast(0, 0, 18)
    p.dish(9, -8, 6, 3)
    p.windows(16, 38, 4, share=0.7)
    p.greeble(p.inset(a, 3) & ~p.ngon(0, 0, 22, 8, t8), 22, size=(2, 5), tall=5)
    p.lamps([(math.cos(t) * 30, math.sin(t) * 30) for t in np.arange(8) * math.tau / 8 + t8])
    p.dirt(0.5, ("deck", "deck2", "hull"))
    p.export("vx_hb_%s_tower" % st, 1)


def arm(st, cls, s):
    """One arm of a berth, along +y; its clamps reach towards the ship, to -s along x."""
    n = ARMS[cls]
    p = Piece(st, 44, n + 10, 30, 1.0, n + s, 2.0)
    y0 = -n / 2 - 5
    q = p.rect(-5, 5, y0, n / 2)
    p.slab(p.inset(q, 2), 2, 8, "dark")
    p.slab(q, 7, D - 1, "hull", top="deck")
    p.top(p.rim(q), "trim")
    k = p.rect(-2, 2, y0, n / 2 - 5)
    p.top(k & (np.mod(np.floor(p.y + 300), 8) < 5), "hazard")
    t = p.rect(-5, 5, n / 2 - 9, n / 2)
    p.slab(t, D - 1, D + 8, "alt", rim="trim", bevel=True)
    p.greeble(p.inset(t, 1), 3, size=(2, 4), tall=3)
    for f in (0.15, 0.62):                                   # clamps
        cy = y0 + n * f + 6
        p.slab(p.rect(-5, 5, cy - 4, cy + 4), D - 1, D + 5, "dark", rim="trim2", bevel=True)
        p.slab(p.rect(*sorted((-s * 4, -s * 13)), cy - 1.6, cy + 1.6), D + 1, D + 4, "metal", top="metal2")
        p.slab(p.rect(*sorted((-s * 13, -s * 16)), cy - 4, cy + 4), D, D + 5, "trim")
    p.lamps([(0, n / 2 - 2), (0, 0)], "lamp_green")
    p.dirt(0.5, ("deck", "hull"))
    p.export("vx_hb_%s_arm_%s%s" % (st, cls, "r" if s > 0 else "l"), 1)


def tram(st):
    p = Piece(st, 22, 10, 12, 1.0, 9, 2.0)
    a = p.rect(-9, 9, -3, 3)
    p.slab(a, 0, 2, "dark")
    p.slab(a, 2, 7, "hull", top="alt", bevel=True)
    p.g[p.rim(a), 4:6] = p.c("lit")
    p.top(p.rect(-9, 9, -1, 1), "trim")
    for s in (-1, 1):
        p.slab(p.rect(*sorted((s * 7, s * 9)), -3, 3), 2, 6, "trim")
    p.export("vx_hb_%s_tram" % st, 1)


PIECES = {"quay": quay, "knee": knee, "tower": tower, "tram": tram, **{"arm_" + c + "lr"[s > 0]: (lambda st, c=c, s=s: arm(st, c, s)) for c in ARMS for s in (-1, 1)}}

if __name__ == "__main__":
    only = [k for a in sys.argv[1:] if a.startswith("--only=") for k in a[7:].split(",")]
    for s in [a for a in sys.argv[1:] if not a.startswith("--")] or ("yard", "frost", "forge", "rock"):
        for key, fn in PIECES.items():
            if not only or key in only:
                fn(s)
