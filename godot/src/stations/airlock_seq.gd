extends RefCounted
## Docking transition, drawn over the screen while the next scene loads:
## clamp arms swing in, the airlock's blast doors close (k = 0.5, the swap
## point: a pressure gauge cycles here for as long as loading takes), then
## the doors part on the new scene. Used both ways (dock and undock).

var duration := 2.4

const STEEL := Color("#2a323e")
const STEEL_HI := Color("#4a5566")
const EDGE := Color("#12161d")
const HAZ := Color("#e0a020")
const CYAN := Color("#56d8ff")

## Kit type (v0.28): Exo 2 for the title, Rajdhani Bold for the readout,
## instead of the engine's fallback font. Loaded once.
static var _title: Font
static var _body: Font

static func fonts():
	if _title == null:
		var exo := FontVariation.new()
		exo.base_font = load("res://assets/fonts/Exo2-Italic.ttf")
		exo.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
		_title = exo
		var caps := FontVariation.new()
		caps.base_font = load("res://assets/fonts/Rajdhani-Bold.ttf")
		caps.spacing_glyph = 2
		_body = caps

func draw(ci: Control, k: float, tr: Dictionary):
	var vs := ci.get_viewport_rect().size
	var t := float(tr.get("t", 0.0)) + float(tr.get("hold", 0.0))
	# door closure: 0 open .. 1 shut (shut across the middle of the sequence)
	var c := 0.0
	if k < 0.5:
		c = smoothstep(0.12, 0.42, k)
	else:
		c = 1.0 - smoothstep(0.6, 0.92, k)
	# clamp arms sweep in from the corners on the way in
	var arm := smoothstep(0.0, 0.25, k) if k < 0.5 else 1.0 - smoothstep(0.5, 0.75, k)
	if arm > 0.0:
		for s in [-1.0, 1.0]:
			var x0: float = vs.x * 0.5 + s * vs.x * (0.62 - 0.18 * arm)
			var pts := PackedVector2Array([Vector2(x0, -10), Vector2(x0 + s * 160, -10),
				Vector2(x0 + s * 160, vs.y + 10), Vector2(x0, vs.y + 10), Vector2(x0 - s * 40, vs.y * 0.5)])
			ci.draw_colored_polygon(pts, Color(STEEL, 0.85 * arm))
			ci.draw_line(Vector2(x0 - s * 40, vs.y * 0.5), Vector2(x0, -10), Color(HAZ, arm), 3.0)
			ci.draw_line(Vector2(x0 - s * 40, vs.y * 0.5), Vector2(x0, vs.y + 10), Color(HAZ, arm), 3.0)
	if c <= 0.0:
		return
	# blast doors from both sides
	var half := vs.x * 0.5 * c
	for s in [-1.0, 1.0]:
		var r := Rect2(0, 0, half, vs.y) if s < 0 else Rect2(vs.x - half, 0, half, vs.y)
		ci.draw_rect(r, STEEL)
		# heavy plating: darker frame bands, a lit kick strip, rivet rows
		ci.draw_rect(Rect2(r.position.x, 0, r.size.x, 54), EDGE.lerp(STEEL, 0.5))
		ci.draw_rect(Rect2(r.position.x, vs.y - 70, r.size.x, 70), EDGE.lerp(STEEL, 0.5))
		ci.draw_rect(Rect2(r.position.x, vs.y - 74, r.size.x, 4), Color(CYAN, 0.55))
		var rx: float = r.position.x + 30.0
		while rx < r.end.x - 20.0:
			for ry in [27.0, vs.y - 35.0]:
				ci.draw_circle(Vector2(rx, ry), 3.0, STEEL_HI)
			rx += 60.0
		# stencil on each leaf
		fonts()
		var f0: Font = _body
		var mid_x: float = r.position.x + r.size.x * 0.5
		ci.draw_string(f0, Vector2(mid_x - 160, vs.y * 0.24), "AIRLOCK  " + ("A" if s < 0 else "B"), HORIZONTAL_ALIGNMENT_CENTER, 320, 28, Color(STEEL_HI, 0.9))
		# panel seams and hazard edge
		var edge_x: float = r.position.x + (r.size.x if s < 0 else 0.0)
		for i in range(1, 6):
			var yy := vs.y * i / 6.0
			ci.draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), EDGE, 2.0)
		var stripe := 22.0
		var n := int(vs.y / stripe) + 2
		for i in range(n):
			var y0 := i * stripe - fmod(t * 40.0 * c, stripe * 2.0)
			if i % 2 == 0:
				var w := 18.0
				var x1 := edge_x - (w if s < 0 else 0.0)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x1, y0), Vector2(x1 + w, y0 + 10), Vector2(x1 + w, y0 + 10 + stripe * 0.6), Vector2(x1, y0 + stripe * 0.6)]), HAZ)
		ci.draw_line(Vector2(edge_x, 0), Vector2(edge_x, vs.y), STEEL_HI, 3.0)
	if c < 0.98:
		return
	# shut: the cycle readout (keeps animating while the scene loads)
	fonts()
	var font: Font = _title
	var cx := vs.x * 0.5
	var cy := vs.y * 0.5
	var spin := t * 2.2
	ci.draw_circle(Vector2(cx, cy), 64, EDGE)
	ci.draw_arc(Vector2(cx, cy), 58, 0, TAU, 64, STEEL_HI, 3.0)
	var fill := fmod(t * 0.9, 1.0)
	ci.draw_arc(Vector2(cx, cy), 48, -PI * 0.5, -PI * 0.5 + TAU * fill, 48, CYAN, 6.0)
	for i in range(8):
		var a := spin + i * TAU / 8.0
		ci.draw_line(Vector2(cx, cy) + Vector2.from_angle(a) * 22, Vector2(cx, cy) + Vector2.from_angle(a) * 34, Color(HAZ, 0.4 + 0.6 * float(i == int(t * 8.0) % 8)), 3.0)
	var title := str(tr.get("label", "DOCKING"))
	var sub := "CYCLING AIRLOCK  ·  PRESSURE %d kPa" % int(lerpf(0.0, 101.0, fill))
	ci.draw_string(font, Vector2(cx - 300, cy + 100), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(1, 0.86, 0.55))
	ci.draw_string(_body, Vector2(cx - 300, cy + 126), sub, HORIZONTAL_ALIGNMENT_CENTER, 600, 12, Color(0.7, 0.85, 1.0))
