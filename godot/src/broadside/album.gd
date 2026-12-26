extends RefCounted
## The Broadside cards you own (`g.broadside.album`): one for every ship, each in
## up to ten editions. They change how your ships look on the table and nothing
## else: every deck can be played without owning a card.
##
## Where cards come from (FROM): a match you win, packs bought at a table for
## game money, pirates and warships you destroy, wrecks you strip bare,
## contracts, landmarks and criminal bases you find. Which card it is comes from
## a number kept in the save, so loading again doesn't change it.
##
## State, in S.broadside (table.gd): cards {ship id: [editions]}, look {ship id:
## the edition you play with}, fresh [ship ids not looked at yet], luck (the
## number), packs (bought), beaten [who gave you their signed card], next (play
## time before which space holds no more cards), back, felt (BACKS, FELTS).

const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")
const AI := preload("res://src/broadside/ai.gd")

## key: [name, what it looks like, how it is found]
const EDITIONS := {
	"standard": ["Standard", "The card as it is dealt.", "Anywhere"],
	"foil": ["Foil", "Silver foil that catches the light.", "Matches and packs, now and then"],
	"holo": ["Holographic", "All the colours at once.", "Matches against strong players, and packs"],
	"blueprint": ["Blueprint", "The yard's own drawing of the ship.", "Contracts you finish"],
	"full": ["Full Art", "The ship large, out among the stars.", "Landmarks you find, matches"],
	"maker": ["Manufacturer", "In the colours of the yard that built it.", "Contracts and packs"],
	"scarred": ["Battle-scarred", "It was in the wreck. It shows.", "Ships you destroy, wrecks you strip"],
	"signed": ["Captain's Signature", "Signed by somebody who lost it to you.", "The first win against each opponent"],
	"first": ["First Edition", "From the first print run, with its stamp.", "Rare, mostly from masters"],
	"cup": ["Champion", "Blue enamel and gold orbits, made for whoever wins a cup.", "Winning a cup"],
	"legendary": ["Legendary", "Gold, all the way round.", "The rarest of all"],
}

const RARITY := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const WEIGHT := [50.0, 28.0, 15.0, 5.5, 1.5]     # how often a card of each turns up

## What a collection opens up: [name, how many ships it takes]; -1 is all of
## them. Card backs (tools/broadside_cards.py draws them in this order), and
## tables: [name, ships, the bed, its line, the lamp].
const BACKS := [["House back", 0], ["Prospector", 10], ["Raider", 25], ["Admiral", 50], ["Brood", 80], ["Nebula", 120], ["Gold", -1]]
const FELTS := [["Blue felt", 0, "#1c4253", "#c89a54", "#ffc27a"], ["Green felt", 15, "#1a5038", "#c8a050", "#ffd890"], ["Walnut", 35, "#5a331d", "#c08a48", "#ffb060"],
	["Velvet", 65, "#6a1a2c", "#d0a050", "#ffa070"], ["Star chart", 100, "#15306c", "#6fa8e8", "#7fb0ff"], ["White marble", 150, "#8a909a", "#e6c878", "#fff0d0"]]

## Editions in a hundred cards, by where they come from; the rest are Standard.
## A win's are multiplied by LUCK.
const FROM := {
	"win": {"foil": 8.0, "holo": 3.0, "full": 3.0, "maker": 4.0, "first": 0.6, "legendary": 0.4},
	"pack": {"foil": 12.0, "holo": 5.0, "full": 3.0, "maker": 6.0, "blueprint": 3.0, "first": 0.5, "legendary": 0.5},
	"cup": {"foil": 14.0, "holo": 6.0, "full": 5.0, "maker": 6.0, "first": 1.2, "legendary": 0.8},
	"job": {"blueprint": 14.0, "maker": 8.0, "foil": 5.0},
	"kill": {"scarred": 35.0, "foil": 3.0},
	"wreck": {"scarred": 60.0, "blueprint": 5.0, "foil": 3.0},
	"place": {"full": 30.0, "holo": 8.0, "first": 1.0},
}
const LUCK := {"casual": 1.0, "regular": 1.6, "veteran": 2.4, "master": 3.6}
const PACK := 400                # credits, for three cards
const PACK_N := 3
const SPARE := 40                # what one you already have is worth
const KILL := 0.05               # chance of a card, from
const JOB := 0.25
const WRECK := 0.2
const REST := 240.0              # seconds of play between two cards found in space
const SIGNED := {"pip": "packhorse", "oda": "dragline", "sable": "ghostrunner", "tamsin": "monarch", "halloran": "concord.dreadnought", "scan": "seeker", "mother": "fermata"}
const GOLD := Color("#f6d27a")

var g
var table                        # table.gd

func _init(game, t):
	g = game
	table = t

## Hear about finds in space (table.gd, once the bus is there).
func listen():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.contract.connect(func(i): if str(i.get("state", "")) == "done": _maybe(JOB, "job", []))
	g.bus.landmark_seen.connect(func(_i): _maybe(0.5, "place", Ships.deck("explorer")))
	g.bus.den_found.connect(func(_i): _maybe(0.5, "place", Ships.deck("outlaw")))
	g.bus.mothership_lost.connect(func(i):
		if bool(i.get("you", false)) and Ships.has("mother." + str(i.get("fac", ""))):
			_tell(give("mother." + str(i.fac), "scarred")))

func st() -> Dictionary:
	return table.st()

# ------------------------------------------------------------ what you have

## The editions you have of a ship, in the order of EDITIONS.
func owned(id: String) -> Array:
	var l: Array = st().get("cards", {}).get(id, [])
	return EDITIONS.keys().filter(func(e): return l.has(e))

func has(id: String, ed := "") -> bool:
	var l: Array = st().get("cards", {}).get(id, [])
	return not l.is_empty() if ed == "" else l.has(ed)

## How a ship of yours looks on the table.
func look(id: String) -> String:
	var e := str(st().get("look", {}).get(id, ""))
	return e if e != "" and has(id, e) else "standard"

func set_look(id: String, ed: String):
	if has(id, ed):
		st().look[id] = ed

## Ships you have a card of, out of these.
func count(ids: Array) -> int:
	return ids.filter(func(id): return has(id)).size()

static func rarity(d: Dictionary) -> int:
	var id := str(d.id)
	if id.begins_with("titan.") or id.begins_with("mother.") or id in ["fermata", "sixth"]:
		return 4
	var known: bool = Ships.deck("legends").has(id)
	if d.cls in ["XL", "X"]:
		return 3 if known else 2
	return 2 if known else (1 if d.cls == "L" else 0)

## Is a back or a table yours to use? `l` is BACKS or FELTS.
func open(l: Array, i: int) -> bool:
	return count(Ships.ids()) >= needs(l, i)

static func needs(l: Array, i: int) -> int:
	return int(l[i][1]) if int(l[i][1]) >= 0 else Ships.ids().size()

## Which back ("back") or table ("felt") you play with.
func chosen(what: String) -> int:
	var l: Array = BACKS if what == "back" else FELTS
	var i := clampi(int(st().get(what, 0)), 0, l.size() - 1)
	return i if open(l, i) else 0

func choose(what: String, i: int):
	if open(BACKS if what == "back" else FELTS, i):
		st()[what] = i

# ------------------------------------------------------------ getting them

func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	var n := int(st().get("luck", 0))
	r.seed = n if n > 0 else 1 + hash(str(g.S.get("play_time", 0.0))) % 1000003
	return r

func _keep(r: RandomNumberGenerator):
	st().luck = r.randi_range(1, 0x7ffffffe)

## A card from somewhere (FROM), one of `ids` (all when empty). Cards you lack
## come up more often. Returns what give() does.
func draw(from: String, ids: Array = [], luck := 1.0) -> Dictionary:
	var c := _roll(from, ids, luck)
	return give(c[0], c[1])

## Three different ones somebody you beat at a cup lets you choose from (cup.gd).
func spoils(who: String, luck: float) -> Array:
	var ids: Array = Ships.deck(str(People.who(who).decks[0])).duplicate()
	var l: Array = []
	for i in range(3):
		var c := _roll("cup", ids, luck)
		ids.erase(c[0])
		l.append({"id": c[0], "ed": c[1]})
	return l

func _roll(from: String, ids: Array, luck: float) -> Array:
	var r := _rng()
	var pool: Array = ids if not ids.is_empty() else Ships.ids()
	var ed := "standard"
	var x := r.randf() * 100.0
	for e in FROM[from]:
		x -= float(FROM[from][e]) * luck
		if x < 0.0:
			ed = e
			break
	var id := ""
	for tries in range(3):
		var sum := 0.0
		for q in pool:
			sum += WEIGHT[rarity(Ships.card(q))]
		var y := r.randf() * sum
		id = str(pool.back())
		for q in pool:
			y -= WEIGHT[rarity(Ships.card(q))]
			if y < 0.0:
				id = str(q)
				break
		if not has(id, ed):
			break
	_keep(r)
	return [id, ed]

## Put a card in the album: {id, ed, new: the first of that ship, spare: credits
## for one you had already}.
func give(id: String, ed: String) -> Dictionary:
	if has(id, ed):
		g.S.credits = float(g.S.credits) + SPARE
		return {"id": id, "ed": ed, "new": false, "spare": SPARE}
	var first := not has(id)
	st().cards[id] = st().cards.get(id, []) + [ed]
	if not st().fresh.has(id):
		st().fresh.append(id)
	if first or EDITIONS.keys().find(ed) > EDITIONS.keys().find(look(id)):
		st().look[id] = ed
	return {"id": id, "ed": ed, "new": first, "spare": 0}

## What a match won gives you (table.gd count(), which runs once a match).
func won(who: String, cup := false) -> Array:
	var o := People.who(who)
	var l: Array = []
	if SIGNED.has(who) and not st().beaten.has(who):
		st().beaten.append(who)
		l.append(give(SIGNED[who], "signed"))
	if not cup:                      # there you take one of theirs (spoils())
		l.append(draw("win", Ships.deck(str(st().deck)), LUCK[o.level]))
	return l

func can_buy() -> bool:
	return int(g.S.credits) >= PACK

## A pack of three for credits.
func buy() -> Array:
	if not can_buy():
		return []
	g.S.credits = float(g.S.credits) - PACK
	st().packs = int(st().packs) + 1
	return range(PACK_N).map(func(_i): return draw("pack", [], 1.5))

## Something in space may hold a card: not often, and never two in a row.
func _maybe(chance: float, from: String, ids: Array, rest := false) -> Dictionary:
	if rest and float(g.S.play_time) < float(st().next):
		return {}
	var r := _rng()
	var hit := r.randf() < chance
	_keep(r)
	if not hit:
		return {}
	if rest:
		st().next = float(g.S.play_time) + REST
	var c := draw(from, ids)
	_tell(c)
	return c

func _tell(c: Dictionary):
	var nm: String = Ships.card(c.id).name
	if c.ed != "standard":
		nm += ", " + str(EDITIONS[c.ed][0])
	g.notify("Broadside card found: %s%s" % [nm, " (you had it: +%d cr)" % c.spare if c.spare > 0 else ""], GOLD)

## The cards that fit a ship you destroyed.
static func of_ship(i: Dictionary) -> Array:
	var who := str(i.get("who", ""))
	if bool(i.get("hunter", false)) or str(i.get("crew", "")) == "hunter":
		return ["hunter.headsman"]
	if str(i.get("crew", "")) == "pirate":
		return Ships.ids().filter(func(x): return str(x).begins_with("pirate."))
	if who == "police":
		return Ships.ids().filter(func(x): return str(x).begins_with("police."))
	var id := who + "." + str(i.get("cls", ""))
	return [id] if Ships.has(id) else []

func _on_destroyed(i: Dictionary):
	if str(i.get("by", "")) != "you":
		return
	var l := of_ship(i)
	if not l.is_empty():
		_maybe(KILL, "kill", l, true)

## A derelict was stripped bare (salvage.gd).
func wreck(model: String):
	var l: Array = Ships.ids().filter(func(x): return str(Ships.card(x).model) == model)
	_maybe(WRECK, "wreck", l if not l.is_empty() else Ships.deck("industrial"))
