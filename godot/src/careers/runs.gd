extends RefCounted
## Linked runs (mission overhaul stage 3, Dec 2026). Reached as g.runs. A run
## is three jobs from one person, then a fight with a named boss
## (onfoot/bosses.gd). How each job goes changes the next one and the fight.
##
##  * A contact calls on the radio once you have done enough on-foot work and
##    you are in the boss's region. The run is then a card in the Contracts
##    app (entries(), drawn by ui/run_card.gd): the next job is shown, the
##    ones after it are blank. You start each job from the card, whenever you
##    like. One run at a time; dropping one puts it back to "called".
##  * A job is an ordinary contract with `run` (a RUNS key) and `run_step` on
##    it: on foot, on a planet or in a city through ground.gd's one slot, in
##    space through jobs.gd. ground.gd, economy.gd, jobs.gd and dilemmas.gd
##    tell on_ground() / on_space() how it ended, and put_back() when you
##    abandoned it. A failed or skipped job costs its pay and what it would
##    have given you; the run goes on.
##  * What is kept of each job (r.res): ok, heat (-1 nobody noticed you, 0, 1
##    the whole place did), alive (you took someone alive), letgo (who you let
##    walk). effects() turns them into what waits at the end, arm() writes
##    that on the boss's contract as run_fx, and stations/site_run.gd plays it.
##  * Finishing pays half of what the jobs paid, once more, and leaves you the
##    contact (PERKS).
##
## State, S.runs (store): runs {key: {state "called" | "on" | "done", step,
## home, seed, at [a place per job], res, job {kind, id}, paid}}, next (when
## somebody may call again).

const COL := Color("#ffce69")
const STEPS := 3
const CALL_EVERY := 3.0          # s between looks at who could call
const CALL_GAP := 420.0          # s between two calls
const BONUS := 0.5               # of what the jobs paid, on finishing
const QUIET := 0.4               # share of the guards who saw you, or fewer: nobody noticed
const LOUD := 0.8                # or more: everybody did
const GUARDS := 0.25             # fewer (or more) guards at the end per quiet (or loud) job
const GUARDS_MAX := 0.5
const WEAK := 0.85               # the boss's health when somebody told you where to hit
const HUNT_MIN := 2.0            # payscale minutes a hunter sent after you asks for

## who: a PEOPLE key. help: [the job it comes from, "ok" | "alive" | "quiet",
## what it does (site_run.gd), the card's line]. call, take, last, end: what
## the contact says when they ring, when you say yes, before the boss and after.
## voice: how they take each kind of result.
##
## A job: at "orbit" (a station or cave in space), "city", "space" (jobs.gd)
## or a list of landing site kinds; type (ground.gd TYPES, SURFACE_TYPES, or
## a jobs.gd kind). sneak: whether being seen counts. alive: what counts as
## taking someone alive ("caught" a runner, a ship's "captain", an "offer"
## you answered, or "ok": getting them there). dil: the offer you will get.
const RUNS := {
	"ivy": {"who": "sorrel", "name": "The Grave Robber", "help": [2, "ok", "map", "The archivists drew you a map: nobody waits in her side tunnels"],
		"call": "Pilot. Ivy Sorrow has been digging up the Veil's dead and selling what she finds, and now she has taken three of my archivists. I need someone who can follow a thread. Interested?",
		"take": "Good. She sells through a buyer in the city. Start there.",
		"last": "That's everyone who stood between you and her. She's gone to ground in the caves. Finish it.",
		"end": "It's done, then. The dead can lie still. You'll find our clients pay you a little better from now on.",
		"voice": {"quiet": "And nobody knows you were there. Beautifully done.", "loud": "I heard about it before you called. So will she.", "alive": "Alive! They're already talking. That will help.",
			"letgo": "You let them go. I hope you know what you're doing.", "failed": "That door is shut, then. We carry on without it."},
		"steps": [
			{"name": "Follow her buyer", "at": "city", "type": "tail", "foe": "bandit", "sneak": true,
				"desc": "Ivy Sorrow's buyer is shopping for her in %s. Pick them out of the market crowd, follow them without being seen, and record who they meet.",
				"brief": "Her buyer doesn't know your face. Keep it that way.", "won": "The recording names a dead station. Her diggers are living on it."},
			{"name": "Clear her diggers out", "at": "orbit", "type": "clear", "theme": "derelict", "foe": "bandit", "alive": "offer", "dil": "yield", "who": "Ivy's foreman",
				"place": ["Saint Corvin", "The Ossuary", "Lamplight Ring"],
				"desc": "Ivy Sorrow's diggers sleep at %s, a dead station with the graves already emptied. Clear them out. Some of them may know where she keeps her prisoners.",
				"brief": "They're diggers, not soldiers. If they lay down their arms, one of them might talk.", "won": "Her camp books were still there. My people are in a cave, alive."},
			{"name": "Free the archivists", "at": "orbit", "type": "hostage", "theme": "cave", "foe": "bandit", "sneak": true, "place": ["The Reading Room", "Candle Deep", "The Long Shelf"],
				"desc": "Three weeks underground at %s, sorting stolen relics for Ivy Sorrow. Cut the archivists loose and walk them out alive.",
				"brief": "Go softly. She'll kill them before she loses them.", "won": "They're safe. And they have been drawing maps of her tunnels the whole time."}]},
	"dax": {"who": "dunne", "name": "The Unpaid Toll", "help": [1, "alive", "lights", "His captain told you how to turn the lights on: the power is up and the turrets sleep"],
		"call": "Warden-General Dunne. Dax Hollow has taken nine ships out of my Narrows this season. My wardens fly in formation and he can smell it. You don't. Want the work?",
		"take": "He's after a convoy leaving today. Be beside it when he comes.",
		"last": "He has nothing left but the ship he's standing on. Go and collect.",
		"end": "Nine ships, paid in full. My gates are open to you, pilot. No toll. Not ever.",
		"voice": {"quiet": "Not one alarm. I've wardens who could learn from you.", "loud": "They heard you three systems over. Expect him to be ready.", "alive": "A prisoner. Good. I like a man who can still answer questions.",
			"letgo": "You let them walk out of my Narrows? On your head, then.", "failed": "We lost that one. He'll be laughing. Let's stop him laughing."},
		"steps": [
			{"name": "Guard the freighters", "at": "space", "type": "convoy", "text": "Dax Hollow is hunting a convoy of %d freighters. Fly with it out to the rim of %s: %d must get through",
				"brief": "He takes the slowest one first. Stay close.", "won": "They're through. One of his raiders limped home, and we followed it to his second ship."},
			{"name": "Board his second ship", "at": "space", "type": "jumpers", "board": true, "cls": "corvette", "escorts": 1, "target": "Lio Sant", "alive": "captain",
				"text": "Dax Hollow's second ship, under Lio Sant, is waiting off the rim of %s. Cripple it, board it and take the captain",
				"brief": "Cripple it, don't burst it. Lio Sant knows how Dax rigs a dead ship. I want that captain breathing.", "won": "That's his second ship gone. And its log says where he left his last prize, with the crew still in it."},
			{"name": "Rescue the crew", "at": "orbit", "type": "rescue", "theme": "derelict", "foe": "bandit", "sneak": true, "place": ["The Good Penny", "Marigold Ann", "The Fair Copy"],
				"desc": "Dax Hollow stripped the %s and left her crew aboard with his men. Reach them and get them out.",
				"brief": "There are people in there who paid their toll. Bring them home.", "won": "Every one of them accounted for. Now we know the inside of his kind of ship."}]},
	"tinman": {"who": "kell", "name": "Melting Down the Tinman", "help": [0, "ok", "charge", "The yard cut you a charge: your first grenade on him cracks his plate"],
		"call": "Kell, at the Foundry. The Tinman melts down my yards and sells me back the scrap. I'd go myself, but I'm told I'm needed here. You look like you can hold a door. Yes?",
		"sour": {"keelyard_sold": "Kell. You sold my press plans, and I've not forgotten. But the Tinman is melting down my yards, and you're the one who can hold a door. Do this and we're even. Not friends. Even."},
		"take": "His raiders are on their way to one of my yards right now. Hold it.",
		"last": "No ships, no buyer, no friends. Just him and that plate. Go and open him up.",
		"end": "Ha! I heard it from here. You need anything in Clan space, it's cheaper for you now. My word on it.",
		"voice": {"quiet": "Quiet as a cold forge. I like that.", "loud": "You made enough noise to wake the dead furnaces. He knows you're coming.", "alive": "Still breathing? Good. I've some questions about my steel.",
			"letgo": "You let them run. In my yard we'd call that slag.", "failed": "That one cracked. Never mind. We cast it again."},
		"steps": [
			{"name": "Hold the yard", "at": "orbit", "type": "defend", "foe": "rust", "place": ["Yard Eleven", "The Old Anvil", "Hammerfall"],
				"desc": "The Tinman's raiders are coming for the steel at %s. Hold the yard through every wave.",
				"brief": "Hold the door. My welders will do something for you if they live.", "won": "The yard's standing. They've cut you a charge for thick plate. Now, his buyer."},
			{"name": "Run down his buyer", "at": "city", "type": "chase", "foe": "rust", "alive": "caught", "who": "The scrap buyer",
				"desc": "The Tinman's scrap buyer is in %s with a bag of receipts, and will run at the sight of you. Catch them before they're out of town. Alive, they can tell you where his plate is thin.",
				"brief": "Fast little thing. Don't shoot, I want to talk to them.", "won": "Got the receipts. He has ships on the rim, watching the way to his bunker."},
			{"name": "Break his guard ships", "at": "space", "type": "jumpers", "escorts": 2, "target": "Old Rivet", "text": "Old Rivet's ships guard the way to the Tinman's bunker, on the outer rim of %s. Break them",
				"brief": "Bolted-together junk, most of it. Hit it until it stops.", "won": "The way's open. He's alone in there with his scrap."}]},
	"vesna": {"who": "merriweather", "name": "The Turncoat Scout", "help": [2, "quiet", "asleep", "Nobody raised the alarm: she'll be asleep. Stay quiet"],
		"call": "Joss Merriweather, for the Gulf Pact. A scout called Sanna Kroll sold our roads to raiders, and folk died on them. She sees everyone coming. I'm hoping she hasn't seen you. Will you help us?",
		"take": "Bless you. There's a ship down with our road maps in it. She wants them too, so hurry.",
		"last": "No maps, no scout, and a witness on the train. She's camped for the night. Go gently, or go loaded.",
		"end": "The roads are quiet tonight. When you fly against pirates, look beside you. One of ours will be there.",
		"voice": {"quiet": "Like you were never there. My grandmother hunted like that.", "loud": "Half the Gulf saw those lights. She'll have her rifles out.", "alive": "Alive, and willing to say so out loud. That's worth more than a bullet.",
			"letgo": "You showed mercy. It comes back, one way or the other.", "failed": "Well. The weather turns. On to the next."},
		"steps": [
			{"name": "Reach the crash first", "at": ["crash"], "type": "salvage", "twist": "rival", "foe": "",
				"desc": "The Gulf Pact's survey ship is down at %s on %s with their road maps in its black box. Cut the box and two parts out before Sanna Kroll's crew does.",
				"brief": "She'll have a crew on the way. Get the box first.", "won": "Our roads are safe. And someone who used to carry her messages wants to talk."},
			{"name": "Walk the witness", "at": "city", "type": "witness", "foe": "bandit", "alive": "ok", "who": "The witness",
				"desc": "Somebody who carried Sanna Kroll's messages is hiding in the housing at %s. Walk them to the mag-train. People have been hired to stop them, and they look like anyone else.",
				"brief": "They're frightened, and they're right to be. Stay near them.", "won": "On the train, and talking. She has a scout who watches the way in."},
			{"name": "Take her scout by night", "at": ["camp", "bunker"], "type": "bounty", "foe": "", "night": true, "sneak": true, "alive": "offer", "dil": "payoff", "boss": "Pell Marrow",
				"desc": "Pell Marrow keeps watch for Sanna Kroll at %s on %s. Go in after dark. If the alarm goes up here, she'll hear it.",
				"brief": "Pell sleeps light. If it's loud, Sanna will know by morning.", "won": "Then there's nobody left to warn her."}]},
	"king": {"who": "listener", "name": "The Voice in the Storm", "help": [0, "ok", "turned", "The recording has his old voice on it: some of his followers will turn on him"],
		"call": "You don't know me. I listen. There's a voice in the Maelstrom that dead crews are answering, and it calls itself a king. I'd like it to stop. You'd be paid, of course.",
		"take": "First, find where it comes from. Bring me a recording.",
		"last": "I know that voice now. It was a man, once, before he climbed into a Vharr vat. Play him his own recording and see who still kneels.",
		"end": "Silence. You've no idea how lovely that is. Come to the Back Room. I'll see they pay you properly.",
		"voice": {"quiet": "I was listening for you, and I heard nothing. That's praise.", "loud": "Oh, I heard that. So did he.", "alive": "A living voice out of that place. Rare. Useful.",
			"letgo": "Interesting. I wonder who they'll call first.", "failed": "Static, then. We'll do without."},
		"steps": [
			{"name": "Trace the signal", "at": "space", "type": "salvage", "label": "SIGNAL", "text": "A voice is calling from the Maelstrom, off the rim of %s. Hold your ship close to it until you have it all recorded",
				"brief": "Hold still beside it, and don't answer it.", "won": "There. Under the words, there's an older voice. Keep that recording."},
			{"name": "Find the lost crew", "at": "orbit", "type": "rescue", "theme": "derelict", "foe": "husk", "sneak": true, "place": ["Kittiwake Station", "Relay Marguerite", "The Low Bell"],
				"desc": "%s answered the voice a week ago and has not spoken since. Husks are aboard. Some of the crew may still be themselves. Get them out.",
				"brief": "One of them is still tapping on a pipe. I can hear it.", "won": "They say he makes them kneel, and then he makes them forget. There's a relay that carries his voice."},
			{"name": "Silence the relay", "at": "orbit", "type": "escort", "theme": "derelict", "foe": "husk", "place": ["Choir Relay", "Hollow Mast", "The Throat"],
				"desc": "The king's voice is carried by the relay at %s. Take an engineer in to cut it off, and get them back out alive.",
				"brief": "She has twelve minutes of work and no gun. Stand in front of her.", "won": "He's shouting into an empty room now. Go and see him."}]},
}

## What the contact does for you once their run is finished.
const PERKS := {
	"ivy": "The Archivist puts your name forward: lawful on-foot work pays 10% more",
	"dax": "Dunne's gates are open to you: no gate tolls",
	"tinman": "Kell's word: 8% off at stations the Clans run",
	"vesna": "A Gulf Pact ship flies with you on bounties and convoys",
	"king": "The Listener speaks for you: Back Room work pays 15% more",
}
const LAWFUL := 1.10
const HIDDEN := 1.15
const CLAN_OFF := 0.08
const TELLS := ["payoff", "yield", "contact"]      # offers where you jail someone or let them walk

var g
var store_key := "runs"
var auto := true                 # contacts call by themselves (off in the smoke tests)
var wait := CALL_EVERY
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"runs": {}, "next": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func rec(key: String) -> Dictionary:
	return st().runs.get(key, {})

func state(key: String) -> String:
	return str(rec(key).get("state", ""))

func now() -> float:
	return float(g.S.get("play_time", 0.0))

## The run you are on ("" for none).
func current() -> String:
	for k in RUNS:
		if state(k) == "on":
			return k
	return ""

func boss(key: String) -> Dictionary:
	return g.bosses.TABLE[key]

func who(key: String) -> String:
	return g.people.name_of(str(RUNS[key].who))

func steps(key: String) -> Array:
	return RUNS[key].steps

func step_def(key: String, i: int) -> Dictionary:
	return steps(key)[i] if i >= 0 and i < STEPS else {}

func say(key: String, text: String):
	g.comms.say(who(key), "Secure channel", text, COL)

# -------------------------------------------------------------- the call

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = CALL_EVERY
	_sync()
	if auto and current() == "" and now() >= float(st().next) and not g.scenes.in_mode() and not g.scenes.busy() and not g.combat.flag_down() and not g.law.in_prison():
		var ks := callers(g.ground.system_here())
		if not ks.is_empty():
			call_you(ks[rng.randi() % ks.size()], g.ground.system_here())

## Whose contact would ring you in system si: their boss works here, and you
## have the jobs and the ship for them.
func callers(si: int) -> Array:
	return RUNS.keys().filter(func(k): return state(k) == "" and int(g.ground.st().done) >= int(boss(k).need) and g.ground.tier_lock(boss(k)) == "" and g.bosses.homes(k).has(si))

## What they say when they ring: `sour` {story flag: line} when you wronged them.
func call_line(key: String) -> String:
	var sour: Dictionary = RUNS[key].get("sour", {})
	for f in sour:
		if g.story.flag(str(f)):
			return str(sour[f])
	return str(RUNS[key].call)

func call_you(key: String, si: int):
	st().runs[key] = {"state": "called", "step": 0, "home": si, "seed": rng.randi() & 0x7fffffff, "at": [], "res": [], "job": {}, "paid": 0.0}
	st().next = now() + CALL_GAP
	say(key, call_line(key))
	g.notify("%s is calling about %s. See Contracts" % [who(key), str(boss(key).name)], COL)

## Why you can't take it on now ("" when you can).
func lock(key: String) -> String:
	var c := current()
	return "" if c == "" or c == key else "Finish the run against %s first" % str(boss(c).name)

func take(key: String) -> bool:
	if state(key) != "called" or lock(key) != "":
		return false
	var r := rec(key)
	r.merge({"state": "on", "step": 0, "at": [], "res": [], "job": {}, "paid": 0.0}, true)
	_reveal(key)
	say(key, str(RUNS[key].take))
	return true

## Walk away from it. The contact keeps the offer open, from the beginning.
func drop(key: String):
	if state(key) != "on":
		return
	_end_job(key)
	var r := rec(key)
	r.merge({"state": "called", "step": 0, "at": [], "res": [], "job": {}, "paid": 0.0}, true)
	g.notify("%s will find you if you change your mind" % who(key), COL)

func _end_job(key: String):
	var j: Dictionary = rec(key).job
	if j.is_empty():
		return
	rec(key).job = {}
	if str(j.kind) == "ground":
		g.ground.abandon()
	else:
		g.economy.abandon(int(j.id))

# ------------------------------------------------------------- the jobs

## The systems a run's jobs are in: where it started and one jump round it.
func near(home: int) -> Array:
	var out: Array = [home]
	for si in range(g.db.systems.size()):
		if si != home and g.galaxy.route(home, si, false).size() == 2 and not worlds(si).is_empty():
			out.append(si)
	return out

func worlds(si: int) -> Array:
	return range(g.db.planets.size()).filter(func(i): return g.db.system_of(i) == si and g.jobs.world_ok(i) and g.progress.planet_open(i))

## Landing sites in system si a job can use.
func _sites(sd: Dictionary, si: int) -> Array:
	var kinds: Array = ["city"] if str(sd.at) == "city" else sd.at
	return g.sites.sites_in_system(si).filter(func(x): return kinds.has(str(x.kind)) and not x.get("story", false) and (str(sd.at) == "city" or str(x.get("foe", "")) != "") and g.progress.planet_open(g.sites.planet_of(x)))

## Settle where the job you have reached is, once, so its card can say.
func _reveal(key: String):
	var r := rec(key)
	var i := int(r.step)
	if i >= STEPS or (r.at as Array).size() > i:
		return
	var sd := step_def(key, i)
	var d := RandomNumberGenerator.new()
	d.seed = hash("run:%s:%d:%d" % [key, int(r.seed), i])
	var spots: Array = []
	for si in near(int(r.home)):
		if str(sd.at) in ["orbit", "space"]:
			for wi in worlds(si):
				spots.append({"wi": wi})
		else:
			for x in _sites(sd, si):
				spots.append({"wi": g.sites.planet_of(x), "site_key": str(x.key)})
	r.at.append(spots[d.randi() % spots.size()] if not spots.is_empty() else {})

func tier(key: String, i: int) -> int:
	var t := int(boss(key).tier)
	return t if i >= STEPS - 1 else maxi(1, t - 1)

## Why the job on the card can't be started ("" when it can).
func start_lock(key: String) -> String:
	var r := rec(key)
	var i := int(r.step)
	if i < STEPS and (r.at[i] as Dictionary).is_empty():
		return "There is nowhere to do this one now. Skip it"
	var sp: bool = i < STEPS and str(step_def(key, i).at) == "space"
	if sp and g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	if not sp and not g.ground.active().is_empty():
		return "Finish your on-foot contract first"
	return g.ground.tier_lock({"tier": tier(key, i)})

## Take the job on the card.
func start(key: String) -> bool:
	var r := rec(key)
	if state(key) != "on" or not (r.job as Dictionary).is_empty() or start_lock(key) != "":
		return false
	var i := int(r.step)
	if i >= STEPS:
		var b := finale(key)
		if b.is_empty():
			g.notify("%s has moved on. Try again in a while" % str(boss(key).name), COL)
			return false
		_take_ground(key, b)
		return true
	var sd := step_def(key, i)
	if str(sd.at) == "space":
		var o := make_space(key, i)
		r.job = {"kind": "space", "id": int(o.id)}
		g.S.contracts.active.append(o)
		g.jobs.record(o, "taken")
		g.jobs.on_accept(o)
	else:
		_take_ground(key, make_ground(key, i))
	say(key, str(sd.brief))
	return true

func _take_ground(key: String, m: Dictionary):
	rec(key).job = {"kind": "ground", "id": str(m.id)}
	g.ground.st().active = m
	g.ground.armed = true
	g.ground._log(m, "taken")
	g.notify("Contract accepted: " + str(m.name), Color("#8fe07a"))

func make_ground(key: String, i: int) -> Dictionary:
	var r := rec(key)
	var sd := step_def(key, i)
	var at: Dictionary = r.at[i]
	var gr = g.ground
	var ty := str(sd.type)
	var t := tier(key, i)
	gr.st().seq = int(gr.st().seq) + 1
	var m := {"id": "g%d" % int(gr.st().seq), "type": ty, "illegal": false, "foe": str(sd.foe), "tier": t, "wi": int(at.wi),
		"seed": rng.randi() & 0x7fffffff, "run": key, "run_step": i, "name": "%s: %s" % [str(boss(key).name), str(sd.name)]}
	if at.has("site_key"):
		var s: Dictionary = g.sites.site(str(at.site_key))
		m.merge({"site": str(s.name), "site_key": str(s.key), "reward": gr.surface_pay(t, float(gr.SURFACE_TYPES[ty].pay))})
		if str(m.foe) == "":
			m.foe = str(s.foe)
		m.desc = str(sd.desc) % (str(s.name) if str(sd.at) == "city" else [str(s.name), g.sites.body_name(s)])
	else:
		m.site = str(sd.place[int(r.seed) % sd.place.size()])
		m.desc = str(sd.desc) % str(m.site)
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(t) * float(gr.TYPES[ty].pay)))
	for f in ["theme", "night", "boss"]:
		if sd.has(f):
			m[f] = sd[f]
	gr.extras(m)
	if sd.has("dil"):
		m.erase("dil")
		if str(m.foe) != "husk":
			g.dilemmas.give(m, str(sd.dil))
	if sd.has("twist"):
		m.mtwist = str(sd.twist)
	return m

func make_space(key: String, i: int) -> Dictionary:
	var sd := step_def(key, i)
	var jb = g.jobs
	var kind := str(sd.type)
	var ti: int = clampi(tier(key, i) - 1, 0, jb.TOP)
	var wi := int(rec(key).at[i].wi)
	var c: Dictionary = g.S.contracts
	var o := {"id": int(c.get("next", 1)), "faction": str(g.people.def(str(RUNS[key].who)).side), "kind": kind, "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "", "tier": ti}
	c.next = int(o.id) + 1
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * ti)}
	jb.make(o, reward, top)
	# its own place, foe and pay in place of the board's roll
	o.merge({"tier": ti, "planet": wi, "site": jb.rim_pos(wi), "foe": g.conflicts.PIRATES, "run": key, "run_step": i, "who": str(RUNS[key].who), "brief": str(sd.brief),
		"cname": "%s: %s" % [str(boss(key).name), str(sd.name)]}, true)
	reward.items = {}
	reward.erase("blueprint")
	reward.credits = g.pay.tidy(g.pay.job_pay(ti, float(jb.MINUTES[kind]) * jb.travel_mult(wi)))
	o.reward = reward
	var place: String = jb.place_name(wi)
	match kind:
		"jumpers":
			o.cls = str(sd.get("cls", jb.JUMPER_CLASS[ti]))
			o.escorts = int(sd.get("escorts", jb.JUMPER_ESCORTS[ti]))
			o.target = str(sd.target)
			o.text = str(sd.text) % place
			if sd.get("board", false):
				o.board = true
				o.erase("bonus")
		"convoy":
			o.n = jb.CONVOY_SHIPS[ti]
			o.need = jb.CONVOY_NEED[ti]
			o.waves = jb.CONVOY_WAVES[ti]
			o.text = str(sd.text) % [int(o.n), place, int(o.need)]
		_:
			o.time = jb.SALVAGE_TIME[ti]
			o.text = str(sd.text) % place
	if sd.has("label"):
		o.label = str(sd.label)
	return o

## The fight at the end: the boss's own contract, with what your jobs did.
func finale(key: String) -> Dictionary:
	var m: Dictionary = g.bosses.make(key, int(rec(key).home))
	if m.is_empty():
		return m
	m.run = key
	m.run_step = STEPS
	return arm(key, m)

# --------------------------------------------------------- how a job ended

func _mine(d: Dictionary) -> bool:
	return state(str(d.get("run", ""))) == "on" and int(rec(str(d.run)).step) == int(d.run_step)

func on_ground(m: Dictionary, done: bool, pay := 0.0):
	if not _mine(m):
		return
	var key := str(m.run)
	if int(m.run_step) >= STEPS:
		if done:
			_finish(key)
		else:
			put_back(m)
		return
	var sd := step_def(key, int(m.run_step))
	var end := str(m.get("dil_end", "")) if str(m.get("dil", "")) in TELLS else ""
	var res := {"ok": done, "heat": heat(m, sd) if done or end != "" else 0, "alive": false, "letgo": ""}
	match str(sd.get("alive", "")):
		"caught":
			res.alive = done and bool(m.get("caught", false))
		"ok":
			res.alive = done
	if end == "keep" and done:
		res.alive = true
	elif end == "take":
		res.letgo = str(sd.get("who", m.get("boss", "Somebody")))
	_result(key, res, pay if done else 0.0)

func on_space(o: Dictionary, done: bool, pay := 0.0):
	if _mine(o):
		_result(str(o.run), {"ok": done, "heat": 0, "alive": done and bool(o.get("alive", false)), "letgo": ""}, pay if done else 0.0)

## Abandoned: the job is back on the card.
func put_back(d: Dictionary):
	if _mine(d):
		rec(str(d.run)).job = {}

## -1: hardly anyone saw you. 1: everybody did, or the alarm went up. Only
## jobs that can be done quietly count.
func heat(m: Dictionary, sd: Dictionary) -> int:
	if not sd.get("sneak", false):
		return 0
	if str(sd.type) == "tail":
		return 1 if m.get("made", false) or m.get("hot", false) else -1
	if m.get("run_alarm", false):
		return 1
	var k := float(m.get("run_seen", 0.0))
	return -1 if k <= QUIET else (1 if k >= LOUD else 0)

func skip(key: String):
	if state(key) != "on" or int(rec(key).step) >= STEPS:
		return
	_end_job(key)
	_result(key, {"ok": false, "heat": 0, "alive": false, "letgo": ""}, 0.0)

func _result(key: String, res: Dictionary, pay: float):
	var r := rec(key)
	var i := int(r.step)
	r.res.append(res)
	r.job = {}
	r.step = i + 1
	r.paid = float(r.paid) + pay
	var v: Dictionary = RUNS[key].voice
	var bits: Array = [str(step_def(key, i).won) if bool(res.ok) else str(v.failed)]
	if str(res.letgo) != "":
		bits.append(str(v.letgo))
	elif res.alive:
		bits.append(str(v.alive))
	if int(res.heat) != 0:
		bits.append(str(v.quiet if int(res.heat) < 0 else v.loud))
	if i + 1 >= STEPS:
		bits.append(str(RUNS[key].last))
	say(key, " ".join(bits))
	if int(res.heat) > 0:
		_send_hunter(key)
	if int(r.step) < STEPS:
		_reveal(key)
	g.notify("%s: %s. The next job is in Contracts" % [str(RUNS[key].name), "job done" if bool(res.ok) else "job lost, but the run goes on"], COL)

## They know your name now, and may send someone (flight/ambush.gd).
func _send_hunter(key: String):
	var te: Dictionary = g.travel_events.st()
	if (te.get("debt", {}) as Dictionary).is_empty():
		te.debt = {"why": "the trouble you gave %s" % str(boss(key).name), "sum": g.pay.job_pay(g.pay.flying_rank(), HUNT_MIN), "at": float(te.clock), "by": key}

func bonus(key: String) -> float:
	return g.pay.tidy(float(rec(key).get("paid", 0.0)) * BONUS)

func _finish(key: String):
	var r := rec(key)
	var b := bonus(key)
	r.state = "done"
	r.job = {}
	st().next = now() + CALL_GAP
	if b > 0.0:
		g.earn(b)
	say(key, str(RUNS[key].end))
	g.goals.push_card({"kind": "debrief", "title": str(RUNS[key].name), "from": who(key), "credits": b, "bonus": 0.0,
		"lines": ["✓ %s is finished" % str(boss(key).name), "★ " + str(PERKS[key])], "thanks": str(RUNS[key].end)})
	g.notify("Run finished: +%s CR. %s" % [g.fmt(b), str(PERKS[key])], COL)

## A job that went some other way (an old save, a cleared slot) goes back on
## the card.
func _sync():
	var key := current()
	if key == "":
		return
	var j: Dictionary = rec(key).job
	if j.is_empty():
		return
	if str(j.kind) == "ground":
		if str(g.ground.active().get("id", "")) != str(j.id):
			rec(key).job = {}
	elif not g.S.contracts.active.any(func(o): return int(o.id) == int(j.id)):
		rec(key).job = {}

# ------------------------------------------------- what you take to the end

## [{id, good, text}] from the jobs so far, for the card and arm().
func effects(key: String) -> Array:
	var out: Array = []
	var res: Array = rec(key).get("res", [])
	var nm := str(boss(key).name)
	var net := 0
	for x in res:
		net -= int(x.heat)
	if net > 0:
		out.append({"id": "fewer", "n": net, "good": true, "text": "%s isn't expecting you: fewer guards, no surprises" % nm})
	elif net < 0:
		out.append({"id": "more", "n": -net, "good": false, "text": "%s knows your name: more guards, and more on the way" % nm})
	if res.any(func(x): return x.alive):
		out.append({"id": "weak", "n": 1, "good": true, "text": "Someone you took alive told you where to hit %s" % nm})
	var h: Array = RUNS[key].help
	if res.size() > int(h[0]):
		var x: Dictionary = res[int(h[0])]
		var got: bool = {"ok": x.ok, "alive": x.alive, "quiet": x.ok and int(x.heat) < 0}[str(h[1])]
		if got:
			out.append({"id": str(h[2]), "n": 1, "good": true, "text": str(h[3])})
		elif str(h[2]) == "asleep" and int(x.heat) > 0:
			out.append({"id": "snipers", "n": 2, "good": false, "text": "She heard the alarm: she has snipers out"})
	for x in res:
		if str(x.letgo) != "":
			out.append({"id": "letgo", "n": 1, "good": true, "who": str(x.letgo), "text": "%s walked free, and hasn't forgotten you" % str(x.letgo)})
	return out

## Does the one you let go turn up to help, or go straight to the boss?
func returns(key: String) -> bool:
	return hash("letgo:%d" % int(rec(key).seed)) % 2 == 0

## Write what your jobs did on the boss's contract, for site_run.gd.
func arm(key: String, m: Dictionary) -> Dictionary:
	var fx := {}
	for x in effects(key):
		match str(x.id):
			"fewer":
				fx.guards = -minf(GUARDS_MAX, GUARDS * int(x.n))
				m.erase("mtwist")
			"more":
				fx.guards = minf(GUARDS_MAX, GUARDS * int(x.n))
				m.mtwist = "reinforce"
			"letgo":
				if returns(key):
					fx.ally = str(x.who)
				else:
					fx.warned = str(x.who)
			_:
				fx[str(x.id)] = int(x.n)
	if fx.has("turned") and str(m.get("mtwist", "")) == "rival":
		m.mtwist = "reinforce"       # one crew switching sides is enough to follow
	if fx.has("warned"):
		fx.guards = minf(GUARDS_MAX, float(fx.get("guards", 0.0)) + GUARDS)
		if fx.has("asleep"):
			fx.erase("asleep")
	if fx.has("lights"):
		m.powered = true
	m.run_fx = fx
	return m

# ------------------------------------------------- the contact, afterwards

func perk(key: String) -> bool:
	return state(key) == "done"

## Times the pay of an on-foot offer (dilemmas.pay_mult).
func pay_mult(illegal: bool) -> float:
	if illegal:
		return HIDDEN if perk("king") else 1.0
	return LAWFUL if perk("ivy") else 1.0

func discount(fac: String) -> float:
	return CLAN_OFF if fac == "rust" and perk("tinman") else 0.0

func ally_for(o: Dictionary) -> String:
	return "frontier" if perk("vesna") and str(o.get("kind", "")) in ["jumpers", "convoy"] and str(o.get("foe", "")) != "frontier" else ""

# --------------------------------------------------------- Contracts app

func entries(app) -> Array:
	var out: Array = []
	for k in RUNS:
		var key: String = k
		var s := state(key)
		if s != "called" and s != "on":
			continue
		var r := rec(key)
		var i := int(r.step)
		var on := s == "on"
		var e: Dictionary = app._e("run:" + key, "onfoot", "%s: %s" % [str(RUNS[key].name), str(boss(key).name)],
			"%s CR  •  a favour" % g.fmt(bonus(key)) if on else "3 jobs and a boss", ("Job %d of 4" % (i + 1)) if on else "A run for " + who(key), on)
		e.run = key
		e.gm = {"named": key}
		e.sig = true
		e.tier = int(boss(key).tier) - 1
		e.foot = true
		if not on:
			e.desc = "\"%s\"" % str(RUNS[key].call)
			e.lock = lock(key)
			if e.lock == "":
				e.accept = func(): take(key)
			out.append(e)
			continue
		var busy: bool = not (r.job as Dictionary).is_empty()
		e.desc = _card_desc(key, i)
		if i < STEPS and not (r.at[i] as Dictionary).is_empty():
			e.where = _where(key, i)
			e.jumps = g.jobs.jumps(int(g.S.current), int(r.at[i].wi))
		elif i >= STEPS:
			e.where = str(g.db.systems[int(r.home)].name)
		e.extra = []
		if not busy:
			e.lock = start_lock(key)
			if e.lock == "":
				e.extra.append(["START THIS JOB", func(): _press(func(): start(key)), "Take it now. Other work can wait beside it"])
		if i < STEPS:
			e.extra.append(["Skip it", func(): _press(func(): skip(key)), "The run goes on without this job's pay or what it would have given you"])
		e.abandon = func(): drop(key)
		out.append(e)
	return out

func _press(f: Callable):
	f.call()
	if not g.smoke:
		g.ui.refresh()

func _card_desc(key: String, i: int) -> String:
	if i >= STEPS:
		return "\"%s\"" % str(RUNS[key].last)
	var r := rec(key)
	var sd := step_def(key, i)
	var at: Dictionary = r.at[i]
	if at.is_empty():
		return str(sd.name)
	if str(sd.at) == "space":
		var ti: int = tier(key, i) - 1
		var place: String = g.jobs.place_name(int(at.wi))
		return str(sd.text) % ([int(g.jobs.CONVOY_SHIPS[ti]), place, int(g.jobs.CONVOY_NEED[ti])] if str(sd.type) == "convoy" else place) + "."
	if at.has("site_key"):
		var s: Dictionary = g.sites.site(str(at.site_key))
		return str(sd.desc) % (str(s.name) if str(sd.at) == "city" else [str(s.name), g.sites.body_name(s)])
	return str(sd.desc) % str(sd.place[int(r.seed) % sd.place.size()])

func _where(key: String, i: int) -> String:
	var at: Dictionary = rec(key).at[i]
	return "%s, %s" % [str(g.db.planets[int(at.wi)].name), str(g.db.systems[g.db.system_of(int(at.wi))].name)]
