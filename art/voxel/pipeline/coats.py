"""Ship paint: which parts of a player hull a coat of paint covers.

A scheme from the paint shop (refit.gd PAINTS) covers the hull's own plating
and keeps everything else: glass, engines, bare machinery, warning stripes,
chips, soot, grime and rust. This writes the table the shaders look it up in,
godot/assets/voxel/coats.png: 256 materials wide, a row per hull in the order
of HULLS in content.json. Red: what the material becomes (0 stays as it is,
100 the scheme's main colour, 200 its trim); green: how light it comes out
(128 = the colour itself), so plates, panels and seams still tell apart;
blue: how much of it the paint hides.

  python3 art/voxel/pipeline/coats.py

Run it after adding a hull to content.json or a plate colour to a maker.
"""
import json
import os

import numpy as np
from PIL import Image

import voxlib as V

MAIN, TRIM = 100, 200
# maker: (its plates, its accents)
MAKERS = {
    "Optimus": (("opt_yellow", "opt_yellow2", "hazard"), ("opt_iron", "opt_iron2")),
    "WarTech": (("war_gun", "war_gun2", "steel", "steel2", "radiator"), ("war_red", "war_red2")),
    "Helix": (("helix_white", "helix_white2", "atlas_cream2"), ("helix_cyan", "blue2", "corv_navy")),
    "Atlas": (("atlas_cream", "atlas_cream2", "atlas_green", "atlas_green2"), ()),
    "Corvane": (("corv_navy", "corv_navy2", "blue2", "white2"), ("corv_gold", "corv_gold2")),
    "Umbra": (("umbra_black", "umbra_black2", "war_gun", "war_gun2"), ("umbra_violet",)),
    "Tidewright": (("teal", "teal2", "atlas_green2", "ivory", "ivory2"), ("copper", "ochre", "ochre2")),
    "Halcyon": (("red", "red2", "war_red", "war_red2", "red_dark", "ivory", "ivory2"), ("brass", "gold", "gold2")),
    "System Security": (("helix_white", "helix_white2"), ("blue", "corv_navy", "corv_navy2")),
    "Oruun": (("oru_plum", "oru_plum2", "oru_plum3"), ("oru_lilac", "oru_lilac2", "gold", "gold2")),
    "Thessil": (("th_deep2", "th_dark", "th_dark2"), ("th_copper", "th_copper2")),
    "Unregistered": (("war_gun", "war_gun2", "gunmetal", "gunmetal2"), ("war_red", "ivory", "helix_white2")),
}
# old dirt, with some of the paint showing through it: how much
WORN = {"heat_gold": 0.55, "grime": 0.3}
SAFETY = ("orange", "orange2")           # every hull's safety paint: always trim
COLOUR = {n: np.array(V.hex_rgb(c)) / 255.0 for n, c, *_r in V.MATERIALS + V.BOOKS["thessil"]}


def lum(name):
    return float(COLOUR[name] @ (0.3, 0.55, 0.15))


def used(key):
    """How many columns of a hull each material tops."""
    path = os.path.join(V.OUT, "vx_ship_" + key)
    depth = json.load(open(path + ".json"))["depth"]
    im = np.asarray(Image.open(path + ".png").convert("RGBA"))
    top = im[:, :im.shape[1] // (1 + depth)]
    return np.bincount(top[..., 1][top[..., 3] > 127], minlength=256)


def shades(names, count):
    """How light each of these comes out: by how it compares with the rest."""
    n = np.array([count[V.M[q]] + 1.0 for q in names])
    light = np.array([lum(q) for q in names]) ** 0.6
    rel = light / (light @ n / n.sum())
    return {q: float(np.clip(r, 0.45, 1.4)) for q, r in zip(names, rel)}


def row(hull):
    out = np.zeros((256, 4), np.uint8)
    out[:, 3] = 255
    count = used(hull["key"])
    who = [m for m in MAKERS if m in hull["brand"]]
    main = [q for m in who for q in MAKERS[m][0]]
    trim = [q for m in who for q in MAKERS[m][1] if q not in main]
    main, trim = list(dict.fromkeys(main)), list(dict.fromkeys(trim)) + list(SAFETY)
    for part, names in ((MAIN, main), (TRIM, trim)):
        for q, s in shades(names, count).items():
            out[V.M[q], :3] = (part, round(s * 128), 235)
    for q, cover in WORN.items():
        out[V.M[q], :3] = (MAIN, 96, round(cover * 255))
    return out


def main():
    hulls = json.load(open(os.path.join(V.REPO, "godot", "content.json")))["HULLS"]
    img = np.stack([row(h) for h in hulls])
    Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, "coats.png"))
    print(len(hulls), "hulls")


if __name__ == "__main__":
    main()
