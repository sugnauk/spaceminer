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
const Ware := preload("res://src/ui/ware_model.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

## Locks that mean "this is already yours", shown green, not red.
const MINE := ["Fitted", "Wearing", "Equipped", "Applied", "Owned", "Insured", "Fully upgraded", "Your ship"]

## Builds the card into box. zone: the ZONES index (or -1 for a local
## workshop); bar(text, col) makes the buy bar (each caller wires its own
## key and action). opts: "brand" false skips the brand header (the city
## counter has its own), "stage" shows the thing on that stage, live in 3D
## (ware_model.gd), "tall" high, "preview" false skips the picture, "body" a
## new box for what the card says, scrolling between picture and price,
## "width" wraps the description, "discount" a share off shown against the
## list price.
static func build(g, box: VBoxContainer, item: Dictionary, inf: Dictionary, zone: int, bar: Callable, opts := {}):
	var UI = g.ui
	var tint: Color = Items.livery(zone) if zone >= 0 else Color("#d9a522")
	var col: Color = tint.lightened(0.15)
	var width := float(opts.get("width", 230.0 if g.touch else 300.0))
	var tier := Rarity.of_item(item)
	if bool(opts.get("brand", true)) and zone >= 0 and not inf.get("no_brand", false):
		var z: Dictionary = Items.ZONES[zone]
		var sg: Array = Items.title(g, zone)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		head.add_child(Style.icon_rect(zone_icon(str(z.id)), 2, tint))
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 0)
		hv.add_child(Kiosk.caps(g, str(sg[0]), tint.lightened(0.45)))
		var st: String = Kiosk.standing_text(g)
		hv.add_child(UI.lbl(str(sg[1]) + (("  ·  " + st) if st != "" and not g.touch else ""), 8, UI.C_DIM))
		head.add_child(hv)
		box.add_child(head)
	if bool(opts.get("preview", true)) and not g.touch:
		var pv: Control = null
		if opts.get("stage") != null and Ware.has(g, item, inf):
			pv = Ware.plate(g, opts.stage, item, inf, Vector2(width, float(opts.get("tall", 150.0))), tint, tier)
		else:
			pv = preview(g, str(inf.get("model", "")), Vector2i(int(width), 96), tint, tier)
		if pv != null:
			box.add_child(pv)
	var body: VBoxContainer = opts.get("body", box)
	if body != box:
		# a long card on a counter: what it says scrolls between the picture
		# and the price
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(body)
		box.add_child(sc)
	var tag := kind_tag(g, item, inf)
	if tag != "":
		body.add_child(Kiosk.caps(g, tag, tint.lightened(0.4)))
	body.add_child(UI.title_lbl(str(inf.name).to_upper(), 16, Color.WHITE))
	if tier >= 0:
		body.add_child(tier_chip(g, item, tier))
	if str(inf.get("trick", "")) != "":
		body.add_child(Kiosk.caps(g, "ABILITY  ·  " + str(inf.trick), Style.CYAN))
	body.add_child(UI.wrap_lbl(str(inf.desc), 8, UI.C_DIM, width))
	if inf.has("swatch"):
		# paint schemes show their main and trim colours
		var sw := HBoxContainer.new()
		sw.add_theme_constant_override("separation", 4)
		for c in inf.swatch:
			var cr := ColorRect.new()
			cr.color = c
			cr.custom_minimum_size = Vector2(28, 10)
			sw.add_child(cr)
		body.add_child(sw)
	var rows := stat_rows(g, item)
	if str(item.get("kind", "")) == "gun" and not g.touch:
		# UI overhaul stage 3: bars against the gun of its kind you carry
		var gc := gun_compare(g, str(item.key), width, tint, tier)
		if gc != null:
			body.add_child(gc)
			rows = []
	if str(item.get("kind", "")) in ["helmet", "torso", "legs", "pack", "suitset"] and not g.touch and rows.is_empty():
		var ac := armour_compare(g, item, width, tint)
		if ac != null:
			body.add_child(ac)
	if not rows.is_empty() and not g.touch:
		var fit := fitted_text(g, item)
		if fit != "":
			body.add_child(Kiosk.caps(g, "VS YOURS (%s)" % fit.to_upper(), tint.lightened(0.35)))
		body.add_child(Kiosk.stat_sheet(g, rows))
	if str(item.get("kind", "")) == "hull":
		var abx: Control = Kiosk.ability_box(g, int(item.key), width)
		if abx != null:
			body.add_child(abx)
	if inf.get("info_only", false):
		box.add_child(bar.call(str(inf.verb), col))
		return
	var lock := str(inf.lock)
	if lock != "":
		box.add_child(status_chip(g, lock, mine(inf)))
		return
	if inf.has("dest"):
		box.add_child(dest_box(g, item, inf, tint, opts.get("redraw", Callable())))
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

## UI overhaul stage 3: where what you buy goes, two choices side by side
## (shop_items.gd dest_for()): keep it on you, or the shop's crew carry it
## to your ship. Click one, or press the shop_dest key; the choice sticks.
const DEST_WHERE := {
	"gun": ["In your hands or pack", "Your ship's weapon wall"],
	"helmet": ["Wear it now", "Your ship's armour stand"], "torso": ["Wear it now", "Your ship's armour stand"],
	"legs": ["Wear it now", "Your ship's armour stand"], "pack": ["Wear it now", "Your ship's armour stand"],
	"suitset": ["Wear it now", "Your ship's armour stand"],
	"medpen": ["On your belt", "Your ship's med station"],
	"food": ["Eat now or pouch", "Your ship's fridge"],
}

static func dest_box(g, item: Dictionary, inf: Dictionary, tint: Color, redraw: Callable) -> Control:
	var UI = g.ui
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var head := HBoxContainer.new()
	var cap: Label = Kiosk.caps(g, "WHERE IT GOES", tint.lightened(0.4))
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cap)
	if not g.touch:
		head.add_child(UI.lbl("%s switches" % g.controls.label("shop_dest"), 7, UI.C_DIM))
	v.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var where: Array = DEST_WHERE.get(str(item.kind), ["", ""])
	var locks: Dictionary = inf.get("dest_lock", {})
	for i in range(2):
		var d: String = ["you", "ship"][i]
		var on: bool = str(inf.dest) == d
		var lk := str(locks.get(d, ""))
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = on
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = lk != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.text = ("KEEP ON YOU" if d == "you" else "SEND TO SHIP") + "\n" + (lk if lk != "" else str(where[i]))
		b.add_theme_font_size_override("font_size", 12)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var sb := StyleBoxFlat.new()
		var c: Color = tint if on else Color(0.35, 0.42, 0.52)
		sb.bg_color = Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.9) if on else Color(0.04, 0.06, 0.1, 0.8)
		sb.border_color = Color(c.lightened(0.3), 1.0 if on else 0.5)
		sb.set_border_width_all(1)
		sb.border_width_left = 4 if on else 1
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color.WHITE if on else UI.C_TEXT)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_disabled_color", Style.BAD.lerp(UI.C_DIM, 0.4))
		b.pressed.connect(func():
			if g.get("gear") != null:
				g.gear.st().dest = d
			g.audio.play("tick", Vector2.ZERO)
			if redraw.is_valid():
				redraw.call())
		row.add_child(b)
	v.add_child(row)
	return v

## A gun's numbers as bars (a share of the best of any gun), with a tick
## where the ready gun of its kind you carry stands and the difference.
static func gun_compare(g, key: String, width: float, tint: Color, r := 0) -> Control:
	var p = g.get("personal")
	if p == null or not p.WEAPONS.has(key):
		return null
	var w: Dictionary = p.WEAPONS[key].duplicate()
	w.dmg = float(w.dmg) * float(p.RARITY_MULT[clampi(r, 0, 3)])
	w.mag = roundi(float(w.mag) * p.mag_mult(r))
	var cls: String = p.gun_cls(key)
	var mine := {}
	var lo = g.get("loadout")
	if lo != null:
		for gd in lo.equipped():
			if p.gun_cls(str(gd.get("key", ""))) == cls:
				mine = gd
				break
	var c: Dictionary = p.gun_stats(mine) if not mine.is_empty() else {}
	var best := {"dmg": 1.0, "rate": 1.0, "range": 1.0, "mag": 1.0}
	for k in p.WEAPONS:
		var x: Dictionary = p.WEAPONS[k]
		best.dmg = maxf(best.dmg, float(x.dmg) * float(x.get("pellets", 1)))
		best.rate = maxf(best.rate, float(x.rate))
		best.range = maxf(best.range, float(x.range))
		best.mag = maxf(best.mag, float(x.mag))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(Kiosk.caps(g, ("VS YOUR " + p.gun_name(mine).to_upper()) if not mine.is_empty() else "NO %s CARRIED" % ("BIG GUN" if cls == "big" else "SIDEARM"), tint.lightened(0.35)))
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 6)
	gr.add_theme_constant_override("v_separation", 3)
	for dfn in [["Damage", "dmg", "%d"], ["Rate", "rate", "%.1f/s"], ["Range", "range", "%d m"], ["Magazine", "mag", "%d"]]:
		var k: String = dfn[1]
		var nv := float(w[k]) * (float(w.get("pellets", 1)) if k == "dmg" else 1.0)
		var cv := -1.0
		if not c.is_empty():
			cv = float(c[k]) * (float(c.get("pellets", 1)) if k == "dmg" else 1.0)
		var shown := nv / 10.0 if k == "range" else nv
		var l: Label = g.ui.lbl(str(dfn[0]), 8, g.ui.C_DIM)
		l.custom_minimum_size.x = 58
		gr.add_child(l)
		var track := ColorRect.new()
		track.color = Color(0, 0, 0, 0.5)
		track.custom_minimum_size = Vector2(maxf(60.0, width - 170.0), 7)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := ColorRect.new()
		fill.color = Style.CYAN
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(nv / float(best[k]), 0.02, 1.0)
		track.add_child(fill)
		if cv >= 0.0:
			var tick := ColorRect.new()
			tick.color = Color(1, 1, 1, 0.95)
			tick.anchor_left = clampf(cv / float(best[k]), 0.0, 1.0)
			tick.anchor_right = tick.anchor_left
			tick.anchor_bottom = 1.0
			tick.offset_left = -1.0
			tick.offset_right = 1.0
			tick.offset_top = -2.0
			tick.offset_bottom = 2.0
			track.add_child(tick)
		gr.add_child(track)
		var vl: Label = g.ui.lbl(str(dfn[2]) % (int(round(shown)) if str(dfn[2]).begins_with("%d") else shown), 8, Color.WHITE)
		vl.custom_minimum_size.x = 46
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(vl)
		var dl: Label = g.ui.lbl("", 8, g.ui.C_DIM)
		dl.custom_minimum_size.x = 38
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if cv >= 0.0 and absf(nv - cv) > 0.001:
			var dv := (nv - cv) / (10.0 if k == "range" else 1.0)
			dl.text = ("+" if dv > 0.0 else "") + (("%.1f" % dv) if k == "rate" else ("%d" % int(round(dv))))
			dl.add_theme_color_override("font_color", Style.GOOD if dv > 0.0 else Style.BAD)
		gr.add_child(dl)
	v.add_child(gr)
	return v

## Armour against what you wear in the same slots: health, armour and
## shield as bars, the difference beside them.
static func armour_compare(g, item: Dictionary, width: float, tint: Color) -> Control:
	var p = g.get("personal")
	if p == null:
		return null
	var key := str(item.key)
	var slots: Array = ["torso", "legs", "helmet"] if str(item.kind) == "suitset" else [str(item.kind)]
	var nv := {"hp": 0.0, "cut": 0.0, "shield": 0.0}
	var cv := {"hp": 0.0, "cut": 0.0, "shield": 0.0}
	for sl in slots:
		var it: Dictionary = p.info(sl, key)
		var cur: Dictionary = p.info(sl, str(p.look().get(sl, "")))
		for k in nv:
			nv[k] = float(nv[k]) + float(it.get(k, 0.0))
			cv[k] = float(cv[k]) + float(cur.get(k, 0.0))
	if float(nv.hp) + float(nv.cut) + float(nv.shield) <= 0.0:
		return null
	var best := {"hp": 120.0, "cut": 0.6, "shield": 80.0}
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(Kiosk.caps(g, "VS WHAT YOU WEAR", tint.lightened(0.35)))
	var gr := GridContainer.new()
	gr.columns = 4
	gr.add_theme_constant_override("h_separation", 6)
	gr.add_theme_constant_override("v_separation", 3)
	for dfn in [["Health", "hp"], ["Armour", "cut"], ["Shield", "shield"]]:
		var k: String = dfn[1]
		var pct := k == "cut"
		var l: Label = g.ui.lbl(str(dfn[0]), 8, g.ui.C_DIM)
		l.custom_minimum_size.x = 58
		gr.add_child(l)
		var track := ColorRect.new()
		track.color = Color(0, 0, 0, 0.5)
		track.custom_minimum_size = Vector2(maxf(60.0, width - 170.0), 7)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := ColorRect.new()
		fill.color = Style.CYAN
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(float(nv[k]) / float(best[k]), 0.02, 1.0)
		track.add_child(fill)
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.95)
		tick.anchor_left = clampf(float(cv[k]) / float(best[k]), 0.0, 1.0)
		tick.anchor_right = tick.anchor_left
		tick.anchor_bottom = 1.0
		tick.offset_left = -1.0
		tick.offset_right = 1.0
		tick.offset_top = -2.0
		tick.offset_bottom = 2.0
		track.add_child(tick)
		gr.add_child(track)
		var shown := float(nv[k]) * (100.0 if pct else 1.0)
		var vl: Label = g.ui.lbl(("%d%%" if pct else "+%d") % int(round(shown)), 8, Color.WHITE)
		vl.custom_minimum_size.x = 46
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(vl)
		var dv := (float(nv[k]) - float(cv[k])) * (100.0 if pct else 1.0)
		var dl: Label = g.ui.lbl(("+" if dv > 0.0 else "") + "%d" % int(round(dv)) if absf(dv) >= 0.5 else "", 8, Style.GOOD if dv > 0.0 else Style.BAD)
		dl.custom_minimum_size.x = 38
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(dl)
	v.add_child(gr)
	return v

## Is a lock the "it's yours" kind (green)?
static func mine(inf: Dictionary) -> bool:
	return bool(inf.get("owned", false)) or MINE.has(str(inf.lock))

## How rare it is, and for a better copy of a gun what that gives.
static func tier_chip(g, item: Dictionary, r: int) -> Label:
	var text := Rarity.title(r)
	if str(item.get("kind", "")) == "gun" and r > 0:
		text += "  ·  %d%% more damage" % roundi((float(g.personal.RARITY_MULT[r]) - 1.0) * 100.0)
	var l: Label = g.ui.lbl(text, 8, Rarity.col(r))
	l.add_theme_font_override("font", g.ui.ui_bold)
	l.add_theme_stylebox_override("normal", Style.chip(Rarity.col(r)))
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l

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
static func preview(g, model: String, size: Vector2i, tint: Color, tier := -1) -> Control:
	if model == "" or g.get("vworld") == null or g.vworld == null:
		return null
	var tex: Texture2D = Style.gun_pic(model.trim_prefix("vx_gun_")) if model.begins_with("vx_gun_") else g.vworld.thumb(model, size, -0.55 if model.begins_with("vx_ship_") else -0.35)
	if tex == null:
		return null
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(tint.r * 0.12, tint.g * 0.12, tint.b * 0.12, 0.85)
	s.border_color = Color(tint.r, tint.g, tint.b, 0.45)
	s.border_width_bottom = 2
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	if tier > 0:
		Rarity.card(s, tier, 0.7)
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
			return "CLOTHES" if str(inf.desc).begins_with("Clothes") else "SUIT LEGS"
		"pack":
			return "BACKPACK"
		"hair":
			return "HAIR STYLE"
		"helmet":
			return "HAT" if str(inf.desc).begins_with("A hat") else "HELMET"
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
		"boost":
			return "COMBAT STIM" if g.boosts.is_stim(str(item.key)) else "FIELD SUPPLIES"
		"mag":
			return "AMMUNITION"
		"food":
			return "FOOD & DRINK"
		"bot":
			return "COMPANION BOT"
		"botchip":
			return "BOT UPGRADE"
		"decor":
			return "ONLY SOLD HERE" if str(item.key).begins_with("keep_") else "DECOR"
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
		"chair", "rack":
			return "CHANGE YOUR LOOK"
		"gunmod":
			return "GUN ATTACHMENT"
		"wardrobe", "lawdesk", "fabricator", "gunbench", "missions", "kith", "fence":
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
			var uk := str(item.key)
			if g.ups.maxed(uk):
				return []
			return [["Mark" if g.ups.is_ship(uk) else "Level", "%d" % (g.ups.level(uk) + 1), "+1", true]]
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
			return "%s %d" % ["Mark" if g.ups.is_ship(str(item.key)) else "Lv", g.ups.level(str(item.key))]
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
