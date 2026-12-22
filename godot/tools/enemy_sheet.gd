extends SceneTree
## Enemy review sheet: every look of every on-foot crew (foe_look.gd) as the
## game draws it, a row per crew: each look standing, then fighting (or, with
## "back", from behind). The machines are in the last row.
##   godot --path godot -s res://tools/enemy_sheet.gd -- out.png [crew,crew|all|machines] [zoom] [back]

const Voxel = preload("res://src/art/voxel.gd")
const FoeLook = preload("res://src/onfoot/foe_look.gd")

const SPAN := 30.0
const ROW := 46.0
var rows: Array = []
var out := "/tmp/enemy_sheet.png"
var zoom := 6.0
var back := false
var layer
var wnode: Node2D

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	rows = FoeLook.LOOKS.keys() + ["machines"] if args.size() < 2 or args[1] == "all" else Array(args[1].split(","))
	if args.size() >= 3:
		zoom = float(args[2])
	back = args.size() >= 4 and args[3] == "back"
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.13)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	wnode = Node2D.new()
	root.add_child(wnode)
	wnode.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(42.0))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	wnode.add_child(layer)
	_run.call_deferred()

func _draw_sheet(v):
	var none := Color(0, 0, 0, 1)
	for i in range(rows.size()):
		var cy := i * ROW
		if rows[i] == "machines":
			v.put("vx_foot_drone", Vector2(0, cy), 1.2, 1.0, none, 14.0, cy)
			v.put("vx_foot_drone", Vector2(SPAN, cy), 0.2, 1.0, none, 14.0, cy)
			for k in range(3):
				v.put("vx_foot_shield_" + ["bandit", "rust", "guard"][k], Vector2(SPAN * (1.8 + k * 0.8), cy), 1.3, 1.0, none, 0.0, cy)
			for k in range(3):
				var q := Vector2(SPAN * (4.6 + k * 1.1), cy)
				v.put("vx_ds_turret_base", q, 0.0, 1.0, none, 0.0, cy)
				v.put("vx_ds_turret_off" if k == 2 else "vx_ds_turret_head", q, [1.2, 0.2, 1.2][k], 1.0, none, 8.5 if k == 2 else 10.0, cy + 0.12)
			for k in range(2):
				var q := Vector2(SPAN * (8.0 + k * 1.6), cy)
				v.put("vx_bk_gun", q, [1.2, 0.2][k], 1.0, none, 11.0, cy + 0.1)
		else:
			var j := 0
			for look in FoeLook.LOOKS[rows[i]]:
				for st in range(2):
					var e := {"p": Vector2(SPAN * j, cy), "face": PI * 0.5 - 0.35 if st == 0 else 0.5, "walk": 2.3 if st == 1 else 0.0, "moving": st == 1,
						"state": "fight" if st == 1 else "patrol", "role": look if look in ["heavy", "sniper"] else "", "boss": look == "boss", "n": 1 if look == "b" else 0}
					if back:
						e.face = -PI * 0.5 + 0.5 if st == 0 else PI + 0.4
					FoeLook.draw(v, e, rows[i], 1.0, none, 0.0, cy + 0.1)
					j += 1
		v.add_light(Vector2(SPAN * 5.0, cy + SPAN * 0.6), 45.0, SPAN * 9.0, Color(1.0, 0.92, 0.85), 0.8)

func _run():
	var vs := Vector2(root.get_visible_rect().size)
	var c := Vector2(SPAN * (4.0 if rows == ["husk"] else 4.8), (rows.size() - 1) * ROW * 0.5 - 16.0)
	wnode.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	wnode.position = vs * 0.5 - c * wnode.scale
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
