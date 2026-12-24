extends SceneTree
## Dev tool: the peaceful races' work and gifts (factions/kith.gd), stills.
##   godot --path godot --fixed-fps 20 -s res://tools/kith_shot.gd -- out_dir view...
## views: bells, choir, hush, found, tune (the Oruun's jobs in flight),
## desk:<work|gifts|you>[:<trust>] (the Envoy's desk), dark, light (a wreck
## without Glimmer and with), cut (the resonance cutter on a pressure door).
## On-foot views one per run, or last. Run under xvfb-run. God mode is on.

const FLY := {"bells": "bells", "choir": "choir", "hush": "hush", "found": "hush", "tune": "tune"}
const WALK := 160               # frames until a site is up

var g: Node
var out := "/tmp/kith"
var views: Array = []
var view: PackedStringArray
var frame := 0
var at := -1                     # frames since the view was set up
var o := {}
var room

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 40:
		return false
	if at < 0:
		if views.is_empty():
			return true
		view = str(views.pop_front()).split(":")
		_open()
		at = 0
	at += 1
	if FLY.has(view[0]):
		_fly()
	elif view[0] != "desk":
		_walk()
	if at < (75 if FLY.has(view[0]) else 45 if view[0] == "desk" else WALK + 40):
		return false
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(view)])
	at = -1
	return false

func _open():
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.guided.st().step = "done"
	for h in [3, 6]:
		g.S.hull_owned.append(h)
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	var trust := int(view[2]) if view.size() > 2 else 2
	if trust > 0:
		g.kith.did("oruun", "bells")
	if trust > 1:
		g.orgs.change("oruun", 140.0)
	if view[0] != "desk" and view[0] != "dark":
		for k in ["glimmer", "cutter"]:
			g.kith.give("oruun", k)
	if FLY.has(view[0]):
		o = g.kith.job("oruun", FLY[view[0]])
		g.kith.offers("oruun")
		print(view[0], " ", g.kith.take("oruun", o))
		g.rocks.ensure(int(o.planet))
		g.S.current = int(o.planet)
		g.S.player = o.site
		g.rebuild_all()
	elif view[0] == "desk":
		var wi: int = g.db.capital_planet(g.db.system_by_key("crossroads"))
		g.S.current = wi
		g.exchange._swap(g.exchange.QUARTER, {"wi": wi})
		var r = g.exchange.node
		r.player.p = r.at(r.fl, 16.1, 4.4)
		r.cam = r.player.p
		var d = load("res://src/stations/kith_desk.gd").new(g, r, "oruun")
		d.pick_tab(view[1])
		r.open_modal(d)
	elif view[0] == "cut":
		g.S.player = Vector2(1600, 0)
		var t: Dictionary = g.combat.spawn(int(g.S.current), "rust", "corvette", g.S.player + Vector2(40, 0))
		t.merge({"model": "vx_ship_leviathan", "trader": true, "call": "KX-1", "outlaw": true, "goods": {"parts": 12}, "disabled": true}, true)
		t.hp = 1.0
		g.boarding.board(t)
	else:
		var m: Dictionary = g.ground.make_offer(false)
		m.merge({"type": "clear", "foe": "bandit", "tier": 3, "seed": int(view[3]) if view.size() > 3 else 4242, "wi": int(g.S.current)}, true)
		for k in ["run", "named", "mtwist"]:
			m.erase(k)
		g.ground.st().active = m
		g.ground.board()

func _fly():
	g.zoom = 1.3
	g.zoom_target = 1.3
	if not o.has("spots"):
		return
	var sp: Dictionary = o.spots[0]
	match view[0]:
		"bells":
			g.S.player = (sp.p as Vector2) + Vector2(-70, 80)
			o.got = 3
			sp.t = minf(float(sp.t), 0.6)
			for s in g.ojobs.ships(o):
				if str(s.fac) == "rust":
					g.S.worlds[int(o.planet)].warships.erase(s)
		"choir":
			g.zoom = 0.95
			g.zoom_target = 0.95
			if o.has("mid"):
				g.S.player = (o.mid as Vector2) + Vector2(-60, 130)
		"hush":
			g.S.player = Vector2(o.embers[2][0], o.embers[2][1]) + Vector2(-90, 70)
		"found":
			g.S.player = (sp.p as Vector2) + Vector2(-70, 60)
		"tune":
			g.S.player = (sp.p as Vector2) + Vector2.from_angle(2.4) * g.ojobs.note_r(sp)

func _walk():
	room = g.scenes.mode_node
	if at < WALK or room == null:
		return
	for e in room.enemies:
		e.shocked = 5.0
	if at > WALK:
		if view[0] == "cut":
			_cut()
		return
	match view[0]:
		"dark", "light":
			var c: Dictionary = room.crates[room.crates.size() / 2]
			room.player.p = room.clear_spot((c.p as Vector2) + Vector2(-50, 34))
			room.dark.on = false
	room.cam = room.player.p

## On a pressure door of a ship you have boarded.
func _cut():
	if not (room.breach.cutting as Dictionary).is_empty():
		room.breach.cutting.t = minf(float(room.breach.cutting.t), room.SiteBreach.CUT_T * 0.45)
		return
	for e in room.enemies:
		e.p = Vector2(-900, -900)
	var d: Dictionary = room.breach.doors[room.breach.doors.size() - 1]
	room.player.p = d.p + Vector2(8, 34)
	room.SiteBreach.use(room, {"kind": "br_door", "door": d})
