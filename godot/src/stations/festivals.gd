extends RefCounted
## The festivals of the peaceful races, held on the great stations in turn
## (g.festivals): when each is, where, how big it has grown and what you have
## done there. What goes up on the deck is stations/festival_deck.gd, what you
## can do there festival_play.gd, the host and the stalls festival_panel.gd, the
## work in space careers/festival_jobs.gd (g.fjobs).
##
## One at a time, Song Night (Oruun) and The Bloom (Thessil) by turns: told
## NOTICE ahead by the news, a call and the galaxy map, then LAST long (two
## station days), then GAP of quiet. A station takes its turn when it is a
## place you can reach, has a deck for it and isn't the Swarm's.
##
## Everything you do for one counts `help`; LEVELS says what it takes to make it
## grow. Each step fills the deck (more lanterns, more guests, the flower
## further open) and brings its thanks: dishes on the house, the stalls at half
## price, and a piece nobody sells.
##
## State: S.festivals = {n, cur: {n, kind, si, t0, t1, told, help, did, level,
## got, bits}, past: [systems, newest last], best: {kind: level}, next: s of
## play time when the next one is announced}. did: {what you did: times}; bits:
## lights you hung round the station [[x, y]]; got: the piece was fetched.

const Deck := preload("res://src/stations/festival_deck.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const TubePlans := preload("res://src/stations/tube_plans.gd")

const FIRST := 1500.0                 # s of play before the first is announced
const SOON := 60.0                    # and in a game that is older than that
const NOTICE := 900.0
const LAST := 2880.0                  # two station days (routines.gd HOUR)
const GAP := 2400.0
const FAR := 4                        # jumps
const TURNS := 5                      # stations that must have had one since
const LEVELS := [0, 3, 7, 12]         # help it takes
const LEVEL_NAMES := ["Just beginning", "Filling up", "In full swing", "The talk of the lanes"]
const HELP := {"visit": 1, "song": 1, "bloom": 1, "lantern": 1, "job": 2}
const MOST := {"visit": 1, "song": 3, "bloom": 3, "lantern": 1, "job": 6}
const TRUST := {"song": 8.0, "bloom": 8.0, "lantern": 4.0}      # jobs pay their own
const HALF := 0.5
const NAMES := {"song": "Song Night", "bloom": "The Bloom"}
const RACE := {"song": "oruun", "bloom": "thessil"}
const COL := {"song": Color("#ffcf7a"), "bloom": Color("#ff9ac0")}
const HOST := {"song": "Choirmaster Ilune", "bloom": "Gardener Tansel"}
const DISHES := {"song": ["bell_cakes", "hush_tea"], "bloom": ["petal_tart", "nectar_cup"]}
const PIECES := {"song": ["fest_bells", "fest_lamp", "fest_step"], "bloom": ["fest_pot", "fest_garland", "fest_jar"]}
const PRIZE := {"song": "fest_tree", "bloom": "fest_bloom"}
## What they sell and the one they give (decor.gd CATALOGUE).
const DECOR := {
	"fest_bells": {"name": "Rack of glass bells", "price": 6500, "fest": "song", "glow": Color(1.0, 0.78, 0.45),
		"desc": "Three bells from Song Night on a plum wood stand. They ring very quietly when a ship docks."},
	"fest_lamp": {"name": "Wishing lantern", "price": 4800, "fest": "song", "glow": Color(1.0, 0.75, 0.4),
		"desc": "One that was never let go. The Oruun say it is saving itself."},
	"fest_step": {"name": "A step of the song", "price": 3600, "fest": "song", "glow": Color(0.8, 0.7, 1.0), "layer": "floor",
		"desc": "A lit floor step from Song Night. You can walk on it. You will want to."},
	"fest_tree": {"name": "The little Bell Tree", "price": 0, "fest": "song", "prize": true, "glow": Color(1.0, 0.8, 0.45),
		"desc": "The great one in miniature, every bell tuned to match. The choir gives it to people who made the night what it was."},
	"fest_pot": {"name": "Bloom pot", "price": 4200, "fest": "bloom", "glow": Color(1.0, 0.7, 0.8), "sway": true,
		"desc": "Cut from the flower beds of The Bloom. It opens in the morning, whatever your ship thinks morning is."},
	"fest_garland": {"name": "Garland arch", "price": 7200, "fest": "bloom", "glow": Color(1.0, 0.72, 0.78),
		"desc": "A small gate of living wood in flower. Stand it anywhere and people will walk through it."},
	"fest_jar": {"name": "Jar of petals", "price": 3200, "fest": "bloom", "glow": Color(1.0, 0.62, 0.74),
		"desc": "Everything that fell on the last evening, swept up by hand. It still smells of rain."},
	"fest_bloom": {"name": "Daughter of the Great Bloom", "price": 0, "fest": "bloom", "prize": true, "glow": Color(1.0, 0.65, 0.75), "sway": true,
		"desc": "Grown from the Great Bloom itself. The Thessil don't sell these. They choose who looks after them."},
}
## The call that tells you, the one as it opens, one as it grows, and the last.
const SAY := {
	"song": {"soon": "The choir goes to {place} next. Song Night, two days of it, and we are never ready. Come and listen. Or come and carry something.",
		"open": "It has begun. The first bell has rung at {place}, and somebody has already dropped a tray. Come and sing with us.",
		"grow": ["", "Do you hear that? They are coming up from the lower docks to listen.", "The whole hall is singing. I had to stop and just stand there for a moment.",
			"They can hear us in the lanes, pilot. Ships are slowing down as they pass. Come and see me. The choir has something for you."],
		"end": "The last lantern has gone up over {place}. The deck is quiet now, but it is a good quiet. Thank you for coming."},
	"bloom": {"soon": "We're taking the Great Bloom to {place}! It's still a bud, and it's sulking about the journey. Two days. Come and help it open.",
		"open": "The Bloom has begun at {place}. The flower is in its bed and everybody is pretending not to stare at it. Come and stare with us.",
		"grow": ["", "It moved! The outer leaves have come down. Come and look, quick, before I cry on it.", "It's opening. People keep walking into each other because they're looking up.",
			"It's all the way open. I've been doing this for thirty years and it has never opened this far. Come and find me. There's a daughter plant with your name on the pot."],
		"end": "The Bloom is over at {place}. We're sweeping up petals and nobody wants to be the one who finishes. Thank you, friend."}}

var g
var store_key := "festivals"
var tick := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"n": 0, "cur": {}, "past": [], "best": {}, "next": -1.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

static func rows() -> Dictionary:
	var out := {}
	for k in DECOR:
		var r: Dictionary = {"model": "vx_" + k, "cat": "festival", "layer": "main", "size": [1, 1], "sway": false}
		r.merge(DECOR[k], true)
		out[k] = r
	return out

# --------------------------------------------------------------- the calendar

func cur() -> Dictionary:
	return st().cur

## "" none, "soon" announced, "on".
func phase() -> String:
	var c := cur()
	if c.is_empty() or now() >= float(c.t1):
		return ""
	return "on" if now() >= float(c.t0) else "soon"

## The festival being held at this system now ("" none).
func at(si: int) -> String:
	return str(cur().kind) if phase() == "on" and int(cur().si) == si else ""

func at_world(wi: int) -> String:
	return at(g.db.system_of(wi)) if wi == g.universe.station_planet(g.db.system_of(wi)) else ""

## You come up into a station: whether it is decked out (exchange_dock.gd _swap).
func dock(opts: Dictionary):
	var k := at_world(int(opts.get("wi", g.S.current)))
	var had := str(opts.get("festival", ""))
	opts.erase("festival")
	if k != "" and not bool(opts.get("home", false)):
		opts["festival"] = k
		if had != k:
			did("visit")
		g.fjobs.docked(int(opts.get("wi", g.S.current)))

func level() -> int:
	return int(cur().get("level", 0))

static func level_of(help: int) -> int:
	var l := 0
	for i in range(LEVELS.size()):
		if help >= int(LEVELS[i]):
			l = i
	return l

## How far to the next step, "" at the top.
func to_next() -> String:
	if level() >= LEVELS.size() - 1:
		return ""
	return "%d more to \"%s\"" % [int(LEVELS[level() + 1]) - int(cur().help), str(LEVEL_NAMES[level() + 1])]

static func span(s: float) -> String:
	var m := maxi(1, ceili(s / 60.0))
	return "%d min" % m

func when_text() -> String:
	match phase():
		"soon":
			return "starts in " + span(float(cur().t0) - now())
		"on":
			return "%s left" % span(float(cur().t1) - now())
	return ""

## For the galaxy map: what is or will be on at this system, "" for nothing.
func text(si: int) -> String:
	if phase() == "" or int(cur().si) != si:
		return ""
	return "%s, %s%s" % [str(NAMES[cur().kind]), when_text(), (". " + str(LEVEL_NAMES[level()])) if phase() == "on" else ""]

## Can this system's station hold one?
func fits(si: int) -> bool:
	if si < 0 or si >= g.db.systems.size():
		return false
	var wi: int = g.universe.station_planet(si)
	if wi < 0 or wi >= g.S.worlds.size() or g.exchange.spots(wi).is_empty() or not TubePlans.PLANS.get(str(g.db.systems[si].key), {"squares": 1}).has("squares"):
		return false
	if FStyle.station_key(g, si) in ["swarm", "syndicate"] or g.exchange.den_port(wi).size() > 0:
		return false
	return g.orgs.dock_refusal(si) == ""

func reach(si: int) -> int:
	var here: int = g.db.system_of(int(g.S.current))
	if si == here:
		return 0
	if g.galaxy.jump_lock(si) != "" and not g.progress.system_open(si):
		return 99
	var r: Array = g.galaxy.route(here, si, false)
	return r.size() - 1 if r.size() > 1 else 99

## Whose turn it is: the first Song Night at Crossroads, where they live, when
## you can get there; then the nearest that has waited longest.
func place() -> int:
	var home: int = g.db.system_by_key("crossroads")
	var past: Array = st().past
	if past.is_empty() and fits(home) and reach(home) <= FAR:
		return home
	var best := -1
	var cost := INF
	for si in range(g.db.systems.size()):
		if g.intel.level(si) < 1 or not fits(si) or g.broadside.cup.text(si) != "":      # a cup has the deck
			continue
		var d := reach(si)
		if d > FAR:
			continue
		var i := past.rfind(si)
		var c := d + (0.0 if i < 0 else 20.0 * maxf(0.0, TURNS - (past.size() - 1 - i))) + float(posmod(hash([si, int(st().n)]), 100)) / 60.0
		if c < cost:
			cost = c
			best = si
	return best

func plan(kind := "", si := -1, wait := NOTICE) -> bool:
	if si < 0:
		si = place()
	if si < 0:
		return false
	var s := st()
	if kind == "":
		kind = "song" if int(s.n) % 2 == 0 else "bloom"
	s.n = int(s.n) + 1
	s.cur = {"n": int(s.n), "kind": kind, "si": si, "t0": now() + wait, "t1": now() + wait + LAST, "told": 0, "help": 0, "did": {}, "level": 0, "got": false, "bits": []}
	s.past.append(si)
	s.past = s.past.slice(maxi(0, s.past.size() - TURNS * 2))
	return true

func step(dt: float):
	tick -= dt
	if tick > 0.0:
		return
	tick = 1.0
	var s := st()
	if s.cur.is_empty():
		if float(s.next) < 0.0:
			s.next = maxf(FIRST, now() + SOON)
		if now() >= float(s.next) and not plan():
			s.next = now() + 120.0
		return
	var c := cur()
	if int(c.told) == 0:
		c.told = 1
		_news("%s comes to %s. The %s have asked everybody. It lasts two days." % [NAMES[c.kind], where(), people()])
		_call("soon")
	elif int(c.told) == 1 and now() >= float(c.t0):
		c.told = 2
		_news("%s has begun at %s." % [NAMES[c.kind], where()])
		_call("open")
	elif now() >= float(c.t1):
		_over()

func _over():
	var s := st()
	var c := cur()
	s.best[c.kind] = maxi(int(s.best.get(c.kind, 0)), int(c.level))
	_news({0: "%s is over at %s. A small one this year, they say, but the food was good.", 1: "%s is over at %s. People stayed longer than they meant to.",
		2: "%s is over at %s, and the whole station sang the last hour of it." if str(c.kind) == "song" else "%s is over at %s. The flower was open before the last evening.",
		3: "%s is over at %s. Nobody there remembers a bigger one, and they all say the same pilot kept turning up."}[int(c.level)] % [NAMES[c.kind], where()])
	if int(c.help) > 0:
		_call("end")
	if int(c.level) >= 3 and not bool(c.got):
		_prize()                      # not left behind on the last evening
	s.cur = {}
	s.next = now() + GAP

func where() -> String:
	return g.universe.station_name(int(cur().si))

func people() -> String:
	return str(g.kith.RACES[RACE[cur().kind]].short)

func _news(text_: String):
	g.news.report("festival", text_, [int(cur().si)], {"hist": int(cur().told) == 2 and now() >= float(cur().t1)})

func _call(what: String):
	_line(str(SAY[cur().kind][what]))

func _line(text_: String):
	g.comms.say(str(HOST[cur().kind]), "%s, %s" % [str(NAMES[cur().kind]).to_upper(), where().to_upper()], text_.replace("{place}", where()), COL[cur().kind])

# ------------------------------------------------------------ what you do there

func times(what: String) -> int:
	return int(cur().get("did", {}).get(what, 0))

## You did something for it. n: which festival it was for (a job may outlast
## its own). Returns the help it gave.
func did(what: String, n := -1) -> int:
	var c := cur()
	if phase() == "" or (n >= 0 and n != int(c.n)) or times(what) >= int(MOST[what]):
		return 0
	c.did[what] = times(what) + 1
	c.help = int(c.help) + int(HELP[what])
	if TRUST.has(what):
		g.orgs.change(str(RACE[c.kind]), float(TRUST[what]), NAMES[c.kind])
	var l := level_of(int(c.help))
	if l > int(c.level):
		c.level = l
		g.notify("%s: %s. %s" % [NAMES[c.kind], str(LEVEL_NAMES[l]).to_lower(), ["", "Dishes are on the house now", "The stalls sell to you at half price", "Something is waiting for you with %s" % HOST[c.kind]][l]], COL[c.kind])
		_line(str(SAY[c.kind].grow[l]))
	return int(HELP[what])

## The piece they give when it is as big as it gets.
func prize_waits() -> bool:
	return phase() == "on" and level() >= 3 and not bool(cur().got)

func take_prize() -> bool:
	if not prize_waits():
		return false
	_prize()
	return true

func _prize():
	cur().got = true
	var k := str(PRIZE[cur().kind])
	g.decor.grant(k)
	g.notify("%s is yours. Place it in your ship or your base" % str(DECOR[k].name), COL[cur().kind])

# ------------------------------------------------------------------ the stalls

## "" when its stall is open to you here.
func stall_lock(kind: String) -> String:
	return "" if at_world(int(g.S.current)) == kind else "Only sold at %s" % NAMES[kind]

func dish_price(k: String) -> float:
	return 0.0 if level() >= 1 else float(g.personal.FOODS[k].price)

func piece_price(k: String) -> float:
	return float(DECOR[k].price) * (HALF if level() >= 2 and at_world(int(g.S.current)) == str(DECOR[k].fest) else 1.0)

func eat(k: String) -> bool:
	var p := dish_price(k)
	if phase() != "on" or stall_lock(str(cur().kind)) != "" or not DISHES[cur().kind].has(k) or float(g.S.credits) < p:
		return false
	g.S.credits = float(g.S.credits) - p
	g.personal.apply_food(k)
	return true

# ------------------------------------------------------- what your story changed

## The line you wrote for the Fermata, or the colour her garden came up in: what
## the host makes of it, "" before you have finished their story.
const STORY := {
	"song": {"song_welcome": "We end every Song Night with your line now, you know. \"Welcome. Come in.\" People who have never been anywhere near the Fermata sing it. I look at the door when they do.",
		"song_remember": "The last song tonight is yours. \"We remember you.\" Nobody claps after it. That is how you know that it is good.",
		"song_joke": "I must warn you. When we reach the kitchen door, the whole hall shouts it. I have conducted for thirty years and I have never once had them on the beat."},
	"bloom": {"bloom_gold": "Look at her. Gold, right to the heart. That's your shoot in her, the one that you carried home. We crossed them. I hope you don't mind.",
		"bloom_pink": "She's pink, like the ones on the Fermata. Every child here knows why. There's a green shoot on Maw, and one day we'll take her there to meet it."}}

func story_line(kind: String) -> String:
	for f in STORY[kind]:
		if g.story.flag(f):
			return str(STORY[kind][f])
	var ch := str(g.kith.RACES[RACE[kind]].chain)
	if g.story.is_open(ch):
		return {"song": "You are the one listening to the Fermata for us. No, don't tell me. I want to hear it when she is ready.",
			"bloom": "Imbry told me what you're looking for. Take your time with it. We've waited longer for less."}[kind]
	return ""

## The Great Bloom is gold once you brought the last shoot home.
func gold() -> bool:
	return g.story.flag("bloom_gold")

## What the crowd says about it (galaxy/legacy.gd gossip()).
const TALK := {
	"song": [["Is it always this loud?", "It's always this good."], ["I let a lantern go for my brother.", "Then he'll know."], ["You have to stand on the steps.", "I know. I'm nervous."],
		["The bell cakes are gone again.", "I had four. Sorry."], ["My gran heard them sing before the station had a roof.", "What did she think?"]],
	"bloom": [["It's looking at me.", "It's a flower.", ], ["There are petals in my soup.", "That's how you know it's fresh."], ["They walked it all the way from the dock by hand.", "Nobody dropped it?"],
		["My boots will be pink for a month.", "It suits you."], ["I came for the noodles.", "Everyone says that."]]}
const TALK_YOU := {"song": [["That's the pilot who sang with the choir.", "Were they any good?"], ["That one brought the singers in.", "Through pirates, I heard."]],
	"bloom": [["That's who was running about with the pollen.", "And look at it now."], ["That one brought the guests in.", "Through pirates, I heard."]]}

func gossip(si: int) -> Array:
	var k := at(si)
	if k == "":
		return []
	var out: Array = []
	for l in TALK[k]:
		out.append({"line": l[0], "back": l[1], "tone": "any", "k": "festival", "v": 2.0})
	if times("song") + times("bloom") > 0:
		out.append({"line": TALK_YOU[k][0][0], "back": TALK_YOU[k][0][1], "tone": "pro", "k": "festival", "v": 4.0})
	if times("job") > 0:
		out.append({"line": TALK_YOU[k][1][0], "back": TALK_YOU[k][1][1], "tone": "pro", "k": "festival", "v": 4.0})
	return out
