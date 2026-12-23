extends "res://src/stations/creator.gd"
## The armour bench in your base's workshop: every helmet, core and pair of
## legs you own as a picture with its Mk and what the next one costs. Pick
## any piece, worn or not, to see it on you with its numbers before and
## after; raise it one Mk, straight to Mk III, or do your whole suit at once.
## The character screen (creator.gd) does the stage and the pictures; the
## upgrades themselves are personal.gd upgrade().

const PAGES := [["worn", "Wearing"], ["all", "All"], ["helmet", "Helmets"], ["torso", "Cores"], ["legs", "Legs"]]

var page := "worn"

func _init(game, r):
	super(game, r, "bench")
	tools.get_child(tools.get_child_count() - 1).visible = false      # no random faces here
	if not pieces().any(can_rise):
		page = "all"               # nothing on you can go higher: show what can
		if pieces().any(can_rise):
			pick_tab("all")
		else:
			page = "worn"

func icon_name() -> String:
	return "armour"

func can_rise(o: Dictionary) -> bool:
	return g.personal.upgrade_price(o.slot, o.key) > 0.0

func kiosk_tabs() -> Array:
	return PAGES

func kiosk_tab() -> String:
	return page

func pick_tab(id: String):
	page = id
	drop_try()
	rebuild()
	scroll.scroll_vertical = 0

## Tells creator.gd how to picture the tiles: heads for helmets, else bodies.
func section() -> String:
	return "helmet" if page == "helmet" else "sets"

func is_worn(slot: String, key: String) -> bool:
	return str(g.personal.look().get(slot, "")) == key

## Every piece on this page: those that can go higher first, cheapest first.
func pieces() -> Array:
	var p = g.personal
	var out: Array = []
	for sl in Suits.SLOTS:
		if page in Suits.SLOTS and page != sl:
			continue
		for k in p.st().owned.get(sl, []):
			var key := str(k)
			if p.mk_of(sl, key) <= 0 or (page == "worn" and not is_worn(sl, key)):
				continue
			out.append({"slot": sl, "key": key, "name": str(p.info(sl, key).name).get_slice(" Mk ", 0), "item": {"kind": sl, "key": key}, "owned": true})
	if page != "worn":
		var cost := func(o):
			var c: float = p.upgrade_price(o.slot, o.key)
			return c if c > 0.0 else INF
		out.sort_custom(func(a, b): return cost.call(a) < cost.call(b))
	return out

## What it costs to take a piece from its Mk to another.
func price_to(slot: String, key: String, mk: int) -> float:
	var now: int = g.personal.mk_of(slot, key)
	return maxf(0.0, float(Suits.piece(slot, key, mk).price) - float(Suits.piece(slot, key, now).price)) if now > 0 else 0.0

func state_of(o: Dictionary) -> Array:
	var c: float = g.personal.upgrade_price(o.slot, o.key)
	if c <= 0.0:
		return ["Mk III, done", Style.GOOD]
	return ["%s  ·  next %s CR" % [Suits.TIER_NAMES[g.personal.mk_of(o.slot, o.key)], g.fmt(c)], Style.GOLD if float(g.S.credits) >= c else g.ui.C_DIM]

func pick(o: Dictionary):
	g.audio.play("tick", Vector2.ZERO)
	choose(o)
	rebuild()

func choose(o: Dictionary):
	sel = (o.item as Dictionary).duplicate()
	try_on = {} if is_worn(o.slot, o.key) else {str(o.slot): str(o.key)}

func rebuild():
	if stage == null:
		_build_stage()
	var at := scroll.scroll_vertical
	clear()
	heading(str(MODES.bench.title), "Pick a piece to see what the next Mk gives it. Its look never changes.")
	tiles = []
	cells = []
	var os := pieces()
	if sel.is_empty() and not os.is_empty():
		var up: Array = os.filter(can_rise)
		choose(up[0] if not up.is_empty() else os[0])
	g.personal.apply_tints(room.vox if room != null and room.get("vox") != null else stage.vox)
	dress()
	if os.is_empty():
		box.add_child(para("You are not wearing any armour that can be upgraded. Look under All for what you own." if page == "worn"
			else "You own no armour that can be upgraded yet. The armour shop sells it, and people you beat drop it.", g.ui.C_DIM))
	else:
		_tiles(os)
	if not sel.is_empty():
		_detail()
	_whole_suit()
	scroll.set_deferred("scroll_vertical", at)

## The piece you picked: its numbers now and after, and the buttons.
func _detail():
	var p = g.personal
	var sl := str(sel.kind)
	var key := str(sel.key)
	var mk: int = p.mk_of(sl, key)
	var now: Dictionary = Suits.piece(sl, key, mk)
	var top := mk >= Suits.MK_MAX
	var next: Dictionary = now if top else Suits.piece(sl, key, mk + 1)
	var last: Dictionary = Suits.piece(sl, key, Suits.MK_MAX)
	var kids: Array = [Kiosk.caps(g, str(now.name).to_upper(), Style.WHITE)]
	var gr := GridContainer.new()
	gr.columns = 2 if top else (3 if mk + 1 >= Suits.MK_MAX else 4)
	gr.add_theme_constant_override("h_separation", 26)
	var cols: Array = [now] if top else ([now, last] if mk + 1 >= Suits.MK_MAX else [now, next, last])
	gr.add_child(g.ui.lbl("", 8, g.ui.C_DIM))
	for i in range(cols.size()):
		gr.add_child(g.ui.lbl("%s%s" % [Suits.TIER_NAMES[int(cols[i].tier)], " (now)" if i == 0 else ""], 8, g.ui.C_DIM if i == 0 else Style.WHITE))
	for st in [["Health", "hp", 1.0, ""], ["Armour", "cut", 100.0, "%"], ["Shield", "shield", 1.0, ""], ["Pack slots", "pockets", 1.0, ""]]:
		if float(last[st[1]]) <= 0.0:
			continue
		gr.add_child(g.ui.lbl(str(st[0]), 8, g.ui.C_TEXT))
		for i in range(cols.size()):
			var v: float = float(cols[i][st[1]]) * float(st[2])
			var up: bool = v > float(now[st[1]]) * float(st[2]) + 0.01
			gr.add_child(g.ui.lbl(("%.1f" % v).trim_suffix(".0") + str(st[3]), 8, Style.GOOD if up else g.ui.C_TEXT))
	kids.append(gr)
	if sl == "torso":
		kids.append(para("Perk: %s. The same at every Mk.%s" % [Suits.perk_text(key), Suits.whole_text(key)], g.ui.C_DIM))
	actions.add_child(plate(accent(), kids))
	if top:
		actions.add_child(para("This piece is as good as it gets.", Style.GOOD))
	else:
		_buy("Raise to %s" % Suits.TIER_NAMES[mk + 1], [[sl, key]], mk + 1, true)
		if mk + 1 < Suits.MK_MAX:
			_buy("Straight to Mk III", [[sl, key]], Suits.MK_MAX, false)
	if not is_worn(sl, key):
		action("Put it on", func():
			p.wear(sl, key)
			g.audio.play("tick", Vector2.ZERO)
			try_on = {}
			rebuild(), false, "", false)

## One bar for everything you wear, when more than one piece can go up.
func _whole_suit():
	var list: Array = []
	for sl in Suits.SLOTS:
		var key := str(g.personal.look().get(sl, ""))
		if g.personal.upgrade_price(sl, key) > 0.0:
			list.append([sl, key])
	if page == "worn" and list.size() > 1:
		_buy("All %d pieces you wear to Mk III" % list.size(), list, Suits.MK_MAX, false)

func _buy(text: String, list: Array, mk: int, lit: bool):
	var c := 0.0
	for e in list:
		c += price_to(e[0], e[1], mk)
	var short := float(g.S.credits) < c
	# the reason goes on the bar itself: three bars of small print hide the list
	var b := action("%s: %s CR%s" % [text, g.fmt(c), "  (you have %s)" % g.fmt(float(g.S.credits)) if short else ""], func(): raise(list, mk), short, "", lit)
	b.set_meta("raise", [list, mk])

## Take every piece in the list up to a Mk, all or nothing.
func raise(list: Array, mk: int) -> bool:
	var c := 0.0
	for e in list:
		c += price_to(e[0], e[1], mk)
	if c <= 0.0 or float(g.S.credits) < c:
		return false
	for e in list:
		while g.personal.mk_of(e[0], e[1]) < mk and g.personal.upgrade(e[0], e[1]):
			pass
	g.audio.play("upgrade", Vector2.ZERO)
	rebuild()
	return true
