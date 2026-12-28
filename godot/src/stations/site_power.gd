extends RefCounted
## Missions play item 2: a deserted station's power and air. Static helpers
## over the site scene `s` (derelict.gd), like site_furnish.gd and
## site_twist.gd, so the scene only carries hooks:
##
##   setup(s)          after generate(), before the nav grids: seals, the
##                     breaker, the sentry turrets, the airless sections
##   step(s, dt)       every frame: your suit's air, the power coming back
##   turret(s, e, dt)  step_enemy() for a sentry turret
##   near(s) / use(s)  the breaker's prompt and throwing it
##   hud(s)            extra Suit HUD objective lines
##   air(s)            the Suit HUD's air readout ([] when full and safe)
##   draw(s, v)        the breaker, the blast doors, wrecked turrets
##   paint(s, lm)      paint_light(): the breaker's lamp, red depressurised
##                     beacons in vented modules
##
## A ring station (site_layout.gd _ring) whose power is long gone: the
## goal module (and sometimes one more) is sealed behind blast doors that
## block movement, sight and shots. The breaker sits in a module you can
## reach. Throwing it opens the doors, brings the lamps up (derelict.gd
## lamp_light() and light_mood() read powered()) and, a moment later, wakes
## the sentry turrets, one of them in the breaker's own module.
## No air round the blown-out ring sections, ever; one or two vented modules
## have none until the power brings life support back. Out of the air your
## suit runs on its own supply (AIR_MAX s), then you start to suffocate.
## What lasts between visits is on the contract (powered).

const T := 24.0                     # derelict.gd tile size
const AIR_MAX := 45.0               # s of suit air
const AIR_REFILL := 15.0            # s of air back per second in a pressurised section
const AIR_LOW := 15.0               # the suit warns below this
const SUFFOCATE := 7.0              # hp a second once the tank is empty
const BREACH_R := 5.5               # tiles round a breach with no air
const BREAKER_R := 34.0
const DOOR_T := 1.2                 # s from the breaker to the doors opening
const WAKE_T := 2.4                 # s from the breaker to the turrets waking
const SCALE := 1.1                  # turrets drawn a little over life size, so they read at a glance
const TURRET := {"hp": 70.0, "dmg": 5.0, "range": 430.0, "turn": 2.4, "burst": 4, "gap": 0.11, "rest": 1.5, "aim": 0.12}

static func applies(s) -> bool:
	return not s.ship_mode and not s.plan.is_empty() and not s.mission.has("after_of") and str(s.plan.get("theme", "")) == "derelict" \
		and str(s.mission.get("type", "")) != "prison"

## Is the station's power on? (false where there is no power system)
static func on(s) -> bool:
	return not s.power.is_empty() and bool(s.power.on)

# ------------------------------------------------------------- setup

static func setup(s):
	s.power = {}
	if not applies(s):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0x90e7
	var pw := {"on": bool(s.mission.get("powered", false)), "t": -1.0, "open": false, "woke": false,
		"seals": [], "breaker": Vector2.INF, "broom": -1, "vac": {}, "vent": {}, "vrooms": [],
		"air": AIR_MAX, "warned": "", "turrets": []}
	s.power = pw
	# the rooms to seal: the goal, and on harder jobs a store room too
	var want: Array = [s.goal_room]
	var side: Array = []
	for i in range(s.rooms.size()):
		if i != s.start_room and i != s.goal_room and not bool(s.plan.rooms[i].big):
			side.append(i)
	if int(s.tier_n()) >= 2 and side.size() >= 3 and r.randf() < 0.6:
		want.append(side[r.randi() % side.size()])
	var blocked := {}
	for ri in want:
		var cut := _seal_tiles(s, ri)
		if cut.is_empty():
			continue
		var trial := blocked.duplicate()
		for q in cut:
			trial[q] = true
		var seen := _reach(s, trial)
		var rc := Vector2i(_c(s.rooms[ri]))
		var sc := Vector2i(_c(s.rooms[s.start_room]))
		if seen.has(rc) or not seen.has(sc):
			continue      # it leaks round, or it would shut you in: leave it open
		blocked = trial
		pw.seals.append({"room": ri, "tiles": cut})
	# a doorway seal blocks like a wall until the power is back
	for sl in pw.seals:
		sl.rects = []
		for q in sl.tiles:
			var rc2 := Rect2(Vector2(q) * T, Vector2(T, T))
			sl.rects.append(rc2)
			if not pw.on:
				s.solids.append(rc2)
	# the breaker: a module you can walk to (props and all), well away from
	# the airlock
	s.build_nav()
	var best := -1
	var bd := -1.0
	for i in range(s.rooms.size()):
		if i == s.start_room or _sealed(pw, i) or s.path_to(s.exit_p, s.room_centre(i)).size() <= 1:
			continue
		var d := float(s.plan.dist[i]) + (0.0 if bool(s.plan.rooms[i].big) else 0.6) + r.randf() * 0.5
		if d > bd:
			bd = d
			best = i
	if best >= 0:
		pw.broom = best
		pw.breaker = _wall_spot(s, best, r)
		s.solids.append(Rect2(pw.breaker - Vector2(12, 6), Vector2(24, 12)))
	# the airless sections: round each breach, and one or two vented modules
	for q in s.plan.get("breaches", []):
		var c := Vector2i((q as Vector2).floor())
		var rr := int(ceil(BREACH_R))
		for y in range(c.y - rr, c.y + rr + 1):
			for x in range(c.x - rr, c.x + rr + 1):
				var t := Vector2i(x, y)
				if s.tiles.has(t) and Vector2(t).distance_to(Vector2(c)) <= BREACH_R and _room_of(s, t) < 0:
					pw.vac[t] = true
	var pool: Array = side.filter(func(i): return i != pw.broom and not _sealed(pw, i))
	var nv := mini(pool.size(), 1 + (1 if int(s.tier_n()) >= 3 else 0))
	for k in range(nv):
		var ri: int = pool.pop_at(r.randi() % pool.size())
		pw.vrooms.append(ri)
		var rect: Rect2i = s.rooms[ri]
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				pw.vent[Vector2i(x, y)] = true
	# sentry turrets: one beside the breaker, then the goal, then the hub
	var spots: Array = []
	if best >= 0:
		spots.append(best)
	spots.append(s.goal_room)
	for i in range(s.rooms.size()):
		if bool(s.plan.rooms[i].big) and not spots.has(i):
			spots.append(i)
	var nt := mini(spots.size(), 1 + (1 if int(s.tier_n()) >= 2 else 0) + (1 if int(s.tier_n()) >= 4 else 0))
	for k in range(nt):
		var ri: int = spots[k]
		var rect: Rect2i = s.rooms[ri]
		var p: Vector2 = s.room_centre(ri) + Vector2(r.randf_range(-0.3, 0.3) * rect.size.x, r.randf_range(-0.25, 0.25) * rect.size.y) * T
		if ri == best:
			p = pw.breaker + Vector2(r.randf_range(-2.5, 2.5) * T, T * 3.0)
			if not s.in_room(p, ri):
				p = s.room_centre(ri)
		if s.art() != null:
			p = _outlook(s, ri, p, r)
		_turret(s, s.clear_spot(p), ri)
	# nobody was standing where the breaker or a turret went
	for e in s.enemies:
		if str(e.role) != "turret":
			e.p = s.clear_spot(e.p)
	if pw.on:
		pw.open = true
		pw.woke = true

## The doorway tiles of room ri, each widened across its corridor (the
## corridors are three tiles wide, a ring arc can be four).
static func _seal_tiles(s, ri: int) -> Array:
	var rect: Rect2i = s.rooms[ri]
	if s.plan.has("cuts"):
		return s.plan.cuts[ri]      # drawn by hand: every opening is known (site_art.gd)
	var out: Array = []
	for dc in s.plan.doors:
		var d: Vector2i = dc
		if not rect.grow(1).has_point(d) or rect.has_point(d) or not s.tiles.has(d):
			continue
		var row := d.y < rect.position.y or d.y >= rect.end.y
		var step := Vector2i(1, 0) if row else Vector2i(0, 1)
		for sgn in [1, -1]:
			for k in range(0 if sgn == 1 else 1, 5):
				var q: Vector2i = d + step * k * sgn
				if not s.tiles.has(q) or _room_of(s, q) >= 0:
					break
				if not out.has(q):
					out.append(q)
	return out

static func _reach(s, blocked: Dictionary) -> Dictionary:
	var from := Vector2i(_c(s.rooms[s.start_room]))
	var seen := {from: true}
	var q: Array = [from]
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if s.tiles.has(n) and not seen.has(n) and not blocked.has(n):
				seen[n] = true
				q.append(n)
	return seen

static func _sealed(pw: Dictionary, ri: int) -> bool:
	for sl in pw.seals:
		if int(sl.room) == ri:
			return true
	return false

static func _room_of(s, t: Vector2i) -> int:
	for i in range(s.rooms.size()):
		if (s.rooms[i] as Rect2i).has_point(t):
			return i
	return -1

static func _c(r: Rect2i) -> Vector2:
	return Vector2(r.position) + Vector2(r.size) * 0.5

## A spot against room ri's back (north) wall, clear of its doorways.
static func _wall_spot(s, ri: int, r: RandomNumberGenerator) -> Vector2:
	var rect: Rect2i = s.rooms[ri]
	var best := Vector2(_c(rect).x, rect.position.y + 0.55) * T
	if s.art() != null:
		return _free_wall(s, ri, r, best)
	for k in range(12):
		var x := r.randi_range(rect.position.x + 2, rect.end.x - 3)
		var ok: bool = s.tiles.has(Vector2i(x, rect.position.y)) and not s.tiles.has(Vector2i(x, rect.position.y - 1))
		for dc in s.plan.doors:
			if Vector2(dc).distance_to(Vector2(x, rect.position.y)) < 3.5:
				ok = false
		var sp := Vector2(x + 0.5, rect.position.y + 0.55) * T
		if ok and s.path_to(s.exit_p, sp + Vector2(0, T * 0.6)).size() > 1:
			return sp
	return best

## A turret's place in a hand-drawn room: near p with open floor in front of
## it, and off the one spot the room keeps clear.
static func _outlook(s, ri: int, p: Vector2, r: RandomNumberGenerator) -> Vector2:
	var c: Vector2 = s.room_centre(ri)
	for k in range(60):
		var q := p + Vector2.from_angle(r.randf() * TAU) * float(k) * 3.0
		var foot := q + Vector2(0, T * 2.0)
		if s.in_room(q, ri) and q.distance_to(c) > T * 2.0 and not s.blocked(q, 12.0) and not s.blocked(foot, 9.0) and s.los(q, foot):
			return q
	return c + Vector2.from_angle(r.randf() * TAU) * T * 2.4

## A breaker's place in a hand-drawn room, whose wall may be round and is lined with
## furniture: any clear stretch of its north wall, else beside its middle.
static func _free_wall(s, ri: int, r: RandomNumberGenerator, best: Vector2) -> Vector2:
	var rect: Rect2i = s.rooms[ri]
	var body: Dictionary = s.art().body
	var spots: Array = []
	for x in range(rect.position.x, rect.end.x):
		var y := rect.position.y + rect.size.y / 2
		while int(body.get(Vector2i(x, y - 1), -1)) == ri:
			y -= 1
		var sp := Vector2(x + 0.5, y + 0.55) * T
		var box := Rect2(sp - Vector2(16, 8), Vector2(32, 16))
		if s.tiles.has(Vector2i(x, y - 1)) or (s.solids + s.covers).any(func(q): return (q as Rect2).intersects(box)):
			continue
		if s.plan.doors.any(func(q): return Vector2(q).distance_to(Vector2(x, y)) < 2.5) or s.blocked(sp + Vector2(0, T * 0.8), 7.0):
			continue
		spots.append(sp)
	while not spots.is_empty():
		var sp: Vector2 = spots.pop_at(r.randi() % spots.size())
		if s.path_to(s.exit_p, sp + Vector2(0, T * 0.8)).size() > 1:
			return sp
	return s.clear_spot(s.room_centre(ri) + Vector2(T * 1.5, -T)) if s.path_to(s.exit_p, best).size() <= 1 or s.blocked(best, 7.0) else best

static func _turret(s, p: Vector2, ri: int):
	var td: Dictionary = s.td()
	var e: Dictionary = s.spawn_enemy(p, ri, "turret")
	e.p = p
	e.hp = float(TURRET.hp) * float(td.hp) + 15.0 * float(s.tier_n())
	e.max_hp = e.hp
	e.dmg = float(TURRET.dmg) * float(td.dmg)
	e.range = float(TURRET.range)
	e.speed = 0.0
	e.dormant = not bool(s.power.on)
	e.shots = 0
	e.name = "Sentry turret"
	e.face = PI * 0.5
	# the pedestal stands in the way but gives no cover (centred on it)
	s.covers.append(Rect2(p - Vector2(8, 6), Vector2(16, 12)))
	s.power.turrets.append(e)

# ------------------------------------------------------------- play

static func step(s, dt: float):
	var pw: Dictionary = s.power
	if pw.is_empty() or s.dead:
		return
	# the power coming back: doors first, then the turrets
	if bool(pw.on) and float(pw.t) >= 0.0:
		pw.t = float(pw.t) + dt
		if not bool(pw.open) and float(pw.t) >= DOOR_T:
			_open(s)
		if not bool(pw.woke) and float(pw.t) >= WAKE_T:
			_wake(s)
	# your suit's air
	var p: Vector2 = s.player.p
	if vacuum(s, p):
		if str(pw.warned) == "":
			pw.warned = "in"
			s.g.audio.play("alert", Vector2.ZERO, -8.0)
			s.g.notify("No air in this section: your suit is on its own supply (%d s). Get back to a pressurised section to refill" % int(AIR_MAX), Color("#7fd8ff"))
		pw.air = maxf(0.0, float(pw.air) - dt)
		if float(pw.air) < AIR_LOW and str(pw.warned) == "in":
			pw.warned = "low"
			s.g.audio.play("alert", Vector2.ZERO, -4.0)
			s.g.notify("Suit air low: get out of the vacuum", Color("#ff8a4a"))
		if float(pw.air) <= 0.0 and not (s.g.get("devmode") != null and s.g.devmode.god()):
			s.player.hp = float(s.player.hp) - SUFFOCATE * dt
			s.hurt_flash = maxf(float(s.hurt_flash), 0.5)
			if float(s.player.hp) <= 0.0:
				s.die()
	else:
		pw.air = minf(AIR_MAX, float(pw.air) + AIR_REFILL * dt)
		if str(pw.warned) == "low" and float(pw.air) >= AIR_MAX:
			pw.warned = "in"
	# walking up to a sealed door in the dark: say what it needs
	if not bool(pw.open) and not bool(pw.get("told", false)):
		for sl in pw.seals:
			for rc in sl.rects:
				if (rc as Rect2).grow(T * 1.5).has_point(p):
					pw.told = true
					s.g.notify("Blast door sealed: no power. Find the station's breaker", Color("#ffd27a"))
					break

## Is there no air at p? Round the breaches always; in a vented module
## until the power brings life support back.
static func vacuum(s, p: Vector2) -> bool:
	var pw: Dictionary = s.power
	if pw.is_empty():
		return false
	var t := Vector2i(floori(p.x / T), floori(p.y / T))
	return pw.vac.has(t) or (pw.vent.has(t) and not bool(pw.on))

## Throw the breaker (instant: everything at once, for tests and revisits).
static func restore(s, instant := false):
	var pw: Dictionary = s.power
	if pw.is_empty() or bool(pw.on):
		return
	pw.on = true
	pw.t = 0.0
	var m: Dictionary = s.mission
	m.powered = true
	s.relight()
	s.baked_scale = Vector2.ZERO          # rebake the floor under the new light
	if instant:
		_open(s)
		_wake(s)
		return
	s.g.audio.play("pulse", Vector2.ZERO)
	s.Air.pulse(s, pw.breaker, Color(0.55, 0.85, 1.0), 420.0, 1.8)
	s.sparks.append({"p": pw.breaker, "t": 0.8, "col": Color(0.6, 0.9, 1.0)})
	var tell := "Power restored: the lights are coming up"
	if not (pw.seals as Array).is_empty():
		tell += " and the blast doors are opening"
	if not (pw.vrooms as Array).is_empty():
		tell += ". Life support is back in the vented modules"
	s.g.notify(tell, Color("#a7e2d6"))

static func _open(s):
	var pw: Dictionary = s.power
	pw.open = true
	for sl in pw.seals:
		for rc in sl.rects:
			s.solids.erase(rc)
			s.sparks.append({"p": (rc as Rect2).get_center(), "t": 0.5, "col": Color(1.0, 0.75, 0.3)})
	if not (pw.seals as Array).is_empty():
		s.g.audio.play("clamp", Vector2.ZERO)
		s.build_nav()

static func _wake(s):
	var pw: Dictionary = s.power
	pw.woke = true
	var n := 0
	for e in pw.turrets:
		if not e.dead:
			e.dormant = false
			e.state = "fight"
			e.cool = 0.6
			n += 1
	if n > 0 and float(pw.t) > 0.0:
		s.g.audio.play("alert", Vector2.ZERO)
		s.g.notify("Station defences online: %d sentry turret%s woke with the power" % [n, "" if n == 1 else "s"], Color("#ff8a4a"))

## A sentry turret's turn: asleep without power; awake, it swings round to
## the nearest target it can see and fires bursts.
static func turret(s, e: Dictionary, dt: float):
	e.moving = false
	if bool(e.get("dormant", false)) or s.dead:
		return
	e.cool = float(e.cool) - dt
	var best := {}
	var bd := float(e.range)
	var cands: Array = [{"p": s.player.p, "ally": null}]
	for a in s.allies:
		if not a.down:
			cands.append({"p": a.p, "ally": a})
	for c in cands:
		var d: float = e.p.distance_to(c.p)
		if d < bd and s.los(e.p, c.p) and not s.smoked(e.p, c.p):
			bd = d
			best = c
	if best.is_empty():
		e.shots = 0
		e.face = float(e.face) + dt * 0.5          # sweeping
		return
	var want: float = (best.p - e.p).angle()
	e.face = s.turn(float(e.face), want, dt, float(TURRET.turn))
	if absf(angle_difference(float(e.face), want)) > float(TURRET.aim) or float(e.cool) > 0.0:
		return
	var a: float = float(e.face) + s.rng.randf_range(-1.0, 1.0) * float(s.td().spread) * 0.8
	var v := Vector2.from_angle(a)
	s.bullets.append({"p": e.p + v * 14.0, "v": v * s.BULLET_SPEED * 0.75, "dmg": float(e.dmg), "player": false,
		"life": float(e.range) / (s.BULLET_SPEED * 0.75), "col": Color("#ff3b3b")})
	s.feel.other_shot(e, a, "smg", Color("#ff3b3b"))
	e.shots = int(e.shots) + 1
	if int(e.shots) >= int(TURRET.burst):
		e.shots = 0
		e.cool = float(TURRET.rest)
	else:
		e.cool = float(TURRET.gap)
	if int(e.shots) == 1:
		s.alert_near(e.p, s.hear_r() * 0.6)

static func near(s) -> bool:
	var pw: Dictionary = s.power
	if pw.is_empty() or bool(pw.on) or pw.breaker == Vector2.INF:
		return false
	if s.player.p.distance_to(pw.breaker + Vector2(0, T * 0.6)) < BREAKER_R:
		s.near = {"kind": "breaker"}
		s.prompt = s.g.controls.prompt("interact") + " Restore power"
		return true
	return false

static func use(s):
	restore(s)

# ------------------------------------------------------------- show

static func hud(s) -> Array:
	var pw: Dictionary = s.power
	var out: Array = []
	if pw.is_empty():
		return out
	if not bool(pw.on) and pw.breaker != Vector2.INF:
		var why := "sections are sealed" if not (pw.seals as Array).is_empty() else "the station is dark"
		out.append(["Restore power at the breaker: %s" % why, Color("#ffd27a")])
	var n := 0
	for e in pw.turrets:
		if not e.dead and not e.get("dormant", false):
			n += 1
	if n > 0:
		out.append(["Sentry turrets active: %d" % n, Color("#ff8a4a")])
	return out

## [text, colour] for the Suit HUD's vitals, or [] while your tank is full
## and you're breathing station air.
static func air(s) -> Array:
	var pw: Dictionary = s.power
	if pw.is_empty():
		return []
	var a: float = float(pw.air)
	var out := vacuum(s, s.player.p)
	if not out and a >= AIR_MAX - 0.01:
		return []
	if a <= 0.0:
		return ["NO AIR: SUFFOCATING", Color("#ff4a4a")]
	var col := Color("#7fd8ff") if a >= AIR_LOW else Color("#ff8a4a")
	return ["%s %d S" % ["SUIT AIR" if out else "AIR REFILLING", int(ceilf(a))], col]

static func draw(s, v):
	var pw: Dictionary = s.power
	if pw.is_empty():
		return
	if pw.breaker != Vector2.INF and s.visible_at(pw.breaker, 40.0):
		var bp: Vector2 = pw.breaker
		v.put("vx_ds_breaker_on" if bool(pw.on) else "vx_ds_breaker", bp, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, bp.y)
	if not bool(pw.open):
		for sl in pw.seals:
			for q in sl.tiles:
				var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
				if not s.visible_at(c, 40.0):
					continue
				var rect: Rect2i = s.rooms[int(sl.room)]
				var row: bool = q.y < rect.position.y or q.y >= rect.end.y
				v.put("vx_ds_door_ew" if row else "vx_ds_door_ns", c, 0.0, 1.0, s.tint(s.RUST_SLOT), 0.0, c.y + 0.05)
	for e in pw.turrets:
		if e.dead and s.visible_at(e.p, 30.0):
			v.put("vx_ds_turret_base", e.p, 0.0, SCALE, Color(0, 0, 0, 1), 0.0, e.p.y)

## Called from derelict.gd draw_enemy() for a live turret.
static func draw_turret(s, v, e: Dictionary):
	var tn := Color(0, 0, 0.6 * float(e.hit), 1)
	v.put("vx_ds_turret_base", e.p, 0.0, SCALE, tn, 0.0, e.p.y)
	var asleep: bool = bool(e.get("dormant", false))
	v.put("vx_ds_turret_off" if asleep else "vx_ds_turret_head", e.p, float(e.face), SCALE, tn, (10.0 if not asleep else 8.5) * SCALE, e.p.y + 0.12)
	if not asleep:
		v.add_light(e.p + Vector2.from_angle(float(e.face)) * 7.0, 14.0, 26.0, Color(1.0, 0.25, 0.2), 0.6)

## paint_light(): a lamp over the breaker so you can find it in the dark,
## red depressurised beacons in vented modules until the air is back.
static func paint(s, lm):
	var pw: Dictionary = s.power
	if pw.is_empty():
		return
	if pw.breaker != Vector2.INF:
		lm.pool(pw.breaker + Vector2(0, T * 0.5), T * 1.8, Color(0.4, 1.0, 0.6) if bool(pw.on) else Color(1.0, 0.35, 0.25), 0.7)
	if not bool(pw.on):
		for ri in pw.vrooms:
			lm.pool(s.room_centre(ri), T * 2.6, Color(1.0, 0.2, 0.15), 0.45)
