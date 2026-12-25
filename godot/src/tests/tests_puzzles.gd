extends RefCounted
## Field engineering puzzles: every Beam Relay chamber is solvable by its
## stored solution in exactly par moves, starts with its doors shut, and a
## contract builds a playable site.
## Run with tools/test.sh puzzles.

const Beam := preload("res://src/puzzles/beam.gd")
const Chambers := preload("res://src/puzzles/beam_chambers.gd")
const SiteBeam := preload("res://src/stations/site_beam.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_beam_rules, test_beam_colours, test_beam_chambers, test_beam_walk, test_beam_doorway, test_beam_contract]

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

## Colours and splitter cubes: a filter tints white light, a two-tone
## receiver wants red and blue at once, a splitter cube lights both ways,
## and a field won't let you lift a cube out of it.
func test_beam_colours():
	var ch := {"map": [
		"#########",
		"#S..p...#",
		"#..R....#",
		"#A.....C#",
		"#..Bf...#",
		"#..../..#",
		"####D####",
		"###.U.###",
		"#########"],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "R": {"k": "filt", "col": "r"}, "B": {"k": "filt", "col": "b"},
			"C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["C"]}}}
	var c := Beam.parse(ch)
	var st := Beam.new_state(c)
	var off := Vector2i(1, 1)
	ok(int(st.cubes[Vector2i(4, 1)]) == 2, "a splitter cube reads from the map")
	ok(Beam.pick(st, Vector2i(4, 1)) and Beam.turn(st, null) and int(st.held) == 3, "a splitter cube turns and stays a splitter")
	ok(Beam.place(c, st, Vector2i(3, 3)), "it sets down in the beam")
	var tr := Beam.trace(c, st, off)
	ok((tr.lit.get("C", {}) as Dictionary).has("w"), "a splitter cube lets the beam straight on")
	ok(tr.segs.any(func(sg): return str(sg[2]) == "b" and sg[0] == Vector2i(3, 4)), "and turns a share, which a blue filter tints blue")
	ok(not Beam.can_pick(c, Vector2i(4, 4)) and Beam.can_pick(c, Vector2i(4, 3)), "no lifting a cube while you stand in a field")
	var ch2 := {"map": ["#######", "#S....#", "#A.R.B#", "#######"],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "r"}, "B": {"k": "emit", "dir": "w", "col": "b"}, "R": {"k": "recv", "need": "rb"}}}
	var c2 := Beam.parse(ch2)
	var st2 := Beam.new_state(c2)
	ok((Beam.settle(c2, st2, off).live as Dictionary).has("R"), "red and blue together light a two-tone receiver")
	ok(not (Beam.settle(c2, st2, Vector2i(4, 2)).live as Dictionary).has("R"), "one colour alone does not")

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
	for tier in range(1, 6):
		ok(tiers.has(tier), "there is a tier %d chamber" % tier)
		var idx := Chambers.pick(tier, 12345)
		ok(idx >= 0 and idx < Chambers.count(), "tier %d picks a chamber" % tier)
		ok(int(Chambers.get_chamber(idx).tier) == tier, "a tier %d job gets a tier %d chamber" % [tier, tier])

## Board a chamber the way a contract does.
func _board(i: int):
	t.fresh()
	var m: Dictionary = g.ground.make_offer(false, "beam")
	m.chamber = i
	m.wi = int(g.S.current)
	g.ground.st().active = m
	g.ground.board()
	return g.scenes.mode_node

## Walk to a point against the room's real walls. False if something stops you.
func _walk_to(room, to: Vector2) -> bool:
	for _i in range(200):
		var d: Vector2 = to - room.player.p
		if d.length() < 0.5:
			return true
		var was: Vector2 = room.player.p
		room.player.p = room.move(was, d.limit_length(2.0), 7.0)
		SiteBeam.step(room, 0.016)
		if room.player.p.is_equal_approx(was):
			return false
	return false

## The way to a cell, door by door, as Beam.walk_reach() finds it.
func _way(b: Dictionary, from: Vector2i, to: Vector2i) -> Array:
	var prev := {from: from}
	var todo: Array = [from]
	var keep: Dictionary = b.st.doors.duplicate()
	while not todo.is_empty() and not prev.has(to):
		var q: Vector2i = todo.pop_front()
		Beam.settle_fresh(b.c, b.st, q)
		for d in Beam.STEPS:
			if not prev.has(q + d) and Beam.walkable(b.c, b.st, q + d, int(b.st.held) >= 0):
				prev[q + d] = q
				todo.append(q + d)
	b.st.doors = keep
	if not prev.has(to):
		return []
	var out: Array = [to]
	while out[0] != from:
		out.push_front(prev[out[0]])
	return out

## Every chamber can be worked on foot, as you'd do it: walk there past the
## real walls, face the piece, and press what the prompt offers.
func test_beam_walk():
	for i in Chambers.count():
		var room = _board(i)
		if room == null:
			ok(false, "chamber %d boards" % i)
			continue
		var b: Dictionary = room.beam_st
		var why := ""
		for s in b.ch.solution:
			var kind := str(s[0])
			var q := Vector2i(int(s[1][0]), int(s[1][1]))
			var sv: Array = s[3] if kind == "place" else (s[1] if kind == "stand" else s[2])
			why = _go(room, Vector2i(int(sv[0]), int(sv[1])))
			if why != "":
				break
			if kind == "stand":
				continue
			room.player.face = Vector2(q - SiteBeam.cell_of(room.player.p)).angle()
			if kind == "place" and int(b.st.held) != int(s[2]):
				SiteBeam.turn(room)
			room.update_near()
			if kind == "turn" and b.st.cubes.has(q):
				SiteBeam.turn(room)          # a standing cube turns with the other button
				SiteBeam.step(room, 0.016)
				continue
			var want := "beam_" + kind
			var nr: Dictionary = room.near if room.near is Dictionary else {}
			if str(nr.get("kind", "")) != want or nr.get("q") != q:
				why = "%s %s: USE offers %s" % [kind, str(q), str(nr)]
				break
			room.interact()
			SiteBeam.step(room, 0.016)
		if why == "":
			why = "the console is out of reach"
			for d in Beam.STEPS:
				if not _way(b, SiteBeam.cell_of(room.player.p), b.c.console + d).is_empty():
					why = _go(room, b.c.console + d)
					room.update_near()
					room.interact()
					break
		ok(why == "" and bool(b.done), "%s: can be walked and worked to the end (%s)" % [b.ch.name, why])

func _go(room, to: Vector2i) -> String:
	var from: Vector2i = SiteBeam.cell_of(room.player.p)
	var way := _way(room.beam_st, from, to)
	if way.is_empty():
		return "no way from %s to %s" % [str(from), str(to)]
	for q in way:
		if not _walk_to(room, SiteBeam.at(q)):
			return "stopped at %s on the way to %s" % [str(room.player.p / 24.0), str(q)]
	return ""

## A door that shuts as you leave it, and a field you lift a cube beside,
## never hold you fast.
func test_beam_doorway():
	var room = _board(0)
	var b: Dictionary = room.beam_st
	var door := Vector2i(4, 4)
	b.st.cubes.erase(Vector2i(3, 4))
	for way in [Vector2(-1, 0), Vector2(1, 0)]:
		b.st.doors[door] = true
		room.player.p = SiteBeam.at(door)
		var free := true
		for _i in range(40):
			var was: Vector2 = room.player.p
			room.player.p = room.move(was, way * 1.5, 7.0)
			SiteBeam.step(room, 0.016)      # nothing lights its receiver: it shuts behind you
			free = free and not room.player.p.is_equal_approx(was)
		ok(free and not bool(b.st.doors[door]), "a door shutting behind you lets you walk on (%s)" % str(way))
		for _i in range(40):
			room.player.p = room.move(room.player.p, -way * 1.5, 7.0)
		ok(SiteBeam.cell_of(room.player.p) != door, "and a shut door still stops you")
	ok("Door 1 of 2 is locked" in SiteBeam.objective_text(room), "the objective names the locked door")
	room.player.p = SiteBeam.at(door + Vector2i(-1, 0))
	room.player.face = 0.0
	room.update_near()
	ok("Locked" in str(room.prompt), "and so does the door when you face it")
	var was_touch: bool = g.touch
	g.touch = true
	var pads: Array = g.ui.touch_ctrl.foot.buttons().map(func(x): return x.label)
	ok(pads.has("TURN") and not pads.has("FIRE"), "touch: a chamber has a TURN button and no trigger")
	ok(g.controls.prompt("reload") == "[TURN]" and g.controls.prompt("interact") == "[USE]", "touch: prompts name the buttons on the glass")
	g.touch = was_touch

func test_beam_contract():
	var m: Dictionary = g.ground.make_offer(false, "beam")
	ok(str(m.type) == "beam" and m.has("chamber"), "a beam contract carries its chamber")
	ok(not bool(m.illegal), "field engineering is legal work")
	ok(not m.has("mtwist") and not m.has("bonus"), "no combat twist or bonus on a safe job")
	var legal: Array = g.ground.offers("legal")
	ok(legal.size() >= 3, "the board still shows its three contracts")
