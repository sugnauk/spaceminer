extends SceneTree
## Dev tool: the peaceful races' work and gifts (factions/kith.gd), stills.
##   godot --path godot --fixed-fps 20 -s res://tools/kith_shot.gd -- out_dir view...
## views: bells, choir, hush, found, tune (the Oruun's jobs in flight),
## sow, rounds, herd, blight (the Thessil's),
## chorus (the Chorus projector over a choir under fire), desk:<work|gifts|you>[:<trust>] (the Envoy's desk), dark, light (a wreck
## without Glimmer and with), sprig, bloom (their gifts on a job; bloom with crew),
## glasshouse[:<work|gifts|you>[:3]] (their envoy's corner of the quarter, and the desk), cut (the resonance cutter on a pressure door).
## On-foot views one per run, or last. Run under xvfb-run. God mode is on.

const FLY := {"bells": "bells", "choir": "choir", "hush": "hush", "found": "hush", "tune": "tune", "chorus": "choir",
	"sow": "sow", "rounds": "rounds", "herd": "herd", "blight": "blight"}
const GREEN := ["sow", "rounds", "herd", "blight", "sprig", "bloom", "glasshouse"]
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
	root.size = Vector2i(1600, 900) if OS.get_environment("SMALL") == "" else Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = at >= 0 and at > _last() - 14      # only the frames that count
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
	elif view[0] == "glasshouse":
		var r = g.exchange.node
		r.player.p = r.at(r.fl, 22.4, 4.7)
	elif not view[0] in ["desk", "glasshouse"]:
		_walk()
	if at < _last():
		return false
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(view)])
	at = -1
	return false

## The frame a view's picture is taken on.
func _last() -> int:
	return 0 if view.is_empty() else 75 if FLY.has(view[0]) else 45 if view[0] in ["desk", "glasshouse"] else WALK + 40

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
	var race := "thessil" if view[0] in GREEN else "oruun"
	if race == "thessil":
		g.kith.did("thessil", "sow")
		g.orgs.change("thessil", 140.0)
		for k in ["sprig", "bloom"]:
			if view[0] != "glasshouse":
				g.kith.give("thessil", k)
	elif trust > 0:
		g.kith.did("oruun", "bells")
	if trust > 1 and race == "oruun":
		g.orgs.change("oruun", 140.0)
	if trust > 2:
		for k in g.kith.waiting(race):
			g.kith.give(race, k)
		g.kith.partner(race)
	if view[0] == "chorus":
		g.kith.partner("oruun")
		g.kith.give("oruun", "chorus")
	if view[0] != "desk" and view[0] != "dark" and race == "oruun":
		for k in ["glimmer", "cutter"]:
			g.kith.give("oruun", k)
	if FLY.has(view[0]):
		o = g.kith.job(race, FLY[view[0]])
		g.kith.offers(race)
		print(view[0], " ", g.kith.take(race, o))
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
	elif view[0] == "glasshouse":
		var wi: int = g.db.capital_planet(g.db.system_by_key("crossroads"))
		g.S.current = wi
		g.exchange._swap(g.exchange.QUARTER, {"wi": wi})
		var r = g.exchange.node
		r.player.p = r.at(r.fl, 23.5, 4.6)
		r.cam = r.player.p
		if view.size() > 1:
			var d = load("res://src/stations/kith_desk.gd").new(g, r, "thessil")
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
		for k in ["run", "named", "mtwist", "dil"]:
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
		"chorus":
			g.zoom = 0.95
			g.zoom_target = 0.95
			if o.has("mid"):
				g.S.player = (o.mid as Vector2) + Vector2(-60, 130)
			if at == 52:
				g.S.energy = 9999.0
				g.abilities.use(g.abilities.GIVEN_SLOT)
		"hush":
			g.S.player = Vector2(o.embers[2][0], o.embers[2][1]) + Vector2(-90, 70)
		"found":
			g.S.player = (sp.p as Vector2) + Vector2(-70, 60)
		"tune":
			g.S.player = (sp.p as Vector2) + Vector2.from_angle(2.4) * g.ojobs.note_r(sp)
		"sow":
			if at == 2:
				g.S.player = (sp.p as Vector2) + Vector2(-60, 110)
				g.S.velocity = Vector2(150, 0)
			elif at > 4:
				g.S.velocity = Vector2.ZERO
				g.S.player = (sp.p as Vector2) + Vector2(-60, 110)
				for x in o.spots:
					if str(x.st) == "root":
						x.t = 0.4
			if at == 30 and o.spots.size() > 2:      # its neighbours closer, to see every stage
				o.spots[1].merge({"p": (sp.p as Vector2) + Vector2(190, -40), "st": "done"}, true)
				o.spots[2].p = (sp.p as Vector2) + Vector2(-210, -60)
		"rounds":
			g.S.player = (sp.p as Vector2) + Vector2(-60, 70)
		"herd":
			g.zoom = 1.0
			g.zoom_target = 1.0
			if at == 3:
				for i in range(o.spots.size()):
					o.spots[i].p = (o.site as Vector2) + Vector2.from_angle(float(o.gap) + 0.12 * (i - 1)) * (60.0 if i == 0 else 230.0 + 60.0 * i)
			g.S.player = (o.site as Vector2) + Vector2.from_angle(float(o.gap)) * 440.0
		"blight":
			g.zoom = 1.0
			g.zoom_target = 1.0
			g.S.player = (o.site as Vector2) + Vector2(150, 120)
			if at == 3:
				o.on = true
				o.left = 9
				for i in range(6):
					o.clots.append({"p": (o.site as Vector2) + Vector2.from_angle(0.3 + i * 0.5) * (250.0 + 40.0 * (i % 3)), "v": Vector2.ZERO, "hp": 2, "k": i % 2})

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
		"sprig":
			room.sprig.wait = 0.0
		"bloom":
			for i in range(3):
				var q: Vector2 = room.clear_spot(room.player.p + Vector2(44 * (i - 1), -60))
				room.allies.append({"name": "Crew", "p": q, "hp": 40.0, "max_hp": 100.0, "face": -PI * 0.5, "walk": 0.0, "moving": false, "cool": 9.0, "to": q, "down": i == 0, "slot": i,
					"folk": load("res://src/onfoot/folk.gd").armed("pilot", 40 + i)})
			room.thrown.blooms.append({"p": room.player.p + Vector2(-42, -12), "t": 0.0, "a": 0.0})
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
