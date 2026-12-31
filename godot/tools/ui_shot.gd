extends SceneTree
## Dev tool: screenshots Wristlink pages, settings pages and the flight HUD
## on a mid-game save (credits, a few guns and armour pieces, cargo aboard).
##   xvfb-run -a godot --path godot -s res://tools/ui_shot.gd -- out_dir page [page ...]
## A page is any ui.open() id (inventory, c_all, galaxy, settings ...),
## "hud" (flying, no window), "hud_fight" (weapons free, toasts piled up), or "set:<page>" for a settings page
## (audio, display, access, controls, game), "loot" for a searched body
## (the loot panel; "loot:<seconds>" for one being searched), "crate:<tier>[:vault]" for a mission crate with a good find in it, "search:<tier>:<seconds>" for one being searched, "fac:<page>" for a Factions page (rep, standing, tech). "<page>@<px>" scrolls the window down first.
## "codex:<entry>[:found]" is one Codex entry, "hangar_full" the Hangar with six ships,
## "bench:<blueprint>" your workshop's bench with it open,
## "busy:<page>" any page of a company with something of everything.
## "died_ship" the card after losing your ship, "site died_site" the one after dying on foot.
## "search:<text>[:touch][:open]" is the Wristlink's search, on a phone, or what the first result opens.
## "title", "pause" and "loading" are the front menus and loading screen.
## "site_fine" is a boarded site with a find of each tier on the floor,
## "creator:<mode>[:<tab>[:<section>[:<n>]]]" is the character screen,
## "zone:<shop id>[:<tier>]" a station shop's floor, "city:<shop id>" a capital's.
## Saves out_dir/<page>.png.

var game: Node
var frame := 0
var out := "/tmp/ui_shots"
var pages: Array = []
var step := 0
var wait := 0
var last := 4                    # frames drawn before a picture
var pending_drop := false
var entered := false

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

var _is_busy := false

func _busy():
	if _is_busy:
		return
	_is_busy = true
	var g = game
	var wi := int(g.S.current)
	g.S.credits = 9.0e6
	for i in range(g.db.res_count):
		g.S.discovered[str(i)] = true
		g.S.stock[i] = 400
	for k in g.db.data.STRUCTURES:
		g.industry.build(str(k.key), wi)
	for k in range(g.db.data.UNITS.size()):
		g.buy_unit(k)
	g.companions.st().bots.append({"id": 1, "kind": "tink", "name": "Pip", "chips": 0}) if g.companions.st().has("bots") else null
	g.outposts.claims()[str(wi)] = {"cells": [], "silo": {}, "made": 0, "acc": {}, "raid": {}, "seed": 4001, "refine_t": 0.0, "raid_t": 999.0}
	g.outposts._add_cell(g.outposts.claims()[str(wi)], "terminal", g.outposts.TERMINAL_AT.x, g.outposts.TERMINAL_AT.y)
	for m in ["solar", "solar", "geo", "drill", "silo", "pad_m", "refinery", "lifesup", "hab", "garage", "turret", "uplink"]:
		var at: Array = g.outposts.free_spots(wi, m)
		if not at.is_empty():
			g.outposts.place(wi, m, at[0].x, at[0].y)
	g.colonies.colony(wi).merge({"stage": 1, "template": "commercial", "pop": 300.0}, true)
	# a ship on guard and another to post
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) in ["lancer", "warhammer", "packhorse"]:
			g.S.hull_owned.append(i)
			if g.guards.ships().size() > 0:
				g.crew.hire(load("res://src/onfoot/crew_gen.gd").roll("shot:%d" % i), 0.0)
	if not g.guards.ships().is_empty() and not g.guards.pilots().is_empty():
		g.guards.post(int(g.guards.ships()[0]), int(g.guards.pilots()[0].id), wi)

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
	_corp()

## A corporation under way: stock and installations to look at.
func _corp():
	var g = game
	for i in [1, 2, 9, 14, 15, 32, 33, 34, 37]:
		g.S.stock[i] = 12 + i * 3
		g.S.discovered[str(i)] = true
	for k in ["depot", "refinery", "factory", "dronefab"]:
		g.world().structures.append({"key": k, "p": Vector2(400, 300), "recipe": "auto", "prog": 0.6, "busy": "", "status": "Refined iron, 60%" if k == "refinery" else "Idle", "built": 0.0})
	g.S.unlocked = maxi(int(g.S.unlocked), 3)

func _process(_dt: float) -> bool:
	frame += 1
	# software renderers take seconds a frame: only draw the last few
	# frames before a picture
	RenderingServer.render_loop_enabled = wait > 0 and wait <= last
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
				if str(pages[step]) == "site_fine":     # one find of each tier, laid out in a row
					var row: Array = [["gun:rifle:1", 1], ["gun:dmr:2", 1], ["jewel", 1], ["chip", 2]]
					for i in range(row.size()):
						game.dropped.list(game.dropped.here()).append({"k": row[i][0], "n": row[i][1], "a": 0.2, "p": [room.player.p.x + (i - 1.5) * 34.0, room.player.p.y + 26.0]})
				room.player.p += Vector2(14, 6)
		if wait == 0:
			var nm: String = str(pages[step]).replace(":", "_").replace("/", "_")
			root.get_texture().get_image().save_png("%s/%s.png" % [out, nm])
			print("saved ", nm, " ", Time.get_ticks_msec())
			step += 1
			if step >= pages.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	var pg: String = pages[step]
	var ui = game.ui
	ui.close()
	if root.has_node("LoadingScreen"):
		root.get_node("LoadingScreen").free()
	var scroll := 0
	if pg.contains("@"):
		scroll = int(pg.get_slice("@", 1))
		pg = pg.get_slice("@", 0)
	if pg == "hud":
		pass
	elif pg.begins_with("search:") and not pg.get_slice(":", 1).is_valid_int():
		# search:<text>[:touch][:open] the Wristlink's search, as a phone has it, or what its first result opens
		game.opening.st().all = true
		game.people.meet(game.db.system_of(int(game.S.current)))
		var phone := pg.contains(":touch")
		root.size = Vector2i(1664, 838) if phone else Vector2i(1600, 900)
		game.set_touch(phone)
		ui.finder.forget()
		ui.finder.set_query(pg.get_slice(":", 1))
		if pg.ends_with(":open"):
			ui.finder.enter()
		wait = 40
		return false
	elif pg == "died_ship":
		# your ship is gone: the card (careers/losses.gd)
		game.S.hull_owned.append(5)
		game.S.hull_id = 5
		game.gear.rack().append({"key": "shotgun", "r": 1})
		game.loadout.locker()["gold"] = 3
		game.pilot.die("rust")
		wait = 60
		return false
	elif pg == "died_site":
		# dead on a contract site (open "site" first): the card and the clock
		game.scenes.mode_node.die()
		wait = 160
		return false
	elif pg == "title" or pg == "pause":
		# the title screen over the live world, and the pause card
		ui.front.modulate.a = 1.0
		if pg == "title":
			ui.front.show_title(func(): pass)
		else:
			ui.front._hide_hud(false)
			ui.front.show_pause()
		wait = 40
		return false
	elif pg.begins_with("loading"):
		# the loading screen, held part of the way through (loading:maw for one of them)
		var ls = load("res://src/ui/loading_screen.gd").new(game)
		ls.hold = 0.62
		if ":" in pg:
			ls.show_screen(pg.get_slice(":", 1))
		root.add_child(ls)
		wait = 40
		return false
	elif pg.begins_with("bench:"):
		# your workshop's bench with one blueprint open (bench:vharr_lance)
		for i in range(game.db.res_count):
			game.S.stock[i] = 400
		for f in ["vharr", "rust", "concord"]:
			game.ftech.add_goods(f, 7)
		game.ftech.add_part("concord_shield")
		game.ftech.fit("concord_shield", int(game.S.hull_id))
		game.ftech.add_part(pg.get_slice(":", 1))
		var bn = load("res://src/ui/win_crafting.gd").Bench.new(game, null, "workshop")
		ui.root.add_child(bn)
		bn.pick = pg.get_slice(":", 1)
		bn.rebuild()
	elif pg.begins_with("fac:"):
		game.opening.st().all = true       # a new pilot's Wristlink has it locked
		ui.dip_page(pg.trim_prefix("fac:"))
		ui.open("factions")
	elif pg == "market":
		# a few ores found, so the price cards show
		for i in range(6):
			game.S.discovered[str(i)] = true
		ui.open("market")
	elif pg.begins_with("codex:"):
		# codex:<entry key>[:found] one entry of the Codex, found or not yet
		game.codex.ui_entry = pg.get_slice(":", 1)
		game.codex.ui_cat = str(game.codex.entry(game.codex.ui_entry).cat)
		if pg.ends_with(":found"):
			game.codex.discover(game.codex.ui_entry, true)
		ui.open("codex")
		if pg.begins_with("codex:world_"):      # a globe is painted a face a frame
			last = 45
			wait = 50
			return false
	elif pg.begins_with("busy:"):
		_busy()
		ui.open(pg.get_slice(":", 1).get_slice("@", 0))
	elif pg == "hangar_full":
		# a few ships owned, one of them picked
		for k in ["nomad", "talon", "hawkmoth", "limpet", "warhammer"]:
			for i in range(game.db.data.HULLS.size()):
				if str(game.db.hull(i).key) == k:
					game.S.hull_owned.append(i)
					ui.sel_hull = i
		game.S.paint = {}
		for n in range(game.S.hull_owned.size()):      # each in another paint
			game.S.paint[str(game.S.hull_owned[n])] = ["warcrimson", "glacier", "fieldgreen", "brass", "hazard"][n % 5]
		ui.open("shipyard")
	elif pg == "hud_fight":
		# weapons free with a laser and a cannon, missiles spent, a pile of toasts
		var g = game
		g.pilot.weapons_free = true
		if g.get("sguns") != null and g.sguns.hardpoints().size() > 0:
			var hs: Array = g.sguns.hardpoints()
			for i in range(hs.size()):
				g.sguns.set_kind(i, "cannon" if i == 0 else "laser")
		g.pilot.st().missiles = 1
		for t in [["Ore sold: +₢420", ui.C_GOOD], ["Hostile wing inbound", ui.C_BAD], ["Corp level 3", ui.C_GOLD], ["Contract updated", ui.C_TEXT], ["Shields recharged", ui.C_TEXT]]:
			ui.notify(t[0], t[1])
		wait = 40
		return false
	elif pg == "site" or pg == "site_fine":
		# board a contract site and drop two things at your feet
		var gr = game.ground
		var m: Dictionary = gr.make_offer(false, "clear")
		gr.offers("legal").append(m)
		m.tier = 1
		m.type = "clear"
		m.foe = "bandit"
		m.wi = int(game.S.current)
		game.personal.st().guns = [{"key": "smg", "r": 1}, {"key": "shotgun", "r": 2}, {"key": "pistol", "r": 0}]
		gr.accept(str(m.id))
		gr.board()
		wait = 150
		pending_drop = true
		return false
	elif pg == "site_inv":
		ui.open("inventory")
		ui.scroll.set_deferred("scroll_vertical", 380)
	elif pg.begins_with("crate:") or pg.begins_with("search:"):
		# a mission crate as rolled on a job of tier 1-5 (crate:5), or a vault's (crate:5:vault);
		# search:5:3.2 is one just opened, 3.2 seconds into the search
		var gr2 = game.ground
		var m2: Dictionary = gr2.make_offer(false, "clear")
		var room2 = load("res://src/stations/derelict.gd").new()
		room2.g = game
		room2.mission = m2
		m2.tier = int(pg.get_slice(":", 1))
		room2.rng.seed = hash(pg)
		var found: Array = []
		var room2_loot = room2.CrateLoot
		while room2.CrateLoot.best(found) == "":
			found = room2.CrateLoot.sort(room2.merge(room2.CrateLoot.roll(room2, {"rare": pg.ends_with("vault")})))
		room2.free()
		if pg.begins_with("search:"):
			found = room2_loot.cover(found)
		var crate = load("res://src/ui/win_inventory.gd").LootPanel.new(game, "SUPPLY CRATE", "Take what fits in your inventory.", found)
		ui.root.add_child(crate)
		if pg.begins_with("search:"):
			hold_search(crate, float(pg.get_slice(":", 2)))
	elif pg == "loot" or pg.begins_with("loot:"):
		var its: Array = [{"k": "gun:shotgun:1", "n": 1}, {"k": "suit:torso:scrapmail", "n": 1}, {"k": "medpen", "n": 2}, {"k": "tags", "n": 7}, {"k": "cr", "n": 340}]
		var lp = load("res://src/ui/win_inventory.gd").LootPanel.new(game, "RUSTBANNER RAIDER", "Search them for anything useful.", its if pg == "loot" else load("res://src/onfoot/crate_loot.gd").cover(its))
		ui.root.add_child(lp)
		if pg != "loot":
			hold_search(lp, float(pg.get_slice(":", 1)))

		pass
	elif pg.begins_with("creator:") or pg.begins_with("zone:"):
		# creator:<mode>[:<tab>[:<section>[:<n>]]] the character screen in a
		# station (n: pick that option); zone:<shop id> a shop's whole floor
		var ex2 = game.exchange
		game.smoke = true        # cut straight there, no airlock ride
		if not ex2.inside() or ex2.in_hangar():
			if not ex2.inside():
				ex2.dock()
			else:
				ex2.to_concourse()
			wait = 0
			return false
		var room2 = ex2.node
		if room2 == null or room2.get("displays") == null:
			wait = 0
			return false
		game.smoke = false
		if room2.modal != null:
			room2.modal.close()
		var bits := pg.split(":")      # a clothes section is written clothes/torso
		if bits[0] == "zone":
			var z2: int = room2.Items.zone_index(bits[1])
			room2.player.p = room2.shop_front(z2) + Vector2(0, -16 if room2.Items.ZONES[z2].row == "n" else 16)
			if bits.size() > 2:            # zone:<shop>:<tier>: beside a gun of that tier
				var racks: Array = room2.displays.filter(func(d): return int(d.zone) == z2 and str(d.item.kind) == "gun")
				if not racks.is_empty():
					var rk: Dictionary = racks[mini(2, racks.size() - 1)]
					rk.item["r"] = int(bits[2])
					room2.player.p = rk.p + Vector2(0, 14)
					room2.near = rk
			wait = 90
			return false
		var cr = room2.Creator.new(game, room2, bits[1], bits[2] if bits.size() > 2 else "", (bits[3] as String).replace("/", ":") if bits.size() > 3 else "")
		room2.open_modal(cr)
		if bits.size() > 4:
			cr.pick(cr.options(cr.section())[int(bits[4])])
		if OS.get_environment("SHOT_TOUCH") != "":
			game.set_touch(true)       # the touch layout
			cr.rebuild()
		wait = 24
		return false
	elif pg.begins_with("city:"):
		# city:<shop id>: that shop in the first capital's market district
		var g = game
		if str(g.scenes.mode) != "surface":
			if not entered:
				entered = true
				g.S.current = g.db.capital_planet(1)
				g.sites.enter("city_terra", 0, {"spot": "market"})
			wait = 0
			return false
		var sf = g.scenes.mode_node
		if sf == null or sf.get("map") == null or (sf.map as Dictionary).is_empty():
			return false
		var ks: Array = sf.map.kiosks.filter(func(k): return str(k.get("zone", "")) == pg.get_slice(":", 1))
		print("shops here: ", sf.map.kiosks.map(func(k): return str(k.get("zone", ""))))
		if not ks.is_empty():
			sf.player.p = Vector2(ks[0].p) + Vector2(-30, 90)
		wait = 60
		return false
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

## Run a search on for so many seconds and hold it there for the picture.
func hold_search(panel, secs: float):
	var cards = panel.find_children("*", "HFlowContainer", true, false).filter(func(n): return n.has_method("uncover"))[0]
	for i in range(int(secs * 60.0)):
		cards._process(1.0 / 60.0)
	cards.set_process(false)
