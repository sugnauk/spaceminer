extends SceneTree
## Dev tool: darts and arm wrestling staged in a station's bar, for looking at
## the design (models bar_games.py).
##   xvfb-run -a godot --path godot -s res://tools/bar_games_shot.gd -- OUTDIR PLACE shot [shot ...]
## shot: darts (from the room), aim (your throw), wrestle, push (your hand nearly down on theirs),
## hold (theirs on yours). TOUCH=1 for a phone.

const Folk := preload("res://src/onfoot/folk.gd")
const Look := preload("res://src/broadside/look.gd")
const Items := preload("res://src/stations/shop_items.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const U := 0.75
const LEAN := 0.34
const MID := 38.0
const FACE := -3.0
const NOTINT := Color(0, 0, 0, 1)
const NUMS := [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]

var g
var room
var frame := 0
var out := ""
var place := ""
var shots: Array = []
var i := -1
var since := 0
var board := Vector2.ZERO
var table := Vector2.ZERO
var hud: Control
var foe := Folk.make("dockhand", 34)
var foe2 := Folk.make("flannel", 21)
var on: Array = [Folk.make("jacket", 5), Folk.make("engineer", 9), Folk.make("coat", 77), Folk.make("bomber", 14)]
var grip := 2

class Set extends "res://src/arcade/spots.gd":
	var stage
	func draw(v, view, lift, t):
		super(v, view, lift, t)
		stage.draw_set(v, lift)

class Hands extends "res://src/onfoot/everyday.gd":
	var stage
	func pose(_legs: String) -> String:
		return "act:%s:idle" % ("swing0" if stage.shot() in ["darts", "aim"] else stage.arms(stage.grip))

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	place = a[1]
	shots = Array(a.slice(2))
	root.size = Vector2i(1688, 780) if OS.has_environment("TOUCH") else Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func clear_at(p: Vector2, r: Rect2) -> bool:
	if shops.any(func(q): return q.intersects(Rect2(p + r.position, r.size))) or room.spots[0].any(func(q): return Rect2(p + r.position, r.size).has_point(q.p)):
		return false
	var z: float = room.floor_z(p)
	var y := r.position.y
	while y <= r.end.y:
		var x := r.position.x
		while x <= r.end.x:
			var q := p + Vector2(x, y)
			if room.blocked(q, 7.0) or absf(room.floor_z(q) - z) > 0.5 or not ground.has(Vector2i(floori(q.x / room.T), floori((q.y - room.oy(0)) / room.T))):
				return false
			x += 14.0
		y += 14.0
	return true

var ground := {}
var shops: Array = []
func find(c: Vector2, r: Rect2, wall: bool, off := Vector2.INF) -> Vector2:
	var best := Vector2.INF
	var least := INF
	for y in range(-60, 61):
		for x in range(-60, 61):
			var p := c + Vector2(x, y) * 12.0
			if off != Vector2.INF and p.distance_to(off) < 120.0:
				continue
			var d := p.distance_to(c) - (160.0 if wall and room.blocked(p + Vector2(0, r.position.y - 16.0), 5.0) else 0.0)
			if d < least and clear_at(p, r):
				least = d
				best = p
	return best

func setup():
	var from: Vector2 = room.lift_front(room.hangar_lift())
	ground = room.FLOORS[0].grid.reach(floori(from.x / room.T), floori((from.y - room.oy(0)) / room.T))
	var bar := 0
	for z in range(Items.ZONES.size()):
		if str(Items.ZONES[z].id) == "bar":
			bar = z
	var c: Vector2 = room.shop_front(bar)
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.zone_floor(z) == 0:
			shops.append(room.shop_rect(z).grow(20.0))
	board = find(c, Rect2(-44, -10, 88, 92), true)
	table = find(c, Rect2(-58, -34, 116, 80), false, board)
	print("bar %s board %s table %s" % [c / 24.0, board / 24.0, table / 24.0])
	var s := Set.new(g, place)
	if room.games != null:
		s.list = room.games.list
	s.stage = self
	room.games = s
	var h := Hands.new(g, room)
	h.stage = self
	room.everyday = h
	var lk: Dictionary = g.personal.look()
	lk.torso = "marine"
	lk.legs = "marine"
	lk.helmet = ""
	lk.pack = ""
	g.personal.st().guns = []
	g.personal.apply_tints(room.vox)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_to_group("full_panel")
	hud.draw.connect(draw_hud)
	var l := CanvasLayer.new()
	l.layer = 95
	root.add_child(l)
	l.add_child(hud)
	room.panel.visible = false
	g.ui.visible = false
	g.foot_map.visible = false

func shot() -> String:
	return str(shots[clampi(i, 0, shots.size() - 1)])

func arms(k: int) -> String:
	return "wrest%d" % k

func person(v, who, p: Vector2, face: float, pose := "", at := Vector2.INF):
	var z: float = room.floor_z(p)
	Folk.draw(v, who, p, face, z, p.y, 0.0, false, pose, "", 0.0 if at == Vector2.INF else Folk.toward(p, face, at))

## A point of the board: u right, w up from the bull, in voxels along its face.
func on_board(u: float, w: float) -> Array:
	var s := sqrt(1 + LEAN * LEAN)
	var z := w / s
	return [board + Vector2(u, -(FACE + z * LEAN)) * U, (MID + z) * U]

func draw_set(v, lift: Callable):
	var z: float = lift.call(board)
	v.put("vx_bg_oche", board + Vector2(0, 30), 0.0, 1.0, NOTINT, z, -8000.0)
	v.put("vx_bg_darts", board, 0.0, 1.0, NOTINT, z, board.y)
	v.add_light(board + Vector2(0, 14), z + 40.0, 80.0, Color(1.0, 0.88, 0.68), 0.4)
	for q in [[0.4, 9.5, 0], [-3.6, 12.2, 0]]:
		var b := on_board(q[0], q[1])
		v.put("vx_bg_dart_%d" % q[2], b[0] + Vector2(0, 2.5), -PI * 0.5, 1.0, NOTINT, z + float(b[1]) - 3.0, board.y + 0.5)
	if shot() in ["darts", "aim"]:
		v.put("vx_bg_dart_0", room.player.p + Vector2(8.5, 0.5) * U, -PI * 0.5, 1.0, NOTINT, z + 35.5 * U, room.player.p.y + 0.6)
	person(v, foe, board + Vector2(42, 34), PI * 0.9, "fold", board)
	person(v, on[0], board + Vector2(-46, 30), -0.3, "drink0", board)
	z = lift.call(table)
	v.put("vx_bg_wrestle", table, 0.0, 1.0, NOTINT, z, table.y - 0.6)
	v.add_light(table + Vector2(0, 8), z + 56.0, 100.0, Color(1.0, 0.86, 0.64), 0.45)
	if grip in [0, 4]:
		v.put("vx_bg_pin", table + Vector2(0, -12.0 if grip == 4 else 12.0) * U, 0.0, 1.0, NOTINT, z + 23.0 * U, table.y + 0.1)
	person(v, foe2, table + Vector2(16.0 * U, 0), PI, arms(4 - grip))
	if not shot() in ["wrestle", "push", "hold"]:
		person(v, on[3], table - Vector2(16.0 * U, 0), 0.0, "", table)
	var hot := shot() in ["push", "hold"]
	person(v, on[1], table + Vector2(-26, -27), 0.7, "cheer" if hot else "fold", table)
	person(v, on[2], table + Vector2(24, -29), PI - 0.8, "drink0", table)

func go():
	var s := shot()
	grip = {"push": 3, "hold": 1}.get(s, 2)
	var pl: Dictionary = room.player
	pl.moving = false
	var vt: float = room.vox.view_tan
	if s in ["darts", "aim"]:
		pl.p = board + Vector2(0, 48)
		pl.face = -PI * 0.5
	else:
		pl.p = table - Vector2(16.0 * U, 0)
		pl.face = 0.0
	var low: float = room.floor_z(pl.p)
	match s:
		"darts":
			look_at_(board + Vector2(0, 14), low, 165.0)
		"aim":
			look_at_(board + Vector2(0, -11), low, 92.0)
		"wrestle":
			look_at_(table - Vector2(0, 8), low, 165.0)
		_:
			look_at_(table - Vector2(0, 13), low, 64.0)

func look_at_(p: Vector2, low: float, wide: float):
	var seen := Vector2(root.size)
	room.gaze = p - Vector2(0, low * room.vox.view_tan)
	room.cam = room.gaze
	FootZoom.level = seen.y / wide / room.ZOOM / 0.743
	FootZoom.shown = FootZoom.level

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame < 3 or i >= 0
	if frame == 40:
		g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.S.credits = 48250.0
		g.rebuild_all()
		if OS.has_environment("TOUCH"):
			g.set_touch(true)
		g.S.current = g.db.capital_planet(g.db.system_by_key(place))
		var o := {"wi": g.S.current, "label": "X", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(g.S.current))}
		g.exchange._swap(g.exchange.hall_scene(o), o)
	if frame < 200 or g.loading != null and is_instance_valid(g.loading) or g.exchange.busy() or g.exchange.node == null:
		return false
	if room == null:
		room = g.exchange.node
		setup()
	if i >= 0:
		since += 1
		pose()
		if since < 10:
			return false
		root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [out, place, shot(), "_touch" if OS.has_environment("TOUCH") else ""])
	i += 1
	since = 0
	if i >= shots.size():
		OS.kill(OS.get_process_id())
		return true
	go()
	return false

func pose():
	hud.queue_redraw()

func scr(p: Vector2, z: float) -> Vector2:
	return room.world.get_global_transform_with_canvas() * (p - Vector2(0, (room.floor_z(p) + z) * room.vox.view_tan))

func say(p: Vector2, text: String, px: float, col := Color.WHITE, line := 5):
	var w: float = Look.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	var q := p + Vector2(-w * 0.5, px * 0.34)
	hud.draw_string_outline(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), line, Color(0.03, 0.02, 0.04, 0.9))
	hud.draw_string(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), col)

func hint(text: String):
	var s := hud.size
	var w: float = Look.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 50.0
	Look.pane(hud, Rect2(s.x * 0.5 - w * 0.5, s.y - 62.0, w, 44.0))
	say(Vector2(s.x * 0.5, s.y - 40.0), text, 24, Color("#f7efe0"), 0)

func draw_hud():
	var s := hud.size
	var gold := Color("#f0c274")
	if shot() == "aim":
		for k in range(20):
			var a := k * TAU / 20.0
			var b := on_board(sin(a) * 18.2, cos(a) * 18.2)
			say(scr(b[0], b[1]), str(NUMS[k]), 27, Color("#f4ecd8"), 6)
		var c := on_board(-1.2, 9.9)
		var p := scr(c[0], c[1])
		hud.draw_arc(p, 34, 0, TAU, 48, Color(0, 0, 0, 0.55), 7.0, true)
		hud.draw_arc(p, 34, 0, TAU, 48, Color("#ffe08a"), 3.5, true)
		hud.draw_arc(p, 62, 0, TAU, 48, Color(1, 1, 1, 0.28), 2.0, true)
		hud.draw_circle(p, 3.5, Color("#ffe08a"))
		for q in [[60.0, "You", "121", true], [s.x - 270.0, "Rook", "84", false]]:
			Look.pane(hud, Rect2(q[0], 30, 210, 118))
			if q[3]:
				hud.draw_rect(Rect2(q[0], 30, 210, 4), Look.col("go"))
			say(Vector2(q[0] + 105, 58), q[1], 26, Color.WHITE if q[3] else Look.col("dim"), 0)
			say(Vector2(q[0] + 105, 108), q[2], 62, gold if q[3] else Color("#cfc7ba"), 0)
		for k in range(3):
			hud.draw_rect(Rect2(100 + k * 48, 164, 34, 8), Color("#6fe3f2") if k == 2 else Color(1, 1, 1, 0.25))
		say(Vector2(166, 196), "60, then 5", 26, Color("#f7efe0"))
		hint("Drag to aim, lift to throw" if g.touch else "Move the ring, hold to steady it, let go to throw")
	elif shot() in ["push", "hold"]:
		var up := shot() == "push"
		var w := 520.0
		var x := s.x * 0.5 - w * 0.5
		var y := s.y - 128.0
		Look.pane(hud, Rect2(x - 90, y - 24, w + 180, 48))
		say(Vector2(x - 48, y), "You", 24, Color.WHITE, 0)
		say(Vector2(x + w + 46, y), "Bram", 24, Look.col("dim"), 0)
		var n := 26
		for k in range(n):
			var mine := k < (19 if up else 8)
			hud.draw_rect(Rect2(x + k * w / n, y - 9, w / n - 3, 18), Color("#6fe3f2") if mine else Color("#c4453a"))
		var br := 0.72 if up else 0.3
		Look.pane(hud, Rect2(x - 90, y - 62, 320, 32))
		say(Vector2(x - 42, y - 46), "Breath", 20, Color.WHITE, 0)
		hud.draw_rect(Rect2(x, y - 52, 216, 12), Color(0, 0, 0, 0.5))
		hud.draw_rect(Rect2(x, y - 52, 216 * br, 12), Color("#5fe08a") if up else Color("#f2a04f"))
		Look.pane(hud, Rect2(s.x * 0.5 - 250, 24, 500, 48))
		say(Vector2(s.x * 0.5, 48), "Bram is out of breath. Push!" if up else "Bram heaves. Let go and hold on", 30, gold if up else Color("#ff9a7a"), 0)
		hint("Hold to push, let go to catch your breath")
