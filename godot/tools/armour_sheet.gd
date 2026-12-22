extends SceneTree
## Armour review sheet (armour overhaul): each suit set worn by the pilot
## through the game's voxel shader, one set a row: facing right, towards
## the camera, away (with a backpack and a slung rifle), side-on, then
## mid-stride with a rifle raised.
##   godot --path godot -s res://tools/armour_sheet.gd -- out.png [set1,set2] [zoom]

const Voxel = preload("res://src/art/voxel.gd")
const Suits = preload("res://src/onfoot/suits.gd")
const Personal = preload("res://src/onfoot/personal.gd")

var sets: Array = []
var out := "/tmp/armour_sheet.png"
var zoom := 5.0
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
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.13)
	bg.size = Vector2(20000, 20000)
	bg.position = Vector2(-10000, -10000)
	var world := Node2D.new()
	root.add_child(world)
	world.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(42.0))
	layer.show_behind_parent = false
	layer.draw_fn = _draw_sheet
	world.add_child(layer)
	layer.set_tint(57, Color("#3b4049"))
	layer.set_tint(58, Color("#e0b48e"), Personal.skin_shade(Color("#e0b48e")))
	layer.set_tint(59, Color("#3a2416"))
	layer.set_tint(60, Color("#e0631c"))
	layer.set_tint(61, Color("#e0631c"))
	wnode = world
	_run.call_deferred()

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func _wear(v, key: String, p: Vector2, face: float, pose: String, pk: String, gl: Array, drawn: int):
	var order := p.y
	var legs := pose
	var bname := "vx_chr_body_" + pose
	if pose.begins_with("rifle"):
		legs = "idle" if pose == "rifle" else pose.substr(6)
	v.put(bname, p, face, 1.0, tint(57), 0.0, order)
	v.put("vx_chr_legs_%s_%s" % [key, legs], p, face, 1.0, tint(61), 0.0, order + 0.0005)
	v.put("vx_chr_torso_" + key, p, face, 1.0, tint(61), 0.0, order + 0.001)
	Personal.put_arms(v, key, "rifle" if pose.begins_with("rifle") else pose, p, face, tint(61), 0.0, order + 0.0012)
	if pk != "":
		v.put("vx_chr_pack_" + pk, p, face, 1.0, tint(61), 0.0, order + (0.0015 if sin(face) <= 0.15 else -0.0003))
	v.put("vx_chr_head_round", p, face, 1.0, tint(58), 0.0, order + 0.002)
	v.put("vx_chr_helmet_" + key, p, face, 1.0, tint(60), 0.0, order + 0.003)
	Personal.draw_guns(v, p, face, 0.0, order, gl, drawn)

func _draw_sheet(v):
	var span := 30.0
	var packs := ["satchel", "fieldpack", "mule"]
	for i in range(sets.size()):
		var key := str(sets[i])
		var cy := float(i) * span * 1.5
		var pk: String = packs[int(Suits.SETS[key].cls)]
		var gl: Array = [{"key": "rifle"}, {"key": "pistol"}]
		_wear(v, key, Vector2(0, cy), 0.3, "idle", "", gl, -1)
		_wear(v, key, Vector2(span, cy), PI * 0.5 + 0.25, "walk0", "", gl, -1)
		_wear(v, key, Vector2(span * 2.0, cy), -PI * 0.5 + 0.3, "idle", pk, gl, -1)
		_wear(v, key, Vector2(span * 3.0, cy), PI - 0.15, "walk1", pk, gl, -1)
		_wear(v, key, Vector2(span * 4.0, cy), 0.15, "rifle_walk0", "", gl, 0)
		v.add_light(Vector2(span * 2.0, cy + span * 0.5), 40.0, span * 5.0, Color(1.0, 0.92, 0.85), 0.8)

func _run():
	var span := 30.0
	var vs := Vector2(root.get_visible_rect().size)
	var c := Vector2(span * 2.0, float(sets.size() - 1) * span * 1.5 * 0.5 - 16.0)
	wnode.scale = Vector2(zoom, zoom * cos(deg_to_rad(42.0)))
	wnode.position = vs * 0.5 - c * wnode.scale
	layer.queue_redraw()
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("sheet: ", out)
	quit()
