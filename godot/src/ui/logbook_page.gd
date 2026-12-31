extends RefCounted
## Ship > Logbook: what each of your ships and guns has been through
## (careers/logbook.gd). On the left all of them, the most used first; on the
## right the one you picked, large and in 3D, its numbers, the work it did and
## its story, newest first, each line with a model of what it is about.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Models := preload("res://src/ui/page_model.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Giants := preload("res://src/planets/giants/giants.gd")
const Book := preload("res://src/careers/logbook.gd")

const LEFT := 270.0
const LINES := 12                # of the story before "Show the rest"
const HEROES := 0.42             # of the page's height for the ship or gun
## The colour of a line and, where the line has none of its own, its model.
const KINDS := {"got": [Style.GOLD, ""], "job": [Style.CYAN, "vx_int_mission_board"], "fight": [Style.EXCHANGE, ""], "battle": [Style.EXCHANGE, "vx_war_battleship"],
	"boss": [Style.WARN, "vx_find_tags"], "lost": [Style.BAD, "vx_sf_pod_on"], "back": [Style.GOOD, ""], "mend": [Style.GOOD, "vx_at_workbench"]}

var ui
var g
var tab := "ships"
var hull := -1                   # the ship on the page, -1 for the one you fly
var number := 0                  # the gun on the page, 0 for the most used
var whole := false

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

## Open the page on a ship, or on a gun.
func show_ship(i: int):
	tab = "ships"
	hull = i
	_open()

func show_gun(gd: Dictionary):
	tab = "guns"
	g.logbook.gun(gd)
	number = int(gd.log)
	_open()

func _open():
	_top()                               # first: the page is built where it was scrolled to
	ui.open("logbook")

## Another one is on the page: from its beginning.
func _top():
	whole = false
	ui.scroll.scroll_vertical = 0

## Your ships, the most used first.
func ships() -> Array:
	var l: Array = g.S.hull_owned.filter(func(i): return not g.purchases.rentals.is_rented(int(i))).map(func(i): return int(i))
	l.sort_custom(func(a, b):
		var x: float = Book.worn(g.logbook.ship(a))
		var y: float = Book.worn(g.logbook.ship(b))
		return x > y if x != y else a < b)
	return l

## Your guns, [gun, where it is], the most used first.
func guns() -> Array:
	var l: Array = g.logbook.guns()
	l.sort_custom(func(a, b):
		var x: float = Book.worn(g.logbook.gun(a[0]))
		var y: float = Book.worn(g.logbook.gun(b[0]))
		return x > y if x != y else int(a[0].log) < int(b[0].log))
	return l

func build(body: VBoxContainer):
	g.logbook.look_round()
	body = PageStage.page(ui, body)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	body.add_child(cols)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = LEFT
	list.add_theme_constant_override("separation", 6)
	cols.add_child(list)
	var top := HBoxContainer.new()
	for k in [["ships", "Ships"], ["guns", "Guns"]]:
		var b: Button = ui.btn(k[1], func():
			tab = k[0]
			_top())
		var on: bool = tab == k[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, on))
		if on:
			b.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT))
		b.set_meta("tab", k[0])
		top.add_child(b)
	list.add_child(top)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	var w: float = ui.content_size().x - 26.0 - LEFT - 14.0
	if tab == "ships":
		var all := ships()
		if not all.has(hull):
			hull = int(g.S.hull_id) if all.has(int(g.S.hull_id)) else int(all[0]) if not all.is_empty() else -1
		for i in all:
			var m := PageStage.hull(g, i, {"room": 1.0})
			list.add_child(_row(m, str(g.db.hull(i).name), g.logbook.ship(i), i == hull, i == all[0], Color(str(g.db.hull(i).get("color", "#7fd9e6"))), func():
				hull = i
				_top()))
		if hull >= 0:
			_ship(right, w)
	else:
		var all := guns()
		if all.is_empty():
			right.add_child(ui.wrap_lbl("You have no gun just now. The next one gets a book of its own.", 8, Style.DIM, w))
			return
		if not all.any(func(e): return int(e[0].log) == number):
			number = int(all[0][0].log)
		for e in all:
			var gd: Dictionary = e[0]
			list.add_child(_row(_gun(gd), g.personal.gun_name(gd), g.logbook.gun(gd), int(gd.log) == number, is_same(gd, all[0][0]), _gun_col(gd), func():
				number = int(gd.log)
				_top()))
			if int(gd.log) == number:
				_gun_page(right, e, w)

func _gun(gd: Dictionary) -> Dictionary:
	return Models.pic("vx_gun_" + str(gd.get("key", "pistol")) + GunMods.tag(gd))

func _gun_col(gd: Dictionary) -> Color:
	return Color(g.personal.RARITY_COL[clampi(int(gd.get("r", 0)), 0, 3)])

## A ship or gun in the list. most: it is the one you use most.
func _row(m: Dictionary, title: String, b: Dictionary, on: bool, most: bool, col: Color, pick: Callable) -> Control:
	var jobs := Book.num(b, "jobs")
	var downs := Book.num(b, "downs")
	var what: Array = []
	if jobs > 0:
		what.append(Book.many(jobs, "job", "jobs"))
	if downs > 0:
		what.append("%s %s" % [g.fmt(downs), "shot down" if tab == "ships" else "put down"])
	var used := most and Book.worn(b) >= 5.0
	var c := Page.card(ui, LEFT, {"model": m.model, "spec": m.spec, "px": Vector2(82, 52), "col": Style.ACCENT if on else col, "title": title,
		"sub": "  ·  ".join(what) if not what.is_empty() else "Nothing written yet", "lines": [["Your favourite", Style.GOLD]] if used else []})
	if on:
		var s := Page.box(Style.ACCENT)
		s.border_color = Color(Style.ACCENT, 0.9)
		s.bg_color = Color(0.12, 0.27, 0.36, 0.75)
		c.add_theme_stylebox_override("panel", s)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.set_meta("pick", title)
	var at := [Vector2.INF]              # a drag scrolls the page, a tap picks
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				at[0] = e.global_position
			elif e.global_position.distance_to(at[0]) < 12.0:
				pick.call()
				g.audio.play("tick", Vector2.ZERO)
				ui.refresh())
	return c

func _ship(box: VBoxContainer, w: float):
	var h: Dictionary = g.db.hull(hull)
	var b: Dictionary = g.logbook.ship(hull)
	var tint := Color(str(h.get("color", "#e3e8ee"))).lightened(0.2)
	var m := PageStage.hull(g, hull, {"glow": Color(tint, 0.7), "room": 0.9})
	_hero(box, m, tint, str(h.name), "%s  ·  %s" % [str(h.brand), str(h.role)], b, w)
	var mins := float(b.n.get("mins", 0.0))
	var tiles: Array = [["JOBS", str(Book.num(b, "jobs")), -1.0, Style.CYAN], ["SHIPS SHOT DOWN", g.fmt(Book.num(b, "downs")), -1.0, Style.EXCHANGE], ["BIG FIGHTS", str(Book.num(b, "big")), -1.0, Style.EXCHANGE],
		["TIME IN FLIGHT", "%d min" % int(mins) if mins < 60.0 else "%.1f h" % (mins / 60.0), -1.0, Style.GOOD], ["LOST AND REBUILT", str(Book.num(b, "lost")), -1.0, Style.BAD if Book.num(b, "lost") > 0 else Style.DIM]]
	_story(box, b, tiles, m, w)

func _gun_page(box: VBoxContainer, e: Array, w: float):
	var gd: Dictionary = e[0]
	var b: Dictionary = g.logbook.gun(gd)
	var m := _gun(gd)
	var col := _gun_col(gd)
	m.spec = (m.spec as Dictionary).merged({"glow": Color(col, 0.7), "room": 0.8}, true)
	_hero(box, m, col, g.personal.gun_name(gd), "%s  ·  %s" % [str(g.personal.WEAPONS.get(str(gd.key), {}).get("maker", "")), e[1]], b, w)
	_story(box, b, [["JOBS", str(Book.num(b, "jobs")), -1.0, Style.CYAN], ["PUT DOWN", g.fmt(Book.num(b, "downs")), -1.0, Style.EXCHANGE], ["BOSSES BEATEN", str(Book.num(b, "bosses")), -1.0, Style.WARN]], m, w)

## The ship or gun on its projector, with its name and where you got it.
func _hero(box: VBoxContainer, m: Dictionary, col: Color, title: String, sub: String, b: Dictionary, w: float):
	var show := Control.new()
	show.custom_minimum_size = Vector2(0, clampf(ui.content_size().y * HEROES, 170.0, 300.0))
	box.add_child(PageStage.plate(show, col))
	var pic := PageStage.showpiece(m.model, m.spec, Vector2.ZERO)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 190                 # clear of its name
	show.add_child(pic)
	var name_: Label = ui.title_lbl(title.to_upper(), 32 if title.length() < 16 else 16, Color.WHITE)
	if title.length() >= 16:
		name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_.custom_minimum_size.x = w * 0.55
	var words: Array = [name_, ui.lbl(sub, 8, col)]
	var got: Array = (b.log as Array).filter(func(l): return str(l.k) == "got")
	if not got.is_empty():
		words.append(ui.wrap_lbl(str(got[0].s), 8, Style.GOLD, 250.0))
		if when(got[0]) != "":
			words.append(ui.wrap_lbl(when(got[0]), 8, Style.DIM, 250.0))
	var v: VBoxContainer = ui.vbox(words)
	v.position = Vector2(12, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show.add_child(v)

## "Kepler Reach  ·  30 Dec 2026"
static func when(l: Dictionary) -> String:
	return "  ·  ".join([str(l.get("at", "")), Giants.date(float(l.t)) if int(l.t) > 0 else ""].filter(func(x): return x != ""))

func _story(box: VBoxContainer, b: Dictionary, tiles: Array, m: Dictionary, w: float):
	var row := Page.tiles(ui, tiles, 110.0)
	for c in row.get_children():
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	if not (b.jobs as Dictionary).is_empty():
		var f := Page.flow()
		var ks: Array = b.jobs.keys()
		ks.sort_custom(func(x, y): return int(b.jobs[x]) > int(b.jobs[y]))
		for k in ks:
			f.add_child(Page.chip(ui, "%s  %d" % [str(Book.Museum.WORKS[k].name), int(b.jobs[k])], Style.CYAN))
		box.add_child(f)
	box.add_child(ui.header("Its story"))
	var log: Array = (b.log as Array).duplicate()
	log.reverse()
	if log.size() <= 1:
		box.add_child(ui.wrap_lbl("The rest is still to be written. Jobs, big fights and close calls go in here by themselves.", 8, Style.DIM, w))
	var n := log.size() if whole else mini(LINES, log.size())
	for i in range(n):
		var l: Dictionary = log[i]
		ui.later(box, func(): return _line(l, m, w, i == n - 1 and n == log.size()))
	if n < log.size():
		var more: Button = ui.btn("Show the rest (%d)" % (log.size() - n), func(): whole = true)
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(more)

## One line of the story: its model on the thread that runs down the page.
func _line(l: Dictionary, own: Dictionary, w: float, last: bool) -> Control:
	var k: Array = KINDS.get(str(l.k), KINDS.job)
	var col: Color = k[0]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(Strand.new(col, last))
	var name_ := str(l.get("m", k[1]))
	var pic: Dictionary = {"model": name_, "spec": Models.Ware.WORN.duplicate()} if name_.begins_with("helmet:") else Models.pic(name_) if name_ != "" else {"model": own.model, "spec": (own.spec as Dictionary).merged({"room": 0.95}, true)}
	var slot := PageStage.slot(pic.model, {"glow": Color(col, 0.45), "hover": h}.merged(pic.spec), Vector2(76, 50))
	var plate := PageStage.plate(slot, col)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(plate)
	var v: VBoxContainer = ui.vbox([ui.wrap_lbl(str(l.s), 8, Color.WHITE, w - 126.0)])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if when(l) != "":
		v.add_child(ui.lbl(when(l), 8, Style.DIM))
	h.add_child(v)
	return h

## The thread down the left of the story, with a stone for each line.
class Strand extends Control:
	var col: Color
	var last: bool

	func _init(c: Color, end: bool):
		col = c
		last = end
		custom_minimum_size = Vector2(16, 58)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var m := Vector2(8, size.y * 0.5)
		draw_line(Vector2(8, 0), Vector2(8, m.y if last else size.y + 12.0), Color(Style.NEON, 0.45), 2.0)
		draw_rect(Rect2(m - Vector2(5, 5), Vector2(10, 10)), Style.INK)
		draw_rect(Rect2(m - Vector2(4, 4), Vector2(8, 8)), col)
