extends RefCounted
## The peaceful alien races as friends of yours: how far each trusts you, the
## work their envoy asks for and the tools they give. Reached as g.kith. A race
## is a RACES row. Its standing is an organisation's (orgs.gd, `org`), so board
## pay, helpers and the reputation page work as for anybody else.
##
##   0 Stranger   you have not worked for them
##   1 Guest      their first delivery done: they give you `gifts[1]`
##   2 Friend     FRIEND points: `gifts[2]`
##   3 Partner    not open yet: points stop at CAP until the makers call you in
##   4 Kin
##
## They sell none of what they build. A gift waits at the envoy's desk
## (stations/kith_desk.gd) until you fetch it, and is never taken back; while
## you are at war with the Concord, or they want nothing to do with you, there
## is no work and nothing new. The jobs themselves are careers/oruun_jobs.gd.
##
## State: S.kith = {first: {race: true}, got: {race: [gift]}, seen: {race: trust}}.

const COL := Color("#c79bff")
const FRIEND := 100.0                 # orgs.STEPS, the first step up
const CAP := 299.0
const NAMES := ["Stranger", "Guest", "Friend", "Partner", "Kin"]
const WORK_T := 900.0                 # s before the desk has other work
const HARM := {"assault": 40.0, "kill": 120.0}
const RACES := {
	"oruun": {"name": "The Oruun", "short": "Oruun", "org": "oruun", "system": "crossroads", "envoy": "Envoy Solune", "from": "ORUUN QUARTER",
		"first": "bells", "jobs": ["choir", "hush", "tune", "bells"], "hull": "vx_oruun", "gifts": {1: "glimmer", 2: "cutter"},
		"calls": {1: "The bells arrived singing. Come and see me at the quarter. Somebody small would like to meet you.",
			2: "We have talked about you, friend. That is what the makers called you, not I. Come to my desk, they have left something for you."}},
}
const GIFTS := {
	"glimmer": {"name": "Glimmer", "model": "vx_bot_glimmer", "how": "Take it with you",
		"text": "A small light that follows you, on stations and on jobs aboard ships and bases. It lights dark rooms without giving you away, leans towards crates you haven't opened and goes quiet and red when somebody is lying in wait."},
	"cutter": {"name": "Resonance cutter", "model": "vx_or_cutter", "how": "Take the cutter",
		"text": "It finds the note a thing breaks at. Doors, relays and wrecks you cut on foot take half as long, and a rock your ship breaks gives a fifth more ore."},
}
const CUT_K := 2.0
const ORE_K := 1.2

var g
var store_key := "kith"
var slips := {}                       # race: {t, list, S}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"first": {}, "got": {}, "seen": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	slips = {}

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
	return 2 if g.orgs.value(str(RACES[race].org)) >= FRIEND else 1

## What orgs.gd calls your rank with them, and what the next one takes.
func rank_name(race: String) -> String:
	var r: int = g.orgs.rank(str(RACES[race].org))
	return ["Unwelcome", "Distant"][r] if r < 2 else str(NAMES[trust(race)])

func next_text(race: String) -> String:
	var v: float = g.orgs.value(str(RACES[race].org))
	match trust(race):
		0:
			return "Do their first delivery to be a Guest"
		1:
			return "%d to Friend" % ceili(FRIEND - v)
	return "The makers will call for you when they are ready"

## The most points this organisation's score can hold for now.
func cap(org: String) -> float:
	return CAP if race_of(org) != "" else INF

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
	if gift == "glimmer":
		g.companions.gift("glimmer")
	return true

## Why they won't work with you now ("" when they will).
func shut(race: String) -> String:
	if g.war.at_war("concord"):
		return "You are at war with the people who took them in"
	return "They want nothing to do with you for now" if g.orgs.hostile(str(RACES[race].org)) else ""

## One of theirs was shot at or destroyed by you.
func harmed(ship: Dictionary, how: String):
	for r in RACES:
		if str(ship.get("model", "")).begins_with(str(RACES[r].hull) + "_"):
			g.orgs.change(str(RACES[r].org), -float(HARM[how]), "you fired on them" if how == "assault" else "you destroyed one of their ships")

## A job of theirs is done (oruun_jobs.gd), before its standing is paid.
func did(race: String, kind: String):
	if RACES.has(race) and kind == str(RACES[race].first):
		st().first[race] = true

## The envoy rings when you have risen (economy.complete).
func ring():
	for r in RACES:
		var t := trust(r)
		if t <= int(st().seen.get(r, 0)):
			continue
		st().seen[r] = t
		g.comms.say(str(RACES[r].envoy), str(RACES[r].from), str(RACES[r].calls.get(t, "")), COL)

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

func job(race: String, kind: String) -> Dictionary:
	var org := str(RACES[race].org)
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var tier := mini(int(g.jobs.roll_tier()), g.jobs.tier_open(org)) if trust(race) > 0 else 0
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
	(slips[race].list as Array).erase(o)
	return ""

# ------------------------------------------------------------------- tools

## How much faster you cut on foot.
func cut_k() -> float:
	return CUT_K if has("cutter") else 1.0

## Ore in a whole rock you broke.
func ore(n: int) -> int:
	return roundi(n * ORE_K) if has("cutter") else n
