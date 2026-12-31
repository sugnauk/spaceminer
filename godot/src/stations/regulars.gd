extends RefCounted
## The familiar faces of a place: a few people of all three peoples who are always
## in that station or city, have a name and a corner of their own, know each
## other, and say hello as you come by, more warmly the more often you have been.
## How often you met is kept with everyone else you know (routines.gd met).
##
## seat() gives the parts to people a crowd already has (exchange.gd,
## surface.gd); they then live like the rest of it, with n.regular.

const Folk := preload("res://src/onfoot/folk.gd")
const Circle := preload("res://src/stations/circle.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
const Routines := preload("res://src/stations/routines.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const PEOPLES := ["human", "oruun", "thessil", "human"]
const Look := preload("res://src/onfoot/crew_look.gd")
const CAPTAINS := 3
const DAY := ["eat", "shop", "watch"]       # as captains.gd DAY
const STOPS := {"eat": 2, "shop": 4, "watch": 2}      # places they go to before the next of these
const BAR := 420.0
const COUNTER := 130.0
const SHOW := 300.0
const NEAR := 66.0
const WAVE := 2.4
## {me} their name, {pal} another regular's first name, {day} the time of day.
const FIRST := [
	"New face! I'm {me}. I'm always around here.",
	"{day}. {me}, pleased to meet you. Ask {pal} about anything I get wrong.",
	"Haven't seen you before. I'm {me}. You'll get used to us.",
	"You look like you just landed. {me}. Welcome in."]
const AGAIN := [
	"{day}! You came back.",
	"Oh, it's you again. Good.",
	"{day}. {pal} said you'd be back."]
const FRIEND := [
	"There you are! {pal} was asking about you.",
	"{day}, stranger. Only joking. Good to see you.",
	"Look who it is! Sit down a while, if you've got time.",
	"Hello, you. {pal} still owes me a drink, if you see them.",
	"{day}! It's never the same when you're off flying.",
	"Back in one piece! I'll tell {pal}."]

var g
var key := ""
var talk                        # crowd_talk.gd
var clear_of: Callable          # may somebody at p be seen saying something?
var all: Array = []             # the people of the crowd who play them
var captains: Array = []        # and those who play the captains docked here
var room                        # their station (exchange.gd)
var eat_at: Array = []          # its food counters
var show = null                 # what the locals put on there (festival_deck.gd, cup_deck.gd)
var showing := ""               # and which that is, of captains.gd DOING
var greeted := {}               # this visit

func _init(game, place: String, bubbles, seen: Callable):
	g = game
	key = place
	talk = bubbles
	clear_of = seen

## Who they are at a place: always the same.
static func cast(place: String, crowd: Dictionary) -> Array:
	var out: Array = []
	for i in range(PEOPLES.size()):
		var race: String = PEOPLES[i]
		if race != "human" and float(crowd.get(race, 0.0)) <= 0.0:
			race = "human"
		var r := Gen.rng_of("regular:%s:%d" % [place, i])
		var folk := Neighbours.of(race, "town", r.randi() % 1000000)
		folk["size"] = [0.95, 1.05, 1.0, 1.08][(i + r.randi()) % 4]
		out.append({"id": "r:%s:%d" % [place, i], "name": Gen.name_for(race, r), "race": race, "folk": folk, "nr": i})
	return out

## Put them into a crowd: people whose parts they take, spread over the list.
func seat(crowd: Dictionary, from: Array):
	if from.is_empty():
		return
	var l := cast(key, crowd).filter(func(c): return not g.crew.st().hired.has(c.id))
	for i in range(mini(l.size(), from.size())):
		var n: Dictionary = from[i * from.size() / l.size()]
		var c: Dictionary = l[i]
		n["regular"] = c
		n["face_id"] = c.id             # never in bed
		n["folk"] = c.folk
		n.erase("bag")
		n["mate_key"] = c.id
		n["mate_met"] = Gen.from_npc(n, c.id)
		n.mate_met.name = c.name
		all.append(n)

## The captains docked here (galaxy/captains.gd): up to CAPTAINS of them, each in the
## place of somebody who is already doing what they are.
func seat_captains(from: Array, bars: Array):
	var l: Array = room.captains_here().slice(0, CAPTAINS)
	from = from.filter(func(n): return not n.has("regular"))
	eat_at = bars
	from = _within_reach(from)
	for i in range(mini(l.size(), from.size())):
		var does: String = g.captains.doing(l[i])
		var pool: Array = from.filter(func(n): return suits(n, does))
		if pool.is_empty():
			pool = from
		var n: Dictionary = pool[(i * 7 + l[i]) % pool.size()]
		from = from.filter(func(m): return not is_same(m, n))
		n["errand"] = does
		n["stops"] = int(STOPS.eat) if does == "eat" else 0
		var c: Dictionary = g.captains.who(l[i])
		n["regular"] = {"id": "cap:%d" % l[i], "name": c.name, "race": c.who.kind, "nr": i, "captain": l[i]}
		n["face_id"] = n.regular.id
		n["folk"] = Look.who(c.who)
		n.erase("bag")
		n.erase("mate")
		n["mate_key"] = n.regular.id
		n["mate_met"] = c.who
		captains.append(n)

## On a station with a tube nobody walks to another stop, so they are where there
## is a meal, a seat and something to buy (if any stop has it all; at an event, on its ground).
func _within_reach(from: Array) -> Array:
	if show != null or not room.has_method("ride_tube") or room.stops.is_empty():
		return from
	var has := {}
	for s in room.spots[0]:
		has.get_or_add(room.area_of(s.p / room.T), {})[str(s.kind)] = true
	var near: Array = from.filter(func(n):
		var a: int = room.area_of(n.p / room.T)
		return has.get(a, {}).has_all(["sit", "browse"]) and eat_at.any(func(p): return room.area_of(p / room.T) == a))
	return from if near.is_empty() else near

## Somebody in the crowd is where a captain doing this would be.
func suits(n: Dictionary, does: String) -> bool:
	var kind := str(n.spot.get("kind", "")) if n.spot is Dictionary else ""
	match does:
		"eat":
			return kind == "sit" and eat_at.any(func(p): return (n.p as Vector2).distance_to(p) < BAR)
		"shop":
			return kind == "browse"
		"watch":
			return kind == "watch"
		"play":
			return n.spot.has("play") and kind == "sit"
	return show != null and int(n.fl) == room.floor_of(show.c) and (n.p as Vector2).distance_to(show.c) < SHOW

## What a captain does next (station_crowd.gd _pick): queues for something to
## eat and sits down with it, goes round a few shops and buys something, looks
## on for a while, and round again. At an event they stay, but for a meal.
func want(n: Dictionary) -> String:
	if str(n.errand) == "play":       # at the casino, from one table to the next
		return "sit"
	if int(n.stops) >= int(STOPS.get(str(n.errand), 5)):
		n.stops = 0
		n.errand = DAY[(DAY.find(str(n.errand)) + 1) % DAY.size()]
		if str(n.errand) == "watch" and show != null and int(n.fl) == room.floor_of(show.c):
			n.errand = showing
	n.stops = int(n.stops) + 1
	haunt(n)
	match str(n.errand):
		"eat":
			n.erase("bag")
			return "queue" if int(n.stops) < int(STOPS.eat) and not counters(n).is_empty() else "sit"
		"shop":
			return "queue" if int(n.stops) == int(STOPS.shop) else "browse"
	return "watch"

## The queues they would join: for food, or at the other shops.
func counters(n: Dictionary) -> Array:
	return room.queues[int(n.fl)].filter(func(q): return eat_at.any(func(p): return (q.slots[0] as Vector2).distance_to(p) < COUNTER) == (str(n.errand) == "eat"))

## The places they keep to for what they are doing; none: any of that sort.
func haunt(n: Dictionary):
	n.erase("haunt")
	match str(n.errand):
		"eat":
			var by: Array = eat_at.filter(func(p): return room.floor_of(p) == int(n.fl))
			if not by.is_empty():
				room.crowd.stay_in(n, by[int(n.regular.nr) % by.size()], ["sit"])
		"shop", "watch":
			pass
		_:
			if show != null and not show.places.is_empty() and int(n.fl) == room.floor_of(show.c):
				room.crowd.stay_in(n, show.places[(int(n.regular.nr) * 5 + int(n.stops) * 3) % show.places.size()])

func step(dt: float, me: Vector2, quiet: bool):
	for n in all + captains:
		if n.has("hail"):
			n.hail = float(n.hail) - dt
			if float(n.hail) <= 0.0:
				n.erase("hail")
	if talk == null:
		return
	if quiet:
		if talk.greeting():
			talk._end()
		return
	if talk.greeting():
		return
	for n in all + captains:
		var c: Dictionary = n.regular
		if greeted.has(c.id) or str(n.get("state", "")) == "gone" or (n.p as Vector2).distance_to(me) > NEAR or not clear_of.call(n):
			continue
		greeted[c.id] = true
		hello(n)
		return

func hello(n: Dictionary):
	var c: Dictionary = n.regular
	n["hail"] = WAVE
	if c.has("captain"):
		g.captains.meet(int(c.captain))
		talk.hello(n, g.captains.hail(int(c.captain)), str(c.name))
		return
	var times: int = g.routines.meet(str(c.id))
	talk.hello(n, line(c, times), str(c.name))

func line(c: Dictionary, times: int) -> String:
	var pool: Array = FIRST if times <= 1 else (AGAIN if times < Routines.KNOWN else FRIEND)
	var pals: Array = all.filter(func(m): return str(m.regular.id) != str(c.id)).map(func(m): return str(m.regular.name).get_slice(" ", 0))
	if pals.is_empty():
		pool = pool.filter(func(x): return not str(x).contains("{pal}"))
	var h: float = g.routines.hour()
	var day := "Morning" if Routines.within(h, 4.0, 12.0) else ("Afternoon" if h >= 12.0 and h < 18.0 else "Evening")
	return str(pool[(absi(hash(key)) % 7 + int(c.nr) + times) % pool.size()]).format({"me": c.name, "pal": pals[posmod(times + int(c.nr), pals.size())] if not pals.is_empty() else "", "day": day})
