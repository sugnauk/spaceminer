extends Node2D
## The air of a room: everything between you and the floor that isn't a thing.
## One of these stands over every on-foot scene that has a `world` node,
## under its HUD. Presentation only: it reads the scene and changes nothing.
##
##   * lights that move, on floors baked long ago as much as on furniture and
##     people: daylight sliding over the boards, a web of light under the fish
##     tank, firelight, a television's flicker (shaders/air_light.gdshader).
##     Which model does what is a table, src/art/room_life.gd; the voxel layer
##     tells us of every listed model it draws (Voxel.life);
##   * steam, embers, cold vapour, hot air that swims (air_heat.gdshader);
##   * rooms you are not in rest at a low light, and wake as you walk in;
##   * the pass over the whole picture (shaders/air_post.gdshader): glow,
##     light hanging in the air under the lamps, dust, colours that spill.
##
##     g.exchange / g.scenes call Air.mount(g, scene) when a scene opens.
##     Air.pulse(scene, p, col, r)     something happened here: a wave of light
##     Air.over(scene).light(kind, ..) a light of the scene's own, this frame
##
## A scene may say how its air is with `air_mood() -> Dictionary` (keys of
## MOODS), which rooms rest with `air_rooms() -> Array` of [Rect2 in room
## units, key], and where the roof has glass in it with `air_skylights() ->
## Array` of [middle of the patch of sun, half its size]; `air_lights(air)` is
## called every frame for lights that depend on what goes on; which floors are
## shops with `air_shops() -> Array` of Rect2 (lamps burn lower there). Stand still for a
## while in a safe place (mood `hush`) and the HUD fades until you move: the
## room to yourself.
##
## A room with open space round it says so with `air_sky() -> Dictionary`:
## {"dark": how much darker the sky lies, "hide": [its own painted stars],
## "sun": where the star stands, 0..1 of the picture}; {} for none now. Then
## the system's own sky (galaxy/background.gd: its star, eclipses, comets,
## traffic) is what you see outside.
##
## Settings > Display > Atmosphere: full, light (glow and lamps, no haze or
## dust) or off.

const Life := preload("res://src/art/room_life.gd")
const Voxel := preload("res://src/art/voxel.gd")
const POST := preload("res://shaders/air_post.gdshader")
const LIGHT := preload("res://shaders/air_light.gdshader")
const SWIM := preload("res://shaders/air_heat.gdshader")

## glow: round what shines. haze: light in the air. motes: dust. bleed:
## colour spilling onto neighbours. edge: dark round the frame. rest: how
## dark a room you are not in lies. life: how strong the table's lights are.
## wet: how much a floor mirrors what shines over it (rain on a street, wax
## in a hall). clouds: their shadows going over open ground. rays: sun
## between trees or through mist. dusk: how much darker a room lies away from
## its warm lamps, so that you see their light. hush: the HUD fades when you stand still.
const BASE := {"glow": 0.8, "bleed": 0.35, "haze": 0.16, "haze_col": Color(1.0, 0.9, 0.76), "motes": 0.7, "edge": 0.28, "rest": 0.0, "life": 1.0, "hush": false,
	"wet": 0.0, "clouds": 0.0, "rays": 0.0, "dusk": 0.0}
const MOODS := {
	"home_base": {"glow": 0.75, "haze": 0.2, "motes": 0.8, "edge": 0.34, "dusk": 0.12, "rest": 0.42, "hush": true},
	"hangar": {"dusk": 0.12, "haze": 0.2, "motes": 0.6, "edge": 0.3, "wet": 0.2},
	"exchange": {"dusk": 0.18, "haze": 0.1, "motes": 0.45, "edge": 0.26, "wet": 0.32, "hush": true},
	"oruun_deck": {"dusk": 0.25, "life": 1.35},        # evening, and lanterns
	"sales_hall": {"dusk": 0.14, "haze": 0.12, "motes": 0.4, "edge": 0.24, "wet": 0.5, "hush": true},
	"lair_deck": {"dusk": 0.0},          # dark as it is
	"derelict": {"glow": 1.0, "haze": 0.3, "haze_col": Color(0.82, 0.9, 1.0), "motes": 1.0, "edge": 0.42, "wet": 0.2},
	"surface": {"glow": 0.7, "haze": 0.08, "motes": 0.0, "edge": 0.2, "bleed": 0.2, "wet": 0.0},
}
## Shapes of air_light.gdshader that no row names: a pool of warm light (what
## a POOL in a warm colour is drawn as), and the evening a room lies in
## between its lamps.
const LAMPLIGHT := 18
const DUSK := 19
## How much of a warm lamp is left in a shop: its shelves have light enough of
## their own, and what is for sale should keep its colours.
const IN_SHOP := 0.35
const REACH := 110.0            # how far outside the picture a light still counts
const NEAR := 70.0              # a lamp lifts as you come this close
const WAKE := 2.6               # how fast a room's lights come up (per second), and go down at a third of it
const DAY_LEN := 420.0          # seconds the daylight takes to swing across the floor and back
const PASS_EVERY := 74.0        # a ship goes by outside about this often
const HUSH_T := 40.0            # seconds of standing still before the HUD fades
const SLOW_MS := 24.0           # in a browser, frames longer than this make the air lighter

var g
var room
var world: Node2D
var mood := {}                  # the air now
var base := {}                  # what this kind of scene has
var want := {}                  # and what it is on its way to
var look_t := 0.0
var wet_img: Image              # which tiles are open floor, filled in as they come into view
var wet_tex: ImageTexture
var wet_at := Rect2i()          # the tiles it covers
var copy: BackBufferCopy
var swim: Node2D                # hot air
var lights: Node2D              # everything in air_light.gdshader
var post: Node2D
var mats := {}
var seen: Array = []            # this frame's listed models: [row, p, lift]
var own: Array = []             # the scene's own lights this frame
var fixed: Array = []           # [row, p, lift] of listed models in floors baked once
var sky: Array = []             # [middle, half size]: sun through the roof
var pulses: Array = []          # [p, colour, reach, age, length]
var shops: Array = []           # Rect2: the shops' floors, and a step round them
var rooms: Array = []           # [Rect2, key, awake 0..1]
var t := 0.0
var level := "full"
var star := Color(1.0, 0.93, 0.82)
var slow := 0.0
var idle := 0.0                 # seconds since you last did anything
var hush := 0.0                 # 0..1: how far the HUD has gone
var outside := false             # the real sky shows round this room now
var bg_was := [Color.BLACK, true]        # the room's own dark behind everything, and if the sky was up
var pts := PackedVector2Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var idx := PackedInt32Array()

static func level_of(g_) -> String:
	return str(g_.settings.get("air", "full"))

## Stand one over a scene that has just been set up. None in headless runs.
static func mount(g_, scene) -> Node:
	if scene == null or not is_instance_valid(scene) or g_.smoke or not "world" in scene or scene.get("world") == null:
		return null
	var a = load("res://src/art/air.gd").new()
	a.open(g_, scene)
	return a

func open(game, scene):
	g = game
	room = scene
	world = scene.world
	name = "Air"
	var s: Script = scene.get_script()
	var chain: Array = []
	while s != null:
		chain.push_front(s.resource_path.get_file().get_basename())
		s = s.get_base_script()
	base = BASE.duplicate()
	for k in chain:                       # a derelict's air, then a prison's own
		base.merge(MOODS.get(k, {}), true)
	want = _want()
	_find_shops()
	mood = want.duplicate()
	if scene.has_method("air_skylights"):
		sky = scene.air_skylights()
	var si: int = g.db.system_of(int(g.S.current))
	star = Color(str(g.db.systems[si].star)).lerp(Color(1.0, 0.92, 0.8), 0.55)
	copy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	swim = _layer(SWIM, _draw_swim)
	lights = _layer(LIGHT, _draw_lights)
	post = _layer(POST, _draw_post)
	scene.add_child(self)
	scene.move_child(self, world.get_index() + 1)
	for v in world.get_children():
		if v is Voxel:
			v.life = {"known": Life.known(), "find": Life.find}
			v.seen = seen
	_adopt()

func _want() -> Dictionary:
	var m := base.duplicate()
	if room.has_method("air_mood"):
		m.merge(room.air_mood(), true)
	return m

## The air follows what goes on (the power comes back, a storm rolls in):
## asked twice a second, and never in a jump.
func _settle(dt: float):
	look_t -= dt
	if look_t <= 0.0:
		look_t = 0.5
		want = _want()
		_find_shops()
	for k in want:
		if want[k] is float:
			mood[k] = lerpf(float(mood[k]), want[k], minf(1.0, dt * 1.5))
		elif want[k] is Color:
			mood[k] = (mood[k] as Color).lerp(want[k], minf(1.0, dt * 1.5))
		else:
			mood[k] = want[k]

func _find_shops():
	shops = room.air_shops() if room.has_method("air_shops") else []
	if room.get("map") is Dictionary:
		shops.append_array(room.map.get("stores", []).map(func(s): return s.r))
	shops = shops.map(func(r): return (r as Rect2).grow(TILE))

## 1, or how much is left of a warm lamp here because it stands in a shop.
func shop_k(p: Vector2) -> float:
	for r in shops:
		if r.has_point(p):
			return IN_SHOP
	return 1.0

## Which tiles under the picture are open floor, for what lies wet or waxed:
## asked of the scene a few at a time and kept.
const TILE := 24.0
const TILES := 256               # a side of the map: more than any view, less than a whole city
func _floor_map():
	if float(mood.wet) <= 0.01 or level != "full" or not room.has_method("blocked"):
		return
	var view := Rect2(-world.position / world.scale, get_viewport_rect().size / world.scale)
	var a := Vector2i((view.position / TILE).floor()) - Vector2i(2, 2)
	var b := Vector2i((view.end / TILE).ceil()) + Vector2i(2, 2)
	if wet_img == null or not wet_at.encloses(Rect2i(a, b - a)):
		wet_at = Rect2i((a + b) / 2 - Vector2i(TILES, TILES) / 2, Vector2i(TILES, TILES))
		wet_img = Image.create(TILES, TILES, false, Image.FORMAT_RG8)
		if wet_tex == null:
			wet_tex = ImageTexture.create_from_image(wet_img)
	var n := 0
	for y in range(a.y, b.y):
		for x in range(a.x, b.x):
			var q := Vector2i(x, y) - wet_at.position
			if wet_img.get_pixelv(q).g > 0.5:
				continue
			wet_img.set_pixelv(q, Color(0.0 if room.blocked((Vector2(x, y) + Vector2(0.5, 0.5)) * TILE, 5.0) else 1.0, 1.0, 0.0))
			n += 1
			if n >= 160:
				break
		if n >= 160:
			break
	if n > 0:
		wet_tex.update(wet_img)

func _layer(sh: Shader, fn: Callable) -> Node2D:
	var n := Node2D.new()
	n.material = ShaderMaterial.new()
	n.material.shader = sh
	n.draw.connect(fn)
	add_child(n)
	return n

## Listed models standing in the floors a scene bakes once.
func _adopt():
	fixed.clear()
	var st = room.get("statics")
	if st is Array:
		for q in st:
			for e in (q if q is Array and not q.is_empty() and q[0] is Array else [q]):
				if e is Array and e.size() > 4 and e[0] is String and e[1] is Vector2 and not Life.find(e[0]).is_empty():
					fixed.append([Life.find(e[0]), e[1], float(e[4])])

# ------------------------------------------------------------ what scenes call

## A wave of light from something that just happened (a thing placed, a find,
## a machine starting).
static func pulse(scene, p: Vector2, col: Color, reach := 90.0, secs := 0.9):
	var a = over(scene)
	if a != null and a.pulses.size() < 12:
		a.pulses.append([p, col, reach, 0.0, secs])

## Daylight through an opening from a to b on the floor, falling along `way`
## (a scene's own, given again every frame).
func beam(a: Vector2, b: Vector2, way: Vector2, col: Color, k: float):
	own.append([-1, a, b, col, k, way, Rect2(-1, -1, 2, 2)])

## Light that comes in at a wall from a to b and reaches along `way`, stopped
## by whatever stands in it (given again every frame). Drawn in thin strips,
## each cut off at the first of `walls` (Rect2) or where `inside` (a point to
## bool) ends. up: how far above the floor plan it is drawn. A kind of -1 is
## daylight through a window; a pool is half of one, centred on a-b.
const STRIP := 3.0
func walled(kind: int, a: Vector2, b: Vector2, way: Vector2, col: Color, k: float, walls: Array, inside: Callable, up := Vector2.ZERO):
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(a + way).expand(b + way).grow(1.0)
	var near := walls.filter(func(w): return box.intersects(w))
	var n := maxi(1, ceili(a.distance_to(b) / STRIP))
	for i in range(n):
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		var f := reach(a.lerp(b, (u0 + u1) * 0.5), way, near, inside)
		if f <= 0.0:
			continue
		var p := a.lerp(b, u0) - up
		var q := a.lerp(b, u1) - up
		if kind == -1:
			own.append([-1, p, q, col, k, way * f, Rect2(u0 * 2.0 - 1.0, -1.0, (u1 - u0) * 2.0, f * 2.0)])
		else:
			own.append([-2, p, q, col, k, way * f, Rect2(0.0, u0 * 2.0 - 1.0, f, (u1 - u0) * 2.0), kind])

## How much of the way from p is clear, 0..1.
static func reach(p: Vector2, way: Vector2, walls: Array, inside: Callable) -> float:
	var f := 1.0
	for w: Rect2 in walls:
		var t0 := 0.0
		var t1 := f
		for axis in 2:
			if absf(way[axis]) < 0.001:
				if p[axis] < w.position[axis] or p[axis] > w.end[axis]:
					t0 = INF
			else:
				var e0 := (w.position[axis] - p[axis]) / way[axis]
				var e1 := (w.end[axis] - p[axis]) / way[axis]
				t0 = maxf(t0, minf(e0, e1))
				t1 = minf(t1, maxf(e0, e1))
		if t0 <= t1:
			f = t0
	var steps := ceili(way.length() * f / 4.0)
	for i in range(steps + 1):
		if not inside.call(p + way * (f * i / maxi(1, steps))):
			return f * maxi(0, i - 1) / maxi(1, steps)
	return f

## The air over a scene, or null.
static func over(scene):
	return scene.get_node_or_null("Air") if scene is Node else null

## A light of the scene's own, to be given again every frame. up: how high
## it hangs, for what stands in the air.
func light(kind: int, p: Vector2, size: Vector2, col: Color, k := 1.0, num := 0.0, up := 0.0):
	own.append([kind, p, size, col, k, num, up])

# ---------------------------------------------------------------------- a frame

func _process(dt: float):
	level = level_of(g)
	_sky()
	visible = level != "off" and world.visible
	if not visible:
		seen.clear()
		own.clear()
		return
	t += dt
	if OS.has_feature("web") and level == "full" and dt < 0.25:
		# a browser that can't keep up: the same light, without the haze
		slow = slow + dt if dt * 1000.0 > SLOW_MS else maxf(0.0, slow - dt * 2.0)
		if slow > 4.0:
			g.settings["air"] = "light"
	for q in pulses:
		q[3] += dt
	pulses = pulses.filter(func(q): return q[3] < q[4])
	_settle(dt)
	_floor_map()
	_rest(dt)
	_quiet(dt)
	if room.has_method("air_lights"):
		room.air_lights(self)
	swim.transform = world.transform
	lights.transform = world.transform
	swim.queue_redraw()
	lights.queue_redraw()
	post.queue_redraw()

## Rooms wake as you walk in and settle again behind you.
func _rest(dt: float):
	if float(mood.rest) <= 0.0 or not room.has_method("air_rooms"):
		return
	var list: Array = room.air_rooms()
	var me: Vector2 = room.player.p
	while rooms.size() < list.size():
		rooms.append([Rect2(), "", 1.0 if t < 0.1 else 0.0])
	rooms.resize(list.size())
	for i in range(list.size()):
		var r: Rect2 = list[i][0]
		rooms[i][0] = r
		rooms[i][1] = list[i][1]
		var up: bool = r.grow(20.0).has_point(me)
		if t < 0.1:
			rooms[i][2] = 1.0 if up else 0.0
		rooms[i][2] = move_toward(float(rooms[i][2]), 1.0 if up else 0.0, dt * (WAKE if up else WAKE / 3.0))

func _input(e: InputEvent):
	if not (e is InputEventJoypadMotion and absf(e.axis_value) < 0.3):
		idle = 0.0

func _quiet(dt: float):
	if not bool(mood.hush):
		return
	var busy: bool = room.get("modal") != null or g.ui.win.visible or g.guided.active()
	idle = 0.0 if busy else idle + dt
	var was := hush
	hush = move_toward(hush, 1.0 if idle > HUSH_T else 0.0, dt * (0.4 if idle > HUSH_T else 5.0))
	if hush != was:
		_dim(1.0 - smoothstep(0.0, 1.0, hush))

func _dim(a: float):
	for n in [room.get("hud"), room.get("decor_ui"), g.foot_map.view if g.get("foot_map") != null else null, g.wristlink.chip if g.get("wristlink") != null else null]:
		if n is CanvasItem and is_instance_valid(n):
			n.modulate.a = a

## The system's sky behind a room that floats in it.
func _sky():
	var o: Dictionary = room.air_sky() if level == "full" and room.has_method("air_sky") and g.bg != null else {}
	var back = room.get("bg")
	if o.is_empty() or back == null:
		_no_sky()
		return
	if not outside:
		outside = true
		bg_was = [back.color, g.bg.get_parent().visible]
		g.bg.get_parent().visible = true
		back.color = Color(0.0, 0.0, 0.01, float(o.get("dark", 0.3)))
	for n in o.get("hide", []):
		if n != null:
			n.visible = false
	g.bg.sun_put = o.get("sun")
	g.bg.queue_redraw()

func _no_sky():
	if not outside:
		return
	outside = false
	g.bg.sun_put = null
	g.bg.get_parent().visible = bg_was[1]
	room.bg.color = bg_was[0]
	if room.has_method("air_sky"):
		for n in room.air_sky().get("hide", []):
			if n != null:
				n.visible = true

func _exit_tree():
	if outside:                      # who comes next decides if the sky stays
		outside = false
		g.bg.sun_put = null
	if hush > 0.0:
		_dim(1.0)

## How dark the room lies between its lamps now (not in the light version: it
## and what lifts it cover the whole picture).
func evening() -> float:
	return float(mood.dusk) if level == "full" else 0.0

func calm() -> bool:
	return bool(g.settings.get("motion", false))

## 0..1: how a light that isn't steady stands now. Nothing flickers with
## flashing effects off.
func waver(k: float, seed_: float) -> float:
	if not bool(g.settings.get("flash", true)) or calm():
		return 1.0
	return 1.0 + k * (0.6 * sin(t * 7.3 + seed_) + 0.4 * sin(t * 17.1 + seed_ * 2.3))

# ---------------------------------------------------------------- the drawing

func _quad(kind: int, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, num: float, seed_: int, uv := Rect2(-1, -1, 2, 2)):
	var i := pts.size()
	pts.append(a)
	pts.append(b)
	pts.append(c)
	pts.append(d)
	var o := Vector2(kind, seed_ % 64) * 4.0
	uvs.append(o + uv.position)
	uvs.append(o + Vector2(uv.end.x, uv.position.y))
	uvs.append(o + uv.end)
	uvs.append(o + Vector2(uv.position.x, uv.end.y))
	col.a = num
	for k in range(4):
		cols.append(col)
	idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

## Flat on the floor.
func _floor(kind: int, p: Vector2, s: Vector2, col: Color, num := 0.0, seed_ := 0):
	_quad(kind, p - s, p + Vector2(s.x, -s.y), p + s, p + Vector2(-s.x, s.y), col, num, seed_)

## Standing up from p, `up` above the floor: s = (half its width, its height).
func _stand(kind: int, p: Vector2, up: float, s: Vector2, col: Color, num := 0.0, seed_ := 0):
	var vt: float = room.vox.view_tan
	var foot := p - Vector2(0, up * vt)
	var top := foot - Vector2(0, s.y * maxf(vt, 0.6))
	_quad(kind, top - Vector2(s.x, 0), top + Vector2(s.x, 0), foot + Vector2(s.x, 0), foot - Vector2(s.x, 0), col, num, seed_)

static func _k(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)

func _draw_lights():
	pts.clear()
	cols.clear()
	uvs.clear()
	idx.clear()
	var vt: float = room.vox.view_tan
	var view: Rect2 = Rect2(-world.position / world.scale, get_viewport_rect().size / world.scale).grow(REACH)
	var rest := float(mood.rest)
	var dusk := evening()
	if dusk > 0.01:
		_floor(DUSK, view.get_center(), view.size * 0.5, Color.BLACK, dusk)
	lights.material.set_shader_parameter("dusk", dusk)
	for r in rooms:
		if float(r[2]) < 1.0 and view.intersects(r[0]):
			var b: Rect2 = (r[0] as Rect2).grow_individual(10.0, 44.0 * vt, 10.0, 10.0)
			_floor(8, b.get_center(), b.size * 0.5, Color(0.004, 0.006, 0.016), rest * (1.0 - smoothstep(0.0, 1.0, float(r[2]))))
	var me: Vector2 = room.player.p if room.get("player") is Dictionary else Vector2(INF, INF)
	var life := float(mood.life)
	for list in [seen, fixed]:
		for s in list:
			if not view.has_point(s[1]):
				continue
			var seed_ := int(absf(s[1].x * 0.37 + s[1].y * 0.71))
			for e in s[0]:
				_effect(e, s[1], s[2], seed_, life, me, vt)
	for q in sky:
		var r: Vector2 = q[1]
		if view.grow(r.y).has_point(q[0]):
			var lean := sin(t * TAU / DAY_LEN + 0.9) * 34.0
			var top: Vector2 = q[0] - Vector2(lean * 0.85, r.y)
			_sun(top, r, 0.85, 7)
			var up := Vector2(-lean * 1.4, -150.0 * vt)          # and the light it comes down in
			_quad(5, top + up - Vector2(r.x * 0.8, 0), top + up + Vector2(r.x * 0.8, 0), q[0] + Vector2(r.x + lean * 0.4, r.y * 0.5), q[0] + Vector2(-r.x + lean * 0.4, r.y * 0.5), _k(star, 0.13), 1.0, 7)
	for o in own:
		if o[0] == -1:
			_quad(1, o[1], o[2], o[2] + o[5], o[1] + o[5], _k(o[3], o[4]), 0.0, 3, o[6])
		elif o[0] == -2:                 # half a pool: across it from a to b, out along way
			_quad(_shape(o[7]), o[1], o[1] + o[5], o[2] + o[5], o[2], _k(o[3], o[4]), 0.0, 3, o[6])
		elif o[0] == Life.HEAT:
			continue                     # _draw_swim()
		elif o[0] in [Life.SHAFT, Life.STEAM, Life.EMBERS, Life.GLINT]:
			_stand(_shape(o[0]), o[1], o[6], o[2], _k(o[3], o[4]), o[5], int(absf(o[1].x)))
		else:
			_floor(_shape(o[0]), o[1] - Vector2(0, o[6] * vt), o[2], _k(o[3], o[4]), o[5], int(absf(o[1].x)))
	for q in pulses:
		var u: float = q[3] / q[4]
		var r: float = q[2] * (0.35 + 0.65 * sqrt(u))
		_floor(0, q[0], Vector2(r, r), _k(q[1], 1.5 * (1.0 - u) * (1.0 - u)))
	_shots()
	seen.clear()
	own.clear()
	var m: ShaderMaterial = lights.material
	m.set_shader_parameter("clock", t if not calm() else t * 0.25)
	var pu := fposmod(t + 20.0, PASS_EVERY) / 9.0
	m.set_shader_parameter("passer", lerpf(view.position.x - 200.0, view.end.x + 500.0, pu) if pu < 1.0 and room.get("aboard") != true else -1e5)
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(lights.get_canvas_item(), idx, pts, cols, uvs)

## Gunfire and explosions throw their light on the floor as well (the floor
## is baked, so the voxel layer's own lights never reach it).
func _shots():
	var k := 1.0 if bool(g.settings.get("flash", true)) else 0.35
	if room.get("flashes") is Array:
		for f in room.flashes:
			var r := clampf(float(f.size) * 9.0, 50.0, 130.0)
			_floor(13, f.p, Vector2(r, r), _k(f.col, 0.55 * k * float(f.t) / maxf(0.01, float(f.t0))))
	if room.get("booms") is Array:
		for b in room.booms:                     # as long as its fireball burns
			var u := 1.0 - clampf(float(b.t) / room.BOOM_T, 0.0, 1.0)
			var r := float(b.r) * (4.2 - 1.4 * u)
			_floor(13, b.p, Vector2(r, r), _k(Color(1.0, 0.56, 0.24), 1.5 * k * u))

## Which shape of the shader a kind is drawn with.
func _shape(kind: int) -> int:
	return 0 if kind in [Life.SCREEN, Life.BEAT, Life.THROB] else kind

func _effect(e: Array, p: Vector2, lift: float, seed_: int, life: float, me: Vector2, vt: float):
	var kind: int = e[0]
	var off: Vector3 = e[1]
	var s: Vector2 = e[2]
	var col: Color = e[3]
	var k := float(e[4]) * life
	var at := p + Vector2(off.x, off.y)
	var num := float(e[5]) if e.size() > 5 else 0.0
	var shape := _shape(kind)
	match kind:
		Life.HEAT:
			return                       # _draw_swim()
		Life.STEAM:
			_stand(kind, at, lift + off.z, s, col, k, seed_)
			return
		Life.EMBERS, Life.GLINT:
			_stand(kind, at, lift + off.z, s, _k(col, k), num, seed_)
			return
		Life.COLD:
			_floor(kind, at - Vector2(0, lift * vt), s, col, k, seed_)
			return
		Life.SUN:
			_sun(at + Vector2(0, 14.0), s, k, seed_)
			return
		Life.SHAFT:
			var foot := at - Vector2(0, lift * vt)
			var top := foot - Vector2(0, off.z * vt)
			var wide := s.x
			if num > 0.5:                 # daylight: it leans the way the patch does
				var a := t * TAU / DAY_LEN + 0.9
				col = star
				foot += Vector2(sin(a) * 34.0, 46.0)
				_quad(5, top - Vector2(wide * 0.7, 0), top + Vector2(wide * 0.7, 0), foot + Vector2(wide, 0), foot - Vector2(wide, 0), _k(col, k), 1.0, seed_)
			else:
				_quad(5, top - Vector2(wide * 0.3, 0), top + Vector2(wide * 0.3, 0), foot + Vector2(wide, 0), foot - Vector2(wide, 0), _k(col, k), 0.0, seed_)
			return
		Life.HALO:
			_floor(kind, at - Vector2(0, (lift + off.z) * vt), s, _k(col, k * shop_k(p)), 0.0, seed_)
			return
		Life.POOL:
			if num <= 0.5 and col.r > col.b:
				shape = LAMPLIGHT
				k *= shop_k(p)
			elif num > 0.5:
				col = Life.NEON[seed_ % Life.NEON.size()]
			# someone home: a lamp lifts a little as you come to it
			k *= 0.85 + 0.35 * clampf(1.0 - me.distance_to(p) / NEAR, 0.0, 1.0)
		Life.SCREEN:
			var cut := floorf(t * 0.7 + seed_ * 0.31)
			var h := fposmod(sin(cut * 12.9 + seed_) * 437.5, 1.0)
			col = col.lerp(Color.from_hsv(h, 0.55, 1.0), 0.35)
			k *= (0.7 + 0.5 * fposmod(h * 7.0, 1.0)) * waver(0.06, seed_)
		Life.BEAT:
			var b := pow(1.0 - fposmod(t * 1.55, 1.0), 2.2)
			col = col.lerp(Color(1.0, 0.45, 0.6), 0.5 + 0.5 * sin(t * 0.4))
			k *= 0.55 + (0.65 * b if not calm() else 0.3)
		Life.THROB:
			k *= 0.7 + 0.3 * sin(t * 1.9 + seed_)
		Life.FIRE:
			k *= waver(0.10, seed_)
	_floor(shape, at - Vector2(0, lift * vt), s, _k(col, k), num, seed_)

## Daylight on the floor below foot. The sun swings slowly by: the patch
## leans, stretches and warms.
func _sun(foot: Vector2, s: Vector2, k: float, seed_: int):
	var a := t * TAU / DAY_LEN + 0.9
	var lean := sin(a) * 34.0
	var far := s.y * (1.35 + 0.35 * cos(a * 2.0))
	_quad(1, foot + Vector2(-s.x + lean * 0.35, 0), foot + Vector2(s.x + lean * 0.35, 0),
		foot + Vector2(s.x * 1.12 + lean * 1.35, far), foot + Vector2(-s.x * 1.12 + lean * 1.35, far),
		_k(star.lerp(Color(1.0, 0.7, 0.42), 0.5 * absf(sin(a))), k), 0.0, seed_)

func _draw_swim():
	var vt: float = room.vox.view_tan
	if level != "full" or calm():
		return
	swim.material.set_shader_parameter("clock", t)
	for list in [seen, fixed]:
		for s in list:
			for e in s[0]:
				if e[0] == Life.HEAT:
					_hot(s[1] + Vector2(e[1].x, e[1].y - (s[2] + e[1].z) * vt), e[2], e[4], vt)
	for o in own:
		if o[0] == Life.HEAT:
			_hot(o[1] - Vector2(0, o[6] * vt), o[2], o[4], vt)

func _hot(foot: Vector2, s: Vector2, k: float, vt: float):
	var top := foot - Vector2(0, s.y * vt)
	var x := Vector2(s.x, 0)
	var c := Color(1, 1, 1, k)
	swim.draw_polygon(PackedVector2Array([top - x, top + x, foot + x, foot - x]),
		PackedColorArray([c, c, c, c]), PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]))

func _draw_post():
	var m: ShaderMaterial = post.material
	m.set_shader_parameter("wet_map", wet_tex)
	m.set_shader_parameter("wet_rect", Vector4(wet_at.position.x, wet_at.position.y, TILES, TILES) * TILE)
	for k in ["glow", "bleed", "haze", "haze_col", "edge", "wet", "clouds", "rays"]:
		m.set_shader_parameter(k, mood[k])
	var under: Array = []                # shops with their roofs off: no sky in there
	if room.get("map") is Dictionary:
		for s in room.map.get("stores", []):
			if under.size() < 6:
				under.append(Vector4(s.r.position.x, s.r.position.y, s.r.end.x, s.r.end.y))
	m.set_shader_parameter("roof_n", under.size())
	under.resize(6)
	m.set_shader_parameter("roofs", under.map(func(v): return v if v != null else Vector4()))
	m.set_shader_parameter("motes", float(mood.motes) if not calm() else 0.0)
	m.set_shader_parameter("fine", 1 if level == "full" else 0)
	m.set_shader_parameter("clock", t)
	m.set_shader_parameter("view_tan", room.vox.view_tan)
	m.set_shader_parameter("to_room", Vector4(world.position.x, world.position.y, world.scale.x, world.scale.y))
	var vm: ShaderMaterial = room.vox.material
	for k in ["lightmap", "lightmap_rect", "lightmap_k"]:
		m.set_shader_parameter(k, vm.get_shader_parameter(k))
	post.draw_rect(get_viewport_rect(), Color.WHITE)
