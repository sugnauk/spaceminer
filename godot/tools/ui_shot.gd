extends SceneTree
## Dev tool: screenshots Wristlink pages, settings pages and the flight HUD
## on a mid-game save (credits, a few guns and armour pieces, cargo aboard).
##   xvfb-run -a godot --path godot -s res://tools/ui_shot.gd -- out_dir page [page ...]
## A page is any ui.open() id (inventory, c_all, galaxy, settings ...),
## "hud" (flying, no window), "hud_fight" (weapons free, toasts piled up), or "set:<page>" for a settings page
## (audio, display, access, controls, game), "loot" for a searched body
## (the loot panel), "fac:<page>" for a Factions page (rep, standing, trade, tech). "<page>@<px>" scrolls the window down first.
## Saves out_dir/<page>.png.

var game: Node
var frame := 0
var out := "/tmp/ui_shots"
var pages: Array = []
var step := 0
var wait := 0
var pending_drop := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	for i in range(1, args.size()):
		pages.append(args[i])
	if pages.is_empty():
		pages = ["hud", "inventory"]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 48200.0
	# a lived-in kit: a second big gun, a spare, a few armour pieces, cargo
	var p = g.personal
	p.add_gun("rifle", 2)
	p.add_gun("shotgun", 1)
	p.add_gun("revolver", 3)
	for sl in ["torso", "legs", "helmet"]:
		p.grant(sl, "marine")
		p.wear(sl, "marine")
	p.grant("pack", "fieldpack")
	p.wear("pack", "fieldpack")
	g.loadout.fit_guns()
	g.loadout.pack_add("chip", 6)
	g.loadout.pack_add("cell", 2)
	g.loadout.pack_add("suit:helmet:scav", 1)
	g.personal.st().grenades = 2

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 40:
		_setup()
		return false
	if frame < 40:
		return false
	if wait > 0:
		wait -= 1
		if pending_drop and wait == 60:
			pending_drop = false
			var room = game.scenes.mode_node
			if room != null:
				game.dropped.drop("gun:x", 1, {"from": "ready", "i": 0})
				game.dropped.drop("chip", 3)
				game.dropped.drop("suit:helmet:scav", 1)
				room.player.p += Vector2(14, 6)
		if wait == 0:
			var nm: String = str(pages[step]).replace(":", "_")
			root.get_texture().get_image().save_png("%s/%s.png" % [out, nm])
			print("saved ", nm)
			step += 1
			if step >= pages.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	var pg: String = pages[step]
	var ui = game.ui
	ui.close()
	var scroll := 0
	if pg.contains("@"):
		scroll = int(pg.get_slice("@", 1))
		pg = pg.get_slice("@", 0)
	if pg == "hud":
		pass
	elif pg.begins_with("fac:"):
		ui.dip_page(pg.trim_prefix("fac:"))
		ui.open("factions")
	elif pg == "market":
		# a few ores found, so the price cards show
		for i in range(6):
			game.S.discovered[str(i)] = true
		ui.open("market")
	elif pg == "hud_fight":
		# weapons free with a laser and a cannon, missiles spent, a pile of toasts
		var g = game
		g.pilot.weapons_free = true
		if g.get("sguns") != null and g.sguns.hardpoints().size() > 0:
			var hs: Array = g.sguns.hardpoints()
			for i in range(hs.size()):
				g.sguns.set_kind(i, "cannon" if i == 0 else "laser")
		g.pilot.st().missiles = 1
		for t in [["Ore sold: +420 CR", ui.C_GOOD], ["Hostile wing inbound", ui.C_BAD], ["Corp level 3", ui.C_GOLD], ["Contract updated", ui.C_TEXT], ["Shields recharged", ui.C_TEXT]]:
			ui.notify(t[0], t[1])
		wait = 40
		return false
	elif pg == "site":
		# board a contract site and drop two things at your feet
		var gr = game.ground
		var m: Dictionary = gr.offers("legal")[0]
		m.tier = 1
		m.type = "clear"
		m.foe = "bandit"
		m.wi = int(game.S.current)
		gr.accept(str(m.id))
		gr.board()
		wait = 150
		pending_drop = true
		return false
	elif pg == "site_inv":
		ui.open("inventory")
		ui.scroll.set_deferred("scroll_vertical", 380)
	elif pg == "loot":
		var its: Array = [{"k": "gun:shotgun:1", "n": 1}, {"k": "suit:torso:scrapmail", "n": 1}, {"k": "medpen", "n": 2}, {"k": "tags", "n": 7}, {"k": "cr", "n": 340}]
		var lp = load("res://src/ui/win_inventory.gd").LootPanel.new(game, "RUSTBANNER RAIDER", "Search them for anything useful.", its)
		ui.root.add_child(lp)

		pass
	elif pg.begins_with("shop_"):
		# stand at a display in a station shop: shop_<zone id>_<display n>
		var ex = game.exchange
		if not ex.inside():
			ex.dock()
			wait = 0
			return false
		if ex.in_hangar():
			ex.to_concourse()
			wait = 0
			return false
		var room = ex.node
		if room == null or room.get("displays") == null:
			wait = 0
			return false       # the concourse loads next frame: try again
		var parts := pg.split("_")
		var zi: int = room.Items.zone_index(parts[1])
		var ds: Array = room.displays.filter(func(d): return int(d.zone) == zi and not str(d.item.kind) in ["wardrobe", "suitshop", "catalogue"])
		var d: Dictionary = ds[clampi(int(parts[2]) if parts.size() > 2 else 0, 0, ds.size() - 1)]
		room.player.p = d.p + Vector2(0, 12)
		room.near = d
		wait = 90
		return false
	elif pg.begins_with("cargo"):
		# a station bay's cargo screen: a mixed hold, a few crates stored
		var g = game
		if not g.cbay.market_here() or g.db.system_of(int(g.S.current)) != 1:
			g.travel(g.universe.station_planet(1))
		g.S.cargo = g.empty_cargo()
		g.S.cargo[18] = 9
		g.S.cargo[1] = 6
		var mk: Array = g.merchant.ORDER
		g.merchant.st().hold[str(mk[0])] = 12
		g.merchant.st().hold[str(mk[3])] = 4
		g.contraband.st().hold["starsalt"] = 3
		var here: String = g.cbay.here_station()
		g.cbay.items(here)["ore:5"] = 30
		g.cbay.items(here)["ore:18"] = 6
		g.cbay.items(here)["goods:" + str(mk[1])] = 14
		var tab := "sell" if pg == "cargo_sell" else "here"
		var cp = load("res://src/stations/cargo_panel.gd").new(g, null, here, tab)
		if tab == "here":
			cp.sel_side = "hold"
			cp.sel_id = "ore:18"
			cp.rebuild()
		ui.root.add_child(cp)
		if g.get("rewards") != null:
			g.rewards.close_card.call_deferred()
	elif pg.begins_with("set:"):
		ui.settings_page = pg.substr(4)
		ui.open("settings")
	else:
		ui.open(pg)
	if scroll > 0:
		ui.scroll.set_deferred("scroll_vertical", scroll)
	wait = 60 if step == 0 else 20
	return false
