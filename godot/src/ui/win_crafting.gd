extends RefCounted
## The crafting bench's screen, opened at a crafting spot (home workshop,
## galley, ship's bench, station or city fabricator). Blueprints on the left
## as picture cards, the piece turning in the middle with what it changes,
## its materials and BUILD on the right, the queue along the bottom.
## Mods also have their finish metal to pick, and your own bench's next arm
## to buy. The Take apart page lists spare guns and armour instead.
## Blueprints you don't have are listed too, dimmed, with where they come
## from (and a price at a fabricator). The data and rules are in
## src/careers/crafting.gd.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Page := preload("res://src/ui/page_kit.gd")
const ItemView := preload("res://src/ui/item_view.gd")
const Refit := preload("res://src/core/refit.gd")

const STAT_NAMES := {"rate": "Gun fire rate", "speed": "Top speed", "turn": "Agility", "regen": "Shield recharge", "cargo": "Cargo space", "mining": "Mining power", "hull": "Hull strength"}
const MK := ["", "Mk I", "Mk II", "Mk III"]
const BAR_FULL := 0.12           # the bonus that fills a mod's bar

class Bench extends CharPanels.Base:
	var ctx := "workshop"
	var tab := ""
	var pick := ""                # the blueprint in the middle
	var picks := {}               # tab -> the last one looked at there
	var jobs := []                # live queue tiles: [label, bar]
	var queue_n := -1
	var view = null
	var sure := ""                # what a second press takes apart

	func _init(game, r, c := "workshop"):
		ctx = c
		tab = str(_tabs_of(game, c)[0])
		super(game, r)
		add_to_group("full_panel")        # no Wristlink button over it (wristlink.gd)
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		footer.visible = false            # the queue strip has Leave

	static func _tabs_of(game, c: String) -> Array:
		return game.crafting.tabs_for(c)

	func icon_name() -> String:
		return "craft"

	func accent() -> Color:
		return Style.ACCENT

	func cr():
		return g.crafting

	func kiosk_tabs() -> Array:
		return _tabs_of(g, ctx).map(func(k): return [k, str(cr().TAB_NAMES[k])])

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		picks[tab] = pick
		tab = id
		sure = ""
		pick = str(picks.get(id, ""))
		rebuild()

	## Nearly the whole screen, in the middle.
	func layout():
		if frame == null or not is_inside_tree():
			return
		var vs := get_viewport_rect().size
		var m := Vector2(8, 8) if g.touch else Vector2(maxf(16.0, (vs.x - 1500.0) * 0.5), maxf(14.0, (vs.y - 860.0) * 0.5))
		var want := vs - m * 2.0
		if frame.size != want or frame.position != m:
			frame.size = want
			frame.position = m
		if foot_dev != dev_key():
			build_footer()

	func _process(dt: float):
		super(dt)
		var q: Array = cr().st().queue
		if q.size() != queue_n:
			rebuild()
			return
		if not jobs.is_empty() and not q.is_empty() and is_instance_valid(jobs[0][0]):
			var j: Dictionary = cr().current_job()
			jobs[0][0].text = cr().time_text(float(j.left)) + " left"
			jobs[0][1].value = float(j.frac)
			jobs[0][1].queue_redraw()

	# ------------------------------------------------------------ the list

	## The cards of a tab: every blueprint, or for mods one per stat (the
	## next grade worth making).
	func cards() -> Array:
		var kind := ""
		var list: Array = []
		for k in cr().KIND_TAB:
			if cr().KIND_TAB[k] == tab:
				kind = k
				list += cr().of_kind(k)
		if tab == "mods":
			var by := {}
			for b in list:
				if str(b.kind) != "mod":
					by[str(b.key)] = b
				elif not by.has(str(b.stat)):
					by[str(b.stat)] = _next_mk(str(b.stat), list)
			list = by.values()
		var order := {}
		for b in list:
			order[str(b.key)] = [0 if cr().lock(str(b.key), ctx) == "" else (1 if cr().has(str(b.key)) else 2), int(b.get("tier", 1)), order.size()]
		list.sort_custom(func(a, b): return order[str(a.key)] < order[str(b.key)])
		return list

	func _next_mk(stat: String, list: Array) -> Dictionary:
		var on: int = cr().mod_mk(int(g.S.hull_id), stat)
		var grades: Array = list.filter(func(b): return str(b.get("stat", "")) == stat)
		grades.sort_custom(func(a, b): return int(a.mk) < int(b.mk))
		var next := {}
		for b in grades:
			if int(b.mk) <= on:
				continue
			if cr().has(str(b.key)):
				return b
			if next.is_empty():
				next = b
		return next if not next.is_empty() else grades.back()

	func title_of(b: Dictionary) -> String:
		return str(b.name).trim_suffix(" " + MK[int(b.mk)]) if str(b.kind) == "mod" else str(b.name)

	## A card's one-word state and its colour.
	func state_of(b: Dictionary) -> Array:
		var key := str(b.key)
		if str(b.kind) == "mod" and cr().mod_mk(int(g.S.hull_id), str(b.stat)) >= int(b.mk):
			return ["Fitted  ·  " + _fin_name(b), Style.CYAN] if cr().mod_mk(int(g.S.hull_id), str(b.stat)) == int(b.mk) and _fin_name(b) != "" else ["Fitted", Style.CYAN]
		if str(b.kind) == "alien" and not cr().queued(key) and (g.ftech.flown(key) or g.ftech.loose(key) > 0):
			return ["Fitted", Style.CYAN] if g.ftech.flown(key) else ["Ready to fit", Style.GOOD]
		if cr().queued(key) and not str(b.kind) in ["munition", "meal", "gunmod"]:
			return ["Building", Style.CYAN]
		if not cr().has(key):
			return ["No blueprint", Style.DIM]
		var lock: String = cr().lock(key, ctx)
		if lock == "":
			return ["Ready", Style.GOOD]
		if lock.begins_with("Short of") or lock.begins_with("Needs"):
			return ["Needs ingredients" if str(b.kind) == "meal" else "Needs materials", Style.BAD]
		if str(b.kind) == "mod" and int(b.mk) > cr().mk_cap(ctx):
			return ["Needs another arm" if ctx == "workshop" else "Not at this bench", Style.WARN]
		if lock.contains("slots are full"):
			return ["No free slot", Style.WARN]
		return ["Owned" if lock.contains("already") or lock.begins_with("Already") else "Locked", Style.DIM]

	## The metal of the mod that is on for a stat ("" with none).
	func _fin_name(b: Dictionary) -> String:
		return str(Refit.FINISHES.get(cr().mod_fin(int(g.S.hull_id), str(b.stat)), {}).get("name", ""))

	func card(b: Dictionary, w: float) -> Button:
		var st := state_of(b)
		var sub: String = MK[int(b.mk)] + "  ·  " if str(b.kind) == "mod" else ""
		return tile(str(b.key), title_of(b), sub + str(st[0]), st[1], picture(b, _pic_px()), cr().has(str(b.key)), w)

	func _pic_px() -> Vector2:
		return Vector2(44, 44) if g.touch else Vector2(64, 50)

	func tile(key: String, title: String, sub: String, sub_col: Color, pic: Control, owned: bool, w: float) -> Button:
		var ui = g.ui
		var c := Button.new()
		c.focus_mode = Control.FOCUS_NONE
		c.custom_minimum_size = Vector2(w, 58)
		var on := key == pick
		for k in ["normal", "hover", "pressed"]:
			c.add_theme_stylebox_override(k, Kiosk.bar("sel" if on or k != "normal" else "line", Style.ACCENT if on else Style.NEON))
		c.pressed.connect(func():
			pick = key
			sure = ""
			g.audio.play("tick", Vector2.ZERO)
			rebuild())
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not owned:
			pic.modulate = Color(0.45, 0.6, 0.7, 0.45)
		h.add_child(pic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm: Label = ui.lbl(title, 8, Style.WHITE if owned else Style.DIM)
		nm.add_theme_font_override("font", ui.ui_bold)
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.clip_text = true
		v.add_child(nm)
		v.add_child(ui.lbl(sub, 8, sub_col))
		h.add_child(v)
		c.add_child(h)
		c.set_meta("bp", key)
		return c

	## A still picture of a blueprint's item.
	func picture(b: Dictionary, px: Vector2) -> Control:
		return still(cr().model(b), cr().suit_of(b), px)

	func still(m: String, suit: Dictionary, px: Vector2) -> Control:
		if m == "" and not suit.is_empty():
			return ItemView.new(g, "", suit, px, false)
		if m.begins_with("vx_gun_") and Style.gun_pic(m.trim_prefix("vx_gun_")) != null:
			return g.ui.vicon(Style.gun_pic(m.trim_prefix("vx_gun_")), px)
		if m != "" and g.get("vworld") != null and g.vworld != null:
			return g.ui.vicon(g.vworld.thumb(m, Vector2i(int(px.x), int(px.y)), -0.4), px)
		var ic: TextureRect = Style.icon_rect("inventory", 3, Style.CYAN)
		ic.custom_minimum_size = px
		return ic

	# ------------------------------------------------------------- the page

	func rebuild():
		clear()
		jobs = []
		view = null
		queue_n = cr().st().queue.size()
		heading("GALLEY" if ctx == "galley" else "CRAFTING BENCH", "%s  ·  %s  ·  ₢%s" % [str(cr().CTX_NAMES.get(ctx, ctx)), str(g.db.hull(int(g.S.hull_id)).name), g.fmt(float(g.S.credits))])
		if tab == "apart":
			build_apart()
			build_queue()
			return
		var list := cards()
		var b: Dictionary = cr().bp(pick)
		if b.is_empty() or str(cr().KIND_TAB.get(str(b.kind), "")) != tab:
			b = list[0] if not list.is_empty() else {}
			pick = str(b.get("key", ""))
		var side := _side()
		var cols := _cols()
		var left := _column(cols, side)
		for c in list:
			var cd := card(c, side - 14.0)
			left.add_child(cd)
			# a mod of another grade is open: its card stays lit
			if str(b.get("kind", "")) == "mod" and str(c.get("stat", "")) == str(b.stat):
				cd.add_theme_stylebox_override("normal", Kiosk.bar("sel", Style.ACCENT))
		if tab == "parts":
			var hidden: int = cr().parts().size() - list.size()
			if hidden > 0:
				left.add_child(g.ui.wrap_lbl("%d more need materials you haven't found yet" % hidden, 8, Style.DIM, side - 20.0))
		var mid := _mid(cols)
		if b.is_empty():
			mid.add_child(g.ui.lbl("Nothing to make here yet.", 8, Style.DIM))
		else:
			build_piece(mid, b)
			var right := _column(cols, side)
			build_side(right, b, side - 14.0)
			if tab == "mods" and ctx == "workshop":
				bench_box(right, side - 14.0)
		build_queue()

	func _side() -> float:
		return clampf(g.get_viewport().get_visible_rect().size.x * 0.25, 150.0, 300.0)

	func _cols() -> HBoxContainer:
		var cols := HBoxContainer.new()
		cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_theme_constant_override("separation", 12)
		box.add_child(cols)
		return cols

	func _mid(cols: HBoxContainer) -> VBoxContainer:
		var mid := VBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cols.add_child(mid)
		return mid

	func _view(m: String, suit: Dictionary):
		view = ItemView.new(g, m, suit, Vector2(80, 50) if g.touch else Vector2(120, 90))
		view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return view

	## A column that scrolls by itself.
	func _column(host: Control, w: float) -> VBoxContainer:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size.x = w
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		host.add_child(sc)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		sc.add_child(v)
		return v

	## The middle: its name, the model, what it does.
	func build_piece(v: VBoxContainer, b: Dictionary):
		var ui = g.ui
		var nm: Label = ui.lbl(str(b.name), 16, Color.WHITE)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nm)
		var desc := str(b.get("desc", ""))
		if str(b.kind) == "meal":
			var fd: Dictionary = g.personal.FOODS.get(str(b.food), {})
			desc = g.personal.food_text(fd) + " on foot for %d minutes." % int(fd.get("mins", 0))
		if str(b.kind) != "mod" or not g.touch:      # the bars say it
			v.add_child(para(desc, Style.DIM))
		if str(b.kind) == "mod":
			v.add_child(grades(b))
		v.add_child(_view(cr().model(b), cr().suit_of(b) if cr().model(b) == "" else {}))
		match str(b.kind):
			"mod":
				mod_stats(v, b)
			"alien":
				foreign(v, b)
			"part":
				v.add_child(Kiosk.stat_sheet(g, Kiosk.equipment_rows(g, str(b.slot), int(b.eq))))
				var cur := Kiosk.fitted_name(g, str(b.slot))
				if cur != "":
					v.add_child(ui.lbl("Compared with your " + cur, 8, Style.DIM))
			"gunmod":
				var n: int = g.gmods.loose(str(b.mod))
				v.add_child(para("Fit it from a gun's card in your inventory." + (" You have %d loose." % n if n > 0 else ""), Style.GOLD))
			"weapon":
				v.add_child(Kiosk.stat_sheet(g, Kiosk.gun_rows(g, str(b.gun))))
			"munition":
				loads(v)

	## Mk I, II and III of a mod side by side.
	func grades(b: Dictionary) -> HBoxContainer:
		var h := HBoxContainer.new()
		var on: int = cr().mod_mk(int(g.S.hull_id), str(b.stat))
		var list: Array = cr().of_kind("mod").filter(func(q): return str(q.stat) == str(b.stat))
		list.sort_custom(func(a, c): return int(a.mk) < int(c.mk))
		for q in list:
			var key := str(q.key)
			var txt: String = MK[int(q.mk)] + ("  fitted" if int(q.mk) == on else "")
			var bt: Button = g.ui.btn(txt, func():
				pick = key
				sure = ""
				rebuild(), false, "" if cr().has(key) else "No blueprint yet", 8)
			bt.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, key == pick))
			bt.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if key == pick else (Style.TEXT if cr().has(key) else Style.DIM))
			h.add_child(bt)
		return h

	## One stat of your ship from its mods: now, and with this mod on.
	func gain_row(stat: String, now: float, then: float) -> HBoxContainer:
		var ui = g.ui
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var nm: Label = ui.lbl(str(STAT_NAMES.get(stat, stat)), 8, Style.TEXT)
		nm.custom_minimum_size.x = 110
		h.add_child(nm)
		var bar := Gain.new()
		bar.now = now / BAR_FULL
		bar.then = maxf(then, now) / BAR_FULL
		bar.custom_minimum_size = Vector2(60, 9)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(bar)
		var same := absf(then - now) < 0.0005
		h.add_child(ui.lbl("" if now <= 0.0 or same else "+%d%%  to  " % roundi(now * 100.0), 8, Style.DIM))
		h.add_child(ui.lbl("+%d%%" % roundi(then * 100.0), 8, Style.TEXT if same else (Style.GOOD if then > now else Style.BAD)))
		return h

	func mod_stats(v: VBoxContainer, b: Dictionary):
		var ui = g.ui
		var hid := int(g.S.hull_id)
		var stat := str(b.stat)
		var was: int = cr().mod_mk(hid, stat)
		# the ship's mods with this one on, in the finish that is picked
		var on: bool = was > int(b.mk)
		var S2 := {"mods": g.S.get("mods", {}), "crafting": {"fitted": (cr().st().fitted as Dictionary).duplicate(true), "finish": (cr().st().finish as Dictionary).duplicate(true)}}
		if not on:
			for k in [["fitted", int(b.mk)], ["finish", cr().fin()]]:
				if not S2.crafting[k[0]].has(str(hid)):
					S2.crafting[k[0]][str(hid)] = {}
				S2.crafting[k[0]][str(hid)][stat] = k[1]
		var rows: Array = [stat]
		for f in Refit.FINISHES:
			var fs := str(Refit.FINISHES[f].stat)
			if not rows.has(fs) and (absf(Refit.mult(g.S, hid, fs) - Refit.mult(S2, hid, fs)) > 0.0005):
				rows.append(fs)
		for s in rows:
			v.add_child(gain_row(str(s), Refit.mult(g.S, hid, str(s)) - 1.0, Refit.mult(S2, hid, str(s)) - 1.0))
		if on:
			v.add_child(para("A better one is fitted already.", Style.DIM))
		else:
			finishes(v, b)
			if was < int(b.mk) and Refit.mult(S2, hid, stat) <= Refit.mult(g.S, hid, stat) + 0.0005:
				v.add_child(para("A mod you bought long ago already gives as much here. The two don't stack.", Style.WARN))
		slot_row(v)

	## A foreign part: what is on this ship, and the button that fits it.
	func foreign(v: VBoxContainer, b: Dictionary):
		var ui = g.ui
		var ft = g.ftech
		var key := str(b.key)
		var hid := int(g.S.hull_id)
		var ship := str(g.db.hull(hid).name)
		var n: int = ft.loose(key)
		var has: Array = ft.ships(key)
		v.add_child(para("One foreign part to a ship. It takes a mod slot and comes off whole.", Style.DIM))
		if not has.is_empty():
			v.add_child(ui.lbl("On your " + ", ".join(has), 8, Style.CYAN))
		if n > 0:
			var no: String = ft.fit_lock(key, hid)
			if no != "Already fitted":
				var bt := Kiosk.action_bar(g, "Fit it to your " + ship, func():
					ft.fit(key, hid)
					rebuild(), Style.ACCENT, "", true, no != "", no)
				bt.set_meta("fit", true)
				v.add_child(bt)
				var old: String = ft.on(hid)
				v.add_child(ui.lbl(no if no != "" else ("You have %d. The %s comes off." % [n, ft.def(old).name] if old != "" else "You have %d ready." % n), 8, Style.DIM))
		slot_row(v)

	## The craft slots of the ship you fly.
	func slot_row(v: VBoxContainer):
		var ui = g.ui
		var hid := int(g.S.hull_id)
		var fit: Dictionary = cr().fitted(hid)
		var f := Page.flow()
		f.add_child(ui.lbl("Mod slots on your %s  %d / %d" % [str(g.db.hull(hid).name), cr().used_slots(hid), cr().slots(hid)], 8, Style.CYAN))
		for s in fit:
			var s2: String = s
			var id := "mod:" + s2
			var no: String = cr().remove_lock(hid, s2)
			var bt: Button = ui.btn("Press again to take it apart" if sure == id else "%s %s   ×" % [str(STAT_NAMES.get(s2, s2)), MK[int(fit[s2])]], func():
				if sure == id:
					sure = ""
					cr().remove_mod(hid, s2)
				else:
					sure = id
				rebuild(), no != "", no if no != "" else "Take it apart to free the slot. You get back " + cr().apart.text(cr().apart.mod_yield(hid, s2)), 8)
			if sure == id:
				bt.add_theme_color_override("font_color", Style.WARN)
			f.add_child(bt)
		if g.ftech.on(hid) != "":
			f.add_child(ui.btn("%s   ×" % g.ftech.def(g.ftech.on(hid)).name, func():
				g.ftech.take_off(hid)
				rebuild(), false, "Take it off. You keep the part.", 8))
		v.add_child(f)

	## The metal the mod is finished in: three buttons, the picked one lit.
	func finishes(v: VBoxContainer, b: Dictionary):
		var ui = g.ui
		var hid := int(g.S.hull_id)
		var f := Page.flow()
		f.add_child(ui.lbl("Finish: ", 8, Style.CYAN))
		for k in Refit.FINISHES:
			var key: String = k
			var d: Dictionary = Refit.FINISHES[key]
			var on: bool = key == cr().fin()
			var need: int = cr().finish_n(key, int(b.mk), hid)
			var have: int = cr().have(cr().res_index(str(d.res)))
			var bt: Button = ui.btn(str(d.name) if g.touch else "%s  +%d%% %s" % [str(d.name), roundi(float(Refit.FINISH_GRADES[int(b.mk)]) * 100.0), str(d.what)], func():
				cr().pick_fin(key)
				g.audio.play("tick", Vector2.ZERO)
				rebuild(), false, "Takes %d %s, you have %s. It does this on any mod." % [need, str(d.res), g.fmt(float(have))], 8)
			bt.set_meta("finish", key)
			bt.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, on))
			bt.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if on else (Style.TEXT if have >= need else Style.DIM))
			f.add_child(bt)
		v.add_child(f)

	## What the racks and guns hold, and what fires next.
	func loads(v: VBoxContainer):
		var ui = g.ui
		var c = cr()
		v.add_child(para("Aboard: %d / %d missiles, %d EMP, %d cluster, %d s armour-piercing, %d s incendiary" % [int(g.pilot.st().missiles), g.pilot.missiles_max(), c.mun("emp"), c.mun("cluster"), c.mun("ap"), c.mun("incendiary")], Style.GOLD))
		var names := {"": "Standard", "emp": "EMP", "cluster": "Cluster", "ap": "Armour-piercing", "incendiary": "Incendiary"}
		for q in [["Missiles", [""] + c.SPECIAL_MISSILES, str(c.st().sel_missile), c.select_missile], ["Gun rounds", [""] + c.ROUNDS, str(c.st().sel_ammo), c.select_ammo]]:
			var f := Page.flow()
			f.add_child(ui.lbl("%s: " % q[0], 8, Style.TEXT))
			for k in q[1]:
				var key: String = k
				var cb: Callable = q[3]
				var bt: Button = ui.btn(names[key], func():
					cb.call(key)
					rebuild(), key != "" and c.mun(key) <= 0, "", 8)
				bt.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, key == q[2]))
				bt.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if key == q[2] else Style.TEXT)
				f.add_child(bt)
			v.add_child(f)

	# ------------------------------------------------------- materials, BUILD

	func mat_row(pic: Control, nm: String, have: int, need: int, w: float) -> HBoxContainer:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(w, 26)
		h.add_theme_constant_override("separation", 7)
		pic.custom_minimum_size = Vector2(24, 24)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pic)
		var l: Label = g.ui.lbl(nm, 8, Style.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(l)
		var n: Label = g.ui.lbl("%s / %d" % [g.fmt(float(have)), need], 8, Style.GOOD if have >= need else Style.BAD)
		n.add_theme_font_override("font", g.ui.ui_bold)
		h.add_child(n)
		return h

	func build_side(v: VBoxContainer, b: Dictionary, w: float):
		var ui = g.ui
		var c = cr()
		var key := str(b.key)
		var mats: Dictionary = c.mats_for(b)
		v.add_child(ui.header("Ingredients" if str(b.kind) == "meal" else "Materials"))
		for k in b.get("loot", {}):
			v.add_child(mat_row(Style.icon_rect(str(g.loadout.LOOT.get(str(k), {}).get("icon", "gem")), 2, Style.CYAN), g.loadout.item_name(str(k)), c.loot_have(str(k)), int(b.loot[k]), w))
		for k in b.get("ing", {}):
			var fm := "vx_int_food_" + str(k)
			var fp: Control = ui.vicon(g.vworld.thumb(fm, Vector2i(24, 24)), Vector2(24, 24)) if g.vworld != null and g.vworld.layer.has_sprite(fm) else Style.icon_rect("inventory", 2, Style.CYAN)
			v.add_child(mat_row(fp, c.food_name(str(k)), c.food_have(str(k)), int(b.ing[k]), w))
		if str(b.kind) == "alien":
			v.add_child(mat_row(Style.icon_rect("gem", 2, g.ftech.GOODS[b.fac].col), g.ftech.GOODS[b.fac].name, g.ftech.goods_of(str(b.fac)), g.ftech.need(key), w))
		for r in mats:
			v.add_child(mat_row(Page.res_pic(g, int(r), 24.0), str(g.db.res(int(r)).name), c.have(int(r)), int(mats[r]), w))
		v.add_child(ui.spacer(2))
		var lines: Array = [["Bench time", c.time_text(c.craft_time(b)), "", null]]
		if not mats.is_empty() and str(b.kind) != "alien":
			var lc: Dictionary = c.local_cost(b)
			lines.append(["Worth to make", "₢" + g.fmt(float(lc.cr)), "", null])
		var shop: float = c.shop_price(b)
		if shop > 0.0:
			lines.append(["Same from a shop", "₢" + g.fmt(shop), "", null])
		v.add_child(Kiosk.stat_sheet(g, lines))
		v.add_child(ui.spacer(2))
		if not c.has(key):
			v.add_child(ui.wrap_lbl("You don't have this blueprint. It comes from %s." % c.source_text(b), 8, Style.GOLD, w))
			if int(b.get("price", 0)) > 0:
				var bl: String = c.buy_lock(key, ctx)
				var bb := Kiosk.action_bar(g, "Buy blueprint  ₢%s" % g.fmt(float(b.price)), func():
					c.buy(key, ctx)
					rebuild(), Style.ACCENT, "", true, bl != "", bl)
				v.add_child(bb)
				if bl != "":
					v.add_child(ui.wrap_lbl(bl, 8, Style.DIM, w))
			return
		var lock: String = c.lock(key, ctx)
		var word := "Cook it" if str(b.kind) == "meal" else ("Build another" if str(b.kind) == "alien" and (c.queued(key) or g.ftech.loose(key) > 0 or not g.ftech.ships(key).is_empty()) else "Build it")
		if c.refinish(b, int(g.S.hull_id)):
			word = "Change the finish"
		elif str(b.kind) == "mod" and int(b.mk) > 1:
			word = "Build onto your " + MK[int(b.mk) - 1]
		var go := Kiosk.action_bar(g, word, func():
			c.craft(key, ctx)
			rebuild(), Style.ACCENT, Kiosk.key_for(g, "accept") if lock == "" else "", true, lock != "", lock)
		go.set_meta("lit", true)
		go.set_meta("build", true)
		build_btn = go
		v.add_child(go)
		if lock != "":
			v.add_child(ui.wrap_lbl(lock, 8, Style.BAD, w))
		if c.short_text(mats) != "":
			var ml: String = g.industry.buy_missing_lock(mats)
			v.add_child(ui.shop_gate(ui.btn("Buy missing", func():
				g.industry.buy_missing(mats)
				rebuild(), ml != "", ml if ml != "" else "₢%s from the station stores" % g.fmt(g.industry.buy_missing_cost(mats)), 8), "gear", true))
			var off: Array = c.local_cost(b).off
			if not off.is_empty():
				v.add_child(ui.wrap_lbl("Not sold here, mine or fetch: " + ", ".join(off), 8, Style.DIM, w))
		if lock != "" and not lock.contains("lready"):
			v.add_child(ui.btn("Stop following" if c.pinned() == key else "Follow on the tracker", func():
				c.pin(key)
				rebuild(), false, "Shows what is still missing while you fly", 8))
		if str(b.kind) == "part" and c.short_text(mats) != "":
			v.add_child(ui.btn("Have my plants make the parts", func():
				g.goals.set_goal("gear:" + key, true)
				g.notify("Your plants on Auto now work towards the %s." % str(b.name), Style.GOLD), false, "Plants on Auto refine what is missing", 8))

	## Your own bench: what it builds up to and the next arm.
	func bench_box(v: VBoxContainer, w: float):
		var c = cr()
		var ui = g.ui
		var next: Dictionary = c.bench_next()
		v.add_child(ui.spacer(4))
		v.add_child(ui.header("Your bench"))
		v.add_child(ui.wrap_lbl("%d arm%s: builds up to %s mods." % [c.bench_level(), "" if c.bench_level() == 1 else "s", MK[c.bench_level()]], 8, Style.TEXT, w))
		if next.is_empty():
			return
		for r in next.mats:
			v.add_child(mat_row(Page.res_pic(g, int(r), 24.0), str(g.db.res(int(r)).name), c.have(int(r)), int(next.mats[r]), w))
		var no: String = c.bench_lock()
		var bt := Kiosk.action_bar(g, "Fit another arm  ₢%s" % g.fmt(float(next.cost)), func():
			c.bench_upgrade()
			rebuild(), Style.ACCENT, "", true, no != "", no if no != "" else "Opens %s mods" % MK[c.bench_level() + 1])
		bt.set_meta("arm", true)
		v.add_child(bt)
		v.add_child(ui.wrap_lbl(no if no != "" else "Opens %s mods" % MK[c.bench_level() + 1], 8, Style.DIM, w))

	# ------------------------------------------------------------ take apart

	func build_apart():
		var ui = g.ui
		var ap = cr().apart
		var side := _side()
		var cols := _cols()
		var left := _column(cols, side)
		var list: Array = ap.items(ctx)
		var it := {}
		for q in list:
			if str(q.id) == pick:
				it = q
		if it.is_empty() and not list.is_empty():
			it = list[0]
		pick = str(it.get("id", ""))
		for q in list:
			left.add_child(tile(str(q.id), str(q.name), str(q.where), Style.DIM, still(str(q.model), q.suit, _pic_px()), true, side - 14.0))
		var mid := _mid(cols)
		if it.is_empty():
			mid.add_child(para("You have no spare guns or armour to take apart. What you wear or carry ready is safe, and so is anything won from a named boss.", Style.DIM))
			return
		var nm: Label = ui.lbl(str(it.name), 16, Color.WHITE)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mid.add_child(nm)
		mid.add_child(para("%s. Taking it apart is for good." % str(it.where), Style.DIM))
		mid.add_child(_view(str(it.model), it.suit))
		var w := side - 14.0
		var v := _column(cols, side)
		v.add_child(ui.header("You get back"))
		for k in it.loot:
			v.add_child(gain_mat(Style.icon_rect(str(g.loadout.LOOT.get(str(k), {}).get("icon", "gem")), 2, Style.CYAN), g.loadout.item_name(str(k)), int(it.loot[k]), w))
		for r in it.back:
			v.add_child(gain_mat(Page.res_pic(g, int(r), 24.0), str(g.db.res(int(r)).name), int(it.back[r]), w))
		v.add_child(ui.spacer(4))
		var id := str(it.id)
		var again := sure == id
		var go := Kiosk.action_bar(g, "Sure? Press again" if again else "Take it apart", func():
			if sure == id:
				sure = ""
				ap.take(id, ctx)
			else:
				sure = id
			rebuild(), Style.WARN if again else Style.ACCENT, Kiosk.key_for(g, "accept"), true, false, "")
		go.set_meta("lit", true)
		go.set_meta("apart", true)
		build_btn = go
		v.add_child(go)
		v.add_child(ui.wrap_lbl("Fitted ship mods come apart on the Ship mods page.", 8, Style.DIM, w))

	func gain_mat(pic: Control, nm: String, n: int, w: float) -> HBoxContainer:
		var h := mat_row(pic, nm, 1, 1, w)
		(h.get_child(2) as Label).text = "+%d" % n
		return h

	var build_btn: Button = null

	## Enter presses BUILD.
	func primary() -> Button:
		return build_btn if build_btn != null and is_instance_valid(build_btn) and not build_btn.is_queued_for_deletion() and not build_btn.disabled else null

	# ------------------------------------------------------------- the queue

	func build_queue():
		var ui = g.ui
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var cap: Label = Kiosk.caps(g, "On the stove" if ctx == "galley" else "On the bench", Style.CYAN)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cap)
		var q: Array = cr().st().queue
		for i in range(cr().MAX_QUEUE):
			var pc := PanelContainer.new()
			pc.custom_minimum_size = Vector2(118, 38) if g.touch else Vector2(200, 50)
			pc.add_theme_stylebox_override("panel", Kiosk.bar("line" if i < q.size() else "off", Style.NEON))
			h.add_child(pc)
			if i >= q.size():
				var e: Label = ui.lbl("Free", 8, Style.DIM)
				e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				pc.add_child(e)
				continue
			var b: Dictionary = cr().bp(str(q[i].key))
			var r := HBoxContainer.new()
			r.add_child(picture(b, Vector2(34, 28) if g.touch else Vector2(50, 40)))
			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_theme_constant_override("separation", 1)
			var nm: Label = ui.lbl(title_of(b), 8, Style.WHITE)
			nm.clip_text = true
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(nm)
			var tl: Label = ui.lbl(cr().time_text(float(q[i].left)) + (" left" if i == 0 else "  ·  waiting"), 8, Style.DIM)
			v.add_child(tl)
			var br = ui.bar(60, 4, Style.CYAN)
			br.value = 1.0 - float(q[i].left) / maxf(0.01, float(q[i].total))
			v.add_child(br)
			jobs.append([tl, br])
			r.add_child(v)
			pc.add_child(r)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(gap)
		if g.touch:
			h.add_child(_centred(ui.btn("Leave", close, false, "", 8)))
		else:
			var pad: bool = g.controls.shown_device() == "pad"
			if kiosk_tabs().size() > 1:
				h.add_child(_centred(Kiosk.key_chip(g, "LB" if pad else "Q", Style.WHITE)))
				h.add_child(_centred(Kiosk.key_chip(g, "RB" if pad else "E", Style.WHITE)))
				h.add_child(_centred(ui.lbl("Browse", 8, Style.DIM)))
			h.add_child(_centred(Kiosk.key_chip(g, "B" if pad else "Esc", Style.WHITE)))
			var out: Button = ui.btn("Leave", close, false, "", 8)
			out.flat = true
			h.add_child(_centred(out))
		box.add_child(h)

	func _centred(c: Control) -> Control:
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return c

## A bar with what you have in white and what this adds in green.
class Gain extends Control:
	var now := 0.0
	var then := 0.0

	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.16, 0.22))
		draw_rect(Rect2(0, 0, size.x * clampf(now, 0.0, 1.0), size.y), Style.ACCENT)
		if then > now:
			var a := size.x * clampf(now, 0.0, 1.0)
			draw_rect(Rect2(a, 0, size.x * clampf(then, 0.0, 1.0) - a, size.y), Style.GOOD)

## Open the bench in a scene that hosts side panels (open_modal).
static func open(game, host, ctx: String):
	var b := Bench.new(game, host, ctx)
	if host != null and host.has_method("open_modal"):
		host.open_modal(b)
	return b
