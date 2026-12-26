extends Node2D
## The space round a planet as a picture for maps: the globe and its ring of
## dust as space draws them, every asteroid as the rock it is, stations and
## motherships as they stand. Rocks are drawn bigger than life when the map is
## far out, so you can see what they are made of. Used by the Local map
## (ui/belt_map.gd) and the flight radar (ui/minimap.gd):
##   var s = Stage.new(g, wi); add_child(s); s.show_at(size, at, k, dt)

const Voxel := preload("res://src/art/voxel.gd")
const LEAN := 0.55              # tan of the angle the rocks are seen from
const ROCK_PX := Vector2(3.6, 12.0)   # least radius on the map of a small and of a giant rock

var g
var wi := 0
var rock_list: Array            # the belt it shows (a new one after it is dug out or a new game)
var ore := -1                   # rocks without this ore step back
var small := 1.0                # rocks this much smaller (the radar)
var k := 0.0
var globe: ColorRect
var dust: ColorRect
var stones                      # the Voxel layer of rocks and stations
var seen := Rect2()
var laid_k := 0.0               # what the rocks were last laid out for
var laid_at := Vector2.INF
var laid_ore := -1
var fresh := 0.0

static func holds(r: Dictionary, o: int) -> bool:
	return int(r.type) == o or int(r.get("sec", -1)) == o

## How big a rock is drawn at zoom z: its radius in world units.
static func grown(size_: float, z: float) -> float:
	return maxf(size_, lerpf(ROCK_PX.x, ROCK_PX.y, clampf((size_ - 14.0) / 90.0, 0.0, 1.0)) * clampf(z / 0.03, 0.42, 1.0) / z)

func _init(game, planet: int):
	g = game
	wi = planet
	rock_list = g.S.worlds[wi].rocks
	var c: Vector2 = g.rocks.ring(wi).c
	var pv = g.planet_view
	dust = ColorRect.new()
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dust.material = pv.ring_rect.material.duplicate()
	dust.material.set_shader_parameter("sy", 1.0)
	dust.size = pv.ring_rect.size
	dust.position = c - dust.size * 0.5
	dust.modulate = Color(1.0, 1.0, 1.0, 0.8)
	add_child(dust)
	globe = ColorRect.new()
	globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	globe.material = pv.planet_rect.material
	globe.size = pv.planet_rect.size
	globe.position = c - globe.size * 0.5
	add_child(globe)
	stones = Voxel.new(null)
	stones.show_behind_parent = false
	stones.material = g.vworld.layer.material.duplicate()
	stones.share_tints(g.vworld.layer)
	stones.material.set_shader_parameter("sun_power", 1.7)
	stones.material.set_shader_parameter("light_count", 0)
	stones.view_tan = LEAN
	stones.draw_fn = _lay
	add_child(stones)

## Shows the world point at in the middle of a box, k pixels a world unit. The
## rocks are laid out again only when the zoom or the view has moved on.
func show_at(box: Vector2, at: Vector2, z: float, dt: float):
	k = z
	position = box * 0.5 - at * k
	scale = Vector2(k, k)
	seen = Rect2(at - box * 0.5 / k, box / k)
	fresh += dt
	if absf(k - laid_k) > laid_k * 0.06 or at.distance_to(laid_at) * k > minf(160.0, box.x * 0.3) or ore != laid_ore or fresh > 2.0:
		laid_k = k
		laid_at = at
		laid_ore = ore
		fresh = 0.0
		stones.queue_redraw()

func _lay(v):
	var vw = g.vworld
	var see := seen.grow(minf(260.0, seen.size.x * k * 0.5) / k)      # and some round it, to slide into
	for r in g.S.worlds[wi].rocks:
		if not see.has_point(r.p):
			continue
		var kk: int = vw.variant(r)
		var vd: Dictionary = vw.volume(kk)
		var fit: Array = vw.rock_fit(float(r.size), vd, true)
		var tex = vw.rock_tex(kk, fit[0], fit[1])
		if tex == null:
			continue
		var big := grown(float(r.size), k) * small / float(r.size) if k < 0.3 else 1.0
		var lit := ore >= 0 and holds(r, ore)
		if ore >= 0 and not lit:
			big *= 0.5              # the rest step back
		var tint := Color(float(r.type) / 255.0, float(maxi(0, int(r.get("sec", -1)))) / 255.0, 0.16 if lit else 0.0, 1.0)
		v.put_tex(tex, r.p, float(r.spin), float(fit[2]) / Voxel.VOXEL * big, tint, float(vd.top_max) * float(fit[1]) + 1.0, 0.0, null, -float(fit[0]))
	if k > 0.02:
		_stations(v)

## The great station, motherships and your base, at their size.
func _stations(v):
	var was: Rect2 = g.drawer.view
	g.drawer.view = seen
	if g.vworld.has_station() and wi == g.base.base_wi():
		g.vworld.draw_station(v, g.S.worlds[wi])
	for m in g.mothers.here(wi):
		g.mothers._draw(v, m, m.p)
	if g.fermata.here(wi):
		g.fermata._draw(v, g.fermata.pos())
	if g.casino.space.here(wi):
		g.casino.space._draw(v)
	for m in g.yards.here(wi):
		g.yards._draw(v, m)
	for m in g.dens.here(wi):
		if g.dens.found(str(m.id)):         # a criminal base shows once you know of it
			g.dens._draw(v, m)
	if wi == int(g.S.current):
		for gt in g.gates.here_list():
			v.put("vx_gate_frame", gt.p, (gt.dir as Vector2).angle(), g.gates.MODEL_SCALE)
			v.put("vx_gate_ring", gt.p, 0.0, g.gates.MODEL_SCALE)
	g.exchange.draw_voxel(v, wi)
	g.drawer.view = was
	v.lights.clear()
