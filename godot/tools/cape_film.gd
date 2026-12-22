extends SceneTree
## Frames of capes and coat tails on the move (onfoot/cloth.gd), on people who
## walk, sprint, turn on the spot and stop, seen by the game's own camera.
##   xvfb-run godot --path godot -s res://tools/cape_film.gd -- OUT_DIR WHO [frames] [zoom] [WAY]
## WHO: what they wear, by comma, one person each: a torso (dread, coat, oni),
## a pack and guns to carry over it ("dread+fieldpack+rifle+lmg+pistol"), an
## then "aim" or "low" for the first gun in their hands, an enemy
## ("foe:bandit:boss", "foe:bandit:boss:fight"), or a job in the crowd ("folk:coat").
## WAY: loop (default: right, down, left, up, then a stop, so every side
## shows), or a heading in degrees (they run that way, stop and turn round).
## 30 frames a second. crowd=N instead of a WAY times N of them walking.

const Voxel = preload("res://src/art/voxel.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Cloth = preload("res://src/onfoot/cloth.gd")
const FoeLook = preload("res://src/onfoot/foe_look.gd")
const Folk = preload("res://src/onfoot/folk.gd")
const Gait = preload("res://src/onfoot/gait.gd")

const FPS := 30.0
var out := "/tmp/cape"
var who: Array = []
var frames := 150
var zoom := 5.0
var way := "loop"
var cast: Array = []
var layer
var world: Node2D
var pers
var cell := Vector2(56, 74)
var cols := 1

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	who = Array(a[1].split(","))
	if a.size() > 2: frames = int(a[2])
	if a.size() > 3: zoom = float(a[3])
	if a.size() > 4: way = a[4]
	DirAccess.make_dir_recursive_absolute(out)
	pers = Personal.new(null)
	var crowd := int(way.trim_prefix("crowd=")) if way.begins_with("crowd=") else 0
	for i in range(maxi(who.size(), crowd)):
		cast.append({"i": i, "who": str(who[i % who.size()]), "p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "own": {}, "ease": Vector2.ZERO, "t0": float(i) * 0.13 if crowd else 0.0})
	cols = 10 if crowd else mini(cast.size(), 3)
	if crowd: cell = Vector2(24, 40)
	_stage()

func _stage():
	var sq := cos(deg_to_rad(42.0))
	var size := Vector2i(int(cell.x * cols * zoom), int(cell.y * ceilf(float(cast.size()) / cols) * zoom * sq))
	root.size = size
	DisplayServer.window_set_size(size)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.27)
	bg.size = Vector2(9000, 9000)
	root.add_child(bg)
	world = Node2D.new()
	root.add_child(world)
	layer = Voxel.new(null)
	layer.view_tan = tan(deg_to_rad(42.0))
	layer.show_behind_parent = false
	layer.scale = Vector2(zoom, zoom * sq)
	layer.draw_fn = _draw_all
	world.add_child(layer)
	_run.call_deferred()

## Which way, and how fast, at time t.
func _dir(t: float) -> Vector2:
	if way != "loop" and not way.begins_with("crowd"):
		var d := Vector2.from_angle(deg_to_rad(float(way)))
		var c := fmod(t, 4.0)
		return d * 0.55 if c < 1.0 else (d if c < 1.8 else (Vector2.ZERO if c < 3.0 else -d))
	var h := fmod(t, 6.0)
	if h > 4.8: return Vector2.ZERO
	return Vector2.from_angle(floorf(h / 1.2) * PI * 0.5)

func _step(c: Dictionary, t: float, dt: float):
	var d := _dir(t + float(c.t0))
	c.ease = (c.ease as Vector2).move_toward(d, dt * 9.0)
	var v: Vector2 = c.ease * 104.0
	c.p += v * dt
	c.moving = v.length() > 6.0
	if c.moving:
		c.walk = float(c.walk) + v.length() * dt
		c.face = Gait.turn(float(c.face), v.angle(), dt)

func _look(torso: String, pack: String, gun: bool, gl: Array = []) -> Dictionary:
	var suit: bool = Personal.Suits.SETS.has(torso)
	return {"torso": torso, "legs": torso if suit else "slacks", "helmet": torso if suit else ("cavalier" if torso == "coat" else ""), "pack": pack, "head": "round", "hair": "", "guns": [{"key": "rifle"}] if gun else gl, "gun": -1, "suit_col": 0}

## What someone on a carry_sheet.gd has on.
func _dress(_c: Dictionary) -> Dictionary:
	return {}

func _spot(c: Dictionary) -> Vector2:
	return Vector2((c.i % cols + 0.5) * cell.x, (floorf(float(c.i) / cols) + 0.8) * cell.y)

func _draw_all(v):
	for c in cast:
		var o := _spot(c)
		# they stay in the middle of their patch: the camera goes with them
		var p: Vector2 = o + (c.p as Vector2)
		var keep: Vector2 = c.p
		var lift := Gait.bounce(float(c.walk), bool(c.moving))
		var q0: int = v.queue.size()
		var w := str(c.who)
		if w.begins_with("foe:"):
			var b := w.split(":")
			var e: Dictionary = c.own
			e.merge({"state": "fight" if w.ends_with(":fight") else "idle", "boss": b.size() > 2 and b[2] == "boss", "role": b[2] if b.size() > 2 else "", "n": 1 if b.size() > 2 and b[2] == "b" else 0}, true)
			e.p = p
			e.face = c.face
			e.walk = c.walk
			e.moving = c.moving
			FoeLook.draw(v, e, b[1], 1.25 if e.boss else 1.0, Color(0, 0, 0, 1), lift, o.y)
		elif w.begins_with("folk:"):
			if not c.own.has("job"):
				c.own = Folk.make(w.get_slice(":", 1), int(c.i))
			Folk.draw(v, c.own, p, float(c.face), 0.0, o.y, float(c.walk), bool(c.moving))
		else:
			var b := w.split("+")
			var pk := ""
			var gl: Array = []
			var hold := "" if not get("aim") else ("low" if get("low") else "aim")
			for x in b.slice(1):
				if Personal.WEAPONS.has(x): gl.append({"key": x})
				elif x in ["aim", "low"]: hold = x
				elif x != "gun": pk = x
			var key := [v.get_instance_id(), b[0]]
			pers.cloth[key] = c.own
			if not c.own.has("tops"):
				c.own.tops = {"you": true}
			pers.cloth[[v.get_instance_id(), "tops"]] = c.own.tops
			var ps := Gait.pose(float(c.walk), bool(c.moving))
			if hold != "":
				ps = hold if ps == "idle" else hold + "_" + ps
			var lk := _dress(c) if c.has("load") else _look(b[0], pk, b.has("gun"), gl)
			if hold != "":
				lk.gun = 0
			pers.draw(v, p, float(c.face), lift, o.y, ps, lk)
		for i in range(q0, v.queue.size()):
			v.queue[i][2] -= keep

func _tints():
	layer.set_tint(Personal.SLOT_SUIT, Color("#3b4049"))
	layer.set_tint(Personal.SLOT_SKIN, Color("#e0b48e"), Personal.skin_shade(Color("#e0b48e")))
	layer.set_tint(Personal.SLOT_HELMET, Color("#7a2f2a"))
	layer.set_tint(Personal.SLOT_TORSO, Color("#7a2f2a"))

func _run():
	_tints()
	var t := 0.0
	for f in range(frames):
		for c in cast:
			_step(c, t, 1.0 / FPS)
		t += 1.0 / FPS
		Cloth.clock = t
		layer.queue_redraw()
		await process_frame
		RenderingServer.force_draw()
		if way.begins_with("crowd"):
			continue
		root.get_texture().get_image().save_png("%s/f%04d.png" % [out, f])
	if way.begins_with("crowd"):
		var t0 := Time.get_ticks_usec()
		for k in range(100):
			Cloth.clock = t + k / 60.0
			for c in cast:
				_step(c, t + k / 60.0, 1.0 / 60.0)
			layer.queue.clear()
			_draw_all(layer)
		var with := Time.get_ticks_usec() - t0
		var was := Cloth.known.duplicate()
		for k in was: Cloth.known[k] = []
		t0 = Time.get_ticks_usec()
		for k in range(100):
			for c in cast:
				_step(c, t + k / 60.0, 1.0 / 60.0)
			layer.queue.clear()
			_draw_all(layer)
		var plain := Time.get_ticks_usec() - t0
		layer.queue.clear()
		print("%d people: %.2f ms a frame with moving cloth, %.2f ms without" % [cast.size(), with / 100000.0, plain / 100000.0])
	print("done")
	quit()
