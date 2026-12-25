extends "res://src/stations/char_panels.gd".Base
## The yard office at The Works (line_deck.gd): what to do to which of your
## ships, and what the old freight line earns. Rules: galaxy/old_line.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Refit := preload("res://src/core/refit.gd")

var line := "works"
var tab := "yard"
var ship := -1
var part := ""                  # the modification picked

func _init(game, r):
	line = r.line
	super(game, r)

func leave_text() -> String:
	return "Leave"

func accent() -> Color:
	return g.yards.COL

func icon_name() -> String:
	return "build"

func standing() -> String:
	return "Open to everybody" if g.line.way(line) == 0 else "Yours alone"

func kiosk_tabs() -> Array:
	return [["yard", "YOUR SHIPS"], ["line", "THE LINE"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(k: String):
	tab = k
	rebuild()

func _caps(text: String):
	box.add_child(Kiosk.caps(g, text, accent().lightened(0.35)))

func rebuild():
	clear()
	var s: Dictionary = g.line.STATIONS[line]
	heading(str(s.runs).to_upper(), str(s.name))
	if tab == "line":
		_line()
	else:
		_yard()

## The ships you own that a yard may touch.
func mine() -> Array:
	return (g.S.hull_owned as Array).map(func(h): return int(h)).filter(func(h): return not g.purchases.rentals.is_rented(h))

func _yard():
	var own := mine()
	if not own.has(ship):
		ship = int(g.S.hull_id) if own.has(int(g.S.hull_id)) else (int(own[0]) if not own.is_empty() else -1)
	box.add_child(para("Pick a ship. It doesn't matter where you left it, the line will fetch it.", Style.TEXT))
	for i in own:
		var have: Array = Refit.works_of(g.S, i).have
		box.add_child(Kiosk.list_row(g, str(g.db.hull(i).name), "Damaged" if g.line.hurt(i) else "%d of %d fitted" % [have.size(), Refit.WORKS_ON], Color("#ffb060") if g.line.hurt(i) else Style.DIM, accent(), i == ship, func():
			ship = i
			_again()))
	if ship < 0:
		return
	_caps(str(g.db.hull(ship).name).to_upper())
	if g.line.hurt(ship):
		var why: String = g.line.mend_lock(ship)
		action("Mend it: %s CR" % g.fmt(g.line.mend_cost(ship)), func():
			if g.line.mend(ship):
				g.audio.play("purchase", Vector2.ZERO, -4.0)
				g.notify("The %s is whole again" % g.db.hull(ship).name, Color("#8fe07a"))
			rebuild(), why != "", why)
	var have: Array = Refit.works_of(g.S, ship).have
	for k in have:
		box.add_child(para("Fitted: %s" % Refit.works_line(k), Style.WHITE))
	if have.size() >= Refit.WORKS_ON:
		box.add_child(para("That's all three. They stay in the hull for good.", Style.DIM))
		return
	_caps("ROOM FOR %d MORE" % (Refit.WORKS_ON - have.size()))
	box.add_child(para("What goes in stays in, so take your time.", Style.DIM))
	var can: Array = g.line.fits(ship)
	if not can.has(part):
		part = str(can[0]) if not can.is_empty() else ""
	for k in can:
		box.add_child(Kiosk.list_row(g, str(Refit.WORKS[k].name), str(Refit.WORKS[k].does), Style.TEXT, accent(), k == part, func():
			part = k
			_again()))
	if part == "":
		return
	var why: String = g.line.fit_lock(ship, part)
	action("Fit %s: %s CR" % [str(Refit.WORKS[part].name).to_lower(), g.fmt(g.line.fit_cost(ship))], func():
		if g.line.fit(ship, part):
			g.audio.play("build", Vector2.ZERO)
			g.notify("%s fitted to the %s" % [Refit.WORKS[part].name, g.db.hull(ship).name], Color("#8fe07a"))
		rebuild(), why != "", why)

## A row was picked: the list stays where it was.
func _again():
	g.audio.play("tick", Vector2.ZERO)
	var y := scroll.scroll_vertical
	rebuild()
	scroll.set_deferred("scroll_vertical", y)

func _line():
	var n: int = g.line.opened().size()
	_caps("%d OF 8 STATIONS OPEN" % n)
	box.add_child(para("A lane runs from here to your home base: one jump, no fuel, no toll, and nobody else flies it.", Style.TEXT))
	var h: int = mini(g.line.haulers().size(), g.line.SHIPS_MAX * n)
	box.add_child(para("%s CR a minute, waiting for you at home. %d of your own freight ships work the line. It has room for %d." % [g.fmt(g.line.rate() * 60.0), h, g.line.SHIPS_MAX * n], Style.WHITE))
	if h == 0:
		box.add_child(para("Own a hauler or a freighter you aren't flying and it earns out here by itself.", Style.DIM))
	box.add_child(para("Earned so far: %s CR." % g.fmt(float(g.line.st().earned)), Style.DIM))
