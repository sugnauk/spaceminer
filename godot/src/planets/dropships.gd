extends RefCounted
## Missions play item 7, part 2: dropships and the fighting retreat on
## planet surface jobs. Static helpers over the surface scene `s`
## (src/planets/surface.gd); its state is s.ships (the dropships in the
## air or on the ground) and s.xfil (the way out):
##
##   call_in(s, ...)   a dropship comes down at a spot and lets a squad off
##                     (husks have no ships: they burrow up out of the ground)
##   spot(s, ...)      a clear landing spot
##   step(s, dt)       every frame: dropships coming down, sitting, lifting
##                     off; the enemy's quick reaction force; the lift-off
##   take_off(s)       your ship's ramp: lift off now, or spool the engines
##                     while you hold the ramp when they're on you
##   draw / shade / fx the ships, their shadows, the landing marks
##
## Twists (src/stations/site_twist.gd) land their reinforcements and rival
## crews here, and a bounty who runs heads for a pickup dropship. On a
## bounty, rescue or salvage job above Easy, the holders also call in a
## quick reaction force once you have what you came for: a dropship sets
## down between you and your ship, and you fight your way back. Taking off
## with them on you takes SPOOL_T at the ramp.

const MODELS := {"bandit": "vx_ship_scrapjaw", "wrecker": "vx_ship_scrapjaw", "rust": "vx_rust_frigate", "guard": "vx_ship_halberd"}
const DROP_LEN := 110.0             # wu: a dropship's length on the ground
const Gear := preload("res://src/art/landing_gear.gd")
const HIGH := 560.0                 # wu up where it comes from
const DOWN_T := 4.5                 # s coming down
const SIT_T := 3.5                  # s on the ground once the squad's off
const UP_T := 4.0
const BURROW_T := 3.0               # s of rumbling before husks break out
const QRF_DELAY := 3.5              # s after you have the prize
const QRF_TYPES := ["bounty", "rescue", "salvage"]
const SPOOL_T := 4.0                # s holding the ramp to lift off under fire
const HOT_R := 640.0                # a hostile fighting this close to your ramp means a spool
const HOLD_R := 70.0                # stay this close to the ramp while it spools
const CLEAR := 44.0                 # wu of open ground a dropship needs round its centre

static func setup(s):
	s.ships = []
	s.xfil = {"qrf": false, "qrf_t": -1.0, "squad": [], "spool": -1.0}

## A dropship of foe `fk` (or a burrow, for husks) at `at`: `n` of them
## off once it's down, each `role` ("?" rolls one) and passed to `fix`.
## A pickup comes down empty and waits for its runner.
static func call_in(s, fk: String, n: int, at: Vector2, role := "?", fix := Callable(), pickup := false) -> Dictionary:
	var model := str(MODELS.get(fk, ""))
	var d := {"fk": fk, "n": n, "p": at, "role": role, "fix": fix, "model": model, "k": 1.0, "len": 0.0, "state": "down",
		"t": DOWN_T if model != "" else BURROW_T, "z": HIGH if model != "" else 0.0, "pickup": pickup, "squad": [], "solid": Rect2()}
	if model != "":
		var spr = s.vox.sprite(model)
		var w := float(spr.w) * float(spr.get("fine", 1.0)) if spr != null else 80.0
		d.k = DROP_LEN / maxf(1.0, w * s.V)
		d.len = DROP_LEN
	s.ships.append(d)
	return d

## A clear landing spot about `dist` from `near` (no closer than 200 to your
## ship, none on a cliff or a prop).
static func spot(s, near: Vector2, dist: float, away_from := Vector2.INF, level_of := Vector2.INF) -> Vector2:
	var best := Vector2.INF
	var bs := -1e9
	for k in range(48):
		var a: float = s.rng.randf() * TAU
		var r: float = dist * s.rng.randf_range(0.6, 1.2) if dist > 0.0 else s.rng.randf_range(0.0, 140.0)
		var p: Vector2 = near + Vector2.from_angle(a) * r
		if not _clear(s, p):
			continue
		var sc := 0.0
		if p.distance_to(s.ramp_p) < 220.0:
			sc -= 1000.0
		if level_of != Vector2.INF and absf(s.elev(p) - s.elev(level_of)) > 0.05:
			sc -= 400.0          # on the runner's own terrace, so they can get there
		if away_from != Vector2.INF:
			sc += p.distance_to(away_from) * 0.3
		sc -= absf(p.distance_to(near) - dist) * 0.2
		if sc > bs:
			bs = sc
			best = p
	return best if best != Vector2.INF else s.clear_spot(near)

static func _clear(s, p: Vector2) -> bool:
	if p.x < 8.0 * s.T or p.y < 8.0 * s.T or p.x > float(s.map.w - 8) * s.T or p.y > float(s.map.h - 6) * s.T:
		return false
	var e0: float = s.elev(p)
	for o in [Vector2.ZERO, Vector2(CLEAR, 0), Vector2(-CLEAR, 0), Vector2(0, CLEAR * 0.7), Vector2(0, -CLEAR * 0.7)]:
		var q: Vector2 = p + o
		if s.blocked(q, 10.0) or absf(s.elev(q) - e0) > 0.05:
			return false
	return true

# ------------------------------------------------------------- every frame

static func step(s, dt: float):
	for d in s.ships:
		d.t = float(d.t) - dt
		match str(d.state):
			"down":
				if str(d.model) != "":
					d.z = HIGH * pow(maxf(0.0, float(d.t)) / DOWN_T, 2.0)
				elif s.rng.randf() < dt * 8.0:
					s.sparks.append({"p": d.p + Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(0.0, 30.0), "t": 0.6, "col": Color(0.55, 0.42, 0.3)})
				if float(d.t) <= 0.0:
					_touch(s, d)
			"sit":
				if bool(d.pickup):
					var waiting := false
					for e in s.enemies:
						if e.get("runner", false) and not e.dead:
							waiting = true
					if not waiting:
						_lift(s, d)
				elif float(d.t) <= 0.0:
					_lift(s, d)
			"up":
				d.z = HIGH * pow(1.0 - maxf(0.0, float(d.t)) / UP_T, 2.0)
				if float(d.t) <= 0.0:
					d.state = "gone"
	s.ships = (s.ships as Array).filter(func(d): return str(d.state) != "gone")
	_qrf(s, dt)
	_spool(s, dt)

## Down: the squad comes off the back ramp, spread out.
static func _touch(s, d: Dictionary):
	d.z = 0.0
	d.state = "sit"
	d.t = SIT_T
	var l := float(d.len)
	if str(d.model) != "":
		d.solid = Rect2(d.p - Vector2(l * 0.2, l * 0.42), Vector2(l * 0.4, l * 0.84))
		s.solids.append(d.solid)
		s.shake = maxf(float(s.shake), 0.25)
	else:
		s.shake = maxf(float(s.shake), 0.4)
		for k in range(8):
			s.sparks.append({"p": d.p + Vector2.from_angle(float(k) * 0.8) * 26.0, "t": 0.9, "col": Color(0.6, 0.45, 0.3)})
	for k in range(int(d.n)):
		var off := Vector2(-36.0 + 24.0 * float(k % 4), l * 0.55 + 14.0 + 18.0 * float(k / 4))
		if str(d.model) == "":
			off = Vector2.from_angle(float(k) * TAU / maxf(1.0, float(d.n))) * 22.0
		var e: Dictionary = s.spawn_enemy(d.p + off, 0, str(d.role))
		e.state = "fight"
		e.hunt = true
		e.dropped = true
		if (d.fix as Callable).is_valid():
			(d.fix as Callable).call(e)
		d.squad.append(e)
	s.g.audio.play("clamp", Vector2.ZERO, -2.0)

static func _lift(s, d: Dictionary):
	if str(d.model) == "":
		d.state = "gone"
		return
	d.state = "up"
	d.t = UP_T
	if d.solid != Rect2():
		s.solids.erase(d.solid)
		d.solid = Rect2()

## The pickup for a running bounty: lands well away from you on the far
## side of them; reaching it they're gone.
static func pickup(s, e: Dictionary) -> Vector2:
	var away: Vector2 = e.p + (e.p - s.player.p).normalized() * 380.0
	var p := spot(s, away, 120.0, s.player.p, e.p)
	call_in(s, str(s.mission.get("foe", "bandit")), 0, p, "", Callable(), true)
	return p + Vector2(0, DROP_LEN * 0.55)

# ------------------------------------------------- the way out (extraction)

static func _contract(s) -> Dictionary:
	return s.contract if not s.contract.is_empty() else {}

## The quick reaction force: once you have what you came for on a bounty,
## rescue or salvage job above Easy, they drop a squad between you and
## your ship.
static func _qrf(s, dt: float):
	var m := _contract(s)
	var x: Dictionary = s.xfil
	if m.is_empty() or bool(x.qrf) or bool(m.get("qrf_done", false)) or bool(m.get("tutorial", false)):
		return
	if not str(m.get("type", "")) in QRF_TYPES or int(m.get("tier", 1)) < 2 or s.dead:
		return
	var have := false
	match str(m.type):
		"rescue":
			have = not s.crew.is_empty() and bool(s.crew.following)
		_:
			have = bool(s.objective.get("done", false))
	if not have:
		return
	if float(x.qrf_t) < 0.0:
		x.qrf_t = QRF_DELAY
		return
	x.qrf_t = float(x.qrf_t) - dt
	if float(x.qrf_t) > 0.0:
		return
	x.qrf = true
	m.qrf_done = true
	var mid: Vector2 = s.player.p.lerp(s.ramp_p, 0.5)
	var dist: float = clampf(s.player.p.distance_to(s.ramp_p) * 0.3, 120.0, 260.0)
	var p := spot(s, mid, dist)
	var n: int = mini(5, 2 + int(s.tier_n()) / 2)
	call_in(s, str(m.get("foe", "bandit")), n, p, "?", func(e): x.squad.append(e))
	s.g.audio.play("alert", Vector2.ZERO)
	if str(MODELS.get(str(m.get("foe", "")), "")) != "":
		s.g.notify("They've called in a dropship between you and your ship: fight your way out!", Color("#ff6b4a"))
	else:
		s.g.notify("The ground's moving between you and your ship: more of them are coming up!", Color("#ff6b4a"))

## A hostile fighting close to your ship: lifting off takes a spool.
static func hot(s) -> bool:
	for e in s.enemies:
		if e.dead or e.get("surrendered", false) or str(e.get("role", "")) == "turret":
			continue
		if str(e.state) == "fight" and e.p.distance_to(s.ramp_p) < HOT_R:
			return true
	return false

## Your ship's ramp: lift off at once when it's quiet; with them on you
## the engines spool for SPOOL_T and you hold the ramp. Returns true when
## it lifts off now.
static func take_off(s) -> bool:
	var x: Dictionary = s.xfil
	if float(x.spool) >= 0.0:
		return false
	if not hot(s):
		return true
	x.spool = SPOOL_T
	s.g.audio.play("clamp", Vector2.ZERO)
	s.g.notify("Engines spooling: hold the ramp", Color("#7fd3ff"))
	return false

static func spooling(s) -> bool:
	return float(s.xfil.get("spool", -1.0)) >= 0.0

static func _spool(s, dt: float):
	var x: Dictionary = s.xfil
	if float(x.spool) < 0.0 or s.leaving:
		return
	if s.dead or s.player.p.distance_to(s.ramp_p) > HOLD_R:
		x.spool = -1.0
		if not s.dead:
			s.g.notify("You left the ramp: the engines spool down", Color("#ffb347"))
		return
	x.spool = float(x.spool) - dt
	if float(x.spool) <= 0.0:
		x.spool = -1.0
		s.leave()

## Suit HUD lines: [[text, colour]].
static func hud(s) -> Array:
	var out: Array = []
	var x: Dictionary = s.xfil
	if spooling(s):
		out.append(["Engines spooling: hold the ramp  %.1f s" % float(x.spool), Color("#7fd3ff")])
	if bool(x.qrf):
		var n := 0
		for e in x.squad:
			if not e.dead:
				n += 1
		var coming := false
		for d in s.ships:
			if (d.squad as Array).is_empty() and not bool(d.pickup) and str(d.state) == "down":
				coming = true
		if n > 0 or coming:
			out.append(["Fight your way back to your ship" + ("  ·  %d from the dropship" % n if n > 0 else "  ·  dropship inbound"), Color("#ff8a4a")])
	return out

# ------------------------------------------------------------- drawing

static func draw(s, v):
	for d in s.ships:
		if str(d.model) == "":
			continue
		var c: Vector2 = d.p
		var l := float(d.len)
		if not s.visible_at(c, l + 40.0) and float(d.z) < 1.0:
			continue
		var gl: float = s.ground_lift(c)
		v.put(str(d.model), c, -PI * 0.5, float(d.k), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), gl + 3.0 + float(d.z), c.y + l * 0.45)
		Gear.fly_by(v, str(d.model), c, -PI * 0.5, float(d.k), float(d.z), gl, c.y + l * 0.45, str(d.state) != "sit" and float(d.z) > 0.5, s.t)
		if str(d.state) != "sit":
			v.add_light(c, gl + float(d.z), 150.0, Color(0.45, 0.75, 1.0), 1.3)
		else:
			# the open ramp's light
			v.add_light(c + Vector2(0, l * 0.5), gl + 16.0, 110.0, Color(1.0, 0.55, 0.3), 0.9)

static func shade(s):
	for d in s.ships:
		if str(d.model) == "" or not s.visible_at(d.p, float(d.len)):
			continue
		var h := float(d.z) / HIGH
		s._shadow(d.p, float(d.len) * 0.42 * (1.0 + h * 0.6), 0.9 * (1.0 - h * 0.75))

## A red ring where a dropship is coming down (or the ground is heaving),
## so you see where they'll come from.
static func fx(s, vt: float):
	for d in s.ships:
		if str(d.state) != "down":
			continue
		var c: Vector2 = d.p - Vector2(0, s.ground_lift(d.p) * vt)
		var pulse := fmod(float(s.t) * 1.4, 1.0)
		var col := Color(1.0, 0.35, 0.2) if not bool(d.pickup) else Color(1.0, 0.7, 0.3)
		s.fx_node.draw_arc(c, 30.0 + 30.0 * pulse, 0.0, TAU, 40, Color(col, 0.6 * (1.0 - pulse)), 2.0)
		s.fx_node.draw_arc(c, 34.0, 0.0, TAU, 40, Color(col, 0.35), 1.2)
