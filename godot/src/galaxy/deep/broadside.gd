extends RefCounted
## What every giant that is fought BROADSIDE shares (old_ram.gd, squatter.gd: those that
## need a big ship, deep.gd BIG): your ship's sides and her guns, its six weak places in
## three stages, and the order its moves come in. The beast's own file has the rest.
##
## While you hold fire your ship turns her nearer side to where you aim (helm(), from
## dogfight.gd) and all her guns on it go off from bow to stern (battery(), from
## combat.gd): guns that have waited CHARGE seconds hit twice as hard.
##
## A beast that extends this has _orders() (its moves, a list a stage), _says() (what is
## said the first time of each), _sets() (goals.gd), _rest_by() (the move that leaves it
## open), bulk() (the middle of it), a func _m_<move>(dt) for each move, and done(), again().

const Goals := preload("res://src/galaxy/deep/goals.gd")

const SPOTS := 6
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot on a part it isn't the turn of
const CLENCH := 0.55
const OPEN := 1.9

# your ship
const HALF := {"S": 40.0, "M": 70.0, "L": 125.0, "XL": 165.0, "X": 215.0}     # half as long, half as wide, guns a side
const BEAM := {"S": 24.0, "M": 36.0, "L": 46.0, "XL": 62.0, "X": 84.0}
const GUNS := {"S": 3, "M": 4, "L": 6, "XL": 8, "X": 10}
const RELOAD := 0.8
const CHARGE := 2.0               # s your guns wait for a volley at twice the strength
const ARC := 0.60                 # how far off her side they still aim
const SLACK := 0.42
const SHOT_V := 900.0
const SHOT_T := 0.80
const HELP := 0.55                # rad/s her helm is quicker by while you hold fire

var d                             # deep.gd
var g
var h                             # the place: whaling.gd, or one on it
var own_col := Color.WHITE        # of its light
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (flying in), fight, dying, dead
var hp := 1.0
var top := 1.0
var dps := 20.0                   # what your guns do a second
var pools: Array = []
var targets: Array = []
var p := 0
var seq: Array = []
var si := 0
var last := -1
var move := ""
var ms := 0
var mt := 0.0
var tell := 1.2
var breathe := 1.5
var open_t := 0.0
var flash := 0.0
var hot := {}
var edge := 0.0
var trace: Array = []
var told := {}
var hinted := {}
var lane: Array = []
var marks: Array = []             # {p, r, t, of}: where a blow has just landed
var chips: Array = []
var flares: Array = []
var held_t := 0.0                 # you hold fire
var load_t := 0.0                 # your guns are ready again in ...
var charge := CHARGE              # and have waited so long
var volley: Array = []            # rounds of it still to go: {t, x, side, dmg, k}
var fired := 0                    # tests

func _orders() -> Array:
	return []

func _says() -> Dictionary:
	return {}

func _sets() -> Array:
	return []

func _rest_by() -> String:
	return ""

## The middle of it, where your guns look when nothing better shows.
func bulk() -> Vector2:
	return Vector2.ZERO

func done(_wait := 0.4):
	pass

func _burst(_c: int):
	pass

func _die():
	pass

func size_up(tier: int):
	dps = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 43.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, _sets(), _rest_by())
	pools = []
	for i in range(SPOTS):
		pools.append(top / SPOTS)

func spots() -> int:
	return SPOTS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / SPOTS), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(SPOTS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func blocks(_at: Vector2) -> bool:
	return false

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func left() -> int:
	return pools.filter(func(k): return float(k) > 0.0).size()

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

static func v3(b: Vector2, height := 0.0) -> Vector3:
	return Vector3(b.x, b.y, height)

static func v2(b: Vector3) -> Vector2:
	return Vector2(b.x, b.y)

func once(k: String) -> bool:
	if told.has(k):
		return false
	told[k] = true
	return true

func once_ever(k: String) -> bool:
	if hinted.has(k):
		return false
	hinted[k] = true
	return true

func alive(i: int) -> bool:
	return float(pools[i]) > 0.0

func cls() -> String:
	return str(g.db.hull(int(g.S.hull_id)).get("cls", "L"))

func half() -> float:
	return float(HALF.get(cls(), 125.0))

## How much more time a ship this heavy needs to get out of the way: 1 to 1.6.
func slow() -> float:
	return clampf(230.0 / maxf(60.0, float(g.ship.st.top)), 1.0, 1.6)

func beam() -> float:
	return float(BEAM.get(cls(), 46.0))

## The two ends of what of her can be hit: not her last plates, so that lying side on to it isn't a mistake.
func keel() -> Array:
	var f := Vector2.from_angle(float(g.S.facing)) * maxf(half() * 0.72 - beam() * 0.6, 4.0)
	return [me() + f, me() - f]

## Where you aim: the pointer, or the gold cluster you can see, or all of it.
func aim_at() -> Vector2:
	if g.dogfight.face_at != null:
		return (g.dogfight.face_at as Vector2) - h.at
	var best := Vector2.INF
	for s in targets:
		if not s.disabled and ((s.p as Vector2) - h.at).distance_to(me()) < best.distance_to(me()):
			best = (s.p as Vector2) - h.at
	return best if best != Vector2.INF else bulk()

## The way her nose must point to bring her nearer side to bear, or null: you aren't firing.
func helm():
	if stage != "fight" or held_t <= 0.0:
		return null
	var f := float(g.S.facing)
	var a := (aim_at() - me()).angle()
	var off := INF
	for sd in [-1.0, 1.0]:
		var o := wrapf(a + sd * PI / 2 - f, -PI, PI)
		if absf(o) < absf(off):
			off = o
	return f + signf(off) * maxf(0.0, absf(off) - SLACK)

## All her guns on one side, from bow to stern. dmg: what her guns do a second. true: her nose guns stay still.
func battery(dmg: float, _dt: float) -> bool:
	if stage != "fight":
		return false
	held_t = 0.25
	if load_t > 0.0 or not volley.is_empty():
		return true
	var o := wrapf((aim_at() - me()).angle() - float(g.S.facing), -PI, PI)
	if absf(absf(o) - PI / 2) > ARC:
		return true                                      # she is still coming round
	var n := int(GUNS.get(cls(), 6))
	var k := 2.0 if charge >= CHARGE else 1.0
	for i in range(n):
		volley.append({"t": 0.045 * i, "x": lerpf(0.72, -0.72, float(i) / (n - 1)) * half(), "side": signf(o), "dmg": dmg * RELOAD * k / n, "k": k})
	load_t = RELOAD
	charge = 0.0
	fired += 1
	g.S.velocity = (g.S.velocity as Vector2) - Vector2.from_angle(float(g.S.facing) + signf(o) * PI / 2) * 16.0 * k
	d.quake(3.0 * k)
	g.audio.play("sw_capital", g.S.player, 1.0 + k, 1.0 if k < 2.0 else 0.8)
	if k > 1.0:
		g.float_text(g.S.player + Vector2(0, -60), "FULL BROADSIDE", Color("#ffe0a0"))
	return true

func _guns(dt: float):
	held_t = maxf(0.0, held_t - dt)
	load_t = maxf(0.0, load_t - dt)
	if held_t <= 0.0:
		charge = minf(CHARGE, charge + dt)
	else:
		var want = helm()
		if want != null:
			g.S.facing = float(g.S.facing) + clampf(wrapf(float(want) - float(g.S.facing), -PI, PI), -HELP * dt, HELP * dt)
	for i in range(volley.size() - 1, -1, -1):
		var s: Dictionary = volley[i]
		s.t = float(s.t) - dt
		if float(s.t) > 0.0:
			continue
		volley.remove_at(i)
		var f := float(g.S.facing)
		var out := f + float(s.side) * PI / 2
		var from: Vector2 = g.S.player + Vector2.from_angle(f) * float(s.x) + Vector2.from_angle(out) * beam()
		var a := out + clampf(wrapf((aim_at() - me()).angle() - out, -PI, PI), -ARC, ARC)
		var way := Vector2.from_angle(a)
		g.dogfight.spawn(from, way * SHOT_V, SHOT_T, float(s.dmg), 0, "you", 1)
		g.cfx.muzzle(from, way, 0, Color("#ffcf80"), "sw_cannon", 1.5 * float(s.k))
		g.strikes.dust(from + way * 26.0, 15.0 * float(s.k))

func light(at: Vector3, r: float, k: float, of := 0.6, col := Color.TRANSPARENT):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col if col.a > 0.0 else own_col})

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

## Something small thrown up. k: which, by the beast's own list (its draw_rest()).
func chip(at: Vector3, v: Vector3, s: float, k: int):
	if chips.size() < 60:
		chips.append({"p": at, "v": v, "s": s, "k": k, "t": 0.0, "a": rng.randf() * TAU})

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _next():
	if goals.owed and p < 2:
		start(goals.fall)
		return
	if phase() > p:
		p = phase()
		d.stage_up(p)
		seq = []
		si = 0
		start("reel")
		return
	if si >= seq.size():
		var L: Array = _orders()[p]
		var i := 0 if last < 0 else rng.randi() % L.size()
		if i == last:
			i = (i + 1) % L.size()
		last = i
		seq = L[i]
		si = 0
	var m = seq[si]
	si += 1
	start(m, 1.45 - 0.10 * p)

func start(what: String, warn := 1.2):
	move = what
	tell = warn * slow()
	ms = 0
	mt = 0.0
	told = {}
	d.landed = {}
	trace.append(what)
	if _says().has(what) and once_ever(what):
		d.hint(_says()[what])

func to_ms(k: int):
	ms = k
	mt = 0.0

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or not alive(c):
		return
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if goals.now().has(c) or goals.down else HIDE
	if goals.down and p < 2 and left() <= 4 - 2 * p - 1:
		return                                       # one ahead is as much as it gives you
	amt = minf(amt, float(pools[c]))
	hot[c] = 0.7
	flash = maxf(flash, 0.06)
	pools[c] = float(pools[c]) - amt
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	hp = 0.0
	for k in pools:
		hp += float(k)
	if left() == 0:
		_die()

## Her heavy rounds, each with its tail.
func draw_rounds(ci: CanvasItem):
	var df = g.dogfight
	for i in range(df.b_pos.size()):
		if df.b_own[i] == 0 and df.b_kind[i] == 1:
			var a: Vector2 = df.b_pos[i]
			var way: Vector2 = (df.b_vel[i] as Vector2).normalized()
			ci.draw_line(a - way * 62.0, a, Color(1.0, 0.52, 0.16, 0.28), 17.0)
			ci.draw_line(a - way * 46.0, a, Color(1.0, 0.70, 0.28, 0.80), 9.0)
			ci.draw_line(a - way * 26.0, a + way * 5.0, Color(1.0, 0.97, 0.82), 5.0)
