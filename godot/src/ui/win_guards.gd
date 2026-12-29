extends RefCounted
## Ships on guard: the first section of Corp > Fleet. Which of your
## ships watch your stations and who flies them (careers/guards.gd).

const UI := preload("res://src/ui/ui.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Models := preload("res://src/ui/page_model.gd")
const PageStage := preload("res://src/ui/page_stage.gd")

static var ship := -1          # what the pickers show
static var pilot := -1
static var spot := -1

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build():
	var gd = g.guards
	ui.body.add_child(ui.header("Ships on guard"))
	ui.body.add_child(Page.intro(ui, "Leave a ship you aren't flying at one of your stations with somebody from your crew at the controls. They fight off raids and invasions until you call them home."))
	var at := Page.grid(ui, 330.0, 3)
	ui.body.add_child(at)
	var cur := int(g.S.current)
	var here: Array = gd.stations()
	if not here.has(cur):
		here = here + [cur]          # batteries can stand at any planet you are at
	for wi in here:
		var own: bool = g.colonies.stage(wi) > 0
		at.add_child(Page.card(ui, Page.cell_w(at), {"px": Vector2(100, 76), "title": gd.place(wi), "tag": "%d of %d ships" % [gd.at(wi).size(), gd.slots(wi)] if gd.stations().has(wi) else "",
			"sub": "%s. Gun batteries: %d of %d%s" % [str(g.colonies.TEMPLATES[g.colonies.template(wi)].name) if own else ("Your home base" if wi == g.base.base_wi() else "Where you are"), gd.batteries(wi), gd.battery_cap(wi), ", building %d" % gd.building(wi) if gd.building(wi) > 0 else ""],
			"acts": [ui.btn("Build battery  ₢" + g.fmt(gd.battery_cost()), func(): gd.build_battery(wi); ui.refresh(), gd.battery_lock(wi) != "", "A point-defence battery by the station, best against small ships. Needs " + g.db.mats_text(gd.battery_mats()) + ("" if gd.battery_lock(wi) == "" else ". " + gd.battery_lock(wi)), 8)]}.merged(Models.of("colony", g.colonies.template(wi) if own else "balanced"))))
	ui.body.add_child(ui.hbox([ui.check_btn("Rebuild lost batteries", bool(gd.st().auto), func(on): gd.st().auto = on)]))
	var gr := Page.grid(ui, 330.0, 3)
	for e in gd.list():
		gr.add_child(_tile(e, Page.cell_w(gr)))
	ui.body.add_child(gr)
	var ships: Array = gd.ships()
	var people: Array = gd.pilots()
	var spots: Array = gd.stations().filter(func(wi): return gd.lock(wi) == "")
	var why := ""
	if spots.is_empty():
		why = "Every place at your stations is taken."
	elif ships.is_empty():
		why = "You need a second ship: the one you fly and your first ship stay with you."
	elif people.is_empty():
		why = "You need somebody fit from your crew to fly it. People looking for work sit in station bars."
	if why != "":
		ui.body.add_child(ui.lbl("  " + why, 8, ui.C_DIM))
		return
	ship = ship if ships.has(ship) else int(ships[0])
	pilot = pilot if people.any(func(c): return int(c.id) == pilot) else int(people[0].id)
	spot = spot if spots.has(spot) else int(spots[0])
	ui.body.add_child(ui.hbox([
		ui.option(ships.map(func(i): return str(g.db.hull(i).name)), ships.find(ship), func(i): ship = int(ships[i])),
		ui.lbl("flown by", 8, ui.C_DIM),
		ui.option(people.map(func(c): return "%s, %d★" % [str(c.name), int(g.bonds.stars(c))]), people.map(func(c): return int(c.id)).find(pilot), func(i): pilot = int(people[i].id)),
		ui.lbl("at", 8, ui.C_DIM),
		ui.option(spots.map(func(wi): return "%s, %d of %d there" % [gd.place(wi), gd.at(wi).size(), gd.slots(wi)]), spots.find(spot), func(i): spot = int(spots[i])),
		ui.btn("Stand guard", func(): gd.post(ship, pilot, spot); ui.refresh(), false, "", 8)]))

func _tile(e: Dictionary, w: float) -> PanelContainer:
	var h: Dictionary = g.db.hull(int(e.hull))
	var s: Dictionary = g.guards.ship_of(e)
	var c: Dictionary = g.crew.by_id(int(e.crew))
	var m := PageStage.hull(g, int(e.hull), {"room": 0.94})
	return Page.tile(ui, w, 128.0, {"model": m.model, "spec": m.spec, "col": Color(str(h.get("color", "#888888"))).lightened(0.25), "title": str(h.name),
		"tag": g.guards.place(int(e.wi)), "tag_col": ui.C_GOLD, "sub": "Flown by %s" % str(c.get("name", "nobody")),
		"chips": [["Hull %d%%" % int(100.0 * float(s.get("hp", 0.0)) / maxf(1.0, g.combat.hp_cap(s))) if not s.is_empty() else "On the way", ui.C_GOOD], ["%d shot down" % int(s.get("kills", 0)), ui.C_CYAN]],
		"acts": [ui.btn("Call home", func(): g.guards.recall(int(e.id)); ui.refresh(), false, "", 8)]})
