extends RefCounted
## Bosses you kill once (g.once): the named outlaws (onfoot/bosses.gd), the
## giant beasts (planets/giants/giants.gd) and the giants of space
## (careers/deep_hunts.gd). Dead is dead: no contract, call or chance meeting
## brings one back. Mini bosses (onfoot/ringleaders.gd) are the ones you can
## fight again and again.
##
##  * An id: the outlaw's key, a giant's kind (its form for the rays: "stone",
##    "spotted") or a space giant's beast. ORDER has them all, easiest first.
##  * kill(id): told by whoever sees it die. It is off every list from then on
##    (forget()), and the body has a clue to another one still alive (trail()).
##    A clue puts an outlaw's contract on the boards of their region whatever
##    you have done before, and a giant at the top of Hedda's list. Clues never
##    lock anything: fight them in any order.
##  * What a dead boss gave can't be lost for good, because it can't be won
##    again. rescue(items) is told what is being lost (left on a site, a body
##    box that ran out, a ship that went down: losses.gd, derelict.gd,
##    floor_items.gd) and has such things brought to your base when there is
##    room. Anything else is lost as usual.
##
## A save from before this has nobody dead here, whatever was beaten: every boss
## can be fought once more, for the gear luck kept from you.
##
## Store once: {dead {id: play time}, trail {id: play time}, owed [{k, n, gd?}]}.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Deep := preload("res://src/careers/deep_hunts.gd")
const COL := Color("#ffcf4a")
const EVERY := 1.0
const ORDER := ["ivy", "malo", "hill", "stilt", "dax", "worm", "keeper", "tinman", "moon", "vale", "kraken", "stone", "nebula", "vesna", "crab", "stag", "ring",
	"greenwing", "spotted", "storm", "doukas", "marshal", "hole", "thorn", "sun", "grave", "king", "wound", "ram", "squat", "warden"]
## The armour made of a giant's parts. The three rays share theirs.
const MAKES := {"worm": "greatworm", "hill": "hillback", "kraken": "kraken", "crab": "crab", "stilt": "stilt", "stone": "stoneray", "spotted": "eagleray", "storm": "stormray"}
const RAYS := ["stone", "spotted", "storm"]
## What you find that leads to them.
const CLUES := {
	"ivy": "A grave map in red ink, signed with a demon's face: Ivy Sorrow. Half the graves on it are still full.",
	"dax": "A toll receipt from the Narrows, torn in half. On the back: \"Dax Hollow doesn't pay. Dax Hollow collects.\"",
	"tinman": "A bill for plate steel, enough for a ship, made out to one man. They call him the Tinman.",
	"vesna": "Three uniforms of three armies, all cut for the same scout. The name tape says Kroll.",
	"king": "A last message from a dead ship. The crew say the husks have started to kneel, and that somebody is wearing a crown of horns.",
	"keeper": "A burial list for the Graveyard. Everybody on it is down twice, the second time in the Gravekeeper's hand.",
	"malo": "Two letters from Rask Malo, promising the same guns to both sides of the same war.",
	"vale": "A ledger page: a judge, a price, a date. Orrin Vale's initials are beside every line.",
	"marshal": "A Concord warrant, never filed, with a neat hole through the middle. The marshal who signed it stopped answering calls.",
	"greenwing": "A pilot's log. The last line says there is a green light on in the dark, and that they are going to see who needs help.",
	"thorn": "A strip of Swarm hide marked in the Vharr way. It is a warning, about one of their own: Thornmother.",
	"warden": "A hatchery roster out of the Vharr war base. One keeper has stood every watch for eleven years.",
	"doukas": "Marching orders for an army that was sent home thirty years ago, dated last week and signed by its general: Theron Doukas.",
	"worm": "A survey crew's boots, full of sand, and a drawing of the ground opening like a mouth.",
	"hill": "Two maps of the same meadow, a year apart. One of the hills has moved.",
	"kraken": "A driller's notebook. The ice is four metres thick, and something knocked on it from below.",
	"stone": "A photograph of a flattened rig with one clean hole through it, and a shadow at the edge shaped like a kite.",
	"spotted": "A star chart with one patch crossed out. \"These ones move\", somebody has written.",
	"crab": "Three survey maps of one lava field. The small volcano is somewhere else on each.",
	"stilt": "A logger's tally of the trees in one clearing. It is a different number every morning.",
	"stag": "A tracker's book with a flower pressed in it. The last page says a light came on between the trees, and then it ran.",
	"moon": "A recording from a dead moon: a slow scraping, and it is coming from the inside.",
	"nebula": "A pilot's sketch of lamps in a cloud, far too many and far too even to be ships.",
	"ring": "A long scratch down a hull plate, and ice in it that never melts.",
	"storm": "A picture from a lost buoy: the eye of a storm, and a wing across all of it.",
	"hole": "A navigator's sum, done nine times. Something is holding still next to a black hole, where nothing can.",
	"sun": "Sunglasses, melted. In the pocket there is a drawing of a moth in front of a star.",
	"grave": "A distress call that has been answered by eleven ships. None of them has called back.",
	"wound": "A miner's letter home. The moon has gone soft underfoot, and there is a lamp on the horizon that gets brighter.",
	"ram": "A whaler's iron, bent double. The log it was wrapped in says it never came to them. They were in its way.",
	"squat": "A dock log from an outlaw base nobody runs any more. Forty ships out, on the last day. The last line says: something in the cave.",
}

var g
var store_key := "once"
var wait := EVERY

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"dead": {}, "trail": {}, "owed": []}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------ dead or alive

func dead(id: String) -> bool:
	return st().dead.has(id) or g.haunts.beaten(id)      # (beaten at home before this was kept)

static func outlaw(id: String) -> bool:
	return preload("res://src/onfoot/bosses.gd").TABLE.has(id)

static func space(id: String) -> bool:
	return Deep.BEASTS.has(id)

## The id of a giant's hunt (its terms), or of what lives in this land.
static func giant(terms: Dictionary) -> String:
	var id := str(terms.get("form", ""))
	if id == "":
		id = str(terms.kind)
	return "storm" if id == "ray" else id      # a hunt on the ground, from before it lived in a storm cloud

func name_of(id: String) -> String:
	if outlaw(id):
		return str(g.bosses.TABLE[id].name)
	if space(id):
		return g.dhunts.name_of(id)
	return str((g.giants.FORMS[id] if g.giants.FORMS.has(id) else g.giants.KINDS[id]).name)

## It died, for good. True the first time.
func kill(id: String) -> bool:
	if dead(id) or not id in ORDER:
		return false
	st().dead[id] = float(g.S.get("play_time", 0.0))
	st().trail.erase(id)
	forget(id)
	g.haunts.beat(id)
	g.runs.killed(id)
	g.logbook.boss(id)
	_clue(id)
	return true

## Off every board and every list it is still on.
func forget(id: String):
	var offers: Dictionary = g.ground.st().offers
	for k in offers:
		if offers[k] is Array:
			offers[k] = (offers[k] as Array).filter(func(m): return str(m.get("named", "")) != id)
	var o: Dictionary = g.bhunts.open()
	if not o.is_empty() and giant(o.hunt) == id:
		g.bhunts.st().open = {}
	if str(g.bhunts.st().tip) == id:
		g.bhunts.st().tip = ""
	var s: Dictionary = g.bhunts.st().stray
	if not s.is_empty() and giant(s.m.hunt) == id and not g.bhunts.on_stray():
		g.bhunts.st().stray = {}
	g.dhunts.forget(id)

# --------------------------------------------------------------- the trail

func led(id: String) -> bool:
	return st().trail.has(id)

## Can a clue to it be of any use to you yet?
func _open(id: String) -> bool:
	if outlaw(id):
		return true
	return g.dhunts.unlocked() and (not g.dhunts.big(id) or g.dhunts.sends(id)) if space(id) else g.giants.unlocked()

## The next one a clue would lead to: a little harder than the last, or
## failing that whoever is left. "" when nobody is.
func next_after(id: String) -> String:
	var i := ORDER.find(id)
	for k in ORDER.slice(i + 1) + ORDER.slice(0, maxi(i, 0)):
		if not dead(k) and not led(k) and _open(k):
			return k
	return ""

func _clue(from: String):
	var id := next_after(from)
	if id == "":
		return
	st().trail[id] = float(g.S.get("play_time", 0.0))
	if not outlaw(id) and not space(id):
		g.bhunts.st().tip = id
	g.comms.say("Found on " + name_of(from) if outlaw(from) else "Found beside the " + name_of(from), "A clue", str(CLUES[id]), COL)
	g.notify("A clue to %s. %s" % [_the(id), where(id)], COL)

func _the(id: String) -> String:
	return name_of(id) if outlaw(id) else ("an " if name_of(id).left(1) in ["I", "E"] else "a ") + name_of(id)

## Where to look for somebody a clue names.
func where(id: String) -> String:
	if g.haunts.HOMES.has(id):
		return ("Look around %s: people there talk about them" if outlaw(id) else "It lives somewhere around %s, and people there talk about it") % str(g.db.planets[g.haunts.planet(id)].name)
	if not outlaw(id):
		return "Hedda Averill will find its tracks"
	var d: Dictionary = g.bosses.TABLE[id]
	if d.has("region"):
		return "Wanted on the contract boards of %s" % g.regions.name_of(str(d.region))
	if d.has("near"):
		return "Wanted on the contract boards of %s" % " and ".join(g.bosses.homes(id).map(func(si): return str(g.db.systems[si].name)))
	return "Wanted on the contract boards of the %s" % " and the ".join((d.culture as Array).map(func(c): return str(g.galaxy.CULTURES[c].name)))

## The clues to outlaws you hold, for the Contracts app (app_contracts.gd).
func entries(app) -> Array:
	var out: Array = []
	for id in st().trail:
		if not outlaw(id) or str(g.ground.active().get("named", "")) == id or g.runs.state(id) in ["called", "on"]:
			continue
		var e: Dictionary = app._e("clue:" + str(id), "onfoot", "A clue to " + name_of(id), "Their armour and gun", "Found on somebody you beat", false)
		e.gm = {"named": id}
		e.sig = true
		e.desc = str(CLUES[id])
		e.tier = int(g.bosses.TABLE[id].tier) - 1
		e.foot = true
		e.lock = where(id)
		out.append(e)
	return out

# ------------------------------------------------- what can't be won again

## How many of each part this giant gives: all that its armour set takes, or
## one of each where nobody has made a set of it yet (the Lantern stag).
func parts(id: String) -> Dictionary:
	var out := {}
	if not MAKES.has(id):
		if g.giants.KINDS.has(id):
			for k in _part_keys(id):
				out[str(k)] = 1
		return out
	var mine := _part_keys(id)
	for b in g.crafting.bps():
		var item := str(b.get("item", "")).split(":")
		if item.size() == 3 and item[0] == "suit" and item[2] == str(MAKES[id]):
			for k in b.loot:
				if str(k) in mine:
					out[str(k)] = int(out.get(str(k), 0)) + int(b.loot[k])
	return out

## A giant's own parts, not the horns and hides that any animal has.
func _part_keys(id: String) -> Array:
	var kind := "ray" if id in RAYS else id
	var d: Dictionary = g.giants.KINDS[kind]
	return [d.always] + (d.parts as Dictionary).values()

func part_items(id: String) -> Array:
	var p := parts(id)
	return p.keys().map(func(k): return {"k": k, "n": int(p[k])})

## Is this something only a dead boss had?
func special(k: String) -> bool:
	var q := k.split(":")
	if q[0] == "gun" and q.size() > 1:
		return g.bosses.TABLE.keys().any(func(b): return dead(b) and str(g.bosses.TABLE[b].gun) == q[1])
	if q[0] == "suit" and q.size() > 2:
		if q[2] in RAYS.map(func(b): return MAKES[b]):      # any ray's parts make any of the three
			return RAYS.any(dead)
		return g.bosses.TABLE.keys().any(func(b): return dead(b) and str(g.bosses.TABLE[b].set) == q[2]) or MAKES.keys().any(func(b): return dead(b) and str(MAKES[b]) == q[2])
	return ORDER.any(func(b): return (MAKES.has(b) or g.giants.KINDS.has(b)) and dead(b) and k in _part_keys(b))

func owes(k: String) -> bool:
	return (st().owed as Array).any(func(it): return _same(str(it.k), k))

static func _same(a: String, b: String) -> bool:
	return a == b or a.begins_with("gun:") and b.begins_with("gun:") and a.get_slice(":", 1) == b.get_slice(":", 1)

## These are being lost: keep what can't be won again. Returns those.
func rescue(items: Array) -> Array:
	var out: Array = []
	for it in items:
		if int(it.get("n", 1)) > 0 and special(str(it.k)):
			var q := {"k": str(it.k), "n": int(it.get("n", 1))}
			if it.get("gd") is Dictionary:
				q.gd = (it.gd as Dictionary).duplicate(true)
			out.append(q)
	st().owed.append_array(out)
	return out

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = EVERY
	if (st().owed as Array).is_empty() or g.scenes.in_mode() or g.scenes.busy():
		return
	var got := deliver()
	if not got.is_empty():
		g.notify("Brought to your base: %s" % g.losses.text(got), COL)

## Put what is owed in your base, as far as there is room. Returns what went in.
func deliver() -> Array:
	var got: Array = []
	var left: Array = []
	for it in st().owed:
		var q := str(it.k).split(":")
		match q[0]:
			"suit":
				if not g.personal.owns(q[1], q[2]):
					g.personal.grant(q[1], q[2])
					g.losses.unstored(q[1], q[2])        # at your base, not aboard
					got.append(it)
			"gun":
				if g.home.guns().size() < g.home.gun_cap():
					g.home.guns().append(it.gd if it.has("gd") else GunMods.from_item(str(it.k)))
					got.append(it)
				else:
					left.append(it)
			_:
				var n := mini(int(it.n), g.losses.safe_room())
				if n > 0:
					g.gear._add(g.losses.safe(), str(it.k), n)
					got.append({"k": str(it.k), "n": n})
				if n < int(it.n):
					left.append({"k": str(it.k), "n": int(it.n) - n})
	st().owed = left
	return got
