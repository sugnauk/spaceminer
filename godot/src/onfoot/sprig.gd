extends RefCounted
## The Thessil's seedling on a job (factions/kith.gd): when Sprig is the
## companion that follows you, it comes aboard derelicts and bases and out on
## planets too. Built by stations/derelict.gd as `sprig`, whose step and draw it
## shares, the same way as glimmer.gd.
##
##  * its basket carries SLOTS more things (personal.gd pack_slots())
##  * when nobody is hostile near you it wanders off, digs about and brings
##    something back, FINDS times a mission. Only what you have room for
##  * it walks in your footsteps, so it never gets stuck behind a wall, and
##    keeps close and low while there is a fight

const Machines := preload("res://src/art/machines.gd")
const SLOTS := 4
const FINDS := 3
const FIRST_T := 25.0
const EVERY_T := 70.0
const WORK_T := 2.5
const SPEED := 104.0
const HEEL := 26.0               # how far behind you it walks
const CRUMB := 8.0
const FEAR_R := 320.0
const REACH := Vector2(70.0, 150.0)      # how far off it goes to dig
const SCALE := 0.5
const LEAF := Color("#8fcd6e")
## What it finds: share of the odds, and what it says it was. "mag" is a
## magazine for the gun in your hands.
const FOUND := [["medpen", 4], ["mag", 3], ["food", 3], ["grenade", 1]]

var s
var p := Vector2.INF
var face := 0.0
var k := 0.0
var gone := 0.0                  # how far it has walked, for its legs
var moving := false
var crumbs: Array = []           # where you have walked, oldest first
var wait := FIRST_T
var dig := Vector2.INF           # the spot it is off to
var work := 0.0
var cheer := 0.0
var got := ""                    # what it is bringing you
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene
	rng.seed = 4177

func on() -> bool:
	var cm = s.g.get("companions") if s.g != null else null
	return cm != null and str(cm.active().get("kind", "")) == "sprig" and not s.dead and not (s.has_method("driving") and s.driving())

## Somebody close by who means you harm and knows it.
func danger() -> bool:
	return s.enemies.any(func(e): return not e.dead and not e.get("surrendered", false) and str(e.state) != "patrol" and (e.p as Vector2).distance_to(s.player.p) < FEAR_R)

func left() -> int:
	return FINDS - int(s.mission.get("sprig", 0))

func step(dt: float):
	if not on():
		p = Vector2.INF
		return
	k += dt
	cheer = maxf(0.0, cheer - dt)
	var me: Vector2 = s.player.p
	if p == Vector2.INF or p.distance_to(me) > 420.0:
		p = me
		crumbs = []
		dig = Vector2.INF
	if crumbs.is_empty() or (crumbs.back() as Vector2).distance_to(me) > CRUMB:
		crumbs.append(me)
		if crumbs.size() > 90:
			crumbs.pop_front()
	moving = false
	var bad := danger()
	if bad:
		dig = Vector2.INF
		work = 0.0
	elif dig == Vector2.INF and got == "" and left() > 0:
		wait -= dt
		if wait <= 0.0:
			dig = _spot(me)
			wait = 4.0 if dig == Vector2.INF else EVERY_T
	if dig != Vector2.INF:
		if _walk(dig, dt):
			work += dt
			if work >= WORK_T:
				work = 0.0
				dig = Vector2.INF
				got = _find()
		return
	if not crumbs.is_empty() and s.los(p, me):
		while crumbs.size() > 1 and (crumbs[0] as Vector2).distance_to(me) > HEEL:
			crumbs.pop_front()             # it can see you: no need for the long way round
	if p.distance_to(me) > HEEL and not crumbs.is_empty():
		if _walk(crumbs[0], dt) and crumbs.size() > 1:
			crumbs.pop_front()
	else:
		face = lerp_angle(face, (me - p).angle() if me != p else face, minf(1.0, dt * 4.0))
	if got != "" and p.distance_to(me) < HEEL + 12.0:
		_give()

## True once it is there.
func _walk(to: Vector2, dt: float) -> bool:
	var d := to - p
	if d.length() < 3.0:
		return true
	var q := p.move_toward(to, SPEED * (1.5 if p.distance_to(s.player.p) > 110.0 and dig == Vector2.INF else 1.0) * dt)
	gone += q.distance_to(p)
	p = q
	moving = true
	face = lerp_angle(face, d.angle(), minf(1.0, dt * 9.0))
	return false

## A bit of open floor it can walk straight to, out of your way.
func _spot(me: Vector2) -> Vector2:
	if p.distance_to(me) > 60.0:
		return Vector2.INF
	for i in range(14):
		var q := me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(REACH.x, REACH.y)
		if s.floor_at(q) and s.los(p, q) and [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)].all(func(o): return s.floor_at(q + o)):
			return q
	return Vector2.INF

## Something you have room for, or "".
func _find() -> String:
	var bag: Array = []
	for f in FOUND:
		var key := _key(str(f[0]))
		if key != "" and s.g.loadout.take_lock(key) == "":
			for i in range(int(f[1])):
				bag.append(key)
	return str(bag[rng.randi() % bag.size()]) if not bag.is_empty() else ""

func _key(what: String) -> String:
	match what:
		"mag":
			var gun: Dictionary = s.g.personal.gun()
			return "" if gun.is_empty() else "mag:" + str(gun.key)
		"food":
			return "food:bun"
	return what

func _give():
	var n: int = s.g.loadout.take({"k": got, "n": 1})
	if n > 0:
		s.mission.sprig = int(s.mission.get("sprig", 0)) + 1
		cheer = 1.4
		s.g.audio.play("collect", Vector2.ZERO, -4.0)
		s.g.notify("Sprig found something: %s" % s.g.loadout.item_name(got), LEAF)
	got = ""

func draw(v):
	if p == Vector2.INF or not s.visible_at(p, 40.0):
		return
	var pose := "walk" if moving else ("work" if work > 0.0 else ("cheer" if cheer > 0.0 else ("look" if danger() else "")))
	var z: float = s.floor_rise(p) + float(s.deck_z)
	v.put(Machines.bot_pose("vx_bot_sprig", pose, k, gone), p, face, SCALE, Color(0, 0, 0, 1), z, p.y + 0.1)
	v.add_light(p, z + 14.0, 46.0, Color(0.7, 1.0, 0.5), 0.45)
