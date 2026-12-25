"""The one-off ships of the auction houses (careers/auctions.gd): six hulls
with a past. Each is one of the game's ships in colours of its own, made from
that ship's finished model, so its guns, claws and wings, its fittings and
thrusters stay where they are and go on working.

  python3 art/voxel/pipeline/lots.py [names]

Run it after rebuilding one of these hulls (and after ship_parts, hull_fittings,
wings and rcs for it): kestrel, halberd, aurelia, packhorse, ghostrunner,
barnacle. Writes vx_ship_lot_<name> (.png and .json), the same without its
moving parts (_bare) and those of its parts that change colour
(vx_wk_lot_<name>_<n>).
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import voxlib as V
from coats import MAKERS
from fine_kit import Hull
from finer import MAX_SHEET

PX = V.VOXEL
ONE = ["..##..", ".###..", "..##..", "..##..", "..##..", ".####."]


class Sheet:
    """A finished model read back from its atlas: g[x, y, z] with y to port,
    and where each voxel is on the ship, in the units the hulls are drawn in.
    at: how far a part's own middle stands from the hull's."""
    heights, ink, decal, rect = Hull.heights, Hull.ink, Hull.decal, Hull.rect

    def __init__(self, name, at=(0, 0, 0)):
        self.man = json.load(open(os.path.join(V.OUT, name + ".json")))
        im = np.asarray(Image.open(os.path.join(V.OUT, name + ".png")).convert("RGBA"))
        self.sx, self.sy, self.sz = self.man["w"], self.man["h"], self.man["depth"]
        self.f = float(self.man.get("fine", 1.0))
        cells = im.reshape(self.sy, 1 + self.sz, self.sx, 4)
        self.top = cells[:, 0].copy()
        self.g = np.where(cells[:, 1:, :, 3] > 127, cells[:, 1:, :, 0], 0)[::-1].transpose(2, 0, 1).copy()
        self.was = self.g.copy()
        x = (np.arange(self.sx) + 0.5 - self.sx / 2) * self.f + at[0]
        y = (np.arange(self.sy) + 0.5 - self.sy / 2) * self.f - at[1]
        z = (np.arange(self.sz) + 0.5) * self.f + at[2]
        self.X, self.Y, self.Z = x[:, None, None], y[None, :, None], z[None, None, :]
        self.x2, self.y2 = np.broadcast_to(x[:, None], self.g.shape[:2]), np.broadcast_to(y[None, :], self.g.shape[:2])
        self.a2 = np.abs(self.y2)

    def swap(self, pairs, mask=True):
        """Materials for others, all at once."""
        was = self.g.copy()
        for a, b in pairs:
            self.g[(was == V.M[a]) & mask] = V.M[b]

    def coat(self, maker, main, trim, mask=True):
        """A maker's plates and accents in other colours, light and dark."""
        plates, accents = MAKERS[maker]
        accents = [q for q in accents if q not in plates] + ["orange", "orange2"]
        self.swap([(q, to[1 if q.endswith("2") else 0]) for names, to in ((plates, main), (accents, trim)) for q in names], mask)

    def fill(self, mask, mat):
        self.g[np.broadcast_to(mask, self.g.shape)] = V.M[mat]

    def save(self, name, **more):
        h = self.heights()
        new = h[:, ::-1].T
        old = (self.was != 0).any(2)[:, ::-1].T
        top = np.take_along_axis(self.g, np.maximum(h - 1, 0)[:, :, None], 2)[:, :, 0][:, ::-1].T
        changed = np.take_along_axis(np.pad(self.was, ((0, 0), (0, 0), (0, self.g.shape[2] - self.was.shape[2]))), np.maximum(h - 1, 0)[:, :, None], 2)[:, :, 0][:, ::-1].T != top
        self.top[..., 0] = np.where(new > 0, new, self.top[..., 0])
        self.top[..., 1] = np.where(changed, top, self.top[..., 1])
        self.top[..., 3] = np.where((new > 0) & ~old, 255, self.top[..., 3])
        sl = self.g.transpose(1, 2, 0)[::-1]
        out = np.zeros((self.sy, 1 + self.g.shape[2], self.sx, 4), np.uint8)
        out[:, 0] = self.top
        out[:, 1:, :, 0] = sl
        out[:, 1:, :, 3] = np.where(sl > 0, 255, 0)
        out = out.reshape(self.sy, -1, 4)
        assert out.shape[1] <= MAX_SHEET, "%s: %d wide" % (name, out.shape[1])
        Image.fromarray(out, "RGBA").save(os.path.join(V.OUT, name + ".png"))
        man = {**self.man, "name": name, "depth": int(self.g.shape[2]), **more}
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(man, f, indent=1)


def number_one(m):
    """The first Kestrel: bare metal, orange test bands, its number."""
    m.ink((np.abs(m.x2 + 18.5) < 8) & (np.abs(m.y2) < 6.5), "steel2")
    m.coat("WarTech", ("steel2", "bare_metal"), ("orange", "orange2"))
    m.ink((((m.x2 > 27) & (m.x2 < 31)) | ((m.x2 > 34) & (m.x2 < 37))) & (m.a2 < 9), "orange", only=("steel2", "bare_metal", "steel"))
    m.ink((m.a2 > 20) & (np.mod(np.floor(m.x2 / 3), 2) == 0), "orange", only=("steel2", "bare_metal", "orange2"))
    r = np.hypot(m.x2 + 18.5, m.y2)
    m.ink(r < 6.4, "helix_white")
    m.ink((r < 6.4) & (r > 5.4), "orange")
    m.decal(ONE, -18.5, 0, "dark", px=1.3)


def banner(m):
    """Vosk's Halberd: clan red and gold, one gun a grey replacement."""
    m.ink((np.abs(m.x2 + 13.5) < 6) & (m.a2 < 5.5), "steel2", only=("ivory", "ivory2", "white", "white2", "dark", "helix_white", "helix_white2"))
    port = (m.Y > 13) & (m.X > -14)
    m.coat("WarTech", ("red_dark", "war_red2"), ("gold", "gold2"), ~port)
    m.coat("WarTech", ("steel2", "bare_metal"), ("gunmetal", "gunmetal2"), port)
    red = ("red_dark", "war_red2")
    for a in (-34, -29):
        m.ink((m.x2 > a) & (m.x2 < a + 2.6) & (m.a2 < 12), "ivory", only=red)
    for a in (2, 9):
        m.ink((m.x2 > a) & (m.x2 < a + 3) & (m.y2 < -20), "ivory", only=red)


def evening(m):
    """An Aurelia built for a wedding: midnight blue under gilded ribs."""
    m.swap([("red", "corv_navy"), ("red2", "corv_navy"), ("war_red", "corv_navy2"), ("war_red2", "corv_navy2"),
            ("red_dark", "umbra_black"), ("ivory", "gold2"), ("ivory2", "gold2"), ("brass", "gold")])


def yards(m):
    """A Packhorse mended by six makers, a section in each one's colours."""
    for a, b, (main, dark) in ((-99, -46, ("corv_navy", "corv_navy2")), (-46, -24, ("opt_yellow", "opt_yellow2")),
                               (-24, -3, ("war_red", "war_red2")), (-3, 19, ("helix_white", "helix_white2")), (19, 33, ("teal", "teal2"))):
        m.swap([("atlas_green", main), ("atlas_green2", dark), ("atlas_cream", main), ("atlas_cream2", dark)], (m.X >= a) & (m.X < b))


def noname(m):
    """A Ghostrunner with its name, number and crest painted out."""
    m.coat("Umbra", ("umbra_black", "umbra_black2"), ("gunmetal", "gunmetal2"))
    for r in (m.rect(-26, -10, 4, 9), (np.abs(m.x2 - 12) < 6) & (m.a2 < 3), (m.x2 > -18) & (m.x2 < -6) & (m.y2 > 13) & (m.y2 < 20),
              (m.x2 > -14) & (m.x2 < -3) & (m.y2 < -13) & (m.y2 > -19)):
        m.ink(r, "gunmetal", only=("umbra_black", "umbra_black2"))
    m.ink((m.x2 > -24) & (m.x2 < -20) & (m.a2 > 4.5) & (m.a2 < 8), "gunmetal2", only=("gunmetal",))


def lamp(m):
    """A rescue Barnacle, white and red with a harbour light on her back."""
    m.swap([("teal2", "helix_white"), ("teal", "helix_white2"), ("copper", "war_red"), ("ivory", "helix_white2"), ("ochre", "war_red"), ("ochre2", "war_red2")])
    if m.sz < 60:
        return                              # an arm
    m.ink((m.x2 > 6) & (m.x2 < 13), "war_red", only=("helix_white", "helix_white2"))
    z0 = float(m.heights()[int(-3 / m.f + m.sx / 2), m.sy // 2]) * m.f
    top = min(int((z0 + 13) / m.f) + 1, MAX_SHEET // m.sx - 1)
    m.g = np.pad(m.g, ((0, 0), (0, 0), (0, max(0, top - m.sz))))
    z = ((np.arange(m.g.shape[2]) + 0.5) * m.f)[None, None, :] - z0
    r = np.hypot(m.X + 3, m.Y)
    m.fill((r < 7.2) & (z >= -4) & (z < 1.4), "war_red")                                      # the gallery and its rail
    m.fill((r < 7.2) & (r > 6.4) & (z >= 1.4) & (z < 2.6), "steel2")
    m.fill((r < 5) & (z >= 1.4) & (z < 8), "lamp_amber")                                      # the light behind its bars
    m.fill((r < 5) & (r > 4) & (z >= 1.4) & (z < 8) & (np.mod(np.floor((np.arctan2(m.Y, m.X + 3) + np.pi) / (np.pi / 4)), 2) == 0), "steel")
    m.fill((r < 5.8 - (z - 8) * 0.9) & (z >= 8) & (z < 12.2), "war_red")                      # the cap and its knob
    m.fill((r < 0.8) & (z >= 11.6), "gold")


LOTS = {"number_one": ("kestrel", number_one), "banner": ("halberd", banner), "evening": ("aurelia", evening),
        "yards": ("packhorse", yards), "noname": ("ghostrunner", noname), "lamp": ("barnacle", lamp)}


def build(name):
    key, paint = LOTS[name]
    works = json.load(open(os.path.join(V.OUT, "vx_ship_%s.json" % key))).get("works", [])
    made = {}
    for p in works:
        part = p["model"]
        if part in ("vx_wk_rail", "vx_wk_missile") or part.startswith("@"):
            continue
        if part not in made:
            pv = p.get("pivot")
            m = Sheet(part)
            u, k = m.f * PX, float(p.get("scale", 1.0))
            pv = pv or [0.0, 0.0, m.sz * u * 0.5]
            m = Sheet(part, [(p["at"][i] - pv[i] * k) / PX for i in range(3)])
            paint(m)
            made[part] = part
            if (m.g != m.was).any():
                made[part] = "vx_wk_lot_%s_%d" % (name, len(made) - 1)
                m.save(made[part])
        p["model"] = made[part]
    for end in ("", "_bare"):
        if os.path.exists(os.path.join(V.OUT, "vx_ship_%s%s.png" % (key, end))):
            m = Sheet("vx_ship_%s%s" % (key, end))
            paint(m)
            m.save("vx_ship_lot_%s%s" % (name, end), **({"works": works} if works and not end else {}))
    print(name, key, sorted(set(made.values())))


if __name__ == "__main__":
    for n in sys.argv[1:] or LOTS:
        build(n)
