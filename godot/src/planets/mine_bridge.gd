extends RefCounted
## The Kettle Bridge on Steadfast in Haven, and the miners who can't cross it
## (scene.span on surface.gd; the ground is mine_bridge_gen.gd's). Farside Mine
## has the crusher and the lift, the miners have the ore and the wrong side of
## the canyon: their loaded carts stand in a row at the east end.
##
##   by day   the shift boss watches the gate, one mends a cart, one shovels up
##            what fell off another, two talk, one sits by the stove; a goat
##            helps itself
##   at night all but one sleep in the tents, in a storm they go inside
##
## The bridge is drawn on a layer of its own under everybody's shadow (`deck`):
## its slabs, the iron beam and the arches under its south side. Rails, gate and
## carts stand among the people. Models: art/voxel/pipeline/mine_bridge.py.

const Gen := preload("res://src/planets/surface_gen.gd")
const Ground := preload("res://src/planets/mine_bridge_gen.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Chores := preload("res://src/planets/job_chores.gd")
const T := 24.0
const LONG := 96.0               # a length of the bridge
const TOP := 6.0                 # its walking side over the foot of the model
const SIDE := 117.0              # the rails, from its middle
const GATE := 5.5                # tiles from the west end to the gate
const PILLAR := 126.0            # the gate's two pillars, from the middle
const BEAM_Z := 126.0
const LAMP_Z := 54.0
const AMBER := Color(1.0, 0.72, 0.34)
const HEAR := 170.0
const TALK := 36.0
const TENTS := [Vector2(91.5, 42.5), Vector2(95.5, 41.8)]
## model, where (tiles), how it is turned, how big, half the foot it stands on
const CAMP := [["vx_wd_tent", 91.5, 42.5, 0.0, 1.25, [32, 14]], ["vx_wd_tent", 95.5, 41.8, 0.0, 1.25, [32, 14]], ["vx_mb_kettle", 92.0, 46.2, 0.0, 1.0, [10, 8]],
	["vx_wd_log", 89.9, 46.6, 1.35, 0.8, [7, 20]], ["vx_mb_board", 87.2, 44.4, 0.0, 1.0, [22, 4]], ["vx_st_line", 99.6, 43.2, 0.0, 1.0, [24, 4]],
	["vx_dec_crates", 98.2, 46.0, 0.4, 1.0, [12, 8]], ["vx_int_clut_barrels", 88.6, 42.4, 0.0, 1.0, [11, 7]]]
## The carts in their row: model, where, turned, a wedge under its wheel
const CARTS := [["cart_full", 80.4, 52.2, PI], ["cart_full", 77.0, 48.3, PI - 0.05], ["cart_full", 84.4, 49.2, PI + 0.04], ["cart_full", 88.2, 52.6, PI - 0.03], ["cart_1", 92.4, 54.2, PI + 0.10], ["cart", 96.6, 49.6, PI - 0.55]]
const BOSS := {"name": "Hob Marrin", "job": "dockhand", "seed": 6120}
const SAY := {
	"boss": {
		"day": ["Marrin. I run the day shift at Farside, when there is one.", "Six carts of good blue ore, and the crusher is over there. We're over here.",
			"There's one bridge over the Kettle. One. My grandmother cut the stone for it.", "You can't go round. Two of ours tried to climb down. The mist doesn't stop where you think it does."],
		"night": ["I take the night watch. I'd only lie there listening to the lanterns creak."]},
	"crew": {
		"day": ["Count the marks on the board. Every one's a day nobody got paid.", "The goat's the only one of us getting fat.", "Hear that? No, nor do I. You used to hear the crusher from here.",
			"Drop a stone off the side and count. I got to nine and gave up."],
		"night": ["Can't sleep. It's the quiet."]}}

var sc
var s                            # the scene, as job_chores.gd calls it
var g
var rng := RandomNumberGenerator.new()
var deck                         # the layer the bridge is drawn on
var mid := Vector2.ZERO          # the middle of the roadway
var up := 0.0                    # how high it lies
var folk: Array = []             # {who, p, home, face, walk, moving, goal, arms, doing, legs, chore, i, n, say, st}
var chores: Chores
var goat := {}
var state := ""                  # day | night | storm
var hail := false

func _init(scene, low: Node2D):
	sc = scene
	s = scene
	g = sc.g
	rng.seed = int(sc.site.seed)
	var r: Rect2i = sc.map.deck
	mid = (Vector2(r.position) + Vector2(r.size) * 0.5) * T
	up = Gen.lift_at(sc.map, mid)
	deck = Voxel.new(null)
	deck.show_behind_parent = false
	deck.sprites = sc.vox.sprites
	deck.draw_fn = _draw_deck
	low.add_child(deck)
	_stand()
	chores = Chores.new(self)
	_people()
	_change(_wants())
	for a in folk:                                     # they have been at it for a while
		if a.st != "in" and a.has("chore"):
			a.p = a.chore.at

static func at(x: float, y: float) -> Vector2:
	return Vector2(x, y) * T

func gate() -> Vector2:
	return Vector2(float((sc.map.deck as Rect2i).position.x + GATE) * T, mid.y)

## What you walk into.
func _stand():
	for x in CAMP:
		var half := Vector2(x[5][0], x[5][1])
		sc.solids.append(Rect2(at(x[1], x[2]) - half, half * 2.0))
	for c in CARTS:
		sc.covers.append(Rect2(at(c[1], c[2]) - Vector2(28, 13), Vector2(56, 26)))
	for sd in [-1.0, 1.0]:
		sc.solids.append(Rect2(gate() + Vector2(-22, sd * PILLAR - 25), Vector2(44, 50)))
	for p in lamps():
		sc.map.lamps.append(p)
	sc.map.lamps.append(at(92.0, 47.0))

func lamps() -> Array:
	var out: Array = []
	for sd in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			out.append(gate() + Vector2(e * 30.0, sd * PILLAR + 6.0))
	return out

# --------------------------------------------------------------- the miners

func _miner(who: Dictionary, home: Vector2, say: String):
	folk.append({"who": who, "p": home, "home": home, "face": PI, "walk": 0.0, "moving": false, "goal": Vector2.INF, "arms": "", "legs": "", "say": say, "n": folk.size(), "i": folk.size(), "st": ""})

func _people():
	_miner(Folk.make(BOSS.job, BOSS.seed), at(75.0, 50.6), "boss")
	for i in range(5):
		_miner(Folk.make(["overalls", "dockhand", "flannel", "dockhand", "overalls"][i], 6200 + i * 23), TENTS[i % 2] * T + Vector2(0, 30), "crew")
	goat = {"p": at(97.4, 48.4), "home": at(97.4, 48.4), "face": 2.6, "walk": 0.0, "moving": false, "to": Vector2.INF, "wait": 4.0}

func _wants() -> String:
	if float(sc.wx.get("strength", 0.0)) > 0.45:
		return "storm"
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "day"

func _change(x: String):
	if x == state:
		return
	state = x
	for a in folk:
		chores.drop(a)
		a.legs = ""
		var i := int(a.i)
		if x != "day":
			if i == 0:
				a.st = ""
				if x == "night":
					chores.give(a, "watch", at(75.0, 50.6), gate())
				else:
					chores.give(a, "watch", at(93.0, 45.0), gate())
			elif a.st != "in":
				a.st = "bed"
				a.to = TENTS[i % 2] * T + Vector2(0, 26)
			continue
		a.st = ""
		match i:
			0: chores.give(a, "watch", at(75.0, 50.6), gate())
			1: chores.give(a, "fix", at(96.0, 51.0), at(96.6, 49.6))
			2: chores.give(a, "dig", at(94.7, 55.2), at(94.0, 54.6))
			3: chores.give(a, "talk", at(80.2, 49.4), at(81.6, 49.7))
			4: chores.give(a, "talk", at(81.6, 49.7), at(80.2, 49.4))
			_: chores.give(a, "sit", at(90.3, 46.6), at(92.0, 46.3))

## (job_chores.gd asks for these two)
func walk(a: Dictionary, to: Vector2, pace: float, dt: float, _quiet := false) -> bool:
	var d: Vector2 = to - a.p
	var l := pace * dt
	if d.length() <= maxf(l, 2.0):
		a.moving = false
		return true
	a.p += d.normalized() * l
	a.walk = float(a.walk) + l
	a.moving = true
	a.face = rotate_toward(float(a.face), d.angle(), dt * 9.0)
	return false

func face_to(a: Dictionary, p: Vector2, dt: float):
	a.face = rotate_toward(float(a.face), (p - (a.p as Vector2)).angle(), dt * 6.0)

func step(dt: float):
	if dt <= 0.0:
		return
	_change(_wants())
	var me: Vector2 = sc.player.p
	for a in folk:
		a.moving = false
		if a.st == "in":
			continue
		if a.st == "bed":
			if walk(a, a.to, 58.0, dt):
				a.st = "in"
		elif me.distance_to(a.p) < 60.0 and str(a.chore.k) in ["watch", "talk"]:
			face_to(a, me, dt)
			a.arms = ""
			a.doing = "talk"
		elif str(a.chore.k) == "sit":
			a.chore.t = float(a.chore.t) + dt
			if (a.p as Vector2).distance_to(a.chore.at) > 8.0:
				a.legs = ""
				walk(a, a.chore.at, 58.0, dt)
			else:
				face_to(a, a.chore.look, dt)
				a.legs = "sit"
				a.doing = "drink"
		else:
			chores.step(a, dt)
	_goat(dt)
	if not hail and sc.pfly == null and state != "storm" and me.distance_to(folk[0].p) < HEAR:
		hail = true
		_speak(folk[0])

## It wanders between the camp and the carts, and stops to eat something.
func _goat(dt: float):
	goat.moving = false
	goat.wait = float(goat.wait) - dt
	if float(goat.wait) > 0.0:
		return
	if goat.to == Vector2.INF:
		goat.to = sc.clear_spot(goat.home + Vector2(rng.randf_range(-150, 90), rng.randf_range(-70, 80)))
	if walk(goat, goat.to, 34.0, dt):
		goat.to = Vector2.INF
		goat.wait = rng.randf_range(4.0, 11.0)

func _speak(a: Dictionary, now := false):
	var l: Array = SAY[a.say]["night" if state == "night" else "day"]
	var boss: bool = str(a.say) == "boss"
	g.comms.say(BOSS.name if boss else "Miner", "The Kettle Bridge", str(l[int(a.n) % l.size()]), Color("#d9b48a"), false, now, "",
		Portrait.make({"name": BOSS.name if boss else "Miner", "out": str(a.who.job), "seed": int(a.who.seed), "cloth": int(a.who.cloth)}))
	a.n = int(a.n) + 1

func near() -> bool:
	for a in folk:
		if a.st != "in" and sc.player.p.distance_to(a.p) < TALK:
			sc.near = {"kind": "span", "who": a, "at": a.p}
			sc.prompt = "%s Talk to %s" % [g.controls.prompt("interact"), BOSS.name if str(a.say) == "boss" else "the miner"]
			return true
	return false

func use(n: Dictionary):
	_speak(n.who, true)

# ----------------------------------------------------------------- drawing

const LIT := ["sun_dir", "sun_col", "sun_power", "amb_col", "fill_col", "rim_col", "rock_tint", "bands", "grain", "palette"]

func _draw_deck(v):
	v.view_tan = sc.vox.view_tan
	for k in LIT:
		v.material.set_shader_parameter(k, sc.vox.material.get_shader_parameter(k))
	var none := Color(0, 0, 0, 1)
	for p in lamps():
		v.add_light(p, up + LAMP_Z, 210.0, AMBER, 0.9)
	v.add_light(at(92.0, 47.0), up + 12.0, 110.0, AMBER, 0.7)
	var x0: float = float((sc.map.deck as Rect2i).position.x) * T
	var n := int(float((sc.map.deck as Rect2i).size.x) * T / LONG)
	for i in range(n):
		var p := Vector2(x0 + (i + 0.5) * LONG, mid.y)
		if not sc.view_rect.grow_individual(80.0, 60.0, 80.0, 420.0).has_point(p - Vector2(0, up * v.view_tan)):
			continue
		var south := p + Vector2(0, SIDE)
		v.put(["vx_mb_arch_r", "vx_mb_arch_l", "vx_mb_pier"][(i + 1) % 3], south + Vector2(0, -8), 0.0, 1.0, none, up - 38.0 - 129.0, -2.0)
		v.put("vx_mb_deck_%d" % ((i * 3 + i / 4) % 4), p, 0.0, 1.0, none, up - TOP, 0.0)
		v.put("vx_mb_edge", south, 0.0, 1.0, none, up - 38.5, 1.0)

func draw(v):
	var none := Color(0, 0, 0, 1)
	for p in lamps():
		if sc.visible_at(p, 200.0):
			v.add_light(p, up + LAMP_Z, 150.0, AMBER, 0.9)
	var x0: float = float((sc.map.deck as Rect2i).position.x) * T
	var n := int(float((sc.map.deck as Rect2i).size.x) * T / LONG)
	for i in range(n):
		for sd in [-1.0, 1.0]:
			var p := Vector2(x0 + (i + 0.5) * LONG, mid.y + sd * SIDE)
			if sc.visible_at(p, 80.0):
				v.put("vx_mb_rail_%d" % (1 if (i * 2 + int(sd > 0.0)) % 5 == 1 else 0), p, 0.0, 1.0, none, up, p.y)
	var q := gate()
	if sc.visible_at(q, 260.0):
		for sd in [-1.0, 1.0]:
			v.put("vx_mb_gate", q + Vector2(0, sd * PILLAR), 0.0, 1.0, none, up - 4.0, q.y + sd * PILLAR + 24.0)
		v.put("vx_mb_beam", q, 0.0, 1.0, none, up + BEAM_Z, q.y + PILLAR + 25.0)
	for x in CAMP:
		var p := at(x[1], x[2])
		if sc.visible_at(p, 110.0):
			var gz: float = sc.ground_lift(p)
			v.put(x[0], p, x[3], x[4], none, gz, p.y)
			if str(x[0]) == "vx_mb_kettle":
				v.add_light(p + Vector2(0, 14), gz + 10.0, 120.0, AMBER, 0.9 + 0.12 * sin(sc.t * 9.0))
			elif str(x[0]) == "vx_wd_tent" and state != "day":
				v.add_light(p + Vector2(0, 22), gz + 16.0, 80.0, AMBER, 0.6)
	for c in CARTS:
		var p := at(c[1], c[2])
		if sc.visible_at(p, 60.0):
			var gz: float = sc.ground_lift(p)
			v.put("vx_mb_" + str(c[0]), p, c[3], 1.0, none, gz, p.y + 6.0)
			v.put("vx_mb_block", p + Vector2(-22, 17), 0.0, 1.0, none, gz, p.y + 7.0)
	var o := at(94.0, 54.7)
	if sc.visible_at(o, 40.0):
		v.put("vx_mb_ore", o, 0.0, 1.0, none, sc.ground_lift(o), o.y - 6.0)
	for a in folk:
		if a.st == "in" or not sc.visible_at(a.p, 60.0):
			continue
		var arms := str(a.arms)
		if arms == "" and not a.moving and a.has("doing"):
			arms = Folk.doing(a.who, str(a.doing), sc.t)
		v.begin_group()
		Folk.draw(v, a.who, a.p, float(a.face), sc.ground_lift(a.p), a.p.y + (8.0 if a.legs == "sit" else 0.0), float(a.walk), bool(a.moving), arms, "" if a.moving else str(a.legs))
		v.end_group()
	if sc.visible_at(goat.p, 40.0):
		var fr := "_w%d" % posmod(int(float(goat.walk) / 6.0), 4) if goat.moving else ("_e" if fmod(float(goat.wait), 5.0) < 3.2 else "")
		v.put("vx_an_goat" + fr, goat.p, float(goat.face), 1.0, none, sc.ground_lift(goat.p), goat.p.y)

func shade():
	for a in folk:
		if a.st != "in":
			sc._shadow(a.p, 11.0, 0.6)
	sc._shadow(goat.p, 11.0, 0.6)
	for c in CARTS:
		for d in [-14.0, 14.0]:
			sc._shadow(at(c[1], c[2]) + Vector2(d, 4), 26.0, 0.8)
	for sd in [-1.0, 1.0]:
		sc._shadow(gate() + Vector2(0, sd * PILLAR + 8.0), 42.0, 0.9)
