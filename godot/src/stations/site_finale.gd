extends RefCounted
## The enemy flagship of a story's finale, on foot (galaxy/story_finale.gd
## sends you here). Static helpers over the boarding scene `s` (derelict.gd in
## ship mode, mission.finale), like site_breach.gd, whose pressure doors, vent
## panels and suit air it plays on top of. State is s.fin ({} on any other
## site). s.fin.phase runs:
##   assault  deck by deck to the bridge with three marines. A broadside
##            shakes the ship every BROAD s; now and then one of your side's
##            goes home and staggers everyone aboard. Your marines hold the
##            breach for CLOCK s; after that hunters come in behind you every
##            LATE_T s, for good.
##   bridge   the target. While a bodyguard stands their shield turns AEGIS
##            of a hit. At 2/3 health they call for help, at 1/3 the windows
##            blow out: a hard pull, no air, a drift you have to walk against
##            and wreckage flying past. Their special (mission.finale.special)
##            is never marked on the deck: `slam` lobs charges you can see
##            coming (and their shadows), `lance` stands still, turned to where
##            it will fire, while the light gathers. The dust and cracks after
##            it show how far it reached (onfoot/floor_scars.gd).
##   kneel    beaten: take them prisoner (interact) or shoot them.
##   escape   the crew blow the reactor: SD s on the clock. Every door is
##            open, fires burst round you, and the decks go one by one from
##            the bow, faster than a walk. Get to the pod at the breach.
## Hooks (all from derelict.gd): setup, step, boss, hurt, near / use, text,
## hud, alarmed, sky (behind the deck), draw (voxels), draw_fx (over them),
## draw_hud (screen space), leave.

const InteriorLight := preload("res://src/art/interior_light.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const SiteBreach := preload("res://src/stations/site_breach.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")
const Scars := preload("res://src/onfoot/floor_scars.gd")
const T := 24.0
const CLOCK := 360.0
const LATE_T := 16.0
const MARINES := ["Sgt. Ivo Brandt", "Cpl. Nessa Quill", "Pvt. Tam Oberg"]
const BROAD := Vector2(9.0, 17.0)
const SUPPORT := 3              # every third broadside is a big one from your side
const DAZE := 1.3               # s it staggers the crew
const MEDIC := "Cpl. Nessa Quill"   # throws you a medpen or two as the fight turns
const CREW := 3                 # hands holding each section, more in long ones
const HP := [1450.0, 260.0]     # the target's health: base, per tier
const AEGIS := 0.15             # share of a hit that gets past the shield
const CALM := 1.0               # s between phases that nothing hurts them
const GRACE := 1.2              # s a beaten target can't be shot by accident
const SPEC := [5.5, 4.6, 3.7]   # s between specials, by phase
const SLAM_T := 1.15
const SLAM_R := 46.0
const SLAM_DMG := 26.0
const LANCE_T := 1.0
const LANCE_COL := Color("#b07aff")
const LOB := 95.0                # how high a charge goes on its way
const DUST := Color("#a89f94")
const LANCE_W := 13.0
const LANCE_L := 420.0
const LANCE_DMG := 28.0
const PULL_T := 3.2
const PULL := 165.0
const DRIFT := 26.0             # the steady draw to the broken windows after
const JUNK_DMG := 9.0
const SD := 32.0
const FALL_WAIT := 3.5          # s before the first deck goes
const FALL_T := 20.0            # s from the bow to the breach
const FALL_DMG := 70.0          # hp a second in the way of it
const FIRE_T := Vector2(1.0, 1.9)
const FIRE_DMG := 16.0

static func on(s) -> bool:
	return not s.fin.is_empty()

static func def(s) -> Dictionary:
	return s.mission.finale

static func k(s) -> String:
	return str(def(s).k)

# ------------------------------------------------------------------- setup

## After site_breach.gd's own setup, before the nav grid is built.
static func setup(s):
	s.fin = {}
	if not s.mission.get("finale") is Dictionary or s.captain.is_empty():
		return
	var king: Dictionary = s.captain
	king.king = true
	king.name = str(s.mission.captain)
	king.hp = float(HP[0]) + float(HP[1]) * float(s.tier_n())
	king.max_hp = king.hp
	king.dmg = float(king.dmg) * 0.85
	king.gun = str(def(s).gun)
	king.speed = float(s.foe.speed) * 1.15
	s.fin = {"phase": "assault", "clock": CLOCK, "bd": 6.0, "bds": 0, "stage": 1, "calm": 0.0, "grace": 0.0, "spec": 3.0, "haz": [], "guards": [], "pull": 0.0,
		"junk": [], "sd": 0.0, "fall": 0.0, "fire": 1.0, "late": 0.0, "outcome": -1, "said": {}, "flash": 0.0, "flash_side": 1.0, "beams": [], "blow_t": 0.0, "esc_t": 0.0, "wind": 0.0, "face": 0.0, "shots": [], "scars": null}
	# the captain is the target here: they vent a deck on you, and the reactor
	# is this file's business
	s.breach.cap_vent = true
	s.breach.destruct = false
	s.breach.air_k = 0.6
	_crew(s)
	_arena(s)
	s.world.get_parent().move_child(_sky_node(s), 1)

## A flagship's crew: every section on the way is held by at least CREW hands.
static func _crew(s):
	for i in range(s.goal_room + 1, s.rooms.size() - 1):
		var have: int = s.enemies.filter(func(e): return int(e.room) == i).size()
		var want: int = CREW + int(s.tier_n() >= 3) + int((s.rooms[i] as Rect2i).size.y >= 9)
		for n in range(maxi(0, want - have)):
			var p: Vector2 = s.room_spot(i, true)
			if p != Vector2.INF:
				s.spawn_enemy(p, i, "heavy" if n == 2 else "?")

## The bridge of a flagship: consoles for cover and two bodyguards.
static func _arena(s):
	var rc: Rect2i = s.rooms[s.goal_room]
	var mid: float = s.layout.tile(s.layout.cc, 0).x
	var y0 := float(rc.position.y) * T
	for q in [Vector2(-4.4, 3.6), Vector2(4.4, 3.6), Vector2(-2.2, 6.2), Vector2(2.2, 6.2), Vector2(-5.6, 6.6), Vector2(5.6, 6.6)]:
		var p := Vector2(mid + q.x * T, y0 + q.y * T)
		if not s.floor_at(p) or s.blocked(p, 14.0):
			continue
		var cases := absf(q.x) > 5.0
		var sz := Vector2(26, 20) if cases else Vector2(32, 14)
		s.covers.append(Rect2(p - sz * 0.5, sz))
		s.props.append(["vx_int_cover_cases" if cases else "vx_int_cover_barricade", p, 0.0, s.RUST_SLOT, s.deck_z, p.y])
	for e in s.enemies.duplicate():
		if int(e.room) == s.goal_room and not e.get("king", false):
			s.enemies.erase(e)
	for sx in [-1.0, 1.0]:
		var g0: Dictionary = s.spawn_enemy(Vector2(mid + sx * 2.6 * T, y0 + 4.4 * T), s.goal_room, "heavy")
		g0.guard = true
		s.fin.guards.append(g0)

static func _sky_node(s) -> Node2D:
	var n := Backdrop.new(s)
	s.add_child(n)
	return n

## Three marines came over with you (derelict.spawn_allies).
static func spawn_marines(s):
	if not on(s):
		return
	for i in range(MARINES.size()):
		var p: Vector2 = s.clear_spot(s.exit_p + Vector2(-36.0 + 36.0 * i, -T * 1.4))
		var hp: float = s.g.roles.SQUAD_HP * 1.6
		s.allies.append({"name": MARINES[i], "p": p, "hp": hp, "max_hp": hp, "face": -PI * 0.5, "walk": 0.0, "moving": false, "cool": 0.3 + 0.2 * i,
			"to": p, "down": false, "slot": s.allies.size(), "marine": true, "folk": s.Folk.armed("officer", i + 7, 6)})

# -------------------------------------------------------------------- step

## Made on first use: setup() runs before the floor is there.
static func _scars(s) -> Scars:
	if s.fin.scars == null:
		s.fin.scars = Scars.on(s, DUST)
	return s.fin.scars

static func _once(s, key: String) -> bool:
	if s.fin.said.has(key):
		return false
	s.fin.said[key] = true
	return true

static func step(s, dt: float):
	if not on(s) or dt <= 0.0:
		return
	var f: Dictionary = s.fin
	if s.dead or s.leaving:
		return
	if s.t > 1.5 and _once(s, "aboard"):
		s.g.finale.voice(k(s), "aboard", true)
		s.g.finale.taunt(k(s), "aboard")
	f.calm = maxf(0.0, float(f.calm) - dt)
	f.grace = maxf(0.0, float(f.grace) - dt)
	f.flash = maxf(0.0, float(f.flash) - dt * 2.2)
	for b in f.beams:
		b.t = float(b.t) - dt
	f.beams = f.beams.filter(func(b): return float(b.t) > 0.0)
	if bool(s.breach.vented_by_cap) and _once(s, "vent"):
		s.g.finale.taunt(k(s), "vent", true)
	_broadsides(s, dt)
	_scars(s).step(dt)
	_hazards(s, dt)
	_clock(s, dt)
	if str(f.phase) == "assault" and (SiteBreach.room_of(s, s.player.p) == s.goal_room or _faced(s)):
		f.phase = "bridge"
		s.g.finale.taunt(k(s), "bridge", true)
		s.captain.state = "fight"
	if str(f.phase) in ["bridge", "kneel"] and int(f.stage) >= 3:
		_open_bridge(s, dt)
	if str(f.phase) == "escape":
		_escape(s, dt)

## You can see the target through an open hatch, close enough to shoot.
static func _faced(s) -> bool:
	return s.player.p.distance_to(s.captain.p) < T * 12.0 and not SiteBreach.sealed(s, SiteBreach.room_of(s, s.player.p), s.goal_room) \
		and s.los(s.player.p, s.captain.p)

## The battle outside: a broadside every so often, and every few your side
## lands one that knocks the whole crew about.
static func _broadsides(s, dt: float):
	var f: Dictionary = s.fin
	f.bd = float(f.bd) - dt
	if float(f.bd) > 0.0:
		return
	f.bd = s.rng.randf_range(BROAD.x, BROAD.y)
	f.bds = int(f.bds) + 1
	broadside(s, int(f.bds) % SUPPORT == 0)

static func broadside(s, big: bool):
	var f: Dictionary = s.fin
	f.flash = 1.0 if big else 0.55
	f.flash_side = -1.0 if s.rng.randf() < 0.5 else 1.0
	s.shake = maxf(s.shake, 1.35 if big else 0.8)
	s.g.audio.play("ab_broadside" if big else "explode", Vector2.ZERO, -2.0 if big else -7.0)
	for i in range(14 if big else 6):
		var p: Vector2 = s.player.p + Vector2(s.rng.randf_range(-230.0, 230.0), s.rng.randf_range(-150.0, 150.0))
		if s.floor_at(p):
			s.sparks.append({"p": p, "t": s.rng.randf_range(0.3, 0.8), "col": Color(1.0, 0.75, 0.35)})
	for i in range(5 if big else 2):
		f.beams.append({"side": f.flash_side, "y": s.player.p.y + s.rng.randf_range(-190.0, 190.0), "t": s.rng.randf_range(0.25, 0.6)})
		var bm: Dictionary = f.beams.back()
		s.booms.append({"p": Vector2(s.mw * T * 0.5 + float(bm.side) * (s.mw * T * 0.5 - 30.0), float(bm.y)), "r": s.rng.randf_range(50.0, 90.0), "t": 0.0, "a": s.rng.randf() * TAU})
	if not big:
		return
	s.g.audio.play("break_big", Vector2.ZERO, -4.0)
	for e in s.enemies:
		if not e.dead and not e.get("surrendered", false):
			e.stagger = maxf(float(e.get("stagger", 0.0)), DAZE * (0.6 if e.get("king", false) else 1.0))
			e.shield_down = maxf(float(e.get("shield_down", 0.0)), DAZE + 0.8)
	if _once(s, "support"):
		s.g.finale.voice(k(s), "support", true)

## The marines at the breach can hold it for CLOCK s.
static func _clock(s, dt: float):
	var f: Dictionary = s.fin
	if str(f.phase) == "escape":
		return
	f.clock = float(f.clock) - dt
	if float(f.clock) <= 60.0 and _once(s, "minute"):
		s.g.audio.play("alert", Vector2.ZERO)
		s.g.notify("One minute before the breach is overrun", Color("#ff8a4a"))
	if float(f.clock) > 0.0:
		return
	if _once(s, "late"):
		s.g.finale.voice(k(s), "late", true)
	f.late = float(f.late) - dt
	if float(f.late) <= 0.0:
		f.late = LATE_T
		for i in range(2):
			_hunter(s, s.exit_p + Vector2(-20.0 + 40.0 * i, -T))

static func _hunter(s, p: Vector2, role := "") -> Dictionary:
	var e: Dictionary = s.spawn_enemy(p, maxi(0, SiteBreach.room_of(s, p)), role)
	e.state = "fight"
	e.hunt = true
	return e

# --------------------------------------------------------------- the target

## derelict.step_enemy: true while the target's turn is taken here.
static func boss(s, e: Dictionary, dt: float) -> bool:
	if not on(s) or not e.get("king", false) or e.dead:
		return false
	var f: Dictionary = s.fin
	if str(f.phase) != "bridge":
		e.moving = false
		return true
	if float(e.get("stagger", 0.0)) > 0.0 or s.dead:
		return false
	if float(f.wind) > 0.0:             # behind the lance: still, and turned to where it goes
		f.wind = float(f.wind) - dt
		e.moving = false
		e.face = float(f.face)
		return true
	f.spec = float(f.spec) - dt
	if float(f.spec) <= 0.0 and SiteBreach.room_of(s, s.player.p) == s.goal_room:
		f.spec = float(SPEC[int(f.stage) - 1])
		special(s, e)
	return false

static func special(s, e: Dictionary):
	var f: Dictionary = s.fin
	var st := int(f.stage)
	s.g.audio.play("ab_lance_charge" if str(def(s).special) == "lance" else "ab_charge", Vector2.ZERO, -6.0)
	if str(def(s).special) == "lance":
		var a: float = (s.player.p - e.p).angle()
		var fan := [0.0] if st == 1 else ([-0.2, 0.2] if st == 2 else [-0.42, 0.0, 0.42])
		for da in fan:
			f.wind = LANCE_T + 0.15
			f.face = a
			f.haz.append({"kind": "lance", "p": e.p, "a": a + float(da), "t": 0.0, "dur": LANCE_T, "dmg": LANCE_DMG})
		return
	# hammer blows: under you, where you are going, and round about
	var spots := [s.player.p]
	var v: Vector2 = s.player.get("v", Vector2.ZERO) if s.player.get("v") is Vector2 else Vector2.ZERO
	if st >= 2:
		spots.append(s.player.p + (v * 60.0 if v.length() > 0.1 else Vector2.from_angle(s.rng.randf() * TAU) * 70.0))
	if st >= 3:
		spots.append(s.player.p + Vector2.from_angle(s.rng.randf() * TAU) * 95.0)
		spots.append(s.player.p + Vector2.from_angle(s.rng.randf() * TAU) * 95.0)
	for i in range(spots.size()):
		f.haz.append({"kind": "slam", "from": e.p, "p": spots[i], "t": -0.18 * i, "dur": SLAM_T, "r": SLAM_R, "dmg": SLAM_DMG})

## What is on its way goes off when its time is up.
static func _hazards(s, dt: float):
	var f: Dictionary = s.fin
	for x in f.shots:
		x.t = float(x.t) - dt
	f.shots = f.shots.filter(func(x): return float(x.t) > 0.0)
	for h in f.haz:
		h.t = float(h.t) + dt
		if str(h.kind) == "slam" and float(h.t) > 0.0 and float(h.t) < float(h.dur):
			_scars(s).shadow(h.p, 16.0, float(h.t) / float(h.dur))
		if float(h.t) < float(h.dur):
			continue
		h.gone = true
		if str(h.kind) == "lance":
			var a: Vector2 = h.p
			var b := a + Vector2.from_angle(float(h.a)) * LANCE_L
			f.shots.append({"a": a, "b": b, "t": 0.32})
			_scars(s).line(a, b, LANCE_W + 5.0)
			s.shake = maxf(s.shake, 0.5)
			s.g.audio.play("ab_lance", Vector2.ZERO, -5.0)
			if _off_line(s.player.p, a, b) < LANCE_W + 5.0:
				s.hurt_player(float(h.dmg), a, true)
			for al in s.allies:
				if not al.down and _off_line(al.p, a, b) < LANCE_W + 5.0:
					s.hurt_ally(al, float(h.dmg) * 0.5, a)
			continue
		s.blasts.append({"p": h.p, "t": 0.45, "r": h.r})
		_scars(s).disc(h.p, float(h.r) + 4.0)
		s.shake = maxf(s.shake, 0.6)
		s.g.audio.play("explode", Vector2.ZERO, -5.0)
		for i in range(8):
			s.sparks.append({"p": (h.p as Vector2) + Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(0.0, float(h.r)), "t": s.rng.randf_range(0.3, 0.6), "col": Color(1.0, 0.55, 0.2)})
		if s.player.p.distance_to(h.p) < float(h.r) + 4.0:
			s.hurt_player(float(h.dmg) * (1.0 - s.g.personal.perk("blast")), h.p, true)
		for al in s.allies:
			if not al.down and al.p.distance_to(h.p) < float(h.r):
				s.hurt_ally(al, float(h.dmg) * 0.5, h.p)
	f.haz = f.haz.filter(func(h): return not h.has("gone"))

static func _off_line(p: Vector2, a: Vector2, b: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)

static func shielded(s) -> bool:
	if not on(s) or int(s.fin.stage) > 1:
		return false
	return s.fin.guards.any(func(e): return not e.dead)

## derelict.hurt_enemy, once cover has had its say: how much of `taken` the
## target takes. Negative: it has been dealt with here.
static func hurt(s, e: Dictionary, taken: float, from: Vector2, blast: bool) -> float:
	if not on(s) or not e.get("king", false):
		return taken
	var f: Dictionary = s.fin
	if str(f.phase) == "kneel":
		# only a shot of your own, and not one already in the air
		if float(f.grace) > 0.0 or blast or from.distance_to(s.player.p) > 1.0:
			return -1.0
		finish(s, 1)
		return -1.0
	if str(f.phase) != "bridge" or float(f.calm) > 0.0:
		return -1.0
	if shielded(s):
		taken *= AEGIS
		s.sparks.append({"p": e.p + (from - e.p).normalized() * 12.0, "t": 0.2, "col": Color(1.0, 0.8, 0.4)})
	var gate := float(e.max_hp) * (1.0 - int(f.stage) / 3.0)
	if float(e.hp) - taken > gate:
		return taken
	e.hp = maxf(1.0, gate)
	e.hit = 1.0
	if int(f.stage) >= 3:
		kneel(s, e)
	else:
		stage(s, int(f.stage) + 1)
	return -1.0

static func stage(s, n: int):
	var f: Dictionary = s.fin
	f.stage = n
	f.calm = CALM
	_medic(s)
	f.spec = 2.0
	s.g.finale.taunt(k(s), "phase%d" % n, true)
	var rc: Rect2i = s.rooms[s.goal_room]
	var back := (float(rc.end.y) - 0.8) * T
	var mid: float = s.layout.tile(s.layout.cc, 0).x
	if n == 2:
		for i in range(3):
			_hunter(s, Vector2(mid + (i - 1) * 3.2 * T, back), "heavy" if i == 1 and s.tier_n() >= 3 else "")
		return
	# the windows go
	f.pull = PULL_T
	s.breach.vac[s.goal_room] = true
	s.layout.statics = s.layout.statics.filter(func(st): return not s.ShipPlan.is_piece(str(st[0]), "nose"))
	s.shake = 1.5
	f.flash = 1.0
	s.g.audio.play("break_big", Vector2.ZERO)
	s.g.audio.play("ab_implode", Vector2.ZERO)
	for i in range(30):
		s.sparks.append({"p": Vector2(mid + s.rng.randf_range(-4.5, 4.5) * T, float(rc.position.y) * T + s.rng.randf_range(-10.0, 50.0)), "t": s.rng.randf_range(0.4, 1.0), "col": Color(0.75, 0.9, 1.0)})
	# loose crew go out with the air
	for e in s.enemies:
		if not e.dead and not e.get("king", false) and str(e.role) != "heavy" and SiteBreach.room_of(s, e.p) == s.goal_room:
			e.stagger = PULL_T
			e.spaced_out = true
	s.g.notify("The windows are gone! Get behind something", Color("#7fd8ff"))
	s.relight()
	s.baked_scale = Vector2.ZERO

## Quill has a medpen or two for you, if she is still standing.
static func _medic(s):
	if not s.allies.any(func(a): return str(a.name) == MEDIC and not a.down):
		return
	var st: Dictionary = s.g.personal.st()
	var n := mini(2, int(s.g.personal.MEDPEN_MAX) - int(st.medpens))
	if n > 0:
		st.medpens = int(st.medpens) + n
		s.g.notify("%s throws you %d medpen%s" % [MEDIC, n, "" if n == 1 else "s"], Color("#8fe07a"))

static func _bow(s) -> Vector2:
	return Vector2(s.layout.tile(s.layout.cc, 0).x, float((s.rooms[s.goal_room] as Rect2i).position.y) * T)

## The bridge with no windows: a hard pull at first, then a steady draw, and
## wreckage on its way out.
static func _open_bridge(s, dt: float):
	var f: Dictionary = s.fin
	var bow := _bow(s)
	f.pull = maxf(0.0, float(f.pull) - dt)
	var hard := float(f.pull) / PULL_T
	var inside: bool = SiteBreach.room_of(s, s.player.p) == s.goal_room
	if str(f.phase) == "kneel" and hard <= 0.0:
		return                 # the air is gone: nothing left to pull at you
	if inside and float(s.player.roll) <= 0.0:
		var to: Vector2 = bow - s.player.p
		# in the lee of a console it can't get hold of you
		var lee: float = 0.35 if s.covers.any(func(c): return (c as Rect2).grow(16.0).has_point(s.player.p)) else 1.0
		if to.length() > 14.0:
			s.player.p = s.move(s.player.p, to.normalized() * (DRIFT + PULL * hard) * lee * dt, 7.0)
	for a in s.allies:
		if not a.down and hard > 0.0 and SiteBreach.room_of(s, a.p) == s.goal_room and a.p.distance_to(bow) > 30.0:
			a.p = s.move(a.p, (bow - a.p).normalized() * PULL * 0.6 * hard * dt, 6.0)
	for e in s.enemies:
		if e.dead or not e.has("spaced_out"):
			continue
		e.p += (bow - e.p).normalized() * minf(PULL * 1.5 * dt, e.p.distance_to(bow))
		if e.p.distance_to(bow) < 16.0 or hard <= 0.0:
			e.dead = true
			s.sparks.append({"p": bow, "t": 0.4, "col": Color(0.8, 0.9, 1.0)})
	if s.rng.randf() < dt * (7.0 if hard > 0.0 else 1.6):
		var rc: Rect2i = s.rooms[s.goal_room]
		var p := Vector2((float(rc.position.x) + s.rng.randf_range(0.5, rc.size.x - 0.5)) * T, float(rc.end.y) * T - 4.0)
		f.junk.append({"p": p, "v": (bow - p).normalized() * s.rng.randf_range(130.0, 230.0), "a": s.rng.randf() * TAU, "sz": s.rng.randf_range(2.5, 6.0), "hit": false})
	for j in f.junk:
		j.p = (j.p as Vector2) + (j.v as Vector2) * dt
		j.a = float(j.a) + dt * 5.0
		if not bool(j.hit) and (j.p as Vector2).distance_to(s.player.p) < float(j.sz) + 7.0:
			j.hit = true
			s.hurt_player(JUNK_DMG, j.p, true)
	f.junk = f.junk.filter(func(j): return (j.p as Vector2).y > bow.y - 60.0)

static func kneel(s, e: Dictionary):
	var f: Dictionary = s.fin
	f.phase = "kneel"
	f.grace = GRACE
	f.haz.clear()
	e.surrendered = true
	e.state = "surrender"
	e.moving = false
	s.g.audio.play("contract", Vector2.ZERO, -4.0)
	s.g.finale.taunt(k(s), "beaten", true)
	s.g.notify("%s is beaten: take them prisoner (%s), or shoot" % [str(e.name), s.g.controls.prompt("interact")], Color("#ffd27a"))

## 0: in irons. 1: dead. Then run.
static func finish(s, outcome: int):
	var f: Dictionary = s.fin
	if str(f.phase) != "kneel":
		return
	var e: Dictionary = s.captain
	f.outcome = outcome
	e.dead = true
	e.captured = outcome == 0
	if outcome == 0:
		s.acts.bind(e)
		s.g.audio.play("clamp", Vector2.ZERO)
		s.g.notify("%s is in irons. Your marines have them" % str(e.name), Color("#8fe07a"))
	else:
		s.g.audio.play("break", Vector2.ZERO)
		s.acts.fell(e, s.player.p)
		s.sparks.append({"p": e.p, "t": 0.8, "col": Color(1.0, 0.5, 0.3)})
	s.loot_log.append(str(e.name))
	f.phase = "escape"
	f.sd = SD
	f.fall = 0.0
	f.esc_t = 0.0
	f.haz.clear()
	s.objective.done = true
	s.breach.pull = {}
	for d in s.breach.doors:
		SiteBreach.open_door(s, d, true)
	# the hatches are open and the crew are between you and the breach
	for i in range(s.goal_room + 1, s.rooms.size() - 1):
		var p: Vector2 = s.room_spot(i, true)
		if p != Vector2.INF:
			_hunter(s, p)
	for a in s.allies:
		if a.down:
			a.down = false
			a.hp = float(a.max_hp) * 0.5
	s.build_ship_nav()
	s.relight()
	s.baked_scale = Vector2.ZERO
	s.g.audio.play("hull_alarm", Vector2.ZERO)
	s.g.finale.taunt(k(s), "destruct", true)

# --------------------------------------------------------------- the escape

static func alarmed(s) -> bool:
	return on(s) and str(s.fin.phase) == "escape"

## Cut the baked floor, and all that stands on it, at the line.
static func _tear(s):
	var y := fall_y(s)
	s.vox.gone_y = y - 4.0
	if s.g.smoke:
		return
	if not s.floor_layer.material is ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/torn_floor.gdshader")
		m.set_shader_parameter("noise", Blasts.shock_material().get_shader_parameter("noise"))
		var rc: Rect2 = s.floor_layer.rect
		m.set_shader_parameter("rect", Vector4(rc.position.x, rc.position.y, rc.size.x, rc.size.y))
		s.floor_layer.material = m
	s.floor_layer.material.set_shader_parameter("cut_y", y - s.deck_z * s.vox.view_tan)

## The line the decks have gone up to.
static func fall_y(s) -> float:
	var top := _bow(s).y - T * 2.0
	return top + (s.exit_p.y - 10.0 - top) * clampf(float(s.fin.fall), 0.0, 1.0)

static func _escape(s, dt: float):
	var f: Dictionary = s.fin
	f.esc_t = float(f.esc_t) + dt
	f.sd = float(f.sd) - dt
	if float(f.esc_t) > 3.0 and _once(s, "escape"):
		s.g.finale.voice(k(s), "escape")
	f.blow_t = float(f.blow_t) - dt
	if float(f.blow_t) <= 0.0:
		f.blow_t = 1.0 if float(f.sd) < 12.0 else 2.6
		s.g.audio.play("hangar_klaxon", Vector2.ZERO, -8.0)
	s.shake = maxf(s.shake, 0.32)
	if float(f.esc_t) > FALL_WAIT:
		var was := fall_y(s)
		f.fall = float(f.fall) + dt / FALL_T
		_tear(s)
		_collapse(s, was, fall_y(s))
	# fires break out along your way
	f.fire = float(f.fire) - dt
	if float(f.fire) <= 0.0:
		f.fire = s.rng.randf_range(FIRE_T.x, FIRE_T.y)
		var p: Vector2 = s.player.p + Vector2(s.rng.randf_range(-70.0, 70.0), s.rng.randf_range(20.0, 150.0))
		if s.floor_at(p) and p.distance_to(s.exit_p) > 50.0:
			f.haz.append({"kind": "fire", "p": p, "t": 0.0, "dur": 1.1, "r": 34.0, "dmg": FIRE_DMG})
	if s.player.p.y < fall_y(s) + 6.0:
		if _once(s, "falling"):
			s.g.notify("The deck is going under you: run!", Color("#ff4a4a"))
		s.player.hp = float(s.player.hp) - FALL_DMG * dt * (0.0 if s.g.get("devmode") != null and s.g.devmode.god() else 1.0)
		s.hurt_flash = 1.0
		if float(s.player.hp) <= 0.0:
			s.die()
			return
	if float(f.sd) <= 0.0:
		s.shake = 1.5
		s.g.notify("The %s went with you aboard. Your suit's beacon brought a tug out" % str(def(s).ship), Color("#ff4a4a"))
		s.die()

## Rows between two heights are gone: whoever is on them goes too.
static func _collapse(s, y0: float, y1: float):
	for e in s.enemies:
		if not e.dead and e.p.y < y1:
			e.dead = true
	for a in s.allies:
		if a.p.y < y1 + 40.0:
			a.p = s.clear_spot(Vector2(s.player.p.x, maxf(s.player.p.y, y1 + 60.0)))      # they keep ahead of it
	if int(y1 / 12.0) == int(y0 / 12.0):
		return
	s.shake = maxf(s.shake, 0.55)
	if int(y1 / 48.0) != int(y0 / 48.0):
		s.g.audio.play("ship_break", Vector2.ZERO, -8.0)
	var rc := Rect2(0, 0, s.mw * T, 0)
	for i in range(9):
		s.sparks.append({"p": Vector2(s.rng.randf_range(rc.position.x + 40.0, rc.end.x - 40.0), y1 + s.rng.randf_range(-8.0, 14.0)), "t": s.rng.randf_range(0.3, 0.9), "col": Color(1.0, s.rng.randf_range(0.35, 0.7), 0.15)})

# --------------------------------------------------------------------- use

static func near(s) -> bool:
	if not on(s):
		return false
	var key: String = s.g.controls.prompt("interact")
	if str(s.fin.phase) == "kneel" and s.player.p.distance_to(s.captain.p) < 40.0:
		s.near = {"kind": "fin_take"}
		s.prompt = key + " Take %s prisoner" % str(s.captain.name)
		return true
	if s.player.p.distance_to(s.exit_p) < 44.0:
		s.near = {"kind": "exit"}
		s.prompt = key + (" Get in the pod" if str(s.fin.phase) == "escape" else " Fall back to the pod (you can board again)")
		return true
	return false

static func use(s):
	finish(s, 0)

## derelict.finish_ship: you are leaving, one way or the other.
static func left(s, died: bool):
	s.g.finale.on_leave(s.mission, int(s.fin.outcome) if not died else -1, died)

# ------------------------------------------------------------------- show

static func text(s) -> String:
	match str(s.fin.phase):
		"assault":
			return "Fight your way forward to the bridge"
		"bridge":
			return "Bring down the bodyguards" if shielded(s) else "Take down %s" % str(s.captain.name)
		"kneel":
			return "%s is beaten: take them prisoner or shoot" % str(s.captain.name)
	return "Run for the pod at the breach"

static func hud(s) -> Array:
	if not on(s):
		return []
	var f: Dictionary = s.fin
	if str(f.phase) == "escape":
		return [["THE REACTOR GOES IN %d s" % ceili(float(f.sd)), Color("#ff4a4a")]]
	if float(f.clock) > 0.0:
		return [["The breach holds for %d:%02d" % [int(f.clock) / 60, int(f.clock) % 60], Color("#ffb347") if float(f.clock) < 60.0 else Style.CYAN]]
	return [["The breach is overrun: they are coming in behind you", Color("#ff4a4a")]]

## Red alarm light, brighter with each hit; starlight through the bow.
static func paint(s, lm):
	if not on(s):
		return
	if int(s.fin.stage) >= 3:
		lm.pool(_bow(s), T * 6.0, InteriorLight.COLD, 1.3)

static func draw(s, v):
	if not on(s):
		return
	var f: Dictionary = s.fin
	var e: Dictionary = s.captain
	var gone: float = v.gone_y
	v.gone_y = -INF
	# your side's capitals, holding station off either beam
	var fac := str(def(s).ally)
	for i in range(4):
		var sg := -1.0 if i % 2 == 0 else 1.0
		var p := Vector2(s.mw * T * 0.5 + sg * (s.mw * T * 0.5 + 95.0 + 40.0 * (i / 2)), s.mh * T * (0.14 + 0.25 * i) + sin(float(s.t) * 0.13 + i * 2.0) * 34.0)
		if s.visible_at(p, 200.0):
			v.put(FStyle.ship(fac, "battleship" if i % 3 else "dreadnought"), p, -PI * 0.5 + sg * 0.12, 0.9, Color(0, 0, 0, 1), -30.0, -9000.0 + i)
	var pulse := 0.5 + 0.5 * sin(float(s.t) * (7.0 if str(f.phase) == "escape" else 3.0))
	for r in range(s.rooms.size()):
		var c: Vector2 = s.room_centre(r)
		if s.visible_at(c, 120.0):
			v.add_light(c, 60.0, 190.0, Color(1.0, 0.12, 0.08), (0.35 if str(f.phase) != "escape" else 0.8) * pulse)
	if float(f.flash) > 0.0:
		v.add_light(s.player.p + Vector2(float(f.flash_side) * 150.0, -20.0), 70.0, 420.0, Color(1.0, 0.85, 0.6), 1.8 * float(f.flash))
	if not e.dead and s.visible_at(e.p, 40.0):
		v.add_light(e.p, 24.0, 60.0, Color("#ff7a3a") if str(def(s).special) == "slam" else Color("#b07aff"), 0.9)
	for h in f.haz:
		if str(h.kind) == "fire" and float(h.t) > 0.0:
			v.add_light(h.p, 12.0, float(h.r) * 1.6, Color(1.0, 0.45, 0.15), 1.2 * float(h.t) / float(h.dur))
	# the pod in the breach
	v.add_light(s.exit_p, 26.0, 110.0, Color(0.4, 1.0, 0.6) if str(f.phase) == "escape" else Color(0.4, 0.8, 1.0), 0.6 + 0.4 * pulse)
	if v.has_sprite("vx_cargo_pod"):
		v.put("vx_cargo_pod", s.exit_p + Vector2(0, T * 1.6), -PI * 0.5, 2.2, Color(0, 0, 0, 1), s.deck_z, s.exit_p.y + T * 1.6)
	# fires coming up through the plates
	for h in f.haz:
		if str(h.kind) == "fire" and float(h.t) > 0.0 and s.visible_at(h.p, 60.0):
			var u := clampf(float(h.t) / float(h.dur), 0.0, 1.0)
			for i in range(4):
				var q: Vector2 = h.p + Vector2.from_angle(i * 2.1 + float(h.p.x)) * float(h.r) * (0.5 if i else 0.0)
				Blasts.flame(v, q, float(s.t) + i * 0.17, (0.35 + 0.6 * u) * (1.0 if i == 0 else 0.7), i * 1.7, s.deck_z, q.y + 6.0)
	_draw_special(s, v)
	# wreckage on its way out through the bow
	for j in f.junk:
		var kind := int(float(j.sz) * 7.0)
		if kind % 3 == 0 and v.has_sprite("vx_wreck_chunk_%d" % (kind % 2)):
			v.put("vx_wreck_chunk_%d" % (kind % 2), j.p, float(j.a), float(j.sz) * 0.16, Color(0, 0, 0, 1), s.deck_z + 16.0)
		else:
			Blasts.plate(v, kind, j.p, float(j.a), float(j.sz) * 0.09, s.deck_z + 16.0)
	if str(f.phase) == "escape" and float(f.fall) > 0.0:
		_draw_fall(s, v)
	v.gone_y = gone

## The target's attack on its way, and what holds them behind their guards.
static func _draw_special(s, v):
	var f: Dictionary = s.fin
	var e: Dictionary = s.captain
	var t := float(s.t)
	for h in f.haz:
		var u := clampf(float(h.t) / float(h.dur), 0.0, 1.0)
		if float(h.t) <= 0.0:
			continue
		if str(h.kind) == "slam" and s.visible_at(h.p, 140.0):
			var p: Vector2 = (h.from as Vector2).lerp(h.p, u)
			var z: float = s.deck_z + s.GUN_H * (1.0 - u) + LOB * sin(PI * u)
			v.put("vx_wr_shell", p, ((h.p as Vector2) - h.from).angle(), 1.5, Color(0, 0, 0, 1), z, p.y + 20.0)
			v.add_light(p, z, 70.0, Color(1.0, 0.5, 0.2), 1.6)
			for i in range(6):              # its fuse burning behind it
				var w := maxf(0.0, u - 0.022 * (i + 1))
				var c: Vector2 = (h.from as Vector2).lerp(h.p, w)
				Energy.mid(v, "vx_fx_spark", c, s.deck_z + s.GUN_H * (1.0 - w) + LOB * sin(PI * w), t * 6.0 + i, 1.5 - 0.2 * i, v.energy(Color(1.0, 0.55, 0.2)), c.y + 19.0)
		elif str(h.kind) == "lance":
			var dir := Vector2.from_angle(float(h.a))
			var q: Vector2 = h.p + dir * 24.0
			var z: float = s.deck_z + s.GUN_H
			Energy.orb(v, q, 2.5 + 8.0 * u, v.energy(LANCE_COL), t, z, q.y + 8.0)
			for i in range(5):              # light drawn in from where it will go
				var n := fposmod(t * 1.7 + i * 0.2, 1.0)
				Energy.mid(v, "vx_fx_spark_cold", q + dir * 62.0 * (1.0 - n) + dir.orthogonal() * sin(i * 2.4) * 17.0 * (1.0 - n), z, t * 5.0 + i, 0.6 + 0.6 * u, v.energy(LANCE_COL), q.y + 9.0)
			v.add_light(q, z, 40.0 + 80.0 * u, LANCE_COL, 0.5 + 1.6 * u)
	for x in f.shots:
		var k := clampf(float(x.t) / 0.32, 0.0, 1.0)
		Energy.beam(v, x.a, x.b, v.energy(LANCE_COL, 0.0, 0.7 * (1.0 - k)), t, LANCE_W * (0.4 + 0.6 * k), s.deck_z + s.GUN_H)
		for i in range(4):
			v.add_light((x.a as Vector2).lerp(x.b, (i + 0.5) / 4.0), 30.0, 120.0, LANCE_COL, 1.6 * k)
	if e.dead or not s.visible_at(e.p, 40.0):
		return
	if shielded(s):
		var gold := Color(1.0, 0.72, 0.28)
		Energy.shell(v, e.p, 23.0, v.energy(gold.darkened(0.35), -0.2, 0.0), t, s.deck_z + s.GUN_H, e.p.y + 12.0)
		for gd in f.guards:
			if not gd.dead:
				Energy.beam(v, gd.p, e.p, v.energy(gold, 0.0, 0.3), t, 2.6, s.deck_z + s.GUN_H)
	elif float(f.calm) > 0.0:
		Energy.shell(v, e.p, 24.0 + 10.0 * (1.0 - float(f.calm)), v.energy(Color(0.35, 0.55, 0.75), -0.2, 0.9 * (1.0 - float(f.calm))), t, s.deck_z + s.GUN_H, e.p.y + 12.0)

## How far across the hull reaches at height y.
static func _span(s, y: float) -> Vector2:
	var x := Vector2(1e9, -1e9)
	for rc in s.rooms:
		if float(rc.position.y - 1) * T <= y and float(rc.end.y + 1) * T >= y:
			x = Vector2(minf(x.x, float(rc.position.x) * T), maxf(x.y, float(rc.end.x) * T))
	return x if x.x < x.y else Vector2(s.exit_p.x - 40.0, s.exit_p.x + 40.0)

## The decks going: the floor is torn off along a ragged, glowing line
## (shaders/torn_floor), fires stand along it, and the plates it sheds turn
## over and drop away behind you.
static func _draw_fall(s, v):
	var y := fall_y(s)
	var t := float(s.t)
	var x := _span(s, y + 20.0)
	var n := maxi(3, int((x.y - x.x) / 46.0))
	for i in range(n):
		var q := Vector2(lerpf(x.x, x.y, (i + 0.5) / n) + 9.0 * sin(i * 4.7), y + 13.0 + 7.0 * sin(i * 2.9 + floorf(y / 30.0)))
		if s.visible_at(q, 40.0):
			Blasts.flame(v, q, t + i * 0.23, 0.55 + 0.3 * fposmod(i * 0.618 + floorf(y / 60.0) * 0.37, 1.0), i * 1.3, s.deck_z, q.y)
			if i % 2 == 0:
				v.add_light(q, 14.0, 95.0, Color(1.0, 0.42, 0.12), 1.0 + 0.3 * sin(t * 11.0 + i))
	for i in range(18):
		var cyc := t * (0.42 + 0.02 * (i % 5)) + i * 0.377
		var u := fposmod(cyc, 1.0)
		var sd := fposmod(sin(floorf(cyc) * 12.9 + i * 78.2) * 43758.5, 1.0)
		var q := Vector2(lerpf(x.x, x.y, sd) + (sd - 0.5) * 60.0 * u, y - 6.0 - 170.0 * u)
		if s.visible_at(q, 60.0):
			Blasts.plate(v, i, q, t * (0.5 + sd) * (1.0 if i % 2 else -1.0) + i, (0.95 - 0.45 * u) * (0.55 + 0.75 * sd), s.deck_z - 130.0 * u * u, q.y - 500.0 * u)

static func draw_fx(s):
	if not on(s):
		return
	var f: Dictionary = s.fin
	var ci: CanvasItem = s.fx_node
	var t := float(s.t)
	var flat := Vector2(0, -s.deck_z * s.vox.view_tan)
	# air and wreckage going out through the bow
	if int(f.stage) >= 3:
		var bow := _bow(s)
		var rc: Rect2i = s.rooms[s.goal_room]
		var streaks := 26 if float(f.pull) > 0.0 else 9
		for i in range(streaks):
			var u := fposmod(t * (1.9 if float(f.pull) > 0.0 else 0.7) + i * 0.618, 1.0)
			var from := Vector2((float(rc.position.x) + fposmod(i * 3.7, float(rc.size.x))) * T, float(rc.end.y) * T)
			var q := from.lerp(bow, u)
			ci.draw_line(q + flat, q.lerp(bow, 0.09) + flat, Color(0.8, 0.92, 1.0, 0.45 * sin(u * PI)), 1.1)
	# a broadside going home on the hull
	for b in f.beams:
		var sg := float(b.side)
		var hx: float = s.mw * T * 0.5 + sg * (s.mw * T * 0.5 - 30.0)
		var a := Vector2(hx + sg * 340.0, float(b.y) + 40.0)
		var z := Vector2(hx, float(b.y))
		var col: Color = FStyle.fx(str(def(s).ally)).get("col", Color("#8fd8ff"))
		ci.draw_line(a, z, Color(col, 0.35), 9.0)
		ci.draw_line(a, z, Color(1, 1, 1, 0.9), 2.6)

## The target's health across the top while you fight them, and the reactor
## clock while you run.
static func draw_hud(s):
	if not on(s) or s.dead or s.leaving:
		return
	var f: Dictionary = s.fin
	var ci: Control = s.hud
	var vs: Vector2 = s.get_viewport_rect().size
	var fn: Font = s.g.ui.ui_caps if s.g.ui != null and s.g.ui.get("ui_caps") != null else ThemeDB.fallback_font
	var sc := clampf(vs.y / 900.0, 0.8, 1.6)
	if str(f.phase) == "escape":
		var k2 := 1.0 if float(f.sd) > 10.0 else 0.6 + 0.4 * sin(float(s.t) * 12.0)
		var tx := "%04.1f" % maxf(0.0, float(f.sd))
		var fs := int(64 * sc)
		ci.draw_string_outline(fn, Vector2(0, 86.0 * sc), tx, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, int(10 * sc), Color(0, 0, 0, 0.7))
		ci.draw_string(fn, Vector2(0, 86.0 * sc), tx, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1.0, 0.3, 0.22, k2))
		ci.draw_string(fn, Vector2(0, 108.0 * sc), "REACTOR OVERLOAD  ·  GET TO THE POD", HORIZONTAL_ALIGNMENT_CENTER, vs.x, int(15 * sc), Color(1.0, 0.75, 0.6))
		# which way: the breach is always aft
		var d: float = s.exit_p.distance_to(s.player.p)
		if d > 90.0:
			var c := Vector2(vs.x * 0.5, vs.y - 120.0 * sc + 6.0 * sin(float(s.t) * 6.0))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -10) * sc, c + Vector2(16, -10) * sc, c + Vector2(0, 14) * sc]), Color("#8fe07a"))
			ci.draw_string(fn, c + Vector2(-100, -18) * sc, "%d m" % int(d / 10.0), HORIZONTAL_ALIGNMENT_CENTER, 200.0 * sc, int(14 * sc), Color("#8fe07a"))
	elif str(f.phase) in ["bridge", "kneel"]:
		var e: Dictionary = s.captain
		var w := minf(520.0 * sc, vs.x - 60.0)
		var rc := Rect2(vs.x * 0.5 - w * 0.5, 56.0 * sc, w, 12.0 * sc)
		var col := Color("#ffc457") if shielded(s) else Color("#ff4a3a")
		ci.draw_string_outline(fn, rc.position + Vector2(0, -9.0 * sc), str(e.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, int(20 * sc), int(5 * sc), Color(0, 0, 0, 0.7))
		ci.draw_string(fn, rc.position + Vector2(0, -9.0 * sc), str(e.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, int(20 * sc), Color(1, 0.93, 0.85))
		ci.draw_rect(rc.grow(3.0), Color(0.02, 0.03, 0.05, 0.8))
		ci.draw_rect(Rect2(rc.position, Vector2(w * clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0), rc.size.y)), col)
		for i in [1, 2]:
			ci.draw_line(rc.position + Vector2(w * i / 3.0, 0), rc.position + Vector2(w * i / 3.0, rc.size.y), Color(0, 0, 0, 0.8), 2.0)
		if shielded(s):
			ci.draw_string(fn, rc.position + Vector2(0, 30.0 * sc), "SHIELDED BY THE BODYGUARDS", HORIZONTAL_ALIGNMENT_CENTER, w, int(13 * sc), col)
	if float(f.flash) > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(1.0, 0.9, 0.7, 0.16 * float(f.flash)))

## Behind the deck: stars that slide with the camera, and the battle's fires.
class Backdrop extends Node2D:
	var s
	func _init(owner):
		s = owner
	func _process(_dt):
		queue_redraw()
	func _draw():
		var vs := get_viewport_rect().size
		var cam: Vector2 = s.cam
		var t := float(s.t)
		for i in range(170):
			var dp := 0.15 + 0.25 * fposmod(i * 0.37, 1.0)
			var p := Vector2(fposmod(i * 0.61803 * vs.x - cam.x * dp * 3.0, vs.x), fposmod(i * 0.754877 * vs.y - cam.y * dp * 3.0, vs.y))
			draw_circle(p, 0.8 + 1.1 * dp * 2.0, Color(0.75, 0.85, 1.0, 0.25 + dp))
		for i in range(7):
			var cyc := t * 0.21 + i * 0.37
			var u := fposmod(cyc, 1.0)
			if u > 0.3:
				continue
			var sd := floorf(cyc) * 7.0 + i
			var q := Vector2(fposmod(sd * 0.618, 1.0) * vs.x, fposmod(sd * 0.377, 1.0) * vs.y)
			draw_circle(q, 10.0 + 90.0 * u, Color(1.0, 0.6, 0.25, 0.4 * (1.0 - u / 0.3)))
			draw_circle(q, 5.0 + 30.0 * u, Color(1.0, 0.95, 0.8, 0.8 * (1.0 - u / 0.3)))
