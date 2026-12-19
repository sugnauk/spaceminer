extends RefCounted
## Travel time probe (galaxy task 4.6): flies the brief's reference journeys
## through the real sim (sim_step, the autopilot, lightspeed hops, the gate
## sequence) and prints each one's time next to its target in
## docs/galaxy/GALAXY_BALANCE.md. Headless smoke runs skip the jump tunnel,
## so each tunnel adds its sequence's duration (scenes.gd JumpTunnel), and a
## trip that has to wait out the lightspeed recharge waits it out in the sim.
## Run: godot --headless --path godot -- --smoke --travel
## measure() is also used by the galaxy suite's timing check.

var g
var t
const DT := 1.0 / 20.0
var LIMIT := float(OS.get_environment("TP_LIMIT")) if OS.get_environment("TP_LIMIT") != "" else 2400.0
const TUNNEL := 2.4        # scenes.gd JumpTunnel duration (gate and system jumps)
const MAP_PICK := 3.0      # opening the map and picking a destination
const REFUEL_STOP := 45.0  # docking, buying drive fuel and leaving again

## [label, target min s, target max s]
const TARGETS := {
	"moon": ["Station to nearby moon", 15.0, 30.0],
	"planet": ["Planet to neighbouring planet", 30.0, 60.0],
	"outer": ["Inner to outer system", 60.0, 180.0],
	"gate": ["Gate traversal", 10.0, 20.0],
	"capitals": ["Neighbouring capitals", 300.0, 600.0],
	"ends": ["Opposite ends of settled space", 1200.0, 1800.0],
}

var tunnels := 0
var tunnel_s := 0.0     # seconds of tunnel the trips so far would have played
var verbose := "--tp-verbose" in OS.get_cmdline_user_args()

func _arg(name: String, def: String) -> String:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size() - 1):
		if a[i] == name:
			return a[i + 1]
	return def
var refuels := 0

func _init(game, tests):
	g = game
	t = tests

func run():
	var r := measure()
	print("== travel probe")
	print("  %-32s %8s %12s  %s" % ["journey", "seconds", "target", "notes"])
	for k in TARGETS:
		var tg: Array = TARGETS[k]
		var res: Dictionary = r.get(k, {})
		var s := float(res.get("s", -1.0))
		var ok: bool = s >= float(tg[1]) * 0.75 and s <= float(tg[2]) * 1.25
		print("  %-32s %8.1f %5d-%-5d %s  %s" % [tg[0], s, int(tg[1]), int(tg[2]), "ok " if ok else "OFF", str(res.get("notes", ""))])

## Every reference journey: {key: {s, notes}}.
func measure(only: Array = []) -> Dictionary:
	g.bus.location_entered.connect(_on_entered)
	var out := {}
	if only.is_empty():
		only = Array(_arg("--tp-only", ",".join(TARGETS.keys())).split(","))
	for k in only:
		var t0 := Time.get_ticks_msec()
		match k:
			"moon": out.moon = _moon()
			"planet": out.planet = _planet(false)
			"outer": out.outer = _planet(true)
			"gate": out.gate = _gate()
			"capitals": out.capitals = _trip(_pair(2, 3))
			"ends": out.ends = _trip(_pair(5, 99))
		if verbose:
			print("  .. %s %s (%d ms)" % [k, str(out.get(k, {})), Time.get_ticks_msec() - t0])
	g.bus.location_entered.disconnect(_on_entered)
	g.universe.trip_spool = not g.smoke
	return out

func _on_entered(info: Dictionary):
	var how := str(info.get("how", ""))
	if how in ["lightspeed", "jump", "gate"]:
		tunnels += 1
		var ts: float = g.universe.last_tunnel if how == "lightspeed" else TUNNEL
		tunnel_s += ts
		# the game clock (and so the recharge) runs while the tunnel plays
		g.S.play_time = float(g.S.play_time) + ts

# ------------------------------------------------------------------ setup

func _fresh(si := -1):
	t.fresh()
	g.universe.trip_spool = true
	for s in range(g.db.systems.size()):
		g.progress.open_system(s)
	g.S.credits = 1e7
	if si < 0:
		si = g.db.system_of(int(g.S.current))
	var wi: int = g.universe.station_planet(si)
	if wi != int(g.S.current):
		g.travel(wi)
	g.universe.st().drive = g.universe.DRIVE_TANK
	g.universe.st().ls_ready = 0.0
	g.S.player = Vector2.ZERO
	g.S.velocity = Vector2.ZERO
	g.S.fuel = g.fuel.cap()
	g.input_dir = Vector2.ZERO
	tunnels = 0
	tunnel_s = 0.0
	refuels = 0

## Run the sim until done() is true; returns seconds (LIMIT if never).
func _fly(done: Callable) -> float:
	var tt := 0.0
	while tt < LIMIT and not done.call():
		if g.waypoint != null and not g.ship.autopilot and not g.lightspeed.busy() and not g.gates.busy():
			g.ship.autopilot = true
		g.S.fuel = g.fuel.cap()
		if g.universe.drive() < 30.0:
			g.universe.st().drive = g.universe.DRIVE_TANK
			refuels += 1
		g.input_dir = Vector2.ZERO
		g.sim_step(DT)
		tt += DT
		if verbose and fmod(tt, 30.0) < DT:
			print("    t=%d wi %d p %s wp %s ap %s ls %s gate %s cd %d" % [int(tt), int(g.S.current), str((g.S.player as Vector2).round()), str(g.waypoint), str(g.ship.autopilot), g.lightspeed.phase, g.gates.phase(), int(g.universe.cooldown())])
	return tt

func _hop_to(key_part: String) -> Dictionary:
	for o in g.lightspeed.targets():
		if str(o.key).contains(key_part) and float(o.d) >= g.lightspeed.MIN_D:
			return o
	return {}

# --------------------------------------------------------------- journeys

## Station to the nearest moon (or landing corridor) by a lightspeed hop.
func _moon() -> Dictionary:
	_fresh()
	var best: Dictionary = {}
	for o in g.lightspeed.targets():
		if str(o.get("kind", "")) == "land" and str(o.name) != "Landing: " + str(g.db.planets[int(g.S.current)].name) and float(o.d) >= g.lightspeed.MIN_D:
			if best.is_empty() or float(o.d) < float(best.d):
				best = o
	if best.is_empty():
		return {"s": -1.0, "notes": "no moon target: " + ", ".join(g.lightspeed.targets().map(func(o): return "%s %s %d" % [o.key, o.kind, int(o.d)]))}
	# undock at the exchange's lane, then the autopilot flies, cruises or hops
	for o in g.lightspeed.targets():
		if str(o.kind) == "exchange":
			g.S.player = Vector2(o.p)
	var goal: Vector2 = best.p
	var stop := float(best.gap) + 300.0
	g.waypoint = goal
	var s := _fly(func(): return (g.S.player as Vector2).distance_to(goal) < stop and g.lightspeed.phase == "")
	return {"s": s, "notes": "%s, %d km, %d hops" % [str(best.name), int(float(best.d) / 1000.0), g.lightspeed.hops]}

## One lightspeed trip to the next planet, or (outer) to the system's last
## planet by two trips, the second after the recharge.
func _planet(outer: bool) -> Dictionary:
	_fresh()
	var si: int = g.db.system_of(int(g.S.current))
	var ps: Array = []
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) == si:
			ps.append(i)
	if ps.size() < 3:
		return {"s": -1.0, "notes": "too few planets"}
	var here := int(g.S.current)
	var k := ps.find(here)
	var tt := MAP_PICK
	if not outer:
		var to: int = ps[(k + 1) % ps.size()]
		tt += _go(to)
		return {"s": tt, "notes": "%s to %s" % [g.db.planets[here].name, g.db.planets[to].name]}
	var mid: int = ps[(k + ps.size() / 2) % ps.size()]
	var last: int = ps[(k + ps.size() - 1) % ps.size()]
	tt += _go(mid)
	tt += MAP_PICK + _go(last)
	return {"s": tt, "notes": "%s via %s to %s, recharge %ds" % [g.db.planets[here].name, g.db.planets[mid].name, g.db.planets[last].name, int(g.universe.LIGHTSPEED_COOLDOWN)]}

## universe.go to a planet in the system, waiting out any recharge first.
func _go(to: int) -> float:
	var tt := _fly(func(): return g.universe.cooldown() <= 0.0)
	tunnels = 0
	tunnel_s = 0.0
	if not g.universe.go(to):
		return LIMIT
	tt += _fly(func(): return int(g.S.current) == to and g.universe.spool_left() <= 0.0)
	return tt + tunnel_s

## From the drop point of a lightspeed trip to a gate's approach, through
## the queue, customs, spool and tunnel.
func _gate() -> Dictionary:
	_fresh()
	var si: int = g.db.system_of(int(g.S.current))
	var gt: Dictionary = {}
	for x in g.gates.here_list():
		gt = x
		break
	if gt.is_empty():
		return {"s": -1.0, "notes": "no gate here"}
	g.gates.trip = {"dest": g.universe.station_planet(int(gt.to)), "s": g.S}
	g.S.player = (Vector2(gt.p) - Vector2(gt.dir) * g.gates.APPROACH).round()
	g.gates._set_course(gt)
	tunnels = 0
	tunnel_s = 0.0
	var s := _fly(func(): return g.db.system_of(int(g.S.current)) != si)
	s += tunnel_s
	return {"s": s, "notes": "%s, from the approach point" % str(gt.name)}

## Two systems whose route is lo to hi jumps apart: [from si, to si, jumps].
func _pair(lo: int, hi: int) -> Array:
	_fresh()
	var best := []
	var n: int = g.db.systems.size()
	for a in range(n):
		for b in range(n):
			if a == b:
				continue
			var r: Array = g.galaxy.route(a, b, false)
			var j := r.size() - 1
			if j >= lo and j <= hi and (best.is_empty() or j > int(best[2]) or (j == int(best[2]) and a < int(best[0]))):
				best = [a, b, j]
	return best

## Station to station across systems the way a player plots it: the map's
## jump, the gates on the way, then in to the far station.
func _trip(pair: Array) -> Dictionary:
	if pair.is_empty():
		return {"s": -1.0, "notes": "no such pair"}
	_fresh(int(pair[0]))
	var to_wi: int = g.universe.station_planet(int(pair[1]))
	var tt := MAP_PICK
	tunnels = 0
	tunnel_s = 0.0
	if not g.universe.go(to_wi):
		return {"s": -1.0, "notes": "go refused: " + g.universe.travel_lock(to_wi)}
	tt += _fly(func(): return int(g.S.current) == to_wi and not g.gates.busy() and g.universe.spool_left() <= 0.0 and not g.gates.trip_active())
	# arrival gate to the station
	g.waypoint = Vector2.ZERO
	tt += _fly(func(): return (g.S.player as Vector2).length() < 400.0)
	tt += tunnel_s + REFUEL_STOP * refuels
	return {"s": tt, "notes": "%s to %s, %d jumps, %d tunnels, %d refuel" % [g.db.systems[int(pair[0])].name, g.db.systems[int(pair[1])].name, int(pair[2]), tunnels, refuels]}
