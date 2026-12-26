"""Authorities and laws (galaxy redesign task 6.1): who rules a system and
what is illegal there, as data.

Every atlas system names its authority in content_identity.py IDENTITY
(`authority`). careers/authority.gd (`g.authority`) reads this table from
content.json AUTHORITIES and answers the one question "is this act a crime
here, and what does it cost?"; careers/law.gd asks it before it records any
crime, and contraband.gd asks it which goods a scan confiscates.

Each authority:
  name       how the player reads it ("Concord law")
  faction    the faction it belongs to ("" for independents)
  line       one line for the map panel, the Security office and arrival
  illegal    contraband.gd GOODS keys that are banned here (scans take them)
  laws       act -> [wanted levels added, fine in CR]; [0, 0] is legal.
             Every authority lists every act in ACTS, so nothing is implied.
  customs    how hard its customs look, 0..1 (station scans, 6.2; gates, 6.5)
  corruption how easily its officials look away, 0..1 (bribes, task 6.5)
  patrol     base police coverage it brings to a system, 0..100 (6.2);
             authority.gd adds stations, relays, checkpoints, gates and
             the faction sim's garrison on top
  crime      base crime in its space, 0..100 (6.2)
  protects   its patrols keep outsiders safe (6.2). The Clans and the Swarm
             police their own law hard but guard their own people, so their
             space still reads Lawless to a traveller until task 6.3 rates
             danger by your standing with them

Acts are law.gd crime kinds, grouped as the roadmap names them:
  weapons     assault, murder, police_assault, police_kill, piracy, hunter_kill, reckless
  contraband  contraband (found on a scan), contraband_heavy (20+ units), evade_scan,
              high (taking them in public, onfoot/highs.gd), bribery (an official turned your bribe down and reported it, 6.5)
  mining      illegal_mining (unlicensed plot), restricted_ore (cutting cindrite)
  salvage     salvage (stripping a hulk in someone's space), sat_theft (cutting up a
              working satellite)
  trespass    trespass (hacking a comms relay), prison_escape
Who sees a crime is law.gd witnessed(), from authority.gd coverage_at()
(task 6.2: coverage, crime and customs per system, the label derived).
"""

GOODS = ["starsalt", "driftmoss", "burnrush", "spawnglass", "cindrite"]
ACTS = {
    "weapons": ["assault", "murder", "police_assault", "police_kill", "piracy", "hunter_kill", "reckless"],
    "contraband": ["contraband", "contraband_heavy", "evade_scan", "bribery", "high"],
    "mining": ["illegal_mining", "restricted_ore"],
    "salvage": ["salvage", "sat_theft"],
    "trespass": ["trespass", "prison_escape"],
}
ALL_ACTS = [a for group in ACTS.values() for a in group]
LEGAL = [0, 0]

# The Concord's code is the old fixed table in law.gd: every other authority
# is written as changes to it, so the differences read at a glance.
CONCORD = {
    "assault": [1, 0], "murder": [2, 0], "police_assault": [2, 0], "police_kill": [3, 0],
    "piracy": [2, 0], "hunter_kill": [1, 0], "reckless": [0, 150],
    "contraband": [1, 0], "contraband_heavy": [2, 0], "evade_scan": [1, 0], "bribery": [1, 0], "high": [0, 250],
    "illegal_mining": [0, 300], "restricted_ore": [1, 0],
    "salvage": LEGAL, "sat_theft": [1, 0],
    "trespass": [0, 500], "prison_escape": [3, 0],
}

def _code(**changes):
    out = dict(CONCORD)
    out.update(changes)
    return out

AUTHORITIES = {
    "concord": dict(
        name="Concord law", faction="concord",
        line="Every street drug, alien glass and cindrite banned; mining needs a licence; salvage is registered and legal.",
        illegal=["starsalt", "driftmoss", "burnrush", "spawnglass", "cindrite"],
        laws=_code(), customs=0.6, corruption=0.05,
        patrol=50, crime=15, protects=True),
    "free_port": dict(
        name="Free-port charter", faction="",
        line="Trade what you like, but no Vharr glass or combat stims, and no shooting on the lanes. Smuggled goods draw a fine, not a warrant.",
        illegal=["burnrush", "spawnglass"],
        laws=_code(contraband=[0, 800], contraband_heavy=[1, 0], evade_scan=[0, 600], bribery=[0, 1000],
                   restricted_ore=[0, 400], hunter_kill=LEGAL),
        customs=0.4, corruption=0.3,
        patrol=50, crime=20, protects=True),
    "colony": dict(
        name="Colony code", faction="",
        line="Settlers ban hard drugs and alien glass but mine where they like; cindrite is a fine, not a warrant.",
        illegal=["starsalt", "burnrush", "spawnglass"],
        laws=_code(contraband=[0, 1000], evade_scan=[0, 600], bribery=[0, 800], illegal_mining=LEGAL,
                   restricted_ore=[0, 400], trespass=[0, 300], hunter_kill=LEGAL, prison_escape=LEGAL),
        customs=0.3, corruption=0.25,
        patrol=25, crime=35, protects=True),
    "clans": dict(
        name="Clan law", faction="rust",
        line="The Clans keep their own law, and keep it short. They cook the drugs and cut the cindrite themselves. Brawls are a fine; only Vharr glass and killing a clansman bring a warrant.",
        illegal=["spawnglass"],
        laws=_code(assault=[0, 400], hunter_kill=LEGAL, reckless=LEGAL, illegal_mining=LEGAL,
                   restricted_ore=LEGAL, evade_scan=LEGAL, bribery=[0, 500], trespass=[0, 200], prison_escape=LEGAL),
        customs=0.1, corruption=0.6,
        patrol=40, crime=55, protects=False),
    "swarm": dict(
        name="Swarm law", faction="vharr",
        line="The Swarm owns every rock and wreck: mining or stripping a hull is theft, and its glass is sacred. Human drugs are none of its business.",
        illegal=["spawnglass"],
        laws=_code(assault=[2, 0], murder=[3, 0], contraband=[2, 0], contraband_heavy=[3, 0],
                   evade_scan=[2, 0], bribery=[2, 0], illegal_mining=[1, 0], restricted_ore=LEGAL, salvage=[1, 0],
                   trespass=[2, 0], hunter_kill=LEGAL, prison_escape=LEGAL),
        customs=1.0, corruption=0.0,
        patrol=65, crime=5, protects=False),
    "syndicate": dict(
        name="Syndicate rules", faction="",
        line="Anything sells at Gallows Rock. The syndicate settles its own scores; the Concord's laws stop at the Veil.",
        illegal=[],
        laws={a: LEGAL for a in ALL_ACTS},
        customs=0.0, corruption=1.0,
        patrol=0, crime=70, protects=False),
    "none": dict(
        name="No authority", faction="",
        line="Nobody rules here: nothing is illegal, and nobody is coming to help.",
        illegal=[],
        laws={a: LEGAL for a in ALL_ACTS},
        customs=0.0, corruption=0.0,
        patrol=0, crime=50, protects=False),
}

# Police posts of a system's own (task 6.2): coverage (and crime) a place has
# beyond what its authority, station, relays, gates and garrison give it, with
# the reason the player reads. protects overrides the authority's.
POSTS = {
    "narrows": dict(cov=45, protects=True, why="Toll Line wardens patrol the highway lanes"),
    "glacier": dict(cov=12, why="Concord escorts ride with every ice-haul convoy"),
    "free_port": dict(cov=12, why="Charter guards keep the market lanes open"),
    "highbank": dict(cov=12, why="Bank-charter security ships watch the vaults"),
    "kepler": dict(crime=10, why="A claim rush: jumpers and gangs work the start belts"),
}

# Smuggler contacts (task 6.5): fixers who post smuggling runs at their
# system's station once you have docked there. Each run carries one of their
# goods to a station where it is banned; trust (0..TRUST_MAX) grows with each
# delivery and falls with each lost load, and opens riskier, better-paid
# runs (careers/smuggling.gd). Names are our own.
#   system  atlas key of the station they work from
#   org     the organisation they work for (ORGS, task 6.6)
#   goods   contraband.gd GOODS keys they move
#   line    how they introduce themselves
CONTACTS = {
    "crowe": dict(name="Vesna Crowe", system="outlaw_port", org="lantern", goods=["starsalt", "driftmoss", "burnrush", "spawnglass"],
                  line="Runs the Lantern Market's back stalls. Moves anything, to anywhere, for a cut."),
    "harrow": dict(name="Old Harrow", system="clan_hold", org="cinder_hand", goods=["starsalt", "burnrush"],
                   line="Clan cook with more product than the Clans can use. Wants it in Concord hands."),
    "tensho": dict(name="Mira Tensho", system="free_port", org="lantern", goods=["driftmoss", "starsalt"],
                   line="Free-port broker. Legal on her dock, banned one jump away: that is her margin."),
    "quill": dict(name="Quill", system="abandoned_works", org="cinder_hand", goods=["burnrush", "cindrite"],
                  line="Strips the dead company's vaults for cindrite and stims. Pays in cash, asks nothing."),
    "morrow": dict(name="Dace Morrow", system="crossroads", org="lantern", goods=["driftmoss", "cindrite"],
                   line="Lane warden on the take. Knows which inspectors look away and when."),
    "listener": dict(name="The Listener", system="farwatch", org="lantern", goods=["spawnglass", "burnrush"],
                     line="Hears every ship that crosses the Gulf. Buys Vharr glass and sells it west."),
    "tallow": dict(name="Sim Tallow", system="ironwake", org="shears", goods=["cindrite", "starsalt"],
                   line="Weighs ore for the Clans by day and other people's ships by night. Never asks whose."),
    "lisle": dict(name="Percy Lisle", system="narrows", org="evening_set", goods=["driftmoss", "starsalt"],
                  line="Runs the first-class lounge at the Narrows. Reads every passenger list, so he knows who isn't at home."),
}
TRUST_MAX = 4

# Organisations (task 6.6): standing with groups below faction level, each
# its own score. Helping one never touches another by itself: a syndicate's
# runs cost you with the law only through the crimes the law actually sees
# (law.gd on_crime), never through a morality score. factions/orgs.gd.
#   kind    authority, guild, corporation, institute, syndicate or settlement
#   faction the faction it answers to ("" for independents)
#   docks   atlas systems where it runs the station dock: Hostile, you are
#           refused docking there
#   reach   further systems where it works (earns, minds and prices count
#           in docks + reach)
#   trade   prices its rank moves where it works: shops (station shops),
#           fuel (drive fuel), toll (gate tolls), sell (what stations pay for
#           cargo), fence (black market prices)
#   earns   what raises it: haul (cargo hauls from its docks), run (its
#           contacts' smuggling runs), fence, sell, bounty (bounties, escorts,
#           cleared sites), rescue, salvage, plot (mining plots), back_room
#           (Back Room jobs), declare (declaring at customs), fines (paying
#           your record)
#   minds   what lowers it besides failing its work: crime (a crime its
#           people witness where it works), betrayal (losing or declaring a
#           load its contacts gave you)
#   access  [rank, perk, text]: fast_lane (customs scan you less where it
#           works), queue_skip (waved to the front of its gate queues),
#           inner_circle (its contacts offer runs a tier harder)
ORG_KINDS = ["authority", "guild", "corporation", "institute", "syndicate", "settlement"]
ORG_TRADE = ["shops", "fuel", "toll", "sell", "fence"]
ORG_EARNS = ["haul", "run", "fence", "sell", "bounty", "rescue", "salvage", "plot", "back_room", "declare", "fines"]
ORG_MINDS = ["crime", "betrayal"]
ORG_PERKS = ["fast_lane", "queue_skip", "inner_circle"]
ORGS = {
    "customs": dict(name="Concord Customs Service", kind="authority", faction="concord",
                    docks=[], reach=["kepler", "ember", "glacier", "aurora", "concord_prime", "highbank"],
                    line="Inspectors at every Concord dock and gate. Honest declarations earn a trusted-trader flag.",
                    trade=["toll"], earns=["declare", "fines", "bounty"], minds=["crime"],
                    access=[[3, "fast_lane", "Trusted-trader flag: customs scan you a quarter less"],
                            [4, "fast_lane", "Green channel: customs scan you half as often"]]),
    "charter": dict(name="Free-port Charter Board", kind="authority", faction="",
                    docks=["free_port"], reach=["highbank"],
                    line="The merchant houses that write the free port's charter and keep its lanes open.",
                    trade=["shops", "sell"], earns=["haul", "sell", "declare", "fines"], minds=["crime"],
                    access=[[4, "fast_lane", "Charter member: free-port customs scan you half as often"]]),
    "toll_line": dict(name="Toll Line Wardens", kind="authority", faction="",
                      docks=["narrows"], reach=["crossroads"],
                      line="Wardens who hold the Narrows highway and charge every ship that uses it.",
                      trade=["toll", "fuel"], earns=["bounty", "haul", "fines"], minds=["crime"],
                      access=[[3, "queue_skip", "Waved to the front of the Toll Line gate queues"]]),
    # The four Concord bodies (audit 2026-12, Angus): once "your corporation's
    # divisions" with a reputation of their own (S.rep), now Concord bodies.
    # The board work they post counts as Concord work (faction standing,
    # tiers, influence.gd); their own score here is the org layer on top.
    "kma": dict(name="Kepler Mining Authority", kind="authority", faction="concord",
                docks=[], reach=["kepler", "ember", "glacier", "aurora", "concord_prime", "highbank"],
                line="The Concord's mining regulator: licenses every claim, posts the combat ladder and keeps the rim safe enough to mine.",
                trade=[], earns=["plot", "bounty", "rescue"], minds=["crime"],
                access=[[3, "queue_skip", "Licensed miner: waved to the front of Concord gate queues"]]),
    "halvorsen": dict(name="Halvorsen Heavy Industries", kind="corporation", faction="concord",
                      docks=[], reach=["kepler", "ember", "glacier", "aurora", "concord_prime", "highbank"],
                      line="Concord-chartered smelters and refineries with the biggest ore order books in charted space.",
                      trade=["shops"], earns=["salvage", "plot", "sell"], minds=["crime"],
                      access=[]),
    "meridian": dict(name="Meridian Research Institute", kind="institute", faction="concord",
                     docks=[], reach=["kepler", "ember", "glacier", "aurora", "concord_prime", "highbank"],
                     line="The Concord's research arm: funds surveys, wreck studies and anything that glows.",
                     trade=[], earns=["salvage", "plot", "rescue"], minds=["crime"],
                     access=[]),
    "haulers": dict(name="Free Haulers Guild", kind="guild", faction="concord",
                    docks=[], reach=["kepler", "ember", "glacier", "aurora", "concord_prime", "highbank", "free_port"],
                    line="Concord-chartered freighter crews who run the lanes between every station and hire guns to see cargo arrive.",
                    trade=["fuel"], earns=["haul", "sell", "bounty"], minds=["crime"],
                    access=[]),
    "prospectors": dict(name="Prospectors' Union", kind="guild", faction="",
                        docks=[], reach=["kepler", "ember", "ironwake", "haven"],
                        line="Independent miners who pool claims, haulers and rescue tugs.",
                        trade=["sell", "fuel"], earns=["plot", "sell", "rescue"], minds=["crime"],
                        access=[]),
    "wreckwrights": dict(name="Wreckwrights' Guild", kind="guild", faction="",
                         docks=["abandoned_works"], reach=["foundry", "crossroads"],
                         line="Salvors who strip dead hulls and the dead company's yards, by guild rules.",
                         trade=["shops", "sell"], earns=["salvage", "haul", "sell"], minds=["crime"],
                         access=[]),
    "colonies": dict(name="Free Colonies Compact", kind="settlement", faction="",
                     docks=["haven", "crossroads"], reach=[],
                     line="Settler councils who share patrols, fuel and work between their worlds.",
                     trade=["fuel", "shops"], earns=["haul", "rescue", "bounty"], minds=["crime"],
                     access=[]),
    "frontier": dict(name="Gulf Settlers' Pact", kind="settlement", faction="",
                     docks=["eidolon", "pale_reach", "farwatch"], reach=[],
                     line="Three frontier towns past the Gulf that live on what pilots bring them.",
                     trade=["shops", "sell"], earns=["haul", "rescue", "bounty", "sell"], minds=["crime"],
                     access=[]),
    "lantern": dict(name="Lantern Syndicate", kind="syndicate", faction="",
                    docks=["outlaw_port"], reach=["free_port", "crossroads", "farwatch"],
                    line="Runs the Lantern Market and every fixer who sells out of it.",
                    trade=["fence"], earns=["run", "fence", "back_room"], minds=["betrayal"],
                    access=[[3, "inner_circle", "Its fixers offer runs a tier harder"]]),
    "cinder_hand": dict(name="Cinder Hand", kind="syndicate", faction="",
                        docks=[], reach=["clan_hold", "abandoned_works"],
                        line="Clan cooks and vault strippers who sell what the Clans can't use.",
                        trade=["fence"], earns=["run", "fence"], minds=["betrayal"],
                        access=[[3, "inner_circle", "Its fixers offer runs a tier harder"]]),
    "shears": dict(name="Shears", kind="syndicate", faction="",
                   docks=[], reach=["ironwake", "foundry"],
                   line="Ship thieves. A hull goes into their rock whole and comes out as parts nobody can trace.",
                   trade=["fence"], earns=["run", "fence"], minds=["betrayal"],
                   access=[[3, "inner_circle", "Its fixers offer runs a tier harder"]]),
    "evening_set": dict(name="Evening Set", kind="syndicate", faction="",
                        docks=[], reach=["aurora", "highbank", "narrows"],
                        line="Burglars with good manners. They read the guest list, wait for the lights to go out and take one thing.",
                        trade=["fence"], earns=["run", "fence"], minds=["betrayal"],
                        access=[[3, "inner_circle", "Its fixers offer runs a tier harder"]]),
    # A peaceful alien race: its ranks, work and gifts are factions/kith.gd
    "oruun": dict(name="Oruun", kind="settlement", faction="",
                  docks=[], reach=["crossroads"],
                  line="Neighbours who lost their worlds to the Swarm. They work by sound, sell none of it, and give their tools to friends.",
                  trade=[], earns=["rescue"], minds=[], access=[]),
    "thessil": dict(name="Thessil", kind="settlement", faction="",
                    docks=[], reach=["crossroads"],
                    line="Growers and healers whose world the Vharr stripped. They sell medicine and food, and keep the best of what they grow for friends.",
                    trade=[], earns=["rescue"], minds=[], access=[]),
}

def validate_law(identity_authorities):
    """Every authority the identities name has a full law table (task 6.1)."""
    assert set(AUTHORITIES) == set(identity_authorities), set(AUTHORITIES) ^ set(identity_authorities)
    for k, a in AUTHORITIES.items():
        assert a["name"] and a["line"], k
        assert set(a["laws"]) == set(ALL_ACTS), (k, set(a["laws"]) ^ set(ALL_ACTS))
        for act, pen in a["laws"].items():
            assert len(pen) == 2 and 0 <= pen[0] <= 5 and pen[1] >= 0, (k, act, pen)
        assert set(a["illegal"]) <= set(GOODS), (k, a["illegal"])
        assert 0.0 <= a["customs"] <= 1.0 and 0.0 <= a["corruption"] <= 1.0, k
        assert 0 <= a["patrol"] <= 100 and 0 <= a["crime"] <= 100 and isinstance(a["protects"], bool), k
    import content_atlas
    from content_identity import IDENTITY
    keys = {r[0] for r in content_atlas._S}
    for k, p in POSTS.items():
        assert k in keys and p["why"], k
        assert -50 <= p.get("cov", 0) <= 60 and -50 <= p.get("crime", 0) <= 50, k
    for k, c in CONTACTS.items():
        assert c["name"] and c["line"] and c["system"] in keys, k
        assert c["goods"] and set(c["goods"]) <= set(GOODS), k
        # a contact deals where their goods are not banned
        auth = IDENTITY[c["system"]]["authority"]
        assert not set(c["goods"]) & set(AUTHORITIES[auth]["illegal"]), (k, auth)
    docked = {}
    for k, o in ORGS.items():
        assert o["name"] and o["line"] and o["kind"] in ORG_KINDS, k
        assert o["docks"] or o["reach"], k
        assert set(o["docks"]) <= keys and set(o["reach"]) <= keys, k
        assert not set(o["docks"]) & set(o["reach"]), k
        for d in o["docks"]:
            assert d not in docked, (k, d, docked.get(d))   # one org runs a dock
            docked[d] = k
        assert set(o["trade"]) <= set(ORG_TRADE) and set(o["earns"]) <= set(ORG_EARNS), k
        assert set(o["minds"]) <= set(ORG_MINDS), k
        for a in o["access"]:
            assert 1 <= a[0] <= 5 and a[1] in ORG_PERKS and a[2], (k, a)
        # a syndicate never minds crime, and no faction answers for one
        if o["kind"] == "syndicate":
            assert "crime" not in o["minds"] and o["faction"] == "", k
    for k, c in CONTACTS.items():
        assert ORGS.get(c["org"], {}).get("kind") == "syndicate", k
    # the point of 6.1: the same act is legal somewhere and a crime elsewhere
    for act in ["illegal_mining", "restricted_ore", "salvage", "contraband"]:
        pens = {tuple(a["laws"][act]) for a in AUTHORITIES.values()}
        assert len(pens) > 1, act

def table():
    return {k: dict(a, laws={act: list(p) for act, p in a["laws"].items()}) for k, a in AUTHORITIES.items()}
