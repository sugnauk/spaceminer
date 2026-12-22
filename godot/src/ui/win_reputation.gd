extends RefCounted
## Reputation page of the Factions window (v0.26, tickets #102 and #106):
## every faction's rank, progress to the next rank and what each rank
## unlocks, then your criminal record: wanted levels, fines, the bounty on
## you, hunters on your trail and what you can do about it.

var ui
var g

func _init(u):
	ui = u
	g = u.g

func build(body: VBoxContainer):
	var rp = g.reputation
	var lw = g.law
	body.add_child(ui.wrap_lbl("Missions build reputation with whoever posts them and cost it with whoever they hurt. Crimes cost reputation with the faction that polices that space, and while you are wanted the lawful factions won't rank you above a cap. Ranks unlock better missions, each faction's own job lines and discounts at the stations it runs. Hostile factions refuse service and post you no work.", 8, ui.C_DIM, 760))
	var cap: int = rp.CRIME_CAP[clampi(lw.max_wanted(), 0, 5)]
	if cap < 5:
		body.add_child(ui.lbl("Crime stat %d: lawful factions rank you %s at best until your record is clear." % [lw.max_wanted(), rp.RANKS[cap]], 8, ui.C_BAD))
	for k in rp.keys():
		build_faction(body, str(k))
	build_orgs(body)
	build_record(body)
	build_log(body)

func build_faction(body: VBoxContainer, key: String):
	var rp = g.reputation
	var r: int = rp.rank(key)
	var raw: int = rp.raw_rank(key)
	var col := Color(rp.RANK_COL[r])
	var kind := "Faction"
	body.add_child(ui.header("%s  •  %s" % [str(rp.name_of(key)).to_upper(), rp.RANKS[r].to_upper()]))
	var bar: Control = ui.bar(240, 8, col)
	bar.value = rp.progress(key)
	var val_txt: String = "standing %+d" % int(rp.value(key))
	var status := "%s  •  %s  •  %s" % [kind, val_txt, rp.next_text(key)]
	if rp.capped(key):
		status += "  •  really %s, capped by your crime stat" % rp.RANKS[raw]
	var info: VBoxContainer = ui.vbox([ui.hbox([ui.lbl(status, 8, col), bar])])
	var st_names: Array = rp.stations_of(key)
	if not st_names.is_empty():
		var dc: float = rp.DISCOUNT[r]
		info.add_child(ui.lbl("Runs %s%s" % [", ".join(st_names), ("  •  your discount there: %d%%" % int(round(dc * 100.0))) if dc > 0.0 else ""], 8, ui.C_DIM))
	# what each rank unlocks, the current one marked
	var ranks := HBoxContainer.new()
	ranks.add_theme_constant_override("separation", 10)
	for i in range(rp.RANKS.size()):
		var lines: Array = rp.unlocks(key, i)
		var tip := "\n".join(lines) if not lines.is_empty() else "Nothing new"
		var l: Label = ui.lbl(("▶ " if i == r else "") + str(rp.RANKS[i]), 8, Color(rp.RANK_COL[i]) if i <= raw else ui.C_DIM)
		l.tooltip_text = tip
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		ranks.add_child(l)
	info.add_child(ranks)
	var now: Array = []
	for i in range(r + 1):
		for u in rp.unlocks(key, i):
			if i == r or str(u).begins_with("Job line"):
				now.append(u)
	if not now.is_empty():
		info.add_child(ui.wrap_lbl("Now: " + "  •  ".join(now), 8, ui.C_TEXT, 740))
	if r < 5 and not (key == "vharr" and r >= 1):
		var nxt: Array = rp.unlocks(key, r + 1)
		if not nxt.is_empty():
			info.add_child(ui.wrap_lbl("At %s: %s" % [rp.RANKS[r + 1], "  •  ".join(nxt)], 8, ui.C_DIM, 740))
	build_war_rank(info, key)
	body.add_child(info)

## Your rank in its war fleet (war_ranks.gd), and what the next one brings.
func build_war_rank(info: VBoxContainer, key: String):
	var wr = g.wranks
	var r: int = wr.rank(key)
	var bar: Control = ui.bar(160, 6, wr.COL)
	bar.value = wr.progress(key)
	var txt := "War fleet: %s" % wr.name_of(key)
	if r < wr.TOP:
		txt += "  •  %d of %d merit" % [int(wr.merit(key)), int(wr.STEPS[r])]
	var l: Label = ui.lbl(txt, 8, wr.COL)
	l.tooltip_text = "Fight in their fleet battles: kills, objectives and victories earn merit."
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	info.add_child(ui.hbox([l, bar]))
	if r < wr.TOP:
		info.add_child(ui.wrap_lbl("At %s: %s" % [wr.name_of(key, r + 1), "  •  ".join(wr.unlocks(key, r + 1))], 8, ui.C_DIM, 740))

## Task 6.6: organisations below faction level, each its own score.
func build_orgs(body: VBoxContainer):
	var og = g.get("orgs")
	if og == null:
		return
	var rp = g.reputation
	body.add_child(ui.header("ORGANISATIONS"))
	body.add_child(ui.wrap_lbl("Guilds, syndicates, settlements and customs services keep their own score. Each moves only on what it cares about: helping a syndicate never costs you with the law unless the law sees you break it.", 8, ui.C_DIM, 760))
	for k in og.keys():
		var r: int = og.rank(str(k))
		var col := Color(rp.RANK_COL[r])
		var bar: Control = ui.bar(160, 6, col)
		bar.value = og.progress(str(k))
		var d: Dictionary = og.def(str(k))
		var head: Label = ui.lbl("%s  •  %s  •  %s  •  %s" % [og.name_of(str(k)), str(d.kind).capitalize(), rp.RANKS[r], og.next_text(str(k))], 8, col)
		head.tooltip_text = "%s\nWorks in %s" % [str(d.line), og.where_text(str(k))]
		head.mouse_filter = Control.MOUSE_FILTER_STOP
		var info: VBoxContainer = ui.vbox([ui.hbox([head, bar])])
		var now: Array = og.unlocks(str(k), r)
		if not now.is_empty():
			info.add_child(ui.wrap_lbl("Now: " + "  •  ".join(now), 8, ui.C_TEXT, 740))
		if r < 5:
			var nxt: Array = og.unlocks(str(k), maxi(3, r + 1))
			if not nxt.is_empty():
				info.add_child(ui.wrap_lbl("At %s: %s" % [rp.RANKS[maxi(3, r + 1)], "  •  ".join(nxt)], 8, ui.C_DIM, 740))
		body.add_child(info)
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
		body.add_child(ui.lbl("%s: wanted %d  •  %s" % [str(g.galaxy.sys(si).name), lvl, what], 8, ui.C_BAD if lvl >= lw.PRISON_LEVEL else Color("#ffb347")))
	for k in lw.st().fines:
		if lw.st().wanted.has(k):
			continue
		any = true
		body.add_child(ui.lbl("%s: fines %s CR (unpaid fines grow into a warrant)" % [str(g.galaxy.sys(int(k)).name), g.fmt(lw.fines(int(k)))], 8, Color("#ffb347")))
	for ln in lw.wide_lines():
		any = true
		body.add_child(ui.wrap_lbl(str(ln[0]), 8, ui.C_BAD if ln[1] else Color("#ffb347"), 740))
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
