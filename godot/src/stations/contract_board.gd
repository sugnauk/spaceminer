extends RefCounted
## Contract board kiosk (v0.92): the Contract Hub counter, the atrium's big
## contract board and the Back Room, in the same terminal style as the
## Security office and the station shops (src/ui/kiosk.gd, CharPanels.Base).
## Before v0.92 these opened the Wristlink's Contracts app full screen.
##
## Tabs (Q / E): BOARD (open work, grouped by career, each row a stripe in
## its career's colour), ACTIVE (your jobs) and RECORD (how each mission
## type has gone, plus the combat ladder). The picked job's card sits above
## the action bars: where, difficulty, your record and the reward as a big
## gold figure, then ACCEPT (Enter), PIN / ROUTE and ABANDON.
##
## Every job comes from the Contracts app (g.contracts_app.entries()), so the
## board and the app always agree. key "legal" shows everything but Back
## Room work; "illegal" shows only Back Room work.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Tiers := preload("res://src/careers/tiers.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const App := preload("res://src/ui/app_contracts.gd")

## Career order down the BOARD tab.
const ORDER := ["combat", "mining", "cargo", "onfoot", "crew", "salvage", "backroom"]

class Board extends "res://src/stations/char_panels.gd".Base:
	## Row stripe: dark plate, a thin edge in the career colour, a thick left bar.
	static var _rows := {}
	static func row_box(col: Color, lit: bool) -> StyleBoxFlat:
		var k := col.to_html() + str(lit)
		if not _rows.has(k):
			var s := StyleBoxFlat.new()
			s.bg_color = Color(col.r, col.g, col.b, 0.14) if lit else Color(Style.GUN.r, Style.GUN.g, Style.GUN.b, 0.92)
			s.border_color = col if lit else Color(col.r, col.g, col.b, 0.35)
			s.set_border_width_all(1)
			s.border_width_left = 4
			s.content_margin_left = 10
			s.content_margin_right = 10
			s.content_margin_top = 4
			s.content_margin_bottom = 4
			_rows[k] = s
		return _rows[k]

	## One stripe row: title on top, a caps line in the career colour
	## (CAREER · TIER · where), a status chip and the reward in gold.
	func job_row(e: Dictionary, selected: bool, cb: Callable) -> Button:
		var cat: Array = App.CATS[e.cat]
		var col: Color = cat[1]
		var b: Button = g.ui.btn("", cb, false, "", 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = Kiosk.TOUCH_ROW_H + 10.0 if g.touch else 40.0
		b.add_theme_stylebox_override("normal", row_box(col, selected))
		b.add_theme_stylebox_override("hover", row_box(col, true))
		b.add_theme_stylebox_override("pressed", row_box(col, true))
		b.add_theme_stylebox_override("focus", row_box(col, true))
		b.set_meta("contract", str(e.key))
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 12
		h.offset_right = -10
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(nv)
		var locked := App.is_locked(e)
		var nm: Label = g.ui.lbl(str(e.title), 8, Style.DIM if locked else Style.WHITE)
		nm.add_theme_font_override("font", g.ui.ui_bold)
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.clip_text = true
		nv.add_child(nm)
		var bits: Array = [str(cat[0])]
		if int(e.get("tier", -1)) >= 0:
			bits.append(Tiers.name_of(int(e.tier)).to_upper())
		if str(e.sub) != "":
			bits.append(str(e.sub).to_upper())
		var sl := Kiosk.caps(g, " · ".join(bits), col.lightened(0.2) if not locked else Style.DIM)
		sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sl.clip_text = true
		nv.add_child(sl)
		var status := "ACTIVE" if e.active else ("LOCKED" if locked else ("PINNED" if g.contracts_app.pinned(str(e.key)) else ""))
		if status != "":
			var stc := Kiosk.caps(g, status, Style.GOOD if e.active else (Style.DIM if locked else Style.CYAN))
			stc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(stc)
		var r: Label = g.ui.lbl(str(e.reward), 8, Style.DIM if locked else Style.GOLD)
		r.add_theme_font_override("font", g.ui.ui_bold)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
		for c in [nm, sl, r]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return b

	var key := "legal"
	var tab := "board"
	var sel := ""
	var show_locked := false

	func _init(game, r, k := "legal"):
		key = k
		super(game, r)

	func icon_name() -> String:
		return "jobs"

	func accent() -> Color:
		return Color("#d0902a") if key == "illegal" else Color("#3a8fd8")

	func standing() -> String:
		return Kiosk.standing_text(g)

	func kiosk_tabs() -> Array:
		var t: Array = [["board", "BOARD"], ["active", "ACTIVE"]]
		if key == "legal":
			t.append(["record", "RECORD"])
		return t

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		sel = ""
		rebuild()

	## Jobs this board shows: Back Room work on the illegal board only.
	func jobs() -> Array:
		var ca = g.get("contracts_app")
		if ca == null:
			return []
		var out: Array = []
		for e in ca.entries():
			if (str(e.cat) == "backroom") != (key == "illegal"):
				continue
			if (tab == "active") != bool(e.active):
				continue
			out.append(e)
		return out

	func place() -> String:
		var si := int(g.db.system_of(int(g.S.current)))
		if g.get("universe") == null:
			return ""
		return "%s · %s space" % [str(g.universe.station_name(si)), str(g.universe.security_name(si))]

	func para(text: String, col: Color) -> Label:
		var l: Label = g.ui.lbl(text, 8, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 80.0
		return l

	## The first lit, enabled bar, also inside an action pair (Enter).
	func primary() -> Button:
		for c in actions.find_children("*", "Button", true, false):
			if not (c as Button).disabled and bool(c.get_meta("lit", false)) and not c.is_queued_for_deletion():
				return c
		return null

	func section(text: String) -> Label:
		return Kiosk.caps(g, text, accent().lightened(0.35))

	func rebuild():
		clear()
		heading("BACK ROOM" if key == "illegal" else "CONTRACT BOARD", place())
		var gr = g.get("ground")
		if key == "illegal" and gr != null and gr.hidden_lock() != "":
			box.add_child(section("CLOSED TO YOU"))
			box.add_child(para(str(gr.hidden_lock()) + ". The fixer's jobs show here once they deal with you.", Style.BAD))
			return
		if tab == "record":
			g.contracts_app.build_record(box)
			g.contracts_app.build_ladder(box)
			return
		var list: Array = _sorted(jobs())
		var open: Array = list.filter(func(e): return not App.is_locked(e))
		var locked: Array = list.filter(func(e): return App.is_locked(e))
		var shown: Array = open + (locked if show_locked else [])
		var keys: Array = shown.map(func(e): return str(e.key))
		if sel == "" or not keys.has(sel):
			sel = str(keys[0]) if not keys.is_empty() else ""
		if open.is_empty():
			box.add_child(para("You have no jobs on the go. Take one from the BOARD tab." if tab == "active" else
				"Nothing you can take here right now. New work is posted every few minutes.", Style.DIM))
		var last := ""
		var pick: Dictionary = {}
		for e in shown:
			if tab == "board" and str(e.cat) != last and not App.is_locked(e):
				last = str(e.cat)
				box.add_child(section(str(App.CATS[e.cat][0])))
			if App.is_locked(e) and last != "_locked":
				last = "_locked"
				box.add_child(section("LOCKED"))
			box.add_child(job_row(e, str(e.key) == sel, func():
				sel = str(e.key)
				g.audio.play("tick", Vector2.ZERO)
				rebuild()))
			if str(e.key) == sel:
				pick = e
		if not locked.is_empty():
			var fb: Button = g.ui.btn(("Hide the %d locked job%s" if show_locked else "Show %d locked job%s") % [locked.size(), "" if locked.size() == 1 else "s"], func():
				show_locked = not show_locked
				rebuild(), false, "Jobs that need a better ship, more standing or a free slot", 8)
			fb.flat = true
			fb.set_meta("locked_fold", locked.size())
			box.add_child(fb)
		detail(pick)

	## Sort: by career down the board, so each career gets one header.
	func _sorted(list: Array) -> Array:
		var out := list.duplicate()
		out.sort_custom(func(a, b): return ORDER.find(str(a.cat)) < ORDER.find(str(b.cat)))
		return out

	## The picked job's card and its bars, under the list.
	func detail(e: Dictionary):
		if e.is_empty():
			return
		var ca = g.contracts_app
		var cat: Array = App.CATS[e.cat]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		# desktop: pinned above the bars; touch: at the end of the list (scrolls)
		if g.touch:
			box.add_child(card)
		else:
			actions.add_child(card)
		card.add_child(Kiosk.caps(g, "%s · %s" % [str(cat[0]), "ACTIVE" if e.active else "ON OFFER"], (cat[1] as Color).lightened(0.2)))
		var t: Label = g.ui.title_lbl(str(e.title).to_upper(), 16, Style.WHITE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size.x = 80.0
		card.add_child(t)
		if str(e.desc) != "":
			card.add_child(para(str(e.desc), Style.TEXT))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 1)
		var rows: Array = []
		if str(e.where) != "":
			rows.append(["Where", str(e.where), Style.TEXT])
		var ti := int(e.get("tier", -1))
		if ti >= 0:
			var ex: String = str(e.get("expect", ""))
			if ex == "":
				ex = str(Tiers.GEAR_TEXT[ti]) if bool(e.get("foot", false)) else str(Tiers.SHIP_TEXT[ti])
			rows.append(["Difficulty", "%s · expects %s" % [Tiers.name_of(ti), ex.to_lower()], Tiers.col_of(ti)])
		var rec: String = ca.record_text(str(e.get("log", "")))
		if rec != "":
			rows.append(["Your record", rec, Style.DIM])
		for r in rows:
			grid.add_child(Kiosk.caps(g, str(r[0]).to_upper(), Style.DIM))
			var v: Label = para(str(r[1]), r[2])
			grid.add_child(v)
		if not rows.is_empty():
			card.add_child(grid)
		var pay := HBoxContainer.new()
		pay.add_theme_constant_override("separation", 8)
		pay.add_child(Kiosk.caps(g, "REWARD", Style.DIM))
		var note: Label = g.ui.lbl("paid on completion", 8, Style.DIM)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.clip_text = true
		pay.add_child(note)
		pay.add_child(g.ui.title_lbl(str(e.reward), 16, Style.GOLD))
		card.add_child(pay)
		if str(e.lock) != "" and not e.active:
			card.add_child(para(str(e.lock), Style.BAD))
		var k: String = str(e.key)
		var pin_text := "Unpin" if ca.pinned(k) else "Pin to tracker"
		var pin := func():
			ca.toggle_pin(k)
			rebuild()
		if e.accept is Callable:
			var acc: Callable = e.accept
			var a := action("Accept: %s" % str(e.reward), func():
				acc.call()
				g.audio.play("collect", Vector2.ZERO)
				rebuild())
			var p2 := action(pin_text, pin, false, "", false)
			if not g.touch:
				action_pair(a, p2)
		elif e.active:
			var bars: Array = []
			if e.route is Callable:
				var rt: Callable = e.route
				var mark: Dictionary = g.marks.by_key(k) if g.get("marks") != null else {}
				bars.append(action("Route", func():
					if not mark.is_empty():
						g.marks.track(k)
					close()
					rt.call()))
			bars.append(action(pin_text, pin, false, "", bars.is_empty()))
			if bars.size() == 2 and not g.touch:
				action_pair(bars[0], bars[1])
			if e.abandon is Callable:
				var ab: Callable = e.abandon
				action("Abandon", func():
					ab.call()
					rebuild(), false, "", false)
		else:
			action("Accept", func(): pass, true)
