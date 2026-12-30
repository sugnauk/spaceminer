extends RefCounted
## Ships that leave the hangar you are standing in are out in space when you
## launch after them (`traffic.departures`).
##
## hangar.gd tells gone() about each hull that flies out of its bay. Launching,
## exchange_dock.gd calls emerge(): every ship that left in the last few minutes
## is put as far along its way as it would have come since. It flies out of the
## dock you both used, waits by the lane for its clearance, then heads for
## another station (through the gate, if one leads there) and jumps. The ship
## whose pilot was just boarding, or whose engines were just lit, follows you
## out. They are traffic agents of the role "visitor": tags, witnesses and the
## map see them, contracts and raids leave them alone. sweep() takes them out
## of the traffic once they have jumped.

const MAX := 5                  # at most this many outside at once
const LANE_SPD := 110.0
const AWAY_SPD := 300.0
const JUMP_AT := 3000.0         # how far out they jump, when no gate leads there
const WAIT := Vector2(40.0, 80.0)      # s beside the lane, waiting for clearance
const TURN_T := 3.0             # s to come round to the heading they leave on
const FOLLOW := {"launching": 4.0, "boarding": 12.0}   # s until the next one follows you out
const OUTSIDE := ["exchange", "den"]    # ports whose traffic flies on from here

var g
var tf                          # traffic.gd
var rng := RandomNumberGenerator.new()
var left: Array = []            # [{model, at, call, coat, coat_hull, name}], oldest first
var berth := []                 # [dock centre, dock index, where]: the bay the last one flew out of

func _init(game, traffic):
	g = game
	tf = traffic
	rng.seed = 6151

## The game stands still while you are docked, so this is the real clock.
func now() -> float:
	return Time.get_ticks_msec() / 1000.0

## You docked: what left before you came is long gone.
func arrive():
	left.clear()
	berth = []

## A hangar's traffic ship has flown out of its bay.
func gone(tr: Dictionary, name: String):
	if tr.has("captain"):
		g.captains.left_dock(int(tr.captain))
	left.append(record(tr, name))
	while left.size() > MAX:
		left.pop_front()

func record(tr: Dictionary, name: String) -> Dictionary:
	var r := {"model": str(tr.model), "at": now(), "name": name}
	if tr.has("captain"):
		r["captain"] = int(tr.captain)
	if tr.has("guest"):
		r["coat"] = str(tr.guest.paint)
		r["coat_hull"] = int(tr.guest.hull)
	return r

## You are back in space out of port pt; room is the hangar you left, if any.
func emerge(room, pt: Dictionary):
	var recs := left
	left = []
	if not str(pt.get("kind", "")) in OUTSIDE:
		return
	if not is_same(tf.built_for, g.S):
		tf.build()
	var n := 0
	for r in recs:
		if not launch(r, pt, n, now() - float(r.at)).is_empty():
			n += 1
	if room == null or not "traffic" in room or room.home:
		return
	for state in FOLLOW:
		for tr in room.traffic:
			if str(tr.state) == state and int(tr.bay) >= 0:
				follow(record(tr, room.ops.ship_name(tr)), pt, n, float(FOLLOW[state]))
				return

## A ship on its way out of a dock, `age` seconds after it left. {} when it
## would have jumped by now.
func launch(r: Dictionary, pt: Dictionary, n: int, age: float) -> Dictionary:
	var a := make(r, pt, n)
	tf.next_leg(a)
	while age >= float(a.leg.dur):
		age -= float(a.leg.dur)
		a.leg.t = float(a.leg.dur)
		if str(a.plan[0].k) == "jump":
			tf.remove(a)
			return {}
		tf.next_leg(a)
	a.leg.t = age
	return a

## The next ship out after you: on the deck with its engines warming, then away.
func follow(r: Dictionary, pt: Dictionary, n: int, delay: float) -> Dictionary:
	var a := make(r, pt, n)
	(a.plan[0].pts as Array).push_front(pt.bay)
	a.plan[0]["lit"] = true
	a.plan.push_front({"k": "work", "wi": int(g.S.current), "c": pt.bay, "dur": delay, "face": float(pt.a), "still": true, "lit": true})
	berth = [pt.c, pt.i, pt.bay]
	tf.next_leg(a)
	return a

## A traffic agent with the whole way out ahead of it.
func make(r: Dictionary, pt: Dictionary, n: int) -> Dictionary:
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	var st: Dictionary = tf.st_by_wi.get(wi, {"wi": wi, "si": si, "cul": tf.culture_of(si), "main": false})
	var dice = tf.rng             # its own dice, so the station's fleet stays as it was
	tf.rng = rng
	var a: Dictionary = tf.make("visitor", st, str(r.model))
	var dest: int = tf.pick_dest(a, wi, false)
	tf.rng = dice
	a["tag"] = str(r.name)
	if str(r.get("coat", "")) != "":
		a["coat"] = str(r.coat)
		a["coat_hull"] = int(r.coat_hull)
	if r.has("captain") and not g.captains.out(int(r.captain)):      # not since hired by you
		g.captains.left_dock(int(r.captain))
		a["captain"] = int(r.captain)
		a["tag"] = "Captain %s" % str(g.captains.who(int(r.captain)).name)
		a.call = str(g.captains.who(int(r.captain)).ship)
	a["port"] = [pt.c, pt.i]
	a.task = "Waiting for clearance" if dest < 0 else "Bound for " + tf.station_label(dest)
	a.dest = dest
	var door: Vector2 = pt.door
	var mark := wait_at(pt, n)
	var far = tf.gate_end(wi, dest) if dest >= 0 else null
	if far == null:
		var ang: float = tf.bearing(wi, dest) if dest >= 0 else float(pt.a)
		far = door + Vector2.from_angle(ang) * JUMP_AT
	var away: Vector2 = (far - mark).normalized()
	a.plan = [
		{"k": "fly", "wi": wi, "pts": [door, door + (pt.dir as Vector2) * 200.0, mark], "spd": LANE_SPD, "ease": 0.8},
		{"k": "work", "wi": wi, "c": mark, "dur": rng.randf_range(WAIT.x, WAIT.y), "face": away.angle(),
			"from": (mark - door - (pt.dir as Vector2) * 200.0).angle()},
		{"k": "fly", "wi": wi, "pts": [mark, mark + away * 300.0, far], "spd": AWAY_SPD, "flash_out": true},
		{"k": "jump", "from": wi, "to": dest, "dur": 1.0}]
	return a

## The n-th waiting place beside the lane, clear of the station's hull.
func wait_at(pt: Dictionary, n: int) -> Vector2:
	var dir: Vector2 = pt.dir
	var side := dir.orthogonal() * (1.0 if n % 2 == 0 else -1.0)
	var solid: Array = g.exchange.bodies(int(g.S.current))
	var p := Vector2.ZERO
	for i in range(8):
		p = (pt.door as Vector2) + dir * (300.0 + 90.0 * i + 60.0 * (n / 2)) + side * (float(pt.hw) + 170.0 + 150.0 * (n / 2))
		if not solid.any(func(q): return p.distance_to(q[0]) < float(q[1]) + 90.0):
			break
	return p

## A ship still has to pass this dock's gate (exchange_dock.gd gate_wanted()).
func at_gate(pt: Dictionary) -> bool:
	for a in tf.agents:
		if a.has("port") and a.leg.has("lit") and a.port == [pt.c, pt.i]:
			return true
	return false

## The bay at p in this dock is, or just was, the one a ship followed you out of.
func took(pt: Dictionary, p: Vector2) -> bool:
	return not berth.is_empty() and berth[0] == pt.c and int(berth[1]) == int(pt.i) and p.distance_to(berth[2]) < 90.0

func sweep():
	for a in tf.agents.filter(func(x): return x.has("port") and str(x.leg.k) == "jump"):
		tf.remove(a)
