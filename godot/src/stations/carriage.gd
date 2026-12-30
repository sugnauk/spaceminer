extends RefCounted
## A tram or a mag-train you get on the way you walk into a lift
## (lift_car.gd): its doors slide open, the roof comes away so you can see
## inside, you walk in and turn round, the doors shut and off it goes with
## you standing in it among the other passengers. At the far end the doors
## open and you walk out. This is one carriage: where it stands, its doors and
## your steps. The room moves it along its line (station_deck.gd's trams,
## surface.gd's mag-train), steps it with step() and draws it with draw().
##
##   car.board(player.p, then)     # when it stands at the stop; then() once the doors are shut
##   car.carry(player)             # every frame of the ride, after moving p
##   car.arrive()                  # it has stopped: doors, out, stage "" again
##
## Models: deck_homes.py (vx_sm_tram_l and _r, its two halves: put_car();
## vx_sm_tramdoor), street.py
## (vx_city_train, _nose, vx_city_traindoor).

const Voxel := preload("res://src/art/voxel.gd")
const Folk := preload("res://src/onfoot/folk.gd")

const V := 1.5
## at: the doorways along the car, slide: how far a leaf runs, leaf: half its
## width, out: how far from the middle the leaves hang, floor: what you stand
## on, sill: where the roof is cut away, tall: the model's height (voxels);
## seats: [x, y] of the benches.
const KINDS := {
	"tram": {"at": [-36.0, 36.0], "slide": 8.5, "leaf": 4.25, "out": 17.8, "half": 17.0, "len": 78.0, "floor": 6.0, "sill": 18.0, "tall": 46.0,
		"seats": [[-52, 11], [-52, -11], [-18, 11], [18, -11], [18, 11], [52, -11]]},
	"train": {"at": [0.0], "slide": 9.5, "leaf": 4.75, "out": 17.6, "half": 16.6, "len": 64.0, "floor": 8.5, "sill": 19.5, "tall": 46.0,
		"seats": [[-51, 11], [-29, -11], [-18, 11], [29, 11], [40, -11], [51, 11]]},
}
const HALF_AT := 38.5 * V       # a tram's half from the middle of the car
const OPEN_T := 0.45            # the leaves' stroke, as a lift's
const ROOF_T := 0.4
const WALK := 92.0
const NEAR := 52.0

var kind := "tram"
var d: Dictionary
var model := ""
var leaf := ""
var p := Vector2.ZERO
var a := 0.0
var z := 0.0                    # the ground it runs on
var side := 1.0                 # which side its doors open: 1 is to the right of the way it faces
var k := 0.0                    # doors: 0 shut .. 1 open
var roof := 1.0                 # 1 on .. 0 cut away
var door := 0.0                 # the doorway you use, along the car (wu)
var stage := ""                 # "", "in", "turn", "shut", "ride", "open", "out"
var hold := 0.0
var done := Callable()
var sound := ""
var riders: Array = []          # {who, at, face, sit}

func _init(kd: String, model_: String, leaf_: String, seed_ := 0):
	kind = kd
	d = KINDS[kd]
	model = model_
	leaf = leaf_
	var seats: Array = d.seats
	for i in range(3):
		var s: Array = seats[(seed_ + i * 2) % seats.size()]
		riders.append({"who": Folk.make("town", seed_ * 7 + i * 31 + 5), "at": Vector2(s[0], s[1]) * V, "face": -PI * 0.5 if s[1] > 0 else PI * 0.5})

func along() -> Vector2:
	return Vector2.from_angle(a)

## Out of the side whose doors open.
func out() -> Vector2:
	return Vector2(-sin(a), cos(a)) * side

## On the platform before the doorway x along the car.
func front(x: float) -> Vector2:
	return p + along() * x + out() * (float(d.out) * V + 21.0)

## Where you stand on board.
func spot() -> Vector2:
	return p + along() * door

func near_door(q: Vector2) -> float:
	var best: float = d.at[0] * V
	for x in d.at:
		if front(x * V).distance_squared_to(q) < front(best).distance_squared_to(q):
			best = x * V
	return best

func busy() -> bool:
	return stage != ""

func riding() -> bool:
	return stage == "ride"

func board(from: Vector2, then := Callable()):
	door = near_door(from)
	stage = "in"
	done = then

func carry(player: Dictionary):
	player.p = spot()
	player.face = out().angle()
	player.moving = false

func arrive():
	stage = "open"
	hold = 0.2

static func walk(player: Dictionary, to: Vector2, dt: float) -> bool:
	var v: Vector2 = to - (player.p as Vector2)
	var stp := minf(WALK * dt, v.length())
	player.moving = v.length() > 0.5
	if player.moving:
		player.p = (player.p as Vector2) + v.normalized() * stp
		player.face = lerp_angle(float(player.face), v.angle(), minf(1.0, dt * 14.0))
		player.walk = float(player.walk) + stp
	return v.length() <= stp + 0.5

## idle_open: it stands at a stop with nobody of yours aboard, doors open.
func step(dt: float, player: Dictionary, idle_open := false):
	sound = ""
	var want := idle_open
	match stage:
		"in":
			want = true
			var lined := absf(((player.p as Vector2) - spot()).dot(along())) < 3.0
			if not lined or inside(player.p) <= 0.0 and k <= 0.6:
				walk(player, front(door), dt)
			elif walk(player, spot(), dt):
				stage = "turn"
				hold = 0.22
		"turn":
			want = true
			player.moving = false
			player.face = lerp_angle(float(player.face), out().angle(), minf(1.0, dt * 12.0))
			hold -= dt
			if hold <= 0.0:
				stage = "shut"
		"shut":
			want = false
			if k <= 0.0:
				stage = "ride"
				if done.is_valid():
					done.call()
		"ride":
			want = false
		"open":
			hold -= dt
			want = hold <= 0.0
			if k > 0.75:
				stage = "out"
		"out":
			want = true
			if walk(player, front(door) + out() * 6.0, dt):
				player.moving = false
				stage = ""
	var was := k
	k = move_toward(k, 1.0 if want else 0.0, dt / OPEN_T)
	roof = move_toward(roof, 0.0 if stage != "" else 1.0, dt / ROOF_T)
	if (was <= 0.0 and k > 0.0) or (was >= 1.0 and k < 1.0):
		sound = "tick"

## Is a point of the ground view on the car, or the ones coupled to it (long:
## half the length of them all)? vt: how far up the screen height goes.
func struck(q: Vector2, vt: float, long := 0.0) -> bool:
	for h in [0.0, 0.35, 0.7, 1.0]:
		var v := q + Vector2(0, (z + float(d.tall) * V * h) * vt) - p
		if absf(v.dot(along())) < maxf(long, float(d.len) * V) and absf(v.dot(out())) < float(d.half) * V + 6.0:
			return true
	return false

## How far inside a point is: 0 out on the platform, 1 past the doorway.
func inside(q: Vector2) -> float:
	var v := q - p
	if absf(v.dot(along())) > float(d.len) * V:
		return 0.0
	return clampf((float(d.half) * V + 6.0 - absf(v.dot(out()))) / 12.0, 0.0, 1.0)

## Your height above the ground while you get on, ride and get off.
func lift(q: Vector2) -> float:
	return z + float(d.floor) * V * inside(q) if stage != "" else z

func order() -> float:
	return p.y + float(d.half) * V

## Your place in the drawing order: on its floor, in front of its cut side.
func your_order(q: Vector2) -> float:
	return order() + 0.6 + (q.y - p.y) * 0.002 if stage != "" and inside(q) > 0.0 else q.y + 0.1

## The car itself. A tram is two halves (one sheet can't hold it), each a voxel
## past the middle. The southern one hides the other's open end; on a level
## track the eastern one goes on top, or a line shows.
static func put_car(v, nm: String, at: Vector2, ang: float, tint: Color, high: float, o: float):
	if not nm.contains("tram_l"):
		v.put(nm, at, ang, 1.0, tint, high, o)
		return
	var f := Vector2.from_angle(ang)
	var east := 0.1 if (f.y > 0.0 if absf(f.y) > 0.02 else f.x > 0.0) else 0.0
	v.put(nm, at - f * HALF_AT, ang, 1.0, tint, high, o + 0.1 - east)
	v.put(nm.replace("tram_l", "tram_r"), at + f * HALF_AT, ang, 1.0, tint, high, o + east)

func draw(v, tint := Color(0, 0, 0, 1)):
	var o := order()
	var part := lerpf(float(d.sill) / float(d.tall), 1.0, smoothstep(0.0, 1.0, roof))
	put_car(v, model, p, a, Voxel.cut(tint, part) if part < 0.999 else tint, z, o)
	# the leaves, hung outside and slid apart along the car
	var f := along()
	var open := smoothstep(0.0, 1.0, k)
	var high := 27.0                    # a leaf's height, cut where the car is
	var left := lerpf((float(d.sill) - float(d.floor)) / high, 1.0, smoothstep(0.0, 1.0, roof))
	for s in [-1.0, 1.0]:
		var n: Vector2 = Vector2(-f.y, f.x) * s
		var o2 := o + 0.9 if n.y > -0.2 else o - 0.9
		for x in d.at:
			for e in [-1.0, 1.0]:
				var q: Vector2 = p + f * (float(x) + e * (float(d.leaf) + (open * float(d.slide) if s == side else 0.0))) * V + n * float(d.out) * V
				v.put(leaf, q, a, 1.0, Voxel.cut(tint, left) if left < 0.999 else tint, z + float(d.floor) * V, o2)
	if roof < 0.6:
		for r in riders:
			var q: Vector2 = p + f * r.at.x + Vector2(-f.y, f.x) * r.at.y
			Folk.draw(v, r.who, q, a + float(r.face), z + float(d.floor) * V, o + 0.3 + (q.y - p.y) * 0.002, 0.0, false, "", "sit")


func light(v, col: Color):
	var in_ := maxf(k, 1.0 - roof)
	if in_ > 0.0:
		v.add_light(p + along() * door, z + 40.0, 120.0, Color(1.0, 0.93, 0.8), 0.9 * in_)
	if k > 0.0:
		v.add_light(front(door) - out() * 8.0, z + 20.0, 60.0, col, 0.7 * k)
