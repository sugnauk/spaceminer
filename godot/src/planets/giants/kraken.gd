extends RefCounted
## The Ice kraken: it lives under a frozen lake, and the lake is the floor you
## stand on. Whatever it does breaks some of that (ice_lake.gd). You learn it
## like a boss (learned.gd): it attacks in orders (SEQS), and each of them ends
## in an opening.
##
##  first its arms, up to three at once. Cut all four:
##   burst   three come up under you, one after another, to one of three beats
##   slam    leans back, and down along a line. slam_late hangs up there. In an
##           old thick floe it sticks fast, and the order is over
##   cross   two come down across each other
##   sweep   low over the ice, round in a half circle. sweep_back: and back
##   throw   tears a slab out of the lake, which comes down on you in three pieces
##   pound   beats the lake twice: a ring runs out through the ice each time.
##           Old thick ice doesn't carry it
##  then the head comes to look for you:
##   ram     swims under where you run and breaks the ice all along it, then
##           throws itself out on top. Into a thick floe it knocks itself out.
##           ram_late lights its line, goes dark, and then comes
##   leap    straight up from under you, over, and down again beside its hole
##   cage    arms stand up all round you, and come down one after another
##   spit    three times, beak wide open: that is when to feed it a grenade
##   frost   a jet of cold, swept across and (Veteran) back. Open water it
##           passes over freezes again
##   snap    its beak, a long way out. snap_late waits
##  run, last  see giant_hunt.gd. At bay it hauls its whole length out on the
##           ice and drags itself at you:
##   slaps   one arm, the other, and then both
##   crush   rears up, and falls on you; a ring runs out from it
##
## What is broken takes its attacks with it (_can, INSTEAD).
##
## Openings: spent (an arm lies there, worn out), stuck (one is fast in a floe),
## beach (its head is out on the ice), slump (it hangs over the edge of its
## hole), stun, pant.
##
## kraken_body.gd draws it. An arm is a pose (six angles) eased to the next.

const Body := preload("res://src/planets/giants/kraken_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const V := 1.5
const HP := [5600.0, 9500.0, 11500.0]
const WARN := [1.25, 1.10, 0.95]
const OPEN := [1.0, 0.9, 0.75]
const BITE := [72.0, 126.0, 152.0]                   # its biggest blow, before armour
const PACE := [170.0, 190.0, 215.0]                  # swimming
const UP := [2, 3, 3]                                # arms above the ice at once
const ARMS := 4
const EACH := 0.10                                   # of its health, in an arm
const TURN := 0.6                                    # what is left when they are gone
const FLEE := 0.25
const PARTS := [["arms", "Arms"], ["crown", "Crown"], ["fins", "Fins"], ["eye", "Eye"]]
const TARGETS := [["arms"], ["crown", "fins"], ["eye"]]      # what glows in each stage (learned.gd)
const FLAT := 0.75                                   # s an arm lies there in the middle of an order
const DOWN := -40.0                                  # an arm's root, when it stands
const GONE := -380.0                                 # ... and when none of it shows
const PUNCH_R := 50.0
const SLAM_R := 32.0
const FLY := 1.05                                    # s a slab is in the air
const RAM_R := 48.0
const RAM_V := 640.0
const LONG := 560.0                                  # a ram's longest line
const TELL := 0.24                                   # s before a blow that it gives itself away, always the same
const LATE := 0.65                                   # how much longer a held blow waits
const BEATS := [[0.0, 0.80, 1.60], [0.0, 1.20, 1.95], [0.0, 0.75, 2.00]]      # when each arm of a burst starts up
const SWEEP_T := 0.80
const POUND_R := 66.0
const POUND_AT := 128.0                              # how far from its root an arm beats the ice
const WAVE := 330.0                                  # how fast a ring runs out, and how far
const WAVE_R := 290.0
const LEAP_R := 84.0
const LAND_R := 78.0
const FROST_L := 390.0                               # the jet: how long, half its width, how far to either side
const FROST_W := 0.15
const FROST_A := 1.05
const FROST_T := 1.25
const CRUSH_R := 122.0
const SLAPS := [0.0, 0.75, 1.95]                     # when its hands come down
const HEAD_UP := ["spit", "frost", "snap", "snap_late"]          # what it does with its head out of a hole
const NEED := {"burst": 0, "slam": 1, "slam_late": 1, "cross": 2, "sweep": 1, "sweep_back": 1, "throw": 1, "pound": 1, "cage": 0}      # arms, and how many have to stand by you
const OPENS := {"spent": 3.9, "stuck": 4.8, "beach": 4.2, "slump": 3.9, "stun": 4.8, "pant": 4.0}
const HEADS := ["beach", "slump", "stun", "pant"]    # ... where its head is what lies open
## At bay, how near it comes before each: [no further than, how squarely it faces you].
const NEAR := {"slaps": [300.0, 0.5], "snap": [255.0, 0.3], "snap_late": [255.0, 0.3], "crush": [250.0, 0.5], "frost": [320.0, 0.8], "spit": [430.0, 0.8]}
const INSTEAD := {"cross": "sweep_back", "leap": "ram", "ram": "leap", "ram_late": "cage", "crush": "slaps", "spit": "frost", "snap_late": "snap"}
const SEQS := [
	[
		{"k": "drum", "moves": ["burst", "slam"], "end": "spent"},
		{"k": "reap", "moves": ["sweep_back", "slam_late"], "end": "spent"},
		{"k": "siege", "moves": ["throw", "pound"], "end": "spent"},
		{"k": "shears", "moves": ["cross", "sweep"], "end": "spent"},
		{"k": "liar", "moves": ["slam_late", "burst"], "end": "spent"},
	],
	[
		{"k": "hunt", "moves": ["ram", "spit"], "end": "slump"},
		{"k": "twice", "moves": ["ram", "ram_late"], "end": "beach"},
		{"k": "cage", "moves": ["cage", "leap"], "end": "beach"},
		{"k": "winter", "moves": ["frost", "snap_late"], "end": "slump"},
		{"k": "below", "moves": ["burst", "snap", "leap"], "end": "beach"},
	],
	[
		{"k": "hammer", "moves": ["slaps", "snap"], "end": "pant"},
		{"k": "whiteout", "moves": ["frost", "crush"], "end": "pant"},
		{"k": "feint", "moves": ["spit", "snap_late"], "end": "pant"},
		{"k": "last", "moves": ["crush", "slaps", "snap"], "end": "pant"},
	]]

var h                                                # giant_hunt.gd
var sc
var lake
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var part := {}                                       # key: health left (the arms keep their own)
var arms: Array = []
var stubs: Array = []                                # arms cut off, lying about: {list, t, z}
var st := "none"
var t := 0.0
var p := Vector2.ZERO                                # under the ice: where its head is
var yaw := PI * 0.5
var speed := 0.0
var glow := 0.35                                     # how bright its eyes are under the ice
var deep := 1.0                                      # 1 far down, 0 just under the ice
var cd := 1.6
var move := ""                                       # the attack it is in
var windup := 1.0                                    # s it takes to begin it
var hold := 0.0                                      # ... and how much of that is only there to fool you
var wane := 0.0                                      # s of an opening left
var count := 0                                       # a number for every blow
var cues: Array = []                                 # what the arms do next: [s into the move, Callable]
var worn := {}                                       # the arm that lies open to you
var waves: Array = []                                # rings running out: {p, r, far, id}
var side := 1.0
var jet := 0.0                                       # which way the cold goes, and the middle of its sweep
var jet_mid := 0.0
var hit_p := Vector2.ZERO
var full := 0.0                                      # its health as the fight began
var changed := false
var ram := {}                                        # {a, b, d, l, s, opened, hit, floe}
var hp3 := Vector3.ZERO                              # the skull, when it shows
var look := Vector3(0, 1, 0)
var roll := 0.0
var gape := 0.0
var want_gape := 0.0
var shut := 0.0
var want_shut := 0.0
var frown := 0.3
var reach := 0.3                                     # its short arms: how far they stretch
var body: Array = []
var trail: Array = []                                # where it has dragged itself
var shown := false                                   # its head is above the ice
var struck := false
var reel := 0.0
var gulp := 0.0
var flash := 0.0
var fly: Array = []                                  # slabs and spit in the air
var lips: Array = []                                 # rings of broken ice: {p, k, a}
var blots: Array = []
var bait := {}
var bitten := false
var way: Array = []
var spots: Array = []                                # this frame's targets: [place on the gun plane, piece, place, radius, arm]
var mouth := Vector2.INF
var taken := false
var told := {}
var o := {}                                          # the head's pose, for kraken_body.gd
var wary := 0
var arm_reach := 300.0
var push := 0.0                                      # how hard it is pulling itself along
var sing := 0.0

func _init(hunt):
	h = hunt
	sc = h.sc
	lake = h.lake
	rng = h.rng
	brain = Learned.new(h)
	brain.aims = TARGETS
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))      # a story's can be a smaller one
	hp = top
	for q in PARTS:
		part[q[0]] = part_top(q[0])
	for k in h.terms.get("broken", []):
		part[k] = 0.0
	for i in range(ARMS):
		arms.append(_new_arm(i))
	if broken("arms"):
		for a in arms:
			a.st = "gone"
			a.hp = 0.0
	elif h.read("rig"):                               # one of them has had a drill through it
		arms[0].hp = arms[0].top * 0.5
	var ln: Array = Body.arm(Vector3.ZERO, {"pitch": Body.POSES.flat, "ground": func(_q): return 0.0, "rest": 1.0})
	arm_reach = Vector2(ln[-1][0].x, ln[-1][0].y).length() + 74.0
	p = h.lair
	glow = 0.0
	if slain():
		_lie_dead()

func slain() -> bool:
	return bool(h.terms.get("done", false))

func _new_arm(i: int) -> Dictionary:
	return {"i": i, "hp": top * EACH, "top": top * EACH, "st": "under", "t": 0.0, "p": Vector2.ZERO, "bear": 0.0, "pose": Body.POSES.poke.duplicate(), "turn": [0.0, 0.0, 0.0], "wave": 0.6, "rest": 0.0,
		"z": GONE, "to": Vector2.ZERO, "flash": 0.0, "hold": 0.0, "line": [], "done": false, "ph": i * 1.9, "guest": false, "cut": 1.0, "then": "", "id": "", "w": 1.0, "late": 0.0}

func part_top(k: String) -> float:
	return top * (0.10 if k == "crown" else 0.08 if k == "fins" else 0.11)

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return part.has(k) and float(part[k]) <= 0.0

func broken_parts() -> Array:
	return part.keys().filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(q):
		var k: float = clampf(float(part[q[0]]) / part_top(q[0]), 0.0, 1.0)
		if q[0] == "arms" and not broken("arms"):
			k = arms.reduce(func(s, a): return s + maxf(0.0, float(a.hp)) / float(a.top), 0.0) / ARMS
		return {"key": q[0], "name": q[1], "k": k, "gone": broken(q[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.25 if h.read("carcass") else 0.0) + (0.15 if broken("eye") else 0.0)

func bite() -> float:
	return h.by_tier(BITE) * (1.0 if lake.wet.is_empty() else 0.6)      # water takes the worst of it

## How much of it can be hurt now, 0..1.
func open() -> float:
	if st in OPENS:
		return 1.0
	if arms.any(func(a): return a.st in ["flat", "stuck"]):
		return 0.5
	return 0.3 if shown and gape > 0.5 else 0.0

func ate() -> bool:
	return bitten

func whole() -> Array:
	return arms.filter(func(a): return not a.guest and float(a.hp) > 0.0)

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func marker() -> Vector2:
	if st == "dead":
		return loot_at().get("p", sc.ramp_p)
	if not changed and h.phase == "fight":
		var a := _nearest(func(x): return x.st in ["spent", "flat", "stuck", "idle", "rear"])
		return a.p if not a.is_empty() else p
	return p

func look_at() -> Vector2:
	if h.phase == "wake":
		return h.bait_at
	if shown:
		return Vector2(hp3.x, hp3.y - 40.0)
	if not changed and h.phase == "fight":
		var c := Vector2.ZERO
		var n := 0
		for a in arms:
			if a.st not in ["under", "gone"]:
				c += a.p
				n += 1
		return c / n - Vector2(0, 50.0) if n > 0 else sc.player.p
	return p

func text() -> String:
	if st == "dying":
		return "%s is down" % h.terms.name
	if not lake.wet.is_empty():
		return "Swim for the edge!"
	if h.phase == "run":
		return "It's under the ice. Follow its light"
	if reel > 0.0:
		return "It's reeling: everything you have!"
	match st:
		"spent":
			return "That arm is worn out: shoot it now!"
		"stuck":
			return "The arm is stuck in the thick ice: cut it off!"
		"beach", "slump", "pant":
			return "It's worn out: shoot its eyes!"
		"stun":
			return "It knocked itself out: shoot its eyes!"
		"line", "ram":
			return "Get off its line. Sometimes it only pretends to go" if hold > 0.0 else "It's coming up under you. Get off its line!"
		"leap":
			return "It's right under you: keep moving, and slide as it comes up"
		"spit":
			return "Its beak is open: shoot its eyes, or feed it a grenade"
		"frost":
			return "Slide through the cold as it comes round. Its beak is open"
		"snap":
			return "Its beak: slide as it strikes"
		"slap":
			return "One arm, the other, then both"
		"crush":
			return "It's coming down on you: get away, then slide through the ring"
		"arms":
			match move:
				"burst":
					return "They come up under you to a beat: keep moving, and learn it"
				"pound":
					return "Slide through each ring as it reaches you, or stand on a thick floe"
				"sweep", "sweep_back":
					return "Slide through the arm as it comes round" + (". It comes back" if move == "sweep_back" else "")
				"cage":
					return "They fall one after another: keep off the middle"
	if h.phase == "last":
		return "Learn its attacks: when it's spent, shoot its eyes"
	if changed:
		return "Watch for its eyes under the ice. Put a thick floe between you"
	return "Learn its attacks and cut its arms: %d left. They can't break the old thick floes" % whole().size()

# ------------------------------------------------------------------- states

func _to(x: String):
	st = x
	t = 0.0
	struck = false

func _rest(l := 1.0):
	move = ""
	cues = []
	_to("last" if h.phase == "last" else "swim" if changed else "deep")
	cd = rng.randf_range(0.7, 1.1) * l * h.by_tier([1.15, 1.0, 0.9])

func phase_n() -> int:
	return 2 if h.phase == "last" else 1 if changed else 0

## The next attack of the order it is in, or what comes after.
func _next():
	cues = []
	if h.phase == "fight" and _turns():
		return
	var m: String = brain.next(SEQS[phase_n()], 0.0, rng)
	if m.begins_with("end:"):
		_open(m.trim_prefix("end:"))
		return
	if brain.si == 1:
		wary = maxi(0, wary - 1)
	move = _swap(m)
	_to("close")

func _after():
	if h.fighting():
		_next()
	else:
		_rest()

## Hurt this far it is another fight.
func _turns() -> bool:
	if not changed and whole().is_empty():
		_surface()
		return true
	if changed and frac() <= FLEE + 0.001:
		_run()
		return true
	return false

func _can(m: String) -> bool:
	match m:
		"cross":
			return whole().size() > 1
		"leap":
			return not broken("fins") and _over_water()
		"crush":
			return not broken("fins")
		"ram_late":
			return not broken("crown") and wary <= 0 and _over_water()
		"ram":                                         # its head still hurts, or you are on the shore
			return wary <= 0 and _over_water()
		"spit", "snap_late":
			return not broken("eye")
	return true

func _over_water() -> bool:
	return lake.on(sc.player.p)

func _swap(m: String) -> String:
	for _i in range(4):
		if _can(m):
			return m
		m = INSTEAD.get(m, "cage")
	return "cage"

## t runs up to 0, when the blow falls.
func _begin(x: String, w: float, cry: String, db := 0.0):
	_to(x)
	hold = LATE if move.ends_with("_late") else 0.0
	windup = w + hold
	t = -windup
	h.sound(cry, db)

## How far it has drawn back, 0..1; a held blow then waits there.
func _drawn() -> float:
	return clampf((t + windup) / maxf(windup - hold, 0.1), 0.0, 1.0)

## A moment before every blow of its head: the same sound, the same shudder.
func _tell(id := "tell", to := 0.0):
	if t > to - TELL and brain.once(id):
		h.sound("giant_tell", 1.0)
		flash = maxf(flash, 0.8)

func _new(k := "b") -> String:
	count += 1
	return "%s%d" % [k, count]

## A blow, over the ground inside() says: once for each who is in it.
func _hit(id: String, inside: Callable, dmg: float, from: Vector2, push_ := 30.0):
	if h.fighting():
		brain.land(id, inside, dmg, from, push_)
		return
	var you: Vector2 = sc.player.p
	if inside.call(you):
		h.blow(you - (you - from).normalized(), 3.0, dmg)
	for a in sc.allies:
		if not a.down and inside.call(a.p):
			sc.hurt_ally(a, dmg * 0.5, from)

func _round(id: String, at: Vector2, r: float, dmg: float, push_ := 30.0):
	_hit(id, func(q): return q.distance_to(at) < r, dmg, at, push_)

## An opening: it is yours until wane runs out.
func _open(k: String):
	brain.fresh()
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	var was := st
	if k == "beach" or k == "slump":                   # whichever way it lies already
		k = "beach" if was == "lie" else "slump"
	move = ""
	wane = brain.long(float(OPENS[k]) * h.by_tier(OPEN))
	h.sound("giant_tired", 0.0)
	if k == "spent":
		worn = _tired()
		wane += 0.5 if h.read("dome") else 0.0
		if worn.is_empty():
			_rest()
			return
		if worn.st == "under":                          # none is up: one is sent, and can do no more
			_mark(worn, _spot_by(sc.player.p, 130.0, 200.0), 0.7)
			worn.then = "spent"
			wane += float(worn.w) + 0.9
		else:
			_put(worn, "spent")
	elif k == "slump":
		out = {"p": p, "f": fwd(), "far": 118.0}
	elif k == "beach" and broken("crown"):
		wane += 0.7
	_to(k)

## The arm that gives out: one near you, best where it already lies.
func _tired() -> Dictionary:
	var best := {}
	var bs := INF
	for a in whole():
		var s: float = sc.player.p.distance_to(a.p)
		match str(a.st):
			"flat":
				s -= 200.0
			"idle", "lift":
				pass
			"under":
				s = 900.0
			_:
				continue
		if s < bs:
			bs = s
			best = a
	return best

## While an arm lies there.
func _st_spent(dt: float):
	_beneath(dt)
	wane -= dt
	if worn.is_empty() or not worn.st in ["spent", "stuck", "mark", "punch"]:
		wane = minf(wane, 0.35)                         # it is off
	if wane <= 0.0:
		if worn.get("st", "") in ["spent", "stuck"]:
			worn.dry = sc.t + 1.6
			_put(worn, "lift")
		worn = {}
		_rest()

func _st_stuck(dt: float):
	_st_spent(dt)

## You are back on your feet at the camp (giant_hunt.gd fall()): this part of
## the fight starts again, what you broke stays broken. The lake has had time
## to skin over.
func again():
	waves = []
	fly = []
	cues = []
	lips = []
	reel = 0.0
	gulp = 0.0
	worn = {}
	want_gape = 0.0
	want_shut = 0.0
	brain.again()
	sc.rolls.edge = 0.0
	wary = 0
	lake.freeze(h.field.get_center(), 4000.0)
	lake.mercy = 4.0
	if h.phase == "run":
		return
	if h.phase == "last":
		hp = maxf(hp, minf(full if full > 0.0 else top, top * FLEE))
		_at_bay()
		_rest(2.5)
		t = -1.6
		return
	arms = arms.filter(func(a): return not a.guest)
	for a in arms:
		if float(a.hp) > 0.0:
			a.hp = maxf(float(a.hp), float(a.top) * (0.5 if a.i == 0 and h.read("rig") else 1.0))
			_put(a, "under")
			a.z = GONE
			a.line = []
	hp = maxf(hp, minf(full if full > 0.0 else top, top * (TURN if changed else 1.0 - EACH * (ARMS - whole().size()))))
	shown = false
	p = lake.inside(h.field.get_center())
	_rest(2.5)

func _put(a: Dictionary, x: String):
	a.st = x
	a.t = 0.0
	a.done = false

func wake(b: Dictionary):
	bait = b
	_to("stir")
	var from: Vector2 = lake.inside(h.bait_at + Vector2(620.0 if h.bait_at.x < h.field.get_center().x else -620.0, -90.0))
	p = from
	h.sound("krak_groan", 0.0)

func step(dt: float, off: bool):
	t += dt
	flash = maxf(0.0, flash - dt * 6.0)
	reel = maxf(0.0, reel - dt)
	_waves_step(dt)
	gape = move_toward(gape, want_gape, dt * 3.4)
	shut = move_toward(shut, want_shut, dt * 6.0)
	_fly_step(dt)
	for x in blots:
		x.t = float(x.t) + dt
	blots = blots.filter(func(x): return float(x.t) < 80.0)
	for x in stubs:
		x.t = float(x.t) + dt
		if float(x.t) > 9.0:
			x.z = float(x.z) - dt * 14.0
	stubs = stubs.filter(func(x): return float(x.t) < 13.0)
	if st == "dead":
		_pose()
		_push()
		return
	if h.phase in ["signs", "bait"]:
		_lurk(dt)
		_under()
		return
	if off and st != "dying":
		for a in arms:
			if a.st not in ["under", "gone"]:
				_ease(a, dt, "up", 2.0)
				_shape(a)
		_pose()
		_aim_points()
		_under()
		return
	if full <= 0.0 and h.phase == "fight":
		full = hp
	if has_method("_st_" + st):
		call("_st_" + st, dt)
	for a in arms:
		_arm_step(a, dt)
	if h.phase == "fight" and (st in ["deep", "swim"] or not changed and st != "surface"):
		_turns()
	_pose()
	_push()
	_gulp(dt)
	_aim_points()
	_allies()
	_under()

# ---------------------------------------------------------- before it comes

## Something under the ice: long, dark, never quite where you look.
func _lurk(dt: float):
	if h.phase not in ["signs", "bait"]:
		return
	glow = lerpf(glow, 0.16 + 0.12 * sin(sc.t * 0.5), dt)
	deep = 1.0
	var at: Vector2 = h.field.get_center() + Vector2(cos(sc.t * 0.055) * h.field.size.x * 0.40, sin(sc.t * 0.083) * h.field.size.y * 0.30)
	if sc.player.p.distance_to(p) < 460.0:            # it knows you're there
		at = lake.inside(sc.player.p + (p - sc.player.p).orthogonal().normalized() * 160.0)
		if not told.has("shape"):
			told["shape"] = true
			h.sound("krak_groan", -6.0)
			sc.g.notify("Something long went by under the ice", Color("#7fe6ff"))
	_swim(dt, at, 78.0, 0.8)

func _swim(dt: float, at: Vector2, pace: float, rate := 1.6) -> float:
	var d := at - p
	if d.length() > 6.0:
		yaw = rotate_toward(yaw, d.angle(), rate * dt)
	speed = move_toward(speed, pace * clampf(d.length() / 60.0, 0.15, 1.0), dt * 260.0)
	p += fwd() * speed * dt
	p = p if lake.on(p) else p.move_toward(h.field.get_center(), speed * 1.2 * dt)
	return d.length()

## The bait goes down the hole it hung in, and then it is everywhere.
func _st_stir(dt: float):
	var at: Vector2 = h.bait_at
	glow = lerpf(glow, 0.75, dt * 1.4)
	if t < 5.0:                                       # its lights come in from far off
		deep = 0.6
		var far := _swim(dt, at, 210.0 if t > 1.0 else 90.0, 2.4)
		if far < 120.0:
			t = maxf(t, 4.2)
		h.quake(0.16 * clampf(1.0 - far / 500.0, 0.0, 1.0), at, 900.0)
		if t > 2.6 and not told.has("ring"):
			told["ring"] = true
			h.sound("krak_crack", -2.0)
			lake.crack(at, 130.0, 0.7)
		return
	if not told.has("gulp"):
		told["gulp"] = true
		bitten = true
		p = at
		_break_out(at, 46.0, 1.1)
		h.sound("giant_gulp", 0.0)
		for i in range(7):
			sc.acts.bit("", at, h.ground(at) + 20.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0), rng.randf_range(60.0, 160.0), 0.9, 0.6, "vx_act_chip")
	var u := t - 5.0
	if u > 0.9:
		var n := mini(4 if not broken("arms") else 2, int((u - 0.9) / 0.65) + 1)
		var left: Array = whole() if not broken("arms") else []
		for i in range(mini(n, left.size())):
			var a: Dictionary = left[i]
			if a.st == "under":
				var q := _spot_by(at, 170.0, 230.0, -PI * 0.5 + (i - (left.size() - 1) * 0.5) * 1.25)
				_mark(a, q, 0.55)
	if u > 3.0 and not told.has("head"):              # and in the middle of them, what they belong to
		told["head"] = true
		_break_out(at, 74.0, 1.6)
		h.quake(1.0, at, 1200.0)
	if u > 3.0:
		shown = u < 7.2
		var k := smoothstep(3.0, 4.0, u) * (1.0 - smoothstep(6.2, 7.2, u))
		var f: Vector2 = (sc.player.p - at)
		yaw = lerp_angle(yaw, f.angle(), minf(1.0, dt * 3.0))
		p = at
		_stand_head(at, lerpf(-150.0, 128.0, k), u)
		frown = 0.2 + 0.7 * smoothstep(4.0, 4.6, u)
		want_gape = smoothstep(4.0, 4.4, u) * (1.0 - smoothstep(5.8, 6.2, u))
		if u > 4.0 and not told.has("roar"):
			told["roar"] = true
			h.title()
			h.sound("krak_roar", 2.0)
		if u > 4.0 and u < 5.8:
			h.quake(0.45, at, 1000.0)
	if u > 7.3:
		shown = false
		changed = broken("arms")
		_rest(1.6)
		if changed:
			sc.g.notify("It has no arms left to spare. It'll come for you itself", Color("#ff8a4a"))

func _break_out(at: Vector2, r: float, k := 1.0):
	lake.open(at, r)
	lake.crack(at, r * 2.4, 0.8)
	lake.splash(at, k)
	lake.burst(at, r / 50.0)
	_ring(at, r / 50.0)
	_debris(at, int(14 * k), k)

func _ring(at: Vector2, k: float):
	if not h.rock(at, 10.0).is_empty():
		return
	lips.append({"p": at, "k": k * 0.80, "a": rng.randf() * TAU, "t": sc.t})
	if lips.size() > 12:
		lips.pop_front()

func _debris(at: Vector2, n: int, k := 1.0, way_ := Vector2.ZERO):
	var z: float = h.ground(at)
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 170.0) * k + way_ * rng.randf()
		sc.acts.bit("", at + v * 0.12, z + 8.0, v, rng.randf_range(90.0, 260.0) * k, rng.randf_range(0.8, 1.6), rng.randf_range(0.7, 1.7), "vx_gb_krak_shard_%d" % (rng.randi() % 4))

## Its head up out of the water at `at`, z over the ice, facing the player.
func _stand_head(at: Vector2, z: float, u: float):
	var g: float = h.site_z(at)
	var f := fwd()
	var side := f.orthogonal()
	var sway := sin(u * 2.1) * 12.0
	hp3 = Vector3(at.x, at.y, g + z) + Vector3(f.x, f.y, 0) * 46.0 + Vector3(side.x, side.y, 0) * sway
	look = Vector3(f.x, f.y, -0.42 + 0.5 * gape + 0.05 * sin(u * 3.0)).normalized()
	roll = 0.08 * sin(u * 1.7)
	body = [Vector3(at.x, at.y, g + z - 78.0) - Vector3(f.x, f.y, 0) * 62.0 + Vector3(side.x, side.y, 0) * sway * 0.4,
		Vector3(at.x, at.y, g + z - 190.0) - Vector3(f.x, f.y, 0) * 78.0, Vector3(at.x, at.y, g + z - 420.0) - Vector3(f.x, f.y, 0) * 80.0]
	reach = lerpf(0.15, 0.55, gape)
	if z > -60.0:                                      # water off its crown, and the lake heaving round it
		for _k in range(2 if fmod(t, 40.0) < 3.4 else 0):
			_drip(hp3 + Vector3(rng.randf_range(-70, 70), rng.randf_range(-20, 40), rng.randf_range(-10, 30)), 20.0)
		if sc.t > float(told.get("ring", 0.0)):
			told["ring"] = sc.t + 0.6
			lake.wave(at, 0.48)

# -------------------------------------------------------------------- places

## A place r0..r1 from q for something to come up: on the lake, off the floes.
func _spot_by(q: Vector2, r0: float, r1: float, a := INF) -> Vector2:
	var best: Vector2 = lake.inside(q)
	var bs := -INF
	for i in range(18):
		var ang := (a + rng.randf_range(-0.5, 0.5)) if a != INF else rng.randf() * TAU
		var c := q + Vector2.from_angle(ang) * rng.randf_range(r0, r1)
		if not lake.on(c) or not h.rock(c, 46.0).is_empty():
			continue
		var s := rng.randf()
		for x in arms:
			if x.st not in ["under", "gone"]:
				s -= clampf(1.0 - (x.p as Vector2).distance_to(c) / 190.0, 0.0, 1.0) * 3.0
		s -= 1.2 if lake.hole(c) else 0.0             # it would rather break something
		s += 0.5 if c.y < q.y else 0.0                 # behind you it hides from the camera
		if s > bs:
			bs = s
			best = c
	return best

func _nearest(f: Callable) -> Dictionary:
	var best := {}
	for a in arms:
		if f.call(a) and (best.is_empty() or sc.player.p.distance_to(a.p) < sc.player.p.distance_to(best.p)):
			best = a
	return best

func _lead(s := 0.45) -> Vector2:
	return sc.player.p + (sc.player.get("vel", Vector2.ZERO) as Vector2) * s

# --------------------------------------------------------------- the arms

func _mark(a: Dictionary, at: Vector2, w := 1.0):
	a.p = at
	a.bear = (sc.player.p - at).angle() if sc.player.p.distance_to(at) > 40.0 else PI * 0.5
	a.z = GONE
	a.pose = Body.POSES.poke.duplicate()
	a.rest = 0.0
	a.turn = [0.0, 0.0, 0.0]
	_put(a, "mark")
	a.id = _new("punch")
	a.w = warn() * w
	a.t = -a.w
	h.sound("krak_crack", -3.0)
	lake.crack(at, 78.0, 0.45)

## Its arm gives itself away the same way as its head does.
func _arm_tell(a: Dictionary):
	if a.t > -TELL and not a.done:
		a.done = true
		h.sound("giant_tell", 1.0)
		a.flash = 1.0

func _ease(a: Dictionary, dt: float, pose: String, quick: float, mix := "", k := 0.0):
	var q: Array = Body.pose(pose, mix, k)
	for i in range(6):
		a.pose[i] = lerpf(a.pose[i], q[i], minf(1.0, dt * quick))

func _twist(a: Dictionary, dt: float, q: Array, quick: float):
	for i in range(3):
		a.turn[i] = lerpf(a.turn[i], q[i], minf(1.0, dt * quick))

func _arm_step(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	a.flash = maxf(0.0, float(a.flash) - dt * 6.0)
	if a.st in ["under", "gone"]:
		return
	call("_arm_" + str(a.st), a, dt)
	_shape(a)

func _shape(a: Dictionary):
	if a.st in ["under", "gone", "mark"]:
		a.line = []
		return
	var g: float = h.site_z(a.p)
	a.line = Body.arm(Vector3(a.p.x, a.p.y, g + float(a.z)), {"bear": a.bear, "pitch": a.pose, "turn": a.turn, "wave": a.wave, "t": sc.t + float(a.ph), "rest": a.rest, "ground": h.ground, "to": a.cut, "big": a.get("big", 1.0),
		"jolt": float(a.t) if a.st in ["flat", "stuck"] and not a.get("soft", false) else -1.0})
	_run_off(a)

## Water off an arm that has just come up out of the lake, and rings round
## where it stands in it.
func _run_off(a: Dictionary):
	var now: float = sc.t
	if a.st == "punch":
		a.dry = now + 3.2
	if now > float(a.get("ring", 0.0)) and a.z > -200.0 and a.st not in ["flat", "stuck", "spent"]:
		a.ring = now + rng.randf_range(0.7, 1.1)
		lake.wave(a.p, 0.45)
	var left := (float(a.get("dry", 0.0)) - now) / 3.2
	if left > 0.0 and a.line.size() > 4 and rng.randf() < 0.75 * left + 0.1:
		_drip(a.line[rng.randi_range(3, a.line.size() - 1)][0], 13.0)

func _drip(q: Vector3, r: float):
	var up: float = q.z - h.site_z(Vector2(q.x, q.y))
	if up > 14.0:
		sc.acts.bit("", Vector2(q.x, q.y) + Vector2.from_angle(rng.randf() * TAU) * r, q.z - 10.0, Vector2.ZERO, 0.0, sqrt(up / 150.0), rng.randf_range(0.9, 1.7), "vx_gb_krak_drop_%d" % (rng.randi() % 2))

func _arm_mark(a: Dictionary, _dt: float):
	h.quake(0.10, a.p, 260.0)
	if rng.randf() < 0.10:
		sc.acts.bit("", a.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 40.0), h.ground(a.p) + 2.0, Vector2.ZERO, rng.randf_range(30.0, 80.0), 0.5, 0.6, "vx_gb_krak_shard_3")
	if a.t >= 0.0:
		_put(a, "punch")

func _arm_punch(a: Dictionary, dt: float):
	a.wave = 0.25
	a.z = lerpf(GONE, DOWN, ease(clampf(a.t / 0.26, 0.0, 1.0), 0.45))
	_ease(a, dt, "poke" if a.t < 0.22 else "up", 9.0 if a.t > 0.22 else 20.0)
	if a.t > 0.05 and not a.done:
		a.done = true
		if not lake.hole(a.p):
			_break_out(a.p, 44.0)
		else:
			lake.splash(a.p, 0.9)
		h.sound("krak_burst", 0.0)
		h.quake(0.6, a.p, 420.0)
		_round(a.id, a.p, PUNCH_R + 4.0, bite() * (0.62 if h.phase != "wake" else 0.4))
	if a.t > (0.85 if a.then != "sink" else 0.5):
		_put(a, "idle")
		if a.then != "":                               # it was sent up to do something
			_do(a, a.then)

## Standing there, feeling for you.
func _arm_idle(a: Dictionary, dt: float):
	var d: Vector2 = sc.player.p - a.p
	a.bear = rotate_toward(a.bear, d.angle() if a.get("fixed", null) == null else (a.fixed - a.p).angle(), 1.5 * dt)      # one of a cage never looks away from its middle
	a.z = lerpf(a.z, DOWN + 5.0 * sin(sc.t * 1.3 + a.ph), minf(1.0, dt * 4.0))
	a.wave = lerpf(a.wave, 0.8, dt * 2.0)
	a.rest = move_toward(a.rest, 0.0, dt * 3.0)
	_ease(a, dt, "up", 2.6, "hook", 0.5 + 0.5 * sin(sc.t * 0.7 + a.ph * 2.0))
	_twist(a, dt, [0.0, 0.12 * sin(sc.t + a.ph), 0.5 * sin(sc.t * 0.8 + a.ph)], 2.0)
	if a.guest and a.t > (1.2 if cues.is_empty() else 9.0) or h.phase == "fight" and st in ["deep", "swim"] and d.length() > arm_reach + 170.0 and a.t > 1.5:
		_sink(a)

func _sink(a: Dictionary):
	_put(a, "sink")
	h.sound("krak_splash", -8.0)

func _arm_sink(a: Dictionary, dt: float):
	_ease(a, dt, "under", 5.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 5.0)
	a.rest = move_toward(a.rest, 0.0, dt * 4.0)
	a.wave = 0.2
	a.z = move_toward(a.z, GONE, dt * lerpf(60.0, 620.0, clampf(a.t / 0.6, 0.0, 1.0)))
	if a.z <= GONE + 1.0:
		_put(a, "gone" if a.guest else "under")

## late: how much longer than it must it hangs there.
func _do(a: Dictionary, what: String, quick := 1.0, late := 0.0):
	a.then = ""
	a.to = _lead(0.3)
	a.late = late
	a.w = warn() * quick + late
	match what:
		"slam":
			_put(a, "rear")
			h.sound("krak_rise", -3.0)
		"sweep", "sweep_back":
			_put(a, "wind")
			a.w = warn() * 0.95
			a.back = what == "sweep_back"
			a.side = 1.0 if rng.randf() < 0.5 else -1.0
			a.mid = (sc.player.p - a.p).angle()
			h.sound("krak_rise", -5.0)
		"throw":
			_put(a, "grab")
			a.w = warn() + 0.35
			h.sound("krak_crack", 0.0)
			if not lake.hole(a.p):
				lake.open(a.p, 44.0)
		"pound":
			_put(a, "raise")
			a.n = 0
			h.sound("krak_rise", -1.0)
		"spent":
			_put(a, "spent")
			return
		"sink":
			_sink(a)
			return
	a.id = _new("arm")
	a.t = -float(a.w)

## Where a slam will land: from the root out along the way it faces.
func _slam_end(a: Dictionary) -> Vector2:
	return a.p + Vector2.from_angle(a.bear) * (arm_reach if not a.get("short", false) else arm_reach * 0.8)

func _arm_rear(a: Dictionary, dt: float):
	a.soft = false
	var k := clampf((float(a.w) + a.t) / maxf(float(a.w) - float(a.late), 0.1), 0.0, 1.0)
	var hang := 1.0 if float(a.late) > 0.0 and k >= 1.0 else 0.0
	_ease(a, dt, "rear" if k < 0.62 else "cock", 6.0)   # up, and then back for the blow
	_twist(a, dt, [0.0, 0.0, 0.06 * sin(sc.t * (30.0 - 12.0 * hang)) * k * (1.0 + hang)], 8.0)
	a.wave = lerpf(a.wave, 0.12, dt * 6.0)
	a.z = lerpf(a.z, DOWN + 8.0 + 10.0 * hang, dt * 5.0)
	_arm_tell(a)
	if (k < 0.45 or hang > 0.0 and a.t < -0.34) and a.get("fixed", null) == null:
		a.bear = rotate_toward(a.bear, (_lead(0.25) - a.p).angle(), 2.2 * dt)
	if a.t >= 0.0:
		_put(a, "slam")

func _arm_slam(a: Dictionary, dt: float):
	var k := clampf(a.t / 0.19, 0.0, 1.0)
	_ease(a, dt, "slam", 24.0 if k < 0.6 else 10.0, "flat", smoothstep(0.35, 1.0, k))
	a.rest = smoothstep(0.6, 1.0, k)
	a.wave = 0.0
	if k < 1.0:
		return
	a.pose = Body.POSES.flat.duplicate()
	a.rest = 1.0
	var e := _slam_end(a)
	var from: Vector2 = a.p
	var d: Vector2 = (e - from).normalized()
	_hit(a.id, func(q): return Geometry2D.get_closest_point_to_segment(q, from, e).distance_to(q) < SLAM_R, bite() * 0.85, Geometry2D.get_closest_point_to_segment(sc.player.p, from, e))
	h.sound("krak_slam", 1.0)
	h.quake(0.95, a.p.lerp(e, 0.6), 620.0)
	h.flatten(from, e, SLAM_R, 0.9)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.05)
	var floe := {}
	for i in range(3, 10):
		var f: Dictionary = h.rock(a.p.lerp(e, i * 0.1), -8.0)
		if not f.is_empty():
			floe = f
			break
	for i in range(8):
		var q: Vector2 = a.p.lerp(e, 0.25 + i * 0.1)
		if i % 3 == 1:
			lake.wave(q, 0.8 if floe.is_empty() and lake.on(q) else -1.0)
		if i % 2 == 0:
			h.dust(q + d.orthogonal() * rng.randf_range(-18, 18), 4.0, rng.randf_range(0.7, 1.2), 14.0)
		_debris(q, 2, 0.8, d.orthogonal() * (60.0 if i % 2 else -60.0))
	if not floe.is_empty():
		_put(a, "stuck")
		a.hold = 2.4 * h.by_tier(OPEN)
		_hit_floe(floe)
		sc.g.notify("It's stuck fast in the old ice", Color("#8fe07a")) if not told.has("floe") else null
		told["floe"] = true
		if st == "arms" and not changed and not a.guest:    # the others wait for it, and you don't have to
			brain.stop()
			cues = []
			_open("stuck")
			worn = a
			wane += 1.0 if h.read("dome") else 0.0
	else:
		_put(a, "flat")
		a.hold = FLAT
		var wet_: bool = lake.on(a.p.lerp(e, 0.7))
		if wet_:                                       # the arm lies over what it broke
			lake.open_line(a.p + d * 70.0, a.p + d * (arm_reach - 30.0), 22.0)
			lake.crack(a.p.lerp(e, 0.6), 150.0, 0.6)
			for i in range(3):
				lake.splash(a.p.lerp(e, 0.35 + i * 0.25), 0.7, true)

func _hit_floe(s: Dictionary):
	s.state = int(s.state) + 1
	s.shake = 1.0
	h.sound("krak_crack", 2.0)
	_debris(s.p, 18, 1.1)
	if int(s.state) >= 2:
		h.sound("krak_burst", 0.0)
		lake.open(s.p, 74.0, false)
		lake.open(s.p + Vector2(-50, 0), 44.0, false)
		lake.open(s.p + Vector2(50, 0), 44.0, false)

## Drawn up to its full height, and down on the ice in front of it, twice over.
func _arm_raise(a: Dictionary, dt: float):
	var k := clampf(1.0 + a.t / float(a.w), 0.0, 1.0)
	_ease(a, dt, "hold", 8.0, "cock", 0.35 * k)
	_twist(a, dt, [0.0, 0.0, 0.07 * sin(sc.t * 28.0) * k], 8.0)
	a.wave = lerpf(a.wave, 0.1, dt * 6.0)
	a.rest = move_toward(a.rest, 0.0, dt * 5.0)
	a.z = lerpf(a.z, DOWN + 26.0 * k, minf(1.0, dt * 6.0))
	_arm_tell(a)
	if a.t < -0.34:
		a.bear = rotate_toward(a.bear, (sc.player.p - a.p).angle(), 1.8 * dt)
	if a.t >= 0.0:
		_put(a, "pound")

func _pound_at(a: Dictionary) -> Vector2:
	return a.p + Vector2.from_angle(a.bear) * POUND_AT

func _arm_pound(a: Dictionary, dt: float):
	_ease(a, dt, "beat", 26.0 if a.t < 0.16 else 9.0)
	a.z = lerpf(a.z, DOWN, minf(1.0, dt * 14.0))
	a.wave = 0.0
	if a.t > 0.13 and not a.done:
		a.done = true
		var at := _pound_at(a)
		_round(a.id, at, POUND_R, bite() * 0.6)
		_ring_out(at, POUND_R - 6.0, WAVE_R)
		h.sound("krak_slam", 0.0)
		h.quake(0.9, at, 620.0)
		lake.crack(at, 150.0, 0.7)
		if lake.on(at) and h.rock(at).is_empty():
			lake.open(at, 30.0)
			lake.splash(at, 1.0, true)
		_debris(at, 14)
		h.flatten(at, at, POUND_R * 0.8, 0.9)
		h.dust(at, 4.0, 1.2, 14.0)
	if a.t > 0.5:
		a.n = int(a.n) + 1
		if a.n < 2:
			_put(a, "raise")
			a.w = 0.72 + warn() * 0.12
			a.t = -a.w
			a.id = _new("arm")
		else:
			_put(a, "idle")

func _arm_flat(a: Dictionary, dt: float):
	_ease(a, dt, "flat", 8.0)
	_twist(a, dt, [0.0, 0.03 * sin(a.t * 9.0), 0.10 * sin(a.t * 7.0)], 6.0)
	a.wave = 0.10 + 0.25 * smoothstep(a.hold - 0.5, a.hold, a.t)
	a.rest = 1.0
	if a.t > 0.42 and a.t - dt <= 0.42 and not a.line.is_empty() and not a.get("soft", false):      # the tip comes down last
		var e: Vector3 = a.line[-1][0]
		var at := Vector2(e.x, e.y)
		h.dust(at, 3.0, 0.8, 12.0)
		lake.wave(at, -0.7)
		h.quake(0.35, at, 380.0)
		h.sound("krak_slam", -9.0)
	if a.t > a.hold and not (st == "stuck" and is_same(a, worn)):
		a.dry = sc.t + 1.6
		_put(a, "lift")

## It has nothing left: it goes down on the ice and lies there, breathing.
func _arm_spent(a: Dictionary, dt: float):
	a.soft = true
	_ease(a, dt, "slam" if a.t < 0.22 and a.rest < 0.5 else "flat", 6.0)
	_twist(a, dt, [0.0, 0.05 * sin(a.t * 3.1), 0.22 * sin(a.t * 2.3)], 4.0)
	a.rest = move_toward(a.rest, 1.0, dt * 2.2)
	a.z = lerpf(a.z, DOWN, minf(1.0, dt * 4.0))
	a.wave = lerpf(a.wave, 0.10 + 0.25 * smoothstep(0.5, 0.0, wane), minf(1.0, dt * 5.0))
	if a.t > 0.5 and not a.done:
		a.done = true
		h.quake(0.25, _slam_end(a).lerp(a.p, 0.4), 420.0)
		h.sound("krak_slam", -10.0)
		for i in range(4):
			h.dust(a.p.lerp(_slam_end(a), 0.35 + 0.17 * i), 3.0, 0.7, 10.0)

func _arm_stuck(a: Dictionary, dt: float):
	_arm_flat(a, dt)
	a.wave = 0.12 + 0.35 * absf(sin(a.t * 5.0))       # it wrenches at it

func _arm_lift(a: Dictionary, dt: float):
	a.rest = move_toward(a.rest, 0.0, dt * 2.4)
	a.wave = 0.4
	_ease(a, dt, "up", 4.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 4.0)
	if a.t > 0.75:
		_put(a, "idle")

## Drawn round to one side and low, then the whole way across.
func _arm_wind(a: Dictionary, dt: float):
	var k := clampf(1.0 + a.t / float(a.w), 0.0, 1.0)
	_arm_tell(a)
	_ease(a, dt, "heave", 5.0, "flat", 0.65)
	_twist(a, dt, [0.0, -0.5 * a.side, -1.1 * a.side], 5.0)
	a.rest = move_toward(a.rest, 0.5, dt * 1.5)
	a.wave = 0.1
	if k < 0.55:
		a.mid = rotate_toward(a.mid, (sc.player.p - a.p).angle(), 1.6 * dt)
	a.bear = rotate_toward(a.bear, a.mid - a.side * 1.25, dt * 4.5)
	if a.t >= 0.0:
		_put(a, "sweep")
		h.sound("krak_whoosh", 1.0)

func _arm_sweep(a: Dictionary, dt: float):
	var k := clampf(a.t / SWEEP_T, 0.0, 1.0)
	a.bear = a.mid + a.side * lerpf(-1.25, 1.25, smoothstep(0.0, 1.0, k))
	_ease(a, dt, "flat", 12.0)
	_twist(a, dt, [0.0, -0.45 * a.side, -0.75 * a.side], 9.0)
	a.rest = 0.9
	a.wave = 0.0
	var l: Array = a.line
	_hit(a.id, func(who): return range(4, l.size()).any(func(i): return Vector2(l[i][0].x, l[i][0].y).distance_to(who) < 27.0), bite() * 0.6, a.p, 46.0)
	if rng.randf() < 0.6 and a.line.size() > 12:
		var q: Vector3 = a.line[rng.randi_range(9, a.line.size() - 1)][0]
		h.dust(Vector2(q.x, q.y), 3.0, rng.randf_range(0.5, 0.9), 12.0)
	if k >= 1.0:
		if a.get("back", false):                       # and the other way
			a.back = false
			a.side = -float(a.side)
			a.mid = a.bear + a.side * 1.25
			_put(a, "wind")
			a.id = _new("arm")
			a.w = 0.5 + warn() * 0.15
			a.t = -a.w
			return
		a.soft = true                                  # it slides to a stop: no blow
		_put(a, "flat")
		a.hold = FLAT

## Tears a slab out of the lake, holds it up, and throws.
func _arm_grab(a: Dictionary, dt: float):
	var k := clampf(1.0 + a.t / float(a.w), 0.0, 1.0)
	_ease(a, dt, "heave" if k < 0.3 else "hold", 7.0)
	a.wave = 0.15
	a.bear = rotate_toward(a.bear, (sc.player.p - a.p).angle(), 2.0 * dt)
	if k > 0.3 and not a.done:
		a.done = true
		h.sound("krak_burst", -4.0)
		lake.splash(a.p, 0.9, true)
	if k < 0.80:
		a.to = _lead(0.75)
	if a.t >= 0.0:
		_put(a, "fling")
		h.sound("krak_whoosh", -1.0)
		var q: Vector3 = a.line[-1][0] if not a.line.is_empty() else Vector3(a.p.x, a.p.y, 200.0)
		var d: Vector2 = (a.to - a.p).normalized()
		for i in range(3):                             # it breaks up in the air: at you, beyond you, and to one side
			var at: Vector2 = [a.to, a.to + d * 96.0, a.to - d * 30.0 + d.orthogonal() * a.get("side", 1.0) * 92.0][i]
			fly.append({"id": _new("fly"), "a": q, "p": h.inside(at, 20.0), "t": -0.32 * i, "kind": "chunk", "r": rng.randf() * TAU, "done": false})

func _arm_fling(a: Dictionary, dt: float):
	_ease(a, dt, "fling", 16.0)
	a.wave = 0.1
	if a.t > 0.6:
		_put(a, "idle")

func _arm_cut(a: Dictionary, dt: float):
	a.cut = 0.42
	a.rest = move_toward(a.rest, 0.0, dt * 5.0)
	a.wave = 2.6
	_ease(a, dt, "poke", 5.0)
	if rng.randf() < 0.5 and not a.line.is_empty() and a.t < 1.6:
		var q: Array = a.line[-1]
		var v := Vector2(q[1].x, q[1].y) * 90.0 + Vector2.from_angle(rng.randf() * TAU) * 40.0
		sc.acts.bit("", Vector2(q[0].x, q[0].y), q[0].z, v, rng.randf_range(60.0, 140.0), 0.8, rng.randf_range(0.4, 0.9), "vx_act_ember")
	if a.t > 1.4:
		a.z = move_toward(a.z, GONE, dt * 260.0)
		if a.z <= -220.0:
			_put(a, "gone")

## Half of it comes away and lies there, still winding.
func _cut(a: Dictionary):
	a.hp = 0.0
	var piece: Array = []
	for q in a.line:
		if float(q[4]) >= 0.42:
			piece.append(q)
	if piece.size() > 3:
		stubs.append({"list": piece, "t": 0.0, "z": 0.0, "ph": rng.randf() * TAU, "from": (piece[0][0] as Vector3).z})
		var q: Vector3 = piece[0][0]
		_blot(Vector2(q.x, q.y), 1.8)
		for i in range(12):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 160.0)
			sc.acts.bit("", Vector2(q.x, q.y), q.z + 10.0, v, rng.randf_range(60.0, 200.0), 1.1, rng.randf_range(0.5, 1.2), "vx_act_ember" if i % 2 else "vx_gb_krak_shard_%d" % (rng.randi() % 4))
	_put(a, "cut")
	a.cut = 0.42
	h.sound("krak_cut", 1.0)
	h.sound("krak_hurt", 2.0)
	h.quake(0.8, a.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	if a.guest:
		return
	var n := whole().size()
	hp = minf(hp, top * (1.0 - EACH * (ARMS - n)))
	if n > 0:
		sc.g.notify("An arm is off. %d to go" % n, Color("#ffcf4a"))
	else:
		part.arms = 0.0
		sc.g.notify("Its arms are cut. Now it has to come itself", Color("#ffcf4a"))
		sc.g.giants.on_break(h.terms, "arms")

func _blot(at: Vector2, k := 1.0):
	blots.append({"p": at, "k": k * rng.randf_range(0.8, 1.3), "a": rng.randf() * TAU, "t": 0.0})

# ---------------------------------------------------------- giving the orders

func _beneath(dt: float):                              # while its arms fight, it lies below and watches
	if changed:
		glow = lerpf(glow, 0.8, dt * 3.0)
		deep = lerpf(deep, 0.4, dt * 2.0)
		_circle(dt)
		return
	glow = lerpf(glow, 0.5, dt)
	deep = 1.0
	_swim(dt, lake.inside(sc.player.p + Vector2(sin(sc.t * 0.3) * 260.0, -190.0 + 60.0 * cos(sc.t * 0.41))), 90.0, 0.9)

func _st_none(_dt: float):
	if h.phase == "fight":
		changed = broken("arms")
		_rest()

func _busy(a: Dictionary) -> bool:
	return a.st in ["mark", "punch", "rear", "slam", "wind", "sweep", "grab", "fling", "raise", "pound", "flat"]

## Nobody can dodge in the water: for a while it lets you get out.
func _lets_you() -> bool:
	return not lake.wet.is_empty() and lake.mercy > 0.0

## Between two orders. An arm that stands too far off is sent up nearer.
func _st_deep(dt: float):
	_beneath(dt)
	cd -= dt
	if sc.dead or h.phase != "fight":
		return
	if _lets_you():
		cd = maxf(cd, 0.5)
		return
	if cd < 0.6 and _up().size() < mini(int(h.by_tier(UP)), whole().size()) and not arms.any(func(a): return a.st in ["mark", "punch"]):
		_send()
	if cd <= 0.0:
		_next()

func _up() -> Array:
	return arms.filter(func(a): return not a.st in ["under", "gone", "cut", "sink"])

func _send() -> bool:
	var free := whole().filter(func(a): return a.st == "under")
	if free.is_empty():
		return false
	_mark(free.pick_random(), _spot_by(sc.player.p, 150.0, 220.0), 0.8)
	return true

## Its arms that stand where they can reach you, the nearest first.
func _ready_() -> Array:
	var you: Vector2 = sc.player.p
	var l := arms.filter(func(a): return a.st == "idle" and not a.guest and (a.p as Vector2).distance_to(you) < arm_reach + 10.0)
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(you) < (b.p as Vector2).distance_to(you))
	return l

## It gets where it wants to be for what comes next.
func _st_close(dt: float):
	if sc.dead:
		return
	if h.phase == "last":
		_close_bay(dt)
		return
	if shown and not move in HEAD_UP:                  # down again first
		_duck(dt)
		return
	if not shown:
		_beneath(dt)
	if _lets_you():
		t = minf(t, 0.2)
		return
	if NEED.has(move):
		var need: int = NEED[move]
		if _ready_().size() >= need:
			_send_in()
		elif not arms.any(func(a): return a.st in ["mark", "punch", "lift", "flat", "sink"]):
			if t > 5.0:
				move = "burst"
			elif not _send():                          # all of them stand too far off: the farthest comes nearer
				var far := arms.filter(func(a): return a.st == "idle" and not a.guest and not _ready_().has(a))
				if far.is_empty():
					move = _swap("cross") if move == "cross" else "burst"
				else:
					_sink(far[0])
		return
	if move in HEAD_UP:
		if shown:
			_do_head()
		else:
			_emerge()
		return
	var l := p.distance_to(sc.player.p)
	if move == "leap" and l < 330.0 or move.begins_with("ram") and l > 210.0 and l < 430.0 or t > 2.6:
		if not _can(move):
			move = _swap(move)
			t = 0.0
		elif move == "leap":
			_leap()
		else:
			_line_up()

## Its arms, a cue at a time.
func _send_in():
	_to("arms")
	cues = []
	var l := _ready_()
	match move:
		"burst":
			for b in BEATS[rng.randi() % (2 if h.tier() < 4 else 3)]:
				cues.append([b, func():
					var at := _lead(0.35)
					var g := _guest()
					_mark(g, at if lake.on(at) and h.rock(at, 40.0).is_empty() else _spot_by(sc.player.p, 110.0, 190.0), 0.78)
					g.then = "sink"])
		"cage":
			_cage()
		"cross":
			cues.append([0.0, func(): _do(l[0], "slam")])
			cues.append([0.36, func(): _do(l[1], "slam")])
		"slam_late":
			_do(l[0], "slam", 1.0, LATE)
		"throw":
			_do(l[-1], "throw")
		_:
			_do(l[0], move)

func _st_arms(dt: float):
	_beneath(dt)
	while not cues.is_empty() and t >= float(cues[0][0]):
		var c: Array = cues.pop_front()
		(c[1] as Callable).call()
	if t > 0.2 and cues.is_empty() and fly.is_empty() and waves.is_empty() and not arms.any(func(a): return _busy(a)):
		_after()

## They stand up all round you, and come down over the middle, one by one.
func _cage():
	var c: Vector2 = lake.inside(sc.player.p)
	var n := 3 if h.tier() < 4 else 4
	var a0 := rng.randf() * TAU
	var made: Array = []
	for i in range(n):
		for k in [0.0, 0.3, -0.3, 0.6, -0.6]:
			var at: Vector2 = c + Vector2.from_angle(a0 + TAU * i / n + float(k)) * 205.0
			if lake.on(at) and h.rock(at, 44.0).is_empty():
				var g := _guest()
				_mark(g, at, 0.8)
				g.fixed = c
				g.bear = (c - at).angle()
				made.append(g)
				break
	made.shuffle()
	for i in range(made.size()):
		var g: Dictionary = made[i]
		cues.append([warn() * 0.8 + 1.0 + 0.85 * i, func():
			if g.st == "idle":
				_do(g, "slam", 0.8)])

# --------------------------------------------------------- the head comes up

func _surface():
	brain.stop()
	brain.recent = []
	cues = []
	waves = []
	worn = {}
	move = ""
	for a in arms:
		if a.guest and not a.st in ["under", "gone", "cut"]:
			_sink(a)
	if frac() > TURN:                                  # the old hunter's poison, or a story's charges, may have done more
		hp = top * TURN
	_to("surface")
	p = _spot_by(sc.player.p, 210.0, 280.0, -PI * 0.5)
	h.sound("krak_groan", 3.0)
	lake.crack(p, 210.0, 0.9)

func _st_surface(dt: float):
	glow = lerpf(glow, 1.0, dt * 2.0)
	h.quake(0.35 * smoothstep(0.0, 1.4, t) * (1.0 - smoothstep(4.6, 5.0, t)), p, 1000.0)
	if t < 1.5:
		deep = lerpf(deep, 0.0, dt * 2.0)
		return
	if not struck:
		struck = true
		_break_out(p, 78.0, 1.7)
		h.sound("krak_burst", 3.0)
		_round(_new(), p, 96.0, bite() * 0.5)
	shown = true
	yaw = lerp_angle(yaw, (sc.player.p - p).angle(), minf(1.0, dt * 3.0))
	_stand_head(p, lerpf(-150.0, 134.0, smoothstep(1.5, 2.2, t) * (1.0 - smoothstep(4.6, 5.3, t))), t)
	frown = 1.0
	want_gape = smoothstep(2.1, 2.5, t) * (1.0 - smoothstep(4.2, 4.5, t))
	if t > 2.2 and not told.has("roar2"):
		told["roar2"] = true
		h.sound("krak_roar", 3.0)
		sc.g.notify("Now %s comes itself. Its eyes show under the ice: don't be where they're going" % h.terms.name, Color("#ff8a4a"))
	if t > 4.3:                                        # that roar was all it had: it falls over its own hole
		changed = true
		brain.owed = true
		_open("slump")

func _circle(dt: float):
	var you: Vector2 = sc.player.p
	var a := (p - you).angle() + 0.9 * (1.0 if sin(sc.t * 0.23) > 0.0 else -1.0)
	_swim(dt, lake.inside(you + Vector2.from_angle(a) * (270.0 if move != "leap" else 60.0)), h.by_tier(PACE) * (0.72 if broken("fins") else 1.0) * (1.5 if move != "" else 1.0), 2.2 if move == "" else 3.4)

## Under the ice, round you, its eyes always on you.
func _st_swim(dt: float):
	shown = false
	want_gape = 0.0
	want_shut = 0.0
	glow = lerpf(glow, 0.95, dt * 3.0)
	deep = lerpf(deep, 0.35, dt * 2.0)
	cd -= dt
	_circle(dt)
	if sc.dead or h.phase != "fight" or p.distance_to(sc.player.p) > 460.0 and t < 4.0:
		return
	if _lets_you():
		cd = maxf(cd, 0.5)
	if cd <= 0.0:
		_next()

## It has more arms than the four you cut, though none it will leave up long.
func _guest() -> Dictionary:
	for a in arms:
		if a.guest and a.st in ["under", "gone"]:
			arms.erase(a)
			break
	count += 1
	var a := _new_arm(100 + count)
	a.guest = true
	a.hp = top * 0.05
	a.top = a.hp
	a.big = 0.9
	arms = arms.filter(func(x): return x.st != "gone" or not x.guest)
	arms.append(a)
	return a

# ------------------------------------------------------------------ the ram

func _line_up():
	_begin("line", warn() + 0.15, "krak_sing")
	var d := _lead(0.4) - p
	if d.length() < 150.0:                             # too close to get up speed: from further off
		p = lake.inside(p - d.normalized() * 120.0)
	_track()

func _track():
	var d: Vector2 = _lead(0.45) - p
	yaw = d.angle()
	var f := fwd()
	var l := clampf(d.length() + 170.0, 300.0, LONG * (0.8 if broken("fins") else 1.0))
	while l > 120.0 and not lake.on(p + f * l):
		l -= 20.0
	var floe := {}
	var s := 60.0
	while s < l:
		var r: Dictionary = h.rock(p + f * s, 0.0)
		if not r.is_empty():
			floe = r
			l = maxf(60.0, s - 6.0)
			break
		s += 12.0
	ram = {"a": p, "b": p + f * l, "l": l, "s": 0.0, "opened": 0.0, "floe": floe}

func _st_line(dt: float):
	var k := _drawn()
	var dark: bool = hold > 0.0 and k >= 1.0 and t < -TELL      # its lights go out. It isn't gone
	glow = lerpf(glow, 0.12 if dark else 1.5, dt * (12.0 if dark or t > -TELL else 4.0))
	deep = lerpf(deep, 0.0, dt * 3.0)
	speed = 0.0
	_tell()
	if dark and brain.once("dark"):
		h.sound("krak_splash", -7.0)
	if k < 0.6 or hold > 0.0 and t < -0.42:
		_track()
	h.quake(0.18 * k, p, 500.0)
	if rng.randf() < 0.25 * k:
		var q: Vector2 = (ram.a as Vector2).lerp(ram.b, rng.randf())
		sc.acts.bit("", q, h.ground(q) + 2.0, Vector2.ZERO, rng.randf_range(30.0, 90.0), 0.5, 0.6, "vx_gb_krak_shard_3")
	if t >= 0.0:
		_to("ram")
		ram.id = _new("ram")
		lake.crack((ram.a as Vector2).lerp(ram.b, 0.5), float(ram.l) * 0.55, 0.45)
		h.sound("krak_burst", 1.0)

func _st_ram(dt: float):
	var v: float = RAM_V * (0.74 if broken("fins") else 1.0)
	ram.s = minf(float(ram.l), float(ram.s) + v * dt)
	speed = v
	var f := fwd()
	p = (ram.a as Vector2) + f * float(ram.s)
	h.quake(0.6, p, 420.0)
	while float(ram.opened) < float(ram.s) - 20.0:
		ram.opened = float(ram.opened) + 44.0
		var q: Vector2 = (ram.a as Vector2) + f * float(ram.opened)
		if float(ram.opened) > 70.0:
			lake.open(q + f.orthogonal() * rng.randf_range(-10, 10), rng.randf_range(27.0, 37.0), int(ram.opened / 44.0) % 3 == 0)
			_debris(q, 3, 1.0, f * 90.0)
			if int(ram.opened / 44.0) % 2 == 0:
				lake.splash(q, 0.75, true)
	var at := p
	_hit(ram.id, func(q): return q.distance_to(at) < RAM_R, bite() * 0.9, p - f * 40.0, 60.0)
	if float(ram.s) >= float(ram.l) - 1.0:
		var fl: Dictionary = ram.floe
		var stun: bool = not fl.is_empty() and int(fl.state) < 2
		if stun:
			_hit_floe(fl)
			wary = 2
			h.quake(1.4, p, 900.0)
			h.sound("krak_slam", 3.0)
			h.sound("krak_hurt", 1.0)
			_wound(top * 0.012)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
			sc.g.notify("It hit the thick ice head first!", Color("#8fe07a"))
			f = f.rotated(0.35 * (1.0 if rng.randf() < 0.5 else -1.0))      # thrown up over the floe's edge, or along it
			brain.stop()
		_fly_out(f, 280.0 if stun else 210.0, 0.62, 138.0, stun)

# --------------------------------------------------------- straight up at you

func _leap():
	_begin("leap", warn() + 0.75, "krak_groan", 1.0)

func _st_leap(dt: float):
	glow = lerpf(glow, 1.6 * _drawn(), dt * 5.0)
	deep = lerpf(deep, 0.0, dt * 1.6)
	speed = 0.0
	_tell()
	h.quake(0.3 * _drawn(), p, 420.0)
	if t < -0.40:                                      # it keeps under you, until its mind is made up
		p = lake.inside(p.move_toward(_lead(0.2), (340.0 if t < -0.9 else 210.0) * dt), 20.0)
		yaw = rotate_toward(yaw, (sc.player.p - p).angle() if p.distance_to(sc.player.p) > 30.0 else yaw, 3.0 * dt)
	if brain.once("c%d" % int(t * 4.0)):
		lake.crack(p, 90.0, 0.35 + 0.3 * _drawn())
	if t >= 0.0:
		_round(_new(), p, LEAP_R, bite() * 0.85, 50.0)
		var d: Vector2 = sc.player.p - p
		_fly_out(d.normalized() if d.length() > 20.0 else fwd(), 235.0, 1.05, 330.0, false)

## Out of the water with everything it has, and down on top of the ice.
var out := {}                                        # {p, f, far, up, high, stun}: the hole it hangs out of, and how it left it
func _fly_out(f: Vector2, far: float, up: float, high: float, stun: bool):
	_to("lie")
	yaw = f.angle()
	out = {"p": p, "f": f, "far": far, "up": up, "high": high, "stun": stun, "id": _new("land")}
	hp3 = Vector3(p.x, p.y, h.site_z(p) - 90.0)
	_break_out(p, 66.0 if high < 200.0 else 78.0, 1.5)
	h.sound("krak_burst", 1.0)
	h.sound("krak_roar", -1.0)
	shown = true
	want_gape = 0.8
	speed = 0.0

func _land_at() -> Vector2:
	return (out.p as Vector2) + (out.f as Vector2) * (float(out.far) + 30.0)

func _st_lie(dt: float):
	var f: Vector2 = out.f
	var up: float = out.up
	var g: float = h.site_z(out.p)
	if t < up:                                        # the leap
		var k := t / up
		var at: Vector2 = out.p + f * float(out.far) * (smoothstep(0.0, 1.0, k) if out.high < 200.0 else pow(k, 1.6))
		hp3 = Vector3(at.x, at.y, g + lerpf(-90.0, 44.0, k) + sin(k * PI) * float(out.high))
		look = Vector3(f.x, f.y, lerpf(1.1 if out.high < 200.0 else 3.2, -0.55 if out.high < 200.0 else -1.5, smoothstep(0.1, 0.95, k))).normalized()
		want_shut = 0.0
		_tell("land", up)
		_hang_back()
		return
	if not struck:
		struck = true
		var at := _land_at()
		_round(out.id, at, LAND_R, bite() * 0.6, 50.0)
		if out.high > 200.0:
			_ring_out(at, LAND_R - 6.0, WAVE_R + 30.0)
		var s: Dictionary = h.rock(at, -10.0)
		if not s.is_empty() and not out.stun:
			_hit_floe(s)
		h.quake(1.2, at, 900.0)
		h.sound("krak_slam", 2.0)
		for i in range(7):
			h.dust(at + f.orthogonal() * rng.randf_range(-70, 70) - f * rng.randf_range(-20, 110), 4.0, rng.randf_range(0.9, 1.5), 16.0)
		_debris(at, 12, 1.1)
		lake.crack(at, 190.0, 0.7)
		lake.wave(at, -1.0)
		lake.wave(at - f * 110.0, 1.1)
	_lying(dt, t - up, 0.0)
	if t > up + 0.3:
		if out.stun:
			_open("stun")
		elif brain.si >= brain.seq.size() and h.fighting() and not _turns():
			_after()
		elif st == "lie" and t > up + 0.55:
			_to("slide")

## Out on the ice, on its belly, u seconds after it came down. end: how far it
## has pulled itself together again.
func _lying(dt: float, u: float, end: float):
	var f: Vector2 = out.f
	var at: Vector2 = out.p + f * float(out.far)
	var stun: bool = st == "stun" or out.get("stun", false)
	var b := sin(u * (3.0 if stun else 4.6))
	hp3 = hp3.lerp(Vector3(at.x, at.y, h.ground(at) + 42.0 + 3.0 * b + 16.0 * end), minf(1.0, dt * 12.0))
	look = look.lerp(Vector3(f.x, f.y, -0.06 + 0.04 * b).rotated(Vector3(0, 0, 1), 0.10 * b).normalized(), minf(1.0, dt * 9.0)).normalized()
	yaw = f.angle()
	roll = lerpf(roll, (0.26 if stun else 0.10) * sin(u * 1.7 + 0.6), minf(1.0, dt * 4.0))
	want_gape = (0.35 if stun else 0.25) + 0.15 * b
	want_shut = 0.55 if stun and fmod(u, 1.6) < 0.5 else 0.0
	frown = lerpf(frown, 0.0 if stun else 0.2, dt * 4.0)
	reach = 0.75 + 0.2 * b
	_hang_back()

func _worn_out(dt: float):
	wane -= dt
	_lying(dt, t, smoothstep(0.5, 0.0, wane))
	if reel > 0.0:
		roll = 0.3 * sin(sc.t * 5.0)
		want_gape = 0.6
	if wane <= 0.0:
		reel = 0.0
		_to("slide")

func _st_beach(dt: float):
	_worn_out(dt)

func _st_slump(dt: float):
	if t < 0.5 and brain.once("thud") or t > 0.3 and brain.once("thud2"):
		h.sound("krak_slam", -7.0)
		h.dust(p + fwd() * 130.0, 3.0, 0.9, 10.0)
	_worn_out(dt)

func _st_stun(dt: float):
	_worn_out(dt)

## It lets itself slide back.
func _st_slide(dt: float):
	var f: Vector2 = out.f
	var g: float = h.site_z(out.p)
	var k := smoothstep(0.0, 1.0, t / 0.9)
	var at: Vector2 = out.p + f * lerpf(float(out.far), -20.0, k)
	hp3 = Vector3(at.x, at.y, lerpf(hp3.z, g + lerpf(52.0, -130.0, smoothstep(0.4, 1.0, k)), minf(1.0, dt * 10.0)))
	look = Vector3(f.x, f.y, 0.35 * k).normalized()
	roll = lerpf(roll, 0.0, dt * 5.0)
	want_gape = 0.1
	want_shut = 0.0
	reach = 1.0
	_hang_back()
	if k > 0.6 and brain.once("slid"):
		lake.splash(out.p, 1.2)
	if k >= 1.0:
		shown = false
		p = lake.inside(out.p)
		if brain.si < brain.seq.size() and h.fighting():
			_after()
		else:
			_rest()

## Its body runs back over the ice and down the hole it came out of.
func _hang_back():
	var f: Vector2 = out.f
	var g: float = h.site_z(out.p)
	var back := Vector2(hp3.x, hp3.y)
	var l: float = maxf(20.0, back.distance_to(out.p))
	var hi: float = clampf(hp3.z - g, 0.0, 400.0)
	body = []
	for q in [[0.55, 0.62, 36.0], [0.95, 0.35, 34.0]]:
		if l > 120.0:
			var c: Vector2 = back.lerp(out.p, q[0]) + f.orthogonal() * 14.0 * sin(sc.t * 1.6 + q[0] * 4.0)
			body.append(Vector3(c.x, c.y, g + maxf(q[2], hi * q[1])))
	var hole := out.p as Vector2
	body.append(Vector3(hole.x, hole.y, g - 30.0) - Vector3(f.x, f.y, 0) * 34.0)
	body.append(Vector3(hole.x, hole.y, g - 230.0) - Vector3(f.x, f.y, 0) * 44.0)
	body.append(Vector3(hole.x, hole.y, g - 460.0) - Vector3(f.x, f.y, 0) * 44.0)

# --------------------------------------------------------------- it looks out

## Up out of a hole beside you, for what it does with its head.
func _emerge():
	_begin("emerge", warn() * 0.95, "krak_crack")
	hold = 0.0
	windup = warn() * 0.95
	t = -windup
	p = _spot_by(sc.player.p, 200.0, 240.0)
	lake.crack(p, 120.0, 0.7)

func _st_emerge(dt: float):
	speed = 0.0
	glow = lerpf(glow, 1.3, dt * 4.0)
	deep = lerpf(deep, 0.0, dt * 4.0)
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 6.0 * dt)
	if t < 0.0:
		_tell()
		return
	if not struck:
		struck = true
		_break_out(p, 68.0, 1.4)
		_round(_new(), p, 78.0, bite() * 0.6)
		h.sound("krak_burst", 1.0)
		h.quake(0.9, p, 600.0)
		shown = true
		_stand_head(p, -150.0, sc.t)
	_stand(dt, 118.0, 8.0)
	frown = 0.8
	want_gape = 0.5
	if t > 0.55:
		_do_head()

## Its head over the hole: eased to where it should be, lean ahead of it.
func _stand(dt: float, z: float, quick := 7.0, lean := 0.0, tl := INF):
	var was := hp3
	var lk := look
	_stand_head(p, z, sc.t)
	var f := fwd()
	hp3 = was.lerp(hp3 + Vector3(f.x, f.y, 0) * lean, minf(1.0, dt * quick))
	look = lk.lerp(look if tl == INF else Vector3(f.x, f.y, tl).normalized(), minf(1.0, dt * quick)).normalized()

## The same wherever it is: over a hole, or out on the ice.
func _head(dt: float, z: float, tl := INF, quick := 7.0, lean := 0.0):
	if h.phase == "last":
		push = 0.0
		_head_low(dt, z * 0.72, tl if tl != INF else 0.0, quick)
	else:
		_stand(dt, z, quick, lean, tl)

func _duck(dt: float):
	want_gape = 0.0
	want_shut = 0.0
	_stand(dt, -190.0, 5.0)
	if hp3.z < h.site_z(p) - 100.0 or t > 1.2:
		shown = false
		lake.splash(p, 1.2)
		_to("close")

func _do_head():
	match move:
		"spit":
			_begin("spit", warn() * 0.8, "giant_inhale")
		"frost":
			_begin("frost", warn() + 0.2, "giant_inhale", 1.0)
			side = 1.0 if rng.randf() < 0.5 else -1.0
			jet_mid = (sc.player.p - p).angle()
			jet = jet_mid - side * FROST_A
		_:
			_begin("snap", warn() * (0.9 if h.phase == "last" else 1.0), "krak_rise")

## Three times, wherever you are going, with its beak wide open between.
const SPITS := [0.0, 0.70, 1.55]
func _st_spit(dt: float):
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 1.8 * dt)
	_head(dt, 118.0, 0.06 if h.phase == "last" else INF)
	reach = 0.3
	want_gape = 0.95 if t > -0.4 else 0.4
	_tell()
	for i in range(3):
		if t >= SPITS[i] and brain.once("s%d" % i):
			_spit(1 if h.tier() < 4 else 2)
			gape = 0.35
	if t > SPITS[2] + 0.75:
		_after()

## The cold itself: a jet across the ice, and over water it leaves ice.
func _st_frost(dt: float):
	_tell()
	_head(dt, 96.0, -0.10, 9.0)
	reach = 0.15
	if t < 0.0:
		var k := _drawn()
		if k < 0.6:
			jet_mid = rotate_toward(jet_mid, (sc.player.p - p).angle(), 1.5 * dt)
		jet = jet_mid - side * FROST_A
		yaw = rotate_toward(yaw, jet, 3.0 * dt)
		want_gape = 0.2 + 0.4 * k
		if rng.randf() < 0.5:                         # the air goes in
			var m := _mouth_at()
			var d := Vector2.from_angle(yaw + rng.randf_range(-0.6, 0.6))
			sc.acts.bit("", m + d * 120.0, h.ground(m) + 60.0, -d * 260.0, 20.0, 0.4, 0.5, "vx_gb_krak_shard_3")
		return
	var passes := 1 if h.tier() < 4 else 2
	var n := mini(int(t / (FROST_T + 0.35)), passes - 1)
	var u := t - n * (FROST_T + 0.35)
	var way_ := side * (1.0 if n == 0 else -1.0)
	if n == passes - 1 and u > FROST_T + 0.3:
		_after()
		return
	want_gape = 1.0
	if brain.once("blow%d" % n):
		h.sound("krak_roar", -3.0)
		h.sound("krak_whoosh", 2.0)
	jet = jet_mid + way_ * lerpf(-FROST_A, FROST_A, smoothstep(0.0, 1.0, u / FROST_T))
	yaw = jet
	if u > FROST_T:
		if brain.once("turn%d" % n):
			h.sound("giant_tell", 1.0)
		return
	var m := _mouth_at()
	var a := jet
	_hit("frost%d_%d" % [n, brain.si], func(q):
		var d: Vector2 = q - m
		return d.length() < FROST_L and (absf(angle_difference(d.angle(), a)) < FROST_W or absf((d as Vector2).cross(Vector2.from_angle(a))) < 20.0 and d.dot(Vector2.from_angle(a)) > 0.0), bite() * 0.6, m, 24.0)
	h.quake(0.3, m, 600.0)
	for i in range(3):
		var d := Vector2.from_angle(a + rng.randf_range(-FROST_W, FROST_W))
		var q := m + d * rng.randf_range(20.0, FROST_L * 0.8)
		sc.acts.bit("", q, h.ground(q) + rng.randf_range(6.0, 50.0), d * rng.randf_range(340.0, 560.0), rng.randf_range(0.0, 60.0), 0.4, rng.randf_range(0.4, 1.0), "vx_gb_krak_shard_%d" % (rng.randi() % 4))
	if brain.once("f%d" % int(t * 24.0)):
		var d := Vector2.from_angle(a)
		for i in range(4):
			var q := m + d * FROST_L * (0.2 + 0.25 * i) + d.orthogonal() * rng.randf_range(-18, 18)
			lake.freeze(q, 26.0 + 14.0 * i)
			if rng.randf() < 0.55:                    # ragged drifts, never neat rows
				h.dust(q + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 34.0), 2.0, (0.45 + 0.3 * i) * rng.randf_range(0.6, 1.25), 8.0)

func _mouth_at() -> Vector2:
	var m := Body.head_at(_o(), Vector3(30, 0, -6))
	return Vector2(m.x, m.y)

func _spit(n: int):
	h.sound("krak_spit", 0.0)
	var m := Body.head_at(_o(), Vector3(30, 0, -6))
	for i in range(n):
		var at := _lead(0.6) + (Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(70.0, 120.0))
		fly.append({"a": m, "id": _new("fly"), "p": h.inside(at, 20.0), "t": -0.10 * i, "kind": "ink", "r": rng.randf() * TAU, "done": false})

func _fly_step(dt: float):
	for x in fly:
		x.t = float(x.t) + dt
		if float(x.t) >= FLY and not x.done:
			x.done = true
			var ink: bool = x.kind == "ink"
			_round(x.id, x.p, 40.0 if ink else 48.0, bite() * (0.4 if ink else 0.5))
			h.quake(0.35 if ink else 0.75, x.p, 340.0)
			h.sound("krak_splash" if ink else "krak_slam", -4.0 if ink else -1.0)
			_debris(x.p, 5 if ink else 14, 0.8 if ink else 1.1)
			h.dust(x.p, 4.0, 1.1, 14.0)
			if ink:
				_blot(x.p, 1.5)
				lake.crack(x.p, 84.0, 0.6)
				if lake.on(x.p):
					lake.open(x.p, 24.0, false)
			else:
				var s: Dictionary = h.rock(x.p)
				if s.is_empty():
					lake.open(x.p, 37.0)
					lake.splash(x.p, 0.9, true)
				elif h.phase == "fight":                 # old ice stands a few of these
					s.hits = int(s.get("hits", 0)) + 1
					s.shake = 0.6
					if int(s.hits) % 3 == 0:
						_hit_floe(s)
				lake.crack(x.p, 110.0, 0.7)
	fly = fly.filter(func(x): return not x.done)

## A ring starts out through the ice, from r on to far.
func _ring_out(at: Vector2, r: float, far: float):
	waves.append({"p": at, "r": r, "far": far, "id": _new("ring")})
	h.sound("giant_wave", -4.0)
	lake.wave(at, 1.0)

## Roll through it, or be a long way off, or on old thick ice.
func _waves_step(dt: float):
	for x in waves:
		var was: float = x.r
		var now := was + WAVE * dt
		x.r = now
		var c: Vector2 = x.p
		var far: float = x.far
		_hit(x.id, func(q): return q.distance_to(c) > was - 8.0 and q.distance_to(c) < minf(now + 8.0, far) and h.rock(q).is_empty(), bite() * 0.42, c, 44.0)
		var n := int(now / 20.0)
		for i in range(n):
			if rng.randf() < 0.10:
				var q: Vector2 = c + Vector2.from_angle(TAU * (i + rng.randf()) / n) * now
				if sc.visible_at(q, 20.0):
					sc.acts.bit("", q, h.ground(q) + 4.0, (q - c).normalized() * 50.0, rng.randf_range(60.0, 140.0) * (1.0 - now / far * 0.5), 0.5, rng.randf_range(0.4, 0.9), "vx_gb_krak_shard_%d" % (rng.randi() % 4))
	waves = waves.filter(func(x): return float(x.r) < float(x.far))

# ------------------------------------------------------------- it runs

func _run():
	brain.stop()
	brain.recent = []
	cues = []
	move = ""
	if shown:
		lake.splash(p, 1.4)
	h.fled("run")
	h.refilled = false
	_to("run")
	var c: Vector2 = h.field.get_center()
	var x: float = h.field.size.x * (0.30 if sc.player.p.x < c.x else -0.30)
	way = [lake.inside(c + Vector2(x, 60.0)), h.lair]
	for a in arms:
		if a.st not in ["under", "gone", "cut"]:
			_sink(a)
	h.sound("krak_hurt", 2.0)
	sc.g.notify("It has had enough and gone deep. Reload, take the second box at the camp, and follow its light", Color("#8fe07a"))

func _st_run(dt: float):
	shown = false
	glow = lerpf(glow, 1.0 + 0.4 * sin(sc.t * 5.0), dt * 4.0)
	deep = lerpf(deep, 0.2, dt * 2.0)
	var far: float = p.distance_to(sc.player.p)
	var d := _swim(dt, way[0], 200.0 if far < 540.0 else 70.0, 1.8)
	if blots.is_empty() or (blots[-1].p as Vector2).distance_to(p) > 58.0:
		_blot(p + Vector2(rng.randf_range(-20, 20), rng.randf_range(-12, 12)), 0.9)
		lake.crack(p, 60.0, 0.4)
	if d < 50.0:
		if way.size() > 1:
			way.pop_front()
		elif far < 430.0:
			_haul()
		elif t > 40.0:                                 # you're taking your time: it comes looking
			way = [lake.inside(sc.player.p, 160.0)]

# ------------------------------------------------------------------- at bay

func _haul():
	h.to("last")
	_to("haul")
	yaw = (sc.player.p - p).angle()
	lake.crack(p, 200.0, 1.0)
	h.sound("krak_groan", 2.0)
	trail = []
	reel = 0.0

## Its whole length up out of the lake, an arm at a time.
func _st_haul(dt: float):
	var f := fwd()
	var g: float = h.site_z(p)
	h.quake(0.4, p, 900.0)
	if t < 1.0:
		glow = lerpf(glow, 1.5, dt * 3.0)
		return
	if not struck:
		struck = true
		out = {"p": p, "f": f}
		_break_out(p, 84.0, 1.8)
		_round(_new(), p, 100.0, bite() * 0.5)
		h.sound("krak_burst", 3.0)
		_hands()
	shown = true
	var k := smoothstep(1.0, 3.4, t)
	var pull := absf(sin((t - 1.0) * PI / 0.8))
	var at: Vector2 = (out.p as Vector2) + f * lerpf(0.0, 250.0, k)
	p = at
	hp3 = Vector3(at.x, at.y, g + lerpf(-70.0, 62.0, smoothstep(1.0, 1.7, t)) + 16.0 * pull)
	look = Vector3(f.x, f.y, 0.25 - 0.3 * k).normalized()
	want_gape = 0.5 + 0.5 * pull
	frown = 1.0
	push = pull
	_drag_body()
	if t > 3.5:
		h.sound("krak_roar", 3.0)
		_rest(1.4)

## The two arms it has left to drag itself with.
func _hands():
	arms = arms.filter(func(a): return not a.has("hand"))
	for s in [-1.0, 1.0]:
		var a := _guest()
		a.hand = s
		a.big = 0.78
		a.short = true
		_put(a, "hand")

## Out on the ice again, in front of its lair, as you left it.
func _at_bay():
	var f: Vector2 = (sc.player.p - Vector2(h.lair)).normalized()
	yaw = f.angle()
	p = h.lair + f * 90.0
	out = {"p": lake.inside(h.lair - f * 170.0), "f": f, "far": 0.0}
	lake.open(out.p, 84.0)
	hp3 = Vector3(p.x, p.y, h.site_z(p) + 60.0)
	look = Vector3(f.x, f.y, -0.05).normalized()
	shown = true
	trail = []
	var l: float = p.distance_to(out.p)
	for i in range(int(l / 14.0)):
		trail.append(p.lerp(out.p, (i + 1) * 14.0 / l))
	_hands()

## Its body follows where its head has been.
func _drag_body():
	var q := Vector2(hp3.x, hp3.y)
	if trail.is_empty():
		trail = [q - fwd() * 40.0]
	if q.distance_to(trail[0]) > 14.0:
		trail.push_front(q)
		if trail.size() > 46:
			trail.pop_back()
	var g: float = h.site_z(q)
	body = []
	var hole: Vector2 = out.p
	var gone := 0.0
	var was := q
	var want := 92.0
	for x in trail:
		gone += was.distance_to(x)
		was = x
		if gone >= want and body.size() < 5:
			want += 84.0
			body.append(Vector3(x.x, x.y, h.ground(x) + 38.0 - 5.0 * body.size() + 5.0 * push * sin(body.size() * 1.4)))
	if body.size() < 5:                               # what hasn't come out yet hangs in the hole
		var f: Vector2 = out.f
		for i in range(5 - body.size()):
			var z := -40.0 - 150.0 * i
			body.append(Vector3(hole.x - f.x * 30.0, hole.y - f.y * 30.0, g + z))

func _crawl(dt: float, pace: float):
	push = pow(maxf(0.0, sin(sc.t * 3.6)), 1.4)
	var you: Vector2 = sc.player.p
	yaw = rotate_toward(yaw, (you - p).angle(), 0.95 * dt)
	speed = pace * push
	var q: Vector2 = h.inside(p + fwd() * speed * dt, 70.0)
	p = q
	if rng.randf() < 0.3 * push:
		h.dust(p + fwd().orthogonal() * rng.randf_range(-60, 60) - fwd() * 20.0, 3.0, rng.randf_range(0.5, 0.9), 8.0)
	if blots.is_empty() or (blots[-1].p as Vector2).distance_to(p) > 60.0:
		_blot(p, 1.2)
		lake.crack(p, 90.0, 0.55)

func _head_low(dt: float, z: float, tl: float, quick := 6.0):
	var f := fwd()
	var g: float = h.ground(p)
	hp3 = Vector3(p.x, p.y, lerpf(hp3.z, g + z, minf(1.0, dt * quick)))
	look = look.lerp(Vector3(f.x, f.y, tl).normalized(), minf(1.0, dt * quick)).normalized()
	_drag_body()

const CRAWL := [66.0, 74.0, 84.0]
func _drag_on(dt: float, pace: float):
	want_gape = 0.3
	want_shut = 0.0
	frown = 0.9
	reach = 0.4 + 0.4 * push
	roll = lerpf(roll, 0.05 * sin(sc.t * 3.6), dt * 4.0)
	_crawl(dt, pace)
	_head_low(dt, 56.0 + 10.0 * push, -0.08 + 0.12 * push)

## Between two orders it drags itself after you.
func _st_last(dt: float):
	_drag_on(dt, h.by_tier(CRAWL))
	cd -= dt
	if not sc.dead and cd <= 0.0 and not _lets_you():
		_next()

## Near enough, and facing you.
func _close_bay(dt: float):
	var q: Array = NEAR[move]
	var you: Vector2 = sc.player.p
	var d := p.distance_to(you)
	_drag_on(dt, h.by_tier(CRAWL) * (2.4 if d > float(q[0]) else 0.15))
	yaw = rotate_toward(yaw, (you - p).angle(), 1.1 * dt)
	if _lets_you():
		t = minf(t, 0.2)
	if t > 0.3 and d < float(q[0]) and absf(angle_difference(yaw, (you - p).angle())) < float(q[1]) or t > 3.0:
		match move:
			"slaps":
				_slaps()
			"crush":
				_begin("crush", warn() + 0.25, "krak_rise", 1.0)
				hit_p = _crush_at()
			_:
				_do_head()

func _snap_at() -> Vector2:
	return p + fwd() * 205.0

## Its beak: drawn back, then all of it at once.
func _st_snap(dt: float):
	var bay: bool = h.phase == "last"
	if t < 0.0:
		var k := _drawn()
		_tell()
		if k < 0.55 or hold > 0.0 and t < -0.36:
			yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 2.2 * dt)
		if bay and k < 1.0:
			p -= fwd() * 26.0 * dt
		want_gape = 0.35 + 0.65 * k
		_head(dt, 126.0 + (6.0 * sin(t * 21.0) if hold > 0.0 and k >= 1.0 else 0.0), 0.10 if bay else -0.15, 6.0, -46.0 * k)
		reach = 0.1
		return
	if t < 0.20:
		if bay:
			p = h.inside(p + fwd() * 640.0 * dt, 60.0)
		_head(dt, 53.0 if bay else 44.0, -0.1, 19.0, 122.0)
		reach = 1.0
		return
	if not struck:
		struck = true
		want_gape = 0.0
		gape = 0.1
		var at := p + fwd() * 74.0 if bay else _snap_at()
		_round(_new(), at, 68.0, bite() * 0.9, 50.0)
		h.quake(0.9, at, 600.0)
		h.sound("giant_bite", 1.0)
		h.sound("krak_slam", -5.0)
		_debris(at, 10)
		lake.crack(at, 110.0, 0.6)
		if lake.on(at) and h.rock(at).is_empty() and bay:
			lake.open(at + fwd() * 26.0, 34.0)
	_head(dt, 50.0, -0.1, 12.0, 112.0)
	if t > 0.65:
		_after()

## Spent: the best time there is.
func _st_pant(dt: float):
	push = 0.0
	wane -= dt
	var b := sin(t * 5.0)
	_head_low(dt, 40.0 + 3.0 * b, -0.05 + 0.03 * b, 5.0)
	want_gape = 0.3 + 0.15 * b
	want_shut = 0.0
	frown = 0.1
	reach = 0.7 + 0.2 * b
	if reel > 0.0:
		want_gape = 0.5 + 0.2 * sin(sc.t * 9.0)
		want_shut = 0.45
		roll = 0.28 * sin(sc.t * 4.0)
	else:
		roll = lerpf(roll, 0.12 * sin(t * 1.7), minf(1.0, dt * 3.0))
	if wane <= 0.0:
		reel = 0.0
		_rest()

func _hand(s: float) -> Dictionary:
	for a in arms:
		if a.st in ["hand", "hrear", "hslam"] and float(a.hand) == s:
			return a
	return {}

## One comes down, then the other, then both.
func _slaps():
	_to("slap")
	h.sound("krak_groan", 0.0)
	side = 1.0 if rng.randf() < 0.5 else -1.0
	windup = warn()
	cues = []
	for i in range(3):
		var s: float = side if i != 1 else -side
		cues.append([float(SLAPS[i]) + 0.05, _slap_one.bind(s, i)])
		if i == 2:
			cues.append([float(SLAPS[i]) + 0.05, _slap_one.bind(-s, i + 1)])

func _slap_one(s: float, i: int):
	var a := _hand(s)
	if a.is_empty():
		return
	a.bear = (sc.player.p - _shoulder(a)).angle() - (0.16 * s if i > 1 else 0.0)
	a.off = -0.16 * s if i > 1 else 0.0
	_put(a, "hrear")
	a.id = _new("arm")
	a.w = warn() * 0.9
	a.t = -a.w
	h.sound("krak_rise", -4.0)

func _st_slap(dt: float):
	push = 0.0
	want_gape = 0.4
	_head_low(dt, 60.0, 0.0)
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 0.5 * dt)
	while not cues.is_empty() and t >= float(cues[0][0]):
		(cues.pop_front()[1] as Callable).call()
	if cues.is_empty() and t > 0.4 and not arms.any(func(a): return a.st in ["hrear", "hslam"]):
		_after()

const CRUSH_T := 0.34
func _crush_at() -> Vector2:
	return h.inside(p + (sc.player.p - p).limit_length(190.0), 90.0)

## Up as high as it still can, and down on you with all it weighs.
func _st_crush(dt: float):
	push = 0.0
	var f := fwd()
	_tell()
	var on := smoothstep(-windup, -0.1, t)
	if t < 0.0:
		if t < -0.42:
			hit_p = _crush_at()
			yaw = rotate_toward(yaw, (hit_p - p).angle() if hit_p.distance_to(p) > 20.0 else yaw, 2.0 * dt)
		_head_low(dt, 60.0 + 165.0 * on, 0.55 * on, 6.0)
		roll = 0.08 * sin(t * 13.0) * on
		want_gape = 0.2 + 0.8 * on
		reach = 0.4 + 0.5 * on
		return
	if t < CRUSH_T:
		var u := t / CRUSH_T
		var to := hit_p - f * 34.0
		p = h.inside(p.lerp(to, minf(1.0, dt / maxf(CRUSH_T - t, dt))), 70.0)
		hp3 = Vector3(p.x, p.y, h.ground(p) + lerpf(225.0, 44.0, ease(u, 2.2)))
		look = look.lerp(Vector3(f.x, f.y, lerpf(0.5, -0.5, u)).normalized(), minf(1.0, dt * 14.0)).normalized()
		_drag_body()
		return
	if not struck:
		struck = true
		_round(_new(), hit_p, CRUSH_R, bite(), 60.0)
		_ring_out(hit_p, CRUSH_R - 6.0, WAVE_R + 60.0)
		h.quake(1.6, hit_p, 1100.0)
		h.sound("krak_slam", 4.0)
		h.sound("krak_burst", 0.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.09)
		_debris(hit_p, 26, 1.3)
		lake.crack(hit_p, 230.0, 0.9)
		for i in range(12):
			h.dust(hit_p + Vector2.from_angle(TAU * i / 12.0) * 105.0, 4.0, rng.randf_range(0.9, 1.5), 16.0)
		for i in range(4):
			var q := hit_p + Vector2.from_angle(f.angle() + 0.9 + 1.5 * i) * 118.0
			if lake.on(q) and h.rock(q).is_empty():
				lake.open(q, 26.0)
	_head_low(dt, 40.0, -0.1, 12.0)
	roll = lerpf(roll, 0.0, minf(1.0, dt * 5.0))
	want_gape = 0.3
	if t > CRUSH_T + 0.9:
		_after()

func _shoulder(a: Dictionary) -> Vector2:
	var f := fwd()
	return Vector2(hp3.x, hp3.y) - f * 78.0 + f.orthogonal() * 62.0 * float(a.get("hand", 1.0))

## The two arms it drags itself with, one after the other.
func _arm_hand(a: Dictionary, dt: float):
	var s: float = a.hand
	a.p = _shoulder(a)
	var up := clampf((hp3.z - h.site_z(p) - 90.0) / 130.0, 0.0, 1.0) if st == "crush" else 0.0      # flung wide as it rears
	a.z = lerpf(a.z, 26.0 + 60.0 * up, minf(1.0, dt * 6.0))
	var u := sin(sc.t * 3.6 + (0.5 if s > 0.0 else 0.0)) * (1.0 if push > 0.0 else 0.0)
	a.bear = lerp_angle(a.bear, yaw + s * lerpf(1.55, 0.95, 0.5 + 0.5 * u), minf(1.0, dt * 6.0))
	_ease(a, dt, "grip", 6.0, "up", 0.8 * up)
	_twist(a, dt, [0.0, -0.45 * s, -1.0 * s], 5.0)
	a.rest = lerpf(a.rest, 0.95 * (1.0 - up), dt * 5.0)
	a.wave = 0.12 + 0.4 * up

func _arm_hrear(a: Dictionary, dt: float):
	a.p = _shoulder(a)
	a.rest = move_toward(a.rest, 0.0, dt * 4.0)
	_ease(a, dt, "rear", 7.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 6.0)
	_arm_tell(a)
	if a.t < -float(a.w) * 0.42:
		a.bear = rotate_toward(a.bear, (_lead(0.2) - a.p).angle() + float(a.off), 2.6 * dt)
	if a.t >= 0.0:
		_put(a, "hslam")

func _arm_hslam(a: Dictionary, dt: float):
	if not a.done:
		var k := clampf(a.t / 0.19, 0.0, 1.0)
		_ease(a, dt, "slam", 24.0, "flat", smoothstep(0.35, 1.0, k))
		a.rest = smoothstep(0.6, 1.0, k)
		a.wave = 0.0
		if k >= 1.0:
			a.done = true
			var e := _slam_end(a)
			var from: Vector2 = a.p
			var f: Vector2 = (e - from).normalized()
			_hit(a.id, func(q): return Geometry2D.get_closest_point_to_segment(q, from, e).distance_to(q) < SLAM_R, bite() * 0.7, Geometry2D.get_closest_point_to_segment(sc.player.p, from, e))
			h.sound("krak_slam", 0.0)
			h.quake(0.8, a.p.lerp(e, 0.6), 520.0)
			if h.rock(e).is_empty():
				lake.open_line(a.p + f * 150.0, a.p + f * (arm_reach - 40.0), 20.0)
			for i in range(5):
				_debris(a.p.lerp(e, 0.35 + i * 0.13), 2, 0.8)
		return
	_ease(a, dt, "flat", 8.0)
	a.rest = 1.0
	if a.t > 0.5:
		_put(a, "hand")

# --------------------------------------------------------------- the pose

func _o() -> Dictionary:
	return {"head": hp3, "look": look, "roll": roll}

func _pose():
	o = {}
	if not shown:
		mouth = Vector2.INF
		return
	var lost := {}
	for k in broken_parts():
		lost[k] = true
	var you: Vector2 = sc.player.p
	o = {"head": hp3, "look": look, "roll": roll, "open": gape, "shut": shut, "aim": Vector3(you.x, you.y, h.ground(you) + 24.0), "lost": lost, "body": body, "frown": frown,
		"flap": 0.12 * sin(sc.t * 2.2) + (0.35 * push if h.phase == "last" else 0.0), "glow": 0.0 if st == "dead" else clampf(glow, 0.0, 1.2) * (1.0 - shut * 0.8), "flash": flash * 0.24, "ground": h.ground, "order": hp3.y - 4.0}
	o.arms = [] if hp3.z < h.site_z(p) - 20.0 else Body.feelers(o, sc.t, reach) if st != "dead" else Body.feelers(o, 0.6, 0.9)
	var m := Body.head_at(o, Vector3(27, 0, -7))
	mouth = Vector2(m.x, m.y - (m.z - h.ground(Vector2(m.x, m.y)) - sc.GUN_H) * sc.vox.view_tan)

## What the ice shows of it.
func _under():
	lake.under = []
	lake.eyes = []
	if st in ["none", "dead", "dying"] and h.phase not in ["signs", "bait"]:
		return
	var f := fwd()
	var side := f.orthogonal()
	if not shown:
		var k := lerpf(1.0, 0.72, deep)
		var was := p + f * 26.0 * k
		for i in range(5):                             # head, and the long body behind, swaying
			var q := p - f * (30.0 + i * 52.0) * k + side * sin(sc.t * 2.6 - i * 0.9) * (3.0 + 6.0 * i) * clampf(speed / 120.0, 0.25, 1.0)
			lake.under.append([was, q, [44.0, 47.0, 42.0, 30.0, 13.0][i] * k])
			was = q
		for s in [-1.0, 1.0]:
			var q: Vector2 = p - f * 190.0 * k + side * s * 12.0
			lake.under.append([q, q - f * 26.0 + side * s * (52.0 + 14.0 * sin(sc.t * 5.0)) * k, 12.0 * k])
			if s < 0.0 or not broken("eye"):
				lake.eyes.append([p + f * 16.0 * k + side * s * 36.0 * k, glow, lerpf(34.0, 25.0, deep)])

# -------------------------------------------------------------- being hit

func _spot(q: Vector3, key: String, r: float, a = null):
	var gz: float = h.ground(Vector2(q.x, q.y))
	if q.z < h.site_z(Vector2(q.x, q.y)) - 12.0:
		return
	spots.append([Vector2(q.x, q.y - (q.z - gz - sc.GUN_H) * sc.vox.view_tan), key, q, r, a])

func _aim_points():
	spots = []
	for a in arms:
		if a.st in ["under", "gone", "mark", "cut"]:
			continue
		for i in range(1, a.line.size(), 2):
			var q: Array = a.line[i]
			_spot(q[0], "arm", 25.0 * float(q[3]), a)
	if not shown or o.is_empty():
		return
	for s in [-1.0, 1.0]:
		var e := Body.head_at(o, Body.EYE * Vector3(1.15, s * 1.1, 1.1))
		_spot(e, "eyeR" if s > 0.0 else "eyeL", 25.0)
	_spot(Body.head_at(o, Vector3(4, 0, 4)), "head", 46.0)
	_spot(Body.head_at(o, Vector3(24, 0, -4)), "head", 30.0)
	var line := Body.Line.curve([hp3, hp3 - look * 90.0] + body, 6)
	var row := Body.Line.places(line, 60.0, 42.0, 5)
	for i in range(row.size()):
		_spot(row[i][0], "crown" if i < 3 else "fins", 44.0 if i < 3 else 34.0)

## How much of a round gets through there.
func soft(key: String, a = null) -> float:
	if h.phase == "wake" or st in ["surface", "haul"]:
		return 0.05
	if key == "arm":
		if a.get("hand", 0.0) != 0.0:
			return 0.45 if a.st == "hslam" and a.done else 0.2
		return 1.35 if a.st in ["spent", "stuck"] else 0.5 if a.st in ["flat", "lift"] else 0.22
	var down: bool = st in HEADS
	match key:
		"eyeL", "eyeR":
			if key == "eyeR" and broken("eye"):
				return 0.7 if down else 0.4
			return (1.15 if down else 0.6) * (1.0 - 0.6 * shut)
		"mouth":
			return 1.1
		"head":
			return 0.85 if down else 0.22
		"crown":
			return (0.9 if broken("crown") else 0.45) * (1.0 if down else 0.45)
		"fins":
			return (0.7 if broken("fins") else 0.45) * (1.0 if down else 0.6)
	return 0.2

func _in_way(a: Vector2, b: Vector2, from: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	if mouth != Vector2.INF and gape > 0.55 and Geometry2D.get_closest_point_to_segment(mouth, a, b).distance_to(mouth) < 24.0:
		return [mouth, "mouth", hp3, 24.0, null]
	for x in spots:
		if skip.has(x[1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(x[0], a, b)
		if c.distance_to(x[0]) < float(x[3]):
			var d: float = (x[0] as Vector2).distance_to(from) - (60.0 if str(x[1]).begins_with("eye") else 0.0)
			if d < best:
				best = d
				at = x
	return at

func shot(b: Dictionary, q: Vector2):
	var x := _in_way(b.p, q, b.p, b.get("wild", []))
	if x.is_empty():
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var c: Vector2 = Geometry2D.get_closest_point_to_segment(x[0], b.p, q)
	var k := _strike(x, float(b.dmg) * (brain.bonus() if bool(b.get("player", true)) else 1.0))
	if k > 0.3:
		sc.acts.splash(c - dir * 10.0, dir.angle(), sc.GUN_H)
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_ember", 0.6)
	else:
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_spark", 0.5)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [x[1]]
	else:
		b.life = -1.0

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _in_way(a, b, a).is_empty()

func _strike(x: Array, dmg: float) -> float:
	var key: String = x[1]
	var pk: String = {"eyeL": "eye", "eyeR": "eye", "head": "", "mouth": "eye"}.get(key, key)
	var k: float = brain.worth(pk, soft(key, x[4])) if key != "arm" else brain.worth("arms" if not x[4].guest else "", soft(key, x[4]))
	if k > 0.4:
		sc.feel.mark("hit")
	if key == "arm":
		var a: Dictionary = x[4]
		a.flash = 0.8 if k > 0.4 else 0.35
		var real := minf(dmg * k, maxf(0.0, float(a.hp)))
		a.hp = float(a.hp) - dmg * k
		if a.guest:
			if changed:
				_wound(dmg * k * (0.6 if not a.has("hand") else 0.5))
			if a.hp <= 0.0 and not a.has("hand"):
				_cut(a)
		else:
			_wound(real)
			if a.hp <= 0.0:
				_cut(a)
		return k
	_wound(dmg * k)
	flash = maxf(flash, 0.5 if k > 0.4 else 0.25)
	if pk != "" and not broken(pk) and st != "dying":
		part[pk] = float(part[pk]) - dmg * maxf(k, 0.16) * (0.6 if pk == "eye" and h.phase != "last" else 1.0)
		if broken(pk):
			_break(pk)
	if key.begins_with("eye") and st in ["last", "close"]:        # it flinches, and shuts them a moment
		shut = maxf(shut, 0.30)
	return k

func _wound(dmg: float):
	if st in ["dying", "dead"]:
		return
	if h.phase == "fight" and changed and hp - dmg <= top * FLEE:      # one part of the fight never runs into the next
		dmg = maxf(0.0, hp - top * FLEE)
		if st in OPENS:
			wane = minf(wane, 0.5)
	if h.phase == "run":
		return
	hp -= dmg
	if hp <= 0.0:
		_die()

func _break(key: String):
	h.sound("giant_crack", 2.0)
	h.sound("krak_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if x[1] == key or key == "eye" and x[1] == "eyeR":
			var at: Vector3 = x[2]
			for i in range(6):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.6, 1.2), "vx_gb_krak_hook" if key == "crown" and i % 2 else "vx_act_ember")
	sc.g.notify(str({"crown": "Its crown of bone is broken: no more false starts, and it lies longer when it's out on the ice", "fins": "Its fins are torn: slower now, and it can't throw itself at you", "eye": "One eye is out: it can't spit straight any more, nor wait for you"}[key]), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)
	if h.phase == "last" and st != "haul" and hp > 0.0 or shown and st in ["spit", "frost", "snap"]:
		_reels(2.6 * h.by_tier(OPEN))

## All that glowed is broken: down it goes, if it is up here.
func topple():
	if st in OPENS:
		wane = brain.long(wane)
	elif changed and (h.phase == "last" and st != "haul" or shown and st in ["spit", "frost", "snap"]):
		_reels(0.0)

## Hurt where it counts: whatever it was at is over.
func _reels(l: float):
	if st in ["dying", "dead", "lie", "slide", "run", "haul"]:
		return
	brain.stop()
	cues = []
	for a in arms:
		if a.st in ["hrear", "hslam"]:
			_put(a, "hand")
	if not st in HEADS:
		_open("pant" if h.phase == "last" else "slump")
		wane = wane if brain.down else 0.0
	wane = maxf(wane, l)
	reel = l

func swing(r: float, arc: float, dmg: float) -> bool:
	for x in spots:
		var c: Vector3 = x[2]
		var d := Vector2(c.x, c.y) - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) and c.z - h.ground(Vector2(c.x, c.y)) < 80.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			_strike(x, dmg * brain.bonus())
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + float(x[3]) * 0.7 and c.z - h.ground(Vector2(c.x, c.y)) < 100.0:
			var id: String = str(x[1]) + (str(x[4].i) if x[4] != null else "")
			if not best.has(id) or gd < float(best[id][0]):
				best[id] = [gd, x]
	for id in best:
		_strike(best[id][1], dmg * (1.0 - 0.5 * clampf(float(best[id][0]) / (r + 30.0), 0.0, 1.0)) * (0.7 if id.begins_with("eye") else 0.9))
	lake.crack(at, r, 0.5)

## A grenade that crosses its open beak goes down.
func _gulp(dt: float):
	if gulp > 0.0:
		gulp -= dt
		if gulp <= 0.0:
			h.sound("explode", 0.0)
			h.sound("krak_hurt", 2.0)
			h.quake(1.0, sc.player.p, 900.0)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.14)
			for i in range(8):
				sc.acts.smoke(Vector2(hp3.x, hp3.y) + Vector2.from_angle(rng.randf() * TAU) * 30.0, hp3.z, 1.5)
			for i in range(12):
				sc.acts.bit("", Vector2(hp3.x, hp3.y), hp3.z, fwd().rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(60.0, 220.0), rng.randf_range(-20.0, 120.0), 1.1, rng.randf_range(0.6, 1.2), "vx_act_ember")
			flash = 1.0
			_reels(3.2 * h.by_tier(OPEN))
			_wound(top * 0.05)
		return
	if not shown or gape < 0.35 or mouth == Vector2.INF or not st in ["emerge", "last", "close", "spit", "frost", "snap", "slump", "pant", "slap", "crush"]:
		return
	var vt: float = sc.vox.view_tan
	for nd in sc.nades:
		if not bool(nd.player) or str(nd.kind) != "shock" and str(nd.kind) in sc.Boosts.HARMLESS:
			continue
		var q: Vector2 = nd.p - Vector2(0, (sc.nade_z(nd) - sc.GUN_H) * vt)
		if q.distance_to(mouth) < 42.0 or (nd.p as Vector2).distance_to(Vector2(hp3.x, hp3.y) + fwd() * 60.0) < 44.0:
			sc.nades.erase(nd)
			gulp = 0.55
			want_gape = 0.0
			h.sound("giant_gulp", 0.0)
			return

func _allies():
	if open() < 0.3 or spots.is_empty() or not h.fighting():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var good := spots.filter(func(x): return soft(x[1], x[4]) > 0.4)
		if good.is_empty():
			return
		var x: Array = good[rng.randi() % good.size()]
		var d: Vector2 = (x[0] as Vector2) - a.p
		if d.length() < 430.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

## Whether it is in the way at q, for someone climbing out there.
func blocks(q: Vector2) -> bool:
	for a in arms:
		if a.st not in ["under", "gone", "mark"] and not a.has("hand") and float(a.z) >= -150.0 and q.distance_to(a.p) < 46.0:
			return true
	return shown and q.distance_to(Vector2(hp3.x, hp3.y)) < 120.0

## You can't walk through it.
func _push():
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down):
			continue
		for a in arms:
			if a.st in ["under", "gone", "mark"] or a.has("hand") or float(a.z) < -150.0:
				continue
			var d: Vector2 = who.p - a.p
			if d.length() < 38.0:
				who.p = _shift(who.p, a.p + (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * 38.0)
		if not shown or hp3.z - h.site_z(p) > 100.0 and st in ["lie", "crush", "slide"]:
			continue
		var a0 := Vector2(hp3.x, hp3.y) + Vector2(look.x, look.y) * 40.0
		var a1 := Vector2(hp3.x, hp3.y) - Vector2(look.x, look.y) * 60.0
		var all: Array = [[a0, a1, 66.0]]
		if (h.phase == "last" or st in ["lie", "dead", "beach", "slump", "stun"]) and body.size() > 2:
			var was := a1
			for i in range(mini(3, body.size())):
				if body[i].z < h.site_z(p) - 4.0:
					break
				var q := Vector2(body[i].x, body[i].y)
				all.append([was, q, 50.0 - 9.0 * i])
				was = q
		for x in all:
			var c := Geometry2D.get_closest_point_to_segment(who.p, x[0], x[1])
			var d: Vector2 = who.p - c
			if d.length() < float(x[2]):
				who.p = _shift(who.p, c + (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * float(x[2]))

## Aside, though never into the water, nor against someone swimming out of it.
func _shift(from: Vector2, to: Vector2) -> Vector2:
	if lake.hole(from) or lake.hole(from + (to - from).limit_length(9.0)):
		return from
	return sc._move(from, (to - from).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- its end

func _die():
	hp = 0.0
	fly = []
	waves = []
	cues = []
	brain.stop()
	reel = 0.0
	_to("dying")
	if not shown:
		out = {"p": p, "f": fwd()}
		shown = true
	for a in arms:
		if a.st not in ["under", "gone", "cut"]:
			_put(a, "limp")
	h.sound("krak_death", 3.0)
	h.quake(1.2, sc.player.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.3)

func _arm_limp(a: Dictionary, dt: float):
	if a.has("hand"):
		a.p = _shoulder(a)
	if a.t < 2.2:
		a.wave = 1.6
		a.rest = move_toward(a.rest, 0.0, dt * 2.0)
		_ease(a, dt, "rear", 4.0)
	else:
		a.wave = lerpf(a.wave, 0.0, dt * 3.0)
		_ease(a, dt, "grip" if a.has("hand") else "flat", 5.0)
		a.rest = move_toward(a.rest, 1.0, dt * 2.5)
		_twist(a, dt, [0.0, 0.3, 0.8], 2.0)

## Up as far as it can still go, and over on its side; its lights go out.
func _st_dying(dt: float):
	var f := fwd()
	var g: float = h.ground(p)
	push = 0.0
	if t < 2.2:
		hp3 = hp3.lerp(Vector3(p.x, p.y, g + 118.0), minf(1.0, dt * 3.0))
		look = look.lerp(Vector3(f.x, f.y, 0.75).rotated(Vector3(0, 0, 1), 0.5 * sin(t * 8.0)).normalized(), minf(1.0, dt * 6.0)).normalized()
		roll = 0.35 * sin(t * 7.0)
		want_gape = 1.0
		want_shut = 0.0
		reach = 0.5 + 0.5 * sin(t * 11.0)
		glow = 1.2 + 0.4 * sin(t * 21.0)
		h.quake(0.4, p, 900.0)
	else:
		var u := clampf((t - 2.2) / 0.55, 0.0, 1.0)
		hp3 = Vector3(p.x, p.y, g + lerpf(118.0, 36.0, ease(u, 2.4)))
		look = look.lerp(Vector3(f.x, f.y, -0.05).normalized(), minf(1.0, dt * 9.0)).normalized()
		roll = lerpf(roll, 0.42, minf(1.0, dt * 6.0))
		want_gape = 0.30
		want_shut = 0.95 * smoothstep(3.0, 4.6, t)
		reach = 0.9
		glow = 1.0 * (1.0 - smoothstep(3.0, 4.8, t))
		if u >= 1.0 and not told.has("down"):
			told["down"] = true
			h.quake(1.6, sc.player.p, 1200.0)
			h.sound("krak_slam", 4.0)
			for i in range(14):
				h.dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 130.0), 4.0, rng.randf_range(0.9, 1.6), 18.0)
			lake.crack(p, 240.0, 0.9)
	_drag_body()
	if t > 5.2:
		_lie_dead()
		h.killed()

func _lie_dead():
	st = "dead"
	t = 0.0
	taken = bool(h.terms.get("taken", false))
	if h.terms.has("lie"):
		var q: Array = h.terms.lie
		p = Vector2(float(q[0]), float(q[1]))
		yaw = float(q[2])
		for k in h.terms.get("broken", []):
			part[k] = 0.0
	else:
		h.terms.lie = [p.x, p.y, yaw]
		h.terms.broken = broken_parts()
	hp = 0.0
	shown = true
	gape = 0.3
	want_gape = 0.3
	shut = 0.95
	want_shut = 0.95
	roll = 0.42
	reach = 0.9
	glow = 0.0
	var f := fwd()
	look = Vector3(f.x, f.y, -0.05).normalized()
	var g: float = h.ground(p)
	hp3 = Vector3(p.x, p.y, g + 36.0)
	if body.size() < 4 or trail.is_empty():
		out = {"p": p - f * 420.0, "f": f}
		body = []
		var side := f.orthogonal()
		for i in range(5):
			var c := p - f * (92.0 + 84.0 * i) + side * 16.0 * i * (0.4 + 0.3 * i) * 0.5
			body.append(Vector3(c.x, c.y, g + 36.0 - 5.0 * i))
	arms = arms.filter(func(a): return a.st == "limp")
	_pose()

func loot_at() -> Dictionary:
	return {} if st != "dead" or taken else {"p": _reach_spot()}

## Where you can stand at its head: in front of its face, or the nearest place
## to that with ice under it and nothing in the way.
func _reach_spot() -> Vector2:
	var c := Vector2(hp3.x, hp3.y)
	for r in [112.0, 130.0, 150.0]:
		for k in range(13):
			var q: Vector2 = c + fwd().rotated((k + 1) / 2 * 0.24 * (1.0 if k % 2 else -1.0)) * r
			if lake.firm(q, 12.0) and not sc.blocked(q, 7.0):
				return q
	for r in [112.0, 130.0]:                          # open water all round: it skins over by its head
		for k in range(13):
			var q: Vector2 = c + fwd().rotated((k + 1) / 2 * 0.24 * (1.0 if k % 2 else -1.0)) * r
			if lake.on(q) and not sc.blocked(q, 7.0):
				lake.freeze(q, 60.0)
				return q
	return c + fwd() * 112.0

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

# ----------------------------------------------------------------- drawing

func marks() -> Array:
	var out_: Array = []
	for a in arms:
		var k := clampf(1.0 + a.t / maxf(float(a.w), 0.1), 0.0, 1.0)
		match str(a.st):
			"mark":
				out_.append({"p": a.p, "r": PUNCH_R, "k": k, "id": a.id})
			"rear", "hrear", "slam", "hslam":
				if a.st in ["slam", "hslam"]:
					if a.t > 0.2:
						continue
					k = 1.0
				var root: Vector2 = a.p + Vector2.from_angle(a.bear) * 34.0
				out_.append({"p": root, "to": _slam_end(a), "r": SLAM_R - 4.0, "k": k, "id": a.id})
			"wind":
				out_.append({"p": a.p, "r": arm_reach + 6.0, "a0": a.mid - a.side * 1.25, "a1": a.mid + a.side * 1.25, "k": minf(k, 0.99), "way": a.side, "id": a.id})
			"sweep":
				out_.append({"p": a.p, "r": arm_reach + 6.0, "a0": a.bear, "a1": a.mid + a.side * 1.25, "k": 1.0, "way": a.side, "id": a.id})
			"grab":
				if k > 0.45:
					out_.append({"p": a.to, "r": 48.0, "k": 0.25, "id": a.id})
			"raise":
				out_.append({"p": _pound_at(a), "r": POUND_R, "k": k, "id": a.id})
				out_.append({"p": _pound_at(a), "r": WAVE_R, "k": k, "wait": true})
	for x in fly:
		out_.append({"p": x.p, "r": 40.0 if x.kind == "ink" else 48.0, "k": 0.3 + 0.7 * clampf(float(x.t) / FLY, 0.0, 1.0), "id": x.id})
	for x in waves:
		out_.append({"p": x.p, "r": float(x.r), "k": 1.0, "ring": true})
	var on := clampf(1.0 + t / maxf(windup, 0.1), 0.0, 1.0)
	match st:
		"line":
			out_.append({"p": ram.a, "to": ram.b, "r": RAM_R - 6.0, "k": on, "id": move})
		"ram":
			out_.append({"p": p, "to": ram.b, "r": RAM_R - 6.0, "k": 1.0, "id": move})
			if (ram.floe as Dictionary).is_empty():
				out_.append({"p": (ram.b as Vector2) + fwd() * 240.0, "r": LAND_R, "k": float(ram.s) / float(ram.l) * 0.6, "id": "land"})
		"leap":
			out_.append({"p": p, "r": LEAP_R, "k": on, "id": "leap"})
		"lie":
			if t < float(out.up):
				out_.append({"p": _land_at(), "r": LAND_R, "k": 0.6 + 0.4 * t / float(out.up), "id": "land"})
				if out.high > 200.0:
					out_.append({"p": _land_at(), "r": WAVE_R + 30.0, "k": t / float(out.up), "wait": true})
		"emerge":
			if t < 0.0:
				out_.append({"p": p, "r": 78.0, "k": on, "id": "up"})
		"frost":
			var n := mini(int(maxf(t, 0.0) / (FROST_T + 0.35)), 0 if h.tier() < 4 else 1)
			if t - n * (FROST_T + 0.35) < FROST_T:
				var w := side * (1.0 if n == 0 else -1.0)
				out_.append({"p": _mouth_at(), "r": FROST_L, "a0": jet - w * FROST_W, "a1": jet_mid + w * (FROST_A + FROST_W), "k": on if t >= 0.0 else minf(on, 0.99), "way": w, "id": "frost%d" % n})
		"surface":
			if t < 1.5:
				out_.append({"p": p, "r": 96.0, "k": t / 1.5, "id": "surface"})
		"haul":
			if t < 1.0:
				out_.append({"p": p, "r": 100.0, "k": t, "id": "haul"})
		"snap":
			if t < 0.2:
				out_.append({"p": _snap_at() if t < 0.0 or h.phase != "last" else p + fwd() * 74.0, "r": 68.0, "k": on, "id": move})
		"crush":
			if t < CRUSH_T:
				out_.append({"p": hit_p, "r": CRUSH_R, "k": clampf((t + windup) / (windup + CRUSH_T), 0.0, 1.0), "id": "crush"})
				out_.append({"p": hit_p, "r": WAVE_R + 60.0, "k": on, "wait": true})
	return out_

## The rings in the ice, and the reach of the cold.
func fx(ci: CanvasItem, vt: float):
	for x in waves:
		var c: Vector2 = x.p - Vector2(0, h.site_z(x.p) * vt)
		var f := 1.0 - float(x.r) / float(x.far)
		h.after.wave(ci, c, float(x.r), f)
	if st == "frost" and t > 0.0 and gape > 0.5 and mouth != Vector2.INF:
		var m := _mouth_at() - Vector2(0, h.site_z(p) * vt)
		for i in range(4):                             # one inside the other, and none of them still
			var w := FROST_W * (1.25 - 0.27 * i) * (1.0 + 0.10 * sin(sc.t * 23.0 + i * 2.0))
			var pts := PackedVector2Array([mouth])
			for j in range(9):
				pts.append(m + Vector2.from_angle(jet - w + 2.0 * w * j / 8.0) * FROST_L * (0.94 + 0.06 * sin(sc.t * 31.0 + j * 1.9 + i)))
			ci.draw_colored_polygon(pts, Color(0.72, 0.93, 1.0, 0.13 + 0.03 * i))

func draw(v):
	var none := Color(0, 0, 0, 1)
	for x in blots:
		if sc.visible_at(x.p, 30.0) and not lake.hole(x.p):
			v.put("vx_gb_krak_blot", x.p, x.a, float(x.k) * minf(1.0, 0.3 + float(x.t) * 3.0), none, h.ground(x.p), x.p.y - 60.0)
	for x in lips:
		if sc.visible_at(x.p, 110.0):
			v.put("vx_gb_krak_lip", x.p, x.a, float(x.k), none, sc.site_lift(x.p) - 1.5, x.p.y - 46.0 * float(x.k))
	for x in waves:                                    # the ice stands up along a ring
		var f := 1.0 - float(x.r) / float(x.far)
		var n := int(float(x.r) * TAU / 30.0)
		for i in range(n):
			var q: Vector2 = (x.p as Vector2) + Vector2.from_angle(TAU * i / n + float(x.r) * 0.001) * (float(x.r) - 3.0)
			if sc.visible_at(q, 30.0) and h.rock(q).is_empty() and not lake.hole(q):
				v.put("vx_gb_krak_shard_%d" % ((i * 7 + int(float(x.r) / 40.0)) % 4), q, i * 2.4, (1.5 + 0.7 * sin(i * 5.3)) * (0.55 + 0.6 * f), none, h.ground(q) + 3.0 + 7.0 * f * absf(sin(i * 1.7 + float(x.r) * 0.06)), q.y)
	for x in stubs:
		_draw_stub(v, x)
	for a in arms:
		if not a.line.is_empty() and sc.visible_at(a.p, 420.0):
			v.gild = brain.glow("arms") if not a.guest and not a.st in ["cut", "gone"] else 0.0
			Body.draw_arm(v, a.line, {"ground": h.ground, "flash": float(a.flash) * 0.24, "cut": float(a.cut) < 1.0, "order": -80.0 if a.has("hand") else 0.0})
			v.gild = 0.0
			if a.st == "grab" and a.done and a.line.size() > 3:
				var q: Vector3 = a.line[-1][0] + (a.line[-1][1] as Vector3) * 40.0
				v.put("vx_gb_krak_chunk", Vector2(q.x, q.y), a.bear + 0.4, 1.15, none, q.z - 26.0, maxf(a.p.y, q.y) + 2.0)
	for x in fly:
		if float(x.t) < 0.0:
			continue
		var k := float(x.t) / FLY
		var a: Vector3 = x.a
		var q := Vector2(a.x, a.y).lerp(x.p, k)
		var z := lerpf(a.z, h.ground(x.p), k) + sin(k * PI) * 95.0
		if x.kind == "ink":
			for i in range(3):
				var kk := maxf(0.0, k - i * 0.035)
				var qq := Vector2(a.x, a.y).lerp(x.p, kk)
				v.put("vx_gb_krak_shard_%d" % i, qq, float(x.r) + sc.t * 6.0, 1.7 - 0.4 * i, Color(0, 0, 0.35, 1), lerpf(a.z, h.ground(x.p), kk) + sin(kk * PI) * 95.0, x.p.y + 2.0)
			v.add_light(q, z, 70.0, Color(0.33, 0.94, 1.0), 0.8)
		else:
			v.put_limb("vx_gb_krak_chunk", Vector3(q.x, q.y, z), Basis(Vector3(0.3, 1, 0.2).normalized(), sc.t * 5.0) * Basis(Vector3(0, 0, 1), float(x.r)), Vector3(0, 0, 11), 1.15, 0.0, x.p.y + 2.0)
	if shown and not o.is_empty():
		o.ground = h.ground
		o.gild = brain.glows(["crown", "fins", "eye"])
		Body.draw(v, o)

## An arm that has been cut off: it falls, winds about, and slips under.
func _draw_stub(v, x: Dictionary):
	var u: float = x.t
	var fall := smoothstep(0.0, 0.35, u)
	var live := 1.0 - smoothstep(2.0, 7.0, u)
	var out_: Array = []
	var l: Array = x.list
	for i in range(l.size()):
		var q: Array = l[i]
		var k := float(i) / l.size()
		var at: Vector3 = q[0]
		var d2 := Vector2(q[1].x, q[1].y)
		if d2.length() < 0.2:
			d2 = Vector2.from_angle(float(x.ph))
		var w := sin(u * 7.0 - k * 6.0 + float(x.ph)) * live
		var s := d2.normalized().orthogonal() * w * 16.0 * (0.3 + k)
		var root := Vector2(l[0][0].x, l[0][0].y)
		var along: Vector2 = root.lerp(Vector2(at.x, at.y), 1.0)
		if Vector2(l[-1][0].x, l[-1][0].y).distance_to(root) < 90.0:         # it stood on end: it falls over
			along = root + Vector2.from_angle(float(x.ph)) * i * 17.0 * fall + (Vector2(at.x, at.y) - root) * (1.0 - fall)
			d2 = Vector2.from_angle(float(x.ph)) * fall + d2 * (1.0 - fall)
		along += s
		var low: float = h.ground(along) + 19.0 * float(q[3])
		var z := lerpf(at.z, low, fall) + absf(w) * 7.0 * k + float(x.z)
		var dir := Vector3(d2.x, d2.y, lerpf(q[1].z, 0.0, fall)).normalized()
		out_.append([Vector3(along.x, along.y, z), dir, Vector3(0, 0, 1), q[3], q[4]])
	Body.draw_arm(v, out_, {"ground": h.ground, "root_cut": true, "flash": 0.0})

func shade():
	for a in arms:
		if a.line.is_empty():
			continue
		sc._shadow(a.p, 44.0, 0.7)
		if a.st in ["flat", "stuck", "spent", "sweep", "hand", "hslam", "wind"]:
			for i in range(3, a.line.size(), 3):
				var q: Vector3 = a.line[i][0]
				sc._shadow(Vector2(q.x, q.y), 34.0 * float(a.line[i][3]) + 8.0, 0.75)
		elif a.st in ["rear", "raise"]:
			sc._shadow((a.p as Vector2).lerp(_slam_end(a), 0.45), 60.0, 0.4)
	for x in fly:
		sc._shadow(x.p, 22.0 + 26.0 * clampf(float(x.t) / FLY, 0.0, 1.0), 0.6)
	if shown and hp3 != Vector3.ZERO:
		sc._shadow(Vector2(hp3.x, hp3.y), 104.0, clampf(1.0 - (hp3.z - h.site_z(p)) / 260.0, 0.2, 0.9))
		if h.phase == "last" or st in ["lie", "beach", "slump", "stun", "dead", "dying"]:
			for i in range(mini(4, body.size())):
				if body[i].z > h.site_z(p):
					sc._shadow(Vector2(body[i].x, body[i].y), 82.0 - 12.0 * i, 0.8)
