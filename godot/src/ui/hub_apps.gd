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
const Page := preload("res://src/ui/page_kit.gd")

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

## v0.218: pictures first: your numbers, what you track as cards with bars,
## the apps as tiles that say what is going on in each, then the news.
func build_home(body: VBoxContainer):
	var cl: Dictionary = g.goals.corp_level() if g.get("goals") != null else {}
	var wi := int(g.S.current)
	var gr := Page.grid(ui, 300.0, 3)
	var cw := Page.cell_w(gr)
	body.add_child(gr)
	gr.add_child(_hero(cw, "coin", Style.GOLD, "Credits", g.fmt(float(g.S.credits)) + " CR", "%d plans owned" % g.plans.owned_count(), -1.0))
	if not cl.is_empty():
		gr.add_child(_hero(cw, "corp", Style.CYAN, "Corporation", "LEVEL %d" % int(cl.level), "%s / %s XP" % [g.fmt(cl.xp), g.fmt(cl.next)], float(cl.frac)))
	var hull: Dictionary = g.db.hull(int(g.S.hull_id))
	var pic: TextureRect = ui.vicon(g.vworld.hull_thumb(int(g.S.hull_id)) if g.vworld else null, Vector2(96, 60))
	gr.add_child(_hero(cw, "ship", Style.ACCENT, "Flying", str(hull.name).to_upper(), "At %s, %s" % [str(g.db.planets[wi].name), str(g.db.systems[g.db.system_of(wi)].name)], -1.0, pic))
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
	var tg := Page.grid(ui, 300.0, 3)
	var tw := Page.cell_w(tg)
	for p in g.contracts_app.tracker_lines():
		tg.add_child(Page.card(ui, tw, {"icon": "jobs", "col": p[0], "title": str(p[1]), "tag": str(p[2]), "tag_col": Style.GOLD}))
	if g.get("goals") != null:
		for e in g.goals.tracker_lines():
			var v: String = str(e.get("value_text", ""))
			var d := {"icon": "race", "col": e.get("color", Style.ACCENT), "title": str(e.get("text", ""))}
			if e.has("progress"):
				d.bar = float(e.progress)
				if v == "":
					v = "%d%%" % int(float(e.progress) * 100.0)
			d.tag = v
			tg.add_child(Page.card(ui, tw, d))
	var any := tg.get_child_count() > 0
	if any:
		body.add_child(tg)
	else:
		tg.free()
	var n: int = g.contracts_app.active_count()
	body.add_child(ui.hbox([ui.lbl("%d active job%s" % [n, "" if n == 1 else "s"] if any or n > 0 else "Nothing tracked. Pin jobs in Contracts.", 8, Style.DIM),
		ui.btn("Contracts  " + g.controls.hotkey("win_contracts"), func(): ui.open("c_active" if n > 0 else "c_all"), false, "", 8)]))
	# every app, as a big tile with what is going on in it
	body.add_child(ui.header("Apps"))
	var grid := Page.grid(ui, 190.0, 6)
	var aw := Page.cell_w(grid)
	body.add_child(grid)
	for i in range(Routes.APPS.size()):
		var a: Array = Routes.APPS[i]
		if str(a[0]) != "home":
			grid.add_child(_app_tile(a, i, aw))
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

## A big number on a card: Home's top row.
func _hero(w: float, icon: String, col: Color, cap: String, big: String, sub: String, frac: float, pic: Control = null) -> PanelContainer:
	var c := PanelContainer.new()
	c.custom_minimum_size.x = w
	c.add_theme_stylebox_override("panel", Page.box(col))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	c.add_child(h)
	h.add_child(Page.plate(pic if pic != null else Style.icon_rect(icon, 4, col), col, Vector2(100, 64) if pic != null else Vector2(64, 64)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Kit.text(ui, "label", cap, Style.DIM))
	v.add_child(Kit.text(ui, "number", big, col))
	if frac >= 0.0:
		var b: Control = ui.bar(w - 100.0, 7, col)
		b.value = frac
		v.add_child(b)
	v.add_child(ui.lbl(sub, 8, Style.DIM))
	return c

## An app as a tile: icon, name, its key and one live line. The whole tile is
## the button.
func _app_tile(a: Array, i: int, w: float) -> Button:
	var id: String = a[0]
	var line := ""
	match id:
		"contracts":
			var n: int = g.contracts_app.active_count()
			line = "%d active" % n if n > 0 else "No active jobs"
		"map": line = str(g.db.systems[g.db.system_of(int(g.S.current))].name)
		"ship": line = str(g.db.hull(int(g.S.hull_id)).name)
		"corp": line = "%d vehicles" % int(g.progress.units_total())
		"market": line = "Goods and ore prices"
		"records": line = "Wanted" if g.law.max_wanted() > 0 else "Clean record"
	var b: Button = ui.btn("", func(): ui.open(id), false, "%s  [%d]" % [a[1], (i + 1) % 10], 8)
	b.custom_minimum_size = Vector2(w, 64)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	var ic := Style.icon_rect(str(a[2]), 3, Style.ACCENT)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Kit.text(ui, "strong", str(a[1]), Color.WHITE))
	v.add_child(ui.lbl(line, 8, Style.BAD if line == "Wanted" else Style.DIM))
	h.add_child(v)
	b.add_child(h)
	return b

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
	var col: Color = nw.color(str(e.kind))
	return Page.card(ui, _w(), {"icon": "news", "px": Vector2(40, 40), "col": col, "title": str(e.text) if str(e.text).length() < 90 else nw.kind_name(str(e.kind)),
		"tag": ("NEW  " if fresh else "") + nw.ago(float(e.t)), "tag_col": Style.GOLD if fresh else Style.DIM,
		"sub": "" if str(e.text).length() < 90 else str(e.text), "chips": [[nw.kind_name(str(e.kind)), col], [src, Style.DIM]]})

# ---------------------------------------------------------------- people

## Named characters (10.3): the people you know of, by role, each with a
## portrait and how they feel about you.
func build_people(body: VBoxContainer):
	var pp = g.people
	body.add_child(Page.intro(ui, "The people who run the galaxy and the ones who work its edges. Dock at a station to meet its fixer or broker."))
	if g.get("story") != null:
		# story chains (9.5b): whose story, where it stands, or what it waits on
		body.add_child(ui.header("Stories"))
		var sg := Page.grid(ui, 380.0, 3)
		for r in g.story.rows():
			var col: Color = Style.GOLD if bool(r.open) else (Style.CYAN if bool(r.closed) else Style.DIM)
			var who := str(r.who)
			sg.add_child(Page.card(ui, Page.cell_w(sg), {"pic": _face(who), "px": Vector2(56, 56), "col": col if col != Style.DIM else Style.STEEL_LIGHT, "title": str(r.name),
				"tag": pp.name_of(who), "tag_col": Style.DIM, "sub": str(r.pitch), "chips": [[str(r.line), col]]}))
		body.add_child(sg)
	var dir: Array = pp.directory()
	for grp in dir:
		body.add_child(ui.header(str(pp.ROLE_NAMES.get(grp[0], grp[0]))))
		var gr := Page.grid(ui, 380.0, 3)
		for k in grp[1]:
			gr.add_child(_person_row(str(k), Page.cell_w(gr)))
		body.add_child(gr)
	var past: Array = []
	for k in pp.keys():
		for nm in pp.rec(k).get("past", []):
			past.append("%s (%s)" % [str(nm), pp.title_of(k)])
	if not past.is_empty():
		body.add_child(ui.header("Former"))
		body.add_child(ui.wrap_lbl(", ".join(past), 8, Style.DIM, _w()))

func _face(k: String, scale := 5) -> TextureRect:
	var pp = g.people
	return Page.face(pp.name_of(k), pp.role(k), str(pp.def(k).get("side", "")), scale)

func _person_row(k: String, w: float) -> Control:
	var pp = g.people
	var st: String = pp.status(k)
	var v: int = pp.rapport(k)
	var feel: Color = Style.GOOD if v > 0 else (Style.BAD if v < 0 else Style.DIM)
	var chips: Array = [[pp.status_text(k), Style.GOLD if st != "active" else Style.CYAN], [pp.rapport_text(k), feel]]
	var lines: Array = []
	var d: Dictionary = pp.last_deed(k)
	if not d.is_empty():
		lines.append(["Lately: %s (%s)" % [str(d.text), g.news.ago(float(d.t)) if g.get("news") != null else ""], Style.TEXT])
	return Page.card(ui, w, {"pic": _face(k, 7), "px": Vector2(74, 74), "col": Page.side_col(str(pp.def(k).get("side", ""))), "title": pp.name_of(k),
		"sub": pp.title_of(k), "lines": [[str(pp.def(k).line), Style.DIM]] + lines, "chips": chips})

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
	var gr := Page.grid(ui, 330.0, 3)
	body.add_child(gr)
	for e in ow.fleet():
		var i := int(e[0])
		var h: Dictionary = g.db.hull(i)
		var rented: bool = pu.rentals.is_rented(i)
		var n := int(e[1])
		var ready: int = ow.ready_copies(i)
		var stw: int = ow.stowed_total(i)
		var chips: Array = [["Covered by the hire firm" if rented else ("Free starter" if ow.is_starter(i) else "Insured, claim %s CR" % g.fmt(ow.fee(i))), Style.GOOD]]
		if n > 1:
			chips.append(["%d owned" % n, Style.CYAN])
		if stw > 0:
			chips.append(["%d in a hangar" % stw, Style.CYAN])
		if ready < n:
			chips.append(["%d in a claim" % (n - ready), Style.BAD])
		var flying := i == int(g.S.hull_id)
		gr.add_child(_ship_card(i, Page.cell_w(gr), {"tag": "FLYING" if flying else "", "tag_col": Style.GOLD, "sub": str(h.get("role", "")), "chips": chips}))
	body.add_child(_left(ui.btn("Cargo insurance (Market > Commodities)", func(): ui.open("trade"), false, "", 8)))

## A hull as a card: its voxel model, its maker's colour, whatever d adds.
func _ship_card(i: int, w: float, d: Dictionary) -> PanelContainer:
	var h: Dictionary = g.db.hull(i)
	var c := {"pic": ui.vicon(g.vworld.hull_thumb(i) if g.vworld else null, Vector2(100, 58)), "px": Vector2(106, 62),
		"col": Color(str(h.get("color", "#888888"))).lightened(0.25), "title": str(h.name)}
	c.merge(d, true)
	return Page.card(ui, w, c)

# ------------------------------------------------------------------ corp

## Read-only view of your home base, from anywhere (the planner is at the
## base's command hub terminal).
const MODULE_ICONS := {"core": "home", "armoury": "gun", "workshop": "craft", "quarters": "people", "cargo": "crate", "galley": "food",
	"medbay": "rescue", "hydroponics": "leaf", "observatory": "overlay", "obs": "overlay", "hangar": "ship", "power": "industry", "range": "combat"}

func build_base(body: VBoxContainer):
	var hm = g.get("home")
	var bs = g.get("base")
	if bs != null:
		var s: Dictionary = bs.st()
		body.add_child(ui.header("%s at %s" % [str(bs.option_of_base().name), str(g.db.planets[bs.base_wi()].name)]))
		var items: Array = []
		if hm != null:
			items.append(["ROOMS", str(hm.cells().size()), -1.0, Style.CYAN])
			items.append(["ARMOURY", "%d/%d guns" % [hm.guns().size(), hm.gun_cap()], float(hm.guns().size()) / maxf(1.0, float(hm.gun_cap())), Style.ACCENT])
			items.append(["SPARE PARTS", str(hm.stored_equipment().size()), -1.0, Style.TEXT])
		items.append(["HAULER RUNS", str(int(s.rented)), -1.0, Style.TEXT])
		items.append(["ORE DELIVERED", g.fmt(float(s.delivered)), -1.0, Style.GOLD])
		items.append(["HAULERS LOST", str(int(s.lost)), -1.0, Style.BAD if int(s.lost) > 0 else Style.DIM])
		body.add_child(Page.tiles(ui, items, 130.0))
	if hm != null and hm.has_method("cells"):
		body.add_child(ui.header("Rooms"))
		var counts := {}
		for c in hm.cells():
			var nm := str(c.get("key", "module")) if c is Dictionary else str(c)
			counts[nm] = int(counts.get(nm, 0)) + 1
		var gr := Page.grid(ui, 200.0, 5)
		for k in counts:
			var ic := "module"
			for m in MODULE_ICONS:
				if str(k).begins_with(m):
					ic = MODULE_ICONS[m]
					break
			gr.add_child(Page.card(ui, Page.cell_w(gr), {"icon": ic, "title": str(k).capitalize(), "tag": "×%d" % int(counts[k]) if int(counts[k]) > 1 else ""}))
		body.add_child(gr)
	body.add_child(ui.wrap_lbl("Build and theme rooms at the planner terminal in your base's command hub.", 8, Style.DIM, _w()))

## Everyone working for you: bots, hired crew, wingmen, haulers, your
## parked vehicles and a rented hull, with their timers.
func build_crew(body: VBoxContainer):
	g.career_ui.build_companions(body)
	body.add_child(ui.header("Hired help"))
	var gr := Page.grid(ui, 340.0, 3)
	var cw := Page.cell_w(gr)
	body.add_child(gr)
	var rl = g.get("roles")
	if rl != null:
		var lock: String = rl.hire_lock()
		var n: int = rl.squad().size()
		gr.add_child(Page.card(ui, cw, {"icon": "onfoot", "col": Style.ACCENT, "title": "Dropship crew", "tag": "%d/%d" % [n, rl.seats()], "dim": lock != "" and n == 0,
			"sub": "Fight beside you on foot. %s CR each per mission." % g.fmt(rl.SQUAD_FEE), "lines": [[lock, Style.DIM]] if lock != "" else [],
			"acts": [ui.btn("Hire: %s CR" % g.fmt(rl.SQUAD_FEE), func(): rl.hire(), lock != "", lock, 8)]}))
	var mc = g.get("merc")
	if mc != null:
		var wn: int = mc.st().wing.size()
		gr.add_child(Page.card(ui, cw, {"icon": "fleet", "col": Style.CYAN, "title": "Wingmen", "tag": "%d/%d" % [wn, mc.WING_MAX], "bar": float(wn) / float(mc.WING_MAX),
			"sub": "Fighters that fly with you. %s CR a minute each." % g.fmt(mc.WING_WAGE),
			"acts": [ui.btn("Hire: %s CR" % g.fmt(mc.WING_HIRE), func(): mc.hire_wingman(), wn >= mc.WING_MAX or float(g.S.credits) < mc.WING_HIRE, "", 8),
				ui.btn("Dismiss", func(): mc.dismiss_wingmen(), wn == 0, "", 8)]}))
	var bs = g.get("base")
	if bs != null:
		gr.add_child(_hauler_card(cw))
	var rent = g.purchases.rentals
	if rent.has_active():
		var a: Dictionary = rent.active()
		var l: Label = ui.lbl("", 8, Style.TEXT)
		ui.add_live(l, func(): return "%s left" % _hm(rent.time_left()))
		l.text = "%s left" % _hm(rent.time_left())
		gr.add_child(_ship_card(int(a.get("hull", 0)), cw, {"tag": "RENTED", "tag_col": Style.GOLD, "sub": "Return it at a Sales Hall desk", "acts": [l]}))
	else:
		gr.add_child(Page.card(ui, cw, {"icon": "ship", "title": "Rented hull", "dim": true, "sub": "No rental. Rent a ship at any Sales Hall."}))
	_wing_cards(body)

func _hauler_card(cw: float) -> PanelContainer:
	var bs = g.base
	var h: Dictionary = bs.hauler()
	var hl: String = bs.hauler_lock()
	var n: int = bs.hold_n(h) if not h.is_empty() else 0
	return Page.card(ui, cw, {"icon": "crate", "col": Style.GOLD, "title": "Hauler", "tag": "%d/%d aboard" % [n, bs.HAUL_CAP] if not h.is_empty() else "", "bar": float(n) / float(bs.HAUL_CAP),
		"sub": "Takes your ore home from far fields." if hl == "" or not h.is_empty() else hl,
		"acts": [ui.btn("Rent: %s CR" % g.fmt(bs.rent_cost()), func(): bs.call_hauler(false), hl != "" or float(g.S.credits) < bs.rent_cost(), "A hauler and crew for this run", 8),
			ui.btn("Send home", func(): bs.send_home(h), h.is_empty() or n == 0, "Fly the load to your base", 8)]})

## Your own vehicles parked at the base: bring some along for a run.
func _wing_cards(body: VBoxContainer):
	var fl = g.get("fleet")
	if fl == null:
		return
	body.add_child(ui.header("Mining wing  %d/%d" % [fl.wing().size(), fl.wing_size()]))
	var pc: Dictionary = fl.parked_counts()
	if pc.is_empty():
		body.add_child(ui.lbl("No vehicles parked at your base", 8, Style.DIM))
	else:
		var gr := Page.grid(ui, 300.0, 4)
		var wfull: bool = fl.wing().size() >= fl.wing_size()
		for k in pc:
			var kk := int(k)
			gr.add_child(Page.card(ui, Page.cell_w(gr), {"pic": ui.vicon(g.vworld.unit_thumb(kk) if g.vworld else null, Vector2(72, 44)), "px": Vector2(78, 48), "title": str(g.db.unit(kk).name),
				"tag": "×%d parked" % int(pc[k]), "acts": [ui.btn("Bring 1", func(): fl.hire(kk, 1), wfull, "", 8), ui.btn("Bring all", func(): fl.hire(kk, 99), wfull, "", 8)]}))
		body.add_child(gr)
	body.add_child(_left(ui.btn("Send the wing home (%d)" % fl.wing().size(), func(): fl.send_wing_home(), fl.wing().is_empty(), "", 8)))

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
	var lw: int = law.max_wanted()
	var owed := 0.0
	for k in law.st().fines:
		owed += float(law.st().fines[k].amount)
	body.add_child(Page.tiles(ui, [["CRIME", "%d of 5" % lw, float(lw) / 5.0, Style.BAD if lw > 0 else Style.GOOD],
		["FINES", g.fmt(owed) + " CR", -1.0, Style.GOLD if owed > 0.0 else Style.DIM],
		["BOUNTY ON YOU", g.fmt(law.bounty_on_you()) + " CR", -1.0, Style.BAD if law.bounty_on_you() > 0.0 else Style.DIM],
		["SENTENCES", str(int(law.st().served)), -1.0, Style.TEXT], ["ESCAPES", str(int(law.st().escapes)), -1.0, Style.TEXT]], 130.0))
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
		var fl := Page.flow()
		for row in g.authority.law_rows(si):
			var pen := str(row[1])
			fl.add_child(Page.chip(ui, "%s: %s" % [str(row[0]), pen], Style.GOOD if pen == "Legal" else (Style.BAD if pen.begins_with("Wanted") else Style.GOLD)))
		body.add_child(fl)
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
	body.add_child(ui.wrap_lbl("Every hull on the market, bought in person. Station yards sell small ships; land at a capital city for medium and larger ones. A few can't be bought, only earned.", 8, Style.DIM, _w()))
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
		var gr := Page.grid(ui, 330.0, 3)
		body.add_child(gr)
		(by[br] as Array).sort_custom(func(a, b): return float(g.db.hull(a).price) < float(g.db.hull(b).price))
		for i in by[br]:
			var h: Dictionary = g.db.hull(i)
			var own: bool = g.S.hull_owned.has(i)
			var cls := str(h.get("cls", "S")).to_upper()
			gr.add_child(_ship_card(i, Page.cell_w(gr), {"tag": "OWNED" if own else g.laurels.tag(i) if g.laurels.earned_only(i) else g.fmt(g.purchases.hull_cost(i)) + " CR", "tag_col": Style.GOOD if own else Style.GOLD,
				"sub": str(h.get("role", "")) if own or not h.has("earned") else str(h.earned), "tip": str(h.get("desc", "")) + ("" if own or g.hull_lock(i) == "" else "\n" + g.hull_lock(i)),
				"chips": [[str(ui.w_ship.CLASS_NAMES.get(cls, cls)).capitalize(), Style.CYAN], ["Cargo %d" % int(h.get("cargo", 10)), Style.DIM], ["Speed %d" % int(200.0 * float(h.get("spd", 1.0))), Style.DIM]]}))

# ----------------------------------------------------------------- craft

## Ship > Blueprints: every bench blueprint, what it needs and where it's
## made, then (v0.79) factory blueprints and retrofits from the old Plans page.
## Crafting itself happens at a bench (the Bench tab says where).
func build_recipes(body: VBoxContainer):
	var cr = g.crafting
	body.add_child(Page.tiles(ui, [["BLUEPRINTS", "%d of %d" % [cr.owned_count(), cr.bps().size()], float(cr.owned_count()) / float(cr.bps().size()), Style.CYAN],
		["BENCH", _job_text().capitalize() if cr.current_job().is_empty() else _job_text(), -1.0, Style.GOLD]], 220.0))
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
		var gr := Page.grid(ui, 300.0, 4)
		body.add_child(gr)
		for grp in _bp_groups(list):
			gr.add_child(_bp_card(grp, Page.cell_w(gr)))
	# v0.79: factory blueprints and retrofits (the old Corp > Plans page)
	ui.w_industry.build_plans()

const BP_ICONS := {"rate": "combat", "dmg": "gun", "speed": "ship", "mining": "gem", "cargo": "crate", "regen": "shield", "turn": "gear", "hull": "armour"}

## Mods come in marks (Mk I to III): one card per mod, the marks as chips.
## The ones you can make come first.
func _bp_groups(list: Array) -> Array:
	var by := {}
	for b in list:
		var id := "mod:" + str(b.stat) if str(b.kind) == "mod" else str(b.key)
		if not by.has(id):
			by[id] = []
		by[id].append(b)
	var out: Array = by.values()
	for grp in out:
		grp.sort_custom(func(a, b): return int(a.get("mk", 0)) < int(b.get("mk", 0)))
	var score := func(grp: Array) -> int: return grp.filter(func(b): return g.crafting.has(str(b.key))).size()
	var order := {}
	for i in range(out.size()):
		order[str(out[i][0].key)] = i - 1000 * int(score.call(out[i]))
	out.sort_custom(func(a, b): return int(order[str(a[0].key)]) < int(order[str(b[0].key)]))
	return out

func _bp_card(grp: Array, w: float) -> PanelContainer:
	var cr = g.crafting
	var best: Dictionary = {}
	var next: Dictionary = {}
	for b in grp:
		if cr.has(str(b.key)):
			best = b
		elif next.is_empty():
			next = b
	var b0: Dictionary = best if not best.is_empty() else grp[0]
	var kind := str(b0.kind)
	var ic := str({"mod": BP_ICONS.get(str(b0.get("stat", "")), "module"), "weapon": "gun", "munition": "mag", "hide": "hide", "meal": "food"}.get(kind, "module"))
	var owned := not best.is_empty()
	var d := {"icon": ic, "dim": not owned, "col": Style.CYAN if owned else Style.STEEL_LIGHT, "title": str(b0.name).get_slice(" Mk ", 0), "sub": str(b0.get("desc", ""))}
	if grp.size() == 1:
		d.tag = "OWNED" if owned else ""
		d.tag_col = Style.GOOD
	else:
		var chips: Array = []
		for b in grp:
			chips.append(["Mk %s" % "I".repeat(int(b.mk)), Style.GOOD if cr.has(str(b.key)) else Style.STEEL_LIGHT])
		d.chips = chips
	d.lines = []
	if owned:
		d.lines.append(["Needs " + (cr.ing_short(best) if kind in ["meal", "hide"] else cr.short_text(cr.mats_for(best))), Style.TEXT])
	if not next.is_empty():
		d.lines.append(["%s: %s" % ["Find it" if grp.size() == 1 else "Mk %s" % "I".repeat(int(next.mk)), cr.source_text(next)], Style.GOLD.darkened(0.15)])
	return Page.card(ui, w, d)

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
