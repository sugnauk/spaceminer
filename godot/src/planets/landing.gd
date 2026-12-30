extends Node
## Planet landings, phase 1 (v0.29, issue #110). Reached as g.landing.
##
## Which bodies you can land on, the landing sites on each, size rules and
## fees, the tower's pad call, the descent and ascent sequences
## (src/planets/descent.gd) and the hand-off into the surface scene. The
## surface itself (src/planets/surface.gd, g.surface_enter) belongs to the
## surface thread; this module only calls into it.
##
## Flow:
##  1. Every landable body has a landing zone in flight (a dashed ring over
##     the planet disc inside the asteroid ring, or round the moon). Fly into
##     it and the interact key (E / A / USE, src/flight/interact.gd) offers
##     "Land at <site>": default_site() picks your map choice, your ground
##     contract's site, or the capital. v0.58: the old L key is gone.
##  2. To land somewhere else, pick a site on the Map app's Landing page
##     (src/planets/site_map.gd). Inside the zone the descent starts; outside
##     it the zone is marked and autopilot flies you there.
##  3. The flight down (mode "landing", descent.gd): one flight from orbit to
##     over your pad. It lands itself, and the stick (WASD) takes over.
##  4. Touchdown: the fee is paid, the landed state is saved, and the surface
##     scene fades in under your ship: g.surface_enter(site, pad), with the
##     tower's pad call. Only reduced motion and loading a save use the curtain.
##  5. The surface scene calls take_off() when you launch: the flight up plays
##     and you are back in space above the body.
##
## Interface with the surface thread (both sides keep to it):
##   g.surface_enter(site_key: String, pad: int)   surface scene, ship on pad
##   g.landing.take_off()                          launch from the pad
##   g.landing.landed_site() -> String             current site key or ""
## Also here for the surface scene: site(key), pad_model(), pad_scale(),
## shuttle() (XL/X hulls land by shuttle and their ship stays in orbit).
##
## State: S.landing (a store, created on first use; old saves need nothing).

const Seq = preload("res://src/core/scenes.gd").Seq
const MoonView = preload("res://src/planets/moon_view.gd")
const ShipLayout = preload("res://src/stations/ship_layout.gd")
const Beacons = preload("res://src/planets/site_beacons.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const GroundPlaces = preload("res://src/planets/ground_places.gd")
const PlanetFly = preload("res://src/planets/planet_fly.gd")

var g
var beacons                         # where each site is on its globe and in flight (site_beacons.gd)
var store_key := "landing"

const FEE_BASE := 60.0              # CR at a landing zone, times payscale.cost_mult()
const MOON_MARGIN := 140.0          # past the moon's visible edge you can still begin
const CLS_RANK := {"S": 0, "M": 1, "L": 2, "XL": 3, "X": 4}
const ROUGH_KINDS := ["camp", "crash", "ore", "cave", "bunker"]   # wild sites on bare ground
const KIND_NAMES := {"city": "Capital city", "lz": "Landing zone", "outpost": "Outpost", "camp": "Hostile camp", "crash": "Crash site", "ore": "Ore field", "cave": "Caves", "bunker": "Bunker"}
const LAW_NAMES := {"nofire": "No-fire zone", "system": "System law", "lawless": "Lawless"}
const MODE := "landing"
const CURTAIN_FADE := 0.45          # s for the dark curtain to close or open
const HANDOFF_TIMEOUT := 8.0        # s to wait for the surface scene before the stand-in

## Phase-1 sites, used only while content.json has no SITES list. The surface
## thread owns the real list (tools/content.py, SITES block) and its keys;
## once that is merged this table is never read and can be deleted.
const FALLBACK_SITES := [
	{"key": "greenfall", "name": "Greenfall landing zone", "body": "terra", "kind": "lz", "seed": 1101, "pads": 4, "max_cls": "L", "law": "nofire",
		"desc": "Terra's landing zone, run by the Kepler Mining Authority: shops, contracts, fuel and repairs."},
	{"key": "terra_crash", "name": "Crashed freighter", "body": "terra", "kind": "crash", "seed": 1102, "pads": 1, "max_cls": "M", "law": "system",
		"desc": "A freighter came down in the hills. Salvage, survivors and scavengers."},
	{"key": "terra_ore", "name": "Halvorsen ore field", "body": "terra", "kind": "ore", "seed": 1103, "pads": 1, "max_cls": "M", "law": "system",
		"desc": "Surface outcrops to hand-mine. Fill a backpack and carry it aboard."},
	{"key": "drywell", "name": "Drywell outpost", "body": "selka", "kind": "outpost", "seed": 2101, "pads": 2, "max_cls": "M", "law": "system",
		"desc": "A Halvorsen mining camp on Selka: local jobs, an ore buyer and fuel."},
	{"key": "selka_camp", "name": "Relay mesa camp", "body": "selka", "kind": "camp", "seed": 2102, "pads": 1, "max_cls": "M", "law": "lawless",
		"desc": "A gang of Clan outcasts dug in round an old relay. Turrets and a loot cache."},
]

var moon_view                       # MoonView: Selka in space (voxel shader)
var curtain: ColorRect              # dark cover held across scene swaps
var curtain_layer: CanvasLayer
var curtain_a := 0.0
var curtain_to := 0.0
## Hand-off state machine: "" | "to_surface" (waiting for the descent scene to
## close, then for the surface to mount) | "surface_wait" | "to_ascent" |
## "resume" (loading a save made on the ground).
var step_state := ""
var step_t := 0.0
var pending := {}                   # {site, pad} between touchdown and surface
var fly_in := false                 # v0.181 the surface opens with the flown final approach (pad_fly.gd)
var resumed := false

func _init(game):
	g = game
	beacons = Beacons.new(game)
	name = "Landing"

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if g.get("scenes") != null:
		g.scenes.register_mode(MODE, {"scene": "res://src/planets/descent.gd", "sequence": "landing_veil",
			"exit_sequence": "landing_veil", "keep_sim": true})
		g.scenes.register_sequence("landing_veil", Veil.new())
	curtain_layer = CanvasLayer.new()
	curtain_layer.layer = 90
	add_child(curtain_layer)
	curtain = ColorRect.new()
	curtain.color = Color(0.012, 0.018, 0.035, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.visible = false
	curtain_layer.add_child(curtain)
	if g.get("voxel") and not g.smoke:
		moon_view = MoonView.new(g)
		g.add_child(moon_view)
		# behind the asteroids and ships: before the voxel world's layer
		if g.get("vworld") != null and g.vworld.layer.get_parent() == g:
			g.move_child(moon_view, g.vworld.layer.get_index())

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"site": "", "pad": 0, "body": "", "shuttle": false, "hull": -1, "landings": 0,
		"fees": 0.0, "seen": {}, "target": "", "visited": {}}

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ data

func sites() -> Array:
	if g.get("sites") != null:
		return g.sites.all()
	var s = g.db.data.get("SITES", null)
	if s is Array and not (s as Array).is_empty():
		return s
	return FALLBACK_SITES

## The site list sorted once into {key: site} and {body: [sites]}, again
## whenever it is a new list (a claim staked, another galaxy). Flight, the
## radar and the beacons ask for these dozens of times a frame.
var _src = null
var _planets = null
var _by_key := {}
var _by_body := {}
var _bodies := {}            # planet index -> bodies()
var _wi := {}                # body key -> planet index

func _index():
	var all := sites()
	if is_same(all, _src) and is_same(g.db.planets, _planets):
		return
	_src = all
	_planets = g.db.planets
	_by_key = {}
	_by_body = {}
	_bodies = {}
	_wi = {}
	for s in all:
		var k := str(s.get("key", ""))
		if not _by_key.has(k):
			_by_key[k] = s
		var b := str(s.get("body", ""))
		if _by_body.has(b):
			_by_body[b].append(s)
		else:
			_by_body[b] = [s]
	for b in _by_body:
		_by_body[b].make_read_only()        # shared by everyone who asks

func site(key: String) -> Dictionary:
	_index()
	return _by_key.get(key, {})

func moons_data() -> Array:
	var m = g.db.data.get("MOONS", [])
	return m if m is Array else []

func moon(key: String) -> Dictionary:
	for m in moons_data():
		if str(m.key) == key:
			return m
	return {}

static func planet_key(name: String) -> String:
	return name.to_lower().replace(" ", "_")

## Landable bodies at planet wi: the planet itself when it has sites, then
## its moons. [{key, name, kind: "planet" | "moon", wi, airless, desc}]
func bodies(wi: int) -> Array:
	if wi < 0 or wi >= g.db.planets.size():
		return []
	_index()
	if _bodies.has(wi):
		return _bodies[wi]
	var out: Array = []
	var p: Dictionary = g.db.planets[wi]
	var pk := planet_key(str(p.name))
	if not sites_on(pk).is_empty() and str(p.get("type", "")) != "gas":
		out.append({"key": pk, "name": str(p.name), "kind": "planet", "wi": wi, "airless": false,
			"desc": str(g.db.data.ENV.get(str(p.type), {}).get("label", str(p.type).capitalize())) + " world with an atmosphere"})
	for m in moons_data():
		if str(m.get("planet", "")) == str(p.name):
			out.append({"key": str(m.key), "name": str(m.name), "kind": "moon", "wi": wi, "airless": bool(m.get("airless", true)),
				"desc": str(m.get("desc", ""))})
	out.make_read_only()
	_bodies[wi] = out
	return out

func body(key: String, wi := -1) -> Dictionary:
	if wi < 0:
		wi = int(g.S.current)
	for b in bodies(wi):
		if b.key == key:
			return b
	return {}

## The planet index a body belongs to (-1 when unknown).
func body_wi(key: String) -> int:
	_index()
	if not _wi.has(key):
		_wi[key] = _find_wi(key)
	return _wi[key]

func _find_wi(key: String) -> int:
	for i in range(g.db.planets.size()):
		if planet_key(str(g.db.planets[i].name)) == key:
			return i
	var m := moon(key)
	if not m.is_empty():
		for i in range(g.db.planets.size()):
			if str(g.db.planets[i].name) == str(m.planet):
				return i
	return -1

func sites_on(body_key: String) -> Array:
	_index()
	return _by_body.get(body_key, [])

func airless(body_key: String) -> bool:
	var m := moon(body_key)
	return not m.is_empty() and bool(m.get("airless", true))

# --------------------------------------------------------------- geometry

## Where a moon sits in its planet's world (outside the asteroid ring).
func moon_pos(m: Dictionary, wi: int) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	return (Vector2(rg.c) + Vector2.from_angle(float(m.get("angle", 2.25))) * (float(rg.out) + float(m.get("orbit", 760)))).round()

## Visible radius of a moon in world units (its model drawn at its scale).
func moon_radius(m: Dictionary) -> float:
	return 117.0 * float(m.get("scale", 3.2))

## The main landing zone of a body: over its city or port, or the middle of
## a moon. Each site has its own zone: site_pos().
func corridor(body_key: String, wi := -1) -> Vector2:
	if wi < 0:
		wi = int(g.S.current)
	var m := moon(body_key)
	if not m.is_empty():
		return moon_pos(m, wi)
	var on := sites_on(body_key)
	for s in on:
		if is_port(s):
			return beacons.spot(str(s.key), wi)
	return beacons.spot(str(on[0].key), wi) if not on.is_empty() else Vector2(g.rocks.ring(wi).c)

## The point in space to fly to for one site.
func site_pos(key: String, wi := -1) -> Vector2:
	return beacons.spot(key, wi)

func corridor_r(body_key: String) -> float:
	var m := moon(body_key)
	return moon_radius(m) + MOON_MARGIN if not m.is_empty() else Beacons.R

## The body you are over a landing zone of now ("" if none).
func in_corridor() -> String:
	return str(site(beacons.here()).get("body", ""))

# ------------------------------------------------------------------ rules

## Landing zones and capital cities: big pads, fees, the shuttle for capitals.
static func is_port(s: Dictionary) -> bool:
	return str(s.get("kind", "")) in ["lz", "city"]

func hull_cls(hid := -1) -> String:
	if hid < 0:
		hid = int(g.S.hull_id)
	return str(g.db.hull(hid).get("cls", "S"))

## XL and X hulls stay in orbit; a landing-zone shuttle takes you down.
func needs_shuttle(hid := -1) -> bool:
	return CLS_RANK.get(hull_cls(hid), 0) >= CLS_RANK.XL

## Why this hull cannot land at the site ("" when it can). Proposal 7:
## S anywhere; M where the site allows M; L at the landing zone's large pad
## only, except the Harrow dropship at camps and outposts; XL / X by shuttle,
## landing zones only.
func size_lock(s: Dictionary, hid := -1) -> String:
	if hid < 0:
		hid = int(g.S.hull_id)
	var cls := hull_cls(hid)
	var kind := str(s.get("kind", ""))
	var max_cls := str(s.get("max_cls", "M"))
	var rank: int = CLS_RANK.get(cls, 0)
	if rank >= CLS_RANK.XL:
		return "" if kind in ["lz", "city"] else "Capital ships stay in orbit: the shuttle only flies to landing zones"
	if cls == "L" and str(g.db.hull(hid).get("key", "")) == "harrow" and kind in ["camp", "outpost"]:
		return ""
	# an L hull with the mech in its bay sets down on a wild site's
	# rough ground and sets it down (src/planets/ground_kit.gd)
	if cls == "L" and kind in ROUGH_KINDS and g.get("sites") != null and g.sites.kit.deploys(hid):
		return ""
	if rank > int(CLS_RANK.get(max_cls, 1)):
		if cls == "L" and kind == "claim":
			return "Build a Landing pad L on your claim first"
		if cls == "L":
			return "L hulls land at the landing zone's large pad only, or at wild sites with a mech in the bay"
		return "No pad here fits a %s hull (up to %s)" % [cls, max_cls]
	return ""

func fee(s: Dictionary, hid := -1) -> float:
	if not is_port(s):
		return 0.0
	return float(roundi(FEE_BASE * g.pay.cost_mult(hid) / 10.0) * 10)

## Why you cannot land at a site right now ("" when you can).
func lock(key: String) -> String:
	var s := site(key)
	if s.is_empty():
		return "Unknown site"
	if g.get("explore") != null and not g.explore.cave_known(s):
		return "Hidden: fly near %s and ping your scanner to find the way in" % str(body(str(s.body)).get("name", s.body))
	if landed():
		return "You're already on the ground"
	var wi := body_wi(str(s.body))
	if wi != int(g.S.current):
		return "Fly to %s first" % (str(g.db.planets[wi].name) if wi >= 0 else "that planet")
	if g.get("law") != null and g.law.in_prison():
		return "You are serving time in %s" % str(g.law.house().name)
	if g.get("pilot") != null and g.pilot.claim_pending():
		return "Waiting on your insurance claim"
	if g.fuel.stranded():
		return "Out of fuel"
	var sl := size_lock(s)
	if sl != "":
		return sl
	if float(g.S.credits) + 0.01 < fee(s):
		return "Landing fee ₢%s" % g.fmt(fee(s))
	return ""

## Tower pad call: L hulls get the large pad (the last one), everyone else
## one of the others, seeded so the same visit gets the same pad.
func assign_pad(key: String, hid := -1) -> int:
	var s := site(key)
	var pads := maxi(1, int(s.get("pads", 1)))
	if pads == 1:
		return 1
	if hid < 0:
		hid = int(g.S.hull_id)
	if str(s.get("kind", "")) == "claim":
		# v0.83 your outpost: the L pad for L hulls, else your first pad
		# module, else the bare ground (pad 1); module pads follow in order
		var n := 1
		var first := 0
		for m in s.get("modules", []):
			if str(m.key) in ["pad_m", "pad_l"]:
				n += 1
				if str(m.key) == "pad_l" and hull_cls(hid) == "L":
					return n
				if first == 0 and str(m.key) == "pad_m":
					first = n
		return first if first > 0 else 1
	if hull_cls(hid) == "L" and is_port(s):
		return pads
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.get("seed", 1)) * 97 + int(st().landings) * 13 + hid
	var small := pads - 1 if is_port(s) else pads
	return 1 + rng.randi() % maxi(1, small)

# ------------------------------------------------------------------ state

func landed() -> bool:
	return str(st().site) != ""

func landed_site() -> String:
	return str(st().site)

func landed_pad() -> int:
	return int(st().pad)

func landed_body() -> String:
	return str(st().body)

func shuttle() -> bool:
	return landed() and bool(st().shuttle)

## You changed ships while down (a showroom, the Sales Hall): the new hull
## takes the pad, or the shuttle if it's one that stays in orbit.
func sync_hull():
	if landed() and int(st().hull) != int(g.S.hull_id):
		st().hull = int(g.S.hull_id)
		st().shuttle = needs_shuttle()

## The model standing on the pad: your hull, or the landing-zone shuttle.
func pad_model() -> String:
	if bool(st().get("shuttle", false)) or (not landed() and needs_shuttle()):
		return "vx_unit_shuttle"
	var hid := int(st().hull) if landed() and int(st().hull) >= 0 else int(g.S.hull_id)
	return "vx_ship_" + str(g.db.hull(hid).key)

## Draw scale of pad_model() in the descent and ascent scenes (world units
## per voxel / 1.5). On the ground hulls stand at true scale: ground_scale().
func pad_scale() -> float:
	if pad_model() == "vx_unit_shuttle":
		return 2.2
	return float({"S": 0.85, "M": 1.0, "L": 1.2}.get(hull_cls(), 1.0))

## Draw scale of pad_model() in the surface scene: a hull's true scale, and
## the shuttle (a small model) as long as a small ship, inside any pad's edge.
func ground_scale() -> float:
	if pad_model() == "vx_unit_shuttle":
		return ShipLayout.hull_k("S") * 2.0
	return ShipLayout.hull_k(hull_cls(), str(pad_model()).trim_prefix("vx_ship_"))

## True while a descent, an ascent or a scene swap of ours is running.
func busy() -> bool:
	return step_state != "" or (g.get("scenes") != null and g.scenes.mode == MODE)

# ----------------------------------------------------------------- prompt

## The context prompt for the flight HUD ("" when there is nothing to land on).
## v0.58: the interact key lands (src/flight/interact.gd); this names it.
func prompt() -> String:
	if landed() or busy() or (g.get("scenes") != null and (g.scenes.in_mode() or g.scenes.busy())):
		return ""
	var here := in_corridor()
	if here == "":
		return ""
	var key := default_site(here)
	return ("Land at " + str(site(key).get("name", key))) if key != "" else "Choose a landing site on " + str(body(here).get("name", here))

## The site the interact key lands at over a body: the one you are over,
## then the site you picked on the map, then your active ground contract's site, then the body's
## capital city or landing zone, then any site your hull fits.
func default_site(body_key: String) -> String:
	var on := sites_on(body_key)
	if on.is_empty():
		return ""
	var under: String = beacons.here()
	if under != "" and str(site(under).body) == body_key:
		return under
	var tgt := str(st().target)
	if tgt != "" and str(site(tgt).get("body", "")) == body_key:
		return tgt
	if g.get("ground") != null:
		var m: Dictionary = g.ground.active()
		var mk := str(m.get("site_key", ""))
		if mk != "" and str(site(mk).get("body", "")) == body_key:
			return mk
	for s in on:
		if is_port(s) and size_lock(s) == "":
			return str(s.key)
	for s in on:
		if size_lock(s) == "":
			return str(s.key)
	return str(on[0].key)

## Land from the Commands menu or the Map: inside a landing zone, land at
## the default site; elsewhere, open the site map to pick one.
func on_key():
	if landed() or busy():
		return
	var here := in_corridor()
	if here != "" and default_site(here) != "":
		begin(default_site(here))
		return
	if bodies(int(g.S.current)).is_empty():
		g.notify("Nothing to land on here: capital worlds and some moons have landing sites", Color("#9fb3c8"))
		return
	focus_body = here
	g.ui.open("landing")

var focus_body := ""                # body the site map opens on
var dev_opts := {}                  # dev: --land stage to freeze the scene at

## Chosen from the site map: begin now if inside the body's corridor, else
## mark the corridor and fly there.
func choose(key: String) -> bool:
	var why := lock(key)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	var s := site(key)
	st().target = key
	if beacons.here() == key or g.smoke:
		return begin(key)
	g.waypoint = site_pos(key)
	g.ship.autopilot = true
	g.notify("Autopilot is flying you to %s and landing you there" % str(s.name), Color("#7fd3ff"))
	if g.ui != null:
		g.ui.close()
	return true

# ---------------------------------------------------------------- descent

func begin(key: String) -> bool:
	var why := lock(key)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	var s := site(key)
	var pad := assign_pad(key)
	st().target = ""
	g.waypoint = null
	g.ship.autopilot = false
	pending = {"site": key, "pad": pad}
	if g.ui != null:
		g.ui.close()
	if g.smoke:
		touchdown(key, pad)
		return true
	var bk := str(s.body)
	var seen: bool = bool(st().seen.get(bk, false))
	st().seen[bk] = true
	g.audio.play("warp", Vector2.ZERO)
	var o := {"phase": "descent", "site": key, "pad": pad, "body": bk, "airless": airless(bk),
		"seq": "blend", "ready": flight_ready, "seen": seen, "shuttle": needs_shuttle(), "label": str(s.name).to_upper(), "sub": str(body(bk).get("name", bk))}
	o.merge(dev_opts)
	dev_opts = {}
	return g.scenes.enter(MODE, o)

## The ship is down: pay the fee, save the landed state, hand over to the
## surface scene. Called by the descent scene (and at once in tests).
## flown: the descent hands over at the cloud break and you fly the final
## approach in the surface scene itself (surface.gd, pad_fly.gd).
func touchdown(key: String, pad: int, flown := false):
	fly_in = flown and not g.smoke
	var s := site(key)
	var f := fee(s)
	if f > 0.0:
		g.S.credits = float(g.S.credits) - f
		st().fees = float(st().fees) + f
		g.notify("Landing fee paid: ₢%s" % g.fmt(f), Color("#ffd27a"))
	var x := st()
	x.site = key
	x.pad = pad
	x.body = str(s.get("body", ""))
	x.shuttle = needs_shuttle()
	x.hull = int(g.S.hull_id)
	x.landings = int(x.landings) + 1
	x.visited[key] = int(x.visited.get(key, 0)) + 1
	g.S.velocity = Vector2.ZERO
	if g.bus:
		g.bus.emit_event("location_entered", {"wi": int(g.S.current), "site": key, "how": "land"})
	handoff()

## What the flight down and up (descent.gd) needs of a site before it can show
## it: the globe's pictures, the plan of the place, a moon's own small globe.
var moon_hd = null                  # PlanetHD of the moon you are at

func flight_ready() -> bool:
	if DisplayServer.get_name() == "headless" or bool(g.settings.get("motion", false)):
		return true
	var s := site(str(pending.get("site", landed_site())))
	if s.is_empty():
		return true
	var painted: bool = g.planet_view.places.want(s, 24000, true, _city_map(s)) != null
	return is_equal_approx(float(_globe(s).material.get_shader_parameter("ready")), 1.0) and painted

## The map of the capital you fly to, or have just left: its real houses stand
## on it in the flight. Laid out here, once; the surface scene takes it over.
func _city_map(s: Dictionary) -> Dictionary:
	if str(s.get("kind", "")) != "city":
		return {}
	var sc = g.sites.scene()
	if sc != null and str(sc.site.get("key", "")) == str(s.key) and not sc.map.is_empty():
		return sc.map
	if Gen.early_map(s).is_empty() and (g.planet_view.places.city == null or str(g.planet_view.places.city.site.key) != str(s.key)):
		Gen.early(Gen.wild_plans().as_left(s.duplicate(), g.get("story")))
	var m: Dictionary = Gen.early_map(s)
	return m if not m.is_empty() else g.planet_view.places.city.map

func _globe(s: Dictionary):
	var m := moon(str(s.get("body", "")))
	if m.is_empty():
		g.planet_view.hd.rest(false)
		return g.planet_view.hd
	if moon_hd == null:
		moon_hd = load("res://src/galaxy/planet_hd.gd").new(400)
		add_child(moon_hd)
	moon_hd.show_planet(PlanetFly.moon_look(m))
	return moon_hd

func show_flight(fly, s: Dictionary, pad: int):
	var bk := str(s.body)
	var hd = _globe(s)
	var plan = g.planet_view.places.want(s, 60000000, true, _city_map(s))
	var way: Array = GroundPlaces.stand(hd.material, beacons.on_disc(bk).get(str(s.key), Vector2.ZERO), g.planet_view.look_tilt(0.0))
	var wide: float = GroundPlaces.width(s, g.planet_view.radius) * g.planet_view.FACE_K
	fly.town = GroundPlaces.glow(s)
	fly.show_place(hd, way[0], way[1], plan, wide, GroundPlaces.pad_cell(plan, pad), airless(bk))

## Close the descent and open the surface: a flown one fades straight into it,
## one that was skipped (reduced motion) changes behind the curtain.
func handoff():
	pending = {"site": landed_site(), "pad": landed_pad()}
	if fly_in and g.scenes.mode == MODE and _enter_surface():
		step_state = "surface_wait"
		step_t = 0.0
		return
	if g.smoke:
		if g.scenes.mode == MODE:
			g.scenes.exit()
		_enter_surface()
		return
	_curtain(1.0, true)
	step_state = "to_surface"
	step_t = 0.0

func _enter_surface() -> bool:
	var key := str(pending.get("site", landed_site()))
	var pad := int(pending.get("pad", landed_pad()))
	return bool(g.surface_enter(key, pad, {"seq": "blend"} if fly_in else {}))

# ----------------------------------------------------------------- ascent

## Launch from the pad (called by the surface scene). Plays the ascent and
## leaves you in space above the body.
## lifted: the surface scene already flew the lift-off (pad_fly.gd), so the
## ascent picks up at the climb through the clouds.
func take_off(lifted := false) -> bool:
	if not landed() or step_state != "":
		return false
	var bk := landed_body()
	var key := landed_site()
	var x := st()
	var pad := int(x.pad)
	var by_shuttle: bool = bool(x.shuttle)
	x.site = ""
	x.pad = 0
	x.shuttle = false
	# back in space just outside the corridor, facing away from the body
	var wi := body_wi(bk)
	if wi == int(g.S.current):
		var c := site_pos(key, wi)
		var out := Vector2.from_angle(g.rocks.RING_DIR + PI)
		if not moon(bk).is_empty():
			c = corridor(bk, wi)
			out = (c - Vector2(g.rocks.ring(wi).c)).normalized()
		g.S.player = c + out * (corridor_r(bk) + 60.0)
		g.S.velocity = out * 60.0
		g.S.facing = out.angle()
		if g.camera != null:
			g.camera.position = g.S.player
	if g.bus:
		g.bus.emit_event("location_entered", {"wi": int(g.S.current), "site": "", "from": key, "how": "launch"})
	if g.smoke:
		if g.scenes.in_mode():
			g.scenes.exit()
		return true
	pending = {"site": key, "body": bk, "pad": pad, "shuttle": by_shuttle}
	if lifted and g.scenes.switch(MODE, _ascent({"seq": "blend", "ready": flight_ready})):
		step_state = "ascent_wait"
		step_t = 0.0
		return true
	_curtain(1.0)
	step_state = "to_ascent"
	step_t = 0.0
	g.audio.play("launch", Vector2.ZERO)
	return true

func _ascent(more := {}) -> Dictionary:
	var o := {"phase": "ascent", "site": str(pending.site), "body": str(pending.body), "pad": int(pending.pad),
		"airless": airless(str(pending.body)), "shuttle": bool(pending.shuttle), "seen": true}
	o.merge(more)
	return o

## The ascent scene has finished: back to space.
func ascent_done():
	if g.scenes.mode == MODE:
		g.scenes.exit({"exit_label": "", "ascended": true, "seq": "blend"})
	g.notify("Back in orbit", Color("#9fe8ff"))

# ------------------------------------------------------------ the curtain

func _curtain(to: float, instant := false):
	curtain_to = to
	if instant:
		curtain_a = to
	curtain.visible = curtain_a > 0.001 or to > 0.001
	curtain.color.a = curtain_a

func _process(dt: float):
	if g.S.is_empty():
		return
	if not g.scenes.in_mode() and not g.title_up():
		beacons.step(dt)
	if not is_equal_approx(curtain_a, curtain_to):
		curtain_a = move_toward(curtain_a, curtain_to, dt / CURTAIN_FADE)
		curtain.color.a = curtain_a
		curtain.visible = curtain_a > 0.001
	if not resumed:
		_try_resume()
	if step_state == "":
		return
	step_t += dt
	var sc = g.scenes
	match step_state:
		"to_surface":
			# 1) the descent scene closes under the curtain
			if curtain_a < 0.999:
				return
			if sc.busy():
				return
			if sc.in_mode():
				sc.exit()
				return
			_enter_surface()
			step_state = "surface_wait"
			step_t = 0.0
		"surface_wait":
			# 2) the surface mounts; then the curtain lifts
			if sc.in_mode() and not sc.busy():
				step_state = ""
				_curtain(0.0)
			elif not sc.in_mode() and not sc.busy() and step_t > HANDOFF_TIMEOUT:
				push_warning("the surface did not open: " + str(pending.site))      # better in space than behind a curtain
				st().site = ""
				step_state = ""
				_curtain(0.0)
		"to_ascent":
			if curtain_a < 0.999 or sc.busy():
				return
			if sc.in_mode():
				sc.exit()
				return
			sc.enter(MODE, _ascent({"ready": flight_ready}))
			step_state = "ascent_wait"
		"ascent_wait":
			if sc.mode == MODE and not sc.busy():
				step_state = ""
				_curtain(0.0)
			elif not sc.in_mode() and not sc.busy():
				step_state = ""
				_curtain(0.0)

## A save made on the ground loads beside your ship on its pad.
func _try_resume():
	if not landed():
		resumed = true
		return
	if g.smoke:
		resumed = true
		return
	if _hold_resume():
		return
	resumed = true
	if g.scenes.in_mode():
		return
	_curtain(1.0, true)
	pending = {"site": landed_site(), "pad": landed_pad()}
	_enter_surface()
	step_state = "surface_wait"
	step_t = 0.0

## True while the way back to the ground has to wait: for the player to choose
## on the title screen, or for a load. The curtain hides space meanwhile, but
## it lies above the title screen, so it stays open while that is up.
func _hold_resume() -> bool:
	if g.title_up():
		_curtain(0.0, true)
		return true
	if g.get("loading") != null and is_instance_valid(g.loading) and g.loading.is_inside_tree() or g.scenes.busy():
		_curtain(1.0, true)
		return true
	return false

# -------------------------------------------------------------------- dev

## Dev (--land <site> [in|out [seconds]]): start a landing straight away for
## render checks; with seconds, the flight down or up holds still there.
func dev_land(key: String, stage := "", t := -1.0):
	var s := site(key)
	if s.is_empty():
		push_warning("--land: no site " + key)
		return
	g.S.credits = maxf(float(g.S.credits), 20000.0)
	var wi := body_wi(str(s.body))
	if wi >= 0 and wi != int(g.S.current):
		g.travel(wi)
	g.S.player = site_pos(key)
	if g.camera != null:
		g.camera.position = g.S.player
	dev_opts = {"dev_t": t} if stage != "" else {}
	if stage == "out":
		st().site = key
		st().pad = assign_pad(key)
		st().body = str(s.body)
		resumed = true
		pending = {"site": key, "body": str(s.body), "pad": landed_pad(), "shuttle": needs_shuttle()}
		dev_opts.ready = flight_ready
		g.scenes.enter(MODE, _ascent(dev_opts))
		dev_opts = {}
	else:
		st().seen[str(s.body)] = true
		begin(key)

## Shared veil for entering and leaving the landing scenes: a deep blue fade
## with the site's name.
class Veil extends Seq:
	func _init():
		duration = 1.2
	func draw(ci: Control, k: float, tr: Dictionary):
		var a := veil_alpha(k, 0.45)
		ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.012, 0.018, 0.035, a))
		if not bool(tr.opts.get("exiting", false)):
			title(ci, tr, k, ci.hub.g)
