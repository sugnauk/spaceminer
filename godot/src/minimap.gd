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
	return (size.x * 0.5 - 6.0) / (float(g.db.planets[int(g.S.current)].radius) + 300.0)

func to_map(p: Vector2) -> Vector2:
	return size * 0.5 + p * scale_f()

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		g.set_waypoint((e.position - size * 0.5) / scale_f())
		accept_event()

func _draw():
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var c := size * 0.5
	var R := size.x * 0.5 - 2.0
	draw_circle(c, R, Color(0.03, 0.06, 0.1, 0.9))
	draw_arc(c, R, 0, TAU, 48, Color("#2c4a66"), 2.0)
	var magnetic: bool = g.db.planets[wi].env.has("magnetic") and not g.ship.st.get("shielded", false)
	var s := scale_f()
	var PR := float(g.db.planets[wi].radius)
	var pc := Color(g.db.planets[wi].color)
	draw_arc(c, PR * 0.75 * s, 0, TAU, 48, Color(0.75, 0.68, 0.55, 0.08 * (1.0 - g.rocks.clearance(wi) * 0.8)), PR * 0.5 * s)
	draw_circle(c, PR * 0.62 * s, pc.darkened(0.45))
	draw_circle(c - Vector2(1, 1) * PR * 0.12 * s, PR * 0.48 * s, pc.darkened(0.2))
	for k in range(8):
		var a := k * TAU / 8.0
		draw_line(c + Vector2.from_angle(a) * float(g.db.planets[wi].radius) * 0.45 * s, c + Vector2.from_angle(a) * R, Color(0.4, 0.6, 0.8, 0.15), 1.0)
	# asteroid concentration heat map
	var bins := {}
	for r in w.rocks:
		var b := Vector2i(floori(r.p.x * s / 6.0), floori(r.p.y * s / 6.0))
		bins[b] = int(bins.get(b, 0)) + int(r.amount)
	for b in bins:
		var v := clampf(float(bins[b]) / 60.0, 0.15, 1.0)
		var p := c + Vector2(b) * 6.0
		if magnetic:
			p += Vector2(randf_range(-3, 3), randf_range(-3, 3))
		draw_rect(Rect2(p, Vector2(6, 6)), Color(0.75, 0.68, 0.55, v * 0.55))
	for r in w.rocks:
		if r.has("layers"):
			var p := to_map(r.p)
			draw_arc(p, 5.0, 0, TAU, 12, Color("#ffd27a"), 2.0)
		elif r.rare and (g.ship.st.get("reveal", false) or g.ship.spec("hunting") >= 2):
			draw_rect(Rect2(to_map(r.p) - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ffce69"))
	for o in w.ore:
		var p := to_map(o.p)
		draw_rect(Rect2(p, Vector2(1, 1)), Color(g.db.res(int(o.type)).color))
	draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color("#75d8c2"))
	for b in w.structures:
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
		var sz := 2.0 if role in ["capital", "platform"] else 1.0
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz) + Vector2.ONE), Color(ROLE_COL.get(role, "#ffffff")))
	if g.waypoint != null:
		var wp := to_map(g.waypoint)
		draw_arc(wp, 4.0, 0, TAU, 10, Color("#ffe08a"), 1.5)
	var pp := to_map(g.S.player)
	var f := float(g.S.facing)
	var tri := PackedVector2Array([pp + Vector2.from_angle(f) * 6.0, pp + Vector2.from_angle(f + 2.5) * 4.0, pp + Vector2.from_angle(f - 2.5) * 4.0])
	draw_colored_polygon(tri, Color.WHITE)
	if magnetic:
		draw_string(g.ui.font, Vector2(8, size.y - 6), "SENSOR STORM", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 0.6, 0.6, 0.6 + 0.4 * sin(g.time * 6)))
