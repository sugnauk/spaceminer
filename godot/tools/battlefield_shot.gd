extends SceneTree
## Dev tool: sketches of battlefields for the war battles, with a real battle in them.
##   xvfb-run godot --path godot -s res://tools/battlefield_shot.gd -- out.png rocks|graves|storm|ring [secs] [zoom]

const Voxel := preload("res://src/art/voxel.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Energy := preload("res://src/art/energy.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Graves := preload("res://src/galaxy/deep/graves.gd")
const Haze := preload("res://src/galaxy/deep/haze.gd")

var game: Node
var frame := 0
var args: PackedStringArray
var e: Dictionary = {}
var t0 := 0.0
var things: Array = []
var chunks: Array = []
var sheet: Node2D
var flashes: Array = []
var done := 0

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _initialize():
	RenderingServer.render_loop_enabled = false      # nothing drawn until the shot: run with --fixed-fps 60
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _start():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.S.fuel = 1e6
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = 125.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 130.0, "from": si, "t": 0.0}
	e = g.gevents.open(si)
	e.siege = false
	e.field = arg(1, "rocks")
	g.gevents.join(int(e.id), "concord")
	g.S.player = e.p + Vector2(170, 120)
	g.battle.muster(e)
	e.bt.ph = 1
	e.bt.goals = {"t": 9999.0, "n": 0, "last": "", "won": 0, "lost": 0, "cur": {}}
	g.ui.visible = false
	for s in g.battle.ships(e):
		s.p = g.battle.post(e, s)
	g.zoom = float(arg(3, "0.6"))
	t0 = float(g.time)
	_field(arg(1, "rocks"))

func _sheet(shader: Shader, set_: Dictionary, r: Rect2) -> Node2D:
	var n := Node2D.new()
	n.show_behind_parent = true
	n.position = e.p
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("view_tan", tan(deg_to_rad(38.0)))
	for k in set_:
		m.set_shader_parameter(k, set_[k])
	n.material = m
	n.draw.connect(func(): n.draw_rect(r, Color.WHITE))
	return n

func _under(n: Node2D):
	game.add_child(n)
	game.move_child(n, game.vworld.layer.get_index())

func _picture(tex: Texture2D, src: Rect2, dst: Rect2) -> Node2D:
	var n := Node2D.new()
	n.show_behind_parent = true
	n.position = e.p
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(func(): n.draw_texture_rect_region(tex, dst, src))
	return n

func _field(k: String):
	var g = game
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var puff := preload("res://assets/deep/cloud_puff.webp")
	var big := Rect2(-2600, -1900, 5200, 3800)
	if k == "rocks":
		var w: Dictionary = g.S.worlds[int(e.wi)]
		var spots: Array = []
		for i in range(400):
			var p := Vector2(r.randf_range(-1500, 1500), r.randf_range(-950, 950))
			var size: float = [150.0, 120.0, 95.0, 70.0, 45.0, 30.0][mini(5, spots.size() / 4)]
			if spots.any(func(q): return (q[0] as Vector2).distance_to(p) < size + q[1] + 60.0) or p.distance_to(Vector2(170, 120)) < size + 60.0:
				continue
			spots.append([p, size])
			g.rocks.add_rock(w, e.p + p, size, int(w.rocks[r.randi() % w.rocks.size()].type) if not w.rocks.is_empty() else 0, -1, 40, int(e.wi), r, false)
			if spots.size() > 46:
				break
	elif k == "graves":
		_under(_sheet(preload("res://shaders/graves.gdshader"), {"puff": puff}, big))
		var names := ["vx_warhulk_0", "vx_warhulk_1", "vx_ww_old_p1", "vx_ww_haul_bow_p0", "vx_ww_haul_stern_p0", "vx_ww_war_bow", "vx_ww_war_stern_p1", "vx_ww_old_p0", "vx_ww_old_p2", "vx_ww_war_mid_p1", "vx_ww_fast_tail_p0", "vx_ww_haul_mid"]
		for i in range(26):
			var p := Vector2(-1500 + 500 * (i % 7) + r.randf_range(-170, 170), -800 + 520 * (i / 7) + r.randf_range(-170, 170))
			things.append({"m": names[i % names.size()], "p": p, "z": r.randf_range(-260, -110), "s": r.randf_range(1.2, 1.7), "turn": r.randf() * TAU, "roll": r.randf() * TAU})
		for i in range(150):
			chunks.append([Vector2(r.randf_range(-1500, 1500), r.randf_range(-950, 950)), r.randf_range(-160, -40), r.randi() % 2, r.randf_range(0.7, 2.0), r.randf() * TAU])
	elif k == "storm":
		var look: Dictionary = Haze.LOOK.duplicate()
		look.clear_r = 0.0
		look.puff = puff
		sheet = _sheet(preload("res://shaders/graves.gdshader"), look, big)
		_under(sheet)
		for i in range(5):
			flashes.append([Vector2(r.randf_range(-1000, 1000), r.randf_range(-650, 650)), r.randf_range(300, 560)])
	else:
		var sky: Texture2D = load("res://assets/deep/ring_sky.webp")
		var sz := sky.get_size() * 3.4
		_under(_picture(sky, Rect2(Vector2.ZERO, sky.get_size()), Rect2(-sz * 0.5, sz)))
		_under(_sheet(preload("res://shaders/ice_ring.gdshader"), {"half_lane": 430.0}, big))
		var tex: Texture2D = load("res://assets/deep/ring_lit.webp")
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/deep/ring.json"))
		var rc := Rect2(d.rect[0], d.rect[1], d.rect[2], d.rect[3])
		var ts := tex.get_size()
		for i in [-1, 0]:
			var x: float = i * rc.size.x
			_under(_picture(tex, Rect2(0, 0, ts.x, ts.y * 0.5), Rect2(x, rc.position.y - 60, rc.size.x, rc.size.y * 0.5)))
			_under(_picture(tex, Rect2(0, ts.y * 0.5, ts.x, ts.y * 0.5), Rect2(x, rc.position.y + rc.size.y * 0.5 + 60, rc.size.x, rc.size.y * 0.5)))
	if not things.is_empty() or k == "storm":
		var u := Voxel.new(g)
		u.draw_fn = func(v): _draw(v)
		_under(u)

func _draw(v):
	for i in range(3 if sheet != null else 0):
		var a: Vector2 = e.p + flashes[i][0]
		var way := Vector2.from_angle(1.1 + i * 1.9)
		Energy.bolt(v, a - way * 420.0, a + way * 420.0, v.energy(Color("#c9b6ff"), 0.12), 5 + i, 1.9, 0.0)
		Energy.bolt(v, a, a + way.rotated(0.9) * 330.0, v.energy(Color("#c9b6ff"), 0.05), 15 + i, 1.1, 0.0)
	for b in things:
		Eater.hulk(v, b, Vector3(b.p.x + e.p.x, b.p.y + e.p.y, float(b.z)), 0.0, -2.0e6 + float(b.z))
	for b in chunks:
		var a: float = b[4]
		v.put_limb("vx_wreck_chunk_%d" % b[2], Vector3(b[0].x + e.p.x, b[0].y + e.p.y, b[1]), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 3), b[3], 0.0, -1.0e6 + b[1])

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		_start()
		return false
	g.S.velocity = Vector2.ZERO
	g.S.flag_hp = g.combat.flag_max()
	var t := float(g.time) - t0
	if sheet != null:
		var a := PackedVector4Array()
		var c := PackedVector4Array()
		for i in range(24):
			if i < flashes.size():
				a.append(Vector4(flashes[i][0].x, flashes[i][0].y, -60.0, flashes[i][1]))
				c.append(Vector4(0.75, 0.7, 1.0, 5.0 if i < 3 else 2.2))
			else:
				a.append(Vector4.ZERO)
				c.append(Vector4.ZERO)
		sheet.material.set_shader_parameter("lamp", a)
		sheet.material.set_shader_parameter("lamp_col", c)
		sheet.material.set_shader_parameter("lamps", flashes.size())
	if t >= float(arg(2, "12")):
		RenderingServer.render_loop_enabled = true
		done += 1
		if done == 6:
			root.get_texture().get_image().save_png(arg(0, "/tmp/bf.png"))
			quit()
			return true
	return false
