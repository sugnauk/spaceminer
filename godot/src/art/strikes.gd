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
##  * small stuff everywhere: engine exhaust, the sparks, chips and smoke of
##    effects.gd part(), battle damage on your hull, traffic's beams, the scan
##    pulse, fuel hoses and tow chains;
##  * gravity beams: rings running back along the pull (draw.gd grav_beam).
##
## Models: art/voxel/pipeline/strikes.py, and energy.py's (src/art/energy.gd)
## for beams, shields, muzzle flashes and rockets. Budgets below keep a fleet
## fight cheap: past them, or zoomed far out (FAR), the flat drawing in
## draw.gd, dogfight.gd and voxel_world.gd takes over.

const Energy = preload("res://src/art/energy.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")

const FAR := 0.3               # zoom under which models are too small to see
const MAX_ROUNDS := 220        # models per frame of each sort
const MAX_BEAMS := 20          # warships' beams; yours are never cut
const MAX_UNIT_BEAMS := 12     # drones, turrets and the like
const MAX_RINGS := 48
const MAX_FLAMES := 140        # engine flames
const MAX_PARTS := 170         # the newest of g.parts; older ones are drawn flat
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
var flames := 0
var planned := -1              # the frame takes() was worked out for
var last_t := -1.0
var puff_t := 0.0
var slag_t := 0.0
var steam_t := 0.0
var glow_mats := {}            # colour -> palette material (mat_for)
var dull_mats := {}
var palette: Image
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
	flames = 0

## True while the models are drawn, so the flat versions are not.
func on() -> bool:
	return ready() and float(g.zoom) >= FAR

## How far up the screen the height rounds fly at puts them.
func rise() -> float:
	return LIFT * g.vworld.layer.view_tan

# ---------------------------------------------------------------- asked for

## order: what it sorts by (its own near edge when left out).
func add(kind: String, p: Vector2, r: float, a := 0.0, col := HOT, v := Vector2.ZERO, z := LIFT, dur := 0.0, order := INF) -> bool:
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
	live.append({"kind": kind, "p": p, "v": v, "a": a, "r": r, "z": z, "t0": float(g.time), "dur": dur if dur > 0.0 else float(KINDS[kind][2]) if KINDS.has(kind) else 0.3, "col": col, "sd": randf(), "o": order})
	return true

## A shot got through to bare hull at p, coming off it along dir. It sorts by
## where it struck, so the far side of a hull hides what is behind it.
func spall(p: Vector2, dir: Vector2, r: float) -> bool:
	return add("spall", p, r, dir.angle(), HOT, Vector2.ZERO, LIFT, 0.0, p.y)

## The bubble round a ship: just clear of the hull it is drawn with.
func bubble(s: Dictionary, least: float) -> float:
	if not on():
		return least
	var m: Array = g.blasts._hull(s)
	return maxf(least, g.vworld.layer.size_of(str(m[0])).x * float(m[1]) * 0.72)

func own_bubble() -> float:
	return maxf(30.0, g.vworld.layer.size_of(g.vworld.hull_name()).x * g.vworld.hull_scale() * 0.72) if on() and g.vworld.has_hull() else 30.0

## A shield took a shot: ang is the struck side, r the bubble's radius.
func shield(p: Vector2, ang: float, r: float, col: Color, v := Vector2.ZERO) -> bool:
	return add("shield", p, r, ang, col, v, LIFT, 0.32)

## (z: the barrel's height, for guns mounted on top of a hull)
func muzzle(p: Vector2, a: float, col: Color, k: float, z := 0.0) -> bool:
	return add("muzzle", p, 11.0 * k, a, col, Vector2.ZERO, z if z > 0.0 else LIFT, 0.09)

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
	_engines(v, t)
	_parts(v)
	_traffic(v, t)
	_around(v, t, dt)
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
			Energy.puff(v, b.p, u, r / 12.0, Energy.NONE, float(b.z), null if float(b.o) == INF else b.o)
		"slag":
			# tumbling, and swallowed by the hold at the end
			Energy.mid(v, "vx_fx_slag_%d" % int(float(b.sd) * 2.99), b.p, lerpf(float(b.z), TORCH_Z, u) + sin(u * PI) * 10.0, float(b.a) + u * 5.0, SLAG * (1.0 if u < 0.7 else maxf(0.2, 1.0 - (u - 0.7) * 2.6)), Energy.NONE, TOP + 40.0 if float(b.o) == INF else maxf(float(b.o), float(b.p.y)))
		_:
			var K: Array = KINDS[b.kind]
			var sc := r / float(K[3])
			var nm := str(K[0]) % clampi(int(u * int(K[1])), 0, int(K[1]) - 1)
			Energy.mid(v, nm, b.p, float(b.z), float(b.a), sc, _tint(v, b.col), (b.p as Vector2).y + r if float(b.o) == INF else float(b.o))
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
			Energy.mid(v, "vx_fx_round", p, LIFT, a, 1.35 if mine else 0.9, tint[key][1], TOP)
			continue
		var R: Array = ROUNDS[kd]
		var nm := str(R[0]) if int(R[1]) == 1 else str(R[0]) % posmod(int(t * 24.0) + i, int(R[1]))
		Energy.mid(v, nm, p, LIFT, a, float(R[2]) * (1.25 if mine else 1.0), tint[key][1], TOP + kd)

## Your missiles and theirs: a rocket on its exhaust, smoke hanging behind.
## A bomber's torpedo (galaxy/battle_goals.gd): a missile twice the size.
func torpedo(v, p: Vector2, a: float, col: Color):
	var back := Vector2.from_angle(a)
	Energy.mid(v, "vx_fx_rocket", p, LIFT, a, 1.7, Energy.NONE, TOP + 10.0)
	Energy.exhaust(v, p - back * 21.0, a, 1.7, float(g.time) + p.x * 0.01, v.energy(col), LIFT, TOP + 9.0)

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
			_beam(v, b[0], b[1], float(b[3]), b[2], str(b[4]), g.mfx.lift() if own else LIFT, minf(6.0, g.mfx.lift()) if own else LIFT, own)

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

## The torch on a hulk: a steady beam from the head on the nose down to the
## metal, the cut burning in it, and slag blown off ahead while there is hull
## to cut (salvage_beam.gd). All of it sorts with the hulk, not over the world.
func _salvage(v, dt: float):
	var sv = g.salvage
	if not sv.beam_on:
		return
	var jet = sv.jet
	var h: Dictionary = sv.hulk(sv.cut_id)
	var near: float = maxf(float(h.p.y) if not h.is_empty() else 0.0, float(g.S.player.y)) + 1.0
	var from: Vector2 = jet.emitter()
	var k := minf(1.0, 0.2 + jet.spool)
	var to: Vector2 = from.lerp(jet.hit, k)
	var z := lerpf(TORCH_Z, jet.top, k)
	_torch(v, from, to, 3.0 + 0.8 * jet.bite, TORCH_Z, z, near)
	v.add_light(from, 8.0, 34.0, TORCH, 1.1 * jet.spool)
	v.add_light(to, z + 6.0, 60.0 + 40.0 * jet.bite, TORCH, 0.7 + 0.9 * jet.bite)
	if not jet.biting:
		return
	# the crown stands in the cut, its foot a little under the face
	v.put("vx_fx_bite_%d" % posmod(int(g.time * 15.0), 6), to, 0.0, 0.62 * jet.bite, Energy.NONE, z - 1.5, near + 1.0)
	slag_t -= dt
	if slag_t <= 0.0 and dt > 0.0:
		slag_t = 0.045
		# it sprays on past the cut, away from you
		var off := (to - from).normalized().rotated(randf_range(-0.9, 0.9))
		g.vworld.add_debris({"p": to, "z": z + randf_range(0.0, 4.0), "v": off * randf_range(45.0, 130.0), "vz": randf_range(5.0, 45.0), "a": randf() * TAU,
			"av": randf_range(-12.0, 12.0), "m": 49, "tint": 0.0, "s": 1, "life": randf_range(0.4, 0.9), "max": 0.0, "ore": false, "hot": 0.35, "y": near})

const TORCH_Z := 6.0           # how high the salvage laser leaves the nose

## The salvage beam: like _beam(), but it slopes from the nose to the metal.
func _torch(v, a: Vector2, e: Vector2, w: float, za: float, ze: float, order: float):
	if not _seen(a, e):
		return
	var n := clampi(int(a.distance_to(e) / 24.0), 1, 6)
	for i in range(n):
		Energy.beam(v, a.lerp(e, float(i) / n), a.lerp(e, float(i + 1) / n), v.energy(TORCH), g.time, clampf(w * 0.9, 3.0, 9.0), lerpf(za, ze, (i + 0.5) / n), "jet", order)

## The salvage laser struck a hulk at p, z high, and the patch at from tore off:
## sparks and bits of plating fly off along way. base: the hulk's own place, to
## sort by.
func tear(p: Vector2, from: Vector2, way: Vector2, z: float, base: float):
	if not on():
		return
	add("spall", p, 12.0, way.angle(), HOT, Vector2.ZERO, z, 0.0, base + 3.0)
	for i in range(4):
		g.vworld.add_debris({"p": from, "z": z + 1.0, "v": way.rotated(randf_range(-1.1, 1.1)) * randf_range(35.0, 95.0), "vz": randf_range(15.0, 55.0), "a": randf() * TAU,
			"av": randf_range(-10.0, 10.0), "m": [5, 7, 9][i % 3], "tint": 0.0, "s": 1 + i % 2, "life": randf_range(0.7, 1.3), "max": 0.0, "ore": false, "hot": 0.2 if i == 0 else 0.0, "y": base + 2.0})

## A hulk washed clean: its bare frame lets go all at once.
func fall_apart(p: Vector2, r: float):
	if not on():
		return
	add("dust", p, r * 1.2, randf() * TAU)
	for i in range(26):
		var off := Vector2.from_angle(randf() * TAU)
		g.vworld.add_debris({"p": p + off * randf() * r, "z": randf_range(2.0, 14.0), "v": off * randf_range(15.0, 70.0), "vz": randf_range(5.0, 40.0), "a": randf() * TAU,
			"av": randf_range(-6.0, 6.0), "m": 7, "tint": 0.0, "s": 2, "life": randf_range(0.8, 1.6), "max": 0.0, "ore": false, "hot": 0.0})

const SLAG := 0.5              # size of a block on its way
const REEL_GAP := 0.3          # one in so many seconds: they must not hide the cut
var reel_at := -1.0

## A block came off a hulk at p, z high: it tumbles back along the beam to your
## hold. base: the hulk's own place, to sort by.
func reel(p: Vector2, z := 10.0, base := INF):
	var me: Vector2 = g.S.player
	var dur := clampf(p.distance_to(me) / 170.0, 0.35, 1.1)
	if float(g.time) - reel_at < REEL_GAP and float(g.time) >= reel_at:
		return
	reel_at = float(g.time)
	add("slag", p, 9.0, randf() * TAU, HOT, (me - p) / dur, z, dur, base)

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

# ------------------------------------------------- engines and small stuff

## One engine's flame out of p along back. th is thrust (0 idles), k the size
## of the ship (voxel_world.gd plume(), which adds the glow).
func plume(v, p: Vector2, back: Vector2, th: float, col: Color, k: float, h := 4.0):
	if flames >= MAX_FLAMES or not on():
		return
	flames += 1
	var len := (REST + 24.0 * th) * k * (0.92 + 0.08 * sin(float(g.time) * 40.0 + p.x))
	Energy.exhaust(v, p, back.angle() + PI, len / 27.0, float(g.time) + p.x * 0.07, v.energy(col), h)
	if g.get("space_air") != null:
		g.space_air.exhaust(p + back * len * 0.55 - Vector2(0, h * float(v.view_tan)), back, len * 1.9, 7.0 * k, 0.35 + 0.65 * th)

const ENGINE := Color("#4d9dff")
const REST := 19.0             # px an engine flame stands with no thrust on
const COAST := 0.55            # thrust a ship holding its full speed shows

## How hard your engines look to burn: the thrust held, or a cruising flame
## that follows your speed ahead. A damaged engine bay coughs (damage.gd).
func burning() -> float:
	var s: float = g.damage.sputter() if g.get("damage") != null else 1.0
	var ahead: float = (g.S.velocity as Vector2).dot(Vector2.from_angle(float(g.S.facing))) / maxf(1.0, float(g.ship.st.top))
	var back := clampf(-float((g.ship.lateral_vis as Vector2).x), 0.0, 1.0)      # braking: the bow burns instead
	return maxf(float(g.ship.thrust_vis), COAST * clampf(ahead, 0.0, 1.0) * (1.0 - back)) * s

func _engines(v, _t: float):
	var vw = g.vworld
	var L = vw.layer
	var hot: float = g.drops.my_lights()      # (running down at a drop-off: careers/lights_out.gd)
	if vw.ship_shown() and hot > 0.04:
		var th: float = (burning() + float(g.dogfight.dash_vis) * 0.9) * hot
		var back := Vector2.from_angle(float(g.S.facing) + PI)
		var k: float = clampf(L.size_of(vw.hull_name()).x * vw.hull_scale() / 78.0, 0.8, 2.4) * sqrt(hot)
		v.spun = g.sroll.spin(L)
		for p in vw.fit.parts.spots(L, vw.hull_name(), "engine", vw.fit.parts.me, g.S.player, float(g.S.facing), vw.hull_scale()):
			plume(v, p, back, th, KithShips.flame(vw.hull_name(), ENGINE), k)
		v.spun = []
	for u in g.world().units:
		if flames < MAX_FLAMES and float(u.get("transit", 0.0)) <= 0.0 and g.drawer.visible(u.p, 140) and vw.has_unit(u):
			var nm: String = vw.unit_name(str(g.db.unit(int(u.kind)).key))
			for p in L.anchor(nm, "engine", u.p, float(u.angle)):
				plume(v, p, Vector2.from_angle(float(u.angle) + PI), float(g.fleet.R(u).get("th", 0.0)), ENGINE, clampf(L.size_of(nm).x / 70.0, 0.45, 1.4))
	for fe in vw.ferry_fx:
		var b := Vector2.from_angle(float(fe[1]) + PI)
		plume(v, fe[0] + b * 9.0, b, fe[2], ENGINE, 0.4, 0.0)

## The palette material nearest to a colour, among those that glow or not.
func mat_for(col: Color, glow: bool) -> int:
	var memo := glow_mats if glow else dull_mats
	var key := ((col.r8 >> 4) << 8) | ((col.g8 >> 4) << 4) | (col.b8 >> 4)
	if memo.has(key):
		return memo[key]
	if palette == null:
		palette = load("res://assets/voxel/palette.png").get_image()
	var best := 157
	var bd := INF
	for m in range(1, 239):
		var c := palette.get_pixel(m, 0)
		var lit := palette.get_pixel(m, 1).r * 4.0
		if c.a < 0.5 or (lit < 0.7 if glow else lit > 0.01):
			continue
		var d := Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length_squared()
		if d < bd:
			bd = d
			best = m
	memo[key] = best
	return best

func _cube(v, p: Vector2, col: Color, glow: bool, size: int, sc: float, a: float, z: float):
	v.put_tex(g.vworld.cube(mat_for(col, glow), size), p, a, sc, Energy.NONE, size + 1.0, z, TOP + 50.0)

## True if particle i of g.parts is drawn here and not flat (draw.gd).
func part_on(i: int) -> bool:
	return i >= g.parts.size() - MAX_PARTS

func _parts(v):
	for i in range(maxi(0, g.parts.size() - MAX_PARTS), g.parts.size()):
		var p: Dictionary = g.parts[i]
		if not g.drawer.visible(p.p, 20.0):
			continue
		var k := clampf(float(p.life) / float(p.max), 0.0, 1.0)
		var s := float(p.s)
		match int(p.get("k", 0)):
			2:
				_smoke(v, p.p, 1.0 - k, s * 1.5)
			0:
				_cube(v, p.p, p.col, false, 1 if s < 2.6 else 2, 0.5 + 0.7 * k, i * 1.3 + k * 7.0, 3.0)
			_:
				# hot: it burns out as it goes
				_cube(v, p.p, p.col, true, 1 if s < 3.0 else 2, 0.35 + 1.0 * k, i * 1.3 + k * 9.0, 4.0 + 6.0 * sin(k * PI))

## Cold smoke: the puff's later frames, once its fire has gone.
func _smoke(v, p: Vector2, u: float, r: float, order = null):
	Energy.puff(v, p, 0.45 + 0.54 * u, r / 12.0, Energy.NONE, 6.0, order)

## Battle damage on your hull (damage.gd draw_voxel): smoke, sparks, fires.
## wide: how wide each hole in the hull is (world px), for the fires in them.
func damage(v, puffs: Array, spots: Array, wear: float, wide: Array = []):
	if not on():
		return
	var t: float = g.time
	var top: float = g.S.player.y + 40.0
	for pf in puffs:
		var k := clampf(float(pf.life) / float(pf.max), 0.0, 1.0)
		if int(pf.k) == 0:
			# behind the hull, so it never hides it
			_smoke(v, pf.p, 1.0 - k, float(pf.s) * 1.5, g.S.player.y - 40.0)
		else:
			_cube(v, pf.p, FLARE if int(pf.k) == 1 else HOT, true, 1 if int(pf.k) == 1 else 2, 0.4 + 0.9 * k, k * 9.0, 9.0)
	if wear > 0.35:
		for i in range(spots.size()):
			g.blasts.flame(v, spots[i], t + i * 0.23, (maxf(0.16, float(wide[i]) / 60.0) * (0.5 + 0.6 * wear) if i < wide.size() else 0.16 + 0.2 * wear) * (0.85 + 0.15 * sin(t * 5.0 + i)), i * 1.9, 9.0, top + 1.0)

## Beams the ships of the local traffic use, and their engines (traffic.gd).
func _traffic(v, t: float):
	var tr = g.get("traffic")
	if tr == null:
		return
	for x in tr.beams_now(t):
		_beam(v, x[0], x[1], x[2], x[3], x[4], LIFT, LIFT)
		if x[4] == "jet":
			_mid_bite(v, x[1], t)

func _mid_bite(v, p: Vector2, t: float):
	Energy.mid(v, "vx_fx_bite_%d" % posmod(int(t * 15.0) + int(p.x), 6), p, LIFT, 0.0, 0.5, Energy.NONE, TOP + 30.0)

## What goes on round your ship: guns charging, venting heat, the fuel hose
## and tow chain, the scan pulse and the edge of controlled space.
func _around(v, t: float, dt: float):
	var ship = g.ship
	var me: Vector2 = g.S.player
	if g.vworld.ship_shown():
		if float(ship.door) > 0.05:
			# the cargo door's lit sill while it takes ore in
			var ax := Vector2.from_angle(float(g.S.facing))
			for k in range(-2, 3):
				_cube(v, me - ax * g.drawer.hull_half() * 0.6 + ax.orthogonal() * k * 2.5 * float(ship.door), SHIELD, true, 2, 0.9, ax.angle(), 9.0)
		if ship.firing and float(ship.fire_time) < 0.4 or ship.charge_cd > 0.6:
			var c := clampf(float(ship.fire_time) / 0.25, 0.0, 1.0)
			for i in range(mini(6, maxi(1, int(ship.st.mounts)))):
				Energy.orb(v, ship.muzzle_world(i), 2.5 + 4.0 * c, v.energy(ship.beam_color()), t + i * 0.2, g.mfx.lift() + 2.0, me.y + 1.0)
		if g.sguns.charge > 0.05:
			# a railgun winding up at its muzzle (the nose if it isn't drawn)
			var c := clampf(float(g.sguns.charge) / float(g.sguns.t("rail").charge), 0.0, 1.0)
			var glow = v.energy(g.sguns.t("rail").col)
			var shown := false
			var fit: Array = g.sguns.fit()
			for i in range(fit.size()):
				if str(fit[i]) == "rail":
					for tp in g.vworld.fit.tips("fit_gun", i):
						Energy.orb(v, tp, 1.5 + 3.5 * c, glow, t + i * 0.2, g.vworld.fit.gun_lift(i), TOP)
						shown = true
			if not shown:
				Energy.orb(v, me + Vector2.from_angle(float(g.S.facing)) * g.drawer.hull_half() * 0.9, 2.0 + 5.0 * c, glow, t, LIFT, TOP)
		steam_t -= dt
		if ship.overheated and steam_t <= 0.0 and dt > 0.0:
			steam_t = 0.07
			var side := 1.0 if randf() < 0.5 else -1.0
			var out := Vector2.from_angle(float(g.S.facing) + side * PI * 0.5)
			add("puff", me + out * 8.0, 6.0, 0.0, HOT, out * randf_range(20.0, 45.0) + (g.S.velocity as Vector2) * 0.8, 9.0, 0.6)
	for u in g.world().units:
		if str(g.db.unit(int(u.kind)).key) == "tanker" and g.fleet.R(u).get("hose", false) and g.drawer.visible(u.p, 140):
			_hose(v, u.p + Vector2.from_angle(float(u.angle)) * 15.0, me, t)
	var rs: Dictionary = g.fuel.rescue
	if not rs.is_empty() and str(rs.phase) == "tow":
		Energy.chain(v, (rs.p as Vector2) - Vector2.from_angle((-(rs.p as Vector2)).angle()) * 18.0, me, Energy.NONE, 7.0, 3.0)
	var ex = g.get("explore")
	if ex != null and float(ex.ping_fx) > 0.0:
		g.blasts.wave(ex.ping_at, ex.ping_range(), 1.0 - float(ex.ping_fx), Color(0.4, 0.8, 1.0))
	var hit: float = ship.border_hit
	if hit > 0.01:
		var bc: Vector2 = ship.border_centre()
		var a0: float = (me - bc).angle()
		# a wall of cubes where you touch it, thinning out along the line
		var step := 13.0 / maxf(1.0, ship.border())
		for k in range(-14, 15):
			var f := hit * (1.0 - absf(k) / 15.0)
			for row in range(3):
				var w := f * (0.65 + 0.35 * sin(t * 9.0 + k * 1.7 + row * 2.1)) - row * 0.16
				if w > 0.05:
					_cube(v, bc + Vector2.from_angle(a0 + k * step) * (ship.border() + row * 7.0), SHIELD, true, 3, 0.4 + 1.5 * w, a0 + t * 0.6 + k, 3.0 + 9.0 * row + 5.0 * w)

const SHIELD := Color("#2aa8e0")

func _hose(v, a: Vector2, b: Vector2, t: float):
	var m := (a + b) * 0.5 + (b - a).orthogonal().normalized() * 6.0 * sin(t * 3.0)
	var n := clampi(int(a.distance_to(b) / 3.0), 4, 40)
	for i in range(n + 1):
		var f := float(i) / n
		var lit := fposmod(f - t * 1.5, 0.33) < 0.07
		_cube(v, a.lerp(m, f).lerp(m.lerp(b, f), f), Color("#9be37a") if lit else Color("#3d4a3a"), lit, 2, 1.2 if lit else 0.9, (b - a).angle(), 6.0)
