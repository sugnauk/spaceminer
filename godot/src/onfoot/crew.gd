extends RefCounted
## The people who live with you: g.crew, store S.crew.
##
## Who: anyone you can walk up to in a station or a city (crew_gen.gd
## from_npc()), and a couple of people looking for a ship at every station,
## new ones each `DAY` of play, now and then one of the hand-made few. Vharr
## stations have nobody to hire. prompt() finds who you are beside; talking to
## them opens the haggling (ui/crew_ui.gd Haggle), which runs on haggle(),
## offer(), drink() and hire() here.
##
## Where: berths() says how many a ship takes (none on a small one). The first
## that fit and are on duty come aboard whatever ship you fly; the rest are at
## your home base. stations/crew_life.gd walks them about in both places.
##
## What for: each has a job (crew_gen.gd JOBS), done while they are aboard.
## A co-pilot, an engineer and a medic work through companions.gd as_bot() and
## roles.gd; gunners, and whoever else has free hands, take the turrets no bot
## has (hands(), pilot.turret_crew()); the cook and the medic help
## you on foot (perk()), the navigator saves drive fuel (fuel_k()) and the
## quartermaster sells dearer (sale()).
##
## Losing a ship never kills anyone. Everyone aboard gets out in a pod
## (wrecked()) that drifts near the wreck until you fly up to it, or pay for
## a rescue at the desk in any station (book()). They come back hurt, and rest
## at base until they are well. Send somebody out while still hurt and lose
## that ship too, and their pod only holds for HURT_AIR: then they are gone.
##
## State: S.crew {list, next, clock, met: {key: clock until}, hired: {key},
## last}: see store_default().

const PetCrew := preload("res://src/stations/pet_crew.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Circle := preload("res://src/stations/circle.gd")

const MOST := 16                              # people you can have
const BERTHS := {"S": 0, "M": 3, "L": 6, "XL": 10, "X": 10}
const PRICE := [6000.0, 16000.0, 45000.0, 120000.0]      # by rank
const RESCUE := [4000.0, 9000.0, 24000.0, 60000.0]       # and what fetching their pod costs
const RESCUE_TIME := 240.0                    # s until a paid rescue has them home
const HURT := 1200.0                          # s of play until somebody hurt is well
const HURT_AIR := 1500.0                      # s a pod holds somebody who was hurt already
const DAY := 2400.0                           # s of play until other people look for work
const SULK := 900.0                           # s before someone who walked off talks to you again
const LEARN := 3600.0                         # s aboard for the next star
const REACH := 26.0
const DRINK := 45.0
const PATIENCE := 4
const COL := Color("#7fd3e0")
const GOOD := Color("#8fe07a")
const BAD := Color("#ff8a4a")

var g
var store_key := "crew"
var rng := RandomNumberGenerator.new()
var tick := 0.0

func _init(game):
	g = game
	rng.randomize()

func store_default() -> Dictionary:
	return {"list": [], "next": 1, "clock": 0.0, "met": {}, "hired": {}, "lost": 0, "saved": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func list() -> Array:
	return st().list

func by_id(id: int) -> Dictionary:
	for c in list():
		if int(c.id) == id:
			return c
	return {}

# --------------------------------------------------------------- who is where

func hull() -> Dictionary:
	return g.db.hull(int(g.S.hull_id))

func berths(h := {}) -> int:
	return int(BERTHS.get(str((h if not h.is_empty() else hull()).get("cls", "S")), 0))

## Fit to come aboard, if there is a berth.
func ready(c: Dictionary) -> bool:
	return (c.pod as Dictionary).is_empty() and not g.guards.has_pilot(int(c.id)) and (bool(c.ride) or (bool(c.duty) and (float(c.hurt) <= 0.0 or bool(c.fly_hurt))))

## Who is on the ship you fly, in the order of your list. Somebody you have
## just picked up stays aboard whether there is a berth or not.
func aboard() -> Array:
	var room := berths()
	var out: Array = []
	for c in list():
		if ready(c) and (bool(c.ride) or room > 0):
			out.append(c)
			room -= 0 if bool(c.ride) else 1
	return out

func at_base() -> Array:
	var on := aboard()
	return list().filter(func(c): return (c.pod as Dictionary).is_empty() and not g.guards.has_pilot(int(c.id)) and not on.any(func(x): return is_same(x, c)))

func adrift() -> Array:
	return list().filter(func(c): return not (c.pod as Dictionary).is_empty())

## Where somebody is, in a few words.
func where(c: Dictionary) -> String:
	if not (c.pod as Dictionary).is_empty():
		var at: String = str(g.db.planets[int(c.pod.wi)].name)
		if float(c.pod.op) > 0.0:
			return "A rescue crew is fetching them, home in %s" % clock(float(c.pod.op))
		return "In an escape pod off %s" % at + (", and it only holds %s more" % clock(float(c.pod.air)) if float(c.pod.air) > 0.0 else "")
	if g.guards.has_pilot(int(c.id)):
		return g.guards.post_text(int(c.id))
	if aboard().any(func(x): return is_same(x, c)):
		return "Aboard your ship" + (", still hurt" if float(c.hurt) > 0.0 else "")
	if float(c.hurt) > 0.0:
		return "Resting at your base, well in %s" % clock(float(c.hurt) / heal_k(c))
	if not bool(c.duty):
		return "Staying at your base"
	return "At your base: no berth on this ship"

static func clock(s: float) -> String:
	return "%d min" % ceili(s / 60.0) if s >= 60.0 else "%d s" % ceili(s)

# ------------------------------------------------------------------ their work

## The best hand at a job aboard, or {}.
func at(job: String) -> Dictionary:
	var best := {}
	for c in aboard():
		if str(c.job) == job and (best.is_empty() or g.bonds.stars(c) > g.bonds.stars(best)):
			best = c
	return best

func skill(job: String) -> int:
	var c := at(job)
	return 0 if c.is_empty() else g.bonds.stars(c)

## Somebody at the engineer's or the co-pilot's post, as companions.gd knows
## its bots.
func as_bot(job: String) -> Dictionary:
	var c := at({"copilot": "pilot"}.get(job, job))
	return {} if c.is_empty() else {"id": -100 - int(c.id), "name": str(c.name), "chips": g.bonds.stars(c) - 1, "kind": "", "mate": true}

## The gunners aboard: [{id, name, aim}].
func gunners() -> Array:
	return aboard().filter(func(c): return str(c.job) == "gunner").map(func(c): return {"id": int(c.id), "name": str(c.name), "aim": 0.5 + 0.12 * g.bonds.stars(c)})

## Everyone who takes a turret: gunners first, then those with nothing to do in
## a fight, who aim worse. The co-pilot and the engineer have their own post.
func hands() -> Array:
	return gunners() + aboard().filter(func(c): return not str(c.job) in ["gunner", "pilot", "engineer"]).map(func(c): return {"id": int(c.id), "name": str(c.name), "aim": 0.35 + 0.05 * g.bonds.stars(c)})

func perk(stat: String) -> float:
	match stat:
		"need":
			return 0.06 * skill("cook")
		"hp":
			return 0.03 * skill("cook")
		"heal":
			return 0.1 * skill("medic")
	return 0.0

func fuel_k() -> float:
	return 1.0 - 0.07 * skill("navigator")

func sale() -> float:
	return 0.02 * skill("trader")

func does(job: String, k: int) -> String:
	match job:
		"pilot":
			return "Flies while you walk the ship and drops flares at missiles"
		"gunner":
			return "Crews a turret, aim %d%%" % (50 + 12 * k)
		"engineer":
			return "Mends the ship in flight, fires and holes too"
		"medic":
			return "Your injuries heal aboard, health shots heal %d%% more, and hurt crew mend twice as fast" % (10 * k)
		"cook":
			return "Good meals: hunger and thirst come %d%% slower, and %d%% more health on foot" % [6 * k, 3 * k]
		"navigator":
			return "Better courses: %d%% less drive fuel" % (7 * k)
		"trader":
			return "Your ore and goods sell for %d%% more" % (2 * k)
	return ""

func heal_k(c: Dictionary) -> float:
	if g.bonds.deeds.sickbay() and not bool(c.ride):
		return AT_ONCE
	return (2.0 if (c.traits as Array).has("tough") else 1.0) * (2.0 if list().any(func(m): return str(m.job) == "medic" and not is_same(m, c) and (m.pod as Dictionary).is_empty()) else 1.0) * g.bonds.deeds.mend_k()

const AT_ONCE := 1.0e6           # a sickbay at your base (onfoot/crew_deeds.gd)

## What they have to say, a different thing each time.
func line(c: Dictionary) -> String:
	var l: Array = []
	for k in c.traits:
		l.append_array(Gen.TRAITS[k].lines)
	if float(c.hurt) > 0.0:
		l = ["It only hurts when I laugh. So no jokes.", "I'll be right as rain. Give me a day or two."]
	elif int(c.get("saved", 0)) > 0:
		l.append("You came back for me. I don't forget that.")
	l.append_array(g.bonds.home_lines(c))
	l.append_array(CHAT[str(c.job)])
	l.append_array(PetCrew.lines(g, c))
	c["said"] = int(c.get("said", -1)) + 1
	return str(l[int(c.said) % l.size()])

const CHAT := {
	"pilot": ["She pulls a little to the left. I've stopped noticing.", "Give me the stick any time you want a walk."],
	"gunner": ["Turrets are oiled. Just in case.", "Quiet day. I like quiet days."],
	"engineer": ["Hear that hum? That's a happy engine.", "I've patched the patch. It'll hold."],
	"medic": ["Drink some water. I mean it.", "Nobody's bleeding. That's a good day."],
	"cook": ["Stew tonight. Don't ask what's in it.", "Sit down, you look like you skipped lunch."],
	"navigator": ["There's a shorter way. There's always a shorter way.", "I marked a few places on the chart worth a look."],
	"trader": ["Prices are up two systems over. Just saying.", "I know someone who knows someone who needs that ore."],
}

## What two of them say to each other over the table.
const TABLE := [["Whose turn is it to wash up?", "Yours. It's always yours."], ["This is the good coffee.", "I hid it behind the bandages."], ["Did you feel that?", "That's just the hull settling. Probably."],
	["What will you do when you're rich?", "Buy a bigger table."], ["Somebody's in my seat.", "It's got your crumbs on it, I checked."], ["Remember that last station?", "I remember the noodles."],
	["Pass the sugar.", "That's salt.", ], ["How long till we land?", "You asked that five minutes ago."], ["I dreamt of rain.", "I'd give a week's pay for rain."], ["Deal me in.", "You still owe from last time."]]

# ------------------------------------------------------------------ meeting

## A place's own name for the people in it.
func _place(room) -> String:
	if room.get("site") is Dictionary and room.site.has("key"):
		return "site:" + str(room.site.key)
	var o = room.get("opts")
	return "%s:%d" % [str(room.get_script().resource_path).get_file().get_basename(), int(o.get("wi", g.S.current)) if o is Dictionary else int(g.S.current)]

func key_of(room, n: Dictionary) -> String:
	if n.has("mate_key"):
		return str(n.mate_key)
	return "%s:%d" % [_place(room), int(n.get("id", 0))]

## A station's crowd as you walk in: the ones you hired are gone from it, and
## a few in it are looking for a ship.
func settle(room, crowd):
	if g.get("S") == null or crowd == null or str(crowd.guard_model) == str(crowd.VHARR):
		return
	var gone: Array = crowd.npcs.filter(func(n): return st().hired.has(key_of(room, n)))
	for n in gone:
		if not (n.spot as Dictionary).is_empty():
			n.spot.taken = null
		Circle.leave(n)
		crowd.npcs.erase(n)
		for f in crowd.floors:
			f.erase(n)
	var place := _place(room)
	var day := int(float(st().clock) / DAY)
	var hands: Array = crowd.npcs.filter(func(n): return str(n.style) == "human" and str(n.look.helmet) == "" and str(n.bot) == "" and not n.has("regular") and not n.has("post"))
	var r := Gen.rng_of("day:%s:%d" % [place, day])
	var new: Array = []
	for i in range(2 + r.randi() % 2):
		new.append(["%s:%d:%d" % [place, day, i], Gen.roll("%s:%d:%d" % [place, day, i])])
	if r.randf() < 0.22:
		var free: Array = Gen.SPECIAL.keys().filter(func(k): return not st().hired.has("special:" + str(k)))
		if not free.is_empty():
			var k: String = free[r.randi() % free.size()]
			new.append(["special:" + k, Gen.special(k)])
	for e in new:
		if hands.is_empty() or st().hired.has(e[0]):
			continue
		var n: Dictionary = hands.pop_at(r.randi() % hands.size())
		n["mate_key"] = e[0]
		n["mate"] = e[1]

## The person of a crowd's npc, as they would be on your ship.
func person(room, n: Dictionary) -> Dictionary:
	if not n.has("mate"):
		n["mate_met"] = Gen.from_npc(n, key_of(room, n)) if not n.has("mate_met") else n.mate_met
		return n.mate_met
	return n.mate

## Who you are standing beside, for a room with nothing else in reach: null
## while you walk, so crossing a crowd asks nothing. looking: only the ones
## who want a ship.
func beside(room, people: Array, looking := false):
	if bool(room.player.get("moving", false)) or (g.get("guided") != null and g.guided.active()):
		return null
	var best = null
	var bd := REACH
	for n in people:
		if str(n.get("state", "")) == "gone" or bool(n.get("moving", false)) or not str(n.get("model", "folk")) in ["folk", "plate"]:
			continue
		var d: float = (n.p as Vector2).distance_to(room.player.p)
		if d < bd and (not looking or n.has("mate")):
			bd = d
			best = n
	if best == null:
		return null
	if best.has("regular") and best.regular.has("captain"):
		var i := int(best.regular.captain)
		return {"kind": "person", "n": best, "captain": i, "p": best.p, "at": best.p, "title": str(best.regular.name).to_upper(), "what": g.captains.title(i)}
	var c := person(room, best)
	if best.has("post"):             # they work here (stations/roster.gd)
		return {"kind": "person", "n": best, "c": c, "p": best.p, "at": best.p, "title": str(c.name).to_upper(), "what": str(best.post)}
	return {"kind": "person", "n": best, "c": c, "p": best.p, "at": best.p, "title": str(c.name).to_upper(), "what": pitch(c, best.has("mate"))}

func pitch(c: Dictionary, looking: bool) -> String:
	return ("%s, looking for a ship" if looking else "%s") % str(Gen.JOBS[c.job].name)

## Why this one won't talk about work now ("" when they will).
func hire_lock(key := "") -> String:
	if list().size() >= MOST:
		return "You have %d crew, the most you can keep" % MOST
	if key != "" and float(st().met.get(key, 0.0)) > float(st().clock):
		return "They don't want to talk to you yet"
	return ""

# ----------------------------------------------------------------- haggling

func asks(c: Dictionary) -> float:
	var k := 1.0
	for t in c.traits:
		k += float(Gen.TRAITS[t].get("ask", 0.0))
	k *= 0.9 + 0.2 * float(int(c.seed) % 101) / 100.0
	if c.has("captain"):
		k *= g.captains.ask_k(int(c.captain))
	return round_to(PRICE[int(c.rank)] * k)

static func round_to(v: float) -> float:
	var s := 50.0 if v < 20000.0 else (250.0 if v < 80000.0 else 1000.0)
	return maxf(50.0, roundf(v / s) * s)

## Sit down to talk money: {c, key, first, ask, floor (what they would settle
## for, which nobody is told), left (patience), said, end ("", "deal", "walk"),
## drank}.
func haggle(c: Dictionary, key: String, looking := false) -> Dictionary:
	var ask := asks(c) * (1.0 if looking else 1.12)
	var give := rng.randf_range(0.16, 0.34) + (0.06 if looking else 0.0) + float(g.reputation.discount_here())
	if (c.traits as Array).has("greedy"):
		give *= 0.6
	return {"c": c, "key": key, "first": round_to(ask), "ask": round_to(ask), "floor": round_to(ask * (1.0 - minf(0.45, give))), "left": PATIENCE, "said": _say("open", c), "end": "", "drank": false}

func _say(what: String, _c: Dictionary) -> String:
	var l: Array = SAY[what]
	return str(l[rng.randi() % l.size()])

const SAY := {
	"open": ["Crew, is it? I might be tempted. It won't be cheap.", "I've been waiting for someone with a ship to ask.", "Depends. What's the ship like? And what's the pay?"],
	"near": ["Closer. I can come down a little.", "You drive a hard bargain. Try this.", "Hm. Meet me somewhere in the middle."],
	"far": ["You'll have to do better than that.", "I've got rent to pay, you know."],
	"rude": ["Is that a joke?", "I've been offered more to stay in bed."],
	"last": ["One more go. Then I've got places to be."],
	"deal": ["Done. Where's my bunk?", "Deal. I'll get my bag.", "All right, captain. You've got yourself a hand."],
	"walk": ["No. Good luck out there.", "We're done here. Mind how you go."],
	"drink": ["Well, that's kind. Go on then, let's talk.", "Now that is a proper drink. Where were we?"],
}

## Name a price. They take it, come down some, or lose patience.
func offer(h: Dictionary, amount: float) -> String:
	if str(h.end) != "":
		return str(h.end)
	if amount >= float(h.ask):
		return _deal(h, float(h.ask))
	var span := maxf(1.0, float(h.ask) - float(h.floor))
	var close := (amount - float(h.floor)) / span
	if close >= 0.0 and rng.randf() < 0.25 + 0.75 * close:
		return _deal(h, amount)
	h.left = int(h.left) - (2 if amount < float(h.floor) * 0.6 else 1)
	if int(h.left) <= 0:
		h.end = "walk"
		h.said = _say("walk", h.c)
		st().met[h.key] = float(st().clock) + SULK
		return "walk"
	if amount < float(h.floor) * 0.6:
		h.said = _say("rude", h.c)
	else:
		h.ask = maxf(float(h.floor), round_to(lerpf(float(h.ask), maxf(amount, float(h.floor)), 0.45 if close >= 0.0 else 0.25)))
		h.said = _say("last" if int(h.left) == 1 else ("near" if close >= 0.0 else "far"), h.c)
	return ""

func _deal(h: Dictionary, price: float) -> String:
	h.price = price
	h.end = "deal"
	h.said = _say("deal", h.c)
	return "deal"

## Buy them a drink, once: they come down a bit and stay a bit longer.
func drink(h: Dictionary) -> bool:
	if bool(h.drank) or str(h.end) != "" or float(g.S.credits) < DRINK:
		return false
	g.S.credits = float(g.S.credits) - DRINK
	h.drank = true
	h.left = int(h.left) + 1
	h.floor = round_to(float(h.floor) * 0.94)
	h.said = _say("drink", h.c)
	return true

## Shake on it. Returns the new hand, {} when it can't be paid.
func hire(c: Dictionary, price: float, key := "") -> Dictionary:
	if float(g.S.credits) < price or list().size() >= MOST:
		return {}
	g.S.credits = float(g.S.credits) - price
	var s := st()
	var m := Gen.plain(c)
	m.merge({"id": int(s.next), "hurt": 0.0, "duty": true, "fly_hurt": false, "ride": false, "pod": {}, "xp": 0.0, "paid": price, "saved": 0, "from": int(g.S.current)}, true)
	s.next = int(s.next) + 1
	list().append(m)
	if c.has("captain"):          # captains.gd keeps them off their timetable
		g.captains.rec(int(c.captain))
	elif key != "":
		s.hired[key] = true
	g.notify("%s joins your crew" % str(m.name), GOOD)
	return m

func dismiss(id: int):
	var c := by_id(id)
	if not c.is_empty():
		if str(g.bonds.tale(c).state) == "on":
			g.bonds.drop(c)
		list().erase(c)
		if c.has("captain"):
			g.captains.let_go(int(c.captain))
		g.notify("%s leaves your crew" % str(c.name), BAD)

## Up your list: who gets a berth first.
func first(id: int):
	var c := by_id(id)
	if not c.is_empty():
		list().erase(c)
		list().push_front(c)

# --------------------------------------------------------- pods and getting hurt

## Your ship is gone: everyone aboard is in a pod by now.
func wrecked(at_: Vector2) -> Array:
	var on := aboard()
	for i in range(on.size()):
		var c: Dictionary = on[i]
		var worse := float(c.hurt) > 0.0 and not (c.traits as Array).has("lucky")
		var a := TAU * i / on.size() + rng.randf_range(-0.4, 0.4)
		_eject(c, int(g.S.current), at_ + Vector2.from_angle(a) * rng.randf_range(260.0, 620.0), worse)
	if not on.is_empty():
		g.notify("Your crew got out in %d escape pod%s. Go and pick them up, or pay for a rescue at any station" % [on.size(), "" if on.size() == 1 else "s"], BAD)
	return on

func _eject(c: Dictionary, wi: int, p: Vector2, worse := false):
	c.pod = {"id": 900000 + int(c.id), "wi": wi, "p": p, "pod": true, "aboard": false, "air": HURT_AIR if worse else 0.0, "op": 0.0}
	c.hurt = HURT
	c.ride = false

## One of them was shot down flying a ship of yours at planet wi (careers/guards.gd).
func shot_down(id: int, wi: int, p: Vector2):
	var c := by_id(id)
	if not c.is_empty():
		_eject(c, wi, p + Vector2.from_angle(rng.randf() * TAU) * 120.0)

## Their pods as art/finds_fx.gd draws them.
func pods() -> Array:
	return adrift().map(func(c): return c.pod)

## Marks on the map and in flight (ui/mission_marks.gd).
func marks() -> Array:
	return adrift().filter(func(c): return float(c.pod.op) <= 0.0).map(func(c): return ["pod:%d" % int(c.id), "Pick up %s" % str(c.name), GOOD, int(c.pod.wi), c.pod.p, str(c.name).to_upper()])

func rescue_fee(c: Dictionary) -> float:
	return 0.0 if g.bonds.deeds.boats() else RESCUE[int(c.rank)]

func book(id: int) -> bool:
	var c := by_id(id)
	if c.is_empty() or (c.pod as Dictionary).is_empty() or float(c.pod.op) > 0.0 or float(g.S.credits) < rescue_fee(c):
		return false
	g.S.credits = float(g.S.credits) - rescue_fee(c)
	c.pod.op = RESCUE_TIME
	c.pod.air = 0.0
	g.notify("A rescue crew is on its way to %s" % str(c.name), GOOD)
	return true

func _pick_up(c: Dictionary):
	g.ffx.taken("vx_sf_pod_on", c.pod.p, g.ffx.pod_angle(c.pod))
	c.pod = {}
	c.ride = true
	c.hurt = minf(float(c.hurt), HURT * 0.5)
	c.saved = int(c.get("saved", 0)) + 1
	g.bonds.add(c, g.bonds.PER_POD)
	st().saved = int(st().saved) + 1
	g.notify("%s is safe aboard" % str(c.name), GOOD)

# ----------------------------------------------------------------------- step

## From pilot.step(), all the time you fly or are docked.
func step(dt: float, docked: bool):
	if list().is_empty() and (st().met as Dictionary).is_empty():
		st().clock = float(st().clock) + dt
		g.bonds.deeds.step()
		return
	tick += dt
	if tick < 0.25:
		return
	var d := tick
	tick = 0.0
	var s := st()
	s.clock = float(s.clock) + d
	for k in s.met.keys():
		if float(s.met[k]) <= float(s.clock):
			s.met.erase(k)
	var on := aboard()
	if not docked:
		for c in on:
			g.bonds.flew(c, d)
	g.bonds.step()
	g.casino.night.step(docked)
	for c in list().duplicate():
		if (c.pod as Dictionary).is_empty():
			if float(c.hurt) > 0.0:
				c.hurt = maxf(0.0, float(c.hurt) - d * heal_k(c))
				if float(c.hurt) <= 0.0:
					c.fly_hurt = false
					g.notify("%s is well again" % str(c.name), GOOD)
			if docked:
				c.ride = false
			if int(c.skill) < 3 and on.any(func(x): return is_same(x, c)) or int(c.skill) < 3 and g.guards.has_pilot(int(c.id)):
				c.xp = float(c.xp) + d * (1.6 if (c.traits as Array).has("quick") else 1.0)
				if float(c.xp) >= LEARN * int(c.skill):
					c.xp = 0.0
					c.skill = int(c.skill) + 1
					g.notify("%s got better at the job: %s" % [str(c.name), str(Gen.JOBS[c.job].name).to_lower()], GOOD)
			continue
		var pd: Dictionary = c.pod
		if float(pd.op) > 0.0:
			pd.op = float(pd.op) - d
			if float(pd.op) <= 0.0:
				c.pod = {}
				g.notify("The rescue crew brought %s home" % str(c.name), GOOD)
			continue
		if not docked and int(pd.wi) == int(g.S.current) and not g.combat.flag_down() and (g.S.player as Vector2).distance_to(pd.p) < g.roles.PICKUP_R and (g.S.velocity as Vector2).length() < g.roles.PICKUP_SPEED:
			_pick_up(c)
		elif float(pd.air) > 0.0:
			pd.air = float(pd.air) - d
			if float(pd.air) <= 0.0:
				list().erase(c)
				if c.has("captain"):
					g.captains._dies(int(c.captain))
				s.lost = int(s.lost) + 1
				g.notify("%s's pod ran out of air. They are gone" % str(c.name), Color("#ff6b4a"))

## Under a pod in flight (drawer.gd, as roles.gd draw()).
func draw(dr, wi: int):
	for c in adrift():
		var r: Dictionary = c.pod
		if int(r.wi) != wi or not dr.visible(r.p, 60):
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 4.0)
		g.jrings.ring(r.p, g.roles.PICKUP_R, Color(0.55, 0.9, 0.5, 0.15 + 0.25 * pulse))
