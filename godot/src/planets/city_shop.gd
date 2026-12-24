extends "res://src/stations/char_panels.gd".Base
## A capital city's shop counter (v0.48): the shared kiosk frame
## (char_panels.gd Base) over one shop's stock, sold through the station
## shops' own stock, prices and purchase code (src/stations/shop_items.gd),
## so the city and the orbiting station never disagree.
##
## zone "yard" is the maker's showroom: every hull, the maker's own range
## first and HQ_DISCOUNT cheaper (capitals.gd), browsed by class with Q / E.
## Buying a hull delivers it to your pad (the scene redraws your ship).
##
## v0.55 outposts: the workshop counter sells the outpost's local makes,
## guns and ship weapons sold nowhere else (local_makes.gd).
##
## v0.66: ship shop counters in capitals list the shop's whole catalogue
## here (shop_items.gd catalogue(): the broad range), and the station
## exchanges' catalogue terminals open this panel with catalogue = true.
##
## v0.85: the counter reads like the station shops: picture rows (voxel
## thumbnail, name, kind, price or status on the right) over the shared
## shop card (shop_card.gd) for the one you've picked, and it lists only
## what it can sell you (shop_items.gd sellable()).

const Items := preload("res://src/stations/shop_items.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Capitals := preload("res://src/planets/capitals.gd")
const Card := preload("res://src/stations/shop_card.gd")
const Ware := preload("res://src/ui/ware_model.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

var zone := ""
var items
var sel := 0
var panes: HBoxContainer        # the list beside the card (desktop)
const LIST_W := 400.0
const CARD_W := 400.0
var card_stage                  # the picked thing, in 3D (ware_model.gd)
var tab := "maker"
var on_bought: Callable
var site := {}
var workshop := false            # the outpost's local workshop counter
var catalogue := false           # list the shop's whole catalogue (v0.66)
var shelf := false               # a station shop's terminal: what stands on its own shelves (shop_terminal.gd)
## Stands that aren't goods, so a station's terminal leaves them out.
const NOT_GOODS := ["catalogue", "suitshop", "wardrobe", "paintshop", "decor_cat", "missions", "lawdesk", "fabricator", "gunbench"]

func _init(game, r, z: String, s := {}, ws := false, cat := false, from = null):
	zone = z
	site = s
	workshop = ws
	catalogue = cat
	shelf = from != null
	items = from
	if not shelf:
		items = Items.new(game)
		items.city = true
		items.outpost = outpost()
	super(game, r)
	if panes != null:
		panel.custom_minimum_size.x = LIST_W + CARD_W + 14.0      # the width layout() asks for

## On desktop the shelves are on the left and the picked thing on the right,
## what it says scrolling between its model and the buy bar. Touch keeps one column.
func two_panes():
	if g.touch or panes != null:
		return
	panes = HBoxContainer.new()
	panes.add_theme_constant_override("separation", 14)
	panes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := panel.get_parent()
	v.add_child(panes)
	v.move_child(panes, panel.get_index())
	for c in [panel, actions]:
		v.remove_child(c)
		panes.add_child(c)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.custom_minimum_size.x = CARD_W
	actions.add_theme_constant_override("separation", 5)

func makes():
	return g.sites.capitals.makes

static func local(item: Dictionary) -> bool:
	return str(item.get("kind", "")) in ["localgun", "localship"]

## Card info for any item here: local makes from their workshop, the rest
## from the station shop code.
func info_of(item: Dictionary) -> Dictionary:
	return makes().info(item) if local(item) else items.info(item)

func outpost() -> bool:
	return str(site.get("kind", "")) == "outpost"


func zone_info() -> Dictionary:
	var zi := Items.zone_index(zone)
	return Items.ZONES[zi] if zi >= 0 else {}

func accent() -> Color:
	var zi := Items.zone_index(zone)
	return Items.livery(zi) if zi >= 0 else Style.NEON

func icon_name() -> String:
	return "exchange"

func standing() -> String:
	return Kiosk.standing_text(g)

func showroom() -> bool:
	return zone == "yard" and not shelf

func maker() -> String:
	if outpost():             # the yard you stand in, whatever you are orbiting
		return g.sites.capitals.maker(int(site.si))
	return g.sites.capitals.maker(g.db.system_of(int(g.S.current))) if g.get("sites") != null else ""

func kiosk_tabs() -> Array:
	if not showroom():
		return []
	if outpost():             # an outpost's pad takes nothing larger
		return [["maker", maker().to_upper()], ["S", "SMALL"], ["M", "MEDIUM"]]
	return [["maker", maker().to_upper()], ["S", "SMALL"], ["M", "MEDIUM"], ["L", "LARGE"], ["XL", "CAPITAL"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(id: String):
	tab = id
	sel = 0
	rebuild()

## Open on one ship (the terminal by its stand).
func show_hull(i: int):
	tab = "maker" if g.sites.capitals.maker_builds(maker(), i) else str(g.db.hull(i).get("cls", "S"))
	sel = maxi(0, list().find({"kind": "hull", "key": i}))
	rebuild()

## A gun shop's counter sells every attachment, not just the two on show.
## You fit them from your inventory.
func with_mods(l: Array) -> Array:
	if zone != "guns":
		return l
	return l.filter(func(it): return str(it.kind) != "gunmod") + items.GunMods.MODS.keys().map(func(m): return {"kind": "gunmod", "key": m})

## What this counter sells: the shop's stock, or for the showroom the hulls
## on the current tab.
func list() -> Array:
	if workshop:
		return makes().range_of(str(site.get("key", "")))
	if shelf:
		return with_mods(items.plain(items.stock(zone)).filter(func(it): return not NOT_GOODS.has(str(it.kind))))
	if not showroom():
		var cat_zone: bool = items.CATALOGUE.has(zone)
		if cat_zone and (catalogue or not outpost()):
			return items.catalogue(zone).filter(func(it): return items.sellable(it))
		return with_mods(items.plain(items.stock(zone)).filter(func(it): return not str(it.kind) in ["catalogue", "gunbench"]))
	var out: Array = []
	var mk := maker()
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		var cls := str(h.get("cls", "S"))
		if cls == "x" or cls == "X":
			cls = "XL"
		if outpost() and not cls in ["S", "M"]:
			continue
		var ok := false
		if tab == "maker":
			ok = g.sites.capitals.maker_builds(mk, i)
		else:
			ok = cls == tab
		if ok and int(h.get("price", 0)) > 0 and not g.laurels.earned_only(i):
			out.append({"kind": "hull", "key": i})
	return out

func discount(item: Dictionary) -> float:
	if shelf or outpost() or str(item.kind) != "hull" or g.get("sites") == null:
		return 0.0
	return g.sites.capitals.hull_discount(int(item.key))

func price_of(item: Dictionary, d: Dictionary) -> float:
	return float(d.price) * (1.0 - discount(item))

func rebuild():
	two_panes()
	clear()
	var z := zone_info()
	var sub := str(Items.title(g, Items.zone_index(zone))[1]) if not z.is_empty() else ""
	if showroom():
		sub = "%s home showroom · %d%% off %s hulls here" % [maker(), int(Capitals.HQ_DISCOUNT * 100.0), maker()]
	if outpost() and showroom():
		sub = "%s yard · small and medium ships, delivered to your pad" % maker()
	if workshop:
		var mk := str(site.get("key", ""))
		heading(makes().shop_name(mk).to_upper(), "Local makes, sold only here · " + makes().trait_text(mk))
	else:
		heading((str(Items.title(g, Items.zone_index(zone))[0]) if not z.is_empty() else "SHOP") if not showroom() else maker().to_upper() + (" YARD" if outpost() else " SHOWROOM"), sub)
	var lst := list()
	if lst.is_empty():
		if row_stage != null:
			row_stage.begin()
			row_stage.finish()
		box.add_child(g.ui.wrap_lbl("Nothing on the shelves today.", 8, g.ui.C_DIM, 320))
		return
	sel = clampi(sel, 0, lst.size() - 1)
	list_stage().begin()
	for i in range(lst.size()):
		var idx := i
		box.add_child(item_row(lst[i], card_info(lst[i]), i == sel, func(): sel = idx; rebuild()))
	row_stage.finish()
	var cur: Dictionary = lst[sel]
	if not g.touch:
		card_stage = Ware.stage_of(g, card_stage)
	var body: VBoxContainer = VBoxContainer.new() if panes != null else actions
	Card.build(g, actions, cur, card_info(cur), Items.zone_index(zone), func(text, col): return buy_bar(text, cur, col),
		{"brand": false, "stage": card_stage, "tall": 190.0 if str(cur.kind) in ["hull", "unit", "structure"] else 140.0, "body": body, "width": CARD_W - 12.0 if panes != null else maxf(260.0, frame.size.x - 40.0) if frame != null and frame.size.x > 0.0 else 340.0, "discount": discount(cur), "redraw": rebuild})

## UI overhaul stage 3: the shop_dest key flips where kit goes.
func _unhandled_input(e: InputEvent):
	if not is_queued_for_deletion() and g.controls.hit(e, "shop_dest"):
		items.toggle_dest()
		g.audio.play("tick", Vector2.ZERO)
		rebuild()
		get_viewport().set_input_as_handled()
		return
	super(e)

## Card info, with a hull you already own offered for delivery to your pad.
func card_info(item: Dictionary) -> Dictionary:
	var d: Dictionary = info_of(item)
	if str(item.kind) == "hull" and g.S.hull_owned.has(int(item.key)):
		d.verb = "Take delivery"
		d.price = 0.0
		d.erase("short")
	return d

## The buy bar: Enter (or A) presses it, like every kiosk.
func buy_bar(text: String, item: Dictionary, col: Color) -> Button:
	var b := Kiosk.action_bar(g, text, func(): buy(item), col, Kiosk.key_for(g, "accept"), true)
	b.set_meta("lit", true)
	return b

## A picture row: voxel thumbnail, name over its kind, and on the right the
## price in gold, a green status when it's yours or a red reason.
func item_row(item: Dictionary, d: Dictionary, selected: bool, cb: Callable) -> Button:
	var tint := accent()
	var b: Button = g.ui.btn("", cb, false, "", 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = Kiosk.TOUCH_ROW_H + 10.0 if g.touch else 40.0
	b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if selected else "line", tint))
	b.add_theme_stylebox_override("hover", Kiosk.bar("sel", tint))
	b.add_theme_stylebox_override("pressed", Kiosk.bar("sel", tint))
	b.set_meta("item_name", str(d.name))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -10
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not g.touch:
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(62, 38)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(pic)
		if Ware.has(g, item, d):
			var ti := Rarity.of_item(item)
			Ware.show(g, row_stage, "row%d" % box.get_child_count(), pic, item, d, Rarity.col(ti) if ti > 0 else tint, true)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm: Label = g.ui.lbl(str(d.name), 8, Style.WHITE)
	nm.add_theme_font_override("font", g.ui.ui_bold)
	var tier := Rarity.of_item(item)
	if tier > 0:
		nm.add_theme_color_override("font_color", Rarity.col(tier).lightened(0.2))
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	nv.add_child(nm)
	var kt := Card.kind_tag(g, item, d)
	if kt != "":
		nv.add_child(Kiosk.caps(g, (Rarity.title(tier).to_upper() + "  ·  " if tier >= 0 else "") + kt, Rarity.col(tier) if tier > 0 else tint.lightened(0.3)))
	h.add_child(nv)
	var tt: Array = Card.tag_text(g, d)
	var pr := price_of(item, d)
	if str(d.lock) == "" and pr > 0.0 and not d.get("info_only", false):
		tt[0] = g.fmt(pr) + " CR"
	var pl: Label = g.ui.lbl(str(tt[0]), 8, tt[1])
	pl.add_theme_font_override("font", g.ui.ui_bold)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pl)
	for c in [nm, pl]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	return b

## Buy through the shop code; the showroom refunds the maker's discount.
func buy(item: Dictionary) -> bool:
	var d: Dictionary = info_of(item)
	var before := float(g.S.credits)
	# the maker's discount is on the ship, not its bay at your base
	var bay: float = g.purchases.bay_fee(int(item.key)) if str(item.get("kind", "")) == "hull" else 0.0
	var ok: bool = makes().buy(item) if local(item) else items.buy(item)
	if ok:
		var spent := maxf(0.0, before - float(g.S.credits) - bay)
		var back := spent * discount(item)
		if back > 0.0:
			g.S.credits = float(g.S.credits) + back
			g.notify("%s: %s CR off at the maker's showroom" % [str(d.name), g.fmt(back)], Color("#8fe07a"))
		else:
			g.notify("Bought: %s" % str(d.name), Color("#8fe07a"))
		g.audio.play("upgrade", Vector2.ZERO)
		if on_bought.is_valid():
			on_bought.call(item)
	else:
		g.audio.play("tick", Vector2.ZERO)
	rebuild()
	return ok
