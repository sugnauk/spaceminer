extends SceneTree
## Gun review sheet (gun overhaul): every personal weapon through the
## game's voxel shader. Each row: the shop model, the pilot holding it at
## eight angles aiming, the same lowered, then with it on its clips (big
## guns slung across the back, sidearms on the hip).
##   godot --path godot -s res://tools/gun_sheet.gd -- out.png [gun1,gun2] [zoom] [set]
## A gun can have attachments on: rifle+farglass+hush+bipod (gun_mods.gd).
## set: an armour set key to wear (suits.gd SETS), "" for the flight suit.

const Suits = preload("res://src/onfoot/suits.gd")
const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const GunMods = preload("res://src/onfoot/gun_mods.gd")

var guns: Array = []
var out := "/tmp/gun_sheet.png"
var zoom := 3.0
var set_key := ""
var layer
var wnode: Node2D
var vp: SubViewport

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2 and args[1] != "" and args[1] != "all":
		guns = Array(args[1].split(","))
	else:
		guns = Personal.WEAPONS.keys()
	if args.size() >= 3:
		zoom = float(args[2])
	if args.size() >= 4:
		set_key = args[3]
	vp = SubViewport.new()
	vp.size = Vector2i(int(840.0 * zoom), int(37.5 * guns.size() * zoom) + 40)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.1)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var world := Node2D.new()
	vp.add_child(world)
	world.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(42.0))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	world.add_child(layer)
	layer.set_tint(57, Color("#e8e8e8"))
	layer.set_tint(58, Color("#e0b48e"))
	layer.set_tint(59, Color("#3a2416"))
	layer.set_tint(60, Color("#e8e8e8"))
	layer.set_tint(61, Color("#3a8fd8"))
	# straight from the files, so guns just exported need no import first
	for k in guns.map(func(q): return str(q).get_slice("+", 0)) + ["rifle", "shotgun"]:
		for kind in ["vx_gun_", "vx_chr_gun_", "vx_chr_gunlow_", "vx_chr_gunload_", "vx_chr_gunback_", "vx_chr_gunback2_", "vx_chr_gunhip_"]:
			var f := ProjectSettings.globalize_path("res://assets/voxel/" + kind + str(k) + ".png")
			if FileAccess.file_exists(f):
				layer.adopt(kind + str(k), ImageTexture.create_from_image(Image.load_from_file(f)))
	wnode = world
	_run.call_deferred()

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func _person(v, p: Vector2, face: float, pose: String, gl: Array, drawn: int, pk := ""):
	var order := p.y
	var arms := ""
	var legs := pose
	if pose.get_slice("_", 0) in ["aim", "low"]:
		legs = pose.get_slice("_", 1) if pose.contains("_") else "idle"
		var hk := str(gl[drawn].key)
		var pistol := str(Personal.WEAPONS[hk].get("hold", "pistol")) == "pistol"
		arms = ("lowp" if pistol else "low") if pose.begins_with("low") else ("aim" if pistol else "rifle")
	else:
		drawn = -1
	var bname := "vx_chr_body_" + (arms + ("" if legs == "idle" else "_" + legs) if arms != "" else pose)
	v.put(bname, p, face, 1.0, tint(57), 0.0, order)
	if set_key != "":
		v.put("vx_chr_legs_%s_%s" % [set_key, legs], p, face, 1.0, tint(61), 0.0, order + 0.0005)
		Suits.put_torso(v, set_key, p, face, tint(61), 0.0, order + 0.001)
		Personal.put_arms(v, set_key, arms if arms != "" else pose, p, face, tint(61), 0.0, order + 0.0012)
	if pk != "":
		Personal.Carry.put_pack(v, pk, set_key, p, face, tint(61), 0.0, order)
	v.put("vx_chr_head_round", p, face, 1.0, tint(58), 0.0, order + 0.002)
	if set_key != "":
		v.put("vx_chr_helmet_" + set_key, p, face, 1.0, tint(60), 0.0, order + 0.003)
	else:
		v.put("vx_chr_hair_crop", p, face, 1.0, tint(59), 0.0, order + 0.003)
	Personal.Carry.put_guns(v, p, face, 0.0, order, gl, drawn, set_key, pk, legs, arms)

func _draw_sheet(v):
	var span := 40.0
	for i in range(guns.size()):
		var key := str(guns[i]).get_slice("+", 0)
		var cy := float(i) * span * 1.25
		var big := str(Personal.WEAPONS[key].get("cls", "big")) == "big"
		v.put("vx_gun_" + str(guns[i]), Vector2(0, cy), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, cy)
		var mine := GunMods.from_item("gun:%s:0:%s" % [key, str(guns[i]).trim_prefix(key)])
		var gl: Array = [mine]
		for j in range(8):
			var f := PI * 0.25 * j + 0.2
			_person(v, Vector2(span * (1.4 + j), cy), f, "aim" if j % 2 == 0 else "aim_walk0", gl, 0)
			_person(v, Vector2(span * (9.6 + j), cy), f, "low" if j % 2 == 0 else "low_walk0", gl, 0)
		# weapon down: big guns behind the shoulders (with a rifle), the
		# sidearm in its holster
		var down: Array = [mine, {"key": "rifle" if key != "rifle" else "shotgun"}] if big else [{"key": "rifle"}, mine]
		_person(v, Vector2(span * 17.8, cy), -PI * 0.5 + 0.4, "idle", down, -1, "fieldpack" if big else "")
		_person(v, Vector2(span * 18.8, cy), PI * 0.5 - 0.5, "walk0", down, -1, "fieldpack" if big else "")
		_person(v, Vector2(span * 19.8, cy), PI + 0.2, "idle", down, -1, "fieldpack" if big else "")
		for lx in [4.0, 12.0, 19.0]:
			v.add_light(Vector2(span * lx, cy + span * 0.6), 40.0, span * 6.0, Color(1.0, 0.9, 0.8), 0.7)

func _run():
	var span := 40.0
	var vs := Vector2(vp.size)
	var c := Vector2(span * 10.0, float(guns.size() - 1) * span * 1.25 * 0.5)
	wnode.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	wnode.position = vs * 0.5 - c * wnode.scale
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
