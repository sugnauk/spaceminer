extends SceneTree
## Dev tool: battle damage on your hull (flight/damage.gd, art/hull_marks.gd).
##   xvfb-run godot --path godot -s res://tools/wound_shot.gd -- out_dir hull[,hull...] [zoom] [stages]
## stages: comma list of fresh (just hit), cold (a while later), patched
## (mended in space), bay (parked in a station hangar). One picture each.

var game
var frame := 0
var out := "/tmp"
var jobs: Array = []
var zoom := 3.0
var at := -1
var since := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 2: zoom = float(a[2])
	for h in a[1].split(","):
		for s in (a[3] if a.size() > 3 else "fresh,cold,patched").split(","):
			jobs.append([h, s])
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func begin(hull: String, stage: String):
	var g = game
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == hull:
			g.S.hull_id = i
			if not g.S.hull_owned.has(i): g.S.hull_owned.append(i)
	g.rebuild_all()
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	g.S.fuel = 1e6
	g.damage.repaired()
	g.S.flag_hp = g.combat.flag_max()
	g.damage.rng.seed = 12
	for d in [Vector2(-300, -120), Vector2(-60, 300), Vector2(260, -160), Vector2(-300, -100)]:
		g.pilot.st().sh_f = 0.0
		g.pilot.st().sh_r = 0.0
		g.damage.tear(0.075, g.S.player + d)
		g.damage.st().scar += 0.075
	for w in g.damage.wounds(): w.t = 0.0
	if stage in ["cold", "bay"]:
		for w in g.damage.wounds(): w.t = 60.0
	if stage == "patched":
		g.damage.st().scar = 0.08
	if stage == "bay":
		g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "DEV", "sub": ""})
		var n = g.exchange.node
		n.hud.visible = false
		n.zoom *= 0.6
		n.player.seated = false
		n.player.p = n.bay_centre(1) + Vector2(330, 60)
		n.cam = n.bay_centre(1)

func _process(_d) -> bool:
	frame += 1
	var g = game
	if frame < 20: return false
	if frame == 20:
		if g.ui.get("front") != null and g.ui.front != null: g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
	since += 1
	g.zoom = zoom
	g.zoom_target = zoom
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible: g.rewards.close_card()
	if at >= 0: g.S.flag_hp = g.combat.flag_max() * 0.35
	if at >= 0 and since == 24:
		var n := "%s/wound_%s_%s.png" % [out, jobs[at][0], jobs[at][1]]
		root.get_texture().get_image().save_png(n)
		print(n, "  wounds ", g.damage.wounds())
	if at < 0 or since == 24:
		at += 1
		since = 0
		if at >= jobs.size():
			quit()
			return false
		begin(jobs[at][0], jobs[at][1])
	return false
