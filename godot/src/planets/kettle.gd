extends RefCounted
## The cliff top beside the Kettle on Steadfast (scene.kettle on surface.gd; the
## ground is canyon_gen.gd's, the drop is canyon.gd's). The road to Farside Mine
## runs along the edge, and Theron Doukas (onfoot/duels/doukas.gd) has closed it.
## The miners wait outside his ring with their loaded carts:
##
##   by day   the shift boss watches him, one mends a cart, one shovels up what
##            fell off another, two talk, one sits by the stove; a goat helps
##            itself
##   at night all but one sleep in the tents, in a storm they go inside
##   a fight  they get behind their carts and look over them
##   after    the road is open: his two woolbacks pull their carts along it
##
## The lookout's floor is drawn on a layer of its own under everybody's shadow
## (`deck`), what stands on it with everything else (`look`). Models:
## art/voxel/pipeline/kettle.py (carts, stove, board) and lookout.py.

const Gen := preload("res://src/planets/surface_gen.gd")
const Ground := preload("res://src/planets/canyon_gen.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Chores := preload("res://src/planets/job_chores.gd")
const T := 24.0
const AMBER := Color(1.0, 0.72, 0.34)
const HEAR := 170.0
const TALK := 36.0
const STOVE := Vector2(106.0, 48.4)
const WATCH := Vector2(97.4, 49.0)
const TENTS := [Vector2(104.5, 44.4), Vector2(109.0, 43.8)]
## model, where (tiles), how it is turned, how big, half the foot it stands on
const CAMP := [["vx_wd_tent", 104.5, 44.4, 0.0, 1.25, [32, 14]], ["vx_wd_tent", 109.0, 43.8, 0.0, 1.25, [32, 14]], ["vx_mb_kettle", 106.0, 48.2, 0.0, 1.0, [10, 8]],
	["vx_wd_log", 103.9, 48.6, 1.35, 0.8, [7, 20]], ["vx_mb_board", 101.0, 46.4, 0.0, 1.0, [22, 4]], ["vx_st_line", 113.4, 45.2, 0.0, 1.0, [24, 4]],
	["vx_dec_crates", 112.0, 48.2, 0.4, 1.0, [12, 8]], ["vx_int_clut_barrels", 101.6, 44.2, 0.0, 1.0, [11, 7]]]
## The carts in their row: model, where, turned
const CARTS := [["cart_full", 98.6, 55.6, PI], ["cart_full", 102.4, 55.3, PI - 0.05], ["cart_full", 106.2, 55.7, PI + 0.04], ["cart_1", 114.2, 54.6, PI + 0.10], ["cart", 116.0, 50.4, PI - 0.55]]
## The lookout, from its middle: the beacon and its foot, the length of column that fell, the pillars of the gate (tiles)
const BEACON := Vector2(56, -222)
const FOOT := Rect2(0, -300, 112, 132)
const DRUM := Vector2(-72, -150)
const GATE := {"vx_kt_gate_n": Vector2(68.4, 46.5), "vx_kt_gate_s": Vector2(68.4, 50.5)}
const FIRES := [-1.05, 0.0, 0.95, 1.95, -2.62]          # where round the edge, from the south towards the east
const BANNERS := [-2.32, -1.98, -1.62]
const TEAM := {"from": 107.0, "to": 72.0, "y": 51.6, "pace": 42.0}       # their round along the road, once it is open
const BOSS := {"name": "Hob Marrin", "job": "dockhand", "seed": 6120}
const SAY := {
	"boss": {
		"day": ["Marrin. I run the day shift at Farside, when there is one.", "That's General Doukas. He'll tell you himself. He tells everybody.", "Six carts of good blue ore, and the only road to the crusher goes past him.",
			"We asked him nicely. He put a spear through the kettle.", "If you go in there, get the wheels off that thing. On foot he's only a man. A big one."],
		"night": ["I take the night watch. He doesn't sleep much either."],
		"after": ["Road's open. I still walk along it quietly.", "We kept his two animals. They like the work, and nobody shouts at them.", "Farside owes you. So does my wife's kettle."]},
	"crew": {
		"day": ["Count the marks on the board. Every one's a day nobody got paid.", "The goat's the only one of us getting fat.", "He polishes that shield every morning. For who?",
			"Drop a stone off the side and count. I got to nine and gave up.", "The spear comes back to him. I've seen it. Don't stand in between."],
		"night": ["Can't sleep. It's the wheels, going round and round."],
		"after": ["First full shift in a fortnight.", "Go and look out from his platform. You can see the river.", "They answer to Left and Right. We don't know their names."]}}

var sc
var s                            # the scene, as job_chores.gd calls it
var g
var rng := RandomNumberGenerator.new()
var deck                         # the layer the lookout is drawn on
var up := 0.0                    # how high it lies
var look: Array = []             # what stands on it: {m, p, a, kind}
var after := false               # he is dead, and the road is open
var team := {}                   # his woolbacks and the cart they pull: {x, way, walk, wait}
var folk: Array = []             # {who, p, home, face, walk, moving, goal, arms, doing, legs, chore, i, n, say, st}
var chores: Chores
var goat := {}
var state := ""                  # day | night | storm | fight | after
var hail := false

func _init(scene, low: Node2D):
	sc = scene
	s = scene
	g = sc.g
	rng.seed = int(sc.site.seed)
	after = g.haunts.beaten("doukas")
	up = Gen.lift_at(sc.map, sc.map.platform.c)
	deck = Voxel.new(null)
	deck.show_behind_parent = false
	deck.sprites = sc.vox.sprites
	deck.draw_fn = _draw_deck
	low.add_child(deck)
	_stand()
	if after:
		team = {"x": float(TEAM.from), "way": -1.0, "walk": 0.0, "wait": 6.0}
	chores = Chores.new(self)
	_people()
	_change(_wants())
	for a in folk:                                     # they have been at it for a while
		if a.st != "in" and a.has("chore"):
			a.p = a.chore.at

static func at(x: float, y: float) -> Vector2:
	return Vector2(x, y) * T

## What you walk into.
func _stand():
	for x in CAMP:
		var half := Vector2(x[5][0], x[5][1])
		sc.solids.append(Rect2(at(x[1], x[2]) - half, half * 2.0))
	for c in CARTS:
		sc.covers.append(Rect2(at(c[1], c[2]) - Vector2(28, 13), Vector2(56, 26)))
	sc.map.lamps.append(STOVE * T + Vector2(0, 14))
	_lookout()

func _thing(kind: String, model: String, p: Vector2, foot := Vector2.ZERO, a := 0.0):
	look.append({"m": model, "p": p, "a": a, "kind": kind})
	if foot != Vector2.ZERO:
		sc.solids.append(Rect2(p - foot * 0.5, foot))

func _lookout():
	var c: Vector2 = sc.map.platform.c
	var r: float = sc.map.platform.r
	var way := func(t: float) -> Vector2: return Vector2(sin(t), cos(t))        # 0 is south, a quarter on is east
	for i in range(44):
		var w: Vector2 = way.call(i * TAU / 44.0)
		var p: Vector2 = w * (r - 13.0)
		if w.x > 0.96 or FOOT.grow(6.0).has_point(p) or i % 9 == 4:                  # the walkway, the beacon, a gap
			continue
		var fell := rng.randf() < 0.4
		_thing("wall", ("vx_kt_low_%d" % int(fell)) if w.y > 0.2 else "vx_kt_par_%d" % (int(fell) * 2 + rng.randi() % 2), c + p, Vector2(24, 24), w.angle())
	for t in FIRES:
		_thing("fire", "vx_kt_basket", c + way.call(t) * (r - 34.0), Vector2(12, 12))
	for t in BANNERS:
		_thing("banner", "vx_kt_banner", c + way.call(t) * (r - 30.0), Vector2(8, 8))
	_thing("drum", "vx_kt_drum", c + DRUM, Vector2(26, 26), 0.95)
	_thing("beacon", "vx_kt_beacon", c + BEACON)
	sc.solids.append(Rect2(c + FOOT.position, FOOT.size))
	for k in GATE:
		_thing("gate", k, GATE[k] * T, Vector2(30, 34))

# --------------------------------------------------------------- the miners

func _miner(who: Dictionary, home: Vector2, say: String):
	folk.append({"who": who, "p": home, "home": home, "face": PI, "walk": 0.0, "moving": false, "goal": Vector2.INF, "arms": "", "legs": "", "say": say, "n": folk.size(), "i": folk.size(), "st": ""})

func _people():
	_miner(Folk.make(BOSS.job, BOSS.seed), WATCH * T, "boss")
	for i in range(5):
		_miner(Folk.make(["overalls", "dockhand", "flannel", "dockhand", "overalls"][i], 6200 + i * 23), TENTS[i % 2] * T + Vector2(0, 30), "crew")
	goat = {"p": at(113.4, 51.4), "home": at(113.4, 51.4), "face": 2.6, "walk": 0.0, "moving": false, "to": Vector2.INF, "wait": 4.0}

func _wants() -> String:
	if sc.duel.shut_in():
		return "fight"
	if float(sc.wx.get("strength", 0.0)) > 0.45:
		return "storm"
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "after" if after else "day"

func _change(x: String):
	if x == state:
		return
	state = x
	var ring := at(Ground.ARENA.end.x, 51.0)
	for a in folk:
		chores.drop(a)
		a.legs = ""
		var i := int(a.i)
		if x in ["night", "storm"]:
			if i == 0:
				a.st = ""
				chores.give(a, "watch", WATCH * T if x == "night" else at(107.0, 46.2), ring)
			elif a.st != "in":
				a.st = "bed"
				a.to = TENTS[i % 2] * T + Vector2(0, 26)
			continue
		if x == "fight":                                 # over the carts, heads down
			if a.st != "in":
				a.st = ""
				chores.give(a, "watch", at(97.8 + i * 1.7, 57.2), at(88.0, 50.0))
			continue
		a.st = ""
		match i:
			0: chores.give(a, "watch", WATCH * T, ring if x == "day" else at(80.0, 51.0))
			1: chores.give(a, "fix", at(115.4, 51.8), at(116.0, 50.4))
			2: chores.give(a, "dig", at(116.6, 55.6), at(115.9, 55.0))
			3: chores.give(a, "talk", at(100.6, 49.4), at(102.0, 49.7))
			4: chores.give(a, "talk", at(102.0, 49.7), at(100.6, 49.4))
			_: chores.give(a, "sit", at(104.3, 48.6), at(106.0, 48.3))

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
	deck.queue_redraw()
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
	_team(dt)
	if not hail and sc.pfly == null and not state in ["storm", "fight"] and me.distance_to(folk[0].p) < HEAR:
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

## Along the road with a load, and back for the next.
func _team(dt: float):
	if team.is_empty() or state != "after":
		return
	team.wait = float(team.wait) - dt
	if float(team.wait) > 0.0 or sc.player.p.distance_to(at(float(team.x) + 3.0 * float(team.way), TEAM.y)) < 46.0:
		return
	var l: float = float(TEAM.pace) * dt
	team.walk = float(team.walk) + l
	team.x = float(team.x) + float(team.way) * l / T
	if float(team.x) < float(TEAM.to) and team.way < 0.0 or float(team.x) > float(TEAM.from) and team.way > 0.0:
		team.way = -float(team.way)
		team.wait = 9.0

func _speak(a: Dictionary, now := false):
	var l: Array = SAY[a.say]["night" if state == "night" else "after" if after else "day"]
	var boss: bool = str(a.say) == "boss"
	g.comms.say(BOSS.name if boss else "Miner", "Farside Mine", str(l[int(a.n) % l.size()]), Color("#d9b48a"), false, now, "",
		Portrait.make({"name": BOSS.name if boss else "Miner", "out": str(a.who.job), "seed": int(a.who.seed), "cloth": int(a.who.cloth)}))
	a.n = int(a.n) + 1

func near() -> bool:
	for a in folk:
		if a.st != "in" and sc.player.p.distance_to(a.p) < TALK:
			sc.near = {"kind": "kettle", "who": a, "at": a.p}
			sc.prompt = "%s Talk to %s" % [g.controls.prompt("interact"), BOSS.name if str(a.say) == "boss" else "the miner"]
			return true
	return false

func use(n: Dictionary):
	_speak(n.who, true)

# ----------------------------------------------------------------- drawing

const DEEP := 7.5                 # how thick its floor is
const LIT := ["sun_dir", "sun_col", "sun_power", "amb_col", "fill_col", "rim_col", "rock_tint", "bands", "grain", "palette"]

func _draw_deck(v):
	v.view_tan = sc.vox.view_tan
	for k in LIT:
		v.material.set_shader_parameter(k, sc.vox.material.get_shader_parameter(k))
	var none := Color(0, 0, 0, 1)
	var c: Vector2 = sc.map.platform.c
	if not _lookout_seen():
		return
	v.put("vx_kt_walk", at((Ground.ARENA.position.x - 4) + 0.5, float(Ground.OUT[1]) + 0.5), 0.0, 1.0, none, up - DEEP, 0.0)
	v.put("vx_kt_floor", c, 0.0, 1.0, none, up - DEEP, 1.0)

func _lookout_seen() -> bool:
	return sc.view_rect.grow(float(sc.map.platform.r) + 80.0).has_point(sc.map.platform.c - Vector2(0, up * sc.vox.view_tan))

func _draw_lookout(v):
	var none := Color(0, 0, 0, 1)
	for x in look:
		var p: Vector2 = x.p
		var beat := int(sc.t * 8.0 + p.x)
		match str(x.kind):
			"banner":
				v.put("vx_kt_banner_%d" % posmod(int(sc.t * 5.0 + p.x), 4), p, 0.0, 1.0, none, up, p.y)
			"fire":
				v.put(x.m, p, 0.0, 1.0, none, up, p.y)
				v.put("vx_kt_flame_%d" % posmod(beat, 4), p, 0.0, 1.0, none, up + 17.0, p.y + 0.5)
				v.add_light(p, up + 26.0, 130.0, AMBER, 0.85 + 0.12 * sin(sc.t * 9.0 + p.x))
			"beacon":
				v.put(x.m, p, 0.0, 1.0, none, up, p.y)
				v.put("vx_kt_blaze_%d" % posmod(beat, 4), p - Vector2(0, 10.5), 0.0, 1.0, none, up + 130.0, p.y + 0.5)
				v.add_light(p, up + 150.0, 260.0, AMBER, 1.0 + 0.10 * sin(sc.t * 7.0))
			_:
				v.put(x.m, p, x.a, 1.0, none, up, p.y)

func draw(v):
	var none := Color(0, 0, 0, 1)
	if _lookout_seen():
		_draw_lookout(v)
	for x in CAMP:
		var p := at(x[1], x[2])
		if sc.visible_at(p, 110.0):
			var gz: float = sc.ground_lift(p)
			v.put(x[0], p, x[3], x[4], none, gz, p.y)
			if str(x[0]) == "vx_mb_kettle":
				v.add_light(p + Vector2(0, 14), gz + 10.0, 120.0, AMBER, 0.9 + 0.12 * sin(sc.t * 9.0))
			elif str(x[0]) == "vx_wd_tent" and state == "night":
				v.add_light(p + Vector2(0, 22), gz + 16.0, 80.0, AMBER, 0.6)
	for c in CARTS:
		var p := at(c[1], c[2])
		if sc.visible_at(p, 60.0):
			var gz: float = sc.ground_lift(p)
			v.put("vx_mb_" + str(c[0]), p, c[3], 1.0, none, gz, p.y + 6.0)
			v.put("vx_mb_block", p + Vector2(-22, 17), 0.0, 1.0, none, gz, p.y + 7.0)
	if not team.is_empty():
		_draw_team(v)
	var o := at(115.9, 55.0)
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

func _draw_team(v):
	var none := Color(0, 0, 0, 1)
	var w := float(team.way)
	var a := 0.0 if w > 0.0 else PI
	var p := at(float(team.x), TEAM.y)
	if not sc.visible_at(p, 160.0):
		return
	var gz: float = sc.ground_lift(p)
	var on: bool = float(team.wait) <= 0.0 and state == "after"
	v.put("vx_mb_cart_full" if w < 0.0 else "vx_mb_cart", p - Vector2(w * 46.0, 0), a, 1.0, none, gz, p.y + 6.0)
	for i in range(2):
		var q := p + Vector2(w * 26.0, -15.0 + 30.0 * i)
		v.put("vx_dk_ram_%d" % posmod(int(float(team.walk) / 11.0) + i * 2, 4) if on else "vx_dk_ram", q, a, 1.0, none, gz, q.y)

func shade():
	for x in look if _lookout_seen() else []:
		if x.kind == "gate":
			sc._shadow(x.p, 30.0, 0.7)
		elif x.kind != "beacon":
			sc._shadow(x.p, 9.0 if x.kind in ["fire", "banner"] else 20.0, 0.6)
	for a in folk:
		if a.st != "in":
			sc._shadow(a.p, 11.0, 0.6)
	sc._shadow(goat.p, 11.0, 0.6)
	for c in CARTS:
		for d in [-14.0, 14.0]:
			sc._shadow(at(c[1], c[2]) + Vector2(d, 4), 26.0, 0.8)
	if not team.is_empty():
		var p := at(float(team.x), TEAM.y)
		sc._shadow(p - Vector2(float(team.way) * 46.0, -4), 34.0, 0.8)
		for i in range(2):
			sc._shadow(p + Vector2(float(team.way) * 26.0, -15.0 + 30.0 * i), 24.0, 0.8)
