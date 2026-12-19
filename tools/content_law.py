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
              bribery (an official turned your bribe down and reported it, 6.5)
  mining      illegal_mining (unlicensed plot), restricted_ore (cutting cindrite)
  salvage     salvage (stripping a hulk in someone's space)
  trespass    trespass (hacking a comms relay), prison_escape
Who sees a crime is law.gd witnessed(), from authority.gd coverage_at()
(task 6.2: coverage, crime and customs per system, the label derived).
"""

GOODS = ["starsalt", "driftmoss", "burnrush", "spawnglass", "cindrite"]
ACTS = {
    "weapons": ["assault", "murder", "police_assault", "police_kill", "piracy", "hunter_kill", "reckless"],
    "contraband": ["contraband", "contraband_heavy", "evade_scan", "bribery"],
    "mining": ["illegal_mining", "restricted_ore"],
    "salvage": ["salvage"],
    "trespass": ["trespass", "prison_escape"],
}
ALL_ACTS = [a for group in ACTS.values() for a in group]
LEGAL = [0, 0]

# The Concord's code is the old fixed table in law.gd: every other authority
# is written as changes to it, so the differences read at a glance.
CONCORD = {
    "assault": [1, 0], "murder": [2, 0], "police_assault": [2, 0], "police_kill": [3, 0],
    "piracy": [2, 0], "hunter_kill": [1, 0], "reckless": [0, 150],
    "contraband": [1, 0], "contraband_heavy": [2, 0], "evade_scan": [1, 0], "bribery": [1, 0],
    "illegal_mining": [0, 300], "restricted_ore": [1, 0],
    "salvage": LEGAL,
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
        line="The Clans cook the drugs and cut the cindrite themselves. Brawls are a fine; only Vharr glass and killing a clansman bring a warrant.",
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
#   goods   contraband.gd GOODS keys they move
#   line    how they introduce themselves
CONTACTS = {
    "crowe": dict(name="Vesna Crowe", system="outlaw_port", goods=["starsalt", "driftmoss", "burnrush", "spawnglass"],
                  line="Runs the Lantern Market's back stalls. Moves anything, to anywhere, for a cut."),
    "harrow": dict(name="Old Harrow", system="clan_hold", goods=["starsalt", "burnrush"],
                   line="Clan cook with more product than the Clans can use. Wants it in Concord hands."),
    "tensho": dict(name="Mira Tensho", system="free_port", goods=["driftmoss", "starsalt"],
                   line="Free-port broker. Legal on her dock, banned one jump away: that is her margin."),
    "quill": dict(name="Quill", system="abandoned_works", goods=["burnrush", "cindrite"],
                  line="Strips the dead company's vaults for cindrite and stims. Pays in cash, asks nothing."),
    "morrow": dict(name="Dace Morrow", system="crossroads", goods=["driftmoss", "cindrite"],
                   line="Lane warden on the take. Knows which inspectors look away and when."),
    "listener": dict(name="The Listener", system="farwatch", goods=["spawnglass", "burnrush"],
                     line="Hears every ship that crosses the Gulf. Buys Vharr glass and sells it west."),
}
TRUST_MAX = 4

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
    # the point of 6.1: the same act is legal somewhere and a crime elsewhere
    for act in ["illegal_mining", "restricted_ore", "salvage", "contraband"]:
        pens = {tuple(a["laws"][act]) for a in AUTHORITIES.values()}
        assert len(pens) > 1, act

def table():
    return {k: dict(a, laws={act: list(p) for act, p in a["laws"].items()}) for k, a in AUTHORITIES.items()}
