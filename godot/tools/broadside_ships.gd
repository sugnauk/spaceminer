extends SceneTree
## Dev tool: draws every ship for its Broadside card (src/broadside/ship_art.gd),
## a sheet of 24 a run, into assets/ui/broadside/. Pictures, because a match
## could otherwise bring fourteen ships' models into a phone's memory, and the
## album all of them. Run it for a new ship or one that changed its looks; until
## then the ship is drawn live.
##   xvfb-run -a godot --path godot -s res://tools/broadside_ships.gd -- <folder> <sheet>
## With sheet "list" it writes the list of who is on which sheet (ships.json) and
## says which sheets have new ones. Run those.
const Voxel := preload("res://src/art/voxel.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Art := preload("res://src/broadside/ship_art.gd")
const SS := 2
const A := -0.42
var vp: SubViewport
var f := 0
var out := ""
var sheet := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	Ships.load_data(JSON.parse_string(FileAccess.get_file_as_string("res://content.json")))
	if args[1] == "list":
		var ids: Array = []          # who is drawn keeps their place, new ones follow
		if FileAccess.file_exists(out + "/ships.json"):
			ids = JSON.parse_string(FileAccess.get_file_as_string(out + "/ships.json"))
		for id in Ships.ids():
			if not ids.has(id):
				ids.append(id)
				print("new: ", id, ", sheet ", (ids.size() - 1) / Art.PER)
		FileAccess.open(out + "/ships.json", FileAccess.WRITE).store_string(JSON.stringify(ids))
		print(ceili(float(ids.size()) / Art.PER), " sheets")
		f = -1
		return
	sheet = int(args[1])
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(out + "/ships.json"))
	var ids: Array = all.slice(sheet * Art.PER, (sheet + 1) * Art.PER)
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(Art.CELL.x * Art.COLS, Art.CELL.y * Art.PER / Art.COLS) * SS
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for i in range(ids.size()):
		_put(str(ids[i]), Vector2(i % Art.COLS, i / Art.COLS))

func _put(id: String, at: Vector2):
	var nm: String = Ships.card(id).model
	var lay = Voxel.new(null)
	lay.material = lay.material.duplicate()
	lay.material.set_shader_parameter("tints", lay.tints_tex)
	lay.material.set_shader_parameter("amb_col", Color(0.62, 0.62, 0.68))
	lay.view_tan = 0.5
	var parts: Array = []            # [model, along, across]
	var big := Vector2.ZERO
	var tall := 0.0
	var file := "res://assets/voxel/%s.json" % nm
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if d is Dictionary and d.has("hull"):
		for k in ["low", "hull", "high"]:
			for q in d.get(k, []):
				parts.append([str(q[0]), float(q[1]), float(q[2])])
	elif d is Dictionary and d.has("pieces") and not lay.has_sprite(nm):
		for k in range(int(d.pieces)):
			parts.append(["%s_%d" % [nm, k], (k - (int(d.pieces) - 1) * 0.5) * float(d.piece), 0.0])
	var mid := 0.0
	if parts.is_empty():
		if not lay.has_sprite(nm):
			print("NO MODEL ", id, " ", nm)
			return
		var s = lay.sprite(nm)
		var u: float = Voxel.VOXEL * float(s.get("fine", 1.0))
		big = Vector2(float(s.w), float(s.h)) * u * 0.74
		tall = float(s.get("depth", 32)) * 0.5 * u
		parts = [[nm, 0.0, 0.0]]
	else:
		var lo := 1e9
		var hi := -1e9
		for q in parts:
			lo = minf(lo, q[1])
			hi = maxf(hi, q[1])
		mid = (lo + hi) * 0.5
		big = Vector2(hi - lo + 330.0, 560.0)
		tall = 60.0
	var w := big.x * cos(A) + big.y * absf(sin(A))
	var h := big.x * absf(sin(A)) + big.y * cos(A)
	var z := minf(Art.CELL.x * SS / w, Art.CELL.y * SS / (h + tall * 1.1)) * 0.97
	var box := Control.new()         # nothing spills into the next picture
	box.clip_contents = true
	box.position = at * Vector2(Art.CELL) * SS
	box.size = Vector2(Art.CELL) * SS
	vp.add_child(box)
	lay.scale = Vector2(z, z)
	lay.position = box.size * 0.5 - Vector2.from_angle(A) * mid * z + Vector2(0, tall * 0.2 * z)
	lay.draw_fn = func(v):
		v.lights.clear()
		for q in parts:
			var p := Vector2(q[1], q[2]).rotated(A)
			v.put(q[0], p, A, 1.0, Color(0, 0, 0, 1), 0.0, -1.0e5 + p.y)
		v.add_light(Vector2(-big.x, -big.x) * 0.5, big.x * 0.4, big.x * 2.2, Color(1.0, 0.96, 0.9), 0.75)
	box.add_child(lay)

func _process(_dt: float) -> bool:
	if f < 0:
		return true
	f += 1
	if f < 8:
		return false
	var im := vp.get_texture().get_image()
	im.resize(im.get_width() / SS, im.get_height() / SS, Image.INTERPOLATE_LANCZOS)
	for y in range(im.get_height()):       # no faint edges: the white rim follows them (ship_art.gd sticker())
		for x in range(im.get_width()):
			if im.get_pixel(x, y).a < 0.4:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
	im.save_png("%s/ships_%d.png" % [out, sheet])
	print("saved ", sheet)
	return true
