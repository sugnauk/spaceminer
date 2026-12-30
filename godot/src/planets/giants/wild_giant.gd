extends RefCounted
## A giant beast met without a contract (careers/big_hunts.gd stray_for()),
## before it is woken: what you see of each kind while it goes about its own
## business, and whether your shot hit it. The hunt (giant_hunt.gd) has no
## signs, bait or camp then; hit it once and it comes for you, and the fight is
## the same as in a contract.
##   worm    a ridge of sand that crosses the ground, and stops to listen
##   hill    a hill, which breathes (hillback.gd draws and wakes itself)
##   crab    a volcano in the lava that looks back (volcano_crab.gd wakes itself)
##   kraken  a long glow under the ice (kraken.gd _lurk)
##   ray     its shadow, now and then (storm_ray.gd _lurk)
##   stag    feeds in the flowers, and moves off when you come near (stag.gd wakes itself)
##   stilt   the biggest tree in the wood (stiltwalker.gd draws and wakes itself)

const NEAR := 330.0              # this close you can't miss it
const RIDGE := [15.0, 23.0, 24.0, 22.0, 19.0, 15.0, 11.0, 7.0]      # how high each length of it lifts the sand
const REACH := {"worm": 58.0, "kraken": 72.0, "ray": 150.0}
const SAW := {"worm": "Something is moving under the sand. It isn't interested in you", "hill": "That hill is breathing",
	"kraken": "There's something long under the ice", "ray": "A shadow went over you, and there's no cloud that shape",
	"stilt": "The biggest tree in this wood is breathing", "crab": "That volcano has eyes", "stag": "Something tall is feeding in the flowers, and it's lit from inside"}

var h
var sc
var kind := ""
var met := false                 # it has shown itself
var p := Vector2.ZERO            # the worm's ridge
var to := Vector2.ZERO
var a := 0.0
var pace := 0.0
var rest := 0.0
var up := 0.0                    # how high the ridge stands, 0..1
var shed := 0.0
var path: Array = []             # where its nose has been, newest first

func _init(hunt):
	h = hunt
	sc = h.sc
	kind = str(h.terms.kind)
	p = h.sand_near(h._at(0.12, 0.3), 30.0)
	_choose()

func _choose():
	to = h.sand_near(h._at(h.rng.randf_range(0.08, 0.92), h.rng.randf_range(0.12, 0.8)), 40.0)

func at() -> Vector2:
	return p if kind == "worm" else h.beast.p

func shown() -> bool:
	match kind:
		"worm":
			return up > 0.4
		"ray":
			return h.beast.st == "cross_over"
	return true

func step(dt: float):
	if kind == "worm":
		_ridge(dt)
	if not met and shown() and at().distance_to(sc.player.p) < NEAR + (170.0 if kind == "ray" else 0.0):
		met = true
		h.g.notify("%s. Leave it alone and it'll leave you alone" % SAW[kind], Color("#a7e2d6"))
		h.sound({"worm": "giant_far", "hill": "hill_step", "kraken": "krak_groan", "ray": "ray_call", "stilt": "sw_creak", "crab": "vc_groan", "stag": "hill_call"}[kind], -8.0)

## It goes from place to place, slows down, listens, and goes on.
func _ridge(dt: float):
	rest -= dt
	var d := to - p
	if d.length() < 24.0:
		rest = h.rng.randf_range(2.5, 6.0)
		_choose()
	pace = move_toward(pace, 0.0 if rest > 0.0 else 92.0, dt * 60.0)
	a = rotate_toward(a, d.angle(), dt * 1.3)
	var q: Vector2 = p + Vector2.from_angle(a) * pace * dt
	if h.field.grow(-30.0).has_point(q):
		p = q
	else:
		_choose()
		a = rotate_toward(a, (to - p).angle(), dt * 3.0)
		p = p.move_toward(to, pace * dt)
	up = move_toward(up, clampf(pace / 60.0, 0.25, 1.0) if h.rock(p, 12.0).is_empty() else 0.0, dt * 1.4)
	if up <= 0.02:
		return
	var f := Vector2.from_angle(a)
	if path.is_empty() or p.distance_to(path[0]) > 8.0:
		path.push_front(p)
		path.resize(mini(path.size(), 34))
	for i in range(RIDGE.size()):                    # the body behind the nose, bending after it
		h.bed.live(h.bed.HEAP, _back(26.0 * i), Vector2(47.0 - 2.0 * i, 35.0 - 2.0 * i), RIDGE[i] * up, 0.0, a, 0.13 + 0.09 * i)
	shed += pace * dt
	if shed > 34.0:
		shed = 0.0
		h.flatten(p, _back(34.0), 42.0, 0.9)
		h.bed.leave(h.bed.TROUGH, _back(26.0 * RIDGE.size()), Vector2(32, 15), 2.0, 1.6 * up, 6.0, a)
		if sc.visible_at(p, 80.0):
			h.dust(p + f * 26.0, 2.0, 0.5, 9.0)
			h.quake(0.10, p, 300.0)

## Where it was d behind its nose.
func _back(d: float) -> Vector2:
	var i := int(d / 8.0)
	return path[i] if i < path.size() else (path.back() if not path.is_empty() else p)

## Your shot went from b.p to q: true if that was it.
func hit(b: Dictionary, q: Vector2) -> bool:
	return not kind in ["hill", "stilt", "crab", "stag"] and shown() and Geometry2D.get_closest_point_to_segment(at(), b.p, q).distance_to(at()) < float(REACH[kind])

func near_blast(q: Vector2, r: float) -> bool:
	return shown() and at().distance_to(q) < r + float(REACH.get(kind, 110.0))
