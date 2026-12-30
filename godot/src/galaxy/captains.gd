extends RefCounted
## Two hundred captains who live in the galaxy (g.captains, store "captains").
##
## Each has a name, a face, a ship, a home station, a trade and a timetable, the
## same in every game: cast() rolls them from their number, and where they are
## is worked out from the play clock (at()), so nothing about them is saved until
## you have met. In the system you are in, whoever the timetable puts in space
## flies there as an ordinary traffic agent (flight/traffic.gd) with the extra
## key "captain"; whoever is docked has their ship in the hangar
## (hangar.gd call_in()) and is about the station: eating, going round the shops,
## watching (doing(); stations/regulars.gd plays it). What the locals put on
## (events()) draws some of them off their route (_event_for()).
##
## They remember what you do. A record (rec()) keeps how they feel about you
## (-3 to 3) and your last deeds; hail() turns that into what they say. Shot
## down, a captain nearly always gets out in an escape pod (pods(), the same
## record roles.gd and crew.gd use, drawn by art/finds_fx.gd): fly up to it
## slowly and they come aboard, to be set down at any station, or sold at the
## outlaw port. They come back later in another ship. Now and then one dies, and
## a newcomer takes over the route (`gen`).
##
## Any of them will join your crew for a price (ui/captain_ui.gd), unless they
## hate you. A crew member with the key "captain" is that captain, and off the
## timetable for as long as they are yours (hired()). One who likes you also
## flies as your wingman (merc.gd join_wing()).
##
## Store: {met: {number: rec}, pods: [pod], saved, sold}. A rec is {feel, met,
## deeds: [[key, play time]], gen, out (back from this play time), ships (lost),
## seen (planet), drink, sure (they know you)}.

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")

const COUNT := 200
const COL := Color("#8fd8ff")
const GOOD := Color("#8fe07a")
const BAD := Color("#ff8a7a")
## Their trade: how many in twenty, the ships they fly, the traffic role.
const JOBS := {
	"hauler": {"name": "Hauler", "n": 7, "role": "hauler", "ships": ["mule", "packhorse", "stevedore", "bullock", "percheron", "arbour", "dray"]},
	"miner": {"name": "Miner", "n": 4, "role": "miner", "ships": ["cutter", "prospector", "badger", "quarryman", "lodestar", "mattock"]},
	"courier": {"name": "Courier", "n": 5, "role": "courier", "ships": ["sparrow", "swift", "drover", "nomad", "halyard", "cuttle", "cantor"]},
	"salvager": {"name": "Salvager", "n": 2, "role": "salvager", "ships": ["barnacle", "scrapjaw", "trawler", "limpet"]},
	"smuggler": {"name": "Smuggler", "n": 2, "role": "bandit", "ships": ["ghostrunner", "turbot"]},
}
const SHIP_A := ["Patient", "Pale", "Second", "Northern", "Quiet", "Silver", "Winter", "Honest", "Early", "Sable", "Copper", "Distant", "Amber", "Steady", "Little", "Morning", "Evening", "Salt", "Lucky", "Red"]
const SHIP_B := ["Wren", "Lantern", "Harbour", "Promise", "Heron", "Tide", "Orchard", "Compass", "Anchor", "Letter", "Kestrel", "Bell", "Meadow", "Fortune", "Fox", "Horizon", "Ember", "Sparrow", "Voyage", "Candle"]

const DOCK_T := Vector2(300.0, 640.0)    # s of play docked at each end
const FLY_T := 75.0              # s from the hangar to the jump, or from the jump to the hangar
const WORK_T := Vector2(200.0, 320.0)    # a miner's or salvager's trip to the belt
const NEAR_HOPS := 2
const MAX_FLYING := 3            # captains flying near you at once, on top of the stations' fleets
const FOREVER := 1.0e9
const HAIL_R := 620.0            # they call you up from this close
const HAIL_GAP := 200.0          # s between two such calls
const DEATH := 0.05
const POD_AIR := 600.0
const POD_SEEN := 1600.0         # you were this close: they saw you fly on
const BACK := 1500.0             # s of play until they have another ship
const BACK_SOLD := 3600.0
const FRIEND := 2                # feel from which they are a friend
const THANKS_MIN := 2.0          # payscale minutes for a captain set down safely
const SOLD_MIN := 6.0            # and for one sold
const FRIEND_PAY := 1.25
const KEEP := 4                  # deeds remembered
## What you did -> how they feel about it.
const DEEDS := {"rescued": 2, "saved": 2, "job": 1, "drink": 1, "you": 1, "robbed": -2, "shot": -3, "left": -1, "sold": -3}
const FEEL := ["Wants you dead", "Hates you", "Doesn't trust you", "Knows you", "Likes you", "Friend", "Good friend"]
const DEED_TEXT := {"rescued": "You picked up their pod", "saved": "You saved their ship", "job": "You did a job for them", "drink": "You bought them a drink", "you": "They picked you up",
	"robbed": "You robbed them", "shot": "You shot them down", "left": "You left them drifting", "sold": "You sold them"}

## {me} their first name, {ship} their ship, {to} where they are bound.
const SAY := {
	"new": ["Captain {me}, the {ship}. Don't think we've met.", "Hello. {me}, off the {ship}. I'm in and out of here all the time.", "You fly your own ship? Same. {me}. Mine's the {ship}."],
	"known": ["Hello again. The {ship}'s still holding together.", "Oh, it's you. Busy out there?", "Back again? So am I. Always am."],
	"friend": ["There you are! Sit down.", "Good to see you in one piece.", "I was hoping you'd turn up."],
	"wary": ["I'd rather drink alone, thanks.", "I know who you are.", "Keep your distance, will you?"],
	"rescued": ["You pulled me out of that pod. I don't forget that.", "I had an hour of air and nobody coming. Then you came."],
	"saved": ["Those pirates had us. You didn't have to stop, and you did.", "The {ship} only flies because you turned up that day."],
	"job": ["That job you did for me went down very well.", "Good work, that last one. I tell people about you."],
	"drink": ["Next one's on me.", "You still owe me nothing. I owe you a drink."],
	"you": ["Look who I found drifting. All dried off?", "Try to stay inside your ship this time."],
	"robbed": ["You emptied my hold. I had to sell my watch for fuel.", "Come for the rest of my cargo, have you?"],
	"shot": ["You shot my ship out from under me. I loved that ship.", "You've got some nerve, talking to me."],
	"shot_rescued": ["You shot me down and then you fished me out. I still don't know what to say to you."],
	"left": ["I watched your lights go past my pod. You saw me.", "Four hours I drifted, after you flew by."],
	"sold": ["You sold me. Like a crate of parts.", "Do you know what it costs to buy yourself back?"],
}
## Over the radio, as you pass.
const RADIO := {
	"new": ["{ship} here. Clear skies to you.", "This is the {ship}. Coming past on your side.", "{ship} to the ship alongside: nice hull."],
	"known": ["{ship} here. Thought that was you.", "Hello again from the {ship}. Bound for {to}."],
	"friend": ["{ship} here! Good to see your lights.", "Hey, it's {me}. Find me at the bar some time, I may have work for you.", "{me} here. If you need anything out here, shout."],
	"wary": ["This is the {ship}. I see you there.", "{ship} here. Just keep flying."],
	"rescued": ["It's {me}, on the {ship}. Still breathing, thanks to you."],
	"saved": ["{ship} here. Still flying, thanks to you."],
	"robbed": ["Not you again. There's nothing in this hold worth your time."],
	"shot": ["I know that ship. Stay away from me."],
	"shot_rescued": ["You again. Well. At least you came back for me."],
	"left": ["{ship} here. Going to fly past this time too?"],
	"sold": ["I paid to get free. Come near me again and I'll scream for the patrol."],
}
const TRADE := {
	"hauler": ["Freight doesn't fly itself. Not yet, anyway.", "Full hold out, half a hold home. That's the trade."],
	"miner": ["Good rock out there if you know which side of the belt to start.", "My hands still shake from the drill. You get used to it."],
	"courier": ["It's always urgent. Then nobody's there to sign for it.", "I can tell you the quickest way to anywhere two jumps out."],
	"salvager": ["Everything out there belonged to somebody. I try to remember that.", "You'd be amazed what people leave drifting."],
	"smuggler": ["Me? I move things. Quietly.", "I've never been scanned twice by the same patrol."],
}

## What they do ashore between landing and leaving, in this order or the other
## way round, and what they say about it. An event comes before all of it.
const DAY := ["eat", "shop", "watch"]
const DOING := {"eat": "Having something to eat", "shop": "Looking round the shops", "watch": "Watching the station go by",
	"song": "Here for Song Night", "bloom": "Here for The Bloom", "cup": "Here for the Broadside cup", "play": "At the tables"}
const SAY_DAY := {
	"eat": ["Two days of ration bars. You have no idea how good this is.", "I plan my whole route round where the food is.", "Always eat before you fly. Then you only have to worry about the flying."],
	"shop": ["I said I'd only look.", "Everything's cheaper two jumps from here. It always is.", "I need one coupling. I've been here an hour.", "Saving up. The Perihelion had the last of it."],
	"watch": ["I like to watch a place go about its day. Then I go.", "You hear more news standing here than on any channel."],
	"song": ["I came all this way for Song Night. I can't sing. I sing anyway.", "Turned down a good load to be here. Listen to that. Worth it."],
	"bloom": ["They let me water it. Me! I've killed every plant I ever owned.", "I flew in just to see it open. I'll be late everywhere this week."],
	"cup": ["I've got money on the quiet one at the end.", "I play a bit myself. Not like that, though."],
	"play": ["I only came in for a drink. That was this morning.", "I'm up. I think I'm up. Don't ask me to count it.", "One more hand and I go. I have a hold full of fruit out there."],
}
const EVENT_GO := 4              # one captain in this many goes to an event within NEAR_HOPS of home
const EVENT_STAY := 0.4          # for this much of the time it is on
## Asked to join your crew by somebody they hate.
const HATE := -2                 # feel up to which they never will
const NO_CREW := {
	"robbed": "Work for you? You emptied my hold. No. Not for any money.",
	"shot": "You shot my ship down, and now you want me on yours? No.",
	"left": "You left me drifting. I'm not getting on a ship with you.",
	"sold": "You sold me. You'd do it again. No.",
	"": "No. Not on your ship. You know why.",
}

var g
var store_key := "captains"
var rng := RandomNumberGenerator.new()   # chances only; who they are never comes from it
var homes: Array = []            # the stations captains live at: [planet]
var people := {}                 # "number:gen" -> who they are (cast())
var tables := {}                 # "number:gen" -> [[legs], how long the round takes]
var by_port := {}                # planet -> numbers of those whose round passes it
var made_for = null              # the game state the rounds were worked out for
var skip := {}                   # number -> the last leg (serial) they are not around for: used up, or left early
var tick := 0.0
var hail_t := 30.0
var hailed := {}                 # number -> serial they called you up on
var asked := false               # a captive was offered for on this visit to the outlaw port

func _init(game):
	g = game
	rng.seed = 90210

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"met": {}, "pods": [], "saved": 0, "sold": 0}

func st() -> Dictionary:
	return g.stores.section(self)

func has(i: int) -> bool:
	return st().met.has(str(i))

## Their record, made when there is something to remember.
func rec(i: int) -> Dictionary:
	var m: Dictionary = st().met
	if not m.has(str(i)):
		m[str(i)] = {"feel": 0, "met": 0, "deeds": [], "gen": 0, "out": 0.0, "ships": 0, "seen": -1, "drink": -FOREVER}
	return m[str(i)]

func _peek(i: int, k: String, d):
	return st().met[str(i)].get(k, d) if has(i) else d

func feel(i: int) -> int:
	return int(_peek(i, "feel", 0))

func now() -> float:
	return float(g.S.get("play_time", 0.0))

## Lost their ship, or being held: not on the timetable.
func out(i: int) -> bool:
	return float(_peek(i, "out", 0.0)) > now() or not pod_of(i).is_empty() or hired(i) or g.merc.in_wing(i)

## They are one of your crew.
func hired(i: int) -> bool:
	return has(i) and g.crew.list().any(func(c): return int(c.get("captain", -1)) == i)

## Captain i as somebody to hire (onfoot/crew.gd haggle).
func hand(i: int) -> Dictionary:
	return (who(i).who as Dictionary).merged({"captain": i}, true)

## Why they won't join you, "" when they would.
func refusal(i: int) -> String:
	return str(NO_CREW.get(_grudge(i), NO_CREW[""])) if feel(i) <= HATE else ""

## What it does to their price: a friend asks less, somebody wary more.
func ask_k(i: int) -> float:
	return 1.0 - 0.1 * feel(i) if feel(i) >= 0 else 1.35

## You let them go: they look for a ship, and then fly their round again.
func let_go(i: int):
	rec(i).out = now() + BACK

# -------------------------------------------------------------- who they are

func _make():
	var tf = g.traffic
	if not is_same(tf.built_for, g.S) or tf.stations.is_empty():
		tf.build()
	if is_same(made_for, g.S):
		return
	if made_for != null:
		skip.clear()
		hailed.clear()
	made_for = g.S
	homes.clear()
	people.clear()
	tables.clear()
	by_port.clear()
	for si in range(g.db.systems.size()):
		var wi: int = tf.station_in(si)
		if wi >= 0:
			homes.append(wi)
	if homes.is_empty():
		return
	for i in range(COUNT):
		_cast(i, 0)
	for i in range(COUNT):
		for lg in table(i)[0]:
			if not by_port.has(int(lg.wi)):
				by_port[int(lg.wi)] = []
			if not by_port[int(lg.wi)].has(i):
				by_port[int(lg.wi)].append(i)

static func _trade(r: RandomNumberGenerator) -> String:
	var x := r.randi() % 20
	for k in JOBS:
		x -= int(JOBS[k].n)
		if x < 0:
			return k
	return "hauler"

## Captain i: {i, gen, name, trade, home (planet), ship (its name), hull (key),
## who (a crew_gen.gd person, for crew_look.gd)}.
func who(i: int) -> Dictionary:
	_make()
	var gen := int(_peek(i, "gen", 0))
	var lost := int(_peek(i, "ships", 0))
	var c := _cast(i, gen)
	if lost > 0:
		c = c.duplicate()
		var ships: Array = JOBS[c.trade].ships
		c.hull = ships[(ships.find(c.hull) + lost) % ships.size()]
	return c

func _cast(i: int, gen: int) -> Dictionary:
	var key := "%d:%d" % [i, gen]
	if people.has(key):
		return people[key]
	var r := Gen.rng_of("captain:" + key)
	var home: int = homes[i % homes.size()]
	var mix: Dictionary = Neighbours.mix(g, g.db.system_of(home))
	var x := r.randf()
	var o := maxf(0.05, float(mix.get("oruun", 0.0)))
	var kind := "oruun" if x < o else ("thessil" if x < o + maxf(0.04, float(mix.get("thessil", 0.0))) else "human")
	var them := Gen.roll("captain:" + key, 1, [kind])
	# nobody shares a name with the first two hundred
	for n in range(40):
		if not people.values().any(func(p): return int(p.gen) == 0 and p.name == them.name):
			break
		them.name = Gen.name_for(kind, r)
	var trade := _trade(r)
	var b := (i * 7 + gen * 31) % (SHIP_A.size() * SHIP_B.size())
	people[key] = {"i": i, "gen": gen, "name": str(them.name), "trade": trade, "home": home, "who": them,
		"ship": "%s %s" % [SHIP_A[b % SHIP_A.size()], SHIP_B[(b / SHIP_A.size() + b) % SHIP_B.size()]],
		"hull": str(Gen.pick(JOBS[trade].ships, r))}
	return people[key]

func model(i: int) -> String:
	return "vx_ship_" + str(who(i).hull)

func first(i: int) -> String:
	return str(who(i).name).get_slice(" ", 0)

func title(i: int) -> String:
	var c := who(i)
	return "%s out of %s" % [str(JOBS[c.trade].name), g.traffic.station_label(int(c.home))]

func by_name(n: String) -> int:
	for c in people.values():
		if str(c.name) == n and int(c.gen) == int(_peek(int(c.i), "gen", 0)):
			return int(c.i)
	return -1

# --------------------------------------------------------------- timetable

## The round captain i flies, over and over: [legs, seconds]. A leg is {k, wi,
## dur, to}: dock; out (flying from wi to its jump); jump; in (from the jump to
## wi); work (out to the belt at wi and back).
func table(i: int) -> Array:
	var c := _cast(i, int(_peek(i, "gen", 0)))
	var key := "%d:%d" % [i, int(c.gen)]
	if tables.has(key):
		return tables[key]
	var r := Gen.rng_of("round:" + key)
	var home := int(c.home)
	var tf = g.traffic
	var near: Array = homes.filter(func(wi):
		var h: int = tf.lane_hops(g.db.system_of(home), g.db.system_of(wi))
		return wi != home and h >= 1 and h <= NEAR_HOPS)
	var legs: Array = []
	var belt: bool = c.trade in ["miner", "salvager"]
	for n in range(2):
		legs.append({"k": "dock", "wi": home, "dur": r.randf_range(DOCK_T.x, DOCK_T.y)})
		if near.is_empty() or (belt and n == 0):
			legs.append({"k": "work", "wi": home, "dur": r.randf_range(WORK_T.x, WORK_T.y)})
			continue
		var to: int = near[r.randi() % near.size()]
		var jump: float = tf.HOP_T * tf.lane_hops(g.db.system_of(home), g.db.system_of(to)) + 25.0
		legs.append_array([{"k": "out", "wi": home, "to": to, "dur": FLY_T}, {"k": "jump", "wi": to, "to": to, "dur": jump}, {"k": "in", "wi": to, "to": home, "dur": FLY_T},
			{"k": "dock", "wi": to, "dur": r.randf_range(DOCK_T.x, DOCK_T.y)},
			{"k": "out", "wi": to, "to": home, "dur": FLY_T}, {"k": "jump", "wi": home, "to": home, "dur": jump}, {"k": "in", "wi": home, "to": to, "dur": FLY_T}])
	var all := 0.0
	for lg in legs:
		all += float(lg.dur)
	tables[key] = [legs, all, r.randf() * all]
	return tables[key]

## Where the clock puts them: their leg, with `t` seconds into it, `serial` (its
## number since the game began) and `next` (the leg after it).
func at(i: int, time := -1.0) -> Dictionary:
	_make()
	var tb := table(i)
	var t: float = now() if time < 0.0 else time
	var ev := _event_for(i, t)
	t += float(tb[2])
	var round_ := int(t / float(tb[1]))
	t -= round_ * float(tb[1])
	var legs: Array = tb[0]
	for n in range(legs.size()):
		if t < float(legs[n].dur) or n == legs.size() - 1:
			return (legs[n] as Dictionary).merged({"t": t, "serial": round_ * legs.size() + n, "next": legs[(n + 1) % legs.size()]}).merged(ev, true)
		t -= float(legs[n].dur)
	return {}

## What the locals are putting on at a station now: [{kind (of DOING), wi, t0, t1}].
func events() -> Array:
	var l: Array = []
	for e in [[g.festivals, ""], [g.broadside.cup, "cup"]]:
		if e[0].phase() == "on":
			var c: Dictionary = e[0].cur()
			l.append({"kind": str(e[1]) if e[1] != "" else str(c.kind), "wi": g.universe.station_planet(int(c.si)), "t0": float(c.t0), "t1": float(c.t1)})
	return l

func _goes(i: int, e: Dictionary) -> bool:
	if posmod(hash([i, e.kind, int(e.t0)]), EVENT_GO) != 0:
		return false
	var h: int = g.traffic.lane_hops(g.db.system_of(int(_cast(i, int(_peek(i, "gen", 0))).home)), g.db.system_of(int(e.wi)))
	return h >= 0 and h <= NEAR_HOPS

## The part of their leg an event changes, {} when they aren't at one at `t`.
func _event_for(i: int, t: float) -> Dictionary:
	if g.casino.space.wi() >= 0 and g.casino.night.invited(t).has(i):      # all day at the casino, which is off that station
		var c: Dictionary = g.casino.night.event(t)
		return {"k": "dock", "wi": int(c.wi), "t": t - float(c.t0), "dur": float(c.t1) - float(c.t0), "event": c.kind}
	for e in events():
		var all := float(e.t1) - float(e.t0)
		var from := float(e.t0) + all * (1.0 - EVENT_STAY) * posmod(hash([e.kind, i]), 100) / 100.0
		if t >= from and t < from + all * EVENT_STAY and _goes(i, e):
			return {"k": "dock", "wi": int(e.wi), "t": t - from, "dur": all * EVENT_STAY, "event": e.kind}
	return {}

## What they are busy with while docked: a key of DOING.
func doing(i: int) -> String:
	var a := at(i)
	if a.has("event"):
		return str(a.event)
	var n := clampi(int(3.0 * float(a.t) / float(a.dur)), 0, 2)
	return DAY[n if i % 2 == 0 else [1, 0, 2][n]]

## They are about: alive, free, and not already gone from where the clock has them.
func about(i: int, a: Dictionary) -> bool:
	return not out(i) and int(a.serial) > int(skip.get(i, -1))

## Whose round passes planet wi, or who comes for what is on there.
func round_of(wi: int) -> Array:
	_make()
	var l: Array = by_port.get(wi, [])
	for e in events():
		if int(e.wi) == wi:
			l = l + range(COUNT).filter(func(i): return not l.has(i) and _goes(i, e))
	return l

## The captains docked at wi now, friends first.
func docked_at(wi: int) -> Array:
	var l: Array = round_of(wi).filter(func(i):
		var a := at(i)
		return str(a.k) == "dock" and int(a.wi) == wi and str(a.get("event", "")) != "play" and about(i, a))
	l.sort_custom(func(a, b): return feel(a) > feel(b) or (feel(a) == feel(b) and a < b))
	return l

func whereabouts(i: int) -> String:
	if not pod_of(i).is_empty():
		return "Aboard your ship" if bool(pod_of(i).aboard) else "Adrift in an escape pod"
	if hired(i):
		return "In your crew"
	if g.merc.in_wing(i):
		return "Flying with you"
	if out(i):
		return "Looking for another ship" if last(i) != "sold" else "Not seen since"
	if feel(i) < FRIEND:
		var wi := int(_peek(i, "seen", -1))
		return "Last seen at %s" % g.traffic.station_label(wi) if wi >= 0 else "Whereabouts unknown"
	var a := at(i)
	match str(a.k):
		"dock":
			return "%s, at %s for %d min more" % [DOING[doing(i)], g.traffic.station_label(int(a.wi)) if doing(i) != "play" else g.casino.space.NAME, ceili((float(a.dur) - float(a.t)) / 60.0)]
		"work":
			return "Out at the belt off %s" % str(g.db.planets[int(a.wi)].name)
		"in":
			return "Coming in to %s" % g.traffic.station_label(int(a.wi))
	return "On the way to %s" % g.traffic.station_label(int(a.to))

# -------------------------------------------------------------------- memory

func last(i: int) -> String:
	var d: Array = _peek(i, "deeds", [])
	return str(d.back()[0]) if not d.is_empty() else ""

## You did something to captain i that they will remember (a key of DEEDS).
func deed(i: int, what: String):
	var r := rec(i)
	r.met = maxi(1, int(r.met))
	r.feel = clampi(int(r.feel) + int(DEEDS[what]), -3, 3)
	r.deeds.append([what, now()])
	while r.deeds.size() > KEEP:
		r.deeds.pop_front()
	r.seen = int(g.S.current)

## You came across them. How often that makes.
func meet(i: int) -> int:
	var r := rec(i)
	r.met = int(r.met) + 1
	r.seen = int(g.S.current)
	return int(r.met)

func saved_you(i: int):
	deed(i, "you")

func mood(i: int) -> String:
	return FEEL[feel(i) + 3]

func mood_col(i: int) -> Color:
	return GOOD if feel(i) > 0 else (BAD if feel(i) < 0 else COL)

## The last thing they hold against you, "" for nothing.
func _grudge(i: int) -> String:
	var l: Array = (_peek(i, "deeds", []) as Array).filter(func(d): return int(DEEDS[str(d[0])]) < 0)
	return str(l.back()[0]) if not l.is_empty() else ""

## Which of the lines fit: what you last did to them, or how they feel.
func _topic(i: int, pool: Dictionary, fresh: bool) -> String:
	var l := last(i)
	if l == "rescued" and feel(i) < 0 and (rec(i).deeds as Array).any(func(d): return str(d[0]) == "shot"):
		return "shot_rescued"
	if int(_peek(i, "met", 0)) <= (1 if fresh else 0):
		return "new" if l == "" else l
	if feel(i) < 0:
		l = _grudge(i)
		return l if pool.has(l) else "wary"
	if pool.has(l) and int(_peek(i, "met", 0)) % 2 == 0:
		return l
	return "friend" if feel(i) >= FRIEND else "known"

func _fill(i: int, line: String) -> String:
	var a := at(i)
	return line.format({"me": first(i), "ship": who(i).ship, "to": g.traffic.station_label(int(a.get("to", a.wi)))})

## What they say when you come up to them, met: this visit counted already.
func hail(i: int) -> String:
	var l: Array = SAY[_topic(i, SAY, true)]
	return _fill(i, str(l[int(_peek(i, "met", 0)) % l.size()]))

func radio(i: int) -> String:
	var l: Array = RADIO[_topic(i, RADIO, false)]
	return _fill(i, str(l[(int(_peek(i, "met", 0)) + i) % l.size()]))

## Something about their life, for a chat ashore: first what they are up to
## (`does`, a key of DOING, when you can see it).
func chat(i: int, n: int, does := "") -> String:
	if feel(i) < 0:
		return _fill(i, str(SAY.wary[n % SAY.wary.size()]))
	var c := who(i)
	var a := at(i)
	if n == 0 and str(a.k) == "dock":
		var day: Array = SAY_DAY[does if does != "" else doing(i)]
		return str(day[(i + int(_peek(i, "met", 0))) % day.size()])
	var pool: Array = (TRADE[c.trade] as Array).duplicate()
	for k in c.who.traits:
		pool.append_array(Gen.TRAITS[k].lines)
	if str(a.k) == "dock":
		var nx: Dictionary = a.next
		pool.append("I'm off to the belt in about %d minutes." % ceili((float(a.dur) - float(a.t)) / 60.0) if str(nx.k) == "work"
			else "I leave for %s in about %d minutes." % [g.traffic.station_label(int(nx.get("to", nx.wi))), ceili((float(a.dur) - float(a.t)) / 60.0)])
	return _fill(i, str(pool[(n + i) % pool.size()]))

func say(i: int, text: String, foe := false):
	g.comms.say(str(who(i).name), str(who(i).ship).to_upper(), text, BAD if foe or feel(i) < 0 else COL, foe)

# --------------------------------------------------------------------- space

## Captains' ships in the traffic now: their agents.
func flying() -> Array:
	return g.traffic.agents.filter(func(a): return a.has("captain"))

func agent(i: int) -> Dictionary:
	for a in g.traffic.agents:
		if int(a.get("captain", -1)) == i:
			return a
	return {}

## Put captain i in space for their leg `a`, as far along it as the clock has them.
func fly(i: int, a: Dictionary) -> Dictionary:
	var tf = g.traffic
	var c := who(i)
	var wi := int(a.wi)
	var si: int = g.db.system_of(wi)
	var role := str(JOBS[c.trade].role)
	var dice = tf.rng             # its own dice, so the stations' fleets stay as they were
	tf.rng = rng
	var s: Dictionary = tf.make("visitor", tf.st_by_wi.get(wi, {"wi": wi, "si": si, "cul": tf.culture_of(si), "main": false}), model(i))
	s.role = role
	s.fac = tf.faction_for(role, tf.culture_of(si))
	s.home = int(c.home)
	s.call = str(c.ship)
	s["tag"] = "Captain %s" % str(c.name) if has(i) else str(JOBS[c.trade].name)
	s["captain"] = i
	s["serial"] = int(a.serial)
	var out_: Array = [{"k": "lane_out", "wi": wi}]
	var in_: Array = [{"k": "hold", "wi": wi}, {"k": "lane_in", "wi": wi}, {"k": "dock", "wi": wi, "dur": FOREVER}]
	var what: String = {"smuggler": "contraband", "salvager": "salvage", "courier": "passengers"}.get(c.trade, "goods")
	match str(a.k):
		"out":
			s.plan = out_ + [{"k": "fly", "wi": wi, "pts": tf.exit_pts(wi, int(a.to)), "spd": tf.CRUISE, "flash_out": true}, {"k": "jump", "from": wi, "to": int(a.to), "dur": FOREVER}]
			tf.load_cargo(s, what)
			s.task = "Bound for " + tf.station_label(int(a.to))
		"in":
			s.plan = [{"k": "fly", "wi": wi, "pts": tf.arrive_pts(wi, int(a.to)), "spd": tf.CRUISE, "flash_in": true}] + in_
			tf.load_cargo(s, what)
			s.task = "Coming in to " + tf.station_label(wi)
		_:
			var spot: Vector2 = tf.belt_spot(wi)
			s.plan = out_ + [{"k": "fly", "wi": wi, "pts": tf.depart_pts(wi, spot), "spd": tf.CRUISE},
				{"k": "work", "wi": wi, "c": spot, "dur": maxf(20.0, float(a.dur) - FLY_T), "face": rng.randf() * TAU, "salvage" if c.trade == "salvager" else "mine": true},
				{"k": "fly", "wi": wi, "pts": [spot, tf.hold_c(wi)], "spd": tf.CRUISE}] + in_
			s.task = "Working the belt"
	tf.next_leg(s)
	# already on the way when you got here
	var age := float(a.t)
	while age > 3.0 and str(s.leg.k) != "dock" and str(s.leg.k) != "jump":
		if str(s.leg.k) == "hold" or age < float(s.leg.dur):
			s.leg.t = minf(age, float(s.leg.get("dur", age)))
			break
		age -= float(s.leg.dur)
		s.leg.t = float(s.leg.dur)
		if tf.lane_out.get(wi, -1) == int(s.id):
			tf.lane_out.erase(wi)
		if s.leg.has("mine") or s.leg.has("salvage"):
			tf.load_cargo(s, what)
		tf.next_leg(s)
	tf.rng = dice
	return s

func _done(a: Dictionary, cur: int) -> bool:
	var lg: Dictionary = a.leg
	return str(lg.k) == "jump" or (str(lg.k) == "dock" and a.plan.is_empty()) or int(lg.get("wi", cur)) != cur

## Somebody who stopped for you (their leg "engaged", with no plan left) flies
## off and jumps afterwards, from where they were last: `at` on their agent,
## which whoever draws them meanwhile (flight/escape_pod.gd) may move.
func _stopped(a: Dictionary, cur: int):
	var p = g.traffic.where(a)[0]
	if p != null:
		a["at"] = p
	if str(a.leg.k) != "engaged" or not a.has("at") or not (a.plan.is_empty() or a.has("off_to")):
		return
	var to: int = homes[0] if homes[0] != cur else homes[1]
	var far: Vector2 = g.traffic.exit_pts(cur, to).back()
	a["off_to"] = to              # made again each time, as `at` may have moved
	a.plan = [{"k": "fly", "wi": cur, "pts": [a.at, (a.at as Vector2).lerp(far, 0.5), far], "spd": g.traffic.CRUISE, "flash_out": true}, {"k": "jump", "from": cur, "to": to, "dur": FOREVER}]

func step(dt: float, docked: bool):
	tick += dt
	if tick < 0.5:
		return
	var d := tick
	tick = 0.0
	_pods(d, docked)
	if docked:
		return
	asked = false
	_make()
	var cur := int(g.S.current)
	for a in flying():
		if _done(a, cur):
			skip[int(a.captain)] = maxi(int(skip.get(int(a.captain), -1)), int(a.get("serial", -1)))
			g.traffic.remove(a)
		else:
			_stopped(a, cur)
	if g.guided.active():
		return
	hail_t -= d
	var up := flying()
	_call_up(up)
	if up.size() >= MAX_FLYING:
		return
	for i in round_of(cur):
		var a := at(i)
		if str(a.k) in ["out", "in", "work"] and int(a.wi) == cur and about(i, a) and not up.any(func(x): return int(x.captain) == i) and float(a.dur) - float(a.t) > 12.0:
			fly(i, a)
			return

## Somebody passing says something, now and then: the ones you know first.
func _call_up(up: Array):
	if hail_t > 0.0 or g.combat.flag_down() or g.pilot.engaged():
		return
	for a in up:
		var i := int(a.captain)
		var p = g.traffic.where(a)[0]
		if p == null or int(hailed.get(i, -1)) == int(a.get("serial", 0)) or (g.S.player as Vector2).distance_to(p) > HAIL_R * (1.0 if has(i) else 0.6):
			continue
		hailed[i] = int(a.get("serial", 0))
		hail_t = HAIL_GAP
		say(i, radio(i))
		if has(i):
			meet(i)
		return

## A captain flying within r of p who would stop for you: {i, name, call, model,
## p, feel, id (their agent)}, or {}. Friends first, never one you wronged.
func friend_near(p: Vector2, r := 6000.0) -> Dictionary:
	return _near(p, r, true)

## One you wronged.
func foe_near(p: Vector2, r := 6000.0) -> Dictionary:
	return _near(p, r, false)

func _near(p: Vector2, r: float, kind: bool) -> Dictionary:
	var best := {}
	var bd := INF
	for a in flying():
		var i := int(a.captain)
		var q = g.traffic.where(a)[0]
		if q == null or int(a.leg.get("wi", -1)) != int(g.S.current) or (feel(i) >= 0) != kind:
			continue
		var d := (q as Vector2).distance_to(p)
		var score := d - absi(feel(i)) * r
		if d <= r and score < bd:
			bd = score
			best = {"i": i, "name": who(i).name, "call": who(i).ship, "model": str(a.model), "p": q, "feel": feel(i), "id": int(a.id)}
	return best

## Their ship has left the hangar you are in, ahead of the timetable.
func left_dock(i: int):
	var a := at(i)
	skip[i] = int(a.serial) + (1 if str(a.k) == "dock" else 0)

# -------------------------------------------------------------- what you do

## traffic.gd ambush(): their ship is a combat ship now.
func attacked(i: int, o: Dictionary):
	o["captain"] = i
	skip[i] = maxi(int(skip.get(i, -1)), int(at(i).serial))
	if not o.get("outlaw", false):
		say(i, "It's you! After everything?" if feel(i) >= FRIEND else "Hold your fire! It's only cargo!", true)

## merc.gd board(): you cracked their hold.
func robbed(i: int):
	if last(i) != "robbed" or now() - float(rec(i).deeds.back()[1]) > 60.0:
		deed(i, "robbed")
		say(i, "Take it, then. I'll remember your ship.", true)

## combat.gd destroy(): their ship is gone. They get out, nearly always.
func shot_down(wi: int, s: Dictionary):
	var i := int(s.captain)
	g.merc.wing_lost(i)
	if not pod_of(i).is_empty():
		return
	var r := rec(i)
	if s.get("by_player", false):
		deed(i, "shot")
	r.ships = int(r.ships) + 1
	r.out = now() + BACK
	if rng.randf() < DEATH and feel(i) < FRIEND:
		_dies(i)
		return
	eject(i, wi, s.p)
	g.notify("%s got out in an escape pod" % str(who(i).name), COL)

## A newcomer takes over the route, in time.
func _dies(i: int):
	g.notify("%s of the %s is dead" % [str(who(i).name), str(who(i).ship)], BAD)
	var gen := int(rec(i).gen) + 1
	st().met.erase(str(i))
	rec(i).merge({"gen": gen, "out": now() + BACK}, true)
	made_for = null               # another round: whose passes where has changed

# ---------------------------------------------------------------------- pods

func pods() -> Array:
	return st().pods

func pod_of(i: int) -> Dictionary:
	for p in pods():
		if int(p.i) == i:
			return p
	return {}

func captives() -> Array:
	return pods().filter(func(p): return bool(p.aboard))

func eject(i: int, wi: int, p: Vector2) -> Dictionary:
	var pod := {"id": 700000 + i, "i": i, "wi": wi, "p": p + Vector2.from_angle(rng.randf() * TAU) * 60.0, "pod": true, "aboard": false, "air": POD_AIR, "saw": false}
	pods().append(pod)
	return pod

func _pods(d: float, docked: bool):
	for p in pods().duplicate():
		var i := int(p.i)
		if bool(p.aboard):
			if docked and not at_outlaws():
				set_down(i)
			continue
		var near: float = (g.S.player as Vector2).distance_to(p.p) if int(p.wi) == int(g.S.current) and not docked else INF
		if near < g.roles.PICKUP_R and (g.S.velocity as Vector2).length() < g.roles.PICKUP_SPEED and not g.combat.flag_down():
			p.aboard = true
			g.ffx.taken("vx_sf_pod_on", p.p, g.ffx.pod_angle(p))
			g.notify("%s is aboard. Dock at any station to set them down" % str(who(i).name), GOOD)
			say(i, "You shot me down, and now you pick me up?" if last(i) == "shot" else "Oh, thank you. Thank you. I was counting breaths.")
			continue
		p.saw = bool(p.saw) or near < POD_SEEN
		p.air = float(p.air) - d
		if float(p.air) <= 0.0:
			# somebody else came by, in the end
			pods().erase(p)
			if bool(p.saw):
				deed(i, "left")
				g.notify("Another ship picked up %s. They saw you leave" % str(who(i).name), BAD)

func at_outlaws() -> bool:
	return int(g.S.current) == int(g.universe.outlaw_wi())

func thanks() -> float:
	return g.pay.job_pay(g.pay.flying_rank(), THANKS_MIN)

func price() -> float:
	return g.pay.job_pay(g.pay.flying_rank(), SOLD_MIN)

## You bring a captain home.
func set_down(i: int):
	var p := pod_of(i)
	if p.is_empty():
		return
	pods().erase(p)
	deed(i, "rescued")
	st().saved = int(st().saved) + 1
	g.earn(thanks())
	g.notify("%s is safe: +₢%s, and they won't forget it" % [str(who(i).name), g.fmt(thanks())], GOOD)

func sell(i: int):
	var p := pod_of(i)
	if p.is_empty() or not at_outlaws():
		return
	pods().erase(p)
	deed(i, "sold")
	rec(i).out = now() + BACK_SOLD
	st().sold = int(st().sold) + 1
	g.earn(price())
	g.factions.change("concord", -4.0, "sold somebody at the outlaw port")
	g.notify("You sold %s: +₢%s" % [str(who(i).name), g.fmt(price())], BAD)

## Marks on the map and in flight (ui/mission_marks.gd).
func marks() -> Array:
	return pods().filter(func(p): return not bool(p.aboard)).map(func(p): return ["pod:%d" % int(p.id), "Pick up %s" % str(who(int(p.i)).name), COL, int(p.wi), p.p, str(who(int(p.i)).name).to_upper()])

## Under a pod in flight (art/draw.gd, as crew.gd draw()).
func draw(dr, wi: int):
	for p in pods():
		if bool(p.aboard) or int(p.wi) != wi or not dr.visible(p.p, 60):
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 4.0)
		g.jrings.ring(p.p, g.roles.PICKUP_R, Color(COL, 0.15 + 0.25 * pulse))

# ------------------------------------------------------------- distress calls

## Who is calling for help here (flight/calls.gd): a captain whose round passes
## this planet and who is about, the ones you know first; -1 for nobody.
func caller(wi: int) -> int:
	var l: Array = round_of(wi).filter(func(i): return not out(i) and feel(i) >= 0 and agent(i).is_empty())
	if l.is_empty():
		return -1
	var known: Array = l.filter(func(i): return has(i))
	var pool: Array = known if not known.is_empty() and rng.randf() < 0.5 else l
	return pool[rng.randi() % pool.size()]

## The call is theirs: they are here now, whatever the timetable said.
func on_call(i: int, o: Dictionary):
	skip[i] = int(at(i).serial) + 1
	if not o.is_empty():
		o["captain"] = i
		o.model = model(i)
		o.sc = g.traffic.scale_of(model(i))

# ------------------------------------------------------------- work from them

## A friend's job for you: a contract on your list, paying more. {} when there is none.
func offer(i: int) -> Dictionary:
	for o in g.S.contracts.offers:
		if int(o.get("captain", -1)) == i:
			return o
	if feel(i) < FRIEND:
		return {}
	for n in range(24):
		var o: Dictionary = g.economy.make_contract()
		if o.is_empty() or str(o.get("faction", "")) != "concord" or not str(o.kind) in ["deliver", "extract", "convoy", "freight", "salvage", "prospect"] or g.jobs.locked(o):
			continue
		o.erase("org")
		o["captain"] = i
		o.reward.credits = roundf(float(o.reward.credits) * FRIEND_PAY)
		g.S.contracts.offers.append(o)
		return o
	return {}

func job_done(o: Dictionary):
	deed(int(o.captain), "job")

func drink(i: int, cost: float) -> bool:
	if float(g.S.credits) < cost or now() - float(rec(i).drink) < 1.0:
		return false
	g.S.credits = float(g.S.credits) - cost
	rec(i).drink = now()
	if feel(i) in [0, 1] and last(i) != "drink":
		deed(i, "drink")
	return true

## The ones you know, for the People page: friends first.
func known() -> Array:
	var l: Array = st().met.keys().map(func(k): return int(k)).filter(func(i): return int(rec(i).met) > 0)
	l.sort_custom(func(a, b): return feel(a) > feel(b) or (feel(a) == feel(b) and int(rec(a).met) > int(rec(b).met)))
	return l
