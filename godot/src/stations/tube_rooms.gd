extends RefCounted
## What stands in the areas of a station with a tube (tube_deck.gd):
## the arrivals hall, the ore and trade floor with its cargo yard, the arcade,
## the night market and the ships for sale. Where each goes is in the plan
## (tube_plans.gd "spots"); it is all built through the room's own add_prop,
## decor, dress and add_spot. Everything is a model from the voxel kits.

const Show := preload("res://src/stations/show_ships.gd")
const Clutter := preload("res://src/art/clutter.gd")
const CargoPanel := preload("res://src/stations/cargo_panel.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const LOADER := 34.0             # wu/s
const ICE := Color(0.45, 0.9, 1.0)

var room
var T := 24.0
var gate := Vector2(-1e6, 0)
var desk := Vector2(-1e6, 0)     # the ore market's counter
var show                         # the ships you can walk into (show_ships.gd)
var ships: Array = []            # what floats or stands on a table: [model, p, angle, scale, order, lift]
var loaders: Array = []          # {a, b, o}: robots carrying crates across the yard

func _init(r):
	room = r
	T = r.T
	show = Show.new(r)

func build():
	for s in room.plan.spots:
		call("_" + str(s[0]), Rect2(s[1], s[2], s[3], s[4]))
	_lift_hall()

func _at(x: float, y: float) -> Vector2:
	return room.at(0, x, y)

func _put(nm: String, x: float, y: float, solid := Vector2.ZERO, slot := -1, ang := 0.0) -> Vector2:
	var p := _at(x, y)
	room.add_prop(nm, p, room.HALL_SLOT if slot < 0 else slot, ang, solid)
	return p

func _watch(x: float, y: float, face := -PI * 0.5):
	room.add_spot("watch", _at(x, y), face, 0)

func _bench(x: float, y: float):
	room._thing("bench", _at(x, y))

## A pale pad with a lit edge, its corners cut: half its size in tiles.
func _pad(p: Vector2, hx: int, hy: int, cut: int):
	var on := func(x: int, y: int) -> bool: return absi(x) <= hx and absi(y) <= hy and absi(x) + absi(y) <= cut
	for y in range(-hy, hy + 1):
		for x in range(-hx, hx + 1):
			if not on.call(x, y):
				continue
			var e := p + Vector2(x, y) * T
			room.add_static("vx_int_floor_plaza", e, room.HALL_SLOT, 0.0, room.WALK_Z, -8500.0 + e.y)
			for d in [[0, 1, 0.0], [0, -1, PI], [1, 0, -PI * 0.5], [-1, 0, PI * 0.5]]:
				if not on.call(x + d[0], y + d[1]):
					room.add_static("vx_int_dp_kerb", e + Vector2(d[0], d[1]) * T * 0.5, room.HALL_SLOT, d[2], room.WALK_Z, -8300.0 + e.y)

func _lit(nm: String, x: float, y: float, solid: Vector2, c: Color, r := 90.0, slot := -1) -> Vector2:
	var p := _put(nm, x, y, solid, slot)
	room.lamp(p + Vector2(0, 14))
	room.glow(p, r, Color(c, 0.26))
	return p

# ------------------------------------------------------------ hangar stop

## A lift for every dock in one row, backs to the platform. Yours is the
## room's own (tube_deck.gd _ways_out); the others are other people's.
func _lift_hall():
	for i in range(room.plan.lifts.size()):
		var l: Array = room.plan.lifts[i]
		var p := _at(l[0], l[1])
		var mine: bool = i == room.my_dock()
		if not mine:
			room.add_lift_car(p)
			room.lamp(p + Vector2(0, 1.5 * T))
		room.glow(p + Vector2(0, 1.6 * T), 96.0 if mine else 56.0, Color(ICE, 0.5) if mine else Color(1.0, 0.8, 0.5, 0.16))
		for s in [-1.0, 1.0]:
			_put("vx_int_dp_column", l[0] + s * 3.0, l[1] + 0.2, Vector2(20, 14))
			if mine:
				room.glow(p + Vector2(s * 3.0 * T, T), 60.0, Color(ICE, 0.4))
			room.add_spot("lift", p + Vector2(s * 0.7 * T, 1.7 * T), -PI * 0.5, 0)
			if i % 2 == 0:
				room._thing("planter", _at(l[0] + s * 5.0, l[1] + 0.4))
		room.doorways.append(Rect2(p + Vector2(-44, -8), Vector2(88, 88)))
	if room.plan.has("foot"):
		_boards()
		return
	var a: Array = room.plan.areas[0]
	var cx: float = a[0] + a[2] * 0.5
	for s in [-1.0, 1.0]:
		_lit("vx_city_departures", cx + s * 21.0, a[1] + 6.6, Vector2(230, 14), ICE, 150.0)
		for k in [-3.0, 0.0, 3.0]:
			_watch(cx + s * 21.0 + k, a[1] + 8.2)
	room._way_sign(_at(cx, a[1] + 6.4))
	room._way_sign(_at(cx + (7.0 if a[2] > 80 else 0.0), a[1] + 19.6))

## A small station's: a screen between one lift and the next, and a sign to everything.
func _boards():
	var l: Array = room.plan.lifts
	for i in range(l.size() - 1):
		var x: float = (l[i][0] + l[i + 1][0]) * 0.5
		_lit("vx_int_screen", x, l[i][1] - 0.6, Vector2(98, 8), ICE, 80.0)
		_watch(x, l[i][1] + 1.0)
	room._way_sign(_at((l[2][0] + l[3][0]) * 0.5, l[2][1] + 3.2))

## Somewhere to wait: seats in rows, tables, green, a screen on the wall.
func _lounge(r: Rect2):
	var foot: bool = room.plan.has("foot")          # places of any size there
	for j in range(clampi(int(r.size.y / 4.6), 1, 3) if foot else 2):
		for i in range(clampi(int(r.size.x / 8.0), 1, 5) if foot else 4):
			room.dress(0, ["seats", "plants", "seats", "dining"][(i + j) % 4], r.position.x + 4.0 + i * 8.0, 3.4, [r.position.y + 0.6 + j * 4.6, r.position.y + 3.6 + j * 4.6])
	room.lamp(_at(r.get_center().x, r.get_center().y))

## Fuel and repair crews get their carts ready here.
func _service(r: Rect2):
	_put("vx_ter_tanks", r.position.x + 4.0, r.position.y + 2.4, Vector2(120, 60))
	_put("vx_ter_tanks", r.position.x + 28.0, r.position.y + 2.4, Vector2(120, 60))
	for i in range(3):
		_put("vx_int_fuel_cart", r.position.x + 9.5 + i * 2.4, r.position.y + 2.0, Vector2(26, 16))
		_lit("vx_int_hangar_terminal", r.position.x + 17.0 + i * 3.0, r.position.y + 1.4, Vector2(26, 12), ICE, 50.0)
		_watch(r.position.x + 17.0 + i * 3.0, r.position.y + 2.5)
	_put("vx_int_craft_bench", r.position.x + 6.0, r.position.y + 6.6, Vector2(40, 18))
	_put("vx_int_tool_wall", r.position.x + 12.0, r.position.y + 6.2, Vector2(40, 10))
	Clutter.pile(room._clut_add, "cargo", _at(r.position.x + 20.0, r.position.y + 6.6), 3, Vector2.RIGHT, 24.0)
	_put("vx_int_loader_bot", r.position.x + 26.0, r.position.y + 6.4, Vector2(22, 16))
	for x in [6.0, 12.0]:
		_watch(r.position.x + x, r.position.y + 7.8)

# ---------------------------------------------------------- exchange stop

## The ore and trade floor: a ring of price screens round a hologram of the
## worlds the station trades with, ore on show, and the counter you sell at.
func _trade(r: Rect2):
	var c := r.get_center()
	_pad(_at(floorf(c.x) + 0.5, floorf(c.y) + 0.5), 7, 6, 10)
	var p := _put("vx_at_holo_table", c.x, c.y, Vector2(170, 130))
	room.glow(p, 210.0, Color(ICE, 0.34))
	room.lamp(p)
	ships.append(["vx_ch_holo_world", p, 0.0, 1.3, p.y + 70.0, 44.0])
	for k in range(12):
		var a := (k + 0.5) * TAU / 12.0
		var q := c + Vector2(cos(a) * 8.6, sin(a) * 7.2)
		_put("vx_int_terminal", q.x, q.y, Vector2(14, 8), -1, 0.0)
		room.add_spot("watch", _at(q.x, q.y) + Vector2(0, 13), -PI * 0.5, 0)
		if k % 3 == 0:
			room.lamp(_at(q.x, q.y) + Vector2(0, 20))
	for x in [3.0, 9.0, 20.0, 26.0]:
		_lit("vx_int_screen", r.position.x + x, r.position.y + 0.8, Vector2(98, 8), ICE, 70.0)
		_watch(r.position.x + x - 1.0, r.position.y + 2.2)
		_watch(r.position.x + x + 1.0, r.position.y + 2.2)
	for i in range(6):
		var q := Vector2(r.position.x + (1.6 if i % 2 == 0 else r.size.x - 1.6), r.position.y + 6.0 + (i / 2) * 6.0)
		_lit("vx_int_ore_2x2", q.x, q.y, Vector2(48, 40), [Color(0.4, 0.9, 1.0), Color(0.9, 0.5, 1.0), Color(1.0, 0.8, 0.4)][i % 3], 70.0)
	for s in [-1.0, 1.0]:                            # traders' desks, back to back
		for j in range(3):
			var q := Vector2(c.x + s * 11.2, r.position.y + 6.6 + j * 6.0)
			_put("vx_int_bay_console", q.x, q.y, Vector2(34, 18))
			room.lamp(_at(q.x, q.y + 0.8))
			_watch(q.x, q.y + 1.0)
	# the ore counter
	desk = _at(c.x, r.end.y - 2.2)
	room.add_prop("vx_int_counter", desk, room.ZONE_SLOT + 2, 0.0, Vector2(110, 18))
	room.glow(desk, 110.0, Color(1.0, 0.85, 0.5, 0.3))
	room.lamp(desk + Vector2(0, 20))
	for s in [-1.0, 1.0]:
		_put("vx_int_ore_1x1", c.x + s * 3.6, r.end.y - 2.2, Vector2(26, 20))
		_put("vx_int_kiosk_brand", c.x + s * 5.4, r.end.y - 2.2, Vector2(20, 12))

func near(p: Vector2):
	if p.distance_to(desk + Vector2(0, 0)) < 62.0:
		return {"kind": "tram", "p": desk, "market": true, "title": "ORE AND CARGO MARKET", "what": "Sell what's in your hold"}
	return null

func open_market():
	var g = room.g
	if g.get("cbay") != null:
		room.open_modal(CargoPanel.new(g, room, g.cbay.here_station(), "sell"))

## Stacks of crates under a crane, robots carrying them across.
func _yard(r: Rect2):
	for j in range(5):
		for s in [0, 1]:
			var x := r.position.x + (2.2 if s == 0 else r.size.x - 2.2)
			var y := r.position.y + 2.6 + j * 5.2
			_put(["vx_cd_stack", "vx_cd_stack_v2", "vx_cd_stack_v3", "vx_int_crate_2x2"][(j + s) % 4], x, y, Vector2(62, 44))
	for j in range(4):
		loaders.append({"a": _at(r.position.x + 5.2, r.position.y + 4.6 + j * 6.0), "b": _at(r.end.x - 5.2, r.position.y + 4.6 + j * 6.0), "o": j * 2.7})
		room.lamp(_at(r.get_center().x, r.position.y + 4.0 + j * 6.0))
	room.marks._crane(Rect2(_at(r.position.x + 1.5, r.position.y), Vector2(r.size.x - 3.0, r.size.y) * T), true, _at(0, r.get_center().y).y)

# -------------------------------------------------------------- shops stop

## The green end of the arcade. Kept free of walls: a big store goes here.
func _green(r: Rect2):
	room.marks.build("garden", Rect2(_at(r.position.x, r.position.y), r.size * T), 3, room.WALK_Z)

## The walk between the two rows of shops, hung with light.
func _promenade(r: Rect2):
	for i in range(int(r.size.x / 6.0)):
		var x := r.position.x + 3.0 + i * 6.0
		var y := r.position.y + r.size.y * 0.5 - 1.0
		match i % 4:
			0:
				_lit("vx_city_glowtree", x, y, Vector2(26, 20), Color(1.0, 0.4, 0.9), 120.0)
			1:
				_bench(x, y)
				_lit("vx_city_neonpost", x + 2.0, y, Vector2(8, 8), Color(1.0, 0.35, 0.8), 80.0)
			2:
				room._thing("planter", _at(x, y))
			_:
				room._thing("stall", _at(x, y))
	for i in range(int(r.size.x / 9.0)):
		var p := _at(r.position.x + 5.0 + i * 9.0, r.position.y + 1.2)
		room.add_prop("vx_int_dp_festoon", p, room.HALL_SLOT, 0.0, Vector2.ZERO, 60.0, p.y + 60.0)

# --------------------------------------------------------------- food stop

## The night market: a fountain, carts and stalls with their own neon, tables
## between them under strings of light.
func _market(r: Rect2):
	var c := r.get_center()
	var long: bool = room.kit == "clan"
	if long:
		_long_table(r)
	else:
		var f := _put("vx_vh_pool_0" if room.kit == "hive" else "vx_city_fountain", c.x, c.y, Vector2(230, 170))
		room.glow(f, 220.0, Color(ICE, 0.3))
		room.lamp(f)
	var n := 0
	for j in range(clampi(int((r.size.y - 0.2) / 4.7), 1, 4)):
		for i in range(mini(9, int((r.size.x - 2.0) / 6.3))):
			var x := r.position.x + 4.0 + i * 6.3
			var y := r.position.y + 2.4 + j * 4.7
			if room.kept.any(func(q): return q.grow(40.0).has_point(_at(x, y))):
				continue
			if absf(y - c.y) < 3.4 if long else absf(x - c.x) < 7.4 and absf(y - c.y) < 6.2:
				continue
			n += 1
			match (i + j * 2) % 4:
				0:
					room._thing("stall" if n % 2 else "cart_food", _at(x, y))
					room.glow(_at(x, y), 90.0, Color(1.0, 0.6, 0.3, 0.12) if long else Color([Color(1.0, 0.35, 0.7), Color(0.3, 0.9, 1.0), Color(1.0, 0.7, 0.3)][n % 3], 0.3))
				1, 3:
					room._thing("table", _at(x, y))
				_:
					if long:
						_put("vx_ob_barrels_0" if n % 2 else "vx_ob_cordwood_0", x, y, Vector2(60, 30))
					elif n % 2:
						_lit("vx_city_glowtree", x, y, Vector2(26, 20), Color(0.5, 1.0, 0.8), 110.0)
					else:
						_lit("vx_cd_booth", x, y, Vector2(64, 50), Color(1.0, 0.5, 0.8), 100.0)
	for j in range(clampi(int(r.size.y / 6.0), 1, 3)):
		for i in range(mini(7, int(r.size.x / 8.2))):
			var p := _at(r.position.x + 5.0 + i * 8.2, r.position.y + 4.4 + j * 5.0)
			room.add_prop("vx_int_dp_festoon", p, room.HALL_SLOT, 0.0, Vector2.ZERO, 60.0, p.y + 40.0)

## The lift up the tower to the Oruun homes (oruun_quarter.gd), among their
## plants and in their light; tube_deck.gd tower_door() is where you stand for it.
func _quarter(r: Rect2):
	var p: Vector2 = room.tower_door() - Vector2(0, 1.7 * T)
	var x: float = p.x / T
	var y := r.position.y + 5.0
	room.kept.append(Rect2(_at(r.position.x, r.position.y), r.size * T))
	if room.homes:
		room.add_lift_car(p)
	for s in [-1.0, 1.0]:
		_put("vx_int_dp_column", x + s * 3.0, y + 0.2, Vector2(20, 14))
		_lit("vx_fl_lumen", x + s * 4.4, y + 1.6, Vector2(24, 18), Color(0.65, 0.5, 1.0), 100.0)
		_put("vx_fl_tub", x + s * 4.2, y + 5.0, Vector2(28, 18))
	room.glow(p + Vector2(0, 1.6 * T), 120.0, Color(0.65, 0.5, 1.0, 0.45))
	room.lamp(p + Vector2(0, 1.5 * T))
	room._way_sign(_at(x + 2.6, y + 6.0))

## Room for a pool table and two who play (arcade/spots.gd puts it there), lit.
func _games(r: Rect2):
	var c := _at(r.get_center().x, r.get_center().y)
	room.kept.append(Rect2(_at(r.position.x, r.position.y), r.size * room.T))
	room.lamp(c)
	room.glow(c, 130.0, Color(1.0, 0.7, 0.4, 0.25))

## One table the length of the hall, for whoever isn't on watch, with a fire in
## the middle of it that something is always turning over.
func _long_table(r: Rect2):
	var c := r.get_center()
	var f := _put("vx_ob_kiln_1", c.x, c.y, Vector2(110, 80))
	room.add_prop("vx_ob_kiln_1_top", f, room.HALL_SLOT, 0.0, Vector2.ZERO)
	room.lamp(f + Vector2(0, 50))
	room.glow(f, 200.0, Color(1.0, 0.55, 0.2, 0.2))
	room.kept.append(Rect2(_at(r.end.x - 16.0, c.y + 1.8), Vector2(10.0, 9.2) * room.T))      # where they play pool (arcade/spots.gd)
	var many := int((r.size.x * 0.5 - 6.0) / 2.0)
	for side in [-1.0, 1.0]:
		for i in range(many):
			var p := _put("vx_decor_table_long", c.x + side * (4.0 + i * 2.0), c.y, Vector2(48, 22))
			for y in [-17.0, 18.0]:
				var q := p + Vector2(0, y)
				var face := PI * 0.5 if y < 0.0 else -PI * 0.5
				var h := Vary.cell_hash(int(q.x), int(q.y), 64)
				room.add_prop("vx_decor_stool", q, room.HALL_SLOT, 0.0, Vector2.ZERO)
				if h % 5 < 2:
					room.add_spot("sit", q, face, 0)
				else:
					room.yards._who(["town", "dockhand", "engineer"][h % 3], q, face, "eat", h, "sit")
			if i % 5 == 2:
				room.glow(p, 120.0, Color(1.0, 0.65, 0.3, 0.12))
		var e := _put("vx_md_rust_banner", c.x + side * (4.5 + many * 2.0), c.y, Vector2(20, 12), room.ZONE_SLOT + (2 if side > 0.0 else 4))
		room.glow(e, 90.0, Color(1.0, 0.6, 0.25, 0.25))

# -------------------------------------------------------------- sales stop

## Small ships at their real size, open to walk into (show_ships.gd), each in a
## berth let into the floor. Between them, on the floor itself: somewhere to sit
## and look, engines and wings on stands, the mining mech.
func _showfloor(r: Rect2):
	var spot := [r.position.x, r.position.y, r.size.x, r.size.y]
	show.build([""] + spot)
	var berths: Array = Show.places([""] + spot, room.plan.get("shown", Show.SHOWN))
	var two := r.size.y >= Show.DEEP * 2
	for i in range(berths.size()):
		var b: Rect2 = Rect2(berths[i][1])
		var c := b.get_center()
		room.glow(_at(c.x, c.y), 300.0, Color(ICE, 0.16))
		for y in [b.position.y + 3.0, b.end.y - 3.0]:
			for x in [b.position.x - 0.7, b.end.x + 0.7]:
				if two and (x < r.position.x or x > r.end.x):
					continue
				_put("vx_sl_post", x, y, Vector2(10, 8))
				room.lamp(_at(x, y))
		_put("vx_int_kiosk_brand", b.end.x + 0.8 if b.end.x + 1.0 < r.end.x else b.position.x - 0.8, b.end.y - 1.2, Vector2(20, 12))
		for y in [b.position.y + 5.5, b.position.y + 8.0]:
			_watch(b.position.x - 1.0, y, 0.0)
			_watch(b.end.x + 1.0, y, PI)
		# what stands in the gap beside it
		if two:
			_between(i, c.x + (-Show.WIDE if i % 2 else Show.WIDE), c.y)
		elif i < berths.size() - 1:
			var gx := (c.x + Rect2(berths[i + 1][1]).get_center().x) * 0.5
			if i % 2:
				_between(1, gx, c.y - 3.5)
				_between(2, gx, c.y + 2.5)
			else:
				_between(0, gx, c.y)

func _between(i: int, gx: float, y0: float):
	match i:
		0, 3:
			for y in [y0 - 4.0, y0 + 3.0]:
				_bench(gx - 1.5, y)
				_bench(gx + 1.5, y)
				room._thing("planter", _at(gx, y - 1.4))
			_lit("vx_city_glowtree", gx, y0 - 1.0, Vector2(26, 20), ICE, 120.0)
		4:
			var m := _put("vx_sh_turntable", gx, y0)
			room.solids.append(Rect2(m - Vector2(30, 24), Vector2(60, 48)))
			ships.append(["vx_veh_mech", m, PI * 0.5, 1.0, m.y + 6.0, 12.0])
			room.lamp(m + Vector2(0, 30))
		_:
			_put(["", "vx_fs_engine", "vx_gh_wing", "", "", "vx_gh_probe"][i], gx, y0, Vector2(112, 56))
			room.lamp(_at(gx, y0 + 1.6))
			_watch(gx - 1.0, y0 + 2.6)
			_watch(gx + 1.0, y0 + 2.6)

## The way into the hall of every ship there is (sales_hall.gd).
func _gate(r: Rect2):
	var c := r.get_center()
	var p := _at(c.x, r.position.y + 0.8)
	room.add_prop("vx_int_showroom_gate", p, room.ZONE_SLOT + 4, 0.0, Vector2(168, 20))
	room.glow(p + Vector2(0, T), 150.0, Color(ICE, 0.4))
	room.lamp(p + Vector2(0, 1.4 * T))
	gate = p + Vector2(0, 1.7 * T)
	for s in [-1.0, 1.0]:
		room.add_spot("lift", gate + Vector2(s * T, 0), -PI * 0.5, 0)

## The doors of the station's ship auction (careers/auctions.gd HOUSES).
func _house(r: Rect2):
	if room.house() == "":
		return
	room.house_at = _at(r.get_center().x, r.position.y + 0.8)
	room.bf = 0
	room.add_house_door(0, room.house_at, room.WALK_Z)
	room.doorways.append(Rect2(room.house_at - Vector2(48, 8), Vector2(96, 96)))

# ----------------------------------------------------------------- moving

func draw(v):
	show.draw(v)
	for s in ships:
		if room.visible_at(s[1], 420.0):
			var spin: bool = str(s[0]).begins_with("vx_ch_")
			v.put(s[0], s[1], float(s[2]) + (room.t * 0.25 if spin else 0.0), float(s[3]), v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), float(s[5]), s[4])
	for l in loaders:
		var a: Vector2 = l.a
		if not room.visible_at(a, 260.0):
			continue
		var far := (l.b as Vector2).distance_to(a)
		var u := fmod(room.t * LOADER / far + float(l.o), 2.0)
		var back := u > 1.0
		var p := a.lerp(l.b, smoothstep(0.08, 0.92, 2.0 - u if back else u))
		v.put("vx_int_loader_bot", p, PI if back else 0.0, 1.0, room.tint(room.HALL_SLOT), room.WALK_Z, p.y)
		if not back:
			v.put("vx_int_crate_1x1", p + Vector2(20, 0), 0.0, 0.8, room.tint(room.HALL_SLOT), room.WALK_Z + 12.0, p.y + 1.0)
