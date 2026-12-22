extends RefCounted
## Discoveries: seeded points of interest spread round each system's ring and
## the open space beyond it, so the larger flight area has things to find.
## Regions (galaxy redesign 3.3, regions.gd CONTENT) mix in their own kinds:
## Graveyard war wrecks, Crucible deposits, Veil hideouts, Gulf and Maelstrom
## rifts. Region kinds never appear outside their region.
## Positions come from the planet's seed (nothing to save); only the ids of
## the ones already found are stored, in w["pois_found"].
## Task 7.2: region kinds are hidden places. They stay off the minimap and
## the world view (shown()) until a scanner ping or a close pass finds them
## (galaxy/finds.gd, an intel "place" record).

var g
var cache := {}   # wi -> Array of poi dicts

const COUNT := 8
const PICK_R := 90.0          # fly this close to claim one
const NEAR_STATION := 0.4     # radians either side of the station kept clear
const KINDS := {
	"derelict": {"name": "Derelict hulk", "col": "#9fd3ff"},
	"cache": {"name": "Signal cache", "col": "#ffd27a"},
	"vein": {"name": "Rich vein", "col": "#c79bff"},
	# region-only kinds (regions.gd CONTENT)
	"warwreck": {"name": "War wreck", "col": "#ff9a6a"},
	"deposit": {"name": "Rich deposit", "col": "#e0a2ff"},
	"hideout": {"name": "Smuggler hideout", "col": "#7affc8"},
	"rift": {"name": "Void rift", "col": "#a8b8ff"},
}
const REGION_ONLY := ["warwreck", "deposit", "hideout", "rift"]
const REGION_FORCED := 2       # the first POIs of a region planet are always its own kinds
const REGION_SHARE := 0.5      # chance each later one is too
const RIFT_DATA := 1400.0      # scanner data a void rift logs

func _init(game):
	g = game

## The points of interest of a world, found or not.
func pois(wi: int) -> Array:
	if cache.has(wi):
		return cache[wi]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.db.planets[wi].seed) * 7919 + 17
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var out := float(rg.out)
	var lim: float = out + g.ship.BORDER_MARGIN
	var list: Array = []
	var reg: Dictionary = region_pois(wi)
	for k in range(COUNT):
		# spread evenly round the planet with jitter, skipping the station's arc
		var span := TAU - NEAR_STATION * 2.0
		var off := NEAR_STATION + span * (float(k) + rng.randf_range(0.15, 0.85)) / float(COUNT)
		var ang: float = g.rocks.base_angle() + off
		var outer := rng.randf() < 0.45
		var r: float
		if outer:
			r = rng.randf_range(out + 250.0, lim - 250.0)
		else:
			r = rng.randf_range(float(rg["in"]) + 40.0, out - 40.0)
		var roll := rng.randf()
		var kind := "derelict" if roll < 0.4 else ("cache" if roll < 0.75 else "vein")
		if not reg.is_empty() and (k < REGION_FORCED or rng.randf() < REGION_SHARE):
			kind = _weighted(reg, rng)
		list.append({"id": k, "kind": kind, "p": g.mothers.clear_spot(wi, (c + Vector2.from_angle(ang) * r).round()), "outer": outer})
	cache[wi] = list
	return list

## The region's point-of-interest weights at a world ({} outside regions).
func region_pois(wi: int) -> Dictionary:
	var R = g.get("regions")
	return R.content_of_planet(wi).get("pois", {}) if R != null else {}

static func _weighted(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in w:
		total += int(w[k])
	var roll := rng.randi_range(1, maxi(1, total))
	for k in w:
		roll -= int(w[k])
		if roll <= 0:
			return str(k)
	return str(w.keys()[0])

func found(wi: int) -> Array:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("pois_found"):
		w["pois_found"] = []
	return w.pois_found

func is_found(wi: int, id: int) -> bool:
	return found(wi).has(id)

func open(wi: int) -> Array:
	var res: Array = []
	for p in pois(wi):
		if not is_found(wi, int(p.id)):
			res.append(p)
	return res

## Open points you can see: ordinary ones always, hidden places once found.
func shown(wi: int) -> Array:
	var F = g.get("finds")
	if F == null:
		return open(wi)
	return open(wi).filter(func(p): return F.place_seen(wi, p))

## Credits a derelict is worth on this world.
func salvage_value(wi: int) -> float:
	return roundf(150.0 + 70.0 * g.db.rank(wi))

## Called every frame with the player's position.
func step(wi: int, pos: Vector2):
	if g.S.worlds[wi].get("stub", false):
		return
	var F = g.get("finds")
	if F != null:
		for p in open(wi):
			if F.hidden_kind(str(p.kind)) and pos.distance_to(p.p) < F.SIGHT_R and not F.place_seen(wi, p):
				F.reveal_places(wi, pos, F.SIGHT_R, "sighted")
				break
	for p in pois(wi):
		if pos.distance_to(p.p) < PICK_R and not is_found(wi, int(p.id)):
			claim(wi, p)

func claim(wi: int, p: Dictionary):
	found(wi).append(int(p.id))
	g.ffx.claimed(wi, p)
	if str(p.kind) in ["derelict", "warwreck"] and g.get("finds") != null:
		g.finds.on_salvage(wi)
	if g.get("goals") != null:
		g.goals.on_discovery(float(g.db.rank(wi)), p.p if wi == int(g.S.current) and not g.smoke else null)
	var w: Dictionary = g.S.worlds[wi]
	var pl: Dictionary = g.db.planets[wi]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pl.seed) + int(p.id) * 131
	var msg := ""
	match str(p.kind):
		"derelict":
			var v := salvage_value(wi)
			g.S.credits = float(g.S.credits) + v
			g.S.fuel = minf(g.fuel.cap(), float(g.S.fuel) + g.fuel.cap() * 0.25)
			msg = "Derelict salvaged: +%d cr and a quarter tank of fuel" % int(v)
		"cache":
			# the planet's rarest resource spills out around the cache
			var t := rarest(pl.resources)
			g.rocks.burst(w, p.p, t, 18 + int(g.db.rank(wi)) * 2, 60.0)
			msg = "Signal cache cracked: %s spilled out" % g.db.res(t).name
		"vein":
			var t := rarest(pl.resources)
			for i in range(5):
				var q: Vector2 = p.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 140.0)
				var size := rng.randf_range(26.0, 44.0)
				g.rocks.add_rock(w, q, size, t, -1, roundi(size / 2.0 + 8), wi, rng, true)
			g.rocks.rebuild(wi)
			msg = "Rich vein charted: five %s rocks" % g.db.res(t).name
		"warwreck":
			var v := roundf(salvage_value(wi) * 2.5)
			g.S.credits = float(g.S.credits) + v
			g.S.fuel = minf(g.fuel.cap(), float(g.S.fuel) + g.fuel.cap() * 0.25)
			msg = "War wreck picked over: +%d cr of ordnance and parts" % int(v)
			if rng.randf() < 0.3 and g.get("salvage") != null:
				var bp: String = g.salvage.grant_bp()
				if bp != "":
					msg += ", and a blueprint"
		"deposit":
			# a seam of the planet's two rarest ores, bigger than a vein
			var t := rarest(pl.resources)
			var t2 := second_rarest(pl.resources, t)
			for i in range(9):
				var q: Vector2 = p.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 200.0)
				var size := rng.randf_range(34.0, 56.0)
				var ty := t if i % 3 != 2 else t2
				g.rocks.add_rock(w, q, size, ty, -1, roundi(size / 2.0 + 10), wi, rng, true)
			g.rocks.rebuild(wi)
			msg = "Rich deposit charted: nine big %s rocks" % g.db.res(t).name
		"hideout":
			# a smuggler's stash the sensor fog hid from customs
			var v := roundf(salvage_value(wi) * 1.5)
			g.S.credits = float(g.S.credits) + v
			var t := rarest(pl.resources)
			g.rocks.burst(w, p.p, t, 12 + int(g.db.rank(wi)) * 2, 60.0)
			msg = "Smuggler hideout raided: +%d cr and a stash of %s" % [int(v), g.db.res(t).name]
		"rift":
			var ex = g.get("explore")
			var d: float = RIFT_DATA * (g.pay.found_mult() if g.get("pay") != null else 1.0)
			if ex != null:
				ex.st().data = float(ex.st().data) + d
			msg = "Void rift charted: %d of scanner data logged" % int(d)
	g.S.stats["discoveries"] = int(g.S.stats.get("discoveries", 0)) + 1
	g.notify(msg, Color(KINDS[p.kind].col))
	if not g.smoke:
		g.float_text(p.p, KINDS[p.kind].name.to_upper(), Color(KINDS[p.kind].col))

func rarest(list: Array) -> int:
	var best := int(list[0])
	for t in list:
		if g.db.rarity(int(t)) > g.db.rarity(best):
			best = int(t)
	return best

func second_rarest(list: Array, not_t: int) -> int:
	var best := -1
	for t in list:
		if int(t) != not_t and (best < 0 or g.db.rarity(int(t)) > g.db.rarity(best)):
			best = int(t)
	return best if best >= 0 else not_t

## World view: the name of each open point of interest in view, over its
## model (art/finds_fx.gd), or a pulsing beacon from too far out to see one.
func draw(d, wi: int):
	var ci = d.ci
	for p in shown(wi):
		if not d.visible(p.p, 60):
			continue
		var col := Color(KINDS[p.kind].col)
		if g.ffx.near():
			d.label(p.p + Vector2(0, -g.ffx.tall(str(p.kind))), KINDS[p.kind].name.to_upper(), col, 9)
			continue
		# sized in screen pixels so the beacon reads at any zoom
		var k := 1.0 / maxf(0.3, g.zoom)
		var s := (12.0 + sin(g.time * 3.0 + float(p.id)) * 2.5) * k
		var pts := PackedVector2Array([p.p + Vector2(0, -s), p.p + Vector2(s, 0), p.p + Vector2(0, s), p.p + Vector2(-s, 0), p.p + Vector2(0, -s)])
		ci.draw_polyline(pts, col, 2.0 * k)
		ci.draw_circle(p.p, 3.0 * k, col)
		var ping := fmod(g.time * 0.6 + float(p.id) * 0.13, 1.0)
		ci.draw_arc(p.p, s * (1.2 + ping * 2.5), 0, TAU, 32, Color(col, 0.5 * (1.0 - ping)), 1.5 * k)
		d.label(p.p + Vector2(0, -s - 8.0 * k), KINDS[p.kind].name.to_upper(), col, 12)
