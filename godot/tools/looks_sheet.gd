extends SceneTree
## Looks review sheet (art/voxel/pipeline/faces.py, looks.py): one look a cell, drawn
## by personal.gd through the game's voxel shader at a near front-on angle.
##   godot --path godot -s res://tools/looks_sheet.gd -- out.png WHAT [face degrees]
## WHAT: hair, any part in personal.gd FACE (beard, head, nose, paint ...), hats,
## fit (every haircut on one look: `fit 70 hair torso=colossus pack=mule helmet=cap`; or beard, helmet, extra, or torso for all armour and clothes), clothes, legs, sets, page0 to page2 (all the sets head to foot, eight at a time; add "guns=rifle,shotgun,pistol pack=mule" for what they carry), helmets (every helmet up close, any side), gear and gear2 (the sets with their helmets off), oruun (the Oruun at work, dressed up, armoured and in robes), or random (28 made-up faces in their own colours). Clothes and sets are drawn whole, the rest as a close-up.

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Suits = preload("res://src/onfoot/suits.gd")
const Oruun = preload("res://src/stations/oruun.gd")

var out := "/tmp/looks.png"
var what := "hair"
var turn := 70.0
var layer
var cells: Array = []
var per
var cw := 24.0
var ch := 24.0
var cols := 6
var layer_tints: Array = []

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
		"random":
			seed(int(a[3]) if a.size() > 3 else 4)
			for i in range(28): cells.append(_made_up())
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
		"page0", "page1", "page2":                   # eight sets at a time, head to foot
			body = true
			for k in Suits.SET_ORDER.slice(int(what[4]) * 8, int(what[4]) * 8 + 8): add.call(_kitted({"torso": k, "legs": k, "helmet": k}, a[3] if a.size() > 3 else ""))
		"helmets":                                   # every set's helmet and shoulders, big: turn it round with the angle
			body = true
			for k in Suits.SET_ORDER: add.call({"torso": k, "legs": k, "helmet": k})
		"gear", "gear2":                            # every set with its helmet off
			body = true
			for k in Suits.SET_ORDER.slice(0, 12) if what == "gear" else Suits.SET_ORDER.slice(12): add.call({"torso": k, "legs": k, "hair": Personal.HAIR.keys()[(cells.size() * 3 + 1) % 20], "beard": ["", "short", "", "goatee", "full"][cells.size() % 5], "eyes": Personal.EYES.keys()[cells.size() % 12]})
		"fit":                                      # do they go together: every option of one part, on the look given as part=key
			body = true
			var part := str(a[3]) if a.size() > 3 else "hair"
			var opts: Array = Personal.HAIR.keys() if part == "hair" else Personal.HELMETS.keys() if part == "helmet" else Suits.SET_ORDER + Personal.TORSO.keys() if part == "torso" else Personal.FACE[part].keys()
			for k in opts:
				var d := {"torso": "warden"}
				for w in a.slice(4):
					d[w.get_slice("=", 0)] = w.get_slice("=", 1)
				d[part] = k
				d["legs"] = d.torso if Suits.SETS.has(d.torso) else ""
				add.call(d)
		"oruun":
			body = true
			for j in Oruun.JOBS: cells.append(Oruun.dressed(Oruun.JOBS[j].torso, Oruun.JOBS[j].heads[0], 48 + cells.size() % 6, 54, j, cells.size() + 3))
			cells.append(Oruun.in_role("singer", "elder"))
			for i in range(8): cells.append(Oruun.dressed(Oruun.TORSOS[i], Oruun.FACES[i], 48 + i % 6, 54, "", i + 20))
			for i in range(5): cells.append(Oruun.dressed(Oruun.ARMOUR[i + 1], (["warden"] + Oruun.FACES)[i], 48 + i, 54))
			cells.append(Oruun.in_role("kin", "mauve"))
			cells.append(Oruun.in_role("tuner", "tuner"))
			cells.append(Oruun.in_role("warden", "warden"))
			for i in range(6): layer_tints.append([48 + i, ["#d03a8a", "#c8303a", "#d9a522", "#e0631c", "#1fa89a", "#3a8fd8"][i]])
			layer_tints.append([54, "#5a6470"])
		_:
			for k in Personal.FACE[what]: add.call({what: k, "hair": "buzz" if what in ["ear", "jewel", "mark", "paint", "detail", "brow"] else "crop"})
	if body:
		ch = 48.0
		cw = 32.0
		if what.begins_with("gear"):          # down to the belt
			ch = 34.0
			cw = 26.0
		if what.begins_with("page"):
			ch = 52.0
			cw = 45.0
		if what == "helmets":
			ch = 27.0
			cw = 28.0
		if what == "fit":                     # head and shoulders
			ch = 26.0
			cw = 26.0
		cols = 4 if what.begins_with("page") else 8 if what == "helmets" else 10 if what == "fit" else 8 if what == "oruun" else 6 if what.begins_with("gear") else maxi(7, ceili(sqrt(cells.size() * 2.7)))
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
	for t in layer_tints:
		layer.set_tint(t[0], Color(t[1]), Color(0, 0, 0, 0))
	var rows := ceili(float(cells.size()) / cols)
	var vs := root.get_visible_rect().size
	var z := minf(vs.x / (cols * cw), vs.y / (rows * ch))
	var sq := cos(atan(2.4))
	layer.scale = Vector2(z, z * sq)
	layer.set_meta("sq", sq)
	layer.set_meta("body", body)
	if what == "random":                 # colours belong to a layer: one layer a face
		layer.draw_fn = func(_v): pass
		for i in range(cells.size()):
			var l = Voxel.new(null)
			l.material = layer.material.duplicate()
			l.material.set_shader_parameter("tints", l.tints_tex)
			l.view_tan = 2.4
			l.scale = layer.scale
			var sk: Color = Color(Personal.SKINS[int(cells[i].skin)])
			var h1: Color = Color(Personal.HAIR_COLOURS[int(cells[i].hair_col)])
			var h2: Color = Color(Personal.HAIR_COLOURS[int(cells[i].hair_col2)]) if int(cells[i].hair_col2) >= 0 else Color(0, 0, 0, 0)
			for t in [[58, sk, Personal.skin_shade(sk)], [59, h1, h2], [60, Color("#c8303a"), Color(0, 0, 0, 0)]]:
				l.set_tint(t[0], t[1], t[2])
			l.draw_fn = _draw_one.bind(i, sq)
			root.add_child(l)
	_run.call_deferred()

## What they carry: "guns=rifle,shotgun,pistol pack=mule" (the first two go on the back).
func _kitted(d: Dictionary, kit: String) -> Dictionary:
	for w in kit.split(" ", false):
		var v := w.get_slice("=", 1)
		d[w.get_slice("=", 0)] = Array(v.split(",")).map(func(k): return {"key": k}) if w.begins_with("guns") else v
	return d

func _made_up() -> Dictionary:
	var d := {"hair": Personal.HAIR.keys().pick_random(), "skin": randi() % Personal.SKINS.size(), "hair_col": randi() % Personal.HAIR_COLOURS.size(),
		"hair_col2": randi() % Personal.HAIR_COLOURS.size() if randf() < 0.3 else -1}
	for f in Personal.FACE:
		var rare: float = {"eyes2": 0.15, "detail": 0.3, "paint": 0.3, "mark": 0.3, "jewel": 0.4, "extra": 0.25, "ear": 0.35, "beard": 0.45}.get(f, 1.0)
		d[f] = Personal.FACE[f].keys().pick_random() if randf() < rare else Personal.FACE_DEFAULT[f]
	return d

func _draw_one(v, i: int, sq: float):
	v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
	Personal.draw_head(v, Vector2((i % cols + 0.5) * cw, ((i / cols + 1) * ch + 15.0) / sq), deg_to_rad(turn), 0.0, 0.0, cells[i])

func _draw_all(v):
	var sq: float = v.get_meta("sq")
	v.material.set_shader_parameter("sun_dir", Vector3(-0.45, 0.6, 0.65))
	for i in range(cells.size()):
		var p := Vector2((i % cols + 0.5) * cw, ((i / cols + 1) * ch - ((-9.0 if what.begins_with("gear") else -18.0 if what in ["fit", "helmets"] else 4.0) if v.get_meta("body") else -15.0)) / sq)
		var arg: Dictionary = cells[i]
		var f := deg_to_rad(turn)
		if what == "oruun":
			Oruun.put(v, arg, "idle", p, f, 0.0, float(i), 0.0, ["", "talk0", "slate0"][i / cols] if OS.get_cmdline_user_args().has("busy") else "")
		elif v.get_meta("body"):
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
