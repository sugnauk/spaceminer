extends RefCounted
## Ordinary doors in a planned site (scene.doorways): two leaves across the way
## into a side room. Nothing to unlock. Shut, they stop sight and shots but
## never bar the way: whoever walks up pushes them open and they swing shut
## behind them. Go through hard instead, in a slide or with a kick (the strike
## key, standing at one), and they burst: whoever is close behind is stunned
## for a second, whoever stood right at them is knocked flat, and everybody in
## earshot knows. So walking in is quiet and kicking it in is loud.
## This is the plain end of one ladder. Doors you must earn keep their own ways
## in, and no boot opens them: a keycard or a hack (site_stealth.gd), power
## (site_power.gd), your torch on a sealed ship's pressure doors
## (site_breach.gd), a breach charge on armour (site_bunker.gd). What a forced
## door does to whoever is behind it is shock() for all of them; the bigger the
## door, the longer.
##
##   hang()         doors of a yard on a planet (surface.gd), which has no plan
##   setup()        after everything else in derelict.gd setup() is in place
##   stops(a, b)    los(): a shut door between two points
##   at(p, r)       is there a shut door here?
##   kick()         melee(): true if there was one to kick
##   blast(p, r)    explode(): they burst, but stun nobody
## It keeps dice of its own, so a site's guards and loot fall as they did.

const BigRows := preload("res://src/stations/big_rows.gd")
const Hits := preload("res://src/onfoot/hit_moves.gd")
const T := 24.0                  # derelict.gd tile size
const LOOK := {"derelict": "steel", "facility": "office", "topfloor": "office", "outpost": "hut"}
const SHARE := 0.75              # of the doorways that could have one
const MOST := 10
const APART := 3.0 * T
const WIDE := [2, 4]             # tiles across
const NEAR := 22.0               # walking up to one this close opens it
const CLEAR := 32.0              # and it waits until nobody is this close
const WAIT := 0.8                # s
const OPEN_T := 0.16
const SHUT_T := 0.45
const OPEN_A := 1.5              # radians a leaf swings
const BURST_A := [1.95, 1.7]     # each leaf, thrown back
const BURST_T := 0.1
const SLIDE_R := 15.0            # a slide this close goes through
const KICK_R := 34.0
const KICK_T := 0.07             # s from the key to your boot
const KICK_CD := 0.55
const STUN_R := 92.0             # behind it
const STUN_T := 1.0
const FLAT_R := 30.0             # right behind it
const FLAT_DMG := 12.0
const LOUD := 0.75               # of how far a shot carries

var s                            # the scene
var list: Array = []             # {i, p, u (along it), n (through it), half, rect, k 0..1, sd (which way it swings), hold, burst, tn}
var booted := -9.0               # when you last put your boot to something
var boot := {}                   # a kick on its way: {d, t}
var bursts := 0                  # breached here so far
var look := "steel"
var gone := {}                   # who was where at the last step: people's own index -> p

func _init(scene):
	s = scene

func applies() -> bool:
	if str(BigRows.kit(s).get("door", "")) != "" or bool(s.plan.get("only_swing", false)):
		return true
	return not s.ship_mode and not s.plan.is_empty() and LOOK.has(str(s.plan.get("theme", ""))) \
		and str(s.get_script().resource_path).ends_with("/derelict.gd")

func setup():
	list = []
	if not applies():
		return
	var big: String = str(BigRows.kit(s).get("door", ""))
	look = big if big != "" else str(LOOK.get(str(s.plan.theme), "steel"))
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0xd002
	var locked := _locked()
	var arena: bool = s.Duel.arena(s.mission) != Vector2i.ZERO
	for run: Array in s.plan.get("swing", []):      # drawn by hand (line_dead.gd): always there
		var d := _door(run, locked)
		if not d.is_empty():
			d.i = list.size()
			list.append(d)
	if bool(s.plan.get("only_swing", false)):         # a set piece (set_piece.gd): those and no more
		return
	var found: Array = []
	for run in BigRows.door_runs(s) if not arena else []:
		var d := _door(run, locked)
		if not d.is_empty():
			found.append(d)
	for i in range(s.rooms.size() if big == "" else 0):
		if i == s.start_room or bool(s.plan.rooms[i].big) or arena and i == s.goal_room:
			continue
		for run in _runs(s.SitePower._seal_tiles(s, i)):
			var d := _door(run, locked)
			if not d.is_empty():
				found.append(d)
	# the ones with somebody behind them first: a door is worth a boot for that
	var held := found.filter(func(q): return _held(q))
	found = found.filter(func(q): return not held.has(q))
	while not (held.is_empty() and found.is_empty()) and list.size() < MOST:
		var from: Array = found if held.is_empty() else held
		var d: Dictionary = from.pop_at(r.randi() % from.size())
		if r.randf() < SHARE and not list.any(func(q): return (q.p as Vector2).distance_to(d.p) < APART):
			d.i = list.size()
			list.append(d)

## Doors somebody else has a place for (planets/ground_rows.gd): {p, u, n, half, look}.
func hang(some: Array):
	for q in some:
		var across := (q.u as Vector2) * float(q.half) + (q.n as Vector2) * T * 0.5
		look = str(q.look)
		list.append({"i": list.size(), "p": q.p, "u": q.u, "n": q.n, "half": q.half, "rect": Rect2(q.p - across, across * 2.0), "k": 0.0, "sd": 1.0, "hold": 0.0, "burst": -1.0, "going": false})

## Does anybody stand where this door would catch them, on either side?
func _held(d: Dictionary) -> bool:
	return s.enemies.any(func(e): return not e.dead and (e.p as Vector2).distance_to(d.p) < STUN_R * 1.8 and s.los(d.p, e.p))

## Tiles with a lock on them, open or not.
func _locked() -> Dictionary:
	var out := {}
	for q in s.sec.get("locks", []) + s.power.get("seals", []) + s.bunker.get("locks", []):
		for c in q.tiles:
			out[c] = true
	return out

## Doorway tiles, sorted into straight openings.
static func _runs(tiles: Array) -> Array:
	var left := {}
	for q in tiles:
		left[q] = true
	var out: Array = []
	for q in tiles:
		if not left.has(q):
			continue
		left.erase(q)
		var run: Array = [q]
		var k := 0
		while k < run.size():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if left.has(run[k] + d):
					left.erase(run[k] + d)
					run.append(run[k] + d)
			k += 1
		run.sort()
		out.append(run)
	return out

## The door that fits this opening, or {}: straight, a wall at both ends, a
## floor on both sides, and nothing standing in it.
func _door(run: Array, locked: Dictionary) -> Dictionary:
	var n: int = run.size()
	if n < int(WIDE[0]) or n > int(WIDE[1]):
		return {}
	var a: Vector2i = run[0]
	var b: Vector2i = run[n - 1]
	var u := Vector2i(1, 0) if a.y == b.y else Vector2i(0, 1)
	if a.x != b.x and a.y != b.y or b - a != u * (n - 1):
		return {}
	if s.tiles.has(a - u) or s.tiles.has(b + u):
		return {}
	var over := Vector2i(u.y, u.x)
	for q in run:
		if locked.has(q) or not s.tiles.has(q + over) or not s.tiles.has(q - over):
			return {}
	var rect := Rect2(Vector2(a) * T, Vector2(b - a + Vector2i.ONE) * T)
	for q in s.solids + s.covers:
		if (q as Rect2).intersects(rect):
			return {}
	if rect.get_center().distance_to(s.exit_p) < T * 4.0:
		return {}
	return {"i": 0, "p": rect.get_center(), "u": Vector2(u), "n": Vector2(over), "half": n * T * 0.5, "rect": rect, "k": 0.0, "sd": 1.0, "hold": 0.0, "burst": -1.0, "going": false}

# ------------------------------------------------------------------- asking

func shut(d: Dictionary) -> bool:
	return float(d.burst) < 0.0 and float(d.k) < 0.5

## How far through it p is (its sign: which side), and how far along.
static func over(d: Dictionary, p: Vector2) -> Vector2:
	var q: Vector2 = p - (d.p as Vector2)
	return Vector2(q.dot(d.n), q.dot(d.u))

## A shut door across the line from a to b.
func stops(a: Vector2, b: Vector2) -> bool:
	for d in list:
		if not shut(d):
			continue
		var qa := over(d, a)
		var qb := over(d, b)
		if (qa.x < 0.0) == (qb.x < 0.0):
			continue
		if absf(lerpf(qa.y, qb.y, qa.x / (qa.x - qb.x))) < float(d.half):
			return true
	return false

func at(p: Vector2, r := 0.0) -> bool:
	return list.any(func(d): return shut(d) and absf(over(d, p).x) < r + 6.0 and absf(over(d, p).y) < float(d.half) + r)

## The shut door you would kick now, or {}.
func ahead() -> Dictionary:
	var p: Vector2 = s.player.p
	for d in list:
		var q := over(d, p)
		if shut(d) and absf(q.x) < KICK_R and absf(q.y) < float(d.half) and (s.aim as Vector2).dot(d.n * -signf(q.x)) > 0.5:
			return d
	return {}

func prompt() -> String:
	if list.is_empty() or s.rolls.busy() or s.rolls.at_ease() or ahead().is_empty():
		return ""
	return s.g.controls.prompt("melee") + " Kick the door in"

# ------------------------------------------------------------------ kicking in

## Your legs, for motion.gd: how far through a kick you are, or under 0. Once
## the boot has landed, walking on cuts the rest short.
func booting() -> float:
	var u := (float(s.t) - booted) / Hits.KICK_T
	return u if u < 1.0 and (u < 0.55 or not s.player.moving) else -1.0

func put_boot():
	booted = float(s.t)

func kick() -> bool:
	if list.is_empty() or s.dead or s.rolls.busy() or s.melee_cd > 0.0 or not boot.is_empty():
		return false
	var d := ahead()
	if d.is_empty():
		return false
	s.melee_cd = KICK_CD
	boot = {"d": d, "t": KICK_T, "from": s.player.p}
	put_boot()
	s.acts.play("kick", s.player.p + (d.n as Vector2) * -signf(over(d, s.player.p).x) * 30.0)
	return true

## It flies open away from `from`. loud: you did it, so it stuns and is heard.
func burst(d: Dictionary, from: Vector2, loud := true):
	if float(d.burst) >= 0.0:
		return
	var side := -signf(over(d, from).x)
	if side == 0.0:
		side = 1.0
	d.sd = side
	d.burst = float(s.t)
	var p: Vector2 = d.p
	var way: Vector2 = d.n * side
	var z: float = s.ground_lift(p)
	s.g.audio.play("break", Vector2.ZERO, -1.0)
	s.feel.sound("clamp", 0.0, 0.7)
	for i in range(8):
		s.acts.smoke(p + (d.u as Vector2) * s.acts.rng.randf_range(-1.0, 1.0) * float(d.half) + way * s.acts.rng.randf_range(0.0, 16.0), z - 4.0, 0.5, true)
	for i in range(2):
		s.acts.chips(p, way, 7, z + 12.0, "vx_kd_%s_bit%d" % [look, i], 1.0)
	if not loud:
		return
	bursts += 1
	s.shake = maxf(s.shake, 0.6)
	s.feel.hold = maxf(s.feel.hold, 0.05)
	shock(p, way, float(d.half), STUN_T, from)
	s.alert_near(p, s.hear_r() * LOUD)

## A door at p, half as wide as half, has just gone in along way: whoever is
## behind it is stunned for secs, whoever stood right at it is on their back.
## Returns how many it caught.
func shock(p: Vector2, way: Vector2, half: float, secs: float, from: Vector2) -> int:
	var n := 0
	for e in s.enemies:
		if e.dead or e.get("surrendered", false) or s.duel.owns(e) or str(e.get("role", "")) == "turret":
			continue
		var off: Vector2 = (e.p as Vector2) - p
		var q := Vector2(off.dot(way), off.dot(way.orthogonal()))
		if q.x < -4.0 or q.x > STUN_R or absf(q.y) > half + q.x * 0.6 + 8.0 or not s.los(p + way * 8.0, e.p):
			continue
		n += 1
		if q.x < FLAT_R and absf(q.y) < half and s.Tackle.ordinary(e) and not s.flies(e) and not s.tackles.firm(e):
			s.tackles.fell(e, way, secs + 0.4)
			e.p = s.move(e.p, way * 14.0, 6.0)
			s.hurt_enemy(e, FLAT_DMG * s.g.personal.dmg_mult(), from, true)
		else:
			e.stagger = maxf(float(e.get("stagger", 0.0)), secs * (0.4 if e.boss else 1.0))
			e.shield_down = maxf(float(e.get("shield_down", 0.0)), secs)
		if str(e.state) == "patrol":
			e.state = "fight"
	return n

func blast(p: Vector2, r: float):
	for d in list:
		if float(d.burst) < 0.0 and (d.p as Vector2).distance_to(p) < r + float(d.half) * 0.5:
			burst(d, p, false)

# ---------------------------------------------------------------- every frame

## Everybody on their feet.
func _people() -> Array:
	var out: Array = s.enemies.filter(func(e): return not e.dead and str(e.get("role", "")) != "turret")
	out.append_array(s.allies.filter(func(a): return not a.down))
	out.append_array(s.hostages + s.bots)
	if s.get("staff") != null:
		out.append_array(s.staff)
	for q in [s.crew, s.vip]:
		if not q.is_empty():
			out.append(q)
	return out

func step(dt: float):
	if list.is_empty():
		return
	if not boot.is_empty():
		boot.t = float(boot.t) - dt
		if float(boot.t) <= 0.0:
			burst(boot.d, boot.from)
			boot = {}
	var people := _people()
	var was: Dictionary = gone
	gone = {}
	var n := 0
	for q in people:
		gone[n] = q.p
		n += 1
	var me: Vector2 = s.player.p
	var go: Vector2 = me - was.get(-1, me)
	gone[-1] = me
	for d in list:
		if float(d.burst) >= 0.0:
			continue
		var q := over(d, me)
		var mine: bool = absf(q.y) < float(d.half) and not s.dead
		if mine and s.rolls.going() and float(d.k) < 0.8 and absf(q.x) < SLIDE_R and (s.player.roll_dir as Vector2).dot(d.n) * q.x < 0.0:
			burst(d, me)
			continue
		var by := 0.0                     # which side somebody comes from
		var busy: bool = mine and absf(q.x) < CLEAR
		if mine and not s.rolls.going() and _comes(d, q, go, dt):
			by = signf(q.x)
		n = 0
		for o in people:
			var c := over(d, o.p)
			if absf(c.y) < float(d.half) + 4.0 and absf(c.x) < CLEAR:
				if absf(c.x) < 10.0 or float(d.k) > 0.0:
					busy = true
				if by == 0.0 and _comes(d, c, (o.p as Vector2) - was.get(n, o.p), dt):
					by = signf(c.x)
			n += 1
		if by != 0.0 and not bool(d.going):
			if float(d.k) <= 0.05:
				d.sd = -by
				s.g.audio.play("panel", Vector2.ZERO, s.feel.far_db(d.p, -12.0))
			d.going = true
		if bool(d.going):
			d.k = minf(1.0, float(d.k) + dt / OPEN_T)
			d.hold = WAIT if busy else float(d.hold) - dt
			if float(d.hold) <= 0.0 and float(d.k) >= 1.0:
				d.going = false
		else:
			d.k = maxf(0.0, float(d.k) - dt / SHUT_T)

## Is somebody at q (over()), having moved by go, walking into it?
func _comes(d: Dictionary, q: Vector2, go: Vector2, dt: float) -> bool:
	if absf(q.x) < 7.0:
		return true
	var v := -go.dot(d.n) * signf(q.x) / maxf(dt, 0.001)
	return v > 12.0 and v < 900.0 and absf(q.x) < maxf(NEAR, v * 0.17)

# -------------------------------------------------------------------- drawing

## How far each leaf stands open, radians.
func swing(d: Dictionary, leaf: int) -> float:
	if float(d.burst) < 0.0:
		return OPEN_A * smoothstep(0.0, 1.0, float(d.k))
	var age := float(s.t) - float(d.burst)
	var to: float = BURST_A[leaf]
	if age < BURST_T:
		return lerpf(0.0, to, age / BURST_T)
	return to - 0.45 * absf(sin((age - BURST_T) * (9.0 + leaf * 2.0))) * exp(-(age - BURST_T) * 4.5)      # off the wall and back

func draw(v):
	for d in list:
		if not s.visible_at(d.p, 70.0):
			continue
		var long := float(d.half)
		var a0 := (d.u as Vector2).angle()
		var turn := signf((d.u as Vector2).rotated(PI * 0.5).dot(d.n)) * float(d.sd)
		var z: float = s.ground_lift(d.p)
		var tn: Color = s.tint(s.RUST_SLOT)
		for i in range(2):
			var hinge: Vector2 = d.p + (d.u as Vector2) * long * (-1.0 if i == 0 else 1.0)
			var a := a0 + turn * swing(d, i) if i == 0 else a0 + PI - turn * swing(d, i)
			var mid := hinge + Vector2.from_angle(a) * long * 0.5
			v.put("vx_kd_%s_%d%s" % [look, int(round(long / 12.0)), "_bent" if float(d.burst) >= 0.0 else ""], mid, a, 1.0, tn, z, mid.y + 0.05)
			v.put("vx_kd_%s_post" % look, hinge, a0, 1.0, tn, z, hinge.y + 0.08)
