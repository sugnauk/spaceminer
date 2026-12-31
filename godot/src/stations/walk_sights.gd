extends "res://src/stations/tube_sights_own.gd"
## What stands beside the streets of the small stations (walk_deck.gd), each
## its own: at Abandoned Works the presses nobody has started for years and the
## cooling tower people live in. Nearly all of it are models the game has
## already; every station's own tower stands in one of its sights.

func build():
	for q in room.plan.sights:                       # a sunk one leaves a rim: floor there, not the stars
		if q[0] in ["cradle", "shaft"]:
			for y in range(q[4]):
				for x in range(q[3]):
					if mini(mini(x, y), mini(q[3] - 1 - x, q[4] - 1 - y)) < 2:
						var p: Vector2 = room.at(0, q[1] + x + 0.5, q[2] + y + 0.5)
						room.add_static("vx_sd_floor_works" if q[0] == "shaft" else "vx_int_floor_walk", p, room.HALL_SLOT, 0.0, 0.0, -30000.0 + p.y)
	super()
	if room.plan.grown == "burrows":
		_pools(room.at(0, room.plan.court.x, room.plan.court.y))

## The station's own tower, the one you see from space, and who lives round its foot.
func _own_tower(c: Vector2):
	room.add_big(room.tower_models(), c, 0.0, 0.0, 176.0, 176.0, c.y + 150.0)
	room.glow(c + Vector2(0, 150), 220.0, Color(room.lamp_col, 0.3))
	for s in [-1.0, 0.0, 1.0]:
		room.lamp(c + Vector2(s * 120.0, 176))

## A row of things along y, by turns, somebody at every third.
func _row(r: Rect2, y: float, models: Array, step: float, n: int, jobs := ["dockhand", "engineer", "town"]):
	var many := int(r.size.x / step)
	for i in range(many):
		var h := Vary.cell_hash(i, int(y), 71 + n)
		var p := Vector2(r.position.x + (i + 0.5) * r.size.x / many, y + h % 9 - 4)
		var nm: String = models[(i + n + h / 5) % models.size()]
		if nm != "":
			_stand(nm, p)
		if h % 3 == 0:
			_who(jobs[h / 3 % jobs.size()], p + Vector2(0, 26), -PI * 0.5, ["work", "talk", "watch"][h % 7 % 3], h)
		if i % 3 == 1:
			_warm(p + Vector2(0, 24), 100.0, Color(1.0, 0.72, 0.4, 0.2))

## What fills the ground round a tower: things by turns on a loose grid, never
## closer to c than `keep` tiles, people among them and a lamp at every other.
func _lived(r: Rect2, c: Vector2, keep: Vector2, n: int, models: Array, jobs := ["town", "overalls", "engineer"], cell := Vector2(4.7, 4.2)):
	var nx := maxi(1, int(r.size.x / (cell.x * T)))
	var ny := maxi(1, int(r.size.y / (cell.y * T)))
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 89 + n)
			var p := r.position + Vector2((i + 0.5) * r.size.x / nx + h % 23 - 11, (j + 0.62) * r.size.y / ny + h / 23 % 17 - 8)
			var off := (p - c) / T
			if Vector2(off.x / keep.x, off.y / keep.y).length() < 1.0:
				continue
			var nm: String = models[(i * 3 + j * 5 + h % 2) % models.size()]
			_stand(nm, p)
			if (i + j) % 2 == 0:
				_warm(p + Vector2(0, 26), 105.0, Color(1.0, 0.74, 0.42, 0.22))
			if h % 5 < 2:
				var sat := nm == "vx_city_bench"
				_who(jobs[h / 5 % jobs.size()], p + (Vector2(-5, 1) if sat else Vector2(0, 26)), PI * 0.5 if sat else -PI * 0.5, "sit" if sat else ["work", "talk", "watch"][h % 3], h, 0.0, "sit" if sat else "")

# --------------------------------------------------------- Abandoned Works

## The press hall: cold since the company went, the last ore
## still on the belts, tents where a press was, and a few who take them apart for parts.
func _presses(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_steel")
	var rows := maxi(1, int(r.size.y / (8.4 * T)))
	for j in range(rows):
		var y := r.position.y + (j + 0.5) * r.size.y / rows
		var many := int(r.size.x / (6.6 * T))
		for i in range(many):
			var x := r.position.x + (i + 0.5) * r.size.x / many
			var h := Vary.cell_hash(i, j, 81)
			var p := Vector2(x, y)
			if (i + j) % 3 == 2:                          # somebody has moved in where a press was
				_stand("vx_dw_tent_c", p + Vector2(0, -8))
				_who("town", p + Vector2(30, 24), PI * 0.6, "sit", h, 0.0, "sit")
				_stand("vx_ob_barrels_0", p + Vector2(-44, 22))
				_warm(p + Vector2(0, 30), 130.0)
				continue
			_stand("vx_lw_press_cold" if h % 5 else "vx_fs_press", p)
			if h % 2:
				_who("engineer", p + Vector2(-20, 38), -PI * 0.4, "work", h)
				_warm(p + Vector2(-10, 36), 100.0)
		for i in range(int(r.size.x / 200.0)):
			_stand("vx_lw_belt", Vector2(r.position.x + (i + 0.5) * r.size.x / int(r.size.x / 200.0), y + 3.2 * T))
	_walks("dockhand", r.position + Vector2(40, r.size.y - 16), r.position + Vector2(r.size.x - 40, r.size.y - 16), n * 7)

## The cooling tower with one side fallen in, homes built up the inside of it.
func _cooling(r: Rect2, n: int):
	_floor(r, "vx_rf_pave")
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.56)
	_own_tower(c)
	_lived(r, c, Vector2(9.6, 10.6), n, ["vx_ob_barrels_0", "vx_ob_clothline_0", "vx_rf_garden", "vx_fl_tub", "vx_rf_coop", "vx_city_bench", "vx_rf_tank", "vx_ob_clothline_1", "vx_cd_stall", "vx_rf_garden", "vx_ob_cordwood_0"])
	_walks("town", r.position + Vector2(24, r.size.y - 9), r.end + Vector2(-24, -9), n * 5)

# --------------------------------------------------------------- Farwatch

## The great dish at the end of the street, and the ones who listen: their
## consoles in a half ring before it, smaller masts at its back.
func _array(r: Rect2, n: int):
	_paved(r, "vx_rf_pave", "vx_sd_floor_steel")
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5)
	_own_tower(c)
	for q in [Vector2(0.125, 0.16), Vector2(0.875, 0.14), Vector2(0.125, 0.62), Vector2(0.875, 0.64)]:
		_mast(r.position + r.size * q, n + int(q.y * 10.0))
	for i in range(7):
		var a := PI * (0.14 + 0.12 * i)
		var p := c + Vector2(cos(a) * 9.4, sin(a) * 9.8) * T
		var h := Vary.cell_hash(i, n, 82)
		_stand("vx_int_rack" if i % 3 == 1 else "vx_int_terminal", p)
		if i % 3 != 1:
			_who("officer" if i % 2 else "engineer", p + Vector2(0, 18), -PI * 0.5, "work", h)
		if i % 2 == 0:
			_warm(p + Vector2(0, 20), 120.0)
	_lived(r.grow_individual(0, 0, 0, -4.6 * T), c, Vector2(11.4, 13.0), n, ["vx_rf_dish", "vx_cd_planter", "vx_city_bench", "vx_ob_ropecoil_0", "vx_rf_garden", "vx_cd_tree", "vx_int_rack", "vx_city_bench", "vx_rf_dish"], ["officer", "engineer", "town"])
	_row(r, r.end.y - 1.6 * T, ["vx_city_bench", "vx_cd_planter", "vx_cd_stall", "vx_city_bench", "vx_cd_tree"], 96.0, n, ["town", "vendor", "officer"])
	_walks("town", Vector2(r.position.x + 40.0, r.end.y - 3.4 * T), Vector2(r.end.x - 40.0, r.end.y - 3.4 * T), n * 3)

## One listening mast, tall or low, a light at its foot.
func _mast(p: Vector2, k: int):
	var nm := "vx_ob_masttall" if k % 3 else "vx_ob_mastlow"
	_stand(nm, p)
	_stand(nm + "_top", p, 0.0, 0.0, p.y + 0.1)
	_warm(p + Vector2(0, 22), 100.0, Color(0.6, 0.85, 1.0, 0.22))

## A field of masts, cable drums between them, somebody up from the shops to mend one.
func _masts(r: Rect2, n: int):
	_paved(r, "vx_sd_floor_steel", "vx_sd_floor_works")
	var nx := maxi(2, int(r.size.x / (7.4 * T)))
	var ny := maxi(1, int(r.size.y / (7.0 * T)))
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 83 + n)
			var p := r.position + Vector2((i + 0.5 + (j % 2) * 0.2 - 0.1) * r.size.x / nx, (j + 0.55) * r.size.y / ny)
			_mast(p, i + j * 2)
			_stand(["vx_ob_ropecoil_0", "vx_rf_garden", "vx_rf_dish", "vx_city_bench", "vx_ob_barrels_0"][(i + j * 2) % 5], p + Vector2(84, 14))
			_warm(p + Vector2(84, 36), 100.0)
			if h % 3 == 0:
				_who("town", p + Vector2(84, 46), -PI * 0.5, "talk", h + 1)
			if h % 2:
				_who("engineer", p + Vector2(-34, 30), 0.0, "work", h)

# -------------------------------------------------------------- Pale Reach

## Ground of two sorts, here and there the other.
func _paved(r: Rect2, nm: String, odd: String):
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			room.add_static(odd if Vary.cell_hash(x, y, 17) % 9 == 0 else nm, p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)

## The open dig: sunk ground on every side of the Relic, the causeway over the
## middle of it. Squares marked out with rope, half-freed stones in them, tents
## for what must stay dry, and a cart line round to the lift.
func _dig(r: Rect2, n: int):
	var z: float = -room.marks.PIT
	var at := Vector2i((r.position - room.at(0, 0, 0)) / T + Vector2(0.5, 0.5))
	var w := int(r.size.x / T)
	var d := int(r.size.y / T)
	var open := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < d and room.ch(at.x + x, at.y + y) == "S"
	for y in range(d):
		for x in range(w):
			if not open.call(x, y):
				continue
			var h := Vary.cell_hash(x, y, 14)
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			room.add_static("vx_ss_rock" + ["", "", "_v2", "_v3", "", ""][h % 6], p, room.HALL_SLOT, 0.0, z, -20000.0 + p.y)
			if not open.call(x, y - 1):
				room.add_static("vx_sm_pit", p + Vector2(0, 2.0 - T * 0.5), room.HALL_SLOT, 0.0, z, -15000.0)
				room.add_prop("vx_int_rail", p + Vector2(0, -3.0 - T * 0.5), room.HALL_SLOT, PI)
			if not open.call(x, y + 1):
				room.add_prop("vx_int_rail", p + Vector2(0, 3.0 + T * 0.5), room.HALL_SLOT, 0.0)
			for s in [-1, 1]:
				if not open.call(x + s, y):
					room.add_prop("vx_int_rail_side", p + Vector2(s * (3.0 + T * 0.5), 0), room.HALL_SLOT)
	var clear := func(p: Vector2, half: int) -> bool:
		var c := Vector2i((p - r.position) / T)
		for y in range(-1, 2):
			for x in range(-half, half + 1):
				if not open.call(c.x + x, c.y + y):
					return false
		return true
	for j in range(int(d / 4.4)):
		for i in range(int(w / 5.6)):
			var h := Vary.cell_hash(i, j, 84)
			var p := r.position + Vector2((i + 0.5) * r.size.x / int(w / 5.6), (j + 0.6) * r.size.y / int(d / 4.4)) + Vector2(h % 13 - 6, h % 9 - 4)
			if not clear.call(p, 2):
				continue
			var k := i * 2 + j * 3 + n              # no two alike side by side or one below the other
			if k % 7 == 6 and not clear.call(p, 3):
				k += 2
			match k % 7:
				0, 4:
					_stand("vx_dw_tent_p" if k % 2 else "vx_dw_tent_c", p, z)
					_who("clerk", p + Vector2(36, 30), PI * 0.7, "work", h, z)
					_warm(p + Vector2(0, 34), 120.0)
				1:
					_stand("vx_ob_stoneblock_%d" % (h % 3), p, z)
					_who("engineer", p + Vector2(-20, 32), -PI * 0.4, "work", h, z)
				2:
					_stand("vx_wo_relic_stone", p, z)
					_who("dockhand", p + Vector2(38, 20), PI, "work", h, z)
					_warm(p + Vector2(0, 30), 100.0, Color(0.6, 0.95, 1.0, 0.24))
				3:
					_stand("vx_oh_scaffold_%d" % (h % 2), p, z)
					_who("engineer", p + Vector2(10, 34), -PI * 0.5, "talk", h, z)
				5:
					_stand("vx_dw_heap_%d" % (h % 3), p, z)
					_stand("vx_ob_barrow_0", p + Vector2(44, 28), z)
					_who("dockhand", p + Vector2(20, 34), PI, "work", h, z)
				_:
					_stand("vx_wo_relic_plate", p, z)
					_stand("vx_dw_trestle", p + Vector2(20, 34), z)
					_warm(p + Vector2(0, 30), 110.0)
	var y := r.end.y - 1.5 * T
	for i in range(w - 2):
		if open.call(i + 1, d - 2):
			_stand("vx_dw_rail_ew", Vector2(r.position.x + (i + 1.5) * T, y), z, 0.0, y - 40.0)
	slides.append(["vx_dw_cart_full", Vector2(r.position.x + 50.0, y), Vector2(r.get_center().x - 5.0 * T, y), 28.0, z + 5.0, n])
	slides.append(["vx_dw_cart", Vector2(r.get_center().x + 5.0 * T, y), Vector2(r.end.x - 50.0, y), 24.0, z + 5.0, n + 17])

## The lighthouse, the last there is, and pale stones set round it by whoever came first.
func _beacon(r: Rect2, n: int):
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.52)
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var far := Vector2((p.x - c.x) / 1.12, p.y - c.y).length() / T
			room.add_static("vx_rf_marble" if far > 9.0 and far < 10.6 else "vx_rf_pave", p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
	_own_tower(c)
	for i in range(8):
		var a := TAU * (i + 0.5) / 8.0
		var p := c + Vector2(cos(a) * 13.0, sin(a) * 11.6 + 0.8) * T
		if not r.grow(-T).has_point(p):
			continue
		_stand("vx_wo_relic_stone", p)
		_warm(p + Vector2(0, 30), 90.0, Color(0.7, 0.92, 1.0, 0.2))
		if i % 3 == 0:
			_who("town", p + Vector2(0, 32), -PI * 0.5, "watch", n * 9 + i)
	_lived(r, c, Vector2(15.4, 14.0), n, ["vx_cd_tree", "vx_city_bench", "vx_rf_garden", "vx_ob_stoneblock_0", "vx_cd_planter", "vx_fl_tub", "vx_city_bench", "vx_cd_stall"], ["town", "clerk", "vendor"])

# --------------------------------------------------------------- Broodfall

## The tower its young are raised in, clutches round the foot of it.
func _nursery(r: Rect2, n: int):
	_paved(r, "vx_int_floor_walk", "vx_int_floor_walk_v3")
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.56)
	_own_tower(c)
	for i in range(14):
		var a := TAU * (i + 0.5) / 14.0
		var p := c + Vector2(cos(a) * r.size.x * 0.42, sin(a) * r.size.y * 0.41 - r.size.y * 0.02)
		var h := Vary.cell_hash(i, n, 88)
		_stand(["vx_sm_eggs", "vx_hh_frond", "vx_sm_eggs_v2", "vx_vh_pod", "vx_hh_growth"][i % 5], p)
		if i % 5 in [0, 2]:
			room.marks.stirs.append([p, 60.0 + h % 24, Color(1.0, 0.12, 0.22, 0.32), i * 1.7])
		if i % 3 == 0:
			_who("tender", p + Vector2(-34 if cos(a) > 0.0 else 34, 14), PI if cos(a) < 0.0 else 0.0, "work", h)
			_warm(p + Vector2(0, 26), 100.0)

# ---------------------------------------------------------------- Ironwake

## The shaft: straight down through the hull to the ore lighters, headframes
## over it, benches of rock left standing and the carts that fill the rails.
func _shaft(r: Rect2, n: int):
	var M = room.marks
	M.z0 = 0.0
	var pit := r.grow(-1.5 * T)
	M._sink(pit, "vx_ss_rock", "vx_ss_rock")
	var z: float = -M.PIT
	var rows := maxi(2, int(pit.size.y / (8.6 * T)))
	for j in range(rows):
		var y := pit.position.y + (j + 0.42) * pit.size.y / rows
		var h := Vary.cell_hash(j, n, 85)
		for i in range(2):
			var p := Vector2(pit.position.x + (0.27 + 0.46 * i) * pit.size.x, y)
			if (i + j) % 2 == 0:
				_stand("vx_oh_pithead_%d" % (j % 2), p, z)
				_who("engineer", p + Vector2(30, 40), PI * 0.8, "work", h + i, z)
				_warm(p + Vector2(0, 40), 150.0, Color(FIRE, 0.3))
			else:
				_stand("vx_ss_seam" + ["", "_v2", "_v3"][j % 3], p, z)
				_stand("vx_ss_orepile", p + Vector2(10, 40), z)
				_who("dockhand", p + Vector2(-36, 34), -PI * 0.4, "work", h + i, z)
				M.stirs.append([p + Vector2(0, 26), 80.0, Color(1.0, 0.5, 0.12, 0.36), i * 1.3 + j * 2.0])
		var mid := Vector2(pit.get_center().x, y + 10.0)            # between the two, by turns: a digger, a tent, what's to go up
		if j % 3 == 1:
			_stand("vx_ss_digger", mid + Vector2(-20, 0), z)
			wheels.append([mid + Vector2(74.0, -3.0), z + 5.0, 0.0, 1.0])
			_warm(mid + Vector2(0, 40), 140.0, Color(FIRE, 0.3))
		else:
			_stand("vx_dw_tent_c" if j % 3 else "vx_dw_heap_1", mid, z)
			_stand("vx_dw_stove" if j % 3 else "vx_dw_tub", mid + Vector2(44, 26), z)
			_who("dockhand", mid + Vector2(16, 38), 0.0, "talk", h + 5, z)
			_warm(mid + Vector2(30, 36), 120.0, Color(FIRE, 0.34))
		for q in [[-0.44, "vx_dw_prop"], [-0.12, "vx_dw_lantern"], [0.13, "vx_dw_keg"], [0.45, "vx_dw_tub"]]:
			_stand(q[1], Vector2(pit.get_center().x + float(q[0]) * pit.size.x, y + 34.0 + (h % 11)), z)
		var way := y + 3.4 * T
		for i in range(int(pit.size.x / T) - 1):
			_stand("vx_dw_rail_ew", Vector2(pit.position.x + (i + 1) * T, way), z, 0.0, way - 40.0)
		slides.append(["vx_dw_cart" if j % 2 else "vx_dw_cart_full", Vector2(pit.position.x + 40.0, way), Vector2(pit.end.x - 40.0, way), 26.0 + j * 5.0, z + 5.0, j * 31 + n])

## The winding house: the station's own tower with its great wheels, heaps of
## what came up last and the shift going on.
func _winding(r: Rect2, n: int):
	_paved(r, "vx_sd_floor_works", "vx_sd_floor_steel")
	_own_tower(r.get_center())
	_lived(r, r.get_center(), Vector2(10.4, 11.0), n, ["vx_dw_heap_1", "vx_ob_chainheap_0", "vx_ob_barrow_0", "vx_ss_orepile", "vx_ob_coalsacks", "vx_dw_cart_full", "vx_ob_barrels_1", "vx_city_bench"], ["dockhand", "engineer", "overalls"])
	_walks("dockhand", Vector2(r.position.x + 30.0, r.end.y - 20.0), Vector2(r.end.x - 30.0, r.end.y - 20.0), n * 3)

## Ore by the heap, the crane that shifts it, and the ones who sort it.
func _bins(r: Rect2, n: int):
	_paved(r, "vx_sd_floor_works", "vx_sd_floor_steel")
	var nx := maxi(2, int(r.size.x / (6.2 * T)))
	var ny := maxi(2, int(r.size.y / (5.8 * T)))
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 87 + n)
			var p := r.position + Vector2((i + 0.5) * r.size.x / nx, (j + 0.6) * r.size.y / ny)
			if (i + j * 2 + n) % 5 == 0:
				_stand("vx_ob_freightcrane_0", p)
				_warm(p + Vector2(0, 40), 130.0)
				continue
			_stand(["vx_dw_heap_0", "vx_ss_orepile", "vx_dw_heap_1", "vx_ss_orepile_v2", "vx_dw_heap_2"][h % 5], p)
			if h % 3 == 0:
				_who("dockhand" if h % 2 else "engineer", p + Vector2(20, 40), -PI * 0.5, "work", h)
				_stand("vx_ob_barrow_0", p + Vector2(-34, 38))

# ------------------------------------------------------------ out in a street

## Round the resin falls where Broodfall's streets meet: warm pools fed from
## them, and those who sit in the warmth.
func _pools(c: Vector2):
	for i in range(5):
		var a := deg_to_rad(-18.0 + 54.0 * i)
		var p := c + Vector2(cos(a) * 9.0, sin(a) * 6.6) * T
		var h := Vary.cell_hash(i, 1, 90)
		room.add_prop("vx_vh_pool_%d" % (i % 2), p, room.HALL_SLOT, 0.0, Vector2(46, 24))
		room.marks.stirs.append([p, 110.0, Color(1.0, 0.6, 0.2, 0.3), i * 1.4])
		_warm(p + Vector2(0, 30), 120.0)
		_who("tender" if i % 3 else "worker", p + Vector2(40 if i % 2 else -40, 22), PI if i % 2 else 0.0, "talk", h)
