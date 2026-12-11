extends Node2D
## Screen-space parallax backdrop: nebula, star layers, distant galaxies,
## the current planet (with lights that grow with clearance), its moon and
## rings, and drifting dust. Layers move at different rates with the camera.

const P = preload("res://src/procgen.gd")

var g
var planet_i := -1
var planet_tex: Texture2D
var glow_tex: Texture2D
var lights_tex: Texture2D
var ring_tex: Texture2D
var moon_tex: Texture2D
var nebula_tex: Texture2D
var galaxy_tex: Array = []
var stars_far: Array = []
var stars_mid: Array = []
var dust: Array = []
var sys_i := -1
var base_col := Color("#070b14")
var cache := {}

func _init(game):
	g = game
	var rng := RandomNumberGenerator.new()
	rng.seed = 881
	for i in range(320):
		stars_far.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf()])
	for i in range(140):
		stars_mid.append([Vector2(rng.randf() * 1024, rng.randf() * 1024), rng.randf()])
	for i in range(70):
		dust.append(Vector2(rng.randf() * 1024, rng.randf() * 1024))

func _ready():
	set_planet(int(g.S.current))

func set_planet(i: int):
	if i == planet_i:
		return
	planet_i = i
	var p: Dictionary = g.db.planets[i]
	if not cache.has(i):
		var img := P.planet(p.type, int(p.seed), 200, Color(p.color))
		var moon := P.planet("rogue" if i % 2 == 0 else "frozen", int(p.seed) + 7, 34)
		var entry := {"base": ImageTexture.create_from_image(img.base), "glow": ImageTexture.create_from_image(img.glow),
			"lights": ImageTexture.create_from_image(img.lights), "moon": ImageTexture.create_from_image(moon.base)}
		if p.type == "gas" or p.get("rings", 0) == 1:
			entry["ring"] = ImageTexture.create_from_image(P.ring(200, int(p.seed), Color(p.get("land", "#ead9a6"))))
		cache[i] = entry
	var e: Dictionary = cache[i]
	planet_tex = e.base
	glow_tex = e.glow
	lights_tex = e.lights
	moon_tex = e.moon
	ring_tex = e.get("ring", null)
	var si: int = int(p.system)
	if si != sys_i:
		sys_i = si
		var s: Dictionary = g.db.systems[si]
		var cols: Array = []
		for c in s.nebula:
			cols.append(Color(c).lightened(0.15))
		nebula_tex = ImageTexture.create_from_image(P.nebula(cols, 40 + si * 17, 320, 180))
		base_col = Color(s.nebula[0]).darkened(0.82)
		galaxy_tex.clear()
		for k in range(3):
			galaxy_tex.append(ImageTexture.create_from_image(P.galaxy(si * 10 + k, 40, Color(s.star))))

func wrap_pos(p: Vector2, off: Vector2, size: Vector2) -> Vector2:
	return Vector2(fposmod(p.x - off.x, size.x), fposmod(p.y - off.y, size.y))

func _draw():
	if g.camera == null:
		return
	var vs := get_viewport_rect().size
	var cam: Vector2 = g.camera.position
	var motion := 0.4 if g.settings.get("motion", false) else 1.0
	draw_rect(Rect2(Vector2.ZERO, vs), base_col)
	# nebula: very slow
	if nebula_tex:
		var sc := maxf(vs.x / 320.0, vs.y / 180.0) * 1.25
		var off := -cam * 0.015 * motion
		draw_texture_rect(nebula_tex, Rect2(off - vs * 0.12, Vector2(320, 180) * sc), false, Color(1, 1, 1, 0.9))
	var tile := Vector2(1024, 1024)
	var far := cam * 0.05 * motion
	for s in stars_far:
		var p: Vector2 = wrap_pos(s[0], far, tile)
		if p.x < vs.x and p.y < vs.y:
			draw_rect(Rect2(p, Vector2.ONE), Color(0.55, 0.65, 0.8, 0.35 + 0.3 * float(s[1])))
	for k in range(galaxy_tex.size()):
		var gp = wrap_pos(Vector2(180 + k * 420, 120 + k * 260), cam * 0.03 * motion, Vector2(1400, 900))
		draw_texture_rect(galaxy_tex[k], Rect2(gp, Vector2(80, 80)), false, Color(1, 1, 1, 0.55))
	draw_planet(vs, cam, motion)
	var mid := cam * 0.25 * motion
	for s in stars_mid:
		var p: Vector2 = wrap_pos(s[0], mid, tile)
		if p.x < vs.x and p.y < vs.y:
			var tw := 0.5 + 0.5 * sin(g.time * (1.0 + float(s[1]) * 2.0) + float(s[1]) * 20.0)
			draw_rect(Rect2(p, Vector2(2, 2)), Color(0.8, 0.88, 1.0, 0.35 + 0.45 * tw))
	var dp := cam * 0.6 * motion
	for d in dust:
		var p: Vector2 = wrap_pos(d, dp, tile)
		if p.x < vs.x and p.y < vs.y:
			draw_rect(Rect2(p, Vector2(1, 1)), Color(0.7, 0.6, 0.5, 0.25))

func draw_planet(vs: Vector2, cam: Vector2, motion: float):
	if planet_tex == null:
		return
	# integer multiples of the texture keep every planet pixel the same size
	var size := 200.0 * maxf(1.0, roundf(vs.y * 0.85 / 200.0))
	var centre := Vector2(vs.x * 0.74, vs.y * 0.3) - cam * 0.03 * motion
	var rect := Rect2(centre - Vector2(size, size) / 2.0, Vector2(size, size))
	var p: Dictionary = g.db.planets[planet_i]
	var clear: float = g.rocks.clearance(planet_i)
	if ring_tex:
		# back half of the ring
		var rr := Rect2(centre - Vector2(size, size * 0.5), Vector2(size * 2, size))
		draw_texture_rect_region(ring_tex, Rect2(rr.position, Vector2(rr.size.x, rr.size.y / 2)), Rect2(0, 0, 400, 100), Color(1, 1, 1, 0.8))
	draw_texture_rect(planet_tex, rect, false, Color(0.74, 0.78, 0.88))
	var pulse := 0.65 + 0.35 * sin(g.time * 1.3)
	draw_texture_rect(glow_tex, rect, false, Color(1, 1, 1, pulse))
	# civilisation spreads across the night side as the belt is cleared
	if clear > 0.05:
		draw_texture_rect(lights_tex, rect, false, Color(1, 1, 1, clampf(clear * 1.2, 0.0, 1.0)))
	if ring_tex:
		var rr2 := Rect2(centre - Vector2(size, size * 0.5), Vector2(size * 2, size))
		draw_texture_rect_region(ring_tex, Rect2(rr2.position + Vector2(0, rr2.size.y / 2), Vector2(rr2.size.x, rr2.size.y / 2)), Rect2(0, 100, 400, 100), Color(1, 1, 1, 0.9))
	# orbital habitat ring once the belt is fully cleared
	if g.S.worlds[planet_i].done:
		var n := 36
		for k in range(n):
			var a = k * TAU / n + g.time * 0.02
			var q := centre + Vector2(cos(a) * size * 0.62, sin(a) * size * 0.16)
			if sin(a) > -0.2 or cos(a) * cos(a) > 0.3:
				draw_rect(Rect2(q - Vector2(2, 2), Vector2(4, 4)), Color("#9fb3c8"))
				if (k + int(g.time * 2)) % 6 == 0:
					draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color("#ffe08a"))
	var ring: Dictionary = g.S.mega.get("industrial_ring", {})
	if not ring.is_empty() and int(ring.planet) == planet_i:
		var stages: int = g.db.mega_by_key["industrial_ring"].stages.size()
		var frac := float(ring.stage) / stages
		var segs := 48
		for k in range(int(segs * frac)):
			var a := k * TAU / segs
			var q := centre + Vector2(cos(a) * size * 0.72, sin(a) * size * 0.22)
			draw_rect(Rect2(q - Vector2(3, 2), Vector2(6, 4)), Color("#d0b080"))
	# moon
	var ma = g.time * 0.02 + planet_i
	var mp := centre + Vector2(cos(ma) * size * 0.85, sin(ma) * size * 0.3) - cam * 0.02 * motion
	if moon_tex:
		draw_texture_rect(moon_tex, Rect2(mp - Vector2(34, 34), Vector2(68, 68)), false, Color(0.85, 0.85, 0.9) if sin(ma) > 0 else Color(0.6, 0.6, 0.7))
	var s: Dictionary = g.db.systems[sys_i]
	draw_circle(Vector2(vs.x * 0.05, vs.y * 0.08) - cam * 0.005, 3.0, Color(s.star))
	draw_circle(Vector2(vs.x * 0.05, vs.y * 0.08) - cam * 0.005, 9.0, Color(Color(s.star), 0.2))
