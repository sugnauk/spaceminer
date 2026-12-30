extends RefCounted
## The big hunt (mission overhaul stage 9). Reached as g.bhunts. It brings the
## giant beasts (planets/giants/) to you:
##
##  * Hedda Averill, an old hunter, rings once you have beaten giants.gd NEED
##    named animals. From then on she keeps one hunt ready for you: a card in
##    the Contracts app and on the hub boards (entries(), ui/hunt_card.gd),
##    taken from anywhere. Drop it and she keeps it, tries and all.
##  * What lives there is not in the contract until you have met one of its
##    kind: the signs on the ground tell you (giant_hunt.gd calls learn()).
##  * She waits at the camp by the hunting ground, with two more kinds of bait
##    than her own (BAITS), made of what you have hunted.
##  * On a wild landing you may meet a giant with no contract at all
##    (stray_for()). It leaves you alone unless you shoot it. See one and lift
##    off, and she rings: the next hunt is for that one's kind.
##
## Store bhunts: {met, open {} (the hunt she has for you), next (play time she
## may ring again), tip (a kind you saw, or an id of once.gd you have a clue to), stray {site, m, t}, rolled {site:
## the visit that was looked at}, last (play time of the last sighting)}.

const WHO := "averill"
const COL := Color("#d9b48a")
const EVERY := 3.0               # s between looks at whether to ring
const GAP := 300.0               # play-time s from one hunt to the next call
const ODDS := 0.10               # a wild landing in a giant's country meets it
const APART := 1500.0            # play-time s between two such meetings
const STAYS := 2400.0            # how long one stays where you met it

## key: {name, need [pack item, how many], what it does}. "" is her own.
const BAITS := {
	"meat": {"name": "Fresh meat", "need": ["meat", 3], "gives": "It gorges itself, and is a little slower all through the fight"},
	"bitter": {"name": "Bitter bait", "need": ["gland", 4], "gives": "It starts with a tenth of its health gone"},
}
const FED := 0.92                # how fast a gorged giant is
const POISON := 0.9              # and what a poisoned one has left

const HELLO := "Hedda Averill. You don't know me. I hunted for forty years, until one of them took my knee. I hear you've put down three animals with names. There are bigger ones, pilot. A great deal bigger. When I find tracks, I'll ring you."
const FOUND := ["Tracks, pilot. Fresh, and big enough to sit down in. I'll be at the camp with a fire going.",
	"I've found where one sleeps. Come and look at what it left behind, and tell me what you think it is.",
	"Something's stopped the herds moving. I've only seen that a few times. Bring your best gun."]
const AGAIN := ["There's another %s. Bigger than yours was. They always are, the ones that come after.",
	"A %s again, pilot. This one has lived longer than the last. It'll have learned something."]
const TIP := "You saw it too, then. A %s, walking about as if nobody had told it what year it is. I've marked the ground."
const TAKE := "Good. Read the signs before you bait it. All three. That's what I'd have told myself."
const DONE := {
	"worm": "I felt it go down from here. My tea went over. Well done, pilot.",
	"hill": "So the hill's lying down for good. Mind where you take the shell off, there's a whole meadow on it.",
	"kraken": "I haven't liked ice since I was nineteen. I think I might like it a little better tonight.",
	"crab": "I had that one down on my map as a hill. I've had lunch on that hill, pilot.",
	"stilt": "Count the trees for me next time you're down there. I'd like to hear a number that stays the same.",
	"stag": "I saw the light go out from here. I'm glad it was you and I'm sorry it was that one. Pick some of the flowers, pilot. They'll miss it.",
	"ray": "The sky's gone quiet. Forty years I've been listening to that. Thank you.",
}
const GONE := "It's gone where neither of us will find it. It happens. It happened to me more than I tell people. There'll be another."
## What she says by the fire: before you know, once you do, and in the fight.
const CAMP := {
	"signs": ["Three things to look at. What's broken, what's been eaten, and where it lay down.", "Don't tell me what you think it is until you've seen all three."],
	"bait": ["Pick the ground first. The bait only decides when.", "If you've brought meat or glands, I can make you something better than mine."],
	"wake": ["Don't look at me. Look at it!"],
	"dead": ["Forty years. I never got one that size.", "Take what you broke off. The rest belongs to the birds."],
	"gone": ["Sit a minute. Then go home. It'll keep."],
}
const KNOW := {
	"worm": ["Bare rock, pilot. It can't come up through bare rock.", "It listens for your feet. Give it something to hear, then don't be there."],
	"hill": ["Stand in front of something hard and let it come. Then don't be there.", "The knees. Everybody shoots the shell. Shoot the knees."],
	"kraken": ["Every hole it makes stays a hole. Keep some floor for later.", "When an arm comes down and lies there, that's your turn."],
	"crab": ["It opens its back to erupt, and it can't close it in a hurry. That's your window, and it glows.", "Crack a claw and it'll drop its guard for the rest of the day. Mind where you step while you do it."],
	"stilt": ["When a leg goes in deep, it's stuck. Joint's right in front of you. Three legs and the head comes down to say hello.", "Everyone runs from it. Don't. Get under it, and keep your feet moving."],
	"stag": ["You won't outrun it. Get one of those old trees behind you, let it come, and don't be there.", "When its light goes out, stop looking for it. Look at the flowers."],
	"ray": ["It has to hang still to feed. That's when the veins light up, and that's when you shoot.", "Watch the shadow. The rest of it is only there to frighten you."],
}

var g
var store_key := "bhunts"
var auto := true                 # she rings, and giants turn up, by themselves (off in tests)
var wait := EVERY
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"met": false, "open": {}, "next": 0.0, "tip": "", "stray": {}, "rolled": {}, "last": -APART}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func say(text: String, from := "Secure channel"):
	g.comms.say(g.people.name_of(WHO), from, text, COL)

## A contract of hers, not a story's or the wild's.
static func hers(m: Dictionary) -> bool:
	return str(m.get("from", "")) == WHO

static func stray(m: Dictionary) -> bool:
	return m.get("hunt") is Dictionary and bool(m.hunt.get("stray", false))

## You know what a giant of this kind is: you have met or killed one.
func knows(kind: String) -> bool:
	return bool(g.giants.st().seen.get(kind, false)) or g.giants.kills(kind) > 0

## Now you do. True the first time.
func learn(kind: String) -> bool:
	if knows(kind):
		return false
	g.giants.st().seen[kind] = true
	return true

# ----------------------------------------------------------------- the calls

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = EVERY
	var s: Dictionary = st().stray
	if not s.is_empty() and now() - float(s.t) > STAYS and not on_stray():
		st().stray = {}
	if auto and now() >= float(st().next) and not g.scenes.in_mode() and not g.scenes.busy() and not g.combat.flag_down() and not g.law.in_prison():
		ring()

## She rings: who she is the first time, then each time she has found one.
func ring() -> bool:
	if not g.giants.unlocked():
		return false
	if not bool(st().met):
		st().met = true
		st().next = now() + GAP * 0.4
		g.people.rec(WHO).met = true
		say(HELLO)
		return true
	if not (st().open as Dictionary).is_empty() or preload("res://src/planets/giants/giants.gd").on(g.ground.active()):
		return false
	var tip := str(st().tip)
	var m: Dictionary = {}
	if tip != "" and int(g.ground.st().done) >= int(g.giants.st().rest.get(tip, 0)):
		m = g.giants.make_id(tip, g.ground.system_here())
	if m.is_empty() or g.ground.tier_lock(m) != "":
		tip = ""
		m = g.giants.offer(g.ground.system_here())
	if m.is_empty() or g.ground.tier_lock(m) != "":        # only what you're ready for
		st().next = now() + 60.0
		return false
	if tip != "":
		st().tip = ""                                      # (one too far off waits until you are nearer)
	st().open = m
	var nm := str(g.giants.row(m.hunt).name)
	if tip != "":
		say(TIP % nm)
	elif g.giants.kills(str(m.hunt.kind)) > 0:
		say(str(AGAIN[rng.randi() % AGAIN.size()]) % nm)
	else:
		say(FOUND[rng.randi() % FOUND.size()])
	g.notify("%s has a big hunt for you. See Contracts" % g.people.name_of(WHO), COL)
	return true

func open() -> Dictionary:
	return st().open

func take() -> bool:
	var m := open()
	if m.is_empty() or not g.ground.give(m):
		return false
	st().open = {}
	say(TAKE)
	return true

## You dropped it: she keeps it, with what you had done.
func put_back(m: Dictionary):
	st().open = m

## It ended: dead, or gone for good.
func over(m: Dictionary, won: bool):
	st().next = now() + GAP
	say(str(DONE.get(str(m.hunt.kind), "Well done, pilot.")) if won else GONE)

## Her card for the Contracts app and the boards (app_contracts.gd).
func entries(app) -> Array:
	var m := open()
	if m.is_empty():
		return []
	var gr = g.ground
	var e: Dictionary = app._e("hunt:" + str(m.id), "onfoot", str(m.name), "₢" + g.fmt(float(m.reward)), "A hunt from " + g.people.name_of(WHO), false)
	e.gm = m
	e.sig = true
	e.desc = str(m.desc)
	e.log = gr.log_key(m)
	e.tier = int(m.tier) - 1
	e.foot = true
	e.where = gr.where_text(m)
	e.jumps = g.jobs.jumps(int(g.S.current), int(m.wi))
	if gr.tier_lock(m) != "":
		e.lock = gr.tier_lock(m)
	elif not gr.active().is_empty():
		e.lock = "Finish your on-foot contract first"
	else:
		e.accept = func(): take()
	return [e]

# ------------------------------------------------------------------- bait

func can_make(key: String) -> bool:
	var need: Array = BAITS[key].need
	return g.loadout.pack_count(str(need[0])) >= int(need[1])

## She makes it up from your pack. One hunt has one bait: a second one gives
## you back what went into the first.
func make_bait(terms: Dictionary, key: String) -> bool:
	if str(terms.get("mix", "")) == key or not can_make(key):
		return false
	var was := str(terms.get("mix", ""))
	g.loadout.pack_take(str(BAITS[key].need[0]), int(BAITS[key].need[1]))
	if was != "":
		g.loadout.pack_add(str(BAITS[was].need[0]), int(BAITS[was].need[1]))
	terms.mix = key
	return true

func bait_name(terms: Dictionary) -> String:
	return str(BAITS[str(terms.mix)].name).to_lower() if str(terms.get("mix", "")) != "" else "bait"

# ----------------------------------------------------- one with no contract

func kinds_at(site: Dictionary) -> Array:
	if not bool(site.get("wild", false)) or site.get("story", false):
		return []
	return g.giants.KINDS.keys().filter(func(k): return g.giants.lives(k, site) and int(g.ground.st().done) >= int(g.giants.st().rest.get(k, 0)))

## You land at a wild site with no job there: the giant that is about, as a
## contract's worth of terms (nobody pays for it), or {}. The same answer for
## the same landing, so a reload brings nothing new.
func stray_for(site: Dictionary) -> Dictionary:
	var key := str(site.get("key", ""))
	var s: Dictionary = st().stray
	if not s.is_empty() and str(s.site) == key:
		return s.m
	var visit := int(g.sites.st().visits.get(key, 0))
	if not auto or not s.is_empty() or int(st().rolled.get(key, -1)) == visit or now() - float(st().last) < APART:
		return {}
	if g.get("guided") != null and g.guided.active():
		return {}
	st().rolled[key] = visit
	if rng.randf() >= ODDS:
		return {}
	return put_stray(site)

func put_stray(site: Dictionary, kind := "") -> Dictionary:
	var ks := kinds_at(site) if kind == "" else [kind]
	if ks.is_empty():
		return {}
	var m: Dictionary = g.giants.make(ks[rng.randi() % ks.size()], g.db.system_of(g.sites.planet_of(site)), site)
	m.reward = 0
	m.erase("from")
	m.id = "w" + str(m.id)
	m.hunt.stray = true
	st().stray = {"site": str(site.key), "m": m, "t": now()}
	st().last = now()
	return m

## Standing where it is.
func on_stray() -> bool:
	var sc = g.sites.scene()
	return sc != null and stray(sc.contract)

## You lift off from one. seen: it showed itself; roused: you woke it.
func left_stray(m: Dictionary, seen: bool, roused: bool):
	var home: bool = m.hunt.has("home")          # one that lives there (haunts.gd)
	if home:
		g.haunts.left(m)
		if bool(m.hunt.get("after", false)):
			return
	if bool(m.hunt.get("done", false)) or bool(m.hunt.get("gone", false)):
		if not home:
			st().stray = {}
		if bool(m.hunt.get("done", false)) and bool(st().met):
			over(m, true)
		return
	if seen:
		learn(str(m.hunt.kind))
		if not roused:
			st().tip = str(m.hunt.kind)
			st().next = minf(float(st().next), now() + 20.0)
