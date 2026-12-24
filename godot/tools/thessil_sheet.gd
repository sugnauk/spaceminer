extends SceneTree
## Review sheet of the Thessil (stations/thessil.gd), read straight from the
## model files (no import needed). Run under xvfb-run.
##   godot --path godot -s res://tools/thessil_sheet.gd -- out.png <heads|roles|town|poses> [zoom] [face degrees]
## roles: their own dress, front, side and back. town: in human clothes and
## armour beside a human and an Oruun. poses: sitting, a mug, talking, running.
## things: any models they grew (thessil_things.py), five to a row:
##   ... -- out.png things <zoom> <face> <cell width> <cell height> name[:scale[:face degrees]] ...
## ("person" is a healer, "human" a human, for size).

const Voxel = preload("res://src/art/voxel.gd")
const Thessil = preload("res://src/stations/thessil.gd")
const Oruun = preload("res://src/stations/oruun.gd")
const Folk = preload("res://src/onfoot/folk.gd")

var cells: Array = []        # [who, pose, arms, face]
var cols := 7
var cw := 27.0
var ch := 43.0
var up := 0.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	var what := a[1] if a.size() > 1 else "heads"
	var zoom := float(a[2]) if a.size() > 2 else 9.0
	var face := deg_to_rad(float(a[3])) if a.size() > 3 else 1.1
	var T = Thessil
	match what:
		"heads":
			ch = 26.0
			cw = 24.0
			up = 17.0
			for h in T.TONES:
				cells.append([{"race": "thessil", "head": h}, "idle", "", face])
		"roles":
			cols = 6
			for f in [face, 2.9]:
				for r in T.ROLES:
					cells.append([T.in_role(r, T.HEADS[r][0]), "idle", "", f])
				cells.append([T.in_role("kin", "lime"), "idle", "", f])
				cells.append([Oruun.in_role("singer", "elder"), "idle", "", f])
		"town":
			var i := 0
			for j in T.JOBS:
				cells.append([T.dressed(T.JOBS[j].torso, T.JOBS[j].heads[0], 0, 0, j, 11 + i), "idle", "", face])
				i += 1
			for w in [["overalls", "fern"], ["poncho", "moss"], ["jacket", "heron"], ["scav", "bark"], ["kaftan", "ember"]]:
				cells.append([T.dressed(w[0], w[1], 0, 0, "", 40 + i), "idle", "", face])
				i += 1
			cells.append([Oruun.dressed("coat", "dusk", 0, 0, "", 3), "idle", "", face])
			cells.append([{"human": Folk.make("jacket", 5)}, "idle", "", face])
		"poses":
			for q in [["grower", "grower", "sit", ""], ["kin", "lime", "idle", "talk0"], ["healer", "elder", "idle", "clasp"], ["kin", "fern", "walk0", ""], ["barkguard", "bark", "walk1", ""], ["barkguard", "bark", "aim", ""], ["grower", "grower2", "idle", "slate0"]]:
				cells.append([T.in_role(q[0], q[1]), q[2], q[3], face])
			for q in [["overalls", "sprout", "sit", "drink0"], ["medic", "medic", "sit", ""], ["flannel", "moss", "idle", "drink0"], ["medic", "medic", "walk0", ""], ["overalls", "sprout", "walk1", ""], ["jacket", "pool", "idle", "fold"], ["dockhand", "deck", "idle", "wave0"]]:
				cells.append([T.dressed(q[0], q[1], 0, 0, "", 77), q[2], q[3], face])
		"things":
			cols = 5
			cw = float(a[4])
			ch = float(a[5])
			up = -ch * 0.12
			for n in a.slice(6):
				match n:
					"person":
						cells.append([T.in_role("healer", "elder"), "idle", "", face])
					"human":
						cells.append([{"human": Folk.make("jacket", 5)}, "idle", "", face])
					_:
						cells.append([{"model": n.get_slice(":", 0), "k": float(n.get_slice(":", 1)) if ":" in n else 1.0}, "", "", deg_to_rad(float(n.get_slice(":", 2))) if n.count(":") > 1 else face])
	var rows := ceili(float(cells.size()) / cols)
	if what == "heads":
		up = 14.0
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
	l.view_tan = tan(deg_to_rad(42.0))
	l.draw_fn = _sheet
	l.show_behind_parent = false
	l.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	vp.add_child(l)
	l.on_miss = Callable()
	for f in Array(DirAccess.get_files_at("res://assets/voxel")):
		if (f.begins_with("vx_chr_thessil_") or f.begins_with("vx_th") or f.begins_with("vx_jt_") or f.begins_with("vx_or_") or f.begins_with("vx_bot_sprig")) and f.ends_with(".png"):
			l.adopt(f.trim_suffix(".png"), ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/" + f))))
	l.material.set_shader_parameter("palette", ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path("res://assets/voxel/palette.png"))))
	l.material.set_shader_parameter("amb_col", Color(0.62, 0.61, 0.6))
	_run.call_deferred(vp, a[0])

func _sheet(v):
	var sy := cos(deg_to_rad(42.0))
	for i in range(cells.size()):
		var c: Array = cells[i]
		var p := Vector2((i % cols + 0.5) * cw, ((i / cols + 0.88) * ch + up) / sy)
		v.add_light(p + Vector2(9, 34), 40.0, 60.0, Color(1.0, 0.95, 0.88), 1.0)
		v.add_light(p + Vector2(-16, 24), 26.0, 50.0, Color(0.8, 0.88, 1.0), 0.45)
		if c[0].has("model"):
			v.put(c[0].model, p, c[3], c[0].k, Color(0, 0, 0, 1), 0.0, float(i))
			if c[0].model == "vx_th_garden":
				v.put("vx_th_garden_top", p, c[3], c[0].k, Color(0, 0, 0, 1), 25.0 * c[0].k, float(i) + 0.1)
		elif c[0].has("human"):
			Folk.draw(v, c[0].human, p, c[3], 0.0, float(i), 0.0, false, "", "")
		elif not c[0].has("role") and not c[0].has("wear"):
			v.put("vx_chr_thessil_head_" + str(c[0].head), p, c[3], 1.0, Color(0, 0, 0, 1), 0.0, float(i))
		else:
			Oruun.put(v, c[0], c[1], p, c[3], 0.0, float(i), 6.0, c[2])

func _run(vp, out: String):
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	quit()
