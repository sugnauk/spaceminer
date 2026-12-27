extends RefCounted
## A lift you walk into: a portal with two leaves that slide open as you come
## near, the lit car behind them, and the steps of a ride (in through the
## doors, turn round, doors shut) and of an arrival (doors open, walk out).
## Models: art/voxel/pipeline/hangars.py (vx_lf_<kit>_*). The room draws it
## with draw(), steps it with step() and gives it the player to move.
##
## p is the middle of the sill on the floor; you stand at front() to call it.

const Voxel := preload("res://src/art/voxel.gd")
const FactionStyle := preload("res://src/factions/faction_style.gd")

const T := 24.0
const FRAMES := 6
const OPEN_T := 0.45            # the leaves' stroke
const HALF := 33.0              # half its width (wu)
const DEEP := 39.0              # how far it reaches back from the sill
const CAR := Vector2(0, -13)    # where you stand in the car
const NEAR := 46.0              # the doors open for you from here
const WALK := 92.0
const GLOW := {"white": Color(0.4, 0.9, 1.0), "clan": Color(1.0, 0.75, 0.35), "hive": Color(1.0, 0.25, 0.45), "gilt": Color(1.0, 0.8, 0.4),
	"yard": Color(1.0, 0.9, 0.7), "dark": Color(1.0, 0.35, 0.3)}
## Each kind of station's hangar and lift kit (faction_style.gd STATIONS).
const KIT := {"concord": "white", "clans": "clan", "swarm": "hive", "free_port": "gilt", "colony": "yard", "syndicate": "dark", "none": "dark"}

var p := Vector2.ZERO
var z := 0.0                    # the floor it stands on, above the ground
var kit := "yard"
var k := 0.0                    # 0 shut .. 1 open
var stage := ""                 # "", "in", "turn", "shut" (a ride), "open", "out" (an arrival)
var hold := 0.0
var done := Callable()          # called once the doors have shut on you
var sound := ""                 # one for the room to play this frame

func _init(at: Vector2, kt := "yard"):
	p = at
	kit = kt

## The kit a scene's opts ask for (region, den, your own base).
static func kit_for(opts: Dictionary) -> String:
	if str(opts.get("style", "")) == "den":
		return "dark"
	if opts.has("region"):
		return str(KIT.get(str(opts.region), "yard"))
	return "white" if str(opts.get("style", "")) == "white" else "yard"

func front() -> Vector2:
	return p + Vector2(0, 16)

func solid() -> Rect2:
	return Rect2(p + Vector2(-HALF, -DEEP), Vector2(HALF * 2.0, DEEP + 5.0))

func busy() -> bool:
	return stage != ""

## Step in: done is called when the doors have shut behind you.
func ride(then: Callable):
	stage = "in"
	done = then

## Nobody in it, doors shut.
func rest():
	stage = ""
	k = 0.0
	done = Callable()

## You come out of it: the doors open and you walk clear.
func arrive(player: Dictionary):
	stage = "open"
	hold = 0.25
	k = 0.0
	player.p = p + CAR
	player.face = PI * 0.5
	player.moving = false

func _go(player: Dictionary, to: Vector2, dt: float) -> bool:
	var d: Vector2 = to - (player.p as Vector2)
	var stp := minf(WALK * dt, d.length())
	player.moving = d.length() > 0.5
	if player.moving:
		player.p = (player.p as Vector2) + d.normalized() * stp
		player.face = lerp_angle(float(player.face), d.angle(), minf(1.0, dt * 14.0))
		player.walk = float(player.walk) + stp
	return d.length() <= stp + 0.5

func step(dt: float, player: Dictionary, others: Array = []):
	sound = ""
	var want := false
	match stage:
		"in":
			want = true
			# line up with the doors, then through them once they are wide enough
			if k > 0.6 or (player.p as Vector2).distance_to(front()) > 3.0:
				if absf((player.p as Vector2).x - p.x) > 3.0 and (player.p as Vector2).y > p.y + 4.0:
					_go(player, front(), dt)
				elif k > 0.6 and _go(player, p + CAR, dt):
					stage = "turn"
					hold = 0.22
			else:
				player.moving = false
		"turn":
			want = true
			player.moving = false
			player.face = lerp_angle(float(player.face), PI * 0.5, minf(1.0, dt * 12.0))
			hold -= dt
			if hold <= 0.0:
				stage = "shut"
		"shut":
			if k <= 0.0:
				stage = "gone"
				hold = 6.0
				if done.is_valid():
					done.call()
		"gone":
			hold -= dt                  # still here: the ride never came, so let you out
			if hold <= 0.0:
				stage = "open"
		"open":
			hold -= dt
			want = hold <= 0.0
			if k > 0.75:
				stage = "out"
		"out":
			want = true
			if _go(player, front() + Vector2(0, 8), dt):
				player.moving = false
				stage = ""
		"":
			want = (player.p as Vector2).distance_to(front()) < NEAR and not bool(player.get("seated", false))
			for q in others:
				want = want or (q as Vector2).distance_to(front()) < NEAR * 0.7
	var was := k
	k = move_toward(k, 1.0 if want else 0.0, dt / OPEN_T)
	if (was <= 0.0 and k > 0.0) or (was >= 1.0 and k < 1.0):
		sound = "tick"

## In the car or in its doorway: the room lets nobody else move you.
func carries(q: Vector2) -> bool:
	return absf(q.x - p.x) < 24.0 and q.y < p.y + 4.0 and q.y > p.y - DEEP

func draw(v, tint := Color(0, 0, 0, 1)):
	var m := "vx_lf_%s_" % kit if kit != "hive" else "vx_hh_lf_"      # hive_halls.py
	v.put(m + "back", p + Vector2(0, -20), 0.0, 1.0, tint, z, p.y - 44.0)
	v.put(m + "door_%d" % clampi(roundi(smoothstep(0.0, 1.0, k) * (FRAMES - 1)), 0, FRAMES - 1), p + Vector2(0, -2.5), 0.0, 1.0, tint, z, p.y - 2.0)
	v.put(m + "front", p, 0.0, 1.0, tint, z, p.y + 4.0)

func light(v):
	var c: Color = GLOW[kit]
	v.add_light(p + Vector2(0, 12), z + 20.0, 70.0, c, 0.5 + 0.7 * k)
	if k > 0.0:
		v.add_light(p + CAR, z + 34.0, 60.0, Color(1.0, 0.94, 0.82), 1.3 * k)      # the car's own lamp
