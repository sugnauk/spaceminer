extends "res://src/stations/tube_sights.gd"
## What you pass on the tube of the medium stations, each station's own trade
## set out beside the line: Highbank's strongrooms, Aurora's falls of light,
## Glacier's ice works, the Cut at Ember; the clans' smelters, their boilers, the
## ground at Cinder that burns, and the hulls Foundry prints; the Vharr's
## resin, their glass, and the horns at Vharr Gate; Haven's
## shaft, the Order's Fold, the lit lanes, the tolls and what they hold. Models: station_sights.py (vx_ss_*).
## tube_sights.gd has the ones the great stations share.

const NONE := Color(0, 0, 0, 1)
const FIRE := Color(1.0, 0.55, 0.2)

var falls: Array = []            # curtains of light: [p, phase]
var saws: Array = []             # wire saws at work: [p, phase]
var slides: Array = []           # what goes along a line, over and over: [model, from, to, speed, lift, phase, facing?]
var wheels: Array = []           # a digger's wheel: [p, lift, phase, scale]
var fires: Array = []            # what flickers: [p, height, how far, phase, colour?]
var prints: Array = []           # a hull laid down in layers: [model, p, scale, phase]
var horns: Array = []            # an eye that looks at what goes under it: [p, phase]
var cages: Array = []            # up and down a shaft: [p, phase]
var folds: Array = []            # what turns at Eidolon: [p, which, phase]
var bars: Array = []             # a toll: [p of its bar, phase, what waits there]
var puffs: Array = []            # where steam or dust rises: [p, how high it starts]

## Something that stands there, its foot on a floor z below or above the deck.
func _stand(nm: String, p: Vector2, z := 0.0, ang := 0.0, order = null):
	room.add_prop(nm, p, room.HALL_SLOT, ang, Vector2.ZERO, 0.0, order)
	room.props[room.bf][-1][4] = z               # add_prop takes a height below 0 for "on the floor"

func _who(job: String, p: Vector2, face: float, act: String, k: int, z := 0.0, legs := ""):
	room.yards._who(job, p, face, act, k, legs)
	room.yards.folk[-1]["z"] = z

## Somebody who walks between two places, and stands a while at each.
func _walks(job: String, a: Vector2, b: Vector2, k: int, z := 0.0):
	_who(job, a, (b - a).angle(), "", k, z)
	room.yards.folk[-1]["to"] = b

func _warm(p: Vector2, r := 120.0, c := Color(1.0, 0.78, 0.45, 0.26)):
	room.lamp(p)
	room.glow(p, r, c)

# --------------------------------------------------------------- Highbank

## Strongrooms, no two rows alike, what goes in and out of them on trolleys, the
## watch, and small squares between them where the bankers sit.
func _vaults(r: Rect2, n: int):
	var nx := maxi(2, int(r.size.x / (9.4 * T)))
	var ny := maxi(1, int(r.size.y / (8.6 * T)))
	var step := Vector2(r.size.x / nx, 8.6 * T)
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var lane := absf(fmod((y + 0.5) * T, step.y) - 7.9 * T) < T * 0.6
			var kind := "vx_sd_floor_mosaic" if lane else ("vx_sd_floor_terrazzo" if absf(fmod((x + 0.5) * T, step.x) - step.x * 0.5) < 2.0 * T else "vx_rf_marble")
			room.add_static(kind + ("_v2" if Vary.cell_hash(x, y, 4) % 5 == 0 else ""), p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
	for j in range(ny):
		var y := r.position.y + j * step.y + 4.3 * T
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 70 + n)
			var p := Vector2(r.position.x + (i + 0.5) * step.x, y)
			if (i + j * 2 + n) % 3 == 2 and nx * ny > 2:
				_square(p, step, h)
				continue
			_stand("vx_ss_vault", p)
			_warm(p + Vector2(0, 40), 130.0)
			for s in [-1.0, 1.0]:
				_stand("vx_ss_topiary" + ("_v2" if (i + j) % 2 else ""), p + Vector2(s * 104.0, 14))
			_banking(p + Vector2(0, 60), h)
		var way := y + 3.6 * T
		if way < r.end.y - 8.0:
			_walks("officer", Vector2(r.position.x + 24.0, way), Vector2(r.end.x - 24.0, way), n * 13 + j)
			_walks("clerk", Vector2(r.end.x - 60.0, way + 9.0), Vector2(r.position.x + 90.0, way + 9.0), n * 17 + j)
	var rest := r.end.y - (r.position.y + ny * step.y)                # a promenade in what is left
	if rest > 3.0 * T:
		var y := r.end.y - rest * 0.45
		for i in range(int(r.size.x / (3.6 * T))):
			var p := Vector2(r.position.x + (i + 0.5) * 3.6 * T, y + (i % 2) * 14.0)
			_stand(["vx_ss_topiary", "vx_city_bench", "vx_cd_tree", "vx_wo_chess", "vx_decor_flowers", "vx_city_bench", "vx_ss_topiary_v2"][i % 7], p)
			if i % 7 in [1, 5]:
				_who("town" if i % 2 else "clerk", p + Vector2(-6, 1), PI * 0.5, "sit", n * 19 + i, 0.0, "sit")
			elif i % 7 == 3:
				_who("clerk", p + Vector2(-26, 2), 0.0, "sit", n * 19 + i, 0.0, "sit")
				_who("town", p + Vector2(26, 2), PI, "sit", n * 23 + i, 0.0, "sit")
			if i % 3 == 0:
				_warm(p + Vector2(20, 10), 90.0)

## What is going on before a strongroom.
func _banking(q: Vector2, h: int):
	match h % 4:
		0:
			_stand("vx_ss_bullion", q + Vector2(-62, 0))
			_stand("vx_ss_bullion", q + Vector2(0, 12))
			_who("clerk", q + Vector2(-30, 8), 0.0, "work", h)
			_who("officer", q + Vector2(52, -6), PI * 0.5, "watch", h + 1)
		1:
			_stand("vx_ss_coffer", q + Vector2(-46, 4))
			_stand("vx_ss_bullion_v2", q + Vector2(54, 4))
			_who("attendant", q + Vector2(-80, 6), 0.0, "work", h)
			_who("clerk", q + Vector2(14, 4), PI, "talk", h + 1)
		2:
			_stand("vx_ss_coffer", q + Vector2(36, 8))
			_who("officer", q + Vector2(-34, 2), PI * 0.5, "watch", h)
			_who("officer", q + Vector2(-56, 6), 0.0, "talk", h + 3)
		_:
			_stand("vx_decor_table_bar", q + Vector2(0, 0))
			_stand("vx_ss_bullion", q + Vector2(-76, 6))
			_who("clerk", q + Vector2(0, -16), PI * 0.5, "serve", h)
			_who("town", q + Vector2(-4, 20), -PI * 0.5, "queue", h + 1)

## Water, clipped trees and the bench where the deals are really made.
func _square(p: Vector2, step: Vector2, h: int):
	_stand("vx_city_fountain" if h % 2 else "vx_sm_pond", p + Vector2(0, -34))
	for s in [-1.0, 1.0]:
		_stand("vx_ss_topiary", p + Vector2(s * step.x * 0.36, -70))
		_stand("vx_ss_topiary_v2", p + Vector2(s * step.x * 0.36, 30))
		_stand("vx_city_bench", p + Vector2(s * 44.0, 58))
		_stand("vx_decor_flowers", p + Vector2(s * step.x * 0.38, -18))
		if (h + int(s)) % 3:
			_who("clerk" if s > 0.0 else "town", p + Vector2(s * 44.0 - 6.0, 59), PI * 0.5, "sit", h + int(s), 0.0, "sit")
	_who("town", p + Vector2(4, 44), -PI * 0.5, "talk", h + 5)
	_warm(p + Vector2(0, 30), 130.0)

# ----------------------------------------------------------------- Aurora

## Curtains of light coming down on water, and people who came to look.
func _lightfall(r: Rect2, n: int):
	var w := int(r.size.x / T)
	var d := int(r.size.y / T)
	var at: Array = []
	var ny := maxi(1, int(r.size.y / (11.0 * T)))
	for j in range(ny):
		var nx := maxi(1, int(r.size.x / (13.0 * T)) - (j % 2 if w > 30 else 0))
		for i in range(nx):
			at.append([Vector2(r.position.x + (i + 0.5) * r.size.x / nx, r.position.y + (j + 0.56) * r.size.y / ny), Vary.cell_hash(i, j, 80 + n)])
	for y in range(d):
		for x in range(w):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var e := mini(mini(x, y), mini(w - 1 - x, d - 1 - y))
			var h := Vary.cell_hash(x, y, 7)
			# a path that winds between the falls
			var path := absf(y - d * 0.5 - sin(x * 0.42) * 1.3) < 1.1 or absf(x - w * 0.5 - sin(y * 0.5) * 1.2) < 1.0
			room.add_static("vx_sd_floor_mosaic" if e == 1 or path else ("vx_rf_basalt" if e < 3 else "vx_sm_lawn" + ["", "", "_v2", "_v3"][h % 4]), p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
			# flowers wherever nobody stands to look
			if e >= 3 and not path and h % 5 < 2 and not at.any(func(q): return absf(p.x - q[0].x) < 5.8 * T and p.y > q[0].y - 5.0 * T and p.y < q[0].y + 4.4 * T):
				_stand(["vx_fl_st_lavender", "vx_decor_bloom", "vx_decor_fern", "vx_fl_st_lavender_v2", "vx_decor_flowers", "vx_fl_bloom", "vx_decor_fern"][h / 5 % 7], p + Vector2(h % 11 - 5, h / 11 % 11 - 5))
				if h % 3 == 0:
					room.glow(p, 40.0, Color(0.75, 0.55, 1.0, 0.2))
	for i in range(3):
		_walks("town", Vector2(r.position.x + 30.0, r.position.y + (d * 0.5 + i * 0.4) * T), Vector2(r.end.x - 30.0, r.position.y + (d * 0.5 + i * 0.4) * T), n * 29 + i * 3)
	for q in at:
		var p: Vector2 = q[0]
		var h: int = q[1]
		_stand("vx_ss_fallpool", p + Vector2(0, 10), 0.0, 0.0, p.y - 60.0)
		_stand("vx_ss_fallarch", p + Vector2(0, -2), 0.0, 0.0, p.y - 2.0)
		falls.append([p, h % 7])
		room.glow(p + Vector2(0, 24), 210.0, Color(0.55, 0.6, 1.0, 0.42))
		for s in [-1.0, 1.0]:
			_stand("vx_fl_willow" if s * (1.0 if h % 2 else -1.0) > 0.0 else "vx_fl_lumen", p + Vector2(s * 146.0, -16.0 + s * 10.0))
			_stand("vx_city_bench", p + Vector2(s * 58.0, 84))
			if (h + int(s)) % 3:
				_who("town", p + Vector2(s * 58.0 - 7.0, 85), -PI * 0.5, "sit", h + int(s), 0.0, "sit")
		_who("town", p + Vector2(-8, 66), -PI * 0.5, "talk" if h % 2 else "watch", h + 5)
		_who("town", p + Vector2(10, 70), -PI * 0.5, "watch", h + 6)
		if h % 3 == 0:
			_who("kid", p + Vector2(34, 62), -PI * 0.6, "talk", h)
		_warm(p + Vector2(0, 96), 90.0)

# ---------------------------------------------------------------- Glacier

## Ice comes in rough on one side, goes under the wire, and leaves cut to size
## on sleds along the rails.
func _iceworks(r: Rect2, n: int):
	var w := r.size.x
	var ny := maxi(1, int(r.size.y / (8.0 * T)))
	var deep := r.size.y / ny
	for y in range(int(r.size.y / T)):
		for x in range(int(w / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var h := Vary.cell_hash(x, y, 12)
			var lane := absf(fmod((y + 0.5) * T, deep) - deep * 0.93) < T
			room.add_static("vx_sd_floor_works" if lane else "vx_sd_floor_steel" + ("_v2" if h % 3 == 0 else ""), p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
			if h % 4 == 0 and not lane:                 # chips and rime
				room.add_prop(["vx_fl_c_frost", "vx_fl_shards", "vx_fl_c_frost_v2"][h / 4 % 3], p, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0, p.y - 60.0)
	var c := r.get_center().x
	for j in range(ny):
		var h := Vary.cell_hash(j, n, 90)
		var y := r.position.y + (j + 0.6) * deep
		var flip := -1.0 if (j + n) % 2 else 1.0
		_stand("vx_ss_iceraw", Vector2(c - flip * w * 0.36, y - 6.0))
		if w > 29.0 * T:
			_stand("vx_ss_iceraw", Vector2(c - flip * w * 0.2, y - 44.0), 0.0, PI)
		var saw := Vector2(c + flip * w * 0.02, y)
		_stand("vx_ss_icesaw", saw)
		_stand("vx_ss_iceblock", saw + Vector2(0, 2), 0.0, 0.0, saw.y - 24.0)
		saws.append([saw, h % 9])
		for i in range(4):
			_stand("vx_ss_iceblock" + ("_v2" if (i * 3 + j) % 4 > 1 else ""), Vector2(c + flip * w * (0.21 + 0.125 * (i % 3)), y - 52.0 + (i / 3) * 62.0 + (i % 2) * 12.0))
		_stand("vx_ob_freightcrane_%d" % (h % 4), Vector2(c + flip * w * 0.41, y + 6.0))
		var way := r.position.y + (j + 0.93) * deep
		for i in range(int(w / 24.0) - 1):                       # the way they go out
			_stand("vx_dw_rail_ew", Vector2(r.position.x + 24.0 + i * 24.0, way), 0.0, 0.0, way - 40.0)
		for i in range(2):
			slides.append(["vx_ss_iceblock_v2" if i else "vx_dw_cart", Vector2(c - w * 0.44, way), Vector2(c + w * 0.44, way), 24.0, 5.0, h % 40 + i * 19])
		_who("engineer", saw + Vector2(-flip * 84.0, 18), 0.0 if flip > 0.0 else PI, "work", h)
		_who("dockhand", saw + Vector2(flip * 84.0, 26), PI if flip > 0.0 else 0.0, "work", h + 1)
		_stand("vx_dw_stove", Vector2(c - flip * w * 0.13, y + 22.0))            # and where they warm their hands
		_who("dockhand", Vector2(c - flip * w * 0.13 - 30.0, y + 26.0), 0.0, "talk", h + 2)
		_who("engineer", Vector2(c - flip * w * 0.13 + 30.0, y + 28.0), PI, "talk", h + 3)
		_warm(Vector2(c - flip * w * 0.13, y + 34.0), 130.0, Color(FIRE, 0.4))
		room.lamp(Vector2(c + flip * w * 0.36, y + 34.0))
		for s in [-1.0, 1.0]:
			_stand("vx_fl_snowpine" + ("_v2" if (j + int(s)) % 2 else ""), Vector2(c + s * (w * 0.5 - 14.0), y - 40.0))
			_stand(["vx_ob_cordwood_0", "vx_dw_sled", "vx_ob_barrels_0", "vx_ob_ropecoil_0"][(h + int(s) + 1) % 4], Vector2(c + s * (w * 0.5 - 30.0), y + 36.0))

# ------------------------------------------------------------------ Ember

## The mine: benches of rock with the seam alight in them, a digger at each,
## carts on their rails and the headframe over it all.
func _thecut(r: Rect2, n: int):
	var M = room.marks
	M.z0 = 0.0
	var pit := r.grow(-1.5 * T)
	M._sink(pit, "vx_ss_rock", "vx_ss_rock")
	var z: float = -M.PIT
	for y in range(int(pit.size.y / T)):
		for x in range(int(pit.size.x / T)):
			var h := Vary.cell_hash(x, y, 14)
			if h % 9 < 3:
				var p := pit.position + Vector2(x + 0.5, y + 0.5) * T
				room.add_static("vx_ss_rock" + ["_v2", "_v3", "_v2"][h % 3], p, room.HALL_SLOT, 0.0, z + 0.1, -19990.0 + p.y)
	var many := int(ceil(pit.size.x / 94.0))
	var rows := maxi(3, int(pit.size.y / (6.4 * T)))
	var deep := pit.size.y / rows
	for j in range(rows):
		var y := pit.position.y + 40.0 + j * deep
		var gap := -9 if j == 0 else (1 + (j * 5 + n) % 3 if j % 2 else many - 3 - (j * 3 + n) % 2)      # where you get through, and what works there
		for i in range(many):
			if absi(i * 2 - gap * 2 - 1) <= 1:
				continue
			var h := Vary.cell_hash(i, j, 100 + n)
			var p := Vector2(pit.position.x + (i + 0.5) * pit.size.x / many, y + (h % 4) * 3.0)
			_stand("vx_ss_seam" + ["", "_v2", "_v3"][(i + j * 2 + h % 2) % 3], p, z, 0.0, y - 10.0)
			M.stirs.append([p + Vector2(0, 26), 80.0, Color(1.0, 0.5, 0.12, 0.36), i * 1.3 + j * 2.0])
			_stand(["vx_ss_orepile", "vx_dw_prop", "vx_ss_orepile_v2", "vx_dw_tub", "vx_ss_orepile", "vx_ob_barrow_0", "vx_dw_powder"][h % 7], p + Vector2(h % 40 - 20, 30.0 + h % 9), z)
			if h % 3 == 0:
				_who("dockhand" if h % 2 else "engineer", p + Vector2(34, 28), -PI * 0.6, "work", h, z)
		var way := y + 0.62 * deep
		for i in range(int(pit.size.x / 24.0) - 1):
			_stand("vx_dw_rail_ew", Vector2(pit.position.x + 24.0 + i * 24.0, way), z, 0.0, way - 40.0)
		for i in range(2):
			slides.append(["vx_dw_cart_full" if i else "vx_dw_cart", Vector2(pit.position.x + 40.0, way), Vector2(pit.end.x - 40.0, way), 26.0 + j * 4.0, z + 5.0, j * 31 + n + i * 14])
		if j == 0:
			continue
		var mid := Vector2(pit.position.x + (gap + 1.0) * pit.size.x / many, y)
		if j % 2:
			var dig := mid + Vector2(-46.0, 4.0)
			_stand("vx_ss_digger", dig, z)
			wheels.append([dig + Vector2(94.0, 1.0), z + 5.0, 0.0, 1.0])
			_warm(dig + Vector2(40, 40), 150.0, Color(FIRE, 0.3))
			_who("engineer", dig + Vector2(20, 40), -PI * 0.5, "talk", n * 7 + j, z)
		else:
			_stand("vx_dw_trestle", mid + Vector2(-34, -6), z)
			_stand("vx_dw_tent_c", mid + Vector2(36, -2), z)
			_stand("vx_dw_stove", mid + Vector2(-2, 30), z)
			_who("dockhand", mid + Vector2(-26, 38), 0.0, "talk", n * 7 + j, z)
			_who("engineer", mid + Vector2(24, 38), PI, "talk", n * 7 + j + 3, z)
			_warm(mid + Vector2(0, 40), 130.0, Color(FIRE, 0.4))
	for i in range(int(r.size.x / 110.0)):                       # what stands on the rim
		var h := Vary.cell_hash(i, n, 104)
		_stand(["vx_ob_barrels_0", "vx_dw_powder", "vx_dw_tub", "vx_ob_chainheap_0", "vx_dw_keg"][h % 5], Vector2(r.position.x + (i + 0.5) * 110.0, r.end.y - 12.0))
		if h % 3 == 0:
			_who("town", Vector2(r.position.x + (i + 0.5) * 110.0 + 34.0, r.end.y - 10.0), -PI * 0.5, "watch", h)

# -------------------------------------------------------------- the clans

## Blast furnaces in a row, the iron run off into a channel and carried away in
## ladles, plate stacked where it cools.
func _smelter(r: Rect2, n: int):
	var ny := maxi(1, int(r.size.y / (10.0 * T)))
	var deep := r.size.y / ny
	var nx := maxi(2, int(r.size.x / (9.0 * T)))
	var wide := r.size.x / nx
	for y in range(int(r.size.y / T)):
		var at := fmod((y + 0.5) * T, deep) / deep
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var h := Vary.cell_hash(x, y, 15)
			var run: bool = absf(at - 0.69) * deep < T * 0.5 and x > 0 and x < int(r.size.x / T) - 1
			var nm := ("vx_sd_floor_steel" if at > 0.78 else "vx_sd_floor_works") + ("_v2" if h % 5 == 0 else "")
			room.add_static("vx_ss_runner" if run else nm, p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
	for j in range(ny):
		var top := r.position.y + j * deep
		var run := top + 0.69 * deep
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 110 + n)
			var p := Vector2(r.position.x + (i + 0.5) * wide, top + 0.5 * deep)
			fires.append([Vector2(p.x, run), 20.0, 230.0, h % 7])
			if (i + j * 2 + n) % 4 == 3 and nx > 2:                 # where it cools
				for q in [Vector2(-34, -46), Vector2(30, -18), Vector2(-30, 14)]:
					_stand("vx_ss_ingots", p + q)
				_who("dockhand", p + Vector2(58, 22), PI, "work", h)
				_who("officer", p + Vector2(-66, -8), 0.0, "watch", h + 1)
				room.lamp(p + Vector2(0, 20))
				continue
			_stand("vx_ss_furnace", p)
			puffs.append([p + Vector2(0, -12), 160.0])
			_warm(p + Vector2(0, 50), 170.0, Color(FIRE, 0.42))
			_who("engineer", p + Vector2(46, 34), PI, "work", h)
			_stand(["vx_ob_coalsacks", "vx_ob_chainheap_0", "vx_ob_barrow_0", "vx_ob_barrels_1"][h % 4], p + Vector2(wide * 0.5, 20))
		var way := top + 0.88 * deep
		for i in range(3):
			slides.append(["vx_ss_ladle" if i % 2 == 0 else "vx_cd_trolley", Vector2(r.position.x + 36.0, way), Vector2(r.end.x - 36.0, way), 30.0, 0.0, i * 11 + j * 5 + n])
		for i in range(maxi(1, int(r.size.x / 300.0))):
			_walks("dockhand", Vector2(r.position.x + 60.0 + i * 280.0, way + 20.0), Vector2(r.position.x + 230.0 + i * 280.0, way + 20.0), n * 13 + i + j * 3)

## Boilers two by two, and the watch that feeds them, washes and eats by them.
func _boilers(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_works")
	var ny := maxi(1, int(r.size.y / (8.4 * T)))
	var deep := r.size.y / ny
	var nx := maxi(2, int(r.size.x / (6.6 * T)))
	var wide := r.size.x / nx
	for j in range(ny):
		var y := r.position.y + (j + 0.52) * deep
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 120 + n)
			var p := Vector2(r.position.x + (i + 0.5) * wide, y)
			if (i * 2 + j * 3 + n) % 5 == 4:                         # off watch
				_stand("vx_decor_table_long", p + Vector2(0, 14))
				for e in range(4):
					var q := p + Vector2(-20 if e % 2 else 20, -3 if e < 2 else 31)
					_stand("vx_decor_stool", q)
					if (h + e) % 4:
						_who("dockhand" if e % 2 else "engineer", q, PI * 0.5 if e < 2 else -PI * 0.5, "eat", h + e, 0.0, "sit")
				_stand("vx_ob_dryrack_%d" % (h % 2), p + Vector2(-10, -46))
				_warm(p, 100.0)
				continue
			_stand("vx_ss_boiler", p)
			puffs.append([p + Vector2(-28, -8), 112.0])
			fires.append([p + Vector2(0, 26), 16.0, 170.0, h % 9])
			_warm(p + Vector2(0, 40), 110.0, Color(FIRE, 0.36))
			if h % 3:
				_who("engineer" if h % 2 else "dockhand", p + Vector2([-24, 24][h % 2], 46), -PI * 0.5, "work", h)
			_stand(["vx_ob_coalsacks", "vx_ob_barrow_0", "vx_ob_barrels_0", "vx_ob_coalsacks", "vx_ob_chainheap_0"][h % 5], p + Vector2(wide * 0.5, 30))
		_walks("dockhand", Vector2(r.position.x + 40.0, y + 66.0), Vector2(r.end.x - 40.0, y + 66.0), n * 11 + j)

## Ground that caught fire the year they came and has burned ever since: a way
## of plate across it, chimneys it made for itself, an old hull sunk to its ribs.
func _burning(r: Rect2, n: int):
	var w := int(r.size.x / T)
	var d := int(r.size.y / T)
	var path := func(x: int, y: int) -> bool: return absf(y - d * 0.55 - sin(x * 0.3 + n) * 2.0) < 1.1 or absf(x - w * 0.36 - sin(y * 0.4) * 1.3) < 1.0
	for y in range(d):
		for x in range(w):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var e := mini(mini(x, y), mini(w - 1 - x, d - 1 - y))
			var nm := slag(x, y, sin(x * 0.42 + n) + sin(y * 0.5 + x * 0.21) + sin(x * 0.17 - y * 0.31 + n * 2.0) > -0.1)
			if path.call(x, y):
				nm = "vx_sd_floor_steel"
			elif e == 0:
				nm = "vx_rf_basalt"
			room.add_static(nm, p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)
	for j in range(int(d / 6.0)):
		for i in range(int(w / 6.5)):
			var h := Vary.cell_hash(i, j, 130 + n)
			var c := Vector2((i + 0.5) * w / int(w / 6.5) + (h % 5 - 2) * 0.35, (j + 0.55) * d / int(d / 6.0) + (h / 5 % 5 - 2) * 0.3)
			var p := r.position + c * T
			if range(-2, 3).any(func(q): return path.call(int(c.x) + q, int(c.y)) or path.call(int(c.x), int(c.y) + q)):
				if h % 3 == 0:                                       # who works it, and what they fetch out
					_stand(["vx_ob_barrow_0", "vx_ob_chainheap_0", "vx_ob_anchor_0", "vx_ob_barrels_0"][h % 4], p + Vector2(0, 30))
					_who("engineer", p + Vector2(34, 32), PI, "work", h)
				continue
			_stand("vx_ss_vent" + ["", "_v2", "_v3", ""][h % 4], p)
			fires.append([p + Vector2(0, 20), 26.0, 190.0, h % 11])
			room.glow(p, 150.0, Color(1.0, 0.42, 0.1, 0.4))
			if h % 4 != 2:
				puffs.append([p, 44.0 if h % 4 != 1 else 28.0])
	for i in range(4):
		var x := 2 + (i * 9 + n * 2) % maxi(1, w - 4)
		var p := r.position + Vector2(x + 0.5, d * 0.55 + sin(x * 0.3 + n) * 2.0 + 0.5) * T
		_who(["town", "kid", "dockhand", "town"][i], p, [-PI * 0.5, PI * 0.5][i % 2], "watch", n * 9 + i)
		room.lamp(p)

## The tile of burning ground that goes there: they join up, 4 by 4, hot or gone out.
static func slag(x: int, y: int, hot := true) -> String:
	return "vx_ss_slag_%s%d" % ["" if hot else "c_", posmod(x, 4) + 4 * posmod(y, 4)]

## Three gantries to a row, a hull under each at whatever layer it has got to.
func _printers(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_steel")
	var ny := maxi(1, int(r.size.y / (12.0 * T)))
	var nx := maxi(1, int(r.size.x / (11.6 * T)))
	var step := Vector2(r.size.x / nx, r.size.y / ny)
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 140 + n)
			var p := r.position + Vector2((i + 0.5) * step.x, (j + 0.56) * step.y)
			for y in range(-4, 4):
				for x in range(-5, 5):
					var q := p + Vector2(x + 0.5, y + 0.5) * T
					room.add_static("vx_sd_floor_works", q, room.HALL_SLOT, 0.0, 0.1, -8990.0 + q.y)
			var nm: String = ["vx_rust_frigate", "vx_rust_corvette", "vx_rust_destroyer", "vx_rust_hauler"][(i + j * 2 + n) % 4]
			var s = room.vox.sprite(nm)
			var k := 1.0
			if s != null:
				var d: Vector2 = room.Voxel.dims(s) * 1.5
				k = minf(215.0 / d.x, 170.0 / d.y)
			prints.append([nm, p, k, h % 90])
			_stand("vx_ss_printer", p + Vector2(0, 8), 0.0, 0.0, p.y + 60.0)
			_who("engineer", p + Vector2(-158, 60), 0.0, "work", h)
			_who("officer" if h % 2 else "dockhand", p + Vector2(154, 66), PI, "watch", h + 1)
			_stand("vx_ss_ingots" if h % 2 else "vx_ss_frame", p + Vector2(-60, 112))
			_stand(["vx_ob_boxstack_1", "vx_ob_chainheap_0", "vx_ob_barrels_1"][h % 3], p + Vector2(70, 112))
			_warm(p + Vector2(0, 80), 170.0)
	_walks("dockhand", Vector2(r.position.x + 40.0, r.end.y - 14.0), Vector2(r.end.x - 40.0, r.end.y - 14.0), n * 7)

# -------------------------------------------------------------- the Vharr

func _hive_floor(r: Rect2, kind: String, way: Callable):
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var c := Vector2i(floori(p.x / T), floori(p.y / T))
			room.add_static(room.yards._skin("street" if way.call(x, y) else kind, c.x, c.y), p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)

## Sacs of resin between their ribs, no two rows in step, tapped into bowls;
## what is pressed from it goes out along the lane between.
func _resin(r: Rect2, n: int):
	var ny := maxi(1, int(r.size.y / (8.6 * T)))
	var deep := r.size.y / ny
	var nx := maxi(2, int(r.size.x / (7.0 * T)))
	_hive_floor(r, "deck", func(_x, y): return fmod((y + 0.5) * T, deep) > deep * 0.82)
	for j in range(ny):
		var y := r.position.y + (j + 0.5) * deep
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 150 + n)
			var p := Vector2(r.position.x + (i + 0.5 + (0.22 if j % 2 else -0.12)) * r.size.x / nx, y + (h % 7 - 3) * 4.0)
			p.x = clampf(p.x, r.position.x + 70.0, r.end.x - 70.0)
			if (i + j * 2 + n) % 4 == 3:                           # pressed and stacked
				for q in [Vector2(-40, -36), Vector2(34, -24), Vector2(-28, 16)]:
					_stand("vx_ss_resinbrick", p + q)
				_who("worker", p + Vector2(20, 26), PI, "work", h)
				_who("trader", p + Vector2(60, 12), PI, "watch", h + 1)
				_warm(p, 100.0)
				continue
			_stand("vx_ss_resin", p)
			room.marks.stirs.append([p, 130.0, Color(1.0, 0.62, 0.18, 0.4), i * 1.7 + j])
			_warm(p + Vector2(0, 50), 110.0)
			_who("tender" if h % 3 == 0 else "worker", p + Vector2([-30, 32][h % 2], 58), -PI * 0.5, "work", h)
			if h % 2:
				_stand(["vx_ss_resinbrick", "vx_hh_feeder", "vx_hh_pantry"][h / 2 % 3], p + Vector2(84, 30))
		var way := r.position.y + (j + 0.9) * deep
		for i in range(2):
			_walks("worker", Vector2(r.position.x + 30.0 + i * 50.0, way), Vector2(r.end.x - 30.0, way), n * 23 + j * 4 + i * 2)
		slides.append(["vx_hh_cart", Vector2(r.position.x + 40.0, way + 6.0), Vector2(r.end.x - 40.0, way + 6.0), 20.0, 0.0, j * 13 + n])

## Glass as they grow it: tall stands in the middle, small ones round them, a
## path that winds through and those who tend them by the light of it.
func _glassbeds(r: Rect2, n: int):
	var w := int(r.size.x / T)
	var d := int(r.size.y / T)
	var on := func(x: float, y: float) -> bool: return absf(y - d * 0.5 - sin(x * 0.36 + n) * d * 0.17) < 1.3 or absf(x - w * 0.5 - sin(y * 0.4 + n) * 2.0) < 1.1
	_hive_floor(r, "deck", func(x, y): return on.call(x, y))
	var glow := [Color(0.75, 0.4, 1.0, 0.6), Color(1.0, 0.4, 0.75, 0.55), Color(0.3, 0.9, 1.0, 0.5)]
	var nx := int(w / 4.6)
	var ny := int(d / 4.4)
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 160 + n)
			var c := Vector2((i + 0.5) * w / nx + (h % 5 - 2) * 0.3, (j + 0.6) * d / ny + (h / 5 % 5 - 2) * 0.25)
			var p := r.position + c * T
			if on.call(c.x, c.y) or on.call(c.x, c.y - 0.8):
				if h % 3 == 0:
					_who("tender", p + Vector2(0, 8), [0.0, PI, -PI * 0.5][h / 3 % 3], "work" if h % 2 else "watch", h)
				continue
			var edge := minf(minf(c.x, w - c.x) / w, minf(c.y, d - c.y) / d)
			if h % 11 == 0:
				_stand(["vx_vh_pool_0", "vx_fl_tubes", "vx_hh_growth"][h / 11 % 3], p)
				_warm(p, 90.0)
				continue
			_stand("vx_ss_glass" + (["", "_v2"][h % 2] if edge > 0.2 else ["_v2", "_v3", "_v3"][h % 3]), p, 0.0, [0.0, PI][h / 7 % 2])
			room.marks.stirs.append([p + Vector2(0, 14), 130.0, glow[(i + j * 2 + n) % 3], i * 1.1 + j * 1.9])
			room.glow(p + Vector2(0, 12), 120.0, Color(glow[(i + j * 2 + n) % 3], 0.34))
			if h % 2:
				room.lamp(p + Vector2(0, 26))
	for i in range(2):
		_walks("worker", r.position + Vector2(1.5, d * 0.5 + 0.4 * i) * T, r.position + Vector2(w - 1.5, d * 0.5 + 0.4 * i) * T, n * 19 + i)

## Lanes under the horns: all that comes in goes by, and is looked at twice.
func _scanner(r: Rect2, n: int):
	var ny := maxi(1, int(r.size.y / (9.4 * T)))
	var deep := r.size.y / ny
	_hive_floor(r, "deck", func(_x, y): return absf(fmod((y + 0.5) * T, deep) - deep * 0.62) < T * 1.6)
	for j in range(ny):
		var y := r.position.y + (j + 0.62) * deep
		var nx := maxi(2, int(r.size.x / (11.0 * T)))
		for i in range(nx):
			var p := Vector2(r.position.x + (i + 0.5) * r.size.x / nx, y)
			_stand("vx_ss_scanner", p + Vector2(0, -28))
			horns.append([p, i * 2.1 + j])
			room.marks.stirs.append([p, 130.0, Color(1.0, 0.16, 0.24, 0.36), i * 2.0 + j])
			_who("trader", p + Vector2(-60, 52), -PI * 0.3, "watch", n * 9 + i + j * 4)
			_who("worker", p + Vector2(64, 50), PI, "work", n * 9 + i + j * 4 + 50)
			_warm(p + Vector2(0, 40), 120.0)
			var q := Vector2(r.position.x + (i + 1.0) * r.size.x / nx - 18.0, y - 78.0)      # put aside for a second look
			if q.x < r.end.x - 60.0:
				_stand(["vx_ob_boxstack_1", "vx_hh_pantry", "vx_ob_barrels_1", "vx_hh_md_shells"][(i + j + n) % 4], q)
				_stand("vx_hh_pillar", q + Vector2(-44, 0))
			if j:                                                   # and what has been looked at, in the hall behind
				_stand(["vx_hh_pantry", "vx_ob_barrels_0", "vx_ob_boxstack_0", "vx_hh_cart"][(i * 2 + j + n) % 4], p + Vector2(-46.0, -96.0))
				_stand(["vx_hh_feeder", "vx_hh_pantry", "vx_ob_barrels_1"][(i + j + n) % 3], p + Vector2(34.0, -104.0))
				_who("worker", p + Vector2(-4.0, -86.0), [0.0, PI][i % 2], "work", n * 9 + i + j * 4 + 90)
		for i in range(3):
			slides.append([["vx_cd_trolley", "vx_hh_cart", "vx_ob_barrow_0"][i], Vector2(r.position.x + 24.0, y - 6.0), Vector2(r.end.x - 24.0, y - 6.0), 22.0, 0.0, i * 12 + j * 7])
		for i in range(2):
			_walks("worker", Vector2(r.position.x + 30.0, y + 16.0), Vector2(r.end.x - 30.0, y + 16.0), n * 21 + j * 6 + i * 3)

# ------------------------------------------------------- the independents

## Floor by a function of the tile: its model's name.
func _laid(r: Rect2, of: Callable):
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			room.add_static(of.call(x, y), p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)

## The shafts the town came for, their winding frames, a shift that waits to go
## down and one that has come up and is having its breakfast.
func _shaft(r: Rect2, n: int):
	var w := int(r.size.x / T)
	var d := int(r.size.y / T)
	_laid(r, func(x, y):
		var h := Vary.cell_hash(x, y, 17)
		return "vx_sd_floor_brick" + ("_v2" if h % 4 == 0 else "") if mini(mini(x, y), mini(w - 1 - x, d - 1 - y)) < 2 else "vx_ss_rock" + ("_v2" if h % 9 == 0 else ""))
	var at := [Vector2(0.25, 0.3), Vector2(0.72, 0.36), Vector2(0.4, 0.8)] if w > 37 else [Vector2(0.34, 0.27), Vector2(0.64, 0.74)]
	for i in range(at.size()):
		var p: Vector2 = r.position + at[i] * r.size
		_stand("vx_ss_shaftring", p, 0.0, 0.0, p.y - 90.0)
		_stand("vx_ss_headgear", p + Vector2(0, 6), 0.0, 0.0, p.y + 34.0)
		cages.append([p, i * 9.0 + n])
		_warm(p + Vector2(0, 70), 190.0)
		var s := -1.0 if i % 2 else 1.0
		for k in range(3):                                       # the next lot down
			_who("dockhand" if k % 2 else "engineer", p + Vector2(s * (134.0 + k * 20.0), 40.0 + (k % 2) * 8.0), PI if s > 0.0 else 0.0, "queue" if k else "talk", n * 7 + i * 5 + k)
		_stand("vx_ss_orepile" + ("_v2" if i % 2 else ""), p + Vector2(-s * 160.0, 10.0))
		_stand("vx_dw_tub", p + Vector2(-s * 150.0, 62.0))
		_who("engineer", p + Vector2(-s * 118.0, 44.0), PI if s > 0.0 else 0.0, "work", n * 7 + i + 60)
		var y := p.y + 104.0
		for k in range(int(r.size.x / 24.0) - 5):
			_stand("vx_dw_rail_ew", Vector2(r.position.x + 72.0 + k * 24.0, y), 0.0, 0.0, y - 40.0)
		for k in range(2):
			slides.append(["vx_dw_cart_full" if k else "vx_dw_cart", Vector2(r.position.x + 76.0, y), Vector2(r.end.x - 76.0, y), 24.0 + i * 4.0, 5.0, i * 9 + k * 15 + n])
	var yard := ["vx_dw_prop", "vx_ob_barrels_1", "vx_ob_boxstack_1", "vx_dw_tub", "vx_ob_ropecoil_0", "vx_ss_orepile_v2", "vx_ob_barrow_1", "vx_ob_yardlight"]
	for j in range(int(r.size.y / 84.0)):                           # everything that has no better place
		for i in range(int(r.size.x / 92.0)):
			var h := Vary.cell_hash(i, j, 175 + n)
			var q := r.position + Vector2((i + 0.5) * 92.0 + h % 30 - 15, (j + 0.5) * 84.0 + h / 30 % 24 - 12)
			var clear := q.distance_to(r.position + Vector2(0.84 if w > 37 else 0.2, 0.8 if w > 37 else 0.7) * r.size) > 130.0
			for c in at:
				var o: Vector2 = q - (r.position + c * r.size)
				clear = clear and not (absf(o.x) < 205.0 and absf(o.y) < 96.0) and absf(o.y - 104.0) > 34.0 and o.length() > 120.0
			if not clear or h % 7 == 0:
				continue
			var kind: String = yard[h / 7 % yard.size()]
			_stand(kind, q)
			if kind == "vx_ob_yardlight":
				_warm(q, 150.0)
			if h % 3 == 0:
				_who("dockhand" if h % 2 else "engineer", q + Vector2(-30, 10), 0.0, "work" if h % 4 else "talk", h)
	var t := r.position + Vector2(0.84 if w > 37 else 0.2, 0.8 if w > 37 else 0.7) * r.size           # breakfast
	for i in range(2):
		var q := t + Vector2(0, i * 58.0 - 34.0)
		_stand("vx_decor_table_long", q)
		for e in range(4):
			var c := q + Vector2(-20 if e % 2 else 20, -17 if e < 2 else 17)
			_stand("vx_decor_stool", c)
			if (n + i * 3 + e) % 5:
				_who("dockhand" if e % 2 else "engineer", c, PI * 0.5 if e < 2 else -PI * 0.5, "eat", n * 11 + i * 4 + e, 0.0, "sit")
	_stand("vx_city_foodcart", t + Vector2(70, -30))
	_who("chef", t + Vector2(70, -50), PI * 0.5, "serve", n + 3)
	_warm(t, 150.0)
	for i in range(int(w / 5.0)):                                   # the town's trees along the rail
		_stand(["vx_cd_tree", "vx_city_bench", "vx_decor_tree_small", "vx_ob_barrels_0", "vx_fl_tub"][(i + n) % 5], Vector2(r.position.x + (i + 0.5) * 5.0 * T, r.position.y + 20.0))

## What the Order keeps turning, each in a ring of stones, and those who come to
## sit and look until it makes sense.
func _fold(r: Rect2, n: int):
	var nx := maxi(1, int(r.size.x / (12.0 * T)))
	var ny := maxi(1, int(r.size.y / (12.5 * T)))
	var step := Vector2(r.size.x / nx, r.size.y / ny)
	_laid(r, func(x, y):
		var c := Vector2(fmod((x + 0.5) * T, step.x) - step.x * 0.5, (fmod((y + 0.5) * T, step.y) - step.y * 0.56) * 1.25).length() / T
		if (int((x + 0.5) * T / step.x) + int((y + 0.5) * T / step.y)) % 2:
			return "vx_sd_floor_tile" if c < 5.6 else "vx_rf_basalt"
		return "vx_sd_floor_mosaic" if absf(c - 5.2) < 0.7 else ("vx_sd_floor_terrazzo" if c < 4.6 else "vx_rf_basalt"))
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 170 + n)
			var c := r.position + Vector2((i + 0.5) * step.x, (j + 0.56) * step.y)
			if (i + j) % 2:
				_readers(c, step, h)
				continue
			folds.append([c, (i + j + n) % 2, h % 40])
			room.glow(c, 230.0, Color(0.6, 0.4, 1.0, 0.42))
			for k in range(8):
				var a := k * TAU / 8.0 + 0.39
				var q := c + Vector2.from_angle(a) * Vector2(132, 104)
				if k % 2:
					_stand("vx_ss_foldstone" + ("_v2" if k % 4 == 1 else ""), q)
					room.glow(q, 60.0, Color(0.35, 0.9, 1.0, 0.3))
				elif (h + k) % 5:
					room.add_prop("vx_decor_rug", q + Vector2(0, 3), room.ZONE_SLOT + (h + k) % 6, 0.0, Vector2.ZERO, 0.5, -8900.0 + q.y)
					_who("town", q, (c - q).angle(), "watch", h + k, 0.0, "sit")
			_who("clerk", c + Vector2(64, 44), PI * 0.8, "talk", h + 9)
			_who("town", c + Vector2(36, 54), 0.0, "talk", h + 10)
			for s in [Vector2(-0.44, -0.4), Vector2(0.44, -0.4)]:
				_stand(["vx_fl_willow", "vx_fl_lumen", "vx_fl_st_lavender"][(h + int(s.x * 9.0)) % 3], c + s * step)
	for j in range(ny):
		_walks("town", Vector2(r.position.x + 30.0, r.position.y + (j + 1.0) * step.y - 18.0), Vector2(r.end.x - 30.0, r.position.y + (j + 1.0) * step.y - 18.0), n * 17 + j)

## Beside each: the Order's books under trees and lamps, tea, and an argument
## about what it was they just saw.
func _readers(c: Vector2, step: Vector2, h: int):
	for s in [-1.0, 1.0]:
		_stand("vx_ss_books", c + Vector2(s * 82.0, -84.0))
		_who("town" if s < 0.0 else "clerk", c + Vector2(s * 82.0, -56.0), -PI * 0.5, "browse", h + int(s))
		_stand(["vx_fl_willow", "vx_cd_tree", "vx_fl_birch"][(h + int(s)) % 3], c + Vector2(s * step.x * 0.44, -10))
		_stand("vx_fl_tub", c + Vector2(s * step.x * 0.42, 84))
		var q := c + Vector2(s * 62.0, 24.0)
		_stand("vx_decor_table_round", q)
		for e in [-1.0, 1.0]:
			_stand("vx_decor_stool", q + Vector2(e * 17.0, 0))
			if (h + int(s * 2.0 + e)) % 4:
				_who("town", q + Vector2(e * 16.0, 0.5), 0.0 if e < 0.0 else PI, "talk" if e < 0.0 else "eat", h + int(s * 5.0 + e), 0.0, "sit")
		room.lamp(q)
	_stand("vx_ob_lamppost", c + Vector2(0, -30))
	room.glow(c, 210.0, Color(1.0, 0.68, 0.36, 0.2))
	_stand("vx_city_foodcart", c + Vector2(0, 84))
	_who("chef", c + Vector2(0, 64), PI * 0.5, "serve", h + 7)

## The lanes to everywhere, two amber and two blue, each under its gate; loads
## go up one side and come down the other, and people sit on theirs between.
func _lanes(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_steel")
	var many := maxi(2, int(r.size.x / (9.6 * T)))
	var wide := r.size.x / many
	var rows := int(r.size.y / 48.0)
	for i in range(many):
		var x := r.position.x + (i + 0.5) * wide
		var v2 := "_v2" if i % 2 else ""
		var tint := Color(0.3, 0.8, 1.0) if i % 2 else Color(1.0, 0.65, 0.25)
		for s in [-1.0, 1.0]:
			for k in range(rows):
				room.add_static("vx_ss_lanestrip" + v2, Vector2(x + s * 37.0, r.position.y + (k + 0.5) * r.size.y / rows), room.HALL_SLOT, PI * 0.5, 0.0, -8900.0 + r.position.y + (k + 0.5) * r.size.y / rows)
			for k in range(2):
				var ends := [Vector2(x + s * 37.0, r.end.y - 14.0), Vector2(x + s * 37.0, r.position.y + 20.0)]
				if s < 0.0:
					ends.reverse()
				slides.append([["vx_cd_trolley", "vx_ob_barrow_0", "vx_cargo_pod_1", "vx_cd_trolley"][(i + k * 2 + int(s)) % 4], ends[0], ends[1], 30.0 + (i % 3) * 5.0, 3.0, i * 7 + k * 13 + int(s) * 4 + n, PI * 0.5])
		for y in [0.3, 0.8]:
			var p := Vector2(x, r.position.y + r.size.y * y)
			_stand("vx_ss_lanegate" + v2, p)
			room.glow(p, 170.0, Color(tint, 0.42))
			fires.append([p, 60.0, 170.0, i * 2.0, tint])
		if i == 0:
			continue
		var edge := r.position.x + i * wide                          # between two lanes
		for k in range(int(r.size.y / 104.0)):
			var h := Vary.cell_hash(i, k, 180 + n)
			var p := Vector2(edge, r.position.y + (k + 0.6) * 104.0)
			_stand(["vx_ss_bundles", "vx_city_bench", "vx_ss_bundles_v2", "vx_cd_tree", "vx_city_bench", "vx_fl_tub"][h % 6], p)
			_who("town", p + Vector2(-18, 22), [0.0, PI, -PI * 0.5][h % 3], ["talk", "watch", "eat"][h % 3], h)
			_who("town", p + Vector2(14, 24), PI, "talk", h + 1)
			if h % 3 == 0:
				room.lamp(p)

## Booths and their bars, one load through at a time, and the queue for it.
func _tolls(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_works")
	var many := maxi(2, int(r.size.x / (11.0 * T)))
	var wide := r.size.x / many
	var ny := maxi(1, int(r.size.y / (12.0 * T)))
	var deep := r.size.y / ny
	for j in range(ny):
		for i in range(many):
			var h := Vary.cell_hash(i, j, 190 + n)
			var p := Vector2(r.position.x + (i + 0.62) * wide, r.position.y + (j + 0.4) * deep)
			for y in range(int(deep / 24.0)):
				room.add_static("vx_ss_lanestrip", Vector2(p.x + 4.0, r.position.y + j * deep + 12.0 + y * 24.0), room.HALL_SLOT, PI * 0.5, 0.0, -8900.0 + r.position.y + j * deep + y * 24.0)
			_stand("vx_ss_tollbooth", p + Vector2(-112, -4))
			_who("clerk", p + Vector2(-76, 14), 0.0, "work", h)
			bars.append([p, h % 14, ["vx_cd_trolley", "vx_cargo_pod_2", "vx_ob_barrow_1", "vx_cargo_pod_3"][h % 4], deep])
			_warm(p + Vector2(-90, 24), 150.0, Color(1.0, 0.65, 0.25, 0.36))
			for k in range(3):                                          # whoever's turn it isn't
				var q := p + Vector2(62.0 + (k % 2) * 8.0, 34.0 + k * 34.0)
				if k != 1:
					_stand("vx_ss_bundles" + ("_v2" if (h + k) % 2 else ""), q + Vector2(22, 4))
				_who("town" if (h + k) % 3 else "dockhand", q + Vector2(-12, 0), -PI * 0.5, "queue" if k else "talk", h + k * 3)
			_stand(["vx_city_bench", "vx_int_vending", "vx_ob_barrels_0"][h % 3], p + Vector2(-112, 82))
			_who("officer", p + Vector2(-62, 74), 0.0, "watch", h + 21)
			for k in range(5):                                          # what has cleared, and what hasn't
				var q := p + Vector2(-140.0 + k * 58.0 + (24.0 if k > 2 else 0.0), deep * 0.5 - 12.0 + (k % 2) * 14.0)
				if absf(q.x - p.x - 4.0) < 34.0:
					continue
				_stand(["vx_fl_birch", "vx_ob_boxstack_1", "vx_city_bench", "vx_fl_tub", "vx_cargo_pod_2", "vx_city_foodcart", "vx_cd_tree", "vx_ss_bundles"][(h + k * 3) % 8], q)
				if (h + k) % 3 == 0:
					_who("town", q + Vector2(20, 18), PI, ["talk", "eat", "watch"][(h + k) / 3 % 3], h + k + 40)
			for k in range(3):
				_stand(["vx_cargo_pod_1", "vx_cd_trolley", "vx_ob_barrow_0", "vx_cargo_pod_3"][(h + k) % 4], p + Vector2(-52.0 - (k % 2) * 6.0, 44.0 + k * 36.0 + 60.0))
			room.lamp(p + Vector2(96, deep * 0.4))

## What the customs hold until somebody pays: rows of it, a crane that has moved
## none of it today, and a guard's table in between.
func _cargo(r: Rect2, n: int):
	_floor(r, "vx_sd_floor_steel")
	var nx := maxi(2, int(r.size.x / (7.4 * T)))
	var ny := maxi(2, int(r.size.y / (6.4 * T)))
	for j in range(ny):
		for i in range(nx):
			var h := Vary.cell_hash(i, j, 200 + n)
			var p := r.position + Vector2((i + 0.5 + (0.12 if j % 2 else -0.12)) * r.size.x / nx, (j + 0.62) * r.size.y / ny)
			if (i * 2 + j * 3 + n) % 7 == 3:
				_stand("vx_decor_table_round", p)
				for s in [-1.0, 1.0]:
					_stand("vx_decor_stool", p + Vector2(s * 17.0, 0))
					_who("officer" if s < 0.0 else "dockhand", p + Vector2(s * 16.0, 0.5), 0.0 if s < 0.0 else PI, "eat" if h % 2 else "talk", h + int(s), 0.0, "sit")
				_stand("vx_ob_freightcrane_%d" % (h % 4), p + Vector2(50, -34))
				_warm(p, 130.0)
				continue
			if h % 4 == 0:                                              # smaller things, by the pallet
				for k in range(6):
					var m := h / 4 + k * 5
					_stand(["vx_cargo_pod_1", "vx_ob_boxstack_1", "vx_cargo_pod_2", "vx_ob_barrels_1", "vx_cargo_pod_3", "vx_ob_boxstack_0", "vx_ss_bundles_v2"][m % 7], p + Vector2((k % 3 - 1) * 48.0, (k / 3) * 44.0 - 34.0))
			else:
				_stand("vx_ss_heldcargo" + ("_v2" if h % 2 else ""), p)
			if h % 3 == 0:
				_who(["officer", "clerk", "dockhand"][h / 3 % 3], p + Vector2(20, 40), -PI * 0.5, "watch" if h % 2 else "work", h)
				room.lamp(p + Vector2(0, 44))
			elif h % 3 == 1:
				_stand(["vx_ob_ropecoil_0", "vx_cd_trolley", "vx_ob_barrels_1"][h / 3 % 3], p + Vector2(-34, 44))
				room.glow(p + Vector2(0, 40), 90.0, Color(1.0, 0.7, 0.35, 0.22))
	_walks("officer", Vector2(r.position.x + 24.0, r.end.y - 10.0), Vector2(r.end.x - 24.0, r.end.y - 10.0), n * 5)

# ----------------------------------------------------------------- moving

func draw(v):
	super(v)
	for q in falls:
		var p: Vector2 = q[0]
		if not room.visible_at(p, 170.0, 60.0):
			continue
		for i in range(4):
			var k := int(room.t * 9.0 + float(q[1]) + i * 1.7) % 4
			v.put("vx_ss_fall_%d" % k, p + Vector2((i - 1.5) * 42.0, 0), 0.0, 1.0, NONE, 5.0, p.y - 1.0)
		v.add_light(p + Vector2(0, 14), 50.0, 260.0, Color(0.62, 0.7, 1.0), 1.7 + 0.25 * sin(room.t * 1.3 + float(q[1])))
	for q in saws:
		var p: Vector2 = q[0]
		if room.visible_at(p, 90.0, 60.0):
			var u := 0.5 + 0.5 * cos(room.t * 0.35 + float(q[1]))
			v.put("vx_ss_icewire", p, 0.0, 1.0, NONE, 22.0 + u * 58.0, p.y + 1.0)
			if u < 0.35:
				for i in range(2):
					var w := fmod(room.t * 0.7 + i * 0.5, 1.0)
					v.put("vx_wo_quench_puff", p + Vector2(i * 30.0 - 14.0, 16.0), i * 2.0 + w, 0.3 * (1.0 - w), NONE, 30.0 + w * 16.0, p.y + 20.0)
	for q in slides:
		var a: Vector2 = q[1]
		var b: Vector2 = q[2]
		var p := a.move_toward(b, fmod(room.t * float(q[3]) + float(q[5]) * 17.0, a.distance_to(b)))
		if room.visible_at(p, 60.0, 60.0):
			v.put(q[0], p, q[6] if q.size() > 6 else 0.0, 1.0, NONE, float(q[4]), p.y)
	for q in wheels:
		var p: Vector2 = q[0]
		if room.visible_at(p, 80.0, 60.0):
			v.put("vx_ss_diggerwheel_%d" % (int(room.t * 8.0) % 4), p, 0.0, float(q[3]), NONE, float(q[1]), p.y)
			v.add_light(p + Vector2(20, 10), 20.0, 130.0, Color(1.0, 0.6, 0.25), 1.0 + 0.3 * sin(room.t * 9.0))
	for q in fires:
		if room.visible_at(q[0], 90.0, 60.0):
			var f := float(q[3])
			v.add_light(q[0], float(q[1]), float(q[2]), q[4] if q.size() > 4 else Color(1.0, 0.5, 0.18), 1.5 + 0.3 * sin(room.t * 5.3 + f) + 0.2 * sin(room.t * 13.0 + f * 2.0))
	for q in prints:
		var p: Vector2 = q[1]
		if room.visible_at(p, 200.0, 90.0):
			var u := fmod(room.t / 90.0 + float(q[3]) / 90.0, 1.0)
			var done := clampf(u * 1.15, 0.06, 1.0)
			v.put(q[0], p, 0.0, q[2], Voxel.cut(v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), done), 4.0, p.y)
			var side := sin(room.t * 0.9 + float(q[3])) * 88.0
			var z := lerpf(26.0, 104.0, done)
			v.put("vx_ss_printhead", p + Vector2(side, 4.0), 0.0, 1.0, NONE, z, p.y + 58.0)
			if done < 1.0:
				v.add_light(p + Vector2(side, 10.0), z, 170.0, Color(1.0, 0.75, 0.4), 1.6 + 0.6 * sin(room.t * 23.0))
	for q in horns:
		var p: Vector2 = q[0]
		if room.visible_at(p, 130.0, 60.0):
			var a := sin(room.t * 0.8 + float(q[1]))
			v.add_light(p + Vector2(a * 46.0, 6.0), 34.0, 150.0, Color(1.0, 0.2, 0.26), 2.2 if absf(a) < 0.75 else 1.2)
	for q in cages:
		var p: Vector2 = q[0]
		if room.visible_at(p, 120.0, 90.0):
			var u := clampf(0.5 + 0.8 * cos(room.t * 0.3 + float(q[1])), 0.0, 1.0)
			if u < 0.95:                                            # down there you don't see it
				v.put("vx_ss_cage", p + Vector2(0, 8), 0.0, 1.0, NONE, lerpf(70.0, 0.0, u), p.y + 10.0)
	for q in folds:
		var p: Vector2 = q[0]
		if room.visible_at(p, 130.0, 60.0):
			v.put("vx_ss_fold_%d" % int(q[1]), p, 0.55 * sin(room.t * 0.22 + float(q[2])), 1.0, NONE, 0.0, p.y)
			v.add_light(p + Vector2(0, 16), 70.0, 240.0, Color(0.62, 0.45, 1.0), 1.5 + 0.4 * sin(room.t * 0.7 + float(q[2])))
	for q in bars:
		var p: Vector2 = q[0]
		if room.visible_at(p, 180.0, 40.0):
			var u := fmod(room.t + float(q[1]), 14.0)                  # up it goes, one through, down again
			var up := u > 8.0 and u < 13.0
			v.put("vx_ss_tollbar_%d" % int(up), p, 0.0, 1.0, NONE, 0.0, p.y)
			var far: float = float(q[3]) * 0.4
			var y := lerpf(float(q[3]) * 0.55, 40.0, clampf(u / 5.0, 0.0, 1.0)) if u < 8.6 else lerpf(40.0, -far, clampf((u - 8.6) / 4.2, 0.0, 1.0))
			if u < 12.8:
				v.put(q[2], p + Vector2(4.0, y), PI * 0.5, 1.0, NONE, 3.0, p.y + y)
			v.add_light(p + Vector2(-64.0, 4.0), 32.0, 110.0, Color(0.3, 1.0, 0.45) if up else Color(1.0, 0.25, 0.2), 1.6)
	for q in puffs:
		if room.visible_at(q[0], 60.0):
			for i in range(3):
				var u := fmod(room.t * 0.25 + i / 3.0, 1.0)
				v.put("vx_wo_quench_puff", (q[0] as Vector2) + Vector2((i - 1) * 8.0, 0), i * 2.0, (0.3 + 0.5 * u) * (1.0 - u * u), NONE, float(q[1]) + u * 50.0, (q[0] as Vector2).y + 6.0)
