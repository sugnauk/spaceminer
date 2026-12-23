extends CanvasLayer
## Wristlink (v0.25, ticket #94; the hub since v0.28, issue #98): every app,
## wherever you are. Press Tab (rebindable "wristlink", pad View) or the
## HUD's Wristlink button. Flying, it opens as your ship's console; on foot
## (your base, a hangar, the high street, a derelict) it's the device on your
## wrist. The hub itself is src/ui/win_hub.gd (g.ui.hub, framed by g.ui.win):
## this layer keeps the hub's keys working in every scene, the on-foot
## shortcut chip, and base deliveries landing while the space simulation is
## paused inside an exchange.
##
## Keys: the wristlink action toggles the hub on its last app; M, I, J and
## F4 open Map, Inventory, Contracts and Records anywhere. (The old
## one-letter window keys were removed in v0.71; any other win_* action a
## player binds still only fires in flight, so it can't clash with on-foot
## keys like B (deliver) or X (decor).)

const Routes := preload("res://src/ui/routes.gd")

## Hub keys that work everywhere, and the deep links that only work in
## flight (their "windows" context; see controls.gd).
const ANYWHERE := ["win_map", "win_inventory", "win_contracts", "win_codex"]

const FULL := "full_panel"     # a panel over the whole screen joins this group: no chip on top of it

var g
var chip: Button                # on-foot shortcut (the space HUD has its own)

func _init(game):
	g = game
	layer = 66

func _ready():
	chip = Button.new()
	chip.text = "WRISTLINK  " + g.controls.prompt("wristlink")
	chip.focus_mode = Control.FOCUS_NONE
	if g.ui != null:
		chip.theme = g.ui.theme_res
		chip.icon = preload("res://src/ui/ui_style.gd").icon("jobs", Color("#dff2fa"), 2)
	chip.custom_minimum_size = Vector2(0, 48)
	chip.pressed.connect(toggle)
	chip.visible = false
	add_child(chip)

## Somewhere on foot (a scene covers the space view).
func on_foot() -> bool:
	if g.get("scenes") != null and g.scenes.in_mode():
		return true
	return g.get("exchange") != null and g.exchange.node != null

func is_open() -> bool:
	return g.ui != null and g.ui.win != null and g.ui.win.visible

func can_open() -> bool:
	if g.S.is_empty() or g.ui == null:
		return false
	if g.ui.front != null and g.ui.front.title_active():
		return false
	return not (g.get("scenes") != null and g.scenes.busy())

func toggle():
	if is_open():
		close()
	else:
		open("")

## Open the hub. tab: "" for the last app, a page or feature id (routes.gd),
## or the board's old tab names ("legal", "illegal").
func open(tab := "") -> bool:
	if not can_open():
		return false
	var page: String = {"legal": "c_onfoot", "illegal": "c_backroom"}.get(tab, tab)
	g.ui.open(page if page != "" else "wristlink")
	return true

## Open one app of the hub by its id (routes.gd APPS: home, contracts, map,
## inventory, ship, ...). The touch Wristlink bar calls this.
func open_app(app: String) -> bool:
	if app == "map":
		open_map()
		return true
	return open(app)

func close():
	if is_open():
		g.ui.close()

## The map, at its most useful level.
func open_map():
	if can_open():
		g.ui.open("win_map")

## Records: the codex and achievements. toggle: close it if it's open.
func open_records(page := "codex", toggle := false):
	if not can_open():
		return
	if toggle:
		g.ui.toggle(page)
	else:
		g.ui.open(page)

## _input, not _unhandled_input: Tab would otherwise go to the GUI's focus
## navigation whenever a button has focus, and the on-foot scenes would
## take the keys first.
func _input(e: InputEvent):
	if g == null or g.S.is_empty() or g.ui == null or str(g.ui.capture) != "":
		return
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion) or not e.is_pressed():
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		return
	if g.ui.blocking() or not can_open():
		return
	if g.controls.hit(e, "wristlink"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	var foot := on_foot()
	for a in Routes.ACTIONS:
		if not str(a).begins_with("win_") or not g.controls.hit(e, a):
			continue
		if foot and not ANYWHERE.has(a):
			continue      # in-flight deep links: on foot B delivers, X decorates...
		g.ui.toggle(a)
		get_viewport().set_input_as_handled()
		return

func _process(dt: float):
	if g == null or g.S.is_empty():
		return
	var vs := get_viewport().get_visible_rect().size
	chip.visible = on_foot() and not g.exchange.covered() and not is_open() and get_tree().get_first_node_in_group(FULL) == null and not (g.get("scenes") != null and g.scenes.busy()) and not _suit_up() and not (g.get("landing") != null and g.landing.busy())
	if chip.visible:
		chip.text = "WRISTLINK  " + g.controls.prompt("wristlink")
		chip.reset_size()
		chip.position = Vector2(vs.x - chip.size.x - 16.0, vs.y - chip.size.y - 12.0)
	# the base gardens keep growing while you shop (the exchange pauses the sim)
	if not g.smoke and g.get("home") != null and g.paused and g.get("exchange") != null and g.exchange.node != null:
		g.home.step(dt)

## A scene whose Suit HUD already carries the Wristlink route (derelict
## combat): the chip would sit under its weapon block, so it stays hidden.
func _suit_up() -> bool:
	var sc = g.get("scenes")
	var n = sc.mode_node if sc != null else null
	return n != null and n.get("suit") != null
