extends "res://src/stations/char_panels.gd".Base
## The yard office at The Works (line_deck.gd): what to do to which of your
## ships, and what the old freight line earns. Rules: galaxy/old_line.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

var line := "works"
var tab := "yard"
var ship := -1
var part := ""                  # the upgrade picked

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
		var marks: int = g.line.fits(i).reduce(func(n, k): return n + g.ups.level(k, i), 0)
		box.add_child(Kiosk.list_row(g, str(g.db.hull(i).name), "Damaged" if g.line.hurt(i) else "%d of %d upgrade marks" % [marks, g.line.fits(i).size() * 5], Color("#ffb060") if g.line.hurt(i) else Style.DIM, accent(), i == ship, func():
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
	box.add_child(para("The same upgrades any station fits%s." % (", for half the credits" if g.line.way(line) == 1 else ", on a ship you don't have to fly here"), Style.DIM))
	var can: Array = g.line.fits(ship)
	if not can.has(part):
		part = str(can[0])
	for k in can:
		var u: Dictionary = g.ups.def(k)
		box.add_child(Kiosk.list_row(g, str(u.name), "Mark %d of %d · %s" % [g.ups.level(k, ship), int(u.max), str(u.desc).get_slice(" per mark", 0) + " a mark"], Style.TEXT, accent(), k == part, func():
			part = k
			_again()))
	var nm := str(g.ups.def(part).name)
	if g.ups.maxed(part, ship):
		action("%s: fully upgraded" % nm, func(): pass, true)
		return
	var need: Dictionary = g.ups.mats(part, ship)
	if not need.is_empty():
		box.add_child(para("Takes %s." % ", ".join(need.keys().map(func(r): return "%d %s" % [int(need[r]), str(g.db.res(int(r)).name)])), Style.DIM))
	var why: String = g.line.fit_lock(ship, part)
	action("%s, mark %d: %s CR" % [nm, g.ups.level(part, ship) + 1, g.fmt(g.line.fit_cost(ship, part))], func():
		if g.line.fit(ship, part):
			g.audio.play("build", Vector2.ZERO)
			g.notify("%s fitted to the %s" % [nm, g.db.hull(ship).name], Color("#8fe07a"))
		rebuild(), why != "", why)

## A row was picked: the list stays where it was.
func _again():
	g.audio.play("tick", Vector2.ZERO)
	var y := scroll.scroll_vertical
	rebuild()
	scroll.set_deferred("scroll_vertical", y)

func _line():
	var n: int = g.line.opened().size()
	_caps("%d OF %d STATIONS OPEN" % [n, g.line.COUNT])
	box.add_child(para("A lane runs from here to your home base: one jump, no fuel, no toll, and nobody else flies it.", Style.TEXT))
	var h: int = mini(g.line.haulers().size(), g.line.SHIPS_MAX * n)
	box.add_child(para("%s CR a minute, waiting for you at home. %d of your own freight ships work the line. It has room for %d." % [g.fmt(g.line.rate() * 60.0), h, g.line.SHIPS_MAX * n], Style.WHITE))
	if h == 0:
		box.add_child(para("Own a hauler or a freighter you aren't flying and it earns out here by itself.", Style.DIM))
	box.add_child(para("Earned so far: %s CR." % g.fmt(float(g.line.st().earned)), Style.DIM))
