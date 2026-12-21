extends RefCounted
## Shop card (v0.85): the one picture of a thing for sale, built the same in
## the station exchange (the display card, shop_panel.gd), at a city or
## outpost street display (surface.gd) and in a counter's list (city_shop.gd),
## so a shop on the ground reads like a shop in orbit.
##
## Top to bottom: the shop's brand line, a voxel preview of the item
## (voxel_world.gd thumb), a kind tag and the name, what it does, swatches
## for paint, a stat sheet against what you have, a status chip (green when
## it's yours, red when something is in the way), then the price strip and
## the buy bar. Colours come from ui_style.gd and the shop's sector livery.

const Items := preload("res://src/stations/shop_items.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const SalesUI := preload("res://src/stations/sales_ui.gd")

## Locks that mean "this is already yours", shown green, not red.
const MINE := ["Fitted", "Wearing", "Equipped", "Applied", "Owned", "Insured", "Fully upgraded", "Your ship"]

## Builds the card into box. zone: the ZONES index (or -1 for a local
## workshop); bar(text, col) makes the buy bar (each caller wires its own
## key and action). opts: "brand" false skips the brand header (the city
## counter has its own), "preview" false skips the picture, "width" wraps
## the description, "discount" a share off shown against the list price.
static func build(g, box: VBoxContainer, item: Dictionary, inf: Dictionary, zone: int, bar: Callable, opts := {}):
	var UI = g.ui
	var tint: Color = Items.livery(zone) if zone >= 0 else Color("#d9a522")
	var col: Color = tint.lightened(0.15)
	var width := float(opts.get("width", 230.0 if g.touch else 300.0))
	if bool(opts.get("brand", true)) and zone >= 0:
		var z: Dictionary = Items.ZONES[zone]
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		head.add_child(Style.icon_rect(zone_icon(str(z.id)), 2, tint))
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 0)
		hv.add_child(Kiosk.caps(g, str(z.name), tint.lightened(0.45)))
		var st: String = Kiosk.standing_text(g)
		hv.add_child(UI.lbl(str(z.sub) + (("  ·  " + st) if st != "" and not g.touch else ""), 8, UI.C_DIM))
		head.add_child(hv)
		box.add_child(head)
	if bool(opts.get("preview", true)) and not g.touch:
		var pv := preview(g, str(inf.get("model", "")), Vector2i(int(width), 96), tint)
		if pv != null:
			box.add_child(pv)
	var tag := kind_tag(g, item, inf)
	if tag != "":
		box.add_child(Kiosk.caps(g, tag, tint.lightened(0.4)))
	box.add_child(UI.title_lbl(str(inf.name).to_upper(), 16, Color.WHITE))
	box.add_child(UI.wrap_lbl(str(inf.desc), 8, UI.C_DIM, width))
	if inf.has("swatch"):
		# paint schemes show their main and trim colours
		var sw := HBoxContainer.new()
		sw.add_theme_constant_override("separation", 4)
		for c in inf.swatch:
			var cr := ColorRect.new()
			cr.color = c
			cr.custom_minimum_size = Vector2(28, 10)
			sw.add_child(cr)
		box.add_child(sw)
	var rows := stat_rows(g, item)
	if not rows.is_empty() and not g.touch:
		var fit := fitted_text(g, item)
		if fit != "":
			box.add_child(Kiosk.caps(g, "VS YOURS (%s)" % fit.to_upper(), tint.lightened(0.35)))
		box.add_child(Kiosk.stat_sheet(g, rows))
	if inf.get("info_only", false):
		box.add_child(bar.call(str(inf.verb), col))
		return
	var lock := str(inf.lock)
	if lock != "":
		box.add_child(status_chip(g, lock, mine(inf)))
		return
	if not bool(inf.get("owned", false)):
		box.add_child(price_strip(g, inf, float(opts.get("discount", 0.0))))
	if inf.get("short", false):
		box.add_child(Kiosk.action_bar(g, "Not enough credits", func(): pass, col, "", true, true))
		return
	if bool(inf.get("owned", false)) and float(inf.price) <= 0.0:
		box.add_child(bar.call(str(inf.verb), col))
		return
	var price: String = "Free" if float(inf.price) <= 0.0 else g.fmt(float(inf.price) * (1.0 - float(opts.get("discount", 0.0)))) + " CR"
	box.add_child(bar.call("%s  ·  %s" % [str(inf.verb), price], col))

## Is a lock the "it's yours" kind (green)?
static func mine(inf: Dictionary) -> bool:
	return bool(inf.get("owned", false)) or MINE.has(str(inf.lock))

## A status chip: green when it's yours, red when something's in the way.
static func status_chip(g, text: String, good: bool) -> Label:
	var c: Color = Style.GOOD if good else Style.BAD
	var l: Label = g.ui.lbl(text, 8, c)
	l.add_theme_font_override("font", g.ui.ui_bold)
	l.add_theme_stylebox_override("normal", Style.chip(c))
	return l

## The price strip: PRICE, the figure in gold (the list price struck
## through when there's a discount), and what you'll have left or are short.
static func price_strip(g, inf: Dictionary, discount := 0.0) -> HBoxContainer:
	var UI = g.ui
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var price := float(inf.price) * (1.0 - discount)
	h.add_child(Kiosk.caps(g, "PRICE", UI.C_DIM))
	var have := float(g.S.credits)
	var note := ""
	var ncol: Color = UI.C_DIM
	if price > 0.0:
		if have + 0.01 >= price:
			note = "%s CR left after" % g.fmt(have - price)
		else:
			note = "need %s CR more" % g.fmt(price - have)
			ncol = Style.BAD
	var nl: Label = UI.lbl(note, 8, ncol)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nl)
	if discount > 0.0 and price > 0.0:
		h.add_child(UI.lbl("was " + g.fmt(float(inf.price)), 8, UI.C_DIM))
	h.add_child(UI.title_lbl("Free" if price <= 0.0 else g.fmt(price) + " CR", 16, Style.GOLD))
	return h

## The voxel model in a framed picture, or null when there's nothing to
## draw (Classic graphics, tools, or the item has no model).
static func preview(g, model: String, size: Vector2i, tint: Color) -> Control:
	if model == "" or g.get("vworld") == null or g.vworld == null:
		return null
	var tex: Texture2D = g.vworld.thumb(model, size, -0.55 if model.begins_with("vx_ship_") else -0.35)
	if tex == null:
		return null
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(tint.r * 0.12, tint.g * 0.12, tint.b * 0.12, 0.85)
	s.border_color = Color(tint.r, tint.g, tint.b, 0.45)
	s.border_width_bottom = 2
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(size)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.add_child(tr)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## A small square picture for list rows ("" model gives an empty spacer so
## rows line up).
static func row_thumb(g, model: String, side := 34) -> Control:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(side, side)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if model != "" and g.get("vworld") != null and g.vworld != null:
		tr.texture = g.vworld.thumb(model, Vector2i(side * 2, side * 2), -0.55 if model.begins_with("vx_ship_") else -0.35)
	return tr

## What kind of thing this is, in tracked caps ("PERSONAL WEAPON").
static func kind_tag(g, item: Dictionary, inf: Dictionary) -> String:
	var k := str(item.get("kind", ""))
	match k:
		"upgrade":
			return "SHIP UPGRADE"
		"equipment":
			return "SHIP GEAR · " + str(Items.SLOT_NAME.get(str(item.key), item.key)).to_upper()
		"hull":
			return "SHIP · CLASS " + str(g.db.hull(int(item.key)).get("cls", "S")).to_upper()
		"unit":
			return "FLEET CRAFT"
		"structure":
			return "BASE KIT"
		"suitset":
			return "ARMOUR SET"
		"legs":
			return "SUIT LEGS"
		"pack":
			return "BACKPACK"
		"hair":
			return "HAIR STYLE"
		"helmet":
			return "HELMET"
		"torso":
			return "CLOTHES" if str(inf.desc).begins_with("Clothes") else "ARMOUR"
		"gun", "localgun":
			return "PERSONAL WEAPON"
		"localship":
			return "SHIP WEAPON · LOCAL MAKE"
		"medpen":
			return "MEDICAL"
		"grenade":
			return "EXPLOSIVE"
		"mag":
			return "AMMUNITION"
		"food":
			return "FOOD & DRINK"
		"bot":
			return "COMPANION BOT"
		"botchip":
			return "BOT UPGRADE"
		"decor":
			return "DECOR"
		"plan":
			return str(g.plans.kind_name(str(item.key))).to_upper() if g.get("plans") != null else "PLAN"
		"paint":
			return "PAINT"
		"groundkit":
			return "GROUND KIT"
		"missile", "flare":
			return "ORDNANCE"
		"shipgun":
			return "SHIP WEAPON"
		"insure":
			return "INSURANCE CLAIM"
		"spare":
			return "ANOTHER COPY"
		"hauler":
			return "HIRE"
		"catalogue", "suitshop", "paintshop", "decor_cat":
			return "CATALOGUE"
		"shipdir":
			return "WHERE TO BUY SHIPS"
		"wardrobe", "lawdesk", "fabricator", "missions", "fence":
			return "SERVICE"
	return ""

## Stat sheet rows against what you have now ([] when there's nothing to
## compare).
static func stat_rows(g, item: Dictionary) -> Array:
	match str(item.get("kind", "")):
		"equipment":
			var slot := str(item.key)
			var items = Items.new(g)
			return Kiosk.equipment_rows(g, slot, int(item.get("i", items.gear_index(slot))))
		"gun":
			return Kiosk.gun_rows(g, str(item.key))
		"shipgun":
			return shipgun_rows(g, str(item.key))
		"hull":
			var i := int(item.key)
			var Sheet = SalesUI.Sheet
			return Kiosk.hull_rows(Sheet.stats(g.db.hull(i)), Sheet.stats(g.db.hull(int(g.S.hull_id))), i == int(g.S.hull_id))
		"upgrade":
			var lvl := int(g.S.upgrades.get(str(item.key), 0))
			return [["Level", "%d" % (lvl + 1), "+1", true]]
	return []

## A ship gun against the gun it would replace: fire rate, range and how
## hard it hits shields and hull.
static func shipgun_rows(g, key: String) -> Array:
	var sg = g.get("sguns")
	if sg == null:
		return []
	var t: Dictionary = sg.t(key)
	var slot: int = sg.next_slot(key)
	var c: Dictionary = sg.t(sg.kind(slot)) if slot >= 0 else {}
	var rows: Array = []
	for dfn in [["Shots a second", "rate"], ["Range (m)", "rng"], ["Against shields", "sh"], ["Against hull", "hull"]]:
		var v := _sg_stat(t, dfn[1])
		if c.is_empty() or c == t:
			rows.append([dfn[0], Kiosk.num_text(v), "", null])
		else:
			var d := v - _sg_stat(c, dfn[1])
			rows.append([dfn[0], Kiosk.num_text(v), Kiosk.delta_text(d), null if absf(d) < 0.001 else d > 0.0])
	return rows

static func _sg_stat(t: Dictionary, k: String) -> float:
	match k:
		"rate":
			return snappedf(1.0 / (float(t.cad) + float(t.get("charge", 0.0))) * float(t.get("pellets", 1)), 0.1)
		"rng":
			return float(t.rng) * 0.1
		"sh", "hull":
			return float(t.dps) * float(t[k]) * 100.0
	return 0.0

static func fitted_text(g, item: Dictionary) -> String:
	match str(item.get("kind", "")):
		"shipgun":
			return g.sguns.fit_text() if g.get("sguns") != null else ""
		"equipment":
			return Kiosk.fitted_name(g, str(item.key))
		"gun":
			var p = g.get("personal")
			return str(p.WEAPONS.get(str(p.gun().get("key", "")), {}).get("name", "")) if p != null else ""
		"hull":
			return str(g.db.hull(int(g.S.hull_id)).name)
		"upgrade":
			return "Lv %d" % int(g.S.upgrades.get(str(item.key), 0))
	return ""

## A kit icon for a shop.
static func zone_icon(id: String) -> String:
	match id:
		"contracts", "hidden":
			return "jobs"
		"yard", "fleet", "haulers", "outfit", "outfit2", "gear", "systems", "ordnance":
			return "ship"
		"law":
			return "factions"
		"modules", "bots":
			return "industry"
	return "exchange"

## The short price tag over a display: price in gold, a green tick when
## it's yours, or the reason it's blocked. [text, colour]
static func tag_text(g, inf: Dictionary) -> Array:
	if inf.get("info_only", false):
		return [str(inf.verb), Style.CYAN]
	var lock := str(inf.lock)
	if lock != "":
		return [lock, Style.GOOD if mine(inf) else Style.BAD]
	if float(inf.price) <= 0.0:
		return [str(inf.verb), Style.CYAN]
	return [g.fmt(float(inf.price)) + " CR", Style.BAD.lerp(Style.GOLD, 0.35) if inf.get("short", false) else Style.GOLD]
