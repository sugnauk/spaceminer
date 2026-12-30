extends SceneTree
## Dev tool: a contact sheet of ship abilities (src/flight/ability_fx.gd),
## each fired at a fresh ring of enemies and caught at the times you give.
##   xvfb-run -a godot --path godot --fixed-fps 30 -s res://tools/ability_shot.gd -- out.png [list] [cols] [hull] [zoom] [cell]
## list: comma list of key@t+t+t (seconds after the key press), for example
## "arc_wave@0.2+0.45,emp_burst@0.6". "e:lance@1.2" is an enemy's
## (foe_abilities.gd DEFS) from a ship that carries it, alone beside you; name
## the ship with "e:hook:rust:gunship@0.5" (seconds into its wind-up). "u:lance@1.0" an ultimate, "hop@2.5+3.1+4" a
## lightspeed hop. "bench" as the list prints the frame time with everything
## going off at once instead (leave out --fixed-fps). cell: "w,h" of each picture (default 800,500).

var game: Node
var frame := 0
var out := "/tmp/abilities.png"
var jobs: Array = []       # [key, time]
var at := -1
var cols := 3
var hull := "talon"
var zoom := 1.3
var cell := Vector2i(800, 500)
var t0 := 0.0
var shots: Array = []
var key := ""
var cast := false
var bench := -1            # frames measured
var t_us := 0
var held := {}             # an enemy's warships, kept where they are for the picture

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1: out = a[0]
	if a.size() >= 2 and a[1] == "bench":
		bench = 0
		a[1] = "arc_wave@99"
	for j in (a[1] if a.size() >= 2 else "arc_wave@0.25+0.5").split(","):
		var b: PackedStringArray = j.split("@")
		jobs.append([b[0], Array(b[1].split("+")).map(func(x): return float(x))])
	if a.size() >= 3: cols = int(a[2])
	if a.size() >= 4: hull = a[3]
	if a.size() >= 5: zoom = float(a[4])
	if a.size() >= 6: cell = Vector2i(int(a[5].get_slice(",", 0)), int(a[5].get_slice(",", 1)))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _next():
	var g = game
	at += 1
	if at >= jobs.size():
		var rows := ceili(float(shots.size()) / cols)
		var im := Image.create(cell.x * mini(cols, shots.size()), cell.y * rows, false, Image.FORMAT_RGB8)
		for i in range(shots.size()):
			im.blit_rect(shots[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
		im.save_png(out)
		quit()
		return
	key = str(jobs[at][0])
	held.clear()
	g.ui.visible = not key.begins_with("e:")
	g.abilities.clear()
	g.foeab.clear()
	g.ults.clear()
	g.blasts.clear()
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2(30, 0)
	g.S.facing = -0.35
	g.S.worlds[int(g.S.current)].warships = []
	var i := 0
	if key.begins_with("e:"):
		var q := key.split(":")
		var c := q[3] if q.size() > 3 else ""
		for k in g.foeab.CLASS_KIT:
			if c == "" and g.foeab.CLASS_KIT[k].has(q[1]):
				c = k
		_foe(g, q[2] if q.size() > 2 else "vharr", c if c != "" else "gunship", Vector2(115, -25))
		if q[1] == "overcharge":           # somebody to shield
			_foe(g, q[2] if q.size() > 2 else "vharr", "gunship", Vector2(120, 80)).sh = 0.0
		cast = false
		t0 = float(g.time)
		return
	for c in ([] if key == "hop" else ["fighter", "destroyer", "gunship", "interceptor"]):
		var s: Dictionary = g.combat.spawn(int(g.S.current), "vharr", c, g.S.player + Vector2.from_angle(-0.35 + i * 1.7) * [150.0, 175.0, 130.0, 160.0][i])
		s.hp = 1e6
		s.a = i * 1.3
		i += 1
	cast = false
	t0 = float(g.time)

func _foe(g, fac: String, c: String, at: Vector2) -> Dictionary:
	var s: Dictionary = g.combat.spawn(int(g.S.current), fac, c, g.S.player + at)
	s.hp = 1e6
	s.a = PI
	s.aggro = true
	s.state = "engage"
	var h: Array = g.combat_view.hull_of(g.vworld.layer, s)
	s.p = g.S.player + at + Vector2(g.vworld.layer.size_of(str(h[0])).x * float(h[1]) * 0.5, 0)
	held[int(s.id)] = s.p
	var cd := {}                   # it does nothing but what it is told
	for k in g.foeab.DEFS:
		cd[k] = 1e6
	g.foeab.kits[int(s.id)] = cd.keys()
	g.foeab.cds[int(s.id)] = cd
	return s

## A brawl's worth: every 12 frames another round of abilities from both sides.
func _bench(g) -> bool:
	if bench == 0:
		t_us = Time.get_ticks_usec()
	if bench % 12 == 0:
		var ab = g.abilities
		for k in ["arc_wave", "swarm_rockets", "hunter_drones", "shield_overcharge"]:
			ab.fire(k)
		if bench % 24 == 0:
			ab.fire("emp_burst")
			ab._open_well(g.S.player + Vector2(120, 60))
		var ws: Array = g.S.worlds[int(g.S.current)].warships
		for i in range(ws.size()):
			g.foeab._start(ws[i], ["lance", "torpedo", "flak", "arc"][i % 4])
	bench += 1
	if bench > 60:
		print("bench: %.0f ms a frame" % ((Time.get_ticks_usec() - t_us) / 60000.0))
		quit()
	return false

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		g.S.fuel = 1e6
		if g.get("devmode") != null and g.devmode.has_method("set_god"):
			g.devmode.set_god(true)
		_next()
		return false
	if at < 0 or at >= jobs.size():
		return false
	g.zoom = zoom
	g.S.flag_hp = g.combat.flag_max()
	g.S.energy = float(g.ship.st.capacitor)
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	if bench >= 0:
		return _bench(g)
	for s in g.S.worlds[int(g.S.current)].warships:
		if held.has(int(s.id)):
			s.p = held[int(s.id)]
			g.S.player = Vector2(-2600, 2200)
			g.S.velocity = Vector2.ZERO
			g.S.facing = -0.1
			if not cast or key.begins_with("e:") and not key.contains("broadside"):
				s.a = (g.S.player - s.p).angle()
	var t := float(g.time) - t0
	if key.begins_with("e:"):      # by the clock of the wind-up itself, with no shots in the way
		for i in range(g.dogfight.b_life.size()):
			g.dogfight.b_life[i] = 0.0
		for id in g.foeab.winding:
			t = float(g.foeab.winding[id].max) - float(g.foeab.winding[id].t)
	# only the frames just before a picture are drawn (this needs --fixed-fps)
	RenderingServer.render_loop_enabled = not key.begins_with("e:") or cast and not jobs[at][1].is_empty() and t > float(jobs[at][1][0]) - 0.2
	if not cast and t > (0.8 if at == 0 else 0.1):
		cast = true
		t0 = float(g.time)
		t = 0.0
		if key.begins_with("e:"):
			g.foeab._start(g.S.worlds[int(g.S.current)].warships[0], key.get_slice(":", 1))
		elif key.begins_with("u:"):
			var k := key.substr(2)
			g.ults.wind = {"k": k, "t": float(g.ults.def(k).wind), "max": float(g.ults.def(k).wind), "hull": int(g.S.hull_id)}
		elif key == "hop":
			g.universe.st().drive = 100.0
			g.lightspeed.auto_hop = false
			for q in range(200):       # somewhere clear of rocks
				g.S.player = Vector2.from_angle(q * 2.4) * (3000.0 + q * 60.0)
				g.waypoint = g.S.player * 0.2
				if g.lightspeed.block(g.lightspeed.pick()) == "":
					break
			print("hop: ", g.lightspeed.engage(g.lightspeed.pick()))
		else:
			var w := float(g.abilities.def(key).wind)
			if w > 0.0:
				g.abilities.charging = {"k": key, "t": w, "max": w}
			else:
				g.abilities.fire(key)
	var ts: Array = jobs[at][1]
	if cast and not ts.is_empty() and t >= float(ts[0]):
		ts.pop_front()
		var im := root.get_texture().get_image()
		var c := Vector2i(im.get_size()) / 2 + (Vector2i(int(115 * zoom), 0) if key.begins_with("e:") else Vector2i.ZERO)
		im.convert(Image.FORMAT_RGB8)
		shots.append(im.get_region(Rect2i(c - cell / 2, cell)))
		if ts.is_empty():
			_next()
	return false
