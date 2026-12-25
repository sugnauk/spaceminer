extends RefCounted
## The peaceful alien races as friends of yours: how far each trusts you, the
## work their envoy asks for and the tools they give. Reached as g.kith. A race
## is a RACES row. Its standing is an organisation's (orgs.gd, `org`), so board
## pay, helpers and the reputation page work as for anybody else.
##
##   0 Stranger   you have not worked for them
##   1 Guest      their first delivery done: they give you `gifts[1]`
##   2 Friend     FRIEND points: `gifts[2]`
##   3 Partner    the joint project with a human ship maker (PROJECT) is
##                finished (`made`): `gifts[3]`. Points stop at CAP until then
##   4 Kin        their story aboard the Fermata is finished (`chain`, in
##                tools/content_kin.py): their two ships are yours
##                (careers/laurels.gd). Points stop at CAP_PARTNER until then
##
## They sell none of what they build. A gift waits at the envoy's desk
## (stations/kith_desk.gd) until you fetch it, and is never taken back; while
## you are at war with the Concord, or they want nothing to do with you, there
## is no work and nothing new. The jobs themselves are careers/oruun_jobs.gd,
## careers/thessil_jobs.gd and, for the projects, careers/joint_jobs.gd.
##
## A project opens for good once a Friend's points reach CAP. Its three missions
## come one at a time, in order; a failed one can be flown again.
##
## State: S.kith = {first: {race: true}, got: {race: [gift]}, seen: {race: trust},
## made: {race: true}, proj: {race: missions done}}.

const KithShips := preload("res://src/factions/kith_ships.gd")
const FRIEND := 100.0                 # orgs.STEPS, the first step up
const CAP := 299.0
const CAP_PARTNER := 599.0
const NAMES := ["Stranger", "Guest", "Friend", "Partner", "Kin"]
const WORK_T := 900.0                 # s before the desk has other work
const HARM := {"assault": 40.0, "kill": 120.0}
const RACES := {
	"oruun": {"name": "The Oruun", "short": "Oruun", "org": "oruun", "system": "crossroads", "envoy": "Envoy Solune", "from": "ORUUN QUARTER",
		"first": "bells", "jobs": ["choir", "hush", "tune", "bells"], "hull": "vx_oruun", "gifts": {1: "glimmer", 2: "cutter", 3: "chorus"}, "chain": "open_song", "ships": "a Cantor and a Chorale",
		"col": Color("#c79bff"), "partner": "the makers build something with you", "later": "The makers will call for you when they are ready", "one": "Do their first delivery to be a Guest",
		"calls": {1: "The bells arrived singing. Come and see me at the quarter. Somebody small would like to meet you.",
			2: "We have talked about you, friend. That is what the makers called you, not I. Come to my desk, they have left something for you.",
			3: "It sang, partner. Theirs and ours, one note, and nobody could say afterwards which half was whose. The makers have built a second one. It is on my desk, and it is yours.",
			4: "There is a word we use for the ones we sing with when nobody is listening. I have never had to say it to a human. Kin. There are two ships in the harbour with your name over the hatch. A Cantor and a Chorale. They were never for sale, and they are not a payment. They are what family flies."}},
	"thessil": {"name": "The Thessil", "short": "Thessil", "org": "thessil", "system": "crossroads", "envoy": "Envoy Imbry", "from": "THE GLASSHOUSE, CROSSROADS",
		"first": "sow", "jobs": ["rounds", "herd", "blight", "sow"], "hull": "vx_thessil", "gifts": {1: "sprig", 2: "bloom", 3: "graft"}, "chain": "first_bloom", "ships": "a Samara and an Arbour",
		"col": Color("#8fcd6e"), "partner": "the growers raise something with you", "later": "The growers will call for you when it is ripe", "one": "Do their first sowing run to be a Guest",
		"calls": {1: "The rocks have taken. I can see green from my window. Come by the glasshouse when you can, one of the seedlings has climbed out of its pot and is asking for you.",
			2: "We don't say friend quickly, so I'm saying it slowly. Friend. There's something on my desk that we only give to people who bring others home.",
			3: "She heals, partner. I went out and put my hand on the plating to be sure. We've raised a cutting from the same root, and it's leaning towards your ship already. Come and fetch it.",
			4: "Kin. There, I've said it, and I only cried a little. We lay a ship down when somebody is born to us. We laid down two when you came back up that ramp. A Samara and an Arbour. They're yours, they know your step already, and they don't like to be left alone too long."}},
}
const GIFTS := {
	"glimmer": {"name": "Glimmer", "model": "vx_bot_glimmer", "how": "Take it with you",
		"text": "A small light that follows you, on stations and on jobs aboard ships and bases. It lights dark rooms without giving you away, leans towards crates you haven't opened and goes quiet and red when somebody is lying in wait."},
	"cutter": {"name": "Resonance cutter", "model": "vx_or_cutter", "how": "Take the cutter",
		"text": "It finds the note a thing breaks at. Doors, relays and wrecks you cut on foot take half as long, and a rock your ship breaks gives a fifth more ore."},
	"sprig": {"name": "Sprig", "model": "vx_bot_sprig", "how": "Let it follow you",
		"text": "A walking seedling with a basket on its back. While it follows you, you can carry 4 more things in your inventory. On jobs on foot it wanders off when things are quiet and comes back with something useful: a health shot, a bite to eat, a magazine."},
	"bloom": {"name": "Bloom pack", "model": "vx_boost_bloom", "how": "Take the Bloom pack",
		"text": "Throw it like a grenade. It roots, opens, and for 12 seconds heals you and your crew while you stay near it. Anyone of yours who is down close to it gets up again. It is never used up: it grows a new flower in a minute and a half."},
	"chorus": {"name": "Chorus projector", "model": "vx_or_chorus", "how": "Have it fitted",
		"text": "Goes with you to every ship you fly, as an ability of its own. For 7 seconds it sings a shield of standing waves over you and every ally close by."},
	"graft": {"name": "Mender graft", "model": "vx_th_graft2", "how": "Let it take root",
		"text": "Goes with you to every ship you fly. It slowly heals the hull, even in the middle of a fight, and in time it closes the holes and bent frames that only a repair dock could."},
}
## The joint projects. open: the envoy's call when it starts. steps: kind, tier,
## what the envoy tells you before it (say), and who calls after it (call).
const PROJECT := {
	"oruun": {"title": "One shield for many", "maker": "Corvane Systems", "who": "Marit Elsing", "from": "CORVANE SYSTEMS",
		"open": "Friend, the makers have asked for you by name. There is a person from Corvane Systems in our workshop, arguing with them about a shield, and both sides are smiling. Come and see me.",
		"steps": [
			{"kind": "cradle", "tier": 1, "say": "Our song shields one ship. Corvane's drones shield a whole line, but each one alone, like strangers in the rain. Marit Elsing believes the two belong together, and so do our makers. They need the heart of a Corvane command ship. There is one adrift, and pirates have found it first.",
				"call": "It's running. Eleven years cold and it's running. The Oruun have had it open on the bench for an hour and they're singing at it, and it's singing back. I've stopped asking how."},
			{"kind": "pitch", "tier": 1, "say": "The core has a voice now, but the drones do not listen to one another yet. A Tuner must hear each of them in flight, with somebody beside it who can hold a line. Marit wrote down a list of pilots. It had one name on it.",
				"call": "Four drones, one note. I've built escorts for twenty years and never seen four of them breathe together. We're putting the first projector on your ship tonight. Don't scratch it."},
			{"kind": "verse", "tier": 2, "say": "The first projector is finished, and it is on your ship. Two of Corvane's and two of ours leave together today, on a lane where pirates wait. A song nobody has heard is only an idea. Go and sing it.",
				"call": ""}]},
	"thessil": {"title": "The tug that healed", "maker": "Tidewright Yards", "who": "Bertil Haug", "from": "TIDEWRIGHT YARDS",
		"open": "Friend, there's an old shipwright from Tidewright Yards in my glasshouse, crying over a tomato. They want to know if we could teach a ship to do that. Grow back, I mean. Come up, I think the answer is yes.",
		"steps": [
			{"kind": "iron", "tier": 1, "say": "We can close a wound in a leaf. Bertil Haug closes them in steel, and has the hands to show for it. We'd like to try it together, on something nobody would miss. Bertil says there's a retired tug adrift out there, the first one they ever built. I think they'd miss it a great deal.",
				"call": "That's her. Forty years I've wondered where she went. She's got more rust than plate, and there's a thing the size of a pumpkin on her winch, and one light on. I don't mind telling you I had to sit down."},
			{"kind": "feed", "tier": 1, "say": "It's taken hold, but it's hungry, and there's nothing to eat out in the dark. A graft wants warm light, a little and often. The tug can fly, slowly. It won't go anywhere without somebody to follow. Would you?",
				"call": "I measured the port side this morning. There's a hole there you could've put your head through, and it's down to a fist. Nobody's touched it. I've measured it four times."},
			{"kind": "proof", "tier": 2, "say": "Pirates have heard about a tug that mends itself, and they're on their way to her now. We could hide her. Bertil says a ship that's never been hit hasn't been tested, and I hate that Bertil's right. Stay with her. Let her do the healing.",
				"call": ""}]},
}
const MEND := 0.004                   # share of the hull a second the graft heals
const MEND_SCAR := 0.001              # and of the damage to its frame
const CUT_K := 2.0
const ORE_K := 1.2

var g
var store_key := "kith"
var slips := {}                       # race: {t, list, S}
var plans := {}                       # race: {step, o, S}: the project's next mission
var news := {}                        # race: project missions done, not yet called about

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"first": {}, "got": {}, "seen": {}, "made": {}, "proj": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	slips = {}
	plans = {}
	news = {}

# ------------------------------------------------------------------- trust

## The race an organisation stands for, "" for none.
func race_of(org: String) -> String:
	for r in RACES:
		if str(RACES[r].org) == org:
			return r
	return ""

func trust(race: String) -> int:
	if not RACES.has(race) or not st().first.has(race):
		return 0
	if st().made.has(race):
		return 4 if bool(g.story.rec(str(RACES[race].chain)).closed) else 3
	return 2 if g.orgs.value(str(RACES[race].org)) >= FRIEND else 1

## What orgs.gd calls your rank with them, and what the next one takes.
func rank_name(race: String) -> String:
	var r: int = g.orgs.rank(str(RACES[race].org))
	return ["Unwelcome", "Distant"][r] if r < 2 else str(NAMES[trust(race)])

func next_text(race: String) -> String:
	var v: float = g.orgs.value(str(RACES[race].org))
	match trust(race):
		0:
			return str(RACES[race].one)
		1:
			return "%d to Friend" % ceili(FRIEND - v)
	if trust(race) == 4:
		return "You are family"
	if trust(race) == 3:
		return "%s: finish it to be Kin" % str(g.story.def(str(RACES[race].chain)).name)
	if st().proj.has(race):
		return "%s, with %s: %d of 3 done" % [str(PROJECT[race].title), str(PROJECT[race].maker), int(st().proj[race])]
	return "%s (%d to go)" % [str(RACES[race].later), ceili(CAP - v)]

## The most points this organisation's score can hold for now.
func cap(org: String) -> float:
	var r := race_of(org)
	if r == "":
		return INF
	if trust(r) == 4:
		return INF
	return CAP_PARTNER if st().made.has(r) else CAP

func has(gift: String) -> bool:
	for r in st().got:
		if (st().got[r] as Array).has(gift):
			return true
	return false

## Gifts you have earned and not fetched.
func waiting(race: String) -> Array:
	var got: Array = st().got.get(race, [])
	var out: Array = []
	for t in RACES[race].gifts:
		var k := str(RACES[race].gifts[t])
		if trust(race) >= int(t) and not got.has(k):
			out.append(k)
	return out

func give(race: String, gift: String) -> bool:
	if not waiting(race).has(gift) or shut(race) != "":
		return false
	if not st().got.has(race):
		st().got[race] = []
	(st().got[race] as Array).append(gift)
	if g.companions.KINDS.has(gift):
		g.companions.gift(gift)
	return true

## Why they won't work with you now ("" when they will).
func shut(race: String) -> String:
	if g.war.at_war("concord"):
		return "You are at war with the people who took them in"
	return "They want nothing to do with you for now" if g.orgs.hostile(str(RACES[race].org)) else ""

## One of theirs was shot at or destroyed by you.
func harmed(ship: Dictionary, how: String):
	for r in RACES:
		if str(ship.get("model", "")).begins_with(str(RACES[r].hull) + "_") or KithShips.race_of(str(ship.get("model", ""))) == r:
			g.orgs.change(str(RACES[r].org), -float(HARM[how]), "you fired on them" if how == "assault" else "you destroyed one of their ships")

## A job of theirs is done (kith_jobs.gd), before its standing is paid.
func did(race: String, kind: String):
	if not RACES.has(race):
		return
	if kind == str(RACES[race].first):
		st().first[race] = true
	var i := project(race)
	if i < 0 or kind != str(PROJECT[race].steps[i].kind):
		return
	st().proj[race] = i + 1
	plans.erase(race)
	news[race] = i + 1
	if i == 2:
		partner(race)

## The joint project is finished: you are their Partner.
func partner(race: String):
	if RACES.has(race) and st().first.has(race):
		st().made[race] = true

## Which mission of the joint project is next, 0 to 2; -1 while there is none.
func project(race: String) -> int:
	if trust(race) != 2:
		return -1
	if not st().proj.has(race):
		if g.orgs.value(str(RACES[race].org)) < CAP - 0.5:
			return -1
		st().proj[race] = 0
		news[race] = 0
	return int(st().proj[race]) if int(st().proj[race]) < 3 else -1

## The project's next mission, {} when there is none or you have it already.
func plan(race: String) -> Dictionary:
	var i := project(race)
	if i < 0 or shut(race) != "":
		return {}
	var row: Dictionary = PROJECT[race].steps[i]
	if g.S.contracts.active.any(func(o): return str(o.kind) == str(row.kind)):
		return {}
	var p: Dictionary = plans.get(race, {})
	if p.is_empty() or int(p.step) != i or not is_same(p.S, g.S) or (p.o as Dictionary).is_empty():
		p = {"step": i, "o": job(race, str(row.kind), int(row.tier)), "S": g.S}
		plans[race] = p
	return p.o

## The envoy rings when you have risen, and when a project opens or its maker
## has something to say (economy.complete).
func ring():
	for r in RACES:
		project(r)
		if news.has(r) and trust(r) == 2:
			var pr: Dictionary = PROJECT[r]
			if int(news[r]) == 0:
				g.comms.say(str(RACES[r].envoy), str(RACES[r].from), str(pr.open), RACES[r].col)
			else:
				g.comms.say(str(pr.who), str(pr.from), str(pr.steps[int(news[r]) - 1].call), RACES[r].col)
		news.erase(r)
		var t := trust(r)
		if t <= int(st().seen.get(r, 0)):
			continue
		st().seen[r] = t
		g.comms.say(str(RACES[r].envoy), str(RACES[r].from), str(RACES[r].calls.get(t, "")), RACES[r].col)

# -------------------------------------------------------------------- work

func offers(race: String) -> Array:
	if shut(race) != "":
		return []
	var s: Dictionary = slips.get(race, {})
	var now := float(g.S.get("play_time", 0.0))
	if s.is_empty() or not is_same(s.S, g.S) or now - float(s.t) > WORK_T or (s.list as Array).is_empty() or int(s.trust) != mini(1, trust(race)):
		var kinds: Array = RACES[race].jobs if trust(race) > 0 else [RACES[race].first]
		if trust(race) == 0 and g.S.contracts.active.any(func(o): return str(o.get("kith", "")) == race):
			return []                 # one first delivery at a time
		var list: Array = []
		for k in kinds:
			var o := job(race, str(k))
			if not o.is_empty():
				list.append(o)
		s = {"t": now, "list": list, "S": g.S, "trust": mini(1, trust(race))}
		slips[race] = s
	return s.list

## want: the tier it should have, as far as they trust you with it (-1: any).
func job(race: String, kind: String, want := -1) -> Dictionary:
	var org := str(RACES[race].org)
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var tier := mini(int(g.jobs.roll_tier()) if want < 0 else want, g.jobs.tier_open(org)) if trust(race) > 0 else 0
	var o := {"id": int(c.get("next", 1)), "faction": org, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier, "kith": race}
	c.next = int(o.id) + 1
	var reward := {"credits": 0.0, "items": {}, "rep": (18.0 + top * 1.0) * (1.0 + 0.4 * tier)}
	if not g.jobs.make(o, reward, top):
		return {}
	reward.credits = g.pay.tidy(float(reward.credits) * maxf(1.0, g.orgs.pay_mult(org)))
	o.reward = reward
	return o

## "" or why not.
func take(race: String, o: Dictionary) -> String:
	if shut(race) != "":
		return shut(race)
	if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	var lock: String = g.jobs.lock_text(o)
	if lock != "":
		return lock
	g.S.contracts.offers.append(o)
	if not g.economy.accept(int(o.id)):
		g.S.contracts.offers.erase(o)
		return "Not now"
	if slips.has(race):
		(slips[race].list as Array).erase(o)
	if is_same(plans.get(race, {}).get("o"), o):
		plans.erase(race)
	return ""

# ------------------------------------------------------------------- tools

## How much faster you cut on foot.
func cut_k() -> float:
	return CUT_K if has("cutter") else 1.0

## Ore in a whole rock you broke.
func ore(n: int) -> int:
	return roundi(n * ORE_K) if has("cutter") else n

## The Mender graft (damage.step): the hull and its frame heal, fight or no fight.
func mend(dt: float):
	if not has("graft") or g.combat.flag_down() or g.damage.spread.crit() > 0.0:
		return
	var d: Dictionary = g.damage.st()
	if float(d.scar) > 0.0:
		d.scar = maxf(0.0, float(d.scar) - MEND_SCAR * dt)
		g.damage.sync()
	var top: float = g.damage.hull_cap()
	var hp: float = g.combat.flag_hp()
	if hp >= top:
		return
	g.S.flag_hp = minf(top, hp + g.combat.flag_max() * MEND * dt)
	if not g.smoke and randf() < dt * 5.0:
		var a := randf() * TAU
		g.abfx.spark((g.S.player as Vector2) + Vector2.from_angle(a) * randf_range(6.0, 20.0), Vector2.from_angle(a) * 14.0, 0.6, Color("#8fe07a") if randf() < 0.7 else Color("#ff8fb0"))
