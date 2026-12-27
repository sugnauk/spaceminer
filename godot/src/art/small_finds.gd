extends RefCounted
## Small finds: little scenes off to one side that have moved on a step each
## time you come back (a pot of earth, a shoot, a sapling, a tree in flower).
## Nobody mentions them and they do nothing. Static. Models: small_finds.py
## (vx_sf_KIND_STAGE). Which place has which is OF; an outpost draws one lot.
## Saves sites.back: {place: [times come back, play time of the last one]}.

const T := 24.0
const AGAIN := 600.0             # play-time s before coming back counts as another visit
const STAGES := [0, 1, 2, 2, 3]  # first visit, second, third ...
const KINDS := ["pot_a", "pot_b", "pot_c", "cat_a", "cat_b", "cat_c", "nest", "mend", "boat", "shrooms", "books", "knit", "bowl", "paint", "tea", "bike", "dog", "mouse", "egg", "fort"]
const OUTPOSTS := ["dog", "mend", "pot_a", "bike", "tea", "nest", "fort", "cat_c", "boat", "books", "shrooms", "pot_b"]
const HIVE := ["egg", "pot_c", "shrooms"]
const SOLID := Vector2(30, 14)
const OF := {
	"city_gibbet": ["cat_b", "knit"], "city_boreal": ["bowl", "knit"], "city_sovereign": ["boat", "nest"], "city_steadfast": ["mend", "mouse"],
	"city_lumen": ["pot_c", "paint"], "city_terminus": ["books", "cat_c"], "city_mercato": ["boat", "tea"], "city_warhall": ["dog", "fort"],
	"city_smeltmoor": ["tea", "pot_a"], "city_slagfall": ["bike", "nest"], "city_grindstone": ["shrooms", "mouse"], "city_keelhaven": ["boat", "cat_a"],
	"city_terra": ["books", "nest"], "city_prime": ["pot_b", "bike"], "city_tollgate": ["paint", "cat_a"], "city_lastshift": ["pot_a", "mend"],
	"city_hollowlight": ["fort", "mouse"], "city_vigil": ["dog", "books"], "city_crownmother": ["egg", "pot_c"], "city_resinhold": ["shrooms", "egg"],
	"city_glasswake": ["pot_c", "bowl"], "city_nestmoon": ["egg", "knit"], "city_maw": ["tea", "egg"], "city_waymark": ["bike", "cat_b"], "city_forgeheart": ["dog", "mend"],
	"concord_prime": ["books", "bowl"], "kepler": ["pot_a"], "ember": ["paint"], "glacier": ["knit"], "aurora": ["cat_c"], "eidolon": ["mouse"],
	"free_port": ["cat_a"], "highbank": ["bowl"], "clan_hold": ["dog"], "anvil": ["mend"], "cinder": ["pot_b"], "ironwake": ["boat"], "foundry": ["fort"],
	"vharr_hive": ["egg"], "keth": ["pot_c"], "silith": ["shrooms"], "broodfall": ["egg"], "vharr_gate": ["tea"],
	"haven": ["bike"], "crossroads": ["pot_c"], "narrows": ["books"], "abandoned_works": ["mend"], "pale_reach": ["shrooms"], "farwatch": ["nest"],
	"den": ["cat_b"], "lair:kitchens": ["mouse"], "lair:split": ["bike"], "lair:liner": ["bowl"],
	"ship:concord": ["pot_b"], "base:concord": ["books"], "ship:vharr": ["egg"], "base:vharr": ["shrooms"], "ship:rust": ["dog"], "base:rust": ["knit"],
}

static func of(place: String, hive := false) -> Array:
	if OF.has(place):
		return OF[place]
	if place.begins_with("outpost_"):
		var lot: Array = HIVE if hive else OUTPOSTS
		return [lot[absi(hash(place)) % lot.size()]]
	return []

## You are here: counts it if you have been away, and says how far things are.
static func stage(g, place: String) -> int:
	var st: Dictionary = g.sites.st()
	if not st.has("back"):
		st.back = {}
	var now := float(g.S.get("play_time", 0.0))
	var row: Array = st.back.get(place, [0, 0.0])
	if int(row[0]) == 0 or now - float(row[1]) > AGAIN or now < float(row[1]):
		row = [int(row[0]) + 1, now]
		st.back[place] = row
	return STAGES[clampi(int(row[0]) - 1, 0, STAGES.size() - 1)]

static func times(g, place: String) -> int:
	return int(g.sites.st().get("back", {}).get(place, [1])[0])

## Finds a quiet spot for each: a wall at its back, room to walk past in front.
## near: points on the streets (lamps). free: func(p, r) -> bool, nothing
## stands within r of p. Always the same spot in the same place.
static func seat(g, place: String, near: Array, free: Callable, hive := false) -> Array:
	var out: Array = []
	var kinds := of(place, hive)
	if kinds.is_empty() or near.is_empty():
		return out
	var s := stage(g, place)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(place)
	for k in kinds:
		var p := spot(rng, near, free, out)
		if p != Vector2.INF:
			out.append({"kind": k, "p": p, "stage": s})
	return out

## A quiet corner well away from those `taken` ({p}), or INF.
static func spot(rng: RandomNumberGenerator, near: Array, free: Callable, taken: Array) -> Vector2:
	for i in range(3000):
		var p: Vector2 = near[rng.randi() % near.size()] + Vector2(rng.randi_range(-8, 8), rng.randi_range(-8, 8)) * T
		p = (p / T).floor() * T + Vector2(0.5, 0.6) * T
		if taken.any(func(q): return p.distance_to(q.p) < 12.0 * T):
			continue
		if not (free.call(p, 15.0) and free.call(p + Vector2(-18, 0), 6.0) and free.call(p + Vector2(18, 0), 6.0)):
			continue
		if i < 2400 and free.call(p - Vector2(0, 1.5 * T), 8.0):
			continue             # out in the open
		if not (free.call(p + Vector2(0, 1.4 * T), 11.0) and free.call(p + Vector2(0, 2.4 * T), 11.0) and free.call(p + Vector2(0, 3.4 * T), 8.0)):
			continue
		return p
	return Vector2.INF

static func solid(a: Dictionary) -> Rect2:
	return Rect2((a.p as Vector2) - SOLID * 0.5, SOLID)

static func draw(v, list: Array, view: Rect2, lift: Callable):
	for a in list:
		if view.grow(70.0).has_point(a.p):
			v.put("vx_sf_%s_%d" % [a.kind, a.stage], a.p, 0.0, 1.0, Color(0, 0, 0, 1), lift.call(a.p), a.p.y)
