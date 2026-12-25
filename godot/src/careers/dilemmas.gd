extends RefCounted
## Choices during the job (mission overhaul stage 1, Dec 2026). Reached as
## g.dilemmas. About one on-foot contract in three stops being simple partway
## through: someone makes you an offer, and you answer without leaving the
## game (scene side src/stations/site_offer.gd, the card src/ui/offer_card.gd).
## The contract card never says which one it will be.
##
## This file has what is offered (TABLE), which contracts get one (roll, from
## ground.extras()), what an answer pays (pay, sell_out) and what it costs
## later (after): standing, a gang that leaves you alone, someone who turns up
## again, your word, a board that goes quiet on you, and talk in the crowds.
##
## On the contract: dil (a TABLE key), dil_end ("keep" or "take", once
## answered; doing nothing is "keep", the job as agreed), dil_ok (what the
## answer promised was done: they got out alive).
##
## State, S.dilemmas (store): broken (times you broke your word to a lawful
## client), kept (jobs since that count towards mending it), freed (bosses you
## let go), truce {system: until}, shut {system: until} (a hub that has less
## for you), dark (the Black Market is shut to you until), due (a faked death
## that will be found out), seen {key: times}.

var g
var store_key := "dilemmas"
var auto := true                 # roll offers (off in the smoke tests unless a test turns it on)

const ODDS := 0.34
const BROKEN := 3                # this many times and lawful clients keep their best work from you
const MEND := 4                  # lawful jobs done as agreed that make up for one
const TRUCE_T := 2400.0          # s a gang leaves you alone where you let them go
const SHUT_T := 1800.0           # s a client's hub has less for you
const DARK_T := 1200.0           # s the Back Room won't deal with you
const FOUND := 0.4               # chance a faked death comes out
const FOUND_T := [600.0, 1500.0]
const BACK_AFTER := 600.0        # s before someone you let go can turn up
const BACK_ODDS := 0.4
const FREED_MAX := 6
const COLD_PAY := 0.9            # lawful pay once your word is no good
const BACK_PAY := 1.2            # and what the Back Room makes of it
const MAGS := 2                  # what a defending crew needs from you

## Per offer: types (ground.gd TYPES) and surface (SURFACE_TYPES) it can come
## up on, not: who it can't be made by, ask: what they say. Each answer has
## label, terms ([is it good for you, text]), say (their reply) and what it
## does: mult (of the contract's pay), extra (a share of it on top), needs
## (only if dil_ok), stand (standing with whoever runs the place), sold (you
## worked for someone else: the client counts it as a failure).
const TABLE := {
	"payoff": {"types": ["bounty"], "surface": ["bounty"], "not": ["husk", "machine"],
		"ask": ["All right, all right! Whatever they're paying you, I'll beat it. Let me walk.", "Wait. Wait! I've got money put by. More than they'll ever give you. Say you never found me."],
		"keep": {"label": "Take them in", "stand": 1.0, "terms": [[true, "Full pay and standing"]], "say": "Then get on with it."},
		"take": {"label": "Take the money", "mult": 1.6, "sold": true, "terms": [[true, "1.6 times the pay, from them"], [false, "You break your word, and the client has less for you for a while"], [false, "You may meet them again"]],
			"say": "Smart. You won't see me again. Probably."}},
	"yield": {"types": ["clear"], "surface": ["clear"], "not": ["husk", "machine"],
		"ask": ["That's it, we're done! Guns are on the floor. Nobody else has to die here.", "Stop shooting! There's only us left. We give up, all right?"],
		"keep": {"label": "Jail them", "extra": 0.1, "stand": 1.0, "terms": [[true, "10% more pay"], [true, "A little standing"]], "say": "Figures. Hands where they can see them, lads."},
		"take": {"label": "Let them go", "stand": -1.0, "terms": [[true, "Pirates leave you alone in this system for a while"], [false, "A little standing lost"]], "say": "We'll remember this. All of us will."}},
	"hurt": {"types": ["rescue", "hostage"], "surface": ["rescue"], "not": [],
		"ask": ["It's my leg. I can't walk on it. Go, get the others out.", "I'm not going to make it on my own feet. Sorry. You'd better leave me."],
		"keep": {"label": "Carry them", "extra": 0.15, "needs": true, "stand": 2.0, "terms": [[true, "15% more pay and standing if they get out"], [false, "You're slow, can't roll, and only a pistol shoots straight"]], "say": "You're mad. Thank you."},
		"take": {"label": "Give them a medpen", "stand": 1.0, "terms": [[true, "Everyone walks, and you stay fast"], [false, "Costs one medpen"]], "say": "Oh, that's better. Right. I can run."}},
	"poison": {"types": ["core"], "surface": [], "not": [],
		"ask": ["Don't hand that core over. It proves they poisoned our water and kept the tests. Two hundred people are sick. Send it to us.", "You're holding the only proof of what they put in our wells. We can't pay much. Please, send it here."],
		"keep": {"label": "Hand it over", "terms": [[true, "Full pay"]], "say": "Then I hope they paid you well."},
		"take": {"label": "Send it to the colony", "mult": 0.4, "sold": true, "terms": [[true, "The settlers will think the world of you"], [false, "40% of the pay"], [false, "The Black Market shuts you out for a while"]],
			"say": "It's here. All of it. You don't know what you've done for us."}},
	"split": {"types": ["vault"], "surface": [], "not": [],
		"ask": ["Easy. We came for the vault too, and there's three of us at the airlock. Half each, and we'll cover your way out.", "Looks like we booked the same evening. We can shoot each other, or go halves and all walk out."],
		"keep": {"label": "Fight for all of it", "terms": [[true, "All the pay and everything in the vault"], [false, "Three more guns against you"]], "say": "Have it your way."},
		"take": {"label": "Split it", "mult": 0.5, "terms": [[true, "They fight beside you to the airlock"], [false, "Half the pay and half the vault"]], "say": "Good. You open it, we'll watch the door."}},
	"client": {"types": ["assassin"], "surface": [], "not": [],
		"ask": ["Do you know who's paying you? He sold the air out from under a whole dock, and I kept the books. That's why I'm on your list.", "Ask your client what happened to the last three who worked for him. I was going to talk. Let me."],
		"keep": {"label": "Finish it", "terms": [[true, "Full pay"], [false, "They'll run for the pod"], [false, "Murder on your record here"]], "say": "Then you'll have to catch me."},
		"take": {"label": "Fake the death", "terms": [[true, "Full pay and a lighter record"], [false, "If the client finds out, the Black Market shuts you out and wants money back"]], "say": "I was never here. You were never here."}},
	"prisoners": {"types": ["raid", "strike"], "surface": [], "not": ["machine"],
		"ask": ["Hey! Hey! There's people locked in down here! Don't you dare blow it!", "Is that a charge? There are prisoners in here! Get us out!"],
		"keep": {"label": "Blow it on time", "stand": -1.0, "terms": [[true, "Straight out, full pay"], [false, "Standing lost when it comes out"]], "say": "No! No, come back!"},
		"take": {"label": "Free them first", "extra": 0.25, "needs": true, "stand": 3.0, "terms": [[true, "25% more pay and good standing if they get out"], [false, "The fuse is already burning"]], "say": "Over here! By the core! Hurry!"}},
	"friend": {"types": ["escort"], "surface": [], "not": ["husk", "machine"],
		"ask": ["Wait. That's my friend on the radio. They've got my friend. It's one more room. Please.", "I know that voice. We worked the same ring for six years. I can't just walk out."],
		"keep": {"label": "Straight out", "stand": 0.5, "terms": [[true, "The job as agreed"]], "say": "You're right. You're right. Let's go."},
		"take": {"label": "Go back for them", "extra": 0.25, "needs": true, "stand": 2.0, "terms": [[true, "25% more pay and standing if the friend gets out"], [false, "One more room, and it's guarded"]], "say": "Thank you. It's marked. I'll keep up."}},
	"ammo": {"types": ["defend"], "surface": [], "not": [],
		"ask": ["We're dry. Not a round between us. Got any magazines to spare? We'll stand the last one with you.", "Two of us can still shoot, but there's nothing left to shoot with. Help us out?"],
		"keep": {"label": "Keep yours", "stand": -0.5, "terms": [[true, "You keep every magazine"], [false, "You hold the last wave alone"]], "say": "Fair enough. We'll keep our heads down."},
		"take": {"label": "Give them magazines", "stand": 2.0, "terms": [[true, "Two of them fight the last wave beside you"], [true, "Standing"], [false, "Costs 2 magazines"]], "say": "That'll do nicely. Let them come."}},
	"insurer": {"types": [], "surface": ["salvage"], "not": [],
		"ask": ["That black box you've just cut out? The owner scuttled that ship for the insurance. I'm the insurance. I'll pay you half as much again for it."],
		"keep": {"label": "Return the box", "stand": 1.0, "terms": [[true, "Full pay and standing"]], "say": "A pity. He'll wipe it by morning."},
		"take": {"label": "Sell it to the insurer", "mult": 1.5, "sold": true, "terms": [[true, "1.5 times the pay"], [false, "You break your word, and the client has less for you for a while"]], "say": "A pleasure. I'll send someone to your ship for it."}},
	"contact": {"types": [], "surface": ["tail"], "not": [],
		"ask": ["That was you up there with the recorder, wasn't it? It's me. I'm only passing on what they pay the dock crews. Please don't hand that over.", "I'd know that suit anywhere. Listen, I got into this for my sister's fare home. Give me an hour's start. Please."],
		"keep": {"label": "Hand over the recording", "stand": 1.0, "terms": [[true, "Full pay and standing"], [false, "They won't forget it"]], "say": "I thought we knew each other."},
		"take": {"label": "Warn them", "mult": 0.0, "sold": true, "terms": [[true, "The settlers will think the world of you"], [false, "No pay"], [false, "You break your word, and the client has less for you for a while"]],
			"say": "I owe you. We all do. I'm already gone."}},
	"medicine": {"types": [], "surface": ["convoy"], "not": ["husk"],
		"ask": ["Wait, please. The white crate is medicine. There's a town at the end of this road that's been waiting a month for it. Take the rest. Leave them that one.", "I only drive it! Listen, take what you like, but that crate's fever medicine, and there's a whole town down with it."],
		"keep": {"label": "Take everything", "terms": [[true, "Every crate goes to your hold"]], "say": "Then you can tell them why."},
		"take": {"label": "Leave it", "terms": [[true, "The town will remember it"], [false, "One crate less for you"]], "say": "Thank you. I'll drive it there myself if I have to push."}},
	"hush": {"types": [], "surface": ["salvage"], "not": [],
		"ask": ["You'll have seen my logs by now. I'd rather nobody else did. Forget what's on that box and there's more in it for you."],
		"keep": {"label": "Report the fraud", "stand": 3.0, "terms": [[true, "Full pay and good standing"]], "say": "You'll regret being clever."},
		"take": {"label": "Keep quiet", "extra": 0.4, "stand": -2.0, "terms": [[true, "40% more pay"], [false, "Standing lost: people talk"]], "say": "I knew you were sensible."}},
}
const TAKERS := ["Cass Orlo", "Red Maddy", "Finch Aldane", "Tove Sill"]
const COLONISTS := ["Ama Reyes", "Joss Tarn", "Dr. Lena Okoro"]
const CREWS := ["Foreman Dell", "Birdie Stanhope", "Marl Eckers"]
const INSURERS := ["Ilse Marrant", "Theo Quill"]
const OWNERS := ["Corin Stahl", "Vera Lund"]

## What the crowds make of it (galaxy/legacy.gd gossip(), deeds of kind
## "choice"): "<offer>:<answer>" -> [a line, what the person with them says].
const TALK := {
	"payoff:take": [["{a} walked free at {sys}. Somebody took the money.", "Look at the ship they came in. I wonder who."], ["They had {a} on their knees, and let them go.", "Everyone's got a price, then."]],
	"yield:keep": [["Whole gang marched off to the cells at {sys}. Not a scratch on them.", "That's how it should be done."]],
	"yield:take": [["They let that crew walk, out at {sys}. Just like that.", "Soft. Or clever. I can't tell."]],
	"hurt:keep": [["Carried them out on their back, somebody said. All the way.", "Under fire? That one there?"]],
	"poison:take": [["You heard about the wells? It was a freelancer sent the proof.", "My aunt lives there. Somebody ought to thank them."]],
	"client:found": [["That fixer everyone buried is alive. The one who was paid to do it lied.", "Don't look now. That's them."]],
	"prisoners:take": [["Went back for the prisoners with the fuse burning.", "Who does that? No, really, who does that?"]],
	"prisoners:keep": [["There were people locked in that bunker at {sys}.", "And somebody blew it anyway."]],
	"friend:take": [["Went one room further for a stranger's friend, at {sys}.", "I'd want that one with me."]],
	"ammo:take": [["Handed over their own magazines at {sys} and stood the last wave.", "And they're buying noodles like anybody else."]],
	"insurer:take": [["Sold the black box from under the owner's nose!", "To the insurers. That's cold."]],
	"contact:keep": [["They picked somebody up at {sys} last night. There was a recording.", "Somebody always talks. And somebody always listens."]],
	"contact:take": [["Got a warning just in time, at {sys}. Clean away.", "Whoever warned them won't have been paid for it."]],
	"medicine:keep": [["Somebody hit a convoy and took the medicine too. All of it.", "My cousin's in that town."]],
	"medicine:take": [["They robbed the whole convoy and left the medicine standing in the road.", "A thief with manners. I'll drink to that."]],
	"hush:keep": [["That wreck was scuttled for the money. A salvager turned them in.", "Good. My premiums are bad enough."]],
}

func _init(game):
	g = game
	auto = not g.smoke

func store_default() -> Dictionary:
	return {"broken": 0, "kept": 0, "freed": [], "truce": {}, "shut": {}, "dark": 0.0, "due": [], "seen": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

# ---------------------------------------------------------------- rolling

## Offers that can come up on a contract.
func pool(m: Dictionary) -> Array:
	var out: Array = []
	var sf := m.has("site_key")
	for k in TABLE:
		var d: Dictionary = TABLE[k]
		if str(m.get("type", "")) in (d.surface if sf else d.types) and not str(m.get("foe", "")) in d.not:
			out.append(k)
	return out

## ground.gd extras(): from the contract's own seed, so what the boards roll
## stays as it was. Named bosses, stories and the first fight never have one.
func roll(m: Dictionary):
	if not auto or m.has("named") or m.has("story_job") or m.has("warbase") or bool(m.get("tutorial", false)):
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash("dilemma:%d" % int(m.seed))
	if r.randf() < ODDS:
		var p := pool(m)
		if not p.is_empty():
			give(m, str(p[r.randi() % p.size()]))

func give(m: Dictionary, k: String):
	m.dil = k
	# (the rival crew of a vault is this one; nobody gives up with more coming)
	if (k == "split" and str(m.get("mtwist", "")) == "rival") or (k == "yield" and str(m.get("mtwist", "")) in ["rival", "reinforce"]):
		m.erase("mtwist")

## The offer still to come on a contract ("" when none, or it is answered).
func open_key(m: Dictionary) -> String:
	var k := str(m.get("dil", ""))
	return k if TABLE.has(k) and not m.has("dil_end") else ""

func _of(list: Array, m: Dictionary) -> String:
	return str(list[absi(int(m.get("seed", 0))) % list.size()])

## Who is talking, and what they look like on the card.
func speaker(k: String, m: Dictionary) -> Dictionary:
	var side: String = {"rust": "rust"}.get(str(m.get("foe", "")), "lantern")
	match k:
		"payoff", "client":
			return {"name": str(m.get("boss", "The boss")), "role": "leader", "side": side if k == "payoff" else "charter"}
		"yield":
			return {"name": "The last of them", "role": "", "side": side}
		"poison":
			return {"name": _of(COLONISTS, m), "role": "broker", "side": "colonies", "from": "Low Haven clinic"}
		"split":
			return {"name": _of(TAKERS, m), "role": "fixer", "side": "wreckwrights", "from": "Suit radio"}
		"prisoners":
			return {"name": "A prisoner", "role": "", "side": "frontier", "from": "By the relay core"}
		"friend":
			return {"name": "The engineer", "role": "", "side": "prospectors"}
		"ammo":
			return {"name": _of(CREWS, m), "role": "", "side": "prospectors", "from": "Outpost crew"}
		"insurer":
			return {"name": _of(INSURERS, m), "role": "broker", "side": "charter", "from": "Halden Mutual"}
		"contact":
			return {"name": _of(CREWS, m), "role": "", "side": "frontier", "from": "Someone you know"}
		"medicine":
			return {"name": "The driver", "role": "", "side": "frontier"}
		"hush":
			return {"name": _of(OWNERS, m), "role": "leader", "side": "charter", "from": "Your client"}
	return {"name": "One of them", "role": "", "side": "frontier"}

func ask(k: String, m: Dictionary) -> String:
	return _of(TABLE[k].ask, m)

func terms(k: String, end: String) -> Array:
	return TABLE[k][end].terms

func answer_of(m: Dictionary) -> Dictionary:
	var k := str(m.get("dil", ""))
	return TABLE[k][str(m.dil_end)] if TABLE.has(k) and m.has("dil_end") else {}

func answered(m: Dictionary, take: bool):
	m.dil_end = "take" if take else "keep"
	var s: Dictionary = st().seen
	var key := "%s:%s" % [str(m.dil), str(m.dil_end)]
	s[key] = int(s.get(key, 0)) + 1

# -------------------------------------------------------------------- pay

## What the contract pays with your answer, before any bonus objective.
func pay(m: Dictionary) -> float:
	var a := answer_of(m)
	var c := float(m.get("reward", 0.0))
	if a.is_empty():
		return c
	var k := float(a.get("mult", 1.0))
	if not bool(a.get("needs", false)) or bool(m.get("dil_ok", false)):
		k += float(a.get("extra", 0.0))
	return c if k == 1.0 else g.pay.tidy(c * k)

## You took someone else's money for it.
func sold(m: Dictionary) -> bool:
	return bool(answer_of(m).get("sold", false))

## ground.complete() hands over here when you did: the pay is theirs, and the
## client counts the job as failed.
func sell_out(m: Dictionary, loot_note := "") -> float:
	var p := pay(m)
	g.S.credits = float(g.S.credits) + p
	if g.get("loadout") != null:
		g.loadout.drop_boxes(str(m.get("id", "")))
	g.ground.st().active = {}
	g.ground._log(m, "failed")
	after(m)
	g.bus.emit_event("contract", {"id": "ground:%s" % str(m.get("id", "")), "kind": "ground", "state": "failed", "paid": true, "wi": int(m.wi), "illegal": bool(m.get("illegal", false)), "type": str(m.get("type", ""))})
	var who: Dictionary = speaker(str(m.dil), m)
	if g.get("goals") != null:
		g.goals.push_card({"kind": "debrief", "title": str(m.get("name", "Contract")), "from": str(who.name), "credits": p, "bonus": 0.0,
			"lines": [debrief(m)], "thanks": str(answer_of(m).say)})
	g.notify("Paid by %s: +%s CR%s" % [str(who.name), g.fmt(p), loot_note] if p > 0.0 else "%s got away, and nobody is paying you" % str(who.name), Color("#f6e3a6"))
	if m.has("run"):
		g.runs.on_ground(m, false)
	return p

## The line for the debrief card ("" when nobody asked you anything).
func debrief(m: Dictionary) -> String:
	var a := answer_of(m)
	if a.is_empty():
		return ""
	var t := "◆ Your choice: " + str(a.label).to_lower()
	if bool(a.get("needs", false)) and not bool(m.get("dil_ok", false)):
		return t + ", but they didn't get out"
	var d := pay(m) - float(m.get("reward", 0.0))
	return t if absf(d) < 1.0 else "%s (%s%s CR)" % [t, "+" if d > 0.0 else "-", g.fmt(absf(d))]

# ------------------------------------------------------------------ after

func _si(m: Dictionary) -> int:
	return g.db.system_of(int(m.wi))

## Standing with whoever runs the place, or in free space its organisations.
func _stand(m: Dictionary, n: float, why: String):
	if n == 0.0:
		return
	var si := _si(m)
	var f: String = g.reputation.station_faction(si)
	if f != "":
		g.reputation.change(f, n, why)
		return
	for k in g.orgs.present(si):
		if g.orgs.kind_of(k) != "syndicate":
			g.orgs.change(k, n * 8.0, why)

func _syndicates(m: Dictionary, n: float, why: String):
	for k in g.orgs.present(_si(m)):
		if g.orgs.kind_of(k) == "syndicate":
			g.orgs.change(k, n, why)

## The people out here remember it: one of their two leagues, and any other here.
func _settlers(m: Dictionary, why: String):
	var town := "frontier" if absi(int(m.seed)) % 2 == 0 else "colonies"
	for k in [town] + g.orgs.present(_si(m)).filter(func(x): return x != town and g.orgs.kind_of(x) == "settlement"):
		g.orgs.change(k, 90.0, why)

## The job is over and paid: what your answer leaves behind. A lawful job
## done as agreed also goes some way to mending your word.
func after(m: Dictionary):
	var s := st()
	var a := answer_of(m)
	if not bool(m.get("illegal", false)) and not sold(m) and int(s.broken) > 0:
		s.kept = int(s.kept) + 1
		if int(s.kept) >= MEND:
			s.kept = 0
			s.broken = int(s.broken) - 1
	if a.is_empty():
		return
	var si := _si(m)
	var key := "%s:%s" % [str(m.dil), str(m.dil_end)]
	var met := not bool(a.get("needs", false)) or bool(m.get("dil_ok", false))
	if met:
		_stand(m, float(a.get("stand", 0.0)), str(a.label).to_lower())
		if TALK.has(key):
			g.legacy.deed("choice", si, "", "", 1, key + "|" + str(m.get("boss", "")))
	if sold(m) and not bool(m.get("illegal", false)):
		break_word(si)
	match key:
		"payoff:take":
			s.freed.append({"name": str(m.get("boss", "Somebody")), "foe": str(m.foe), "t": now()})
			if (s.freed as Array).size() > FREED_MAX:
				s.freed.pop_front()
		"yield:take":
			s.truce[str(si)] = now() + TRUCE_T
		"poison:take":
			s.dark = now() + DARK_T
			_syndicates(m, -30.0, "kept a core from its buyer")
			_settlers(m, "sent proof of the poisoning")
		"contact:take":
			_settlers(m, "warned one of their own")
		"medicine:take":
			_settlers(m, "left a town its medicine")
		"client:take":
			var r := RandomNumberGenerator.new()
			r.seed = hash("found:%d" % int(m.seed))
			if r.randf() < FOUND:
				s.due.append({"t": now() + r.randf_range(FOUND_T[0], FOUND_T[1]), "name": str(m.get("boss", "The fixer")), "wi": int(m.wi), "back": roundf(float(m.reward) * 0.5)})

## You took a lawful client's job and sold it to someone else.
func break_word(si: int):
	var s := st()
	s.broken = int(s.broken) + 1
	s.kept = 0
	s.shut[str(si)] = now() + SHUT_T
	g.ground.st().made.legal = -99999.0      # the board they had for you goes too
	if int(s.broken) == BROKEN:
		g.notify("Word is out: your word is no good. Lawful clients keep their best jobs from you, and the Black Market has better ones", Color("#ff8a4a"))

## Is your word no good with lawful clients?
func cold() -> bool:
	return int(st().broken) >= BROKEN

## ground.gd: the tier of a new offer, and what it pays, with your name on it.
func tier_for(illegal: bool, tier: int) -> int:
	if not cold():
		return tier
	return mini(tier + 1, maxi(tier, g.ground.top_tier())) if illegal else maxi(1, tier - 1)

func pay_mult(illegal: bool) -> float:
	return (1.0 if not cold() else (BACK_PAY if illegal else COLD_PAY)) * g.runs.pay_mult(illegal)

## ground.offers(): a hub whose client you let down has one job fewer.
func board(key: String, si: int, out: Array):
	if key == "legal" and float(st().shut.get(str(si), 0.0)) > now() and out.size() > 1:
		for i in range(out.size() - 1, -1, -1):
			if not out[i].has("named"):
				out.remove_at(i)
				return

## Why the Back Room won't deal with you now ("" when it will).
func dark_text() -> String:
	var left := float(st().dark) - now()
	return "The Black Market isn't talking to you: try again in %d min" % ceili(left / 60.0) if left > 0.0 else ""

## A line for the contracts page about how your word stands ("" when fine).
func hub_text() -> String:
	var s := st()
	if cold():
		return "Your word is no good here: lawful clients keep their best jobs from you. %d more jobs done as agreed will help." % (MEND - int(s.kept))
	if float(s.shut.get(str(g.ground.system_here()), 0.0)) > now():
		return "A client here says you sold them out, so the hub has less for you for %d min." % ceili((float(s.shut[str(g.ground.system_here())]) - now()) / 60.0)
	return ""

## travel_events.gd: do the pirates here leave you be?
func truce(si: int) -> bool:
	return float(st().truce.get(str(si), 0.0)) > now()

## Someone you let go who could turn up on this contract ({} for nobody). As
## a friend or an enemy, from the contract's seed.
func returning(m: Dictionary) -> Dictionary:
	if not auto or m.is_empty() or m.has("dil") or m.has("named") or m.has("story_job") or m.has("site_key") or m.has("back") or m.has("run") or bool(m.get("tutorial", false)) or str(m.get("type", "")) == "beam":
		return {}
	var r := RandomNumberGenerator.new()
	r.seed = hash("back:%d" % int(m.seed))
	if r.randf() >= BACK_ODDS:
		return {}
	for f in st().freed:
		if now() - float(f.t) > BACK_AFTER:
			return {"who": f, "friend": r.randf() < 0.5}
	return {}

func returned(m: Dictionary, f: Dictionary):
	m.back = str(f.name)
	st().freed.erase(f)

## Now and then, in space: a client finds out.
func step():
	for d in st().due.duplicate():
		if now() < float(d.t):
			continue
		st().due.erase(d)
		st().dark = now() + DARK_T
		var back := minf(float(g.S.credits), float(d.back))
		g.S.credits = float(g.S.credits) - back
		g.legacy.deed("choice", g.db.system_of(int(d.wi)), "", "", 1, "client:found|" + str(d.name))
		_syndicates(d, -40.0, "faked a death")
		g.comms.say("Your client", "BLACK MARKET", "I saw %s this morning, eating breakfast. I've taken back half of what I paid you. Don't call for a while." % str(d.name), Color("#ff8a7a"), true)
		g.notify("The faked death came out: -%s CR, and the Black Market is shut to you for a while" % g.fmt(back), Color("#ff8a4a"))

## legacy.gd gossip(): lines for a choice, "<offer>:<answer>|<name>".
func talk(a: String) -> Array:
	return TALK.get(a.get_slice("|", 0), []).map(func(l): return [str(l[0]).replace("{a}", a.get_slice("|", 1)), str(l[1])])
