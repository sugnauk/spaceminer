extends RefCounted
## How the editions of a Broadside card look (album.gd EDITIONS), drawn with the
## card: back() under the ship, ship() the picture itself, over() on top of it.
## `r` is the part of the card with the picture, `t` runs for the ones that shine.

const Art := preload("res://src/broadside/ship_art.gd")
const Ships := preload("res://src/broadside/ships.gd")

const SHINY := ["foil", "holo", "legendary"]     # drawn again as they move
const GOLD := Color("#f6c75a")
static var cup_look := "cast"   # the Champion edition: "enamel", "cast" or "glass"
## The makers' colours: [field, line], by how the maker's name begins.
const MAKERS := {
	"Optimus": ["#5a4708", "#ffd21f"], "Atlas": ["#1d4a2c", "#8fe0a0"], "Helix": ["#1c4a63", "#bdf0ff"], "Umbra": ["#2c1a48", "#a06bff"],
	"Corvane": ["#16285c", "#e6c04c"], "WarTech": ["#4c1418", "#ff5a5a"], "Tidewright": ["#0e4a48", "#58e6d8"], "Halcyon": ["#5a1518", "#ffe2a0"],
	"System": ["#173a6b", "#7fc4ff"], "The Oruun": ["#3f2368", "#d9b0ff"], "Oruun": ["#3f2368", "#f3e39a"], "The Thessil": ["#123f2a", "#7be0a8"],
	"Aurelian": ["#5a4a20", "#fff0c4"], "Rustbanner": ["#54290f", "#ff9a48"], "Vharr": ["#520c1a", "#ff5a78"], "Pirates": ["#2a1012", "#ff4a44"],
	"Your": ["#54300c", "#ffb05a"], "The guild": ["#3a2a12", "#e6b060"],
}

## Where a maker's ships are seen: the places in ship_art.gd (tools/broadside_places.py),
## by turns, every other time the other way round.
const PLACES := {
	"Optimus": [0, 17, 1, 2, 14], "Atlas": [3, 4, 5, 13, 0], "Helix": [6, 7, 8, 2, 4], "Umbra": [9, 10, 11, 19, 4],
	"Corvane": [12, 14, 7, 13, 4], "WarTech": [15, 16, 17, 1, 12], "Tidewright": [18, 5, 6, 13], "Halcyon": [19, 20, 10, 13],
	"System": [14, 13, 12, 8], "The Oruun": [23, 9, 11], "Oruun": [23], "The Thessil": [5, 23, 18],
	"Aurelian": [20, 13, 17, 12, 15], "Rustbanner": [21, 16, 0, 3, 1], "Vharr": [22, 1, 10, 15, 9], "Pirates": [16, 21, 1, 10],
	"Your": [13, 3, 14, 0, 4, 8], "The guild": [0, 21],
}

static var _places := {}         # number -> Texture2D
static var _where := {}          # id -> [picture, turned round]
static var _shine := {}          # "foil", "holo", "legendary" -> a band of light, twice as wide as it is shown
static var _soft: GradientTexture2D

static func maker(brand: String) -> Array:
	for k in MAKERS:
		if brand.begins_with(k):
			return [Color(MAKERS[k][0]), Color(MAKERS[k][1])]
	return [Color("#2a313c"), Color("#aab6c4")]

static func edge(ed: String, d: Dictionary, plain: Color) -> Color:
	match ed:
		"foil": return Color("#d7e2ee")
		"holo": return Color("#c9b6ff")
		"blueprint": return Color("#7fb8ff")
		"full": return Color("#b9a8f0")
		"maker": return maker(str(d.brand))[1]
		"scarred": return Color("#6d5a4c")
		"signed", "legendary", "first", "cup": return GOLD
	return plain

static func _sheen(kind: String) -> ImageTexture:
	if not _shine.has(kind):
		var im := Image.create(128, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(128):
				var u := fposmod((x + y * 0.5) / 64.0, 1.0)
				var c: Color
				if kind == "holo":
					c = Color.from_hsv(u, 0.65, 1.0, 0.2 + 0.12 * sin(u * TAU * 3.0))
				else:
					var a := pow(absf(sin(u * PI)), 14.0) * 0.5 + pow(absf(sin(u * PI + 0.7)), 40.0) * 0.4
					c = Color(1, 1, 1, a) if kind == "foil" else Color(1.0, 0.86, 0.45, a * 0.8)
				im.set_pixel(x, y, c)
		_shine[kind] = ImageTexture.create_from_image(im)
	return _shine[kind]

static func soft() -> GradientTexture2D:
	if _soft == null:
		_soft = GradientTexture2D.new()
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64
		_soft.height = 64
		var gr := Gradient.new()
		gr.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_soft.gradient = gr
	return _soft

static func _glow(ci: CanvasItem, p: Vector2, w: float, col: Color, r: Rect2):
	var q := Rect2(p - Vector2(w, w * 0.6), Vector2(w, w * 0.6) * 2.0)
	var c := q.intersection(r)
	if c.has_area():
		ci.draw_texture_rect_region(soft(), c, Rect2((c.position - q.position) / q.size * 64.0, c.size / q.size * 64.0), col)

## The place behind a ship; `light` 1 is its full brightness.
static func place(ci: CanvasItem, r: Rect2, d: Dictionary, light := 0.74):
	var id := str(d.id)
	if not _where.has(id):
		var n := {}
		for k in Ships.ids():
			var c := Ships.card(k)
			var l: Array = [13, 8, 3, 10]
			for b in PLACES:
				if str(c.brand).begins_with(b):
					l = PLACES[b]
					break
			var i: int = n.get(l, 0)
			n[l] = i + 1
			_where[str(k)] = [l[i % l.size()], (i / l.size()) % 2 == 1]
	var at: Array = _where.get(id, [13, false])
	if not _places.has(at[0]):
		var im := Art.read("@%d" % at[0])
		_places[at[0]] = ImageTexture.create_from_image(im) if im != null else null
	if _places[at[0]] == null:
		return
	var all := Vector2(Art.CELL)
	var s := Vector2(minf(all.x, all.y * r.size.x / r.size.y), minf(all.y, all.x * r.size.y / r.size.x))
	var o := (all - s) * 0.5
	ci.draw_texture_rect_region(_places[at[0]], Rect2(r.position, r.size * Vector2(-1.0 if at[1] else 1.0, 1.0)), Rect2(o, s).grow(-0.5), Color(light, light, light))

static func clear():
	_places.clear()

static func back(ci: CanvasItem, r: Rect2, d: Dictionary, ed: String):
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(d.id))
	match ed:
		"foil":
			ci.draw_rect(r, Color("#3a4552"))
			_glow(ci, r.get_center(), r.size.x * 0.6, Color(0.85, 0.93, 1.0, 0.35), r)
		"holo":
			ci.draw_rect(r, Color("#262040"))
			_glow(ci, r.position + r.size * Vector2(0.3, 0.4), r.size.x * 0.5, Color(0.4, 0.9, 1.0, 0.4), r)
			_glow(ci, r.position + r.size * Vector2(0.75, 0.6), r.size.x * 0.5, Color(1.0, 0.45, 0.85, 0.4), r)
		"blueprint":
			ci.draw_rect(r, Color("#0f2f66"))
			var step := maxf(6.0, r.size.x / 16.0)
			for i in range(1, int(r.size.x / step) + 1):
				ci.draw_rect(Rect2(r.position.x + i * step, r.position.y, 1, r.size.y), Color(0.6, 0.8, 1.0, 0.24 if i % 4 == 0 else 0.1))
			for i in range(1, int(r.size.y / step) + 1):
				ci.draw_rect(Rect2(r.position.x, r.position.y + i * step, r.size.x, 1), Color(0.6, 0.8, 1.0, 0.24 if i % 4 == 0 else 0.1))
		"full":
			place(ci, r, d, 1.0)
		"maker":
			var m := maker(str(d.brand))
			ci.draw_rect(r, m[0])
			var w := r.size.x * 0.16
			for i in range(3):             # the yard's stripes, leaning
				var x := r.position.x + r.size.x * 0.52 + i * w * 1.35
				var lean := r.size.y * 0.5
				var pts := PackedVector2Array([Vector2(x + lean * 0.5, r.position.y), Vector2(x + lean * 0.5 + w, r.position.y), Vector2(x - lean * 0.5 + w, r.end.y), Vector2(x - lean * 0.5, r.end.y)])
				for q in Geometry2D.intersect_polygons(pts, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
					ci.draw_colored_polygon(q, Color(m[1], 0.5 - i * 0.14))
		"scarred":
			ci.draw_rect(r, Color("#2a2320"))
			for i in range(4):
				_glow(ci, r.position + r.size * Vector2(rng.randf(), rng.randf()), r.size.x * rng.randf_range(0.15, 0.3), Color(0.0, 0.0, 0.0, 0.75), r)
		"signed":
			ci.draw_rect(r, Color("#23304a"))
			_glow(ci, r.get_center(), r.size.x * 0.6, Color(1.0, 0.85, 0.5, 0.2), r)
		"first":
			ci.draw_rect(r, Color("#54482f"))
			_glow(ci, r.get_center(), r.size.x * 0.65, Color(1.0, 0.93, 0.74, 0.55), r)
		"cup":
			_champion(ci, r, d)
		"legendary":
			ci.draw_rect(r, Color("#38250a"))
			var c := r.get_center()
			var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
			for i in range(14):
				var a := TAU * i / 14.0 + 0.1
				for q in Geometry2D.intersect_polygons(PackedVector2Array([c, c + Vector2.from_angle(a) * r.size.x, c + Vector2.from_angle(a + 0.2) * r.size.x]), box):
					ci.draw_colored_polygon(q, Color(1.0, 0.8, 0.35, 0.2))
			_glow(ci, c, r.size.x * 0.5, Color(1.0, 0.8, 0.4, 0.6), r)

## The Champion's ground, three ways.
static func _champion(ci: CanvasItem, r: Rect2, d: Dictionary):
	var c := r.get_center()
	var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var k := r.size.x / 140.0
	match cup_look:
		"enamel":                    # deep blue enamel, orbits let in in gold
			ci.draw_rect(r, Color("#101c46"))
			_glow(ci, c, r.size.x * 0.55, Color(0.35, 0.5, 1.0, 0.5), r)
			for i in range(4):
				var pts := PackedVector2Array()
				for j in range(65):
					pts.append(c + (Vector2.from_angle(TAU * j / 64.0) * Vector2(r.size.x * (0.2 + i * 0.13), r.size.y * (0.16 + i * 0.12))).rotated(-0.32))
				for q in Geometry2D.intersect_polyline_with_polygon(pts, box):
					ci.draw_polyline(q, Color(GOLD, 0.85 - i * 0.12), (1.5 if i == 2 else 0.9) * k, true)
				ci.draw_circle(pts[(9 + i * 23) % 64].clamp(r.position + Vector2(4, 4) * k, r.end - Vector2(4, 4) * k), (2.6 if i == 2 else 1.8) * k, GOLD, true, -1.0, true)
		"cast":                      # struck like a medal
			ci.draw_rect(r, Color("#1b1510"))
			_glow(ci, c, r.size.x * 0.6, Color(1.0, 0.72, 0.3, 0.4), r)
			for i in range(48):
				var a := TAU * i / 48.0
				var u := Vector2.from_angle(a)
				ci.draw_line(c + u * r.size.y * 0.41, c + u * r.size.y * (0.47 if i % 4 else 0.45), Color(GOLD, 0.6), (0.8 if i % 4 else 2.0) * k, true)
			ci.draw_arc(c, r.size.y * 0.39, 0, TAU, 64, Color(GOLD, 0.8), 1.2 * k, true)
		"glass":                     # a window of coloured glass, leaded in gold
			ci.draw_rect(r, Color("#0b1230"))
			var cols := [Color("#1d4fa3"), Color("#7a2f8f"), Color("#c2542d"), Color("#1c8a86"), Color("#d79a2b"), Color("#26398c"), Color("#a92f4e"), Color("#2f8f5a")]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(d.id)) + 3
			var o := c + r.size * Vector2(-0.18, 0.12)
			var cuts: Array = [0.0]
			for i in range(11):
				cuts.append(cuts.back() + rng.randf_range(0.75, 1.3))
			for ring in [[0.0, 0.3], [0.3, 0.62], [0.62, 2.0]]:
				for i in range(11):
					var a0: float = cuts[i] / cuts[11] * TAU + ring[0] * 0.5
					var a1: float = cuts[i + 1] / cuts[11] * TAU + ring[0] * 0.5
					var w0: float = ring[0] * r.size.x * 0.6
					var w1: float = ring[1] * r.size.x * 0.6
					var am := (a0 + a1) * 0.5
					var pane := PackedVector2Array([o + Vector2.from_angle(a0) * w0, o + Vector2.from_angle(a0) * w1, o + Vector2.from_angle(am) * w1 * 1.04, o + Vector2.from_angle(a1) * w1, o + Vector2.from_angle(a1) * w0])
					if ring[0] == 0.0:
						pane = PackedVector2Array([o, pane[1], pane[2], pane[3]])
					var col: Color = cols[(i * 3 + int(ring[1] * 10.0) + rng.randi() % 2) % cols.size()]
					col = col.lerp(Color("#ffd98a"), 0.45 * (1.0 - minf(1.0, ring[1]))).darkened(0.12 + 0.2 * rng.randf())
					for q in Geometry2D.intersect_polygons(pane, box):
						ci.draw_colored_polygon(q, col)
						var line: PackedVector2Array = q.duplicate()
						line.append(q[0])
						ci.draw_polyline(line, Color("#2a1c0c"), 1.9 * k, true)
						ci.draw_polyline(line, Color(GOLD, 0.75), 0.8 * k, true)
			_glow(ci, o, r.size.x * 0.42, Color(1.0, 0.88, 0.6, 0.5), r)

## The ship's picture in the place `at`; mirrored for the other side.
static func ship(ci: CanvasItem, g, at: Rect2, d: Dictionary, ed: String, tint := Color.WHITE, flip := false):
	var tex: Texture2D = Art.drawn(g, d) if ed == "blueprint" else (Art.large(g, d) if at.size.x > 280.0 else Art.pic(g, d))
	if tex == null:
		return
	if ed == "cup" and cup_look == "cast":
		tex = Art.cast(g, d)
	if ed == "scarred":
		tint *= Color(0.72, 0.64, 0.6)
	var part := Art.view(d, ed == "full")
	part = Rect2(part.position / Vector2(Art.CELL) * tex.get_size(), part.size / Vector2(Art.CELL) * tex.get_size())
	ci.draw_texture_rect_region(tex, Rect2(at.position, at.size * Vector2(-1.0 if flip else 1.0, 1.0)), part, tint)

static func over(ci: CanvasItem, g, r: Rect2, d: Dictionary, ed: String, t: float):
	match ed:
		"foil", "holo", "legendary":
			var w := 64.0
			var x := fposmod(t * 14.0 + hash(str(d.id)) % 64, 64.0)
			ci.draw_texture_rect_region(_sheen(ed), r, Rect2(x, 0, w, minf(64.0, w * r.size.y / r.size.x)))
		"scarred":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(d.id)) + 7
			var k := r.size.x / 120.0
			for i in range(3):               # raked by something, three lines at a time
				var p := r.position + r.size * Vector2(rng.randf_range(0.2, 0.55), rng.randf_range(0.15, 0.6))
				var dir := Vector2(rng.randf_range(0.16, 0.3) * r.size.x, rng.randf_range(0.05, 0.3) * r.size.y)
				for j in range(3):
					var a := p + Vector2(j * 1.5, j * 3.4) * k
					var e := (a + dir * (1.0 - j * 0.22)).clamp(r.position, r.end)
					var mid := a.lerp(e, 0.4)
					var wide := dir.orthogonal().normalized() * 0.9 * k
					ci.draw_colored_polygon(PackedVector2Array([a, mid + wide, e, mid - wide]), Color(0.05, 0.04, 0.035, 0.9))
					ci.draw_line(a + Vector2(0, k), e + Vector2(0, k), Color(1.0, 0.86, 0.7, 0.4), 0.5 * k)
			for i in range(3):               # shot holes
				var p := r.position + r.size * Vector2(rng.randf_range(0.3, 0.7), rng.randf_range(0.3, 0.7))
				ci.draw_circle(p, r.size.x * 0.034, Color(0.1, 0.07, 0.06, 0.55))
				ci.draw_circle(p, r.size.x * 0.02, Color("#0a0706"))
				ci.draw_arc(p, r.size.x * 0.02, 0.4, 2.6, 8, Color(1.0, 0.7, 0.4, 0.7), 0.6)
		"signed":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(d.name))
			var pts := PackedVector2Array()
			var w := r.size.x * 0.5
			var h := r.size.y * 0.13
			var o := Vector2(r.end.x - w - r.size.x * 0.05, r.end.y - h * 1.5)
			var fr := rng.randf_range(4.0, 6.0)
			for i in range(49):
				var u := i / 48.0
				var tall := (1.7 if i < 9 else (0.75 + 0.45 * sin(u * 31.0 + rng.seed % 7))) * (1.0 - u * 0.55)
				pts.append(o + Vector2(u * w + cos(u * fr * TAU) * h * 0.5, sin(u * fr * TAU) * h * tall - u * h * 0.6))
			ci.draw_polyline(pts, Color(0, 0, 0, 0.55), 2.2, true)
			ci.draw_polyline(pts, GOLD, 1.2, true)
			ci.draw_line(o + Vector2(w * 0.1, h * 1.15), o + Vector2(w, h * 0.7), GOLD, 1.0, true)
		"first":
			var c := r.position + Vector2(r.size.x * 0.115, r.size.x * 0.115)
			var w := r.size.x * 0.09
			var pts := PackedVector2Array()
			for i in range(24):
				pts.append(c + Vector2.from_angle(TAU * i / 24.0) * w * (1.0 if i % 2 else 0.86))
			ci.draw_colored_polygon(pts, Color("#8c1f22"))
			ci.draw_arc(c, w * 0.72, 0, TAU, 24, GOLD, 1.0)
			var f: Font = g.ui.ui_bold
			ci.draw_string(f, c + Vector2(-w, w * 0.32), "1st", HORIZONTAL_ALIGNMENT_CENTER, w * 2.0, maxi(5, int(w * 0.85)), Color("#ffe9b8"))
	if ed == "cup":                  # the cup's own seal
		var w := r.size.x * 0.07
		var c := r.end - Vector2(w, w) * 1.35
		ci.draw_circle(c + Vector2(0, w * 0.14), w, Color(0, 0, 0, 0.5), true, -1.0, true)
		ci.draw_circle(c, w, GOLD, true, -1.0, true)
		ci.draw_circle(c, w * 0.84, Color("#14204a"), true, -1.0, true)
		var pts := PackedVector2Array()
		for q in [[-0.44, -0.46], [0.44, -0.46], [0.36, 0.0], [0.12, 0.24], [0.1, 0.4], [0.32, 0.54], [-0.32, 0.54], [-0.1, 0.4], [-0.12, 0.24], [-0.36, 0.0]]:
			pts.append(c + Vector2(q[0], q[1]) * w)
		ci.draw_colored_polygon(pts, GOLD)
		for s in [-1.0, 1.0]:
			ci.draw_arc(c + Vector2(s * 0.44, -0.24) * w, w * 0.2, 0, TAU, 12, GOLD, w * 0.1, true)
	if ed in ["legendary", "signed", "first", "cup"]:
		var l := r.size.x * (0.14 if ed == "legendary" else 0.07)
		var th := 2.0 if ed == "legendary" else 1.0
		for c in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]:
			ci.draw_line(c[0], c[0] + Vector2(l * c[1], 0), GOLD, th)
			ci.draw_line(c[0], c[0] + Vector2(0, l * c[2]), GOLD, th)
