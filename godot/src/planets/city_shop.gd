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
## v0.55 outposts: their trading post counters keep short shelves
## (capitals.gd OUTPOST_SHELF), and the workshop counter sells the
## outpost's local makes, guns and ship weapons sold nowhere else
## (local_makes.gd).
##
## v0.66: ship shop counters in capitals list the shop's whole catalogue
## here (shop_items.gd catalogue(): the broad range), and the station
## exchanges' catalogue terminals open this panel with catalogue = true.

const Items := preload("res://src/stations/shop_items.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Capitals := preload("res://src/planets/capitals.gd")

var zone := ""
var items
var sel := 0
var tab := "maker"
var on_bought: Callable
var site := {}
var workshop := false            # the outpost's local workshop counter
var catalogue := false           # list the shop's whole catalogue (v0.66)

func _init(game, r, z: String, s := {}, ws := false, cat := false):
	zone = z
	site = s
	workshop = ws
	catalogue = cat
	items = Items.new(game)
	items.city = true
	super(game, r)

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
	return zone == "yard"

func maker() -> String:
	return g.sites.capitals.maker(g.db.system_of(int(g.S.current))) if g.get("sites") != null else ""

func kiosk_tabs() -> Array:
	if not showroom():
		return []
	return [["maker", maker().to_upper()], ["S", "SMALL"], ["M", "MEDIUM"], ["L", "LARGE"], ["XL", "CAPITAL"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(id: String):
	tab = id
	sel = 0
	rebuild()

## What this counter sells: the shop's stock, or for the showroom the hulls
## on the current tab.
func list() -> Array:
	if workshop:
		return makes().range_of(str(site.get("key", "")))
	if not showroom():
		var cat_zone: bool = items.CATALOGUE.has(zone)
		if cat_zone and (catalogue or not outpost()):
			return items.catalogue(zone)
		var st: Array = items.stock(zone).filter(func(it): return str(it.kind) != "catalogue")
		if outpost():
			st = st.slice(0, int(Capitals.OUTPOST_SHELF.get(zone, 3)))
		return st
	var out: Array = []
	var mk := maker()
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		var cls := str(h.get("cls", "S"))
		if cls == "x" or cls == "X":
			cls = "XL"
		var ok := false
		if tab == "maker":
			ok = g.sites.capitals.maker_builds(mk, i)
		else:
			ok = cls == tab
		if ok and int(h.get("price", 0)) > 0:
			out.append({"kind": "hull", "key": i})
	return out

func discount(item: Dictionary) -> float:
	if str(item.kind) != "hull" or g.get("sites") == null:
		return 0.0
	return g.sites.capitals.hull_discount(int(item.key))

func price_of(item: Dictionary, d: Dictionary) -> float:
	return float(d.price) * (1.0 - discount(item))

func rebuild():
	clear()
	var z := zone_info()
	var sub := str(z.get("sub", ""))
	if showroom():
		sub = "%s home showroom · %d%% off %s hulls here" % [maker(), int(Capitals.HQ_DISCOUNT * 100.0), maker()]
	if outpost() and not workshop:
		sub = "Trading post · a few lines in stock"
	if workshop:
		var mk := str(site.get("key", ""))
		heading(makes().shop_name(mk).to_upper(), "Local makes, sold only here · " + makes().trait_text(mk))
	else:
		heading(str(z.get("name", "SHOP")) if not showroom() else maker().to_upper() + " SHOWROOM", sub)
	var lst := list()
	if lst.is_empty():
		box.add_child(g.ui.wrap_lbl("Nothing on the shelves today.", 8, g.ui.C_DIM, 320))
		return
	sel = clampi(sel, 0, lst.size() - 1)
	for i in range(lst.size()):
		var it: Dictionary = lst[i]
		var d: Dictionary = info_of(it)
		var pr := price_of(it, d)
		var sub_t := str(d.lock) if str(d.lock) != "" else ("Owned" if bool(d.owned) and float(d.price) <= 0.0 else "%s CR" % g.fmt(pr))
		if discount(it) > 0.0 and str(d.lock) == "":
			sub_t += "  (maker's price)"
		var idx := i
		box.add_child(Kiosk.list_row(g, str(d.name), sub_t, g.ui.C_BAD if str(d.lock) != "" else (g.ui.C_GOLD if not d.get("short", false) else g.ui.C_DIM),
			accent(), i == sel, func(): sel = idx; rebuild()))
	var cur: Dictionary = lst[sel]
	var cd: Dictionary = info_of(cur)
	box.add_child(g.ui.wrap_lbl(str(cd.desc), 8, g.ui.C_TEXT, 340))
	var can: bool = str(cd.lock) == "" and float(g.S.credits) + 0.01 >= price_of(cur, cd)
	var verb := str(cd.verb) if not (bool(cd.owned) and str(cur.kind) == "hull") else "Take delivery"
	action("%s  ·  %s CR" % [verb, g.fmt(price_of(cur, cd))] if price_of(cur, cd) > 0.0 else verb, func(): buy(cur), not can and not (bool(cd.owned) and str(cur.kind) == "hull"), str(cd.lock))

## Buy through the shop code; the showroom refunds the maker's discount.
func buy(item: Dictionary) -> bool:
	var d: Dictionary = info_of(item)
	var before := float(g.S.credits)
	var ok: bool = makes().buy(item) if local(item) else items.buy(item)
	if ok:
		var spent := before - float(g.S.credits)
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
