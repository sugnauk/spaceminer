extends SceneTree
## Dev tool: Ship > Logbook (careers/logbook.gd, ui/logbook_page.gd) on books with some life in them.
##   xvfb-run -a godot --fixed-fps 60 --path godot -s res://tools/logbook_shot.gd -- [--size=WxH] [--touch] out_dir page [page ...]
## A page: ship, gun, ship@<px> (scrolled down), hangar (the way in from the Hangar page), new (a ship with an empty book).
const WAIT := 40
var game
var frame := 0
var out := ""
var pages: Array = []
var size := Vector2i(2560, 1440)

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif not a.begins_with("--"):
			if out == "":
				out = a
			else:
				pages.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = size
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _hull(k: String) -> int:
	return game.purchases._hull_id(k)

## Everything goes in by the calls the game makes; only the days are moved apart.
func _live():
	var g = game
	var lb = g.logbook
	lb.step(5.0)
	var ks := ["lancer", "packhorse", "warhammer"].map(_hull)
	var at := ["Bought new for ₢%s." % g.fmt(g.hull_cost(ks[0])), "Won at a ship auction for ₢86.4K.", "Bought new for ₢%s." % g.fmt(g.hull_cost(ks[2]))]
	for n in range(3):
		g.S.hull_owned.append(ks[n])
		lb.came(ks[n], at[n])
	g.S.hull_id = ks[1]
	g.ship.compute()
	for n in range(14):
		g.bus.emit_event("contract", {"id": "haul:%d" % n, "kind": "haul", "state": "done", "grade": 1, "pay": 4200.0 + n * 310.0})
	lb.ship(ks[1]).n.mins = 312.0
	g.S.hull_id = ks[0]
	g.ship.compute()
	g.S.flag_hp = g.combat.flag_max()
	lb.step(0.1)
	var job := func(kind: String, grade: int, pay: float): g.bus.emit_event("contract", {"id": "x:1", "kind": kind, "state": "done", "grade": grade, "pay": pay})
	var fight := func(who: String, cls: Array, left: float):
		for c in cls:
			g.S.flag_hp = g.combat.flag_max() * left
			g.bus.emit_event("ship_destroyed", {"who": who, "cls": c, "p": g.S.player, "wi": int(g.S.current), "by": "you", "ev": -1})
		g.S.flag_hp = g.combat.flag_max()
		lb.step(lb.QUIET + 1.0)
	var go := func(wi: int): g.S.current = wi
	job.call("bounty", 1, 3800.0)
	fight.call("rust", ["fighter", "fighter", "gunship"], 0.8)
	go.call(2)
	job.call("escort", 1, 5100.0)
	fight.call("vharr", ["fighter", "interceptor", "frigate", "fighter"], 0.31)
	lb.mended(0.42, 3)
	job.call("outlaw", 3, 21500.0)
	go.call(4)
	for n in range(6):
		job.call("bounty", 1, 4400.0)
	job.call("rescue", 1, 2600.0)
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": g.S.player, "wi": 4, "by": "vharr"})
	go.call(1)
	fight.call("vharr", ["cruiser", "fighter", "fighter"], 0.12)
	lb.battle({"joined": true, "ally": "concord", "foe": "vharr", "kills": 9, "wi": 6}, "concord")
	lb.boss("nebula")
	lb.ship(ks[0]).n.mins = 764.0
	# guns
	var p = g.personal
	p.st().guns = []
	g.loadout.stowed().clear()
	lb.how = "bought"
	p.add_gun("rifle", 2)
	lb.how = "made"
	p.add_gun("shotgun", 1)
	p.add_gun("revolver", 3)
	var use := func(key: String, n: int, m: Dictionary):
		p.st().gun = maxi(0, p.has_gun(key))
		if m.has("boss"):
			lb.felled({"boss": true, "leader": m.boss}, false)
		for k in range(n):
			lb.felled({}, false)
		lb.foot_job(m, float(m.pay))
	use.call("rifle", 9, {"type": "clear", "tier": 1, "site": "Old Tether", "pay": 2400.0})
	use.call("rifle", 17, {"type": "raid", "tier": 2, "site": "Bunker Nine", "pay": 6100.0})
	use.call("rifle", 21, {"type": "bounty", "tier": 3, "site": "Cold Harbour", "pay": 9200.0, "boss": "Marrow Quint"})
	use.call("rifle", 12, {"type": "hostage", "tier": 4, "site": "The Long Hall", "pay": 17800.0})
	lb.boss("dax")
	var id := int(p.gun().log)
	lb.fetched({"site": "The Long Hall"}, [id])
	lb.boss("worm")
	use.call("revolver", 11, {"type": "assassin", "tier": 2, "site": "Lowtown", "pay": 7000.0})
	for b in lb.st().ships.values() + lb.st().guns.values():
		for n in range(b.log.size()):
			b.log[n].t = int(b.log[-1].t) - (b.log.size() - 1 - n) * 86400 * 2

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		_live()
	if frame <= 60:
		return false
	var n := (frame - 61) / WAIT
	if n >= pages.size():
		quit()
		return true
	var pg := str(pages[n])
	var at := (frame - 61) % WAIT
	RenderingServer.render_loop_enabled = at >= WAIT - 6       # software drawing is slow; run with --fixed-fps 60
	var i := int(g.S.hull_id)
	g.comms.visible = false
	if at == 0:
		match pg.get_slice("@", 0):
			"ship": g.ui.apps.log_page().show_ship(i)
			"gun": g.ui.apps.log_page().show_gun(g.logbook.guns().filter(func(e): return str(e[0].key) == "rifle")[0][0])
			"new": g.ui.apps.log_page().show_ship(_hull("warhammer"))
			"hangar":
				g.ui.sel_hull = i
				g.ui.scroll.scroll_vertical = 0
				g.ui.open("shipyard")
	if at > 12 and pg.contains("@"):
		g.ui.scroll.scroll_vertical = int(pg.get_slice("@", 1))
	if at == WAIT - 1:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, pg.replace("@", "_")])
		print("saved ", pg)
	return false
