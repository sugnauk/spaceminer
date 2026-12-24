extends SceneTree
## Dev tool: one armour set, large. Run under xvfb-run:
##   godot --path godot -s res://tools/worm_suit_sheet.gd -- out.png greatworm look,bare,load 16
## Rows: look (helmet on, five sides), bare (helmet off), load (guns, packs).

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
# [turn, helmet, pack, guns, pose]
const ROWS := {
	"look": [[62, 1, "", 0, "idle"], [90, 1, "", 0, "idle"], [0, 1, "", 0, "idle"], [242, 1, "", 0, "idle"], [270, 1, "", 0, "idle"]],
	"bare": [[62, 0, "", 0, "idle"], [90, 0, "", 0, "idle"], [0, 0, "", 0, "idle"], [242, 0, "", 0, "idle"], [270, 0, "", 0, "idle"]],
	"load": [[242, 1, "", 1, "idle"], [242, 1, "sling", 1, "idle"], [242, 1, "fieldpack", 2, "idle"], [62, 1, "", 1, "rifle"], [112, 0, "", 1, "rifle"]],
}
const CW := 27.0
const CH := 41.0
func _initialize():
	var a := OS.get_cmdline_user_args()
	var set_key := a[1]
	var rows := a[2].split(",")
	var zoom := float(a[3])
	var pers := []                   # one each, so every cape hangs from its own back
	for i in range(rows.size() * 5):
		pers.append(Personal.new(null))
	await process_frame
	root.size = Vector2i(int(5 * CW * zoom), int(rows.size() * CH * zoom))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.34, 0.38, 0.45)
	bg.size = Vector2(8000, 8000)
	root.add_child(bg)
	var l = Voxel.new(null)
	l.view_tan = 2.4
	var sq := cos(atan(2.4))
	l.scale = Vector2(zoom, zoom * sq)
	for t in [[57, "#e8e8e8"], [58, "#e0b48e"], [59, "#6a4220"], [60, "#c8303a"], [61, "#c8303a"]]:
		l.set_tint(t[0], Color(t[1]), Color(0, 0, 0, 0))
	l.draw_fn = func(v):
		v.material.set_shader_parameter("sun_dir", Vector3(-0.35, 0.85, 0.4))
		v.material.set_shader_parameter("shade_min", 0.6)
		for r in range(rows.size()):
			for k in range(5):
				var c: Array = ROWS[rows[r]][k]
				var p := Vector2((k + 0.5) * CW, ((r + 1) * CH - 5.0) / sq)
				var lk := {"torso": set_key, "legs": set_key, "helmet": set_key if c[1] else "", "pack": c[2], "head": "round", "hair": "crop"}
				if c[3] > 0:
					lk.guns = [{"key": "rifle"}, {"key": "pistol"}, {"key": "shotgun"}].slice(0, c[3] + 1)
				if c[4] == "rifle":
					lk.gun = 0
				pers[r * 5 + k].draw(v, p, deg_to_rad(c[0]), 0.0, float(r * 5 + k), "aim" if c[4] == "rifle" else c[4], lk)
	root.add_child(l)
	for i in range(3):
		await process_frame
	l.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
