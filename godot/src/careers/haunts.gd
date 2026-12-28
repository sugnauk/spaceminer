extends RefCounted
## Bosses that live somewhere (g.haunts). A home is a place in the universe that
## is always there: a giant beast's on the ground, or a giant's in space. No
## marker shows it until you have found it, and no lock keeps you out: you can go
## in far too early, run, and come back stronger. HOMES has a row for each.
##
## Finding one: people near by talk about it (gossip(), and one call on the radio
## when you are in its planet's space, _call()); fly over it, ping your scanner
## in range, or go there with a contract, and it is on your maps for good.
##
## The fight needs no contract. visit() gives surface.gd the terms for a landing
## at a home on the ground, prompt() is the way in at one in space. The first win
## there gives what the boss always drops, but nobody pays for it. From then on
## it is beaten: the boss stays dead and the place has changed (`after`). A
## contract for one sends you to its home (giants.gd places(), deep_hunts.gd
## make()), and there is none once it is beaten: each dies once (once.gd).
## Leave it alive and it has healed when you come back. It never moves away.
##
## A row: planet (its key), and for a home on the ground `site` (a story site in
## tools/content.py, which has the same key in its `home`), `scene` (surface.gd
## HuntScenes) and `called` (its own name); for one in space `turn` and `out`
## (where, from the station's side of the belt), `label`, `boats`. Both: name, col, found and beaten
## (what you are told), radio (who calls, once), talk and after (what crowds say
## before and after: [line, answer]). Its key is the boss's own, in giants.gd
## KINDS or FORMS, or deep_hunts.gd BEASTS. How to add one: docs/SYSTEMS.md, `haunts`.
##
## Store haunts: {heard {key: 1}, found {key: play time}, beaten {key: play time},
## visit {} (the landing you are on)}.

const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Lights := Color(1.0, 0.86, 0.6)
const Energy := preload("res://src/art/energy.gd")
const COL := Color("#d9b48a")
const HOMES := {
	"stilt": {"planet": "terra", "site": "old_stand", "scene": "stand", "called": "The Wrong Tree", "name": "The Old Stand", "col": Color("#9fd08a"),
		"found": "The Old Stand: a wood nobody has ever finished cutting. It's on your map now",
		"beaten": "The Old Stand is quiet. The loggers can go back to work",
		"radio": {"who": "Bettany Crull", "from": "Logging camp, Terra", "job": "dockhand", "seed": 4177,
			"say": "Is that a ship? Crull here, what's left of the logging crew at the Old Stand, %s of Greenfall. If you're passing, set down and tell me I'm not mad. The biggest tree in this wood was on the other side of the clearing yesterday."},
		"talk": [["My cousin quit logging. Good money, too. He says the biggest tree in the Old Stand moves.", "Trees don't move. How far?"],
			["Three crews have walked out of that wood on Terra. Nobody will go back for the saws.", "I saw the crawler. Something went through it from above."],
			["You want timber? Then somebody has to go and ask that tree nicely.", "I'm not going. You go."]],
		"after": [["They're cutting at the Old Stand again. There's a road right through the wood.", "So the tree stopped walking?"],
			["Have you seen what they've put up beside the logging road? It's a leg.", "Off a tree?"]]},
	"worm": {"planet": "shale", "site": "barefoot_sands", "scene": "den", "called": "Old Patience", "name": "The Barefoot Sands", "col": Color("#e8b36a"),
		"found": "The Barefoot Sands: a row of empty boots, and dunes no animal will cross. It's on your map now",
		"beaten": "The Barefoot Sands are only sand. The herds can cross again",
		"radio": {"who": "Oda Marrick", "from": "Herders' camp, Shale", "job": "flannel", "seed": 6112,
			"say": "Anybody up there with a gun and an hour to spare? Marrick, herder, down on Shale. My goats have stopped at the edge of the dunes and won't take another step. There are eleven pairs of boots standing out on that sand, and I can't find who they belong to."},
		"talk": [["Goat's gone up again. The herds on Shale go the long way round now.", "Round what?"],
			["They found a survey crew's boots on Shale. Laced up. In a row.", "And the crew?"],
			["My aunt keeps goats on Shale. She says take your shoes off if you have to walk there, and don't.", "Don't what?"]],
		"after": [["The herds are going straight over the sands on Shale again.", "Good. I like cheese."],
			["They've got drills on those dunes now. Same place the boots were.", "Did anybody ever come for the boots?"]]},
	"kraken": {"planet": "hoarfrost", "site": "cold_road", "scene": "den", "called": "The Ferryman", "name": "The Cold Road", "col": Color("#9fdcf2"),
		"found": "The Cold Road: an ice road whose lamps stop half way over the lake. It's on your map now",
		"beaten": "The Cold Road is open. They're lighting the lamps",
		"radio": {"who": "Marit Osk", "from": "Ice road camp, Hoarfrost", "job": "dockhand", "seed": 5208,
			"say": "Osk here, ice road, Hoarfrost. If you're carrying for the far shore, go round. We've lost a crawler and nine lamps in the middle of the lake. The ice there is four metres thick. It was four metres thick then, too."},
		"talk": [["There's an ice road on Hoarfrost that only goes half way.", "What's the point of half a road?"],
			["The drivers on Hoarfrost say something under the lake knocks.", "Ice makes noises. Everybody knows that."],
			["I had a parcel on that crawler. The one that went through the ice.", "They found the hole. It was very round."]],
		"after": [["You can see the ice road on Hoarfrost from the air now. Lamps all the way over.", "I'd still walk round."],
			["Parcels from Hoarfrost are on time again.", "Mine was wet."]]},
	"stone": {"planet": "redmarch", "site": "press_floor", "scene": "den", "called": "The Anvil", "name": "The Pressing Ground", "col": Color("#a9b7c4"),
		"found": "The Pressing Ground: two drilling rigs, as flat as plates. It's on your map now",
		"beaten": "Nothing hangs over the Pressing Ground but rain. The riggers can build again",
		"radio": {"who": "Dov Harrant", "from": "Drilling crew, Redmarch", "job": "engineer", "seed": 7731,
			"say": "Harrant, drilling crew, Redmarch. We're looking for a second opinion. We had two rigs on the slate here, nine metres tall. Now they're about as thick as my hand, and each one has a hole in it. There's a cloud up there that hasn't moved in a week."},
		"talk": [["Somebody's flattening rigs on Redmarch.", "A rival?"],
			["My brother's a rigger. He says never stand under a cloud that isn't going anywhere.", "How do you know where a cloud's going?"],
			["They sent an inspector to look at those rigs on Redmarch. He signed for them as sheet metal.", "Well, he's not wrong."]],
		"after": [["The rigs on Redmarch are up again. You can see the lights from the road.", "How tall?"],
			["That crew on Redmarch has a barb over the door as long as a truck.", "Off what?"]]},
	"spotted": {"planet": "lyceum", "site": "quiet_glass", "scene": "den", "called": "The Wandering Star", "name": "The Quiet Glass", "col": Color("#a8c8ff"),
		"found": "The Quiet Glass: an observatory with its dome shut, under stars that move. It's on your map now",
		"beaten": "The stars over the Quiet Glass stay where they are. They're opening the dome",
		"radio": {"who": "Ilse Quenby", "from": "The Quiet Glass, Lyceum", "job": "coat", "seed": 8846,
			"say": "This is the observatory at the Quiet Glass, on Lyceum. I would be grateful if any passing ship could look at the sky above us and count the stars in it. I make it a different number every night, and last night some of them came lower."},
		"talk": [["The observatory on Lyceum has shut. They say the stars have moved.", "Stars do move."],
			["I took the children to the Quiet Glass. They wouldn't open the dome. The Doctor was holding it shut.", "From the inside?"],
			["Nine stars over Lyceum went out together last month.", "Clouds."]],
		"after": [["Have you been to the show at the Quiet Glass? They play the fight every night.", "I know somebody who was in it."],
			["The dome's open again on Lyceum. You can look at a star, and it just sits there.", "Dull. I like it."]]},
	"moon": {"planet": "nyx", "turn": 2.35, "out": 760.0, "name": "The Split Moon", "label": "THE SPLIT MOON", "col": Color("#ff86d6"), "boats": true,
		"found": "The Split Moon: a dead moon, cracked down one side, and the crack glows. It's on your map now",
		"beaten": "The light in the Split Moon has gone out",
		"radio": {"who": "Ines Tolland", "from": "Survey boat, Nyx", "job": "pilot", "seed": 9120,
			"say": "Survey boat Second Look to anyone. We've a dead moon here past the belt, %s of the station, and there is a light in the crack. It gets brighter and dimmer. Slowly. Like something asleep. We are not going closer."},
		"talk": [["There's a moon off Nyx that's been dead since before anybody looked at it. It glows.", "Lava?"],
			["The survey boats out at Nyx have stopped answering jokes about that moon.", "One of their crew flew in for a look. Only as far as the first bend."],
			["If you ever go into the crack in that moon, take something small. Big ships don't fit, and small ones don't come back.", "That's not an argument for either."]],
		"after": [["Miners have moved into the Split Moon. It's hollow all the way through, they say.", "And who hollowed it?"],
			["That moon off Nyx went dark. Now there are work lamps in it.", "I liked it better when it was lamps."]]},
	"doukas": {"planet": "steadfast", "site": "kettle", "name": "The Kettle", "col": Color("#ffb067"),
		"found": "The Kettle: the deepest canyon on Steadfast, and one man who won't let anyone along its edge. It's on your map now",
		"beaten": "The road past the Kettle is open. Farside Mine can go back to work",
		"radio": {"who": "Hob Marrin", "from": "Farside Mine, Steadfast", "job": "dockhand", "seed": 6120,
			"say": "Marrin here, day shift at Farside Mine. We're stuck at the Kettle, %s of Greenfall, with six carts of ore and a madman on the road. He has a chariot. I'm not joking, two animals and everything. If you've a gun and a free hour, we've a hot stove."},
		"talk": [["Farside hasn't shipped ore in a fortnight. They say a general has closed the road.", "Whose general?"],
			["My brother drives a cart at the Kettle. A spear went past his ear, stopped, and went back.", "Spears don't go back."],
			["An army came home from Steadfast without its commander, years ago. Nobody asked where he was.", "Somebody should have asked."]],
		"after": [["The road at the Kettle is open again. First ore from Farside came in this morning.", "Is it true about the chariot?"],
			["Farside's miners kept his two woolbacks. They pull the carts now.", "Better than what they were doing."]]},
}
const EVERY := 0.5                # s between looks
const SEEN := 1500.0              # this near a home in space you have found it
const JUMPS := 3                  # contracts send you to a home this far off (giants.gd)
const CALL_T := 14.0              # s in a planet's space before somebody calls
const HAIL := 170.0
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
## The boats round a home in space: [hull, how far from its middle, where round it, how fast it goes round]
const WATCHERS := [["seeker", 560.0, 0.5, 0.010], ["prospector", 660.0, 2.5, -0.008], ["seeker", 610.0, 4.4, 0.009]]
const MINERS := [["cutter", 235.0, 0.35, 0.0], ["forge", 330.0, 1.35, 0.0], ["cutter", 300.0, 2.75, 0.0], ["mule", 470.0, 5.3, 0.0]]
## Where the miners' lamps hang in the split moon's crack (assets/deep/moon_off.webp).
const LAMPS := [Vector2(-138, 34), Vector2(-86, 26), Vector2(-34, 8), Vector2(18, -22), Vector2(72, -26), Vector2(124, -20)]
const HAILS := {
	"moon": {
		"before": ["Second Look here. Keep your distance, it doesn't like lamps.", "It's hollow, and there's one way in: the crack. We sent a probe. The probe sent us eleven seconds.",
			"The walls light up before it comes through them. That's all we learned, and it cost a boat.", "Something small might get round the bends. We're surveyors. We measure things and we go home."],
		"fight": ["We're leaving! We are leaving!", "Get that away from us!"],
		"after": ["It's quiet in there now. Good rock, too. Something polished it.", "We've lamps up as far as the first bend. Nobody wants to be the one who hangs the next.",
			"You're the one who went in? Your drinks are free here. We've only got coffee."]}}

var g
var store_key := "haunts"
var auto := true                  # people call you and talk of homes by themselves (off in tests)
var wait := EVERY
var near_t := 0.0                 # s you have been in this planet's space
var near_wi := -1
var hailed := 0
var fear := 0.0                   # 0 the boats go about their work .. 1 they have run
var _on := {}                     # key -> the planet it is at
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"heard": {}, "found": {}, "beaten": {}, "visit": {}}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	near_t = 0.0
	near_wi = -1
	fear = 0.0
	hailed = 0

# -------------------------------------------------------------- where they are

static func on_ground(key: String) -> bool:
	return HOMES[key].has("site")

func planet(key: String) -> int:
	if not _on.has(key):
		_on[key] = range(g.db.planets.size()).filter(func(i): return g.sites.capitals.planet_key(str(g.db.planets[i].name)) == str(HOMES[key].planet))[0]
	return _on[key]

func site(key: String) -> Dictionary:
	return g.sites.site(str(HOMES[key].site))

## Where it is over its planet: the zone it is landed from, or the place itself.
func spot(key: String) -> Vector2:
	var h: Dictionary = HOMES[key]
	if h.has("site"):
		return g.landing.beacons.spot(str(h.site))
	var wi := planet(key)
	var rg: Dictionary = g.rocks.ring(wi)
	return g.mothers.clear_spot(wi, ((rg.c as Vector2) + Vector2.from_angle(float(g.rocks.base_angle()) + float(h.turn)) * (float(rg.out) + float(h.out))).round())

## Dead: killed here, or anywhere else before it had a home (once.gd).
func beaten(key: String) -> bool:
	return st().beaten.has(key) or g.once.st().dead.has(key)

func found(key: String) -> bool:
	return st().found.has(key)

## Does this landing site show on your maps, and can you land there? Only a
## home you haven't found says no (explore.gd cave_known()).
func known(s: Dictionary) -> bool:
	var key := str(s.get("home", ""))
	return not HOMES.has(key) or found(key) or str(g.ground.active().get("site_key", "")) == str(s.key)

func find(key: String):
	if found(key):
		return
	st().found[key] = float(g.S.play_time)
	st().heard[key] = 1
	g.notify(str(HOMES[key].found), HOMES[key].col)
	g.audio.play("scan_done" if g.audio.streams.has("scan_done") else "collect", Vector2.ZERO, -6.0)

## A scanner ping from p that reaches this far (explore.gd). How many it found.
func swept(wi: int, p: Vector2, reach: float) -> int:
	var n := 0
	for key in HOMES:
		if planet(key) == wi and not found(key) and p.distance_to(spot(key)) < reach:
			find(key)
			n += 1
	return n

## The homes in space round planet wi that go on your maps: [{p, name, col}].
func marks(wi: int) -> Array:
	return HOMES.keys().filter(func(k): return not on_ground(k) and found(k) and planet(k) == wi).map(func(k):
		return {"p": spot(k), "name": str(HOMES[k].name), "col": Color("#9fb3c8") if beaten(k) else HOMES[k].col})

## Which way q lies from p, in words.
static func way(p: Vector2, q: Vector2) -> String:
	return WAYS[posmod(roundi((q - p).angle() / (TAU / 8.0)), 8)]

# ------------------------------------------------------------------ each step

func step(dt: float):
	wait -= dt
	near_t += dt
	if wait > 0.0:
		return
	wait = EVERY
	var wi := int(g.S.current)
	if wi != near_wi:
		near_wi = wi
		near_t = 0.0
		fear = 0.0
	if g.scenes.in_mode() or g.scenes.busy() or g.lightspeed.busy() or g.deep.inside() or g.guided.active():
		return
	var me: Vector2 = g.S.player
	for key in HOMES:
		if planet(key) != wi:
			continue
		var d := me.distance_to(spot(key))
		if d < (float(g.landing.beacons.R) if on_ground(key) else SEEN):
			find(key)
		elif auto and near_t > CALL_T and not st().heard.has(key) and _quiet():
			_call(key)
	if not here().is_empty():
		var hot: bool = g.pilot.engaged() or not g.S.worlds[wi].get("warships", []).is_empty() and g.combat.flag_down()
		fear = move_toward(fear, 1.0 if hot else 0.0, EVERY * (0.5 if hot else 0.08))

func _quiet() -> bool:
	return not g.combat.flag_down() and not g.pilot.engaged() and not g.law.in_prison() and not g.paused

## Somebody near by tells you, once, that something isn't right there.
func _call(key: String):
	st().heard[key] = 1
	var r: Dictionary = HOMES[key].radio
	var from := Vector2.ZERO
	var to := spot(key)
	if on_ground(key):
		var on: Dictionary = g.landing.beacons.on_disc(str(site(key).body))
		from = on.get("greenfall", Vector2.ZERO)
		to = on.get(str(HOMES[key].site), Vector2.ZERO)
	g.comms.say(str(r.who), str(r.from), str(r.say) % way(from, to) if str(r.say).contains("%s") else str(r.say), COL, false, false, "", _face(r))

static func _face(r: Dictionary) -> Dictionary:
	return Portrait.make({"name": str(r.who), "out": str(r.job), "seed": int(r.seed), "cloth": int(Folk.make(str(r.job), int(r.seed)).cloth)})

## What crowds near by say about them (galaxy/legacy.gd gossip()).
func gossip(si: int) -> Array:
	var out: Array = []
	for key in HOMES:
		if g.db.system_of(planet(key)) == si:
			for l in HOMES[key].after if beaten(key) else HOMES[key].talk:
				out.append({"line": l[0], "back": l[1], "tone": "any", "k": "home", "v": 0.9})
	return out

# ---------------------------------------------------------------- the fights

## It is dead, at home. For good.
func beat(key: String):
	if not HOMES.has(key) or st().beaten.has(key):
		return
	if g.once.kill(key):                          # (which comes back here)
		return
	find(key)
	st().beaten[key] = float(g.S.play_time)
	g.notify(str(HOMES[key].beaten), HOMES[key].col)

## It is alive, at home, and you can go there.
func stands(key: String) -> bool:
	return HOMES.has(key) and not beaten(key) and g.progress.planet_open(planet(key))

## ... and near enough to system si for a contract on foot given out there.
func waits(key: String, si: int) -> bool:
	return stands(key) and g.legacy.jumps_to(si, g.db.system_of(planet(key))) <= JUMPS

## Terms for a giant's contract at its home (giants.gd make()).
func terms(key: String, m: Dictionary):
	var h: Dictionary = HOMES[key]
	m.hunt.merge({"home": key, "scene": str(h.scene), "name": str(h.called)}, true)
	m.seed = int(site(key).seed)                  # the same wood every time

## You land at a home on the ground with no contract there: the boss, asleep, or
## what became of the place. {} for any other site.
func visit(s: Dictionary) -> Dictionary:
	var key := str(s.get("home", ""))
	if not HOMES.has(key):
		return {}
	find(key)
	var was: Dictionary = st().visit
	if g.once.outlaw(key):
		return _call_on(key, s, was)
	if str(was.get("site_key", "")) == str(s.key) and bool(was.hunt.get("done", false)):
		return was                                # a save made beside it, dead: its parts are still there
	var m: Dictionary = g.giants.make(g.giants.kind_of(key), g.db.system_of(planet(key)), s)
	m.reward = 0
	m.erase("from")
	m.id = "h" + str(m.id)
	m.name = str(HOMES[key].name)
	m.hunt.stray = true
	if beaten(key):
		m.hunt.after = true
	st().visit = m
	return m

## The same for a person (bosses.gd): the terms of a bounty nobody pays.
func _call_on(key: String, s: Dictionary, was: Dictionary) -> Dictionary:
	if str(was.get("site_key", "")) == str(s.key) and was.has("spoils"):
		return was                                # dead, and what they wore may still lie there
	if beaten(key):
		return {}
	var m: Dictionary = g.bosses.make(key, g.db.system_of(planet(key)))
	if m.is_empty():
		return {}
	m.reward = 0
	m.erase("mtwist")
	m.id = "h" + str(m.id)
	m.name = str(HOMES[key].name)
	m.stray = true
	st().visit = m
	return m

## You lift off from one (big_hunts.gd left_stray(), surface.gd leave()).
func left(_m: Dictionary):
	st().visit = {}

# ------------------------------------------------------------------ in space

## The home in space round this planet, or "".
func here() -> String:
	var wi := int(g.S.current)
	for key in HOMES:
		if not on_ground(key) and planet(key) == wi:
			return key
	return ""

## interact.gd: at the way in, or beside one of the boats.
func prompt() -> Dictionary:
	var key := here()
	if key == "" or g.guided.active():
		return {}
	var at := spot(key)
	var me: Vector2 = g.S.player
	if not beaten(key) and str(g.dhunts.active().get("home", "")) != key and me.distance_to(at) <= g.dhunts.REACH:
		var of: Dictionary = g.dhunts.BEASTS[key]
		var o := {"beast": key}
		var small: bool = g.dhunts.fits({"beast": key})
		var lent: bool = not small and bool(g.bhunts.st().met)
		return {"kind": "deep", "text": str(of.enter) if small else "Take Hedda's %s into %s" % [g.dhunts.loan_name(o), of.into] if lent else "%s: your ship is too big" % str(HOMES[key].name), "short": "GO IN", "pos": at,
			"held": "Lose whoever is after you first" if g.pilot.engaged() else "" if small or lent else "Too big for %s. Come back in a small ship" % of.into, "run": func(): return go_in(key)}
	for b in boats():
		if me.distance_to(b.p) < HAIL:
			return {"kind": "hail", "text": "Hail the %s" % ("mining crew" if beaten(key) else "survey boat"), "short": "HAIL", "pos": b.p, "held": "", "run": func(): return hail(key)}
	return {}

func go_in(key: String) -> bool:
	if g.deep.inside() or beaten(key):
		return false
	find(key)
	g.deep.enter(key, {"tier": clampi(1 + int(g.dhunts.st().done), 1, g.jobs.TOP) + 1, "hull": -1 if g.dhunts.fits({"beast": key}) else g.dhunts.loan({"beast": key}), "on_end": func(how: String): came_out(key, how)})
	return true

## Out again. Won: what it always drops, a blueprint with it, and no pay.
func came_out(key: String, how: String):
	if how != "won":
		if bool(g.bhunts.st().met):
			g.bhunts.say(str(g.dhunts.BEASTS[key].back))
		else:
			g.notify("You're out. It will have healed by the time you go back in", HOMES[key].col)
		return
	var o: Dictionary = g.dhunts.make(-1, key)
	g.dhunts.killed(o)
	var got: Array = []
	for k in o.reward.items:
		g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(o.reward.items[k])
		got.append("%d x %s" % [int(o.reward.items[k]), str(g.db.data.RES[int(k)].name)])
	if not got.is_empty():
		g.notify("Out of the wreck of it: %s" % ", ".join(got), Color("#8fe07a"))
	if o.reward.has("blueprint"):
		g.goals.grant_blueprint(str(o.reward.blueprint), str(HOMES[key].name))
	if bool(g.bhunts.st().met):
		g.bhunts.say(str(g.dhunts.BEASTS[key].done))

# ----------------------------------------------------------------- the boats

func hail(key: String) -> bool:
	var row: Dictionary = HAILS[key]
	var l: Array = row.fight if fear > 0.3 else row.after if beaten(key) else row.before
	var r: Dictionary = HOMES[key].radio
	if beaten(key):
		r = {"who": "Pell Abara", "from": "Mining crew, Nyx", "job": "engineer", "seed": 5521}
	g.comms.say(str(r.who), str(r.from), str(l[hailed % l.size()]), COL, false, true, "", _face(r))
	hailed += 1
	return true

## Who is out there now: [{m (hull), p, a, sc, work}]. Fewer at night; in a fight they run.
func boats() -> Array:
	var key := here()
	if key == "" or not bool(HOMES[key].get("boats", false)) or fear >= 1.0:
		return []
	var h: float = g.routines.hour()
	var at := spot(key)
	var done := beaten(key)
	var list: Array = MINERS if done else WATCHERS
	if h < 6.0 or h > 22.0:
		list = list.slice(0, 2 if done else 1)
	var out: Array = []
	for i in range(list.size()):
		var q: Array = list[i]
		var a := float(q[2]) + float(q[3]) * float(g.time)
		var run := fear * fear * 1500.0
		var p := at + Vector2.from_angle(a) * (float(q[1]) + run) + Vector2(sin(g.time * 0.31 + i * 2.0), cos(g.time * 0.27 + i)) * 7.0
		var face := a if fear > 0.02 else (a + PI if done else a + PI * 0.5 * signf(float(q[3])))
		out.append({"m": "vx_ship_" + str(q[0]), "p": p, "a": face, "sc": 0.72, "work": done and i < 3 and fear < 0.02})
	return out

func draw_voxel(v):
	var key := here()
	if key == "":
		return
	var at := spot(key)
	if not g.drawer.visible(at, 1100.0):
		return
	var none := Color(0, 0, 0, 1)
	for b in boats():
		if not v.has_sprite(b.m) or not g.drawer.visible(b.p, 120.0):
			continue
		var fwd := Vector2.from_angle(b.a)
		v.put(b.m, b.p, b.a, b.sc, none, 0.0, b.p.y + 40.0)
		for e in v.anchor(b.m, "engine", b.p, b.a, float(b.sc)):
			g.strikes.plume(v, e, -fwd, 0.7 if fear > 0.02 else 0.1, g.strikes.ENGINE, 0.6)
		if b.work or not beaten(key):               # its lamps on the rock
			v.add_light(b.p + fwd * 60.0, 26.0, 130.0, Lights, 1.1)
	if beaten(key) and fear < 0.5:
		_diggings(v, at)

## Lamps up the crack, and what they have cut out of it.
func _diggings(v, at: Vector2):
	for i in range(LAMPS.size()):
		var p: Vector2 = at + LAMPS[i]
		Energy.orb(v, p, 5.5, v.energy(Lights), float(g.time) + i * 1.7, 4.0, p.y)
	var none := Color(0, 0, 0, 1)
	for i in range(4):
		var p := at + Vector2(300 + (i % 2) * 44, -60 + i * 30)
		v.put("vx_int_crates", p, 0.3 * i, 1.0, none, 0.0, p.y)

## The miners' cutters, for traffic.beams_now().
func beams(now: float) -> Array:
	var out: Array = []
	if here() == "" or not beaten(here()):
		return out
	for b in boats():
		if b.work and fmod(now * 0.5 + (b.p as Vector2).x * 0.01, 1.0) < 0.7:
			var d := Vector2.from_angle(b.a)
			out.append([b.p + d * 34.0, b.p + d * 104.0 + d.orthogonal() * sin(now * 0.7) * 9.0, 3.0, Color(1.0, 0.55, 0.2), "jet"])
	return out
