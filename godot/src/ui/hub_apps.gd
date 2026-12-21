extends RefCounted
## The Wristlink's own pages (v0.28, issue #98): the ones that had no screen
## before, or lived as part of another one. Everything else the hub shows is
## today's builders, hosted as they are (see ui.build_page).
##   Home: overview, log            Map: local (the radar, full size)
##   Inventory: what you carry, ship storage and the hold
##   Ship: insurance                Corp: base, crew & hire
##   Standing: law                  Market: ships
##   Craft: recipes, refine, bench (the goal tree is ui_craft.gd)
## Built with ui.gd's helpers; all the data comes from the game systems.

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const Routes := preload("res://src/ui/routes.gd")

var ui
var g
var refine_tier := 0

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build(page: String, body: VBoxContainer):
	match page:
		"home": build_home(body)
		"log": build_log(body)
		"news": build_news(body)
		"people": build_people(body)
		"local": build_local(body)
		"landing": preload("res://src/planets/site_map.gd").build(ui, body)
		"area": preload("res://src/ui/area_map_ui.gd").build(ui, body)
		"insurance": build_insurance(body)
		"base": build_base(body)
		"outposts": preload("res://src/ui/outpost_ui.gd").build(ui, body)
		"crew": build_crew(body)
		"law": build_law(body)
		"ships": build_ships(body)
		"craft": build_recipes(body)
		"craft_bench": build_bench(body)
		_:
			body.add_child(ui.lbl("Nothing here yet.", 8, Style.DIM))

## A standalone button keeps its own width instead of filling the row.
func _left(b: Control) -> Control:
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

func _w() -> float:
	return clampf(ui.content_size().x - 30.0, 360.0, 900.0)

# ------------------------------------------------------------------ home

func build_home(body: VBoxContainer):
	var cl: Dictionary = g.goals.corp_level() if g.get("goals") != null else {}
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	body.add_child(top)
	var money := VBoxContainer.new()
	money.add_child(Kit.text(ui, "label", "Credits", Style.DIM))
	money.add_child(Kit.text(ui, "display", g.fmt(float(g.S.credits)) + " CR", Style.GOLD))
	money.add_child(ui.lbl("%d plans owned" % g.plans.owned_count(), 8, Style.DIM))
	top.add_child(money)
	if not cl.is_empty():
		var lv := VBoxContainer.new()
		lv.add_child(Kit.text(ui, "label", "Corporation", Style.DIM))
		lv.add_child(Kit.text(ui, "number", "CORP LV %d" % int(cl.level), Style.CYAN))
		var b = ui.bar(220, 8, Style.CYAN)
		b.value = float(cl.frac)
		lv.add_child(b)
		lv.add_child(ui.lbl("%s / %s XP" % [g.fmt(cl.xp), g.fmt(cl.next)], 8, Style.DIM))
		top.add_child(lv)
	# alerts the HUD is showing now
	var alerts: Array = []
	for c in ui.get("alert_cards") if ui.get("alert_cards") != null else []:
		if c is Array and c.size() > 2 and (c[0] as Control).visible:
			alerts.append(str((c[2] as Label).text))
	if not alerts.is_empty():
		body.add_child(ui.header("Alerts"))
		for a in alerts:
			var r := HBoxContainer.new()
			r.add_child(Style.hazard_rect(Style.ACCENT, 8))
			r.add_child(ui.wrap_lbl(a.replace("\n", "  ·  "), 8, Style.TEXT, _w() - 20.0))
			body.add_child(r)
	# what you're working towards
	body.add_child(ui.header("Tracking"))
	var any := false
	for p in g.contracts_app.tracker_lines():
		any = true
		body.add_child(ui.hbox([ui.lbl("◆", 8, p[0]), ui.lbl(str(p[1]), 8, Style.TEXT), ui.lbl(str(p[2]), 8, Style.GOLD)]))
	if g.get("goals") != null:
		for e in g.goals.tracker_lines():
			any = true
			var v: String = str(e.get("value_text", ""))
			if v == "" and e.has("progress"):
				v = "%d%%" % int(float(e.progress) * 100.0)
			body.add_child(ui.hbox([ui.lbl("◆", 8, e.get("color", Style.ACCENT)), ui.lbl(str(e.get("text", "")), 8, Style.TEXT), ui.lbl(v, 8, Style.DIM)]))
	var n: int = g.contracts_app.active_count()
	body.add_child(ui.hbox([ui.lbl("%d active job%s" % [n, "" if n == 1 else "s"] if any or n > 0 else "Nothing tracked. Pin jobs in Contracts.", 8, Style.DIM),
		ui.btn("Contracts  " + g.controls.hotkey("win_contracts"), func(): ui.open("c_active" if n > 0 else "c_all"), false, "", 8)]))
	# quick links: every app, as big touch-friendly tiles
	body.add_child(ui.header("Apps"))
	var grid := GridContainer.new()
	grid.columns = 5
	body.add_child(grid)
	for i in range(Routes.APPS.size()):
		var a: Array = Routes.APPS[i]
		var id: String = a[0]
		var b: Button = ui.btn(str(a[1]), func(): ui.open(id), false, "%s  [%d]" % [a[1], (i + 1) % 10], 8)
		b.icon = Kit.icon_tex(str(a[2]), Style.ACCENT, 2)
		b.custom_minimum_size = Vector2(150, Kit.TOUCH_MIN)
		grid.add_child(b)
	# galaxy news (10.1)
	if g.get("news") != null:
		var nn: int = g.news.unread()
		body.add_child(ui.header("Galaxy news"))
		var top_news: Array = g.news.feed(3)
		if top_news.is_empty():
			body.add_child(ui.lbl("No news has reached you yet.", 8, Style.DIM))
		for e in top_news:
			body.add_child(_news_row(e))
		body.add_child(_left(ui.btn("All news" + ("  (%d new)" % nn if nn > 0 else ""), func(): ui.open("news"), false, "", 8)))
	# the latest notifications
	body.add_child(ui.header("Latest"))
	var log: Array = ui.note_log
	if log.is_empty():
		body.add_child(ui.lbl("No notifications yet.", 8, Style.DIM))
	for i in range(log.size() - 1, maxi(-1, log.size() - 6), -1):
		body.add_child(Kit.notice(ui, str(log[i][1]), log[i][2]))
	body.add_child(_left(ui.btn("Full log", func(): ui.open("log"), false, "", 8)))

func build_log(body: VBoxContainer):
	var log: Array = ui.note_log
	body.add_child(ui.lbl("Notifications from this session, newest first.", 8, Style.DIM))
	if log.is_empty():
		body.add_child(ui.lbl("Nothing yet.", 8, Style.DIM))
	for i in range(log.size() - 1, -1, -1):
		var t := int(log[i][0])
		body.add_child(ui.hbox([ui.lbl("%02d:%02d" % [t / 60 % 60, t % 60], 8, Style.DIM), Kit.notice(ui, str(log[i][1]), log[i][2])]))

# ------------------------------------------------------------------ news

## Galaxy news (10.1) and the history log (10.2).
func build_news(body: VBoxContainer):
	var nw = g.news
	body.add_child(ui.wrap_lbl("Reports from across the galaxy. News travels: a story from your own system reaches you in seconds, one from the far side minutes later, and rumour from lawless space travels slower and may be wrong. Places you haven't found stay out of the news.", 8, Style.DIM, _w()))
	var r := float(nw.st().read)
	body.add_child(ui.header("News"))
	var items: Array = nw.feed(40)
	if items.is_empty():
		body.add_child(ui.lbl("No news has reached you yet.", 8, Style.DIM))
	for e in items:
		body.add_child(_news_row(e, float(e.due) > r))
	nw.mark_read()
	body.add_child(ui.header("History"))
	var h: Array = nw.history()
	if h.is_empty() and nw.eras().is_empty():
		body.add_child(ui.lbl("Nothing on record yet: wars, systems changing hands, colonies, crises and your discoveries will be kept here.", 8, Style.DIM))
	for e in h:
		body.add_child(ui.hbox([ui.lbl(nw.ago(float(e.t)), 8, Style.DIM), ui.lbl(nw.kind_name(str(e.kind)), 8, nw.color(str(e.kind))),
			ui.wrap_lbl(str(e.text), 8, Style.TEXT, _w() - 200.0)]))
	for er in nw.eras():
		body.add_child(ui.hbox([ui.lbl("Earlier", 8, Style.DIM), ui.wrap_lbl("%s to %s: %s" % [nw.ago(float(er.t0)), nw.ago(float(er.t1)), nw.era_text(er)], 8, Style.DIM, _w() - 120.0)]))

func _news_row(e: Dictionary, fresh := false) -> Control:
	var nw = g.news
	var src := str(e.src) + ("" if bool(e.conf) else ", unconfirmed")
	if str(e.get("who_name", "")) != "":
		src += " · " + str(e.who_name)
	var head: HBoxContainer = ui.hbox([ui.lbl(("● " if fresh else "") + nw.kind_name(str(e.kind)), 8, nw.color(str(e.kind))),
		ui.lbl("%s · %s" % [src, nw.ago(float(e.t))], 8, Style.DIM)])
	var v := VBoxContainer.new()
	v.add_child(head)
	v.add_child(ui.wrap_lbl(str(e.text), 8, Style.TEXT, _w() - 20.0))
	return v

# ---------------------------------------------------------------- people

## Named characters (10.3): the people you know of, by role.
func build_people(body: VBoxContainer):
	var pp = g.people
	body.add_child(ui.wrap_lbl("The people who run the galaxy and the ones who work its edges. Leaders and organisation heads are public figures; you meet fixers and brokers by docking at their station, and hear of others when the news names them.", 8, Style.DIM, _w()))
	if g.get("story") != null:
		# story chains (9.5b): whose story, where it stands, or what it waits on
		body.add_child(ui.header("Stories"))
		for r in g.story.rows():
			var col: Color = Style.GOLD if bool(r.open) else (Style.CYAN if bool(r.closed) else Style.DIM)
			body.add_child(ui.hbox([ui.lbl(str(r.name), 9, Style.TEXT), ui.lbl(pp.name_of(str(r.who)), 8, Style.DIM), ui.lbl(str(r.line), 8, col)]))
			body.add_child(ui.wrap_lbl(str(r.pitch), 8, Style.DIM, _w() - 20.0))
	var dir: Array = pp.directory()
	for grp in dir:
		body.add_child(ui.header(str(pp.ROLE_NAMES.get(grp[0], grp[0]))))
		for k in grp[1]:
			body.add_child(_person_row(str(k)))
	var past: Array = []
	for k in pp.keys():
		for nm in pp.rec(k).get("past", []):
			past.append("%s (%s)" % [str(nm), pp.title_of(k)])
	if not past.is_empty():
		body.add_child(ui.header("Former"))
		body.add_child(ui.wrap_lbl(", ".join(past), 8, Style.DIM, _w()))

func _person_row(k: String) -> Control:
	var pp = g.people
	var v := VBoxContainer.new()
	var st: String = pp.status(k)
	v.add_child(ui.hbox([ui.lbl(pp.name_of(k), 9, Style.TEXT), ui.lbl(pp.title_of(k), 8, Style.DIM),
		ui.lbl(pp.status_text(k), 8, Style.GOLD if st != "active" else Style.DIM)]))
	v.add_child(ui.wrap_lbl(str(pp.def(k).line), 8, Style.DIM, _w() - 20.0))
	var bits: Array = [pp.rapport_text(k)]
	var d: Dictionary = pp.last_deed(k)
	if not d.is_empty():
		bits.append("Lately: %s (%s)" % [str(d.text), g.news.ago(float(d.t)) if g.get("news") != null else ""])
	v.add_child(ui.wrap_lbl("  ·  ".join(bits), 8, Style.CYAN, _w() - 20.0))
	return v

# ------------------------------------------------------------------- map

## Local: the radar at full size. Click to set a waypoint.
func build_local(body: VBoxContainer):
	if g.controls.on_foot():
		body.add_child(ui.wrap_lbl("The local map shows the space around your ship. You're on foot: the Area tab has the floor plan of where you are.", 8, Style.DIM, _w()))
	var cs: Vector2 = ui.content_size()
	var side := clampf(minf(cs.x - 300.0, cs.y - 40.0), 280.0, 760.0)
	var mm: Control = ui.Minimap.new(g)
	mm.custom_minimum_size = Vector2(side, side)
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 276
	info.add_theme_constant_override("separation", 6)
	var wi := int(g.S.current)
	info.add_child(Kit.text(ui, "title", str(g.db.planets[wi].name).to_upper(), Color.WHITE))
	info.add_child(ui.lbl(str(g.db.systems[g.db.system_of(wi)].name) + "  ·  " + str(g.db.planets[wi].env.get("label", "")), 8, Style.DIM))
	# v0.205 (UI overhaul stage 6): this place at a glance, as stat tiles
	var tg := GridContainer.new()
	tg.columns = 3
	tg.add_theme_constant_override("h_separation", 4)
	tg.add_theme_constant_override("v_separation", 4)
	var w: Dictionary = g.S.worlds[wi]
	var wg = ui.w_galaxy
	tg.add_child(wg._tile("ROCKS", str(w.rocks.size()), -1.0, Style.TEXT))
	tg.add_child(wg._tile("VEHICLES", str(w.units.size()), -1.0, Style.CYAN))
	tg.add_child(wg._tile("ORE / S", str(snappedf(float(g.industry.flow_of(wi).r_delivered), 0.1)), -1.0, Style.GOLD))
	var si: int = g.db.system_of(wi)
	if g.get("authority") != null:
		var n: Dictionary = g.authority.numbers(si)
		tg.add_child(wg._tile("SECURITY", str(g.authority.level_name(si)), float(n.coverage) / 100.0, Style.CYAN))
		tg.add_child(wg._tile("CRIME", str(int(n.crime)), float(n.crime) / 100.0, Style.BAD))
		tg.add_child(wg._tile("DANGER", str(g.authority.danger_name(si)), -1.0, g.authority.danger_col(si)))
	info.add_child(tg)
	info.add_child(ui.wrap_lbl("Click the map to set a waypoint: autopilot flies you there. Coloured dots are your vehicles by role.", 8, Style.TEXT, 250))
	info.add_child(ui.btn("Logistics overlay: %s  %s" % ["on" if g.overlay else "off", g.controls.hotkey("overlay")], func(): g.overlay = not g.overlay, false, "Industry routes over the belt", 8))
	var tr: Dictionary = g.marks.tracked() if g.get("marks") != null else {}
	if not tr.is_empty():
		info.add_child(Kit.text(ui, "label", "Tracked mission", g.marks.MISSION))
		info.add_child(ui.wrap_lbl("%s\n%s" % [str(tr.title), g.marks.where_text(tr)], 8, Style.TEXT, 250))
	info.add_child(ui.btn("Galaxy and system map", func(): ui.open("galaxy"), false, "", 8))
	body.add_child(ui.hbox([mm, info]))

# ------------------------------------------------------------------ ship

func build_insurance(body: VBoxContainer):
	var pu = g.purchases
	var ow = g.ownership
	body.add_child(ui.wrap_lbl("Every ship you own is insured. Lose one and a claim opens: pay a tenth of its price and it is back at your base after a wait by its size (small 5 min, medium 15, large 30, capitals 60, in play time). A rush at twice the fee halves the wait. The stock-up (missiles, flares, cargo, crew) is lost either way.", 8, Style.DIM, _w()))
	var rl := float(g.S.get("relaunch", 0.0))
	if rl > 0.0:
		body.add_child(ui.header("Med bay"))
		var cl: Label = ui.lbl("", 8, Style.TEXT)
		ui.add_live(cl, func(): return "Your next ship is prepped in %d s" % int(float(g.S.get("relaunch", 0.0))))
		cl.text = "Your next ship is prepped in %d s" % int(rl)
		body.add_child(ui.hbox([cl, ui.btn("Expedite: %s CR" % g.fmt(g.pilot.expedite_fee()), func(): g.pilot.expedite(), false, "", 8)]))
	var claims: Array = ow.st().claims
	if not claims.is_empty():
		body.add_child(ui.header("Claims"))
		for c in claims:
			var cc: Dictionary = c
			var nm := str(g.db.hull(int(cc.hull)).name)
			var lab: Label = ui.lbl("", 8, Color.WHITE)
			var txt := func(): return "%s: %s" % [nm, ("back in " + ow.clock(float(cc.left))) if bool(cc.paid) else ("unpaid, %s CR" % g.fmt(float(cc.fee)))]
			ui.add_live(lab, txt)
			lab.text = txt.call()
			var row: HBoxContainer = ui.hbox([lab])
			if not bool(cc.paid):
				row.add_child(ui.btn("Pay %s CR" % g.fmt(float(cc.fee)), func(): ow.pay(cc); ui.refresh(), float(g.S.credits) < float(cc.fee), "", 8))
			else:
				var lk: String = ow.rush_lock(cc)
				row.add_child(ui.btn("Rush: %s CR" % g.fmt(ow.rush_fee(cc)), func(): ow.rush(cc); ui.refresh(), lk != "", lk, 8))
			body.add_child(row)
	body.add_child(ui.header("Your fleet"))
	for e in ow.fleet():
		var i := int(e[0])
		var h: Dictionary = g.db.hull(i)
		var rented: bool = pu.rentals.is_rented(i)
		var n := int(e[1])
		var ready: int = ow.ready_copies(i)
		var stw: int = ow.stowed_total(i)
		var parts: Array = []
		if n > 1:
			parts.append("%d owned" % n)
		if stw > 0:
			parts.append("%d in a hangar" % stw)
		if ready < n:
			parts.append("%d in a claim" % (n - ready))
		var state := "covered by the hire firm" if rented else ("free starter" if ow.is_starter(i) else "insured, claim %s CR" % g.fmt(ow.fee(i)))
		body.add_child(ui.hbox([ui.lbl("%s%s%s" % [str(h.name), "  (flying)" if i == int(g.S.hull_id) else "", ("  · " + ", ".join(parts)) if not parts.is_empty() else ""], 8, Color.WHITE),
			ui.lbl(state, 8, Style.GOOD)]))
	body.add_child(_left(ui.btn("Cargo insurance (Market > Commodities)", func(): ui.open("trade"), false, "", 8)))

# ------------------------------------------------------------------ corp

## Read-only view of your home base, from anywhere (the planner is at the
## base's command hub terminal).
func build_base(body: VBoxContainer):
	for mod in ["home", "base"]:
		var m = g.get(mod)
		if m != null and m.has_method("career_lines"):
			var lines: Array = m.career_lines()
			if not lines.is_empty():
				body.add_child(ui.header(str(lines[0])))
				for i in range(1, lines.size()):
					body.add_child(ui.lbl(str(lines[i]), 8, Style.TEXT))
	var hm = g.get("home")
	if hm != null and hm.has_method("cells"):
		body.add_child(ui.header("Modules"))
		var counts := {}
		for c in hm.cells():
			var nm := str(c.get("key", "module")) if c is Dictionary else str(c)
			counts[nm] = int(counts.get(nm, 0)) + 1
		var f := HFlowContainer.new()
		for k in counts:
			var l: Label = ui.lbl("%s ×%d" % [str(k).capitalize(), int(counts[k])], 8, Style.CYAN)
			l.add_theme_stylebox_override("normal", Style.chip(Style.CYAN))
			f.add_child(l)
		body.add_child(f)
	body.add_child(ui.wrap_lbl("Build and theme rooms at the planner terminal in your base's command hub. The armoury holds guns and armour; ship storage holds spare ship parts.", 8, Style.DIM, _w()))

## Everyone working for you: bots, hired crew, wingmen, haulers, your
## parked vehicles and a rented hull, with their timers.
func build_crew(body: VBoxContainer):
	g.career_ui.build_companions(body)
	var rl = g.get("roles")
	if rl != null:
		body.add_child(ui.header("Dropship crew"))
		var lock: String = rl.hire_lock()
		body.add_child(ui.hbox([ui.lbl("Crew %d/%d seats  ·  %s CR each per mission" % [rl.squad().size(), rl.seats(), g.fmt(rl.SQUAD_FEE)], 8, Style.TEXT),
			ui.btn("Hire: %s CR" % g.fmt(rl.SQUAD_FEE), func(): rl.hire(), lock != "", lock, 8)]))
	var mc = g.get("merc")
	if mc != null:
		body.add_child(ui.header("Wingmen"))
		var full: bool = mc.st().wing.size() >= mc.WING_MAX
		body.add_child(ui.hbox([ui.lbl("Wingmen %d/%d  (%s CR a minute each)" % [mc.st().wing.size(), mc.WING_MAX, g.fmt(mc.WING_WAGE)], 8, Style.TEXT),
			ui.btn("Hire: %s CR" % g.fmt(mc.WING_HIRE), func(): mc.hire_wingman(), full or float(g.S.credits) < mc.WING_HIRE, "", 8),
			ui.btn("Dismiss", func(): mc.dismiss_wingmen(), mc.st().wing.is_empty(), "", 8)]))
	var bs = g.get("base")
	if bs != null:
		body.add_child(ui.header("Hauler"))
		var h: Dictionary = bs.hauler()
		var hl: String = bs.hauler_lock()
		var hrow: HBoxContainer = ui.hbox([ui.lbl(("Hauler %d/%d aboard" % [bs.hold_n(h), bs.HAUL_CAP]) if not h.is_empty() else (hl if hl != "" else "No hauler with you"), 8, Style.TEXT)])
		hrow.add_child(ui.btn("Rent: %s CR" % g.fmt(bs.rent_cost()), func(): bs.call_hauler(false), hl != "" or float(g.S.credits) < bs.rent_cost(), "A hauler and crew for this run", 8))
		hrow.add_child(ui.btn("Send home", func(): bs.send_home(h), h.is_empty() or bs.hold_n(h) == 0, "Fly the load to your base", 8))
		body.add_child(hrow)
	var fl = g.get("fleet")
	if fl != null:
		body.add_child(ui.header("Mining wing  %d/%d" % [fl.wing().size(), fl.wing_size()]))
		var pc: Dictionary = fl.parked_counts()
		if pc.is_empty():
			body.add_child(ui.lbl("No vehicles parked at your base", 8, Style.DIM))
		for k in pc:
			var kk := int(k)
			var wfull: bool = fl.wing().size() >= fl.wing_size()
			body.add_child(ui.hbox([ui.lbl("%s ×%d parked" % [str(g.db.unit(kk).name), int(pc[k])], 8, Style.TEXT),
				ui.btn("Bring 1", func(): fl.hire(kk, 1), wfull, "", 8), ui.btn("Bring all", func(): fl.hire(kk, 99), wfull, "", 8)]))
		body.add_child(_left(ui.btn("Send the wing home (%d)" % fl.wing().size(), func(): fl.send_wing_home(), fl.wing().is_empty(), "", 8)))
	var rent = g.purchases.rentals
	body.add_child(ui.header("Rented hull"))
	if rent.has_active():
		var a: Dictionary = rent.active()
		var l: Label = ui.lbl("", 8, Style.TEXT)
		var nm := str(g.db.hull(int(a.get("hull", 0))).name)
		ui.add_live(l, func(): return "%s  ·  %s left  ·  return it at a Sales Hall desk" % [nm, _hm(rent.time_left())])
		l.text = "%s  ·  %s left" % [nm, _hm(rent.time_left())]
		body.add_child(l)
	else:
		body.add_child(ui.lbl("No rental.", 8, Style.DIM))

func _hm(t: float) -> String:
	t = maxf(0.0, t)
	return "%dm %02ds" % [int(t) / 60, int(t) % 60]

# -------------------------------------------------------------- standing

## Law: wanted levels, fines, the bounty on you, prison and contraband. The
## Security office kiosk is this page with Pay and Turn in switched on.
func build_law(body: VBoxContainer):
	var law = g.law
	if law.in_prison():
		body.add_child(ui.header("Prison"))
		body.add_child(ui.wrap_lbl(str(law.hud_text()) if law.has_method("hud_text") else "You are serving a sentence.", 8, Style.BAD, _w()))
	body.add_child(ui.header("Record"))
	var any := false
	for k in law.st().wanted:
		any = true
		body.add_child(ui.lbl("Wanted %d in %s" % [int(law.st().wanted[k]), g.galaxy.sys(int(k)).name], 8, Style.BAD))
	for k in law.st().fines:
		any = true
		body.add_child(ui.lbl("Fines %s CR in %s (paid when you dock there)" % [g.fmt(float(law.st().fines[k].amount)), g.galaxy.sys(int(k)).name], 8, Style.GOLD))
	# 6.4: faction-wide records, and reports on their way
	for ln in law.wide_lines():
		any = true
		body.add_child(ui.wrap_lbl(str(ln[0]), 8, Style.BAD if ln[1] else Style.GOLD, _w()))
	if law.response_left() >= 0.0:
		body.add_child(ui.lbl("%s on the way: %d s" % [law.responder_name(law.here()), int(ceil(law.response_left()))], 8, Style.BAD))
	if not any:
		body.add_child(ui.lbl("Clean record.", 8, Style.GOOD))
	if law.bounty_on_you() > 0.0:
		body.add_child(ui.lbl("Bounty on your head: %s CR. Hunters will come." % g.fmt(law.bounty_on_you()), 8, Style.BAD))
	body.add_child(ui.lbl("Sentences served %d  ·  escapes %d" % [int(law.st().served), int(law.st().escapes)], 8, Style.DIM))
	if g.get("authority") != null:
		# galaxy 6.1: whose law you are under here and what it costs
		var si: int = g.db.system_of(int(g.S.current))
		body.add_child(ui.header("Local law: %s" % g.authority.name_of(si)))
		body.add_child(ui.wrap_lbl(str(g.authority.of(si).get("line", "")), 8, Style.DIM, _w()))
		body.add_child(ui.lbl("Banned goods: %s" % g.authority.goods_text(si), 8, Style.TEXT))
		# 6.2: how well this law is watched here
		body.add_child(ui.wrap_lbl("Security: %s" % g.authority.security_text(si), 8, Style.TEXT, _w()))
		# 6.3: what that means for you, from your standing and record
		body.add_child(ui.wrap_lbl("Danger to you: %s" % g.authority.danger_text(si), 8, g.authority.danger_col(si), _w()))
		var why := str(g.authority.post_of(si).get("why", ""))
		if why != "":
			body.add_child(ui.wrap_lbl(why + ".", 8, Style.DIM, _w()))
		for row in g.authority.law_rows(si):
			body.add_child(ui.hbox([ui.lbl(str(row[0]), 8, Style.TEXT),
				ui.lbl(str(row[1]), 8, Style.GOOD if str(row[1]) == "Legal" else (Style.BAD if str(row[1]).begins_with("Wanted") else Style.GOLD))]))
	var cb = g.contraband
	if cb != null and cb.total() > 0:
		body.add_child(ui.header("Contraband"))
		for where in ["hold", "hidden", "ghost"]:
			for k in cb.st()[where]:
				body.add_child(ui.lbl("%s x%d  (%s)%s" % [str(cb.GOODS[k].name), int(cb.st()[where][k]), {"hidden": "shielded", "ghost": "hidden hold"}.get(where, "open hold"),
					"  illegal here" if cb.illegal_here(k) else "  legal here"], 8, Style.BAD if cb.illegal_here(k) else Style.TEXT))
		body.add_child(ui.lbl("Sell at a black market: Gallows Rock or a Clan station.", 8, Style.DIM))
	_smuggling(body)
	body.add_child(ui.header("Settle up"))
	body.add_child(ui.wrap_lbl("Pay fines, settle warrants and check your standing in person at a Security office on any exchange concourse.", 8, Style.DIM, _w()))
	if g.exchange != null:
		var rb: Button = ui.btn("Route to the Security office", func(): g.exchange.route_to("law"); ui.close(), g.exchange.can_buy(), "", 8)
		rb.add_theme_color_override("font_color", Style.CYAN)
		body.add_child(_left(rb))
	body.add_child(_left(ui.btn("Reputation and faction ranks", func():
		if ui.dip_ui != null:
			ui.dip_ui.page = "rep"
		ui.open("factions"), false, "", 8)))

## Task 6.5: your smuggler contacts, customs tallies and the paperwork bribe.
func _smuggling(body: VBoxContainer):
	var sm = g.get("smuggling")
	if sm == null:
		return
	var si: int = g.db.system_of(int(g.S.current))
	var pp: float = sm.paper_price(si)
	if pp > 0.0:
		body.add_child(ui.header("Paperwork"))
		body.add_child(ui.wrap_lbl("Your warrant has not reached the rest of %s space yet, and the clerks here are for sale." % g.law.law_title(g.law.wide_key(si)), 8, Style.DIM, _w()))
		var docked: bool = g.merchant.docked()
		body.add_child(_left(ui.btn("Lose the paperwork: %s CR" % g.fmt(pp), func(): sm.lose_paperwork(si); ui.refresh(),
			not docked or float(g.S.credits) < pp, "Dock here first" if not docked else "Stops the warrant spreading", 8)))
	var rows: Array = []
	for k in sm.contacts():
		var c: Dictionary = sm.contact(k)
		var csi: int = sm.contact_si(k)
		if sm.met(k):
			rows.append(["%s, %s: trust %d of %d, runs up to %s" % [str(c.name), str(g.galaxy.sys(csi).name), sm.trust(k), sm.trust_max(), g.merchant.Tiers.NAMES[sm.tier_cap(k)]], Style.TEXT])
		elif g.galaxy.known(csi) >= 1:
			rows.append(["Rumour: a fixer works out of %s" % str(g.galaxy.sys(csi).name), Style.DIM])
	if rows.is_empty() and int(sm.st().bribes) + int(sm.st().declared) == 0:
		return
	body.add_child(ui.header("Smuggling contacts"))
	for r in rows:
		body.add_child(ui.wrap_lbl(str(r[0]), 8, r[1], _w()))
	body.add_child(ui.lbl("Runs delivered %d  ·  lost %d  ·  bribes taken %d  ·  refused %d  ·  declared %d" % [int(sm.st().runs), int(sm.st().lost), int(sm.st().bribes), int(sm.st().refused), int(sm.st().declared)], 8, Style.DIM))

# ---------------------------------------------------------------- market

## Every hull on sale, by maker, with a route to the Sales Hall. Buying,
## renting and insuring happen there in person (proposal decision 2).
func build_ships(body: VBoxContainer):
	body.add_child(ui.wrap_lbl("Every hull on the market. Ships are bought in person. Every station's yard sells a range of small ships; medium and larger hulls are sold only on planets: land at a capital city and visit its maker showroom. Insure your hulls at any station (Ship > Insurance). Your own hulls are in Ship > Hangar.", 8, Style.DIM, _w()))
	var by := {}
	var order: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		var br: String = ui.w_ship.main_brand(h)
		if not by.has(br):
			by[br] = []
			order.append(br)
		by[br].append(i)
	for br in order:
		body.add_child(ui.header(str(br)))
		for i in by[br]:
			var h: Dictionary = g.db.hull(i)
			var own: bool = g.S.hull_owned.has(i)
			var price: float = g.purchases.hull_cost(i)
			body.add_child(ui.hbox([ui.lbl(str(h.name), 8, Color.WHITE if own else Style.TEXT),
				ui.lbl("%s  ·  class %s" % [str(h.get("role", "")), str(h.get("cls", "S")).to_upper()], 8, Style.DIM),
				ui.lbl("OWNED" if own else g.fmt(price) + " CR", 8, Style.GOOD if own else Style.GOLD)]))

# ----------------------------------------------------------------- craft

## Ship > Blueprints: every bench blueprint, what it needs and where it's
## made, then (v0.79) factory blueprints and retrofits from the old Plans page.
## Crafting itself happens at a bench (the Bench tab says where).
func build_recipes(body: VBoxContainer):
	var cr = g.crafting
	body.add_child(ui.wrap_lbl("Blueprints you own and the ones still to find. Make them at a crafting bench: a station fabricator, your base's workshop bench or galley, or a ship's bench.", 8, Style.DIM, _w()))
	body.add_child(ui.lbl("%d of %d blueprints  ·  %s" % [cr.owned_count(), cr.bps().size(), _job_text()], 8, Style.CYAN))
	for tab in cr.TABS:
		if tab == "blueprints":
			continue
		var list: Array = []
		for b in cr.bps():
			if str(cr.KIND_TAB.get(str(b.kind), "")) == tab:
				list.append(b)
		if list.is_empty():
			continue
		body.add_child(ui.header(str(cr.TAB_NAMES[tab])))
		var where: Array = []
		for ctx in cr.CTX_NAMES:
			if cr.tabs_for(ctx).has(tab):
				where.append(str(cr.CTX_NAMES[ctx]))
		body.add_child(ui.lbl("Made at: " + ", ".join(where), 8, Style.DIM))
		list.sort_custom(func(a, b): return int(cr.has(str(a.key))) > int(cr.has(str(b.key))))
		for b in list:
			var owned: bool = cr.has(str(b.key))
			var mats: String = cr.ing_short(b) if str(b.kind) == "meal" else cr.short_text(cr.mats_for(b))
			body.add_child(ui.hbox([ui.lbl(str(b.name), 8, Color.WHITE if owned else Style.DIM),
				ui.lbl(mats if owned else "no blueprint  ·  " + cr.source_text(b), 8, Style.TEXT if owned else Style.DIM)]))
	# v0.79: factory blueprints and retrofits (the old Corp > Plans page)
	ui.w_industry.build_plans()

func _job_text() -> String:
	var j: Dictionary = g.crafting.current_job()
	if j.is_empty():
		return "bench idle"
	return "working: %s, %s left" % [str(j.name), g.crafting.time_text(float(j.left))]

## Ship gear made from your corporation's stock (v0.71: part of the Bench
## page; the separate Refine tab is gone, and parts are made by your plants
## on Auto in Corp > Industry).
func build_stock_gear(body: VBoxContainer):
	var go = g.goals
	body.add_child(ui.header("Ship gear from stock"))
	body.add_child(ui.wrap_lbl("Gear made from your corporation's stock. Its parts come from your plants on Auto (Corp > Industry).", 8, Style.DIM, _w()))
	var tabs := HBoxContainer.new()
	for t in range(6):
		var tt := t
		var b: Button = ui.btn("ALL" if t == 0 else "T%d" % t, func(): refine_tier = tt, false, "" if t == 0 else g.db.tier_name(t) + " tier", 8)
		if t == refine_tier:
			b.add_theme_color_override("font_color", Style.ACCENT)
		tabs.add_child(b)
	body.add_child(tabs)
	var rows: Array = []
	var hidden := 0
	for c in go.craft_list():
		if not c.has("eq"):
			continue
		if refine_tier != 0 and go.craft_tier(c) != refine_tier:
			continue
		if not go.craft_known(c):
			hidden += 1
			continue
		rows.append(c)
	rows.sort_custom(func(a, b):
		var ca: bool = go.can_craft(a)
		var cb: bool = go.can_craft(b)
		if ca != cb:
			return ca
		return go.craft_tier(a) * 2 + int(a.has("eq")) < go.craft_tier(b) * 2 + int(b.has("eq")))
	for c in rows:
		var key := str(c.key)
		var lock: String = go.craft_lock(c)
		var can: bool = go.can_craft(c)
		var name_l: Label = ui.lbl("%s%s   T%d" % [go.craft_name(c), "  [gear]" if c.has("eq") else "", go.craft_tier(c)], 8, Style.GOOD if can else (Style.DIM if lock != "" else Style.TEXT))
		name_l.custom_minimum_size.x = 260
		var need: Label = ui.lbl(lock if lock != "" else "Needs " + g.db.mats_text(go.craft_mats(c)), 8, Style.BAD if lock != "" else Style.DIM)
		need.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row: HBoxContainer = ui.hbox([name_l, need])
		row.add_child(ui.btn("Craft", func(): go.craft(key, 1), not can, "", 8))
		if lock == "" and not can:
			row.add_child(ui.btn("Track", func(): go.set_goal("gear:" + key, true), false, "Show it in the tracker; plants on Auto make the parts", 8))
		body.add_child(row)
	if hidden > 0:
		body.add_child(ui.lbl("? ? ?  %d recipes need materials you haven't found" % hidden, 8, Style.DIM))

## The bench: what it's making, the queue, and where the benches are.
func build_bench(body: VBoxContainer):
	var cr = g.crafting
	body.add_child(ui.header("Bench queue"))
	var jl: Label = ui.lbl(_job_text(), 8, Style.CYAN)
	ui.add_live(jl, func(): return _job_text())
	body.add_child(jl)
	var q: Array = cr.st().get("queue", [])
	for j in q:
		var bp: Dictionary = cr.bp(str(j.get("key", "")))
		body.add_child(ui.lbl("·  %s  ·  %s" % [str(bp.get("name", j.get("key", ""))), cr.time_text(float(j.get("left", 0.0)))], 8, Style.TEXT))
	if q.is_empty():
		body.add_child(ui.lbl("Nothing queued (up to %d jobs)." % cr.MAX_QUEUE, 8, Style.DIM))
	build_stock_gear(body)
	body.add_child(ui.header("Where to craft"))
	for ctx in cr.CTX_NAMES:
		var tabs: Array = []
		for t in cr.tabs_for(ctx):
			tabs.append(str(cr.TAB_NAMES.get(t, t)))
		var where: String = {"workshop": "the workshop at your home base", "galley": "the galley at your home base",
			"station": "the Ordnance shop on any exchange", "ship": "aboard ships with a bench, in the hangar"}.get(ctx, "")
		body.add_child(ui.hbox([ui.lbl(str(cr.CTX_NAMES[ctx]), 8, Color.WHITE), ui.lbl(where + "  ·  " + ", ".join(tabs), 8, Style.DIM)]))
	if g.exchange != null:
		var rb: Button = ui.btn("Route to the nearest station fabricator", func(): g.exchange.route_to("ordnance"); ui.close(), g.exchange.can_buy(), "", 8)
		rb.add_theme_color_override("font_color", Style.CYAN)
		body.add_child(_left(rb))
