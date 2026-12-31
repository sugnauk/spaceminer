extends RefCounted
## Going dark: what it looks and sounds like when you cut your ship's lights,
## and when they come back (g.drops.lights, careers/dead_drop.gd). Looks and
## sound only: whether you are dark is the job's `dark`, and nothing is saved.
##
## One clock, t: 0 all lit, T all out. It runs up while you are dark and back
## down, faster, once you are lit. Everything reads it:
##   lamp(u)   a lamp or window, u 0 at the bow .. 1 at the stern: one by one
##   heat()    the engines: flame, bore and glow, down to an ember and out
##   dim()     the sky and the sun
## At the mark your work lamps are on (`up`): pools of light along your own hull
## (POOLS), so there is something to put out.
##
## The hull's own windows and lamps are voxels, so shaders/voxel.gdshader does
## the same sum as lamp() for them (own_dark, own_way: keep the two alike).
##
## Out there in the dark you overhear other people's radio (SCRAPS, said through
## comms.whisper()), the hull ticks as it cools, and the scanner pings for a
## ship that jumps in. Sounds: tools/sound_rest.py dark_*.

const T := 4.2
const BACK := 2.6                # how much faster they come back
const LAMPS := [0.35, 2.35]      # when the bow's lamps go, and the stern's
const SPUTTER := 0.22            # a lamp's last flicker
const ENGINE := [0.5, 3.7]
const SKY := [0.3, 3.6]
const POOLS := [[0.06, 0.0], [0.26, -0.5], [0.42, 0.5], [0.58, -0.5], [0.76, 0.5], [0.94, 0.0]]      # [bow 0 .. stern 1, port to starboard]
const WARM := Color("#ffd9a0")
const FIRST := 1.4               # seconds after the last lamp before the first voice
const GAP := [6.0, 8.5]          # and between two
const TICKS := [3.0, 6.0]

## What you overhear. A patrol talks before it crosses, and people who mean to
## rob you talk about you: listen, and you know a little more.
const SCRAPS := {
	"clean": ["...anyone else out past the belt tonight?...", "...no, nothing on the scope. Just rocks...", "...tell them I'll be home by morning...",
		"...two crates short again, and nobody saw a thing...", "...engine's fine. It only sounds like that...", "...quiet out here. I like it quiet..."],
	"patrol": ["...control, starting my sweep along the edge...", "...thought I saw a light out there. Gone now...", "...one more pass, then I'm heading in..."],
	"crew": ["...they've gone dark. Give them a minute...", "...nobody moves until I say so...", "...easy one, this. All alone out there..."]}

var g
var drops
var rng := RandomNumberGenerator.new()
var t := 0.0
var was := false                 # dark, a step ago
var voice_t := 0.0
var tick_t := 0.0
var told := ""                   # the last scrap, never twice running
var beam := 0.0                  # a patrol's searchlight on your hull, 0..1
var painted := false
var up := 0.0                    # your work lamps, 0..1

func _init(game, owner):
	g = game
	drops = owner
	rng.seed = 9173

# ------------------------------------------------------------- how lit it is

func lamp(u: float) -> float:
	var since := t - lerpf(LAMPS[0], LAMPS[1], clampf(u, 0.0, 1.0))
	if since <= 0.0:
		return 1.0
	return (0.15 if fposmod(since, 0.11) < 0.06 else 0.75) if since < SPUTTER else 0.0

## A lamp x px ahead of the middle of your hull.
func lamp_at(x: float) -> float:
	return 1.0 if t <= 0.0 else lamp(0.5 - x / (2.0 * maxf(1.0, drops._hull())))

func heat() -> float:
	return 1.0 - smoothstep(ENGINE[0], ENGINE[1], t)

func dim() -> float:
	return smoothstep(SKY[0], SKY[1], t)

# ---------------------------------------------------------------------- step

func step(dt: float, dark: bool):
	if dark != was:
		was = dark
		if dark:
			_cut()
		else:
			_back()
	var before := t
	t = clampf(t + (dt if dark else -dt * BACK), 0.0, T)
	beam = move_toward(beam, 0.0, dt * 2.5)
	var at_mark: bool = drops.here().get("drop", {}).get("st", "") in ["here", "wait", "swap"]
	up = move_toward(up, 1.0 if at_mark else 0.0, dt * 1.6)
	if not dark:
		return
	for i in range(POOLS.size()):
		var at := lerpf(LAMPS[0], LAMPS[1], float(POOLS[i][0]))
		if before < at and t >= at:
			_play("dark_lamp", -0.4 * i, 1.08 - 0.03 * i)
	if t < T:
		return
	tick_t -= dt
	if tick_t <= 0.0:
		tick_t = rng.randf_range(TICKS[0], TICKS[1])
		_play("dark_cool")
	voice_t -= dt
	if voice_t <= 0.0:
		voice_t = rng.randf_range(GAP[0], GAP[1])
		_overhear()

func _cut():
	voice_t = FIRST
	tick_t = 0.4
	_play("dark_cut")
	if not g.smoke and g.audio.ship != null:
		g.audio.ship.stop()              # it runs down (core/ship_sound.gd), and audio.gd leaves it be

func _back():
	_play("light_on", -3.0)
	if g.smoke or g.audio.ship == null:
		return
	if drops._slow(drops.DRIFT) and not g.ship.boost:
		g.audio.ship.start()

func _overhear():
	var j: Dictionary = drops.here()
	if j.is_empty() or str(j.drop.st) != "wait":
		return                           # somebody is here: nobody says a word
	var l: Array = SCRAPS.get(str(j.drop.how), SCRAPS.clean)
	l = l.filter(func(s): return s != told)
	told = l[rng.randi() % l.size()]
	g.comms.whisper(told)

## The scanner hears a ship.
func ping():
	_play("dark_ping")

## A searchlight passes over you.
func swept():
	if beam <= 0.0 and was:
		_play("dark_sweep")
	beam = 1.0

func _play(what: String, db := 0.0, pitch := 0.0):
	if not g.smoke:
		g.audio.play(what, Vector2.ZERO, db, pitch)

# ------------------------------------------------------------------- drawing

## Your work lamps: [place, height, strength].
func _lamps() -> Array:
	var out: Array = []
	if up <= 0.0 or not g.vworld.ship_shown():
		return out
	var L = g.vworld.layer
	var hull: String = g.vworld.hull_name()
	var s = L.sprite(hull)
	if s == null:
		return out
	var k: float = g.vworld.hull_scale()
	var size: Vector2 = L.size_of(hull) * k
	for p in POOLS:
		var on := lamp(float(p[0])) * up
		if on > 0.0:
			out.append([(g.S.player as Vector2) + Vector2((0.5 - float(p[0])) * size.x * 0.9, float(p[1]) * size.y * 0.45).rotated(float(g.S.facing)), float(s.depth) * float(s.get("fine", 1.0)) * 1.5 * k * 0.6, on])
	return out

## Their bulbs, for the glow layer (art/voxel_world.gd).
func bulbs(vw):
	for l in _lamps():
		vw.halo((l[0] as Vector2) - Vector2(0, float(l[1]) * float(vw.layer.view_tan)), 13.0, WARM, 0.95 * float(l[2]))

## Your hull's own windows and lamps, for the voxel layer.
func paint(v):
	for l in _lamps():
		v.add_light(l[0], float(l[1]) + 14.0, 16.0 + drops._hull() * 0.45, WARM, 2.2 * float(l[2]))
	if t <= 0.0 and not painted:
		return
	painted = t > 0.0
	var me: Vector2 = g.S.player
	v.material.set_shader_parameter("own_dark", Vector4(me.x, me.y, drops._hull(), t))
	v.material.set_shader_parameter("own_way", Vector2.from_angle(float(g.S.facing)))
