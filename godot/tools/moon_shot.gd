extends SceneTree
## Dev tool: pictures of a fight in the deep (galaxy/deep/), in the real game.
##   godot --path godot -s res://tools/moon_shot.gd -- out_prefix [what,what...] [hull_key] [zoom]
## what is place:x,y (the way in, at a point of it, units from the middle), or
## move@seconds for a move of the fight: lunge@1.2, coil@6; stage number after
## a slash: bite/1@3.0; more pictures of the same go: gust@2.0+2.3+2.6. "way@x" stands x units down the way in and lets the worm
## cross. outside: the moon from space, its hunt taken (alone in the list).
## after: the same with the beast dead (the Sun moth's has the butterflies of flight/flutter.gd).
## clean: no HUD. plain: nothing of it glows gold. follow: the camera on the beast instead of you (storm). nebula: the Nebula leviathan and its sea instead; there
## "gullet@x" stands x units down its throat, "inside:move@s" is a move of its
## heart and "dying@s" its end. ring: the Ring eel; there "chase@0.6" is you in
## its wake, so far (0..1) on the way to catching it. hole: the Black hole
## nautilus; there "fall@0.6" is you so far (0..1) on the way in, "inside:0.45:0.5@1" in
## its shell (turns in, how far across), "inside:heart@4" before its heart. sun: the Sun moth,
## "fall" as for the nautilus. grave: the Ship eater, wound: the Moon drinker
## (flood@s: its dome runs over), the same. chain: the Chain ("calm@s" as it lets
## you go; ram: the Old Ram, squat: the Squatter, both in a Warhammer), and with outside it as you meet it in open space, "outside@s". Run under xvfb-run.

var g
var frame := 0
var jobs: Array = []
var out := "/tmp/deep_"
var hull := ""
var zoom := 0.0
var clean := false
var plain := false
var follow := false               # the camera stays on the beast (storm)
var snap := 0                     # frames the camera jumps to where you were put
var beast := "moon"
var cur: Array = []
var t0 := 0.0
var n := 0
var wait := 0
var more: Array = []              # seconds of the pictures still to come of this move

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	for q in a[1].split(","):
		if q == "clean":
			clean = true
		elif q == "plain":
			plain = true
		elif q == "follow":
			follow = true
		elif q in ["nebula", "moon", "ring", "storm", "hole", "sun", "grave", "wound", "chain", "ram", "squat"]:
			beast = q
		else:
			jobs.append(q)
	if a.size() > 2: hull = a[2]
	if a.size() > 3: zoom = float(a[3])
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false      # only the last frames before each picture are drawn: it needs --fixed-fps 60
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 30:
		if g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == (hull if hull != "" else "warhammer" if beast in ["ram", "squat"] else "sparrow"):
				g.S.hull_id = i
		g.rebuild_all()
		g.ship.compute()
		if jobs[0].begins_with("after"):
			g.dhunts.st().husk = {"wi": int(g.S.current), "p": Vector2(-2600, 2200), "beast": beast}
			g.S.player = Vector2(-2380, 2340)
			return false
		if beast == "chain" and jobs[0].begins_with("outside"):
			g.drifter.st().met = true
			g.drifter.come("%d:shot" % int(g.S.current), Vector2(2700, 1500))
			g.drifter.run = 0.2
			g.S.player = Vector2(2700, 1560)
			return false
		if "outside" in jobs:
			g.dhunts.st().open = g.dhunts.make(1, beast)
			g.dhunts.st().open.planet = int(g.S.current)
			g.dhunts.st().open.site = Vector2(-2600, 2200)
			g.dhunts.take()
			g.S.player = Vector2(-2600, 2390)
			return false
		g.S.player = Vector2(-2600, 2200)
		g.deep.enter(beast, {"tier": 2})
		g.deep.fade = 1.0
	if frame == 32:
		g.ui.notes.visible = false
	if frame == 32:
		g.deep.fade = 0.0
		if clean and g.deep.hud != null:
			g.deep.hud.visible = false
		g.ui.toasts.clear() if g.ui.get("toasts") is Array else null
		if clean:
			g.ui.visible = false
	if frame <= 40:
		return false
	g.S.flag_hp = g.combat.flag_max()
	if g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	if cur.is_empty():
		if jobs.is_empty():
			return true
		_begin(jobs.pop_front())
		return false
	if follow and g.deep.w != null and g.deep.w.has_method("seen"):
		g.camera.position = g.deep.w.seen(g.deep.w.v3(g.deep.w.at, g.deep.w.height())) + g.deep.AT
	elif snap > 0:
		snap -= 1
		g.camera.position = g.deep.focus(g.S.player) if g.deep.w != null else g.S.player
	if plain and g.deep.w != null:
		g.deep.w.goals.sets = []
	if zoom > 0.0:
		g.zoom = zoom
		g.zoom_target = zoom
	if str(cur[0]) in ["outside", "after"]:
		g.S.velocity = Vector2.ZERO
	var w = g.deep.w
	if w == null:
		pass
	elif str(cur[0]) == "place" or str(cur[0]) == "way":
		g.S.player = cur[2]
		g.S.velocity = Vector2.ZERO
	elif w.stage == "fight":
		g.deep.auto = true
	if wait > 0:
		wait -= 1
		if wait == 0:
			g.get_viewport().get_texture().get_image().save_png("%s%d.png" % [out, n])
			if g.deep.w != null and g.deep.w.has_method("seen"):
				print("picture %d: the ray at %s" % [n, g.get_viewport().get_canvas_transform() * (g.deep.w.seen(g.deep.w.v3(g.deep.w.at, g.deep.w.height())) + g.deep.AT)])
			n += 1
			if more.is_empty():
				cur = []
			else:
				cur[1] = more.pop_front()
			RenderingServer.render_loop_enabled = false
		return false
	# nothing is drawn while it only waits (needs --fixed-fps 60; no particles on the graphics card here)
	RenderingServer.render_loop_enabled = snap > 0 or g.time - t0 >= float(cur[1]) - 0.1
	if g.time - t0 >= float(cur[1]):
		RenderingServer.render_loop_enabled = true
		wait = 4
	return false

func _begin(q: String):
	var w = g.deep.w
	var sec := float(q.get_slice("@", 1)) if q.contains("@") else 1.0
	var what := q.get_slice("@", 0)
	t0 = g.time
	snap = 12
	more = Array(q.get_slice("@", 1).split("+")).map(func(x): return float(x)).slice(1) if q.contains("@") else []
	if what in ["outside", "after"]:
		cur = [what, 2.0 if what == "outside" and beast != "chain" else sec]
		return
	if what.begins_with("place"):
		var at := Vector2(float(q.get_slice(":", 1).get_slice("x", 0)), float(q.get_slice(":", 1).get_slice("x", 1)))
		cur = ["place", 1.2, at + g.deep.AT]
		return
	if what == "way":
		var i := clampi(int(sec / g.deep.h.WAY), 0, g.deep.h.way.size() - 1)
		cur = ["way", 1.55, g.deep.h.way[i] + g.deep.AT]
		return
	if beast == "hole" and what.begins_with("inside"):
		# inside:turn:across@s in its shell's hall, inside:heart@s in the room of its heart
		if w.inner == null:
			w.stage = "fight"
			w.pools = w.pools.map(func(_k): return 0.0)
			w._go_inside()
		g.S.velocity = Vector2.ZERO
		g.deep.auto = what.ends_with("heart")
		g.S.player = g.deep.AT + (Vector2(420, 190) if what.ends_with("heart") else g.deep.h.at_turn(float(what.get_slice(":", 1)), float(what.get_slice(":", 2))))
		cur = [what, sec]
		return
	if what == "gullet" or what.begins_with("inside"):
		if not w.inside:
			w.hp = w.top * 0.34
			w.stage = "fight"
			w.body.neck = false
			w._swallowed()
		if what == "gullet":
			w.stage = "gullet"
			cur = ["place", 1.3, Vector2(sec - 2400.0, w._throat(sec - 2400.0).x) + g.deep.AT]
			return
		what = what.get_slice(":", 1)
		if w.stage == "gullet":
			g.S.player = g.deep.AT + Vector2(-480, 60)
			g.zoom = 0.82
			w._gullet(0.001)
		w.start(what, 1.0)
		cur = [what, sec]
		return
	if what == "chase":
		w.stage = "tunnel"
		w.close = sec
		w.q.x = lerpf(3300.0, 1500.0, smoothstep(0.0, 1.0, sec))
		g.deep.auto = true
		cur = [what, 2.6]
		return
	if what == "fall":
		w.close = sec
		g.zoom = 0.8
		g.zoom_target = 0.8
		g.deep.auto = true
		cur = [what, 1.6]
		return
	if beast in ["ring", "hole", "sun", "grave", "wound", "chain", "ram", "squat"] and what in ["dying", "calm"]:
		w.stage = "fight"
		if beast == "chain":
			w.begin()
			g.S.player = g.deep.AT + Vector2(60, 160)
			if what == "calm":
				w._soothe()
				cur = [what, sec]
				return
			w.pools = w.pools.map(func(_k): return 0.0)
		if beast == "sun":
			w.begin()
			w.glare = 0.0
			w.fan = 0.1
			w.q = Vector2(0, -130)
			w.pools = w.pools.map(func(_k): return 0.0)
		elif beast == "grave":
			w.begin()
			w.q = Vector3(0, -250, 40)
			w.pools = w.pools.map(func(_k): return 0.0)
		elif beast == "wound":
			w.begin()
			for c in range(6):
				w.wound(c, 1.0e6) if c < 5 else null
			w.pools = w.pools.map(func(_k): return 0.0)
		elif beast == "ram":
			w.begin()
			w.p = 2
			w.lay(Vector3(420, -170, 0), Vector3(1, 0.12, 0))
			w.pools = w.pools.map(func(_k): return 0.0)
		elif beast == "squat":
			w.begin()
			_bare(w)
			w.pools = w.pools.map(func(_k): return 0.0)
		w._die()
		g.deep.auto = true
		cur = [what, sec]
		return
	if what == "dying":
		if beast == "storm" or not w.inside:
			w.stage = "fight"
			if beast != "storm":
				w._swallowed()
		w._die()
		cur = [what, sec]
		return
	if w.stage == "tunnel":
		g.S.player = g.deep.AT + (Vector2(-330, 250) if beast == "moon" else Vector2(60, 120) if beast == "ring" else Vector2(-160, 190) if beast == "storm" else Vector2(0, 520) if beast == "hole" else Vector2(60, 300) if beast in ["sun", "grave", "wound", "ram", "squat"] else Vector2(120, 90) if beast == "chain" else Vector2(-380, 200))
		w.size_up(2)
		w.begin()
		g.zoom_target = 0.8
		g.zoom = 0.8
	if what.contains("/"):
		w.p = int(what.get_slice("/", 1))
		w.hp = w.top * [1.0, 0.6, 0.3][w.p]
		if beast == "hole":
			for c in range(9):
				w.pools[c] = 0.0 if c < w.p * 3 else w.room_full()
		elif beast == "sun":
			for c in range(6):
				if c < w.p * 2:
					w.wound(c, 1.0e6)
			w.goals.owed = false
		elif beast == "grave":
			w.q = Vector3(0, -250, 40)
			w._drift(0.0)
			for c in range(w.p * 2):
				w.wound(c, 1.0e6)
			w.goals.owed = false
		elif beast in ["ram", "squat"]:
			for i in range(w.p):
				for c in w.SETS[i]:
					w.pools[c] = 0.0
			if beast == "squat" and w.p == 2 and not w.naked:
				_bare(w)
		elif beast == "chain":
			for c in range(w.p * 2):
				w.pools[c] = 0.0
		elif beast == "wound":
			for c in range(w.p * 2):
				w.pools[c] = 0.0
				w.plates[c * 3] = false
				w.plates[(c * 5 + 7) % 16] = false
			w.h.open_to = w.OPENS[w.p]
			w.h.open = w.h.open_to
		what = what.get_slice("/", 0)
	if what != "arrive":
		w.again()
		w.done(0.0)
		if beast == "ring":
			w.q = Vector2(690, -185) if w.p < 2 else Vector2(-1000, -60)
			w.heat = 1.0 if w.p > 0 else 0.1
			if w.p < 2:
				for i in range(w.trail.size()):
					w.trail[i].y = -185.0
		elif beast == "hole":
			w.orbit = -0.9 if w.p % 2 == 0 else 2.4
			w.q = Vector2.from_angle(w.orbit) * w.float_r()
			g.S.player = g.deep.AT + Vector2.from_angle(w.orbit + 0.42) * 1500.0
			w.a = (w.me() - w.q).angle()
		elif beast == "sun":
			w.q = Vector2(0, -130)
			w.glare = 0.0
			g.S.player = g.deep.AT + Vector2(60, 300)
		elif beast == "grave":
			w.q = Vector3(0, -250, 40)
			for i in range(w.arms.size()):
				w.arms[i].tip = w.q + w.REST[i]
			g.S.player = g.deep.AT + Vector2(60, 330)
		elif beast == "chain":
			w.turn = 0.0
			w.o.a0 = 2.35
			for k in w.to:
				w.o[k] = w.to[k]
			w._rest()
			w.hq = w.h_to
			w._lay(1.0)
			g.S.player = g.deep.AT + Vector2(120, 90)
		elif beast == "wound":
			w.fill = 1.0 if what == "flood" else [0.45, 0.6, 0.7][w.p]
			g.S.player = g.deep.AT + Vector2(120, 360)
		elif beast == "squat":
			if not w.naked:
				w.put_down(Vector2(-60, -200), 0.5, 0.0)
			else:
				w.at = Vector2(60, -220)
				w.yaw = 1.1
			g.S.player = g.deep.AT + (Vector2(-160, 330) if what in ["hide", "swing"] else Vector2(420, 260))
			g.S.facing = PI
			g.zoom = 0.62
			g.zoom_target = 0.62
		elif beast == "ram":
			w.lay(Vector3(-520, -330, 0), Vector3(1, 0.15, 0))
			w.spd = 400.0
			g.S.player = g.deep.AT + Vector2(330, 250)
			g.S.facing = PI
			g.zoom = 0.62
			g.zoom_target = 0.62
		else:
			if beast == "storm":
				w.at = Vector2(360, -220)
				w.q.alt[0] = -125.0
			else:
				w.body.lay(range(30).map(func(i): return Vector3(1500.0 + i * 90.0, 900.0, -100)))
		w.start(what, 1.0)
		w.seq = ["bite"] if beast == "moon" else ["flat"] if beast == "ring" else ["rest"] if beast == "storm" else ["fill"] if beast == "hole" else ["bask"] if beast == "sun" else ["gulp"] if beast == "grave" else ["drink"] if beast == "wound" else ["draw"] if beast == "chain" else ["spent"] if beast == "ram" else ["hide"] if beast == "squat" and w.p < 2 else ["try"] if beast == "squat" else ["flop"]
		w.si = 0
	cur = [what, sec]

## The Squatter with its ship already on the frame.
func _bare(w):
	w.husk = {"mouth": Vector2(-250, -250), "way": 0.35, "z": w.FLOOR + 40.0, "roll": 0.5, "v": 0.0, "down": true}
	w.naked = true
	w.pull = 0.0
	w.pull_to = 0.0
	w.p = 2
	w.goals.fall = "try"
