extends SceneTree
## Suit review sheet (v0.35): every modular suit set worn by the pilot
## (body, legs, torso, helmet and a backpack) through the game's voxel
## shader, at a few angles and poses.
##   godot --path godot -s res://tools/suit_sheet.gd -- out.png [set1,set2] [zoom]

const Voxel = preload("res://src/art/voxel.gd")
const Suits = preload("res://src/onfoot/suits.gd")

var sets: Array = []
var out := "/tmp/suit_sheet.png"
var zoom := 3.0
var layer
var wnode: Node2D

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2 and args[1] != "" and args[1] != "all":
		sets = Array(args[1].split(","))
	else:
		sets = Suits.SET_ORDER.duplicate()
	if args.size() >= 3:
		zoom = float(args[2])
	root.size = Vector2i(1800, 1000)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var world := Node2D.new()
	root.add_child(world)
	world.add_child(bg)
	world.scale = Vector2(1.0, 0.766)
	layer = Voxel.new(null)
	layer.view_tan = tan(acos(0.766))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	world.add_child(layer)
	layer.set_tint(57, Color("#3b4049"))
	layer.set_tint(58, Color("#e0b48e"))
	layer.set_tint(59, Color("#3a2416"))
	layer.set_tint(60, Color("#e0631c"))
	layer.set_tint(61, Color("#e0631c"))
	wnode = world
	_run.call_deferred()

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func _wear(v, key: String, p: Vector2, face: float, pose: String, pk: String):
	var order := p.y
	v.put("vx_chr_body_" + pose, p, face, 1.0, tint(57), 0.0, order)
	var lp := "idle" if pose == "aim" else pose
	v.put("vx_chr_legs_%s_%s" % [key, lp], p, face, 1.0, tint(61), 0.0, order + 0.0005)
	v.put("vx_chr_torso_" + key, p, face, 1.0, tint(61), 0.0, order + 0.001)
	if pk != "":
		v.put("vx_chr_pack_" + pk, p, face, 1.0, tint(61), 0.0, order + 0.0015)
	v.put("vx_chr_head_round", p, face, 1.0, tint(58), 0.0, order + 0.002)
	v.put("vx_chr_helmet_" + key, p, face, 1.0, tint(60), 0.0, order + 0.003)

func _draw_sheet(v):
	var span := 34.0
	var cols := 3
	var packs := ["", "satchel", "fieldpack", "mule"]
	for i in range(sets.size()):
		var key := str(sets[i])
		var cx := float(i % cols) * span * 3.2
		var cy := float(i / cols) * span * 1.6
		var cls := int(Suits.SETS[key].cls)
		var pk: String = packs[cls + 1] if i % 2 == 0 else ""
		_wear(v, key, Vector2(cx, cy), PI * 0.5 + 0.35, "idle", pk)
		_wear(v, key, Vector2(cx + span, cy), -0.25, "walk0", pk)
		_wear(v, key, Vector2(cx + span * 2.0, cy), PI + 0.4, "aim", pk)
		v.add_light(Vector2(cx + span, cy + span * 0.8), 30.0, span * 3.0, Color(1.0, 0.85, 0.7), 0.6)


func _run():
	var span := 34.0
	var vs := Vector2(root.get_visible_rect().size)
	var c := Vector2(float(mini(3, sets.size())) * span * 3.2 * 0.5 - span * 0.6, float((sets.size() - 1) / 3) * span * 0.8)
	wnode.scale = Vector2(zoom, zoom * 0.766)
	wnode.position = vs * 0.5 - c * wnode.scale
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
