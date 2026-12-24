extends RefCounted
## The air of a room (art/air.gd) and what things do to it (art/room_life.gd):
## every row names a model there is, rooms rest and wake, the HUD fades and
## comes back, and nothing of it touches the game.

const Air := preload("res://src/art/air.gd")
const Life := preload("res://src/art/room_life.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_air_rows, test_air_room]

func test_air_rows():
	var lost: Array = []
	var bad: Array = []
	for k in Life.table():
		if not FileAccess.file_exists("res://assets/voxel/%s.json" % k):
			lost.append(k)
		for e in Life.table()[k]:
			if e.size() < 5 or int(e[0]) < 0 or int(e[0]) > Life.THROB or not e[1] is Vector3 or not e[2] is Vector2 or not e[3] is Color or float(e[4]) > 2.0:
				bad.append(k)
	ok(lost.is_empty(), "every model that lights the air is there %s" % str(lost))
	ok(bad.is_empty(), "and every row reads %s" % str(bad))
	for k in ["vx_ft_tank", "vx_at_hearth", "vx_int_food_coffee", "vx_sc_opt_galley", "vx_keep_" + str(load("res://src/stations/keepsakes.gd").ITEMS.keys()[0])]:
		ok(Life.table().has(k), "%s does something" % k)

## A bare room with what the air asks of one.
class Room extends Node2D:
	var world := Node2D.new()
	var vox
	var player := {"p": Vector2(50, 50)}
	var hud := Control.new()
	var modal = null
	func _init():
		vox = load("res://src/art/voxel.gd").new(null)
		vox.view_tan = 0.9
		world.add_child(vox)
		add_child(world)
		add_child(hud)
	func air_mood() -> Dictionary:
		return {"rest": 0.4, "hush": true}
	func air_rooms() -> Array:
		return [[Rect2(0, 0, 100, 100), "a"], [Rect2(300, 0, 100, 100), "b"]]

func test_air_room():
	t.fresh()
	var r := Room.new()
	t.g.add_child(r)
	var a = Air.new()
	a.open(g, r)
	ok(a.get_index() == r.world.get_index() + 1 and a.get_index() < r.hud.get_index(), "it lies over the room and under its HUD")
	ok(Air.over(r) == a and Air.over(g) == null, "a scene's air is found by the scene")
	r.vox.put("vx_at_lamp", Vector2(20, 20), 0.0, 1.0)
	ok(a.seen.size() == 1 and a.seen[0][0] == "vx_at_lamp", "a lamp drawn in the room is noticed")
	var guided: Dictionary = g.S.get("guided", {}).duplicate()
	if g.guided.active():
		g.guided.skip()
	a._process(0.05)
	ok(a.rooms[0][2] == 1.0 and a.rooms[1][2] == 0.0, "the room you stand in is lit, the next one rests")
	a.t = 1.0
	r.player.p = Vector2(350, 50)
	for i in range(30):
		a._process(0.05)
	ok(a.rooms[1][2] == 1.0 and a.rooms[0][2] < 1.0, "a room wakes as you walk in and settles behind you")
	for i in range(int((Air.HUSH_T + 5.0) / 0.25)):
		a._process(0.25)
	ok(r.hud.modulate.a < 0.05, "stand still long enough and the HUD fades")
	var key := InputEventKey.new()
	key.keycode = KEY_W
	a._input(key)
	for i in range(8):
		a._process(0.05)
	ok(r.hud.modulate.a > 0.95, "and is back when you move")
	Air.pulse(r, Vector2.ZERO, Color.WHITE)
	ok(a.pulses.size() == 1, "something that happens sends a wave of light")
	g.settings["air"] = "off"
	a._process(0.05)
	ok(not a.visible, "Atmosphere off hides it all")
	g.settings["air"] = "full"
	if not guided.is_empty():
		g.S["guided"] = guided
	r.free()
