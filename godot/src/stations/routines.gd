extends RefCounted
## The clock the stations keep and who you have come to know there
## (g.routines). One hour is a minute of play, so a day is 24 minutes. The
## scene side, who walks where when, is stations/day_shift.gd.
##
##   HOURS       when each shop opens and shuts, 16 hours open and 8 shut
##               (Angus's 2:1), staggered; a shop shut for the night still
##               sells: only its counter is empty (day_shift.gd)
##   RELIEF      shops that never shut: the hours the two keepers change over
##   GANGS       the dock hands' shifts, then AFTER hours in the bar
##   FACES       travellers who turn up at one station, then another
## The save (S.routines) holds how often you met each of them, and where the
## travellers were last seen, so nobody is in two places at once.

const Folk := preload("res://src/onfoot/folk.gd")

const HOUR := 60.0              # seconds of play
const FIRST := 9.0              # the hour a new game starts at
const HOURS := {
	"yard": [5.0, 21.0], "cafe": [4.0, 20.0], "threads": [9.0, 1.0], "helmets": [9.5, 1.5], "armour": [6.0, 22.0], "guns": [10.0, 2.0],
	"outfit2": [7.0, 23.0], "gear": [17.0, 9.0], "systems": [6.5, 22.5], "ordnance": [15.0, 7.0], "fleet": [5.5, 21.5], "modules": [18.0, 10.0],
	"haulers": [3.0, 19.0], "bots": [11.0, 3.0], "decor": [8.0, 0.0], "paint": [12.5, 4.5]}
const RELIEF := {
	"law": [7.0, 19.0], "noodles": [10.0, 22.0], "grill": [11.0, 23.0], "bar": [16.0, 4.0], "pharmacy": [8.0, 20.0], "food2": [9.0, 21.0],
	"rations": [6.0, 18.0], "barber": [12.0, 0.0], "outfit": [8.5, 20.5]}
const GANGS := [[6.0, 14.0], [14.0, 22.0], [22.0, 6.0]]
const AFTER := 3.0
const STAY := 2400.0            # how long a traveller stays at one station
const HERE := 3                 # travellers at a station at a time
const KNOWN := 3                # the meeting at which they start to greet you
const MOST := 320               # people remembered
## Travellers: outfit, cloth (wardrobe.gd CLOTH), size, the bot at their heels.
const FACES := [
	["coat", 0, 1.08, ""], ["engineer", 6, 0.93, "vx_bot_tink"], ["officer", 3, 1.1, ""], ["medic", 11, 0.96, ""], ["vendor", 15, 1.0, "vx_bot_rollo"], ["coat", 9, 0.92, "vx_bot_glim"],
	["clerk", 13, 1.05, ""], ["engineer", 17, 1.1, ""], ["barkeep", 2, 0.95, ""], ["coat", 5, 1.0, "vx_bot_rollo"], ["armourer", 8, 1.1, ""], ["vendor", 4, 0.9, "vx_bot_glim"]]

var g
var store_key := "routines"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"met": {}, "at": {}, "last": {}}

func _me() -> Dictionary:
	return g.stores.section(self)

# --------------------------------------------------------------- the clock

func hour() -> float:
	return fposmod(FIRST + float(g.S.get("play_time", 0.0)) / HOUR, 24.0)

func clock() -> String:
	var h := hour()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 6.0) * 10]

## Is hour h from a until b (b may be past midnight)?
static func within(h: float, a: float, b: float) -> bool:
	return fposmod(h - a, 24.0) < fposmod(b - a, 24.0)

## How far into the station's night it is, 0 to 1.
static func night(h: float) -> float:
	return clampf(minf(fposmod(h - 19.5, 24.0), 11.0 - fposmod(h - 19.5, 24.0)) / 2.5, 0.0, 1.0)

## Who should be behind shop `id`'s counter at hour h: 0 or 1 of its keepers, -1
## nobody (shut), -2 a shop with no hours (always the same keeper).
static func duty(id: String, h: float) -> int:
	if HOURS.has(id):
		return 0 if within(h, HOURS[id][0], HOURS[id][1]) else -1
	if RELIEF.has(id):
		return 0 if within(h, RELIEF[id][0], RELIEF[id][1]) else 1
	return -2

## Where dock gang i is at hour h.
static func gang(i: int, h: float) -> String:
	var s: Array = GANGS[i]
	if within(h, s[0], s[1]):
		return "work"
	return "bar" if within(h, s[1], fposmod(float(s[1]) + AFTER, 24.0)) else "home"

## Is townsperson number i in bed? Most sleep at night, some by day, some of
## those about never seem to.
static func abed(i: int, h: float) -> bool:
	var k := posmod(i * 7, 20)
	if k < 9:
		var a := fposmod(22.0 + k * 0.4, 24.0)
		return within(h, a, fposmod(a + 7.0, 24.0))
	return k < 12 and within(h, 8.0 + k * 0.3, 15.0 + k * 0.3)

# ------------------------------------------------------------ people you know

func met(id: String) -> int:
	return int(_me().met.get(id, 0))

## You came across someone, once a visit. Returns how often that makes.
func meet(id: String) -> int:
	var m: Dictionary = _me().met
	var n := int(m.get(id, 0)) + 1
	m.erase(id)                     # the last met go to the end
	m[id] = mini(n, 99)
	while m.size() > MOST:
		m.erase(m.keys()[0])
	return n

## What you did last with a shopkeeper (roster.gd), by their post.
func last() -> Dictionary:
	return _me().get_or_add("last", {})

func remember(id: String, what: int):
	var m := last()
	m.erase(id)
	m[id] = what
	while m.size() > MOST:
		m.erase(m.keys()[0])

## The travellers at world wi now: those you know first, then whoever the dice
## bring, never one who was seen elsewhere this while.
func faces_at(wi: int) -> Array:
	var leg := int(float(g.S.get("play_time", 0.0)) / STAY)
	var at: Dictionary = _me().at
	var l: Array = []
	for i in range(FACES.size()):
		var was: Array = at.get(str(i), [-1, -1])
		if int(was[1]) == leg and int(was[0]) != wi:
			continue
		var r := float(posmod(hash([i, leg, wi]), 1000)) / 1000.0
		l.append([(-9.0 if int(was[1]) == leg else 0.0) - 0.25 * mini(met("t%d" % i), 2) + r, i])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = l.slice(0, HERE).map(func(e): return e[1])
	for i in out:
		at[str(i)] = [wi, leg]
	return out

static func traveller(i: int) -> Dictionary:
	var f: Array = FACES[i]
	var who := Folk.make(str(f[0]), 7000 + i * 13, int(f[1]))
	who["size"] = float(f[2])
	return who
