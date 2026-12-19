"""System showcases (galaxy redesign tasks 5.2-5.6): what makes each system
recognisable and worth a return trip, built in batches of five.

Imported by content_atlas.py, which puts one SHOWCASE entry on the matching
ATLAS system as `showcase` (systems without one get {}). The game reads it
through galaxy.gd showcase(si). Batch 5.2 is the Concord: Concord Prime,
Central Free Port, Highbank, and a retheme of the four starting systems.

  planets    generated systems only: [name, planet type] for each planet in
             order (the count must match the atlas), the capital first. The
             rocks and resources still come from the system's seed.
  station    the main station's name, when it isn't "<first word> Exchange"
  city       [name, maker, line]: the capital city, the ship maker whose home
             showroom it is (capitals.gd MAKERS) and its description
  landmark   [voxel model, scale]: the landmark (identity.landmark names it)
             drawn in orbit round the station planet (galaxy/landmarks.gd)
  contracts  signature contracts, one posted on the system's boards at a
             time (galaxy/landmarks.gd): kind haul (merchant run: goods, to,
             twist, pay) or escort / bounty (mercenary board: pay)
"""

PLANET_TYPES = ["temperate", "ocean", "desert", "volcanic", "toxic", "metallic", "frozen",
                "crystalline", "magnetic", "rogue", "anomalous", "gas"]
MAKERS = ["Optimus", "Atlas", "Corvane", "WarTech", "Helix", "Umbra"]
LANDMARKS = ["vx_lm_habring", "vx_lm_forge", "vx_lm_icetower", "vx_lm_greenhouse", "vx_lm_elevator",
             "vx_lm_bazaar", "vx_lm_bastion", "vx_lm_megadish", "vx_lm_rockhold", "vx_lm_solarfarm",
             "vx_lm_statue", "vx_lm_logihub"]
KINDS = ["haul", "escort", "bounty"]
TWISTS = ["", "rush", "fragile", "ambush", "hidden"]

def _haul(title, text, goods, to, pay=1.2, twist=""):
    return dict(kind="haul", title=title, text=text, goods=goods, to=to, twist=twist, pay=pay)

def _merc(kind, title, text, pay=1.3):
    return dict(kind=kind, title=title, text=text, pay=pay)

SHOWCASE = {
    # ---- 5.2 the Concord ------------------------------------------------
    "kepler": dict(
        city=["Meridian", "Optimus", "Terra's capital, where most careers start: the old colony port under the tower, a market canyon and Optimus's home showroom of mining hulls."],
        landmark=["vx_lm_habring", 2.2],
        contracts=[
            _haul("Ring Docks supply run", "The Kepler Ring Docks send machine parts out to the Ember Verge claims. Steady work the docks keep for new pilots.", "parts", "ember", 1.25),
            _merc("bounty", "Ring Docks bounty", "The docks post a bounty on a raider who preys on new pilots leaving Kepler. They pay extra to see it gone.", 1.35),
        ]),
    "ember": dict(
        city=["Anvilgate", "WarTech", "A furnace city that Clan settlers built on Concord ground: foundries, arms halls and WarTech's warship showroom."],
        landmark=["vx_lm_forge", 2.2],
        contracts=[
            _haul("Ember Cut plating", "Fresh plating from the Ember Cut for the traders at the Central Free Port. The Clan settlers pay well for a reliable hauler.", "plating", "free_port", 1.25),
            _merc("escort", "Ore freighter out of the Cut", "A Clan settler freighter is leaving the Ember Cut heavy with ore, and raiders know its schedule. Ride with it.", 1.35),
        ]),
    "glacier": dict(
        city=["Hearthmoor", "Corvane", "The Concord's fuel city: tanker docks over the ice shelf, spotless streets and Corvane's luxury showroom."],
        landmark=["vx_lm_icetower", 2.2],
        contracts=[
            _haul("Shelf fuel run", "Coolant from the Shelf for the patrol fleets staging at Highbank. The fleet wants it before its next push into the Narrows.", "coolant", "highbank", 1.25, "rush"),
            _merc("escort", "Tanker escort", "A fuel tanker is leaving the Shelf for the lanes. A full tanker is the richest prize in the Concord; keep raiders off it.", 1.3),
        ]),
    "aurora": dict(
        city=["Prism Reach", "Helix", "Glass resort towers on a crystal plain, lit by the Veil. Helix Dynamics shows off its fast yachts here."],
        landmark=["vx_lm_greenhouse", 2.2],
        contracts=[
            _haul("Lightfall clinic supplies", "The Lightfall clinics send their medicines to the Senate hospitals on Concord Prime. Handle them gently.", "meds", "concord_prime", 1.3, "fragile"),
            _merc("escort", "Resort yacht escort", "A guest of the Lightfall Resorts wants an armed escort past the Veil's edge. Rich guests tip well.", 1.4),
        ]),
    "concord_prime": dict(
        planets=[["Prime", "temperate"], ["Tribune", "ocean"], ["Lyceum", "crystalline"], ["Magistrate", "gas"]],
        city=["Concordia", "Corvane", "The Senate's city under the Senate Spires: government towers, banks and flight schools, and Corvane's flagship showroom."],
        landmark=["vx_lm_elevator", 2.5],
        contracts=[
            _haul("Senate dispatch", "Sealed Senate data cores for the bank at Highbank, on the clock. The Senate pays for speed, not questions.", "cores", "highbank", 1.4, "rush"),
            _merc("bounty", "Senate most-wanted", "The Senate has put a price on a raider captain who hit a government courier. Bring the Concord justice.", 1.5),
            _merc("escort", "Senator's escort", "A senator's shuttle is touring the system. Fly close escort, and look impressive doing it.", 1.3),
        ]),
    "free_port": dict(
        planets=[["Mercato", "temperate"], ["Tradewind", "ocean"], ["Caravel", "gas"]],
        station="Free Port Exchange",
        city=["Port Mercato", "Umbra", "The free port's city: every faction's traders under one charter, and Umbra Works selling quiet hulls with no questions asked."],
        landmark=["vx_lm_bazaar", 2.4],
        contracts=[
            _haul("Open Exchange consignment", "Textiles from the Open Exchange for the Clan war council at Clan Hold, down the one highway into Clan space.", "textiles", "clan_hold", 1.35),
            _haul("No-questions consignment", "A trader on the Open Exchange floor wants a sealed load moved to Crossroads. Nobody opens it, and nobody gets scanned.", "meds", "crossroads", 1.0, "hidden"),
            _merc("escort", "Trader escort", "A trader from the Open Exchange is heading out with a full hold. The charter keeps the peace here, not out there.", 1.25),
        ]),
    "highbank": dict(
        planets=[["Sovereign", "temperate"], ["Coffer", "desert"], ["Tally", "gas"]],
        city=["Bankside", "WarTech", "The bank city below the Vault Ring: counting houses, fleet offices and WarTech's patrol-hull showroom for the Narrows run."],
        landmark=["vx_lm_bastion", 2.4],
        contracts=[
            _haul("Vault transfer", "Bonded data cores from the Vault Ring to the Senate on Concord Prime. Every scratch on the hull comes off the fee.", "cores", "concord_prime", 1.3, "fragile"),
            _haul("Narrows staging run", "Reactor coolant for the toll stations in the Narrows. Raiders watch the highway; the bank pays for the risk.", "coolant", "narrows", 1.2, "ambush"),
            _merc("bounty", "Bank robber at large", "A crew hit a Highbank bank courier and ran for the Narrows. The bank wants them caught.", 1.5),
        ]),
}

def validate_showcase(systems, model_names):
    """Every showcase entry is complete and points at real things (task 5.2 test).
    systems: the atlas system dicts (before showcase is attached)."""
    by = {s["key"]: s for s in systems}
    for k, d in SHOWCASE.items():
        assert k in by, ("showcase for an unknown system", k)
        s = by[k]
        assert set(d) <= {"planets", "station", "city", "landmark", "contracts"}, (k, set(d))
        if "planets" in d:
            assert s["sys"] < 0, (k, "hand-built systems keep their planets")
            assert len(d["planets"]) == s["planets"], (k, "planet count", len(d["planets"]), s["planets"])
            assert all(t in PLANET_TYPES for _, t in d["planets"]), k
            assert d["planets"][0][1] != "gas", (k, "the capital world needs ground")
            assert len({n for n, _ in d["planets"]}) == len(d["planets"]), k
        nm, mk, line = d["city"]
        assert nm and line and mk in MAKERS, (k, mk)
        model, sc = d["landmark"]
        assert model in LANDMARKS and model in model_names and 0.5 <= sc <= 3.0, (k, model)
        assert 2 <= len(d["contracts"]) <= 3, (k, "two or three signature contracts")
        for c in d["contracts"]:
            assert c["kind"] in KINDS and c["title"] and c["text"] and 0.8 <= c["pay"] <= 2.0, (k, c)
            if c["kind"] == "haul":
                assert c["to"] in by and c["to"] != k, (k, c["to"])
                assert c["twist"] in TWISTS, (k, c["twist"])
                exports = s["identity"]["exports"]
                assert c["goods"] in exports or c["twist"] == "hidden", (k, c["goods"], "signature hauls carry the system's exports")
