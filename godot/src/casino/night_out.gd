extends RefCounted
## Who comes to the Perihelion besides its own guests (`g.casino.night`): the
## captain who is at the tables today, and your crew. Somebody aboard who has
## settled in asks to go there now and then; land with them and they sit down at
## a table, and it does your bond good. The hall draws them (stations/casino_deck.gd).
##
## Every EVERY days of the stations' clock the house holds a gala night, all that
## day: the hall is dressed, the band plays flat out, fireworks go up past the
## great window and more captains come. Worked out from the clock; the news and
## the galaxy map tell of it a day ahead. The odds are the same as ever.
##
## State: S.casino.night {next: play time of the next time somebody asks, who: the
## crew member who has asked, 0 for nobody, told: the day whose gala the news has had}

const DAY := 1440.0              # a day of the stations' clock (stations/routines.gd)
const GAP := 2700.0              # s of play between two times anybody asks
const FIRST := 900.0             # and before the first
const EVERY := 6                 # days from one gala night to the next
const GALA := 3                  # the first is on this day
const MORE := 3                  # captains who come for it, besides the day's own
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

## Is it gala night at the time `t`?
static func gala(t: float) -> bool:
	return int(t / DAY) % EVERY == GALA

## Seconds of play from `t` to the start of the gala that is on or comes next
## (0 or less: it is on).
static func until_gala(t: float) -> float:
	var d := int(t / DAY)
	return float(d + posmod(GALA - d, EVERY)) * DAY - t

## For the galaxy map: the gala at this system, "" for nothing (also a day ahead).
func gala_text(si: int) -> String:
	var wi: int = g.casino.space.wi()
	if wi < 0 or g.db.system_of(wi) != si:
		return ""
	var t: float = g.captains.now()
	if gala(t):
		return "Gala night at the Perihelion, %d min left" % ceili((DAY - fposmod(t, DAY)) / 60.0)
	var s := until_gala(t)
	return "Gala night at the Perihelion in %d min" % ceili(s / 60.0) if s <= DAY else ""

## Every captain who is at the tables in the day that `t` falls in.
func invited(t: float) -> Array:
	var out := [captain(t)]
	if gala(t):
		for n in range(MORE):
			var i := posmod(hash(["gala", int(t / DAY), n]), int(g.captains.COUNT))
			if not out.has(i):
				out.append(i)
	return out

## The same as something a captain goes to (galaxy/captains.gd events()).
func event(t: float) -> Dictionary:
	var d := floorf(t / DAY) * DAY
	return {"kind": "play", "wi": g.casino.space.wi(), "t0": d, "t1": d + DAY}

## Captains in the hall now, but for any who lost their ship or fly with you.
func here() -> Array:
	if g.casino.space.wi() < 0:
		return []
	return invited(g.captains.now()).filter(func(i): return not g.captains.out(i))

# --------------------------------------------------------------- your crew

## crew.gd step(), a few times a second.
func step(docked: bool):
	var s := st()
	_tell(s)
	if docked or g.captains.now() < float(s.next) or g.scenes.in_mode() or g.pilot.engaged() or g.bigjob.banned():
		return
	var l: Array = g.crew.aboard().filter(func(c): return g.bonds.level(c) > 0 and float(c.hurt) <= 0.0)
	s.next = g.captains.now() + GAP
	if l.is_empty():
		return
	var c: Dictionary = l[g.captains.rng.randi() % l.size()]
	s.who = int(c.id)
	g.bonds.say(c, ASK[int(c.id + int(g.captains.now() / GAP)) % ASK.size()])

## The news has the gala a day ahead, once.
func _tell(s: Dictionary):
	var wi: int = g.casino.space.wi()
	var t: float = g.captains.now()
	var due := until_gala(t)
	if wi < 0 or due > DAY:
		return
	var day := int((t + maxf(due, 0.0)) / DAY)
	if int(s.get("told", -1)) == day:
		return
	s["told"] = day
	g.news.report("casino", "Gala night at the Perihelion %s: fireworks past the great window, the band all night and half the captains on the lanes." % ("is on" if due <= 0.0 else "is coming"), [g.db.system_of(wi)])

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
