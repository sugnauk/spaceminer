extends RefCounted
## Breaking a big rock by hand (g.crack). Your laser or drill builds a charge in
## the rock: it climbs while you hold the trigger and falls when you let go.
## Held in the green band the rock cracks fast, and one that was broken mostly
## in the green comes apart clean (rocks.gd cleave): every bit of ore loose, in
## big pieces, nothing left to cut again. Above the band it overheats, and after
## a second or two of warning it blows: about half the ore is gone and the ship
## takes the blast. Small rocks and broken off pieces are cut as they always were.
##
## Only the player's own target has a charge. It lives here and not in the save:
## a rock you leave for a few seconds has cooled down.

const Odd := preload("res://src/galaxy/odd_rocks.gd")

const BIG := 38.0               # a rock this size and up has to be charged
const KEEP := 5.0               # seconds a rock you stopped cutting stays warm
const COLD := 0.35              # how hard the beam bites below the band
const GREEN := 1.7              # and in it
const SPILL := 0.45             # the heat goes on cracking the rock once you let go, in the green
const LEAST := 5.0              # seconds a rock takes at the very least, whatever cuts it
const MOST := 14.0              # and at most in the green, however weak the laser (not a formation)
const OVER_T := 1.6             # seconds above the band before it blows
const CLEAN := 0.6              # share of the work done in the green for a clean break
const LOST := 0.5               # share of the ore a blowout destroys
const HURT := 0.2               # share of the hull a blowout is worth, close up
const REACH := 240.0            # how far past its edge a blowout reaches

## How a rock behaves: name, half width of its band, how fast the charge climbs
## and falls a second, seconds between surges (0 none) and how big they are.
const TEMPERS := [
	{"name": "Calm", "half": 0.13, "up": 0.30, "down": 0.24, "every": 0.0, "surge": 0.0},
	{"name": "Uneasy", "half": 0.105, "up": 0.35, "down": 0.28, "every": 5.0, "surge": 0.07},
	{"name": "Wild", "half": 0.085, "up": 0.40, "down": 0.32, "every": 3.5, "surge": 0.09},
]
const SURGE_WARN := 0.5         # seconds a rock flares before it surges

var g
var rid := -1                   # the rock with a charge in it
var wi := -1
var charge := 0.0
var mid := 0.7                  # middle of the green band
var over := 0.0                 # 0..1 on the way to blowing
var good := 0.0                 # work done in the green, and all of it
var work := 0.0
var idle := 0.0                 # seconds since the trigger was let go
var pushing := false
var surge_t := 0.0              # until the next surge; it flares below 0
var surge := 0.0                # what is left of one to come out
var beep_t := 0.0
var hull_dps := 0.0             # what your laser does, for the heat left in the rock
var hits := 0                   # flags of the last cut (rocks.gd damage)
var last := {}                  # how the last one ended: {how, t, p}
var told := false               # that a rock is too hot, once a rock

func _init(game):
	g = game

## Does this rock have to be charged?
static func big(r: Dictionary) -> bool:
	return not r.is_empty() and not r.has("frag") and float(r.size) >= BIG

func temper_of(r: Dictionary) -> int:
	var odd := Odd.kind(r)
	if odd != "":
		return {"gas": 0, "molten": 2, "heart": 2}.get(odd, 1)
	if r.has("layers") or r.get("rare", false):
		return 2 if float(r.size) >= 110.0 else 1
	return [0, 0, 1, 0, 1, 2, 0, 1][posmod(int(r.id) * 5 + int(r.get("shape", 0)), 8)]

func temper(r: Dictionary) -> Dictionary:
	return TEMPERS[temper_of(r)]

## Where the green starts and ends on rock r. Low, while there is gas in it.
func band(r: Dictionary) -> Vector2:
	if Odd.gas(r) > 0.0:
		return Odd.GAS_BAND
	var h := float(temper(r).half)
	return Vector2(mid - h, mid + h)

func rock() -> Dictionary:
	return g.rocks.by_id(wi, rid) if rid >= 0 and wi == int(g.S.current) else {}

## "" with nothing charged, else cold, green or hot.
func zone() -> String:
	var r := rock()
	if r.is_empty():
		return ""
	var b := band(r)
	return "cold" if charge < b.x else ("hot" if charge > b.y else "green")

## Share of the work so far that was done in the green.
func purity() -> float:
	return good / work if work > 0.0 else 1.0

func clear():
	rid = -1
	charge = 0.0
	over = 0.0
	good = 0.0
	work = 0.0
	idle = 0.0
	surge = 0.0
	pushing = false
	told = false

func take(r: Dictionary):
	clear()
	rid = int(r.id)
	wi = int(g.S.current)
	mid = 0.62 + 0.14 * fposmod(float(rid) * 0.618, 1.0)
	surge_t = float(temper(r).every)
	g.odd.began(r)

## A pilot who isn't a person (tests, bots) lets go before it gets too hot.
func lets_go() -> bool:
	if not g.bot_fire:
		return false
	var r := rock()
	if r.is_empty():
		return false
	var b := band(r)
	return charge > lerpf(b.x, b.y, 0.65) or g.odd.flaring()

## The trigger is held on rock r. Returns what the laser's work is worth on it.
func push(dt: float, r: Dictionary, dps: float, flags: int) -> float:
	if not big(r):
		if rid >= 0:
			ease_off(dt)
		return 1.0
	if int(r.id) != rid or wi != int(g.S.current):
		take(r)
	pushing = true
	idle = 0.0
	hull_dps = dps
	hits = flags
	g.odd.work(dt, r, true)
	var tp := temper(r)
	charge = minf(1.0, charge + float(tp.up) * dt)
	_surge(dt, tp, r)
	if _heat(dt, r):
		return 0.0
	return _worth(r, dps)

## The trigger is up, or on something else: the charge falls. In the green the
## heat already in the rock goes on working for a while.
func ease_off(dt: float):
	pushing = false
	if rid < 0:
		return
	var r := rock()
	idle += dt
	if r.is_empty() or idle > KEEP or charge <= 0.0 or g.S.player.distance_to(r.p) > float(r.size) + float(g.ship.st.range) + 160.0:
		clear()
		return
	charge = maxf(0.0, charge - float(temper(r).down) * dt)
	g.odd.work(dt, r, false)
	_surge(dt, temper(r), r)
	if _heat(dt, r):
		return
	if zone() == "green":
		var d := _worth(r, hull_dps) * hull_dps * SPILL * dt
		g.rocks.damage(wi, r, d, g.S.player, true, hits | 4, true)

func _worth(r: Dictionary, dps: float) -> float:
	var k := GREEN if zone() == "green" else (COLD if zone() == "cold" else 1.0)
	var a := _most(r) / maxf(0.001, dps) * minf(1.0, k / GREEN)
	if zone() == "green" and not r.has("layers"):
		k = maxf(k, a * LEAST / MOST)
	return minf(k, a) * (0.3 if Odd.gas(r) > 0.0 else 1.0)       # it is the gas that is worked first

## The most a second of cutting may take off this rock, so that a strong laser
## still leaves you the time to work it.
func _most(r: Dictionary) -> float:
	return float(r.max) / LEAST / g.rocks.toughness(r, hits)

## A rock with a temper flares, and half a second later its charge jumps.
func _surge(dt: float, tp: Dictionary, r: Dictionary):
	if surge > 0.0:
		var k := minf(surge, dt * 0.25)
		surge -= k
		charge = minf(1.0, charge + k)
	if float(tp.every) <= 0.0 or charge < 0.3:
		return
	var was := surge_t
	surge_t -= dt
	if was > 0.0 and surge_t <= 0.0:
		g.audio.play("rock_creak", r.p, -4.0)
	if surge_t <= -SURGE_WARN:
		surge = float(tp.surge)
		surge_t = float(tp.every) * randf_range(0.8, 1.3)

func flaring() -> bool:
	var r := rock()
	return not r.is_empty() and float(temper(r).every) > 0.0 and surge_t <= 0.0

## Too hot: the count to the blast. True once the rock is gone.
func _heat(dt: float, r: Dictionary) -> bool:
	var hot := charge > band(r).y
	if not hot:
		over = maxf(0.0, over - dt / OVER_T * 0.8)
		return false
	over += dt / OVER_T
	beep_t -= dt
	if beep_t <= 0.0:
		beep_t = lerpf(0.34, 0.12, clampf(over, 0.0, 1.0))
		g.audio.play("rock_alarm", r.p, -5.0, 0.9 + 0.35 * over)
	if not told:
		told = true
		g.float_text(r.p + Vector2(0, -float(r.size) - 14.0), "TOO HOT: LET GO", Color("#ff5468"))
	g.shake(dt * (6.0 + 22.0 * over))
	if over < 1.0:
		return false
	blow(r)
	return true

## Work done on a rock by your own laser (ship.gd hit, art/effects.gd shots).
func worked(r: Dictionary, d: float):
	if int(r.id) != rid:
		return
	work += d
	if zone() == "green":
		good += d

## Is this rock about to come apart clean?
func clean(r: Dictionary) -> bool:
	return int(r.id) == rid and wi == int(g.S.current) and work > 0.0 and purity() >= CLEAN

## It is over for rock r, whoever broke it: how is "clean", "rough" or "blown".
func ended(r: Dictionary, how: String):
	if int(r.id) != rid:
		return
	last = {"how": how, "t": float(g.time), "p": r.p}
	clear()

## The rock goes up: part of its ore is destroyed, the rest is thrown wide, and
## a ship too close takes it, shields first.
func blow(r: Dictionary):
	var at: Vector2 = r.p
	var size := float(r.size)
	var lost: int = g.rocks.blow_up(int(g.S.current), r, LOST)
	var gap := maxf(0.0, g.S.player.distance_to(at) - size)
	var near := clampf(1.25 - gap / REACH, 0.0, 1.0)
	g.S.stats.blowouts = int(g.S.stats.get("blowouts", 0)) + 1
	g.notify("The rock blew: %d ore lost. Let go of the trigger when it turns red." % lost, Color("#ff5468"))
	if near <= 0.0:
		return
	g.S.velocity = Vector2(g.S.velocity) + (g.S.player - at).normalized() * 190.0 * near
	g.damage.spread.slips.add("blowout", 1.0)
	g.combat.hit_player(g.combat.flag_max() * HURT * clampf(size / 50.0, 0.8, 1.7) * near, "", at)
