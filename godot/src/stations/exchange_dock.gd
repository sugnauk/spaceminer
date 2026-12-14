extends CanvasLayer
## Trade exchanges in space and the way in and out of them. An exchange is a
## neutral commercial station you fly into to dock; the docking clamps and
## airlock cycle (AirlockSeq) play while the interior scene loads, so there
## is never a loading screen. Uses the scene layer (g.scenes) when it is
## present; otherwise hosts the interior itself the same way.

const SCENE := "res://src/stations/interior.tscn"
const HANGAR := "res://src/stations/hangar.tscn"
const BASE := "res://src/stations/home_base.tscn"   # your walkable home base (v0.25)
const APPROACH_T := 2.6       # seconds the autopilot takes to bring you in
const AirlockSeq := preload("res://src/stations/airlock_seq.gd")
const DOCK_R := 70.0          # fly this close to the lane's entry beacon to dock
const REARM_R := 260.0        # leave this far before you can dock again
## v0.23: exchanges are drawn to scale with your ship. The hull is solid
## (BODY_R); you dock through the hangar door on its south face, flying in
## along a marked approach lane. At your base you land on a pad on the hub.
const SCALE := 3.0
const BODY_R := 150.0
const DOOR_D := 158.0         # door distance from the exchange's centre
const LANE := 300.0           # lane length out from the door
const PAD_R := 46.0           # how close to a base pad starts the landing
const LANE_SPEED := 150.0
const MODEL := "vx_hub_spire"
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
var tr := {}
var node: Node = null
var paused_before := false
var appr := {}                # docking approach in progress (space side)
var bay := 0                  # last bay you were given
var last_home := false        # the last dock was at your base

func _init(game):
	g = game
	layer = 60
	seq = AirlockSeq.new()
	stage = Node2D.new()     # a CanvasItem, so mounted scenes stay under the veil
	add_child(stage)
	veil = Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.draw.connect(draw_veil)
	add_child(veil)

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

func inside() -> bool:
	return node != null or (g.get("scenes") != null and g.scenes.has_method("in_mode") and g.scenes.in_mode() and str(g.scenes.mode) == "station_interior")

func busy() -> bool:
	return not tr.is_empty() or not appr.is_empty() or (g.get("scenes") != null and g.scenes.has_method("busy") and g.scenes.busy())

# ------------------------------------------------------- shopping rules

## Purchases happen only inside an exchange.
func can_buy() -> bool:
	return shop_anywhere or (inside() and not in_hangar())

func zone_name(zone: String) -> String:
	for z in preload("res://src/stations/shop_items.gd").ZONES:
		if z.id == zone:
			return str(z.name).capitalize()
	return "the exchange"

## Buyer's guide for away from the exchange: up to 6 recommendations, best
## first, each {zone, shop, title, why, price}. Read-only; buying happens at
## the exchange (route_to(zone) gets you there).
func advice() -> Array:
	var out: Array = []
	var cr := float(g.S.credits)
	var wi := int(g.S.current)
	var add := func(zone: String, title: String, why: String, price: float, score: float):
		out.append({"zone": zone, "shop": zone_name(zone), "title": title, "why": why, "price": price, "score": score})
	# ship upgrades: value per credit, mining and hauling first
	var weight := {"laser": 1.0, "cargo": 0.95, "engine": 0.6, "tractor": 0.7, "refine": 0.8, "droneTech": 0.75, "fleetPower": 0.5, "fuel": 0.4, "range": 0.45}
	var why_up := {"laser": "Every weapon mines faster; the biggest early boost.", "cargo": "Fewer trips home per load of ore.",
		"engine": "Quicker trips between the belt and the station.", "tractor": "Pulls loose ore in from further away.",
		"refine": "Every sale pays more, fleet-wide.", "droneTech": "Your drones cut rock faster.",
		"fleetPower": "Lets the grid carry a bigger fleet.", "fuel": "Longer range before refuelling.", "range": "Mine from a safer distance."}
	for u in g.db.data.UP:
		var lvl := int(g.S.upgrades[u.key])
		if lvl >= int(u.max):
			continue
		var price := float(g.price(u.base, u.grow, lvl))
		var sc: float = float(weight.get(u.key, 0.5)) * (1.0 + 0.5 / (1.0 + lvl)) / sqrt(maxf(price, 1.0) / 100.0)
		if u.key == "droneTech" and g.progress.units_total() < 3:
			sc *= 0.3
		add.call("outfit", "%s (Lv %d)" % [u.name, lvl + 1], why_up.get(u.key, str(u.desc)), price, sc)
	# the next mining tool when it is within reach
	var wl: Array = g.db.data.EQUIPMENT.weapon
	for i in range(wl.size()):
		if not g.S.owned.weapon.has(i) and g.equip_lock("weapon", i) == "":
			var c := float(wl[i].cost)
			if c < cr * 1.5:
				add.call("gear", str(wl[i].name), "A stronger mining tool. " + str(wl[i].get("desc", "")), c, 0.9 / sqrt(maxf(c, 1.0) / 300.0))
			break
	# a bigger hull once you can comfortably afford one
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if not g.S.hull_owned.has(i) and g.hull_lock(i) == "" and float(h.price) > float(g.db.hull(int(g.S.hull_id)).price) * 1.5:
			var c2: float = g.hull_cost(i)
			if c2 < cr * 1.2:
				add.call("yard", str(h.name), "%s %s, class %s: %d cargo cells. Insurance %s CR." % [str(h.get("brand", "")).split(" ")[0], str(h.get("role", "hull")).to_lower(), h.get("cls", "S"), int(h.get("cargo", 10)), g.fmt(g.purchases.insure_fee(i))], c2, 0.8)
				break
	# station basics
	var have := {}
	for b in g.world().structures:
		have[str(b.key)] = true
	var pw: Vector2 = g.industry.power(wi)
	if pw.x < pw.y:
		add.call("modules", "Power station", "Your grid is short of power, so the fleet is slowed.", float(g.db.struct_by_key.power.cost), 2.0)
	if not have.has("refinery") and g.industry.can_build("refinery"):
		add.call("modules", "Refinery", "A drop-off in the belt: shorter trips, better sale prices.", float(g.db.struct_by_key.refinery.cost), 1.2)
	if not have.has("lab") and g.industry.can_build("lab"):
		add.call("modules", "Assay laboratory", "Assay fees pile up in your station account while it has power.", float(g.db.struct_by_key.lab.cost), 0.9)
	# the next schematic for your plants, when this shop sells one
	for k in ["refining", "steel", "electronics", "advanced_mfg"]:
		if not g.plans.has(k):
			if g.plans.lock(k) == "":
				add.call("modules", str(g.plans.def(k).name), str(g.plans.def(k).desc), g.plans.price(k), 1.0)
			break
	# a few drones early
	if g.progress.units_total() < 4:
		add.call("fleet", "Mining drone", "Drones mine while you fly; a few early pay for themselves.", float(g.unit_cost(0)), 1.1)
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

## Places you can dock at this planet: exchanges (hangar door and lane) and
## your base hub (its landing pads).
func ports(wi: int) -> Array:
	var out: Array = []
	for p in spots(wi):
		var door: Vector2 = p + Vector2(0, DOOR_D)
		out.append({"kind": "exchange", "c": p, "door": door, "entry": door + Vector2(0, LANE), "face": -PI * 0.5})
	if g.get("base") != null and g.base.has_hub(wi):
		var K: float = g.industry.HUB_SCALE
		var pads: Array = [Vector2(24.9, -24.9) * 1.5 * K, Vector2(-24.9, 24.9) * 1.5 * K]
		for pd in pads:
			out.append({"kind": "base", "c": Vector2.ZERO, "door": pd, "entry": pd + (pd as Vector2).normalized() * 70.0, "face": (pd as Vector2).angle() + PI})
	return out

## The exchange lane's entry beacon nearest to p (autopilot target).
func entry_of(p: Vector2) -> Vector2:
	return p + Vector2(0, DOOR_D + LANE)

func _ready_to_dock(pt: Dictionary) -> bool:
	var pl: Vector2 = g.S.player
	if str(pt.kind) == "base":
		return pl.distance_to(pt.door) < PAD_R and (g.S.velocity as Vector2).length() < 140.0
	# inside the lane, or at its entry beacon
	var c: Vector2 = pt.c
	var in_lane: bool = absf(pl.x - c.x) < 46.0 and pl.y > float(pt.door.y) and pl.y < float(pt.entry.y)
	return in_lane or pl.distance_to(pt.entry) < DOCK_R

func _process(dt: float):
	if g.S.is_empty():
		return
	if not tr.is_empty():
		step_fallback(dt)
		return
	if not appr.is_empty():
		step_approach(dt)
		return
	if inside() or busy():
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
		if auto and armed and _ready_to_dock(pt) and not g.smoke:
			dock(pt)
			return
	if not near_any:
		armed = true

## The port whose docking zone you are in now ({} = none): the interact key
## docks there. Keyed off ports() and _ready_to_dock(), so it follows the
## station's geometry.
func port_here() -> Dictionary:
	if g.S.is_empty() or inside() or busy():
		return {}
	var pl: Vector2 = g.S.player
	for pt in ports(int(g.S.current)):
		# over your base pad at any speed: the landing autopilot slows you
		if _ready_to_dock(pt) or (str(pt.kind) == "base" and pl.distance_to(pt.door) < PAD_R * 1.4):
			return pt
	return {}

## Docking is a procedure: the station grants a bay, the autopilot takes the
## ship in along the lane and through the hangar door (or down onto your
## base's pad) while the hangar and the concourse load in the background; a
## short fade lands you on the bay, where the landing finishes in the hangar
## scene itself.
func dock(pt := {}) -> bool:
	if inside() or busy():
		return false
	armed = false
	var wi := int(g.S.current)
	if pt.is_empty():
		# no port named (dev flags, tests): the nearest exchange, else your base
		var ps: Array = ports(wi)
		for q in ps:
			var better: bool = pt.is_empty() or (str(q.kind) == "exchange" and str(pt.kind) != "exchange") or (str(q.kind) == str(pt.kind) and g.S.player.distance_to(q.entry) < g.S.player.distance_to(pt.entry))
			if better:
				pt = q
	var home: bool = str(pt.get("kind", "exchange")) == "base"
	var opts := {"wi": wi, "label": label(wi).to_upper(), "sub": "Neutral trade concourse · all vendors", "zone": want_zone}
	want_zone = ""
	if home:
		opts["label"] = "HOME BASE · " + str(g.db.planets[wi].name).to_upper()
		opts["sub"] = "Your hangar · base concourse"
		opts["home"] = true
	elif g.galaxy.owner(g.galaxy.system_of(wi)) == "concord":
		opts["style"] = "white"
		opts["sub"] = "Aurelian Concord showroom · all vendors"
	bay = (bay + 1 + randi() % 3) % 4
	opts["bay"] = bay
	last_home = home
	opts["arrive"] = true
	g.S.velocity = Vector2.ZERO
	# v0.62: at home you land in your own hangar, through its space door,
	# like at a station; its lift goes up into your base, beside the bay
	# your ship berths in (at_bay), or by the hub's lift if it has none
	var dest := HANGAR
	if home and home_bay(wi):
		opts["at_bay"] = true
	ResourceLoader.load_threaded_request(dest)
	ResourceLoader.load_threaded_request(SCENE)
	var ld = g.get("loader")
	if ld != null:
		ld.want_mode_art("hangar")
		ld.want_mode_art("station_interior")
	if g.smoke:
		_swap(dest, opts)
		return true
	var path: Array = []
	if not pt.is_empty():
		if home:
			path = [pt.door]
		else:
			# join the lane at its centre line, then slow in through the door
			var pl: Vector2 = g.S.player
			var c: Vector2 = pt.c
			var join := Vector2(c.x, clampf(pl.y, float(pt.door.y) + 60.0, float(pt.entry.y)))
			path = [join, pt.door]
	appr = {"t": 0.0, "path": path, "face": float(pt.get("face", -PI * 0.5)), "home": home, "opts": opts, "k": 0.0, "scene": dest}
	g.audio.play("tick", Vector2.ZERO)
	return true

## Your base on this planet berths the ship you fly, so you land in (and
## launch from) its bay in the base itself.
func home_bay(wi: int) -> bool:
	return g.get("base") != null and g.base.has_hub(wi) and g.get("home") != null and g.home.bay_of(int(g.S.hull_id)) >= 0

## Wake up in your base (the guided start of a new game): the base scene
## mounts beside your ship in its bay (v0.28), where you launch from.
func enter_base() -> bool:
	if inside() or busy() or g.get("base") == null or not g.base.has_hub(int(g.S.current)):
		return false
	var wi := int(g.S.current)
	var opts := {"wi": wi, "home": true, "bay": bay, "label": "HOME BASE · " + str(g.db.planets[wi].name).to_upper(), "sub": "Your hangar · base concourse"}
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
	if path.is_empty() and float(appr.k) >= 1.0 and float(appr.t) >= APPROACH_T and loaded and (ld == null or not ld.busy()):
		var o: Dictionary = appr.opts
		appr = {}
		_begin(dest, o, "fade")

## Hangar lift up to the concourse (an auto-routed pilot walks in at the
## shop they were heading for).
func to_concourse(opts := {}) -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o.merge(opts, true)
	# at your own base the lift goes up into the base, not a concourse
	var dest := BASE if bool(o.get("home", false)) and str(o.get("zone", "")) == "" else SCENE
	if dest == BASE:
		o["arrive"] = false
		o["at_bay"] = home_bay(int(o.get("wi", g.S.current)))
		for k in ["at_ramp", "auto_launch", "from_lift"]:
			o.erase(k)
	if g.smoke:
		_swap(dest, o)
		return true
	_begin(dest, o, "airlock", "INTO YOUR BASE" if dest == BASE else "TO THE CONCOURSE")
	return true

## Back down to your bay from the concourse.
func to_hangar() -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o["arrive"] = false
	o["from_lift"] = true
	o["zone"] = ""
	if g.smoke:
		_swap(HANGAR, o)
		return true
	_begin(HANGAR, o, "airlock", "HANGAR · BAY 0%d" % (int(o.get("bay", 0)) + 1))
	return true

## v0.62 from your base down to your own hangar: at the foot of your ship's
## ramp to walk aboard, or (launch) straight into the launch, the bay door
## opening ahead of you.
func board_home(launch := false) -> bool:
	if busy() or node == null:
		return false
	var o: Dictionary = node.opts.duplicate() if "opts" in node else {}
	o["home"] = true
	o["arrive"] = false
	o["from_lift"] = false
	o["at_bay"] = true
	o["at_ramp"] = not launch
	o["auto_launch"] = launch
	o["zone"] = ""
	if g.smoke:
		_swap(HANGAR, o)
		return true
	_begin(HANGAR, o, "airlock", "YOUR HANGAR · LAUNCH" if launch else "YOUR HANGAR")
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

## The hangar's launch animation has finished: fade back out to space.
func launch_done() -> bool:
	if node == null or not tr.is_empty():
		return false
	if g.smoke:
		_unmount()
		return true
	_begin("", {}, "fade")
	return true

func in_hangar() -> bool:
	return node != null and node.has_method("bay_centre")

func _begin(scene: String, opts: Dictionary, kind: String, label := ""):
	if scene != "":
		ResourceLoader.load_threaded_request(scene)
	tr = {"k": 0.0, "t": 0.0, "dur": 0.9 if kind == "fade" else seq.duration, "label": label if label != "" else str(opts.get("label", "")),
		"sub": "", "opts": opts, "scene": scene, "kind": kind, "done": false}

func _park():
	var sp: Array = spots(int(g.S.current))
	if last_home and g.base.has_hub(int(g.S.current)):
		var pd: Vector2 = ports(int(g.S.current)).back().entry
		g.S.player = pd + pd.normalized() * 40.0
		g.S.velocity = Vector2.ZERO
		g.S.facing = pd.angle()
		if g.get("camera") != null:
			g.camera.position = g.S.player
	elif not sp.is_empty():
		g.S.player = entry_of(sp[0]) + Vector2(0, 40)
		g.S.velocity = Vector2.ZERO
		g.S.facing = PI * 0.5
		if g.get("camera") != null:
			g.camera.position = g.S.player

func step_fallback(dt: float):
	tr.t += dt
	var k: float = tr.t / float(tr.dur)
	if k >= 0.5 and not tr.done:
		var sc: String = tr.scene
		if sc != "" and ResourceLoader.load_threaded_get_status(sc) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			k = 0.5          # hold behind the veil while loading
			tr.t = 0.5 * float(tr.dur)
			tr["hold"] = float(tr.get("hold", 0.0)) + dt
		else:
			tr.done = true
			if sc != "":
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
	node.setup(g, opts)
	if first:
		paused_before = g.paused
		g.paused = true
		g.visible = false
		g.ui.visible = false

func _mount(opts: Dictionary):
	_swap(SCENE, opts)

func _unmount():
	if node != null:
		node.queue_free()
		node = null
	g.paused = paused_before
	g.visible = true
	g.ui.visible = true
	_park()

func draw_veil():
	if not appr.is_empty():
		_draw_card(veil, 0.0, float(appr.t))
	if tr.is_empty():
		return
	if str(tr.get("kind", "airlock")) == "fade":
		var a := 1.0 - absf(float(tr.k) - 0.5) * 2.0
		veil.draw_rect(Rect2(Vector2.ZERO, veil.get_viewport_rect().size), Color(0.01, 0.015, 0.02, clampf(a * 1.4, 0.0, 1.0)))
		if not appr.is_empty() or (tr.opts is Dictionary and tr.opts.get("arrive", false)):
			_draw_card(veil, 0.3 * float(tr.k), 1.0)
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

func draw_voxel(v, wi: int):
	if not v.has_sprite(MODEL):
		return
	v.set_tint(SLOT, livery(wi))
	for p in spots(wi):
		if g.drawer.visible(p, 420):
			v.put(MODEL, p, 0.0, SCALE, Color(float(SLOT) / 255.0, 0, 0, 1))
			for b in v.anchor(MODEL, "beacon", p, 0.0, SCALE):
				v.add_light(b, 90.0, 220.0, Color(1.0, 0.85, 0.5), 0.6)
			# the hangar door glows on the south face
			v.add_light(p + Vector2(0, DOOR_D - 6.0), 20.0, 120.0, Color(0.4, 0.75, 1.0), 0.9)

## The exchange's colours follow the system's culture (v0.23).
func livery(wi: int) -> Color:
	var gx = g.get("galaxy")
	if gx != null and gx.has_method("culture"):
		return Color(str(gx.culture(g.db.system_of(wi)).hall))
	return LIVERY

## Other ships using the exchange are NPC traffic (src/flight/traffic.gd).

func draw_fx(fx: Node2D):
	var font := ThemeDB.fallback_font
	if inside():
		return
	for pt in ports(int(g.S.current)):
		var e: Vector2 = pt.entry
		var door: Vector2 = pt.door
		if not g.drawer.visible(e, 420):
			continue
		var d: float = g.S.player.distance_to(e)
		var a := clampf(1.0 - (d - 200.0) / 900.0, 0.0, 1.0)
		if a <= 0.0:
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 3.0)
		var home := str(pt.kind) == "base"
		var col := Color(0.55, 1.0, 0.6) if home else Color(1.0, 0.8, 0.4)
		if home:
			# landing pad: a ring with a chasing light
			fx.draw_arc(door, PAD_R, 0.0, TAU, 40, Color(col, 0.3 * a + 0.25 * pulse * a), 2.0)
			var ang: float = g.time * 2.0
			fx.draw_circle(door + Vector2.from_angle(ang) * PAD_R, 3.0, Color(col, a))
			fx.draw_string(font, door + Vector2(-60, -PAD_R - 10), "LANDING PAD", HORIZONTAL_ALIGNMENT_CENTER, 120, 8, Color(col, a))
			continue
		# approach lane: entry beacon ring, edge lights and chevrons running in
		fx.draw_arc(e, DOCK_R, 0.0, TAU, 48, Color(col, 0.25 * a + 0.2 * pulse * a), 1.5)
		var n := 10
		for i in range(n + 1):
			var f := float(i) / n
			var q: Vector2 = e.lerp(door, f)
			var lit := int(g.time * 6.0) % n == n - i
			for sx in [-46.0, 46.0]:
				fx.draw_circle(q + Vector2(sx, 0), 2.5 if lit else 1.6, Color(col, a * (1.0 if lit else 0.45)))
		for i in range(4):
			var f2 := fmod(g.time * 0.5 + i * 0.25, 1.0)
			var c2: Vector2 = e.lerp(door, f2)
			fx.draw_polyline([c2 + Vector2(-12, 6), c2, c2 + Vector2(12, 6)], Color(col, a * 0.6 * (1.0 - f2 * 0.6)), 2.0)
		fx.draw_string(font, e + Vector2(-80, DOCK_R + 16), label(int(g.S.current)).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 160, 9, Color(1.0, 0.85, 0.55, a))
		fx.draw_string(font, e + Vector2(-80, DOCK_R + 28), g.controls.fill("fly into the lane, {use} to dock"), HORIZONTAL_ALIGNMENT_CENTER, 160, 7, Color(0.8, 0.9, 1.0, a * 0.8))
