extends SceneTree
## Looks review sheet (art/voxel/pipeline/heads.py, looks.py): one look a cell, drawn
## by personal.gd through the game's voxel shader at a near front-on angle.
##   godot --path godot -s res://tools/looks_sheet.gd -- out.png WHAT [face degrees]
## WHAT: hair, beard, head, eyes, brow, mark, extra, hats, clothes, legs,
## sets. Clothes and sets are drawn whole, the rest as a close-up.

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Suits = preload("res://src/onfoot/suits.gd")

var out := "/tmp/looks.png"
var what := "hair"
var turn := 70.0
var layer
var cells: Array = []
var per
var cw := 24.0
var ch := 24.0
var cols := 6

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	what = a[1] if a.size() > 1 else what
	turn = float(a[2]) if a.size() > 2 else turn
	per = Personal.new(null)
	var base := {"head": "round", "hair": "crop", "torso": "", "helmet": "", "legs": "", "pack": ""}
	var add := func(over: Dictionary):
		var d := base.duplicate()
		d.merge(over, true)
		cells.append(d)
	var body := false
	match what:
		"hair":
			for k in Personal.HAIR: add.call({"hair": k})
		"hats":
			for k in Personal.HELMETS: add.call({"helmet": k, "hair": "long"})
		"clothes":
			body = true
			for k in Personal.TORSO: add.call({"torso": k, "legs": Personal.TROUSERS.keys()[cells.size() % 4]})
		"legs":
			body = true
			for k in Personal.TROUSERS: add.call({"legs": k, "torso": "hoodie"})
		"sets":
			body = true
			for k in Suits.SET_ORDER: add.call({"torso": k, "legs": k, "helmet": k})
		_:
			for k in Personal.FACE[what]: add.call({what: k})
	if body:
		ch = 48.0
		cw = 32.0
		cols = maxi(7, ceili(sqrt(cells.size() * 2.7)))
	else:
		cw = 16.0
		ch = 15.0
		cols = clampi(ceili(sqrt(cells.size() * 1.65)), 3, 9)
	root.size = Vector2i(1600, 900)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.15, 0.19)
	bg.size = Vector2(4000, 4000)
	root.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = 2.4
	layer.draw_fn = _draw_all
	root.add_child(layer)
	for t in [[57, "#e8e8e8"], [58, "#e0b48e"], [59, "#6a4220"], [60, "#c8303a"], [61, "#c8303a"]]:
		layer.set_tint(t[0], Color(t[1]), Personal.skin_shade(Color(t[1])) if t[0] == 58 else Color(0, 0, 0, 0))
	var rows := ceili(float(cells.size()) / cols)
	var vs := root.get_visible_rect().size
	var z := minf(vs.x / (cols * cw), vs.y / (rows * ch))
	var sq := cos(atan(2.4))
	layer.scale = Vector2(z, z * sq)
	layer.set_meta("sq", sq)
	layer.set_meta("body", body)
	_run.call_deferred()

func _draw_all(v):
	var sq: float = v.get_meta("sq")
	v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
	for i in range(cells.size()):
		var p := Vector2((i % cols + 0.5) * cw, ((i / cols + 1) * ch - (4.0 if v.get_meta("body") else -15.0)) / sq)
		var arg: Dictionary = cells[i]
		var f := deg_to_rad(turn)
		if v.get_meta("body"):
			per.draw(v, p, f, 0.0, float(i), "idle", arg)
		else:
			Personal.draw_head(v, p, f, 0.0, float(i), arg)

func _run():
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
