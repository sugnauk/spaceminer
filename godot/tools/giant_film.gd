extends SceneTree
## Dev tool: a giant beast doing one thing, moment by moment, in its real
## place. Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/giant_film.gd -- out.png <what> [frames, e.g. 10,40,60 or 0-300/2] [cols] [full] [tier 3-5] [px wide] [clean]
## what: signs, bait, camp, map (from far off), wake, breach, leap, spit, gulp
## (a grenade down its throat), pit, tail, coil, run, last, strike, inhale,
## swallow, death, dead, snaps, breach_late, arch, plough, slam, slam_late,
## sweep, sweep_back, strike_late, tail_late, gasp, roar. For the Hillback put hill: in front: hill:signs, bait,
## crag, camp, map, sleep, wake, walk, charge, charge_late, crash, wall, stamp,
## stamp_late, tread, hook, hook_back, whip, rake, stones, drop, sap, burst, wind,
## stuck, pant, kneel, ride, shake, lean, split, spit, tip, over, run, last, roar, gulp, death, dead. For the Ice kraken
## put kraken: in front: kraken:signs, sign1, sign2, bait, camp, map, lurk, wake,
## slam, floe, burst, slam_late, cross, sweep, sweep_back, throw, pound, spent,
## cut, surface, ram, ram_late, crash, leap, cage, spit, frost, snap, snap_late,
## slump, gulp, fall, run, last, and at bay: bay_slaps, bay_crush, bay_snap,
## bay_snap_late, bay_frost, bay_spit, pant, again, death, dead. For the Storm ray put ray: in
## front: ray:signs, sign1, sign2, bait, camp, map, lurk, wake, pass, clap,
## clap_late, lash, bolts, skim, wall (into a spire), feed, overload, spent,
## orbs, cage, cross, break, run, spin, nova, cut, death, dead; with stone- in front of
## those the Stone stingray: also sting, drop, hail (drop, once it is hurt), stuck; with spotted- the
## Spotted eagle ray: also stars, dark.
## For the Stiltwalker put
## stilt: in front: stilt:signs, sign1, sign2, bait, camp, map, sleep, wake,
## spear, late, pin, flurry, march, sweep, scythe, drop, grab, held, caught,
## cage, fell, stuck, spent, leg, crash, break, run, lunge, snap, roots, death,
## dead. For the Volcano crab put crab: in front: crab:signs, sign1, sign2,
## bait, camp, map, sleep, wake, smash, late, hammer, snip, sweep, scuttle,
## jam (into a column), bombs, erupt, dive, tide, spray, rings, grab, held,
## leap, open, stuck, burst, spent, break, run, bay, spin, death, dead, and
## flood: before a move for the lava risen. Frames count from the start of the move; you can't be
## put down. full: a picture a frame (out_<frame>.png) at full size with the
## screen display instead of one sheet; out.jpg with a range of frames gives
## numbered pictures ready for ffmpeg. clean: no screen display, and a wider view.

const G := preload("res://src/planets/giants/giants.gd")
const Limbs := preload("res://src/art/limbs.gd")
const RIDES := ["ride", "shake", "lean", "split", "spit", "tip", "over"]
var game: Node
var frame := 0
var out := "/tmp/giant.png"
var what := "breach"
var kind := "worm"
var form := ""             # a cousin of it (giants.gd FORMS)
var times: Array = [10, 40, 60, 80, 100, 120]
var cols := 3
var full := false
var clean := false
var tier := 4
var px := 1280
var strip: Array = []
var room
var w                      # the worm
var spot := Vector2.ZERO
var cost := 0                                       # when the last frame began, usec

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: what = a[1]
	if what.contains(":"):
		kind = what.get_slice(":", 0)
		what = what.get_slice(":", 1)
	if kind == "ray" and what.contains("-"):
		form = what.get_slice("-", 0)
		what = what.get_slice("-", 1)
	if a.size() > 2: times = _frames(a[2])
	if a.size() > 3: cols = int(a[3])
	if a.size() > 4: full = a[4] == "full"
	if a.size() > 5: tier = int(a[5])
	if a.size() > 6: px = int(a[6])
	clean = a.size() > 7 and a[7] == "clean"
	root.size = Vector2i(px, px * 5 / 8)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

## "10,40,60", or "0-300/2": every second frame up to 300.
func _frames(q: String) -> Array:
	if not q.contains("-"):
		return Array(q.split(",")).map(func(x): return int(x))
	return range(int(q.get_slice("-", 0)), int(q.get_slice("-", 1).get_slice("/", 0)), maxi(1, int(q.get_slice("/", 1))) if q.contains("/") else 1)

func board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	g.giants.rng.seed = 5
	var st: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and G.Biomes.key_of(q) in G.KINDS[kind].biomes \
		and str(G.KINDS[kind].get("forms", {}).get(G.Biomes.key_of(q), "")) == form)[0]
	var m: Dictionary = g.giants.make(kind, 0, st)
	m.tier = tier
	m.seed = 7
	if what in ["dead"]:
		m.hunt.done = true
		m.hunt.broken = {"worm": ["collar", "jaws"], "hill": ["brow", "horns"], "kraken": ["arms", "eye"], "ray": ["left", "tail"], "stilt": ["face", "l1", "l4", "l2"], "crab": ["back", "c0"]}[kind]
	g.ground.st().active = m
	g.S.current = g.sites.planet_of(st)
	g.sites.enter(str(st.key), 0, {})

## Two groups of its small animals by you, as they are once a fight has gone on a while.
func _herd(h):
	for a in h.lookouts.all:
		if h.awake() and a.has("set") and int(a.set) < 2 and str(h.lookouts.info.way) != "crown":
			var c: Vector2 = room.player.p + Vector2(-95 if int(a.set) == 0 else 90, 45 if int(a.set) == 0 else -40)
			a.p = c + Vector2.from_angle(float(a.ph)) * 34.0
			a.home = c
			a.to = a.p

func setup():
	room = game.sites.scene()
	room._dev_storm = 0.0
	var h = room.giant
	w = h.beast
	_herd.call_deferred(h)
	if kind != "worm":
		call("_setup_" + kind, h)
		return
	var mid: Vector2 = h.field.get_center() + Vector2(0, 40)
	spot = h.sand_near(mid, 40.0)
	match what:
		"map":
			room.zoom = 0.7
			return
		"signs":
			spot = h.signs[0].p + Vector2(20, 34)
			return
		"bait":
			h.terms.read = ["spines", "carcass", "rock"]
			spot = h.baits[0].p + Vector2(20, 34)
			return
		"carcass":
			spot = h.signs[1].p + Vector2(20, 74)
			return
		"rock":
			spot = h.signs[2].p + Vector2(20, 54)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"dead":
			spot = w.loot_at().p + Vector2(10, 40)
			return
		"wake":
			h.terms.read = ["spines", "carcass", "rock"]
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(60, 130)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w._to("hunt")
	w.p = spot + Vector2(-220, -90)
	w.show_wake = 1.0
	w.cd = 99.0
	room.player.p = spot
	match what:
		"hunt":
			w.heard = spot
			w.heard_t = room.t + 3.0
		"breach":
			w._breach(spot)
			spot += Vector2(84, 30)
		"leap":
			spot = h.slabs[2].p + Vector2(10, 4)
			w.p = spot + Vector2(-230, 90)
			w.heard = spot
			w._leap()
		"spit", "gulp":
			_order(["spit"])
		"snaps", "breach_late", "plough", "slam", "slam_late", "sweep", "tail_late":
			_order([what])
		"arch":
			_order(["breach"], "arch")
			spot += Vector2(110, 60)
		"gasp":
			w._gasp()
		"roar":
			w._change()
		"pit":
			w._pit()
		"tail":
			w._tail(spot)
		"coil":
			w.changed = true
			w._coil()
		"run":
			w.hp = w.top * 0.2
			w._run()
		"last", "strike", "strike_late", "sweep_back", "inhale", "swallow", "death":
			w.hp = w.top * 0.1
			h.phase = "last"
			spot = h.lair + Vector2(150, 90)
			w._stand_last()
	room.player.p = spot

## The worm's next moves, and what it leaves itself open with after them.
func _order(moves: Array, end := "gasp"):
	w.wary = true
	w.heard = spot
	w.heard_t = room.t + 9.0
	w.brain.stop()
	w.brain.seq = moves
	w.brain.ending = end
	room.player.p = spot
	w._next()

func _setup_hill(h):
	h.terms.read = ["prints", "wreck", "scar"] if what != "signs" else []
	var c: Vector2 = h.field.get_center()
	match what:
		"map":
			room.zoom = 0.55
			return
		"signs", "crag", "sign2":
			spot = h.signs[{"signs": 0, "sign2": 1, "crag": 2}[what]].p + Vector2(20, 60)
			return
		"bait":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(20, 44)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"sleep":
			spot = w.p + Vector2(-60, 190)
			return
		"dead":
			spot = w.loot_at().p + Vector2(-60, 40)
			return
		"wake":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(-30, 190)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w.shut = false
	w.lift = w.Body.STAND
	w.p = c + Vector2(-250, -70)
	w.yaw = 0.25
	w.bed = {}
	w._plant()
	w._to("prowl")
	w.cd = 99.0
	spot = c + Vector2(130, 60)
	match what:
		"walk":
			spot = c + Vector2(520, 160)
		"charge":
			w._paw(spot)
		"crash":
			var s: Dictionary = h.slabs[4]
			spot = s.p + Vector2(-70, 50)
			w.p = s.p + Vector2(-560, 60)
			w.yaw = -0.08
			w._plant()
			w._paw(spot)
			w.told["still"] = true
		"wall":
			spot = Vector2(c.x + 40, h.field.position.y + 70)
			w.p = spot + Vector2(-90, 420)
			w.yaw = -1.35
			w._plant()
			w._paw(spot)
		"stamp", "stamp_late", "tread", "hook", "hook_back", "whip", "rake", "stones", "drop", "sap", "charge_late":
			w.changed = what in ["drop", "sap", "charge_late"]
			spot = w.p + (Vector2(330, 150) if what in ["rake", "drop", "sap", "charge_late"] else Vector2(240, 120))
			room.player.p = spot
			w.brain.seq = ["hook", "hook_back"] if what == "hook_back" else ["shake"] if what == "stones" else [what]
			w.brain.ending = "stuck" if what == "rake" else "pant" if w.changed else "wind"
			w._next()
		"burst":
			w._burst()
		"ride", "shake", "lean", "split", "spit", "tip", "over":      # up on its back (hill_ride.gd)
			w.yaw = 0.5
			w._plant()
			if what in ["spit", "tip", "over"]:
				w.split_open()
			w._open("kneel")
			w.lift = 8.0
			w.t = 0.5
			room.player.p = w.ride.legs()[0]
			w._pose()
			w.use("climb")
			if what == "ride":
				return
			w.ride.lose_trees()
			w.ride.mode = "on"
			w.lift = w.Body.STAND
			w._pose()
			w.ride.seat = Vector2(-18, 24)
			var a: Vector3 = w.ride.spot(w.ride.seat)
			room.player.p = Vector2(a.x, a.y)
			w.ride.glue = room.player.p
			w.ride.way = w.yaw
			if what == "split":
				for i in range(3):
					w.ride.hurt(i, w.top)
			else:
				w.ride.do("tip" if what == "over" else what)
			return
		"pant", "wind", "stuck", "kneel":
			w.changed = what == "pant"
			w._open(what)
		"run":
			w.hp = w.top * 0.2
			w._run()
		"last", "roar", "gulp", "death":
			w.changed = true
			w.hp = w.top * 0.1
			h.phase = "last"
			w.p = h.lair
			w.yaw = 1.2
			w._plant()
			spot = h.lair + Vector2(130, 300)
			w._to("last")
			if what != "last":
				w.brain.seq = ["roar"]
				w.brain.ending = "pant"
	room.player.p = spot

## Its next move is this one, and then it opens up.
func _krak_order(m: String, end: String):
	w.brain.stop()
	w.brain.seq = [m]
	w.brain.ending = end
	w.move = m
	w._next()

func _setup_ray(h):
	h.terms.read = ["scar", "wreck", "roost"] if not what.begins_with("sign") else []
	var c: Vector2 = h.field.get_center()
	match what:
		"map":
			room.zoom = 0.55
			spot = c
			return
		"signs", "sign1", "sign2":
			spot = h.signs[{"signs": 0, "sign1": 1, "sign2": 2}[what]].p + Vector2(20, 90)
			return
		"bait":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(20, 54)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"lurk":
			h.phase = "bait"
			spot = c
			room.player.p = spot
			w.st = "none"
			w.cruise = 0.0
			return
		"dead":
			spot = w.loot_at().p
			return
		"wake":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(-30, 200)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w.shown = true
	spot = c + Vector2(130, 120)
	w.p = spot + Vector2(-330, -260)
	w.yaw = 0.7
	room.player.p = spot
	match what:
		"wall":
			var s: Dictionary = h.slabs[4]
			spot = s.p + Vector2(-150, 60)
			w.p = s.p + Vector2(-620, 60)
			room.player.p = spot
			w._to("skim")
			w.line = {"a": w.p, "d": Vector2(1, -0.09).normalized(), "l": 900.0, "s": 0.0, "v": 0.0}
		"feed", "overload":
			spot = h.slabs[4].p + Vector2(90, 190)          # where you'd stand to shoot it
			w.p = spot + Vector2(200, -200)
			room.player.p = spot
			w._open_up("feed")
		"spent":
			w._open_up("spent")
		"cut":
			w._to("bolts")
		"dark":
			w._to("dark")
		"stars":
			w.p = spot + Vector2(-40, -80)
			w._to("stars")
		"hail":
			w.changed = true
			w._to("drop")
		"stuck":
			w.p = spot + Vector2(30, -300)
			w.brain.seq = ["sting"]
			w.brain.si = 1
			w.brain.ending = "stuck"
			w._to("sting")
		"break":
			w.hp = w.top * 0.6
			w._to("break")
		"run":
			w.changed = true
			w.hp = w.top * 0.25
			w._run()
		"spin", "nova", "death":
			w.changed = true
			w.hp = w.top * 0.2
			h.phase = "last"
			w.p = h.lair
			spot = h.lair + Vector2(190, 200)
			if what == "nova":
				spot = h.slabs[3].p + (h.slabs[3].p - h.lair).normalized() * 84.0
			room.player.p = spot
			w._to(what)
			if what == "death":
				w._die()
		_:
			w.changed = what in ["orbs", "cage", "cross"]
			w._to(what)
	room.player.p = spot

func _setup_crab(h):
	h.terms.read = ["tracks", "moult", "wreck"] if not what.begins_with("sign") else []
	var c: Vector2 = h.field.get_center()
	match what:
		"map":
			room.zoom = 0.42
			spot = c
			return
		"signs", "sign1", "sign2":
			spot = h.signs[{"signs": 0, "sign1": 1, "sign2": 2}[what]].p + Vector2(20, 90)
			return
		"bait":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(20, 54)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"sleep":
			spot = w.p + Vector2(-60, 260)
			return
		"dead":
			spot = w.loot_at().p
			return
		"wake":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(-60, 150)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w.bitten = true
	w.shut = false
	if what.begins_with("flood"):
		what = what.trim_prefix("flood")
		h.lake.flood(1.0)
		h.lake.rise = 1.0
	spot = c + Vector2(40, 130)
	w.p = spot + Vector2(-80, -205)
	w.yaw = (spot - w.p).angle()
	for k in w.q:
		w.q[k] = [w.REST[k], 0.0]
	w._plant()
	w._settle()
	w.changed = what in ["dive", "tide", "spray", "rings", "grab", "held", "leap", "hammer"]
	match what:
		"stuck":
			w.brain.told["near"] = true
			w._to("smash")
			w.brain.ending = "stuck"
			w.brain.seq = []
			w.brain.si = 0
		"open", "burst", "spent":
			if what == "burst":
				w.part.c0 = 0.0
			w._open_up(what)
		"jam":
			spot = h.slabs[1].p + Vector2(130, 20)
			w.p = h.slabs[1].p + Vector2(-330, -20)
			w._to("scuttle")
			w.mt = 9.0
		"held":
			w.grab_at = spot
			w._seize()
		"break":
			w.hp = w.top * 0.6
			w._to("break")
		"run":
			w.changed = true
			w.hp = w.top * 0.25
			w._run()
		"bay", "spin", "death":
			w.changed = true
			w.hp = w.top * 0.2
			h.phase = "last"
			w.p = w.bay_at()
			w.yaw = PI * 0.5
			spot = w.p + Vector2(60, 230)
			w.blown = what != "bay"
			w._plant()
			w._to(what)
			if what == "death":
				w._die()
		_:
			w._to(what)
	room.player.p = spot

func _setup_stilt(h):
	h.terms.read = ["holes", "wreck", "rub"] if not what.begins_with("sign") else []
	var c: Vector2 = h.field.get_center()
	match what:
		"map":
			room.zoom = 0.42
			spot = c
			return
		"signs", "sign1", "sign2":
			spot = h.signs[{"signs": 0, "sign1": 1, "sign2": 2}[what]].p + Vector2(20, 90)
			return
		"bait":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(20, 54)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"sleep":
			spot = w.p + Vector2(-40, 190)
			return
		"dead":
			spot = w.loot_at().p
			return
		"wake":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(-60, 150)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w.bitten = true
	w.crown = 0.0
	w.form = 0.0
	w.form_to = 0.0
	w.shut = false
	spot = c + Vector2(90, 110)
	w.p = spot + Vector2(-110, -150)
	w.yaw = 0.9
	for k in w.q:
		w.q[k] = [w.REST[k], 0.0]
	for i in range(8):
		w.feet[i].at = w._on_ground(w._home(i))
		w.feet[i].b = w.feet[i].at
	room.player.p = spot
	match what:
		"stuck":
			w.brain.told["near"] = true
			w._to("spear")
			w.brain.ending = "stuck"
			w.brain.seq = []
			w.brain.si = 0
		"spent", "drained":
			w._open_up(what)
		"leg":
			w._open_up("spent")
		"crash":
			w.legs[1] = 0.0
			w.legs[4] = 0.0
			w._settle()
			w._snap_leg(2)
		"held":
			w._settle()
			w.grab_at = spot
			w._seize()
		"caught", "grab":
			if what == "caught":
				spot = h.slabs[1].p + Vector2(4, 34)
				w.p = spot + Vector2(150, -150)
				room.player.p = spot
			w._to("grab")
		"fell":
			w.changed = true
			spot = h.slabs[1].p + Vector2(170, 90)
			w.p = h.slabs[1].p + Vector2(60, -210)
			room.player.p = spot
			w._to("fell")
		"break":
			w.hp = w.top * 0.6
			w._to("break")
		"run":
			w.changed = true
			w.hp = w.top * 0.25
			w._run()
		"lunge", "snap", "roots", "death", "reap":
			w.changed = true
			w.hp = w.top * 0.2
			h.phase = "last"
			w.p = h.lair
			spot = h.lair + Vector2(190, 150)
			room.player.p = spot
			w.q.z[0] = 46.0
			w._to("scythe" if what == "reap" else what)
			if what == "death":
				w._die()
		_:
			w.changed = what in ["scythe", "flurry", "cage"]
			w._to(what)
	room.player.p = spot

func _setup_kraken(h):
	h.terms.read = ["rig", "carcass", "dome"] if not what.begins_with("sign") else []
	var c: Vector2 = h.field.get_center()
	match what:
		"map":
			room.zoom = 0.55
			spot = c
			return
		"signs", "sign1", "sign2":
			spot = h.signs[{"signs": 0, "sign1": 1, "sign2": 2}[what]].p + Vector2(20, 110)
			return
		"bait":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(20, 54)
			return
		"camp":
			spot = h.camp + Vector2(40, 30)
			return
		"lurk":
			h.phase = "bait"
			spot = c + Vector2(60, 60)
			w.p = spot + Vector2(-60, -60)
			return
		"dead":
			spot = w.loot_at().p + Vector2(20, 60)
			return
		"wake":
			h.phase = "bait"
			spot = h.baits[0].p + Vector2(-30, 230)
			h._baited(h.baits[0])
			return
	h.phase = "fight"
	h.cam_k = 1.0
	w.cd = 99.0
	w.st = "deep"
	spot = c + Vector2(130, 90)
	room.player.p = spot
	if what in ["burst", "slam", "slam_late", "floe", "cross", "sweep", "sweep_back", "throw", "pound", "spent", "cut"]:
		if what == "floe":
			spot = h.slabs[4].p + Vector2(20, 10)
		room.player.p = spot
		for i in range(3):
			var a: Dictionary = w.arms[i]
			a.p = w.lake.inside(spot + [Vector2(-190, -110), Vector2(170, -190), Vector2(-60, -260)][i])
			a.bear = (spot - a.p).angle()
			a.z = w.DOWN
			a.pose = w.Body.POSES.up.duplicate()
			w._put(a, "idle")
			w._break_out(a.p, 44.0)
		_krak_order("slam" if what in ["floe", "spent", "cut"] else what, "spent")
		return
	if what == "surface":
		for a in w.arms:
			a.hp = 0.0
			a.st = "gone"
		w.part.arms = 0.0
		return
	w.changed = true
	for a in w.arms:
		a.st = "gone"
		a.hp = 0.0
	w.part.arms = 0.0
	w.hp = w.top * w.TURN
	w.st = "swim"
	w.glow = 1.0
	w.p = spot + Vector2(-330, -120)
	match what:
		"swim":
			w.p = spot + Vector2(-200, -80)
		"crash":
			spot = h.slabs[4].p + Vector2(190, 40)
			w.p = h.slabs[4].p + Vector2(-230, -60)
			room.player.p = spot
			_krak_order("ram", "beach")
			w._line_up()
		"ram", "ram_late", "leap", "cage", "spit", "frost", "snap", "snap_late", "slump", "gulp":
			room.player.p = spot
			_krak_order({"slump": "snap", "gulp": "spit"}.get(what, what), "slump")
		"fall":
			w.lake.open(spot, 90.0)
			w.lake.open(spot + Vector2(110, 10), 60.0)
		"run":
			w.hp = w.top * 0.2
			w._run()
		"last", "death":
			w.hp = w.top * 0.1
			w.p = h.lair
			spot = h.lair + Vector2(150, 330)
			room.player.p = spot
			w._haul()
		_:                                             # bay_...
			w.hp = w.top * 0.2
			h.phase = "last"
			spot = h.lair + Vector2(120, 300)
			room.player.p = spot
			w._at_bay()
			w._to("last")
			_krak_order(what.trim_prefix("bay_") if what.begins_with("bay_") else "snap", "pant")
	room.player.p = spot

func _process(dt: float) -> bool:
	frame += 1
	var f := frame - 262
	RenderingServer.render_loop_enabled = times.has(f) or times.any(func(x): return f in [x - 9, x - 4, x - 1])      # what grows is laid out in frames that were drawn
	if frame == 40:
		board()
	if frame < 260:
		return false
	if frame == 260 and game.sites.scene() == null:          # still loading: on a busy machine that takes more frames
		frame -= 1
		OS.delay_msec(10)
		return false
	if frame == 260:
		setup()
	if w == null or frame > 2000:
		OS.kill(OS.get_process_id())       # it never got going: see the log
		return true
	game.controls.device = "pad"
	if not (kind == "worm" and not w.swallow.is_empty() or kind in ["stilt", "crab"] and w.holds() or kind == "hill" and what in RIDES):
		room.player.p = spot
	if kind == "stilt" and what == "leg" and f == 40:
		w._snap_leg(0)
	room.aim = (w.look_at() - spot).normalized() if w.look_at() != spot else Vector2.UP
	if kind == "hill" and what in RIDES:                   # you turn to what glows
		room.aim = Vector2.from_angle(w.yaw - (2.2 if w.ride.seat.y > 0.0 else -2.2)) if w.ride.going() else (w.p - room.player.p).normalized()
		if what == "over" and w.ride.on() and w.ride.at > 1.1:
			w.use("leap")
	room.player.face = room.aim.angle()
	if kind == "hill" and what == "gulp" and f == 160:
		room.throw_nade(spot, w._mouth_p(), true)
	elif what == "gulp" and f == 90 and kind != "kraken":
		room.throw_nade(spot, w.mouth, true)
	if what == "swallow" and f == 90:
		w._swallow()
	if kind == "kraken":
		if what == "cut" and f == 130:
			w._strike(w.spots.filter(func(x): return x[1] == "arm" and int(x[4].i) == 0)[0], 9999.0)
		if what == "gulp" and w.st == "spit" and w.t > 0.0 and w.brain.once("fed"):
			room.throw_nade(spot, Vector2(w.hp3.x, w.hp3.y) + w.fwd() * 60.0, true)
		if what == "death" and f == 215:
			w._die()
	elif kind == "ray":
		if what == "cut" and f == 40:
			for v in range(3):
				w._cut(1, v)
		if what == "overload" and f == 150 and w.st == "feed":
			w._strain(99999.0)
	elif what in ["strike", "strike_late", "sweep_back", "inhale"] and f == 95:
		_order(["sweep", what] if what == "sweep_back" else [what])
	elif what == "death" and f == 130:
		w._die()
	var now := Time.get_ticks_usec()
	if clean:
		if f == 1:
			room.giant.info = (room.giant.info as Dictionary).duplicate()
			room.giant.info.zoom = float(room.giant.info.zoom) * 0.84
		for n in [game, room]:
			for c in n.get_children():
				if (c is CanvasLayer and n == game and not c in [game.scenes, game.exchange, game.bg.get_parent()]) or (n == room and (c is Control or c is CanvasLayer) and c != room.get("bg")):
					c.visible = false
	if times.has(f - 1):
		print("picture %d: %.0f ms, %d loose parts (of %d), %d draws" % [f - 1, (now - cost) / 1000.0, Limbs.n, Limbs.ROWS, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		var im := root.get_texture().get_image()
		if full:
			if out.ends_with(".jpg"):
				im.save_jpg(out.trim_suffix(".jpg") + "_%04d.jpg" % strip.size(), 0.93)
			else:
				im.save_png(out.trim_suffix(".png") + "_%d.png" % (f - 1))
			strip.append(null)
		else:
			strip.append(im)
	cost = Time.get_ticks_usec()
	if strip.size() == times.size():
		if not full:
			var iw: int = strip[0].get_width()
			var ih: int = strip[0].get_height()
			var sheet := Image.create(iw * cols, ih * int(ceil(float(strip.size()) / cols)), false, strip[0].get_format())
			for i in range(strip.size()):
				sheet.blit_rect(strip[i], Rect2i(0, 0, iw, ih), Vector2i(iw * (i % cols), ih * (i / cols)))
			sheet.save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
