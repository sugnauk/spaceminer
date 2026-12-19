"""System identities (galaxy redesign task 5.1): each system's character as data.

Imported by content_atlas.py, which puts one IDENTITY entry on every ATLAS
system as `identity`. The game reads it through galaxy.gd identity(si):
  government  who runs it, as the player reads it
  authority   whose rules apply (task 6.1 builds the law tables on this key)
  economy     ECONOMIES key: what the system lives on
  exports     three merchant goods its station produces and sells cheap
  imports     three merchant goods it consumes and buys dear
              (careers/merchant.gd GOODS; exports and imports never overlap)
  population  people living there
  landmark    [name, one line]: the thing it is known for
  flavour     one line for the map and arrival
  traffic     ship mix at its stations: relative weights of the traffic
              roles (flight/traffic.gd ROLES)
  music       mood key the system's music follows (phase 5 batches score them)
  ambience    ambient bed key (phase 5 batches record them)
"""

GOODS = ["food", "water", "meds", "parts", "coolant", "plating", "textiles", "cores"]
ROLES = ["hauler", "courier", "miner", "police", "bandit"]
AUTHORITIES = ["concord", "clans", "swarm", "free_port", "colony", "syndicate", "none"]
ECONOMIES = {
    "settled": "Settled worlds, mixed trade",
    "mining": "Mining and ore yards",
    "ice": "Ice and drive fuel",
    "resort": "Resorts and medicine",
    "relic": "Relic research",
    "capital": "Government, banks and flight schools",
    "trade": "Free-port trade",
    "finance": "Finance and staging",
    "military": "Clan war industry",
    "industry": "Smelters and machinery",
    "refining": "Foundries and refining",
    "shipyard": "Shipyards",
    "hive": "Swarm hive",
    "brood": "Swarm breeding grounds",
    "electronics": "Grown electronics",
    "customs": "Swarm trade under customs",
    "transit": "Transit and tolls",
    "salvage": "Salvage and scavenging",
    "listening": "Listening post",
}
MUSIC = ["calm", "bright", "industrial", "alien", "tense", "sparse"]
AMBIENCE = ["busy", "quiet", "forge", "hive", "void", "storm", "wreck"]

def _t(hauler, courier, miner, police, bandit):
    return dict(hauler=hauler, courier=courier, miner=miner, police=police, bandit=bandit)

# key: government, authority, economy, exports, imports, population, landmark, flavour, traffic, music, ambience
IDENTITY = {
    "kepler": dict(government="Concord governor", authority="concord", economy="settled",
        exports=["food", "water", "parts"], imports=["meds", "textiles", "cores"], population=180_000_000,
        landmark=["Kepler Ring Docks", "The old colony docks where every new pilot is signed on."],
        flavour="Where most careers start: steady work, friendly lanes and a busy belt.",
        traffic=_t(3, 2, 3, 2, 0), music="calm", ambience="busy"),
    "ember": dict(government="Concord governor, Clan settlers", authority="concord", economy="mining",
        exports=["plating", "parts", "water"], imports=["food", "meds", "coolant"], population=42_000_000,
        landmark=["The Ember Cut", "A strip-mined moon still glowing from the first Clan claims."],
        flavour="Rough Concord border space settled by Clan miners, with the Clans' back door next door.",
        traffic=_t(3, 1, 4, 1, 1), music="industrial", ambience="forge"),
    "glacier": dict(government="Concord governor", authority="concord", economy="ice",
        exports=["water", "coolant", "food"], imports=["parts", "plating", "textiles"], population=65_000_000,
        landmark=["The Shelf", "A frozen world's ice shelf, cut into drive fuel by the megaton."],
        flavour="Ice worlds that fuel the Concord: the cheapest drive fuel in charted space.",
        traffic=_t(4, 1, 3, 2, 0), music="calm", ambience="quiet"),
    "aurora": dict(government="Concord governor", authority="concord", economy="resort",
        exports=["textiles", "meds", "food"], imports=["cores", "parts", "water"], population=95_000_000,
        landmark=["The Lightfall Resorts", "Hotels hung in the aurora, half lit by the Veil's glow."],
        flavour="Resorts and clinics on the edge of the Veil, where the rich come to rest.",
        traffic=_t(2, 4, 1, 2, 1), music="bright", ambience="quiet"),
    "eidolon": dict(government="None: the relic order keeps watch", authority="none", economy="relic",
        exports=["cores", "coolant", "water"], imports=["food", "meds", "parts"], population=8_000,
        landmark=["The Fold", "Where space folds back on itself around a relic older than anyone."],
        flavour="Where space folds: relic research in the Maelstrom's grip.",
        traffic=_t(1, 1, 2, 0, 1), music="sparse", ambience="void"),
    "concord_prime": dict(government="The Concord Senate", authority="concord", economy="capital",
        exports=["cores", "meds", "textiles"], imports=["food", "water", "plating"], population=4_200_000_000,
        landmark=["The Senate Spires", "Government towers lit day and night above the capital."],
        flavour="Seat of the Concord: government spires, banks and flight schools under heavy patrol.",
        traffic=_t(3, 3, 1, 4, 0), music="bright", ambience="busy"),
    "free_port": dict(government="Free-port charter", authority="free_port", economy="trade",
        exports=["textiles", "parts", "cores"], imports=["food", "coolant", "meds"], population=310_000_000,
        landmark=["The Open Exchange", "A trading floor where every faction's traders meet under one charter."],
        flavour="The Concord's open market. Every faction's traders meet here, and nobody may claim it.",
        traffic=_t(5, 3, 1, 2, 0), music="bright", ambience="busy"),
    "highbank": dict(government="Concord governor, bank charter", authority="concord", economy="finance",
        exports=["cores", "meds", "coolant"], imports=["food", "plating", "water"], population=240_000_000,
        landmark=["The Vault Ring", "A bank built as a ring station, guarded like a fortress."],
        flavour="Concord finance and the last staging post before the Narrows.",
        traffic=_t(3, 3, 1, 3, 0), music="calm", ambience="busy"),
    "clan_hold": dict(government="Clan war council", authority="clans", economy="military",
        exports=["plating", "parts", "food"], imports=["meds", "cores", "textiles"], population=520_000_000,
        landmark=["The Banner Wall", "A fortress hull hung with every clan's battle banners."],
        flavour="The Rustbanner Clans' fortress capital, reached by one highway from the Free Port.",
        traffic=_t(3, 2, 2, 0, 3), music="industrial", ambience="forge"),
    "anvil": dict(government="Clan smelter bosses", authority="clans", economy="industry",
        exports=["parts", "plating", "coolant"], imports=["water", "food", "cores"], population=150_000_000,
        landmark=["The Great Smelter", "A smelter the size of a moon, never once cooled."],
        flavour="Clan smelters and ore yards; the back door to Ember Verge.",
        traffic=_t(4, 1, 3, 0, 2), music="industrial", ambience="forge"),
    "cinder": dict(government="Clan foundry bosses", authority="clans", economy="refining",
        exports=["plating", "coolant", "water"], imports=["parts", "food", "meds"], population=120_000_000,
        landmark=["The Burning Fields", "Foundry worlds whose night sides glow with molten runoff."],
        flavour="Burning Clan foundry worlds on the edge of the Crucible.",
        traffic=_t(4, 1, 3, 0, 2), music="industrial", ambience="forge"),
    "ironwake": dict(government="Clan mining crews", authority="clans", economy="mining",
        exports=["water", "plating", "coolant"], imports=["food", "parts", "textiles"], population=30_000_000,
        landmark=["The Grinding Belts", "Belts so dense big hulls grind their plating off."],
        flavour="Dense Crucible belts where big hulls grind and small ones hide.",
        traffic=_t(3, 1, 5, 0, 2), music="industrial", ambience="storm"),
    "foundry": dict(government="Clan shipwrights", authority="clans", economy="shipyard",
        exports=["plating", "parts", "cores"], imports=["coolant", "water", "food"], population=90_000_000,
        landmark=["The Slipways", "Open slipways where Clan warships are welded in vacuum."],
        flavour="The Clans' shipyards, deep in the Crucible.",
        traffic=_t(4, 1, 2, 0, 2), music="industrial", ambience="forge"),
    "vharr_hive": dict(government="The Swarm mind", authority="swarm", economy="hive",
        exports=["cores", "meds", "food"], imports=["water", "parts", "plating"], population=6_000_000_000,
        landmark=["The Crown Hive", "A hive grown around a dead star, humming on every band."],
        flavour="Heart of the Vharr Swarm. Nothing human comes back from it.",
        traffic=_t(3, 0, 2, 0, 4), music="alien", ambience="hive"),
    "keth": dict(government="Swarm brood", authority="swarm", economy="industry",
        exports=["parts", "plating", "coolant"], imports=["water", "food", "textiles"], population=900_000_000,
        landmark=["The Resin Forges", "Swarm forges that grow hull plate out of resin."],
        flavour="A Swarm world facing the Graveyard.",
        traffic=_t(3, 0, 3, 0, 3), music="alien", ambience="hive"),
    "silith": dict(government="Swarm brood", authority="swarm", economy="electronics",
        exports=["cores", "coolant", "meds"], imports=["parts", "plating", "water"], population=700_000_000,
        landmark=["The Glass Gardens", "Fields of grown crystal circuitry around relic worlds."],
        flavour="Swarm-grown relic worlds.",
        traffic=_t(3, 0, 2, 0, 3), music="alien", ambience="hive"),
    "broodfall": dict(government="Swarm brood", authority="swarm", economy="brood",
        exports=["food", "meds", "water"], imports=["plating", "cores", "parts"], population=2_500_000_000,
        landmark=["The Nurseries", "Brood moons wrapped in resin, warm against the Maelstrom."],
        flavour="The Swarm's breeding grounds, facing the Maelstrom.",
        traffic=_t(2, 0, 2, 0, 4), music="alien", ambience="hive"),
    "vharr_gate": dict(government="Swarm customs", authority="swarm", economy="customs",
        exports=["cores", "meds", "textiles"], imports=["parts", "plating", "food"], population=40_000_000,
        landmark=["The Customs Maw", "The one dock the Swarm opens to outsiders, behind heavy scans."],
        flavour="The one place the Swarm trades, behind heavy customs.",
        traffic=_t(4, 1, 1, 3, 1), music="tense", ambience="hive"),
    "haven": dict(government="Colony council", authority="colony", economy="mining",
        exports=["water", "plating", "parts"], imports=["food", "meds", "textiles"], population=12_000_000,
        landmark=["Haven Shaft", "A mine sunk clean through a small world, open at both ends."],
        flavour="An independent mining colony south of the Narrows.",
        traffic=_t(3, 1, 4, 1, 1), music="calm", ambience="quiet"),
    "crossroads": dict(government="Lane wardens", authority="colony", economy="trade",
        exports=["textiles", "food", "parts"], imports=["coolant", "cores", "meds"], population=55_000_000,
        landmark=["The Four Lanes", "Four busy lanes meeting at one station, lit like a city street."],
        flavour="Busy independent junction: safe in its lanes, dangerous a few km off them.",
        traffic=_t(4, 3, 1, 2, 2), music="tense", ambience="busy"),
    "outlaw_port": dict(government="Gallows Rock syndicate", authority="syndicate", economy="trade",
        exports=["textiles", "meds", "cores"], imports=["food", "water", "parts"], population=3_000_000,
        landmark=["The Lantern Market", "Stalls and neon strung on cables outside the rock, where anything is for sale."],
        flavour="Gallows Rock, the outlaw port: lawless to the Concord, strict by its own rules.",
        traffic=_t(2, 2, 1, 0, 5), music="tense", ambience="busy"),
    "narrows": dict(government="Whoever holds it", authority="none", economy="transit",
        exports=["coolant", "parts", "water"], imports=["food", "meds", "plating"], population=600_000,
        landmark=["The Toll Line", "A string of toll beacons across the only highway east."],
        flavour="The only highway between the Concord and the east. Whoever holds it taxes it.",
        traffic=_t(4, 2, 0, 2, 2), music="tense", ambience="quiet"),
    "abandoned_works": dict(government="None: the company collapsed", authority="none", economy="salvage",
        exports=["plating", "parts", "cores"], imports=["food", "water", "meds"], population=20_000,
        landmark=["The Dead Works", "A whole company's works left to drift, lights still on in places."],
        flavour="A collapsed company's works in the Graveyard: wrecks, salvage and scavengers.",
        traffic=_t(1, 0, 3, 0, 3), music="sparse", ambience="wreck"),
    "pale_reach": dict(government="None", authority="none", economy="relic",
        exports=["cores", "water", "coolant"], imports=["food", "meds", "parts"], population=2_000,
        landmark=["The Pale Arch", "A relic arch catching starlight across the Gulf."],
        flavour="Uncharted relic space beyond the Eastern Gulf.",
        traffic=_t(1, 0, 1, 0, 1), music="sparse", ambience="void"),
    "farwatch": dict(government="Listening post wardens", authority="none", economy="listening",
        exports=["cores", "water", "coolant"], imports=["food", "meds", "plating"], population=5_000,
        landmark=["The Farwatch Dish", "An old listening dish still turned toward the dark."],
        flavour="An old listening post at the edge of the Gulf.",
        traffic=_t(1, 1, 1, 0, 1), music="sparse", ambience="void"),
}

FIELDS = ["government", "authority", "economy", "exports", "imports", "population",
          "landmark", "flavour", "traffic", "music", "ambience"]

def validate_identity(keys):
    """Every system has every field, with valid values (task 5.1 test)."""
    assert set(IDENTITY) == set(keys), ("identity for exactly the atlas systems", set(IDENTITY) ^ set(keys))
    for k, d in IDENTITY.items():
        assert list(d) == FIELDS, (k, "fields", list(d))
        assert d["government"] and d["flavour"], k
        assert d["authority"] in AUTHORITIES, (k, d["authority"])
        assert d["economy"] in ECONOMIES, (k, d["economy"])
        assert len(d["exports"]) == 3 and len(d["imports"]) == 3, k
        assert set(d["exports"] + d["imports"]) <= set(GOODS), k
        assert not set(d["exports"]) & set(d["imports"]), (k, "exports and imports overlap")
        assert isinstance(d["population"], int) and d["population"] > 0, k
        assert len(d["landmark"]) == 2 and all(d["landmark"]), k
        assert set(d["traffic"]) == set(ROLES) and sum(d["traffic"].values()) > 0, k
        assert d["music"] in MUSIC and d["ambience"] in AMBIENCE, k
