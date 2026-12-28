extends "res://src/planets/high_place.gd"
## Rooftops (mission overhaul stage 4, Dec 2026; contract type "rooftop",
## scene mode "roofs"). A lift takes you up to the roofs of a capital's housing
## blocks. A gang holds them. Two maps (`m.map`), each of eleven roofs, no two
## the same shape, with two ways over to the last one:
##
##   the terraces    (ROOFS) three rows. Planks, past the water tank, and a cable
##                   car with no cover; or the low roofs and the long fire stairs
##   the horseshoe   (HORSE) four levels climbing both sides of a deep court with
##                   the gasholder and its searchlight in the middle. Up the
##                   west side by stairs, or up the east side and over by cable car
##
## The gang doesn't know you're there: they see what is in front of them
## (warbase_raid.gd). Lookouts stand on the water towers with a searchlight and
## a long rifle: in the light you are seen at once, and everyone near hears.
## Kick a plank away and whoever is behind you has to go round; whoever is on
## it falls. You can't cut yourself off from the work or both lifts.
##
## What the job is (contract key `sv`):
##   gang     the leader and half of the gang; the rest give up
##   bounty   the leader alone. Badly hurt, they run for their ship
##   jammers  cut down four masts, in any order (kept in `cut`)

const Folk2 := preload("res://src/onfoot/folk.gd")
const VARS := ["gang", "bounty", "jammers"]
const LEVEL := 36.0              # between one row of roofs and the next (world units)
const TOWER_Z := 51.0            # a water tower's deck
const LAMP_R := 270.0            # how far out a searchlight's pool falls
const POOL_R := 46.0
const POOL_T := 0.55             # s in the light before they are sure
const KICK_R := 34.0
const RIDE_V := 58.0             # cable car, world units a second
const CUT_T := 4.0
const SPOOL := 14.0              # s their ship takes to warm up
const HURT_AT := 0.5             # a leader this hurt runs for it
const HOLD := 7.0                # s of fighting before the far roofs send help
const LEADERS := ["Cass Verrin", "Old Tamsin", "Jory Slate", "The Magpie", "Nils Okoro", "Red Annika", "Dov Marsh", "Pike Hallam"]
const SHIPS := {"bandit": "vx_ship_outrider", "rust": "vx_ship_gaff", "guard": "vx_ship_sparrow"}

## The roofs: name, x, y, wide, deep (tiles), level, shape, floor, what is on
## it, how many of the gang. Mirrored for half of the seeds.
const ROOFS := [
	["The lift head", 4, 44, 15, 13, 0, "cut", "tar", "start", 0],
	["The wash lines", 23, 43, 15, 13, 0, "ell", "pave", "wash", 1],
	["The low tower", 42, 45, 16, 13, 0, "oct", "tar", "tower", 2],
	["The solar rows", 62, 43, 17, 14, 0, "notch", "metal", "solar", 2],
	["The gardens", 5, 25, 16, 14, 1, "oval", "pave", "garden", 2],
	["The high tower", 25, 25, 16, 14, 1, "cut", "tar", "tower", 2],
	["The plant roof", 45, 26, 16, 13, 1, "ell2", "metal", "plant", 2],
	["The bird lofts", 65, 25, 15, 14, 1, "oct", "tar", "loft", 1],
	["The cisterns", 7, 6, 17, 14, 2, "notch", "metal", "tank", 1],
	["The cable head", 28, 6, 15, 14, 2, "oval", "pave", "cable", 2],
	["The landing", 58, 4, 24, 17, 2, "big", "tar", "last", 3]]
## [roof, roof, what: plank | stair, where along the shared side (0..1)]
const LINKS := [[0, 1, "plank", 0.5], [1, 2, "plank", 0.62], [2, 3, "plank", 0.5], [4, 5, "plank", 0.5], [5, 6, "plank", 0.5], [6, 7, "plank", 0.45], [8, 9, "plank", 0.5],
	[4, 0, "stair", 0.35], [5, 1, "stair", 0.3], [7, 3, "stair", 0.62], [8, 4, "stair", 0.45], [9, 5, "stair", 0.4], [10, 7, "stair", 0.6]]
const MASTS := [1, 3, 6, 8]
const HORSE := [
	["The lift head", 36, 62, 16, 13, 0, "oct", "tar", "start", 0],
	["The wash lines", 12, 63, 15, 13, 0, "ell", "pave", "wash", 1],
	["The west tower", 3, 43, 17, 14, 1, "cut", "tar", "tower", 2],
	["The long gardens", 9, 23, 23, 13, 2, "notch", "pave", "garden", 2],
	["The solar rows", 58, 62, 19, 14, 0, "notch", "metal", "solar", 2],
	["The gasholder", 31, 41, 24, 16, 1, "oval", "metal", "tower", 2],
	["The plant roof", 67, 43, 16, 14, 1, "ell2", "metal", "plant", 2],
	["The bird lofts", 61, 23, 18, 13, 2, "oct", "tar", "loft", 1],
	["The cisterns", 3, 4, 15, 13, 3, "cut", "metal", "tank", 1],
	["The cable head", 69, 4, 15, 14, 3, "oval", "pave", "cable", 2],
	["The landing", 24, 2, 26, 17, 3, "big", "tar", "last", 3]]
const HORSE_LINKS := [[1, 0, "plank", 0.5], [0, 4, "plank", 0.5], [2, 5, "plank", 0.55], [5, 6, "plank", 0.45], [8, 10, "plank", 0.5],
	[2, 1, "stair", 0.5], [5, 0, "stair", 0.4], [6, 4, "stair", 0.5], [3, 2, "stair", 0.4], [7, 6, "stair", 0.5], [8, 3, "stair", 0.5], [10, 3, "stair", 0.5], [9, 7, "stair", 0.5]]
const HORSE_MASTS := [1, 4, 7, 8]

var roofs: Array = []            # {name, r: Rect2i, z, shape, floor, kit, n, c}
var flip := false
var planks: Array = []           # {a, b, tiles, props, cut, ends}
var falls: Array = []            # what is on its way down: {props | e, p, v, z, t}
var towers: Array = []           # {p, z, base, ph, e, sus}
var car := {}                    # {a, b, k, to, on, z}
var lanes: Array = []            # kept clear: [from, to]
var leader := {}
var ship_p := Vector2.INF
var spool := -1.0
var gone := false
var called := false
var over_t := 0.0
var mouths: Array = []
var gang_n := 0

func sv() -> String:
	return str(mission.get("sv", "gang"))

## Air ducts and extractors, for vaulting and cover (stations/big_rows.gd).
func low_kit() -> Dictionary:
	return {"look": "roofs", "per": 90}

func low_keep() -> Array:
	var out: Array = towers.map(func(tw): return Rect2(tw.p, Vector2.ZERO).grow(44.0))
	for mo in mouths:                    # off the end of every plank and stair
		out.append(Rect2(mo[1], Vector2.ZERO).grow(46.0))
	if not car.is_empty():
		out.append_array([Rect2(car.sa, Vector2.ZERO).grow(46.0), Rect2(car.sb, Vector2.ZERO).grow(46.0)])
	return out

# -------------------------------------------------------------------- build

func fx_x(x: int, w: int) -> int:
	return mw - x - w if flip else x

static func inside(shape: String, u: int, v: int, w: int, h: int) -> bool:
	var a := mini(u, w - 1 - u)
	var b := mini(v, h - 1 - v)
	match shape:
		"cut":
			return a + b >= 3
		"oct":
			return a + b >= 5
		"big":
			return a + b >= 4 and not (u > w - 8 and v > h - 5)
		"ell":
			return not (u > w - 7 and v < 5) and a + b >= 2
		"ell2":
			return not (u < 6 and v > h - 6) and a + b >= 2
		"notch":
			return not (v < 4 and u > w / 2 - 3 and u < w / 2 + 3) and a + b >= 2
		"oval":
			return Vector2((u + 0.5) / w * 2.0 - 1.0, (v + 0.5) / h * 2.0 - 1.0).length() <= 1.03
	return true

func generate():
	read_city()
	mw = 88 if second() else 86
	mh = 78 if second() else 60
	flip = int(mission.seed) % 2 == 1
	bs = {"name": "the lift", "hall": "#5a5160", "theme": "roofs", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	var names: Array = []
	for d in (HORSE if second() else ROOFS):
		var r := Rect2i(fx_x(d[1], d[3]), d[2], d[3], d[4])
		var z := float(d[5]) * LEVEL
		for v in range(r.size.y):
			for u in range(r.size.x):
				if inside(str(d[6]), r.size.x - 1 - u if flip else u, v, r.size.x, r.size.y):
					gr.put(r.position.x + u, r.position.y + v, z, str(d[7]), str(d[0]))
		roofs.append({"name": str(d[0]), "r": r, "z": z, "kit": str(d[8]), "n": int(d[9]), "c": (Vector2(r.position) + Vector2(r.size) * 0.5) * T})
		names.append(str(d[0]))
		bs.posts.append([str(d[0]), int(d[9])])
	for l in (HORSE_LINKS if second() else LINKS):
		if str(l[2]) == "plank":
			_plank(l)
		else:
			_stairs(l)
	settle(names)
	start_room = 0
	goal_room = rooms.size() - 1
	exit_p = _hut(0)
	player.p = exit_p + Vector2(0, T * 0.9)
	from = roofs[10].c
	lay_floors({"tar": [4, 16], "pave": [3, 14], "metal": [2, 16]})
	lay_edges(func(q: Vector2i) -> String:
		var i := _roof_at(q)
		return "" if i % 3 == 2 else neon(i))
	for i in range(roofs.size()):
		_kit(i)
	_job()
	_gang()
	lamps.append(exit_p)

func _roof_at(q: Vector2i) -> int:
	for i in range(roofs.size()):
		if (roofs[i].r as Rect2i).has_point(q):
			return i
	return 0

## Two rows of plank across the gap between two roofs of one level. A roof
## whose edge falls away there is squared off to meet it.
func _plank(l: Array):
	var a: Dictionary = roofs[l[0]]
	var b: Dictionary = roofs[l[1]]
	if (a.r as Rect2i).position.x > (b.r as Rect2i).position.x:
		var c := a
		a = b
		b = c
	var ra: Rect2i = a.r
	var rb: Rect2i = b.r
	var lo := maxi(ra.position.y, rb.position.y) + 2
	var hi := mini(ra.end.y, rb.end.y) - 4
	var y := clampi(roundi(lerpf(lo, hi, float(l[3]))), lo, hi)
	var x0 := 0
	var x1 := mw
	for k in range(2):
		var x := ra.end.x - 1
		while gr.at(x, y + k) == Grid.VOID:
			x -= 1
		x0 = maxi(x0, x + 1)
		x = rb.position.x
		while gr.at(x, y + k) == Grid.VOID:
			x += 1
		x1 = mini(x1, x)
	for k in range(2):
		_reach_out(x0 - 1, y + k, -1, 0, a)
		_reach_out(x1, y + k, 1, 0, b)
	var pl := {"a": l[0], "b": l[1], "tiles": [], "cut": false, "z": float(a.z), "ends": [Vector2(x0, y + 1) * T, Vector2(x1, y + 1) * T], "n": planks.size()}
	for x in range(x0, x1):
		for k in range(2):
			gr.put(x, y + k, float(a.z), "plank", "")
			no_edge[Vector2i(x, y + k)] = true
			pl.tiles.append(Vector2i(x, y + k))
	planks.append(pl)
	mouths.append([a.name, pl.ends[0]])
	mouths.append([b.name, pl.ends[1]])

func _reach_out(x: int, y: int, dx: int, dy: int, rf: Dictionary):
	for k in range(12):
		if gr.at(x, y) != Grid.VOID:
			return
		gr.put(x, y, float(rf.z), "tar" if rf.kit in ["start", "tower", "loft", "last"] else ("pave" if rf.kit in ["wash", "garden", "cable"] else "metal"), str(rf.name))
		x += dx
		y += dy

## Fire stairs from the roof north (up) to the one south of it.
func _stairs(l: Array):
	var up: Dictionary = roofs[l[0]]
	var dn: Dictionary = roofs[l[1]]
	var ru: Rect2i = up.r
	var rd: Rect2i = dn.r
	var lo := maxi(ru.position.x, rd.position.x) + 2
	var hi := mini(ru.end.x, rd.end.x) - 4
	var x := clampi(roundi(lerpf(lo, hi, 1.0 - float(l[3]) if flip else float(l[3]))), lo, hi)
	var y0 := 0
	var y1 := mh
	for k in range(2):
		var y := ru.end.y - 1
		while gr.at(x + k, y) == Grid.VOID:
			y -= 1
		y0 = maxi(y0, y + 1)
		y = rd.position.y
		while gr.at(x + k, y) == Grid.VOID:
			y += 1
		y1 = mini(y1, y)
	for k in range(2):
		_reach_out(x + k, y0 - 1, 0, -1, up)
		_reach_out(x + k, y1, 0, 1, dn)
	stair_run(x, y0, y1, float(up.z), float(dn.z))
	mouths.append([up.name, Vector2(x + 1, y0) * T])
	mouths.append([dn.name, Vector2(x + 1, y1) * T])

# ------------------------------------------------------------- on the roofs

func _hut(i: int) -> Vector2:
	var rf: Dictionary = roofs[i]
	var r: Rect2i = rf.r
	var p := Vector2(r.position.x + r.size.x * 0.5, r.position.y + 3.2) * T
	if i > 0:
		p = Vector2(r.position.x + (r.size.x - 5.0 if not flip else 5.0), r.position.y + 2.8) * T
	stand("vx_rf_hut", p, float(rf.z), p.y + 4.0)
	solids.append(Rect2(p + Vector2(-31, -18), Vector2(62, 29)))
	way_out.append({"p": p + Vector2(0, 26), "hut": p, "i": i})
	lamps.append(p + Vector2(0, 40))
	return p + Vector2(0, 26)

## Set a piece down if its footprint is free and it blocks no way across.
func put(nm: String, i: int, p: Vector2, sz: Vector2, tall := false, gap := 15.0) -> bool:
	var rf: Dictionary = roofs[i]
	if not vox.has_sprite(nm) or not free_at(p, sz, str(rf.name), gap):
		return false
	var box := Rect2(p - sz * 0.5, sz)
	for mo in mouths:
		if str(mo[0]) != str(rf.name):
			continue
		# from every way on to the roof to its middle there is a clear lane
		for k in range(9):
			if box.grow(17.0).has_point((mo[1] as Vector2).lerp(rf.c, k / 8.0)):
				return false
	for w in way_out:
		if box.grow(30.0).has_point(w.p):
			return false
	stand(nm, p, float(rf.z), p.y - 1.0 if nm == "vx_rf_tower" else p.y + sz.y * 0.5 - 4.0)      # the lookout is drawn after it
	(solids if tall else covers).append(box)
	return true

func scatter(nm: String, i: int, n: int, sz: Vector2, tall := false, gap := 15.0) -> Array:
	var r: Rect2i = roofs[i].r
	var out: Array = []
	for k in range(n):
		for tries in range(40):
			var p := Vector2(r.position.x + rng.randf_range(1.6, r.size.x - 1.6), r.position.y + rng.randf_range(1.6, r.size.y - 1.4)) * T
			if put(nm, i, p, sz, tall, gap):
				out.append(p)
				break
	return out

func _kit(i: int):
	var rf: Dictionary = roofs[i]
	var c: Vector2 = rf.c
	match str(rf.kit):
		"start":
			scatter("vx_city_ac", i, 2, Vector2(24, 15))
			scatter("vx_rf_dish", i, 1, Vector2(26, 20))
			scatter("vx_int_cover_cases", i, 1, Vector2(26, 20))
		"wash":
			for p in scatter("vx_rf_washing", i, 3, Vector2(92, 8), false, 18.0):
				lamps.append(p + Vector2(0, 16))
			scatter("vx_rf_garden", i, 2, Vector2(50, 28))
			scatter("vx_rf_coop", i, 1, Vector2(48, 26), true)
		"garden":
			for p in scatter("vx_rf_garden", i, 5, Vector2(50, 28)):
				lamps.append(p)
			scatter("vx_rf_skylight", i, 1, Vector2(72, 42))
			scatter("vx_cd_planter", i, 2, Vector2(30, 18))
		"solar":
			for v in range(3):
				for u in range(4):
					put("vx_rf_solar", i, Vector2((rf.r as Rect2i).position.x + 2.6 + u * 3.5, (rf.r as Rect2i).position.y + 5.2 + v * 3.2) * T, Vector2(46, 24), false, 9.0)
			scatter("vx_rf_dish", i, 1, Vector2(26, 20))
		"plant":
			scatter("vx_city_vent", i, 2, Vector2(62, 36))
			scatter("vx_city_ac", i, 4, Vector2(24, 15))
			scatter("vx_rf_tank", i, 1, Vector2(56, 24), true)
			scatter("vx_rf_skylight", i, 1, Vector2(72, 42))
		"loft":
			scatter("vx_rf_coop", i, 3, Vector2(48, 26), true)
			scatter("vx_rf_washing", i, 1, Vector2(92, 8))
			scatter("vx_int_cover_barricade", i, 1, Vector2(32, 14))
		"tank":
			scatter("vx_rf_tank", i, 3, Vector2(56, 24), true)
			scatter("vx_city_ac", i, 2, Vector2(24, 15))
			scatter("vx_rf_solar", i, 1, Vector2(46, 24))
		"tower":
			_tower(i)
			scatter("vx_rf_skylight", i, 1, Vector2(72, 42))
			scatter("vx_int_cover_cases", i, 2, Vector2(26, 20))
			scatter("vx_rf_dish", i, 1, Vector2(26, 20))
		"cable":
			_cable()
			scatter("vx_rf_garden", i, 2, Vector2(50, 28))
			scatter("vx_city_vent", i, 1, Vector2(62, 36))
		"last":
			_landing(i)
	# somewhere to look for gear, and light
	if i in [2, 4, 6, 8, 9]:
		for tries in range(40):
			var r: Rect2i = rf.r
			var p := Vector2(r.position.x + rng.randf_range(1.6, r.size.x - 1.6), r.position.y + rng.randf_range(1.6, r.size.y - 1.6)) * T
			if free_at(p, Vector2(20, 14), str(rf.name)) and not mouths.any(func(mo): return (mo[1] as Vector2).distance_to(p) < 60.0):
				crates.append({"p": p, "rare": false, "open": false})
				solids.append(Rect2(p - Vector2(10, 7), Vector2(20, 14)))
				break
	for mo in mouths:
		if str(mo[0]) == str(rf.name):
			lamps.append(mo[1])
	lamps.append(c)

func _tower(i: int):
	var rf: Dictionary = roofs[i]
	var r: Rect2i = rf.r
	var best := Vector2.INF
	for tries in range(80):
		var p := Vector2(r.position.x + rng.randf_range(3.0, r.size.x - 3.0), r.position.y + rng.randf_range(2.6, r.size.y - 4.0)) * T
		if put("vx_rf_tower", i, p, Vector2(42, 38), false, 20.0):
			best = p
			break
	if best == Vector2.INF:
		return
	towers.append({"p": best, "z": float(rf.z), "base": PI * 0.5, "ph": rng.randf() * TAU, "e": {}, "room": i, "a": PI * 0.5, "seen": 0.0})

func _cable():
	var a: Dictionary = roofs[9]
	var b: Dictionary = roofs[10]
	var ra: Rect2i = a.r
	var rb: Rect2i = b.r
	var y := ra.position.y + 6
	var s := -1 if flip else 1
	var x0 := ra.end.x - 1 if s > 0 else ra.position.x
	while gr.at(x0, y) == Grid.VOID:
		x0 -= s
	var x1 := rb.position.x if s > 0 else rb.end.x - 1
	while gr.at(x1, y) == Grid.VOID:
		x1 += s
	var pa := Vector2(x0 + 0.5, y + 0.5) * T - Vector2(s * 18.0, 0)
	var pb := Vector2(x1 + 0.5, y + 0.5) * T + Vector2(s * 18.0, 0)
	for p: Vector2 in [pa, pb]:
		stand("vx_rf_post", p + Vector2(0, -12), float(a.z), p.y - 12.0)
		solids.append(Rect2(p + Vector2(-20, -28), Vector2(40, 9)))
		lamps.append(p)
	car = {"a": pa + Vector2(s * 48.0, 4), "b": pb - Vector2(s * 48.0, -4), "sa": pa + Vector2(s * 6.0, 6), "sb": pb - Vector2(s * 6.0, -6), "k": 0.0, "to": 0.0, "on": false, "z": float(a.z) + 2.0}
	mouths.append([a.name, pa])
	mouths.append([b.name, pb])

func _landing(i: int):
	var rf: Dictionary = roofs[i]
	var r: Rect2i = rf.r
	var c := Vector2(r.position.x + r.size.x * (0.46 if not flip else 0.54), r.position.y + 8.4) * T
	statics.append(["vx_rf_pad", c, 0.0, RUST_SLOT, float(rf.z) - 0.6, -8000.0 + float(rf.z)])
	ship_p = c
	covers.append(Rect2(c - Vector2(46, 32), Vector2(92, 64)))
	_hut(i)
	var u := -1.0 if flip else 1.0
	put("vx_rf_tarp", i, c + Vector2(-u * 130.0, 118.0), Vector2(84, 30))
	scatter("vx_int_cover_barricade", i, 4, Vector2(32, 14))
	scatter("vx_int_cover_cases", i, 2, Vector2(26, 20))
	scatter("vx_rf_dish", i, 1, Vector2(26, 20))
	for a in range(4):
		lamps.append(c + Vector2.from_angle(PI * 0.25 + a * PI * 0.5) * 88.0)

# ----------------------------------------------------------------- the job

func _job():
	if sv() == "jammers":
		var cut: Array = mission.get("cut", [])
		var masts: Array = HORSE_MASTS if second() else MASTS
		for k in range(masts.size()):
			var i: int = masts[k]
			var p := Vector2.INF
			for tries in range(200):
				var r: Rect2i = roofs[i].r
				var q := Vector2(r.position.x + rng.randf_range(2.0, r.size.x - 2.0), r.position.y + rng.randf_range(2.0, r.size.y - 3.0)) * T
				if free_at(q, Vector2(24, 20), str(roofs[i].name), 13.0) and not mouths.any(func(mo): return (mo[1] as Vector2).distance_to(q) < 50.0):
					p = q
					break
			if p == Vector2.INF:
				p = roofs[i].c
			covers.append(Rect2(p - Vector2(12, 10), Vector2(24, 20)))
			var done: bool = cut.has(k) or cut.has(float(k))
			goals.append({"k": "mast", "name": "the mast on %s" % _the(str(roofs[i].name)), "p": p + Vector2(0, 22), "at": p, "t": 0.0, "done": done, "i": k, "fall": 1.0 if done else 0.0})
		objective = {"kind": "roofs", "p": goals[0].p, "done": left() == 0, "taken": false}
	else:
		objective = {"kind": "roofs", "p": ship_p, "done": false, "taken": false}

func _the(nm: String) -> String:
	return nm.to_lower()

func _gang():
	for i in range(1, roofs.size()):
		var n := int(roofs[i].n) + (int(td().extra) if i % 2 == 0 or i == 10 else 0)
		for k in range(n):
			for tries in range(40):
				var p := _in_place(i)
				if not blocked(p, 7.0) and p.distance_to(player.p) > 300.0:
					_clothe(spawn_enemy(p, i, "" if k == 0 else _role()))
					break
	for tw in towers:
		var e := spawn_enemy(tw.p, int(tw.room), "sniper")
		e.p = tw.p
		e.to = tw.p
		e.perch = TOWER_Z
		e.notice = 0.0
		e.rate = float(e.rate) * 0.75
		tw.e = e
	if sv() != "jammers":
		leader = spawn_enemy(ship_p + Vector2(0, 74), 10, "")
		leader.boss = true
		leader.hp = float(foe.hp) * 3.2 + 45.0 * tier_n()
		leader.max_hp = leader.hp
		leader.dmg = float(foe.dmg) * 1.35
		leader.name = str(mission.get("boss", LEADERS[absi(int(mission.seed)) % LEADERS.size()]))
		leader.notice = 0.0
		g.bosses.fit(leader, mission)
	gang_n = enemies.size()

func _role() -> String:
	var r := roll_role()
	return "" if r == "sniper" else r         # the long rifles are on the towers

## Most of a gang wears what they wear in the street.
func _clothe(e: Dictionary):
	e.notice = 0.0
	if str(e.role) != "" or str(mission.foe) == "guard" or int(e.n) % 4 == 3:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(mission.seed), int(e.n)])
	var who := Folk2.make(Folk2.GANG[r.randi() % Folk2.GANG.size()], r.randi() % 100000)
	e.folk = who
	var armed: Dictionary = who.duplicate()
	armed["gun"] = ["smg", "rifle"][r.randi() % 2] if str(mission.foe) == "bandit" else ["shotgun", "rifle"][r.randi() % 2]
	e.street = armed

func work_t() -> float:
	return CUT_T / g.kith.cut_k()

# -------------------------------------------------------------------- frame

func floor_rise(p: Vector2) -> float:
	if not car.is_empty() and bool(car.on) and p.distance_squared_to(player.p) < 1.0:
		return float(car.z) + 2.0
	for tw in towers:
		if p.distance_squared_to(tw.p) < 4.0:
			return float(tw.z) + TOWER_Z
	return super(p)

func step_player(dt: float):
	super(dt)
	if not car.is_empty() and bool(car.on):
		player.p = car_at()

func car_at() -> Vector2:
	return (car.a as Vector2).lerp(car.b, float(car.k))

func _step_car(dt: float):
	if car.is_empty():
		return
	var l: float = (car.a as Vector2).distance_to(car.b)
	var was := float(car.k)
	car.k = move_toward(was, float(car.to), dt * RIDE_V / l)
	if bool(car.on) and was != float(car.k) and is_equal_approx(float(car.k), float(car.to)):
		car.on = false
		player.p = clear_spot(car.sa if float(car.k) < 0.5 else car.sb)
		player.roll = 0.0
		g.audio.play("clamp", Vector2.ZERO, -4.0)

func step_mission(dt: float):
	super(dt)
	_step_car(dt)
	_step_towers(dt)
	_step_falls(dt)
	_step_leader(dt)
	var w := nearest_way()
	if not w.is_empty():
		exit_p = w.p
	for q in goals:
		if bool(q.done) and float(q.fall) < 1.0:
			q.fall = minf(1.0, float(q.fall) + dt * 0.9)
			if float(q.fall) >= 1.0:
				shake = maxf(shake, 0.5)
				acts.smoke((q.at as Vector2) + Vector2(58.0, 0), 20.0, 0.8)
				g.audio.play("explode", Vector2.ZERO, -12.0)
	var fight := enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("surrendered", false))
	music_heat = 3.0 if spool >= 0.0 else (2.0 if fight else (0.0 if objective.done else 1.0))

## The far roofs send three over once a fight has gone on a while.
func _step_alarm(dt: float):
	if called or objective.done:
		return
	var hot := enemies.any(func(e): return not e.dead and str(e.state) == "fight" and float(e.get("stagger", 0.0)) <= 0.0 and not e.get("surrendered", false))
	call_t = call_t + dt * CALL / HOLD if hot else maxf(0.0, call_t - dt)
	if call_t < CALL:
		return
	called = true
	var far: Array = enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and not e.has("perch") and not e.boss)
	far.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	var n := mini(far.size(), 2 + tier_n() / 2)
	for k in range(n):
		far[k].state = "fight"
		far[k].hunt = true
	if n > 0:
		g.audio.play("alert", Vector2.ZERO, -6.0)
		g.notify("They've whistled for help: %s coming over the planks" % ("one more is" if n == 1 else "%d more are" % n), Color("#ff6b4a"))

func raise_alarm():
	for e in enemies:
		if not e.dead and (e.p as Vector2).distance_to(player.p) < 520.0:
			e.state = "fight"

# ------------------------------------------------------------- the lookouts

func pool_at(tw: Dictionary) -> Vector2:
	return (tw.p as Vector2) + Vector2.from_angle(float(tw.a)) * LAMP_R * float(tw.get("far", 1.0)) * float(WEATHER[weather])

func _step_towers(dt: float):
	for tw in towers:
		var e: Dictionary = tw.e
		if e.is_empty() or e.dead or e.get("surrendered", false):
			continue
		if str(e.state) == "patrol":
			tw.a = float(tw.base) + (t * 0.32 + float(tw.ph)) * (1.0 if tw.ph > PI else -1.0)
			tw.far = 0.8 + 0.32 * sin(t * 0.5 + float(tw.ph))
			e.face = float(tw.a)
			var hit: bool = pool_at(tw).distance_to(player.p) < POOL_R and t > GRACE and not tricks.hidden() and los(tw.p, player.p)
			if hit:
				if float(tw.seen) <= 0.0:
					g.audio.play("tick", Vector2.ZERO, -2.0)
				tw.seen = float(tw.seen) + dt / POOL_T
				tw.a = lerp_angle(float(tw.a), ((player.p as Vector2) - (tw.p as Vector2)).angle(), 0.5)
			else:
				tw.seen = maxf(0.0, float(tw.seen) - dt)
			if float(tw.seen) >= 1.0:
				e.state = "fight"
				e.notice = 1.0
				alert_near(tw.p, 330.0)
				g.audio.play("alert", Vector2.ZERO, -4.0)
				g.notify("The lookout has you in the light: everyone near heard the shout", Color("#ff6b4a"))
		else:
			# it stays on you while they can see you
			var d: Vector2 = (player.p as Vector2) - (tw.p as Vector2)
			tw.a = turn(float(tw.a), d.angle(), dt, 5.0)
			tw.far = clampf(d.length() / (LAMP_R * float(WEATHER[weather])), 0.3, 2.0)

func visible_to(e: Dictionary) -> bool:
	return false if e.has("perch") else super(e)

func step_enemy(e: Dictionary, dt: float):
	if e.has("falling"):
		return
	if e.has("perch") and str(e.state) == "patrol" and not alarm:
		e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
		return
	super(e, dt)
	if e.has("perch") and not e.dead:
		for tw in towers:
			if is_same(tw.e, e):
				e.p = tw.p

## A lookout who is hit comes down at the foot of the ladder.
func leave_body(e: Dictionary):
	if e.has("perch"):
		var top: Vector2 = e.p
		e.p = clear_spot(top + Vector2(0, 34))
		acts.smoke(e.p, 8.0, 0.5)
	super(e)

# ---------------------------------------------------------------- the planks

## Can the work still be done, and is there still a lift, without this one?
func can_kick(pl: Dictionary) -> bool:
	if bool(pl.cut) or (pl.tiles as Array).has(Vector2i((player.p / T).floor())):
		return false
	var held := {}
	for q: Vector2i in pl.tiles:
		held[q] = gr.kind[q.y * mw + q.x]
		gr.kind[q.y * mw + q.x] = Grid.VOID
	var got := reach_from(player.p)
	for q in held:
		gr.kind[q.y * mw + q.x] = held[q]
	var need: Array = []
	if not objective.done:
		if sv() == "jammers":
			for q in goals:
				if not bool(q.done):
					need.append(q.p)
		else:
			need.append(leader.p if not leader.is_empty() and not leader.dead else ship_p + Vector2(0, 60))
	for a in allies:
		need.append(a.p)
	for p in need:
		if not got.has(Vector2i((p as Vector2) / T)):
			return false
	return way_out.any(func(w): return got.has(Vector2i((w.p as Vector2) / T)))

## Every tile you can get to from p, the cable car included.
func reach_from(p: Vector2) -> Dictionary:
	var q := Vector2i((p / T).floor())
	var got: Dictionary = gr.reach(q.x, q.y)
	if not car.is_empty():
		var a := Vector2i((car.sa as Vector2) / T)
		var b := Vector2i((car.sb as Vector2) / T)
		if got.has(a) != got.has(b):
			got.merge(gr.reach(b.x, b.y) if got.has(a) else gr.reach(a.x, a.y))
	return got

func kick(pl: Dictionary):
	pl.cut = true
	var near_end: Vector2 = pl.ends[0] if (pl.ends[0] as Vector2).distance_to(player.p) < (pl.ends[1] as Vector2).distance_to(player.p) else pl.ends[1]
	acts.play("swing", near_end)
	g.audio.play("clamp", Vector2.ZERO)
	shake = maxf(shake, 0.35)
	for q: Vector2i in pl.tiles:
		gr.kind[q.y * mw + q.x] = Grid.VOID
		tiles.erase(q)
	falls.append({"pl": pl, "z": 0.0, "v": 10.0, "t": 0.0, "pivot": pl.ends[1] if near_end == pl.ends[0] else pl.ends[0]})
	var n := 0
	for e in enemies:
		if not e.dead and (pl.tiles as Array).has(Vector2i(((e.p as Vector2) / T).floor())):
			e.falling = true
			e.dead = true
			n += 1
			falls.append({"e": e, "z": 0.0, "v": 0.0, "t": 0.0, "z0": float(pl.z)})
	for p in pl.ends:
		stand("vx_rf_plank_end", (p as Vector2) + Vector2(4.0 if p == pl.ends[0] else -4.0, 0), float(pl.z), (p as Vector2).y)
		props.back()[2] = 0.0 if p == pl.ends[0] else PI
	build_nav()
	for e in enemies:
		e.erase("path")
	g.notify("The plank is gone: they'll have to go round" if n == 0 else ("One of them went down with it" if n == 1 else "%d of them went down with it" % n), Color("#8fe07a"))

func _step_falls(dt: float):
	for f in falls:
		f.t = float(f.t) + dt
		f.v = float(f.v) + 420.0 * dt
		f.z = float(f.z) + float(f.v) * dt
	falls = falls.filter(func(f): return float(f.z) < 420.0)

# --------------------------------------------------------------- the leader

func _step_leader(dt: float):
	if leader.is_empty() or dead or gone:
		return
	if leader.dead:
		if spool >= 0.0:
			spool = -1.0
			g.notify("Their ship powers down with nobody to fly it", Color("#8fe07a"))
		return
	if sv() != "bounty" or objective.done:
		return
	if not leader.get("runs", false):
		if float(leader.hp) < float(leader.max_hp) * HURT_AT:
			leader.runs = true
			spool = SPOOL
			g.audio.play("launch", Vector2.ZERO, -4.0)
			g.combat.alert("%s is running for the ship: %d seconds until it lifts" % [str(leader.name), int(SPOOL)], Color("#ff6a5a"), true, "Runner")
		return
	spool -= dt
	if spool <= 0.0:
		gone = true
		leader.dead = true
		leader.escaped = true
		over_t = 0.0
		covers = covers.filter(func(c): return not (c as Rect2).has_point(ship_p))
		fail_objective("%s got away over the rooftops" % str(leader.name))

func check_objective():
	if objective.done or gone or SiteOffer.holds(self):
		return
	if sv() == "jammers":
		return                       # _finish() says when
	if leader.is_empty() or not leader.dead:
		return
	if sv() == "gang" and down_n() < need_n():
		return
	objective.done = true
	g.audio.play("contract", Vector2.ZERO)
	for e in enemies:
		if not e.dead and not e.get("surrendered", false):
			surrender(e, false)
	g.notify("%s is down and the rest throw their guns away. Take either lift" % str(leader.name), Color("#8fe07a"))

func down_n() -> int:
	return enemies.filter(func(e): return e.dead or e.get("surrendered", false)).size()

func need_n() -> int:
	return ceili(gang_n * 0.5)

func _finish(q: Dictionary):
	q.done = true
	q.on = false
	var cut: Array = mission.get("cut", [])
	cut.append(int(q.i))
	mission["cut"] = cut
	alert_near(q.p, 260.0)
	g.audio.play("clamp", Vector2.ZERO)
	if left() > 0:
		g.notify("Mast down: %d to go" % left(), Color("#ffb347"))
		return
	objective.done = true
	g.audio.play("contract", Vector2.ZERO)
	g.notify("The last mast is down and the band is clear. Take either lift", Color("#8fe07a"))

# ---------------------------------------------------------- near, use, text

func update_near():
	if not car.is_empty() and bool(car.on):
		near = null
		prompt = ""
		return
	super()
	if near is Dictionary and not str(near.kind) in ["exit", "warbase"]:
		return
	if near is Dictionary and str(near.kind) == "warbase":
		return
	if not car.is_empty():
		for k in range(2):
			var s: Vector2 = car.sa if k == 0 else car.sb
			if (player.p as Vector2).distance_to(s) < 34.0:
				var here := absf(float(car.k) - k) < 0.01
				near = {"kind": "car", "k": k, "at": s}
				prompt = g.controls.prompt("interact") + " Ride the cable car (no cover)" if here else ("The cable car is on its way" if float(car.to) == float(k) else g.controls.prompt("interact") + " Call the cable car")
				return
	for pl in planks:
		if bool(pl.cut):
			continue
		for p: Vector2 in pl.ends:
			if (player.p as Vector2).distance_to(p) < KICK_R and can_kick_soon(pl):
				near = {"kind": "plank", "pl": pl, "at": p}
				prompt = g.controls.prompt("interact") + " Kick the plank away"
				return

func can_kick_soon(pl: Dictionary) -> bool:
	if t - float(pl.get("asked", -9.0)) > 0.4:
		pl.asked = t
		pl.ok = can_kick(pl)
	return bool(pl.ok) and not (pl.tiles as Array).has(Vector2i((player.p / T).floor()))

func interact():
	if near is Dictionary:
		match str(near.kind):
			"plank":
				if can_kick(near.pl):
					kick(near.pl)
				return
			"car":
				if absf(float(car.k) - int(near.k)) < 0.01:
					car.on = true
					car.to = 1.0 - float(near.k)
					g.audio.play("launch", Vector2.ZERO, -8.0)
				else:
					car.to = float(near.k)
					g.audio.play("tick", Vector2.ZERO)
				return
	super()

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Take the lift down" if objective.done else " Take the lift down (the job stays open)")

func goal_prompt(q: Dictionary) -> String:
	return "Cutting the mast down  %d%%" % int(100.0 * float(q.t) / work_t()) if working else g.controls.prompt("interact") + " Cut the mast down"

func objective_text() -> String:
	if gone:
		return "They got away. Take either lift down"
	if objective.done:
		return "Done: take either lift down to the street"
	if sv() == "jammers":
		var q := next_goal()
		return "Cut down the jammers: %d of %d. Nearest: %s, %d m" % [goals.size() - left(), goals.size(), str(q.name), int((q.p as Vector2).distance_to(player.p) / 10.0)]
	if spool >= 0.0:
		return "%s is at the ship: %d s until it lifts" % [str(leader.name), ceili(spool)]
	if leader.dead:
		return "%s is down. Break the gang: %d of %d" % [str(leader.name), down_n(), need_n()]
	var unseen := "" if enemies.any(func(e): return str(e.state) == "fight" and not e.dead) else ". They don't know you're here"
	return "Take down %s, on the last roof by a ship%s" % [str(leader.name), unseen]

func next_goal() -> Dictionary:
	var q: Dictionary = goals[0]
	for x in goals:
		if not bool(x.done) and (bool(q.done) or (x.p as Vector2).distance_to(player.p) < (q.p as Vector2).distance_to(player.p)):
			q = x
	return q

func feed_suit():
	super()
	if suit == null:
		return
	var seen := enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("surrendered", false))
	suit.set_place(str(mission.name), "%s  ·  %s%s" % [place_now(), "they know you're here" if seen else "unseen", {"clear": "", "rain": "  ·  rain", "fog": "  ·  fog"}[weather]])
	if near is Dictionary and str(near.kind) in ["plank", "car"]:
		suit.set_prompt(prompt, world.position + ((near.at as Vector2) - Vector2(0, 30.0 + floor_rise(near.at) * vox.view_tan)) * world.scale)

func place_now() -> String:
	var q := Vector2i((player.p / T).floor())
	var nm: String = gr.place(q.x, q.y)
	return nm if nm != "" else str(mission.site)

# -------------------------------------------------------------------- light

func lamp_light(i: int, _p: Vector2) -> Array:
	match i % 4:
		0:
			return [InteriorLight.WARM, 1.0, 3.8]
		1:
			return [NEON[neon(0)], 0.7, 3.6]
		2:
			return [InteriorLight.SOFT, 0.7, 3.4]
	return [NEON[neon(1)], 0.6, 3.4]

func paint_light(lm):
	for i in range(roofs.size()):
		if i % 3 == 2:
			continue
		var c: Color = NEON[neon(i)]
		for q in tiles:
			if gr.place(q.x, q.y) != str(roofs[i].name) or gr.at(q.x, q.y + 1) != Grid.VOID:
				continue
			var p := (Vector2(q) + Vector2(0.5, 1.0)) * T
			lm.strip(p - Vector2(T * 0.5, 0), p + Vector2(T * 0.5, 0), T * 0.9, c, 0.42)
	if ship_p != Vector2.INF:
		lm.pool(ship_p, T * 6.5, Color(1.0, 0.8, 0.55), 0.7)
	for w in way_out:
		lm.pool(w.p, T * 3.0, Color(0.4, 0.9, 1.0), 0.9)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	for pl in planks:
		if not bool(pl.cut):
			_draw_plank(v, pl, 0.0)
	for f in falls:
		if f.has("pl"):
			_draw_plank(v, f.pl, float(f.z), f.pivot)
		else:
			deck_z = -float(f.z)
			var e: Dictionary = f.e
			e.hit = 0.0
			e.moving = true
			e.walk = float(e.walk) + 6.0
			draw_enemy(v, e)
			deck_z = 0.0
	if not car.is_empty():
		var p := car_at()
		if visible_at(p, 120.0):
			v.put("vx_rf_car", p, 0.0, 1.0, z0, float(car.z) - v.rise.call(p) if v.rise.is_valid() else float(car.z), p.y - 6.0)
			v.add_light(p, float(car.z) + 40.0, 120.0, Color(1.0, 0.45, 0.85), 0.8)
	for tw in towers:
		if not visible_at(tw.p, 160.0):
			continue
		var lp: Vector2 = (tw.p as Vector2) + Vector2.from_angle(float(tw.a)) * 13.0
		v.put("vx_rf_lamp", lp, float(tw.a), 0.8, z0, float(tw.z) + TOWER_Z + 2.0 - floor_rise(lp), (tw.p as Vector2).y + 20.0)
	for tw in towers:
		if not tw.e.is_empty() and not tw.e.dead and not tw.e.get("surrendered", false):
			var q := pool_at(tw)
			if visible_at(q, 90.0):
				v.add_light(q, floor_rise(q) + 26.0, 105.0, Color(1.0, 0.97, 0.85), 1.7)
	if ship_p != Vector2.INF and (not gone or over_t < 4.0) and visible_at(ship_p, 260.0):
		_draw_ship(v)
	for q in goals:
		var p: Vector2 = q.at
		if visible_at(p, 140.0):
			var up := float(q.fall)
			if up < 1.0 and up <= 0.0:
				v.put("vx_rf_mast", p, 0.0, 1.0, z0, 0.0, p.y + 9.0)
				v.add_light(p, floor_rise(p) + 100.0, 80.0, Color(1.0, 0.25, 0.3), 0.5 + 0.5 * sin(t * 4.0))
			else:
				v.put("vx_rf_mast_cut", p, 0.0, 1.0, z0, 0.0, p.y + 9.0)
				var ang := up * up * PI * 0.5
				for k in range(1, 9):
					var d := 14.0 + k * 11.0
					var at := p + Vector2(sin(ang) * d, 0)
					v.put("vx_int_rail_side", at, PI * 0.5, 0.5, tint(RUST_SLOT), 6.0 + cos(ang) * d + floor_rise(p) - floor_rise(at), p.y + 10.0)

func _draw_plank(v, pl: Dictionary, fall: float, pivot := Vector2.INF):
	var span: float = (pl.ends[0] as Vector2).distance_to(pl.ends[1])
	for i in range(0, (pl.tiles as Array).size(), 2):
		var q: Vector2i = pl.tiles[i]
		var p := Vector2(q.x + 0.5, q.y + 1.0) * T
		if not visible_at(p, 60.0):
			continue
		# the kicked end goes first
		var k := 1.0 if pivot == Vector2.INF else 0.25 + 0.75 * absf(p.x - pivot.x) / maxf(1.0, span)
		var z := float(pl.z) - fall * k - 1.0
		v.put("vx_rf_plank" + ("" if q.x % 2 == 0 else "_v2"), p, 0.0, 1.0, Color(0, 0, 0, 1), z - (v.rise.call(p) if v.rise.is_valid() else 0.0), -7000.0 + p.y if fall < 40.0 else -12000.0)

func _draw_ship(v):
	var up := 0.0
	if gone:
		over_t += get_process_delta_time()
		up = over_t * over_t * 70.0
	elif spool >= 0.0:
		up = (1.0 - spool / SPOOL) * 5.0 + sin(t * 17.0) * 0.6
	var nm := str(SHIPS.get(str(mission.foe), SHIPS.bandit))
	var a := PI if not flip else 0.0
	v.put(nm, ship_p, a, 1.0, tint(RUST_SLOT), 12.0 + up, ship_p.y + 30.0)
	if spool >= 0.0 or gone:
		v.add_light(ship_p, floor_rise(ship_p) + 6.0, 170.0, Color(0.5, 0.8, 1.0), 1.2 + 0.5 * sin(t * 30.0))
	else:
		v.add_light(ship_p + Vector2(0, 36), floor_rise(ship_p) + 30.0, 120.0, Color(1.0, 0.8, 0.5), 0.8)

func draw_enemy(v, e: Dictionary):
	if e.has("street") and not e.get("surrendered", false):
		var gz := ground_lift(e.p) - (4.0 if float(e.get("scared", 0.0)) > 0.0 else 0.0)
		var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
		Folk2.draw(v, e.street, p, float(e.face), gz, e.p.y + 0.1, float(e.walk), bool(e.moving), "", "", 0.0, 0.6 * float(e.hit))
		return
	super(v, e)

func draw_goal(v, q: Dictionary):
	if not bool(q.done):
		v.add_light(q.p, floor_rise(q.p) + 18.0, 70.0, Color(1.0, 0.3, 0.3).lerp(Color(1.0, 0.8, 0.4), float(q.t) / work_t()), 0.8 + 0.3 * sin(t * 5.0))
		if working and bool(q.get("on", false)):
			for k in range(3):
				acts.spark(v, {"p": (q.p as Vector2) + Vector2(rng.randf_range(-8, 8), -10), "t": 0.3, "col": Color(1.0, 0.7, 0.3)})

func draw_fx():
	_draw_beams()
	_draw_wire()
	super()

func up_at(p: Vector2, h: float) -> Vector2:
	return p - Vector2(0, (h + floor_rise(p)) * vox.view_tan)

func _draw_wire():
	if car.is_empty():
		return
	var s := signf((car.b as Vector2).x - (car.a as Vector2).x)
	var z: float = (float(car.z) + 72.0) * vox.view_tan
	var a: Vector2 = (car.a as Vector2) - Vector2(s * 48.0, z)
	var b: Vector2 = (car.b as Vector2) + Vector2(s * 48.0, -z)
	var c: Vector2 = car_at() - Vector2(0, z - 5.0)
	fx_node.draw_line(a, c, Color(0.1, 0.1, 0.14, 0.95), 1.6)
	fx_node.draw_line(c, b, Color(0.1, 0.1, 0.14, 0.95), 1.6)

## The searchlights: a soft beam from the deck to the pool on the roofs.
func _draw_beams():
	for tw in towers:
		var e: Dictionary = tw.e
		if e.is_empty() or e.dead or e.get("surrendered", false):
			continue
		var q := pool_at(tw)
		if not visible_at(tw.p, 60.0) and not visible_at(q, 60.0):
			continue
		var a: Vector2 = (tw.p as Vector2) + Vector2.from_angle(float(tw.a)) * 16.0 - Vector2(0, (float(tw.z) + TOWER_Z + 9.0) * vox.view_tan)
		var b := up_at(q, 0.0)
		var hot := clampf(float(tw.seen), 0.0, 1.0) if str(e.state) == "patrol" else 1.0
		var col := Color(1.0, 0.96, 0.82).lerp(Color(1.0, 0.45, 0.3), hot)
		var n := (b - a).normalized().orthogonal()
		for k in [1.0, 0.62]:
			fx_node.draw_polygon(PackedVector2Array([a - n * 2.0, a + n * 2.0, b + n * POOL_R * k, b - n * POOL_R * k]),
				PackedColorArray([Color(col, 0.3), Color(col, 0.3), Color(col, 0.05), Color(col, 0.05)]))
		fx_node.draw_set_transform(b, 0.0, Vector2(1.0, 1.0))
		fx_node.draw_circle(Vector2.ZERO, POOL_R, Color(col, 0.13))
		fx_node.draw_circle(Vector2.ZERO, POOL_R * 0.7, Color(col, 0.1))
		fx_node.draw_set_transform(Vector2.ZERO)
