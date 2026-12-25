extends RefCounted
## v0.191 whole ships until you walk aboard. A parked ship that has a
## walkable deck (ship_layout.gd) shows as its complete voxel hull while you
## are away from it; walk up to it (or stand aboard) and the hull opens over
## the deck, sliced from the top down: the deck shows inside the real hull,
## walled by the ship's own plating (a band round the deck raised to wall
## height in the hull's colours), and the rest of the hull (nose, wings,
## nacelles, engine pods) stays whole around you as you walk the rooms.
## Walk away and it closes up again.
##
## The cut hull draws on a layer of its own (a second Voxel node, between
## the baked floors and the live layer) whose material opens the hull over
## the deck (shaders/voxel.gdshader hole_rect, wall_z, door_rect for the
## ramp), so the baked deck floor shows through it and the fittings, crew
## and you draw over it. The slice is the draw's tint (Voxel.cut()).
##
## Used by the station hangars (hangar.gd) and the base's hangar gallery
## (home_base.gd); both call step() every frame and draw the whole hull
## themselves while whole() is true.

const Voxel := preload("res://src/art/voxel.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Noses := preload("res://src/stations/ship_noses.gd")
## Tiles from the deck's edge at which the hull opens up.
const NEAR := 3.0
## World units above the hull's base that the wall round the deck stands:
## a little over the old deck walls (13 voxels).
const CUT_Z := 24.0
## Tiles of the deck, in from the ramp, kept clear of the hull's stern wall.
const RAMP_IN := 3.5
## Reveal speed (whole -> open per second).
const SPEED := 2.4
## Rects a deck in the hull's own shape may take (holes in the shader).
const HOLES := 14

var live                         # the scene's live Voxel layer
var layer                        # the cut hull's own Voxel layer
var parts                        # the folded wings of a hull that has them, and its other parts
var winged := false
var skin = null                  # your own hull: draws it with the holes in it (ship_parts.gd _skin)
var fold := 1.0                  # its wings: 1 folded, 0 spread (on show)
var shade: Node2D                # shadows on the deck, under that layer
var ship = null                  # whose deck it is (ship_layout.gd)
var shade_sig := ""
var k := 0.0                     # 0 whole, 1 cut open to the deck
var model := ""
var p := Vector2.ZERO
var ang := -PI * 0.5
var scale := 1.0
var lift := 0.0
var tint := Color(0, 0, 0, 1)
var order := 0.0
var landed := true               # false in space: the landing gear is folded away
var deck := Rect2()              # the walkable deck (world)
var maps: Array = []             # [the hall's light map, the same with your cabin's own lights]
var inside := false              # the live layer wears the second
var wall_z := 0.0                # the deck's wall height in model voxels
var wall_w := 3                  # and its thickness: the same on a finer model
var hole := Vector4.ZERO         # the deck in the model's texels (x0, y0, x1, y1)
var hole2 := Vector4.ZERO        # the same for the narrower bridge ahead of the rooms
var bow_x := 1e6                 # where a big ship's bow starts, ahead of the bridge
var stern_x := -1.0               # where the stern starts, aft of the deck (texel x)
var holes := PackedVector4Array()   # a deck in the hull's own shape: a rect a room
var fore := Vector4.ZERO         # the nose ahead of the screens (ship_noses.gd)
var fore_w := Vector2.ZERO       # how much it narrows, and the thickness of its side
var door := Vector4.ZERO         # the ramp: a gap in the wall

func _init(live_vox, parent: Node):
	live = live_vox
	layer = live.get_script().new(null)
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.show_behind_parent = live.show_behind_parent
	layer.draw_fn = _draw_layer
	layer.visible = false
	parent.add_child(layer)
	parent.move_child(layer, live.get_index())
	shade = Node2D.new()
	shade.visible = false
	shade.show_behind_parent = live.show_behind_parent
	shade.draw.connect(_draw_shade)
	parent.add_child(shade)
	parent.move_child(shade, layer.get_index())
	parts = live.get_script().new(null)
	parts.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parts.show_behind_parent = live.show_behind_parent
	parts.draw_fn = _draw_parts
	parts.visible = false
	parent.add_child(parts)
	restyle()

## Take the live layer's look (sun, palette, tints, light map); again each
## time the hull starts to open, so it follows the scene's relights.
func restyle():
	layer.material = live.material.duplicate()
	layer.lots = live.lots
	parts.lots = live.lots
	parts.material = live.material.duplicate()
	layer.material.set_shader_parameter("hole_on", true)
	layer.material.set_shader_parameter("hole_rect", hole)
	layer.material.set_shader_parameter("hole_rect2", hole2)
	layer.material.set_shader_parameter("stern_x", stern_x)
	layer.material.set_shader_parameter("bow_x", bow_x)
	layer.material.set_shader_parameter("door_rect", door)
	_set_holes()
	_set_nose()
	layer.material.set_shader_parameter("wall_z", wall_z)
	layer.material.set_shader_parameter("wall_w", wall_w)

## The hull standing over a deck: model at p, turned ang, drawn at scale and
## lift with tint (paint and engine state), and the deck it holds.
func set_hull(m: String, at: Vector2, a: float, sc: float, z: float, col: Color, on, ord := -1.0):
	ship = on
	shade_sig = ""
	model = m
	p = at
	ang = a
	scale = sc
	lift = z
	tint = col
	order = ord if ord >= 0.0 else at.y
	if ship == null:
		deck = Rect2()
		return
	ship.hull_walls = false
	deck = Rect2(ship.o, Vector2(ship.cols * ship.T, ship.deck * ship.T))
	var s = live.sprite(m)
	winged = s != null and Parts.has_wings(live, m)
	if s == null:
		return
	if winged:                       # wings laid back lie under the hull, wings folded up stand beside it
		var back: bool = Parts.works(live, m).any(func(q): return float(q.get("stow", 0.0)) > 0.0)
		var host: Node = layer.get_parent()
		host.move_child(parts, live.get_index())
		if back:
			host.move_child(parts, shade.get_index())
	var u := Voxel.VOXEL * scale * float(s.get("fine", 1.0))
	wall_z = maxf(2.0, roundf((CUT_Z - lift) / u))
	layer.material.set_shader_parameter("wall_z", wall_z)
	wall_w = maxi(3, roundi(3.0 / float(s.get("fine", 1.0))))
	layer.material.set_shader_parameter("wall_w", wall_w)
	# the deck in the model's own texels: the hollow the deck shows through,
	# its wall just outside the deck's edge; the ramp a gap in the stern wall
	# two rects: the rooms at their full width, and the narrower bridge. The
	# nose ahead of it, where nobody walks, stays whole in front of the helm.
	var fwd: int = ship.last_row("bridge") + 1
	var nose: int = ship.last_row("nose") + 1
	var ins: int = int(ship.rows[0][0])
	var r0 := fwd if ins > 0 else nose
	hole = texels(Rect2(ship.tile(0, r0), Vector2(ship.cols, ship.deck - r0) * ship.T).grow(u * float(wall_w)), s, u)
	# the stern and its bells would tower over the deck ahead of them: they
	# are cut down to the wall's height all the way aft
	stern_x = hole.x + float(wall_w)
	layer.material.set_shader_parameter("stern_x", stern_x)
	hole.x = 0.0
	hole2 = texels(Rect2(ship.tile(ins, nose), Vector2(ship.cols - ins * 2, fwd - nose) * ship.T).grow(u * float(wall_w)), s, u) if ins > 0 else hole
	# a big ship's bow is as tall: it goes the same way, or its guns are left
	# hanging over the bridge (a smaller one's nose is worth seeing)
	bow_x = 1e6
	if ShipLayout.size_rank(ship.cls) >= 2 and ins > 0:
		bow_x = hole2.z - float(wall_w)
		hole2.z = float(s.w)
	layer.material.set_shader_parameter("bow_x", bow_x)
	layer.material.set_shader_parameter("hole_rect2", hole2)
	# (it reaches RAMP_IN tiles into the deck: some sterns end short of its edge)
	var ramp := Rect2(ship.tile(ship.ramp_c0, ship.deck - RAMP_IN), Vector2((ship.ramp_c1 - ship.ramp_c0 + 1) * ship.T, (RAMP_IN + 2.5) * ship.T))
	door = texels(ramp, s, u)
	holes.clear()
	if ship.shaped:
		var r1 := 0                     # (the nose too: its own glass stands there)
		for r in range(1, ship.deck + 1):
			if r == ship.deck or int(ship.rows[r][0]) != int(ship.rows[r1][0]) or int(ship.rows[r][1]) != int(ship.rows[r1][1]):
				var c0 := int(ship.rows[r1][0])
				holes.append(texels(Rect2(ship.tile(c0, r1), Vector2(int(ship.rows[r1][1]) + 1 - c0, r - r1) * ship.T).grow(u * float(wall_w)), s, u))
				r1 = r
		var aft: float = holes[-1].x
		if ship.drawn.has("helm") and not ship.nose_in():      # a cockpit beside the rooms ahead of it
			var hs: Array = ship.bridge_span()
			holes.append(texels(Rect2(ship.tile(hs[0], ship.hb - 2), Vector2(int(hs[1]) + 1 - int(hs[0]), 2) * ship.T).grow(u * float(wall_w)), s, u))
		# what is left of the tail is cut down to the wall's height, but for
		# engines further out than any room: they stand over nothing
		stern_x = aft + float(wall_w)
		# (`tail` for one with fins there: they go, not down to stumps)
		var tail := float(ShipLayout.GROWN.get(ship.hull, {}).get("tail", 99.0)) * ShipLayout.T / u
		holes.append(Vector4(0.0, maxf(hole.y, roundf(float(s.h) * 0.5 - tail)), stern_x, minf(hole.w, roundf(float(s.h) * 0.5 + tail))))
		layer.material.set_shader_parameter("stern_x", stern_x)
		door.x = 0.0                    # the way out runs through the tail
		if ship.drawn.get("bow", false):
			hole.z = float(s.w)         # round the bridge and the nose as well: left whole, a thin bow hangs in the air in pieces
		# (a ring round the rooms would stand in front of them)
		var wide: float = roundf(float(ShipLayout.GROWN.get(ship.hull, {}).get("wide", 0.0)) * ShipLayout.T / u)
		hole.y -= wide
		hole.w += wide
	_set_holes()
	var open: Rect2 = Noses.hole(ship)
	fore = texels(open, s, u) if open.has_area() else Vector4.ZERO
	if open.has_area():
		var w: Array = Noses.of(ship).w
		fore_w = Vector2((float(w[0]) - float(w[1])) * ShipLayout.T / u, 0.0 if Noses.of(ship).get("glass", false) else maxf(1.0, roundf(0.3 * ShipLayout.T / u)))
	_set_nose()
	layer.material.set_shader_parameter("hole_rect", hole)
	layer.material.set_shader_parameter("door_rect", door)

func _set_nose():
	layer.material.set_shader_parameter("nose_rect", fore)
	layer.material.set_shader_parameter("nose_w", fore_w)

func _set_holes():
	var all := holes.duplicate()
	all.resize(HOLES)
	layer.material.set_shader_parameter("holes", all)
	layer.material.set_shader_parameter("holes_n", mini(holes.size(), HOLES))

## A world rect in the model's data map texels (x0, y0, x1, y1).
func texels(d: Rect2, s, u: float) -> Vector4:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in [d.position, Vector2(d.end.x, d.position.y), d.end, Vector2(d.position.x, d.end.y)]:
		var q: Vector2 = (c - p).rotated(-ang) / u + Vector2(float(s.w), float(s.h)) * 0.5
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return Vector4(roundf(lo.x), roundf(lo.y), roundf(hi.x), roundf(hi.y))
	layer.material.set_shader_parameter("door_rect", door)

## The hall's light and the light aboard are two maps (ship_layout.gd light()):
## the live layer takes the cabin's once the hull is open over the deck, so
## the fittings and whoever stands among them are lit by the ship's own lamps,
## and a closed hull never shows them on its back.
func light(hall, cabin):
	maps = [hall, cabin]
	maps[1 if inside else 0].apply(live.material)

## Whether a point is close enough to the deck for the hull to open.
func near(at: Vector2) -> bool:
	return deck.size.x > 0.0 and deck.grow(NEAR * ShipLayout.T).has_point(at)

## Draw the hull whole (the scene's own drawing) rather than cut open.
func whole() -> bool:
	return k <= 0.0

## Ease toward open (or whole) and keep the layer in step with the live
## layer's camera, see-through walls and lights.
func step(dt: float, open: bool):
	if k <= 0.0 and open:
		restyle()
	k = move_toward(k, 1.0 if open else 0.0, dt * SPEED) if dt > 0.0 else (1.0 if open else 0.0)
	if not maps.is_empty() and inside != (k > 0.5 and model != ""):
		inside = not inside
		maps[1 if inside else 0].apply(live.material)
	layer.visible = k > 0.0 and model != ""
	shade.visible = layer.visible and ship != null and k > 0.5
	shade.modulate.a = clampf(k * 2.0 - 1.0, 0.0, 1.0)
	if shade.visible and shade_sig != "%s%d" % [ship.crate_sig, ship.crate_props.size()]:
		shade_sig = "%s%d" % [ship.crate_sig, ship.crate_props.size()]
		shade.queue_redraw()         # the hold's freight changed
	parts.visible = layer.visible and winged
	if parts.visible:
		parts.view_tan = live.view_tan
		parts.xray_k = live.xray_k
		parts.xray_p = live.xray_p
		parts.queue_redraw()
	if layer.visible:
		layer.view_tan = live.view_tan
		layer.xray_k = live.xray_k
		layer.xray_p = live.xray_p
		layer.queue_redraw()

## The slice over the deck as a share of the model's depth: from the top
## down to the deck as it opens (the wall round it stays).
func slice() -> float:
	var e := k * k * (3.0 - 2.0 * k)
	return lerpf(1.0, 0.002, e)

func _draw_shade():
	if ship == null:
		return
	var b: Array = ship.shadows(live)
	if not (b[2] as PackedInt32Array).is_empty():
		RenderingServer.canvas_item_add_triangle_array(shade.get_canvas_item(), b[2], b[0], b[1])

## Whether the hull is drawn in one piece, wings and all: walked in space
## with a deck that sits inside her outline.
func shell() -> bool:
	return ship != null and fold <= 0.0 and (ship.shaped or ShipLayout.GROWN.has(ship.hull))

func _draw_parts(v):
	for l in live.lights:
		v.add_light(l[0], l[1], l[2], l[3], l[4])
	# (wings laid back under the hull swing out again as it opens, or they'd lie on the deck)
	var laid := Parts.works(v, model).any(func(q): return str(q.get("move", "")) == "wing" and absf(float(q.get("stow", 0.0))) > 0.0)
	var f := fold * (1.0 - smoothstep(0.0, 0.6, k)) if laid else fold
	if not laid and ship != null and ship.shaped:       # folded wings straighten up against the open rooms
		f *= lerpf(1.0, 0.91, smoothstep(0.0, 0.6, k))
	var st: Dictionary = Parts.state(f)
	st["open"] = smoothstep(0.3, 0.7, k)
	st["whole"] = shell()
	Parts.put_parts(v, model, p, ang, scale, tint, lift, order, st, deck if k > 0.3 else Rect2())

func _draw_layer(v):
	for l in live.lights:
		v.add_light(l[0], l[1], l[2], l[3], l[4])
	# on its landing gear, under the hull
	if landed:
		# (as the hull opens the legs step off the deck laid bare)
		var c := deck.get_center().x
		var half := deck.size.x * 0.5 * k
		var clear := Rect2(c - half, deck.position.y, half * 2.0, deck.size.y)
		Gear.draw(v, model, p, ang, scale, 1.0, 0.0, 0.0, order, Color(tint.r, 0, 0, 1), clear)
	var body: String = Parts.body_of(v, model) if winged and not shell() else model
	body = v.worn(body, tint)
	v.put(skin.call(v, body) if skin != null else body, p, ang, scale, Voxel.cut(v.bare(tint), minf(slice(), 0.999)), lift, order)
