extends RefCounted
## What moves inside a ship besides her ramp and her doors (art/gangway.gd):
## cupboards and drawers that open for whoever stands at them, screens that
## rise out of the desk, fans, drills, looms, clocks. ShipLayout keeps one as
## `ship.moves`; the scene steps it with everybody who is about, and draw_live()
## draws the parts over their furniture.
##
## What moves, and how, is written in art/voxel/pipeline/ship_moves_table.py
## (ship_moves.py explains a row and cuts the parts out of the finished
## models). A piece without a row there is drawn whole, as ever.
##
## A part at rest, sliding or turning on the floor is an ordinary sprite; only
## one that tips is a limb (art/limbs.gd, a table with ROWS places a frame that
## capes and beasts share), so LIMBS at most are asked for, and the rest of the
## tipping parts stand still.

const Voxel := preload("res://src/art/voxel.gd")
const Gangway := preload("res://src/art/gangway.gd")
const U := Voxel.VOXEL * 0.5     # world units to a fine voxel
const LIMBS := 90
const VENT := "vx_sm_vent_%s"    # the fans in the lining (maker), one every VENTS rows a side
const VENTS := 4
const TINT := Color(56.0 / 255.0, 0, 0, 1)

static var rows := {}            # model -> {bare, parts}

var ship                         # ShipLayout
var pieces: Array = []           # {model, p, ang, lift, order, parts, k, phase, speed, turn}
var bare := {}                   # model -> what to draw in its place
var t := 0.0
var way := 0.0                   # 0 in port, 1 under way
var still := false               # reduced motion: only what answers to you moves
var hush := 0.0                  # until the next sound may play
var limbs := 0
var most := LIMBS
var hold := -1.0                 # dev: whatever opens stays at this (tools/moves_shot.gd)

static func table() -> Dictionary:
	if rows.is_empty():
		rows = JSON.parse_string(FileAccess.get_file_as_string("res://ship_moves.json"))
	return rows

func _init(on):
	ship = on

## Finds what moves on the deck as it is laid out now.
func lay():
	pieces.clear()
	bare.clear()
	for pr in ship.props:
		_add(str(pr[0]), pr[1], float(pr[2]), float(pr[3]), float(pr[4]), pr.size() > 5)
	for e in ship.storage:
		if str(e.kind) in ["fridge", "wall"]:      # draw_storage() draws these itself
			_add(str(e.model), e.p, 0.0, ship.DECK_Z, float(e.order), false)
	if ship.maker == "":
		return
	for r in range(ship.last_row("bridge") + 1, ship.deck):
		if r % VENTS != 1:
			continue
		for side in [0, 1]:
			var p: Vector2 = ship.tile(ship.rows[r][0] if side == 0 else ship.rows[r][1] + 1, r + 0.5) + Vector2(-2.0 if side == 0 else 2.0, 0) * U
			_piece("", p, 0.0, 0.0, p.y + 0.6, false, [{"m": VENT % ship.maker, "at": [0, 0, 32], "pv": [0, 0, 0], "drive": "loop", "time": 1.0, "spin": [0, 210 - 420 * side, 0], "fly": true}])

func _add(model: String, p: Vector2, ang: float, lift: float, order: float, hull: bool):
	var row = table().get(model)
	if row == null:
		return
	if row.bare:
		bare[model] = model + "_bare"
	_piece(model, p, ang, lift, order, hull, row.parts)

func _piece(model: String, p: Vector2, ang: float, lift: float, order: float, hull: bool, parts: Array):
	var n := parts.size()
	var k: Array = []
	k.resize(n)
	k.fill(0.0)
	pieces.append({"model": model, "p": p, "ang": ang, "lift": lift, "order": order, "parts": parts, "hull": hull,
		"k": k, "turn": k.duplicate(), "speed": k.duplicate(), "phase": fposmod(p.x * 0.137 + p.y * 0.311, 1.0)})

func skin(model: String) -> String:
	return bare.get(model, model)

## people: everybody about (world points). flying: under way, the drives run.
## at_once: no waiting (tests, stills). play: a sound by name and loudness.
func step(dt: float, people: Array, flying := false, at_once := false, play := Callable()):
	t += dt
	hush -= dt
	way = move_toward(way, 1.0 if flying else 0.0, dt * 0.5)
	for q in pieces:
		if not people.any(func(p): return absf(p.x - q.p.x) < 700.0 and absf(p.y - q.p.y) < 500.0):
			continue             # nobody could see it
		for i in range(q.parts.size()):
			var r: Dictionary = q.parts[i]
			var pace := 1.0 / maxf(float(r.get("time", 0.4)), 0.05)
			var drive := str(r.drive)
			var on := true
			if r.has("reach"):
				on = people.any(func(p): return reached(q, r.reach, p)) and not (r.has("but") and people.any(func(p): return p.distance_to(q.p) < float(r.but) * U))
			if drive == "once" and not on:
				q.k[i] = 0.0         # they have gone, and taken it with them
			elif drive in ["near", "away", "once"]:
				var to := 1.0 if on == (drive != "away") else 0.0
				if to == 1.0 and q.k[i] == 0.0 and drive in ["near", "once"] and r.has("snd") and heard(q) and hush <= 0.0 and play.is_valid() and not at_once:
					hush = 0.12
					play.call(SOUNDS[r.snd][0], SOUNDS[r.snd][1])
				q.k[i] = to if at_once else move_toward(q.k[i], to, dt * pace)
				if hold >= 0.0:
					q.k[i] = hold if drive == "near" else 1.0 - hold
				q.speed[i] = q.k[i]
			else:
				var run := 1.0 if drive == "loop" or on else 0.0
				if r.get("fly", false):
					run *= 0.25 + 0.75 * way
				if still and drive == "loop":
					run = 0.0
				q.speed[i] = run if at_once else move_toward(q.speed[i], run, dt * 1.6)
				q.k[i] = fposmod(q.k[i] + dt * pace * q.speed[i], 1.0)
			if r.has("spin"):
				q.turn[i] = fposmod(q.turn[i] + dt * q.speed[i], 3600.0)

## Does p stand where this part answers to (a: its row's reach)?
func reached(q: Dictionary, a: Array, p: Vector2) -> bool:
	return Rect2(q.p + Vector2(a[0], a[1]) * U, Vector2(float(a[2]) - float(a[0]), float(a[3]) - float(a[1])) * U).has_point(p)

func heard(_q: Dictionary) -> bool:
	return true

const SOUNDS := {"can": ["clamp", -20.0], "cupboard": ["ivy_latch", -22.0], "drawer": ["rock_clean", -24.0], "screens": ["panel", -20.0], "gate": ["keep_chain", -20.0], "lid": ["clamp", -22.0]}

func draw(v, room):
	limbs = 0
	for q in pieces:
		if q.hull and not ship.hull_walls:
			continue
		if room.visible_at(q.p, 90.0, q.lift):
			put(v, q)

## Every part of a piece, where it is now.
func put(v, q: Dictionary):
	var held: Array = []
	var fine: float = q.get("fine", 0.5)       # rooms (room_moves.gd) have coarse, tinted and scaled pieces too
	var sc: float = q.get("sc", 1.0)
	var u := Voxel.VOXEL * fine * sc
	var tint: Color = q.get("tint", TINT)
	var tilt := Basis(Vector3(0, 0, 1), q.ang)
	for i in range(q.parts.size()):
		var r: Dictionary = q.parts[i]
		var from: Array = held[int(r.on)] if r.has("on") else [Vector3.ZERO, tilt]
		var k: float = q.k[i]
		if str(r.drive) == "loop":
			k = fposmod(k + q.phase, 1.0)
		var s: Array = Gangway.sample(r.get("keys", []), k)
		if r.has("spin"):
			for j in range(3):
				s[j] += float(r.spin[j]) * q.turn[i]
		var p: Vector3 = from[0] + from[1] * (Vector3(r.at[0], r.at[1], r.at[2]) + Vector3(s[3], s[4], s[5]))
		var tips := absf(s[0]) > 0.4 or absf(s[2]) > 0.4 or (from[1] as Basis).z.z < 0.9999
		if tips and limbs >= most:
			s[0] = 0.0
			s[2] = 0.0
			tips = (from[1] as Basis).z.z < 0.9999
		var b: Basis = from[1] * Gangway.turned(s[0], s[1], s[2])
		held.append([p, b])
		var pv := Vector3(r.pv[0], r.pv[1], r.pv[2])
		var order: float = q.order + float(r.get("ord", 0.1)) + i * 0.004
		if tips or r.has("sink"):
			limbs += 1
			var ground: float = q.lift + (float(r.sink) if r.has("sink") else 0.0) * u if r.has("sink") else -INF
			v.put_limb(r.m, Vector3(q.p.x + p.x * u, q.p.y + p.y * u, q.lift + p.z * u), b, pv * fine, sc, 0.0, order, ground, INF, tint.r)
		else:
			var off := p - b * pv      # the middle of the part's foot
			v.put(r.m, q.p + Vector2(off.x, off.y) * u, b.x.signed_angle_to(Vector3(1, 0, 0), Vector3(0, 0, -1)), sc, tint, q.lift + off.z * u, order)
