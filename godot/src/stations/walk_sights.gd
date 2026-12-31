extends "res://src/stations/tube_sights_own.gd"
## What stands beside the streets of the small stations (walk_deck.gd), each
## its own: at Abandoned Works the presses nobody has started for years and the
## cooling tower people live in. Nearly all of it are models the game has
## already; every station's own tower stands in one of its sights.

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

# --------------------------------------------------------- Abandoned Works

## The press hall: cold since the company went, washing between the machines, a
## belt that carries nothing, and a few who take them apart for parts.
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
			_stand("vx_lw_press_cold" if (i + j) % 2 else "vx_fs_press", p)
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
	_row(r, r.position.y + 1.6 * T, ["vx_ob_boxstack_1", "vx_ob_clothline_0", "vx_fl_tub", "vx_ob_cordwood_0"], 90.0, n)
	_row(r, r.end.y - 1.4 * T, ["vx_int_dp_trough", "vx_city_bench", "vx_cd_stall", "vx_ob_clothline_1", "vx_fl_tub"], 84.0, n + 3, ["town", "overalls", "vendor"])
	_walks("town", r.position + Vector2(24, r.size.y - 9), r.end + Vector2(-24, -9), n * 5)
