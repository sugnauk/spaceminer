extends RefCounted
## Mining laser presentation: the voxel laser head on each mining hardpoint
## (one model per head style, chosen from the fitted weapon), how it tracks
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
	for m in g.vworld.layer.anchor(g.vworld.hull_name(), "muzzle", g.S.player, float(g.S.facing)):
		out.append(m - fwd * 7.0)
	return out

func head_angle(i: int) -> float:
	# secondary mounts splay a little so a multi-head ship reads as several guns
	return aim + (0.0 if i == 0 else (0.06 if i % 2 else -0.06))

## Beam origin of mount i (ground plane; draw code lifts beams by beam_lift).
func tip(i: int) -> Vector2:
	var pv: Array = pivots()
	if pv.is_empty():
		return g.S.player
	var p: Vector2 = pv[i % pv.size()]
	var a := head_angle(i % pv.size())
	var tips: Array = g.vworld.layer.anchor(head_name(), "tip", p - Vector2.from_angle(a) * recoil * 2.5, a, HEAD_SCALE)
	if tips.is_empty():
		return p
	return tips[(i / pv.size()) % tips.size()]

func lift() -> float:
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

## A pulse or charge shot left the barrel.
func kick():
	recoil = 1.0

## A rock the player was mining broke: freeze-frame punch, shockwave, boom.
func fracture(p: Vector2, size: float, col: Color, big: bool):
	hitstop = maxf(hitstop, clampf(size / 400.0, 0.03, 0.11) * (1.0 if big else 0.6))
	cracks.append({"p": p, "r": size, "t": 0.0, "col": col})
	g.shake(clampf(size / 10.0, 1.5, 9.0))
	g.flash(col.lightened(0.6), clampf(size / 260.0, 0.06, 0.22))
	g.audio.play("fracture", p, -2.0 if big else -6.0)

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
	for i in range(pv.size()):
		var a := head_angle(i)
		var p: Vector2 = pv[i] - Vector2.from_angle(a) * recoil * 2.5
		v.put(name, p, a, HEAD_SCALE, Color(0, 0, heat * 0.25 + recoil * 0.2, 1), HEAD_LIFT, g.S.player.y + 2.0 + i * 0.01)
	if spool > 0.05:
		for i in range(pv.size()):
			v.add_light(tip(i), lift(), 40.0 + 30.0 * spool, g.ship.beam_color(), 0.8 * spool)
	draw_beams3d(v)

const BEAM_SLOT := 60        # tints slot carrying the beam colour (material 243 glows in it)
const MAX_CUBES := 130       # cube budget for all of the player's beams in a frame
const BEAM_KINDS := ["beam", "lance", "plasma", "pierce", "graviton", "wide"]
var beam_col := Color(0, 0, 0, 0)

## True when the player's beams are drawn as voxel cubes (draw.gd skips them).
func beams3d() -> bool:
	return active()

## The player's beams as a solid bar of glowing voxel cubes running from the
## barrel (at head height) down to the bite on the rock's flank, so the beam
## has real depth, side faces and draws in the lit world. It grows out of the
## barrel as the head spools, a pulse of fatter cubes runs down it, and the
## bite boils with a cluster of molten cubes. Cubes come from the shared
## cached textures and are capped per frame, so cost stays flat.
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
		var size := 3 + int(w > 3.5)
		var step := maxf(float(size) * 1.5, L / 28.0)
		var nrm := (e - a).orthogonal() / L
		var orbit := float(size) * 1.5 * 1.25
		var spin := t * (9.0 if str(b[4]) != "lance" else 14.0)
		var n := mini(int(L / step) + 1, budget)
		var reach := L * minf(1.0, 0.25 + spool)   # grows out of the barrel while spooling
		var h0 := lift()
		var pulse := fmod(t * 3.0, 1.0)
		for k in range(n):
			var d := float(k) * step
			if d > reach:
				break
			var f := d / L
			var p := a.lerp(e, f)
			var z := h0 * (1.0 - f)
			# stepped flicker plus a pulse of fat cubes running toward the rock
			var sc := 1.0 + 0.15 * float((k + int(t * 20.0)) % 3 == 0)
			var dp := absf(f - pulse)
			if dp < 0.06:
				sc += 0.6 * (1.0 - dp / 0.06)
			v.put_tex(vw.cube(243, size), p, ang, sc, tint, float(size) + 1.0, z, top + k)
			budget -= 1
			# two smaller cubes spiral round the core every other step, so the
			# beam has volume from every side and visibly twists as it runs
			if k % 2 == 0 and budget > 1 and size > 1:
				for s2 in [0.0, PI]:
					var ph: float = spin + s2 - f * 9.0
					var q := p + nrm * cos(ph) * orbit
					var zq := maxf(0.0, z + sin(ph) * orbit)
					v.put_tex(vw.cube(243, size - 1), q, ang, 1.0, tint, float(size), zq, top + k + (0.5 if sin(ph) > 0.0 else -0.5))
					budget -= 1
		# the bite boils: a few molten and beam-coloured cubes jitter at the rock face
		if reach >= L:
			for j in range(mini(4, budget)):
				var o := Vector2(randf_range(-3, 3), randf_range(-3, 3))
				v.put_tex(vw.cube(31 if j % 2 else 243, 1 + j % 2), e + o, randf() * TAU, 1.0, tint, 3.0, randf_range(0.0, 3.0), top + 200 + j)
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
	if active():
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
		halo.call(ip, 4.0 + float(r.size) * 0.22 * h, hot, 0.25 + 0.4 * h)
		if h > 0.5 and randf() < h * 0.6:
			halo.call(ip + Vector2.from_angle(randf() * TAU) * randf() * float(r.size) * 0.3, randf_range(2.0, 4.0), Color(1.0, 0.85, 0.5), 0.9)
	for c in cracks:
		var k := float(c.t) / 0.7
		var rr := float(c.r)
		halo.call(c.p, rr * (1.4 - k), Color(c.col).lightened(0.4), 0.9 * (1.0 - k))
		# a square voxel shockwave
		var s := rr * (0.8 + 2.6 * k)
		var n := 20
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
		if j < lit:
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
