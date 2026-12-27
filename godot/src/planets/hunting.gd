extends RefCounted
## Hunting: what turns the wild animals of wildlife.gd into game. They can be
## shot, struck and blown up; the shy ones bolt, the stout ones turn and
## charge when hurt, and hunters (stalkers in packs, lone ravagers) come for
## you: they stalk in, crouch as a warning, spring, bite and circle off. Roll
## or step aside while they crouch.
##
## A dead animal lies where it fell and is searched like any body (sc.drops).
## A clean kill (a few shots, no explosives) keeps the hide whole and may give
## a prime one. Alphas are bigger and rarer and always carry a trophy.
## Materials are pack items (loadout.gd LOOT); recipes: tools/content.py
## CRAFT_HIDES.
##
## The four in beasts.gd (burrower, rimeclaw, mirejaw, razorwing) fight their
## own way. Hunters go for whoever is nearest, you or the site's holders, and
## the holders shoot back.
##
## Hunters live on wild sites, well away from your ship, and on Medium and
## harder jobs (JOBS) near the work, and in dens aboard derelicts and in
## asteroid caves (stations/site_beasts.gd). The hunt contract (ground.gd
## SURFACE_TYPES.hunt) keeps its terms in m.hunt: see terms().

const Biomes := preload("res://src/planets/biomes.gd")
const HitShape := preload("res://src/core/hit_shape.gd")
const Beasts := preload("res://src/planets/beasts.gd")
const HerdLife := preload("res://src/planets/herd_life.gd")
const CrateLoot := preload("res://src/onfoot/crate_loot.gd")
const T := 24.0

## name, health, temper, damage a hit, and the body: [item, least, most, chance]
const GAME := {
	"antler": ["Antler", 60.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["horn", 1, 1, 0.55], ["meat", 1, 2, 0.9]]],
	"loper": ["Loper", 50.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["meat", 1, 2, 0.9]]],
	"woolback": ["Woolback", 170.0, "stout", 20.0, [["pelt", 1, 2, 1.0], ["horn", 1, 2, 0.8], ["meat", 2, 3, 1.0]]],
	"tapir": ["Tapir", 85.0, "stout", 12.0, [["hide", 1, 2, 1.0], ["meat", 1, 3, 0.9]]],
	"hopper": ["Hopper", 16.0, "shy", 0.0, [["pelt", 1, 1, 0.6], ["meat", 1, 1, 0.8]]],
	"lizard": ["Sand lizard", 16.0, "shy", 0.0, [["hide", 1, 1, 0.6], ["gland", 1, 1, 0.25]]],
	"crab": ["Shore crab", 28.0, "stout", 7.0, [["chitin", 1, 1, 0.8], ["meat", 1, 1, 0.6]]],
	"beetle": ["Ironback beetle", 60.0, "stout", 9.0, [["chitin", 1, 2, 1.0], ["gland", 1, 1, 0.35]]],
	"snail": ["Shellback snail", 40.0, "shy", 0.0, [["chitin", 1, 1, 0.8], ["gland", 1, 1, 0.5], ["lumen", 1, 1, 0.12]]],
	"frog": ["Bog frog", 14.0, "shy", 0.0, [["gland", 1, 1, 0.55]]],
	"fox": ["Dusk fox", 22.0, "shy", 0.0, [["pelt", 1, 1, 0.85]]],
	"waddler": ["Waddler", 20.0, "shy", 0.0, [["pelt", 1, 1, 0.7], ["meat", 1, 1, 0.5]]],
	"hedgehog": ["Hedgehog", 10.0, "shy", 0.0, [["pelt", 1, 1, 0.4], ["meat", 1, 1, 0.4]]],
	"squirrel": ["Squirrel", 8.0, "shy", 0.0, [["pelt", 1, 1, 0.4], ["meat", 1, 1, 0.3]]],
	"raccoon": ["Raccoon", 18.0, "shy", 0.0, [["pelt", 1, 1, 0.7]]],
	"meerkat": ["Meerkat", 10.0, "shy", 0.0, [["pelt", 1, 1, 0.4]]],
	"tortoise": ["Tortoise", 45.0, "shy", 0.0, [["chitin", 1, 1, 0.8], ["meat", 1, 1, 0.6]]],
	"turtle": ["Turtle", 50.0, "shy", 0.0, [["chitin", 1, 1, 0.8], ["meat", 1, 1, 0.8]]],
	"ibex": ["Ibex", 60.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["horn", 1, 2, 0.7], ["meat", 1, 2, 0.9]]],
	"monkey": ["Monkey", 20.0, "shy", 0.0, [["pelt", 1, 1, 0.5]]],
	"pangolin": ["Pangolin", 40.0, "shy", 0.0, [["chitin", 1, 2, 0.9]]],
	"salamander": ["Glow salamander", 12.0, "shy", 0.0, [["gland", 1, 1, 0.5], ["lumen", 1, 1, 0.08]]],
	"pillbug": ["Pill bug", 18.0, "shy", 0.0, [["chitin", 1, 1, 0.6]]],
	"capybara": ["Capybara", 50.0, "shy", 0.0, [["hide", 1, 1, 0.9], ["meat", 1, 2, 0.9]]],
	"otter": ["Otter", 22.0, "shy", 0.0, [["pelt", 1, 1, 0.8]]],
	"duck": ["Duck", 8.0, "shy", 0.0, [["meat", 1, 1, 0.8]]],
	"heron": ["Heron", 14.0, "shy", 0.0, [["meat", 1, 1, 0.6]]],
	"flamingo": ["Flamingo", 14.0, "shy", 0.0, [["meat", 1, 1, 0.6]]],
	"bird": ["Bird", 6.0, "shy", 0.0, [["meat", 1, 1, 0.5]]],
	"rat": ["Rat", 6.0, "shy", 0.0, [["meat", 1, 1, 0.2]]],
	"cat": ["Cat", 16.0, "shy", 0.0, [["pelt", 1, 1, 0.3]]],
	"dog": ["Dog", 30.0, "shy", 0.0, [["pelt", 1, 1, 0.3]]],
	"terrier": ["Terrier", 18.0, "shy", 0.0, [["pelt", 1, 1, 0.3]]],
	"ox": ["Pack ox", 170.0, "shy", 0.0, [["hide", 1, 2, 1.0], ["horn", 1, 2, 0.8], ["meat", 2, 3, 1.0]]],
	"hen": ["Hen", 6.0, "shy", 0.0, [["meat", 1, 1, 0.9]]],
	"goat": ["Goat", 45.0, "shy", 0.0, [["hide", 1, 1, 0.9], ["horn", 1, 1, 0.4], ["meat", 1, 2, 0.9]]],
	"pig": ["Pig", 60.0, "shy", 0.0, [["hide", 1, 1, 0.7], ["meat", 2, 3, 1.0]]],
	"piglet": ["Piglet", 14.0, "shy", 0.0, [["meat", 1, 1, 0.9]]],
	"stalker": ["Stalker", 80.0, "hunter", 15.0, [["pelt", 1, 2, 1.0], ["horn", 1, 2, 0.7], ["gland", 1, 1, 0.3]]],
	"ravager": ["Ravager", 260.0, "hunter", 24.0, [["chitin", 2, 3, 1.0], ["horn", 2, 3, 1.0], ["gland", 1, 2, 0.8], ["lumen", 1, 1, 0.15]]],
	"burrower": ["Burrower", 250.0, "hunter", 25.0, [["scute", 1, 2, 1.0], ["horn", 1, 3, 0.9], ["gland", 1, 2, 0.6]]],
	"rimeclaw": ["Rimeclaw", 260.0, "hunter", 23.0, [["rimepelt", 1, 2, 1.0], ["horn", 1, 3, 0.9], ["meat", 2, 3, 0.8]]],
	"mirejaw": ["Mirejaw", 240.0, "hunter", 26.0, [["barkhide", 1, 2, 1.0], ["horn", 1, 2, 0.8], ["meat", 2, 3, 0.8]]],
	"razorwing": ["Razorwing", 150.0, "hunter", 22.0, [["wingskin", 1, 2, 1.0], ["horn", 1, 2, 0.7], ["gland", 1, 1, 0.4]]]}
const ON_BACK := ["crab", "beetle", "snail", "tortoise", "turtle", "pillbug"]      # these die on their backs; the rest on either side
const HIDES := ["hide", "pelt", "chitin", "scute", "rimepelt", "barkhide", "wingskin"]
## The hunter of each biome: [animal, skin] (none on the beach). Alphas wear
## their own skin.
const HUNTERS := {
	"meadow": ["stalker", ""], "woodland": ["stalker", ""], "savanna": ["razorwing", ""], "marsh": ["mirejaw", ""], "jungle": ["mirejaw", ""], "oasis": ["stalker", ""],
	"snowfield": ["rimeclaw", ""], "taiga": ["stalker", "_v2"], "tundra": ["rimeclaw", ""],
	"desert": ["burrower", ""], "badlands": ["burrower", ""], "ironwood": ["razorwing", ""], "ashland": ["razorwing", ""], "emberwood": ["ravager", ""], "fungal": ["ravager", ""],
	"mire": ["mirejaw", ""], "crystal": ["ravager", ""], "glowwild": ["ravager", ""], "barrens": ["ravager", ""], "hollows": ["ravager", ""]}
const ALPHA_SKIN := {"stalker": "_v3", "ravager": "_v2", "burrower": "_v2", "rimeclaw": "_v2", "mirejaw": "_v2", "razorwing": "_v2"}
const NAMES := ["Old Grist", "Split Ear", "The Widow", "Longtooth", "Ash Mother", "Gravel", "Pale Tom", "The Tithe", "Red Marrow", "Hush"]

const ROAM_ODDS := 0.5           # a wild site has hunters about
const ALPHA_ODDS := 0.12         # ... and one is an alpha; also a herd's bull
const JOBS := ["salvage", "rescue", "clear", "bounty", "survey"]      # planet contracts they can turn up on
const JOB_TIER := 2
const JOB_ODDS := [0.0, 0.0, 0.45, 0.6, 0.65, 0.7]      # by tier
const FOE_NOTICE := 170.0        # how near they notice the site's own people
const FOE_BITE := 1.4            # they go through soldiers faster than through you
const NOTICE := 235.0            # a hunter spots you this near (weather and dark shorten it)
const GIVE_UP := 540.0
const REACH := {"stalker": 78.0, "ravager": 92.0}
const WIND := 0.5                # s it crouches before it springs: your warning
const LEAP_T := 0.32
const LEAP_V := 300.0
const MAD_T := 7.0               # s a stout animal keeps after you once hurt
const CLEAN := 4                 # shots or fewer for a clean kill (more for the big ones)
const MAX_BODIES := 16
const DRIVEN := 0.4              # health at which a "drive" hunt's quarry gives up and runs

var sc
var fauna
var rng := RandomNumberGenerator.new()
var terms := {}                  # the running hunt's m.hunt, or {}
var warned := {}
var beasts                       # beasts.gd

## A den aboard a station or in an asteroid (stations/site_beasts.gd) brings
## its own animals: stocked = false.
func _init(f, stocked := true):
	fauna = f
	sc = f.sc
	beasts = Beasts.new(self)
	if not stocked:
		rng.seed = f.rng.seed ^ 0x6a11
		return
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x6a11 ^ (int(sc.g.sites.st().visits.get(str(sc.site.get("key", "")), 0)) * 7919)
	for a in fauna.beasts:
		arm(a)
	if sc.giant_job():
		pass                      # it has the place to itself (giants/giant_hunt.gd)
	elif str(sc.contract.get("type", "")) == "hunt":
		terms = sc.contract.hunt
		_stock()
	elif int(sc.contract.get("beasts", 0)) > 0:
		_pack(int(sc.contract.beasts))       # a story's landing (story.gd land_contract)
	elif int(sc.contract.get("wild", 0)) > 0:
		_pack(int(sc.contract.wild), false, "", true)       # ... among the people who hold it
	elif works() and rng.randf() < float(JOB_ODDS[sc.tier_n()]):
		_pack((2 if sc.tier_n() == 2 else 3) if _hunter()[0] == "stalker" else 1 + (1 if sc.tier_n() >= 5 else 0), false, "", true)
	elif sc.contract.is_empty() and bool(sc.site.get("wild", false)):
		if rng.randf() < ROAM_ODDS:
			_pack(3 if _hunter()[0] == "stalker" else 1, rng.randf() < ALPHA_ODDS)
		var big: Array = fauna.beasts.filter(func(a): return a.has("hp") and float(a.max) >= 50.0 and a.temper != "hunter")
		if not big.is_empty() and rng.randf() < ALPHA_ODDS * 2.0:
			crown(big[rng.randi() % big.size()])

## A job hard enough, in country wild enough, for something to come hunting.
func works() -> bool:
	return str(sc.contract.get("type", "")) in JOBS and sc.tier_n() >= JOB_TIER and not sc.contract.has("story_job") and _hunter()[0] != ""

## Give an animal its health and temper.
func arm(a: Dictionary):
	if not GAME.has(a.kind):
		return
	var gm: Array = GAME[a.kind]
	var k: float = 1.0 + 0.22 * float(sc.tier_n() - 1)
	a.merge({"hp": gm[1] * k, "max": gm[1] * k, "temper": gm[2], "dmg": gm[3] * (1.0 + 0.12 * float(sc.tier_n() - 1)), "name": gm[0], "st": "calm", "t": 0.0, "cd": 0.0, "mad": 0.0,
		"hits": 0, "blast": false, "alpha": false, "flash": 0.0, "dash": Vector2.ZERO, "bit": false}, true)

## The animals people keep can be killed too, where weapons are free. What
## they are called and what they were doing stays theirs.
func arm_kept(a: Dictionary):
	var own := a.duplicate()
	arm(a)
	a.merge(own, true)
	a["kept"] = true

## Everything here that can be hit: the wild ones, and those people keep.
func game() -> Array:
	var kept = sc.get("pets")
	return fauna.beasts if kept == null else fauna.beasts + kept.list.filter(func(a): return a.has("hp") and bool(a.in))

## The pack's alpha, or a herd's old bull.
func crown(a: Dictionary, nm := ""):
	a.alpha = true
	a.k *= 1.3
	a.hp *= 2.0
	a.max = a.hp
	a.dmg *= 1.35
	if a.temper == "shy":
		a.temper = "stout"
		a.dmg = 14.0
	if ALPHA_SKIN.has(a.kind):
		a.nm = "vx_an_" + a.kind + ALPHA_SKIN[a.kind]
		a.last = a.nm
	a.name = nm if nm != "" else "Alpha " + str(a.name).to_lower()

func _hunter() -> Array:
	return HUNTERS.get(Biomes.key_of(sc.site), ["", ""])

## Hunters at a den well away from your ship.
func _pack(n: int, alpha := false, nm := "", at_work := false) -> Array:
	var h := _hunter()
	return _herd(h[0], h[1], n, 560.0 if not at_work else 330.0, alpha, nm, at_work) if h[0] != "" else []

func _herd(kind: String, skin: String, n: int, clear: float, alpha := false, nm := "", at_work := false) -> Array:
	var home: Vector2 = fauna._spot(clear)
	if at_work:                                  # of a few dens, the one nearest the job
		for i in range(7):
			var q: Vector2 = fauna._spot(clear)
			if q != Vector2.ZERO and q.distance_to(sc.map.focus) > 150.0 and (home == Vector2.ZERO or q.distance_to(sc.map.focus) < home.distance_to(sc.map.focus)):
				home = q
	if home == Vector2.ZERO:
		home = fauna._spot(clear * 0.5)
	if home == Vector2.ZERO:
		home = sc.clear_spot(sc.map.focus)
	var out: Array = []
	for i in range(n):
		fauna._add(kind, skin, home, 50.0)
		var a: Dictionary = fauna.beasts[-1]
		arm(a)
		if alpha and i == 0:
			crown(a, nm)
		out.append(a)
	return out

# ---------------------------------------------------------------- contracts

## The terms of a hunt at a site: {mode, kind, ...}. "alpha": kill the named
## one. "drive": hurt it until it runs for good (story.gd). "cull": kill n of the pack. "hides": carry n of an item back.
static func terms_for(site: Dictionary, tier: int, r: RandomNumberGenerator) -> Dictionary:
	var h: Array = HUNTERS.get(Biomes.key_of(site), ["", ""])
	var modes: Array = ["alpha", "cull", "hides"] if h[0] != "" else ["hides"]
	match str(modes[r.randi() % modes.size()]):
		"alpha":
			return {"mode": "alpha", "kind": h[0], "name": NAMES[r.randi() % NAMES.size()]}
		"cull":
			return {"mode": "cull", "kind": h[0], "n": (3 + tier) if h[0] == "stalker" else (2 + tier / 2), "got": 0}
	var herds: Array = Biomes.of(site).herds.filter(func(e): return float(GAME[str(e[0]).trim_suffix("_v2")][4][0][3]) >= 0.6 and GAME[str(e[0]).trim_suffix("_v2")][4][0][0] in HIDES)
	if herds.is_empty():
		return {"mode": "alpha", "kind": h[0], "name": NAMES[r.randi() % NAMES.size()]} if h[0] != "" else {}
	var kind := str(herds[r.randi() % herds.size()][0])
	return {"mode": "hides", "kind": kind, "item": GAME[kind.trim_suffix("_v2")][4][0][0], "n": 3 + mini(tier, 4)}

static func title(kind: String) -> String:
	return str(GAME[kind.trim_suffix("_v2")][0]).to_lower()

static func brief(h: Dictionary, place: String, body: String, item: String) -> String:
	match str(h.mode):
		"alpha":
			return "%s, a %s, has driven everyone off %s on %s. Track it down and kill it" % [h.name, title(h.kind), place, body]
		"cull":
			return "%s have taken over %s on %s. Kill %d so people can go back to work" % [title(h.kind).capitalize() + "s", place, body, int(h.n)]
	return "An outfitter wants %d x %s from the %ss at %s on %s. Use few shots and no explosives: they spoil the hide" % [int(h.n), item.to_lower(), title(h.kind), place, body]

func _stock():
	var pre: Array = fauna.beasts.filter(func(a): return a.kind == str(terms.kind).trim_suffix("_v2"))
	match str(terms.mode):
		"alpha", "drive":
			if not bool(terms.get("done", false)):
				var q: Array
				if str(terms.kind) == _hunter()[0]:
					q = _pack(1 + (sc.tier_n() if terms.kind == "stalker" else 0), true, str(terms.name))
				else:
					q = _herd(str(terms.kind), "", 1, 560.0, true, str(terms.name))      # a stranger to this country
				var big: Dictionary = q[0]
				big.max *= float(terms.get("weak", 1.0))      # poisoned bait: a story's choice
				big.hp = big.max
				if int(terms.get("pack", 0)) > 0:
					_pack(int(terms.pack))
		"cull":
			var left := int(terms.n) - int(terms.got)
			while left > 0:
				left -= maxi(1, _pack(mini(left, 3 if terms.kind == "stalker" else 1)).size())
		"hides":
			var short := int(terms.n) + 3 - pre.size()
			while short > 0:
				var kind := str(terms.kind)
				short -= maxi(1, _herd(kind.trim_suffix("_v2"), "_v2" if kind.ends_with("_v2") else "", mini(short, 4), 240.0).size())

func quarry() -> Array:
	return fauna.beasts.filter(func(a): return a.has("hp") and a.kind == str(terms.kind).trim_suffix("_v2") and (not terms.mode in ["alpha", "drive"] or a.alpha))

## Done yet? Also keeps the objective marker on the nearest of them.
func check() -> bool:
	match str(terms.mode):
		"alpha", "drive":
			if bool(terms.get("done", false)):
				return true
		"cull":
			if int(terms.got) >= int(terms.n):
				return true
		"hides":
			if sc.g.loadout.pack_count(str(terms.item)) >= int(terms.n):
				return true
	var best := INF
	for a in quarry():
		var d: float = a.p.distance_to(sc.player.p)
		if d < best:
			best = d
			sc.objective.p = a.p
	return false

func text() -> String:
	var d: Vector2 = sc.objective.p - sc.player.p
	var way := "%d m %s" % [int(d.length() / 10.0), ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][posmod(roundi(d.angle() / (PI / 4)), 8)]]
	match str(terms.mode):
		"alpha":
			return "Hunt %s: %s" % [terms.name, way]
		"drive":
			var q := quarry()
			var hp: float = float(q[0].hp) / float(q[0].max) if not q.is_empty() else 1.0
			return "Drive %s off, don't kill it: %s%s" % [terms.name, way, "  (%d%% of its nerve left)" % int(100.0 * clampf((hp - DRIVEN) / (1.0 - DRIVEN), 0.0, 1.0)) if hp < 1.0 else ""]
		"cull":
			return "%ss killed: %d of %d. Nearest: %s" % [title(terms.kind).capitalize(), int(terms.got), int(terms.n), way]
	return "%s in your pack: %d of %d. Nearest %s: %s" % [sc.g.loadout.item_name(str(terms.item)), sc.g.loadout.pack_count(str(terms.item)), int(terms.n), title(terms.kind), way]

## The outfitter's hides leave your pack as you lift off. False if you are
## short after all.
func hand_over() -> bool:
	if str(terms.get("mode", "")) != "hides":
		return true
	if sc.g.loadout.pack_count(str(terms.item)) < int(terms.n):
		return false
	sc.g.loadout.pack_take(str(terms.item), int(terms.n))
	return true

# ------------------------------------------------------------------ hitting

func reach(a: Dictionary) -> float:
	return float(fauna.SPEC[a.kind][6]) * a.k + 6.0

## How far its body reaches towards a point (reach() is how close it has to be to bite).
func wide(a: Dictionary, to: Vector2) -> float:
	var h := HitShape.beast(a, reach(a))
	return maxf(reach(a), HitShape.edge(h[1], h[2], to - (a.p as Vector2)))

## Where you see it is where you hit it: up in the air or on a boulder it is
## drawn further up the screen.
func _shape(a: Dictionary) -> Array:
	var h := HitShape.beast(a, reach(a))
	if a.kind != "razorwing" and float(a.z) > sc.GUN_H:
		h[0] -= Vector2(0, (float(a.z) - sc.GUN_H) * sc.vox.view_tan)
	return h

func on_line(p: Vector2, q: Vector2) -> Dictionary:
	var best := INF
	var out := {}
	for a in game():
		if a.has("hp") and not Beasts.safe(a) and a.p.distance_squared_to(p) < best and HitShape.on_line(_shape(a), p, q):
			best = a.p.distance_squared_to(p)
			out = a
	return out

## A shot of yours crossing from p to q this frame.
func shot(b: Dictionary, q: Vector2):
	fauna.swat(b.p, q, 7.0)
	var a := on_line(b.p, q)
	if a.is_empty() or (b.get("wild", []) as Array).any(func(o): return is_same(o, a)):
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	sc.acts.splash(a.p - dir * (wide(a, a.p - dir) - 8.0), dir.angle(), sc.GUN_H)
	if float(b.get("knock", 0.0)) > 0.0 and float(a.max) < 120.0:
		a.p = sc.move(a.p, dir * float(b.knock), float(fauna.SPEC[a.kind][6]))
	hurt(a, float(b.dmg), b.get("from", sc.player.p))
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [a]
	else:
		b.life = -1.0

func swing(r: float, arc: float, dmg: float) -> bool:
	var hit := false
	fauna.swat(sc.player.p, sc.player.p + sc.aim.normalized() * r, 9.0)
	for a in game().duplicate():
		if not a.has("hp") or Beasts.safe(a):
			continue
		var d: Vector2 = a.p - sc.player.p
		if d.length() < r + wide(a, sc.player.p) and absf(angle_difference(sc.aim.angle(), d.angle())) < arc:
			hit = true
			hurt(a, dmg, sc.player.p)
	return hit

func blast(p: Vector2, r: float, dmg: float):
	fauna.swat(p, p, r)
	for a in game().duplicate():
		if a.has("hp") and a.p.distance_to(p) < r and sc.los(p, a.p) and not (Beasts.safe(a) and a.kind == "razorwing"):
			a.blast = true
			hurt(a, dmg * (0.4 if Beasts.safe(a) else 1.0) * (1.0 - 0.6 * a.p.distance_to(p) / r), p)

## One of the site's own people shot from p to q: did it hit a beast?
func grazed(b: Dictionary, q: Vector2) -> bool:
	var a := on_line(b.p, q)
	if a.is_empty() or a.st == "calm" or a.temper != "hunter":
		return false
	hurt(a, float(b.dmg) * 1.5, b.p - (b.v as Vector2).normalized() * 80.0, false)
	return true

func hurt(a: Dictionary, dmg: float, from: Vector2, mine := true):
	if mine:
		a.hits += 1
	a.hp -= dmg
	a.flash = 1.0
	sc.acts.chips(a.p, (a.p - from).normalized(), 2, 10.0, "vx_act_spark", 0.5)
	if a.st == "leave":
		a.hp = maxf(1.0, a.hp)
		return
	if a.alpha and str(terms.get("mode", "")) == "drive" and a.hp < a.max * DRIVEN:
		a.hp = maxf(1.0, a.hp)
		terms.done = true
		_leave(a)
		sc.g.notify("%s has had enough. It's running for the high ground" % str(a.name), Color("#8fe07a"))
		return
	if a.hp <= 0.0:
		_die(a, from)
		return
	sc.g.audio.play("beast_hurt" if a.temper != "hunter" else "beast_growl", Vector2.ZERO, -6.0)
	if a.has("kept"):
		sc.pets.bolt(a, from)
		return
	match a.temper:
		"hunter":
			for b in fauna.beasts:                  # the pack hears it
				if b.has("hp") and b.temper == "hunter" and b.st == "calm" and b.p.distance_to(a.p) < 420.0:
					_rouse(b)
		"stout":
			_vex(a, MAD_T, 0.4)
			if fauna.get("life") != null:
				for b in fauna.life.herd(a):        # and so do the others of its herd
					if b.p.distance_to(a.p) < 170.0 and float(b.mad) <= 0.0:
						_vex(b, MAD_T * 0.6, rng.randf_range(0.5, 1.3))

func _vex(a: Dictionary, secs: float, wait: float):
	a.mad = secs
	if a.st == "calm":
		a.st = "hunt"
		a.cd = wait

## It runs from you and is gone once out of sight.
func _leave(a: Dictionary, wait := 0.0):
	a.st = "leave"
	a.t = 14.0
	a.look = wait
	a.z = 0.0
	sc.g.audio.play("beast_roar", Vector2.ZERO, -3.0)

## A named hunter shows itself, looks you over and goes.
func visit(nm: String):
	var p: Vector2 = sc.player.p
	var at := Vector2.ZERO
	for k in range(24):
		var q: Vector2 = p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(190.0, 250.0)
		if fauna._ok(q, 14.0):
			at = q
			break
	if at == Vector2.ZERO:
		return
	fauna._add("ravager", "", at, 1.0)
	var a: Dictionary = fauna.beasts[-1]
	arm(a)
	crown(a, nm)
	a.face = (p - (a.p as Vector2)).angle()
	_leave(a, 3.2)
	sc.g.notify("%s is watching you" % nm, Color("#ff8a4a"))

func _rouse(a: Dictionary):
	a.st = "hunt"                 # (it runs once, `fled`; the next time is to the end)
	a.cd = rng.randf_range(0.1, 0.9)
	sc.g.audio.play("beast_growl", Vector2.ZERO, -4.0)
	if not warned.has(a.kind) and sc.player.p.distance_to(a.p) < GIVE_UP:
		warned[a.kind] = true
		sc.g.notify(str(Beasts.WARN.get(a.kind, "Something is hunting you. Slide aside when it crouches")), Color("#ff8a4a"))
	if a.kind in Beasts.KINDS:
		beasts.roused(a)

func _die(a: Dictionary, from: Vector2):
	fauna.beasts = fauna.beasts.filter(func(o): return not is_same(o, a))
	if a.has("kept"):
		sc.pets.gone(a)
	if fauna.has_method("lost"):
		fauna.lost(a)
	sc.g.audio.play("beast_hurt", Vector2.ZERO)
	sc.acts.smoke(a.p, 4.0, 0.7, true)
	lay_down(a)
	if fauna.get("life") != null and not a.has("kept"):
		fauna.life.lost(a)
	var stats: Dictionary = sc.g.S.stats
	stats["hunted"] = int(stats.get("hunted", 0)) + 1
	if a.alpha:
		stats["alphas"] = int(stats.get("alphas", 0)) + 1
		sc.g.notify("%s is dead. Take its trophy" % str(a.name), Color("#ffcf4a"))
	if terms.is_empty() or a.kind != str(terms.kind).trim_suffix("_v2"):
		return
	if terms.mode == "cull":
		terms.got = int(terms.got) + 1
	elif terms.mode == "alpha" and a.alpha:
		terms.done = true

## Its body lies where it fell, to be searched.
func lay_down(a: Dictionary, hint := ""):
	var clean := is_clean(a)
	var at: Vector2 = a.p if a.has("kept") else fauna.shore(a.p)
	var kept := a.has("kept")
	sc.drops.append({"p": at, "items": CrateLoot.cover(body(a)), "kind": "body", "name": a.name, "hint": hint if hint != "" else ("A clean kill: the hide is whole." if clean else "The blast tore the hide up." if a.blast else "Too many holes for a good hide.") if a.kind not in ["frog"] else "Not much of it.",
		"who": a.name if kept or a.alpha and not str(a.name).begins_with("Alpha") else "the " + str(a.name).to_lower(),
		"an": {"nm": a.nm + ("_d2" if cos(a.face) < 0.0 and not a.kind in ON_BACK else "_d") + str(a.get("wear", "")), "live": a.nm + str(a.get("wear", "")), "face": a.face, "k": a.k * (float(sc.pets.KINDS[a.kind][7]) if kept else 1.0), "t0": sc.t, "alpha": a.alpha}})
	var spent: Array = sc.drops.filter(func(d): return d.has("an") and (d.items as Array).is_empty())
	if spent.size() > MAX_BODIES:
		sc.drops.erase(spent[0])

func is_clean(a: Dictionary) -> bool:
	return not a.blast and int(a.hits) <= CLEAN + int(float(a.max) / 60.0)

## What the body gives.
func body(a: Dictionary) -> Array:
	var its: Array = []
	var clean := is_clean(a)
	var whole := 0
	for e in GAME[a.kind][4]:
		if rng.randf() >= float(e[3]):
			continue
		var n := rng.randi_range(int(e[1]), int(e[2])) + (1 if a.alpha else 0)
		if e[0] in HIDES:
			n = maxi(1, n / 2) if a.blast else n + (1 if clean and n > 1 else 0)
			whole = n
		its.append({"k": e[0], "n": n})
	if a.alpha:
		its.append({"k": "trophy", "n": 1})
		its.append({"k": "prime", "n": 2 if clean else 1})
	elif whole > 0 and not a.blast and rng.randf() < (0.1 + 0.02 * sc.tier_n() if clean else 0.02) * (2.0 if a.temper == "hunter" else 1.0):
		its.append({"k": "prime", "n": 1})
	return its

# ----------------------------------------------------------------- fighting

## Moves a beast that is after you. False leaves it to wildlife.gd.
func step(a: Dictionary, dt: float) -> bool:
	if not a.has("hp"):
		return false
	a.flash = maxf(0.0, a.flash - dt * 6.0)
	a.cd -= dt
	if a.temper == "shy":
		return false
	var off: bool = sc.dead or sc.get("pfly") != null or sc.leaving
	var tg := {"p": sc.player.p} if not off else {}
	if a.temper == "hunter":
		tg = prey(a, off)
		off = tg.is_empty()
	var tp: Vector2 = tg.get("p", sc.player.p)
	var d: Vector2 = tp - a.p
	var far := d.length()
	var own: bool = a.kind in Beasts.KINDS
	if a.st == "calm":
		var near: float = Beasts.LURK if a.kind == "mirejaw" else (NOTICE * sc.see_mult() * sc.g.runs.scent() * (HerdLife.BLIND if str(a.get("act", "")) == "eat" else 1.0) if not tg.has("who") else FOE_NOTICE)
		if a.temper == "hunter" and not off and far < near and sc.los(a.p, tp):
			_rouse(a)
		return own and beasts.rest(a, dt)
	if a.temper == "hunter" and a.st == "hunt" and not off and far < GIVE_UP and fauna.has_method("stalk") and fauna.stalk(a, tp, dt):
		return true                              # round the corners of a station to you
	if own and a.st != "leave":
		if a.st == "hunt":
			if off or far > GIVE_UP:
				_calm(a)
				return true
			if not a.alpha and a.hp < a.max * 0.2 and not a.get("fled", false):
				a.fled = true
				a.st = "flee"
				a.t = 4.0
		beasts.step(a, tg, dt)
		return true
	a.head = false
	a.going = false
	match a.st:
		"leave":
			if a.look > 0.0:
				a.look -= dt
				a.head = true
				a.face = rotate_toward(a.face, d.angle(), dt * 5.0)
				return true
			a.t -= dt
			_go(a, -d.normalized(), float(fauna.SPEC[a.kind][1]) * 1.3, dt)
			if a.t <= 0.0 or (far > 200.0 and not sc.visible_at(a.p, 60.0)):
				fauna.beasts = fauna.beasts.filter(func(o): return not is_same(o, a))
		"hunt":
			a.mad -= dt
			if off or (a.temper == "stout" and a.mad <= 0.0) or (a.temper == "hunter" and far > GIVE_UP):
				_calm(a)
				return true
			if not a.alpha and a.hp < a.max * 0.25 and not a.get("fled", false):
				a.fled = true
				a.st = "flee"
				a.t = 4.0
				return true
			var to := d.normalized()
			if far < float(REACH.get(a.kind, 52.0)) and a.cd <= 0.0 and sc.los(a.p, tp):
				a.st = "wind"
				a.t = WIND
				return true
			if a.cd > 0.0 and far < 150.0:           # circles while it gets its breath back
				to = to.rotated(a.turn * 1.45) if far > 80.0 else to.rotated(a.turn * 2.2)
			_go(a, to, float(fauna.SPEC[a.kind][1]) * (0.9 if a.cd <= 0.0 else 0.6), dt)
		"wind":
			a.head = true
			a.t -= dt
			a.face = rotate_toward(a.face, d.angle(), dt * 9.0)
			if a.t <= 0.0:
				a.st = "leap"
				a.t = LEAP_T
				a.dash = d.normalized()
				a.bit = false
				a.head = false
				sc.g.audio.play("beast_roar", Vector2.ZERO, -5.0)
		"leap":
			a.t -= dt
			a.z = maxf(0.0, sin(PI * clampf(a.t / LEAP_T, 0.0, 1.0))) * 9.0
			_go(a, a.dash, LEAP_V, dt)
			if not a.bit and tp.distance_to(a.p) < reach(a) + 9.0:
				a.bit = true
				if tg.has("who"):
					_maim(a, tg, 1.0)
				elif not sc.rolls.dodged():
					sc.g.audio.play("beast_bite", Vector2.ZERO)
					sc.hurt_player(float(a.dmg), a.p, true)
			if a.t <= 0.0:
				a.z = 0.0
				a.st = "hunt"
				a.cd = rng.randf_range(1.2, 2.0)
				a.turn = -a.turn
		"flee":
			a.t -= dt
			_go(a, -d.normalized(), float(fauna.SPEC[a.kind][1]), dt)
			if a.t <= 0.0:
				_calm(a)
	return true

## Who a hunter goes for: the nearest of you, your crew and the site's own
## people. {} = nobody. "who": the body when it isn't you; "foe" if hostile.
func prey(a: Dictionary, off: bool) -> Dictionary:
	var best := INF
	var out := {}
	if not off:
		best = a.p.distance_to(sc.player.p)
		out = {"p": sc.player.p}
	for e in sc.enemies:
		if not e.dead and not e.get("surrendered", false) and not str(e.get("role", "")) in ["drone", "turret"]:
			var l: float = a.p.distance_to(e.p)
			if l < best and l < FOE_NOTICE * 1.6:
				best = l
				out = {"p": e.p, "who": e, "foe": true}
	for c in sc.allies:
		if not c.down and a.p.distance_to(c.p) < best:
			best = a.p.distance_to(c.p)
			out = {"p": c.p, "who": c}
	return out

func _maim(a: Dictionary, tg: Dictionary, k: float):
	if tg.has("foe"):
		sc.hurt_enemy(tg.who, float(a.dmg) * k * FOE_BITE, a.p, true, false)
	else:
		sc.hurt_ally(tg.who, float(a.dmg) * k, a.p)

## One blow of a beast's on everybody within r of p, in front of it when arc
## is under PI (facing: which way that is).
func maul(a: Dictionary, p: Vector2, r: float, k: float, arc := PI, facing := 0.0) -> bool:
	var hit := false
	var there := func(q: Vector2) -> bool:
		var d: Vector2 = q - p
		return d.length() < r * sqrt(a.k) + 6.0 and (arc >= PI or d.length() < 8.0 or absf(angle_difference(facing, d.angle())) < arc)
	if not sc.dead and there.call(sc.player.p) and not sc.rolls.dodged():
		sc.hurt_player(float(a.dmg) * k, a.p, true)
		hit = true
	for e in sc.enemies:
		if not e.dead and there.call(e.p):
			_maim(a, {"who": e, "foe": true}, k)
			hit = true
	for c in sc.allies:
		if not c.down and there.call(c.p):
			_maim(a, {"who": c}, k)
			hit = true
	return hit

func _calm(a: Dictionary):
	a.st = "calm"
	a.erase("fr")
	a.deep = false
	if a.kind != "razorwing":
		a.z = 0.0
	a.home = a.p
	a.to = a.p
	a.wait = rng.randf_range(1.0, 3.0)

## One step that way, or round whatever is there.
func _go(a: Dictionary, dir: Vector2, pace: float, dt: float):
	for turn in [0.0, 0.8, 1.6]:
		var np: Vector2 = sc._move(a.p, dir.rotated(turn * a.turn) * pace * dt, float(fauna.SPEC[a.kind][6]))
		var went := np.distance_to(a.p)
		if went > pace * dt * 0.4:
			a.going = true
			a.walk += went / float(fauna.SPEC[a.kind][3])
			a.face = rotate_toward(a.face, (np - a.p).angle() + (PI / 2 if a.kind == "crab" else 0.0), dt * 9.0)
			a.p = np
			return
	a.turn = -a.turn

# ------------------------------------------------------------------ drawing

static func draw_body(s, v, d: Dictionary, lit: bool):
	var an: Dictionary = d.an
	var gz: float = s.ground_lift(d.p)
	var fresh: float = clampf((s.t - an.t0) / 0.16, 0.0, 1.0)
	v.put(an.nm if fresh >= 1.0 else an.live, d.p, an.face, an.k, Color(0, 0, 0.1 if lit else 0.0, 1), gz + sin(fresh * PI) * 5.0, d.p.y - 2.0)
	if not (d.items as Array).is_empty():
		v.add_light(d.p, gz + 12.0, 46.0 if an.alpha else 34.0, Color(1.0, 0.75, 0.3), 0.7 if an.alpha else 0.4)

## Health over the ones you have hurt, a name over alphas near you.
func bars(ci: CanvasItem, vt: float):
	beasts.fx(ci, vt)
	for a in game():
		if a.has("hp") and (a.hp < a.max or (a.alpha and a.st != "calm")) and not a.get("deep", false) and sc.visible_at(a.p, 20.0):
			var w := 20.0 * clampf(a.k * float(fauna.SPEC[a.kind][6]) / 8.0, 0.7, 2.0)
			var top: Vector2 = a.p + Vector2(-w * 0.5, -(30.0 * a.k + 10.0 + a.z + sc.ground_lift(a.p)) * vt - 6.0)
			ci.draw_rect(Rect2(top, Vector2(w, 2.5)), Color(0, 0, 0, 0.6))
			ci.draw_rect(Rect2(top, Vector2(w * a.hp / a.max, 2.5)), Color(1.0, 0.72, 0.25) if a.alpha else Color(1.0, 0.45, 0.2))
