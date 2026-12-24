extends "res://src/galaxy/deep/hollow.gd"
## The lane the Ring eel keeps open through the ice of a gas giant's rings
## (galaxy/deep/deep.gd). You race along it to the right, so all of this stands
## still round you and the ice goes by: `run` is how far you have come, `pace`
## how fast. The lumps either side are one picture that meets itself, over and
## over (ring_*.webp); a mountain of ice with the hole the eel burnt through it
## goes by once when it is asked for (raise(), berg_*.webp); the fine ice is live
## (shaders/ice_ring.gdshader). Pictures: art/voxel/pipeline/ring_places.py.
## Loose lumps in the lane are `stones`; ring_eel.gd moves and draws them.

const HALF := 394.0              # the lane, either side of its middle
const HOLE := 138.0              # ... and the hole through the mountain
const PACE := 1150.0             # units a second at full speed
const SKY := 2.55                # units to a pixel of the planet
const WAKES := 12

var run := 0.0
var pace := PACE
var want := PACE                 # the speed it is on its way to
var loop := 4096.0
var hill := INF                  # where the mountain's near end is; INF: there is none
var peak: Dictionary = {}        # its json
var hill_x0 := 0.0               # its way: a point every hill_step
var hill_step := 50.0
var stones: Array = []           # {p, r, k, turn, spin, id, share, v}
var wakes: Array = []            # Vector4(x, y, width, strength), asked for this frame
var sky_node: Node2D
var fine: Node2D
var strips: Array = []           # the ice: [near copy, far copy] of the picture and of its lid
var rocks: Array = []            # the mountain and its lid

func _init(name: String, o: Vector2):
	super(name, o)
	loop = float(d.loop)
	peak = JSON.parse_string(FileAccess.get_file_as_string(DIR + "berg.json"))
	hill_x0 = float(peak.way[0][0])
	hill_step = float(peak.way[1][0]) - hill_x0
	view = Rect2(-1270, -700, 2540, 1490)
	night = Color(0.008, 0.014, 0.034)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.80, 0.90, 1.05), "rim_col": Color(0.40, 0.62, 1.0), "amb_col": Color(0.15, 0.20, 0.34), "fill_col": Color(0.36, 0.44, 0.62)}
	way = PackedVector2Array([Vector2(-260, 0)])

func _way():
	pass

func along(p: Vector2) -> Array:
	return [0.0, absf(p.y)]

func go(dt: float):
	pace = move_toward(pace, want, dt * (2600.0 if want < pace else 900.0))
	run += pace * dt
	if hill < INF:
		hill -= pace * dt
		if hill + float(peak.long) < -1500.0:
			hill = INF

## Sends the mountain at you, its near end at x.
func raise(x: float):
	hill = x

## Whether x is somewhere under the mountain, and the middle of the hole there.
func in_hill(x: float) -> bool:
	return hill < INF and x > hill + 60.0 and x < hill + float(peak.long) - 60.0

func hole(x: float) -> float:
	if hill >= INF:
		return 0.0
	var L: Array = peak.way
	var f := clampf((x - hill - hill_x0) / hill_step, 0.0, L.size() - 1.001)
	return lerpf(float(L[int(f)][1]), float(L[int(f) + 1][1]), f - int(f))

## Its walls are smooth to you, whatever the ice looks like: at this speed a lump
## that stuck out would be the end of you.
func rock(p: Vector2) -> float:
	var k := absf(p.y) - HALF
	if in_hill(p.x):
		k = absf(p.y - hole(p.x)) - HOLE - EDGE
	for s in stones:
		k = maxf(k, float(s.r) * 0.92 - (s.p as Vector2).distance_to(p))
	return k

func nodes(name: String) -> Dictionary:
	var tex: Texture2D = load(DIR + "ring_sky.webp")
	var big := tex.get_size() * SKY
	sky_node = Node2D.new()
	sky_node.show_behind_parent = true
	sky_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky_node.draw.connect(func(): sky_node.draw_texture_rect(tex, Rect2(-big * 0.5, big), false))
	fine = _sheet(preload("res://shaders/ice_ring.gdshader"), func(q): q.draw_rect(Rect2(-1700, -1150, 3400, 2300), Color.WHITE))
	fine.material.set_shader_parameter("half_lane", HALF)
	strips = [_picture(name, false), _picture(name, false), _picture(name, true), _picture(name, true)]
	var mine := d
	var was := rect
	d = peak                                  # (the mountain's own measures, for its two sheets)
	rect = Rect2(peak.rect[0], peak.rect[1], peak.rect[2], peak.rect[3])
	rocks = [_picture("berg", false), _picture("berg", true)]
	d = mine
	rect = was
	made = strips + rocks + [fine]
	return {"low": [sky_node, fine], "mid": [strips[0], strips[1], rocks[0]], "top": [strips[2], strips[3], rocks[1]]}

## (rect changes while the two pictures are made, so each keeps its own.)
func _picture(name: String, lid: bool, o := {}) -> Node2D:
	var n := super(name, lid, o)
	var own := rect
	var tex: Texture2D = load(DIR + name + "_lit.webp")
	for c in n.draw.get_connections():
		n.draw.disconnect(c.callable)
	n.draw.connect(func(): n.draw_texture_rect(tex, own, false))
	return n

func wake(p: Vector2, w: float, k: float):
	if k > 0.02 and wakes.size() < WAKES:
		wakes.append(Vector4(p.x, p.y, w, k))

func light():
	# where the pictures are now, and where the lamps are from there
	var x := -fposmod(run, loop)
	if x < -loop + 1700.0:
		x += loop
	var off := {}
	for i in range(4):
		off[strips[i]] = x - (loop if i % 2 == 1 else 0.0)
	for n in rocks:
		off[n] = hill
		n.visible = hill < 1700.0
	off[fine] = 0.0
	var L := lamps.slice(0, LAMPS)
	for n in made:
		if n in rocks and not n.visible:
			continue
		var o: float = off[n]
		n.position = at + Vector2(o, 0)
		var a := PackedVector4Array()
		var c := PackedVector4Array()
		for l in L:
			var p: Vector3 = l[0]
			var q: Color = l[2]
			a.append(Vector4(p.x - o, p.y, p.z, float(l[1])))
			c.append(Vector4(q.r, q.g, q.b, float(l[3])))
		a.resize(LAMPS)
		c.resize(LAMPS)
		n.material.set_shader_parameter("lamp", a)
		n.material.set_shader_parameter("lamp_col", c)
		n.material.set_shader_parameter("lamps", L.size())
		n.material.set_shader_parameter("t", t)
		n.material.set_shader_parameter("dim", dim)
		n.queue_redraw()
	var w := PackedVector4Array(wakes)
	w.resize(WAKES)
	fine.material.set_shader_parameter("wake", w)
	fine.material.set_shader_parameter("wakes", wakes.size())
	fine.material.set_shader_parameter("run", run)
	fine.material.set_shader_parameter("fast", clampf(pace / PACE, 0.0, 1.0))
	sky_node.position = at + eye * 0.86 + Vector2(-sin(run * 0.000045) * 120.0, 60.0)
	sky_node.modulate = Color(dim, dim, dim)
	sky_node.queue_redraw()
	lamps.clear()
	wakes.clear()

var eye := Vector2.ZERO          # where the camera is, for how little so far a thing moves
