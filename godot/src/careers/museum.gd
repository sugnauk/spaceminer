extends RefCounted
## The museum at your home base, as a collection (g.museum). It keeps a record
## of the first time you flew, mined, beat, found or were given a thing, with
## the day and the place, whether you own the hall yet or not. The hall itself
## is stations/museum_hall.gd, its panels stations/museum_ui.gd.
##
##   st().got    {"<wing>:<id>": {t: unix time (0: before records were kept), wi}}
##   st().till   what visitors have paid and you have not collected
##   st().look   which of LOOKS the hall wears
##
## A new exhibit: a row in its wing's table, a way to tell you have it in
## _sweep() (or a call to add()), and a place for it in museum_hall.gd.
##
## The ships stand by maker (shelves()), small to large; stories and missions
## show how far you are, read from careers/story.gd and mission_log.gd.

const Giants := preload("res://src/planets/giants/giants.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Kith := preload("res://src/factions/kith.gd")
const Rivals := preload("res://src/broadside/people.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")

const COL := Color("#d6a03a")
const CURATOR := "Ambrose"
const SWEEP := 4.0                 # s between looks at what you own
const RAW := 32                    # raw ores come first in RES
const SHIP_PAY := 30               # hulls that fill the ships' share of the pay
const FULL_PAY := 24000.0          # CR an hour of play, with every wing full
## The hall's expansions, bought in order at the curator's desk (grow()). How
## many a hall has is kept on its cell of the base (home.gd, `step`); where
## things then stand: stations/museum_plans.gd. pay: times the visitors' money. fee:
## the builders' charge for moving your rooms round the hall (you don't get it back when you sell).
const STEPS := [
	{"name": "The outlaws' wings", "cost": 300000.0, "fee": 50000.0, "pay": 1.25, "model": "vx_pd_boss_dax", "text": "A wing on each side, with an alcove and a stand for each of the twelve outlaws."},
	{"name": "The great hall", "cost": 900000.0, "pay": 1.6, "model": "vx_gb_trophy_nebula", "text": "Every giant on a pedestal of its own, ship shelves with models almost twice as big, and a plinth for the captain you beat in the last war."},
	{"name": "The window", "cost": 1500000.0, "pay": 2.0, "model": "vx_bh_globe", "text": "The floor in the middle becomes a round window with open space under it."},
]
const TILL_HOURS := 2.0            # and how long the till fills for
const VISITORS := [2, 11]          # with next to nothing on show, and with everything
const LOOKS := {"day": "Pale stone", "night": "Black stone and brass", "old": "Parquet and green"}

const WINGS := {"stories": "Your stories", "works": "Your missions", "deep": "From the giants of space", "ships": "Ships you have flown", "ores": "Raw ores", "giants": "Giant beasts",
	"relics": "Relics", "oruun": "Gifts of the Oruun", "thessil": "Gifts of the Thessil", "flags": "Flags of the war", "outlaws": "Outlaws", "captains": "Captains of the last war", "specials": "Station treasures", "cards": "Broadside rivals", "places": "Places you have been"}

## The makers' shelves, in the order they stand along the wall. "": ships two
## makers built together, and those no shop sells.
const SHELVES := ["WarTech Arms", "Umbra Works", "Optimus Heavy Industries", "Halcyon Coachworks", "Helix Dynamics", "Atlas Haulage", "Corvane Systems", "Tidewright Yards", ""]
const SHELF_H := 5                 # ships in one column
const SIZES := ["S", "M", "L", "XL", "X"]

## The stories by group, in the order they are told, and what is left of each.
## A new story in content.json STORIES needs a place in both.
const STORY_GROUPS := {
	"main": {"name": "The Sixth Ship", "keys": ["dead_air", "the_hunt", "sixth_ship", "patient_light", "first_hands"]},
	"war": {"name": "Fleets and factions", "keys": ["leaky_lane", "cold_forges", "warmaster", "archivist"]},
	"people": {"name": "People who hired you", "keys": ["deputy", "black_flag", "headhunter", "white_ravager", "clean_skies", "higher_ground"]},
	"line": {"name": "The old freight line", "keys": ["line_works", "line_trade", "line_gate", "line_run"]},
	"kin": {"name": "The Oruun and the Thessil", "keys": ["open_song", "first_bloom"]},
}
const STORY_MODEL := {"dead_air": "vx_junk_sat_comms", "the_hunt": "vx_sf_relic_core", "sixth_ship": "vx_mu_flag_vharr", "patient_light": "vx_mu_flag_concord", "first_hands": "vx_mu_flag_rust",
	"leaky_lane": "vx_find_core", "cold_forges": "vx_int_crate_2x2", "warmaster": "vx_as_relief_keep_anvil", "archivist": "vx_dw_recorder",
	"deputy": "vx_police_outrider", "black_flag": "vx_rf_safe", "headhunter": "vx_chr_helmet_bounty", "white_ravager": "vx_an_ravager_v2", "clean_skies": "vx_junk_sat_eye", "higher_ground": "vx_struct_outpost",
	"line_works": "vx_crusher", "line_trade": "vx_fr_box_dry", "line_gate": "vx_sf_buoy", "line_run": "vx_unit_hauler", "open_song": "vx_or_chorus", "first_bloom": "vx_th_seed"}
## The main story ends in one of three wars, so nobody can finish them all.
const STORY_ENDS := 3

## Your work by kind: what mission_log.gd counts for each ("cargo:" takes them
## all), and a plaque in bronze, silver and gold at PLAQUES done.
const PLAQUES := [1, 10, 50]
const PLAQUE_NAMES := ["No plaque", "Bronze", "Silver", "Gold"]
const WORKS := {
	"cargo": {"name": "Cargo", "model": "vx_int_crate_2x2", "keys": ["cargo:", "space:haul", "space:freight", "space:supply"]},
	"escort": {"name": "Escorts and patrols", "model": "vx_unit_freighter", "keys": ["merc:escort", "space:convoy", "space:patrol", "foot:escort", "surface:ride"]},
	"bounty": {"name": "Bounties", "model": "vx_chr_helmet_bounty", "keys": ["merc:bounty", "merc:runner", "outlaw", "space:jumpers", "space:bounty", "foot:bounty", "surface:bounty", "foot:assassin"]},
	"fight": {"name": "Battles", "model": "vx_fo_guns", "keys": ["space:combat", "space:blockade", "space:warbase", "space:muster", "space:aboard", "space:scout", "space:plunder", "foot:defend", "foot:raid", "foot:strike", "foot:nest", "foot:refinery", "foot:hulk", "surface:settle", "surface:assault", "surface:convoy", "surface:icebreak"]},
	"rescue": {"name": "Rescues", "model": "vx_sf_pod_on", "keys": ["foot:rescue", "foot:hostage", "surface:rescue"]},
	"salvage": {"name": "Salvage and repair", "model": "vx_junk_sat_comms", "keys": ["space:salvage", "space:repair", "surface:salvage", "surface:clear", "surface:fallen", "foot:clear"]},
	"mining": {"name": "Mining orders", "model": "vx_mu_ore_18", "keys": ["space:extract", "space:prospect", "space:deliver", "space:rare"]},
	"heist": {"name": "Break-ins", "model": "vx_rf_safe", "keys": ["merc:heist", "foot:core", "foot:vault", "foot:store", "foot:beam", "surface:afterhours", "space:satheft"]},
	"city": {"name": "Work in the streets", "model": "vx_lb_emitter", "keys": ["surface:tail", "surface:chase", "surface:witness", "surface:rooftop"]},
	"hunt": {"name": "Hunts and surveys", "model": "vx_an_antler", "keys": ["surface:hunt", "surface:survey", "space:deep"]},
	"build": {"name": "Building and landings", "model": "vx_struct_outpost", "keys": ["space:build", "space:clear", "space:rivallab", "space:land"]},
	"kin": {"name": "For the Oruun and the Thessil", "model": "vx_or_bells", "keys": ["space:bells", "space:hush", "space:tune", "space:sow", "space:rounds", "space:herd", "space:blight", "space:cradle", "space:pitch", "space:verse", "space:iron", "space:feed", "space:proof", "space:attune", "space:vigil", "space:choir"]},
}
## One thing kept from each of Hedda's giants in space (deep_hunts.gd BEASTS).
const DEEP := {
	"moon": {"name": "Moon worm crystal", "model": "vx_mu_deep_moon", "text": "It grew on the walls of the moon the worm had hollowed out. It still glows when the room is dark.", "how": "Kill the Moon worm for Hedda"},
	"nebula": {"name": "Leviathan's lamp", "model": "vx_mu_deep_nebula", "text": "One of the lights along its side. The others went out one after another. This one did not.", "how": "Kill the Nebula leviathan for Hedda"},
	"ring": {"name": "Ring eel's tooth", "model": "vx_mu_deep_ring", "text": "Set in a piece of the ring it swam in. The ice has not melted yet, and nobody can say why.", "how": "Kill the Ring eel for Hedda"},
	"storm": {"name": "Ribbon of the storm", "model": "vx_mu_deep_storm", "text": "The end of one of its three tails. It still lights up when the weather is about to change.", "how": "Kill the Storm cloud ray for Hedda"},
	"hole": {"name": "Nautilus shell", "model": "vx_mu_deep_hole", "text": "A bit of its shell that fell the right way. One small room is still lit.", "how": "Kill the Black hole nautilus for Hedda"},
	"sun": {"name": "Eye of the Sunwing", "model": "vx_mu_deep_sun", "text": "A scale of its wing with the eye still on it. People say it follows them round the room. It is only paint, of a kind.", "how": "Kill the Sunwing for Hedda"},
	"grave": {"name": "Light of the Ship eater", "model": "vx_mu_deep_grave", "text": "One of the red lights from its arms, on a piece of the hull it was wrapped round. From far off it looks exactly like a ship.", "how": "Kill the Ship eater for Hedda"},
	"wound": {"name": "Crown of the Moon drinker", "model": "vx_mu_deep_wound", "text": "A black plate from its crown, stuck in a piece of the moon it was drinking. The seam in it still glows when the room is dark.", "how": "Kill the Moon drinker for Hedda"},
	"ram": {"name": "Brow of the Old Ram", "model": "vx_mu_deep_ram", "text": "A lump of the bone it grew over its brow, with a whaler's iron still in it. The iron has a ship's name on it. The ship is not in any register.", "how": "Kill the Old Ram for Hedda"},
	"squat": {"name": "Claw of the Squatter", "model": "vx_mu_deep_squat", "text": "The point of its big claw, shut on a piece of the warship it lived in. Three people have tried to open it. It is not alive, they are fairly sure.", "how": "Kill the Squatter for Hedda"},
}
const RELICS := {
	"first": {"name": "Living core", "model": "vx_sf_relic_core", "text": "From the first relic you recovered. It is warm, and gets warmer when somebody stands close.", "how": "Recover a relic"},
	"third": {"name": "Singing spire", "model": "vx_sf_relic_spire", "text": "It hums one low note. Nobody has found out what it is waiting for.", "how": "Recover three relics"},
	"helm": {"name": "First Hands helm", "model": "vx_hands_helm", "text": "A Clan salvager's helm. The first hands on a wreck own it, and they wear this to say so.", "how": "Learn the Clans' law of first hands"},
}
const GIFTS := {"oruun": ["glimmer", "cutter", "chorus"], "thessil": ["sprig", "bloom", "graft"]}
const FLAGS := {"concord": "The Concord", "rust": "The Rustbanner Clans", "vharr": "The Vharr Swarm"}
## One thing from each of three newer places: [where the model stands, ...].
const PLACES := {
	"casino": {"name": "Ore Reel", "model": "vx_cas_reel_0", "text": "Retired from the floor of the Perihelion. The house says it never paid out. The house would.", "how": "Play at the Perihelion"},
	"prison": {"name": "Debt scale", "model": "vx_dw_scale", "text": "From the Clans' mine prison, where every load was weighed against what you owed.", "how": "Break out of a prison"},
	"line": {"name": "Lane gate", "model": "vx_gate_ring", "text": "The ring of a freight lane, from the old line you opened again.", "how": "Open a station of the old freight line"},
}
## Sold at one great station and nowhere else (keepsakes.gd).
const SPECIALS := ["kepler", "concord_prime", "vharr_gate", "haven", "keth", "aurora", "silith", "ember"]

## Wings with no place in the hall until it is this big.
const FROM := {"outlaws": 1, "captains": 2}
## Who led the other side in the last battle of the war you chose, by the story that ends in it.
const CAPTAINS := {
	"sketh": {"name": "Brood-Marshal Sketh", "fac": "vharr", "story": "sixth_ship", "text": "They held the heart of the Broodcrown until the last. They knelt, and you let them."},
	"holt": {"name": "Admiral Holt", "fac": "concord", "story": "patient_light", "text": "She guarded the vault herself, with the lights out. She lowered her sword when there was nobody left to protect."},
	"kell": {"name": "Forgemistress Kell", "fac": "rust", "story": "first_hands", "text": "She fought you in her own foundry, in front of the names of every crew the Clans have lost."},
}

const BOOK := {
	"": ["Large room. Good floor. I will come back when there is more in it.", "The empty places have name plates. I read them all."],
	"stories": ["I read the long screen from left to right. Then I sat down for a while.", "Some lamps are still dark. I will come back when they are lit."],
	"works": ["A plaque for carrying crates. I carry crates. I stood up straight."],
	"ships": ["Sorted by maker, small to large. I approve of this.", "I used to load one of these. It is nice to see it from above."],
	"ores": ["Every rock has a name plate. Very tidy.", "I have drilled most of these. They look better here."],
	"giants": ["I came in and stopped walking. Everybody does.", "The figure moved. It did not. It might have.", "I would like to meet the person who beat these. From a distance."],
	"relics": ["The core got warmer when I stood near it. I was flattered."],
	"oruun": ["The Oruun case hums. I hummed back."],
	"thessil": ["Something in the Thessil case is growing. Please water it."],
	"flags": ["That is a real war flag. There is a burn along one side."],
	"outlaws": ["I read what is on the stands. Then I read it again, further away.", "One of them owed me a crate."],
	"specials": ["I have been to that station. The model has fewer adverts."],
	"cards": ["Seven players, seven cards. I play too. I lose politely."],
	"deep": ["The lamp is still lit. I asked it to blink and it did not."],
}
const GUESTS := ["Porter 12, Ring Docks", "A lift operator, Aurora", "Unit 7, retired tug", "Window cleaner, Spires", "Two sorting robots, sharing a pen", "A tram, by radio",
	"Baker's assistant, Haven", "Dock crane 4, Ember", "A very old vending machine", "School group, 9 units"]

var g
var store_key := "museum"
var _t := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"got": {}, "till": 0.0, "look": "day", "begun": false}

func store_migrate(s: Dictionary, _from_version: int):
	# the first look at the hall kept its colours with the base
	if s.get("museum") is Dictionary and not LOOKS.has(str(s.museum.get("look", ""))):
		s.museum.look = "day"

func connect_bus():
	g.bus.mothership_lost.connect(func(i):
		if bool(i.get("you", false)) and FLAGS.has(str(i.fac)):
			add("flags", str(i.fac), int(i.wi)))

func st() -> Dictionary:
	return g.stores.section(self)

func open() -> bool:
	return g.home.has_module("museum")

# ------------------------------------------------------------ how big it is

## How many of STEPS the hall has.
func size() -> int:
	return int(g.home.cells_of("museum")[0].get("step", 0)) if open() else 0

## What expansion i costs, builders' fee and all.
func price(i: int) -> float:
	return float(STEPS[i].cost) + (0.0 if bool(g.home.lay().get("hall", false)) else float(STEPS[i].get("fee", 0.0)))

## Why the next expansion can't be bought, or "".
func grow_lock() -> String:
	if not open():
		return "You have no museum"
	if size() >= STEPS.size():
		return "It has every expansion"
	return "" if float(g.S.credits) >= price(size()) else "Not enough credits"

func grow() -> bool:
	if grow_lock() != "":
		return false
	g.S.credits = float(g.S.credits) - price(size())
	g.home.grow_museum()
	return true

## The wings there is room for: they are what share() counts.
func wings() -> Array:
	return WINGS.keys().filter(func(w): return size() >= int(FROM.get(w, 0)))

# ---------------------------------------------------------------- the record

func has(wing: String, id) -> bool:
	return st().got.has("%s:%s" % [wing, id])

## A first. Returns false when it was there already. quiet: it was yours
## before records were kept, so it has no day.
func add(wing: String, id, wi := -1, quiet := false, say := true) -> bool:
	var key := "%s:%s" % [wing, id]
	if st().got.has(key):
		return false
	st().got[key] = {"t": 0 if quiet else int(Time.get_unix_time_from_system()), "wi": wi if wi >= 0 or quiet else int(g.S.current)}
	if say and not quiet and open():
		g.notify("New in your museum: %s" % name_of(wing, str(id)), COL)
	return true

## An ore went into the hold (art/effects.gd).
func mined(i: int):
	if i < RAW and not st().got.has("ores:%d" % i):
		add("ores", i)

func step(dt: float):
	_t -= dt
	if _t > 0.0:
		return
	_t = SWEEP
	look_round()
	if open():
		st().till = minf(till_room(), float(st().till) + rate() * SWEEP / 3600.0)

## Bring the record up to date.
func look_round():
	_sweep(not bool(st().begun))
	st().begun = true

## Everything you can be seen to have. The first time, it has no dates.
func _sweep(quiet: bool):
	for k in st().got.keys():
		if str(k).begins_with("bones:"):             # the leviathan's skeleton stood here until v0.379
			st().got.erase(k)
	var hunts: Dictionary = g.dhunts.st().kills
	for k in DEEP:
		if int(hunts.get(k, 0)) > 0:
			add("deep", k, -1, quiet)
	for k in STORY_MODEL:
		if bool(tale(k).get("closed", false)):
			add("stories", k, -1, quiet)
	for k in WORKS:
		if work_done(k) > 0:
			add("works", k, -1, quiet)
	for i in g.S.hull_owned:
		if not g.purchases.rentals.is_rented(int(i)):
			add("ships", str(g.db.hull(int(i)).key), -1, quiet)
	for k in g.S.get("discovered", {}):
		if int(k) < RAW:
			add("ores", int(k), -1, quiet)
	for h in g.giants.heads(true) + g.dhunts.heads():
		if add("giants", Giants.figure(h), int(h.get("wi", 0)), true):
			st().got["giants:" + Giants.figure(h)].t = int(h.get("t", 0))
	var relics := int(g.S.stats.get("relics", 0))
	if relics >= 1:
		add("relics", "first", -1, quiet)
	if relics >= 3:
		add("relics", "third", -1, quiet)
	if g.codex.is_unlocked("lore_first_hands"):
		add("relics", "helm", -1, quiet)
	for race in GIFTS:
		for k in GIFTS[race]:
			if g.kith.has(k):
				add(race, k, -1, quiet)
	for d in g.legacy.st().deeds:
		if str(d.k) == "mothership" and FLAGS.has(str(d.x)):
			add("flags", str(d.x), -1, quiet)
	for k in SPECIALS:
		if g.decor.total("keep_" + k) > 0:
			add("specials", k, -1, quiet)
	for k in Bosses.TABLE:
		if g.bosses.wins(k) > 0:
			add("outlaws", k, -1, quiet)
	for k in CAPTAINS:
		if bool(tale(str(CAPTAINS[k].story)).get("closed", false)):
			add("captains", k, -1, quiet)
	for who in Rivals.LIST:
		if int(g.broadside.tally(who)[0]) > 0:
			add("cards", who, -1, quiet)
	if not g.casino.st().tally.is_empty() or int(g.bigjob.st().done) > 0:
		add("places", "casino", -1, quiet)
	if int(g.law.st().escapes) > 0:
		add("places", "prison", -1, quiet)
	if not g.line.opened().is_empty():
		add("places", "line", -1, quiet)

# ------------------------------------------------------------- the exhibits

## Every id a wing can show, in the order it shows them. "ships:3" and
## "stories:line" are the third shelf and one group of stories alone.
func ids(wing: String) -> Array:
	if wing.begins_with("ships:"):
		return shelves()[int(wing.get_slice(":", 1))].hulls
	if wing.begins_with("stories:"):
		return STORY_GROUPS[wing.get_slice(":", 1)].keys
	if ":" in wing:                                   # one stand: "outlaws:ivy"
		return [wing.get_slice(":", 1)]
	match wing:
		"outlaws": return Bosses.TABLE.keys()
		"captains": return CAPTAINS.keys()
		"stories": return STORY_GROUPS.values().reduce(func(a, b): return a + b.keys, [])
		"works": return WORKS.keys()
		"deep": return DEEP.keys()
		"ships": return g.db.data.HULLS.map(func(h): return str(h.key))
		"ores": return range(RAW).map(func(i): return str(i))
		"giants": return Giants.KINDS.keys() + ["spotted"] + DEEP.keys()      # giants.gd figure()
		"relics": return RELICS.keys()
		"oruun", "thessil": return GIFTS[wing]
		"flags": return FLAGS.keys()
		"specials": return SPECIALS
		"cards": return Rivals.LIST.keys()
		"places": return PLACES.keys()
	return []

func mine(wing: String) -> Array:
	var w := wing.get_slice(":", 0)
	return ids(wing).filter(func(k): return has(w, k))

## What a wing, a shelf or a group of stories is called.
func title(wing: String) -> String:
	if wing.begins_with("ships:"):
		return str(shelves()[int(wing.get_slice(":", 1))].name)
	if wing.begins_with("stories:"):
		return str(STORY_GROUPS[wing.get_slice(":", 1)].name)
	return name_of(wing.get_slice(":", 0), wing.get_slice(":", 1)) if ":" in wing else str(WINGS[wing])

var _shelves: Array = []

## [{name, hulls}]: every hull in the game, by maker, small to large.
func shelves() -> Array:
	if _shelves.is_empty():
		for who in SHELVES:
			_shelves.append({"name": who if who != "" else "Rare and joint ships", "hulls": []})
		var order: Array = g.db.data.HULLS.duplicate()
		order.sort_custom(func(a, b): return [SIZES.find(str(a.cls)), float(a.price), str(a.key)] < [SIZES.find(str(b.cls)), float(b.price), str(b.key)])
		for h in order:
			var i := SHELVES.find(str(h.brand))
			_shelves[i if i >= 0 else SHELVES.size() - 1].hulls.append(str(h.key))
	return _shelves

## How far a story is: {step, opened, closed, ...}, {} before you heard of it.
func tale(k: String) -> Dictionary:
	var c = g.story.st().chains.get(k, {})
	return c if c is Dictionary else {}

## [missions done, missions in all] of a story.
func chapters(k: String) -> Array:
	var n: int = g.story.length(k)
	return [n if bool(tale(k).get("closed", false)) else mini(int(tale(k).get("step", 0)), n), n]

func work_done(k: String) -> int:
	var n := 0
	for t in g.mlog.st().types:
		if (WORKS[k].keys as Array).any(func(q): return str(t) == str(q) or (str(q).ends_with(":") and str(t).begins_with(str(q)))):
			n += g.mlog.count(str(t), "done")
	return n

## 0 none, 1 bronze, 2 silver, 3 gold.
func plaque(k: String) -> int:
	var n := work_done(k)
	return PLAQUES.filter(func(p): return n >= int(p)).size()

func hull_of(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].key) == key:
			return i
	return 0

## {name, text, model, how (to get it)}
func about(wing: String, id: String) -> Dictionary:
	match wing:
		"stories":
			var row: Dictionary = {}
			for r in g.story.rows():
				if str(r.key) == id:
					row = r
			var c := chapters(id)
			var far := "%d of %d missions done. %s" % [c[0], c[1], str(row.line)]
			return {"name": str(row.name), "text": str(row.line), "model": str(STORY_MODEL[id]), "how": far if bool(row.open) or int(c[0]) > 0 else (str(row.line) if str(row.line) != "" else "It waits in your Contracts")}
		"works":
			var n := work_done(id)
			var p := plaque(id)
			var next := "" if p == PLAQUES.size() else " %s at %d." % [PLAQUE_NAMES[p + 1], int(PLAQUES[p])]
			return {"name": str(WORKS[id].name), "text": "%s, %d done.%s" % [PLAQUE_NAMES[p], n, next], "model": str(WORKS[id].model), "how": "Finish one"}
		"deep":
			return DEEP[id]
		"ships":
			var h: Dictionary = g.db.hull(hull_of(id))
			return {"name": str(h.name), "text": "%s. %s" % [str(h.brand), str(h.desc)], "model": "vx_ship_" + id, "how": "Own one. %s" % ("New, ₢%s" % g.fmt(float(h.price)) if float(h.price) > 0.0 else "No shop sells it")}
		"ores":
			var r: Dictionary = g.db.res(int(id))
			return {"name": str(r.name), "text": "%s. %s." % [g.db.rarity_name(int(id)).capitalize(), "Money ore: it sells at any station" if g.db.is_money(int(id)) else "Used for crafting"],
				"model": "vx_mu_ore_" + id, "how": "Mine some"}
		"giants":
			if DEEP.has(id):
				var tales: Array = g.dhunts.heads().filter(func(h): return str(h.kind) == id)
				return {"name": g.dhunts.name_of(id), "text": g.dhunts.about_head(tales[0]) if not tales.is_empty() else "", "model": Giants.TROPHY + id, "how": str(DEEP[id].how)}
			var kd: Dictionary = Giants.FORMS[{"ray": "stone", "spotted": "spotted"}[id]] if id in ["ray", "spotted"] else Giants.KINDS[id]
			var tale := ""
			for h in g.giants.heads(true):
				if Giants.figure(h) == id:
					tale = "%s. %s" % [str(h.name), g.giants.about(h)]
			return {"name": str(kd.name), "text": tale, "model": Giants.TROPHY + id, "how": "Win a big hunt for one"}
		"outlaws":
			var o: Dictionary = Bosses.TABLE[id]
			var n: int = g.bosses.wins(id)
			return {"name": str(o.name), "text": "\"%s\" Beaten %s." % [str(o.line), "once" if n <= 1 else "%d times" % n], "model": "vx_pd_boss_" + id,
				"how": "Beat them. Their contract turns up once you have finished %d jobs on foot" % int(o.need)}
		"captains":
			return CAPTAINS[id].merged({"model": "vx_pd_boss_" + id, "how": "Win the last battle of the war against %s" % FLAGS[CAPTAINS[id].fac].replace("The ", "the ")})
		"relics":
			return RELICS[id]
		"oruun", "thessil":
			var gf: Dictionary = Kith.GIFTS[id]
			return {"name": str(gf.name), "text": str(gf.text), "model": str(gf.model), "how": "Earn the trust of the %s" % wing.capitalize()}
		"flags":
			return {"name": "%s: a flag" % FLAGS[id], "text": "Taken from the wreck of one of their motherships, the day you helped to bring her down.", "model": "vx_mu_flag_" + id,
				"how": "Fight on the side that destroys one of their motherships"}
		"specials":
			var it: Dictionary = Keepsakes.ITEMS[id]
			return {"name": str(it.name), "text": str(it.desc), "model": Keepsakes.MODEL + id, "how": "Sold at one great station and nowhere else"}
		"places":
			return PLACES[id]
		"cards":
			var p: Dictionary = Rivals.LIST[id]
			return {"name": str(p.name), "text": "%s. %s You won their card." % [str(p.job), str(p.about)], "model": "vx_mu_card_" + id, "how": "Beat them at Broadside"}
	return {}

func name_of(wing: String, id: String) -> String:
	return str(about(wing, id).get("name", id))

## "3 Dec 2026, Greenfall", or what is known of it.
func when(wing: String, id: String) -> String:
	var e: Dictionary = st().got.get("%s:%s" % [wing, id], {})
	if e.is_empty():
		return ""
	if int(e.t) <= 0:
		return "From before the museum kept records"
	var wi := int(e.get("wi", -1))
	return Giants.date(float(e.t)) + (", %s" % str(g.db.planets[wi].name) if wi >= 0 and wi < g.db.planets.size() else "")

# ------------------------------------------------------ how full it is, and pay

## 0..1: every wing counts the same.
func share() -> float:
	var sum := 0.0
	for w in wings():
		sum += wing_share(w)
	return sum / wings().size()

func wing_share(w: String) -> float:
	return minf(1.0, mine(w).size() / float(SHIP_PAY if w == "ships" else goal(w)))

func goal(w: String) -> int:
	return ids(w).size() - (STORY_ENDS - 1 if w in ["stories", "captains"] else 0)

## CR an hour of play.
func rate() -> float:
	return FULL_PAY * share() * (float(STEPS[size() - 1].pay) if size() > 0 else 1.0)

func till_room() -> float:
	return rate() * TILL_HOURS

func visitors() -> int:
	return roundi(lerpf(VISITORS[0], VISITORS[1] + 3 * mini(size(), 2), sqrt(share())))

func collect() -> float:
	var n := floorf(float(st().till))
	if n >= 1.0:
		st().till = float(st().till) - n
		g.earn(n)
	return n

func set_look(k: String) -> bool:
	if not LOOKS.has(k) or str(st().look) == k:
		return false
	st().look = k
	return true

## A few lines out of the guest book: [[line, who]]. They change with the days.
func guest_book(n := 4) -> Array:
	var lines: Array = []
	for k in BOOK:
		if k == "" and st().got.size() > 12:
			continue
		if k == "" or (has(k.get_slice(":", 0), k.get_slice(":", 1)) if ":" in k else not mine(k).is_empty()):
			lines.append_array(BOOK[k])
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(Time.get_unix_time_from_system()) / 86400, lines.size()])
	var out: Array = []
	while out.size() < n and not lines.is_empty():
		out.append([lines.pop_at(r.randi() % lines.size()), GUESTS[r.randi() % GUESTS.size()]])
	return out

# ------------------------------------------------------------- what is next

## The giant of space you still miss that Hedda could find you, or "".
func next_giant() -> String:
	for k in DEEP:
		if not has("giants", k) and not g.once.dead(k):
			return k
	return ""

## Why the curator can't send you after it now, or "".
func hunt_lock() -> String:
	var k := next_giant()
	if k == "":
		return "You have all of them"
	if not g.dhunts.unlocked():
		return "First kill a giant beast on a planet"
	var o: Dictionary = g.dhunts.active()
	if not o.is_empty():
		return "You are on this hunt already" if str(o.beast) == k else "Finish your other hunt in space first"
	if k in [str(g.dhunts.st().open.get("beast", "")), str(g.dhunts.st().other.get("beast", ""))]:
		return "The hunt is in your Contracts"
	return ""

func ask_hedda() -> bool:
	return hunt_lock() == "" and g.dhunts.call_for(next_giant())

## The shelf nearest to full: [its number, how many it still misses], [] when all are.
func next_shelf() -> Array:
	var best: Array = []
	for i in range(shelves().size()):
		var left: int = ids("ships:%d" % i).size() - mine("ships:%d" % i).size()
		if left > 0 and (best.is_empty() or left < int(best[1])):
			best = [i, left]
	return best

## The story you are furthest into and have not finished, or "".
func next_story() -> String:
	var best := ""
	for k in ids("stories"):
		if bool(tale(k).get("opened", false)) and not has("stories", k) and (best == "" or chapters(k)[0] > chapters(best)[0]):
			best = k
	return best
