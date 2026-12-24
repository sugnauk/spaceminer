extends SceneTree
## Dev tool: battle damage aboard and mending it (stations/ship_repair.gd).
##   xvfb-run godot --path godot -s res://tools/repair_shot.gd -- out_dir SHOT ...
## SHOT is hull:what[:zoom[:bay]]: what is "stand" (by the first hole), "weld",
## "spray", "fuse", "door" (shut behind you), "bot" (your bot at a hole),
## "done" (all mended) or "wide", with a digit after it for which hole; "bay" does it docked in a station hangar.
## "plan" as the first word prints where everything went on every hull.

var game
var frame := 0
var out := "/tmp"
var jobs: Array = []
var at := -1
var since := 0
var node

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	jobs = Array(a.slice(1))
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

## Four hits from different sides, the engine room and guns out.
func hurt():
	var g = game
	var dm = g.damage
	dm.repaired()
	dm.rng.seed = 12
	g.S.flag_hp = g.combat.flag_max() * 0.5
	for d in [Vector2(-60, 300), Vector2(260, -160), Vector2(-300, -120)]:
		dm.tear(0.075, g.S.player + d)
		dm.st().scar += 0.075
	dm.tear(0.03, g.S.player + Vector2(100, -300))
	dm.st().scar += 0.03
	for w in dm.wounds():
		w.f = 0.0
		w.t = 20.0
	dm.wounds()[0].f = 1.0
	g.pilot.st().sub.weapons = 0.0
	g.pilot.st().sub.engines = 0.3

func begin(job: String):
	var g = game
	var q := job.split(":")
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == q[0]:
			if not g.S.hull_owned.has(i): g.S.hull_owned.append(i)
			g.S.hull_id = i
	g.S.facing = 0.0
	g.S.credits = 5000.0
	hurt()
	if q[1].begins_with("bot"):
		g.companions.st().list = [{"id": 1, "kind": "tink", "name": "Tink", "chips": 0, "hull": -1, "slot": -1, "job": ""}]
		g.companions.st().active = 1
	var hi := 1                                # which hole
	if q[1].right(1).is_valid_int():
		hi = int(q[1].right(1))
		q[1] = q[1].left(-1)
	var o := {"aboard": true, "label": "ABOARD"}
	if q.size() > 3:
		o = {"wi": int(g.S.current), "bay": 1, "label": "DEV", "sub": ""}
	g.exchange._swap(g.exchange.HANGAR, o)
	node = g.exchange.node
	var r = node.repair
	if q.size() > 2 and q[2] != "":
		node.zoom *= q[2].to_float()
	node.player.seated = false
	var near := func(p: Vector2, d: float) -> Vector2:
		var best := p
		for f in r.free:
			if absf(f.distance_to(p) - d) < absf(best.distance_to(p) - d): best = f
		return best
	match q[1]:
		"stand", "weld", "bot":
			node.player.p = near.call(r.holes[hi].p, r.holes[hi].r + 9.0)
			node.player.face = (r.holes[hi].p - node.player.p).angle()
		"spray":
			node.player.p = near.call(r.fires[0].p, 24.0)
		"fuse":
			node.player.p = g.damage.spot_pos(node.ship, "weapons") + Vector2(0, 15)
		"door":
			if not r.doors.is_empty():
				node.player.p = r.doors[0].p + Vector2(26, 52)
				r.toggle(0)
				r.doors[0].k = 1.0
				for i in range(200): r.step_air(0.25)
		"done":
			for s in g.damage.spots(): g.damage.fix(str(s.id), true)
	if q[1] in ["weld", "spray", "fuse"]:
		node.update_near()
		for s in g.damage.spots():
			if str(s.kind) == {"weld": "hole", "spray": "fire", "fuse": "fuse"}[q[1]]:
				var id := "hole:%d" % int(r.holes[hi].w.s) if q[1] == "weld" else ("weapons" if q[1] == "fuse" else str(s.id))
				if str(s.id) == id:
					r.start({"id": id, "p": g.damage.spot_pos(node.ship, id), "r": 13.0 if not s.has("w") else r.hole_r(s.w), "spot": s})
					r.prog[id] = 0.45
	node.cam = node.player.p

func _process(_d) -> bool:
	frame += 1
	var g = game
	if frame < 20: return false
	if frame == 20:
		if g.ui.get("front") != null and g.ui.front != null: g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.cargo[1] = 8
		g.S.cargo[18] = 12
		if jobs[0] == "plan":
			for i in range(g.db.data.HULLS.size()):
				var h: Dictionary = g.db.hull(i)
				begin("%s:stand" % h.key)
				var r = node.repair
				print("%-16s free %d  rooms %s  holes %s  fires %s" % [h.key, r.free.size(), r.rooms.map(func(m): return "%s %d%%" % [m.name, m.air * 100]), r.holes.map(func(q): return ((q.p - node.ship.o) / 24.0).snappedf(0.1)), r.fires.map(func(q): return ((q.p - node.ship.o) / 24.0).snappedf(0.1))])
			quit()
			return false
	since += 1
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible: g.rewards.close_card()
	if at >= 0 and since < 20:
		Input.action_press("interact")
		if node.cut != null: node.cut.k = maxf(node.cut.k, 0.99)
		if node.repair.busy(): node.repair.prog[node.repair.work.id] = 0.45
	if at >= 0 and since == 20:
		RenderingServer.render_loop_enabled = true
	if at >= 0 and since == 23:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(jobs[at]).replace(":", "_")])
	if at < 0 or since == 23:
		at += 1
		since = 0
		if at >= jobs.size():
			quit()
			return false
		RenderingServer.render_loop_enabled = false
		begin(jobs[at])
	return false
