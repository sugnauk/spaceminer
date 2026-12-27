extends RefCounted
## The people who work in a place: whoever keeps each shop and sweeps each stretch
## of floor is always the same person, with a name, and they know you a little
## better each time. One per scene (scene.roster on exchange.gd and what is built
## on it, and surface.gd), beside the regulars (regulars.gd), who only live there.
##
##   At the counter    they say who they are the first time; later how your last
##                     visit went (LAST), who has the other shift, or just hello
##   After work        met in the bar or on the way home they say hello too
##   Cleaners          a stretch each (day_shift.gd, city_day.gd), one by day and
##                     another by night (SHIFT); they stop, wave and say hello
##
## Nobody here is saved: name and looks come from their post, "k<wi>:<shop>:<nr>".
## How often you met is routines.gd met; what you did last in a shop is its last.
## They can't be hired: they have work.

const Routines := preload("res://src/stations/routines.gd")
const Shopkeep := preload("res://src/stations/shopkeep.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const SHIFT := [6.0, 18.0]      # the day's cleaners; the others have the night
const NEAR := 58.0
const WAVE := 2.4
const LOOKED := 0               # last: went without buying, bought, spent a lot
const BOUGHT := 1
const BIG := 2

## {me} their name, {pal} the first name of whoever has the other shift, {day}
## the time of day. A line with {pal} is left out where there is nobody.
const SAY := {
	"new": ["{day}. I'm {me}. I'm the one you'll find behind this counter.", "New here? I'm {me}. Take your time, have a look round.",
		"{me}, pleased to meet you. {pal} has the other shift.", "Don't think we've met. I'm {me}."],
	"again": ["{day}. Back already?", "Oh, hello again.", "{day}. You met {pal} yet? We split the day."],
	"friend": ["{day}! I was hoping it'd be you.", "There you are. Quiet without you.", "{day}, you. The usual look round?", "{pal} says hello, by the way."],
	"looked": ["Still thinking it over? No hurry.", "Back for another look? Go on, then."],
	"bought": ["{day}. Everything all right with what you bought?", "Good to see you. Last one working out?"],
	"big": ["{day}! I told everyone about that sale.", "My best customer! {day}."],
	"scared": ["I don't want any trouble.", "Just... take what you need and go. Please."],
	"off": ["{day}. I'm off the clock, you know.", "Funny seeing you without a counter between us.", "Long shift. Come by when I'm open.", "{pal} has the counter now. I'm having a drink."],
	"clean_new": ["Mind the wet bit. I'm {me}.", "{day}. {me}. This stretch is mine.", "I'm {me}. {pal} does it after me, but not as well."],
	"clean_again": ["{day}. Watch your step.", "You again. Wipe your boots.", "{day}. It was clean a minute ago."],
	"clean_friend": ["{day}! Look at that floor. Look at it.", "There you are. Nobody else says hello to the broom.", "{day}, you. {pal} missed a corner again."]}

var s
var g
var talk                        # crowd_talk.gd
var clear_of: Callable          # may somebody at p be seen saying something?
var greeted := {}               # this visit
var chats := 0

func _init(scene, bubbles, seen: Callable):
	s = scene
	g = s.g
	talk = bubbles
	clear_of = seen
	for n in _staff() + _cleaners():
		card(n)

# --------------------------------------------------------------- who they are

static func name_of(id: String, race := "human") -> String:
	return Gen.name_for(race, Gen.rng_of("post:" + id))

## Is it the day's cleaners' turn (0) or the night's (1)?
static func shift(h: float) -> int:
	return 0 if Routines.within(h, SHIFT[0], SHIFT[1]) else 1

## The cleaner of a stretch on that shift.
static func cleaner(post: String, nr: int) -> Dictionary:
	return Folk.make("cleaner", hash([post, nr]))

## Somebody else takes over the broom.
func hand_over(n: Dictionary, nr: int):
	n.folk = cleaner(str(n.stretch), nr)
	n["turn"] = nr
	card(n)

## Puts their name and work on somebody of the crowd.
func card(n: Dictionary):
	var id := id_of(n)
	n["post"] = "Cleaner" if n.has("stretch") else "Shopkeeper"
	n["mate_key"] = id
	n["mate_met"] = Gen.from_npc({"style": "human", "folk": n.folk} if not n.has("style") else n, id)
	n.mate_met.name = name_of(id, race(n))

static func race(n: Dictionary) -> String:
	if n.has("oruun"):
		return str(n.oruun.get("race", "oruun"))
	if str(n.get("style", "")) == "oruun":
		return str(n.look.get("race", "oruun"))
	return str(n.get("folk", {}).get("race", "human"))

## Someone's post: a cleaner's, a keeper's of the day's, or a counter's own.
func id_of(n: Dictionary) -> String:
	if n.has("stretch"):
		return "%s:%d" % [n.stretch, int(n.get("turn", 0))]
	if n.has("rt"):
		return str(n.rt.id)
	if n.has("post_id"):             # whoever of the day's is behind this counter now
		return str(n.post_id)
	if not n.has("slot"):
		n["slot"] = 0
		for k in _keepers():
			if is_same(k, n):
				break
			n.slot += int(Shopkeep.shop_of(k) == Shopkeep.shop_of(n))
	return "k:%s:%s:%d" % [g.crew._place(s) if s.get("fac") == null else str(s.opts.get("mother", "")), Shopkeep.shop_of(n), int(n.slot)]

func called(n: Dictionary) -> String:
	return name_of(id_of(n), race(n))

## The first name of whoever has the same post on the other shift.
func pal(n: Dictionary) -> String:
	var other := ""
	if n.has("stretch"):
		other = name_of("%s:%d" % [n.stretch, 1 - int(n.get("turn", 0))])
	else:
		for m in _staff():
			if m.rt.shop.staff.size() == 2 and str(m.rt.shop.staff[1 - int(m.rt.nr)].rt.id) == id_of(n):
				other = called(m)
	return other.get_slice(" ", 0)

func _keepers() -> Array:
	var store = s.get("store")
	return s.keepers + (store.staff if store is Object and store.get("staff") is Array else [])

## The day's shopkeepers, whether or not they are at work.
func _staff() -> Array:
	var out: Array = []
	if s.get("day") != null and s.day.get("shops") is Array:
		for x in s.day.shops:
			out.append_array(x.get("staff", []))
	return out

func _cleaners() -> Array:
	return s.day.staff.filter(func(n): return n.has("stretch")) if s.get("day") != null and s.day.get("staff") is Array else []

# ------------------------------------------------------------------ greeting

func step(dt: float, me: Vector2, quiet: bool):
	var out: Array = _staff() + _cleaners()
	for n in out:
		if n.has("hail"):
			n.hail = float(n.hail) - dt
			if float(n.hail) <= 0.0:
				n.erase("hail")
	if talk == null or talk.greeting():
		if talk != null and quiet:
			talk._end()
		return
	if quiet:
		return
	for k in _keepers():
		if k.get("inside", false) and not k.has("away") and Shopkeep.shop_of(k) != "" and not greeted.has(_where(k)) and not greeted.has(id_of(k)) and _named(k):
			greeted[_where(k)] = true
			hello(k)
			return
	for n in out:
		if not greeted.has(id_of(n)) and about(n) and (n.p as Vector2).distance_to(me) < NEAR and clear_of.call(n):
			hello(n)
			return

## The shop somebody stands in: one hello from each, however many work there.
func _where(k: Dictionary) -> String:
	return Shopkeep.shop_of(k) + str(k.get("room", ""))

## A story's own people have their own names and words.
func _named(k: Dictionary) -> bool:
	return str(k.get("cast", "")) == ""

## Out where you can meet them.
func about(n: Dictionary) -> bool:
	return str(n.get("state", "")) != "gone" and (not n.has("rt") or not str(n.rt.at) in ["home", "work"])

func hello(n: Dictionary):
	var id := id_of(n)
	greeted[id] = true
	var times: int = g.routines.meet(id)
	if n.has("folk") and (n.has("rt") or n.has("stretch")):
		n["hail"] = WAVE
		if n.has("stretch") and s.day.has_method("pause"):
			s.day.pause(n, s.player.p)
	talk.hello(n, line(n, times), called(n))

## You came up to somebody and spoke to them.
func chat(n: Dictionary):
	chats += 1
	talk.hello(n, line(n, g.routines.met(id_of(n)) + chats, true), called(n))

func mood(n: Dictionary, times: int) -> String:
	var old := "new" if times <= 1 else ("again" if times < Routines.KNOWN else "friend")
	if n.has("stretch"):
		return "clean_" + old
	if n.get("scared", false):
		return "scared"
	if n.has("rt"):
		return "off"
	var last := last_of(id_of(n))
	if old == "new" or last < 0 or times % 2 == 1:      # every other time it's about you, not the shop
		return old
	return ["looked", "bought", "big"][last]

func line(n: Dictionary, times: int, asked := false) -> String:
	var kind := mood(n, maxi(times, 2) if asked else times)
	var mate := pal(n)
	var pool: Array = SAY[kind].filter(func(x): return mate != "" or not str(x).contains("{pal}"))
	var h: float = g.routines.hour()
	var day := "Morning" if Routines.within(h, 4.0, 12.0) else ("Afternoon" if h >= 12.0 and h < 18.0 else "Evening")
	return str(pool[(absi(hash(id_of(n))) % 7 + times) % pool.size()]).format({"me": called(n), "pal": mate, "day": day})

# -------------------------------------------------------- what you did last time

func last_of(id: String) -> int:
	return int(g.routines.last().get(id, -1))

func bought(k: Dictionary, credits: float):
	var big: bool = Shopkeep.tier(credits) >= 3
	note(k, BIG if big or (k.get("bought", false) and last_of(id_of(k)) == BIG) else BOUGHT)

func looked(k: Dictionary):
	note(k, LOOKED)

func note(k: Dictionary, what: int):
	if Shopkeep.shop_of(k) in ["", "law"]:
		return                       # a fine is nothing to be thanked for
	g.routines.remember(id_of(k), what)
