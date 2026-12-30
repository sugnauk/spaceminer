extends RefCounted
## The working side of a great station, seen from space (`traffic.dockside`).
##
## Every dock of the station you are flying near has berths, and the ships in
## them come and go. A visitor drops out of its jump, joins the line outside its
## dock, and goes in once a berth and the lane are free; one that has stayed long
## enough flies out and jumps. Two tugs take capital ships in and out on a cable
## (out stern first, and round once clear). A fuel boat works along the line and
## the ship moored at the long arm, with a hose across.
##
## Ships on the move are traffic agents of the role "visitor" with `port` (their
## dock) and `berth` (the slot), so tags, making way and running from trouble
## work as for any other ship (traffic.gd, reactions.gd). Docked, they are only a
## row in `berths`, which exchange_dock.gd draws. Tugs and the fuel boat are
## `boats`, flown and drawn here. The berth for a ship of your size stays free,
## and nobody uses a lane you are in. The traffic hangar belongs to traffic.gd.
## Nothing is saved.
##
## Graphics memory: ships here wear hulls from PARKED, and on a phone only those
## already standing in this station's docks (hulls()).

const PARKED := {"XL": ["vx_ship_monarch", "vx_ship_leviathan", "vx_ship_bastion"],
	"M": ["vx_ship_lodestar", "vx_ship_packhorse", "vx_ship_nomad", "vx_ship_forge", "vx_ship_seeker"],
	"S": ["vx_ship_sparrow", "vx_ship_pilgrim", "vx_ship_cutter", "vx_ship_swift", "vx_ship_prospector"]}
const SIZE := {"XL": 1.5, "M": 0.9, "S": 0.7}
const HALF := {"XL": Vector2(172, 92), "M": Vector2(100, 58), "S": Vector2(56, 38)}      # about half a hull, world units
const TASK := {"XL": "Bulk freighter", "M": "Trader", "S": "Small trader"}
## The berths of each dock, in the order of exchange_dock.DOCKS: [size, place in
## the piece's own voxels (the "bays" and "pads" anchors of spacedock.py)].
const SLOTS := [
	[["XL", Vector2(35.54, 18.08)], ["S", Vector2(27.69, -69.23)], ["S", Vector2(80.0, -69.23)]],
	[["M", Vector2(26.55, 34.5)], ["M", Vector2(26.55, -34.5)]],
	[["S", Vector2(-27, 39)], ["S", Vector2(39, 39)], ["S", Vector2(-27, -39)], ["S", Vector2(39, -39)]],
	[["XL", Vector2(35.0, 92.0)]],
	[["M", Vector2(26.55, 34.5)], ["M", Vector2(26.55, -34.5)]],
]
const ARM := 3
const TRAFFIC := 4               # traffic.gd's own
const NEAR := 5200.0             # nothing moves unless you are this close
const FAR := 3000.0              # how far out they come from and jump
const LINE := 2                  # ships waiting at one dock
const LINE_GAP := 230.0
const LIFT := 12.0               # a dock's floor
const LANE_SPD := 90.0
const TOW_SPD := 55.0
const STAY := Vector2(45.0, 120.0)
const FUEL_T := 14.0
const TUG := "vx_ship_bullock"
const FUEL := "vx_unit_tanker_0"
const TUG_SC := 0.42
const FUEL_SC := 1.5
const BOAT_V := 240.0
const CABLE := 46.0              # from a hull's end to its tug

var g
var tf                           # traffic.gd
var rng := RandomNumberGenerator.new()
var wi := -1
var centre := Vector2.INF
var ports: Array = []            # exchange_dock.dock_port() of each dock
var berths: Array = []           # [{i, j, p, cls, model ("" free), face, until, due (agent id on its way here), fuel}]
var marks: Array = []            # dock -> places in the line, the front one first
var lanes := {}                  # dock -> agent id in its lane
var boats: Array = []            # [{kind, model, sc, home, p, a, v, lift, job, t}]
var next_t := 0.0

func _init(game, traffic):
	g = game
	tf = traffic
	rng.seed = 50923

func clear():
	wi = -1
	centre = Vector2.INF
	ports.clear()
	berths.clear()
	marks.clear()
	lanes.clear()
	boats.clear()

# ------------------------------------------------------------------- set up

## The station at a planet as you find it: who stands where, a line at some of
## the docks, the boats at work.
func open(at: int):
	for a in _mine():
		tf.remove(a)
	clear()
	wi = at
	var sp: Array = g.exchange.spots(at)
	if sp.is_empty():
		return
	centre = sp[0]
	rng.seed = 50923 + at * 977
	for i in range(SLOTS.size()):
		var pt: Dictionary = g.exchange.dock_port(centre, i, at)
		ports.append(pt)
		for j in range(SLOTS[i].size()):
			var cls: String = SLOTS[i][j][0]
			var h := posmod(at * 31 + i * 7 + j * 13, 97)
			berths.append({"i": i, "j": j, "cls": cls, "model": "" if h % 5 == 0 else str(PARKED[cls][h % PARKED[cls].size()]),
				"p": (pt.piece as Vector2) + ((SLOTS[i][j][1] as Vector2) * float(pt.k)).rotated(float(pt.a)),
				"face": float(pt.a) + (PI if h % 2 == 0 else 0.0), "until": rng.randf_range(8.0, STAY.y), "due": -1, "fuel": false})
	for i in range(SLOTS.size()):
		marks.append([] if i == TRAFFIC else _line(i))
	for q in [["tug", TUG, TUG_SC, 0, 1.0], ["tug", TUG, TUG_SC, 0, -1.0], ["fuel", FUEL, FUEL_SC, 2, 1.0]]:
		var pt: Dictionary = ports[q[3]]
		var home := _free_spot((pt.door as Vector2) + (pt.dir as Vector2) * 90.0, (pt.dir as Vector2).orthogonal() * float(q[4]), float(pt.hw) + 110.0)
		boats.append({"kind": q[0], "model": q[1], "sc": q[2], "home": home, "p": home, "a": float(pt.a), "v": Vector2.ZERO, "lift": 0.0,
			"job": {}, "face": float(pt.a)})
	if busy() == 0:
		return
	# already in the line when you come
	for i in [0, 1, 2]:
		if rng.randf() < 0.6 and _waiting(i).size() < marks[i].size() and _moving() < busy():
			var a := arrive(i)
			a.plan = [a.plan.back()]
			tf.next_leg(a)
	next_t = rng.randf_range(3.0, 8.0)

## How many ships may be on the move or in line at once.
func busy() -> int:
	var st: Dictionary = tf.st_by_wi.get(wi, {})
	if st.is_empty():
		return 0
	return clampi(int(st.cap), 3, 6)

## Places to wait beside a lane's entry, clear of the hull, the other lanes and
## each other.
func _line(i: int) -> Array:
	var pt: Dictionary = ports[i]
	var dir: Vector2 = pt.dir
	var best: Array = []
	for sgn in [1.0, -1.0]:
		var out: Array = []
		for n in range(8):
			var p: Vector2 = (pt.door as Vector2) + dir * (float(g.exchange.LANE) * 1.1 + LINE_GAP * n) + dir.orthogonal() * sgn * (float(pt.hw) + 260.0)
			if _clear(p, 130.0) and not marks.any(func(l): return l.any(func(q): return p.distance_to(q) < LINE_GAP * 0.9)):
				out.append(p)
			if out.size() == LINE:
				break
		if out.size() > best.size():
			best = out
	return best

func _clear(p: Vector2, r: float) -> bool:
	if g.exchange.bodies(wi).any(func(q): return p.distance_to(q[0]) < float(q[1]) + r):
		return false
	if p.distance_to(tf.hold_c(wi)) < tf.HOLD_R + r:
		return false
	for pt in ports:
		var lp: Vector2 = g.exchange.lane_pos(pt, p)
		if lp.x > -60.0 and lp.x < float(g.exchange.LANE) + 130.0 and lp.y < float(pt.hw) + r * 0.6:
			return false
	return true

func _free_spot(p: Vector2, side: Vector2, off: float) -> Vector2:
	for n in range(12):
		var q := p + side * (off + 40.0 * n)
		if _clear(q, 40.0):
			return q
	return p + side * off

# --------------------------------------------------------------------- asks

func _mine() -> Array:
	return tf.agents.filter(func(a): return a.has("berth"))

func _moving() -> int:
	return _mine().size()

## The ships in line at a dock, the front one first.
func _waiting(i: int) -> Array:
	var out: Array = _mine().filter(func(a): return int(a.port[1]) == i and a.has("mark_n"))
	out.sort_custom(func(x, y): return int(x.mark_n) < int(y.mark_n))
	return out

func berth(i: int, j: int) -> Dictionary:
	for b in berths:
		if int(b.i) == i and int(b.j) == j:
			return b
	return {}

## The berth you would dock at in the ship you fly.
func yours(b: Dictionary) -> bool:
	var pt: Dictionary = ports[int(b.i)]
	return g.exchange.my_class() in pt.cls and (b.p as Vector2).distance_to(pt.bay) < 90.0

## You are in this dock's lane, or being brought in along it.
func _you_in(i: int) -> bool:
	var pt: Dictionary = ports[i]
	if not g.exchange.appr.is_empty() and g.exchange.appr.get("gate") == [pt.c, pt.i]:
		return true
	var lp: Vector2 = g.exchange.lane_pos(pt, g.S.player)
	return lp.y < float(pt.hw) + 60.0 and lp.x > -700.0 and lp.x < float(g.exchange.LANE) + 160.0

## Hulls a visitor may wear: on a phone only what this station shows already.
func hulls(cls: String, few: bool = preload("res://src/art/packed_tex.gd").lean()) -> Array:
	if not few:
		return PARKED[cls]
	var here: Array = PARKED[cls].filter(func(m): return berths.any(func(b): return str(b.model) == m) or _mine().any(func(a): return str(a.model) == m))
	return here if not here.is_empty() else [PARKED[cls][wi % PARKED[cls].size()]]

# --------------------------------------------------------------------- step

func step(dt: float, cur: int):
	if cur != wi:
		open(cur)
	if centre == Vector2.INF or busy() == 0:
		return
	if (g.S.player as Vector2).distance_to(centre) > NEAR:
		return
	for i in lanes.keys():
		if tf.agent(int(lanes[i])).is_empty():
			lanes.erase(i)
	for a in _mine():
		_look_after(a)
	for b in berths:
		if int(b.due) >= 0 and tf.agent(int(b.due)).is_empty():
			b.due = -1
		b.until = float(b.until) - dt
	for i in range(TRAFFIC):
		_call_in(i)
	next_t -= dt
	if next_t <= 0.0:
		next_t = rng.randf_range(5.0, 11.0)
		if tf.reactions.shots.is_empty() and _moving() < busy():
			_something()
	for b in boats:
		_step_boat(b, dt)

## Somebody new comes, or somebody docked has had enough.
func _something():
	var go: Array = berths.filter(func(b): return can_leave(b) and float(b.until) <= 0.0)
	var room: Array = range(TRAFFIC).filter(func(i): return _waiting(i).size() < marks[i].size() and berths.any(func(b): return int(b.i) == i and not yours(b)))
	var empty := berths.filter(func(b): return int(b.i) != TRAFFIC and str(b.model) == "" and int(b.due) < 0 and not yours(b)).size()
	if not go.is_empty() and (room.is_empty() or empty < 2 or rng.randf() < 0.45):
		leave(go[rng.randi() % go.size()])
	elif not room.is_empty():
		arrive(room[rng.randi() % room.size()])

## You are about to come out of dock i, or in at it for good: whoever is in its
## lane has finished, and your berth is free.
func settle(i: int):
	if centre == Vector2.INF or wi != int(g.S.current) or i < 0 or i >= TRAFFIC:
		return
	var a: Dictionary = tf.agent(int(lanes.get(i, -1)))
	if not a.is_empty():
		var b := berth(i, int(a.berth))
		if not b.is_empty():
			b.due = -1
			if a.plan.any(func(l): return l.has("in")):
				b.model = str(a.model)
				b.face = float(ports[i].a) + PI
		_let_go(a)
		tf.remove(a)
	lanes.erase(i)
	for b in berths:
		if int(b.i) == i and yours(b):
			b.model = ""

func can_leave(b: Dictionary) -> bool:
	if str(b.model) == "" or int(b.i) == TRAFFIC or int(b.due) >= 0 or lanes.has(int(b.i)) or _you_in(int(b.i)):
		return false
	if boats.any(func(q): return q.job.has("berth") and is_same(q.job.berth, b)):
		return false                 # fuelling
	return str(b.cls) != "XL" or _tugs_free()

func _tugs_free() -> bool:
	return boats.all(func(q): return str(q.kind) != "tug" or q.job.is_empty())

## The front of the line goes in when there is room for it.
func _call_in(i: int):
	var line := _waiting(i)
	if line.is_empty():
		return
	for n in range(line.size()):            # close up
		var a: Dictionary = line[n]
		if int(a.mark_n) != n and a.leg.has("queue") and not a.has("fuelling"):
			a.mark_n = n
			a.plan = [{"k": "fly", "wi": wi, "pts": [a.leg.c, marks[i][n]], "spd": 60.0}, _wait_leg(i, n)]
			tf.next_leg(a)
	var a: Dictionary = line[0]
	if int(a.mark_n) != 0 or not a.leg.has("queue") or a.has("fuelling") or float(a.leg.t) < 6.0 or lanes.has(i) or _you_in(i):
		return
	var free: Array = berths.filter(func(b): return int(b.i) == i and str(b.cls) == str(a.size) and str(b.model) == "" and int(b.due) < 0 and not yours(b))
	if not free.is_empty():
		if str(a.size) != "XL" or _tugs_free():
			_bring_in(a, free[rng.randi() % free.size()])
		return
	if _moving() > busy():
		return
	# full: whoever has been there longest makes room
	var old: Array = berths.filter(func(b): return int(b.i) == i and str(b.cls) == str(a.size) and can_leave(b) and float(b.until) < 30.0)
	old.sort_custom(func(x, y): return float(x.until) < float(y.until))
	if not old.is_empty():
		leave(old[0])

# ------------------------------------------------------------- coming and going

func _agent(cls: String, i: int, model: String) -> Dictionary:
	var st: Dictionary = tf.st_by_wi[wi]
	var dice = tf.rng                       # dice of its own, so the fleets stay as they were
	tf.rng = rng
	var a: Dictionary = tf.make("visitor", st, model)
	a["to"] = tf.pick_dest(a, wi, false)
	tf.rng = dice
	a.sc = SIZE[cls]
	a["size"] = cls
	a["port"] = [ports[i].c, i]
	a["berth"] = -1
	a["tag"] = TASK[cls]
	return a

func _wait_leg(i: int, n: int) -> Dictionary:
	return {"k": "work", "wi": wi, "c": marks[i][n], "dur": 1.0e9, "face": float(ports[i].a) + PI, "queue": true}

## Someone jumps in for a berth at dock i.
func arrive(i: int) -> Dictionary:
	var sizes: Array = berths.filter(func(b): return int(b.i) == i and not yours(b)).map(func(b): return str(b.cls))
	if i == 0 and "XL" in sizes:
		sizes.append("XL")                    # what the big dock is for
	var cls: String = sizes[rng.randi() % sizes.size()]
	var pool := hulls(cls)
	var n := _waiting(i).size()
	var a := _agent(cls, i, str(pool[rng.randi() % pool.size()]))
	a["mark_n"] = n
	a.task = "Waiting for a berth"
	var to: Vector2 = marks[i][n]
	var pt: Dictionary = ports[i]
	var from: Vector2 = to + (pt.dir as Vector2).rotated(rng.randf_range(-0.5, 0.5)) * FAR
	a.plan = [{"k": "fly", "wi": wi, "pts": [from, from.lerp(to, 0.7), to], "spd": tf.CRUISE * 0.8, "ease": 0.9, "flash_in": true},
		_wait_leg(i, n).merged({"from": (to - from).angle()})]
	a.leg = {"k": "dock", "wi": wi, "t": 0.0, "dur": 0.0}
	tf.next_leg(a)
	return a

func _bring_in(a: Dictionary, b: Dictionary):
	var i := int(b.i)
	b.due = int(a.id)
	a.berth = int(b.j)
	lanes[i] = int(a.id)
	a.task = "Cleared to dock"
	if str(a.size) == "XL":
		a.task = "Waiting for the tugs"
		a.leg.c = tf.line(a)[0]                # stop drifting
		a.leg["still"] = true
		_hitch(a, "in")
	else:
		_go_in(a, b)

func _go_in(a: Dictionary, b: Dictionary):
	var pt: Dictionary = ports[int(b.i)]
	var dir: Vector2 = pt.dir
	var from: Vector2 = tf.where(a)[0]
	var tow := str(a.size) == "XL"
	a.erase("mark_n")
	a.task = "Under tow to its berth" if tow else "Coming in to dock"
	var slot: Vector2 = b.p
	# round to the lane, and in line with its berth before the mouth
	var join: Vector2 = slot + dir * (dir.dot((pt.door as Vector2) - slot) + (330.0 if tow else 230.0))
	var face := float(pt.a) + PI
	a.plan = [{"k": "work", "wi": wi, "c": from, "dur": 3.0, "from": float(tf.where(a)[1]), "face": (join - from).angle(), "still": true, "lit": true},
		{"k": "fly", "wi": wi, "pts": [from, join, slot + dir * 120.0, slot], "spd": TOW_SPD if tow else LANE_SPD, "ease": 0.7, "lit": true},
		{"k": "work", "wi": wi, "c": slot, "dur": 1.0e9, "face": face, "still": true, "lit": true, "in": true}]
	tf.next_leg(a)

## The ship in berth b goes: out along the lane, then away to jump.
func leave(b: Dictionary) -> Dictionary:
	var i := int(b.i)
	var pt: Dictionary = ports[i]
	var dir: Vector2 = pt.dir
	var a := _agent(str(b.cls), i, str(b.model))
	a.berth = int(b.j)
	b.model = ""
	b.due = int(a.id)
	b.fuel = false
	lanes[i] = int(a.id)
	var tow := str(a.size) == "XL"
	var slot: Vector2 = b.p
	var out: Vector2 = slot + dir * (dir.dot((pt.entry as Vector2) - slot) + (60.0 if tow else -60.0))
	var on: Vector2 = dir.rotated(rng.randf_range(-0.5, 0.5))
	var astern := tow and absf(angle_difference(float(b.face), float(pt.a))) > 1.0
	var spd := TOW_SPD if tow else LANE_SPD
	var run := {"k": "fly", "wi": wi, "pts": [slot, slot.lerp(out, 0.5), out], "spd": spd, "ease": 0.8, "lit": true}
	if astern:
		run["astern"] = true
	a.plan = [{"k": "work", "wi": wi, "c": slot, "dur": 1.0e9 if tow else 5.0, "from": float(b.face), "face": float(b.face) if tow else float(pt.a), "still": true, "lit": true},
		run,
		{"k": "work", "wi": wi, "c": out, "dur": 5.0, "from": float(pt.a) + (PI if astern else 0.0), "face": on.angle(), "still": true, "off": true},
		{"k": "fly", "wi": wi, "pts": [out, out + on * 500.0, out + on * FAR], "spd": tf.CRUISE * 0.7, "ease": 0.9, "flash_out": true},
		{"k": "jump", "from": wi, "to": int(a.to), "dur": 1.0}]
	a.task = "Waiting for the tugs" if tow else "Casting off"
	tf.next_leg(a)
	if tow:
		_hitch(a, "out")
	return a

func _look_after(a: Dictionary):
	var i := int(a.port[1])
	var lg: Dictionary = a.leg
	if lg.has("in"):                        # she is down
		var b := berth(i, int(a.berth))
		b.model = str(a.model)
		b.face = float(lg.face)
		b.until = rng.randf_range(STAY.x, STAY.y)
		b.due = -1
		_let_go(a)
		if lanes.get(i, -1) == int(a.id):
			lanes.erase(i)
		tf.remove(a)
		return
	if lg.has("off") or (lg.has("flash_out") and lanes.get(i, -1) == int(a.id)):
		_let_go(a)
		if int(a.berth) >= 0:
			berth(i, int(a.berth)).due = -1
			a.berth = -1
		if lanes.get(i, -1) == int(a.id):
			lanes.erase(i)
		a.task = "Bound for " + tf.station_label(int(a.to)) if int(a.to) >= 0 else "Leaving"
	if str(lg.k) == "jump":                 # gone: departures.gd sweep() may be a moment behind
		tf.remove(a)
	elif str(lg.k) == "free" and a.has("mark_n") and str(lg.mode) == "flee":
		a.erase("mark_n")                   # lost its place in the line

# -------------------------------------------------------------------- boats

func _hitch(a: Dictionary, way: String):
	var n := 0
	for b in boats:
		if str(b.kind) == "tug":
			b.job = {"ship": int(a.id), "end": 1.0 if n == 0 else -1.0, "way": way, "on": false}
			n += 1

func _let_go(a: Dictionary):
	for b in boats:
		if b.job.get("ship", -1) == int(a.id) and str(b.kind) == "tug":
			b.job = {}

## Where a tug belongs at its ship: off the bow or the stern.
func _tow_spot(b: Dictionary, a: Dictionary) -> Vector2:
	var w: Array = tf.where(a)
	return (w[0] as Vector2) + Vector2.from_angle(float(w[1])) * float(b.job.end) * (_half(str(a.model), str(a.size)).x + CABLE)

## Half a hull's length and beam as drawn.
func _half(model: String, cls: String) -> Vector2:
	var vw = g.get("vworld")
	var L = vw.layer if vw != null else null
	if L == null or not L.sprites.has(model) or L.sprites[model] == null:
		return HALF[cls]
	return L.size_of(model) * float(SIZE[cls]) * 0.5

func _step_boat(b: Dictionary, dt: float):
	if str(b.kind) == "tug":
		_step_tug(b, dt)
	else:
		_step_fuel(b, dt)

func _step_tug(b: Dictionary, dt: float):
	if b.job.is_empty():
		_sail(b, b.home, float(b.face), dt)
		return
	var a: Dictionary = tf.agent(int(b.job.ship))
	if a.is_empty() or tf.where(a)[0] == null or str(a.leg.k) == "free":
		b.job = {}
		return
	var spot := _tow_spot(b, a)
	var way := float(tf.where(a)[1])
	if a.leg.has("astern") or str(b.job.way) == "out":
		way += PI                            # the two of them face the way she is going
	if bool(b.job.on):
		b.v = (spot - (b.p as Vector2)) / maxf(dt, 0.001)
		b.p = spot
		b.a = rotate_toward(float(b.a), way, 1.5 * dt)
		b.lift = move_toward(float(b.lift), LIFT, 20.0 * dt)
		return
	if _sail(b, spot, way, dt):
		b.job.on = true
		if boats.all(func(q): return str(q.kind) != "tug" or bool(q.job.get("on", false))):
			if str(b.job.way) == "in":
				_go_in(a, berth(int(a.port[1]), int(a.berth)))
			else:
				a.task = "Under tow out of the dock"
				tf.next_leg(a)

func _step_fuel(b: Dictionary, dt: float):
	if b.job.is_empty():
		b.job = _thirsty()
		if b.job.is_empty():
			_sail(b, b.home, float(b.face), dt)
			return
	var at := Vector2.INF
	var face := 0.0
	var side := 0.0
	if b.job.has("berth"):
		var q: Dictionary = b.job.berth
		if str(q.model) != "":
			at = q.p
			face = float(q.face)
			side = _half(str(q.model), str(q.cls)).y
	else:
		var a: Dictionary = tf.agent(int(b.job.ship))
		if not a.is_empty() and a.leg.has("queue"):
			at = tf.where(a)[0]
			face = float(tf.where(a)[1])
			side = _half(str(a.model), str(a.size)).y
	if at == Vector2.INF:
		_done_fuel(b)
		return
	var u := Vector2.from_angle(face)
	var out := u.orthogonal()
	if not b.job.has("side"):               # the side away from the station
		b.job["side"] = 1.0 if out.dot(at - centre) > 0.0 else -1.0
		if b.job.has("berth"):
			b.job.side = 1.0 if out.dot(at - (ports[int(b.job.berth.i)].piece as Vector2)) > 0.0 else -1.0
	out *= float(b.job.side)
	var spot := at + out * (side + 58.0)
	b.job["to"] = at + out * side * 0.55
	if _sail(b, spot, face, dt) or float(b.job.t) > 0.0:
		b.job.t = float(b.job.t) + dt
		if float(b.job.t) > FUEL_T:
			_done_fuel(b)

func _done_fuel(b: Dictionary):
	if b.job.has("berth"):
		b.job.berth.fuel = true
	else:
		tf.agent(int(b.job.ship)).erase("fuelling")
	b.job = {}

## Who could do with fuel: somebody in line, or the ship at the arm.
func _thirsty() -> Dictionary:
	for i in range(TRAFFIC):
		for a in _waiting(i):
			if a.leg.has("queue") and not a.leg.has("still") and not a.has("fuelled"):
				a["fuelled"] = true
				a["fuelling"] = true
				return {"ship": int(a.id), "t": 0.0}
	for b in berths:
		if int(b.i) == ARM and str(b.model) != "" and not b.fuel:
			return {"berth": b, "t": 0.0}
	return {}

## Fly a boat to a place and turn it to a heading there. True once it lies still.
func _sail(b: Dictionary, to: Vector2, face: float, dt: float) -> bool:
	var d: Vector2 = to - (b.p as Vector2)
	var far := d.length()
	if far < 3.0 and (b.v as Vector2).length() < 12.0:
		b.v = Vector2.ZERO
		b.p = to
		b.a = rotate_toward(float(b.a), face, 1.6 * dt)
		b.lift = move_toward(float(b.lift), 0.0, 16.0 * dt)
		return absf(angle_difference(float(b.a), face)) < 0.05
	b.v = (b.v as Vector2).lerp(d.normalized() * minf(BOAT_V, far * 1.3 + 4.0), 1.0 - exp(-3.0 * dt))
	b.p = (b.p as Vector2) + (b.v as Vector2) * dt
	b.a = rotate_toward(float(b.a), (b.v as Vector2).angle() if far > 90.0 else face, 2.6 * dt)
	b.lift = move_toward(float(b.lift), 46.0 if far > 160.0 else LIFT, 26.0 * dt)       # over whatever is in the way
	return false

# ------------------------------------------------------------------ drawing

## The ships docked at dock i (exchange_dock.gd draws them on its floor).
func docked(at: int, i: int) -> Array:
	if at != wi:
		open(at)
	return berths.filter(func(b): return int(b.i) == i and str(b.model) != "")

## On the tugs' cable, engines cold.
func towed(a: Dictionary) -> bool:
	return str(a.get("size", "")) == "XL" and a.leg.has("lit")

## How far a visitor is off the plane: up on the floor of its dock.
func lift(a: Dictionary, p: Vector2) -> float:
	if not a.has("berth") or not a.leg.has("lit") or ports.is_empty():
		return 0.0
	return LIFT * clampf(1.0 - g.exchange.lane_pos(ports[int(a.port[1])], p).x / 120.0, 0.0, 1.0)

func draw_voxel(v, at: int):
	if at != wi or (g.S.player as Vector2).distance_to(centre) > NEAR:
		return
	var t := float(g.time)
	for b in boats:
		var p: Vector2 = b.p
		if not g.drawer.visible(p, 160.0) or not v.has_sprite(str(b.model)):
			continue
		var ang := float(b.a)
		var sc := float(b.sc)
		var order := p.y + 40.0 + float(b.lift) * 4.0
		v.put(str(b.model), p, ang, sc, Color(0, 0, 0, 1), float(b.lift), order)
		var burn := clampf((b.v as Vector2).length() / BOAT_V, 0.06, 0.7)
		if str(b.kind) == "tug" and bool(b.job.get("on", false)):
			burn = 0.5
		for e in v.anchor(str(b.model), "engine", p, ang, sc):
			g.strikes.plume(v, e, Vector2.from_angle(ang + PI), burn, g.strikes.ENGINE, 0.5, float(b.lift) + 4.0)
		# an amber lamp turning on the roof while there is work
		if not b.job.is_empty():
			v.add_light(p, 26.0, 90.0, Color(1.0, 0.62, 0.15), 0.5 + 0.5 * sin(t * 7.0 + float(b.home.x)))
		if str(b.kind) == "tug" and bool(b.job.get("on", false)):
			var a: Dictionary = tf.agent(int(b.job.ship))
			if not a.is_empty() and tf.where(a)[0] != null:
				var w: Array = tf.where(a)
				_cable(v, p, (w[0] as Vector2) + Vector2.from_angle(float(w[1])) * float(b.job.end) * _half(str(a.model), str(a.size)).x * 0.86)
		elif b.job.has("to") and float(b.job.t) > 0.0:
			g.strikes._hose(v, p, b.job.to, t)

func _cable(v, a: Vector2, b: Vector2):
	var n := clampi(int(a.distance_to(b) / 5.0), 3, 16)
	for i in range(n + 1):
		g.strikes._cube(v, a.lerp(b, float(i) / n), Color("#d9a23a") if i % 4 == 0 else Color("#4a4d55"), false, 2, 1.0, (b - a).angle(), LIFT + 8.0)
