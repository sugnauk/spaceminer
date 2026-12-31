extends RefCounted
## The game opens a step at a time. A new pilot starts with Contracts, the map
## and a ship that only flies; every other page of the Wristlink opens when
## there is a use for it (GATES), and the things you do on foot are each
## explained once, the first time they matter (LESSONS).
##
## Nothing here ever takes a control away: rolling, healing and eating always
## work, a lesson only says so at the right moment. Older saves and anyone who
## skips the tutorial have all of it open (`all`).
##
## State: S.opening (store). begin() is called by guided_start.gd for a new game.

const Routes := preload("res://src/ui/routes.gd")
const GLIM := Color("#ffd98a")

## In the order they open: [id, what the locked page says, what Glim says when
## it opens, the pages]. open_now() has the conditions.
const GATES := [
	["ore", "Opens with your mining laser", "New in your Wristlink: ore prices, mining jobs and blueprints to build from what you dig up.", ["market", "c_mining", "craft", "craft_bench"]],
	["fight", "Opens with your ship's guns", "New in Contracts: combat jobs. They pay well and shoot back.", ["c_combat"]],
	["ship", "Opens when your Cruiser is finished", "Everything a real ship is for is open now: ship sales, cargo, trading and jobs on foot.", ["ships", "trade", "guide", "c_cargo", "c_salvage", "c_onfoot", "insurance", "collection"]],
	["crew", "Opens after your first job on foot, or two of your own", "You could use a hand. Crew are for hire now, and your base can grow new rooms.", ["crew", "base"]],
	["world", "Opens after three jobs of your own", "People are starting to know your name. The factions, the news and a few quieter contacts are in your Wristlink.", ["factions", "law", "news", "people", "goals", "c_backroom", "c_trade"]],
	["fleet", "Opens with your second ship, or six jobs of your own", "Two ships is a fleet! Industry, stations and outposts are open to you.", ["fleet", "industry", "colonies", "outposts"]],
]
const EVERY := 1.0              # s between looks
const GAP := 14.0               # s of quiet between two things said

var g
var store_key := "opening"
var wait := 0.0
var quiet := 0.0
var gate_of := {}               # page -> row of GATES

func _init(game):
	g = game
	for i in range(GATES.size()):
		for p in GATES[i][3]:
			gate_of[p] = i

func store_default() -> Dictionary:
	return {"all": true, "told": [], "taught": [], "from": 0, "other": 0, "foot": 0}

func st() -> Dictionary:
	return g.stores.section(self)

func connect_bus():
	g.bus.contract.connect(func(info: Dictionary):
		if str(info.get("state", "")) == "done" and not bool(st().all):
			st().other = int(st().other) + 1
			if str(info.get("kind", "")) == "ground":
				st().foot = int(st().foot) + 1)

## A new game.
func begin():
	g.S[store_key] = store_default()
	st().all = false

## The tutorial is over: jobs count as your own from here. Skipped, all of it opens.
func tutorial_over(skipped: bool):
	st().from = int(g.S.contracts.get("done", 0))
	st().other = 0
	if skipped:
		st().all = true

## Jobs of every kind done since the tutorial.
func own_jobs() -> int:
	return 0 if g.guided.active() else int(g.S.contracts.get("done", 0)) - int(st().from) + int(st().other)

func open_now(gate: String) -> bool:
	if bool(st().all):
		return true
	var fs = g.first_ship
	match gate:
		"ore":
			return fs.complete() or fs.has("mine")
		"fight":
			return fs.complete() or fs.has("guns")
		"ship":
			return fs.complete()
		"crew":
			return fs.complete() and (int(st().foot) > 0 or own_jobs() >= 2)
		"world":
			return fs.complete() and own_jobs() >= 3
		"fleet":
			return fs.complete() and ((g.S.hull_owned as Array).size() > 1 or own_jobs() >= 6)
	return true

## Why a Wristlink page is shut ("" when it is open).
func page_lock(page: String) -> String:
	if bool(st().all) or not gate_of.has(page):
		return ""
	var gt: Array = GATES[int(gate_of[page])]
	return "" if open_now(str(gt[0])) else str(gt[1])

## Is any page of this app open?
func app_open(id: String) -> bool:
	return first_page(id) != ""

func first_page(id: String) -> String:
	var a: Array = Routes.app_def(id)
	if not a.is_empty():
		for s in a[3]:
			if page_lock(str(s[0])) == "":
				return str(s[0])
	return ""

# ------------------------------------------------------------------- lessons

## [id, what Glim says]. due() knows when each one matters.
func lesson(id: String) -> String:
	var c = g.controls
	match id:
		"tube":
			return "The trains are free. %s on the platform, pick a stop, and we're there." % c.label("interact")
		"food":
			return "Smell that? The food stalls are on this station too. The two small bars are hunger and thirst: they run down slowly, so eat and drink now and then."
		"sell":
			return "There's ore in your hold. The market here buys it: it's in your Wristlink, under Market."
		"craft":
			return "The bench in your workshop builds things out of ore and metal. Have a look when we're home."
		"ability":
			return "Use the big one! %s sets off your ship's own ability." % c.label("ability_1")
		"roll":
			return "%s slides. Right under a blow, if you time it. In a fight it costs stamina, the yellow bar. Anywhere else it's free, so go on, try it on the station floor." % c.label("roll")
		"sprint":
			return "Hold %s to run. In a fight that's stamina as well: stand still for a moment and it comes back. Anywhere else, run all you like, and slide out of it." % c.label("sprint")
		"heal":
			return "You're hurt! %s takes a health shot." % c.label("medpen")
		"stim":
			return "That's a combat stim in your belt. %s takes it: stronger or faster, for less than a minute." % c.label("stim")
		"power":
			return "Your armour has a power of its own, and it's charged. The bar over your health shows its key."
	return ""

const LESSONS := ["heal", "roll", "ability", "power", "stim", "sprint", "tube", "sell", "food", "craft"]

func taught(id: String) -> bool:
	return bool(st().all) or (st().taught as Array).has(id)

## The fight you are in on foot ({} when there is none): what the suit shows.
func foot_fight() -> Dictionary:
	var n = foot_scene()
	var h = n.get("suit") if n != null else null
	return h.combat if h != null and "combat" in h and h.combat.has("hp") else {}

func foot_scene():
	return g.scenes.mode_node if g.scenes != null and g.scenes.in_mode() else g.guided.scene()

func due(id: String) -> bool:
	var gs = g.guided
	var f := foot_fight()
	match id:
		"heal":
			return not f.is_empty() and float(f.get("hp", 1.0)) < 0.6 * float(f.get("max_hp", 1.0)) and int(g.personal.st().get("medpens", 0)) > 0
		"roll":
			return not f.is_empty() and float(f.get("stam", -1.0)) >= 0.0
		"sprint":
			return taught("roll") and not f.is_empty() and float(f.get("stam", -1.0)) >= 0.0
		"power":
			return not f.is_empty() and int(st().foot) > 0 and foot_scene().get("might") != null and foot_scene().might.kit != null
		"stim":
			return not f.is_empty() and int(st().foot) > 0 and g.boosts.ready_stim() != ""
		"ability":
			return gs.in_space() and g.first_ship.has("guns") and not g.abilities.slots().is_empty() and foe_near()
		"tube":
			return gs.on_deck() and gs.scene().has_method("ride_tube") and not gs.scene().stops.is_empty()
		"sell":
			return open_now("ore") and gs.on_deck() and gs.job().is_empty() and g.total(g.S.cargo) > 0
		"food":
			return gs.on_deck() and gs.jobs_done() >= 2
		"craft":
			return open_now("ore") and gs.in_base() and gs.job().is_empty()
	return false

func foe_near() -> bool:
	for x in g.S.worlds[int(g.S.current)].get("warships", []):
		if g.combat.foe_of_player(x) and (x.p as Vector2).distance_to(g.S.player) < g.combat.GUN_REACH:
			return true
	return false

func step(dt: float):
	quiet = maxf(0.0, quiet - dt)
	wait -= dt
	if wait > 0.0 or bool(st().all) or not g.base.chosen():
		return
	wait = EVERY
	look()

## One look: a gate that opened is announced, else a lesson that is due.
func look():
	if quiet > 0.0 or g.ui.modal.visible or g.guided.fitted != null:
		return
	for id in LESSONS:
		if not taught(id) and due(id):
			(st().taught as Array).append(id)
			speak(lesson(id))
			return
	if not foot_fight().is_empty():
		return
	var shut := 0
	for gt in GATES:
		if not open_now(str(gt[0])):
			shut += 1
		elif not (st().told as Array).has(str(gt[0])):
			(st().told as Array).append(str(gt[0]))
			speak(str(gt[2]))
			g.notify("Now open: " + ", ".join((gt[3] as Array).map(func(p): return Routes.page_label(p))), Color("#7fe6ff"))
			return
	if shut == 0 and taught("roll") and taught("heal"):
		st().all = true         # nothing left to open

func speak(line: String):
	quiet = GAP
	g.comms.say("Glim", "YOUR GUIDE", line, GLIM, false, true, g.guided.GuideBot.MODEL)
