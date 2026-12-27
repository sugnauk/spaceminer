"""Galaxy at Large: ADVERTS built like the shop signs (shop_signs.py): the
thing itself in blocks on a board, and a few big raised letters.

  vx_as_relief_<name>    a board in its maker's style, the thing standing out
                         of it: stations and outposts
  vx_as_tube_<name>      a dark panel, the thing drawn in neon: cities
  vx_as_relief_keep_<system>   a station's own special (keepsakes.gd)
  vx_as_only             the strip before that in the shop

What they say is in tools/posters_ads.py and tools/posters.py; how a maker's
board looks is in BOARDS here. godot/src/art/banners.gd hangs them, and
knows them by the list this writes, godot/assets/ad_boards.json.

Run from the repo root: python3 art/voxel/pipeline/ad_signs.py [names...]
"""
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../tools"))

import itertools  # noqa: E402
import json  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy import ndimage as nd  # noqa: E402

import posters_ads as P  # noqa: E402
import shop_signs as S  # noqa: E402
import voxlib as L  # noqa: E402

V = S.V
SOURCE = L.SOURCE
FOOT = S.FOOT


def _near():
    """Every colour of the food's own book -> the common one most like it."""
    plain = [(i, L.hex_rgb(m[1])) for i, m in enumerate(L.MATERIALS) if 0 < i < L.BOOK0 and not m[2]]
    book = {}
    for n, b in L.BOOK_NO.items():
        book[b] = {L.BOOK0 + i: min(plain, key=lambda p: sum((a - c) ** 2 for a, c in zip(p[1], L.hex_rgb(m[1]))))[0] for i, m in enumerate(L.BOOKS[n])}
    return book


def e_burger(m, x, z):
    """A burger 28 wide with a flag in it."""
    m.ellipsoid((x, 0, z + 14), (13, 6, 10), "wood_warm")
    m.box(x - 14, -7, z, x + 14, 7, z + 14, 0)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (Z > z + 21), "fabric_oat")
    round_ = lambda r: np.hypot((X - x) / r, Y / 6.4) < 1
    wave = 0.9 * np.sin(X * 1.1)
    for a, b, r, mat in ((0, 4.5, 12.5, "wood_warm"), (4.5, 8.5, 13.2, "bark2"), (8.5, 10, 13.6, "fire_yellow"), (10, 11.8, 12.4, "red"), (11.6, 14, 14, "leaf3")):
        w = wave if mat == "leaf3" else 0
        m.fill(round_(r) & (Z > z + a + w) & (Z < z + b), mat)
    for a in (-9, -3, 6):                                    # cheese over the edge
        m.fill(round_(13.7) & (np.abs(X - x - a) < 2 - (z + 8.6 - Z) * 0.6) & (Z > z + 5.5) & (Z < z + 9), "fire_yellow")
    for a, b in ((-7, 19), (-3, 21), (1.5, 19.5), (5, 21.5), (8.5, 18), (-10, 17), (-0.5, 17)):
        m.fill((np.hypot(X - x - a, Z - z - b) < 0.8) & (Y < 0) & (m.g > 0), "ivory")


def read(name):
    """A model of the game, its book's own colours as the nearest common ones."""
    g = L.read_vox(os.path.join(SOURCE, name + ".vox"))
    g[g == 239] = 0
    no = int(np.asarray(Image.open(os.path.join(L.OUT, name + ".png")))[0, 0, 3])
    for a, b in _near().get(no, {}).items():
        g[g == a] = b
    return g


def thing(name, view, cells):
    """A model of the game as [across, out of the wall, up]: seen from the
    front, or from above. cells: how wide at most."""
    if callable(name):                                   # one of the shop signs' emblems
        m = V.Model(36, 16, 30)
        name(m, 0, 1)
        at = np.argwhere(m.g > 0)
        lo, hi = at.min(0), at.max(0) + 1
        return m.g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
    g = read(name)
    if view == "top":                                    # its top is what faces you
        g = g.transpose(0, 2, 1)[:, ::-1, :]
    at = np.argwhere(g > 0)
    lo, hi = at.min(0), at.max(0) + 1
    g = g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
    n = int(math.ceil(g.shape[0] / float(cells)))
    if n > 1:                                            # a cell stands for n of its cells: the one nearest you
        s = [q // n * n for q in g.shape]
        q = g[:s[0], :s[1], :s[2]].reshape(s[0] // n, n, s[1] // n, n, s[2] // n, n).transpose(0, 2, 4, 3, 1, 5).reshape(s[0] // n, s[1] // n, s[2] // n, -1)
        g = np.take_along_axis(q, (q > 0).argmax(-1)[..., None], -1)[..., 0]
    up = max(1, int(cells // g.shape[0]))
    for ax in range(3):
        g = np.repeat(g, up, ax)
    return g


def set_on(m, g, x, z, face, out):
    """Stand g on the face, its middle at (x, z), `out` cells of it showing."""
    if out > 2:                                          # pressed flat: as deep as there is room for, and no holes
        d = (g > 0).argmax(1)
        col = np.take_along_axis(g, d[:, None], 1)[:, 0]
        y = np.round(d * (out - 3.0) / max(1, g.shape[1] - 1))
        g = np.where((col > 0)[:, None] & (np.arange(out)[None, :, None] >= y[:, None]), col[:, None], 0).astype(np.uint8)
    i0 = int(round((x + m.sx / 4.0) * 2 - g.shape[0] / 2.0))
    k0 = int(round(z * 2 - g.shape[2] / 2.0))
    j0 = int(round((face + m.sy / 4.0) * 2)) - g.shape[1]
    for i, j, k in np.argwhere(g > 0):
        if 0 <= i + i0 < m.sx and 0 <= k + k0 < m.sz and 0 <= j + j0 < m.sy:
            m.g[i + i0, j + j0, k + k0] = g[i, j, k]


def outline(g, flat):
    """The front of g as a drawing: its edge, and where one colour meets another."""
    f = np.pad(np.take_along_axis(g, (g > 0).argmax(1)[:, None], 1)[:, 0], 1)
    d = np.where(f > 0, (np.pad(g, ((1, 1), (0, 0), (1, 1))) > 0).argmax(1), 99)
    on = f > 0
    edge = on & ~(np.roll(on, 1, 0) & np.roll(on, -1, 0) & np.roll(on, 1, 1) & np.roll(on, -1, 1))
    line = lambda a, by, ax: np.abs(a.astype(int) - np.roll(a, 1, ax)) > by
    step = on & ((line(f, 0, 0) | line(f, 0, 1)) if flat else (line(d, 3, 0) | line(d, 3, 1))) & ~edge
    return edge, step



_sheet = {}


def picture(key, cells=0):
    """One of the pictures of the advert sheet (adverts.py), puffed up into a
    relief: the further from its edge, the further out."""
    if not _sheet:
        ui = os.path.join(L.REPO, "godot", "assets", "ui", "adverts")
        plain = [(i, L.hex_rgb(m[1])) for i, m in enumerate(L.MATERIALS) if 0 < i < L.BOOK0 and not m[2]]
        _sheet["at"] = json.load(open(ui + ".json"))["at"]
        _sheet["px"] = np.asarray(Image.open(ui + ".png").convert("RGBA"))
        _sheet["mat"] = np.array([min(plain, key=lambda p: sum((a - c) ** 2 for a, c in zip(p[1], L.hex_rgb(h))))[0] for _n, h in L.AD_COLOURS] + [0] * 256, np.uint8)[:256]
    x, y, w, h = _sheet["at"][key]
    q = _sheet["px"][y:y + h, x:x + w]
    f = np.where(q[..., 3] > 127, _sheet["mat"][q[..., 0]], 0)[::-1].T
    if cells and f.shape[0] > cells:
        n = [int(cells), int(round(f.shape[1] * cells / f.shape[0]))]
        f = f[np.ix_(*[(np.arange(k) * f.shape[a] / k).astype(int) for a, k in enumerate(n)])]
    d = np.minimum(nd.distance_transform_edt(np.pad(f > 0, 1))[1:-1, 1:-1], 9)
    y = np.arange(12)[None, :, None]
    return np.where((f > 0)[:, None] & (y >= 10 - np.sqrt(d * 9)[:, None]), f[:, None], 0).astype(np.uint8)


def broken(rows, room, high, top, face):
    """The words in the one, two or three lines that make them biggest."""
    w = " ".join(rows).split()
    best = (0, rows)
    for n in range(1, min(3, len(w)) + 1):
        for cut in itertools.combinations(range(1, len(w)), n - 1):
            at = (0,) + cut + (len(w),)
            l = [" ".join(w[a:b]) for a, b in zip(at, at[1:])]
            cap = min(S.fit(q, room, min(top, high / (n * 1.2)), face)[1] for q in l)
            if (cap, l == rows) > (best[0], best[1] == rows):
                best = (cap, l)
    return best[1]


def words(m, rows, tx, z0, z1, room, c, face, top, neon=False):
    rows = broken(rows, room, z1 - z0, top, face) if len(rows) > 1 else rows
    got = [S.fit(r, room, min(top, (z1 - z0) / (len(rows) * 1.2)), face) for r in rows]
    cap = min(q[1] for q in got)
    got = [S.word(r, cap, face) for r in rows]
    gap = min((z1 - z0 - cap * len(got)) / (len(got) + 1.0), cap * 0.35)
    z = (z0 + z1 + cap * len(got) + gap * (len(got) - 1)) / 2.0
    for n, a in enumerate(got):
        z -= cap
        pad = np.pad(a, 1)
        halo = pad | np.roll(pad, 1, 0) | np.roll(pad, -1, 0) | np.roll(pad, 1, 1) | np.roll(pad, -1, 1)
        ink = c["ink"] if n == 0 or "ink2" not in c else c["ink2"]
        S.letters(m, halo, tx, z - 0.5, -2.0, 0.5, S.UNLIT.get(ink, "umbra_black2") if neon else c["side"])
        S.letters(m, a, tx, z, -2.0, 1.5, ink, c["side"])
        z -= gap


SIZE = {"wide": [80, 44], "long": [80, 44], "tall": [50, 70]}      # voxels


def build(kind, shape, g, flat, rows, maker, style, change):
    """shape: wide (words left, the thing right), long (the words in a row over
    it) or tall (words over it)."""
    w, h = SIZE[shape]
    c = dict(S.LOOK["neon" if kind == "tube" else style], **change)
    c.setdefault("ink", c["glow"])
    m = V.Model(w + 4, 30, h + 2)
    S.BODY["neon" if kind == "tube" else style](m, w, h, c)
    gw, gh = g.shape[0] / 2.0, g.shape[2] / 2.0
    low, top = FOOT + 9.0, h - 3.5
    if shape == "wide":
        ox, oz = w / 2 - 5 - gw / 2, FOOT + (h - FOOT) * 0.5
        room = max(w - 13 - gw, 30)
        tx, z0, z1, cap = -w / 2 + 5 + room / 2, low, top, 11.0
    else:
        ox, tx, room, cap = 0, 0, w - 9, 11.0 if len(rows) < 3 else 8.0
        if shape == "long":
            rows, cap = [" ".join(rows)], 8.0
        oz = low + (gh + max(0, top - low - gh - cap * 1.25 * len(rows)) * 0.45) / 2 + 0.5
        oz = max(oz, low + gh / 2)
        z0, z1 = oz + gh / 2 + 0.5, top
    if kind == "tube" and flat == "picture":                 # the thing itself with a tube bent round it
        on = np.pad(g.any(1), 3)
        e = nd.binary_dilation(on, iterations=2)
        e &= ~nd.binary_dilation(on)
        r = np.zeros((e.shape[0], 2, e.shape[1]), np.uint8)
        r[np.repeat(e[:, None], 2, 1)] = V.M[c.get("draw", c["glow"])]
        set_on(m, r, ox, oz, -2.4, 2)
        set_on(m, g, ox, oz, -1.5, 6)
    elif kind == "tube" and flat != "face":
        e, s = outline(g, flat == "emblem")
        for q, mat in ((s, c.get("draw2", c["glow"])), (e, c.get("draw", c["glow"]))):
            r = np.zeros((q.shape[0], 2, q.shape[1]), np.uint8)
            r[np.repeat(q[:, None], 2, 1)] = V.M[mat]
            set_on(m, r, ox, oz, -2.4, 2)
    else:
        set_on(m, g, ox, oz, -1.5, 12)
    words(m, rows, tx, z0, z1, room, c, c.get("face", "bold"), cap, kind == "tube")
    if maker and not (room < 46 and SHORT.get(maker) == ""):
        sub = S.fit(SHORT.get(maker, maker) if room < 46 else maker, room - 4, 4.0)[0]
        sw = sub.shape[1] / 2.0 + 4
        m.block(tx - sw / 2, -3, FOOT + 2.5, tx + sw / 2, -1, FOOT + 7.5, c["strip"], 0.6)
        S.letters(m, sub, tx, FOOT + 3, -3, 0.5, c["trade"])
    return S.lean(m, w, h)


# who signs, where the name is too long for the board
SHORT = {"LONG HAUL ROASTERS": "LONG HAUL", "CUSTOMS KEEPS YOU SAFE": "CUSTOMS", "HE KNOWS WHERE YOU PARK": "", "THE KEELYARD IS HIRING": "NOW HIRING", "SAIL WITH HALDANE": "HALDANE", "STAND WITH VOSK": "VOTE VOSK",
         "FOUR LANES EXCHANGE": "FOUR LANES", "FREE PORT EXCHANGE": "FREE PORT", "FOUNDRY FREEPORT": "FOUNDRY"}
RED = {"panel": "red2", "ink": "fire_yellow", "ink2": "fire_white", "plain": False, "side": "red_dark"}
# whose board -> its style and changes (shop_signs.py LOOK)
BOARDS = {
    "BELT NOODLES": ("bulbs", RED),
    "LONG HAUL ROASTERS": ("wood", {}),
    "GRAV-GRILL": ("steel", {"body": "red_dark", "rim": "soot", "ink": "fire_yellow", "side": "soot", "strip": "soot"}),
    "THE SLAG PIT": ("bulbs", {"body": "gold2", "panel": "bark2", "ink": "fire_yellow", "ink2": "fire_white", "plain": False, "side": "soot", "strip": "soot"}),
    "OPTIMUS": ("steel", {"hazard": True, "body": "opt_iron", "rim": "opt_iron2", "ink": "fire_yellow", "side": "opt_iron2"}),
    "WARTECH": ("steel", {"body": "war_gun", "rim": "war_red2", "ink": "fire_white", "side": "soot"}),
    "HELIX": ("clean", {"body": "blue2", "ink": "fire_white", "side": "corv_navy2"}),
    "ATLAS": ("steel", {"body": "atlas_green2", "rim": "atlas_cream2", "ink": "fire_white", "side": "soot", "strip": "soot"}),
    "CORVANE": ("deco", {}),
    "UMBRA": ("deco", {"body": "umbra_black", "rim": "umbra_violet", "ink": "fire_white", "side": "umbra_black2", "strip": "umbra_black2"}),
    "TIDEWRIGHT": ("steel", {"body": "teal2", "rim": "rusty", "ink": "fire_white", "side": "soot"}),
    "HALCYON": ("deco", {"body": "oru_plum2", "rim": "corv_gold", "ink": "fire_white", "side": "oru_plum3", "strip": "oru_plum3"}),
}
VOTERS = {"concord": ("deco", {}), "free_port": ("bulbs", {"body": "teal2", "panel": "corv_navy2", "ink": "fire_white", "plain": False, "side": "soot", "strip": "soot"}),
          "clans": ("scrap", {}), "swarm": ("brood", {}), "syndicate": ("deco", {"body": "umbra_black", "rim": "umbra_violet", "ink": "neon_violet", "side": "umbra_black2", "strip": "umbra_black2"})}
# the neon of each: frame, letters, second line, drawing, its inner lines
TUBES = [("neon_cyan", "neon_pink", "neon_cyan", "neon_pink", "neon_pink2"), ("neon_red", "neon_pink", "neon_amber", "neon_red", "neon_amber"),
         ("neon_amber", "neon_red", "neon_amber", "neon_amber", "neon_red"), ("neon_violet", "neon_cyan", "neon_cyan", "neon_cyan", "neon_cyan2"),
         ("neon_cyan", "neon_amber", "neon_amber", "neon_cyan", "neon_cyan2"), ("neon_pink", "neon_cyan", "neon_pink", "neon_cyan", "neon_violet")]
HOT = {"noodles": 1, "burger": 2, "coffee": 0, "prospector": 4, "nomad": 3}
OWN = {"noodles": S.e_bowl, "burger": e_burger, "coffee": S.e_cup}      # drawn for the boards; the rest come off the advert sheet
LINES = {"brew": S.e_mug, "gold_rum": S.e_mug, "banner_ale": S.e_mug}  # and what a neon bender makes of these
SHOP_SIGN = {"cafe": "LONG HAUL ROASTERS", "guns": "KESSLER ARMS", "yard": "CONCORD YARDS", "bar": "THE SLAG PIT", "pharmacy": "MEDI-SPARK"}


# a station's own special: the words of its poster (tools/posters.py), who
# signs, and whose board
KEEPS = {
    "kepler": (["RING", "DOCKS"], "KEPLER STATION", "concord"), "aurora": (["LIGHTFALL", "LAMP"], "AURORA STATION", "concord"),
    "glacier": (["THE THING", "IN THE ICE"], "GLACIER EXCHANGE", "concord"), "concord_prime": (["SEAL OF", "THE SPIRES"], "CONCORD EXCHANGE", "concord"),
    "highbank": (["VAULT RING", "DOOR"], "HIGHBANK EXCHANGE", "concord"), "haven": (["HAVEN", "SHAFT"], "HAVEN STATION", "port"),
    "free_port": (["LUCKY", "BROKER"], "FREE PORT EXCHANGE", "port"), "crossroads": (["FOUR", "LANES"], "FOUR LANES EXCHANGE", "port"),
    "outlaw_port": (["LANTERN", "MARKET"], "GALLOWS FREEPORT", "clans"), "narrows": (["TOLL LINE", "BEACON"], "TOLL LINE STATION", "port"),
    "abandoned_works": (["THE LAST", "EMPLOYEE"], "RECEIVERS' DOCK", "works"), "clan_hold": (["WARLORD'S", "SEAT"], "CLAN FREEPORT", "clans"),
    "ember": (["HEART OF", "THE CUT"], "EMBER STATION", "clans"), "anvil": (["SLAGFALL"], "ANVIL FREEPORT", "clans"),
    "cinder": (["CAGED", "FIRE DEVIL"], "CINDER FREEPORT", "clans"), "ironwake": (["POCKET", "BELT"], "IRONWAKE FREEPORT", "clans"),
    "foundry": (["KEEL ON", "THE SLIP"], "FOUNDRY FREEPORT", "works"), "keth": (["SHELL", "SENTINEL"], "KETH FREEPORT", "swarm"),
    "silith": (["CIRCUIT", "BLOOM"], "SILITH FREEPORT", "swarm"), "broodfall": (["SLEEPING", "POD"], "BROODFALL FREEPORT", "swarm"),
    "vharr_gate": (["CUSTOMS", "EYE"], "CUSTOMS MAW", "swarm"), "vharr_hive": (["HEART OF", "THE CROWN"], "CROWN SPIRE", "swarm"),
    "eidolon": (["KNOT OF", "THE FOLD"], "RIFT WATCH", "far"), "pale_reach": (["PALE ARCH", "SHARD"], "ARCH CAMP", "far"),
    "farwatch": (["WARDEN'S", "LISTENING SET"], "LISTENING POST", "far")}
KEEP_BOARDS = {"concord": VOTERS["concord"], "port": VOTERS["free_port"], "clans": VOTERS["clans"], "swarm": VOTERS["swarm"], "works": BOARDS["ATLAS"], "far": BOARDS["HALCYON"]}


def keepsake(key):
    """The special with its moving part in place, as keepsakes.gd has it."""
    part = re.search(r'"%s": \{.*?"part": \[([-\d.]+)(?:.*?"at": \[([-\d.]+), ([-\d.]+)\])?' % key, next(q for q in open(os.path.join(L.REPO, "godot/src/stations/keepsakes.gd")) if q.strip().startswith('"%s"' % key)))
    a = read("vx_keep_" + key)
    if part and os.path.exists(os.path.join(SOURCE, "vx_keep_%s_m.vox" % key)):
        b = read("vx_keep_%s_m" % key)
        up, x, y = (int(round(float(q or 0))) for q in part.groups())
        n = [max(a.shape[0], b.shape[0] + 2 * abs(x)), max(a.shape[1], b.shape[1] + 2 * abs(y)), max(a.shape[2], b.shape[2] + up)]
        out = np.zeros(n, np.uint8)
        for g, d in ((a, (0, 0, 0)), (b, (x, y, up))):
            i, j = (n[0] - g.shape[0]) // 2 + d[0], (n[1] - g.shape[1]) // 2 + d[1]
            at = out[i:i + g.shape[0], j:j + g.shape[1], d[2]:d[2] + g.shape[2]]
            at[g > 0] = g[g > 0]
        a = out
    at = np.argwhere(a > 0)
    lo, hi = at.min(0), at.max(0) + 1
    a = a[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
    k = max(a.shape[0] / 64.0, a.shape[2] / 62.0, 1.0)
    return a[np.ix_(*[(np.arange(int(q / k)) * k).astype(int) for q in a.shape])]


def _board(maker):
    """A maker's board; a shop's or gun house's is its own sign's."""
    if maker in BOARDS:
        return BOARDS[maker]
    for name, _t, style, _e, change in S.SIGNS:
        if S.full_name(name) == maker:
            return style, dict(change)
    return "steel", {}


def _emblem(name):
    return next(row for row in S.SIGNS if S.full_name(row[0]) == name)


def rows():
    """Every advert: name -> (shape, what it is, its thing(), words, maker,
    board, and what it is and its thing() in neon where that is another)."""
    out = {}
    for k, _s, word, _t, _f, maker, _m, _b in P.SHIPS:
        out["ship_" + k] = ("wide", "model", lambda k=k: thing("vx_ship_" + k, "top", 68), word, maker, _board(maker))
    for k, word, _t, _f, maker, _m, _b in P.GUNS:
        out["gun_" + k] = ("long", "picture", lambda k=k: picture("gun:" + k), word, maker, _board(maker))
    for k, s, word, _t, _f, maker, _m, _b in P.FOODS:
        own = lambda e: ("emblem", lambda: thing(e, "", 0))
        what, make = own(OWN[k]) if k in OWN else ("picture", lambda k=k: picture("food:" + k))
        out["food_" + k] = ("wide" if s == "wide" else "tall", what, make, word, maker, _board(maker)) + (own(LINES[k]) if k in LINES else ())
    for k, word, _t, maker, _m, _b in P.SHOPS:
        row = _emblem(SHOP_SIGN.get(k, maker))
        out["shop_" + k] = ("tall", "emblem", lambda e=row[3]: thing(e, "", 0), word, maker, _board(maker) if maker in BOARDS else (row[2], dict(row[4])))
    for rule, n, who, word, _t, foot, maker, _m in P.VOTES:
        out["vote_%s_%d" % (rule, n)] = ("tall", "face", lambda who=who: picture("face:" + who), word, foot, VOTERS[rule])
    for k, (word, foot, look) in KEEPS.items():
        out["keep_" + k] = ("wide", "model", lambda k=k: keepsake(k), word, foot, KEEP_BOARDS[look])
    return out


def only():
    """ONLY SOLD HERE, a little brass strip on feet."""
    c = dict(S.LOOK["deco"])
    m = V.Model(44, 6, 12)
    m.block(-20, -1, 1.5, 20, 1, 11, c["rim"], 1)
    m.block(-19, -1.5, 2.5, 19, 0, 10, c["body"], 0.5)
    for x in (-15, 15):
        m.box(x - 1, -1, 0, x + 1, 1.5, 2, c["rim"])
    a = S.fit("ONLY SOLD HERE", 35, 5.0)[0]
    S.letters(m, a, 0, 6.2 - a.shape[0] / 4.0, -1.5, 0.5, c.get("ink", c["glow"]))
    return m


MURALS = ("mural_", "you_", "after_", "mem_", "tube_spoiled_", "relief_spoiled_")      # mural_boards.py puts these in the same list


def main():
    want = sys.argv[1:]
    listed = {}
    for i, (name, (shape, what, make, word, maker, (style, change), *neon)) in enumerate(rows().items()):
        word = [q.replace("...", "").rstrip(".,:") for q in word]
        key = name.partition("_")[2]
        a, b, b2, d, d2 = TUBES[HOT.get(key, i % len(TUBES)) if not name.startswith("shop") else (i + 3) % len(TUBES)]
        if style == "neon":                                  # a shop with a neon sign has a dark board with bulbs here
            style, change = "bulbs", {"body": "umbra_black", "panel": "umbra_black2", "ink": change.get("ink", change.get("glow", "neon_pink")), "plain": False, "side": "soot", "strip": "soot"}
        looks = [("relief", what, make, style, change)]
        if not name.startswith("keep"):                      # those hang only in their station
            looks.append(("tube", neon[0] if neon else what, neon[1] if neon else make, "neon", {"glow": a, "ink": b, "ink2": b2, "draw": d, "draw2": d2}))
        for kind, is_, g, st, ch in looks:
            listed["%s_%s" % (kind, name)] = SIZE[shape] + ([int(q) for q in L.hex_rgb(L.MATERIALS[V.M[a]][1])] if kind == "tube" else [0, 0, 0])
            if not want or any(name.startswith(q) for q in want):
                build(kind, shape, g(), is_, word, maker, st, ch).export("vx_as_%s_%s" % (kind, name), blend=False, preview=False)
    if not want or "only" in want:
        only().export("vx_as_only", blend=False, preview=False)
    path = os.path.join(L.REPO, "godot", "assets", "ad_boards.json")      # name: wide, high (voxels), the colour of its tubes
    listed.update({k: v for k, v in json.load(open(path)).items() if k.startswith(MURALS)})
    with open(path, "w") as f:
        f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v)) for k, v in listed.items()) + "\n}\n")


if __name__ == "__main__":
    main()
