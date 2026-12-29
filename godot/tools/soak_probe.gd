extends SceneTree
## Dev tool: goes to every place developer mode can jump to (src/core/dev_jump.gd)
## and plays there like someone mashing the keys: walks, shoots, slides, uses
## whatever is near, opens menus and presses their buttons. It looks for script
## errors, stuck screens and slow frames, not for a good game.
##   godot --headless --fixed-fps 30 --path godot -s res://tools/soak_probe.gd -- --fresh boss giant place:casino
##   (cat or cat:key; --part k/n a share of them; --frames N, 900 by default; --seed N;
##   --funcs N: each function's time in the 120 frames from the Nth on, with `yes c | godot -d`, for lag_top.py;
##   --skip N starts at the N+1st place, with the same dice as in the full run;
##   --near games goes only to those things (a list of the room, or `games`: arcade, pool, darts, galleries, races);
##   --mortal without god mode; --calm presses no menu buttons)
## Read it with `python3 godot/tools/soak_top.py log.txt`, which counts each
## error once with the places it came up in. It never writes a save.
var game: Node
var jobs: Array = []
var at := -1
var since := 0
var frame := 0
var frames := 900
var played := 0
var mortal := false
var calm := false
var by := ""                     # go only to what this list of a room holds
var funcs := false
var from := 0
var rng := RandomNumberGenerator.new()
var seed_ := 1
var held := {}                   # keycode or -button -> frames left
var worst := 0
var slow := 0
var spent := 0
var last := 0
var wrong := 0
var odd := ""                    # a number in the save that is none
var walked := 0.0
var menus := 0                    # frames something was open over the game
var was_at := Vector2.ZERO
var log_ := []                   # the last things done, for a slow frame or a stuck screen
const KEYS := [[KEY_E, 9], [KEY_SPACE, 4], [KEY_SHIFT, 3], [KEY_R, 1], [KEY_Q, 2], [KEY_V, 2], [KEY_C, 1], [KEY_G, 1], [KEY_X, 1], [KEY_Z, 1], [KEY_1, 1], [KEY_2, 1], [KEY_3, 1],
	[KEY_F, 2], [KEY_T, 2], [KEY_L, 1], [KEY_H, 1], [KEY_N, 1], [KEY_Y, 1], [KEY_U, 1], [KEY_B, 1], [KEY_ENTER, 2], [KEY_ESCAPE, 3], [KEY_TAB, 1], [KEY_M, 1], [KEY_I, 1], [KEY_J, 1], [KEY_LEFT, 1], [KEY_RIGHT, 1], [KEY_CTRL, 1], [KEY_QUOTELEFT, 1]]
## Buttons that leave the game, wipe it or open something outside it.
const NOT := ["quit", "exit", "reset", "wipe", "delete", "erase", "new game", "full screen", "fullscreen", "title", "import", "export", "reload", "report", "github", "copy", "download", "new career", "start over", "end test", "slot", "start fresh", "settings", "default", "via ", "achievements", "discard", "rebind", "controls", "press a key"]

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	OS.low_processor_usage_mode_sleep_usec = 0

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	var g = game
	if frame == 10:
		g.no_save = true
		_read(OS.get_cmdline_user_args())
		return next()
	var now := Time.get_ticks_usec()
	since += 1
	if since < 12 or g.scenes.busy() and played == 0:
		last = now
		if since > 3000:
			print("STUCK %s never arrived" % name_())
			return next()
		return false
	if played > 5:
		var ms := (now - last) / 1000
		spent += ms
		worst = maxi(worst, ms)
		if ms > 120:
			slow += 1
			print("SLOW %s | frame %d took %d ms | %s" % [name_(), played, ms, ", ".join(log_)])
	last = now
	played += 1
	if funcs and played == from + 1:
		print("FUNCS ", name_())
		EngineDebugger.profiler_enable("scripts", true, [400])
	if funcs and played == mini(from + 120, frames):
		EngineDebugger.profiler_enable("scripts", false)
	if odd == "" and not (game.S.player as Vector2).is_finite():
		odd = "the ship is at %s from frame %d" % [game.S.player, played]
	if played > frames:
		_let_go()
		if odd == "":
			odd = _broken(game.S, "S")
		if odd != "":
			print("BROKEN %s | %s" % [name_(), odd])
		print("DONE %s | mode=%s | avg %.1f ms, worst %d, slow %d, walked %d, menus %d, %d MB, %d nodes" % [name_(), where(), float(spent) / frames, worst, slow, walked, menus, OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		return next()
	_play()
	return false

func _read(a: PackedStringArray):
	var part := [1, 1]
	var i := 0
	while i < a.size():
		match a[i]:
			"--frames": frames = int(a[i + 1]); i += 1
			"--seed": seed_ = int(a[i + 1]); i += 1
			"--part": part = [int(a[i + 1].get_slice("/", 0)), int(a[i + 1].get_slice("/", 1))]; i += 1
			"--skip": at = int(a[i + 1]) - 1; i += 1
			"--near": by = a[i + 1]; i += 1
			"--mortal": mortal = true
			"--calm": calm = true
			"--funcs": funcs = true; from = int(a[i + 1]); i += 1
			_:
				if not a[i].begins_with("--"):
					var cat := a[i].get_slice(":", 0)
					if a[i].contains(":"):
						jobs.append([cat, a[i].substr(cat.length() + 1)])
					else:
						for e in game.devmode.jump.list(cat):
							jobs.append([cat, e[0]])
		i += 1
	jobs = range(jobs.size()).filter(func(j): return j % int(part[1]) == int(part[0]) - 1).map(func(j): return jobs[j])

## Where in the save a number is infinite or none at all, or "".
func _broken(x, path: String) -> String:
	if x is float and not is_finite(x) or (x is Vector2 or x is Vector3) and not x.is_finite():
		return "%s = %s" % [path, x]
	if x is Dictionary:
		for k in x:
			var o := _broken(x[k], "%s.%s" % [path, k])
			if o != "":
				return o
	elif x is Array:
		for i in range(x.size()):
			var o := _broken(x[i], "%s[%d]" % [path, i])
			if o != "":
				return o
	return ""

func name_() -> String:
	return "%s:%s" % jobs[at]

func where() -> String:
	var g = game
	var n = room()
	return "%s/%s" % [g.scenes.mode, "" if n == null else str(n.get_script().resource_path).get_file()]

func next() -> bool:
	at += 1
	since = 0
	played = 0
	worst = 0
	slow = 0
	spent = 0
	walked = 0.0
	menus = 0
	odd = ""
	log_ = []
	if at >= jobs.size():
		print("soak: %d places, %d refused" % [jobs.size(), wrong])
		OS.kill(OS.get_process_id())
		return true
	var g = game
	paused = false
	g.paused = false
	g.ui.close()
	if g.scenes.in_mode():
		g.scenes._unmount()
	if g.exchange.node != null:
		g.exchange.step_out()
	g.visible = true
	seed(seed_)
	rng.seed = seed_ * 1000 + at
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings["dev_mode"] = true
	g.settings["dev_god"] = not mortal
	g.settings["dev_test"] = true
	g.settings["binds"] = {}         # whatever it bound to what last time
	g.controls.apply()
	print("PLACE ", name_())
	if not g.devmode.jump.go({"cat": jobs[at][0], "key": jobs[at][1], "tier": 0, "kit": "auto"}):
		wrong += 1
		print("REFUSED ", name_())
		return next()
	return false

# ------------------------------------------------------------------- playing

func note(s: String):
	log_.append("%d %s" % [played, s])
	if log_.size() > 5:
		log_.pop_front()

func room():
	var g = game
	return g.exchange.node if g.exchange.node != null else g.scenes.mode_node

func _play():
	var at_ = room()
	var p: Vector2 = at_.player.p if at_ != null and at_.get("player") is Dictionary and at_.player.get("p") is Vector2 else game.S.player
	if p.distance_to(was_at) < 40.0:
		walked += p.distance_to(was_at)
	was_at = p
	menus += int(game.ui.blocking() or at_ != null and at_.get("modal") != null)
	if menus % 60 == 59 and (by == "" or menus % 420 == 419):             # long enough in there
		_press(KEY_ESCAPE, 2)
	for k in held.keys():
		held[k] -= 1
		if held[k] <= 0:
			_send(k, false)
			held.erase(k)
	if played % 12 == 1:             # which way
		for k in [KEY_W, KEY_A, KEY_S, KEY_D]:
			if rng.randf() < 0.36:
				_press(k, rng.randi_range(6, 30))
	if played % 7 == 0:
		_aim()
	if played % 5 == 0 and rng.randf() < 0.5:
		var sum := 0
		for k in KEYS:
			sum += k[1]
		var n := rng.randi() % sum
		for k in KEYS:
			n -= k[1]
			if n < 0:
				note(OS.get_keycode_string(k[0]))
				_press(k[0], 2 if rng.randf() < 0.75 else 40)
				break
	if played % 9 == 0 and rng.randf() < 0.6:
		_press(-MOUSE_BUTTON_LEFT if rng.randf() < 0.8 else -MOUSE_BUTTON_RIGHT, rng.randi_range(2, 24))
	if played % 40 == 20:
		_hop()
	if played % 15 == 8 and not calm:
		_button()

func _press(k: int, n: int):
	if not held.has(k):
		_send(k, true)
	held[k] = n

func _let_go():
	for k in held:
		_send(k, false)
	held.clear()

func _send(k: int, on: bool):
	if k < 0:
		var e := InputEventMouseButton.new()
		e.button_index = -k
		e.pressed = on
		e.position = root.get_mouse_position()
		e.global_position = e.position
		e.button_mask = (1 << (-k - 1)) if on else 0
		Input.parse_input_event(e)
		return
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = on
	Input.parse_input_event(e)

func _aim():
	var s := root.get_visible_rect().size
	var p := Vector2(rng.randf() * s.x, rng.randf() * s.y)
	var n = room()
	if n != null and n.get("enemies") is Array and not n.enemies.is_empty() and rng.randf() < 0.7:
		var q = n.enemies[rng.randi() % n.enemies.size()]
		if q is Dictionary and q.get("p") is Vector2 and n.get("world") is CanvasItem:
			p = n.world.get_global_transform_with_canvas() * (q.p as Vector2)
			p = p.clamp(Vector2(20, 20), s - Vector2(20, 20))
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)

## Beside something that stands here: whatever list of the room has places in it.
func _hop():
	var n = room()
	if n == null or not n.get("player") is Dictionary or not n.player.get("p") is Vector2:
		return
	var lists: Array = []
	for pr in n.get_property_list():
		if pr.type != TYPE_ARRAY or not (pr.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var l: Array = n.get(pr.name)
		if not l.is_empty() and l[0] is Dictionary and l[0].get("p") is Vector2:
			lists.append([pr.name, l])
	if n.get("games") != null and n.games.get("list") is Array and not n.games.list.is_empty():
		lists.append(["games", n.games.list])
		lists.append(["games", n.games.list])
	if by != "":
		if n.get("modal") != null and rng.randf() < 0.9:
			return                       # stay and play
		lists = lists.filter(func(l): return l[0] == by)
	if lists.is_empty():
		return
	var pick: Array = lists[rng.randi() % lists.size()]
	var q = pick[1][rng.randi() % pick[1].size()]
	if not q is Dictionary or not q.get("p") is Vector2:
		return
	for i in range(12):
		var p: Vector2 = q.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 44.0)
		if not n.has_method("blocked") or not n.blocked(p, 7.0):
			n.player.p = p
			note("hop " + pick[0])
			_press(KEY_E, 2)
			return

func _button():
	var l: Array = []
	_buttons(root, l)
	if l.is_empty():
		return
	var b: BaseButton = l[rng.randi() % l.size()]
	note("button '%s'" % [b.text if b is Button else b.name])
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	b.pressed.emit()

func _buttons(n: Node, l: Array):
	for c in n.get_children():
		if c is CanvasItem and not c.visible or c is CanvasLayer and not c.visible or c.is_queued_for_deletion():
			continue
		if c is BaseButton and not c.disabled:
			var t: String = (str(c.get("text")) + " " + c.tooltip_text).to_lower()
			if not NOT.any(func(w): return t.contains(w)):
				l.append(c)
		_buttons(c, l)
