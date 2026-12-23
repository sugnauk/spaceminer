extends Node
## The holograms of the adverts (adverts.gd show()): something you can buy,
## turning in the air as a live voxel model made of light. One of these hangs
## on a voxel layer and keeps a few projectors; each draws its model into a
## small picture (holo_ship.gd Rig), turns that to light (holo_hull.gdshader)
## and the layer puts the result in the scene in its proper place.

const Ship := preload("res://src/stations/holo_ship.gd")
const MOST := 4                  # live at once; a fifth takes the one unseen longest
const PX := Vector2i(400, 310)
const FRAME := 1.0 / 24.0

class Projector extends SubViewport:
	var rig
	var pic := TextureRect.new()
	var key := ""
	var seen := 0                # process frame it was last asked for
	var next := 0.0

	func _init(g):
		transparent_bg = true
		disable_3d = true
		size = PX
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		rig = Ship.Rig.new(g, PX)
		rig.tilt = 0.9
		add_child(rig)
		pic.texture = rig.get_texture()
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(pic)

	func load_up(k: String, model: String, col: Color):
		key = k
		next = -1.0
		rig.yaw = 0.0
		rig.show_model(model)
		pic.material = Ship.Kit.ink_material(col.lerp(Color.WHITE, 0.15), 0.62, 0.42)

	func step(t: float, yaw: float):
		seen = Engine.get_process_frames()
		if t >= next or next < 0.0 or next - t > 1.0:
			next = t + FRAME
			rig.yaw = yaw
			rig.vox.queue_redraw()
			rig.render_target_update_mode = SubViewport.UPDATE_ONCE
			render_target_update_mode = SubViewport.UPDATE_ONCE

var lamps: Array = []

## The model, `wide` across with its middle `up` over pos, on the layer v.
static func draw(v, model: String, pos: Vector2, up: float, wide: float, col: Color, order: float, t: float):
	if DisplayServer.get_name() == "headless" or not v.is_inside_tree():
		return
	var me = v.get_node_or_null("AdHolo")
	if me == null:
		me = new()
		me.name = "AdHolo"
		v.add_child(me)
	var p = me.projector(model, col)
	if p == null:
		return
	var turn: float = t * 0.5
	p.step(t, turn)
	var k: float = wide / maxf(p.rig.dim.x, p.rig.dim.y)
	var box: Vector2 = Vector2(PX) / p.rig.fit * k
	var mid := pos - Vector2(0, up * float(v.view_tan))
	v.put_picture(p.get_texture(), Rect2(mid - box * 0.5, box), Rect2(Vector2.ZERO, Vector2(PX)), order)

func projector(model: String, col: Color) -> Projector:
	var k := model + col.to_html()
	var old: Projector = null
	for p in lamps:
		if p.key == k:
			return p
		if old == null or p.seen < old.seen:
			old = p
	if lamps.size() < MOST:
		old = Projector.new(load("res://src/art/adverts.gd").g)
		add_child(old)
		lamps.append(old)
	elif old.seen >= Engine.get_process_frames() - 1:
		return null                  # all in sight: this one stays dark
	old.load_up(k, model, col)
	return old
