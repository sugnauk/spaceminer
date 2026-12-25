extends RefCounted
## How your ship sounds: its engine and its moving parts (g.audio.ship).
##
## Six kinds of drive (DRIVES) cover every hull, by who built it. Each is three
## loops mixed by the throttle (idle, thrust, boost) over two that all ships
## share: `mass`, the weight under a big hull, and `rush`, gas going past, which
## follows how fast you go rather than the throttle, so coasting has a sound.
## Size is not another file: a bigger hull plays the same loops lower and answers
## later (SIZES).
##
## Whoever flies the ship calls fly() every frame (audio.gd tick in space,
## stations/bay_fly.gd and planets/pad_fly.gd on their way in and out). Nobody
## calling means nobody is flying, and it dies away. The files are made by
## tools/sound_ships.py and sound_real.py.

const DRIVES := {"wartech": "turbine", "helix": "ion", "optimus": "torch", "atlas": "freight", "tidewright": "freight",
	"corvane": "grav", "halcyon": "grav", "umbra": "ghost"}
## Three ways of building a machine: heavy hydraulics, electric motors, quiet pumps.
const KITS := {"optimus": "heavy", "atlas": "heavy", "tidewright": "heavy", "umbra": "soft", "corvane": "soft", "halcyon": "soft"}
## class -> [pitch, seconds to spool up, seconds to gather speed, weight under it]
const SIZES := {"S": [1.12, 0.14, 1.0, 0.0], "M": [0.96, 0.28, 1.6, 0.35], "L": [0.8, 0.6, 2.6, 0.8], "XL": [0.66, 1.1, 4.0, 1.25], "X": [0.6, 1.4, 5.0, 1.5]}
const LAYERS := ["idle", "thrust", "boost", "mass", "rush"]
const DB := -9.0               # all of it, against the guns
const HOLD := 0.35             # seconds without a fly() before it dies away
const SILENT := 0.002
const RAMP_LOCK := 1.65        # seconds into the ramp sound when it locks
const GEAR_LOCK := 1.52        # and into the landing gear's

var au                         # audio.gd
var g
var drive := ""                # whose loops are on the players
var size: Array = SIZES.M
var players := {}              # layer -> AudioStreamPlayer
var gains := {}                # layer -> 0..1.5, as heard now
var pitch := 1.0
var flying := 0.0              # seconds left before nobody is flying it
var lit := 0.0                 # 0 off .. 1 running
var light_t := 0.0             # still starting up: the start sound covers the idle
var want := 0.0                # throttle asked for, 0..1
var boosting := false
var k := 0.0                   # throttle the engine has reached
var b := 0.0                   # boost it has reached
var v := 0.0                   # speed as heard, 0..1
var speed := 0.0
var puff_t := 0.0
var push_t := 0.0              # before the next push may sound
var turn_was := 0.0
var part_t := {}               # part -> time (s) it may sound again

func _init(audio):
	au = audio
	g = audio.g
	for l in LAYERS:
		gains[l] = 0.0

func brand() -> String:
	return au.engine_brand_of(g.db.hull(int(g.S.hull_id)))

static func drive_of(br: String) -> String:
	return str(DRIVES.get(br, "turbine"))

static func kit_of(br: String) -> String:
	return str(KITS.get(br, "sharp"))

static func size_of(h: Dictionary) -> Array:
	return SIZES.get(str(h.get("cls", "M")).to_upper(), SIZES.M)

# ------------------------------------------------------------------ engine

## This frame the ship is under power: th 0..1 the throttle, fast 0..1 how much
## of its top speed it makes.
func fly(th: float, boost := false, fast := 0.0):
	want = clampf(th, 0.0, 1.0)
	speed = clampf(fast, 0.0, 1.0)
	if boost and not boosting and lit > 0.3:
		one("kick", -1.0)
	elif want - k > 0.45 and k < 0.35 and lit > 0.5 and push_t <= 0.0:
		push_t = 0.9
		one("push", linear_to_db(want))            # the throttle goes forward and it bites
	boosting = boost
	flying = HOLD

## From cold, on the pad: the breaker, the pumps, and it lights.
func start():
	if light_t > 0.0 or lit > 0.1:
		return                         # already on its way, or running
	_use(drive_of(brand()))
	one("start", -2.5)
	light_t = 2.9
	lit = 0.0
	flying = HOLD

## Down and parked: it runs down and is quiet.
func stop():
	if lit > 0.2:
		one("stop", 0.0)
	lit = 0.0
	light_t = 0.0
	flying = 0.0

func one(what: String, db := 0.0):
	if au.streams.has("eng_%s_%s" % [drive, what]):
		au.play("eng_%s_%s" % [drive, what], Vector2.ZERO, db, sqrt(float(size[0])))

func _use(d: String):
	size = size_of(g.db.hull(int(g.S.hull_id)))
	if d == drive:
		return
	drive = d
	for l in LAYERS:
		if l in ["mass", "rush"] and players.has(l):
			continue
		var path := "res://assets/sfx/real/eng_%s.ogg" % (l if l in ["mass", "rush"] else d + "_" + l)
		if not ResourceLoader.exists(path):
			continue
		if not players.has(l):
			var p := AudioStreamPlayer.new()
			p.bus = "SFX"
			p.volume_db = -80.0
			au.add_child(p)
			players[l] = p
		players[l].stop()
		var s = load(path)
		s.loop = true
		players[l].stream = s

## Where every layer is going: layer -> [gain, pitch].
func mix() -> Dictionary:
	var z := size
	var p := float(z[0]) * (0.88 + 0.17 * k + 0.1 * b)
	var on := maxf(lit, minf(1.0, k * 1.5) if flying > 0.0 and light_t <= 0.0 else 0.0)
	return {"idle": [on * (1.0 - 0.6 * k), p], "thrust": [on * sin(k * PI / 2.0) * (1.0 - 0.35 * b), p * (1.0 - 0.06 * (1.0 - k))], "boost": [b, p],
		"mass": [on * float(z[3]) * (0.3 + 0.7 * k), 0.9 + 0.15 * k], "rush": [pow(v, 1.4) * 1.2 * on, 0.75 + 0.6 * v]}

## Real time, every frame (audio.gd _process), so that it also dies away when
## the game's own clock is held.
func step(dt: float):
	flying = maxf(0.0, flying - dt)
	light_t = maxf(0.0, light_t - dt)
	puff_t = maxf(0.0, puff_t - dt)
	push_t = maxf(0.0, push_t - dt)
	var on := flying > 0.0
	if on:
		_use(drive_of(brand()))
	elif lit <= 0.0 and b <= SILENT and k <= SILENT:
		_hush()
		return
	var th := (1.0 if boosting else want) if on else 0.0
	var spool := float(size[1]) * (1.0 if th > k else 1.5) if on else 0.12
	k += (th - k) * (1.0 - exp(-dt / spool))
	b += ((1.0 if on and boosting else 0.0) - b) * (1.0 - exp(-dt / (0.07 if on and boosting else 0.28 if on else 0.12)))
	v += ((speed if on else 0.0) - v) * (1.0 - exp(-dt / (float(size[2]) * 0.5 if on else 0.2)))
	lit = move_toward(lit, 1.0 if on and light_t < 0.9 else 0.0, dt / (0.9 if on else 0.25))
	var m := mix()
	for l in players:
		var p: AudioStreamPlayer = players[l]
		gains[l] = lerpf(float(gains[l]), float(m[l][0]), 1.0 - exp(-dt / 0.03))
		if float(gains[l]) < SILENT and float(m[l][0]) < SILENT:
			if p.playing:
				p.stop()
			continue
		p.volume_db = linear_to_db(float(gains[l])) + DB
		p.pitch_scale = clampf(float(m[l][1]), 0.3, 2.0)
		if not p.playing:
			p.play(randf() * 3.0)          # never two loops in step

func _hush():
	for l in players:
		gains[l] = 0.0
		if players[l].playing:
			players[l].stop()

# ------------------------------------------------------------ moving parts

## A steering jet, when the nose starts to swing or is caught again. turn: -1..1.
func steer(turn: float):
	if absf(turn - turn_was) > 0.55 and puff_t <= 0.0:
		puff_t = 0.4
		au.play("rcs", Vector2.ZERO, 0.0, clampf(float(size[0]), 0.7, 1.1) * randf_range(0.95, 1.05))
	turn_was = lerpf(turn_was, turn, 0.2)

## A ship's stern ramp starting to move, to lock `secs` from now (art/gangway.gd).
## maker: the short name its interior is drawn with (ship_layout.gd MAKERS).
func ramp(secs: float, maker: String):
	var kit := "heavy" if maker in ["opt", "atl", "tid", "oru"] else "soft" if maker in ["umb", "crv", "hal", "ths"] else "sharp"
	au.play("part_ramp_" + kit, Vector2.ZERO, -3.0, clampf(RAMP_LOCK / maxf(0.1, secs), 0.85, 1.25))

## A part of your ship on the move, built the way its maker builds: "gear",
## "ramp" or "wings", or one that sounds alike on every hull ("clamps", "turret",
## "missile"). gap: seconds before the same part may sound again. rate: faster or
## slower than usual, for a move that takes less or more time.
func part(what: String, db := 0.0, gap := 0.5, of := "", rate := 1.0):
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(part_t.get(what, -1.0)):
		return
	part_t[what] = now + gap
	var n := "part_" + what
	if what in ["gear", "ramp", "wings"]:
		n += "_" + kit_of(of if of != "" else brand())
	au.play(n, Vector2.ZERO, db, clampf(rate, 0.85, 1.25))
