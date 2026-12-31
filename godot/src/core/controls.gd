extends Node
## Controls (v0.26, issue #104): every input is a named InputMap action with
## a keyboard/mouse binding and a gamepad binding, both rebindable from
## Settings > Controls and saved in the user settings file (not the game save).
##
## Reached as g.controls. The parts other code uses:
##  * prompt(action) -> "[E]" or "[A]": the key or button for an action on
##    the device used last (keyboard/mouse or pad), in the UI kit's bracket
##    style. label(action) is the same without brackets. Two group names:
##    "move" ([WASD] / [LS]) and "aim" ([Mouse] / [RS]).
##  * fill("{interact} to use") -> "[E] to use": every {action} in a string
##    becomes its prompt.
##  * hit(event, action): true when an input event presses the action
##    (axis-bound actions fire once when the stick or trigger crosses its
##    deadzone, and pad presses only count in the action's context).
##  * move_vector() / aim_vector(): the left and right stick (or keys), with
##    the deadzone and sensitivity from Settings; zero while a pad is driving
##    a menu.
##  * ui_captures(event): true when a pad event belongs to an open menu.
##  * register(id, name, category, context, keys, pad) adds an action.
##
## Bindings are stored as short strings: "k<physical keycode>", "m<mouse
## button>", "b<joypad button>", "a<axis>+" / "a<axis>-" and "c<button>+<button>"
## (two joypad buttons held together). In DEFS a plain
## int means a key (keyboard column) or a joypad button (pad column).
##
## Contexts keep bindings apart where they can never clash: the same pad
## button may do one thing in flight and another on foot. Two actions clash
## (conflicts()) only when their contexts overlap (OVERLAP).
##
## Menus with a pad: while a menu is open (the Wristlink, a modal, the
## pause card or a station panel in the "pad_surface" group) its buttons
## take focus, the d-pad or left stick moves it, A presses, B closes, the
## bumpers change tabs and the right stick scrolls. With a mouse or keyboard
## the buttons go back to not taking focus, so nothing changes for them.

signal device_changed(dev: String)
signal bindings_changed

const SET_KB := "binds"         # settings: keyboard/mouse overrides {action: [spec]}
const SET_PAD := "pad_binds"    # settings: pad overrides {action: [spec]}
const TRIGGER_DZ := 0.35        # deadzone of buttons bound to a trigger or stick
const CAPTURE_GRACE := 0.25     # s: ignore input right after a rebind starts
const NAV_FIRST := 0.32         # s: left stick menu navigation, first repeat
const NAV_REPEAT := 0.11        # s: then every
const AIM_REACH := 260.0        # flight: aim stick points this far ahead
const CHORD_WAIT := 0.12        # s: a bumper waits this long for the other one
const SEAT_HOLD := 0.35         # s: hold thrust this long in the pilot seat to launch

const CATS := ["Movement", "Flight", "Combat on foot", "On foot", "Hangar and decor", "Menus and windows", "Galaxy map", "Photo mode"]

## Which contexts can be live at the same time (for clash warnings).
const OVERLAP := {
	"global": ["global", "flight", "windows", "foot", "combat", "hangar", "shop", "decor", "photo", "map"],
	"flight": ["flight", "windows", "global"],
	"windows": ["windows", "flight", "global", "map"],
	"map": ["map", "windows", "global"],   # the galaxy map window (a pad drives the menu, not the ship)
	"slide": ["slide", "foot", "combat", "hangar", "shop", "global"],      # not while you decorate: a pad's B ends that
	"foot": ["foot", "combat", "hangar", "shop", "decor", "global"],
	"combat": ["combat", "foot", "global"],
	"offer": ["offer", "global"],      # an offer on a job (site_offer.gd): its keys come first while one is up
	"hangar": ["hangar", "foot", "global"],
	"shop": ["shop", "foot", "global"],
	"decor": ["decor", "foot", "global"],
	"photo": ["photo", "global"],     # photo mode (src/core/photo.gd) takes every input while on
}

## [id, name, category, context, keyboard/mouse, pad, via]
## via: {"kb": action or "pointer", "pad": action or "quick"} names what
## covers an action on a device where it has no binding of its own.
const DEFS := [
	["move_up", "Move / thrust up", "Movement", "global", [KEY_W, KEY_UP], ["a1-"], {}],
	["move_down", "Move / thrust down", "Movement", "global", [KEY_S, KEY_DOWN], ["a1+"], {}],
	["move_left", "Move / thrust left", "Movement", "global", [KEY_A, KEY_LEFT], ["a0-"], {}],
	["move_right", "Move / thrust right", "Movement", "global", [KEY_D, KEY_RIGHT], ["a0+"], {}],
	["aim_up", "Aim up", "Movement", "global", [], ["a3-"], {"kb": "pointer"}],
	["aim_down", "Aim down", "Movement", "global", [], ["a3+"], {"kb": "pointer"}],
	["aim_left", "Aim left", "Movement", "global", [], ["a2-"], {"kb": "pointer"}],
	["aim_right", "Aim right", "Movement", "global", [], ["a2+"], {"kb": "pointer"}],

	["mine", "Mine / fire (auto-target)", "Flight", "flight", [KEY_SPACE], ["a5+"], {}],
	["fire_pointer", "Fire at the pointer / aim stick", "Flight", "flight", ["m1"], [], {"pad": "aim"}],
	["boost", "Afterburner", "Flight", "flight", [KEY_SHIFT], ["a4+"], {}],
	# v0.58: one interact key in flight (src/flight/interact.gd): dock,
	# land, board, land aboard your capital, send drones, resume autopilot,
	# walk the ship. E / A, the same as "interact" on foot.
	["cruise", "Cruise (hold: fast travel at 5x speed)", "Flight", "flight", [KEY_CTRL], [JOY_BUTTON_LEFT_STICK], {}],
	["lightspeed", "Lightspeed hop (waypoint, else the far marker ahead; again cancels)", "Flight", "flight", [KEY_B], [], {"pad": "quick"}],
	["nav", "Course to the tracked mission (resumes a paused course; again clears it)", "Flight", "flight", [KEY_N], [JOY_BUTTON_Y], {}],
	["use", "Interact: dock, land, board (flight)", "Flight", "flight", [KEY_E], [JOY_BUTTON_A], {}],
	["ship_roll", "Roll the way you steer (or tap a direction twice)", "Flight", "flight", [KEY_H], [], {"pad": "move"}],
	["missile", "Fire missile (needs lock)", "Flight", "flight", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], {}],
	["flares", "Drop flares", "Flight", "flight", [KEY_G], [JOY_BUTTON_RIGHT_SHOULDER], {}],
	# spread.gd: whatever saves the ship right now, and the way out when nothing does
	["damage_control", "Damage control: vent the ship, or shut the reactor down", "Flight", "flight", [KEY_X], [], {"pad": "quick"}],
	["eject", "Eject (twice, once the reactor is critical)", "Flight", "flight", [KEY_U], [], {"pad": "quick"}],
	["sub_aim", "Aim at a subsystem (hull, engines, weapons, shields)", "Flight", "flight", [KEY_T], [], {"pad": "quick"}],
	["missile_cycle", "Cycle special missiles", "Flight", "flight", [], [], {"kb": "quick", "pad": "quick"}],
	["unload", "Unload to transport (tractor)", "Flight", "flight", [KEY_F], [JOY_BUTTON_X], {}],
	["ping", "Scanner ping", "Flight", "flight", [KEY_C], [JOY_BUTTON_RIGHT_STICK], {}],
	["autopilot", "Resume autopilot to the waypoint", "Flight", "flight", [], [], {"kb": "use", "pad": "use"}],
	# v0.192: ship abilities (abilities.gd) took over 1, 2, 3 from power routing
	["ability_1", "Ship ability 1", "Flight", "flight", [KEY_1], [JOY_BUTTON_DPAD_LEFT], {}],
	["ability_2", "Ship ability 2", "Flight", "flight", [KEY_2], [JOY_BUTTON_DPAD_UP], {}],
	["ability_3", "Ship ability 3", "Flight", "flight", [KEY_3], [JOY_BUTTON_DPAD_RIGHT], {}],
	["ability_4", "Chorus projector (an Oruun gift)", "Flight", "flight", [KEY_4], [], {"pad": "quick"}],
	# war battles stage 5 (ultimates.gd): V, which moved the scanner to C; both
	# bumpers on a pad ("c<button>+<button>" is a chord)
	["ult", "Ultimate (needs a full war charge)", "Flight", "flight", [KEY_V], ["c%d+%d" % [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]], {}],
	["zoom_in", "Zoom in", "Flight", "flight", ["m4"], [], {"pad": "quick"}],
	["zoom_out", "Zoom out", "Flight", "flight", ["m5"], [], {"pad": "quick"}],
	["waypoint", "Set waypoint at the pointer", "Flight", "flight", ["m2"], [], {"pad": "wristlink"}],
	["return", "Return to drop-off", "Flight", "flight", [KEY_R], [], {"pad": "quick"}],
	# v0.58: rarely used flight commands live on the pilot console (and can
	# still be bound here); the ones the interact key covers say so
	["assist", "Toggle flight assist", "Flight", "flight", [], [], {"kb": "quick", "pad": "quick"}],
	["overlay", "Logistics overlay", "Flight", "flight", [], [], {"kb": "quick", "pad": "quick"}],
	["weapons_free", "Weapons free (fire on anyone)", "Flight", "flight", [], [], {"kb": "quick", "pad": "quick"}],
	["interdict", "Interdict a trader", "Flight", "flight", [], [], {"kb": "quick", "pad": "quick"}],
	["haul", "Tag loose cargo for your loader drones", "Flight", "flight", [], [], {"kb": "use", "pad": "use"}],
	["leave_seat", "Leave the pilot seat and walk the ship (autopilot or parked)", "Flight", "flight", [], [], {"kb": "use", "pad": "use"}],
	["land", "Land at a planet or moon (in a landing zone)", "Flight", "flight", [], [], {"kb": "use", "pad": "use"}],

	["fire", "Fire weapon", "Combat on foot", "combat", ["m1"], ["a5+"], {}],
	["ads", "Aim down sights (slower, steadier)", "Combat on foot", "combat", ["m2"], ["a4+"], {}],
	["reload", "Reload", "Combat on foot", "combat", [KEY_R], [JOY_BUTTON_X], {}],
	["roll", "Slide (anywhere on foot; dodges in a fight)", "On foot", "slide", [KEY_SPACE], [JOY_BUTTON_B], {}],
	["medpen", "Health shot", "Combat on foot", "combat", [KEY_C], [JOY_BUTTON_LEFT_SHOULDER], {}],
	["grenade", "Throw grenade (at the cursor)", "Combat on foot", "combat", [KEY_Q], [JOY_BUTTON_RIGHT_SHOULDER], {}],
	["nade_next", "Change grenade (frag, shock, smoke)", "Combat on foot", "combat", [KEY_Y], [], {"pad": "quick"}],
	["stim", "Take a combat stim", "Combat on foot", "combat", [KEY_N], [], {"pad": "quick"}],
	["shield_cell", "Use a shield cell", "Combat on foot", "combat", [KEY_U], [], {"pad": "quick"}],
	["melee", "Melee strike", "Combat on foot", "combat", [KEY_V], [JOY_BUTTON_RIGHT_STICK], {}],
	["sprint", "Sprint (hold, anywhere on foot; spends stamina in a fight. Pad: push the stick all the way)", "On foot", "slide", [KEY_SHIFT], [], {"pad": "stick"}],
	["offer_keep", "Hold: do the job as agreed (when someone makes you an offer)", "Combat on foot", "offer", [KEY_F], [JOY_BUTTON_DPAD_LEFT], {}],
	["offer_take", "Hold: take the offer", "Combat on foot", "offer", [KEY_T], [JOY_BUTTON_DPAD_RIGHT], {}],
	["eat", "Eat from your food pouch (whatever you need most)", "Combat on foot", "combat", [KEY_H], [], {"pad": "quick"}],
	["suit_light", "Suit light on/off (off: harder to spot in the dark)", "Combat on foot", "combat", [KEY_L], [JOY_BUTTON_DPAD_UP], {}],
	["foot_flare", "Throw a flare (night jobs on planets: lights the ground)", "Combat on foot", "combat", [KEY_G], [JOY_BUTTON_LEFT_STICK], {}],
	["drop", "Drop the gun in your hands (drop anything from the inventory)", "Combat on foot", "combat", [KEY_B], [], {"pad": "wristlink"}],
	["gun_next", "Next weapon", "Combat on foot", "combat", [KEY_X], [JOY_BUTTON_DPAD_RIGHT], {}],
	["gun_prev", "Previous weapon", "Combat on foot", "combat", [KEY_Z], [JOY_BUTTON_DPAD_LEFT], {}],
	["gun_1", "Weapon 1", "Combat on foot", "combat", [KEY_1], [], {"pad": "gun_next"}],
	["gun_2", "Weapon 2", "Combat on foot", "combat", [KEY_2], [], {"pad": "gun_next"}],
	["gun_3", "Weapon 3", "Combat on foot", "combat", [KEY_3], [], {"pad": "gun_next"}],
	["gun_4", "Weapon 4", "Combat on foot", "combat", [KEY_4], [], {"pad": "gun_next"}],
	["gun_5", "Weapon 5", "Combat on foot", "combat", [KEY_5], [], {"pad": "gun_next"}],

	["interact", "Interact / use", "On foot", "foot", [KEY_E, KEY_ENTER], [JOY_BUTTON_A], {}],
	["interact_alt", "Interact (alternate, shops and base)", "On foot", "shop", [], [], {"kb": "interact", "pad": "interact"}],
	["shop_dest", "Shops: keep what you buy on you, or send it to your ship", "On foot", "shop", [KEY_F], [JOY_BUTTON_X], {}],
	["shop_terminal", "Shops: open the shop's terminal from anywhere inside. At home: the base menu", "On foot", "shop", [KEY_T], [JOY_BUTTON_DPAD_UP], {}],

	# controls audit (v0.192): hold thrust in the pilot seat to launch, so
	# Space only ever fires in flight; bind a key here to launch on a press
	["launch", "Launch (from the pilot seat: hold thrust)", "Hangar and decor", "hangar", [], [JOY_BUTTON_X], {"kb": "move_up"}],
	["decor_place", "Decorate: place / pick up", "Hangar and decor", "decor", ["m1"], ["a5+"], {}],
	["decor_cancel", "Decorate: drop the selection", "Hangar and decor", "decor", ["m2"], [], {"pad": "decor_done"}],
	["decor_turn", "Decorate: turn", "Hangar and decor", "decor", [KEY_R], [JOY_BUTTON_RIGHT_SHOULDER], {}],
	["decor_remove", "Decorate: take back", "Hangar and decor", "decor", [KEY_X, KEY_DELETE], [JOY_BUTTON_X], {}],
	["decor_done", "Decorate: put back / finish", "Hangar and decor", "decor", [], [JOY_BUTTON_B], {"kb": "menu"}],

	["menu", "Menu / close", "Menus and windows", "global", [KEY_ESCAPE], [JOY_BUTTON_START], {}],
	["pause", "Pause", "Menus and windows", "global", [KEY_P], [], {"pad": "quick"}],
	["quick_menu", "Pilot console: ship settings and every command", "Menus and windows", "global", [KEY_QUOTELEFT, "m3"], [JOY_BUTTON_DPAD_DOWN], {}],
	# v0.28 (issue #98): every screen is an app in the Wristlink. Tab / View
	# opens it anywhere; M, I and J open Map, Inventory and Contracts. v0.71:
	# the old one-letter deep links (U B N T K H C Y Z G X) are gone; Tab,
	# then 1-7 or Q/E, reaches every app.
	["wristlink", "Wristlink (every app, anywhere)", "Menus and windows", "global", [KEY_TAB], [JOY_BUTTON_BACK], {}],
	["win_map", "Map", "Menus and windows", "foot", [KEY_M], [JOY_BUTTON_Y], {"pad": "wristlink"}],
	["win_inventory", "Inventory", "Menus and windows", "global", [KEY_I], [], {"pad": "wristlink"}],
	["win_contracts", "Contracts", "Menus and windows", "global", [KEY_J], [], {"pad": "wristlink"}],

	# galaxy task 2.3 (src/galaxy/galaxy_map.gd): the map also pans with
	# WASD / the right stick, drags with the mouse or a finger, and pinches
	["map_here", "Map: show where you are", "Galaxy map", "map", [KEY_H, KEY_HOME], [JOY_BUTTON_X], {}],
	["map_focus", "Map: focus the selected system", "Galaxy map", "map", [KEY_F], [JOY_BUTTON_Y], {}],
	["map_zoom_in", "Map: zoom in", "Galaxy map", "map", [KEY_EQUAL, KEY_KP_ADD, KEY_PAGEUP], ["a5+"], {}],
	["map_zoom_out", "Map: zoom out", "Galaxy map", "map", [KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN], ["a4+"], {}],
	["map_search", "Search the Wristlink, or the map", "Galaxy map", "map", [KEY_SLASH], [], {"pad": "interact"}],
	["map_dest", "Map: set the selected system as destination", "Galaxy map", "map", [KEY_T], [], {"pad": "interact"}],
	["map_waypoint", "Map: add the selected system as a stop", "Galaxy map", "map", [KEY_G], [], {"pad": "interact"}],
]

## Xbox-style names for pad buttons (SDL / Godot standard mapping).
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right"}
const KEY_SHORT := {"BackSlash": "\\", "Backslash": "\\", "Escape": "Esc", "Delete": "Del", "QuoteLeft": "`", "Kp Enter": "Enter", "Backspace": "Bksp"}

var g
var defs: Array = []             # DEFS as dicts, plus register()ed actions
var by_id := {}                  # id -> def
var device := "kb"               # "kb" or "pad": the device used last
var axis_now := {}               # joypad axis -> last value seen
var axis_prev := {}              # joypad axis -> value before the current event
var axis_ev: InputEvent = null   # the motion event axis_prev belongs to
var capture_t := 0.0             # time a rebind capture began
var surf: Control = null         # menu the pad is driving
var focus_idx := 0
var focus_surf: Control = null
var focus_list: Array = []
var scan_t := 0.0
var nav_dir := Vector2i.ZERO
var nav_t := 0.0
var ring: StyleBox               # focus ring shown while a pad drives menus
var pad_down := {}               # joypad button -> held
var held_back := {}              # {a, t}: a press waiting to see if it starts a chord
var seat_hold := -1.0            # s thrust held in the pilot seat (-1: wait for a release)

func _init(game):
	g = game
	name = "Controls"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for d in DEFS:
		_add_def(d[0], d[1], d[2], d[3], d[4], d[5], d[6])

func _add_def(id: String, nm: String, cat: String, ctx: String, kb: Array, pad: Array, via: Dictionary):
	var d := {"id": id, "name": nm, "cat": cat, "ctx": ctx, "kb": norm(kb, false), "pad": norm(pad, true), "via": via}
	if by_id.has(id):
		defs[defs.find(by_id[id])] = d
	else:
		defs.append(d)
	by_id[id] = d

## Add (or replace) an action at run time, e.g. from a new feature:
## g.controls.register("photo_shot", "Photo: save screenshot", "Photo mode", "photo", [KEY_SPACE], [JOY_BUTTON_A])
func register(id: String, nm: String, cat: String, ctx: String, kb: Array, pad: Array, via := {}):
	_add_def(id, nm, cat if cat in CATS else "Menus and windows", ctx if OVERLAP.has(ctx) else "global", kb, pad, via)
	apply()

static func norm(list: Array, pad: bool) -> Array:
	var out: Array = []
	for v in list:
		if v is int or v is float:
			out.append(("b%d" if pad else "k%d") % int(v))
		else:
			out.append(str(v))
	return out

# ------------------------------------------------------------ bindings

func defaults(action: String, dev: String) -> Array:
	if not by_id.has(action):
		return []
	return (by_id[action][dev] as Array).duplicate()

func _overrides(dev: String) -> Dictionary:
	var k := SET_PAD if dev == "pad" else SET_KB
	if not g.settings.get(k) is Dictionary:
		g.settings[k] = {}
	return g.settings[k]

## Current bindings of an action on "kb" or "pad".
func bindings(action: String, dev: String) -> Array:
	var o = _overrides(dev).get(action, null)
	if o == null:
		return defaults(action, dev)
	if o is int or o is float:
		# settings from before v0.26: one physical keycode
		return ["k%d" % int(o)]
	if o is Array:
		return norm(o, dev == "pad")
	return defaults(action, dev)

func customised(action: String, dev: String) -> bool:
	return bindings(action, dev) != defaults(action, dev)

## Bind an action on a device to the given specs (an empty list unbinds),
## apply it and save the settings. Returns the actions it now clashes with.
func set_binding(action: String, dev: String, specs: Array) -> Array:
	var n := norm(specs, dev == "pad")
	if n == defaults(action, dev):
		_overrides(dev).erase(action)
	else:
		_overrides(dev)[action] = n
	apply()
	save()
	return conflicts(action, dev)

func reset(action: String, dev := ""):
	for d in (["kb", "pad"] if dev == "" else [dev]):
		_overrides(d).erase(action)
	apply()
	save()

func reset_all():
	g.settings[SET_KB] = {}
	g.settings[SET_PAD] = {}
	apply()
	save()

func save():
	if g.saver != null and not g.smoke:
		g.saver.save_settings()
	bindings_changed.emit()
	_ui_changed()

static func overlaps(a: String, b: String) -> bool:
	return b in OVERLAP.get(a, [a]) or a in OVERLAP.get(b, [b])

## Other actions sharing a binding with this one where both can be live.
func conflicts(action: String, dev: String) -> Array:
	var out: Array = []
	if not by_id.has(action):
		return out
	var mine := bindings(action, dev)
	var ctx: String = by_id[action].ctx
	for d in defs:
		if d.id == action or not overlaps(ctx, str(d.ctx)):
			continue
		for s in bindings(d.id, dev):
			if s in mine:
				out.append(d.id)
				break
	return out

## Every clash on a device as [action, other] pairs (each pair once).
func all_conflicts(dev: String) -> Array:
	var out: Array = []
	for d in defs:
		for o in conflicts(d.id, dev):
			if str(o) > str(d.id):
				out.append([d.id, o])
	return out

## Push the bindings into the InputMap (called at start-up and after any
## change). Analog deadzones come from the settings.
func apply():
	var dz := stick_deadzone()
	for d in defs:
		var a: String = d.id
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		InputMap.action_erase_events(a)
		var analog: bool = a.begins_with("move_") or a.begins_with("aim_")
		InputMap.action_set_deadzone(a, dz if analog else TRIGGER_DZ)
		for dev in ["kb", "pad"]:
			for s in bindings(a, dev):
				var ev := event_of(s)
				if ev != null:
					InputMap.action_add_event(a, ev)
	_ui_actions()

## Menu actions: d-pad and A/B for focus navigation. Stick axes are taken
## out of them (the left stick steps focus with a repeat delay instead).
func _ui_actions():
	var want := {"ui_up": JOY_BUTTON_DPAD_UP, "ui_down": JOY_BUTTON_DPAD_DOWN, "ui_left": JOY_BUTTON_DPAD_LEFT,
		"ui_right": JOY_BUTTON_DPAD_RIGHT, "ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}
	for a in want:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		var has := false
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion:
				InputMap.action_erase_event(a, e)
			elif e is InputEventJoypadButton and e.button_index == want[a]:
				has = true
		if not has:
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = want[a]
			InputMap.action_add_event(a, b)

static func event_of(s: String) -> InputEvent:
	if s.length() < 2:
		return null
	var rest := s.substr(1)
	match s[0]:
		"k":
			var k := InputEventKey.new()
			k.device = -1
			k.physical_keycode = int(rest)
			return k
		"m":
			var m := InputEventMouseButton.new()
			m.device = -1
			m.button_index = int(rest)
			m.pressed = true
			return m
		"b":
			var b := InputEventJoypadButton.new()
			b.device = -1
			b.button_index = int(rest)
			return b
		"a":
			var j := InputEventJoypadMotion.new()
			j.device = -1
			j.axis = int(rest.left(-1))
			j.axis_value = -1.0 if rest.ends_with("-") else 1.0
			return j
	return null

## The spec string for an input event, or "" (used when rebinding).
static func spec_of(e: InputEvent) -> String:
	if e is InputEventKey:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		return "k%d" % code
	if e is InputEventMouseButton:
		return "m%d" % e.button_index
	if e is InputEventJoypadButton:
		return "b%d" % e.button_index
	if e is InputEventJoypadMotion:
		return "a%d%s" % [e.axis, "-" if e.axis_value < 0.0 else "+"]
	return ""

# ------------------------------------------------------------- prompts

## Short name of one binding: "E", "Space", "LMB", "A", "RT", "LS Up".
static func spec_label(s: String) -> String:
	if s.length() < 2:
		return "—"
	if s[0] == "c":
		var two := s.substr(1).split("+")
		return "%s+%s" % [spec_label("b" + two[0]), spec_label("b" + two[1])]
	var n := int(s.substr(1).trim_suffix("+").trim_suffix("-"))
	match s[0]:
		"k":
			var t := OS.get_keycode_string(n)
			return str(KEY_SHORT.get(t, t)) if t != "" else "Key %d" % n
		"m":
			return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB",
				MOUSE_BUTTON_WHEEL_UP: "Wheel up", MOUSE_BUTTON_WHEEL_DOWN: "Wheel down"}.get(n, "Mouse %d" % n)
		"b":
			return str(PAD_NAMES.get(n, "Button %d" % n))
		"a":
			var neg := s.ends_with("-")
			match n:
				JOY_AXIS_LEFT_X: return "LS Left" if neg else "LS Right"
				JOY_AXIS_LEFT_Y: return "LS Up" if neg else "LS Down"
				JOY_AXIS_RIGHT_X: return "RS Left" if neg else "RS Right"
				JOY_AXIS_RIGHT_Y: return "RS Up" if neg else "RS Down"
				JOY_AXIS_TRIGGER_LEFT: return "LT"
				JOY_AXIS_TRIGGER_RIGHT: return "RT"
			return "Axis %d%s" % [n, "-" if neg else "+"]
	return "—"

## The device prompts are shown for: the last one used, unless Settings
## pins it ("prompts": auto / kb / pad). Touch screens keep keyboard text.
func shown_device() -> String:
	var p := str(g.settings.get("prompts", "auto"))
	if p == "kb" or p == "pad":
		return p
	return device

## Every binding of an action on a device, joined: "W / Up".
func binding_text(action: String, dev: String) -> String:
	var parts: Array = []
	for s in bindings(action, dev):
		parts.append(spec_label(s))
	if parts.is_empty():
		var v := str(by_id.get(action, {}).get("via", {}).get(dev, ""))
		if v == "pointer":
			return "Mouse"
		if v == "quick":
			return "Pilot console"
		if v == "aim":
			return "Aim stick"
		if v != "" and by_id.has(v):
			return "via " + label(v, dev)
		return "—"
	return " / ".join(parts)

## Key or button for an action (no brackets) on the given or shown device.
func label(action: String, dev := "") -> String:
	if dev == "":
		if g.touch and on_foot() and str(g.settings.get("prompts", "auto")) == "auto":
			var word: String = g.ui.touch_ctrl.foot.word(action)     # what the button on the glass says
			if word != "":
				return word
		dev = shown_device()
	if action == "move":
		if dev == "pad":
			return "LS"
		var ks: Array = []
		for a in ["move_up", "move_left", "move_down", "move_right"]:
			var b := bindings(a, "kb")
			ks.append(spec_label(b[0]) if not b.is_empty() else "?")
		return "".join(ks) if ks == ["W", "A", "S", "D"] else "/".join(ks)
	if action == "aim":
		return "RS" if dev == "pad" else "Mouse"
	var b := bindings(action, dev)
	if b.is_empty():
		var v := str(by_id.get(action, {}).get("via", {}).get(dev, ""))
		if v == "pointer":
			return "Mouse"
		if v == "aim":
			return "RS"
		if v == "move":
			return "LS twice"
		if v == "stick":
			return "LS all the way"
		if v == "quick":
			return label("quick_menu", dev)
		if v != "" and v != action and by_id.has(v):
			return label(v, dev)
		return "—"
	return spec_label(b[0])

## "[E]" on keyboard, "[A]" on a pad.
func prompt(action: String, dev := "") -> String:
	return "[" + label(action, dev) + "]"

## Shortcut hint for a button label: "[X]", or "" on a pad when the action
## has no pad button of its own (the button itself is pressed with A).
func hotkey(action: String) -> String:
	if bindings(action, shown_device()).is_empty():
		return ""      # no key of its own (v0.58: deep links route through menus)
	return prompt(action)

## Replace every {action} in a string with its prompt.
func fill(text: String, dev := "") -> String:
	var out := text
	var i := out.find("{")
	while i >= 0:
		var j := out.find("}", i)
		if j < 0:
			break
		var a := out.substr(i + 1, j - i - 1)
		var rep := prompt(a, dev) if (by_id.has(a) or a == "move" or a == "aim") else out.substr(i, j - i + 1)
		out = out.substr(0, i) + rep + out.substr(j + 1)
		i = out.find("{", i + rep.length())
	return out

# --------------------------------------------------------------- input

static func is_pad_event(e: InputEvent) -> bool:
	return e is InputEventJoypadButton or e is InputEventJoypadMotion

func set_device(dev: String):
	if dev == device:
		return
	device = dev
	if dev == "kb":
		_drop_focus()
	_style_focus()
	device_changed.emit(dev)
	_ui_changed()

func _ui_changed():
	if g.ui != null:
		if g.ui.w_hud != null and g.ui.w_hud.has_method("refresh_key_chips"):
			g.ui.w_hud.refresh_key_chips()
		g.ui.refresh()

## True when the event presses the action: keys and buttons on press (no
## echo), axes once as they cross the deadzone. Pad presses only count where
## the action's context is live (the same button flies and walks).
func hit(e: InputEvent, action: String) -> bool:
	if e is InputEventJoypadButton and e.pressed and chord_hit(e.button_index, action):
		return ctx_live(str(by_id[action].ctx))
	if not InputMap.has_action(action) or not e.is_action_pressed(action):
		return false
	if e is InputEventJoypadMotion:
		var prev: float = axis_prev.get(e.axis, 0.0) if e == axis_ev else axis_now.get(e.axis, 0.0)
		var dz := InputMap.action_get_deadzone(action)
		if absf(prev) >= dz and signf(prev) == signf(e.axis_value):
			return false
	if is_pad_event(e) and by_id.has(action):
		return ctx_live(str(by_id[action].ctx))
	return true

## The second button of an action's chord went down with the first still held.
func chord_hit(button: int, action: String) -> bool:
	if not by_id.has(action):
		return false
	for two in chords(action):
		if two.has(button) and two.all(func(b): return b == button or bool(pad_down.get(b, false))):
			held_back = {}        # the first button's own action never happens
			return true
	return false

func chords(action: String) -> Array:
	var out: Array = []
	for s in bindings(action, "pad"):
		if str(s).begins_with("c"):
			out.append(Array(str(s).substr(1).split("+")).map(func(x): return int(x)))
	return out

## With the ultimate ready, a press that may be the first half of its chord
## waits CHORD_WAIT for the other button before it does its own action, so
## firing it doesn't also cost a missile or a flare. True: it is waiting.
func chord_wait(e: InputEvent, action: String) -> bool:
	if action == "ult" or not e is InputEventJoypadButton or not g.ults.ready():
		return false
	if not chords("ult").any(func(two): return two.has(e.button_index)):
		return false
	held_back = {"a": action, "t": CHORD_WAIT}
	return true

func _step_chord(dt: float):
	if held_back.is_empty():
		return
	held_back.t = float(held_back.t) - dt
	if float(held_back.t) <= 0.0:
		var a: String = held_back.a
		held_back = {}
		if ctx_live(str(by_id[a].ctx)) and not ui_captures_any():
			g.do_action(a)

## Whether pad presses for a context can act now.
func ctx_live(ctx: String) -> bool:
	if ctx == "global" or ctx == "photo" or ctx == "map" or g.scenes == null:
		return true
	return (ctx == "flight" or ctx == "windows") != on_foot()

## Somewhere on foot (a scene or a station interior covers the space view).
func on_foot() -> bool:
	return (g.scenes != null and g.scenes.in_mode()) or (g.exchange != null and g.exchange.get("node") != null)

## Pilot seat launch (controls audit): hold thrust (W / left stick up) for
## SEAT_HOLD seconds while seated. True once per hold; a hold already going
## when you sat down doesn't count, so walking into the seat never launches.
func seat_launch(dt: float, seated: bool) -> bool:
	var down: bool = InputMap.has_action("move_up") and Input.get_action_strength("move_up") > 0.5 and not ui_captures_any()
	if not seated:
		seat_hold = -1.0
		return false
	if not down:
		seat_hold = 0.0
		return false
	if seat_hold < 0.0:
		return false
	seat_hold += dt
	if seat_hold >= SEAT_HOLD:
		seat_hold = -1.0
		return true
	return false

## Zoom from the pilot console (a pad has no zoom buttons): steps near, mid,
## far and back, in flight or on foot.
func zoom_step():
	if on_foot():
		var FZ = preload("res://src/onfoot/foot_zoom.gd")
		var lv: float = FZ.level
		FZ.level = 1.0 if lv < 0.9 else (FZ.MAX if lv < 1.2 else FZ.MIN)
	else:
		var z: float = g.zoom_target
		g.zoom_target = 0.85 if z < 0.5 else (1.6 if z < 1.2 else 0.3)

## A pad event that belongs to an open menu, not to the game.
func ui_captures(e: InputEvent) -> bool:
	return is_pad_event(e) and device == "pad" and active_surface() != null

## True while a pad is driving a menu (gameplay holds its fire).
func ui_captures_any() -> bool:
	return device == "pad" and active_surface() != null

func stick_deadzone() -> float:
	return clampf(float(g.settings.get("deadzone", 0.2)), 0.02, 0.9)

func sensitivity() -> float:
	return clampf(float(g.settings.get("pad_sens", 1.0)), 0.25, 3.0)

func _shape(v: Vector2) -> Vector2:
	if device != "pad" or v == Vector2.ZERO:
		return v
	return (v * sensitivity()).limit_length(1.0)

## Writing in a text box: the letters are text, not the ship's controls.
func typing() -> bool:
	var fo := get_viewport().gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit

## Movement: keys or the left stick, deadzone and sensitivity applied.
## Zero while a pad is driving a menu.
func move_vector() -> Vector2:
	if typing() or (device == "pad" and active_surface() != null):
		return Vector2.ZERO
	if g.ui != null and g.ui.win != null and g.ui.win.visible and on_foot():
		return Vector2.ZERO      # you stand still while the Wristlink is up
	if g.ui != null and g.ui.win != null and g.ui.win.visible and _stick_owned("galaxy_map"):
		return Vector2.ZERO      # WASD pans the open galaxy map instead (galaxy_map.gd)
	return _shape(Input.get_vector("move_left", "move_right", "move_up", "move_down"))

## Sprinting on foot: the key held, or on a pad or touch the stick (raw, your
## move_vector()) pushed right over.
func sprinting(raw: Vector2) -> bool:
	if ui_captures_any() or typing():
		return false
	if by_id.has("sprint") and Input.is_action_pressed("sprint"):
		return true
	return (device == "pad" or g.touch) and raw.length() > 0.97

## The right stick (or keys bound to aim), zero when centred.
func aim_vector() -> Vector2:
	if device == "pad" and active_surface() != null:
		return Vector2.ZERO
	return _shape(Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down"))

## Flight aim: where the aim stick points, as a world position ahead of the
## ship, or null when the stick is centred.
func flight_aim_point():
	var v := aim_vector()
	if v.length() < 0.05:
		return null
	return (g.S.player as Vector2) + v.normalized() * AIM_REACH

func _input(e: InputEvent):
	if e is InputEventJoypadButton:
		pad_down[e.button_index] = e.pressed
	if e is InputEventJoypadMotion:
		axis_prev[e.axis] = axis_now.get(e.axis, 0.0)
		axis_ev = e
		axis_now[e.axis] = e.axis_value
	# rebinding: the next key/button goes to the action being captured
	if g.ui != null and str(g.ui.capture) != "":
		_capture(e)
		return
	if (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		set_device("pad")
		if g.touch and g.touch_auto():
			g.set_touch(false)
	elif (e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed):
		set_device("kb")
	elif e is InputEventMouseMotion and e.relative.length() > 6.0 and device == "pad":
		set_device("kb")
	if device == "pad" and e is InputEventJoypadButton and e.pressed:
		_pad_menu_button(e)
		var dirs := {JOY_BUTTON_DPAD_UP: Vector2i(0, -1), JOY_BUTTON_DPAD_DOWN: Vector2i(0, 1), JOY_BUTTON_DPAD_LEFT: Vector2i(-1, 0), JOY_BUTTON_DPAD_RIGHT: Vector2i(1, 0)}
		if dirs.has(e.button_index) and active_surface() != null:
			_nav_check.call_deferred(get_viewport().gui_get_focus_owner(), dirs[e.button_index])

func begin_capture(action: String, dev: String):
	if g.ui == null:
		return
	g.ui.capture = dev + ":" + action
	capture_t = Time.get_ticks_msec() / 1000.0

func _capture(e: InputEvent):
	var parts := str(g.ui.capture).split(":")
	if parts.size() != 2:
		g.ui.capture = ""
		return
	var dev: String = parts[0]
	var action: String = parts[1]
	var spec := ""
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE or e.keycode == KEY_ESCAPE:
			_end_capture()
			return
		if dev == "kb":
			spec = spec_of(e)
	elif Time.get_ticks_msec() / 1000.0 - capture_t < CAPTURE_GRACE:
		return
	elif dev == "kb" and e is InputEventMouseButton and e.pressed:
		spec = spec_of(e)
	elif dev == "pad" and e is InputEventJoypadButton and e.pressed:
		spec = spec_of(e)
	elif dev == "pad" and e is InputEventJoypadMotion and absf(e.axis_value) > 0.6:
		spec = spec_of(e)
	if spec == "":
		return
	var clash := set_binding(action, dev, [spec])
	if not clash.is_empty():
		var names: Array = []
		for c in clash:
			names.append(str(by_id[c].name))
		g.notify("%s is also bound to: %s" % [spec_label(spec), ", ".join(names)], Color("#ffb347"))
	_end_capture()

func _end_capture():
	get_viewport().set_input_as_handled()
	g.ui.capture = ""
	g.ui.refresh()

# --------------------------------------------------------- pad in menus

## The menu a pad drives now, or null when the game has the pad.
func active_surface() -> Control:
	var ui = g.ui
	if ui == null or ui.root == null:
		return null
	if ui.modal != null and ui.modal.visible:
		return ui.modal
	var best: Control = null
	for n in get_tree().get_nodes_in_group("pad_surface"):
		if n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			best = n
	if best != null:
		return best
	if ui.win != null and ui.win.visible:
		return ui.win
	if ui.front != null and ui.front.visible and str(ui.front.mode) != "":
		return ui.front
	return null

func _process(dt: float):
	_step_chord(dt)
	if device != "pad":
		surf = null
		return
	var s := active_surface()
	if s != surf:
		surf = s
		scan_t = 0.0
	if s == null:
		var fo := get_viewport().gui_get_focus_owner()
		if fo != null and fo.has_meta("pad_focus"):
			fo.release_focus()
		return
	scan_t -= dt
	var fo := get_viewport().gui_get_focus_owner()
	var lost: bool = fo == null or not fo.is_visible_in_tree() or not s.is_ancestor_of(fo)
	if lost or scan_t <= 0.0:
		scan_t = 0.12
		focus_list = focusables(s)
		if lost:
			if not focus_list.is_empty():
				var i := focus_idx if s == focus_surf else 0
				(focus_list[clampi(i, 0, focus_list.size() - 1)] as Control).grab_focus()
		else:
			focus_idx = maxi(0, focus_list.find(fo))
		focus_surf = s
	_stick_nav(dt, s)

## Buttons, sliders and lists in a menu, in tree order. They are made to
## take focus (marked "pad_focus" so a mouse or key puts them back).
func focusables(root: Node) -> Array:
	var out: Array = []
	_walk(root, out)
	return out

func _walk(n: Node, out: Array):
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is BaseButton or n is Slider or n is ItemList:
		var c := n as Control
		var usable: bool = not (n is BaseButton and (n as BaseButton).disabled) and c.mouse_filter != Control.MOUSE_FILTER_IGNORE
		if usable:
			if c.focus_mode == Control.FOCUS_NONE:
				c.focus_mode = Control.FOCUS_ALL
				c.set_meta("pad_focus", true)
			out.append(c)
		elif c.has_meta("pad_focus"):
			c.focus_mode = Control.FOCUS_NONE
	for ch in n.get_children():
		_walk(ch, out)

func _drop_focus():
	var fo := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if fo != null and fo.has_meta("pad_focus"):
		fo.release_focus()
	for c in focus_list:
		if is_instance_valid(c) and (c as Control).has_meta("pad_focus"):
			(c as Control).focus_mode = Control.FOCUS_NONE
	focus_list.clear()

## Show a focus ring on buttons only while a pad drives the menus.
func _style_focus():
	if g.ui == null or g.ui.theme_res == null:
		return
	if ring == null:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Color("#56d8ff")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(3)
		sb.expand_margin_left = 2
		sb.expand_margin_right = 2
		sb.expand_margin_top = 2
		sb.expand_margin_bottom = 2
		ring = sb
	var st: StyleBox = ring if device == "pad" else StyleBoxEmpty.new()
	for k in ["Button", "OptionButton", "CheckBox", "CheckButton", "HSlider"]:
		g.ui.theme_res.set_stylebox("focus", k, st)

## Left stick steps the focus like the d-pad (with a repeat delay); the
## right stick scrolls the menu.
func _stick_nav(dt: float, s: Control):
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.5)
	if s.has_meta("pad_own_stick"):
		v = Vector2.ZERO
	var d := Vector2i.ZERO
	if v.length() > 0.5:
		d = Vector2i(signi(roundi(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, signi(roundi(v.y)))
	if d == Vector2i.ZERO:
		nav_dir = d
	elif d != nav_dir:
		nav_dir = d
		nav_t = NAV_FIRST
		_nav(d)
	else:
		nav_t -= dt
		if nav_t <= 0.0:
			nav_t = NAV_REPEAT
			_nav(d)
	var r := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.3)
	if _stick_owned("galaxy_map"):
		r = Vector2.ZERO          # the galaxy map pans with it instead
	if absf(r.y) > 0.3:
		var sc := _scroller(s)
		if sc != null:
			sc.scroll_vertical += int(r.y * 900.0 * dt)

func _stick_owned(group: String) -> bool:
	for n in get_tree().get_nodes_in_group(group):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false

func _nav(d: Vector2i):
	var a := "ui_down"
	if d.y < 0:
		a = "ui_up"
	elif d.x < 0:
		a = "ui_left"
	elif d.x > 0:
		a = "ui_right"
	var before := get_viewport().gui_get_focus_owner()
	var ev := InputEventAction.new()
	ev.action = a
	ev.pressed = true
	get_viewport().push_input(ev)
	var up := InputEventAction.new()
	up.action = a
	up.pressed = false
	get_viewport().push_input(up)
	_nav_check(before, d)

## When the GUI's geometric search finds no neighbour (odd layouts), step
## through the menu's buttons in order instead: down/right next, up/left
## back. Left/right on a slider changes its value, so it stays.
func _nav_check(before: Control, d: Vector2i):
	if before == null or not is_instance_valid(before) or get_viewport().gui_get_focus_owner() != before:
		return
	if d.y == 0 and before is Slider:
		return
	var s := active_surface()
	if s == null:
		return
	if focus_list.is_empty() or not focus_list.has(before):
		focus_list = focusables(s)
	var i := focus_list.find(before)
	if i < 0:
		return
	var j := clampi(i + (1 if d.y > 0 or d.x > 0 else -1), 0, focus_list.size() - 1)
	if j != i:
		(focus_list[j] as Control).grab_focus()

func _scroller(n: Node) -> ScrollContainer:
	if n is ScrollContainer:
		return n
	for c in n.get_children():
		var r := _scroller(c)
		if r != null:
			return r
	return null

## B closes menus that don't handle it themselves; the bumpers switch the
## Wristlink's app (or flip the settings pages). The triggers switch the
## app's tab (win_hub.gd).
func _pad_menu_button(e: InputEventJoypadButton):
	var s := active_surface()
	if s == null or g.ui == null:
		return
	var ui = g.ui
	if e.button_index == JOY_BUTTON_B and (s == ui.win or s == ui.modal or (s == ui.front and str(ui.front.mode) == "pause")):
		ui.escape()
		get_viewport().set_input_as_handled()
	elif (e.button_index == JOY_BUTTON_LEFT_SHOULDER or e.button_index == JOY_BUTTON_RIGHT_SHOULDER) and s == ui.win:
		cycle_tab(1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
		get_viewport().set_input_as_handled()

func cycle_tab(step: int):
	var ui = g.ui
	if str(ui.tab) != "settings":
		focus_idx = 0
		ui.hub.cycle_app(step)
		return
	var pages: Array = []
	for p in ui.SETTINGS_PAGES:
		pages.append(p[0])
	var i := pages.find(ui.settings_page)
	ui.settings_page = pages[posmod(i + step, pages.size())]
	ui.capture = ""
	focus_idx = 0
	ui.refresh()

# ----------------------------------------------------------- quick menu

## Every command and window in one list, for pads (and the ` key): the
## commands that have no button of their own on a pad live here.
## v0.58: in flight this is the pilot console. Each entry is
## [label, callable, action for the key hint, section, stays open]:
##   "ship"    ship settings you toggle (assist, weapons, power, overlay,
##             special missiles): the console stays open and refreshes
##   "flight"  things to do now (land, return, autopilot, drones, seat)
##   "apps"    the Wristlink's apps, photo mode, settings, pause
func quick_entries() -> Array:
	var out: Array = []
	var flying: bool = g.scenes == null or not g.scenes.in_mode()
	if flying:
		var pl = g.pilot
		out.append(["Flight assist: " + ("ON (arcade)" if g.settings.get("assist", true) else "OFF (inertia)"), func(): g.do_action("assist"), "assist", "ship", true])
		out.append(["Weapons: " + ("FREE (fire on anyone)" if pl.weapons_free else "SAFE (hostiles only)"), func(): g.do_action("weapons_free"), "weapons_free", "ship", true])
		if g.get("abilities") != null:
			var ks: Array = g.abilities.slots()
			for i in range(ks.size()):
				if str(ks[i]) != "":
					var slot := i
					out.append(["Ability: " + str(g.abilities.def(ks[i]).name), func(): g.abilities.use(slot), "ability_%d" % (i + 1), "flight", false])
			if g.abilities.given() != "":
				out.append(["Ability: " + str(g.abilities.def(g.abilities.given()).name), func(): g.abilities.use(g.abilities.GIVEN_SLOT), "ability_4", "flight", false])
			if g.ults.ready():
				out.append(["Ultimate: " + str(g.ults.def(g.ults.kind()).name), func(): g.ults.use(), "ult", "flight", false])
		out.append(["Camera: " + g.cams.mode_name(), func(): g.cams.cycle(), "", "ship", true])
		out.append(["Aim at: " + pl.aim_name(), func(): g.do_action("sub_aim"), "sub_aim", "ship", true])
		var sp: String = g.crafting.hud_text() if g.get("crafting") != null else ""
		out.append(["Cycle special missiles" + ((": " + sp) if sp != "" else ""), func(): g.do_action("missile_cycle"), "missile_cycle", "ship", true])
		out.append(["Cruise: " + ("ON" if g.ship.cruise_toggle else "OFF"), func(): g.ship.cruise_toggle = not g.ship.cruise_toggle, "cruise", "ship", true])
		if g.get("lightspeed") != null:
			if g.lightspeed.busy():
				out.append(["Lightspeed: cancel the spool", func(): g.lightspeed.cancel("drive spun down"), "lightspeed", "flight", false])
			else:
				for e in g.lightspeed.console():
					var key: String = e[1]
					out.append([e[0], func(): g.lightspeed.go(key), "lightspeed", "flight", false])
		if g.get("nav") != null:
			var nl: String = "Course: resume" if g.nav.paused() else ("Course: clear" if g.nav.active() else "Course to the tracked mission")
			if g.nav.active() or not g.marks.tracked().is_empty():
				out.append([nl, func(): g.nav.press(), "nav", "flight", false])
		out.append(["Logistics overlay: " + ("ON" if g.overlay else "OFF"), func(): g.do_action("overlay"), "overlay", "ship", true])
		var it: Dictionary = g.interact.current() if g.get("interact") != null else {}
		if not it.is_empty():
			out.append([str(it.text), func(): g.do_action("use"), "use", "flight", false])
		if g.get("landing") != null and not g.landing.bodies(int(g.S.current)).is_empty() and str(it.get("kind", "")) != "land":
			out.append(["Land (planets and moons)", func(): g.do_action("land"), "land", "flight", false])
		out.append(["Return to drop-off", func(): g.do_action("return"), "return", "flight", false])
		if g.waypoint != null:
			out.append(["Autopilot to waypoint", func(): g.do_action("autopilot"), "autopilot", "flight", false])
		out.append(["Interdict a trader", func(): g.do_action("interdict"), "interdict", "flight", false])
		if g.get("haul") != null and not g.haul.loose().is_empty():
			out.append(["Send loader drones", func(): g.do_action("haul"), "haul", "flight", false])
		# v0.48: alongside a disabled cargo ship (the comms card asks too)
		if g.get("boarding") != null and not g.boarding.target().is_empty():
			out.append(["Board the disabled ship on foot", func(): g.boarding.answer(true), "", "flight", false])
			out.append(["Crack its hold (crates for your drones)", func(): g.boarding.answer(false), "", "flight", false])
		if g.get("aboard") != null:
			out.append(["Leave the pilot seat", func(): g.do_action("leave_seat"), "leave_seat", "flight", false])
	# shops stage 3: on foot, eat from your pouch (pads have no button for it)
	var mn = g.scenes.room() if g.scenes != null and g.scenes.in_mode() else null
	if mn != null and is_instance_valid(mn) and mn.has_method("eat_food"):
		out.append(["Eat or drink from your pouch", func(): _foot("eat_food"), "eat", "flight", false])
		var bo = g.boosts
		if bo.ready_stim() != "":
			out.append(["Take a stim: " + str(bo.ITEMS[bo.ready_stim()].name), func(): _foot("stim"), "stim", "flight", false])
		if bo.count("cell") > 0:
			out.append(["Use a shield cell", func(): _foot("shield_cell"), "shield_cell", "flight", false])
		if bo.NADES.any(func(k): return k != "frag" and bo.count(k) > 0):
			out.append(["Grenade: " + bo.nade_name(bo.nade()), func(): _foot("nade_next"), "nade_next", "ship", true])
	var sp = g.damage.spread
	if sp.can() != "":
		out.append(["Vent the ship" if sp.can() == "vent" else "Shut the reactor down", func(): g.do_action("damage_control"), "damage_control", "alarm", false])
	if sp.can_eject():
		out.append(["Eject: lose the ship, keep what is on you", func():
			sp.sure_t = sp.EJECT_T
			g.do_action("eject"), "eject", "alarm", false])
	var node = g.exchange.node if g.exchange != null else null
	if node != null and node.get("decor_ui") != null and node.decor_ui.can_decorate() and not node.decor_ui.active:
		out.append(["Decorate", func(): _decorate(), "", "flight", false])
	# the Wristlink's apps (v0.28: every screen lives there)
	var keys := {"map": "win_map", "inventory": "win_inventory", "contracts": "win_contracts", "records": "win_codex"}
	for a in preload("res://src/ui/routes.gd").APPS:
		var id: String = a[0]
		out.append(["Wristlink: " + str(a[1]), func(): g.ui.open(id), str(keys.get(id, "wristlink" if id == "home" else "")), "apps", false])
	out.append(["Zoom: next step (near, mid, far)", func(): zoom_step(), "zoom_in", "apps", true])
	if g.get("photo") != null:
		out.append(["Photo mode", func(): g.photo.enter(), "photo", "apps", false])
	out.append(["Settings", func(): g.ui.open("settings"), "", "apps", false])
	out.append(["Pause the game" if not g.paused else "Resume the game", func(): g.do_action("pause"), "pause", "apps", false])
	return out

## A command of the scene you are in now: the console can outlast the one it was opened in.
func _foot(what: String):
	var mn = g.scenes.room() if g.scenes.in_mode() else null
	if is_instance_valid(mn) and mn.has_method(what):
		mn.call(what)

func _decorate():
	var node = g.exchange.node
	if node != null and node.get("decor_ui") != null and node.decor_ui.can_decorate():
		node.decor_ui.enter()

const QUICK_SECTIONS := [["alarm", "DAMAGE CONTROL"], ["ship", "SHIP SETTINGS"], ["flight", "FLIGHT"], ["apps", "APPS AND GAME"]]

func open_quick():
	var ui = g.ui
	if ui == null:
		return
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(600, 0)
	ui.modal.add_child(v)
	var flying: bool = g.scenes == null or not g.scenes.in_mode()
	v.add_child(ui.lbl("PILOT CONSOLE" if flying else "COMMANDS", 16, ui.C_ACC))
	v.add_child(ui.lbl("[A] choose   ·   [B] close" if device == "pad" else "Click to change a setting or run a command  ·  Esc closes", 8, ui.C_DIM))
	var entries := quick_entries()
	for sec in QUICK_SECTIONS:
		var rows: Array = entries.filter(func(q): return str(q[3]) == str(sec[0]))
		if rows.is_empty():
			continue
		v.add_child(ui.lbl(str(sec[1]), 9, ui.C_DIM))
		var grid := GridContainer.new()
		grid.columns = 3
		v.add_child(grid)
		for q in rows:
			var cb: Callable = q[1]
			var stay: bool = bool(q[4])
			var key := ""
			if str(q[2]) != "" and not bindings(str(q[2]), "kb").is_empty():
				key = "  " + prompt(str(q[2]), "kb")
			var b: Button = ui.btn(str(q[0]) + key, func():
				if stay:
					cb.call()
					open_quick.call_deferred()      # the console refreshes its settings
				else:
					ui.modal.hide()
					cb.call(), false, "", 8)
			b.custom_minimum_size = Vector2(196, 0)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(b)
	ui.modal.show()
	focus_idx = 0
	focus_surf = null
