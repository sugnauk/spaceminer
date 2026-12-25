extends RefCounted
## The museum at your home base, as a collection (g.museum). It keeps a record
## of the first time you flew, mined, beat, found or were given a thing, with
## the day and the place, whether you own the hall yet or not. The hall itself
## is stations/museum_hall.gd, its panels stations/museum_ui.gd.
##
##   st().got    {"<wing>:<id>": {t: unix time (0: before records were kept), wi}}
##   st().dig    the bone the curator last sent you for (contract type "dig",
##               planets/dig.gd); bring() puts it on the stage
##   st().till   what visitors have paid and you have not collected
##   st().look   which of LOOKS the hall wears
##
## A new exhibit: a row in its wing's table, a way to tell you have it in
## _sweep() (or a call to add()), and a place for it in museum_hall.gd.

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

const WINGS := {"bones": "The leviathan", "fossils": "Small fossils", "ships": "Ships you have flown", "ores": "Raw ores", "giants": "Giant beasts",
	"relics": "Relics", "oruun": "Gifts of the Oruun", "thessil": "Gifts of the Thessil", "flags": "Flags of the war", "specials": "Station treasures", "cards": "Broadside rivals"}

## The skeleton's parts, in the order you can be sent for them. The ribs came
## with the hall. land: the country it lies in (planets/biomes.gd), lead: what
## the curator tells you.
const BONES := {
	"ribs": {"name": "Rib cage", "text": "Thirteen pairs, the longest taller than a loader robot. They were in a crate in the hall when you bought it, with no label. Everything else on this stage was found because of them."},
	"neck": {"name": "Neck", "land": ["badlands", "savanna", "meadow"], "lead": "A road crew cut through a hill and found a row of round stones as wide as wheels. I think they are not stones.",
		"text": "Nine neck bones that lock together. It could not turn its head far, so it turned all of itself."},
	"tail": {"name": "Tail", "land": ["beach", "marsh", "mire", "oasis"], "lead": "When the water is low, something like a fence shows in the mud. Nobody there remembers building a fence.",
		"text": "Its engine. One sweep would push it further than a small ship is long."},
	"near_paddle": {"name": "Left front paddle", "land": ["desert", "badlands"], "lead": "A survey drone photographed a hand in the sand. The hand is four metres long.",
		"text": "There are five fingers inside it, like yours. Long ago its family walked on land, and then went back."},
	"hips": {"name": "Hips and hind paddles", "land": ["jungle", "woodland", "fungal"], "lead": "The trees grow in a ring in one spot, and the roots will not go into the middle. Bone does that.",
		"text": "It steered with these. One is thicker than the other: a break that healed, so it lived for years afterwards."},
	"far_paddle": {"name": "Right front paddle", "land": ["snowfield", "taiga", "tundra"], "lead": "The ice moved last winter and left something dark near the surface. It has the shape of the paddle we have, turned round.",
		"text": "Found frozen. There were scratches on the last finger from the teeth of something smaller that came later."},
	"jaw": {"name": "Jaw", "land": ["barrens", "hollows", "crystal"], "lead": "Pilots use a white arch on bare rock as a landmark. I asked for a close picture. The arch has teeth.",
		"text": "It opens wide enough to take a shuttle. The teeth at the front are worn flat, so it was old."},
	"tail_tip": {"name": "Tip of the tail", "land": ["ashland", "emberwood", "ironwood"], "lead": "A thin line of small bones, going into cooled lava. This is the part collectors usually miss.",
		"text": "Forty bones, the last no bigger than your thumb. The curator counted them twice."},
	"skull": {"name": "Skull", "land": ["glowwild", "crystal", "desert", "badlands"], "lead": "I kept this one back until I was sure. I know where the head is, and animals sleep on top of it.",
		"text": "Twelve tonnes. The holes behind the eyes held the muscles that closed the jaw. People stop talking when they stand in front of it."},
}
const GIVEN := "ribs"
## What the other pits of a dig may hold.
const FOSSILS := {
	"shell": {"name": "Coiled shell", "model": "vx_mu_fossil_shell", "text": "It lived in the last room of the spiral and built a bigger one each year."},
	"tooth": {"name": "Hunter's tooth", "model": "vx_mu_fossil_tooth", "text": "Longer than a hand, with an edge like a saw. Whatever lost it grew another."},
	"fern": {"name": "Fern in stone", "model": "vx_mu_fossil_fern", "text": "One leaf that fell in quiet mud. You can still count the veins."},
}
const RELICS := {
	"first": {"name": "Living core", "model": "vx_sf_relic_core", "text": "From the first relic you recovered. It is warm, and gets warmer when somebody stands close.", "how": "Recover a relic"},
	"third": {"name": "Singing spire", "model": "vx_sf_relic_spire", "text": "It hums one low note. Nobody has found out what it is waiting for.", "how": "Recover three relics"},
	"helm": {"name": "First Hands helm", "model": "vx_hands_helm", "text": "A Clan salvager's helm. The first hands on a wreck own it, and they wear this to say so.", "how": "Learn the Clans' law of first hands"},
}
const GIFTS := {"oruun": ["glimmer", "cutter", "chorus"], "thessil": ["sprig", "bloom", "graft"]}
const FLAGS := {"concord": "The Concord", "rust": "The Rustbanner Clans", "vharr": "The Vharr Swarm"}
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
	"fossils": ["The fern is my favourite. It did nothing, and it lasted."],
}
const GUESTS := ["Porter 12, Ring Docks", "A lift operator, Aurora", "Unit 7, retired tug", "Window cleaner, Spires", "Two sorting robots, sharing a pen", "A tram, by radio",
	"Baker's assistant, Haven", "Dock crane 4, Ember", "A very old vending machine", "School group, 9 units"]

var g
var store_key := "museum"
var _t := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"got": {}, "dig": "", "till": 0.0, "look": "day", "begun": false}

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
func add(wing: String, id, wi := -1, quiet := false) -> bool:
	var key := "%s:%s" % [wing, id]
	if st().got.has(key):
		return false
	st().got[key] = {"t": 0 if quiet else int(Time.get_unix_time_from_system()), "wi": wi if wi >= 0 or quiet else int(g.S.current)}
	if not quiet and open():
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
	add("bones", GIVEN, -1, true)
	for i in g.S.hull_owned:
		if not g.purchases.rentals.is_rented(int(i)):
			add("ships", str(g.db.hull(int(i)).key), -1, quiet)
	for k in g.S.get("discovered", {}):
		if int(k) < RAW:
			add("ores", int(k), -1, quiet)
	for h in g.giants.heads():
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

# ------------------------------------------------------------- the exhibits

## Every id a wing can show, in the order it shows them.
func ids(wing: String) -> Array:
	match wing:
		"bones": return BONES.keys()
		"fossils": return FOSSILS.keys()
		"ships": return g.db.data.HULLS.map(func(h): return str(h.key))
		"ores": return range(RAW).map(func(i): return str(i))
		"giants": return Giants.KINDS.keys()
		"relics": return RELICS.keys()
		"oruun", "thessil": return GIFTS[wing]
		"flags": return FLAGS.keys()
		"specials": return SPECIALS
		"cards": return Rivals.LIST.keys()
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
			return {"name": BONES[id].name, "text": BONES[id].text, "model": "vx_mu_bone_" + id, "how": "Ask %s at the desk where to dig" % CURATOR}
		"fossils":
			return FOSSILS[id].merged({"how": "Dig in the other pits when you look for a bone"})
		"ships":
			var h: Dictionary = g.db.hull(hull_of(id))
			return {"name": str(h.name), "text": "%s. %s" % [str(h.brand), str(h.desc)], "model": "vx_ship_" + id, "how": "Own one"}
		"ores":
			var r: Dictionary = g.db.res(int(id))
			return {"name": str(r.name), "text": "%s. %s." % [g.db.rarity_name(int(id)).capitalize(), "Money ore: it sells at any station" if g.db.is_money(int(id)) else "Used for crafting"],
				"model": "vx_mu_ore_" + id, "how": "Mine some"}
		"giants":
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
		return "Came with the hall" if wing == "bones" else "From before the museum kept records"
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

# ------------------------------------------------------------------ the digs

## The next bone to look for: the skull comes last.
func next_bone() -> String:
	for k in BONES:
		if k != GIVEN and not has("bones", k):
			return k
	return ""

## The dig you are on, or {}.
func digging() -> Dictionary:
	var m: Dictionary = g.ground.active()
	return m if m.has("dig") else {}

## Wild ground of the right country, as near to your base as there is.
func place(k: String) -> Dictionary:
	var best := {}
	var bd := INF
	var si: int = g.home.base_si()
	for x in range(g.db.systems.size()):
		if x != si and g.galaxy.jump_lock(x) != "":
			continue
		for s in g.sites.sites_in_system(x):
			if not bool(s.get("wild", false)) or s.get("story", false) or not g.progress.planet_open(g.sites.planet_of(s)):
				continue
			var d: float = g.legacy.jumps_to(si, x) + 0.01 * (hash([k, str(s.key)]) % 50)
			if not Giants.Biomes.key_of(s) in BONES[k].land:
				d += 100.0
			if d < bd:
				bd = d
				best = s
	return best

## The contract for bone k: {} when there is nowhere to dig.
func make(k: String) -> Dictionary:
	var s := place(k)
	if s.is_empty():
		return {}
	var gr = g.ground
	var tier := mini(gr.top_tier(), 1 + mine("bones").size() / 3)
	gr.st().seq = int(gr.st().seq) + 1
	return {"id": "g%d" % int(gr.st().seq), "type": "dig", "from": "museum", "illegal": false, "foe": str(s.get("foe", "")) if str(s.get("foe", "")) != "" else "bandit", "tier": tier,
		"seed": hash([k, str(s.key)]) & 0x7fffffff, "wi": g.sites.planet_of(s), "site": str(s.name), "site_key": str(s.key), "reward": gr.surface_pay(tier, 0.7), "quiet": true,
		"name": "Dig: %s" % str(BONES[k].name).to_lower(), "desc": "%s Land at %s on %s, find it and dig it out." % [str(BONES[k].lead), str(s.name), g.sites.body_name(s)],
		"dig": {"bone": k}}

## Why the curator can't send you now, or "".
func dig_lock() -> String:
	if next_bone() == "":
		return "The skeleton is complete"
	if not digging().is_empty():
		return "You are on this dig already"
	if not g.ground.active().is_empty():
		return "Finish your other job on foot first"
	return ""

func start_dig() -> bool:
	if dig_lock() != "":
		return false
	var m := make(next_bone())
	if m.is_empty() or not g.ground.give(m):
		return false
	st().dig = str(m.dig.bone)
	return true

## Back in orbit with it (onfoot/ground.gd complete()).
func bring(m: Dictionary):
	st().dig = ""
	add("bones", str(m.dig.bone), int(m.wi))
	if next_bone() == "":
		g.notify("The leviathan is whole. Go and see it.", COL)
