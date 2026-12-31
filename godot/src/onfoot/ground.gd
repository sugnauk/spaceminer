extends RefCounted
## On-foot contracts (v0.23). Taken at an exchange: the Contract Hub has the
## legal work, the Back Room the illegal jobs from hidden sources. A contract
## puts a derelict or guarded station somewhere in this system; fly to it and
## you board automatically, then fight through it on foot
## (src/stations/derelict.gd) for the objective and whatever loot you find.
##
## Legal: clear a bandit-held derelict, rescue stranded crew, collect a
## bounty. Illegal: raid a guarded corporate facility for a data core or its
## vault. Illegal jobs pay about twice as much and put a crimestat on you
## when you take the prize; dying on foot with any crimestat sends you to
## prison instead of the med bay.
##
## Store "ground": {offers: {legal, illegal}, made: {legal, illegal}, active,
## done, done_illegal, deaths, sites_cleared}.

const SITE_MODEL := "vx_station"
const WRECK_MODEL := "vx_wreck_large"
const BOARD_R := 150.0           # fly this close to board
const REARM_R := 420.0           # leave this far before you board again
const OFFER_LIFE := 900.0        # offers refresh this often (s)

## Who holds each kind of site: name, enemy model set and how they fight.
const FOES := {
	"bandit": {"name": "Bandits", "model": "vx_chr_bandit", "hp": 40.0, "dmg": 7.0, "rate": 1.6, "speed": 62.0, "range": 300.0},
	"rust": {"name": "Clan outcasts", "model": "vx_chr_rust", "hp": 70.0, "dmg": 10.0, "rate": 1.0, "speed": 48.0, "range": 240.0},
	"husk": {"name": "Alien husks", "model": "vx_chr_husk", "hp": 55.0, "dmg": 14.0, "rate": 0.0, "speed": 86.0, "range": 26.0},
	"guard": {"name": "Corp security", "model": "vx_chr_guard", "hp": 60.0, "dmg": 9.0, "rate": 1.7, "speed": 58.0, "range": 360.0},
	"wrecker": {"name": "Wreckers", "model": "vx_chr_wrecker", "hp": 58.0, "dmg": 8.0, "rate": 1.3, "speed": 60.0, "range": 280.0},      # foe_wreckers.gd
	"machine": {"name": "Old security machines", "model": "vx_chr_machine", "hp": 55.0, "dmg": 10.0, "rate": 0.0, "speed": 60.0, "range": 300.0},      # foe_robots.gd
}
## Contract types: what you must do and who's in the way.
const TYPES := {
	"clear": {"name": "Clear the derelict", "desc": "%s have taken over an abandoned station. Clear them all out.", "legal": true, "foes": ["bandit", "rust", "husk", "machine"], "pay": 1.0},
	"rescue": {"name": "Rescue the crew", "desc": "A crew is trapped in a derelict held by %s. Reach them and get out.", "legal": true, "foes": ["bandit", "rust", "husk", "machine"], "pay": 1.15},
	"bounty": {"name": "Bounty", "desc": "A wanted leader is hiding in an asteroid cave hideout with %s. Take them down.", "legal": true, "foes": ["bandit", "rust"], "pay": 1.3},
	"core": {"name": "Steal a data core", "desc": "Hidden sources want a data core from a facility guarded by %s. Grab it and get out.", "legal": false, "foes": ["guard"], "pay": 2.1},
	"rob": {"name": "Rob the store", "desc": "%s keep their goods here. Have your loader robots carry them out.", "legal": false, "foes": ["guard"], "pay": 0.9},      # blackmarket.gd
	"store": {"name": "Rob the station", "desc": "%s watch the storage deck. Get in, open the loading lock, and be gone before the patrols.", "legal": false, "foes": ["guard"], "pay": 1.0},      # station_raid.gd
	"vault": {"name": "Crack the vault", "desc": "A guarded facility's vault holds relic gear. %s stand in the way. Rare loot, big crimestat.", "legal": false, "foes": ["guard"], "pay": 2.4},
	# v0.47 mission types
	"raid": {"name": "Bunker raid", "desc": "%s run a fortified bunker. Plant charges on its three relay cores and get out.", "legal": true, "foes": ["rust", "bandit", "machine"], "pay": 1.35},
	"defend": {"name": "Defend the outpost", "desc": "%s are about to hit a mining outpost. Hold it through every wave.", "legal": true, "foes": ["bandit", "rust", "husk"], "pay": 1.25},
	"hostage": {"name": "Hostage rescue", "desc": "%s are holding hostages in a cave hideout dug into an asteroid. Cut every one loose and walk them out alive.", "legal": true, "foes": ["bandit", "rust"], "pay": 1.4},
	"escort": {"name": "Escort the engineer", "desc": "An engineer has to fix a relay deep in a station held by %s, then get back out. Keep them alive.", "legal": true, "foes": ["bandit", "rust", "husk", "machine"], "pay": 1.3},
	"strike": {"name": "Strike and board", "desc": "%s guard their bunker with a picket of ships. Break the picket in space, then board and plant the charges.", "legal": true, "foes": ["rust", "bandit"], "pay": 1.6},
	# field engineering: a safe on-foot laser mirror chamber (stations/site_beam.gd)
	"beam": {"name": "Realign the relay", "desc": "A relay station's beam deck is out of true. Walk the chamber, set its mirrors and cubes, and bring the beam home. No one's shooting.", "legal": true, "foes": ["bandit"], "pay": 1.1},
	"assassin": {"name": "Assassination", "desc": "Hidden sources want a corporate fixer dead. %s protect them. If the fixer reaches the escape pod, the job's off.", "legal": false, "foes": ["guard"], "pay": 2.3},
}
## v0.47 strike and board: the picket in space before you can board.
const PICKET := ["fighter", "gunship", "corvette", "destroyer"]
const PICKET_R := 1600.0         # the picket wakes when you come this close
const FIXERS := ["Anselm Drury", "Celia Marsh-Ko", "Dorian Pike", "Halvard Crane", "Mina Okonkwo-Reyes"]
## v0.48: contracts run on the shared five-tier scale (tiers.gd): tier 1
## Easy to 5 Elite, stored 1-5 in m.tier. Tier t pays payscale rank
## PAY_TIER[t] x MINUTES[t] (times the job type's pay) and needs the ships
## for it (RANK_NEED, the progression rank from payscale.gd). Elite also
## needs ELITE_NEED Veteran (tier 4) jobs finished. What a tier means in the
## fight itself is derelict.gd's and surface.gd's tier table.
const Tiers := preload("res://src/careers/tiers.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const Survey := preload("res://src/planets/survey.gd")
const Weather := preload("res://src/planets/weather.gd")
const PAY_TIER := [0, 0, 1, 2, 3, 4]
const MINUTES := [0.0, 6.0, 8.0, 10.0, 13.0, 18.0]
const MAX_PAY := 400000.0       # top of the late-game band (issue #91)
const RANK_NEED := [0, 0, 1, 2, 3, 3]
const MAX_TIER := 5
const ELITE_NEED := 3
## v0.29 surface contracts (issue #110): jobs at planet landing sites
## (src/planets/sites.gd). Same pay as the on-foot tiers plus SURFACE_MINUTES
## for the landing, take-off and walk (proposal 10: no surface premium). One
## of the Contract Hub's legal offers is a surface job whenever the system
## has a site that holds trouble. You finish it by landing there
## (src/planets/surface.gd), doing the job and taking off again.
const SURFACE_MINUTES := 2.0
const SURFACE_TYPES := {
	"clear": {"name": "Clear the camp", "desc": "%s have dug in at %s on %s. Land and clear them out.", "kinds": ["camp", "ore", "cave", "bunker"], "pay": 1.0},
	"bounty": {"name": "Ground bounty", "desc": "%s is holed up with %s at %s on %s. Land and take them down.", "kinds": ["camp", "bunker"], "pay": 1.3},
	"rescue": {"name": "Crash rescue", "desc": "Survivors are trapped at %s on %s, with %s closing in. Walk them back to your ship.", "kinds": ["crash"], "pay": 1.15},
	"salvage": {"name": "Salvage the crash", "desc": "The owners want the black box and two parts cut from the wreck at %s on %s. %s are picking it over.", "kinds": ["crash"], "pay": 1.1},
	# the animals of the place (src/planets/hunting.gd); the terms are in m.hunt
	# record its plants and animals (src/planets/survey.gd); the terms are in m.survey
	"survey": {"name": "Field survey", "desc": "Settlers want to know what lives at %s on %s before they send families. Land, record its plants and animals, and try not to scare them off.", "kinds": ["camp", "crash", "ore", "cave"], "pay": 0.85},
	"hunt": {"name": "Hunt", "desc": "", "kinds": ["camp", "crash", "ore", "cave"], "pay": 1.0},
	# in a capital city's streets, among its crowds (src/planets/street_jobs.gd); street_offer() makes them
	"tail": {"name": "Tail the mark", "desc": "Somebody in %s is passing secrets to %s. Pick them out of the market crowd, follow them without being seen, and record who they meet.", "kinds": [], "pay": 1.2},
	"chase": {"name": "Run them down", "desc": "A courier in %s is carrying stolen goods for %s, and they run at the sight of trouble. Catch them before they're out of town. Alive and unhurt pays best.", "kinds": [], "pay": 1.0},
	"witness": {"name": "Walk the witness", "desc": "Someone in the housing at %s will testify against %s. Walk them to the mag-train. People have been hired to stop them, and they look like anyone else.", "kinds": [], "pay": 1.35},
	# over it and at the top of it (src/planets/rooftops.gd, after_hours.gd): a lift in a side street goes up
	"rooftop": {"name": "Rooftops", "desc": "%s", "kinds": [], "pay": 1.4},
	"afterhours": {"name": "After hours", "desc": "%s", "kinds": [], "pay": 2.2},
	# a fight over a place (src/planets/field_jobs.gd); field_offer() makes them
	"settle": {"name": "Hold the settlement", "desc": "%s", "kinds": [], "pay": 1.5},
	"convoy": {"name": "Hit the convoy", "desc": "%s", "kinds": [], "pay": 1.35},
	"ride": {"name": "Ride with the convoy", "desc": "%s", "kinds": [], "pay": 1.4},
	"assault": {"name": "Break the base", "desc": "%s", "kinds": [], "pay": 1.6},
	"fallen": {"name": "The fallen ship", "desc": "%s", "kinds": [], "pay": 1.5},
}
## Those five: how often a board has one where there is open ground to land
## on, who is behind them, and what the card says ({village or gorge, world,
## who}). A company's convoy is a crime and pays for it.
const FIELD_ODDS := 0.5
const CORP_ODDS := 0.4
const CORP_PAY := 2.2
const FIELD_FOES := {"settle": ["husk", "bandit", "husk", "rust", "wrecker"], "convoy": ["bandit", "wrecker"], "ride": ["wrecker", "bandit", "rust", "husk"],
	"assault": ["bandit", "rust", "wrecker"], "fallen": ["bandit", "wrecker"]}
const FIELD_WHO := {"wrecker": "the Wreckers", "husk": "Vharr", "bandit": "pirates", "rust": "Clan outcasts", "guard": "a company"}
const EVAC_ODDS := 0.3
const BASE_NIGHT := 0.6          # share of base assaults that go in after dark
const BASE_DAWN := 0.5           # ... of the others, at first light
const SHIP_DAWN := 0.35
const BASE_STORM := 0.25         # ... of all of them, in a storm where the world has any
const VILLAGES := ["Larkwell", "Tilly's Rest", "Fennel Cross", "Three Kettles", "Candlemere", "Low Harbour", "Osk's Landing", "Second Orchard"]
const GORGES := ["Rattle Cut", "Saddler's Gorge", "The Narrow Mile", "Fiddler's Pass", "Copperback Cut", "Whistling Gap"]
const BASES := ["Fort Harrow", "Bastion Nine", "Blackgate", "The Anvil", "Coldiron Keep", "Fort Sallow", "Highwatch", "Redoubt Sixteen"]
const HULKS := ["The Meridian", "Old Constance", "The Winter Crown", "Long Reprieve", "The Halberdier", "Second Sunrise", "The Marrowfield"]
## What else a base or a wreck job can be about (m.sv), and what the card says.
const BIG_VARS := {
	"assault": {
		"charges": "%s, a walled base on %s, is where %s run half the system from. Get in by the gate, up the cliff or through the old mine, shut down two of its three posts and deal with their commander. Then leave three charges behind you. A Burro mech goes down with you.",
		"plans": "%s, a walled base on %s, belongs to %s, and what they mean to do next is on a desk in it. Get in by the gate, up the cliff or through the old mine, shut down two of its three posts, deal with their commander and bring the plans out. A Burro mech goes down with you.",
		"prisoners": "%s, a walled base on %s, is where %s keep the people they have taken. Get in by the gate, up the cliff or through the old mine, shut down two of its three posts, deal with their commander and bring the prisoners home. A Burro mech goes down with you."},
	"fallen": {
		"recorder": "%s came down on %s in two halves, with nobody at the helm. %s and a crew of Clan salvagers are already fighting over it. Bring back its flight recorder: it's in the back half, where there's no power. A Burro mech goes down with you.",
		"survivors": "%s came down on %s in two halves, and somebody in the back half is still knocking on the hull. %s and a crew of Clan salvagers are too busy fighting over the wreck to listen. Bring the survivors out. A Burro mech goes down with you.",
		"reactor": "%s came down on %s in two halves, and its reactor is leaking. %s and a crew of Clan salvagers are fighting over the wreck and haven't noticed. Shut it down by hand, a few breaths at a time. A Burro mech goes down with you.",
		"salvage": "%s came down on %s in two halves, and it's worth a fortune in parts. %s and a crew of Clan salvagers got there first. Cut five good pieces free before they have taken them all. A Burro mech goes down with you."}}
const FIELD_DESC := {
	"settle": "%s, a walled village on %s, has word that %s are on the way. Land, set out its three turrets, its barricades and its floodlight, and hold until they give up. You are paid by how many settlers live.",
	"evac": "%s on %s has already fallen to %s. Nine people got out as far as the landing pad. Hold it while three shuttles come for them. You are paid by how many get away.",
	"convoy": "Three crawlers are coming through %s on %s, loaded with what %s took from the settlements. Stop the first one from the ridge, at the narrows or at the ford, then take the cargo, free the prisoners, or burn the lot.",
	"corp": "Three company crawlers cross %s on %s with cargo and contract labour locked in the back. Stop them from the ridge, at the narrows or at the ford, take what you can and be gone. %s will call it robbery, and they will be right.",
	"ride": "Three crawlers have to get through %s on %s, and %s know they are coming. Ride with them, clear the road and get as many through as you can.",
}
## Street jobs: how often the legal board has one where there is a capital,
## who is behind them, and what can be different about one (m.sv; the card
## doesn't say).
const STREET_ODDS := 0.5
const STREET_FOES := {"bandit": "a pirate crew", "rust": "a gang of Clan outcasts", "guard": "a corporation"}
const STREET_VARS := {"tail": ["ambush", "split", "rival"], "chase": ["ship", "friends", "drop"], "witness": []}
## The two high jobs always have one of these, and the card says which.
const HIGH_VARS := {
	"rooftop": {
		"gang": "The roofs over %s belong to %s, and the people under them pay for it. Take the lift up, put their leader down and break the rest.",
		"bounty": "There's a price on the one who runs the roofs over %s for %s. They keep a ship up there. Get to them before they get to it.",
		"jammers": "Four masts on the roofs over %s are jamming the whole district for %s. Take the lift up and cut them down, in any order you like."},
	"afterhours": {
		"home": "The owner of the top floor in %s is off-world tonight. What's in their safe is wanted elsewhere. Three ways in, private guards and cameras. If the alarm goes, the city police are there in a minute and a half.",
		"works": "A shipmaker's design office at the top of a tower in %s keeps next year's plans on one table. Go in at night by any of three ways and bring them out. If the alarm goes, the city police are there in a minute and a half."}}
const HIGH_FOES := {"rooftop": ["bandit", "rust"], "afterhours": ["guard"]}
const AFTER_ODDS := 0.4          # how often the Back Room has an after-hours job where there is a capital
const STREET_VAR_ODDS := 0.55
## Two big sites in space, boarded from your ship (stage 6): a prison ship
## (src/stations/prison_ship.gd) and a refinery over molten ore
## (refinery.gd). deep_offer() makes them; m.sv says what for. {place, who}.
const DEEP_ODDS := 0.4           # how often a board of either kind has one
const DEEP_TYPES := {
	"hulk": {"name": "Prison ship", "model": "vx_ph_ship", "model2": "vx_ph_wheel", "scale": 1.15, "pay": 1.6, "crime": 2.3, "scene": "hulk", "legal": ["riot", "trapped", "bounty"], "illegal": ["breakout"],
		"sites": ["ISV Penance", "The Long Sentence", "ISV Contrition", "Harrow Gaol", "The Quiet Term", "ISV Forbearance"],
		"foes": {"riot": ["bandit"], "trapped": ["bandit"], "bounty": ["guard"], "breakout": ["guard"]},
		"desc": {
			"riot": "The prisoners aboard %s have the ship. Cut your way in through the engine room, put their leader down on the bridge, and shut or clear every wing.",
			"trapped": "There's a riot aboard %s and three of the crew are locked in cells somewhere in the wings. Cut your way in, get them out and walk them back.",
			"bounty": "{who} is wanted in four systems and is hiding in plain sight: in a cell aboard %s, with the guards paid to say nothing. Cut your way in and look in the cells. The guards won't let you.",
			"breakout": "{who} is locked up aboard %s and somebody wants them out. Cut your way in, open one cell and walk them back. If the alarm goes, three gates drop between you and your ship."}},
	"refinery": {"name": "Refinery", "model": "vx_rn_works", "model2": "vx_rn_falls", "scale": 1.3, "pay": 1.55, "crime": 2.2, "scene": "refinery", "legal": ["meltdown", "raiders", "engineers"], "illegal": ["sabotage"],
		"sites": ["Cinder Works", "Old Kettle", "Number Nine Melt", "Brightpour", "The Ladle", "Slagmouth"],
		"foes": {"meltdown": ["machine", "bandit"], "raiders": ["bandit", "wrecker", "rust"], "engineers": ["machine", "wrecker"], "sabotage": ["guard"]},
		"desc": {
			"meltdown": "The melt at %s is running away. Get aboard and open its four cooling valves before the pots go. %s are in the way.",
			"raiders": "%s has been taken by %s. Get aboard, fight your way over the melt and put their leader down. Mind the red tanks, and the crucible: it still pours.",
			"engineers": "Four engineers are cut off at %s, on the islands over the melt, with %s between them and the landing arm. Cool the channels, get them out.",
			"sabotage": "A rival wants %s cold for a month. Get past its guards, wreck the three pumps and the control room, and get off before the melt sets."}},
	"nest": {"name": "Vharr nest", "model": "vx_vn_nest", "model2": "vx_vn_shell", "scale": 1.3, "pay": 1.65, "crime": 3.0, "scene": "nest", "legal": ["heart", "crew", "map"], "illegal": ["egg"],
		"sites": ["The Quiet Burrow", "Marrowhome", "The Red Hollow", "Old Softwall", "The Listening Dark", "Thornbed"],
		"foes": {"heart": ["husk"], "crew": ["husk"], "map": ["husk"], "egg": ["husk"]},
		"desc": {
			"heart": "%s has grown over an old wreck, and it is still growing. Cut your way in, stop its heart and get out before the lights die. Its doors open on the heartbeat, and noise hatches the eggs.",
			"crew": "A salvage crew cut into %s and three of them never came out. They are alive, sealed in resin. Find them, cut them free and walk them back. Go quietly: the eggs can hear.",
			"map": "Nobody has mapped %s and come back. Set a sensor in five of its chambers. It pays in full if the nest sleeps through it, and a good deal less if you wake it.",
			"egg": "A collector will pay a fortune for a royal egg out of %s, and they'll hang you both if it gets out. Lift one and carry it to your ship. It hatches if it hears much shooting."}},
}
const DEEP_WHO := {"machine": "its own security robots", "bandit": "pirates", "wrecker": "the Wreckers", "rust": "Clan outcasts", "guard": "company guards", "husk": "the Vharr"}
const FUGITIVES := ["Tobias Crane", "Mother Vell", "Silas Okoro", "Wren Dacosta", "The Accountant", "Finch Morrow"]
## Share of surface jobs at each kind of site that go in at night.
const NIGHT_ODDS := {"bunker": 1.0, "camp": 0.5, "ore": 0.5, "cave": 0.4, "crash": 0.4}
const WRECKERS := 0.4            # share of bandit jobs that turn out to be theirs
const SITE_NAMES := ["Hollow Spoke", "Old Tether", "Saint Ash Relay", "Kilnworks 9", "Drift Chapel", "Mire Depot", "Coldlight Annex",
	"Quarry Tower", "Pale Lantern", "Ferrous Rest", "Sable Yard", "Gantry Seven"]

var g
var store_key := "ground"
var rng := RandomNumberGenerator.new()
var armed := true                # false right after leaving a site, until you fly off

func _init(game):
	g = game
	rng.randomize()

## The derelict scene mode (registered on first use: scenes is made later).
func ensure_mode():
	var sc = g.get("scenes")
	if sc != null and not sc.modes.has("derelict"):
		var seq := "airlock" if sc.sequences.has("airlock") else "fade"
		sc.register_mode("derelict", {"scene": "res://src/stations/derelict.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("warbase", {"scene": "res://src/stations/warbase_raid.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("pit", {"scene": "res://src/stations/pit_fight.gd", "sequence": "fade", "exit_sequence": "fade", "keep_sim": true})
		sc.register_mode("heart", {"scene": "res://src/stations/heart_raid.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("vault", {"scene": "res://src/stations/vault_raid.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("supper", {"scene": "res://src/stations/supper.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("dock", {"scene": "res://src/stations/dock_raid.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("roofs", {"scene": "res://src/planets/rooftops.gd", "sequence": "fade", "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("hulk", {"scene": "res://src/stations/prison_ship.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("refinery", {"scene": "res://src/stations/refinery.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("nest", {"scene": "res://src/stations/vharr_nest.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("store", {"scene": "res://src/stations/store_deck.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("afterhours", {"scene": "res://src/planets/after_hours.gd", "sequence": "fade", "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("range", {"scene": "res://src/stations/training_range.gd", "sequence": "fade", "exit_sequence": "fade", "keep_sim": true})
		sc.register_mode("loaddock", {"scene": "res://src/stations/loading_dock.gd", "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		for k in ["drugvault", "burnroom", "druglab"]:
			sc.register_mode(k, {"scene": "res://src/stations/%s.gd" % {"drugvault": "drug_vault", "burnroom": "burn_room", "druglab": "drug_lab"}[k], "sequence": seq, "exit_sequence": seq, "keep_sim": true})
		sc.register_mode("casinovault", {"scene": "res://src/stations/casino_vault.gd", "sequence": "fade", "exit_sequence": "fade", "keep_sim": true})

func store_default() -> Dictionary:
	return {"offers": {"legal": [], "illegal": []}, "made": {"legal": -99999.0, "illegal": -99999.0}, "made_si": {"legal": -1, "illegal": -1},
		"active": {}, "done": 0, "done_illegal": 0, "deaths": 0, "seq": 0, "veteran": 0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	if not g.S.has(store_key):
		g.S[store_key] = store_default()
	return g.S[store_key]

func active() -> Dictionary:
	return st().active

## Why there are no Black Market Contracts for you yet ("" when there are).
func hidden_lock() -> String:
	var why: String = g.bmarket.why()
	return why if why != "" else g.dilemmas.dark_text()

func system_here() -> int:
	return g.db.system_of(int(g.S.current))

## Worlds in this system a site can be at.
func worlds_here() -> Array:
	var out: Array = []
	var si: int = system_here()
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) == si and g.progress.planet_open(i):
			out.append(i)
	if out.is_empty():
		out.append(int(g.S.current))
	return out

## Today's offers at this exchange (legal or illegal), refreshed now and then.
func offers(key: String) -> Array:
	var s := st()
	var si: int = system_here()
	if float(g.time) - float(s.made[key]) > OFFER_LIFE or int(s.made_si[key]) != si or (s.offers[key] as Array).is_empty():
		s.made[key] = float(g.time)
		s.made_si[key] = si
		var out: Array = []
		for i in range(3):
			out.append(make_offer(key == "illegal"))
		if key == "legal" and rng.randf() < 0.5 and not out.any(func(o): return str(o.type) == "beam"):
			out[1] = make_beam_offer()   # field engineering turns up on most boards
		if key == "legal":
			var so := surface_offer()
			if not so.is_empty():
				out[2] = so
			var sj := street_offer(si, int(st().seq))
			if not sj.is_empty() and out.size() > 1:
				out[0] = sj
			var dp := deep_offer(si, int(st().seq))
			if not dp.is_empty() and out.size() > 1:
				out[0 if sj.is_empty() else 1] = dp
			var fo := field_offer(si, int(st().seq))
			if not fo.is_empty():
				out[2] = fo          # in the planet job's place
			var bo: Dictionary = g.bosses.offer(si)
			if not bo.is_empty():
				out.push_front(bo)
		else:
			var ah := street_offer(si, int(st().seq), "", true)
			if not ah.is_empty():
				out[0] = ah
			var co := field_offer(si, int(st().seq), "", true)
			if not co.is_empty():
				out[2] = co
			var dp := deep_offer(si, int(st().seq), "", true)
			if not dp.is_empty() and out.size() > 1:
				out[1] = dp
			out.append_array(g.bmarket.board(int(st().seq)))
		g.dilemmas.board(key, si, out)
		s.offers[key] = out
	return s.offers[key]

func make_offer(illegal: bool, force := "") -> Dictionary:
	var cu: Dictionary = g.galaxy.culture(system_here()) if g.get("galaxy") != null else {}
	var keys: Array = []
	for k in TYPES:
		if bool(TYPES[k].legal) != illegal and not k in ["rob", "store"]:
			keys.append(k)
	var ty: String = keys[rng.randi() % keys.size()]
	if force != "":
		ty = force
	var td: Dictionary = TYPES[ty]
	var foe: String = td.foes[rng.randi() % td.foes.size()]
	# local trouble: the culture decides who holds the derelicts round here
	for f in cu.get("foes", []):
		if td.foes.has(f) and rng.randf() < 0.6:
			foe = f
			break
	if foe == "bandit" and ty != "beam" and float(absi(hash([int(st().seq), system_here(), ty])) % 100) < WRECKERS * 100.0:
		foe = "wrecker"            # foe_wreckers.gd; no roll, so the rest of the board stays as it was
	# v0.60: this system's danger sets the tier (universe.mission_band, 0-based)
	var tier: int = g.dilemmas.tier_for(illegal, fit_tier(roll_tier()))
	var ws := worlds_here()
	var wi: int = ws[rng.randi() % ws.size()]
	var s := st()
	s.seq = int(s.seq) + 1
	var base_pay: float = pay_for(tier) * g.dilemmas.pay_mult(illegal) * (1.0 + 0.02 * float(g.db.planets[wi].get("tier", 0)))
	var site: String = SITE_NAMES[rng.randi() % SITE_NAMES.size()]
	var m := {"id": "g%d" % int(s.seq), "type": ty, "illegal": illegal, "foe": foe, "tier": tier, "wi": wi,
		"reward": g.pay.tidy(minf(MAX_PAY, base_pay * float(td.pay) * (float(cu.get("illegal", 1.0)) if illegal else 1.0))), "seed": rng.randi(), "site": site,
		"name": "%s: %s" % [str(td.name), site], "desc": str(td.desc) % str(FOES[foe].name) if "%s" in str(td.desc) else str(td.desc)}
	if ty == "beam":
		var bc := preload("res://src/puzzles/beam_chambers.gd")
		m["chamber"] = bc.pick(tier, int(m.seed))
		var ch: Dictionary = bc.get_chamber(int(m.chamber))
		m.name = "%s: %s" % [str(td.name), site]
		m.desc = "The beam deck at %s is out of true. Walk the \"%s\" chamber, set its mirrors and cubes, and bring the beam home. Safe work, no one's shooting. Tidy pay at %d moves." % [site, str(ch.name), int(ch.par)]
		return m
	if ty == "bounty":
		m["boss"] = g.leaders.pick(rng)
		m.desc = "%s is hiding with %s in a cave hideout at %s. Take them down." % [m.boss, str(FOES[foe].name).to_lower(), site]
	if ty == "assassin":
		m["boss"] = FIXERS[rng.randi() % FIXERS.size()]
		m.desc = "Hidden sources want %s dead. %s protect them at %s. If they reach the escape pod, the job's off." % [m.boss, str(FOES[foe].name), site]
	extras(m)
	return m

## A field engineering contract (Beam Relay), whatever the board rolled.
func make_beam_offer() -> Dictionary:
	return make_offer(false, "beam")

## Missions play item 1: a bonus objective (briefing.gd) and a hidden twist
## (twists.gd), rolled from the contract's own seed so the board's offers
## stay as they were.
func extras(m: Dictionary):
	var r := RandomNumberGenerator.new()
	r.seed = int(m.seed) ^ 0x5eed
	if g.get("brief") != null:
		g.brief.roll_foot(m, r)
	if g.get("twists") != null:
		g.twists.roll_foot(m, r)
	if g.get("dilemmas") != null:
		g.dilemmas.roll(m)         # an offer partway through
	if g.get("casting") != null:
		g.casting.kit(m)           # what the client sends you in with

## Mission record key for a contract (mission_log.gd).
func log_key(m: Dictionary) -> String:
	return ("surface:" if m.has("site_key") else "foot:") + str(m.get("type", ""))

func _log(m: Dictionary, what: String):
	if g.get("mlog") != null and not m.is_empty():
		g.mlog.note(log_key(m), what)

## Base pay of a ground tier before the job type's own multiplier.
func pay_for(tier: int) -> float:
	tier = clampi(tier, 1, MAX_TIER)
	return g.pay.rate(int(PAY_TIER[tier])) * float(MINUTES[tier])

## Highest tier (1-5) you can take: your ships, and for Elite the Veteran
## jobs you've finished.
func top_tier() -> int:
	var top := 1
	for t2 in range(2, MAX_TIER + 1):
		if g.pay.rank() >= int(RANK_NEED[t2]) and (t2 < MAX_TIER or int(st().get("veteran", 0)) >= ELITE_NEED):
			top = t2
	return top

## Why you can't take a contract of this tier yet ("" when you can).
func tier_lock(m: Dictionary) -> String:
	var t := clampi(int(m.get("tier", 1)), 1, MAX_TIER)
	var why: String = Tiers.ship_lock(t - 1, g.pay.rank())
	if why != "":
		return why
	if t == MAX_TIER and int(st().get("veteran", 0)) < ELITE_NEED:
		return "Finish %d Veteran contracts first (%d so far)" % [ELITE_NEED, int(st().get("veteran", 0))]
	return ""

## A new offer's tier: mostly your level, sometimes easier, now and then one
## step above it to aim for (locked until you can take it).
func roll_tier() -> int:
	var top := top_tier()
	var x := rng.randf()
	if x < 0.15 and top < MAX_TIER:
		return top + 1
	if x < 0.7:
		return top
	return 1 + rng.randi() % top

## A 1-5 tier fitted to a system's mission band (this system by default).
func fit_tier(tier: int, si := -1) -> int:
	if g.get("universe") == null:
		return tier
	return g.universe.fit_tier(tier - 1, system_here() if si < 0 else si) + 1

## "Hard" for a contract card.
func tier_name(m: Dictionary) -> String:
	return Tiers.name_of(int(m.get("tier", 1)) - 1)

func place_name(m: Dictionary) -> String:
	if m.has("site_key") and g.get("sites") != null:
		var st_: Dictionary = g.sites.site(str(m.site_key))
		if not st_.is_empty():
			return "%s, %s" % [str(st_.name), g.sites.body_name(st_)]
	return str(g.db.planets[int(m.wi)].name)

## A job at a landing site in this system ({} when there is none here).
## at, force: another system, one type (dev_jump.gd).
func surface_offer(at := -1, force := "") -> Dictionary:
	if g.get("sites") == null:
		return {}
	var picks: Array = []
	for st_ in g.sites.sites_in_system(system_here() if at < 0 else at):
		if st_.get("story", false):
			continue               # only its own mission lands there (story.gd)
		for ty in SURFACE_TYPES:
			if force != "" and ty != force:
				continue
			if str(st_.kind) in SURFACE_TYPES[ty].kinds and str(st_.get("foe", "")) != "":
				picks.append([st_, ty])
	if picks.is_empty():
		return {}
	var pick: Array = picks[rng.randi() % picks.size()]
	var site: Dictionary = pick[0]
	var ty: String = pick[1]
	var td: Dictionary = SURFACE_TYPES[ty]
	var foe := str(site.foe)
	var tier: int = g.dilemmas.tier_for(false, fit_tier(roll_tier(), g.db.system_of(g.sites.planet_of(site))))
	var s := st()
	s.seq = int(s.seq) + 1
	var body: String = g.sites.body_name(site)
	var fname := str(FOES[foe].name)
	var m := {"id": "g%d" % int(s.seq), "type": ty, "illegal": false, "foe": foe, "tier": tier, "wi": g.sites.planet_of(site),
		"reward": surface_pay(tier, float(td.pay) * g.dilemmas.pay_mult(false)), "seed": rng.randi(), "site": str(site.name), "site_key": str(site.key),
		"name": "%s: %s" % [str(td.name), str(site.name)]}
	match ty:
		"hunt":
			var hr := RandomNumberGenerator.new()
			hr.seed = int(m.seed) ^ 0x4a6e
			m.hunt = Hunting.terms_for(site, tier, hr)
			if (m.hunt as Dictionary).is_empty():
				return {}
			m.desc = Hunting.brief(m.hunt, str(site.name), body, g.loadout.item_name(str(m.hunt.get("item", ""))))
			m.name = "Hunt: %s" % (str(m.hunt.name) if m.hunt.mode == "alpha" else str(site.name))
		"survey":
			m.survey = Survey.roll(tier)
			m.desc = str(td.desc) % [str(site.name), body]
		"clear":
			m.desc = str(td.desc) % [fname, str(site.name), body]
		"bounty":
			m["boss"] = g.leaders.pick(rng)
			m.desc = str(td.desc) % [str(m.boss), fname.to_lower(), str(site.name), body]
		_:
			m.desc = str(td.desc) % [str(site.name), body, fname]
	extras(m)
	# missions play item 7: some jobs go in at night (src/planets/night_ops.gd)
	var nr := RandomNumberGenerator.new()
	nr.seed = int(m.seed) ^ 0x4e17
	var odds: float = float(NIGHT_ODDS.get(str(site.kind), 0.0))
	if (tier >= 2 or str(site.kind) == "bunker") and nr.randf() < odds:
		m.night = true
		m.desc = str(m.desc) + " A night op: go in under the dark with your suit light and flares."
	return m

## A job in the streets of this system's capital, now and then ({} for
## none). It has its own dice, so the rest of the board rolls as it did.
func street_offer(si: int, salt: int, force := "", illegal := false) -> Dictionary:
	if g.get("sites") == null:
		return {}
	illegal = illegal or force == "afterhours"
	var cities: Array = g.sites.sites_in_system(si).filter(func(x): return str(x.kind) == "city" and not x.get("story", false))
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s:%d:%d:%d" % ["after" if illegal else "street", si, salt, int(g.S.get("galaxy", {}).get("seed", 0))])
	if cities.is_empty() or (force == "" and r.randf() >= (AFTER_ODDS if illegal else STREET_ODDS)):
		return {}
	var was := rng
	rng = r
	var site: Dictionary = cities[r.randi() % cities.size()]
	var ty: String = force if force != "" else ("afterhours" if illegal else ["tail", "chase", "witness", "rooftop"][r.randi() % 4])
	var td: Dictionary = SURFACE_TYPES[ty]
	var who: Array = HIGH_FOES.get(ty, STREET_FOES.keys())
	var foe: String = who[r.randi() % who.size()]
	var tier: int = g.dilemmas.tier_for(illegal, fit_tier(roll_tier(), g.db.system_of(g.sites.planet_of(site))))
	var s := st()
	s.seq = int(s.seq) + 1
	var m := {"id": "g%d" % int(s.seq), "type": ty, "illegal": illegal, "foe": foe, "tier": tier, "wi": g.sites.planet_of(site),
		"reward": surface_pay(tier, float(td.pay) * g.dilemmas.pay_mult(illegal)), "seed": r.randi(), "site": str(site.name), "site_key": str(site.key),
		"name": "%s: %s" % [str(td.name), str(site.name)]}
	if ty == "rooftop":
		m.map = which_map(m)
	if HIGH_VARS.has(ty):
		var kinds: Dictionary = HIGH_VARS[ty]
		m.sv = str(kinds.keys()[r.randi() % kinds.size()])
		m.desc = str(kinds[m.sv]) % ([str(site.name), str(STREET_FOES[foe])] if ty == "rooftop" else [str(site.name)])
	else:
		m.desc = str(td.desc) % [str(site.name), str(STREET_FOES[foe])]
		var vars: Array = STREET_VARS[ty]
		if not vars.is_empty() and r.randf() < STREET_VAR_ODDS:
			m.sv = str(vars[r.randi() % vars.size()])
	rng = was
	extras(m)
	return m

## A settlement to hold or a convoy to stop at one of this system's wild
## sites, now and then ({} for none). Its own dice, like the street jobs'.
func field_offer(si: int, salt: int, force := "", illegal := false) -> Dictionary:
	if g.get("sites") == null:
		return {}
	var wild: Array = g.sites.sites_in_system(si).filter(func(x): return str(x.kind) in ["camp", "crash", "ore", "cave", "bunker"] and not x.get("story", false))
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s:%d:%d:%d" % ["corp" if illegal else "field", si, salt, int(g.S.get("galaxy", {}).get("seed", 0))])
	if wild.is_empty() or (force == "" and r.randf() >= (CORP_ODDS if illegal else FIELD_ODDS)):
		return {}
	var was := rng
	rng = r
	var site: Dictionary = wild[r.randi() % wild.size()]
	var ty: String = force if force != "" else ("convoy" if illegal else ["settle", "convoy", "ride", "assault", "fallen"][r.randi() % 5])
	var td: Dictionary = SURFACE_TYPES[ty]
	var foe: String = "guard" if illegal else str(FIELD_FOES[ty][r.randi() % (FIELD_FOES[ty] as Array).size()])
	var tier: int = g.dilemmas.tier_for(illegal, fit_tier(roll_tier(), g.db.system_of(g.sites.planet_of(site))))
	var s := st()
	s.seq = int(s.seq) + 1
	var names: Array = {"settle": VILLAGES, "assault": BASES, "fallen": HULKS}.get(ty, GORGES)
	var place: String = names[r.randi() % names.size()]
	var m := {"id": "g%d" % int(s.seq), "type": ty, "illegal": illegal, "foe": foe, "tier": tier, "wi": g.sites.planet_of(site),
		"reward": surface_pay(tier, (CORP_PAY if illegal else float(td.pay)) * g.dilemmas.pay_mult(illegal)), "seed": r.randi(), "site": place, "site_key": str(site.key),
		"name": "%s: %s" % [str(td.name), place]}
	var card := ty
	if illegal:
		card = "corp"
	elif ty == "settle" and r.randf() < EVAC_ODDS:
		m.sv = "evac"
		card = "evac"
		m.name = "Get them out: %s" % place
	if BIG_VARS.has(ty):
		var kinds: Dictionary = BIG_VARS[ty]
		m.sv = str(kinds.keys()[r.randi() % kinds.size()])
		var who := str(FIELD_WHO[foe])
		m.desc = str(kinds[m.sv]) % [place, g.sites.body_name(site), who if ty == "assault" else who.left(1).to_upper() + who.substr(1)]
		if ty == "assault":
			if r.randf() < BASE_NIGHT:
				m.night = true
			_base_hour(m)
		else:
			_ship_hour(m)
	else:
		m.desc = str(FIELD_DESC[card]) % [place, g.sites.body_name(site), "The company" if illegal else str(FIELD_WHO[foe])]
	rng = was
	extras(m)
	return m

## When you come down on a base: by night, at first light or in the evening
## (planets/base_life.gd: what they are all doing then), some of it in a storm.
## Its own dice, so the board rolls as it did.
func _base_hour(m: Dictionary):
	var r := RandomNumberGenerator.new()
	r.seed = int(m.seed) ^ 0xda77
	if not m.get("night", false) and r.randf() < BASE_DAWN:
		m.dawn = true
	if r.randf() < BASE_STORM and Weather.kind_of(g.sites.site(str(m.site_key))) != "":
		m.storm = true
	var when := "You land after dark, with half of them asleep." if m.get("night", false) else "You land at first light, as the watch changes." if m.has("dawn") else "You land in the evening, with most of them off duty."
	m.desc = str(m.desc) + " " + when + (" There's a storm over it: they'll see little, and so will you." if m.has("storm") else "")

## A fallen ship at first light, or in a storm, now and then. Its own dice too.
func _ship_hour(m: Dictionary):
	var r := RandomNumberGenerator.new()
	r.seed = int(m.seed) ^ 0xda78
	if r.randf() < SHIP_DAWN:
		m.dawn = true
		m.desc = str(m.desc) + " You land at first light."
	if r.randf() < BASE_STORM and Weather.kind_of(g.sites.site(str(m.site_key))) != "":
		m.storm = true
		m.desc = str(m.desc) + " There's a storm over it: they'll see little, and so will you."

## The rooftops and the big places in space have two maps each: which one this
## contract gets (not off the last bit of its seed, which mirrors the map).
func which_map(m: Dictionary) -> int:
	return absi(hash([int(m.seed), "map"])) % 2

## What a big place looks like from space.
func deep_model(m: Dictionary) -> String:
	return str(DEEP_TYPES[str(m.type)]["model2" if int(m.get("map", 0)) == 1 else "model"])

## A prison ship or a refinery near one of this system's worlds, now and then
## ({} for none). Its own dice, like the street jobs'.
func deep_offer(si: int, salt: int, force := "", illegal := false, sv := "") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s:%d:%d:%d" % ["deep_dark" if illegal else "deep", si, salt, int(g.S.get("galaxy", {}).get("seed", 0))])
	if force == "" and r.randf() >= DEEP_ODDS:
		return {}
	var was := rng
	rng = r
	var ty: String = force if force != "" else str(DEEP_TYPES.keys()[r.randi() % DEEP_TYPES.size()])
	var td: Dictionary = DEEP_TYPES[ty]
	var kinds: Array = td.illegal if illegal else td.legal
	if sv == "":
		sv = str(kinds[r.randi() % kinds.size()])
	illegal = sv in td.illegal
	var who: Array = td.foes[sv]
	var foe: String = who[r.randi() % who.size()]
	var ws := worlds_here()
	var wi: int = ws[r.randi() % ws.size()]
	var tier: int = g.dilemmas.tier_for(illegal, fit_tier(roll_tier()))
	var s := st()
	s.seq = int(s.seq) + 1
	var site: String = td.sites[r.randi() % (td.sites as Array).size()]
	var m := {"id": "g%d" % int(s.seq), "type": ty, "sv": sv, "illegal": illegal, "foe": foe, "tier": tier, "wi": wi,
		"reward": g.pay.tidy(minf(MAX_PAY, pay_for(tier) * float(td.crime if illegal else td.pay) * g.dilemmas.pay_mult(illegal))), "seed": r.randi(), "site": site,
		"name": "%s: %s" % [str(td.name), site]}
	m.map = which_map(m)
	if sv == "bounty":
		m.boss = FUGITIVES[r.randi() % FUGITIVES.size()]
	if sv == "breakout":
		m.who = FUGITIVES[r.randi() % FUGITIVES.size()]
	var d := str(td.desc[sv]).replace("{who}", str(m.get("boss", m.get("who", ""))))
	m.desc = d % ([site, str(DEEP_WHO[foe])] if d.count("%s") == 2 else [site])
	if sv == "meltdown":
		m.desc = d % [site, str(DEEP_WHO[foe]).substr(0, 1).to_upper() + str(DEEP_WHO[foe]).substr(1)]
	rng = was
	extras(m)
	return m

## A training fight on foot (tests and dev tools use it): a tier-1 job, taken at
## once. With a landing site key it is a surface job there ("clear" at a
## camp or ore field, "rescue" at a crash); with "" it is a bandit-held
## derelict in orbit of the planet you are at. Returns the contract, or {}
## when one is already running.
func tutorial_contract(site_key := "") -> Dictionary:
	if not active().is_empty():
		return {}
	var s := st()
	s.seq = int(s.seq) + 1
	var site: Dictionary = g.sites.site(site_key) if site_key != "" and g.get("sites") != null else {}
	var m: Dictionary
	if not site.is_empty():
		var ty := "rescue" if str(site.kind) == "crash" else "clear"
		var td: Dictionary = SURFACE_TYPES[ty]
		var foe := "bandit"           # the fair first fight (v0.47 ground playtest)
		var body: String = g.sites.body_name(site)
		var fname := str(FOES[foe].name)
		m = {"id": "g%d" % int(s.seq), "type": ty, "illegal": false, "foe": foe, "tier": 1, "wi": g.sites.planet_of(site),
			"reward": surface_pay(1, float(td.pay)), "seed": rng.randi(), "site": str(site.name), "site_key": str(site.key),
			"name": "%s: %s" % [str(td.name), str(site.name)], "tutorial": true}
		m.desc = str(td.desc) % ([fname, str(site.name), body] if ty == "clear" else [str(site.name), body, fname])
	else:
		var name: String = SITE_NAMES[rng.randi() % SITE_NAMES.size()]
		m = {"id": "g%d" % int(s.seq), "type": "clear", "illegal": false, "foe": "bandit", "tier": 1, "wi": int(g.S.current),
			"reward": g.pay.tidy(pay_for(1) * float(TYPES.clear.pay)), "seed": rng.randi(), "site": name,
			"name": "%s: %s" % [str(TYPES.clear.name), name], "desc": str(TYPES.clear.desc) % str(FOES.bandit.name), "tutorial": true}
	s.active = m
	armed = true
	return m

## Pay for a surface job: the tier's on-foot minutes plus SURFACE_MINUTES,
## at the tier's pay rate, times the job type's multiplier.
func surface_pay(tier: int, mult := 1.0) -> float:
	tier = clampi(tier, 1, MAX_TIER)
	var pt := int(PAY_TIER[tier])
	return g.pay.tidy(minf(MAX_PAY, g.pay.rate(pt) * (float(MINUTES[tier]) + SURFACE_MINUTES) * mult))

## Where the site of a contract is (world position at its planet).
func site_pos(m: Dictionary) -> Vector2:
	if m.has("at"):
		return m.at                  # picked by whoever posted it (progression/first_job.gd)
	if m.has("warbase"):
		return g.wjobs.hatch(int(m.wi))
	if str(m.get("type", "")) == "store":
		return g.sraid.port(int(m.wi), "hatch").p
	if str(m.get("scene", "")) == "supper":      # off the harbour mouth of the base itself
		return g.dens.port(g.dens.one("kitchens").merged({"p": g.dens.pos("kitchens")})).door
	var rg: Dictionary = g.rocks.ring(int(m.wi))
	var a: float = g.rocks.base_angle() + PI + (float(int(m.seed) % 1000) / 1000.0 - 0.5) * 1.6
	return (rg.c + Vector2.from_angle(a) * (float(rg.out) + 1400.0)).round()

func where_text(m: Dictionary) -> String:
	if g.bhunts.hers(m):                     # (its rumour is on the card already)
		return "Fly to %s and land at %s. Hedda Averill is camped nearby." % [str(g.db.planets[int(m.wi)].name), str(m.site)]
	if m.has("site_key"):
		return "%s. Fly to %s and land at %s." % [str(m.desc), str(g.db.planets[int(m.wi)].name), place_name(m)]
	if int(g.S.current) == int(m.wi):
		return "%s. The site is marked on your scanner: fly to it to board." % str(m.desc)
	return "%s. Travel to %s, then fly to the marked site." % [str(m.desc), place_name(m)]

func accept(id: String) -> bool:
	if not active().is_empty():
		return false
	for key in ["legal", "illegal"]:
		var arr: Array = st().offers[key]
		for i in range(arr.size()):
			if str(arr[i].id) == id:
				if tier_lock(arr[i]) != "":
					return false
				st().active = arr[i]
				arr.remove_at(i)
				armed = true
				g.logbook.tally = {}
				_log(st().active, "taken")
				return true
	return false

## A contract made somewhere else than on a board (careers/heists.gd).
func give(m: Dictionary) -> bool:
	if not active().is_empty() or tier_lock(m) != "":
		return false
	st().active = m
	armed = true
	g.logbook.tally = {}
	_log(m, "taken")
	return true

func abandon():
	var was := active()
	if g.get("loadout") != null:
		g.loadout.drop_boxes(str(active().get("id", "")))
	clear_picket(active())
	_log(active(), "abandoned")
	st().active = {}
	if was.has("story_job"):
		g.story.on_ground(was, false)
	if was.has("run"):
		g.runs.put_back(was)
	if was.has("mate"):
		g.bonds.put_back(was)
	if g.bhunts.hers(was):
		g.bhunts.put_back(was)

## The contract is lost (the target escaped, the engineer died). It ends at
## once with no pay; the derelict scene calls this.
func fail(why: String):
	var m := active()
	if m.is_empty():
		return
	clear_picket(m)
	_log(m, "failed")
	st().failed = int(st().get("failed", 0)) + 1
	st().active = {}
	g.bus.emit_event("contract", {"id": "ground:%s" % str(m.get("id", "")), "kind": "ground", "state": "failed", "wi": int(m.wi), "type": str(m.get("type", ""))})
	g.notify("Contract failed: %s" % why, Color("#ff6b4a"))
	if g.get("brief") != null:
		g.brief.foot_fail(m, why)
	if m.has("story_job"):
		g.story.on_ground(m, false)
	if m.has("run"):
		g.runs.on_ground(m, false)
	if m.has("mate"):
		g.bonds.on_ground(m, false)
	if g.bhunts.hers(m):
		g.bhunts.over(m, false)

# ------------------------------------------------------------ strike picket

## A strike's picket, or the one lookout drone of the first of these a new pilot does.
func has_picket(m: Dictionary) -> bool:
	return str(m.get("type", "")) == "strike" or m.has("lookout")

## Picket ships of a strike contract still in space.
func picket(m: Dictionary) -> Array:
	var out: Array = []
	if not has_picket(m):
		return out
	var wi := int(m.wi)
	if wi < 0 or wi >= g.S.worlds.size():
		return out
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.get("gpick", "")) == str(m.id):
			out.append(s)
	return out

func clear_picket(m: Dictionary):
	if not has_picket(m):
		return
	var w: Dictionary = g.S.worlds[int(m.wi)]
	for s in picket(m):
		w.warships.erase(s)

## Why you can't board yet ("" when you can).
func board_lock(m: Dictionary) -> String:
	if has_picket(m) and not m.get("picket_done", false):
		return "Break the picket first" if not m.has("lookout") else "Shoot down the lookout drone first"
	return g.bmarket.board_lock(m)

func spawn_picket(m: Dictionary):
	var wi := int(m.wi)
	var p := site_pos(m)
	if m.has("lookout"):
		var one: Dictionary = g.combat.spawn_pirate(wi, "fighter", p + Vector2(0, -240))
		g.combat.toughen(one, 0)
		one.home = p
		one.aggro = true
		one.gpick = str(m.id)
		m.picket_up = true
		return
	var tier := int(m.tier)
	var n := 2 + clampi(tier, 1, MAX_TIER)
	for k in range(n):
		var cls: String = PICKET[mini(PICKET.size() - 1, (k + tier) / 2)]
		var s: Dictionary = g.combat.spawn_pirate(wi, cls, p + Vector2.from_angle(TAU * k / n) * 260.0)
		s.home = p
		s.aggro = true
		s.gpick = str(m.id)
	m.picket_up = true
	if not g.smoke:
		g.combat.alert("Bunker picket scrambling: %d ships" % n, Color("#ff6a5a"))

func step_picket(m: Dictionary):
	if m.get("picket_done", false) or int(g.S.current) != int(m.wi):
		return
	if not m.get("picket_up", false):
		if g.S.player.distance_to(site_pos(m)) < PICKET_R:
			spawn_picket(m)
		return
	if picket(m).is_empty():
		m.picket_done = true
		g.combat.alert("Picket broken: fly in and board the bunker" if not m.has("lookout") else "The lookout is down: fly up to the dock and slow down", Color("#8fe07a"), false)

## Called by the derelict scene when the objective is done and you've left.
func complete(loot_note := "") -> float:
	var m := active()
	if m.is_empty():
		return 0.0
	if g.dilemmas.sold(m):
		return g.dilemmas.sell_out(m, loot_note)      # you took someone else's money for it
	var pay: float = g.dilemmas.pay(m)
	# missions play item 1: a met bonus objective pays extra; the debrief card
	var extra: float = g.brief.foot_complete(m) if g.get("brief") != null else 0.0
	pay += extra
	g.S.credits = float(g.S.credits) + pay
	var s := st()
	s.done = int(s.done) + 1
	if bool(m.illegal):
		s.done_illegal = int(s.done_illegal) + 1
	if int(m.get("tier", 1)) >= 4:
		s.veteran = int(s.get("veteran", 0)) + 1
	g.pilot.st().sites_cleared = int(g.pilot.st().get("sites_cleared", 0)) + 1
	if g.get("loadout") != null:
		g.loadout.drop_boxes(str(m.get("id", "")))
	s.active = {}
	_log(m, "done")
	g.logbook.foot_job(m, pay)
	g.dilemmas.after(m)
	g.bus.emit_event("contract", {"id": "ground:%s" % str(m.get("id", "")), "kind": "ground", "state": "done", "wi": int(m.wi), "file": str(m.get("file", "")), "illegal": bool(m.illegal), "type": str(m.get("type", "")), "foe": str(m.get("foe", "")), "grade": int(m.get("tier", 1)) - 1})
	if m.has("story_job"):
		g.story.on_ground(m, true)        # the story's board job pays
		return pay
	if m.has("file"):
		return pay                        # careers/records_job.gd: nobody pays for this one
	g.notify("Contract complete: +₢%s%s%s" % [g.fmt(pay), " (bonus +%s)" % g.fmt(extra) if extra > 0.0 else "", loot_note], Color("#8fe07a"))
	if m.has("lab"):
		g.bmarket.paid(m)
	if m.has("run"):
		g.runs.on_ground(m, true, pay)
	if m.has("mate"):
		g.bonds.on_ground(m, true)
	if g.bhunts.hers(m):
		g.bhunts.over(m, true)
	return pay

## You were seen at it (stations/site_rob.gd says when): crimestat in this
## system. Nobody reports what was taken from outlaws.
func crime(m: Dictionary):
	if not bool(m.get("illegal", false)) or bool(m.get("outlaws", false)) or g.get("law") == null:
		return
	if str(m.type) == "store":
		g.sraid.crime(m)
		return
	var si: int = g.db.system_of(int(m.wi))
	var lvl: int = mini(g.law.MAX_WANTED, g.law.wanted(si) + (2 if str(m.type) in ["vault", "assassin"] and str(m.get("dil_end", "")) != "take" else 1))
	var added: int = lvl - g.law.wanted(si)
	g.law.set_wanted(si, lvl)
	if g.get("reputation") != null:
		g.reputation.on_crime("contraband_heavy" if str(m.type) == "vault" else "trespass", si, "concord", added)
	g.combat.alert("Facility security logged you: crimestat %d" % lvl, Color("#ff6b4a"))

## You went down on foot. Wanted at prison level where there is law, you wake up
## in prison; otherwise in the med bay. What it costs is what you had on you
## (careers/losses.gd), never credits. Returns "prison" or "med".
func on_death() -> String:
	var s := st()
	s.deaths = int(s.deaths) + 1
	g.S.stats["deaths"] = int(g.S.stats.get("deaths", 0)) + 1
	if g.get("law") != null and g.law.arrests_here() != "":
		g.law.imprison()
		return "prison"
	var med := int(g.pilot.st().get("med_wi", 0))
	if med != int(g.S.current) and med >= 0 and med < g.S.worlds.size() and g.progress.planet_open(med):
		g.travel(med)
	g.S.player = Vector2(0, 220)
	g.S.velocity = Vector2.ZERO
	g.combat.alert("You died. You wake in the med bay", Color("#ff6b4a"), false)
	return "med"

## Space side: board the site when you fly up to it.
func step(_dt: float):
	var m := active()
	if m.is_empty() or m.has("site_key") or int(g.S.current) != int(m.wi) or g.scenes.in_mode() or g.scenes.busy():
		return
	if g.get("law") != null and g.law.in_prison():
		return
	step_picket(m)
	if m.has("home"):                 # you go in by the front door (strongholds.gd)
		return
	if board_lock(m) != "" or str(m.type) == "store":      # two ways into a store: you pick (station_raid.gd)
		return
	var d: float = g.S.player.distance_to(site_pos(m))
	if not armed:
		armed = d > REARM_R
		return
	if d < BOARD_R and g.S.velocity.length() < 160.0:
		armed = false
		board()

func board() -> bool:
	var m := active()
	if m.is_empty() or m.has("site_key") or board_lock(m) != "":
		return false
	ensure_mode()
	return g.scenes.enter("warbase" if m.has("warbase") else str(m.scene) if m.has("scene") else str(DEEP_TYPES.get(str(m.type), {}).get("scene", "derelict")), {"label": "BOARDING", "sub": str(m.site), "mission": m})

func hud_text() -> String:
	var m := active()
	if m.is_empty():
		return ""
	if m.has("site_key"):
		return "Contract: %s · land at %s" % [str(m.name), place_name(m)]
	if int(g.S.current) != int(m.wi):
		return "Contract: %s · travel to %s" % [str(m.name), place_name(m)]
	if board_lock(m) != "" and str(m.type) != "strike":
		return "Contract: %s · %s" % [str(m.name), board_lock(m)]
	if board_lock(m) != "":
		var left := picket(m).size()
		return "Contract: %s · %s" % [str(m.name), ("picket: %d ships left" % left) if m.get("picket_up", false) else "a picket guards the bunker"]
	return "Contract: %s · %d m" % [str(m.name), int(g.S.player.distance_to(site_pos(m)) / 10.0)]

func draw_voxel(v, wi: int):
	var m := active()
	if m.is_empty() or int(m.wi) != wi or m.has("site_key"):
		return
	var p := site_pos(m)
	if not g.drawer.visible(p, 400):
		return
	if m.has("warbase"):
		if not m.has("story_job"):
			g.wjobs.way_in(v, str(m.warbase), p)
		return                   # else war_jobs.gd draws it
	if m.has("home"):
		return                   # it stands there anyway (strongholds.gd)
	if DEEP_TYPES.has(str(m.type)):
		var td: Dictionary = DEEP_TYPES[str(m.type)]
		v.put(deep_model(m), p, 0.25 if str(m.type) == "hulk" else 0.0, float(td.scale), Color(0, 0, 0, 1))
		v.add_light(p + Vector2(0, 40), 120.0, 340.0, Color(1.0, 0.55, 0.25) if str(m.type) != "nest" else Color(1.0, 0.3, 0.22), 0.9)
		return
	if str(m.get("scene", "")) == "supper":
		return                   # the place is there already
	if v.has_sprite(WRECK_MODEL):
		v.put(WRECK_MODEL, p + Vector2(60, 30), 0.7, 2.2, Color(0, 0, 0, 1))
	if v.has_sprite(SITE_MODEL):
		v.put(SITE_MODEL, p, 0.4, 1.4, Color(0, 0, 0, 1))
	var blink := 0.4 + 0.6 * float(int(g.time * 2.0) % 2)
	v.add_light(p, 60.0, 260.0, Color(1.0, 0.3, 0.2) if bool(m.illegal) else Color(1.0, 0.7, 0.3), blink)

func draw_fx(ci: CanvasItem):
	var m := active()
	if m.is_empty() or int(m.wi) != int(g.S.current) or m.has("site_key"):
		return
	var p := site_pos(m)
	if m.has("warbase") and not m.has("story_job"):
		g.wjobs.blind_side(ci, int(m.wi), 1.5)
	var r := BOARD_R + 6.0 * sin(g.time * 3.0)
	ci.draw_arc(p, r, 0.0, TAU, 48, Color(1.0, 0.6, 0.3, 0.6), 3.0)
