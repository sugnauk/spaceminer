extends Control
## Zoomable galaxy map. Galaxy level shows every star system (locked ones
## included, as long-term goals); scroll in or click a system for its planets
## with clearance, infrastructure, fleets, resources and production.

const P = preload("res://src/procgen.gd")

var g
var zoom := 0.0          # 0 = galaxy, 1 = system
var zoom_target := 0.0
var sys_sel := 0
var planet_sel := -1
var pan := Vector2.ZERO
var thumbs := {}
var on_select: Callable

const SYS_POS := [Vector2(-0.32, 0.18), Vector2(-0.05, -0.22), Vector2(0.22, 0.12), Vector2(0.36, -0.28), Vector2(0.05, 0.32)]

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	sys_sel = g.db.system_of(int(g.S.current))
	planet_sel = int(g.S.current)
	zoom = 1.0
	zoom_target = 1.0

func _process(dt):
	zoom = lerpf(zoom, zoom_target, minf(1.0, dt * 6.0))
	queue_redraw()

func thumb(pi: int) -> Texture2D:
	if not thumbs.has(pi):
		var p: Dictionary = g.db.planets[pi]
		thumbs[pi] = ImageTexture.create_from_image(P.planet(p.type, int(p.seed), 40, Color(p.color)).base)
	return thumbs[pi]

func sys_screen(si: int) -> Vector2:
	return size * 0.5 + SYS_POS[si] * size + pan

func planet_screen(pi: int) -> Vector2:
	var p: Dictionary = g.db.planets[pi]
	var s: Dictionary = g.db.systems[int(p.system)]
	var k := pi - int(s.first)
	var n := int(s.count)
	var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, n - 1)
	var a = k * 2.1 + g.time * 0.03 / (1.0 + k * 0.4)
	return size * 0.5 + Vector2(cos(a) * r * 1.35, sin(a) * r * 0.75)

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_target = 1.0
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_target = 0.0
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if zoom_target < 0.5:
				for si in range(g.db.systems.size()):
					if e.position.distance_to(sys_screen(si)) < 40.0:
						sys_sel = si
						zoom_target = 1.0
						planet_sel = int(g.db.systems[si].first)
						if on_select.is_valid():
							on_select.call()
			else:
				var s: Dictionary = g.db.systems[sys_sel]
				for pi in range(int(s.first), int(s.first) + int(s.count)):
					if e.position.distance_to(planet_screen(pi)) < 24.0:
						planet_sel = pi
						if on_select.is_valid():
							on_select.call()
		accept_event()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT and zoom_target < 0.5:
		pan += e.relative
		accept_event()

func _draw():
	var f: Font = g.ui.ui_bold
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07))
	for i in range(160):
		var p := Vector2(fposmod(i * 131.0, size.x), fposmod(i * 71.0 + i * i * 0.3, size.y))
		draw_rect(Rect2(p, Vector2.ONE), Color(0.7, 0.8, 1.0, 0.3 + 0.3 * sin(i + g.time)))
	var a := 1.0 - zoom
	if a > 0.02:
		# galaxy level: systems, routes and lock state
		for si in range(g.db.systems.size() - 1):
			draw_line(sys_screen(si), sys_screen(si + 1), Color(0.5, 0.6, 0.8, 0.25 * a), 2.0)
		for si in range(g.db.systems.size()):
			var s: Dictionary = g.db.systems[si]
			var p := sys_screen(si)
			var open: bool = g.progress.system_open(si)
			var col := Color(s.star)
			for k in range(3):
				draw_circle(p, 40.0 - k * 10.0, Color(Color(s.nebula[k % s.nebula.size()]), 0.35 * a))
			draw_circle(p, 7.0, Color(col, a if open else 0.35 * a))
			draw_circle(p, 14.0, Color(col, 0.25 * a))
			var cleared := 0
			for pi in range(int(s.first), int(s.first) + int(s.count)):
				if g.S.worlds[pi].done:
					cleared += 1
			draw_string(f, p + Vector2(-60, 34), s.name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 120, g.ui.fs(16), Color(1, 1, 1, a))
			var sub := str(cleared) + "/" + str(s.count) + " cleared" if open else "LOCKED"
			draw_string(f, p + Vector2(-60, 50), sub, HORIZONTAL_ALIGNMENT_CENTER, 120, g.ui.fs(8), Color(0.8, 0.9, 1.0, a) if open else Color(1, 0.6, 0.5, a))
			if si == g.db.system_of(int(g.S.current)):
				draw_arc(p, 20.0, 0, TAU, 24, Color(0.5, 1, 0.8, a), 2.0)
		draw_string(f, Vector2(10, 20), "GALAXY  (click a system, scroll in to zoom, right-drag to pan)", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(0.7, 0.8, 0.9, a))
	if zoom > 0.02:
		var s: Dictionary = g.db.systems[sys_sel]
		var c := size * 0.5
		draw_circle(c, 18.0, Color(Color(s.star), zoom))
		draw_circle(c, 34.0, Color(Color(s.star), 0.2 * zoom))
		for pi in range(int(s.first), int(s.first) + int(s.count)):
			var k := pi - int(s.first)
			var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, int(s.count) - 1)
			draw_arc(c, 1.0, 0, TAU, 2, Color(0, 0, 0, 0))
			var pts := PackedVector2Array()
			for j in range(49):
				var ang := j * TAU / 48.0
				pts.append(c + Vector2(cos(ang) * r * 1.35, sin(ang) * r * 0.75))
			draw_polyline(pts, Color(0.4, 0.5, 0.7, 0.25 * zoom), 1.0)
		for pi in range(int(s.first), int(s.first) + int(s.count)):
			var p := planet_screen(pi)
			var open: bool = g.progress.planet_open(pi)
			var w: Dictionary = g.S.worlds[pi]
			var tex := thumb(pi)
			draw_texture_rect(tex, Rect2(p - Vector2(20, 20), Vector2(40, 40)), false, Color(1, 1, 1, zoom if open else 0.35 * zoom))
			if pi == int(g.S.current):
				draw_arc(p, 26.0, 0, TAU, 24, Color(0.5, 1, 0.8, zoom), 2.0)
			if pi == planet_sel:
				draw_arc(p, 30.0, 0, TAU, 24, Color(1, 0.88, 0.54, zoom), 1.0)
			var clear: float = g.rocks.clearance(pi)
			draw_string(f, p + Vector2(-50, 34), g.db.planets[pi].name, HORIZONTAL_ALIGNMENT_CENTER, 100, g.ui.fs(8), Color(1, 1, 1, zoom))
			if open or w.done:
				draw_rect(Rect2(p + Vector2(-20, 38), Vector2(40, 3)), Color(0.1, 0.15, 0.2, zoom))
				draw_rect(Rect2(p + Vector2(-20, 38), Vector2(40 * clear, 3)), Color(0.48, 0.88, 0.48, zoom))
				# infrastructure + fleet markers
				var units: int = w.units.size()
				if units > 0:
					draw_string(f, p + Vector2(22, -12), str(units) + "v", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(0.46, 0.9, 0.8, zoom))
				if not w.structures.is_empty():
					draw_string(f, p + Vector2(22, -2), str(w.structures.size()) + "s", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(0.75, 0.62, 0.97, zoom))
				var j := 0
				for r in g.db.planets[pi].resources:
					draw_rect(Rect2(p + Vector2(-20 + j * 6, 44), Vector2(4, 4)), Color(Color(g.db.res(int(r)).color), zoom))
					j += 1
			else:
				draw_string(f, p + Vector2(-50, 44), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, 100, g.ui.fs(8), Color(1, 0.6, 0.5, zoom))
		draw_string(f, Vector2(10, 20), s.name.to_upper() + "  (scroll out for the galaxy)", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(0.7, 0.8, 0.9, zoom))
