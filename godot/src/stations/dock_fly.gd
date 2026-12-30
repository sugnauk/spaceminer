extends Control
## The way into a dock and out of it, seen from behind your ship: a station's
## halls, your base's roof doors, a mothership's harbour, a warship you board.
## The camera drops in from overhead, follows your ship over the real place
## (art/place_view.gd: the same models the space layer draws) and swings back
## up as she comes over her bay, where the hangar's own camera takes over.
## Leaving is the same way back. exchange_dock.gd starts it.
##
##   var fly := DockFly.new()
##   fly.setup(g, port, {"out": false, "fill": Callable})    # port: exchange_dock.gd ports()
##   fly.finished.connect(...)
##
## You can lean her about on the way; the autopilot does the flying.

signal finished

const PlaceView := preload("res://src/art/place_view.gd")
const ShipView := preload("res://src/art/ship_view.gd")
const Descent := preload("res://src/planets/descent.gd")
const PlanetFly := preload("res://src/planets/planet_fly.gd")
const GroundPlaces := preload("res://src/planets/ground_places.gd")
const Refit := preload("res://src/core/refit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const FOV := PlaceView.FOV

const CRUISE := Vector3(0.5, 0.60, 0.40)       # where she is on the screen, and how long (shares)
const OVER := 0.34                             # how long over her bay, where the hangar's picture takes over
const PAINT := 54
const SEEN := 3400.0                           # how far round your ship the place is drawn

## Along the way in: [seconds, how much of the path is behind you, how far off
## the camera is (0 behind your ship, 1 where it was overhead, -1 over the bay),
## its dip (degrees), how far it has turned from north to your heading, and to
## the side of it (shares of `side`)]
const IN := [
	[0.0, 0.0, 1.0, 62.0, 0.0, 0.0],
	[2.3, 0.10, 0.10, 17.0, 1.0, 1.0],
	[4.3, 0.42, 0.0, 9.0, 1.0, 0.55],
	[6.2, 0.80, 0.0, 14.0, 1.0, 0.0],
	[7.9, 1.0, -1.0, 65.0, 1.0, 0.0]]
const OUT := [
	[0.0, 0.0, -1.0, 65.0, 1.0, 0.0],
	[1.7, 0.12, 0.0, 14.0, 1.0, 0.0],
	[3.2, 0.50, 0.06, 10.0, 1.0, 0.3],
	[5.0, 0.86, 0.20, 13.0, 1.0, 1.0],
	[5.8, 0.93, 0.36, 20.0, 1.0, 1.0],
	[7.6, 1.0, 1.0, 62.0, 0.0, 0.0]]

## Into something longer than the picture is wide: farther out to the side first,
## so you see all of it, then in to its harbour.
const IN_GIANT := [
	[0.0, 0.0, 1.0, 62.0, 0.0, 0.0],
	[2.6, 0.04, 0.70, 15.0, 1.0, 1.0],
	[3.8, 0.12, 0.50, 12.0, 1.0, 0.92],
	[6.0, 0.48, 0.0, 9.0, 1.0, 0.35],
	[7.6, 0.82, 0.0, 14.0, 1.0, 0.0],
	[9.3, 1.0, -1.0, 65.0, 1.0, 0.0]]
const OUT_GIANT := [
	[0.0, 0.0, -1.0, 65.0, 1.0, 0.0],
	[1.7, 0.10, 0.0, 14.0, 1.0, 0.0],
	[3.4, 0.45, 0.05, 9.0, 1.0, 0.5],
	[5.6, 0.85, 0.70, 14.0, 1.0, 1.0],
	[7.8, 1.0, 1.0, 62.0, 0.0, 0.0]]

var g
var pt := {}
var out := false
var way: Array = IN
var t := 0.0
var clock := 0.0
var done := false
var freeze := false
var place
var ship
var hud: Control
var path: Curve3D
var long := 40.0                # your ship, world units
var over_long := OVER
var high_d := 1400.0            # how far off the camera is overhead
var side := 0.6                 # radians
var giant := false
var steer := 0.0
var steer_v := 0.0
var name_ := ""
var spot_name := ""
var model := ""
var seen := false              # flown before: you can skip it

func setup(game, port: Dictionary, o := {}):
	g = game
	pt = port
	out = bool(o.get("out", false))
	giant = str(pt.kind) in ["mother", "fermata"]
	way = (OUT_GIANT if giant else OUT) if out else (IN_GIANT if giant else IN)
	seen = bool(o.get("seen", false))
	name_ = str(o.get("name", "Home base" if str(pt.kind) == "base" else g.exchange.port_label(pt))).to_upper()
	spot_name = str(o.get("spot", "YOUR BAY" if str(pt.kind) == "base" else g.exchange.dock_name(pt))).to_upper()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	place = PlaceView.new(g)
	place.fill = o.get("fill", _fill)
	add_child(place)
	_planet()
	ship = ShipView.new()
	add_child(ship)
	model = str(o.get("model", g.vworld.hull_name()))
	ship.model = model
	if Refit.paint_into(ship.vox, PAINT, g.S, int(g.S.hull_id)):
		ship.coat = PAINT
	ship.model = g.damage.marks.of(ship.vox, model)
	long = ship.vox.size_of(model).x * g.vworld.hull_scale()
	place.rec.share_tints(g.vworld.layer)
	place.rec.lots = {}
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	high_d = 2100.0 if giant else maxf(long * 6.0, get_viewport_rect().size.y / maxf(0.2, float(g.zoom)) / (2.0 * FOV))
	side = float(o.get("side", (1.9 if giant else 2.2) if out else (1.12 if giant else 0.55)))       # leaving, you look back at it
	_lay()
	if o.has("dev_t"):
		t = float(o.dev_t)
		freeze = true
	_process(0.0)

## Everything the space layer has here, but for what flies loose (rocks, ore,
## drones): the place itself, those who call at it, your base.
func _fill(v):
	var wi := int(g.S.current)
	var c := _flat(path.sample_baked(0.0)) if path != null else Vector2(g.S.player)
	g.drawer.view = Rect2(c - Vector2.ONE * SEEN, Vector2.ONE * SEEN * 2.0)
	g.vworld.fx_q.clear()
	if g.vworld.has_station():
		g.vworld.draw_station(v, g.S.worlds[wi])
		for b in g.S.worlds[wi].structures:
			if g.vworld.has_struct(b) and not g.db.struct_by_key[b.key].has("field"):
				g.vworld.draw_struct(v, b)
	g.universe.draw_voxel(v, wi)
	g.exchange.draw_voxel(v, wi)
	g.traffic.draw_voxel(v, wi)
	var n: int = v.queue.size()
	g.combat_view.draw_voxel(v, wi)
	if pt.has("ship"):
		# space draws warships small, to fit a battle on the screen: beside yours this one has its true size
		for i in range(n, v.queue.size()):
			if (v.queue[i][2] as Vector2).distance_to(pt.c) < 60.0:
				v.queue[i][4] *= float(pt.grown)
				v.queue[i][9] *= float(pt.grown)
	g.vworld.fx_q.clear()

const TRUE_SIZE := {"frigate": 2.0, "destroyer": 2.8, "cruiser": 4.0, "battleship": 4.6, "carrier": 5.0, "dreadnought": 5.4}

## A ship lying still in space as a dock: you come alongside its nearer flank.
static func ship_port(game, o: Dictionary) -> Dictionary:
	var v = game.vworld.layer
	var look: Array = game.combat_view.hull_of(v, o)
	var grown := float(TRUE_SIZE.get(str(o.get("cls", "")), 1.2))
	var beam: float = v.size_of(str(look[0])).y * float(look[1]) * grown
	var c: Vector2 = o.p
	var dir := Vector2.from_angle(float(o.a) + PI * 0.5)
	if dir.dot((game.S.player as Vector2) - c) < 0.0:
		dir = -dir
	var mine: float = v.size_of(game.vworld.hull_name()).x * game.vworld.hull_scale()
	var bay := c + dir * (beam * 0.5 + mine * 0.52)
	return {"kind": "ship", "ship": int(o.id), "grown": grown, "c": c, "dir": dir, "door": bay + dir * 40.0, "entry": bay + dir * 560.0, "bay": bay, "face": (-dir).angle(), "a": dir.angle(), "hw": maxf(50.0, mine * 0.7), "model": "ship", "i": -9, "cls": []}

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _planet():
	var pv = g.planet_view
	if pv == null:
		return
	var off: Vector2 = ((g.S.player as Vector2) - pv.centre()) / maxf(1.0, pv.radius) * 0.35
	var at: Array = GroundPlaces.stand(pv.hd.material, off.limit_length(0.75), pv.look_tilt(0.0))
	place.over_planet(pv.hd, at[0], at[1])

## The line she flies: heights are over the plane she flies in, in space.
func _lay():
	path = Curve3D.new()
	path.bake_interval = 6.0
	var home := str(pt.kind) == "base"
	var up := long * 0.16 + 10.0                       # clear of a dock's floor
	var a: Vector2 = g.S.player
	var pts: Array = []
	if home:
		# in low over your own roofs, from the south, and down through the door
		var at: Vector2 = g.base_hull.door().at if pt.has("half") else pt.door
		var roof: float = g.base_hull.RISE + 60.0 if pt.has("half") else 40.0
		var h := roof + long * 0.3
		pts = [Vector3(at.x, h + 130.0, at.y + 760.0), Vector3(at.x, h + 60.0, at.y + 330.0), Vector3(at.x, h + 12.0, at.y + 70.0), Vector3(at.x, h - 6.0, at.y)]
	else:
		var dir: Vector2 = pt.dir
		var far: float = clampf((a - (pt.door as Vector2)).dot(dir), 380.0, 620.0) + float(pt.get("run", 0.0))
		var s: Vector2 = pt.door + dir * far
		if not out and a.distance_to(s) < 260.0:
			s = a
		var bay: Vector2 = pt.bay
		var d1: Vector2 = pt.door + dir * 150.0
		var d2: Vector2 = pt.door - dir * 20.0
		var line: Vector2 = bay + dir * minf(110.0, bay.distance_to(pt.door) * 0.5)
		pts = [Vector3(s.x, up + 26.0, s.y), Vector3(d1.x, up + 10.0, d1.y), Vector3(d2.x, up + 4.0, d2.y), Vector3(line.x, up + 2.0, line.y), Vector3(bay.x, up, bay.y)]
	if out and home:              # up through the door and away north, as she stood
		var low: Vector3 = pts[3]
		pts = [low, low + Vector3(0, 34, -10), low + Vector3(0, 80, -230), low + Vector3(0, 110, -560)]
	elif out:
		pts.reverse()
	for i in pts.size():
		var tan_: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]) * 0.5
		var l := (pts[i] as Vector3).distance_to(pts[maxi(i - 1, 0)])
		var r := (pts[i] as Vector3).distance_to(pts[mini(i + 1, pts.size() - 1)])
		var dirn := tan_.normalized()
		path.add_point(pts[i], -dirn * l * 0.33, dirn * r * 0.33)

func length_of() -> float:
	return float(way[way.size() - 1][0])

func _process(dt: float):
	if g == null or place == null:
		return
	place.pace(dt)
	dt = 0.0 if freeze else minf(dt, 0.05)
	clock += dt
	t += dt
	var end := length_of()
	var free := smoothstep(0.8, 2.4, t) * (1.0 - smoothstep(end - 3.0, end - 1.4, t))
	var dir: Vector2 = g.controls.move_vector() if g.controls != null else Vector2.ZERO
	steer_v = lerpf(steer_v, (dir.x if absf(dir.x) > 0.1 else clampf(-steer * 1.6, -0.6, 0.6)) * free, minf(1.0, dt * 3.0))
	steer = clampf(steer + steer_v * dt * 0.9, -1.0, 1.0) * (1.0 if free > 0.05 else 1.0 - minf(1.0, dt * 3.0))
	_show()
	hud.queue_redraw()
	if g.audio != null and g.audio.get("ship") != null and dt > 0.0:
		g.audio.ship.fly(clampf(ship.burn, 0.0, 1.0), false, 0.4)
	if t >= end:
		t = end                   # she holds here until the next scene is up
		if not done:
			done = true
			finished.emit()

## Heading, clockwise from north, of a way along the plan.
static func _turn(v: Vector3) -> float:
	return atan2(v.x, -v.z)

func _show():
	var vs := get_viewport_rect().size
	for c in [self, place, ship, hud]:
		c.size = vs
	var w: Array = PlanetFly.on(way.map(func(k): return [k[0], k[1], exp(float(k[2])), k[3], k[4], k[5]]), t)
	var whole := path.get_baked_length()
	var s := clampf(float(w[1]), 0.0, 1.0) * whole
	var p := path.sample_baked(s, true)
	var ahead := (path.sample_baked(minf(s + 8.0, whole), true) - path.sample_baked(maxf(s - 8.0, 0.0), true)).normalized()
	var home := str(pt.kind) == "base"
	var flat := Vector3(ahead.x, 0, ahead.z)
	var face := _turn(flat)
	if home:
		face = 0.0
	var f3 := Vector3(sin(face), 0, -cos(face))
	var side3 := Vector3(-f3.z, 0, f3.x)
	p += side3 * steer * long * 0.55
	# the camera
	var far := log(float(w[2]))                       # -1 over the bay, 0 behind, 1 overhead
	var near_d := long / (2.0 * FOV * CRUISE.z)
	var bay_d := long / (2.0 * FOV * over_long)
	var d := exp(lerpf(log(near_d), log(high_d) if far > 0.0 else log(bay_d), absf(far)))
	var yaw := face * float(w[4]) + side * float(w[5]) * _lean()
	var dip := deg_to_rad(float(w[3]) + (17.0 * (1.0 - minf(1.0, absf(far))) if home else 0.0))      # over your own roofs you look down on them
	var h3 := Vector3(sin(yaw), 0, -cos(yaw))
	var look := h3 * cos(dip) + Vector3.DOWN * sin(dip)
	var rgt := look.cross(Vector3.UP).normalized()
	var top := rgt.cross(look)
	var k := 1.0 - minf(1.0, absf(far))
	var at := Vector2(0.5 + (0.27 if giant else 0.09) * float(w[5]) * _lean(), lerpf(0.5, CRUISE.y, k))       # she moves over for it
	var asp := vs.x / maxf(vs.y, 1.0)
	var eye := p - look * d + top * (at.y - 0.5) * 2.0 * FOV * d - rgt * (at.x - 0.5) * 2.0 * FOV * d * asp
	_lights()
	place.look(eye, look, top)
	ship.at = at
	ship.long = long / (2.0 * FOV * d)
	ship.burn = clampf(lerpf(0.55, 0.15, float(w[1])) if not out else lerpf(0.9, 0.5, float(w[1])), 0.0, 1.4)
	ship.clock = clock
	var nose := (f3 + Vector3(0, clampf(ahead.y, -0.12, 0.2), 0)).normalized()
	var r := nose.cross(Vector3.UP).normalized()
	var up := r.cross(nose).rotated(nose, clampf(steer_v * 0.5, -0.5, 0.5))
	ship.pose(rgt, top, look, nose, up, place.sun)

## Which side the camera swings to: the one with more of the place on it.
func _lean() -> float:
	if pt.has("c") and pt.has("dir"):
		var d: Vector2 = pt.dir
		var x := (Vector2(pt.c) - Vector2(pt.door)).dot(d.orthogonal())
		var on := 1.0 if x >= -1.0 else -1.0
		if giant and absf(x) > 60.0:         # its hull lies beside the lane: stay out in the lane, clear of it
			return on * (-0.8 if out else 0.45)
		return on
	return 1.0

## The lane's own lights, running in.
func _lights():
	place.glows.clear()
	if not pt.has("dir"):
		return
	var dir: Vector2 = pt.dir
	var across := dir.orthogonal()
	var n := 9
	for i in n + 1:
		var q: Vector2 = (pt.door as Vector2) + dir * (g.exchange.LANE * i / n)
		var lit := int(clock * 6.0) % n == n - i
		for sx in [-1.0, 1.0]:
			var e: Vector2 = q + across * sx * float(pt.hw)
			place.glows.append([Vector3(e.x, 6.0, e.y), 44.0 if lit else 28.0, Color(1.0, 0.80, 0.42, 1.0 if lit else 0.75)])

func _txt(p: Vector2, s: String, n: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	hud.draw_string(g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font, p, s, align, w, g.ui.fs(n), col)

func _draw_hud():
	var s: float = g.ui.ui_scale
	var tl := Vector2(22, 22) * s
	var end := length_of()
	var word: String = ("CLEAR OF THE DOCK" if t > 2.2 else "LEAVING") if out else ("FINAL APPROACH" if t > end - 3.2 else "COMING IN")
	var nm := name_ + "  ·  " + spot_name
	HudKit.neon_box(Style.NEON, true, 0.72).draw(hud.get_canvas_item(), Rect2(tl - Vector2(10, 6) * s, Vector2(maxf(250.0, 24.0 + nm.length() * 8.5) * s, 56 * s)))
	_txt(tl + Vector2(0, 20) * s, word, 16, Style.NEON)
	_txt(tl + Vector2(0, 42) * s, nm, 8, Style.TEXT)
	if seen and not done:
		_txt(Vector2(0, hud.size.y - 38 * s), "Tap to skip" if g.touch else g.controls.prompt("use") + " skip", 8, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)

## Where she is along the way, on the plane she flies in.
func flat_at(k: float) -> Vector2:
	return _flat(path.sample_baked(path.get_baked_length() * k))

## Her heading at the end of it.
func last_way() -> Vector2:
	return (flat_at(1.0) - flat_at(0.97)).normalized()

func _input(event):
	if g == null or done or freeze or g.controls == null:
		return
	var tap: bool = g.touch and event is InputEventScreenTouch and event.pressed
	if tap or g.controls.hit(event, "use") or g.controls.hit(event, "interact"):
		if seen and t > 0.6:
			t = length_of()
		get_viewport().set_input_as_handled()
