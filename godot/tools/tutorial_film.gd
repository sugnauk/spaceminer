extends SceneTree
## Dev tool: plays the tutorial from a new game with the real keys, following
## Glim and the autopilot, and saves a picture at each part of it.
##   xvfb-run -a godot --fixed-fps 30 --path godot -s res://tools/tutorial_film.gd -- --fresh out_dir base_index job [step]
## base_index is a base.OPTIONS index, job a first_job.gd key (repair, mine,
## drone), step one to jump to (job, shop). It prints when each step starts, in seconds of play, so it also
## shows whether every part can be finished. The drone and
## the ore are done for you once you reach them.

const LIMIT := 420.0            # s of play before it gives up

var game: Node
var frame := 0
var out := "/tmp"
var base_i := 0
var job := "repair"
var from := ""                 # start at this step (guided_start.gd dev_jump)
var clock := 0.0
var last := ""
var last_node = null
var held := {}
var shots: Array = []           # [name, s from now]
var taken := {}
var pressed := 0.0
var stuck := 0.0
var was := Vector2.ZERO
var render := 0
var hull_was := 1.0

func _initialize():
	var args: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return not a.begins_with("--"))
	out = args[0]
	base_i = int(args[1])
	job = args[2]
	from = args[3] if args.size() > 3 else ""
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func hold(action: String, on: bool):
	if on and not held.has(action):
		Input.action_press(action)
		held[action] = true
	elif not on and held.has(action):
		Input.action_release(action)
		held.erase(action)

func steer(d: Vector2):
	hold("move_left", d.x < -0.3)
	hold("move_right", d.x > 0.3)
	hold("move_up", d.y < -0.3)
	hold("move_down", d.y > 0.3)

func shot(n: String, wait := 0.0):
	if not taken.has(n):
		taken[n] = true
		shots.append([n, wait])

func _process(dt: float) -> bool:
	frame += 1
	if frame < 20:
		return false
	var g = game
	var gs = g.guided
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		if g.ui.modal.visible:
			g.ui.modal.hide()
		gs.set_step("base")
		if from != "":
			g.base.choose(base_i)
			gs.dev_jump(from + ":" + job)
		else:
			gs.pick(base_i)
		return false
	if render > 0:
		render -= 1
		if render == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, shots[0][0]])
			shots.remove_at(0)
			RenderingServer.render_loop_enabled = false
		return false
	clock += dt
	pressed = maxf(0.0, pressed - dt)
	if not shots.is_empty():
		shots[0][1] -= dt
		if shots[0][1] <= 0.0:
			RenderingServer.render_loop_enabled = true
			render = 4
			steer(Vector2.ZERO)
			return false
	if gs.step() != last:
		last = gs.step()
		stuck = 0.0
		print("%6.1f s  %s  %s" % [clock, last, gs.objective()[1]])
	if last == "done" or clock > LIMIT:
		print("END at %s after %.0f s, %d CR" % [last, clock, int(g.S.credits)])
		OS.kill(OS.get_process_id())
		return true
	if gs.scene() != null:
		foot(gs, gs.scene(), dt)
	else:
		space(gs, dt)
	return false

func foot(gs, n, dt: float):
	if n.get("player") == null or game.exchange.busy():
		steer(Vector2.ZERO)
		return
	var me: Vector2 = n.player.p
	var mt: Array = gs.marker_target()
	match last:
		"walk":
			shot("%d_1_wake" % base_i, 1.0)
			steer(Vector2.DOWN if fmod(clock, 4.0) < 2.0 else Vector2.RIGHT)
			return
		"tour":
			if gs.talk_t > 0.0:
				shot("%d_2_%s" % [base_i, str(gs.TOUR[int(gs.st().stop)][0])], 0.8)
				steer(Vector2.ZERO)
				return
			shot("%d_2_follow" % base_i, 1.5)
		"launch", "deck":
			if bool(n.player.get("seated", false)) and pressed <= 0.0:
				pressed = 3.0
				if last == "launch":
					n.leave()
				else:
					n.interact()
				steer(Vector2.ZERO)
				return
			if last == "deck":
				shot("%d_6_docked" % base_i, 3.0)
		"shop":
			if n.modal != null:
				return
			if not mt.is_empty() and me.distance_to(mt[0]) < 200.0:
				shot("%d_7_shop%d" % [base_i, (gs.st().shops as Array).size()], 0.4)
			if gs.shops_left().is_empty() and not bool(gs.st().bought):
				shot("%d_7_look" % base_i, 0.0)
				if shots.is_empty():
					game.S.credits -= 120.0      # buying is a click in the shop's window
				return
		"careers":
			shot("%d_8_careers" % base_i, 1.5)
			steer(Vector2.ZERO)
			if shots.is_empty():
				gs.finish()
			return
	if last == "pick" and gs.picker != null:
		shot("%d_3_pick" % base_i, 0.6)
		steer(Vector2.ZERO)
		if shots.is_empty():
			gs.picker.choose(job)
		return
	if mt.is_empty():
		steer(Vector2.ZERO)
		return
	if last == "board":
		shot("%d_4_board" % base_i, 2.0)
	# walk after Glim; once it waits at the mark, press use
	var to: Vector2 = gs.bot.p if me.distance_to(gs.bot.p) > 26.0 and me.distance_to(mt[0]) > 60.0 else mt[0]
	if gs.bot.path.size() > 0 and me.distance_to(gs.bot.p) < 30.0:
		to = gs.bot.p
	steer((to - me).normalized())
	if last in ["pick", "board", "deck", "shop"] and me.distance_to(mt[0]) < 46.0 and pressed <= 0.0:
		if last != "shop" or str(mt[1]).begins_with("LIFT"):
			pressed = 1.5
			n.interact()
	stuck = stuck + dt if me.distance_to(was) < 0.2 else 0.0
	was = me
	if stuck > 4.0:
		stuck = 0.0
		print("   stuck at %s on the way to %s, Glim at %s, %s" % [str(me.round()), str(mt), str(gs.bot.p.round()), str(n.room_at(me).get("key", "")) if n.has_method("room_at") else ""])
		n.player.p = gs.bot.p

func space(gs, dt: float):
	var g = game
	var hull: float = g.damage.hull_frac() if g.get("damage") != null else 1.0
	if hull < hull_was - 0.02:
		print("   hull %d%% at %s, %.1f s, going %d" % [int(hull * 100), str((g.S.player as Vector2).round()), clock, int((g.S.velocity as Vector2).length())])
	hull_was = hull
	match last:
		"fly":
			shot("%d_5_fly" % base_i, 2.5)
			steer(Vector2.RIGHT.rotated(clock * 0.7))
			hold("boost", fmod(clock, 6.0) > 4.0)
			hold("cruise", fmod(clock, 6.0) < 4.0)
			return
		"job":
			steer(Vector2.ZERO)
			hold("boost", false)
			hold("cruise", false)
			var o: Dictionary = gs.job()
			if o.is_empty():
				return
			var t: Dictionary = g.jobs.target(o)
			if bool(gs.st().handed):
				if not taken.has("%d_5_job" % base_i):
					print("   handed over %d from the target, going %d" % [int((g.S.player as Vector2).distance_to(t.p)), int((g.S.velocity as Vector2).length())])
				shot("%d_5_job" % base_i, 2.0)
				if shots.is_empty():
					if job == "dock":
						for d in g.ground.picket(g.ground.active()):
							g.combat.destroy(int(o.planet), d)
					elif job == "mine":
						g.S.cargo[int(o.res)] = int(o.n)
		"station":
			steer(Vector2.ZERO)
			if fmod(clock, 5.0) < dt:
				print("   %.0f s: %d to go at %d, autopilot %s" % [clock, int((g.S.player as Vector2).distance_to(gs.station_port().p)), int((g.S.velocity as Vector2).length()), str(g.ship.autopilot)])
			if g.interact.current().get("kind", "") == "dock" and pressed <= 0.0:
				shot("%d_5_dock" % base_i, 0.0)
				if shots.is_empty():
					pressed = 5.0
					print("   docking at %.1f s" % clock)
					g.interact.use()
