"""Galaxy at Large: NOSE KIT: what the makers' ships share ahead of their
screens, on top of bow_works.py: a palette for each maker, dark glass let
into the instrument bank, a tray of tools, a winch. For ship_noses.Nose;
places in tiles, heights in voxels over the deck.
"""
import math

PAL = {
    "hlx": dict(body="helix_white2", dark="gunmetal2", trim="helix_cyan", trim2="steel2", line="blue2", glow="helix_glow", hot="red2", warm="opt_yellow", face="helix_white"),
    "tid": dict(body="teal2", dark="gunmetal2", trim="copper", trim2="rusty", line="teal", glow="teal_glow", hot="red2", warm="ochre", face="ivory"),
    "opt": dict(body="opt_iron", dark="opt_iron2", trim="opt_yellow", trim2="opt_yellow2", line="steel2", glow="lamp_amber", hot="red2", warm="copper", face="ivory"),
    "crv": dict(body="corv_navy2", dark="gunmetal2", trim="corv_gold", trim2="corv_gold2", line="blue2", glow="teal_glow", hot="red2", warm="copper", face="ivory"),
    "umb": dict(body="war_gun2", dark="umbra_black", trim="umbra_violet", trim2="gunmetal2", line="gunmetal", glow="umbra_seam", hot="neon_pink2", warm="copper", face="ivory2"),
    "atl": dict(body="atlas_green", dark="gunmetal2", trim="atlas_cream", trim2="atlas_cream2", line="atlas_green2", glow="lamp_amber", hot="red2", warm="ochre", face="ivory"),
    "hal": dict(body="red2", dark="gunmetal2", trim="brass", trim2="gold2", line="ivory2", glow="lamp_amber", hot="teal2", warm="copper", face="ivory"),
    "war": dict(body="war_gun", dark="war_gun2", trim="war_red", trim2="war_red2", line="steel2", glow="ember", hot="lamp_red", warm="brass", face="ivory2"),
}

def flush(n, pal, x0, y0, x1, y1, z):
    """A pane of dark glass let into the bank, a thin trim round it. z: the bank's height."""
    n.box(x0, y0, x1, y1, z - 1, z + 1, pal["trim"])
    n.box(x0 + 0.045, y0 + 0.045, x1 - 0.045, y1 - 0.045, z - 1, z + 1, "empty")
    n.box(x0 + 0.045, y0 + 0.045, x1 - 0.045, y1 - 0.045, z - 2, z, "dark")

def spanner(n, x, y0, y1, z, mat="steel"):
    """Lying fore and aft: a ring at one end, a jaw at the other."""
    n.box(x - 0.025, y0 + 0.08, x + 0.025, y1 - 0.06, z, z + 2, mat)
    n.drum(x, y1 - 0.06, 2.6, z, z + 2, mat)
    n.drum(x, y1 - 0.06, 1.2, z, z + 2, "dark")
    for sx in (-1, 1):
        n.box(x + sx * 0.05 - 0.02, y0, x + sx * 0.05 + 0.02, y0 + 0.11, z, z + 2, mat)
    n.box(x - 0.06, y0 + 0.08, x + 0.06, y0 + 0.12, z, z + 2, mat)

def tray(n, pal, x0, y0, x1, y1, z):
    """The tools for all this, each in its clip in a tray let into the bank."""
    flush(n, pal, x0, y0, x1, y1, z)
    a, b = y0 + 0.09, y1 - 0.09
    x, k = x0 + 0.13, 0
    while x < x1 - 0.09:
        if k % 3 == 0:
            spanner(n, x, a, b, z)
        else:                                                    # a driver, a torch
            mid = a + (b - a) * 0.5
            n.box(x - 0.015, a, x + 0.015, mid, z, z + 1.5, "steel")
            n.box(x - 0.04, mid, x + 0.04, b, z, z + 2.5, pal["hot"] if k % 3 == 1 else pal["warm"])
        x, k = x + 0.16, k + 1
    y = (y0 + y1) / 2
    n.box(x0 + 0.05, y - 0.02, x1 - 0.05, y + 0.02, z, z + 3, pal["trim2"])

def winch(n, pal, x, y, r, wide, line="fabric_oat", line2="fabric_oat2"):
    """A drum of line lying across the ship: `wide` tiles between its cheeks."""
    h = wide / 2.0
    n.axle(x - h, x + h, y, r - 5, r + 1, line2)
    k = 0
    while -h + 0.03 + k * 0.095 < h - 0.05:
        a = x - h + 0.03 + k * 0.095
        n.axle(a, a + 0.05, y, r - 4, r + 1, line)
        k += 1
    for sx in (-1, 1):
        a, b = sorted((x + sx * h, x + sx * (h + 0.1)))
        n.axle(a, b, y, r, r + 1, pal["trim"])
        for t in range(8):                                       # holes round the cheek, seen from over it
            q = t * math.tau / 8
            n.box(a, y + math.cos(q) * (r - 4) / 32 - 0.03, b, y + math.cos(q) * (r - 4) / 32 + 0.03, r + 1 + math.sin(q) * (r - 2) - 1.5, r + 1 + math.sin(q) * (r - 2) + 1.5, pal["trim2"])
        a, b = sorted((x + sx * (h + 0.1), x + sx * (h + 0.34)))
        n.box(a, y - 0.2, b, y + 0.2, 0, r + 5, pal["body"])
        n.box(a, y - 0.2, b, y + 0.2, r + 4, r + 6, pal["trim2"])
        n.drum((a + b) / 2, y, 2.2, r + 6, r + 8, pal["trim"])
