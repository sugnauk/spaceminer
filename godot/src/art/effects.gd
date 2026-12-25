extends RefCounted
## World effects: beams, shots, cargo transfers, particles, debris, sparks,
## explosions, screen shake and flash, floating text, and stepping them each
## frame. Split out of game.gd, which keeps forwarders with the same names.

const Game := preload("res://game.gd")

var g: Game

func _init(game):
	g = game

func add_beam(a: Vector2, b: Vector2, col: Color, w: float, kind: String, own := false):
	if g.beams.size() < 600:
		g.beams.append([a, b, col, w, kind, own])


func add_shot(d: Dictionary):
	if g.shots.size() < 300:
		d["life"] = 2.0
		g.shots.append(d)


func add_transfer(a: Vector2, b: Vector2):
	if g.transfers.size() < 200:
		g.transfers.append([a, b, 0.25])

## Particle kinds: 0 chip (square), 1 spark (glowing streak along its
## velocity), 2 smoke (soft puff that swells and fades), 3 ember (glowing dot).


func part(p: Vector2, v: Vector2, life: float, col: Color, size := 2.0, kind := 0):
	if g.settings.get("motion", false) and randf() < 0.6:
		return
	var d := {"p": p, "v": v, "life": life, "max": life, "col": col, "s": size, "k": kind}
	if g.parts.size() < 1400:
		g.parts.append(d)
	else:
		g.parts[g.part_i] = d
		g.part_i = (g.part_i + 1) % g.parts.size()


func res_color(t: int) -> Color:
	return Color(g.db.res(t).color) if t >= 0 else Color("#9fe8ff")


func fx_debris(p: Vector2, dir: Vector2, t: int, n: int):
	for i in range(n):
		g.part(p, dir.rotated(randf_range(-0.8, 0.8)) * randf_range(30, 110), randf_range(0.3, 0.9), g.res_color(t).darkened(randf() * 0.4), randf_range(1.5, 3.0))
	# a little rock dust with every chip
	if randf() < 0.5:
		g.part(p, dir * randf_range(8, 20), randf_range(0.5, 0.9), Color("#8a8590"), 3.0, 2)


func fx_spark(p: Vector2, col: Color, power: float):
	var n := clampi(int(log(power + 1.0)), 1, 2)
	for i in range(n):
		g.part(p, Vector2.from_angle(randf() * TAU) * randf_range(50, 160), randf_range(0.08, 0.22), col.lightened(0.5), 1.2, 1)
	# molten glow where the beam bites
	if randf() < 0.2:
		g.part(p, Vector2.ZERO, 0.15, col.lightened(0.3), 3.5, 3)

## Rocks (rock = true) burst smaller: the voxel layer throws real cubes for
## them, so the 2D chips, smoke and rings stay light and don't hide the view.


## seated: it goes off against something (blasts.gd add()), z up its side.
func fx_explosion(p: Vector2, size: float, t: int, rock := false, seated := false, z := 0.0):
	# a ship or a warhead: a 3D fireball (blasts.gd), sparks and scraps
	if not rock and size >= 8.0 and g.blasts.add(p, size * 0.95, 0.0, z, "ball", Vector2.ZERO, seated):
		if size >= 34.0:
			g.blasts.shock(p, size * 3.2)
		g.blasts.scraps(p, size, clampi(int(size * 0.25), 2, 12))
		for i in range(clampi(int(size * 0.3), 2, 16)):
			g.part(p, Vector2.from_angle(randf() * TAU) * randf_range(120, 200 + size * 4), randf_range(0.2, 0.5), Color("#ffd58a"), 2.0, 1)
		return
	var k := 0.5 if rock else 1.0
	var n := clampi(int(size * 0.8 * k), 4, 50)
	var solid: bool = rock and g.strikes.on()      # its dust cloud is a model (art/strikes.gd)
	if solid:
		n /= 2
	for i in range(n):
		g.part(p + Vector2.from_angle(randf() * TAU) * randf() * size * 0.5, Vector2.from_angle(randf() * TAU) * randf_range(20, 40 + size * 3), randf_range(0.3, 1.0), g.res_color(t) if randf() < 0.6 else Color("#6d6873"), randf_range(2.0, 4.0))
	# hot sparks flung outwards
	for i in range(clampi(int(size * 0.3 * k), 2, 16)):
		g.part(p, Vector2.from_angle(randf() * TAU) * randf_range(120, 200 + size * 4), randf_range(0.2, 0.5), Color("#ffd58a"), 2.0, 1)
	if solid:
		return
	# smoke that lingers after the flash
	for i in range(clampi(int(size * 0.15 * k), 1, 8)):
		g.part(p + Vector2.from_angle(randf() * TAU) * randf() * size * 0.4, Vector2.from_angle(randf() * TAU) * randf_range(6, 18), randf_range(0.8, 1.6), Color("#55505c"), size * randf_range(0.25, 0.45) * (0.7 if rock else 1.0), 2)
	# fireball core, then the shockwave
	g.rings.append({"p": p, "r": size * 0.2, "max": size * (0.55 if rock else 0.9), "life": 0.28, "col": Color("#ffb347"), "fill": true})
	g.rings.append({"p": p, "r": size * 0.4, "max": size * (1.2 if rock else 1.8), "life": 0.45 if not rock else 0.35, "col": Color("#fff2c8")})


func shake(a: float):
	g.shake_amt = minf(18.0, g.shake_amt + a * float(g.settings.get("shake", 1.0)) * (0.3 if g.settings.get("motion", false) else 1.0))


func flash(col: Color, a: float):
	if g.settings.get("flash", true):
		g.flash_col = Color(col, a)


func float_text(p: Vector2, text: String, col: Color):
	if g.floats.size() < 60:
		g.floats.append({"p": p, "text": text, "col": col, "life": 1.4})


func on_collect(t: int, n: int, pos: Vector2):
	g.S.stats.mined = int(g.S.stats.get("mined", 0)) + n
	g.progress.collected(t, n, pos)
	g.museum.mined(t)
	var r: int = g.db.rarity(t)
	if g.db.is_money(t):
		# money ores read gold (they sell at a station); crafting ores keep their material colour
		g.float_text(pos + Vector2(randf_range(-10, 10), -24), "+" + str(n) + " " + g.db.res(t).name, Color("#ffd27a"))
	else:
		g.float_text(pos + Vector2(randf_range(-10, 10), -24), "+" + str(n) + " " + g.db.res(t).name, g.db.rarity_color(r) if r >= 1 else g.res_color(t))
	g.audio.play("collect", pos, -10.0 + r * 2.0)
	g.industry.flow_of(int(g.S.current)).mined = float(g.industry.flow_of(int(g.S.current)).mined) + n


func step_effects(dt: float):
	var wi := int(g.S.current)
	for s in g.shots.duplicate():
		var t: Dictionary = g.rocks.by_id(wi, int(s.t))
		s.life = float(s.life) - dt
		if s.has("stuck"):
			s.fuse = float(s.fuse) - dt
			if not t.is_empty():
				s.p = t.p + s.off
			if float(s.fuse) <= 0.0:
				g.shots.erase(s)
				var n := 0
				for r in g.rocks.query(wi, s.p, 95.0):
					var f := 1.0 - minf(1.0, s.p.distance_to(r.p) / (95.0 + float(r.size)))
					g.rocks.damage(wi, r, float(s.dmg) * (0.4 + f), s.p, true, int(s.flags), true)
					n += 1
				g.fx_explosion(s.p, 40.0, -1, false, not t.is_empty(), 12.0)
				g.shake(3.0)
				g.audio.play("explode", s.p)
			continue
		if t.is_empty() or float(s.life) <= 0.0:
			g.shots.erase(s)
			continue
		var to: Vector2 = t.p - s.p
		var step := float(s.speed) * dt
		if to.length() <= step + float(t.size) * 0.8:
			if s.kind == "charge":
				s.stuck = true
				s.fuse = 0.8
				s.off = (s.p - t.p).limit_length(float(t.size) * 0.85)
				g.audio.play("clamp", s.p, -8.0)
			else:
				g.shots.erase(s)
				g.rocks.damage(wi, t, float(s.dmg), s.p, true, int(s.flags), true)
				g.fx_spark(s.p, s.col, float(s.dmg) * (3.0 if s.get("crit", false) else 1.0))
				if s.get("crit", false):
					g.float_text(s.p, "CRIT", Color("#fff2c8"))
		else:
			s.p = s.p + to.normalized() * step
	for i in range(g.parts.size() - 1, -1, -1):
		var p: Dictionary = g.parts[i]
		p.life = float(p.life) - dt
		if float(p.life) <= 0:
			g.parts.remove_at(i)
			continue
		p.p = p.p + p.v * dt
		p.v = p.v * exp(-1.5 * dt)
	g.part_i = 0
	for f in g.floats.duplicate():
		f.life = float(f.life) - dt
		f.p = f.p + Vector2(0, -26 * dt)
		if float(f.life) <= 0:
			g.floats.erase(f)
	for t in g.transfers.duplicate():
		t[2] = float(t[2]) - dt
		if float(t[2]) <= 0:
			g.transfers.erase(t)
	if g.strikes.on():
		# every expanding ring is a 3D shock (art/blasts.gd); fills are fires
		for r in g.rings:
			if not r.get("fill", false):
				g.blasts.shock(r.p, float(r.max) * 1.15, float(r.life) * 1.3, r.col)
		g.rings.clear()
	for r in g.rings.duplicate():
		r.life = float(r.life) - dt
		r.r = lerpf(float(r.r), float(r.max), minf(1.0, dt * 8))
		if float(r.life) <= 0:
			g.rings.erase(r)
	g.shake_amt = maxf(0.0, g.shake_amt - dt * 30.0)
	g.flash_col.a = maxf(0.0, g.flash_col.a - dt * 1.5)

# ------------------------------------------------------------- main loop
