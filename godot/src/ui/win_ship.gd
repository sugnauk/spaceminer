extends RefCounted
## Ship windows: upgrades, shipyard (hull list, stats, equipment deltas) and
## the fleet tab. Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")
const Refit := preload("res://src/core/refit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Models := preload("res://src/ui/page_model.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Harbour := preload("res://src/careers/harbour.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

## v0.205 (UI overhaul stage 7): upgrades as cards in two columns: an icon
## tile, the name, level pips, what a level does, and the next level's price
## (the buy button only inside the Outfitter, the price shows anywhere).

func build_upgrades():
	ui.body.add_child(ui.wrap_lbl("Marks are fitted to the ship you fly, your %s, and stay with it. Bigger ships cost more. Mark 4 needs Trusted standing with the station, mark 5 a hard contract done for them." % str(g.db.hull(int(g.S.hull_id)).name), 8, ui.C_DIM, 600))
	var remote: bool = ui.remote_shop()
	if remote:
		ui.body.add_child(ui.guide_note("outfit", "Engine, cargo, fuel, gun and fleet power upgrades"))
		ui.body.add_child(ui.guide_note("outfit2", "Mining beam, optics, tractor, sales and drone upgrades"))
	var grid := GridContainer.new()
	grid.columns = 2 if ui.content_size().x > 760.0 else 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	ui.body.add_child(grid)
	var cw: float = (ui.content_size().x - 40.0) / float(grid.columns)
	for u in g.db.data.UP.filter(func(x): return x.has("ship")):
		grid.add_child(_upgrade_card(u, remote, cw))
	ui.body.add_child(ui.lbl("WHOLE COMPANY", 8, ui.C_ACC))
	var co := GridContainer.new()
	co.columns = grid.columns
	co.add_theme_constant_override("h_separation", 8)
	co.add_theme_constant_override("v_separation", 8)
	ui.body.add_child(co)
	for u in g.db.data.UP.filter(func(x): return not x.has("ship")):
		co.add_child(_upgrade_card(u, remote, cw))

func _upgrade_card(u: Dictionary, remote: bool, w: float) -> PanelContainer:
	var lvl: int = g.ups.level(u.key)
	var mx := int(u.max)
	var cost: int = g.ups.cost(u.key)
	var maxed := lvl >= mx
	var um: Dictionary = g.ups.mats(u.key)
	var ptxt: String = "₢" + g.fmt(cost) + ("" if um.is_empty() else " + " + g.db.mats_text(um))
	var col: Color = ui.C_GOOD if maxed else (ui.C_ACC if lvl > 0 else ui.C_CYAN)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = w
	card.add_theme_stylebox_override("panel", Page.box(col))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var m := Models.upgrade(str(u.key))
	h.add_child(Page.plate(PageStage.slot(m.model, m.spec.merged({"glow": Color(col, 0.45), "hover": card}), Vector2(108, 82)), col, Vector2(110, 84)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var nm: Label = ui.lbl(str(u.name), 8, Color.WHITE)
	nm.add_theme_font_override("font", ui.ui_bold)
	var lv: Label = ui.lbl("MAX" if maxed else ("Mark %d / %d" if u.has("ship") else "Lv %d / %d") % [lvl, mx], 8, col)
	lv.add_theme_font_override("font", ui.ui_caps)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(ui.hbox([nm, lv]))
	v.add_child(LevelPips.new(lvl, mx, col))
	v.add_child(ui.wrap_lbl(str(u.desc), 8, ui.C_DIM, w - 152.0))
	var why: String = g.ups.lock(u.key)
	if not maxed and why != "":
		v.add_child(ui.wrap_lbl(why, 8, ui.C_BAD, w - 152.0))
	if not maxed:
		var nx: Label = ui.lbl(("Next: " if remote else "") + ptxt + (" at " + g.exchange.zone_name(Items.upgrade_zone(str(u.key))) if remote and g.exchange != null else ""), 8, ui.C_GOLD)
		if not remote:
			var b := ui.btn("Buy  " + ptxt, func(): g.buy_upgrade(u.key), why != "" or not g.industry.can_pay(cost, um), why if why != "" else g.industry.missing_text(cost, um), 8)
			v.add_child(b)
		else:
			v.add_child(nx)
	return card

## Segmented level bar: one pip per level, lit up to the current one.
class LevelPips extends Control:
	var lvl := 0
	var mx := 1
	var col := Color.WHITE
	func _init(l: int, m: int, c: Color):
		lvl = l
		mx = maxi(1, m)
		col = c
		custom_minimum_size = Vector2(0, 7)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var gap := 2.0
		var w := (size.x - gap * (mx - 1)) / mx
		for i in range(mx):
			draw_rect(Rect2(Vector2(i * (w + gap), 0), Vector2(w, size.y)), col if i < lvl else Color("#17394a"))

# ---------------------------------------------------------- shipyard tab


func stat_line(name: String, a: float, b: float, fmt := "%d") -> HBoxContainer:
	var d := b - a
	var col := ui.C_TEXT if absf(d) < 0.001 else (Color("#7be07b") if d > 0 else ui.C_BAD)
	var l1 := ui.lbl(name, 8, ui.C_DIM)
	l1.custom_minimum_size.x = 110
	var l2 := ui.lbl(fmt % b, 8, col)
	l2.custom_minimum_size.x = 70
	var l3 := ui.lbl(("" if absf(d) < 0.001 else ("+" if d > 0 else "") + fmt % d), 8, col)
	return ui.hbox([l1, l2, l3])


## v0.24 stat sheet of a hull, in the units the game uses: hull points,
## shield per face, shield regen per second, top speed and so on.
func hull_stats(i: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	var sh := 60.0 * float(h.get("shield", 1.0))
	return {"Hull": 240.0 * float(h.get("hp", 1.0)), "Shield (face)": sh, "Shield regen/s": sh * 0.12 * float(h.get("regen", 1.0)),
		"Cargo cells": float(h.get("cargo", 10)), "Agility": float(h.get("turn", 4.0)), "Top speed": 200.0 * float(h.get("spd", 1.0)),
		"Mining x": float(h.get("mining", 1.0)) if g.db.mines(i) else 0.0, "Tractor x": float(h.get("tractor", 1.0)), "Scan x": float(h.get("scan", 1.0)),
		"Fuel tank": 60.0 * sqrt(float(h.get("mass", 10)) / 10.0) * float(h.get("fuel", 1.0)), "Drones": float(h.get("drones", 0))}

const BRANDS := Harbour.MAKERS
## Makers with no showroom: most of their hulls careers/laurels.gd hands out.
const EARNED_BRANDS := ["System Security", "Unregistered", "The Thessil", "The Oruun"]
const CLASSES := ["S", "M", "L", "XL", "X"]
const CLASS_NAMES := {"S": "SMALL", "M": "MEDIUM", "L": "LARGE", "XL": "EXTRA LARGE", "X": "CAPITAL"}
var yard_group := "class"      # "class" or "brand"
var yard_filter := 0           # 0 all, 1 owned, 2.. BRANDS[n - 2]

## Does a hull carry a brand's name (collaborations match both makers)?
func brand_match(h: Dictionary, brand: String) -> bool:
	var b := str(h.get("brand", ""))
	return b.contains(brand) or b.begins_with(brand.split(" ")[0] + " x")

## The maker a hull is filed under: the first named in its brand.
func main_brand(h: Dictionary) -> String:
	return Harbour.maker(h)

func mounts_text(sizes: Array, mining: bool) -> String:
	return Refit.mounts_text(sizes, mining)

func loadout_text(h: Dictionary) -> String:
	return Refit.loadout_text(h)

## Out to the ring round your base, or in to a bay.
func moor_btn(i: int) -> Button:
	if g.harbour.moored(i):
		return ui.btn("Bring inside", func(): g.harbour.bring_in(i), false, "Give it a bay in the hangar instead of its berth outside")
	var why: String = g.harbour.moor_lock(i)
	return ui.btn("Moor outside", func(): g.harbour.moor(i), why != "", why if why != "" else "Give it a berth in the ring round your base")

func yard_tag(i: int) -> String:
	if g.S.hull_owned.has(i):
		var n: int = g.ownership.copies(i)
		var tag: String = ("ACTIVE" if i == int(g.S.hull_id) else "owned") + ((" ×%d" % n) if n > 1 else "")
		return tag + (" · in claim" if g.ownership.ready_copies(i) <= 0 else "")
	if g.laurels.earned_only(i):
		return "earned"
	return "₢" + g.fmt(g.hull_cost(i))

func build_shipyard():
	var remote := ui.remote_shop()
	if ui.sel_hull < 0 or (remote and not g.S.hull_owned.has(ui.sel_hull)):
		ui.sel_hull = int(g.S.hull_id)
	var body := PageStage.page(ui, ui.body)
	if remote:
		body.add_child(ui.wrap_lbl(g.purchases.hull_market_note() + ". Paint is done at any exchange.", 8, ui.C_CYAN, 700))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	body.add_child(cols)
	# hull list: grouped by class or maker, filtered to owned or one brand
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 270
	cols.add_child(list)
	var fnames: Array = ["All ships", "Owned"]
	for br in BRANDS:
		fnames.append(br)
	list.add_child(ui.hbox([ui.option(["By class", "By brand"], 0 if yard_group == "class" else 1, func(k): yard_group = "class" if k == 0 else "brand"),
		ui.option(fnames, yard_filter, func(k): yard_filter = k)]))
	var groups: Array = CLASSES if yard_group == "class" else BRANDS + EARNED_BRANDS
	for grp in groups:
		var rows: Array = []
		for i in range(g.db.data.HULLS.size()):
			var h: Dictionary = g.db.hull(i)
			var owned: bool = g.S.hull_owned.has(i)
			if (remote and not owned) or not g.purchases.listed(i):
				continue
			if yard_filter == 1 and not owned:
				continue
			if yard_filter >= 2 and not brand_match(h, BRANDS[yard_filter - 2]):
				continue
			if (yard_group == "class" and str(h.get("cls", "S")).to_upper() != grp) or (yard_group == "brand" and main_brand(h) != grp):
				continue
			rows.append(i)
		if rows.is_empty():
			continue
		rows.sort_custom(func(x, y): return float(g.db.hull(x).price) < float(g.db.hull(y).price))
		list.add_child(ui.lbl((CLASS_NAMES[grp] + " (" + grp + ")") if yard_group == "class" else str(grp).to_upper(), 8, ui.C_ACC))
		for i in rows:
			var h: Dictionary = g.db.hull(i)
			var sub: String = str(h.get("cls", "")).to_upper() + " " + str(h.role) if yard_group == "brand" else main_brand(h).split(" ")[0] + " · " + str(h.role)
			var b := ui.btn(str(h.name) + "   " + yard_tag(i), func(): ui.sel_hull = i, false, str(h.brand) + "\n" + str(h.role) + "\n" + str(h.get("desc", "")), 8)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if i == ui.sel_hull:
				b.add_theme_color_override("font_color", ui.C_GOLD)
			var stripe := ColorRect.new()
			stripe.color = Color(str(h.get("color", "#888888")))
			stripe.custom_minimum_size = Vector2(3, 18)
			var info := ui.vbox([b, ui.lbl("   " + sub, 8, ui.C_DIM)])
			info.add_theme_constant_override("separation", 0)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var m := PageStage.hull(g, i, {"glow": Color(stripe.color.lightened(0.25), 0.7 if i == ui.sel_hull else 0.35), "room": 1.0})
			var row: HBoxContainer = ui.hbox([stripe, PageStage.slot(m.model, m.spec, Vector2(76, 46)), info])
			(row.get_child(1).get_meta(PageStage.META).spec as Dictionary).hover = row
			list.add_child(row)
	# the ship itself on its projector, over the stat sheet and the equipment
	var sel := ui.sel_hull
	var h: Dictionary = g.db.hull(sel)
	var owned2: bool = g.S.hull_owned.has(sel)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	var tint := Color(str(h.get("color", "#e3e8ee"))).lightened(0.2)
	var big := PageStage.hull(g, sel, {"glow": Color(tint, 0.7), "room": 0.9})
	var show := Control.new()
	show.custom_minimum_size = Vector2(0, 300)
	right.add_child(PageStage.plate(show, tint))
	var ship := PageStage.showpiece(big.model, big.spec, Vector2.ZERO)
	ship.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ship.offset_left = 130                    # clear of its name
	show.add_child(ship)
	var name_: VBoxContainer = ui.vbox([ui.title_lbl(str(h.name).to_upper(), 32, Color.WHITE), ui.lbl(str(h.brand) + "  •  Class " + str(h.get("cls", "S")) + "  •  " + str(h.role), 8, tint)])
	name_.position = Vector2(12, 6)
	show.add_child(name_)
	cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	right.add_child(cols)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 300
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(mid)
	mid.add_child(ui.wrap_lbl(str(h.get("desc", "")), 8, ui.C_DIM, 320))
	mid.add_child(ui.lbl(loadout_text(h), 8, ui.C_CYAN))
	var extras: Array = []
	if str(h.get("gear", "")) != "":
		extras.append("Role gear: " + str(h.gear))
	if h.get("stealth", false):
		extras.append("Stealth: low signature")
	if int(h.get("hidden", 0)) > 0:
		extras.append("Hidden hold: %d cells scans can't see" % int(h.hidden))
	for e in extras:
		mid.add_child(ui.wrap_lbl(e, 8, Color("#c79bff"), 320))
	var abx: Control = Kiosk.ability_box(g, sel, 320.0)
	if abx != null:
		mid.add_child(abx)
	var a := ui.hull_stats(int(g.S.hull_id))
	var b2 := ui.hull_stats(sel)
	var grid := GridContainer.new()
	grid.columns = 2
	for k in a:
		grid.add_child(ui.stat_line(k, float(a[k]), float(b2[k]), "%d" if k in ["Cargo cells", "Drones"] or float(b2[k]) >= 10 else "%.1f"))
	mid.add_child(grid)
	if sel != int(g.S.hull_id):
		mid.add_child(ui.lbl("Changes shown against your active " + str(g.db.hull(int(g.S.hull_id)).name), 8, ui.C_DIM))
	# price, insurance and the buy / fly / insure buttons
	var fee: float = g.purchases.insure_fee(sel)
	var ins: bool = g.purchases.insured(sel)
	var hrs := float(h.get("hours", 0.0))
	var price_t: String = (("Owned ×%d" % g.ownership.copies(sel)) if owned2 else "Not for sale" if g.laurels.earned_only(sel) else "Price ₢" + g.fmt(g.hull_cost(sel)) + g.purchases.bay_text(sel) + ("  (about %s h of play)" % str(hrs) if hrs > 0.0 else "")) + "  •  Insured: claim " + ("₢" + g.fmt(fee) if fee > 0.0 else "free")
	mid.add_child(ui.lbl(price_t, 8, ui.C_GOLD))
	var acts := HBoxContainer.new()
	if not owned2 and g.hull_lock(sel) != "":
		mid.add_child(ui.wrap_lbl(g.hull_lock(sel) + ".", 8, ui.C_CYAN, 320))
	elif not owned2 and not g.purchases.hull_sold_here(sel):
		mid.add_child(ui.wrap_lbl(g.purchases.hull_market_note() + ".", 8, ui.C_CYAN, 320))
	elif sel != int(g.S.hull_id):
		if owned2 and g.harbour.open():
			acts.add_child(moor_btn(sel))
		var all_in: float = g.purchases.buy_cost(sel)
		var label: String = "Fly this hull" if owned2 else "Buy ₢" + g.fmt(all_in)
		acts.add_child(ui.shop_gate(ui.btn(label, func(): g.select_hull(sel), not owned2 and not g.industry.can_pay(all_in, {}), g.industry.missing_text(all_in, {})), "yard", not owned2, label))
	if owned2 and g.ownership.multi(sel) and g.purchases.hull_sold_here(sel):
		var sc: float = g.ownership.spare_cost(sel)
		var lk: String = g.ownership.spare_lock(sel)
		acts.add_child(ui.btn("Buy another ₢" + g.fmt(sc), func(): g.ownership.buy_spare(sel), lk != "" or float(g.S.credits) < sc, lk if lk != "" else "Another copy for your fleet: fly it or stow it in a capital's hangar as a wingman", 8))
	if acts.get_child_count() > 0:
		mid.add_child(acts)
	if owned2 and g.ownership.claim_note(sel) != "":
		mid.add_child(ui.wrap_lbl(g.ownership.claim_note(sel), 8, ui.C_GOLD, 320))
	if not ins or not owned2:
		mid.add_child(ui.wrap_lbl("Every ship you own is insured: lose it and a claim brings it back to your base for a tenth of its price, after a wait by its size.", 8, ui.C_DIM, 320))
	if owned2:
		build_refit(mid, sel)
	# mastery
	mid.add_child(ui.spacer())
	var m: Dictionary = g.progress.mastery()
	mid.add_child(ui.lbl("MASTERY " + str(g.progress.mastery_level()) + "/5  (" + g.fmt(float(m.xp)) + (" of " + g.fmt(g.progress.thresholds()[g.progress.mastery_level()]) if g.progress.mastery_level() < 5 else "") + " xp)  " + g.db.hull(int(g.S.hull_id)).name, 8, Color("#c79bff")))
	mid.add_child(ui.wrap_lbl("Everything you fly this ship for counts: fighting, hauling, exploring, salvage and mining." + (" Choose a path at mastery 1." if g.progress.mastery_level() < 1 else ""), 8, ui.C_DIM, 320))
	var specs := HBoxContainer.new()
	for sp in g.progress.paths():
		var active: bool = str(m.spec) == sp.key
		var tip: String = sp.desc + ":\nRank 1 (Lv1): " + sp.ranks[0] + "\nRank 2 (Lv3): " + sp.ranks[1] + "\nRank 3 (Lv5): " + sp.ranks[2]
		var sb2 := ui.btn(("> " if active else "") + sp.name, func(): g.progress.choose_spec(sp.key), g.progress.mastery_level() < 1, tip, 8)
		specs.add_child(sb2)
	mid.add_child(specs)
	if str(m.spec) != "":
		var rank: int = g.ship.spec(str(m.spec))
		for sp in g.db.data.MASTERY:
			if sp.key == m.spec:
				for r in range(3):
					mid.add_child(ui.lbl(("✓ " if rank > r else "  ") + sp.ranks[r], 8, Color("#7be07b") if rank > r else ui.C_DIM))
	build_equipment(cols, remote)


## Paint schemes and small mods for an owned hull (refit.gd).
func build_refit(box: VBoxContainer, i: int):
	var rf = g.purchases.refit
	box.add_child(ui.spacer())
	var cur: String = rf.paint_of(g.S, i)
	box.add_child(ui.lbl("PAINT  •  " + (str(rf.paint_def(cur).name) if cur != "" else "Factory finish"), 8, ui.C_ACC))
	var pg := GridContainer.new()
	pg.columns = 3
	var opts: Array = [{"key": "", "name": "Factory", "col": "#e0631c"}] + rf.paints_for(i)
	var remote := ui.remote_shop()
	for p in opts:
		var key := str(p.key)
		var have: bool = key == "" or rf.paints_owned(i).has(key)
		if remote and not have:
			continue      # new schemes are sold at the yard (see the note above)
		var cost: float = 0.0 if have else rf.paint_price(i, key)
		var why: String = "" if have else rf.paint_lock(i, key)
		var sw: Control = rf.swatch(p, Vector2(10, 10))
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var txt: String = ("> " if key == cur else "") + str(p.name) + ("" if have else "  " + g.fmt(cost))
		var tip: String = (why + ". " if why != "" else "") + ("House colour of " + str(p.brand) + ": half price. " if rf.house_paint(i, key) else "") + ("Owned: re-apply free." if have else "Buy and apply for ₢" + g.fmt(cost) + ". Kept with this ship.")
		var pb := ui.btn(txt, func(): rf.apply_paint(i, key), key == cur or why != "" or (not have and float(g.S.credits) < cost), tip, 8)
		pb.custom_minimum_size.x = 104
		pb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if key == cur:
			pb.add_theme_color_override("font_disabled_color", ui.C_GOLD)
		pg.add_child(ui.hbox([sw, pb]))
	box.add_child(pg)
	var kept: Array = rf.mods_of(g.S, i).map(func(k): return "%s  %s" % [rf.mod_def(str(k)).name, rf.mod_def(str(k)).desc])
	if not kept.is_empty():
		box.add_child(ui.lbl("MODS FITTED", 8, ui.C_ACC))
		box.add_child(ui.wrap_lbl(", ".join(kept), 8, ui.C_GOOD, 420))
	build_works(box, i)

## What came built into a ship won at auction. More than work at once: pick.
func build_works(box: VBoxContainer, i: int):
	var rf = g.purchases.refit
	var w: Dictionary = rf.works_of(g.S, i)
	if w.have.is_empty():
		return
	box.add_child(ui.lbl("BUILT IN BY AN EARLIER OWNER", 8, ui.C_ACC))
	if w.have.size() <= rf.WORKS_ON:
		for k in w.have:
			box.add_child(ui.lbl(rf.works_line(str(k)), 8, ui.C_GOOD))
		return
	box.add_child(ui.lbl("%d of %d work at once" % [w.on.size(), rf.WORKS_ON], 8, ui.C_DIM))
	for k in w.have:
		var key := str(k)
		var on: bool = w.on.has(key)
		var b: Button = ui.btn(("● " if on else "○ ") + rf.works_line(key), func(): rf.set_works(i, key, not on); ui.refresh(), not on and w.on.size() >= rf.WORKS_ON, "Turn another off first" if not on and w.on.size() >= rf.WORKS_ON else "", 8)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)


func build_equipment(cols: HBoxContainer, remote: bool):
	# equipment
	var eqcol := VBoxContainer.new()
	eqcol.custom_minimum_size.x = 320
	eqcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(eqcol)
	eqcol.add_child(ui.lbl("EQUIPMENT", 16, ui.C_ACC))
	var grid := GridContainer.new()
	grid.columns = 3
	for slot in g.db.slots:
		var cur: Dictionary = g.db.eq(slot, int(g.S.equipment[slot]))
		var sbn := ui.btn(slot.to_upper() + "\n" + cur.name, func(): ui.sel_slot = slot, false, "", 8)
		sbn.clip_text = true                  # a long name must not widen the page
		sbn.tooltip_text = str(cur.name)
		sbn.custom_minimum_size = Vector2(104, 30)
		if slot == ui.sel_slot:
			sbn.add_theme_color_override("font_color", ui.C_GOLD)
		var on: bool = slot == ui.sel_slot
		var part := PageStage.slot(Items.PART + str(Items.SLOT_PART.get(slot, "cargo")), PageStage.THING.merged({"room": 1.15, "glow": Color(ui.C_GOLD if on else Style.NEON, 0.55)}, true), Vector2(104, 56))
		var cell := ui.vbox([PageStage.plate(part, ui.C_GOLD if on else Style.NEON), sbn])
		cell.add_theme_constant_override("separation", 0)
		(part.get_meta(PageStage.META).spec as Dictionary).hover = cell
		grid.add_child(cell)
	eqcol.add_child(grid)
	var items: Array = g.db.data.EQUIPMENT[ui.sel_slot]
	var curi := int(g.S.equipment[ui.sel_slot])
	for i in range(items.size()):
		var e: Dictionary = items[i]
		var owned3: bool = g.S.owned[ui.sel_slot].has(i)
		if remote and not owned3 and i != curi:
			continue
		var lk: String = g.equip_lock(ui.sel_slot, i)
		var mats2: Dictionary = e.get("mats", {})
		var price_t = "ACTIVE" if i == curi else ("Fit" if owned3 else "₢" + g.fmt(float(e.cost)) + ("" if mats2.is_empty() else " + mats"))
		var tip2: String = e.desc + "\n" + ui.eq_summary(ui.sel_slot, e) + ("\nCost: " + g.db.mats_text(mats2) if not mats2.is_empty() else "") + ("\n" + lk if lk != "" else "")
		var eb := ui.shop_gate(ui.btn(price_t, func(): g.equip(ui.sel_slot, i), i == curi or lk != "" or (not owned3 and not g.industry.can_pay(float(e.cost), mats2)), tip2, 8), "gear", not owned3 and lk == "", str(price_t))
		eb.custom_minimum_size.x = 92
		var info := ui.vbox([ui.lbl(e.name, 8, ui.C_GOLD if i == curi else (ui.C_TEXT if lk == "" else ui.C_DIM)), ui.wrap_lbl(ui.eq_summary(ui.sel_slot, e), 8, ui.C_DIM, 220), ui.wrap_lbl(ui.eq_delta(ui.sel_slot, items[curi], e), 8, Color("#9fe8ff"), 220)])
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eqcol.add_child(ui.hbox([info, eb]))
	eqcol.add_child(ui.spacer())
	eqcol.add_child(ui.lbl("LOADOUTS", 8, ui.C_ACC))
	for k in range(4):
		var l: Dictionary = g.S.loadouts[k]
		var name: String = l.get("name", "Loadout " + str(k + 1))
		var text = name + (": " + g.db.hull(int(l.hull)).name if not l.is_empty() else " (empty)")
		var row := ui.hbox([ui.lbl(text, 8), ui.btn("Save", func(): g.save_loadout(k, "Loadout " + str(k + 1)), false, "Store current hull and equipment", 8),
			ui.btn("Apply", func(): g.notify(g.apply_loadout(k)), l.is_empty(), "", 8)])
		eqcol.add_child(row)


func eq_summary(slot: String, e: Dictionary) -> String:
	match slot:
		"weapon": return str(e.kind).to_upper() + " dmg x" + str(e.dmg) + " • range " + str(e.range) + " • " + str(e.energy) + " E/s • " + str(e.heat) + " heat/s" + sustained_text(e)
		"engine": return "thrust x" + str(e.thrust) + " • speed x" + str(e.speed) + " • turn x" + str(e.turn) + " • mass " + str(e.mass)
		"cargo":
			var fits := mini(int(e.cap), int(g.ship.st.cells) * 3)
			return "+%d cargo on this ship%s • mass %s" % [fits, "" if fits >= int(e.cap) else " (of %d)" % int(e.cap), str(e.mass)]
		"reactor": return str(e.output) + " E/s • capacitor " + str(e.capacitor) + (" • +" + str(e.heat) + " heat/s" if int(e.heat) > 0 else "")
		"scanner": return "range " + str(e.range) + " • rare +" + str(int(float(e.rare) * 100)) + "%"
		"tractor": return "reach " + str(e.reach) + " • " + str(e.rate) + " ore/s • " + str(e.streams) + " streams"
		"bay": return str(e.drones.size()) + " companions"
		"cooling": return str(e.cool) + " cooling/s • buffer " + str(e.buffer)
		"aux": return str(e.desc)
	return ""


## What a mining tool really does on the ship you fly (ship.sustained).
func sustained_text(e: Dictionary) -> String:
	if not g.ship.can_mine():
		return " • this ship has nothing to mine with"
	var t: Dictionary = g.ship.sustained(e)
	var s := " • this ship: %d damage/s" % roundi(float(t.peak))
	if float(t.hold) < float(t.peak) * 0.99:
		s += ", settles at %d (needs %s)" % [roundi(float(t.hold)), " and ".join(t.needs)]
	return s


func eq_delta(slot: String, a: Dictionary, b: Dictionary) -> String:
	var keys := {"weapon": ["dmg", "range", "energy", "heat"], "engine": ["thrust", "speed", "turn", "mass"], "cargo": ["cap", "mass"], "reactor": ["output", "capacitor"],
		"scanner": ["range", "rare"], "tractor": ["reach", "rate", "streams"], "cooling": ["cool", "buffer"], "bay": [], "aux": []}
	var parts: Array = []
	for k in keys[slot]:
		var d := float(b.get(k, 0)) - float(a.get(k, 0))
		if absf(d) > 0.001:
			parts.append(k + " " + ("+" if d > 0 else "") + str(snappedf(d, 0.01)))
	return "vs fitted: " + (", ".join(parts) if not parts.is_empty() else "same")

# -------------------------------------------------------------- fleet tab


func build_fleet_tab():
	var w: Dictionary = g.world()
	var wi := int(g.S.current)
	var counts := {}
	for u in w.units:
		counts[int(u.kind)] = int(counts.get(int(u.kind), 0)) + 1
	var info := ui.lbl("", 8, ui.C_DIM)
	ui.add_live(info, func():
		var mined := 0.0
		var hauled := 0.0
		for u in w.units:
			mined += float(u.mined)
			hauled += float(u.hauled)
		return str(w.units.size()) + " vehicles at " + g.db.planets[wi].name + " • " + str(g.progress.units_total()) + " corporation-wide • lifetime here: " + g.fmt(mined) + " ore cut, " + g.fmt(hauled) + " hauled")
	info.text = "…"
	ui.body.add_child(info)
	ui.body.add_child(ui.header("Fleets"))
	var fleet_names: Array = []
	for f in g.S.fleets:
		fleet_names.append(f.name)
	var res_names := ["Any resource"]
	var res_ids := [-1]
	for r in g.db.planets[wi].resources:
		if not res_ids.has(int(r)):
			res_ids.append(int(r))
			res_names.append(g.db.res(int(r)).name)
	for fi in range(g.S.fleets.size()):
		var f: Dictionary = g.S.fleets[fi]
		var n := 0
		for u in w.units:
			if int(u.get("fleet", 0)) == fi:
				n += 1
		var name := LineEdit.new()
		name.text = f.name
		name.custom_minimum_size.x = 150
		name.add_theme_font_size_override("font_size", ui.fs(8))
		name.text_submitted.connect(func(t): f.name = t; name.release_focus(); ui.refresh())
		name.focus_exited.connect(func(): f.name = name.text)
		var sectors := ["All sectors"]
		for k in range(8):
			sectors.append("Sector " + str(k + 1))
		ui.body.add_child(ui.hbox([name, ui.lbl(str(n) + " here", 8, ui.C_DIM),
			ui.option(sectors, int(f.sector) + 1, func(i): f.sector = i - 1),
			ui.option(g.fleet.BEHAVIORS, g.fleet.BEHAVIORS.find(str(f.behavior)), func(i): f.behavior = g.fleet.BEHAVIORS[i]),
			ui.option(res_names, maxi(0, res_ids.find(int(f.pref))), func(i): f.pref = res_ids[i])]))
	ui.body.add_child(ui.btn("+ New fleet", func(): g.S.fleets.append({"name": "Fleet " + str(g.S.fleets.size() + 1), "sector": -1, "behavior": "balanced", "pref": -1}), g.S.fleets.size() >= 8, "", 8))
	ui.body.add_child(ui.header("Build vehicles"))
	var fpw: Vector2 = g.industry.power(wi)
	ui.body.add_child(ui.wrap_lbl("Vehicles draw %d of this planet's %d power (grid demand %d). An underpowered grid slows the whole fleet." % [int(g.industry.fleet_power(wi)), int(fpw.x), int(fpw.y)], 8, ui.C_BAD if fpw.x < fpw.y else ui.C_DIM, 600))
	if ui.remote_shop():
		ui.body.add_child(ui.guide_note("fleet", "Drones and vehicles"))
	else:
		ui.body.add_child(ui.hbox([ui.lbl("Assign new vehicles to:", 8, ui.C_DIM), ui.option(fleet_names, ui.build_fleet, func(i): ui.build_fleet = i)]))
	var ug := Page.grid(ui, 300.0, 3)
	ui.body.add_child(ug)
	for k in range(0 if ui.remote_shop() else g.db.data.UNITS.size()):
		var u: Dictionary = g.db.unit(k)
		var cost: int = g.unit_cost(k)
		var lock: String = g.unit_lock(k)
		var mats: Dictionary = u.get("mats", {})
		var b := ui.shop_gate(ui.btn("₢" + g.fmt(cost) + ("" if mats.is_empty() else " + mats"), func(): g.buy_unit(k, ui.build_fleet), lock != "" or not g.industry.can_pay(cost, mats), lock if lock != "" else g.industry.missing_text(cost, mats), 8), "fleet", lock == "", "₢" + g.fmt(cost))
		b.custom_minimum_size.x = 120
		var stats := str(u.role).to_upper() + " • power " + str(u.get("power", 0)) + " • speed " + str(u.spd) + (" • dmg " + str(u.dmg) if float(u.dmg) > 0 else "") + (" • cargo " + str(u.cap) if int(u.cap) > 0 else "")
		ug.add_child(Page.tile(ui, Page.cell_w(ug), 120.0, {"title": str(u.name), "tag": "×%d" % int(counts.get(k, 0)), "tag_col": Color.WHITE, "dim": lock != "", "sub": str(u.desc),
			"lines": [[stats, ui.C_DIM]] + ([[lock, ui.C_BAD]] if lock != "" else []), "acts": [b]}.merged(Models.unit(g, k))))
	ui.body.add_child(ui.header("Vehicles"))
	var open_planets: Array = []
	var open_names: Array = ["Relocate…"]
	for pi in range(g.db.planets.size()):
		if g.progress.planet_open(pi) and pi != wi:
			open_planets.append(pi)
			open_names.append("→ " + g.db.planets[pi].name)
	var vg := Page.grid(ui, 400.0, 2)
	ui.body.add_child(vg)
	for k in counts:
		var u: Dictionary = g.db.unit(int(k))
		var kk := int(k)
		vg.add_child(Page.card(ui, Page.cell_w(vg), {"title": str(u.name), "tag": "×" + str(counts[k]), "tag_col": Color.WHITE, "px": Vector2(110, 72), "acts": [
			ui.option(["Assign all to…"] + fleet_names, 0, func(i):
				if i > 0:
					for x in w.units:
						if int(x.kind) == kk and not x.get("companion", false):
							x.fleet = i - 1),
			ui.option(open_names, 0, func(i):
				if i > 0:
					var moved := 0
					for x in w.units.duplicate():
						if int(x.kind) == kk and not x.get("companion", false):
							g.fleet.relocate(x, wi, open_planets[i - 1])
							moved += 1
					g.notify(str(moved) + " " + u.name + " relocating to " + g.db.planets[open_planets[i - 1]].name))]}.merged(Models.unit(g, kk))))
	var shown := 0
	for x in w.units:
		if shown >= 40:
			ui.body.add_child(ui.lbl("… and " + str(w.units.size() - 40) + " more", 8, ui.C_DIM))
			break
		shown += 1
		var u: Dictionary = g.db.unit(int(x.kind))
		var cap: int = g.fleet.capacity(x)
		var task := ui.lbl("", 8, ui.C_DIM)
		task.custom_minimum_size.x = 160
		ui.add_live(task, func(): return g.fleet.task(x) + ("  " + str(g.total(x.cargo)) + "/" + str(cap) if cap > 0 else ""))
		task.text = g.fleet.task(x)
		var prod := ui.lbl("", 8, ui.C_DIM)
		ui.add_live(prod, func(): return "cut " + g.fmt(float(x.mined)) + " • hauled " + g.fmt(float(x.hauled)))
		var nm := ui.lbl(u.name + " #" + str(x.uid) + (" (escort)" if x.get("companion", false) else ""), 8, ui.C_TEXT)
		nm.custom_minimum_size.x = 170
		var row := ui.hbox([nm, ui.option(fleet_names, int(x.get("fleet", 0)), func(i): x.fleet = i), task, prod])
		if not x.get("companion", false):
			row.add_child(ui.option(open_names, 0, func(i):
				if i > 0:
					g.fleet.relocate(x, wi, open_planets[i - 1])))
		ui.body.add_child(row)

# ----------------------------------------------------------- industry tab
