extends SceneTree
## Dev tool: robots and vehicles at work in the game. Run under xvfb-run:
##   godot --path godot -s res://tools/machine_shot.gd -- out.png <what> [seconds] [zoom] [frames]
## what:
##   small | big   your fleet's small machines or its big ships in a belt, mining
##   drive[:deg] | arm[:deg] | pull | park[:deg] | wreck   the mech walking, drilling ore, on a wreck, waiting, burnt out
##     (deg: which way it faces, 90 is towards you)
##   tink | rollo | glim[:walk|look|cheer|work]   a companion bot with you in the hangar
## frames: how many shots to take, 0.12 s apart (out_1.png, out_2.png, ...).

const SMALL := ["drone", "drone", "collector", "robot", "deeprobot", "titan", "tanker", "shuttle"]
const BIG := ["barge", "freighter", "hauler", "crusher", "refinery", "excavator", "carrier", "platform"]

const GROUND := ["drive", "arm", "pull", "park", "wreck"]

var g: Node
var frame := 0
var out := "/tmp/machines.png"
var what := "small"
var secs := 3.0
var zoom := 2.0
var shots := 1
var taken := 0
var t0 := -1.0
var sc = null
var next := 0.0
var units: Array = []
var home := Vector2.ZERO
var way := 0.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: what = a[1]
	if a.size() > 2: secs = float(a[2])
	if a.size() > 3: zoom = float(a[3])
	if a.size() > 4: shots = int(a[4])
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(dt: float) -> bool:
	frame += 1
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		seed(1234)                 # the same place every time, to compare before and after
		g.ground.rng.seed = 1234
		g.S = g.new_state(true)
		g.rebuild_all()
		if what in ["small", "big"]:
			_belt()
		elif what.get_slice(":", 0) in GROUND:
			_ground()
		else:
			_hangar()
	if frame < 100:
		return false
	if t0 < 0.0:
		t0 = 0.0
		if what.get_slice(":", 0) in GROUND:
			sc = g.sites.scene()
			_mech()
	t0 += dt
	_hold()
	if t0 >= secs + next:
		var p := out if shots == 1 else "%s_%d.png" % [out.get_basename(), taken + 1]
		root.get_texture().get_image().save_png(p)
		print("shot: ", p)
		taken += 1
		next += 0.12
		if taken >= shots:
			OS.kill(OS.get_process_id())
			return true
	return false

func _belt():
	var w: Dictionary = g.world()
	var keys: Array = SMALL if what == "small" else BIG
	g.S.fuel = 1e6
	# the middle of the thickest bit of the belt
	var at: Vector2 = g.fleet.densest(int(g.S.current))
	at += Vector2(0, 700)            # clear of the rocks
	w.rocks = w.rocks.filter(func(r): return (r.p as Vector2).distance_to(at) > 600.0)
	g.S.player = at + Vector2(0, 95.0 if what == "small" else 0.0)      # your ship, clear of the rows
	g.S.velocity = Vector2.ZERO
	g.zoom = zoom
	var gap := 85.0 if what == "small" else 250.0
	for i in range(keys.size()):
		for k in range(g.db.data.UNITS.size()):
			if str(g.db.unit(k).key) == keys[i]:
				var u: Dictionary = g.fleet.new_unit(k, at + Vector2((i % 4 - 1.5) * gap, (i / 4 - 0.5) * gap * 0.8), 0, false)
				u.angle = [0.5, 0.9, 2.3, 5.6][i % 4]
				units.append([u, u.p, u.angle])
				w.units.append(u)
				u.cargo[0] = int(float(g.fleet.capacity(u)) * [0.45, 0.75][i / 4])

func _ground():
	for si in range(g.db.systems.size()):
		for wi in range(int(g.db.systems[si].first), int(g.db.systems[si].first) + int(g.db.systems[si].count)):
			g.S.current = wi
			for i in range(30):
				var o: Dictionary = g.ground.surface_offer()
				# daylight on a desert: camps and bunkers are lit for a mission
				if not o.is_empty() and str(o.type) == "clear" and str(g.sites.site(str(o.site_key)).get("ptype", "")) == "desert" and not str(g.sites.site(str(o.site_key)).get("kind", "")) in ["camp", "bunker", "cave", "crash"]:
					o.night = false
					o.erase("mtwist")
					g.ground.st().active = o
					g.settings[g.devmode.KEY] = true
					g.settings[g.devmode.GOD] = true
					g.sites.enter(str(o.site_key), 0, {})
					return

func _mech():
	sc._dev_storm = 0.0
	sc.zoom = zoom
	sc.hud.visible = false
	sc.enemies.clear()
	var R := preload("res://src/planets/mech.gd")
	g.sites.kit.rv().owned = true
	g.sites.kit.rv().wrecked = false
	sc.mech = R.new(sc, sc._free_spot(sc.ramp_p + Vector2(-20.0, 130.0)), 0.5)
	if what.begins_with("arm") or what == "pull":
		if sc.ore_nodes.is_empty():
			sc.ore_nodes.append({"p": sc.mech.p, "res": 0, "n": 40, "max": 40, "big": true, "v": 0})
		var o: Dictionary = sc.ore_nodes[0]
		o.n = o.max
		sc.mech.ang = _clear_way()
		o.p = sc.mech.p + Vector2.from_angle(sc.mech.ang) * 48.0
		if what.contains(":"):
			sc.mech.ang = deg_to_rad(float(what.get_slice(":", 1)))
			o.p = sc.mech.p + Vector2.from_angle(sc.mech.ang) * 48.0
		else:
			sc.mech.ang -= 0.4
		g.sites.kit.rv().hopper = {str(int(o.res)): 30}
		sc.mech.board()
		if what == "pull":
			sc.salvage_pts.append({"p": o.p, "kind": "part", "label": "Part", "t": -999.0, "done": false})
			o.p += Vector2(900, 0)
			sc.props.append(["vx_wreck_medium", o.p - Vector2(900, 30), 0.3, 1.0, 0])
			sc.mech.start_clamp(sc.salvage_pts[-1])
		else:
			sc.mech.start_arm(o)
	elif what.begins_with("drive"):
		sc.mech.board()
		way = deg_to_rad(float(what.get_slice(":", 1))) if what.contains(":") else _clear_way()
	elif what == "wreck":
		sc.mech.driving = true
		sc.mech.wreck()
		sc.player.p = sc._free_spot(sc.mech.p + Vector2(60, 20))
	else:
		if what.contains(":"):
			sc.mech.ang = deg_to_rad(float(what.get_slice(":", 1)))
		sc.player.p = sc._free_spot(sc.mech.p + Vector2(60, 10))

## The heading with the longest open run from the mech.
func _clear_way() -> float:
	var best := 0.0
	var far := -1.0
	for i in range(24):
		var a := TAU * i / 24.0
		var d := 0.0
		while d < 900.0 and sc._move(sc.mech.p + Vector2.from_angle(a) * d, Vector2.from_angle(a) * 10.0, 13.0).distance_to(sc.mech.p + Vector2.from_angle(a) * (d + 10.0)) < 1.0:
			d += 10.0
		if d > far:
			far = d
			best = a
	return best

func _hangar():
	var kind := what.get_slice(":", 0)
	g.S.credits = 1e6
	g.companions.buy(kind)
	for b in g.companions.owned():
		g.companions.set_active(int(b.id))
	g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR", "sub": ""})
	sc = g.exchange.node
	sc.zoom = zoom
	home = sc.player.p + Vector2(0, -110)      # out on the deck, clear of the ship
	sc.hud.visible = false
	sc.player.p = home
	if sc.get("buddy") != null:
		sc.buddy.p = home + Vector2(26, 8)

func _hold():
	if what in ["small", "big"]:
		g.zoom = zoom
		g.zoom_target = zoom
		g.ui.visible = false
		g.rewards.visible = false
		g.S.velocity = Vector2.ZERO
		for e in units:             # held in place so the shot shows them all
			var u: Dictionary = e[0]
			u.p = e[1]
			u.angle = e[2]
			var r: Dictionary = g.fleet.R(u)
			r.cut = g.time
			r.hose = true
			r.th = 0.6
			if str(g.db.unit(int(u.kind)).key) == "robot":
				u.state = "attached"
			r.ore = {"p": u.p + Vector2(20, 0), "n": 5}
	elif what.begins_with("drive") and sc != null:
		# full throttle, weaving down the clearest line
		var rv = sc.mech
		rv.speed = 170.0
		rv.ang = way + 0.35 * sin(t0 * 2.2)
		rv.walk += 170.0 / 60.0
	elif sc != null and sc.get("buddy") != null and sc.buddy != null:
		var pose := what.get_slice(":", 1) if what.contains(":") else ""
		sc.player.face = PI * 0.5
		sc.player.p = home
		if pose == "walk":
			sc.player.p = home + Vector2(70.0 * sin(t0 * 1.4), 0)
		else:
			sc.buddy.p = home + Vector2(44, 12)      # beside you, facing out
			sc.buddy.face = 1.1
			if pose == "":
				sc.buddy.act = ""
		if pose in ["look", "cheer", "work"] and "gone" in sc.buddy:
			sc.buddy.act = pose
			sc.buddy.act_t = fposmod(t0, 0.9)
			if sc.buddy.emote.is_empty():
				sc.buddy.say(["heart", "note", "bang", "zap"][int(t0) % 4])
