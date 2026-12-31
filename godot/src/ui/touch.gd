extends Control
## Landscape touch controls. One control tracks every finger itself, because
## Godot only turns the first finger into mouse input: you can steer with one
## thumb while holding FIRE or BOOST with the other.
##
## Left half:   floating analogue stick (appears where the thumb lands).
## Right side:  the trigger in the corner with the rest round it, only what you
##              can use now: a hostile close by (fighting()) brings missiles
##              and flares out in place of SCAN and UNLOAD. Drag off FIRE to
##              aim by hand; held still, the guns pick their own target.
## Gold bar:    the interact key (src/flight/interact.gd), when there is
##              something to dock at, land on or board.
## Top right:   pause, Wristlink, pilot console; a tap on the radar is the map.
## Free area:   tap to set a waypoint, pinch with two fingers to zoom.
## touch_pad.gd draws the buttons and knows their places.
##
## On foot (#98) a second layout takes over, on its own layer (Foot, below):
## the same places, with USE in the corner. In a fight FIRE takes the corner
## and the right half aims (and fires once the drag passes FIRE_AT), as does a
## drag off FIRE; aim assist picks the nearest guard you can see. AIM is
## tapped on and off; with paired blades out it is BLOCK, and held. A pinch on open floor zooms the camera.
## The space HUD's gauges move for all this: hud.gd _touch_gauges(),
## suit_hud.gd _touch_layout(), foot_map.gd.

var g
var fingers := {}          # index -> {kind, id, start, pos, t}
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
var stick_finger := -1
var aim_vec := Vector2.ZERO  # how far the trigger thumb is dragged off FIRE
var pinch_dist := 0.0
var foot                   # the on-foot layout (Foot), on its own layer
var foot_layer: CanvasLayer

const Pad := preload("res://src/ui/touch_pad.gd")
const Style := preload("res://src/ui/ui_style.gd")
const STICK_R := 54.0
const AIM_R := 60.0          # how far a drag off FIRE reaches
const AIM_AT := 0.3          # and how much of that starts aiming by hand
const DEAD := 0.14
const NEAR := 900.0          # a hostile this close brings the weapons out

func _init(game):
	g = game
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# on-foot scenes hide the space UI (this control's layer), so the foot
	# layout lives on a layer of its own over the scene stage (60) and the
	# Wristlink (66)
	foot_layer = CanvasLayer.new()
	foot_layer.name = "FootTouch"
	foot_layer.layer = 67
	foot = Foot.new(game, self)
	foot_layer.add_child(foot)

func _ready():
	# a sibling of the space UI under the game node (the UI hides on foot)
	if foot_layer.get_parent() == null:
		if g.is_inside_tree():
			g.add_child(foot_layer)
		else:
			g.add_child.call_deferred(foot_layer)

## The buttons for this moment (touch_pad.gd): the trigger in the corner, what
## goes with it round it, and only what you can use right now.
func buttons() -> Array:
	var fight := fighting()
	var list: Array = []
	var trig := {"id": "mine", "label": "MINE", "icon": "pick", "hold": true}
	if not g.life.target.is_empty() or g.gentle.hunting():
		trig.label = "HUNT"        # an animal in your sights (space_life.gd)
		trig.icon = "combat"
	elif fight or not g.ship.can_mine():
		trig.label = "FIRE"
		trig.icon = "combat"
	if g.ship.can_mine() or g.first_ship.has("guns"):
		Pad.trigger(list, trig, size)
	Pad.place(list, {"id": "boost", "label": "BOOST", "icon": "boost", "hold": true}, size, 0)
	var ab: Array = g.abilities.hud_slots() if g.get("abilities") != null else []
	for i in range(ab.size()):
		var a: Dictionary = ab[i]
		if not a.built:
			continue
		var k: String = g.abilities.given() if i >= g.abilities.slots().size() else str(g.abilities.slots()[i])
		var b := {"id": "ability_%d" % (i + 1), "label": str(a.short), "icon": ICONS.get(k, "bolt"), "col": a.col, "cd": a.cd, "secs": a.secs, "dim": a.low}
		Pad.place(list, b, size, [1, 2, 6, 7][i])
	if fight:
		Pad.place(list, {"id": "missile", "label": "MISSILE", "icon": "missile", "count": int(g.pilot.st().missiles), "dim": int(g.pilot.st().missiles) <= 0}, size, 3)
		Pad.place(list, {"id": "flares", "label": "FLARES", "icon": "flare", "count": int(g.pilot.st().flares), "dim": int(g.pilot.st().flares) <= 0}, size, 4)
		Pad.place(list, {"id": "ship_roll", "label": "ROLL", "icon": "roll", "cd": g.sroll.wait(), "dim": float(g.S.energy) < float(g.sroll.row().cost)}, size, 5)
	else:
		if g.first_ship.has("scan"):
			Pad.place(list, {"id": "ping", "label": "SCAN", "icon": "scan"}, size, 3)
		var load: int = g.total(g.S.cargo)
		if load > 0:
			Pad.place(list, {"id": "unload", "label": "UNLOAD", "icon": "crate", "hold": true}, size, 4)
		if not g.ults.ready() and load >= int(g.ship.st.cap) * 0.9:
			Pad.place(list, {"id": "home", "label": "HOME", "icon": "home"}, size, 5)
	if g.get("ults") != null and g.ults.ready():
		Pad.place(list, {"id": "ult", "label": "ULT", "icon": "burst", "col": Style.WARN, "lit": true}, size, 8)
	# the interact key, only while there is something to dock at, land on or
	# board (src/flight/interact.gd)
	var it: Dictionary = g.interact.current() if g.get("interact") != null else {}
	if not it.is_empty():
		list.append(Pad.use_bar(size, str(it.get("short", "USE"))))
	list.append_array(Pad.top_row([["menu", "menu"], ["cmd", "wrist"], ["quick", "ship"]], g.ui.minimap_left() - 12.0))
	return list

## Voxel icons for the ship abilities (abilities.gd DEFS).
const ICONS := {"arc_wave": "bolt", "emp_burst": "power", "lance_shot": "overlay", "siege_shot": "burst", "swarm_rockets": "missile",
	"plasma_torpedo": "missile", "gravity_well": "galaxy", "thermal_lance": "boost", "ion_net": "module", "shield_ram": "shield",
	"hunter_drones": "drone", "nova_burst": "burst", "broadside": "gun", "overdrive": "mag", "mine_trail": "mine", "seismic_pulse": "ore",
	"shield_overcharge": "shield", "repair_drones": "craft", "flak_screen": "flare", "vector_dash": "dash", "cloak": "ghost",
	"decoy_holo": "fleet", "grav_hook": "salvage", "drone_wing": "drone", "target_painter": "combat", "chorus": "shield"}

var fight_t := -9.0
var fight_was := false

## A hostile ship close by, or your guns on one: the weapons come out.
func fighting() -> bool:
	if absf(float(g.time) - fight_t) > 0.25:
		fight_t = float(g.time)
		fight_was = int(g.dogfight.target_id) >= 0 or not g.abilities.foes(NEAR).is_empty()
	return fight_was

func hit(pos: Vector2) -> Dictionary:
	return Pad.hit(buttons(), pos)

func active() -> bool:
	return visible and is_visible_in_tree() and not g.ui.win.visible and not g.ui.blocking() and not g.controls.on_foot()

func _input(e):
	if not active():
		if not fingers.is_empty():
			release_all()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			press(e.index, e.position)
		else:
			lift(e.index, e.position)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		drag(e.index, e.position)
		get_viewport().set_input_as_handled()

func press(i: int, pos: Vector2):
	var b := hit(pos)
	if not b.is_empty():
		fingers[i] = {"kind": "button", "id": b.id, "start": pos, "pos": pos, "t": g.time}
		if b.get("hold", false):
			Input.action_press(b.id)
		else:
			tap(b.id)
		g.audio.play("tick", Vector2.ZERO, -8.0)
	elif pos.x < size.x * 0.45 and stick_finger < 0 and not on_minimap(pos):
		fingers[i] = {"kind": "stick", "start": pos, "pos": pos, "t": g.time}
		stick_finger = i
		stick_origin = pos
		stick_vec = Vector2.ZERO
	else:
		fingers[i] = {"kind": "free", "start": pos, "pos": pos, "t": g.time}
		pinch_dist = 0.0
	queue_redraw()

func drag(i: int, pos: Vector2):
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	f.pos = pos
	if f.kind == "stick":
		var d: Vector2 = (pos - stick_origin) / STICK_R
		if d.length() > 1.0:
			# the base follows a thumb that slides past the rim
			stick_origin = pos - d.normalized() * STICK_R
			d = d.normalized()
		stick_vec = d
		apply_stick()
	elif f.kind == "button" and str(f.id) == "mine":
		var d: Vector2 = (pos - (f.start as Vector2)) / AIM_R
		aim_vec = d.limit_length(1.0) if d.length() > AIM_AT or aim_vec != Vector2.ZERO else Vector2.ZERO
		apply_aim()
	elif f.kind == "free":
		var free := free_fingers()
		if free.size() >= 2:
			var dist: float = free[0].pos.distance_to(free[1].pos)
			if pinch_dist > 0.0:
				g.zoom_target = clampf(g.zoom_target * dist / pinch_dist, g.ZOOM_OUT_MAX, 2.4)
			pinch_dist = dist
	queue_redraw()

func lift(i: int, pos: Vector2):
	if not fingers.has(i):
		return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	match str(f.kind):
		"button":
			if Input.is_action_pressed(str(f.id)) and InputMap.has_action(str(f.id)):
				Input.action_release(str(f.id))
			if str(f.id) == "mine":
				aim_vec = Vector2.ZERO
				apply_aim()
		"stick":
			stick_finger = -1
			stick_vec = Vector2.ZERO
			apply_stick()
		"free":
			# a short, still tap in open space sets a waypoint
			var quick: bool = g.time - float(f.t) < 0.35 and pos.distance_to(f.start) < 14.0
			if quick and on_minimap(pos):
				g.ui.toggle("win_map")
				g.audio.play("tick", Vector2.ZERO, -8.0)
			elif quick and free_fingers().is_empty() and pinch_dist == 0.0:
				g.set_waypoint(g.to_local(g.get_canvas_transform().affine_inverse() * pos), true)
			if free_fingers().size() < 2:
				pinch_dist = 0.0
	queue_redraw()

func free_fingers() -> Array:
	var out: Array = []
	for k in fingers:
		if fingers[k].kind == "free":
			out.append(fingers[k])
	return out

func on_minimap(pos: Vector2) -> bool:
	var m: Control = g.ui.minimap
	return Rect2(m.global_position, m.size * g.ui.ui_scale).has_point(pos)

func apply_stick():
	var v := stick_vec if stick_vec.length() > DEAD else Vector2.ZERO
	# rescale so the dead zone does not eat the start of the throw
	if v != Vector2.ZERO:
		v = v.normalized() * inverse_lerp(DEAD, 1.0, v.length())
	set_strength("move_right", maxf(v.x, 0.0))
	set_strength("move_left", maxf(-v.x, 0.0))
	set_strength("move_down", maxf(v.y, 0.0))
	set_strength("move_up", maxf(-v.y, 0.0))

## A drag off FIRE is the aim stick (controls.flight_aim_point()).
func apply_aim():
	set_strength("aim_right", maxf(aim_vec.x, 0.0))
	set_strength("aim_left", maxf(-aim_vec.x, 0.0))
	set_strength("aim_down", maxf(aim_vec.y, 0.0))
	set_strength("aim_up", maxf(-aim_vec.y, 0.0))

func set_strength(a: String, s: float):
	if s > 0.0:
		Input.action_press(a, s)
	else:
		Input.action_release(a)

func release_all():
	for i in fingers:
		var f: Dictionary = fingers[i]
		if f.kind == "button" and InputMap.has_action(str(f.id)):
			Input.action_release(str(f.id))
	fingers.clear()
	stick_finger = -1
	stick_vec = Vector2.ZERO
	apply_stick()
	aim_vec = Vector2.ZERO
	apply_aim()
	pinch_dist = 0.0
	queue_redraw()

func tap(id: String):
	match id:
		"home": g.return_home()
		"missile": g.pilot.fire_missile()
		"flares": g.pilot.drop_flares()
		"ship_roll": g.sroll.press()
		"ping": g.explore.ping()
		"ult": g.ults.use()
		"cmd": open_wristlink()
		"map": g.ui.toggle("win_map")
		"menu": g.ui.escape()
		"ability_1", "ability_2", "ability_3", "ability_4": g.abilities.use(int(id.get_slice("_", 1)) - 1)
		"quick": g.controls.open_quick()
		"use": g.interact.use()

## Open the Wristlink, at an app when the hub has one (the v0.28 hub's
## open_app), otherwise today's board, map or records.
func open_wristlink(app := ""):
	var wl = g.get("wristlink")
	if wl == null:
		return
	if wl.has_method("open_app") and app != "" and app != "more":
		wl.open_app(app)
		return
	match app:
		"contracts":
			wl.open("legal")
		"map":
			wl.open_map()
		"records":
			wl.open_records("codex")
		_:
			wl.toggle()

## On-foot fire: the touch FIRE button (or an aim drag) on touch, the fire
## action otherwise. On touch the first finger also reads as the left mouse
## button (bound to fire), so scenes ask here instead of the Input map.
func fire_held() -> bool:
	if g.touch:
		return foot != null and foot.fire_down
	return Input.is_action_pressed("fire")

func is_held(id: String) -> bool:
	for k in fingers:
		if fingers[k].kind == "button" and fingers[k].id == id:
			return true
	return false

func _process(_dt):
	if visible:
		queue_redraw()

func _draw():
	if not active():
		return
	var font: Font = g.ui.ui_bold
	# stick: a ghost where it rests, live where the thumb is
	Pad.stick(self, stick_origin if stick_finger >= 0 else Vector2(96, size.y - 92), stick_vec, STICK_R, stick_finger >= 0)
	for b in buttons():
		if b.id == "mine":
			b["ring"] = clampf(g.ship.fire_time / 0.25, 0.0, 1.0) if g.ship.firing else 0.0
			if aim_vec != Vector2.ZERO:
				Pad.aim(self, b, aim_vec)
		Pad.draw(self, font, b, is_held(b.id), float(g.time))


# ------------------------------------------------------------- on foot

## The on-foot touch layout (#98 decision 10).
class Foot extends Control:
	const Style := preload("res://src/ui/ui_style.gd")
	const STICK_R := 54.0
	const AIM_R := 44.0
	const DEAD := 0.14
	const FIRE_AT := 0.55        # an aim drag this far out also fires
	const ASSIST_CONE := 0.28    # rad: aim snaps to a guard this close to the drag
	const ASSIST_PULL := 0.7     # how far the snap turns your aim (0..1)
	const EMULATED := -1         # InputEvent.DEVICE_ID_EMULATION (touch as mouse)
	const SiteOffer := preload("res://src/stations/site_offer.gd")
	const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
	## The buttons' own names for the actions they send.
	const WORDS := {"interact": "USE", "reload": "RELOAD", "roll": "SLIDE", "medpen": "HEAL", "grenade": "GRENADE",
		"melee": "STRIKE", "gun_next": "SWAP", "ads": "AIM", "stim": "STIM", "eat": "EAT", "shield_cell": "CELL", "offer_keep": "KEEP TO THE JOB", "offer_take": "TAKE IT"}

	var g
	var host
	var fingers := {}          # index -> {kind, id, start, pos, t}
	var stick_finger := -1
	var stick_origin := Vector2.ZERO
	var stick_vec := Vector2.ZERO
	var aim_finger := -1
	var pinch_d := 0.0           # finger gap of a two-finger pinch on open floor
	var aim_origin := Vector2.ZERO
	var aim_vec := Vector2.ZERO
	var aiming := false         # AIM is switched on
	var fire_down := false      # read by the scenes through host.fire_held()
	var target = null           # the guard aim assist is on (dictionary) or null
	var was_active := false
	var showed_pause := false   # we lit the (hidden) space UI layer for the pause card
	var hid: Array = []         # space HUD parts hidden meanwhile

	func _init(game, h):
		g = game
		host = h
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_priority = 10    # after the Wristlink, so its chip stays hidden

	## The scene you're walking in, or null.
	func scene():
		if g.get("scenes") != null and g.scenes.in_mode():
			return g.scenes.room()
		if g.get("exchange") != null and g.exchange.node != null:
			return g.exchange.node
		return null

	## In a fight: derelict combat, the shooting course included.
	func combat() -> bool:
		var r = scene()
		if r == null:
			return false
		if "enemies" in r and "player" in r and r.has_method("shoot_at"):
			return r.get("dead") != true and r.get("leaving") != true and not chamber()
		return false

	func active() -> bool:
		if not g.touch or g.S.is_empty() or g.get("scenes") == null or g.ui == null:
			return false
		if not g.controls.on_foot() or g.scenes.busy():
			return false
		if g.ui.blocking():
			return false
		var r = scene()
		if r == null or r.get("leaving") == true or r.get("dead") == true:
			return false
		if g.controls.active_surface() != null:
			return false    # a kiosk, the Wristlink, a map or the pause menu is up
		var wl = g.get("wristlink")
		if wl != null and wl.is_open():
			return false
		return true

	## A Beam Relay chamber (stations/site_beam.gd): no fight, cubes to turn.
	func chamber() -> bool:
		var r = scene()
		return r != null and r.get("beam_st") is Dictionary and not r.beam_st.is_empty()

	## What the button for an action says, for prompts.
	func word(action: String) -> String:
		if action == "reload" and chamber():
			return "TURN"
		return str(WORDS.get(action, ""))

	## The buttons for this moment, as in flight (touch_pad.gd).
	func buttons() -> Array:
		var list: Array = []
		var r = scene()
		var near: bool = r != null and r.get("near") != null
		var shop: bool = r != null and r.has_method("shop_here") and not r.shop_here().is_empty()
		var shop_b := {"id": "shop", "label": "BASE" if shop and r.has_method("shop_word") else "SHOP", "icon": "home" if shop and r.has_method("shop_word") else "exchange", "col": Style.GOLD}
		if combat():
			var gd: Dictionary = g.personal.gun()
			Pad.trigger(list, {"id": "fire", "label": "FIRE", "tex": Style.gun_view(g, gd), "hold": true}, size)
			Pad.place(list, {"id": "roll", "label": "SLIDE", "icon": "slide"}, size, 0)
			Pad.place(list, {"id": "reload", "label": "RELOAD", "icon": "mag"}, size, 1)
			Pad.place(list, {"id": "grenade", "label": "GRENADE", "icon": "grenade", "col": Style.GOOD, "count": r.grenades() if r.has_method("grenades") else 0}, size, 2)
			var pens := int(g.personal.st().medpens)
			Pad.place(list, {"id": "medpen", "label": "HEAL", "icon": "medpen", "col": Style.GOOD, "count": pens, "dim": pens <= 0}, size, 3)
			Pad.place(list, {"id": "melee", "label": "STRIKE", "icon": "fist"}, size, 4)
			var guns: Array = g.personal.st().guns
			if guns.size() > 1:
				Pad.place(list, {"id": "gun", "label": "SWAP", "tex": Style.gun_view(g, guns[(int(g.personal.st().gun) + 1) % guns.size()])}, size, 7)
			var bo = g.boosts
			if r.get("wits") != null and r.wits.sneaking():
				Pad.place(list, {"id": "lure", "label": "LURE", "icon": "grenade", "col": Style.CYAN}, size, 6)
			elif bo.count("cell") > 0 and float(r.player.get("shield", 0.0)) < g.personal.max_shield():
				Pad.place(list, {"id": "shield_cell", "label": "CELL", "icon": "shield", "col": Style.CYAN, "count": bo.count("cell")}, size, 6)
			elif g.needs.strength() < 1.0 and g.gear.count(g.gear.st().pouch) > 0:
				Pad.place(list, {"id": "eat", "label": "EAT", "icon": "food", "count": g.gear.count(g.gear.st().pouch)}, size, 6)
			elif bo.ready_stim() != "" and not bo.active():
				Pad.place(list, {"id": "stim", "label": "STIM", "icon": "canister", "col": Color(str(bo.ITEMS[bo.ready_stim()].col)), "count": bo.doses() if bo.ready_stim() in bo.DRUGS else bo.stims()}, size, 6)
			# AIM is held; paired blades and the great suits block with it, and
			# their special move sits on RELOAD
			for h in r.hud_hints() if r.has_method("hud_hints") else []:
				for b in list:
					if b.id == "reload" and str(h[0]) == g.controls.label("reload"):
						b.label = str(h[1]).get_slice(" ", 0).to_upper()
				if str(h[0]) == g.controls.label("ads"):
					Pad.place(list, {"id": "ads", "label": str(h[1]).get_slice(" ", 0).to_upper(), "icon": "overlay" if str(h[1]) == "Aim" else "shield", "hold": true, "toggle": str(h[1]) == "Aim", "lit": aiming}, size, 5)
			# someone makes you an offer: hold one of the two answers
			if "offer" in r and SiteOffer.is_open(r):
				for k in [["offer_keep", -1.0, Style.ACCENT, "shield"], ["offer_take", 1.0, Style.GOLD, "coin"]]:
					list.append({"id": k[0], "label": WORDS[k[0]], "icon": k[3], "col": k[2], "lit": true, "hold": true, "r": 21.0, "w": 84.0,
						"at": Vector2(size.x * 0.42 + 90.0 * float(k[1]), size.y - 162.0)})
			if near:
				list.append(Pad.use_bar(size, "USE"))
		else:
			Pad.trigger(list, {"id": "use", "label": "USE", "icon": "hand", "col": Style.GOLD, "lit": near, "dim": not near}, size)
			if chamber():
				Pad.place(list, {"id": "reload", "label": "TURN", "icon": "roll", "col": Style.CYAN}, size, 0)
			if r != null and "player" in r and r.player is Dictionary and bool(r.player.get("seated", false)):
				Pad.place(list, {"id": "launch", "label": "LAUNCH", "icon": "ship", "lit": true}, size, 0)
			elif not chamber() and r != null and "skid" in r:
				Pad.place(list, {"id": "roll", "label": "SLIDE", "icon": "slide"}, size, 0)
			if shop:
				Pad.place(list, shop_b, size, 1)
		list.append_array(Pad.top_row([["menu", "menu"], ["wrist", "wrist"], ["map", "map"], ["quick", "gear"]], size.x - 138.0))
		return list

	func hit(pos: Vector2) -> Dictionary:
		return Pad.hit(buttons(), pos)

	func in_stick_zone(pos: Vector2) -> bool:
		return pos.x < size.x * 0.45 and pos.y > size.y * 0.22

	## The small map takes its own taps (foot_map.gd).
	func on_map(pos: Vector2) -> bool:
		var m = g.foot_map.view if g.get("foot_map") != null else null
		return m != null and m.visible and m.get_global_rect().has_point(pos)

	func in_aim_zone(pos: Vector2) -> bool:
		return combat() and pos.x > size.x * 0.5 and pos.y > size.y * 0.18 and not on_map(pos)

	## Whether a press here belongs to the touch layout (so the copy of it
	## the engine sends as a mouse click must not reach the scene or GUI).
	func claims(pos: Vector2) -> bool:
		return not hit(pos).is_empty() or in_stick_zone(pos) or in_aim_zone(pos)

	func _input(e: InputEvent):
		if not active():
			if not fingers.is_empty() or fire_down:
				release_all()
			return
		if e is InputEventScreenTouch:
			var used := false
			if e.pressed:
				used = press(e.index, e.position)
			else:
				used = lift(e.index, e.position)
			if used:
				get_viewport().set_input_as_handled()
		elif e is InputEventScreenDrag:
			if drag(e.index, e.position):
				get_viewport().set_input_as_handled()
		elif e is InputEventMouseButton and e.device == EMULATED and claims(e.position):
			get_viewport().set_input_as_handled()

	func press(i: int, pos: Vector2) -> bool:
		var b := hit(pos)
		if not b.is_empty():
			fingers[i] = {"kind": "button", "id": b.id, "start": pos, "pos": pos, "t": g.time}
			if not b.get("hold", false):
				run(str(b.id))
			elif b.id == "fire":
				step_aim()
			elif b.get("toggle", false):
				fingers[i].id = "ads_toggle"      # stays when the thumb lifts
				aim_down(not aiming)
			else:
				Input.action_press(b.id)
			g.audio.play("tick", Vector2.ZERO, -8.0)
			queue_redraw()
			return true
		if in_stick_zone(pos) and stick_finger < 0:
			fingers[i] = {"kind": "stick", "start": pos, "pos": pos, "t": g.time}
			stick_finger = i
			stick_origin = pos
			stick_vec = Vector2.ZERO
			queue_redraw()
			return true
		if in_aim_zone(pos) and aim_finger < 0:
			fingers[i] = {"kind": "aim", "start": pos, "pos": pos, "t": g.time}
			aim_finger = i
			aim_origin = pos
			aim_vec = Vector2.ZERO
			queue_redraw()
			return true
		# open floor: watched for a pinch, but a single tap still reaches the scene
		fingers[i] = {"kind": "free", "start": pos, "pos": pos, "t": g.time}
		pinch_d = 0.0
		return false

	func free_fingers() -> Array:
		var out: Array = []
		for k in fingers:
			if fingers[k].kind == "free":
				out.append(fingers[k])
		return out

	func drag(i: int, pos: Vector2) -> bool:
		if not fingers.has(i):
			return false
		var f: Dictionary = fingers[i]
		f.pos = pos
		if f.kind == "free":
			var free := free_fingers()
			if free.size() < 2:
				return false
			var dist: float = (free[0].pos as Vector2).distance_to(free[1].pos)
			if pinch_d > 0.0 and dist > 0.0:
				FootZoom.step(dist / pinch_d)
			pinch_d = dist
			return true
		if f.kind == "stick":
			var d: Vector2 = (pos - stick_origin) / STICK_R
			if d.length() > 1.0:
				stick_origin = pos - d.normalized() * STICK_R
				d = d.normalized()
			stick_vec = d
			apply_stick()
		elif f.kind == "aim":
			var d2: Vector2 = (pos - aim_origin) / AIM_R
			if d2.length() > 1.0:
				aim_origin = pos - d2.normalized() * AIM_R
				d2 = d2.normalized()
			aim_vec = d2
			step_aim()
		elif str(f.get("id", "")) == "fire":
			step_aim()
		queue_redraw()
		return true

	func lift(i: int, pos: Vector2) -> bool:
		if not fingers.has(i):
			return false
		var f: Dictionary = fingers[i]
		fingers.erase(i)
		match str(f.kind):
			"free":
				if free_fingers().size() < 2:
					pinch_d = 0.0
				return false
			"stick":
				stick_finger = -1
				stick_vec = Vector2.ZERO
				apply_stick()
			"aim":
				aim_finger = -1
				aim_vec = Vector2.ZERO
				step_aim()
			"button":
				if str(f.id) == "fire":
					step_aim()
				elif InputMap.has_action(str(f.id)):
					Input.action_release(str(f.id))
		queue_redraw()
		return true

	## A tapped button: what the key would do.
	func run(id: String):
		match id:
			"use":
				send("interact")
			"launch":
				send("launch")
			"shop":
				send("shop_terminal")
			"quick":
				g.controls.open_quick()
			"map":
				host.open_wristlink("map")
			"roll", "reload", "medpen", "grenade", "melee", "shield_cell", "stim", "eat":
				send(id)
			"lure":
				if scene() != null and scene().has_method("throw_can"):
					scene().throw_can()
			"gun":
				send("gun_next")
			"wrist":
				host.open_wristlink()
			"menu":
				send("menu")

	## Press and release an input action, as its key would.
	func send(action: String):
		if not InputMap.has_action(action):
			return
		for down in [true, false]:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = down
			ev.strength = 1.0 if down else 0.0
			if g.smoke:
				get_viewport().push_input(ev)
			else:
				get_viewport().push_input.call_deferred(ev)

	func apply_stick():
		var v := stick_vec if stick_vec.length() > DEAD else Vector2.ZERO
		if v != Vector2.ZERO:
			v = v.normalized() * inverse_lerp(DEAD, 1.0, v.length())
		strength("move_right", maxf(v.x, 0.0))
		strength("move_left", maxf(-v.x, 0.0))
		strength("move_down", maxf(v.y, 0.0))
		strength("move_up", maxf(-v.y, 0.0))

	func strength(a: String, v: float):
		if v > 0.0:
			Input.action_press(a, v)
		else:
			Input.action_release(a)

	## Aim and fire from the aim drag or the FIRE button, with aim assist:
	## a drag snaps toward the guard nearest its line (ASSIST_CONE); FIRE
	## with no drag turns to the nearest guard you can see.
	func step_aim():
		var aimv := Vector2.ZERO
		var firing := false
		target = null
		var r = scene()
		var holding_fire := is_held("fire")
		var pull := aim_vec if aim_finger >= 0 else fire_pull()
		if pull.length() > 0.2:
			aimv = pull.normalized()
			var t = assist(r, aimv, ASSIST_CONE)
			if t != null:
				target = t
				aimv = aimv.slerp(((t.p as Vector2) - (r.player.p as Vector2)).normalized(), ASSIST_PULL).normalized()
			firing = pull.length() >= FIRE_AT or holding_fire
		elif holding_fire:
			var t2 = assist(r, Vector2.ZERO, PI)
			if t2 != null:
				target = t2
				aimv = ((t2.p as Vector2) - (r.player.p as Vector2)).normalized()
			firing = true
		strength("aim_right", maxf(aimv.x, 0.0))
		strength("aim_left", maxf(-aimv.x, 0.0))
		strength("aim_down", maxf(aimv.y, 0.0))
		strength("aim_up", maxf(-aimv.y, 0.0))
		fire_down = firing

	## The guard to help aim at: in gun range, in sight, within cone of dir
	## (any direction when dir is zero), nearest the line first, then nearest.
	func assist(r, dir: Vector2, cone: float):
		if r == null or not ("enemies" in r) or not r.has_method("los"):
			return null
		var p: Vector2 = r.player.p
		var reach := 260.0
		if r.has_method("stats"):
			reach = float(r.stats().get("range", reach))
		var best = null
		var best_s := INF
		var gold: Array = r.duel.lures() if "duel" in r else []      # a boss's targets come before the boss
		for q in gold:
			var to: Vector2 = (q.p as Vector2) - p
			var ang := 0.0 if dir == Vector2.ZERO else absf(dir.angle_to(to))
			var sc := to.length() * (1.0 + ang * 3.0)
			if ang <= cone and to.length() <= reach and to.length() > 1.0 and sc < best_s:
				best_s = sc
				best = q
		if best != null:
			return best
		for e in r.enemies:
			if bool(e.get("dead", false)):
				continue
			var to: Vector2 = (e.p as Vector2) - p
			var dist := to.length()
			if dist > reach or dist < 1.0 or not r.los(p, e.p):
				continue
			var ang := 0.0 if dir == Vector2.ZERO else absf(dir.angle_to(to))
			if ang > cone:
				continue
			var sc := dist * (1.0 + ang * 3.0)
			if sc < best_s:
				best_s = sc
				best = e
		return best

	## AIM is tapped on and off, so the thumb is free to fire; a BLOCK is held.
	func aim_down(on: bool):
		aiming = on
		if on:
			Input.action_press("ads")
		else:
			Input.action_release("ads")

	## How far the thumb on FIRE is dragged off it: that aims too.
	func fire_pull() -> Vector2:
		for k in fingers:
			if fingers[k].kind == "button" and str(fingers[k].id) == "fire":
				var d: Vector2 = (fingers[k].pos - fingers[k].start) / AIM_R
				return d.limit_length(1.0) if d.length() > 0.3 else Vector2.ZERO
		return Vector2.ZERO

	func is_held(id: String) -> bool:
		for k in fingers:
			if fingers[k].kind == "button" and fingers[k].id == id:
				return true
		return false

	func release_all():
		for k in fingers:
			if fingers[k].kind == "button" and str(fingers[k].id) != "fire" and InputMap.has_action(str(fingers[k].id)):
				Input.action_release(str(fingers[k].id))
		if aiming:
			aim_down(false)
		fingers.clear()
		stick_finger = -1
		stick_vec = Vector2.ZERO
		aim_finger = -1
		aim_vec = Vector2.ZERO
		apply_stick()
		step_aim()
		fire_down = false
		target = null
		queue_redraw()

	func _process(_dt: float):
		keep_pause_visible()
		var on := active()
		if on != was_active:
			was_active = on
			if not on:
				release_all()
		if on:
			# FIRE and the aim drag follow moving guards every frame
			if aim_finger >= 0 or is_held("fire") or fire_down:
				step_aim()
			if aiming and not buttons().any(func(b): return b.get("toggle", false)):
				aim_down(false)      # blades out, or the fight is over
			# the Wristlink's on-foot chip sits where USE is: the bar opens it
			var wl = g.get("wristlink")
			if wl != null and wl.get("chip") is Control:
				wl.chip.visible = false
			queue_redraw()
		elif not fingers.is_empty():
			release_all()
		visible = on

	## On foot the scene hides the space UI layer, and the pause card lives
	## on it: light the layer while the pause menu is open (MENU on touch,
	## Esc or Start otherwise), and hide it again after.
	func keep_pause_visible():
		if g.ui == null or g.get("controls") == null or g.S.is_empty():
			return
		var fr = g.ui.front
		var paused: bool = fr != null and ((bool(g.ui.menu) and str(fr.mode) == "pause") or (str(fr.back) == "pause" and g.ui.win.visible))
		if paused and not g.ui.visible and g.controls.on_foot():
			g.ui.visible = true
			showed_pause = true
			hid.clear()
			for c in g.ui.root.get_children():
				if c != g.ui.front and c != g.ui.win and c != g.ui.modal and c is CanvasItem and c.visible:
					hid.append(c)
					c.visible = false
		elif showed_pause and not paused:
			showed_pause = false
			for c in hid:
				if is_instance_valid(c):
					c.visible = true
			hid.clear()
			if g.controls.on_foot():
				g.ui.visible = false

	func _draw():
		if not active():
			return
		var font: Font = g.ui.ui_bold
		Pad.stick(self, stick_origin if stick_finger >= 0 else Vector2(96, size.y - 92), stick_vec, STICK_R, stick_finger >= 0)
		# aim pad (combat): where the right thumb landed
		if aim_finger >= 0:
			Pad.stick(self, aim_origin, aim_vec, AIM_R, true, Style.CYAN)
			draw_arc(aim_origin, AIM_R * FIRE_AT, 0, TAU, 32, Color(Style.BAD, 0.35), 1.0)
		var r = scene()
		for b in buttons():
			if b.id == "fire" and r != null and "player" in r:
				var mag := float(r.stats().get("mag", 1)) if r.has_method("stats") else 1.0
				b["ring"] = clampf(float(r.player.get("ammo", mag)) / maxf(mag, 1.0), 0.0, 1.0)
				b["label"] = str(int(r.player.get("ammo", mag)))
				if aim_finger < 0 and fire_pull() != Vector2.ZERO:
					Pad.aim(self, b, fire_pull())
			Pad.draw(self, font, b, is_held(b.id) or (b.id == "fire" and fire_down), float(g.time))
