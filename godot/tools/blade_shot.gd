extends SceneTree
## Dev tool: the energy blade and shield of a set of armour (onfoot/arc_pairs.gd)
## at work in a real site, as stills. Run under xvfb-run:
##   godot --path godot -s res://tools/blade_shot.gd -- out_prefix <set> [zoom] [first moment]
## Saves <out_prefix>_<moment>.png: rest, block, cut, rush, special.
var game: Node
var frame := 0
var out := "/tmp/blade"
var key := "dread"
var zoom := 2.0
var step := 0
var at := 0
var room
var spot := Vector2.ZERO
var dir := Vector2.RIGHT
const MOMENTS := ["rest", "block", "cut", "rush", "special"]
const WAIT := [30, 30, 11, 9, 16]
## A giant's trick is worth more than one look: seconds after it is used.
const LATER := {"dome": [0.8], "burrow": [0.6, 1.95], "arms": [0.7, 1.5], "leap": [0.28, 0.64], "erupt": [0.4, 0.75], "roots": [0.3, 0.9]}
var used := 0.0
var later: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: key = a[1]
	if a.size() > 2: zoom = float(a[2])
	if a.size() > 3: step = MOMENTS.find(a[3])       # start at this one
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _foe(p: Vector2):
	var e: Dictionary = room.spawn_enemy(p, room.start_room, "")
	e.p = p
	e.hp = 9999.0
	e.max_hp = 9999.0
	e.face = (-dir).angle()
	e.stagger = 99.0

func _begin():
	room.enemies.clear()
	room.bullets.clear()
	room.player.p = spot
	var pr = room.pair
	pr.away()
	pr.planted = {}
	pr.darts.clear()
	pr.rush_cd = 0.0
	pr.charge = 100.0
	pr.broken = false
	room.pair.toggle()
	match MOMENTS[step]:
		"block":
			_foe(spot + dir * 120.0)
		"cut":
			_foe(spot + dir * 30.0 + dir.orthogonal() * 12.0)
			_foe(spot + dir * 32.0 - dir.orthogonal() * 16.0)
			pr.attack()
		"rush":
			_foe(spot + dir * 62.0)
			_foe(spot + dir * 70.0 + dir.orthogonal() * 24.0)
			pr.block = true
			pr.attack()
		"special":
			for i in range(3):
				_foe(spot + dir * (130.0 if pr.arts == null else 78.0 + 20.0 * i) + dir.orthogonal() * (i - 1) * 36.0)
			for i in range(5):
				pr.plates[i] = 1.0
			pr.special()

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		for sl in ["helmet", "torso", "legs"]:
			g.personal.st().look[sl] = key
		g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
		g.ground.ensure_mode()
		g.scenes.enter("derelict", {"mission": {"id": "shot", "type": "clear", "illegal": true, "foe": "guard", "tier": 1, "seed": 11, "name": "Blade test", "site": "Test site", "wi": int(g.S.current), "reward": 0}})
	if frame < 90:
		return false
	if frame == 90:
		room = g.scenes.mode_node
		preload("res://src/onfoot/foot_zoom.gd").level = zoom
		var best := -1.0
		for i in range(room.rooms.size()):
			var c: Vector2 = room.room_centre(i)
			var far := 0.0
			var d := Vector2(0.8, 0.6)
			while far < 200.0 and room.floor_at(c + d * (far + 10.0)) and room.los(c, c + d * (far + 10.0)):
				far += 10.0
			if far > best:
				best = far
				spot = c
				dir = d
		at = frame + 5
	var moment: String = MOMENTS[step]
	room.aim = dir
	room.player.hp = 1.0e6                # (not god mode: that would stay on in this machine's settings)
	root.warp_mouse(room.world.position + (room.player.p + dir * 200.0) * room.world.scale)
	if frame == at:
		_begin()
		room.cam = room.player.p
	if frame > at and moment in ["block", "rest"]:
		Input.action_press("ads") if moment == "block" else Input.action_release("ads")
		if moment == "block" and (frame - at) % 9 == 5:
			room.bullets.append({"p": spot + dir * 110.0, "v": -dir * 500.0, "dmg": 1.0, "player": false, "life": 1.0, "col": Color("#ff6a4a"), "shot": "tracer"})
	elif frame > at:
		Input.action_release("ads")
	if moment == "special" and key in ["dread", "hillback"] and frame > at and (frame - at) % 6 == 1:
		room.fire()
		room.bullets.append({"p": spot + dir * 110.0, "v": -dir * 500.0, "dmg": 1.0, "player": false, "life": 1.0, "col": Color("#ff6a4a"), "shot": "tracer"})
	if moment == "special" and frame == at:
		used = room.t
		later = LATER.get(str(room.pair.kit().special), []).duplicate()
	if moment == "special" and not later.is_empty():
		if room.t - used >= float(later[0]):
			later.pop_front()
			root.get_texture().get_image().save_png("%s_special_%d.png" % [out, later.size()])
		if not later.is_empty() or room.pair.arts != null:
			if not later.is_empty():
				return false
			OS.kill(OS.get_process_id())
			return true
	if frame == at + int(WAIT[step]):
		root.get_texture().get_image().save_png("%s_%s.png" % [out, moment])
		step += 1
		at = frame + 25
		if step >= MOMENTS.size():
			OS.kill(OS.get_process_id())
			return true
	return false
