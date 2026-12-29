extends SceneTree
## Dev tool: the prison ship, the refinery and the Vharr nest (stations/prison_ship.gd,
## refinery.gd, vharr_nest.gd), staged and saved as screenshots. Run under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/deep_shot.gd -- out_dir hulk|refinery|nest sv seed[:map] spot [spot ...] [bench]
## map 0 is the first of the place's two maps, 1 the second.
## Spots:
##   all        the whole map, small       space   the outside, from your ship
##   0 .. 16    in that room               <use>   at the first use of that kind (cell, crank, lever, valve ...)
##   alarm      the gates coming down      open    a wing with its cells open
##   watch      in the watch post's light  dark    after the lights lever
##   cool       a channel gone solid       steam   a room full of steam
##   tank       a red tank going up        tip     the crucible pouring
##   boss       by whoever is in charge  cells   a wing from a way off
##   nook:<kind>  people at their cards, cots, fire ...   worker, worker2  who doesn't fight
##   kworker, tender  the nest's own
##   nest: door, shut, eggs, hatch, surge, open (the heart), awake, dying, carry
## "bench" prints what a frame costs the game.
const HOLD := 34
var game: Node
var out := "/tmp"
var a: PackedStringArray
var spots: Array = []
var bench := false
var clean := false              # no menus or readouts over the picture
var frame := 0
var at := -1
var since := 0
var sc = null
var job := {}
var us := 0.0
var n := 0

func _initialize():
	a = OS.get_cmdline_user_args()
	out = a[0]
	for x in a.slice(4):
		if x == "clean":
			clean = true
		elif x == "bench":
			bench = true
		else:
			spots.append(x)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 10 or g.scenes.busy():
		return false
	if sc == null:
		if g.scenes.in_mode() and g.scenes.mode == a[1]:
			sc = g.scenes.mode_node
			at = 0
		elif g.scenes.in_mode():
			g.scenes.exit({})
		else:
			_enter()
		return false
	sc.hud.visible = not clean
	if clean:
		for l in root.find_children("*", "CanvasLayer", true, false):
			if l.get_script() != null and str(l.get_script().resource_path).begins_with("res://src/ui/"):
				l.offset.x = 9000.0
	RenderingServer.viewport_set_active(root.get_viewport_rid(), since >= HOLD - 4)
	since += 1
	if since == 1:
		_set_up(spots[at])
	sc.player.hp = 9999.0
	if bench and since > 12:
		us += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	if since < HOLD:
		return false
	if bench:
		print("%s: %.1f ms of game code a frame, %d quads, %d enemies" % [spots[at], us / n, sc.vox.drawn, sc.enemies.size()])
	root.get_texture().get_image().save_png("%s/%s_%s_%s%s.png" % [out, a[1], a[2], spots[at], "_map2" if sc.second() else ""])
	at += 1
	since = 0
	us = 0.0
	n = 0
	if at >= spots.size():
		OS.kill(OS.get_process_id())
		return true
	return false

func _enter():
	var g = game
	if spots[0] == "space" and not job.is_empty():
		_space(job)
		return
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var m: Dictionary = g.ground.deep_offer(g.ground.system_here(), 1, a[1], false, a[2] if a[2] != "scent" else "heart")
	m.sv = a[2]                              # "scent" is only given out by careers/records_job.gd
	m.merge({"tier": 2, "seed": int(a[3].get_slice(":", 0)), "map": int(a[3].get_slice(":", 1)) if ":" in a[3] else 0}, true)
	m.erase("dil")
	m.wi = int(g.S.current)
	g.ground.st().active = m
	job = m
	if spots[0] == "space":
		_space(m)
		return
	g.ground.board()

## From outside: your ship beside it.
func _space(m: Dictionary):
	var g = game
	g.S.player = g.ground.site_pos(m) + Vector2(-60, 200)
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 50.0
	g.ui.visible = false
	g.S.raiders = []
	g.ground.armed = false
	since += 1
	if since > 45:
		root.get_texture().get_image().save_png("%s/%s_space%s.png" % [out, a[1], "_map2" if int(m.map) == 1 else ""])
		OS.kill(OS.get_process_id())

func _go(p: Vector2, look := Vector2.INF):
	sc.player.p = sc.clear_spot(p)
	sc.cam = sc.player.p
	if look != Vector2.INF:
		sc.aim = (look - sc.player.p).normalized()

func _set_up(spot: String):
	sc.overview = 0.0
	if a[1] == "nest" and spot in ["door", "shut", "eggs", "hatch", "surge", "open", "awake", "dying", "carry"]:
		_go(sc.stage(spot))
		sc.aim = Vector2(0.3, -1).normalized()
		since = HOLD - 16
		return
	if sc.life != null:
		sc.life.blind = spot != "alarm"
		if spot.begins_with("nook:"):
			for n in sc.life.nooks:
				if str(n.k) == spot.substr(5) and (n.seats as Array).any(func(q): return q.who != null):
					_go(n.p + Vector2(60, 74), n.p)
					return
			print("no such nook: ", sc.life.nooks.map(func(n): return n.k))
		var l: Array = sc.brood.kin.people.filter(func(q): return str(q.k) == spot.trim_prefix("k")) if spot in ["kworker", "tender"] else sc.life.workers.slice(1) if spot == "worker2" else sc.life.workers if spot == "worker" else []
		if not l.is_empty():
			_go(l[0].p + (Vector2(70, 70) if not spot in ["kworker", "tender"] else Vector2(90, 110)), l[0].p)
			return
	match spot:
		"cells":
			_go(sc.wings[1].path[2] + Vector2(0, 10))
		"all":
			sc.overview = 0.15 if a[1] == "refinery" and not sc.second() else (0.115 if a[1] == "refinery" else 0.125)
			sc.cam = Vector2(sc.mw, sc.mh) * sc.T * 0.5
		"alarm":
			_go(sc.gates[1].r.get_center() - Vector2(60, 0), sc.gates[1].r.get_center())
			sc.raise_alarm()
		"open":
			_go(sc.wings[1].path[3] + Vector2(0, 20))
			for i in range(sc.cells.size()):
				if int(sc.cells[i].n) == 1:
					sc.unlock(i)
		"watch":
			_go(sc.eyes[0].p + Vector2(0, 20))
			sc.t = 0.0
		"dark":
			_go(sc.wings[4].path[2])
			sc._lever("lights")
		"boss":
			_go(sc.boss.p + Vector2(20, 90), sc.boss.p)
		"cool", "steam", "tank", "tip":
			sc.stage(spot)
			_go(sc.stage_p)
			since = HOLD - 14
		_:
			if spot.is_valid_int():
				_go(sc.room_centre(int(spot)) + Vector2(0, 50))
				return
			for u in sc.uses:
				if str(u.k) == spot and not u.shut:
					_go(u.p + Vector2(0, 6), u.p + Vector2(0, -20))
					return
