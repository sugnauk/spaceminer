extends RefCounted
## The outposts' armour hall and food hall, the second pair of flagship
## stores. flagship.gd plans the ground, calls the two static layouts here
## (tiles from a store's north-west corner, matching the floors in the kit)
## and makes one instance of this for everything that moves:
##
##   * suits  suits of every kind on lit stands round a giant one whose plates
##            part from its frame and close again; a helmet gallery and a
##            fitting bay in the west wing; the plate shop in the east wing,
##            where a press, a ram and a welding arm are at work;
##   * food   an open fire under a copper hood, ringed by a belt that carries
##            the region's dishes past the people sat round it; along the back
##            a bar, a noodle kitchen and a cafe, each with its own menu; shared
##            tables, a bar lounge and a garden.
##
## Models: art/voxel/pipeline/flagship_halls.py (vx_fs_*).

const Items := preload("res://src/stations/shop_items.gd")
const Signs := preload("res://src/stations/shop_signs.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")

const T := 24.0
const V := 1.5
const SUITS := Vector2i(32, 19)
const FOOD := Vector2i(34, 19)
const SUITS_SLOT := 53                   # livery slots free at an outpost
const FOOD_SLOT := 50                    # the food shops' own, in the hall's green
const SUITS_COL := "#2f6690"
const FOOD_COL := "#2e6b52"

# ---- the armour hall, in tiles
const TITAN := Vector2(16.0, 10.8)
const TITAN_K := 1.35
const SETS := [Vector2(9.4, 7.4), Vector2(22.6, 7.4), Vector2(8.8, 10.6), Vector2(23.2, 10.6), Vector2(9.4, 13.8), Vector2(22.6, 13.8), Vector2(12.2, 16.2), Vector2(19.8, 16.2)]
const BUSTS := [Vector2(1.6, 4.4), Vector2(5.6, 4.4), Vector2(1.6, 6.2), Vector2(3.6, 5.4), Vector2(5.6, 6.2), Vector2(2.5, 7.8), Vector2(4.7, 7.8)]
const PACKS := [Vector2(8.6, 3.4), Vector2(10.4, 3.4), Vector2(21.6, 3.4), Vector2(23.4, 3.4)]
const SCAN := Vector2(3.6, 13.6)
const PRESS := Vector2(29.8, 3.2)
const RAM := Vector2(28.5, 9.1)
const WELD := Vector2(29.4, 16.2)
# ---- the food hall
const FIRE := Vector2(17.0, 9.6)
const BELT := Vector2(86.0, 52.0)        # its outer half-size, voxels
const TRACK := 10.5                      # the plates run this far in from it
const DISHES := 16
const COUNTERS := {"bar": 6.4, "noodles": 17.0, "cafe": 27.6}      # along the back: menu -> x
const GRILL := [Vector2(11.3, 12.4), Vector2(13.0, 13.7), Vector2(21.0, 13.7)]
const TABLES := [Vector2(10.8, 15.9), Vector2(23.2, 15.9)]
const SEATS := [0.35, 0.8, 2.2, 2.75, 3.6, 4.3, 5.1, 5.85]          # places round the belt, as angles
const CAFE := [Vector2(31.0, 12.9), Vector2(28.0, 13.6), Vector2(30.6, 16.7)]
const LOUNGE := [Vector2(3.0, 11.0), Vector2(6.4, 14.0)]

static func fs():
	return load("res://src/planets/flagship.gd")

# =================================================================== the map

static func suits(m: Dictionary, s: Dictionary):
	var F = fs()
	var o: Vector2i = s.o
	var r: Rect2 = s.r
	var sl := SUITS_SLOT
	F._dais(m, Rect2i(o + Vector2i(7, 0), Vector2i(18, 5)))
	for x in [0.0, 28.0]:
		F._bays(m, o, x, ["plain"], sl)
	F._bays(m, o, 2.0, ["plates", "plates"], sl)
	F._bays(m, o, 22.0, ["plates", "plates"], sl)
	F._put(m, "vx_fs_wall_sign", F._p(o, Vector2(16, 0.3)), Vector2(288, 14), sl)
	for x in [0.2, 31.8]:
		F._run(m, o, "vx_fs_side", x, 0.6, 2, sl)
		F._run(m, o, "vx_fs_side_low", x, 8.6, 2, sl)
		F._run(m, o, "vx_fs_side_low", x, 14.8, 1, sl)
	for x in [7.0, 25.0]:
		F._run(m, o, "vx_fs_glass", x, 0.8, 1, sl)
		F._run(m, o, "vx_fs_glass", x, 5.0, 1, sl)
	for x in [2.3, 6.8, 10.4, 21.6, 25.2, 29.7]:
		F._put(m, "vx_fs_window_suits", F._p(o, Vector2(x, 18.7)), Vector2(108, 18), sl)
	for x in [13.1, 18.9]:
		F._put(m, "vx_fs_pylon", F._p(o, Vector2(x, 18.9)), Vector2(22, 18), sl)
		m.lamps.append(F._p(o, Vector2(x, 19.8)))
	# the counter on the stage, helmets and packs either side
	var till: Vector2 = F._p(o, Vector2(16, 2.7))
	F._put(m, "vx_sh_counter", till, Vector2(51, 18), sl)
	F._put(m, "vx_sh_counter_lid", till, Vector2.ZERO, sl)
	m.props[-1].append(till.y + 0.4)
	for x in [12.6, 19.4]:
		F._put(m, "vx_sh_helmet_wall", F._p(o, Vector2(x, 1.1)), Vector2(48, 12), sl)
	m.kiosks.append({"kind": "sf_shop", "zone": "armour", "p": till, "label": "Armour hall · suits, packs, every piece", "model": "vx_sh_counter", "store": true,
		"room": Rect2(r.position + Vector2(7, 0) * T, Vector2(25, 19) * T)})
	for i in range(PACKS.size()):
		F._stand(m, "armour", i, F._p(o, PACKS[i]), "pack")
	for i in range(SETS.size()):
		F._stand(m, "armour", i, F._p(o, SETS[i]), "suitset")
	var c: Vector2 = F._p(o, TITAN)
	F._put(m, "vx_fs_plinth", c, Vector2(128, 78), sl)
	m.lamps.append(c + Vector2(0, 40))
	# the helmet gallery
	for x in [1.9, 5.3]:
		F._put(m, "vx_sh_helmet_wall", F._p(o, Vector2(x, 1.05)), Vector2(48, 12), sl)
	var hk: Vector2 = F._p(o, Vector2(3.6, 3.0))
	F._put(m, "vx_int_kiosk_brand", hk, Vector2(16, 10), sl)
	m.kiosks.append({"kind": "sf_shop", "zone": "helmets", "p": hk, "label": "Helmet gallery · helmets and visors", "model": "vx_int_kiosk_brand", "store": true,
		"room": Rect2(r.position, Vector2(7, 19) * T)})
	for i in range(BUSTS.size()):
		F._stand(m, "helmets", i, F._p(o, BUSTS[i]), "helmet")
	m.lamps.append(F._p(o, Vector2(3.6, 6.0)))
	# the fitting bay
	F._put(m, "vx_fs_mirror", F._p(o, Vector2(3.6, 10.9)), Vector2(80, 14), sl)
	F._put(m, "vx_fs_scan", F._p(o, SCAN), Vector2(78, 50), sl)
	m.props[-1].append(F._p(o, SCAN).y - 20.0)
	m.lamps.append(F._p(o, SCAN) + Vector2(0, 34))
	F._put(m, "vx_decor_sofa", F._p(o, Vector2(3.6, 17.0)), Vector2(44, 16), sl)
	# the plate shop
	F._put(m, "vx_fs_platerack", F._p(o, Vector2(26.9, 1.4)), Vector2(72, 24), sl)
	F._put(m, "vx_fs_press", F._p(o, PRESS), Vector2(72, 34), sl)
	F._put(m, "vx_fs_ram", F._p(o, RAM), Vector2(86, 30), sl)
	F._put(m, "vx_fs_fitbench", F._p(o, Vector2(28.7, 12.6)), Vector2(90, 26), sl)
	F._put(m, "vx_sh_mannequin", F._p(o, WELD), Vector2(20, 14), sl)
	F._wall(m, F._p(o, WELD).x - 66.0, F._p(o, WELD).y - 10.0, 40.0, 20.0)
	F._put(m, "vx_fs_plates", F._p(o, Vector2(30.9, 14.6)), Vector2(50, 30), sl)
	for q in [Vector2(29.6, 5.0), Vector2(28.6, 14.4)]:
		m.lamps.append(F._p(o, q))
	for q in [Vector2(11.0, 17.9), Vector2(21.0, 17.9)]:
		F._put(m, "vx_int_planter_big", F._p(o, q), Vector2(28, 14))
	m.staff = m.get("staff", []) + [{"p": till + Vector2(-9, -18), "zone": "armour"}, {"p": F._p(o, Vector2(4.6, 2.6)), "zone": "helmets"},
		{"p": F._p(o, Vector2(27.6, 4.6)), "zone": "armour", "smith": true, "face": -0.2}, {"p": F._p(o, Vector2(26.7, 14.0)), "zone": "armour", "smith": true, "face": -PI * 0.5},
		{"p": F._p(o, Vector2(11.2, 10.8)), "zone": "armour", "face": 0.3}]
	m.sitters = m.get("sitters", []) + [{"p": F._p(o, SCAN) + Vector2(0, 2), "face": PI * 0.5, "stand": true, "z": 3.5 * V}, {"p": F._p(o, Vector2(3.0, 17.0)) + Vector2(0, 3), "face": PI * 0.5}]
	F._folk(m, Rect2(F._p(o, Vector2(12.6, 14.0)), Vector2(6.8, 1.4) * T), 2)
	F._folk(m, Rect2(F._p(o, Vector2(1.2, 8.2)), Vector2(5.0, 1.0) * T), 1)

static func food(m: Dictionary, s: Dictionary):
	var F = fs()
	var o: Vector2i = s.o
	var r: Rect2 = s.r
	var sl := FOOD_SLOT
	for i in range(9):
		F._put(m, "vx_fs_wall_food" + ("_v2" if i % 2 == 1 else ""), F._p(o, Vector2(minf(2.0 + 4.0 * i, 32.0), 0.3 if i < 8 else 0.25)), Vector2(96, 14), sl)
	for x in [0.2, 33.8]:            # low side walls, a way through beside the fire
		F._run(m, o, "vx_fs_side_wood", x, 0.6, 2, sl)
		F._run(m, o, "vx_fs_side_wood", x, 11.0, 2, sl)
	for x in [2.0, 6.0, 10.0, 24.0, 28.0, 32.0]:
		F._put(m, "vx_fs_planter", F._p(o, Vector2(x, 18.8)), Vector2(96, 14), sl)
	for x in [4.7, 12.7, 21.3, 29.3]:
		F._put(m, "vx_fs_lantern", F._p(o, Vector2(x, 18.75)), Vector2(14, 14), sl)
		m.lamps.append(F._p(o, Vector2(x, 19.3)))
	for x in [8.7, 17.0, 25.3]:
		F._hang(m, "vx_fs_string", F._p(o, Vector2(x, 18.75)), F._p(o, Vector2(x, 18.75)).y + 0.5, 33.0 * V)
	# along the back: bar, noodles, cafe, a till at each
	var wide := {"bar": Rect2(0, 0, 11, 6.2), "noodles": Rect2(11, 0, 12, 5.8), "cafe": Rect2(23, 0, 11, 6.2)}
	for zone in COUNTERS:
		var x := float(COUNTERS[zone])
		F._put(m, "vx_sh_kitchen_" + str(zone), F._p(o, Vector2(x, 0.95)), Vector2(114, 14), sl)
		var c: Vector2 = F._p(o, Vector2(x, 3.0))
		F._put(m, "vx_sh_deli", c, Vector2(112, 20), sl)
		F._put(m, "vx_sh_deli_lid", c, Vector2.ZERO, sl)
		m.props[-1].append(c.y + 0.4)
		for i in range(3):
			F._stand(m, zone, i, c + Vector2(float([-26.0, -11.0, 4.0][i]) * V, 0), "food", "deli")
		var z: Dictionary = Items.ZONES[Items.zone_index(zone)]
		m.kiosks.append({"kind": "sf_shop", "zone": zone, "p": c, "label": str(z.name).capitalize() + " · " + str(z.sub), "model": "vx_sh_deli", "store": true,
			"room": Rect2(r.position + wide[zone].position * T, wide[zone].size * T)})
		m.staff = m.get("staff", []) + [{"p": F._p(o, Vector2(x + 0.7, 2.1)), "zone": zone}]
		m.lamps.append(F._p(o, Vector2(x, 3.9)))
	F._put(m, "vx_fs_casks", F._p(o, Vector2(1.9, 1.3)), Vector2(84, 28), sl)
	F._put(m, "vx_fs_still", F._p(o, Vector2(11.0, 1.4)), Vector2(88, 30), sl)
	F._put(m, "vx_fs_larder", F._p(o, Vector2(22.2, 1.2)), Vector2(74, 22), sl)
	F._put(m, "vx_fs_oven", F._p(o, Vector2(32.1, 1.6)), Vector2(66, 40), sl)
	m.lamps.append(F._p(o, Vector2(32.1, 3.4)))
	F._put(m, "vx_fs_produce", F._p(o, Vector2(23.4, 3.5)), Vector2(62, 26), sl)
	# the fire and the belt round it
	var c0: Vector2 = F._p(o, FIRE)
	var full := BELT * V * 2.0
	for b in [Vector2(0.98, 0.36), Vector2(0.86, 0.6), Vector2(0.64, 0.82), Vector2(0.36, 1.0)]:
		F._wall(m, c0.x - full.x * b.x * 0.5, c0.y - full.y * b.y * 0.5, full.x * b.x, full.y * b.y)
	var gz: Dictionary = Items.ZONES[Items.zone_index("grill")]
	m.kiosks.append({"kind": "sf_shop", "zone": "grill", "p": c0 + Vector2(0, BELT.y * V - 3.0), "label": str(gz.name).capitalize() + " · " + str(gz.sub), "model": "vx_fs_belt_s", "store": true,
		"room": Rect2(r.position + Vector2(9, 6.2) * T, Vector2(16, 12.8) * T)})
	for i in range(GRILL.size()):
		F._stand(m, "grill", i, F._p(o, GRILL[i]), "food", "food")
	m.staff += [{"p": c0 + Vector2(-80, 4), "zone": "grill", "face": 0.2}, {"p": c0 + Vector2(80, 0), "zone": "grill", "face": PI}]
	m.lamps.append(c0 + Vector2(0, 100))
	var sit: Array = []
	for i in range(SEATS.size()):
		var a := float(SEATS[i])
		var p := c0 + Vector2(cos(a), sin(a)) * (BELT + Vector2(8, 8)) * V
		F._put(m, "vx_fs_stool", p, Vector2(12, 10), sl)
		if i % 4 != 3:
			sit.append({"p": p, "face": (c0 - p).angle()})
	# shared tables, a bench down each side
	for i in range(TABLES.size()):
		var tp: Vector2 = F._p(o, TABLES[i])
		F._put(m, "vx_fs_table", tp, Vector2(142, 24), sl)
		for sd in [-1.0, 1.0]:
			var bp := tp + Vector2(0, sd * 20.0)
			F._put(m, "vx_fs_tbench", bp, Vector2(136, 8), sl)
			for x in ([-44.0, 22.0] if (sd > 0.0) == (i == 0) else [-12.0, 50.0]):
				sit.append({"p": bp + Vector2(x, 0), "face": -sd * PI * 0.5})
	# the bar's lounge
	for q in LOUNGE:
		F._put(m, "vx_decor_table_round", F._p(o, q), Vector2(18, 14))
		F._put(m, "vx_decor_sofa", F._p(o, q + Vector2(0, -1.5)), Vector2(44, 16), sl)
		sit.append({"p": F._p(o, q + Vector2(-0.5, -1.5)) + Vector2(0, 3), "face": PI * 0.5})
		F._put(m, "vx_fs_stool", F._p(o, q + Vector2(1.2, 0.3)), Vector2(12, 10), sl)
	for q in [Vector2(2.4, 6.7), Vector2(6.2, 7.1), Vector2(9.0, 5.8)]:
		F._put(m, "vx_decor_table_bar", F._p(o, q), Vector2(18, 14))
	F._put(m, "vx_int_planter_big", F._p(o, Vector2(1.2, 13.6)), Vector2(28, 14))
	m.lamps.append(F._p(o, Vector2(4.6, 13.0)))
	# the cafe's garden
	F._put(m, "vx_decor_tree_big", F._p(o, Vector2(32.2, 6.9)), Vector2(20, 16))
	F._put(m, "vx_decor_tree_small", F._p(o, Vector2(26.3, 11.0)), Vector2(14, 12))
	F._put(m, "vx_fs_herbs", F._p(o, Vector2(27.2, 6.9)), Vector2(76, 24), sl)
	for i in range(CAFE.size()):
		F._put(m, "vx_decor_table_round", F._p(o, CAFE[i]), Vector2(18, 14))
		for sd in [-1.0, 1.0]:
			var p2: Vector2 = F._p(o, CAFE[i] + Vector2(sd * 1.05, 0.05))
			F._put(m, "vx_fs_stool", p2, Vector2(12, 10), sl)
			if i == 0 or sd < 0.0:
				sit.append({"p": p2, "face": 0.0 if sd < 0.0 else PI})
	m.lamps.append(F._p(o, Vector2(29.4, 11.4)))
	m.sitters = m.get("sitters", []) + sit
	F._folk(m, Rect2(F._p(o, Vector2(2.0, 4.6)), Vector2(8.0, 1.2) * T), 2)
	F._folk(m, Rect2(F._p(o, Vector2(14.6, 14.6)), Vector2(4.8, 2.4) * T), 1)
	F._folk(m, Rect2(F._p(o, Vector2(24.6, 4.8)), Vector2(6.0, 1.2) * T), 1)

# ============================================================= what is on show

## Whole suits for the armour hall's stands: every category in turn, different
## ones at each outpost, none that are only won or made. region: its own set
## stands in for the one of its category.
static func sets_for(si: int, n: int, region := "") -> Array:
	var cats: Array = Suits.CATS.keys()
	var out: Array = []
	for i in range(n * 3):
		var of: Array = Suits.sets_in(cats[i % cats.size()]).filter(func(k): return Bosses.sold(k))
		var k := str(of[posmod(si + i / cats.size() * 2, of.size())])
		if not out.has(k) and out.size() < n:
			out.append(k)
	var own := Bosses.local_set(region)
	for i in range(out.size()):
		if own != "" and Suits.cat_of(out[i]) == Suits.cat_of(own):
			out[i] = own
			break
	return out

static func pick(si: int, what: String, region := "") -> Array:
	match what:
		"suitset":
			return sets_for(si, SETS.size(), region).map(func(k): return {"kind": "suitset", "key": k})
		"pack":
			return range(PACKS.size()).map(func(i): return {"kind": "pack", "key": str(Suits.PACK_ORDER[posmod(si * 3 + i * 4, Suits.PACK_ORDER.size())])})
		"helmet":
			var on: Array = sets_for(si, SETS.size(), region)           # not the ones the suits next door wear
			var rest: Array = Suits.SET_ORDER.filter(func(k): return not on.has(k) and Bosses.sold(k))
			return range(mini(BUSTS.size(), rest.size())).map(func(i): return {"kind": "helmet", "key": str(rest[posmod(si * 5 + i * rest.size() / BUSTS.size(), rest.size())])})
	return []

# =================================================================== the scene

var sc                                   # surface.gd
var st                                   # flagship.gd's instance
var hall := {}
var kitchen := {}
var sitters: Array = []
var dishes: Array = []
var hot := ""                            # the suit being welded

func _init(store):
	st = store
	sc = store.sc
	for s in sc.map.stores:
		if str(s.kind) == "suits":
			hall = s
		elif str(s.kind) == "food":
			kitchen = s

func setup():
	sitters = (sc.map.get("sitters", []) as Array).duplicate(true)
	for i in range(sitters.size()):
		sitters[i]["folk"] = Folk.make("dockhand" if i % 3 == 0 else "town", int(sitters[i].p.x * 3.0 + sitters[i].p.y))
	var F = fs()
	if not hall.is_empty():
		sc.vox.set_tint(SUITS_SLOT, Color(SUITS_COL))
		st._sign(Signs.model("IRONHIDE"), F._p(hall.o, Vector2(16, 0.8)), 24.0 * V, 1.7)
		st._sign(Signs.model("HALO HELMS"), F._p(hall.o, Vector2(3.6, 0.8)), 42.0 * V, 1.0)
		st._mat(Signs.model("IRONHIDE"), F._p(hall.o, Vector2(16, 20.0)))
		var cut: Array = Suits.sets_in("battle").filter(func(k): return Bosses.sold(k))
		hot = str(cut[posmod(int(sc.site.get("si", 0)) + 1, cut.size())])
	if not kitchen.is_empty():
		sc.vox.set_tint(FOOD_SLOT, Color(FOOD_COL))
		for zone in COUNTERS:
			st._sign(Signs.model(str(Items.ZONES[Items.zone_index(zone)].name)), F._p(kitchen.o, Vector2(float(COUNTERS[zone]), 0.8)), 40.0 * V, 1.15)
		st._mat(Signs.model("GRAV-GRILL"), F._p(kitchen.o, Vector2(17, 13.9)))
		var it = Items.new(st.g)
		for zone in ["noodles", "grill", "cafe"]:
			dishes.append_array(Items.menu(zone, it.region()))

func _tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func draw_floors(v):
	for q in [[hall, "vx_fs_floor_suits", SUITS_SLOT], [kitchen, "vx_fs_floor_food", FOOD_SLOT]]:
		if (q[0] as Dictionary).is_empty():
			continue
		var r: Rect2 = q[0].r
		if sc.view_rect.grow(120.0).intersects(r):
			v.put(q[1], r.get_center(), 0.0, 1.0, _tint(q[2]), sc.ground_lift(r.position + Vector2(20, r.size.y - 20)) - st.FLOOR_CH * V, r.position.y - 40.0)

func shade():
	for k in sitters:
		if sc.visible_at(k.p, 30.0):
			sc._shadow(k.p, 10.0)

func draw(v):
	var t: float = sc.t
	for k in sitters:
		if sc.visible_at(k.p, 30.0):
			var up := bool(k.get("stand", false))
			Folk.draw(v, k.folk, k.p, float(k.face), sc.ground_lift(k.p) + float(k.get("z", 0.0)), k.p.y + 1.0, 0.0, false, "" if up else Folk.doing(k.folk, "sit", t), "" if up else "sit", Folk.glance(k.folk, t))
	if not hall.is_empty() and sc.view_rect.grow(160.0).intersects(hall.r):
		_draw_hall(v, t)
	if not kitchen.is_empty() and sc.view_rect.grow(160.0).intersects(kitchen.r):
		_draw_food(v, t)

func _at(s: Dictionary, q: Vector2) -> Vector2:
	return Vector2(s.o) * T + q * T

func _draw_hall(v, t: float):
	var tn := _tint(SUITS_SLOT)
	# the giant suit: it opens, stands open a while, closes with a clap of light
	var c := _at(hall, TITAN)
	var gl: float = sc.ground_lift(c) + 12.0 * V
	var u := fposmod(t / 14.0, 1.0)
	var open := smoothstep(0.32, 0.5, u) * (1.0 - smoothstep(0.86, 0.93, u))
	var hum := open * 0.6 * sin(t * 1.7)
	var ord := c.y + 30.0
	var u1 := V * TITAN_K
	v.put("vx_fs_titan", c, 0.0, TITAN_K, tn, gl, ord)
	for s in [-1.0, 1.0]:
		v.put("vx_fs_titan_greave", c + Vector2(s * (6.6 + 8.0 * open) * u1, 2.0), 0.0, TITAN_K, tn, gl + (2.5 + 1.5 * open + hum) * u1, ord + 0.1)
		v.put("vx_fs_titan_chest_" + ("l" if s < 0.0 else "r"), c + Vector2(s * 11.0 * open * u1, 2.0 * open * u1), 0.0, TITAN_K, tn, gl + (25.0 + hum) * u1, ord + 0.3)
		v.put("vx_fs_titan_pad", c + Vector2(s * (12.6 + 12.0 * open) * u1, 0), 0.0, TITAN_K, tn, gl + (43.0 + 6.0 * open - hum) * u1, ord + 0.4)
	v.put("vx_fs_titan_helm", c, 0.0, TITAN_K, tn, gl + (49.0 + 11.0 * open + hum) * u1, ord + 0.5)
	v.add_light(c + Vector2(0, 34), gl + 60.0, 130.0, Color(0.5, 0.9, 1.0).lerp(Color(1.0, 0.86, 0.62), 1.0 - open), 0.8)
	# the ring of light over whoever stands in the bay
	var p := _at(hall, SCAN)
	if sc.visible_at(p, 80.0):
		var h := 5.0 + 32.0 * (0.5 - 0.5 * cos(t * 0.9))
		var gz: float = sc.ground_lift(p)
		v.put("vx_fs_scan_ring", p, 0.0, 1.0, tn, gz + h * V, p.y + (16.0 if h < 24.0 else 14.0))
		v.add_light(p + Vector2(0, 10), gz + h * V, 70.0, Color(0.35, 0.9, 1.0), 0.9)
	# the press comes down, and the sheet flares
	p = _at(hall, PRESS)
	if sc.visible_at(p, 100.0):
		var gz2: float = sc.ground_lift(p)
		var b := fposmod(t * 0.28, 1.0)
		var down := smoothstep(0.35, 0.45, b) * (1.0 - smoothstep(0.55, 0.95, b))
		v.put("vx_fs_press_head", p, 0.0, 1.0, tn, gz2 + (27.0 - 14.0 * down) * V, p.y + 3.0)
		v.add_light(p + Vector2(0, 26), gz2 + 26.0, 110.0, Color(1.0, 0.5, 0.18), 0.8 + 1.2 * down)
		if b > 0.44 and b < 0.62:
			for s in [-1.0, 1.0]:
				Energy.flash(v, p + Vector2(s * 16.0, 12.0), PI * 0.5 - s * 0.9, (b - 0.44) / 0.18, 0.32, Energy.NONE, gz2 + 20.0, p.y + 20.0)
		if b > 0.5:
			Energy.puff(v, p + Vector2(-14.0, -4.0), (b - 0.5) * 2.0, 0.7, Energy.NONE, gz2 + 50.0 + 50.0 * (b - 0.5), p.y + 21.0)
	# the ram draws back slowly and hits
	p = _at(hall, RAM)
	if sc.visible_at(p, 90.0):
		var gz3: float = sc.ground_lift(p)
		var b2 := fposmod(t * 0.4, 1.0)
		var x := lerpf(-1.0, -13.0, smoothstep(0.1, 0.8, b2)) if b2 < 0.93 else lerpf(-13.0, -1.0, (b2 - 0.93) / 0.07)
		v.put("vx_fs_ram_head", p + Vector2((x - 5.0) * V, 0), 0.0, 1.0, tn, gz3 + 13.0 * V, p.y + 2.0)
		if b2 < 0.14:
			var hit := p + Vector2(7.0 * V, 2.0)
			Energy.flash(v, hit, PI, b2 / 0.14, 0.7, Energy.NONE, gz3 + 19.0 * V, p.y + 20.0)
			v.add_light(hit, gz3 + 30.0, 90.0, Color(1.0, 0.8, 0.4), 1.6 * (1.0 - b2 / 0.14))
	# a suit on the stand, and the arm that welds it
	p = _at(hall, WELD)
	if sc.visible_at(p, 90.0):
		var gz4: float = sc.ground_lift(p)
		v.begin_group()
		v.put("vx_chr_legs_%s_idle" % hot, p, PI * 0.5, 1.0, Color(61.0 / 255.0, 0, 0, 1), gz4 + 3.0 * V, p.y + 0.1)
		Suits.put_torso(v, hot, p, PI * 0.5, Color(61.0 / 255.0, 0, 0, 1), gz4 + 3.0 * V, p.y + 0.11)
		preload("res://src/onfoot/personal.gd").put_arms(v, hot, "idle", p, PI * 0.5, Color(61.0 / 255.0, 0, 0, 1), gz4 + 3.0 * V, p.y + 0.112)
		v.end_group()
		var w := p + Vector2(-35.0, 0)
		var sway := 0.12 * sin(t * 0.7)
		v.put("vx_fs_welder" + ("" if int(t * 0.4) % 2 == 0 else "_v2"), w, sway, 1.3, tn, gz4, p.y + 1.0)
		if fposmod(t * 0.23, 1.0) < 0.6:
			var tip := w + Vector2(27.0, 0).rotated(sway)
			var j := fposmod(t * 9.0, 1.0)
			Energy.flash(v, tip, float(int(t * 9.0) * 2), j, 0.35, v.energy(Color(0.55, 0.8, 1.0)), gz4 + 36.0, p.y + 2.0)
			v.add_light(tip, gz4 + 40.0, 80.0, Color(0.5, 0.75, 1.0), 1.0 * (0.6 + 0.4 * sin(t * 61.0)))

func _draw_food(v, t: float):
	var tn := _tint(FOOD_SLOT)
	var c := _at(kitchen, FIRE)
	var gl: float = sc.ground_lift(c)
	v.put("vx_fs_belt_n", c, 0.0, 1.0, tn, gl, c.y - BELT.y * V + 1.0)
	v.put("vx_fs_hearth", c, 0.0, 1.0, tn, gl, c.y + 15.0)
	v.put("vx_fs_belt_s", c, 0.0, 1.0, tn, gl, c.y + 24.0)
	# plates going round
	var run := (BELT - Vector2(TRACK, TRACK)) * V
	for i in range(DISHES):
		var a := TAU * (float(i) / DISHES + t * 0.012)
		var p := c + Vector2(cos(a), sin(a)) * run
		var ord := p.y if p.y < c.y else maxf(p.y, c.y + 24.1)
		v.put("vx_fs_dish", p, 0.0, 1.0, tn, gl + 10.0 * V, ord)
		if i % 5 != 4 and not dishes.is_empty():
			v.put("vx_int_food_" + str(dishes[(i * 5) % dishes.size()]), p, a * 0.5, 0.9, tn, gl + 11.0 * V, ord + 0.05)
	# the fire: tongues of flame, embers going up, smoke out of the flue
	var fl := 0.85 + 0.12 * sin(t * 9.0) + 0.08 * sin(t * 23.0)
	for i in range(5):
		var q := c + Vector2(-34.0 + 11.0 * i, 6.0 * sin(i * 2.1))
		Blasts.flame(v, q, t + i * 0.37, 0.5 + 0.08 * sin(t * 7.0 + i * 1.9), i * 1.3, gl + 8.0 * V, c.y + 15.5 + 0.1 * i)
	v.add_light(c + Vector2(-12, 34), gl + 34.0, 210.0, Color(1.0, 0.52, 0.18), 1.5 * fl)
	v.add_light(c + Vector2(0, -50), gl + 40.0, 130.0, Color(1.0, 0.55, 0.22), 0.9 * fl)
	# the spit, turning
	v.put_limb("vx_fs_spit", Vector3(c.x - 13.5 * V, c.y, gl + 28.0 * V), Basis(Vector3(1, 0, 0), t * 0.9), Vector3(0, 0, 6), 1.0, 0.0, c.y + 17.0)
	v.put("vx_fs_hood", c + Vector2(0, -6), 0.0, 1.0, tn, gl + 52.0 * V, c.y + 18.0)
	for i in range(3):
		var u := fposmod(t * 0.22 + i / 3.0, 1.0)
		Energy.puff(v, c + Vector2(10.0 * u, -6.0), 0.45 + 0.55 * u, 0.3 + 0.4 * u, Energy.NONE, gl + 94.0 * V + 46.0 * u, c.y + 18.5)
	# one more of the staple in each counter's last bay
	for zone in COUNTERS:
		var p3 := _at(kitchen, Vector2(float(COUNTERS[zone]), 3.0)) + Vector2(19.0 * V, 0)
		v.put("vx_int_food_" + str(Items.STAPLE[zone]), p3, -PI * 0.5, 1.25, tn, sc.ground_lift(p3) + 7.0 * V, p3.y + 0.2)
	# steam from the noodle pots, the coffee machine and the still
	for q in [[Vector2(16.0, 1.0), 19.0], [Vector2(18.0, 1.0), 19.0], [Vector2(27.6, 1.0), 22.0], [Vector2(9.9, 1.4), 46.0]]:
		var p2 := _at(kitchen, q[0])
		var u2 := fposmod(t * 0.4 + p2.x * 0.13, 1.0)
		Energy.puff(v, p2 + Vector2(5.0 * sin(u2 * 4.0), 0), 0.45 + 0.55 * u2, 0.2 + 0.2 * u2, Energy.NONE, sc.ground_lift(p2) + (float(q[1]) + 16.0 * u2) * V, p2.y + 12.0)
	var ov := _at(kitchen, Vector2(32.1, 2.9))
	v.add_light(ov, sc.ground_lift(ov) + 24.0, 80.0, Color(1.0, 0.48, 0.16), 1.2 * fl)
