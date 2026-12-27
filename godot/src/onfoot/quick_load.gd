extends RefCounted
## The quick reload (scene.loader): press reload again just as the new
## magazine goes home and it is done there and then. One try a reload; a miss
## costs nothing but the chance. Same window for every gun as a share of its
## reload, never shorter than you can hit (LEAST).
##   tap()     derelict.gd reload(), while one is under way
##   start()   as one begins
##   window()  [from, to] of the reload, 0..1
##   draw()    the ring round your sights, or over your head on a pad or touch

const Hits := preload("res://src/onfoot/hit_moves.gd")
const Glide := preload("res://src/onfoot/glide.gd")

const FROM := 0.46
const WIDE := 0.15
const LEAST := 0.24              # s
const MOST := 0.3                # of the reload
const DEAF := 0.2                # of it: a nervous second press doesn't count
const REST := 0.12               # s left after a good one: the bolt
const SHOW := 0.35               # s the answer stays up
const GOOD := Color("#8fe07a")
const BAD := Color("#ff6a4a")

var s                            # the scene
var tried := false
var got := 0                     # quick ones here so far
var said := {}                   # {t, good, u}

func _init(scene):
	s = scene

func start():
	tried = false

func going() -> bool:
	return float(s.player.reload) > 0.0

func full() -> float:
	return maxf(0.05, float(s.stats().reload))

## How far through it is, 0..1.
func u() -> float:
	return clampf(1.0 - float(s.player.reload) / full(), 0.0, 1.0)

func window() -> Array:
	return [FROM, FROM + clampf(LEAST / full(), WIDE, MOST)]

## The moment is now.
func now() -> bool:
	var w := window()
	return going() and not tried and u() >= float(w[0]) and u() <= float(w[1])

func tap() -> bool:
	if not going() or tried or u() < DEAF:
		return false
	var good := now()
	tried = true
	said = {"t": float(s.t), "good": good, "u": u()}
	if not good:
		s.feel.sound("dry", -6.0)
		return false
	got += 1
	s.player.reload = minf(float(s.player.reload), REST)
	s.feel.sound("clamp", -7.0, 1.5)
	if not s.feel.calm():
		s.feel.punch -= (s.aim as Vector2) * 3.0
	return true

## s since a quick one went home.
func slap() -> float:
	return float(s.t) - float(said.t) if said.get("good", false) and float(s.t) >= float(said.t) else 99.0

## Does it show on you?
func shows() -> bool:
	return not s.dead and (going() or slap() < Hits.SLAP_T)

## Loaded one round after another?
func rounds() -> bool:
	return str(s.gfx.MOVES.get(str(s.g.personal.gun().get("key", "")), {}).get("load", "")) == "rounds"

## Your gun and hands through it (glide.gd).
func hands() -> Dictionary:
	return Glide.refill(u() if going() else 1.0, slap() if slap() < Hits.SLAP_T else -1.0, rounds())

## Your chest and arms through it, with your arms busy otherwise, over whatever the rest of you does (hit_moves.gd).
func over(q: Dictionary) -> Dictionary:
	return Hits.load_up(q, u() if going() else 1.0, slap() if slap() < Hits.SLAP_T else -1.0)

func draw(ci: CanvasItem, mouse: Vector2):
	var age := float(s.t) - float(said.get("t", -99.0))
	var answer := age < SHOW and age >= 0.0
	if s.dead or not (going() or answer):
		return
	var at := mouse
	if s.g.controls.device == "pad" or s.g.touch:
		at = s.world.position + (s.player.p - Vector2(0, 46.0 * s.vox.view_tan)) * s.world.scale
	var r := 19.0
	var w := window()
	var top := -PI * 0.5
	var fade := 1.0 if going() else 1.0 - age / SHOW
	ci.draw_arc(at, r, 0.0, TAU, 40, Color(0, 0, 0, 0.45 * fade), 6.0, true)
	if going():
		var lit := now()
		ci.draw_arc(at, r, top + TAU * float(w[0]), top + TAU * float(w[1]), 14, Color(1, 1, 1, 0.25) if tried else Color(1.0, 0.82, 0.35, 1.0 if lit else 0.75), 6.0 if lit else 4.0, true)
		ci.draw_arc(at, r, top, top + TAU * u(), 36, Color(1, 1, 1, 0.85), 2.0, true)
		var d := Vector2.from_angle(top + TAU * u())
		ci.draw_line(at + d * (r - 5.0), at + d * (r + 5.0), Color.WHITE, 2.5, true)
	if answer:
		var col := GOOD if said.good else BAD
		col.a = 1.0 - age / SHOW
		ci.draw_arc(at, r + (10.0 * age / SHOW if said.good else 0.0), 0.0, TAU, 40, col, 4.0, true)
