extends RefCounted
## Who you went to war with. Reached as g.war. The last decision of The Hunt
## (tools/content_act2.py) declares it; the game's final stories read foe().
##
##  * The side you fight stays Hostile whatever you do for it: its stations and
##    motherships refuse you, its ships attack on sight (reputation.gd).
##  * Whoever will stand with you sends a ship on every job against that side
##    (jobs.helpers), and those jobs pay WAR_PAY more.
##  * Standing decides who will: friends() says who does and what the others
##    still want, before you choose and after.
##  * It can be called off for TRUCE_CR (the Contracts app lists it). The side
##    you fought goes back to Unfriendly, your friends think less of you, and
##    the decision is open again, so nobody is ever stuck.
##
## State: S.warside = {foe: "" or a faction, t: play time it began, ended: n}.

var g
var store_key := "warside"

const ALLIES := {"vharr": ["concord", "rust"], "concord": ["vharr", "lantern"], "rust": ["vharr", "lantern"]}
const HOLD := -55.0            # standing with the side you fight never passes this
const TRUCE_AT := -30.0
const TRUCE_CR := 25000.0
const TRUCE_COST := 8.0        # standing it costs with each friend
const WAR_PAY := 0.15
const JOINS := {"concord": 15.0, "rust": 15.0, "vharr": -50.0, "lantern": 100.0}   # standing (or group score) from which they come
const CHAIN := "the_hunt"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"foe": "", "t": 0.0, "ended": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func foe() -> String:
	return str(st().foe)

func at_war(f: String) -> bool:
	return f != "" and foe() == f

func short(k: String) -> String:
	return g.jobs.help_name(k)

# ------------------------------------------------------------------ friends

## Does k come when you call?
func will(k: String) -> bool:
	return standing(k) > float(JOINS[k]) if k == "vharr" else standing(k) >= float(JOINS[k])

func standing(k: String) -> float:
	return g.factions.standing(k) if g.factions.is_ai(k) else g.orgs.value(k)

## [[key, comes, line]] for a war on f. shift: standing the choice itself moves.
func friends(f: String, shift := {}) -> Array:
	var out: Array = []
	for k in ALLIES.get(f, []):
		var v := standing(k) + float(shift.get(k, 0.0))
		var yes := v > float(JOINS[k]) if k == "vharr" else v >= float(JOINS[k])
		out.append([k, yes, "%s will stand with you" % short(k) if yes else "%s won't yet: they don't trust you enough" % short(k)])
	return out

## The helpers of a job against the side you fight (jobs.helpers).
func helpers(o: Dictionary) -> Array:
	if not at_war(str(o.get("foe", ""))):
		return []
	return (ALLIES[foe()] as Array).filter(func(k): return will(k) and k != str(o.get("faction", "")))

func pay(o: Dictionary) -> float:
	return 1.0 + WAR_PAY if at_war(str(o.get("foe", ""))) else 1.0

# ---------------------------------------------------------------- declaring

func declare(f: String):
	var s := st()
	s.foe = f
	s.t = float(g.S.get("play_time", 0.0))
	hold()
	g.audio.score.sting("war_" + f)

## Work for them, gifts and fines never lift them out of Hostile.
func hold():
	var f := foe()
	if f != "" and g.factions.standing(f) > HOLD:
		g.factions.change(f, HOLD - g.factions.standing(f), "you are at war")

func step(_dt: float):
	if foe() != "":
		hold()

## What it means, for the card: [[text, good]].
func terms(f: String, shift := {}) -> Array:
	var out: Array = [["Hostile until you pay for a truce: %s ports refuse you and their ships attack on sight" % short(f), false]]
	for a in friends(f, shift):
		out.append([str(a[2]), bool(a[1])])
	if f == "concord":
		out.append(["The Oruun turn away from you", false])
	elif f == "vharr":
		out.append(["The Oruun sing for you", true])
	out.append(["Jobs against them pay %d%% more" % int(WAR_PAY * 100.0), true])
	return out

# -------------------------------------------------------------- calling it off

func truce_lock() -> String:
	return "Needs %s CR" % g.fmt(TRUCE_CR) if float(g.S.credits) < TRUCE_CR else ""

func truce() -> bool:
	var f := foe()
	if f == "" or truce_lock() != "":
		return false
	var s := st()
	g.S.credits = float(g.S.credits) - TRUCE_CR
	s.foe = ""
	s.ended = int(s.ended) + 1
	g.factions.change(f, TRUCE_AT - g.factions.standing(f), "you called a truce")
	for k in ALLIES[f]:
		if g.factions.is_ai(k):
			g.reputation.change(k, -TRUCE_COST, "you called off the war")
	g.story.reopen(CHAIN, "war_" + f)
	g.news.report("you", "The war is off. A freelancer pays the %s %s CR and walks away from it" % [short(f), g.fmt(TRUCE_CR)], [g.db.system_of(int(g.S.current))], {"mine": true})
	return true

## Over for good, with nothing to pay: how some final chapters end (an option
## with `peace`). Your friends hold nothing against you for it.
func peace():
	var f := foe()
	if f == "":
		return
	var s := st()
	s.foe = ""
	s.ended = int(s.ended) + 1
	g.factions.change(f, TRUCE_AT - g.factions.standing(f), "the war is over")
	g.story.reopen(CHAIN, "war_" + f)

## The Contracts app: the war you are in, with the way out of it.
func entries(app) -> Array:
	var f := foe()
	if f == "":
		return []
	var with := friends(f).filter(func(a): return bool(a[1])).map(func(a): return short(a[0]))
	var e: Dictionary = app._e("war:" + f, "combat", "You are at war with the %s" % short(f), "-%s CR" % g.fmt(TRUCE_CR), "Call it off", false)
	e.desc = "%s. Jobs against them pay %d%% more. Taking this pays for a truce: they go back to Unfriendly, your friends think less of you, and you can choose again." % [
		"%s stand%s with you" % [" and ".join(with), "s" if with.size() == 1 else ""] if not with.is_empty() else "Nobody stands with you yet", int(WAR_PAY * 100.0)]
	e.lock = truce_lock()
	if str(e.lock) == "":
		e.accept = func(): truce()
	return [e]
