extends CanvasLayer
## Trade exchanges in space and the way in and out of them. An exchange is a
## neutral commercial station you fly into to dock; the docking clamps and
## airlock cycle (AirlockSeq) play while the interior scene loads, so there
## is never a loading screen. Uses the scene layer (g.scenes) when it is
## present; otherwise hosts the interior itself the same way.

const FStyle := preload("res://src/factions/faction_style.gd")
const SCENE := "res://src/stations/station_deck.tscn"   # inside a station: one deck in its outside shape
const TUBE := "res://src/stations/tube_deck.tscn"        # or areas joined by a tube (tube_deck.gd)
const WALK := "res://src/stations/walk_deck.tscn"        # or a small one (walk_deck.gd)
const QUARTER := "res://src/stations/oruun_deck.tscn"   # the Oruun homes up its tower, where it has them
const DEN := "res://src/stations/interior.tscn"   # Gallows Rock's stacked halls (exchange.gd)
const HANGAR := "res://src/stations/hangar.tscn"
const MOTHER := "res://src/stations/mother_deck.tscn"   # aboard a mothership or war base
const FERMATA := "res://src/stations/home_deck.tscn"   # aboard the Oruun and Thessil home ship (galaxy/home_ship.gd)
const LAIR := "res://src/stations/lair_deck.tscn"   # aboard a criminal base (galaxy/dens.gd)
const LINE := "res://src/stations/line_deck.tscn"   # aboard a station of the old freight line (galaxy/line_yards.gd)
const CASINO := "res://src/stations/casino_deck.tscn"   # aboard the Perihelion (casino/space.gd)
const BASE := "res://src/stations/home_base.tscn"   # your walkable home base (v0.25)
const APPROACH_T := 2.6       # seconds the autopilot takes to bring you in
const ART_WAIT := 1.0         # over your bay, the longest you wait for art still loading
const AirlockSeq := preload("res://src/stations/airlock_seq.gd")
const DockRun := preload("res://src/stations/dock_run.gd")
const LiftRide := preload("res://src/stations/lift_ride.gd")
const TramLines := preload("res://src/stations/tram_lines.gd")
const Air := preload("res://src/art/air.gd")
const TubeDeck := preload("res://src/stations/tube_deck.gd")
const StationPlans := preload("res://src/stations/station_plans.gd")
const LiftCar := preload("res://src/stations/lift_car.gd")
const DOCK_R := 90.0          # fly this close to the lane's entry beacon to dock
const REARM_R := 420.0        # leave this far before you can dock again
## Exchanges are great stations: one solid body per station style, each its
## own lopsided shape (station_shapes.gd, written by
## art/voxel/pipeline/station_bodies.py), packed with districts, with a tower
## standing on it and docks round its edge. You dock at the dock that fits
## your hull class (open pads for S, a hangar hall for M and L, the capital
## hangar for XL, the mooring arm for X), flying in along its marked lane;
## the autopilot takes you through the mouth onto a bay. The hangar on the
## south side serves NPC traffic.
const Shapes := preload("res://src/stations/station_shapes.gd")
const XS_K := 2.0             # draw scale of the station pieces
const CORE_K := 2.6           # draw scale of the body and the central tower
const RING_R := 420.0         # about how far the body reaches from its centre
const LANE := 520.0           # lane length out from a dock's mouth
## The docks every station has; where each stands is the shape's own.
## len: the piece's length along the bearing (world units at its draw scale k, XS_K unless set); cls: hull
## classes it serves ("traffic": the NPC hangar); hw: lane half width; bay:
## where a docking ship comes to rest (x: fraction of len out from the piece's
## centre, y: world units across, + = the piece's model +y side).
const DOCKS := [
	{"model": "vx_xs_hangar_xl", "len": 616.0, "k": 2.6, "cls": ["XL"], "hw": 170.0, "bay": Vector2(0.15, -47.0)},
	{"model": "vx_xs_hangar_m", "len": 354.0, "cls": ["M", "L"], "hw": 80.0, "bay": Vector2(0.15, -69.0)},
	{"model": "vx_xs_pads", "len": 318.0, "cls": ["S"], "hw": 60.0, "bay": Vector2(0.245, -78.0)},
	{"model": "vx_xs_arm", "len": 474.0, "cls": ["X"], "hw": 150.0, "bay": Vector2(0.3, -180.0)},
	{"model": "vx_xs_hangar_m", "len": 354.0, "cls": ["traffic"], "hw": 80.0, "bay": Vector2(0.15, 69.0)},
]
## Overall radius (to the mouths of the longest docks), for clearance.
const BODY_R := 1200.0
const PAD_R := 46.0           # how close to a base pad starts the landing
const LANE_SPEED := 190.0
const SLOT := 62              # tint slot for the exchange's livery (voxel layer)
const LIVERY := Color("#c9a24a")

var g
var armed := true
var want_zone := ""           # the shop an auto-route is heading for
var route_pi := -1            # planet an auto-route is travelling to first
var shop_anywhere := false    # dev/tests: allow buying away from an exchange
var seq
# fallback host (no g.scenes)
var stage: Node2D
var veil: Control
var lift_seq                  # the ride in a lift (lift_ride.gd)
var tr := {}
var node: Node = null
var paused_before := false
var appr := {}                # docking approach in progress (space side)
var bay := 0                  # last bay you were given
var last_home := false        # the last dock was at your base
var last_port := {}           # and the dock itself (you come out of the one you went into)
var auto_in := true           # the autopilot docks and lands you (off in tests unless one turns it on)
var run                       # the flight in and out, seen from behind your ship (dock_run.gd)
var due := {}                 # the dock the autopilot brought you to: {pt, wi, idle}

func _init(game):
	g = game
	layer = 60
	seq = AirlockSeq.new()
	lift_seq = LiftRide.new(game)
	stage = Node2D.new()     # a CanvasItem, so mounted scenes stay under the veil
	add_child(stage)
	veil = Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.draw.connect(draw_veil)
	add_child(veil)
	auto_in = not g.smoke
	run = DockRun.new(g, self)

func _ready():
	var sc = g.get("scenes")
	if sc != null and sc.has_method("register_mode"):
		sc.register_sequence("airlock", seq)
		sc.register_mode("station_interior", {"scene": SCENE, "sequence": "airlock", "exit_sequence": "airlock", "keep_sim": true})

## Exchange stations at a planet (world positions). The galaxy module decides
## where exchanges are; until it does, the home planet has one.
func spots(wi: int) -> Array:
	var gx = g.get("galaxy")
	if gx != null and gx.has_method("exchange_spots"):
		return gx.exchange_spots(wi)
	return [Vector2(-950, -160)] if wi == 0 else []

func label(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	return str(g.db.systems[si].name) + " Exchange"

## A port's name on its lane sign and the dock prompt.
func port_label(pt: Dictionary) -> String:
	if str(pt.get("kind", "")) == "den":
		return str(g.universe.OUTLAW_NAME)
	if pt.has("mother"):
		return g.mothers.name_of(str(pt.mother))
	if pt.has("lair"):
		return str(g.dens.DENS[pt.lair].name)
	if str(pt.get("kind", "")) == "fermata":
		return "the " + str(g.fermata.NAME)
	if pt.has("casino"):
		return g.casino.space.NAME
	if pt.has("line"):
		return str(g.line.STATIONS[pt.line].name)
	return label(int(g.S.current))

# ------------------------------------------------------- outlaw port (v0.93)

## Gallows Rock (universe.gd outlaw_si): a hollowed rock with scrap pads, one
## lane in from the east. You dock as at an exchange; inside is the station
## concourse in its den dress (exchange.gd den).
const DEN_K := 2.2            # draw scale of the rock
const DEN_R := 260.0          # its solid body
const DEN_A := -0.3           # the lane's bearing out from the rock

func den_centre(wi: int) -> Vector2:
	if g.get("universe") == null or g.S.is_empty() or wi != int(g.universe.outlaw_wi()):
		return Vector2.INF
	return g.universe.outlaw_pos(wi)

func den_port(wi: int) -> Dictionary:
	var c := den_centre(wi)
	if c == Vector2.INF:
		return {}
	var dir := Vector2.from_angle(DEN_A)
	var door := c + dir * (DEN_R + 20.0)
	return {"k": DEN_K, "kind": "den", "c": c, "door": door, "entry": door + dir * LANE, "face": DEN_A + PI, "dir": dir,
		"hw": 70.0, "bay": c + dir * (DEN_R * 0.5), "piece": c, "a": DEN_A, "cls": ["S", "M", "L", "XL", "X"], "model": "den", "i": -1}

## Docked at the outlaw port (in its hangar or on its concourse)?
func at_den() -> bool:
	return node != null and "opts" in node and str(node.opts.get("style", "")) == "den"

func inside() -> bool:
	return node != null or (g.get("scenes") != null and g.scenes.has_method("in_mode") and g.scenes.in_mode() and str(g.scenes.mode) == "station_interior")

func busy() -> bool:
	return not tr.is_empty() or not appr.is_empty() or run.holds() or (g.get("scenes") != null and g.scenes.has_method("busy") and g.scenes.busy())

# ------------------------------------------------------- shopping rules

## Purchases happen only inside an exchange.
func can_buy() -> bool:
	return shop_anywhere or (inside() and not in_hangar())

func zone_name(zone: String) -> String:
	var Items := preload("res://src/stations/shop_items.gd")
	var z: int = Items.zone_index(zone)
	if z >= 0:
		var own: Array = []
		if not inside() and not (g.get("scenes") != null and g.scenes.in_mode()) and g.get("db") != null:      # out in space: the station here
			own = preload("res://src/stations/local_shops.gd").at(str(g.db.systems[g.db.system_of(int(g.S.current))].key), zone)
		return str((own if not own.is_empty() else Items.title(g, z))[0]).capitalize()
	return "the exchange"

## Buyer's guide for away from the exchange: up to 6 recommendations, best
## first, each {zone, shop, title, why, price, of: [kind, key] for its picture}. Read-only; buying happens at
## the exchange (route_to(zone) gets you there).
func advice() -> Array:
	var Items := preload("res://src/stations/shop_items.gd")
	var out: Array = []
	var cr := float(g.S.credits)
	var wi := int(g.S.current)
	var add := func(zone: String, title: String, why: String, price: float, score: float, what: Array):
		out.append({"of": what, "zone": zone, "shop": zone_name(zone), "title": title, "why": why, "price": price, "score": score})
	# ship upgrades: value per credit, mining and hauling first
	var weight := {"laser": 1.0, "cargo": 0.95, "engine": 0.6, "tractor": 0.7, "refine": 0.8, "droneTech": 0.75, "fuel": 0.4, "range": 0.45, "guns": 0.7}
	var why_up := {"laser": "Every mining tool on this ship cuts faster.", "cargo": "Fewer trips home per load of ore.",
		"engine": "Quicker trips between the belt and the station.", "tractor": "Pulls loose ore in from further away.",
		"refine": "Every sale pays more, fleet-wide.", "droneTech": "Your drones cut rock faster.",
		"fuel": "Longer range before refuelling.", "range": "Mine from a safer distance.",
		"guns": "This ship's guns and turrets hit harder."}
	for u in g.db.data.UP:
		var lvl: int = g.ups.level(u.key)
		if g.ups.lock(u.key) != "":
			continue
		var price := float(g.ups.cost(u.key))
		var sc: float = float(weight.get(u.key, 0.5)) * (1.0 + 0.5 / (1.0 + lvl)) / sqrt(maxf(price, 1.0) / 100.0)
		if u.key == "droneTech" and g.progress.units_total() < 3:
			sc *= 0.3
		add.call(Items.upgrade_zone(str(u.key)), "%s (%s %d)" % [u.name, "Mark" if u.has("ship") else "Lv", lvl + 1], why_up.get(u.key, str(u.desc)), price, sc, ["up", str(u.key)])
	# the next mining tool when it is within reach
	var wl: Array = g.db.data.EQUIPMENT.weapon
	for i in range(wl.size()):
		if g.ship.can_mine() and not g.S.owned.weapon.has(i) and g.equip_lock("weapon", i) == "":
			var c := float(wl[i].cost)
			if c < cr * 1.5:
				add.call("gear", str(wl[i].name), "A stronger mining tool. " + str(wl[i].get("desc", "")), c, 0.9 / sqrt(maxf(c, 1.0) / 300.0), ["tool", i])
			break
	# a bigger hull once you can comfortably afford one
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if not g.S.hull_owned.has(i) and g.hull_lock(i) == "" and float(h.price) > float(g.db.hull(int(g.S.hull_id)).price) * 1.5:
			var c2: float = g.hull_cost(i)
			if c2 < cr * 1.2:
				add.call("yard", str(h.name), "%s %s, class %s: %d cargo cells. Insured: claim ₢%s. %s" % [str(h.get("brand", "")).split(" ")[0], str(h.get("role", "hull")).to_lower(), h.get("cls", "S"), int(h.get("cargo", 10)), g.fmt(g.purchases.insure_fee(i)), "Sold at station yards and in capital cities." if str(h.get("cls", "S")) == "S" else "Sold on planets, in capital cities."], c2, 0.8, ["hull", i])
				break
	# station basics
	var have := {}
	for b in g.world().structures:
		have[str(b.key)] = true
	if not have.has("refinery") and g.industry.can_build("refinery"):
		add.call("modules", "Refinery", "A drop-off in the belt: shorter trips, better sale prices.", float(g.db.struct_by_key.refinery.cost), 1.2, ["struct", "refinery"])
	# the next schematic for your plants, when this shop sells one
	for k in ["refining", "steel", "electronics", "advanced_mfg"]:
		if not g.plans.has(k):
			if g.plans.lock(k) == "":
				add.call("modules", str(g.plans.def(k).name), str(g.plans.def(k).desc), g.plans.price(k), 1.0, ["plan", k])
			break
	# a few drones early
	if g.progress.units_total() < 4:
		add.call("fleet", "Mining drone", "Drones mine while you fly; a few early pay for themselves.", float(g.unit_cost(0)), 1.1, ["unit", 0])
	out.sort_custom(func(a, b): return a.score > b.score)
	return out.slice(0, 6)

## The nearest exchange: [planet index, position], or [] when none is open.
func nearest() -> Array:
	var cur := int(g.S.current)
	var here: Array = spots(cur)
	if not here.is_empty():
		var best: Vector2 = here[0]
		for p in here:
			if g.S.player.distance_to(p) < g.S.player.distance_to(best):
				best = p
		return [cur, best]
	var si: int = g.db.system_of(cur)
	var best_pi := -1
	var best_d := INF
	for pi in range(g.db.planets.size()):
		if pi == cur or not g.progress.planet_open(pi) or spots(pi).is_empty():
			continue
		var d := absf(float(g.db.system_of(pi) - si)) * 100.0 + absf(float(pi - cur))
		if d < best_d:
			best_d = d
			best_pi = pi
	return [] if best_pi < 0 else [best_pi, spots(best_pi)[0]]

## One click from any buy button: autopilot to the nearest exchange (jumping
## there first if it is at another planet), dock, and walk in at that shop.
func route_to(zone: String) -> bool:
	if inside() or busy():
		return false
	var n := nearest()
	if n.is_empty():
		g.notify("No trade exchange in reach yet: chart more of the galaxy", Color("#ff6b4a"))
		return false
	want_zone = zone
	if g.ui.has_method("close"):
		g.ui.close()
	if int(n[0]) == int(g.S.current):
		armed = true
		g.set_waypoint(entry_of(n[1]))
		g.notify("Autopilot: docking at the exchange (" + zone_name(zone) + ")", Color("#56d8ff"))
	else:
		route_pi = int(n[0])
		g.notify("Route to the " + str(g.db.planets[route_pi].name) + " exchange (" + zone_name(zone) + ")", Color("#56d8ff"))
		var sc = g.get("scenes")
		if sc != null and sc.has_method("jump"):
			sc.jump(route_pi)
		else:
			g.travel(route_pi)
	return true

# ------------------------------------------------------------ docking

## One dock of the station at c, as a port: {kind, c, door (the mouth),
## entry (the lane's outer beacon), face (heading into the dock), dir (the
## lane's outward direction), hw (lane half width), bay (where a docking ship
## comes to rest), piece (the dock's centre), a, cls, model, i}.
func dock_port(c: Vector2, i: int, wi := -1) -> Dictionary:
	var d: Dictionary = DOCKS[i]
	var at: Array = Shapes.SHAPES[shape(wi)].docks[i]
	var a := deg_to_rad(float(at[0]))
	var dir := Vector2.from_angle(a)
	var side := dir.orthogonal()
	var L := float(d.len)
	var piece := c + Vector2(at[1], at[2]) + dir * (L * 0.5 - 12.0)
	var door := piece + dir * (L * 0.5)
	var bv: Vector2 = d.bay
	var bay_p := piece + dir * (L * bv.x) + side * bv.y
	return {"k": float(d.get("k", XS_K)), "kind": "exchange", "c": c, "door": door, "entry": door + dir * LANE, "face": a + PI, "dir": dir,
		"hw": float(d.hw), "bay": bay_p, "piece": piece, "a": a, "cls": d.cls, "model": str(d.model), "i": i}

## How far the blast gate across a dock's mouth is open, 0 shut ..
## 1 open: it opens as you run in along the lane (or dock) and shuts once
## you have flown clear. The traffic hangar stands open for its ships.
## _draw_gate() draws the leaves; a dock without one ignores this.
const GATE_T := 1.8             # seconds from shut to open
var gates := {}                 # "wi|dock centre|i" -> [k, when it was last asked]

func gate_k(pt: Dictionary) -> float:
	if "traffic" in pt.cls:
		return 1.0
	var key := "%d|%s|%d" % [int(g.S.current), pt.c, int(pt.i)]
	var want := 1.0 if gate_wanted(pt) else 0.0
	var now: float = g.time
	var st: Array = gates.get(key, [want, now])      # first seen: already where it should be
	# not asked for a while (docked, off screen): it has long finished moving
	var dt := now - float(st[1])
	st = [want if dt < 0.0 or dt > 5.0 else move_toward(float(st[0]), want, dt / GATE_T), now]
	gates[key] = st
	return st[0]

func gate_wanted(pt: Dictionary) -> bool:
	if not appr.is_empty() and appr.get("gate") == [pt.c, pt.i]:
		return true
	if g.traffic.departures.at_gate(pt):
		return true
	var lp := lane_pos(pt, g.S.player)
	return lp.y < float(pt.hw) * 1.2 and lp.x < LANE * 0.95 and lp.x > -float(pt.get("len", 700.0))

## Every dock of every exchange at a planet (traffic, drawing).
func all_ports(wi: int) -> Array:
	var out: Array = []
	for p in spots(wi):
		for i in range(DOCKS.size()):
			out.append(dock_port(p, i, wi))
	return out

## The dock of the exchange at c that takes a hull class.
func dock_for(c: Vector2, cls: String, wi := -1) -> Dictionary:
	for i in range(DOCKS.size()):
		if cls in DOCKS[i].cls:
			return dock_port(c, i, wi)
	return dock_port(c, 1, wi)

func my_class() -> String:
	return str(g.db.hull(int(g.S.hull_id)).get("cls", "S"))

## The NPC traffic hangar of the exchange at a planet (faces south).
func traffic_port(wi: int) -> Dictionary:
	var sp: Array = spots(wi)
	return dock_for(sp[0], "traffic", wi) if not sp.is_empty() else {}

## Solid parts of the exchanges at a planet: [centre, radius] circles over
## the station's body and each dock's walls. The space between the docks is
## open.
var _bodies := {}               # wi -> [centre, circles] (the layout never moves)

func bodies(wi: int) -> Array:
	var sp: Array = spots(wi)
	var key: Vector2 = sp[0] if not sp.is_empty() else Vector2.INF
	var hit = _bodies.get(wi)
	if hit != null and hit[0] == key:
		return hit[1]
	var out: Array = []
	_bodies[wi] = [key, out]
	var dc := den_centre(wi)
	if dc != Vector2.INF:
		out.append([dc, DEN_R])
	for c in sp:
		for q in Shapes.SHAPES[shape(wi)].solid:
			out.append([c + Vector2(q[0], q[1]), float(q[2])])
		for i in range(DOCKS.size()):
			var pt := dock_port(c, i, wi)
			var L := float(DOCKS[i].len)
			if str(pt.model) == "vx_xs_arm":
				continue
			# the side walls; the lane down the middle stays open
			for sgn in [-1.0, 1.0]:
				var w := L * 0.42
				for f in [0.2, 0.75]:
					out.append([(pt.piece as Vector2) + (pt.dir as Vector2) * (L * (f - 0.5)) + (pt.dir as Vector2).orthogonal() * sgn * w, L * 0.1])
	return out

## Places you can dock at this planet: the exchange dock for the hull you
## fly (mouth and lane), and your base hub (its landing pads).
func ports(wi: int) -> Array:
	var out: Array = []
	var cls := my_class()
	for p in spots(wi):
		out.append(dock_for(p, cls, wi))
	var dp := den_port(wi)
	if not dp.is_empty():
		out.append(dp)
	out.append_array(g.mothers.ports(wi))
	out.append_array(g.dens.ports(wi))
	out.append_array(g.fermata.ports(wi))
	out.append_array(g.yards.ports(wi))
	out.append_array(g.casino.space.ports(wi))
	if g.get("base") != null and g.base.has_hub(wi) and g.base_hull.on(wi):
		# your home: the roof door over your ship's own bay, nose to the north as she stands inside
		var dr: Dictionary = g.base_hull.door()
		out.append({"kind": "base", "c": Vector2.ZERO, "door": dr.p, "entry": dr.p, "face": -PI * 0.5, "r": maxf(PAD_R, float(dr.r)), "half": dr.half})
	elif g.get("base") != null and g.base.has_hub(wi):
		var K: float = g.industry.HUB_SCALE
		var pads: Array = [Vector2(24.9, -24.9) * 1.5 * K, Vector2(-24.9, 24.9) * 1.5 * K]
		for pd in pads:
			out.append({"kind": "base", "c": Vector2.ZERO, "door": pd, "entry": pd + (pd as Vector2).normalized() * 70.0, "face": (pd as Vector2).angle() + PI})
	return out

## The lane entry beacon of your dock at the exchange at p (autopilot target).
func entry_of(p: Vector2, wi := -1) -> Vector2:
	return dock_for(p, my_class(), wi).entry

## Where you are along a dock's lane: x = distance out from the mouth, y =
## distance from the centre line.
func lane_pos(pt: Dictionary, p: Vector2) -> Vector2:
	var dir: Vector2 = pt.dir
	var rel: Vector2 = p - (pt.door as Vector2)
	return Vector2(rel.dot(dir), absf(rel.dot(dir.orthogonal())))

## How close to a base's landing pad starts the landing.
func pad_r(pt: Dictionary) -> float:
	return float(pt.get("r", PAD_R))

func _ready_to_dock(pt: Dictionary) -> bool:
	var pl: Vector2 = g.S.player
	if str(pt.kind) == "base":
		return pl.distance_to(pt.door) < pad_r(pt) and (g.S.velocity as Vector2).length() < 140.0
	# inside the lane, or at its entry beacon
	var lp := lane_pos(pt, pl)
	var in_lane: bool = lp.y < float(pt.hw) and lp.x > 0.0 and lp.x < LANE
	return in_lane or pl.distance_to(pt.entry) < DOCK_R

func _process(dt: float):
	if g.S.is_empty():
		return
	run.step(dt)
	_near_zoom()
	if inside():
		g.msiege.aboard(dt)
		if g.msiege.on_deck() != "":
			veil.queue_redraw()
	if not tr.is_empty():
		step_fallback(dt)
		return
	if not appr.is_empty():
		step_approach(dt)
		return
	if inside() or busy():
		return
	if not due.is_empty():
		_bring_in(dt)
		return
	if route_pi >= 0 and int(g.S.current) == route_pi:
		# arrived at the exchange's planet: fly the last leg
		route_pi = -1
		var sp: Array = spots(int(g.S.current))
		if not sp.is_empty():
			armed = true
			g.set_waypoint(entry_of(sp[0]))
	# v0.58: docking is a button (the interact key, src/flight/interact.gd
	# reads port_here()). Only a route you asked for (Buyer's guide "go to
	# the shop") or the auto-dock setting still docks you on arrival.
	var near_any := false
	var auto: bool = want_zone != "" or bool(g.settings.get("auto_dock", false))
	for pt in ports(int(g.S.current)):
		var d: float = g.S.player.distance_to(pt.entry)
		if d > REARM_R + LANE:
			continue
		near_any = true
		if auto and armed and _ready_to_dock(pt) and not g.smoke and not pt.has("mother") and not pt.has("lair") and str(pt.kind) != "fermata":
			dock(pt)
			return
	if not near_any:
		armed = true

## Near a great station the camera pulls back so it fits on screen, and
## eases back to where you had it once you leave (unless you zoomed since).
const NEAR_ZOOM := 0.42
var zoom_before := -1.0
func _near_zoom():
	if inside() or g.get("zoom_target") == null:
		return
	var sp: Array = spots(int(g.S.current))
	var d: float = INF if sp.is_empty() else g.S.player.distance_to(sp[0])
	if d < BODY_R + 900.0 and zoom_before < 0.0 and float(g.zoom_target) > NEAR_ZOOM:
		zoom_before = float(g.zoom_target)
		g.zoom_target = NEAR_ZOOM
	elif d > BODY_R + 1600.0 and zoom_before > 0.0:
		if absf(float(g.zoom_target) - NEAR_ZOOM) < 0.01:
			g.zoom_target = zoom_before
		zoom_before = -1.0

## The port whose docking zone you are in now ({} = none): the interact key
## docks there. Keyed off ports() and _ready_to_dock(), so it follows the
## station's geometry.
func port_here() -> Dictionary:
	if g.S.is_empty() or inside() or busy():
		return {}
	var pl: Vector2 = g.S.player
	for pt in ports(int(g.S.current)):
		# over your base pad at any speed: the landing autopilot slows you
		if _ready_to_dock(pt) or (str(pt.kind) == "base" and pl.distance_to(pt.door) < pad_r(pt) * 1.4):
			return pt
	return {}

# A trip the autopilot flies ends in the dock: it lands you at home and docks
# you at stations. Take the stick and she is yours; let go and it goes on.
const LET_GO := 0.8           # s off the stick before the autopilot has her again
const TAKE := 0.25            # s on the stick before it is you who flies
const DUE_R := 250.0          # flown further than this past the lane: you changed your mind

## Where the autopilot flies to land you at your base here (the hub's middle
## when there is nowhere to land).
func home_point() -> Vector2:
	var best := Vector2.ZERO
	if auto_in:
		for pt in ports(int(g.S.current)):
			if str(pt.kind) == "base" and (best == Vector2.ZERO or g.S.player.distance_to(pt.door) < g.S.player.distance_to(best)):
				best = pt.door
	return best

## A waypoint put on a station or on your base means its dock.
func snap(p: Vector2) -> Vector2:
	var wi := int(g.S.current)
	if not auto_in:
		return p
	for pt in ports(wi):
		if str(pt.kind) == "base":
			if g.base_hull.plan().box.has_point(p) if g.base_hull.on(wi) else p.length() < g.industry.HUB_BODY_R * 1.4:
				return home_point()
		elif str(pt.kind) == "exchange" and p.distance_to(pt.c) < RING_R:
			return pt.entry
	return p

## The autopilot has reached the end of its trip: if that is a dock, it takes
## you in.
func arrived(dest: Vector2):
	if inside() or busy():
		return
	var pt := port_to(dest)
	if not pt.is_empty():
		due = {"pt": pt, "wi": int(g.S.current), "idle": LET_GO}

## The dock the autopilot takes you into when a trip ends at p ({} = none).
func port_to(p: Vector2) -> Dictionary:
	if auto_in:
		for pt in ports(int(g.S.current)):
			if p.distance_to(pt.entry) < 30.0 or p.distance_to(pt.door) < 30.0:
				return pt
	return {}

func _bring_in(dt: float):
	var pt: Dictionary = due.pt
	if int(due.wi) != int(g.S.current) or g.ship.autopilot or g.S.player.distance_to(pt.door) > DUE_R + LANE:
		due = {}
		return
	if g.paused or g.scenes.in_mode() or g.ui.blocking():
		return                    # a window is up, or you are walking your ship: she waits
	due.idle = float(due.idle) + dt if g.controls.move_vector().length() < 0.1 else 0.0
	if float(due.idle) < LET_GO:
		return
	due = {}
	var o: Dictionary = g.interact.dock_offer(pt)
	if g.ship.cruise_block(Vector2.ZERO) == "hostiles near":
		g.notify("Hostiles close by: the autopilot won't dock in a fight", Color("#ff8a4a"))
	elif str(o.held) != "":
		g.notify(str(o.held), Color("#ff8a4a"))
	elif str(o.short) in ["DOCK", "LAND"]:       # not the bill of a station you robbed
		o.run.call()

## You took the stick on the way in: she is yours until you let go.
func _taken_over(dt: float) -> bool:
	if not auto_in or (appr.path as Array).is_empty():
		return false
	if g.controls.move_vector().length() < 0.1:
		appr.free = true          # let go since you pressed dock
		appr.stick = 0.0
		return false
	appr.stick = float(appr.get("stick", 0.0)) + dt
	if not bool(appr.get("free", false)) or float(appr.stick) < TAKE:
		return false
	due = {"pt": last_port, "wi": int(g.S.current), "idle": 0.0}
	want_zone = str((appr.opts as Dictionary).get("zone", ""))
	appr = {}
	veil.queue_redraw()
	g.notify("You have the stick. Let go and the autopilot takes her in", Color("#7fd3ff"))
	return true

## Docking is a procedure: the station grants a bay, the autopilot takes the
## ship in along the lane and through the hangar door (or down onto your
## base's pad) while the hangar and the concourse load in the background; a
## short fade lands you on the bay, where the landing finishes in the hangar
## scene itself.
func dock(pt := {}) -> bool:
	if inside() or busy():
		return false
	armed = false
	due = {}
	var wi := int(g.S.current)
	if pt.is_empty():
		# no port named (dev flags, tests): the nearest exchange, else your base
		var ps: Array = ports(wi)
		for q in ps:
			var better: bool = pt.is_empty() or (str(q.kind) == "exchange" and str(pt.kind) != "exchange") or (str(q.kind) == str(pt.kind) and g.S.player.distance_to(q.entry) < g.S.player.distance_to(pt.entry))
			if better:
				pt = q
	if pt.has("mother") and g.mothers.refusal(g.mothers.by_id(str(pt.mother))) != "":
		return false
	if pt.has("lair") and g.dens.refusal(str(pt.lair)) != "":
		return false
	if pt.has("casino") and g.bigjob.refusal() != "":
		return false
	last_port = pt
	g.traffic.departures.arrive()
	var home: bool = str(pt.get("kind", "exchange")) == "base"
	var opts := {"wi": wi, "label": label(wi).to_upper(), "sub": "Neutral trade concourse · all vendors", "zone": want_zone}
	want_zone = ""
	if home:
		opts["label"] = ("HOME BASE · " if wi == g.base.base_wi() else "YOUR STATION · ") + str(g.db.planets[wi].name).to_upper()
		opts["sub"] = "Your hangar · base concourse" if wi == g.base.base_wi() else "Your hangar · station decks"
		opts["home"] = true
	elif str(pt.get("kind", "")) == "den":
		opts["label"] = str(g.universe.OUTLAW_NAME).to_upper()
		opts["sub"] = "Outlaw port · no questions asked"
		opts["style"] = "den"
	elif pt.has("mother"):
		opts.merge(g.mothers.dock_opts(str(pt.mother)), true)
	elif pt.has("lair"):
		opts.merge(g.dens.dock_opts(str(pt.lair)), true)
	elif str(pt.kind) == "fermata":
		opts.merge(g.fermata.dock_opts(), true)
	elif pt.has("casino"):
		opts.merge(g.casino.space.dock_opts(), true)
	elif pt.has("line"):
		opts.merge(g.yards.dock_opts(str(pt.line)), true)
	else:
		# task 5.7: the station wears its region's style (faction_style.gd)
		var rk: String = FStyle.station_key(g, g.galaxy.system_of(wi))
		opts["region"] = rk
		opts["sub"] = str(FStyle.station(rk).sub)
		if rk == "concord":
			opts["style"] = "white"
	bay = (bay + 1 + randi() % 3) % 4
	opts["bay"] = bay
	last_home = home
	opts["arrive"] = true
	g.S.velocity = Vector2.ZERO
	g.ship.autopilot = false      # or it holds the ship at its waypoint, off the dock's own path
	# v0.62: at home you land in your own hangar, through its space door,
	# like at a station; its lift goes up into your base, beside the bay
	# your ship berths in (at_bay), or by the hub's lift if it has none
	var dest := HANGAR
	if home and home_bay(wi):
		opts["at_bay"] = true
	# v0.179 a hub base's hangar gallery: you set down through the roof of
	# your ship's own bay, at the helm (home_base.gd arrive)
	var gallery := home and gallery_bay(wi)
	if gallery:
		dest = BASE
	ResourceLoader.load_threaded_request(dest)
	ResourceLoader.load_threaded_request(hall_scene(opts))
	var ld = g.get("loader")
	if ld != null:
		ld.want_mode_art("hangar")
		ld.want_mode_art("station_interior")
	if g.smoke:
		_swap(dest, opts)
		return true
	var path: Array = []
	var flown := can_dock_run(pt) and not gallery
	if flown:
		# the flown docking (hangar.gd, bay_fly.gd): onto the lane, then the
		# hangar's own camera and you fly her in through the door
		opts["flown"] = true
		if not home:
			var lp := lane_pos(pt, g.S.player)
			path = [(pt.door as Vector2) + (pt.dir as Vector2) * clampf(lp.x, 160.0, LANE)]
	elif not pt.is_empty():
		if home:
			path = [pt.door]
		else:
			# join the lane at its centre line, slow in through the mouth and
			# set down on the bay inside
			var dir: Vector2 = pt.dir
			var lp := lane_pos(pt, g.S.player)
			var join: Vector2 = (pt.door as Vector2) + dir * clampf(lp.x, 60.0, LANE)
			path = [join, pt.door, pt.bay]
			opts["dock_cls"] = str(pt.cls[0])
	appr = {"t": 0.0, "path": path, "face": float(pt.get("face", -PI * 0.5)), "home": home, "opts": opts, "k": 0.0, "scene": dest, "flown": flown, "gate": [pt.get("c"), pt.get("i")]}
	if run.shows(pt):
		# seen from behind your ship, into the place itself; the hangar takes over with her over the pad
		appr.path = []
		appr.run = true
		opts["over_pad"] = true
		run.into(pt)
	g.audio.play("tick", Vector2.ZERO)
	return true

## Your base on this planet berths the ship you fly, so you land in (and
## launch from) its bay in the base itself.
func home_bay(wi: int) -> bool:
	if g.get("base") == null or not g.base.has_hub(wi) or g.get("home") == null:
		return false
	# v0.77: a station you own has its own bays
	var keep: int = g.home.site
	g.home.use_site(wi)
	var r: bool = g.home.bay_of(int(g.S.hull_id)) >= 0
	g.home.site = keep
	return r

## v0.179 your base here is a hub with a hangar gallery bay for the ship
## you fly: you land in and launch from that bay, walking its deck.
func gallery_bay(wi: int) -> bool:
	if not home_bay(wi):
		return false
	var keep: int = g.home.site
	g.home.use_site(wi)
	var r: bool = g.home.is_hub()
	g.home.site = keep
	return r

## Wake up in your base (the guided start of a new game): the base scene
## mounts beside your ship in its bay (v0.28), where you launch from.
func enter_base() -> bool:
	if inside() or busy() or g.get("base") == null or not g.base.has_hub(int(g.S.current)):
		return false
	var wi := int(g.S.current)
	var opts := {"wi": wi, "home": true, "bay": bay, "label": ("HOME BASE · " if wi == g.base.base_wi() else "YOUR STATION · ") + str(g.db.planets[wi].name).to_upper(), "sub": "Your hangar · base concourse"}
	if home_bay(wi):
		opts["at_bay"] = true
	last_home = true
	g.S.velocity = Vector2.ZERO
	ResourceLoader.load_threaded_request(HANGAR)
	if g.smoke:
		_swap(BASE, opts)
		return true
	_begin(BASE, opts, "fade")
	return true

## The approach in space: the autopilot flies the ship along the lane and
## in through the door (or down onto the pad), slowing as it goes; the
## station's docking card ticks through and the art loads meanwhile.
func step_approach(dt: float):
	if bool(appr.get("run", false)):
		_step_run(dt)
		return
	if _taken_over(dt):
		return
	appr.t += dt
	var path: Array = appr.path
	if not path.is_empty():
		var to: Vector2 = path[0]
		var d: Vector2 = to - g.S.player
		var last := path.size() == 1
		var spd := LANE_SPEED * (clampf(d.length() / 120.0, 0.25, 1.0) if last else 1.0)
		var face := float(appr.face) if last or d.length() < 4.0 else d.angle()
		g.S.facing = lerp_angle(float(g.S.facing), face, minf(1.0, dt * 4.0))
		if d.length() <= spd * dt:
			g.S.player = to
			path.pop_front()
		else:
			g.S.player = (g.S.player as Vector2) + d.normalized() * spd * dt
	else:
		appr.k = minf(1.0, float(appr.k) + dt / 0.8)
	g.S.velocity = Vector2.ZERO
	if g.get("camera") != null:
		g.camera.position = g.S.player
	veil.queue_redraw()
	var dest: String = str(appr.get("scene", HANGAR))
	var loaded := ResourceLoader.load_threaded_get_status(dest) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
	var ld = g.get("loader")
	if bool(appr.get("flown", false)):
		if path.is_empty() and float(appr.t) >= 1.0:
			var fo: Dictionary = appr.opts
			appr = {}
			_begin(dest, fo, "fade")
		return
	if not path.is_empty() or float(appr.k) < 1.0 or float(appr.t) < APPROACH_T:
		return
	# the loader also has the planet's whole belt and all you ever saw here in
	# its queue, minutes of it in a browser: you don't hang over your bay for
	# that. What is missing loads behind the fade, or as it is drawn
	appr.wait = float(appr.get("wait", 0.0)) + dt
	if (loaded and (ld == null or not ld.busy())) or float(appr.wait) >= ART_WAIT:
		var o: Dictionary = appr.opts
		appr = {}
		_begin(dest, o, "fade")

## The same, flown behind your ship (dock_run.gd): she hangs over her bay until
## the scene is there, and it comes up behind the picture.
func _step_run(dt: float):
	appr.t += dt
	g.S.velocity = Vector2.ZERO
	if run.k >= 1.0 and last_port.has("door"):
		g.S.player = last_port.door
		g.S.facing = float(appr.face)
		if g.get("camera") != null:
			g.camera.position = g.S.player
	if not run.there():
		return
	appr.wait = float(appr.get("wait", 0.0)) + dt
	var dest: String = str(appr.scene)
	var ld = g.get("loader")
	if ResourceLoader.load_threaded_get_status(dest) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or (ld != null and ld.busy() and float(appr.wait) < ART_WAIT):
		return
	var o: Dictionary = appr.opts
	appr = {}
	_swap(dest, o)
	run.fade_off()

## The walkable scene of the station you are docked at.
func hall_scene(o: Dictionary) -> String:
	if o.has("fermata"):
		return FERMATA
	if o.has("casino"):
		return CASINO
	if o.has("line"):
		return LINE
	if bool(o.get("quarter", false)):
		return QUARTER
	if str(o.get("style", "")) == "den":
		return DEN
	var own: String = TubeDeck.plan_of(g, int(o.get("wi", g.S.current)))
	return SCENE if own == "" else WALK if TubeDeck.Tube.PLANS[own].has("foot") else TUBE

## Hangar lift up to the concourse (an auto-routed pilot walks in at the
## shop they were heading for).
func to_concourse(opts := {}) -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o.merge(opts, true)
	# at your own base the lift goes up into the base, not a concourse
	var dest := BASE if bool(o.get("home", false)) and str(o.get("zone", "")) == "" else hall_scene(o)
	if o.has("mother"):
		dest = MOTHER
	elif o.has("lair"):
		dest = LAIR
	if dest == BASE:
		o["arrive"] = false
		o["at_bay"] = home_bay(int(o.get("wi", g.S.current)))
		for k in ["at_ramp", "auto_launch", "from_lift"]:
			o.erase(k)
	if g.smoke:
		_swap(dest, o)
		return true
	if str(opts.get("by", "")) == "door":
		_begin(dest, o, "airlock", "TO THE CONCOURSE")
	else:
		_ride(dest, o, "YOUR BASE" if dest == BASE else ("ABOARD " + str(o.get("label", "")) if dest in [MOTHER, LAIR, FERMATA, LINE, CASINO] else ("ORUUN QUARTER" if dest == QUARTER else "MAIN DECK" if dest == SCENE else "ARRIVALS HALL" if dest == TUBE else "CONCOURSE")), not bool(o.get("from_quarter", false)))
	return true

## Back down to your bay from the concourse.
func to_hangar() -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o["arrive"] = false
	o.erase("flown")              # these opts are the docking's: she has landed already
	o["from_lift"] = true
	o["zone"] = ""
	o["quarter"] = false
	if g.smoke:
		_swap(HANGAR, o)
		return true
	_ride(HANGAR, o, "HANGAR · BAY 0%d" % (int(o.get("bay", 0)) + 1), false)
	return true

## The lift from your base down to your own hangar: out at the hangar's lift
## to walk to your ship, or (launch) seated at the helm, straight into the
## launch, the bay door opening ahead of you.
func board_home(launch := false) -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o["home"] = true
	o["arrive"] = false
	o.erase("flown")
	o["from_lift"] = not launch
	o["at_bay"] = true
	o["at_ramp"] = false
	o["auto_launch"] = launch
	o["zone"] = ""
	if g.smoke:
		_swap(HANGAR, o)
		return true
	_ride(HANGAR, o, "YOUR HANGAR", false)
	return true

## Leaving: from the concourse you go down to your bay; from your base you
## launch from your ship's bay (or take the lift down when it has none);
## from the hangar (after the launch) back out to space.
func undock() -> bool:
	if busy():
		return false
	if node != null and node.has_method("room_at") and node.has_method("can_launch") and node.can_launch():
		return node.start_launch()
	if node != null and (node.has_method("shop_entry") or node.has_method("room_at")):
		return to_hangar()
	return launch_done()

## Flown docking (hangar.gd opts.flown, bay_fly.gd): after the lane
## approach you fly in through your bay's real door and shield and set down
## on the pad, in the hangar itself. Hangar docks only (not the
## Worldbreaker's mooring arm), not with reduced motion, not in tests.
func can_dock_run(pt: Dictionary) -> bool:
	if g.smoke or pt.is_empty() or my_class() not in ["S", "M", "L", "XL"]:
		return false
	if g.get("settings") != null and bool(g.settings.get("motion", false)):
		return false
	return true

## The hangar's launch animation has finished: fade back out to space.
func launch_done() -> bool:
	if node == null or not tr.is_empty() or run.holds():
		return false
	if g.smoke:
		_unmount()
		return true
	if run.able() and not port_leaving().is_empty():
		run.away()
	else:
		_begin("", {}, "fade")
	return true

## The dock you fly out of now, your base's among them.
func port_leaving() -> Dictionary:
	if last_home:
		for pt in ports(int(g.S.current)):
			if str(pt.kind) == "base":
				return pt
	return port_out()

## Out of whatever you are docked at without going back to space, for a scene of
## its own (careers/pit.gd), and back in with the same opts.
func step_out():
	if node != null:
		stage.remove_child(node)
		node.queue_free()
		node = null
	g.paused = paused_before

## Back in your base from its firing range (set_piece.gd leave()), in the range room.
func back_in(o: Dictionary):
	var b := o.duplicate()
	for k in ["arrive", "at_bay"]:
		b.erase(k)
	b.at_range = true
	last_home = true
	_swap(BASE, b)

func step_in(o: Dictionary):
	_swap(LAIR if o.has("lair") else (MOTHER if o.has("mother") else hall_scene(o)), o)

func in_hangar() -> bool:
	return node != null and node.has_method("bay_centre")

func _begin(scene: String, opts: Dictionary, kind: String, label := ""):
	if scene != "":
		ResourceLoader.load_threaded_request(scene)
	tr = {"k": 0.0, "t": 0.0, "dur": 0.9 if kind == "fade" else (lift_seq.duration if kind == "lift" else seq.duration), "label": label if label != "" else str(opts.get("label", "")),
		"sub": "", "opts": opts, "scene": scene, "kind": kind, "done": false}

## A lift to another scene: the ride (lift_ride.gd) covers the change. "by"
## is for this trip only, so later ones that copy these opts don't repeat it.
func _ride(scene: String, opts: Dictionary, label: String, up: bool):
	opts.erase("by")
	opts["lift_up"] = up
	opts["lift_kit"] = LiftCar.kit_for(opts)
	opts["lift_from"] = lift_floor()
	_begin(scene, opts, "lift", label)

## A lift between two floors of the scene you're in: swap runs mid-ride.
func play_lift(label: String, up: bool, lift_kit: String, swap: Callable) -> bool:
	if busy() or node == null:
		return false
	_begin("", {"lift_up": up, "lift_kit": lift_kit, "lift_from": lift_floor()}, "lift", label)
	tr["swap"] = swap
	return true

## What the floor you're on is called, for the ride's floor strip.
func lift_floor() -> String:
	if in_hangar():
		return "YOUR HANGAR" if bool(node.opts.get("home", false)) else "HANGAR · BAY 0%d" % (int(node.opts.get("bay", 0)) + 1)
	if node != null and node.has_method("floor_name") and "fl" in node:
		return str(node.floor_name(int(node.fl))).to_upper()
	return "YOUR BASE" if node != null and bool(node.opts.get("home", false)) else ""

## A lift ride (or any change of scene) still hides the room behind it.
func covered() -> bool:
	return not tr.is_empty() and float(tr.k) < (0.93 if str(tr.kind) == "lift" else 0.7)

## The dock you come out of ({} = none): the port you went into, or the
## exchange's dock for the ship you fly now.
func port_out() -> Dictionary:
	if str(last_port.get("kind", "")) in ["den", "mother", "lair", "fermata", "line", "casino"]:
		return last_port
	var sp: Array = spots(int(g.S.current))
	return dock_for(sp[0], my_class(), int(g.S.current)) if not sp.is_empty() else {}

func _park():
	if last_home and g.base.has_hub(int(g.S.current)):
		var pd: Vector2 = ports(int(g.S.current)).back().entry
		g.S.player = pd + pd.normalized() * 40.0
		g.S.velocity = Vector2.ZERO
		g.S.facing = pd.angle()
		if g.base_hull.on(int(g.S.current)):
			g.S.player = pd             # up out of your own bay
			g.S.facing = -PI * 0.5
		if g.get("camera") != null:
			g.camera.position = g.S.player
	elif not port_out().is_empty():
		var pt := port_out()
		g.S.player = (pt.door as Vector2) + (pt.dir as Vector2) * 60.0
		g.S.velocity = (pt.dir as Vector2) * 120.0
		g.S.facing = float(pt.a)
		if g.get("camera") != null:
			g.camera.position = g.S.player

func step_fallback(dt: float):
	# hold interact to hurry a lift along
	tr.t += dt * (2.4 if str(tr.kind) == "lift" and InputMap.has_action("interact") and Input.is_action_pressed("interact") else 1.0)
	var k: float = tr.t / float(tr.dur)
	if k >= 0.5 and not tr.done:
		var sc: String = tr.scene
		if sc != "" and ResourceLoader.load_threaded_get_status(sc) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			k = 0.5          # hold behind the veil while loading
			tr.t = 0.5 * float(tr.dur)
			tr["hold"] = float(tr.get("hold", 0.0)) + dt
		else:
			tr.done = true
			if tr.has("swap"):
				tr.swap.call()
			elif sc != "":
				_swap(sc, tr.opts)
			else:
				_unmount()
	tr.k = minf(k, 1.0)
	veil.queue_redraw()
	if k >= 1.0:
		tr = {}
		veil.queue_redraw()

## Replace whatever is mounted (hangar or concourse) with a scene.
func _swap(path: String, opts: Dictionary):
	var first := node == null
	if node != null:
		node.queue_free()
		stage.remove_child(node)
		node = null
	var ps: PackedScene = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED else load(path)
	node = ps.instantiate()
	stage.add_child(node)
	g.scenes._rest(true, false)
	if path in [SCENE, TUBE, WALK] and not opts.has("festival_dim"):
		g.festivals.dock(opts)
		g.broadside.cup.dock(opts)
	node.setup(g, opts)
	Air.mount(g, node)
	if opts.has("mother"):
		g.wjobs.docked(str(opts.mother))
	if first:
		paused_before = g.paused
		g.paused = true
		g.visible = false
		g.ui.visible = false

func _mount(opts: Dictionary):
	_swap(hall_scene(opts), opts)

func _unmount():
	if node != null:
		if node.get("aboard") != true:
			g.damage.spread.undocked()
			if not last_home:
				g.traffic.dockside.settle(int(port_out().get("i", -1)))
				g.traffic.departures.emerge(node if in_hangar() else null, port_out())
		node.queue_free()
		node = null
	g.paused = paused_before
	g.scenes._rest(false, false)
	veil.queue_redraw()        # nothing of the inside stays on screen (mother_siege.gd draw_veil)
	g.visible = true
	g.ui.visible = true
	_park()

func draw_veil():
	g.msiege.draw_veil(veil)
	if not appr.is_empty() and not appr.get("run", false):
		_draw_card(veil, 0.0, float(appr.t))
	if tr.is_empty():
		return
	if str(tr.get("kind", "airlock")) == "fade":
		var a := 1.0 - absf(float(tr.k) - 0.5) * 2.0
		veil.draw_rect(Rect2(Vector2.ZERO, veil.get_viewport_rect().size), Color(0.01, 0.015, 0.02, clampf(a * 1.4, 0.0, 1.0)))
		if not appr.is_empty() or (tr.opts is Dictionary and tr.opts.get("arrive", false)):
			_draw_card(veil, 0.3 * float(tr.k), 1.0)
	elif str(tr.get("kind", "")) == "lift":
		lift_seq.draw(veil, tr.k, tr)
	else:
		seq.draw(veil, tr.k, tr)

## The docking card (same steps the hangar finishes): k is the landing's
## progress 0..1 on the hangar's scale.
func _draw_card(ci: Control, k: float, t: float):
	var f := ThemeDB.fallback_font
	var opts: Dictionary = appr.get("opts", tr.get("opts", {}))
	var steps: Array = dock_steps(int(opts.get("bay", bay)))
	var bx := Rect2(18, 18, 380, 30 + steps.size() * 24)
	ci.draw_rect(bx, Color(0.02, 0.04, 0.07, 0.88))
	ci.draw_rect(bx, Color(1.0, 0.7, 0.3, 0.9), false, 1.5)
	ci.draw_string(f, Vector2(30, 40), "DOCKING  ·  " + str(opts.get("label", "EXCHANGE")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffb347"))
	var granted := t > 0.5 or k > 0.0
	for i in range(steps.size()):
		var st0: float = steps[i][1]
		var st1: float = steps[i + 1][1] if i + 1 < steps.size() else 1.0
		var done := k >= st1 or (i == 0 and granted and t > 0.7)
		var cur := k >= st0 and not done
		var mark := "✓" if done else ("›" if cur else "·")
		var col := Color(0.55, 0.95, 0.6) if done else (Color.WHITE if cur else Color(0.5, 0.55, 0.65))
		ci.draw_string(f, Vector2(32, 66 + i * 24), mark + "  " + str(steps[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

static func dock_steps(b: int) -> Array:
	return [["Docking request granted: BAY 0%d" % (b + 1), 0.0], ["Autopilot approach", 0.0],
		["Through the atmosphere field", 0.4], ["Landing gear down, clamps locked", 0.85], ["Power down", 0.97]]

# ------------------------------------------------------------- drawing

## The outside of a station matches its halls (faction_style.gd STATIONS):
## one kit of pieces per style, vx_xs_<style>_<piece>, built by
## art/voxel/pipeline/spacedock.py. Styles with no kit of their own wear the
## working colony's, in their own colours.
const KITS := ["colony", "concord", "clans", "swarm", "free_port"]
const PIECES := ["halo", "tower", "hangar_m", "hangar_xl", "gantry_m", "gantry_xl", "gate", "pads", "arm"]
const TOWER_LIFT := 57.6      # the podium the tower stands on (station_bodies.py PODIUM)
const TRAM_LIFT := 34.0       # tram lines run on the main deck (station_bodies.py DECK)
const GANTRY_LIFT := 50.0     # crane rails along the tops of a dock's walls
## Stations lie under every ship: only the tower and the cranes stand over
## them. Pieces sort among themselves from here.
const UNDER := -4.0e6
const BAY_LIFT := 12.0        # height of a dock's floor

func kit(wi: int) -> String:
	var key := FStyle.station_key(g, int(g.db.system_of(wi)))
	return key if key in KITS else "colony"

## The body of the station at a planet (default: where you are). Working
## colonies come in two shapes, by system.
func shape(wi := -1) -> String:
	var key := kit(wi if wi >= 0 else int(g.S.get("current", 0)))
	if key == "colony" and int(g.db.system_of(wi if wi >= 0 else int(g.S.get("current", 0)))) % 2 == 1:
		return "colony_b"
	return key

func body_names(wi: int) -> Array:
	var sh := shape(wi)
	return range(Shapes.SHAPES[sh].tiles.size()).map(func(i): return "vx_xs_%s_body_%d" % [sh, i])

## A piece's model in a planet's kit ("vx_xs_pads" or "pads").
func piece_name(wi: int, piece: String) -> String:
	return "vx_xs_%s_%s" % [kit(wi), piece.trim_prefix("vx_xs_")]

## The tower of a station from space: its own if one is drawn for it
## (art/voxel/pipeline/station_towers.py), or its kit's.
func tower_name(wi: int) -> String:
	if not _towers.has(wi):
		var nm := piece_name(wi, "tower")
		var own := nm + "_" + str(g.db.systems[g.db.system_of(wi)].key).replace("_", "")
		_towers[wi] = own if ResourceLoader.exists("res://assets/voxel/" + own + ".png") else nm
	return _towers[wi]
var _towers := {}

## The station's name in lights on its highest roof (art/voxel/pipeline/
## station_walls.py SIGNS), or "" where none is drawn yet.
func sign_name(wi: int) -> String:
	if not _signs.has(wi):
		var nm := "vx_xs_sign_" + str(g.db.systems[g.db.system_of(wi)].key)
		_signs[wi] = nm if ResourceLoader.exists("res://assets/voxel/" + nm + ".png") else ""
	return _signs[wi]
var _signs := {}

## Models to have ready before the ship gets near (core/loader.gd).
func sprite_names(wi: int) -> Array:
	if spots(wi).is_empty():
		return []
	var keels: Array = ["hangar_m", "hangar_xl", "pads"].map(func(p): return piece_name(wi, p) + "_keel")
	return keels.filter(func(n): return ResourceLoader.exists("res://assets/voxel/" + n + ".png")) + PIECES.map(func(p): return tower_name(wi) if p == "tower" else piece_name(wi, p)) + body_names(wi) + ([] if sign_name(wi) == "" else [sign_name(wi)])

func draw_voxel(v, wi: int):
	_draw_den(v, wi)
	var here := spots(wi)
	if here.is_empty() or not v.has_sprite(tower_name(wi)):
		return
	v.set_tint(SLOT, livery(wi))
	var tint := Color(float(SLOT) / 255.0, 0, 0, 1)
	var pre := piece_name(wi, "")
	var lamp := Color(str(FStyle.station(FStyle.station_key(g, int(g.db.system_of(wi)))).lamp))
	for c in here:
		if not g.drawer.visible(c, BODY_R + 200.0):
			continue
		var sh: Dictionary = Shapes.SHAPES[shape(wi)]
		var tiles := body_names(wi)
		var keel: float = sh.get("keel", 0.0)
		for i in range(tiles.size()):
			var tp: Vector2 = c + Vector2(sh.tiles[i][0], sh.tiles[i][1])
			if g.drawer.visible(tp, 300.0 + keel):
				v.put(tiles[i], tp, 0.0, CORE_K, tint, -keel, UNDER * 0.5 + sh.tiles[i][1])
				for l in v.anchor(tiles[i], "lights", tp, 0.0, CORE_K).slice(0, 2):
					v.add_light(l, 70.0, 150.0, lamp, 0.4)
		var sn := sign_name(wi)
		if sn != "" and sh.has("sign"):
			v.put(sn, c + Vector2(sh.sign[0], sh.sign[1]), 0.0, CORE_K, tint, sh.sign[2], UNDER * 0.52)      # behind the body
		var tube: String = TubeDeck.plan_of(g, wi)
		if tube == "":
			_draw_trams(v, c, sh, tint, shape(wi))
		elif not TubeDeck.Tube.PLANS[tube].has("foot"):
			_draw_tube(v, c, tint, tube)
		var tw: Vector2 = c + Vector2(sh.tower[0], sh.tower[1])
		if g.drawer.visible(tw, 520.0):
			v.put(pre + "halo", tw, g.time * 0.05, CORE_K, tint, TOWER_LIFT, UNDER * 0.4)
			var tn := tower_name(wi)
			v.put(tn, tw, 0.0, CORE_K, tint, TOWER_LIFT)
			v.shadow(tn, tw, 0.0, CORE_K, UNDER * 0.42, TOWER_LIFT)
			for b in v.anchor(tn, "beacon", tw, 0.0, CORE_K):
				v.add_light(b, 300.0, 420.0, lamp, 0.6)
			for l in v.anchor(tn, "lights", tw, 0.0, CORE_K).slice(0, 6):
				v.add_light(l, 110.0, 190.0, lamp, 0.45)
		for q in range(sh.weld.size()):
			# dry docks: a welder's light, on and off
			var wp: Vector2 = c + Vector2(sh.weld[q][0], sh.weld[q][1])
			if _welding(q) and g.drawer.visible(wp, 80.0):
				v.add_light(wp, float(sh.weld[q][2]) + 14.0, 90.0, Color(0.7, 0.85, 1.0), randf_range(0.4, 1.5))
		# docks, their lights, the ships parked in them and the cranes above
		for i in range(DOCKS.size()):
			var pt := dock_port(c, i, wi)
			if not g.drawer.visible(pt.piece, 400.0):
				continue
			var nm := piece_name(wi, str(pt.model))
			if v.has_sprite(nm + "_keel"):                # its decks below, behind the body and the docks
				v.put(nm + "_keel", pt.piece, float(pt.a), float(pt.k), tint, -float(v.sprite(nm + "_keel").keel), UNDER * 0.55 + i)
			v.put(nm, pt.piece, float(pt.a), float(pt.k), tint, 0.0, floor_order(pt, wi))
			var lts: Array = v.anchor(nm, "lights", pt.piece, float(pt.a), float(pt.k))
			for li in range(0, lts.size(), maxi(1, ceili(lts.size() / 3.0))):
				v.add_light(lts[li], 40.0, 170.0, lamp, 0.55)
			_draw_parked(v, wi, pt)
			_draw_gate(v, pre + "gate", pt, tint, wi)
			var gn := nm.replace("hangar", "gantry")
			if gn != nm:
				# two cranes work the deck, slowly, out of step
				var dir: Vector2 = pt.dir
				for q in range(2):
					var f := lerpf(-0.12, 0.08, 0.5 + 0.5 * sin(g.time * 0.11 + i * 2.0 + q * 2.6)) + q * 0.3
					var gp: Vector2 = pt.piece + dir * float(DOCKS[i].len) * f
					v.put(gn, gp, float(pt.a), float(pt.k), tint, GANTRY_LIFT, pt.piece.y + 700.0 + q)
					v.shadow(gn, gp, float(pt.a), float(pt.k), floor_order(pt, wi) + 0.5, BAY_LIFT, GANTRY_LIFT - BAY_LIFT, true)

## Where a dock's floor sorts: over the body, but behind it on the far side
## of a station with walls, whose buildings stand in front.
func floor_order(pt: Dictionary, wi: int) -> float:
	var far: bool = (pt.dir as Vector2).y < -0.3 and Shapes.SHAPES[shape(wi)].has("keel")
	return UNDER * (0.53 if far else 0.25) + int(pt.i)

## A station with a tube: its ring over the hull, just as it runs inside
## (tube_plans.gd), trains of three going round both ways.
func _draw_tube(v, c: Vector2, tint: Color, key: String):
	var pl: Dictionary = TubeDeck.Tube.PLANS[key]
	var k: float = TubeDeck.Tube.K
	var n: int = pl.line.size()
	var at := func(u: float) -> Vector2:
		var i := int(fposmod(u, n))
		var q: Array = pl.line[i]
		var w: Array = pl.line[(i + 1) % n]
		return c + Vector2(pl.at[0], pl.at[1]) + Vector2(q[0], q[1]).lerp(Vector2(w[0], w[1]), fposmod(u, n) - i) * k
	var step := TUBE_SEG / (k * 2.0)
	var m := roundi(n / step)
	for i in range(m):
		var u := i * float(n) / m
		var p: Vector2 = at.call(u)
		if g.drawer.visible(p, 40.0):
			v.put("vx_sm_loop", p, ((at.call(u + 3.0) as Vector2) - (at.call(u - 3.0) as Vector2)).angle(), 1.0, tint, TUBE_LIFT, UNDER * 0.45 + 60.0 + p.y * 0.01)
	for i in range(6):
		var way := 1.0 if i % 2 == 0 else -1.0
		for e in [-1.0, 0.0, 1.0]:
			var u: float = way * g.time * 11.0 + i * n / 6.0 + e * 6.6
			var p: Vector2 = at.call(u)
			if g.drawer.visible(p, 40.0):
				var a := ((at.call(u + 1.5) as Vector2) - (at.call(u - 1.5) as Vector2)).angle()
				v.put("vx_sm_train", p + Vector2.from_angle(a).orthogonal() * way * 5.0, a, 1.0, tint, TUBE_LIFT + 9.0, UNDER * 0.45 + 90.0 + p.y * 0.01)

const TUBE_SEG := 27.0         # a piece of the tube's length from space, a little under its model's
const TUBE_LIFT := 44.0

## Trams run between the tower and the docks, two to a line, and wait at
## each end.
func _draw_trams(v, c: Vector2, sh: Dictionary, tint: Color, body: String):
	if not v.has_sprite("vx_link_tram"):
		return
	for i in TramLines.kept(body, Vector2(sh.tower[0], sh.tower[1]), sh.docks.map(func(q): return [q[1], q[2]]), StationPlans.K):
		var pts: Array = sh.trams[i].map(func(q): return c + Vector2(q[0], q[1]))
		var L0: float = pts[0].distance_to(pts[1])
		var L: float = L0 + pts[1].distance_to(pts[2])
		for q in range(2):
			var f := fmod(g.time * 46.0 / L + i * 0.37 + q, 2.0)
			var d := smoothstep(0.06, 0.94, f if f < 1.0 else 2.0 - f) * L
			var p: Vector2 = pts[0].lerp(pts[1], d / L0) if d < L0 else pts[1].lerp(pts[2], (d - L0) / maxf(L - L0, 1.0))
			var a: float = (pts[1] - pts[0]).angle() if d < L0 else (pts[2] - pts[1]).angle()
			if g.drawer.visible(p, 40.0):
				# each keeps to its own side of the line
				v.put("vx_link_tram", p + Vector2.from_angle(a).orthogonal() * (8.0 if q == 0 else -8.0), a, 1.5, tint, TRAM_LIFT, UNDER * 0.45 + p.y)

func _welding(q: int) -> bool:
	return fmod(g.time * 0.7 + q * 1.9, 3.0) < 1.6 and fmod(g.time * 13.0 + q, 1.0) < 0.6

## The blast gate at a hangar's mouth: three leaves a side that slide into
## each other behind the pylons as the gate opens (gate_k: 0 shut, 1 open).
const GATE_IN := 26.0         # how far inside the mouth it stands

func _draw_gate(v, nm: String, pt: Dictionary, tint: Color, wi: int):
	if not str(pt.model).begins_with("vx_xs_hangar") or not v.has_sprite(nm):
		return
	var open: float = gate_k(pt)
	var k := float(pt.k) / XS_K
	var half: float = GATE_HALF[str(pt.model)]
	var sz := half / 3.0 / (27.0 * 2.0) * 1.02        # a leaf is 27 voxels of 2 units
	var dir: Vector2 = pt.dir
	var side := dir.orthogonal()
	var at: Vector2 = pt.door - dir * GATE_IN * k
	for sx in [-1.0, 1.0]:
		for q in range(3):
			var shut := half * (q + 0.5) / 3.0
			var off := lerpf(shut, half * 0.985 + 2.0 * (2 - q), smoothstep(0.0, 1.0, open))
			var p: Vector2 = at + side * sx * off - dir * (q * 5.0)
			v.put(nm, p, float(pt.a), XS_K * sz, tint, 8.0, floor_order(pt, wi) + 100.0 + (p.y - pt.piece.y) * 0.01)
			if dir.dot(Vector2(v.SUN.x, v.SUN.y)) > 0.0:      # onto the deck, not out of the mouth
				v.shadow(nm, p, float(pt.a), XS_K * sz, floor_order(pt, wi) + 0.5, BAY_LIFT, 0.0, true)

## Half the width a gate closes, wall to wall.
const GATE_HALF := {"vx_xs_hangar_m": 140.0, "vx_xs_hangar_xl": 228.0}

## Beacons on the towers, docks and hull: slow blinks, out of step.
func _draw_blinks(wi: int):
	var vw = g.get("vworld")
	var nm := piece_name(wi, "")
	if vw == null or not vw.layer.has_sprite(tower_name(wi)):
		return
	var sh: Dictionary = Shapes.SHAPES[shape(wi)]
	var tiles := body_names(wi)
	for c in spots(wi):
		var tw: Vector2 = c + Vector2(sh.tower[0], sh.tower[1])
		if g.drawer.visible(tw, 520.0):
			_blink(vw, tower_name(wi), tw, 0.0, CORE_K, TOWER_LIFT, 0)
		for i in range(tiles.size()):
			var tp: Vector2 = c + Vector2(sh.tiles[i][0], sh.tiles[i][1])
			if g.drawer.visible(tp, 300.0):
				_blink(vw, tiles[i], tp, 0.0, CORE_K, -float(sh.get("keel", 0.0)), i * 3)
		for q in range(sh.weld.size()):
			var wp: Vector2 = c + Vector2(sh.weld[q][0], sh.weld[q][1])
			if _welding(q) and g.drawer.visible(wp, 60.0):
				vw.halo(wp - Vector2(0, float(sh.weld[q][2]) * vw.layer.view_tan), 7.0, Color(0.7, 0.88, 1.0), 0.9)
		for i in range(DOCKS.size()):
			var pt := dock_port(c, i, wi)
			if g.drawer.visible(pt.piece, 400.0):
				_blink(vw, piece_name(wi, str(pt.model)), pt.piece, float(pt.a), float(pt.k), 0.0, i * 5)

func _blink(vw, nm: String, p: Vector2, a: float, k: float, lift: float, phase: int):
	var s = vw.layer.sprite(nm)
	if s == null:
		return
	var i := phase
	for q in s.anchors.get("blink", []):
		i += 1
		var f := fmod(g.time + i * 0.43, 2.4)
		if f < 0.5:
			var at := p + (Vector2(q[0], q[1]) * k).rotated(a) - Vector2(0, (float(q[2]) * k + lift) * vw.layer.view_tan)
			vw.halo(at, 14.0, Color(1.0, 0.36, 0.26), 0.85 * sin(f / 0.5 * PI))

## Gallows Rock: the hollowed rock, a Clan hab bolted on top, scrap pads at
## the lane mouth, a billboard and point-defence mounts, red and amber lamps.
func _draw_den(v, wi: int):
	var c := den_centre(wi)
	if c == Vector2.INF or not g.drawer.visible(c, DEN_R + 400.0):
		return
	var dir := Vector2.from_angle(DEN_A)
	var side := dir.orthogonal()
	var parts := [["vx_lm_rockhold", Vector2.ZERO, 0.4, DEN_K * 1.6], ["vx_rust_outpost", -dir * 60.0 + side * 40.0, DEN_A, DEN_K],
		["vx_struct_tradeport", dir * (DEN_R * 0.55), DEN_A, 1.3], ["vx_dec_billboard", side * 150.0, DEN_A + PI * 0.5, 1.6],
		["vx_dec_pdturret_base", -side * 170.0 + dir * 40.0, 0.0, 1.4], ["vx_dec_pdturret_base", side * 120.0 - dir * 150.0, 0.0, 1.4],
		["vx_dec_tanks", -dir * 170.0 - side * 60.0, 1.1, 1.4], ["vx_dec_crates", dir * 120.0 - side * 120.0, 0.3, 1.4]]
	for pr in parts:
		if v.has_sprite(str(pr[0])):
			v.put(str(pr[0]), c + (pr[1] as Vector2), float(pr[2]), float(pr[3]))
	var pulse := 0.6 + 0.4 * sin(g.time * 2.3)
	v.add_light(c + side * 150.0, 80.0, 220.0, Color(1.0, 0.25, 0.35), 0.8 * pulse)
	v.add_light(c + dir * (DEN_R * 0.55), 60.0, 200.0, Color(1.0, 0.6, 0.25), 0.7)
	v.add_light(c - dir * 60.0 + side * 40.0, 50.0, 160.0, Color(1.0, 0.45, 0.2), 0.6)

## Ships berthed in a dock (flight/dockside.gd says which), but for the bay
## you are flying into.
func _draw_parked(v, wi: int, pt: Dictionary):
	var into: Vector2 = appr.path.back() if not appr.is_empty() and not (appr.path as Array).is_empty() else Vector2.INF
	for b in g.traffic.dockside.docked(wi, int(pt.i)):
		var sp: Vector2 = b.p
		if sp.distance_to(into) < 90.0 or g.traffic.departures.took(pt, sp) or not v.has_sprite(str(b.model)):
			continue
		var sc: float = g.traffic.dockside.SIZE[b.cls]
		v.put(str(b.model), sp, float(b.face), sc, Color(0, 0, 0, 1), BAY_LIFT)
		v.shadow(str(b.model), sp, float(b.face), sc, floor_order(pt, wi) + 0.6, BAY_LIFT, 6.0)

## The exchange's colours follow the system's culture (v0.23).
func livery(wi: int) -> Color:
	var gx = g.get("galaxy")
	if gx != null and gx.has_method("culture"):
		return Color(str(gx.culture(g.db.system_of(wi)).hall))
	return LIVERY

## Other ships using the exchange are NPC traffic (src/flight/traffic.gd).

## A point k (0..1) of the way round a box of half size hs.
static func _round_box(hs: Vector2, k: float) -> Vector2:
	var d := k * 4.0 * (hs.x + hs.y)
	for c: Array in [[Vector2(-hs.x, -hs.y), Vector2.RIGHT, hs.x], [Vector2(hs.x, -hs.y), Vector2.DOWN, hs.y], [hs, Vector2.LEFT, hs.x], [Vector2(-hs.x, hs.y), Vector2.UP, hs.y]]:
		if d <= float(c[2]) * 2.0:
			return c[0] + (c[1] as Vector2) * d
		d -= float(c[2]) * 2.0
	return -hs

func draw_fx(fx: Node2D):
	var font := ThemeDB.fallback_font
	if inside():
		return
	_draw_blinks(int(g.S.current))
	for pt in ports(int(g.S.current)):
		var e: Vector2 = pt.entry
		var door: Vector2 = pt.door
		if not g.drawer.visible(e, LANE + 200.0):
			continue
		var d: float = g.S.player.distance_to(e)
		var a := clampf(1.0 - (d - 600.0) / 2400.0, 0.0, 1.0)
		if a <= 0.0:
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 3.0)
		var home := str(pt.kind) == "base"
		var col := Color(0.55, 1.0, 0.6) if home else Color(1.0, 0.8, 0.4)
		if home:
			# landing pad: a ring with a chasing light, or your bay's own door outlined
			var pr := pad_r(pt)
			var ang: float = g.time * 2.0
			var spot := door + Vector2.from_angle(ang) * pr
			var ring := Color(col, 0.3 * a + 0.25 * pulse * a)
			if pt.has("half"):
				var hs: Vector2 = pt.half
				fx.draw_rect(Rect2(door - hs, hs * 2.0), ring, false, 2.0)
				spot = door + _round_box(hs, fposmod(ang / TAU, 1.0))
				pr = hs.y - 32.0                 # the sign hangs inside the frame
			else:
				fx.draw_arc(door, pr, 0.0, TAU, 40, ring, 2.0)
			fx.draw_circle(spot, 3.0, Color(col, a))
			fx.draw_string(font, door + Vector2(-60, -pr - 10), "YOUR BAY" if pt.has("r") else "LANDING PAD", HORIZONTAL_ALIGNMENT_CENTER, 120, 8, Color(col, a))
			continue
		# approach lane: entry beacon ring, edge lights and chevrons running in
		var dir: Vector2 = pt.dir
		var side: Vector2 = dir.orthogonal()
		var hw := float(pt.hw)
		fx.draw_arc(e, DOCK_R, 0.0, TAU, 48, Color(col, 0.25 * a + 0.2 * pulse * a), 1.5)
		var n := 12
		for i in range(n + 1):
			var f := float(i) / n
			var q: Vector2 = e.lerp(door, f)
			var lit := int(g.time * 6.0) % n == n - i
			for sx in [-hw, hw]:
				fx.draw_circle(q + side * sx, 3.0 if lit else 2.0, Color(col, a * (1.0 if lit else 0.45)))
		for i in range(4):
			var f2 := fmod(g.time * 0.5 + i * 0.25, 1.0)
			var c2: Vector2 = e.lerp(door, f2)
			var w := minf(hw * 0.5, 40.0)
			fx.draw_polyline([c2 + dir * w * 0.5 + side * w, c2, c2 + dir * w * 0.5 - side * w], Color(col, a * 0.6 * (1.0 - f2 * 0.6)), 2.5)
		var lab := e + dir * (DOCK_R + 24.0)
		fx.draw_string(font, lab + Vector2(-110, 0), port_label(pt).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 220, 11, Color(1.0, 0.85, 0.55, a))
		fx.draw_string(font, lab + Vector2(-110, 14), dock_name(pt) + " · " + g.controls.fill("fly into the lane, {use} to dock"), HORIZONTAL_ALIGNMENT_CENTER, 220, 8, Color(0.8, 0.9, 1.0, a * 0.8))

## What a dock is called on its lane sign.
static func dock_name(pt: Dictionary) -> String:
	match str(pt.get("model", "")):
		"vx_xs_hangar_xl": return "Capital hangar"
		"vx_xs_pads": return "Small craft pads"
		"vx_xs_arm": return "Mooring arm"
		"den": return "Scrap pads"
		"mother": return "War harbour"
		"lair": return "The slip"
		"casino": return "The quay"
	return "Hangar hall"
