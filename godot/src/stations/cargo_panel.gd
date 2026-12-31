extends "res://src/stations/char_panels.gd".Base
## The cargo control panel (v0.190, careers/cargo_bay.gd): the console in
## your base's cargo bay, and the bay services terminal's "Cargo and selling"
## at a station. Tabs:
##   CARGO    (UI overhaul stage 2) your hold and this place's storage as two
##            crate grids (ui/crate_grid.gd) side by side: pick a crate or
##            drag it across; Unload / Load move the whole lot. The deck crew
##            at a public station charge to unload (cargo_bay unload_fee());
##            your base's robots are free
##   SELL     (stations) what this market buys from your hold and storage
##            here: ore almost anywhere, goods where they're used, contraband
##            only at a fence (cargo_bay.gd sell())
##   ELSEWHERE  your other storage: bring a lot here, or send one of this
##            place's lots away, by freight crew (a fee by the jump); what is
##            on its way
##   RULES    (base) the auto rules on landing, and more floor for the bay

const Kiosk := preload("res://src/ui/kiosk.gd")
const CrateGrid := preload("res://src/ui/crate_grid.gd")

var place := "base"
var tab := "here"
var dest := ""                  # ELSEWHERE: where this place's lots go ("": your base, else the nearest)
var dirty := false              # the bay's floor grew: rebuild the scene on close
var sel_side := ""              # CARGO: the picked crate's grid ("hold" or "here")
var sel_id := ""

func _init(game, r, where := "base", first_tab := "here"):
	place = where
	tab = first_tab
	super(game, r)
	scroll.custom_minimum_size.x = 900.0

func accent() -> Color:
	return Color("#f6e3a6")

func icon_name() -> String:
	return "crate"

func kiosk_tabs() -> Array:
	var t := [["here", "Cargo"]]
	if place != "base":
		t.append(["sell", "Sell"])
	t.append(["away", "Elsewhere"])
	if place == "base":
		t.append(["rules", "Rules"])
	return t

func kiosk_tab() -> String:
	return tab

func pick_tab(id: String):
	tab = id
	rebuild()

func _process(dt: float):
	super(dt)
	if Engine.get_process_frames() % 30 == 0 and tab == "away" and not (g.cbay.st().ship as Array).is_empty():
		rebuild()

func rebuild():
	clear()
	var cb = g.cbay
	heading("CARGO CONTROL  ·  " + cb.place_name(place).to_upper(),
		"Loader robots carry crates between your ship and %s while you're parked. %d units per cell." % ["the bay" if place == "base" else "the storage lot", cb.unit()])
	match tab:
		"sell":
			_sell()
		"away":
			_away()
		"rules":
			_rules()
		_:
			_here()
	build_footer()

func _lot_row(title: String, sub: String, btns: Array, col: Color):
	var name_l: Label = g.ui.lbl(title, 8, Color.WHITE)
	var sub_l: Label = g.ui.lbl(sub, 8, g.ui.C_DIM)
	var row_h := HFlowContainer.new()
	for b in btns:
		row_h.add_child(b)
	box.add_child(plate(col, [name_l, sub_l, row_h]))

func _here():
	var cb = g.cbay
	var ho = g.hold
	var acc := accent().lightened(0.35)
	var hl: Dictionary = ho.layout()
	var sl: Dictionary = cb.layout(place)
	var cs := clampf(330.0 / float(maxi(int(hl.w), int(sl.w))), 16.0, 52.0)
	# the picked lot, if it's still there
	if sel_id != "" and _units(sel_side, sel_id) <= 0:
		sel_id = ""
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var hold_units: int = g.total(g.S.cargo) + _goods_units()
	row.add_child(_grid_box("hold", "YOUR SHIP'S HOLD  ·  %d / %d UNITS" % [hold_units, int(g.ship.st.get("cap", 0))], hl, cs, acc))
	row.add_child(_moves())
	row.add_child(_grid_box("here", "%s  ·  %d / %d CELLS" % [cb.place_name(place).to_upper(), cb.used(place), cb.cells(place)], sl, cs, acc))
	box.add_child(row)
	box.add_child(_detail())
	for s in cb.inbound(place):
		for k in s.items:
			box.add_child(para("On its way here: %d %s from %s, %s" % [int(s.items[k]), cb.item_name(str(k)), cb.place_name(str(s.from)), _eta(float(s.eta))], g.ui.C_DIM))
	box.add_child(para("Click a crate to pick its lot, or drag it from one side to the other. %s" % ("Your base's loader robots work for free." if place == "base" else "The deck crew charge ₢%s a unit to unload (at least ₢%s); loading is free, and free at your base." % [str(int(cb.UNLOAD_UNIT)), g.fmt(cb.UNLOAD_MIN)]), g.ui.C_DIM))
	if place == "base":
		box.add_child(para("Ore in the bay counts for crafting. Your base has no market: sell at a station's bay services terminal, or send crates there from Elsewhere.", g.ui.C_DIM))

func _grid_box(side: String, title: String, lay: Dictionary, cs: float, acc: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kiosk.caps(g, title, acc))
	var cg := CrateGrid.new(g, side, lay, cs)
	cg.accent = accent()
	cg.sel = sel_id if sel_side == side else ""
	cg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if side == "here":
		cg.lock = "" if g.cbay.cells(place) > g.cbay.used(place) else "No room here"
	cg.picked.connect(func(sd, id):
		sel_side = sd
		sel_id = id
		g.audio.play("tick", Vector2.ZERO)
		rebuild())
	cg.dropped.connect(func(from, id, _to):
		sel_side = "here" if from == "hold" else "hold"
		sel_id = id
		_do(_move(from, id)))
	v.add_child(cg)
	if (lay.crates as Array).is_empty():
		v.add_child(para("Empty.", g.ui.C_DIM))
	return v

## Units of a lot on one side.
func _units(side: String, id: String) -> int:
	return g.hold.open_units(id) if side == "hold" else int(g.cbay.items(place).get(id, 0))

## Move a whole lot across. Returns units moved.
func _move(from: String, id: String) -> int:
	var cb = g.cbay
	if from == "hold":
		return cb.store(place, id, _units("hold", id))
	return cb.take(place, id, _units("here", id))

func _store_lock(id: String) -> String:
	var cb = g.cbay
	var lk: String = cb.store_lock(place, id)
	if lk != "":
		return lk
	var m: int = cb.can_store(place, id, _units("hold", id))
	if m <= 0:
		return "No room here"
	if float(g.S.credits) < cb.unload_fee(place, m):
		return "Not enough credits for the deck crew"
	return ""

## The middle column: move the picked lot, or everything.
func _moves() -> VBoxContainer:
	var cb = g.cbay
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 150
	v.add_theme_constant_override("separation", 6)
	v.add_child(Control.new())
	v.get_child(0).custom_minimum_size.y = 26
	var hid := sel_id if sel_side == "hold" else ""
	var sid := sel_id if sel_side == "here" else ""
	var u_lock := "Pick a crate in your hold" if hid == "" else _store_lock(hid)
	var u_fee: float = cb.unload_fee(place, cb.can_store(place, hid, _units("hold", hid))) if hid != "" else 0.0
	v.add_child(g.ui.btn("Unload  ▶" + (("  ₢%s" % g.fmt(u_fee)) if u_fee > 0.0 else ""), func(): _do(_move("hold", hid)), u_lock != "", u_lock if u_lock != "" else "The whole lot", 9))
	var l_lock := "Pick a crate in storage" if sid == "" else ("Your hold is full" if g.hold.open_room(sid) <= 0 else "")
	v.add_child(g.ui.btn("◀  Load", func(): _do(_move("here", sid)), l_lock != "", l_lock if l_lock != "" else "As much as the hold takes", 9))
	v.add_child(HSeparator.new())
	var all_n: int = cb.store_all_units(place)
	var all_fee: float = cb.unload_fee(place, all_n)
	var a_lock := "Nothing that can be stored here" if all_n <= 0 else ("Not enough credits for the deck crew" if float(g.S.credits) < all_fee else "")
	v.add_child(g.ui.btn("Unload all", func(): _do(cb.store_all(place)), a_lock != "", a_lock if a_lock != "" else "Every lot that fits", 9))
	var lots: Array = cb.lots(place)
	v.add_child(g.ui.btn("Load all", func():
		var m := 0
		for l in cb.lots(place):
			m += cb.take(place, str(l.id), int(l.units))
		_do(m), lots.is_empty(), "", 9))
	var fee_l: Label = g.ui.lbl("Free at your base" if place == "base" else ("Deck crew  ₢%s" % g.fmt(all_fee) if all_n > 0 else "Deck crew  ₢1 a unit"), 8, g.ui.C_DIM)
	fee_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(fee_l)
	return v

## The picked lot: what it is, how much, what it fetches here.
func _detail() -> Control:
	if sel_id == "":
		return para("Pick a crate to see what's in it.", g.ui.C_DIM)
	var cb = g.cbay
	var info: Dictionary = g.hold.item_info(sel_id)
	var n := _units(sel_side, sel_id)
	var where := "in your hold" if sel_side == "hold" else ("in the bay" if place == "base" else "in storage here")
	var line := "%d units %s" % [n, where]
	var col: Color = g.ui.C_DIM
	if place != "base" and not sel_id.begins_with("job:"):
		var lk: String = cb.sell_lock(sel_id, n)
		if lk == "":
			line += "  ·  sells here for ₢%s a unit (₢%s)" % [g.fmt(cb.sell_price(sel_id, n)), g.fmt(roundf(cb.sell_price(sel_id, n) * n))]
			col = g.ui.C_GOLD
		else:
			line += "  ·  " + lk
			col = g.ui.C_BAD if sel_id.begins_with("illicit:") else g.ui.C_DIM
	return plate(info.col, [g.ui.lbl(str(info.name), 9, Color.WHITE), g.ui.lbl(line, 8, col)])

# ------------------------------------------------------------------- sell

func _sell():
	var cb = g.cbay
	var acc := accent().lightened(0.35)
	var si: int = g.industry.exchange_si()
	box.add_child(Kiosk.caps(g, "SELL HERE  ·  %s MARKET" % g.universe.station_name(si).to_upper(), acc))
	box.add_child(para("Ore sells at almost any station, trade goods only where they're used, contraband only at a fence. Selling straight from your hold pays the deck crew to unload it.", g.ui.C_DIM))
	var rows: Array = []
	for lot in g.hold.lots():
		if not str(lot.id).begins_with("job:"):
			rows.append(["hold", str(lot.id), int(lot.units)])
	for lot in cb.lots(place):
		rows.append([place, str(lot.id), int(lot.units)])
	if rows.is_empty():
		box.add_child(para("Nothing to sell: your hold and storage here are empty.", g.ui.C_DIM))
		return
	var illicit := false
	var total := 0.0
	for r in rows:
		var where: String = r[0]
		var id: String = r[1]
		var n: int = r[2]
		var lk: String = cb.sell_lock(id, n)
		var offer: float = cb.sell_offer(where, id)
		if id.begins_with("illicit:"):
			illicit = true
		if lk == "" and not g.loadout.kept(id):
			total += offer
		box.add_child(_sell_row(where, id, n, lk, offer))
	if illicit and not cb.fence_here():
		var f: Dictionary = cb.nearest_fence()
		box.add_child(para(("Nearest fence: %s, %d jump%s away." % [str(f.name), int(f.jumps), "" if int(f.jumps) == 1 else "s"]) if not f.is_empty() else "You haven't charted a fence yet: Outer Rim freeports and Gallows Rock buy contraband.", g.ui.C_BAD))
	action("Sell everything this market takes  ·  ₢%s" % g.fmt(total), func():
		var got := 0.0
		for r in rows:
			if not g.loadout.kept(str(r[1])):
				got += cb.sell(str(r[0]), str(r[1]))
		_sold(got), total <= 0.0, "Nothing this market takes that you aren't keeping" if total <= 0.0 else "", true)

func _sell_row(where: String, id: String, n: int, lk: String, offer: float) -> Control:
	var cb = g.cbay
	var info: Dictionary = g.hold.item_info(id)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var sw := ColorRect.new()
	sw.color = info.col
	sw.custom_minimum_size = Vector2(22, 22)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sw)
	var nm: Label = g.ui.lbl(str(info.name), 9, Color.WHITE)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	var un: Label = g.ui.lbl("%d" % n, 9, g.ui.C_TEXT)
	un.custom_minimum_size.x = 50
	h.add_child(un)
	var wh: Label = g.ui.lbl("Hold" if where == "hold" else "Stored here", 8, g.ui.C_DIM)
	wh.custom_minimum_size.x = 90
	h.add_child(wh)
	var pr: Label
	if lk == "":
		pr = g.ui.lbl("₢%s each" % g.fmt(cb.sell_price(id, n)), 8, g.ui.C_GOLD)
	else:
		pr = g.ui.lbl(lk, 8, g.ui.C_BAD if id.begins_with("illicit:") else g.ui.C_DIM)
		pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pr.custom_minimum_size.x = 230
	h.add_child(pr)
	var held: bool = g.loadout.kept(id)
	var kb: Button = g.ui.btn("Kept" if held else "Keep", func():
		g.loadout.set_keep(id, not held)
		rebuild(), false, "\"Sell everything\" leaves it alone. Tap to undo." if held else "Leave it out of \"Sell everything\"", 8)
	kb.custom_minimum_size.x = 60
	if held:
		kb.add_theme_color_override("font_color", g.ui.C_GOLD)
	h.add_child(kb)
	var b: Button = g.ui.btn("Sell  ₢%s" % g.fmt(offer) if lk == "" else "Can't sell", func(): _sold(cb.sell(where, id)), lk != "", lk if lk != "" else ("After the deck crew's ₢%s" % g.fmt(cb.unload_fee("x", n)) if where == "hold" else "The whole lot"), 8)
	b.custom_minimum_size.x = 120
	h.add_child(b)
	return plate(info.col, [h])

func _sold(cr: float):
	if cr > 0.0:
		g.audio.play("deliver", Vector2.ZERO)
	rebuild()

func _goods_units() -> int:
	var n := 0
	for lot in g.hold.lots():
		if not str(lot.id).begins_with("ore:"):
			n += int(lot.units)
	return n

func _eta(at: float) -> String:
	var left := maxf(0.0, at - g.cbay.now())
	return "arrives in %d:%02d" % [int(left) / 60, int(left) % 60]

## Where this place's lots can be sent: your base and every charted station.
func _dests() -> Array:
	var out: Array = []
	var hops := {}
	if place != "base":
		out.append("base")
	for id in g.dens.DENS:                # the crews' bases you know that keep a store for you
		var d := "den:" + str(id)
		if d != place and g.dens.found(id) and g.cbay.cells(d) > 0 and g.cbay.jumps(place, d) >= 0:
			hops[d] = g.cbay.jumps(place, d)
			out.append(d)
	for si in range(g.db.systems.size()):
		var p := str(si)
		if p == place or not g.progress.system_open(si):
			continue
		var j: int = g.cbay.jumps(place, p)
		if j >= 0:
			hops[p] = j
			out.append(p)
	out.sort_custom(func(a, b): return a == "base" or (b != "base" and int(hops.get(a, 0)) < int(hops.get(b, 0))))
	return out

func _away():
	var cb = g.cbay
	var acc := accent().lightened(0.35)
	box.add_child(para("Freight crews carry stored crates between your base and station storage: ₢%s a unit a jump (at least ₢%s), arriving after a while." % [str(cb.FEE_UNIT), g.fmt(cb.FEE_MIN)], g.ui.C_DIM))
	if place == "base" or cb.store_lock(place, "illicit:starsalt") == "":
		box.add_child(para("Contraband goes between your base, Gallows Rock and the crews' stores. The crew who carry it keep %d%% of the crates, one run at a time. If the police stop them you lose the load, and nobody runs for you for %d minutes." % [roundi(cb.RUN_CUT * 100.0), roundi(cb.RUN_SHY / 60.0)], g.ui.C_DIM))
	# your other storage: bring it here
	var any := false
	for p in cb.places():
		if str(p) == place:
			continue
		var lots: Array = cb.lots(str(p))
		if lots.is_empty():
			continue
		any = true
		var j: int = cb.jumps(str(p), place)
		box.add_child(Kiosk.caps(g, "%s  ·  %s" % [cb.place_name(str(p)).to_upper(), ("%d jumps" % j) if j > 0 else ("here" if j == 0 else "no route")], acc))
		for lot in lots:
			var id := str(lot.id)
			var n := int(lot.units)
			var lock: String = cb.send_lock(str(p), place, id, n)
			var fee: float = cb.fee(str(p), place, n)
			var from := str(p)
			var info: Dictionary = g.hold.item_info(id)
			_lot_row(str(info.name), "%d units%s%s" % [n, _run_text(from, place, id, n), ("  ·  " + lock) if lock != "" else ""],
				[g.ui.btn("Bring here  ·  " + (_cut_text(n) if cb.is_run(id) else "₢%s" % g.fmt(fee)), func(): _do(int(cb.send(from, place, id, n))), lock != "", lock, 8)], info.col)
	if not any:
		box.add_child(para("Nothing stored anywhere else.", g.ui.C_DIM))
	# this place's lots: send them away
	var here: Array = cb.lots(place)
	if not here.is_empty():
		box.add_child(HSeparator.new())
		var ds := _dests()
		if ds.is_empty():
			box.add_child(para("No other storage you can reach.", g.ui.C_DIM))
		else:
			var to: String = dest if ds.has(dest) else ("base" if ds.has("base") else str(ds[0]))
			var pick := OptionButton.new()
			for i in range(ds.size()):
				var dp := str(ds[i])
				pick.add_item("%s  ·  %d jumps" % [cb.place_name(dp), cb.jumps(place, dp)], i)
				if dp == to:
					pick.select(i)
			pick.item_selected.connect(func(i):
				dest = str(ds[i])
				rebuild())
			box.add_child(Kiosk.caps(g, "SEND FROM HERE TO", acc))
			box.add_child(pick)
			for lot in here:
				var id2 := str(lot.id)
				var n2 := int(lot.units)
				var lock2: String = cb.send_lock(place, to, id2, n2)
				var fee2: float = cb.fee(place, to, n2)
				var info2: Dictionary = g.hold.item_info(id2)
				_lot_row(str(info2.name), "%d units  ·  %s%s%s" % [n2, _eta_text(place, to), _run_text(place, to, id2, n2), ("  ·  " + lock2) if lock2 != "" else ""],
					[g.ui.btn("Send  ·  " + (_cut_text(n2) if cb.is_run(id2) else "₢%s" % g.fmt(fee2)), func(): _do(int(cb.send(place, to, id2, n2))), lock2 != "", lock2, 8)], info2.col)
	# on the way
	var sh: Array = cb.st().ship
	if not sh.is_empty():
		box.add_child(HSeparator.new())
		box.add_child(Kiosk.caps(g, "FREIGHT ON THE WAY", acc))
		for s in sh:
			for k in s.items:
				box.add_child(para("%d %s: %s to %s, %s" % [int(s.items[k]), cb.item_name(str(k)), cb.place_name(str(s.from)), cb.place_name(str(s.to)), _eta(float(s.eta))], g.ui.C_TEXT))

func _cut_text(n: int) -> String:
	return "they keep %d" % g.cbay.run_cut(n)

## The chance of losing a lot of contraband on the way ("" for anything else,
## and where it can't go).
func _run_text(a: String, b: String, id: String, n: int) -> String:
	if not g.cbay.is_run(id) or g.cbay.store_lock(b, id) != "" or g.cbay.jumps(a, b) < 0:
		return ""
	return "  ·  %d%% chance they're caught" % roundi(g.cbay.run_risk(a, b, id, n) * 100.0)

func _eta_text(a: String, b: String) -> String:
	var e: float = g.cbay.eta(a, b)
	return "%d:%02d away" % [int(e) / 60, int(e) % 60]

func _rules():
	var cb = g.cbay
	var a: Dictionary = cb.st().auto
	box.add_child(Kiosk.caps(g, "WHEN YOU LAND AT YOUR BASE", accent().lightened(0.35)))
	for k in [["ore", "Unload ore into the bay"], ["goods", "Unload trade goods into the bay"]]:
		var key: String = k[0]
		var on: bool = bool(a.get(key, false))
		var cbx := CheckBox.new()
		cbx.text = str(k[1])
		cbx.button_pressed = on
		cbx.toggled.connect(func(v):
			cb.set_auto(key, v)
			g.audio.play("tick", Vector2.ZERO))
		box.add_child(cbx)
	box.add_child(para("Contract loads and contraband always stay aboard until you move them.", g.ui.C_DIM))
	box.add_child(HSeparator.new())
	box.add_child(Kiosk.caps(g, "THE BAY'S FLOOR  ·  %d ROWS OF %d CELLS" % [cb.rows(), cb.BAY_W], accent().lightened(0.35)))
	var lock: String = cb.row_lock()
	if int(cb.st().rows) < cb.ROW_PRICE.size():
		action("Extend the floor: %d more rows  ·  ₢%s" % [cb.ROW_STEP, g.fmt(cb.row_price())], func():
			if cb.buy_rows():
				dirty = true
				g.audio.play("upgrade", Vector2.ZERO)
			rebuild(), lock != "", lock)
	else:
		box.add_child(para(lock, g.ui.C_DIM))

func _do(n: int):
	if n > 0:
		g.audio.play("tick", Vector2.ZERO)
	rebuild()

func close():
	if dirty and room != null and room.has_method("relayout"):
		room.relayout.call_deferred()
	super()
