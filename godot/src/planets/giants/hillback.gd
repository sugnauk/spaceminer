extends RefCounted
## The Hillback: a long-legged beast with a piece of the plain on its back.
## Asleep it is a hill. It runs you down in a straight line and can't turn at
## that speed, so whatever stands behind you is what it hits. You learn it like
## a boss (learned.gd): it attacks in orders (SEQS), and each of them ends in
## an opening.
##
##   charge  paws the ground, its line shows, and it goes. A standing rock, the
##           cliff or one of its own stones stops it dead: stunned, brow cracked,
##           and the order is over. charge_late makes a false start first
##   stamp   up on its hind legs and down: a ring runs out through the ground.
##           stamp_late hangs up there
##   tread   comes at you a forefoot at a time, three blows to one of three beats
##   hook    its horns, close in front.  hook_back: and back the other way
##   whip    spins right round, its tail out
##   rake    horns into the earth and up: cracks run at you. Stand between them,
##           or behind rock
##   shake   throws stones off its back. They stay where they fall, as cover
##  once its shell has split along the spine (burst):
##   drop    jumps, and comes down on you. A hill does
##   sap     its open back spits hot sap, which lies there and burns
##  at bay (run, last: see giant_hunt.gd) it stops running and roars:
##   roar    a gale that pushes you back, out of a mouth wide open
##
## What is broken takes its attacks with it (_can, INSTEAD).
##
## Openings: wind (down on its knees, head low), stuck (its horns are fast in
## the ground), pant (it stands with its shell parted), stun, kneel (its brow has
## given, or it is hurt), over (on its back).
##
## While it is down on its belly or knees you can run up a leg and fight on its
## back (hill_ride.gd): break the shell along its spine there and it splits;
## then it throws itself on its back to be rid of you. If you never climb, it
## splits by itself once it is hurt enough. What glows: TARGETS (learned.gd).
##
## hill_body.gd draws it from the pose kept here: where it stands, which way it
## points, how high it carries itself, where each foot is planted.

const SandBed := preload("res://src/planets/giants/sand_bed.gd")
const Body := preload("res://src/planets/giants/hill_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const Ride := preload("res://src/planets/giants/hill_ride.gd")
const V := 1.5
const HP := [6300.0, 9800.0, 11600.0]
const WARN := [1.25, 1.10, 1.00]
const OPEN := [1.0, 0.9, 0.85]
const BITE := [84.0, 138.0, 144.0]                   # its biggest blow, before armour
const PACE := [470.0, 520.0, 575.0]                  # flat out
const TURN := 0.6                                    # health at which it changes
const FLEE := 0.25                                   # ... and at which it runs
const PARTS := [["brow", "Brow"], ["knees", "Knees"], ["horns", "Horns"], ["shell", "Shell"]]
const LANE := 60.0                                   # half the width of what a charge hits
const NOSE := 176.0 * V                              # the beak, ahead of its middle
const LONG := 700.0                                  # how far it runs at most
const FLY := 1.0                                     # s a stone is in the air
const WAVE := 330.0                                  # how fast the ring runs out, and how far
const WAVE_R := 270.0
const KEEP := 2                                      # stones it saves for the end
const DROPS := 6
const TELL := 0.24                                   # s before a blow that it gives itself away, always the same
const LATE := 0.65                                   # how much longer a held blow waits
const STAMP_R := 118.0
const HOOK_R := 96.0
const TREADS := [[0.0, 0.85, 1.70], [0.0, 1.25, 2.05], [0.0, 0.80, 2.10]]      # its beats
const TREAD_R := 76.0
const WHIP_R := 325.0                                # how far out its tail comes round, and how long that takes
const WHIP_T := 1.15
const FURROW := 480.0                                # how far a crack runs, how fast, half its width
const FURROW_V := 760.0
const FURROW_R := 25.0
const AIR := 1.15                                    # s it is off the ground
const DROP_R := 152.0
const SAP_R := 46.0
const POOL_R := 34.0
const POOL_T := 4.5
const OPENS := {"wind": 3.8, "stuck": 3.8, "pant": 4.2, "stun": 4.2, "kneel": 6.0, "over": 5.0}
const TARGETS := [["brow"], ["spine"], ["throat"]]      # what glows in each stage (learned.gd); its scutes, only from up there
const OWN := {"spine": 0.11, "throat": 0.06}         # of its health
const OVER_T := 0.95                                 # s it takes to go over
const UP_T := 1.2                                    # ... and to get back on its feet
const HEADS := ["wind", "stuck", "stun", "kneel"]             # ... where its head is what lies open
## How near it comes before each: [no further than, no nearer than, how squarely it faces you].
const NEAR := {"charge": [900.0, 250.0, 0.25], "charge_late": [900.0, 250.0, 0.25], "stamp": [300.0, 0.0, 0.7], "stamp_late": [300.0, 0.0, 0.7], "tread": [330.0, 0.0, 0.5],
	"hook": [265.0, 0.0, 0.5], "hook_back": [265.0, 0.0, 0.5], "whip": [285.0, 0.0, 9.0], "rake": [400.0, 170.0, 0.3], "shake": [480.0, 0.0, 9.0],
	"drop": [520.0, 0.0, 0.6], "sap": [440.0, 0.0, 9.0], "roar": [420.0, 0.0, 0.35]}
const INSTEAD := {"stamp": "hook", "stamp_late": "hook_back", "tread": "rake", "drop": "charge", "hook": "whip", "hook_back": "whip", "rake": "shake", "shake": "sap", "sap": "charge", "charge": "whip", "charge_late": "whip"}
const SEQS := [
	[
		{"k": "horns", "moves": ["charge", "hook"], "end": "wind"},
		{"k": "hail", "moves": ["shake", "stamp"], "end": "wind"},
		{"k": "drum", "moves": ["tread", "whip"], "end": "wind"},
		{"k": "bluff", "moves": ["stamp_late", "charge"], "end": "wind"},
		{"k": "furrow", "moves": ["hook", "hook_back", "rake"], "end": "stuck"},
	],
	[
		{"k": "twice", "moves": ["charge", "charge", "whip"], "end": "pant"},
		{"k": "quake", "moves": ["drop", "stamp"], "end": "pant"},
		{"k": "burn", "moves": ["sap", "charge_late"], "end": "pant"},
		{"k": "thresh", "moves": ["hook", "hook_back", "stamp_late"], "end": "pant"},
		{"k": "break", "moves": ["tread", "drop", "rake"], "end": "stuck"},
	],
	[
		{"k": "storm", "moves": ["roar", "stamp"], "end": "pant"},
		{"k": "butcher", "moves": ["hook", "hook_back", "stamp_late"], "end": "pant"},
		{"k": "grave", "moves": ["shake", "rake", "roar"], "end": "pant"},
		{"k": "wall", "moves": ["tread", "whip", "sap"], "end": "pant"},
	]]

var h                                                # giant_hunt.gd
var sc
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var part := {}                                       # key: health left
var st := "sleep"
var t := 0.0
var p := Vector2.ZERO                                # under the middle of it
var yaw := 0.0
var lift := Body.LIE
var pitch := 0.0
var roll := 0.0
var speed := 0.0
var head_a := 0.0                                    # its neck, to the side
var head_z := 58.0                                   # ... its height in the body's own space
var head_out := 48.0
var look := Vector3(1, 0, -0.3)
var tilt := -0.35                                    # how far down it looks
var nod := 0.0                                       # its skull over to one side
var gape := 0.0
var want_gape := 0.0
var split := 0.0
var want_split := 0.0
var feet: Array = []                                 # {p, a, b, t, d, up}
var tail_k := 0.3                                    # which way its tail hangs, -1..1
var tail_up := 26.0
var sway := 0.0
var shut := true
var flash := 0.0
var stones: Array = []                               # still on its back
var trees: Array = []
var fly: Array = []                                  # stones in the air
var drops: Array = []                                # ... and where they lie: {p, v, k, r}
var wave := {}                                       # {p, r, far, id}
var rows: Array = []                                 # cracks running at you: {a, d, l, s, id}
var pools: Array = []                                # hot sap on the ground: {p, t, r}
var prints: Array = []
var wounds: Array = []
var bed := {}                                        # where it slept
var cd := 1.6
var move := ""                                       # the attack it is in
var windup := 1.0                                    # s it takes to begin it
var hold := 0.0                                      # ... and how much of that is only there to fool you
var wane := 0.0                                      # s of an opening left
var count := 0                                       # a number for every blow that outlives its move
var wary := 0                                        # orders before it runs at anything again
var changed := false
var aim_to := Vector2.ZERO                           # where the charge ends
var struck := false
var side := 1.0
var beats: Array = []                                # a tread's three blows, s into it
var hit_p := Vector2.ZERO                            # where a foot, or all of it, comes down
var from_p := Vector2.ZERO
var way_a := 0.0                                     # which way it faced as it began to spin
var spun := 0.0                                      # ... and how much of the turn it had done a step ago
var held := -1                                       # a foot that isn't walking
var reel := 0.0
var gulp := 0.0
var bait := {}
var bitten := false
var way_pts: Array = []
var spots: Array = []                                # this frame's targets: [place on the gun plane, piece, place, radius]
var mouth := Vector2.INF
var taken := false
var told := {}
var o := {}                                          # the pose, for hill_body.gd
var step_t := 0.0
var beat := 0                                        # its gait: which pair of feet is next
var ride: Ride                                       # you on its back
var tumble := 0.0                                    # how far it has gone over, 0..1
var lies := false                                    # ... and it lies there
var early := false                                   # you shot it awake

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng
	brain = Learned.new(h)
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))      # a story's can be a smaller one
	hp = top
	brain.aims = TARGETS
	for k in OWN:
		brain.own[k] = top * float(OWN[k])
	ride = Ride.new(self)
	for q in PARTS:
		part[q[0]] = part_top(q[0])
	for k in h.terms.get("broken", []):
		part[k] = 0.0
	if h.read("prints"):                               # it drags that leg: the knee is half through
		part.knees = minf(part.knees, part_top("knees") * 0.5)
	for i in range(Body.STONES.size()):
		stones.append(true)
	for i in range(Body.TREES.size()):
		trees.append(true)
	side = 1.0 if rng.randf() < 0.5 else -1.0
	p = h.field.position + h.field.size * Vector2(0.72, 0.45)
	yaw = PI * 0.5 + 0.95
	look = Vector3(cos(yaw), sin(yaw), -0.1)
	_pose()
	_plant()
	if bool(h.terms.get("done", false)):
		_lie_dead()
	elif bool(h.terms.get("gone", false)):
		st = "none"
		bed = {"p": p, "yaw": yaw}
	_pose()

func part_top(k: String) -> float:
	return top * (0.15 if k == "brow" else 0.10 if k == "horns" else 0.12)

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return part.has(k) and float(part[k]) <= 0.0

func broken_parts() -> Array:
	return part.keys().filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(q): return {"name": q[1], "k": clampf(float(part[q[0]]) / part_top(q[0]), 0.0, 1.0), "gone": broken(q[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.25 if h.read("wreck") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

func open() -> float:
	if st in HEADS or lies:
		return 1.0
	return clampf((split - 0.4) / 0.4, 0.0, 1.0) if st in ["pant", "burst", "sap"] else 0.0

func ate() -> bool:
	return bitten

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func marker() -> Vector2:
	return p if st != "dead" else loot_at().get("p", sc.ramp_p)

## Getting up out of the ground: the camera leans over to see it.
func rising() -> float:
	return smoothstep(2.0, 4.2, t) if st == "stir" else 1.0 - smoothstep(0.0, 0.9, 1.0 + t / (warn() + 0.1)) if st == "paw" and h.phase == "wake" else 0.0

func look_at() -> Vector2:
	if ride.going():
		return sc.player.p - Vector2(0, ride.z * sc.vox.view_tan)
	if h.phase == "wake":
		return (h.bait_at as Vector2).lerp(p, 0.6 + 0.4 * rising())
	return p + fwd() * 70.0 - Vector2(0, 60.0)

func text() -> String:
	if st == "dying":
		return "%s is down" % h.terms.name
	match h.phase:
		"run":
			return "It's limping away. Follow the sap"
		"last":
			if st == "last":
				return "Finish %s. Rocks shield you from its roar" % h.terms.name
	if ride.going():
		match ride.act_:
			"shake", "shake_two":
				return "It's about to shake itself: slide, or get to the spine"
			"lean":
				return "It's leaning over: walk uphill"
			"spit":
				return "Hot sap: keep moving"
			"tip":
				return "It's going over. Jump clear!"
		return "Shoot into the crack along its spine" if changed else "Break the glowing shell along its spine: %d left" % ride.whole()
	if ride.can():
		return "It's down. Shoot its head, or run up one of its legs"
	match st:
		"over":
			return "It's on its back: shoot it anywhere!" if lies else "It's going over. Keep clear!"
		"kneel":
			return "It's on its knees: shoot its head!"
		"stun":
			return "It's stunned: shoot its head!"
		"wind":
			return "It's winded, its head is down: shoot its head!"
		"stuck":
			return "Its horns are stuck in the ground: shoot its head!"
		"paw":
			return "Get out of its line. Sometimes it only pretends to go" if hold > 0.0 else "Get out of its line!"
		"charge":
			return "Get out of its line!"
		"stamp":
			return "Slide through the ring as it reaches you"
		"tread":
			return "It stamps to a beat: keep moving, and learn it"
		"hook":
			return "Its horns come round, and then back: slide through them"
		"whip":
			return "Its tail is coming right round: slide through it"
		"rake":
			return "Stand between the cracks, or behind a rock"
		"shake", "sap":
			return "Its back is open while it spits: shoot the glowing spine" if st == "sap" else "Stones off its back: keep moving. They're cover later"
		"drop":
			return "It's coming down on you: get out from under it, then slide through the ring"
		"roar":
			return "It's roaring: aim for its open mouth, or get behind a rock"
	if open() > 0.4:
		return "Its shell is open: shoot the glowing spine!"
	return "Learn its attacks. Charging, it can't turn: put a rock behind you"

# ------------------------------------------------------------------- states

func _to(x: String):
	st = x
	t = 0.0
	struck = false
	held = -1

func _rest(l := 1.0):
	move = ""
	_to("last" if h.phase == "last" else "prowl")
	cd = rng.randf_range(0.7, 1.1) * l * (0.8 if changed else 1.0)

func phase_n() -> int:
	return 2 if h.phase == "last" else 1 if changed else 0

## The next attack of the order it is in, or what comes after.
func _next():
	if h.phase == "fight" and _turns():
		return
	var first: bool = brain.si >= brain.seq.size() and brain.ending == ""
	var m: String = brain.next(SEQS[phase_n()], 0.0, rng)
	if m.begins_with("end:"):
		_open(m.trim_prefix("end:"))
		return
	m = _swap(m)
	if first:
		wary = maxi(0, wary - 1)
	move = m
	_to("close")

## Hurt this far it is another fight.
func _turns() -> bool:
	if not changed and frac() <= TURN + 0.001:
		if not told.has("knelt"):                      # your chance to get up there
			told["knelt"] = true
			_open("kneel")
			sc.g.notify("It's on its knees. Run up one of its legs and break the shell on its back", Learned.GOLD)
		else:
			_burst()
		return true
	if changed and frac() <= FLEE + 0.001:
		_run()
		return true
	return false

func _can(m: String) -> bool:
	match m:
		"stamp", "stamp_late", "tread", "drop":
			return not broken("knees")
		"hook", "hook_back", "rake":
			return not broken("horns")
		"shake":
			return not broken("shell") and left() > (0 if h.phase == "last" else KEEP)
		"sap":
			return changed and not broken("shell")
		"charge", "charge_late":                       # its head still hurts, or it can't take two
			return h.phase != "last" and wary <= 0 and not (broken("brow") and move.begins_with("charge"))
	return true

func _swap(m: String) -> String:
	for _i in range(8):
		if _can(m):
			return m
		m = INSTEAD[m]
	return "whip"

## It gets where it wants to be for what comes next.
func _st_close(dt: float):
	var q: Array = NEAR[move]
	var you: Vector2 = sc.player.p
	var d := p.distance_to(you)
	_ease_off(dt)
	var off := _face(dt, you, 2.1 if changed else 1.8)
	_eye(dt, you)
	_stance(dt, Body.STAND + 1.5 * sin(sc.t * 6.0) * clampf(absf(speed) / 80.0, 0.0, 1.0), 0.0, 54.0, -0.35)
	var v := 0.0
	if d > float(q[0]):
		v = 235.0 * clampf(1.4 - off, 0.15, 1.0)
	elif d < float(q[1]) and p.distance_to(_inside(p - fwd() * 30.0)) > 20.0:
		v = -150.0
	_walk(dt, v * (0.75 if broken("knees") else 1.0))
	_give_way(dt)
	_leash()
	if sc.dead:
		return
	if v == 0.0 and off < float(q[2]) or t > 2.4:
		_do(move)

## At bay it doesn't leave the wall.
func _leash():
	if h.phase == "last":
		p = h.lair + (p - Vector2(h.lair)).limit_length(150.0)

func _do(m: String):
	move = m
	hold = LATE if m.ends_with("_late") else 0.0
	match m:
		"charge", "charge_late":
			_paw(sc.player.p)
		"stamp", "stamp_late":
			_begin("stamp", warn() + 0.15, "hill_call", -4.0)
		"tread":
			_tread()
		"hook", "hook_back":
			_hook()
		"whip":
			_whip()
		"rake":
			_begin("rake", warn() * 0.95, "hill_snort", -1.0)
		"shake":
			_begin("shake", warn(), "hill_rise", -4.0)
		"sap":
			_begin("sap", warn() * 0.9, "hill_groan", 0.0)
		"drop":
			_begin("drop", warn() * 0.75, "hill_snort", 1.0)
			hit_p = sc.player.p
		"roar":
			_begin("roar", warn(), "giant_inhale", 0.0)

## t runs up to 0, when the blow falls.
func _begin(x: String, w: float, cry: String, db: float):
	_to(x)
	windup = w + hold
	t = -windup
	h.sound(cry, db)

## How far it has drawn back, 0..1; a held blow then waits there.
func _drawn() -> float:
	return clampf((t + windup) / maxf(windup - hold, 0.1), 0.0, 1.0)

## A moment before every blow of its own: the same sound, the same shudder.
func _tell(id := "tell"):
	if t > -TELL and brain.once(id):
		_told()

func _told():
	h.sound("giant_tell", 1.0)
	flash = maxf(flash, 0.7)

## Its blow, over a round of ground: once for each who is in it.
func _hit(id, at: Vector2, r: float, dmg: float, push := 30.0):
	if h.fighting():
		brain.land(id, func(x): return x.distance_to(at) < r, dmg, at, push)
	else:
		h.blow(at, r, dmg)

func _new() -> int:
	count += 1
	return count

## An opening: it is yours until wane runs out.
func _open(k: String):
	brain.fresh()
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	if k != "pant":
		side = 1.0 if rng.randf() < 0.5 else -1.0
	move = ""
	_to(k)
	wane = brain.long(float(OPENS[k]) * h.by_tier(OPEN))
	h.sound("giant_tired", 0.0)

## All that glowed is broken: down it goes, as soon as it can (learned.gd).
func topple():
	if st == "stun":
		t = minf(t, -brain.long(0.0))
	elif st == "over":
		if lies:
			wane = brain.long(wane)
	elif st in OPENS:
		wane = brain.long(wane)
	elif st in ["prowl", "close", "skid", "last"]:
		speed = 0.0
		brain.stop()
		_open("kneel")

func holds() -> bool:
	return ride.going()

## You are on your way up or down, and can do nothing else.
func grips() -> bool:
	return ride.mode in ["climb", "off"]

func carry(x: Vector2) -> float:
	return ride.carry(x)

## How far the camera comes in while you are up there.
func close_by() -> float:
	return 0.55 if ride.going() else 0.0

## What the interact key does by it (giant_hunt.gd near()).
func near() -> bool:
	var key: String = sc.g.controls.prompt("interact")
	if ride.on() and (ride.act_ == "tip" or ride.edge() > 0.78):
		sc.near = {"kind": "giant", "beast": "leap", "at": sc.player.p}
		sc.prompt = key + (" Jump clear" if ride.act_ == "tip" else " Jump off")
		return true
	if ride.can():
		var q: Vector2 = ride.leg_near(sc.player.p)
		if q.distance_to(sc.player.p) < 52.0:
			sc.near = {"kind": "giant", "beast": "climb", "at": q}
			sc.prompt = key + " Run up its leg"
			return true
	return false

func use(what: String):
	if what == "climb":
		ride.climb()
	elif ride.act_ == "tip":
		ride.leap(ride.out())
	elif ride.on():
		ride.leap(ride.seat)
		_rest(1.0)

func _st_ride(dt: float):
	ride.act(dt)

## You are back on your feet at the camp (giant_hunt.gd fall()): this part of
## the fight starts again, what you broke stays broken.
func again():
	ride.drop()
	told.erase("knelt")
	tumble = 0.0
	lies = false
	brain.again()
	wave = {}
	rows = []
	pools = []
	fly = []
	reel = 0.0
	gulp = 0.0
	speed = 0.0
	pitch = 0.0
	roll = 0.0
	want_gape = 0.0
	want_split = 0.12 if changed else 0.0
	lift = Body.STAND
	sc.rolls.edge = 0.0
	wary = 0
	if h.phase == "last":
		hp = maxf(hp, top * FLEE)
		p = h.lair
	else:
		hp = maxf(hp, top * TURN) if changed else minf(top, maxf(hp, top * (1.0 - 0.08 * broken_parts().size())))
		p = _inside(h.field.get_center())
	yaw = (sc.player.p - p).angle()
	_plant()
	_rest(2.5)
	if st == "last":
		t = -2.0

func wake(b: Dictionary):
	bait = b
	_to("stir")
	h.sound("hill_horn", 0.0)

## Shot while it slept: no bait, no warning.
func poke(b: Dictionary, q: Vector2):
	if st != "sleep" or not _hill_hit(b.p, q):
		return
	b.life = -1.0
	early = true
	bitten = true
	h.bait_at = sc.player.p
	h.to("wake")
	h.t = h.WAKE_T - 6.6
	_to("stir")
	t = 3.0
	sc.g.notify("That was no hill. You've woken %s" % h.terms.name, Color("#ff8a4a"))

func _hill_hit(a: Vector2, b: Vector2) -> bool:
	for k in [-70.0, 0.0, 70.0]:
		var c: Vector2 = p + fwd() * k - Vector2(0, 40.0)
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 84.0:
			return true
	return false

func step(dt: float, off: bool):
	t += dt
	flash = maxf(0.0, flash - dt * 6.0)
	gape = move_toward(gape, want_gape, dt * 3.0)
	split = move_toward(split, want_split, dt * 1.7)
	_stones_step(dt)
	_wave_step(dt)
	_rows_step(dt)
	_pools_step(dt)
	for x in wounds:
		x.t = float(x.t) + dt
	wounds = wounds.filter(func(x): return float(x.t) < 70.0)
	if st == "none":
		return
	if st == "dead":
		_push()
		return
	if off and st != "dying":
		speed = move_toward(speed, 0.0, dt * 500.0)
		_gait(dt)
		_heave(dt)
		_pose()
		_aim_points()
		return
	call("_st_" + st, dt)
	_gait(dt)
	_heave(dt)
	_pose()
	ride.step(dt)
	_push()
	_gulp(dt)
	_aim_points()
	_allies()
	if h.phase == "fight" and st == "prowl":
		_turns()

# --------------------------------------------------------------- how it moves

## The body eases towards a stance: how high, how pitched, where its head is.
func _stance(dt: float, z: float, pt: float, hz: float, tl: float, quick := 4.0, out := 48.0):
	var k := minf(1.0, dt * quick)
	lift = lerpf(lift, z, k)
	pitch = lerpf(pitch, pt, k)
	head_z = lerpf(head_z, hz, k)
	head_out = lerpf(head_out, out, k)
	tilt = lerpf(tilt, tl, k)

## What its weight does on top of the pose, looks only: every part hangs on a
## spring. [how stiff, how damped]
const SPRING := {"z": [130.0, 9.0], "pitch": [90.0, 8.0], "roll": [80.0, 7.0], "sway": [95.0, 4.2], "tail": [34.0, 5.0], "tail_z": [60.0, 5.0], "head": [70.0, 9.0], "head_z": [80.0, 8.0], "head_x": [120.0, 9.0]}
var heave := {}                   # {part: [where, how fast]}
var yaw_was := 0.0
var speed_was := 0.0

func _hang(k: String) -> float:
	return float(heave[k][0]) if heave.has(k) else 0.0

## A shove to its weight: {part: how fast}.
func _kick(d: Dictionary):
	for k in d:
		if not heave.has(k):
			heave[k] = [0.0, 0.0]
		heave[k][1] = float(heave[k][1]) + float(d[k])

func _heave(dt: float):
	if dt <= 0.0:
		return
	var turn_v := clampf(angle_difference(yaw_was, yaw) / dt, -3.5, 3.5)
	var push := clampf((speed - speed_was) / dt, -1200.0, 1200.0)
	yaw_was = yaw
	speed_was = speed
	var pace := clampf(speed / 420.0, 0.0, 1.0)
	# tail and head are left behind in a turn, the body leans out of it and sits back as it sets off
	var to := {"tail": -turn_v * (0.42 if st != "whip" else 0.0), "head": -turn_v * 0.07, "roll": -turn_v * (0.015 + 0.035 * pace), "pitch": push * 0.00004, "head_x": -push * 0.004, "tail_z": 10.0 * pace}
	for k in SPRING:
		if not heave.has(k):
			heave[k] = [0.0, 0.0]
		var x: Array = heave[k]
		var left_t := dt
		while left_t > 0.0:                               # small steps, or a slow frame would throw it
			var h_ := minf(left_t, 1.0 / 90.0)
			x[1] = float(x[1]) + ((float(to.get(k, 0.0)) - float(x[0])) * float(SPRING[k][0]) - float(x[1]) * float(SPRING[k][1])) * h_
			x[0] = float(x[0]) + float(x[1]) * h_
			left_t -= h_

func _face(dt: float, at: Vector2, rate: float) -> float:
	var d := at - p
	if d.length() < 1.0:
		return 0.0
	yaw = rotate_toward(yaw, d.angle(), rate * dt)
	return absf(angle_difference(yaw, d.angle()))

func _eye(dt: float, at: Vector2, far := 0.7, quick := 4.0):
	head_a = lerpf(head_a, clampf(angle_difference(yaw, (at - p).angle()), -far, far), minf(1.0, dt * quick))

func _walk(dt: float, v: float):
	speed = move_toward(speed, v, dt * (260.0 if absf(v) < 300.0 else 1500.0))
	_go(dt)

func _go(dt: float):
	var q := p + fwd() * speed * dt
	p = _inside(q)

func _inside(q: Vector2) -> Vector2:
	var r: Rect2 = h.field
	return Vector2(clampf(q.x, r.position.x + 90.0, r.end.x - 90.0), clampf(q.y, r.position.y + 90.0, r.end.y - 80.0))

func _home(i: int, at: Vector2, a: float) -> Vector2:
	var f := Vector2.from_angle(a)
	var r := Vector2(-f.y, f.x)
	return at + Body.home_at(i, f, r)

func _plant():
	feet = []
	for i in range(4):
		var q := _home(i, p, yaw)
		feet.append({"p": q, "a": q, "b": q, "t": 1.0, "d": 0.4, "up": 0.0, "turn": yaw})

## Feet stay where they are planted until the body has left them behind, then
## go two at a time, corner by corner.
func _gait(dt: float):
	if feet.is_empty():
		return
	var run := clampf(absf(speed) / 420.0, 0.0, 1.0)
	var down := lift < 4.0
	var busy := [false, false]
	for i in range(4):
		var f: Dictionary = feet[i]
		if float(f.t) < 1.0:
			f.t = minf(1.0, float(f.t) + dt / float(f.d))
			var u: float = f.t
			f.p = (f.a as Vector2).lerp(f.b, smoothstep(0.0, 1.0, u))
			f.up = sin(u * PI) * lerpf(24.0, 40.0, run)
			f.turn = lerp_angle(f.turn, yaw, minf(1.0, dt * 9.0))
			if u >= 1.0:
				f.up = 0.0
				_footfall(i, f.p, run)
			else:
				busy[0 if i in [0, 3] else 1] = true
	if down or st in ["dead", "dying"] and t > 2.0 or tumble > 0.0:
		return
	var pair := [[0, 3], [1, 2]]
	if busy[0] or busy[1]:
		if not (run > 0.6 and _half(pair[0 if busy[0] else 1])):
			return
		if busy[0] and busy[1]:
			return
	for n in range(2):
		var k := (beat + n) % 2
		if busy[k]:
			continue
		var far := 0.0
		for i in pair[k]:
			far = maxf(far, (feet[i].p as Vector2).distance_to(_home(i, p, yaw)))
		if far > lerpf(18.0, 26.0, run):
			var d := lerpf(0.40, 0.13, run)
			for i in pair[k]:
				if st == "paw" and i == 0 or i == held:
					continue
				var f: Dictionary = feet[i]
				f.a = f.p
				f.b = _home(i, p, yaw) + fwd() * speed * d * 1.1
				f.t = 0.0
				f.d = d * (1.0 if i < 2 else 1.08)
			beat = 1 - k
			break

func _half(pair: Array) -> bool:
	return pair.all(func(i): return float(feet[i].t) > 0.5 or float(feet[i].t) >= 1.0)

func _footfall(i: int, q: Vector2, run: float):
	if h.phase in ["signs", "bait"]:
		return
	h.quake(lerpf(0.16, 0.42, run), q, 420.0)
	var way: float = Body.LEGS[i].y
	_kick({"z": lerpf(-16.0, -34.0, run), "roll": way * lerpf(0.16, 0.22, run), "pitch": (-0.12 if i < 2 else 0.10) * lerpf(0.7, 1.3, run), "sway": way * lerpf(1.6, 3.4, run), "head_z": lerpf(-14.0, -38.0, run) if i < 2 else 0.0, "tail_z": 26.0 if i > 1 else 0.0})
	if sc.t - step_t > 0.13:
		step_t = sc.t
		h.sound("hill_step", lerpf(-9.0, -3.0, run) - clampf(sc.player.p.distance_to(q) / 90.0, 0.0, 9.0))
	prints.append({"p": q, "a": float(feet[i].turn), "t": sc.t})
	if prints.size() > 26:
		prints.pop_front()
	if sc.visible_at(q, 60.0):
		h.dust(q, 2.0, lerpf(0.35, 0.8, run), 10.0)
		for _k in range(int(lerpf(2.0, 5.0, run))):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 90.0) - fwd() * 60.0 * run
			sc.acts.bit("", q, h.ground(q) + 4.0, v, rng.randf_range(50.0, 130.0), 0.8, rng.randf_range(0.3, 0.75), "vx_gb_hill_turf_%d" % (1 + rng.randi() % 3))
	h.trample(q, 32.0)
	h.bed.leave(h.bed.HOLE, q, Vector2(38, 34) * lerpf(1.0, 1.25, run), lerpf(2.0, 4.0, run), lerpf(3.0, 7.0, run), 16.0)
	if run > 0.5:                                         # clods and dust kicked out behind
		_clods(q, -fwd(), 26, 1.0)
	if h.fighting() and not sc.dead and float(sc.player.roll) <= 0.0 and sc.player.p.distance_to(q) < 28.0 and st in ["prowl", "close", "run", "last"]:
		sc.hurt_player(bite() * 0.22, q, true)
		h.shove(sc.player, q, 34.0)

## Earth thrown from q towards dir, wide: how it flies apart.
func _clods(q: Vector2, dir: Vector2, n: int, force := 1.0, wide := 0.6):
	var b: SandBed = h.bed
	for i in range(n):
		var v: Vector2 = dir.rotated(b.rng.randfn(0.0, wide)) * b.rng.randf_range(40.0, 190.0) * force
		b.grain(v.y > 0.0, q + v * 0.08, 3.0, v, b.rng.randf_range(60.0, 260.0) * force, 1.2)
	for i in range(int(n / 14.0 + b.rng.randf())):
		var v: Vector2 = dir.rotated(b.rng.randfn(0.0, wide)) * b.rng.randf_range(20.0, 90.0) * force
		b.puff(v.y > 0.0, q + v * 0.1, 8.0, b.rng.randf_range(38.0, 62.0) * sqrt(force), v, b.rng.randf_range(12.0, 46.0) * force, 1.4)

## Cracks run out through the ground from q, each a few lengths long.
func _cracks(q: Vector2, r: float, n: int, long: float):
	var b: SandBed = h.bed
	for i in range(n):
		var a: float = TAU * (i + b.rng.randf() * 0.7) / n
		var at := q + Vector2.from_angle(a) * r
		var l: float = long * b.rng.randf_range(0.6, 1.0)
		for k in range(3):
			var half := Vector2(l / 6.0 + 7.0, 11.0 - 2.6 * k)
			at += Vector2.from_angle(a) * l / 6.0
			b.leave(b.TROUGH, at, half, 2.4, 9.0 - 2.0 * k, 15.0, a)
			at += Vector2.from_angle(a) * l / 6.0
			a += b.rng.randf_range(-0.55, 0.55)

## Where it runs the ground is ploughed, and earth goes up on either side.
var cut_at := Vector2.INF
func _plough(dt: float, deep: float):
	var f := fwd()
	var b: SandBed = h.bed
	var q := p + f * 58.0
	if cut_at == Vector2.INF or cut_at.distance_to(q) > 34.0:
		cut_at = q
		for s in [-1.0, 1.0]:
			b.leave(b.TROUGH, q + f.orthogonal() * 56.0 * s, Vector2(32, 26), 5.0 * deep, 6.0 * deep, 14.0, yaw)
	for i in range(int(7.0 * deep * dt * 60.0 + b.rng.randf())):
		var s := 1.0 if b.rng.randf() < 0.5 else -1.0
		_clods(p + f * b.rng.randf_range(30.0, 90.0) + f.orthogonal() * 62.0 * s, (f.orthogonal() * s - f * 0.7).normalized(), 1, 0.9, 0.4)

func _pose():
	var gz: float = h.ground(p)
	var amble := sin(sc.t * 1.6) * 0.8
	o = {"at": Vector3(p.x, p.y, gz), "way": Body.axes(yaw, pitch + _hang("pitch"), roll + _hang("roll")), "lift": lift + amble + _hang("z"), "stones": stones, "trees": trees, "sway": sway + _hang("sway"), "split": split,
		"lost": {}, "open": gape, "shut": shut, "roll": nod, "flash": flash * 0.24, "skull": 1.12}
	for k in broken_parts():
		o.lost[k] = true
	for i in range(ride.plate.size()):
		if float(ride.plate[i]) <= 0.0:
			o.lost[Body.HOLDS[i]] = true
	o.gild = brain.glows(["spine"] if ride.going() else ["brow", "spine", "throat"])
	for i in range(ride.plate.size()):
		o.gild["plate%d" % i] = ride.glow(i)
	var ft: Array = []
	var tn: Array = []
	for i in range(feet.size()):
		var q: Vector2 = feet[i].p
		ft.append(Vector3(q.x, q.y, h.ground(q) + float(feet[i].up)))
		tn.append(float(feet[i].turn) + Body.LEGS[i].y * (0.12 if i < 2 else 0.2))
	o.feet = ft
	o.turn = tn
	if tumble > 0.0 and ft.size() == 4:
		Body.turn_over(o, tumble, side, range(4).map(func(i): return 0.45 + 0.5 * sin(sc.t * (7.0 + i) + i * 2.1)))
		o.roll = nod + PI * tumble * side
	var ha := head_a + _hang("head")
	var a := yaw + ha
	var reach := 74.0 + (head_out + _hang("head_x")) * cos(ha)
	o.head = Body.point(o, Vector3(reach, head_out * sin(ha), head_z + amble + _hang("head_z")))
	var least: float = h.ground(Vector2(o.head.x, o.head.y)) + 25.0
	if st != "sleep":
		o.head.z = maxf(o.head.z, least)
	look = Vector3(cos(a), sin(a), tilt).normalized()
	o.look = look
	o.legs = lift > -24.0
	o.fins = st != "sleep" and not (st == "stir" and t < 4.7)
	o.neck = st != "sleep" and not (st == "stir" and t < 3.2)
	if st != "sleep" and not (st == "stir" and t < 4.4):
		o.tail = Body.hang(o, tail_k + 0.25 * sin(sc.t * 1.3) + _hang("tail"), maxf(6.0, tail_up + _hang("tail_z")))

## Its middle line at the player's side of things: what stands south of it is in front.
func _order() -> float:
	if ride.going():                                   # under everything that is up there with you
		return sc.player.p.y - (absf(cos(yaw)) * Body.WY + absf(sin(yaw)) * Body.LX) * V
	var f := fwd()
	var l := Body.LX * V
	var d: float = clampf((sc.player.p.x - p.x) / f.x, -l, l) if absf(f.x) > 0.25 else 0.0
	return p.y + f.y * d

# -------------------------------------------------------------------- awake

func _st_sleep(_dt: float):
	lift = Body.LIE + 1.6 * sin(sc.t * 0.9)               # it breathes
	sway = 0.12 * sin(sc.t * 0.7)
	if h.phase in ["signs", "bait"] and not told.has("warm") and sc.player.p.distance_to(p) < 210.0:
		told["warm"] = true
		h.sound("hill_step", -6.0)
		sc.g.notify("The ground is warm here, and this hill is breathing", Color("#d9ff5a"))

## It has heard a rival. It answers, and gets up out of the ground.
func _st_stir(dt: float):
	var at: Vector2 = h.bait_at
	sway = 0.3 * sin(t * 9.0) * smoothstep(2.0, 4.0, t) * (1.0 - smoothstep(6.0, 7.5, t))
	if t < 3.2:
		lift = Body.LIE + 1.6 * sin(sc.t * 0.9)
		if t > 2.0 and not told.has("answer"):
			told["answer"] = true
			h.sound("hill_call", 0.0)
		return
	if not told.has("up"):
		told["up"] = true
		bed = {"p": p, "yaw": yaw}
		head_z = 4.0
		head_out = 40.0
		tilt = -0.1
		h.bed.leave(h.bed.WAVE, p, Vector2(165, 165), 12.0, 5.0, 1.5, 0.0, 2.4)
		_cracks(p, 140.0, 10, 170.0)
		h.sound("hill_rise", 1.0)
	h.quake(0.45 * (1.0 - smoothstep(6.0, 7.4, t)), p, 900.0)
	shut = t < 3.9
	if t < 4.4:                                       # an eye opens
		return
	var u := t - 4.4
	_plant_out(u)
	# hindquarters first, then the front, turf pouring off it
	lift = lerpf(Body.LIE, Body.STAND, smoothstep(0.0, 2.2, u))
	pitch = -0.17 * smoothstep(0.0, 0.9, u) * (1.0 - smoothstep(1.2, 2.3, u))
	roll = 0.05 * sin(u * 5.0) * (1.0 - smoothstep(1.6, 2.6, u))
	head_z = lerpf(4.0, 60.0, smoothstep(0.7, 2.3, u))
	head_out = lerpf(40.0, 48.0, smoothstep(0.7, 2.0, u))
	if u < 2.4 and rng.randf() < 0.75:
		_shed(3)
	if u < 2.0:                                       # earth pours off its rim
		var e: Vector2 = Vector2.from_angle(h.bed.rng.randf() * TAU)
		_clods(p + (e * Vector2(Body.LX, Body.WY) * V).rotated(yaw), e.rotated(yaw), 12, 0.7, 0.5)
	if u > 1.0 and not told.has("name"):
		told["name"] = true
		h.title()
	if u > 2.5:
		_eye(dt, at)
		var k := smoothstep(2.5, 2.9, u) * (1.0 - smoothstep(4.0, 4.4, u))
		want_gape = k
		tilt = lerpf(-0.35, 0.15, k)
		head_z = lerpf(60.0, 76.0, k)
		pitch = 0.08 * k
		if not told.has("roar"):
			told["roar"] = true
			h.sound("hill_roar", 2.0)
		h.quake(0.5 * k, p, 900.0)
	if u > 4.2:
		want_gape = 0.0
		if _face(dt, at, 1.8) < 0.12 or u > 6.2:
			_paw(at)

## Legs come out of the ground at its sides and feel for a foothold.
func _plant_out(u: float):
	for i in range(4):
		var k := smoothstep(0.0 if i > 1 else 0.5, 1.2 if i > 1 else 1.7, u)
		var b := _home(i, p, yaw)
		feet[i].p = p.lerp(b, 0.62 + 0.38 * k)
		feet[i].a = feet[i].p
		feet[i].b = feet[i].p
		feet[i].t = 1.0
		feet[i].turn = yaw
		feet[i].up = sin(k * PI) * 18.0

func _shed(n: int):
	for _i in range(n):
		var a := rng.randf() * TAU
		var q: Vector2 = p + (Vector2(cos(a) * Body.LX, sin(a) * Body.WY) * V).rotated(yaw)
		sc.acts.bit("", q, h.ground(q) + maxf(8.0, (lift + Body.RIM) * V * rng.randf()), (q - p) * rng.randf_range(0.1, 0.5), rng.randf_range(20.0, 120.0), 1.2, rng.randf_range(0.6, 1.5), "vx_gb_hill_turf_%d" % (rng.randi() % 4))
		if rng.randf() < 0.25:
			h.dust(q, 4.0, rng.randf_range(0.6, 1.2), 12.0)

## Everything it held up or over comes back.
func _ease_off(dt: float):
	want_gape = 0.0
	want_split = 0.12 if changed else 0.0
	roll = lerpf(roll, 0.0, minf(1.0, dt * 4.0))
	nod = lerpf(nod, 0.0, minf(1.0, dt * 4.0))
	tail_k = lerpf(tail_k, 0.3, minf(1.0, dt * 2.5))
	tail_up = lerpf(tail_up, 26.0, minf(1.0, dt * 2.0))
	sway = lerpf(sway, 0.1 * sin(sc.t * 2.0), minf(1.0, dt * 3.0))

## Between two orders: keeps its distance and its eye on you.
func _st_prowl(dt: float):
	cd -= dt
	_ease_off(dt)
	var you: Vector2 = sc.player.p
	var d := p.distance_to(you)
	var off := _face(dt, you, 1.15 * (1.2 if changed else 1.0))
	_eye(dt, you)
	_stance(dt, Body.STAND + 1.5 * sin(sc.t * 5.0) * clampf(absf(speed) / 80.0, 0.0, 1.0), 0.0, 56.0, -0.35)
	var v := 0.0
	if d > 560.0:
		v = 130.0
	elif d < 300.0 and off < 0.9:
		v = -70.0
	_walk(dt, v * (0.7 if broken("knees") else 1.0))
	_give_way(dt)
	if not sc.dead and cd <= 0.0 and h.phase == "fight":
		_next()

## It doesn't care to walk into standing rock.
func _give_way(dt: float):
	for s in h.slabs:
		if int(s.state) < 2:
			var d: Vector2 = p - s.p
			if d.length() < 190.0:
				p = _inside(p + (d.normalized() if d.length() > 1.0 else Vector2.RIGHT) * 60.0 * dt)

func left() -> int:
	return stones.count(true)

# ------------------------------------------------------------------ charging

func _paw(at: Vector2):
	aim_to = at
	if h.phase == "wake":
		hold = 0.0
		brain.fresh()
	move = "charge_late" if hold > 0.0 else "charge"
	_begin("paw", warn() + 0.1, "hill_snort", 0.0)
	_line_up()

## Where a run at aim_to ends: past it, unless the field does first.
func _line_up():
	var f := fwd()
	var l := clampf(p.distance_to(aim_to) + 330.0, 420.0, LONG)
	var q := p + f * l
	for _i in range(40):
		if _inside(q).distance_to(q) < 1.0:
			break
		l -= 20.0
		q = p + f * l
	aim_to = p + f * maxf(l, 40.0)

var goal := Vector2.ZERO

func _st_paw(dt: float):
	var k := _drawn()
	var bluff := smoothstep(0.92, 1.0, k) * (1.0 - smoothstep(-hold + 0.1, -hold + 0.35, t)) if hold > 0.0 else 0.0
	if hold > 0.0 and k >= 1.0 and brain.once("bluff"):       # it goes ... and doesn't
		speed = 190.0
		_kick({"z": -40.0, "pitch": 0.5, "sway": 6.0, "head_z": 60.0})
		h.sound("hill_snort", 2.0)
		h.dust(p - fwd() * 90.0, 3.0, 1.2, 20.0)
	_tell()
	speed = move_toward(speed, 0.0, dt * 400.0)
	_go(dt)
	if k < 0.62 or hold > 0.0 and t < -0.36:           # it follows you, and then its mind is made up
		goal = sc.player.p if h.phase != "wake" or early else h.bait_at
		_face(dt, goal, 1.9 if changed else 1.5)
		aim_to = goal
		_line_up()
	head_a = lerpf(head_a, 0.0, minf(1.0, dt * 6.0))
	_stance(dt, Body.STAND - 4.0 - 5.0 * bluff, -0.06, 40.0 + 5.0 * sin(t * 9.0) - 12.0 * bluff, -0.55, 5.0 + 6.0 * bluff)
	tail_up = lerpf(tail_up, 78.0, minf(1.0, dt * 4.0))
	want_gape = 0.1
	# one forefoot rakes the ground
	var f: Dictionary = feet[0]
	var u := fmod((t + windup) / 0.5, 1.0)
	var home := _home(0, p, yaw)
	f.t = 1.0
	f.p = home + fwd() * lerpf(46.0, -30.0, smoothstep(0.35, 0.9, u)) if u > 0.35 else home + fwd() * lerpf(-30.0, 46.0, u / 0.35)
	f.up = sin(clampf(u / 0.35, 0.0, 1.0) * PI) * 26.0
	f.turn = yaw
	if u > 0.45 and u < 0.85 and rng.randf() < 0.5:
		sc.acts.bit("", f.p, h.ground(f.p) + 4.0, -fwd().rotated(rng.randf_range(-0.4, 0.4)) * rng.randf_range(80.0, 200.0), rng.randf_range(60.0, 150.0), 0.9, rng.randf_range(0.4, 0.9), "vx_gb_hill_turf_%d" % (1 + rng.randi() % 3))
		h.trample(f.p, 34.0)
		_clods(f.p, -fwd(), 5, 0.9, 0.35)
		h.bed.leave(h.bed.TROUGH, f.p, Vector2(40, 24), 3.0, 7.0, 14.0, yaw)
	if t >= 0.0:
		_to("charge")
		_kick({"z": -55.0, "pitch": 0.6, "sway": 5.0, "tail_z": 170.0})
		h.sound("hill_roar", -2.0)

func _st_charge(dt: float):
	var f := fwd()
	var top_v: float = h.by_tier(PACE) * (1.1 if changed else 1.0) * (0.74 if broken("knees") else 1.0)
	speed = move_toward(speed, top_v, dt * 1500.0)
	_go(dt)
	head_a = lerpf(head_a, 0.0, minf(1.0, dt * 8.0))
	_stance(dt, Body.STAND - 4.0 + 4.0 * sin(t * 17.0), -0.08 + 0.05 * sin(t * 17.0 + 1.0), 30.0, -0.55, 9.0)
	want_gape = 0.3
	_plough(dt, clampf(speed / 420.0, 0.0, 1.3))
	if rng.randf() < 0.35:
		h.dust(p - f * 120.0 + f.orthogonal() * rng.randf_range(-70.0, 70.0), 3.0, rng.randf_range(0.7, 1.3), 16.0)
	var nose := p + f * NOSE
	h.trample(nose, 50.0)
	h.fell(nose, 62.0, f)
	if h.phase == "wake" and not bitten and nose.distance_to(h.bait_at) < 80.0:
		bitten = true
		h.sound("hill_crash", -2.0)
		for i in range(10):
			sc.acts.bit("", h.bait_at, h.ground(h.bait_at) + 20.0, f.rotated(rng.randf_range(-0.8, 0.8)) * rng.randf_range(90.0, 260.0), rng.randf_range(80.0, 200.0), 1.1, 0.7, "vx_act_chip")
	var a := p + f * 40.0
	var c := Geometry2D.get_closest_point_to_segment(sc.player.p, a, nose)
	var was: float = sc.player.hp + sc.player.shield
	brain.land("charge", func(x): return Geometry2D.get_closest_point_to_segment(x, a, nose).distance_to(x) < LANE, bite() * (0.5 if h.phase == "wake" else 1.0), c - f * 8.0, 74.0)
	if not struck and float(sc.player.hp + sc.player.shield) < was:
		struck = true
		h.quake(0.9, nose)
		h.sound("giant_bite", 0.0)
	# what is in the way
	for x in drops:
		if (x.p as Vector2).distance_to(nose - f * 26.0) < 46.0 + float(x.k) * 16.0:
			_smash(x)
			_crash(nose, 0.5, 0.45)
			return
	var s: Dictionary = h.crag(nose - f * 20.0, 26.0)
	if not s.is_empty():
		h.hit_crag(s, f)
		_crash(nose, 1.0, 1.0)
		return
	if nose.y < h.field.position.y + 14.0 and f.y < -0.35:
		h.rockfall(nose)
		_crash(nose, 1.0, 1.0)
		return
	if (aim_to - p).dot(f) <= 0.0 or t > 2.4 or t > 0.3 and _inside(p + f * 6.0).distance_to(p + f * 6.0) > 4.0:
		_to("skid")

## It has run itself into something hard. how: how long it lies there; hurt: its brow.
func _crash(at: Vector2, how: float, hurt: float):
	speed = 0.0
	wary = 1 + (1 if how > 0.7 and h.tier() >= 4 else 0)
	brain.stop()
	move = ""
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	h.quake(1.4 * how, at, 900.0)
	h.sound("hill_crash", 2.0)
	h.sound("hill_hurt", 0.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.10 * how)
	# its head stops dead; the rest of it does not
	_kick({"pitch": -1.7 * how, "z": 85.0 * how, "head_x": -230.0 * how, "sway": 11.0 * how, "tail_z": 320.0 * how, "roll": 0.5 * how})
	h.bed.leave(h.bed.HOLE, at, Vector2(105, 90) * lerpf(0.7, 1.0, how), 13.0 * how, 12.0 * how, 18.0)
	h.bed.leave(h.bed.WAVE, at, Vector2(70, 70), 11.0 * how, 5.0, 0.8, 0.0, 4.0)
	h.bed.crown(at, 40.0, 0.9 * how, -fwd(), 0.5)
	_cracks(at, 46.0, 6, 130.0 * how)
	flash = 1.0
	_to("stun")
	t = -(float(OPENS.stun) + (1.0 if h.read("scar") else 0.0)) * h.by_tier(OPEN) * how
	nod = 0.0
	side = 1.0 if rng.randf() < 0.5 else -1.0
	_shed(12)
	_wound(top * 0.012 * how)
	if not broken("brow"):
		part.brow = float(part.brow) - part_top("brow") * 0.36 * hurt
		if broken("brow"):
			_break("brow")
		else:
			for i in range(5):
				sc.acts.bit("", at, 40.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 150.0), rng.randf_range(80.0, 200.0), 1.2, rng.randf_range(0.7, 1.2), "vx_gb_hill_chip_%d" % (rng.randi() % 3))

func _st_stun(dt: float):
	speed = 0.0
	want_split = 1.0 if changed else 0.0
	if t < -0.8:
		_stance(dt, 5.0, -0.05, 9.0, -0.16, 7.0)
		if not struck and lift < 12.0:                 # down on its belly
			struck = true
			_kick({"z": -38.0, "sway": -7.0, "head_z": -30.0, "tail_z": -120.0})
			h.quake(0.7, p, 600.0)
			h.sound("hill_step", 0.0)
			h.bed.leave(h.bed.WAVE, p, Vector2(150, 150), 7.0, 3.0, 0.9, 0.0, 2.0)
			for i in range(12):
				h.dust(p + (fwd() * rng.randf_range(-100.0, 100.0) + fwd().orthogonal() * (95.0 if i % 2 else -95.0)), 2.0, rng.randf_range(0.7, 1.3), 24.0)
		roll = lerpf(roll, 0.07 * side, minf(1.0, dt * 5.0))
		nod = lerpf(nod, 0.34 * side, minf(1.0, dt * 5.0))
		head_a = lerpf(head_a, 0.22 * side + 0.06 * sin(sc.t * 2.6), minf(1.0, dt * 4.0))
		want_gape = 0.28 + 0.1 * sin(sc.t * 5.0)
		tail_up = lerpf(tail_up, 8.0, minf(1.0, dt * 3.0))
	else:                                             # it gathers itself
		_stance(dt, Body.STAND, 0.0, 56.0, -0.35, 5.0)
		roll = lerpf(roll, 0.05 * sin(sc.t * 22.0), minf(1.0, dt * 8.0))
		nod = lerpf(nod, 0.15 * sin(sc.t * 20.0), minf(1.0, dt * 9.0))
		want_gape = 0.0
		want_split = 0.12 if changed else 0.0
	if t >= 0.0:
		_rest(0.8)

func _st_skid(dt: float):
	speed = move_toward(speed, 0.0, dt * 900.0)
	_go(dt)
	_stance(dt, Body.STAND - 4.0, 0.09 * clampf(speed / 300.0, 0.0, 1.0), 58.0, -0.3, 6.0)
	if speed > 60.0:
		_plough(dt, clampf(speed / 260.0, 0.3, 1.6))
		_clods(p + fwd() * 110.0 + fwd().orthogonal() * rng.randf_range(-70.0, 70.0), fwd(), 9, clampf(speed / 300.0, 0.4, 1.2), 0.5)
		for _i in range(2):
			h.dust(p + fwd() * 60.0 + fwd().orthogonal() * rng.randf_range(-120.0, 120.0), 2.0, rng.randf_range(0.6, 1.2), 14.0)
	if t > 0.75:
		_after()

## Blown: it stands with the two halves of its shell apart, cooling.
func _st_pant(dt: float):
	speed = move_toward(speed, 0.0, dt * 300.0)
	want_split = 1.0
	var b := sin(t * 5.2)
	_stance(dt, Body.STAND - 3.5 + 2.0 * b, -0.02, 34.0 + 3.0 * b, -0.6, 4.0)
	_eye(dt, p + fwd() * 100.0)
	want_gape = 0.35 + 0.2 * b
	if not struck:
		struck = true
		h.sound("hill_groan", 0.0)
	if t > 0.5 and rng.randf() < 0.3:
		var x := rng.randf_range(-50.0, 50.0)
		sc.acts.bit("", p + fwd() * x * V, h.ground(p) + 150.0, Vector2.from_angle(rng.randf() * TAU) * 20.0, rng.randf_range(90.0, 160.0), 0.8, rng.randf_range(0.3, 0.6), "vx_gb_hill_sap")
	wane -= dt
	if wane <= 0.0:
		_rest(0.7)

## Its head is down in front of it, and all of it is still: how the two
## openings where the head is what lies open are held.
func _low(dt: float, nose: float):
	speed = move_toward(speed, 0.0, dt * 500.0)
	_go(dt)
	want_split = 0.12 if changed else 0.0
	wane -= dt
	if wane <= 0.0:
		pitch = lerpf(pitch, 0.0, 0.5)
		_rest(0.7)
		return
	head_a = lerpf(head_a, nose, minf(1.0, dt * 4.0))
	tail_up = lerpf(tail_up, 12.0, minf(1.0, dt * 3.0))

## Winded: down on its forelegs, its chin in the grass.
func _st_wind(dt: float):
	var b := sin(t * 4.6)
	var rise := 1.0 - smoothstep(0.5, 0.0, wane)
	_stance(dt, lerpf(Body.STAND, 20.0 + 2.0 * b, rise), -0.13 * rise, lerpf(54.0, 12.0 + 2.5 * b, rise), -0.22, 5.0, 54.0)
	roll = lerpf(roll, 0.04 * side, minf(1.0, dt * 4.0))
	nod = lerpf(nod, 0.12 * side + 0.05 * b, minf(1.0, dt * 4.0))
	want_gape = 0.36 + 0.18 * b
	if not struck and t > 0.3:
		struck = true
		_kick({"z": -40.0, "pitch": -0.5, "head_z": -40.0, "sway": 5.0})
		h.quake(0.5, p, 500.0)
		h.sound("hill_step", 0.0)
		_clods(p + fwd() * 100.0, fwd(), 40, 0.8, 0.9)
	if rng.randf() < 0.06:                             # its breath flattens the grass
		var m := _mouth_p() + fwd() * 20.0
		h.dust(m, 2.0, rng.randf_range(0.4, 0.8), 10.0)
	_low(dt, 0.16 * side)

## Its legs have gone from under it: lower than winded, and for longer.
func _st_kneel(dt: float):
	var b := sin(t * 3.6)
	var rise := 1.0 - smoothstep(0.6, 0.0, wane)
	_stance(dt, lerpf(Body.STAND, 7.0 + 1.5 * b, rise), -0.05 * rise, lerpf(54.0, 14.0 + 2.0 * b, rise), -0.2, 5.0, 52.0)
	roll = lerpf(roll, 0.05 * side, minf(1.0, dt * 4.0))
	nod = lerpf(nod, 0.22 * side + 0.05 * b, minf(1.0, dt * 4.0))
	want_gape = 0.4 + 0.15 * b
	if not struck and t > 0.35:
		struck = true
		_kick({"z": -40.0, "head_z": -40.0, "sway": 6.0})
		h.quake(0.8, p, 600.0)
		h.sound("giant_slam", -4.0)
		_clods(p + fwd() * 80.0, fwd(), 50, 0.9, 1.2)
	_low(dt, 0.18 * side)

## Right over on its back, where you were a moment ago, to its side.
func go_over(way: float):
	side = way
	_to("over")
	brain.fresh()
	lies = false
	from_p = p
	hit_p = _inside(p + fwd().orthogonal() * side * 66.0)
	wane = INF

func _st_over(dt: float):
	speed = 0.0
	want_split = 0.0
	want_gape = 0.7
	head_a = lerpf(head_a, 0.0, minf(1.0, dt * 4.0))
	pitch = lerpf(pitch, 0.0, minf(1.0, dt * 6.0))
	_stance(dt, 30.0, 0.0, 44.0 + 6.0 * sin(t * 6.0), 0.05, 5.0)
	if t < OVER_T:
		var u := t / OVER_T
		roll = lerpf(roll, 0.0, minf(1.0, dt * 9.0))
		tumble = ease(u, 2.2)
		p = from_p.lerp(hit_p, u)
		for f in feet:
			f.up = 0.0
			f.t = 1.0
		return
	if not struck:                                     # all of it at once
		struck = true
		lies = true
		tumble = 1.0
		p = hit_p
		wane = brain.long(float(OPENS.over) * h.by_tier(OPEN))
		for i in range(stones.size()):
			stones[i] = false
		_hit("over", p, DROP_R, bite() * 0.7, 60.0)
		for i in range(16):
			var d := Vector2.from_angle(TAU * i / 16.0)
			h.burst_turf(p + d * Vector2(150, 125), 4, 1.2)
			_clods(p + d * Vector2(150, 125), d, 40, 1.3, 0.4)
		h.bed.leave(h.bed.HOLE, p, Vector2(250, 205), 17.0, 14.0, 26.0, yaw)
		h.bed.crown(p, 130.0, 1.7, Vector2.ZERO, 0.6)
		_cracks(p, 140.0, 11, 210.0)
		h.trample(p, 200.0)
		h.quake(1.7, p, 1200.0)
		h.sound("giant_slam", 4.0)
		h.sound("hill_hurt", 2.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
	if wane > 0.0:
		wane -= dt
		if rng.randf() < 0.1:
			_shed(1)
		return
	lies = false
	tumble = maxf(0.0, tumble - dt / UP_T)
	if tumble <= 0.0:
		_plant()
		h.quake(0.6, p, 600.0)
		h.sound("hill_step", 0.0)
		_rest(0.9)

## Its horns went in and don't come out: it heaves at them.
func _st_stuck(dt: float):
	var heave_ := pow(maxf(0.0, sin(t * 3.4)), 3.0)
	_stance(dt, Body.STAND - 10.0 - 6.0 * heave_, -0.12 + 0.06 * heave_, 5.0 + 5.0 * heave_, -0.62, 8.0, 50.0 - 8.0 * heave_)
	roll = lerpf(roll, 0.05 * sin(t * 17.0) * heave_, minf(1.0, dt * 10.0))
	nod = lerpf(nod, 0.3 * side + 0.22 * sin(t * 11.0) * heave_, minf(1.0, dt * 9.0))
	want_gape = 0.2 + 0.3 * heave_
	if heave_ > 0.6 and brain.once("heave%d" % int(t * 3.4 / TAU)):
		var m := _mouth_p()
		h.sound("hill_groan", -2.0)
		h.quake(0.35, m, 420.0)
		_clods(m, -fwd(), 46, 0.9, 0.9)
		h.burst_turf(m, 5, 0.6)
		_kick({"sway": 6.0 * side, "tail_z": 90.0})
	if brain.once("in"):
		var m := _mouth_p() + fwd() * 12.0
		h.bed.leave(h.bed.HOLE, m, Vector2(74, 60), 11.0, 9.0, 14.0)
		_cracks(m, 40.0, 5, 90.0)
	_low(dt, 0.1 * side)

# -------------------------------------------------------------- close quarters

func _st_stamp(dt: float):
	speed = move_toward(speed, 0.0, dt * 400.0)
	if t < 0.0:
		var k := _drawn()
		var up := smoothstep(0.05, 0.85, k) - 0.14 * smoothstep(-0.14, 0.0, t)
		var hang := 1.0 if hold > 0.0 and k >= 1.0 else 0.0
		_tell()
		if t < -0.3:
			_face(dt, sc.player.p, 0.9)
		pitch = lerpf(pitch, (0.44 + 0.07 * hang) * up + 0.02 * hang * sin(t * 26.0), minf(1.0, dt * 8.0))
		lift = lerpf(lift, Body.STAND + (26.0 + 5.0 * hang) * up, minf(1.0, dt * 8.0))
		head_z = lerpf(head_z, 62.0, minf(1.0, dt * 5.0))
		tilt = lerpf(tilt, 0.1, minf(1.0, dt * 5.0))
		_eye(dt, sc.player.p)
		want_gape = 0.5 * up
		for i in range(2):                             # its forefeet hang in the air
			feet[i].t = 1.0
			feet[i].p = _home(i, p + fwd() * 14.0 * up, yaw)
			feet[i].up = 120.0 * up + 12.0 * sin(sc.t * 11.0 + i * 2.0) * up
		return
	if not struck:
		struck = true
		pitch = -0.06
		for i in range(2):
			feet[i].up = 0.0
			_footfall(i, feet[i].p, 1.0)
		_kick({"z": -120.0, "pitch": -0.9, "sway": 9.0, "head_z": -190.0, "tail_z": 260.0})
		var at := _stamp_at()
		_ring(at, STAMP_R - 6.0, WAVE_R)
		_hit("stamp", at, STAMP_R, bite() * 0.62)
		h.burst_turf(at, 26, 1.2)
		h.bed.leave(h.bed.HOLE, at, Vector2(135, 112), 17.0, 20.0, 20.0)
		h.bed.crown(at, 62.0, 1.35, fwd() * 0.4, 0.4)
		_cracks(at, 62.0, 8, 190.0)
		h.quake(1.2, at, 700.0)
		h.sound("giant_slam", 1.0)
		h.sound("giant_wave", -3.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.06)
	want_gape = 0.0
	_stance(dt, Body.STAND - 3.0, 0.0, 50.0, -0.4, 9.0)
	if t > 0.85:
		_after()

func _stamp_at() -> Vector2:
	return p + fwd() * 84.0

## A ring starts out through the ground, from r on to far.
func _ring(at: Vector2, r: float, far: float):
	wave = {"p": at, "r": r, "far": far, "id": "ring%d" % _new()}

## One forefoot after the other, wherever you are by then.
func _tread():
	_to("tread")
	windup = warn() * 0.85
	beats = TREADS[rng.randi() % (3 if changed else 2)].map(func(x): return float(x) + windup)
	hit_p = sc.player.p
	h.sound("hill_snort", -1.0)

## Which of the three is coming, and how many s from now.
func _beat_n() -> int:
	return beats.filter(func(x): return t >= float(x)).size()

func _st_tread(dt: float):
	var n := _beat_n()
	want_gape = 0.2
	_eye(dt, sc.player.p)
	for i in range(mini(n, 3)):
		if brain.once("b%d" % i):
			_tread_lands(i)
	if n > 2:
		held = -1
		speed = move_toward(speed, 0.0, dt * 500.0)
		_stance(dt, Body.STAND - 3.0, 0.0, 50.0, -0.4, 7.0)
		roll = lerpf(roll, 0.0, minf(1.0, dt * 7.0))
		if t > float(beats[2]) + 0.75:
			_after()
		return
	var to: float = float(beats[n]) - t                 # s until it lands
	var s: float = Body.LEGS[n % 2].y
	held = n % 2
	var off := _home(held, Vector2.ZERO, yaw) + fwd() * 26.0
	if to > 0.36:                                      # ... until its mind is made up
		_face(dt, sc.player.p, 1.7)
		off = _home(held, Vector2.ZERO, yaw) + fwd() * 26.0
		hit_p = p + off + (sc.player.p - p - off).limit_length(maxf(to, 0.3) * 260.0)
	elif brain.once("t%d" % n):
		_told()
	var goal := _inside(hit_p - off)                   # its body goes where that foot has to come down
	var step_ := (goal - p) / maxf(to, dt) * dt
	step_ = step_.limit_length(330.0 * dt)
	p += step_
	speed = step_.dot(fwd()) / maxf(dt, 0.001)
	_leash()
	var up := smoothstep(0.62, 0.22, to) * (1.0 - smoothstep(0.09, 0.0, to))
	var f: Dictionary = feet[held]
	f.t = 1.0
	f.p = _home(held, p, yaw) + fwd() * 26.0 * up
	f.up = 92.0 * up
	f.turn = yaw
	_stance(dt, Body.STAND + 5.0 * up, 0.13 * up, 54.0, -0.4, 9.0)
	roll = lerpf(roll, -0.12 * s * up, minf(1.0, dt * 11.0))
	nod = lerpf(nod, 0.12 * s * up, minf(1.0, dt * 9.0))

func _tread_lands(i: int):
	var s: float = Body.LEGS[i % 2].y
	feet[i % 2].up = 0.0
	feet[i % 2].p = _home(i % 2, p, yaw)
	_footfall(i % 2, hit_p, 1.0)
	_hit("b%d" % i, hit_p, TREAD_R, bite() * 0.38)
	h.burst_turf(hit_p, 14, 1.0)
	h.bed.leave(h.bed.HOLE, hit_p, Vector2(98, 82), 13.0, 13.0, 16.0)
	h.bed.leave(h.bed.WAVE, hit_p, Vector2(80, 70), 9.0, 4.0, 0.6, 0.0, 2.0)
	h.bed.crown(hit_p, 40.0, 0.8, Vector2.ZERO, 0.4)
	_cracks(hit_p, 44.0, 5, 95.0)
	_kick({"z": -75.0, "roll": 0.5 * s, "pitch": -0.5, "sway": 7.0 * s, "head_z": -100.0, "tail_z": 130.0})
	h.quake(0.8, hit_p, 600.0)
	h.sound("giant_slam", -4.0)

func _hook():
	if move == "hook_back":
		side = -side
	else:
		side = signf(angle_difference(yaw, (sc.player.p - p).angle()) + rng.randf_range(-0.05, 0.05))
		side = 1.0 if side == 0.0 else side
	_begin("hook", warn() * (0.66 if move == "hook_back" else 0.8), "hill_snort", -2.0)

func _hook_at() -> Vector2:
	return p + fwd().rotated(0.22 * side) * 205.0

func _st_hook(dt: float):
	if t < 0.0:                                        # drawn back and low, the far way, and a step nearer
		_tell()
		if t < -0.2:
			_face(dt, sc.player.p, 1.3)
			_walk(dt, 200.0 if p.distance_to(sc.player.p) > 215.0 else 0.0)
			_leash()
		else:
			_walk(dt, 0.0)
		head_a = lerpf(head_a, -0.55 * side, minf(1.0, dt * 7.0))
		nod = lerpf(nod, -0.4 * side, minf(1.0, dt * 7.0))
		_stance(dt, Body.STAND - 8.0, -0.09, 16.0, -0.35, 6.0, 40.0)
		return
	speed = move_toward(speed, 0.0, dt * 500.0)
	var k := smoothstep(0.0, 0.2, t)
	head_a = lerpf(-0.55, 0.85, k) * side if t < 0.45 else lerpf(head_a, 0.0, minf(1.0, dt * 4.0))
	nod = lerpf(-0.4, 0.55, k) * side if t < 0.45 else lerpf(nod, 0.0, minf(1.0, dt * 4.0))
	head_z = lerpf(16.0, 64.0, smoothstep(0.08, 0.3, t))
	head_out = lerpf(40.0, 54.0, k)
	if t > 0.07 and not struck:
		struck = true
		_hit("hook", _hook_at(), HOOK_R, bite() * 0.68, 46.0)
		h.burst_turf(_hook_at(), 10, 0.9)
		for i in range(4):                                # three horn's breadths of furrow, in an arc
			var a: float = yaw + side * lerpf(-0.12, 0.62, i / 3.0)
			h.bed.leave(h.bed.TROUGH, p + Vector2.from_angle(a) * 212.0, Vector2(34, 24), 7.0, 12.0, 16.0, a + PI * 0.5)
		_clods(_hook_at(), fwd().rotated(1.1 * side), 120, 1.2, 0.5)
		_kick({"roll": 0.75 * side, "sway": 5.0 * side, "tail": -3.4 * side, "z": 28.0})
		h.quake(0.5, _hook_at())
		h.sound("giant_lash", 0.0)
	if t > (0.42 if brain.si < brain.seq.size() and str(brain.seq[brain.si]) == "hook_back" else 0.8):
		_after()

# --------------------------------------------------------- its tail, all round

func _whip():
	side = 1.0 if rng.randf() < 0.5 else -1.0
	_begin("whip", warn() + 0.05, "hill_snort", 0.0)
	way_a = yaw - 0.4 * side
	spun = 0.0

func _spun() -> float:
	return smoothstep(0.0, WHIP_T, t)

## Where its tail points once it has turned k of the way.
func _tail_a(k: float) -> float:
	return way_a + PI - 0.42 * side + side * TAU * k

func _st_whip(dt: float):
	speed = move_toward(speed, 0.0, dt * 500.0)
	_go(dt)
	want_gape = 0.15
	if t < 0.0:                                        # it winds itself up, tail drawn round
		var k := _drawn()
		_tell()
		yaw = rotate_toward(yaw, way_a, dt * 1.2)
		tail_k = lerpf(tail_k, -0.95 * side, minf(1.0, dt * 6.0))
		tail_up = lerpf(tail_up, 34.0 + 10.0 * sin(sc.t * 19.0) * k, minf(1.0, dt * 6.0))
		_stance(dt, Body.STAND - 13.0 * k, -0.05, 44.0, -0.4, 5.0)
		roll = lerpf(roll, 0.07 * side * k, minf(1.0, dt * 6.0))
		_eye(dt, sc.player.p, 0.9)
		return
	var was := spun
	var now := _spun()
	spun = now
	if not struck:
		struck = true
		h.sound("giant_lash", 3.0)
		h.sound("hill_roar", -5.0)
		_kick({"sway": -8.0 * side, "z": 40.0})
	yaw = way_a + side * TAU * now
	tail_k = lerpf(tail_k, -0.32 * side * (1.0 - smoothstep(0.8, 1.0, now)), minf(1.0, dt * 12.0))
	tail_up = lerpf(tail_up, 20.0, minf(1.0, dt * 9.0))
	var on := smoothstep(0.0, 0.12, now) * (1.0 - smoothstep(0.9, 1.0, now))
	_stance(dt, Body.STAND - 9.0 * on, 0.0, 46.0, -0.35, 7.0)
	head_a = lerpf(head_a, 0.5 * side * on, minf(1.0, dt * 8.0))
	roll = lerpf(roll, -0.10 * side * on, minf(1.0, dt * 8.0))
	for i in range(4):                                 # it hops round on its feet
		var f: Dictionary = feet[i]
		f.t = 1.0
		f.p = _home(i, p, yaw)
		f.turn = yaw
		f.up = 26.0 * on * absf(sin(t * 15.0 + (0.0 if i in [0, 3] else PI * 0.5)))
	if now > was:
		var a0 := _tail_a(was)
		var arc: float = (now - was) * TAU
		var at := p
		var s := side
		brain.land("whip", func(x):
			var d: Vector2 = x - at
			return d.length() < WHIP_R and d.length() > 95.0 and fposmod((d.angle() - a0) * s + 0.10, TAU) < arc + 0.20, bite() * 0.72, p, 80.0)
		for i in range(4):
			var a := _tail_a(lerpf(was, now, i / 4.0))
			var q := p + Vector2.from_angle(a) * rng.randf_range(200.0, WHIP_R - 15.0)
			_clods(q, Vector2.from_angle(a + side * 1.0), 10, 1.0, 0.5)
		if brain.once("rut%d" % int(now * 18.0)):
			var a := _tail_a(now)
			h.bed.leave(h.bed.TROUGH, p + Vector2.from_angle(a) * 285.0, Vector2(62, 26), 6.0, 7.0, 13.0, a + PI * 0.5)
			h.trample(p + Vector2.from_angle(a) * 285.0, 46.0)
			h.dust(p + Vector2.from_angle(a) * 300.0, 3.0, 1.0, 18.0)
			h.quake(0.35, p, 500.0)
	if t > WHIP_T + 0.45:
		yaw = wrapf(yaw, -PI, PI)
		_after()

# -------------------------------------------------------------- the ground opens

const FANS := [[-0.36, 0.0, 0.36], [-0.72, -0.36, 0.0, 0.36, 0.72]]

## Horns in, and up: cracks run out at you from there.
func _st_rake(dt: float):
	speed = move_toward(speed, 0.0, dt * 400.0)
	if t < 0.0:
		var k := _drawn()
		_tell()
		if t < -0.32:
			_face(dt, sc.player.p, 1.5)
		_walk(dt, 40.0 * (1.0 - k))
		head_a = lerpf(head_a, 0.0, minf(1.0, dt * 6.0))
		nod = lerpf(nod, 0.10 * sin(t * 24.0) * k, minf(1.0, dt * 9.0))
		_stance(dt, Body.STAND - 14.0 * k, -0.13 * k, lerpf(50.0, 3.0, smoothstep(0.0, 0.5, k)), -0.62, 7.0, 52.0)
		tail_up = lerpf(tail_up, 70.0, minf(1.0, dt * 4.0))
		if k > 0.45 and rng.randf() < 0.6:
			_clods(_rake_at(), fwd().rotated(rng.randf_range(-1.2, 1.2)), 6, 0.6, 0.5)
		return
	if not struck:
		struck = true
		for q in _furrows():
			rows.append({"a": q[0], "d": q[1], "l": q[2], "s": 0.0, "id": "row%d" % _new()})
		_hit("rake", _rake_at(), 64.0, bite() * 0.6)
		h.burst_turf(_rake_at(), 24, 1.2)
		h.bed.leave(h.bed.HOLE, _rake_at(), Vector2(105, 84), 13.0, 15.0, 18.0)
		h.bed.crown(_rake_at(), 50.0, 1.3, fwd() * 1.4, 0.5)
		_kick({"pitch": 1.1, "z": -30.0, "head_z": 150.0, "sway": 8.0, "tail_z": -120.0})
		h.quake(0.9, _rake_at(), 700.0)
		h.sound("giant_crack", 0.0)
		h.sound("giant_burst", -4.0)
	var up := 1.0 - smoothstep(0.25, 0.7, t)
	_stance(dt, Body.STAND, 0.08 * up, lerpf(50.0, 78.0, up), 0.1 * up - 0.3, 11.0)
	want_gape = 0.5 * up
	if t > 0.8:
		_after()

func _rake_at() -> Vector2:
	return p + fwd() * 205.0

## [from, way, how far]: standing rock stops a crack.
func _furrows() -> Array:
	var out: Array = []
	for a in FANS[1 if changed else 0]:
		var d := fwd().rotated(a)
		var from := _rake_at() + d * 20.0
		var l := 0.0
		while l < FURROW:
			var q := from + d * l
			if not h.crag(q, 4.0).is_empty() or drops.any(func(x): return (x.box as Rect2).grow(4.0).has_point(q)):
				break
			l += 12.0
		out.append([from, d, l])
	return out

func _rows_step(dt: float):
	for x in rows:
		var was: float = x.s
		x.s = minf(float(x.l), was + FURROW_V * dt)
		var a: Vector2 = x.a + x.d * maxf(0.0, was - 30.0)
		var b: Vector2 = x.a + x.d * float(x.s)
		brain.land(x.id, func(q): return Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < FURROW_R + 5.0, bite() * 0.55, b - x.d * 20.0, 36.0)
		if int(was / 40.0) != int(float(x.s) / 40.0):
			var q: Vector2 = b + x.d.orthogonal() * rng.randf_range(-7.0, 7.0)
			h.bed.leave(h.bed.TROUGH, q, Vector2(36, 23), 9.0, 15.0, 13.0, x.d.angle() + rng.randf_range(-0.2, 0.2))
			h.bed.crown(q, 15.0, 0.42, x.d, 0.5)
			h.burst_turf(q, 4, 0.7)
			h.trample(q, 34.0)
			sc.acts.bit("", q, h.ground(q) + 5.0, x.d * 60.0, rng.randf_range(130.0, 240.0), 1.1, rng.randf_range(0.8, 1.4), "vx_gb_hill_chip_%d" % (rng.randi() % 3))
			h.quake(0.25, q, 300.0)
	rows = rows.filter(func(x): return float(x.s) < float(x.l))

# ------------------------------------------------------------- it comes down

## Off the ground, all of it, and down where you are.
func _st_drop(dt: float):
	speed = 0.0
	want_gape = 0.1
	if t < 0.0:
		var k := _drawn()
		if t < -0.2:
			_face(dt, sc.player.p, 1.6)
		_eye(dt, sc.player.p)
		_stance(dt, lerpf(Body.STAND, 17.0, smoothstep(0.0, 0.8, k)), 0.05 * k, 40.0, -0.3, 8.0)
		sway = 0.3 * k * sin(t * 30.0)
		roll = 0.025 * k * sin(t * 34.0)
		hit_p = _drop_at(sc.player.p)
		from_p = p
		if rng.randf() < 0.4 * k:
			_shed(1)
		return
	if t < AIR:
		var u := t / AIR
		if brain.once("up"):
			h.sound("hill_roar", 0.0)
			h.sound("giant_burst", -2.0)
			h.quake(0.9, p, 700.0)
			_kick({"sway": 10.0, "tail_z": -260.0, "pitch": 0.5})
			for i in range(4):
				_clods(feet[i].p, (feet[i].p - p).normalized(), 40, 1.0, 0.8)
				h.bed.leave(h.bed.HOLE, feet[i].p, Vector2(60, 52), 8.0, 9.0, 16.0)
			_shed(10)
		if u < 0.5:
			hit_p = _drop_at(hit_p.move_toward(sc.player.p, 240.0 * dt))
		if t > AIR - TELL and brain.once("tell"):
			_told()
		p = from_p.lerp(hit_p, smoothstep(0.0, 0.92, u))
		var z := 4.0 * u * (1.0 - u)
		lift = lerpf(17.0, 6.0, u) + 165.0 * pow(z, 0.8)
		pitch = lerpf(0.26, -0.12, smoothstep(0.1, 0.85, u))
		roll = 0.05 * sin(t * 6.0)
		head_z = lerpf(head_z, lerpf(70.0, 30.0, u), minf(1.0, dt * 6.0))
		want_gape = 0.8
		tail_up = lerpf(tail_up, 26.0 + 200.0 * z, minf(1.0, dt * 8.0))
		for i in range(4):
			var f: Dictionary = feet[i]
			f.t = 1.0
			f.p = _home(i, p, yaw) + (_home(i, p, yaw) - p) * 0.10 * z
			f.turn = yaw
			f.up = maxf(0.0, (lift - 24.0) * V + 8.0 * sin(t * 12.0 + i * 1.7))
		return
	if not struck:
		struck = true
		p = hit_p
		for x in drops.filter(func(q): return (q.p as Vector2).distance_to(hit_p) < DROP_R):
			_smash(x)
		h.fell(p, 130.0, fwd())
		_hit("drop", p, DROP_R, bite() * 0.95, 60.0)
		_ring(p, DROP_R - 6.0, 360.0)
		for i in range(16):
			var d := Vector2.from_angle(TAU * i / 16.0)
			var q := p + d * Vector2(150, 125)
			h.burst_turf(q, 4, 1.2)
			_clods(q, d, 40, 1.3, 0.4)
		h.bed.leave(h.bed.HOLE, p, Vector2(250, 205), 17.0, 14.0, 26.0, yaw)
		h.bed.crown(p, 130.0, 1.7, Vector2.ZERO, 0.6)
		_cracks(p, 140.0, 11, 210.0)
		_kick({"z": -110.0, "sway": 13.0, "head_z": -200.0, "tail_z": -260.0, "pitch": -0.3})
		_shed(16)
		h.trample(p, 200.0)
		h.quake(1.7, p, 1200.0)
		h.sound("giant_slam", 4.0)
		h.sound("giant_wave", 0.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
	want_gape = 0.2
	var u := t - AIR
	for f in feet:
		f.up = 0.0
	if u < 0.6:
		_stance(dt, 5.0, 0.0, 22.0, -0.3, 12.0)
	else:
		_stance(dt, Body.STAND, 0.0, 54.0, -0.35, 5.0)
	if u > 1.15:
		_after()

## Not onto standing rock.
func _drop_at(q: Vector2) -> Vector2:
	if h.phase == "last":
		q = h.lair + (q - Vector2(h.lair)).limit_length(150.0)
	for s in h.slabs:
		if int(s.state) < 2 and q.distance_to(s.p) < 160.0:
			q = s.p + ((q - Vector2(s.p)).normalized() if q.distance_to(s.p) > 1.0 else Vector2(0, 1)) * 160.0
	return _inside(q)

func _after():
	if h.phase == "wake" or not h.fighting():
		_rest()
	else:
		_next()

## A ring running out through the ground. Roll through it, or be a long way off.
func _wave_step(dt: float):
	if wave.is_empty():
		return
	var was: float = wave.r
	var far: float = wave.far
	var now := was + WAVE * dt
	wave.r = now
	var fade: float = 1.0 - now / far
	h.bed.live(h.bed.WAVE, wave.p, Vector2.ONE * now / 0.85, 9.0 + 19.0 * fade, 4.0 + 12.0 * fade, 0.0, 0.61)
	for i in range(int(34.0 * dt * 60.0)):               # its crest breaks
		var d := Vector2.from_angle(h.bed.rng.randf() * TAU)
		if i % 11 == 0:
			h.bed.puff(d.y > 0.0, wave.p + d * now, 6.0, 34.0 + 26.0 * fade, d * 110.0, 22.0, 0.8)
		_clods(wave.p + d * now, d, 1, 0.45 + 0.4 * fade, 0.3)
	var c: Vector2 = wave.p
	if h.phase != "wake":
		brain.land(wave.id, func(x): return x.distance_to(c) > was - 8.0 and x.distance_to(c) < minf(now + 8.0, far), bite() * 0.42, c, 48.0)
	var n := int(now / 26.0)
	for i in range(n):
		if rng.randf() < 0.24:
			var q: Vector2 = c + Vector2.from_angle(TAU * i / n + rng.randf() * 0.3) * now
			if sc.visible_at(q, 20.0):
				sc.acts.bit("", q, h.ground(q) + 3.0, (q - c).normalized() * 40.0, rng.randf_range(50.0, 120.0) * (1.0 - now / far * 0.5), 0.6, rng.randf_range(0.35, 0.8), "vx_gb_hill_turf_%d" % (1 + rng.randi() % 3))
				if rng.randf() < 0.3:
					h.dust(q, 2.0, 0.6, 14.0)
	if now >= far:
		wave = {}

# ------------------------------------------------------------------- stones

func _st_shake(dt: float):
	speed = move_toward(speed, 0.0, dt * 400.0)
	_tell()
	var k := smoothstep(-warn(), -0.1, t) * (1.0 - smoothstep(0.25, 0.8, t))
	roll = 0.17 * k * sin(t * 21.0)
	nod = -0.3 * k * sin(t * 21.0)
	sway = k * sin(t * 21.0 + 1.0)
	_stance(dt, Body.STAND - 3.0, 0.0, 40.0, -0.6, 5.0)
	_eye(dt, sc.player.p, 0.4)
	if rng.randf() < 0.4 * k:
		_shed(1)
	if t >= 0.0 and not struck:
		struck = true
		_throw(2 if h.tier() < 5 else 3)
		_kick({"z": 60.0, "roll": 0.7 * side, "sway": 8.0})
	if t > 1.2:                                        # they are down by now
		roll = 0.0
		_after()

## Its back opens and spits: a blob at you, then all round you.
func _st_sap(dt: float):
	speed = move_toward(speed, 0.0, dt * 400.0)
	var k := _drawn()
	_tell()
	want_split = 1.0 if t < 1.7 else 0.12
	_eye(dt, sc.player.p, 0.5)
	if t < 0.0:
		_stance(dt, Body.STAND - 14.0 * k, 0.0, 34.0, -0.5, 5.0)
		sway = 0.25 * k * sin(t * 23.0)
		return
	var n: int = 7 if h.tier() < 5 else 9
	for i in range(n):
		if t > i * 0.17 and brain.once("s%d" % i):
			var you: Vector2 = sc.player.p
			var q := you if i % 3 == 0 else you + Vector2.from_angle(i * 2.4 + float(count)) * rng.randf_range(75.0, 140.0)
			var x := rng.randf_range(-44.0, 44.0)
			fly.append({"id": _new(), "sap": true, "a": Body.point(o, Vector3(x, 0, 84)), "p": h.inside(q, 30.0), "t": 0.0, "v": 0, "k": 1.0, "r": rng.randf() * TAU, "done": false})
			_kick({"z": -34.0, "roll": 0.25 * (1.0 if i % 2 else -1.0), "sway": 3.0})
			h.sound("giant_spit", -3.0)
			var a: Vector3 = fly[-1].a
			for _j in range(3):
				sc.acts.bit("", Vector2(a.x, a.y), a.z, Vector2.from_angle(rng.randf() * TAU) * 50.0, rng.randf_range(120.0, 230.0), 0.8, rng.randf_range(0.5, 1.0), "vx_gb_hill_sap")
	_stance(dt, Body.STAND - 5.0, 0.03, 40.0, -0.45, 7.0)
	if t > 2.3:
		_after()

func _sap_lands(x: Dictionary):
	_hit("sap%d" % int(x.id), x.p, SAP_R, bite() * 0.4, 14.0)
	pools.append({"p": x.p, "t": 0.0, "r": x.r, "id": x.id})
	h.quake(0.25, x.p, 260.0)
	h.sound("giant_gulp", -7.0)
	h.trample(x.p, 44.0)
	h.bed.leave(h.bed.HOLE, x.p, Vector2(56, 48), 6.0, 5.0, 10.0)
	for i in range(8):
		sc.acts.bit("", x.p, h.ground(x.p) + 4.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 120.0), rng.randf_range(60.0, 170.0), 0.8, rng.randf_range(0.6, 1.3), "vx_gb_hill_sap")

## It burns whoever stands in it.
func _pools_step(dt: float):
	for x in pools:
		x.t = float(x.t) + dt
		if float(x.t) < POOL_T - 0.6 and h.fighting() and not sc.dead and not h.hold() and float(sc.player.roll) <= 0.0 and sc.player.p.distance_to(x.p) < POOL_R and sc.t - float(told.get("burn", -9.0)) > 0.45:
			told["burn"] = sc.t
			sc.hurt_player(bite() * 0.09, x.p, true)
	pools = pools.filter(func(x): return float(x.t) < POOL_T)

func _throw(n: int):
	h.sound("giant_burst", -4.0)
	var lead: Vector2 = sc.player.p + (sc.player.get("vel", Vector2.ZERO) as Vector2) * 0.55
	for i in range(stones.size()):
		if n <= 0 or not stones[i]:
			continue
		stones[i] = false
		n -= 1
		var s: Array = Body.STONES[i]
		var at: Vector2 = lead if fly.is_empty() else lead + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(90.0, 150.0)
		at = h.inside(at, 40.0)
		for _k in range(8):                              # not into standing rock, nor onto the last one
			if h.crag(at, 34.0).is_empty() and not drops.any(func(x): return (x.p as Vector2).distance_to(at) < 60.0):
				break
			at = h.inside(at + Vector2.from_angle(rng.randf() * TAU) * 70.0, 40.0)
		fly.append({"id": _new(), "a": Body.on_shell(o, s[0], s[1], s[2]), "p": at, "t": -0.08 * fly.size(), "v": i % 2, "k": float(s[3]), "r": rng.randf() * TAU, "done": false})

func _stones_step(dt: float):
	for x in fly:
		x.t = float(x.t) + dt
		if float(x.t) >= FLY and not x.done:
			x.done = true
			if x.has("sap"):
				_sap_lands(x)
			else:
				_stone_lands(x)
	fly = fly.filter(func(x): return not x.done)

func _stone_lands(x: Dictionary):
	_hit("stone%d" % int(x.get("id", 0)), x.p, 46.0, bite() * 0.45)
	h.burst_turf(x.p, 12, 1.0)
	h.bed.leave(h.bed.HOLE, x.p, Vector2(66, 56), 9.0, 7.0, 18.0)
	h.bed.crown(x.p, 22.0, 0.55, Vector2.ZERO, 0.6)
	h.quake(0.6, x.p, 320.0)
	h.sound("giant_stone", 0.0)
	h.trample(x.p, 44.0)
	if drops.size() >= DROPS:
		_smash(drops[0])
	var half := Vector2(20.0, 13.0) * float(x.k)
	var box := Rect2((x.p as Vector2) - half, half * 2.0)
	drops.append({"p": x.p, "v": x.v, "k": x.k, "r": x.r, "box": box, "t": sc.t})
	sc.solids.append(box)
	for who in [sc.player] + sc.allies:                 # nobody ends up inside it
		if box.grow(9.0).has_point(who.p):
			who.p = Vector2(who.p.x, box.end.y + 10.0)

func _smash(x: Dictionary):
	drops = drops.filter(func(y): return not is_same(y, x))
	sc.solids.erase(x.box)
	h.stones_fly(x.p, 14, fwd() * 90.0)
	h.sound("giant_stone", 1.0)

## Does something solid stand between its head and q?
func sheltered(q: Vector2) -> bool:
	var a := Vector2(o.head.x, o.head.y)
	var d := q - a
	for x in drops:
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(x.p, a, q)
		if c.distance_to(x.p) < 24.0 * float(x.k) + 4.0 and (x.p - a).dot(d) > 0.0:
			return true
	for s in h.slabs:
		if int(s.state) < 2:
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(s.p, a, q)
			if absf(c.x - s.p.x) < 44.0 and absf(c.y - s.p.y) < 28.0:
				return true
	return false

# ------------------------------------------------------- it changes, it runs

func _burst():
	split_open()
	move = ""
	_to("burst")
	want_split = 1.0

## The scutes that held its shell together are gone, broken by you (then so is
## the shell) or burst off.
func split_open():
	changed = true
	brain.stop()
	brain.recent = []
	brain.mags()
	wary = 0
	_kick({"z": 90.0, "pitch": 0.7, "sway": 12.0, "tail_z": 260.0, "head_z": 120.0})
	h.sound("hill_roar", 2.0)
	h.sound("giant_crack", 1.0)
	sc.g.notify("%s's shell has split along the spine. It has new tricks now, and its back lies open when it is winded" % h.terms.name, Color("#ff8a4a"))
	if ride.whole() == 0 and not broken("shell"):
		part.shell = 0.0
		_break("shell")
	for i in range(ride.plate.size()):
		ride.plate[i] = 0.0

func _st_burst(dt: float):
	speed = 0.0
	_eye(dt, sc.player.p)
	var k := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.7, 2.2, t))
	_stance(dt, Body.STAND + 5.0, 0.12 * k, 76.0, 0.15 * k, 5.0)
	want_gape = k
	roll = 0.05 * k * sin(t * 24.0)
	h.quake(0.5 * k, p, 900.0)
	if t < 0.7:
		_shed(4)
		if rng.randf() < 0.5:
			sc.acts.bit("", p + fwd() * rng.randf_range(-90, 90), h.ground(p) + 150.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 170.0), rng.randf_range(120.0, 240.0), 1.4, rng.randf_range(0.7, 1.4), "vx_gb_hill_chip_%d" % (rng.randi() % 3))
	if t > 2.2:
		roll = 0.0
		_next()

func _run():
	h.fled("run")
	h.refilled = false
	wave = {}
	brain.stop()
	brain.recent = []
	brain.mags()
	move = ""
	var c: Vector2 = h.field.get_center()
	var x: float = h.field.size.x * (0.33 if sc.player.p.x < c.x else -0.33)
	way_pts = [_inside(c + Vector2(x, h.field.size.y * 0.1)), h.lair]
	want_split = 0.12
	_to("run")
	h.sound("hill_hurt", 2.0)
	sc.g.notify("It's had enough. It's limping for the rock wall: reload, take the second box at the camp, follow the sap", Color("#8fe07a"))

func _st_run(dt: float):
	want_gape = 0.2
	var at: Vector2 = way_pts[0]
	var far: float = p.distance_to(sc.player.p)
	var off := _face(dt, at, 1.3)
	var limp := absf(sin(sc.t * 3.4))
	_walk(dt, (175.0 if far < 520.0 else 60.0) * (0.55 + 0.45 * limp) * (0.25 if off > 0.8 else 1.0))
	_eye(dt, at)
	_stance(dt, Body.STAND - 6.0 * (1.0 - limp), -0.05 * (1.0 - limp), 40.0, -0.55, 6.0)
	roll = 0.07 * (1.0 - limp)
	if wounds.is_empty() or (wounds[-1].p as Vector2).distance_to(p) > 46.0:
		wounds.append({"p": p + Vector2(rng.randf_range(-26, 26), rng.randf_range(-16, 16)), "t": 0.0, "k": rng.randf_range(0.8, 1.5), "a": rng.randf() * TAU})
		if wounds.size() % 5 == 0:
			h.sound("hill_groan", -5.0)
	if p.distance_to(at) < 40.0:
		if way_pts.size() > 1:
			way_pts.pop_front()
			return
		speed = move_toward(speed, 0.0, dt * 500.0)
		if far < 460.0:
			h.to("last")
			_to("last")
			t = -1.2
			h.sound("hill_call", 0.0)

## At bay, its back to the cliff: it roars, and what comes near it stamps on.
func _st_last(dt: float):
	speed = move_toward(speed, 0.0, dt * 400.0)
	want_split = 0.12
	roll = lerpf(roll, 0.0, minf(1.0, dt * 4.0))
	nod = lerpf(nod, 0.0, minf(1.0, dt * 4.0))
	want_gape = 0.15
	var you: Vector2 = sc.player.p
	var off := _face(dt, you, 1.5)
	_eye(dt, you)
	_stance(dt, Body.STAND - 3.0, 0.0, 50.0, -0.4)
	_leash()
	if t < 0.5 or off > 0.35 and t < 2.0 or sc.dead:
		return
	_next()

const CONE := 0.42
const GALE := 470.0

func _st_roar(dt: float):
	var w := warn()
	var you: Vector2 = sc.player.p
	if reel > 0.0:                                     # something went off in its throat
		reel -= dt
		_stance(dt, 8.0, -0.06, 12.0, -0.3, 5.0)
		nod = 0.25 * sin(sc.t * 8.0)
		want_gape = 0.6 + 0.2 * sin(sc.t * 9.0)
		if reel <= 0.0:
			_rest()
		return
	if t < 0.0:                                        # the breath
		var k := 1.0 + t / w
		_face(dt, you, 1.5)
		_eye(dt, you)
		_stance(dt, Body.STAND + 2.0, 0.10 * k, 70.0, 0.05, 5.0, 40.0)
		want_gape = 0.2 + 0.5 * k
		return
	var life: float = 3.4 * h.by_tier(OPEN)
	var u := t
	if not struck:
		struck = true
		h.sound("hill_roar", 4.0)
		_kick({"z": -60.0, "pitch": -0.5, "head_x": 150.0, "sway": 6.0, "tail_z": 180.0})
		sc.feel.hold = maxf(float(sc.feel.hold), 0.05)
	want_gape = 1.0
	_face(dt, you, 0.45)
	head_a = lerpf(head_a, clampf(angle_difference(yaw, (you - p).angle()), -0.6, 0.6), minf(1.0, dt * 1.2))
	_stance(dt, Body.STAND - 4.0, 0.02, 58.0 + 2.0 * sin(sc.t * 30.0), 0.28, 7.0, 56.0)
	h.quake(0.55, p, 900.0)
	var m := _mouth_p()
	var dir := Vector2(look.x, look.y).normalized()
	for who in [sc.player] + sc.allies:
		var d: Vector2 = who.p - m
		if d.length() < GALE and absf(angle_difference(dir.angle(), d.angle())) < CONE and not sheltered(who.p):
			if is_same(who, sc.player) and sc.dead:
				continue
			who.p = sc._move(who.p, d.normalized() * 105.0 * dt, 5.0)
			if is_same(who, sc.player) and float(who.roll) <= 0.0 and sc.t - float(told.get("gale", -9.0)) > 0.42:
				told["gale"] = sc.t
				sc.hurt_player(bite() * 0.13, m, true)
	for _i in range(4):                                 # grass, grit and leaves on the wind
		var a := dir.angle() + rng.randf_range(-CONE, CONE)
		var r := rng.randf_range(20.0, 330.0)
		var q := m + Vector2.from_angle(a) * r
		var v := Vector2.from_angle(a) * rng.randf_range(300.0, 520.0)
		sc.acts.bit("", q, h.ground(q) + rng.randf_range(6.0, 60.0), v, rng.randf_range(10.0, 70.0), 0.45, rng.randf_range(0.25, 0.6), "vx_gb_hill_turf_3" if rng.randf() < 0.6 else "vx_act_chip")
	if rng.randf() < 0.35:
		var q := m + dir.rotated(rng.randf_range(-CONE, CONE)) * rng.randf_range(60.0, 360.0)
		h.dust(q, 3.0, rng.randf_range(0.5, 1.0), 6.0)
		h.trample(q, 26.0)
		h.bed.leave(h.bed.TROUGH, q, Vector2(46, 13), 2.0, 4.0, 7.0, (q - m).angle())
	_clods(m + dir.rotated(rng.randf_range(-CONE, CONE)) * rng.randf_range(40.0, 300.0), dir, 7, 1.5, 0.12)
	if u > life:
		want_gape = 0.1
		_after()

func _mouth_p() -> Vector2:
	var q := Body.skull_at(o, Vector3(48, 0, -4))
	return Vector2(q.x, q.y)

# ----------------------------------------------------------------- being hit

func _solid_body() -> bool:
	return lift < 16.0 or tumble > 0.0

## You can run between its legs, but not through them, nor through it when it's down.
func _push():
	for who in ([] if ride.going() else [sc.player]) + sc.allies:
		if who.has("down") and bool(who.down):
			continue
		if _solid_body():
			var q: Vector2 = (who.p - p).rotated(-yaw)
			var r := Vector2(Body.LX, Body.WY) * V * 1.02
			var e := (q / r).length()
			if e < 1.0 and st != "stir" or e < 1.0 and t > 3.0:
				var to: Vector2 = q / maxf(e, 0.05)
				who.p = _shift(who.p, p + to.rotated(yaw))
		if st == "sleep" or (st == "stir" and t < 5.0):
			continue
		if st in ["dead", "stun", "dying"]:
			var hd := Vector2(o.head.x, o.head.y) + Vector2(look.x, look.y) * 50.0
			var a := Vector2(o.head.x, o.head.y)
			var c := Geometry2D.get_closest_point_to_segment(who.p, a, hd)
			if c.distance_to(who.p) < 34.0:
				who.p = _shift(who.p, c + ((who.p - c).normalized() if c.distance_to(who.p) > 0.5 else Vector2(0, 1)) * 34.0)
		for f in feet:
			var d: Vector2 = who.p - f.p
			if d.length() < 21.0 and float(f.up) < 14.0:
				who.p = _shift(who.p, f.p + (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * 21.0)

func _shift(from: Vector2, to: Vector2) -> Vector2:
	return sc._move(from, (to - from).limit_length(9.0), 5.0)

func _spot(q: Vector3, key: String, r: float):
	var gz: float = h.ground(Vector2(q.x, q.y))
	spots.append([Vector2(q.x, q.y - (q.z - gz - sc.GUN_H) * sc.vox.view_tan), key, q, r])

func _aim_points():
	spots = []
	mouth = Vector2.INF
	if st in ["dead", "sleep", "none"]:
		return
	if not bool(o.neck):
		return
	if ride.going():
		spots = ride.spots()
		return
	if lies:
		for x in [-56.0, -20.0, 20.0, 56.0]:
			_spot(Body.point(o, Vector3(x, 0, 2)), "belly", 48.0)
	if h.phase == "last":
		_spot(Body.skull_at(o, Vector3(34, 0, -12)), "throat", 22.0)
	_spot(Body.skull_at(o, Vector3(24, 0, 8)), "brow", 34.0)
	_spot(Body.skull_at(o, Vector3(50, 0, 2)), "brow", 25.0)
	for s in [-1.0, 1.0]:
		_spot(Body.skull_at(o, Vector3(22, 54 * s, 9)), "horns", 17.0)
	_spot((o.head as Vector3).lerp(Body.point(o, Body.NECK), 0.5), "hide", 28.0)
	if bool(o.legs):
		for i in range(4):
			var b := Body.bones(o, i)
			_spot(b[1], "knees" if i < 2 else "hide", 19.0)
			_spot((b[1] as Vector3).lerp(b[2], 0.6), "hide", 14.0)
	for x in ([] if tumble > 0.5 else [-52.0, 0.0, 52.0]):
		_spot(Body.point(o, Vector3(x, 0, 56)), "shell", 62.0 if x == 0.0 else 54.0)
	if split > 0.4 and tumble < 0.3:
		for x in [-48.0, -16.0, 16.0, 48.0]:
			_spot(Body.point(o, Vector3(x, 0, 78)), "spine", 27.0)
	if gape > 0.4:
		var m := Body.skull_at(o, Vector3(42, 0, -5))
		mouth = Vector2(m.x, m.y - (m.z - h.ground(Vector2(m.x, m.y)) - sc.GUN_H) * sc.vox.view_tan)

func shot(b: Dictionary, q: Vector2):
	var best := INF
	var at: Array = []
	if mouth != Vector2.INF and gape > 0.45 and Geometry2D.get_closest_point_to_segment(mouth, b.p, q).distance_to(mouth) < 26.0:
		best = 0.0
		at = [mouth, "mouth"]
	for x in spots:
		var d: float = (x[0] as Vector2).distance_squared_to(b.p)
		if str(x[1]) in ["shell"]:
			d += 9000.0                                   # what lies over the shell is hit first
		if d < best and Geometry2D.get_closest_point_to_segment(x[0], b.p, q).distance_to(x[0]) < float(x[3]):
			best = d
			at = x
	if at.is_empty() or (b.get("wild", []) as Array).has(at[1]):
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var hit: Vector2 = Geometry2D.get_closest_point_to_segment(at[0], b.p, q)
	var k := _strike(str(at[1]), float(b.dmg) * (brain.bonus() if bool(b.get("player", true)) else 1.0))
	if k > 0.45:
		sc.acts.splash(hit - dir * 10.0, dir.angle(), sc.GUN_H)
		sc.acts.chips(hit - dir * 12.0, -dir, 2, sc.GUN_H, "vx_gb_hill_sap" if at[1] in ["spine", "mouth"] else "vx_act_ember", 0.4)
	else:
		sc.acts.chips(hit - dir * 12.0, -dir, 2, sc.GUN_H, "vx_act_spark" if at[1] != "shell" else "vx_gb_hill_turf_3", 0.5)
		if at[1] in ["horns", "brow"] and rng.randf() < 0.3:
			h.sound("foot_ricochet", -8.0)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [at[1]]
	else:
		b.life = -1.0

func on_line(a: Vector2, b: Vector2) -> bool:
	return spots.any(func(x): return Geometry2D.get_closest_point_to_segment(x[0], a, b).distance_to(x[0]) < float(x[3]))

## How much of a round gets through, by where it lands.
func soft(key: String) -> float:
	var k := 0.3
	match key:
		"mouth":
			k = 1.6 if h.phase == "last" else 0.8
		"spine":
			k = 1.1
		"plate0", "plate1", "plate2", "belly":
			k = 1.0
		"throat":
			k = 0.5
		"brow":
			k = 0.6 if broken("brow") else 0.2
		"horns":
			k = 0.35 if broken("horns") else 0.15
		"knees":
			k = 0.65 if broken("knees") else 0.55
		"shell":
			k = 0.55 if broken("shell") else 0.08
	if st in HEADS or reel > 0.0 or lies:
		k = maxf(k, {"brow": 1.0, "hide": 0.85, "horns": 0.7, "knees": 0.8}.get(key, k))
	elif h.phase == "last" and key != "mouth":
		k *= 0.65
	if h.phase == "wake" and not st in HEADS:
		return minf(k, 0.05)
	return brain.worth("throat" if key == "mouth" else key, k)

func _strike(key: String, dmg: float) -> float:
	var k := soft(key)
	if k > 0.45:
		sc.feel.mark("hit")
	_wound(dmg * k)
	if key.begins_with("plate"):
		ride.hurt(int(key.right(1)), dmg * k)
	elif brain.hurt_own("throat" if key == "mouth" else key, dmg * k):
		h.sound("giant_crack", 2.0)
		h.sound("hill_hurt", 1.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
		flash = 1.0
	var on: String = {"mouth": "brow", "spine": "shell"}.get(key, key)
	if part.has(on) and not broken(on):
		part[on] = float(part[on]) - dmg * maxf(k * (0.5 if key == "spine" else 1.0), 0.3 if key != "shell" else 0.16)
		if broken(on):
			_break(on)
	return k

func _wound(dmg: float):
	flash = maxf(flash, 0.35)
	if h.phase == "fight":                             # one part of the fight never runs into the next
		var low := top * (FLEE if changed else TURN)
		if hp - dmg <= low and hp > low - 1.0:
			dmg = maxf(0.0, hp - low)
			wane = minf(wane, 0.5)
			if st == "stun":
				t = maxf(t, -0.9)
	if h.phase in ["fight", "wake"] and hp - dmg <= top * 0.02:
		dmg = maxf(0.0, hp - top * 0.02)               # it dies at the cliff, not before
	if h.phase == "run":
		hp = maxf(minf(hp, top * 0.2), hp - dmg * 0.2)
		return
	hp -= dmg
	if hp <= 0.0 and not st in ["dying", "dead"]:
		_die()

func _break(key: String):
	h.sound("giant_crack", 2.0)
	h.sound("hill_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if str(x[1]) == key:
			var at: Vector3 = x[2]
			for i in range(5):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.8, 1.7), "vx_gb_hill_chip_%d" % (rng.randi() % 3))
	var say := {"brow": "Its brow is broken: it can't charge twice in a row now", "knees": "Its knee is broken: slower charges, and no more stamping or jumping", "horns": "Its horns are broken: it can't hook you or split the ground any more", "shell": "Its shell is broken: no more stones or sap off its back"}
	sc.g.notify(str(say[key]), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)
	if key == "knees" and (st in ["prowl", "close", "paw", "charge", "stamp", "tread", "last"] or st == "drop" and t < 0.0) or key == "horns" and st in ["hook", "rake"]:
		speed = 0.0                                     # it goes down on it
		brain.stop()
		move = ""
		_to("stun")
		side = 1.0 if rng.randf() < 0.5 else -1.0
		t = -2.4 * h.by_tier(OPEN)
		if h.phase == "last":
			reel = 0.0

func swing(r: float, arc: float, dmg: float) -> bool:
	for x in spots:
		var c: Vector3 = x[2]
		var d := Vector2(c.x, c.y) - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) and (ride.on() or c.z - h.ground(Vector2(c.x, c.y)) < 95.0) and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			_strike(str(x[1]), dmg * brain.bonus())
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	if ride.going():
		for x in ride.spots():
			var gd: float = (x[0] as Vector2).distance_to(at)
			if gd < r + float(x[3]) and str(x[1]) != "spine":
				_strike(str(x[1]), dmg * (1.0 - 0.5 * gd / (r + float(x[3]))))
		return
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + float(x[3]) and c.z - h.ground(Vector2(c.x, c.y)) < 170.0:
			var on: String = {"spine": "shell"}.get(str(x[1]), str(x[1]))
			best[on] = minf(float(best.get(on, INF)), gd / (r + float(x[3])))
	for key in best:                                   # a charge cracks what rounds don't
		var k: float = 1.0 - 0.5 * float(best[key])
		if part.has(key) and not broken(key):
			part[key] = float(part[key]) - dmg * k * 0.8
			if broken(key):
				_break(key)
	if not best.is_empty():
		_wound(dmg * maxf(0.35, open()) * (1.0 - 0.5 * float(best.values().min())))

## A grenade that crosses its open mouth goes down.
func _gulp(dt: float):
	if gulp > 0.0:
		gulp -= dt
		if gulp <= 0.0:
			h.sound("explode", 0.0)
			h.sound("hill_hurt", 2.0)
			h.quake(1.0, sc.player.p, 900.0)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.14)
			var m := Body.skull_at(o, Vector3(50, 0, -4))
			for i in range(7):
				sc.acts.smoke(Vector2(m.x, m.y) + Vector2.from_angle(rng.randf() * TAU) * 18.0, m.z, 1.5)
			for i in range(16):
				sc.acts.bit("", Vector2(m.x, m.y), m.z, Vector2(look.x, look.y).rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(60.0, 220.0), rng.randf_range(-20.0, 120.0), 1.1, rng.randf_range(0.5, 1.1), "vx_act_ember" if i % 3 else "vx_gb_hill_sap")
			flash = 1.0
			if st != "dying":
				brain.stop()
				_to("roar")
				struck = true
				reel = 3.2 * h.by_tier(OPEN)
				_wound(top * 0.05)
		return
	if gape < 0.45 or mouth == Vector2.INF or st != "roar" or reel > 0.0:
		return
	for nd in sc.nades:
		if not bool(nd.player) or str(nd.kind) != "shock" and str(nd.kind) in sc.Boosts.HARMLESS:
			continue
		var q: Vector2 = nd.p - Vector2(0, (sc.nade_z(nd) - sc.GUN_H) * sc.vox.view_tan)
		if q.distance_to(mouth) < 42.0 or (nd.p as Vector2).distance_to(_mouth_p()) < 36.0:
			sc.nades.erase(nd)
			gulp = 0.5
			want_gape = 0.0
			h.sound("giant_gulp", 0.0)
			return

func _allies():
	if ride.going() or (open() < 0.3 and st != "roar") or spots.is_empty() or not h.fighting():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var x: Array = spots[0]
		var d: Vector2 = (x[0] as Vector2) - a.p
		if d.length() < 430.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

# ----------------------------------------------------------------- its end

func _die():
	hp = 0.0
	tumble = 0.0
	lies = false
	fly = []
	wave = {}
	rows = []
	brain.stop()
	reel = 0.0
	_to("dying")
	h.sound("hill_death", 3.0)
	h.quake(1.2, sc.player.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.3)

## It tries to rise once more, its forelegs go, and it settles back into a hill.
func _st_dying(dt: float):
	speed = 0.0
	want_split = 0.5 if changed else 0.0
	if t < 1.7:
		var k := sin(clampf(t / 1.7, 0.0, 1.0) * PI)
		_stance(dt, Body.STAND + 14.0 * k, 0.3 * k, 74.0, 0.35, 5.0)
		roll = 0.09 * sin(t * 7.0)
		want_gape = 0.95
		for i in range(2):
			feet[i].up = 60.0 * k
		h.quake(0.3, p)
		return
	want_gape = 0.22
	for i in range(2):
		feet[i].up = maxf(0.0, float(feet[i].up) - dt * 260.0)
	var u := clampf((t - 1.7) / 0.9, 0.0, 1.0)
	var fall := ease(u, 2.4)
	lift = lerpf(Body.STAND, -20.0, fall)
	pitch = lerpf(pitch, -0.05, minf(1.0, dt * 5.0))
	roll = lerpf(roll, 0.08 * side, minf(1.0, dt * 4.0))
	head_z = lerpf(head_z, 34.0, minf(1.0, dt * 6.0))
	tilt = lerpf(tilt, -0.1, minf(1.0, dt * 5.0))
	nod = lerpf(nod, 0.28 * side, minf(1.0, dt * 3.0))
	head_a = lerpf(head_a, 0.25 * side, minf(1.0, dt * 3.0))
	tail_up = lerpf(tail_up, 8.0, minf(1.0, dt * 3.0))
	if u >= 1.0 and not struck:
		struck = true
		h.quake(1.6, sc.player.p, 1200.0)
		h.sound("giant_slam", 4.0)
		for i in range(14):
			var q: Vector2 = p + (Vector2.from_angle(TAU * i / 14.0) * Vector2(Body.LX, Body.WY) * V).rotated(yaw)
			h.burst_turf(q, 5, 1.1)
			_clods(q, (q - p).normalized(), 40, 1.1, 0.5)
		h.bed.leave(h.bed.WAVE, p, Vector2(170, 170), 16.0, 7.0, 1.3, 0.0, 2.6)
		h.bed.leave(h.bed.HOLE, p, Vector2(270, 215), 11.0, 5.0, 40.0, yaw)
		_cracks(p, 150.0, 9, 150.0)
		_shed(14)
	if t > 3.8:
		shut = true
	if t > 5.2:
		_lie_dead()
		h.killed()

func _lie_dead():
	if h.terms.has("lie"):
		var q: Array = h.terms.lie
		p = Vector2(float(q[0]), float(q[1]))
		yaw = float(q[2])
		_plant()
	h.terms.lie = [p.x, p.y, yaw]
	if hp <= 0.0:
		h.terms.broken = broken_parts()
	hp = 0.0
	shut = true
	lift = -20.0
	pitch = -0.05
	roll = 0.08 * side
	nod = 0.28 * side
	head_a = 0.25 * side
	head_z = 34.0
	tilt = -0.1
	gape = 0.22
	want_gape = 0.22
	tail_up = 8.0
	taken = bool(h.terms.get("taken", false))
	st = "dead"
	t = 0.0
	_pose()

func loot_at() -> Dictionary:
	if st != "dead" or taken:
		return {}
	var hd: Vector3 = Body.skull_at(o, Vector3(40, 0, 0))
	return {"p": sc.clear_spot(Vector2(hd.x, hd.y + 44.0))}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

# ----------------------------------------------------------------- drawing

func marks() -> Array:
	var out: Array = []
	var k := clampf(1.0 + t / maxf(windup, 0.1), 0.0, 1.0)
	match st:
		"over":
			if t < OVER_T:
				out.append({"p": hit_p, "r": DROP_R, "id": "over", "k": t / OVER_T})
		"paw":
			out.append({"p": p + fwd() * 60.0, "to": aim_to + fwd() * NOSE * 0.6, "r": LANE, "k": k})
		"charge":
			out.append({"p": p + fwd() * 60.0, "to": aim_to + fwd() * NOSE * 0.6, "r": LANE, "k": 1.0})
		"stamp":
			if t < 0.0:
				out.append({"p": _stamp_at(), "r": STAMP_R, "k": k, "id": move})
				out.append({"p": _stamp_at(), "r": WAVE_R, "k": k, "wait": true})
		"tread":
			var n := _beat_n()
			if n < 3:
				out.append({"p": hit_p, "r": TREAD_R, "id": "tread%d" % n, "k": clampf(1.0 - (float(beats[n]) - t) / 0.75, 0.0, 1.0)})
		"hook":
			if t < 0.07:
				out.append({"p": _hook_at(), "r": HOOK_R, "k": k, "id": move})
		"whip":
			var q := _spun()
			if q < 0.96:
				out.append({"p": p, "r": WHIP_R, "a0": _tail_a(q), "a1": _tail_a(0.965), "k": k, "way": side})
		"rake":
			if t < 0.0:
				for q in _furrows():
					if float(q[2]) > 20.0:
						out.append({"p": q[0], "to": q[0] + q[1] * float(q[2]), "r": FURROW_R, "k": k, "front": 0.0})
		"drop":
			if t < AIR:
				out.append({"p": hit_p, "r": DROP_R, "id": move, "k": clampf((t + windup) / (windup + AIR), 0.0, 1.0)})
				out.append({"p": hit_p, "r": 360.0, "k": clampf((t + windup) / (windup + AIR), 0.0, 1.0), "wait": true})
	for x in rows:
		out.append({"p": x.a + x.d * maxf(0.0, float(x.s) - 20.0), "to": x.a + x.d * float(x.l), "r": FURROW_R, "k": 1.0, "front": 1.0})
	if not wave.is_empty():
		out.append({"p": wave.p, "r": float(wave.r), "k": 1.0, "ring": true})
	for x in fly:
		out.append({"p": x.p, "r": SAP_R if x.has("sap") else 46.0, "k": clampf(float(x.t) / FLY, 0.0, 1.0)})
	return out

## The ring in the ground, and the reach of its roar.
func fx(ci: CanvasItem, vt: float):
	if not wave.is_empty():
		var c: Vector2 = wave.p - Vector2(0, h.ground(wave.p) * vt)
		var f := 1.0 - float(wave.r) / float(wave.far)
		h.after.wave(ci, c, float(wave.r), f)
	if st == "roar" and reel <= 0.0 and t > 0.0:
		var m := _mouth_p() - Vector2(0, h.ground(p) * vt)
		var a := Vector2(look.x, look.y).angle()
		var on := clampf(t * 4.0, 0.0, 1.0)
		var from := mouth if mouth != Vector2.INF else m    # its head is high up: draw it from the mouth you see
		var pts := PackedVector2Array([from])
		for i in range(17):
			pts.append(m + Vector2.from_angle(a - CONE + CONE * 2.0 * i / 16.0) * GALE)
		ci.draw_colored_polygon(pts, Color(h.after.tone, 0.16 * on))      # the dust it blows before it
		if on > 0.0:
			for i in range(5):                             # rings of sound going out
				var r := fmod(sc.t * 520.0 + i * GALE / 5.0, GALE)
				ci.draw_arc(m, r, a - CONE * 0.95, a + CONE * 0.95, 20, Color(1.0, 0.95, 0.8, 0.30 * on * (1.0 - r / GALE)), 3.0)

## How far the turf banked round it has gone down: 0 asleep, 26 when it is off its bed.
func _sunk() -> float:
	return 0.0 if st == "sleep" else smoothstep(4.3, 5.1, t) * 26.0 if st == "stir" else 26.0

func draw(v):
	var low := func(q: Vector2) -> float: return h.ground(q) + 1.0
	for x in prints:
		if sc.visible_at(x.p, 60.0):
			v.put("vx_gb_hill_print", x.p, float(x.a), 1.0, Color(0, 0, 0, 1), h.ground(x.p) - 2.0, x.p.y - 60.0)
	for x in wounds:
		if sc.visible_at(x.p, 24.0):
			var gz: float = h.ground(x.p)
			var fade := clampf((70.0 - float(x.t)) / 12.0, 0.0, 1.0)
			v.put("vx_gb_hill_sap", x.p, x.a, 1.2 * float(x.k) * (0.4 + 0.6 * fade), Color(0, 0, 0.1, 1), gz - 0.5, x.p.y - 30.0)
			if fposmod(float(x.p.x), 3.0) < 1.0:
				v.add_light(x.p, gz + 5.0, 40.0, Color(0.8, 1.0, 0.35), 0.5 * fade)
	if not bed.is_empty() and sc.visible_at(bed.p, 260.0):
		for k in range(2):
			var q: Vector2 = bed.p + Vector2.from_angle(bed.yaw) * 64.0 * V * (1.0 if k == 0 else -1.0)
			v.put("vx_gb_hill_bed_%d" % k, q, float(bed.yaw) + (0.0 if k == 0 else PI), 1.0, Color(0, 0, 0, 1), h.ground(bed.p) - 1.0, bed.p.y - 230.0)
	for x in drops:
		if sc.visible_at(x.p, 60.0):
			v.put("vx_gb_hill_boulder_%d" % int(x.v), x.p, float(x.r), 1.05 * float(x.k), Color(0, 0, 0, 1), h.ground(x.p) - 4.0, x.p.y + 4.0)
	for x in pools:
		if sc.visible_at(x.p, 60.0):
			var gz: float = h.ground(x.p)
			var k := smoothstep(0.0, 0.2, float(x.t)) * (1.0 - smoothstep(POOL_T - 0.9, POOL_T, float(x.t)))
			v.put("vx_gb_hill_pool_%d" % (int(x.id) % 2), x.p, float(x.r), (0.55 + 0.55 * k) * smoothstep(0.0, 0.1, k), Color(0, 0, 0.1 + 0.06 * sin(sc.t * 5.0 + float(x.r)), 1), gz - 1.0 - 2.5 * (1.0 - k), x.p.y - 46.0)
			v.add_light(x.p, gz + 10.0, 105.0, Color(0.85, 1.0, 0.3), (0.75 + 0.15 * sin(sc.t * 7.0 + float(x.r))) * k)
	for x in fly:
		var u := clampf(float(x.t) / FLY, 0.0, 1.0)
		var a: Vector3 = x.a
		if x.has("sap"):
			if float(x.t) > 0.0:
				var c := Vector2(a.x, a.y).lerp(x.p, u)
				var cz := lerpf(a.z, h.ground(x.p), u) + sin(u * PI) * 150.0
				var go := Vector3(x.p.x - a.x, x.p.y - a.y, h.ground(x.p) - a.z + cos(u * PI) * PI * 150.0).normalized()      # it flies nose first
				v.put_limb("vx_gb_hill_blob", Vector3(c.x, c.y, cz), Body.Limbs.aim(go), Vector3(8, 0, 12.5), 0.95, 0.12, c.y + 60.0)
				v.add_light(c, cz, 80.0, Color(0.85, 1.0, 0.3), 0.9)
			continue
		var q := Vector2(a.x, a.y).lerp(x.p, u)
		var z := lerpf(a.z, h.ground(x.p), u) + sin(u * PI) * 120.0
		v.put_limb("vx_gb_hill_boulder_%d" % int(x.v), Vector3(q.x, q.y, z), Basis(Vector3(0.6, 0.8, 0).normalized(), sc.t * 5.0 + float(x.r)), Vector3(0, 0, 11), 1.05 * float(x.k), 0.0, q.y + 40.0)
	if st == "none" or not sc.visible_at(p, 420.0):
		return
	var sink := _sunk()
	if sink < 26.0:
		for b in Body.banks(p, yaw):
			var over: float = b[4]
			v.put(b[0], b[1], b[2], b[3], Color(0, 0, 0, 1), h.ground(b[1]) + over - sink * (1.0 + over / 14.0), b[1].y if over == 0.0 else _order() + (0.29 if b[1].y > p.y else 0.03) + (b[1].y - p.y) * 0.00002)      # in front of the shell and the ground on it, behind what grows there
	o.ground = low
	o.order = _order()
	Body.draw(v, o)
	ride.draw(v)
	if not ride.going():
		brain.shine(v, {"brow": Body.skull_at(o, Vector3(24, 0, 12)), "throat": Body.skull_at(o, Vector3(40, 0, -8))})
	if not shut and bool(o.neck):
		var e := Body.skull_at(o, Vector3(42, 0, 8))
		v.add_light(Vector2(e.x, e.y), e.z, 80.0, Color(0.85, 1.0, 0.4), 0.7)
	if gape > 0.5:
		var m := Body.skull_at(o, Vector3(40, 0, -6))
		v.add_light(Vector2(m.x, m.y), m.z, 120.0, Color(0.8, 1.0, 0.35), 0.9 * gape)

func shade():
	for x in fly:
		sc._shadow(x.p, 24.0, 0.75 * clampf(float(x.t) / FLY, 0.0, 1.0))
	for x in drops:
		sc._shadow(x.p, 34.0 * float(x.k), 0.7)
	if st == "none" or not sc.visible_at(p, 420.0):
		return
	var up := maxf(0.0, lift) * V
	for x in [-80.0, -28.0, 28.0, 80.0]:
		sc._shadow(p + fwd() * x + Vector2(0.42, 0.3) * up * 0.6, 112.0 if absf(x) < 50.0 else 92.0, clampf(0.8 - up / 260.0, 0.25, 0.8))
	if bool(o.neck):
		var hd: Vector3 = o.head
		var c := Vector2(hd.x, hd.y) + Vector2(look.x, look.y) * 44.0
		sc._shadow(c + Vector2(0.42, 0.3) * maxf(0.0, hd.z - h.ground(c)) * 0.4, 46.0, 0.6)
	if bool(o.legs):
		for f in feet:
			sc._shadow(f.p, 34.0, 0.75 * clampf(1.0 - float(f.up) / 160.0, 0.2, 1.0))
