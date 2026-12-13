extends CanvasLayer
## Guided start (v0.26, issue #99; rebuilt around combat in v0.47): the
## opening hour of a new game. The game is a career sandbox whose main loop
## is space and ground combat, so the opening teaches a ship fight, a
## landing and an on-foot fight, then points at mining, trade, salvage and
## exploration as other ways to earn.
##
##   base      pick a home base (Kepler Yard, Glacier Drift or Ember Freeport;
##             the chooser in win_menus.gd)
##   walk      you start on foot beside your ship in its bay: walk
##   lift      (v0.28: no lift at home) back to your ship's bay and launch;
##             the old lift, when your ship is too big for every bay
##   board     the old hangar only: walk aboard and take the pilot seat
##   launch    launch out of the bay (or the hangar)
##   fly       thrust, turn and (with an afterburner fitted) boost
##   contract  take the Drone sweep from the combat ladder
##             (g.jobs.offer_first_combat)
##   kill      destroy the pirate drone (the waypoint follows it)
##   land      a ground contract is posted and taken for you at a hostile
##             landing site in your home system (g.ground.tutorial_contract):
##             fly to the descent corridor and land
##   ground    clear the site on foot, walk back to your ship and take off
##             (with no landing site in the system, the same job is a
##             bandit-held derelict in orbit: fly to it to board)
##   dock      fly home and land on your base's pad
##   careers   the pay is in; the card names the other careers (mining,
##             trade, salvage, exploration) with a button into each one's
##             app, plus Keep fighting (the combat ladder)
##   done
##
## Every step moves on when you actually do the thing (check() looks at the
## game, never at a clock). An objective card shows the step everywhere, in
## space and on foot, with a marker on foot and the waypoint in space, and a
## Skip button. The card's key names come from the InputMap, so they follow
## rebinding. Skipping at any point leaves you with a base (Kepler Yard when
## none was picked) and a normal game.
##
## State: S.guided (store). The default is "done", so saves from before the
## guided start never enter it; a new game (or Start fresh) calls start_new().
## Saves from before v0.47 stopped at "debrief" carry on at "careers".

var g
var store_key := "guided"

const STEPS := ["base", "walk", "lift", "board", "launch", "fly", "contract", "kill", "land", "ground", "dock", "careers"]
const ON_FOOT := ["walk", "lift", "board", "launch"]
const WALK_D := 150.0           # world units walked in the base
const FLY_D := 450.0            # world units flown
const TURN_A := PI              # radians turned in flight
const BOOST_T := 0.8            # seconds of afterburner
const DEFAULT_BASE := 0         # base.OPTIONS index picked when you skip
## Landing site kinds the tutorial's ground fight prefers, best first. The
## v0.47 ground playtest: with starter gear (pistol, no armour, two health
## shots) tier-1 bandit clears and rescues are the fair first fights, so
## sites held by bandits come first and the job is always against bandits.
const SITE_KINDS := ["crash", "camp", "ore"]
const TUTORIAL_FOE := "bandit"
## The other careers on the last card: [id, name, one line, page to open].
const CAREERS := [
	["mining", "Mining", "Cut belt rocks with your laser and sell the ore at any station.", "market"],
	["trade", "Trade", "Buy low, sell high. The best margins run through dangerous space.", "trade"],
	["salvage", "Salvage", "Cut parts from derelict hulks and wrecks; rescue calls pay too.", "c_salvage"],
	["explore", "Exploration", "Ping your scanner (%s) for signals, chart new systems, sell the data.", "system"],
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
	return {"step": "done", "contract": -1, "pay": 0.0, "rung0": 0, "flown": 0.0, "turned": 0.0, "boosted": 0.0, "skipped": false,
		"site": "", "ground_id": "", "ground0": 0, "ground_pay": 0.0, "career": ""}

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
	if k == "fly":
		s.flown = 0.0
		s.turned = 0.0
		s.boosted = 0.0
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
		elif int(g.sites.planet_of(g.sites.site(str(s.site)))) == int(g.S.current):
			g.set_waypoint(g.landing.corridor(str(g.sites.site(str(s.site)).body)))
	if k == "dock":
		var pd := pad()
		if pd != Vector2.INF:
			g.set_waypoint(pd)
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
		g.notify("Guided start skipped. Your first fight is waiting: a Drone sweep in the Wristlink's Contracts app (%s)." % key("win_contracts", "J"), Color("#ffd27a"))
	else:
		g.notify("Guided start complete. The Combat ladder in Contracts has your next fights; mining, trade, salvage and exploration pay too.", Color("#8fe07a"))
		g.progress.show_banner("TRAINING COMPLETE", "Fight on up the Combat ladder, or try another career", Color("#8fe07a"), 4)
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
	return {"thrust": float(s.flown) >= FLY_D, "turn": float(s.turned) >= TURN_A, "boost": float(s.boosted) >= BOOST_T or not booster()}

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
			if in_hangar():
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
			if in_hangar():
				set_step("board")
			elif base_launching():
				set_step("launch")
			elif seen_inside and in_space():
				set_step("fly")
		"board":
			var n = scene()
			if in_hangar() and (bool(n.player.seated) or float(n.launch) >= 0.0):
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
				var fd := flight_done()
				if fd.thrust and fd.turn and fd.boost:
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
					track_t = 1.0
					g.jobs.track(contract())
		"land":
			if ground_done():
				set_step("dock")
			elif g.landing.landed():
				set_step("ground")
			elif ground_job().is_empty():
				set_step("land")            # abandoned: post it again
		"ground":
			if ground_done():
				set_step("dock")
			elif ground_job().is_empty() and not on_foot():
				set_step("land")            # abandoned, or lost: post it again
		"dock":
			if scene() != null:
				set_step("careers")
		"careers":
			var board_open: bool = (g.wristlink != null and g.wristlink.is_open()) or (g.ui.win.visible and str(g.ui.tab) == "jobs")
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

## The key bound to an action, for prompts ("" -> fallback).
func key(action: String, fallback := "") -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var kc: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
				if kc != 0:
					return OS.get_keycode_string(kc).to_upper()
	return fallback

func move_keys() -> String:
	return "%s %s %s %s" % [key("move_up", "W"), key("move_left", "A"), key("move_down", "S"), key("move_right", "D")]

## On foot the scenes use E (or Enter) to use things and Space to launch;
## an "interact" / "launch" action takes over when one is bound.
func use_key() -> String:
	return key("interact", "E")

## In flight the same idea is the "use" action (E / A / USE, v0.58).
func use_key_flight() -> String:
	if g.touch:
		return "USE"
	return key("use", "E")

func launch_key() -> String:
	return key("launch", "SPACE")

# ------------------------------------------------------------- objectives

## [heading, objective, detail] for the current step.
func objective() -> Array:
	var n := index()
	var hd := "GUIDED START  %d / %d" % [maxi(1, n), STEPS.size() - 1]
	var s := st()
	match step():
		"walk":
			return [hd, "Welcome home. Walk with %s." % move_keys(), "You wake up beside your ship in your new base." if base_bay() else "You wake up in the command hub of your new base."]
		"lift":
			if base_bay():
				return [hd, "Walk back to your ship's bay console and press %s to launch." % launch_key(), "Or press %s there for the bay console. Your ship is marked." % use_key()]
			return [hd, "Walk to the lift and press %s to ride down to your ship." % use_key(), "The lift is marked on the floor."]
		"board":
			var hs = scene()
			if hs != null and "ship" in hs and hs.ship != null:
				return [hd, "Walk aboard your ship and press %s at the pilot seat." % use_key(), "Up the stern ramp, then forward to the bridge."]
			return [hd, "Walk to your ship and press %s to board." % use_key(), "Your ship waits on its pad."]
		"launch":
			var ls = scene()
			if ls != null and "launch" in ls and float(ls.launch) >= 0.0:
				return [hd, "Launching…", "The bay doors open."]
			return [hd, "Press %s to launch." % launch_key(), "Or %s to stand up again." % use_key()]
		"fly":
			var fd := flight_done()
			var parts: Array = ["Thrust: " + ("done" if fd.thrust else "%d%%" % int(100.0 * float(s.flown) / FLY_D)),
				"Turn: " + ("done" if fd.turn else "%d%%" % int(100.0 * float(s.turned) / TURN_A))]
			if booster():
				parts.append("Boost: " + ("done" if fd.boost else "hold " + key("boost", "SHIFT")))
			var how := "Drag on the left of the screen to fly: the ship turns to follow." if g.touch else "Fly with %s: the ship turns to face where you thrust." % move_keys()
			if booster() and not g.touch:
				how += " Hold %s to boost." % key("boost", "SHIFT")
			return [hd, how, "  ·  ".join(parts)]
		"contract":
			return [hd, "Take your first combat contract: open Contracts (%s) and accept the Drone sweep." % key("win_contracts", "J"),
				"Kepler Mining Authority pays %s CR for one pirate drone." % g.fmt(offer_pay())]
		"kill":
			var o := contract()
			var wt: String = g.jobs.where_text(o) if not o.is_empty() else ""
			var fire := "tap FIRE" if g.touch else "hold %s (or the left mouse button)" % key("mine", "SPACE")
			return [hd, "Destroy the pirate drone: follow the waypoint and %s when it is in range." % fire, ("Target " + wt) if wt != "" else "Your guns fire at the nearest hostile in range."]
		"land":
			var sn := site_name()
			var m := ground_job()
			var pay := ("  ·  Pays %s CR" % g.fmt(float(m.reward))) if not m.is_empty() else ""
			var st_: Dictionary = g.sites.site(str(s.site))
			if not st_.is_empty() and int(g.sites.planet_of(st_)) != int(g.S.current):
				return [hd, "Now a fight on the ground. Travel to %s, then land at %s." % [str(g.db.planets[int(g.sites.planet_of(st_))].name), sn],
					"The route is in Contracts (%s): select the job and press Route.%s" % [key("win_contracts", "J"), pay]]
			return [hd, "Now a fight on the ground. Fly into the marked landing zone and press %s to land at %s." % [use_key_flight(), sn],
				"Or press Land and the autopilot flies you there. On the final approach, %s auto-lands.%s" % [use_key_flight(), pay]]
		"ground":
			var m := ground_job()
			var foe := str(g.ground.FOES.get(str(m.get("foe", "bandit")), g.ground.FOES.bandit).name).to_lower() if not m.is_empty() else "hostiles"
			if not on_foot():
				if str(s.site) == "":
					return [hd, "Now a fight on foot. Fly to the marked derelict and slow down to board it.", "%s have taken it over. Your contract pays %s CR." % [foe.capitalize(), g.fmt(float(s.ground_pay))]]
				return [hd, "Land at %s to finish the job." % site_name(), "Fly into the planet's landing zone (the dashed ring) and press %s." % use_key_flight()]
			var fire := "Tap FIRE to shoot." if g.touch else "Click (or %s) to fire." % key("fire", "F")
			var goal := "Clear out the %s, then press %s at your ship to take off." % [foe, use_key()]
			if str(m.get("type", "")) == "rescue":
				goal = "Rescue the survivors: fight through the %s, press %s to rally them and lead them to your ship." % [foe, use_key()]
			return [hd, goal, "%s Cover halves the damage you take. %s rolls, %s is a health shot, %s reloads. Pays %s CR." % [fire, key("roll", "SPACE"), key("medpen", "Q"), key("reload", "R"), g.fmt(float(s.ground_pay))]]
		"dock":
			return [hd, "Fly home and press %s over your base's landing pad to dock." % use_key_flight(), "The green ring is the pad. %s flies you home." % key("return", "R")]
		"careers":
			var paid := float(s.pay) + float(s.ground_pay)
			var lines: Array = []
			for c in CAREERS:
				lines.append("%s: %s" % [c[1], str(c[2]) % key("ping", "V") if str(c[2]).contains("%s") else str(c[2])])
			return ["TRAINING COMPLETE", "Two contracts paid: +%s CR. Fighting is the main road, but not the only one." % g.fmt(paid),
				"\n".join(lines) + "\nMore fights wait on the Combat ladder in Contracts (%s)." % key("win_contracts", "J")]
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
		cb.tooltip_text = str(c[2]) % key("ping", "V") if str(c[2]).contains("%s") else str(c[2])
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
				g.notify("Your mission list is full: finish or drop a mission first", Color("#ff6b4a"))
		"land":
			if str(st().site) != "":
				g.landing.choose(str(st().site))
		"careers":
			pick_career("combat")
	check()
	g.audio.play("tick", Vector2.ZERO)

## The careers card: open the app that starts that career and finish.
## "combat" opens the Combat ladder on the space board.
func pick_career(id: String):
	st().career = id
	var page := "jobs"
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
			return "Keep fighting"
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
					var bs = n.bay_station()
					if bs != null:
						return [bs.p, "YOUR SHIP"]
				for s in n.stations:
					if str(s.kind) == "lift":
						return [s.p, "LIFT"]
		"board":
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
