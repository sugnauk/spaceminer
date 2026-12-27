extends RefCounted
## Who comes to the Perihelion besides its own guests (`g.casino.night`): the
## captain who is at the tables today, and your crew. Somebody aboard who has
## settled in asks to go there now and then; land with them and they sit down at
## a table, and it does your bond good. The hall draws them (stations/casino_deck.gd).
##
## State: S.casino.night {next: play time of the next time somebody asks, who: the
## crew member who has asked, 0 for nobody}

const DAY := 1440.0              # a day of the stations' clock (stations/routines.gd)
const GAP := 2700.0              # s of play between two times anybody asks
const FIRST := 900.0             # and before the first
const BOND := 25.0               # for taking them where they asked to go
const ASK := ["You know what we haven't done in a while? The Perihelion. One hand of Redline. Two at most.",
	"I've got my pay and nothing to spend it on. Any chance we pass by the Perihelion?",
	"Dreamt about Ore Reels again. That's a sign, isn't it? The casino's just off Ember Verge.",
	"When we've got an evening free, I'd like to sit somewhere with carpet. The casino, say."]
const THERE := ["You remembered! I'm buying the first round. If I win.", "Carpet. Lamps. Nobody shooting. Thank you for this.",
	"Right. One hour, and I stop when I'm down. Hold me to it."]
const WITH := ["Don't mind me, I'm only watching. Mostly.", "Five minutes, while you're busy."]

var g
var made := []                   # [state, day, captain]: who is here today, once worked out

func _init(game):
	g = game

func st() -> Dictionary:
	var s: Dictionary = g.casino.st()
	if not s.has("night"):
		s["night"] = {"next": g.captains.now() + FIRST, "who": 0}
	return s.night

# ------------------------------------------------------------ the captain

## Which captain spends the day that `t` falls in at the tables: any of them, by the date.
func captain(t: float) -> int:
	var d := int(t / DAY)
	if made.is_empty() or not is_same(made[0], g.S) or int(made[1]) != d:
		made = [g.S, d, posmod(hash(["perihelion", d]), int(g.captains.COUNT))]
	return int(made[2])

## The same as something a captain goes to (galaxy/captains.gd events()).
func event(t: float) -> Dictionary:
	var d := floorf(t / DAY) * DAY
	return {"kind": "play", "wi": g.casino.space.wi(), "t0": d, "t1": d + DAY}

## Captains in the hall now: that one, unless they lost their ship or fly with you.
func here() -> Array:
	var i := captain(g.captains.now())
	return [i] if g.casino.space.wi() >= 0 and not g.captains.out(i) else []

# --------------------------------------------------------------- your crew

## crew.gd step(), a few times a second.
func step(docked: bool):
	var s := st()
	if docked or g.captains.now() < float(s.next) or g.scenes.in_mode() or g.pilot.engaged() or g.bigjob.banned():
		return
	var l: Array = g.crew.aboard().filter(func(c): return g.bonds.level(c) > 0 and float(c.hurt) <= 0.0)
	s.next = g.captains.now() + GAP
	if l.is_empty():
		return
	var c: Dictionary = l[g.captains.rng.randi() % l.size()]
	s.who = int(c.id)
	g.bonds.say(c, ASK[int(c.id + int(g.captains.now() / GAP)) % ASK.size()])

## You are in the hall: up to three of those who fly with you, whoever asked for it first, as [person, line].
func guests() -> Array:
	var s := st()
	var l: Array = g.crew.aboard().filter(func(c): return float(c.hurt) <= 0.0)
	l.sort_custom(func(a, b): return int(a.id) == int(s.who) and int(b.id) != int(s.who))
	var out: Array = []
	for c in l.slice(0, 3):
		if int(c.id) == int(s.who):
			g.bonds.add(c, BOND)
			s.who = 0
			s.next = g.captains.now() + GAP
			out.append([c, THERE[int(c.id) % THERE.size()]])
		else:
			out.append([c, WITH[int(c.id) % WITH.size()]])
	return out
