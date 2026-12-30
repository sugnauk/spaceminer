extends RefCounted
## The Broadside cups (`g.broadside.cup`): tournaments that go from station to
## station, one at a time. Three of them (KINDS), each asking for more wins in a
## row than the last, each with its own trophy; lose once and you are out. What
## goes up on the deck is cup_deck.gd, the board with the names cup_page.gd.
##
## Told NOTICE ahead by the news, a call and the galaxy map, then LAST long. Once
## you have paid your way in it waits for you, however long you take.
##
## The other matches of a round are decided when you have played yours: the one
## you watched to the end (cup_deck.gd) went as you saw it, the rest go by how
## well the two play (chance()), from a number kept in the save. Everybody you
## beat lets you take one of three of their cards.
##
## State: S.broadside.cup = {n, cur: {n, si, kind, t0, t1, told, field:
## [ids, "you" one of them], rounds: [[who came through]...], champ, prize: a
## ship id, seed, in: you paid, spoils: [{id, ed}] to choose from, from: whose,
## seen: {round:player -> who won the match you watched}, rank: yours when
## you paid, which the prizes keep to},
## won: {kind: times}, past: [systems], next: s of play time}.
## S.broadside.for_cup: the match under way is one of cup n (0: it isn't).

const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Fest := preload("res://src/stations/festival_deck.gd")

const YOU := "you"
const COL := Color("#7fb4ff")
const KEEPER := "Odile Fenn"     # who runs it
const FIRST := 2400.0            # s of play before the first is announced
const SOON := 60.0               # and in a game that is older than that
const NOTICE := 600.0
const LAST := 2880.0             # two station days
const GAP := 1500.0
const FAR := 4                   # jumps
const TURNS := 4                 # stations that must have had one since

## wins: in a row, to take it; seats: how many are drawn, the rest is the
## champion's match; fee, purse: what you pay, what the winner is paid (the
## fees together); second: for losing the last match (these three for a new
## pilot; stake() is what they are at your rank); rare: how rare the ship on
## the winner's card is (album.gd RARITY); who: they come from these.
const KINDS := {
	"dock": {"name": "The Dockside Cup", "wins": 2, "seats": 4, "fee": 200, "purse": 800, "second": 200, "rare": [1, 2], "trophy": "vx_cup_orbit", "luck": 1.4,
		"who": ["pip", "ines", "oda", "benno", "scan"]},
	"lanes": {"name": "The Lanes Cup", "wins": 3, "seats": 8, "fee": 1000, "purse": 8000, "second": 2000, "rare": [2, 3], "trophy": "vx_cup_gate", "luck": 2.0,
		"who": ["ines", "oda", "benno", "scan", "sable", "tamsin", "auric", "halloran"]},
	"captains": {"name": "The Captains' Cup", "wins": 4, "seats": 8, "fee": 2500, "purse": 20000, "second": 5000, "rare": [3, 4], "trophy": "vx_cup_prow", "luck": 2.6,
		"who": ["benno", "oda", "scan", "sable", "tamsin", "auric", "halloran"]},
}
const ORDER := ["dock", "lanes", "captains"]
const CHAMPS := ["mother", "vesper"]     # who holds the Captains' Cup, by turns
## What you stand in your ship or base (decor.gd CATALOGUE).
const DECOR := {
	"cup_dock": {"name": "Dockside trophy", "model": "vx_cup_orbit", "desc": "The Orbit. Two wins in a row, and somebody has already dented the rim."},
	"cup_lanes": {"name": "Lanes trophy", "model": "vx_cup_gate", "desc": "The Gate. Three wins in a row. The two ships in it have never been told who won."},
	"cup_captains": {"name": "Captains' trophy", "model": "vx_cup_prow", "desc": "The Prow. Four wins in a row, the last against the champion. She points at the door."},
}
## How well they play, as odds (docs/BROADSIDE.md: measured match by match).
const SKILL := {"casual": 0.0, "regular": 0.62, "veteran": 1.09, "master": 1.42}
const SAY := {
	"soon": "Tables are going up at {place}. {cup}, {wins} wins in a row takes it, and there's a {ship} on the winner's card. I've kept a seat empty, captain.",
	"open": "Cards are out at {place}. {cup} has begun. Your seat is the empty one. They keep looking at it.",
	"won": "{cup} goes to you, captain, with {wins} wins in a row. I've engraved a lot of names on these, and I like yours.",
}

var g
var table                        # table.gd
var tick := 0.0

func _init(game, t):
	g = game
	table = t

static func rows() -> Dictionary:
	var out := {}
	for k in DECOR:
		var r: Dictionary = {"price": 0, "cat": "cup", "prize": true, "layer": "main", "size": [1, 1], "sway": false, "glow": Color(1.0, 0.8, 0.45)}
		r.merge(DECOR[k])
		out[k] = r
	return out

func st() -> Dictionary:
	var s: Dictionary = table.st()
	if not s.has("cup"):
		s.cup = {"n": 0, "cur": {}, "won": {}, "past": [], "next": -1.0}
	return s.cup

func cur() -> Dictionary:
	return st().cur

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func kind() -> Dictionary:
	return KINDS[cur().kind]

## "fee", "purse" or "second" of this cup: worth the same minutes of work at
## every rank, as jobs are (payscale.gd). Once you have paid it stays as it was.
func stake(what: String) -> int:
	return stake_at(what, int(cur().get("rank", 0)) if bool(cur().in) else g.pay.rank())

func stake_at(what: String, rank: int) -> int:
	return int(g.pay.grown(float(kind()[what]), 0, rank))

static func chance(a: String, b: String) -> float:
	return 1.0 / (1.0 + exp(SKILL[People.who(b).level] - SKILL[People.who(a).level]))

# --------------------------------------------------------------- the calendar

## "" none, "soon" announced, "on".
func phase() -> String:
	var c := cur()
	if c.is_empty():
		return ""
	if now() < float(c.t0):
		return "soon"
	return "on" if now() < float(c.t1) or playing() or here() else ""

## Are you on the deck it is played on? It isn't cleared away round you.
func here() -> bool:
	var n = g.exchange.node
	return n != null and is_instance_valid(n) and n.get("cup") != null

## Have you a match left to play in it, or a card to take?
func playing() -> bool:
	return not cur().is_empty() and bool(cur().in) and (foe() != "" or not cur().spoils.is_empty())

func at(si: int) -> bool:
	return phase() == "on" and int(cur().si) == si

## For the galaxy map: "" for nothing.
func text(si: int) -> String:
	if phase() == "" or int(cur().si) != si:
		return ""
	var when := "starts in %s" % _span(float(cur().t0) - now()) if phase() == "soon" else ("waits for you" if playing() else "%s left" % _span(float(cur().t1) - now()))
	return "%s, %s" % [str(kind().name), when]

static func _span(s: float) -> String:
	return "%d min" % maxi(1, ceili(s / 60.0))

## Has this system's station the ground for one? A cup never shares a deck with
## a festival.
func fits(si: int) -> bool:
	if not g.festivals.fits(si) or (g.festivals.phase() != "" and int(g.festivals.cur().si) == si):
		return false
	return square(si) >= 0

func square(si: int) -> int:
	var tube: String = load("res://src/stations/tube_deck.gd").plan_of(g, g.universe.station_planet(si))
	if tube != "":
		return Fest.pick(load("res://src/stations/tube_plans.gd").PLANS[tube])
	var Deck = load("res://src/stations/station_deck.gd")
	var shape: String = Deck.shape_of(g, g.exchange.FStyle.station_key(g, si), g.universe.station_planet(si))
	return Fest.pick(Courts.apply(shape, str(g.db.systems[si].key)))

## The nearest station that has waited longest.
func place() -> int:
	var past: Array = st().past
	var best := -1
	var cost := INF
	for si in range(g.db.systems.size()):
		if g.intel.level(si) < 1 or not fits(si):
			continue
		var d: int = g.festivals.reach(si)
		if d > FAR:
			continue
		var i := past.rfind(si)
		var c := d + (0.0 if i < 0 else 20.0 * maxf(0.0, TURNS - (past.size() - 1 - i))) + float(posmod(hash([si, int(st().n), "cup"]), 100)) / 60.0
		if c < cost:
			cost = c
			best = si
	return best

## The cups open to you: winning one opens the next.
func open_kinds() -> Array:
	return ORDER.filter(func(k): return ORDER.find(k) == 0 or int(st().won.get(ORDER[ORDER.find(k) - 1], 0)) > 0)

## The hardest you can enter two times out of three, and by turns the others.
func next_kind() -> String:
	var l := open_kinds()
	var n := int(st().n)
	return str(l.back()) if l.size() == 1 or n % 3 != 2 else str(l[(n / 3) % (l.size() - 1)])

## Get one ready. Everybody but you is drawn, and where they all sit.
func plan(k := "", si := -1, wait := NOTICE, seed_ := -1) -> bool:
	if si < 0:
		si = place()
	if si < 0:
		return false
	if k == "":
		k = next_kind()
	var s := st()
	s.n = int(s.n) + 1
	var r := RandomNumberGenerator.new()
	r.seed = seed_ if seed_ >= 0 else hash([int(s.n), si, floori(now())])
	var who := _mix((KINDS[k].who as Array).duplicate(), r).slice(0, int(KINDS[k].seats) - 1)
	who.append(YOU)
	s.cur = {"n": int(s.n), "si": si, "kind": k, "t0": now() + wait, "t1": now() + wait + LAST, "told": 0, "field": _mix(who, r), "rounds": [],
		"champ": CHAMPS[int(s.won.get(k, 0)) % CHAMPS.size()] if int(KINDS[k].wins) > _rounds(int(KINDS[k].seats)) else "", "prize": _prize(k, r), "seed": r.randi() & 0x7ffffff, "in": false, "spoils": [], "from": ""}
	s.past.append(si)
	s.past = s.past.slice(maxi(0, s.past.size() - TURNS * 2))
	return true

static func _mix(l: Array, r: RandomNumberGenerator) -> Array:
	for i in range(l.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var x = l[i]
		l[i] = l[j]
		l[j] = x
	return l

static func _rounds(seats: int) -> int:
	return roundi(log(seats) / log(2.0))

## The ship on the winner's card: one you have no Champion of, if there is.
func _prize(k: String, r: RandomNumberGenerator) -> String:
	var rare := func(id): return KINDS[k].rare.has(table.album.rarity(Ships.card(id)))
	for l in [Ships.ids().filter(func(id): return rare.call(id) and not table.album.has(id, "cup")), Ships.ids().filter(rare)]:
		if not l.is_empty():
			return str(l[r.randi() % l.size()])
	return "claymore"

func step(dt: float):
	tick -= dt
	if tick > 0.0:
		return
	tick = 1.0
	var s := st()
	if s.cur.is_empty():
		if float(s.next) < 0.0:
			s.next = maxf(FIRST, now() + SOON)
		if now() >= float(s.next) and not plan():
			s.next = now() + 120.0
		return
	var c := cur()
	if int(c.told) == 0:
		c.told = 1
		_news("%s comes to %s. %s wins in a row takes it, and one seat is still open." % [kind().name, where(), _word(int(kind().wins)).capitalize()])
		_call("soon")
	elif int(c.told) == 1 and now() >= float(c.t0):
		c.told = 2
		_news("%s has begun at %s." % [kind().name, where()])
		_call("open")
	elif int(c.told) == 2 and playing() and now() > float(c.t1) and not here() and not g.festivals.fits(int(c.si)):
		_call_off()                  # nobody can dock there any more
	elif int(c.told) == 2 and phase() == "":
		_over()

func _over():
	var s := st()
	if winner() == "":               # you never sat down: it was played without you
		_play_out()
		_news("%s took %s at %s. One seat stayed empty all the way." % [_name(winner()), _low(str(kind().name)), where()])
	s.cur = {}
	s.next = now() + GAP

func _call_off():
	var s := st()
	if foe() != "":
		g.S.credits = float(g.S.credits) + stake("fee")
		_news("%s at %s is called off. Everybody gets their money back." % [kind().name, where()])
	s.cur = {}
	s.next = now() + GAP

static func _low(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)

static func _word(n: int) -> String:
	return ["none", "one", "two", "three", "four"][n]

static func _name(id: String) -> String:
	return "You" if id == YOU else str(People.who(id).name)

func where() -> String:
	return g.universe.station_name(int(cur().si))

func _news(t: String):
	g.news.report("cup", t, [int(cur().si)])

func _call(what: String):
	var t := str(SAY[what]).format({"place": where(), "cup": kind().name, "wins": _word(int(kind().wins)), "ship": Ships.card(str(cur().prize)).name})
	g.comms.say(KEEPER, "%s, %s" % [str(kind().name).to_upper(), where().to_upper()], t.left(1).to_upper() + t.substr(1), COL)

## You come up into a station: is it played here (exchange_dock.gd _swap)?
func dock(opts: Dictionary):
	opts.erase("cup")
	var wi := int(opts.get("wi", g.S.current))
	var si: int = g.db.system_of(wi)
	if at(si) and wi == g.universe.station_planet(si) and not bool(opts.get("home", false)) and str(opts.get("festival", "")) == "":
		opts["cup"] = true

# ---------------------------------------------------------------- the matches

## Who plays in round i (0 the first), in pairs. The last round of a cup with a
## champion is whoever came through against them.
func round_(i: int) -> Array:
	var c := cur()
	if i == 0:
		return c.field
	if c.rounds.size() < i:
		return []
	var l: Array = c.rounds[i - 1]
	return l + [c.champ] if l.size() == 1 and str(c.champ) != "" and i < int(kind().wins) else l

## The round being played; as many as it takes wins when it is over.
func round_now() -> int:
	return cur().rounds.size()

## What round i is called.
func round_name(i: int) -> String:
	var left := int(kind().wins) - i - (1 if str(cur().champ) != "" else 0)
	return ["Champion's match", "Final", "Semi-final", "Quarter-final"][clampi(left, 0, 3)]

func winner() -> String:
	return str(cur().rounds.back()[0]) if round_now() >= int(kind().wins) else ""

func foe() -> String:
	var l := round_(round_now())
	var i := l.find(YOU)
	return str(l[i ^ 1]) if i >= 0 and l.size() > 1 else ""

func can_enter() -> bool:
	return phase() == "on" and not bool(cur().in) and round_now() == 0 and int(g.S.credits) >= stake("fee")

func enter() -> bool:
	if not can_enter():
		return false
	g.S.credits = float(g.S.credits) - stake("fee")
	cur()["rank"] = g.pay.rank()
	cur().in = true
	return true

## The seed of your match in this round: the same cards however often you sit
## down to it, a new deal after a match that ended level.
func deal_seed() -> int:
	return hash([int(cur().seed), round_now(), int(cur().get("level", 0))]) & 0x7fffffff

## Your match is over (table.gd count()): 0 you won, 1 they did, -1 level on
## everything, which is played again. Returns what you are paid.
func played(w: int) -> int:
	var c := cur()
	if foe() == "":
		return 0
	if w < 0:
		c["level"] = int(c.get("level", 0)) + 1
		return 0
	var who := foe()
	var last := round_now() == int(kind().wins) - 1
	_round(w == 0)
	if w == 1:
		_play_out()
		_news("%s took %s at %s." % [_name(winner()), _low(str(kind().name)), where()])
		if last:
			g.S.credits = float(g.S.credits) + stake("second")
		return stake("second") if last else 0
	c.spoils = table.album.spoils(float(kind().luck))
	c.from = who
	return _won() if last else 0

## A match of this round was played out before your eyes.
func watched(a: String, b: String, won: String):
	var l := round_(round_now())
	var i := l.find(a)
	if winner() == "" and i >= 0 and l.size() > 1 and l[i ^ 1] == b and seen(a) == "" and won in [a, b]:
		if not cur().has("seen"):
			cur().seen = {}
		cur().seen["%d:%s" % [round_now(), l[i - i % 2]]] = won

## Who came out of a's match this round, if it has been seen.
func seen(a: String) -> String:
	var l := round_(round_now())
	var i := l.find(a)
	return str(cur().get("seen", {}).get("%d:%s" % [round_now(), l[i - i % 2]], "")) if i >= 0 else ""

func _round(you_won: bool):
	var c := cur()
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(c.seed), round_now(), "others"])
	var l := round_(round_now())
	var on: Array = []
	for i in range(0, l.size(), 2):
		var a := str(l[i])
		var b := str(l[i + 1])
		var u := r.randf()
		if a == YOU or b == YOU:
			on.append(YOU if you_won else (b if a == YOU else a))
		else:
			on.append(seen(a) if seen(a) != "" else (a if u < chance(a, b) else b))
	c.rounds.append(on)

## The rest of it, once you are out.
func _play_out():
	while winner() == "":
		_round(false)

func _won() -> int:
	var c := cur()
	st().won[c.kind] = int(st().won.get(c.kind, 0)) + 1
	g.S.credits = float(g.S.credits) + stake("purse")
	table.album.give(str(c.prize), "cup")
	g.decor.grant("cup_" + str(c.kind))
	_news("A new name on %s: %s wins in a row at %s, and the whole deck on its feet." % [_low(str(kind().name)), _word(int(kind().wins)), where()])
	_call("won")
	g.notify("%s is yours. Place the trophy in your ship or your base" % kind().name, COL)
	return stake("purse")

## Take one of the three they laid out.
func take(i: int) -> Dictionary:
	var c := cur()
	if i < 0 or i >= c.spoils.size():
		return {}
	var q: Dictionary = c.spoils[i]
	c.spoils = []
	return table.album.give(str(q.id), str(q.ed))

# -------------------------------------------------------------- what they say

const TALK := [["Who's in the final?", "Whoever wins the next one."], ["I had money on the one with the hat.", "They all have hats."], ["You can see the ships from the lifts.", "That's how I found it."],
	["Is that a real mothership?", "It's light. Don't touch it."]]

func gossip(si: int) -> Array:
	if not at(si):
		return []
	var out: Array = []
	for l in TALK:
		out.append({"line": l[0], "back": l[1], "tone": "any", "k": "cup", "v": 2.0})
	if bool(cur().in) and round_now() > 0:
		var l: Array = ["That's the captain who took the cup.", "Don't stare. All right, stare."] if winner() == YOU else (["That's one of the players.", "Still in it, too."] if playing() else ["That one went out today.", "Good match, though."])
		out.append({"line": l[0], "back": l[1], "tone": "pro", "k": "cup", "v": 4.0})
	return out
