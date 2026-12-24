extends RefCounted
## Corp > Outposts (v0.83): buy land claims and plan your planet outposts
## (src/planets/outposts.gd). The claim terminal on the ground opens this
## page too. Pick a module, then click a green square on the plot; click a
## module to sell or repair it.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Models := preload("res://src/ui/page_model.gd")
const Outposts := preload("res://src/planets/outposts.gd")

static var view := -1        # the claim's planet being planned (-1: where you are, or your first)
static var pick := ""
static var sel := -1

static func build(ui, body: VBoxContainer):
	var g = ui.g
	var op = g.outposts
	var w: float = clampf(ui.content_size().x - 30.0, 360.0, 900.0)
	var here := int(g.S.current)
	body.add_child(ui.wrap_lbl("Buy a land claim on a planet, then build your outpost on it from modules: drills on the ore seams fill the silo while you're away. Fly down, load the silo into your hold and sell it at a station. Leave it full too long and raiders come for it. With your station above the planet (or a comms uplink) the silo is lifted to your corporation stock and your base's cargo bay.", 8, Style.DIM, w))
	# a claim where you are
	if not op.has_claim(here):
		var lock: String = op.claim_lock(here)
		body.add_child(ui.header("Land claim on %s" % str(g.db.planets[here].name)))
		var cb: Button = ui.btn("Buy a land claim: %s CR" % g.fmt(op.claim_cost(here)) if lock == "" or lock.begins_with("Needs") else lock, func():
			if op.claim(here):
				view = here
				pick = ""
				sel = -1, lock != "", "A flat plot with ore seams, and a new landing site on this planet", 8)
		body.add_child(Page.card(ui, minf(w, 520.0), {"px": Vector2(150, 104), "title": "Land claim", "tag": g.fmt(op.claim_cost(here)) + " CR", "tag_col": Style.GOLD,
			"sub": "A flat plot with ore seams, and a new landing site on this planet", "acts": [cb]}.merged(Models.pic("vx_struct_outpost"))))
	if op.claims().is_empty():
		body.add_child(ui.lbl("No outposts yet.", 8, Style.DIM))
		return
	if view < 0 or not op.has_claim(view):
		view = here if op.has_claim(here) else int(op.claims().keys()[0])
	# your claims
	body.add_child(ui.header("Your outposts"))
	var row := HFlowContainer.new()
	for k in op.claims():
		var wi := int(k)
		var tag := "%s  ·  silo %d/%d" % [str(g.db.planets[wi].name), op.silo_units(wi), op.silo_cap(wi)]
		if op.raid_active(wi):
			tag += "  ·  RAID"
		var b: Button = ui.btn(tag, func():
			view = wi
			pick = ""
			sel = -1, wi == view, "", 8)
		if op.raid_active(wi):
			b.add_theme_color_override("font_color", Style.BAD)
		row.add_child(b)
	body.add_child(row)
	_claim(ui, body, view, w)

static func _claim(ui, body: VBoxContainer, wi: int, w: float):
	var g = ui.g
	var op = g.outposts
	body.add_child(ui.header("%s outpost" % str(g.db.planets[wi].name)))
	var u: Dictionary = op.utilities(wi)
	var pw: Vector2i = u.power
	var lf: Vector2i = u.life
	var util := "Power %d/%d" % [pw.y, pw.x]
	if lf != Vector2i.ZERO:
		util += "  ·  life support %d/%d" % [lf.y, lf.x]
	body.add_child(ui.lbl(util + ("" if op.powered(wi) else "  ·  NO POWER: drills stopped"), 8, Style.GOLD if op.utilities_ok(u) else Style.BAD))
	body.add_child(ui.lbl("Silo %d/%d: %s" % [op.silo_units(wi), op.silo_cap(wi), op.silo_text(wi)], 8, Style.TEXT))
	var fl: float = op.full_left(wi)
	if fl >= 0.0:
		body.add_child(ui.lbl("SILO FULL: raiders come for it in about %d min unless you collect it" % maxi(1, int(ceil(fl / 60.0))), 8, Style.BAD))
	if not op.cells_of(wi, "lab").is_empty():
		var lk: String = op.lab_product(wi)
		body.add_child(ui.lbl("Drug lab: about %d %s an hour (sells only at a black market)" % [int(roundf(op.lab_rate(wi) * 3600.0)), str(g.contraband.GOODS[lk].name)], 8, Color("#c08cff")))
	var drills: Array = op.cells_of(wi, "drill")
	if not drills.is_empty():
		var per_min := 0.0
		for d in drills:
			var sm: Dictionary = op.seam_at(wi, int(d.x), int(d.y))
			if not sm.is_empty() and bool(d.get("on", true)):
				per_min += op.drill_rate(wi, int(sm.res)) * 60.0 * float(g.db.res(int(sm.res)).value)
		body.add_child(ui.lbl("Drills: about %s CR of ore a minute" % g.fmt(per_min), 8, Style.CYAN))
	if op.has_station(wi):
		body.add_child(ui.lbl("Your station above lifts the silo to your stock and cargo bay (contraband stays down).", 8, Style.GOOD))
	elif op.working(wi, "uplink") > 0:
		body.add_child(ui.lbl("The uplink lifts the silo to your stock and cargo bay, 85% arrives (contraband stays down).", 8, Style.GOOD))
	else:
		body.add_child(ui.lbl("Land and load the silo into your hold, then sell it at a station. Or build a comms uplink.", 8, Style.DIM))
	var landed: bool = g.get("landing") != null and g.landing.landed_site() == op.site_key(wi)
	if landed and op.silo_units(wi) > 0:
		var lb: Button = ui.btn("Load the silo into your hold", func():
			var n: int = op.load_hold(wi)
			g.notify("Loaded %d units" % n, Color("#8fe07a")), false, "", 8)
		lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(lb)
	var sec: String = g.universe.security_of_planet(wi)
	if op.raid_active(wi):
		body.add_child(ui.lbl("RAID! Land within %d s to fight them off, or the turrets hold with a %d%% chance." % [int(op.raid(wi).t), int(op.win_chance(wi) * 100.0)], 8, Style.BAD))
	elif Outposts.RAID_EVERY.has(sec):
		body.add_child(ui.lbl("Raiders hit outposts out here now and then. Turrets: %d (hold %d%% of unanswered raids)" % [op.working(wi, "turret"), int(op.win_chance(wi) * 100.0)], 8, Style.DIM))
	else:
		body.add_child(ui.lbl("Secured space: raiders only come for a silo left full too long.", 8, Style.DIM))
	# the plot
	var map := PlotMap.new(g, wi)
	body.add_child(map)
	var leg := HFlowContainer.new()
	for sm in op.seams(wi):
		leg.add_child(ui.lbl("◆ %s seam" % str(g.db.res(int(sm.res)).name), 8, Color(0.95, 0.75, 0.3)))
	body.add_child(leg)
	if pick != "":
		var m: Dictionary = Outposts.MODULES[pick]
		body.add_child(ui.lbl("Placing %s (%s CR): click a green square." % [str(m.name), g.fmt(float(m.cost))], 8, Style.GOOD))
		if op.free_spots(wi, pick).is_empty():
			body.add_child(ui.lbl(op.place_lock(wi, pick, 0, 0) if pick != "drill" else "No free seam, or not enough power", 8, Style.BAD))
		var cb: Button = ui.btn("Cancel", func(): pick = "", false, "", 8)
		cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(cb)
	elif sel >= 0:
		var c: Dictionary = op.cell(wi, sel)
		if not c.is_empty():
			var m2: Dictionary = Outposts.MODULES[str(c.key)]
			body.add_child(ui.lbl(str(m2.name).to_upper() + ("" if bool(c.get("on", true)) else "  ·  OFFLINE"), 8, Color.WHITE))
			body.add_child(ui.wrap_lbl(str(m2.desc), 8, Style.DIM, w))
			var r := HBoxContainer.new()
			if not bool(c.get("on", true)):
				var rc: float = op.repair_cost(wi, sel)
				r.add_child(ui.btn("Repair: %s CR" % g.fmt(rc), func(): op.repair(wi, sel), float(g.S.credits) < rc, "", 8))
			var lock: String = op.remove_lock(wi, sel)
			r.add_child(ui.btn("Sell for %s CR" % g.fmt(float(m2.cost) * Outposts.SELL_BACK) if lock == "" else lock, func():
				op.remove(wi, sel)
				sel = -1, lock != "", "", 8))
			body.add_child(r)
	var off: Array = op.offline_cells(wi)
	if not off.is_empty():
		body.add_child(ui.lbl("%d module(s) knocked offline by raiders: click one to repair it." % off.size(), 8, Style.BAD))
	body.add_child(ui.header("Modules"))
	var grid := Page.grid(ui, 330.0, 3)
	body.add_child(grid)
	for k in Outposts.SHOP_ORDER:
		var key: String = k
		var m3: Dictionary = Outposts.MODULES[key]
		var sz: Vector2i = Outposts.size_of(key)
		var pwr: int = op.module_power(wi, key)
		var lif: int = op.module_life(wi, key)
		var chips: Array = [["%d×%d" % [sz.x, sz.y], Style.CYAN]]
		if pwr != 0:
			chips.append(["%+d power" % pwr, Style.GOOD if pwr > 0 else Style.GOLD])
		if lif != 0:
			chips.append(["%+d life" % lif, Style.GOOD if lif > 0 else Style.GOLD])
		var spots: Array = op.free_spots(wi, key)
		var why := ""
		if spots.is_empty():
			why = op.place_lock(wi, key, 0, 0)
			if why == "" or why.begins_with("That space") or why.begins_with("Keep") or why.begins_with("Drills"):
				why = "No room for it"
		var b: Button = ui.btn("Place", func():
			pick = key
			sel = -1, why != "", why, 8)
		grid.add_child(Page.card(ui, Page.cell_w(grid), {"px": Vector2(104, 84), "title": str(m3.name), "tag": g.fmt(float(m3.cost)) + " CR", "tag_col": Style.GOLD, "sub": str(m3.desc), "dim": why != "",
			"chips": chips, "lines": [[why, Style.BAD]] if why != "" else [], "acts": [b]}.merged(Models.of("outpost", key))))
	var rs: Array = op.recipes_here(wi)
	if not rs.is_empty():
		var names: Array = []
		for rr in rs:
			for o in rr.out:
				names.append(str(g.db.res(int(o)).name))
		body.add_child(ui.wrap_lbl("A ground refinery here can make: %s." % ", ".join(names), 8, Style.DIM, w))

## The plot: GW x GH cells, seams, modules and (while placing) green spots.
class PlotMap extends Control:
	const PX := 52.0
	var g
	var wi := -1
	var spots := {}

	func _init(game, w_i: int):
		g = game
		wi = w_i
		custom_minimum_size = Vector2(Outposts.GW, Outposts.GH) * PX + Vector2(4, 4)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_STOP
		var ui_s = load("res://src/ui/outpost_ui.gd")
		if str(ui_s.pick) != "":
			for q in g.outposts.free_spots(wi, str(ui_s.pick)):
				spots[q] = true
		# every module stands on its squares
		for cl in g.outposts.cells(wi):
			var m := Models.of("outpost", str(cl.key))
			var r := cell_rect(Vector2i(int(cl.x), int(cl.y)), Outposts.size_of(str(cl.key)))
			var s := PageStage.slot(m.model, m.spec.merged({"room": 1.05, "dim": 0.0 if bool(cl.get("on", true)) else 0.6}, true), r.size)
			s.position = r.position
			s.size = r.size
			add_child(s)

	func cell_rect(q: Vector2i, s := Vector2i.ONE) -> Rect2:
		return Rect2(Vector2(q) * PX + Vector2(3, 3), Vector2(s) * PX - Vector2(2, 2))

	func _draw():
		var op = g.outposts
		var ui_s = load("res://src/ui/outpost_ui.gd")
		draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color(0.02, 0.04, 0.07, 0.9))
		for y in range(Outposts.GH):
			for x in range(Outposts.GW):
				var q := Vector2i(x, y)
				draw_rect(cell_rect(q), Color(0.3, 0.9, 0.4, 0.45) if spots.has(q) else Color(1, 1, 1, 0.05))
		for sm in op.seams(wi):
			var r := cell_rect(Vector2i(int(sm.x), int(sm.y)))
			var c := r.get_center()
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0)]), Color(0.95, 0.75, 0.3, 0.8))
		for cl in op.cells(wi):
			var key := str(cl.key)
			var r2 := cell_rect(Vector2i(int(cl.x), int(cl.y)), Outposts.size_of(key))
			var col := Color(str(Outposts.MODULES[key].col))
			var on := bool(cl.get("on", true))
			draw_rect(r2, Color(col.darkened(0.45), 0.7) if on else Color(0.25, 0.08, 0.08))
			var hot: bool = int(cl.id) == int(ui_s.sel)
			draw_rect(r2, col.lightened(0.3) if hot else (col if on else Color("#ff5d5d")), false, 2.0 if hot else 1.0)

	func _gui_input(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var q := Vector2i(floori((e.position.x - 2.0) / PX), floori((e.position.y - 2.0) / PX))
			accept_event()
			clicked(q)

	func clicked(q: Vector2i):
		var op = g.outposts
		var ui_s = load("res://src/ui/outpost_ui.gd")
		if str(ui_s.pick) != "":
			var key := str(ui_s.pick)
			var lock: String = op.place_lock(wi, key, q.x, q.y)
			if lock != "":
				g.notify(lock, Color("#ff8a96"))
				return
			if op.place(wi, key, q.x, q.y) >= 0:
				g.notify("Built: " + str(Outposts.MODULES[key].name), Color("#8fe07a"))
				g.audio.play("upgrade", Vector2.ZERO)
			ui_s.pick = ""
		else:
			ui_s.sel = int(op.occupancy(wi).get(q, -1))
		g.ui.refresh()
