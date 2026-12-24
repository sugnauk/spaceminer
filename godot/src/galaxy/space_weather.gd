extends RefCounted
## What goes on in the sky of the system you are in, by itself: the star
## throws flares, a moon passes in front of it, lightning lights the fog from
## inside. Looks only, nothing is saved. background.gd owns one, reached as
## `g.bg.weather`, steps it with the frame and draws what it says:
##   eclipse  0..1 how much of the star is covered; off(): where the moon is
##   flare    0..1 how high a flare stands; flare_at: where on the star
##   aurora   0..1 what a flare does to the lights over a planet's poles: they
##            answer about twenty seconds after you see it go up
##   bolts    [{p, r, k}] lightning now: place (heights of the view), reach, light
##   dim()    how much darker it is out here (an eclipse), 0..1
## `start(what)` sets one off at once (tests, tools, stories).

const ECLIPSE_T := 70.0                 # seconds from the first touch to the last
const ECLIPSE_EVERY := Vector2(420.0, 900.0)
const FLARE_T := 26.0
const LAG := 18.0                       # what a flare throws out takes this long to get here
const GLOW_T := 110.0                   # and the lights last this long

var g
var row: Dictionary = {}
var rng := RandomNumberGenerator.new()
var t := 0.0
var next_eclipse := 0.0
var next_flare := 0.0
var ecl := -1.0                         # seconds into an eclipse, or -1
var cover := 0.0                        # of the star, now (background.gd knows how big both look)
var flr := -1.0
var lit := -1.0                         # seconds since the last flare went up, for the poles
var size := 1.0                         # of the flare
var flare_at := 0.0
var bolts: Array = []
var next_bolt := 0.0

func _init(game):
	g = game

func enter(sky: Dictionary, seed_: int):
	row = sky
	rng.seed = seed_ * 77 + int(Time.get_unix_time_from_system()) % 100000
	next_eclipse = rng.randf_range(ECLIPSE_EVERY.x * 0.4, ECLIPSE_EVERY.y)
	next_flare = float(row.flares) * 60.0 * rng.randf_range(0.15, 0.7)
	next_bolt = 1.0
	ecl = -1.0
	flr = -1.0
	lit = -1.0
	cover = 0.0
	bolts.clear()

func start(what: String):
	if what == "eclipse":
		ecl = 0.0
	elif what == "flare":
		flr = 0.0
		lit = 0.0
		size = rng.randf_range(0.6, 1.0)
		flare_at = rng.randf_range(-0.6, 1.9)            # the side we look at, away from the corner

func step(dt: float):
	if row.is_empty() or dt <= 0.0:
		return
	t += dt
	if ecl >= 0.0:
		ecl += dt
		if ecl > ECLIPSE_T:
			ecl = -1.0
			next_eclipse = rng.randf_range(ECLIPSE_EVERY.x, ECLIPSE_EVERY.y)
	elif str(row.kind) != "pulsar":
		next_eclipse -= dt
		if next_eclipse <= 0.0:
			start("eclipse")
	if flr >= 0.0:
		flr += dt
		if flr > FLARE_T:
			flr = -1.0
			next_flare = float(row.flares) * 60.0 * rng.randf_range(0.7, 1.3)
	elif float(row.flares) > 0.0:
		next_flare -= dt
		if next_flare <= 0.0:
			start("flare")
	if lit >= 0.0:
		lit += dt
		if lit > LAG + GLOW_T:
			lit = -1.0
	for b in bolts:
		b.t += dt
	bolts = bolts.filter(func(b): return b.t < b.secs)
	if float(row.storm) > 0.0:
		next_bolt -= dt
		if next_bolt <= 0.0 and bolts.size() < 3:
			next_bolt = 60.0 / float(row.storm) * rng.randf_range(0.3, 1.7)
			bolts.append({"p": Vector2(rng.randf_range(0.05, 1.75), rng.randf_range(0.05, 0.95)), "r": rng.randf_range(0.14, 0.42),
				"t": 0.0, "secs": rng.randf_range(0.7, 1.6), "seed": rng.randf() * 40.0, "k": rng.randf_range(0.5, 1.0)})

## Where the moon is on its way over the star: pixels off its middle (it
## lingers there), or INF with no eclipse on.
func off() -> float:
	if ecl < 0.0:
		return INF
	var x := ecl / ECLIPSE_T * 2.0 - 1.0
	return 190.0 * signf(x) * pow(absf(x), 1.6)

func eclipse() -> float:
	return cover

func flare() -> float:
	if flr < 0.0:
		return 0.0
	var u := flr / FLARE_T
	return size * smoothstep(0.0, 0.14, u) * pow(1.0 - u, 1.4)

func aurora() -> float:
	if lit < LAG:
		return 0.0
	var u := (lit - LAG) / GLOW_T
	return size * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.35, 1.0, u))

func dim() -> float:
	return smoothstep(0.55, 1.0, cover)

## How bright a flash is now: a stutter and a slow going out. With flashing
## effects off it only swells once.
func bolt(b: Dictionary) -> float:
	var u: float = b.t / b.secs
	if not bool(g.settings.get("flash", true)):
		return 0.45 * b.k * sin(u * PI)
	var st := 0.55 + 0.45 * signf(sin(b.t * 34.0 + b.seed) + 0.25)
	return b.k * smoothstep(0.0, 0.04, u) * pow(1.0 - u, 1.8) * st
