extends "res://src/stations/char_panels.gd".Base
## The counter of a black market (exchange.gd kind "fence", and every criminal
## base's): sell some or all of what you carry, buy where a contact sells, let
## the crew's boss take the lot, and what the others pay. Rules:
## careers/black_trade.gd.

const Board := preload("res://src/ui/trade_board.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const PIC := Vector2(74, 58)

var tab := "sell"

func accent() -> Color:
	return Color("#d0902a")

func icon_name() -> String:
	return "coin"

func standing() -> String:
	var at: String = g.btrade.boss_at()
	return "" if at == "" else "%s: %s" % [g.orgs.name_of(g.btrade.boss_org(at)), g.orgs.rank_name(g.btrade.boss_org(at))]

func crew_key() -> String:
	return "lantern"

func kiosk_tabs() -> Array:
	var out := [["sell", "Sell"]]
	if g.btrade.seller() != "":
		out.append(["buy", "Buy"])
	if g.btrade.boss_at() != "":
		out.append(["lot", "The lot"])
	if g.btrade.boss_at() == "rock":
		out.append(["work", "Work"])
	return out + [["prices", "Elsewhere"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(k: String):
	tab = k
	rebuild()

func rebuild():
	clear()
	if row_stage != null:           # what stood on the last tab goes
		row_stage.begin()
		row_stage.finish()
	heading("BLACK MARKET", "No names, no receipts")
	match tab:
		"buy":
			_buy()
		"lot":
			lot(self)
		"work":
			box.add_child(para("Vesna Crowe doesn't look up from the ledger. The Lantern Syndicate has work for people who can keep quiet.", Style.TEXT))
			load("res://src/stations/lair_desk.gd").ladder(self)
		"prices":
			box.add_child(para("Credits for the first unit. City dealers pay more for a few: Street prices in your Wristlink has them all.", Style.TEXT))
			Board.markets(g, box, 380)
		_:
			_sell()
	build_footer()

## A good with its case turning on the counter, and what to do with it.
static func ware(p, stage, k: String, lines: Array, btns: Array):
	var info: Dictionary = p.g.btrade.goods()[k]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var pic := Control.new()
	pic.custom_minimum_size = PIC
	h.add_child(pic)
	stage.show_item("ware_" + k, pic, Board.case_model(k), PageStage.THING.merged({"glow": Color(info.col, 0.5)}))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(p.g.ui.lbl(str(info.name), 9, Color.WHITE))
	for l in lines:
		v.add_child(p.para(l, Style.DIM))
	var row_h := HFlowContainer.new()
	for b in btns:
		row_h.add_child(b)
	v.add_child(row_h)
	h.add_child(v)
	p.box.add_child(p.plate(info.col, [h]))

func _sell():
	var bt = g.btrade
	var have: Dictionary = bt.aboard()
	if have.is_empty():
		box.add_child(para("You carry nothing they want. Drugs come from robberies, a contact who sells, or your own lab.", Style.TEXT))
		return
	box.add_child(para("The more of one kind you sell here, the less the next one fetches. It comes back by about a unit a minute.", Style.TEXT))
	var stage = list_stage()
	stage.begin()
	for k in have:
		var n: int = have[k]
		var btns: Array = []
		for q in [10, 50].filter(func(x): return x < n) + [n]:
			btns.append(g.ui.btn("%s: %s CR" % ["All %d" % n if q == n else "Sell %d" % q, g.fmt(bt.quote(k, q))], _sold.bind(k, q), false, "", 8))
		ware(self, stage, k, ["%d aboard. %s CR for the first, %s CR for the last." % [n, g.fmt(g.contraband.price(k)), g.fmt(g.contraband.price(k, n - 1))]], btns)
	stage.finish()
	action("Sell everything: %s CR" % g.fmt(g.contraband.sale_value()), func():
		if g.contraband.sell_all() > 0.0:
			g.audio.play("purchase", Vector2.ZERO, -4.0)
		rebuild())

func _sold(k: String, n: int):
	var got: float = g.btrade.sell(k, n)
	if got > 0.0:
		g.audio.play("purchase", Vector2.ZERO, -4.0)
		g.notify("Sold %d %s: +%s CR" % [n, str(g.btrade.goods()[k].name), g.fmt(got)], Color("#ffd27a"))
	rebuild()

func _buy():
	var bt = g.btrade
	var c: Dictionary = g.smuggling.contact(bt.seller())
	box.add_child(para("%s sells it by the crate. Nothing forbids it here. Plenty of places it is worth more do." % str(c.name), Style.TEXT))
	var stage = list_stage()
	stage.begin()
	for k in bt.made_in(bt.here()):
		ware(self, stage, k, ["%d left, %s CR each. More as they trust you." % [bt.stock(bt.here(), k), g.fmt(bt.buy_price(bt.here(), k))]], [Board.buy_button(g, k, rebuild)])
	stage.finish()

## The crew's boss takes everything at once: also a tab of the boss's own table
## (lair_desk.gd), which is why it is given the panel.
static func lot(p):
	var gm = p.g
	var bt = gm.btrade
	var at: String = bt.boss_at()
	var all: Dictionary = bt.bulk_goods(at)
	p.box.add_child(p.para("%s takes any amount, all at once, for %d%% of the street price. More as the %s come to rate you." % [bt.boss_name(at), roundi(float(bt.BULK[gm.orgs.rank(bt.boss_org(at))]) * 100.0), gm.orgs.name_of(bt.boss_org(at))], Style.TEXT))
	var stage = p.list_stage()
	stage.begin()
	for k in all:
		ware(p, stage, k, ["%d units at %s CR: %s CR" % [int(all[k]), gm.fmt(bt.bulk_price(at, k)), gm.fmt(bt.bulk_price(at, k) * int(all[k]))]], [])
	stage.finish()
	var why: String = bt.bulk_lock(at)
	if all.is_empty():
		p.box.add_child(p.para("You have nothing with you, and nothing in your store here.", Style.WHITE))
	else:
		p.box.add_child(p.para("That is what you carry and what you keep in your store here.", Style.DIM))
	p.box.add_child(Kiosk.caps(gm, "OR BIT BY BIT", p.accent().lightened(0.35)))
	p.box.add_child(p.para("A black market pays more for the first units, and city dealers the most for a few. Street prices in your Wristlink has them all.", Style.DIM))
	p.action("Hand over all %d units: %s CR" % [bt.units(all), gm.fmt(bt.bulk_value(at))], func():
		var got: float = bt.bulk(at)
		if got > 0.0:
			gm.audio.play("purchase", Vector2.ZERO, -4.0)
			gm.notify("%s takes the lot: +%s CR" % [bt.boss_name(at), gm.fmt(got)], Color("#ffd27a"))
		p.rebuild(), why != "", why)
