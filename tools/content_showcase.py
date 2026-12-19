"""System showcases (galaxy redesign tasks 5.2-5.6): what makes each system
recognisable and worth a return trip, built in batches of five.

Imported by content_atlas.py, which puts one SHOWCASE entry on the matching
ATLAS system as `showcase` (systems without one get {}). The game reads it
through galaxy.gd showcase(si). Batch 5.2 is the Concord: Concord Prime,
Central Free Port, Highbank, and a retheme of the four starting systems.
Batch 5.3 is the Rustbanner Clans: Clan Hold, Anvil, Cinder, Ironwake and
Foundry. Batch 5.4 is the Vharr Swarm: Vharr Hive, Keth, Silith, Broodfall
and Vharr Gate (no Swarm ship maker yet: each city hosts the one outsider
maker the Swarm tolerates there). Batch 5.5 is independent and contested
space: Haven, Crossroads, Gallows Rock (the outlaw port), The Narrows and
Abandoned Works. Batch 5.6 is uncharted space past the Eastern Gulf:
Eidolon Rift, Pale Reach and Farwatch, kept small (camps and listening
posts, not cities of millions) by design.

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
    # ---- 5.4 the Vharr Swarm ---------------------------------------------
    "vharr_hive": dict(
        planets=[["Crownmother", "anomalous"], ["Chorus", "toxic"], ["Hollowsong", "crystalline"], ["Thrum", "gas"]],
        station="Crown Spire",
        city=["Thousandvoice", "Umbra", "The Swarm's crown city: resin towers that hum on every band, tunnels lit from inside the walls and one sealed Umbra Works pavilion, the only outsiders the Swarm mind lets land."],
        landmark=["vx_lm_megadish", 3.0],
        contracts=[
            _haul("Crown hive cores", "Grown cores from the Crown Hive for the brood engineers at Keth. The Swarm pays outsiders in cores when its own ships are busy.", "cores", "keth", 1.4),
            _haul("Out of the Hive", "A sealed brood-tissue load, slipped out past the Swarm's own scans to buyers at Gallows Rock. If the mind notices, run.", "meds", "outlaw_port", 1.3, "hidden"),
            _merc("bounty", "Hive raider", "A human crew raided a brood tender in the Crown Hive's shadow. The Swarm marks them, and it pays any outsider who brings them down.", 1.6),
        ]),
    "keth": dict(
        planets=[["Resinhold", "volcanic"], ["Carapace", "metallic"], ["Mandible", "desert"], ["Seep", "gas"]],
        city=["Kethmaw", "WarTech", "A brood city built round the Resin Forges: warm resin streets, grown hull plate cooling on racks and a WarTech buying office that tests Swarm armour against its guns."],
        landmark=["vx_lm_forge", 3.0],
        contracts=[
            _haul("Resin plate run", "Fresh resin plate from the forges for the Swarm's customs fleet at Vharr Gate. The broods want it before the next border scan.", "plating", "vharr_gate", 1.3, "rush"),
            _haul("Graveyard coolant", "Forge coolant across the lane to the scavengers in the Abandoned Works. The Swarm trades with the Graveyard when nobody human is watching.", "coolant", "abandoned_works", 1.3, "ambush"),
            _merc("escort", "Resin barge", "A brood barge heavy with plate is crossing to the Hive. Graveyard scavengers wait for it on the lane; fly with it.", 1.4),
        ]),
    "silith": dict(
        planets=[["Glasswake", "crystalline"], ["Lattice", "anomalous"], ["Shardveil", "frozen"]],
        city=["Prismhollow", "Helix", "A city grown from crystal circuitry among the Glass Gardens: singing towers, relic vaults and a Helix research lab that pays well for every grown chip it can study."],
        landmark=["vx_lm_icetower", 2.8],
        contracts=[
            _haul("Glass Garden circuits", "Grown crystal cores for the Helix lab at Prism Reach, through the Narrows and Concord space. Fragile, and worth more than your ship.", "cores", "aurora", 1.45, "fragile"),
            _merc("bounty", "Garden poachers", "A crew is cutting crystal out of the Glass Gardens and selling it in the Narrows. The brood wants them stopped.", 1.5),
        ]),
    "broodfall": dict(
        planets=[["Nestmoon", "ocean"], ["Cradle", "temperate"], ["Tidecaul", "toxic"]],
        city=["Warmcomb", "Corvane", "Nursery terraces wrapped in resin, warm against the Maelstrom. Corvane keeps a quiet showroom here: its hulls carry brood-grown linings that nobody in the Concord asks about."],
        landmark=["vx_lm_greenhouse", 3.0],
        contracts=[
            _haul("Brood rations", "Brood food for the Swarm's border crews at Vharr Gate. The broods feed their own before anyone else.", "food", "vharr_gate", 1.25),
            _merc("escort", "Nursery tender", "A nursery tender is towing brood pods away from the Maelstrom's edge. Shear throws rocks across its path; keep them and the raiders off it.", 1.45),
            _merc("bounty", "Maelstrom hunter", "Relic hunters coming through the Maelstrom passage shot up a nursery moon. The brood wants their leader.", 1.55),
        ]),
    "vharr_gate": dict(
        planets=[["Maw", "metallic"], ["Tollshell", "gas"]],
        station="Customs Maw",
        city=["Gatecomb", "Atlas", "The only Swarm city outsiders may walk: scan arches at every street, bonded warehouses, a market in grown tech and Atlas Haulage's depot of freighters licensed for the border."],
        landmark=["vx_lm_bastion", 3.0],
        contracts=[
            _haul("Swarm tech for the Free Port", "Bonded Swarm cores for the Central Free Port's tech traders. Customs seals every crate; break a seal and the deal is off.", "cores", "free_port", 1.35, "fragile"),
            _haul("Brood silk", "Swarm-spun textiles for the merchants at Crossroads. Raiders in the Narrows know what silk fetches.", "textiles", "crossroads", 1.3, "ambush"),
            _merc("escort", "Border convoy", "A licensed freighter convoy is leaving the Maw for the Narrows highway. Raiders hit convoys at the border; fly wing.", 1.4),
        ]),
    # ---- 5.5 independent and contested space ----------------------------
    "haven": dict(
        planets=[["Steadfast", "metallic"], ["Pithead", "desert"], ["Coldlamp", "frozen"], ["Tailings", "volcanic"]],
        city=["Shaftside", "Optimus", "A free miners' town on the lip of Haven Shaft: headframes, bunkhouses, a council hall built from old ore skips and an Optimus used-hull yard where colonists buy their first real ship."],
        landmark=["vx_lm_rockhold", 2.8],
        contracts=[
            _haul("Shaft water", "Water pumped up from the bottom of Haven Shaft for the lane stations at Crossroads. The colony council sells it cheap to keep the lanes friendly.", "water", "crossroads", 1.25),
            _haul("Beacon plating", "Fresh plate for the toll beacons in the Narrows. Whoever holds the line this week wants it yesterday.", "plating", "narrows", 1.35, "rush"),
            _merc("bounty", "Claim jumpers", "A crew is stripping Haven's registered claims at night and selling the ore at Gallows Rock. The colony council pays to see them gone.", 1.4),
        ]),
    "crossroads": dict(
        planets=[["Waymark", "temperate"], ["Lamplight", "ocean"], ["Signal", "gas"]],
        station="Four Lanes Exchange",
        city=["Lanesend", "Helix", "A bright junction city where every lane's crews come down to eat: night markets, courier lofts, warden posts on every corner and a Helix showroom of fast couriers."],
        landmark=["vx_lm_logihub", 3.0],
        contracts=[
            _haul("Lane market silks", "Bolts of cloth from the Crossroads night markets for the traders at the Central Free Port, up the Narrows highway. Raiders wait just off the lanes.", "textiles", "free_port", 1.3, "ambush"),
            _haul("Rations for the Line", "Hot rations for the crews that man the Toll Line in the Narrows. They pay double when the shift changes on time.", "food", "narrows", 1.3, "rush"),
            _merc("escort", "Off the lanes", "A merchant wants to cut across open space to save a day. The wardens won't cover them a few km off the lanes; you will.", 1.4),
        ]),
    "outlaw_port": dict(
        planets=[["Gibbet", "rogue"], ["Scaffold", "toxic"], ["Cutpurse", "volcanic"]],
        city=["Lowtown", "Umbra", "Gallows Rock's ground city, under a black sky: stacked bars and chop shops, syndicate courts that hang cheats, and an Umbra Works den that sells stealth hulls with no questions asked."],
        landmark=["vx_lm_bazaar", 2.6],
        contracts=[
            _haul("Back-door clinic", "Unlicensed medicine for the clinics at Haven, where the colony council looks the other way. Don't let a scan see it.", "meds", "haven", 1.35, "hidden"),
            _haul("Syndicate silk", "Fine textiles from the syndicate's own looms for the Crossroads markets. Rival crews know the route.", "textiles", "crossroads", 1.3, "ambush"),
            _merc("bounty", "Syndicate debt", "A pilot ran out on a syndicate debt. Gallows Rock is strict by its own rules, and the syndicate pays any gun that brings them back.", 1.5),
        ]),
    "narrows": dict(
        planets=[["Tollgate", "metallic"], ["Squeeze", "gas"]],
        station="Toll Line Station",
        city=["Tollmarket", "WarTech", "A fortified waystation town under the toll beacons: barracks, bonded warehouses, a market that changes flags with the Line's holder and a WarTech yard that arms whoever holds it."],
        landmark=["vx_lm_megadish", 2.6],
        contracts=[
            _haul("Toll Line coolant", "Coolant for Highbank's staging yards, the last Concord stop before the Line. Every hour in the Narrows costs a toll.", "coolant", "highbank", 1.3, "rush"),
            _merc("escort", "Running the Line", "A freighter wants through the Narrows without paying the toll. The Line's holder will send ships; stay with it to the gate.", 1.5),
            _merc("bounty", "Toll pirate", "A crew posing as Line guards is stopping ships and taking 'tolls'. The real holder wants the impostor's head.", 1.45),
        ]),
    "abandoned_works": dict(
        planets=[["Lastshift", "metallic"], ["Payday", "desert"], ["Severance", "frozen"], ["Ledger", "gas"]],
        station="Receivers' Dock",
        city=["Lights-On", "Atlas", "The company town that never got the order to close: squatter crews in empty offices, lights still on in the plazas and an Atlas salvage depot that refits wrecks into working freighters."],
        landmark=["vx_lm_elevator", 3.0],
        contracts=[
            _haul("Company cores", "Data cores pulled from the Dead Works for the auditors at Highbank, who still want to know where the money went. Handle with care.", "cores", "highbank", 1.4, "fragile"),
            _haul("Graveyard plate", "Salvaged hull plate across the Graveyard to the Swarm brood at Keth. Nobody human asks where it goes.", "plating", "keth", 1.35, "ambush"),
            _merc("bounty", "Scavenger king", "A scavenger boss has claimed the Dead Works and shoots anyone who lands. Every other crew in the Graveyard chipped in for the bounty.", 1.5),
        ]),
    # ---- 5.6 uncharted space -------------------------------------------
    "eidolon": dict(
        station="Rift Watch",
        city=["Last Light", "Umbra", "The last city before the fold: a relic order's cloisters cut into Terminus, instrument towers that never agree, a Vharr brood camp across the square and an Umbra Works den selling stealth hulls under a violet sky."],
        landmark=["vx_lm_statue", 2.6],
        contracts=[
            _haul("Fold cores", "Data cores read off the Fold for the Senate's relic office at Concord Prime. The readings shift if the cores get knocked, so fly gently.", "cores", "concord_prime", 1.45, "fragile"),
            _haul("Rift coolant", "Exotic coolant drawn from the Rift for the brood at Broodfall, across the shear. The Swarm pays in standing as much as credits.", "coolant", "broodfall", 1.4),
            _merc("escort", "Relic survey", "A relic order survey ship is going deeper into the fold, where instruments lie and things answer back. Keep it in sight.", 1.5),
        ]),
    "pale_reach": dict(
        planets=[["Hollowlight", "crystalline"], ["Whitewake", "frozen"], ["Driftbone", "rogue"]],
        station="Arch Camp",
        city=["Archfoot", "Helix", "A prefab camp of two thousand souls at the foot of the Pale Arch: relic diggers' huts, a shared mess, one bar and a Helix research hangar that tunes fast scouts for the Gulf."],
        landmark=["vx_lm_habring", 2.8],
        contracts=[
            _haul("Arch water", "Meltwater from Whitewake's ice for the relic order at Eidolon Rift, one long jump across the Gulf. Nobody out here can send a tug.", "water", "eidolon", 1.4, "rush"),
            _haul("Starlight cores", "Cores that recorded the Arch catching starlight, for the dish crews at Farwatch. Fragile and, to the right buyer, priceless.", "cores", "farwatch", 1.4, "fragile"),
            _merc("bounty", "Relic thieves", "A crew is cutting pieces off the Pale Arch to sell at Gallows Rock. The camp has no police, so it pays whoever stops them.", 1.5),
        ]),
    "farwatch": dict(
        planets=[["Vigil", "frozen"], ["Murmur", "gas"]],
        station="Listening Post",
        city=["Earshot", "Atlas", "A warden town dug into Vigil's ice under the Farwatch Dish: antenna farms, heated tunnels, a mess hall that never closes and an Atlas yard that fits long-range tanks for the Gulf."],
        landmark=["vx_lm_megadish", 3.0],
        contracts=[
            _haul("Dish recordings", "Cores full of what the Farwatch Dish heard in the dark, for the brokers at Gallows Rock. The wardens would rather not know who buys them.", "cores", "outlaw_port", 1.45, "hidden"),
            _haul("Dish coolant", "Spent dish coolant, still cold, for the miners at Haven. A long run back from the edge of the Gulf.", "coolant", "haven", 1.35),
            _merc("escort", "Out past the Dish", "A warden crew is flying out to fix a relay buoy past the edge of the map. Something has been hitting the buoys.", 1.5),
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
