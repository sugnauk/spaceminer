extends RefCounted
## Jump gates as places (galaxy redesign 4.2). Reached as g.gates.
##
## Every highway and lane route (routes.gd GATED) starts at a physical gate in
## space at each end: in the space of the system's station planet, near the
## flight border, on the bearing of the system it leads to. Local routes,
## hidden passages and jump drive jumps still go straight from the map.
##
## Taking a gate: fly into its ring (the trip you plotted on the map starts on
## its own, otherwise the interact key). Then:
##   queue   NPC freighters waiting ahead of you go through one at a time
##   scan    customs, by the territory that runs the gate (CUSTOMS: Vharr scan
##           everyone, lawless space nobody); finds go through contraband.gd.
##           Task 6.5: with banned goods aboard a "hail" phase comes first
##           (smuggling.gd: declare, bribe or stay quiet)
##   spool   the gate winds up; the toll is paid as it fires (once)
## then the tunnel, and you come out of the matching gate in the next system.
## The gate powers the jump, so it needs drive fuel but not your lightspeed
## recharge. Crossing into another territory shows a border notice, and that
## territory's customs may scan you at the arrival gate.
##
## The galaxy map's "Jump here" on a gated route plots a trip (trip): in the
## gate's planet space it sets a waypoint on the gate, elsewhere in the system
## it lightspeeds you to the gate's approach first. A trip several systems
## long hands you from each arrival gate to the next departure gate.
##
## State is runtime only (gate positions are worked out from the data).

const Energy := preload("res://src/art/energy.gd")
const GATED := ["highway", "lane"]
const RANGE := 300.0            # how close counts as "in the ring"
const LEAVE := 700.0            # fly further than this mid-sequence and it cancels
const OUT := 2450.0             # gate distance past the ring's outer edge (flight border is 3000)
const MIN_SEP := 0.5            # radians kept clear round orbital sites
const SLOTS := 24               # gate bearings round the planet (two slots apart at least)
const APPROACH := 900.0         # a lightspeed trip to a gate drops you this far inside it
const EXIT := 450.0             # arrival point inside the far gate
const QUEUE_STEP := 2.5         # seconds per freighter ahead of you
const SCAN_TIME := 3.0
const SPOOL := 4.0
## v0.191 gate animation: after the spool the ring fires (FIRE_T s, skipped
## in smoke tests): the vortex inside it collapses onto the ship, a flash and
## a shockwave, then the tunnel in the gate's territory colour. The far gate
## throws you out of a shockwave of its own (BURST_T s).
const FIRE_T := 1.1
const BURST_T := 1.4
## v0.191 voxel portals: the gate is a voxel structure (art/voxel/pipeline/
## gates.py: vx_gate_frame and its inner coil ring vx_gate_ring, which spins)
## round an event horizon in the territory's colour (_draw_portal). The queue is
## alive: freighters hold station and drift, close up when one goes, the
## front ship accelerates into the horizon and is gone in a flash, and now
## and then a ship comes out of it and heads in-system.
const MODEL_SCALE := 2.0
const HORIZON := 172.0          # event horizon radius, inside the coils
const WELL_MID := -27.0          # the well model's middle: its rim is level with the coils
const NODE_R := 225.0           # emitter nodes on the torus
const SPIN_IDLE := 0.18         # coil ring, radians a second at rest
const SPIN_MAX := 5.0           # ...flat out at the fire
const GO_T := 2.4               # seconds the front freighter takes to go through
const OUT_T := 9.0              # seconds an arriving ship is shown flying out
const SLOT0 := 480.0            # queue: first slot this far out from the gate
const SLOT_STEP := 200.0
## Customs chance at a gate, by the territory that runs it.
const CUSTOMS := {
	"concord": {"highway": 0.7, "lane": 0.35},
	"vharr": {"highway": 1.0, "lane": 1.0},
	"contested": {"highway": 0.4, "lane": 0.15},
	"independent": {"highway": 0.3, "lane": 0.1},
	"rust": {"highway": 0.15, "lane": 0.0},
}
const TERR_NAMES := {"concord": "Concord", "vharr": "Vharr", "rust": "Rustbanner", "independent": "independent",
	"contested": "contested", "uncharted": "uncharted"}
const TERR_COLS := {"concord": Color("#7fd3ff"), "vharr": Color("#c77dff"), "rust": Color("#ff9a4a"),
	"independent": Color("#8fe07a"), "contested": Color("#ffd27a"), "uncharted": Color("#9fb3c8")}
const BORDER_TEXT := {
	"vharr": "Vharr customs scan every ship. They trade only at Vharr Gate.",
	"concord": "Concord law: customs scans, patrols and highway tolls.",
	"rust": "Clan space: the Clans keep their own law, and there is little of it. Few customs; look after yourself.",
	"contested": "Contested space: law depends on who holds the lanes.",
	"independent": "Independent space: light customs, your own risk.",
	"uncharted": "No law and no help out here.",
}
const FREIGHTERS := ["vx_ship_mule", "vx_ship_packhorse", "vx_ship_lodestar", "vx_ship_mule"]

var g
var _cache := {}                # si -> Array of gate dictionaries
var _cache_src = null
var queues := {}                # gate id -> {n, t, flash}
var seq := {}                   # the sequence you are in: {id, phase, t, ahead, s}
var trip := {}                  # a map trip under way: {dest (wi), s}
var approach := ""              # gate id a lightspeed trip is heading for
var arrive := {}                # {si, id, from}: the jump in flight
var burst := {}                 # {id, t}: the arrival gate's shockwave (runtime)
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 4242

# ------------------------------------------------------------------ data

static func gated(r: Dictionary) -> bool:
	return not r.is_empty() and not bool(r.get("hidden", false)) and GATED.has(str(r.get("cls", "lane")))

## Every gate in a system: [{id, route, si, to, wi, p, dir, name, terr}].
func of_system(si: int) -> Array:
	if not is_same(_cache_src, g.db.systems):
		_cache = {}
		_cache_src = g.db.systems
	if _cache.has(si):
		return _cache[si]
	var out: Array = []
	if si < 0 or si >= g.db.systems.size():
		return out
	var wi: int = g.universe.station_planet(si)
	var rg: Dictionary = g.rocks.ring(wi)
	var here := Vector2(g.db.systems[si].pos)
	for r in g.routes.touching(si):
		if not gated(r):
			continue
		var to: int = g.routes.other_end(r, si)
		var a := (Vector2(g.db.systems[to].pos) - here).angle()
		out.append({"id": "%s@%d" % [str(r.id), si], "route": str(r.id), "si": si, "to": to, "wi": wi, "a": a})
	# keep gates apart and clear of the planet's orbital sites: each takes the
	# free slot nearest its bearing, and its neighbouring slots close
	var free: Array = []
	for i in range(SLOTS):
		free.append(true)
	for st in g.universe.sites(wi):
		var sa: float = (Vector2(st.p) - Vector2(rg.c)).angle()
		for i in range(SLOTS):
			if absf(angle_difference(sa, TAU * i / SLOTS)) < MIN_SEP * 0.6:
				free[i] = false
	for gt in out:
		var best := -1
		var bd := INF
		for i in range(SLOTS):
			var d := absf(angle_difference(float(gt.a), TAU * i / SLOTS))
			if free[i] and d < bd:
				bd = d
				best = i
		if best < 0:
			continue
		gt.a = TAU * best / SLOTS
		for o in [-1, 0, 1]:
			free[posmod(best + o, SLOTS)] = false
	for gt in out:
		var dir := Vector2.from_angle(float(gt.a))
		gt.dir = dir
		gt.p = (rg.c + dir * (float(rg.out) + OUT)).round()
		gt.name = "Gate to %s" % str(g.db.systems[int(gt.to)].name)
		gt.terr = territory(si)
	_cache[si] = out
	return out

func by_id(id: String) -> Dictionary:
	var at := id.rfind("@")
	if at < 0:
		return {}
	for gt in of_system(int(id.substr(at + 1))):
		if str(gt.id) == id:
			return gt
	return {}

## The gate in system si that leads to system to ({} if none).
func toward(si: int, to: int) -> Dictionary:
	for gt in of_system(si):
		if int(gt.to) == to:
			return gt
	return {}

## Gates in the planet space you are in.
func here_list() -> Array:
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	if g.universe.station_planet(si) != wi:
		return []
	return of_system(si)

## The gate whose ring you are in, or {}.
func gate_here() -> Dictionary:
	for gt in here_list():
		if (g.S.player as Vector2).distance_to(gt.p) < RANGE:
			return gt
	return {}

## Who runs a system's gates: a faction holding it, else its atlas territory.
func territory(si: int) -> String:
	var o: String = g.galaxy.owner(si) if g.get("galaxy") != null else ""
	if o != "" and o != "player" and TERR_NAMES.has(o):
		return o
	return str(g.db.systems[si].get("territory", ""))

func customs_chance(gt: Dictionary, terr := "") -> float:
	var t := terr if terr != "" else str(gt.terr)
	if int(gt.si) == g.universe.outlaw_si():
		return 0.0
	var cls: String = g.routes.cls(g.routes.of(str(gt.route)))
	var om: float = g.orgs.scan_mult(int(gt.si)) if g.get("orgs") != null else 1.0
	return float(CUSTOMS.get(t, {}).get(cls, 0.0)) * om

func route_of(gt: Dictionary) -> Dictionary:
	return g.routes.of(str(gt.route))

## Drive fuel the jump through a gate burns.
func fuel_cost(gt: Dictionary) -> float:
	return g.universe.DRIVE_JUMP * g.routes.fuel_mult(route_of(gt)) * g.rfx.jump_fuel(int(gt.si), int(gt.to))

func toll(gt: Dictionary) -> float:
	if g.runs.perk("dax"):
		return 0.0                 # Warden-General Dunne's thanks (careers/runs.gd)
	var om: float = g.orgs.buy_mult(int(gt.si), "toll") if g.get("orgs") != null else 1.0
	var t: float = g.routes.toll(route_of(gt))
	return t if om == 1.0 else roundf(t * om)

# ----------------------------------------------------------- trip planning

## The departure gate of a jump to system to_si, when its first leg is gated.
func first_gate(to_si: int) -> Dictionary:
	var here: int = g.db.system_of(int(g.S.current))
	if to_si == here:
		return {}
	var path: Array = g.galaxy.route(here, to_si, false)
	if path.size() < 2 or not gated(g.routes.between(int(path[0]), int(path[1]))):
		return {}
	return toward(here, int(path[1]))

## A jump whose first legs are ungated but runs on through a gate stops in the
## system before that gate: its entry planet (-1 when the whole way is ungated).
func stop_before_gate(to_si: int) -> int:
	var here: int = g.db.system_of(int(g.S.current))
	var path: Array = g.galaxy.route(here, to_si, false)
	for i in range(1, path.size() - 1):
		if gated(g.routes.between(int(path[i]), int(path[i + 1]))):
			return g.galaxy.entry_planet(int(path[i]))
	return -1

## Why a gate can't take you now ("" when it can).
func lock(gt: Dictionary) -> String:
	if gt.is_empty():
		return "No gate"
	if g.get("law") != null and g.law.in_prison():
		return "You are serving time in %s" % str(g.law.house().name)
	if g.get("pilot") != null and g.pilot.claim_pending():
		return "Waiting on your insurance claim"
	var r := route_of(gt)
	var rl: String = g.routes.lock(r)
	if rl != "":
		return rl
	if g.universe.drive() + 0.001 < fuel_cost(gt):
		return "Not enough drive fuel (%d needed)" % int(ceil(fuel_cost(gt)))
	var tl := toll(gt)
	if tl > 0.0 and float(g.S.credits) + 0.001 < tl:
		return "Can't pay the highway toll (%s CR)" % g.fmt(tl)
	return ""

## Why a map trip through this gate can't start ("" when it can): the gate's
## own rules, plus a lightspeed hop to it when you are elsewhere in the system.
func trip_lock(gt: Dictionary) -> String:
	var l := lock(gt)
	if l != "":
		return l
	if int(g.S.current) != int(gt.wi):
		if g.universe.cooldown() > 0.0:
			return g.universe.cooldown_text()
		if g.universe.drive() + 0.001 < fuel_cost(gt) + g.universe.DRIVE_LIGHTSPEED:
			return "Not enough drive fuel (%d needed)" % int(ceil(fuel_cost(gt) + g.universe.DRIVE_LIGHTSPEED))
	return ""

## The galaxy map's jump on a gated route: head for the gate.
func begin_trip(to_wi: int, gt: Dictionary) -> bool:
	var l := trip_lock(gt)
	if l != "":
		g.notify(l, Color("#ff8a4a"))
		return false
	trip = {"dest": to_wi, "s": g.S}
	if int(g.S.current) == int(gt.wi):
		_set_course(gt)
		return true
	approach = str(gt.id)
	var ok: bool = g.universe.go(int(gt.wi))
	if not ok:
		approach = ""
		trip = {}
	return ok

func _set_course(gt: Dictionary):
	if (g.S.player as Vector2).distance_to(gt.p) < RANGE:
		start(gt)
		return
	g.waypoint = Vector2(gt.p)
	if not g.smoke:
		g.notify("Course set to the %s: fly into the ring to jump" % str(gt.name), Color("#9fe8ff"))

func trip_active() -> bool:
	return not trip.is_empty() and is_same(trip.s, g.S)

## The gate the trip under way leaves from in this system ({} if none).
func trip_gate() -> Dictionary:
	if not trip_active():
		return {}
	var dsi: int = g.db.system_of(int(trip.dest))
	return first_gate(dsi)

## One line for the galaxy map under "Jump here" ("" when the jump is ungated).
func note(to_si: int) -> String:
	var gt := first_gate(to_si)
	if gt.is_empty():
		return ""
	var bits: Array = ["Leaves from the %s" % str(gt.name)]
	if toll(gt) > 0.0:
		bits.append("toll %s CR" % g.fmt(toll(gt)))
	var c := customs_chance(gt)
	if c >= 0.99:
		bits.append("customs scan every ship")
	elif c > 0.0:
		bits.append("a customs cutter patrols it")
	return ", ".join(bits) + "."

# --------------------------------------------------------------- sequence

func busy() -> bool:
	return not seq.is_empty() and is_same(seq.s, g.S)

func phase() -> String:
	return str(seq.get("phase", "")) if busy() else ""

## Start the gate sequence at a gate (you must be in its ring).
func start(gt: Dictionary) -> bool:
	if busy():
		return false
	var l := lock(gt)
	if l != "":
		g.notify(l, Color("#ff8a4a"))
		return false
	var q := _queue(gt)
	# task 6.6: wardens who trust you wave you to the front
	if g.get("orgs") != null and g.orgs.queue_skip(int(gt.si)):
		seq = {"id": str(gt.id), "phase": "queue", "t": 0.0, "ahead": 0, "s": g.S}
		if int(q.n) > 0:
			g.notify("%s: the wardens wave you past %d waiting ship%s" % [str(gt.name), int(q.n), "" if int(q.n) == 1 else "s"], Color("#9fe8ff"))
		return true
	seq = {"id": str(gt.id), "phase": "queue", "t": QUEUE_STEP if int(q.n) > 0 else 0.0, "ahead": int(q.n), "s": g.S}
	if int(q.n) > 0:
		g.notify("%s: %d ship%s ahead of you in the queue" % [str(gt.name), int(q.n), "" if int(q.n) == 1 else "s"], Color("#9fe8ff"))
	return true

func cancel(msg := ""):
	seq = {}
	if msg != "":
		g.notify(msg, Color("#ff8a4a"))

## Called every sim step from universe.step.
func step(dt: float):
	_step_queues(dt)
	if not trip.is_empty() and not is_same(trip.s, g.S):
		trip = {}
	if not busy():
		seq = {}
		# a plotted trip starts on its own when you fly into its gate
		var gt := gate_here()
		if not gt.is_empty() and trip_active() and str(trip_gate().get("id", "")) == str(gt.id) and not _held():
			start(gt)
		return
	var gt2 := by_id(str(seq.id))
	if gt2.is_empty() or int(g.S.current) != int(gt2.wi):
		seq = {}
		return
	if (g.S.player as Vector2).distance_to(gt2.p) > LEAVE:
		cancel("Left the %s: jump cancelled" % str(gt2.name))
		return
	# hold position in the queue (the firing ring pulls you to its heart)
	var pull := 2.2 if str(seq.phase) == "fire" else 0.5
	g.S.velocity = (g.S.velocity as Vector2).lerp((Vector2(gt2.p) - g.S.player) * pull, minf(1.0, dt * (5.0 if pull > 1.0 else 2.0)))
	if str(seq.phase) == "fire" or str(seq.phase) == "spool":
		g.S.facing = lerp_angle(float(g.S.facing), Vector2(gt2.dir).angle(), minf(1.0, dt * 3.0))
	seq.t = float(seq.t) - dt
	if float(seq.t) > 0.0:
		return
	match str(seq.phase):
		"queue":
			if int(seq.ahead) > 0:
				seq.ahead = int(seq.ahead) - 1
				var q := _queue(gt2)
				q.n = maxi(0, int(q.n) - 1)
				q.flash = 0.6
				q.t = QUEUE_STEP * 2.0
				if int(seq.ahead) > 0:
					seq.t = QUEUE_STEP
					return
			_begin_scan(gt2)
		"scan":
			_end_scan(gt2)
		"spool":
			if g.smoke:
				fire(gt2)
			else:
				# the ring fires: the vortex pulls you in, then the jump
				seq.phase = "fire"
				seq.t = FIRE_T
				if g.get("audio") != null:
					g.audio.play("warp", gt2.p)
		"fire":
			fire(gt2)

func _held() -> bool:
	return (g.get("lightspeed") != null and g.lightspeed.busy()) or (g.get("scenes") != null and g.scenes.busy())

func _begin_scan(gt: Dictionary):
	if customs_chance(gt) >= 1.0:      # the rest is up to the cutter outside (flight/watch.gd)
		# task 6.5: with anything banned aboard, customs hail you first
		if g.get("smuggling") != null and g.smuggling.open_hail("customs", int(gt.si), "gate"):
			seq.phase = "hail"
			seq.t = INF
			return
		seq.phase = "scan"
		seq.t = SCAN_TIME
		g.notify("%s customs scan: hold position" % str(TERR_NAMES.get(str(gt.terr), "Gate")).capitalize(), Color("#7fd3ff"))
	else:
		_begin_spool(gt)

## smuggling.gd: how the customs hail was answered.
func hail_done(r: String):
	if not busy() or phase() != "hail":
		return
	var gt := by_id(str(seq.id))
	if gt.is_empty():
		return
	match r:
		"declared", "bribed":
			_begin_spool(gt)
		"refused":
			_end_scan(gt)
		_:
			seq.phase = "scan"
			seq.t = SCAN_TIME
			g.notify("%s customs scan: hold position" % str(TERR_NAMES.get(str(gt.terr), "Gate")).capitalize(), Color("#7fd3ff"))

func _end_scan(gt: Dictionary):
	scan(int(gt.wi))
	_begin_spool(gt)

func _begin_spool(gt: Dictionary):
	seq.phase = "spool"
	seq.t = SPOOL
	if not g.smoke:
		g.notify("%s spooling: jump in %d s" % [str(gt.name), int(SPOOL)], Color("#9fe8ff"))

## Customs scan at a gate (contraband.gd finds, confiscates and reports).
## Returns what was found.
func scan(_wi: int) -> Dictionary:
	var c = g.get("contraband")
	if c == null:
		return {}
	c.scan_by = "customs"
	return c.resolve_scan()

## The gate fires: pay the toll, burn the fuel, through the tunnel.
func fire(gt: Dictionary) -> bool:
	seq = {}
	var l := lock(gt)
	if l != "":
		g.notify(l, Color("#ff8a4a"))
		return false
	var to_si := int(gt.to)
	var to_wi: int = g.universe.station_planet(to_si)
	if not g.progress.planet_open(to_wi):
		if g.get("explore") != null:
			g.explore.chart(to_si)
		else:
			g.progress.open_system(to_si)
	var tl := toll(gt)
	var fuel := fuel_cost(gt)
	arrive = {"si": to_si, "id": "%s@%d" % [str(gt.route), to_si], "from": int(gt.si), "s": g.S}
	var started: bool = g.scenes.jump(to_wi, 0.0, {"gate": TERR_COLS.get(str(gt.terr), Color("#9fe8ff"))}) if g.get("scenes") != null else g.travel(to_wi)
	if not started:
		arrive = {}
		return false
	if tl > 0.0:
		g.S.credits = float(g.S.credits) - tl
		g.notify("Highway toll paid: %s CR" % g.fmt(tl), Color("#9fe8ff"))
	g.universe.burn(to_wi, fuel)
	if g.bus:
		g.bus.emit_event("gate_jump", {"route": str(gt.route), "from": int(gt.si), "to": to_si, "toll": tl})
		g.bus.emit_event("location_entered", {"wi": to_wi, "site": "", "how": "gate"})
	return true

## game.travel hook: you have just arrived at planet wi.
func arrived(wi: int):
	if not arrive.is_empty():
		var a := arrive
		arrive = {}
		if is_same(a.s, g.S) and g.db.system_of(wi) == int(a.si):
			_out_of_gate(a)
			return
	if approach != "":
		var gt := by_id(approach)
		approach = ""
		if not gt.is_empty() and int(gt.wi) == wi:
			g.S.player = (Vector2(gt.p) - Vector2(gt.dir) * APPROACH).round()
			_set_course(gt)

func _out_of_gate(a: Dictionary):
	var gt := by_id(str(a.id))
	if gt.is_empty() or int(gt.wi) != int(g.S.current):
		return
	g.S.player = (Vector2(gt.p) - Vector2(gt.dir) * EXIT).round()
	g.S.velocity = -Vector2(gt.dir) * 80.0
	g.waypoint = null
	burst = {"id": str(gt.id), "t": BURST_T, "s": g.S}
	g.watch.arrived(gt)
	# crossing a border
	var t_from := territory(int(a.from))
	var t_to := str(gt.terr)
	if t_from != t_to and TERR_NAMES.has(t_to):
		var col: Color = TERR_COLS.get(t_to, Color("#9fe8ff"))
		var msg := "Entering %s space. %s" % [str(TERR_NAMES[t_to]), str(BORDER_TEXT.get(t_to, ""))]
		if g.get("combat") != null and not g.smoke:
			g.combat.alert(msg, col)
		else:
			g.notify(msg, col)
		if g.bus:
			g.bus.emit_event("border_crossed", {"from": t_from, "to": t_to, "si": int(gt.si)})
		if customs_chance(gt, t_to) >= 1.0:
			g.notify("%s customs scan at the arrival gate" % str(TERR_NAMES[t_to]).capitalize(), col)
			# task 6.5: carrying banned goods, they hail you first
			if g.get("contraband") != null and g.contraband.illegal_total(int(gt.si)) > 0 and g.get("smuggling") != null:
				g.contraband.start_scan(g.S.player, "customs")
			else:
				scan(int(gt.wi))
	_continue_trip()

## After an arrival gate: on to the next gate of the trip, or done.
func _continue_trip():
	if not trip_active():
		trip = {}
		return
	var dest := int(trip.dest)
	var here: int = g.db.system_of(int(g.S.current))
	if g.db.system_of(dest) == here:
		trip = {}
		if dest != int(g.S.current) and not g.smoke:
			g.notify("Arrived. Lightspeed on to %s from the map" % str(g.db.planets[dest].name), Color("#9fe8ff"))
		return
	var nx := trip_gate()
	if nx.is_empty():
		trip = {}
		g.notify("Next jump: plot it from the galaxy map", Color("#9fe8ff"))
		return
	_set_course(nx)

# ---------------------------------------------------------------- queues

## The freighter queue at a gate (runtime): {n, t, flash}.
func _queue(gt: Dictionary) -> Dictionary:
	var id := str(gt.id)
	if not queues.has(id):
		queues[id] = {"n": _queue_target(gt), "t": QUEUE_STEP * 2.0, "flash": 0.0, "ships": [], "go": [], "out": [], "spin": rng.randf() * TAU, "rate": SPIN_IDLE, "flow": 0.0}
	return queues[id]

func _queue_target(gt: Dictionary) -> int:
	var cls: String = g.routes.cls(route_of(gt))
	var base := 2 if cls == "highway" else 1
	if not g.universe.lawful(int(gt.si)) and str(gt.terr) != "vharr":
		base = 0
	return base + int(abs(hash(str(gt.id))) % 2)

func _step_queues(dt: float):
	if not burst.is_empty():
		burst.t = float(burst.t) - dt
		if float(burst.t) <= 0.0 or not is_same(burst.s, g.S):
			burst = {}
	var mine := str(seq.get("id", "")) if busy() else ""
	for gt in here_list():
		var q := _queue(gt)
		q.flash = maxf(0.0, float(q.flash) - dt)
		_animate(gt, q, dt, str(gt.id) == mine)
		if str(gt.id) == mine:
			continue
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			q.t = QUEUE_STEP * 2.0 + rng.randf() * QUEUE_STEP * 2.0
			var tgt := _queue_target(gt)
			if int(q.n) > 0 and (int(q.n) > tgt or rng.randf() < 0.5):
				q.n = int(q.n) - 1
			elif int(q.n) < tgt + 1:
				q.n = int(q.n) + 1
			elif rng.randf() < 0.6 and (q.out as Array).size() < 2:
				# traffic the other way: a ship comes out of the horizon
				(q.out as Array).append({"t": 0.0, "m": FREIGHTERS[rng.randi() % FREIGHTERS.size()], "off": rng.randf_range(-1.0, 1.0)})
				q.flash = maxf(float(q.flash), 0.5)

## A traffic hauler went into or came out of a portal at p (traffic.gd):
## the horizon flashes.
func through(p: Vector2):
	for gt in here_list():
		if p.distance_to(gt.p) < HORIZON:
			var q := _queue(gt)
			q.flash = maxf(float(q.flash), 0.6)

## Queue slot k's place (the line runs in-system from the gate, a little off
## the axis so the way out stays clear).
func slot(gt: Dictionary, k: int) -> Vector2:
	var dir: Vector2 = gt.dir
	return Vector2(gt.p) - dir * (SLOT0 + SLOT_STEP * k) + dir.orthogonal() * 40.0

## The live queue: ships ease to their slots, a ship the count lost goes
## through the portal, a new one flies in from behind; the coil ring's spin.
func _animate(gt: Dictionary, q: Dictionary, dt: float, mine: bool):
	var ships: Array = q.ships
	var n := mini(int(q.n), 4)
	while ships.size() > n:
		(q.go as Array).append({"t": 0.0, "p0": ships[0], "m": _model(gt, int(q.get("served", 0)))})
		q.served = int(q.get("served", 0)) + 1
		ships.remove_at(0)
	while ships.size() < n:
		ships.append(slot(gt, ships.size() + 4))
	for k in range(ships.size()):
		var to := slot(gt, k)
		var cur: Vector2 = ships[k]
		var step := cur.lerp(to, minf(1.0, dt * 0.9)) - cur
		ships[k] = cur + step.limit_length(220.0 * dt)
	for e in (q.go as Array).duplicate():
		e.t = float(e.t) + dt
		if float(e.t) >= GO_T:
			q.go.erase(e)
			q.flash = maxf(float(q.flash), 0.6)
	for e in (q.out as Array).duplicate():
		e.t = float(e.t) + dt
		if float(e.t) >= OUT_T:
			q.out.erase(e)
	# the coils: faster as the gate spools and fires, easing back after
	var want := SPIN_IDLE
	if mine and phase() == "spool":
		want = lerpf(SPIN_IDLE, SPIN_MAX * 0.6, 1.0 - float(seq.t) / SPOOL)
	elif mine and phase() == "fire":
		want = SPIN_MAX
	elif not (q.go as Array).is_empty():
		want = SPIN_IDLE * 4.0
	elif not burst.is_empty() and str(burst.id) == str(gt.id):
		want = SPIN_MAX * float(burst.t) / BURST_T
	q.rate = lerpf(float(q.rate), want, minf(1.0, dt * (4.0 if want > float(q.rate) else 0.8)))
	q.spin = fmod(float(q.spin) + float(q.rate) * dt, TAU)
	# the well's arms wind inward (its frames backwards), quicker with the coils
	q.flow = fmod(float(q.flow) - (0.45 + 0.4 * float(q.rate)) * dt, 8.0)

## Which freighter model the queue's k-th ship flies.
func _model(gt: Dictionary, k: int) -> String:
	return FREIGHTERS[(k + abs(hash(str(gt.id)))) % FREIGHTERS.size()]

# ------------------------------------------------------------------ interact

## The interact key's gate entry (interact.gd), or {}.
func interact() -> Dictionary:
	if busy():
		return {}
	var gt := gate_here()
	if gt.is_empty():
		return {}
	return {"kind": "gate", "text": "Jump to %s through the gate" % str(g.db.systems[int(gt.to)].name), "short": "JUMP",
		"pos": gt.p, "held": lock(gt), "run": func(): return start(gt)}

## HUD line while a sequence runs ("" otherwise).
func hud_text() -> String:
	if not busy():
		return ""
	match phase():
		"queue":
			return "GATE QUEUE: %d AHEAD" % int(seq.ahead)
		"hail":
			return "CUSTOMS HAIL"
		"scan":
			return "CUSTOMS SCAN %d s" % int(ceil(float(seq.t)))
		"spool":
			return "GATE SPOOLING %d s" % int(ceil(float(seq.t)))
		"fire":
			return "GATE FIRING"
	return ""

# ------------------------------------------------------------------ drawing

func draw_voxel(v, _wi: int):
	for gt in here_list():
		if not g.drawer.visible(gt.p, 1400):
			continue
		var dir: Vector2 = gt.dir
		var side := dir.orthogonal()
		var q := _queue(gt)
		_draw_portal(v, gt, q)
		v.put("vx_gate_frame", gt.p, dir.angle(), MODEL_SCALE)
		v.put("vx_gate_ring", gt.p, float(q.spin), MODEL_SCALE)
		var t := float(g.time)
		var served := int(q.get("served", 0))
		var ships: Array = q.ships
		for k in range(ships.size()):
			# holding station: a slow drift and yaw on the thrusters
			var bob := side * sin(t * 0.6 + k * 1.7) * 7.0 + dir * sin(t * 0.43 + k) * 5.0
			var m := _model(gt, served + k)
			if v.has_sprite(m):
				v.put(m, Vector2(ships[k]) + bob, dir.angle() + sin(t * 0.5 + k) * 0.04, 0.9)
		for e in q.go:
			# the front ship burns for the horizon and is swallowed
			var u := float(e.t) / GO_T
			var k2 := u * u * (3.0 - 2.0 * u)
			var p: Vector2 = Vector2(e.p0).lerp(gt.p, k2 * k2)
			# past the horizon it sinks down the well, shrinking with depth
			var sink := clampf((u - 0.6) / 0.4, 0.0, 1.0)
			var sc := 0.9 / (1.0 + 1.6 * sink) * (1.0 - clampf((u - 0.85) / 0.15, 0.0, 1.0))
			if sc > 0.02 and v.has_sprite(str(e.m)):
				v.put(str(e.m), p, dir.angle(), sc, Color(0, 0, 0, 1), -46.0 * sink)
		for e in q.out:
			# out of the horizon, growing as it clears it, then in-system
			var u2 := float(e.t) / OUT_T
			var p2: Vector2 = Vector2(gt.p) - dir * (3200.0 * u2 * u2 + 260.0 * u2) - side * (90.0 + 50.0 * float(e.off)) * clampf(u2 * 4.0, 0.0, 1.0)
			var sc2 := 0.9 * clampf(float(e.t) / 0.6, 0.0, 1.0)
			if sc2 > 0.02 and v.has_sprite(str(e.m)):
				v.put(str(e.m), p2, (-dir).angle(), sc2)

func draw(dr, _wi: int):
	for gt in here_list():
		if not dr.visible(gt.p, 900):
			continue
		var col: Color = TERR_COLS.get(str(gt.terr), Color("#9fe8ff"))
		var near := (g.S.player as Vector2).distance_to(gt.p) < 1600.0
		if g.zoom < 0.55 or near:
			dr.label(gt.p + Vector2(0, -290), str(gt.name).to_upper(), col, 8 if g.zoom >= 0.55 else int(clampf(8.0 / g.zoom, 8, 60)))

## The portal itself, all voxel models (art/energy.gd, art/blasts.gd) in the
## territory's colour. The horizon is a real well sunk under the coils: torn
## terraces with burning arms winding down them to a white-hot floor. As the
## gate spools (charge 0..1) it runs hotter and faster, a hoop of plasma
## catches round its rim, the eight emitter nodes throw lightning down it and
## a ball of plasma swells at the bottom. As it fires (f 0..1) that ball comes
## up to swallow the ship and bursts. An arrival gate (burst) blows open.
func _draw_portal(v, gt: Dictionary, q: Dictionary):
	var c: Vector2 = gt.p
	var col: Color = TERR_COLS.get(str(gt.terr), Color("#9fe8ff"))
	var t := float(g.time)
	var mine := busy() and str(seq.id) == str(gt.id)
	var charge := 0.0
	var f := 0.0
	if mine and phase() == "spool":
		charge = clampf(1.0 - float(seq.t) / SPOOL, 0.0, 1.0)
	elif mine and phase() == "fire":
		charge = 1.0
		f = clampf(1.0 - float(seq.t) / FIRE_T, 0.0, 1.0)
	var e := -1.0
	if not burst.is_empty() and str(burst.id) == str(gt.id):
		e = clampf(1.0 - float(burst.t) / BURST_T, 0.0, 1.0)
	var flash := clampf(float(q.flash) / 0.6, 0.0, 1.0)
	var hot := maxf(charge * 0.14, maxf(flash * 0.2, (1.0 - e) * 0.2 if e >= 0.0 else 0.0))
	var back := c.y - HORIZON * 1.5            # under the coils and the ships
	var front := c.y + 6.0
	var spin := float(q.spin)
	Energy.loop(v, "vortex", c, WELL_MID, spin * 0.4, HORIZON / Energy.VORTEX_R, float(q.flow), v.energy(col, hot), back)
	v.add_light(c, 30.0, HORIZON * 2.2, col, 0.7 + 1.6 * maxf(charge, flash))
	var rim := maxf(charge, 1.0 - e if e >= 0.0 else 0.0)
	if rim > 0.02:
		Energy.loop(v, "halo", c, 24.0, -spin, (HORIZON + 8.0) / Energy.HALO_R, t * (0.6 + rim), v.energy(col, 0.06 * rim, 1.0 - rim), front)
	for m in q.go:
		# the hull's wake as the horizon swallows it
		var u := (float(m.t) / GO_T - 0.7) / 0.3
		if u > 0.0:
			g.blasts.wave(c, HORIZON * 1.1, u, col, 0.3)
	if flash > 0.0:
		g.blasts.burn(v, "pop", c, 1.0 - flash, HORIZON * 0.62, spin, -10.0, front, v.energy(col, 0.15))
	if charge > 0.0:
		_draw_spool(v, gt, col, charge, f, front)
	if e >= 0.0:
		g.blasts.burn(v, "nova", c, e, 150.0, 0.4, 10.0, front + 2.0, v.energy(col))
		g.blasts.burn(v, "ring", c, e, 320.0, 1.1, 14.0, front, v.energy(col))
		g.blasts.wave(c, 1150.0, e, col, 0.6)
		g.blasts.wave(c, 640.0, minf(1.0, e * 1.5), col, 0.1)

func _draw_spool(v, gt: Dictionary, col: Color, k: float, f: float, front: float):
	var c: Vector2 = gt.p
	var t := float(g.time)
	var bolts: Color = v.energy(col, 0.1 + 0.1 * f)
	if not (g.get("settings") != null and g.settings.get("motion", false)):
		var base := Vector2(gt.dir).angle() + PI / 8.0
		var beat := int(t * 14.0)
		for n in range(8):
			var sd := absi(hash(beat * 8 + n + str(gt.id).hash()))
			var na := base + TAU * n / 8.0
			var from := c + Vector2.from_angle(na) * (NODE_R - 26.0)
			Energy.orb(v, from, 7.0 + 9.0 * k, bolts, t + n * 0.3, 28.0, front + from.y - c.y)
			if (sd % 100) / 100.0 > 0.1 + 0.6 * k:
				continue
			# down on to the terraces, or across to the ball once it fires
			var to := c + Vector2.from_angle(na + ((sd >> 8) % 100) / 100.0 - 0.5) * HORIZON * lerpf(0.55, 0.12, k) * (1.0 - f)
			Energy.bolt(v, from, to, bolts, sd, 1.0 + 0.5 * k, 28.0, 26.0, front + 1.0, lerpf(-40.0, 14.0, f))
	# the ball at the bottom of the well, coming up as it fires
	var up := smoothstep(0.0, 0.6, f)
	var r := (12.0 + 26.0 * k) * (1.0 + 0.7 * up)
	Energy.orb(v, c, r, v.energy(col, 0.05 + 0.15 * f), t * 1.5, lerpf(-46.0, 12.0, up), front + 0.5)
	if f > 0.0:
		v.add_light(c, 40.0, 420.0, col.lerp(Color.WHITE, 0.5), 2.5 * f)
	if f > 0.55:
		var e := (f - 0.55) / 0.45
		g.blasts.burn(v, "nova", c, e * 0.45, 185.0, 1.0, 14.0, front + 3.0, v.energy(col, 0.05))
		g.blasts.burn(v, "ring", c, e * 0.6, 330.0, 0.3, 14.0, front, v.energy(col))
		g.blasts.wave(c, 900.0, e * 0.6, col, 0.8)
