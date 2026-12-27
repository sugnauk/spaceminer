extends RefCounted
## The shops' signs as things you can walk round, not labels on the screen
## (models: art/voxel/pipeline/shop_signs.py, vx_sg_*). A shop you enter from
## the south has its sign standing on its back wall and what it sells in lights in
## the floor before the door, so neither hides the stock. A shop you
## enter from the north, seen from behind, has its sign on posts over the
## entrance. Neon flickers now and then.
##
## exchange.gd and deck_room.gd keep one as room.shop_signs. A city or an
## outpost (planets/surface.gd) files the same pieces among its props through
## city(). The models are named after the shop (slug()): a new shop, gun house
## or fleet shop needs a row in shop_signs.py (test group "station" looks).

const Items := preload("res://src/stations/shop_items.gd")
const Showroom := preload("res://src/stations/showroom.gd")
const V := 1.5
const HALF := 90.0              # half the widest sign (world units)
const HIGH := 48.0              # a sign's height, legs and lean
const LEAN := 21.0
const WALL := 43.0              # voxels: over the rail of goods along a shop's back wall
const KITCHEN := 38.0           # a kitchen's menu boards
const BIG := 45.0               # on the back wall of a big store, and how much bigger
const BIG_K := 1.4
const GANTRY := 18.0            # a sign over an entrance
const VIEW := 0.9               # tan of the camera's 42 degrees: how far north height reaches
const STEP := 15.0              # from a shop's edge to the middle of its floor plate
const NEON := ["back_room", "grav_grill", "the_slag_pit", "kickstart", "fade_flux", "nebula_threads", "drone_fleets", "chroma_works", "umbra",
	"the_long_dusk", "four_lanes_noodles", "the_fire_devil", "loop_noodles", "static"]

var room
var all: Array = []             # {nm, p, z, fl, seed, neon, covers (floors of shops behind it)}
var mats: Array = []            # {nm, p, z, fl}

static func slug(name: String) -> String:
	var out := ""
	for c in name.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else " "
	return "_".join(out.split(" ", false))

static func model(name: String) -> String:
	return "vx_sg_" + slug(name)

func _init(r):
	room = r

## Put up the signs of every open shop, then the places that aren't shops.
func build():
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.zone_floor(z) >= 0:
			_shop(z)
	if room.has_hall():
		var over := 62.0 if room.house() == "" else 28.0 if room.den else 50.0      # low in the den: its view ends at the wall
		add(room.hall_name(), room.gate_point() - Vector2(0, (0.75 if room.den and room.house() != "" else 1.4) * room.T), room.floor_z(room.gate_point()) + over * V, 0)
	if room.quarter != null:
		for s in room.quarter.signs:
			add(s[0], s[1], s[2], room.quarter.f)
		for s in room.quarter.floor_signs:
			mats.append({"nm": model(s[0]) + "_mat", "p": s[1], "z": room.floor_z(s[1]), "fl": room.quarter.f})

	for s in all:
		s["covers"] = _covers(s)

## The open shops a sign stands in front of: some decks set shops back to back.
func _covers(s: Dictionary) -> Array:
	var p: Vector2 = s.p
	var out: Array = []
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.zone_floor(z) == int(s.fl):
			var r: Rect2 = room.shop_rect(z)
			var up: float = (float(s.z) - room.shop_z(z) + HIGH) * VIEW + LEAN
			if up > 0.0 and r.end.y <= p.y + 1.0 and r.intersects(Rect2(p.x - HALF, p.y - up, HALF * 2.0, up)):
				out.append(r.grow(6.0))
	return out

## A sign gets out of the way while you are in a shop it covers.
func aside(s: Dictionary, p: Vector2) -> bool:
	return s.covers.any(func(r): return r.has_point(p))

func _shop(z: int):
	var zd: Dictionary = Items.ZONES[z]
	var nm := str(room.shop_sign(z)[0])
	var r: Rect2 = room.shop_rect(z)
	var fz: float = room.shop_z(z)
	var f: int = room.zone_floor(z)
	var x := r.get_center().x
	if room.big_store(z):
		add(nm, Vector2(x, r.position.y + 14.0), fz + BIG * V, f)
		all[-1]["k"] = BIG_K
		mats.append({"nm": model(nm) + "_mat", "p": Vector2(x, r.end.y + STEP), "z": fz, "fl": f})
	elif str(zd.row) == "n":
		var kitchen: bool = Showroom.FOOD_SHOPS.has(str(zd.id))
		add(nm, Vector2(x, r.position.y + (10.0 if kitchen else 0.0)), fz + (KITCHEN if kitchen else WALL) * V, f)
		mats.append({"nm": model(nm) + "_mat", "p": Vector2(x, r.end.y + STEP), "z": fz, "fl": f})
	else:
		add(nm, Vector2(x, r.position.y), fz + GANTRY * V, f)
		all.append({"nm": "vx_hh_gantry" if room.kit == "hive" and str(zd.id) != room.HiveLook.TRADER else "vx_sg_gantry", "p": Vector2(x, r.position.y), "z": fz, "fl": f, "neon": false, "seed": 0})

func add(name: String, p: Vector2, z: float, f: int):
	var s := slug(name)
	all.append({"nm": "vx_sg_" + s, "p": p, "z": z, "fl": f, "neon": NEON.has(s), "seed": absi(hash(s)) % 97})

func draw(v, t: float, still: bool):
	for m in mats:
		if int(m.fl) == room.fl and room.visible_at(m.p, HALF, float(m.z)):
			v.put(m.nm, m.p, 0.0, 1.0, Color(0, 0, 0, 1), float(m.z), -7000.0 + (m.p as Vector2).y)
	for s in all:
		if int(s.fl) == room.fl and room.visible_at(s.p, HALF, float(s.z)) and not aside(s, room.player.p):
			v.put(face(s, t, still), s.p, 0.0, float(s.get("k", 1.0)), Color(0, 0, 0, 1), float(s.z), (s.p as Vector2).y + 0.6)

## The model to draw now: a neon sign stutters for a moment every so often.
static func face(s: Dictionary, t: float, still: bool) -> String:
	if still or not bool(s.neon):
		return s.nm
	var u := fmod(t + float(s.seed), 9.0 + float(int(s.seed) % 5))
	return str(s.nm) + "_off" if u < 0.07 or (u > 0.16 and u < 0.21) else str(s.nm)

## Does a sign stand between the camera and someone at p?
func hides(p: Vector2, view_tan: float) -> bool:
	for s in all:
		var q: Vector2 = s.p
		if int(s.fl) == room.fl and not aside(s, p) and absf(p.x - q.x) < HALF + 8.0 and p.y < q.y and p.y > q.y - (float(s.z) - room.floor_z(p) + HIGH) * view_tan - LEAN:
			return true
	return false

# ---------------------------------------------------- cities and outposts

## A city or outpost shop's pieces as surface.gd props:
## [model, p, angle, scale, slot, solid, order, lift].
static func city(g, k: Dictionary, site: Dictionary) -> Array:
	var z := Items.zone_index(str(k.zone))
	if z < 0 or not k.has("room") or k.has("store"):      # a flagship store hangs its own (planets/flagship.gd)
		return []
	var r: Rect2 = k.room
	var x := r.get_center().x
	var out: Array = []
	var outpost := str(site.get("kind", "")) == "outpost"
	if str(k.kind) == "sf_showroom":
		return out                   # the makers' own displays name it
	var nm := "LOCAL WORKSHOP" if str(k.kind) == "sf_workshop" else str(Items.ZONES[z].name)
	if str(k.kind) != "sf_workshop" and str(Items.ZONES[z].id) == "guns":
		var it = Items.new(g)
		it.city = true
		it.outpost = outpost
		nm = str(Items.GunData.HOUSES[it.house()].name)
	if outpost:                      # on the roof of a small shop, or over the workshop's awning
		var p := Vector2(x, r.position.y - (2.0 if str(k.kind) != "sf_workshop" else -4.0))
		out.append([model(nm), p, 0.0, 0.68, 0, Vector2.ZERO, p.y + 12.0, 47.0])
		return out
	var kitchen: bool = Showroom.FOOD_SHOPS.has(str(k.zone))
	var back := Vector2(x, r.position.y + (10.0 if kitchen else 2.0))
	out.append([model(nm), back, 0.0, 1.0, 0, Vector2.ZERO, r.position.y + 0.8, (KITCHEN if kitchen else 40.0) * V])
	var step := Vector2(x, r.end.y + STEP)
	out.append([model(nm) + "_mat", step, 0.0, 1.0, 0, Vector2.ZERO, step.y - 60.0, 0.0])
	return out
