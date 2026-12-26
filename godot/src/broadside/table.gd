extends RefCounted
## Broadside tables (`g.broadside`): the ones you buy as decor (decor.gd PIECES),
## the one in the base's common room (home_base.gd) and the ones some ships
## carry (ABOARD). This is the save, where the tables are and what a match is
## played for. The rules are rules.gd, the screen is board.gd.
##
## There is one match, and it waits for you: get up and it is on the next table.
## What is put on it is paid when the match starts, so leaving never wins it back.
##
## State: S.broadside (store): {game: rules.gd save(), on: a match is under way,
## who: people.gd, stake, tally: {who: [won, lost, drawn]}, taught}; the cards you own are album.gd's part of it.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")
const Decor := preload("res://src/stations/decor.gd")
const Board := preload("res://src/broadside/board.gd")
const Album := preload("res://src/broadside/album.gd")
const Cup := preload("res://src/broadside/cup.gd")

const KEY := "cards"             # the kind of thing to use a table is
const PIECES := ["cards", "cards_s"]     # decor.gd: with its seats, and small
const PROMPT := "Play Broadside"
const TABLE := "vx_bh_game"      # the base's own game table
const ABOARD := {"ghostrunner": "cards", "lodestar": "game", "flint": "games"}     # ships whose deck carries one (ship_decks.gd set)
const REACH := 20.0              # from the table's edge
const STAKES := [0, 50, 100, 250, 500, 1000, 2500]

var g
var store_key := "broadside"
var album                        # album.gd: the cards you own
var cup                          # cup.gd: the tournament that goes round the stations
var prize: Array = []            # what the last match won you, for the end page

func _init(game):
	g = game
	album = Album.new(g, self)
	cup = Cup.new(g, self)
	People.find = func(id): return game.crew.by_id(id) if is_instance_valid(game) and game.get("crew") != null else {}
	if g.get("bus") != null:
		album.listen()

func store_default() -> Dictionary:
	return {"game": {}, "on": false, "who": "pip", "stake": 0, "tally": {}, "taught": false,
		"cards": {}, "look": {}, "fresh": [], "luck": 0, "packs": 0, "beaten": [], "next": 0.0, "back": 0, "felt": 0}

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.has("cards"):           # from before there was an album
		s.merge(store_default())
	if s.has("deck"):                # from when every ship of the game had a card
		s.erase("deck")
		s.fresh = s.fresh.filter(func(id): return Ships.has(id))
		var c: Dictionary = s.get("cup", {}).get("cur", {})
		if not c.is_empty():
			for q in [[c, "prize"]] + c.spoils.map(func(x): return [x, "id"]):
				if not Ships.has(str(q[0][q[1]])):
					q[0][q[1]] = Ships.ids()[hash(q[0][q[1]]) % Ships.ids().size()]
	return s

## The table you placed that you stand at, as a thing to use, or null.
func near(ui, p: Vector2):
	if ui == null or ui.active or not ui.here():
		return null
	for e in g.decor.st().placed:
		if not str(e.key) in PIECES or not ui.mine(e):
			continue
		var r := Decor.solid(e, ui.tiles_of(e))
		if r.grow(REACH).has_point(p):
			return {"kind": KEY, "p": r.get_center(), "label": PROMPT}
	return null

func tally(who: String) -> Array:
	var l: Array = st().tally.get(who, [0, 0, 0])
	return [int(l[0]), int(l[1]), int(l[2])]

## What you can put on a match against somebody.
func stakes(who: String) -> Array:
	var l: Array = STAKES.filter(func(x): return x == 0 or (x <= int(People.who(who).most) and x <= int(g.S.credits)))
	return l + g.casino.high_stakes() if People.who(who).get("house", false) else l

## A match begins: what is put on it leaves your account.
func open(who: String, stake: int, seed_: int, for_cup := 0) -> Rules:
	var m := Rules.new()
	m.start(seed_)
	if not stakes(who).has(stake):
		stake = 0
	g.S.credits = float(g.S.credits) - stake
	if stake > int(People.who(who).most):
		g.casino.played_high()
	st().merge({"on": true, "who": who, "stake": stake, "game": m.save(), "for_cup": for_cup}, true)
	return m

## The match under way, or null.
func resume() -> Rules:
	if not bool(st().on):
		return null
	var m := Rules.new()
	if m.load_(st().game) and not m.over:
		return m
	drop()
	return null

## A match that can't go on (its ships have changed in an update): money back.
func drop():
	g.S.credits = float(g.S.credits) + int(st().stake)
	st().merge({"on": false, "stake": 0, "game": {}}, true)

## Is the match under way one of the cup that is on?
func in_cup() -> bool:
	return bool(st().on) and int(st().get("for_cup", 0)) > 0 and not cup.cur().is_empty() and int(st().for_cup) == int(cup.cur().n)

## Count a finished match, once: 0 you won, 1 they did, -1 a draw. Returns what
## you are paid.
func count(winner: int) -> int:
	prize = []
	if not bool(st().on):
		return 0
	var who := str(st().who)
	var l := tally(who)
	l[[0, 1, 2][winner] if winner >= 0 else 2] += 1
	st().tally[who] = l
	var match_ := in_cup()
	var pay := int(st().stake) * (2 if winner == 0 else (1 if winner < 0 else 0))
	g.S.credits = float(g.S.credits) + pay
	if People.who(who).get("house", false):       # what the house wins is in its vault (casino.gd lost())
		var r: Array = g.casino._row("broadside")
		r[0] = float(r[0]) + int(st().stake)
		r[1] = float(r[1]) + pay
	st().merge({"on": false, "stake": 0, "game": {}}, true)
	if match_:
		pay = cup.played(winner)
	if winner == 0:
		prize = album.won(who, match_)
	return pay

## Dev: straight to a table (-- --demo --broadside [person] [seed]);
## nothing is played for.
func dev_open(args: PackedStringArray):
	var over := CanvasLayer.new()
	over.layer = 90
	g.add_child(over)
	var b := Board.new(g, null)
	over.add_child(b)
	b.closed.connect(over.queue_free)
	g.ui.touch_ctrl.set_process_input(false)      # you are in space here, and its pad would take every tap
	b.closed.connect(func(): g.ui.touch_ctrl.set_process_input(true))
	if args.size() > 0 and People.LIST.has(args[0]):
		b.deal.call_deferred(args[0], 0, int(args[1]) if args.size() > 1 else -1)
