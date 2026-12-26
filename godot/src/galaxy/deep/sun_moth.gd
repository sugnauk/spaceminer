extends RefCounted
## The Sunwing (the "Sun moth" while it was drawn, and still in the code). It lives in the light of a star, and that light burns you:
## the only shade is behind the moth itself, in front of its eyes. deep/deep.gd
## has the ship and your tries; corona.gd the star, its light and every shade in
## it; moth_body.gd draws it. Positions count from the middle of the place, y
## down, the star at the top; heights from your plane. It asks the same of the
## engine as moon_worm.gd.
##
## Everything it has is in its eyes, two a stage: in its fore wings, in its
## hind wings, and in its head. An eye shot out tears its wing open: the moth
## throws less shade, but the torn piece drifts, and is shade of its own that
## stays. Your heat (`heat`, 0..1) climbs in the open and falls in the shade;
## full, it burns the hull. `stare` has a beam an eye, so each one gone is one less.

const Body := preload("res://src/galaxy/deep/moth_body.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Energy := preload("res://src/art/energy.gd")

const NAME := "THE SUNWING"
const FIRE := Color(1.0, 0.50, 0.18)
const COL := FIRE
const DEATH := ["INTO THE LIGHT", "Blind, it goes to the one thing it can still feel"]
const RISE := [[], ["ITS WINGS ARE TORN", "Less of it stands between you and the star. Use the pieces"], ["IT KEEPS THE LAST TWO", "Its own eyes. It will not look away from you now"]]
const WAY_IN := "The light burns. Fly from shadow to shadow, behind the rocks"
const BLOWS := {}

const EYES := 6
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const SETS := [[0, 1], [2, 3], [4, 5]]
const BIG := 1.12                 # how much bigger than its model
const REACH := 74.0               # how wide a way it takes, diving
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot that lands on bare wing
const CLENCH := 0.30              # on an eye while it is narrowed
const OPEN := 1.6                 # and while it basks
const PHASES := [1.0, 0.667, 0.334]
const DIVE := 1120.0              # how fast it comes at you
const CLAP_R := 330.0
const BURN := [0.085, 0.10, 0.115]        # how much hotter you get in a second of open light, by stage
const COOL := 0.42
const SCALE_V := 400.0

const PHASE_WARN := 0.10
const SEQS := [
	[["stare", "gust", "flare"], ["dive", "dust", "flare"], ["gust", "clap", "flare"], ["dust", "stare", "flare"]],
	[["glare", "stare", "flare"], ["dive", "gust", "flare"], ["dust", "clap", "dive", "flare"], ["stare", "glare", "flare"]],
	[["glare", "clap", "flare"], ["dive", "stare", "flare"], ["gust", "dust", "dive", "flare"], ["clap", "glare", "flare"]],
]
const HINTS := {
	"stare": "Every eye it opens burns a line. Keep moving, or dash across",
	"gust": "It throws its burning scales. There is a gap in them",
	"dive": "It folds its wings and falls on you: get off its line, or dash",
	"dust": "The dust it sheds takes fire. Don't stay in it",
	"clap": "Its wings go up: get away before they come down",
	"flare": "The star is about to flare. Get behind something",
	"glare": "It has gone up before the star. Watch where its shadow falls: it comes down there",
	"bask": "It turns its wings to the light: shoot the eyes",
}
## Said as you go in again.
const AGAIN := ["The gold eyes take a shot in full, whatever it is doing", "Its shade is the safe place, and the dangerous one", "The torn pieces throw a shade that stays"]

var d                             # deep.gd
var g
var h                             # corona.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (flying in), fight, dying, dead
var hp := 1.0
var top := 1.0
var pools: Array = []             # what is left in each eye
var targets: Array = []           # what your guns see: its eyes
var p := 0
var seq: Array = []
var si := 0
var last := -1
var move := ""
var ms := 0
var mt := 0.0
var tell := 1.1
var breathe := 1.5
var open_t := 0.0
var flash := 0.0
var hot := {}
var edge := 0.0
var tension := 0.0
var trace: Array = []
var told := {}
var hinted := {}

var heat := 0.0                   # yours
var sear := 0.0                   # s till it burns you again
var q := Vector2(0, -160)         # the middle of its chest
var qv := Vector2.ZERO
var to := Vector2(0, -160)
var pace := 260.0
var z := 0.0
var a := PI / 2                   # which way it looks
var turn := 1.8
var look := PI / 2                # ... and its head
var tilt := 0.35                  # how far its back leans to you
var tilt_to := 0.35
var lift := 0.15                  # its wings: raised, spread forward, the stroke
var lift_to := 0.15
var fan := 0.0
var fan_to := 0.0
var amp := 0.10
var amp_to := 0.10
var beat := 0.0
var quick := 4.0                  # how fast its wings follow
var wide := 0.6                   # its eyes: 0 narrowed .. 1 open
var wide_to := 0.6
var alert := 0.0
var lift_v := 0.0                 # (its wings swing past where they are going, and back)
var fan_v := 0.0
var droop := [0.0, 0.0]           # each side's own: hurt, or on the inside of a turn
var droop_v := [0.0, 0.0]
var lids: Array = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]      # each eye's: it blinks, or was hit
var winks: Array = [2.0, 2.3, 2.6, 2.9, 4.0, 4.0]     # s until it next does
var recoil := Vector2.ZERO        # a blow shows in where it is drawn, not in where it is
var recoil_v := Vector2.ZERO
var bend := Vector2.ZERO
var size := BIG
var glare := 0.0                  # the star behind it so bright that it is only a shape
var glare_to := 0.0
var close := 0.0                  # the way in, 0..1
var lane: Array = []              # a strip about to be hit: [from, to, 0..1]
var marks: Array = []             # {p, r, t, of}: a round about to be hit
var beams: Array = []             # {e: which eye, dir, t, lit, id, met}
var scales: Array = []            # burning ones: {p, v, r, t, id}
var clouds: Array = []            # its dust: {p, r, t, of, id, a}
var shreds: Array = []            # torn wing: {p, v, a, spin, k, r}
var chips: Array = []
var flares: Array = []
var spawn := 0.6

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 90210
	size_up(d.tier)
	h.place(0.0)

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 40.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "bask")
	pools = []
	for i in range(EYES):
		pools.append(top / EYES)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return EYES

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return "WING EYE" if i < 4 else "EYE"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / EYES), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(EYES).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k >= 0 and k < EYES and (open_t > 0.0 or goals.down or goals.now().has(k))

func blocks(_at: Vector2) -> bool:
	return false

## In its shade, a little way off.
func back_at() -> Vector2:
	return Vector2(clampf(q.x, -500, 500), clampf(q.y + 430.0, 200.0, 560.0))

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

## The camera keeps the star in the picture.
func eye() -> Vector2:
	return Vector2(q.x * 0.5, -430.0) if stage in ["fight", "dying"] else Vector2.INF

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

# ---------------------------------------------------------------- where it is

func way() -> Basis:
	var f := Vector3(cos(a), sin(a), 0.0)
	return Limbs.aim(f, Vector3(0.05 * sin(t * 0.8), tilt + 0.05 * sin(t * 0.9 + 1.0), 1.0).normalized())

func _pose() -> Dictionary:
	var side := func(kind: String, s: int) -> Dictionary:
		var late := 0.7 if kind == "hind" else 0.0
		var k := 0.72 if kind == "hind" else 1.0
		return Body.wing({"lift": lift * k + float(droop[0 if s < 0 else 1]), "curl": -0.14 + 0.22 * maxf(0.0, lift) - 0.25 * maxf(0.0, -fan), "fan": fan * (0.32 if kind == "hind" else 1.0) + 0.02 * s * sin(t * 1.1), "amp": amp * (0.8 if kind == "hind" else 1.0), "beat": beat - late})
	return {"p": v3(q + recoil, z - 26.0 * amp * cos(beat)), "way": way(), "look": Limbs.aim(Vector3(cos(look), sin(look), -0.12), Vector3(0, tilt * 0.5, 1).normalized()), "scale": size, "t": t, "bend": bend, "alert": alert, "grab": clampf(-fan, 0.0, 1.0),
		"wings": {"fore": [side.call("fore", -1), side.call("fore", 1)], "hind": [side.call("hind", -1), side.call("hind", 1)]}}

func eye_at(i: int) -> Vector2:
	return v2(Body.eye(_pose(), i)[0])

func alive(i: int) -> bool:
	return float(pools[i]) > 0.0

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	open_t = maxf(0.0, open_t - dt)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 6.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	d.drag = Vector2.ZERO
	match stage:
		"tunnel":
			_chase(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_drift(dt)
	h.go(dt)
	_shade(dt)
	_scales(dt)
	_clouds(dt)
	_beams(dt)
	_loose(dt)
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)
	if stage != "dead":
		_heat(dt)
	if stage == "fight":
		_touch()
	_targets()

func _drift(dt: float):
	var was := a
	if stage in ["fight", "dying"]:
		if move != "dive" or ms != 1:
			qv = qv.lerp(((to - q) * 2.6).limit_length(pace), minf(1.0, dt * 3.0))
		q += qv * dt
	z = lerpf(z, 14.0 + 10.0 * sin(t * 0.9), minf(1.0, dt * 2.0))
	if stage == "fight":
		a = rotate_toward(a, (me() - q).angle(), turn * dt)
		look = rotate_toward(look, a + clampf(angle_difference(a, (me() - q).angle()), -0.75, 0.75), 4.0 * dt)
	else:
		look = lerp_angle(look, a, minf(1.0, dt * 3.0))
	beat += dt * (3.2 + 7.0 * amp + qv.length() * 0.004) * (1.0 + 0.35 * cos(beat))      # (down faster than up)
	# a spring for each, quicker or slower by the move, that carries them a little too far
	var w := quick * 1.9
	lift_v += ((lift_to - lift) * w * w - lift_v * 1.05 * w) * dt
	lift = clampf(lift + lift_v * dt, -0.75, 1.75)
	fan_v += ((fan_to - fan) * w * w - fan_v * 1.15 * w) * dt
	fan = clampf(fan + fan_v * dt, -1.5, 0.6)
	var bank := clampf(angle_difference(was, a) / maxf(dt, 0.001) * 0.16, -0.32, 0.32)
	for i in range(2):
		var goal := bank * (1.0 if i == 0 else -1.0) - (0.10 if not alive(i) else 0.0) - (0.08 if not alive(i + 2) else 0.0)
		droop_v[i] = float(droop_v[i]) + ((goal - float(droop[i])) * 60.0 - float(droop_v[i]) * 6.0) * dt
		droop[i] = clampf(float(droop[i]) + float(droop_v[i]) * dt, -0.7, 0.6)
	recoil_v += (-recoil * 90.0 - recoil_v * 11.0) * dt
	recoil = (recoil + recoil_v * dt).limit_length(34.0)
	for i in range(EYES):
		winks[i] = float(winks[i]) - dt
		if float(winks[i]) < -0.12:
			winks[i] = rng.randf_range(2.0, 6.0)
		lids[i] = move_toward(float(lids[i]), 0.0 if float(winks[i]) < 0.0 else 1.0, dt * 13.0)
	amp = lerpf(amp, amp_to, minf(1.0, dt * 5.0))
	tilt = lerpf(tilt, tilt_to, minf(1.0, dt * 3.0))
	wide = lerpf(wide, 1.0 if open_t > 0.0 else wide_to, minf(1.0, dt * 7.0))
	glare = move_toward(glare, glare_to, dt * 1.6)
	var bright_ := 0.4 * p + 0.8 * glare if stage in ["fight", "dying"] else 0.0
	h.glow = move_toward(h.glow, bright_, dt * 0.9)                 # each stage lost, the star burns brighter
	alert = lerpf(alert, 1.0 if move != "" and ms == 0 else 0.0, minf(1.0, dt * 4.0))
	var lag := (qv / 500.0).rotated(-a)
	bend = bend.lerp(Vector2(clampf(lag.y + angle_difference(was, a) / maxf(dt, 0.001) * 0.25, -1, 1), clampf(-lag.x * 0.4, -1, 1)), minf(1.0, dt * 3.0))

# --------------------------------------------------------- the light, and you

## What throws a shade now: rocks, torn wing, and the moth, as wide as it holds itself.
func _shade(_dt: float):
	h.casters = []
	for s in h.stones:
		h.shades(s.p, float(s.r) * 0.95)
	for s in shreds:
		h.shades(s.p, float(s.r))
	if stage == "tunnel" or stage == "dead":
		return
	var side := Vector2.from_angle(a).orthogonal()
	var k := size * Body.VOX * cos(clampf(lift, -1.2, 1.4)) * (1.0 - 0.30 * clampf(-fan, 0.0, 1.0))
	h.shades(q, 44.0 * size, 900.0)
	for s in [-1, 1]:
		var fore := alive(0 if s < 0 else 1)
		var hind := alive(2 if s < 0 else 3)
		# a wing's shade, and once its eye is out, the light that comes through the hole
		var from := q + recoil
		if fore and hind:
			h.shades(from + side * s * 96.0 * k, 102.0 * k, 1000.0)
		elif fore or hind:
			h.shades(from + side * s * 48.0 * k, 44.0 * k, 850.0)
			h.shades(from + side * s * 162.0 * k, 36.0 * k, 700.0)
		else:
			h.shades(from + side * s * 40.0 * k, 30.0 * k, 600.0)
			h.shades(from + side * s * 168.0 * k, 24.0 * k, 420.0)

func in_shade() -> float:
	return h.shade_at(me())

func _heat(dt: float):
	var m := me()
	var s := in_shade()
	var near: float = 1.0 + 1.6 * clampf((m.y - h.TOP - 170.0) / -170.0, 0.0, 1.0) if stage != "tunnel" else 1.35
	var up: float = BURN[p] * near * (1.0 + 1.2 * clampf(h.flare, 0.0, 1.0) + 0.5 * glare) * (1.0 - s)
	if stage == "dying" or d.over != "" or d.safe_t > 2.0:
		up = 0.0
	heat = clampf(heat + (up - COOL * s) * dt, 0.0, 1.0)
	if heat > 0.45 and rng.randf() < dt * 26.0 * (heat - 0.35):
		g.fx_spark(g.S.player + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)), FIRE.lerp(Color.WHITE, 0.3 * heat), 3.0 + 3.0 * heat)
	sear = maxf(0.0, sear - dt)
	if heat >= 1.0 and sear <= 0.0:
		sear = 0.5
		d.hurt(0.035, h.sun + h.at)
		if d.over != "" or stage == "dead":
			return
		g.flash(Color(1.0, 0.45, 0.12), 0.16)
		if once("burning"):
			d.say("BURNING", m)
			d.hint("You are burning: get into its shade")

# -------------------------------------------------------- what is in the air

func _scales(dt: float):
	var m := me()
	for i in range(scales.size() - 1, -1, -1):
		var s: Dictionary = scales[i]
		s.t = float(s.t) + dt
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.v = (s.v as Vector2) * (1.0 - 0.12 * dt)
		if stage == "fight" and (s.p as Vector2).distance_to(m) < 30.0:
			if d.blow(0.15, s.p, str(s.id), (s.v as Vector2).normalized() * 220.0) or d.gone():
				scales.remove_at(i)
				if stage != "fight" or scales.size() < i:
					return
				continue
		if float(s.t) > 3.6 or (s.p as Vector2).length() > 1500.0 or h.rock(s.p) > 0.0:
			scales.remove_at(i)

func _clouds(dt: float):
	var m := me()
	for i in range(clouds.size() - 1, -1, -1):
		var c: Dictionary = clouds[i]
		c.t = float(c.t) + dt
		c.p = (c.p as Vector2).lerp(c.at, minf(1.0, dt * 3.2))
		if float(c.t) < float(c.of):
			continue
		clouds.remove_at(i)
		g.blasts.add(c.p + h.at, float(c.r) * 0.92)
		g.blasts.shock(c.p + h.at, float(c.r) * 1.35, 0.55, FIRE)
		light(v3(c.p, 40), 380.0, 1.6, 0.5)
		g.audio.play("explode", h.at + (c.p as Vector2), -6.0, 1.1)
		if stage == "fight" and (c.p as Vector2).distance_to(m) < float(c.r) + 14.0:
			d.blow(0.19, c.p, str(c.id), (m - (c.p as Vector2)).normalized() * 340.0)
			if clouds.size() < i:
				return                          # (that put you down)

const AIM := 0.50                 # s an eye draws in its light, following you ...
const HOLD := 0.24                # ... then holds still ...
const LIT := 0.34                 # ... and burns

func _beams(dt: float):
	var m := me()
	for i in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[i]
		b.t = float(b.t) + dt
		if not alive(int(b.e)):
			beams.remove_at(i)
			continue
		var from := eye_at(int(b.e))
		if float(b.t) < AIM:
			b.dir = (m + (g.S.velocity as Vector2) * 0.24 - from).normalized()
		elif float(b.t) > AIM + HOLD:
			if not bool(b.lit):
				b.lit = true
				g.audio.play("ray_strike", h.at + from, -3.0, 1.1)
				d.quake(3.0)
				light(v3(from, 40), 420.0, 1.6, 0.4)
				h_scorch(from, b.dir)
			var o := m - from
			if not bool(b.met) and o.dot(b.dir) > 0.0 and absf(o.dot((b.dir as Vector2).orthogonal())) < 30.0 and stage == "fight":
				b.met = d.blow(0.17, from, str(b.id), (b.dir as Vector2) * 260.0) or d.gone()
				if stage != "fight" or beams.size() <= i:
					return
			if float(b.t) > AIM + HOLD + LIT:
				d.passed(str(b.id))
				beams.remove_at(i)

func h_scorch(from: Vector2, dir: Vector2):
	d.after.line(from + dir * 80.0, from + dir * 1100.0, 24.0, false)

func light(at: Vector3, r: float, k: float, of := 0.6, col := FIRE):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

func chip(at: Vector3, v: Vector3, s: float):
	if chips.size() < 40:
		chips.append({"p": at, "v": v, "s": s, "k": rng.randi() % 2, "t": 0.0, "a": rng.randf() * TAU})

func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 1.4 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.4:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)
	for s in shreds:                                     # they turn over slowly, and stay in reach
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.a = float(s.a) + float(s.spin) * dt
		s.v = (s.v as Vector2) * (1.0 - 0.25 * dt) + Vector2(sin(t * 0.23 + float(s.r)), 0.0) * 5.0 * dt
		var home := Vector2(clampf(s.p.x, -640.0, 640.0), clampf(s.p.y, 40.0, 210.0))
		s.v = (s.v as Vector2) + (home - (s.p as Vector2)) * 0.5 * dt
		for x in shreds + h.stones:                      # and off each other
			var o := (s.p as Vector2) - (x.p as Vector2)
			if o.length() > 0.1 and o.length() < 190.0:
				s.v = (s.v as Vector2) + o.normalized() * (190.0 - o.length()) * 1.2 * dt

# ------------------------------------------------------------- the way in

func stone(at: Vector2, v: Vector2, r: float):
	h.stones.append({"p": at, "v": v, "r": r, "k": 0 if r > 52.0 else 1, "turn": rng.randf() * TAU, "spin": rng.randf_range(-0.5, 0.5)})

## Towards the star, from the shade of one rock to the next.
func _chase(dt: float):
	close = minf(1.0, close + dt / 21.0)
	h.place(close)
	h.flare = 0.25 + 0.25 * sin(t * 1.3)
	spawn -= dt
	if spawn <= 0.0 and close < 0.86:
		spawn = 1.45
		var x := clampf(me().x + rng.randf_range(150.0, 420.0) * (1.0 if int(told.get("n", 0)) % 2 == 0 else -1.0), -700.0, 700.0)
		told["n"] = int(told.get("n", 0)) + 1
		stone(Vector2(x, -780.0), Vector2(rng.randf_range(-22.0, 22.0), rng.randf_range(225.0, 270.0)), rng.randf_range(58.0, 88.0))
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y < 1250.0)
	# something goes across the star (_pass): once small, once not
	if close > 0.46 and once("see"):
		d.growl()
		d.hint("Something went across the star")
	if close > 0.72 and once("see2"):
		d.roar(0.7)
		d.hint("It is bigger than it looked")
	if close >= 1.0:
		size_up(d.tier)
		begin()

## You are there, and what you took for a spot on the star opens its eyes.
func begin():
	stage = "fight"
	close = 1.0
	h.place(1.0)
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y > 40.0 and (s.p as Vector2).y < 500.0).slice(0, 2)
	for i in range(2 - h.stones.size()):                 # two rocks stay, a little shade of your own
		stone(Vector2(-520.0 if i == 0 else 540.0, 130.0 + 60.0 * i), Vector2.ZERO, 74.0 - 8.0 * i)
	for s in h.stones:
		s.v = Vector2.ZERO
	h.flare = 0.0
	size = BIG
	q = Vector2(clampf(me().x * 0.5, -200, 200), -350)
	to = q
	qv = Vector2.ZERO
	a = PI / 2
	look = a
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	wide = 0.0
	wide_to = 0.0
	lift = 0.5
	lift_to = 0.5
	fan = -1.05
	fan_to = -1.05
	glare = 1.0
	glare_to = 1.0
	heat = minf(heat, 0.3)
	d.drag = Vector2.ZERO
	if not g.smoke:
		g.zoom_target = 0.74

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _fight(dt: float):
	if move == "":
		breathe -= dt
		_float()
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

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
		var L: Array = SEQS[p]
		var i := 0 if last < 0 else rng.randi() % L.size()
		if i == last:
			i = (i + 1) % L.size()
		last = i
		seq = L[i]
		si = 0
	var m = seq[si]
	si += 1
	start(m, 1.1 - PHASE_WARN * p)

func start(what: String, warn := 1.0):
	move = what
	tell = warn
	ms = 0
	mt = 0.0
	told = {}
	d.landed = {}
	trace.append(what)
	if HINTS.has(what) and not hinted.has(what):
		hinted[what] = true
		d.hint(HINTS[what])

func to_ms(k: int):
	ms = k
	mt = 0.0

func done(rest := 0.45):
	move = ""
	lane = []
	marks = []
	breathe = rest
	open_t = 0.0
	goals.up()
	turn = 1.8
	quick = 4.0
	pace = 260.0
	lift_to = 0.15
	fan_to = 0.0
	amp_to = 0.10
	tilt_to = 0.35
	wide_to = 0.6
	h.flare = minf(h.flare, 0.6)
	glare_to = 0.0
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	scales = []
	clouds = []
	beams = []
	heat = 0.0
	h.flare = 0.0
	q = Vector2(clampf(q.x, -400, 400), clampf(q.y, -160, 0))
	done(2.0)
	qv = Vector2.ZERO

## Between you and the star, off to one side by turns: its shade is never quite where you are.
func _float():
	var m := me()
	to = Vector2(clampf(m.x * 0.8 + 150.0 * sin(t * 0.45), -560.0, 560.0), clampf(m.y - 450.0, -170.0, 60.0) + 24.0 * sin(t * 0.8))
	if h.flare > 0.0:
		h.flare = maxf(0.0, h.flare - 0.012)

## A black shape shut up in its own wings, high before the star; six eyes; then it opens, and comes down.
func _m_arrive(_dt: float):
	if ms == 0:
		to = q
		amp_to = 0.0
		if mt > 0.7:
			wide_to = 1.0
			if once("open"):
				d.roar(0.8)
		if mt > 1.7:
			d.title(NAME)
			d.roar(1.3)
			d.quake(8.0)
			quick = 6.0
			lift_to = 0.20
			fan_to = 0.24
			tilt_to = 0.6
			to_ms(1)
	else:
		if mt > 0.9:
			to = Vector2(clampf(me().x * 0.5, -300, 300), -130)
			glare_to = 0.0
		if mt > 2.3:
			d.hint("Its eyes are all it has. Its shade is all you have", "eyes")
			done(0.3)

## A stage lost: it shudders, and shows you all of itself.
func _m_reel(_dt: float):
	_float()
	pace = 180.0
	amp_to = 0.55 if mt < 1.1 else 0.1
	fan_to = 0.35 if mt > 1.1 else -0.4
	wide_to = 1.0
	if mt > 2.1:
		done(0.2)

## Its wings turned to the light, every eye wide. Yours.
func _m_bask(_dt: float):
	_float()
	pace = 90.0
	turn = 0.4
	if ms == 0:
		lift_to = 0.05
		fan_to = 0.28
		tilt_to = 0.62
		wide_to = 1.0
		if mt > 0.7:
			open_t = goals.open(4.2 if p == 0 else 3.8)
			d.growl()
			to_ms(1)
	elif ms == 1:
		if goals.down:
			lift_to = -0.12
			amp_to = 0.22
			qv += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 12.0
		if open_t <= 0.0:
			to_ms(2)
	elif mt > 0.35:
		done(0.4)

## Every eye it has left takes aim, one after another.
func _m_stare(_dt: float):
	_float()
	pace = 130.0
	fan_to = 0.30
	tilt_to = 0.55
	wide_to = 1.0
	turn = 2.2
	var all: Array = range(EYES).filter(func(i): return alive(i))
	var n := maxi(all.size(), 4 if p < 2 else 5)          # with two left, each looks more than once
	if ms == 0:
		if once("growl"):
			d.growl()
		if mt > tell * 0.8:
			told["n"] = 0
			to_ms(1)
	elif ms == 1:
		if all.is_empty():
			done(0.2)
		elif int(told.n) < n and mt > (0.44 if p < 2 else 0.52):
			var k := int(told.n)
			beams.append({"e": all[(k * (1 if all.size() < 4 else 3)) % all.size() if all.size() % 3 != 0 or all.size() < 4 else (k * 5) % all.size()], "dir": Vector2.DOWN, "t": 0.0, "lit": false, "id": "beam%d" % k, "met": false})
			told["n"] = k + 1
			to_ms(1)
		elif int(told.n) >= n and beams.is_empty():
			done(0.35)

## Wings up, then down: a sheet of burning scales with a gap in it.
func _m_gust(_dt: float):
	_float()
	pace = 140.0
	var n := 2 + p
	if ms == 0:
		var k := int(told.get("n", 0))
		var warn := tell * (1.0 if k == 0 else 0.66)
		quick = 6.0
		lift_to = 1.0
		tilt_to = 0.5
		if mt > warn:
			var m := me()
			var aim := (m + (g.S.velocity as Vector2) * 0.35 - q).angle()
			var many := 11 + 2 * p
			var gap := rng.randi_range(2, many - 4)
			for i in range(many):
				if i in [gap, gap + 1]:
					continue
				var x := aim + (i - (many - 1) * 0.5) * 0.125
				scales.append({"p": q + Vector2.from_angle(x) * 90.0, "v": Vector2.from_angle(x) * SCALE_V * (1.0 + 0.05 * sin(i * 2.1)), "t": 0.0, "id": "gust%d" % k, "a": x})
			d.landed.erase("gust%d" % k)
			quick = 13.0
			lift_to = -0.35
			g.S.velocity += (m - q).normalized() * 190.0 * clampf(1.3 - m.distance_to(q) / 900.0, 0.0, 1.0)
			g.audio.play("warp", h.at + q, 1.0, 0.6)
			d.quake(6.0)
			for i in range(12):
				var x := aim + rng.randf_range(-0.8, 0.8)
				chip(v3(q + Vector2.from_angle(x) * 120.0, 30), Vector3(cos(x), sin(x), rng.randf_range(-0.1, 0.3)) * rng.randf_range(250, 520), 0.8)
			told["n"] = k + 1
			to_ms(1)
	elif ms == 1 and mt > 0.42:
		to_ms(0 if int(told.n) < n else 2)
	elif ms == 2 and scales.is_empty() or ms == 2 and mt > 1.6:
		for k in range(n):
			d.passed("gust%d" % k)
		done(0.3)

## It folds up, hangs there, and falls on you.
func _m_dive(_dt: float):
	if ms == 0:
		var first: bool = not told.has("n")
		var warn := tell * (1.0 if first else 0.72)
		quick = 5.0
		fan_to = -1.05
		lift_to = 0.35
		tilt_to = 0.2
		wide_to = 0.3
		turn = 3.6
		pace = 210.0
		if once("back%d" % int(told.get("n", 0))):
			told["at"] = q - (me() - q).normalized() * 90.0
			d.growl()
		to = told.at
		amp_to = 0.03 + 0.06 * mt / warn
		d.rumble(0.6 * mt / warn)
		if mt > warn:
			_fall_on(me() + (g.S.velocity as Vector2) * 0.22)
	elif ms == 1:
		_falling()
	else:
		pace = 520.0
		fan_to = 0.1
		lift_to = 0.55
		amp_to = 0.5
		var side := signf(q.x - me().x + 0.01)
		to = Vector2(clampf(me().x + side * 330.0, -640, 640), -120)
		if mt > 0.9 or q.distance_to(to) < 90.0:
			if int(told.n) < (1 if p == 0 else 2):
				to_ms(0)
			elif mt > 0.7:
				done(0.25)

func _fall_on(at: Vector2):
	var o := (at - q).normalized()
	qv = o * DIVE
	a = o.angle()
	told["n"] = int(told.get("n", 0)) + 1
	told["from"] = q
	turn = 0.0
	amp_to = 0.0
	fan_to = -1.25
	lift_to = 0.1
	quick = 9.0
	wide_to = 1.0
	lane = [q, q + o * 1000.0, 1.0]
	d.landed = {}
	g.audio.play("warp", h.at + q, 4.0, 0.45)
	d.roar(0.7)
	to_ms(1)

func _falling():
	qv = qv.normalized() * DIVE
	var m := me()
	var dir := qv.normalized()
	var o := m - q
	if absf(o.dot(dir)) < 170.0 and absf(o.dot(dir.orthogonal())) < REACH + 8.0:
		d.blow(0.27, q, "dive%d" % int(told.n), (dir.orthogonal() * signf(o.dot(dir.orthogonal()) + 0.01) + dir * 0.6).normalized() * 560.0)
		if ms != 1 or move == "":
			return                      # that put you down
	if fposmod(t, 0.06) < 0.017:
		chip(v3(q - dir * 80.0 + dir.orthogonal() * rng.randf_range(-70, 70), 20), Vector3(rng.randf_range(-60, 60), rng.randf_range(-60, 60), 40), 1.0)
	if q.distance_to(told.from) > 980.0 or q.y > 720.0 or absf(q.x) > 1050.0:
		d.passed("dive%d" % int(told.n))
		lane = []
		qv *= 0.35
		quick = 5.0
		turn = 2.6
		to_ms(2)

## It shakes the dust out of its wings; where that gathers, it takes fire.
func _m_dust(_dt: float):
	_float()
	pace = 160.0
	if ms == 0:
		amp_to = 0.42
		beat += 0.35
		lift_to = 0.3
		if rng.randf() < 0.35:
			var x := rng.randf_range(-1.0, 1.0)
			chip(v3(q + Vector2.from_angle(a + PI / 2) * x * 260.0, 30), Vector3(rng.randf_range(-40, 40), rng.randf_range(20, 160), rng.randf_range(-10, 40)), 0.9)
		if mt > tell * 0.8:
			var m := me()
			var n := 6 + 2 * p
			var a0 := rng.randf() * TAU
			for i in range(n):
				var at := m + (g.S.velocity as Vector2) * 0.5 if i == 0 else m + Vector2.from_angle(a0 + i * 2.39996) * (150.0 + 62.0 * sqrt(i) * 1.6)
				at = at.clamp(Vector2(-900, -200), Vector2(900, 620))
				clouds.append({"p": q + Vector2.from_angle(a + PI / 2) * rng.randf_range(-220, 220), "at": at, "r": 104.0, "t": -0.16 * i, "of": 1.35, "id": "dust%d" % i, "a": rng.randf() * TAU})
			told["all"] = n
			g.audio.play("warp", h.at + q, -4.0, 1.3)
			to_ms(1)
	elif clouds.is_empty() or mt > 5.0:
		for i in range(int(told.get("all", 0))):
			d.passed("dust%d" % i)
		done(0.3)

## Close to you, its wings go up and come together, and the light bursts from between them.
func _m_clap(_dt: float):
	if ms == 0:
		pace = 330.0
		quick = 5.0
		var m := me()
		to = m + (q - m).limit_length(150.0)
		to = to.clamp(Vector2(-700, -200), Vector2(700, 380))
		if q.distance_to(to) < 170.0 or mt > 1.4:
			to_ms(1)
			d.growl()
	elif ms == 1:
		to = q
		pace = 80.0
		quick = 5.0
		lift_to = 1.45
		wide_to = 0.2
		if once("mark"):
			marks.append({"p": q, "r": CLAP_R, "t": 0.0, "of": tell * 0.95 + 0.1})
		if not marks.is_empty():
			marks[0].p = q
		if mt > tell * 0.95:
			quick = 20.0
			lift_to = -0.45
			wide_to = 1.0
			g.blasts.shock(h.at + q, CLAP_R * 1.25, 0.7, FIRE)
			light(v3(q, 60), 700.0, 2.2, 0.7)
			d.quake(15.0)
			g.audio.play("explode", h.at + q, 4.0, 0.5)
			for i in range(14):
				chip(v3(q, 30), Vector3(cos(i * 0.449), sin(i * 0.449), 0.1) * rng.randf_range(420, 700), 1.2)
			to_ms(2)
			if me().distance_to(q) < CLAP_R:
				d.blow(0.25, q, "clap", (me() - q).normalized() * 540.0)
				if move != "clap":
					return
			d.passed("clap")
	elif mt > 0.8:
		done(0.4)

## It knows when the star will flare. It shuts its wings over itself, and behind it is the only place to be. Then it basks.
func _m_flare(dt: float):
	var m := me()
	pace = 240.0
	if ms == 0:
		to = Vector2(clampf(m.x, -420.0, 420.0), -110.0)
		fan_to = -0.62
		lift_to = -0.22
		wide_to = 0.0
		tilt_to = 0.15
		h.flare = clampf(mt / (2.3 * tell), 0.0, 1.0)
		d.rumble(0.9 * h.flare)
		if mt > 0.6:
			to = q                               # it has settled; now it is up to you
			pace = 40.0
		if mt > 2.3 * tell:
			to_ms(1)
			d.roar(1.4)
			g.flash(Color(1.0, 0.72, 0.4), 0.45)
			d.quake(12.0)
			g.audio.play("ray_strike", h.at, 3.0, 0.4)
	elif ms == 1:
		to = q
		h.flare = 1.0 + 0.9 * sin(clampf(mt / 1.7, 0.0, 1.0) * PI)
		if mt > 0.12 and in_shade() < 0.45 and d.over == "":
			if d.blow(0.30, h.sun, "flare", (m - h.sun).normalized() * 380.0, "THE LIGHT"):
				heat = maxf(heat, 0.8)
			if move != "flare":
				return
		if mt > 1.7:
			d.passed("flare")
			h.flare = 0.5
			move = "bask"
			trace.append("bask")
			told = {}
			if not hinted.has("bask"):
				hinted["bask"] = true
				d.hint(HINTS.bask)
			to_ms(0)

## It goes up before the star, which burns the brighter, and is only a shape there: it glides from side to
## side of you, its long shade under it, then shuts its wings and drops out of the light.
func _m_glare(_dt: float):
	var m := me()
	glare_to = 1.0
	wide_to = 1.0
	turn = 3.0
	if ms == 0:
		pace = 520.0
		to = Vector2(clampf(m.x, -500, 500), -340)
		fan_to = 0.26
		tilt_to = 0.55
		if once("say"):
			d.roar(0.6)
			told["n"] = 0
			told["s"] = 1.0 if m.x < q.x else -1.0
		if mt > tell and q.distance_to(to) < 130.0 or mt > 1.8:
			to_ms(1)
	elif ms == 1:
		pace = 900.0
		lift_to = 0.10
		fan_to = 0.30
		amp_to = 0.03                                    # it doesn't beat: it slides
		var k := int(told.n)
		if once("at%d" % k):
			told["to"] = Vector2(clampf(m.x + float(told.s) * (330.0 if k % 2 == 0 else -330.0), -760, 760), -345.0 + 25.0 * (k % 2))
			g.audio.play("warp", h.at + q, -5.0, 0.7)
		to = told.to
		if mt > 0.85:
			told["n"] = k + 1
			to_ms(1 if k < p else 2)
	else:
		pace = 330.0
		to = Vector2(clampf(m.x, -760, 760), -330)
		quick = 5.0
		fan_to = -1.05
		lift_to = 0.35
		amp_to = 0.05
		turn = 4.0
		d.rumble(0.8 * mt / tell)
		if mt > tell:
			glare_to = 0.0
			_fall_on(m + (g.S.velocity as Vector2) * 0.20)
			move = "dive"
			told["n"] = 2

# ------------------------------------------------------- it against you, you against it

## Only its body is in your way: you can fly under its wings.
func _touch():
	if d.gone() or move == "dive" and ms == 1:
		return
	var m := me()
	var f := Vector2.from_angle(a)
	var c := Geometry2D.get_closest_point_to_segment(m, q - f * 130.0 * size, q + f * 80.0 * size)
	var k := m.distance_to(c)
	if k > 66.0:
		return
	var n := (m - c).normalized() if k > 0.5 else f
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, q + h.at)
	d.shove(n * minf(66.0 - k, 26.0), n)

## Which part of it a round at `at` meets: -2 none, the number of an eye that glows, or EYES for the rest of it.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	if at.distance_to(q) > 380.0 * size:
		return -2
	var o := _pose()
	var gold: Array = goals.now()
	var best := INF
	var on := -2
	for i in range(EYES):
		if not alive(i) or not (gold.has(i) or goals.down):
			continue                                     # (a round goes over the rest to the eye you aim at)
		var x := v2(Body.eye(o, i)[0]).distance_to(at)
		var r := 54.0 if i < 4 else 42.0
		if x < r and x < best:
			best = x
			on = i
	if on >= 0:
		return on
	var f := Vector2.from_angle(a)
	if Geometry2D.get_closest_point_to_segment(at, q - f * 130.0 * size, q + f * 70.0 * size).distance_to(at) < 36.0:
		# its head is in front of its eyes, and as good as them once they glow
		if p == 2 and (at - q).dot(f) > 30.0 and alive(4) and alive(5):
			return 4 if (at - q).dot(f.orthogonal()) < 0.0 else 5
		return EYES if at.distance_to(q) < 22.0 else -2
	return -2 if not goals.down else EYES if at.distance_to(q) < 210.0 else -2

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down:                                   # it lies there: anywhere will do
		for c in range(EYES):
			if alive(c):
				wound(c, amt)
				return
	if i < 0 or i >= EYES or not alive(i):
		flash = maxf(flash, 0.10)
		return
	wound(i, amt)

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or not alive(c):
		return
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if goals.now().has(c) or goals.down else HIDE
	if goals.down and p < 2 and left() <= 4 - 2 * p - 1:
		return                                       # one ahead is as much as it gives you
	amt = minf(amt, float(pools[c]))
	hot[c] = 0.6
	_jolt(c, 0.25 if float(winks[c]) > 0.4 else 0.0)
	pools[c] = float(pools[c]) - amt
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	hp = 0.0
	for k in pools:
		hp += float(k)
	if left() == 0:
		_die()

## A blow to one of its eyes: that lid shuts, that wing gives, all of it is pushed.
func _jolt(c: int, k: float):
	if k <= 0.0:
		return
	if k < 1.0:
		winks[c] = minf(float(winks[c]), 0.05)
	recoil_v += (q - eye_at(c)).normalized() * Vector2(0.4, 1.0) * 260.0 * k + Vector2(0, -60.0 * k)
	if c < 4:
		droop_v[c % 2] = float(droop_v[c % 2]) - 5.5 * k

## An eye goes out, and takes a piece of the wing with it.
func _burst(c: int):
	flash = 1.0
	_jolt(c, 1.0)
	for i in range(EYES):                                # the others screw themselves shut, one after another
		winks[i] = 0.05 * i
	var at := eye_at(c)
	for k in range(18):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), FIRE, 9.0)
	g.blasts.shock(at + h.at, 240.0, 0.7, FIRE)
	light(v3(at, 60), 540.0, 2.2, 0.9)
	for i in range(12):
		chip(v3(at, 30), Vector3(rng.randf_range(-300, 300), rng.randf_range(-300, 300), rng.randf_range(0, 160)), rng.randf_range(0.8, 1.5))
	if c < 4:
		shreds.append({"p": at, "v": (at - q).normalized() * 130.0 + Vector2(0, 60), "a": a, "spin": rng.randf_range(0.10, 0.2) * (1.0 if c % 2 == 0 else -1.0), "k": 0 if c < 2 else 1, "r": 74.0 if c < 2 else 68.0})
	if move != "dive":
		qv += (q - at).normalized() * 190.0
	d.quake(8.0)
	d.roar(0.8)
	g.audio.play("break", h.at + at, 3.0, 0.7)
	if left() > 0:
		d.say("EYE GONE  %d left" % left(), at)
	goals.broke(c)

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	var o := _pose()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and alive(c) and (now.has(c) or goals.down)
		s.disabled = not ok
		s.p = v2(Body.eye(o, c)[0]) + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

# ------------------------------------------------------------------- the end

const FALL := 5.4                 # s from its last eye to the star

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {"from": q}
	scales = []
	clouds = []
	beams = []
	marks = []
	lane = []
	glare_to = 0.8
	open_t = 0.0
	goals.up()
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

## Blind, it beats about; then it feels the light, turns, and goes to it with its wings wide.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	heat = maxf(0.0, heat - dt)
	pace = 0.0
	if ms == 0:
		amp_to = 0.42 if mt < 1.5 else 0.26
		lift_to = 0.16
		fan_to = 0.24
		tilt_to = 0.75
		quick = 5.0
		var u := clampf((mt - 1.5) / (FALL - 1.5), 0.0, 1.0)
		var goal := Vector2(told.from.x * 0.4, -430.0)
		to = (told.from as Vector2).lerp(goal, u * u) + Vector2(sin(t * 2.6) * 90.0, cos(t * 3.4) * 30.0) * (1.0 - u)
		pace = 640.0
		for i in range(2):
			droop_v[i] = float(droop_v[i]) + sin(t * (9.0 + 2.3 * i) + i) * 12.0 * dt * (1.0 - u)
		a = rotate_toward(a, -PI / 2 + 0.35 * sin(t * 3.0) * (1.0 - u), dt * (1.2 if mt > 1.0 else 0.2))
		size = BIG * (1.0 - 0.16 * u)                     # all of it, wings wide, to the end
		h.flare = 0.9 * u
		if rng.randf() < 0.25 + 0.6 * u:                # its wings have caught
			chip(v3(q + Vector2(rng.randf_range(-230, 230), rng.randf_range(-90, 90)) * size, 30), Vector3(rng.randf_range(-50, 50), rng.randf_range(20, 160), 50), 1.1)
		if fposmod(t, 0.22) < dt and u > 0.35:
			g.blasts.add(h.at + q + Vector2(rng.randf_range(-190, 190), rng.randf_range(-70, 70)) * size, 26.0 * size)
			d.rumble(1.0)
		if u >= 1.0:
			g.flash(Color(1.0, 0.86, 0.6), 0.8)
			h.flare = 1.9
			g.blasts.shock(h.at + q, 1000.0, 1.5, FIRE)
			d.quake(16.0)
			d.roar(1.8)
			to_ms(1)
	else:
		h.flare = maxf(0.0, h.flare - dt)
		if mt > 1.2:
			stage = "dead"
			d.won()

# --------------------------------------------------------------------- drawing

func gone() -> bool:
	return stage in ["dead", "tunnel"] or stage == "dying" and ms > 0

func draw(v, under: bool):
	# the brighter the star behind them, the darker what you see of things
	for x in [g.vworld.layer if g.vworld != null else null, d.under]:
		if x != null:
			var k: float = 1.0 - 0.62 * glare
			x.material.set_shader_parameter("sun_power", float(h.shine.sun_power) * k * (1.0 + 0.35 * minf(h.flare, 1.6)))
			x.material.set_shader_parameter("amb_col", (h.shine.amb_col as Color).darkened(0.55 * glare))
			x.material.set_shader_parameter("fill_col", (h.shine.fill_col as Color).darkened(0.68 * glare))
	if under:
		h.draw_motes(v)
		return
	var c := v3(h.at)
	for s in h.stones:
		h.lump(v, int(s.k), v3(s.p, 0.0) + c, float(s.r), float(s.turn))
	for s in shreds:
		var n := Vector3(0.28 * sin(t * 0.5 + float(s.r)), 0.35 + 0.2 * sin(t * 0.37 + float(s.a)), 1.0).normalized()
		v.put_limb(Body.N + "shred_%d" % int(s.k), v3(s.p, 6.0) + c, Limbs.aim(Vector3(cos(float(s.a)), sin(float(s.a)), 0), n), Vector3(0, 0, 5), 1.25, 0.0, (s.p as Vector2).y + h.at.y - 30.0)
	if stage == "tunnel" and (absf(close - 0.46) < 0.045 or absf(close - 0.72) < 0.07):
		_pass(v, c)
	if gone():
		return
	var o := _pose()
	o.p = (o.p as Vector3) + c
	var gold: Dictionary = goals.gild()
	var eyes: Array = []
	var gild := {}
	for i in range(EYES):
		var k := wide
		for b in beams:
			if int(b.e) == i:
				k = 1.15
				hot[i] = maxf(float(hot.get(i, 0.0)), 0.55 * clampf(float(b.t) / (AIM + HOLD), 0.0, 1.0))
		eyes.append(k * float(lids[i]) if alive(i) else -1.0)
		gild[i] = float(gold.get(int(CLUSTERS[i]), 0.0))
	o.merge({"eyes": eyes, "see": v3(me() + h.at, 0.0), "gild": gild, "flash": flash * 0.45, "hot": hot})
	Body.draw(v, o)

## What you see of it on the way in: its shape, going by before the star.
func _pass(v, c: Vector3):
	var u := (close - (0.46 if close < 0.6 else 0.72)) / (0.035 if close < 0.6 else 0.055)
	var s: float = 0.22 if close < 0.6 else 0.55
	var w := Body.wing({"lift": 0.35, "amp": 0.4, "beat": t * 5.0})
	Body.draw(v, {"p": Vector3(u * 420.0 * signf(0.6 - close), h.sun.y + h.sun_r * 0.55, 0.0) + c, "way": Limbs.aim(Vector3(signf(0.6 - close), 0.4, 0), Vector3(0, 0.3, 1).normalized()), "look": Limbs.aim(Vector3(signf(0.6 - close), 0.8, 0)), "scale": s, "t": t,
		"wings": {"fore": [w, w], "hind": [w, w]}, "eyes": [0.0, 0.0, 0.0, 0.0, 0.8, 0.8]})

func draw_rest(v):
	var c := v3(h.at)
	for s in scales:
		var x := float(s.a) + float(s.t) * 5.0
		v.put_limb(Body.N + "scale_%d" % (0 if fposmod(float(s.t) * 6.0, 1.0) < 0.5 else 1), v3(s.p, 6.0) + c, Limbs.aim(Vector3(cos(float(s.a)), sin(float(s.a)), 0), Vector3(sin(x) * 0.7, cos(x) * 0.7, 1)), Vector3(0, 0, 1.6), 3.0)
	for k in clouds:
		var u := clampf(float(k.t) / float(k.of), 0.0, 1.0)
		for i in range(9):                             # flakes that draw together, and glow
			var x := i * 2.39996 + float(k.a) + t * (0.8 + 1.6 * u)
			var r := float(k.r) * (1.05 - 0.45 * u) * sqrt((i + 0.6) / 9.0)
			v.put_limb(Body.N + "scale_%d" % (0 if u < 0.6 else 1), v3((k.p as Vector2) + Vector2.from_angle(x) * r, 10.0 + 10.0 * sin(x * 2.0)) + c, Limbs.aim(Vector3(cos(x * 2.0), sin(x * 2.0), sin(x))), Vector3(0, 0, 1.6), 0.9 + 1.5 * u)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		v.put_limb(Body.N + "scale_%d" % int(k.k), (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 1.6), 1.7 * float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5))
	var fire: Color = v.energy(FIRE)
	for b in beams:
		var from := eye_at(int(b.e))
		if bool(b.lit):
			var u := (float(b.t) - AIM - HOLD) / LIT
			Energy.beam(v, from + h.at, from + (b.dir as Vector2) * 1500.0 + h.at, fire, t, 20.0 * sin(clampf(u, 0.05, 0.95) * PI) + 5.0, 10.0, "jet")
		else:
			Energy.orb(v, from + h.at, 5.0 + 15.0 * float(b.t) / (AIM + HOLD), fire, t, 16.0, from.y + h.at.y + 90.0)

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	if v == null:
		return
	for i in range(mini(3, clouds.size())):
		v.add_light((clouds[i].p as Vector2) + h.at, 20.0, 150.0, FIRE, 0.9 * clampf(float(clouds[i].t) / float(clouds[i].of), 0.0, 1.0))
	if gone():
		return
	var o := _pose()
	for i in range(EYES):
		if alive(i):
			var at := v2(Body.eye(o, i)[0])
			var k := 0.2 + 0.7 * wide
			h.lamp(v3(at, 40), 210.0, FIRE, 0.7 * k)
			if i in [0, 1, 4]:
				v.add_light(at + h.at, 46.0, 130.0, FIRE, 0.7 * k)
	for b in beams:
		if bool(b.lit):
			var from := eye_at(int(b.e))
			v.add_light(from + (b.dir as Vector2) * clampf((me() - from).dot(b.dir), 60.0, 900.0) + h.at, 20.0, 230.0, FIRE, 1.1)

## How hot you are, round your ship.
func draw_flat(ci: CanvasItem):
	if heat < 0.04 or stage in ["dead", "dying"]:
		return
	var c: Vector2 = g.S.player
	var n := 24
	var col := Color(1.0, 0.72, 0.30).lerp(Color(1.0, 0.22, 0.10), heat)
	if heat > 0.8:
		col = col.lerp(Color.WHITE, 0.35 + 0.35 * sin(t * 16.0))
	for i in range(n):
		var x := -PI / 2 + (i + 0.5) / n * TAU
		var on := float(i) / n < heat
		ci.draw_line(c + Vector2.from_angle(x) * 45.0, c + Vector2.from_angle(x) * (51.0 if on else 48.0), Color(col, 0.9 if on else 0.16), 3.0)

# ---------------------------------------------------------- the test player

## The nearest place to m that is in the shade and clear of the beast.
func shelter(m: Vector2) -> Vector2:
	var best := INF
	var at := m
	for c in h.casters:
		var out: Vector2 = ((c[0] as Vector2) - h.sun).normalized()
		for far in [90.0, 170.0, 260.0, 360.0]:
			if far > float(c[2]) * 0.5:
				continue
			var x: Vector2 = (c[0] as Vector2) + out * far
			var k := x.distance_to(m) + maxf(0.0, 210.0 - x.distance_to(q)) * 3.0
			if x.y < 630.0 and h.rock(x) < -24.0 and k < best:
				best = k
				at = x
	return at

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead"]:
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	if stage == "tunnel":
		var at := shelter(m)
		at.y = clampf(at.y, -260.0, 520.0)
		var go := ((at - m) / 60.0).limit_length(1.0) if heat > 0.15 or at.distance_to(m) < 260.0 else ((Vector2(m.x * 0.9, 300) - m) / 90.0).limit_length(1.0)
		for s in h.stones:
			var o := m - (s.p as Vector2)
			if o.length() < float(s.r) + 70.0:
				go += o.normalized() * 1.5
		return [go.limit_length(1.0), false, false, Vector2.INF]
	var go := Vector2.ZERO
	var dash := false
	var want := q + Vector2.from_angle((m - q).angle()).slerp(Vector2.DOWN, 0.5) * 350.0
	if heat > 0.5:
		want = shelter(m)
	if heed:
		var off := m - q
		match move:
			"flare":
				want = shelter(m)
			"clap":
				if ms >= 1 and off.length() < CLAP_R + 70.0:
					want = q + off.normalized() * (CLAP_R + 150.0)
					dash = ms == 1 and mt > tell * 0.86 and off.length() < CLAP_R + 10.0
			"dive":
				var dir := qv.normalized() if ms == 1 else off.normalized()
				var side := dir.orthogonal()
				want = m + side * signf(off.dot(side) + 0.01) * 220.0
				dash = ms == 1 and off.dot(dir) > 0.0 and off.length() < 330.0 and absf(off.dot(side)) < REACH + 60.0
			"glare":
				want = m + off.orthogonal().normalized() * 140.0 if ms == 1 else want
			"stare":
				want = q + off.normalized().rotated(0.45 if fposmod(t, 9.0) < 4.5 else -0.45) * 380.0
		for b in beams:
			var from := eye_at(int(b.e))
			var o := m - from
			var side := (b.dir as Vector2).orthogonal()
			if float(b.t) > AIM and absf(o.dot(side)) < 66.0 and o.dot(b.dir) > 0.0:
				go += side * signf(o.dot(side) + 0.01) * 3.0
				dash = dash or bool(b.lit) and absf(o.dot(side)) < 34.0
		for c in clouds:
			var o := m - (c.at as Vector2)
			if float(c.t) > 0.1 and o.length() < float(c.r) + 60.0:
				go += o.normalized() * 2.2
				dash = dash or float(c.t) > float(c.of) - 0.08 and o.length() < float(c.r) + 10.0
		for s in scales:
			var o := m - (s.p as Vector2)
			var v: Vector2 = s.v
			var when := clampf(o.dot(v) / maxf(1.0, v.length_squared()), 0.0, 0.8)
			var miss := o - v * when
			if when > 0.0 and miss.length() < 62.0:
				go += (miss.normalized() if miss.length() > 3.0 else v.orthogonal().normalized()) * 1.6
				dash = dash or when < 0.10 and miss.length() < 30.0
	want = want.clamp(Vector2(-900, -190), Vector2(900, 620))
	go += ((want - m) / 70.0).limit_length(1.6)
	for s in h.stones:
		var o := m - (s.p as Vector2)
		if o.length() < float(s.r) + 60.0:
			go += o.normalized() * 1.5
	var best := Vector2.INF
	var bd := INF
	for s in targets:
		if s.disabled:
			continue
		var at: Vector2 = (s.p as Vector2) - h.at
		if at.distance_to(m) < bd:
			bd = at.distance_to(m)
			best = at
	return [go.limit_length(1.0), best != Vector2.INF and bd < 640.0, dash, best]
