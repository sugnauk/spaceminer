extends SceneTree
## Dev tool: you walking a flight of stairs, frame by frame, as a strip.
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/stair_film.gd -- out.png <place> [down|up] [armour set] [every n frames]
## place: a mothership or war base (ship:concord), sales (the Ship Sales
## Hall), den (Gallows Rock), or a system key (its station, if it has stairs).

const COLS := 8
const SHOTS := 24
const CROP := Vector2i(200, 230)

var game: Node
var frame := 0
var out := "/tmp/stairs.png"
var place := "ship:concord"
var way := "down"
var armour := ""
var every := 2
var shots: Array = []
var goal := Vector2.INF
var wait := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	place = a[1]
	if a.size() > 2:
		way = a[2]
	if a.size() > 3:
		armour = a[3]
	if a.size() > 4:
		every = int(a[4])
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func enter():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	if armour != "":
		for sl in ["torso", "legs", "helmet"]:
			g.personal.look()[sl] = armour
	if ":" in place:
		var m: Dictionary = g.mothers.by_id(place)
		g.S.current = int(m.wi)
		var o: Dictionary = g.mothers.dock_opts(place)
		o["wi"] = int(m.wi)
		g.exchange._swap(g.exchange.MOTHER, o)
	elif place == "sales":
		g.exchange._swap("res://src/stations/sales_hall.tscn", {"wi": int(g.S.current), "label": "SALES"})
	else:
		var wi: int = g.db.capital_planet(g.db.system_by_key("free_port" if place == "den" else place))
		g.S.current = wi
		g.exchange._swap(g.exchange.DEN if place == "den" else g.exchange.SCENE, {"wi": wi, "label": place.to_upper(), "style": "den" if place == "den" else ""})

## The head of a flight you can walk: a point on it, or INF.
func find(room) -> Array:
	if room.get("STAIRS") != null:
		return [0, Vector2((float(room.STAIRS[1][0]) + float(room.STAIRS[1][1]) * 0.5) * room.T, room.DECK_D * room.T)]
	for f in range(room.FLOORS.size()):
		var gr = room.FLOORS[f].get("grid")
		if gr == null:
			for sx in room.FLOORS[f].stairs:
				return [f, room.at(f, float(sx) + 1.0, float(room.DECK_D))]
			continue
		for y in range(gr.h):
			for x in range(gr.w):
				if gr.at(x, y) == gr.STAIR:
					return [f, room.at(f, x + 1.0, float(y))]
	return []

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame > 900:
		print("gave up: never got inside")
		OS.kill(OS.get_process_id())
		return true
	if frame == 20:
		enter()
	if frame < 40 or g.exchange.busy() or g.exchange.node == null:
		return false
	var room = g.exchange.node
	if goal == Vector2.INF:
		var q := find(room)
		if q.is_empty():
			print("no stairs here")
			OS.kill(OS.get_process_id())
			return true
		root.size = Vector2i(1600, 900)
		if place == "sales":
			room.zoom = 3.4            # the hall is seen from further off
			room.zoom_to = 3.4
		if room.get("fl") != null and int(q[0]) != int(room.fl):
			room.enter_floor(int(q[0]))
		goal = q[1]
		room.player.p = goal + (Vector2(0, -10) if way == "down" else Vector2(0, 58))
		room.player.face = PI * 0.5 if way == "down" else -PI * 0.5
		return false
	wait += 1
	if wait < 12:
		return false
	if wait >= 27:
		Input.action_press("move_down" if way == "down" else "move_up", 1.0)
	if wait > 26 and (wait - 27) % every == 0:
		var c: Vector2 = room.to_screen(room.player.p, room.floor_z(room.player.p) + 16.0)
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		shots.append(im.get_region(Rect2i(Vector2i(c) - CROP / 2, CROP)))
	if shots.size() < SHOTS:
		return false
	var sheet := Image.create(CROP.x * COLS, CROP.y * ceili(float(SHOTS) / COLS), false, Image.FORMAT_RGB8)
	for i in range(shots.size()):
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, CROP), Vector2i(i % COLS, i / COLS) * CROP)
	sheet.save_png(out)
	print("saved ", out)
	OS.kill(OS.get_process_id())
	return true
