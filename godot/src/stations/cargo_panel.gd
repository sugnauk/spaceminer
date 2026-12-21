extends "res://src/stations/char_panels.gd".Base
## The cargo control panel (v0.189, careers/cargo_bay.gd): the console in
## your base's cargo bay, and the bay services terminal's "Cargo storage" at
## a station. Three tabs:
##   HERE     your open hold and this place's storage side by side: store or
##            load a cell's worth or a whole lot; loader robots carry it
##   ELSEWHERE  your other storage: bring a lot here, or send one of this
##            place's lots away, by freight crew (a fee by the jump); what is
##            on its way
##   RULES    (base) the auto rules on landing, and more floor for the bay

const Kiosk := preload("res://src/ui/kiosk.gd")

var place := "base"
var tab := "here"
var dest := ""                  # ELSEWHERE: where this place's lots go ("": your base, else the nearest)
var dirty := false              # the bay's floor grew: rebuild the scene on close

func _init(game, r, where := "base"):
	place = where
	super(game, r)

func accent() -> Color:
	return Color("#ffb347")

func icon_name() -> String:
	return "crate"

func kiosk_tabs() -> Array:
	var t := [["here", "Here"], ["away", "Elsewhere"]]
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
	var u: int = cb.unit()
	var hold_lots: Array = ho.lots()
	box.add_child(Kiosk.caps(g, "YOUR SHIP'S HOLD  ·  %d / %d" % [g.total(g.S.cargo) + _goods_units(), int(g.ship.st.get("cap", 0))], accent().lightened(0.35)))
	if hold_lots.is_empty():
		box.add_child(para("Nothing in the hold.", g.ui.C_DIM))
	for lot in hold_lots:
		var id := str(lot.id)
		var n := int(lot.units)
		var lock: String = cb.store_lock(place, id)
		var room_n: int = cb.room(place, id)
		if lock == "" and room_n <= 0:
			lock = "No room here"
		var info: Dictionary = ho.item_info(id)
		var bs: Array = []
		bs.append(g.ui.btn("Store %d" % mini(u, n), func(): _do(cb.store(place, id, u)), lock != "", lock if lock != "" else "One cell's worth", 8))
		bs.append(g.ui.btn("Store all", func(): _do(cb.store(place, id, n)), lock != "", lock if lock != "" else "Every unit that fits", 8))
		_lot_row(str(info.name), "%d units aboard%s" % [n, ("  ·  " + lock) if lock != "" else ""], bs, info.col)
	box.add_child(HSeparator.new())
	box.add_child(Kiosk.caps(g, "STORED HERE  ·  %d / %d CELLS" % [cb.used(place), cb.cells(place)], accent().lightened(0.35)))
	var lots: Array = cb.lots(place)
	if lots.is_empty():
		box.add_child(para("Nothing stored here yet.", g.ui.C_DIM))
	for lot in lots:
		var id2 := str(lot.id)
		var n2 := int(lot.units)
		var hr: int = ho.open_room(id2)
		var lock2 := "Your hold is full" if hr <= 0 else ""
		var info2: Dictionary = ho.item_info(id2)
		var bs2: Array = []
		bs2.append(g.ui.btn("Load %d" % mini(u, n2), func(): _do(cb.take(place, id2, u)), lock2 != "", lock2 if lock2 != "" else "One cell's worth", 8))
		bs2.append(g.ui.btn("Load all", func(): _do(cb.take(place, id2, n2)), lock2 != "", lock2 if lock2 != "" else "As much as the hold takes", 8))
		_lot_row(str(info2.name), "%d units stored" % n2, bs2, info2.col)
	for s in cb.inbound(place):
		for k in s.items:
			box.add_child(para("On its way here: %d %s from %s, %s" % [int(s.items[k]), cb.item_name(str(k)), cb.place_name(str(s.from)), _eta(float(s.eta))], g.ui.C_DIM))
	var can_store := hold_lots.any(func(l): return cb.store_lock(place, str(l.id)) == "" and cb.room(place, str(l.id)) > 0)
	action("Store everything", func(): _do(cb.store_all(place)), not can_store, "", true)
	action("Load everything", func():
		var m := 0
		for l in cb.lots(place):
			m += cb.take(place, str(l.id), int(l.units))
		_do(m), lots.is_empty(), "", false)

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
	box.add_child(para("Freight crews carry stored crates between your base and station storage: %s CR a unit a jump (at least %s CR), arriving after a while." % [str(cb.FEE_UNIT), g.fmt(cb.FEE_MIN)], g.ui.C_DIM))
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
			_lot_row(str(info.name), "%d units%s" % [n, ("  ·  " + lock) if lock != "" else ""],
				[g.ui.btn("Bring here  ·  %s CR" % g.fmt(fee), func(): _do(int(cb.send(from, place, id, n))), lock != "", lock, 8)], info.col)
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
				_lot_row(str(info2.name), "%d units  ·  %s%s" % [n2, _eta_text(place, to), ("  ·  " + lock2) if lock2 != "" else ""],
					[g.ui.btn("Send  ·  %s CR" % g.fmt(fee2), func(): _do(int(cb.send(place, to, id2, n2))), lock2 != "", lock2, 8)], info2.col)
	# on the way
	var sh: Array = cb.st().ship
	if not sh.is_empty():
		box.add_child(HSeparator.new())
		box.add_child(Kiosk.caps(g, "FREIGHT ON THE WAY", acc))
		for s in sh:
			for k in s.items:
				box.add_child(para("%d %s: %s to %s, %s" % [int(s.items[k]), cb.item_name(str(k)), cb.place_name(str(s.from)), cb.place_name(str(s.to)), _eta(float(s.eta))], g.ui.C_TEXT))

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
		action("Extend the floor: %d more rows  ·  %s CR" % [cb.ROW_STEP, g.fmt(cb.row_price())], func():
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
