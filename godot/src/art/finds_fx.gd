extends RefCounted
## The things you come across in open space, as voxel models with their
## animations. Reached as g.ffx. Visual only: the rules stay with each system.
##
##  * smuggled goods (careers/contraband.gd): an open case per kind of goods;
##  * escape pods and stranded pilots (careers/roles.gd): tumbling, strobe lit;
##  * the Concord relic site (factions/endgame.gd): rock breaks off the dais
##    as you dig, the spires light one by one and the core rises between them;
##  * the meteor storm (flight/travel_events.gd): burning meteors over
##    tumbling rock;
##  * discoveries (galaxy/discoveries.gd): caches, veins, wrecks, hideouts and
##    rifts. A cache pops its lid, a vein shatters into the rocks it leaves;
##    the rest stay where they are once claimed, with their lights out.
##
## Models: art/voxel/pipeline/spacefinds.py (vx_sf_*); energy from art/energy.gd;
## wrecks are cut from real hulls (art/blasts.gd slice). Shots:
## godot/tools/find_shot.gd.

const Packed := preload("res://src/art/packed_tex.gd")
const E = preload("res://src/art/energy.gd")
const Blasts = preload("res://src/art/blasts.gd")
const NONE := Color(0, 0, 0, 1)
const NEAR := 0.55              # zoomed out past this the flat markers come back
const CACHE_TOP := 20.0         # world height a cache's lid sits at
const TEAL := Color("#3cf0e0")
const VIOLET := Color("#8a6cff")
## How far above a discovery its name goes.
const TALL := {"cache": 62.0, "vein": 62.0, "derelict": 104.0, "warwreck": 92.0, "deposit": 116.0, "hideout": 104.0, "rift": 104.0}
const WAR_HULLS := ["vx_vharr_frigate", "vx_rust_destroyer", "vx_concord_frigate"]
const CIV_HULLS := ["vx_ship_prospector", "vx_ship_mule", "vx_ship_pilgrim"]
# the relic site
const CRUST := 14               # rocks lying over it
const SPIRE_R := 69.75          # where its spires stand (62 voxels of 1.125)
# the meteor storm
const FALL := Vector2(-0.52, 0.854)
const FALL_V := 520.0
const RATE := 9.0               # meteors a second in view
const MAX_METEORS := 14
const DRIFT := 90               # loose rocks in the whole storm

var g
var meteors: Array = []         # {p, z, t0, life, sc, boom}
var lone: Array = []            # things in flight: {name, p, v, z, vz, a, av, sc, t0, dur, tint, to}
var opened := {}                # discovery "wi:id" -> when it was claimed
var relic_t := -10.0            # when the relic came free
var relic_p := Vector2.ZERO
var last_t := -1.0
var wi_ := -1
var cold := {}                  # hull -> names of its cold halves

func _init(game):
	g = game

func on() -> bool:
	return g.vworld != null and not g.smoke and g.vworld.layer.has_sprite("vx_sf_pod")

## Close enough that the models speak for themselves.
func near() -> bool:
	return float(g.zoom) >= NEAR and on()

func tall(kind: String) -> float:
	return float(TALL.get(kind, 60.0))

static func h01(a: int, b := 0) -> float:
	return float(absi(hash(a * 7919 + b * 104729)) % 10007) / 10007.0

# ------------------------------------------------------------------ events

func _throw(name: String, p: Vector2, o := {}):
	if lone.size() >= 80:
		lone.pop_front()
	var d := {"name": name, "p": p, "v": Vector2.ZERO, "z": 0.0, "vz": 0.0, "a": 0.0, "av": 0.0, "sc": 1.0, "t0": float(g.time), "dur": 1.0, "tint": NONE, "to": false}
	d.merge(o, true)
	lone.append(d)

## Something is picked up: it is drawn in to your ship.
func taken(name: String, p: Vector2, a := 0.0):
	if on():
		_throw(name, p, {"a": a, "av": 5.0, "z": 6.0, "dur": 0.55, "to": true})

func rubble(p: Vector2, r: float, n: int, sc: float, push := 60.0):
	for i in range(n):
		var d := Vector2.from_angle(TAU * (i + randf()) / n)
		_throw("vx_sf_rock_%d" % (randi() % 4), p + d * r * randf_range(0.2, 0.7), {"v": d * push * randf_range(0.5, 1.4), "z": randf_range(4.0, 20.0),
			"vz": randf_range(0.0, 30.0), "a": randf() * TAU, "av": randf_range(-3.0, 3.0), "sc": sc * randf_range(0.4, 1.0), "dur": randf_range(1.0, 2.2)})

## A discovery is claimed (discoveries.gd claim).
func claimed(wi: int, p: Dictionary):
	if not on() or wi != int(g.S.current):
		return
	opened["%d:%d" % [wi, int(p.id)]] = float(g.time)
	var at: Vector2 = p.p
	match str(p.kind):
		"cache":
			var d: Vector2 = Vector2.from_angle(randf() * TAU)
			_throw("vx_sf_cache_lid", at, {"v": d * 34.0, "z": CACHE_TOP, "vz": 46.0, "av": 2.6, "dur": 3.0})
			g.blasts.shock(at, 90.0, 0.7, Color("#ffd27a"))
			g.blasts.add(at, 18.0, 0.3, CACHE_TOP, "pop")
		"vein", "deposit":
			var big: bool = str(p.kind) == "deposit"
			rubble(at, 50.0 if big else 30.0, 16 if big else 10, 1.5 if big else 1.0, 80.0)
			g.blasts.shock(at, 190.0 if big else 120.0, 0.8, Color(g.db.res(ore(wi)).color))
		"rift":
			g.blasts.shock(at, 170.0, 1.1, VIOLET)
		_:
			g.blasts.shock(at, 110.0, 0.8, Color(g.discoveries.KINDS[p.kind].col))

## The relic comes free (endgame.gd step_relic).
func relic_won(p: Vector2):
	if not on():
		return
	relic_t = float(g.time)
	relic_p = p
	g.blasts.shock(p, 260.0, 1.2, TEAL)
	_throw("vx_sf_relic_core", p, {"z": 40.0, "av": 9.0, "dur": 1.5, "to": true})

## A meteor hits your ship (travel_events.gd _step_storm).
func struck(p: Vector2):
	if not on():
		return
	var at: Vector2 = (g.S.player as Vector2).lerp(p, 0.35)
	g.blasts.add(at, 24.0, 0.5, 10.0)
	g.blasts.scraps(at, 14.0, 8)
	rubble(at, 10.0, 4, 0.4, 110.0)

# ------------------------------------------------------------------ drawing

func draw_voxel(v, wi: int):
	if not on():
		return
	if wi != wi_ or float(g.time) < last_t:
		wi_ = wi
		meteors.clear()
		lone.clear()
		opened.clear()
		relic_t = -10.0
		last_t = -1.0
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	_goods(v, wi, t)
	_pods(v, wi, t)
	_relic(v, wi, t)
	_events(v, wi, t, dt)
	_places(v, wi, t)
	_lone(v, t, dt)

## How a floating thing sits this moment: [turn, height].
static func adrift(sd: int, t: float, spin := 0.25, bob := 3.0) -> Array:
	return [h01(sd) * TAU + t * spin * (1.0 if h01(sd, 2) > 0.5 else -1.0), 4.0 + bob * (1.0 + sin(t * 1.3 + h01(sd, 3) * TAU))]

func _goods(v, wi: int, t: float):
	var C = g.contraband
	for c in C.crates:
		if int(c.wi) != wi or not g.drawer.visible(c.p, 40.0):
			continue
		var k: String = c.goods.keys()[0]
		var sd := int(c.p.x) * 31 + int(c.p.y)
		# they rock rather than turn, so what is inside stays in sight
		var z: float = adrift(sd, t)[1]
		v.put("vx_sf_case_" + k, c.p, sin(t * 0.7 + h01(sd) * TAU) * 0.35, 1.25, NONE, z)
		v.add_light(c.p, 22.0 + z, 42.0, C.GOODS[k].col, 1.1 + 0.3 * sin(t * 4.0 + sd))
	if float(C.scan_t) >= 0.0:
		# a customs scan closes round your ship
		var u: float = 1.0 - float(C.scan_t) / float(C.SCAN_TIME)
		E.shell(v, g.S.player, lerpf(20.0, 60.0, u), v.energy(Color("#7fd8ff"), 0.0, 0.7), t)
		g.blasts.wave(g.S.player, 90.0, fmod(u * 3.0, 1.0), Color("#7fd8ff"), 0.3)

func pod_angle(r: Dictionary) -> float:
	return adrift(int(r.id), float(g.time), 0.16)[0]

func _pods(v, wi: int, t: float):
	for r in g.roles.rescues() + g.crew.pods() + g.captains.pods():
		if r.aboard or int(r.wi) != wi or not g.drawer.visible(r.p, 60.0):
			continue
		var how := adrift(int(r.id), t, 0.16)
		var lit := fmod(t + h01(int(r.id)), 1.3) < 0.22
		v.put(("vx_sf_pod" if r.pod else "vx_sf_pilot") + ("_on" if lit else ""), r.p, how[0], 1.25, NONE, how[1])
		if lit:
			v.add_light(r.p + Vector2.from_angle(how[0]) * 10.0, 40.0, 90.0, Color(1.0, 0.25, 0.2), 2.2)
		elif r.pod and fmod(t * 0.37 + h01(int(r.id), 5), 1.0) < 0.3:
			# a leaking thruster gives it the slow turn
			E.exhaust(v, r.p - Vector2.from_angle(how[0]) * 26.0, how[0], 0.45, t, v.energy(Color("#cfe6ff"), -0.1, 0.35), 14.0 + float(how[1]))

func _relic(v, wi: int, t: float):
	var r: Dictionary = g.endgame.relic(wi)
	if r.is_empty():
		return
	var p: Vector2 = g.endgame.relic_pos(wi)
	if not g.drawer.visible(p, 180.0) or g.drawer.behind(p):
		return
	var prog := 1.0 if r.done else clampf(float(r.prog), 0.0, 1.0)
	var since := t - relic_t if relic_p == p else 99.0
	v.put("vx_sf_relic", p, 0.0, 1.0, NONE, 0.0, p.y - 110.0)
	# the rock over it lifts away piece by piece
	for i in range(CRUST):
		var u := clampf((prog - 0.55 * i / CRUST) / 0.3, 0.0, 1.0)
		if u >= 1.0:
			continue
		var a := i * 2.4 + 0.5
		var home := Vector2.from_angle(a) * (14.0 + 50.0 * sqrt(h01(i, 4)))
		var e := u * u
		v.put("vx_sf_rock_%d" % (i % 4), p + home + Vector2.from_angle(a) * e * 150.0, a * 3.0 + e * 5.0, (1.0 + 0.6 * h01(i, 6)) * (1.0 - e * e), NONE,
			10.0 + 40.0 * u + (sin(t * 40.0 + i) * 0.8 if u > 0.0 and u < 0.2 else 0.0), p.y + home.y + 6.0)
	# the spires wake one after another; dead again once the relic has gone
	var core := 26.0 + 34.0 * smoothstep(0.35, 1.0, prog)
	var dig: bool = not r.done and prog > 0.0
	var glow: Color = v.energy(TEAL)
	for k in range(6):
		var lit := clampf(prog * 7.0 - k, 0.0, 1.0) if not r.done else clampf(1.0 - since, 0.0, 1.0)
		var q := p + Vector2.from_angle(TAU * k / 6.0) * SPIRE_R
		var z := 12.0 + lit * (9.0 + 2.5 * sin(t * 1.6 + k))
		v.put("vx_sf_relic_spire", q, 0.0, 0.8, NONE, z)
		if lit > 0.0:
			E.beam(v, q, p, glow, t, 2.6 * lit, core + 2.0, "beam", p.y + 2.0)
			E.orb(v, q, 5.0 * lit, glow, t, z + 72.0, q.y + 4.0)
	if not r.done:
		v.put("vx_sf_relic_core", p, t * (0.4 + 2.2 * prog), 0.8 + 0.25 * prog, NONE, core - 18.0, p.y + 4.0)
		v.add_light(p, core + 30.0, 90.0 + 80.0 * prog, TEAL, 0.8 + 1.4 * prog)
	if dig and (g.S.player as Vector2).distance_to(p) <= float(g.endgame.RELIC_RANGE):
		E.beam(v, g.S.player, p, glow, t, 2.2 + 0.5 * sin(t * 9.0), core, "beam", maxf(p.y, g.S.player.y) + 3.0)
		if fmod(t, 0.5) < 0.18:
			var s := int(t * 2.0)
			E.bolt(v, p, p + Vector2.from_angle(TAU * (s % 6) / 6.0) * SPIRE_R, glow, s * 31 + int(t * 20.0), 0.6, core + 10.0, 16.0, p.y + 6.0)
	if since < 1.0:
		Blasts.burn(v, "dome", p, since, 150.0, 0.0, 6.0, p.y + 60.0, v.energy(TEAL, -0.3, 0.55))
		Blasts.burn(v, "crown", p, since, 170.0, 0.0, 4.0, p.y - 60.0, v.energy(TEAL, -0.15, 0.2))
		v.add_light(p, 60.0, 320.0, TEAL, 3.0 * (1.0 - since))

# -------------------------------------------------------------- travel events

func _events(v, wi: int, t: float, dt: float):
	var ev: Dictionary = g.travel_events.ev if g.get("travel_events") != null else {}
	var up: bool = not ev.is_empty() and int(ev.wi) == wi and str(ev.stage) != "pending"
	if up and str(ev.get("call", "")) == "fake" and g.drawer.visible(ev.p, 60.0):
		var how := adrift(77, t, 0.5)
		v.put("vx_sf_buoy", ev.p, how[0], 1.0, NONE, how[1])
		var on_now := fmod(t, 0.9) < 0.3
		E.orb(v, ev.p, 8.0 if on_now else 4.0, v.energy(Color("#ff4a3a")), t, float(how[1]) + 34.0, ev.p.y + 3.0)
		if on_now:
			v.add_light(ev.p, 50.0, 110.0, Color(1.0, 0.25, 0.2), 2.4)
	if up and g.travel_events.amb.snared():
		# the snare: a taut line of force, and what it does to your drive
		var from: Vector2 = g.travel_events.amb.snare().p
		var me: Vector2 = g.S.player
		var tint: Color = v.energy(Color("#ff3a4a"))
		E.beam(v, from, me, tint, t, 5.0, 8.0)
		E.bolt(v, from, me, tint, int(t * 9.0), 0.7, 8.0, 14.0)
		if fmod(t, 1.1) < 0.22:
			E.shell(v, me, 46.0, tint, t)      # it bites now and then
		v.add_light(me, 30.0, 150.0, Color(1.0, 0.25, 0.3), 1.6)
	if up and str(ev.kind) == "storm" and str(ev.stage) == "active":
		_storm(v, ev, t, dt)
	var keep: Array = []
	var lights := 0
	for m in meteors:
		var u := (t - float(m.t0)) / float(m.life)
		if u >= 1.0:
			if m.boom:
				g.blasts.add(m.p, 26.0 * float(m.sc), 0.45, float(m.z))
				g.blasts.scraps(m.p, 10.0, 4)
			continue
		m.p += FALL * FALL_V * float(m.sp) * dt
		keep.append(m)
		if not g.drawer.visible(m.p, 90.0):
			continue
		var melt := maxf(0.0, u - 0.75) * 4.0 if not m.boom else 0.0
		var sc := float(m.sc) * minf(1.0, u * 6.0) * (1.0 - melt * 0.7)
		E.mid(v, "vx_sf_meteor_%d" % (int(t * 15.0 + float(m.sd)) % 4), m.p, float(m.z), FALL.angle(), sc)
		if lights < 5 and sc > 0.5:
			lights += 1
			v.add_light(m.p, float(m.z), 120.0 * sc, Color(1.0, 0.55, 0.2), 1.5)
	meteors = keep

func _storm(v, ev: Dictionary, t: float, dt: float):
	var c: Vector2 = ev.p
	var R := float(ev.get("r", 1100.0))
	# cold rock tumbles through the whole of it
	for i in range(DRIFT):
		var line := FALL.orthogonal() * (h01(i) * 2.0 - 1.0) * R
		var half := sqrt(maxf(1.0, R * R - line.length_squared()))
		var along := fposmod(h01(i, 1) * half * 2.0 + t * (26.0 + 50.0 * h01(i, 2)), half * 2.0) - half
		var p := c + line + FALL * along
		if g.drawer.visible(p, 40.0):
			var ends := clampf((half - absf(along)) / 60.0, 0.0, 1.0)
			v.put("vx_sf_rock_%d" % (i % 4), p, t * (h01(i, 3) - 0.5) * 3.0 + i, (0.25 + 0.75 * h01(i, 5) * h01(i, 5)) * ends, NONE, 30.0 * (h01(i, 7) - 0.3))
	if dt <= 0.0 or meteors.size() >= MAX_METEORS or randf() > RATE * dt:
		return
	var view: Rect2 = g.drawer.view
	var p := view.position + Vector2(randf_range(0.0, 1.25), randf_range(-0.25, 0.7)) * view.size
	if p.distance_to(c) < R:
		var far := randf()
		meteors.append({"p": p, "z": randf_range(0.0, 60.0), "t0": t, "life": randf_range(0.8, 1.6), "sc": 0.35 + 0.75 * far * far, "sp": randf_range(0.75, 1.25),
			"boom": randf() < 0.3, "sd": randf() * 4.0})

# ---------------------------------------------------------------- discoveries

func ore(wi: int) -> int:
	return g.discoveries.rarest(g.db.planets[wi].resources)

func _places(v, wi: int, t: float):
	if g.S.worlds[wi].get("stub", false):
		return
	var F = g.get("finds")
	for q in g.discoveries.pois(wi):
		var p: Vector2 = q.p
		if not g.drawer.visible(p, 150.0) or g.drawer.behind(p):
			continue
		var done: bool = g.discoveries.is_found(wi, int(q.id))
		if not done and F != null and not F.place_seen(wi, q):
			continue
		_place(v, wi, q, p, done, t)

func _place(v, wi: int, q: Dictionary, p: Vector2, done: bool, t: float):
	var sd := wi * 97 + int(q.id) * 13 + 5
	var since: float = t - float(opened.get("%d:%d" % [wi, int(q.id)], -99.0))
	var how := adrift(sd, t, 0.05)
	var z: float = how[1]
	match str(q.kind):
		"cache":
			v.put("vx_sf_cache", p, how[0], 1.0, NONE, z)
			if not done:
				v.put("vx_sf_cache_lid", p, how[0], 1.0, NONE, z + CACHE_TOP, p.y + 1.0)
				# it calls out: a slow amber pulse off the dish
				g.blasts.wave(p, 80.0, fmod(t * 0.45 + h01(sd), 1.0), Color("#ffd27a"), h01(sd))
				v.add_light(p, 60.0, 80.0, Color(1.0, 0.75, 0.35), 0.8 + 0.8 * maxf(0.0, sin(t * 3.0)))
			else:
				v.add_light(p, 34.0, 60.0 + 140.0 * exp(-since * 2.0), Color(1.0, 0.75, 0.35), 0.7 + 2.0 * exp(-since * 2.0))
		"vein", "deposit":
			if done:
				return               # it broke up into the rocks it leaves
			var tint := Color(ore(wi) / 255.0, 0, 0, 1)
			v.put("vx_sf_" + str(q.kind), p, h01(sd) * TAU + t * 0.03, 1.0, tint, z)
			var big := 1.6 if str(q.kind) == "deposit" else 1.0
			v.add_light(p, 40.0 * big, 90.0 * big, Color(g.db.res(ore(wi)).color), 0.9 + 0.35 * sin(t * 1.7 + sd))
		"derelict", "warwreck":
			_wreck(v, q, p, sd, done, t)
		"hideout":
			var a := (h01(sd) - 0.5) * 0.5 + sin(t * 0.1) * 0.04
			v.put("vx_sf_hideout", p, a, 1.0, NONE, 0.0)
			if not done:
				v.add_light(p + Vector2(-8, 40).rotated(a), 30.0, 80.0, Color(0.3, 1.0, 0.55), 1.2)
				# a sentry drone flies its round
				var o := t * 0.5 + sd
				E.mid(v, "vx_fx_wing", p + Vector2(cos(o) * 105.0, sin(o) * 80.0), 34.0, Vector2(-sin(o) * 105.0, cos(o) * 80.0).angle(), 0.8)
			elif since < 6.0:
				Blasts.flame(v, p + Vector2(-4, 44).rotated(a), t, 0.7 * (1.0 - since / 6.0), 0.0, 16.0, p.y + 80.0)
		"rift":
			_rift(v, p, sd, done, since, t)

## A hull broken in two: a trader's long cold, or a warship's still burning.
func _wreck(v, q: Dictionary, p: Vector2, sd: int, done: bool, t: float):
	var war: bool = str(q.kind) == "warwreck"
	var hulls: Array = WAR_HULLS if war else CIV_HULLS
	var hull: String = hulls[sd % hulls.size()]
	var names := halves(hull)
	if names.is_empty():
		v.put("vx_wreck_medium", p, h01(sd) * TAU, 1.0)
		return
	var a := h01(sd) * TAU + t * 0.012
	for k in range(names.size()):
		var side := -1.0 if k == 0 else 1.0
		var ax := Vector2.from_angle(a)
		var off: float = float(v.sprite(names[k]).off)
		var at := p + ax * (off + side * 13.0) + ax.orthogonal() * side * 8.0
		var turn := a + side * (0.28 + 0.03 * sin(t * 0.3 + k))
		var z := 3.0 * (1.0 + sin(t * 0.5 + k * 2.0))
		v.put(names[k], at, turn, 1.0, g.vworld.layer.engines(NONE, 2), z)
		var torn: Vector2 = at - Vector2.from_angle(turn) * side * v.size_of(names[k]).x * 0.42
		if war and not done:
			for n in range(2):
				Blasts.flame(v, torn + Vector2.from_angle(turn + PI * 0.5) * (n * 14.0 - 7.0), t + n * 0.21 + k * 0.13, 0.5 + 0.12 * sin(t * 3.0 + n * 2.0), n * 1.9, 5.0 + z, torn.y + 14.0)
			v.add_light(torn, 26.0, 70.0, Color(1.0, 0.5, 0.18), 1.2 + 0.4 * sin(t * 13.0 + k))
		elif not done and fmod(t * 0.7 + k * 0.45 + h01(sd), 1.0) < 0.12:
			# a live cable shorts across the break
			E.bolt(v, torn, torn - Vector2.from_angle(turn) * side * 22.0, v.energy(Color("#8fd0ff")), sd + int(t * 24.0), 0.35, 12.0, 6.0, torn.y + 12.0)
			v.add_light(torn, 24.0, 60.0, Color(0.55, 0.8, 1.0), 1.8)
	# plates and scraps hang in the gap
	for i in range(5):
		var o := Vector2.from_angle(i * 2.4 + sd) * (18.0 + 34.0 * h01(sd, i + 10))
		Blasts.plate(v, i, p + o, t * (h01(sd, i + 20) - 0.5) * 0.6 + i, 0.35 + 0.3 * h01(sd, i + 30), 6.0 + 4.0 * sin(t * 0.8 + i))

## The two halves of a hull with their torn ends gone cold.
func halves(hull: String) -> Array:
	if cold.has(hull):
		return cold[hull]
	var v = g.vworld.layer
	var out: Array = []
	var s = v.sprite(hull)
	var img: Image = Packed.pixels(s.tex) if s != null and s.get("volume_atlas", false) else null
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
		var fine := float(s.get("fine", 1.0))
		var made: Array = Blasts.slice(img, int(s.w), int(s.h), int(s.depth), 2, hash(hull))
		for k in range(2):
			var o: Image = made[k].img
			var data := o.get_data()
			for m in [Blasts.M_HOT, Blasts.M_BURN]:
				var i := data.find(m)
				while i >= 0:
					if i % 4 == 0:         # the material is in the red channel of a slice
						data[i] = Blasts.M_SOOT
					i = data.find(m, i + 1)
			var nm := "%s~cold_%d" % [hull, k]
			v.sprites[nm] = {"tex": Packed.of(Image.create_from_data(o.get_width(), o.get_height(), false, Image.FORMAT_RGBA8, data), made[k].w, int(s.h), int(s.depth)),
				"w": made[k].w, "h": int(s.h), "depth": int(s.depth), "volume_atlas": true, "fine": fine, "anchors": {},
				"off": (float(made[k].x) + float(made[k].w) * 0.5 - float(s.w) * 0.5) * v.VOXEL * fine}
			out.append(nm)
	cold[hull] = out
	return out

func _rift(v, p: Vector2, sd: int, done: bool, since: float, t: float):
	var tint: Color = v.energy(VIOLET)
	var r := 52.0 * (1.0 + 0.05 * sin(t * 1.9)) * (1.0 + (0.5 * exp(-since * 3.0) if done else 0.0))
	E.loop(v, "hole", p, 12.0, -t * 0.5, r / E.HOLE_R, t, tint)
	E.loop(v, "halo", p, 12.0, t * 0.3, r * 1.35 / E.HALO_R, t, v.energy(VIOLET, -0.2, 0.55), p.y - 30.0)
	v.add_light(p, 30.0, 170.0, VIOLET, 1.6 + 0.5 * sin(t * 5.0))
	# rock caught in its pull goes round it, faster the closer it is
	for i in range(9):
		var d := 62.0 + 44.0 * h01(sd, i)
		var a := h01(sd, i + 40) * TAU + t * 34.0 / d
		v.put("vx_sf_rock_%d" % (i % 4), p + Vector2.from_angle(a) * d, a * 2.0, 0.22 + 0.4 * h01(sd, i + 60), NONE, 8.0 + 8.0 * sin(a * 2.0 + i))
	var beat := int(t * 1.4) + sd
	if fmod(t * 1.4, 1.0) < 0.3:
		E.bolt(v, p, p + Vector2.from_angle(h01(beat, 3) * TAU) * 88.0, tint, beat * 17 + int(t * 22.0), 0.7, 12.0, 14.0, p.y + 40.0)
	if done:
		# charted: a survey buoy keeps watch on it
		var q := p + Vector2(88, 34)
		v.put("vx_sf_buoy", q, t * 0.4, minf(1.0, since * 2.0), NONE, adrift(sd, t)[1])

# ------------------------------------------------------------ things in flight

func _lone(v, t: float, dt: float):
	var keep: Array = []
	for o in lone:
		var u := (t - float(o.t0)) / float(o.dur)
		if u >= 1.0:
			if o.to:
				g.blasts.shock(g.S.player, 46.0, 0.35, TEAL)
			continue
		keep.append(o)
		o.a = float(o.a) + float(o.av) * dt
		var p: Vector2 = o.p
		var sc := float(o.sc)
		var z := float(o.z)
		if o.to:
			# drawn in on a beam, faster as it nears
			var e := u * u
			p = p.lerp(g.S.player, e)
			sc *= 1.0 - 0.75 * e
			z = lerpf(z, 8.0, e)
			E.beam(v, g.S.player, p, v.energy(TEAL), t, 2.4, z + 6.0, "beam", maxf(p.y, g.S.player.y) + 2.0)
		else:
			o.p = p + (o.v as Vector2) * dt
			o.z = z + float(o.vz) * dt
			sc *= clampf((1.0 - u) * 3.0, 0.0, 1.0)
		if g.drawer.visible(p, 60.0):
			v.put(str(o.name), p, float(o.a), sc, o.tint, z)
	lone = keep
