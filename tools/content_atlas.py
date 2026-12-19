"""Galactic Atlas (galaxy redesign task 1.1): the fixed 25-system map.

Imported by content.py, which writes ATLAS into godot/content.json. The plan
is docs/galaxy/ (GALAXY_DESIGN.md section 3 holds the map these tables copy).

ATLAS["systems"]: one entry per system, in system index order. The first five
reuse the hand-built SYSTEMS (home=0..4, so planet indices 0-29 never move);
the other twenty are appended in this order and are append-only from the
first atlas release: never reorder or delete one, saves store the index.
  key        stable string id
  name       display name
  x, y       position in percent of the atlas frame's width and height (the
             frame is 16:10, as in docs/galaxy/reference_map.png), x right, y down
  territory  concord | rust | vharr | independent | contested | uncharted
  capital    the territory's capital (crown on the map)
  region     geographical region key (REGIONS) or ""
  sys        index of a hand-built SYSTEMS entry, or -1 for a generated one
  start      the new-game start system
  home       the starting region: open from the start, never owned by a faction
  faction    who holds it in the faction sim ("" = nobody); protected = it
             belongs to that faction's home region and cannot be taken
  archetype  gameplay tag (galaxy_gen.gd ARCH_INFO); "home" for the start
             region
  (security is not data: careers/authority.gd computes it, task 6.2)
  rank       difficulty on the home cluster's planet scale (0..29 there)
  planets    planet count for a generated system (galaxy/atlas.gd builds them
             from the per-system seed)
  seed       per-system seed (crc32 of the key): editing one system never
             reshuffles another
  tags       extra flags copied onto the system (outlaw_port...)
  identity   the system's character (task 5.1): content_identity.py
  showcase   what makes it recognisable (tasks 5.2-5.6): content_showcase.py

ATLAS["routes"]: established routes (41) and hidden passages (10).
  id, a, b   route id and its two ends (system keys)
  cls        highway | lane | local | passage | corridor
  hidden     unknown until discovered (usable once known, task 4.3)
  how        the ways a hidden route is found (task 7.2, _HOW below;
             galaxy/finds.gd checks them in play)
  charted    known to the player from the start (Eastern Gulf lanes are not)
  via        region the passage runs through; find = how it is discovered;
             catch = its drawback (text; the mechanics are the _FX keys below)
  fuel       drive fuel multiplier for this route (optional; galaxy/routes.gd
             has a default per class)
  unstable   [open hours, closed hours] of play time: the route opens and
             closes on that cycle (optional)

ATLAS["regions"]: label position and rotation (degrees) for the map, and a
few soft blobs [x, y, r] for the region tint.
"""
import os
import zlib

from content_identity import IDENTITY, ECONOMIES, validate_identity
from content_showcase import SHOWCASE, validate_showcase

W, H = 100.0, 100.0   # percent of the frame; ASPECT is width / height
ASPECT = 1.6

# key, name, x, y, territory, capital, region, sys, faction, protected, archetype, rank, planets
# (no security column: careers/authority.gd works it out from the authority,
# stations, relays, gates and the faction sim, task 6.2)
_S = [
    ("kepler", "Kepler Reach", 37, 47, "concord", False, "", 0, "", False, "home", 3.5, 0),
    ("ember", "Ember Verge", 28, 56, "concord", False, "", 1, "", False, "home", 10.5, 0),
    ("glacier", "Glacier Drift", 44, 56, "concord", False, "", 2, "", False, "home", 16.0, 0),
    ("aurora", "Aurora Expanse", 37, 63, "concord", False, "veil", 3, "", False, "home", 21.5, 0),
    ("eidolon", "Eidolon Rift", 91, 33, "uncharted", False, "maelstrom", 4, "", False, "relic", 30.0, 0),
    ("concord_prime", "Concord Prime", 36, 34, "concord", True, "", -1, "concord", True, "stronghold", 8.0, 4),
    ("free_port", "Central Free Port", 27, 44, "concord", False, "", -1, "", False, "commercial", 6.0, 3),
    ("highbank", "Highbank", 46, 42, "concord", False, "", -1, "concord", True, "junction", 12.0, 3),
    ("clan_hold", "Clan Hold", 8, 49, "rust", True, "", -1, "rust", True, "stronghold", 22.0, 4),
    ("anvil", "Anvil", 16, 54, "rust", False, "", -1, "rust", True, "industrial", 16.0, 5),
    ("cinder", "Cinder", 19, 65, "rust", False, "crucible", -1, "rust", True, "industrial", 20.0, 5),
    ("ironwake", "Ironwake", 9, 72, "rust", False, "crucible", -1, "rust", True, "industrial", 24.0, 4),
    ("foundry", "Foundry", 21, 76, "rust", False, "crucible", -1, "rust", True, "industrial", 26.0, 5),
    ("vharr_hive", "Vharr Hive", 67, 10, "vharr", True, "", -1, "vharr", True, "stronghold", 36.0, 4),
    ("keth", "Keth", 60, 21, "vharr", False, "", -1, "vharr", True, "industrial", 30.0, 4),
    ("silith", "Silith", 75, 17, "vharr", False, "", -1, "vharr", True, "relic", 33.0, 3),
    ("broodfall", "Broodfall", 83, 25, "vharr", False, "", -1, "vharr", True, "frontier", 35.0, 3),
    ("vharr_gate", "Vharr Gate", 70, 33, "vharr", False, "", -1, "vharr", True, "chokepoint", 30.0, 2),
    ("haven", "Haven", 58, 68, "independent", False, "", -1, "", False, "industrial", 20.0, 4),
    ("crossroads", "Crossroads", 65, 62, "independent", False, "", -1, "", False, "junction", 22.0, 3),
    ("outlaw_port", "Gallows Rock", 72, 74, "independent", False, "veil", -1, "", False, "frontier", 26.0, 3),
    ("narrows", "The Narrows", 55, 42, "contested", False, "narrows", -1, "", False, "chokepoint", 20.0, 2),
    ("abandoned_works", "Abandoned Works", 51, 26, "contested", False, "graveyard", -1, "", False, "abandoned", 18.0, 4),
    ("pale_reach", "Pale Reach", 94, 46, "uncharted", False, "gulf", -1, "", False, "relic", 32.0, 3),
    ("farwatch", "Farwatch", 89, 57, "uncharted", False, "gulf", -1, "", False, "frontier", 30.0, 2),
]
_TAGS = {"outlaw_port": {"outlaw_port": True}}
_DESC = {
    "concord_prime": "Seat of the Concord: government spires, banks and flight schools under heavy patrol.",
    "free_port": "The Concord's open market. Every faction's traders meet here, and nobody may claim it.",
    "highbank": "Concord finance and the last staging post before the Narrows.",
    "clan_hold": "The Rustbanner Clans' fortress capital, reached by one highway from the Free Port.",
    "anvil": "Clan smelters and ore yards; the back door to Ember Verge.",
    "cinder": "Burning Clan foundry worlds on the edge of the Crucible.",
    "ironwake": "Dense Crucible belts where big hulls grind and small ones hide.",
    "foundry": "The Clans' shipyards, deep in the Crucible.",
    "vharr_hive": "Heart of the Vharr Swarm. Nothing human comes back from it.",
    "keth": "A Swarm world facing the Graveyard.",
    "silith": "Swarm-grown relic worlds.",
    "broodfall": "The Swarm's breeding grounds, facing the Maelstrom.",
    "vharr_gate": "The one place the Swarm trades, behind heavy customs.",
    "haven": "An independent mining colony south of the Narrows.",
    "crossroads": "Busy independent junction: safe in its lanes, dangerous a few km off them.",
    "outlaw_port": "Gallows Rock, the outlaw port: lawless to the Concord, strict by its own rules.",
    "narrows": "The only highway between the Concord and the east. Whoever holds it taxes it.",
    "abandoned_works": "A collapsed company's works in the Graveyard: wrecks, salvage and scavengers.",
    "pale_reach": "Uncharted relic space beyond the Eastern Gulf.",
    "farwatch": "An old listening post at the edge of the Gulf.",
}
_STARS = ["#ffe9a8", "#ffd0a0", "#fff4e8", "#a8c8ff", "#ffb08a", "#d8e8ff", "#ff9a7a", "#c8f0ff"]
_NEB = {
    "concord": ["#16304a", "#1b4a6b", "#203a5a"], "rust": ["#2a2a14", "#3a3a18", "#2a2010"],
    "vharr": ["#4a1010", "#2a0c10", "#3a1a2a"], "independent": ["#1b2d3f", "#2f3a5b", "#3a2f4b"],
    "contested": ["#3a2a14", "#2a1a2a", "#3a3018"], "uncharted": ["#101828", "#18202a", "#20283a"],
}

def _seed(key):
    return zlib.crc32(key.encode()) % 2147483647

def _systems():
    out = []
    for (k, n, x, y, ter, cap, reg, si, fac, prot, arch, rank, np) in _S:
        s = dict(key=k, name=n, x=x, y=y, territory=ter, capital=cap, region=reg, sys=si,
                 start=(k == "kepler"), home=(arch == "home"), faction=fac, protected=prot,
                 archetype=arch, rank=rank, seed=_seed(k), tags=_TAGS.get(k, {}),
                 identity=IDENTITY[k], showcase=SHOWCASE.get(k, {}))
        if si < 0:
            h = s["seed"]
            s.update(planets=np, star=_STARS[h % len(_STARS)], nebula=_NEB[ter], desc=_DESC[k])
        out.append(s)
    return out

# established routes: (a, b, cls); the Eastern Gulf pair is uncharted
_R = [
    # Concord (12)
    ("concord_prime", "free_port", "lane"), ("concord_prime", "kepler", "lane"), ("concord_prime", "highbank", "lane"),
    ("free_port", "kepler", "lane"), ("free_port", "ember", "lane"), ("kepler", "ember", "lane"),
    ("kepler", "glacier", "lane"), ("kepler", "aurora", "lane"), ("kepler", "highbank", "lane"),
    ("ember", "aurora", "lane"), ("aurora", "glacier", "lane"), ("glacier", "highbank", "lane"),
    # Rustbanner (7)
    ("clan_hold", "anvil", "lane"), ("clan_hold", "ironwake", "lane"), ("clan_hold", "cinder", "lane"),
    ("anvil", "cinder", "lane"), ("cinder", "ironwake", "lane"), ("cinder", "foundry", "lane"), ("ironwake", "foundry", "lane"),
    # Vharr (7)
    ("vharr_hive", "keth", "lane"), ("vharr_hive", "silith", "lane"), ("vharr_hive", "vharr_gate", "lane"),
    ("keth", "vharr_gate", "lane"), ("silith", "vharr_gate", "lane"), ("silith", "broodfall", "lane"), ("broodfall", "vharr_gate", "lane"),
    # Independent (3)
    ("haven", "crossroads", "lane"), ("haven", "outlaw_port", "lane"), ("crossroads", "outlaw_port", "lane"),
    # International (10)
    ("clan_hold", "free_port", "highway"), ("anvil", "ember", "lane"), ("highbank", "narrows", "highway"),
    ("highbank", "abandoned_works", "lane"), ("concord_prime", "abandoned_works", "lane"), ("abandoned_works", "keth", "lane"),
    ("abandoned_works", "narrows", "lane"), ("narrows", "vharr_gate", "highway"), ("narrows", "keth", "lane"),
    ("narrows", "crossroads", "highway"),
    # Eastern Gulf (2), charted only by explorers
    ("farwatch", "pale_reach", "local"), ("pale_reach", "eidolon", "local"),
]
_GULF = {("farwatch", "pale_reach"), ("pale_reach", "eidolon")}
# hidden passages: (a, b, cls, via, find, catch)
_P = [
    ("ember", "outlaw_port", "passage", "veil", "Buy the chart at Gallows Rock, or ping it from Ember's edge", "Sensor blackout, pirate ambush chance"),
    ("foundry", "haven", "passage", "south_bank", "Salvage a Clan survey log in the Bank", "Slow, hull wear for L hulls"),
    ("ironwake", "aurora", "passage", "crucible", "Mining survey contract", "Small and medium hulls only"),
    ("outlaw_port", "farwatch", "passage", "gulf", "Smuggler contact (reputation)", "Long jump: extra drive fuel, no rescue"),
    ("broodfall", "eidolon", "passage", "maelstrom", "Vharr standing or relic beacon", "Gravity shear, needs a stabiliser"),
    ("glacier", "haven", "passage", "veil", "Explorer ping", "Drive fuel x1.5"),
    ("anvil", "abandoned_works", "passage", "north_bank", "Graveyard salvage data", "Unstable: open some hours, closed others"),
    ("keth", "highbank", "corridor", "", "Concord military rank", "Restricted: crossing without clearance is trespass"),
    ("farwatch", "vharr_gate", "passage", "gulf", "Long-range jump drive only", "Range-limited, Vharr customs on arrival"),
    ("aurora", "crossroads", "passage", "veil", "Buy from an information broker", "Patrol-free, so piracy is high"),
]

# route mechanics that differ from their class default (galaxy task 4.1)
# Passage catches (task 4.3, galaxy/routes.gd): ambush = pirate ambush chance
# on arrival; wear = hull damage share for L and bigger hulls; slow = lightspeed
# recharge multiplier; max_cls = biggest hull class that fits; stabiliser =
# needs a gravity stabiliser; drive = needs a jump drive of this tier (and is
# plotted by one); ping = a jump drive finds it from either end.
_FX = {
    "ember-outlaw_port": dict(ambush=0.35, ping=True),
    "foundry-haven": dict(fuel=1.75, wear=0.15, slow=1.5),
    "ironwake-aurora": dict(max_cls="M"),
    "outlaw_port-farwatch": dict(fuel=2.0),
    "broodfall-eidolon": dict(stabiliser=True),
    "glacier-haven": dict(fuel=1.5, ping=True),
    "farwatch-vharr_gate": dict(fuel=2.0, drive=2),
    "anvil-abandoned_works": dict(unstable=[3, 2]),
    "aurora-crossroads": dict(ambush=0.35),
}

# How each hidden route is found (task 7.2, godot/src/galaxy/finds.gd). Any
# one of its ways reveals it:
#   scan      an explorer scanner ping in one of `at`, out past the belt
#   sweep     a jump drive's nav sweep from either end (the _FX ping flag)
#   salvage   strip `n` hulks or claim `n` wrecks in `at` (survey logs)
#   contract  finish a contract of `kind` in one of `at`
#   signal    scan a signal of one of `kinds` in one of `at`
#   buy       buy the chart at `at`'s station for `price` CR
#   trust     a smuggler contact's trust reaches `min`
#   standing  a faction's rank reaches `rank` (0 Hostile .. 5 Honoured)
#   drive     a jump drive of `tier` plots it (the _FX drive key)
_HOW = {
    "ember-outlaw_port": [dict(by="buy", at="outlaw_port", price=2500), dict(by="scan", at=["ember"]), dict(by="sweep")],
    "foundry-haven": [dict(by="salvage", at=["foundry", "haven"], n=2)],
    "ironwake-aurora": [dict(by="contract", kind="plot", at=["ironwake", "aurora"])],
    "outlaw_port-farwatch": [dict(by="trust", contact="crowe", min=3)],
    "broodfall-eidolon": [dict(by="standing", faction="vharr", rank=3), dict(by="signal", kinds=["relic", "anomaly"], at=["broodfall", "eidolon"])],
    "glacier-haven": [dict(by="scan", at=["glacier", "haven"]), dict(by="sweep")],
    "anvil-abandoned_works": [dict(by="salvage", at=["abandoned_works"], n=2)],
    "keth-highbank": [dict(by="standing", faction="concord", rank=4)],
    "farwatch-vharr_gate": [dict(by="drive", tier=2)],
    "aurora-crossroads": [dict(by="buy", at="crossroads", price=3000)],
}
_HOW_BY = ("scan", "sweep", "salvage", "contract", "signal", "buy", "trust", "standing", "drive")

def _routes():
    out = []
    for a, b, cls in _R:
        out.append(dict(id=f"{a}-{b}", a=a, b=b, cls=cls, hidden=False, charted=(a, b) not in _GULF))
    for a, b, cls, via, find, catch in _P:
        out.append(dict(id=f"{a}-{b}", a=a, b=b, cls=cls, hidden=True, charted=False, via=via, find=find, catch=catch, how=_HOW.get(f"{a}-{b}", [])))
    for r in out:
        r.update(_FX.get(r["id"], {}))
    return out

REGIONS = [
    dict(key="crucible", name="The Crucible", label=[14, 86], rot=18, blobs=[[8, 78, 9], [18, 84, 8], [28, 88, 6]]),
    dict(key="veil", name="The Veil", label=[50, 76], rot=4, blobs=[[42, 72, 9], [55, 78, 9], [66, 80, 7]]),
    dict(key="gulf", name="Eastern Gulf", label=[83, 42], rot=-12, blobs=[[82, 40, 8], [86, 52, 8]]),
    dict(key="narrows", name="The Narrows", label=[55, 47], rot=0, blobs=[[55, 42, 5]]),
    dict(key="north_bank", name="North Dust Bank", label=[25, 10], rot=-12, blobs=[[15, 14, 8], [27, 10, 8], [40, 8, 7]]),
    dict(key="south_bank", name="South Dust Bank", label=[80, 84], rot=-12, blobs=[[72, 87, 8], [86, 82, 8], [96, 76, 6]]),
    dict(key="graveyard", name="The Graveyard", label=[51, 31], rot=0, blobs=[[51, 26, 6], [55, 32, 5]]),
    dict(key="maelstrom", name="The Maelstrom", label=[91, 27], rot=0, blobs=[[91, 31, 6]]),
]

ATLAS = dict(aspect=ASPECT, systems=_systems(), routes=_routes(), regions=REGIONS, economies=ECONOMIES)

def validate_atlas(systems_table):
    """Fail on any broken reference (task 1.1 'done when')."""
    sy = ATLAS["systems"]
    keys = [s["key"] for s in sy]
    assert len(sy) == 25, len(sy)
    assert len(set(keys)) == len(keys), "duplicate system key"
    assert len({s["name"] for s in sy}) == len(sy), "duplicate system name"
    assert len({s["seed"] for s in sy}) == len(sy), "duplicate system seed"
    validate_identity(keys)
    vox = os.path.join(os.path.dirname(__file__), "..", "godot", "assets", "voxel")
    taken = {p["name"].lower() for st in systems_table for p in st.get("planets", [])}
    validate_showcase(sy, {f.split(".")[0] for f in os.listdir(vox)}, taken)
    for i, s in enumerate(sy[:len(systems_table)]):
        assert s["sys"] == i and systems_table[i]["key"] == s["key"], ("home systems keep their indices", s["key"])
    for s in sy[len(systems_table):]:
        assert s["sys"] == -1 and s["planets"] >= 1, s["key"]
    for s in sy:
        assert 0 <= s["x"] <= W and 0 <= s["y"] <= H, ("off the map", s["key"])
        assert s["territory"] in ("concord", "rust", "vharr", "independent", "contested", "uncharted"), s["key"]
        assert s["region"] == "" or s["region"] in {r["key"] for r in REGIONS}, s["key"]
    assert sum(1 for s in sy if s["start"]) == 1
    assert sum(1 for s in sy if s["tags"].get("outlaw_port")) == 1
    for ter in ("concord", "rust", "vharr"):
        assert sum(1 for s in sy if s["capital"] and s["territory"] == ter) == 1, ter
    ids, pairs = set(), set()
    for r in ATLAS["routes"]:
        assert r["a"] in keys and r["b"] in keys and r["a"] != r["b"], ("bad route end", r["id"])
        assert r["cls"] in ("highway", "lane", "local", "passage", "corridor"), r["id"]
        assert r["id"] not in ids, ("duplicate route id", r["id"])
        p = frozenset((r["a"], r["b"]))
        assert p not in pairs, ("duplicate route", r["id"])
        ids.add(r["id"])
        pairs.add(p)
        assert r.get("via", "") == "" or r["via"] in {g["key"] for g in REGIONS}, r["id"]
    assert set(_FX) <= ids, ("route mechanics for an unknown route", set(_FX) - ids)
    assert set(_HOW) <= ids, ("discovery ways for an unknown route", set(_HOW) - ids)
    for r in ATLAS["routes"]:
        if not r["hidden"]:
            continue
        how = r.get("how", [])
        assert how, ("a hidden route nobody can find", r["id"])
        for w in how:
            assert w["by"] in _HOW_BY, (r["id"], w)
            at = w.get("at", [])
            for k in ([at] if isinstance(at, str) else at):
                assert k in keys, ("discovery at an unknown system", r["id"], k)
            assert w["by"] not in ("scan", "salvage", "contract", "signal", "buy") or at, ("discovery needs a place", r["id"])
        assert any(w["by"] == "sweep" for w in how) == bool(r.get("ping")), ("sweep and ping go together", r["id"])
        assert any(w["by"] == "drive" for w in how) == bool(r.get("drive")), ("drive way and drive catch go together", r["id"])
    est = [r for r in ATLAS["routes"] if not r["hidden"]]
    assert len(est) == 41 and len(ATLAS["routes"]) - len(est) == 10, (len(est), len(ATLAS["routes"]))
