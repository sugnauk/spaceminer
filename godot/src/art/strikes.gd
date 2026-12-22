extends RefCounted
## Weapon and tool effects as real 3D models. Reached as g.strikes. Visual
## only: it reads the simulation and never changes it.
##
##  * rounds in flight, one model per ship gun type (dogfight.gd's arrays),
##    missiles with their exhaust and smoke, decoy flares;
##  * every beam: mining lasers, warships' guns, drones, the salvage torch
##    (g.beams, faction beams and salvage.gd), and the bite where one cuts;
##  * hits: metal thrown off a hull, the struck side of a shield, muzzle
##    flashes, rocks breaking into dust;
##  * gravity beams: rings running back along the pull (draw.gd grav_beam).
##
## Models: art/voxel/pipeline/strikes.py, and energy.py's (src/art/energy.gd)
## for beams, shields, muzzle flashes and rockets. Budgets below keep a fleet
## fight cheap: past them, or zoomed far out (FAR), the flat drawing in
## draw.gd, dogfight.gd and voxel_world.gd takes over.

const Energy = preload("res://src/art/energy.gd")

const FAR := 0.3               # zoom under which models are too small to see
const MAX_ROUNDS := 220        # models per frame of each sort
const MAX_BEAMS := 20          # warships' beams; yours are never cut
const MAX_UNIT_BEAMS := 12     # drones, turrets and the like
const MAX_RINGS := 48
const MAX_LIVE := 90           # hits, flashes and puffs at once
const LIFT := 7.0              # rounds fly at the height of a hull's middle
const TOP := 100000.0          # sort key: over the ships
## A round's model by gun type (dogfight.gd KINDS): [name, frames, scale]
const ROUNDS := [["", 1, 1.0], ["vx_fx_slug", 1, 1.0], ["vx_fx_pellet", 1, 1.0], ["vx_fx_rail", 1, 1.0], ["vx_fx_distort_%d", 4, 0.9]]
## One-off effects: [model, frames, seconds, half its width in world units]
const KINDS := {"spall": ["vx_fx_spall_%d", 5, 0.26, 19.5], "dust": ["vx_fx_dust_%d", 8, 0.95, 39.0]}
const HOT := Color("#ffb040")  # what the models are painted: needs no tint
const GRAV := Color("#b58cff")
const TORCH := Color("#ff9a3c")
const FLARE := Color("#ffd08a")

var g
var live: Array = []           # {kind, p, v, a, r, z, t0, dur, col}
var rings := 0                 # used this frame
var beams := 0
var planned := -1              # the frame takes() was worked out for
var last_t := -1.0
var puff_t := 0.0
var slag_t := 0.0
var wi := -1

func _init(game):
	g = game

func clear():
	live.clear()
	last_t = -1.0

func ready() -> bool:
	return g.vworld != null and not g.smoke and g.vworld.layer.has_sprite("vx_fx_slug")

## The voxel layer starts a frame.
func begin():
	rings = 0
	beams = 0

## True while the models are drawn, so the flat versions are not.
func on() -> bool:
	return ready() and float(g.zoom) >= FAR

## How far up the screen the height rounds fly at puts them.
func rise() -> float:
	return LIFT * g.vworld.layer.view_tan

# ---------------------------------------------------------------- asked for

func add(kind: String, p: Vector2, r: float, a := 0.0, col := HOT, v := Vector2.ZERO, z := LIFT, dur := 0.0) -> bool:
	if not on():
		return false
	if not g.drawer.visible(p, r * 2.0):
		return true
	if live.size() >= MAX_LIVE:
		# smoke makes room first, then the oldest
		var out := 0
		for i in range(live.size()):
			if str(live[i].kind) == "puff":
				out = i
				break
		live.remove_at(out)
	live.append({"kind": kind, "p": p, "v": v, "a": a, "r": r, "z": z, "t0": float(g.time), "dur": dur if dur > 0.0 else float(KINDS[kind][2]) if KINDS.has(kind) else 0.3, "col": col, "sd": randf()})
	return true

## A shot got through to bare hull at p, coming off it along dir.
func spall(p: Vector2, dir: Vector2, r: float) -> bool:
	return add("spall", p, r, dir.angle(), HOT, Vector2.ZERO, LIFT)

## The bubble round a ship: just clear of the hull it is drawn with.
func bubble(s: Dictionary, least: float) -> float:
	if not on():
		return least
	var m: Array = g.blasts._hull(s)
	return maxf(least, g.vworld.layer.size_of(str(m[0])).x * float(m[1]) * 0.56)

func own_bubble() -> float:
	return maxf(30.0, g.vworld.layer.size_of(g.vworld.hull_name()).x * g.vworld.hull_scale() * 0.56) if on() and g.vworld.has_hull() else 30.0

## A shield took a shot: ang is the struck side, r the bubble's radius.
func shield(p: Vector2, ang: float, r: float, col: Color, v := Vector2.ZERO) -> bool:
	return add("shield", p, r, ang, col, v, LIFT, 0.32)

func muzzle(p: Vector2, a: float, col: Color, k: float) -> bool:
	return add("muzzle", p, 11.0 * k, a, col, Vector2.ZERO, LIFT, 0.09)

## A rock of this size broke.
func dust(p: Vector2, size: float) -> bool:
	return add("dust", p, size * 1.35, randf() * TAU, HOT, Vector2.ZERO, size * 0.4, clampf(0.55 + size * 0.008, 0.6, 1.2))

# ------------------------------------------------------------------ frame

func draw_voxel(v):
	if int(g.S.current) != wi:
		wi = int(g.S.current)
		clear()
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	live = live.filter(func(b): return t >= float(b.t0) and t - float(b.t0) < float(b.dur))
	if not on():
		return
	_rounds(v, t)
	_missiles(v, t, dt)
	_beams(v)
	_shots(v, t)
	_salvage(v, dt)
	_pulls(v)
	_transfers(v, t)
	for b in live:
		b.p += (b.v as Vector2) * dt
		_one(v, b, (t - float(b.t0)) / float(b.dur))

func _one(v, b: Dictionary, u: float):
	var r := float(b.r)
	match str(b.kind):
		"shield":
			Energy.impact(v, b.p, r, float(b.a), u, v.energy(b.col), float(b.z), (b.p as Vector2).y + r)
		"muzzle":
			Energy.flash(v, b.p, float(b.a), u, r / 16.5, v.energy(b.col), float(b.z), TOP)
			if u < 0.5:
				v.add_light(b.p, 14.0, r * 6.0, b.col, 1.2)
		"puff":
			Energy.puff(v, b.p, u, r / 12.0, Energy.NONE, float(b.z))
		"slag":
			# tumbling, and swallowed by the hold at the end
			Energy.mid(v, "vx_fx_slag_%d" % int(float(b.sd) * 2.99), b.p, float(b.z) + sin(u * PI) * 10.0, float(b.a) + u * 5.0, 1.0 if u < 0.7 else maxf(0.2, 1.0 - (u - 0.7) * 2.6), Energy.NONE, TOP + 40.0)
		_:
			var K: Array = KINDS[b.kind]
			var sc := r / float(K[3])
			var nm := str(K[0]) % clampi(int(u * int(K[1])), 0, int(K[1]) - 1)
			Energy.mid(v, nm, b.p, float(b.z), float(b.a), sc, _tint(v, b.col), (b.p as Vector2).y + r)
			if str(b.kind) == "dust" and u < 0.4:
				v.add_light(b.p, 20.0, r * 2.5, HOT, 1.8 * (1.0 - u * 2.5))

static func _tint(v, col: Color) -> Color:
	return Energy.NONE if col == HOT else v.energy(col)

# ----------------------------------------------------------------- rounds

func _rounds(v, t: float):
	var df = g.get("dogfight")
	if df == null:
		return
	var tint := {}
	var n := 0
	# newest first: past the budget the oldest, furthest off, go undrawn
	for i in range(df.b_pos.size() - 1, -1, -1):
		var p: Vector2 = df.b_pos[i]
		if not g.drawer.visible(p, 40.0):
			continue
		n += 1
		if n > MAX_ROUNDS:
			break
		var kd: int = df.b_kind[i]
		var mine: bool = df.b_own[i] == 0
		var key: String = "%s%d" % [df.b_fac[i], kd]
		if not tint.has(key):
			tint[key] = [df.round_col(i), null]
			tint[key][1] = v.energy(tint[key][0])
		var a: float = (df.b_vel[i] as Vector2).angle()
		if kd == 0:
			Energy.mid(v, "vx_fx_round", p, LIFT, a, 1.0 if mine else 0.9, tint[key][1], TOP)
			continue
		var R: Array = ROUNDS[kd]
		var nm := str(R[0]) if int(R[1]) == 1 else str(R[0]) % posmod(int(t * 24.0) + i, int(R[1]))
		Energy.mid(v, nm, p, LIFT, a, float(R[2]), tint[key][1], TOP + kd)

## Your missiles and theirs: a rocket on its exhaust, smoke hanging behind.
func _missiles(v, t: float, dt: float):
	var pl = g.pilot
	puff_t -= dt
	var smoke := puff_t <= 0.0 and dt > 0.0
	if smoke:
		puff_t = 0.045
	for i in range(pl.m_pos.size()):
		var p: Vector2 = pl.m_pos[i]
		if not g.drawer.visible(p, 60.0):
			continue
		var a: float = (pl.m_vel[i] as Vector2).angle()
		var back := Vector2.from_angle(a)
		var col: Color = Color("#ffb040") if pl.m_own[i] == 0 else Color("#ff4a3a")
		Energy.mid(v, "vx_fx_rocket", p, LIFT, a, 0.8, Energy.NONE, TOP + 10.0)
		Energy.exhaust(v, p - back * 10.0, a, 0.8, t + i * 0.13, v.energy(col), LIFT, TOP + 9.0)
		v.add_light(p - back * 14.0, 10.0, 60.0, col, 1.2)
		if smoke:
			add("puff", p - back * 16.0, 7.0, randf() * TAU, HOT, -back * 14.0, LIFT, 0.7)
	if pl.flare_t > 0.0:
		var k: float = pl.FLARE_TIME - pl.flare_t
		for j in range(4):
			var fp: Vector2 = g.S.player - Vector2.from_angle(float(g.S.facing) + (j - 1.5) * 0.5) * (20.0 + k * 90.0)
			Energy.mid(v, "vx_fx_bite_%d" % posmod(int(t * 16.0) + j * 2, 6), fp, LIFT, j * 1.7, 0.55 * clampf(pl.flare_t / 0.4, 0.2, 1.0), Energy.NONE, TOP)
			if j < 2:
				v.add_light(fp, 12.0, 90.0, FLARE, 1.6)
			if smoke:
				add("puff", fp, 6.0, randf() * TAU, HOT, Vector2.ZERO, LIFT, 0.6)

## Mining charges and pulses on their way to a rock (effects.gd shots).
func _shots(v, t: float):
	for s in g.shots:
		if not g.drawer.visible(s.p, 30.0):
			continue
		if s.has("stuck"):
			# clamped on and about to go: it swells and flickers
			var k := 1.0 - clampf(float(s.fuse) / 0.8, 0.0, 1.0)
			Energy.orb(v, s.p, 6.0 + 7.0 * k, v.energy(Color("#ff5f3a") if fmod(t * (6.0 + 10.0 * k), 1.0) < 0.5 else FLARE), t, 14.0, TOP)
			continue
		var r: Dictionary = g.rocks.by_id(int(g.S.current), int(s.t))
		var a: float = 0.0 if r.is_empty() else (r.p - s.p).angle()
		if s.kind == "charge":
			Energy.mid(v, "vx_fx_slug", s.p, LIFT, a, 1.3, v.energy(s.col), TOP + 1)
		else:
			Energy.mid(v, "vx_fx_round", s.p, LIFT, a, 1.2 if s.get("crit", false) else 0.8, v.energy(s.col), TOP)

# ------------------------------------------------------------------ beams

## True if this beam (g.beams) is drawn as models; the rest stay flat. Both
## drawing passes ask, so it is settled once a frame: all of yours, then the
## first of the drones' on screen.
func takes(b: Array) -> bool:
	if not on():
		return false
	var f := Engine.get_process_frames()
	if planned != f:
		planned = f
		var n := 0
		for x in g.beams:
			while x.size() < 7:
				x.append(false)
			x[6] = (x[2] as Color).a > 0.5 and (x[5] or n < MAX_UNIT_BEAMS)
			if x[6] and not x[5] and _seen(x[0], x[1]):
				n += 1
	return b.size() > 6 and b[6]

func _seen(a: Vector2, e: Vector2) -> bool:
	return g.drawer.view.intersects(Rect2(a, Vector2.ZERO).expand(e).grow(30.0))

func _beams(v):
	for b in g.beams:
		if takes(b):
			var own: bool = b[5]
			_beam(v, b[0], b[1], float(b[3]), b[2], str(b[4]), g.mfx.lift() if own else LIFT, 0.0 if own else LIFT, own)

## A warship's beam (voxel_world.gd faction_beam). False: draw it flat.
func war_beam(v, a: Vector2, e: Vector2, w: float, col: Color, chain: bool) -> bool:
	if not on() or beams >= MAX_BEAMS:
		return false
	if _seen(a, e):
		beams += 1
		_beam(v, a, e, w, col, "chain" if chain else "beam", LIFT, LIFT)
	return true

## A beam from a to e, w wide (g.beams units), from height za to ze.
func _beam(v, a: Vector2, e: Vector2, w: float, col: Color, kind: String, za: float, ze: float, own := false):
	if not _seen(a, e):
		return
	var k: float = minf(1.0, 0.25 + float(g.mfx.spool)) if own else 1.0     # grows out of the barrel
	var to := a.lerp(e, k)
	var zt := lerpf(za, ze, k)
	if kind == "chain":
		Energy.bolt(v, a, to, v.energy(col), int(g.time * 18.0) + int(a.x), clampf(w * 0.16, 0.45, 1.1), (za + zt) * 0.5, 0.0, TOP)
	else:
		Energy.beam(v, a, to, v.energy(col), g.time, clampf(w * 0.9, 3.0, 9.0), (za + zt) * 0.5, "jet" if kind in ["plasma", "lance"] else "beam", TOP)
	if k < 1.0:
		return
	var t: float = g.time
	if own and kind != "chain":
		bite(v, e, clampf(0.55 + w * 0.07, 0.6, 1.15), t)
	elif w >= 2.0:
		Energy.mid(v, "vx_fx_spall_%d" % posmod(int(t * 20.0) + int(a.x), 3), e, ze, (a - e).angle(), clampf(0.3 + w * 0.08, 0.35, 0.8), v.energy(col), TOP + 20.0)

## Where a beam cuts: a crown of molten rock.
func bite(v, p: Vector2, sc: float, t: float):
	v.put("vx_fx_bite_%d" % posmod(int(t * 15.0), 6), p, 0.0, sc, Energy.NONE, 0.0, TOP + 30.0)

# ---------------------------------------------------------------- salvage

## The torch on a hulk: the beam, the cut, and blocks reeled in to the ship.
func _salvage(v, dt: float):
	var sv = g.salvage
	if not sv.beam_on:
		return
	var me: Vector2 = g.S.player
	var to: Vector2 = sv.beam_to
	_beam(v, me, to, 3.4, TORCH, "plasma", 4.0, 16.0)
	Energy.mid(v, "vx_fx_bite_%d" % posmod(int(g.time * 15.0), 6), to, 18.0, 0.0, 0.7, Energy.NONE, TOP + 30.0)
	v.add_light(to, 16.0, 90.0, TORCH, 1.6 + 0.4 * sin(g.time * 31.0))
	slag_t -= dt
	if slag_t <= 0.0 and dt > 0.0:
		slag_t = 0.09
		var off := (to - me).normalized().rotated(randf_range(-1.6, 1.6))
		g.vworld.add_debris({"p": to, "z": randf_range(8.0, 16.0), "v": -off * randf_range(25.0, 80.0), "vz": randf_range(5.0, 45.0), "a": randf() * TAU,
			"av": randf_range(-12.0, 12.0), "m": 49, "tint": 0.0, "s": 1, "life": randf_range(0.4, 0.9), "max": 0.0, "ore": false, "hot": 0.35})

## A block came off a hulk at p: it tumbles back along the beam to your hold.
func reel(p: Vector2):
	var me: Vector2 = g.S.player
	var dur := clampf(p.distance_to(me) / 170.0, 0.35, 1.1)
	add("slag", p, 9.0, randf() * TAU, HOT, (me - p) / dur, 10.0, dur)

# ---------------------------------------------------------------- gravity

func _pulls(v):
	var ship = g.ship
	var i := 0
	for o in ship.pulled:
		if int(o.get("n", 0)) > 0:
			grav(v, g.S.player, o.p, i * 1.7, 1.0)
			i += 1
	var vw = g.vworld
	if vw.has_grinder():
		for c in g.world().get("intake", []):
			if int(c.s) == 0 and float(c.age) > 0.0 and g.drawer.visible(c.p, 60):
				grav(v, vw.mast_near(c), vw.intake_screen(c), float(c.seed), 0.6)
	for l in g.grav_links:
		if int(l[1].get("n", 0)) > 0:
			grav(v, l[0], l[1].p, i * 2.3, 0.7)
			i += 1

## Goods on their way between ships and stores (g.transfers).
func _transfers(v, t: float):
	var n := 0
	for tr in g.transfers:
		if n >= 20 or not _seen(tr[0], tr[1]):
			continue
		n += 1
		for k in range(3):
			var f := fposmod(t * 2.0 + k / 3.0, 1.0)
			v.put_tex(g.vworld.cube(3, 3), (tr[0] as Vector2).lerp(tr[1], f), t * 3.0 + k, 1.0, Color(0, 0, 0, 1), 4.0, 4.0 + sin(f * PI) * 14.0)

## Rings running from what is held at b back to the emitter at a, closing as
## they come. False if the budget is spent.
func grav(v, a: Vector2, b: Vector2, sd: float, k: float) -> bool:
	if not on() or rings >= MAX_RINGS:
		return false
	var L := a.distance_to(b)
	if L < 3.0 or not g.drawer.visible(b, 60.0):
		return true
	var t: float = g.time
	var tint: Color = v.energy(GRAV)
	var ang := (b - a).angle()
	var n := clampi(int(L / 26.0), 1, 5)
	for j in range(n):
		var f := 1.0 - fposmod(t * 1.5 + float(j) / n + sd * 0.37, 1.0)
		Energy.mid(v, "vx_fx_grav_%d" % posmod(int(t * 14.0) + j, 4), a.lerp(b, f), 4.0 + 3.0 * (1.0 - f), ang, (0.34 + 0.55 * f) * k, tint, a.lerp(b, f).y + 6.0)
	rings += n
	return true
