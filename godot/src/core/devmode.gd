extends Node
## Developer mode: a switch in Settings > Developer that opens up the game
## for testing in any build, including the released ones (no launch flags
## needed). Off by default; the switch is kept in the settings file, not the
## save, so it stays on across games until you turn it off.
##
## While it is on:
##   Settings > Developer   the cheat panel (F8 opens it from anywhere)
##   F9 / F10 / Shift+F10   the galaxy dev tools (devtools.gd): atlas graph,
##                          economy and faction inspectors, galaxy speed, skip
## Jump straight to (dev_jump.gd): bosses, giant beasts, missions, story
##   chapters and places, always in the test game: a copy of your save kept in
##   a file of its own (save.gd TEST_PATH). start_test() makes it, end_test()
##   goes back to your real game as you left it.
## The panel: credits, materials, every ship, a free instant jump to any
## system, the whole map charted, top standing with every faction, repair and
## refuel, god mode (no damage, fuel never runs out), skip the guided start.
## Cheats change the save you are in like play does; outside the test game
## nothing is undone when the mode is switched off.

const DevTools = preload("res://src/core/devtools.gd")
const Jump = preload("res://src/core/dev_jump.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const KEY := "dev_mode"
const GOD := "dev_god"
const COL := Color("#7fd4ff")
const WARN := Color("#ff8a4a")

var g
var pick_si := 0                 # system the jump picker shows
var pick_hull := -1              # hull the ship picker shows
var pick := {}                   # category: the row its jump picker shows
var pick_tier := 0               # 0: as designed, 1-5
var pick_kit := "auto"
var pick_set := 0
var pick_gun := 0
var jump
var tag: Label                   # "TEST GAME", over everything

func _init(game):
	g = game
	name = "DevMode"
	jump = Jump.new(game)

func _ready():
	if g.smoke:
		return
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	tag = g.ui.lbl("TEST GAME", 8, COL)
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.offset_top = 4
	layer.add_child(tag)
	_sync_tag()

func _sync_tag():
	if tag != null:
		tag.visible = testing()

func on() -> bool:
	return bool(g.settings.get(KEY, false))

## No damage taken, in a ship or on foot, and fuel never runs out.
func god() -> bool:
	return on() and bool(g.settings.get(GOD, false))

# --------------------------------------------------------------- test game

## Playing the test game, not your own save?
func testing() -> bool:
	return bool(g.settings.get(g.saver.TEST, false))

## From here on you play a copy. Your own save is written first, as it is now.
func start_test() -> bool:
	if testing():
		return true
	if not g.smoke and not g.no_save:
		if not g.saver.save(g.saver.PATH) or not g.saver.save(g.saver.TEST_PATH):
			g.notify("Dev: the test game couldn't be saved, so nothing was changed", WARN)
			return false
	g.settings[g.saver.TEST] = true
	if not g.smoke:
		g.saver.save_settings()
	_sync_tag()
	g.notify("Test game started. Your own save is safe: go back to it in Settings > Developer", COL)
	return true

## Back to your own game, as you left it.
func end_test():
	if not testing():
		return
	g.save_now()
	g.settings[g.saver.TEST] = false
	g.saver.save_settings()
	_sync_tag()
	reload()

## Load whichever save is being played, from the start.
func reload():
	if g.smoke:
		return
	g.resetting = true             # nothing more is written on the way out
	g.get_tree().reload_current_scene.call_deferred()

## A jump waits for this load to finish (game.gd): no title screen.
func arriving() -> bool:
	return not g.smoke and not Jump.pending.is_empty()

func resume():
	if testing():
		jump.resume()
	else:
		Jump.pending = {}

## Turn the mode on or off; the galaxy dev tools come and go with it.
func set_on(v: bool):
	g.settings[KEY] = v
	if not v:
		g.settings[GOD] = false
	g.saver.save_settings()
	sync_tools()
	g.notify("Developer mode " + ("ON: Settings > Developer, F8 opens it" if v else "OFF"), COL)
	if not v:
		end_test()

## Make or drop the galaxy dev tools to match the mode. A --devtools launch
## keeps them whatever the switch says.
func sync_tools():
	if g.smoke:
		return
	var want: bool = on() or DevTools.wanted(OS.get_cmdline_user_args())
	if want and g.devtools == null:
		g.devtools = DevTools.new(g)
		g.add_child(g.devtools)
	elif not want and g.devtools != null:
		g.devtools.queue_free()
		g.devtools = null

func _unhandled_input(e: InputEvent):
	if on() and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F8:
		open_panel()
		get_viewport().set_input_as_handled()

func open_panel():
	g.ui.settings_page = "dev"
	g.ui.open("settings")

func _process(_dt: float):
	if g.smoke or g.S.is_empty() or not god():
		return
	keep_fuelled()

# ------------------------------------------------------------------ cheats

func add_credits(x: float):
	g.earn(x)
	g.notify("Dev: +%s CR" % g.fmt(x), COL)

func add_materials(n: int):
	for i in range(int(g.db.res_count)):
		g.S.stock[i] = int(g.S.stock[i]) + n
	g.notify("Dev: +%d of every material" % n, COL)

func hull_count() -> int:
	return int(g.db.data.HULLS.size())

## Own every hull (capital ships too).
func own_all_hulls():
	for i in range(hull_count()):
		if not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
	g.notify("Dev: you own every ship (%d)" % hull_count(), COL)

## Hulls the ship picker offers: everything but capitals, which are flown
## from their own bays (flagship.gd).
func flyable() -> Array:
	var out: Array = []
	for i in range(hull_count()):
		if g.get("flagship") == null or not g.flagship.is_capital(i):
			out.append(i)
	return out

## Switch to a hull at once, wherever you are (owning it first).
func fly(i: int) -> bool:
	if not g.S.hull_owned.has(i):
		g.S.hull_owned.append(i)
	if int(g.S.hull_id) == i:
		return true
	if g.purchases.select_hull(i):
		g.notify("Dev: now flying the %s" % str(g.db.hull(i).name), COL)
		return true
	return false

## Chart every system: map, lanes and planets open.
func reveal_map():
	_chart()
	g.notify("Dev: the whole galaxy is charted", COL)

func _chart():
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 2, "dev")
		g.progress.open_system(si)

## Everywhere open and the tutorial out of the way, for the jumps.
func open_galaxy():
	_chart()
	g.S.unlocked = g.db.planets.size()
	g.guided.skip()

## Why a free jump can't happen right now, or "".
func jump_lock() -> String:
	if g.get("exchange") != null and g.exchange.inside():
		return "Undock first"
	if g.get("landing") != null and (g.landing.landed() or g.landing.busy()):
		return "Take off first"
	if g.scenes != null and (g.scenes.in_mode() or g.scenes.busy()):
		return "Get back to your ship's view first"
	return ""

## Free, instant jump to a system's station planet: no fuel, toll, gate or
## drive spool. The system is charted on the way.
func teleport(si: int) -> bool:
	var why := jump_lock()
	if why != "":
		g.notify("Dev: " + why, Color("#ff8a4a"))
		return false
	g.galaxy.reveal(si, 2, "dev")
	g.progress.open_system(si)
	var wi: int = g.universe.station_planet(si)
	if wi < 0:
		wi = int(g.galaxy.sys(si).first)
	if wi == int(g.S.current):
		g.notify("Dev: already in %s" % str(g.db.systems[si].name), COL)
		return false
	if g.get("gates") != null:
		g.gates.trip = {}
	return g.travel(wi)

## Top standing with every faction you know.
func max_reputation():
	var n := 0
	for k in g.reputation.keys():
		if g.reputation.known(k):
			g.reputation.change(k, 1000.0, "dev")
			n += 1
	g.notify("Dev: top standing with %d factions" % n, COL)

func keep_fuelled():
	if g.get("fuel") != null:
		g.S.fuel = g.fuel.cap()
	if g.get("universe") != null:
		g.universe.st().drive = g.universe.DRIVE_TANK

func repair_refuel():
	if g.get("pilot") != null:
		for k in g.pilot.SUBSYSTEMS:
			g.pilot.st().sub[k] = 1.0
	if g.get("damage") != null:
		g.damage.repaired()
	keep_fuelled()
	g.notify("Dev: ship repaired and refuelled", COL)

## Health, medpens, grenades and magazines, where you stand.
func heal():
	var ps: Dictionary = g.personal.st()
	ps.medpens = maxi(int(ps.medpens), 5)
	ps.grenades = maxi(int(ps.grenades), 4)
	g.loadout.restock(false)
	var room = g.scenes.mode_node if g.scenes != null else null
	if room != null and is_instance_valid(room) and room.get("player") is Dictionary and room.player.has("hp") and room.get("dead") != true:
		room.player.hp = g.personal.max_hp()
	g.notify("Dev: healed and restocked", COL)

func toggle_god():
	g.settings[GOD] = not bool(g.settings.get(GOD, false))
	g.saver.save_settings()
	g.notify("Dev: god mode " + ("ON" if god() else "OFF"), COL)

# ------------------------------------------------------------------- panel

## Settings > Developer.
## A full siege of the system you are in (galaxy/titans.gd), its owner against
## the Vharr, or the Rustbanners against the Vharr.
## `great` brings both motherships (galaxy/mother_siege.gd), else the titans.
func start_siege(great := false) -> Dictionary:
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	var def := str(gs.owner.get(str(si), ""))
	if def == "" or def == "none":
		def = "concord"
	if gs.contested.has(str(si)):
		g.notify("Dev: there is a battle here already", COL)
		return {}
	gs.owner[str(si)] = def
	gs.strength[str(si)] = 125.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "rust" if def == "vharr" else "vharr", "def": def, "s": 130.0, "from": si, "t": 0.0}
	var e: Dictionary = g.gevents.open(si)
	if e.is_empty():
		gs.contested.erase(str(si))
		g.notify("Dev: no room for a battle in this system", COL)
		return {}
	e.siege = true
	e.giants = great
	g.gevents.join(int(e.id), def)
	g.set_waypoint(e.p)
	g.notify("Dev: full siege by %s, waypoint set" % str(g.db.planets[int(e.wi)].name), COL)
	return e

func build(ui):
	var b: VBoxContainer = ui.body
	b.add_child(ui.setting_row("Developer mode", "Opens up the game for testing: jumps and cheats below, F8 opens this page from anywhere, F9 and F10 run the galaxy dev tools. Cheats change the save you are in.", ui.switch(on(), func():
		set_on(not on())
		ui.refresh())))
	if not on():
		return
	var row := func(label: String, desc: String, btns: Array) -> void:
		b.add_child(ui.setting_row(label, desc, ui.hbox(btns)))
	b.add_child(ui.setting_row("Test game", "You are in the test game: nothing here touches your own save. Going back loads it as you left it, and the test game is dropped." if testing() else "You are in your own game. Start a copy to test in; jumping anywhere below starts one for you.",
		ui.btn("Back to my game" if testing() else "Start a test game", func():
			if testing():
				end_test()
			else:
				start_test()
				ui.refresh(), false, "", 8)))
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("Jump straight to"))
	var kits: Array = Jump.KITS.keys()
	row.call("Difficulty and gear", "For any jump below", [
		ui.option(["As designed"] + Array(Jump.Tiers.NAMES), pick_tier, func(k): pick_tier = k),
		ui.option(Jump.KITS.values(), kits.find(pick_kit), func(k): pick_kit = str(kits[k]))])
	for c in Jump.CATS:
		var cat := str(c[0])
		var rows: Array = jump.list(cat)
		pick[cat] = clampi(int(pick.get(cat, 0)), 0, rows.size() - 1)
		row.call(str(c[1]), str(c[2]), [ui.option(rows.map(func(x): return x[1]), int(pick[cat]), func(k): pick[cat] = k),
			ui.btn("Go", func(): jump.go({"cat": cat, "key": rows[int(pick[cat])][0], "tier": pick_tier, "kit": pick_kit}), false, "", 8)])
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("On foot"))
	var sets: Array = Suits.SETS.keys()
	row.call("Armour", "Any set, whole, on you now", [ui.option(sets.map(func(k): return str(Suits.SETS[k].name)), pick_set, func(k): pick_set = k), ui.btn("Wear it", func():
		jump.wear_set(str(sets[pick_set]))
		g.notify("Dev: wearing %s" % str(Suits.SETS[sets[pick_set]].name), COL), false, "", 8)])
	var guns: Array = GunData.WEAPONS.keys()
	row.call("Guns", "Any gun, top grade, in place of the one you carry of its size", [ui.option(guns.map(func(k): return str(GunData.WEAPONS[k].name)), pick_gun, func(k): pick_gun = k), ui.btn("Take it", func():
		jump.take_gun(str(guns[pick_gun]), 3)
		g.notify("Dev: %s in hand" % str(GunData.WEAPONS[guns[pick_gun]].name), COL), false, "", 8)])
	row.call("Heal and restock", "Full health, medpens, grenades and magazines", [ui.btn("Fix me up", func(): heal(), false, "", 8)])
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("Money and materials"))
	row.call("Credits", "Paid in like earnings", [
		ui.btn("+100k", func(): add_credits(100000.0), false, "", 8),
		ui.btn("+1M", func(): add_credits(1000000.0), false, "", 8),
		ui.btn("+100M", func(): add_credits(100000000.0), false, "", 8)])
	row.call("Materials", "Every ore, part and good in your base stock", [
		ui.btn("+100 each", func(): add_materials(100), false, "", 8),
		ui.btn("+1000 each", func(): add_materials(1000), false, "", 8)])
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("Ships"))
	row.call("Every ship", "Own all %d hulls, capitals included" % hull_count(), [ui.btn("Own them all", func(): own_all_hulls(), false, "", 8)])
	var hulls := flyable()
	if pick_hull < 0 or not hulls.has(pick_hull):
		pick_hull = int(g.S.hull_id) if hulls.has(int(g.S.hull_id)) else int(hulls[0])
	var hopt: OptionButton = ui.option(hulls.map(func(i): return "%s  (%s)" % [str(g.db.hull(i).name), str(g.db.hull(i).get("cls", ""))]), hulls.find(pick_hull), func(k): pick_hull = int(hulls[k]))
	row.call("Fly a ship", "Switch at once, wherever you are; your hold has to fit", [hopt, ui.btn("Fly it", func():
		fly(pick_hull)
		ui.refresh(), false, "", 8)])
	row.call("Repair and refuel", "Hull, subsystems, thruster and drive fuel", [ui.btn("Fix up", func(): repair_refuel(), false, "", 8)])
	row.call("War charge", "Fills the bar for your ultimate", [ui.btn("Fill it", func(): g.ults.add(g.ults.FULL), false, "", 8)])
	row.call("God mode", "No damage in your ship or on foot, and fuel never runs out", [ui.switch(god(), func():
		toggle_god()
		ui.refresh())])
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("Galaxy"))
	row.call("Chart everything", "Every system, lane and planet on your map", [ui.btn("Reveal map", func(): reveal_map(), false, "", 8)])
	var names: Array = []
	for si in range(g.db.systems.size()):
		names.append(str(g.db.systems[si].name))
	pick_si = clampi(pick_si, 0, maxi(0, names.size() - 1))
	var sopt: OptionButton = ui.option(names, pick_si, func(k): pick_si = k)
	row.call("Full siege", "Starts a war battle in this system with the giant warships in it, and joins you to the defenders", [ui.btn("Start it", func():
		start_siege()
		ui.refresh(), false, "", 8), ui.btn("With motherships", func():
		start_siege(true)
		ui.refresh(), false, "", 8)])
	var lock := jump_lock()
	row.call("Jump anywhere", lock if lock != "" else "Instant and free: no fuel, toll, gate or spool", [sopt, ui.btn("Jump", func():
		teleport(pick_si)
		ui.refresh(), lock != "", "", 8)])
	row.call("Top standing", "Highest rank with every faction you know, so their contracts open", [ui.btn("Max reputation", func(): max_reputation(), false, "", 8)])
	if g.devtools != null:
		var speeds: Array = DevTools.SPEEDS
		row.call("Galaxy speed", "Runs faction strategy, the economy and freight faster (F10)", [ui.option(speeds.map(func(x): return "%dx" % int(x)), maxi(0, speeds.find(g.devtools.speed)), func(k): g.devtools.set_speed(float(speeds[k]))),
			ui.btn("Skip 1 hour", func():
				var t: int = g.devtools.skip(DevTools.SKIP)
				g.notify("Dev: galaxy skipped 1 h (%d ms)" % t, COL), false, "Shift+F10", 8)])
	b.add_child(ui.spacer(6))
	b.add_child(ui.header("Progress"))
	row.call("Guided start", "End the opening now" if g.guided.active() else "Already finished", [ui.btn("Skip it", func():
		g.guided.skip()
		ui.refresh(), not g.guided.active(), "", 8)])
