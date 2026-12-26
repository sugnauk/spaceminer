extends RefCounted
## Law kit: everything the law shows you is built here, so the Law page
## (hub_apps.gd), the Factions record (win_reputation.gd), the Security office
## (char_panels.gd LawDesk), the crime chip (hud_kit.gd) and the pop-up notices
## (law_card.gd) use one picture language: a badge per wanted level, an icon
## per crime, yellow for money owed, red for a warrant.
##
##   const Law = preload("res://src/ui/law_kit.gd")
##   body.add_child(Law.sheet(g, w))              # mugshot, status, what it means
##   Law.cases(g, body)                           # one card per open case
## The rules live in src/careers/law.gd; nothing here changes them.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Doll := preload("res://src/ui/inv_doll.gd")

const LEVELS := ["Clean record", "Petty offender", "Wanted", "Warrant for arrest", "Most wanted", "Public enemy"]

const CRIME_ICONS := {"assault": "combat", "murder": "backroom", "police_assault": "badge", "police_kill": "badge", "piracy": "ship",
	"contraband": "scan", "contraband_heavy": "crate", "evade_scan": "scan", "bribery": "coin", "prison_escape": "cell",
	"restricted_ore": "gem", "hunter_kill": "combat", "trespass": "alert", "illegal_mining": "ore", "reckless": "ship",
	"salvage": "salvage", "sat_theft": "module", "high": "alert"}

## The hunter classes by the ship you know them as.
const CLASS_NAMES := {"fighter": "Fighter", "interceptor": "Interceptor", "corvette": "Corvette", "gunship": "Gunship"}

static func crime_icon(kind: String) -> String:
	return str(CRIME_ICONS.get(kind, "alert"))

## Green clean, gold for money owed, yellow at 1, red from 2.
static func col(n: int, owes := false) -> Color:
	if n >= 2:
		return Style.BAD
	if n == 1:
		return Style.WARN
	return Style.GOLD if owes else Style.GOOD

static func clock(t: float) -> String:
	var s := int(ceil(maxf(0.0, t)))
	return "%d:%02d" % [s / 60, s % 60]

static func sys_name(g, si: int) -> String:
	return str(g.galaxy.sys(si).name)

## Where you stand overall: {n, owed, title, line, col}.
static func status(g) -> Dictionary:
	var lw = g.law
	var n: int = lw.max_wanted()
	var owed: float = lw.record_total()
	var d := {"n": n, "owed": owed, "title": LEVELS[clampi(n, 0, 5)], "col": col(n, owed > 0.0)}
	if lw.in_prison():
		d.title = "In custody"
		d.col = Style.BAD
		d.line = "%s, %s left to serve." % [str(lw.house().title), clock(lw.sentence())] if not lw.held() else "%s. %s." % [str(lw.house().title), str(lw.house().work)]
	elif n >= lw.PRISON_LEVEL:
		d.line = "Too serious to pay off. Turn yourself in for a shorter sentence, or keep running."
	elif n >= 2:
		d.line = "Police attack on sight and hunters want the bounty. Pay at a Security office to clear it."
	elif n == 1:
		d.line = "Police scan you when they can. Pay it off, or fly clean until it fades."
	elif owed > 0.0:
		d.title = "Fines owed"
		d.line = "Pay at a Security office before they turn into a warrant."
	else:
		d.line = "No fines, no warrants. Nobody is looking for you."
	return d

# ---------------------------------------------------------------- pieces

## Five badges, n of them lit: the wanted level everywhere.
static func badges(n: int, scale := 2, tint := Color(0, 0, 0, 0)) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2 * scale - 1)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(5):
		h.add_child(Style.icon_rect("badge", scale))
	set_badges(h, n, scale, tint)
	return h

static func set_badges(h: HBoxContainer, n: int, scale := 2, tint := Color(0, 0, 0, 0)):
	var c: Color = tint if tint.a > 0.0 else col(n)
	for i in range(h.get_child_count()):
		var r: TextureRect = h.get_child(i)
		r.texture = Style.icon("badge", c if i < n else Style.STEEL, scale)
		r.modulate = Color.WHITE if i < n else Color(1, 1, 1, 0.3)
	h.set_meta("n", n)

## A small icon with its text beside it.
static func fact(ui, icon: String, text: String, c: Color, w := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Style.icon_rect(icon, 2, c)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l: Label = ui.wrap_lbl(text, 8, Style.TEXT, w - 32.0) if w > 0.0 else ui.lbl(text, 8, Style.TEXT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h

## A tile with a picture: icon, small heading, big value, a line under it.
static func tile(ui, w: float, icon: String, cap: String, value: String, sub: String, c: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = w
	p.add_theme_stylebox_override("panel", Page.box(c))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	p.add_child(h)
	var ic := Style.icon_rect(icon, 3, c)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var cl: Label = ui.lbl(cap.to_upper(), 8, Style.DIM)
	cl.add_theme_font_override("font", ui.ui_caps)
	v.add_child(cl)
	v.add_child(ui.title_lbl(value, 16, c.lerp(Color.WHITE, 0.25)))
	if sub != "":
		v.add_child(ui.wrap_lbl(sub, 8, Style.DIM, w - 68.0))
	return p

## Banned goods as crates in their own colours: {good: units}.
static func goods(g, d: Dictionary) -> HFlowContainer:
	var f := Page.flow()
	for k in d:
		var gd: Dictionary = g.contraband.GOODS.get(k, {"name": str(k), "col": Style.DIM})
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Style.chip(Color(gd.col)))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(fact(g.ui, "crate", ("%s ×%d" % [str(gd.name), int(d[k])]) if int(d[k]) > 0 else str(gd.name), Color(gd.col)))
		f.add_child(p)
	return f

## Booking photo: you, against a height chart, with your name plate.
static func mugshot(g, px: Vector2, tag: String, c: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1a3442")
	sb.border_color = Color(c, 0.75)
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = px
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chart := Control.new()
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.draw.connect(func():
		var n := 9
		for i in range(n):
			var y := chart.size.y * (i + 0.5) / n
			var major := i % 2 == 0
			chart.draw_line(Vector2(0, y), Vector2(chart.size.x, y), Color(Style.CYAN, 0.26 if major else 0.1), 1.0)
			if major:
				chart.draw_rect(Rect2(0, y - 1.0, 9, 2), Color(Style.WHITE, 0.6))
				chart.draw_rect(Rect2(chart.size.x - 9, y - 1.0, 9, 2), Color(Style.WHITE, 0.6)))
	p.add_child(chart)
	var doll := Doll.new(g, px)
	doll.disc = false
	doll.close = 0.8
	doll.framed = 0.8
	doll.tooltip_text = ""
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(doll)
	var plate: Label = g.ui.lbl(tag, 8, Style.INK)
	plate.add_theme_font_override("font", g.ui.ui_bold)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.size_flags_vertical = Control.SIZE_SHRINK_END
	var ps := StyleBoxFlat.new()
	ps.bg_color = Style.WHITE
	plate.add_theme_stylebox_override("normal", ps)
	p.add_child(plate)
	return p

# ----------------------------------------------------------------- sheet

## What your record means right now: [[icon, heading, value, line, colour]].
static func stakes(g) -> Array:
	var lw = g.law
	var n: int = lw.max_wanted()
	var out: Array = []
	var owed: float = lw.record_total()
	if owed > 0.0:
		out.append(["coin", "To clear it", g.fmt(owed) + " CR", "At any lawful station's Security office", Style.GOLD])
	if n >= 2:
		out.append(["combat", "Bounty on you", g.fmt(lw.bounty_on_you()) + " CR", "Hunters: " + party_text(lw), Style.BAD])
	if n >= lw.PRISON_LEVEL:
		var full: float = float(lw.SENTENCE[mini(n, 5)])
		out.append(["cell", "If you are caught", clock(full), "%s if you turn yourself in" % clock(full * lw.SURRENDER_CUT), Style.BAD])
	return out

static func party_text(lw, party: Array = []) -> String:
	var by := {}
	for e in (party if not party.is_empty() else lw.hunter_party()):
		var k := str(CLASS_NAMES.get(str(e[0]), str(e[0]).capitalize()))
		by[k] = int(by.get(k, 0)) + 1
	var bits: Array = []
	for k in by:
		bits.append(str(k) if by[k] == 1 else "%s ×%d" % [k, by[k]])
	return ", ".join(bits)

## The head of a record: booking photo, status, badges and what is at stake.
static func sheet(g, w: float) -> PanelContainer:
	var ui = g.ui
	var lw = g.law
	var d := status(g)
	var c: Color = d.col
	var p := PanelContainer.new()
	p.custom_minimum_size.x = w
	p.add_theme_stylebox_override("panel", Page.box(c))
	var narrow := w < 560.0
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var tiny := w < 300.0            # a phone held upright: no photo
	var ph := Vector2(-14, 0) if tiny else (Vector2(96, 116) if narrow else Vector2(172, 212))
	if not tiny:
		h.add_child(mugshot(g, ph, "CLEAN" if d.n == 0 and d.owed <= 0.0 else "FILE %04d" % (1000 + absi(hash(str(lw.st().record.size()) + str(d.n))) % 9000), c))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var iw := w - ph.x - 36.0
	var title: Label = ui.title_lbl(str(d.title).to_upper(), 16 if narrow else 32, c)
	title.clip_text = true
	v.add_child(title)
	v.add_child(badges(d.n, 1 if tiny else 2 if narrow else 3, c))
	v.add_child(ui.wrap_lbl(str(d.line), 8, Style.TEXT, iw))
	var st := stakes(g)
	if narrow:
		var outer := VBoxContainer.new()
		outer.add_theme_constant_override("separation", 8)
		p.remove_child(h)
		p.add_child(outer)
		outer.add_child(h)
		st = st.filter(func(s): return str(s[0]) != "coin")     # the bill is right below
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		outer.add_child(pair)
		for s in st:
			pair.add_child(tile(ui, (w - 20.0 - 6.0 * (st.size() - 1)) / st.size(), s[0], s[1], s[2], s[3], s[4]))
	elif not st.is_empty():
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 8)
		var tw := minf(300.0, (iw - 16.0) / 3.0)
		for s in st:
			f.add_child(tile(ui, tw, s[0], s[1], s[2], s[3], s[4]))
		v.add_child(f)
	else:
		v.add_child(ui.lbl("Sentences served %d  ·  escapes %d" % [int(lw.st().served), int(lw.st().escapes)], 8, Style.DIM))
	return p

# ----------------------------------------------------------------- cases

## The crimes on file in system si, newest first, each kind once.
static func charges(g, si := -1, most := 4) -> Array:
	var rec: Array = g.law.st().record
	var out: Array = []
	for i in range(rec.size() - 1, -1, -1):
		var e: Dictionary = rec[i]
		if (si < 0 or int(e.si) == si) and not out.any(func(o): return str(o.kind) == str(e.kind)):
			out.append(e)
			if out.size() >= most:
				break
	return out

## A countdown with its bar. fn gives the seconds left; it runs live on the
## Wristlink's pages.
static func timer(ui, w: float, text: String, full: float, c: Color, fn: Callable) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = ui.lbl("", 8, c)
	var b: Control = ui.bar(w, 5, c)
	v.add_child(l)
	v.add_child(b)
	var put := func():
		var left: float = fn.call()
		l.text = text % clock(left)
		b.value = clampf(left / maxf(1.0, full), 0.0, 1.0)
		b.queue_redraw()
	put.call()
	ui.add_live(v, put)
	return v

## One system's case: badges, what it is for, what it costs and the clocks
## that are running on it.
static func case_card(g, w: float, si: int) -> PanelContainer:
	var ui = g.ui
	var lw = g.law
	var n: int = lw.local_wanted(si)
	var fines: float = lw.fines(si)
	var c := col(n, fines > 0.0)
	var arrest: bool = n >= lw.PRISON_LEVEL
	var cost: float = lw.local_cost(si)
	var tw := w - 80.0
	var extra: Array = []
	if n > 0:
		extra.append(badges(n, 2, c))
	var crimes := charges(g, si, 3)
	if not crimes.is_empty():
		var f := Page.flow()
		for e in crimes:
			f.add_child(fact(ui, crime_icon(str(e.kind)), str(lw.CRIME_NAMES.get(str(e.kind), str(e.kind))), c))
		extra.append(f)
	var now := func(): return float(g.S.play_time)
	if fines > 0.0 and n < lw.MAX_FINE_WANTED:
		var since := float(lw.st().fines[str(si)].since)
		extra.append(timer(ui, tw, "Unpaid fines add a wanted level in %s", lw.FINE_GRACE, Style.GOLD, func(): return since + lw.FINE_GRACE - now.call()))
	if n == 1:
		var key := str(si)
		extra.append(timer(ui, tw, "Fades in %s if you stay clean", lw.DECAY_1, Style.GOOD, func(): return lw.DECAY_1 - float(lw.st().clean.get(key, 0.0))))
	var note := ("Prison level: docking here means arrest." if lw.jailer(si) != "" else "Prison level: %s attack on sight." % lw.responder_name(si)) if arrest else ("%s attack on sight here." % lw.responder_name(si) if n >= 2 else "")
	return Page.card(ui, w, {"icon": "cuffs" if arrest else ("law" if n > 0 else "coin"), "col": c,
		"title": sys_name(g, si) + ("  (you are here)" if si == lw.here() else ""),
		"tag": "ARREST" if arrest else g.fmt(cost) + " CR", "tag_col": Style.BAD if arrest else Style.GOLD,
		"sub": note, "extra": extra})

## Every open case as cards: systems, faction-wide warrants and reports on
## their way. Adds nothing when the record is clean.
static func cases(g, body: VBoxContainer) -> bool:
	var ui = g.ui
	var lw = g.law
	var list: Array = lw.owed_systems()
	for k in lw.st().wanted:
		if not list.has(int(k)):
			list.push_front(int(k))
	var gr := Page.grid(ui, 330.0, 3)
	var w := Page.cell_w(gr)
	if lw.response_left() >= 0.0:
		gr.add_child(Page.card(ui, w, {"icon": "badge", "col": Style.EXCHANGE, "title": "%s on the way" % lw.responder_name(lw.here()), "tag": "NOW", "tag_col": Style.BAD,
			"extra": [timer(ui, w - 80.0, "Here in %s", float(lw.resp.get("eta", 60.0)), Style.EXCHANGE, func(): return maxf(0.0, lw.response_left()))]}))
	for si in list:
		gr.add_child(case_card(g, w, int(si)))
	for k in lw.st().get("wide", {}):
		var e: Dictionary = lw.st().wide[k]
		var wc := col(int(e.lvl))
		var fee: float = lw.wide_fee(str(k))
		gr.add_child(Page.card(ui, w, {"icon": "galaxy", "col": wc, "title": "All %s space" % lw.law_title(k),
			"tag": g.fmt(fee) + " CR" if fee > 0.0 else "ARREST", "tag_col": Style.GOLD if fee > 0.0 else Style.BAD, "extra": [badges(int(e.lvl), 2, wc)],
			"sub": "Your warrant in %s is known in all %d systems." % [sys_name(g, int(e.from)), lw.wide_systems(k).size()]}))
	for k in lw.st().get("spread", {}):
		var e: Dictionary = lw.st().spread[k]
		gr.add_child(Page.card(ui, w, {"icon": "news", "col": Style.WARN, "title": "Report leaving %s" % sys_name(g, int(e.from)),
			"extra": [timer(ui, w - 80.0, "All %s space knows in %%s" % lw.law_title(k), lw.SPREAD_TIME, Style.WARN, func(): return maxf(0.0, float(e.at) - float(g.S.play_time)))],
			"sub": "Settle it there first and the word never gets out."}))
	if gr.get_child_count() == 0:
		gr.free()
		return false
	body.add_child(ui.header("Open cases"))
	body.add_child(gr)
	return true

## The last things you were seen doing.
static func history(g, body: VBoxContainer):
	var rec: Array = g.law.st().record
	if rec.is_empty():
		return
	var ui = g.ui
	body.add_child(ui.header("What they saw"))
	var gr := Page.grid(ui, 330.0, 3)
	for i in range(rec.size() - 1, maxi(-1, rec.size() - 7), -1):
		var e: Dictionary = rec[i]
		var ago := int((float(g.S.play_time) - float(e.t)) / 60.0)
		gr.add_child(Page.card(ui, Page.cell_w(gr), {"icon": crime_icon(str(e.kind)), "col": Style.CYAN, "px": Vector2(42, 42),
			"title": str(g.law.CRIME_NAMES.get(str(e.kind), str(e.kind))), "tag": "just now" if ago < 1 else "%d min ago" % ago, "tag_col": Style.DIM,
			"sub": "%s, seen by %s" % [sys_name(g, int(e.si)), str(e.get("by", "the authorities"))]}))
	body.add_child(gr)

# ------------------------------------------------------------- local law

## What is allowed in system si, in three columns: legal, a fine, a warrant.
static func code(g, body: VBoxContainer, si: int):
	var ui = g.ui
	var au = g.authority
	var w: float = maxf(360.0, ui.content_size().x - 26.0)
	body.add_child(ui.header("The law here: %s" % au.name_of(si)))
	var n: Dictionary = au.numbers(si)
	var line := str(au.of(si).get("line", ""))
	if line != "":
		body.add_child(ui.wrap_lbl(line, 8, Style.DIM, w))
	var top := Page.flow()
	var tw := minf(300.0, (w - 16.0) / 3.0)
	top.add_child(tile(ui, tw, "shield", "Security", str(au.LEVEL_NAMES.get(str(n.level), str(n.level))), "Patrols cover %d%% of the system" % int(n.coverage), Style.CYAN))
	top.add_child(tile(ui, tw, "scan", "Customs", "%d%%" % int(n.customs), "Chance of a scan when you dock", Style.CYAN))
	var dg: String = au.danger_text(si)
	var dcol: Color = Style.cool(au.danger_col(si))
	top.add_child(tile(ui, tw, "alert", "Danger to you", dg.get_slice(":", 0).strip_edges(), dg.substr(dg.find(":") + 1).strip_edges() if ":" in dg else "", dcol))
	body.add_child(top)
	var ban := {}
	for k in au.illegal_goods(si):
		ban[k] = 0
	if not ban.is_empty():
		var br := HBoxContainer.new()
		br.add_theme_constant_override("separation", 8)
		br.add_child(ui.lbl("Banned cargo", 8, Style.DIM))
		var gf := goods(g, ban)
		gf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(gf)
		body.add_child(br)
	var cols := [["Legal here", Style.GOOD, []], ["Costs a fine", Style.GOLD, []], ["Makes you wanted", Style.BAD, []]]
	for grp in au.ACT_GROUPS:
		for kind in au.ACT_GROUPS[grp]:
			if kind in ["police_assault", "police_kill", "contraband_heavy", "prison_escape"]:
				continue
			var pen: Array = au.penalty(kind, si)
			cols[0 if pen.is_empty() else (2 if int(pen[0]) > 0 else 1)][2].append([kind, pen])
	cols = cols.filter(func(x): return not (x[2] as Array).is_empty())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var cw := (w - 8.0 * (cols.size() - 1)) / cols.size()
	for c in cols:
		var p := PanelContainer.new()
		p.custom_minimum_size.x = cw
		p.add_theme_stylebox_override("panel", Page.box(c[1]))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		p.add_child(v)
		var cl: Label = ui.lbl(str(c[0]).to_upper(), 8, c[1])
		cl.add_theme_font_override("font", ui.ui_caps)
		v.add_child(cl)
		for e in c[2]:
			var r := fact(ui, crime_icon(e[0]), "Stripping a hulk" if e[0] == "salvage" else str(g.law.CRIME_NAMES.get(e[0], e[0])), c[1])
			(r.get_child(1) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(r.get_child(1) as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var pen: Array = e[1]
			if not pen.is_empty() and int(pen[0]) > 0:
				for i in range(int(pen[0])):
					var bd := Style.icon_rect("badge", 1, Style.BAD)
					bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					r.add_child(bd)
			elif not pen.is_empty():
				r.add_child(ui.lbl(g.fmt(float(pen[1])) + " CR", 8, Style.GOLD))
			v.add_child(r)
		row.add_child(p)
	body.add_child(row)

# ------------------------------------------------------------- crime chip

## Feed a hud_kit CrimeChip: the level, the number that matters most and any
## clock that is running (police on the way, hunters, a report spreading).
static func feed_chip(g, chip, prison_hint := ""):
	var lw = g.law
	var n: int = mini(5, lw.wanted())
	var extra := ""
	var live: Array = []
	if lw.in_prison():
		n = maxi(n, lw.PRISON_LEVEL)
		extra = str(lw.house().name).to_upper() + (" " + clock(lw.sentence()) if not lw.held() else "")
		if lw.breaking():
			var b: Dictionary = lw.st().prison.brk
			live.append(["cell", "Breakout: %d s, exit %d m" % [int(b.t), int((g.S.player as Vector2).distance_to(b.to))], Style.WARN])
		elif prison_hint != "":
			extra += "  " + prison_hint
	else:
		if lw.bounty_on_you() > 0.0:
			extra = "BOUNTY " + g.fmt(lw.bounty_on_you())
		elif lw.fines() > 0.0:
			extra = "FINES " + g.fmt(lw.fines())
		if lw.response_left() >= 0.0:
			live.append(["badge", "%s in %d s" % ["Police" if str(lw.resp.get("fac", "")) == "concord" else "Enforcers", int(ceil(lw.response_left()))], Style.EXCHANGE])
		if lw.pursuit_pending():
			live.append(["combat", "Hunters in %d s" % maxi(0, int(ceil(float(lw.st().pursuit.at) - float(g.S.play_time)))), Style.BAD])
		if lw.spread_left() >= 0.0:
			live.append(["news", "Word spreads in " + clock(lw.spread_left()), Style.WARN])
	chip.set_level(n, extra)
	chip.set_live(live)
