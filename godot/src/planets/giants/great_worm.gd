extends RefCounted
## The Great worm: it hunts by the footsteps it hears through the sand.
## Running calls it, walking less, standing still or on bare rock not at all;
## gunfire it always hears. Its shell turns rounds; what hurts it is pale skin
## where its body is stretched, where a length of shell is broken off, and down
## its throat. You learn it like a boss (learned.gd): it attacks in orders
## (SEQS), and each of them ends in an opening.
##
##   snaps   its jaws come up under you, three times, to one of three beats
##   breach  up under where it last heard you, jaws shut on whatever is there,
##           over and down again. breach_late lies still before it comes
##   plough  runs at you along a line with its back out of the sand. A table of
##           rock on that line, and it runs itself aground on it
##   tail    comes up beside you and slams. tail_late hangs there first
##   spit    draws breath, spits hot stones, its mouth wide open all the while:
##           a grenade in there does more than anything
##   slam    comes down its whole length: a wave runs out through the sand.
##           Roll through it, or stand on rock. slam_late holds back
##   pit     swims round you and pulls the sand down to its jaws
##  past the middle it is furious:
##   coil    two loops of body close in as walls: go through the gaps
##   sweep   its neck comes round low over the ground. sweep_back returns it
##  at bay it stands in the pit at its lair:
##   strike  bites where you stand. strike_late holds back
##   inhale  breathes the whole pit in
##
## A noise on bare rock and it throws itself at you, whatever it was about to
## do (leap): get clear, and it lies stunned. The rock takes two of those.
##
## Openings: arch (it is stuck halfway through its own leap, stretched), gasp
## (it hangs winded, mouth open), stun.
##

## Everything it does is one curve through space with its head at one end:
## a path the head follows with the body behind (st "path"), a body standing
## out of a hole (stand), or loops round you (coil). worm_body.gd draws it.

const Body := preload("res://src/planets/giants/worm_body.gd")
const Sand := preload("res://src/planets/giants/worm_sand.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const V := 1.5
const R := Body.R                                   # half its thickness, world units
const N := 52                                       # lengths of shell behind the head
const LONG := N * Body.STEP * V
const DEEP := 210.0                                 # under the sand
const HP := [5400.0, 8700.0, 10800.0]
const WARN := [1.12, 0.94, 0.80]
const OPEN := [1.0, 0.9, 0.75]                      # how long openings last
const BITE := [84.0, 165.0, 210.0]                   # its biggest blow, before armour: late on it goes through a full shield
const PACE := [150.0, 165.0, 185.0]
const TURN := 0.6                                   # health at which it changes
const FLEE := 0.25                                  # ... and at which it runs
const SHELL := 0.08                                 # what gets through whole shell
const RAW := 0.6                                    # ... and where the shell is off
const PARTS := [["collar", "Collar", 1, 4], ["belly", "Belly shell", 5, 9], ["back", "Tail shell", 10, N - 1], ["jaws", "Jaws", -1, -1]]
const SW_T := 5.0                                   # s inside it before it gives you up
const TARGETS := [["collar", "belly"], ["back"], ["jaws"]]      # what glows in each stage (learned.gd)
const BITES := 72.0                                 # how far round it takes, coming up
const SLAMS := 80.0                                 # ... landing on rock
const STRIKES := 74.0                               # ... striking from its pit
const LUNGE := 300.0                                # how far out of the pit it reaches
const ARC := 600.0                                  # from where it breaks out to where it dives
const GRAIN := 8.0                                  # between two points of its line
const BLEND := 0.5                                  # s in which one curve runs over into another
const BENDS := 0.95                                 # ... in an S, turning this far to either side, radians
const COILS := 80                                   # lengths it closes round you
const LOOP := 142.0                                 # from one loop of it to the next, outwards
const REAR := 290.0                                 # how high it rears as it dies
const FALLEN := 1180.0                              # how much of it lies on the sand when it is dead
const FLY := 0.95                                   # s a stone is in the air
const TELL := 0.24                                  # s before a blow that it gives itself away, always the same
const FALL := 0.26                                  # s its neck takes to come down
const LATE := 0.65                                  # how much longer a held blow waits
const SNAPS := [[0.0, 0.85, 1.70], [0.0, 1.25, 2.10], [0.0, 0.82, 2.15]]
const SNAP_R := 56.0
const PLOUGH_R := 50.0
const RING_V := 430.0
const RING_R := 420.0
const SWEEP_L := 290.0                              # how far out its neck comes round
const SWEEP_A := 1.75                               # ... from this far to one side of you to as far on the other
const OPENS := {"arch": 3.6, "gasp": 3.4, "stun": 4.6}
const TALL := ["stand", "last", "gasp", "snap", "crouch"]      # its body comes straight up out of a hole
const LEAPS := ["path", "arch", "stun"]                        # ... lies along the path of a leap
const STANDS := ["spit", "slam", "slam_late", "sweep", "sweep_back", "strike", "strike_late", "inhale", "roar"]
const TAILS := ["tail", "tail_late"]
const GROUND := ["snaps", "breach", "breach_late", "plough", "pit"]    # what a noise on rock makes a leap of
const SEQS := [
	[
		{"k": "knock", "moves": ["snaps", "breach"], "end": "arch"},
		{"k": "stones", "moves": ["spit", "slam"], "end": "gasp"},
		{"k": "furrow", "moves": ["plough", "breach"], "end": "arch"},
		{"k": "drum", "moves": ["tail", "tail_late"], "end": "gasp"},
		{"k": "sink", "moves": ["snaps", "pit"], "end": "arch"},
	],
	[
		{"k": "knot", "moves": ["coil", "tail"], "end": "gasp"},
		{"k": "furrows", "moves": ["plough", "plough", "breach_late"], "end": "arch"},
		{"k": "hail", "moves": ["slam_late", "spit", "tail"], "end": "gasp"},
		{"k": "drown", "moves": ["tail_late", "pit"], "end": "arch"},
		{"k": "scythe", "moves": ["slam", "sweep", "snaps"], "end": "gasp"},
	],
	[
		{"k": "jabs", "moves": ["strike", "strike", "strike_late"], "end": "gasp"},
		{"k": "reap", "moves": ["sweep", "sweep_back", "slam"], "end": "gasp"},
		{"k": "breath", "moves": ["inhale", "spit"], "end": "gasp"},
		{"k": "thunder", "moves": ["slam_late", "strike", "sweep"], "end": "gasp"},
	]]

var h                                               # giant_hunt.gd
var sc
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var part := {}                                      # key: health left
var st := "none"
var t := 0.0
var p := Vector2.ZERO                               # where it is under the sand
var to := Vector2.ZERO
var heard := Vector2.INF
var heard_t := -99.0
var cd := 1.5
var move := ""                                      # the attack it is in
var changed := false
var stretch := 1.0
var gape := 0.0                                     # its jaws, 0..1
var want_gape := 0.0
var look := Vector3(0, 1, 0)
var line := PackedVector3Array()                    # head to tail, now
var path := PackedVector3Array()
var plen := PackedFloat32Array()
var s := 0.0
var speed := 0.0
var lie_at := INF                                   # path length at which it lands on rock, INF for sand
var sag := 0.0
var base := Vector2.ZERO                            # the hole it stands in
var top_h := 0.0                                    # head height when standing
var up := -DEEP                                     # its head's height now
var lean := Vector2.ZERO
# it has weight: what it does with its neck, head and jaws overshoots and
# settles, and the middle of its body comes after its head
var v_lean := Vector2.ZERO
var v_up := 0.0
var v_look := Vector3.ZERO
var v_gape := 0.0
var trail := Vector2.ZERO                           # where the middle leans, a moment late
var jaws_at := [0.0, 0.0, 0.0, 0.0]                 # each jaw keeps its own time
var crown := 0.0                                    # how far its crown is spread, 0..1
var v_crown := 0.0
var flow := 0.0                                     # how fast its body runs through the sand, towards its head
var was_up := 0.0
var bulges: Array = []                              # what goes up or down its throat: {t, dur, from, to, k}
var puffed := 0.0                                   # blown up from inside
var cork := 0.0                                     # radians it turns about itself in 300 units
var cork_at := 0.0                                  # ... upright at this length of its path
var worry := 0.0                                    # s left shaking what it has bitten
var writhe := 0.0                                   # 0..1, struggling as it lies there
var slapped := false
var facing := Vector2(0, 1)                         # the way it faces as it stands: turns, never flips over
var form := ""                                      # which kind of curve its body last lay in
var carry := PackedVector3Array()                   # ... and what is left of that curve while it runs over into the next
var carry_t := 9.0
var shown := PackedVector3Array()                   # its line as it was last drawn
var sand                                            # worm_sand.gd
var tail_curve := PackedVector3Array()
var tail_flow := 0.0
var aimp := Vector2.ZERO                            # where the blow goes
var n_len := N
var ring := {}                                      # coil: {p, r, a}
var stones: Array = []
var act := 0.0                                      # s into a blow it deals standing; under 0 it is still coming up
var going := false                                  # done standing: down again
var wane := 0.0                                     # s of an opening left
var heave_w := 1.0                                  # how long the ground heaves this time
var held := 0.0                                     # ... and how much of that it lies still
var out_at := Vector2.ZERO                          # where its leap goes in again
var out_s := INF                                    # ... and how far along its path that was
var from_lean := Vector2.ZERO                       # a blow dealt standing: where its head came from
var from_up := 0.0
var bites: Array = []                               # snaps to come: {p, t (0 it bites), id}
var run := {}                                       # a plough: {a, d, l, s, v}
var rings: Array = []                               # waves in the sand: {p, t, id, soft}
var way_a := 0.0                                    # a sweep: the middle of it
var side := 1.0                                     # ... and which way round
var tail := {}                                      # {base, d, t, w, hold, id, done}
var hits := {}                                      # blows already given in this move
var flash := 0.0
var wounds: Array = []                              # drops of its blood in the sand
var swallow := {}                                   # {t, need}
var gullet: ColorRect
var gulp := 0.0
var dying := 0.0
var bitten := false                                 # the bait
var bait := {}
var taken := false                                  # its parts, after
var wake_a := 0.0
var show_wake := 0.0
var spots: Array = []                               # this frame's lengths for hits: [place on the gun plane, piece, height]
var mouth := Vector2.INF
var calm_t := 0.0
var way: Array = []                                 # where it runs, by way of
var wary := false                                   # it has just thrown itself at you on rock: an order played out first
var seen := false

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng
	brain = Learned.new(h)
	brain.aims = TARGETS
	sand = Sand.new(self)
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))      # a story's can be a smaller one
	hp = top
	for q in PARTS:
		part[q[0]] = part_top(q[0])
	for k in h.terms.get("broken", []):
		part[k] = 0.0
	if h.read("spines"):                              # an old wound: its collar is half through
		part.collar = minf(part.collar, part_top("collar") * 0.5)
	p = h.lair
	if bool(h.terms.get("done", false)):
		st = "dead"
		taken = bool(h.terms.get("taken", false))
		_lie_dead()

func part_top(k: String) -> float:
	return top * (0.12 if k != "jaws" else 0.15)

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return float(part[k]) <= 0.0

func broken_parts() -> Array:
	return part.keys().filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(q): return {"key": q[0], "name": q[1], "k": clampf(float(part[q[0]]) / part_top(q[0]), 0.0, 1.0), "gone": broken(q[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.25 if h.read("carcass") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

## ... and its body going past.
func graze() -> float:
	return bite() * 0.17

## How much of its skin shows, 0..1.
func open() -> float:
	return clampf((stretch - 1.1) / 0.35, 0.0, 1.0)

func ate() -> bool:
	return bitten

func marker() -> Vector2:
	return p if st != "dead" else loot_at().get("p", sc.ramp_p)

func look_at() -> Vector2:
	if h.phase == "wake" and not bitten:
		return h.bait_at
	if st in ["stand", "last", "gasp"]:
		return base - Vector2(0, up * 0.85)
	if st == "arch":
		return base.lerp(out_at, 0.5) - Vector2(0, 150.0)
	if st in ["coil", "pit"]:
		return ring.p
	if st in ["dying", "dead"]:
		return base + aimp * (400.0 * smoothstep(1.9, 3.2, t) if st == "dying" else 400.0) - Vector2(0, 126.0 * (1.0 - smoothstep(2.2, 3.1, t)) if st == "dying" else 0.0)
	if st == "path" and not line.is_empty():
		return Vector2(line[0].x, line[0].y - maxf(0.0, line[0].z - h.ground(p)) * 0.45)
	return p

func text() -> String:
	if not swallow.is_empty():
		return "Shoot your way out!"
	match h.phase:
		"run":
			return "It's hurt and running. Follow the blood to its lair"
		"last":
			if st == "last" and act < 0.0:
				return "Finish %s. Keep out of the pit" % h.terms.name
	if st in OPENS:
		return "It's winded, mouth open: everything you have!" if st == "gasp" else "Its skin is showing: shoot!"
	match st:
		"snap":
			return "Its jaws are under you: keep moving, and learn the beat"
		"heave":
			return "It's coming up: slide as the ground drops"
		"plough":
			return "Get off its line, or put bare rock on it"
		"coil":
			return "Get out through a gap before it closes"
		"pit":
			return "Run up out of the pit"
		"stand", "last":
			match move:
				"spit":
					return "Its mouth is open: a grenade in there"
				"slam", "slam_late":
					return "Slide through the wave, or stand on rock"
				"sweep", "sweep_back":
					return "Its neck is coming round: slide through it"
				"strike", "strike_late":
					return "It strikes where you stand. Some come late"
				"inhale":
					return "It's breathing you in. Walk away from it, and shoot its throat"
	if not tail.is_empty():
		return "Its tail comes down where it points"
	var on: bool = not h.rock(sc.player.p).is_empty()
	return "Make a noise on the rock and get clear: let it break itself" if on else "It hears you on the sand. Get to bare rock"

# ---------------------------------------------------------------- listening

func hear(at: Vector2, reach: float, sure := false):
	if p.distance_to(at) < reach or sure:
		heard = at
		heard_t = sc.t

func _listen():
	var pl: Dictionary = sc.player
	if sc.dead or not swallow.is_empty():
		return
	var on: bool = not h.rock(pl.p).is_empty()
	if sc.t - float(pl.get("last_shot", -99.0)) < 0.1:
		hear(pl.p, 0.0, true)
	elif not on:
		if float(pl.roll) > 0.0 or bool(pl.get("sprint", false)) and bool(pl.moving):
			hear(pl.p, 0.0, true)
		elif bool(pl.moving):
			hear(pl.p, 330.0 if not pl.aim else 130.0)
	for a in sc.allies:
		if not a.down and bool(a.get("moving", false)) and h.rock(a.p).is_empty() and rng.randf() < 0.01:
			hear(a.p, 260.0)
	for n in sc.blasts:
		if float(n.t) > 0.42:
			hear(n.p, 0.0, true)

# ------------------------------------------------------------------- moves

func _to(x: String):
	st = x
	t = 0.0
	hits = {}
	writhe = 0.0
	if x in ["hunt", "heave", "run", "pit", "plough", "none", "dead"]:
		flow = 0.0

## Up from under the sand at `at`, straight.
func _from_below(at: Vector2):
	base = at
	p = at
	up = -DEEP
	was_up = up
	v_up = 0.0
	lean = Vector2.ZERO
	v_lean = Vector2.ZERO
	trail = Vector2.ZERO

func wake(b: Dictionary):
	bait = b
	p = h.inside((b.p as Vector2) + Vector2(-900 if b.p.x > h.field.get_center().x else 900, -120), 40.0)
	to = b.p
	_to("come")
	h.sound("giant_far", -2.0)

## A spring in place of an even slide: k as quick as the slide would be.
func _lean_to(x: Vector2, k: float, dt: float):
	v_lean += ((x - lean) * k * k * 1.7 - v_lean * k * 1.35) * dt
	lean += v_lean * dt

func _rise_to(x: float, k: float, dt: float):
	v_up += ((x - up) * k * k * 1.7 - v_up * k * 1.5) * dt
	up += v_up * dt

func _look_to(x: Vector3, k: float, dt: float):
	v_look += ((x - look) * k * k * 1.6 - v_look * k * 1.5) * dt
	look = (look + v_look * dt).normalized()

func _jaws(dt: float):
	var q := 24.0 if want_gape < gape else 13.0       # they shut harder than they open
	v_gape += ((want_gape - gape) * q * q - v_gape * q * 1.1) * dt
	gape += v_gape * dt
	if gape < 0.0:                                    # and knock together
		gape = 0.0
		v_gape = absf(v_gape) * 0.3
	gape = minf(gape, 1.12)
	for i in range(4):
		jaws_at[i] = lerpf(jaws_at[i], gape, minf(1.0, dt * [22.0, 12.0, 16.0, 9.5][i]))

## Its crown: up when it threatens, breathes in or bellows; it trembles while
## it is up, and hangs when it is winded.
func _flare(dt: float):
	var x := 0.06
	match st:
		"crouch":
			x = 0.85
		"stand", "last":
			x = clampf(0.3 + gape * 0.85, 0.0, 1.05)
		"gasp":
			x = 0.22 + 0.12 * sin(sc.t * 3.0)
		"snap":
			x = 0.15
		"path", "arch":
			x = 0.75 * smoothstep(0.15, 0.6, gape)
		"coil", "plough":
			x = 0.45
		"stun":
			x = 0.32 + 0.3 * writhe
		"dying":
			x = 1.0 if t < 2.0 else 0.45
		"dead":
			x = 0.42
	v_crown += ((x - crown) * 70.0 - v_crown * 9.0) * dt
	crown += v_crown * dt

func _blade(i: int) -> float:
	return 0.05 * sin(sc.t * 2.1 + i * 0.7) + (0.035 * sin(sc.t * 31.0 + i * 2.3) * smoothstep(0.5, 1.0, crown) if st != "dead" else 0.0)

## A lump that runs along inside it, from one length to another.
func _bulge(from: float, to_i: float, dur: float, k: float):
	bulges.append({"t": 0.0, "dur": dur, "from": from, "to": to_i, "k": k})

## How thick length i is just now, 1 as it is made.
func _swell_at(i: int) -> float:
	if st == "dead":
		return 1.0
	var k: float = 1.0 + 0.014 * sin(sc.t * 2.3 - i * 0.3) * (3.4 if st in OPENS or st == "dying" else 1.0)
	k += 0.03 * clampf(absf(flow) / 260.0, 0.0, 1.0) * sin(i * 0.4 - sc.t * 5.5)
	for b in bulges:
		var at := lerpf(b.from, b.to, float(b.t) / float(b.dur))
		k += float(b.k) * exp(-pow((i - at) / 1.9, 2.0))
	return k + 0.2 * puffed * exp(-pow((i - 5.0) / 4.5, 2.0))

## It pulls itself along: its lengths bunch and spread in waves.
func _shift_at(i: int) -> float:
	return 1.6 * clampf(absf(flow) / 260.0, 0.0, 1.0) * sin(i * 0.4 - sc.t * 5.5 + 1.6) + (1.5 * writhe * sin(i * 0.35 - sc.t * 5.0) if st == "stun" else 0.0)

## ... and turns about itself like a screw as it drives through the sand.
func _twist_at(i: int) -> float:
	match st:
		"path", "stun", "arch":
			return cork * (s - cork_at - (i + 1) * Body.STEP * V) / 420.0 + 0.25 * writhe * sin(i * 0.3 - sc.t * 6.0)
		"stand", "last", "crouch", "gasp", "snap":
			return 0.16 * sin(sc.t * 0.9 - i * 0.12) + clampf(v_lean.length() * 0.0009, 0.0, 0.3) * sin(sc.t * 5.0 - i * 0.2)
		"dying":
			return cork * smoothstep(0.0, 2.2, t) * (1.0 - i / float(N))
		"dead":
			return cork * (1.0 - i / float(N))
	return 0.0

func step(dt: float, off: bool):
	t += dt
	flash = maxf(0.0, flash - dt * 6.0)
	_jaws(dt)
	_flare(dt)
	for x in stones:
		x.t = float(x.t) + dt
		if x.t >= FLY and not x.done:
			x.done = true
			_stone_lands(x)
	stones = stones.filter(func(x): return not x.done)
	for x in wounds:
		x.t = float(x.t) + dt
	wounds = wounds.filter(func(x): return float(x.t) < 70.0)
	for x in bulges:
		x.t = float(x.t) + dt
	bulges = bulges.filter(func(x): return float(x.t) < float(x.dur))
	puffed = move_toward(puffed, 0.0, dt * 0.9)
	worry = maxf(0.0, worry - dt)
	_tail_step(dt)
	if st == "none" or st == "dead":
		_aim_points()
		sand.step(dt)
		return
	_rings(dt)
	if off and st != "dying":
		_shape()
		_settle(dt)
		sand.step(dt)
		_aim_points()
		return
	if not swallow.is_empty():
		_inside(dt)
	_listen()
	call("_st_" + st, dt)
	if st in TALL:
		trail = trail.lerp(lean, minf(1.0, dt * 4.2))
		flow = lerpf(flow, (up - was_up) / maxf(dt, 0.001), minf(1.0, dt * 14.0))
	was_up = up
	_shape()
	_settle(dt)
	sand.step(dt)
	_touch(dt)
	_gulp(dt)
	_aim_points()
	_allies(dt)

## Under the sand, on the move. The ridge it pushes up shows where.
func _swim(dt: float, at: Vector2, pace: float) -> float:
	var d := at - p
	var l := d.length()
	if l > 1.0:
		wake_a = rotate_toward(wake_a, d.angle(), dt * 4.0) if show_wake > 0.1 else d.angle()
		p += Vector2.from_angle(lerp_angle(wake_a, d.angle(), 0.6)) * minf(l, pace * dt)
	show_wake = move_toward(show_wake, 1.0 if h.rock(p, 10.0).is_empty() else 0.0, dt * 3.0)
	h.quake(0.22, p, 260.0)
	return l

func _st_come(dt: float):
	# slow at first, then straight at the bait
	var l := _swim(dt, to, lerpf(60.0, 250.0, smoothstep(0.0, 5.0, t)))
	if t > 1.2 and not seen:
		seen = true
		h.title()
	if l < 30.0 or t > h.WAKE_T - 4.5:
		p = to
		aimp = to
		_rise_at(to, 0.55)

## Under the sand between two attacks: it closes on what it heard.
func _st_hunt(dt: float):
	line = PackedVector3Array()
	stretch = move_toward(stretch, 1.0, dt)
	want_gape = 0.0
	calm_t += dt
	if not tail.is_empty():                             # its other end is up: the rest of it lies still under there
		show_wake = move_toward(show_wake, 0.0, dt * 3.0)
		return
	var fresh: float = sc.t - heard_t
	var goal: Vector2 = h.sand_near(h.inside(heard if fresh < 5.0 else _prowl(), 20.0), 14.0)
	var l := _swim(dt, goal, h.by_tier(PACE) * (2.0 if fresh < 1.5 else 1.0))
	if not swallow.is_empty():
		return
	cd -= dt
	if cd > 0.0 or sc.dead or h.phase != "fight" or l > 260.0 and calm_t < 2.4:
		return
	_next()

## Nothing to hear: it casts about, nearer and nearer to you.
func _prowl() -> Vector2:
	var a: float = sc.t * 0.55
	return sc.player.p + Vector2(cos(a) * 1.3, sin(a)) * maxf(120.0, 230.0 - calm_t * 12.0)

## Where it thinks you are: where it last heard you, for as long as that is
## worth anything.
func _ear() -> Vector2:
	return heard if sc.t - heard_t < 5.0 else sc.player.p

func phase_n() -> int:
	return 2 if h.phase == "last" else 1 if changed else 0

## The next attack of the order it is in, or what comes after.
func _next():
	if h.phase == "fight":
		if not changed and frac() <= TURN + 0.001:
			_change()
			return
		if changed and frac() <= FLEE + 0.001:
			_run()
			return
	var m: String = brain.next(SEQS[phase_n()], 0.0, rng)
	if m.begins_with("end:"):
		_gasp()                                         # an arch is taken on the way (_st_path)
		return
	_do(_swap(m))

## What is broken off it can't do any more.
func _swap(m: String) -> String:
	if m == "spit" and broken("collar"):
		return "slam"
	if m == "pit" and broken("belly"):
		return "breach"
	if m in TAILS and broken("back"):
		return "snaps" if h.phase != "last" else "strike"
	return m

func _do(m: String):
	move = m
	var at := _ear()
	if m in GROUND and not wary and sc.t - heard_t < 2.0 and not h.rock(heard).is_empty():
		_leap()
		return
	match m:
		"snaps":
			_snap()
		"breach":
			_breach(at)
		"breach_late":
			_breach(at, 1.0, LATE)
		"plough":
			_plough()
		"tail", "tail_late":
			_tail(sc.player.p, LATE if m == "tail_late" else 0.0)
			_rest(0.3)
			if st != "hunt":
				_to("hunt")
		"pit":
			_pit()
		"coil":
			_coil()
		_:
			_stand()

func _rest(l := 0.3):
	cd = l * (0.7 if changed else 1.0)
	calm_t = 0.0

## Its blow, over a round of ground: once for each who is in it.
func _hit(id, at: Vector2, r: float, dmg: float, push := 30.0):
	if h.fighting():
		brain.land(id, func(x): return x.distance_to(at) < r, dmg, at, push)
	else:
		h.blow(at, r, dmg)

## A moment before every blow of its own: the same sound, the same shudder.
func _tell(id := "tell"):
	if brain.once(id):
		h.sound("giant_tell", 1.0)
		flash = maxf(flash, 0.7)

# -------------------------------------------------------------- out it comes

## Up through the sand at `at`, jaws wide, over, and down again.
## A round arch from one place to another, up one side and down the other.
func _arch(a: Vector2, b: Vector2, za: float, zb: float, high: float) -> Array:
	var out: Array = []
	for i in range(9):
		var e := PI * i / 8.0
		out.append(_v(a.lerp(b, 0.5 - 0.5 * cos(e)), lerpf(za, zb, i / 8.0) + sin(e) * high))
	return out

## w: how much of its usual warning. late: s it lies still under you first.
func _breach(at: Vector2, w := 1.0, late := 0.0):
	aimp = h.sand_near(h.inside(at), 24.0)
	p = aimp
	_to("heave")
	held = late
	heave_w = warn() * w + late
	t = -heave_w
	h.sound("giant_rumble", -3.0)

## How far the ground has risen over it, 0..1. Held back, it sinks again and
## lies quiet before it comes.
func heave_k() -> float:
	var gone := heave_w + t
	var w := heave_w - held
	if held <= 0.0:
		return clampf(gone / w, 0.0, 1.0)
	if gone < w * 0.62:
		return clampf(gone / w, 0.0, 1.0)
	if gone < w * 0.62 + held:
		return lerpf(0.62, 0.38, smoothstep(0.0, 0.3, gone - w * 0.62))
	return lerpf(0.38, 1.0, clampf((gone - w * 0.62 - held) / (w * 0.38), 0.0, 1.0))

func _st_heave(dt: float):
	# it follows you while the ground heaves, then its mind is made up
	if t < -heave_w * 0.4 and heard_t > sc.t - 0.3:
		aimp = h.sand_near(h.inside(aimp.move_toward(heard, 120.0 * dt)), 24.0)
		p = aimp
	h.quake(0.35 * heave_k(), aimp)
	show_wake = move_toward(show_wake, 0.0, dt * 4.0)
	if t > -TELL:
		_tell()
	if t >= 0.0:
		var away: Vector2 = aimp - sc.player.p
		_rise_at(aimp, 1.0, away.angle() + rng.randf_range(-0.7, 0.7) if away.length() > 20.0 else rng.randf() * TAU)

## Where the ground is rising over it now: [place, 0..1, s left, how wide].
func swells() -> Array:
	match st:
		"heave":
			return [[aimp, heave_k(), -t, 1.0]]
		"pit":
			return [[aimp, (t - 60.0) / warn(), warn() - (t - 60.0), 1.0]] if t >= 60.0 else []
		"snap":
			return bites.filter(func(b): return float(b.t) < 0.0).map(func(b): return [b.p, 1.0 + float(b.t) / float(b.w), -float(b.t), 0.72])
	return []

# ---------------------------------------------------------- jaws, three times

func _snap():
	var beat: Array = SNAPS[rng.randi() % (3 if changed else 2)]
	bites = []
	for i in range(beat.size()):
		bites.append({"at": float(beat[i]), "p": Vector2.INF, "t": -9.0, "w": warn() * 0.92, "id": "snap%d" % i})
	_to("snap")
	form = ""
	h.sound("giant_rumble", -4.0)

func _st_snap(dt: float):
	show_wake = move_toward(show_wake, 0.0, dt * 4.0)
	line = PackedVector3Array()
	stretch = 1.0
	lean = Vector2.ZERO
	var now := {}
	for b in bites:
		if t < float(b.at):
			continue
		if b.p == Vector2.INF:                           # it feels where you are, and where you are going
			var v: Vector2 = sc.player.get("vel", Vector2.ZERO)
			b.p = h.sand_near(h.inside(_ear() + v * 0.22, 20.0), 16.0)
		var was: float = b.t
		b.t = t - float(b.at) - float(b.w)
		if float(b.t) > -TELL:
			_tell("tell" + str(b.id))
		if was < 0.0 and float(b.t) >= 0.0:
			_from_below(b.p)
			up = -40.0
			gape = 1.0
			v_gape = 0.0
			facing = (sc.player.p - base).normalized() if sc.player.p.distance_to(base) > 4.0 else Vector2(0, 1)
			look = Vector3(facing.x * 0.12, facing.y * 0.12, 1.0).normalized()
			form = ""
			_erupt(base, 0.55)
			h.sound("giant_bite", 1.0)
			_hit(b.id, base, SNAP_R, bite() * 0.6, 44.0)
			worry = 0.35
		if float(b.t) >= 0.0 and float(b.t) < 0.72:
			now = b
	h.quake(0.25, p)
	if not now.is_empty():
		var u: float = now.t
		p = base
		want_gape = 1.0 if u < 0.05 else 0.0
		var was_z := up
		up = lerpf(-40.0, 172.0, 1.0 - pow(1.0 - clampf(u / 0.16, 0.0, 1.0), 2.0)) - (172.0 + DEEP) * pow(smoothstep(0.30, 0.74, u), 1.5)
		v_up = (up - was_z) / maxf(dt, 0.001)
		_look_to(Vector3(facing.x * 0.5, facing.y * 0.5, 0.75).normalized(), 9.0, dt)
	elif bites.all(func(b): return float(b.t) >= 0.72):
		bites = []
		_to("hunt")
		_rest()

# --------------------------------------------------------------- the plough

## Out to where it can come at you from, its back up, and then straight on.
func _plough():
	run = {}
	_to("plough")
	var a := (p - (sc.player.p as Vector2)).angle()
	to = sc.player.p
	for k in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.2, -2.2, PI]:      # room for it on the sand
		var q: Vector2 = sc.player.p + Vector2.from_angle(a + k) * 390.0
		if h.field.grow(-20.0).has_point(q) and h.rock(q, 40.0).is_empty():
			to = q
			break
	to = h.sand_near(h.inside(to, 20.0), 30.0)

func _st_plough(dt: float):
	line = PackedVector3Array()
	if run.is_empty():
		var l := _swim(dt, to, 560.0)
		if l < 24.0 or t > 1.5:
			t = 0.0
			run = {"a": p, "d": (_ear() - p).normalized(), "l": 0.0, "s": 0.0, "v": 0.0}
			h.sound("giant_growl", 1.0)
		return
	var w := warn() * 0.95
	var d: Vector2 = run.d
	if t < w:                                         # it draws itself together, back up, and shakes the sand off
		if t < w * 0.7:
			run.d = Vector2.from_angle(lerp_angle(d.angle(), (_ear() - p).angle(), minf(1.0, dt * 7.0)))
			run.l = minf(p.distance_to(_ear()) + 330.0, 820.0)
			while float(run.l) > 200.0 and not h.field.grow(-6.0).has_point(p + run.d * float(run.l)):
				run.l = float(run.l) - 20.0
		show_wake = move_toward(show_wake, 1.5, dt * 2.2)
		wake_a = (run.d as Vector2).angle()
		p -= run.d * 26.0 * dt
		run.a = p
		want_gape = 0.5 * smoothstep(w * 0.3, w, t)
		h.quake(0.3, p, 700.0)
		if t > w - TELL:
			_tell()
		return
	if brain.once("go"):
		h.sound("giant_roar", -1.0)
		sand.burst(p, 0.6, false)
	run.v = move_toward(float(run.v), 640.0, dt * 2400.0)
	var was := p
	p += d * float(run.v) * dt
	run.s = (p - (run.a as Vector2)).dot(d)
	wake_a = d.angle()
	show_wake = 1.5
	want_gape = 0.9
	h.quake(0.55, p, 600.0)
	var a: Vector2 = was - d * 90.0
	var b: Vector2 = p + d * 46.0
	brain.land("plough", func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < PLOUGH_R, bite() * 0.8, Geometry2D.get_closest_point_to_segment(sc.player.p, a, b) - d * 8.0, 70.0)
	var r: Dictionary = h.rock(p + d * 130.0)
	if not r.is_empty():                              # aground
		aimp = Geometry2D.get_closest_point_to_segment(r.p, p, p + d * 400.0).lerp(r.p, 0.5)
		base = p
		up = -DEEP
		_launch()
		return
	if float(run.s) >= float(run.l):
		run = {}
		_to("hunt")
		_rest()

# --------------------------------------------------- waves through the sand

func _wave(at: Vector2, soft := false):
	rings.append({"p": at, "t": 0.0, "id": "ring%d" % rng.randi(), "soft": soft})

func _ring_l(r: Dictionary) -> float:
	return 34.0 + RING_V * float(r.t)

func _rings(dt: float):
	for r in rings:
		var was := _ring_l(r)
		r.t = float(r.t) + dt
		var now := _ring_l(r)
		var c: Vector2 = r.p
		if not r.soft:                                    # bare rock doesn't carry it
			brain.land(r.id, func(x): return x.distance_to(c) > was - 13.0 and x.distance_to(c) < now + 8.0 and h.rock(x).is_empty(), bite() * 0.62, c, 44.0)
		if h.bed != null:
			var left := 1.0 - now / RING_R
			for i in range(26):                              # one long swell of heaps that run into each other, no two alike
				var a := Vector2.from_angle(TAU * i / 26.0)
				var odd: float = Body.lot(i, 3)
				var q: Vector2 = c + a * (now + 7.0 * (odd - 0.5))
				if h.rock(q).is_empty():
					h.bed.live(h.bed.HEAP, q, Vector2(27.0 + 10.0 * odd, now * 0.31 + 8.0), (20.0 * left + 7.0) * (0.65 + 0.6 * odd), 0.0, a.angle(), odd)
					if i % 2 == 0 or odd > 0.6:
						h.bed.grain(a.y > 0.0, q, 5.0, a * 130.0, h.bed.rng.randf_range(60.0, 190.0) * (0.4 + left))
			if h.bed.rng.randf() < 0.5:
				var a := Vector2.from_angle(h.bed.rng.randf() * TAU)
				h.bed.puff(a.y > 0.0, c + a * now, 6.0, 54.0, a * 90.0, 24.0, 0.9)
	rings = rings.filter(func(r): return _ring_l(r) < RING_R)

func _rise_at(at: Vector2, k := 1.0, a := INF):
	# wide enough an arc for its plates: of a few ways to go, the one with most room
	var end := at
	# (and never far up the screen: its head would be out of sight)
	for i in range(5 if a == INF else 2):
		var x := a if a != INF else (rng.randf_range(0.2, 1.0) if (i + int(at.x)) % 2 == 0 else rng.randf_range(2.2, 2.9))
		var go := Vector2.from_angle(x)
		if a != INF:
			go.x = (1.0 if (go.x >= 0.0) == (i == 0) else -1.0) * maxf(absf(go.x), 0.6)
			go = Vector2(go.x, maxf(go.y, -0.12)).normalized()
		var e: Vector2 = h.sand_near(h.inside(at + go * ARC, 10.0), 40.0)
		if e.distance_to(at) > end.distance_to(at) + (20.0 if a == INF else 120.0):
			end = e
	if end.distance_to(at) < 60.0:
		end = at + Vector2.from_angle(1.0) * 60.0
	var d := (end - at).normalized()
	var l := at.distance_to(end)
	var z: float = h.ground(at)
	var hi := 310.0 * sqrt(k)
	var pts: Array = [_v(at, z - 672.0), _v(at, z - 364.0), _v(at, z - DEEP)]
	pts.append_array(_arch(at, end, z - 56.0, z - 56.0, hi + 56.0))
	pts.append_array([_v(end, z - 308.0), _v(end, z - 588.0), _v(end, z - 1064.0)])
	_go(pts, 462.0)
	speed = 690.0 * k
	out_s = INF
	out_at = end
	cork = (1.25 if rng.randf() < 0.5 else -1.25)
	cork_at = 784.0
	want_gape = 1.0
	gape = 0.75
	v_gape = 4.0
	base = at
	_erupt(at, 1.0)
	_to("path")
	hits["bite"] = false
	h.sound("giant_roar", 0.0)

func _erupt(at: Vector2, k: float, body := true):
	sand.burst(at, k, body)
	h.quake(1.0 * k, at)
	h.sound("giant_burst", 0.0)

func _v(q: Vector2, z: float) -> Vector3:
	return Vector3(q.x, q.y, z)

func _go(pts: Array, from: float):
	path = Body.curve(pts, 9)
	var l := 0.0
	for i in range(1, path.size()):
		l += path[i].distance_to(path[i - 1])
	path = Body.soft(Body.soft(Body.even(path, GRAIN, l), 6), 6)
	plen = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		plen.append(plen[-1] + path[i].distance_to(path[i - 1]))
	s = from
	lie_at = INF
	sag = 0.0

func _on_path(l: float) -> Vector3:
	# past either end it runs on straight: the body is longer than most of its paths
	if l <= 0.0:
		return path[0] + (path[0] - path[1]).normalized() * -l
	var i := plen.bsearch(l)
	if i >= path.size():
		return path[-1] + (path[-1] - path[-2]).normalized() * (l - plen[-1])
	i = maxi(i, 1)
	return path[i - 1].lerp(path[i], (l - plen[i - 1]) / maxf(plen[i] - plen[i - 1], 0.001))

func _st_path(dt: float):
	var hd := _on_path(s)
	var gz: float = h.ground(Vector2(hd.x, hd.y))
	var was := hd.z
	# it hangs a moment at the top of its arc, then comes down hard
	var ahead := _on_path(s + 32.0).z - hd.z
	var hurry := 1.0 + 0.5 * smoothstep(0.0, 260.0, s - out_s)      # once its head is under, the rest follows quicker
	var ease_k := 1.0 - 0.5 * smoothstep(96.0, 285.0, hd.z - gz) + 0.45 * smoothstep(4.0, 20.0, -ahead) * smoothstep(0.0, 40.0, hd.z - gz)
	flow = speed * ease_k * hurry
	s += flow * dt
	hd = _on_path(s)
	p = Vector2(hd.x, hd.y)
	if s >= lie_at:
		_landed()
		return
	if not bool(hits.get("bite", true)) and hd.z > gz - 10.0:
		hits["bite"] = true
		if h.phase == "wake":
			bitten = true
			h.burst(aimp, 20, 1.2, 2.0)
		h.sound("giant_bite", 0.0)
		_bite_at(base, BITES)
		want_gape = 0.0
		worry = 0.6
	if hits.has("out") == false and was > gz and hd.z <= gz and s > 700.0:
		hits["out"] = true
		out_s = s
		_erupt(p, 0.7)
		_hit("in", p, 72.0, bite() * 0.45)
		want_gape = 0.35                                 # it swallows sand as it goes
	if h.phase == "fight" and hits.get("out", false) and swallow.is_empty():
		if brain.si >= brain.seq.size() and brain.ending == "arch":
			brain.ending = ""                              # it is stuck in its own leap
			_open("arch")
			return
	if s - LONG * 1.05 > plen[-1] - 760.0:                # all of it is well under
		_under()

## Halfway through, and it has run out of breath: it hangs there in a bow with
## its skin showing, and heaves.
func _st_arch(dt: float):
	wane -= dt
	var on := wane > 0.0
	stretch = lerpf(stretch, 1.5 if on else 1.0, minf(1.0, dt * (4.5 if on else 6.0)))
	speed = lerpf(speed, 12.0 + 22.0 * maxf(0.0, sin(sc.t * 3.4)) if on else 620.0, minf(1.0, dt * 9.0))
	s += speed * dt
	flow = speed
	var hd := _on_path(s)
	p = Vector2(hd.x, hd.y)
	if on and brain.once("heave%d" % int(t / 1.1)):
		_bulge(30.0, 4.0, 0.9, 0.16)
		h.quake(0.25, base.lerp(out_at, 0.5))
	if wane < -0.35:
		speed = 760.0
		_to("path")
		hits["bite"] = true
		hits["out"] = true

## An opening: it is yours until wane runs out.
func _open(k: String):
	brain.fresh()
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	wary = false
	wane = brain.long(float(OPENS[k]) * h.by_tier(OPEN))
	_to(k)
	h.sound("giant_tired", 0.0)

func _under():
	line = PackedVector3Array()
	_to("hunt")
	_rest()
	if h.phase == "wake":
		p = h.sand_near(p)
	if h.phase == "last":
		_stand_last()

func _bite_at(at: Vector2, r: float):
	if sc.dead or not swallow.is_empty():
		return
	if h.fighting() and sc.player.p.distance_to(at) < 30.0 and float(sc.player.roll) <= 0.0 and not h.hold() and not broken("jaws"):
		brain.landed["bite"] = true
		_swallow()
	_hit("bite", at, r, bite())

# ------------------------------------------------------------- onto the rock

func _leap():
	move = "leap"
	brain.stop()
	var x: Vector2 = heard
	var from: Vector2 = h.sand_near(p if p.distance_to(x) > 360.0 else x + (p - x).normalized() * 380.0, 44.0)
	from = h.sand_near(h.inside(from), 44.0)
	_from_below(from)
	aimp = x
	top_h = 240.0
	_to("crouch")
	_erupt(from, 0.6)
	h.sound("giant_growl", 0.0)

## It stands up out of the sand, finds you, draws back.
func _st_crouch(dt: float):
	var w := warn() + 0.35
	show_wake = 0.0
	_rise_to(top_h - 46.0 * smoothstep(w * 0.55, w, t), 7.0, dt)
	if t < w * 0.72:
		aimp = aimp.move_toward(sc.player.p, 190.0 * dt)
	var d := (aimp - base).normalized()
	lean = d * lerpf(28.0, -48.0, smoothstep(w * 0.4, w, t))
	_look_to(Vector3(d.x, d.y, -0.15).normalized(), 6.0, dt)
	want_gape = 0.25 + 0.5 * smoothstep(w * 0.5, w, t)
	p = base
	if t >= w:
		_launch()

## Out of its hole and at aimp: over rock it comes down on it.
func _launch():
	sand.burst(base, 0.8, false)
	brain.stop()
	run = {}
	var d := (aimp - base).normalized()
	var z: float = h.ground(base)
	var l := base.distance_to(aimp)
	var hit: Dictionary = h.rock(aimp)
	var zz: float = h.ground(aimp)
	var pts: Array = [_v(base, z - 672.0), _v(base, z - 364.0), _v(base, z - 126.0)]
	var high := clampf(l * l * 0.0026, 110.0, 240.0)  # a short leap is a low one: it can only bend so far
	if hit.is_empty():
		var o: Vector2 = h.sand_near(aimp, 6.0)
		pts.append_array(_arch(base, o, z - 40.0, zz - 40.0, high))
		pts.append_array([_v(o, zz - 308.0), _v(o, zz - 588.0), _v(o, zz - 1120.0)])
	else:                                          # nose first onto the rock; the rest comes down after it
		var over := aimp + d * l * 0.12
		var arch := _arch(base, over, z - 40.0, zz - 40.0, high)
		pts.append_array(arch.slice(0, 7))
		pts.append(_v(aimp, zz + R * 0.86))
	_go(pts, 0.0)
	s = 672.0 + up * 0.9
	speed = 740.0
	cork = 0.9 if d.x > 0.0 else -0.9
	cork_at = plen[-1]
	_to("path")
	hits["bite"] = true
	if hit.is_empty():
		wary = true                                    # it missed the rock: not the same again straight away
	else:
		lie_at = plen[-1] - 1.0
	h.sound("giant_roar", 0.0)
	want_gape = 0.9

func _landed():
	s = lie_at
	var at := aimp
	_hit("land", at, SLAMS, bite(), 50.0)
	var r: Dictionary = h.rock(at)
	if not r.is_empty():
		r.state = int(r.state) + 1
		r.shake = 1.0
	for i in range(26):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 230.0)
		sc.acts.bit("", at + v * 0.2, h.ground(at) + 6.0, v, rng.randf_range(80.0, 210.0), 1.2, rng.randf_range(0.6, 1.5), "vx_gb_worm_shard_%d" % (rng.randi() % 4) if i % 3 == 0 else "vx_act_chip")
	h.burst(at, 12, 1.3, 1.6)
	if h.bed != null and base.distance_to(at) > 60.0:
		h.bed.splash(base.lerp(at, 0.25), at, R, 1.1)
		h.bed.leave(h.bed.WAVE, at, Vector2(98, 84), 12.0, 5.0, 0.8, 0.0, 3.2)
	h.quake(1.3, at)
	h.sound("giant_slam", 2.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
	sag = 0.0
	want_gape = 0.4
	_open("stun")
	wary = true
	t = -(wane + (1.0 if h.read("rock") else 0.0) * h.by_tier(OPEN))
	flash = 1.0

func _st_stun(dt: float):
	sag = minf(1.0, sag + dt * 1.9)
	flow = 0.0
	stretch = lerpf(stretch, 1.5, minf(1.0, dt * 5.0))
	want_gape = 0.42 + 0.14 * sin(sc.t * 2.6)
	# winded at first, then it struggles: a heave runs through it and its head drops back
	var u := fmod(-t, 1.5)                            # runs down
	var was := writhe
	writhe = smoothstep(1.45, 1.15, u) * smoothstep(0.55, 0.85, u) * smoothstep(0.7, 1.0, sag) if t < -0.7 else maxf(writhe - dt * 2.0, 0.0)
	if writhe > 0.6:
		slapped = false
	elif was > writhe and writhe < 0.12 and not slapped and not line.is_empty():
		slapped = true
		var q := Vector2(line[0].x, line[0].y)
		h.burst(q, 5, 0.7, 1.2)
		h.quake(0.35, q)
		v_gape = 5.0
	if t > -0.7:                                      # it gathers itself
		stretch = lerpf(stretch, 1.05, minf(1.0, dt * 6.0))
	if t >= 0.0:
		var hd := line[0]
		var q := Vector2(hd.x, hd.y)
		var away := (q - base).normalized()
		var out: Vector2 = h.sand_near(h.inside(q + away * 340.0), 40.0)
		if out.distance_to(q) < 84.0:
			out = h.sand_near(h.inside(q - away * 345.0), 40.0)
		_carry_on([_v(q + (out - q) * 0.25, hd.z + 30.0), _v(q + (out - q) * 0.5, hd.z + 50.0), _v(q + (out - q) * 0.78, hd.z + 18.0), _v(q + (out - q) * 0.95, hd.z - 80.0), _v(out, hd.z - 364.0), _v(out, hd.z - 672.0), _v(out, hd.z - 1260.0)])
		speed = 510.0
		h.sound("giant_growl", -1.0)

## From however it lies now, on through these points.
func _carry_on(pts: Array):
	var back: Array = []
	for i in range(line.size() - 1, -1, -3):
		back.append(line[i])
	back.append(line[0])
	var l := 0.0
	for i in range(1, line.size()):
		l += line[i].distance_to(line[i - 1])
	_go(back + pts, 0.0)
	s = l
	_to("path")
	hits["bite"] = true
	out_s = INF

# ----------------------------------------------------------------- standing

## Up out of the sand near you, or straight on if it stands there already.
func _stand():
	going = false
	h.sound("giant_growl" if move.begins_with("s") else "giant_rumble", -3.0)
	act = 0.0
	if st == "last" or st in ["stand", "gasp"] and base.distance_to(sc.player.p) < 330.0 and base.distance_to(sc.player.p) > 90.0:
		if st == "gasp":
			_to("stand")
		return
	_come_up()
	_to("stand")

func _come_up():
	var a: float = (p - sc.player.p).angle()
	var at := base
	for k in range(14):
		at = h.sand_near(h.inside(sc.player.p + Vector2.from_angle(a + k * 0.5) * rng.randf_range(210.0, 265.0), 60.0), 56.0)
		if at.distance_to(sc.player.p) > 180.0 and at.y < sc.player.p.y + 130.0:
			break
	_from_below(at)
	form = ""
	line = PackedVector3Array()
	top_h = 250.0
	act = -0.85

## Out in the open: up, its blows, down again.
func _st_stand(dt: float):
	show_wake = 0.0
	p = base
	act += dt
	if act < 0.0:
		if act > -0.8 and brain.once("rise"):
			_erupt(base, 0.85)
		var d := _you()
		_rise_to(top_h, 5.5, dt)
		_lean_to(Vector2.ZERO, 5.0, dt)
		_look_to(Vector3(d.x, d.y, 0.15).normalized(), 6.0, dt)
		want_gape = 0.1
		stretch = 1.0
		return
	if going:
		_sink(dt)
		return
	_deal(dt)

func _sink(dt: float):
	want_gape = 0.0
	stretch = move_toward(stretch, 1.0, dt * 1.5)
	_lean_to(Vector2.ZERO, 5.0, dt)
	v_up = move_toward(v_up, -520.0, dt * 1700.0)
	up += v_up * dt
	if up < -DEEP:
		_under()

func _you() -> Vector2:
	var d: Vector2 = sc.player.p - base
	return d.normalized() if d.length() > 2.0 else facing

## The blow it is in. When that is done: the next, if that is dealt standing
## too, or down.
func _deal(dt: float):
	if not swallow.is_empty():                        # it has you: it holds still, and chews
		_rise_to(top_h - 30.0, 4.0, dt)
		_lean_to(Vector2(sin(sc.t * 5.0), cos(sc.t * 3.7)) * 26.0, 5.0, dt)
		_look_to(Vector3(facing.x, facing.y, 0.5).normalized(), 4.0, dt)
		want_gape = 0.0
		act = 90.0
		return
	if act < 80.0 and not bool(call("_act_" + move.trim_suffix("_late").trim_suffix("_back"), dt)):
		return
	act = 0.0
	if h.phase == "last":
		_next()
		return
	var more: bool = brain.si < brain.seq.size() and _swap(str(brain.seq[brain.si])) in STANDS or brain.si >= brain.seq.size() and brain.ending == "gasp"
	if more and frac() > (FLEE if changed else TURN) + 0.001 or not changed and frac() <= TURN + 0.001:
		_next()
	else:
		going = true

## A long breath in, then stones, volley after volley.
func _act_spit(dt: float) -> bool:
	var d := _you()
	var w := warn()
	var each := 0.95
	var n := 3 + (1 if changed else 0)
	if act < w:
		var k := act / w
		_rise_to(top_h + 28.0, 4.0, dt)
		_lean_to(-d * 64.0 * k, 6.0, dt)
		_look_to(Vector3(d.x, d.y, 0.55).normalized(), 4.0, dt)
		stretch = lerpf(1.0, 1.32, k)
		want_gape = 0.25 + 0.6 * k
		if brain.once("inhale"):
			_bulge(15.0, -1.0, w, 0.24)
			h.sound("giant_inhale", 0.0)
		return false
	var i := int((act - w) / each)
	var u := fmod(act - w, each)
	if i >= n:
		return true
	if brain.once("v%d" % i):
		_volley()
	if i < n - 1 and u > each * 0.42 and brain.once("up%d" % i):
		_bulge(13.0, -1.0, each * 0.58, 0.2)              # the next one on its way up
	_lean_to(d * lerpf(84.0, -42.0, smoothstep(0.1, 0.9, u / each)), 9.0, dt)
	_look_to(Vector3(d.x, d.y, lerpf(-0.12, 0.3, u / each)).normalized(), 9.0, dt)
	want_gape = 1.0
	stretch = 1.22
	return false

## Its whole neck drawn back, and down. bash: how far back it goes; gives
## back s since it hit the ground, under 0 before that.
func _come_down(dt: float, w: float, bash: float) -> float:
	var hold := LATE if move.ends_with("_late") else 0.0
	var full := w + hold
	if act < full:
		var k := clampf(act / w, 0.0, 1.0)
		var wait := clampf((act - w * 0.8) / maxf(hold, 0.01), 0.0, 1.0) if hold > 0.0 else 0.0
		if act < full * 0.66:
			aimp = _ear() if h.rock(sc.player.p).is_empty() else sc.player.p
		var d: Vector2 = (aimp - base).normalized()
		_rise_to(top_h + 30.0 + bash * 0.5 * k, 5.0, dt)
		_lean_to(-d * (46.0 + bash * k) + d.orthogonal() * 16.0 * sin(sc.t * 23.0) * k * (0.3 + wait), 6.0, dt)
		_look_to(Vector3(d.x, d.y, 0.1 + 0.25 * k).normalized(), 6.0, dt)
		want_gape = 0.25 + 0.35 * k
		stretch = 1.0 + 0.12 * k
		if act > full - TELL:
			_tell()
		return -1.0
	var u := act - full
	if brain.once("fall"):
		from_lean = lean
		from_up = up
		h.sound("giant_lash", 0.0)
	var reach := (aimp - base).limit_length(LUNGE)
	var d: Vector2 = reach.normalized()
	var v := clampf(u / FALL, 0.0, 1.0)
	var k := lerpf(v * v, smoothstep(0.0, 1.0, v), 0.85)
	lean = from_lean.lerp(reach, k)
	up = lerpf(from_up, R * 0.9 + h.ground(base + reach) - h.ground(base), k)
	v_lean = Vector2.ZERO
	v_up = 0.0
	_look_to(Vector3(d.x, d.y, -0.95 * smoothstep(0.1, 0.8, v) + 0.6 * maxf(0.0, u - FALL)).normalized(), 14.0, dt)      # it nods as it falls, not before
	return u - FALL

## ... and back up.
func _draw_up(dt: float, rate := 6.0):
	_rise_to(top_h, rate, dt)
	_lean_to(Vector2.ZERO, rate, dt)
	var d := _you()
	_look_to(Vector3(d.x, d.y, 0.1).normalized(), 10.0, dt)      # its head first: its neck follows
	stretch = move_toward(stretch, 1.0, dt * 1.5)

func _act_strike(dt: float) -> bool:
	if brain.told.has("up"):
		_draw_up(dt, 7.0)
		return act > (warn() * 0.85 + (LATE if move == "strike_late" else 0.0)) + 0.95
	var u := _come_down(dt, warn() * 0.85, 10.0)
	if u >= 0.0:
		want_gape = 0.1
		stretch = 1.25
		if brain.once("bite"):
			var at := base + lean
			h.sound("giant_bite", 0.0)
			worry = 0.5
			sand.burst(at, 0.55, false)
			h.quake(0.9, at)
			_bite_at(at, STRIKES)
		if u > 0.34:
			brain.once("up")
	elif act > warn() * 0.8:
		want_gape = 1.0
	return false

## Its whole weight, and the sand carries it.
func _act_slam(dt: float) -> bool:
	var w := warn() * 1.05
	if brain.told.has("up"):
		_draw_up(dt, 6.0)
		return act > w + (LATE if move == "slam_late" else 0.0) + 1.45
	var u := _come_down(dt, w, 70.0)
	if u >= 0.0:
		want_gape = 0.3
		stretch = 1.3
		if brain.once("slam"):
			var at := base + lean
			_hit("slam", at, STRIKES, bite() * 0.9, 50.0)
			_wave(at)
			h.sound("giant_slam", 3.0)
			h.sound("giant_wave", 0.0)
			h.quake(1.4, at, 900.0)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.07)
			sand.burst(at, 0.9, false)
			if h.bed != null:
				h.bed.splash(base.lerp(at, 0.3), at, R, 1.4)
		if u > 0.62:
			brain.once("up")
	return false

## How far round its neck is, 0..1.
func swept() -> float:
	return clampf((act - sweep_w()) / 0.72, 0.0, 1.0)

func sweep_w() -> float:
	return warn() * (1.0 if move == "sweep" else 0.62)

## Laid low to one side, then all the way round to the other.
func _act_sweep(dt: float) -> bool:
	var w := sweep_w()
	if brain.once("side"):
		side = -side if move == "sweep_back" else (1.0 if rng.randf() < 0.5 else -1.0)
		way_a = _you().angle()
		h.sound("giant_growl", 0.0)
	if act < w * 0.7 and move == "sweep":
		way_a = _you().angle()
	var u := swept()
	var low: float = R * 1.0
	if u <= 0.0:
		var k := smoothstep(0.0, w * 0.8, act)
		var at := Vector2.from_angle(way_a - side * SWEEP_A)
		_lean_to(at * lerpf(120.0, SWEEP_L - 40.0, k), 7.0, dt)
		var g: float = h.ground(base + lean) - h.ground(base)
		_rise_to(lerpf(top_h * 0.7, low + g + 16.0, k), 6.0, dt)
		var l := Vector2.from_angle(way_a - side * SWEEP_A * 0.8)
		_look_to(Vector3(l.x, l.y, 0.02).normalized(), 6.0, dt)
		want_gape = 0.2 + 0.4 * k
		stretch = 1.0 + 0.1 * k
		if act > w - TELL:
			_tell()
		return false
	if brain.once("go"):
		h.sound("giant_lash", 2.0)
		from_lean = lean
		from_up = up
	if u < 1.0:
		var e := lerpf(u, smoothstep(0.0, 1.0, u), 0.7)
		var a := way_a + side * SWEEP_A * (2.0 * e - 1.0)
		var d := Vector2.from_angle(a)
		lean = d * lerpf(from_lean.length(), SWEEP_L, minf(1.0, u * 4.0))
		up = lerpf(from_up, low + h.ground(base + lean) - h.ground(base), minf(1.0, u * 4.0))
		v_lean = Vector2.ZERO
		v_up = 0.0
		var f := d.rotated(side * 0.7)
		_look_to(Vector3(f.x, f.y, 0.0).normalized(), 16.0, dt)
		want_gape = 0.85
		stretch = 1.15
		var tip: Vector2 = base + d * (SWEEP_L + 46.0)
		brain.land("sweep", func(x): return Geometry2D.get_closest_point_to_segment(x, base + d * 40.0, tip).distance_to(x) < 40.0, bite() * 0.78, sc.player.p - d.orthogonal() * side * 10.0, 80.0)
		h.quake(0.5, base + lean, 500.0)
		if h.bed != null:
			for i in range(5):
				var q: Vector2 = base + d * h.bed.rng.randf_range(90.0, SWEEP_L + 40.0)
				if h.rock(q).is_empty():
					h.bed.grain(true, q, 5.0, d.orthogonal() * side * h.bed.rng.randf_range(90.0, 300.0), h.bed.rng.randf_range(60.0, 220.0))
			h.bed.puff(true, base + d * h.bed.rng.randf_range(120.0, SWEEP_L), 6.0, 60.0, d.orthogonal() * side * 120.0, 26.0, 1.0)
			if brain.once("rut%d" % int(u * 11.0)):                # scraped the way it went, not outwards
				for r in [120.0, 200.0, 280.0]:
					h.bed.leave(h.bed.TROUGH, base + d * r, Vector2(r * 0.3 + 14.0, 34.0), 4.0, 5.0, 4.0, a + PI * 0.5)
		return false
	stretch = 1.2
	want_gape = 0.4
	if move == "sweep" and brain.si < brain.seq.size() and str(brain.seq[brain.si]) == "sweep_back":
		return act > w + 0.72 + 0.12                       # it lies there, and comes back
	_draw_up(dt, 5.0)
	return act > w + 0.72 + 0.6

## At bay it breathes the whole pit in.
func _act_inhale(dt: float) -> bool:
	var d := _you()
	var you: Vector2 = sc.player.p
	var l := 3.3
	var k := smoothstep(0.0, 0.8, act) * (1.0 - smoothstep(l - 0.5, l, act))
	if brain.once("inhale"):
		h.sound("giant_inhale", 1.0)
	h.pit.pull = lerpf(50.0, 138.0, k)
	_rise_to(130.0, 3.0, dt)
	_lean_to(d * 56.0, 4.0, dt)
	_look_to(Vector3(d.x, d.y, -0.2).normalized(), 6.0, dt)
	stretch = 1.0 + 0.4 * k
	want_gape = k
	if k > 0.3 and rng.randf() < 0.7 and h.bed != null:           # the sand runs up into it
		var a := d.angle() + rng.randf_range(-1.1, 1.1)
		var q := base + Vector2.from_angle(a) * rng.randf_range(90.0, 235.0)
		var m := _head()
		var life := 0.55
		var up_z: float = m.z - h.ground(q)
		for i in range(7):
			var o := Vector2(h.bed.rng.randf_range(-9, 9), h.bed.rng.randf_range(-9, 9))
			h.bed.grain(true, q + o, 3.0, (Vector2(m.x, m.y) - q - o * 0.5) / life, up_z / life + 330.0 * life * 0.5, life * 0.95)
		h.bed.puff(true, q, 4.0, 40.0, (Vector2(m.x, m.y) - q) * 1.2, up_z, 0.9)
	if k > 0.8 and you.distance_to(base) < 74.0 and h.rock(you).is_empty() and not sc.dead and not h.hold():
		if broken("jaws"):
			_hit("inhale", base, 80.0, bite() * 0.6, 120.0)
		else:
			_swallow()
	if act > l:
		h.pit.pull = 50.0
		return true
	return false

## Past the middle: up to its full height, and the whole desert hears it.
func _act_roar(dt: float) -> bool:
	var d := _you()
	_rise_to(top_h + 70.0, 4.0, dt)
	_lean_to(Vector2(sin(act * 7.0) * 34.0, cos(act * 5.3) * 18.0) - d * 30.0, 6.0, dt)
	_look_to(Vector3(d.x * 0.5 + 0.25 * sin(act * 6.0), d.y * 0.5, 0.9).normalized(), 6.0, dt)
	want_gape = 1.0 + 0.12 * sin(act * 41.0)
	stretch = 1.05
	for i in range(3):
		if act > 0.35 + i * 0.5 and brain.once("r%d" % i):
			_wave(base, true)
			h.quake(1.0, sc.player.p, 1200.0)
	return act > 2.3

# ---------------------------------------------------------------- winded

## It has nothing left for a moment: it hangs there, and its throat glows.
func _gasp(secs := 0.0):
	var tall: bool = st in ["stand", "last", "gasp"] and up > 40.0 and not going
	if not tall:
		_come_up()
		act = -0.6
	else:
		act = 0.0
	going = false
	_open("gasp")
	move = ""
	wane = maxf(wane, secs * h.by_tier(OPEN))

## All that glowed is broken: down it goes, wherever it is.
func topple():
	if st == "stun":
		t = minf(t, -brain.long(0.0))
	elif st in OPENS:
		wane = brain.long(wane)
	elif swallow.is_empty() and (st == "hunt" or st in ["stand", "last"] and act >= 0.0 and not going and move != "roar"):
		brain.stop()
		_gasp()

func _st_gasp(dt: float):
	p = base
	show_wake = 0.0
	act += dt
	var d := _you()
	if h.phase == "last":
		h.pit.pull = 0.0
	if act < 0.0:                                     # it only just makes it up
		if brain.once("rise"):
			_erupt(base, 0.7)
		_rise_to(200.0, 5.0, dt)
		_look_to(Vector3(d.x, d.y, 0.4).normalized(), 5.0, dt)
		return
	wane -= dt
	_rise_to(118.0 + 12.0 * sin(sc.t * 3.4), 4.0, dt)          # drawn back, so you look down its throat
	_lean_to(d * 12.0 + d.orthogonal() * 34.0 * sin(sc.t * 1.9), 4.0, dt)
	_look_to(Vector3(d.x, d.y, 0.22 + 0.16 * sin(sc.t * 3.4)).normalized(), 5.0, dt)
	stretch = lerpf(stretch, 1.5, minf(1.0, dt * 4.0))
	want_gape = 0.74 + 0.2 * sin(sc.t * 3.4)
	if brain.once("puff%d" % int(act / 0.92)):
		_bulge(12.0, -1.0, 0.8, 0.14)
	if wane <= 0.0:
		if not swallow.is_empty():
			return
		brain.stop()
		if h.phase == "last":
			_to("last")
			act = 0.0
			_next()
		else:
			_to("stand")
			act = 0.0
			going = true

func _volley():
	h.sound("giant_spit", 0.0)
	v_look += Vector3(0, 0, 3.5)                      # it kicks
	v_lean -= Vector2(look.x, look.y) * 260.0
	h.quake(0.4, base)
	var lead: Vector2 = sc.player.p + (sc.player.get("vel", Vector2.ZERO) as Vector2) * 0.5
	for i in range(3 if h.tier() < 5 else 4):
		var at: Vector2 = lead + (Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(46.0, 110.0) if i > 0 else Vector2.ZERO)
		stones.append({"a": _head(), "p": h.inside(at, 6.0), "t": -0.06 * i, "done": false, "id": rng.randi(), "sp": rng.randf_range(4.0, 9.0), "k": rng.randf_range(0.9, 1.25)})

func _stone_lands(x: Dictionary):
	_hit("stone%d" % int(x.id), x.p, 40.0, bite() * 0.42)
	h.burst(x.p, 6, 0.8, 1.2)
	for i in range(5):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 110.0)
		sc.acts.bit("", x.p, h.ground(x.p) + 6.0, v, rng.randf_range(60.0, 150.0), 0.8, rng.randf_range(0.25, 0.45), "vx_gb_worm_stone")
	h.quake(0.45, x.p, 200.0)
	h.sound("giant_stone", -3.0)

func _head() -> Vector3:
	return line[0] + look * 88.0 if not line.is_empty() else _v(base, h.ground(base) + 188.0)

# ----------------------------------------------------------------- the pit

func _pit():
	ring = {"p": h.sand_near(h.inside(sc.player.p, 120.0), 60.0), "r": 202.0, "a": rng.randf() * TAU}
	_to("pit")
	h.open_pit(ring.p, 212.0, 76.0, 96.0)
	h.sound("giant_sand", 0.0)

func _st_pit(dt: float):
	line = PackedVector3Array()
	ring.a += dt * 2.3
	var at: Vector2 = ring.p + Vector2(cos(ring.a), sin(ring.a)) * float(ring.r)
	_swim(dt, at, 540.0)
	h.quake(0.3, ring.p)
	if t > 3.3 and t < 50.0:
		t = 60.0
		aimp = ring.p
	if t >= 60.0:
		show_wake = move_toward(show_wake, 0.0, dt * 4.0)
		p = ring.p
		if t >= 60.0 + warn() - TELL:
			_tell()
		if t >= 60.0 + warn():
			_rise_at(ring.p, 1.0)
			h.close_pit()

# ----------------------------------------------------------------- the tail

## It comes up on the side of you where the worm lies, no further off than it is
## long, and the rest of it keeps still until it is back down.
func _tail(at: Vector2, hold := 0.0):
	var a: float = (p - at).angle() + rng.randf_range(-0.5, 0.5)
	var b: Vector2 = h.sand_near(h.inside(at + Vector2(cos(a), sin(a) * 0.8) * 205.0, 30.0), 34.0)
	tail = {"base": b, "d": (at - b).normalized(), "t": 0.0, "w": warn() + 0.3, "hold": hold, "held": 0.0, "id": "tail%d" % rng.randi(), "done": false, "at": at}
	_erupt(b, 0.55)

func _tail_step(dt: float):
	if tail.is_empty():
		return
	if st != "hunt" and not tail.done:                  # the rest of it went off somewhere: this end goes with it
		tail.done = true
		tail.t = maxf(tail.t, tail.w + 0.7)
	tail_curve = _tail_line()
	tail_flow = 260.0 if tail.t < tail.w * 0.45 else (-190.0 if tail.t > tail.w + 0.9 else 0.0)
	tail_curve.reverse()
	if float(tail.t) > float(tail.w) * 0.85 and float(tail.held) < float(tail.hold):      # drawn right back, and it waits
		tail.held = float(tail.held) + dt
	else:
		tail.t += dt
	if float(tail.t) > float(tail.w) - TELL * 0.8 and not tail.has("told"):
		tail.told = true
		h.sound("giant_tell", 1.0)
	if tail.t < tail.w * 0.55 and not sc.dead:
		tail.d = Vector2.from_angle(rotate_toward((tail.d as Vector2).angle(), (sc.player.p - tail.base).angle(), dt * 1.6))
	if tail.t >= tail.w + 0.16 and not tail.done:
		tail.done = true
		var a: Vector2 = tail.base
		var b: Vector2 = a + tail.d * 270.0
		brain.land(tail.id, func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < 42.0, bite() * 0.72, Geometry2D.get_closest_point_to_segment(sc.player.p, a, b), 40.0)
		if h.bed != null:
			h.bed.splash(a, b, R * 0.75, 1.15)
			h.bed.leave(h.bed.TROUGH, a.lerp(b, 0.55), Vector2(165, 76), 12.0, 15.0, 8.0, (tail.d as Vector2).angle())
			for q in [0.35, 0.7, 1.0]:
				h.bed.leave(h.bed.WAVE, a.lerp(b, q), Vector2(62, 62), 8.0, 3.0, 0.7, 0.0, 3.0)
		h.quake(1.0, sc.player.p)
		h.sound("giant_slam", 0.0)
		calm_t = 0.0
	if tail.t > tail.w + 2.0:
		tail = {}

## The tail's own curve, from its hole to its tip. It cracks like a whip: what
## is further out turns later, and catches up.
func _tail_line() -> PackedVector3Array:
	var w: float = tail.w
	var tt: float = tail.t
	var l := 270.0 * smoothstep(0.0, w * 0.45, tt)
	if tt > w + 0.7:
		l *= 1.0 - smoothstep(w + 0.7, w + 1.7, tt)
	var b: Vector2 = tail.base
	var z: float = h.ground(b)
	var side := Vector3(-tail.d.y, tail.d.x, 0)
	var pts: Array = [_v(b, z - 420.0), _v(b, z - 168.0), _v(b, z - 20.0)]
	if l > 12.0:
		var q := _v(b, z + 12.0)
		pts.append(q)
		var n := 6
		for i in range(1, n + 1):
			var k := float(i) / n
			var e := lerpf(1.2, 1.5, k)                      # how far it stands up here, radians
			e = lerpf(e, 1.62 + 0.75 * k, smoothstep(w * 0.45, w * 0.95, tt))             # drawn back over its own hole
			var u := clampf((tt - w + 0.03 - 0.05 * k) / 0.14, 0.0, 1.0)
			e = lerpf(e, 0.02, u * u)
			var hop := maxf(0.0, tt - w - 0.16)                # it bounces, the tip last
			var sway: float = sin((tt + float(tail.held)) * 6.0 - k * 2.2) * 12.0 * k * (1.0 if tt < w * 0.9 else 0.0) + (5.0 * k * sin(sc.t * 37.0) if float(tail.held) > 0.0 and tt < w else 0.0)
			q += (Vector3(tail.d.x * cos(e), tail.d.y * cos(e), sin(e)) * l / n) + side * sway * l / 270.0
			var p3 := q
			if tt > w:
				p3.z = maxf(p3.z, z + R * 0.55) + pow(sin(hop * 9.0 - k), 2.0) * 13.0 * k * exp(-hop * 6.0)
			pts.append(p3)
	return Body.soft(Body.curve(pts, 5), 3)

# ------------------------------------------------------------------ the coil

## Loops of it rise round you, one outside the other, and close in: out through
## where they are down in the sand, all on the same side. One long wave a
## round: two would bend it tighter than it goes.
func _coil():
	ring = {"p": h.inside(sc.player.p, 190.0), "r": 280.0, "a": rng.randf() * TAU, "z": -1.0, "turn": 1.0 if rng.randf() < 0.5 else -1.0}
	n_len = COILS
	_to("coil")
	h.sound("giant_sand", 0.0)
	h.sound("giant_growl", 0.0)

func _st_coil(dt: float):
	show_wake = 0.0
	var life := 5.8
	var k := clampf(t / life, 0.0, 1.0)
	ring.r = lerpf(280.0, 160.0, smoothstep(0.08, 0.92, k))
	ring.a += dt * 1.15 * ring.turn
	ring.z = minf(1.0, t / 1.1) if t < life else 1.0 - (t - life) / 0.7
	stretch = 1.34
	flow = 1.15 * ring.r * (1.0 if t < life else 0.0) * 1.6
	want_gape = 0.3 + 0.2 * sin(sc.t * 3.0)
	h.quake(0.32, ring.p)
	p = ring.p + Vector2.from_angle(ring.a) * ring.r
	if t >= life + 0.7:
		n_len = N
		stretch = 1.0
		_breach(ring.p, 0.95)

func _coil_line() -> PackedVector3Array:
	var out := PackedVector3Array()
	var l := (n_len + 6) * Body.STEP * V * stretch
	var n := 340
	var round := 0.0                                    # how far round from its head, radians
	for i in range(n):
		var a: float = ring.a - ring.turn * round
		var r: float = float(ring.r) + LOOP * round / TAU       # each loop outside the one before
		round += l / n / r
		var q: Vector2 = ring.p + Vector2(cos(a), sin(a)) * r
		var wave: float = sin(a - ring.a * 0.35 * ring.turn)
		var z: float = lerpf(-168.0, -40.0 + 128.0 * wave, clampf(ring.z, 0.0, 1.0))
		out.append(_v(q, h.ground(q) + z))
	return out

# ------------------------------------------------------- it changes, it runs

func _change():
	changed = true
	brain.stop()
	brain.recent = []
	brain.mags()
	heard = sc.player.p
	heard_t = sc.t
	move = "roar"
	_stand()
	h.sound("giant_roar", 3.0)
	sc.g.notify("%s is furious now. It has new tricks, and its body will close round you" % h.terms.name, Color("#ff8a4a"))

func _run():
	h.fled("run")
	h.refilled = false                                # there was a second box at the camp
	tail = {}
	brain.stop()
	brain.recent = []
	# the long way round: off to the far end, across it, and home
	var c: Vector2 = h.field.get_center()
	var x: float = h.field.size.x * (0.36 if sc.player.p.x < c.x else -0.36)
	var y: float = h.field.size.y * (0.3 if sc.player.p.y < c.y else -0.3)
	way = [h.sand_near(c + Vector2(x, -y), 30.0), h.sand_near(c + Vector2(x * 0.7, y), 30.0), h.lair]
	to = way[0]
	_to("run")
	h.sound("giant_hurt", 1.0)
	sc.g.notify("It's had enough. It's running for its lair: reload, %sfollow the blood" % ("" if h.wild(sc.contract) else "take the second box at the camp, "), Color("#8fe07a"))

func _st_run(dt: float):
	line = PackedVector3Array()
	want_gape = 0.0
	var far: float = p.distance_to(sc.player.p)
	_swim(dt, to, 168.0 if far < 380.0 else 40.0)
	if wounds.is_empty() or (wounds[-1].p as Vector2).distance_to(p) > 34.0:
		wounds.append({"p": p + Vector2(rng.randf_range(-9, 9), rng.randf_range(-6, 6)), "t": 0.0, "k": rng.randf_range(0.7, 1.3), "a": rng.randf() * TAU})
	if p.distance_to(to) < 30.0 and way.size() > 1:
		way.pop_front()
		to = way[0]
		_erupt(p, 0.45, false)                                # its back breaks the sand as it turns
		h.sound("giant_hurt", -4.0)
	if p.distance_to(to) < 8.0:
		show_wake = move_toward(show_wake, 0.0, dt * 2.0)
		if sc.player.p.distance_to(to) < 330.0:
			h.to("last")
			_stand_last()

func _stand_last():
	if st != "last":
		_from_below(h.lair)
	base = h.lair
	p = base
	top_h = 250.0
	h.open_pit(base, 238.0, 86.0, 50.0)
	_to("last")
	brain.stop()
	move = ""
	act = -1.6
	aimp = base
	h.sound("giant_sand", 0.0)

## At bay: it stands in the pit, and stays there.
func _st_last(dt: float):
	p = base
	show_wake = 0.0
	act += dt
	if act < 0.0:                                     # up it comes, to its full height
		var d := _you()
		if brain.once("rise"):
			_erupt(base, 1.0)
			h.sound("giant_roar", 2.0)
		_rise_to(top_h, 3.4, dt)
		_look_to(Vector3(d.x, d.y, 0.25).normalized(), 4.0, dt)
		_lean_to(Vector2.ZERO, 4.0, dt)
		want_gape = 0.9
		return
	h.pit.pull = 50.0
	if move == "":
		_next()
		return
	_deal(dt)

## You are back on your feet at the camp (giant_hunt.gd fall()): this part of
## the fight starts again, what you broke stays broken.
func again():
	swallow = {}
	stones = []
	tail = {}
	rings = []
	bites = []
	run = {}
	h.close_pit()
	line = PackedVector3Array()
	form = ""
	n_len = N
	stretch = 1.0
	want_gape = 0.0
	brain.again()
	sc.rolls.edge = 0.0
	wary = false
	heard_t = -99.0
	if h.phase == "last":
		hp = maxf(hp, top * FLEE)
		_to("hunt")
		_stand_last()
	elif h.phase == "fight":
		hp = maxf(hp, top * TURN) if changed else minf(top, maxf(hp, top * (1.0 - 0.08 * broken_parts().size())))
		p = h.sand_near(h.lair)
		_to("hunt")
		_rest(2.5)

func holds() -> bool:
	return not swallow.is_empty()

# --------------------------------------------------------------- swallowed

func _swallow():
	swallow = {"t": 0.0, "need": top * 0.03, "hp": float(sc.player.hp)}
	want_gape = 0.0
	_bulge(-1.0, 15.0, 1.1, 0.26)
	h.sound("giant_gulp", 2.0)
	sc.g.notify("It's swallowed you! Shoot your way out", Color("#ff6a4a"))

func _inside(dt: float):
	swallow.t += dt
	sc.player.p = h.inside(Vector2(base) if st != "path" else base, 40.0)
	if float(swallow.need) <= 0.0 or float(swallow.t) >= SW_T:
		_spat_out(float(swallow.need) <= 0.0)

## Out you go, whatever you did: half your health at worst, never your life.
func _spat_out(cut: bool):
	var lose: float = sc.g.personal.max_hp() * (0.25 if cut else 0.5)
	if not (sc.g.get("devmode") != null and sc.g.devmode.god()):
		sc.player.hp = maxf(1.0, float(sc.player.hp) - lose)
	sc.player.since_hit = 0.0
	swallow = {}
	var a := rng.randf_range(0.6, 2.5)
	var at := base
	for k in range(12):
		var q: Vector2 = h.inside(base + Vector2.from_angle(a + k * 0.5) * 220.0, 30.0)
		if not sc.blocked(q, 8.0):
			at = q
			break
	sc.player.p = at
	h.burst(at, 16, 1.0, 1.8)
	h.sound("giant_hurt" if cut else "giant_spit", 1.0)
	sc.hurt_flash = 1.0
	if cut:
		_wound(top * 0.03, Color.WHITE)
		sc.g.notify("You cut your way out", Color("#8fe07a"))
		if st in ["stand", "last"]:
			brain.stop()
			_gasp(2.8)

# ------------------------------------------------------------------- shape

func _shape():
	match st:
		"path", "stun", "arch":
			var out := PackedVector3Array()
			var n := 184
			var l := LONG * 1.25
			var side := Vector3.ZERO
			if path.size() > 1:
				var f := path[-1] - path[0]
				side = Vector3(-f.y, f.x, 0).normalized()
			for i in range(n + 1):
				var q := _on_path(s - l * i / n)
				if st != "stun":                              # it lashes as it goes over, the tail most of all
					var free := clampf((q.z - h.ground(Vector2(q.x, q.y)) - 10.0) / 154.0, 0.0, 1.0)
					q += side * sin(i * 0.07 - sc.t * 4.0) * free * (6.0 + 26.0 * pow(float(i) / n, 2.0))
				out.append(q)
			if sag > 0.0:
				# its head is down first and the rest slaps down after it, length by length
				for i in range(out.size()):
					var u := clampf(sag * 2.1 - minf(1.0, i / 120.0) * 1.1, 0.0, 1.0)
					var k := smoothstep(0.0, 1.0, u)
					var late := maxf(0.0, sag * 2.1 - minf(1.0, i / 120.0) * 1.1 - 1.0)
					var q := out[i]
					var gz: float = h.ground(Vector2(q.x, q.y)) + _lying(Vector2(q.x, q.y).distance_to(base))
					var on := smoothstep(gz - 60.0, gz, q.z)
					if on > 0.0:
						var hop := pow(sin(late * 7.0), 2.0) * exp(-late * 3.6) * 14.0
						var heave := writhe * maxf(0.0, sin(i * 0.10 - sc.t * 5.0)) * 13.0 + writhe * 34.0 * exp(-pow(i / 16.0, 2.0))
						q.z = lerpf(q.z, minf(q.z, gz), k) + (hop + heave) * on
						q += side * writhe * sin(i * 0.10 - sc.t * 5.0) * 9.0 * clampf(Vector2(q.x, q.y).distance_to(base) / 90.0 - 0.3, 0.0, 1.0)
						out[i] = q
			line = out
			if st != "stun":
				var tip := line[0] - line[3]
				var fore := _on_path(s + 66.0) - line[0]      # its head turns before its neck does
				look = (tip.normalized() + (fore.normalized() * 0.8 if fore.length() > 20.0 else Vector3.ZERO)).normalized() if tip.length() > 1.0 else look
				look = _shaken(look)
			else:
				var fl := (line[0] - line[5]).normalized()
				look = look.lerp(Vector3(fl.x, fl.y, 0.02 + 0.05 * sin(sc.t * 3.0) + 0.45 * writhe).normalized(), 0.2)
		"crouch", "stand", "last", "gasp":
			line = _standing()
		"snap":
			line = _standing() if up > -DEEP + 1.0 and bites.any(func(b): return float(b.t) >= 0.0 and float(b.t) < 0.72) else PackedVector3Array()
		"coil":
			line = _coil_line()
			look = (line[0] - line[3]).normalized()
		"dying":
			pass

## It shakes what it has bitten, as a dog does a rat.
func _shaken(d: Vector3) -> Vector3:
	return d if worry <= 0.0 else (d + Vector3(-d.y, d.x, 0.35) * sin(sc.t * 33.0) * 0.42 * minf(1.0, worry * 2.5)).normalized()

## How high its middle lies this far from its hole: the hole swallows the end.
func _lying(d: float) -> float:
	var u := 1.0 - clampf(d / 190.0, 0.0, 1.0)
	return lerpf(-R * 2.2, R * 0.8, sqrt(1.0 - u * u))

## Out of its hole, up, and over towards you.
func _standing() -> PackedVector3Array:
	var z: float = h.ground(base)
	if up < 6.0:
		return Body.curve([_v(base, z + up), _v(base, z + up - 280.0), _v(base, z + up - 644.0)], 20)
	var tall := clampf(up / 168.0, 0.0, 1.0)
	var sway := Vector2(sin(sc.t * 1.7), cos(sc.t * 1.3) * 0.7) * 12.5 * tall
	var low := Vector2(sin(sc.t * 1.7 - 1.1), cos(sc.t * 1.3 - 1.1) * 0.7) * 12.5 * tall            # the wave comes up from below
	look = _shaken(look)
	var hd := _v(base + lean + sway, z + up)
	# one long swing from its hole up to its head, which turns at its own joint
	var foot := _v(base, z - 90.0)
	var l := foot.distance_to(hd)
	var a := Vector3(0, 0, l * 0.95)
	var back := clampf(-lean.dot(Vector2(look.x, look.y)) / 110.0, 0.0, 1.0)       # drawn back to strike: its neck takes a wider bend
	var b := (Vector3(look.x, look.y, look.z * 0.7) * tall + Vector3(0, 0, 1.0 - 0.7 * tall) + Vector3(lean.x, lean.y, 0) * 0.004).normalized() * l * (lerpf(1.0, 0.8, tall) - 0.3 * back)
	var late := (trail - lean) * 0.32 + low * 0.7       # its middle is where its neck was a moment ago
	var pts := PackedVector3Array()
	for i in range(30):
		var u := 1.0 - i / 30.0
		var u2 := u * u
		var u3 := u2 * u
		var q := foot * (2.0 * u3 - 3.0 * u2 + 1.0) + a * (u3 - 2.0 * u2 + u) + hd * (3.0 * u2 - 2.0 * u3) + b * (u3 - u2)
		var mid := sin(u * PI)
		pts.append(q + Vector3(late.x, late.y, 0) * mid * mid)
	pts.append(foot)
	pts.append(_v(base, z - 1100.0))
	return pts

## Its line as the lengths can lie along it: evenly spaced, no corners, and
## where one move ends and the next begins it runs over from the one curve into
## the other instead of jumping.
func _settle(dt: float):
	var f := Vector2(look.x, look.y)
	if st in ["path", "arch"]:
		facing = _far()
	elif f.length() > 0.35:
		facing = Vector2.from_angle(f.angle() if form == "" else rotate_toward(facing.angle(), f.angle(), dt * 3.0))
	if line.is_empty():
		form = ""
		shown = line
		return
	line = _eased(line)
	# thrown flat along the ground it would fold at its hole: there its bend is spread out
	var thrown := smoothstep(0.25, 1.4, lean.length() / maxf(up, 60.0)) if st in ["stand", "crouch", "last"] else 0.0
	if thrown > 0.0:
		var wide := Body.soft(Body.soft(line, 12), 12)
		for i in range(line.size()):
			line[i] = line[i].lerp(wide[i], thrown)
	var now: String = {"crouch": "stand", "last": "stand", "gasp": "stand", "stun": "path", "arch": "path"}.get(st, st)
	if now != form:
		carry = PackedVector3Array()
		if form != "" and not shown.is_empty() and shown[0].distance_to(line[0]) < 170.0:
			for i in range(mini(shown.size(), line.size())):
				carry.append(shown[i] - line[i])
		carry_t = 0.0
		form = now
	carry_t += dt
	if carry_t < BLEND:
		var k := 1.0 - smoothstep(0.0, BLEND, carry_t)
		for i in range(mini(carry.size(), line.size())):
			line[i] += carry[i] * k
		line = Body.soft(line, 5)
	shown = line

func _eased(x: PackedVector3Array) -> PackedVector3Array:
	return Body.soft(Body.soft(Body.even(x, GRAIN, (n_len + 4) * Body.STEP * V * maxf(stretch, 1.1)), 5), 5)

## Body on the move above the sand knocks you down.
func _touch(dt: float):
	if line.is_empty() or sc.dead or not swallow.is_empty() or st in TALL or st in OPENS:
		if st in ["stun", "arch"]:
			_solid(0.0)
		return
	if _solid(0.0) and float(sc.player.roll) <= 0.0 and sc.t - float(hits.get("touch", -9.0)) > (1.4 if st == "path" else 1.0):     # so long a body takes its time going by
		hits["touch"] = sc.t
		sc.hurt_player(graze(), sc.player.p + Vector2(0, -10), true)

func _solid(_x: float) -> bool:
	var hit := false
	for q in Body.places(line, Body.FIRST, Body.STEP * stretch, n_len):
		var c: Vector3 = q[0]
		var gz: float = h.ground(Vector2(c.x, c.y))
		if c.z - R > gz + 20.0 or c.z + R * 0.6 < gz:
			continue
		var d: Vector2 = sc.player.p - Vector2(c.x, c.y)
		var need := R * 0.74 + 6.0
		if d.length() < need:
			hit = true
			sc.player.p = sc._move(sc.player.p, (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * (need - d.length()), 6.0)
	return hit

# ----------------------------------------------------------------- being hit

## Where each length stands on the plane you shoot in (a round crosses what it
## seems to cross on the screen).
## Which way over the ground it is stretched out: where its backs start from.
func _far() -> Vector2:
	var f := facing
	match st:
		"path", "stun", "arch":
			var x := Vector2(path[-1].x - path[0].x, path[-1].y - path[0].y)
			f = x if x.length() > 4.0 else Vector2(look.x, look.y)
		"dying", "dead":
			f = aimp
	return f.normalized() if f.length() > 0.01 else Vector2(0, 1)

## Its lengths as they lie now: [place, way, back].
func strung() -> Array:
	return Body.strung(line, Body.FIRST, Body.STEP * stretch, n_len, _shift_at, _far(), st == "coil")

func _aim_points():
	spots = []
	mouth = Vector2.INF
	if line.is_empty() or st == "dead":
		return
	var vt: float = sc.vox.view_tan
	var i := 0
	for q in Body.places(line, Body.FIRST, Body.STEP * stretch, n_len):
		var c: Vector3 = q[0]
		var gz: float = h.ground(Vector2(c.x, c.y))
		if c.z > gz - 6.0:
			spots.append([Vector2(c.x, c.y - (c.z - gz - sc.GUN_H) * vt), i, c])
		i += 1
	var hd := line[0]
	var gh: float = h.ground(Vector2(hd.x, hd.y))
	if hd.z > gh - 10.0:
		var m := hd + look * 82.0
		mouth = Vector2(m.x, m.y - (m.z - gh - sc.GUN_H) * vt)
		spots.append([Vector2(hd.x, hd.y - (hd.z - gh - sc.GUN_H) * vt) + Vector2(look.x, look.y) * 28.0, -1, hd])

func _piece(i: int) -> String:
	if i < 0:
		return "jaws"
	for q in PARTS:
		if i >= int(q[2]) and i <= int(q[3]):
			return q[0]
	return "collar" if i < 1 else "back"

func shot(b: Dictionary, q: Vector2):
	if not swallow.is_empty():
		swallow.need = float(swallow.need) - float(b.dmg)
		flash = 0.6
		b.life = -1.0
		return
	var best := INF
	var at: Array = []
	if mouth != Vector2.INF and gape > 0.4 and Geometry2D.get_closest_point_to_segment(mouth, b.p, q).distance_to(mouth) < 40.0:
		best = 0.0
		at = [mouth, -2, line[0]]
	for x in spots:
		var d: float = (x[0] as Vector2).distance_squared_to(b.p)
		if d < best and Geometry2D.get_closest_point_to_segment(x[0], b.p, q).distance_to(x[0]) < R * 0.9:
			best = d
			at = x
	if at.is_empty() or (b.get("wild", []) as Array).has(at[1]):
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var hp_: Vector2 = Geometry2D.get_closest_point_to_segment(at[0], b.p, q)
	var k := _strike(int(at[1]), float(b.dmg) * (brain.bonus() if bool(b.get("player", true)) else 1.0))
	if k > 0.3:
		sc.acts.splash(hp_ - dir * 10.0, dir.angle(), sc.GUN_H)
		sc.acts.chips(hp_ - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_ember", 0.6)
	else:                                             # off the shell
		sc.acts.chips(hp_ - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_spark", 0.5)
		if rng.randf() < 0.3:
			h.sound("foot_ricochet", -8.0)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [at[1]]
	else:
		b.life = -1.0

func on_line(a: Vector2, b: Vector2) -> bool:
	return spots.any(func(x): return Geometry2D.get_closest_point_to_segment(x[0], a, b).distance_to(x[0]) < R * 0.9)

## One blow on length i (-1 the head, -2 down the throat). Gives back how much
## of it got through.
func _strike(i: int, dmg: float) -> float:
	var key := _piece(i)
	var k := SHELL
	if i == -2:
		k = 1.25 if st in OPENS else 0.8
		key = "jaws"
	elif i == -1:
		k = maxf(SHELL * 2.0, 0.35 * gape) if not broken("jaws") else 0.5
	else:
		k = maxf(RAW if broken(key) else SHELL, open() * (1.0 if st in OPENS else 0.55))      # it holds itself tight, but for the openings
	k = minf(k, 0.05) if h.phase == "wake" else brain.worth(key, k)
	if k > 0.3:
		sc.feel.mark("hit")
	_wound(dmg * k, Color.WHITE)
	if not broken(key):
		part[key] = float(part[key]) - dmg * maxf(k, 0.16)
		if broken(key):
			_break(key)
	return k

func _wound(dmg: float, _c: Color):
	flash = maxf(flash, 0.35)
	if h.phase == "fight":                             # one part of the fight never runs into the next
		var low := top * (FLEE if changed else TURN)
		if hp - dmg <= low and hp > low - 1.0:
			dmg = maxf(0.0, hp - low)
			wane = minf(wane, 0.5)
			if st == "stun":
				t = maxf(t, -0.7)
	if h.phase == "run":
		dmg *= 0.2
		hp = maxf(top * 0.2, hp - dmg)
		return
	hp -= dmg
	if hp <= 0.0 and st != "dying" and st != "dead":
		_die()

func _break(key: String):
	h.sound("giant_crack", 2.0)
	h.sound("giant_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	var at: Vector3 = line[0] if not line.is_empty() else _v(p, h.ground(p))
	for x in spots:
		if _piece(int(x[1])) == key:
			at = x[2]
			for i in range(3):
				var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0)
				sc.acts.bit("", Vector2(at.x, at.y), at.z, v, rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.8, 1.7), "vx_gb_worm_shard_%d" % (rng.randi() % 4))
	var say := {"collar": "Its collar is broken: it can't spit any more", "belly": "Its belly shell is broken: it can't pull the sand down any more", "back": "Its tail shell is broken: no more tail", "jaws": "Its jaws are broken: it can't swallow you now"}
	sc.g.notify(str(say[key]), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)
	if key == "belly":
		h.close_pit() if h.phase != "last" else null
	if key == "back":
		tail = {}
	if st in ["stand", "last"] and hp > 0.0 and act >= 0.0 and not going and move != "roar":
		brain.stop()
		_gasp(2.8)

func swing(r: float, arc: float, dmg: float) -> bool:
	if not swallow.is_empty():
		swallow.need = float(swallow.need) - dmg
		return true
	for x in spots:
		var c: Vector3 = x[2]
		var d := Vector2(c.x, c.y) - (sc.player.p as Vector2)
		if d.length() < r + R and c.z - h.ground(Vector2(c.x, c.y)) < R * 2.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			_strike(int(x[1]), dmg * brain.bonus())
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	if not swallow.is_empty():
		swallow.need = -1.0
		return
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + R * 0.6 and c.z - h.ground(Vector2(c.x, c.y)) < 126.0:
			var key := _piece(int(x[1]))
			if not best.has(key) or gd < float(best[key][0]):
				best[key] = [gd, int(x[1])]
	for key in best:                                  # a charge cracks shell that rounds don't
		var k: float = 1.0 - 0.5 * clampf(float(best[key][0]) / (r + R * 0.6), 0.0, 1.0)
		if not broken(key):
			part[key] = float(part[key]) - dmg * k * 0.9
			if broken(key):
				_break(key)
		_wound(dmg * k * maxf(0.3, open()), Color.WHITE)

## A grenade that crosses its open mouth goes down.
func _gulp(dt: float):
	if gulp > 0.0:
		gulp -= dt
		if gulp <= 0.0:
			h.sound("explode", 0.0)
			h.sound("giant_hurt", 2.0)
			h.quake(1.0, sc.player.p, 900.0)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.14)
			puffed = 1.0
			v_gape = 14.0
			v_look += Vector3(0, 0, 6.0)
			var m := _head()
			for i in range(8):
				sc.acts.smoke(Vector2(m.x, m.y) + Vector2.from_angle(rng.randf() * TAU) * 20.0, m.z, 1.6)
			for i in range(16):
				var v := Vector2(look.x, look.y).rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(60.0, 220.0)
				sc.acts.bit("", Vector2(m.x, m.y), m.z, v, rng.randf_range(-20.0, 120.0), 1.1, rng.randf_range(0.6, 1.3), "vx_act_ember" if i % 3 else "vx_gb_worm_shard_%d" % (rng.randi() % 4))
			flash = 1.0
			if not broken("jaws"):
				part.jaws = float(part.jaws) - part_top("jaws") * 0.5
				if broken("jaws"):
					_break("jaws")
			_wound(top * 0.05, Color.WHITE)
			if st in ["stand", "last"] and not going:
				brain.stop()
				_gasp(3.8)
		return
	if gape < 0.4 or mouth == Vector2.INF or not st in ["stand", "last", "gasp"]:
		return
	var vt: float = sc.vox.view_tan
	for nd in sc.nades:
		if not bool(nd.player) or str(nd.kind) != "shock" and str(nd.kind) in sc.Boosts.HARMLESS:
			continue
		var q: Vector2 = nd.p - Vector2(0, (sc.nade_z(nd) - sc.GUN_H) * vt)
		var foot: Vector2 = nd.p
		if q.distance_to(mouth) < 60.0 or foot.distance_to(mouth) < 52.0 or (float(nd.t) >= float(nd.fly) * 0.8 and foot.distance_to(base) < 72.0):
			sc.nades.erase(nd)
			gulp = 0.55
			want_gape = 0.0
			_bulge(-1.0, 6.0, 0.55, 0.22)
			h.sound("giant_gulp", 0.0)
			return

## Your crew fires at whatever of it is soft.
func _allies(_dt: float):
	if open() < 0.3 or spots.is_empty() or not h.fighting():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var x: Array = spots[rng.randi() % spots.size()]
		var d: Vector2 = (x[0] as Vector2) - a.p
		if d.length() < 430.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

# ----------------------------------------------------------------- its end

func _die():
	hp = 0.0
	tail = {}
	stones = []
	swallow = {}
	rings = []
	bites = []
	run = {}
	brain.stop()
	if line.is_empty():
		base = h.sand_near(p)
		up = 84.0
		line = _standing()
	base = Vector2(base) if st in TALL else Vector2(line[-1].x, line[-1].y)
	_to("dying")
	h.close_pit()
	h.sound("giant_death", 3.0)
	h.quake(1.2, sc.player.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.3)
	cork = 0.7
	flow = 0.0
	trail = lean
	var d: Vector2 = Vector2(1.0 if base.x < h.field.get_center().x else -1.0, 0.34).normalized()
	aimp = d

## It rears to its full height, thrashes, and comes down its whole length.
func _st_dying(dt: float):
	stretch = lerpf(stretch, 1.2, minf(1.0, dt * 2.0))
	var z: float = h.ground(base)
	var d3 := Vector3(aimp.x, aimp.y, 0)
	if t < 2.2:
		# up in great jerks, each weaker than the last, its jaws clashing
		var fit := 1.0 - smoothstep(1.3, 2.2, t)
		want_gape = 0.55 + 0.5 * signf(sin(t * 11.0)) * fit
		_rise_to(REAR, 3.2, dt)
		_lean_to(Vector2(sin(t * 8.0) * 120.0, cos(t * 6.1) * 52.0) * fit - aimp * 64.0 * (1.0 - fit), 8.0, dt)
		_look_to(Vector3(sin(t * 8.0 - 0.9) * 0.9 * fit, 0.4 - 0.5 * (1.0 - fit), 0.8).normalized(), 8.0, dt)
		trail = trail.lerp(lean, minf(1.0, dt * 4.2))
		flow = lerpf(flow, (up - was_up) / maxf(dt, 0.001) + 150.0 * fit, minf(1.0, dt * 14.0))
		line = _standing()
		if rng.randf() < 0.3:
			h.burst(base, 4, 0.9, 1.2)
		return
	flow = 0.0
	# it goes over: its root first, its head last and hardest
	var u := (t - 2.2) / 1.15
	line = _fallen(u, z)
	want_gape = 0.8 if u < 1.0 else lerpf(0.12, 0.34, smoothstep(1.0, 2.6, u) + 0.35 * sin(minf(u - 1.0, 1.9) * 5.0) * smoothstep(2.9, 1.2, u))
	look = (line[0] - line[4]).normalized()
	if u >= 1.0 and not hits.has("down"):
		hits["down"] = true
		h.quake(1.6, sc.player.p, 1200.0)
		h.sound("giant_slam", 4.0)
		if h.bed != null:
			for i in range(6):                             # all along it, however it lies
				var a := _along(0.96 - i * 0.15)
				h.bed.splash(a, _along(0.81 - i * 0.15), R, 1.5)
				h.bed.leave(h.bed.WAVE, a, Vector2(92, 84), 13.0, 5.0, 1.0, 0.0, 3.6)
		h.blow(base + aimp * 200.0, 0.0, 0.0)
	if u >= 1.25 and not hits.has("head"):              # its head comes down after
		hits["head"] = true
		h.quake(0.8, sc.player.p, 1200.0)
		h.burst(_along(0.05), 14, 1.2, 1.8)
	if u >= 2.6 and not hits.has("sigh"):                # one last breath over the sand
		hits["sigh"] = true
		_bulge(9.0, -1.0, 0.7, 0.12)
		if h.bed != null:
			for i in range(12):
				var o: Vector2 = Vector2(look.x, look.y).normalized().rotated(h.bed.rng.randf_range(-0.5, 0.5))
				h.bed.puff(true, _along(0.0) + Vector2(look.x, look.y) * 80.0, 14.0, 44.0, o * h.bed.rng.randf_range(60.0, 210.0), 8.0, 1.5, 0.4 + 0.03 * i)
	if t > 5.8:
		_to("dead")
		_lie_dead()
		h.killed()

## The place on the ground under it, k 0 (head) .. 1 (where it lies out to its hole).
func _along(k: float) -> Vector2:
	var q := line[clampi(int(k * FALLEN / GRAIN), 0, line.size() - 1)]
	return Vector2(q.x, q.y)

## Its body going over, u 0..1 and a while after; 9 and it lies there.
func _fallen(u: float, z: float) -> PackedVector3Array:
	var pts: Array = []
	# as it goes over its weight hauls the rest of it up out of the hole
	var l := lerpf(REAR + 102.0, FALLEN, smoothstep(0.0, 1.05, u))
	var n := 48
	var flat := base                                   # out from its hole, along the ground
	var up_z := -102.0                                  # it starts to turn down in there, and lies flat when it is out
	for i in range(n + 1):
		var k := float(i) / n
		if i > 0:
			var e := clampf(u * 1.28 - 0.28 * k * k, 0.0, 1.0)
			var a := lerpf(PI * 0.5 + 0.25 * k * (1.0 - e), 0.0, e * e * e * smoothstep(0.0, 0.42, k))
			# it comes down in one long S: straight, it would reach out of its den
			flat += aimp.rotated(BENDS * cos(k * TAU) * smoothstep(0.0, 1.0, u)) * cos(a) * l / n
			up_z += sin(a) * l / n
		var late := maxf(0.0, u - 1.0 - 0.22 * k)
		var hop := pow(sin(late * 6.0), 2.0) * exp(-late * 4.5) * 16.0 * k
		pts.push_front(_v(flat, z + up_z + hop))
	pts.append(_v(base, z - 252.0))
	pts.append(_v(base, z - 588.0))
	return Body.curve(pts, 4)

func _lie_dead():
	if h.terms.has("lie"):
		var q: Array = h.terms.lie
		base = Vector2(float(q[0]), float(q[1]))
		aimp = Vector2(float(q[2]), float(q[3]))
		for k in h.terms.get("broken", []):
			part[k] = 0.0
	else:
		base = base if base != Vector2.ZERO else h.lair
		aimp = aimp if aimp.length() > 0.5 and aimp.length() < 2.0 else Vector2(1.0, 0.2).normalized()
		h.terms.lie = [base.x, base.y, aimp.x, aimp.y]
		h.terms.broken = broken_parts()
	hp = 0.0
	stretch = 1.2
	line = _eased(_fallen(9.0, h.ground(base)))
	cork = 0.7
	look = Vector3(aimp.x, aimp.y, -0.03).normalized()
	want_gape = 0.34
	gape = 0.34
	crown = 0.42

func loot_at() -> Dictionary:
	return {} if st != "dead" or line.is_empty() or taken else {"p": Vector2(line[2].x, line[2].y + R)}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

# ----------------------------------------------------------------- drawing

func marks() -> Array:
	var out: Array = []
	for x in swells():
		out.append({"p": x[0], "r": SNAP_R if st == "snap" else BITES, "k": clampf(float(x[1]), 0.0, 1.0)})
	match st:
		"crouch":
			out.append({"p": aimp, "r": SLAMS, "k": t / (warn() + 0.35)})
		"plough":
			if not run.is_empty() and float(run.s) < float(run.l) - 20.0:
				out.append({"p": (run.a as Vector2) + run.d * maxf(0.0, float(run.s)), "to": (run.a as Vector2) + run.d * (float(run.l) + 40.0), "r": PLOUGH_R, "k": clampf(t / (warn() * 0.95), 0.0, 1.0)})
		"stand", "last":
			if act >= 0.0 and not going:
				var hold := LATE if move.ends_with("_late") else 0.0
				match move:
					"strike", "strike_late", "slam", "slam_late":
						var w := warn() * (0.85 if move.begins_with("strike") else 1.05) + hold
						if act < w + FALL:
							out.append({"p": base + (aimp - base).limit_length(LUNGE), "r": STRIKES, "k": act / w})
							if move.begins_with("slam"):
								out.append({"p": base + (aimp - base).limit_length(LUNGE), "r": RING_R, "k": act / w, "wait": true})
					"sweep", "sweep_back":
						if swept() < 1.0 and brain.told.has("side"):
							var a := way_a - side * SWEEP_A
							out.append({"p": base, "r": SWEEP_L + 60.0, "a0": lerpf(a, way_a + side * SWEEP_A, swept()), "a1": way_a + side * SWEEP_A, "k": clampf(act / sweep_w(), 0.0, 1.0) if swept() <= 0.0 else 1.0, "way": side})
	for r in rings:
		if not r.soft:
			out.append({"p": r.p, "r": _ring_l(r), "k": 1.0, "ring": true})
	for x in stones:
		out.append({"p": x.p, "r": 40.0, "k": clampf(float(x.t) / FLY, 0.0, 1.0)})
	if not tail.is_empty() and not tail.done:
		out.append({"p": tail.base, "to": tail.base + tail.d * 270.0, "r": 38.0, "k": (tail.t + float(tail.held)) / (float(tail.w) + float(tail.hold) + 0.16)})
	return out

## The light inside it at one length of it (-1: its head). Only every third length
## of a part is lit, so it is a few separate sections and never a whole lit worm.
func _heart(i: int) -> float:
	if i < 1:
		return brain.glow(_piece(i))
	return brain.glow(_piece(i)) if i % 3 == 0 else 0.0

func draw(v):
	v.gild_pale = true
	_draw_all(v)
	v.gild_pale = false

func _draw_all(v):
	# it goes into the sand at the rim on your side of it
	var low := func(q: Vector2) -> float: return h.top(q + Vector2(0, R * 1.04)) + 1.0
	var gz := 0.0
	for x in wounds:
		if sc.visible_at(x.p, 20.0):
			gz = h.ground(x.p)
			var fade := clampf((70.0 - float(x.t)) / 12.0, 0.0, 1.0)
			v.put("vx_gb_worm_blot", x.p, x.a, 1.25 * float(x.k) * (0.4 + 0.6 * fade), Color(0, 0, 0.1, 1), gz - 1.5 * (1.0 - fade) - 0.5, x.p.y - 20.0)
			if fposmod(float(x.p.x), 3.0) < 1.0:
				v.add_light(x.p, gz + 5.0, 34.0, Color(1.0, 0.5, 0.2), 0.5 * fade)
	sand.draw(v)
	for x in stones:
		var u := clampf(float(x.t) / FLY, 0.0, 1.0)
		var a: Vector3 = x.a
		var g1: float = h.ground(x.p)
		var q := Vector2(a.x, a.y).lerp(x.p, u)
		var z := lerpf(a.z, g1, u) + sin(u * PI) * 74.0
		v.put("vx_gb_worm_stone", q, sc.t * float(x.sp), 1.6 * float(x.k), Color(0, 0, 0, 1), z, q.y + 6.0)
		v.add_light(q, z, 60.0, Color(1.0, 0.55, 0.2), 0.9)
	if not line.is_empty() and swallow_shows():
		var bad: bool = broken("jaws")
		var hurt := {}
		for i in range(n_len):
			if broken(_piece(i)):
				hurt[i] = true
		Body.draw(v, line, {"head": _far(), "flat": st == "coil", "look": look, "open": gape, "stretch": stretch, "n": n_len, "broken": hurt, "gild": _heart, "jaws": [bad, false, bad, bad],
			"flash": flash * 0.24, "floor": h.floor_z, "tail": st in ["path", "arch", "coil"], "ground": low, "roll": sin(sc.t * 0.8) * 0.05, "glow": (gape if st != "dead" else 0.0) + (1.0 if gulp > 0.0 else 0.0),
			"jaw": func(i): return ((float(jaws_at[i]) - gape) * 1.12 + sin(sc.t * 6.0 + i * 1.9) * 0.05 if st != "dead" else [0.0, 0.25, -0.05, 0.12][i]),
			"crown": crown, "sway": _blade, "fan": clampf(flow / 400.0, 0.0, 1.0), "swell": _swell_at, "shift": _shift_at, "twist": _twist_at})
	if not tail.is_empty():
		_draw_tail(v, tail_curve, low)

func swallow_shows() -> bool:
	return true

## The tail is drawn from its tip: the last length first, then back down.
func _draw_tail(v, tl: PackedVector3Array, low: Callable):
	Body.floor_z = h.floor_z
	var k := 0.86
	var row := Body.places(tl, 62.0 * k * 0.8, Body.STEP * 0.8, 18)
	if row.is_empty() or tl[0].z < h.ground(tail.base):
		return
	var d0: Vector3 = -(row[0][1] as Vector3)
	var f: Vector2 = -tail.d
	var w := Body.Limbs.aim(d0, Body.back(d0, f))
	var at := tl[0]
	# the scythes close as it strikes
	Body.tail(v, row[0][0], w, k * 0.8, flash * 0.4, low.call(Vector2(at.x, at.y)), 1.0 - 0.7 * smoothstep(tail.w * 0.8, tail.w, tail.t))
	for i in range(1, row.size()):
		var q: Vector3 = row[i][0]
		var d: Vector3 = -(row[i][1] as Vector3)
		var low_z: float = low.call(Vector2(q.x, q.y))
		var b := Body.Limbs.aim(d, Body.back(d, f))
		var size := k * lerpf(0.72, 0.95, minf(1.0, i / 9.0))
		Body._part(v, "ring_x" if broken("back") else Body.shell(i), q, b, Vector3(0, 0, Body.AXIS), size, flash * 0.4, low_z)
		if not broken("back"):
			Body.dress(v, N - 4 - i, q, b, size, flash * 0.4, low_z)

func shade():
	if not line.is_empty():
		for q in Body.places(line, Body.FIRST, Body.STEP * stretch * 2.0, n_len / 2):
			var c: Vector3 = q[0]
			var o := Vector2(c.x, c.y)
			var z: float = c.z - h.ground(o)
			if z > -R and sc.visible_at(o, 60.0):
				sc._shadow(o + Vector2(0.42, 0.3) * maxf(z, 0.0) * 0.55, R * 1.35, clampf(0.85 - z / 420.0, 0.2, 0.85) * (0.4 if st in TALL else 0.75))
	for x in stones:
		sc._shadow(x.p, 16.0, 0.7 * clampf(float(x.t) / FLY, 0.0, 1.0))
	if not tail.is_empty():
		for q in Body.places(tail_curve, Body.FIRST, 18.0, 14):
			sc._shadow(Vector2(q[0].x, q[0].y), R, 0.6)

## The crest of a wave in the sand, so you can see when to roll.
func fx(ci: CanvasItem, vt: float):
	for r in rings:
		var l := _ring_l(r)
		var c: Vector2 = r.p - Vector2(0, h.ground(r.p) * vt)
		h.after.wave(ci, c, l, (1.0 - l / RING_R) * (0.35 if r.soft else 1.0) * smoothstep(40.0, 110.0, l))

## Inside it: the dark, its ribs closing, and how nearly you are through.
func hud(ci: Control, caps: Font):
	if swallow.is_empty():
		if gullet != null:
			gullet.visible = false
		return
	var sz: Vector2 = ci.get_viewport_rect().size
	var c := sz * 0.5
	var left := 1.0 - float(swallow.t) / SW_T
	var done := 1.0 - clampf(float(swallow.need) / (top * 0.03), 0.0, 1.0)
	if gullet == null:
		gullet = ColorRect.new()
		gullet.show_behind_parent = true
		gullet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/gullet.gdshader")
		gullet.material = m
		ci.add_child(gullet)
	gullet.visible = true
	gullet.size = sz
	for k in {"size": sz, "t": sc.t, "done": done, "hit": flash}:
		gullet.material.set_shader_parameter(k, {"size": sz, "t": sc.t, "done": done, "hit": flash}[k])
	var tx := "SHOOT YOUR WAY OUT"
	var w := caps.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	ci.draw_string(caps, Vector2(c.x - w * 0.5, sz.y * 0.68), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.95, 0.98, 1.0))
	ci.draw_rect(Rect2(c.x - 160.0, sz.y * 0.68 + 12.0, 320.0, 8.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(c.x - 160.0, sz.y * 0.68 + 12.0, 320.0 * done, 8.0), Color("#ffd27a"))
	ci.draw_rect(Rect2(c.x - 160.0, sz.y * 0.68 + 25.0, 320.0 * left, 3.0), Color("#8fd8ea"))
