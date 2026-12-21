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
## v0.188 gate animation: after the spool the ring fires (FIRE_T s, skipped
## in smoke tests): the vortex inside it collapses onto the ship, a flash and
## a shockwave, then the tunnel in the gate's territory colour. The far gate
## throws you out of a shockwave of its own (BURST_T s).
const FIRE_T := 1.1
const BURST_T := 1.4
const SEGMENTS := 8             # ring segments that spin up with the spool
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
		queues[id] = {"n": _queue_target(gt), "t": QUEUE_STEP * 2.0, "flash": 0.0}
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
		if str(gt.id) == mine:
			continue
		q.t = float(q.t) - dt
		if float(q.t) <= 0.0:
			q.t = QUEUE_STEP * 2.0 + rng.randf() * QUEUE_STEP * 2.0
			var tgt := _queue_target(gt)
			if int(q.n) > 0 and (int(q.n) > tgt or rng.randf() < 0.5):
				q.n = int(q.n) - 1
				q.flash = 0.6
			elif int(q.n) < tgt + 1:
				q.n = int(q.n) + 1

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
		if not g.drawer.visible(gt.p, 600):
			continue
		var dir: Vector2 = gt.dir
		var side := dir.orthogonal()
		v.put("vx_struct_beacon", gt.p + side * 240.0, dir.angle(), 2.2)
		v.put("vx_struct_beacon", gt.p - side * 240.0, dir.angle(), 2.2)
		var q := _queue(gt)
		var n := int(q.n)
		if busy() and str(seq.id) == str(gt.id):
			n = int(seq.ahead)
		for k in range(mini(n, 4)):
			var m: String = FREIGHTERS[(k + abs(hash(str(gt.id)))) % FREIGHTERS.size()]
			if v.has_sprite(m):
				v.put(m, gt.p - dir * (480.0 + 200.0 * k) + side * 40.0, dir.angle(), 0.9)

func draw(dr, _wi: int):
	for gt in here_list():
		if not dr.visible(gt.p, 600):
			continue
		var col: Color = TERR_COLS.get(str(gt.terr), Color("#9fe8ff"))
		var mine := busy() and str(seq.id) == str(gt.id)
		var ph := phase() if mine else ""
		var pulse := 0.5 + 0.5 * sin(float(g.time) * (6.0 if ph == "spool" else 2.0))
		var q := _queue(gt)
		var a := 0.35 + 0.25 * pulse + float(q.flash)
		var w := 4.0 / maxf(0.2, g.zoom)
		dr.ci.draw_arc(gt.p, 230.0, 0, TAU, 64, Color(col, minf(1.0, a)), w)
		dr.ci.draw_arc(gt.p, 190.0, 0, TAU, 56, Color(col, minf(1.0, a * 0.6)), w * 0.6)
		if ph == "spool" or ph == "fire":
			var k := 1.0 - float(seq.t) / SPOOL if ph == "spool" else 1.0
			var f := 1.0 - float(seq.t) / FIRE_T if ph == "fire" else 0.0
			_draw_spool(dr, gt, col, k, f, w)
		elif not burst.is_empty() and str(burst.id) == str(gt.id):
			_draw_burst(dr, gt, col, 1.0 - float(burst.t) / BURST_T, w)
		if float(q.flash) > 0.0:
			dr.ci.draw_circle(gt.p, 220.0, Color(1, 1, 1, float(q.flash) * 0.5))
		var near := (g.S.player as Vector2).distance_to(gt.p) < 1600.0
		if g.zoom < 0.55 or near:
			dr.label(gt.p + Vector2(0, -270), str(gt.name).to_upper(), col, 8 if g.zoom >= 0.55 else int(clampf(8.0 / g.zoom, 8, 60)))

## The ring spinning up (k 0..1 over the spool) and firing (f 0..1): ring
## segments that spin faster and close up, arcs of energy from the beacons,
## a swirling vortex that fills the ring, and at the fire the vortex
## collapses to a white core, a flash and a shockwave.
func _draw_spool(dr, gt: Dictionary, col: Color, k: float, f: float, w: float):
	var ci = dr.ci
	var c: Vector2 = gt.p
	var t := float(g.time)
	var reduced: bool = g.settings.get("motion", false) if g.get("settings") != null else false
	var hot := col.lerp(Color(1, 1, 1), 0.35 + 0.5 * f)
	# spinning segments: start apart, close up into one ring as it charges
	var spin := t * (0.6 + 7.0 * k * k + 10.0 * f)
	var gap := lerpf(0.45, 0.05, k) * TAU / SEGMENTS
	for i in range(SEGMENTS):
		var a0 := spin + TAU * float(i) / SEGMENTS
		ci.draw_arc(c, 212.0, a0, a0 + TAU / SEGMENTS - gap, 10, Color(hot, 0.5 + 0.5 * k), w * (1.6 + 1.4 * k))
		ci.draw_arc(c, 248.0, -a0 * 0.7, -a0 * 0.7 + TAU / SEGMENTS * 0.5, 6, Color(col, 0.3 + 0.4 * k), w)
	# energy arcs from the beacons into the ring
	if not reduced:
		var side: Vector2 = Vector2(gt.dir).orthogonal()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 14.0) + abs(hash(str(gt.id)))
		for b in [side * 240.0, -side * 240.0]:
			if rng.randf() > 0.25 + 0.75 * k:
				continue
			var from: Vector2 = c + b
			var to: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * 200.0
			var prev := from
			for s in range(1, 7):
				var u := float(s) / 6.0
				var pt := from.lerp(to, u) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 26.0 * (1.0 - absf(u - 0.5) * 2.0 + 0.2)
				ci.draw_line(prev, pt, Color(hot, 0.85), w * 0.8)
				prev = pt
	# the vortex: spiral arms winding into the centre, filling as it charges
	var fill := clampf(k * 1.2, 0.0, 1.0) * (1.0 - f * 0.6)
	var arms := 5
	for arm in range(arms):
		var prev2 := Vector2.INF
		for s in range(18):
			var u2 := float(s) / 17.0
			var r := 190.0 * (1.0 - u2) * (1.0 - f * 0.85)
			var ang := spin * 1.5 + TAU * float(arm) / arms + u2 * 4.2
			var pt2 := c + Vector2.from_angle(ang) * r
			if prev2 != Vector2.INF:
				ci.draw_line(prev2, pt2, Color(col.lerp(Color.WHITE, u2 * 0.6), fill * 0.55 * (0.3 + u2)), w * (0.6 + 1.6 * u2))
			prev2 = pt2
	ci.draw_circle(c, 180.0 * (1.0 - f * 0.85), Color(col, 0.08 + 0.17 * k))
	ci.draw_circle(c, 30.0 + 50.0 * k * (1.0 - f) + 120.0 * f * f, Color(hot, 0.25 + 0.5 * k))
	if f > 0.0:
		# the fire: a white core, then a flash and a shockwave as you go
		ci.draw_circle(c, 20.0 + 60.0 * f, Color(1, 1, 1, 0.5 + 0.5 * f))
		if f > 0.7:
			var e := (f - 0.7) / 0.3
			ci.draw_arc(c, 230.0 + 500.0 * e, 0, TAU, 64, Color(hot, 1.0 - e), w * (6.0 - 4.0 * e))
			ci.draw_circle(c, 260.0 * e, Color(1, 1, 1, 0.6 * e))

## The arrival gate throws you out (e 0..1): a white flash, a shockwave
## running out past the ring, and its segments spinning down.
func _draw_burst(dr, gt: Dictionary, col: Color, e: float, w: float):
	var ci = dr.ci
	var c: Vector2 = gt.p
	var hot := col.lerp(Color.WHITE, 0.5 * (1.0 - e))
	ci.draw_circle(c, 220.0, Color(1, 1, 1, 0.6 * (1.0 - e) * (1.0 - e)))
	ci.draw_arc(c, 230.0 + 900.0 * e, 0, TAU, 72, Color(hot, (1.0 - e) * 0.9), w * (7.0 - 5.0 * e))
	ci.draw_arc(c, 230.0 + 500.0 * e, 0, TAU, 64, Color(col, (1.0 - e) * 0.5), w * 2.0)
	var spin := float(g.time) * 6.0 * (1.0 - e)
	for i in range(SEGMENTS):
		var a0 := spin + TAU * float(i) / SEGMENTS
		ci.draw_arc(c, 212.0, a0, a0 + TAU / SEGMENTS * 0.8, 10, Color(hot, 0.9 * (1.0 - e)), w * 2.4)
