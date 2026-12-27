extends RefCounted
## The shape a shot has to cross to hit something: an ellipse as long and wide
## as what is drawn, turned the way it faces. Ships measure theirs from the
## hull they fly (flight/dogfight.gd half()); on foot, people are a plain
## circle and everything with another build has a row in FOOT, animals in WILD.

const BODY := 10.0               # a person, and anything without a row
## [half length, half width, how far its middle sits ahead of where it stands],
## measured off the models without barrels, horns and tails, and never thinner
## than BODY, so nothing small is a hard target.
const FOOT := {
	"warden": [19.0, 18.0, 3.0], "arc": [10.0, 16.0, 2.0], "mender": [17.0, 20.0, 2.0], "breaker": [17.0, 28.0, 0.0],
	"harpooner": [13.0, 10.0, 0.0], "sapper": [14.0, 10.0, 0.0], "burner": [14.0, 10.0, 0.0], "mortar": [11.0, 10.0, -3.0], "bike": [38.0, 13.0, 0.0],
	"gundrone": [14.0, 14.0, 0.0], "screener": [14.0, 11.0, 0.0], "hound": [22.0, 10.0, 6.0],
	"gunner": [12.0, 12.0, 2.0], "brute": [15.0, 20.0, 1.0], "leaper": [18.0, 11.0, 2.0], "spitter": [20.0, 14.0, 0.0], "officer": [15.0, 17.0, 0.0],
	"broodling": [12.0, 10.0, 2.0], "thorn": [12.0, 10.0, 2.0], "carrier": [29.0, 24.0, 2.0], "sketh": [20.0, 31.0, 0.0],
}
const WILD := {
	"antler": [24.0, 11.0, 5.0], "loper": [24.0, 11.0, 4.0], "woolback": [27.0, 14.0, 6.0], "tapir": [22.0, 11.0, 7.0],
	"lizard": [15.0, 9.0, 2.0], "crab": [11.0, 17.0, 3.0], "beetle": [15.0, 11.0, 2.0], "snail": [18.0, 9.0, 2.0],
	"ibex": [18.0, 10.0, 4.0], "goat": [18.0, 10.0, 4.0], "pig": [17.0, 10.0, 2.0], "capybara": [17.0, 11.0, 2.0], "ox": [24.0, 14.0, 4.0], "turtle": [13.0, 15.0, 0.0], "pangolin": [18.0, 9.0, -4.0],
	"cat": [17.0, 9.0, 0.0], "dog": [20.0, 9.0, 3.0],
	"stalker": [27.0, 12.0, 4.0], "ravager": [39.0, 15.0, 4.0], "burrower": [41.0, 19.0, 0.0], "rimeclaw": [23.0, 20.0, 5.0],
	"mirejaw": [33.0, 23.0, 7.0], "razorwing": [17.0, 32.0, 0.0],
}

# ------------------------------------------------------------------ the shape

## Does the line a-b cross the shape at c, facing ang? grow: the shot's own
## width, added all round.
static func crossed(c: Vector2, ang: float, half: Vector2, a: Vector2, b: Vector2, grow := 0.0) -> bool:
	var h := half + Vector2(grow, grow)
	var far := maxf(h.x, h.y)
	if Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c) > far * far:
		return false
	return Geometry2D.get_closest_point_to_segment(Vector2.ZERO, (a - c).rotated(-ang) / h, (b - c).rotated(-ang) / h).length_squared() < 1.0

## Where that line first meets it: its nearest point to the middle when it
## starts inside or never gets there.
static func entry(c: Vector2, ang: float, half: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var u := Geometry2D.segment_intersects_circle((a - c).rotated(-ang) / half, (b - c).rotated(-ang) / half, Vector2.ZERO, 1.0)
	return a.lerp(b, u) if u >= 0.0 else Geometry2D.get_closest_point_to_segment(c, a, b)

## How far its edge is from its middle, looking along dir.
static func edge(ang: float, half: Vector2, dir: Vector2) -> float:
	var d := dir.normalized().rotated(-ang)
	return 1.0 / (d / half).length() if d != Vector2.ZERO else half.y

# -------------------------------------------------------------------- on foot

## [middle, facing, half size] of an enemy.
static func foe(e: Dictionary) -> Array:
	var row: Array = FOOT.get(str(e.get("bot", "")) + str(e.get("wr", "")) + str(e.get("co", "")) + str(e.get("brood", "")), [])
	if row.is_empty() or e.has("r"):
		var r := float(e.get("r", BODY))          # a boss says how wide it is
		return [e.p, 0.0, Vector2(r, r)]
	return _row(row, e.p, float(e.get("face", 0.0)), 1.0)

## The same of an animal (planets/wildlife.gd). round: its size without a row.
static func beast(a: Dictionary, round: float) -> Array:
	var row: Array = WILD.get(str(a.kind), [])
	return _row(row, a.p, float(a.face), float(a.k)) if not row.is_empty() else [a.p, 0.0, Vector2(round, round)]

static func _row(row: Array, p: Vector2, face: float, k: float) -> Array:
	return [p + Vector2.from_angle(face) * float(row[2]) * k, face, Vector2(row[0], row[1]) * k]

static func on_line(s: Array, a: Vector2, b: Vector2, grow := 0.0) -> bool:
	return crossed(s[0], s[1], s[2], a, b, grow)

## How far its body reaches from where it stands, towards a point.
static func girth(e: Dictionary, to: Vector2) -> float:
	var s := foe(e)
	var d: Vector2 = (to - (e.p as Vector2)).normalized()
	return edge(s[1], s[2], d) + ((s[0] as Vector2) - (e.p as Vector2)).dot(d)
