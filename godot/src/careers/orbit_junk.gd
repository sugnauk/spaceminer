extends RefCounted
## Satellites and orbital debris. Reached as g.junk.
##
##  * Debris fields: every planet has a few, seeded, one always a short flight
##    from the station. Each is a dead satellite among loose pieces of ships
##    and stations. Everything in them is a small hulk to salvage.gd: hold
##    fire near a piece and the salvage beam takes it apart block by block.
##    A piece drifts back in RESPAWN seconds of play after you cut it.
##  * What a piece is decides what it gives (KINDS): satellites are rich in
##    electronics and hold a component for the salvage rack, plates and
##    trusses are plain metal, a propellant tank tops up your thrusters.
##  * Working satellites, lights blinking, ride near the station in space
##    somebody looks after. The beam cuts them too, for better parts, but that
##    is theft ("sat_theft", law.gd): it wants you hovering, and holds off for
##    GRACE seconds with a warning first (may_cut). The owner puts up a new one
##    after RESPAWN.
##  * Fields are charted by a scanner ping (explore.gd) or by flying close,
##    and then show on the minimap.
##  * Debris clearance: a salvage job (jobs.gd) with `sweep` set puts its own
##    field at the job's site; the job is done when every piece is cut up.
##
## Hulk ids: "junk:<planet>:<field>:<piece>", "junk:j<job id>:<piece>",
## "junk:<planet>:live:<n>" for a working satellite, or "junk:w<id>:<piece>" in
## the wrecks of a fight of yours (galaxy/legacy.gd), which never drift back.
## How far a piece is cut lives with the other hulks in S.salvage.hulks.
## State: S.junk {seen: {field id: true}, sats: satellites cut, bits: pieces cut}.
## Models: art/voxel/pipeline/orbital.py (vx_junk_*).

var g
var store_key := "junk"

const RESPAWN := 2400.0
const SEE_R := 900.0              # flying this close charts a field
const FIELD_R := 250.0            # pieces lie within this of its middle
const APART := 92.0               # and at least this far from each other
const SHOW_BITS := 0.4            # zoomed out past this the small scraps are left out
const COL := Color("#a9c7b4")
## Material mixes, like salvage.gd RECLAIM: [material, weight].
const METAL := [["Steel", 0.85], ["Hull plating", 0.15]]
const PLATE := [["Steel", 0.6], ["Hull plating", 0.4]]
const WIRED := [["Steel", 0.55], ["Electronics", 0.45]]
## units and time are for a ship with salvage rating x1.0; parts go on the
## salvage rack (salvage.gd PARTS and SAT_PARTS); box: chance of a data core.
const KINDS := {
	"sat_comms": {"name": "Dead comms satellite", "units": 4.0, "time": 10.0, "mix": WIRED, "parts": ["array"], "box": 0.2, "sat": true},
	"sat_eye": {"name": "Dead observation satellite", "units": 4.0, "time": 11.0, "mix": WIRED, "parts": ["sensor"], "box": 0.3, "sat": true},
	"sat_weather": {"name": "Dead weather satellite", "units": 3.5, "time": 9.0, "mix": WIRED, "parts": ["sensor"], "box": 0.15, "sat": true},
	"sat_power": {"name": "Dead solar satellite", "units": 5.0, "time": 12.0, "mix": WIRED, "parts": ["cells"], "box": 0.0, "sat": true},
	"sat_defence": {"name": "Dead defence satellite", "units": 5.0, "time": 13.0, "mix": PLATE, "parts": ["weapon", "seeker"], "box": 0.25, "sat": true},
	"sat_probe": {"name": "Old survey probe", "units": 3.0, "time": 8.0, "mix": WIRED, "parts": ["nav"], "box": 0.4, "sat": true},
	"panel": {"name": "Torn solar wing", "units": 1.5, "time": 4.0, "mix": WIRED},
	"dish": {"name": "Broken antenna dish", "units": 1.5, "time": 4.0, "mix": METAL},
	"truss": {"name": "Station truss", "units": 2.0, "time": 5.0, "mix": METAL},
	"tank": {"name": "Propellant tank", "units": 2.0, "time": 5.0, "mix": METAL, "fuel": 0.15},
	"engine": {"name": "Burnt-out engine", "units": 2.5, "time": 6.0, "mix": METAL},
	"plate_a": {"name": "Hull plate", "units": 2.0, "time": 5.0, "mix": PLATE},
	"plate_b": {"name": "Hull plate", "units": 2.0, "time": 5.0, "mix": PLATE},
	"container": {"name": "Split cargo container", "units": 2.5, "time": 5.0, "mix": METAL},
	"hab": {"name": "Broken station module", "units": 3.0, "time": 7.0, "mix": PLATE},
	"arc": {"name": "Station ring section", "units": 3.0, "time": 7.0, "mix": PLATE},
}
## Working satellites: nothing in them is broken yet.
const LIVE_KINDS := {
	"comms": {"name": "Comms satellite", "units": 5.0, "time": 12.0, "mix": WIRED, "parts": ["array", "cells"], "box": 0.5, "sat": true},
	"eye": {"name": "Observation satellite", "units": 5.0, "time": 13.0, "mix": WIRED, "parts": ["sensor", "cells"], "box": 0.6, "sat": true},
	"weather": {"name": "Weather satellite", "units": 4.5, "time": 11.0, "mix": WIRED, "parts": ["sensor", "cells"], "box": 0.4, "sat": true},
}
const GRACE := 2.5                # hold the beam this long before it bites a working one
const HOVER := 60.0               # and fly slower than this
const BITS := 6                   # vx_junk_bit_0..5
const LIVE := ["comms", "eye", "weather"]
## Fields and working satellites per security level.
const FIELDS := {"core": 2, "frontier": 3, "outer": 4}
const WORKING := {"core": 3, "frontier": 2, "outer": 0}
const JOB_PIECES := [3, 4, 5, 6, 7]     # a clearance job, by tier

var cache := {}                   # wi -> {"fields", "live"}
var cache_seed := -1
var job_cache := {}               # job id -> its field
var last_wi := -1
var see_t := 0.0
var grace := 0.0                  # how long the beam has been held on grace_id
var grace_id := ""
var warn_t := -99.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"seen": {}, "sats": 0, "bits": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ fields

static func is_junk(id: String) -> bool:
	return id.begins_with("junk:")

func _sats() -> Array:
	return KINDS.keys().filter(func(k): return KINDS[k].has("sat"))

func _loose() -> Array:
	return KINDS.keys().filter(func(k): return not KINDS[k].has("sat"))

func _world(wi: int) -> Dictionary:
	if cache_seed != int(g.db.galaxy_seed):
		cache_seed = int(g.db.galaxy_seed)
		cache.clear()
	if not cache.has(wi):
		cache[wi] = _make(wi)
	return cache[wi]

## What a kind of piece gives.
func info(kind: String) -> Dictionary:
	return LIVE_KINDS[kind] if LIVE_KINDS.has(kind) else KINDS[kind]

## The debris fields at a planet: [{id, p, r, pieces, bits}].
func fields(wi: int) -> Array:
	return _world(wi).fields

## Working satellites at a planet, as hulks with `live` set.
func live(wi: int) -> Array:
	return _world(wi).live

func _make(wi: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	# the system's settled security, like the orbital sites: a war passing
	# through doesn't move the debris
	var sec: String = g.authority.base_key(g.db.system_of(wi)) if g.get("authority") != null else g.universe.security_of_planet(wi)
	var reg: String = g.regions.key_of_planet(wi) if g.get("regions") != null else ""
	var n: int = int(FIELDS.get(sec, 3)) + (2 if reg == "graveyard" else 0)
	var taken := _taken(wi)
	var out: Array = []
	for i in range(n):
		r.seed = wi * 6151 + i * 977 + 2087
		var p := _spot(wi, r, taken, i == 0)
		taken.append(p)
		r.seed = wi * 6151 + i * 977 + 5011
		out.append(_field("%d:%d" % [wi, i], p, r.randi_range(4, 6), r))
	var up: Array = []
	for i in range(int(WORKING.get(sec, 0))):
		r.seed = wi * 4513 + i * 977 + 3301
		var p := _spot(wi, r, taken, i < 2)
		taken.append(p)
		var kind: String = LIVE[(wi + i) % LIVE.size()]
		up.append({"id": "junk:%d:live:%d" % [wi, i], "kind": kind, "name": str(LIVE_KINDS[kind].name), "model": "vx_junk_sat_%s_off" % kind, "deep": false,
			"live": true, "p": p, "a": 0.0, "a0": r.randf() * TAU, "av": r.randf_range(0.02, 0.05), "t": r.randf() * 2.0})
	return {"fields": out, "live": up}

## What already stands in this planet's space.
func _taken(wi: int) -> Array:
	var out: Array = [Vector2.ZERO]
	for s in g.universe.sites(wi):
		out.append(s.p)
	for s in g.explore.signals(wi):
		out.append(s.p)
	if g.exchange != null:
		out.append_array(g.exchange.spots(wi))
	var si: int = g.db.system_of(wi)
	if wi == g.universe.station_planet(si):
		var lm: Dictionary = g.landmarks.of_system(si)
		if not lm.is_empty():
			out.append(lm.p)
	if wi == g.universe.outlaw_wi():
		out.append(g.universe.outlaw_pos(wi))
	return out

## Open space for a field: between the station and the ring (near), or out
## past the ring. The clearest of a few tries.
func _spot(wi: int, r: RandomNumberGenerator, taken: Array, near: bool) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var best := Vector2.ZERO
	var bd := -1.0
	for k in range(12):
		var a: float
		var d: float
		if near:
			a = g.rocks.base_angle() + r.randf_range(1300.0, 2300.0) / float(rg["in"]) * (1.0 if r.randf() < 0.5 else -1.0)
			d = float(rg["in"]) - r.randf_range(400.0, 1100.0)
		else:
			a = r.randf() * TAU
			d = float(rg.out) + r.randf_range(500.0, 2300.0)
		var p: Vector2 = g.mothers.clear_spot(wi, ((rg.c as Vector2) + Vector2.from_angle(a) * d).round())
		var clear := INF
		for q in taken:
			clear = minf(clear, p.distance_to(q))
		if clear > bd:
			bd = clear
			best = p
		if clear > 900.0:
			break
	return best

func _field(fid: String, p: Vector2, n: int, r: RandomNumberGenerator, job := {}) -> Dictionary:
	var sats := _sats()
	var loose := _loose()
	var pieces: Array = []
	for k in range(n):
		# a dead satellite in the middle, a different piece each time round it
		var kind: String = sats[r.randi() % sats.size()] if k == 0 else loose.pop_at(r.randi() % loose.size())
		var at := p
		for t in range(20 if k > 0 else 0):
			at = (p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(APART, FIELD_R)).round()
			if pieces.all(func(q): return at.distance_to(q.p) >= APART):
				break
		var h := {"id": "junk:%s:%d" % [fid, k], "p": at, "model": "vx_junk_" + kind, "name": str(KINDS[kind].name), "deep": false,
			"kind": kind, "a0": r.randf() * TAU, "av": r.randf_range(0.03, 0.11) * (1.0 if r.randf() < 0.5 else -1.0), "a": 0.0}
		if not job.is_empty():
			h["job"] = int(job.id)
		pieces.append(h)
	var bits: Array = []
	for k in range(n * 5):
		bits.append({"m": "vx_junk_bit_%d" % (r.randi() % BITS), "p": p + Vector2.from_angle(r.randf() * TAU) * FIELD_R * 1.25 * sqrt(r.randf()),
			"a": r.randf() * TAU, "av": r.randf_range(-0.5, 0.5), "s": r.randf_range(0.6, 1.2)})
	return {"id": fid, "p": p, "r": FIELD_R, "pieces": pieces, "bits": bits}

# -------------------------------------------------------------------- jobs

## The field of a debris clearance job (a salvage job with `sweep`).
func job_field(o: Dictionary) -> Dictionary:
	var id := int(o.id)
	var f: Dictionary = job_cache.get(id, {})
	if f.is_empty() or f.p != o.site:
		var r := RandomNumberGenerator.new()
		r.seed = id * 3571 + 11
		f = _field("j%d" % id, o.site, int(o.sweep), r, o)
		job_cache[id] = f
	return f

func _jobs(wi: int) -> Array:
	return g.S.contracts.active.filter(func(o): return o.has("sweep") and int(o.planet) == wi)

## Pieces of a clearance job still to cut.
func job_left(o: Dictionary) -> Array:
	return job_field(o).pieces.filter(func(h): return not g.salvage.stripped(str(h.id)))

## The next piece to cut: the nearest when you are there.
func job_next(o: Dictionary) -> Vector2:
	var best: Vector2 = o.site
	var bd := INF
	if int(o.planet) != int(g.S.current):
		return best
	for h in job_left(o):
		var d := (g.S.player as Vector2).distance_to(h.p)
		if d < bd:
			bd = d
			best = h.p
	return best

# --------------------------------------------------------- hulks (salvage.gd)

func _turned(h: Dictionary) -> Dictionary:
	h.a = float(h.a0) + float(g.time) * float(h.av)
	return h

## Every field drifting at a planet, clearance jobs' too.
func all_fields(wi: int) -> Array:
	var out: Array = fields(wi).duplicate()
	for o in _jobs(wi):
		out.append(job_field(o))
	out.append_array(g.legacy.junk_fields(wi))
	return out

## Every piece at a planet that is still there, as salvage.gd hulks.
func hulks(wi: int) -> Array:
	var out: Array = []
	for f in all_fields(wi):
		for h in f.pieces:
			if not g.salvage.stripped(str(h.id)):
				out.append(_turned(h))
	for h in live(wi):
		if not g.salvage.stripped(str(h.id)):
			out.append(_turned(h))
	return out

## Is this a working satellite nobody has cut into yet?
func in_service(h: Dictionary) -> bool:
	return h.has("live") and (g.salvage.hulk_state(str(h.id)).cut as Array).is_empty() and not g.salvage.stripped(str(h.id))

## What stealing a satellite here costs: "Wanted 1", "Legal"...
func theft_text() -> String:
	return g.authority.penalty_text("sat_theft", g.db.system_of(int(g.S.current)))

## May the beam bite this hulk? A working satellite takes a steady hand and
## GRACE seconds, so nobody becomes a thief by firing past one.
func may_cut(h: Dictionary, dt: float) -> bool:
	if h.is_empty() or not in_service(h):
		grace = 0.0
		return true
	if (g.S.velocity as Vector2).length() > HOVER:
		grace = 0.0
		return false
	if str(h.id) != grace_id:
		grace_id = str(h.id)
		grace = 0.0
	grace += dt
	if grace >= GRACE:
		return true
	if float(g.time) - warn_t > 8.0:
		warn_t = float(g.time)
		var law := theft_text()
		g.notify("This satellite is in service. Keep holding to steal it%s" % ("" if law == "Legal" else " (%s if anyone sees)" % law), Color("#ffb347"))
	return false

## The piece with this id, or {}.
func piece(id: String) -> Dictionary:
	var a := id.split(":")
	if a.size() == 3 and a[1].begins_with("w"):
		return g.legacy.piece(id)
	if a.size() == 3 and a[1].begins_with("j"):
		var jid := int(a[1].substr(1))
		var f: Dictionary = job_cache.get(jid, {})
		if f.is_empty():
			for o in g.S.contracts.active:
				if int(o.id) == jid and o.has("sweep"):
					f = job_field(o)
		return f.pieces[int(a[2])] if not f.is_empty() and int(a[2]) < f.pieces.size() else {}
	if a.size() != 4 or int(a[1]) < 0 or int(a[1]) >= g.db.planets.size():
		return {}
	if a[2] == "live":
		var up := live(int(a[1]))
		return up[int(a[3])] if int(a[3]) < up.size() else {}
	var fs := fields(int(a[1]))
	if int(a[2]) >= fs.size() or int(a[3]) >= fs[int(a[2])].pieces.size():
		return {}
	return fs[int(a[2])].pieces[int(a[3])]

## A piece is cut up (salvage.gd _stripped).
func on_stripped(h: Dictionary):
	var d := info(str(h.kind))
	var s := st()
	s.bits = int(s.bits) + 1
	if d.has("sat"):
		s.sats = int(s.sats) + 1
		if g.get("codex") != null:
			g.codex.discover("place_satellite")
	elif g.get("codex") != null:
		g.codex.discover("place_debris")
	var msg := "%s %s" % [str(h.name), "stolen for parts" if h.has("live") else "cut up"]
	if d.has("fuel"):
		g.S.fuel = minf(g.fuel.cap(), float(g.S.fuel) + g.fuel.cap() * float(d.fuel))
		msg += ": what was left in it topped up your thrusters"
	g.notify(msg, Color("#8fe07a"))
	if not g.smoke:
		g.blasts.scraps(h.p, 16.0, 10)

# ------------------------------------------------------------------ charting

func seen(f: Dictionary) -> bool:
	return st().seen.has(str(f.id)) or f.has("war") or (g.get("story") != null and g.story.flag("network_up"))      # the old network charts them all (story.gd "clean_skies")

func left(f: Dictionary) -> int:
	return f.pieces.filter(func(h): return not g.salvage.stripped(str(h.id))).size()

## Chart every field within reach of a point. Returns how many were new.
func chart(wi: int, from: Vector2, reach: float) -> int:
	var n := 0
	for f in fields(wi):
		if not seen(f) and from.distance_to(f.p) < reach:
			st().seen[str(f.id)] = true
			n += 1
	return n

## Charted fields with something left in them, for the minimap.
func marks(wi: int) -> Array:
	return (fields(wi) + g.legacy.junk_fields(wi)).filter(func(f): return seen(f) and left(f) > 0)

func step(dt: float):
	var wi := int(g.S.current)
	if wi != last_wi:
		last_wi = wi
		see_t = 0.0
		prune()
	see_t -= dt
	if see_t > 0.0:
		return
	see_t = 0.5
	if chart(wi, g.S.player, SEE_R) > 0:
		g.notify("Debris field: hold fire near a piece to cut it up with the salvage beam", COL)

## Forget cut pieces that have drifted back in, and those of finished jobs.
func prune():
	var all: Dictionary = g.salvage.st().get("hulks", {})
	var jobs := {}
	for o in g.S.contracts.active:
		jobs["j%d" % int(o.id)] = true
	for id in all.keys():
		if not is_junk(str(id)):
			continue
		var w := str(id).split(":")[1]
		if w.begins_with("w"):
			if g.legacy.prune_hulk(str(id), bool(all[id].get("box", false))):
				all.erase(id)
				g.salvage.tex_cache.erase(id)
			continue
		if (w.begins_with("j") and not jobs.has(w)) or (not w.begins_with("j") and expired(all[id])):
			all.erase(id)
			g.salvage.tex_cache.erase(id)
	for id in job_cache.keys():
		if not jobs.has("j%d" % int(id)):
			job_cache.erase(id)

## Do cut pieces with this id come back? Not a job's, nor a battlefield's.
static func returns(id: String) -> bool:
	return not id.begins_with("junk:j") and not id.begins_with("junk:w")

func expired(hs: Dictionary) -> bool:
	return float(g.S.play_time) - float(hs.get("t", 0.0)) > RESPAWN

# ------------------------------------------------------------------- drawing

func draw_voxel(v, wi: int):
	var d = g.drawer
	var t: float = g.time
	g.legacy.draw_voxel(v, wi)
	for f in all_fields(wi):
		if not d.visible(f.p, float(f.r) + 160.0) or d.behind(f.p):
			continue
		if float(g.zoom) >= SHOW_BITS:
			for b in f.bits:
				if d.visible(b.p, 20.0):
					v.put(b.m, b.p, float(b.a) + t * float(b.av), float(b.s))
		for h in f.pieces:
			if d.visible(h.p, 90.0) and not g.salvage.stripped(str(h.id)):
				g.salvage.put_hulk(v, _turned(h))
	for s in live(wi):
		if not d.visible(s.p, 90.0) or d.behind(s.p):
			continue
		if not in_service(s):
			if not g.salvage.stripped(str(s.id)):
				g.salvage.put_hulk(v, _turned(s))
			continue
		var on: bool = fmod(t + float(s.t), 2.0) < 0.25
		v.put("vx_junk_sat_%s_%s" % [s.kind, "on" if on else "off"], s.p, float(_turned(s).a), 1.0)
		if on:
			v.add_light(s.p, 24.0, 60.0, Color(1.0, 0.3, 0.25), 1.2)

func draw(dr, wi: int):
	var me: Vector2 = g.S.player
	g.legacy.draw(dr, wi)
	for f in marks(wi):
		if f.has("war"):
			continue      # legacy.gd names those
		if float(g.zoom) < 0.55 and dr.visible(f.p, 200.0) and me.distance_to(f.p) > 400.0:
			dr.label(f.p + Vector2(0, -float(f.r) - 20.0), "DEBRIS FIELD  //  %d TO CUT" % left(f), COL, 8)
	for s in live(wi):
		if dr.visible(s.p, 80.0) and me.distance_to(s.p) < 220.0 and in_service(s):
			var law := theft_text()
			dr.label(s.p + Vector2(0, 62), "%s  //  IN SERVICE%s" % [str(s.name).to_upper(), "" if law == "Legal" else "  //  THEFT: " + law.to_upper()], Color("#7fd3ff"), 8)
