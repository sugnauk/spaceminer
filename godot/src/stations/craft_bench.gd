extends RefCounted
## The crafting bench in your home workshop: robot arms weld the job at the
## head of the queue (careers/crafting.gd) together, one arm to start with
## and one more for each bench upgrade (bench_level()). The piece is the
## item's own model: a hologram of all of it, and as much of it solid, from
## the bottom up, as the job is done. The last pieces made lie on the tray.
## Looks only. Models: art/voxel/pipeline/workbench.py.

const Voxel := preload("res://src/art/voxel.gd")
const Armoury := preload("res://src/stations/armoury_wall.gd")
const V := Voxel.VOXEL
const SOLID := Vector2(110, 42)
# where things are on the model, in voxels (workbench.py)
const BED := 12.5
const TRAY := Vector2(27, 4)
const TRAY_Z := 11.5
const ARM := Vector2(13, -2)
const TOP_ARM := Vector2(0, -5)
const FOLD := 4
const LOOP := 12
const FPS := 7.0                 # arm frames a second
const PIECE := 38.0              # the longest side of the piece on the bed, world units
const WORN := {"helmet": 24.0, "torso": 8.0, "legs": 0.0, "pack": 10.0}      # how high armour is worn: taken off when it lies here
const HOLO := Color(0.3, 0.85, 1.0)

var g
var p := Vector2.ZERO
var slot := 0
var on := 0.0                    # 0 the arms are folded, 1 at work
var ph := 0.0                    # frames of work done
var last := -1.0

func _init(game, at: Vector2, sl: int):
	g = game
	p = at
	slot = sl

## The arms' frame: unfolding, or the work loop.
func frame() -> int:
	return int(on * FOLD) if on < 1.0 else FOLD + int(ph) % LOOP

func draw(v, t: float, lift: float, tint: Color):
	var dt := clampf(t - last, 0.0, 0.1) if last >= 0.0 else 0.0
	last = t
	var cr = g.crafting
	var job: Dictionary = cr.current_job()
	on = move_toward(on, 0.0 if job.is_empty() else 1.0, dt * 1.6)
	if on >= 1.0:
		ph += dt * FPS
	var k := frame()
	var arms: int = cr.bench_level()
	for sd in ["l", "r"].slice(0, arms):
		var x := -ARM.x if sd == "l" else ARM.x
		v.put("vx_wb_arm_%s_%d" % [sd, k], p + Vector2(x, ARM.y) * V, 0.0, 1.0, tint, lift, p.y + 0.4)
	if arms >= 3:
		v.put("vx_wb_arm_t_%d" % k, p + TOP_ARM * V, 0.0, 1.0, tint, lift, p.y + 0.1)
	if not job.is_empty():
		_piece(v, cr.bp(str(cr.st().queue[0].key)), float(job.frac), lift + BED * V)
		if on >= 1.0:
			_sparks(v, t, lift, arms)
	var made: Array = cr.tray()
	for i in range(made.size()):
		var at := p + (TRAY + Vector2(-3.4 + 6.8 * i, 0)) * V
		_item(v, cr.bp(str(made[i])), at, 0.35, 11.0, lift + TRAY_Z * V, p.y + 0.2)
	if made.is_empty() and job.is_empty():
		return
	v.add_light(p + Vector2(0, 14), 46.0, 90.0, HOLO if not job.is_empty() else Color(1.0, 0.85, 0.6), 0.7)

## Scale that makes a model's longest side `side` world units.
static func fit(v, name: String, side: float) -> float:
	var s = v.sprite(name)
	if s == null:
		return 1.0
	var d := Voxel.dims(s)
	return side / maxf(1.0, maxf(d.x, d.y) * V)

func _piece(v, b: Dictionary, frac: float, z: float):
	var at := p + Vector2(0, -1.0 * V)
	var m: String = g.crafting.model(b)
	if m == "" or not v.has_sprite(m):
		_item(v, b, at, 0.0, PIECE, z, p.y + 0.2)
		return
	var s: Dictionary = v.sprite(m)
	var sc := fit(v, m, PIECE)
	v.put(m, at, 0.0, sc * 0.97, v.energy(HOLO, 0.0, 0.35), z + 0.4, p.y + 0.2)      # a touch smaller, so the solid part covers it
	var fine := float(s.get("fine", 1.0))
	var depth := float(s.get("depth", 32))
	var solid := floorf(depth * clampf(frac, 0.0, 1.0))
	if solid >= 1.0:
		# only the slices that are done: the rays start at the cut
		v.put_tex(s.tex, at, 0.0, sc * fine, Color(0, 1.0 if bool(s.get("volume_atlas", false)) else 0.0, 0, 1), solid, z + float(s.get("base", 0)) * V * sc * fine, p.y + 0.3, float(s.w) if bool(s.get("volume_atlas", false)) else -1.0, s.get("disc"))

## Something finished: its model, or the armour standing up.
func _item(v, b: Dictionary, at: Vector2, ang: float, side: float, z: float, order: float):
	if b.is_empty():
		return
	var m: String = g.crafting.model(b)
	if m != "" and v.has_sprite(m):
		v.put(m, at, ang, fit(v, m, side), Color(0, 0, 0, 1), z, order)
	elif not g.crafting.suit_of(b).is_empty():
		var e: Dictionary = g.crafting.suit_of(b)
		if e.has("pack"):
			v.put("vx_chr_pack_" + str(e.pack), at, -PI * 0.5, 1.0, Color(61.0 / 255.0, 0, 0, 1), z - WORN.pack, order)
		else:
			Armoury.draw_suit(v, at, e, z - float(WORN.get(e.keys()[0], 0.0)), order)

## A crackle of slivers where each torch meets the piece.
func _sparks(v, t: float, lift: float, arms: int):
	for sd in [-1.0, 1.0].slice(0, arms):
		if fmod(t * 0.7 + sd * 0.21, 1.0) > 0.62:
			continue                      # the torch lifts off now and then
		var a := (float(int(ph) % LOOP)) * TAU / LOOP
		var tip := p + Vector2(sd * (4.5 - 4.5 * sin(a)), -1.0 - 2.5 * sin(2.0 * a)) * V
		var z := lift + (23.0 + 1.2 * cos(3.0 * a)) * V
		for i in range(5):
			var u := fmod(t * 3.1 + i * 0.2 + sd, 1.0)
			var dir := Vector2.from_angle(i * 2.4 + floorf(t * 3.1 + i * 0.2) * 1.7 + sd)
			v.put("vx_act_spark", tip + dir * 9.0 * u, dir.angle(), 0.75 * (1.0 - u * 0.7), Color(0, 0, 0, 1), z + 5.0 * u - 14.0 * u * u, p.y + 0.6)
		v.add_light(tip, z, 46.0, Color(1.0, 0.8, 0.5), 0.8 + 0.3 * sin(t * 31.0 + sd))
