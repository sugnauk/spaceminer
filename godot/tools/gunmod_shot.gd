extends SceneTree
## Dev tool: stills of gun attachments in the real game (gun_mods.gd).
##   xvfb-run -a godot --path godot -s res://tools/gunmod_shot.gd -- out_dir page [page ...]
## Pages: "inv" (gun cards), "fit" (the attachments page), "peek" (an
## attachment pointed at), "fly" (one being fitted), "look" (swung round to the
## muzzle), "shop" (a gun
## shop's floor), "bench" (its attachment bench), "store" (the gun hall of a
## big station), "craft" (the crafting bench), "wall" (your armoury), "site"
## (in hand on a job).

const GunMods := preload("res://src/onfoot/gun_mods.gd")

var game: Node
var out := "/tmp/gunmods"
var pages: Array = []
var frame := 0
var wait := 0
var step := 0
var went := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	pages = Array(args.slice(1)) if args.size() > 1 else ["inv", "fit"]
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
	var p = g.personal
	for sl in ["torso", "legs", "helmet"]:
		p.grant(sl, "marine")
		p.wear(sl, "marine")
	p.grant("pack", "fieldpack")
	p.wear("pack", "fieldpack")
	p.st().guns = [{"key": "rifle", "r": 2, "mods": {"sight": "farglass", "muzzle": "hush", "under": "bipod"}},
		{"key": "revolver", "r": 0, "mods": {"sight": "spark", "under": "lamp"}}]
	p.st().stowed = [{"key": "shotgun", "r": 0, "mods": {"muzzle": "bell", "under": "post"}}]
	p.st().guns.insert(1, {"key": "marksman" if p.WEAPONS.has("marksman") else "shotgun", "r": 3})
	g.loadout.pack_add("suit:helmet:shade", 1)
	g.loadout.pack_add("chip", 6)
	p.st().gun = 0
	for m in ["owl", "howler", "claw", "hunter"]:
		g.gmods.add(m)
	for i in range(g.S.stock.size()):
		g.S.stock[i] = 9
	for gd in [{"key": "verdict", "r": 0, "mods": {"sight": "owl", "muzzle": "howler"}}, {"key": "smg", "r": 0, "mods": {"muzzle": "longbarrel", "under": "lamp"}}, {"key": "gravedigger", "r": 0, "mods": {"sight": "hunter", "under": "bipod"}},
			{"key": "hushmoney", "r": 3, "mods": {"sight": "spark"}}]:
		g.home.guns().append(gd)

func _open(pg: String) -> int:
	var g = game
	g.ui.close()
	if root.has_node("LoadingScreen"):
		root.get_node("LoadingScreen").free()
	match pg:
		"inv":
			g.ui.open("inventory")
			return 40
		"fit":
			g.ui.open("inventory")
			g.ui.w_inventory.screen.open_fit(g.personal.gun())
			g.ui.open("inventory")
			return 40
		"peek", "fly", "look":
			g.ui.open("inventory")
			g.ui.w_inventory.screen.open_fit(g.personal.gun())
			g.ui.open("inventory")
			var pg3 = g.ui.w_inventory.screen.fit
			if pg == "peek":
				pg3._point("owl", true)
			elif pg == "look":
				pg3.looking = "muzzle"
			else:
				pg3._fit("howler", "equip")
			return 12 if pg == "fly" else 60
		"site":
			if g.scenes.mode_node == null or not went:
				went = true
				var m: Dictionary = g.ground.make_offer(false, "clear")
				g.ground.offers("legal").append(m)
				m.merge({"tier": 1, "type": "clear", "foe": "bandit", "wi": int(g.S.current)}, true)
				g.ground.accept(str(m.id))
				g.ground.board()
			return 150
		"wall":
			if not went:
				went = true
				g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": ""})
				return 0
			var hb = g.exchange.node
			if hb == null or hb.get("arm_walls") == null:
				return 0
			hb.player.p = (hb.arm_walls[0][0] as Vector2) + Vector2(0, 40) if not hb.arm_walls.is_empty() else hb.player.p
			return 90
	# a station
	var ex = g.exchange
	g.smoke = true
	if not ex.inside():
		if pg == "store":
			var wi: int = g.db.capital_planet(g.db.system_by_key("concord_prime"))
			g.S.current = wi
			var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": ex.FStyle.station_key(g, g.galaxy.system_of(wi))}
			ex._swap(ex.hall_scene(o), o)
		else:
			ex.dock()
		return 0
	if ex.in_hangar():
		ex.to_concourse()
		return 0
	var room = ex.node
	if room == null or room.get("displays") == null:
		return 0
	g.smoke = false
	if room.modal != null:
		room.modal.close()
	var z: int = room.Items.zone_index("guns")
	if pg == "bench":
		room.open_modal(load("res://src/ui/gun_fit.gd").Bench.new(g, room))
		return 40
	if pg == "craft":
		var b = room.CraftWin.Bench.new(g, room, "station")
		room.open_modal(b)
		b.pick_tab("weapons")
		return 40
	var ds: Array = room.displays.filter(func(d): return str(d.item.kind) == "gunbench")
	room.player.p = ds[0].p + Vector2(20, 14) if not ds.is_empty() else room.shop_front(z)
	return 90

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = wait > 0 and wait <= 4
	if frame == 40:
		_setup()
	if frame <= 40:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, pages[step]])
			print("saved ", pages[step])
			step += 1
			if step >= pages.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	wait = _open(pages[step])
	return false
