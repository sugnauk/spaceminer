extends RefCounted
## The big stores of a great station (tube_deck.gd, where the plan has
## "stores"): halls you walk into, several times a shop's size, each round
## something that moves.
##
##   * guns    a rifle as long as a car comes apart over its plinth and goes
##             together again; the house's guns ride past on a rail along the
##             back wall; a firing line with targets of light in the west wing,
##             the engraver's room in the east one;
##   * armour  eight suits ride round a track (it waits while you look at one)
##             and in the middle two arms put a suit together piece by piece;
##             packs, capes and a fitting bay in the west wing, plating bath
##             and cutting table in the east one.
##
## What is for sale is ordinary exchange.gd displays, so prices, the shop card
## and the terminal work as in a small shop. Places are in tiles from a
## store's north-west corner and match the floors painted in the kit.
## Models: art/voxel/pipeline/station_stores.py (vx_ss_*); the outposts' own
## big stores are planets/flagship.gd.

const Items := preload("res://src/stations/shop_items.gd")
const Showroom := preload("res://src/stations/showroom.gd")
const Halls := preload("res://src/planets/flagship_halls.gd")
const Flagship := preload("res://src/planets/flagship.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Energy := preload("res://src/art/energy.gd")
const Limbs := preload("res://src/art/limbs.gd")

const V := 1.5
const T := 24.0
const FLOOR_CH := 6.0                    # voxels of a floor under its paving
const SLOTS := {"guns": 40, "armour": 41}      # livery slots nothing else uses in a station
const ARMOUR_COL := "#2f6690"
const STAGES := {"guns": Rect2(0, 0, 28, 4.6), "armour": Rect2(6.6, 0, 18.8, 4.4)}      # as painted

# ---- the gun hall, in tiles
const RIFLE_AT := Vector2(14.0, 9.0)
const RIFLE_K := 0.8
const RIFLE_Z := 27.0                    # how high it floats, voxels
## Each piece: [model, where it sits when the rifle is whole (along it, up),
## where it goes when it is apart, order]. Voxels, before RIFLE_K.
const RIFLE := [["stock", Vector2(-60, 1), Vector2(-20, 0), 0.0], ["bolt", Vector2(-13, 12), Vector2(-8, 25), 0.1], ["barrel", Vector2(43, 11), Vector2(26, 0), 0.2],
	["body", Vector2(-17, 0), Vector2(-4, 0), 0.3], ["guard", Vector2(26, 10), Vector2(8, -1), 0.4], ["mag", Vector2(-9, -9), Vector2(1, -13), 0.25], ["scope", Vector2(-17, 24), Vector2(6, 15), 0.5]]
const CASES := [Vector2(11.4, 12.4), Vector2(16.6, 12.4), Vector2(19.2, 11.8), Vector2(8.8, 11.8), Vector2(19.2, 14.8)]
const BENCH_AT := Vector2(7.6, 13.0)      # the attachments terminal
const MAGS := [Vector2(9.4, 3.4), Vector2(10.8, 3.4), Vector2(17.2, 3.4), Vector2(18.6, 3.4)]
const LANES := [1.5, 3.6, 5.7]
const RAIL_GAP := 40.0                   # wu between the guns on the wall
# ---- the armour hall
const TRACK_AT := Vector2(16.0, 10.9)
const TRACK_R := Vector2(100.0, 54.0)    # the belt's line, voxels
const ROUND := 100.0                     # seconds a lap
const SUITS := 8
const DECK := 6.0                        # a riding suit's feet, voxels
const PACKS := [Vector2(1.3, 6.6), Vector2(5.5, 6.6), Vector2(1.3, 8.4), Vector2(5.5, 8.4)]
const FIT := 20.0                        # seconds to put a suit together, show it and take it down
const HANG := {"legs": [-27.0, 0.0], "torso": [-9.0, 8.0], "arms": [9.0, 8.0], "helmet": [27.0, 24.0]}      # where each piece waits: along the bridge, how high it is worn
const SCAN := Vector2(3.4, 13.0)
const BATH := Vector2(28.8, 3.5)
const CUT := Vector2(28.8, 9.9)

var room
var g
var stills := {}                         # "store row" -> {rect, order, parts, bake, at}: fittings shown as pictures
var halls := {}                          # zone id -> Rect2, world
var house := "atlas"
var rail: Array = []                     # the guns riding along the wall
var parade: Array = []                   # displays on the track
var lap := 0.0                           # how far round it is, 0..1
var pace := 1.0
var way: PackedFloat32Array = []         # angle by how far round, evenly spaced
var sets: Array = []                     # suits the arms put together
var sitters: Array = []                  # {p, face, folk, stand, z}

func _init(r):
	room = r
	g = r.g
	room.vox.material.set_shader_parameter("livery_from", int(SLOTS.guns))

## Is this point in one of the halls? They bring their own light.
func has(at: Vector2) -> bool:
	return halls.values().any(func(r): return r.has_point(at))

static func stage(id: String, r: Rect2) -> Rect2:
	var s: Rect2 = STAGES[id]
	return Rect2(r.position + s.position * T, s.size * T)

func build(z: int):
	var id := str(Items.ZONES[z].id)
	halls[id] = room.shop_rect(z)
	if id == "guns":
		_guns(z)
	else:
		_armour(z)

func p(id: String, q: Vector2) -> Vector2:
	return (halls[id] as Rect2).position + q * T

func _put(id: String, nm: String, q: Vector2, solid := Vector2.ZERO, order = null) -> Vector2:
	var at := p(id, q)
	room.add_prop(nm, at, int(SLOTS[id]), 0.0, solid, -1.0, order)
	if nm.begins_with("vx_ss_") or nm.begins_with("vx_fs_"):
		_still(id, room.props[room.bf].pop_back())
	return at

## Fittings never change, so all that stand in one row are drawn once into a
## picture and shown from that, in among the people by the row they stand in.
func _still(id: String, pr: Array):
	var s = room.vox.sprite(pr[0])
	if s == null:
		return
	var vt := tan(deg_to_rad(room.VIEW_DEG))
	var k := float(s.get("fine", 1.0)) * V
	var size := Vector2(float(s.w), float(s.h)) * k
	var up := (float(s.get("depth", 32)) + float(s.get("base", 0))) * k + float(pr[4])
	var r := Rect2(pr[1] - size * 0.5 - Vector2(0, up * vt), size + Vector2(0, up * vt)).grow(4.0)
	var key := "%s %.2f" % [id, float(pr[5])]
	if not stills.has(key):
		stills[key] = {"rect": r, "order": float(pr[5]), "parts": [], "bake": null, "at": Vector2.ZERO}
	stills[key].rect = (stills[key].rect as Rect2).merge(r)
	stills[key].parts.append(pr)

func _draw_still(v, st: Dictionary):
	for pr in st.parts:
		v.put(pr[0], pr[1], pr[2], 1.0, room.tint(pr[3]), pr[4], pr[5])
	var r: Rect2 = st.rect
	var far := func(l: Vector2) -> float: return l.distance_squared_to(l.clamp(r.position, r.end))
	var ls: Array = room._near(2, r.grow(150.0), 0)
	ls.sort_custom(func(a, b): return far.call(a) < far.call(b))
	for i in range(mini(12, ls.size())):
		v.add_light(ls[i], room.floor_z(ls[i]) + 40.0, 180.0, room.lamp_col, room.lamp_k * room.lamp_share(ls[i]))

## Pictures for what is in view, and one a frame of what is about to be; those
## left behind are let go.
func _tend():
	if DisplayServer.get_name() == "headless" or room.baked_scale == Vector2.ZERO:
		return
	var see: Rect2 = room.view_rect
	var spare := 1
	for st in stills.values():
		if not see.grow(700.0).intersects(st.rect):
			if st.bake != null:
				st.bake.queue_free()
				st.bake = null
				st.at = Vector2.ZERO
			continue
		if st.at == room.baked_scale:
			continue
		if not see.grow(20.0).intersects(st.rect):
			if spare <= 0:
				continue
			spare -= 1
		if st.bake == null:
			var one: Dictionary = st
			st.bake = room.Voxel.Baked.new(room.vox, st.rect, func(v): _draw_still(v, one))
			st.bake.visible = false          # shown through put_picture
			room.world.add_child(st.bake)
		st.at = room.baked_scale
		st.bake.bake(room.world.scale, room.vox.view_tan)

func _draw_stills(v):
	for st in stills.values():
		if not room.view_rect.intersects(st.rect):
			continue
		if st.bake == null:
			_draw_still(v, st)
		else:
			v.put_picture(st.bake.vp.get_texture(), st.rect, Rect2(Vector2.ZERO, Vector2(st.bake.vp.size)), st.order, room.player.p.y < st.order)

func _bays(id: String, x0: float, names: Array):
	for i in range(names.size()):
		_put(id, "vx_ss_wall" + str(names[i]), Vector2(x0 + 2.0 + 4.0 * i, 0.3), Vector2(96, 14))

func _run(id: String, nm: String, x: float, y: float, n: int):
	for i in range(n):
		_put(id, "vx_ss_" + nm, Vector2(x, y + 2.0 + 4.0 * i), Vector2(8, 96))

## Lamps in tiles, and pools of light: [x, y, radius, colour].
func _light(id: String, qs: Array, pools: Array = []):
	for q in qs:
		room.lamp(p(id, q))
	for q in pools:
		room.glow(p(id, Vector2(q[0], q[1])), q[2], q[3])

func _keeper(z: int, id: String, q: Vector2, face := PI * 0.5, job := ""):
	var at := p(id, q)
	var k := {"p": at, "zone": z, "fl": room.zone_floor(z), "room": Rect2(at - Vector2(90, 70), Vector2(180, 140)), "face": face, "state": "idle", "st": 0.0, "inside": false, "z": room.floor_z(at)}
	if job != "":
		k["folk"] = Folk.make(job, int(at.x * 3.0 + at.y))
	room.keepers.append(k)
	room.solids.append(Rect2(at - Vector2(9, 5), Vector2(18, 10)))

func _browse(at: Vector2, face := -PI * 0.5):
	room.add_spot("browse", at, face, 0)

func _till(z: int, id: String, x: float):
	var till := _put(id, "vx_sh_counter", Vector2(x, 2.7), Vector2(51, 18))
	_put(id, "vx_sh_counter_lid", Vector2(x, 2.7), Vector2.ZERO, till.y + 0.4)
	_keeper(z, id, Vector2(x - 0.4, 1.95))
	var q := {"slots": [], "occ": [], "face": -PI * 0.5, "lane": 0, "zone": z}
	for k in range(3):
		q.slots.append(till + Vector2(20, 18.0 + 13.0 * k))
		q.occ.append(null)
	room.queues[0].append(q)
	return till

func _front(id: String, xs: Array, doors: Array, y: float):
	for x in xs:
		var at := _put(id, "vx_ss_window_" + ("guns" if id == "guns" else "suits"), Vector2(x, y), Vector2(108, 20))
		room.add_spot("watch", at + Vector2(-18, 24), -PI * 0.5, 0)
	for x in doors:
		_put(id, "vx_ss_column", Vector2(x, y + 0.1), Vector2(26, 22))
		_light(id, [Vector2(x, y + 1.1)], [[x, y + 0.9, 90.0, Color(1.0, 0.8, 0.5, 0.3)]])

# =============================================================== the gun hall

func _guns(z: int):
	var id := "guns"
	house = room.items.house()
	room.vox.set_tint(SLOTS[id], Color(str(Flagship.HOUSE_COL.get(house, "#3f7d4f"))))
	_bays(id, 0.0, ["_rail", "_rail", "_rail", "_rail", "_rail", "_rail", "_rail"])
	for x in [0.2, 27.8]:
		_run(id, "side", x, 0.6, 1)
		_run(id, "side_low", x, 4.6, 3)
	for x in [7.0, 21.0]:
		_run(id, "glass", x, 4.9, 2)
	_front(id, [2.35, 6.8, 9.2, 18.8, 21.2, 25.65], [11.4, 16.6], 16.6)
	_till(z, id, 14.0)
	var gd: Array = room.items.GunData.guns_of(house)
	for i in range(28):
		rail.append(str(gd[i % gd.size()]))
	var guns: Array = []
	var mags: Array = []
	for it in room.items.stock("guns"):
		if str(it.kind) == "gun":
			guns.append(it)
		elif str(it.kind) == "mag":
			mags.append(it)
		elif str(it.kind) == "gunbench":         # attachments (ui/gun_fit.gd)
			var tp := _put(id, "vx_int_terminal", BENCH_AT, Vector2(14, 8))
			room.add_display(tp + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
	for i in range(mini(guns.size(), CASES.size())):
		var at := _put(id, "vx_sh_case", CASES[i], Vector2(40, 20))
		_put(id, "vx_sh_case_lid", CASES[i], Vector2.ZERO, at.y + 0.4)
		room.add_display(at, guns[i], z, "case", Showroom.CASE_BED + 8.0, 0.0, false, Vector2.ZERO)
		_browse(at + Vector2(12, 18))
		_browse(at + Vector2(-14, -16), PI * 0.5)
	for i in range(mini(mags.size(), MAGS.size())):
		room.add_display(p(id, MAGS[i]), mags[i], z, "ammo", 0.0, 0.0, false, Vector2(14, 8))
	# the rifle
	var c := _put(id, "vx_ss_plinth", RIFLE_AT)
	for b in [Vector2(222, 40), Vector2(206, 62), Vector2(180, 80)]:
		room.solids.append(Rect2(c - b * 0.5, b))
	for s in [-1.0, 1.0]:
		_light(id, [RIFLE_AT + Vector2(s * 3.4, 1.4)])
		for k in [1.4, 3.6]:
			room.add_spot("watch", c + Vector2(s * k * T, 54), -PI * 0.5 - s * 0.2, 0)
	_light(id, [Vector2(10.6, 3.6), Vector2(17.4, 3.6), Vector2(3, 3.6), Vector2(24, 3.8), Vector2(14, 14.6)],
		[[14, 9.4, 230.0, Color(1.0, 0.82, 0.55, 0.12)], [14, 2.8, 130.0, Color(1.0, 0.8, 0.5, 0.22)]])
	_put(id, "vx_ss_bench", Vector2(8.95, 14.8), Vector2(56, 40))
	for a in [0.3, 1.4, 2.6]:
		room.add_spot("sit", p(id, Vector2(8.95, 14.8)) + Vector2(cos(a) * 25.0, sin(a) * 18.0), a, 0)
	# stage ends
	_put(id, "vx_ss_stockrack", Vector2(25.6, 3.1), Vector2(70, 22))
	_put(id, "vx_ss_island", Vector2(22.0, 3.3), Vector2(86, 32))
	_put(id, "vx_ss_stockrack", Vector2(2.6, 3.1), Vector2(70, 22))
	_put(id, "vx_ss_island", Vector2(6.0, 3.3), Vector2(86, 32))
	# firing line
	_put(id, "vx_ss_line", Vector2(3.6, 12.6), Vector2(160, 20))
	for x in LANES:
		_put(id, "vx_ss_holo_pad", Vector2(x, 7.0))
		sitters.append({"p": p(id, Vector2(x + 0.1, 13.7)), "face": -PI * 0.5, "stand": true, "aim": true, "folk": Folk.armed(["guard", "dockhand", "town"][LANES.find(x)], int(x * 40.0)), "lane": LANES.find(x)})
		room.solids.append(Rect2(p(id, Vector2(x + 0.1, 13.7)) - Vector2(8, 5), Vector2(16, 10)))
	room.solids.append(Rect2(p(id, Vector2(0.4, 5.0)), Vector2(6.4, 7.2) * T))
	_keeper(z, id, Vector2(4.7, 14.7), -PI * 0.7)
	_light(id, [Vector2(1.5, 13.6), Vector2(5.7, 13.6), Vector2(3.6, 7.4), Vector2(3.6, 10.0)], [[3.6, 8.0, 130.0, Color(0.35, 0.9, 1.0, 0.24)]])
	# the engraver
	_put(id, "vx_ss_drawers", Vector2(24.4, 5.9), Vector2(96, 20))
	_put(id, "vx_ss_engrave", Vector2(24.4, 9.0), Vector2(104, 34))
	_keeper(z, id, Vector2(24.0, 10.3), -PI * 0.5, "engineer")
	_put(id, "vx_decor_sofa", Vector2(24.6, 12.0), Vector2(44, 16))
	_put(id, "vx_decor_table_round", Vector2(24.6, 13.5), Vector2(18, 14))
	sitters.append({"p": p(id, Vector2(24.2, 12.0)) + Vector2(0, 3), "face": PI * 0.5, "folk": Folk.make("town", 311)})
	_put(id, "vx_int_planter_big", Vector2(26.7, 14.9), Vector2(28, 14))
	_light(id, [Vector2(24.4, 7.4), Vector2(25.8, 9.6), Vector2(24.6, 13.2)], [[24.6, 9.4, 110.0, Color(1.0, 0.75, 0.42, 0.3)], [24.6, 13.4, 100.0, Color(1.0, 0.75, 0.42, 0.2)]])

# ============================================================ the armour hall

func _armour(z: int):
	var id := "armour"
	room.vox.set_tint(SLOTS[id], Color(ARMOUR_COL))
	_bays(id, 0.0, [""])
	_bays(id, 28.0, [""])
	_bays(id, 2.0, ["_v2", ""])
	_bays(id, 22.0, ["", "_v2"])
	_put(id, "vx_ss_wall_sign", Vector2(16, 0.3), Vector2(288, 14))
	for x in [0.2, 31.8]:
		_run(id, "side", x, 0.6, 1)
		_run(id, "side_low", x, 4.6, 3)
		_run(id, "side_low", x, 14.8, 1)
	for x in [6.6, 25.4]:
		_run(id, "glass", x, 4.7, 2)
	_front(id, [2.35, 6.8, 10.6, 21.4, 25.2, 29.65], [13.2, 18.8], 18.6)
	var till: Vector2 = _till(z, id, 16.0)
	room.add_display(till + Vector2(0, 6), {"kind": "suitshop", "key": "all"}, z, "none", 0.0, 0.0, false, Vector2.ZERO)
	for x in [9.4, 22.6]:
		_put(id, "vx_ss_island", Vector2(x, 3.0), Vector2(86, 32))
		_browse(p(id, Vector2(x + 1.0, 4.1)))
	for x in [12.6, 19.4]:
		_put(id, "vx_sh_helmet_wall", Vector2(x, 1.1), Vector2(48, 12))
	# the track and the suits on it
	var si: int = g.db.system_of(int(g.S.current))
	var on: Array = Halls.sets_for(si + 3, SUITS, room.items.region())
	var own: String = g.wranks.armour_here() if g.get("wranks") != null else ""      # a war fleet's own, for its officers
	if own != "" and not on.has(own):
		on[0] = own
	_measure()
	for i in range(on.size()):
		var d: Dictionary = room.add_display(p(id, TRACK_AT), {"kind": "suitset", "key": on[i]}, z, "none", 0.0, 0.0, false, Vector2.ZERO)
		d["ride"] = i
		parade.append(d)
	_ride(0.0)
	var c := p(id, TRACK_AT)
	for b in [Vector2(342, 74), Vector2(306, 124), Vector2(236, 170), Vector2(130, 200)]:
		room.solids.append(Rect2(c - b * 0.5, b))
	_put(id, "vx_ss_dais", TRACK_AT, Vector2.ZERO, c.y - 46.0)
	_put(id, "vx_ss_gantry", TRACK_AT + Vector2(0, -0.35), Vector2.ZERO, c.y - 9.0)
	for s in [-1.0, 1.0]:
		_put(id, "vx_ss_arm_foot", TRACK_AT + Vector2(s * 1.95, 0.32))
	for k in range(10):
		var a := (k + 0.5) * TAU / 10.0
		room.add_spot("watch", c + Vector2(cos(a) * 200.0, sin(a) * 128.0), a + PI, 0)
		if k % 3 == 0:
			room.lamp(c + Vector2(cos(a) * 176.0, sin(a) * 110.0))
	room.lamp(c + Vector2(0, 40))
	room.glow(c, 210.0, Color(0.5, 0.85, 1.0, 0.14))
	sets = Suits.SET_ORDER.filter(func(k): return not on.has(k) and Halls.Bosses.sold(k))
	# packs, capes and the fitting bay
	var packs: Array = Halls.pick(si, "pack")
	for i in range(PACKS.size()):
		var at := _put(id, "vx_sh_plinth", PACKS[i], Vector2(16, 14))
		room.add_display(at, packs[i], z, "plinth", 6.0, 0.0, false, Vector2.ZERO)
		_browse(at + Vector2(4, 16))
	for y in [2.5, 4.6]:
		_put(id, "vx_ss_capes", Vector2(3.4, y), Vector2(86, 12))
	_browse(p(id, Vector2(2.6, 5.4)))
	_put(id, "vx_fs_mirror", Vector2(3.4, 10.4), Vector2(80, 14))
	var sp := _put(id, "vx_fs_scan", SCAN, Vector2(78, 50), p(id, SCAN).y - 20.0)
	sitters.append({"p": sp + Vector2(0, 2), "face": PI * 0.5, "stand": true, "z": 3.5 * V, "folk": Folk.make("town", 57)})
	_put(id, "vx_ss_bench", Vector2(3.4, 16.5), Vector2(56, 40))
	for a in [0.2, 1.5, 2.9]:
		room.add_spot("sit", p(id, Vector2(3.4, 16.5)) + Vector2(cos(a) * 25.0, sin(a) * 18.0), a, 0)
	_keeper(z, id, Vector2(5.9, 12.6), PI)
	_keeper(z, id, Vector2(8.0, 6.4), 0.5)
	_keeper(z, id, Vector2(23.9, 15.6), -PI * 0.75)
	# the workshop
	_put(id, "vx_ss_bath", BATH, Vector2(104, 44))
	_put(id, "vx_ss_cutter", CUT, Vector2(112, 52))
	_put(id, "vx_fs_fitbench", Vector2(28.8, 14.0), Vector2(90, 26))
	_put(id, "vx_int_planter_big", Vector2(31.0, 16.6), Vector2(28, 14))
	_keeper(z, id, Vector2(26.2, 6.2), -PI * 0.4, "engineer")
	_keeper(z, id, Vector2(27.6, 12.0), -PI * 0.5, "engineer")
	_keeper(z, id, Vector2(28.8, 15.3), -PI * 0.5, "engineer")
	_light(id, [Vector2(16, 3.6), Vector2(12, 3.6), Vector2(20, 3.6), Vector2(9, 17), Vector2(23, 17), Vector2(3.4, 3.6), Vector2(3.4, 7.4), Vector2(3.4, 14.6), Vector2(3.4, 17.6), Vector2(28.8, 5.6), Vector2(28.8, 11.8), Vector2(28.8, 15.6)],
		[[16, 2.8, 140.0, Color(1.0, 0.8, 0.5, 0.22)], [3.4, 7.4, 110.0, Color(1.0, 0.75, 0.45, 0.22)], [3.4, 13.0, 90.0, Color(0.4, 0.9, 1.0, 0.25)], [28.8, 4.6, 120.0, Color(0.3, 0.8, 1.0, 0.32)], [28.8, 10.0, 100.0, Color(1.0, 0.7, 0.4, 0.2)]])

## Equal steps round an oval are not equal angles.
func _measure():
	var at := [0.0]
	var n := 240
	for i in range(n):
		at.append(at[-1] + (_oval(TAU * (i + 1) / n) - _oval(TAU * i / n)).length())
	way.resize(121)
	var j := 0
	for k in range(121):
		var want: float = at[-1] * k / 120.0
		while j < n - 1 and at[j + 1] < want:
			j += 1
		way[k] = TAU * (j + (want - at[j]) / maxf(at[j + 1] - at[j], 1e-6)) / n

func _oval(a: float) -> Vector2:
	return Vector2(cos(a), sin(a)) * TRACK_R * V

## Everyone on the track one step on; it slows to a stop while you look at one.
func _ride(dt: float):
	var looking: bool = room.near is Dictionary and room.near.has("ride")
	pace = move_toward(pace, 0.0 if looking else 1.0, dt * 1.6)
	lap = fposmod(lap + pace * dt / ROUND, 1.0)
	var c := p("armour", TRACK_AT)
	for d in parade:
		var u := fposmod(lap + float(d.ride) / parade.size(), 1.0) * 120.0
		var a := lerpf(way[int(u)], way[mini(int(u) + 1, 120)], u - int(u))
		d.p = c + _oval(a)
		d["ap"] = d.p + Vector2(cos(a) / TRACK_R.x, sin(a) / TRACK_R.y).normalized() * 33.0

func step(dt: float):
	_tend()
	if halls.has("armour"):
		_ride(dt)

# =================================================================== drawing

## The floors, and the track let into one: part of the baked floor.
func draw_fixed(v, r: Rect2):
	for q in [["guns", "vx_ss_floor_guns"], ["armour", "vx_ss_floor_suits"]]:
		if not halls.has(q[0]):
			continue
		var h: Rect2 = halls[q[0]]
		if not h.grow(20.0).intersects(Rect2(r.position, r.size + Vector2(0, 40))):
			continue
		var z: float = room.base_z(h.get_center())
		var tn: Color = room.tint(SLOTS[q[0]])
		v.put(q[1], h.get_center(), 0.0, 1.0, tn, z - FLOOR_CH * V, -5200.0)
		if q[0] == "armour":
			v.put("vx_ss_track", p("armour", TRACK_AT), 0.0, 1.0, tn, z, -5190.0)

func draw(v):
	var t: float = room.t
	_draw_stills(v)
	for k in sitters:
		if not room.visible_at(k.p, 30.0):
			continue
		var up := bool(k.get("stand", false))
		var ps := "" if up else "sit"
		Folk.draw(v, k.folk, k.p, float(k.face), room.floor_z(k.p) + float(k.get("z", 0.0)), (k.p as Vector2).y + 1.0, 0.0, false, "" if up else Folk.doing(k.folk, "sit", t), ps, 0.0 if k.get("aim", false) else Folk.glance(k.folk, t))
	if halls.has("guns") and room.view_rect.grow(150.0).intersects(halls.guns):
		_draw_guns(v, t)
	if halls.has("armour") and room.view_rect.grow(150.0).intersects(halls.armour):
		_draw_armour(v, t)

func _draw_guns(v, t: float):
	var tn: Color = room.tint(SLOTS.guns)
	var h: Rect2 = halls.guns
	# the wall: a gun on every hanger, gone past the end of the rail
	var y := h.position.y + 14.0
	var z: float = room.floor_z(Vector2(h.get_center().x, y + 20.0))
	var span := h.size.x - 26.0
	var n := int(span / RAIL_GAP)
	var gap := span / n
	for i in range(n):
		var u := i * gap + fposmod(t * 7.0, gap)
		var idx := posmod(i - int(t * 7.0 / gap), rail.size())
		var at := Vector2(h.position.x + 13.0 + u, y)
		if not room.visible_at(at, 40.0, z):
			continue
		var sway := 0.0
		v.put("vx_ss_hanger", at, sway, 1.0, tn, z + 24.0 * V, at.y + 0.4)
		v.put("vx_int_gun_" + rail[idx], at, sway, 1.15, Color(0, 0, 0, 1), z + 10.0 * V, at.y + 0.6)
	# the rifle comes apart, hangs there, and goes together with a clap of light
	var c := p("guns", RIFLE_AT)
	if room.visible_at(c, 260.0, 60.0):
		var gz: float = room.floor_z(c)
		var u := fposmod(t / 16.0, 1.0)
		var open := smoothstep(0.18, 0.42, u) * (1.0 - smoothstep(0.8, 0.88, u))
		var k := V * RIFLE_K
		var hover := RIFLE_Z + 1.2 * sin(t * 0.9)
		for r in RIFLE:
			var late := clampf(open * 1.35 - 0.35 * (absf((r[2] as Vector2).x) / 28.0), 0.0, 1.0)
			var q: Vector2 = r[1] + (r[2] as Vector2) * late
			var bob := late * 1.4 * sin(t * 1.3 + q.x * 0.07)
			v.put("vx_ss_rifle_" + str(r[0]), c + Vector2(q.x * k, 0), 0.0, RIFLE_K, tn, gz + hover * V + (q.y + bob) * k, c.y + 20.0 + float(r[3]))
		for i in range(3):                    # rounds between the magazine and the rifle
			if open > 0.3:
				v.put("vx_ss_rifle_round", c + Vector2((4.0 + 17.0 * i) * k, 0), 0.0, RIFLE_K, tn, gz + hover * V + (-14.0 - 2.0 * i + 1.5 * sin(t * 1.7 + i)) * k, c.y + 20.3)
		v.add_light(c + Vector2(0, 40), gz + 60.0, 190.0, Color(1.0, 0.86, 0.62), 0.9)
		v.add_light(c + Vector2(0, 10), gz + 22.0, 120.0, Color(0.4, 0.9, 1.0), 0.5 + 0.5 * open)
		if u > 0.87 and u < 0.93:
			for s in [-1.0, 1.0]:
				Energy.flash(v, c + Vector2(s * 18.0 * k, 4.0), PI * 0.5 - s * PI * 0.5, (u - 0.87) / 0.06, 0.5, Energy.NONE, gz + (hover + 10.0) * V, c.y + 22.0)
	# targets of light slide across their lanes, take a hit and go out
	for i in range(LANES.size()):
		var beat := fposmod(t * 0.36 + i * 0.41, 1.0)
		var turn := int(t * 0.36 + i * 0.41) + i
		var at := p("guns", Vector2(LANES[i] + 0.42 * sin(t * 0.9 + i * 2.0), 6.9))
		if not room.visible_at(at, 60.0):
			continue
		var gz2: float = room.floor_z(at)
		if beat < 0.72 and not (beat < 0.1 and int(t * 22.0) % 2 == 0):
			v.put("vx_ss_holo" + ("_v2" if turn % 2 == 0 else ""), at, 0.0, 1.0, Color(0, 0, 0, 1), gz2 + 4.0 + sin(t * 2.0 + i), at.y + 1.0)
		if beat > 0.68 and beat < 0.8:
			Energy.flash(v, at, -PI * 0.5, (beat - 0.68) / 0.12, 0.6, v.energy(Color(0.5, 0.95, 1.0)), gz2 + 26.0, at.y + 3.0)
			var m := p("guns", Vector2(LANES[i] + 0.1, 13.2))
			Energy.flash(v, m, -PI * 0.5, (beat - 0.68) / 0.12, 0.4, Energy.NONE, gz2 + 22.0, m.y + 1.0)
			v.add_light(m, gz2 + 22.0, 60.0, Color(1.0, 0.8, 0.45), 1.2 * (1.0 - (beat - 0.68) / 0.12))
		v.add_light(at, gz2 + 20.0, 70.0, Color(1.0, 0.35, 0.4) if turn % 2 == 0 else Color(0.35, 0.9, 1.0), 0.7 if beat < 0.72 else 0.2)

func _draw_armour(v, t: float):
	var tn: Color = room.tint(SLOTS.armour)
	var c := p("armour", TRACK_AT)
	var gz: float = room.floor_z(c + Vector2(0, 110))
	for d in parade:
		if not room.visible_at(d.p, 60.0):
			continue
		var hl: bool = room.near is Dictionary and is_same(room.near, d)
		v.put("vx_ss_disc", d.p, 0.0, 1.0, tn, gz + 3.5 * V, (d.p as Vector2).y - 6.0)
		Showroom.draw(room, v, {"p": d.p, "item": d.item, "zone": d.zone, "base": "mannequin"}, room.items.info(d.item), gz + (DECK - Showroom.MANNEQUIN_LIFT) * V, hl)
	if room.visible_at(c, 200.0, 40.0):
		_draw_fitting(v, t, c, gz + 9.0 * V, tn)
	# the ring of light in the fitting bay
	var q := p("armour", SCAN)
	if room.visible_at(q, 80.0):
		var up := 5.0 + 32.0 * (0.5 - 0.5 * cos(t * 0.9))
		v.put("vx_fs_scan_ring", q, 0.0, 1.0, tn, gz + up * V, q.y + (16.0 if up < 24.0 else 14.0))
		v.add_light(q + Vector2(0, 10), gz + up * V, 70.0, Color(0.35, 0.9, 1.0), 0.9)
	# plates go down into the bath and come up dripping
	q = p("armour", BATH)
	if room.visible_at(q, 110.0):
		var b := fposmod(t * 0.11, 1.0)
		var dip := smoothstep(0.1, 0.3, b) * (1.0 - smoothstep(0.55, 0.75, b))
		v.put("vx_ss_dip", q, 0.0, 1.0, tn, gz + (19.0 - 17.0 * dip) * V, q.y + (12.0 if dip < 0.3 else -17.0))
		v.add_light(q + Vector2(0, 10), gz + 30.0, 120.0, Color(0.25, 0.8, 1.0), 1.0 + 0.2 * sin(t * 3.0))
		for i in range(3):
			var pu := fposmod(t * 0.3 + i / 3.0, 1.0)
			Energy.puff(v, q + Vector2(-34.0 + 32.0 * i, 0), 0.4 + 0.6 * pu, 0.3 + 0.3 * pu, Energy.NONE, gz + 34.0 + 34.0 * pu, q.y + 20.0)
	# the cutter's bridge, and the light under it
	q = p("armour", CUT)
	if room.visible_at(q, 110.0):
		var x := 8.0 + 20.0 * sin(t * 0.31)
		var hy := 13.0 * sin(t * 1.15)
		v.put("vx_ss_cutter_beam", q + Vector2(x * V, 0), 0.0, 1.0, tn, gz + 10.0 * V, q.y + 2.0)
		var tip := q + Vector2(x * V, hy)
		Energy.flash(v, tip, float(int(t * 11.0) * 2), fposmod(t * 11.0, 1.0), 0.28, v.energy(Color(0.55, 0.85, 1.0)), gz + 15.0 * V, q.y + 3.0)
		v.add_light(tip, gz + 26.0, 80.0, Color(0.55, 0.8, 1.0), 1.0 + 0.4 * sin(t * 57.0))

## Two arms take a suit off the bridge piece by piece and put it on the stand.
func _draw_fitting(v, t: float, c: Vector2, z: float, tn: Color):
	var turn := int(t / FIT)
	var u := fposmod(t, FIT)
	var key := str(sets[posmod(turn * 7, sets.size())])
	var col := Color(Personal.SLOT_TORSO / 255.0, 0, 0, 1)
	var hold := [c + Vector2(-30, 0), c + Vector2(30, 0)]
	var high := [46.0, 46.0]
	var i := 0
	var worn_now: Array = []              # settled on each other like a dressed person; a piece in the air is on its own
	for what in HANG:
		var from := 0.8 + 2.3 * i
		var k := smoothstep(from, from + 1.9, u) * (1.0 - smoothstep(FIT - 3.4 + 0.5 * (3 - i), FIT - 2.0 + 0.5 * (3 - i), u))
		var worn := float(HANG[what][1])
		var side := lerpf(float(HANG[what][0]), 0.0, smoothstep(0.0, 0.55, k)) * V
		var up := lerpf(45.0 - worn, 0.0, smoothstep(0.35, 1.0, k))
		var at := c + Vector2(side, 0)
		var lift := z + up * V
		var o := c.y + 0.1
		if k >= 1.0:
			worn_now.append(what)
		else:
			_piece(v, what, key, at, col, lift, o)
		# the arm on the piece's side has hold of it while it moves
		var a := 0 if i < 2 else 1
		if u > from - 0.8 and u < from + 2.1:
			var g_ := smoothstep(from - 0.8, from, u) * (1.0 - smoothstep(from + 1.7, from + 2.1, u))
			hold[a] = (hold[a] as Vector2).lerp(at + Vector2(-9.0 if a == 0 else 9.0, 3.0), g_)
			high[a] = lerpf(float(high[a]), worn + up + 6.0, g_)
		i += 1
	v.begin_group()
	for what in worn_now:
		_piece(v, what, key, c, col, z, c.y + 0.1)
	v.end_group()
	var done := smoothstep(10.4, 11.0, u) * (1.0 - smoothstep(FIT - 4.2, FIT - 3.6, u))
	if u > 9.9 and u < 10.6:
		for s in [-1.0, 1.0]:
			Energy.flash(v, c + Vector2(s * 9.0, 4.0), PI * 0.5 - s * PI * 0.5, (u - 9.9) / 0.7, 0.45, v.energy(Color(0.5, 0.9, 1.0)), z + 24.0, c.y + 14.0)
	v.add_light(c + Vector2(0, 30), z + 40.0, 130.0, Color(1.0, 0.86, 0.62).lerp(Color(0.5, 0.9, 1.0), done), 1.0)
	for s in range(2):
		_arm(v, c + Vector2((-1.95 if s == 0 else 1.95) * T, 0.32 * T), z - 3.0 * V, hold[s], z + float(high[s]) * V, c.y + 11.0 + s * 0.2)

func _piece(v, what: String, key: String, at: Vector2, col: Color, lift: float, o: float):
	match what:
		"legs":
			v.put("vx_chr_legs_%s_idle" % key, at, PI * 0.5, 1.0, col, lift, o + 0.005)
		"torso":
			Suits.put_torso(v, key, at, PI * 0.5, col, lift, o + 0.01)
		"arms":
			Personal.put_arms(v, key, "idle", at, PI * 0.5, col, lift, o + 0.012)
		_:
			v.put("vx_chr_helmet_" + key, at, PI * 0.5, 1.0, Color(Personal.SLOT_HELMET / 255.0, 0, 0, 1), lift, o + 0.02)

## A robot arm from its foot at `at` to a hand at `to`, elbow up.
func _arm(v, at: Vector2, z: float, to: Vector2, tz: float, order: float):
	var k := 1.15
	var a := Vector3(at.x, at.y, z + 12.0 * V)
	var b := Vector3(to.x, to.y, tz)
	var l1 := 24.0 * V * k
	var l2 := 31.0 * V * k                 # forearm and hand
	var d := b - a
	var far := clampf(d.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var dir := d.normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var out := Vector3(-signf(d.x) * 0.55, 0.12, 1.0)                    # the elbow goes up and away from the work
	out = (out - dir * out.dot(dir)).normalized()
	var elbow := a + dir * x + out * sqrt(maxf(0.0, l1 * l1 - x * x))
	var fore := (a + dir * far - elbow).normalized()
	v.put_limb("vx_ss_arm_upper", a, Limbs.aim(elbow - a), Vector3(0, 0, 5), k, 0.0, order)
	v.put_limb("vx_ss_arm_fore", elbow, Limbs.aim(fore), Vector3(0, 0, 4), k, 0.0, order + 0.05)
	v.put_limb("vx_ss_arm_hand", elbow + fore * 22.0 * V * k, Limbs.aim(fore), Vector3(0, 0, 4), k, 0.0, order + 0.08)
