extends "res://tools/cape_film.gd"
## One still of people on the run with everything they can carry, to see that
## packs, slung guns, pistols and capes keep out of each other.
##   xvfb-run godot --path godot -s res://tools/carry_sheet.gd -- OUT.png [sets] [loads] [headings] [zoom] [still]
## sets: torsos by comma, "class0" to "class2", or "foes"; loads by comma:
## pack+gun+gun+pistol (see LOADS); headings in degrees (0: right, 90: towards
## the camera). "shade=stealth" in sets puts "stealth" where a load has a "*", so
## shade=stealth,dread=beast with *_s,*_m shows each its own packs. A row a set, a column for each load and heading. "still": stood
## still. "aim" or "low": the first gun in hand, up or lowered.

const Suits = preload("res://src/onfoot/suits.gd")
const LOADS := "rifle+pistol,satchel+rifle+pistol,harness+rifle+lmg+pistol,sling+dmr+pistol,fieldpack+rifle+shotgun+pistol,mule+launcher+dmr+pistol"
var png := ""
var stand := false
var aim := false
var low := false
var guns_of := {}

func _initialize():
	var a := OS.get_cmdline_user_args()
	png = a[0]
	var pick := a[1] if a.size() > 1 else "class0"
	var sets: Array = Array(pick.split(","))
	if pick.begins_with("class"):
		sets = Suits.SET_ORDER.filter(func(k): return int(Suits.SETS[k].cls) == int(pick.right(1)))
	elif pick == "foes":
		sets = []
		for c in FoeLook.LOOKS:
			for l in FoeLook.LOOKS[c]:
				sets.append("foe:%s:%s" % [c, l])
	var loads: Array = Array((a[2] if a.size() > 2 and a[2] != "" else LOADS).split(","))
	var heads: Array = Array((a[3] if a.size() > 3 and a[3] != "" else "0,-55,180,60").split(","))
	zoom = float(a[4]) if a.size() > 4 else 3.0
	stand = a.has("still")
	aim = a.has("aim") or a.has("low")
	low = a.has("low")
	for s in sets:
		for l in loads:
			for h in heads:
				cast.append({"i": cast.size(), "who": str(s).get_slice("=", 0), "load": str(l).replace("*", str(s).get_slice("=", 1)), "p": Vector2.ZERO, "face": deg_to_rad(float(h)), "head": deg_to_rad(float(h)), "walk": 0.0, "moving": false, "own": {}, "ease": Vector2.ZERO, "t0": 0.0})
	pers = Personal.new(null)
	cols = loads.size() * heads.size()
	cell = Vector2(40, 66)
	way = "sheet"
	_stage()

func _step(c: Dictionary, _t: float, dt: float):
	var d := Vector2.ZERO if stand else Vector2.from_angle(float(c.head))
	c.ease = (c.ease as Vector2).move_toward(d, dt * 9.0)
	var v: Vector2 = c.ease * 104.0
	c.p += v * dt
	c.moving = v.length() > 6.0
	c.walk = float(c.walk) + v.length() * dt

func _dress(c: Dictionary) -> Dictionary:
	var gl: Array = []
	var pk := ""
	for x in str(c.load).split("+"):
		if Suits.PACKS.has(x):
			pk = x
		elif x != "":
			gl.append({"key": x})
	var lk := _look(str(c.who), pk, false)
	lk.guns = gl
	lk.gun = 0 if aim else -1
	return lk

func _run():
	_tints()
	var t := 0.0
	for f in range(44):
		t += 1.0 / FPS
		for c in cast:
			_step(c, t, 1.0 / FPS)
		Cloth.clock = t
		if f < 43:                          # the cloth only needs the steps, not the picture
			for c in cast:
				if not str(c.who).begins_with("foe:"):
					var lk := _dress(c)
					Cloth.wear(layer, c.own, str(lk.torso), _spot(c) + (c.p as Vector2), float(c.face), 1.0, Color(0, 0, 0, 1), 0.0, 0.0, Gait.pose(float(c.walk), bool(c.moving)), Cloth.held(str(lk.pack), Personal.Carry.slung(layer, lk.guns, int(lk.gun))))
			layer.queue.clear()
	layer.queue_redraw()
	for k in range(3):
		await process_frame
		RenderingServer.force_draw()
	root.get_texture().get_image().save_png(png)
	print("done")
	quit()
