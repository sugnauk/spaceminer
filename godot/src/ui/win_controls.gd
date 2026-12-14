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
