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
## round an event horizon drawn in the territory's colour. The queue is
## alive: freighters hold station and drift, close up when one goes, the
## front ship accelerates into the horizon and is gone in a flash, and now
## and then a ship comes out of it and heads in-system.
const MODEL_SCALE := 2.0
const HORIZON := 172.0          # event horizon radius, inside the coils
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
	"rust": "Clan space: Clan patrols keep Clan law, not you. Little customs; watch for raiders.",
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
		return "You are serving time in Gravelock"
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
		bits.append("customs may scan you")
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
	if rng.randf() < customs_chance(gt):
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
		if rng.randf() < customs_chance(gt, t_to):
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
		queues[id] = {"n": _queue_target(gt), "t": QUEUE_STEP * 2.0, "flash": 0.0, "ships": [], "go": [], "out": [], "spin": rng.randf() * TAU, "rate": SPIN_IDLE}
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
			var wk := _well(gt, sink, _depth(0.0))
			p = p.lerp(wk[0], sink)
			var sc := 0.9 * float(wk[1]) * (1.0 - clampf((u - 0.85) / 0.15, 0.0, 1.0))
			if sc > 0.02 and v.has_sprite(str(e.m)):
				v.put(str(e.m), p, dir.angle(), sc)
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
		var mine := busy() and str(seq.id) == str(gt.id)
		var ph := phase() if mine else ""
		var q := _queue(gt)
		var w := 4.0 / maxf(0.2, g.zoom)
		var charge := 0.0
		if ph == "spool":
			charge = 1.0 - float(seq.t) / SPOOL
		elif ph == "fire":
			charge = 1.0
		_draw_horizon(dr, gt, col, q, charge, w)
		if ph == "spool" or ph == "fire":
			var f := 1.0 - float(seq.t) / FIRE_T if ph == "fire" else 0.0
			_draw_spool(dr, gt, col, charge, f, w)
		elif not burst.is_empty() and str(burst.id) == str(gt.id):
			_draw_burst(dr, gt, col, 1.0 - float(burst.t) / BURST_T, w)
		if float(q.flash) > 0.0:
			dr.ci.draw_circle(gt.p, HORIZON, Color(col.lerp(Color.WHITE, 0.7), float(q.flash) * 0.6))
		for e in q.go:
			# the hull's wake on the horizon as it goes through
			var u := float(e.t) / GO_T
			if u > 0.7:
				var r := HORIZON * (u - 0.7) / 0.3
				dr.ci.draw_arc(gt.p, r, 0, TAU, 48, Color(col.lerp(Color.WHITE, 0.5), 0.8 * (1.0 - (u - 0.7) / 0.3)), w * 1.5)
		var near := (g.S.player as Vector2).distance_to(gt.p) < 1600.0
		if g.zoom < 0.55 or near:
			dr.label(gt.p + Vector2(0, -290), str(gt.name).to_upper(), col, 8 if g.zoom >= 0.55 else int(clampf(8.0 / g.zoom, 8, 60)))

## v0.196: the horizon is the mouth of a well. Under it the portal drops
## away in voxel terraces to a glowing floor, seen in perspective from the
## camera: the deep end slides toward the camera and down the screen with
## the view's tilt, so flying round the gate shows its far inner wall and
## the well shifts against the coils (parallax). u is 0 at the horizon and
## 1 at the floor; depth (1.6 idle, more as it charges) is how far down it
## goes. Returns [centre, radius scale].
func _well(gt: Dictionary, u: float, depth: float) -> Array:
	var c: Vector2 = gt.p
	var eye: Vector2 = g.drawer.view.get_center() if g.get("drawer") != null else c
	var tn := tan(acos(clampf(g.tilt_sy(), 0.05, 1.0))) if g.has_method("tilt_sy") else 0.0
	var sc := 1.0 / (1.0 + u * depth)
	var off := (eye - c) * (1.0 - sc) * 0.6 + Vector2(0, tn * HORIZON * 0.55 * (1.0 - sc))
	off = off.limit_length(HORIZON * (1.0 - sc) * 0.85)
	return [c + off, sc]

func _depth(charge: float, f := 0.0) -> float:
	return (1.6 + 1.6 * charge) * (1.0 - 0.9 * f)

## The event horizon inside the coils: a liquid sheet in the territory's
## colour over the well, brightest at its rim, ripples running down the
## terraces to a glowing floor, slow caustic swirls winding down into it;
## charge (0..1) as the gate spools deepens it and makes it boil.
func _draw_horizon(dr, gt: Dictionary, col: Color, q: Dictionary, charge: float, w: float):
	var ci = dr.ci
	var c: Vector2 = gt.p
	var t := float(g.time)
	var deep := col.darkened(0.7)
	var depth := _depth(charge)
	var spin := float(q.spin)
	ci.draw_circle(c, HORIZON, Color(deep, 0.75 + 0.2 * charge))
	# the terraces, top to floor: each a step down, lighter as it nears
	# the light, its lip lit and a ring of voxel blocks turning faster the
	# deeper it is (the vortex)
	var layers := 7
	for i in range(layers):
		var u0 := float(i) / float(layers)
		var u1 := (float(i) + 0.55) / float(layers)
		# the step's wall (lit by the floor's light, brighter deeper down),
		# then its tread, so each terrace shows a crescent of wall on its far
		# side and a dark ledge
		var ww := _well(gt, u0, depth)
		var wt := _well(gt, u1, depth)
		var wall := col.darkened(0.55 - 0.45 * u0)
		var tread := deep.lerp(col.darkened(0.35), u1 * u1)
		if i > 0:
			ci.draw_circle(ww[0], HORIZON * float(ww[1]), Color(wall, 0.95))
		ci.draw_circle(wt[0], HORIZON * float(wt[1]), Color(tread, 0.95))
		ci.draw_arc(wt[0], HORIZON * float(wt[1]), 0, TAU, 56, Color(col.lerp(Color.WHITE, 0.3), 0.25 + 0.3 * u1), w * 0.8)
		var wc: Vector2 = wt[0]
		var r := HORIZON * float(wt[1])
		var nb := 16 - i
		var bs := 8.0 * float(wt[1]) + 2.0
		var turn := spin * (0.4 + 1.6 * u1) * (1.0 if i % 2 else -0.7) + float(i) * 0.5
		for b in range(nb):
			var ang := turn + TAU * float(b) / float(nb)
			var bp := wc + Vector2.from_angle(ang) * (r - bs * 1.4)
			ci.draw_rect(Rect2(bp - Vector2(bs, bs), Vector2(bs, bs) * 2.0), Color(deep.lerp(col, 0.15 + 0.35 * u1), 1.0))
			ci.draw_rect(Rect2(bp - Vector2(bs, bs), Vector2(bs * 2.0, bs * 0.6)), Color(col.lerp(Color.WHITE, 0.2 + 0.3 * u1), 0.5 + 0.4 * charge))
	# the floor's light
	var fl := _well(gt, 1.0, depth)
	var fr := HORIZON * float(fl[1])
	ci.draw_circle(fl[0], fr * 0.9, Color(col.lerp(Color.WHITE, 0.2), 0.5 + 0.3 * charge))
	ci.draw_circle(fl[0], fr * 0.5, Color(col.lerp(Color.WHITE, 0.6), 0.5 + 0.4 * charge))
	ci.draw_circle(fl[0], fr * 0.22, Color(col.lerp(Color.WHITE, 0.9), 0.6 + 0.4 * charge))
	# ripples running down the terraces
	var speed := 0.35 + 1.6 * charge
	for i in range(5):
		var z := fposmod(float(i) / 5.0 + t * speed * 0.25, 1.0)
		var wz := _well(gt, z, depth)
		var wob := sin(t * 1.7 + i * 2.1) * 3.0
		ci.draw_arc(wz[0], HORIZON * float(wz[1]) * 0.92 + wob, 0, TAU, 48, Color(col.lerp(Color.WHITE, 0.4), (0.12 + 0.22 * charge) * sin(z * PI)), w * (0.5 + 0.9 * (1.0 - z)))
	# caustic swirls winding down into the well
	for arm in range(3):
		var prev := Vector2.INF
		for sgi in range(16):
			var u2 := float(sgi) / 15.0
			var ws := _well(gt, u2, depth)
			var ang2 := -spin * 0.8 + TAU * float(arm) / 3.0 + u2 * 2.6 + sin(t * 0.7 + u2 * 4.0) * 0.12
			var pt: Vector2 = ws[0] + Vector2.from_angle(ang2) * HORIZON * float(ws[1]) * 0.8
			if prev != Vector2.INF:
				ci.draw_line(prev, pt, Color(col.lerp(Color.WHITE, 0.4 * u2), (0.12 + 0.25 * charge) * (0.4 + u2)), w * (0.5 + 0.9 * (1.0 - u2)))
			prev = pt
	# the rim where the field meets the coils
	ci.draw_arc(c, HORIZON - w, 0, TAU, 72, Color(col.lerp(Color.WHITE, 0.45), 0.75), w * 1.6)
	ci.draw_arc(c, HORIZON - w * 3.0, 0, TAU, 72, Color(col, 0.35), w * 2.5)

## The portal charging (k 0..1 over the spool) and firing (f 0..1): arcs of
## energy leap from the eight emitter nodes onto the horizon, the sheet
## winds into a vortex round a white core, and at the fire the vortex
## collapses, then a flash and a shockwave as you go.
func _draw_spool(dr, gt: Dictionary, col: Color, k: float, f: float, w: float):
	var ci = dr.ci
	var c: Vector2 = gt.p
	var t := float(g.time)
	var reduced: bool = g.settings.get("motion", false) if g.get("settings") != null else false
	var hot := col.lerp(Color(1, 1, 1), 0.35 + 0.5 * f)
	var spin := float(_queue(gt).spin)
	# emitter arcs: each node's lens fires onto the horizon
	if not reduced:
		var base := Vector2(gt.dir).angle() + PI / 8.0
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 16.0) + abs(hash(str(gt.id)))
		for n in range(8):
			if rng.randf() > 0.15 + 0.85 * k:
				continue
			var na := base + TAU * n / 8.0
			var from: Vector2 = c + Vector2.from_angle(na) * (NODE_R - 30.0)
			var wd := _well(gt, rng.randf_range(0.2, 0.9), _depth(k, f))
			var to: Vector2 = wd[0] + Vector2.from_angle(na + rng.randf_range(-0.6, 0.6)) * rng.randf_range(10.0, HORIZON * 0.7) * float(wd[1]) * (1.0 - f * 0.7)
			var prev := from
			for sgi in range(1, 8):
				var u := float(sgi) / 7.0
				var pt := from.lerp(to, u) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 18.0 * (1.0 - absf(u - 0.5) * 2.0 + 0.15)
				ci.draw_line(prev, pt, Color(hot, 0.9), w * (1.2 - 0.6 * u))
				ci.draw_line(prev, pt, Color(col, 0.3), w * 3.0)
				prev = pt
			ci.draw_circle(from, 10.0 + 8.0 * k, Color(hot, 0.7))
	# the vortex: arms winding in, tighter and brighter as it charges
	# (the arms wind down the well; at the fire the well rises to meet you)
	var fill := clampf(k * 1.2, 0.0, 1.0) * (1.0 - f * 0.5)
	var depth := _depth(k, f)
	for arm in range(6):
		var prev2 := Vector2.INF
		for sgi in range(20):
			var u2 := float(sgi) / 19.0
			var ws := _well(gt, u2, depth)
			var r := HORIZON * float(ws[1]) * (1.0 - u2 * 0.75) * (1.0 - f * 0.85)
			var ang := -spin * 1.6 + TAU * float(arm) / 6.0 + u2 * (3.0 + 3.0 * k)
			var pt2: Vector2 = ws[0] + Vector2.from_angle(ang) * r
			if prev2 != Vector2.INF:
				ci.draw_line(prev2, pt2, Color(col.lerp(Color.WHITE, u2 * 0.7), fill * 0.6 * (0.3 + u2)), w * (0.6 + 1.8 * u2))
			prev2 = pt2
	var core: Vector2 = _well(gt, 1.0, depth)[0]
	ci.draw_circle(core, 14.0 + 22.0 * k * (1.0 - f) + 110.0 * f * f, Color(hot, 0.3 + 0.5 * k))
	if f > 0.0:
		# the fire: a white core, then a flash and a shockwave as you go
		ci.draw_circle(c, 20.0 + 60.0 * f, Color(1, 1, 1, 0.5 + 0.5 * f))
		if f > 0.7:
			var e := (f - 0.7) / 0.3
			ci.draw_arc(c, HORIZON + 560.0 * e, 0, TAU, 64, Color(hot, 1.0 - e), w * (6.0 - 4.0 * e))
			ci.draw_circle(c, HORIZON * 1.4 * e, Color(1, 1, 1, 0.6 * e))

## The arrival gate throws you out (e 0..1): a white flash off the horizon
## and a shockwave running out past the frame.
func _draw_burst(dr, gt: Dictionary, col: Color, e: float, w: float):
	var ci = dr.ci
	var c: Vector2 = gt.p
	var hot := col.lerp(Color.WHITE, 0.5 * (1.0 - e))
	ci.draw_circle(c, HORIZON, Color(1, 1, 1, 0.7 * (1.0 - e) * (1.0 - e)))
	ci.draw_arc(c, HORIZON + 950.0 * e, 0, TAU, 72, Color(hot, (1.0 - e) * 0.9), w * (7.0 - 5.0 * e))
	ci.draw_arc(c, HORIZON + 520.0 * e, 0, TAU, 64, Color(col, (1.0 - e) * 0.5), w * 2.0)
