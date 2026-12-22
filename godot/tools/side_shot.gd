extends SceneTree
## Dev tool: the side stories (content_side_stories.py) and their kinds of job,
## one picture per view.
##   godot --path godot -s res://tools/side_shot.gd -- out_dir <view>
## views: patrol, run (a smuggler bolting), plunder, repair, scav (raiders on
## the repair), satheft, duel (Marr's ship), flagship (the Magistrate), landing,
## shaw, tracks, visit (the White Ravager looks at you), stormbreak, den,
## control (inside Lastlight), ask:<chain>:<step>, end:<chain>, board (the two
## finales on the Contracts app). Run under xvfb-run. God mode is on.
const FLY := {"patrol": ["deputy", 0, -1], "run": ["deputy", 0, -1], "plunder": ["black_flag", 1, -1], "repair": ["clean_skies", 1, -1], "scav": ["clean_skies", 1, -1],
	"satheft": ["black_flag", 0, -1], "duel": ["headhunter", 2, 0], "flagship": ["black_flag", 2, 0]}
const LAND := {"landing": ["deputy", 1, -1], "shaw": ["headhunter", 1, -1], "tracks": ["white_ravager", 0, -1], "visit": ["white_ravager", 0, -1],
	"stormbreak": ["white_ravager", 1, -1], "den": ["white_ravager", 2, 0]}
var game: Node
var frame := 0
var out := "/tmp/side"
var view := "patrol"
var o: Dictionary = {}
var at := 110

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: view = a[1]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _take(g, p: Array):
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	var r: Dictionary = g.story.rec(p[0])
	r.opened = true
	r.step = p[1]
	g.story.sync()
	for x in g.S.contracts.offers:
		if str(x.get("story", "")) == p[0] and int(x.get("branch", -1)) == int(p[2]):
			o = x
	if not g.economy.accept(int(o.id)):
		print("REFUSED ", g.jobs.lock_text(o))

func _save() -> bool:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, view.replace(":", "_")])
	OS.kill(OS.get_process_id())
	return true

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var bits := view.split(":")
		if FLY.has(view):
			_take(g, FLY[view])
			g.rocks.ensure(int(o.planet))
			g.S.current = int(o.planet)
			g.S.player = o.site
			g.rebuild_all()
		elif LAND.has(view):
			_take(g, LAND[view])
			g.S.current = int(o.planet)
			g.sites.enter(str(o.site_key), 0, {})
		elif view == "control":
			_take(g, ["clean_skies", 2, -1])
			g.S.current = int(o.planet)
			g.ground.board()
		elif bits[0] in ["ask", "end"]:
			var r: Dictionary = g.story.rec(bits[1])
			r.opened = true
			r.step = int(bits[2]) + 1 if bits[0] == "ask" else g.story.steps(bits[1]).size()
			if bits[0] == "ask":
				r.ask = int(bits[2])
			g.choice.open(g.story.waiting())
	if frame > 45 and FLY.has(view):
		_fly(g)
	if frame == 60 and g.sites.scene() != null:
		_walk(g.sites.scene())
	if frame == at:
		return _save()
	return false

func _fly(g):
	g.S.velocity = Vector2.ZERO
	g.zoom = 1.25
	g.zoom_target = 1.25
	if o.has("spots"):
		var sp: Dictionary = o.spots[0]
		if view == "run":
			sp = o.spots.filter(func(x): return x.bad)[0]
		if frame < 60:
			g.S.player = (sp.p as Vector2) + Vector2(-700, 300)
		elif view == "satheft":
			g.S.player = (sp.p as Vector2) + Vector2(-230, 120)
		elif view == "plunder":
			g.S.player = (o.spots[1].p as Vector2) + Vector2(-60, 150)
		elif view in ["repair", "scav"]:
			g.S.player = (sp.p as Vector2) + Vector2(-60, 36)
			if view == "scav" and frame == 90:
				for s in g.sjobs.ships(o):
					s.p = (sp.p as Vector2) + Vector2.from_angle(float(int(s.id) % 7)) * 220.0
		elif str(sp.st) == "wait" or frame % 40 == 0:
			g.S.player = (sp.p as Vector2) + Vector2(-110, 70)
		if view in ["repair", "scav"] and frame > 60 and view == "scav" and frame < 80:
			sp.t = maxf(float(sp.t), 4.0)
		at = 125 if view in ["run", "scav"] else 95
		return
	var s: Dictionary = g.jobs.target_ship(o)
	g.S.player = o.site if s.is_empty() else (s.p as Vector2) + Vector2(-150, 70)

func _walk(sc):
	sc._dev_storm = 0.0
	match view:
		"landing", "shaw":
			sc.player.p = sc.clear_spot((sc.map.boss_p as Vector2) + Vector2(-90, 110))
		"tracks":
			var m: Dictionary = sc.survey.marks[0]
			sc.player.p = sc.clear_spot(m.p + Vector2(-26, 26))
			sc.near = {"kind": "sf_scan", "ref": m, "at": m.p}
			sc.work = {"kind": "scan", "ref": m, "acc": 0.0}
			at = 75
		"visit":
			for m in sc.survey.marks:
				m.done = true
			sc.player.p = sc.clear_spot(sc.map.focus + Vector2(0, 90))
			sc.fauna.hunt.visit("The White Ravager")
			var b: Dictionary = sc.fauna.beasts[-1]
			b.p = sc.clear_spot(sc.player.p + Vector2(120, -80))
			at = 75
		"stormbreak":
			sc.player.p = sc.clear_spot(sc.crew.p + Vector2(20, 60))
			var k := 0
			for b in sc.fauna.beasts:
				if b.has("hp") and b.temper == "hunter":
					b.p = sc.clear_spot(sc.player.p + Vector2.from_angle(k * 0.7 - 0.5) * (130.0 + 20.0 * k))
					k += 1
			at = 72
		"den":
			var b: Dictionary = sc.fauna.hunt.quarry()[0]
			sc.player.p = sc.clear_spot(b.p + Vector2(-90, 60))
			at = 72
