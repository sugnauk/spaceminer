extends RefCounted
## Explorer career (rework milestone 8): charting, scanning and data.
##
##  * Charting: there are no jump permits. Any system with a lane route
##    through systems on your map can be jumped to; arriving charts it and
##    opens all its planets. The first visit pays exploration data.
##  * Scanner ping (v0.81, ping key, ten-second cooldown): a pulse that
##    sweeps out PING_RANGE from your ship. Signals inside it show up; ones
##    near the edge come back as faint contacts, a circle of doubt that
##    shrinks each time you ping from closer, until within LOCK_R the
##    contact locks and shows what it is. Signals out of range stay hidden,
##    so you fly round the planet pinging to find them all.
##  * Signals: relic beacons, rare mineral fields, colony surveys, lost
##    probes, anomalies and deep-space derelicts. Fly through a locked
##    signal to scan it. A locked derelict is a hulk you scrape with the
##    salvage beam (salvage.gd); finding it logs data and stripping it logs
##    more.
##  * Hidden caves: a ping close to a planet sweeps its surface and finds
##    the cave sites on it. Until then they can't be landed at (landing.gd).
##  * Data: charting, signals, cave surveys and colony ratings become
##    exploration data in your scanner memory. It sells at any station when
##    you dock (research platforms pay half again).
##  * Relics: a resolved relic beacon pays credits and sometimes a
##    gear blueprint. Rare fields mark their plot grade A for you.
##  * Colony ratings: every planet has a 1 to 5 star rating for settling,
##    learned by pinging there.
##
## State: S.explore (store). Signal positions are seeded per planet.
## found[id] = true once a contact is seen; fix[id] is its doubt radius
## (0 or missing = locked).

var g
var store_key := "explore"

const PING_COOL := 10.0
const PING_RANGE := 3000.0        # the pulse reaches this far
const LOCK_R := 900.0             # contacts this close lock at once
const DOUBT := 0.22               # doubt radius per unit of distance beyond that
const RESOLVE_R := 80.0           # fly this close through a locked signal to scan it
const CAVE_R := 2400.0            # ping this close to a landing corridor to sweep the surface
const CAVE_VALUE := 650.0
const DERELICT_FOUND := 400.0     # data for pinning down a derelict
const Energy := preload("res://src/art/energy.gd")
const SIGNALS := {
	"relic": {"name": "Concord relic beacon", "value": 2200.0, "col": Color("#ffd27a")},
	"field": {"name": "Rare mineral field", "value": 900.0, "col": Color("#7fd3ff")},
	"colony": {"name": "Colony survey site", "value": 700.0, "col": Color("#8fe07a")},
	"probe": {"name": "Lost probe", "value": 500.0, "col": Color("#c0c8d8")},
	"anomaly": {"name": "Anomaly", "value": 1600.0, "col": Color("#c79bff")},
	"derelict": {"name": "Deep-space derelict", "value": 900.0, "col": Color("#ffb070")},
}
const ANOMALIES := ["Gravity lens", "Ion bloom", "Dark-matter wake", "Magnetar echo", "Cold plasma knot", "Tachyon shear"]
## Data values for the starter; payscale.found_mult raises them with the ship
const CHART_VALUE := 1200.0
const RATING_VALUE := 150.0
const RESEARCH_BONUS := 1.5

var rng := RandomNumberGenerator.new()
var ping_cd := 0.0
var ping_fx := 0.0
var ping_at := Vector2.ZERO
var cache := {}

func _init(game):
	g = game
	rng.seed = 97531

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"found": {}, "fix": {}, "done": {}, "ratings": {}, "charted": {}, "caves": {}, "data": 0.0, "sold": 0.0, "pings": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.has("fix"):
		s.fix = {}
	if not s.has("caves"):
		s.caves = {}
	return s

# --------------------------------------------------------------- charting

## Why you cannot jump to this planet ("" if you can). No permits: only a
## known lane route is needed; jumping in charts the system.
func chart_lock(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	if si == g.db.system_of(int(g.S.current)):
		return ""
	return g.galaxy.jump_lock(si)

func chart(si: int) -> bool:
	if g.progress.system_open(si):
		return false
	g.progress.open_system(si)
	g.galaxy.reveal(si, 2, "charting")
	st().charted[str(si)] = float(g.S.play_time)
	st().data = float(st().data) + CHART_VALUE * (1.0 + 0.1 * float(g.galaxy.sys(si).get("rank", 0))) * g.pay.found_mult()
	g.notify("Charted %s: exploration data logged" % str(g.galaxy.sys(si).name), Color("#7fd3ff"))
	g.bus.emit_event("scanned", {"by": "you", "wi": g.universe.station_planet(si), "charted": si})
	return true

# ---------------------------------------------------------------- signals

## Seeded signals at a planet: [{id, kind, p, wi, name}]. More in wild space.
func signals(wi: int) -> Array:
	if cache.has(wi):
		return cache[wi]
	var r := RandomNumberGenerator.new()
	r.seed = wi * 4111 + 977
	var sec: String = g.universe.security_of_planet(wi)
	var n: int = r.randi_range(1, 2) + {"core": 0, "frontier": 1, "outer": 2}.get(sec, 1)
	var rg: Dictionary = g.rocks.ring(wi)
	var out: Array = []
	var kinds: Array = ["relic", "field", "colony", "probe", "anomaly", "derelict", "field", "anomaly", "derelict", "probe"]
	# regions (galaxy redesign 3.3) add signals and lean the mix their way
	var reg: Dictionary = g.regions.content_of_planet(wi) if g.get("regions") != null else {}
	n += int(reg.get("extra", 0))
	for rk in reg.get("signals", []):
		kinds.append(str(rk))
		kinds.append(str(rk))
	var mult := float(reg.get("sig_mult", 1.0))
	for i in range(n):
		var k: String = kinds[r.randi() % kinds.size()]
		var p: Vector2
		if k == "field":
			p = rg.c + Vector2.from_angle(r.randf() * TAU) * float(rg.r)
		else:
			p = g.mothers.clear_spot(wi, rg.c + Vector2.from_angle(r.randf() * TAU) * (float(rg.out) + r.randf_range(200.0, 1100.0)))
		var nm := str(SIGNALS[k].name)
		if k == "anomaly":
			nm = str(ANOMALIES[r.randi() % ANOMALIES.size()])
		var sg := {"id": "%d:%d" % [wi, i], "kind": k, "p": p.round(), "wi": wi, "name": nm}
		if mult != 1.0:
			sg["mult"] = mult
		out.append(sg)
	cache[wi] = out
	return out

func signal_of(id: String) -> Dictionary:
	var wi := int(id.split(":")[0])
	for s in signals(wi):
		if str(s.id) == id:
			return s
	return {}

func found(id: String) -> bool:
	return st().found.has(id)

## Doubt radius of a contact (0 = locked: exact position and kind known).
func doubt(id: String) -> float:
	return float(st().fix.get(id, 0.0))

func locked(id: String) -> bool:
	return found(id) and doubt(id) <= 0.0

func done(id: String) -> bool:
	return st().done.has(id)

## Where a faint contact seems to be: the true spot nudged, seeded per
## contact and doubt, so it stays put until you ping again from closer.
func seen_at(s: Dictionary) -> Vector2:
	var d := doubt(str(s.id))
	if d <= 0.0:
		return s.p
	var r := RandomNumberGenerator.new()
	r.seed = hash(str(s.id)) + int(d)
	return s.p + Vector2.from_angle(r.randf() * TAU) * d * r.randf_range(0.2, 0.7)

## Deep-space derelicts pinned down at a planet and not yet stripped
## (salvage.gd scrapes them).
func derelicts(wi: int) -> Array:
	var out: Array = []
	for s in signals(wi):
		if str(s.kind) == "derelict" and locked(str(s.id)) and not done(str(s.id)):
			out.append(s)
	return out

## salvage.gd: a deep-space derelict was stripped bare.
func salvaged(id: String):
	if done(id):
		return
	st().done[id] = true
	st().data = float(st().data) + float(SIGNALS.derelict.value) * g.pay.found_mult()

func rating(wi: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = wi * 313 + 5
	var base := r.randi_range(1, 4)
	if g.db.planets[wi].get("type", "") in ["terran", "ocean", "jungle"]:
		base += 1
	return clampi(base, 1, 5)

# ------------------------------------------------------------------ caves

## The cave sites on planet wi (wild landing sites, wilds.gd).
func caves(wi: int) -> Array:
	var L = g.get("landing")
	if L == null:
		return []
	var out: Array = []
	for b in L.bodies(wi):
		for s in L.sites_on(str(b.key)):
			if str(s.get("kind", "")) == "cave" and s.get("wild", false):
				out.append(s)
	return out

## Can you find your way into this site? Hidden caves say no, until a ping
## sweeps their planet or a contract sends you there, and a boss's home until
## you have found it (haunts.gd).
func cave_known(s: Dictionary) -> bool:
	if s.has("home"):
		return g.haunts.known(s)
	if str(s.get("kind", "")) != "cave" or not s.get("wild", false):
		return true
	var key := str(s.get("key", ""))
	if st().caves.has(key):
		return true
	var gr = g.get("ground")
	if gr != null and str(gr.active().get("site_key", "")) == key:
		return true
	return false

## Sweep the surfaces in ping range; returns caves found.
func sweep_caves(wi: int) -> int:
	var L = g.get("landing")
	if L == null:
		return 0
	var n := 0
	for s in caves(wi):
		var key := str(s.key)
		if st().caves.has(key):
			continue
		if (g.S.player as Vector2).distance_to(L.corridor(str(s.body), wi)) > CAVE_R and not g.smoke:
			continue
		st().caves[key] = float(g.S.play_time)
		st().data = float(st().data) + CAVE_VALUE * g.pay.found_mult()
		n += 1
		g.notify("Surface scan: hidden caves at %s on %s. You can land there now" % [str(s.name), str(L.body(str(s.body), wi).get("name", s.body))], Color("#ff9a6a"))
	return n

# ------------------------------------------------------------------- ping

## Scanner ping: a pulse out to PING_RANGE. New contacts in range show up,
## faint ones sharpen, close ones lock; it sweeps nearby planet surfaces for
## caves and learns the planet's colony rating. Returns new contacts plus
## caves found, or -1 when the scanner can't ping.
## Ping reach here: region sensor fog cuts it (region_fx.gd).
func ping_range() -> float:
	return PING_RANGE * (g.rfx.scan_mult() if g.get("rfx") != null else 1.0)

func ping() -> int:
	if ping_cd > 0.0:
		return -1
	if not g.first_ship.has("scan"):
		g.notify("No scanner on her yet: it comes with your first job", Color("#ffcf4a"))
		return -1
	if g.get("travel_events") != null and g.travel_events.scan_blocked():
		g.notify("Scanner ping blocked: meteor storm static", Color("#ffb347"))
		return -1
	ping_cd = PING_COOL
	ping_fx = 1.0
	ping_at = g.S.player
	g.guided.on_ping()
	st().pings = int(st().pings) + 1
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	var n := 0
	var locks := 0
	var reach := ping_range()
	for s in signals(wi):
		var id := str(s.id)
		if done(id):
			continue
		var d := me.distance_to(s.p)
		if d > reach:
			continue
		var err := 0.0 if d <= LOCK_R else snappedf((d - LOCK_R) * DOUBT + 60.0, 10.0)
		var was_locked := locked(id)
		if not found(id):
			st().found[id] = true
			st().fix[id] = err
			n += 1
		elif err < doubt(id):
			st().fix[id] = err
		if err <= 0.0:
			st().fix.erase(id)
			if not was_locked:
				locks += 1
				_locked(s)
	if not st().ratings.has(str(wi)):
		st().ratings[str(wi)] = rating(wi)
		st().data = float(st().data) + RATING_VALUE * rating(wi) * g.pay.found_mult()
		g.notify("Colony rating for %s: %d of 5" % [str(g.db.planets[wi].name), rating(wi)], Color("#8fe07a"))
	var cv := sweep_caves(wi) + int(g.haunts.swept(wi, me, reach))
	# 7.2: a ping past the belt can find a hidden passage; one in range finds hidden places
	if g.get("finds") != null:
		g.finds.on_ping(wi, me)
	var msg := "Scanner ping: nothing new in range"
	var fields: int = g.junk.chart(wi, me, reach)
	if fields > 0:
		g.notify("%d debris field%s charted: satellites and wreckage to salvage" % [fields, "" if fields == 1 else "s"], g.junk.COL)
	var wild: Array = g.life.chart(wi, me, reach)
	if wild[0] + wild[1] > 0:
		g.notify("%s on the scope" % ("Something very big" if wild[1] > 0 else ("A herd" if wild[0] == 1 else "%d herds" % wild[0])), Color("#ffcf4a") if wild[1] > 0 else Color("#8fd8ff"))
	if n > 0:
		msg = "Scanner ping: %d new contact%s%s" % [n, "" if n == 1 else "s", ". Ping closer to pin them down" if locks < n else ""]
	elif locks > 0:
		msg = "Scanner ping: %d contact%s locked" % [locks, "" if locks == 1 else "s"]
	g.notify(msg, Color("#7fd3ff"))
	g.bus.emit_event("scanned", {"by": "you", "wi": wi, "signals": n})
	return n + cv

## A contact just locked.
func _locked(s: Dictionary):
	if str(s.kind) == "derelict":
		st().data = float(st().data) + DERELICT_FOUND * g.pay.found_mult()
		g.notify("Derelict pinned down: fly in and scrape it with the salvage beam", SIGNALS.derelict.col)

func resolve(s: Dictionary):
	var id := str(s.id)
	st().done[id] = true
	var d: Dictionary = SIGNALS[s.kind]
	st().data = float(st().data) + float(d.value) * float(s.get("mult", 1.0)) * g.pay.found_mult()
	var msg := "%s scanned" % str(s.get("name", d.name))
	match str(s.kind):
		"relic":
			var cr: float = 600.0 * g.pay.found_mult()
			g.earn(cr)
			msg += ": +₢%s" % g.fmt(cr)
			if rng.randf() < 0.35 and g.get("salvage") != null:
				g.salvage.grant_bp()
		"field":
			# the plot it sits in reads as grade A to you
			var k: int = g.claims.sector_at(int(s.wi), s.p)
			g.plots.st().surveyed[g.plots.key(int(s.wi), k)] = true
			msg += ": plot %d holds rich ore" % (k + 1)
		"anomaly":
			msg += ": rare readings logged"
	if g.get("finds") != null:
		g.finds.on_signal(str(s.kind), int(s.wi))
	g.notify(msg, SIGNALS[s.kind].col)
	if not g.smoke:
		g.float_text(s.p, "SCANNED", SIGNALS[s.kind].col)

## A locked signal you're flying through (derelicts are scraped instead).
func target() -> Dictionary:
	var wi := int(g.S.current)
	for s in signals(wi):
		var id := str(s.id)
		if str(s.kind) != "derelict" and locked(id) and not done(id) and (g.S.player as Vector2).distance_to(s.p) < RESOLVE_R:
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
	g.notify("Exploration data sold: +₢%s" % g.fmt(v), Color("#ffd27a"))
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
	if not t.is_empty():
		resolve(t)

func draw(dr, wi: int):
	var lw := 1.5 / maxf(0.25, g.zoom)
	if ping_fx > 0.0:
		var t := 1.0 - ping_fx
		var r := ping_range() * minf(1.0, t * 1.15)
		if not g.strikes.on():           # else a 3D pulse
			dr.ci.draw_arc(ping_at, r, 0, TAU, 96, Color(0.5, 0.85, 1.0, ping_fx * 0.7), lw * 3.0)
			dr.ci.draw_arc(ping_at, r * 0.92, 0, TAU, 96, Color(0.5, 0.85, 1.0, ping_fx * 0.25), lw * 1.5)
		g.jrings.ring(ping_at, ping_range(), Color(0.5, 0.85, 1.0, ping_fx * 0.2))
	for s in signals(wi):
		var id := str(s.id)
		if not found(id) or done(id):
			continue
		var at := seen_at(s)
		var dbt := doubt(id)
		if not dr.visible(at, 60.0 + dbt):
			continue
		if dbt > 0.0:
			# a faint contact: somewhere inside these lights, kind unknown
			var fc := Color(0.6, 0.8, 1.0, 0.55)
			g.jrings.ring(at, dbt, Color(fc, 0.3))
			g.jrings.pulse(at, dbt, fmod(float(g.time) * 0.35, 1.0), fc)
			dr.label(at + Vector2(0, -dbt - 12), "FAINT CONTACT  //  PING CLOSER", fc, 8)
			continue
		var col: Color = SIGNALS[s.kind].col
		if str(s.kind) == "derelict":
			# the hulk itself is drawn and scraped by salvage.gd
			dr.label(s.p + Vector2(0, -60), "DEEP-SPACE DERELICT", col, 8)
			continue
		g.jrings.pulse(s.p, 60.0 / maxf(0.4, g.zoom), fmod(float(g.time) * 0.5, 1.0), col)
		if g.zoom > 0.3 or (g.S.player as Vector2).distance_to(s.p) < 800.0:
			dr.label(s.p + Vector2(0, -58), "%s  //  FLY THROUGH TO SCAN" % str(s.get("name", SIGNALS[s.kind].name)).to_upper(), col, 8)

## What sends each signal, [model, scale]; an anomaly is a knot of light.
const SENDERS := {"relic": ["vx_sf_relic_spire", 1.0], "field": ["vx_sf_vein", 1.0], "colony": ["vx_sf_buoy", 1.5], "probe": ["vx_junk_sat_probe", 1.0]}

func draw_voxel(v, wi: int):
	var t := float(g.time)
	for s in signals(wi):
		if not locked(str(s.id)) or done(str(s.id)) or not g.drawer.visible(s.p, 90.0):
			continue
		var col: Color = SIGNALS[s.kind].col
		if SENDERS.has(str(s.kind)):
			var m: Array = SENDERS[str(s.kind)]
			v.put(m[0], s.p, t * 0.12 + float(s.p.x), m[1], Color(0, 0, 0, 1), 2.0 * sin(t * 0.8))
			v.add_light(s.p, 34.0, 110.0, col, 0.7 + 0.5 * sin(t * 3.0))
		elif str(s.kind) == "anomaly":
			Energy.loop(v, "vortex", s.p, 6.0, -t * 0.7, 0.42, t, v.energy(col))
			Energy.orb(v, s.p, 10.0 + 1.5 * sin(t * 3.0), v.energy(col), t, 14.0)
			v.add_light(s.p, 20.0, 150.0, col, 1.3)

func hud_text() -> String:
	return ("DATA %s" % g.fmt(data_value())) if data_value() > 0.0 else ""

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Exploration", "Systems charted %d  //  signals scanned %d  //  caves found %d  //  data sold ₢%s" % [s.charted.size(), s.done.size(), s.caves.size(), g.fmt(float(s.sold))]]
	if data_value() > 0.0:
		out.append("Scanner memory: ₢%s of data (sells when you dock)" % g.fmt(data_value()))
	var bl: String = g.brokers.career_line() if g.get("brokers") != null else ""
	if bl != "":
		out.append(bl)
	var best := -1
	for k in s.ratings:
		if best < 0 or int(s.ratings[k]) > int(s.ratings[str(best)]):
			best = int(k)
	if best >= 0:
		out.append("Best colony site: %s, %d of 5" % [str(g.db.planets[best].name), int(s.ratings[str(best)])])
	return out
