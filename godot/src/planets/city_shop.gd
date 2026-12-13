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
## v0.52 outposts: their trading post counters keep short shelves
## (capitals.gd OUTPOST_SHELF), and the special stall sells only the
## outpost's local special, SPECIAL_DISCOUNT cheaper.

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
var special_only := false
var special := {}               # the outpost's local special (item ref + zone), or {}

func _init(game, r, z: String, s := {}, sp := false):
	zone = z
	site = s
	special_only = sp
	items = Items.new(game)
	if game.get("sites") != null and not s.is_empty():
		special = game.sites.capitals.special_item(s, items)
	super(game, r)

func outpost() -> bool:
	return str(site.get("kind", "")) == "outpost"

func same_item(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and str(a.get("kind", "")) == str(b.get("kind", "")) and str(a.get("key", "")) == str(b.get("key", ""))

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
	if special_only:
		return [special] if not special.is_empty() else []
	if not showroom():
		var st: Array = items.stock(zone)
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
	if same_item(item, special):
		return Capitals.SPECIAL_DISCOUNT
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
	if outpost() and not special_only:
		sub = "Trading post · a few lines in stock"
	if special_only:
		heading("LOCAL SPECIAL", "%d%% off here today · %s" % [int(Capitals.SPECIAL_DISCOUNT * 100.0), str(site.get("name", ""))])
	else:
		heading(str(z.get("name", "SHOP")) if not showroom() else maker().to_upper() + " SHOWROOM", sub)
	var lst := list()
	if lst.is_empty():
		box.add_child(g.ui.wrap_lbl("Nothing on the shelves today.", 8, g.ui.C_DIM, 320))
		return
	sel = clampi(sel, 0, lst.size() - 1)
	for i in range(lst.size()):
		var it: Dictionary = lst[i]
		var d: Dictionary = items.info(it)
		var pr := price_of(it, d)
		var sub_t := str(d.lock) if str(d.lock) != "" else ("Owned" if bool(d.owned) and float(d.price) <= 0.0 else "%s CR" % g.fmt(pr))
		if discount(it) > 0.0 and str(d.lock) == "":
			sub_t += "  (local special)" if same_item(it, special) else "  (maker's price)"
		var idx := i
		box.add_child(Kiosk.list_row(g, str(d.name), sub_t, g.ui.C_BAD if str(d.lock) != "" else (g.ui.C_GOLD if not d.get("short", false) else g.ui.C_DIM),
			accent(), i == sel, func(): sel = idx; rebuild()))
	var cur: Dictionary = lst[sel]
	var cd: Dictionary = items.info(cur)
	box.add_child(g.ui.wrap_lbl(str(cd.desc), 8, g.ui.C_TEXT, 340))
	var can: bool = str(cd.lock) == "" and float(g.S.credits) + 0.01 >= price_of(cur, cd)
	var verb := str(cd.verb) if not (bool(cd.owned) and str(cur.kind) == "hull") else "Take delivery"
	action("%s  ·  %s CR" % [verb, g.fmt(price_of(cur, cd))] if price_of(cur, cd) > 0.0 else verb, func(): buy(cur), not can and not (bool(cd.owned) and str(cur.kind) == "hull"), str(cd.lock))

## Buy through the shop code; the showroom refunds the maker's discount.
func buy(item: Dictionary) -> bool:
	var d: Dictionary = items.info(item)
	var before := float(g.S.credits)
	var ok: bool = items.buy(item)
	if ok:
		var spent := before - float(g.S.credits)
		var back := spent * discount(item)
		if back > 0.0:
			g.S.credits = float(g.S.credits) + back
			g.notify("%s: %s CR off %s" % [str(d.name), g.fmt(back), "as the local special" if same_item(item, special) else "at the maker's showroom"], Color("#8fe07a"))
		else:
			g.notify("Bought: %s" % str(d.name), Color("#8fe07a"))
		g.audio.play("upgrade", Vector2.ZERO)
		if on_bought.is_valid():
			on_bought.call(item)
	else:
		g.audio.play("tick", Vector2.ZERO)
	rebuild()
	return ok
