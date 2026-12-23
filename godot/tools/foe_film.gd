extends SceneTree
## Dev tool: a Vharr soldier, a security machine or a hunting animal doing what it does, moment
## by moment, in a real site. Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/foe_film.gd -- out.png <kind> [l px away] [zoom] [frames, e.g. 10,40,60] [cols]
## kind: gunner, brute, leaper, spitter, officer (or "all": the five in one
## room), broodling, thorn, carrier, sketh, "kin" (the newer ones and two who
## only work there, in one room), warden, tick, arc (a pair), mender, breaker,
## "robots" (all but the ticks), harpooner, sapper, burner, mortar, bike (two, on open
## ground), handler, screener, hound, "company" (those and a guard), "wreckers" (those
## and two of the crew), burrower, rimeclaw, mirejaw, razorwing. Frames count from the
## moment it notices you; you stand still and can't be put down.

const Hunting := preload("res://src/planets/hunting.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const FoeWreckers := preload("res://src/onfoot/foe_wreckers.gd")
const FoeCompany := preload("res://src/onfoot/foe_company.gd")
const FoeRobots := preload("res://src/onfoot/foe_robots.gd")
var game: Node
var frame := 0
var out := "/tmp/foe.png"
var kind := "gunner"
var away := 130.0
var zoom := 2.4
var times: Array = [10, 40, 60, 80, 100, 120]
var cols := 3
var strip: Array = []
var room
var foe: Dictionary = {}
var spot := Vector2.ZERO

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		kind = a[1]
	if a.size() > 2:
		away = float(a[2])
	if a.size() > 3:
		zoom = float(a[3])
	if a.size() > 4:
		times = Array(a[4].split(",")).map(func(x): return int(x))
	if a.size() > 5:
		cols = int(a[5])
	root.size = Vector2i(960, 600)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func beast() -> bool:
	return kind in ["burrower", "rimeclaw", "mirejaw", "razorwing"]

func board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	if beast():
		var st: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and Hunting.HUNTERS.get(Biomes.key_of(q), [""])[0] == kind)[0]
		g.ground.st().active = {"id": "gfilm", "type": "hunt", "illegal": false, "foe": "bandit", "tier": 1, "wi": g.sites.planet_of(st), "reward": 1000.0, "seed": 7, "night": false,
			"site": str(st.name), "site_key": str(st.key), "name": "Hunt", "desc": "", "hunt": {"mode": "cull", "kind": kind, "n": 3, "got": 0}}
		g.S.current = g.sites.planet_of(st)
		g.sites.enter(str(st.key), 0, {})
		return
	if kind == "bike":               # it needs open ground
		var wild: Dictionary = g.sites.all().filter(func(q): return str(q.get("foe", "")) == "wrecker" and str(q.kind) == "ore")[0]
		g.S.current = g.sites.planet_of(wild)
		g.sites.enter(str(wild.key), 0, {})
		return
	var m: Dictionary = g.ground.make_offer(false)
	m.merge({"type": "clear", "foe": "guard" if kind == "company" or FoeCompany.KINDS.has(kind) else "wrecker" if kind == "wreckers" or FoeWreckers.KINDS.has(kind) else "machine" if kind == "robots" or FoeRobots.KINDS.has(kind) else "husk", "tier": 3, "seed": 4242, "wi": int(g.S.current)}, true)
	m.erase("mtwist")
	m.erase("dil")
	g.ground.st().active = m
	g.ground.board()

func setup():
	if beast():
		room = game.sites.scene()
		room._dev_storm = 0.0
		var h = room.fauna.hunt
		foe = h.quarry()[0]
		room.fauna.beasts = [foe]
		for i in range(400):
			var p: Vector2 = room.fauna._spot(100.0)
			if p != Vector2.ZERO and room.fauna._ok(p + Vector2(away, 0), 14.0) and room._move(p, Vector2(away, 0), 14.0).x > p.x + away * 0.95:
				foe.p = p
				break
		foe.home = foe.p
		foe.face = 0.0
		foe.cd = 0.3
		spot = foe.p + Vector2(away, 0)
		if kind != "mirejaw":
			h._rouse(foe)
		return
	if kind == "bike":
		room = game.sites.scene()
		room.enemies.clear()
		spot = room.clear_spot(room.player.p + Vector2(0, 160))
		for i in range(2):
			var b: Dictionary = room.spawn_enemy(room.clear_spot(spot + Vector2(away, i * 90.0 - 40.0)), 0, "")
			room.wreckers.become(b, "bike")
			b.state = "fight"
			b.next = 0.2 + i * 2.0
		foe = room.enemies[0]
		return
	room = game.scenes.mode_node
	var r := Rect2(room.rooms[int(room.goal_room)])
	var mid: Vector2 = r.get_center() * room.T
	room.enemies.clear()
	spot = room.clear_spot(mid - Vector2(away * 0.5, 0))
	var ks: Array = ["officer", "brute", "gunner", "spitter", "leaper"] if kind == "all" else ["carrier", "thorn", "officer", "spitter"] if kind == "kin" else ["warden", "arc", "arc", "breaker", "mender"] if kind == "robots" else ["screener", "handler", "", "hound"] if kind == "company" else ["burner", "harpooner", "sapper", "mortar", ""] if kind == "wreckers" else ["arc", "arc"] if kind == "arc" else [kind]
	for i in range(ks.size()):
		var e: Dictionary = room.spawn_enemy(room.clear_spot(spot + Vector2(away, 0) + [Vector2.ZERO, Vector2(-44, 6), Vector2(-10, -48), Vector2(4, 50), Vector2(-60, 58)][i]), int(room.goal_room), "heavy" if ks[i] == "brute" else "")
		if FoeRobots.KINDS.has(ks[i]):
			room.robots.become(e, ks[i])
		elif FoeWreckers.KINDS.has(ks[i]):
			room.wreckers.become(e, ks[i])
		elif FoeCompany.KINDS.has(ks[i]):
			room.company.become(e, ks[i])
		elif ks[i] != "":
			room.brood._become(e, ks[i])
		e.state = "fight"
		e.face = PI
		e.cool = 0.3
		e.next = 0.3
		foe = e if foe.is_empty() else foe
	var arcs: Array = room.enemies.filter(func(o): return str(o.get("bot", "")) == "arc")
	if arcs.size() == 2:
		arcs[0].mate = int(arcs[1].n)
		arcs[1].mate = int(arcs[0].n)
	if kind == "mender":             # with something to mend
		var w: Dictionary = room.spawn_enemy(room.clear_spot(foe.p + Vector2(-40, 26)), int(room.goal_room), "")
		room.robots.become(w, "warden")
		room.hurt_enemy(w, 9999.0, spot, true)
		room.hurt_enemy(w, 9999.0, spot, true)
	room.brood.kin.people.clear()
	room.brood.kin.placed = true
	if kind == "kin":
		for k in ["worker", "tender"]:
			var q: Dictionary = room.brood.kin.put(k, int(room.goal_room))
			q.p = room.clear_spot(spot + (Vector2(60, 70) if k == "worker" else Vector2(20, -74)))
			q.st = "still"

func _process(_dt: float) -> bool:
	frame += 1
	var f := frame - 262
	RenderingServer.render_loop_enabled = times.has(f)
	if frame == 40:
		board()
	if frame < 260:
		return false
	if frame == 260:
		setup()
	game.controls.device = "pad"
	room.player.p = spot
	room.aim = (Vector2(foe.p) - spot).normalized()
	room.player.face = room.aim.angle()
	room.cam = (spot + Vector2(foe.p)) * 0.5
	if times.has(f - 1):
		var im := root.get_texture().get_image()
		var w := Vector2i(int(960 / zoom), int(600 / zoom))
		var at: Vector2 = room.world.position + ((spot + Vector2(foe.p)) * 0.5 - Vector2(0, 48)) * room.world.scale
		var c := (Vector2i(at) - w / 2).clamp(Vector2i.ZERO, Vector2i(root.size) - w)
		strip.append(im.get_region(Rect2i(c, w)))
	if strip.size() == times.size():
		var w: int = strip[0].get_width()
		var h: int = strip[0].get_height()
		var sheet := Image.create(w * cols, h * int(ceil(float(strip.size()) / cols)), false, strip[0].get_format())
		for i in range(strip.size()):
			sheet.blit_rect(strip[i], Rect2i(0, 0, w, h), Vector2i(w * (i % cols), h * (i / cols)))
		sheet.save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
