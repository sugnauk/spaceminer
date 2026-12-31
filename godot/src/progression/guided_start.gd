extends CanvasLayer
## Guided start (v0.26, issue #99; rebuilt as a tour in v0.283): the first
## half hour of a new game. Glim, the base's lantern bot (guide_bot.gd), leads
## you round your base, you take a very easy job at the holo table
## (first_job.gd), fly it, and spend the pay at the nearest station. Four more
## jobs follow, each for one part of your first ship (first_ship.gd).
##
##   base      see where your home base is (choose_base() in win_menus.gd)
##   walk      you wake beside your ship in its bay: walk
##   tour      follow Glim round the base, a stop per room (TOUR)
##   pick      take the first job at the holo table (or from the card, in space)
##   board     walk up the ramp and take the pilot seat
##   launch    out through the roof over your bay
##   fly       thrust, turn, (with an afterburner fitted) boost, and cruise
##   job       do the job: the autopilot takes you there and hands you the
##             stick when it matters
##   station   fly to the nearest station and dock
##   fit       docked: the part the job earned goes on, with a card about it
##             (fitted_card.gd)
##   deck      off the ship and up the lift to its main deck (first visit)
##   shop      Glim shows you SHOPS; look round each and buy one thing
##   range     before the job with a fight in it: home to your firing range, where
##             Glim teaches you to shoot and move (stations/training_range.gd).
##             The card has a button to skip it
##   next      take the next job from the card; then board, launch, job,
##             station and fit again until the ship is finished
##   careers   what to do next, a button into each career's app
##   done
##
## Every step moves on when you actually do the thing (check() looks at the
## game, never at a clock; only a tour stop waits for Glim's few words).
## Launching in the middle of the tour carries on in space, but looking at the
## holo table, taking a job there or trying the pilot seat never ends the tour.
## Losing the free starter costs no wait until it is done (free_ship()).
## An objective card shows the step everywhere, with a marker and Glim's trail
## on foot and the waypoint in space, and a Skip button. Key names come from the bindings and follow a pad. Skipping leaves
## you with a base (Kepler Yard, START_BASE) and a normal game.
##
## What else opens, and when, is opening.gd.
##
## State: S.guided (store). The default is "done", so older saves never enter
## it; a new game (or Start fresh) calls start_new(). Saves that stopped in
## the older tutorial carry on at the nearest step (OLD_STEPS).

const FirstJob := preload("res://src/progression/first_job.gd")
const FittedCard := preload("res://src/progression/fitted_card.gd")
const GuideBot := preload("res://src/progression/guide_bot.gd")
const Items := preload("res://src/stations/shop_items.gd")

var g
var store_key := "guided"

const STEPS := ["base", "walk", "tour", "pick", "board", "launch", "fly", "job", "station", "fit", "deck", "shop", "range", "next", "careers"]
const OLD_STEPS := {"debrief": "careers", "lift": "board", "contract": "pick", "kill": "job", "land": "station", "ground": "station", "dock": "station"}
## The card's heading: which chapter a step belongs to.
const CHAPTERS := ["YOUR BASE", "YOUR FIRST JOB", "FLYING", "THE STATION", "SHOPPING", "YOUR SHIP"]
const CHAPTER := {"walk": 0, "tour": 0, "pick": 1, "board": 1, "launch": 1, "fly": 2, "job": 2, "station": 3, "fit": 3, "deck": 3, "shop": 4, "range": 5, "next": 5}
## The tour, in walking order: [station kind (home_base.gd), marker, what the
## card says on the way, what Glim says when you get there, the card's tip].
const TOUR := [
	["hterm", "HANGAR", "First, the hangar terminal beside your ship.", "This is your hangar. Every ship you buy gets a bay of its own, and this terminal picks which one you fly.", "Your ship stands right beside you, ramp down. Walk aboard any time you like."],
	["armoury", "ARMOURY", "Next, the armoury, in the west wing.", "Your armoury. Guns hang on the wall and suits stand in the pods. Whatever you bring home ends up here.", "%s here changes your guns and armour."],
	["bunk", "QUARTERS", "Now your own rooms, in the south wing.", "Home sweet home. Sleep in the bed to heal, and you wake up here if a trip goes badly. The kitchen is yours too.", "%s at the bed sleeps until you are healed, and saves the game."],
	["workshop", "WORKSHOP", "The ship workshop is in the east wing.", "The workshop. Fit parts and guns to your ship on the hologram, mend her, or build things at the bench.", "%s opens every part of your base from wherever you stand in it."],
]
const TOUR_R := 74.0            # this close to a stop counts as there
const TALK_T := 4.5             # s Glim talks at a stop before setting off
## The shops of the first visit: [zone id (shop_items.gd), marker, what Glim says].
const SHOPS := [
	["guns", "GUN SHOP", "Real guns on real racks. Walk up to anything and press %s to look closer. %s opens the shop's whole list."],
	["armour", "ARMOUR SHOP", "Armour keeps you alive on foot, and every set has a trick of its own. Try some on, trying is free."],
	["pharmacy", "HEALTH SHOP", "Health shots. Cheap, small and the best thing you will ever carry. Always have a couple."],
]
const GLIM := Color("#ffd98a")
const WALK_D := 60.0            # world units walked in the base
const FLY_D := 450.0            # world units flown
const TURN_A := PI              # radians turned in flight
const BOOST_T := 0.8            # seconds of afterburner
const CRUISE_T := 1.0           # seconds at cruise speed
const ENGAGE_D := {"drone": 650.0, "dock": 650.0, "mine": 170.0, "repair": 80.0, "find": 220.0, "haul": 80.0}      # the autopilot hands back the stick this close
const START_BASE := 0           # base.OPTIONS index where every new game starts
## What next, on the last card: [id, name, one line, page to open].
const CAREERS := [
	["combat", "Combat", "Hunt pirates for pay, from lone drones to warlords.", "c_combat"],
	["mining", "Mining", "Cut belt rocks with your laser, then sell the ore on a station's market.", "market"],
	["ground", "On foot", "Land on planets to clear camps and rescue people.", "c_onfoot"],
	["trade", "Trade", "Buy low, sell high. The best margins run through dangerous space.", "trade"],
	["salvage", "Salvage", "Cut up dead satellites and wrecks for metal and parts.", "c_salvage"],
	["explore", "Exploration", "Ping your scanner (%s), chart new systems, sell the data.", "system"],
]

var bot                         # Glim (guide_bot.gd)
var card: PanelContainer
var head: Label
var text: Label
var sub: Label
var act_btn: Button
var skip_btn: Button
var marker: Control
var picker = null               # the five opening jobs, while open
var fitted = null               # the card about the part just fitted, while open
var seen_inside := false        # an on-foot scene has been up since the step began
var last_p = null               # flight sampling
var last_face := 0.0
var track_t := 0.0
var talk_t := -1.0              # s left of Glim's words at a stop or shop (-1: on the way)
var at_shop := ""               # the shop Glim is talking about
var purse := -1.0               # what you had when last looked, on the station deck
var skip_arm := 0.0             # the skip button wants a second click for this long
var chooser_t := 0.0
var career_row: HBoxContainer   # the careers step's buttons

func _init(game):
	g = game
	layer = 61                  # above the hangar and base scenes (60)
	name = "GuidedStart"
	bot = GuideBot.new(g)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"step": "done", "contract": -1, "job": "", "pay": 0.0, "done0": 0, "flown": 0.0, "turned": 0.0, "boosted": 0.0, "cruised": 0.0, "skipped": false,
		"stop": 0, "shops": [], "bought": false, "career": "", "routed": false, "handed": false, "said": [], "back": "", "jobs": 0, "seen_shops": false, "ranged": false}

func store_migrate(s: Dictionary, _from_version: int):
	var sec = s.get(store_key, {})
	if sec is Dictionary:
		sec.step = str(OLD_STEPS.get(str(sec.get("step", "done")), sec.get("step", "done")))
		if sec.step == "job" and str(sec.get("job", "")) == "":
			sec.step = "pick"       # the old drone sweep: it stays on your list

func st() -> Dictionary:
	return g.stores.section(self)

func step() -> String:
	return str(st().get("step", "done"))

func active() -> bool:
	return step() != "done"

func index() -> int:
	return STEPS.find(step())

func set_step(k: String):
	var s := st()
	s.step = k
	seen_inside = scene() != null
	last_p = null
	s.routed = false
	s.handed = false
	track_t = 0.0
	talk_t = -1.0
	purse = -1.0
	match k:
		"fly":
			s.flown = 0.0
			s.turned = 0.0
			s.boosted = 0.0
			s.cruised = 0.0
			say("fly", "Stars! My favourite. Get a feel for her before we go anywhere.")
		"tour":
			say("tour", "Morning, pilot! I'm Glim, I look after the lights here. Follow me and I'll show you round your base.")
		"pick":
			say("pick", "Last stop: the holo table. That's where the work comes in. There's a short one up for you, and it earns a part for your ship.")
		"board":
			say("board", "Off we go! I'm coming along. Your ship's in the hangar, up the ramp.")
		"job":
			say("job_" + str(s.job), str({"find": "It was last seen round here, then it went quiet. Your new scanner will find it.",
				"haul": "Somebody's container, all alone out here. Pull up beside it and the winch does the rest.",
				"repair": "There's our satellite. Pull up beside it and hold still, the drone knows what to do.",
				"mine": "That rock has our ore in it. Hold the laser on it until it cracks.",
				"dock": "There's the old dock, and one lookout, all alone. Keep moving and keep shooting. Then we go in."}.get(str(s.job), "")))
		"station":
			route_station()
			if jobs_done() <= 1:
				say("station", "Paid! And there's a scanner waiting for your ship. The station's not far.")
			else:
				say("station_%d" % jobs_done(), "Done! Back to the station, there's a new part to put on.")
		"range":
			say("range", "The next job has real scavengers in it. Not without a lesson first! Home, pilot, to the firing range.")
		"shop":
			purse = float(g.S.credits)
			say("shop", "Look at it all! I'll show you three shops worth knowing. Buy something nice, you've earned it.")
	if k != "done" and not g.smoke:
		g.audio.play("tick", Vector2.ZERO)
	refresh_card()

## Glim speaks, once per line in a game (k), cutting off its last one.
func say(k: String, line: String):
	var s := st()
	if line == "" or (s.said as Array).has(k):
		return
	(s.said as Array).append(k)
	bot.cheer = 1.0
	g.comms.say("Glim", "YOUR GUIDE", line, GLIM, false, true, GuideBot.MODEL)

func draw_bot(v, room):
	if active() and is_same(room, bot.room):
		bot.draw(v)

# ------------------------------------------------------------------ flow

## Called once play begins. A new game (including Start fresh, which
## reloads into one) runs the guided start; a save that stopped part-way
## through it carries on; any other save is left alone.
func on_begin(loaded: bool):
	if not loaded and not g.base.chosen():
		start_new()
	elif loaded:
		resume()

## A brand new game: the guided start begins with the home base card.
func start_new():
	g.first_ship.begin()
	g.opening.begin()
	set_step("base")
	g.ui.choose_base()

## A save that stopped part-way through carries on where it was.
func resume():
	match step():
		"done":
			return
		"base":
			if g.base.chosen():
				set_step("walk")
				resume()
			else:
				g.ui.choose_base()
		"walk", "tour", "pick", "board", "launch":
			# scenes are not saved: wake up in the base again
			if scene() == null and int(g.S.current) == g.base.base_wi():
				if step() == "launch":
					set_step(seat_back("board"))
				g.exchange.enter_base()

## The home base card's answer: set up the base and wake in it.
func pick(i: int):
	if not g.base.choose(i):
		return
	set_step("walk")
	g.exchange.enter_base()

## Skip the rest (the home base card's Skip button, the card, or settings).
func skip():
	if not active():
		return
	if g.ui.modal.visible:
		g.ui.modal.hide()
	if not g.base.chosen():
		g.base.choose(START_BASE)
	finish(true)

func finish(skipped := false):
	var s := st()
	s.step = "done"
	s.skipped = skipped
	if not g.first_ship.complete():
		g.first_ship.finish()
	g.opening.tutorial_over(skipped)
	g.travel_events.start_safe()
	bot.off()
	if picker != null:
		picker.close()
	if fitted != null:
		fitted.close()
	if skipped:
		g.notify("Tutorial skipped. Work is waiting in the Wristlink's Contracts app (%s)." % key("win_contracts", "J"), Color("#f6e3a6"))
	else:
		g.notify("Tutorial complete. Every faction posts work in Contracts: the ones you work for grow, the ones you work against weaken.", Color("#8fe07a"))
		g.progress.show_banner("TRAINING COMPLETE", "The galaxy is yours. Pick a contract to begin", Color("#8fe07a"), 4)
	refresh_card()
	g.save_now()

# --------------------------------------------------------- the first job

## The holo table asks: is it time to pick the first job? Opens the picker
## and says so; otherwise the table is the Contracts app as always. Opened
## early, the tour carries on from the same stop afterwards.
func open_picker() -> bool:
	if not active() or not step() in ["walk", "tour", "pick", "next"] or not job().is_empty():
		return false
	if picker != null:
		return true
	var room = scene()
	g.comms.hush()
	picker = FirstJob.new(g, room)
	picker.closed.connect(func(): picker = null)
	if room != null and room.has_method("open_modal"):
		room.open_modal(picker)
	else:
		add_child(picker)
	return true

## The picker's answer.
func take_job(key_: String) -> bool:
	if key_ == "dock" and not bool(st().ranged):
		set_step("range")
		return false
	var o: Dictionary = FirstJob.take(g, key_)
	if o.is_empty():
		g.notify("Your mission list is full: finish or drop a mission first" if key_ != "dock" or g.ground.active().is_empty() else "Finish your on-foot contract first", Color("#ff5468"))
		return false
	var s := st()
	s.contract = int(o.id)
	s.job = key_
	s.pay = float(o.reward.credits)
	s.done0 = int(g.S.contracts.get("done", 0))
	if step() in ["pick", "next"]:
		set_step("board" if on_foot() else "job")
	elif step() in ["walk", "tour"]:
		say("early", "Ooh, keen! That one's yours, it'll wait for you. Let me finish showing you round first.")
	return true

## The first job while it is running ({} otherwise).
func job() -> Dictionary:
	for o in g.S.contracts.active:
		if o.has("starter") and int(o.id) == int(st().contract):
			return o
	return {}

## How many of the opening jobs are behind you: each one is a part.
func jobs_done() -> int:
	return int(st().get("jobs", 0))

func next_job() -> Dictionary:
	return FirstJob.JOBS[jobs_done()] if jobs_done() < FirstJob.JOBS.size() else {}

## On with the ship: the next job, by way of the firing range when it is the
## one with the fight in it.
func onward() -> String:
	if g.first_ship.complete():
		return "careers"
	return "range" if str(next_job().get("key", "")) == "dock" and not bool(st().ranged) else "next"

## The lesson is done (training_range.gd), or skipped from the card.
func range_done():
	st().ranged = true
	if step() == "range":
		set_step("next")

## Has the loading dock been cleared (or the opening left behind)?
func fought() -> bool:
	return not active() or jobs_done() > 3

## The lesson or the loading dock while you are in it (set_piece.gd), else null.
func piece():
	var n = g.scenes.mode_node if g.get("scenes") != null else null
	return n if n != null and n.has_method("lesson") else null

## Where you dock at your base: {} when it is not at this planet.
func base_port() -> Dictionary:
	for pt in g.exchange.ports(int(g.S.current)):
		if str(pt.kind) == "base":
			return pt
	return {}

## A part earned and not on her yet.
func part_waiting() -> bool:
	return g.first_ship.stage() < jobs_done()

## The scanner went off (explore.gd ping()): a lost satellite close enough
## to where it was last seen is found.
func on_ping():
	var o := job()
	if not o.has("lost") or (g.S.player as Vector2).distance_to(o.site) > g.explore.ping_range():
		return
	o.site = o.lost
	o.erase("lost")
	st().routed = false
	st().handed = false
	g.notify("There it is: the lost satellite is on your scope", Color("#7fffd0"))
	say("found", "Found it! See how it lit up on the map? Let's go and wake it.")

func job_done() -> bool:
	return int(st().contract) >= 0 and job().is_empty() and int(g.S.contracts.get("done", 0)) > int(st().done0)

## Your ship was shot down or wrecked (pilot.die): is the next one free of the
## med bay's wait? Only while learning, in the free starter, in your base's own
## system, so the tutorial is no way round the wait in the wider game.
func free_ship() -> bool:
	return active() and g.base.chosen() and g.ownership.is_starter(int(g.S.hull_id)) \
		and g.db.system_of(int(g.S.current)) == g.db.system_of(g.base.base_wi())

## You wake at the base on the same step: the autopilot sets off for it again.
func on_ship_lost():
	if not active():
		return
	var s := st()
	s.routed = false
	s.handed = false
	s.leg = ""
	last_p = null
	track_t = 0.0

## Where getting up from the pilot seat puts you: back in the tour if you sat
## down in the middle of it, else `other`.
func seat_back(other: String) -> String:
	var b := str(st().get("back", ""))
	return b if b != "" else other

## Scene helpers: what the player is standing in (exchange_dock.gd hosts the
## hangar and the base).
func scene():
	var ex = g.get("exchange")
	return ex.node if ex != null else null

func in_base() -> bool:
	var n = scene()
	return n != null and n.has_method("room_at") and n.has_method("relayout")

func in_hangar() -> bool:
	return g.exchange != null and g.exchange.in_hangar()

## Your ship is lifting out of its bay at your base (v0.28).
func base_launching() -> bool:
	return in_base() and "launch" in scene() and float(scene().launch) >= 0.0

## v0.179 your ship stands in its gallery bay as a walkable deck.
func base_deck() -> bool:
	return in_base() and "ship" in scene() and scene().ship != null

## Aboard in your gallery bay: seated at the helm or lifting out.
func deck_launching() -> bool:
	return base_deck() and (bool(scene().player.seated) or float(scene().launch) >= 0.0)

func in_space() -> bool:
	return scene() == null and not g.exchange.busy() and not (g.scenes != null and g.scenes.in_mode())

func booster() -> bool:
	return float(g.ship.st.get("boost", 1.0)) > 1.0

## Anywhere on foot: the base or a hangar (exchange_dock.gd), or a scene
## mode such as a planet surface or a boarded derelict.
func on_foot() -> bool:
	return scene() != null or (g.scenes != null and g.scenes.in_mode())

func flight_done() -> Dictionary:
	var s := st()
	return {"thrust": float(s.flown) >= FLY_D, "turn": float(s.turned) >= TURN_A, "boost": float(s.boosted) >= BOOST_T or not booster(),
		"cruise": float(s.cruised) >= CRUISE_T or not cruise_taught()}

## Cruise (v0.67) is part of the flight lesson wherever it has a control:
## held on a keyboard, switched on from the pilot console on a pad. Touch
## play leaves it to the autopilot.
func cruise_taught() -> bool:
	return not g.touch and "cruise_k" in g.ship

func cruising() -> bool:
	return "cruise_k" in g.ship and g.ship.cruising()

## In your hangar, seated at the helm or already lifting out.
func hangar_launching() -> bool:
	if not in_hangar():
		return false
	var n = scene()
	return float(n.launch) >= 0.0 or bool(n.player.seated)

## Where you dock at the nearest station: {planet, p, name}, {} when there is none.
func station_port() -> Dictionary:
	var wi := int(g.S.current)
	var best := {}
	for pt in g.exchange.ports(wi):
		if str(pt.kind) in ["exchange", "den"] and (best.is_empty() or (g.S.player as Vector2).distance_to(pt.entry) < (g.S.player as Vector2).distance_to(best.p)):
			best = {"planet": wi, "p": pt.entry, "name": str(g.exchange.port_label(pt))}
	if best.is_empty():
		var n: Array = g.exchange.nearest()
		if not n.is_empty():
			best = {"planet": int(n[0]), "p": n[1], "name": str(g.db.planets[int(n[0])].name) + " station"}
	return best

## Send the autopilot to the station, once.
func route_station():
	var s := st()
	if bool(s.routed) or not in_space():
		return
	var t := station_port()
	if t.is_empty() or int(t.planet) != int(g.S.current):
		return
	s.routed = true
	g.set_waypoint(t.p)

## The job's waypoint. The autopilot is engaged once, flies you out
## (cruising the long legs) and hands the stick back close by; after that the
## marker follows silently, so thrusting is never overridden and the
## "waypoint set" note doesn't repeat. Once the ore is aboard it takes you
## to the station with it.
func follow_job():
	var s := st()
	var t: Dictionary = g.jobs.target(job())
	if t.is_empty() or int(t.get("planet", -1)) != int(g.S.current):
		return
	var p: Vector2 = t.p
	if hauling():
		var port := station_port()
		if not port.is_empty():
			p = port.p
		if str(s.get("leg", "")) != "haul":
			s.leg = "haul"
			s.routed = false
			s.handed = false
			say("haul", "That's all we need! Off to the station with it.")
	if not bool(s.routed):
		s.routed = true
		g.set_waypoint(p)
	elif g.waypoint != null:
		g.waypoint = p
	if not hauling() and not bool(s.handed) and (g.S.player as Vector2).distance_to(p) < float(ENGAGE_D.get(str(s.job) if job().has("lost") or str(s.job) != "find" else "repair", 200.0)):
		s.handed = true
		g.ship.autopilot = false

## The mining job, with its ore in the hold.
func hauling() -> bool:
	var o := job()
	return str(o.get("starter", "")) == "mine" and int(g.S.cargo[int(o.res)]) >= int(o.n) - int(o.get("got", 0))

# ------------------------------------------------------- tour and shops

## The room station of the tour stop you are on, or null.
func stop_station():
	var n = scene()
	if not in_base():
		return null
	while int(st().stop) < TOUR.size():
		for x in n.stations:
			if str(x.kind) == str(TOUR[int(st().stop)][0]):
				return x
		st().stop = int(st().stop) + 1      # this base has no such room
	return null

func check_tour(dt: float):
	var s := st()
	var x = stop_station()
	if x == null:
		end_tour()
		return
	if talk_t >= 0.0:
		talk_t -= dt
		if talk_t < 0.0:
			s.stop = int(s.stop) + 1
			if int(s.stop) >= TOUR.size():
				end_tour()
		return
	var n = scene()
	if (n.player.p as Vector2).distance_to(x.p) < TOUR_R and int(n.room_at(n.player.p).get("id", -1)) == int(x.room):
		talk_t = 0.0 if g.smoke else TALK_T
		say("stop_" + str(x.kind), str(TOUR[int(s.stop)][3]))

## On to the holo table, or to your ship when you took a job there already.
func end_tour():
	set_step("pick" if job().is_empty() else "board")

func on_deck() -> bool:
	var n = scene()
	return n != null and n.has_method("shop_entry")

## The shops of the first visit that this station has open: zone indexes.
func shop_list() -> Array:
	var n = scene()
	var out: Array = []
	if on_deck():
		for x in SHOPS:
			var z: int = Items.zone_index(str(x[0]))
			if z >= 0 and n.zone_open(z):
				out.append(z)
	return out

func shop_row(z: int) -> Array:
	for x in SHOPS:
		if Items.zone_index(str(x[0])) == z:
			return x
	return []

func shops_left() -> Array:
	return shop_list().filter(func(z): return not (st().shops as Array).has(str(Items.ZONES[z].id)))

func check_shops(dt: float):
	var s := st()
	var n = scene()
	var now := float(g.S.credits)
	if purse >= 0.0 and now < purse - 0.5:
		if not bool(s.bought):
			s.bought = true
			say("bought", "Ooh, good choice! It's yours to keep.")
	purse = now
	if talk_t >= 0.0:
		talk_t -= dt
		if talk_t < 0.0:
			(s.shops as Array).append(at_shop)
	for z in shops_left():
		if talk_t < 0.0 and n.zone_floor(z) == n.fl and n.shop_rect(z).has_point(n.player.p):
			at_shop = str(Items.ZONES[z].id)
			talk_t = 0.0 if g.smoke else TALK_T
			var line := str(shop_row(z)[2])
			say("shop_" + str(Items.ZONES[z].id), line % [use_key(), key("shop_terminal", "T")] if line.contains("%s") else line)
	if shops_left().is_empty() and bool(s.bought) and n.modal == null:
		after_shops()

## The shops are seen: on with the ship.
func after_shops():
	st().seen_shops = true
	set_step(onward())

## Docked, at a station or your base, and standing still.
func at_rest() -> bool:
	var n = scene()
	return n != null and not g.exchange.busy() and n.get("fly") == null and (not "arrive" in n or float(n.arrive) < 0.0)

func fit_part():
	var p: Array = g.first_ship.fit_next()
	if p.is_empty():
		return
	if g.smoke:
		return
	g.comms.hush()
	fitted = FittedCard.new(g, scene())
	fitted.closed.connect(func():
		fitted = null
		praise(str(p[0])))
	scene().open_modal(fitted)

## Glim on the part, once the card is out of the way.
func praise(k: String):
	say("part_" + k, str({"scan": "A real scanner! Now we can find things.", "mine": "A mining laser! Rocks, here we come.", "guns": "Guns. Just in case. I'll be behind you.",
		"hold": "Holds! Now we can carry something worth carrying.", "engine": "That's all of her. Isn't she lovely? You built that, pilot."}.get(k, "")))

func after_fit():
	if not bool(st().get("seen_shops", false)):
		set_step("deck")
	else:
		set_step(onward())

# ------------------------------------------------------------ the checks

## One look at the game; moves the step on when its action is done. Called
## every frame (and by the tests).
func check(dt := 0.0):
	if not active():
		return
	var s := st()
	var k := step()
	if scene() != null:
		seen_inside = true
	if k in ["walk", "tour", "pick", "board", "launch", "next"]:
		# getting into the seat or out into space is always a step ahead
		if (deck_launching() or (k == "board" and hangar_launching())) and not k in ["launch", "next"] and not (k == "pick" and picker != null):
			s.back = k if k in ["walk", "tour"] else ""
			set_step("launch")
			return
		if seen_inside and in_space():
			if jobs_done() == 0:
				set_step("fly")
				return
			if k != "next":
				set_step("next" if job().is_empty() else "job")
				return
	match k:
		"base":
			if g.base.chosen():
				set_step("walk")
		"walk":
			if in_base():
				if float(scene().player.walk) >= WALK_D:
					set_step("tour")
			elif in_space() and not g.exchange.enter_base():
				# no base scene to wake up in here: carry on in space
				set_step("fly")
		"tour":
			if in_base():
				check_tour(dt)
		"pick":
			if not job().is_empty():
				set_step("board" if on_foot() else "job")
		"launch":
			if in_base() and not deck_launching():
				set_step(seat_back("board" if not job().is_empty() else ("pick" if jobs_done() == 0 else "next")))      # got up again
			elif in_hangar() and not hangar_launching():
				set_step("board")
		"fly":
			if in_space():
				check_flight(dt)
		"job":
			if job_done():
				count_job()
				set_step("station")
			elif job().is_empty():
				set_step("pick" if jobs_done() == 0 else "next")            # abandoned or failed: again
			else:
				track_t -= dt
				if track_t <= 0.0 and in_space():
					track_t = 0.5
					follow_job()
		"station":
			if on_deck() or (in_hangar() and not g.exchange.last_home):
				set_step("fit")
			else:
				route_station()             # back from your base or another planet
		"fit":
			if in_space():
				set_step("station")
			elif at_rest() and fitted == null and scene().get("modal") == null:
				if part_waiting():
					fit_part()
				else:
					after_fit()
		"deck":
			if on_deck():
				set_step("shop")
			elif in_space():
				set_step("station")
			elif in_hangar() and scene().get("fly") == null:
				say("deck", "Welcome to the station. Hop out and take the lift up, the shops are on the main deck.")
		"shop":
			if on_deck():
				check_shops(dt)
			elif in_space():
				set_step("station")
		"range":
			if bool(s.ranged):
				set_step("next")
			elif in_space() and not bool(s.routed) and not base_port().is_empty():
				s.routed = true
				g.set_waypoint(base_port().entry)
		"next":
			if onward() == "range":
				set_step("range")
		"careers":
			var board_open: bool = (g.wristlink != null and g.wristlink.is_open()) or (g.ui.win.visible and str(g.ui.tab).begins_with("c_"))
			if board_open:
				finish()

func count_job():
	var s := st()
	s.jobs = mini(jobs_done() + 1, FirstJob.JOBS.size())
	s.contract = -1
	s.leg = ""

func check_flight(dt: float):
	var s := st()
	var p: Vector2 = g.S.player
	var f := float(g.S.facing)
	if last_p != null:
		var d: float = p.distance_to(last_p)
		if d < 400.0:           # a jump or respawn is not flying
			s.flown = float(s.flown) + d
		s.turned = float(s.turned) + absf(wrapf(f - last_face, -PI, PI))
	last_p = p
	last_face = f
	if g.ship.boost:
		s.boosted = float(s.boosted) + dt
	if cruising():
		s.cruised = float(s.cruised) + dt
	var fd := flight_done()
	if fd.thrust and fd.turn and fd.boost and fd.cruise:
		if job_done():
			count_job()
			set_step("station")
		else:
			set_step("pick" if job().is_empty() else "job")

func _process(dt: float):
	if g == null or g.S.is_empty() or card == null:
		return
	skip_arm = maxf(0.0, skip_arm - dt)
	if skip_arm <= 0.0 and skip_btn.text != "Skip tutorial":
		skip_btn.text = "Skip tutorial"
	check(dt)
	g.opening.step(dt)
	if step() == "base" and not g.smoke and not g.base.chosen():
		# the home base card closed without an answer (Esc): bring it back
		var title_up: bool = g.ui.front != null and g.ui.front.title_active()
		chooser_t = chooser_t + dt if not g.ui.modal.visible and not title_up else 0.0
		if chooser_t > 0.6:
			chooser_t = 0.0
			g.ui.choose_base()
	guide(dt)
	refresh_card()
	marker.queue_redraw()

## Glim leads to whatever is marked; at a tour stop it waits beside it.
func guide(dt: float):
	var mt := marker_target() if active() and piece() == null else []
	if mt.is_empty():
		bot.off()
	else:
		bot.lead(scene(), mt[0], dt)

## Dev flag --guided <step>: a new game, jumped to a
## step: "tour" and "pick" in your base, "job" in space with a job
## (job:repair, job:find, job:mine, job:dock, job:haul, each with the parts
## earned before it), "range" in your base with the lesson next, "fit:<job>" docked with its part, "next:<job>" before
## it, "station" with it done, "deck" and
## "shop" inside the station, "careers" at the end.
func dev_jump(k: String):
	if not g.first_ship.complete() or step() == "base":
		g.first_ship.begin()
	if g.ui.modal.visible:
		g.ui.modal.hide()
	if not g.base.chosen():
		g.base.choose(START_BASE)
	var which := k.get_slice(":", 1) if k.contains(":") else ("dock" if k == "range" else "repair")
	k = k.get_slice(":", 0)
	for i in range(FirstJob.JOBS.size()):
		if str(FirstJob.JOBS[i].key) == which:      # with the parts the jobs before it earned
			st().jobs = i + (1 if k == "fit" else 0)
			g.first_ship.set_stage(i)
	st().ranged = k != "range"
	if k in ["next", "fit", "careers", "range"]:
		st().seen_shops = true
	if k == "careers":
		g.first_ship.finish()
	match k:
		"walk", "tour", "pick", "board", "range":
			if k == "board":
				take_job(which)
			set_step(k)
			g.exchange.enter_base()
		"job":
			take_job(which)
			set_step(k)
		"station", "fit", "deck", "shop", "next", "careers":
			st().pay = FirstJob.pay(g)
			g.S.credits = maxf(float(g.S.credits), float(st().pay))
			set_step(k)
			if k != "station":
				var o := {"wi": int(g.S.current), "bay": 1, "label": "STATION", "sub": "", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(int(g.S.current)))}
				g.exchange._swap(g.exchange.HANGAR if k in ["fit", "deck", "next"] else g.exchange.hall_scene(o), o)
		_:
			set_step(k)

# ------------------------------------------------------------- key names

## The key bound to an action, for prompts ("" -> fallback). On a pad the
## button's name instead (controls.gd label()).
func key(action: String, fallback := "") -> String:
	if pad_prompts():
		var l: String = g.controls.label(action, "pad")
		if l != "" and l != "—":
			return l
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var kc: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				if kc != 0:
					return OS.get_keycode_string(kc).to_upper()
	return fallback

func pad_prompts() -> bool:
	var c = g.get("controls") if g != null else null
	return c != null and c.by_id is Dictionary and c.shown_device() == "pad"

## The pilot console's key (` on a keyboard).
func console_key() -> String:
	if g.touch:
		return "CMD"
	var c = g.get("controls")
	if c != null and c.by_id.has("quick_menu"):
		return str(c.label("quick_menu"))
	return "`"

## The cruise control: the held key, or the pilot console on a pad.
func cruise_how() -> String:
	if pad_prompts():
		return "switch Cruise on from the pilot console (%s)" % console_key()
	return "hold %s" % key("cruise", "CTRL")

func move_keys() -> String:
	if pad_prompts():
		return "the left stick"
	return "%s %s %s %s" % [key("move_up", "W"), key("move_left", "A"), key("move_down", "S"), key("move_right", "D")]

## On foot the scenes use E (or Enter) to use things and hold thrust to launch;
## an "interact" / "launch" action takes over when one is bound.
func use_key() -> String:
	return key("interact", "E")

## In flight the same idea is the "use" action (E / A / USE, v0.58).
func use_key_flight() -> String:
	if g.touch:
		return "USE"
	return key("use", "E")

## How to launch from the pilot seat: "hold W" (thrust, the default since
## the controls audit), or "press X" when a launch key is bound.
func launch_key() -> String:
	if InputMap.has_action("launch") and not InputMap.action_get_events("launch").is_empty():
		return "press " + key("launch", "SPACE")
	return "hold " + key("move_up", "W")

# ------------------------------------------------------------- objectives

## [heading, objective, detail] for the current step.
func objective() -> Array:
	var ch := int(CHAPTER.get(step(), 0))
	var hd := "%s  ·  %d / %d" % [CHAPTERS[ch], ch + 1, CHAPTERS.size()]
	var s := st()
	var ukey := use_key_flight()
	if piece() != null and step() in ["range", "next", "job"]:
		var l: Array = piece().lesson()
		return [str(l[2]).to_upper(), l[0], l[1]]
	match step():
		"walk":
			return [hd, "Welcome home. Walk with %s." % move_keys(), "You wake up in your own hangar, at the foot of your ship's ramp."]
		"tour":
			var i := clampi(int(s.stop), 0, TOUR.size() - 1)
			var done := "Stop %d of %d.  ·  " % [i + 1, TOUR.size()]
			if talk_t >= 0.0:
				var tip := str(TOUR[i][4])
				if tip.contains("%s"):
					tip = tip % (use_key() if str(TOUR[i][0]) != "workshop" else key("shop_terminal", "T"))
				return [hd, str(TOUR[i][1]).capitalize(), tip]
			return [hd, str(TOUR[i][2]), done + "Follow Glim and the lights on the floor. Your base starts small and grows with every room you buy."]
		"pick":
			if on_foot():
				return [hd, "Go to the holo table and press %s for your first job." % use_key(), "Your ship only flies so far. Every job in the opening earns her a part."]
			return [hd, "Take your first job.", "Your ship only flies so far. Every job in the opening earns her a part."]
		"board":
			if on_deck():
				return [hd, "Go back to your ship.", "%s  ·  Follow Glim to the lift down to the hangar." % job_name()]
			return [hd, "Walk up your ship's ramp and press %s at the pilot seat." % use_key(), "%s  ·  Pays ₢%s%s. The seat is right at the front." % [job_name(), g.fmt(float(s.pay)), earns()]]
		"launch":
			if base_launching():
				return [hd, "Launching…", "The roof doors over your bay slide open and your ship lifts out."]
			return [hd, "At the helm, %s to launch." % launch_key(), "The way out opens over you. %s stands you up again." % use_key()]
		"fly":
			var fd := flight_done()
			var parts: Array = ["Thrust: " + ("done" if fd.thrust else "%d%%" % int(100.0 * float(s.flown) / FLY_D)),
				"Turn: " + ("done" if fd.turn else "%d%%" % int(100.0 * float(s.turned) / TURN_A))]
			if booster():
				parts.append("Boost: " + ("done" if fd.boost else "hold " + key("boost", "SHIFT")))
			if cruise_taught():
				var why: String = str(g.ship.cruise_why) if "cruise_why" in g.ship else ""
				parts.append("Cruise: " + ("done" if fd.cruise else ("spooling…" if float(g.ship.cruise_spool) > 0.0 and why == "" else cruise_how() + ((" (" + why + ")") if why != "" else ""))))
			var how := "Drag on the left of the screen to fly: the ship turns to follow." if g.touch else "Fly with %s: the ship turns to face where you thrust." % move_keys()
			if booster() and not g.touch:
				how += " %s boosts." % key("boost", "SHIFT")
			if cruise_taught():
				how += " Clear of the base, %s to cruise at five times the speed." % cruise_how()
			return [hd, how, "  ·  ".join(parts)]
		"job":
			return [hd] + job_lines(ukey)
		"station":
			var t := station_port()
			if not t.is_empty() and int(t.planet) != int(g.S.current):
				return [hd, "Travel to %s and dock at its station." % str(g.db.planets[int(t.planet)].name), "Lightspeed there from the Map's System tab (%s)." % key("win_map", "M")]
			if on_foot():
				return [hd, "Launch again and fly to %s." % str(t.get("name", "the station")), "Your ship's new part is there."]
			return [hd, "The autopilot docks you at %s. Flying yourself: press %s in its docking lane." % [str(t.get("name", "the station")), ukey],
				("The %s is waiting for you there.  ·  " % str(g.first_ship.PARTS[jobs_done() - 1][1]).to_lower() if part_waiting() else "") + "%sThe autopilot is heading there; thrust to fly yourself, %s resumes it." % [("₢%s in your pocket.  ·  " % g.fmt(float(g.S.credits))) if float(g.S.credits) >= 1.0 else "", ukey]]
		"fit", "deck":
			var n = scene()
			if n != null and n.get("fly") != null:
				return [hd, "Bring her in: %s to line up with the bay door." % move_keys(), "Or press %s and she lines herself up." % use_key()]
			if n != null and "player" in n and bool(n.player.get("seated", false)):
				return [hd, "You're docked. Press %s to get up from the helm." % use_key(), "Then down the ramp and over to the lift."]
			return [hd, "Take the lift up to the main deck.", "Follow Glim down the ramp. Press %s at the lift." % use_key()]
		"shop":
			return [hd] + shop_lines()
		"range":
			if in_space():
				var bp := base_port()
				if bp.is_empty():
					return [hd, "Travel home to your base.", "Your firing range is there. Lightspeed from the Map's System tab (%s)." % key("win_map", "M")]
				return [hd, "The autopilot lands you at home. Flying yourself: press %s over your bay." % ukey, "The next job has a fight in it, so first a lesson on your own firing range. It takes a few minutes."]
			if in_base() and not deck_launching():
				return [hd, "Go to your firing range and press %s." % use_key(), "Nothing in there can hurt you, and the ammo is free. You can come back whenever you like."]
			if deck_launching() or hangar_launching():
				return [hd, "At the helm, %s to launch." % launch_key(), "Home, to your firing range. The next job has a fight in it."]
			return [hd, "Go back to your ship and fly home.", "The next job has a fight in it, so first a lesson on your own firing range."]
		"next":
			var d := next_job()
			return [hd + parts_text(), "Next job: %s." % str(d.get("name", "")), "%s\nPays ₢%s%s." % [str(d.get("what", "")), g.fmt(FirstJob.pay(g)), earns()]]
		"careers":
			return ["TRAINING COMPLETE", "That's the loop: take a job, get paid, make yourself and your ship better.",
				"Buy rooms for your base, bigger ships, better guns. Every faction posts work: the ones you work for grow stronger, the ones you work against weaken." +
				"\nWhat do you fancy next? Any of these opens its page, and you can change your mind whenever you like."]
	return [hd, "", ""]

## "● ● ○ ○ ○": the parts on her so far.
func parts_text() -> String:
	var out := "  ·  SHIP "
	for i in range(g.first_ship.DONE):
		out += "●" if i < g.first_ship.stage() else "○"
	return out

func earns() -> String:
	var p: Array = g.first_ship.PARTS[jobs_done()] if jobs_done() < g.first_ship.DONE and not g.first_ship.complete() else []
	return "" if p.is_empty() else " and earns your ship her %s" % str(p[1]).to_lower()

func job_name() -> String:
	return str(FirstJob.def(str(st().job)).get("name", "Your first job"))

func job_lines(ukey: String) -> Array:
	var s := st()
	var o := job()
	var wt: String = g.jobs.where_text(o) if not o.is_empty() else ""
	var there := ("Target " + wt + ".  ·  ") if wt != "" else ""
	if hauling():
		return ["Got it all! Take the ore to the station.", "It's handed in as you come close. Thrust to fly yourself, %s resumes the autopilot." % ukey]
	if g.ship.autopilot and not bool(s.handed):
		return [job_name() + ": the autopilot is taking you there.", there + "Thrust to fly yourself; %s resumes the autopilot." % ukey]
	var fire := "tap FIRE" if g.touch else "hold %s (or the left mouse button)" % key("mine", "SPACE")
	match str(s.job):
		"find":
			if o.has("lost"):
				return ["Press %s to ping your scanner." % ("SCAN" if g.touch else key("ping", "C")), "The satellite was last seen here. The ping shows what is really out there."]
			return ["Stop right beside the satellite and wait.", there + "Your repair drone needs about ten seconds."]
		"haul":
			return ["Stop right beside the container and wait.", there + "The winch needs about ten seconds to bring it aboard."]
		"repair":
			return ["Stop right beside the satellite and wait.", there + "Let go of the controls and your ship slows down. The repair drone needs about ten seconds."]
		"mine":
			return ["Point at the marked rock and %s to cut it." % fire, "%sThen fly over the loose ore to pull it in: %d of %d aboard." % [there, int(g.S.cargo[int(o.res)]) if not o.is_empty() else 0, int(o.get("n", 0))]]
		"dock" when g.ground.board_lock(g.ground.active()) == "":
			return ["Fly up to the loading dock and slow down to go aboard.", there + "Let go of the controls beside it. Your gun and your health shots come with you."]
		"dock":
			return ["Shoot down the lookout: %s when it is in range." % fire, "%sYour guns lock onto it by themselves. %s fires your ship's special ability." % [there, key("ability_1", "1")]]
	return ["Destroy the pirate drone: %s when it is in range." % fire,
		"%sYour guns lock onto it by themselves. %s fires your ship's special ability." % [there, key("ability_1", "1")]]

func shop_lines() -> Array:
	var s := st()
	var bits: Array = []
	for z in shop_list():
		bits.append(("✓ " if (s.shops as Array).has(str(Items.ZONES[z].id)) else "○ ") + str(shop_row(z)[1]).capitalize())
	bits.append(("✓ " if bool(s.bought) else "○ ") + "Buy one thing")
	var left := shops_left()
	var n = scene()
	var here := false
	if on_deck():
		here = not (n.shop_here() as Array).is_empty()
	var line := "Follow Glim to the shops."
	if here or talk_t >= 0.0:
		line = "Look round. %s at a thing on show, %s for the whole list." % [use_key(), key("shop_terminal", "T")]
	elif not left.is_empty():
		line = "Next: the %s." % str(shop_row(left[0])[1]).to_lower()
		if n.has_method("way_to") and not n.stops.is_empty() and n.riding < 0 and n.area_here() != n.area_of(n.shop_entry(left[0]) / n.T):
			line = "Next: the %s. Take the tube: %s on the platform, then pick Shops." % [str(shop_row(left[0])[1]).to_lower(), use_key()]
	elif not bool(s.bought):
		line = "Buy something you like. You have ₢%s." % g.fmt(float(g.S.credits))
	return [line, "  ·  ".join(bits)]

# ------------------------------------------------------------------ card

func _ready():
	build_card()

func build_card():
	var ui = g.ui
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ui.theme_res
	add_child(root)
	marker = Marker.new(self)
	marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(marker)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", ui.Style.panel(ui.C_ACC, 12.0))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	head = ui.lbl("", 8, ui.C_ACC)
	if ui.ui_caps != null:
		head.add_theme_font_override("font", ui.ui_caps)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	text = ui.lbl("", 16, Color.WHITE)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 520
	v.add_child(text)
	sub = ui.lbl("", 8, ui.C_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size.x = 520
	v.add_child(sub)
	career_row = HBoxContainer.new()
	career_row.alignment = BoxContainer.ALIGNMENT_CENTER
	career_row.add_theme_constant_override("separation", 8)
	v.add_child(career_row)
	for c in CAREERS:
		var id := str(c[0])
		var cb := _button(str(c[1]), func(): pick_career(id))
		cb.tooltip_text = str(c[2]) % key("ping", "C") if str(c[2]).contains("%s") else str(c[2])
		career_row.add_child(cb)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	act_btn = _button("", _act)
	row.add_child(act_btn)
	skip_btn = _button("Skip tutorial", _skip_pressed)
	skip_btn.add_theme_color_override("font_color", ui.C_DIM)
	row.add_child(skip_btn)
	refresh_card()

func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", g.ui.fs(8))
	b.pressed.connect(cb)
	return b

## The card's own button: pick a job, stop shopping, or (on the careers
## card) the whole contracts board.
func _act():
	match step():
		"pick":
			open_picker()
		"shop":
			after_shops()
		"range":
			range_done()
		"next":
			if not next_job().is_empty():
				take_job(str(next_job().key))
		"careers":
			pick_career("contracts")
	check()
	g.audio.play("tick", Vector2.ZERO)

## The careers card: open the app that starts that career and finish.
## "combat" opens the Combat tab of Contracts, with the combat ladder;
## "contracts" (the card's own button) opens the whole board.
func pick_career(id: String):
	st().career = id
	var page := "c_all" if id == "contracts" else "c_combat"
	for c in CAREERS:
		if str(c[0]) == id:
			page = str(c[3])
	finish()
	if g.wristlink != null and g.wristlink.can_open():
		g.wristlink.open(page)

## Label of the card's own button for a step ("" hides it).
func act_text(k: String) -> String:
	match k:
		"pick":
			return "" if on_foot() else "See the jobs"
		"shop":
			return "Done shopping" if not (st().shops as Array).is_empty() else ""
		"range":
			return "Skip the lesson"
		"next":
			return "Take the job"
		"careers":
			return "Open contracts"
	return ""

## Skip needs a second click, so a stray click never ends the tutorial.
func _skip_pressed():
	if skip_arm > 0.0:
		skip()
		return
	skip_arm = 3.0
	skip_btn.text = "Click again to skip"

func shown() -> bool:
	if not active() or step() == "base":
		return false
	var ui = g.ui
	if ui.front != null and ui.front.title_active():
		return false
	if ui.modal.visible or (ui.win.visible and ui.visible):
		return false
	if picker != null or fitted != null:
		return false
	if g.exchange.busy() or (g.scenes != null and g.scenes.busy()):
		return false
	if g.wristlink != null and g.wristlink.is_open():
		return false
	var n = scene()
	if n != null and "modal" in n and n.modal != null:
		return false
	return true

func refresh_card():
	if card == null:
		return
	card.visible = shown()
	if not card.visible:
		return
	# v0.28: in space the step rides in the visor's objective tracker
	var vh = g.ui.get("w_hud")
	if vh != null and vh.has_method("guided_here") and vh.guided_here():
		card.visible = false
		return
	var o := objective()
	head.text = str(o[0])
	text.text = str(o[1])
	sub.text = str(o[2])
	sub.visible = sub.text != ""
	var k := step()
	act_btn.text = act_text(k)
	act_btn.visible = act_btn.text != ""
	career_row.visible = k == "careers"
	skip_btn.visible = k != "careers"
	# on foot the card sits at the top (the scenes prompt at the bottom); in
	# space just above the command bar, like the old objective line
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	card.reset_size()
	var w: float = card.get_combined_minimum_size().x
	var h: float = card.get_combined_minimum_size().y
	var y := 58.0 if on_foot() or g.touch else vs.y - 112.0 - h
	card.position = Vector2(roundf((vs.x - w) * 0.5), y)

# ------------------------------------------------------------- marker

## Where the on-foot marker goes (room space), and its label. Glim leads
## there too.
func marker_target() -> Array:
	if piece() != null:
		var at: Vector2 = piece().mark()
		return [at, ""] if at != Vector2.INF else []
	var n = scene()
	if n == null or g.exchange.busy():
		return []
	match step():
		"tour":
			var x = stop_station()
			if x != null:
				return [x.p, str(TOUR[int(st().stop)][1])]
		"pick":
			if in_base():
				for x in n.stations:
					if str(x.kind) == "ops":
						return [x.p, "HOLO TABLE"]
		"range" when in_base():
			for x in n.stations:
				if str(x.kind) == "range":
					return [x.p, "FIRING RANGE"]
		"board", "range":
			if base_deck() and float(n.launch) < 0.0 and not bool(n.player.seated):
				return [n.ship.seat_p, "PILOT SEAT"]
			if in_hangar() and at_rest() and n.get("ship") != null and not hangar_launching():
				return [n.ship.seat_p, "PILOT SEAT"]
			if on_deck():
				return [n.nearest_lift(), "LIFT TO YOUR SHIP"] if not n.has_method("way_to") else n.way_to(n.nearest_lift(), "LIFT TO YOUR SHIP")
		"deck":
			if in_hangar() and float(n.arrive) < 0.0 and float(n.launch) < 0.0 and not bool(n.player.seated):
				var l = n.lift_near(n.player.p)
				if l != null:
					return [l.front(), "LIFT"]
		"shop":
			if on_deck():
				var left := shops_left()
				if talk_t >= 0.0:
					return []        # look round this one first
				if left.is_empty():
					return []
				var z: int = left[0]
				if n.zone_floor(z) != n.fl:
					return [n.nearest_lift() + Vector2(0, 1.2 * n.T), "LIFT: " + str(n.floor_name(n.zone_floor(z))).to_upper()]
				if n.has_method("way_to"):      # a station with a tube: to the platform first
					return n.way_to(n.shop_entry(z), str(shop_row(z)[1]))
				return [n.shop_entry(z), str(shop_row(z)[1])]
	return []

class Marker extends Control:
	var gs
	func _init(owner_):
		gs = owner_
	func _draw():
		if not gs.card.visible:
			return
		var pc = gs.piece()
		(gs.bot if pc == null else pc.glim).draw_trail(self)
		var mt: Array = gs.marker_target()
		if mt.is_empty():
			return
		var n = gs.scene() if pc == null else pc
		if n == null or not n.has_method("to_screen"):
			return
		var p: Vector2 = n.to_screen(mt[0], 0.0)
		var vs := size
		var m := 40.0
		var t := Time.get_ticks_msec() / 1000.0
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		var col := Color(0.45, 0.95, 1.0)
		var f: Font = gs.g.ui.ui_bold if gs.g.ui.ui_bold != null else ThemeDB.fallback_font
		var on := Rect2(Vector2(m, m), vs - Vector2(m, m) * 2.0).has_point(p)
		if on:
			draw_arc(p, 16.0 + 4.0 * pulse, 0.0, TAU, 32, Color(col, 0.9), 2.0)
			draw_arc(p, 8.0, 0.0, TAU, 24, Color(col, 0.5), 1.5)
			var tip := p + Vector2(0, -34.0 - 4.0 * pulse)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8, -12), tip + Vector2(8, -12)]), col)
			draw_string(f, tip + Vector2(-80, -18), str(mt[1]), HORIZONTAL_ALIGNMENT_CENTER, 160, 14, col)
		else:
			# off screen: an arrow on the edge pointing at it
			var c := vs * 0.5
			var d := (p - c)
			var q := c + d * minf(absf((c.x - m) / maxf(absf(d.x), 0.001)), absf((c.y - m) / maxf(absf(d.y), 0.001)))
			var a := d.angle()
			var pts := PackedVector2Array([q + Vector2.from_angle(a) * 14.0, q + Vector2.from_angle(a + 2.5) * 10.0, q + Vector2.from_angle(a - 2.5) * 10.0])
			draw_colored_polygon(pts, Color(col, 0.6 + 0.4 * pulse))
			draw_string(f, q + Vector2(-80, 26), str(mt[1]), HORIZONTAL_ALIGNMENT_CENTER, 160, 12, col)
