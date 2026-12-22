extends RefCounted
## Map > Landing (v0.29 planet landings): choose a landing site from orbit.
## The planet and its moons as lit HD globes (shaders/globe_hd.gdshader) with
## their site markers, and the site list: what each site is, who keeps the
## law there, which hull sizes can land, the fee, and Land. The rules and
## the descent live in src/planets/landing.gd (g.landing).
##   preload("res://src/planets/site_map.gd").build(ui, body)

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const GLOBE := preload("res://shaders/globe_hd.gdshader")
const Biomes := preload("res://src/planets/biomes.gd")
const Weather := preload("res://src/planets/weather.gd")

## Marker shape and colour by site kind.
const MARKS := {"city": ["square", Style.GOLD], "lz": ["square", Style.GOOD], "outpost": ["diamond", Style.GOLD], "camp": ["triangle", Style.BAD],
	"crash": ["cross", Style.ACCENT], "ore": ["circle", Style.CYAN], "cave": ["circle", Style.BAD], "bunker": ["triangle", Style.GOLD]}

static func build(ui, body: VBoxContainer):
	var g = ui.g
	var L = g.landing
	if L == null:
		return
	var wi := int(g.S.current)
	var bl: Array = L.bodies(wi)
	var w: float = clampf(ui.content_size().x - 30.0, 360.0, 1100.0)
	if bl.is_empty():
		body.add_child(Kit.text(ui, "title", "NO LANDING SITES HERE", Style.DIM))
		body.add_child(ui.wrap_lbl("Every system's capital planet has a city to land at, and Terra's moon Selka has its own sites. Gas giants are never landable; more worlds open later.", 8, Style.DIM, minf(w, 640.0)))
		body.add_child(ui.btn("Galaxy map", func(): ui.open("galaxy"), false, "", 8))
		return
	var p: Dictionary = g.db.planets[wi]
	var si: int = g.db.system_of(wi)
	var head := VBoxContainer.new()
	head.add_child(Kit.text(ui, "display", str(p.name).to_upper() + "  ·  LANDING SITES", Color.WHITE))
	var sec: String = g.universe.security_name(si) if g.get("universe") != null else ""
	var env: String = str(g.db.data.ENV.get(str(p.type), {}).get("label", str(p.type)))
	head.add_child(ui.lbl("%s  ·  %s  ·  %s  ·  atmosphere: entry %d s" % [str(g.db.systems[si].name), sec, env, 10], 8, Style.GOLD))
	body.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var side: float = clampf(minf(w * 0.4, ui.content_size().y - 120.0), 240.0, 560.0)
	var view := GlobeView.new(ui, bl, side)
	row.add_child(view)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = clampf(w - side - 44.0, 280.0, 560.0)
	list.add_theme_constant_override("separation", 6)
	row.add_child(list)
	var hid := int(g.S.hull_id)
	var h: Dictionary = g.db.hull(hid)
	var cls: String = L.hull_cls(hid)
	list.add_child(Kit.text(ui, "heading", "Sites  ·  %s (%s hull)" % [str(h.name), cls], Style.CYAN))
	if L.needs_shuttle(hid):
		list.add_child(ui.wrap_lbl("Your %s stays in orbit: a landing-zone shuttle takes you down (the fee covers it)." % str(h.name), 8, Style.GOLD, list.custom_minimum_size.x))
	var here: String = L.in_corridor()
	for b in bl:
		var bk: String = b.key
		list.add_child(ui.lbl(("%s  ·  %s" % [str(b.name).to_upper(), "moon, airless" if b.airless else "planet, atmosphere"]), 8, Style.DIM))
		for s in L.sites_on(bk):
			list.add_child(_site_row(ui, g, L, s, here == bk, list.custom_minimum_size.x))
	var foot: Label = ui.wrap_lbl("L hulls land at a landing zone's large pad only (the Harrow dropship also at camps and outposts, and any L hull carrying a ground rover at wild sites). XL and X hulls take the shuttle from orbit to landing zones. Landing zones charge a fee; outposts and wild sites are free.", 8, Style.DIM, list.custom_minimum_size.x)
	list.add_child(foot)
	list.add_child(ui.lbl("Fly into a landing zone (the dashed ring in flight) and press " + g.controls.prompt("use") + " to land  ·  the site you pick here becomes the default", 8, Style.DIM))

static func _site_row(ui, g, L, s: Dictionary, in_corr: bool, w: float) -> Control:
	var key := str(s.key)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", preload("res://src/ui/hud_kit.gd").neon_box(MARKS.get(str(s.kind), ["", Style.CYAN])[1], false, 0.55, 8.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var name_l: Label = Kit.text(ui, "strong", str(s.get("name", key)), Color.WHITE)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	# hull sizes that can land here
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 4)
	for c in ["S", "M", "L"]:
		var ok: bool = L.CLS_RANK[c] <= int(L.CLS_RANK.get(str(s.get("max_cls", "M")), 1))
		if c == "L" and str(s.get("kind", "")) in L.ROUGH_KINDS and g.sites.kit.has_rover():
			ok = true
		sizes.add_child(ui.lbl(c, 8, Style.GOOD if ok else Color(Style.DIM, 0.45)))
	if str(s.get("kind", "")) in ["lz", "city"]:
		sizes.add_child(ui.lbl("XL", 8, Style.GOLD))
	top.add_child(sizes)
	var kind: String = L.KIND_NAMES.get(str(s.get("kind", "")), str(s.get("kind", "")))
	var law: String = L.LAW_NAMES.get(str(s.get("law", "")), str(s.get("law", "")))
	var fee: float = L.fee(s)
	var info := "%s  ·  %s  ·  %s" % [kind, law, ("fee %s CR" % g.fmt(fee)) if fee > 0.0 else "free"]
	if int(L.st().visited.get(key, 0)) > 0:
		info += "  ·  visited"
	v.add_child(ui.lbl(info, 8, Style.DIM))
	if str(s.get("kind", "")) != "city":
		v.add_child(ui.lbl("Biome: " + Biomes.title(s), 8, Color("#9fd08a")))
	# v0.84 surface weather: the forecast at the site (src/planets/weather.gd)
	if Weather.kind_of(s) != "":
		var ws: Dictionary = Weather.state(s, float(g.S.get("play_time", 0.0)))
		v.add_child(ui.lbl("Weather: " + Weather.forecast(s, float(g.S.get("play_time", 0.0))), 8, Color("#ffb347") if float(ws.strength) > 0.0 else Style.DIM))
	v.add_child(ui.wrap_lbl(str(s.get("desc", "")), 8, Style.TEXT, w - 40.0))
	var why: String = L.lock(key)
	var label: String = "Land here" if in_corr else "Fly to the landing zone"
	if str(L.st().target) == key and not in_corr:
		label = "Landing zone marked: fly in"
	var b: Button = ui.btn(label if why == "" else why, func(): L.choose(key), why != "", why, 8)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(b)
	return box

## The globes: the planet large, its moons small in the corner, site markers
## on both (seeded spots on the visible face). Click a marker to land there.
class GlobeView extends Control:
	var ui
	var g
	var bodies: Array = []
	var globes: Array = []          # [ColorRect, centre, radius, body key]
	var marks: Array = []           # [pos, site]
	var hover := ""
	var over: Control               # markers and labels, drawn above the globes

	func _init(owner_ui, bl: Array, side: float):
		ui = owner_ui
		g = owner_ui.g
		bodies = bl
		custom_minimum_size = Vector2(side, side)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var main_r := side * 0.36
		var moon_r := side * 0.11
		var k := 0
		for b in bodies:
			var big: bool = b.kind == "planet" or bodies.size() == 1
			var r: float = main_r if big else moon_r
			var c: Vector2 = Vector2(side * 0.42, side * 0.44) if big else Vector2(side - moon_r * 1.2, side - moon_r * 2.0 - k * moon_r * 3.0)
			if not big:
				k += 1
			var rect := ColorRect.new()
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var m := ShaderMaterial.new()
			m.shader = GLOBE
			m.set_shader_parameter("biome", 1 if b.airless else 0)
			m.set_shader_parameter("atmo", 0.0 if b.airless else 1.0)
			m.set_shader_parameter("seed", 2.0 + float(str(b.key).hash() % 17) * 0.3)
			m.set_shader_parameter("body", 0.86)
			rect.material = m
			var half: float = r / 0.86
			rect.position = c - Vector2(half, half)
			rect.size = Vector2(half, half) * 2.0
			add_child(rect)
			globes.append([rect, c, r, str(b.key)])
			for s in g.landing.sites_on(str(b.key)):
				var rng := RandomNumberGenerator.new()
				rng.seed = int(s.get("seed", 1)) * 7 + 3
				# seeded spot on the visible face, kept apart from the others
				var at := c
				for _try in 16:
					var a := rng.randf() * TAU
					var rr := sqrt(rng.randf()) * 0.72
					at = c + Vector2.from_angle(a) * rr * r
					var clear := true
					for o in marks:
						if (o[0] as Vector2).distance_to(at) < maxf(r * 0.38, 26.0):
							clear = false
					if clear:
						break
				marks.append([at, s, big])
		over = Control.new()
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.set_anchors_preset(Control.PRESET_FULL_RECT)
		over.draw.connect(_draw_marks)
		add_child(over)

	func _process(_dt):
		for gl in globes:
			(gl[0].material as ShaderMaterial).set_shader_parameter("time", g.time)
		queue_redraw()
		over.queue_redraw()

	func _gui_input(e):
		if e is InputEventMouseMotion:
			hover = ""
			for m in marks:
				if (m[0] as Vector2).distance_to(e.position) < 14.0:
					hover = str(m[1].key)
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			for m in marks:
				if (m[0] as Vector2).distance_to(e.position) < 14.0:
					g.landing.choose(str(m[1].key))
					accept_event()
					return

	func _draw():
		var f: Font = ui.ui_bold
		for gl in globes:
			var b: Dictionary = {}
			for x in bodies:
				if x.key == gl[3]:
					b = x
			var c: Vector2 = gl[1]
			var r: float = gl[2]
			var lw: float = maxf(r * 2.0, 120.0)
			var lx: float = clampf(c.x - lw * 0.5, 0.0, size.x - lw)
			draw_string(f, Vector2(lx, c.y + r + 22.0), str(b.get("name", "")).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, lw, ui.fs(8), Style.WHITE)
			draw_string(f, Vector2(lx, c.y + r + 38.0), "moon · airless" if b.get("airless", false) else "atmosphere", HORIZONTAL_ALIGNMENT_CENTER, lw, ui.fs(8) - 2, Style.DIM)
			if g.landing.in_corridor() == str(gl[3]):
				draw_arc(c, r * 1.08, 0, TAU, 96, Color(Style.GOOD, 0.7), 2.0)

	## Site markers on top of the globe shaders. Planet sites carry their
	## names; the small moon's only when hovered or marked, so they never
	## crowd the corner.
	func _draw_marks():
		var f: Font = ui.ui_bold
		var tgt := str(g.landing.st().target)
		var used: Array = []            # label rects so far: names never overlap
		for gl in globes:
			var gr: float = gl[2]
			used.append(Rect2(gl[1] + Vector2(-gr, gr + 6.0), Vector2(gr * 2.0, 36.0)))
		for m in marks:
			used.append(Rect2(m[0] - Vector2(9, 9), Vector2(18, 18)))
		var marker_n := used.size()
		for mi in marks.size():
			var m: Array = marks[mi]
			var p: Vector2 = m[0]
			var s: Dictionary = m[1]
			var mk: Array = MARKS.get(str(s.get("kind", "")), ["circle", Style.CYAN])
			var col: Color = mk[1]
			var hot: bool = hover == str(s.key) or tgt == str(s.key)
			var sz := 7.0 if not hot else 9.0
			match str(mk[0]):
				"square":
					over.draw_rect(Rect2(p - Vector2(sz, sz) * 0.8, Vector2(sz, sz) * 1.6), col)
				"diamond":
					over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -sz), p + Vector2(sz, 0), p + Vector2(0, sz), p + Vector2(-sz, 0)]), col)
				"triangle":
					over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -sz), p + Vector2(sz, sz * 0.8), p + Vector2(-sz, sz * 0.8)]), col)
				"cross":
					over.draw_line(p - Vector2(sz, sz), p + Vector2(sz, sz), col, 3.0)
					over.draw_line(p + Vector2(-sz, sz), p + Vector2(sz, -sz), col, 3.0)
				_:
					over.draw_circle(p, sz * 0.8, col)
			if hot:
				over.draw_arc(p, sz * 2.0, 0, TAU, 32, Color(col, 0.8), 1.5)
			if not m[2] and not hot:
				continue
			var label := str(s.get("name", ""))
			var tw: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ui.fs(8)).x
			# labels stay inside the view and off each other and the markers:
			# right of the marker, else left, else a row lower or higher
			var at := p + Vector2(12, -11)
			var best := INF
			for cand in [p + Vector2(12, -11), p + Vector2(-20 - tw, -11), p + Vector2(12, 9), p + Vector2(-20 - tw, 9), p + Vector2(12, -31), p + Vector2(-20 - tw, -31)]:
				var rc := Rect2(cand, Vector2(tw + 8, 18))
				if rc.position.x < 0.0 or rc.end.x > size.x:
					continue
				var cost := 0.0             # overlap area; markers count double
				for ui_i in used.size():
					if ui_i == marker_n - marks.size() + mi:
						continue
					var u: Rect2 = used[ui_i]
					var o := rc.intersection(u)
					cost += o.get_area() * (3.0 if ui_i >= globes.size() and ui_i < marker_n else 1.0)
				if cost < best - 0.5:
					best = cost
					at = cand
			used.append(Rect2(at, Vector2(tw + 8, 18)))
			var lr := Rect2(at, Vector2(tw + 8, 18))
			over.draw_line(p, Vector2(clampf(p.x, lr.position.x, lr.end.x), clampf(p.y, lr.position.y, lr.end.y)), Color(col, 0.6), 1.0)
			over.draw_rect(Rect2(at, Vector2(tw + 8, 18)), Color(0.02, 0.03, 0.06, 0.72))
			over.draw_string(f, at + Vector2(4, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, ui.fs(8), col.lerp(Color.WHITE, 0.2))
