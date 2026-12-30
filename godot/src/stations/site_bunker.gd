extends RefCounted
## Missions play item 5: bunker assaults. Static helpers over the site scene
## `s` (derelict.gd), like site_power.gd and site_stealth.gd, so the scene
## only carries hooks:
##
##   setup(s)            after site_stealth, before the loot: the command
##                       bunker's armoured doors, the demolitions locker,
##                       the comms relay and the gun nests
##   step(s, dt)         every frame: charges burning down, cutting the
##                       relay, the relay calling reinforcements in
##   turret(s, e, dt)    step_enemy() for a gun nest
##   front(e, from)      hurt_enemy(): a shot that hits the gun shield
##   alarm(s)            raise_alarm(): true when the bunker answers it
##                       itself (its relay, not a team at the airlock)
##   near(s) / use(s)    prompts for a door, a gun nest, the locker, the relay
##   hud(s)              extra Suit HUD objective lines
##   draw(s, v)          doors, charges, the locker, the relay, wrecked guns
##   draw_gun(s, v, e)   draw_enemy() for a live gun nest
##   paint(s, lm)        paint_light(): lamps over the relay and the locker
##   quiet(s)            tests: the doors open and the relay cut
##
## A bunker (site_layout.gd _bunker: trench lines, blockhouses, zigzag
## communication trenches, the command bunker past the last line) is held
## like a fieldwork. Gun nests sit inside the blockhouses where a trench
## comes up from the south, covering it: an armoured gun that swings only
## so far either side (ARC) and shrugs off most of what hits its shield
## (FRONT). The zigzags are your cover on the way up; take a nest from the
## side, lob a grenade into it, or set a breach charge on it from behind.
## The command bunker's armoured doors need a breach charge: you bring
## CHARGES, the demolitions locker in the armoury holds CACHE more. The blast
## blows the door in and stuns everyone inside for STUN s, so breach and
## clear. Once the bunker knows you're there its comms relay calls a squad
## up from the rear trenches every WAVE_GAP s (the first after CALL_T),
## WAVES() times in all. Cut it at its cabinet (CUT_T s) or shoot it out
## and nobody comes, the alarm included. What lasts between visits is on the
## contract (bk_open, bk_cut, bk_charges, bk_cache).

const SitePower := preload("res://src/stations/site_power.gd")
const T := 24.0                     # derelict.gd tile size
const ARC := 1.05                   # rad either side of where a gun nest points
const FRONT := 0.75                 # rad off the muzzle that the gun shield covers
const FRONT_PASS := 0.3             # share of a shot on the shield that gets through
const GUN := {"hp": 85.0, "dmg": 5.5, "range": 420.0, "turn": 2.2, "burst": 6, "gap": 0.09, "rest": 1.7, "aim": 0.1, "react": 0.7}
const GUN_Z := 6.0                  # the gun's height on its post (voxels)
const CHARGES := 2                  # breach charges you bring
const CACHE := 2                    # more in the demolitions locker
const FUSE := 3.0                   # s from setting a charge to the blast
const BLAST_R := 80.0
const BLAST_DMG := 95.0
const STUN := 3.0                   # s the breach stuns everyone in the command bunker
const PLANT_R := 1.6 * T            # this close to the door to set a charge
const USE_R := 34.0
const CUT_T := 3.0                  # s at the relay cabinet to cut it
const RELAY_HP := 60.0
const RELAY_HIT := 13.0             # a bullet this close hits the relay
const CALL_T := 14.0                # s from the bunker being alerted to the first squad
const WAVE_GAP := 40.0              # s between squads while the relay is up

static func applies(s) -> bool:
	return not s.ship_mode and not s.plan.is_empty() and not s.mission.has("after_of") and str(s.plan.get("theme", "")) == "bunker"

## How many squads the relay calls up before the rear trenches run dry.
static func waves(s) -> int:
	return 1 + int(s.tier_n()) / 2

static func squad(s) -> int:
	return 2 + int(s.tier_n()) / 2

# ------------------------------------------------------------- setup

static func setup(s):
	s.bunker = {}
	if not applies(s):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0xb0c4
	var m: Dictionary = s.mission
	var bk := {"open": bool(m.get("bk_open", false)), "charges": int(m.get("bk_charges", CHARGES)),
		"locks": [], "locker": {}, "relay": {}, "guns": [], "armed": [], "cut": bool(m.get("bk_cut", false)),
		"call": -1.0, "waves": 0, "cutting": {}, "told": false, "rear": []}
	s.bunker = bk
	# the command bunker's armoured doors (only where shutting them can't
	# leak round or shut you in)
	var cut: Array = SitePower._seal_tiles(s, s.goal_room)
	if not cut.is_empty() and not bool(bk.open):
		var trial := {}
		for q in cut:
			trial[q] = true
		var seen: Dictionary = SitePower._reach(s, trial)
		if not seen.has(Vector2i(SitePower._c(s.rooms[s.goal_room]))):
			var rects: Array = []
			for q in cut:
				rects.append(Rect2(Vector2(q) * T, Vector2(T, T)))
			bk.locks.append({"room": s.goal_room, "tiles": cut, "rects": rects})
	for lk in bk.locks:
		for rc in lk.rects:
			s.solids.append(rc)
	s.build_nav()
	# rooms you can walk to with the doors shut
	var open_rooms: Array = []
	for i in range(s.rooms.size()):
		if i != s.start_room and i != s.goal_room and s.path_to(s.exit_p, s.room_centre(i)).size() > 1:
			open_rooms.append(i)
	# the demolitions locker: the armoury, else a room well up the lines
	var lroom := _pick(s, open_rooms, "armory", r, -1)
	if lroom >= 0:
		var lp: Vector2 = SitePower._wall_spot(s, lroom, r)
		bk.locker = {"p": lp, "room": lroom, "taken": bool(m.get("bk_cache", false))}
		s.solids.append(Rect2(lp - Vector2(11, 6), Vector2(22, 12)))
	elif not bk.locks.is_empty():
		_unlock(s)          # nowhere to keep spare charges: no doors to blow
	# the comms relay: the relay room, else another room up the lines
	var rroom := _pick(s, open_rooms, "relay", r, lroom)
	if rroom >= 0:
		var rp: Vector2 = SitePower._wall_spot(s, rroom, r)
		if lroom == rroom and rp.distance_to(bk.locker.p) < T * 2.0:
			rp = SitePower._wall_spot(s, rroom, r)
		bk.relay = {"p": rp, "room": rroom, "hp": RELAY_HP}
		s.solids.append(Rect2(rp - Vector2(12, 6), Vector2(24, 12)))
	else:
		bk.cut = true
	# where the relay's squads come up from: the rooms furthest up the lines
	bk.rear = open_rooms.duplicate()
	bk.rear.sort_custom(func(a, b): return s.room_centre(a).y < s.room_centre(b).y)
	bk.rear = bk.rear.slice(0, 3)
	# gun nests: where a trench comes up from the south and opens into a
	# line or a blockhouse, covering it (never in sight of the airlock)
	var spots: Array = _nest_spots(s)
	var tier: int = s.tier_n()
	var want := mini(spots.size(), 1 + (1 if tier >= 2 else 0) + (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0))
	var goal_spot := spots.filter(func(sp): return int(sp.room) == s.goal_room)
	var line := spots.filter(func(sp): return int(sp.room) != s.goal_room)
	# the open ground before the second line has the first of them at its far end
	var ground := range(s.rooms.size()).filter(func(i): return s.site_kind(i) == "field")
	var field := Vector2.INF
	if not ground.is_empty():
		var fr: Rect2i = s.rooms[ground[0]]
		field = Vector2(fr.position.x + fr.size.x * 0.5, fr.position.y + 0.9) * T
		if s.los(field, s.exit_p) or s.los(field, s.room_centre(s.start_room)):
			field = Vector2.INF
		else:
			want = maxi(1, want)
			line = line.filter(func(sp): return (sp.p as Vector2).distance_to(field) > 8.0 * T)
	line.sort_custom(func(a, b): return a.p.y > b.p.y)          # the first line first
	var pick: Array = []
	if tier >= 3 and not goal_spot.is_empty() and not bk.locks.is_empty():
		pick.append(goal_spot[0])          # one more covering the doors you blow
	if field.is_finite():
		pick.append({"p": field, "room": ground[0]})
	var n_line := mini(line.size(), want - pick.size())
	for k in range(n_line):
		# spread down the lines, the first one always on the first line
		var at := int(round(float(k) * float(line.size() - 1) / maxf(1.0, float(n_line - 1)))) if n_line > 1 else 0
		if not pick.has(line[at]):
			pick.append(line[at])
	for sp in pick:
		_gun(s, sp.p, int(sp.room))

## Where a narrow trench running north opens into something wider: a nest
## there covers the straight run below. Sorted by how long that run is.
static func _nest_spots(s) -> Array:
	var cands: Array = []
	var sc: Vector2 = s.room_centre(s.start_room)
	for q in s.tiles:
		var t: Vector2i = q
		var below := t + Vector2i(0, 1)
		if not s.tiles.has(below) or _width(s, t) < _width(s, below) + 3:
			continue
		var run := 0
		for k in range(1, 11):
			if not s.tiles.has(t + Vector2i(0, k)):
				break
			run += 1
		if run < 4 or SitePower._room_of(s, below) >= 0 or SitePower._room_of(s, below + Vector2i(0, 2)) >= 0:
			continue          # a trench below, not the floor of a room
		var p := Vector2(t.x + 0.5, t.y - 0.1) * T
		var ri: int = SitePower._room_of(s, t)
		if ri == s.start_room or p.distance_to(s.exit_p) < 10.0 * T or s.los(p, s.exit_p) or s.los(p, sc):
			continue
		if not (s.floor_at(p + Vector2(-T, 0)) and s.floor_at(p + Vector2(T, 0)) and s.floor_at(p - Vector2(0, T * 0.6))):
			continue
		if ri < 0:
			ri = _nearest_room(s, p)
		cands.append({"p": p, "room": ri, "run": run})
	cands.sort_custom(func(a, b): return int(a.run) > int(b.run) or (int(a.run) == int(b.run) and a.p.y > b.p.y))
	# one per opening: drop any close to a better one
	var out: Array = []
	for c in cands:
		var near := false
		for o in out:
			if (o.p as Vector2).distance_to(c.p) < 5.0 * T:
				near = true
				break
		if not near:
			out.append(c)
	return out

## How wide the floor is across row t.y through t.
static func _width(s, t: Vector2i) -> int:
	var n := 1
	for dx in [1, -1]:
		var x: int = t.x + dx
		while s.tiles.has(Vector2i(x, t.y)) and absi(x - t.x) < 20:
			n += 1
			x += dx
	return n

static func _nearest_room(s, p: Vector2) -> int:
	var best := 0
	for i in range(s.rooms.size()):
		if s.room_centre(i).distance_to(p) < s.room_centre(best).distance_to(p):
			best = i
	return best

## A room for a fitting: one of `kind` if there is one, else one far up
## the lines (not `but`).
static func _pick(s, rooms: Array, kind: String, r: RandomNumberGenerator, but: int) -> int:
	var best := -1
	var bd := -INF
	for i in rooms:
		if i == but:
			continue
		var d := float(s.plan.dist[i]) + r.randf() * 0.8 - (2.0 if bool(s.plan.rooms[i].big) else 0.0)
		if str(s.plan.rooms[i].kind) == kind:
			d += 50.0
		if d > bd:
			bd = d
			best = i
	return best

static func _gun(s, p: Vector2, ri: int):
	var td: Dictionary = s.td()
	var e: Dictionary = s.spawn_enemy(p, ri, "turret")
	e.p = p
	e.emplace = true
	e.rest = PI * 0.5           # facing south, down the trench
	e.face = e.rest
	e.hp = float(GUN.hp) * float(td.hp) + 15.0 * float(s.tier_n())
	e.max_hp = e.hp
	e.dmg = float(GUN.dmg) * float(td.dmg)
	e.range = float(GUN.range)
	e.speed = 0.0
	e.shots = 0
	e.seen = false
	e.phase = s.rng.randf() * TAU
	e.name = "Gun nest"
	s.covers.append(Rect2(p - Vector2(9, 6), Vector2(18, 12)))
	s.bunker.guns.append(e)

# ------------------------------------------------------------- play

static func step(s, dt: float):
	var bk: Dictionary = s.bunker
	if bk.is_empty() or s.dead:
		return
	_charges(s, dt)
	_cutting(s, dt)
	_relay_hits(s, dt)
	_calls(s, dt)
	# walking up to the armoured doors with nothing to blow them
	if not bool(bk.open) and not bool(bk.told):
		for lk in bk.locks:
			for rc in lk.rects:
				if (rc as Rect2).grow(PLANT_R).has_point(s.player.p):
					bk.told = true
					if int(bk.charges) > 0:
						s.g.notify("Armoured door: set a breach charge on it (%s), then stand clear" % s.g.controls.prompt("interact"), Color("#ffd27a"))
					else:
						s.g.notify("Armoured door: you're out of breach charges. The demolitions locker in the armoury has more", Color("#ffd27a"))

## Charges burning down, then the blast.
static func _charges(s, dt: float):
	var bk: Dictionary = s.bunker
	for c in bk.armed:
		var before := float(c.t)
		c.t = float(c.t) - dt
		if ceilf(float(c.t)) < ceilf(before) and float(c.t) > 0.0:
			s.g.audio.play("tick", Vector2.ZERO, -2.0)
		if float(c.t) <= 0.0:
			_blow(s, c)
	bk.armed = (bk.armed as Array).filter(func(c): return float(c.t) > 0.0)

static func _blow(s, c: Dictionary):
	var bk: Dictionary = s.bunker
	var p: Vector2 = c.p
	if c.get("lock") != null:
		_unlock(s)                       # the door goes first, so the blast carries in
	s.explode(p, true, BLAST_R, BLAST_DMG)
	s.shake = maxf(float(s.shake), 1.0)
	if c.get("lock") != null:
		var lk: Rect2 = Rect2(c.lock.rects[0])
		for rc in c.lock.rects:
			lk = lk.merge(rc)
		var way := Vector2(0, signf(lk.get_center().y - p.y)) if lk.size.x >= lk.size.y else Vector2(signf(lk.get_center().x - p.x), 0)
		s.doorways.shock(lk.get_center(), way, maxf(lk.size.x, lk.size.y) * 0.5, STUN, p)
		var n := 0
		for e in s.enemies:
			if e.dead or e.get("surrendered", false):
				continue
			if s.in_room(e.p, s.goal_room) or e.p.distance_to(p) < BLAST_R * 2.5:
				e.stagger = maxf(float(e.get("stagger", 0.0)), STUN)
				e.shield_down = maxf(float(e.get("shield_down", 0.0)), STUN)
				e.state = "fight"
				n += 1
		s.g.notify("Breach! The door's down%s" % (": they're stunned, go now" if n > 0 else ""), Color("#ffb347"))
	var gun = c.get("gun")
	if gun != null and not gun.dead:
		s.hurt_enemy(gun, float(gun.hp) + 1.0, p, true)
		s.g.notify("Gun nest destroyed", Color("#8fe07a"))

## Open the command bunker's doors (a breach, a revisit, or tests).
static func _unlock(s):
	var bk: Dictionary = s.bunker
	if bool(bk.open):
		return
	bk.open = true
	var m: Dictionary = s.mission
	m.bk_open = true
	for lk in bk.locks:
		for rc in lk.rects:
			s.solids.erase(rc)
			s.sparks.append({"p": (rc as Rect2).get_center(), "t": 0.6, "col": Color(1.0, 0.7, 0.3)})
	s.build_nav()

## Cutting the relay: stay at the cabinet until it's done.
static func _cutting(s, dt: float):
	var bk: Dictionary = s.bunker
	var ct: Dictionary = bk.cutting
	if ct.is_empty():
		return
	if bool(bk.cut) or s.player.p.distance_to(_front(bk.relay.p)) > USE_R * 1.6:
		bk.cutting = {}
		if not bool(bk.cut):
			s.g.notify("You left the relay before it was cut", Color("#ffd27a"))
		return
	ct.t = float(ct.t) + dt * s.g.kith.cut_k()
	if float(ct.t) >= CUT_T:
		bk.cutting = {}
		cut(s, "cut")

## Your shots and blasts on the relay mast.
static func _relay_hits(s, dt: float):
	var bk: Dictionary = s.bunker
	var rl: Dictionary = bk.relay
	if rl.is_empty() or bool(bk.cut):
		return
	var rp: Vector2 = rl.p
	for b in s.bullets:
		if not b.player or float(b.life) <= 0.0:
			continue
		var a: Vector2 = b.p - (b.v as Vector2) * dt
		if Geometry2D.get_closest_point_to_segment(rp, a, b.p).distance_to(rp) < RELAY_HIT:
			rl.hp = float(rl.hp) - float(b.get("dmg", 10.0))
			b.life = -1.0
			s.sparks.append({"p": rp, "t": 0.25, "col": Color(1.0, 0.8, 0.4)})
	for bl in s.blasts:
		if bl.get("bk", false):
			continue
		bl.bk = true
		if (bl.p as Vector2).distance_to(rp) < float(bl.r) and s.los(bl.p, rp + Vector2(0, T * 0.6)):
			rl.hp = 0.0
	if float(rl.hp) <= 0.0:
		cut(s, "shot")

## The relay goes dead: no more squads, no response to the alarm.
static func cut(s, how: String):
	var bk: Dictionary = s.bunker
	if bk.is_empty() or bool(bk.cut):
		return
	bk.cut = true
	var m: Dictionary = s.mission
	m.bk_cut = true
	var calling := float(bk.call) > 0.0
	bk.call = -1.0
	s.alarm_wave = 0
	if not (bk.relay as Dictionary).is_empty():
		s.sparks.append({"p": bk.relay.p, "t": 0.7, "col": Color(0.6, 0.9, 1.0)})
	s.g.audio.play("break" if how == "shot" else "pulse", Vector2.ZERO, -2.0)
	var tell := "Comms relay %s: no reinforcements are coming" % ("shot out" if how == "shot" else "cut")
	if calling:
		tell = "Comms relay %s: their call for help is cut off" % ("shot out" if how == "shot" else "cut")
	s.g.notify(tell, Color("#8fe07a"))

## The relay calling squads up from the rear once the bunker is alerted.
static func _calls(s, dt: float):
	var bk: Dictionary = s.bunker
	if bool(bk.cut):
		s.alarm_wave = 0
		return
	if float(bk.call) == -1.0 and int(bk.waves) < waves(s) and _alerted(s):
		_call(s)
	if float(bk.call) > 0.0:
		bk.call = float(bk.call) - dt
		if float(bk.call) <= 0.0:
			_wave(s)
			bk.waves = int(bk.waves) + 1
			bk.call = WAVE_GAP if int(bk.waves) < waves(s) else -2.0

static func _call(s):
	var bk: Dictionary = s.bunker
	bk.call = CALL_T if int(bk.waves) == 0 else WAVE_GAP
	s.g.audio.play("alert", Vector2.ZERO, -4.0)
	s.g.notify("They're on the radio calling for reinforcements: cut the comms relay before they arrive (%d s)" % int(CALL_T), Color("#ff8a4a"))

static func _alerted(s) -> bool:
	if s.alarm:
		return true
	for e in s.enemies:
		if not e.dead and str(e.get("role", "")) != "turret" and str(e.state) == "fight":
			return true
	return false

## A squad comes up the rear trenches and hunts you.
static func _wave(s):
	var bk: Dictionary = s.bunker
	var from := -1
	var fd := -1.0
	for ri in bk.rear:
		var d: float = s.room_centre(ri).distance_to(s.player.p)
		if d > fd:
			fd = d
			from = ri
	if from < 0:
		return
	var c: Vector2 = s.room_centre(from)
	for k in range(squad(s)):
		var e: Dictionary = s.spawn_enemy(c + Vector2(-T + T * float(k % 3), T * 0.6 * float(k / 3)), from)
		e.state = "fight"
		e.hunt = true
	s.g.audio.play("alert", Vector2.ZERO)
	var left: int = waves(s) - int(bk.waves) - 1
	s.g.notify("Reinforcements up from the rear trenches%s" % (": more on the way unless you cut the relay" if left > 0 else ""), Color("#ff6b4a"))

## raise_alarm(): the bunker's alarm goes out over its relay, not to a team
## at the airlock. True when handled here.
static func alarm(s) -> bool:
	var bk: Dictionary = s.bunker
	if bk.is_empty():
		return false
	s.alarm_wave = 0
	if bool(bk.cut):
		s.g.notify("The alarm's up, but with the relay cut nobody answers it", Color("#a7e2d6"))
	elif float(bk.call) == -1.0 and int(bk.waves) < waves(s):
		_call(s)
	return true

## A gun nest's turn: it swings to anything it can see inside its arc and
## fires long bursts; outside the arc it can't touch you.
static func turret(s, e: Dictionary, dt: float):
	e.moving = false
	if s.dead:
		return
	if float(e.get("stagger", 0.0)) > 0.0:
		e.stagger = float(e.stagger) - dt
		e.shots = 0
		return
	e.cool = float(e.cool) - dt
	var reach: float = float(e.range) * float(s.dark.get("sight", 1.0)) if not s.dark.is_empty() else float(e.range)
	var best := {}
	var bd := reach
	var cands: Array = [{"p": s.player.p}]
	for a in s.allies:
		if not a.down:
			cands.append({"p": a.p})
	for c in cands:
		var d: float = e.p.distance_to(c.p)
		if d < bd and in_arc(e, c.p) and s.los(e.p, c.p) and not s.smoked(e.p, c.p):
			bd = d
			best = c
	if best.is_empty():
		e.seen = false
		e.shots = 0
		var sweep: float = float(e.rest) + sin(s.t * 0.55 + float(e.phase)) * ARC * 0.6
		e.face = s.turn(float(e.face), sweep, dt, 1.2)
		return
	if not bool(e.seen):
		e.seen = true
		e.cool = maxf(float(e.cool), float(GUN.react))
		s.alert_near(e.p, s.hear_r() * 0.5)
	var want: float = clampf(angle_difference(float(e.rest), (best.p - e.p).angle()), -ARC, ARC) + float(e.rest)
	e.face = s.turn(float(e.face), want, dt, float(GUN.turn))
	if absf(angle_difference(float(e.face), want)) > float(GUN.aim) or float(e.cool) > 0.0:
		return
	var a: float = float(e.face) + s.rng.randf_range(-1.0, 1.0) * float(s.td().spread) * 0.9
	var v := Vector2.from_angle(a)
	s.bullets.append({"p": e.p + v * 18.0, "v": v * s.BULLET_SPEED * 0.8, "dmg": float(e.dmg), "player": false,
		"life": float(e.range) / (s.BULLET_SPEED * 0.8), "col": Color("#ffb347")})
	s.feel.other_shot(e, a, "lmg", Color("#ffb347"))
	e.shots = int(e.shots) + 1
	if int(e.shots) >= int(GUN.burst):
		e.shots = 0
		e.cool = float(GUN.rest)
	else:
		e.cool = float(GUN.gap)

static func in_arc(e: Dictionary, p: Vector2) -> bool:
	return absf(angle_difference(float(e.rest), (p - e.p).angle())) <= ARC + 0.05

## hurt_enemy(): a shot from in front of a gun nest hits its shield.
static func front(e: Dictionary, from: Vector2) -> bool:
	return bool(e.get("emplace", false)) and float(e.get("stagger", 0.0)) <= 0.0 \
		and absf(angle_difference(float(e.face), (from - e.p).angle())) < FRONT

static func _front(p: Vector2) -> Vector2:
	return p + Vector2(0, T * 0.7)

## Set a breach charge on a door (lock) or a gun nest (gun).
static func plant(s, lock, gun):
	var bk: Dictionary = s.bunker
	if int(bk.charges) <= 0:
		return
	var p: Vector2 = s.player.p
	if lock != null:
		# on your side of the door, against it
		var best := Vector2.INF
		for rc in lock.rects:
			var cc: Vector2 = (rc as Rect2).get_center()
			if best == Vector2.INF or cc.distance_to(p) < best.distance_to(p):
				best = cc
		p = best + (p - best).normalized() * T * 0.75
	elif gun != null:
		p = gun.p + (s.player.p - gun.p).normalized() * 12.0
	bk.charges = int(bk.charges) - 1
	var m: Dictionary = s.mission
	m.bk_charges = int(bk.charges)
	bk.armed.append({"p": p, "t": FUSE, "lock": lock, "gun": gun})
	s.g.audio.play("clamp", Vector2.ZERO, -2.0)
	s.g.notify("Breach charge set: %d s. Stand clear" % int(FUSE), Color("#ffb347"))

static func near(s) -> bool:
	var bk: Dictionary = s.bunker
	if bk.is_empty():
		return false
	var p: Vector2 = s.player.p
	var key: String = s.g.controls.prompt("interact")
	var lk_ready := (bk.armed as Array).filter(func(c): return c.get("lock") != null).is_empty()
	if not bool(bk.open) and lk_ready:
		for lk in bk.locks:
			for rc in lk.rects:
				if (rc as Rect2).grow(PLANT_R * 0.5).has_point(p):
					if int(bk.charges) > 0:
						s.near = {"kind": "breach", "lock": lk}
						s.prompt = key + " Set a breach charge on the door (%d left)" % int(bk.charges)
					else:
						s.near = {"kind": "bk_none"}
						s.prompt = "Armoured door: no breach charges left (demolitions locker in the armoury)"
					return true
	var lc: Dictionary = bk.locker
	if not lc.is_empty() and not bool(lc.taken) and p.distance_to(_front(lc.p)) < USE_R:
		s.near = {"kind": "bk_locker"}
		s.prompt = key + " Take %d breach charges from the demolitions locker" % CACHE
		return true
	var rl: Dictionary = bk.relay
	if not rl.is_empty() and not bool(bk.cut) and p.distance_to(_front(rl.p)) < USE_R:
		s.near = {"kind": "bk_relay"}
		if not (bk.cutting as Dictionary).is_empty():
			s.prompt = "Cutting the relay... %d%%: stay at the cabinet" % int(100.0 * float(bk.cutting.t) / CUT_T)
		else:
			s.prompt = key + " Cut the comms relay (no reinforcements)"
		return true
	if int(bk.charges) > 0:
		for e in bk.guns:
			if not e.dead and p.distance_to(e.p) < USE_R and (bk.armed as Array).filter(func(c): return c.get("gun") == e).is_empty():
				s.near = {"kind": "breach", "gun": e}
				s.prompt = key + " Set a breach charge on the gun nest (%d left)" % int(bk.charges)
				return true
	return false

static func use(s, nr: Dictionary):
	var bk: Dictionary = s.bunker
	match str(nr.kind):
		"breach":
			plant(s, nr.get("lock"), nr.get("gun"))
		"bk_locker":
			var lc: Dictionary = bk.locker
			if bool(lc.taken):
				return
			lc.taken = true
			bk.charges = int(bk.charges) + CACHE
			var m: Dictionary = s.mission
			m.bk_cache = true
			m.bk_charges = int(bk.charges)
			s.g.audio.play("collect", Vector2.ZERO)
			s.g.notify("Took %d breach charges: %d now" % [CACHE, int(bk.charges)], Color("#8fe07a"))
		"bk_relay":
			if (bk.cutting as Dictionary).is_empty() and not bool(bk.cut):
				bk.cutting = {"t": 0.0}
				s.g.audio.play("tick", Vector2.ZERO, -4.0)

## Tests: the doors open and the relay cut, with nothing said.
static func quiet(s):
	var bk: Dictionary = s.bunker
	if bk.is_empty():
		return
	_unlock(s)
	bk.cut = true
	s.mission.bk_cut = true

# ------------------------------------------------------------- show

static func hud(s) -> Array:
	var bk: Dictionary = s.bunker
	var out: Array = []
	if bk.is_empty():
		return out
	if not bool(bk.cut) and float(bk.call) > 0.0:
		out.append(["Reinforcements in %d s: cut the comms relay" % ceili(float(bk.call)), Color("#ff6b4a")])
	elif not bool(bk.cut) and not (bk.relay as Dictionary).is_empty() and int(bk.waves) < waves(s):
		out.append(["Comms relay up: cut it and nobody can call for help", Color("#ffd27a")])
	if not bool(bk.open) and not (bk.locks as Array).is_empty():
		if not (bk.armed as Array).filter(func(c): return c.get("lock") != null).is_empty():
			out.append(["Breach charge burning: stand clear", Color("#ffb347")])
		elif int(bk.charges) > 0:
			out.append(["Breach the command bunker's door: %d charge%s" % [int(bk.charges), "" if int(bk.charges) == 1 else "s"], Color("#ffd27a")])
		else:
			out.append(["Out of breach charges: find the demolitions locker", Color("#ffd27a")])
	var n := 0
	for e in bk.guns:
		if not e.dead:
			n += 1
	if n > 0:
		out.append(["Gun nests: %d (flank them, grenade them or set a charge)" % n, Color("#ff8a4a")])
	return out

static func draw(s, v):
	var bk: Dictionary = s.bunker
	if bk.is_empty():
		return
	if not bool(bk.open):
		for lk in bk.locks:
			var rect: Rect2i = s.rooms[int(lk.room)]
			for q in lk.tiles:
				var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
				if not s.visible_at(c, 40.0):
					continue
				var row: bool = q.y < rect.position.y or q.y >= rect.end.y
				v.put("vx_bk_door_ew" if row else "vx_bk_door_ns", c, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, c.y + 0.05)
	for c in bk.armed:
		if s.visible_at(c.p, 20.0):
			v.put("vx_bk_charge", c.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, c.p.y + 0.1)
			var blink := fmod(float(c.t), 1.0 if float(c.t) > 1.0 else 0.25) < 0.12
			if blink:
				v.add_light(c.p, 6.0, 30.0, Color(1.0, 0.2, 0.15), 0.9)
	var lc: Dictionary = bk.locker
	if not lc.is_empty() and s.visible_at(lc.p, 30.0):
		v.put("vx_bk_locker_open" if bool(lc.taken) else "vx_bk_locker", lc.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, lc.p.y)
	var rl: Dictionary = bk.relay
	if not rl.is_empty() and s.visible_at(rl.p, 60.0):
		v.put("vx_bk_relay_cut" if bool(bk.cut) else "vx_bk_relay", rl.p, 0.0, 1.0, Color(0, 0, 0.5 * (1.0 - float(rl.hp) / RELAY_HP) if not bool(bk.cut) else 0.0, 1), 0.0, rl.p.y)
		if not bool(bk.cut):
			var on := fmod(s.t, 1.2) < 0.5 or float(bk.call) > 0.0
			if on:
				v.add_light(rl.p, 50.0, 40.0, Color(1.0, 0.25, 0.2), 0.7)
	for e in bk.guns:
		if e.dead and s.visible_at(e.p, 30.0):
			v.put("vx_bk_nest", e.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, e.p.y - 0.05)
			v.put("vx_bk_gun_dead", e.p, float(e.face), 1.0, Color(0, 0, 0, 1), GUN_Z - 1.0, e.p.y + 0.1)

## Called from derelict.gd draw_enemy() for a live gun nest.
static func draw_gun(s, v, e: Dictionary):
	var tn := Color(0, 0, 0.6 * float(e.hit), 1)
	var z: float = s.ground_lift(e.p)
	v.put("vx_bk_nest", e.p, 0.0, 1.0, Color(0, 0, 0, 1), z, e.p.y - 0.05)
	v.put("vx_bk_gun", e.p, float(e.face), 1.0, tn, z + GUN_Z, e.p.y + 0.1)
	if int(e.shots) > 0 and float(e.cool) > float(GUN.gap) * 0.4:
		v.add_light(e.p + Vector2.from_angle(float(e.face)) * 24.0, z + GUN_Z + 2.0, 34.0, Color(1.0, 0.7, 0.3), 0.8)

## paint_light(): a red lamp over the relay, amber over the locker.
static func paint(s, lm):
	var bk: Dictionary = s.bunker
	if bk.is_empty():
		return
	if not (bk.relay as Dictionary).is_empty():
		lm.pool(bk.relay.p + Vector2(0, T * 0.5), T * 2.0, Color(1.0, 0.35, 0.25), 0.6)
	if not (bk.locker as Dictionary).is_empty():
		lm.pool(bk.locker.p + Vector2(0, T * 0.5), T * 1.6, Color(1.0, 0.75, 0.35), 0.6)
