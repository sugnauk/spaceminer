extends RefCounted
## Street prices: what drugs and other contraband fetch, and where
## (careers/black_trade.gd). A page of the Wristlink's Contracts app and the
## last tab of every black market's counter (stations/fence_desk.gd).

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")

static func case_model(k: String) -> String:
	return "vx_boost_" + k

static func build(g, body: VBoxContainer):
	var ui = g.ui
	var bt = g.btrade
	body.add_child(ui.title_lbl("STREET PRICES", 16, Style.WARN))
	if g.bmarket.left() > 0:
		body.add_child(ui.wrap_lbl(str(g.bmarket.why()) + ".", 8, Style.BAD, 600))
		return
	body.add_child(ui.wrap_lbl("One buyer can't take a big load at a good price. Black markets pay less the more you sell them, a crew's boss takes everything for little, and a city dealer pays best for a few units.", 8, Style.DIM, 640))
	_yours(g, body)
	body.add_child(ui.header("City dealers"))
	body.add_child(ui.wrap_lbl("On foot, in one back street of the city. A guard who watches the hand-over costs you the goods and a warrant.", 8, Style.DIM, 640))
	var gr := Page.grid(ui, 300.0, 3)
	for si in near(g, bt.cities()):
		var bits: Array = []
		for k in bt.wants(si):
			var n: int = bt.room(si, k)
			bits.append("%s: %s" % [str(bt.goods()[k].name), "%d for %s CR each" % [n, g.fmt(bt.dealer_price(k))] if n > 0 else "has enough for now"])
		var w: Array = bt.wants(si)
		var away: float = bt.shy(si)
		gr.add_child(Page.card(ui, Page.cell_w(gr), {"model": case_model(str(w[0])), "spec": PageStage.THING, "col": Color(bt.goods()[w[0]].col), "title": "%s, %s" % [bt.dealer_name(si), str(g.sites.capitals.city_name(si))],
			"tag": hops(g, si), "tag_col": Style.DIM, "dim": away > 0.0, "sub": "Lying low for %d min" % ceili(away / 60.0) if away > 0.0 else "\n".join(bits)}))
	body.add_child(gr)
	body.add_child(ui.header("Black markets"))
	body.add_child(ui.lbl("Credits for the first unit. The price falls as you sell and comes back by one unit a minute.", 8, Style.DIM))
	markets(g, body)
	body.add_child(ui.header("The crews"))
	for id in g.dens.DENS.keys() + [bt.ROCK]:
		if id != bt.ROCK and not g.dens.found(id):
			continue
		var org: String = bt.boss_org(id)
		var k: float = bt.BULK[g.orgs.rank(org)]
		body.add_child(ui.wrap_lbl("%s, %s: %s" % [bt.boss_name(id), g.universe.OUTLAW_NAME if id == bt.ROCK else str(g.dens.DENS[id].name),
			"takes any amount over %d units at %d%% of the street price, and keeps a store for you" % [bt.BULK_MIN, roundi(k * 100.0)] if k > 0.0 else "won't deal with you"], 8, Style.TEXT, 640))
	var sells: Array = []
	for c in g.smuggling.contacts():
		var si: int = g.smuggling.contact_si(c)
		var made: Array = bt.made_in(si)
		if g.smuggling.met(c) and not made.is_empty():
			sells.append("%s, %s: %s" % [str(g.smuggling.contact(c).name), str(g.galaxy.sys(si).name), ", ".join(made.map(func(q): return "%d %s at %s CR" % [bt.stock(si, q), str(bt.goods()[q].name), g.fmt(bt.buy_price(si, q))]))])
	body.add_child(ui.header("Who sells it"))
	if sells.is_empty():
		body.add_child(ui.wrap_lbl("Contacts sell where nothing forbids it. You meet them by docking at their stations.", 8, Style.DIM, 640))
	for s in sells:
		body.add_child(ui.wrap_lbl(s, 8, Style.TEXT, 640))
	_buy(g, body)

static func hops(g, si: int) -> String:
	var here: int = g.db.system_of(int(g.S.current))
	var j: int = 0 if si == here else int(g.galaxy.hops(here, si))
	return "HERE" if j == 0 else ("%d JUMP%s" % [j, "" if j == 1 else "S"] if j > 0 else "NO ROUTE")

static func near(g, list: Array) -> Array:
	var here: int = g.db.system_of(int(g.S.current))
	var far := func(si) -> int:
		var j: int = 0 if si == here else int(g.galaxy.hops(here, si))
		return j if j >= 0 else 999
	var out := list.duplicate()
	out.sort_custom(func(a, b): return far.call(a) < far.call(b) or (far.call(a) == far.call(b) and int(a) < int(b)))
	return out

## What you have, aboard and put away.
static func _yours(g, body: VBoxContainer):
	var ui = g.ui
	var bt = g.btrade
	var have: Dictionary = bt.aboard()
	var kept := {}
	for p in g.cbay.places():
		for l in g.cbay.lots(p):
			if str(l.id).begins_with("illicit:"):
				var k := str(l.id).substr(8)
				kept[k] = kept.get(k, []) + ["%d at %s" % [int(l.units), "your base" if p == "base" else str(g.cbay.place_name(p)).trim_prefix("Your store at ")]]
	if have.is_empty() and kept.is_empty():
		return
	body.add_child(ui.header("Yours"))
	var gr := Page.grid(ui, 300.0, 3)
	for k in bt.goods():
		if have.has(k) or kept.has(k):
			var lines: Array = (["%d aboard" % int(have[k])] if have.has(k) else []) + kept.get(k, [])
			var col := VBoxContainer.new()
			gr.add_child(col)
			col.add_child(Page.card(ui, Page.cell_w(gr), {"model": case_model(k), "spec": PageStage.THING, "col": Color(bt.goods()[k].col), "title": str(bt.goods()[k].name), "sub": ", ".join(lines)}))
			if have.has(k):
				var why: String = g.highs.pocket_lock(k)
				col.add_child(ui.btn("Pocket one for your gun" if k == "cindrite" else "Pocket a dose", func():
					g.highs.pocket(k)
					ui.refresh(), why != "", why if why != "" else g.boosts.card(k), 8))
	body.add_child(gr)

## The table: a row a market, a column a good.
static func markets(g, body: VBoxContainer, w := 600):
	var ui = g.ui
	var bt = g.btrade
	var t := GridContainer.new()
	t.columns = 2 + bt.goods().size()
	t.add_theme_constant_override("h_separation", 18 if w >= 600 else 8)
	t.add_theme_constant_override("v_separation", 5)
	t.add_child(ui.lbl("", 8, Style.DIM))
	t.add_child(ui.lbl("", 8, Style.DIM))
	for k in bt.goods():
		t.add_child(ui.lbl(str(bt.goods()[k].name).trim_prefix("Vharr ").capitalize(), 8, Color(bt.goods()[k].col).lightened(0.2)))
	var rows: Array = []
	var open: Array = bt.markets()
	for si in near(g, range(g.db.systems.size()).filter(func(q): return q in open or not g.dens.known_in(q).is_empty())):
		if si in open:
			rows.append([si, g.universe.OUTLAW_NAME if si == int(g.universe.outlaw_si()) else str(g.universe.station_name(si)), ""])
		for m in g.dens.known_in(si):
			rows.append([si, str(m.name), str(m.id)])
	var top := {}
	for k in bt.goods():
		for r in rows:
			top[k] = maxf(float(top.get(k, 0.0)), _pays(g, r, k))
	for r in rows:
		var nm: Label = ui.lbl(r[1], 8, Color.WHITE)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.custom_minimum_size.x = 60 if w < 600 else 150
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.add_child(nm)
		t.add_child(ui.lbl(hops(g, r[0]), 8, Style.DIM))
		for k in bt.goods():
			var v := _pays(g, r, k)
			t.add_child(ui.lbl(g.fmt(v), 8, Style.GOOD if v >= float(top[k]) else (Style.TEXT if v > float(top[k]) * 0.6 else Style.DIM)))
	if rows.is_empty():
		body.add_child(ui.wrap_lbl("You haven't charted one yet: Gallows Rock and the stations of the Outer Rim buy anything.", 8, Style.DIM, w))
		t.free()
		return
	body.add_child(t)

static func _pays(g, r: Array, k: String) -> float:
	return g.contraband.price_in(int(r[0]), k, 0, g.dens.OWN_K if r[2] != "" and k in g.dens.DENS[r[2]].goods else 1.0)

## Docked where a contact works: their stock, with a button each.
static func _buy(g, body: VBoxContainer):
	var bt = g.btrade
	if bt.seller() == "":
		return
	for k in bt.made_in(bt.here()):
		body.add_child(buy_button(g, k, func(): g.ui.refresh()))

static func buy_button(g, k: String, done: Callable) -> Button:
	var bt = g.btrade
	var n: int = maxi(1, bt.buy_max(k))
	var why: String = bt.buy_lock(k, n)
	return g.ui.btn("Buy %d %s from %s: %s CR" % [n, str(bt.goods()[k].name), str(g.smuggling.contact(g.smuggling.contact_at(bt.here())).name), g.fmt(bt.buy_price(bt.here(), k) * n)], func():
		if bt.buy(k, n) > 0:
			g.audio.play("purchase", Vector2.ZERO, -4.0)
		done.call(), why != "", why, 8)
