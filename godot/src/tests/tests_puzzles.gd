extends RefCounted
## Field engineering puzzles: every Beam Relay chamber is solvable by its
## stored solution in exactly par moves, starts with its doors shut, and a
## contract builds a playable site. Run with tools/test.sh puzzles.

const Beam := preload("res://src/puzzles/beam.gd")
const Chambers := preload("res://src/puzzles/beam_chambers.gd")
const SiteBeam := preload("res://src/stations/site_beam.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_beam_rules, test_beam_chambers, test_beam_contract]

func ok(c: bool, what: String):
	t.ok(c, what)

## Mirrors, splitters, filters, doors and the suit blocking the beam.
func test_beam_rules():
	var ch := {"map": [
		"#######",
		"#S...A#",
		"#.....#",
		"#B.../#",
		"###D###",
		"##.U.##",
		"#######"],
		"parts": {"A": {"k": "emit", "dir": "s", "col": "w"}, "B": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}}}
	var c := Beam.parse(ch)
	var st := Beam.new_state(c)
	ok(Beam.reflect(Vector2i(0, 1), 0) == Vector2i(-1, 0), "a / mirror turns a southbound beam west")
	ok(Beam.reflect(Vector2i(0, 1), 1) == Vector2i(1, 0), "a \\ mirror turns a southbound beam east")
	var tr := Beam.settle(c, st, Vector2i(1, 1))
	ok(bool(st.doors.get(Vector2i(3, 4), false)), "the lit receiver opens its door")
	Beam.settle(c, st, Vector2i(2, 3))
	ok(not bool(st.doors.get(Vector2i(3, 4), true)), "standing in the beam cuts it and the door shuts")
	ok(tr != null, "trace returns")
	ok(not Beam.walkable(c, st, Vector2i(5, 3), false), "you can't walk through a mirror")

func test_beam_chambers():
	ok(Chambers.count() >= 4, "there are chambers to play")
	var tiers := {}
	for i in Chambers.count():
		var ch: Dictionary = Chambers.get_chamber(i)
		tiers[int(ch.tier)] = true
		ok(not Beam.open_at_start(ch), "%s starts with its doors shut" % ch.name)
		var why := Beam.play(ch, ch.solution)
		ok(why == "", "%s: stored solution solves it (%s)" % [ch.name, why])
		ok((ch.solution as Array).size() == int(ch.par), "%s: par is the solution length" % ch.name)
	ok(tiers.has(1) and tiers.has(2), "chambers cover tiers 1 and 2")
	for tier in range(1, 6):
		var idx := Chambers.pick(tier, 12345)
		ok(idx >= 0 and idx < Chambers.count(), "tier %d picks a chamber" % tier)

func test_beam_contract():
	var m: Dictionary = g.ground.make_offer(false, "beam")
	ok(str(m.type) == "beam" and m.has("chamber"), "a beam contract carries its chamber")
	ok(not bool(m.illegal), "field engineering is legal work")
	ok(not m.has("mtwist") and not m.has("bonus"), "no combat twist or bonus on a safe job")
	var legal: Array = g.ground.offers("legal")
	ok(legal.size() == 3, "the board still shows three contracts")
