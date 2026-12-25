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
const BAR := 420.0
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

## The captains docked here (galaxy/captains.gd): up to CAPTAINS of them, at the bar.
func seat_captains(from: Array, bars: Array):
	var l: Array = g.captains.docked_at(int(g.S.current)).slice(0, CAPTAINS)
	from = from.filter(func(n): return not n.has("regular"))
	# whoever is sitting at a bar already, each a few seats from the last
	var sat: Array = from.filter(func(n): return n.spot is Dictionary and str(n.spot.get("kind", "")) == "sit" and bars.any(func(p): return (n.p as Vector2).distance_to(p) < BAR))
	if sat.size() >= l.size():
		from = sat
	for i in range(mini(l.size(), from.size())):
		var n: Dictionary = from[i * from.size() / l.size()]
		var c: Dictionary = g.captains.who(l[i])
		n["regular"] = {"id": "cap:%d" % l[i], "name": c.name, "race": c.who.kind, "nr": i, "captain": l[i]}
		n["face_id"] = n.regular.id
		n["folk"] = Look.who(c.who)
		n.erase("bag")
		n.erase("mate")
		n["mate_key"] = n.regular.id
		n["mate_met"] = c.who
		captains.append(n)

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
