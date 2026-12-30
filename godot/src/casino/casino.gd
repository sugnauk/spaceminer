extends RefCounted
## The casino (`g.casino`): there is one in the galaxy, the Perihelion. This is
## the house: its games, what is on its tables and what you have won and lost.
## The rules of a game are in a file of its own with no scene in it (orbit.gd,
## redline.gd, meteors.gd, reels.gd), its table in *_table.gd over table.gd. The
## fifth table is Broadside's own, for higher stakes (house()).
##
## A bet leaves your account when it is played and what it wins is paid in the same
## breath, before the wheel has stopped on the screen, so nothing is lost or
## gained by leaving. A hand of Redline or bets lying on the Meteors table wait
## for you.
##
## There is no highest bet. Every game keeps a few credits in the hundred, so
## none can be played for a living; your own play is all that fills the pot.
##
## State: S.casino (store): {pot, hand: redline.gd save(), rocks: meteors.gd save(),
## tally: {game: [put on, given back, best single win]}, chip, high: play time of
## the last high match}

const GAMES := {
	"orbit": {"name": "Orbit", "what": "Bet on where the moon falls", "script": "res://src/casino/orbit_table.gd"},
	"redline": {"name": "Redline", "what": "Take the reactor to 21, not over", "script": "res://src/casino/redline_table.gd"},
	"meteors": {"name": "Meteors", "what": "Throw the rocks, bring the ship home", "script": "res://src/casino/meteors_table.gd"},
	"reels": {"name": "Ore Reels", "what": "Three alike on a line pay", "script": "res://src/casino/reels_table.gd"}}
const Reels := preload("res://src/casino/reels.gd")
const Space := preload("res://src/casino/space.gd")
const NightOut := preload("res://src/casino/night_out.gd")
const HOST := "vane"             # who plays Broadside for the house (broadside/people.gd HOUSE)
const HIGH := 2500               # a match for more than this is a high one
const AGAIN := 1800.0            # s of play between two of those
const BIG := 2.5                 # a win of this many times what you put on it is a big one

var g
var store_key := "casino"
var space                        # space.gd: the place itself, and its dock
var night                        # night_out.gd: the captain at the tables today, and your crew's nights out
var on := {}                     # game -> what is on it since it last paid
var big := false                 # a big win the hall has not cheered yet (stations/casino_deck.gd)

func _init(game):
	g = game
	space = Space.new(game)
	night = NightOut.new(game)

func store_default() -> Dictionary:
	return {"pot": Reels.SEED, "hand": {}, "rocks": {}, "tally": {}, "chip": 0.0, "high": -AGAIN}

func st() -> Dictionary:
	return g.stores.section(self)

func purse() -> float:
	return floorf(maxf(0.0, float(g.S.credits)))

## A bet is played. False if you haven't got it.
func take(id: String, n: float) -> bool:
	n = floorf(n)
	if n <= 0.0 or n > purse():
		return false
	g.S.credits = float(g.S.credits) - n
	_row(id)[0] = float(_row(id)[0]) + n
	on[id] = float(on.get(id, 0.0)) + n
	return true

func pay(id: String, n: float):
	n = floorf(n)
	big = n > 0.0 and n >= BIG * float(on.get(id, INF))
	on.erase(id)
	if n <= 0.0:
		return
	g.S.credits = float(g.S.credits) + n
	var r := _row(id)
	r[1] = float(r[1]) + n
	r[2] = maxf(float(r[2]), n)

## A bet taken off the table again: as if it had never been put there.
func back(id: String, n: float):
	g.S.credits = float(g.S.credits) + n
	_row(id)[0] = float(_row(id)[0]) - n
	on[id] = float(on.get(id, 0.0)) - n

func _row(id: String) -> Array:
	var t: Dictionary = st().tally
	if not t.has(id):
		t[id] = [0.0, 0.0, 0.0]
	return t[id]

## All you have lost here, less all you have won: what the heist can win back (careers/casino_heist.gd).
func lost() -> float:
	var n := 0.0
	for k in st().tally:
		n += float(st().tally[k][0]) - float(st().tally[k][1])
	return maxf(0.0, n)

## One spin of the reels: takes the bet, feeds the pot, pays. {} if you can't.
func spin(bet: float, stops: Array) -> Dictionary:
	if not take("reels", bet):
		return {}
	st().pot = float(st().pot) + bet * Reels.FEED
	var out := Reels.read(stops)
	out["won"] = floorf(bet * float(out.times) / Reels.LINES.size())
	if out.pot:
		out.won += floorf(float(st().pot))
		st().pot = Reels.SEED
		g.news.report("casino", "The Ore Reels at the Perihelion have paid out the whole pot, ₢%s" % g.fmt(out.won), [space.si()], {"mine": true})
	pay("reels", out.won)
	return out

## What people near the house say about it (legacy.gd gossip()).
const TALK := [["Lost a week's pay on Orbit.", "Only a week?"], ["The Ore Reels are due. I can feel it.", "You felt it last time."],
	["I went for one drink at the Perihelion.", "And how many days ago was that?"], ["No clocks in there. Not one.", "They'd only tell you to go home."]]
const TALK_JUMPS := 3

func gossip(si: int) -> Array:
	# in its own system, and further out once you have played there yourself
	if si != space.si() and (st().tally.is_empty() or g.legacy.jumps_to(si, space.si()) > TALK_JUMPS):
		return []
	return TALK.map(func(l): return {"line": l[0], "back": l[1], "tone": "any", "k": "casino", "v": 1.0})

## Five chips that suit what you have: the biggest a quarter of it at most.
func chips() -> Array:
	var out: Array = []
	var most := maxf(purse() * 0.25, 500.0)
	var k := 1.0
	while k <= most:
		for c in [1.0, 5.0, 25.0, 100.0, 500.0]:
			if c * k <= most:
				out.append(c * k)
		k *= 1000.0
	return out.slice(-5)

## What a chip says on it.
static func short(n: float) -> String:
	for q in [[1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]:
		if n >= q[0]:
			var x: float = floorf(n / q[0] * 10.0) / 10.0
			return (str(int(x)) if x == floorf(x) or x >= 100.0 else "%.1f" % x) + q[1]
	return str(int(n))

## A sum in full: 1,250,000.
static func full(n: float) -> String:
	var s := str(int(absf(n)))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0.0 else "") + s + out

## A sum as it is said at the tables (home_reels.gd: tokens).
func money(n: float) -> String:
	return "₢" + full(n)

func screen(id: String) -> Control:
	return load(str(GAMES[id].script)).new(g, id)

# ---------------------------------------------------------------- Broadside

## What the house will play Broadside for, over the usual (broadside/table.gd):
## anything you have, but such a match only now and then.
func high_stakes() -> Array:
	if wait() > 0.0:
		return []
	var out: Array = []
	var n := 5000.0
	while n < purse():
		out.append(int(n))
		n *= 5.0 if str(int(n)).begins_with("1") else 2.0
	out.append(int(purse()))
	return out.filter(func(x): return x > HIGH)

func wait() -> float:
	return maxf(0.0, AGAIN - (float(g.S.get("play_time", 0.0)) - float(st().high)))

func played_high():
	st().high = float(g.S.get("play_time", 0.0))

## Dev: straight to a table (-- --demo --casino [game]).
func dev_open(args: PackedStringArray):
	var over := CanvasLayer.new()
	over.layer = 90
	g.add_child(over)
	var m := screen(args[0] if args.size() > 0 and GAMES.has(args[0]) else "orbit")
	over.add_child(m)
	g.ui.touch_ctrl.set_process_input(false)      # you are in space here, and its pad would take every tap
	m.closed.connect(func():
		g.ui.touch_ctrl.set_process_input(true)
		over.queue_free())
