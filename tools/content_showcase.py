"""System showcases (galaxy redesign tasks 5.2-5.6): what makes each system
recognisable and worth a return trip, built in batches of five.

Imported by content_atlas.py, which puts one SHOWCASE entry on the matching
ATLAS system as `showcase` (systems without one get {}). The game reads it
through galaxy.gd showcase(si). Batch 5.2 is the Concord: Concord Prime,
Central Free Port, Highbank, and a retheme of the four starting systems.
Batch 5.3 is the Rustbanner Clans: Clan Hold, Anvil, Cinder, Ironwake and
Foundry.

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
    # ---- 5.3 the Rustbanner Clans ---------------------------------------
    "clan_hold": dict(
        planets=[["Warhall", "metallic"], ["Oathstone", "desert"], ["Redmarch", "volcanic"], ["Kinfire", "gas"]],
        city=["Bannerhold", "WarTech", "The Clans' fortress city: muster yards, the war council's longhall under the banners, mess halls that never close and WarTech's frontline showroom."],
        landmark=["vx_lm_bastion", 2.8],
        contracts=[
            _haul("Mess hall rations", "Field rations from the Bannerhold mess halls for the mining crews out in the Ironwake belts. The war council feeds every clan, near or far.", "food", "ironwake", 1.25),
            _merc("bounty", "Oathbreaker's bounty", "The war council has named a clan captain oathbreaker for selling patrol routes to raiders. Their banner comes off the Wall when they are caught.", 1.5),
            _merc("escort", "Banner procession", "A clan is flying its new banner to the Wall, and rival crews would love to shoot it down on the way. Fly in the procession.", 1.35),
        ]),
    "anvil": dict(
        planets=[["Smeltmoor", "volcanic"], ["Slagheap", "metallic"], ["Tongs", "desert"], ["Bellows", "toxic"], ["Quench", "gas"]],
        city=["Smeltgate", "Atlas", "An ore-yard city in the Great Smelter's glow: slag terraces, conveyor streets and Atlas Haulage's showroom of ore trucks and bulk freighters."],
        landmark=["vx_lm_forge", 2.8],
        contracts=[
            _haul("Back-door parts run", "Smelter parts for the Clan settlers at the Ember Cut, through the back door into Concord space. Raiders know the lane, and they wait for laden haulers.", "parts", "ember", 1.3, "ambush"),
            _merc("escort", "Ore-yard convoy", "A string of ore barges is leaving the Anvil yards for the Great Smelter. Slow, heavy and easy prey; keep the raiders off them.", 1.3),
        ]),
    "cinder": dict(
        planets=[["Slagfall", "volcanic"], ["Emberlode", "volcanic"], ["Clinker", "metallic"], ["Soot", "toxic"], ["Flux", "gas"]],
        city=["Ashport", "Optimus", "A refinery city on the edge of the Burning Fields: cooling towers, runoff canals that glow at night and Optimus's showroom for crews who mine the Crucible."],
        landmark=["vx_lm_solarfarm", 2.4],
        contracts=[
            _haul("Quench-tank coolant", "Refined coolant for the Foundry slipways, where a warship's welds crack if they cool too slowly. The shipwrights want it now.", "coolant", "foundry", 1.3, "rush"),
            _haul("Clan plating for the Concord", "Cinder plating sold across the border to Highbank. The Concord buys Clan steel when it thinks nobody is watching.", "plating", "highbank", 1.25),
            _merc("bounty", "Runoff raiders", "A raider crew hides in the heat haze over the Burning Fields and picks off refinery barges. The foundry bosses want them gone.", 1.4),
        ]),
    "ironwake": dict(
        planets=[["Grindstone", "metallic"], ["Shale", "desert"], ["Wakefall", "rogue"], ["Coldwake", "frozen"]],
        city=["Grindhollow", "Umbra", "A mining town dug into Grindstone's crust: crew bunkhouses, ore scales and an Umbra Works dealer selling small, quiet hulls that slip through the belts."],
        landmark=["vx_lm_rockhold", 2.6],
        contracts=[
            _haul("Belt ice for the Smelter", "Ice cut from the Grinding Belts for the Great Smelter's quench tanks at Anvil. Mind the rocks on the way out.", "water", "anvil", 1.25),
            _haul("Out of the belts", "A crew hiding deep in the belts wants a sealed load slipped out to Haven through the Crucible. Nobody asks what it is.", "meds", "haven", 1.1, "hidden"),
            _merc("escort", "Big hull through the Grind", "A capital miner has to cross the Grinding Belts, and it can't dodge. Clear the rocks and the raiders from its path.", 1.35),
        ]),
    "foundry": dict(
        planets=[["Keelhaven", "metallic"], ["Rivet", "desert"], ["Weld", "volcanic"], ["Hullmark", "frozen"], ["Gantry", "gas"]],
        city=["Keelyard", "Optimus", "The shipwrights' city under the Slipways: dry docks, rivet halls and Optimus Heavy Industries' yard showroom of capital hulls."],
        landmark=["vx_lm_logihub", 2.6],
        contracts=[
            _haul("Fire-control cores", "Fire-control cores for the war council's newest warship at Clan Hold. It sails when the cores arrive, so don't be late.", "cores", "clan_hold", 1.35, "rush"),
            _merc("escort", "Shakedown cruise", "A fresh-welded Clan warship is flying its shakedown cruise, and raiders want to test it first. Fly wing.", 1.4),
            _merc("bounty", "Slipway saboteur", "Someone cut the welds on a hull in the Slipways and ran. The shipwrights have put a price on them.", 1.45),
        ]),
}

def validate_showcase(systems, model_names, taken=()):
    """Every showcase entry is complete and points at real things (task 5.2 test).
    systems: the atlas system dicts (before showcase is attached); taken: the
    home systems' planet names, lower case (site keys are built from world
    names, so every world name must be unique)."""
    by = {s["key"]: s for s in systems}
    worlds = [n.lower() for d in SHOWCASE.values() for n, _ in d.get("planets", [])]
    assert len(set(worlds)) == len(worlds), "showcase world names repeat"
    clash = set(worlds) & set(taken)
    assert not clash, ("showcase worlds share a name with a home world", clash)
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
