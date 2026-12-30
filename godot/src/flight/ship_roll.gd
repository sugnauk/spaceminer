extends RefCounted
## The roll: your ship turns right over about its own nose, to port or to
## starboard, and slides that way. Reached as g.sroll.
##
## In a fight it is a dodge. For the middle of the roll nothing hits a small or
## medium ship, and a missile that is nearly on you loses you. A big ship is
## too slow to dodge: it spreads what hits it over the hull and takes less.
## It costs energy, half of it back when shots really went by. Out of a fight
## it is free, for fun. A row a hull class in KINDS.
##
## Press the key to roll the way you are steering, or tap a direction twice
## (keys, stick or thumb). Drawn by turning everything that makes up the ship
## about one line: voxel.gd `spun`. Runs on the game clock, so it needs no step.

## secs: how long; safe: how much of that counts, in the middle; hurt: the
## share of a hit you still take then; slide: how far it carries you to
## that side, at least (BEAMS); cost: energy; wait: seconds from one roll to the next.
const KINDS := {
	"S": {"secs": 0.6, "safe": 0.38, "hurt": 0.0, "slide": 150.0, "cost": 18.0, "wait": 1.5},
	"M": {"secs": 0.85, "safe": 0.42, "hurt": 0.0, "slide": 165.0, "cost": 22.0, "wait": 2.2},
	"L": {"secs": 1.3, "safe": 0.7, "hurt": 0.4, "slide": 190.0, "cost": 26.0, "wait": 3.5},
	"XL": {"secs": 2.0, "safe": 1.1, "hurt": 0.5, "slide": 230.0, "cost": 30.0, "wait": 5.5},
	"X": {"secs": 2.8, "safe": 1.6, "hurt": 0.6, "slide": 280.0, "cost": 34.0, "wait": 8.0},
}
const BEAMS := 1.5               # a roll carries you this many times your own width, or more
const TAP := 0.28                 # seconds between two taps that make a roll
const SHAKE_OFF := 150.0          # a missile this close loses you
const TAPS := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}

var g
var t0 := -99.0                   # game time the last roll began
var side := 1.0                   # 1 to starboard, -1 to port
var kind: Dictionary = KINDS.S
var paid := 0.0                   # energy this roll cost
var clean := false                # something has gone by in this one
var way := Vector2.ZERO           # where this roll carries you, all of it
var gone := 1.0                   # and how much of that you have come
var tapped := {}                  # move action -> when it was last tapped

func _init(game):
	g = game

func row() -> Dictionary:
	return KINDS.get(str(g.db.hull(int(g.S.hull_id)).get("cls", "S")), KINDS.S)

func since() -> float:
	return float(g.time) - t0

func on() -> bool:
	return since() >= 0.0 and since() < float(kind.secs)

## In the middle of a roll, where it counts.
func braced() -> bool:
	return on() and absf(since() - float(kind.secs) * 0.5) < float(kind.safe) * 0.5

## Nothing touches you.
func safe() -> bool:
	return braced() and float(kind.hurt) <= 0.0

## The share of a hit that gets to you.
func eased() -> float:
	return float(kind.hurt) if braced() else 1.0

## 0..1 of the wait still to go.
func wait() -> float:
	return clampf(1.0 - since() / float(kind.wait), 0.0, 1.0) if since() >= 0.0 else 0.0

func can() -> bool:
	if g.S.is_empty() or wait() > 0.0 or float(g.S.fuel) <= 0.0:
		return false
	if g.combat.flag_down() or g.pilot.claim_pending() or g.epod.on() or g.controls.on_foot() or g.rescue_active():
		return false
	return not (g.exchange.inside() or g.ship.docking() or g.lightspeed.jumping() or g.scenes.jumping() or g.base_hull.landed() > 0.0)

func starboard() -> Vector2:
	return Vector2.from_angle(float(g.S.facing) + PI * 0.5)

## The key: roll the way you steer, or over the other side from last time.
func press() -> bool:
	var s: float = (g.input_dir as Vector2).dot(starboard())
	return roll(signf(s) if absf(s) > 0.25 else -side)

func roll(to: float) -> bool:
	if not can():
		return false
	var k := row()
	var fight: bool = g.dogfight.in_fight()
	if fight and float(g.S.energy) < float(k.cost):
		return false
	kind = k
	side = to
	t0 = float(g.time)
	clean = false
	paid = float(k.cost) if fight else 0.0
	g.S.energy = float(g.S.energy) - paid
	way = starboard() * side * reach() * (1.0 - float(g.ship.cruise_k))
	gone = 0.0
	if float(k.hurt) <= 0.0:
		g.pilot.shake_off(SHAKE_OFF)
	g.audio.play("ab_dash", g.S.player, -6.0, 0.0)
	return true

func reach() -> float:
	return maxf(float(row().slide), g.dogfight.my_half().y / g.dogfight.OWN_K * 2.0 * BEAMS)

## How far through the roll you are, 0 to 1: it eases in and out, and is
## quickest upside down. The turn and the slide go by it together.
func through() -> float:
	var u := clampf(since() / float(kind.secs), 0.0, 1.0)
	return lerpf(u, smoothstep(0.0, 1.0, u), 0.75)

## How far to the side ship.fly() carries you this frame, whatever you steer.
func slide() -> Vector2:
	if gone >= 1.0:
		return Vector2.ZERO
	var was := gone
	gone = maxf(gone, through())
	return way * (gone - was)

## Two taps on a direction. Called by ship.fly() each frame you fly by hand.
func listen():
	if not g.settings.get("tap_roll", true) or g.controls.ui_captures_any() or g.ui.blocking():
		return
	for a in TAPS:
		if not Input.is_action_just_pressed(a):
			continue
		var again: bool = float(g.time) - float(tapped.get(a, -99.0)) < TAP
		tapped[a] = float(g.time)
		if again:
			tapped.erase(a)
			var s: float = (TAPS[a] as Vector2).dot(starboard())
			if absf(s) > 0.35:
				roll(signf(s))
			elif a == "move_left" or a == "move_right":      # along the nose: left is port
				roll(1.0 if a == "move_right" else -1.0)

## A shot that would have hit went by (dogfight.gd crosses_me).
func missed():
	if clean:
		return
	clean = true
	if paid > 0.0:
		g.S.energy = minf(float(g.ship.st.capacitor), float(g.S.energy) + paid * 0.5)
	g.float_text(g.S.player + Vector2(0, -34), "CLEAN ROLL", Color("#8fd8ff"))

# ------------------------------------------------------------------ looks

## How far over the ship is.
func angle() -> float:
	if not on():
		return 0.0
	return -side * TAU * through()

## For voxel.gd `spun`: the line the ship turns about and how far. [] when level.
func spin(v) -> Array:
	var a := angle() - float(g.cams.bank())        # rolling, or leaning into a turn
	if absf(a) < 0.015:
		return []
	var s = v.sprite(g.vworld.hull_name())
	if s == null:
		return []
	var tall: float = (float(s.get("base", 0)) + float(s.get("depth", 32)) * 0.5) * float(s.get("fine", 1.0)) * v.VOXEL * g.vworld.hull_scale()
	var p: Vector2 = g.S.player
	var nose := Vector2.from_angle(float(g.S.facing))
	return [Vector3(p.x, p.y, tall), Basis(Vector3(nose.x, nose.y, 0.0), a)]

## Where something on your hull at p shows while it turns.
func carry(v, p: Vector2) -> Vector2:
	var s := spin(v)
	if s.is_empty():
		return p
	var mid: Vector3 = s[0]
	var q: Vector3 = (s[1] as Basis) * (Vector3(p.x, p.y, mid.z) - mid)
	return Vector2(mid.x + q.x, mid.y + q.y - q.z * v.view_tan)
