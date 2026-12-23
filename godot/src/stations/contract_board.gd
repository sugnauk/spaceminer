extends RefCounted
## Contract board kiosk (v0.92): the Contract Hub counter, the atrium's big
## contract board and the Back Room, in the same terminal style as the
## Security office and the station shops (src/ui/kiosk.gd, CharPanels.Base).
## Before v0.92 these opened the Wristlink's Contracts app full screen.
##
## Tabs (Q / E): BOARD (open work, grouped by career, each row a stripe in
## its career's colour), ACTIVE (your jobs) and RECORD (how each mission
## type has gone, plus the combat ladder). The picked job's card sits above
## the action bars: where, difficulty, your record and the reward as a big
## gold figure, then ACCEPT (Enter), PIN / ROUTE and ABANDON.
##
## Every job comes from the Contracts app (g.contracts_app.entries()), so the
## board and the app always agree. key "legal" shows everything but Back
## Room work; "illegal" shows only Back Room work.
##
## Task 7.2: where a station sells hidden route charts (galaxy/finds.gd,
## Gallows Rock's Back Room and the Crossroads board), a CHARTS tab lists
## them by the region they run through, never by their ends.
##
## Task 7.3: at a station with an information broker (careers/brokers.gd)
## the tab is INTEL: the broker's stock (passage charts, surveys, region
## site charts, market readings) and what it would pay for your intel.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Tiers := preload("res://src/careers/tiers.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const App := preload("res://src/ui/app_contracts.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

## Career order down the BOARD tab.
const RUN_W := 380.0              # the run card, inside the panel
const ORDER := ["combat", "mining", "cargo", "onfoot", "crew", "salvage", "backroom"]

class Board extends "res://src/stations/char_panels.gd".Base:
	var key := "legal"
	var tab := "board"
	var sel := ""
	var show_locked := false
	var stage                  # the rows' 3D models, over the list
	var card_stage             # the picked job's, on its card

	func _init(game, r, k := "legal"):
		key = k
		super(game, r)

	func icon_name() -> String:
		return "jobs"

	func accent() -> Color:
		return Color("#d0902a") if key == "illegal" else Color("#3a8fd8")

	func standing() -> String:
		return Kiosk.standing_text(g)

	func kiosk_tabs() -> Array:
		var t: Array = [["board", "BOARD"], ["active", "ACTIVE"]]
		if key == "legal":
			t.append(["record", "RECORD"])
		if broker() != "" or tab == "intel":
			t.append(["intel", "INTEL"])
		elif not charts().is_empty() or tab == "charts":
			t.append(["charts", "CHARTS"])
		return t

	func broker() -> String:
		return g.brokers.here() if g.get("brokers") != null else ""

	## The information broker's desk (7.3): buy, then sell.
	func build_intel():
		var b := broker()
		if b == "":
			box.add_child(para("No information broker works this station.", Style.DIM))
			return
		var B = g.brokers
		box.add_child(section(B.name_of(b).to_upper()))
		var pk: String = g.people.of_broker(b) if g.get("people") != null else ""
		if pk != "":
			var bonus := int(roundf((g.people.broker_mult(b) - 1.0) * 100.0))
			box.add_child(para("Run by %s. %s%s" % [g.people.name_of(pk), g.people.def(pk).line,
				"  Pays you %d%% more as a regular." % bonus if bonus > 0 else ""], Style.TEXT))
		box.add_child(para("Charts, surveys, site charts and market readings, bought and sold. A broker pays once for any piece of intel, less the more brokers already have it, and nothing for what it sold you.", Style.DIM))
		var stock: Array = B.stock(b)
		actions.add_child(section("FOR SALE"))
		if stock.is_empty():
			actions.add_child(para("Nothing you don't already know.", Style.DIM))
		for it in stock:
			var kind := str(it.kind)
			var id := str(it.id)
			var price := float(it.price)
			var poor := float(g.S.credits) < price
			action("%s: %s CR" % [str(it.title), g.fmt(price)], func():
				var why: String = B.buy(b, kind, id)
				if why != "":
					g.notify(why, Style.BAD)
				else:
					g.audio.play("collect", Vector2.ZERO)
				rebuild(), poor, "Not enough credits" if poor else "Buy", not poor)
		var offers: Array = B.offers(b)
		actions.add_child(section("THEY WOULD BUY"))
		if offers.is_empty():
			actions.add_child(para("Nothing you know is worth anything to this broker. Chart new systems, find hidden passages and places, or bring fresh market prices from afar.", Style.DIM))
			return
		var total := 0.0
		for o in offers:
			total += float(o.value)
		action("Sell everything: +%s CR" % g.fmt(total), func():
			B.sell_all(b)
			g.audio.play("collect", Vector2.ZERO)
			rebuild(), false, "Sell all %d" % offers.size(), true)
		for o in offers.slice(0, 12):
			var r: Dictionary = o.rec
			action("%s: +%s CR" % [str(o.label), g.fmt(float(o.value))], func():
				B.sell(r, b)
				g.audio.play("collect", Vector2.ZERO)
				rebuild(), false, "Sell", true)

	func charts() -> Array:
		return g.finds.charts_here() if g.get("finds") != null else []

	## Hidden route charts for sale here (7.2).
	func build_charts():
		var list := charts()
		if list.is_empty():
			box.add_child(para("No charts for sale here now. Anything this broker had, you already know.", Style.DIM))
			return
		box.add_child(section("PASSAGE CHARTS"))
		box.add_child(para("A chart puts a hidden route on your map and the route planner. What it costs you on the way through, you find out when you fly it.", Style.DIM))
		for c in list:
			var id := str(c.id)
			var price := float(c.price)
			var poor := float(g.S.credits) < price
			action("%s: %s CR" % [g.finds.chart_title(c), g.fmt(price)], func():
				var why: String = g.finds.buy(id)
				if why != "":
					g.notify(why, Style.BAD)
				else:
					g.audio.play("collect", Vector2.ZERO)
				rebuild(), poor, "Not enough credits" if poor else "Buy the chart", not poor)

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		sel = ""
		rebuild()

	## Jobs this board shows: Back Room work on the illegal board only.
	func jobs() -> Array:
		var ca = g.get("contracts_app")
		if ca == null:
			return []
		var out: Array = []
		for e in ca.entries():
			if (str(e.cat) == "backroom") != (key == "illegal"):
				continue
			if (tab == "active") != bool(e.active):
				continue
			out.append(e)
		return out

	func place() -> String:
		var si := int(g.db.system_of(int(g.S.current)))
		if g.get("universe") == null:
			return ""
		return "%s · %s space" % [str(g.universe.station_name(si)), str(g.universe.security_name(si))]

	## The first lit, enabled bar, also inside an action pair (Enter).
	func primary() -> Button:
		for c in actions.find_children("*", "Button", true, false):
			if not (c as Button).disabled and bool(c.get_meta("lit", false)) and not c.is_queued_for_deletion():
				return c
		return null

	func section(text: String) -> Label:
		return Kiosk.caps(g, text, accent().lightened(0.35))

	func rebuild():
		clear()
		if stage == null:
			stage = Stage3D.new(g)
			scroll.remove_child(box)
			var both := Stage3D.under(stage, box, true)
			both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(both)
		stage.begin()
		_fill()
		stage.finish()

	func _fill():
		heading("BACK ROOM" if key == "illegal" else "CONTRACT BOARD", place())
		var gr = g.get("ground")
		if key == "illegal" and gr != null and gr.hidden_lock() != "":
			box.add_child(plate(Style.BAD, [Kiosk.caps(g, "CLOSED TO YOU", Style.BAD), para(str(gr.hidden_lock()) + ". The fixer's jobs show here once they deal with you.", Style.TEXT)]))
			return
		if tab == "charts":
			build_charts()
			return
		if tab == "intel":
			build_intel()
			return
		if tab == "record":
			g.contracts_app.build_record(box)
			g.contracts_app.build_ladder(box)
			return
		var list: Array = _sorted(jobs())
		var open: Array = list.filter(func(e): return not App.is_locked(e))
		var locked: Array = list.filter(func(e): return App.is_locked(e))
		var shown: Array = open + (locked if show_locked else [])
		var keys: Array = shown.map(func(e): return str(e.key))
		if sel == "" or not keys.has(sel):
			sel = str(keys[0]) if not keys.is_empty() else ""
		if open.is_empty():
			box.add_child(para("You have no jobs on the go. Take one from the BOARD tab." if tab == "active" else
				"Nothing you can take here right now. New work is posted every few minutes.", Style.DIM))
		var last := ""
		var pick: Dictionary = {}
		for e in shown:
			if tab == "board" and str(e.cat) != last and not App.is_locked(e):
				last = str(e.cat)
				box.add_child(section(str(App.CATS[e.cat][0])))
			if App.is_locked(e) and last != "_locked":
				last = "_locked"
				box.add_child(section("LOCKED"))
			box.add_child(App.stripe_row(g, e, str(e.key) == sel, func():
				sel = str(e.key)
				g.audio.play("tick", Vector2.ZERO)
				rebuild(), stage))
			if str(e.key) == sel:
				pick = e
		if not locked.is_empty():
			var fb: Button = g.ui.btn(("Hide the %d locked job%s" if show_locked else "Show %d locked job%s") % [locked.size(), "" if locked.size() == 1 else "s"], func():
				show_locked = not show_locked
				rebuild(), false, "Jobs that need a better ship, more standing or a free slot", 8)
			fb.flat = true
			fb.set_meta("locked_fold", locked.size())
			box.add_child(fb)
		detail(pick)

	## Sort: by career down the board, so each career gets one header.
	func _sorted(list: Array) -> Array:
		var out := list.duplicate()
		out.sort_custom(func(a, b): return ORDER.find(str(a.cat)) < ORDER.find(str(b.cat)))
		return out

	## The picked job's card and its bars, under the list.
	func detail(e: Dictionary):
		if e.is_empty():
			return
		var ca = g.contracts_app
		var cat: Array = App.CATS[e.cat]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		# desktop: pinned above the bars; touch, and a run's long card: at the
		# end of the list (scrolls)
		if card_stage == null or not is_instance_valid(card_stage):
			card_stage = Stage3D.new(g)
		card_stage.begin()
		var both := Stage3D.under(card_stage, card, true)
		if g.touch or e.has("run"):
			box.add_child(both)
		else:
			actions.add_child(both)
		# what it is about, in 3D beside its title and story
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		card.add_child(top)
		var named: bool = e.get("gm") is Dictionary and e.gm.has("named")
		top.add_child(App.hero(g, card_stage, e, Vector2(200, 200 if named else 150)))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(words)
		words.add_child(Kiosk.caps(g, "%s · %s" % [str(cat[0]), "ACTIVE" if e.active else "ON OFFER"], (cat[1] as Color).lightened(0.2)))
		var t: Label = g.ui.title_lbl(str(e.title).to_upper(), 16, Style.WHITE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.custom_minimum_size.x = 80.0
		words.add_child(t)
		if str(e.desc) != "":
			words.add_child(para(str(e.desc), Style.TEXT))
		if e.has("run"):
			card.add_child(App.RunCard.build(g, str(e.run), RUN_W))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 1)
		var rows: Array = []
		if str(e.where) != "":
			rows.append(["Where", str(e.where), Style.TEXT])
		var ti := int(e.get("tier", -1))
		if ti >= 0:
			var ex: String = str(e.get("expect", ""))
			if ex == "":
				ex = str(Tiers.GEAR_TEXT[ti]) if bool(e.get("foot", false)) else str(Tiers.SHIP_TEXT[ti])
			rows.append(["Difficulty", "%s · expects %s" % [Tiers.name_of(ti), ex.to_lower()], Tiers.col_of(ti)])
		var rec: String = ca.record_text(str(e.get("log", "")))
		if rec != "":
			rows.append(["Your record", rec, Style.DIM])
		for r in rows:
			grid.add_child(Kiosk.caps(g, str(r[0]).to_upper(), Style.DIM))
			var v: Label = para(str(r[1]), r[2])
			grid.add_child(v)
		if not rows.is_empty():
			card.add_child(grid)
		var pay := HBoxContainer.new()
		pay.add_theme_constant_override("separation", 8)
		pay.add_child(Kiosk.caps(g, "REWARD", Style.DIM))
		var parts: Array = App.reward_parts(str(e.reward))
		var sum := str(parts[0]) if not parts.is_empty() else str(e.reward)
		var wares := App.reward_tiles(g, card_stage, e)
		if wares != null:
			parts.erase(g.db.mats_text(e.job.reward.items))
		var note: Label = g.ui.lbl("paid on completion" if parts.size() < 2 else " · ".join(parts.slice(1)), 8, Style.DIM)
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.clip_text = true
		pay.add_child(note)
		pay.add_child(g.ui.title_lbl(sum, 16, Style.GOLD))
		card.add_child(pay)
		if wares != null:
			card.add_child(wares)
		card_stage.finish()
		if str(e.lock) != "" and (not e.active or e.has("run")):
			card.add_child(para(str(e.lock), Style.BAD))
		var k: String = str(e.key)
		var pin_text := "Unpin" if ca.pinned(k) else "Pin to tracker"
		var pin := func():
			ca.toggle_pin(k)
			rebuild()
		if e.accept is Callable:
			var acc: Callable = e.accept
			var a := action("Accept: %s" % sum, func():
				acc.call()
				g.audio.play("collect", Vector2.ZERO)
				rebuild())
			var p2 := action(pin_text, pin, false, "", false)
			if not g.touch:
				action_pair(a, p2)
		elif e.active:
			var bars: Array = []
			for x in e.get("extra", []) if e.has("run") else []:
				var f: Callable = x[1]
				action(str(x[0]), func():
					f.call()
					rebuild(), false, "", bars.is_empty() and str(x[0]).begins_with("START"))
			if e.route is Callable:
				var rt: Callable = e.route
				var mark: Dictionary = g.marks.by_key(k) if g.get("marks") != null else {}
				bars.append(action("Route", func():
					if not mark.is_empty():
						g.marks.track(k)
					close()
					rt.call()))
			bars.append(action(pin_text, pin, false, "", bars.is_empty()))
			if bars.size() == 2 and not g.touch:
				action_pair(bars[0], bars[1])
			if e.abandon is Callable:
				var ab: Callable = e.abandon
				action("Abandon", func():
					ab.call()
					rebuild(), false, "", false)
		else:
			action("Accept", func(): pass, true)
