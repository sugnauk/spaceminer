"""Galaxy at Large: STATION ADS, the boards that tell you what only this
station sells (stations/station_ads.gd; the goods are keepsakes.py).

  vx_ad_<key>   a big lit board on legs, one per station: ONLY SOLD HERE, the
                special's name and the shop that has it. A ledge at
                its left end is left empty: the game stands the real thing there
  vx_ad_here    the low board at the foot of the special in the shop

Run from the repo root:
    python3 art/voxel/pipeline/station_ads.py [keys...] [--fast]

A special that changes its name needs its row in ADS changed too.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import finer as V  # noqa: E402
from shop_signs import _face, _legs, _tube, fit, lean, letters  # noqa: E402

W, H = 96, 36
FOOT_Z = 3
LEDGE = 22                      # room for the special, from the left edge

# key: the special, the colour of its light
ADS = {
    "kepler": ("RING DOCKS IN MINIATURE", "neon_amber"),
    "glacier": ("THE THING IN THE ICE", "neon_cyan"),
    "aurora": ("LIGHTFALL LAMP", "green_glow"),
    "concord_prime": ("SEAL OF THE SPIRES", "neon_cyan"),
    "highbank": ("VAULT RING DOOR", "neon_amber"),
    "free_port": ("THE LUCKY BROKER", "neon_amber"),
    "crossroads": ("FOUR LANES SIGN", "neon_pink"),
    "haven": ("HAVEN SHAFT", "neon_amber"),
    "outlaw_port": ("LANTERN MARKET STRING", "neon_red"),
    "narrows": ("TOLL LINE BEACON", "neon_red"),
    "abandoned_works": ("THE LAST EMPLOYEE", "neon_amber"),
    "ember": ("HEART OF THE CUT", "neon_red"),
    "clan_hold": ("WARLORD'S SEAT", "green_glow"),
    "anvil": ("SLAGFALL", "neon_red"),
    "cinder": ("CAGED FIRE DEVIL", "neon_red"),
    "ironwake": ("POCKET BELT", "green_glow"),
    "foundry": ("KEEL ON THE SLIP", "neon_cyan"),
    "vharr_hive": ("HEART OF THE CROWN", "neon_red"),
    "keth": ("SHELL SENTINEL", "neon_red"),
    "silith": ("CIRCUIT BLOOM", "neon_violet"),
    "broodfall": ("SLEEPING POD", "neon_red"),
    "vharr_gate": ("CUSTOMS EYE", "neon_amber"),
    "eidolon": ("KNOT OF THE FOLD", "neon_violet"),
    "pale_reach": ("PALE ARCH SHARD", "neon_violet"),
    "farwatch": ("WARDEN'S LISTENING SET", "green_glow"),
}


def bulbs(m, x0, x1, zs, y):
    """Show bulbs along the top and bottom, every other one lit."""
    for z in zs:
        for k, x in enumerate(range(int(x0), int(x1) + 1, 4)):
            m.dot(x, y, z, "fire_white" if k % 2 == 0 else "window_dim", 0.9)


def two_lines(s):
    """A long name broken where its halves are most alike."""
    if len(s) < 15:
        return [s]
    w = s.split()
    cuts = [(" ".join(w[:k]), " ".join(w[k:])) for k in range(1, len(w))]
    return list(min(cuts, key=lambda c: max(map(len, c)))) if cuts else [s]


def ad(key):
    item, glow = ADS[key]
    m = V.Model(W + 4, 24, H + 3)
    _legs(m, W, H)
    _face(m, W, H, "umbra_black", "gunmetal2")
    _tube(m, W, H, glow, -2.8)
    # the pale case the special stands in, so its shape reads, and its ledge
    x0, x1 = -W / 2 + 4, -W / 2 + 4 + LEDGE
    m.box(x0, -2.6, 6, x1, -1.8, H - 4, "steel2")
    m.box(x0 + 1, -2.9, 7, x1 - 1, -2.4, H - 5, "gunmetal2")
    m.block(x0 - 1, -11, 3, x1 + 1, -2, 5, "gunmetal", 0.6)
    m.box(x0, -11.4, 3.6, x1, -10.6, 4.4, glow)
    cx = (x1 + W / 2) / 2.0 - 0.5
    wide = W / 2 - x1 - 7
    a, cap = fit("ONLY SOLD HERE", wide, 8.0)
    letters(m, a, cx, H - 4.6 - cap, -2.0, 1.4, "neon_amber", "fire_deep")
    names = two_lines(item)
    z = 17.6 if len(names) == 2 else 14.5
    for n in names:
        b, _ = fit(n, wide, 5.0 if len(names) == 2 else 7.0)
        letters(m, b, cx, z, -2.0, 1.0, "fire_white")
        z -= 6.6
    c, _ = fit("AT HABITAT WORKS", wide - 4, 4.5)
    letters(m, c, cx, 5.4, -2.0, 0.6, glow)
    bulbs(m, x1 + 5, W / 2 - 5, (H - 3.0,), -2.9)
    m.soft = False
    return lean(m, W, H)


def here():
    """The board on the floor before the special in the shop."""
    w, h = 44, 11
    m = V.Model(w + 4, 12, h + 3)
    _legs(m, w, h)
    _face(m, w, h, "umbra_black", "gunmetal2")
    _tube(m, w, h, "neon_amber", -2.8, 0.8)
    a, cap = fit("ONLY SOLD HERE", w - 5, 5.0)
    letters(m, a, 0, FOOT_Z + (h - FOOT_Z - cap) / 2.0, -2.0, 1.2, "neon_amber", "fire_deep")
    m.soft = False
    return lean(m, w, h)




def main():
    names = [a for a in sys.argv[1:] if not a.startswith("-")] or ["here"] + list(ADS)
    fast = "--fast" in sys.argv
    for n in names:
        m = here() if n == "here" else ad(n)
        m.export("vx_ad_" + n, blend=not fast, preview=not fast)
        print("vx_ad_" + n, "%dx%dx%d" % (m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
