extends RefCounted
## Missions play item 3: dark and dangerous caves, and the suit light that
## makes the dark matter. Static helpers over the site scene `s`
## (derelict.gd), like site_twist.gd, so the scene only carries hooks:
##
##   setup(s)        after the site is built, before relight(): which cave
##                   rooms keep a lantern, the ambush squads in side tunnels,
##                   whether the boss may bolt for a back exit
##   step(s, dt)     every frame: how dark it is where you stand, how far
##                   off you can be spotted, ambush triggers, the boss's run
##   lurk(s, e)      step_enemy(): an ambusher waiting in a side tunnel
##                   (true = it keeps waiting this frame)
##   toggle(s)       the suit light key (L / D-Up)
##   lights(s, v)    the beam's live lights on walls, props and bodies
##   lit(s, p)       lamp_light(): does a cave lantern hang here
##
## The suit light works in every contract site and boarded ship. It is on
## when you arrive: a beam ahead of you and a glow round you. Switch it off
## and, while you stand somewhere dark, guards only spot you at close range
## (SIGHT_DARK of their usual reach); a shot gives you away for a moment.
## Somewhere lit, the light makes no difference to them.
##
## Caves: only the entry cavern, the boss's hideout and one cavern in four
## at most keep their lanterns; the tunnels between have one now and then,
## the dead-end side tunnels none. Guards wait in those side tunnels (taken from
## the site's own guards, so a cave is no bigger a fight) and rush you when
## you pass the mouth, hear you close, or take a shot. A bounty's boss may
## run for a back exit at the end of a side tunnel once badly hurt (the flee
## twist always does; otherwise one cave in two, CAVE_RUN).
## No cave-ins (Angus, 2026-12-21).

const SiteTwist := preload("res://src/stations/site_twist.gd")
const T := 24.0                     # derelict.gd tile size
const GRACE := 3.0                  # derelict.gd: the airlock cycling
const SIGHT_DARK := 0.4             # share of their sight range with your light off in the dark
const SIGHT_DIM := 0.7              # ... in half light
const DARK_LUM := 0.22              # light map brightness below which a spot counts as dark
const DIM_LUM := 0.45
const SHOT_SHOW := 2.0              # s a shot gives you away
const BEAM_LEN := 200.0             # wu
const BEAM_HALF := 0.42             # rad either side of your aim
const BEAM_RAYS := 22
const BEAM_RINGS := 6
const LIT_SHARE := 3                # one cavern in this many keeps its lanterns
const MOUTH_R := 4.5 * T            # passing this close to a side tunnel's mouth springs it
const HEAR_STEP := 2.2 * T          # an ambusher this close hears you, whatever the light
const CAVE_RUN := 0.5               # chance a cave boss without the flee twist runs anyway
const RUN_AT := 0.6                 # (site_twist.gd) a boss runs below this share of health

static func setup(s):
	s.dark = {"on": true, "sight": 1.0, "dark": 0.0, "lum": 1.0, "beam": null, "pts": PackedVector2Array(),
		"lit": {}, "ambush": [], "pockets": [], "run": false, "ran": false, "hinted": false}
	if not usable(s):
		return
	if s.theme() != "cave" or s.plan.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0xca7e
	# rooms that keep their lanterns: the entry, the hideout, one in three
	var lit_n := 0
	for i in range(s.rooms.size()):
		var roll := r.randi() % LIT_SHARE == 0
		if i == s.start_room or i == s.goal_room or (roll and lit_n < s.rooms.size() / 4):
			s.dark.lit[i] = true
			if i != s.start_room and i != s.goal_room:
				lit_n += 1
	# side tunnels that really are open floor
	for pk in s.plan.get("pockets", []):
		var mouth: Vector2 = (pk.mouth as Vector2) * T
		var end: Vector2 = (pk.end as Vector2) * T
		if s.floor_at(mouth) and s.floor_at(end) and end.distance_to(s.exit_p) > T * 8.0:
			s.dark.pockets.append({"mouth": mouth, "end": end, "room": int(pk.room)})
	# and the dark caverns (side caverns with one way in first): their far
	# side, away from the way you come in, is as good a hiding place
	for i in _leaves(s):
		var c: Vector2 = s.room_centre(i)
		var nb: Vector2 = s.room_centre(_way_in(s, i))
		var rr: Rect2i = s.rooms[i]
		var half := Vector2(rr.size) * T * 0.5
		var away := (c - nb).normalized()
		var end: Vector2 = s.clear_spot(c + Vector2(away.x * half.x, away.y * half.y) * 0.7)
		var mouth: Vector2 = c - Vector2(away.x * half.x, away.y * half.y) * 0.9
		if s.floor_at(end):
			s.dark.pockets.append({"mouth": mouth, "end": end, "room": i})
	_ambushes(s, r)
	# the boss's back exit: the flee twist always uses it; otherwise a coin
	var m: Dictionary = s.mission
	if str(m.get("type", "")) == "bounty" and str(m.get("mtwist", "")) != "flee" and not m.has("named") and not s.dark.pockets.is_empty():
		s.dark.run = r.randf() < CAVE_RUN and not bool(m.get("cave_ran", false))

## Dark caverns other than the start and the goal, those with one way in
## first.
static func _leaves(s) -> Array:
	var out: Array = []
	for i in range(s.rooms.size()):
		if i == s.start_room or i == s.goal_room or s.dark.lit.has(i) or _links_of(s, i).is_empty():
			continue
		out.append(i)
	out.sort_custom(func(a, b): return _links_of(s, a).size() < _links_of(s, b).size())
	return out

## The cavern you come into room i from: its neighbour nearest the start.
static func _way_in(s, i: int) -> int:
	var best := -1
	for o in _links_of(s, i):
		if best < 0 or int(s.plan.dist[o]) < int(s.plan.dist[best]):
			best = o
	return best

static func _links_of(s, i: int) -> Array:
	var out: Array = []
	for l in s.plan.get("links", []):
		if int(l[0]) == i:
			out.append(int(l[1]))
		elif int(l[1]) == i:
			out.append(int(l[0]))
	return out

## Can this scene use the suit light (not the prison: no suit there).
static func usable(s) -> bool:
	return str(s.mission.get("type", "")) != "prison"

## Move some of the site's own guards into the side tunnels to wait.
static func _ambushes(s, r: RandomNumberGenerator):
	if s.SiteRun.fx(s).has("map"):
		return                  # you know where they would have waited (site_run.gd)
	var pool: Array = []
	for e in s.enemies:
		var ri := int(e.room)
		if not e.boss and ri != s.start_room and ri != s.goal_room and not s.dark.lit.has(ri):
			pool.append(e)
	if pool.size() < 2:
		for e in s.enemies:
			if not e.boss and int(e.room) != s.goal_room and not pool.has(e):
				pool.append(e)
	var per: int = 1 + (1 if s.tier_n() >= 3 else 0) + (1 if s.tier_n() >= 5 else 0)
	var k := 0
	for pk in s.dark.pockets:
		var squad: Array = []
		for n in range(per):
			if pool.is_empty():
				break
			var e: Dictionary = pool.pop_at(r.randi() % pool.size())
			if s.flies(e):
				continue      # drones don't lurk
			e.p = s.clear_spot(pk.end + Vector2.from_angle(float(n) * 2.1 + float(k)) * T * 0.6)
			e.to = e.p
			e.face = (pk.mouth - pk.end).angle()
			e.state = "ambush"
			e.lair = k
			squad.append(e)
		if not squad.is_empty():
			s.dark.ambush.append({"pk": pk, "squad": squad, "sprung": false})
		k += 1

# ------------------------------------------------------------- every frame

static func step(s, dt: float):
	if s.dark.is_empty() or not usable(s):
		return
	var d: Dictionary = s.dark
	var lum := 1.0
	if s.lmap != null:
		lum = s.lmap.at(s.player.p).get_luminance()
	d.lum = lum
	d.dark = clampf(1.0 - lum / 0.9, 0.12, 1.0)
	var shot: bool = s.t - float(s.player.get("last_shot", -99.0)) < SHOT_SHOW
	if bool(d.on) or shot or s.wits.beam:      # or a torch on you (wits.gd)
		d.sight = 1.0
	elif lum < DARK_LUM:
		d.sight = SIGHT_DARK
	elif lum < DIM_LUM:
		d.sight = SIGHT_DIM
	else:
		d.sight = 1.0
	if s.theme() == "cave" and not bool(d.hinted) and s.t > 1.5:
		d.hinted = true
		s.g.notify(s.g.controls.fill("Pitch dark in here. {suit_light} switches your suit light: off, they only spot you up close"), Color("#a7e2d6"))
	if bool(d.on):
		_cast(s)
	_beam(s)
	# the boss's back exit
	if bool(d.run) and not bool(d.ran):
		for e in s.enemies:
			if e.boss and not e.dead and not e.get("surrendered", false) and float(e.hp) < float(e.max_hp) * RUN_AT:
				d.ran = true
				s.mission.cave_ran = true
				SiteTwist.bolt(s, e)
				break

## A lurking ambusher: wait in the dark until you pass the tunnel mouth,
## come close, shoot one of them or the alarm goes up, then the whole squad
## rushes out together.
static func lurk(s, e: Dictionary) -> bool:
	var am: Dictionary = {}
	for a in s.dark.get("ambush", []):
		if (a.squad as Array).has(e):
			am = a
			break
	if am.is_empty():
		e.state = "patrol"
		return false
	var p: Vector2 = s.player.p
	var spring: bool = s.alarm or float(e.hit) > 0.0 or e.p.distance_to(p) < HEAR_STEP
	if not spring and s.t > GRACE:
		spring = p.distance_to(am.pk.mouth) < MOUTH_R
	if not spring:
		e.moving = false
		return true
	_spring(s, am)
	return false

static func _spring(s, am: Dictionary):
	if bool(am.sprung):
		return
	am.sprung = true
	var react: Array = s.td().react
	for o in am.squad:
		if o.dead:
			continue
		o.state = "fight"
		o.hunt = true
		o.cool = s.rng.randf_range(float(react[0]) * 0.5, float(react[1]) * 0.6)
	s.g.audio.play("alert", Vector2.ZERO)
	s.g.notify("Ambush! They were waiting in a side tunnel", Color("#ff8a4a"))
	s.shake = maxf(float(s.shake), 0.3)

static func toggle(s):
	if s.dark.is_empty() or not usable(s):
		return
	s.dark.on = not bool(s.dark.on)
	s.g.audio.play("tick", Vector2.ZERO, -4.0)
	s.g.notify("Suit light on" if s.dark.on else "Suit light off: harder to spot in the dark", Color("#a7e2d6"))

## Does a cave lantern hang at p (in a cavern that keeps its lanterns, or
## out in a tunnel)?
static func lit(s, p: Vector2) -> bool:
	if s.dark.is_empty() or s.dark.lit.is_empty():
		return true
	# the nearest cavern (a cavern's rim runs well past its core rect)
	var best := -1
	var bd := 1e9
	for i in range(s.rooms.size()):
		var rr: Rect2i = s.rooms[i]
		var r := Rect2(Vector2(rr.position) * T, Vector2(rr.size) * T)
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = i
	if in_pocket(s, Vector2i(p / T)):
		return false
	if best >= 0 and bd < T * 8.0:
		return s.dark.lit.has(best)
	# out in the tunnels: a lantern now and then
	var k := Vector2i(p / T)
	return absi(k.x * 7 + k.y * 13) % 4 == 0

## Is tile q in a side tunnel (no lanterns there)?
static func in_pocket(s, q: Vector2i) -> bool:
	if s.dark.is_empty():
		return false
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
	for pk in s.dark.pockets:
		var a: Vector2 = pk.mouth
		var b: Vector2 = pk.end
		var ab := b - a
		var tt := clampf((c - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
		if c.distance_to(a + ab * tt) < T * 4.0:
			return true
	return false

# ------------------------------------------------------------- the light

## How far the beam reaches: further with a lamp on your gun (gun_mods.gd).
static func reach(s) -> float:
	return BEAM_LEN * float(s.stats().get("lamp", 1.0))

## The beam's outline: rays fanned round your aim, each stopped at the rock.
static func _cast(s):
	var pts := PackedVector2Array()
	var o: Vector2 = s.player.p
	pts.append(o)
	var a0: float = s.aim.angle()
	var far := reach(s)
	for k in range(BEAM_RAYS + 1):
		var a := a0 - BEAM_HALF + 2.0 * BEAM_HALF * float(k) / BEAM_RAYS
		var dir := Vector2.from_angle(a)
		var ln := 10.0
		while ln < far and s.floor_at(o + dir * ln):
			ln += 8.0
		pts.append(o + dir * minf(ln + 6.0, far))
	s.dark.pts = pts

## The beam drawn on the ground, added over the scene (so it shows on the
## baked floor, which live lights don't reach), brighter the darker it is.
static func _beam(s):
	var d: Dictionary = s.dark
	if d.beam == null:
		if s.fx_node == null:
			return
		var n := Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
		n.draw.connect(func(): _draw_beam(s, n))
		s.world.add_child(n)
		s.world.move_child(n, s.fx_node.get_index())
		d.beam = n
	(d.beam as Node2D).position = Vector2(0, -s.floor_rise(s.player.p) * s.vox.view_tan)
	(d.beam as Node2D).queue_redraw()

static func _draw_beam(s, n: Node2D):
	if s.duel.place != null and s.duel.box.has_point(s.player.p):
		return                      # a lit picture (duel_place.gd): the light on people is enough
	var d: Dictionary = s.dark
	if not bool(d.on) or s.dead or (d.pts as PackedVector2Array).size() < 3:
		return
	var k: float = float(d.dark) * 0.42
	var pts: PackedVector2Array = d.pts
	var o: Vector2 = pts[0]
	var far := reach(s)
	# in rings out from you, so that it is soft along its sides all the way, not
	# only at the far end, and lies thinner where it stops at a wall
	var n_out := pts.size() - 1
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in range(n_out):
		var end: Vector2 = pts[i + 1] - o
		var side := smoothstep(0.0, 0.8, 1.0 - absf(float(i) / float(maxi(1, n_out - 1)) * 2.0 - 1.0))
		for j in range(BEAM_RINGS + 1):
			var u := float(j) / BEAM_RINGS
			var f := 1.0 - end.length() * u / far
			verts.append(o + end * u)
			cols.append(Color(1.0, 0.94, 0.82, k * side * f * (0.45 + 0.75 * f) * (1.0 - 0.5 * smoothstep(0.75, 1.0, u))))
			if i > 0 and j > 0:
				var a := i * (BEAM_RINGS + 1) + j
				var b := a - BEAM_RINGS - 1
				idx.append_array([b - 1, b, a, b - 1, a, a - 1])
	RenderingServer.canvas_item_add_triangle_array(n.get_canvas_item(), idx, verts, cols)
	# a soft glow round you, fading to nothing at its rim
	var c0 := Color(1.0, 0.92, 0.8, k * 0.35)
	var c1 := Color(1.0, 0.92, 0.8, 0.0)
	for i in range(16):
		var a := o + Vector2.from_angle(TAU * float(i) / 16.0) * 34.0
		var b := o + Vector2.from_angle(TAU * float(i + 1) / 16.0) * 34.0
		n.draw_polygon(PackedVector2Array([o, a, b]), PackedColorArray([c0, c1, c1]))

## Live lights along the beam (they light walls, props and whoever stands
## in it). Called first in draw_room so they get light slots.
static func lights(s, v):
	var d: Dictionary = s.dark
	if d.is_empty() or not bool(d.on) or s.dead or not usable(s):
		return
	var o: Vector2 = s.player.p
	var k: float = 0.4 + 0.6 * float(d.dark)
	var steps := [[60.0, 70.0, 0.9], [130.0, 95.0, 0.75]]
	if s.stats().has("lamp"):
		steps.append([215.0, 110.0, 0.7])
	for step in steps:
		var p: Vector2 = o + s.aim * float(step[0])
		var q := o
		while q.distance_to(o) < float(step[0]) and s.floor_at(q + s.aim * 8.0):
			q += s.aim * 8.0
		v.add_light(q, 26.0 + s.floor_rise(q), float(step[1]), Color(0.9, 0.94, 1.0), float(step[2]) * k)
		if q.distance_to(p) > 1.0:
			break

## The player's own glow: full with the light on, a faint suit glow off.
static func glow(s) -> float:
	if s.dark.is_empty() or not usable(s):
		return 1.0
	return 1.0 if bool(s.dark.on) else 0.25
