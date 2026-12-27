extends RefCounted
## The museum at your home base, as a collection (g.museum). It keeps a record
## of the first time you flew, mined, beat, found or were given a thing, with
## the day and the place, whether you own the hall yet or not. The hall itself
## is stations/museum_hall.gd, its panels stations/museum_ui.gd.
##
##   st().got    {"<wing>:<id>": {t: unix time (0: before records were kept), wi}}
##   st().told   Hedda has rung about the ribs
##   st().name   what you called the leviathan, once it was whole
##   st().till   what visitors have paid and you have not collected
##   st().look   which of LOOKS the hall wears
##
## A new exhibit: a row in its wing's table, a way to tell you have it in
## _sweep() (or a call to add()), and a place for it in museum_hall.gd.
##
## The skeleton is the old one whose bones lead in to the Nebula leviathan
## (galaxy/deep/): the ribs come with the hall, and each living one you kill
## (careers/deep_hunts.gd) makes its cloud safe to bring a HAUL out of. Hunts
## from before you owned the hall count.

const Giants := preload("res://src/planets/giants/giants.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Kith := preload("res://src/factions/kith.gd")
const Rivals := preload("res://src/broadside/people.gd")

const COL := Color("#d6a03a")
const CURATOR := "Ambrose"
const SWEEP := 4.0                 # s between looks at what you own
const RAW := 32                    # raw ores come first in RES
const SHIP_ROOM := 30              # models the steps hold
const FULL_PAY := 24000.0          # CR an hour of play, with every wing full
const TILL_HOURS := 2.0            # and how long the till fills for
const VISITORS := [2, 11]          # with next to nothing on show, and with everything
const LOOKS := {"day": "Pale stone", "night": "Black stone and brass", "old": "Parquet and green"}

const WINGS := {"bones": "The leviathan", "deep": "From the giants of space", "ships": "Ships you have flown", "ores": "Raw ores", "giants": "Giant beasts",
	"relics": "Relics", "oruun": "Gifts of the Oruun", "thessil": "Gifts of the Thessil", "flags": "Flags of the war", "specials": "Station treasures", "cards": "Broadside rivals", "places": "Places you have been"}

## The skeleton's parts, in the order they come home.
const BONES := {
	"ribs": {"name": "Front ribs", "text": "A hauler wedged itself in a skeleton inside a cloud, and its crew cut their way out with these. A salvage yard sold them to the museum as scrap."},
	"back": {"name": "Rear ribs", "text": "Each pair is a little shorter than the last. A crew of four could sleep under the first."},
	"tail": {"name": "Tail", "text": "Its engine. One sweep moved it further than a small ship is long."},
	"fluke": {"name": "Fluke", "text": "Six thin bones that held a sail of skin. It steered with this, and it was gentle: none of them has ever been broken."},
	"neck": {"name": "Neck and shoulders", "text": "One rib here broke and healed. It lived for a long time afterwards."},
	"near_fin": {"name": "Left fin", "text": "There are five fingers inside it, like yours. A veil hung between them, and the cloud carried it."},
	"far_fin": {"name": "Right fin", "text": "Shorter than the left. It swam in slow circles all its life, always the same way round."},
	"jaw": {"name": "Jaw", "text": "The front teeth are worn flat. That takes a few hundred years."},
	"skull": {"name": "Skull", "text": "A mask of bone over nothing. People stop talking when they stand in front of it."},
	"antlers": {"name": "Antlers", "text": "Its lightning jumped from these. They still raise the hair on your arm, if you have hair."},
}
const GIVEN := "ribs"
const BEAST := "nebula"            # deep_hunts.gd BEASTS
const HAULS := [["back", "tail", "fluke"], ["neck", "near_fin", "far_fin"], ["jaw", "antlers", "skull"]]
## What the curator says before each.
const LEADS := ["The ribs belong to something as long as a station, and the rest of it is still in its cloud. A young one guards it. Kill that, and I can send a crane in for the tail end.",
	"The crane crew got out with everything behind the ribs. Then the lights came back under the cloud. One more like that and we have the fins.",
	"Only the head is left. It lies deepest, right where the living one sleeps. I have kept the front of the stage clear."]
const NAMES := ["Old Lantern", "Grandmother Cloud", "Slowtide", "The Long Swimmer", "Marrow"]
const CALLS := ["Hedda. I saw a picture of those ribs in your hall, pilot. That's no whale. It's a Nebula leviathan, an old one. They go home to one cloud to die, and the young ones move in. Talk to your curator: I can find you the rest.",
	"Hedda. Those ribs in your hall, pilot. You've flown past the rest of it. That's the old one from the cloud. Talk to your curator: we can fetch it home."]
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

const BOOK := {
	"": ["Large room. Good floor. I will come back when there is more in it.", "I liked the ribs. Where is the rest?"],
	"bones": ["I stood under the ribs and forgot why I came in.", "Somebody carried this home piece by piece. I carry crates, so I know."],
	"bones:skull": ["It looked at me. I know it has no eyes.", "I queued twice to see the head."],
	"bones:jaw": ["My cousin fits in the jaw. We measured with our own arms."],
	"ships": ["The small ships are all to one scale. I checked with a ruler. Thank you.", "I used to load one of these. It is nice to see it from above."],
	"ores": ["Every rock has a name plate. Very tidy.", "I have drilled most of these. They look better here."],
	"giants": ["The figure moved. It did not. It might have.", "I would like to meet the person who beat these. From a distance."],
	"relics": ["The core got warmer when I stood near it. I was flattered."],
	"oruun": ["The Oruun case hums. I hummed back."],
	"thessil": ["Something in the Thessil case is growing. Please water it."],
	"flags": ["That is a real war flag. There is a burn along one side."],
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
	return {"got": {}, "till": 0.0, "look": "day", "begun": false, "told": false, "name": ""}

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
		_call()
		st().till = minf(till_room(), float(st().till) + rate() * SWEEP / 3600.0)

## Bring the record up to date.
func look_round():
	_sweep(not bool(st().begun))
	st().begun = true

## Everything you can be seen to have. The first time, it has no dates.
func _sweep(quiet: bool):
	add("bones", GIVEN, -1, true)
	var hunts: Dictionary = g.dhunts.st().kills
	for k in DEEP:
		if int(hunts.get(k, 0)) > 0:
			add("deep", k, -1, quiet)
	for i in range(mini(int(hunts.get(BEAST, 0)), HAULS.size())):
		_haul(i, quiet)
	for i in g.S.hull_owned:
		if not g.purchases.rentals.is_rented(int(i)):
			add("ships", str(g.db.hull(int(i)).key), -1, quiet)
	for k in g.S.get("discovered", {}):
		if int(k) < RAW:
			add("ores", int(k), -1, quiet)
	for h in g.giants.heads() + g.dhunts.heads():
		if add("giants", str(h.kind), int(h.get("wi", 0)), true):
			st().got["giants:" + str(h.kind)].t = int(h.get("t", 0))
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

## Every id a wing can show, in the order it shows them.
func ids(wing: String) -> Array:
	match wing:
		"bones": return BONES.keys()
		"deep": return DEEP.keys()
		"ships": return g.db.data.HULLS.map(func(h): return str(h.key))
		"ores": return range(RAW).map(func(i): return str(i))
		"giants": return Giants.KINDS.keys() + DEEP.keys()
		"relics": return RELICS.keys()
		"oruun", "thessil": return GIFTS[wing]
		"flags": return FLAGS.keys()
		"specials": return SPECIALS
		"cards": return Rivals.LIST.keys()
		"places": return PLACES.keys()
	return []

func mine(wing: String) -> Array:
	return ids(wing).filter(func(k): return has(wing, k))

func hull_of(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].key) == key:
			return i
	return 0

## {name, text, model, how (to get it)}
func about(wing: String, id: String) -> Dictionary:
	match wing:
		"bones":
			return {"name": BONES[id].name, "text": BONES[id].text, "model": "vx_mu_bone_" + id, "how": "Kill the Nebula leviathan for Hedda, and its cloud is safe to bring bones out of"}
		"deep":
			return DEEP[id]
		"ships":
			var h: Dictionary = g.db.hull(hull_of(id))
			return {"name": str(h.name), "text": "%s. %s" % [str(h.brand), str(h.desc)], "model": "vx_ship_" + id, "how": "Own one"}
		"ores":
			var r: Dictionary = g.db.res(int(id))
			return {"name": str(r.name), "text": "%s. %s." % [g.db.rarity_name(int(id)).capitalize(), "Money ore: it sells at any station" if g.db.is_money(int(id)) else "Used for crafting"],
				"model": "vx_mu_ore_" + id, "how": "Mine some"}
		"giants":
			if DEEP.has(id):
				var tales: Array = g.dhunts.heads().filter(func(h): return str(h.kind) == id)
				return {"name": g.dhunts.name_of(id), "text": g.dhunts.about_head(tales[0]) if not tales.is_empty() else "", "model": Giants.TROPHY + id, "how": str(DEEP[id].how)}
			var kd: Dictionary = Giants.KINDS[id]
			var tale := ""
			for h in g.giants.heads():
				if str(h.kind) == id:
					tale = "%s. %s" % [str(h.name), g.giants.about(h)]
			return {"name": str(kd.name), "text": tale, "model": Giants.TROPHY + id, "how": "Win a big hunt for one"}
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
		return "Came with the hall" if wing == "bones" and id == GIVEN else "From before the museum kept records"
	var wi := int(e.get("wi", -1))
	return Giants.date(float(e.t)) + (", %s" % str(g.db.planets[wi].name) if wi >= 0 and wi < g.db.planets.size() else "")

# ------------------------------------------------------ how full it is, and pay

## 0..1: every wing counts the same.
func share() -> float:
	var sum := 0.0
	for w in WINGS:
		sum += wing_share(w)
	return sum / WINGS.size()

func wing_share(w: String) -> float:
	return minf(1.0, mine(w).size() / float(goal(w)))

func goal(w: String) -> int:
	return SHIP_ROOM if w == "ships" else ids(w).size()

## CR an hour of play.
func rate() -> float:
	return FULL_PAY * share()

func till_room() -> float:
	return rate() * TILL_HOURS

func visitors() -> int:
	return roundi(lerpf(VISITORS[0], VISITORS[1], sqrt(share())))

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
		if k == "" or (has(k.get_slice(":", 0), k.get_slice(":", 1)) if ":" in k else mine(k).size() > (1 if k == "bones" else 0)):
			lines.append_array(BOOK[k])
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(Time.get_unix_time_from_system()) / 86400, lines.size()])
	var out: Array = []
	while out.size() < n and not lines.is_empty():
		out.append([lines.pop_at(r.randi() % lines.size()), GUESTS[r.randi() % GUESTS.size()]])
	return out

# ------------------------------------------------------------- the leviathan

## Haul i comes home, all of it at once.
func _haul(i: int, quiet: bool):
	var fresh := false
	for k in HAULS[i]:
		fresh = add("bones", k, -1, quiet, false) or fresh
	if fresh and not quiet and open():
		g.notify("The leviathan is whole. %s has something to ask you" % CURATOR if whole() else "New in your museum: %d of the leviathan's bones" % HAULS[i].size(), COL)

## The haul still to come, or -1.
func next_haul() -> int:
	for i in range(HAULS.size()):
		if not has("bones", HAULS[i][0]):
			return i
	return -1

func whole() -> bool:
	return next_haul() < 0

## What the hall calls it.
func beast_name() -> String:
	return str(st().name) if str(st().name) != "" else "The leviathan"

func christen(name: String) -> bool:
	if not whole() or not NAMES.has(name):
		return false
	st().name = name
	return true

## Hedda knows whose ribs those are: she rings once, when you hunt for her in space.
func _call():
	if bool(st().told) or whole() or not g.dhunts.auto or not g.dhunts.unlocked() or not g.dhunts.can_ring():
		return
	st().told = true
	g.bhunts.say(CALLS[1 if int(g.dhunts.st().kills.get(BEAST, 0)) > 0 else 0])

## Why the curator can't send you after it now, or "".
func hunt_lock() -> String:
	if whole():
		return "The skeleton is complete"
	if not g.dhunts.unlocked():
		return "First kill a giant beast on a planet"
	var o: Dictionary = g.dhunts.active()
	if not o.is_empty():
		return "You are on this hunt already" if str(o.beast) == BEAST else "Finish your other hunt in space first"
	if str(g.dhunts.st().open.get("beast", "")) == BEAST:
		return "The hunt is in your Contracts"
	return ""

func ask_hedda() -> bool:
	return hunt_lock() == "" and g.dhunts.call_for(BEAST)
