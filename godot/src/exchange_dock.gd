extends CanvasLayer
## Trade exchanges in space and the way in and out of them. An exchange is a
## neutral commercial station you fly into to dock; the docking clamps and
## airlock cycle (AirlockSeq) play while the interior scene loads, so there
## is never a loading screen. Uses the scene layer (g.scenes) when it is
## present; otherwise hosts the interior itself the same way.

const SCENE := "res://interior/interior.tscn"
const AirlockSeq := preload("res://interior/airlock_seq.gd")
const DOCK_R := 62.0          # fly this close to the docking port to dock
const REARM_R := 170.0        # leave this far before you can dock again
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

func _init(game):
	g = game
	layer = 60
	seq = AirlockSeq.new()
	stage = Node2D.new()     # a CanvasItem, so mounted scenes stay under the veil
	add_child(stage)
	veil = Control.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.draw.connect(func(): if not tr.is_empty(): seq.draw(veil, tr.k, tr))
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
	return [Vector2(-560, -110)] if wi == 0 else []

func label(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	return str(g.db.systems[si].name) + " Exchange"

func inside() -> bool:
	return node != null or (g.get("scenes") != null and g.scenes.has_method("in_mode") and g.scenes.in_mode() and str(g.scenes.mode) == "station_interior")

func busy() -> bool:
	return not tr.is_empty() or (g.get("scenes") != null and g.scenes.has_method("busy") and g.scenes.busy())

# ------------------------------------------------------- shopping rules

## Purchases happen only inside an exchange.
func can_buy() -> bool:
	return shop_anywhere or inside()

func zone_name(zone: String) -> String:
	for z in preload("res://interior/shop_items.gd").ZONES:
		if z.id == zone:
			return str(z.name).capitalize()
	return "the exchange"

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
		g.set_waypoint(n[1])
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

func _process(dt: float):
	if g.S.is_empty():
		return
	if not tr.is_empty():
		step_fallback(dt)
		return
	if inside() or busy():
		return
	if route_pi >= 0 and int(g.S.current) == route_pi:
		# arrived at the exchange's planet: fly the last leg
		route_pi = -1
		var sp: Array = spots(int(g.S.current))
		if not sp.is_empty():
			armed = true
			g.set_waypoint(sp[0])
	for p in spots(int(g.S.current)):
		var d: float = g.S.player.distance_to(p)
		if d > REARM_R:
			continue
		if armed and d < DOCK_R and not g.smoke:
			dock()
		return
	armed = true

func dock() -> bool:
	if inside() or busy():
		return false
	armed = false
	var wi := int(g.S.current)
	var opts := {"wi": wi, "label": label(wi).to_upper(), "sub": "Neutral trade concourse · all vendors", "zone": want_zone}
	want_zone = ""
	g.S.velocity = Vector2.ZERO
	var sc = g.get("scenes")
	if sc != null and sc.has_method("enter") and sc.modes.has("station_interior"):
		return sc.enter("station_interior", opts)
	# fallback host
	ResourceLoader.load_threaded_request(SCENE)
	tr = {"k": 0.0, "t": 0.0, "dur": seq.duration, "label": opts.label, "sub": "DOCKING", "opts": opts, "in": true, "done": false}
	if g.smoke:
		_mount(opts)
		tr = {}
	return true

## Back to your ship: the reverse airlock cycle, then the interior is freed.
func undock() -> bool:
	if busy():
		return false
	var sc = g.get("scenes")
	if node == null and sc != null and sc.has_method("exit"):
		sc.exit()
		_park()
		return true
	tr = {"k": 0.0, "t": 0.0, "dur": seq.duration, "label": "UNDOCKING", "sub": "", "in": false, "done": false}
	if g.smoke:
		_unmount()
		tr = {}
	return true

func _park():
	var sp: Array = spots(int(g.S.current))
	if not sp.is_empty():
		g.S.player = sp[0] + Vector2(0, 120)
		g.S.velocity = Vector2.ZERO
		if g.get("camera") != null:
			g.camera.position = g.S.player

func step_fallback(dt: float):
	tr.t += dt
	var k: float = tr.t / float(tr.dur)
	if k >= 0.5 and not tr.done:
		if tr["in"] and ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			k = 0.5          # hold behind the closed airlock while loading
			tr.t = 0.5 * float(tr.dur)
			tr["hold"] = float(tr.get("hold", 0.0)) + dt
		else:
			tr.done = true
			if tr["in"]:
				_mount(tr.opts)
			else:
				_unmount()
	tr.k = minf(k, 1.0)
	veil.queue_redraw()
	if k >= 1.0:
		tr = {}
		veil.queue_redraw()

func _mount(opts: Dictionary):
	var ps: PackedScene = ResourceLoader.load_threaded_get(SCENE) if ResourceLoader.load_threaded_get_status(SCENE) == ResourceLoader.THREAD_LOAD_LOADED else load(SCENE)
	node = ps.instantiate()
	stage.add_child(node)
	node.setup(g, opts)
	paused_before = g.paused
	g.paused = true
	g.visible = false
	g.ui.visible = false

func _unmount():
	if node != null:
		node.queue_free()
		node = null
	g.paused = paused_before
	g.visible = true
	g.ui.visible = true
	_park()

# ------------------------------------------------------------- drawing

func draw_voxel(v, wi: int):
	if not v.has_sprite(MODEL):
		return
	v.set_tint(SLOT, LIVERY)
	for p in spots(wi):
		if g.drawer.visible(p, 160):
			v.put(MODEL, p, g.time * 0.03, 1.25, Color(float(SLOT) / 255.0, 0, 0, 1))
			for b in v.anchor(MODEL, "beacon", p, g.time * 0.03, 1.25):
				v.add_light(b, 40.0, 110.0, Color(1.0, 0.85, 0.5), 0.6)

func draw_fx(fx: Node2D):
	var font := ThemeDB.fallback_font
	for p in spots(int(g.S.current)):
		if not g.drawer.visible(p, 200):
			continue
		var d: float = g.S.player.distance_to(p)
		var a := clampf(1.0 - (d - 120.0) / 500.0, 0.0, 1.0)
		if a <= 0.0 or inside():
			continue
		var pulse := 0.5 + 0.5 * sin(g.time * 3.0)
		fx.draw_arc(p, DOCK_R, 0.0, TAU, 48, Color(1.0, 0.8, 0.4, 0.25 * a + 0.2 * pulse * a), 1.5)
		var txt := label(int(g.S.current)).to_upper()
		fx.draw_string(font, p + Vector2(-60, -DOCK_R - 46), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 9, Color(1.0, 0.85, 0.55, a))
		fx.draw_string(font, p + Vector2(-60, -DOCK_R - 34), "fly in to dock", HORIZONTAL_ALIGNMENT_CENTER, 120, 7, Color(0.8, 0.9, 1.0, a * 0.8))
