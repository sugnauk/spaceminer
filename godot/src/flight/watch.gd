extends RefCounted
## Who is watching you in space. Reached as g.watch.
##
##  * The ring: satellites round the station of every system with a law of its
##    own. Inside it an attack on a lawful ship is always seen (law.gd
##    witness()). It never looks into a hold and knows nothing else; for the
##    rest somebody has to see you.
##  * Customs cutters fly up and down in front of the gates where customs is
##    interested (gates.gd CUSTOMS). They scan what comes within their range
##    (contraband.gd scanner_near()), so you wait for your moment or go another
##    way. Nothing is rolled: only Vharr customs still stop every ship.
##  * With banned goods aboard, every scanner near you has its range drawn. A
##    big load is seen from further off (load_mult()).
##
## All of it is worked out from the data and the clock; nothing is saved.

const SATS := 12
const RING_MIN := 4600.0
const RING_MAX := 7600.0
const BEAT := 3000.0           # how far out from its gate a cutter goes
const CUTTER_V := 150.0
const FULL_LOAD := 300.0       # units that double the range you are scanned from
const MODEL := "vx_police_exciseman"
const COL := Color("#7fd3ff")
const HOT := Color("#ff6a5a")
const SHOW := 2600.0

var g
var off := {}                  # gate id -> seconds its cutter's round is shifted
var was_in := -1               # -1 not known, 0 outside, 1 inside
var was_wi := -1

func _init(game):
	g = game

# --------------------------------------------------------------- the ring

func ring(wi: int) -> Dictionary:
	var si: int = g.db.system_of(wi)
	if not g.universe.lawful(si) or wi != int(g.universe.station_planet(si)) or not g.universe.has_station(wi) or g.contraband._free_port(wi):
		return {}
	var cov: float = g.authority.coverage(si)
	var sp: Array = g.exchange.spots(wi)
	if cov <= 0.0 or sp.is_empty():
		return {}
	return {"c": Vector2(sp[0]), "r": lerpf(RING_MIN, RING_MAX, clampf(cov / 100.0, 0.0, 1.0))}

func inside(wi: int, p: Vector2) -> bool:
	var k := ring(wi)
	return not k.is_empty() and p.distance_to(k.c) < float(k.r)

func sats(wi: int) -> Array:
	var k := ring(wi)
	var out: Array = []
	if not k.is_empty():
		for i in range(SATS):
			out.append((k.c as Vector2) + Vector2.from_angle(TAU * i / SATS + 0.2 * wi) * float(k.r))
	return out

# ------------------------------------------------------------ the cutters

func clock() -> float:
	return float(g.S.get("play_time", 0.0))

## Where the cutter at a gate is: {p, a}.
func cutter(gt: Dictionary, t: float) -> Dictionary:
	var lap := BEAT * 2.0
	var x := fposmod((t + float(off.get(str(gt.id), float(absi(hash(str(gt.id))) % 40)))) * CUTTER_V, lap)
	var out := x < BEAT
	var d := x if out else lap - x
	var dir := -Vector2(gt.dir)
	return {"p": Vector2(gt.p) + dir * d + dir.orthogonal() * (170.0 if out else -170.0), "a": dir.angle() if out else (-dir).angle()}

func guarded(gt: Dictionary) -> bool:
	return g.gates.customs_chance(gt) > 0.0

func cutters(wi: int) -> Array:
	var si: int = g.db.system_of(wi)
	if wi != int(g.universe.station_planet(si)):
		return []
	var out: Array = []
	for gt in g.gates.of_system(si):
		if guarded(gt):
			out.append(cutter(gt, clock()))
	return out

## You came out of a gate: its cutter is at the far end of its round, so you
## are never scanned by where it happened to be.
func arrived(gt: Dictionary):
	off[str(gt.id)] = BEAT / CUTTER_V - fposmod(clock(), BEAT * 2.0 / CUTTER_V)

## The closest cutter within r of p ({} for none).
func near(wi: int, p: Vector2, r: float) -> Dictionary:
	var best := {}
	for q in cutters(wi):
		var d: float = p.distance_to(q.p)
		if d < r:
			r = d
			best = {"p": q.p, "by": "police"}
	return best

## How much further off you are scanned with what you carry.
func load_mult() -> float:
	return 1.0 + clampf(g.contraband.illegal_total() / FULL_LOAD, 0.0, 1.0)

# ------------------------------------------------------------------- frame

func step(_dt: float):
	var wi := int(g.S.current)
	var now := 1 if inside(wi, g.S.player) else 0
	if wi != was_wi:
		was_wi = wi
		was_in = now
	elif now != was_in:
		was_in = now
		if not g.smoke and not ring(wi).is_empty():
			g.notify("Inside the satellite ring: an attack on a lawful ship is seen here" if now == 1 else "Outside the satellite ring: only ships near you see what you do", COL)

func draw_voxel(v, wi: int):
	var d = g.drawer
	var on := fmod(float(g.time), 2.0) < 0.25
	for p in sats(wi):
		if d.visible(p, 90.0) and not d.behind(p):
			v.put("vx_junk_sat_eye_%s" % ("on" if on else "off"), p, (p as Vector2).angle(), 1.2)
			if on:
				v.add_light(p, 24.0, 90.0, COL, 1.2)
	for q in cutters(wi):
		if d.visible(q.p, 90.0) and not d.behind(q.p):
			v.put(MODEL, q.p, float(q.a), 1.0)
			v.add_light(q.p, 10.0, 70.0, Color(0.4, 0.6, 1.0) if int(float(g.time) * 2.0) % 2 == 0 else Color(1.0, 0.3, 0.3), 0.8)
			for e in v.anchor(MODEL, "engine", q.p, float(q.a), 1.0):
				g.strikes.plume(v, e, Vector2.from_angle(float(q.a) + PI), 0.5, Color("#8fd0ff"), 0.9)

## Every scanner here that could look into your hold: [position].
func scanners(wi: int) -> Array:
	var out: Array = cutters(wi).map(func(q): return q.p)
	for s in g.universe.sites(wi):
		if str(s.kind) == "checkpoint":
			out.append(s.p)
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("police", false):
			out.append(o.p)
	for a in g.traffic.agents_in(wi):
		if str(a.role) == "police":
			var w = g.traffic.where(a)
			if w[0] != null:
				out.append(w[0])
	return out

func draw(dr, wi: int):
	var k := ring(wi)
	var w := 1.5 / maxf(0.25, float(g.zoom))
	var me: Vector2 = g.S.player
	if not k.is_empty() and absf(me.distance_to(k.c) - float(k.r)) < SHOW:
		var a: float = (me - (k.c as Vector2)).angle()
		for i in range(-14, 14):
			dr.ci.draw_arc(k.c, float(k.r), a + i * 0.03, a + i * 0.03 + 0.016, 4, Color(COL, 0.35 * (1.0 - absf(i) / 15.0)), w)
	if not g.universe.lawful(g.db.system_of(wi)) or g.contraband.illegal_total() <= 0:
		return
	var r: float = g.contraband.scan_range()
	for p in scanners(wi):
		var dist: float = me.distance_to(p)
		if dist < SHOW + r and dr.visible(p, r):
			var hot := clampf(1.0 - (dist - r) / 700.0, 0.0, 1.0)
			var c := COL.lerp(HOT, hot)
			dr.ci.draw_circle(p, r, Color(c, 0.05 + 0.05 * hot))
			dr.ci.draw_arc(p, r, 0, TAU, 64, Color(c, 0.45 + 0.35 * hot), w)

## On the radar: the ring, the cutters and, with banned goods aboard, how far
## each of them sees.
func draw_map(m, wi: int):
	var k := ring(wi)
	if not k.is_empty():
		var c: Vector2 = m.to_map(k.c)
		m.inner.draw_arc(c, float(k.r) * m.scale_f(), 0, TAU, 72, Color(COL, 0.35), 1.0)
		for p in sats(wi):
			if m.inside(m.to_map(p)):
				m.inner.draw_circle(m.to_map(p), 1.6, COL)
	var hot: bool = g.universe.lawful(g.db.system_of(wi)) and g.contraband.illegal_total() > 0
	for q in cutters(wi):
		var p: Vector2 = m.to_map(q.p)
		if m.inside(p):
			m.inner.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), HOT if hot else COL)
			if hot:
				m.inner.draw_arc(p, g.contraband.scan_range() * m.scale_f(), 0, TAU, 32, Color(HOT, 0.8), 1.0)
