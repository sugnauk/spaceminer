extends CanvasLayer
## Guided start (v0.26, issue #99; rebuilt around combat in v0.47; brought
## up to date with the one-key controls, cruise and the home hangar in
## v0.71): the opening hour of a new game. The game is a career sandbox whose main loop
## is space and ground combat, so the opening teaches a ship fight, a
## landing and an on-foot fight, then points at mining, trade, salvage and
## exploration as other ways to earn.
##
##   base      pick a home base (Kepler Yard, Glacier Drift, Ember Cut Yard or the
##             lawless Gallows Rock Hideout; the chooser in win_menus.gd)
##   walk      you start on foot beside your ship in its bay: walk
##   lift      the lift in your ship's bay down to your hangar (or launch
##             at the bay console to ride down seated); the old lift,
##             when your ship is too big for every bay
##   board     in your hangar: walk up the ramp and take the pilot seat
##             (v0.179 a hub base: your ship stands in its gallery bay
##             beside you, so you skip the lift and walk straight aboard)
##   launch    launch out through the hangar's space door
##   fly       thrust, turn, (with an afterburner fitted) boost, and cruise
##             (hold Ctrl; v0.67)
##   contract  take the Drone sweep from the combat ladder
##             (g.jobs.offer_first_combat)
##   kill      destroy the pirate drone (the autopilot takes you there and
##             hands back the stick in gun range; the waypoint follows it)
##   land      a ground contract is posted and taken for you at a hostile
##             landing site in your home system (g.ground.tutorial_contract):
##             fly to the descent corridor and land
##   ground    clear the site on foot, walk back to your ship and take off
##             (with no landing site in the system, the same job is a
##             bandit-held derelict in orbit: fly to it to board)
##   dock      fly home and press the interact key in your base's space door
##             lane to land in your hangar (v0.62)
##   careers   the pay is in; the card says every faction posts work on the
##             board and your choices shift their power, names the other
##             careers (mining, trade, salvage, exploration) with a button
##             into each one's app, plus Open contracts (the whole board)
##   done
##
## Every step moves on when you actually do the thing (check() looks at the
## game, never at a clock). An objective card shows the step everywhere, in
## space and on foot, with a marker on foot and the waypoint in space, and a
## Skip button. The card's key names come from the bindings, so they follow
## rebinding and switch to pad buttons when you play on a pad. Skipping at any point leaves you with a base (Kepler Yard when
## none was picked) and a normal game.
##
## State: S.guided (store). The default is "done", so saves from before the
## guided start never enter it; a new game (or Start fresh) calls start_new().
## Saves from before v0.47 stopped at "debrief" carry on at "careers".

var g
var store_key := "guided"

const STEPS := ["base", "walk", "lift", "board", "launch", "fly", "contract", "kill", "land", "ground", "dock", "careers"]
## What the card counts as "step n of STAGES": the bay, the hangar and the
## launch are one stage, however you get through them.
const STAGE := {"walk": 1, "lift": 2, "board": 2, "launch": 2, "fly": 3, "contract": 4, "kill": 5, "land": 6, "ground": 7, "dock": 8}
const STAGES := 8
const WALK_D := 150.0           # world units walked in the base
const FLY_D := 450.0            # world units flown
const TURN_A := PI              # radians turned in flight
const BOOST_T := 0.8            # seconds of afterburner
const CRUISE_T := 1.0           # seconds at cruise speed
const ENGAGE_D := 420.0         # the autopilot hands back the stick this close to the drone
const DEFAULT_BASE := 0         # base.OPTIONS index picked when you skip
## Landing site kinds the tutorial's ground fight prefers, best first. The
## v0.47 ground playtest: with starter gear (pistol, no armour, two health
## shots) tier-1 bandit clears and rescues are the fair first fights, so
## sites held by bandits come first and the job is always against bandits.
const SITE_KINDS := ["crash", "camp", "ore"]
const TUTORIAL_FOE := "bandit"
## The other careers on the last card: [id, name, one line, page to open].
const CAREERS := [
	["mining", "Mining", "Cut belt rocks with your laser, then dock and sell the ore at a station hangar.", "market"],
	["trade", "Trade", "Buy low, sell high. The best margins run through dangerous space.", "trade"],
	["salvage", "Salvage", "Cut up dead satellites, orbital debris and derelict hulks for reclaimed metal and parts; rescue calls pay too.", "c_salvage"],
	["explore", "Exploration", "Ping your scanner (%s) for signals, derelicts and hidden caves, chart new systems, sell the data.", "system"],
]

var card: PanelContainer
var head: Label
var text: Label
var sub: Label
var act_btn: Button
var skip_btn: Button
var marker: Control
var seen_inside := false        # an on-foot scene has been up since the step began
var last_p = null               # flight sampling
var last_face := 0.0
var track_t := 0.0
var skip_arm := 0.0             # the skip button wants a second click for this long
var chooser_t := 0.0
var career_row: HBoxContainer   # the careers step's buttons

func _init(game):
	g = game
	layer = 61                  # above the hangar and base scenes (60)
	name = "GuidedStart"

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"step": "done", "contract": -1, "pay": 0.0, "rung0": 0, "flown": 0.0, "turned": 0.0, "boosted": 0.0, "cruised": 0.0, "skipped": false,
		"site": "", "ground_id": "", "ground0": 0, "ground_pay": 0.0, "career": "", "routed": false, "handed": false}

func store_migrate(s: Dictionary, _from_version: int):
	# v0.47: the old last step (the debrief) is now the careers card
	var sec = s.get(store_key, {})
	if sec is Dictionary and str(sec.get("step", "")) == "debrief":
		sec.step = "careers"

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
	if k == "fly":
		s.flown = 0.0
		s.turned = 0.0
		s.boosted = 0.0
		s.cruised = 0.0
	if k == "contract":
		# the Drone sweep goes on the board at your planet, ready to take
		g.jobs.offer_first_combat(false)
	if k == "land":
		post_ground()
		if str(s.site) == "":
			# no landing site here: the on-foot fight is a derelict in orbit
			s.step = "ground"
			if not g.ground.active().is_empty() and not g.ground.active().has("site_key"):
				g.set_waypoint(g.ground.site_pos(g.ground.active()))
		else:
			route_landing()
	if k == "dock":
		route_home()
	if k != "done" and not g.smoke:
		g.audio.play("tick", Vector2.ZERO)
	refresh_card()

# ------------------------------------------------------------------ flow

## Called once play begins. A new game (including Start fresh, which
## reloads into one) runs the guided start; a save that stopped part-way
## through it carries on; any other save is left alone.
func on_begin(loaded: bool):
	if not loaded and not g.base.chosen():
		start_new()
	elif loaded:
		resume()

## A brand new game: the guided start begins with the base chooser.
func start_new():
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
		"debrief":
			set_step("careers")
		"walk", "lift", "board", "launch":
			# scenes are not saved: wake up in the base again
			if int(g.S.current) == g.base.base_wi():
				if step() != "walk":
					set_step("lift")
				g.exchange.enter_base()
			else:
				set_step("fly")

## The chooser's answer: set up the base, then either walk out of the
## command hub (guided) or start playing straight away.
func pick(i: int, guided := true):
	if not g.base.choose(i):
		return
	if not guided:
		finish(true)
		return
	set_step("walk")
	g.exchange.enter_base()

## Skip the rest (the chooser's Skip button, the card, or settings).
func skip():
	if not active():
		return
	if g.ui.modal.visible:
		g.ui.modal.hide()
	if not g.base.chosen():
		g.base.choose(DEFAULT_BASE)
	finish(true)

func finish(skipped := false):
	var s := st()
	s.step = "done"
	s.skipped = skipped
	if skipped:
		g.notify("Guided start skipped. Your first fight is waiting: a Drone sweep in the Wristlink's Contracts app (%s)." % key("win_contracts", "J"), Color("#f6e3a6"))
	else:
		g.notify("Guided start complete. Every faction posts work in Contracts: the ones you work for grow, the ones you work against weaken.", Color("#8fe07a"))
		g.progress.show_banner("TRAINING COMPLETE", "Pick a faction contract on the board", Color("#8fe07a"), 4)
	refresh_card()
	g.save_now()

# ------------------------------------------------------------- the checks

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

## Your base has the ship you fly in a bay, so you launch from there.
func base_bay() -> bool:
	return in_base() and scene().has_method("can_launch") and scene().can_launch()

func in_space() -> bool:
	return scene() == null and not g.exchange.busy() and not (g.scenes != null and g.scenes.in_mode())

## Your base's landing pad (Vector2.INF when the base isn't on this planet).
func pad() -> Vector2:
	if int(g.S.current) != g.base.base_wi():
		return Vector2.INF
	for pt in g.exchange.ports(int(g.S.current)):
		if str(pt.kind) == "base":
			return pt.door
	return Vector2.INF

func contract() -> Dictionary:
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "combat" and int(o.get("rung", -1)) == 0:
			return o
	return {}

func booster() -> bool:
	return float(g.ship.st.get("boost", 1.0)) > 1.0

## Anywhere on foot: the base or a hangar (exchange_dock.gd), or a scene
## mode such as a planet surface or a boarded derelict.
func on_foot() -> bool:
	return scene() != null or (g.scenes != null and g.scenes.in_mode())

## The landing site for the tutorial's ground fight: a hostile site in your
## home system your ship can land at, preferring SITE_KINDS in order and
## sites at the planet you are at. "" when the system has none.
func tutorial_site() -> String:
	if g.get("sites") == null or g.get("landing") == null:
		return ""
	var si: int = g.db.system_of(g.base.base_wi() if g.base.chosen() else int(g.S.current))
	var best := ""
	var best_score := -1
	for st_ in g.sites.sites_in_system(si):
		var kind := str(st_.get("kind", ""))
		if not kind in SITE_KINDS or str(st_.get("foe", "")) == "":
			continue
		if g.landing.size_lock(st_) != "":
			continue
		var score: int = (SITE_KINDS.size() - SITE_KINDS.find(kind)) * 2
		if str(st_.get("foe", "")) == TUTORIAL_FOE:
			score += 20
		if int(g.sites.planet_of(st_)) == int(g.S.current):
			score += 1
		if score > best_score:
			best_score = score
			best = str(st_.key)
	return best

## Post and take the tutorial's ground contract (a surface job at
## tutorial_site(), or a derelict in orbit when there is none). A ground
## contract you already took yourself is used as it is.
func post_ground():
	var s := st()
	s.ground0 = int(g.ground.st().done)
	var m: Dictionary = g.ground.active()
	if m.is_empty():
		m = g.ground.tutorial_contract(tutorial_site())
	s.ground_id = str(m.get("id", ""))
	s.ground_pay = float(m.get("reward", 0.0))
	s.site = str(m.get("site_key", ""))

## The tutorial's ground contract while it is running ({} otherwise).
func ground_job() -> Dictionary:
	var m: Dictionary = g.ground.active()
	if m.is_empty() or str(m.get("id", "")) != str(st().ground_id):
		return {}
	return m

func ground_done() -> bool:
	return int(g.ground.st().done) > int(st().ground0)

func site_name() -> String:
	var st_: Dictionary = g.sites.site(str(st().site)) if g.get("sites") != null else {}
	if st_.is_empty():
		return ""
	return "%s on %s" % [str(st_.name), g.sites.body_name(st_)]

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

## Point the autopilot at the landing zone once you are at the site's
## planet (from another planet the route starts in Contracts).
func route_landing():
	var s := st()
	if bool(s.routed) or str(s.site) == "":
		return
	var st_: Dictionary = g.sites.site(str(s.site))
	if st_.is_empty() or int(g.sites.planet_of(st_)) != int(g.S.current):
		return
	s.routed = true
	g.set_waypoint(g.landing.corridor(str(st_.body)))

## Point the autopilot at your base's space door once you are home.
func route_home():
	var s := st()
	if bool(s.routed):
		return
	var pd := pad()
	if pd == Vector2.INF:
		return
	s.routed = true
	g.set_waypoint(pd)

## The kill step's waypoint rides on the drone. The autopilot is engaged
## once, flies you out (cruising the long legs) and hands the stick back in
## gun range; after that the marker follows silently, so thrusting is never
## overridden and the "waypoint set" note doesn't repeat.
func follow_drone():
	var s := st()
	var o := contract()
	if o.is_empty():
		return
	var t: Dictionary = g.jobs.target(o)
	if t.is_empty() or int(t.get("planet", -1)) != int(g.S.current):
		return
	var p: Vector2 = t.p
	if not bool(s.routed):
		s.routed = true
		g.set_waypoint(p)
	elif g.waypoint != null:
		g.waypoint = p
	if not bool(s.handed) and (g.S.player as Vector2).distance_to(p) < ENGAGE_D:
		s.handed = true
		g.ship.autopilot = false

## One look at the game; moves the step on when its action is done. Called
## every frame (and by the tests).
func check(dt := 0.0):
	if not active():
		return
	var s := st()
	var k := step()
	if scene() != null:
		seen_inside = true
	match k:
		"base":
			if g.base.chosen():
				set_step("walk")
		"walk":
			if hangar_launching() or deck_launching():
				set_step("launch")
			elif base_deck() and float(scene().player.walk) >= WALK_D:
				set_step("board")
			elif in_hangar():
				set_step("board")
			elif base_launching():
				set_step("launch")
			elif in_base() and float(scene().player.walk) >= WALK_D:
				set_step("lift")
			elif seen_inside and in_space():
				set_step("fly")
			elif in_space() and not g.exchange.enter_base():
				# no base scene to wake up in here: carry on from the launch
				set_step("fly")
		"lift":
			if hangar_launching():
				set_step("launch")
			elif in_hangar():
				set_step("board")
			elif base_launching():
				set_step("launch")
			elif seen_inside and in_space():
				set_step("fly")
		"board":
			var n = scene()
			if (in_hangar() and (bool(n.player.seated) or float(n.launch) >= 0.0)) or deck_launching():
				set_step("launch")
			elif seen_inside and in_space():
				set_step("fly")
		"launch":
			if seen_inside and in_space():
				set_step("fly")
		"fly":
			if in_space():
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
					set_step("contract")
		"contract":
			var o := contract()
			if not o.is_empty():
				s.contract = int(o.id)
				s.pay = float(o.reward.credits)
				s.rung0 = g.ladder.done(0)
				set_step("kill")
		"kill":
			if g.ladder.done(0) > int(s.rung0):
				set_step("land")
			elif contract().is_empty():
				set_step("contract")        # abandoned or failed: post it again
			else:
				track_t -= dt
				if track_t <= 0.0 and in_space():
					track_t = 0.5
					follow_drone()
		"land":
			if ground_done():
				set_step("dock")
			elif g.landing.landed():
				set_step("ground")
			elif ground_job().is_empty():
				set_step("land")            # abandoned: post it again
			else:
				route_landing()             # arrived from another planet
		"ground":
			if ground_done():
				set_step("dock")
			elif ground_job().is_empty() and not on_foot():
				set_step("land")            # abandoned, or lost: post it again
		"dock":
			if scene() != null:
				set_step("careers")
			else:
				route_home()                # back from another planet
		"careers":
			var board_open: bool = (g.wristlink != null and g.wristlink.is_open()) or (g.ui.win.visible and str(g.ui.tab) == "c_combat")
			if board_open:
				finish()

func _process(dt: float):
	if g == null or g.S.is_empty() or card == null:
		return
	skip_arm = maxf(0.0, skip_arm - dt)
	if skip_arm <= 0.0 and skip_btn.text != "Skip tutorial":
		skip_btn.text = "Skip tutorial"
	check(dt)
	if step() == "base" and not g.smoke and not g.base.chosen():
		# the chooser closed without a pick (Esc): bring it back
		var title_up: bool = g.ui.front != null and g.ui.front.title_active()
		chooser_t = chooser_t + dt if not g.ui.modal.visible and not title_up else 0.0
		if chooser_t > 0.6:
			chooser_t = 0.0
			g.ui.choose_base()
	refresh_card()
	marker.queue_redraw()

## Dev flag --guided <step>: a new game at the default base, jumped to
## "land" (in space after the drone), "ground" (on foot at the site) or
## "careers" (back in your base).
func dev_jump(k: String):
	if g.ui.modal.visible:
		g.ui.modal.hide()
	if not g.base.chosen():
		g.base.choose(DEFAULT_BASE)
	st().pay = float(g.ladder.rung_pay(0, 3.0)) if g.ladder.has_method("rung_pay") else 0.0
	match k:
		"land", "ground":
			set_step("land")
			if k == "ground" and str(st().site) != "":
				g.S.credits = maxf(float(g.S.credits), 2000.0)
				var key_ := str(st().site)
				g.S.current = g.sites.planet_of(g.sites.site(key_))
				g.landing.touchdown(key_, g.landing.assign_pad(key_))
		"careers":
			post_ground()
			set_step("careers")
			g.exchange.enter_base()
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
	var hd := "GUIDED START  %d / %d" % [int(STAGE.get(step(), 1)), STAGES]
	var s := st()
	var ukey := use_key_flight()
	match step():
		"walk":
			if base_deck():
				return [hd, "Welcome home. Walk with %s." % move_keys(), "You wake up in your base's hangar gallery, at the foot of your ship's ramp."]
			return [hd, "Welcome home. Walk with %s." % move_keys(), "You wake up in your ship's bay at your new base. Your ship waits in the hangar below." if base_bay() else "You wake up in the command hub of your new base."]
		"lift":
			if base_bay():
				return [hd, "Take the lift in your ship's bay (%s) down to your hangar." % use_key(),
					"Or use the bay console (%s) to ride down seated, straight into the launch. The lift is marked." % use_key()]
			return [hd, "Walk to the lift and press %s to ride down to your ship." % use_key(), "The lift is marked on the floor."]
		"board":
			var hs = scene()
			if hs != null and "ship" in hs and hs.ship != null:
				return [hd, "Walk up your ship's ramp and press %s at the pilot seat." % use_key(), "Up the stern ramp, then forward to the bridge. The seat is marked."]
			return [hd, "Walk to your ship and press %s to board." % use_key(), "Your ship waits in its bay."]
		"launch":
			var ls = scene()
			if base_deck():
				if float(ls.launch) >= 0.0:
					return [hd, "Launching…", "The roof over your bay irises open and your ship lifts out."]
				return [hd, "At the helm, %s to launch." % launch_key(), "The roof over your bay opens. %s stands you up again." % use_key()]
			if ls != null and "launch" in ls and float(ls.launch) >= 0.0:
				return [hd, "Launching…", "Klaxon and beacons, the space door's slats lift, and you fly out through the shield."]
			return [hd, "At the helm, %s to launch." % launch_key(), "The hangar's space door opens ahead of you. %s stands you up again." % use_key()]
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
		"contract":
			return [hd, "Take your first combat contract: open Contracts (%s) and accept the Drone sweep." % key("win_contracts", "J"),
				"Kepler Mining Authority pays %s CR for one pirate drone. It's an Easy job, a fair fight for your starter ship. Every other flight command is on the pilot console (%s)." % [g.fmt(offer_pay()), console_key()]]
		"kill":
			var o := contract()
			var wt: String = g.jobs.where_text(o) if not o.is_empty() else ""
			var fire := "tap FIRE" if g.touch else "hold %s (or the left mouse button)" % key("mine", "SPACE")
			if g.ship.autopilot and not bool(s.handed):
				return [hd, "Destroy the pirate drone. The autopilot is taking you there and hands you the stick in gun range.",
					(("Target " + wt + ".  ·  ") if wt != "" else "") + "Thrust to fly yourself; %s resumes the autopilot." % ukey]
			return [hd, "Destroy the pirate drone: %s when it is in range." % fire,
				"Your guns lock onto the nearest hostile. %s fires your ship's special ability; keep moving so its shots miss." % key("ability_1", "1")]
		"land":
			var sn := site_name()
			var m := ground_job()
			var pay := ("  ·  Pays %s CR" % g.fmt(float(m.reward))) if not m.is_empty() else ""
			var st_: Dictionary = g.sites.site(str(s.site))
			if not st_.is_empty() and int(g.sites.planet_of(st_)) != int(g.S.current):
				return [hd, "Now a fight on the ground. Travel to %s, then land at %s." % [str(g.db.planets[int(g.sites.planet_of(st_))].name), sn],
					"Open Contracts (%s), select the job and press ROUTE to lightspeed there.%s" % [key("win_contracts", "J"), pay]]
			return [hd, "Now a fight on the ground. Fly into the marked landing zone and press %s to land at %s." % [ukey, sn],
				"The autopilot is heading there, or press Land. On the final approach %s auto-lands.%s" % [ukey, pay]]
		"ground":
			var m := ground_job()
			var foe := str(g.ground.FOES.get(str(m.get("foe", "bandit")), g.ground.FOES.bandit).name).to_lower() if not m.is_empty() else "hostiles"
			if not on_foot():
				if str(s.site) == "":
					return [hd, "Now a fight on foot. Fly to the marked derelict and slow right down beside it to board.", "%s have taken it over. Your contract pays %s CR." % [foe.capitalize(), g.fmt(float(s.ground_pay))]]
				return [hd, "Land at %s to finish the job." % site_name(), "Fly into the planet's landing zone (the dashed ring) and press %s." % ukey]
			var fire := "Tap FIRE to shoot." if g.touch else "Click (or %s) to fire." % key("fire", "F")
			var goal := "Clear out the %s, then press %s at your ship to take off." % [foe, use_key()]
			if str(m.get("type", "")) == "rescue":
				goal = "Rescue the survivors: fight through the %s, press %s to help them up and lead them back to your ship." % [foe, use_key()]
			return [hd, goal, "%s Cover halves the damage you take. %s rolls, %s is a health shot, %s reloads. %s opens the area map. Pays %s CR." % [fire, key("roll", "SPACE"), key("medpen", "Q"), key("reload", "R"), key("win_map", "M"), g.fmt(float(s.ground_pay))]]
		"dock":
			var bw: int = g.base.base_wi()
			if int(g.S.current) != bw:
				return [hd, "Head home to %s and land at your base." % str(g.db.planets[bw].name),
					"Lightspeed there from the Map's System tab (%s). At home, press %s in your base's docking lane." % [key("win_map", "M"), ukey]]
			var far := ""
			if g.get("lightspeed") != null and InputMap.has_action("lightspeed"):
				far = " Far out? %s hops you most of the way." % key("lightspeed", "B")
			return [hd, "Fly home and press %s in your base's docking lane to land in your hangar." % ukey,
				"The autopilot is heading for the space door; thrust to fly yourself, %s resumes it.%s" % [ukey, far]]
		"careers":
			var paid := float(s.pay) + float(s.ground_pay)
			var lines: Array = []
			for c in CAREERS:
				lines.append("%s: %s" % [c[1], str(c[2]) % key("ping", "C") if str(c[2]).contains("%s") else str(c[2])])
			return ["TRAINING COMPLETE", "Two contracts paid: +%s CR. From here, contracts are how you get on: every faction posts work on the board." % g.fmt(paid),
				"The factions you work for grow stronger and take ground; the ones you work against weaken. Your standing opens better work." +
				"\n" + "\n".join(lines) + "\nJobs run from Easy to Elite: core space posts the easy work, harder tiers wait further out." +
				"\nPick your first faction contract in Contracts (%s)." % key("win_contracts", "J")]
	return [hd, "", ""]

func offer_pay() -> float:
	for list in [g.S.contracts.active, g.S.contracts.offers]:
		for o in list:
			if str(o.get("kind", "")) == "combat" and int(o.get("rung", -1)) == 0:
				return float(o.reward.credits)
	return 0.0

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

## The card's own button: take the contract, head for the landing site, or
## (on the careers card) keep fighting.
func _act():
	match step():
		"contract":
			if g.jobs.offer_first_combat(true).is_empty():
				g.notify("Your mission list is full: finish or drop a mission first", Color("#ff5468"))
		"land":
			if str(st().site) != "":
				g.landing.choose(str(st().site))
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
		"contract":
			return "Take contract"
		"land":
			var st_: Dictionary = g.sites.site(str(st().site)) if g.get("sites") != null else {}
			if not st_.is_empty() and int(g.sites.planet_of(st_)) == int(g.S.current):
				return "Land"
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

## Where the on-foot marker goes (room space), and its label.
func marker_target() -> Array:
	var n = scene()
	if n == null or g.exchange.busy():
		return []
	match step():
		"walk", "lift":
			if in_base() and step() == "lift":
				if base_bay():
					var bs = n.lift_station()
					if bs != null:
						return [bs.p, "LIFT"]
				for s in n.stations:
					if str(s.kind) == "lift":
						return [s.p, "LIFT"]
		"board":
			if base_deck() and float(n.launch) < 0.0 and not bool(n.player.seated):
				return [n.ship.seat_p, "PILOT SEAT"]
			if in_hangar() and float(n.launch) < 0.0 and not bool(n.player.seated):
				if n.ship != null:
					return [n.ship.seat_p, "PILOT SEAT"]
				return [n.board_p(), "YOUR SHIP"]
	return []

class Marker extends Control:
	var gs
	func _init(owner_):
		gs = owner_
	func _draw():
		if not gs.card.visible:
			return
		var mt: Array = gs.marker_target()
		if mt.is_empty():
			return
		var n = gs.scene()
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
