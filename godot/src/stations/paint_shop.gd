extends RefCounted
## CHROMA WORKS, the paint shop on the exchange's Shipworks floor (v0.80).
## Its catalogue counter lists every scheme for the ship you fly, grouped
## the way they are earned: faction liveries (Friendly standing, sold at
## that faction's stations), your hull maker's signature livery, two-tone
## liveries and solid colours. Prices, locks and buying are refit.gd's, the
## same as the yard and your home workshop.

const Ware := preload("res://src/ui/ware_model.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

const GROUPS := [["auction", "WON AT AUCTION"], ["faction", "FACTION LIVERIES"], ["set", "COLLECTED WHOLE"], ["maker", "MAKER SIGNATURE"], ["two", "TWO-TONE LIVERIES"], ["solid", "SOLID COLOURS"]]

## Which group a scheme is listed under.
static func group_of(p: Dictionary) -> String:
	var k := str(p.get("kind", "basic"))
	if k != "basic":
		return k
	return "two" if p.has("col2") else "solid"

class Counter extends CharPanels.Base:
	var ship_stage             # your ship, in the paint you point at (ware_model.gd)

	func _init(game, r):
		super(game, r)

	func icon_name() -> String:
		return "ship"

	func accent() -> Color:
		return Color("#e0631c")

	func standing() -> String:
		return "Credits: %s CR" % g.fmt(float(g.S.credits))

	func rebuild():
		clear()
		var rf = g.purchases.refit
		var hi := int(g.S.hull_id)
		var h: Dictionary = g.db.hull(hi)
		heading("CHROMA WORKS", "Paints and liveries for your %s (%s)" % [str(h.name), str(h.get("brand", ""))])
		if rf.rented(hi):
			box.add_child(g.ui.wrap_lbl("Rented ships stay in the hire firm's colours.", 8, g.ui.C_BAD, 300))
			return
		var cur: String = rf.paint_of(g.S, hi)
		ship_stage = Ware.stage_of(g, ship_stage)
		actions.add_child(Ware.plate(g, ship_stage, {"kind": "hull", "key": hi}, {"name": str(h.name), "model": "vx_ship_" + str(h.key)}, Vector2(0, 120 if g.touch else 230), accent()))
		box.add_child(g.ui.wrap_lbl("Paint stays with this ship. Schemes you've bought re-apply free, anywhere.", 8, g.ui.C_DIM, 300))
		box.add_child(g.ui.hbox([rf.swatch({"col": "#e0631c"}, Vector2(12, 16)), g.ui.btn(("● " if cur == "" else "") + "Factory finish", func():
			rf.apply_paint(hi, "")
			rebuild(), cur == "", "", 8)]))
		for gr in preload("res://src/stations/paint_shop.gd").GROUPS:
			var list: Array = []
			for p in rf.paints_for(hi):
				if preload("res://src/stations/paint_shop.gd").group_of(p) == str(gr[0]):
					list.append(p)
			if list.is_empty():
				continue
			box.add_child(g.ui.lbl(str(gr[1]), 8, accent().lightened(0.4)))
			var grid := GridContainer.new()
			grid.columns = 2
			for p in list:
				grid.add_child(paint_btn(hi, p, cur))
			box.add_child(grid)
		box.add_child(g.ui.wrap_lbl("Rare colourways, two-tones and the makers' own liveries are only sold on a ship: see the auctions at the Central Free Port and Gallows Rock.", 8, g.ui.C_DIM))

	func paint_btn(hi: int, p: Dictionary, cur: String) -> Control:
		var rf = g.purchases.refit
		var key := str(p.key)
		var have: bool = rf.paints_owned(hi).has(key)
		var price: float = 0.0 if have else rf.paint_price(hi, key)
		var why: String = rf.paint_lock(hi, key)
		var txt: String = ("● " if key == cur else "") + str(p.name) + ("" if have else " · " + g.fmt(price))
		var tip := why
		if tip == "" and rf.house_paint(hi, key):
			tip = "House colour of %s: half price." % str(p.brand)
		var b: Button = g.ui.btn(txt, func():
			if rf.apply_paint(hi, key):
				g.notify("%s painted %s" % [str(g.db.hull(hi).name), str(p.name)], Color("#8fe07a"))
			rebuild(), key == cur or why != "" or float(g.S.credits) < price, tip, 8)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 170
		Ware.try_on(b, func(): return ship_stage, key, cur)
		return g.ui.hbox([rf.swatch(p, Vector2(12, 18)), b])
