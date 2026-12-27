extends SceneTree
## Dev tool: a duel boss's body (src/onfoot/duels/) in any of its poses, from
## several sides, with you beside it for scale. Run under xvfb-run:
##   godot --path godot -s res://tools/duel_sheet.gd -- out.png [pose,pose...|all] [turns 1-8] [zoom] [heat 0-2] [boss]
const Voxel = preload("res://src/art/voxel.gd")
const Body = preload("res://src/onfoot/duels/tinman_body.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const TILT := 55.0
var frame := 0
var out := "/tmp/duel.png"
var poses: Array = ["rest"]
var turns := 4
var zoom := 4.0
var heat := 0
var key := "tinman"
var men: Array = []            # one fighter.gd body a cell, so its cloth can settle
var vp: SubViewport
var layer
var cell := Vector2(130, 130)

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 5: key = a[5]
	var script = load("res://src/onfoot/duels/%s.gd" % key)
	var all: Dictionary = script.POSES
	if a.size() > 0: out = a[0]
	if a.size() > 1: poses = all.keys() if a[1] == "all" else Array(a[1].split(","))
	if a.size() > 2: turns = int(a[2])
	if a.size() > 3: zoom = float(a[3])
	if a.size() > 4: heat = int(a[4])
	vp = SubViewport.new()
	vp.size = Vector2i(Vector2(cell.x * turns, cell.y * poses.size()) * zoom)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color("#45413e")
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(TILT))
	var sy := cos(deg_to_rad(TILT))
	layer.scale = Vector2(zoom, zoom * sy)
	if key != "tinman":
		for j in range(poses.size()):
			for i in range(turns):
				var m = script.new(Stub.new())
				m.shown = poses[j]
				m.d.at = Vector2((i + 0.5) * cell.x, (j + 0.84) * cell.y / sy)
				m.d.yaw = PI * 0.5 - 0.5 + TAU * i / turns
				m.d.phase = heat
				for k in range(90):
					m._pose(0.033)
				men.append(m)
	layer.draw_fn = _men if key != "tinman" else func(v):
		for j in range(poses.size()):
			for i in range(turns):
				var p := Vector2((i + 0.5) * cell.x, (j + 0.84) * cell.y / sy)
				var q := Body.mix(Body.REST, all.get(poses[j], {}), 1.0)
				var yaw := PI * 0.5 - 0.5 + TAU * i / turns
				var o := Body.rig(Vector3(p.x, p.y, 0), yaw, q, Body.home(p, yaw, q, 0.0))
				o.merge({"heat": heat, "order": p.y, "toes": [yaw - 0.2, yaw + 0.2], "glow": 0.3 + 0.35 * heat})
				Body.draw(v, o)
				v.add_light(p + Vector2(30, 50), 70.0, 170.0, Color(1, 0.96, 0.9), 0.9)
				if i == 0:
					v.put("vx_vh_gunner", p + Vector2(-46, 6), PI * 0.4, 1.0, Color(0, 0, 0, 1), 0.0, p.y + 6.0)
	vp.add_child(layer)

## As much of duel.gd as a body needs to stand still.
class Stub:
	var s := self
	var t := 0.0
	var at := Vector2.ZERO
	var yaw := 0.0
	var phase := 0
	var mv := ""
	var mt := 0.0
	var opened := {}
	var glance := false
	var box := Rect2(-9999, -9999, 10, 10)
	var ph := "off"
	var e := {}
	var solids: Array = []
	var bullets: Array = []
	func visible_at(_p, _r) -> bool:
		return true
	func glows() -> Dictionary:
		return {}
	func aim_of(_id) -> Dictionary:
		return {}

func _men(v):
	for i in range(men.size()):
		var m = men[i]
		var p: Vector2 = m.d.at
		m.draw(v)
		v.add_light(p + Vector2(30, 50), 70.0, 170.0, Color(1, 0.96, 0.9), 0.9)
		if i % turns == 0:
			v.put("vx_vh_gunner", p + Vector2(-46, 6), PI * 0.4, 1.0, Color(0, 0, 0, 1), 0.0, p.y + 6.0)

func _process(_dt: float) -> bool:
	frame += 1
	layer.queue_redraw()
	if frame == 8:
		vp.get_texture().get_image().save_png(out)
		quit()
	return false
