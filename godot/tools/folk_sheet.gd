extends SceneTree
## Review sheet for the people of onfoot/folk.gd, read straight from the model
## files (no import needed). Run under xvfb-run.
##   godot --path godot -s res://tools/folk_sheet.gd -- out.png WHAT [zoom] [face degrees]
## WHAT: jobs (each standing, working and walking), heads, kids, pastimes, or a job name (every
## arm pose it has).

const Voxel = preload("res://src/art/voxel.gd")
const Folk = preload("res://src/onfoot/folk.gd")

var cells: Array = []        # [who, arms, legs, dist, moving]
var cols := 11
var cw := 26.0
var ch := 40.0
var face := 1.1
var heads := false

func _initialize():
	var a := OS.get_cmdline_user_args()
	var what := a[1] if a.size() > 1 else "jobs"
	var zoom := float(a[2]) if a.size() > 2 else 7.0
	face = deg_to_rad(float(a[3])) if a.size() > 3 else 1.1
	if what == "jobs":
		for k in range(0, Folk.JOBS.size(), cols):
			for row in range(3):
				for i in range(k, mini(k + cols, Folk.JOBS.size())):
					var w := Folk.make(Folk.JOBS[i], 7 + i + row * 40)
					cells.append([w, ["", "talk0", ""][row], "", [0.0, 0.0, 0.0][row], row == 2])
	elif what == "heads":
		heads = true
		cols = 14
		cw = 14.0
		ch = 15.0
		var names: Array = range(Folk.BARE).map(func(i): return str(i))
		for h in Folk.HATTED:
			for i in range(int(Folk.HATTED[h])):
				names.append(h + str(i))
		for i in range(names.size()):
			cells.append([{"job": "", "cloth": 0, "skin": i * 7 % 11, "head": names[i], "seed": 0}, "", "", 0.0, false])
	elif what == "kids":            # beside a grown-up, then every arm pose and way to stand, front and back
		cols = 9
		for k in range(Folk.KIDS.size()):
			cells.append([Folk.make("hoodie", 3 + k), "", "", 0.0, false])
			for q in [["", ""], ["", "sit"], ["", "hop"], ["", "kick"], ["cheer", ""], ["hup", ""], ["wave0", ""], ["clap0", ""],
					["", "walk0"], ["", "walk1h"], ["", "walk1"], ["hold0", ""], ["hold1", ""], ["point", ""], ["clap1", "sit"], ["wave1", "hop"], ["", ""]]:
				var w := Folk.child(cells.size())
				w.job = Folk.KIDS[k]
				w.head = "kid%d" % (cells.size() % Folk.KID_HEADS)
				cells.append([w, q[0], q[1], 0.0, false])
	elif what == "pastimes":        # what they do in their free time, and the things for it (vx_pt_*)
		cols = 8
		cw = 40.0
		for q in [["hoodie", "strum0"], ["poncho", "strum1"], ["racer", "ease0"], ["bomber", "ease1"], ["racer", "ease2"], ["jacket", "photo"], ["poncho", "brush0"], ["coat", "brush1"],
				["flannel", "clap0"], ["jacket", "cheer"], ["hoodie", "hup"]]:
			cells.append([Folk.make(q[0], cells.size() + 3), q[1], "", 0.0, false])
		for n in ["case", "table", "stool", "hatch", "tools", "ball_0", "ball_1", "easel_0", "easel_1", "easel_2", "easel_3", "hop"]:
			cells.append([{"job": "", "thing": "vx_pt_" + n}, "", "", 0.0, false])
	else:
		cols = 9
		for f in Array(DirAccess.get_files_at("res://assets/voxel")):
			if f.begins_with("vx_folk_%s_a_" % what) and f.ends_with(".png"):
				var pose: String = f.trim_prefix("vx_folk_%s_a_" % what).trim_suffix(".png")
				cells.append([Folk.make(what, cells.size()), pose, "sit" if pose == "sit" else ("kneel" if pose in Folk.LOW else ""), 0.0, false])
		for arm in ["drink0", "talk0", "slate0"]:
			cells.append([Folk.make(what, cells.size()), arm, "sit", 0.0, false])
	var rows := ceili(float(cells.size()) / cols)
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(cw * cols, ch * rows) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.17, 0.2)
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	var l = Voxel.new(null)
	for tx in ["palette", "coats"]:      # from the files too
		l.material.set_shader_parameter(tx, ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/%s.png" % tx))))
	l.view_tan = tan(deg_to_rad(42.0))
	l.draw_fn = _sheet
	l.show_behind_parent = false
	l.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	vp.add_child(l)
	l.on_miss = Callable()
	for f in Array(DirAccess.get_files_at("res://assets/voxel")):
		if (f.begins_with("vx_folk_") or f.begins_with("vx_pt_")) and f.ends_with(".png") and _wanted(f.trim_suffix(".png")):
			l.adopt(f.trim_suffix(".png"), ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/" + f))))
	_run.call_deferred(vp, a[0])

func _wanted(n: String) -> bool:
	if n.begins_with("vx_folk_head_") or n.begins_with("vx_pt_"):
		return true
	for c in cells:
		if n.begins_with("vx_folk_%s_" % c[0].job):
			return true
	return false

func _sheet(v):
	var sy := cos(deg_to_rad(42.0))
	for i in range(cells.size()):
		var c: Array = cells[i]
		var p := Vector2((i % cols + 0.5) * cw, ((i / cols + 0.86) * ch) / sy)
		if heads:
			v.put("vx_folk_head_" + str(c[0].head), p + Vector2(0, 14.0 / sy), face, 1.0, Folk.Wardrobe.skin(int(c[0].skin)), 0.0, float(i))
		else:
			if i % 4 == 0:
				v.add_light(p + Vector2(10, 40), 40.0, 90.0, Color(1.0, 0.95, 0.88), 0.7)
			if c[0].has("thing"):
				v.put(c[0].thing, p, face if c[0].thing != "vx_pt_hop" else 0.0, 1.0, Color(0, 0, 0, 1), 0.0, float(i))
			else:
				Folk.draw(v, c[0], p, face, 0.0, float(i), float(c[3]), c[4], c[1], c[2])

func _run(vp, out: String):
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
