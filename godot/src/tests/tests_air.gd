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
	return [test_air_rows, test_air_wilds, test_air_room, test_skies, test_space_weather, test_far_life, test_sky_outside, test_sky_home, test_packed_models, test_window_light]

## The browser's quarter-size models (art/packed_tex.gd) hold every voxel: one
## row, two rows, a corner that carries flags, one that is solid.
func test_packed_models():
	var Packed = load("res://src/art/packed_tex.gd")
	for n in ["vx_ship_scythe", "vx_gb_ray_skin", "vx_city_fountain_f3", "vx_dp_levi_skull", "vx_ad_board", "vx_war_dreadnought_bare", "vx_chr_arms_aegis_low", "vx_cup_post", "vx_int_food_coffee"]:
		var path: String = "res://assets/voxel/%s.png" % n
		var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % n))
		var im: Image = Packed.read_file(path)
		ok(im != null, "%s can be read without the graphics card" % n)
		if im == null:
			continue
		var small: Image = Packed.pack(im, int(s.w), int(s.h), int(s.depth))
		ok(small != null and small.get_width() <= Packed.WIDE * 1.1 and small.get_data_size() < im.get_data_size() * 0.3, "%s packs small" % n)
		var want := Image.create_empty(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8)
		var map := Rect2i(0, 0, int(s.w), int(s.h))
		want.blit_rect_mask(im, im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)      # nothing in what is empty
		want.blit_rect(im, map, Vector2i.ZERO)
		ok(Packed.unpack(small, int(s.w), int(s.h), int(s.depth)).get_data() == want.get_data(), "%s comes back voxel for voxel" % n)

## Light in at a ship's side window stops at her walls (art/air.gd walled).
func test_window_light():
	var all := func(_p): return true
	var wall := [Rect2(40, -10, 8, 20)]
	ok(is_equal_approx(Air.reach(Vector2.ZERO, Vector2(100, 0), wall, all), 0.4), "it stops at a wall in its way")
	ok(Air.reach(Vector2(0, 30), Vector2(100, 0), wall, all) == 1.0 and Air.reach(Vector2.ZERO, Vector2(-100, 0), wall, all) == 1.0, "and not at one beside or behind it")
	ok(Air.reach(Vector2.ZERO, Vector2(100, 0), [], func(p): return p.x < 50.0) <= 0.5, "nor past her side")
	var L = load("res://src/stations/ship_layout.gd")
	var room = L.new("cruiser", Vector2.ZERO)
	room.rows = [[0, 4, "hab"], [0, 4, "hab"], [0, 4, "crew"], [0, 4, "crew"]]
	room.deck = 4
	room.drawn = {}
	var walls: Array = room.light_walls(8.0)
	var p: Vector2 = room.tile(2.5, 1.5)
	ok(Air.reach(p, Vector2(0, 2.0 * L.T), walls, all) < 0.25, "a bulkhead keeps it in its own room")

func test_air_rows():
	var lost: Array = []
	var bad: Array = []
	for k in Life.table():
		if not ["", "_0", "_v0", "_0_v2"].any(func(tail): return FileAccess.file_exists("res://assets/voxel/%s%s.json" % [k, tail])):
			lost.append(k)
		for e in Life.table()[k]:
			if e.size() < 5 or int(e[0]) < 0 or int(e[0]) > Life.HALO or not e[1] is Vector3 or not e[2] is Vector2 or not e[3] is Color or float(e[4]) > 2.0:
				bad.append(k)
	ok(lost.is_empty(), "every model that lights the air is there %s" % str(lost))
	ok(bad.is_empty(), "and every row reads %s" % str(bad))
	for k in ["vx_ft_tank", "vx_at_hearth", "vx_int_food_coffee", "vx_sc_opt_galley", "vx_keep_" + str(load("res://src/stations/keepsakes.gd").ITEMS.keys()[0])]:
		ok(Life.table().has(k), "%s does something" % k)
	for k in ["vx_or_lantern", "vx_fs_lantern", "vx_at_lamp", "vx_int_dp_festoon_white"]:
		ok(Life.find(k).any(func(e): return e[0] == Life.HALO) and Life.find(k).any(func(e): return e[0] == Life.POOL), "%s lights the floor and glows" % k)
	ok(Life.find("vx_int_dp_festoon_hive").is_empty(), "the Vharr's strings are no lamps")
	ok(Life.find("vx_cd_tree_v2") == Life.OF["vx_cd_tree"] and not Life.find("vx_ad#tv#12").is_empty() and Life.find("vx_no_such").is_empty(), "variants and screens too, and the rest nothing")

func test_air_wilds():
	var Biomes = load("res://src/planets/biomes.gd")
	var Surface = load("res://src/planets/surface.gd")
	var lost: Array = Biomes.LANDS.keys().filter(func(k): return not Surface.WILD_AIRS.has(k) and not k in Biomes.AIRLESS)
	ok(lost.is_empty(), "every biome under a sky has its clouds and sun %s" % str(lost))

## A bare room with what the air asks of one.
class Room extends Node2D:
	var world := Node2D.new()
	var vox
	var player := {"p": Vector2(50, 50)}
	var hud := Control.new()
	var bg := ColorRect.new()
	var painted := Node2D.new()
	var floats := false
	var modal = null
	var map := {}
	var flashes: Array = []
	var booms: Array = []
	const BOOM_T := 0.75
	func blocked(p: Vector2, _r: float) -> bool:
		return p.x > 900.0
	func _init():
		vox = load("res://src/art/voxel.gd").new(null)
		vox.view_tan = 0.9
		world.add_child(vox)
		add_child(bg)
		add_child(painted)
		add_child(world)
		add_child(hud)
	func air_sky() -> Dictionary:
		return {"dark": 0.3, "hide": [painted], "sun": Vector2(0.9, 0.5)} if floats else {}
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
	ok(a.seen.size() == 1 and a.seen[0][0] == Life.OF["vx_at_lamp"], "a lamp drawn in the room is noticed")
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
	r.map = {"stores": [{"r": Rect2(0, 0, 50, 50)}]}
	r.flashes = [{"p": Vector2.ZERO, "t": 0.05, "t0": 0.1, "size": 6.0, "col": Color.WHITE}]
	r.booms = [{"p": Vector2.ZERO, "t": 0.2, "r": 60.0}]
	a.pts.clear()
	a._shots()
	ok(a.pts.size() == 8, "a shot and an explosion light the floor")
	a.want.wet = 0.8
	a.mood.wet = 0.8
	a._floor_map()
	ok(a.wet_img != null and a.wet_img.get_pixelv(-a.wet_at.position).r > 0.5 and a.wet_img.get_pixelv(Vector2i(40, 0) - a.wet_at.position).r < 0.5, "open floor is wet, what stands on it isn't")
	g.settings["air"] = "off"
	a._process(0.05)
	ok(not a.visible, "Atmosphere off hides it all")
	g.settings["air"] = "full"
	if not guided.is_empty():
		g.S["guided"] = guided
	r.free()

func test_skies():
	var Skies = g.bg.Skies
	var lost: Array = []
	var looks := {}
	for s in g.db.systems:
		if not Skies.SKIES.has(str(s.key)):
			lost.append(s.key)
		var row: Dictionary = Skies.of(str(s.key))
		if row.cols.size() != 3 or not str(row.kind) in ["star", "twin", "pulsar"] or not row.giant.size() in [0, 3] or float(row.sun) < 6.0:
			lost.append(s.key)
		looks[str(row.cols)] = true
	ok(lost.is_empty(), "every system has a sky of its own %s" % str(lost))
	ok(looks.size() == g.db.systems.size(), "and no two share their colours")
	var odd: Array = Skies.SKIES.keys().filter(func(k): return g.db.system_by_key(k) < 0)
	ok(odd.is_empty(), "no sky without its system %s" % str(odd))

func test_space_weather():
	t.fresh()
	var w = load("res://src/galaxy/space_weather.gd").new(g)
	var row: Dictionary = g.bg.Skies.of("kepler").duplicate()
	row.storm = 20.0
	w.enter(row, 3)
	ok(w.off() == INF and w.flare() == 0.0 and w.aurora() == 0.0 and w.dim() == 0.0, "a quiet star to begin with")
	w.start("eclipse")
	var from: float = w.off()
	for i in range(int(w.ECLIPSE_T * 5.0)):
		w.step(0.1)
	ok(from < -150.0 and absf(w.off()) < 2.0, "a moon comes in from one side and is over the star half way through")
	w.start("flare")
	for i in range(30):
		w.step(0.1)
	ok(w.flare() > 0.3 and w.aurora() == 0.0, "a flare goes up at once, the lights at the poles take their time")
	for i in range(270):
		w.step(0.1)
	ok(w.flare() == 0.0 and w.aurora() > 0.3, "and burn once it has died down")
	for i in range(1500):
		w.step(0.1)
	ok(w.off() == INF and w.aurora() == 0.0, "then it is all over")
	var most := 0
	for i in range(600):
		w.step(0.1)
		most = maxi(most, w.bolts.size())
	ok(most >= 1 and most <= 3, "lightning in a stormy sky, never more than three at once")
	var b := {"t": 0.0, "secs": 1.0, "seed": 1.0, "k": 1.0}
	var was: bool = g.settings.get("flash", true)
	g.settings["flash"] = false
	var peak := 0.0
	var turns := 0
	var last := 0.0
	var up := true
	for i in range(40):
		b.t = i / 40.0
		var k: float = w.bolt(b)
		peak = maxf(peak, k)
		if (k >= last) != up:
			up = not up
			turns += 1
		last = k
	g.settings["flash"] = was
	ok(peak < 0.5 and turns <= 1, "with flashing effects off it only swells once")

func test_far_life():
	t.fresh()
	var l = load("res://src/galaxy/far_life.gd").new(g, g.bg)
	var row: Dictionary = g.bg.Skies.of("kepler").duplicate()
	row.traffic = 1.0
	l.enter(row, 0)
	var most := 0
	for i in range(3000):
		l.step(0.1, Vector2(1280, 720))
		most = maxi(most, l.ships.size())
	ok(most > 0 and most <= l.MOST, "ships cross the sky, a few at a time")
	row.traffic = 0.0
	l.enter(row, 0)
	for i in range(300):
		l.step(0.1, Vector2(1280, 720))
	ok(l.ships.is_empty(), "and none where nobody goes")

func test_sky_outside():
	t.fresh()
	var r := Room.new()
	r.bg.color = Color(0.2, 0.1, 0.1)
	t.g.add_child(r)
	var a = Air.new()
	a.open(g, r)
	var layer = g.bg.get_parent()
	var was: bool = layer.visible
	layer.visible = false
	g.settings["air"] = "full"
	a._process(0.05)
	ok(not layer.visible and r.bg.color.a == 1.0, "a room in rock shows no sky")
	r.floats = true
	a._process(0.05)
	ok(layer.visible and r.bg.color.a < 0.5 and not r.painted.visible and g.bg.sun_put == Vector2(0.9, 0.5), "one that floats has the system's own round it, not the painted one")
	g.settings["air"] = "light"
	a._process(0.05)
	ok(not layer.visible and r.bg.color.a == 1.0 and r.painted.visible and g.bg.sun_put == null, "with less atmosphere it has its painted stars back")
	g.settings["air"] = "full"
	a._process(0.05)
	r.free()
	ok(g.bg.sun_put == null, "and the star is where it was once you leave")
	layer.visible = was

## Your home base floats in space: the sky is behind it whatever Atmosphere is set to.
func test_sky_home():
	t.fresh()
	var was_air: String = g.settings["air"]
	g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": ""})
	var room = g.exchange.node
	var a = Air.new()
	a.open(g, room)
	var layer = g.bg.get_parent()
	var was: bool = layer.visible
	layer.visible = false
	g.settings["air"] = "full"
	a._process(0.05)
	ok(layer.visible and room.bg.color.a < 0.5 and not room.sky.visible, "the system's own sky is behind your home base")
	g.settings["air"] = "light"
	a._process(0.05)
	ok(not layer.visible and room.sky.visible and room.sky.get_index() > room.bg.get_index() and room.sky.get_index() < room.world.get_index(), "with less atmosphere a still picture of it is, over the dark and under the rooms")
	ok(not room.shafts.is_empty() and room.shafts.all(func(q): return not room.tiles.has(q)), "the narrow gaps between its rooms stay dark")
	g.settings["air"] = was_air
	a.free()
	g.exchange.step_out()
	layer.visible = was
