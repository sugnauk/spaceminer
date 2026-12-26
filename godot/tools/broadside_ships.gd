extends SceneTree
## Dev tool: draws every ship for the Broadside cards and the fleet book (src/broadside/ship_art.gd),
## a sheet of 24 a run, into art/broadside/ (then run tools/broadside_pack.py). Pictures, because a match
## could otherwise bring fourteen ships' models into a phone's memory, and the
## album all of them. Run it for a new ship or one that changed its looks; until
## then the ship is drawn live.
## Sheet "props" photographs what stands in the places behind them (art/broadside).
## Each ship has its own angle: the poses below take turns within a maker's ships,
## and every ship turns a little further than the one before it. A ship that looks
## poor from there gets its own line in OWN.
##   xvfb-run -a godot --path godot -s res://tools/broadside_ships.gd -- <folder> <sheet>
## With sheet "list" it writes the list of who is on which sheet (ships.json) and
## says which sheets have new ones. Run those.
const Voxel := preload("res://src/art/voxel.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Art := preload("res://src/broadside/ship_art.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const SS := 3
const EYE := 1.5                 # how far away you are, in ship lengths: near, so depth shows
## [yaw, pitch, tilt, bank], degrees. Yaw 0: the nose points at you, 90: to the
## right, 180: away. Pitch: how much from above. Tilt: the picture held aslant.
## Bank: the ship rolled about its own length, its deck towards you.
const POSES := [
	[42, 26, -7, 0], [-128, 30, 9, 0], [70, 27, -14, 12], [-34, 30, 9, 16],
	[138, 33, -10, 8], [-72, 26, 15, 16], [20, 30, 8, 10], [104, 34, -20, 18],
	[-54, 42, -14, 0], [58, 34, 20, 14], [-148, 36, -12, 10], [-98, 30, -17, 20],
]
const OWN := {}
## What stands in the places behind the ships (tools/broadside_places.py), by model.
const PROPS := {
	"vx_rock_00_vol": [20, 30, 0, 0], "vx_rock_03_vol": [80, 20, 20, 0], "vx_rock_05_vol": [140, 35, -20, 0], "vx_rock_08_vol": [200, 25, 40, 0], "vx_rock_11_vol": [250, 30, 0, 0], "vx_rock_14_vol": [310, 20, 70, 0],
	"vx_hub_dome": [30, 20, -10, 0], "vx_hub_spire": [60, 16, 8, 0], "vx_hub_cross": [20, 18, -6, 0], "vx_hub_bastion": [50, 22, 12, 0], "vx_hub_frost": [35, 20, 5, 0], "vx_gate_ring": [40, 60, 15, 0],
	"vx_titan_concord": [118, 14, -4, 0], "vx_titan_rust": [70, 15, 5, 0], "vx_titan_vharr": [60, 18, 8, 0], "vx_mother_concord": [55, 14, -6, 0], "vx_mother_rust": [120, 16, 5, 0], "vx_mother_vharr": [70, 20, -8, 0],
	"vx_warbase_concord": [40, 18, 0, 0], "vx_warbase_rust": [70, 20, 5, 0], "vx_titan_concord_brk": [100, 25, 18, 0], "vx_titan_rust_brk": [60, 25, -20, 0], "vx_fermata": [65, 22, 6, 0],
}
var vp: SubViewport
var vox
var cube
var out := ""
var sheet := 0
var ids: Array = []
var hulls := {}                  # those you can buy -> their maker
var im: Image
var i := -1
var wait := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for h in JSON.parse_string(FileAccess.get_file_as_string("res://content.json")).HULLS:
		hulls[str(h.key)] = str(h.brand)
	if args[1] == "list":
		ids = []                     # who is drawn keeps their place, new ones follow
		if FileAccess.file_exists(out + "/ships.json"):
			ids = JSON.parse_string(FileAccess.get_file_as_string(out + "/ships.json"))
		for id in hulls.keys() + Ships.ids():
			if not ids.has(id):
				ids.append(id)
				print("new: ", id, ", sheet ", (ids.size() - 1) / Art.PER)
		FileAccess.open(out + "/ships.json", FileAccess.WRITE).store_string(JSON.stringify(ids))
		print(ceili(float(ids.size()) / Art.PER), " sheets")
		return
	if args[1] == "props":
		ids = PROPS.keys()
		_set_up()
		return
	sheet = int(args[1])
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(out + "/ships.json"))
	ids = all.slice(sheet * Art.PER, (sheet + 1) * Art.PER)
	_set_up()

func _set_up():
	vox = Voxel.new(null)
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.size = Art.CELL * SS
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	cube = Stage3D.Cube.new()
	cube.half = Art.CELL.x * SS
	cube.position = Vector2(Art.CELL) * SS * 0.5
	var m := ShaderMaterial.new()
	m.shader = Stage3D.FREE
	m.set_shader_parameter("palette", load(Voxel.DIR + "palette.png"))
	m.set_shader_parameter("coats", load(Voxel.DIR + "coats.png"))
	m.set_shader_parameter("tints", vox.tints_tex)
	m.set_shader_parameter("key_dir", Vector3(-0.35, 0.8, 0.75))
	m.set_shader_parameter("key_col", Vector3(1.5, 1.42, 1.3))
	m.set_shader_parameter("fill_col", Vector3(0.46, 0.5, 0.58))
	cube.material = m
	vp.add_child(cube)
	im = Image.create(Art.CELL.x * Art.COLS, Art.CELL.y * Art.PER / Art.COLS, false, Image.FORMAT_RGBA8)

func _brand(id: String) -> String:
	return hulls.get(id, Ships.card(id).brand if Ships.has(id) else id.get_slice(".", 0))

## The ship's own angle.
func _pose(id: String) -> Array:
	if PROPS.has(id):
		return PROPS[id]
	if OWN.has(id):
		return OWN[id]
	var brand := _brand(id)
	var n := 0                       # which of its maker's ships it is
	var all: Array = hulls.keys()
	for k in all:
		if k == id:
			break
		if _brand(k) == brand:
			n += 1
	var p: Array = POSES[(n + absi(brand.hash()) % POSES.size()) % POSES.size()].duplicate()
	var own := fposmod(float(all.find(id)) * 0.618, 1.0) * 2.0 - 1.0
	return [p[0] + own * 13.0, p[1] + own * 5.0, p[2] - own * 4.0, p[3]]

## The ship as one volume: {tex, size, cols, first}. The largest are built in
## pieces, laid together here.
func _volume(nm: String) -> Dictionary:
	var file := "res://assets/voxel/%s.json" % nm
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	var parts: Array = []            # [model, along, across], world units
	if d is Dictionary and d.has("hull"):
		for k in ["low", "hull", "high"]:
			for q in d.get(k, []):
				parts.append([str(q[0]), float(q[1]), float(q[2])])
	elif d is Dictionary and d.has("pieces") and not vox.has_sprite(nm):
		for k in range(int(d.pieces)):
			parts.append(["%s_%d" % [nm, k], (k - (int(d.pieces) - 1) * 0.5) * float(d.piece), 0.0])
	if nm.ends_with("_vol"):         # an asteroid
		var tx: Texture2D = load("res://assets/voxel/%s.png" % nm)
		return {"tex": tx, "size": Vector3i(144, 144, 108), "cols": tx.get_width() / 144, "first": 0}
	if nm.ends_with("_brk"):         # a broken titan
		for k in range(5):
			parts.append(["%s_%d" % [nm, k], (k - 2.0) * 288.0, 0.0])
	if parts.is_empty():
		if not vox.has_sprite(nm):
			return {}
		var s = vox.sprite(nm)
		return {"tex": s.tex, "size": Vector3i(int(s.w), int(s.h), int(s.depth)), "cols": 1 + int(s.depth), "first": 1}
	var lo := Vector2i(99999, 99999)
	var hi := -lo
	var deep := 0
	var l: Array = []
	for q in parts:
		var s = vox.sprite(q[0])
		var u: float = Voxel.VOXEL * float(s.get("fine", 1.0))
		var n := Vector2i(int(s.w), int(s.h))
		var at := Vector2i((Vector2(q[1], q[2]) / u - Vector2(n) * 0.5).round())
		l.append([Stage3D._solid(s.tex), n, int(s.depth), at])
		lo = lo.min(at)
		hi = hi.max(at + n)
		deep = maxi(deep, int(s.depth))
	var sz := hi - lo
	var cols := maxi(1, 8192 / sz.x)
	var all := Image.create(cols * sz.x, ceili(float(deep) / cols) * sz.y, false, Image.FORMAT_RGBA8)
	for e in l:
		for z in range(e[2]):
			var cut: Image = e[0].get_region(Rect2i(e[1].x * (1 + z), 0, e[1].x, e[1].y))
			all.blit_rect_mask(cut, cut, Rect2i(Vector2i.ZERO, e[1]), Vector2i(z % cols, z / cols) * sz + e[3] - lo)
	return {"tex": ImageTexture.create_from_image(all), "size": Vector3i(sz.x, sz.y, deep), "cols": cols, "first": 0}

func _show(id: String) -> bool:
	var v := _volume(id if PROPS.has(id) else str(Ships.card(id).model) if Ships.has(id) else "vx_ship_" + id)
	if v.is_empty():
		print("NO MODEL ", id)
		return false
	var p := _pose(id)
	var way := Stage3D.turned("up", deg_to_rad(p[0]), deg_to_rad(p[1]))
	var bank := way * Basis(Vector3(1, 0, 0), deg_to_rad(p[3]))
	if (bank * Vector3(0, 0, 1)).z < (way * Vector3(0, 0, 1)).z:
		bank = way * Basis(Vector3(1, 0, 0), -deg_to_rad(p[3]))
	way = Basis(Vector3(0, 0, 1), deg_to_rad(p[2])) * bank
	var n := Vector3(v.size)
	var eye := maxf(n.x, n.y) * EYE
	var far := Vector2.ZERO          # the room it takes up
	for a in range(8):
		var q := way * (Vector3(n.x * (a & 1), n.y * ((a >> 1) & 1), n.z * ((a >> 2) & 1)) - n * 0.5)
		far = far.max(Stage3D.seen(q, eye).abs())
	var m: ShaderMaterial = cube.material
	m.set_shader_parameter("atlas", v.tex)
	m.set_shader_parameter("size", v.size)
	m.set_shader_parameter("cols", v.cols)
	m.set_shader_parameter("first", v.first)
	m.set_shader_parameter("way", way)
	m.set_shader_parameter("mid", n * 0.5)
	m.set_shader_parameter("px", minf(vp.size.x * 0.5 / far.x, vp.size.y * 0.5 / far.y) * 0.99)
	m.set_shader_parameter("eye", eye)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

## Cut out what was drawn and lay it in its cell as large as it goes.
func _keep():
	var one := vp.get_texture().get_image()
	one.convert(Image.FORMAT_RGBA8)
	var u := one.get_used_rect()
	if not u.has_area():
		print("NOTHING DRAWN ", ids[i])
		return
	one = one.get_region(u)
	var k := minf((Art.CELL.x - 4.0) / u.size.x, (Art.CELL.y - 4.0) / u.size.y)
	one.resize(maxi(1, int(u.size.x * k)), maxi(1, int(u.size.y * k)), Image.INTERPOLATE_LANCZOS)
	for y in range(one.get_height()):      # no faint edges
		for x in range(one.get_width()):
			var c := one.get_pixel(x, y)
			one.set_pixel(x, y, Color(c, 1.0) if c.a >= 0.4 else Color(0, 0, 0, 0))
	var to := Vector2i(i % Art.COLS, i / Art.COLS) * Art.CELL + (Art.CELL - one.get_size()) / 2
	im.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), to)

func _process(_dt: float) -> bool:
	if vp == null:
		return true
	if wait > 0:
		wait -= 1
		if wait == 0:
			_keep()
		return false
	i += 1
	if i >= ids.size():
		im.save_png("%s/props.png" % out if PROPS.has(str(ids[0])) else "%s/ships_%d.png" % [out, sheet])
		print("saved ", sheet)
		return true
	if _show(str(ids[i])):
		wait = 2
	return false

func _finalize():
	if vox != null:
		vox.free()
