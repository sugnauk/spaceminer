extends RefCounted
## A few people round a games table on a station: two play a match you can look on
## at (watch.gd), some more stand by, and a stool is free. Step up to it and you
## can play either of the two, at any time.

const Watch := preload("res://src/broadside/watch.gd")
const People := preload("res://src/broadside/people.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const SEATS := [Vector2(-17, 1), Vector2(17, 1)]
const STOOL := Vector2(0, 23)
const ROUND := [Vector2(-42, 4), Vector2(42, 6), Vector2(-29, 23), Vector2(30, 24)]      # where one can stand and look on
const NEED := [Vector2.ZERO, Vector2(-22, 0), Vector2(22, 0), Vector2(0, -20), Vector2(0, 26), Vector2(0, 40)]     # clear ground for it
const TINT := Color(0, 0, 0, 1)

var room
var at := Vector2.ZERO
var who: Array = []              # the two who play (people.gd)
var watch: Watch
var yours := false               # it is your own match that is up, which you got up from
var games := 0
var seats: Array = []            # {p, face, who}
var others: Array = []           # {p, face, who}

## The table itself, while the deck is being built (station_deck.gd furnish).
func _init(r, p: Vector2, a: String, b: String):
	room = r
	at = p
	who = [a, b]
	room.add_prop("vx_decor_cards", p, 0, 0.0, Vector2(44, 18))
	room.lamp(p + Vector2(0, -10))
	room.glow(p, 70.0, Color(1.0, 0.72, 0.36, 0.2))
	for i in range(ROUND.size()):
		var q: Vector2 = p + ROUND[i]
		if others.size() < 3 and not (others.size() == 2 and hash([a, b]) % 2 == 0) and not room.blocked(q, 6.0):
			others.append({"p": q, "face": (p - q).angle(), "who": Folk.make(["dockhand", "jacket", "pilot", "coat", "engineer"][absi(hash([a, b, i])) % 5], absi(hash([b, a, i])) % 997)})
	for o in others:
		room.solids.append(Rect2(o.p - Vector2(5, 4), Vector2(10, 8)))
	room.doorways.append(Rect2(p - Vector2(56, 40), Vector2(112, 130)))     # nothing else goes there
	watch = Watch.new(r, true)
	for q in range(2):
		seats.append({"p": p + SEATS[q], "face": [0.0, PI][q], "who": Folk.make(str(People.who(who[q]).folk), 7 + absi(str(who[q]).hash()) % 50)})

## Is there ground for one at p?
static func fits(r, p: Vector2) -> bool:
	return not r.on_track(p) and not NEED.any(func(o): return r.blocked(p + o, 9.0))

func draw(v):
	if not room.visible_at(at, 90.0):
		return
	var s: Dictionary = room.g.broadside.st()
	var foe: int = who.find(str(s.who)) if bool(s.on) and not room.g.broadside.in_cup() else -1
	var mine := foe >= 0
	if mine != yours or watch.m == null or watch.ended() and not mine:
		yours = mine
		var m = room.g.broadside.Rules.new()
		watch.flip = foe == 0            # you take the other one's chair
		if mine and m.load_(s.game) and not m.fleets[0].is_empty() and not m.fleets[1].is_empty():
			watch.still(m)
		else:
			games += 1
			watch.flip = false
			watch.start(who[0], who[1], hash([who, int(room.g.S.get("play_time", 0.0)), games]) & 0x7fffffff)
	var z: float = room.floor_z(at)
	var t: float = room.t
	v.put("vx_decor_stool", at + STOOL, 0.0, 1.0, TINT, z, at.y + STOOL.y)
	for q in range(2):
		if not yours or q == foe:
			Folk.draw(v, seats[q].who, seats[q].p, seats[q].face + 0.05 * sin(t * 0.9 + q), z + 5.0, seats[q].p.y + 0.6, 0.0, false, "", "sit")
	var up: Vector2 = at + Vector2(0, -24)       # they follow the ships, or the one who speaks
	for i in range(others.size()):
		var o: Dictionary = others[i]
		var what := "watch" if Folk.dice(o.who, int(t / 9.0)) < 0.7 else "talk"
		Folk.draw(v, o.who, o.p, o.face, z, o.p.y, 0.0, false, Folk.doing(o.who, what, t), "", Folk.toward(o.p, o.face, up if int(t / 5.0 + i) % 2 == 0 else at))
	watch.draw(v, at + Vector2(0, -6), z + 44.0, 0.5)

## The table as a thing to use, if you stand at it (station_deck.gd near).
func near(p: Vector2):
	if p.distance_to(at + Vector2(0, 14)) > 34.0:
		return null
	var names: Array = who.map(func(k): return People.short(k))
	return {"kind": "tram", "p": at + Vector2(0, -96), "cards": true, "who": who, "title": "BROADSIDE", "what": "Take a seat: play %s or %s" % names}
