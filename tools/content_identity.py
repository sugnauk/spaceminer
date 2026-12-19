"""System identities (galaxy redesign task 5.1): each atlas system's character as data.

Imported by content.py, which writes IDENTITY into godot/content.json
(keyed by the atlas system key). godot/src/galaxy/identity.gd (g.identity)
reads it; the batches 5.2 to 5.6 fill in planets, shops and contracts on
top of it.

Fields (every system has every one; validate_identity checks):
  gov        who governs it (display name)
  authority  concord | rust | vharr | port | coop | gallows | none: whose
             laws apply (task 6.1 builds the law tables on this)
  economy    ECON key: what the system lives on
  exports    three merchant goods its station produces (sells cheap)
  imports    three goods it consumes (buys dear); never the same as an export
  pop        population, in people (0 = nobody lives there)
  landmark   [name, one line]: the thing you recognise it by
  flavour    one line in the voice of a travel guide
  traffic    five NPC roles, in order, that fill its station fleets after the
             fixed hauler and miner (flight/traffic.gd roles_for); police only
             fly in lawful space, bandits only in lawless space
  mood       music mood for its place themes: calm | bright | industrial |
             tense | alien | eerie | lonely
  ambience   ambient bed: civic | market | industrial | ice | storm | hive |
             wreck | void | den
"""

GOODS = ["food", "water", "meds", "parts", "coolant", "plating", "textiles", "cores"]
ECON = ["mixed", "finance", "trade", "industry", "shipyards", "mining", "ice", "agri",
        "research", "military", "transit", "salvage", "hive", "relic", "none"]
AUTHORITIES = ["concord", "rust", "vharr", "port", "coop", "gallows", "none"]
ROLES = ["hauler", "courier", "miner", "police", "bandit"]
MOODS = ["calm", "bright", "industrial", "tense", "alien", "eerie", "lonely"]
AMBIENCE = ["civic", "market", "industrial", "ice", "storm", "hive", "wreck", "void", "den"]


def _id(gov, authority, economy, exports, imports, pop, landmark, flavour, traffic, mood, ambience):
    return dict(gov=gov, authority=authority, economy=economy, exports=exports, imports=imports, pop=pop,
                landmark=landmark, flavour=flavour, traffic=traffic, mood=mood, ambience=ambience)


IDENTITY = {
    # --- the starting region (Concord)
    "kepler": _id("Concord Assembly", "concord", "mixed", ["food", "water", "parts"], ["meds", "coolant", "textiles"], 38000000,
                  ["Terra Skyhook", "A cable to orbit from Terra's capital, lit like a needle at night."],
                  "Where most corporations start: gentle belts, busy lanes and a helpful port authority.",
                  ["courier", "hauler", "police", "miner", "courier"], "calm", "civic"),
    "ember": _id("Forgeheart Guilds, under the Concord", "concord", "industry", ["plating", "parts", "coolant"], ["food", "water", "meds"], 9000000,
                 ["The Forgeheart Crucibles", "Furnace towers on Forgeheart that glow through the ash."],
                 "A furnace system of guild smelters, run hot and loose by Concord standards.",
                 ["miner", "hauler", "miner", "hauler", "courier"], "industrial", "industrial"),
    "glacier": _id("Concord Assembly", "concord", "ice", ["water", "coolant", "food"], ["parts", "plating", "textiles"], 6000000,
                   ["Boreal Ice Cathedral", "A frozen dome of ice vaults where the Concord keeps its seed banks."],
                   "Cold, quiet and orderly: the cheapest drive fuel in the Concord and the slowest engines.",
                   ["hauler", "hauler", "police", "courier", "miner"], "calm", "ice"),
    "aurora": _id("Concord Assembly", "concord", "mining", ["plating", "cores", "water"], ["food", "meds", "parts"], 2500000,
                  ["The Ringed Giants", "Two banded giants whose rings light up in every magnetic storm."],
                  "Storm-lit belts at the edge of the Veil, where the Concord's patrols thin out.",
                  ["miner", "miner", "hauler", "courier", "police"], "bright", "storm"),
    "eidolon": _id("Nobody", "none", "relic", ["cores", "plating", "water"], ["food", "meds", "coolant"], 1200,
                   ["The Fold", "A rift where space folds back on itself and the stars repeat."],
                   "A handful of relic hunters live here, and they rarely agree on what they have seen.",
                   ["courier", "miner", "bandit", "courier", "hauler"], "eerie", "void"),
    # --- Concord space
    "concord_prime": _id("Concord Assembly (seat)", "concord", "finance", ["cores", "textiles", "meds"], ["food", "water", "plating"], 120000000,
                         ["The Assembly Spires", "White government towers above the banks and flight schools."],
                         "Seat of the Concord: banks, flight schools, resorts and more patrols than anywhere else.",
                         ["courier", "police", "courier", "hauler", "police"], "bright", "civic"),
    "free_port": _id("Free Port Charter", "port", "trade", ["textiles", "food", "parts"], ["cores", "meds", "coolant"], 22000000,
                     ["The Grand Exchange", "A gilded trading floor where every faction's traders meet."],
                     "Everything is for sale and nobody may claim the port: the Charter sees to that.",
                     ["hauler", "courier", "hauler", "police", "courier"], "bright", "market"),
    "highbank": _id("Concord Assembly", "concord", "finance", ["cores", "meds", "textiles"], ["food", "parts", "coolant"], 15000000,
                    ["The Vault Moon", "A hollowed moon that holds the Concord's reserves, ringed with guns."],
                    "Bankers and soldiers: the last staging post before the Narrows.",
                    ["police", "hauler", "courier", "police", "hauler"], "tense", "civic"),
    # --- Rustbanner space
    "clan_hold": _id("Clan Council", "rust", "military", ["plating", "parts", "coolant"], ["food", "meds", "textiles"], 14000000,
                     ["The Banner Wall", "A fortress ring hung with the battle banners of every clan."],
                     "The Clans' fortress capital. Loud, proud and armed to the teeth.",
                     ["hauler", "courier", "miner", "hauler", "courier"], "tense", "industrial"),
    "anvil": _id("Clan Council", "rust", "industry", ["parts", "plating", "water"], ["food", "coolant", "cores"], 7000000,
                 ["The Hammerworks", "Smelters the size of moons, ringing day and night."],
                 "Clan smelters and ore yards, and the back door to Ember Verge.",
                 ["miner", "hauler", "miner", "hauler", "courier"], "industrial", "industrial"),
    "cinder": _id("Clan Council", "rust", "industry", ["coolant", "plating", "parts"], ["water", "food", "meds"], 5000000,
                  ["The Burning Stair", "Foundry terraces cut into a world that never stops burning."],
                  "Burning foundry worlds on the edge of the Crucible.",
                  ["miner", "hauler", "hauler", "miner", "courier"], "industrial", "industrial"),
    "ironwake": _id("Clan Council", "rust", "mining", ["plating", "water", "parts"], ["food", "meds", "coolant"], 1800000,
                    ["The Grinding Field", "Belts so dense the rocks wear each other smooth."],
                    "Dense Crucible belts where big hulls grind and small ones hide.",
                    ["miner", "miner", "hauler", "miner", "courier"], "industrial", "storm"),
    "foundry": _id("Clan Council", "rust", "shipyards", ["plating", "parts", "cores"], ["food", "water", "coolant"], 4000000,
                   ["The Slipways", "Open-space shipyards where Clan warships are welded in the dark."],
                   "The Clans' shipyards, deep in the Crucible.",
                   ["hauler", "miner", "hauler", "courier", "hauler"], "industrial", "industrial"),
    # --- Vharr space
    "vharr_hive": _id("The Swarm", "vharr", "hive", ["cores", "meds", "coolant"], ["food", "water", "plating"], 900000000,
                      ["The Mother Spire", "A living tower of resin that sings on every frequency."],
                      "Heart of the Vharr Swarm. Nothing human comes back from it.",
                      ["hauler", "bandit", "hauler", "courier", "bandit"], "alien", "hive"),
    "keth": _id("The Swarm", "vharr", "hive", ["plating", "coolant", "cores"], ["water", "parts", "food"], 60000000,
                ["The Watching Ridge", "Hive towers that face the Graveyard and never sleep."],
                "A Swarm world facing the Graveyard.",
                ["hauler", "bandit", "miner", "bandit", "hauler"], "alien", "hive"),
    "silith": _id("The Swarm", "vharr", "relic", ["cores", "meds", "textiles"], ["water", "parts", "plating"], 25000000,
                  ["The Grown Ruins", "Relic halls the Swarm has grown over and kept alive."],
                  "Swarm-grown relic worlds.",
                  ["courier", "hauler", "bandit", "courier", "hauler"], "alien", "hive"),
    "broodfall": _id("The Swarm", "vharr", "hive", ["meds", "food", "coolant"], ["parts", "plating", "cores"], 300000000,
                     ["The Brood Fields", "Warm nurseries drifting at the Maelstrom's edge."],
                     "The Swarm's breeding grounds, facing the Maelstrom.",
                     ["bandit", "hauler", "bandit", "miner", "hauler"], "alien", "hive"),
    "vharr_gate": _id("The Swarm (Gate customs)", "vharr", "trade", ["cores", "meds", "coolant"], ["parts", "food", "textiles"], 3000000,
                      ["The Customs Maw", "The Swarm's only trading dock, behind a gate of resin teeth."],
                      "The one place the Swarm trades, behind heavy customs and only with those it trusts.",
                      ["hauler", "hauler", "courier", "bandit", "hauler"], "tense", "hive"),
    # --- independent space
    "haven": _id("Haven Mining Co-op", "coop", "mining", ["water", "plating", "parts"], ["food", "meds", "textiles"], 3500000,
                 ["The Co-op Rigs", "Old mining platforms bolted together into one town."],
                 "An independent mining colony south of the Narrows: honest work, few questions.",
                 ["miner", "hauler", "miner", "courier", "police"], "calm", "industrial"),
    "crossroads": _id("Crossroads Lane Authority", "port", "transit", ["food", "textiles", "parts"], ["coolant", "water", "cores"], 8000000,
                      ["The Beacon Cross", "Four lane beacons that light the busiest junction in the east."],
                      "Safe inside its patrolled lanes and dangerous a few km off them.",
                      ["hauler", "courier", "police", "hauler", "courier"], "tense", "market"),
    "outlaw_port": _id("The Gallows Code", "gallows", "trade", ["meds", "cores", "textiles"], ["food", "plating", "coolant"], 400000,
                       ["The Gallows", "The old ore gantry where the port hangs its own rule-breakers' ships."],
                       "Lawless to the Concord, strict by its own rules: pay your dues and keep your word.",
                       ["bandit", "courier", "hauler", "bandit", "courier"], "tense", "den"),
    # --- contested space
    "narrows": _id("Whoever holds the toll stations", "none", "transit", ["coolant", "parts", "food"], ["plating", "meds", "water"], 600000,
                   ["The Toll Gates", "Fortified stations across the only highway east, bristling with flags."],
                   "The only highway between the Concord and the east. Whoever holds it taxes it.",
                   ["hauler", "hauler", "courier", "hauler", "courier"], "tense", "civic"),
    "abandoned_works": _id("Nobody", "none", "salvage", ["parts", "plating", "cores"], ["food", "water", "meds"], 2000,
                           ["The Dead Works", "A collapsed company's refinery, still lit by failing reactors."],
                           "Wrecks, salvage and scavengers in the Graveyard.",
                           ["miner", "courier", "hauler", "courier", "miner"], "eerie", "wreck"),
    # --- uncharted space
    "pale_reach": _id("Nobody", "none", "relic", ["cores", "water", "coolant"], ["food", "meds", "parts"], 300,
                      ["The White Shoal", "A drift of pale relic stones that hum when scanned."],
                      "Uncharted relic space beyond the Eastern Gulf. Bring everything you need.",
                      ["courier", "miner", "courier", "hauler", "miner"], "lonely", "void"),
    "farwatch": _id("Farwatch Keepers", "none", "research", ["cores", "water", "plating"], ["food", "meds", "parts"], 800,
                    ["The Listening Dish", "A dish the size of a moon, still listening to the dark."],
                    "An old listening post at the edge of the Gulf, kept running by a stubborn few.",
                    ["courier", "hauler", "miner", "courier", "hauler"], "lonely", "void"),
}

FIELDS = ["gov", "authority", "economy", "exports", "imports", "pop", "landmark", "flavour", "traffic", "mood", "ambience"]


def validate_identity(atlas):
    """Every system has every field, and the values are known (task 5.1 'tests')."""
    keys = [s["key"] for s in atlas["systems"]]
    assert set(IDENTITY) == set(keys), ("identity keys differ from the atlas", set(IDENTITY) ^ set(keys))
    exported, imported = set(), set()
    for k, d in IDENTITY.items():
        assert list(d) == FIELDS, (k, list(d))
        assert d["authority"] in AUTHORITIES, (k, d["authority"])
        assert d["economy"] in ECON, (k, d["economy"])
        for f in ("exports", "imports"):
            assert len(d[f]) == 3 and len(set(d[f])) == 3 and set(d[f]) <= set(GOODS), (k, f, d[f])
        assert not set(d["exports"]) & set(d["imports"]), (k, "exports and imports overlap")
        exported |= set(d["exports"])
        imported |= set(d["imports"])
        assert isinstance(d["pop"], int) and d["pop"] >= 0, k
        assert len(d["landmark"]) == 2 and all(d["landmark"]), k
        assert d["gov"] and d["flavour"], k
        assert len(d["traffic"]) == 5 and set(d["traffic"]) <= set(ROLES), (k, d["traffic"])
        assert d["mood"] in MOODS and d["ambience"] in AMBIENCE, k
    assert exported == set(GOODS) and imported == set(GOODS), ("every good is made and wanted somewhere", exported, imported)
