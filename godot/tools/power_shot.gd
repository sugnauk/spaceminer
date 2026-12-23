extends SceneTree
## Dev tool: the power of a Relic set (onfoot/powers.gd) at work in a real site,
## as stills. Run under xvfb-run:
##   godot --path godot -s res://tools/power_shot.gd -- out_prefix <set> [zoom]
## Saves <out_prefix>_<moment>.png for each of the set's MOMENTS.
const SMALL := Vector2i(192, 120)       # between pictures: there is no graphics card here
const BIG := Vector2i(1280, 800)
var game: Node
var frame := 0
var out := "/tmp/power"
var key := "colossus"
var zoom := 1.3
var step := 0
var at := 0
var room
var spot := Vector2.ZERO
var dir := Vector2.RIGHT
## set: [[moment, frames until the picture], ...]
const MOMENTS := {
	"colossus": [["punch", 40], ["block", 40], ["slam", 39]],
	"bull": [["run", 26], ["wall", 60]],
	"vector": [["blink", 7], ["decoy", 45]],
	"kestrel": [["hawk", 40], ["dive", 24], ["struck", 36]],
	"revenant": [["throw", 9], ["drag", 14], ["rise", 24]],
	"talon": [["spear", 13], ["pinned", 34]],
	"carapace": [["out", 16], ["swarm", 75]],
	"greatworm": [["swim", 45], ["burst", 11]],
	"oni": [["roar", 12], ["claws", 70], ["leap", 11]],
}

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: key = a[1]
	if a.size() > 2: zoom = float(a[2])
	root.size = SMALL
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _foe(p: Vector2, hp := 9999.0) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(p, room.start_room, "")
	e.p = p
	e.hp = hp
	e.max_hp = hp
	e.boss = false
	e.face = (-dir).angle()
	e.stagger = 99.0
	return e

func _wall() -> Vector2:
	var w := spot
	while not room.blocked(w + dir * 4.0, 8.0):
		w += dir * 4.0
	return w

## Sets the moment's scene up and presses the key.
func _begin(what: String):
	room.enemies.clear()
	room.bullets.clear()
	room.thrown.decoys.clear()
	room.player.p = spot
	var pw = room.might
	pw.away()
	pw.charge = 100.0
	var side := dir.orthogonal()
	match what:
		"punch":
			room.melee()
			_foe(spot + dir * 30.0 + side * 6.0)
			_foe(spot + dir * 34.0 - side * 16.0)
		"block":
			room.melee()
			_foe(spot + dir * 120.0).stagger = 0.0
		"slam":
			room.melee()
			for i in range(5):
				_foe(spot + dir * 50.0 + Vector2.from_angle(TAU * i / 5.0) * 55.0)
			room.reload()
		"run":
			_foe(spot + dir * 60.0)
			_foe(spot + dir * 90.0 + side * 14.0)
			_foe(spot + dir * 105.0 - side * 16.0)
			room.melee()
		"wall":
			var w := _wall()
			room.player.p = w - dir * 150.0
			_foe(w - dir * 80.0)
			room.melee()
		"spear":
			_foe(spot + dir * 45.0)
			_foe(spot + dir * 70.0 + side * 60.0)
			room.melee()
		"pinned":
			dir = Vector2(0.75, -0.66)               # a wall you can see the face of
			var w := _wall()
			room.player.p = w - dir * 130.0
			_foe(w - dir * 60.0)
			_foe(w - dir * 60.0 + dir.orthogonal() * 60.0)
			room.melee()
		"out", "swarm":
			_foe(spot + dir * 75.0)
			_foe(spot + dir * 95.0 + side * 45.0)
			room.melee()
		"swim":
			_foe(spot + dir * 190.0)
			room.melee()
		"burst":
			for i in range(5):
				_foe(spot + Vector2.from_angle(TAU * i / 5.0) * 34.0)
			pw.kit.maws = []
			pw.kit.track = [spot - dir * 9.0]
			pw.kit.dive = {"t": 1.0, "dir": dir, "mode": "under", "safe": spot}
		"hawk", "dive", "struck":
			for i in range(3):
				_foe(spot + dir * (70.0 + 30.0 * i) + side * (i * 40.0 - 40.0)).marked = 5.0
			pw.kit.at = Vector3(spot.x, spot.y, 58.0) + Vector3(dir.x, dir.y, 0) * 20.0
			pw.kit.turn = dir.angle() - 1.2
			pw.kit.born = 1.0
			pw.kit.dive = {}
			pw.kit.rise = 9.0
			if what != "hawk":
				room.melee()
		"throw", "drag":
			_foe(spot + dir * 125.0)
			_foe(spot + dir * 110.0 + side * 60.0)
			room.melee()
		"rise":
			for i in range(5):
				_foe(spot + Vector2.from_angle(TAU * i / 5.0) * 60.0)
			room.player.shield = 0.0
			room.player.hp = 0.0
			room.die()
		"roar", "claws", "leap":
			_foe(spot + dir * (26.0 if what != "leap" else 100.0) + side * 8.0)
			_foe(spot + dir * (30.0 if what != "leap" else 120.0) - side * 16.0)
			_foe(spot + dir * 70.0 + side * 60.0)
			room.melee()
			if what == "leap":
				room.reload()
		"blink", "decoy":
			for i in range(3):
				_foe(spot + dir.rotated(-0.5 + i * 0.9) * 105.0 + side * 60.0).stagger = 0.0
			room.melee()

func _process(_dt: float) -> bool:
	frame += 1
	if OS.has_environment("TICK") and frame % 20 == 0:
		print(frame, " ", Time.get_ticks_msec())
	var g = game
	if frame == 12:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		for sl in ["helmet", "torso", "legs"]:
			g.personal.st().look[sl] = key
		g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
		g.ground.ensure_mode()
		g.scenes.enter("derelict", {"mission": {"id": "shot", "type": "clear", "illegal": true, "foe": "guard", "tier": 1, "theme": "facility", "seed": 11, "name": "Power test", "site": "Test site", "wi": int(g.S.current), "reward": 0}})
	if frame < 70:
		return false
	if frame == 70:
		room = g.scenes.mode_node
		preload("res://src/onfoot/foot_zoom.gd").level = zoom
		room.hud.visible = false
		if room.suit != null:
			room.suit.visible = false
		g.ui.visible = false
		var best := -1.0                  # the widest clear lane, with nothing tall in front of it
		for i in range(room.rooms.size()):
			for d in [Vector2(0.8, 0.6), Vector2(-0.8, 0.6), Vector2(1, 0.15), Vector2(-1, 0.15)]:
				for o in [Vector2.ZERO, Vector2(-60, -40), Vector2(60, -40), Vector2(0, 40)]:
					var c: Vector2 = room.room_centre(i) + o
					var far := 0.0
					while far < 200.0 and [-40.0, -20.0, 0.0, 20.0, 40.0].all(func(q): return not room.blocked(c + d * far + Vector2(0, q), 12.0)):
						far += 10.0
					if far > best:
						best = far
						spot = c
						dir = d.normalized()
		at = frame + 45
	var moment: String = MOMENTS[key][step][0]
	if frame < at:
		return false
	room.aim = dir
	room.player.hp = 1.0e6                # (not god mode: that would stay on in this machine's settings)
	root.warp_mouse(room.world.position + (room.player.p + dir * 200.0) * room.world.scale)
	if frame == at:
		_begin(moment)
		room.cam = room.player.p
	if moment == "pinned":
		room.cam = room.player.p + dir * 80.0
	if moment == "decoy":
		room.cam = spot + dir * 40.0
	if moment == "block":
		Input.action_press("ads")
		if (frame - at) % 9 == 5:
			room.bullets.append({"p": spot + dir * 110.0, "v": -dir * 500.0, "dmg": 1.0, "player": false, "life": 1.0, "col": Color("#ff6a4a"), "shot": "tracer"})
	else:
		Input.action_release("ads")
	if moment in ["punch", "claws"] and frame == at + int(MOMENTS[key][step][1]) - (11 if moment == "punch" else 9):
		room.fire()
	if frame == at + int(MOMENTS[key][step][1]) - 2:
		root.size = BIG
	if frame == at + int(MOMENTS[key][step][1]):
		root.get_texture().get_image().save_png("%s_%s.png" % [out, moment])
		root.size = SMALL
		step += 1
		at = frame + 25
		if step >= MOMENTS[key].size():
			OS.kill(OS.get_process_id())
			return true
	return false
