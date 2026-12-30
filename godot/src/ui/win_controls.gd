extends RefCounted
## Settings > Controls (v0.26): flight assist, controller options and every
## action by category with its keyboard/mouse and pad binding. Click (or
## press A on) a binding, then press the new key or button; Esc cancels.
## Clashes are flagged on the row and listed at the top; each row can go
## back to its default, or everything at once. Bindings live in the user
## settings file (g.controls, src/core/controls.gd), not the game save.

static func build(ui, g):
	var c = g.controls
	var body: VBoxContainer = ui.body
	body.add_child(ui.check("Flight assist", "assist", c.fill("Arcade handling (on) or decoupled (off): momentum carries you on, flip and burn to stop. Also on the pilot console ({quick_menu}) in flight."), true))
	body.add_child(ui.check("Double tap to roll", "tap_roll", c.fill("In flight, tap a direction twice to roll that way. {ship_roll} rolls either way."), true))
	var pmodes := ["auto", "kb", "pad"]
	body.add_child(ui.setting_row("Button prompts", "Which keys or buttons hints show. Auto follows the last device you used.", ui.option(["Auto", "Keyboard", "Controller"], maxi(0, pmodes.find(str(g.settings.get("prompts", "auto")))), func(i):
		g.settings.prompts = pmodes[i]
		g.saver.save_settings())))
	body.add_child(ui.slider("Stick deadzone", "deadzone", 0.05, 0.6, "How far a stick moves before it counts. Raise it if your ship or character drifts."))
	body.add_child(ui.slider("Stick sensitivity", "pad_sens", 0.5, 2.0, "Above 100% a part-tilted stick gives full thrust and walking speed sooner"))
	var pads: Array = Input.get_connected_joypads()
	var pad_txt := "No controller found. Plug one in or press a button on it (browsers need a press first)." if pads.is_empty() else "Controller: " + Input.get_joy_name(int(pads[0])) + ("" if pads.size() == 1 else "  (+%d more)" % (pads.size() - 1))
	body.add_child(ui.wrap_lbl(pad_txt, 8, ui.C_CYAN if not pads.is_empty() else ui.C_DIM, 640))
	body.add_child(ui.wrap_lbl("Click a binding, then press the new key, mouse button or pad button. Esc cancels. With a pad: the d-pad or left stick moves through menus, A chooses, B goes back, LB and RB change tabs.", 8, ui.C_DIM, 640))
	var clash: Array = c.all_conflicts("kb") + c.all_conflicts("pad")
	if not clash.is_empty():
		var lines: Array = []
		for p in clash:
			lines.append("%s and %s" % [str(c.by_id[p[0]].name), str(c.by_id[p[1]].name)])
		body.add_child(ui.wrap_lbl("Clashing bindings: " + "; ".join(lines), 8, ui.C_BAD, 640))
	# v0.205 (UI overhaul stage 7): every key at a glance on a keyboard
	body.add_child(ui.header("Keyboard map"))
	var km := KeyMap.new(g, ui.ui_bold)
	body.add_child(km)
	var leg := HBoxContainer.new()
	leg.add_theme_constant_override("separation", 16)
	for x in KeyMap.LEGEND:
		var sw := ColorRect.new()
		sw.color = x[1]
		sw.custom_minimum_size = Vector2(12, 12)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		leg.add_child(ui.hbox([sw, ui.lbl(str(x[0]), 8, ui.C_DIM)]))
	leg.add_child(ui.lbl("Hover a key to see what it does.", 8, ui.C_DIM))
	body.add_child(leg)
	body.add_child(ui.setting_row("Reset controls", "Every key and button back to the defaults", ui.btn("Reset all", func(): c.reset_all(), false, "", 8)))
	for cat in c.CATS:
		body.add_child(ui.spacer(4))
		body.add_child(ui.header(cat))
		var head := HBoxContainer.new()
		var hn: Label = ui.lbl("Action", 8, ui.C_DIM)
		hn.custom_minimum_size.x = 230
		var hk: Label = ui.lbl("Keyboard / mouse", 8, ui.C_DIM)
		hk.custom_minimum_size.x = 130
		var hp: Label = ui.lbl("Controller", 8, ui.C_DIM)
		hp.custom_minimum_size.x = 110
		head.add_child(hn)
		head.add_child(hk)
		head.add_child(hp)
		body.add_child(head)
		for d in c.defs:
			if str(d.cat) != cat:
				continue
			body.add_child(row(ui, c, str(d.id), str(d.name)))

static func row(ui, c, a: String, nm: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l: Label = ui.lbl(nm, 8)
	l.custom_minimum_size.x = 230
	h.add_child(l)
	var clash: Array = []
	for dev in ["kb", "pad"]:
		var cap: bool = str(ui.capture) == dev + ":" + a
		var txt: String = ("Press a key…" if dev == "kb" else "Press a button…") if cap else c.binding_text(a, dev)
		var b: Button = ui.btn(txt, func(): c.begin_capture(a, dev), false, "Rebind " + nm, 8)
		b.custom_minimum_size.x = 130 if dev == "kb" else 110
		b.clip_text = true
		var mine: Array = c.conflicts(a, dev)
		if cap:
			b.add_theme_color_override("font_color", ui.C_ACC)
		elif not mine.is_empty():
			b.add_theme_color_override("font_color", ui.C_BAD)
		elif c.bindings(a, dev).is_empty():
			b.add_theme_color_override("font_color", ui.C_DIM)
		for o in mine:
			if not clash.has(o):
				clash.append(o)
		h.add_child(b)
	if c.customised(a, "kb") or c.customised(a, "pad"):
		h.add_child(ui.btn("Default", func(): c.reset(a), false, "Back to the default bindings", 8))
	if not clash.is_empty():
		var names: Array = []
		for o in clash:
			names.append(str(c.by_id[o].name))
		h.add_child(ui.lbl("clashes with " + ", ".join(names), 8, ui.C_BAD))
	return h


## The keyboard map: a drawn keyboard where each bound key glows in the
## colour of where it works (flight, on foot, both, or everywhere), with the
## actions in its tooltip. Built from the live bindings, so rebinds show.
class KeyMap extends Control:
	const ROWS := [
		[["Esc", KEY_ESCAPE, 1.2], ["F1", KEY_F1, 1.0], ["F2", KEY_F2, 1.0], ["F3", KEY_F3, 1.0], ["F4", KEY_F4, 1.0], ["F5", KEY_F5, 1.0], ["F6", KEY_F6, 1.0], ["F7", KEY_F7, 1.0], ["F8", KEY_F8, 1.0], ["F9", KEY_F9, 1.0], ["F10", KEY_F10, 1.0], ["F11", KEY_F11, 1.0], ["F12", KEY_F12, 1.0]],
		[["`", KEY_QUOTELEFT, 1.0], ["1", KEY_1, 1.0], ["2", KEY_2, 1.0], ["3", KEY_3, 1.0], ["4", KEY_4, 1.0], ["5", KEY_5, 1.0], ["6", KEY_6, 1.0], ["7", KEY_7, 1.0], ["8", KEY_8, 1.0], ["9", KEY_9, 1.0], ["0", KEY_0, 1.0], ["-", KEY_MINUS, 1.0], ["=", KEY_EQUAL, 1.0], ["Back", KEY_BACKSPACE, 1.8]],
		[["Tab", KEY_TAB, 1.4], ["Q", KEY_Q, 1.0], ["W", KEY_W, 1.0], ["E", KEY_E, 1.0], ["R", KEY_R, 1.0], ["T", KEY_T, 1.0], ["Y", KEY_Y, 1.0], ["U", KEY_U, 1.0], ["I", KEY_I, 1.0], ["O", KEY_O, 1.0], ["P", KEY_P, 1.0], ["[", KEY_BRACKETLEFT, 1.0], ["]", KEY_BRACKETRIGHT, 1.0], ["Enter", KEY_ENTER, 1.4]],
		[["Caps", KEY_CAPSLOCK, 1.7], ["A", KEY_A, 1.0], ["S", KEY_S, 1.0], ["D", KEY_D, 1.0], ["F", KEY_F, 1.0], ["G", KEY_G, 1.0], ["H", KEY_H, 1.0], ["J", KEY_J, 1.0], ["K", KEY_K, 1.0], ["L", KEY_L, 1.0], [";", KEY_SEMICOLON, 1.0], ["'", KEY_APOSTROPHE, 1.0], ["#", KEY_BACKSLASH, 1.0], ["", 0, 1.1]],
		[["Shift", KEY_SHIFT, 2.2], ["Z", KEY_Z, 1.0], ["X", KEY_X, 1.0], ["C", KEY_C, 1.0], ["V", KEY_V, 1.0], ["B", KEY_B, 1.0], ["N", KEY_N, 1.0], ["M", KEY_M, 1.0], [",", KEY_COMMA, 1.0], [".", KEY_PERIOD, 1.0], ["/", KEY_SLASH, 1.0], ["", 0, 2.6]],
		[["Ctrl", KEY_CTRL, 1.5], ["Alt", KEY_ALT, 1.3], ["Space", KEY_SPACE, 6.2], ["Alt", KEY_ALT, 1.3], ["Ctrl", KEY_CTRL, 1.5], ["", 0, 0.6], ["←", KEY_LEFT, 1.0], ["↑", KEY_UP, 1.0], ["↓", KEY_DOWN, 1.0], ["→", KEY_RIGHT, 1.0]],
	]
	const FLIGHT := Color("#56d8ff")
	const FOOT := Color("#f29ac9")
	const BOTH := Color("#eef2f6")
	const ANY := Color("#b48cff")
	const LEGEND := [["Flight", FLIGHT], ["On foot", FOOT], ["Both", BOTH], ["Everywhere and menus", ANY]]
	const FOOT_CTX := ["foot", "combat", "hangar", "shop", "decor"]
	var g
	var font: Font
	var acts := {}         # keycode -> [action names]
	var cols := {}         # keycode -> colour
	var rects: Array = []  # [Rect2, keycode, label]
	const U := 38.0

	func _init(game, f: Font):
		g = game
		font = f
		custom_minimum_size = Vector2(15.4 * U + 12.0, ROWS.size() * (U + 4.0) + 6.0)
		mouse_filter = Control.MOUSE_FILTER_PASS
		_scan()

	func _scan():
		var where := {}
		for d in g.controls.defs:
			for sp in g.controls.bindings(str(d.id), "kb"):
				var sps := str(sp)
				if not sps.begins_with("k"):
					continue
				var kc := int(sps.substr(1))
				if not acts.has(kc):
					acts[kc] = []
					where[kc] = {}
				acts[kc].append(str(d.name))
				var ctx := str(d.ctx)
				var k := "flight" if ctx == "flight" else ("foot" if ctx in FOOT_CTX else "any")
				where[kc][k] = true
		for kc in where:
			var w: Dictionary = where[kc]
			if w.has("flight") and w.has("foot"):
				cols[kc] = BOTH
			elif w.has("flight"):
				cols[kc] = FLIGHT
			elif w.has("foot"):
				cols[kc] = FOOT
			else:
				cols[kc] = ANY

	func _draw():
		rects.clear()
		var y := 3.0
		for row in ROWS:
			var x := 6.0
			for k in row:
				var w := float(k[2]) * U - 4.0
				var rc := Rect2(Vector2(x, y), Vector2(w, U - 4.0))
				x += float(k[2]) * U
				if int(k[1]) == 0:
					continue
				rects.append([rc, int(k[1]), str(k[0])])
				var kc := int(k[1])
				var on: bool = cols.has(kc)
				var c: Color = cols.get(kc, Color(0.5, 0.56, 0.64))
				draw_rect(rc, Color(c.r, c.g, c.b, 0.2) if on else Color(0.07, 0.1, 0.14, 0.9))
				draw_rect(rc, Color(c.r, c.g, c.b, 0.9) if on else Color(1, 1, 1, 0.12), false, 1.5 if on else 1.0)
				draw_string(font, rc.position + Vector2(5, 15), str(k[0]), HORIZONTAL_ALIGNMENT_LEFT, w - 6.0, 11, Color.WHITE if on else Color(1, 1, 1, 0.35))
				if on:
					var n: int = acts[kc].size()
					draw_string(font, rc.position + Vector2(5, rc.size.y - 5.0), _short(str(acts[kc][0])) + (" +%d" % (n - 1) if n > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, w - 6.0, 8, c.lightened(0.3))
			y += U + 4.0

	func _short(t: String) -> String:
		var s := t.split(" (")[0].split(" / ")[0].split(":")[0]
		return s

	func _get_tooltip(at: Vector2) -> String:
		for r in rects:
			if (r[0] as Rect2).has_point(at):
				var kc := int(r[1])
				if acts.has(kc):
					return str(r[2]) + ": " + ", ".join(acts[kc])
				return str(r[2]) + ": not bound"
		return ""
