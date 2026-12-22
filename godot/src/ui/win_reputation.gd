extends RefCounted
## Reputation page of the Factions window (v0.26, tickets #102 and #106):
## every faction's rank, progress to the next rank and what each rank
## unlocks, then your criminal record: wanted levels, fines, the bounty on
## you, hunters on your trail and what you can do about it.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")

var ui
var g

func _init(u):
	ui = u
	g = u.g

func build(body: VBoxContainer):
	var rp = g.reputation
	var lw = g.law
	body.add_child(Page.intro(ui, "Missions build reputation with whoever posts them and cost it with whoever they hurt. Crimes cost it with whoever polices that space."))
	var cap: int = rp.CRIME_CAP[clampi(lw.max_wanted(), 0, 5)]
	if cap < 5:
		body.add_child(ui.lbl("Crime stat %d: lawful factions rank you %s at best until your record is clear." % [lw.max_wanted(), rp.RANKS[cap]], 8, ui.C_BAD))
	for k in rp.keys():
		build_faction(body, str(k))
	build_orgs(body)
	build_record(body)
	build_log(body)

## v0.218: one card per faction: its leader, a ladder of ranks with yours lit,
## what you have now and what the next rank brings, and your war rank.
func build_faction(body: VBoxContainer, key: String):
	var rp = g.reputation
	var r: int = rp.rank(key)
	var raw: int = rp.raw_rank(key)
	var col := Color(rp.RANK_COL[r])
	var w: float = maxf(360.0, ui.content_size().x - 26.0)
	var chips: Array = [["Standing %+d" % int(rp.value(key)), col]]
	var st_names: Array = rp.stations_of(key)
	if not st_names.is_empty():
		chips.append(["Runs " + ", ".join(st_names), Style.DIM])
	if float(rp.DISCOUNT[r]) > 0.0 and not st_names.is_empty():
		chips.append(["%d%% off there" % int(round(float(rp.DISCOUNT[r]) * 100.0)), Style.GOOD])
	if rp.capped(key):
		chips.append(["Really %s, capped by your crime stat" % rp.RANKS[raw], Style.BAD])
	var pp = g.get("people")
	var d := {"col": g.factions.color(key).lightened(0.2), "title": str(rp.name_of(key)), "tag": rp.next_text(key), "tag_col": Style.DIM, "chips": chips}
	if pp != null:
		var who: String = pp.head_of(key)
		d.pic = Page.face(pp.name_of(who), pp.role(who), key, 9)
		d.px = Vector2(94, 94)
		d.sub = "Led by " + pp.name_of(who)
	else:
		d.icon = "factions"
	# what each rank unlocks, on its step of the ladder
	var ladder := HBoxContainer.new()
	ladder.add_theme_constant_override("separation", 3)
	var sw := (w - 140.0) / float(rp.RANKS.size()) - 3.0
	for i in range(rp.RANKS.size()):
		var lines: Array = rp.unlocks(key, i)
		var rc := Color(rp.RANK_COL[i])
		var cell := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(rc, 0.3 if i == r else (0.1 if i < r else 0.03))
		sb.border_color = Color(rc, 1.0 if i == r else (0.45 if i < r else 0.15))
		sb.set_border_width_all(1)
		sb.border_width_bottom = 3
		sb.set_content_margin_all(3)
		cell.add_theme_stylebox_override("panel", sb)
		cell.custom_minimum_size.x = sw
		cell.tooltip_text = "\n".join(lines) if not lines.is_empty() else "Nothing new"
		var l: Label = ui.lbl(str(rp.RANKS[i]), 8, Color.WHITE if i == r else (rc if i < r else Style.DIM))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
		ladder.add_child(cell)
	var bar: Control = ui.bar(w - 140.0, 7, col)
	bar.value = rp.progress(key)
	d.acts = [ladder, bar]
	var card := Page.card(ui, w, d)
	var info: VBoxContainer = card.get_child(0).get_child(1)
	var now: Array = []
	for i in range(r + 1):
		for u in rp.unlocks(key, i):
			if i == r or str(u).begins_with("Job line"):
				now.append(u)
	if not now.is_empty():
		info.add_child(_perks("Now", now, Style.GOOD if r > 1 else Style.BAD))
	if r < 5 and not (key == "vharr" and r >= 1):
		var nxt: Array = rp.unlocks(key, r + 1)
		if not nxt.is_empty():
			info.add_child(_perks("At " + rp.RANKS[r + 1], nxt, Style.DIM))
	build_war_rank(info, key)
	body.add_child(card)

## "Now:" and a chip for each thing a rank gives.
func _perks(cap: String, items: Array, col: Color) -> HFlowContainer:
	var f := Page.flow()
	var l: Label = ui.lbl(cap, 8, Style.TEXT)
	l.custom_minimum_size.x = 90
	f.add_child(l)
	for u in items:
		f.add_child(Page.chip(ui, str(u), col))
	return f

## Your rank in its war fleet (war_ranks.gd), and what the next one brings.
func build_war_rank(info: VBoxContainer, key: String):
	var wr = g.wranks
	var r: int = wr.rank(key)
	var bar: Control = ui.bar(160, 6, wr.COL)
	bar.value = wr.progress(key)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var txt := "War fleet: %s" % wr.name_of(key)
	if r < wr.TOP:
		txt += "  ·  %d of %d merit" % [int(wr.merit(key)), int(wr.STEPS[r])]
	var l: Label = ui.lbl(txt, 8, wr.COL)
	l.tooltip_text = "Fight in their fleet battles: kills, objectives and victories earn merit."
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	info.add_child(ui.hbox([Style.icon_rect("combat", 1, wr.COL), l, bar]))
	if r < wr.TOP:
		info.add_child(_perks("At " + wr.name_of(key, r + 1), wr.unlocks(key, r + 1), Style.DIM))

const ORG_ICONS := {"authority": "law", "corporation": "corp", "institute": "research", "guild": "craft", "settlement": "home", "syndicate": "backroom"}

## Task 6.6: organisations below faction level, each its own score.
func build_orgs(body: VBoxContainer):
	var og = g.get("orgs")
	if og == null:
		return
	var rp = g.reputation
	body.add_child(ui.header("ORGANISATIONS"))
	body.add_child(Page.intro(ui, "Guilds, syndicates, settlements and customs keep their own score, and each moves only on what it cares about."))
	var gr := Page.grid(ui, 380.0, 3)
	body.add_child(gr)
	for k in og.keys():
		var r: int = og.rank(str(k))
		var col := Color(rp.RANK_COL[r])
		var d: Dictionary = og.def(str(k))
		var chips: Array = []
		for u in og.unlocks(str(k), r):
			chips.append([str(u), Style.GOOD])
		var lines: Array = []
		if r < 5:
			var nxt: Array = og.unlocks(str(k), maxi(3, r + 1))
			if not nxt.is_empty():
				lines.append(["At %s: %s" % [rp.RANKS[maxi(3, r + 1)], ", ".join(nxt)], Style.DIM])
		gr.add_child(Page.card(ui, Page.cell_w(gr), {"icon": ORG_ICONS.get(str(d.kind), "factions"), "col": col, "title": og.name_of(str(k)), "tag": rp.RANKS[r],
			"sub": "%s  ·  %s" % [str(d.kind).capitalize(), og.next_text(str(k))], "bar": og.progress(str(k)), "lines": lines, "chips": chips,
			"tip": "%s\nWorks in %s" % [str(d.line), og.where_text(str(k))]}))
	var lg: Array = og.st().log
	var n := 0
	for i in range(lg.size() - 1, -1, -1):
		var e: Dictionary = lg[i]
		body.add_child(ui.lbl("%s %+d  •  %s" % [og.name_of(str(e.key)), roundi(float(e.d)), str(e.why)], 8, ui.C_GOOD if float(e.d) > 0.0 else ui.C_BAD))
		n += 1
		if n >= 5:
			break

func build_record(body: VBoxContainer):
	var lw = g.law
	var rp = g.reputation
	body.add_child(ui.header("CRIMINAL RECORD"))
	if lw.in_prison():
		body.add_child(ui.lbl("Serving time in Gravelock: %d:%02d left." % [int(lw.sentence()) / 60, int(lw.sentence()) % 60], 8, ui.C_BAD))
		return
	var any := false
	for k in lw.st().wanted:
		any = true
		var si := int(k)
		var lvl: int = lw.local_wanted(si)
		var what := "pay off %s CR at a Security office" % g.fmt(lw.record_cost(si)) if lvl < lw.PRISON_LEVEL else "warrant for arrest: prison if caught, docking here means arrest"
		body.add_child(ui.lbl("%s: wanted %d  •  %s" % [str(g.galaxy.sys(si).name), lvl, what], 8, ui.C_BAD if lvl >= lw.PRISON_LEVEL else Color("#f6e3a6")))
	for k in lw.st().fines:
		if lw.st().wanted.has(k):
			continue
		any = true
		body.add_child(ui.lbl("%s: fines %s CR (unpaid fines grow into a warrant)" % [str(g.galaxy.sys(int(k)).name), g.fmt(lw.fines(int(k)))], 8, Color("#f6e3a6")))
	for ln in lw.wide_lines():
		any = true
		body.add_child(ui.wrap_lbl(str(ln[0]), 8, ui.C_BAD if ln[1] else Color("#f6e3a6"), 740))
	if not any:
		body.add_child(ui.lbl("Clean record. No fines, no warrants.", 8, ui.C_GOOD))
		return
	if lw.bounty_on_you() > 0.0:
		var party: Array = lw.hunter_party()
		var cls: Array = []
		for e in party:
			cls.append(str(g.combat.cls(str(e[0])).name))
		body.add_child(ui.lbl("Bounty on you: %s CR  •  hunters send: %s%s" % [g.fmt(lw.bounty_on_you()), ", ".join(cls), "  •  a pack is tracking your last jump" if lw.pursuit_pending() else ""], 8, ui.C_BAD))
	var acts := HBoxContainer.new()
	var docked: bool = rp.docked()
	var lk: String = lw.pay_lock() if docked else "Dock at a lawful station (or visit its Security office) to pay"
	acts.add_child(ui.btn("Pay fines and settle  %s CR" % g.fmt(lw.record_total()), func(): lw.pay_record(), lk != "", lk if lk != "" else "Clears every fine and every warrant below prison level.", 8))
	var sl: String = lw.surrender_lock()
	acts.add_child(ui.btn("Surrender", func(): lw.surrender(), sl != "", sl if sl != "" else "Give yourself up: Gravelock, with a quarter off the sentence.", 8))
	body.add_child(acts)

func build_log(body: VBoxContainer):
	var rp = g.reputation
	var lg: Array = rp.st().log
	if lg.is_empty():
		return
	body.add_child(ui.header("RECENT CHANGES"))
	var n := 0
	for i in range(lg.size() - 1, -1, -1):
		var e: Dictionary = lg[i]
		var d: float = float(e.d)
		body.add_child(ui.lbl("%s %+d  •  %s" % [rp.name_of(str(e.key)), roundi(d), str(e.why)], 8, ui.C_GOOD if d > 0.0 else ui.C_BAD))
		n += 1
		if n >= 8:
			break
