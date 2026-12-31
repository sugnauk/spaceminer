extends Control
## Front-end menus in the neon style: the title screen shown at launch and
## the pause card shown on Esc. The title screen sits over the live game
## world (the camera hangs in the tilted orbital view while it is up), and the
## pause card floats over a dimmed screen. Settings and Achievements open in
## the normal command window and return here when closed.

const Kit := preload("res://src/ui/ui_kit.gd")
const Style = preload("res://src/ui/ui_style.gd")
const Page = preload("res://src/ui/page_kit.gd")

var g
var ui
var mode := ""          # "", "title" or "pause"
var quit_unsaved := false   # Save and quit failed once: the next press leaves anyway
var back := ""          # menu to return to when a window opened from here closes
var on_start: Callable  # called once when the title screen is dismissed
var hidden_hud: Array = []
var shade: ColorRect
var holder: Control
var focus_first: Button
var fade := 0.0
var built_for := 0.0    # height of the view the title screen was laid out for

func _init(game, owner_ui):
	g = game
	ui = owner_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	resized.connect(func():
		if visible and mode == "title" and absf(size.y - built_for) > 1.0:
			_build())

func active() -> bool:
	return mode != ""

## True while the title screen, or a window opened from it, is up.
func title_active() -> bool:
	return mode == "title" or back == "title"

# ------------------------------------------------------------------ title

## Show the title screen. `cb` runs once when the player continues or starts.
func show_title(cb: Callable):
	on_start = cb
	mode = "title"
	_hide_hud(true)
	_build()

func _start():
	g.audio.play("swoop", Vector2.ZERO, -2.0)
	mode = ""
	visible = false
	_hide_hud(false)
	if on_start.is_valid():
		var cb := on_start
		on_start = Callable()
		cb.call()

# ------------------------------------------------------------------ pause

func show_pause():
	mode = "pause"
	ui.menu = true
	_build()

## Save now, and what to say about it.
func save_text() -> String:
	if g.save_now():
		return "Game saved"
	return g.save_block() if g.save_block() != "" else "The game couldn't be saved. Your last save is still there: check that the disk isn't full"

func resume():
	mode = ""
	visible = false
	ui.menu = false

## A window (Settings, Achievements) opened from a menu: hide
## the menu and come back to it when that window closes.
func open_window(t: String):
	back = mode
	visible = false
	if mode == "pause":
		ui.menu = false
	mode = ""
	ui.open(t)

## Called by the UI when a command window closes.
func window_closed():
	if back == "":
		return
	var b := back
	back = ""
	if b == "title":
		mode = "title"
		_build()
	elif b == "pause":
		show_pause()

# ---------------------------------------------------------------- layout

func _hide_hud(on: bool):
	if on:
		hidden_hud.clear()
		for c in ui.root.get_children():
			if c == self or c == ui.win or c == ui.modal or c == ui.flash_rect:
				continue
			if c is CanvasItem and c.visible:
				hidden_hud.append(c)
				c.visible = false
		if ui.touch_ctrl and ui.touch_ctrl.visible:
			hidden_hud.append(ui.touch_ctrl)
			ui.touch_ctrl.visible = false
	else:
		for c in hidden_hud:
			if is_instance_valid(c):
				c.visible = true
		hidden_hud.clear()

func _build():
	for c in get_children():
		remove_child(c)
		c.queue_free()
	visible = true
	fade = 0.0
	modulate.a = 0.0
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	if mode == "title":
		_build_title()
	else:
		_build_pause()
	if focus_first and not g.touch:
		var f := focus_first
		(func():
			if is_instance_valid(f) and f.is_inside_tree() and f.is_visible_in_tree():
				f.grab_focus()).call_deferred()

func _process(dt: float):
	if visible and fade < 1.0:
		fade = minf(1.0, fade + dt * 4.0)
		modulate.a = fade

## Left-hand column over a dark gradient; the world shows on the right.
func _build_title():
	shade.color = Color(0, 0, 0, 0)
	var grad := TextureRect.new()
	grad.texture = _side_gradient()
	grad.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	grad.anchor_right = 0.62
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)
	holder = VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	# the logo is as wide as the buttons under it, and the column fits the
	# height of the view: a phone has 360 units of it, a small window 540
	var tall: float = size.y if size.y > 0.0 else 540.0
	var small := tall < 450.0
	var w := clampf(tall * 0.52, 260.0, 440.0)
	built_for = tall
	holder.offset_left = 64
	holder.offset_right = 64 + w
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_theme_constant_override("separation", 6 if small else 8)
	add_child(holder)
	holder.add_child(ui.logo_rect(w))
	var tag: Label = ui.lbl("EXPLORE   ·   TRADE   ·   FIGHT   ·   GO ROGUE", 8, ui.C_CYAN)
	tag.add_theme_font_override("font", ui.ui_caps)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.visible = not small      # wider than a phone's buttons
	holder.add_child(tag)
	if not small:
		holder.add_child(ui.spacer(6))
	var has_save: bool = FileAccess.file_exists(g.saver.here())
	if not g.saver.newer.is_empty():
		holder.add_child(ui.wrap_lbl("Your save is from a newer version of the game, so it can't be opened here. It has not been changed: update the game to play it. " +
			("Continue plays the game you started on this version." if has_save else "Until then you can start a new game, which is saved separately."), 8, Color("#ffce69"), w))
		holder.add_child(ui.spacer(6))
	focus_first = null
	if has_save:
		var bits := _save_summary().split("  •  ")
		holder.add_child(_menu_btn("CONTINUE", "play", "%s  •  %s" % [bits[0], bits[1]], func(): _start(), true))
		holder.add_child(_menu_btn("NEW GAME", "race", "", func(): ui.confirm_fresh()))
	else:
		holder.add_child(_menu_btn("START", "play", "", func(): _start(), true))
	holder.add_child(_menu_btn("SETTINGS", "gear", "", func(): open_window("settings")))
	if OS.get_name() != "Web":
		holder.add_child(_menu_btn("QUIT", "power", "", func(): get_tree().quit()))
	if not small:
		holder.add_child(ui.spacer(12))
	var hint: Label = ui.lbl(("A to continue  •  Start for settings" if g.controls.shown_device() == "pad" else "Enter to continue  •  Esc for settings") if not g.touch else "Tap a button to begin", 8, ui.C_DIM)
	hint.visible = not small     # no height left for it with a save's four buttons
	holder.add_child(hint)
	# version, bottom-left; bottom-right on a phone, clear of the buttons
	var ver: Label = ui.lbl(g.version_label(), 8, Color(ui.C_DIM, 0.8))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(64, -28)
	if small:
		ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
		ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)

## Centred glass pane over the dimmed game: actions on the left, your ship
## and career so far on the right.
func _build_pause():
	shade.color = Color(0.0, 0.015, 0.04, 0.66)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Kit.sheet(true, Color(0, 0, 0, 0), 28.0))
	cc.add_child(card)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	card.add_child(page)
	page.add_child(ui.title_lbl("PAUSED", 32, Color.WHITE))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	page.add_child(cols)
	holder = VBoxContainer.new()
	holder.custom_minimum_size.x = 320
	holder.add_theme_constant_override("separation", 9)
	cols.add_child(holder)
	focus_first = null
	holder.add_child(_menu_btn("RESUME", "play", "", func(): resume(), true))
	holder.add_child(_menu_btn("SETTINGS", "gear", "", func(): open_window("settings")))
	holder.add_child(_menu_btn("ACHIEVEMENTS", "trophy", "", func(): open_window("achievements")))
	holder.add_child(_menu_btn("START FRESH", "race", "", func(): ui.confirm_fresh()))
	holder.add_child(_menu_btn("SAVE GAME", "save", "", func():
		if g.page_saver != null and g.save_now():
			# saved once it has reached the browser, not before
			g.page_saver.keep(g.saver.here(), func(ok: bool): g.notify("Game saved" if ok else g.page_saver.LOST, ui.C_GOOD if ok else ui.C_BAD))
		else:
			g.notify(save_text(), ui.C_BAD if g.saver.failed else Color("#ffb347") if g.save_block() != "" else ui.C_GOOD)
		resume()))
	if OS.get_name() != "Web":
		holder.add_child(_menu_btn("SAVE AND QUIT", "power", "", func():
			g.save_now()
			if g.saver.failed and not quit_unsaved:
				quit_unsaved = true
				g.notify("The game couldn't be saved, so it is still running. Free some disk space, or press Save and quit again to leave without saving", ui.C_BAD)
				return
			get_tree().quit()))
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	cols.add_child(side)
	var px := Vector2(360, 196)
	var thumb: Texture2D = g.vworld.hull_thumb(int(g.S.hull_id), Vector2i(px * 1.5)) if g.vworld else null
	side.add_child(Page.plate(ui.vicon(thumb, px), Style.NEON, px + Vector2(8, 8)))
	side.add_child(ui.spacer(4))
	side.add_child(ui.title_lbl(str(g.db.hull(int(g.S.hull_id)).get("name", "")).to_upper(), 16, Color.WHITE))
	side.add_child(ui.lbl(str(g.db.planets[int(g.S.current)].name), 8, ui.C_DIM))
	side.add_child(ui.spacer(8))
	var t := int(g.S.play_time)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	for s in [["Credits", g.fmt(float(g.S.credits))], ["Play time", "%dh %02dm" % [t / 3600, t / 60 % 60]], ["Rocks mined", str(int(g.S.stats.rocks))]]:
		var v: Label = ui.lbl(s[1], 16, Color.WHITE)
		v.add_theme_font_override("font", ui.ui_bold)
		var c: VBoxContainer = ui.vbox([ui.lbl(s[0], 8, ui.C_DIM), v])
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(c)
	side.add_child(stats)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(fill)
	side.add_child(ui.lbl(g.version_label(), 8, Color(ui.C_DIM, 0.7)))

## Big menu button: voxel icon and caps label on the left, an optional dim
## subtitle on the right, lit ice white when hovered or focused.
func _menu_btn(text: String, icon: String, sub: String, cb: Callable, first := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = Style.icon(icon, ui.C_ACC, 2)
	b.add_theme_constant_override("h_separation", 12)
	b.custom_minimum_size = Vector2(0, 40 if mode == "title" and size.y < 450.0 else 44)
	b.add_theme_font_override("font", ui.ui_caps)
	b.add_theme_font_size_override("font_size", ui.fs(16) - (2 if mode == "title" else 5))
	b.add_theme_color_override("font_color", Color.WHITE)
	for k in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Style.INK)
	b.add_theme_stylebox_override("normal", Style.button("normal", ui.C_ACC, 16.0))
	b.add_theme_stylebox_override("hover", Style.button("pressed", ui.C_ACC, 16.0))
	b.add_theme_stylebox_override("focus", Style.button("pressed", ui.C_ACC, 16.0))
	b.add_theme_stylebox_override("pressed", Style.button("pressed", ui.C_ACC, 16.0))
	b.focus_mode = Control.FOCUS_ALL
	if sub != "":
		var s: Label = ui.lbl(sub, 8, ui.C_DIM)
		s.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		s.offset_right = -16
		s.offset_left = -300
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s.clip_text = true
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.focus_entered.connect(func(): ui.font_col(s, Style.STEEL))
		b.focus_exited.connect(func(): ui.font_col(s, ui.C_DIM))
		b.add_child(s)
	b.pressed.connect(func():
		g.audio.play("tick", Vector2.ZERO)
		cb.call())
	b.mouse_entered.connect(func():
		if b.is_inside_tree():
			b.grab_focus())
	if first:
		focus_first = b
	return b

## "Kestrel • 240.8K CR • 3h 12m" for the Continue button.
func _save_summary() -> String:
	var hull: Dictionary = g.db.data.HULLS[int(g.S.hull_id)] if int(g.S.hull_id) < g.db.data.HULLS.size() else {}
	var t := int(g.S.play_time)
	return "%s  •  ₢%s  •  %dh %02dm" % [str(hull.get("name", "Prospector")), g.fmt(float(g.S.credits)), t / 3600, t / 60 % 60]

## Horizontal fade from near-black on the left to clear on the right.
func _side_gradient() -> Texture2D:
	var gr := Gradient.new()
	gr.set_color(0, Color(0.0, 0.015, 0.035, 0.94))
	gr.set_color(1, Color(0.0, 0.015, 0.035, 0.0))
	gr.add_point(0.55, Color(0.0, 0.015, 0.035, 0.78))
	var t := GradientTexture2D.new()
	t.gradient = gr
	t.width = 256
	t.height = 4
	return t

func _input(e):
	if not visible or mode == "":
		return
	if ui.modal.visible:
		return
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if mode == "pause":
			resume()
		else:
			open_window("settings")
