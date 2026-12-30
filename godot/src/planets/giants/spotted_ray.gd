extends "res://src/planets/giants/storm_ray.gd"
## The Spotted eagle ray, the Storm ray of the crystal gardens: the same fight,
## by the quickest of them. What it does of its own:
##
##   stars   hangs over you and lets its light go: a star falls from every spot
##           still lit, spread out as they lie on its wings, and then a second
##           lot into the gaps. A wing you have put out drops none, so that side
##           is the one to stand on
##   dark    puts out every light it has and goes up out of sight. Only its
##           shadow circles you, then it blinks once and comes in low (skim)
##
## What to break: the spots of one wing, then of the other, then the rings on
## its back.

const SPOTTED_PARTS := [["left", "Left wing"], ["right", "Right wing"], ["back", "Rings"], ["tail", "Whip"]]
const SPOTTED_AIMS := [["left"], ["right"], ["back"]]
const SPOTTED_ORDERS := [
	[
		{"k": "shower", "moves": ["stars", "clap"], "end": "feed"},
		{"k": "hush", "moves": ["lash", "dark"], "end": "spent"},
		{"k": "sweep", "moves": ["pass", "stars"], "end": "feed"},
		{"k": "feint", "moves": ["clap_late", "dark"], "end": "spent"},
		{"k": "rain", "moves": ["bolts", "stars"], "end": "spent"},
	],
	[
		{"k": "twice", "moves": ["dark", "dark", "clap"], "end": "spent"},
		{"k": "sky", "moves": ["stars", "clap_late", "stars"], "end": "feed"},
		{"k": "balls", "moves": ["orbs", "dark"], "end": "spent"},
		{"k": "pen", "moves": ["cage", "stars"], "end": "feed"},
		{"k": "cross", "moves": ["cross", "dark"], "end": "feed"},
	],
	[
		{"k": "star", "moves": ["spin", "nova"], "end": "drained"},
		{"k": "night", "moves": ["dark", "dark", "stars"], "end": "drained"},
		{"k": "fall", "moves": ["stars", "stars"], "end": "spent"},
		{"k": "thunder", "moves": ["clap", "clap_late", "dark"], "end": "spent"},
	]]
const STAR_R := 25.0
const STAR_FALL := 1.05                              # s from its wing to the ground
const STAR_ALONG := [0.22, 0.50, 0.78]               # which spots of a row let go, and
const STAR_GAPS := [0.36, 0.64, 0.95]                # of the second lot
const SPREAD := 1.45                                 # how much further apart they land than they hung
const UNSEEN := 1.15                                 # s it circles in the dark
const BLINK := 0.22

var stars: Array = []                                # {a, b, t, id}
var light := 1.0                                     # how much of its light is on
var late := 0.0                                      # s longer it stays there this time
var dim := false                                     # it is in the dark, or coming out of it

func _init(hunt):
	form = "spotted"
	orders = SPOTTED_ORDERS
	parts = SPOTTED_PARTS
	super(hunt)
	brain.aims = SPOTTED_AIMS
	part = {"tail": part.tail}
	if (h.terms.get("broken", []) as Array).has("back"):
		brain.own.back = 0.0

func text() -> String:
	match st:
		"stars":
			return "Its light is falling: stand in the gaps, or under the wing that's out"
		"dark":
			return "It's gone dark. Watch its shadow"
		"skim":
			return "It blinked, and it's coming in low. Get off its line" if dim else super()
	if h.phase in ["fight", "last"] and not st in OPENS and not brain.left().is_empty() and st in ["none", "fight", "tofeed", "rise", "settle"]:
		return ["Put out the wing that glows red", "Now put out its other wing", "Break the red rings on its back"][phase_n()]
	return super()

func _broke(key: String) -> String:
	return {"tail": "Its whip is off: its tail is short and slow now", "back": "The rings on its back are out"}[key]

func step(dt: float, off: bool):
	if dim and not st in ["dark", "skim"]:
		dim = false
		shown = true
	var on := not dim or st == "skim" and (mt < BLINK or alt() < 130.0)
	light = move_toward(light, 1.0 if on else 0.0, dt * (7.0 if on else 3.4))
	super(dt, off)
	storm = 0.0                                          # there is no weather where it lives

func _dress():
	o.veins = (o.veins as Array).map(func(s): return s.map(func(x): return float(x) * light))
	o.glow = float(o.glow) * light

func again():
	stars = []
	dim = false
	shown = true
	super()

func _die():
	stars = []
	dim = false
	shown = true
	super()

# --------------------------------------------------------------- its light

func _st_stars(dt: float):
	var w := warn() * 0.9
	if _lanes().is_empty():                              # not a spot left to let go
		brain.fresh()
		_to("dark")
		return
	if not brain.told.has("near"):
		pose("hover", {"alt": 290.0})
		if _reach(dt, _over(), 70.0, 520.0) or mt > 1.8:
			brain.once("near")
			mt = 0.0
			h.sound("ray_charge", 1.0)
		return
	var u := mt / w
	_hang(dt, _over(), yaw + 0.35 * turn_s, 130.0 if mt < w * 0.75 else 0.0, 0.5)
	if mt < w:                                           # it swells, and shakes them loose
		pose("rear", {"alt": 285.0, "pitch": 0.06, "charge": u, "lift": 0.10 + 0.24 * u, "curl": 0.3, "amp": 0.10, "roll": 0.10 * sin(mt * 23.0) * u, "open": 0.2})
		tight = u
		if mt > w - 0.22 and brain.once("tell"):
			h.sound("ray_tell", 1.0)
		return
	pose("hover", {"alt": 270.0, "charge": 0.0, "lift": -0.10, "curl": -0.1, "amp": 0.2})
	if brain.once("one"):
		_kick("lift", -5.0)
		_let_go(STAR_ALONG)
	if mt > w + 0.62 and brain.once("two"):
		_kick("lift", -5.0)
		_let_go(STAR_GAPS)
	if mt > w + 0.62 + STAR_FALL + 0.15:
		_then()

func _over() -> Vector2:
	return h.inside((sc.player.p as Vector2) + away * 0.2, 40.0)

## A star from each lit row of spots, at those places along it. They spread as
## they fall, just as they lay.
func _let_go(along: Array):
	h.sound("ray_orb", 0.0)
	h.sound("ray_strike", -7.0)
	for l in _lanes():
		for k in along:
			var a := Body.vein(o, int(l[1]), int(l[2]), k)
			var b: Vector2 = p + (Vector2(a.x, a.y) - p) * SPREAD
			if not (h.field as Rect2).grow(30.0).has_point(b):
				continue
			stars.append({"a": a, "b": b, "t": -rng.randf_range(0.0, 0.16), "id": "star%d" % rng.randi()})

func _star_at(x: Dictionary) -> Vector3:
	var u := clampf(float(x.t) / STAR_FALL, 0.0, 1.0)
	var a: Vector3 = x.a
	return Vector3(lerpf(a.x, x.b.x, u), lerpf(a.y, x.b.y, u), lerpf(a.z, h.ground(x.b) + 5.0, u * u * 0.7 + u * 0.3))

func _effects(dt: float):
	super(dt)
	for x in stars:
		x.t = float(x.t) + dt
		if float(x.t) >= STAR_FALL:
			var c: Vector2 = x.b
			brain.land(x.id, func(y): return y.distance_to(c) < STAR_R, bite() * 0.42, c, 20.0)
			x.done = true
			var g: float = h.ground(c)
			for i in range(2):
				var e := Vector2.from_angle(rng.randf() * TAU) * STAR_R
				_zap(Vector3(c.x, c.y, g + 14.0), Vector3(c.x + e.x, c.y + e.y, g), 0.14, 0.4)
			if rng.randf() < 0.4:
				_scar(c)
			h.strike(c, STAR_R * 0.7)
			h.quake(0.12, c, 260.0)
	if stars.any(func(x): return x.has("done")) and brain.once("fell%d" % int(mt * 8.0)):
		h.sound("ray_strike", -9.0)
	stars = stars.filter(func(x): return not x.has("done"))

# ---------------------------------------------------------------- the dark

## Out goes its light and up it goes. Its shadow is all there is of it, until
## it blinks and comes down: the rest is the same swoop as ever.
func _st_dark(dt: float):
	if brain.once("out"):
		dim = true
		h.sound("ray_tired", -4.0)
		turn_s = 1.0 if rng.randf() < 0.5 else -1.0
		late = 0.55 if changed and rng.randf() < 0.5 else 0.0
	if mt < 0.55:
		pose("back", {"alt": 400.0})
		_steer(dt, p + fwd() * 200.0, 420.0)
		return
	shown = false
	pose("glide", {"alt": 430.0, "amp": 0.2})
	brisk = 1.6
	var c: Vector2 = sc.player.p
	var a := (p - c).angle() + 0.9 * turn_s
	_steer(dt, h.inside(c + Vector2.from_angle(a) * Vector2(430.0, 330.0), 20.0), 640.0, 4.4)
	if mt > 0.55 + UNSEEN + late and p.distance_to(c) > 230.0 or mt > 3.4:
		shown = true
		var d := (_lead(0.4) - p).normalized()
		line = {"a": p, "d": d, "l": p.distance_to(c) + 430.0, "s": 0.0, "v": 0.0, "to": 0.7}
		brain.fresh()
		h.sound("ray_tell", 3.0)
		h.sound("ray_scream", -6.0)
		_to("skim")

# ----------------------------------------------------------------- the rest

func marks() -> Array:
	var out: Array = super()
	for x in stars:
		if float(x.t) > 0.0:
			out.append({"p": x.b, "r": STAR_R, "k": clampf(float(x.t) / STAR_FALL, 0.0, 1.0), "id": x.id})
	return out

func draw(v):
	super(v)
	var i := 0
	for x in stars:
		var at := _star_at(x)
		var g: float = h.ground(x.b)
		var u := clampf(float(x.t) / STAR_FALL, 0.0, 1.0)
		v.put_limb("vx_gb_ray_sp_star", at, Basis.IDENTITY, Vector3(0, 0, 8), 0.9 + 0.12 * sin(sc.t * 21.0 + i), 0.0, at.y + 30.0, g - 3.0)
		if u > 0.35:
			v.add_light(Vector2(at.x, at.y), at.z, 60.0, BLUE, 0.9 * u)
		i += 1
