extends RefCounted
## The angler's log (Wristlink, Records > Fishing): what is in the box and what
## it is worth here, the twenty kinds there are, tackle, and the cooks who want
## something. The fishing itself is careers/fishing.gd.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Data := preload("res://src/careers/fishing_data.gd")
const FishCard := preload("res://src/ui/fish_card.gd")

const TABS := [["log", "Log"], ["box", "Catch"], ["orders", "Orders"], ["tackle", "Tackle"]]
const HUE := Color("#7fd9e6")

static var tab := "log"
static var open := ""               # the fish whose page is open in the log

var g
var ui
var f

func _init(game):
	g = game
	ui = game.ui
	f = game.fishing

func build(body: Container, width: float):
	var tabs := TABS.duplicate(true)
	tabs[1][1] = "Catch  %d/%d" % [f.st().box.size(), f.room()]
	body.add_child(Kiosk.tab_strip(g, tabs, tab, HUE, func(id): tab = id))
	body.add_child(ui.spacer(6))
	match tab:
		"log": _log(body, width)
		"box": _box(body, width)
		"orders": _orders(body, width)
		"tackle": _tackle(body, width)

func _card(edge: Color, w := 0.0, lit := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := FishCard._soft(Color(0.045, 0.11, 0.16, 0.9) if not lit else Color(0.07, 0.19, 0.25, 0.95), Color(edge, 0.9 if lit else 0.4), 14).duplicate()
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	if w > 0.0:
		p.custom_minimum_size.x = w
	return p

func _v(gap := 2) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

## The fish, or its outline while you have not caught one.
func _pic(k: String, px: Vector2, still := true) -> PanelContainer:
	var water := Color(Data.WATERS[Data.FISH[k].water].col)
	var pane := PanelContainer.new()
	var ps := FishCard._soft(water.darkened(0.86), Color(water, 0.25), 12).duplicate()
	ps.set_content_margin_all(2)
	pane.add_theme_stylebox_override("panel", ps)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var win := FishCard.Window3.new(k, px, water, f.caught(k) == 0)
	win.still = still
	pane.add_child(win)
	return pane

# -------------------------------------------------------------------- log

func _log(body: Container, width: float):
	var n: int = Data.FISH.keys().filter(func(k): return f.caught(k) > 0).size()
	var total := 0
	for k in Data.FISH:
		total += f.caught(k)
	body.add_child(ui.hbox([ui.lbl("%d of %d" % [n, Data.FISH.size()], 14, HUE), ui.lbl("  kinds caught, %d fish in all, %d let go" % [total, int(f.st().free)], 8, Style.DIM)]))
	if open != "":
		_page(body, width)
	var cw := floorf((width - 150.0 - 3 * 8.0) / 4.0)
	for w in Data.WATERS:
		var wd: Dictionary = Data.WATERS[w]
		body.add_child(ui.spacer(4))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		body.add_child(row)
		var words := _v()
		words.custom_minimum_size.x = 142
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(ui.lbl(str(wd.name), 10, Color(wd.col)))
		words.add_child(ui.wrap_lbl(str(wd.where), 8, Style.DIM, 142))
		row.add_child(words)
		for k in Data.FISH:
			if Data.FISH[k].water == w:
				row.add_child(_tile(k, cw))

func _tile(k: String, w: float) -> Control:
	var d: Dictionary = Data.FISH[k]
	var got: bool = f.caught(k) > 0
	var p := _card(Color(Data.RANK_COL[int(d.rank)]), w, open == k)
	var v := _v()
	p.add_child(v)
	v.add_child(_pic(k, Vector2(w - 20.0, 74)))
	v.add_child(ui.lbl(str(d.name) if got else ("A shadow" if int(d.rank) == 3 else "Not caught yet"), 8, Style.WHITE if got else Style.DIM))
	v.add_child(ui.lbl("Best %.1f kg" % float(f.st().log[k][1]) if got else Data.RANKS[int(d.rank)], 8, Color(Data.RANK_COL[int(d.rank)], 1.0 if got else 0.6)))
	var b := Button.new()
	b.flat = true
	b.tooltip_text = str(d.name) if got else "???"
	b.pressed.connect(func():
		open = "" if open == k else k
		ui.refresh())
	p.add_child(b)
	return p

func _page(body: Container, width: float):
	var d: Dictionary = Data.FISH[open]
	var got: bool = f.caught(open) > 0
	var water: Dictionary = Data.WATERS[d.water]
	var p := _card(Color(Data.RANK_COL[int(d.rank)]), width, true)
	body.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	h.add_child(_pic(open, Vector2(300, 170), false))
	var v := _v(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(ui.lbl("%s  ·  %s" % [Data.RANKS[int(d.rank)], str(water.name)], 8, Color(Data.RANK_COL[int(d.rank)])))
	v.add_child(ui.lbl(str(d.name) if got else "???", 14, Style.WHITE))
	if got:
		v.add_child(ui.wrap_lbl(str(d.about), 8, Style.TEXT, width - 350.0))
		v.add_child(ui.lbl("Caught %d  ·  Best %.1f kg  ·  About %d cr" % [f.caught(open), float(f.st().log[open][1]), int(d.price)], 8, Style.GOLD))
	else:
		v.add_child(ui.wrap_lbl("%s." % str(water.where), 8, Style.TEXT, width - 350.0))
	var tip := "Comes up only once you have caught the other three here, to a %s. Fit the best line there is." % str(Data.LURES[water.lure].name).to_lower() if int(d.rank) == 3 else ("Likes a %s." % str(Data.LURES[water.lure].name).to_lower())
	v.add_child(ui.wrap_lbl(tip, 8, Style.CYAN, width - 350.0))

# -------------------------------------------------------------------- box

func _box(body: Container, width: float):
	var box: Array = f.st().box
	var here: bool = f.docked()
	if box.is_empty():
		body.add_child(ui.wrap_lbl("Nothing in the %s. Look for shoals on the local map: a scanner ping finds them. Fly in slowly and cast a line." % str(Data.BOXES[int(f.st().room)].name).to_lower(), 8, Style.DIM, width))
		return
	var words := "Dock at a station to sell."
	if here:
		words = "The kitchens here pay  " + "   ".join(Data.WATERS.keys().map(func(w): return "%s %d%%" % [str(Data.WATERS[w].name), roundi(f.demand(int(g.S.current), w) * 100.0)]))
	if f.fryer():
		words += "   Your Turbot fries it on the way: 25% more."
	body.add_child(ui.wrap_lbl(words, 8, Style.CYAN if here else Style.DIM, width))
	var row: HBoxContainer = ui.hbox([ui.btn("Sell all but legends", func(): g.notify("Sold your catch for %d cr" % f.sell_all(), Style.GOLD), not here)])
	body.add_child(row)
	body.add_child(ui.spacer(4))
	var grid := GridContainer.new()
	grid.columns = 4 if width > 760.0 else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	var cw := floorf((width - 8.0 * (grid.columns - 1)) / grid.columns)
	for i in range(box.size()):
		var e: Array = box[i]
		var k := str(e[0])
		var d: Dictionary = Data.FISH[k]
		var p := _card(Color(Data.RANK_COL[int(d.rank)]), cw)
		grid.add_child(p)
		var v := _v()
		p.add_child(v)
		v.add_child(_pic(k, Vector2(cw - 20.0, 70)))
		v.add_child(ui.hbox([ui.lbl(str(d.name), 8, Style.WHITE), ui.lbl("  %.1f kg" % float(e[1]), 8, Style.DIM)]))
		var acts: HBoxContainer = ui.hbox([ui.btn("Sell %d" % f.worth(e), func(): f.sell(i), not here), ui.btn("Cut up", func(): f.fillet(i), false, "%d fillets for the galley" % f.fillets(e))])
		v.add_child(acts)

# ----------------------------------------------------------------- orders

func _orders(body: Container, width: float):
	body.add_child(ui.wrap_lbl("Cooks who want something and will pay well over the counter price. Dock at their station with it in your box.", 8, Style.DIM, width))
	var l: Array = f.orders()
	for i in range(l.size()):
		var o: Dictionary = l[i]
		var d: Dictionary = Data.FISH[o.k]
		var p := _card(Color(Data.RANK_COL[int(d.rank)]), width)
		body.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		p.add_child(h)
		h.add_child(_pic(o.k, Vector2(150, 74)))
		var v := _v(3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(v)
		var many := "%d x %s" % [int(o.n), str(d.name)] if int(o.n) > 1 else str(d.name)
		v.add_child(ui.lbl(many, 10, Style.WHITE))
		v.add_child(ui.wrap_lbl("%s wants %s %s." % [o.who, "it" if int(o.n) == 1 else "them", o.why], 8, Style.TEXT, width - 380.0))
		v.add_child(ui.lbl("%s  ·  %d min left  ·  you have %d" % [g.universe.station_name(g.db.system_of(int(o.wi))), ceili((float(o.till) - float(g.S.play_time)) / 60.0), f.have(o.k)], 8, Style.DIM))
		var side := _v(4)
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.custom_minimum_size.x = 150
		h.add_child(side)
		side.add_child(ui.lbl("%d cr" % int(o.pay), 10, Style.GOLD))
		var ok: bool = f.docked() and int(g.S.current) == int(o.wi) and f.have(o.k) >= int(o.n)
		side.add_child(ui.btn("Hand over", func(): f.deliver(i), not ok))

# ----------------------------------------------------------------- tackle

func _tackle(body: Container, width: float):
	var cw := floorf((width - 16.0) / 3.0)
	body.add_child(ui.lbl("Lures", 10, HUE))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for k in Data.LURES:
		var d: Dictionary = Data.LURES[k]
		var own: bool = k in f.st().lures
		var on: bool = str(f.st().lure) == k
		var p := _card(Color(d.col), cw, on)
		grid.add_child(p)
		var v := _v(3)
		p.add_child(v)
		var pic := TextureRect.new()
		pic.texture = g.vworld.thumb("vx_fish_lure_" + k, Vector2i(220, 90), -0.3, Color(0, 0, 0, 1), 0.5, 0.62) if g.get("vworld") != null else null
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.custom_minimum_size = Vector2(cw - 20.0, 76)
		v.add_child(pic)
		v.add_child(ui.lbl(str(d.name), 8, Style.WHITE))
		v.add_child(ui.wrap_lbl(str(d.about), 8, Style.DIM, cw - 20.0))
		if own:
			v.add_child(ui.btn("On the line" if on else "Use", func(): f.use_lure(k), on))
		else:
			v.add_child(ui.btn("Buy  ·  %d cr" % int(d.price), func(): f.buy("lure", k), float(g.S.credits) < float(d.price)))
	for what in ["line", "room"]:
		var rows: Array = Data.LINES if what == "line" else Data.BOXES
		var at := int(f.st()[what])
		body.add_child(ui.spacer(6))
		body.add_child(ui.lbl("Line" if what == "line" else "Where it is kept", 10, HUE))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		body.add_child(h)
		for i in range(rows.size()):
			var d: Dictionary = rows[i]
			var p := _card(HUE, cw, i == at)
			h.add_child(p)
			var v := _v(3)
			p.add_child(v)
			v.add_child(ui.lbl(str(d.name), 8, Style.WHITE))
			v.add_child(ui.wrap_lbl(str(d.about) if d.has("about") else "Room for %d fish" % int(d.room), 8, Style.DIM, cw - 20.0))
			if i <= at:
				v.add_child(ui.lbl("Fitted" if i == at else "Replaced", 8, Style.GOOD if i == at else Style.DIM))
			else:
				v.add_child(ui.btn("Buy  ·  %d cr" % int(d.price), func(): f.buy(what, i), i > at + 1 or float(g.S.credits) < float(d.price), "" if i == at + 1 else "Fit the one before it first"))
