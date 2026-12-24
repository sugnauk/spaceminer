extends RefCounted
## Mining laser presentation: the heads on a mining hull (its moving parts,
## art/ship_parts.gd: one model per head style, chosen from the fitted
## weapon), a hidden emitter under a hull that has none, how it tracks
## the rock, spools up, kicks and runs hot; the heat that builds in the rock
## where the beam bites; the fracture gauge around the target; and the
## fracture moment itself (hit-stop, shockwave, boom). Visual and audio only:
## it reads the simulation and never changes it, so saves and balance are
## unaffected.

## Head style per weapon (by name first, then by kind).
const HEAD_BY_NAME := {
	"Mining laser": "lens", "Heavy mining laser": "coil", "Iron drill head": "coil",
	"Cobalt drill head": "coil", "Thermal lance": "lance", "Void lance": "lance",
	"Plasma cutter": "nozzle", "Pulse laser": "tri", "Industrial cutter": "array",
	"Piercing beam": "prism", "Chain laser": "prism", "Graviton disruptor": "grav",
	"Seismic charges": "mortar",
}
const HEAD_BY_KIND := {"beam": "lens", "plasma": "nozzle", "charge": "mortar", "lance": "lance",
	"pulse": "tri", "pierce": "prism", "chain": "prism", "wide": "array", "graviton": "grav"}
const HEAD_LIFT := 7.0       # world units the head stands above the ground plane
const BARREL_Z := 7.5        # barrel height above the head's base
## A hull with no heads of its own has a hidden gun under the belly: the beam
## leaves from just under the hull, so the hull hides its root.
const HIDDEN := true
const BELLY_LIFT := 2.0      # emitter height above the ground plane (under the hull)
const SPOOL_TIME := 0.45     # seconds from trigger to full beam
const HEAD_SCALE := 1.35     # heads read clearly on every hull

var g
var aim := 0.0               # absolute angle the heads point
var aim_init := false
var spool := 0.0             # 0..1 beam power ramp (visual)
var recoil := 0.0            # 0..1 kick, decays
var rock_heat := {}          # rock id -> 0..1 heat glow at the impact
var target := -1
var was_firing := false
var hitstop := 0.0           # seconds of slowed time left (fracture punch)
var cracks: Array = []       # fracture flashes: {p, r, t, col}

func _init(game):
	g = game

func style() -> String:
	var w: Dictionary = g.ship.E("weapon")
	return str(HEAD_BY_NAME.get(str(w.get("name", "")), HEAD_BY_KIND.get(str(g.ship.st.get("kind", "beam")), "lens")))

func head_name() -> String:
	return "vx_lhead_" + style()

func active() -> bool:
	return g.vworld != null and g.vworld.has_hull() and g.vworld.layer.has_sprite(head_name())

## Head pivots: one per hull muzzle, set back from the tip so the head sits
## on the hardpoint rather than out in front of the nose.
func pivots() -> Array:
	var out: Array = []
	var fwd := Vector2.from_angle(float(g.S.facing))
	for m in g.vworld.layer.anchor(g.vworld.hull_name(), "muzzle", g.S.player, float(g.S.facing), g.vworld.hull_scale()):
		out.append(m - fwd * 7.0)
	return out

## The mouths of the heads built on the hull: [place, height] each.
func heads() -> Array:
	return g.vworld.fit.parts.heads() if g.vworld != null else []

func head_angle(i: int) -> float:
	# secondary mounts splay a little so a multi-head ship reads as several guns
	return aim + (0.0 if i == 0 else (0.06 if i % 2 else -0.06))

## Beam origin of mount i (ground plane; draw code lifts beams by beam_lift).
func tip(i: int) -> Vector2:
	var hd: Array = heads()
	if not hd.is_empty():
		return hd[i % hd.size()][0]
	var pv: Array = pivots()
	if pv.is_empty():
		return g.S.player
	var p: Vector2 = pv[i % pv.size()]
	if HIDDEN:
		return p
	var a := head_angle(i % pv.size())
	var tips: Array = g.vworld.layer.anchor(head_name(), "tip", p - Vector2.from_angle(a) * recoil * 2.5, a, HEAD_SCALE)
	if tips.is_empty():
		return p
	return tips[(i / pv.size()) % tips.size()]

func lift() -> float:
	var hd: Array = heads()
	if not hd.is_empty():
		return hd[0][1]
	if HIDDEN:
		return BELLY_LIFT
	return HEAD_LIFT + BARREL_Z * HEAD_SCALE

## Per-frame update (real time, after the simulation step).
func step(dt: float):
	if g.S.is_empty() or g.ship == null:
		return
	var firing: bool = g.ship.firing
	var facing := float(g.S.facing)
	if not aim_init:
		aim = facing
		aim_init = true
	var want := facing
	var r: Dictionary = {}
	if firing:
		r = g.rocks.by_id(int(g.S.current), int(g.ship.target_id))
	if not r.is_empty():
		want = (r.p - g.S.player).angle()
		# heads traverse within a forward arc, like a real hardpoint
		var off := wrapf(want - facing, -PI, PI)
		want = facing + clampf(off, -1.4, 1.4)
	aim = lerp_angle(aim, want, minf(1.0, dt * (16.0 if firing else 6.0)))
	if firing:
		if not was_firing:
			g.audio.play("laser_spool", g.S.player, -6.0)
		spool = minf(1.0, spool + dt / SPOOL_TIME)
	else:
		spool = maxf(0.0, spool - dt * 3.0)
	was_firing = firing
	recoil = maxf(0.0, recoil - dt * 6.0)
	# heat soaks into the rock under the beam and bleeds away elsewhere
	target = int(r.id) if not r.is_empty() else -1
	var power := clampf(log(float(g.ship.st.get("dmg", 1.0)) + 1.0) * 0.9, 0.35, 2.0)
	for id in rock_heat.keys():
		if id != target:
			rock_heat[id] = float(rock_heat[id]) - dt * 0.6
			if float(rock_heat[id]) <= 0.0:
				rock_heat.erase(id)
	if target >= 0 and str(g.ship.st.kind) in ["beam", "plasma", "lance", "graviton", "pierce", "wide", "chain"]:
		rock_heat[target] = minf(1.0, float(rock_heat.get(target, 0.0)) + dt * 0.55 * power * spool)
		# the hull hums with the beam: a light, steady rumble that grows with power
		if spool > 0.6:
			g.shake(dt * 9.0 * power * spool)
	var keep: Array = []
	for c in cracks:
		c.t = float(c.t) + dt
		if float(c.t) < 0.7:
			keep.append(c)
	cracks = keep

var chip_t := 0.0

## A drill or digging wheel on rock r this frame: dust and chips fly back past
## the hull from where it bites (flight/ship.gd _dig).
func dig(r: Dictionary):
	if float(g.time) - chip_t < 0.05 and float(g.time) >= chip_t:
		return
	chip_t = float(g.time)
	var to: Vector2 = g.S.player - r.p
	var at: Vector2 = r.p + to.normalized() * float(r.size) * 0.8
	var side := to.normalized().orthogonal() * randf_range(-1.0, 1.0)
	var k: float = clampf(g.vworld.hull_scale(), 0.7, 1.9)
	g.strikes.add("puff", at + side * 14.0 * k, randf_range(8.0, 13.0) * k, randf() * TAU, g.strikes.HOT, (to.normalized() + side).normalized() * 45.0, 8.0, 0.6)
	for i in range(2):
		g.vworld.add_debris({"p": at + side * 10.0 * k, "z": randf_range(6.0, 18.0), "v": (to.normalized() * 0.5 + side * 1.4).normalized() * randf_range(60.0, 150.0),
			"vz": randf_range(10.0, 60.0), "a": randf() * TAU, "av": randf_range(-12.0, 12.0), "m": 34, "tint": 0.0, "s": 1 + randi() % 2,
			"life": randf_range(0.5, 1.0), "max": 0.0, "ore": false, "hot": 0.0})
	g.shake(clampf(0.25 * k, 0.1, 0.5))

## A pulse or charge shot left the barrel.
func kick():
	recoil = 1.0

## A rock the player was mining broke: freeze-frame punch, shockwave, boom.
func fracture(p: Vector2, size: float, col: Color, big: bool):
	hitstop = maxf(hitstop, clampf(size / 400.0, 0.03, 0.11) * (1.0 if big else 0.6))
	cracks.append({"p": p, "r": size, "t": 0.0, "col": col})
	if big and size >= 28.0:
		g.blasts.shock(p, size * 3.4, 0.7)
	g.shake(clampf(size / 10.0, 1.5, 9.0))
	g.flash(col.lightened(0.6), clampf(size / 260.0, 0.06, 0.22))
	g.audio.play("fracture", p, -2.0 if big else -6.0)

## A clean break (flight/fracture.gd): the pieces ring apart in a pale ring.
func split(r: Dictionary):
	var p: Vector2 = r.p
	var size := float(r.size)
	g.audio.play("rock_clean", p, -1.0)
	g.blasts.shock(p, size * 4.2, 0.9, CLEAN_COL)
	g.float_text(p + Vector2(0, -size - 14.0), "CLEAN BREAK", CLEAN_COL)
	if g.vworld == null:
		return
	for i in range(clampi(int(size * 0.7), 20, 60)):
		var a := randf() * TAU
		g.vworld.add_debris({"p": p + Vector2.from_angle(a) * size * randf_range(0.2, 0.9), "z": randf_range(4.0, size * 0.6), "v": Vector2.from_angle(a) * randf_range(60.0, 190.0),
			"vz": randf_range(20.0, 90.0), "a": randf() * TAU, "av": randf_range(-9.0, 9.0), "m": 240 if i % 3 == 0 else 34, "tint": float(r.type) / 255.0,
			"s": 2 + randi() % 2, "life": randf_range(0.8, 1.6), "max": 0.0, "ore": i % 3 == 0, "hot": 0.0})

## A rock blew: a real fireball where it was.
func blowout(p: Vector2, size: float, col: Color):
	hitstop = maxf(hitstop, 0.1)
	if g.vworld != null:
		g.blasts.add(p, size * 1.5)
		g.blasts.shock(p, size * 5.0, 1.0)
		g.blasts.scraps(p, size, 12)
	g.flash(Color("#ff9a5a").lerp(col, 0.2), 0.35)
	g.shake(14.0)
	g.audio.play("explode", p, 0.0, 0.8)

const CLEAN_COL := Color("#7fe3b4")
const CRACK_SLOT := 59       # tints slot of the light in the cracks
var crack_col := Color(0, 0, 0, 0)
var crack_map := {}          # rock id -> its cracks: [place on the face -1..1, 0..1 along it]

## The cracks of rock r, the same ones every time: a few that run out from the
## middle and fork.
func cracks_of(r: Dictionary) -> Array:
	var id := int(r.id)
	if not crack_map.has(id):
		if crack_map.size() > 6:
			crack_map.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = id * 7919 + 13
		var out: Array = []
		for i in range(6):
			_crack(out, rng, Vector2.ZERO, TAU * (i + rng.randf() * 0.7) / 6.0, 0.0, 6)
		crack_map[id] = out
	return crack_map[id]

## One crack: straight runs with sharp bends between them, forking as it goes.
func _crack(out: Array, rng: RandomNumberGenerator, p: Vector2, a: float, u: float, runs: int):
	for k in range(runs):
		a += rng.randf_range(0.35, 0.8) * (1.0 if rng.randf() < 0.5 else -1.0) * (0.0 if k == 0 else 1.0)
		for n in range(rng.randi_range(3, 5)):
			p += Vector2.from_angle(a) * 0.036
			u += 0.045
			if p.length() > 0.88 or u > 1.0:
				return
			out.append([p, u])
		if runs > 3 and k in [1, 3]:
			_crack(out, rng, p, a + (0.9 if rng.randf() < 0.5 else -0.9), u, 2)

## Light in the cracks of the rock you are working: they run further the closer
## it is to breaking and take the colour of its charge, pale, green, then red.
func draw_cracks(v):
	var c = g.crack
	var r: Dictionary = c.rock()
	if r.is_empty() or c.charge < 0.04:
		return
	var z: String = c.zone()
	var col := Color("#8fdcff") if z == "cold" else (Color("#6dffb0") if z == "green" else Color("#ff4a3a").lerp(Color("#fff0d0"), c.over * (0.5 + 0.5 * sin(float(g.time) * 30.0))))
	if c.flaring():
		col = col.lerp(Color.WHITE, 0.6)
	if not col.is_equal_approx(crack_col):
		crack_col = col
		v.set_tint(CRACK_SLOT, col)
	var done := 1.0 - clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	var far := clampf(0.25 + 0.45 * done + 0.35 * c.charge, 0.0, 1.0)
	var size := float(r.size)
	var tint := Color(float(CRACK_SLOT) / 255.0, 0, 0, 1)
	var k := size / 60.0
	for e in cracks_of(r):
		var u := float(e[1])
		if u > far:
			continue
		var q: Vector2 = e[0]
		var hgt := size * 0.62 * sqrt(maxf(0.0, 1.0 - q.length_squared())) * 0.85
		var at: Vector2 = r.p + (q * size * 0.95).rotated(float(r.spin))
		v.put_tex(g.vworld.cube(243, 2 if u < far * 0.45 else 1), at, float(r.spin), k * lerpf(1.25, 0.95, u / far), tint, 3.0, hgt, r.p.y + size + 1.0)
	v.add_light(r.p, size * 0.8, size * (1.6 + c.charge), col, 0.5 + 0.9 * c.charge + c.over)

## Real-time scale for the simulation (hit-stop at a fracture).
func time_scale(dt: float) -> float:
	if hitstop <= 0.0:
		return 1.0
	hitstop -= dt
	return 0.08

# ------------------------------------------------------------- drawing

## Heads in the voxel layer, drawn over the hull.
func draw_voxel(v):
	if not active():
		return
	var name := head_name()
	var pv: Array = pivots()
	var heat := clampf(float(g.S.heat) / maxf(1.0, float(g.ship.st.heat_cap)), 0.0, 1.0)
	for i in range(0 if HIDDEN else pv.size()):
		var a := head_angle(i)
		var p: Vector2 = pv[i] - Vector2.from_angle(a) * recoil * 2.5
		v.put(name, p, a, HEAD_SCALE, Color(0, 0, heat * 0.25 + recoil * 0.2, 1), HEAD_LIFT, g.S.player.y + 2.0 + i * 0.01)
	draw_cracks(v)
	if spool > 0.05 and not g.ship.digs():
		for i in range(maxi(1, heads().size())):
			v.add_light(tip(i), lift(), 40.0 + 30.0 * spool, g.ship.beam_color(), 0.8 * spool)
	if not g.strikes.on():           # else they are models (art/strikes.gd)
		draw_beams3d(v)

const BEAM_SLOT := 60        # tints slot carrying the beam colour (material 243 glows in it)
const MAX_CUBES := 110       # cube budget for all of the player's beams in a frame
const BEAM_KINDS := ["beam", "lance", "plasma", "pierce", "graviton", "wide"]
var beam_col := Color(0, 0, 0, 0)

## True when the player's beams are drawn as voxel cubes (draw.gd skips them).
func beams3d() -> bool:
	return active() or g.strikes.on()

## The player's beams as a straight bar of glowing voxel cubes laid edge to
## edge from the barrel (at head height) down to the bite on the rock's
## flank, so the beam has real depth and draws in the lit world; draw.gd lays
## a crisp white-hot core line over it. It grows out of the barrel as the
## head spools. Cubes come from the shared cached textures and are capped
## per frame, so cost stays flat.
func draw_beams3d(v):
	var col: Color = g.ship.beam_color()
	if col != beam_col:
		beam_col = col
		v.set_tint(BEAM_SLOT, col)
	var t: float = g.time
	var vw = g.vworld
	var budget := MAX_CUBES
	var tint := Color(float(BEAM_SLOT) / 255.0, 0, 0, 1)
	var top: float = g.S.player.y + 100000.0
	var lit := 0
	for b in g.beams:
		if budget <= 0:
			break
		if not (b.size() > 5 and b[5]) or not str(b[4]) in BEAM_KINDS or Color(b[2]).a < 0.5:
			continue
		var a: Vector2 = b[0]
		var e: Vector2 = b[1]
		var w: float = b[3]
		var L := a.distance_to(e)
		if L < 2.0:
			continue
		var ang := (e - a).angle()
		# a clean, steady bar: unbevelled cubes laid edge to edge, no wobble
		var size := 2 if w <= 4.5 else 3
		var step := float(size) * 1.5
		var n := mini(int(L / step) + 1, budget)
		var reach := L * minf(1.0, 0.25 + spool)   # grows out of the barrel while spooling
		var h0 := lift()
		for k in range(n):
			var d := float(k) * step
			if d > reach:
				break
			var f := d / L
			v.put_tex(vw.cube(243, size), a.lerp(e, f), ang, 1.0, tint, float(size) + 1.0, h0 * (1.0 - f), top + k)
			budget -= 1
		# the bite: a couple of molten cubes flicker at the rock face
		if reach >= L and budget > 1:
			for j in range(2):
				var o := Vector2(randf_range(-2, 2), randf_range(-2, 2))
				v.put_tex(vw.cube(31 if j else 243, 1), e + o, randf() * TAU, 1.0, tint, 2.0, randf_range(0.0, 2.0), top + 200 + j)
				budget -= 1
		if lit < 2:
			v.add_light(a.lerp(e, 0.5), h0 * 0.5, 50.0 + w * 6.0, col, 0.9 * spool)
			lit += 1

## Additive glow layer: charge at the barrel, capacitor lamps, hot vents,
## the heat pool on the rock and the fracture flash.
func draw_fx(fx: Node2D, halo: Callable):
	var t: float = g.time
	var col: Color = g.ship.beam_color()
	var up := Vector2(0, -lift() * g.vworld.layer.view_tan)
	if active() and not HIDDEN:
		var name := head_name()
		var heat := clampf(float(g.S.heat) / maxf(1.0, float(g.ship.st.heat_cap)), 0.0, 1.0)
		var hup := Vector2(0, -(HEAD_LIFT + 9.0) * g.vworld.layer.view_tan)
		var pv: Array = pivots()
		for i in range(pv.size()):
			var a := head_angle(i)
			var p: Vector2 = pv[i] - Vector2.from_angle(a) * recoil * 2.5
			# capacitor lamps blink faster as the beam spools
			var k := 0
			for c in g.vworld.layer.anchor(name, "coils", p, a, HEAD_SCALE):
				var on := fmod(t * (1.5 + spool * 10.0) + k * 0.5, 1.0) < 0.5
				halo.call(c + hup, 3.0 + spool * 3.0, col, (0.25 if not on else 0.6) * (0.4 + spool))
				k += 1
			# vents glow amber to red as the weapon heats
			if heat > 0.2:
				for vt in g.vworld.layer.anchor(name, "vents", p, a, HEAD_SCALE):
					halo.call(vt + hup, 3.0 + heat * 4.0, Color(1.0, 0.45 - heat * 0.3, 0.1), heat * 0.8)
			# charge glow at the barrel mouth: a tight ball that blooms at full power
			if spool > 0.0:
				var tp: Vector2 = tip(i) + up
				halo.call(tp, 3.0 + 6.0 * spool + sin(t * 37.0) * spool, col, 0.3 + 0.5 * spool)
				if spool < 1.0 and g.ship.firing:
					# spool-up: a ring collapsing onto the lens
					fx.draw_arc(tp, 18.0 * (1.0 - spool) + 3.0, 0, TAU, 12, Color(col, 0.5 * spool), 1.5)
	# heat pools on the rocks under the beam
	for id in rock_heat.keys():
		var r: Dictionary = g.rocks.by_id(int(g.S.current), int(id))
		if r.is_empty():
			continue
		var h := float(rock_heat[id])
		var ip: Vector2 = g.vworld.impact_point(r) - Vector2(0, float(r.size) * 0.45 * g.vworld.layer.view_tan)
		var hot := Color(1.0, 0.25 + 0.5 * h, 0.08 + 0.4 * h * h)
		halo.call(ip, 3.0 + float(r.size) * 0.16 * h, hot, 0.2 + 0.35 * h)
		if h > 0.6 and randf() < h * 0.3:
			halo.call(ip + Vector2.from_angle(randf() * TAU) * randf() * float(r.size) * 0.3, randf_range(2.0, 4.0), Color(1.0, 0.85, 0.5), 0.9)
	for c in cracks:
		var k := float(c.t) / 0.7
		var rr := float(c.r)
		halo.call(c.p, rr * (0.8 - 0.6 * k), Color(c.col).lightened(0.4), 0.55 * (1.0 - k))
		if g.strikes.on():
			continue                 # the dust and the shock are models
		# a square voxel shockwave
		var s := rr * (0.8 + 2.6 * k)
		var n := 14
		for j in range(n):
			var q: Vector2 = c.p + Vector2.from_angle(TAU * j / n + k) * s
			var bs := 4.0 * (1.0 - k) + 1.0
			fx.draw_rect(Rect2(q - Vector2(bs, bs) * 0.5, Vector2(bs, bs)), Color(1.0, 0.85, 0.55, 0.8 * (1.0 - k)))

## Fracture gauge: a ring of voxel blocks around the rock being mined that
## fills as it nears breaking, cool cyan to white-hot, with the next block
## blinking. Drawn in the game node (over the world).
func draw_gauge(ci: CanvasItem):
	if target < 0 or not g.ship.firing:
		return
	var r: Dictionary = g.rocks.by_id(int(g.S.current), target)
	if r.is_empty():
		return
	var frac := 1.0 - clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	var n := 16
	var lit := int(floor(frac * n))
	var rad := float(r.size) + 12.0
	var bs := clampf(6.0 / maxf(0.5, g.zoom), 3.5, 8.0)
	var a0 := -PI * 0.5
	var c0: Vector2 = r.p - Vector2(0, float(r.size) * 0.45 * g.vworld.layer.view_tan if g.vworld else 0.0)
	for j in range(n):
		var a := a0 + TAU * (float(j) + 0.5) / n
		var q: Vector2 = c0 + Vector2.from_angle(a) * rad
		var c: Color
		var f := float(j) / n
		if j < lit and g.crack.rid == int(r.id):
			c = CLEAN_COL if g.crack.clean(r) else Color("#ffe08a")     # how clean it is so far
			c.a = 0.95
		elif j < lit:
			c = Color("#5fe8ff").lerp(Color("#ffb347"), clampf(f * 1.4, 0, 1)).lerp(Color("#fff2c8"), clampf((f - 0.7) * 3.0, 0, 1))
			c.a = 0.95
		elif j == lit:
			c = Color(1, 1, 1, 0.8 if fmod(g.time * 8.0, 1.0) < 0.5 else 0.2)
		else:
			c = Color(0.6, 0.75, 0.9, 0.3)
		ci.draw_set_transform(q, a)
		ci.draw_rect(Rect2(-bs * 0.5, -bs * 0.9, bs, bs * 1.8), c)
	ci.draw_set_transform(Vector2.ZERO)
	# corner brackets lock onto the rock
	var b := rad + 6.0
	var L := 7.0
	var bc := Color(0.75, 0.95, 1.0, 0.5 + 0.3 * spool)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p: Vector2 = c0 + Vector2(sx, sy) * b * 0.72
			ci.draw_line(p, p - Vector2(sx * L, 0), bc, 1.5)
			ci.draw_line(p, p - Vector2(0, sy * L), bc, 1.5)
