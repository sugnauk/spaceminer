extends SceneTree
## Dev tool: what moves in rooms and streets (stations/room_moves.gd), a pair a
## piece: as it stood, and with somebody at it.
##   K=0.5 T=3 xvfb-run -a godot --path godot -s res://tools/room_moves_sheet.gd -- out.png [models...]
## T: how many seconds somebody has been there. COLS, ZOOM: the sheet.

const Voxel := preload("res://src/art/voxel.gd")
const RoomMoves := preload("res://src/stations/room_moves.gd")
const CELL := Vector2(300, 215)

var frame := 0
var layer
var moves
var names: Array = []
var cols := 3
var zoom := 2.0

func _initialize():
	names = Array(OS.get_cmdline_user_args().slice(1))
	RoomMoves.rows_of("")
	if names.is_empty():
		names = RoomMoves.ours.keys()
	if OS.has_environment("COLS"):
		cols = int(OS.get_environment("COLS"))
	if OS.has_environment("ZOOM"):
		zoom = float(OS.get_environment("ZOOM"))
	root.size = size()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.32, 0.38)
	bg.size = root.size
	root.add_child(bg)
	moves = RoomMoves.new()
	moves.most = 400
	layer = Voxel.new(null)
	layer.view_tan = 0.9
	layer.material.set_shader_parameter("amb_col", Color(0.42, 0.4, 0.46))
	layer.draw_fn = draw
	root.add_child(layer)
	layer.scale = Vector2(zoom, zoom * cos(atan(0.9)))

func size() -> Vector2i:
	return Vector2i(CELL * zoom * Vector2(cols, ceilf(float(names.size()) / cols)) * Vector2(1, 0.75))

func spot(i: int) -> Vector2:
	return CELL * Vector2(i % cols + 0.26, i / cols + 0.82)

func fit(i: int) -> float:
	var s = layer.sprite(names[i])
	var f := float(s.get("fine", 1.0)) * Voxel.VOXEL
	return minf(float(OS.get_environment("BIG")) if OS.has_environment("BIG") else 1.4, minf(CELL.x * 0.46 / (float(s.w) * f), CELL.y * 0.72 / (float(s.depth) * f * 0.9 + float(s.h) * f)))

func draw(v):
	v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
	for i in range(names.size()):
		var k := fit(i)
		v.put(names[i], spot(i), 0.0, k)
		moves.put_whole(v, names[i], spot(i) + Vector2(CELL.x * 0.48, 0), 0.0, k, Color(0, 0, 0, 1), 0.0, spot(i).y)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		root.size = size()
	if frame == 4:
		var at: Array = moves.known.values().map(func(q): return q.p + Vector2(0, 14.0 * float(q.sc)))
		var secs := float(OS.get_environment("T")) if OS.has_environment("T") else 2.0
		for n in range(int(secs * 30.0)):
			for q in moves.known.values():
				moves.drawn[q.p] = q
			moves.step_all(1.0 / 30.0, Vector2.ZERO, at, false)
	layer.queue_redraw()
	if frame < 10:
		return false
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	OS.kill(OS.get_process_id())
	return true
