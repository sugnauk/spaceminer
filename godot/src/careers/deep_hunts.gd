extends RefCounted
## Hedda Averill's work for a pilot who can fly something small (big_hunts.gd
## is what she has for you on foot). Reached as g.dhunts. Once you have killed
## a giant on the ground she rings about one that lives in space, and from
## then on keeps one such hunt ready: a card in the Contracts app and on the
## hub boards (entries()), taken from anywhere.
##
## Taken, it is a space job of kind "deep" in S.contracts.active: a moon with a
## glowing split in it stands off its planet, or a bank of cloud with old bones
## in it, a black gap in ice rings, a storm that never moves, a black hole, a small lost star, a field of wrecks, or a cracked moon that glows (BEASTS: the Moon
## worm first, then the Nebula leviathan, the Ring eel, the Storm cloud ray, the Black hole
## nautilus, the Sunwing, the Ship eater and the Moon drinker, then whichever you have killed least). Once you
## have killed two she has a second one too, from the other end of the list, and you pick. [Use] over it takes you in
## (galaxy/deep/deep.gd). Fly something bigger than an S hull and she lends
## you that beast's `loan` for as long as you are inside; your own ship waits
## at the mouth. The Old Ram and the Squatter are the other way round (deep.gd BIG): only a big
## ship of your own will do, and she doesn't send you after them before you own one.
## Thrown out or gone out, the job stays and it has healed when you return.
##
## Job fields: beast (a key of deep.gd PLACES), went (times you have been in).
## Store dhunts: {met, open {} (the one she has for you), other {} (the one you can have instead), next (play time she
## may ring again), done (killed so far), kills {beast: n}, heads [{kind, t, wi, tier}] (what stands
## in your museum, heads()), husk {wi, p, beast}
## (its dead place, drawn until you leave)}.

const Hunts := preload("res://src/careers/big_hunts.gd")

const Giants := preload("res://src/planets/giants/giants.gd")

const KIND := "deep"
const MINUTES := 14.0
const EVERY := 3.0
const PICK := 2                   # kills before she lets you choose between two
const GAP := 600.0                # play-time s from one hunt to the next call
const REACH := 210.0              # this close to the split you can go in
const SCALE := 1.25               # units a texel of the moon's pictures (art/voxel/pipeline/moon_outside.py)
const COL := Hunts.COL
const APART := ["ring", "storm"]  # what is left there is another picture, not the same one gone dark

## What each is about: the ship she lends, the picture of the place from space
## (assets/deep/<look>_on, _off.webp), and what is said of it.
const NEWS_NAMES := {"moon": "Moon worm", "nebula": "Nebula leviathan", "ring": "Ring eel", "storm": "Storm cloud ray", "hole": "Black hole nautilus", "sun": "Sunwing", "grave": "Ship eater", "wound": "Moon drinker", "ram": "Old Ram", "squat": "Squatter"}
const BEASTS := {
	"moon": {"loan": "partisan", "look": "moon", "model": "vx_dp_worm_head",
		"job": "Kill what lives inside the split moon off %s. Small ships only", "into": "the split", "enter": "Fly into the split", "label": "THE SPLIT MOON",
		"steps": ["Fly into the split in the moon", "Kill the Moon worm"],
		"hello": ["Hedda again. Do you own anything small, pilot? There's a dead moon that isn't dead. It's split down the side, it glows, and the last crew who flew in to look only got as far as the first bend."],
		"found": ["Another moon's started to glow. They find each other's nests, I think. This one will be older.",
			"I've a survey crew here who swear a moon breathed on them. I believe them. Bring something small."],
		"take": "Something small, mind. If yours won't fit I'll have a %s waiting at the mouth. Watch the walls: they light up before it comes through.",
		"back": "You're out. Good. It'll have mended by the time you go back in, but you know its ways now, and it doesn't know yours.",
		"done": "The light's gone out of that moon. I watched it go. Forty years, and I never thought of hunting one from a chair."},
	"nebula": {"loan": "tern", "look": "nebula", "model": "vx_dp_levi_skull",
		"job": "Kill the Nebula leviathan in the cloud off %s. Small ships only", "into": "the bones", "enter": "Fly in through the bones", "label": "THE OLD ONE'S BONES",
		"steps": ["Fly in through the bones of the old one", "Kill the Nebula leviathan"],
		"hello": ["Hedda. I've got a cloud here with a skeleton in it as long as a station, and something is swimming under it with its lights on. The bones died of old age, pilot. The other one hasn't."],
		"found": ["There's gold light moving under a cloud again, and two haulers stuck fast in the bones on the way in. Bring something small.",
			"Another set of old bones, another cloud. They go home to die, I think, and the young ones move in."],
		"take": "Haulers wedge in those ribs, so go small. If yours won't fit I'll have a %s waiting. When the cloud lights up under you, don't be there.",
		"back": "Spat you out, did it? It'll be whole again when you go back, but it hasn't learned a thing. You have.",
		"done": "All its lamps went out, one after another. I'm told you came out of the side of it. I'm not going to ask."},
	"ring": {"loan": "stiletto", "look": "ring", "model": "vx_dp_eel_skull",
		"job": "Kill the Ring eel in the ice rings off %s. Small, fast ships only", "into": "the gap", "enter": "Dive into the gap", "label": "THE EEL'S GAP",
		"steps": ["Dive into the gap in the rings", "Catch the Ring eel and stay in its wake", "Kill the Ring eel"],
		"hello": ["Hedda. You've seen the gap in a planet's rings? People say a moon sweeps it clean. Not this one. Something goes round in it, pilot, and it hasn't stopped in all the years I've had a glass on it."],
		"found": ["There's a fresh gap in somebody's rings, black as a boot, and a red spark going round in it every nine hours. Bring something quick.",
			"An ice crew lost its tug to a thing it called a train. There are no trains out there. Small and fast, please."],
		"take": "It won't wait for you, so go fast. If yours is too big I'll have a %s fuelled at the edge. Get in behind it: the wake will carry you.",
		"back": "Threw you off, did it? The cold will have closed it up again by the time you're back. You know where it turns now.",
		"done": "The red light's gone out, and there's ice drifting back into that gap already. In a year nobody will know there was a road there."},
	"storm": {"loan": "talon", "look": "storm", "model": "vx_gb_ray_cl_bust",
		"job": "Kill the Storm cloud ray in the storm off %s. Small ships only", "into": "the storm", "enter": "Fly into the eye of the storm", "label": "THE STORM THAT NEVER MOVES",
		"steps": ["Fly into the storm that never moves", "Kill the Storm cloud ray"],
		"hello": ["Hedda. There's a storm on my chart that has stood in one place for sixty years. Storms move, pilot. I had a buoy dropped down the eye of it, and before it died it sent me one picture: a wing, as wide as a dock."],
		"found": ["Another storm's stopped drifting. You know what that means as well as I do. Bring something small.",
			"A tanker flew through a cloud and came out with a hole burned through both sides. Its crew say the cloud turned round to look at them. Small and quick, please."],
		"take": "The wall is all lightning, so go in where it's thin. If yours is too big I'll have a %s waiting. It flies under you, and its veil comes up. Remember that.",
		"back": "Blew you out, did it? It'll have gathered itself up again by the time you're back. But you've seen how it moves now.",
		"done": "That storm's coming apart. Sixty years, and it took an afternoon. Somebody will have to correct the charts."},
	"hole": {"loan": "tern", "look": "hole", "model": "vx_dp_naut_head",
		"job": "Kill the nautilus at the black hole off %s. Small ships only", "into": "the pull", "enter": "Fall towards the hole", "label": "THE LIT SHELL",
		"steps": ["Fall in towards the black hole", "Kill the Black hole nautilus"],
		"hello": ["Hedda. There's a small black hole wandering past one of our planets, and something lives beside it. It has lamps in its shell, pilot. Nothing should be able to float that close. It does."],
		"found": ["Another dark spot with a blue light next to it. They must ride along with these things. Bring something small.",
			"A tug lost its tow to a hole last week. The crew say an arm took it. I've stopped being surprised."],
		"take": "The pull takes big ships apart, so go small. If yours won't do I'll have a %s waiting. It's the light in its shell that keeps it up. Think about that.",
		"back": "You got out. Most things don't. It'll have lit its lamps again by the time you're back, and the hole will still be hungry.",
		"done": "Gone, shell and all? Then there's nothing to show for it but your word, pilot, and I'll take that."},
	"sun": {"loan": "tern", "look": "sun", "model": "vx_dp_moth_head",
		"job": "Kill the Sunwing at the lost star off %s. Small ships only", "into": "the light", "enter": "Fly into the light", "label": "THE LOST STAR",
		"steps": ["Fly into the star's light, from shadow to shadow", "Kill the Sunwing"],
		"hello": ["Hedda. There's a little star drifting loose, and it has a black spot that moves about. Star spots don't do that, pilot. I had a crew look closer, and they say it opened its wings, and it had eyes."],
		"found": ["Another small star with a spot that flies. You and I both know what that is. Bring something small.",
			"I've a pilot here who won't switch his lamps on any more. He says it came to the light. I'd like you to go and see it."],
		"take": "That close to a star you'll cook, so stay in the shade. If yours is too big I'll have a %s waiting. The only shade out there is behind the thing itself. I'm sorry. I did look for another way.",
		"back": "Singed, but you're out. It will have grown its eyes back by the time you return. It won't leave that light.",
		"done": "It flew into it? Straight in? Well. That's what they do, in the end. The star's as bright as I've ever seen it, and there are blue ones round it now. They're harmless. Let them be."},
	"grave": {"loan": "tern", "look": "grave", "model": "vx_dp_eater_knot",
		"job": "Kill the Ship eater in the wrecks off %s. Small ships only", "into": "the wrecks", "enter": "Fly in among the wrecks", "label": "THE LOST SHIPS",
		"steps": ["Fly in among the wrecks", "Kill the Ship eater"],
		"hello": ["Hedda. I've been counting ships that don't arrive, pilot, and drawing lines. They all cross in one place. There's a fog bank there full of wrecks, and a red light in the middle of it that everybody takes for a ship."],
		"found": ["Another one gone quiet on that run. The last thing she sent was that she'd seen running lights and was going over to help.",
			"There's a new fog bank with wrecks in it. It moves on when it has eaten a place empty. Bring something small."],
		"take": "Anything big gets picked up, so go small. If yours won't do I'll have a %s waiting. It holds on to what it kills. Put out the lights on its arms and it has to let go.",
		"back": "You're the first ship I've crossed back on to this list. It'll have grown its arms again by the time you return.",
		"done": "She came out of it? With her lights on? I have her name here. I've had it here for eleven days. Thank you, pilot."},
	"wound": {"loan": "tern", "look": "wound", "model": "vx_dp_drinker_plate_0",
		"job": "Kill the Moon drinker off %s. Small ships only", "into": "the cracked moon", "enter": "Fly down to the cracked moon", "label": "THE DYING MOON",
		"steps": ["Fly down to the cracked moon", "Kill the Moon drinker"],
		"hello": ["Hedda. A moon has gone soft, pilot. Miners felt it shake for a week and then the ground opened. Something has sat down on it. It has a dome like a lamp, and the lamp gets brighter as the moon gets colder."],
		"found": ["It has finished one moon and moved on to the next. The old one rings like a bell when you land on it. Nothing left inside.",
			"Another small moon is cracking, and there's a light on top of it. Bring something small, the rock it throws off is thick."],
		"take": "Cut its arms before its dome fills, that's all I can tell you. If yours is too big I'll have a %s waiting. If it does fill, the last crew said go under it. They were very sure about that.",
		"back": "You got off it, good. It will have healed its arms by the time you go back, and there's less moon to stand on.",
		"done": "It all ran back in? The miners say the shaking has stopped. One of them asked me who to thank. I said somebody with a small ship and no sense."},
	"ram": {"look": "ram", "model": "vx_dp_ram_ram_0",
		"job": "Kill the Old Ram on the whaling ground off %s. Big ships only", "into": "the whaling ground", "enter": "Fly in among the whalers", "label": "THE OLD WHALING GROUND",
		"steps": ["Fly in among the broken whalers", "Kill the Old Ram"],
		"hello": ["Hedda. I hear you've a proper ship now, pilot, a big one. Good. There's an animal I never sent anybody small after. Whalers hunted it when my mother was young. Then it hunted them. The last fleet is still out there, holed from the side, every one."],
		"found": ["The old bull's not the only one. Another ground's gone quiet, and there are fresh holes in old ships. Bring the big one.",
			"Somebody's buoys are lit again on a whaling ground nobody works. Something's towing them. Bring all the guns you have."],
		"take": "It has a head like a dock wall and it only knows one trick, but it's a good one. Don't meet it nose to nose. Be beside it when it comes past, and give it your whole side.",
		"back": "You're still in one piece, and that's more than the whalers managed. It'll have healed over by the time you go back. It does that. That's the trouble with it.",
		"done": "Down among them, is it? With their irons still in it. My mother would have wanted to know. I think I'll let the buoys burn a while."},
	"squat": {"look": "squat", "model": "vx_dp_squat_hand",
		"job": "Kill the Squatter in the old outlaw base off %s. Big ships only", "into": "the base", "enter": "Fly in over the dead base", "label": "THE OLD OUTLAW BASE",
		"steps": ["Fly into the old outlaw base", "Kill the Squatter"],
		"hello": ["Hedda. There's an outlaw base out there, pilot, dug into a rock. The outlaws left it in one night, years ago, and one warship stayed in the dock. A scrap crew went to fetch it. It had moved in the night, they said, and the next night it moved again. I've seen a picture. The ship has legs."],
		"found": ["Another old outlaw base has something living in it. There's a cave behind the dock that nobody dug. Bring the big one.",
			"There are drag marks across the deck of an empty base, into a cave, and a hull in there that nobody parked. You know what's in it."],
		"take": "It's soft at the back, that's why it wears a ship. There are holes burned in the deck, and it bulges out of them. Its claws always face you and its sides never do, so go round. When it backs into its cave, don't sit in front of it. And mind your own ship. It's outgrowing that one, and it'll be house hunting.",
		"back": "It let go of you, then. It'll have settled back in by the time you return. They're very fond of a good hull.",
		"done": "It pulled the door shut behind it? To the very end? Well. I've known people like that. The scrap crew want to know if they can have their ship now."},
}

const NAMES := {"moon": "Moon worm", "nebula": "Nebula leviathan", "ring": "Ring eel", "storm": "Storm cloud ray", "hole": "Black hole nautilus", "sun": "Sunwing", "grave": "Ship eater", "wound": "Moon drinker", "ram": "Old Ram", "squat": "Squatter"}

var g
var store_key := "dhunts"
var auto := true                  # she rings by herself (off in tests)
var wait := EVERY
var pics := {}                   # how the places look from space: key -> node
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"met": false, "open": {}, "other": {}, "next": 0.0, "done": 0, "kills": {}, "heads": [], "husk": {}}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

static func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) == KIND

## The hunt you have taken, or {}.
func active() -> Dictionary:
	for o in g.S.contracts.active:
		if mine(o):
			return o
	return {}

## One giant brought down on foot, and she trusts you with these.
func unlocked() -> bool:
	return bool(g.bhunts.st().met) and g.giants.KINDS.keys().any(func(k): return g.giants.kills(k) > 0)

# ----------------------------------------------------------------- the calls

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = EVERY
	var husk: Dictionary = st().husk
	if not husk.is_empty() and int(husk.wi) != int(g.S.current):
		st().husk = {}
	if auto and (st().other as Dictionary).is_empty():      # (a save from before there were two)
		_second()
	if auto and g.bhunts.now() >= float(st().next) and can_ring():
		ring()

## Nothing is going on that she would talk over.
func can_ring() -> bool:
	return not g.scenes.in_mode() and not g.scenes.busy() and not g.combat.flag_down() and not g.law.in_prison()

## You asked for one of them by name (careers/museum.gd): it is the one she has for you now.
func call_for(beast: String) -> bool:
	if not unlocked() or not active().is_empty() or not BEASTS.has(beast) or g.once.dead(beast):
		return false
	if str(st().open.get("beast", "")) != beast:
		st().open = st().other if str(st().other.get("beast", "")) == beast else make(-1, beast)
		_second()
	st().met = true
	return true

func ring() -> bool:
	if not unlocked() or not (st().open as Dictionary).is_empty() or not active().is_empty() or next_beast() == "":
		return false
	st().open = make()
	_second()
	var of := about(st().open)
	var lines: Array = of.found if int(st().kills.get(str(st().open.beast), 0)) > 0 else of.hello
	g.bhunts.say(lines[rng.randi() % lines.size()])
	st().met = true
	g.notify("%s has %s. See Contracts" % [g.people.name_of(Hunts.WHO), _offer()], COL)
	return true

static func about(o: Dictionary) -> Dictionary:
	return BEASTS.get(str(o.get("beast", "moon")), BEASTS.moon)

## The one you have a clue to, or the first alive in the order of BEASTS that
## you have beaten least (an older save may have beaten some). "" when all are
## dead. (Before there were two, every kill was a Moon worm.)
func next_beast() -> String:
	var n: Dictionary = st().kills
	if n.is_empty() and int(st().done) > 0:
		n["moon"] = int(st().done)
	var best := ""
	for k in BEASTS:
		if g.once.dead(k) or not sends(k):
			continue
		if g.once.led(k):
			return k
		if best == "" or int(n.get(k, 0)) < int(n.get(best, 0)):
			best = k
	return best

## It is dead (once.gd): she takes it off her list.
func forget(beast: String):
	for k in ["open", "other"]:
		if str(st()[k].get("beast", "")) == beast:
			st()[k] = {}
	if (st().open as Dictionary).is_empty():
		st().open = st().other
		st().other = {}

## It takes a big ship of your own.
func big(beast: String) -> bool:
	return g.deep.BIG.has(beast)

## She would send you after it: not after what needs a ship you don't have, or
## lives where you can't go yet (haunts.gd).
func sends(beast: String) -> bool:
	return (g.haunts.stands(beast) or not g.haunts.HOMES.has(beast)) and (not big(beast) or g.S.hull_owned.any(func(i): return str(g.db.hull(int(i)).cls) in g.deep.fits(beast)))

## What she has, in a few words: one hunt or two, and the ship each takes.
func _offer() -> String:
	var a := "big" if big(str(st().open.beast)) else "small"
	if (st().other as Dictionary).is_empty():
		return "a hunt for a %s ship" % a
	var b := "big" if big(str(st().other.beast)) else "small"
	if a == b:
		return "two hunts for a %s ship: pick one" % a
	return "two hunts, one for a small ship and one for a big one: pick one"

## What she offers next to `open` once you have killed PICK of them: the last in
## the list of those you have killed least, so the newest don't wait for all
## the rest.
func _second():
	st().other = {}
	if int(st().done) < PICK or (st().open as Dictionary).is_empty():
		return
	var n: Dictionary = st().kills
	var best := ""
	for k in BEASTS:
		if k != str(st().open.beast) and not g.once.dead(k) and sends(k) and (best == "" or int(n.get(k, 0)) <= int(n.get(best, 0))):
			best = k
	if best != "":
		st().other = make(int(st().open.tier), best)

## Each one is older than the last: Standard first, Elite from the fourth.
func make(tier := -1, beast := "") -> Dictionary:
	var jb = g.jobs
	if beast == "":
		beast = next_beast()
	if tier < 0:
		tier = clampi(1 + int(st().done), 1, jb.TOP)
	var home: bool = g.haunts.stands(beast)      # it is still where it lives (haunts.gd)
	var wi: int = g.haunts.planet(beast) if home else jb.site_for_tier(tier)
	var c: Dictionary = g.S.contracts
	var o := {"id": int(c.get("next", 1)), "faction": "", "kind": KIND, "beast": beast, "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "", "tier": tier,
		"site": g.haunts.spot(beast) if home else g.mothers.clear_spot(wi, jb.rim_pos(wi)), "who": Hunts.WHO, "went": 0}
	if home:
		o.home = beast
	c.next = int(o.id) + 1
	o.text = str(BEASTS[beast].job) % jb.place_name(wi)
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var reward := {"credits": g.pay.tidy(g.pay.job_pay(tier, MINUTES * jb.travel_mult(wi))), "items": jb.merge_items(jb.craft_reward(tier, top), jb.craft_reward(tier, top)), "rep": 0.0}
	jb.maybe_blueprint({"tier": maxi(tier, 2) if int(st().kills.get(beast, 0)) > 0 else 3}, reward)      # the first of each always has one
	o.reward = reward
	return o

## Take the one she has for you, or the other; the one you leave she drops.
func take(second := false) -> bool:
	var o: Dictionary = st().other if second else st().open
	if o.is_empty() or g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return false
	st().open = {}
	st().other = {}
	g.S.contracts.active.append(o)
	g.jobs.record(o, "taken")
	g.jobs.on_accept(o)
	g.bhunts.say(str(about(o).take) if big(str(o.beast)) else str(about(o).take) % loan_name(o))
	return true

## You dropped it (jobs.on_abandon): she keeps it for you.
func put_back(o: Dictionary):
	st().open = o
	_second()

## Her card for the Contracts app and the boards (app_contracts.gd).
func entries(app) -> Array:
	if (st().open as Dictionary).is_empty():
		return []
	return [st().open, st().other].filter(func(o): return not o.is_empty()).map(func(o): return _entry(app, o))

func _entry(app, o: Dictionary) -> Dictionary:
	var e: Dictionary = app._e("deep:" + str(o.id), "combat", str(o.text), g.ui.job_reward_text(o, true), g.people.name_of(Hunts.WHO), false)
	e.job = o
	e.sig = true
	e.desc = "%s  ·  %s" % [g.jobs.KIND_NAMES[KIND], "Your ship fits" if fits(o) else "Needs a big ship of your own: L class or up" if big(str(o.beast)) else "She lends you a %s: yours is too big" % loan_name(o)]
	if not (st().other as Dictionary).is_empty():
		e.desc += "  ·  One of two: she drops the one you leave"
	e.log = g.jobs.log_key(o)
	e.tier = int(o.tier)
	e.where = "Around " + str(g.db.planets[int(o.planet)].name)
	e.jumps = g.jobs.jumps(int(g.S.current), int(o.planet))
	if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		e.lock = "You already have %d space missions" % g.jobs.MAX_ACTIVE
	else:
		e.accept = func(): take(is_same(o, st().other))
	return e

# -------------------------------------------------------------- at the moon

func fits(o: Dictionary) -> bool:
	return str(g.db.hull(int(g.S.hull_id)).cls) in g.deep.fits(str(o.beast))

func loan(o: Dictionary) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == str(about(o).get("loan", "")):
			return i
	return int(g.S.hull_id)

func loan_name(o: Dictionary) -> String:
	return str(g.db.hull(loan(o)).name)

## interact.gd: over the split.
func prompt() -> Dictionary:
	var o := active()
	if o.is_empty() or int(o.planet) != int(g.S.current) or (g.S.player as Vector2).distance_to(o.site) > REACH:
		return {}
	return {"kind": "deep", "text": str(about(o).enter) if fits(o) or big(str(o.beast)) else "Take Hedda's %s into %s" % [loan_name(o), about(o).into], "short": "GO IN", "pos": o.site,
		"held": "Too small for this. Bring a ship of L class or up" if big(str(o.beast)) and not fits(o) else "Lose whoever is after you first" if g.pilot.engaged() else "", "run": func(): return go_in()}

func go_in() -> bool:
	var o := active()
	if o.is_empty() or g.deep.inside() or big(str(o.beast)) and not fits(o):
		return false
	o.went = int(o.get("went", 0)) + 1
	g.deep.enter(str(o.beast), {"tier": int(o.tier) + 1, "hull": -1 if fits(o) else loan(o), "on_end": func(how: String): came_out(how)})
	return true

func came_out(how: String):
	var o := active()
	if o.is_empty():
		return
	if how != "won":
		g.bhunts.say(str(about(o).back))
		return
	killed(o)
	g.economy.complete(o)
	g.bhunts.say(str(about(o).done))

## What there is to remember of it, whoever sent you (haunts.gd: nobody).
func killed(o: Dictionary):
	next_beast()                      # (counts what you killed before kills were kept)
	st().done = int(st().done) + 1
	st().next = g.bhunts.now() + GAP
	st().kills[str(o.beast)] = int(st().kills.get(str(o.beast), 0)) + 1
	st().heads = (st().heads as Array).filter(func(h): return str(h.kind) != str(o.beast)) + [{"kind": str(o.beast), "t": Time.get_unix_time_from_system(), "wi": int(o.planet), "tier": int(o.get("tier", 4))}]
	var si: int = g.db.system_of(int(o.planet))
	g.news.report("discovery", "The %s off %s is dead. A pilot in a %s ship is said to have done it" % [NEWS_NAMES[str(o.beast)], str(g.db.planets[int(o.planet)].name), "big" if big(str(o.beast)) else "small"], [si], {"hist": true})
	st().husk = {"wi": int(o.planet), "p": o.site, "beast": str(o.beast)}
	g.once.kill(str(o.beast))
	var got: Array = g.once.part_items(str(o.beast))
	if not got.is_empty():             # the Storm cloud ray: what a set of its armour takes
		g.once.rescue(got)
		g.notify("Its parts are on their way to your base", COL)

# ----------------------------------------------------- the trophies at home

func kills(beast: String) -> int:
	return int((st().kills as Dictionary).get(beast, 0))

## One toy figure for each kind you have killed, newest first (giants.gd draw_figure(), the museum at your base).
## Killed before this was written down: it stands there without a date.
func heads() -> Array:
	next_beast()                      # (as in came_out())
	var out: Array = []
	for b in BEASTS:
		if kills(b) > 0 and not (st().heads as Array).any(func(h): return str(h.kind) == b):
			out.append({"kind": b})
	for h in st().heads:
		out = out.filter(func(o): return str(o.kind) != str(h.kind))
		out.push_front(h)
	return out

static func name_of(beast: String) -> String:
	return str(NAMES[beast])

func about_head(h: Dictionary) -> String:
	if not h.has("t"):
		return "Killed for Hedda Averill, before you kept a log of it"
	return "Killed on %s off %s" % [Giants.date(float(h.t)), str(g.db.planets[int(h.wi)].name)]

# -------------------------------------------------------- where, what, looks

func target(o: Dictionary) -> Dictionary:
	return {"planet": int(o.planet), "p": o.site, "label": str(about(o).label)}

func steps(o: Dictionary, here: bool, go: String) -> Array:
	return [[go, here]] + (about(o).steps as Array).map(func(q): return [q, false])

## The places to be seen round planet wi: your hunt's, the last one's, and those
## that are always there (haunts.gd): [{key, p, look, alive}].
func places(wi: int) -> Array:
	var out: Array = []
	var o := active()
	var husk: Dictionary = st().husk
	if not o.is_empty() and int(o.planet) == wi:
		out.append({"p": o.site, "look": str(about(o).look), "alive": true})
	for k in BEASTS:
		if g.haunts.HOMES.has(k) and g.haunts.planet(k) == wi:
			out.append({"p": g.haunts.spot(k), "look": str(BEASTS[k].look), "alive": not g.haunts.beaten(k)})
	var hold: String = g.holds.here(wi)      # an outlaw's: two pictures of the same place, before and after
	if hold != "" and not g.holds.in_base(hold):
		out.append({"p": g.haunts.spot(hold), "look": "home_" + hold, "alive": not g.haunts.beaten(hold), "whole": true})
	if not husk.is_empty() and int(husk.wi) == wi:
		out.append({"p": husk.p, "look": str(about(husk).look), "alive": false})
	var at := {}                      # one picture to a place
	return out.filter(func(q):
		var k := Vector2i((q.p as Vector2) / 100.0)
		q.key = "%s %s" % [q.look, k]
		if at.has(k):
			return false
		at[k] = true
		return true)

## The moon itself, or the cloud, a picture under the ships; the light in it comes and goes
## slowly, as if it breathed, until what makes it is dead.
func look():
	var want := {}
	if not g.deep.inside() and not g.smoke:
		for q in places(int(g.S.current)):
			want[q.key] = q
	for k in pics.keys():
		if not want.has(k):
			pics[k].queue_free()
			pics.erase(k)
	for k in want:
		var q: Dictionary = want[k]
		if not pics.has(k):
			pics[k] = _picture(str(q.look))
		var m: Node2D = pics[k]
		m.position = q.p
		m.scale = Vector2(SCALE, SCALE / g.tilt_sy())     # the camera squashes the world
		m.get_child(1).visible = q.alive
		m.get_child(0).visible = not (q.alive and (q.has("whole") or str(q.look) in APART))
		if str(q.look) == "sun":                          # it burns brighter with nothing drinking its light
			m.get_child(0).modulate = Color(1.22, 1.18, 1.12)
		if m.get_child_count() > 2:                       # the leviathan's lamps under its cloud
			m.get_child(2).visible = q.alive
			m.get_child(2).queue_redraw()
		var lit := 0.90 + 0.10 * sin(g.time * 1.1) if str(q.look) == "storm" else 1.0
		m.get_child(1).modulate = Color(lit, lit, lit)
		m.get_child(1).modulate.a = 1.0 if str(q.look) in APART or q.has("whole") or str(q.look) in ["sun", "grave", "wound", "ram", "squat"] else 0.62 + 0.38 * sin(g.time * 1.1)     # (the beast itself is in its picture)

func _picture(what: String) -> Node2D:
	var m := Node2D.new()
	m.show_behind_parent = true
	for k in ["off", "on"]:
		var q := Sprite2D.new()
		q.texture = load("res://assets/deep/%s_%s.webp" % [what, k])
		q.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.add_child(q)
	if what == "nebula":
		m.add_child(g.dhomes.lamps_under())
	g.add_child(m)
	g.move_child(m, g.vworld.layer.get_index())
	return m
