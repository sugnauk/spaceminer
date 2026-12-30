extends RefCounted
## Darts: the board, what a dart scores, the throw itself and a match of START
## down to exactly nothing. No scene; darts_table.gd plays it on the real board.
##
## A place on the board is (right, up) from the bull, in its own voxels
## (art/voxel/pipeline/darts.py R has the same rings).
##
## The throw (Hand): your hand sways, so the ring does. Hold, and it draws back:
## the ring closes and goes still, stays so for a moment (steady()), then your arm
## tires and it opens and shakes. Let go and the dart lands somewhere in the ring,
## mostly near its middle, carried on a little if your hand was still moving.

const START := 201
const NUMS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const BULL := 1.6
const RING := 3.3
const T0 := 8.6
const T1 := 10.4
const D0 := 14.6
const D1 := 16.4
const OUT := 19.5
const LINE := "It has to come down to exactly nothing"

var left := [START, START]
var turn := 0
var thrown: Array = []           # this turn: {p, n, by, text}
var before := START              # what was left when the turn began
var bust := false
var winner := -1
var darts := [0, 0]              # thrown in all

func start(first := 0):
	left = [START, START]
	turn = first
	thrown = []
	before = START
	bust = false
	winner = -1
	darts = [0, 0]

## What a dart there is worth: {n: points, by: 0 to 3, text}.
static func score(p: Vector2) -> Dictionary:
	var r := p.length()
	if r < BULL:
		return {"n": 50, "by": 2, "text": "Bullseye"}
	if r < RING:
		return {"n": 25, "by": 1, "text": "25"}
	if r >= D1:
		return {"n": 0, "by": 0, "text": "Off the board" if r >= OUT else "No score"}
	var n: int = NUMS[int(fposmod(rad_to_deg(atan2(p.x, p.y)) + 9.0, 360.0) / 18.0) % 20]
	var by := 3 if r >= T0 and r < T1 else (2 if r >= D0 else 1)
	return {"n": n * by, "by": by, "text": ["", "%d", "Double %d", "Treble %d"][by] % n}

## The middle of a bed: spot(20, 3) is the treble twenty. 25 and 50: the bull.
static func spot(n: int, by := 1) -> Vector2:
	if n >= 25:
		return Vector2.ZERO if n == 50 else Vector2(0, (BULL + RING) * 0.5)
	return Vector2.UP.rotated(NUMS.find(n) * TAU / 20.0) * Vector2(1, -1) * [0.0, (T1 + D0) * 0.5, (D0 + D1) * 0.5, (T0 + T1) * 0.5][by]

## What to throw at with so much left: [number, times]. Never more than is left.
static func aim_for(n: int) -> Array:
	if n > 60:
		return [20, 3]
	if n <= 20:
		return [n, 1]
	if n == 50 or n == 25:
		return [n, 1]
	if n <= 40 and n % 2 == 0:
		return [n / 2, 2]
	if n % 3 == 0:
		return [n / 3, 3]
	return [mini(20, n - 2), 1]      # leaves something that one dart can take

static func called(a: Array) -> String:
	return "the bull" if a[0] >= 25 else ["", "%d", "double %d", "treble %d"][a[1]] % a[0]

## A dart lands. Returns what it scored; the turn goes on until next() is called.
func land(p: Vector2) -> Dictionary:
	var s := score(p)
	s["p"] = p
	thrown.append(s)
	darts[turn] += 1
	var rest: int = left[turn] - int(s.n)
	if rest < 0:
		bust = true
		left[turn] = before
	else:
		left[turn] = rest
		if rest == 0:
			winner = turn
	return s

## Is this turn over?
func done() -> bool:
	return thrown.size() >= 3 or bust or winner >= 0

func next():
	turn = 1 - turn
	thrown = []
	bust = false
	before = left[turn]

## Where a regular's next dart lands: skill 0 to 1.
func theirs(skill: float, r: RandomNumberGenerator) -> Vector2:
	var a := aim_for(left[turn])
	if a[0] == 20 and a[1] == 3 and skill < 0.35:
		a = [20, 1]                  # they know what they can hit
	var wide := lerpf(4.6, 1.5, skill)
	return spot(a[0], a[1]) + Vector2(r.randfn(0.0, wide), r.randfn(0.0, wide))

# ---------------------------------------------------------------- the throw

class Hand:
	const LOOSE := 5.6               # how wide the ring is before you hold
	const TIGHT := 1.35              # and at its best
	const DRAW := 0.75               # s until it is
	const STILL := 0.85              # s it stays so
	const TIRE := 1.8                # s until your arm gives out
	const TAP := 0.14                # let go sooner than this and nothing is thrown
	const SWAY := 1.5
	const CARRY := 0.05              # s of your hand's own movement the dart takes with it

	var aim := Vector2.ZERO          # where you point it
	var held := -1.0                 # s, -1: at rest
	var t := 0.0
	var v := Vector2.ZERO            # how fast you move it
	var _was := Vector2.ZERO

	func step(dt: float):
		t += dt
		if dt > 0.0:
			v = v.lerp((aim - _was) / dt, minf(1.0, dt * 18.0))
		_was = aim
		if held >= 0.0:
			held += dt

	func rest(at: Vector2):
		aim = at
		_was = at
		v = Vector2.ZERO
		held = -1.0

	func steady() -> bool:
		return held >= DRAW and held <= DRAW + STILL

	## 0 fresh, 1 your arm has given out.
	func tired() -> float:
		return clampf((held - DRAW - STILL) / TIRE, 0.0, 1.0)

	func wide() -> float:
		if held < 0.0:
			return LOOSE
		return lerpf(lerpf(LOOSE, TIGHT, smoothstep(0.0, DRAW, held)), LOOSE, smoothstep(0.0, 1.0, tired()))

	## The middle of the ring, sway and all.
	func at() -> Vector2:
		var calm := SWAY * (wide() - TIGHT * 0.75) / LOOSE
		var p := aim + Vector2(sin(t * 1.7) + 0.4 * sin(t * 3.1 + 1.0), 0.8 * sin(t * 2.3 + 2.0) + 0.3 * cos(t * 4.3)) * calm
		var k := tired()
		return p + Vector2(sin(t * 31.0), cos(t * 27.0)) * 0.5 * k * k

	## Where it goes if you let go now.
	func let_go(r: RandomNumberGenerator) -> Vector2:
		var far := r.randf() * r.randf()      # mostly near the middle
		return at() + (v * CARRY).limit_length(4.0) + Vector2.from_angle(r.randf() * TAU) * wide() * far
