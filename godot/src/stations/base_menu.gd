extends "res://src/stations/char_panels.gd".Base
## The base menu (shop_terminal key, T or pad D-pad up, from anywhere in your
## base): every service the base has on one screen, with what needs you now.
## A row opens the service where you stand; "Go" walks you to it instead.
## What only works in person (your bed) is walked to either way.
## Services are the room's stations (home_base.gd), so a new module's turn up
## here by themselves once ROWS names their kind.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Reach := preload("res://src/stations/base_reach.gd")

## Heading -> [[station kind, name, what it is for], ...]
const ROWS := {
	"COMMAND": [["ops", "Missions", "Contracts you can take now"], ["map", "Galaxy map", "Plan where to go next"],
		["planner", "Base planner", "Add rooms, change the theme"], ["hire", "Hire hall", "Crew, haulers and drones"]],
	"YOUR SHIPS": [["workshop", "Ship editor", "Parts, guns, mods and repairs"], ["hterm", "Hangar terminal", "Pick the ship you fly"],
		["paint", "Paint bay", "Repaint your ship"], ["craft", "Crafting bench", "Ship mods, parts and missiles"]],
	"YOU": [["armoury", "Armoury", "Guns and suits you keep here"], ["suitbench", "Armour bench", "Raise armour to Mk III"],
		["mirror", "Wardrobe", "Change how you look"], ["galley", "Kitchen", "Cook a meal"], ["hydro", "Garden", "Pick food packs"],
		["bunk", "Bed", "Sleep to heal; you wake here"], ["range", "Firing range", "Training and target practice"], ["tank", "Fish tank", "Feed, stock and restyle it"],
		["records", "Record player", "Choose what plays at home"],
		["cards", "Games table", "Play Broadside, the card game of two fleets"],
		["curator", "Museum", "The curator: digs, the collection and the till"]],
	"CARGO": [["cargo", "Cargo control", "Move cargo between ship, bay and stations"], ["storage", "Ship storage", "Spare ship parts"],
		["ore", "Ore line", "Stock and refining"], ["lab_book", "Your lab", "Batches, and what they need"]],
}
const IN_PERSON := ["bunk"]

func accent() -> Color:
	return Style.NEON

func icon_name() -> String:
	return "home"

func station(kind: String):
	for s in room.stations:
		if str(s.kind) == kind:
			return s
	return null

## What a service has waiting for you, or "".
func news(kind: String) -> String:
	match kind:
		"workshop":
			var c: float = g.home.repair_cost()
			return "Repairs due: ₢%s" % g.fmt(c) if c > 0.0 else ""
		"suitbench":
			var n := 0
			for sl in Suits.SLOTS:
				for k in g.personal.st().owned.get(sl, []):
					var pr: float = g.personal.upgrade_price(sl, str(k))
					if pr > 0.0 and pr <= float(g.S.credits):
						n += 1
			return "%d upgrade%s you can afford" % [n, "" if n == 1 else "s"] if n > 0 else ""
		"hydro":
			var r := int(g.home.st().pantry)
			return "%d ripe" % r if r > 0 else ""
		"curator":
			return "The till holds ₢%s" % g.fmt(floorf(float(g.museum.st().till))) if float(g.museum.st().till) >= 100.0 else ""
		"lab_book":
			var done: Array = g.ownlab.ORDER.filter(func(k): return g.ownlab.ready(k))
			return "%d batch%s to store" % [done.size(), "" if done.size() == 1 else "es"] if not done.is_empty() else ""
		"bunk":
			return "You are injured" if float(g.roles.injury()) > 0.0 else ""
	return ""

func rebuild():
	clear()
	heading("BASE MENU", "Everything your base does, from wherever you stand.")
	for head in ROWS:
		var on: Array = ROWS[head].filter(func(r): return station(r[0]) != null)
		if on.is_empty():
			continue
		box.add_child(Kiosk.caps(g, head, accent().lightened(0.35)))
		for r in on:
			var kind: String = r[0]
			var nw := news(kind)
			var b: Button = Kiosk.list_row(g, str(r[1]), nw if nw != "" else str(r[2]), Style.GOLD if nw != "" else g.ui.C_DIM, accent(), false, func(): use(kind))
			b.icon = Style.icon(str(Reach.ICONS.get(kind, "alert")), Style.GOLD if nw != "" else accent(), 2)
			b.add_theme_constant_override("h_separation", 10)
			b.set_meta("service", kind)
			var go: Button = g.ui.btn("Go", func(): walk(kind), false, "Walk there", 8)
			go.custom_minimum_size.x = 44.0
			row([b, go])

	if room.decor_ui != null and room.decor_ui.decor() != null:
		box.add_child(Kiosk.caps(g, "DECOR", accent().lightened(0.35)))
		var d = room.decor_ui.decor()
		var n: int = d.inventory().size()
		var line := "%d piece%s to place" % [n, "" if n == 1 else "s"] if n > 0 else "Move or take back what you have placed"
		var b2: Button = Kiosk.list_row(g, "Decorate", "%s  ·  station specials %d of %d" % [line, d.specials(), d.keys_in("keepsake").size()], g.ui.C_DIM, accent(), false, decorate)
		b2.icon = Style.icon("home", accent(), 2)
		b2.add_theme_constant_override("h_separation", 10)
		b2.set_meta("service", "decorate")
		box.add_child(b2)

func decorate():
	close()
	room.modal = null
	room.decor_ui.enter()

## Open a service from here.
func use(kind: String):
	if IN_PERSON.has(kind):
		walk(kind)
		return
	var s = station(kind)
	close()
	room.modal = null
	room.near = s
	room.interact()

func walk(kind: String):
	var s = station(kind)
	close()
	room.modal = null
	if not room.reach.go(s):
		g.notify("No clear way there from here", Color("#ff8a4a"))
