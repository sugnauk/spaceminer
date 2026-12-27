extends RefCounted
## Who can join your crew: the generator, and the few made by hand.
##
## A person is plain data, so it saves as it is:
##   {id, name, kind ("human", "oruun", "thessil", "robot"), job, rank (0 Common to
##    3 Relic, rarity.gd), skill (1..3), traits [..], cloth, seed,
##    folk: their clothes (folk.gd make()),
##    lk: a face and hair put together (personal.gd HEADS fields), else the
##        head they have in folk,
##    set: {helmet, torso, legs}: the armour they put on when it matters,
##    bot: a robot's model, line: who they are, in a sentence}
## crew_look.gd draws one. from_npc() turns somebody you met in a crowd into a
## person who looks just the same; roll() makes a new one.

const Folk := preload("res://src/onfoot/folk.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Wardrobe := preload("res://src/art/wardrobe.gd")

## What they do aboard. does: said on cards with their skill's numbers filled
## in by crew.gd; spot: where they work (ship_layout.gd spots()).
const JOBS := {
	"pilot": {"name": "Co-pilot", "spot": "helm", "out": ["pilot", "bomber", "racer"]},
	"gunner": {"name": "Gunner", "spot": "gun", "out": ["bomber", "jacket", "dockhand"]},
	"engineer": {"name": "Engineer", "spot": "engine", "out": ["engineer", "overalls", "engineer"]},
	"medic": {"name": "Medic", "spot": "med", "out": ["medic", "medic", "coat"]},
	"cook": {"name": "Cook", "spot": "brew", "out": ["chef", "flannel", "barkeep"]},
	"navigator": {"name": "Navigator", "spot": "helm", "out": ["pilot", "coat", "hoodie"]},
	"trader": {"name": "Quartermaster", "spot": "hold", "out": ["vendor", "blazer", "clerk", "poncho"]},
}
const JOB_ORDER := ["pilot", "gunner", "engineer", "medic", "cook", "navigator", "trader"]
## The job somebody in work clothes brings with them.
const TRADE := {"pilot": "pilot", "officer": "gunner", "engineer": "engineer", "medic": "medic", "chef": "cook", "barkeep": "cook", "vendor": "trader", "clerk": "trader",
	"armourer": "gunner", "dockhand": "engineer"}

## ask: what it does to their price. lines: things they say about it.
const TRAITS := {
	"greedy": {"name": "Greedy", "text": "asks more than they are worth", "ask": 0.25, "lines": ["I counted the takings. Twice. We should do that job again."]},
	"easy": {"name": "Easy-going", "text": "asks less than they could", "ask": -0.18, "lines": ["No rush. The stars aren't going anywhere.", "I like it here. Nobody shouts."]},
	"tough": {"name": "Tough", "text": "gets well twice as fast", "ask": 0.08, "lines": ["I've had worse than anything out there. Pass the sugar."]},
	"quick": {"name": "Quick learner", "text": "gets better at the job faster", "ask": 0.1, "lines": ["I read the whole manual last night. Want to hear about valves?"]},
	"lucky": {"name": "Lucky", "text": "never dies, whatever happens", "ask": 0.3, "lines": ["Three wrecks I've walked out of. Four, if you count the bus."]},
	"tea": {"name": "Tea drinker", "text": "always has a cup on the go", "lines": ["Proper tea. Not that powder.", "There's a fresh pot on, if you want one."]},
	"owl": {"name": "Night owl", "text": "up when everyone sleeps", "lines": ["It's quiet at three in the morning. You can hear the hull tick."]},
	"snorer": {"name": "Snorer", "text": "you can hear it from the bridge", "lines": ["I do not snore. Ask anyone. Actually, don't."]},
	"cards": {"name": "Card sharp", "text": "never seems to lose", "lines": ["Fancy a hand? Small stakes.", "They owe me four weeks of washing up now.", "If we pass the Perihelion, I'm going ashore. Just for an hour.", "I had a system for Orbit. Had."]},
	"stories": {"name": "Storyteller", "text": "has been everywhere, twice", "lines": ["Did I tell you about the moon with the singing sand? I did? I'll tell you again."]},
	"neat": {"name": "Tidy", "text": "everything has a place", "lines": ["Whoever left boots in the galley will find them outside."]},
	"grump": {"name": "Grumpy", "text": "means well, mostly", "lines": ["What. Oh. It's you. Sit down, then.", "Coffee's cold. Everything is always cold."]},
	"books": {"name": "Bookworm", "text": "reads at every meal", "lines": ["Two chapters left. If we get boarded, tell them to wait."]},
	"plants": {"name": "Green fingers", "text": "talks to the plants", "lines": ["The fern likes it when the engines hum. Look at her."]},
	"singer": {"name": "Hums", "text": "always the same tune", "lines": ["Was I humming again? Sorry. It gets in your head."]},
	"brave": {"name": "Brave", "text": "first to their station", "lines": ["When the alarm goes I'd rather run than wait."]},
}

const RANK_ODDS := [0.0, 0.42, 0.82, 0.96]      # someone looking for work: at least this rank past each roll
const KIND_ODDS := {"human": 0.62, "oruun": 0.12, "thessil": 0.1, "robot": 0.16}

const FIRST := ["Ada", "Ansel", "Arlo", "Asha", "Basil", "Bea", "Bram", "Cass", "Ciro", "Cleo", "Dara", "Dov", "Edda", "Eli", "Esme", "Fenn", "Finn", "Gita", "Greer", "Hale", "Hana", "Idris", "Ines", "Iver",
	"Jem", "Jonah", "Juno", "Kaya", "Kit", "Lark", "Leif", "Lio", "Lux", "Mabel", "Maro", "Mika", "Milo", "Nadia", "Nell", "Niko", "Odd", "Olu", "Oona", "Otis", "Pax", "Pearl", "Petra", "Quinn", "Rafe", "Remy",
	"Rhea", "Roz", "Rue", "Sabine", "Sefa", "Silas", "Sol", "Suri", "Tam", "Tess", "Theo", "Tova", "Uma", "Vera", "Viggo", "Wren", "Yara", "Yusuf", "Zadie", "Zeke"]
const LAST := ["Abara", "Alder", "Amsel", "Ashby", "Bask", "Birch", "Brandt", "Calder", "Castellan", "Cobb", "Corrigan", "Dace", "Darrow", "Dunn", "Eldridge", "Farrow", "Fisk", "Galt", "Greaves", "Haddock", "Harker",
	"Ito", "Jansen", "Karsh", "Kestner", "Lindqvist", "Lovell", "Marsh", "Mbeki", "Merrow", "Moss", "Novak", "Oduya", "Okafor", "Oster", "Pike", "Pryce", "Quill", "Rask", "Reyes", "Rook", "Sable", "Saar",
	"Sorrel", "Strand", "Tallow", "Thorne", "Tully", "Umber", "Vance", "Varga", "Voss", "Wick", "Yarrow", "Zeller"]
const ORUUN_A := ["Au", "Be", "Ea", "Ilu", "Io", "Ka", "Le", "Ma", "Na", "Oa", "Re", "Sha", "Su", "Te", "Ula", "Ve"]
const ORUUN_B := ["lin", "mae", "nor", "phe", "ren", "sai", "sul", "tha", "une", "vai", "ya", "zen"]
const THESSIL_N := ["Alder", "Aspen", "Bramble", "Briar", "Burdock", "Clover", "Dill", "Hazel", "Juniper", "Laurel", "Mallow", "Myrtle", "Nettle", "Rowan", "Sedge", "Sorrel", "Tansy", "Thistle", "Willow", "Yarrow"]
const THESSIL_OF := ["Deepwood", "Fenside", "Greenhollow", "Longroot", "Mossbank", "Rainshade", "Stillwater", "Tallgrass"]
const ROBOT_A := ["Bolt", "Button", "Cog", "Copper", "Dial", "Fuse", "Gasket", "Hinge", "Latch", "Lug", "Pip", "Piston", "Ratchet", "Rivet", "Spindle", "Sprocket", "Tappet", "Toggle", "Washer", "Widget"]
## Robots: a model of their own, or a whole suit with nobody in it.
const BOTS := ["vx_bot_tink", "vx_bot_rollo", "vx_bot_glim", "vx_rb_mender"]
const SHELLS := ["static", "brace", "bulwark", "bastion", "warden", "aegis"]

## Made by hand: one of each in the whole galaxy. They turn up at a different
## station each day, looking for a ship.
const SPECIAL := {
	"marlow": {"name": "Old Marlow", "job": "cook", "rank": 2, "traits": ["stories", "tea"], "out": "flannel", "cloth": 11, "set": ["", "scrapmail", "scrapmail"],
		"lk": {"hair": "tonsure", "beard": "long", "brow": "heavy", "detail": "lines", "mouth": "smile", "skin": 6, "hair_col": 5}, "line": "Forty years in ships' galleys, and never the same stew twice."},
	"sparrow": {"name": "Sparrow", "job": "pilot", "rank": 3, "traits": ["quick", "brave"], "out": "racer", "cloth": 6, "set": ["wisp", "wisp", "wisp"],
		"lk": {"head": "slim", "hair": "pigtails", "mark": "freckles", "mouth": "grin", "extra": "", "eyes": "green", "skin": 1, "hair_col": 6}, "line": "Flew her first freighter at eleven. Nobody had asked her to."},
	"bartholomew": {"name": "Bartholomew", "kind": "robot", "job": "medic", "rank": 3, "traits": ["neat", "tough"], "bot": "vx_rb_mender", "line": "A mending machine from a bunker nobody remembers. Very gentle hands."},
	"hexley": {"name": "Doc Hexley", "job": "medic", "rank": 2, "traits": ["grump", "books"], "out": "medic", "cloth": 15, "set": ["", "courier", "courier"],
		"lk": {"hair": "slick", "beard": "goatee", "brow": "stern", "extra": "glasses", "detail": "tired", "skin": 3, "hair_col": 7}, "line": "The best surgeon in four systems, and the worst company at breakfast."},
	"ginger": {"name": "Ginger Rask", "job": "gunner", "rank": 3, "traits": ["tough", "cards"], "out": "bomber", "cloth": 0, "set": ["breacher", "bastion", "marine"],
		"lk": {"head": "broad", "hair": "viking", "beard": "forked", "brow": "heavy", "mark": "scar", "mouth": "goldtooth", "skin": 0, "hair_col": 6}, "line": "Once held a dock alone for an hour, for a bet."},
	"solenne": {"name": "Solenne", "kind": "oruun", "job": "navigator", "rank": 3, "traits": ["owl", "singer"], "out": "coat", "cloth": 8, "head": "pale", "line": "Finds the way by listening. It works, which bothers people."},
	"fennel": {"name": "Fennel", "kind": "thessil", "job": "medic", "rank": 3, "traits": ["plants", "easy"], "out": "medic", "cloth": 4, "head": "medic", "line": "Grows the medicine in pots along the window. Never in a hurry."},
	"tock": {"name": "Tock", "kind": "robot", "job": "engineer", "rank": 2, "traits": ["singer", "quick"], "bot": "vx_bot_tink", "line": "Has taken apart every clock aboard, and put most of them back."},
	"velvet": {"name": "Velvet Pryce", "job": "trader", "rank": 3, "traits": ["greedy", "cards"], "out": "blazer", "cloth": 16, "set": ["", "vesper", "vesper"],
		"lk": {"head": "slim", "lid": "lashes", "hair": "hime", "paint": "redlip", "jewel": "hoops", "mouth": "smirk", "eyes": "violet", "skin": 5, "hair_col": 0}, "line": "Sold the same moon three times. Everyone was happy with the price."},
	"gus": {"name": "Gus and Fern", "job": "engineer", "rank": 2, "traits": ["plants", "easy"], "out": "overalls", "cloth": 4, "set": ["", "scav", "scav"],
		"lk": {"head": "broad", "hair": "curls", "beard": "full", "brow": "heavy", "mouth": "smile", "skin": 8, "hair_col": 0}, "line": "Gus is the engineer. Fern is a fern."},
	"nightshift": {"name": "Nightshift", "job": "gunner", "rank": 2, "traits": ["owl", "neat"], "out": "hoodie", "cloth": 14, "set": ["blackout", "blackout", "blackout"],
		"lk": {"head": "slim", "hair": "undercut", "brow": "stern", "extra": "patch", "mark": "circuit", "skin": 9, "hair_col": 8}, "line": "Won't say who they used to work for. Sleeps with one eye open."},
}

static func rng_of(key: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(key)
	return r

static func pick(l: Array, r: RandomNumberGenerator):
	return l[r.randi() % l.size()]

static func name_for(kind: String, r: RandomNumberGenerator) -> String:
	match kind:
		"oruun":
			return str(pick(ORUUN_A, r)) + str(pick(ORUUN_B, r))
		"thessil":
			return "%s %s" % [pick(THESSIL_N, r), pick(THESSIL_OF, r)]
		"robot":
			return str(pick(ROBOT_A, r)) + (" %d" % (2 + r.randi() % 97) if r.randf() < 0.45 else "")
	return "%s %s" % [pick(FIRST, r), pick(LAST, r)]

static func rank_roll(r: RandomNumberGenerator, bonus := 0.0) -> int:
	var x := r.randf() + bonus
	var out := 0
	for i in range(RANK_ODDS.size()):
		if x >= float(RANK_ODDS[i]):
			out = i
	return out

static func traits_for(r: RandomNumberGenerator, n: int) -> Array:
	var ks: Array = TRAITS.keys()
	var out: Array = []
	while out.size() < n:
		var k: String = pick(ks, r)
		if not out.has(k) and not (k in ["greedy", "easy"] and (out.has("greedy") or out.has("easy"))):
			out.append(k)
	return out

## Armour somebody of this rank would own: what bosses and giants give is never
## among it. Common and Rare people wear odd pieces out of one family of looks,
## the better ones a whole set.
static func armour(rank: int, r: RandomNumberGenerator) -> Dictionary:
	var pool: Array = Suits.SET_ORDER.filter(func(k): return not Bosses.earned(k) and absi(int(Suits.SETS[k].tier) - 1 - mini(rank, 2)) <= (0 if rank != 1 else 1))
	var a: String = pick(pool, r)
	var out := {"helmet": a, "torso": a, "legs": a}
	if rank < 2:
		var kin: Array = pool.filter(func(k): return Suits.SETS[k].cat == Suits.SETS[a].cat)
		out.legs = pick(kin, r)
		out.helmet = pick(kin, r)
	return out

## A face and hair: one of the ready-made heads (they were drawn to go
## together), with other hair, colours and marks.
static func face(r: RandomNumberGenerator) -> Dictionary:
	var h: Dictionary = (Personal.HEADS[pick(Personal.HEADS.keys(), r)] as Dictionary).duplicate()
	h.erase("name")
	if r.randf() < 0.55:
		h.hair = pick(Personal.HAIR.keys(), r)
	h.skin = r.randi() % Wardrobe.SKIN.size()
	h.hair_col = r.randi() % (Wardrobe.HAIR_NATURAL if r.randf() < 0.82 else Wardrobe.HAIR.size())
	h.eyes = pick(["brown", "dark", "hazel", "honey", "green", "moss", "teal", "blue", "ice", "grey"], r)
	if r.randf() < 0.3:
		h.mark = pick(["", "scar", "freckles", "stripes", "tattoo", "star", "circuit", "plate"], r)
	if r.randf() < 0.3:
		h.extra = pick(["", "glasses", "shades", "patch", "goggles", "headset", "scarf"], r)
	return h

## Someone new, the same every time for the same key. kinds: only these.
static func roll(key: String, rank := -1, kinds: Array = []) -> Dictionary:
	var r := rng_of("crew:" + key)
	if rank < 0:
		rank = rank_roll(r)
	var kind := "human"
	var x := r.randf()
	for k in KIND_ODDS:
		x -= float(KIND_ODDS[k])
		if x <= 0.0:
			kind = k
			break
	if not kinds.is_empty() and not kinds.has(kind):
		kind = str(kinds[0])
	var job: String = pick(JOB_ORDER, r)
	var c := base(name_for(kind, r), kind, job, rank, traits_for(r, 1 if rank == 0 else 2), r)
	match kind:
		"robot":
			if r.randf() < 0.45 and rank > 0:
				c.set = armour(rank, r)
				var s: String = pick(SHELLS, r)
				c.set = {"helmet": s, "torso": s, "legs": s}
			else:
				c.bot = pick(BOTS, r)
		"oruun":
			c.folk = oruun_folk(str(pick(JOBS[job].out, r)), str(pick(Oruun.FACES, r)), int(c.cloth), int(c.seed))
		"thessil":
			c.folk = thessil_folk(str(pick(JOBS[job].out, r)), str(pick(Thessil.FACES, r)), int(c.cloth), int(c.seed))
		_:
			c.lk = face(r)
			c.set = armour(rank, r)
			c.folk = Folk.make(str(pick(JOBS[job].out, r)) if r.randf() < 0.6 else str(pick(Folk.TOWN, r)), int(c.seed), int(c.cloth))
	return c

static func base(name: String, kind: String, job: String, rank: int, traits: Array, r: RandomNumberGenerator) -> Dictionary:
	return {"id": 0, "name": name, "kind": kind, "job": job, "rank": rank, "skill": clampi(rank + (1 if r.randf() < 0.35 else 0), 1, 3), "traits": traits,
		"cloth": r.randi() % 18, "seed": 1 + r.randi() % 99990, "folk": {}, "lk": {}, "set": {}, "bot": "", "line": ""}

static func oruun_folk(out: String, head: String, cloth: int, seed_: int) -> Dictionary:
	var f: Dictionary = (Oruun.dressed(out if out in Oruun.TORSOS else "coat", head, 0, 0, "", seed_).folk as Dictionary).duplicate()
	f.cloth = cloth
	return f

static func thessil_folk(out: String, head: String, cloth: int, seed_: int) -> Dictionary:
	if not out in Thessil.TORSOS and not Thessil.JOBS.values().any(func(j): return j.torso == out):
		out = Thessil.TORSOS[seed_ % Thessil.TORSOS.size()]
	var f: Dictionary = (Thessil.dressed(out, head, 0, 0, "", seed_).folk as Dictionary).duplicate()
	f.cloth = cloth
	return f

static func special(key: String) -> Dictionary:
	var d: Dictionary = SPECIAL[key]
	var c := base(str(d.name), str(d.get("kind", "human")), str(d.job), int(d.rank), (d.traits as Array).duplicate(), rng_of("special:" + key))
	c.special = key
	c.skill = 3 if int(d.rank) == 3 else 2
	c.cloth = int(d.get("cloth", c.cloth))
	c.line = str(d.line)
	c.bot = str(d.get("bot", ""))
	if c.kind == "oruun":
		c.folk = oruun_folk(str(d.out), str(d.head), c.cloth, c.seed)
	elif c.kind == "thessil":
		c.folk = thessil_folk(str(d.out), str(d.head), c.cloth, c.seed)
	elif d.has("out"):
		c.folk = Folk.make(str(d.out), c.seed, c.cloth)
		c.lk = (d.lk as Dictionary).duplicate()
	if d.has("set"):
		c.set = {"helmet": d.set[0], "torso": d.set[1], "legs": d.set[2]}
	return c

## Somebody out of a crowd (station_crowd.gd, surface.gd): the same clothes and
## face you met them with. key says who they are, every time you come back.
static func from_npc(n: Dictionary, key: String) -> Dictionary:
	var r := rng_of("met:" + key)
	var style := str(n.get("style", ""))
	var look: Dictionary = n.get("look", {}) if n.get("look") is Dictionary else {}
	var kind := str(look.get("race", "oruun")) if style == "oruun" else str(n.get("folk", {}).get("race", "human"))      # as station_crowd.gd people()
	var plate: Dictionary = n.get("plate", {}) if n.get("plate") is Dictionary else {}
	var folk: Dictionary = look.get("folk", n.get("folk", {})) if kind != "human" else n.get("folk", {})
	var wears := str(folk.get("job", "town"))
	var job: String = TRADE.get(wears, pick(JOB_ORDER, r)) if kind == "human" else pick(JOB_ORDER, r)
	var rank := 1 if r.randf() < (0.35 if style in ["guard", "crew"] else 0.12) else 0
	var c := base(name_for(kind, r), kind, job, rank, traits_for(r, 1), r)
	if kind == "oruun" and not folk.has("face"):
		folk = oruun_folk(pick(Oruun.TORSOS, r), str(look.get("head", "dusk")), int(c.cloth), int(c.seed))
	elif kind == "thessil" and not folk.has("face"):
		folk = thessil_folk(pick(Thessil.TORSOS, r), str(look.get("head", "fern")), int(c.cloth), int(c.seed))
	c.folk = plain(folk)
	c.cloth = int(folk.get("cloth", c.cloth))
	if kind == "human":
		c.set = armour(rank, r)
		if not plate.is_empty():
			c.set = {"helmet": plate.set, "torso": plate.set, "legs": plate.set}
	return c

## A copy with whole numbers whole (a save turns them into floats) and nothing
## a scene keeps on people (swinging coats).
static func plain(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var x = d[k]
		if str(k).begins_with("_") or x is Callable or x is Object:
			continue
		if x is Dictionary:
			x = plain(x)
		elif x is float and x == floorf(x):
			x = int(x)
		out[k] = x
	return out
