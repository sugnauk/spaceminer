extends RefCounted
## A picture of the real place you are walking, taken from above by the
## game's own voxel renderer: floors, shops, houses, trams, parked ships. The
## Area map lies over it, so what is on the map is what stands there.
##
## It is taken in pieces, one a frame, first all of it from far off and then,
## as you zoom in, what is in view from closer; pieces long out of view are let
## go. photo.draw(ci, board) draws what there is and asks for the rest.
##
## Open ground (planet sites, cities) is laid first, a square at a time, from
## the scene's own terrain (planets/terrain.gd).
##
## Each kind of scene says what stands in it (_floor and _things). People are
## left out: they move, the picture doesn't.

const Voxel := preload("res://src/art/voxel.gd")
const PIECE := 640              # pixels a side
const KEEP := 40                # pieces held at once
const NOWHERE := Vector2(-1e6, -1e6)

var g
var n: Node                     # the scene
var fl := 0                     # its floor (stations of several decks)
var kind := ""                  # area_map.gd kind_of()
var rect: Rect2                 # what the picture covers, world units
var sy := 0.75                  # the scene's own camera: squash and view angle
var vt := 0.9
var base := 0.1                 # pixels a world unit at the widest level
var pieces := {}                # Vector3i(level, x, y) -> {baked, ready, used}
var want: Array = []
var busy = null
var frame := 0
var last := -99
var hold: Node2D
var plots := {}                 # Vector2i -> {gen, baked, state, at}: squares of open ground
var plot_k := 0.0               # and the scale they are taken at
const PLOT_PX := 14e6           # pixels all of them may take up
const PLOTS_AT_ONCE := 4

func _init(game, node: Node, kind_: String, floor_i: int, r: Rect2):
	g = game
	n = node
	kind = kind_
	fl = floor_i
	sy = n.world.scale.y / maxf(n.world.scale.x, 0.001)
	vt = float(n.vox.view_tan)
	if vt <= 0.0:
		vt = tan(acos(clampf(sy, 0.05, 1.0)))
	rect = r.grow_individual(40.0, 190.0, 40.0, 40.0)
	base = minf(0.5, 1500.0 / maxf(rect.size.x, rect.size.y * sy))
	hold = Node2D.new()
	hold.name = "MapPhoto"
	hold.visible = false
	n.add_child(hold)

## Can this scene be photographed at all?
static func can(g_, node, k: String) -> bool:
	return not g_.smoke and node != null and k in ["exchange", "deck", "hangar", "home", "derelict", "sales_hall", "surface"] and node.get("world") is Node2D and node.get("vox") is Node2D

func alive() -> bool:
	return n != null and is_instance_valid(n) and is_instance_valid(hold)

func _side(lv: int) -> Vector2:
	var k := base * pow(2.0, lv)
	return Vector2(PIECE / k, PIECE / (k * sy))

func draw(ci: CanvasItem, b, tone := Color.WHITE):
	if not alive():
		return
	frame += 1
	want.clear()
	var see: Rect2 = b.seen().intersection(rect)
	if kind == "surface":
		_draw_plots(ci, b, see, tone)
	var lv := clampi(ceili(log(b.k * _dense(ci) / base) / log(2.0) - 0.35), 0, b.lv_top)
	for l in range(lv + 1):
		if l > 0 and l < lv and _all(lv, see):
			continue
		var s := _side(l)
		var a := ((see.position - rect.position) / s).floor()
		var e := ((see.end - rect.position) / s).floor()
		for y in range(maxi(0, int(a.y)), int(e.y) + 1):
			for x in range(maxi(0, int(a.x)), int(e.x) + 1):
				var key := Vector3i(l, x, y)
				var pc = pieces.get(key)
				if pc == null:
					if l == 0 or l == lv:
						want.append(key)
					continue
				pc.used = frame
				if pc.ready:
					var r := _area(key)
					ci.draw_texture_rect(pc.baked.vp.get_texture(), Rect2(b.px(r.position), r.size * Vector2(b.k, b.k * sy)), false, tone)
	_tend(b)

## The ground, north to south: what stands up out of a square covers the one
## behind it.
func _draw_plots(ci: CanvasItem, b, see: Rect2, tone: Color):
	var tr = n.terrain
	var s: float = tr.core_rect(Vector2i.ZERO).size.x
	if plot_k <= 0.0:
		plot_k = clampf(sqrt(PLOT_PX / (rect.size.x * rect.size.y * sy)), 0.08, 0.75)
	var a := (see.position / s).floor()
	var e := (see.end / s).ceil()
	var at_work := 0
	for c in plots:
		var pl: Dictionary = plots[c]
		var ready: bool = Engine.get_frames_drawn() - int(pl.at) >= 2
		if int(pl.state) == 0:
			at_work += 1
			if ready:
				_bake_plot(c, pl)
		elif int(pl.state) == 1:
			at_work += 1
			if ready:
				pl.state = 2
				pl.gen.gen.queue_free()
				pl.baked.vox.queue_free()
				pl.erase("gen")
	var next = null
	var near := INF
	for y in range(maxi(0, int(a.y)), mini(tr.rows, int(e.y) + 1)):
		for x in range(maxi(0, int(a.x)), mini(tr.cols, int(e.x) + 1)):
			var c := Vector2i(x, y)
			var pl = plots.get(c)
			if pl == null:
				var d: float = tr.core_rect(c).get_center().distance_squared_to(see.get_center())
				if d < near:
					near = d
					next = c
			elif int(pl.state) == 2:
				var r: Rect2 = pl.baked.rect
				ci.draw_texture_rect(pl.baked.vp.get_texture(), Rect2(b.px(r.position), r.size * Vector2(b.k, b.k * sy)), false, tone)
	if next != null and at_work < (PLOTS_AT_ONCE if b.pace == 0 else 1):
		var ch: Dictionary = tr._make(next)
		plots[next] = {"gen": ch, "state": 0, "at": Engine.get_frames_drawn()}

func _bake_plot(c: Vector2i, pl: Dictionary):
	var tr = n.terrain
	var ch: Dictionary = {"c": c, "gen": pl.gen.gen, "centre": pl.gen.centre}
	pl.baked = tr.picture(ch, hold, Vector2(plot_k, plot_k * sy), vt)
	pl.state = 1
	pl.at = Engine.get_frames_drawn()

func _dense(ci: CanvasItem) -> float:
	return maxf(0.25, ci.get_viewport().get_final_transform().get_scale().x) if ci.is_inside_tree() else 1.0

func _all(l: int, see: Rect2) -> bool:
	var s := _side(l)
	var a := ((see.position - rect.position) / s).floor()
	var e := ((see.end - rect.position) / s).floor()
	for y in range(maxi(0, int(a.y)), int(e.y) + 1):
		for x in range(maxi(0, int(a.x)), int(e.x) + 1):
			var pc = pieces.get(Vector3i(l, x, y))
			if pc == null or not pc.ready:
				return false
	return true

func _area(key: Vector3i) -> Rect2:
	var s := _side(key.x)
	return Rect2(rect.position + Vector2(key.y, key.z) * s, s)

## The share of the first, widest picture that is there (0 to 1).
func done() -> float:
	var s := _side(0)
	var all := ceili(rect.size.x / s.x) * ceili(rect.size.y / s.y)
	var got := 0
	if kind == "surface":
		return 0.0                  # the plan stays under it: squares come one by one
	for key in pieces:
		if key.x == 0 and pieces[key].ready:
			got += 1
	return float(got) / maxf(1.0, all)

func _tend(b):
	if busy != null:
		var pc: Dictionary = pieces[busy]
		if Engine.get_frames_drawn() - int(pc.at) >= 2:
			pc.ready = true
			pc.baked.vox.queue_free()          # taken: only the picture stays
			busy = null
		return
	if want.is_empty() or frame - last < b.pace:
		return
	busy = want[0]
	last = frame
	var r := _area(busy)
	var k := base * pow(2.0, busy.x)
	var pic = Voxel.Baked.new(n.vox, r, func(v): _paint(v, r))
	pic.calm = true
	pic.tune = _tune
	hold.add_child(pic)
	var fine: float = maxf(0.25, pic.get_viewport().get_final_transform().get_scale().x)
	pic.bake(Vector2(k, k * sy) / fine, vt)
	pieces[busy] = {"baked": pic, "ready": false, "used": frame, "at": Engine.get_frames_drawn()}
	if pieces.size() > KEEP:
		var old = null
		for key in pieces:
			if key.x > 0 and pieces[key].ready and (old == null or pieces[key].used < pieces[old].used):
				old = key
		if old != null and pieces[old].used < frame:
			pieces[old].baked.queue_free()
			pieces.erase(old)

## The map is read, not lived in: a little more light than the place itself.
func _tune(m: ShaderMaterial):
	m.set_shader_parameter("sun_power", float(m.get_shader_parameter("sun_power")) * 1.25)
	m.set_shader_parameter("room_lights", false)

func close():
	if is_instance_valid(hold):
		hold.queue_free()
	for c in plots:
		if plots[c].has("gen") and is_instance_valid(plots[c].gen.gen):
			plots[c].gen.gen.queue_free()
	plots.clear()
	pieces.clear()

# --------------------------------------------------------- what stands there

func _paint(v, r: Rect2):
	if not alive():
		return
	# the scene draws what its view takes in: lend it this piece's
	var keep := {"view_rect": n.view_rect}
	n.view_rect = Rect2(r.position - Vector2(60, 60), r.size + Vector2(120, 420))
	for q in ["npcs", "enemies", "drops", "bullets", "bots", "hostages", "allies", "survivors"]:
		if n.get(q) is Array:
			keep[q] = n.get(q)
			n.set(q, [])
	var was: Vector2 = n.player.p
	n.player.p = NOWHERE
	_floor(v, r)
	v.lights.clear()
	_things(v, r)
	v.lights.clear()                # a few pieces lit by lamps, the rest not, would show
	n.player.p = was
	for q in keep:
		n.set(q, keep[q])

func _floor(v, r: Rect2):
	match kind:
		"exchange", "deck":
			if n.has_method("_near"):
				n.draw_statics_chunk(v, fl, Rect2(r.position - Vector2(0, 40), r.size + Vector2(0, 80)))
			else:
				n.draw_statics_chunk(v, fl, r)
		"home":
			for rm in n.rooms:
				n.draw_statics(v, rm)
			n.draw_walls(v)
			n.draw_wood_walls(v)
		"sales_hall":
			for ch in n.tile_chunks:
				if (ch.rect as Rect2).intersects(r):
					n._draw_tiles(v, ch)
		"hangar", "derelict":
			n.draw_statics(v)

func _things(v, r: Rect2):
	match kind:
		"exchange", "deck":
			var near: Array = n._near(1, n.view_rect, fl) if n.has_method("_near") else n.props[fl]
			for pr in near:
				v.put(pr[0], pr[1], pr[2], 1.0, n.tint(pr[3]), pr[4], pr[5])
			if n.get("shop_signs") != null and int(n.fl) == fl:
				n.shop_signs.draw(v, 0.0, true)
			if int(n.fl) == fl and n.has_method("draw_more"):
				n.draw_more(v)
		"surface":
			for pr in n._props_near():
				v.put(pr[0], pr[1], pr[2], pr[3], Color(float(pr[4]) / 255.0, 0, 0, 1), n.ground_lift(pr[1]) + (float(pr[7]) if pr.size() > 7 else 0.0), pr[6] if pr.size() > 6 else pr[1].y)
			if n.depth != null:
				n.depth.draw(v)
			n.flora.draw(v)
		_:
			n.draw_room(v)
