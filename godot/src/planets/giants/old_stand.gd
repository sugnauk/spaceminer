extends "res://src/planets/giants/giant_hunt.gd"
## The Old Stand on Terra, where the Stiltwalker called The Wrong Tree lives
## (careers/haunts.gd "stilt"): the hunt as it is everywhere, in a wood that
## belongs to somebody.
##   before  what is left of a logging crew camps by the landing patch: Bettany
##           Crull, two loggers and their dog. They quit because the biggest tree
##           here keeps moving, and they talk about it. With no contract there is
##           no bait, but the three marks it left can still be read, and are as
##           much use to you. Wake it and they run and hide behind their crawler;
##           kill it and they come to look
##   after   (terms.after) it never comes back. The dead trees are being cut, a
##           log road with lamps goes right through the wood and out at the back,
##           a saw shed runs by day, and one of its legs lies beside the road
## The clearing is shut in: a wall of great dead trunks right across, and one dark
## gap under two that lean together (gate()), which is the only way to it. The
## camp and the ship are outside, in the yard (YARD rows more ground than other
## hunts have). Afterwards the gap is sawn open and the road goes through it.
## By night all but one of them sleep, in a storm they go inside. The models are
## old_stand.py, on top of what the other hunts in a wood have (giant_stilt.py).
## The people, their day and what they say are what den_home.gd has too, for the giants
## with a ground of their own: it changes the vars at the top and what says "(den_home.gd)".

const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Chores := preload("res://src/planets/job_chores.gd")
const RUN := 122.0
const YARD := 14                 # rows of ground outside the wall (surface_gen.gd "den")
const DEEP := 0.35               # ... as a share of the field, plus a little: see _spot()
const WAY := 33.0                # half the gap you can walk through
const TRUNK := 196.0             # from one length of the wall to the next
const HEAR := 170.0              # she speaks first when you come this near
const TALK := 36.0
const AMBER := Color(1.0, 0.72, 0.34)
## model, where on the field, how it is turned, how big, half the foot it stands on
const CAMP := [["vx_wd_tent", 0.300, 0.815, 0.0, 1.25, [32, 14]], ["vx_wd_tent", 0.352, 0.800, 0.0, 1.25, [32, 14]], ["vx_wd_fire", 0.335, 0.915, 0.0, 1.0, [9, 6]],
	["vx_wd_log", 0.336, 0.952, 0.05, 0.9, [24, 6]], ["vx_st_logs", 0.262, 0.835, 0.0, 1.0, [26, 9]], ["vx_dec_crates", 0.385, 0.835, 0.4, 1.0, [12, 8]]]
const CRAWLER := [0.232, 0.925, 0.0]
const WORKS := [["vx_wd_tent", 0.300, 0.815, 0.0, 1.25, [32, 14]], ["vx_wd_tent", 0.352, 0.800, 0.0, 1.25, [32, 14]], ["vx_wd_fire", 0.335, 0.915, 0.0, 1.0, [9, 6]],
	["vx_wd_log", 0.336, 0.952, 0.05, 0.9, [24, 6]], ["vx_st_line", 0.250, 0.835, 0.0, 1.0, [24, 4]], ["vx_st_logs", 0.565, 0.86, 0.0, 1.0, [26, 9]], ["vx_st_logs", 0.600, 0.90, 0.1, 1.0, [26, 9]],
	["vx_st_logs", 0.565, 0.93, -0.08, 1.0, [26, 9]], ["vx_gb_stilt_log", 0.375, 0.375, 0.35, 0.9, [80, 14]], ["vx_gb_stilt_log", 0.690, 0.40, -0.25, 0.8, [70, 14]], ["vx_dec_crates", 0.735, 0.875, 0.4, 1.0, [12, 8]]]
const SHED := [0.665, 0.80]
const LEG := [0.432, 0.622]      # one of its own, beside the road
const FELLED := [0, 1, 2, 3]     # the great trees that are only stumps now
const LAMP_GAP := 150.0
const ROAD_GAP := 44.0
const CRULL := {"name": "Bettany Crull", "job": "dockhand", "seed": 4177}
const SAY := {
	"crull": {
		"before": ["Crull. I ran three crews in this wood. Now I run two loggers and a dog.",
			"See the biggest one, out in the middle? It was over by the rocks on Monday.",
			"We quit because a tree keeps moving. You try writing that on the form.",
			"There are holes out there in two rows, each as deep as I am tall. And go and look at our other crawler. Then tell me it was the wind.",
			"If you mean to shoot it, shoot it. We'll be behind the crawler. If you'd rather come back with a bigger gun, nobody here will laugh."],
		"awake": ["Not over here! Lead it the other way!", "I knew it! I knew that was no tree!"],
		"dead": ["It's lying down. I've waited a year to see that tree lie down.", "Take whatever you want off it. We'll have the rest for a bridge."],
		"after": ["Mind the road, it's still settling.", "We take the dead ones and leave the rest standing. Nobody felt like cutting the whole wood, after that.",
			"That's one of its legs, by the road. The crew eat their dinner on it.", "Go on through. There's a road out the back now, all the way to the other side."],
		"night": ["They're all asleep. Funny, nobody could sleep here before.", "I still count the trees, last thing. Same number every night."]},
	"crew": {
		"before": ["I'm not scared of trees. I'm scared of that one.", "It opened an eye. I told the others, and they told me to go to bed.", "There's nothing wrong with the crawler. It's me that won't start."],
		"awake": ["Get down! Get down!", "Is it looking this way?"],
		"dead": ["Is it dead? Poke it. No, you poke it.", "Eight legs. I said eight. Who said six?"],
		"after": ["We're ahead of the order, for the first time since I signed on.", "Straight grain, this wood. It never got the chance to grow crooked.", "You're the one who did it? Sit down. There's soup."],
		"night": ["Can't sleep. It's too quiet now."]}}

var yard := YARD
var place := "The Old Stand"
var boss := CRULL                # who speaks for them; everybody else is a `hand`
var hand := "Logger"
var says := SAY                  # "crull": the one who speaks for them, "crew"
var s                            # the scene, as job_chores.gd calls it
var after_it := false
var folk: Array = []             # {who, p, face, walk, moving, goal, arms, doing, chore, at (home), i, say, st}
var chores: Chores
var props: Array = []            # rows as in CAMP, with the place in p
var road: Array = []
var lamps: Array = []
var asleep_n := 0
var hail := false                # she has spoken to you
var trunks: Array = []           # the wall round the clearing: [place, model, how big]
var load_of := "vx_cl_log"       # what they carry
var state := ""                  # work | night | storm | hide | look

func _init(scene, at: Node):
	s = scene
	after_it = bool(scene.contract.hunt.get("after", false))
	var marks: Array = []
	super(scene, at)
	if after_it:
		phase = "after"
	elif loose != null:                                # nobody sent you: no bait, but its marks are there
		marks = _marks()
		signs = marks
		if phase == "signs":
			phase = "bait"
	stores = "the loggers'"
	chores = Chores.new(self)
	_people()
	_change(_wants())
	for a in folk:                                     # they have been at it for a while
		if a.st != "in" and a.has("chore"):
			a.p = a.chore.at
	sc.objective.p = _next()

## Nothing grows where they camp and work: rectangles of the field, in tiles
## (surface.gd asks before the ground is made).
static func clear(terms: Dictionary) -> Array:
	var out := [Rect2i(23, 31 + YARD, 18, 9), Rect2i(-14, 39, 128, 5), Rect2i(44, 43, 12, 11)]
	if bool(terms.get("after", false)):
		out += [Rect2i(47, -4, 6, 52 + YARD), Rect2i(53, 30 + YARD, 28, 9), Rect2i(34, 23, 13, 4)]
	return out

func _make_beast():
	return Nothing.new(self) if after_it else super()

## A place in the clearing; from 0.77 down it is outside the wall.
func _spot(x: float, y: float) -> Vector2:
	return field.position + field.size * Vector2(x, y + (DEEP if y > 0.77 else 0.0))

## The gap in the wall: the middle of it.
func gate() -> Vector2:
	return Vector2(field.get_center().x, field.end.y + 34.0)

func hides(p: Vector2) -> bool:
	var d: float = gate().y - p.y
	return d > -6.0 and d < 170.0

## The signs again, which a giant nobody sent you to doesn't have.
func _marks() -> Array:
	return info.signs.map(func(x): return {"p": _spot(x.at[0], x.at[1]), "key": x.key, "label": x.label, "say": x.say, "t": 0.0, "model": x.model, "a": x.get("a", 0.0), "k": x.get("k", 1.0)})

func _lay():
	field.size.y -= yard * T                           # the clearing itself is as big as any
	super()
	_site()

## What stands there (den_home.gd).
func _site():
	camp = _spot(0.5, 0.94)
	_wall()
	if after_it:
		_clear_way()
	var rows: Array = WORKS if after_it else CAMP
	for r in rows:
		var p := _spot(r[1], r[2])
		var half := Vector2(r[5][0], r[5][1])
		props.append([r[0], p, float(r[3]), float(r[4])])
		sc.solids.append(Rect2(p - half, half * 2.0))
	var c := crawler()
	sc.solids.append(Rect2(c - Vector2(52, 20), Vector2(104, 36)))
	if after_it:
		sc.solids.append(Rect2(shed() - Vector2(100, 26), Vector2(200, 46)))
		sc.solids.append(Rect2(_spot(LEG[0], LEG[1]) - Vector2(12, 10), Vector2(24, 20)).grow_individual(150, 0, 0, 0))
	sc.map.lamps.append(_spot(0.335, 0.915))
	var keep: Array = props.map(func(x): return x[1]) + [c, shed(), shed() + Vector2(-90, 0), shed() + Vector2(90, 0), camp + Vector2(-380, 0)]
	_fell(func(q: Vector2) -> bool: return keep.any(func(k): return (k as Vector2).distance_to(q) < 105.0))

## Great trunks across the whole country, and the gap.
func _wall():
	var mid := gate()
	var wide: float = float(sc.map.w) * T
	for sd in [-1.0, 1.0]:
		var x := 190.0
		var i := 0
		while absf(x) < wide:
			var p := mid + Vector2(sd * x, -8.0 + 7.0 * sin(i * 2.3 + sd))
			if p.x > -TRUNK and p.x < wide + TRUNK:
				trunks.append([p, (i * 2 + (1 if sd > 0.0 else 0)) % 3, 1.0 + 0.06 * sin(i * 1.7 + sd)])
			x += TRUNK
			i += 1
		var far: float = mid.x + 40.0 if sd < 0.0 else wide - mid.x + 40.0
		sc.solids.append(Rect2(mid.x + WAY if sd > 0.0 else mid.x - far, mid.y - 24.0, far - (WAY if sd < 0.0 else 0.0), 40.0))
	if not after_it:
		var q := barrier()
		sc.solids.append(Rect2(q - Vector2(32, 5), Vector2(64, 9)))
	_fell(func(q: Vector2) -> bool: return absf(q.y - mid.y) < 74.0)

## What the loggers put up beside the way in. It stops nobody.
func barrier() -> Vector2:
	return gate() + Vector2(-98, 58)

## No living tree where they work.
func _fell(gone: Callable):
	for x in trees.duplicate():
		if gone.call(x.p):
			trees.erase(x)
			sc.solids.erase(x.box)

func crawler() -> Vector2:
	return _spot(0.775, 0.90) if after_it else _spot(CRAWLER[0], CRAWLER[1])

func shed() -> Vector2:
	return _spot(SHED[0], SHED[1])

## The road from the landing patch right through the wood, and out at the back.
func _clear_way():
	var x := _spot(0.5, 0.0).x
	for i in FELLED:
		slabs[i].state = 2
		sc.solids.erase(slabs[i].box)
	for q in wall.duplicate():
		if absf(q[0].x - x) < 135.0:                      # (at the back: the road goes out there too)
			wall.erase(q)
			sc.solids.erase(Rect2(q[0] - Vector2(26, 20), Vector2(52, 34)))
	var y := field.position.y - 70.0
	var i := 0
	while y < field.end.y + YARD * T + 120.0:
		road.append([Vector2(x + 5.0 * sin(i * 0.9), y), i % 2])
		y += ROAD_GAP
		i += 1
	y = field.position.y + 10.0
	i = 0
	while y < field.end.y + YARD * T + 60.0:
		var p := Vector2(x + (52.0 if i % 2 else -52.0), y)
		if absf(y - gate().y) > 56.0:                   # not in the gap
			lamps.append(p)
			sc.map.lamps.append(p)
			sc.solids.append(Rect2(p - Vector2(4, 3), Vector2(8, 6)))
		y += LAMP_GAP
		i += 1
	var a := _spot(0.375, 0.375)
	var b := _spot(0.60, 0.93)
	_fell(func(q: Vector2) -> bool: return absf(q.x - x) < 110.0 or Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < 60.0 or q.distance_to(_spot(LEG[0], LEG[1])) < 190.0)

# -------------------------------------------------------------- the loggers

func _logger(who: Dictionary, home: Vector2, say: String) -> Dictionary:
	var a := {"who": who, "p": home, "home": home, "face": PI * 0.5, "walk": 0.0, "moving": false, "goal": Vector2.INF, "arms": "", "say": say, "n": folk.size(), "i": folk.size(), "st": ""}
	folk.append(a)
	return a

func _people():
	_logger(Folk.make(CRULL.job, CRULL.seed), _spot(0.372, 0.905), "crull")
	for i in range(5 if after_it else 2):
		_logger(Folk.make(["dockhand", "overalls", "flannel", "dockhand", "flannel"][i], 4300 + i * 17), _spot(0.30 + 0.05 * (i % 2), 0.845), "crew")
	chores.dog_at(_spot(0.392, 0.925))

## Where one of them hides, sleeps, and sits up or looks out of the tent (den_home.gd).
func _refuge(i: int) -> Vector2:
	return crawler() + (Vector2(-46 + i * 24, 26 + 5 * (i % 2)) if not after_it else Vector2(-60 + i * 22, 30))

func _bunk(i: int) -> Vector2:
	return _spot(0.300 if i % 2 else 0.352, 0.848)

func _post(at_night: bool) -> Vector2:
	return _spot(0.358, 0.935) if at_night else _spot(0.326, 0.855)

func _bark() -> Vector2:
	return _spot(0.40, 0.80)

## What everybody is at now.
func _wants() -> String:
	if awake():
		return "hide"
	if phase == "dead":
		return "look"
	if float(sc.wx.get("strength", 0.0)) > 0.45:
		return "storm"
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "work"

func _change(x: String):
	if x == state:
		return
	state = x
	for a in folk:
		chores.drop(a)
		a.legs = ""
		var i := int(a.i)
		if i > 0 and a.st == "in" and x != "work":
			if x in ["night", "storm"]:
				continue                               # already inside
		a.st = ""
		match x:
			"hide":
				a.st = "hide"
				a.to = _refuge(i)
			"look":
				a.st = "look"
				a.to = Vector2.INF
			"night", "storm":
				if i > 0:
					a.st = "bed"
					a.to = _bunk(i)
				else:
					chores.give(a, "watch", _post(x == "night"), _spot(0.45, 0.3))
			_:
				_job(a, i)
	if x == "hide":
		chores.dog_warn(_bark(), beast.p)
	else:
		chores.dog_home()

func _job(a: Dictionary, i: int):
	if not after_it:
		match i:
			0: chores.give(a, "watch", _spot(0.372, 0.885), _spot(0.52, 0.34))
			1: chores.give(a, "chop", crawler() + Vector2(70, 24), crawler() + Vector2(30, 0))
			_: chores.give(a, "sit", _spot(0.330, 0.948), _spot(0.336, 0.90))
		return
	match i:
		0: chores.give(a, "watch", _spot(0.536, 0.80), shed())
		1: chores.give(a, "chop", _spot(0.362, 0.425), _spot(0.375, 0.375))
		2: chores.give(a, "haul", _spot(0.395, 0.45), _spot(0.6, 0.9), _spot(0.555, 0.895))
		3: chores.give(a, "chop", _spot(0.700, 0.44), _spot(0.690, 0.40))
		4: chores.give(a, "saw", shed() + Vector2(-34, 34), shed() + Vector2(0, 0))
		_: chores.give(a, "sit", _spot(0.330, 0.948), _spot(0.336, 0.90))

## (job_chores.gd asks for these two)
func walk(a: Dictionary, to: Vector2, pace: float, dt: float, _quiet := false) -> bool:
	var mid := gate()                                  # through the gap, if the wall lies between
	var north: bool = a.p.y < mid.y
	var goes: bool = to.y < mid.y
	var under: bool = absf(a.p.y - mid.y) < 30.0 and absf(a.p.x - mid.x) < 30.0
	if north != goes or under:
		var first: bool = not under and absf(a.p.x - mid.x) > 14.0
		_pace(a, mid + Vector2(0, -36.0 if (north if first else goes) else 36.0), pace, dt)
		return false
	return _pace(a, to, pace, dt)

func _pace(a: Dictionary, to: Vector2, pace: float, dt: float) -> bool:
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

func _folk(dt: float):
	var me: Vector2 = sc.player.p
	for a in folk:
		a.moving = false
		match str(a.st):
			"in":
				continue
			"bed":
				if walk(a, a.to, 58.0, dt):
					a.st = "in"
			"hide":
				a.arms = ""
				if walk(a, a.to, RUN, dt):
					a.legs = "kneel"
					face_to(a, beast.p, dt)
			"look":
				a.legs = ""
				if a.to == Vector2.INF:
					var mid: Vector2 = beast.marker()
					a.to = mid + (camp + Vector2(-260, 0) - mid).normalized().rotated(-0.36 + 0.2 * int(a.i)) * (190.0 + 22.0 * (int(a.i) % 2))
					a.to = inside(a.to, 40.0)
				if walk(a, a.to, 72.0, dt):
					a.doing = "watch"
					face_to(a, beast.p, dt)
			_:
				if me.distance_to(a.p) < 60.0 and str(a.chore.k) in ["watch", "talk"]:
					face_to(a, me, dt)
					a.doing = "talk"
				elif str(a.chore.k) in ["chop", "saw", "sit"]:
					_own(a, dt)
				else:
					chores.step(a, dt)

## Work that only loggers do.
func _own(a: Dictionary, dt: float):
	var c: Dictionary = a.chore
	c.t = float(c.t) + dt
	if (a.p as Vector2).distance_to(c.at) > 8.0:
		a.arms = ""
		a.legs = ""
		walk(a, c.at, 58.0, dt)
		return
	face_to(a, c.look, dt)
	match str(c.k):
		"sit":
			a.legs = "sit"
			a.doing = "eat"
		"saw":
			a.arms = "reach%d" % (int(float(c.t) * 1.2) % 2)
			if rng.randf() < dt * 7.0:
				sc.acts.chips((c.look as Vector2) + Vector2(6, 14), Vector2(rng.randf_range(-0.4, 1.0), 0.5), 1, 26.0, "vx_act_chip", 0.6)
		_:
			var on := fmod(float(c.t), 8.0) < 5.6
			var hit := int(float(c.t) * 1.8)
			a.arms = "hammer%d" % (hit % 2) if on else ""
			if on and hit % 2 == 1 and hit != int(c.get("hit", -1)):
				c.hit = hit
				sc.acts.chips((a.p as Vector2).lerp(c.look, 0.5), ((a.p as Vector2) - (c.look as Vector2)).normalized(), 3, 14.0, "vx_act_chip", 0.7)
				sound("hill_tree", sc.feel.far_db(a.p, -20.0))

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	_change(_wants())
	_folk(dt)
	if not chores.dog.is_empty():
		chores.dog_step(dt)
	if not hail and sc.pfly == null and state in ["work", "night"] and sc.player.p.distance_to(folk[0].p) < HEAR:
		hail = true
		_speak(folk[0])

func rouse():
	super()
	_cry()

func to(p: String):
	super(p)
	if p == "wake":
		_cry()

func _cry():
	if folk.size() > 0 and not after_it:
		folk[0].n = 0
		_speak(folk[0], "awake", true)

func killed():
	super()
	folk[0].n = 0
	_speak(folk[0], "dead")

func _speak(a: Dictionary, when := "", now := false):
	if when == "":
		when = "awake" if awake() else "dead" if phase == "dead" else "night" if after_it and state == "night" else "after" if after_it else "before"
	var l: Array = says[a.say][when]
	var who: String = boss.name if str(a.say) == "crull" else hand
	g.comms.say(who, place, str(l[int(a.n) % l.size()]), Color("#d9b48a"), false, now, "",
		Portrait.make({"name": who, "out": str(a.who.job), "seed": int(a.who.seed), "cloth": int(a.who.cloth)}))
	a.n = int(a.n) + 1

# --------------------------------------------------------------- your hands

func near() -> bool:
	if work.is_empty() and loose != null and phase == "bait":
		for x in signs:
			if not read(x.key) and sc.player.p.distance_to(x.p) < NEAR:
				sc.near = {"kind": "giant", "ref": x, "at": x.p, "need": READ_T}
				sc.prompt = "%s %s" % [g.controls.prompt("interact"), x.label]
				return true
	return super()

func near_last() -> bool:
	for a in folk:
		if a.st != "in" and sc.player.p.distance_to(a.p) < TALK:
			sc.near = {"kind": "giant", "logger": a, "at": a.p}
			sc.prompt = "%s Talk to %s" % [g.controls.prompt("interact"), boss.name if str(a.say) == "crull" else "the " + hand.to_lower()]
			return true
	return super()

func use(n: Dictionary):
	if n.has("logger"):
		_speak(n.logger, "", true)
	else:
		super(n)

func text() -> String:
	return "" if after_it else super()

func _wide() -> float:
	return 0.4 if after_it else super()

# ----------------------------------------------------------------- drawing

func draw(v):
	super(v)
	_draw_site(v)
	_draw_folk(v)

func _draw_site(v):
	var none := Color(0, 0, 0, 1)
	var dark := state == "night"
	for r in road:
		if sc.visible_at(r[0], 60.0):
			v.put("vx_os_road_%d" % int(r[1]), r[0], PI * 0.5, 1.0, none, sc.ground_lift(r[0]) - 0.6, r[0].y - 90.0)
	_draw_wall(v, none)
	for p in lamps:
		if sc.visible_at(p, 90.0):
			var gz: float = sc.ground_lift(p)
			v.put("vx_os_lamp", p, 0.0 if p.x < camp.x else PI, 1.0, none, gz, p.y)
			v.add_light(p + Vector2(8 if p.x < camp.x else -8, 8), gz + 40.0, 130.0, AMBER, 1.1 if dark else 0.45)
	for x in props:
		if not sc.visible_at(x[1], 150.0):
			continue
		var gz: float = sc.ground_lift(x[1])
		v.put(x[0], x[1], x[2], x[3], none, gz, x[1].y)
		if str(x[0]) == "vx_wd_fire":
			v.add_light(x[1] + Vector2(0, 8), gz + 14.0, 150.0, AMBER, 0.95 + 0.12 * sin(sc.t * 9.0))
		elif str(x[0]) == "vx_wd_tent" and dark:
			v.add_light(x[1] + Vector2(0, 22), gz + 16.0, 80.0, AMBER, 0.6)
	var c := crawler()
	if sc.visible_at(c, 120.0):
		v.put("vx_os_crawler", c, 0.0, 1.0, none, sc.ground_lift(c), c.y)
	if after_it:
		_draw_works(v, none)

func _draw_folk(v):
	for a in folk:
		if a.st == "in" or not sc.visible_at(a.p, 60.0):
			continue
		var arms := str(a.arms)
		if arms == "" and not a.moving and a.has("doing"):
			arms = Folk.doing(a.who, str(a.doing), sc.t)
		var z: float = sc.ground_lift(a.p)
		v.begin_group()
		Folk.draw(v, a.who, a.p, float(a.face), z, a.p.y + (8.0 if str(a.get("legs", "")) == "sit" else 0.0), float(a.walk), bool(a.moving), arms, "" if a.moving else str(a.get("legs", "")))
		if arms == "carry":
			v.put(load_of, a.p + Vector2.from_angle(a.face) * 8.0, float(a.face), 1.0, Color(0, 0, 0, 1), z + 15.0, a.p.y + 0.5)
		v.end_group()
	chores.dog_draw(v)

func _draw_wall(v, none: Color):
	for x in trunks:
		if sc.visible_at(x[0], 190.0):
			v.put("vx_os_wall_%d" % int(x[1]), x[0], 0.0, x[2], none, sc.ground_lift(x[0]) - 2.0, x[0].y + 10.0)
	var q := gate()
	if not sc.visible_at(q, 260.0):
		return
	var gz: float = sc.ground_lift(q)
	v.put("vx_os_gate_x" if after_it else "vx_os_gate", q, 0.0, 1.0, none, gz - 1.0, q.y + 12.0)
	if after_it:
		return
	v.add_light(q + Vector2(0, 26), gz + 60.0, 95.0, Color(1.0, 0.62, 0.2), 0.42 + 0.1 * sin(sc.t * 0.9))
	var b := barrier()
	v.put("vx_os_keepout", b, 0.04, 1.0, none, sc.ground_lift(b), b.y)
	v.add_light(b + Vector2(33, 10), sc.ground_lift(b) + 40.0, 90.0, AMBER, 0.5 if state != "night" else 1.0)

func _draw_works(v, none: Color):
	var q := shed()
	if sc.visible_at(q, 200.0):
		var gz: float = sc.ground_lift(q)
		var on := state == "work"
		v.put("vx_os_saw_%d" % (int(sc.t * 9.0) % 3 if on else 0), q, 0.0, 1.5, none, gz, q.y + 14.0)
		v.add_light(q + Vector2(0, 40), gz + 40.0, 210.0, AMBER, 0.8 if on else 0.35)
	var leg := _spot(LEG[0], LEG[1])
	if sc.visible_at(leg, 260.0):
		var gz: float = sc.ground_lift(leg)
		v.put("vx_gb_stilt_spear_0", leg, 0.0, 1.0, none, gz, leg.y)
		v.put("vx_gb_stilt_shank_0", leg - Vector2(148, 0), 0.0, 1.0, none, gz, leg.y - 1.0)

func shade():
	super()
	for a in folk:
		if a.st != "in":
			sc._shadow(a.p, 11.0, 0.6)
	_shade_site()

func _shade_site():
	for x in trunks:
		for i in range(3):
			sc._shadow(x[0] + Vector2(-66 + i * 66, 16), 50.0, 0.8)
	sc._shadow(crawler() + Vector2(-26, 4), 46.0, 0.7)
	sc._shadow(crawler() + Vector2(26, 4), 46.0, 0.7)

## Nothing lives here any more: what giant_hunt.gd asks of a beast.
class Nothing extends RefCounted:
	var h
	var p := Vector2.ZERO
	var st := "dead"
	var hp := 0.0
	var top := 1.0
	var yaw := 0.0
	var changed := false
	var brain = null

	func _init(hunt):
		h = hunt
		p = h.lair

	func step(_dt: float, _off: bool):
		pass

	func draw(_v):
		pass

	func shade():
		pass

	func shot(_b: Dictionary, _q: Vector2):
		pass

	func marks() -> Array:
		return []

	func frac() -> float:
		return 1.0

	func high() -> float:
		return 0.0

	func ate() -> bool:
		return false

	func marker() -> Vector2:
		return p

	func look_at() -> Vector2:
		return p

	func loot_at() -> Dictionary:
		return {}

	func broken_parts() -> Array:
		return []

	func text() -> String:
		return ""
