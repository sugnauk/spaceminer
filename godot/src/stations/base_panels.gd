extends RefCounted
## Panels and the on-screen layer of your walkable home base (v0.25). Each
## panel sits on the right like the high street's wardrobe (char_panels.gd),
## so you can see the room while you use it, and closes with Esc.
##   Hud       header, room signs, the card for the spot you're at, toasts
##   Planner   build, place and sell modules; themes; utilities (#71)
##   Bay       the hull in a hangar bay: fly it next, or launch
##   Armoury   guns between you and the walls, armour on and off the stands
##   Storage   ship storage: spare ship equipment
##   Workshop  paint and mods (repairs and fitting parts: ship_editor.gd)
##   Trophies  your achievements and tallies
##   Hire      crew and parked vehicles
##   Range     scores
##   Ore       ore and refined stock, refining jobs

const CharPanels := preload("res://src/stations/char_panels.gd")
const Home := preload("res://src/careers/home.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Refit := preload("res://src/core/refit.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const SlotGrid := preload("res://src/ui/slot_grid.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Reach := preload("res://src/stations/base_reach.gd")
const Terminal := preload("res://src/stations/shop_terminal.gd")

## The scene's screen layer.
class Hud extends Control:
	var g
	var room
	var suit                     # the Suit HUD (src/ui/suit_hud.gd, v0.28)
	var signs: Array = []        # [Label panel, room]
	var score: Label
	var bar                      # the base menu's prompt (shop_terminal.gd Bar)

	func _init(game, r):
		g = game
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = g.ui.theme_res
		for rm in room.rooms:
			if str(rm.key) == "corridor":
				continue
			var col: Color = Color(str(Home.MODULES[str(rm.key)].col))
			var sp := PanelContainer.new()
			sp.add_theme_stylebox_override("panel", Style.glass(Color(0.03, 0.05, 0.08, 0.55), Color(0.02, 0.03, 0.05, 0.7), col.lightened(0.25), Color(0, 0, 0, 0), 0, 6.0, 3))
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var l: Label = g.ui.lbl(str(rm.name).to_upper(), 8, col.lightened(0.5))
			l.add_theme_font_override("font", g.ui.ui_caps)
			sp.add_child(l)
			add_child(sp)
			signs.append([sp, rm])
		score = g.ui.title_lbl("", 16, Color("#8fe07a"))
		add_child(score)
		add_child(Reach.Pins.new(room))
		suit = preload("res://src/ui/suit_hud.gd").new(g)
		add_child(suit)
		bar = Terminal.Bar.new(g, func(): room.open_terminal())
		add_child(bar)

	func refresh():
		var vs := get_viewport_rect().size
		var out := "the lift in your ship's bay goes down to your hangar, {launch} at its console launches" if room.can_launch() else "the lift in the command hub goes down to your ship"
		if room.get("ship") != null:
			out = "walk up your ship's ramp in the north hangar and take the pilot seat to launch"
		suit.set_place(("YOUR STATION · " + str(g.db.planets[g.home.site].name).to_upper()) if g.home.site >= 0 else ("HOME BASE · " + str(g.base.option_of_base().name)), "%s  ·  %s theme  ·  %s" % [g.home.utility_text(), str(g.home.theme().name), g.controls.fill(out)])
		var scr := Rect2(Vector2(-200, -60), vs + Vector2(400, 120))
		for s in signs:
			var r: Dictionary = s[1]
			var top: Vector2 = (Vector2(r.rect.position) + Vector2(float(r.rect.size.x) * 0.5, 0.2)) * room.T
			var sp: Vector2 = room.to_screen(top, 62.0 if str(r.key) == "armoury" else 30.0)      # clear of the board
			var c: Control = s[0]
			c.visible = scr.has_point(sp)
			c.position = (sp - Vector2(c.size.x * 0.5, c.size.y)).round()
		var n = room.near
		if n != null and room.modal == null and room.station_label(n) != "":
			suit.set_prompt(g.controls.prompt("interact") + " " + room.station_label(n), room.reach.tip(n) if n.has("room") else room.to_screen(n.p, 40.0))
		elif room.hover != null and room.modal == null:
			suit.set_prompt("[Click] " + room.station_label(room.hover), room.reach.tip(room.hover))
		else:
			suit.set_prompt("")
		var sh: Array = room.shop_here()
		bar.show_for(str(sh[0]) if not sh.is_empty() else "", sh[1] if not sh.is_empty() else Style.NEON, room.shop_word())
		score.visible = room.in_range()
		if score.visible:
			score.text = "RANGE  %d hits  ·  best %d   (aim with the mouse, F or click to fire)" % [int(room.range_score), int(g.home.st().range_best)]
			score.reset_size()
			score.position = Vector2((vs.x - score.size.x) * 0.5, 70.0)

## Base planner at the command hub terminal: modules, themes, utilities.
class Planner extends CharPanels.Base:
	var pick := ""
	var sel := -1
	var dirty := false
	var move_to := -1          # v0.183 the system picked to relocate to (confirm next)
	var grid: Control

	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#3a8fd8")

	func rebuild():
		clear()
		var hm = g.home
		if hm.is_hub():
			rebuild_hub()
			return
		heading("BASE PLANNER", "Buy modules and place them on the grid. Everything must join the base.")
		box.add_child(g.ui.lbl(hm.utility_text(), 8, g.ui.C_GOLD if hm.utilities_ok(hm.utilities()) else g.ui.C_BAD))
		grid = PlotMap.new(g, self)
		box.add_child(grid)
		if pick != "":
			var m: Dictionary = Home.MODULES[pick]
			box.add_child(g.ui.wrap_lbl("Placing %s (₢%s). Click a green square on the map." % [str(m.name), g.fmt(float(m.cost))], 8, g.ui.C_GOOD, 300))
			if hm.free_spots(pick).is_empty():
				box.add_child(g.ui.wrap_lbl(no_room_text(), 8, g.ui.C_BAD, 300))
			box.add_child(g.ui.btn("Cancel", func():
				pick = ""
				rebuild()))
		elif sel >= 0:
			var c: Dictionary = hm.cell(sel)
			if not c.is_empty():
				var m2: Dictionary = Home.MODULES[str(c.key)]
				box.add_child(g.ui.title_lbl(hm.name_of(str(c.key)).to_upper(), 16, Color.WHITE))
				box.add_child(g.ui.wrap_lbl(str(m2.desc), 8, g.ui.C_DIM, 300))
				var lock: String = hm.remove_lock(sel)
				box.add_child(g.ui.btn("Sell for ₢%s" % g.fmt(hm.worth(c) * Home.SELL_BACK) if lock == "" else lock, func():
					if hm.remove(sel):
						dirty = true
						g.notify("Sold: " + str(m2.name), Color("#8fe07a"))
					sel = -1
					rebuild(), lock != ""))
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("MODULES", 8, accent().lightened(0.4)))
		for k in Home.SHOP_ORDER:
			var key: String = k
			var m3: Dictionary = Home.MODULES[key]
			var sz := Home.size_of(key)
			var util := "%+d power" % int(m3.power) if int(m3.power) != 0 else ""
			if int(m3.life) != 0:
				util += ("  " if util != "" else "") + "%+d life" % int(m3.life)
			var b: Button = g.ui.btn("%s  %dx%d  ·  ₢%s  ·  %s" % [str(m3.name), sz.x, sz.y, g.fmt(float(m3.cost)), util], func():
				pick = key
				sel = -1
				rebuild(), float(g.S.credits) < float(m3.cost), str(m3.desc), 8)
			box.add_child(b)
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("THEME  (₢%s to repaint)" % g.fmt(Home.THEME_PRICE), 8, accent().lightened(0.4)))
		var row := HFlowContainer.new()
		for k2 in Home.THEMES:
			var tk: String = k2
			var th: Dictionary = Home.THEMES[tk]
			var tb: Button = g.ui.btn(str(th.name), func():
				if hm.set_theme(tk):
					room.apply_theme()
					dirty = true
				rebuild(), tk == str(hm.lay().theme), "Walls and floors in " + str(th.name), 8)
			tb.add_theme_color_override("font_color", Color(str(th.trim)))
			row.add_child(tb)
		box.add_child(row)
		box.add_child(g.ui.btn("Done", close))

	## v0.175 a hub base: no plot to plan. Each wing lists its rooms (sell
	## any but the first) and what it can still build; a bought room joins
	## the far end of its wing.
	func rebuild_hub():
		var hm = g.home
		heading("BASE PLANNER", "Your base grows out from the hub: hangar bays north, armoury west, workshop east, quarters south. A room you buy joins the end of its wing.")
		grid = PlotMap.new(g, self)
		box.add_child(grid)
		if sel >= 0:
			var c: Dictionary = hm.cell(sel)
			if not c.is_empty():
				var m2: Dictionary = Home.MODULES[str(c.key)]
				box.add_child(g.ui.title_lbl(hm.name_of(str(c.key)).to_upper(), 16, Color.WHITE))
				box.add_child(g.ui.wrap_lbl(str(m2.desc), 8, g.ui.C_DIM, 300))
				var lock: String = hm.remove_lock(sel)
				box.add_child(g.ui.btn("Sell for ₢%s" % g.fmt(hm.worth(c) * Home.SELL_BACK) if lock == "" else lock, func():
					if hm.remove(sel):
						dirty = true
						g.notify("Sold: " + hm.name_of(str(c.key)), Color("#8fe07a"))
					sel = -1
					rebuild(), lock != ""))
		for w in Home.WING_ORDER:
			box.add_child(HSeparator.new())
			var have: Array = hm.wing_cells(w).map(func(c): return hm.name_of(str(c.key)))
			box.add_child(g.ui.lbl(str(Home.WING_NAMES[w]).to_upper(), 8, accent().lightened(0.4)))
			box.add_child(g.ui.wrap_lbl("Built: " + (", ".join(have) if not have.is_empty() else "nothing yet"), 8, g.ui.C_DIM, 300))
			var row := HFlowContainer.new()
			for k in Home.SHOP_ORDER:
				var key: String = k
				if str(Home.WING_OF.get(key, "")) != w:
					continue
				var m3: Dictionary = Home.MODULES[key]
				var lock3: String = hm.buy_lock(key)
				var tip := str(m3.desc) + ("" if lock3 == "" else "\n" + lock3)
				var b: Button = g.ui.btn("%s  ·  ₢%s" % [hm.name_of(key), g.fmt(hm.cost_of(key))], func(): buy_room(key), lock3 != "", tip, 8)
				row.add_child(b)
			if w == "west":
				# v0.180 the armoury's fittings: gun walls and suit pods
				for k4 in Home.ARM_ORDER:
					var fk: String = k4
					var f: Dictionary = Home.ARM_FIT[fk]
					var lock4: String = hm.fit_lock(fk)
					var fb: Button = g.ui.btn("%s %d/%d  ·  ₢%s" % [str(f.name), hm.arm_count(fk), int(f.max), g.fmt(float(f.cost))], func(): buy_fit(fk),
						lock4 != "", str(f.desc) + ("" if lock4 == "" else "\n" + lock4), 8)
					row.add_child(fb)
			box.add_child(row)
		style_rows()
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("THEME  (₢%s to repaint)" % g.fmt(Home.THEME_PRICE), 8, accent().lightened(0.4)))
		var trow := HFlowContainer.new()
		for k2 in Home.THEMES:
			var tk: String = k2
			var th: Dictionary = Home.THEMES[tk]
			var tb: Button = g.ui.btn(str(th.name), func():
				if hm.set_theme(tk):
					room.apply_theme()
					dirty = true
				rebuild(), tk == str(hm.lay().theme), "Walls and floors in " + str(th.name), 8)
			tb.add_theme_color_override("font_color", Color(str(th.trim)))
			trow.add_child(tb)
		box.add_child(trow)
		if hm.can_see_relocate():
			relocate_rows()
		box.add_child(g.ui.btn("Done", close))

	## Base styles (home.gd STYLES): a row each, with the hub's roof as you
	## see it from space.
	func style_rows():
		var hm = g.home
		var now: String = str(hm.st().shape)
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("STYLE", 8, accent().lightened(0.4)))
		box.add_child(g.ui.wrap_lbl("Walls, furniture, the shape of the rooms and the outside. Your rooms and ships stay, and a style you own is free to go back to.", 8, g.ui.C_DIM, 300))
		var stage = list_stage()
		stage.begin()
		for k in Home.STYLES:
			var key: String = k
			var s: Dictionary = Home.STYLES[key]
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(84, 72)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.add_child(g.ui.lbl(str(s.name), 10, Color.WHITE))
			tv.add_child(g.ui.wrap_lbl(str(s.desc), 8, g.ui.C_DIM, 200))
			var word := "In use" if key == now else ("Use this style" if hm.owns_style(key) else "Buy  ·  ₢%s" % g.fmt(Home.STYLE_PRICE))
			var b: Button = g.ui.btn(word, func(): pick_style(key), key == now or (not hm.owns_style(key) and float(g.S.credits) < Home.STYLE_PRICE), "", 8)
			b.set_meta("style", key)
			tv.add_child(b)
			row([pic, tv])
			stage.show_item("style_" + key, pic, "vx_roof_%s_core" % str(s.kit), {"lie": "up", "fit": true, "clip": true})
		stage.finish()

	func pick_style(key: String):
		if g.home.set_style(key):
			dirty = true
			g.notify("Base style: " + str(Home.STYLES[key].name), Color("#8fe07a"))
			g.audio.play("upgrade", Vector2.ZERO)
		rebuild()

	## v0.183 Relocate base: every system whose station would lease you a
	## berth, nearest first, its fee or why not; pick one, then confirm.
	func relocate_rows():
		var hm = g.home
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("RELOCATE BASE", 8, accent().lightened(0.4)))
		box.add_child(g.ui.wrap_lbl("Move the whole base, ships, gear and every room, to another station. ₢%s + 10%% of what you've put into the base + ₢%s a jump." % [g.fmt(Home.RELOCATE_FEE), g.fmt(Home.RELOCATE_JUMP)], 8, g.ui.C_DIM, 300))
		if move_to >= 0:
			var nm := str(g.db.systems[move_to].name)
			var fee: float = hm.relocate_fee(move_to)
			var lock: String = hm.relocate_lock(move_to)
			box.add_child(g.ui.btn("Confirm: move to %s for ₢%s" % [nm, g.fmt(fee)], func(): relocate(move_to), lock != "", lock, 8))
			box.add_child(g.ui.btn("Cancel", func():
				move_to = -1
				rebuild(), false, "", 8))
			return
		var row := HFlowContainer.new()
		var opts: Array = hm.relocate_options()
		for o in opts.slice(0, 10):
			var si: int = int(o.si)
			var lk: String = str(o.lock)
			row.add_child(g.ui.btn("%s  ·  %d jump%s  ·  ₢%s" % [str(o.name), int(o.j), "" if int(o.j) == 1 else "s", g.fmt(float(o.fee))], func():
				move_to = si
				rebuild(), lk != "", lk, 8))
		box.add_child(row)

	func relocate(si: int):
		var nm := str(g.db.systems[si].name)
		if not g.home.relocate(si):
			return
		g.notify("Base moved to %s" % nm, Color("#8fe07a"))
		g.audio.play("upgrade", Vector2.ZERO)
		move_to = -1
		dirty = false
		super.close()
		if room != null and room.has_method("moved_home"):
			room.moved_home.call_deferred()

	## Buy a room for a hub base from the planner (it joins its wing).
	func buy_room(key: String) -> bool:
		var nm: String = g.home.name_of(key)
		var ok: bool = g.home.buy(key) >= 0
		if ok:
			dirty = true
			g.notify("Built: " + nm, Color("#8fe07a"))
			g.audio.play("upgrade", Vector2.ZERO)
		rebuild()
		return ok

	## Fit another gun wall or suit pod in the armoury.
	func buy_fit(k: String) -> bool:
		var ok: bool = g.home.buy_fit(k)
		if ok:
			dirty = true
			g.notify("Fitted: " + str(Home.ARM_FIT[k].name), Color("#8fe07a"))
			g.audio.play("upgrade", Vector2.ZERO)
		rebuild()
		return ok

	func no_room_text() -> String:
		var u: Dictionary = g.home.utilities(pick)
		if (u.power as Vector2i).y > (u.power as Vector2i).x:
			return "Not enough power: build a reactor first."
		if (u.life as Vector2i).y > (u.life as Vector2i).x:
			return "Not enough life support: build life support or hydroponics first."
		return "No free square fits it: build a corridor out first."

	func clicked(q: Vector2i):
		var hm = g.home
		if pick != "" and not hm.is_hub():
			var lock: String = hm.place_lock(pick, q.x, q.y)
			if lock != "":
				g.notify(lock, Color("#ff8a4a"))
				return
			var nm := str(Home.MODULES[pick].name)
			if hm.place(pick, q.x, q.y) >= 0:
				dirty = true
				g.notify("Built: " + nm, Color("#8fe07a"))
				g.audio.play("upgrade", Vector2.ZERO)
			pick = ""
			rebuild()
			return
		var occ: Dictionary = hm.occupancy()
		sel = int(occ.get(q, -1))
		rebuild()

	func close():
		if dirty and room != null and room.has_method("relayout"):
			room.relayout.call_deferred()
		super()

## The planner's map of the base plot.
class PlotMap extends Control:
	var PX := 26.0                 # a square, smaller when the base is wide
	var g
	var owner_p
	var spots := {}
	var lo := Home.GRID_MIN
	var hi := Home.GRID_MAX

	func _init(game, o):
		g = game
		owner_p = o
		if g.home.is_hub():
			# a hub base's map fits round what's built
			var b: Rect2i = g.home.bounds().grow(1)
			lo = b.position
			hi = b.end - Vector2i.ONE
		var n := hi - lo + Vector2i.ONE
		PX = minf(PX, 340.0 / n.x)
		custom_minimum_size = Vector2(n.x, n.y) * PX + Vector2(4, 4)
		mouse_filter = Control.MOUSE_FILTER_STOP
		if str(owner_p.pick) != "":
			for q in g.home.free_spots(str(owner_p.pick)):
				spots[q] = true

	func cell_rect(q: Vector2i, s := Vector2i.ONE) -> Rect2:
		var o := Vector2(q - lo) * PX + Vector2(2, 2)
		return Rect2(o + Vector2(1, 1), Vector2(s) * PX - Vector2(2, 2))

	func _draw():
		var n := hi - lo + Vector2i.ONE
		draw_rect(Rect2(Vector2.ZERO, Vector2(n) * PX + Vector2(4, 4)), Color(0.02, 0.04, 0.07, 0.9))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var q := Vector2i(x, y)
				var r := cell_rect(q)
				draw_rect(r, Color(0.3, 0.9, 0.4, 0.45) if spots.has(q) else Color(1, 1, 1, 0.04))
		var f: Font = g.ui.ui_bold
		for c in g.home.cells():
			var key := str(c.key)
			var r2 := cell_rect(Vector2i(int(c.x), int(c.y)), Home.cell_size(c))
			var col := Color(str(Home.MODULES[key].col))
			draw_rect(r2, col.darkened(0.35))
			draw_rect(r2, col.lightened(0.3) if int(c.id) == int(owner_p.sel) else col, false, 2.0 if int(c.id) == int(owner_p.sel) else 1.0)
			var ab := str(Home.MODULES[key].name).substr(0, 3).to_upper() if key != "corridor" else "+"
			if key.begins_with("hangar"):
				ab = "H" + str(Home.MODULES[key].bay)
			draw_string(f, r2.position + Vector2(3, 15), ab, HORIZONTAL_ALIGNMENT_LEFT, r2.size.x - 4, 9, Color.WHITE)

	func _gui_input(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var q := Vector2i(floori((e.position.x - 2.0) / PX), floori((e.position.y - 2.0) / PX)) + lo
			owner_p.clicked(q)
			accept_event()

## A hangar bay's console.
class Bay extends CharPanels.Base:
	var rid := -1

	func _init(game, r, id: int):
		rid = id
		super(game, r)

	func accent() -> Color:
		return Color("#e0823a")

	func rebuild():
		clear()
		var hm = g.home
		var c: Dictionary = hm.cell(rid)
		var cls := str(Home.MODULES[str(c.get("key", "hangar_s"))].get("bay", "S"))
		heading("HANGAR BAY  ·  CLASS %s" % cls, "Berths a class %s hull or smaller. Your hulls take the bays biggest first." % cls)
		var b: Dictionary = hm.berths()
		if b.has(rid):
			var hi: int = int(b[rid])
			var h: Dictionary = g.db.hull(hi)
			box.add_child(g.ui.title_lbl(str(h.name).to_upper(), 16, Color.WHITE))
			box.add_child(g.ui.lbl("%s  ·  class %s  ·  %d cargo cells" % [str(h.get("brand", "")), str(h.get("cls", "S")), int(h.get("cargo", 10))], 8, g.ui.C_DIM))
			if hi == int(g.S.hull_id):
				box.add_child(g.ui.lbl("This is the ship you fly.", 8, g.ui.C_GOOD))
				box.add_child(g.ui.btn("Launch", func():
					close()
					room.start_launch()))
				box.add_child(g.ui.btn("Walk aboard (down to your hangar)", func():
					close()
					room.board(false)))
				box.add_child(g.ui.btn("Open the cargo hold", func():
					close()
					room.open_modal(InvWin.SidePanel.new(g, "hold"))))
			else:
				box.add_child(g.ui.btn("Launch in this ship", func():
					if g.select_hull(hi):
						close()
						room.start_launch()
					else:
						rebuild()))
				box.add_child(g.ui.btn("Fly this ship next", func():
					if g.select_hull(hi):
						g.notify("%s readied: launch from its bay" % str(h.name), Color("#8fe07a"))
					rebuild()))
		else:
			box.add_child(g.ui.lbl("Empty bay.", 8, g.ui.C_DIM))
		var un: Array = hm.unberthed()
		if not un.is_empty():
			var names: Array = []
			for i in un:
				names.append(str(g.db.hull(int(i)).name))
			box.add_child(g.ui.wrap_lbl("No bay for: %s. Build a bigger hangar bay in the planner." % ", ".join(names), 8, g.ui.C_GOLD, 300))
		if not room.can_launch():
			box.add_child(g.ui.btn("Take the lift down to your ship and launch", func():
				close()
				room.leave()))
		box.add_child(g.ui.btn("Close", close))

## v0.177 the hangar terminal by the hub's north arch: every ship in the
## gallery, left to right. Fly one, move it along the row (the gantry
## carries it), or hide it in the vault below; hidden ships come back up.
class HangarTerm extends CharPanels.Base:
	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#5fe0ff")

	func rebuild():
		clear()
		var hm = g.home
		heading("HANGAR TERMINAL", "Your ships, west to east along the gallery. Each one has its own bay; hide one to lower it into the vault and close up the row.")
		var shown: Array = hm.gallery()
		for k in range(shown.size()):
			var hi: int = int(shown[k])
			var h: Dictionary = g.db.hull(hi)
			var flying: bool = hi == int(g.S.hull_id)
			box.add_child(g.ui.lbl("BAY %d  ·  %s  ·  class %s%s" % [k + 1, str(h.name).to_upper(), str(h.get("cls", "S")), "  ·  ACTIVE" if flying else ""], 8, g.ui.C_GOOD if flying else Color.WHITE))
			var row := HFlowContainer.new()
			row.add_child(g.ui.btn("◀", func(): act("move", hi, -1), k == 0, "Move it one bay west", 8))
			row.add_child(g.ui.btn("▶", func(): act("move", hi, 1), k == shown.size() - 1, "Move it one bay east", 8))
			row.add_child(g.ui.btn("Fly this ship", func(): act("fly", hi), flying, "Make it your active ship", 8))
			var lock: String = hm.hide_lock(hi)
			row.add_child(g.ui.btn("Hide", func(): act("hide", hi), lock != "", lock if lock != "" else "Lower it into the vault below", 8))
			if not g.harbour.moored(hi):
				var why: String = lock if lock != "" else g.harbour.moor_lock(hi)
				row.add_child(g.ui.btn("Moor outside", func(): act("moor", hi), why != "", why if why != "" else "Give it a berth in the ring round your base", 8))
			box.add_child(row)
		var out: Array = (g.harbour.st().berths as Array).filter(func(b): return b >= 0 and b != int(g.S.hull_id))
		if not out.is_empty():
			box.add_child(HSeparator.new())
			box.add_child(g.ui.lbl("MOORED OUTSIDE", 8, accent().lightened(0.4)))
			var mrow := HFlowContainer.new()
			for hi3 in out:
				mrow.add_child(g.ui.btn("Bring in the %s" % str(g.db.hull(hi3).name), func(): act("inside", hi3), false, "Build it a bay in this row", 8))
			box.add_child(mrow)
		var hid: Array = hm.hidden_ships()
		if not hid.is_empty():
			box.add_child(HSeparator.new())
			box.add_child(g.ui.lbl("IN THE VAULT", 8, accent().lightened(0.4)))
			var hrow := HFlowContainer.new()
			for x in hid:
				var hi2: int = int(x)
				hrow.add_child(g.ui.btn("Bring up the %s" % str(g.db.hull(hi2).name), func(): act("show", hi2), false, "Raise it back into a bay", 8))
			box.add_child(hrow)
		box.add_child(g.ui.btn("Close", close))

	## Do a terminal action; the scene animates the change, then rebuilds.
	func act(what: String, hi: int, d := 0) -> bool:
		var hm = g.home
		var ok := false
		match what:
			"move":
				ok = room.before_change() != null and hm.move_ship(hi, d)
			"fly":
				ok = g.select_hull(hi)
				if ok:
					g.notify("%s readied: board it in its bay" % str(g.db.hull(hi).name), Color("#8fe07a"))
			"hide":
				ok = room.before_change() != null and hm.hide_ship(hi)
			"show":
				ok = room.before_change() != null and hm.show_ship(hi)
			"moor":
				ok = room.before_change() != null and g.harbour.moor(hi)
			"inside":
				ok = room.before_change() != null and g.harbour.bring_in(hi)
		if ok:
			dirty = true
			g.audio.play("tick", Vector2.ZERO)
		rebuild()
		return ok

	var dirty := false

	func close():
		if dirty and room != null and room.has_method("relayout"):
			room.relayout.call_deferred()
		super()

## Armoury and quarters locker: guns and armour.
class Armoury extends CharPanels.Base:
	var sel := {}
	var fitted := false         # a new wall or pod: the room is built again on closing

	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#c8303a")

	func rebuild():
		clear()
		var hm = g.home
		var p = g.personal
		var acc := accent().lightened(0.4)
		heading("ARMOURY", "Guns on the walls, armour on the stands.")
		box.add_child(g.ui.lbl("ON YOU", 8, acc))
		var gs: Array = p.st().guns
		var on: Array = []
		for i in range(gs.size()):
			on.append({"key": "b%d" % i, "i": i, "name": p.gun_name(gs[i]), "col": Color(p.RARITY_COL[clampi(int(gs[i].get("r", 0)), 0, 3)]), "icon": "gun"})
		SlotGrid.add(g, box, sel, "body", {"cells": maxi(1, p.equip_slots()), "tiles": on, "ghosts": ["gun", "gun", "gun"]}, func(t):
			var gi: int = t.i
			var full: bool = hm.guns().size() >= hm.gun_cap()
			return {"sub": "Ready (keys 1-3)", "acts": [["Hang up", func(): hm.gun_to_base(gi), gs.size() <= 1 or full,
				"Your last weapon stays on you" if gs.size() <= 1 else ("The walls are full" if full else "")]]}, rebuild, 400.0)
		box.add_child(g.ui.lbl("ON THE WALLS", 8, acc))
		var wall: Array = []
		for i in range(hm.guns().size()):
			var gd: Dictionary = hm.guns()[i]
			wall.append({"key": "w%d" % i, "i": i, "name": p.gun_name(gd), "col": Color(p.RARITY_COL[clampi(int(gd.get("r", 0)), 0, 3)]), "icon": "gun"})
		SlotGrid.add(g, box, sel, "wall", {"cells": wall.size(), "tiles": wall}, func(t):
			var gj: int = t.i
			var fits: bool = g.loadout.can_carry(str(hm.guns()[gj].get("key", "pistol")))
			return {"sub": "On the armoury wall", "acts": [["Take", func(): hm.gun_from_base(gj), not fits,
				"" if fits else "You carry %s, and your inventory has no room for a spare" % p.carry_text()]]}, rebuild, 400.0)
		if hm.guns().is_empty():
			box.add_child(g.ui.lbl("Empty. Hang guns here from your loadout.", 8, g.ui.C_DIM))
		box.add_child(HSeparator.new())
		box.add_child(g.ui.lbl("ARMOUR AND HELMETS", 8, acc))
		var lk: Dictionary = p.look()
		box.add_child(g.ui.lbl("Wearing: %s" % g.gear.worn_text(), 8, g.ui.C_TEXT))
		var by := {}                  # armour by category; "" holds clothes, packs and the rest
		for pair in g.gear.stored_pieces():
			var sl: String = pair[0]
			var kk: String = pair[1]
			var ct := Suits.cat_of(kk)
			if not by.has(ct):
				by[ct] = []
			by[ct].append({"key": "a%s:%s" % [sl, kk], "sl": sl, "k": kk, "name": str(p.info(sl, kk).get("name", kk)),
				"col": Color(Suits.CLASS_COL[p.piece_class(sl, kk)]) if g.loadout.is_gear(sl, kk) else g.ui.C_TEXT, "icon": SlotGrid.icon_for("suit:" + sl)})
		for ct in Suits.CATS.keys() + [""]:
			if not by.has(ct):
				continue
			var pt: Array = by[ct]
			if by.size() > 1 or ct != "":
				box.add_child(g.ui.lbl(str(Suits.CATS.get(ct, "Clothes, packs and other")).to_upper(), 8, g.ui.C_DIM))
			SlotGrid.add(g, box, sel, "stands" + ct, {"cells": pt.size(), "tiles": pt}, func(t):
				var sl2: String = t.sl
				var k2: String = t.k
				return {"sub": "On the stands", "acts": [["Wear", func(): g.gear.wear_stored(sl2, k2), false]]}, rebuild, 400.0)
		box.add_child(g.ui.btn("Take off armour", func():
			g.gear.store_worn("torso")
			rebuild(), str(lk.torso) == ""))
		box.add_child(g.ui.btn("Take off helmet", func():
			g.gear.store_worn("helmet")
			rebuild(), str(lk.helmet) == ""))
		if hm.is_hub():
			# room for more: another wall of guns, another pod
			var row := HFlowContainer.new()
			for k4 in Home.ARM_ORDER:
				var fk: String = k4
				var f: Dictionary = Home.ARM_FIT[fk]
				if hm.arm_count(fk) >= int(f.max):
					continue
				var why: String = hm.fit_lock(fk)
				row.add_child(g.ui.btn("Add a %s  ·  ₢%s" % [str(f.name).to_lower(), g.fmt(float(f.cost))], func():
					if hm.buy_fit(fk):
						fitted = true
						g.audio.play("upgrade", Vector2.ZERO)
					rebuild(), why != "", str(f.desc) + ("" if why == "" else "\n" + why), 8))
			box.add_child(row)
		box.add_child(g.ui.btn("Done", close))

	func close():
		if room != null and room.get("vox") != null:
			g.personal.apply_tints(room.vox)
		super()
		if fitted and room != null and room.has_method("relayout"):
			room.relayout.call_deferred()

## Ship storage: spare ship equipment (and anything kept from older saves).
class Storage extends CharPanels.Base:
	var sel := {}

	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#d9a522")

	func rebuild():
		clear()
		var hm = g.home
		heading("SHIP STORAGE", "Ship equipment you own but aren't flying with. Guns and armour are in the armoury.")
		var tl: Array = []
		for it in hm.items():
			tl.append({"key": "it%d" % tl.size(), "name": str(it.name), "sub": str(it.kind), "col": g.ui.C_TEXT, "icon": "module"})
		for e in hm.stored_equipment():
			tl.append({"key": "eq%s%d" % [str(e.slot), int(e.i)], "name": str(e.name), "sub": "%s · fit it at the workshop" % str(e.slot).capitalize(), "col": accent().lightened(0.3), "icon": "module"})
		var cap: int = maxi(int(hm.item_cap()), tl.size())
		box.add_child(g.ui.lbl("STORED  %d / %d" % [tl.size(), int(hm.item_cap())], 8, accent().lightened(0.4)))
		SlotGrid.add(g, box, sel, "store", {"cells": maxi(SlotGrid.MAX_COLS, int(ceil(cap / float(SlotGrid.MAX_COLS))) * SlotGrid.MAX_COLS), "tiles": tl}, func(t):
			return {"sub": str(t.sub), "acts": []}, rebuild, 400.0)
		if tl.is_empty():
			box.add_child(g.ui.lbl("Empty.", 8, g.ui.C_DIM))
		box.add_child(g.ui.btn("Done", close))

## Ship workshop: repairs, paint, mods and stored equipment.
class Workshop extends CharPanels.Base:
	## The paint and mods bay's counter. ship_editor.gd builds the workshop's
	## editor on it: mode "workshop" (a hub's) or "all" (an owned station's,
	## which has no paint bay of its own).
	var mode := "paint"

	func _init(game, r, m := "paint"):
		mode = m
		super(game, r)

	func accent() -> Color:
		return Color("#e0631c")

	func rebuild():
		clear()
		var hi := int(g.S.hull_id)
		heading("PAINT BAY", "Your %s in the spray booth: pick a new coat of paint." % str(g.db.hull(hi).name))
		paint_rows(hi)
		box.add_child(g.ui.btn("Done", close))

	func close():
		# a new coat shows at once on the bay's ship and the booth's
		if room != null and room.has_method("repaint"):
			room.repaint()
		super()

	func paint_rows(hi: int):
		var rf = g.purchases.refit
		box.add_child(g.ui.lbl("PAINT", 8, accent().lightened(0.4)))
		var flow := HFlowContainer.new()
		for p in rf.paints_for(hi):
			var pk: String = str(p.key)
			var cur: bool = rf.paint_of(g.S, hi) == pk
			var why: String = rf.paint_lock(hi, pk)
			var b: Button = g.ui.btn("%s %s" % [str(p.name), "" if rf.paints_owned(hi).has(pk) else "(" + g.fmt(rf.paint_price(hi, pk)) + ")"], func():
				rf.apply_paint(hi, pk)
				rebuild(), cur or why != "", why, 8)
			b.add_theme_color_override("font_color", Color(str(p.col)))
			flow.add_child(g.ui.hbox([rf.swatch(p, Vector2(8, 14)), b]))
		box.add_child(flow)

## The trophy room's pedestals.
class Trophies extends CharPanels.Base:
	var pick := 0

	func _init(game, r, i := 0):
		pick = i
		super(game, r)

	func accent() -> Color:
		return Color("#ffcf4a")

	func rebuild():
		clear()
		var tr: Array = g.home.trophies()
		heading("TROPHY ROOM", "%d trophies. Achievements, kill tallies and finished contracts earn more." % tr.size())
		if pick < tr.size():
			var tp: Dictionary = tr[pick]
			box.add_child(g.ui.title_lbl(str(tp.name).to_upper(), 16, Color("#ffcf4a")))
			box.add_child(g.ui.wrap_lbl(str(tp.desc), 8, g.ui.C_TEXT, 300))
		else:
			box.add_child(g.ui.lbl("An empty pedestal, waiting.", 8, g.ui.C_DIM))
		box.add_child(HSeparator.new())
		for tp2 in tr:
			box.add_child(g.ui.lbl("%s  ·  %s" % [str(tp2.name), str(tp2.desc)], 8, g.ui.C_DIM))
		box.add_child(g.ui.btn("Done", close))

## The hire hall: crew and your parked vehicles.
class Hire extends CharPanels.Base:
	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#8a4ad0")

	func rebuild():
		clear()
		heading("HIRE HALL", "Crew for your dropship missions, and parked vehicles for your wing.")
		var rl = g.get("roles")
		if rl != null:
			box.add_child(g.ui.lbl("CREW  (%d / %d seats)" % [rl.squad().size(), rl.seats()], 8, accent().lightened(0.4)))
			for c in rl.squad():
				box.add_child(g.ui.lbl(str(c.name), 8, g.ui.C_TEXT))
			var lock: String = rl.hire_lock()
			if lock == "Dock at a station to hire crew":
				lock = ""
			box.add_child(g.ui.btn("Hire crew: ₢%s" % g.fmt(rl.squad_fee()) if lock == "" else lock, func():
				_hire_crew()
				rebuild(), lock != ""))
		box.add_child(HSeparator.new())
		var counts: Dictionary = g.fleet.parked_counts()
		box.add_child(g.ui.lbl("PARKED AT YOUR BASE  (wing %d / %d)" % [g.fleet.wing().size(), g.fleet.wing_size()], 8, accent().lightened(0.4)))
		if counts.is_empty():
			box.add_child(g.ui.lbl("No vehicles parked.", 8, g.ui.C_DIM))
		for k in counts:
			var kind := int(k)
			box.add_child(g.ui.btn("Call a %s into your wing  (%d parked)" % [str(g.db.unit(kind).name), int(counts[k])], func():
				var n: int = g.fleet.hire(kind, 1)
				if n > 0:
					g.notify("%s joins your wing" % str(g.db.unit(kind).name), Color("#8fe07a"))
				rebuild(), g.fleet.wing().size() >= g.fleet.wing_size()))
		if not g.fleet.wing().is_empty():
			box.add_child(g.ui.btn("Send your wing home", func():
				g.fleet.send_wing_home()
				rebuild()))
		box.add_child(g.ui.btn("Done", close))

	## Your hire hall counts as a station for signing on crew.
	func _hire_crew():
		var rl = g.roles
		if rl.seats() <= 0 or rl.squad().size() >= rl.seats() or float(g.S.credits) < rl.squad_fee():
			return
		var keep: Vector2 = g.S.player
		if not g.fuel.at_station():
			g.S.player = Vector2.ZERO
		rl.hire()
		g.S.player = keep

## Firing range scores.
class RangeDesk extends CharPanels.Base:
	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#7cba2a")

	func rebuild():
		clear()
		var hm = g.home
		heading("FIRING RANGE", "Step up to the barricades, aim with the mouse and fire with F or a click.")
		box.add_child(g.ui.lbl("This session: %d hits" % int(room.range_score), 8, g.ui.C_TEXT))
		box.add_child(g.ui.lbl("Best session: %d hits" % int(hm.st().range_best), 8, g.ui.C_GOLD))
		box.add_child(g.ui.lbl("All-time hits: %d" % int(hm.st().range_hits), 8, g.ui.C_DIM))
		var gd: Dictionary = g.personal.gun()
		var gs: Dictionary = g.personal.gun_stats(gd)
		box.add_child(g.ui.lbl("%s: %d damage, %.1f shots a second, %d range" % [g.personal.gun_name(gd), int(gs.dmg), float(gs.rate), int(gs.range)], 8, g.ui.C_TEXT))
		box.add_child(g.ui.btn("Switch gun", func():
			g.personal.cycle_gun(1)
			rebuild(), g.personal.st().guns.size() <= 1))
		box.add_child(g.ui.btn("New session", func():
			room.range_score = 0
			rebuild()))
		box.add_child(g.ui.btn("Done", close))

## The ore line: stock and refining.
class Ore extends CharPanels.Base:
	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#b5653a")

	func rebuild():
		clear()
		heading("ORE PROCESSING", "The hub's crusher feeds your refineries. What's in stock:")
		var rows: Array = []
		for i in range(g.db.res_count):
			if g.db.is_money(i):
				continue
			var n := int(g.S.stock[i])
			if n > 0:
				rows.append([n, i])
		rows.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
		if rows.is_empty():
			box.add_child(g.ui.lbl("Nothing yet: deliver ore to the hub.", 8, g.ui.C_DIM))
		for r in rows.slice(0, 14):
			box.add_child(g.ui.lbl("%s  ·  %s" % [str(g.db.res(int(r[1])).name), g.fmt(float(r[0]))], 8, Color(str(g.db.res(int(r[1])).color)).lightened(0.3)))
		box.add_child(HSeparator.new())
		var bw: int = g.base.base_wi()
		var jobs := 0
		for b in g.S.worlds[bw].structures:
			if str(b.key) in ["refinery", "factory", "smelter"]:
				jobs += 1
				box.add_child(g.ui.lbl("%s: %s" % [str(g.db.struct_by_key.get(str(b.key), {}).get("name", str(b.key))), str(b.get("status", "idle"))], 8, g.ui.C_TEXT))
		if jobs == 0:
			box.add_child(g.ui.wrap_lbl("No refineries at your base yet: buy one at an exchange (Habitat Works).", 8, g.ui.C_DIM, 300))
		box.add_child(g.ui.lbl("Stores %s / %s  ·  power %d%%" % [g.fmt(float(g.industry.stock_total())), g.fmt(float(g.industry.storage_cap())), int(g.industry.power_ratio(bw) * 100.0)], 8, g.ui.C_GOLD))
		box.add_child(g.ui.btn("Done", close))
