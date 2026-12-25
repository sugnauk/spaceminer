extends RefCounted
## The cargo lift in a dock's loading bay (room.bays on station_deck.gd): a
## striped platform that goes down to the hangar and comes back up.
##   - The dock hands work it (day_shift.gd): the crates of their pallet come up
##     on it a few at a time, and go down on it when a ship is being loaded.
##     Where nobody works it goes by itself, full one way and empty the other.
##   - At your own dock the post beside it opens the cargo panel: move cargo
##     between your ship's hold and the station, and what you moved rides on it.
## It is freight only: a rail stands round it and you never step on.
##
## Models: art/voxel/pipeline/hangars.py (vx_lf_<kit>_cargo, _cargo_wall,
## _cargo_rail, _post). What is under the floor is drawn by Shaft, a layer of
## its own cut off at the opening's edges; what is level with it, by the room.

const Voxel := preload("res://src/art/voxel.gd")
const LiftCar := preload("res://src/stations/lift_car.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const CargoPanel := preload("res://src/stations/cargo_panel.gd")

const T := 24.0
const SIZE := Vector2i(5, 4)    # tiles
const DEPTH := 132.0            # how far down it goes: out of sight at the on-foot angle
const TOP := 12.0               # the platform's own thickness
const STOREY := 72.0
const SPEED := 62.0
const BATCH := 3                # crates the hands get at a time
const GOODS := 3                # and of yours at most: each stands for a lot of units
const BELOW := 2.4              # seconds down there
const IDLE := 11.0              # between trips where nobody works
const SLOT := [Vector2(-34, 28), Vector2(-10, 28), Vector2(14, 28)]      # from the middle
const YOURS := [Vector2(-36, -20), Vector2(0, -20), Vector2(36, -20)]
const STAND := [Vector2(-34, 0), Vector2(-10, 0), Vector2(14, 0)]        # hands, from front()

var room
var dock := 0
var kit := "yard"
var r := Rect2()
var state := "up"               # up, sink, below, rise
var z := 0.0                    # 0 level with the floor .. -DEPTH
var hold := 0.0
var going := false              # up, and about to sink
var site = null                 # the hands' two pallets (day_shift.gd), or null
var crates := 0                 # theirs on the platform
var goods: Array = []           # yours on it: item ids
var to_ship: Array = []         # yours waiting for the next trip down
var to_deck: Array = []         # and up
var fx := CargoFx.new()

func _init(rm, i: int, tiles: Rect2i):
	room = rm
	dock = i
	kit = LiftCar.kit_for(rm.opts)
	r = Rect2(rm.at(0, tiles.position.x, tiles.position.y), Vector2(tiles.size) * T)
	crates = BATCH
	hold = 3.0 + 2.0 * i

func front() -> Vector2:
	return Vector2(r.get_center().x, r.end.y + 13.0)

## The post with the cargo panel, and where you stand to use it.
func post() -> Vector2:
	return Vector2(r.end.x - 10.0, r.end.y + 12.0)

func post_front() -> Vector2:
	return post() + Vector2(0, 16)

func ready() -> bool:
	return state == "up" and not going

# ----------------------------------------------------------- the hands' side

func can_take() -> bool:
	return ready() and (crates > 0 or not goods.is_empty())

## A crate off the platform. True if it was one of yours.
func take() -> bool:
	var mine := not goods.is_empty()
	if mine:
		goods.pop_back()
	else:
		crates -= 1
	if crates <= 0 and goods.is_empty():
		go()
	return mine

func can_put() -> bool:
	return ready() and crates < BATCH

func put():
	crates += 1
	if crates >= BATCH:
		go()

## Send it down as soon as it has stood a moment.
func go():
	if ready():
		going = true
		hold = 0.9

## As at the start of a shift: up, with the first crates on it.
func reset():
	state = "up"
	z = 0.0
	going = false
	hold = IDLE
	crates = BATCH
	goods = []

# ------------------------------------------------------------------- yours

func open(g):
	var was := _held(g)
	var m = CargoPanel.new(g, room, g.cbay.here_station(), "here")
	room.open_modal(m)
	m.closed.connect(func(): _moved(g, was))

func _held(g) -> Dictionary:
	var out := {}
	for l in g.hold.lots():
		out[str(l.id)] = int(out.get(str(l.id), 0)) + int(l.units)
	return out

## What changed hands at the panel rides on the lift.
func _moved(g, was: Dictionary):
	var now := _held(g)
	for id in now:
		if int(now[id]) > int(was.get(id, 0)) and to_ship.size() < GOODS:
			to_ship.append(id)
	for id in was:
		if int(was[id]) > int(now.get(id, 0)) and to_deck.size() < GOODS:
			to_deck.append(id)
	if not (to_ship.is_empty() and to_deck.is_empty()):
		g.hold.take_moves()         # carried: the hangar's robots needn't do it again

# -------------------------------------------------------------------- moving

func step(dt: float):
	fx.step(dt)
	match state:
		"up":
			if not going:
				if not to_ship.is_empty():
					goods = to_ship.duplicate()
					to_ship.clear()
					for i in range(goods.size()):
						fx.puff(r.get_center() + YOURS[i], 14.0)
					go()
					hold = 1.6
				elif not to_deck.is_empty():
					go()
				elif site == null:
					hold -= dt
					if hold <= 0.0:
						go()
				elif int(site.from) == 0 and crates <= 0 and goods.is_empty() and int(site.n[0]) > 0:
					go()
				return
			hold -= dt
			if hold <= 0.0:
				going = false
				state = "sink"
				_clank()
		"sink":
			z = move_toward(z, -DEPTH, _pace() * dt)
			if z <= -DEPTH:
				state = "below"
				hold = BELOW
				_swap()
		"below":
			hold -= dt
			if hold <= 0.0:
				state = "rise"
		"rise":
			z = move_toward(z, 0.0, _pace() * dt)
			if z >= 0.0:
				state = "up"
				hold = IDLE
				_clank()

## It starts and stops gently.
func _pace() -> float:
	return clampf(minf(-z, z + DEPTH) * 4.0 + 9.0, 9.0, SPEED)

## Down in the hangar: off with what came, on with what goes up.
func _swap():
	goods = to_deck.duplicate()
	to_deck.clear()
	if site == null:
		crates = BATCH if crates == 0 else 0
	else:
		crates = mini(BATCH, int(site.n[0])) if int(site.from) == 0 else 0

func _clank():
	if room.g != null and room.g.get("audio") != null and room.visible_at(r.get_center(), 60.0):
		room.g.audio.play("clamp", Vector2.ZERO, -14.0)

# ------------------------------------------------------------------- drawing

func seen() -> bool:
	return room.visible_at(r.get_center(), 90.0)

## Everything that stands on the platform.
func draw_load(v):
	var c := r.get_center()
	for i in range(crates):
		var p: Vector2 = c + SLOT[i]
		v.put("vx_ds_crate", p, 0.0, 1.0, Color(0, 0, 0, 1), z, p.y)
	for i in range(goods.size()):
		var p: Vector2 = c + YOURS[i]
		v.put(CargoFx.hold_crate(str(goods[i]), "2x2"), p, 0.0, 0.9, CargoFx.tint(str(goods[i])), z, p.y)

func draw_platform(v):
	v.put("vx_lf_%s_cargo" % kit, r.get_center(), 0.0, 1.0, Color(0, 0, 0, 1), z - TOP, -100.0)

## In the room's own layer: the rail, and the load while it is level.
func draw(v):
	if not seen():
		return
	v.put("vx_lf_%s_cargo_rail" % kit, r.get_center(), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, r.position.y - 1.0)
	if z >= 0.0:
		draw_load(v)
	fx.draw(v)
	var c := Color(0.45, 1.0, 0.6) if ready() else Color(1.0, 0.6, 0.2)
	v.add_light(Vector2(r.position.x, r.end.y), 26.0, 44.0, c, 0.7)
	v.add_light(Vector2(r.end.x, r.end.y), 26.0, 44.0, c, 0.7)

## The shaft of whichever lift is in the picture, cut off at the floor's edges:
## to the north only by what a load still sticks out over it.
class Shaft extends Control:
	const HEAD := 60.0
	var room
	var vox
	var lift = null

	func _init(rm):
		room = rm
		clip_contents = true
		show_behind_parent = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if rm.g != null and rm.g.get("db") != null:      # ore crates in their ores' colours, short of the paint shop's slots
			for i in range(mini(rm.g.db.res_count, 42)):
				rm.vox.tints_img.set_pixel(i, 0, Color(str(rm.g.db.res(i).color)))
			rm.vox.tints_tex.update(rm.vox.tints_img)
		vox = Voxel.new(null)
		vox.show_behind_parent = false
		vox.share_tints(rm.vox)
		vox.draw_fn = paint
		for k in ["sun_dir", "bands", "grain", "livery_from"]:
			vox.material.set_shader_parameter(k, rm.vox.material.get_shader_parameter(k))
		add_child(vox)

	func _process(_dt):
		lift = null
		for b in room.bays:
			if b.seen() and (lift == null or b.r.get_center().distance_to(room.cam) < lift.r.get_center().distance_to(room.cam)):
				lift = b
		visible = lift != null
		if lift == null:
			return
		position = lift.r.position - Vector2(0, HEAD)
		size = lift.r.size + Vector2(0, HEAD)
		vox.position = -position
		vox.view_tan = room.vox.view_tan
		var k: float = 1.0 + float(lift.z) / DEPTH
		var rs = room.vox.material
		vox.material.set_shader_parameter("amb_col", Color(rs.get_shader_parameter("amb_col")) * lerpf(0.45, 1.0, k * k))
		vox.material.set_shader_parameter("sun_power", float(rs.get_shader_parameter("sun_power")) * lerpf(0.15, 1.0, k * k))
		queue_redraw()
		vox.queue_redraw()

	func _draw():
		if lift != null:
			draw_rect(Rect2(Vector2(0, HEAD), lift.r.size), Color(0.012, 0.014, 0.02))

	func paint(v):
		if lift == null:
			return
		var c: Vector2 = lift.r.get_center()
		if lift.z < 0.0:
			for i in range(1, 4):
				v.put("vx_lf_%s_cargo_wall" % lift.kit, Vector2(c.x, lift.r.position.y), 0.0, 1.0, Color(0, 0, 0, 1), -STOREY * i, -900.0 - i)
				v.add_light(Vector2(c.x, lift.r.position.y + 12.0), -STOREY * i + 4.0, 60.0, LiftCar.GLOW[lift.kit], 0.5)
		lift.draw_platform(v)
		if lift.z < 0.0:
			lift.draw_load(v)
		v.add_light(c + Vector2(0, 20), lift.z + 46.0, 130.0, Color(1.0, 0.93, 0.8), 0.8)
