extends "res://src/stations/char_panels.gd".Base
## The desk of a station of the old freight line (line_deck.gd). The Works: what
## to do to which of your ships. The Trade House: the ore it brings home for
## you. The Gatehouse: its boats, its beds and the last find it heard of. All: what the line earns. Rules: galaxy/old_line.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

var line := "works"
var tab := "yard"
var ship := -1
var part := ""                  # the upgrade picked

func _init(game, r):
	line = r.line
	tab = {"trade": "ore", "gate": "help"}.get(line, "yard")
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
	return [{"trade": ["ore", "YOUR ORE"], "gate": ["help", "HELP"]}.get(line, ["yard", "YOUR SHIPS"]), ["line", "THE LINE"]]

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
	elif line == "trade":
		_ore()
	elif line == "gate":
		_help()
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

func _ore():
	box.add_child(para("Leave ore at any station and the line brings it to your base's cargo bay, free. You sell it yourself, when and where you like.", Style.TEXT))
	box.add_child(para("A boat goes every %d minutes and carries %d crates%s." % [roundi(g.line.HAUL_T / 60.0), g.line.load_cells(), "" if g.line.way(line) == 0 else ", twice what it would with strangers' ore aboard"], Style.DIM))
	var all: Array = g.line.ore_at()
	_caps("ORE YOU LEFT")
	if all.is_empty():
		box.add_child(para("Nothing is waiting. Unload ore into a station's storage and it shows here.", Style.DIM))
	for o in all:
		var off: bool = g.line.held(o.place)
		box.add_child(Kiosk.list_row(g, str(o.name), "%s units · %s" % [g.fmt(o.units), "stays there" if off else "coming home"], Style.DIM if off else Color("#8fe07a"), accent(), false, func():
			g.line.hold(o.place, not off)
			_again()))
	if not all.is_empty():
		box.add_child(para("Pick a station to leave its ore where it is, or to have it fetched again.", Style.DIM))
	_caps("YOUR BASE")
	var way: int = g.line.on_way()
	box.add_child(para("%d of %d crate spaces taken%s." % [g.cbay.used("base"), g.cbay.cells("base"), ", with %s units on the way" % g.fmt(way) if way > 0 else ""], Style.WHITE))
	if g.cbay.used("base") >= g.cbay.cells("base"):
		box.add_child(para("The bay is full, so the boats wait. Nothing is lost.", Color("#ffb060")))
	box.add_child(para("Brought home so far: %s units." % g.fmt(int(g.line.st().get("hauled", 0))), Style.DIM))

func _help():
	_caps("YOU AND YOUR CREW")
	var pens: int = int(g.personal.st().medpens)
	var hurt: Array = g.line.hurt_crew()
	box.add_child(para("%d of %d health shots on your belt. %s" % [pens, int(g.personal.MEDPEN_MAX), "Nobody in your crew is hurt." if hurt.is_empty() else "Hurt: %s." % ", ".join(hurt.map(func(c): return str(c.name)))], Style.TEXT))
	var why: String = g.line.patch_lock()
	action("Patch everybody up: free", func():
		if g.line.patch_up():
			g.audio.play("purchase", Vector2.ZERO, -4.0)
			g.notify("Patched up, and your belt is full", Color("#8fe07a"))
		rebuild(), why != "", why)
	_caps("THE BOATS")
	box.add_child(para("When you are losing a fight, %s come to you, wherever you are. The rescue ship closes your hull while it flies beside you." % ("two boats" if g.line.boats() == 2 else "three boats"), Style.TEXT))
	var w: float = g.line.boats_wait()
	box.add_child(para("They are in their houses, fuelled and ready." if w <= 0.0 else "Just back from a call. Ready again in %d minutes." % ceili(w / 60.0), Color("#8fe07a") if w <= 0.0 else Style.DIM))
	_caps("WHAT SHE HEARD")
	var q: Dictionary = g.line.tip()
	if q.is_empty():
		box.add_child(para("Nothing yet. When somebody lets slip where something rare lies, she calls you and marks it on your chart.", Style.DIM))
		return
	var si: int = g.db.system_of(int(q.wi))
	box.add_child(para("%s off %s, in %s. Nobody else has been there." % [g.line.tip_name(q), str(g.db.planets[int(q.wi)].name), str(g.db.systems[si].name)], Style.WHITE))
	var here: bool = si == g.db.system_of(int(g.S.current))
	action("Plot a course", func():
		g.galaxy.plan_dest(si)
		g.audio.play("tick", Vector2.ZERO)
		g.notify("Course plotted to %s" % str(g.db.systems[si].name), accent())
		rebuild(), here, "It is in this system")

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
	if g.line.run_way() >= 0:
		box.add_child(para("The whole line flies together now, and %s." % ("carries twice as much for everybody" if g.line.run_way() == 0 else "your own freight ships carry twice as much"), Color("#8fe07a")))
	if h == 0:
		box.add_child(para("Own a hauler or a freighter you aren't flying and it earns out here by itself.", Style.DIM))
	box.add_child(para("Earned so far: %s CR." % g.fmt(float(g.line.st().earned)), Style.DIM))
