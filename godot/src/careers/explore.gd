extends RefCounted
## Explorer career (rework milestone 8): charting, scanning and data.
##
##  * Charting replaces jump permits: any system on a lane from one you have
##    opened, and already on your map, can be jumped to; arriving charts it
##    and opens all its planets. The first visit pays exploration data.
##  * Scanner ping (key 8, ten-second cooldown): reveals signals at the
##    planet you are at. Signals are relic beacons, rare mineral fields,
##    colony surveys and lost probes. Fly close and hold position for five
##    seconds to resolve one.
##  * Data: charting, signals and colony ratings become exploration data in
##    your scanner memory. It sells at any station when you dock (research
##    platforms pay half again).
##  * Relics: a resolved relic beacon gives research points and sometimes a
##    gear blueprint. Rare fields mark their plot grade A for you.
##  * Colony ratings: every planet has a 1 to 5 star rating for settling,
##    learned by pinging there.
##
## State: S.explore (store). Signal positions are seeded per planet.

var g
var store_key := "explore"

const PING_COOL := 10.0
const RESOLVE_R := 150.0
const RESOLVE_TIME := 5.0
const SIGNALS := {
	"relic": {"name": "Concord relic beacon", "value": 2200.0, "col": Color("#ffd27a")},
	"field": {"name": "Rare mineral field", "value": 900.0, "col": Color("#7fd3ff")},
	"colony": {"name": "Colony survey site", "value": 700.0, "col": Color("#8fe07a")},
	"probe": {"name": "Lost probe", "value": 500.0, "col": Color("#c0c8d8")},
}
## Data values for the starter; payscale.found_mult raises them with the ship
const CHART_VALUE := 1200.0
const RATING_VALUE := 150.0
const RESEARCH_BONUS := 1.5

var rng := RandomNumberGenerator.new()
var ping_cd := 0.0
var ping_fx := 0.0
var resolve_t := 0.0
var resolve_id := ""
var cache := {}

func _init(game):
	g = game
	rng.seed = 97531

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"found": {}, "done": {}, "ratings": {}, "charted": {}, "data": 0.0, "sold": 0.0, "pings": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# --------------------------------------------------------------- charting

## Why you cannot jump to this planet yet ("" if charting allows it).
func chart_lock(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	if g.progress.system_open(si):
		return "Not charted"
	if wi != g.universe.station_planet(si):
		return "Chart the system first: jump to its first planet"
	if g.galaxy.known(si) < 1:
		return "Not on your map: chart a neighbouring system first"
	if not g.galaxy.reachable(si):
		return "No lane from a system you have opened"
	return ""

func chart(si: int) -> bool:
	if g.progress.system_open(si):
		return false
	g.S.permits[str(si)] = true
	g.galaxy.reveal(si, 2)
	st().charted[str(si)] = float(g.S.play_time)
	st().data = float(st().data) + CHART_VALUE * (1.0 + 0.1 * float(g.galaxy.sys(si).get("rank", 0))) * g.pay.found_mult()
	g.notify("Charted %s: exploration data logged" % str(g.galaxy.sys(si).name), Color("#7fd3ff"))
	if g.goals:
		g.goals.add_xp(250.0)
	g.bus.emit_event("scanned", {"by": "you", "wi": g.universe.station_planet(si), "charted": si})
	return true

# ---------------------------------------------------------------- signals

## Seeded signals at a planet: [{id, kind, p}]. More in wild space.
func signals(wi: int) -> Array:
	if cache.has(wi):
		return cache[wi]
	var r := RandomNumberGenerator.new()
	r.seed = wi * 4111 + 977
	var sec: String = g.universe.security_of_planet(wi)
	var n: int = r.randi_range(0, 1) + {"core": 0, "frontier": 1, "outer": 2}.get(sec, 1)
	var rg: Dictionary = g.rocks.ring(wi)
	var out: Array = []
	var kinds: Array = ["relic", "field", "colony", "probe", "probe", "field"]
	for i in range(n):
		var k: String = kinds[r.randi() % kinds.size()]
		var p: Vector2
		if k == "field":
			p = rg.c + Vector2.from_angle(r.randf() * TAU) * float(rg.r)
		else:
			p = rg.c + Vector2.from_angle(r.randf() * TAU) * (float(rg.out) + r.randf_range(200.0, 1100.0))
		out.append({"id": "%d:%d" % [wi, i], "kind": k, "p": p.round(), "wi": wi})
	cache[wi] = out
	return out

func found(id: String) -> bool:
	return st().found.has(id)

func done(id: String) -> bool:
	return st().done.has(id)

func rating(wi: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = wi * 313 + 5
	var base := r.randi_range(1, 4)
	if g.db.planets[wi].get("type", "") in ["terran", "ocean", "jungle"]:
		base += 1
	return clampi(base, 1, 5)

## Scanner ping: reveal this planet's signals and its colony rating.
func ping() -> int:
	if ping_cd > 0.0:
		return -1
	if g.get("travel_events") != null and g.travel_events.scan_blocked():
		g.notify("Scanner ping blocked: meteor storm static", Color("#ffb347"))
		return -1
	ping_cd = PING_COOL
	ping_fx = 1.0
	st().pings = int(st().pings) + 1
	var wi := int(g.S.current)
	var n := 0
	for s in signals(wi):
		if not found(str(s.id)):
			st().found[str(s.id)] = true
			n += 1
	if not st().ratings.has(str(wi)):
		st().ratings[str(wi)] = rating(wi)
		st().data = float(st().data) + RATING_VALUE * rating(wi) * g.pay.found_mult()
		g.notify("Colony rating for %s: %d of 5" % [str(g.db.planets[wi].name), rating(wi)], Color("#8fe07a"))
	g.notify("Scanner ping: %d new signal%s" % [n, "" if n == 1 else "s"] if n > 0 else "Scanner ping: nothing new here", Color("#7fd3ff"))
	g.bus.emit_event("scanned", {"by": "you", "wi": wi, "signals": n})
	return n

func resolve(s: Dictionary):
	var id := str(s.id)
	st().done[id] = true
	var d: Dictionary = SIGNALS[s.kind]
	st().data = float(st().data) + float(d.value) * g.pay.found_mult()
	var msg := "%s logged" % str(d.name)
	match str(s.kind):
		"relic":
			g.S.rp = float(g.S.rp) + 120.0
			msg += ": +120 RP"
			if rng.randf() < 0.35 and g.get("salvage") != null:
				g.salvage.grant_bp()
		"field":
			# the plot it sits in reads as grade A to you
			var k: int = g.claims.sector_at(int(s.wi), s.p)
			g.plots.st().surveyed[g.plots.key(int(s.wi), k)] = true
			msg += ": plot %d holds rich ore" % (k + 1)
	g.notify(msg, SIGNALS[s.kind].col)

func target() -> Dictionary:
	var wi := int(g.S.current)
	for s in signals(wi):
		if found(str(s.id)) and not done(str(s.id)) and (g.S.player as Vector2).distance_to(s.p) < RESOLVE_R:
			return s
	return {}

# ------------------------------------------------------------------- data

func data_value() -> float:
	return float(st().data)

func sell_data(mult := 1.0) -> float:
	var v := roundf(data_value() * mult)
	if v <= 0.0:
		return 0.0
	st().data = 0.0
	st().sold = float(st().sold) + v
	g.earn(v)
	g.notify("Exploration data sold: +%s CR" % g.fmt(v), Color("#ffd27a"))
	return v

func step(dt: float, docked: bool):
	ping_cd = maxf(0.0, ping_cd - dt)
	ping_fx = maxf(0.0, ping_fx - dt)
	if docked and data_value() > 0.0:
		sell_data(1.0)
	var site: Dictionary = g.universe.site_here()
	if not site.is_empty() and str(site.kind) == "research" and data_value() > 0.0:
		sell_data(RESEARCH_BONUS)
	var t := target()
	if t.is_empty():
		resolve_t = 0.0
		return
	if str(t.id) != resolve_id:
		resolve_id = str(t.id)
		resolve_t = 0.0
	resolve_t += dt
	if resolve_t >= RESOLVE_TIME:
		resolve_t = 0.0
		resolve(t)

func draw(dr, wi: int):
	var lw := 1.5 / maxf(0.25, g.zoom)
	if ping_fx > 0.0:
		dr.ci.draw_arc(g.S.player, (1.0 - ping_fx) * 1800.0, 0, TAU, 64, Color(0.5, 0.85, 1.0, ping_fx * 0.6), lw * 2.0)
	for s in signals(wi):
		if not found(str(s.id)) or done(str(s.id)) or not dr.visible(s.p, 60):
			continue
		var col: Color = SIGNALS[s.kind].col
		var pulse := 10.0 + 4.0 * sin(g.time * 3.0)
		dr.ci.draw_arc(s.p, pulse, 0, TAU, 16, col, lw)
		dr.ci.draw_arc(s.p, pulse * 2.2, 0, TAU, 24, Color(col, 0.35), lw)
		if resolve_id == str(s.id) and resolve_t > 0.0:
			dr.ci.draw_arc(s.p, 30.0, 0, TAU * resolve_t / RESOLVE_TIME, 24, col, lw * 2.0)
		if g.zoom > 0.3 or (g.S.player as Vector2).distance_to(s.p) < 800.0:
			dr.label(s.p + Vector2(0, -34), str(SIGNALS[s.kind].name).to_upper(), col, 8)

func hud_text() -> String:
	return ("DATA %s" % g.fmt(data_value())) if data_value() > 0.0 else ""

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Exploration", "Systems charted %d  //  signals resolved %d  //  data sold %s CR" % [s.charted.size(), s.done.size(), g.fmt(float(s.sold))]]
	if data_value() > 0.0:
		out.append("Scanner memory: %s CR of data (sells when you dock)" % g.fmt(data_value()))
	var best := -1
	for k in s.ratings:
		if best < 0 or int(s.ratings[k]) > int(s.ratings[str(best)]):
			best = int(k)
	if best >= 0:
		out.append("Best colony site: %s, %d of 5" % [str(g.db.planets[best].name), int(s.ratings[str(best)])])
	return out
