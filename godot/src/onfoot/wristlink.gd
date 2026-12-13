extends CanvasLayer
## Wristlink (v0.25, ticket #94): the mission board from anywhere. Press Tab
## (rebindable, "wristlink") or the HUD's WRISTLINK button. Flying, it opens
## as your ship's console; on foot (your base, a hangar, the high street, a
## derelict) it's the terminal on your wrist. Either way it shows the same
## on-foot contracts as the Contract Hub and the Back Room (ground.gd), your
## deliveries on their way to your base (home.gd), the galaxy map and (v0.27)
## your records: the codex and achievements (src/ui/win_codex.gd).
##
## The layer also keeps base deliveries landing while the space simulation
## is paused inside an exchange.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Style := preload("res://src/ui/ui_style.gd")

var g
var panel = null                # the open Board, or null
var map = null                  # the open MapOverlay, or null
var records = null              # the open records overlay (codex and achievements), or null
var inv = null                  # v0.35: the open personal inventory panel, or null
var inv_chip: Button            # on-foot inventory shortcut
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
	chip.pressed.connect(toggle)
	chip.visible = false
	add_child(chip)
	inv_chip = Button.new()
	inv_chip.text = "INVENTORY  " + g.controls.prompt("inventory")
	inv_chip.focus_mode = Control.FOCUS_NONE
	if g.ui != null:
		inv_chip.theme = g.ui.theme_res
	inv_chip.pressed.connect(toggle_inventory)
	inv_chip.visible = false
	add_child(inv_chip)

## Somewhere on foot (a scene covers the space view).
func on_foot() -> bool:
	if g.get("scenes") != null and g.scenes.in_mode():
		return true
	return g.get("exchange") != null and g.exchange.node != null

func is_open() -> bool:
	return panel != null and is_instance_valid(panel)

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
		open()

func open(tab := "legal") -> bool:
	if not can_open():
		return false
	if is_open():
		panel.tab = tab
		panel.rebuild()
		return true
	if not on_foot():
		g.ui.close()
	panel = Board.new(g, self, tab)
	add_child(panel)
	panel.closed.connect(func(): panel = null)
	g.audio.play("tick", Vector2.ZERO)
	return true

func close():
	if is_open():
		panel.close()
	panel = null

## The galaxy map: the game's own window in space, an overlay on foot.
func open_map():
	if not on_foot() and g.ui != null:
		close()
		g.ui.open("galaxy")
		return
	if map != null and is_instance_valid(map):
		return
	map = MapOverlay.new(g)
	add_child(map)
	map.tree_exited.connect(func(): map = null)

## Records (v0.27): the codex and achievements, an overlay on foot (the
## command window's RECORDS hub in space). toggle: close it if it's open.
func open_records(page := "codex", toggle := false):
	if not on_foot() and g.ui != null:
		close()
		if toggle:
			g.ui.toggle(page)
		else:
			g.ui.open(page)
		return
	if records != null and is_instance_valid(records):
		if toggle:
			records.queue_free()
			records = null
		else:
			records.page = page
			records.rebuild()
		return
	close()
	records = preload("res://src/ui/win_codex.gd").Overlay.new(g, page)
	add_child(records)
	records.tree_exited.connect(func(): records = null)

## v0.35 personal inventory, open almost anywhere: on foot (a site, a
## hangar, the high street, your base) it's a side panel over the game,
## which keeps running; flying, it's the Ship window's Inventory tab.
func inventory_open() -> bool:
	return inv != null and is_instance_valid(inv)

func toggle_inventory():
	if inventory_open():
		inv.close()
		inv = null
		return
	if not can_open():
		return
	if not on_foot():
		if g.ui != null:
			g.ui.toggle("inventory")
		return
	close()
	inv = preload("res://src/ui/win_inventory.gd").SidePanel.new(g, "body")
	add_child(inv)
	inv.closed.connect(func(): inv = null)
	g.audio.play("panel", Vector2.ZERO, -4.0)

## _input, not _unhandled_input: Tab would otherwise go to the GUI's focus
## navigation whenever a button has focus.
func _input(e: InputEvent):
	if g == null or g.S.is_empty() or g.ui == null or str(g.ui.capture) != "":
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		return
	if g.controls.hit(e, "wristlink"):
		toggle()
		get_viewport().set_input_as_handled()
	elif on_foot() and g.controls.hit(e, "inventory"):
		toggle_inventory()
		get_viewport().set_input_as_handled()
	elif on_foot() and can_open() and g.controls.hit(e, "win_codex"):
		open_records("codex", true)
		get_viewport().set_input_as_handled()

func _process(dt: float):
	if g == null or g.S.is_empty():
		return
	var vs := get_viewport().get_visible_rect().size
	chip.visible = on_foot() and not is_open() and not (g.get("scenes") != null and g.scenes.busy())
	if chip.visible:
		chip.text = "WRISTLINK  " + g.controls.prompt("wristlink")
		chip.reset_size()
		chip.position = Vector2(vs.x - chip.size.x - 16.0, vs.y - chip.size.y - 12.0)
	inv_chip.visible = chip.visible and not inventory_open()
	if inv_chip.visible:
		inv_chip.text = "INVENTORY  " + g.controls.prompt("inventory")
		inv_chip.reset_size()
		inv_chip.position = Vector2(chip.position.x - inv_chip.size.x - 8.0, chip.position.y)
	# deliveries keep landing while you shop (the exchange pauses the sim)
	if not g.smoke and g.get("home") != null and g.paused and g.get("exchange") != null and g.exchange.node != null:
		g.home.step(dt)

## The board: tabs for legal contracts, the back room, deliveries and the map.
class Board extends CharPanels.Base:
	var host
	var tab := "legal"

	func _init(game, h, t := "legal"):
		host = h
		tab = t
		super(game, null)

	func accent() -> Color:
		return Color("#2ab8d0")

	func rebuild():
		clear()
		var console: bool = not host.on_foot()
		heading("SHIP CONSOLE" if console else "WRISTLINK", "Mission board, deliveries and the map, wherever you are.")
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 3)
		for tdef in [["legal", "Contracts"], ["illegal", "Back room"], ["deliveries", "Deliveries"]]:
			var key: String = tdef[0]
			var b: Button = g.ui.btn(tdef[1], func():
				tab = key
				rebuild(), false, "", 8)
			if key == tab:
				b.add_theme_color_override("font_color", g.ui.C_GOLD)
			tabs.add_child(b)
		tabs.add_child(g.ui.btn("Map", func(): host.open_map(), false, "Galaxy map", 8))
		tabs.add_child(g.ui.btn("Records", func(): host.open_records("codex"), false, "Codex and achievements  " + g.controls.prompt("win_codex"), 8))
		box.add_child(tabs)
		box.add_child(HSeparator.new())
		match tab:
			"deliveries":
				build_deliveries()
			_:
				build_contracts(tab)
		box.add_child(g.ui.btn("Close  " + g.controls.prompt("wristlink"), close))

	func build_contracts(key: String):
		var gr = g.get("ground")
		if gr == null:
			box.add_child(g.ui.lbl("No contracts today.", 8, g.ui.C_DIM))
			return
		if key == "illegal" and gr.hidden_lock() != "":
			box.add_child(g.ui.wrap_lbl(str(gr.hidden_lock()), 8, g.ui.C_BAD, 300))
			return
		var act: Dictionary = gr.active()
		if not act.is_empty():
			box.add_child(g.ui.lbl("ACTIVE CONTRACT", 8, accent().lightened(0.4)))
			box.add_child(g.ui.title_lbl(str(act.name).to_upper(), 16, Color.WHITE))
			box.add_child(g.ui.wrap_lbl(gr.where_text(act), 8, g.ui.C_TEXT, 300))
			box.add_child(g.ui.btn("Abandon contract", func():
				gr.abandon()
				rebuild()))
			box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("Offers in this system" if key == "legal" else "Hidden sources in this system", 8, g.ui.C_DIM))
		for m in gr.offers(key):
			var mm: Dictionary = m
			box.add_child(g.ui.title_lbl(str(mm.name).to_upper(), 16, Color("#ffcf4a") if bool(mm.illegal) else Color.WHITE))
			box.add_child(g.ui.wrap_lbl(str(mm.desc), 8, g.ui.C_DIM, 300))
			box.add_child(g.ui.lbl("%s CR · %s · threat %s" % [g.fmt(float(mm.reward)), gr.place_name(mm), "■".repeat(int(mm.tier))], 8, g.ui.C_GOLD))
			box.add_child(g.ui.btn("Accept", func():
				if gr.accept(str(mm.id)):
					g.notify("Contract accepted: " + str(mm.name), Color("#8fe07a"))
				rebuild(), not act.is_empty()))
			box.add_child(HSeparator.new())

	func build_deliveries():
		var hm = g.get("home")
		if hm == null:
			return
		box.add_child(g.ui.wrap_lbl("Shops can send what you buy to your base: press " + g.controls.prompt("deliver") + " at a display to switch delivery on. Guns and armour land in the armoury, everything else in storage.", 8, g.ui.C_DIM, 300))
		box.add_child(g.ui.btn("Deliver to base: %s" % ("ON" if hm.deliver_on() else "OFF"), func():
			hm.toggle_deliver()
			rebuild()))
		var os: Array = hm.orders()
		if os.is_empty():
			box.add_child(g.ui.lbl("Nothing on its way.", 8, g.ui.C_DIM))
		for o in os:
			box.add_child(g.ui.lbl("%s  ·  lands in %s" % [str(o.name), hm.eta_text(float(o.eta))], 8, g.ui.C_TEXT))
		box.add_child(g.ui.lbl("Delivered so far: %d" % int(hm.st().delivered), 8, g.ui.C_DIM))

	func _process(dt: float):
		super(dt)
		if tab == "deliveries" and Engine.get_process_frames() % 30 == 0:
			rebuild()

## Full-screen galaxy map for when the space HUD is hidden (on foot).
class MapOverlay extends Control:
	var g

	func _init(game):
		g = game
		set_anchors_preset(Control.PRESET_FULL_RECT)
		theme = g.ui.theme_res
		var bgp := PanelContainer.new()
		bgp.add_theme_stylebox_override("panel", Style.panel(Color("#2ab8d0"), 12.0, Color("#2ab8d0")))
		bgp.set_anchors_preset(Control.PRESET_FULL_RECT)
		bgp.anchor_left = 0.04
		bgp.anchor_right = 0.96
		bgp.anchor_top = 0.06
		bgp.anchor_bottom = 0.94
		add_child(bgp)
		var v := VBoxContainer.new()
		bgp.add_child(v)
		var top := HBoxContainer.new()
		top.add_child(g.ui.title_lbl("GALAXY MAP", 16, Color.WHITE))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		top.add_child(g.ui.btn("Close  " + ("[B]" if g.controls.shown_device() == "pad" else "[Esc]"), queue_free))
		add_to_group("pad_surface")    # a pad drives its buttons (controls.gd)
		v.add_child(top)
		var gm: Control = g.ui.Galaxy.new(g)
		gm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gm.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gm.custom_minimum_size = Vector2(400, 300)
		v.add_child(gm)

	func _unhandled_input(e: InputEvent):
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			queue_free()
			get_viewport().set_input_as_handled()
