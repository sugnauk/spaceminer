extends Control
## Native minimap: asteroid density, sectors, station and structures, fleet
## vehicles by role, formations, the player and the waypoint. Click to set a
## waypoint (autopilot engages).

var g
var t := 0.0

const ROLE_COL := {"miner": "#76e4ca", "collector": "#6fbcff", "robot": "#f6a573", "transport": "#e1cf82", "minehauler": "#bc9ef9",
	"capital": "#f48389", "refiner": "#f3b778", "platform": "#b8f0ff"}

func _init(game):
	g = game
	custom_minimum_size = Vector2(176, 176)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Minimap: click to set a waypoint (autopilot). Q resumes autopilot."

func _process(dt):
	t += dt
	if t > 0.1:
		t = 0.0
		queue_redraw()

func scale_f() -> float:
	# the map shows the station's stretch of ring: about the band width around it
	var rg: Dictionary = g.rocks.ring(int(g.S.current))
	return (size.x * 0.5 - 6.0) / (float(rg.w) + 900.0)

## The map follows the player, so it works anywhere in the (large) system.
func focus() -> Vector2:
	return Vector2(g.S.player)

func to_map(p: Vector2) -> Vector2:
	return size * 0.5 + (p - focus()) * scale_f()

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		g.set_waypoint(focus() + (e.position - size * 0.5) / scale_f())
		accept_event()

func inside(p: Vector2) -> bool:
	return p.distance_to(size * 0.5) < size.x * 0.5 - 5.0

func _draw():
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var c := size * 0.5
	var R := size.x * 0.5 - 2.0
	draw_circle(c, R, Color(0.04, 0.055, 0.08, 0.92))
	draw_arc(c, R, 0, TAU, 48, Color("#3d4859"), 2.0)
	var magnetic: bool = g.db.planets[wi].env.has("magnetic") and not g.ship.st.get("shielded", false)
	var s := scale_f()
	var rg: Dictionary = g.rocks.ring(wi)
	var pc := Color(g.db.planets[wi].color)
	var cc := to_map(rg.c)
	# planet and ring band, painted in cells so they stay inside the map disc
	var pr := float(rg.r) * 0.5 * s
	var rin := float(rg["in"]) * s
	var rout := float(rg.out) * s
	var band_a: float = 0.12 * (1.0 - g.rocks.clearance(wi) * 0.8)
	var cell := 4.0
	var cn := int(R / cell)
	for y in range(-cn, cn + 1):
		for x in range(-cn, cn + 1):
			var q := c + Vector2(x, y) * cell
			if q.distance_to(c) > R - 3.0:
				continue
			var d := q.distance_to(cc)
			if d < pr:
				var lit := clampf(((q - cc) / pr).dot(Vector2(-0.6, -0.6)) + 0.4, 0.0, 1.0)
				draw_rect(Rect2(q - Vector2(2, 2), Vector2(cell, cell)), pc.darkened(0.6 - lit * 0.35))
			elif d > rin and d < rout:
				draw_rect(Rect2(q - Vector2(2, 2), Vector2(cell, cell)), Color(0.75, 0.68, 0.55, band_a))
	draw_arc(c, R, 0, TAU, 48, Color("#4b5768"), 2.0)
	# orange bezel ticks at the cardinal points, like the concept sheet gauges
	for k in range(4):
		var ang := k * PI / 2.0 - PI / 4.0
		draw_arc(c, R + 1.0, ang - 0.12, ang + 0.12, 6, Color("#f39a2b"), 3.0)
	# asteroid concentration heat map
	var bins := {}
	var fo := focus()
	var span := (R + 6.0) / s
	for r in w.rocks:
		var rp: Vector2 = r.p - fo
		if absf(rp.x) > span or absf(rp.y) > span:
			continue
		var b := Vector2i(floori(rp.x * s / 6.0), floori(rp.y * s / 6.0))
		bins[b] = int(bins.get(b, 0)) + int(r.amount)
	for b in bins:
		var v := clampf(float(bins[b]) / 60.0, 0.15, 1.0)
		var p := c + Vector2(b) * 6.0
		if p.distance_to(c) > R - 4.0:
			continue
		if magnetic:
			p += Vector2(randf_range(-3, 3), randf_range(-3, 3))
		draw_rect(Rect2(p, Vector2(6, 6)), Color(0.75, 0.68, 0.55, v * 0.55))
	for r in w.rocks:
		if not inside(to_map(r.p)):
			continue
		if r.has("layers"):
			var p := to_map(r.p)
			draw_arc(p, 5.0, 0, TAU, 12, Color("#ffd27a"), 2.0)
		elif r.rare and (g.ship.st.get("reveal", false) or g.ship.spec("hunting") >= 2):
			draw_rect(Rect2(to_map(r.p) - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ffce69"))
	for o in w.ore:
		var p := to_map(o.p)
		if not inside(p):
			continue
		draw_rect(Rect2(p, Vector2(1, 1)), Color(g.db.res(int(o.type)).color))
	var hub := to_map(Vector2.ZERO)
	if inside(hub):
		draw_rect(Rect2(hub - Vector2(3, 3), Vector2(6, 6)), Color("#75d8c2"))
	else:
		# edge pointer back to the station
		var hp := c + (hub - c).normalized() * (R - 6.0)
		draw_circle(hp, 3.0, Color("#75d8c2"))
	for b in w.structures:
		if not inside(to_map(b.p)):
			continue
		draw_rect(Rect2(to_map(b.p) - Vector2(2, 2), Vector2(4, 4)), Color(g.db.struct_by_key[b.key].color))
	var n := 0
	for u in w.units:
		if float(u.get("transit", 0.0)) > 0.0:
			continue
		n += 1
		if n > 500:
			break
		var role: String = g.fleet.role(u)
		var p := to_map(u.p)
		if not inside(p):
			continue
		var sz := 2.0 if role in ["capital", "platform"] else 1.0
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz) + Vector2.ONE), Color(ROLE_COL.get(role, "#ffffff")))
	# open points of interest: hollow diamonds, edge pips when off the map
	for poi in g.discoveries.open(wi):
		var q := to_map(poi.p)
		var pc2 := Color(g.discoveries.KINDS[poi.kind].col)
		if not inside(q):
			q = c + (q - c).normalized() * (R - 5.0)
			pc2.a = 0.55
		draw_polyline(PackedVector2Array([q + Vector2(0, -3), q + Vector2(3, 0), q + Vector2(0, 3), q + Vector2(-3, 0), q + Vector2(0, -3)]), pc2, 1.0)
	# active jobs (every board): diamonds, edge pips when off the map; the
	# tracked one is bigger, pulses and has a line from you (mission_marks.gd)
	var MM = preload("res://src/ui/mission_marks.gd")
	var tk: String = g.marks.tracked_key()
	var mk := maxf(1.0, size.x / 176.0)     # the Local tab shows this map much bigger
	var tr: Dictionary = {}
	for js in g.marks.on_planet(wi):
		if js.p == null:
			continue
		if str(js.key) == tk:
			tr = js
			continue
		var jq := to_map(js.p)
		var jc: Color = js.col
		if not inside(jq):
			jq = c + (jq - c).normalized() * (R - 5.0)
			jc.a = 0.6
		MM.diamond(self, jq, 3.5 * mk, jc, true, 1.0)
	if not tr.is_empty():
		var tq := to_map(tr.p)
		var pl := to_map(g.S.player)
		var off := not inside(tq)
		if off:
			tq = c + (tq - c).normalized() * (R - 6.0)
		if inside(pl):
			draw_line(pl, tq, Color(MM.MISSION, 0.35), 1.0)
		var pulse := 1.0 + 0.5 * sin(g.time * 5.0)
		MM.diamond(self, tq, (5.0 + pulse) * mk, Color(MM.MISSION, 0.75 if off else 1.0), false, 1.5)
		MM.diamond(self, tq, 2.0 * mk, MM.MISSION, true, 1.0)
	else:
		var tt: Dictionary = g.marks.tracked()
		if not tt.is_empty() and int(tt.wi) != wi:
			# tracked job on another planet: say where along the bottom of the disc
			var nm := str(g.db.planets[int(tt.wi)].name).to_upper()
			draw_string(g.ui.ui_bold, Vector2(0, size.y - 18), "MISSION: " + nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(MM.MISSION, 0.9))
	if g.waypoint != null:
		var wp := to_map(g.waypoint)
		draw_arc(wp, 4.0, 0, TAU, 10, Color("#ffe08a"), 1.5)
	var pp := to_map(g.S.player)
	if not inside(pp):
		pp = c + (pp - c).normalized() * (size.x * 0.5 - 7.0)
	var f := float(g.S.facing)
	var tri := PackedVector2Array([pp + Vector2.from_angle(f) * 6.0, pp + Vector2.from_angle(f + 2.5) * 4.0, pp + Vector2.from_angle(f - 2.5) * 4.0])
	draw_colored_polygon(tri, Color.WHITE)
	if magnetic:
		draw_string(g.ui.ui_bold, Vector2(8, size.y - 6), "SENSOR STORM", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(1, 0.6, 0.6, 0.6 + 0.4 * sin(g.time * 6)))
