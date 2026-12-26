extends RefCounted
## A planet outpost's day (scene.day on surface.gd, as city_day.gd is a
## city's; the same clock, stations/routines.gd):
##   - People leave their houses in the morning and work at what the town lives
##     by: TRADES says what is done at each thing that stands about (they dig at
##     a peat stack, hammer at an anchor, reach up to a drying rack), and they
##     carry goods from the stacks to the ore buyer, the stores and the pad.
##     Where there is little of that they mend the houses.
##   - In the evening they stand about the middle of town and by the stores,
##     then sit out at their own door, and by night most are indoors. Where the
##     work never stops (LATE) half of them do it at night.
##   - Guards walk from lamp to lamp, officers with a torch after dark.
##   - The light goes down, warm at first, and the lamps come up.
##
## Everyone finds the way on one grid of the map (_grid()): roads are cheap,
## open ground dear, and a ledge can't be crossed but by its ramp. Nobody
## appears or goes while you are looking. There is no day while a job is on.

const Routines := preload("res://src/stations/routines.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const NightOps := preload("res://src/planets/night_ops.gd")
const T := 24.0

## What is done at a thing, by how its model's name starts. `goods` is picked
## up there and carried off.
const TRADES := {
	"dig": ["vx_ob_peatstack", "vx_ob_clinkerheap", "vx_ob_tailheap", "vx_wd_heap", "vx_ob_barrow", "vx_ob_rockerbox", "vx_ob_settler", "vx_ob_reedbed", "vx_ob_clamp", "vx_ob_sluice", "vx_ob_coalsacks", "vx_ob_trough"],
	"hammer": ["vx_ob_chainbed", "vx_ob_chainheap", "vx_ob_anchor", "vx_ob_stoneblock", "vx_ob_taptree", "vx_ob_icetrain", "vx_ob_bushplane", "vx_ob_cordwood", "vx_ob_logstack", "vx_st_logs", "vx_ob_drywall", "vx_ter_debris",
		"vx_int_clut_junk", "vx_ob_roadtruck", "vx_ob_mirror", "vx_cd_barge"],
	"tend": ["vx_st_beds", "vx_ob_growtunnel", "vx_ob_hothouse", "vx_ob_dyevat", "vx_ob_shadebed", "vx_ob_datemat", "vx_ob_fibrerow", "vx_ob_ropecoil", "vx_ob_ropewalk", "vx_ob_punt", "vx_ob_resinpails", "vx_ob_kiln", "vx_ob_trommel",
		"vx_cd_planter", "vx_int_clut_pipes", "vx_int_clut_cables", "vx_ob_rail"],
	"reach": ["vx_st_line", "vx_ob_clothline", "vx_ob_dryrack", "vx_ob_potrack", "vx_ob_hankrack", "vx_ob_fishrack", "vx_ob_vinerow", "vx_ob_datepalm", "vx_ob_liftnet", "vx_ter_solar"],
	"type": ["vx_ob_pumps", "vx_ob_cooler", "vx_ob_wellhead", "vx_ob_scalehouse", "vx_ob_cementsilo", "vx_ob_derrick", "vx_hs_", "vx_ter_mast", "vx_ter_tanks", "vx_ob_dish", "vx_st_tank", "vx_wd_rig", "vx_wd_belt", "vx_wd_tower", "vx_wd_fumarole", "vx_ob_gaspipe",
		"vx_ob_stormrod", "vx_om_", "vx_cd_stall", "vx_st_well"],
	"goods": ["vx_int_crates", "vx_int_clut_barrels", "vx_int_clut_sacks", "vx_int_clut_canisters", "vx_ob_boxstack", "vx_ob_woolbale", "vx_ob_claycart", "vx_ob_peatcart", "vx_ob_barrels", "vx_cd_stack"]}
const LATE := ["soot", "cutpurse", "driftbone", "null", "clinker", "tidecaul", "slagheap"]
const WORKERS := ["engineer", "dockhand", "flannel", "overalls"]     # who has the poses (folk.py LABOUR)
const LOOSE := 4                  # people left to stroll and stop to talk (city_company.gd)
const PATCH := 420.0              # how far from their first job of the day they take the next
const SPEED := 34.0
const LADEN := 25.0
const DARK := Color(0.33, 0.39, 0.6)         # the ground at night
const DUSK := Color(1.1, 0.86, 0.7)          # ... and with the sun low
const GLOW := 1.5

var s                             # the scene
var g
var clock                         # g.routines
var mix := {}
var grid := AStarGrid2D.new()
var spots: Array = []             # {p, face, act, taken}
var goods: Array = []
var drops: Array = []             # where goods go
var squares: Array = []           # where people stand in the evening
var mid := Vector2.ZERO
var beats: Array = []             # lamps, for the guards
var folk: Array = []              # everybody with a routine, about or not
var loose: Array = []
var late := false
var tick := 0.0
var sun := -1.0                   # 1 by day, 0 at night
var low := 0.0                    # the sun near the ground
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene
	g = s.g
	clock = g.routines
	rng.seed = int(s.site.get("seed", 1)) ^ 0x4b1d
	late = str((s.map.get("place", {}) as Dictionary).get("name", "")) in LATE
	mix = Neighbours.mix(g, int(g.db.system_of(int(g.sites.planet_of(s.site)))))
	for room in [11.0, 8.5, 6.0]:           # the widest berth round things that leaves the town in one piece
		_grid(room)
		_places()
		if drops.size() > 3 and spots.size() + goods.size() > 7:
			break
	_people()
	_pools()
	settle()

func hour() -> float:
	return clock.hour()

# ----------------------------------------------------------------- the place

## Where people can walk. What two tiles can't be walked between is shut by
## closing one of them, off the road if there is a choice.
func _grid(room: float):
	var m: Dictionary = s.map
	grid.region = Rect2i(0, 0, Gen.W, Gen.H)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for i in range(Gen.W * Gen.H):
		var c := Vector2i(i % Gen.W, i / Gen.W)
		if m.block[i] != 0:
			grid.set_point_solid(c)
		elif int(m.surf[i]) == 0:
			grid.set_point_weight_scale(c, 2.5)
	for r: Rect2 in s.solids:
		var q := r.grow(room)
		var a := Gen.tile_of(q.position + Vector2(T, T) * 0.5).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))       # tiles whose middle is in it
		var b := Gen.tile_of(q.end - Vector2(T, T) * 0.5).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))
		if b.x >= a.x and b.y >= a.y:
			grid.fill_solid_region(Rect2i(a, b - a + Vector2i.ONE))
	for y in range(Gen.H - 1):
		for x in range(Gen.W - 1):
			var i := y * Gen.W + x
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var j: int = i + d.x + d.y * Gen.W
				if m.lv[i] == m.lv[j] and m.ramp[i] == 0 and m.ramp[j] == 0 and not m.get("span", {}).has(i) and not m.get("span", {}).has(j):
					continue
				var a := Vector2i(x, y)
				if grid.is_point_solid(a) or grid.is_point_solid(a + d) or (Gen._walk_step(m, a, a + d) and Gen._walk_step(m, a + d, a)):
					continue
				var keep: bool = m.ramp[j] == 0 and (m.ramp[i] != 0 or int(m.surf[i]) != 0)
				grid.set_point_solid(a + d if keep else a)

func _open(p: Vector2) -> bool:
	var c := Gen.tile_of(p)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c) and not s.blocked(p, 6.0)

## The middle of the nearest open tile, or INF.
func _by(p: Vector2, far := 4) -> Vector2:
	var c := Gen.tile_of(p)
	var best := Vector2.INF
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var q := (Vector2(c + Vector2i(x, y)) + Vector2(0.5, 0.5)) * T
			if q.distance_squared_to(p) < best.distance_squared_to(p) and _open(q):
				best = q
	return best

## The way there, corners only ([] if there is none).
func way(a: Vector2, b: Vector2) -> Array:
	var from := _by(a, 2)
	if from == Vector2.INF or not _open(b):
		return []
	var ids := grid.get_id_path(Gen.tile_of(from), Gen.tile_of(b))
	if ids.is_empty():
		return []
	if ids.size() == 1:
		return [b]
	var out: Array = []                  # by the middles of the first tile and the last: a straight line could cut a corner
	for i in range(ids.size()):
		if i == 0 or i == ids.size() - 1 or ids[i] - ids[i - 1] != ids[i + 1] - ids[i]:
			out.append((Vector2(ids[i]) + Vector2(0.5, 0.5)) * T)
	out.append(b)
	return out

func _places():
	var home := _by(s.map.spawn, 6)          # what you can walk to from your ship, they can
	if home == Vector2.INF:
		return
	mid = s.map.place.focus if s.map.has("place") else s.map.focus
	for l in [spots, goods, drops, squares, beats]:
		l.clear()
	var things: Array = s.map.props.map(func(pr): return [pr[0], pr[1], pr[5] if pr.size() > 5 else Vector2.ZERO])
	for k in s.map.get("marks", []):
		if k.has("model") and not k.has("up"):
			things.append([k.model, k.p, Vector2(44, 26) * float(k.sc)])
	for q in things:
		var act := _act(str(q[0]))
		if act == "":
			continue
		var sz: Vector2 = q[2] if q[2] != Vector2.ZERO else Vector2(30, 16)
		var at: Vector2 = q[1]
		var big := str(q[0]).begins_with("vx_om_")      # a landmark: whatever room there is before it
		for o: Vector2 in [Vector2(0, sz.y * 0.5 + 12.0), Vector2(sz.x * 0.5 + 12.0, 4.0), Vector2(-sz.x * 0.5 - 12.0, 4.0)]:
			var p := at + o
			if big and not _open(p):
				p = _by(p, 5)
			if p == Vector2.INF or not _open(p) or way(home, p).is_empty():
				continue
			(goods if act == "goods" else spots).append({"p": p, "face": (at - p).angle() if big else (-o).angle(), "act": act, "taken": null})
			if act == "goods" or spots.size() % 3:
				break                      # now and then there is room for a second pair of hands
	# little to do here: houses always want mending
	for q in things:
		if spots.size() < 14 and str(q[0]).begins_with("vx_oh_"):
			var side: float = 1.0 if spots.size() % 2 else -1.0
			var p: Vector2 = q[1] + Vector2(side * (q[2].x * 0.5 + 13.0), q[2].y * 0.2)
			if _open(p) and not way(home, p).is_empty():
				spots.append({"p": p, "face": PI if side > 0.0 else 0.0, "act": "hammer" if spots.size() % 3 else "reach", "taken": null})
	for k in s.kiosks:
		if str(k.kind) in ["sf_trade", "sf_fuel", "sf_workshop"]:
			_add(drops, k.p + Vector2(22, 22), home)
	for st in s.map.get("stores", []):
		var sz := Vector2(Gen.flagship().size(str(st.kind)))
		var door := (Vector2(st.o) + Vector2(sz.x * 0.5, sz.y + 1.6)) * T
		_add(drops, door + Vector2(-40, 0), home)
		_add(squares, door + Vector2(46, 10), home)
	_add(drops, s.ship_pad.c + Vector2(-150, 40), home)
	_add(squares, mid, home)
	for l in s.map.lamps:
		_add(beats, l + Vector2(16, 14), home)

func _add(to: Array, p: Vector2, from: Vector2):
	var q := _by(p)
	if q != Vector2.INF and (q == from or not way(from, q).is_empty()):
		to.append(q)

static func _act(model: String) -> String:
	for a in TRADES:
		for m in TRADES[a]:
			if model.begins_with(m):
				return a
	return ""

# ----------------------------------------------------------------- the people

func _people():
	var here := 0
	for i in range(s.npcs.size()):
		var n: Dictionary = s.npcs[i]
		if n.has("mate_key") or n.has("says"):
			continue
		var job: String = str(n.folk.job) if str(n.model) == "folk" else "plate"
		var kind := "watch" if job in ["plate", "officer"] else ("work" if job in WORKERS and not (spots.is_empty() and goods.is_empty()) else "stroll")
		if kind == "stroll" and here < LOOSE:
			here += 1
			loose.append(n)
			continue
		var home := _by(n.p, 3)
		if home == Vector2.INF:
			continue
		var night := late and kind == "work" and i % 2 == 0
		var up: float = 6.0 + Folk.dice(n.folk, 3) * 1.6
		var bed: float = 21.5 + Folk.dice(n.folk, 4) * 3.0
		n["rt"] = {"kind": kind, "home": home, "at": "home", "path": [], "t": 0.0, "act": "", "load": false, "spot": null, "patch": null,
			"up": fposmod(up + (12.0 if night else 0.0), 24.0), "off": fposmod(up + 11.0 + (12.0 if night else 0.0), 24.0), "bed": fposmod(bed + (12.0 if night else 0.0), 24.0)}
		if kind == "watch" and i % 3 == 0:
			n.rt["owl"] = true               # never off duty: somebody has to be up
		folk.append(n)

func _awake(n: Dictionary) -> bool:
	return n.rt.has("owl") or Routines.within(hour(), n.rt.up, n.rt.bed)

func _working(n: Dictionary) -> bool:
	return n.rt.has("owl") or Routines.within(hour(), n.rt.up, n.rt.off)

## Everyone where the hour has them, at once.
func settle():
	for n in folk:
		_leave(n)
		n.rt.path = []
		n.rt.load = false
		n.p = n.rt.home
		if not _awake(n):
			_hide(n)
			continue
		_show(n)
		_next(n)
		if not n.rt.path.is_empty():
			n.p = n.rt.path[-1]
			n.rt.path = []
			_arrived(n)
			n.rt.t = rng.randf() * float(n.rt.t)
	for n in loose:
		_bed(n, true)
	_light()

func step(dt: float):
	tick -= dt
	if tick > 0.0:
		return
	tick = 0.25
	_light()
	for n in folk:
		if str(n.rt.at) == "home":
			if _awake(n) and _unseen(n.rt.home):
				n.p = n.rt.home
				n.rt.t = rng.randf() * 4.0
				n.rt.at = "door"
				_show(n)
		elif str(n.rt.at) == "door" and not _awake(n) and _unseen(n.p):
			_hide(n)
	for n in loose:
		_bed(n, false)

func _bed(n: Dictionary, now: bool):
	var asleep := not Routines.within(hour(), 6.5, 22.5)
	if asleep == bool(n.get("abed", false)) or (not now and not _unseen(n.p)):
		return
	n["abed"] = asleep
	if asleep:
		load("res://src/stations/circle.gd").leave(n)
		_drop(n)
	else:
		s.npcs.append(n)

func _unseen(p: Vector2) -> bool:
	return not s.visible_at(p - Vector2(0, s.ground_lift(p) * s.vox.view_tan), 46.0)

func _show(n: Dictionary):
	if not s.npcs.any(func(q): return is_same(q, n)):
		s.npcs.append(n)

func _hide(n: Dictionary):
	n.rt.at = "home"
	n.rt.path = []
	n.erase("legs")
	_leave(n)
	_drop(n)

func _drop(n: Dictionary):
	for i in range(s.npcs.size()):
		if is_same(s.npcs[i], n):
			s.npcs.remove_at(i)
			return

func _leave(n: Dictionary):
	if n.rt.spot != null:
		n.rt.spot.taken = null
		n.rt.spot = null

# ------------------------------------------------------------- what they do

## They are done here: what now?
func _next(n: Dictionary):
	var rt: Dictionary = n.rt
	n.erase("legs")
	if bool(rt.load):
		return _go(n, _pick(drops, n.p, 900.0), "drop")
	_leave(n)
	if not _awake(n):
		return _go(n, rt.home, "door")
	if str(rt.kind) == "watch":
		return _go(n, _pick(beats, n.p, 700.0), "guard")
	if str(rt.kind) == "work" and _working(n):
		if not goods.is_empty() and not drops.is_empty() and (spots.size() < 4 or rng.randf() < 0.35):
			var q := _free(goods, rt.patch if rt.patch != null else n.p, PATCH * 1.5)
			if not q.is_empty():
				return _take(n, q)
		var w := _free(spots, rt.patch if rt.patch != null else n.p, PATCH if rt.patch != null else 1400.0)
		if w.is_empty():
			w = _free(spots, n.p, 2600.0)
		if not w.is_empty():
			if rt.patch == null:
				rt.patch = w.p
			return _take(n, w)
	# their own time: round the squares, and now and then the doorstep
	rt.patch = null
	if rng.randf() < 0.25 or squares.is_empty():
		return _go(n, rt.home, "door")
	var c: Vector2 = squares[rng.randi() % squares.size()]
	for _i in range(8):
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(16.0, 74.0) * Vector2(1.0, 0.7)
		if _open(p) and not folk.any(func(m): return not is_same(m, n) and (m.p as Vector2).distance_to(p) < 17.0):
			rt["mid"] = c
			return _go(n, p, "rest")
	_go(n, rt.home, "door")

func _pick(l: Array, from: Vector2, far: float):
	var near := l.filter(func(p): return p.distance_to(from) < far and p.distance_to(from) > 40.0)
	return near[rng.randi() % near.size()] if not near.is_empty() else (l[rng.randi() % l.size()] if not l.is_empty() else from)

## One of the nearer ones nobody is at.
func _free(l: Array, from: Vector2, far: float) -> Dictionary:
	var near := l.filter(func(q): return q.taken == null and q.p.distance_to(from) < far)
	if near.is_empty():
		return {}
	# of two, the one closer to the middle of town, where you come by
	var a: Dictionary = near[rng.randi() % near.size()]
	var b: Dictionary = near[rng.randi() % near.size()]
	return a if a.p.distance_to(mid) < b.p.distance_to(mid) else b

func _take(n: Dictionary, q: Dictionary):
	q.taken = n
	n.rt.spot = q
	_go(n, q.p, str(q.act))

func _go(n: Dictionary, p: Vector2, act: String):
	var rt: Dictionary = n.rt
	rt.act = act
	rt.at = "walk"
	rt.path = way(n.p, p) if (n.p as Vector2).distance_to(p) > 6.0 else [p]
	if rt.path.is_empty():               # no way there from here
		rt.load = false
		_leave(n)
		rt.act = "door"
		_arrived(n)

func _arrived(n: Dictionary):
	var rt: Dictionary = n.rt
	rt.at = "door" if str(rt.act) == "door" else "at"
	match str(rt.act):
		"goods", "drop":
			n["legs"] = "kneel"
			rt.t = 1.3
		"tend":
			n["legs"] = "kneel"
			rt.t = rng.randf_range(14.0, 30.0)
		"guard":
			rt.t = rng.randf_range(4.0, 11.0)
		"rest", "door":
			rt.t = rng.randf_range(16.0, 45.0)
		_:
			rt.t = rng.randf_range(12.0, 30.0)

## One step of somebody with a routine (surface.gd step_npcs()).
func person(n: Dictionary, dt: float):
	var rt: Dictionary = n.rt
	n.moving = false
	if n.has("hail"):
		return
	if (rt.path as Array).is_empty():
		var f: float = n.face
		if rt.spot != null:
			f = rt.spot.face
		elif str(rt.act) == "rest":
			f = ((rt.mid as Vector2) - (n.p as Vector2)).angle()
		elif str(rt.act) == "door":
			f = PI * 0.5
		n.face = Gait.turn(float(n.face), f, dt, 6.0)
		rt.t = float(rt.t) - dt
		if float(rt.t) <= 0.0:
			if str(rt.act) == "goods":
				rt.load = true
			elif str(rt.act) == "drop":
				rt.load = false
			_next(n)
		return
	var to: Vector2 = rt.path[0]
	var d := to - (n.p as Vector2)
	var stp := (LADEN if bool(rt.load) else SPEED * (0.8 if str(rt.kind) == "watch" else 1.0)) * dt
	n.moving = true
	if d.length() <= maxf(stp, 1.5):
		n.p = to
		rt.path.pop_front()
		if rt.path.is_empty():
			_arrived(n)
		return
	var np: Vector2 = (n.p as Vector2) + d.normalized() * stp
	var by: Vector2 = s.flora.nudge(np, 5.0)          # round a trunk, where there is room
	n.p = by if by == np or (not s.blocked(by, 6.0) and absf(s.ground_lift(by) - s.ground_lift(np)) < 1.0) else np
	n.walk = float(n.walk) + stp
	n.face = Gait.turn(float(n.face), d.angle(), dt, 9.0)

## The arms of somebody of ours, or "-" for whatever the crowd would do.
func arms(n: Dictionary) -> String:
	if n.has("hail"):
		return "wave%d" % (int(float(n.hail) * 5.0) % 2)
	if not n.has("rt"):
		return "-"
	var tt: float = s.t + float(n.folk.seed % 977) * 0.37
	if n.moving:
		return "carry" if bool(n.rt.load) else ("torch" if str(n.folk.job) == "officer" and sun < 0.5 else "")
	match str(n.rt.act):
		"dig":
			return "dig%d" % int(fmod(tt, 1.7) < 0.75)
		"hammer":
			return "" if fmod(tt, 7.0) > 5.6 else "hammer%d" % int(fmod(tt, 0.8) < 0.28)
		"reach":
			return "reach%d" % (int(tt * 1.4) % 2)
		"tend", "goods", "drop":
			return "work%d" % (int(tt * 2.4) % 2)
		"type":
			return Folk.doing(n.folk, "serve", s.t)
		"rest":
			return Folk.doing(n.folk, "talk" if int(tt / 9.0) % 3 else "sit", s.t)
		"door":
			return Folk.doing(n.folk, "watch", s.t)
		"guard":
			return Folk.doing(n.folk, "guard", s.t)
	return "-"

# ------------------------------------------------------------------ the light

## Up at six, down at eight in the evening, warm for an hour or so on either side.
func _light():
	var h := hour()
	var k := smoothstep(5.0, 7.5, h) * (1.0 - smoothstep(18.5, 21.0, h))
	if k == sun or (absf(k - sun) < 0.008 and k > 0.0 and k < 1.0):
		return
	sun = k
	low = 1.0 - absf(k * 2.0 - 1.0)
	var lk: Dictionary = s.look
	var airless := int(s.map.biome) == 1
	var night: Dictionary = NightOps.NIGHT
	var m: ShaderMaterial = s.vox.material
	m.set_shader_parameter("sun_power", lerpf(minf(0.36, float(lk.sun_power)), float(lk.sun_power), k))
	m.set_shader_parameter("sun_col", (night.sun_col as Color).lerp(lk.sun_col, k).lerp(Color(1.0, 0.62, 0.36), low * 0.6))
	m.set_shader_parameter("amb_col", _dim((night.amb_col as Color) * 1.9, lk.amb_col).lerp(lk.amb_col, k))
	m.set_shader_parameter("fill_col", _dim(night.fill_col, lk.fill_col).lerp(lk.fill_col, k))
	var c := DARK.lerp(Color.WHITE, k) * Color.WHITE.lerp(DUSK, low * 0.9)
	var ground: ShaderMaterial = s.terrain.liquid
	ground.set_shader_parameter("tone", Vector3(c.r, c.g, c.b) if k < 1.0 else Vector3.ONE)
	ground.set_shader_parameter("pools_k", (1.0 - k) * GLOW)
	var kd: Dictionary = s.Weather.info(str(s.wx.kind))
	if not kd.is_empty() and s.veil != null:      # a storm is as dark as the hour
		s.veil.material.set_shader_parameter("col", (kd.col as Color) * Color.WHITE.lerp(Color(0.24, 0.28, 0.42), 1.0 - k))
	if not airless:
		var sky: ShaderMaterial = s.sky.material
		sky.set_shader_parameter("zenith", _dim(night.zenith, lk.zenith).lerp(lk.zenith, k))
		sky.set_shader_parameter("haze", _dim(night.haze, lk.haze).lerp(lk.haze, k).lerp(Color(0.95, 0.5, 0.3), low * 0.45))
		sky.set_shader_parameter("range_col", _dim(night.ranges, lk.ranges).lerp(lk.ranges, k))

## Night is never lighter than the place's own day.
static func _dim(a: Color, b: Color) -> Color:
	return Color(minf(a.r, b.r), minf(a.g, b.g), minf(a.b, b.b), b.a)

## How strong the lamps shine on people and houses.
func lamp_k() -> float:
	return lerpf(1.5, 1.0, sun)

## The pools of light on the ground, a texel a tile: made once, and the ground's
## shader (shaders/liquid.gdshader) turns them up as it gets dark.
func _pools():
	var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGB8)
	for l in s.map.lamps:
		_pour(img, l, 125.0, s.look.lamp)
	for q in s.map.get("marks", []):
		if q.has("light") and not q.has("sweep"):
			_pour(img, q.p, float(q.get("r", 160.0)), Color(str(q.light)))
	s.terrain.liquid.set_shader_parameter("pools", ImageTexture.create_from_image(img))
	s.terrain.liquid.set_shader_parameter("pools_size", Vector2(Gen.W, Gen.H) * T)

func _pour(img: Image, p: Vector2, r: float, c: Color):
	p.y -= s.ground_lift(p) * s.vox.view_tan        # where the ground is drawn
	var a := Gen.tile_of(p - Vector2(r, r)).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))
	var b := Gen.tile_of(p + Vector2(r, r)).clamp(Vector2i.ZERO, Vector2i(Gen.W - 1, Gen.H - 1))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var k := 1.0 - Vector2((x + 0.5) * T, (y + 0.5) * T).distance_to(p) / r
			if k > 0.0:
				var o := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(maxf(o.r, c.r * k * k), maxf(o.g, c.g * k * k), maxf(o.b, c.b * k * k)))

func draw(v):
	if sun > 0.5:
		return
	for n in folk:
		if str(n.rt.kind) == "watch" and str(n.rt.at) != "home" and str(n.model) == "folk" and n.moving and s.visible_at(n.p, 60.0):
			var at: Vector2 = n.p + Vector2.from_angle(float(n.face)) * 34.0
			v.add_light(at, s.ground_lift(at) + 14.0, 60.0, Color(0.95, 0.97, 1.0), 1.1)

func shade(_ci: CanvasItem):
	pass                          # a city's shut shops (surface.gd calls it on either)
