extends RefCounted
## Landing sites you can see and fly to. Reached as g.landing.beacons.
##
## Every site has a fixed spot on the face of its globe. The globe lies deep
## below the plane you fly in and drifts with the camera (planet_view.gd), so
## each site also has one point in the flight plane where your ship is
## exactly over that spot, at any zoom: spot(). A shaft of light joins the
## two: it leans while you are far off and stands straight under you when you
## are there. Its ring is the landing zone (landing.gd R).
##
## The spots are also what the Landing map draws (site_map.gd), so a site is
## in the same place on both.

const SpaceP := preload("res://src/galaxy/planet_view.gd")
const Style := preload("res://src/ui/ui_style.gd")
const FACE := 0.62           # planet sites stay inside this share of the disc's radius
const MOON_FACE := 0.6
const GAP := 0.26            # sites on a planet are at least this far apart (disc radii)
const DRY_R := 0.045         # a site wants this much dry ground round it (disc radii)
const GRID := 121            # the land map of a planet's face: GRID x GRID points ...
const GRID_R := 0.7          # ... out to this far from the disc's centre
const PORT_Y := 0.46         # ports sit low on the disc, on the station's side
const R := 300.0             # flight-plane radius of a planet site's zone
const NAME_R := 5200.0       # sites nearer than this show their names
const MISSION := Color("#ff6bd6")   # mission_marks.gd MISSION
const COLS := {"city": Color("#ffe08a"), "lz": Color("#8fffc0"), "outpost": Color("#7fd3ff"), "claim": Color("#8fe07a"),
	"camp": Color("#ff7a7a"), "bunker": Color("#ff9a6a"), "crash": Color("#c9d6e4"), "ore": Color("#6fe6e0"), "cave": Color("#c79bff")}

var g
var _spots := {}             # body key -> {site key: disc offset}
var _src = null              # the site list those came from
var _dry := {}               # planet body key -> PackedByteArray land map (1 = dry)
var _hd = null               # the planet look we listen to (planet_hd.gd)

func _init(game):
	g = game

# ------------------------------------------------------------- the spots

## Where the sites of a body sit on its disc, in disc radii from the centre
## (+y down the screen): {site key: Vector2}. Seeded by site, placed in list
## order, so a new claim never moves an older site. On a planet whose land is
## known (_read_land) a site that fell in the sea moves to the nearest shore.
func on_disc(body_key: String) -> Dictionary:
	var all: Array = g.landing.sites()
	if not is_same(_src, all):
		_src = all
		_spots = {}
	if _spots.has(body_key):
		return _spots[body_key]
	var moon: bool = not g.landing.moon(body_key).is_empty()
	var out := {}
	for s in _homes_last(g.landing.sites_on(body_key)):
		var rng := RandomNumberGenerator.new()
		rng.seed = int(s.get("seed", 1)) * 7 + 3
		var best := Vector2.ZERO
		var room := -1.0
		for k in 40:
			var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (MOON_FACE if moon else FACE)
			if k < 6 and not moon and g.landing.is_port(s):
				at = Vector2(rng.randf_range(-0.14, 0.14), PORT_Y)
			var near := INF
			for o in out.values():
				near = minf(near, at.distance_to(o))
			if near > room:
				room = near
				best = at
			if near >= (0.6 if moon else GAP):
				break
		out[str(s.key)] = ashore(best, out.values(), _dry[body_key]) if _dry.has(body_key) else best
	_spots[body_key] = out
	return out

## Each site keeps clear of those before it, so a boss's home (haunts.gd) goes
## after the towns and camps: none of them moves for it.
static func _homes_last(all: Array) -> Array:
	return all.filter(func(s): return not s.has("home")) + all.filter(func(s): return s.has("home"))

## The nearest dry spot to `at` that keeps clear of the sites in `taken`; on
## a world of small islands a smaller one, or one closer to a neighbour.
static func ashore(at: Vector2, taken: Array, land: PackedByteArray) -> Vector2:
	for want in [[DRY_R, GAP], [DRY_R * 0.5, GAP], [DRY_R * 0.5, GAP * 0.75], [0.0, GAP * 0.75]]:
		for ring in 62:
			var d := ring * 0.02
			var n := maxi(1, int(TAU * d / 0.03))
			for i in n:
				var q := at + Vector2.from_angle(TAU * i / n) * d
				if q.length() > FACE or not _dry_at(q, float(want[0]), land):
					continue
				if taken.all(func(o): return q.distance_to(o) >= minf(float(want[1]), at.distance_to(o))):
					return q
	return at                          # no land at all: a platform at sea

static func _dry_at(q: Vector2, r: float, land: PackedByteArray) -> bool:
	for i in 9:
		var p := q + (Vector2.from_angle(TAU * i / 8.0) * r if i > 0 else Vector2.ZERO)
		var c := ((p / GRID_R * 0.5 + Vector2(0.5, 0.5)) * (GRID - 1)).round()
		if land[clampi(int(c.y), 0, GRID - 1) * GRID + clampi(int(c.x), 0, GRID - 1)] == 0:
			return false
	return true

## Listens for the globe's look, which is drawn on the GPU a moment after you
## arrive (never in a headless run: sites then keep their first spots).
func _watch_globe():
	if _hd != null or g.planet_view == null:
		return
	_hd = g.planet_view.hd
	_hd.baked.connect(_read_land)
	if not _hd.textures.is_empty() and float(_hd.material.get_shader_parameter("ready")) >= 1.0:
		_read_land()

## The look of the planet below you, for the Landing map's globe (body 0.86);
## null for a moon or before it is drawn.
func look_of(body_key: String) -> ShaderMaterial:
	if _hd == null or not _dry.has(body_key) or g.landing.body_wi(body_key) != int(g.planet_view.planet_i):
		return null
	if float(_hd.material.get_shader_parameter("ready")) < 1.0:
		return null
	var m: ShaderMaterial = _hd.material.duplicate()
	m.set_shader_parameter("tilt", g.planet_view.look_tilt(0.0))
	m.set_shader_parameter("face_k", SpaceP.FACE_K)
	m.set_shader_parameter("body", 0.86)
	return m

## Notes which parts of the planet's face are dry, and moves its sites there.
func _read_land():
	var wi := int(g.planet_view.planet_i)
	var bk := ""
	for b in g.landing.bodies(wi):
		if b.kind != "moon":
			bk = str(b.key)
	if bk == "" or _dry.has(bk):
		return
	var look: Dictionary = _hd.describe(g.db.planets[wi])
	if float(look.turning) > 0.0:
		return                         # a gas giant turns, and has no ground
	var img: Image = _hd.textures[2].get_image()
	if img == null or img.is_empty():
		return
	var to := aim() if g.waypoint != null and wi == int(g.S.current) else ""
	_dry[bk] = land_map(img, look.pose * Basis(Vector3.RIGHT, -g.planet_view.look_tilt(0.0)), int(_hd.face), int(_hd.GUTTER))
	_spots.erase(bk)
	if to != "" and str(g.landing.site(to).get("body", "")) == bk:
		g.waypoint = spot(to)

## The land map of the face you see: terrain height is the alpha of the
## planet's third atlas, 0 on open water, lava and acid (planet_hd.gdshader).
## `pose` turns view directions into planet directions.
static func land_map(img: Image, pose: Basis, face: int, gutter: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(GRID * GRID)
	for y in GRID:
		for x in GRID:
			var v := (Vector2(x, y) / (GRID - 1) * 2.0 - Vector2.ONE) * GRID_R
			var d: Vector3 = pose * out_of(v)
			var c := cube_uv(d)
			var cs := face + gutter * 2
			var px := int(c.z) % 3 * cs + gutter + clampi(int((c.x * 0.5 + 0.5) * face), 0, face - 1)
			var py := int(c.z) / 3 * cs + gutter + clampi(int((c.y * 0.5 + 0.5) * face), 0, face - 1)
			out[y * GRID + x] = 1 if img.get_pixel(px, py).a > 0.01 else 0
	return out

## Same as cube_uv in planet_noise.gdshaderinc: (u, v, cube face).
static func cube_uv(d: Vector3) -> Vector3:
	var a := d.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector3(-d.z / a.x, -d.y / a.x, 0.0) if d.x > 0.0 else Vector3(d.z / a.x, -d.y / a.x, 1.0)
	if a.y >= a.z:
		return Vector3(d.x / a.y, d.z / a.y, 2.0) if d.y > 0.0 else Vector3(d.x / a.y, -d.z / a.y, 3.0)
	return Vector3(d.x / a.z, -d.y / a.z, 4.0) if d.z > 0.0 else Vector3(-d.x / a.z, -d.y / a.z, 5.0)

## The point in the flight plane that is right over a site.
func spot(key: String, wi := -1) -> Vector2:
	var s: Dictionary = g.landing.site(key)
	var bk := str(s.get("body", ""))
	if wi < 0:
		wi = int(g.S.current)
	var off: Vector2 = on_disc(bk).get(key, Vector2.ZERO)
	var m: Dictionary = g.landing.moon(bk)
	if not m.is_empty():
		return (g.landing.moon_pos(m, wi) + off * g.landing.moon_radius(m)).round()
	var rg: Dictionary = g.rocks.ring(wi)
	var deep := 1.0 - SpaceP.PARALLAX * (0.5 if g.settings.get("motion", false) else 1.0)
	var r: float = float(rg.r) * SpaceP.SIZE / deep
	return (Vector2(rg.c) + Vector2(off.x, off.y / (SpaceP.PLAY_SY if g.voxel else 1.0)) * r).round()

## Where the site's spot on the globe is drawn right now.
func foot(key: String) -> Vector2:
	var bk := str(g.landing.site(key).get("body", ""))
	var pv = g.planet_view
	if pv == null or not g.landing.moon(bk).is_empty():
		return spot(key)
	var off: Vector2 = on_disc(bk).get(key, Vector2.ZERO)
	# the ground rolls as the view tilts from play into orbit
	var up: Vector3 = Basis(Vector3.RIGHT, pv.look_tilt() - pv.look_tilt(0.0)) * out_of(off)
	off = Vector2(up.x, up.y) / pv.face_k()
	return pv.centre() + Vector2(off.x, off.y / g.tilt_sy()) * float(pv.radius)

## The view direction (x right, y down, z toward you) of a disc offset, on the
## globe as it is drawn in flight (planet_view.gd FACE_K).
static func out_of(off: Vector2) -> Vector3:
	off *= SpaceP.FACE_K
	return Vector3(off.x, off.y, sqrt(maxf(0.0, 1.0 - off.length_squared())))

func known(s: Dictionary) -> bool:
	return g.get("explore") == null or g.explore.cave_known(s)

## The site whose zone you are in ("" for none). A moon is one zone: the
## nearest of its sites.
func here() -> String:
	var L = g.landing
	var p: Vector2 = g.S.player
	var best := ""
	var bd := INF
	for b in L.bodies(int(g.S.current)):
		var moon: bool = b.kind == "moon"
		if moon and p.distance_to(L.corridor(b.key)) >= L.corridor_r(b.key):
			continue
		for s in L.sites_on(b.key):
			if not known(s):
				continue
			var d := p.distance_to(spot(str(s.key)))
			if d < bd and (moon or d < R):
				bd = d
				best = str(s.key)
	return best

## Site keys with a contract to do there, tracked one first.
func jobs() -> Array:
	var out: Array = []
	if g.get("marks") == null:
		return out
	var tk: String = g.marks.tracked_key()
	for t in g.marks.targets():
		if str(t.get("site", "")) != "":
			if str(t.key) == tk:
				out.push_front(str(t.site))
			else:
				out.append(str(t.site))
	return out

## The site you are heading for: the one the waypoint stands on, or with no
## waypoint set the one you picked on the map.
func aim() -> String:
	if g.waypoint == null:
		var tgt := str(g.landing.st().target)
		return tgt if g.landing.body_wi(str(g.landing.site(tgt).get("body", ""))) == int(g.S.current) else ""
	else:
		for b in g.landing.bodies(int(g.S.current)):
			for s in g.landing.sites_on(b.key):
				if spot(str(s.key)).distance_to(g.waypoint) < 2.0:
					return str(s.key)
	return ""

# ---------------------------------------------------------------- flying

const CAM_FAR := 6000.0      # the camera helps from this far out
const CAM_WIDE := 0.24       # and opens no wider than this
var cam_was := -1.0          # your own zoom, given back on arrival
var cam_set := -1.0

## Where a site's mark is drawn: over its spot in play, and down on the globe
## itself as the view tilts into orbit.
func mark(key: String) -> Vector2:
	return spot(key).lerp(foot(key), clampf(g.tilt * 1.6, 0.0, 1.0))

## Where to draw a point you are heading for: a site's spot is drawn at its mark.
func shown(p: Vector2) -> Vector2:
	if g.tilt < TILTED or g.S.is_empty() or g.landing.landed():
		return p
	for b in g.landing.bodies(int(g.S.current)):
		for s in g.landing.sites_on(b.key):
			if spot(str(s.key)).distance_to(p) < 2.0:
				return mark(str(s.key))
	return p

const TILTED := 0.02         # past this the marks leave their spots for the globe
const PICK_PX := 30.0        # a click this close to a mark on screen means it
var plates := {}             # site key -> its name plate, in screen pixels from the world's origin

## The site you clicked on the flight view ("" for none): its name plate, or
## else the nearest mark within a finger's width of the click. `p` is in the
## flight plane; `seen` false for clicks on a map, which shows spots, not marks.
func picked(p: Vector2, seen := true) -> String:
	if g.S.is_empty() or g.landing.landed():
		return ""
	var px := Vector2(g.zoom, g.zoom * g.tilt_sy())
	var tilted: bool = seen and g.tilt >= TILTED
	var best := ""
	var bd := INF
	for b in g.landing.bodies(int(g.S.current)):
		var r: float = 110.0 if b.kind == "moon" else R
		for s in g.landing.sites_on(b.key):
			var k := str(s.key)
			if not known(s):
				continue
			if seen and plates.has(k) and (plates[k] as Rect2).has_point(p * px):
				return k
			# the spots are invisible from orbit, so only what is drawn counts
			var d: float
			if tilted:
				d = ((p - mark(k)) * px).length()
				if d >= PICK_PX:
					continue
			else:
				d = minf(p.distance_to(spot(k)), p.distance_to(foot(k)))
				if d >= r:
					continue
			if d < bd:
				bd = d
				best = k
	return best

## A click near a site means the site: the waypoint snaps to it.
func snap(p: Vector2, seen := false) -> Vector2:
	var k := picked(p, seen)
	return spot(k) if k != "" else p

## While the autopilot flies you to a site the view opens to hold both you
## and it, and closes in as you arrive. Zooming yourself takes it over.
func camera():
	var to := aim() if g.ship.autopilot and not g.landing.landed() else ""
	var d: float = (g.S.player as Vector2).distance_to(spot(to)) if to != "" else INF
	if d > CAM_FAR:
		if cam_was > 0.0 and is_equal_approx(g.zoom_target, cam_set):
			g.zoom_target = cam_was
			g.cam_ease = maxf(g.cam_ease, 1.2)
		cam_was = -1.0
		return
	if cam_was < 0.0:
		cam_was = g.zoom_target
		cam_set = cam_was
	elif not is_equal_approx(g.zoom_target, cam_set):
		return                         # your zoom now, until the next trip
	cam_set = clampf(250.0 / maxf(d, 1.0), minf(CAM_WIDE, cam_was), cam_was)
	g.zoom_target = cam_set
	g.cam_ease = maxf(g.cam_ease, 0.1)

## A trip you asked for ends on the ground: once the autopilot has brought
## you over the site, a short countdown lands you. Steering, a fight or a
## locked site leaves you there with the prompt instead.
const LAND_T := 3.0
var bound := ""              # the site the autopilot is flying to
var land_t := -1.0           # seconds left, -1 = no countdown

func step(dt: float):
	_watch_globe()
	camera()
	if g.paused or (g.ui != null and g.ui.blocking()):
		return
	if g.landing.landed() or g.landing.busy():
		bound = ""
		land_t = -1.0
		return
	if g.ship.autopilot:
		bound = aim() if g.waypoint != null else ""
		land_t = -1.0
		return
	if bound == "":
		return
	# the autopilot has let go: there, or stopped on the way
	if land_t < 0.0:
		if g.waypoint != null or here() != bound or (g.S.player as Vector2).distance_to(spot(bound)) > 120.0 or _busy():
			bound = ""
			return
		land_t = LAND_T
		g.audio.play("tick", Vector2.ZERO)
	if _busy() or g.controls.move_vector().length() > 0.1:
		bound = ""
		land_t = -1.0
		return
	land_t -= dt
	if land_t <= 0.0:
		var k := bound
		bound = ""
		land_t = -1.0
		g.landing.begin(k)

## Something that should stop the countdown: a lock, a fight, another prompt.
func _busy() -> bool:
	return g.landing.lock(bound) != "" or g.ship.cruise_block(Vector2.ZERO) == "hostiles near" or str(g.interact.current().get("kind", "")) != "land"

# --------------------------------------------------------------- drawing

## The lights, on voxel_world.gd's additive fx layer.
func draw_fx(fx: Node2D):
	for it in _shown():
		_beacon(fx, it[2], int(it[0]), float(it[1]), it[3], maxf(g.zoom, 0.02), it[4])

## The names, over everything else in the world (normal blending: they have
## to read over cloud).
func draw_names(ci: Node2D):
	var used: Array = []
	plates = {}
	for it in _shown():
		_name(ci, it[2], int(it[0]) < 3, it[4], float(it[1]), it[3], maxf(g.zoom, 0.02), used)

## [[priority, distance, site, on a moon, has a contract]], most wanted first.
func _shown() -> Array:
	var L = g.landing
	if L.landed() or g.title_up():
		return []
	var job := jobs()
	var to := aim()
	var at := here()
	var list: Array = []
	for b in L.bodies(int(g.S.current)):
		for s in L.sites_on(b.key):
			if known(s):
				var k := str(s.key)
				var pri := 0 if k == at else (1 if k == to else (2 if k in job else 3))
				list.append([pri, (g.S.player as Vector2).distance_to(spot(k)), s, b.kind == "moon", k in job])
	list.sort_custom(func(a, c): return a[0] < c[0] or (a[0] == c[0] and a[1] < c[1]))
	return list

func _beacon(fx: Node2D, s: Dictionary, pri: int, d: float, moon: bool, z: float, job: bool):
	var key := str(s.key)
	var top := mark(key)      # from orbit the globe is a globe again: it sits on it
	var base := foot(key)
	if not g.drawer.visible(top, 500.0) and not g.drawer.visible(base, 500.0):
		return
	var col: Color = MISSION if job else COLS.get(str(s.kind), Color("#7fd3ff"))
	var hot := pri < 3
	var t := float(g.time)
	var px := 1.0 / z                       # one screen pixel
	var r: float = 110.0 if moon else R
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var a := 0.95 if hot else 0.5
	var near := clampf(1.0 - (d - r) / 2600.0, 0.0, 1.0)
	# the mark on the ground: a soft pool of light
	var gr: float = maxf(r * 0.34, 9.0 * px)
	# (up close a planet's site is lit whole instead: ground_places.gd)
	if moon or z < 0.12 or g.planet_view == null or not g.planet_view.places.shows(key):
		_disc(fx, base, gr, Color(col, 0.55 * a), Color(col, 0.0))
		_disc(fx, base, gr * 0.3, Color(col.lerp(Color.WHITE, 0.6), 0.9 * a), Color(col, 0.0))
	if z > 0.09:
		if not moon:
			_shaft(fx, base, top, gr * 0.42, r * 0.8, Color(col, (0.2 if hot else 0.09) + 0.1 * near), t)
		# the landing zone at your height: it turns, and closes up as you arrive
		var n := 24
		var rr := r * (1.0 + 0.25 * (1.0 - near))
		for i in n:
			if i % 3 == 2:
				continue
			var a0 := TAU * i / n + t * 0.18
			fx.draw_arc(top, rr, a0, a0 + TAU / n, 4, Color(col, (0.35 + 0.35 * near + 0.2 * pulse * float(hot)) * a), 3.0 * px if hot else 2.0 * px)
		if pri == 0:
			fx.draw_arc(top, rr * (0.55 + 0.4 * (1.0 - fposmod(t * 0.7, 1.0))), 0, TAU, 48, Color(col, 0.5 * fposmod(t * 0.7, 1.0)), 2.0 * px)

## Name plate, one size on screen at any zoom.
func _name(fx: Node2D, s: Dictionary, hot: bool, job: bool, d: float, moon: bool, z: float, used: Array):
	var r: float = 110.0 if moon else R
	var px := 1.0 / z
	var top := mark(str(s.key))
	if not g.drawer.visible(top, 500.0):
		return
	var col: Color = MISSION if job else COLS.get(str(s.kind), Color("#7fd3ff"))
	var f: Font = g.ui.ui_bold if g.ui != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var big := 15 if hot else 12
	var nm := str(s.get("name", "")).to_upper()
	var sub: String = str(g.landing.KIND_NAMES.get(str(s.kind), "Landing site"))
	if job:
		sub = "CONTRACT  ·  " + sub
	sub += "  ·  " + ("%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d))
	var why: String = g.landing.size_lock(s)
	if why != "":
		sub = "Too small for your ship"
		col = Color(0.6, 0.66, 0.72)
	var sy: float = g.tilt_sy()
	var w := maxf(f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x, f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x) + 34.0
	# above the ring (on the globe itself from far out), stepping clear of others
	var scr := Vector2(top.x * z, top.y * z * sy) + Vector2(-w * 0.5, -(r * z * sy if z > 0.09 else 8.0) - 46.0)
	if hot and d > r and z > 0.09:
		scr = Vector2(top.x * z + r * z * 1.25 + 12.0, top.y * z * sy - 17.0)     # beside it: above can be under the HUD
	var rc := Rect2(scr, Vector2(w, 34))
	for _k in 5:
		var hit := false
		for u in used:
			if (u as Rect2).intersects(rc):
				rc.position.y = (u as Rect2).position.y - 37.0
				hit = true
		if not hit:
			break
	used.append(rc)
	plates[str(s.key)] = rc
	fx.draw_set_transform(Vector2(rc.position.x / z, rc.position.y / (z * sy)), 0.0, Vector2(px, px / sy))
	var a := 1.0 if hot else 0.75
	fx.draw_rect(Rect2(0, 0, w, 34), Color(0.02, 0.035, 0.06, 0.78))
	fx.draw_rect(Rect2(0, 0, 3, 34), Color(col, a))
	_icon(fx, Vector2(17, 17), str(s.kind), Color(col, a))
	fx.draw_string(f, Vector2(32, 16), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(col.lerp(Color.WHITE, 0.55), a))
	fx.draw_string(f, Vector2(32, 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(col, a * 0.9))
	fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Same shapes as the Landing map's markers.
static func _icon(ci: CanvasItem, p: Vector2, kind: String, col: Color):
	var z := 7.0
	match kind:
		"city", "lz":
			ci.draw_rect(Rect2(p - Vector2(z, z) * 0.8, Vector2(z, z) * 1.6), col)
		"outpost", "claim":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -z), p + Vector2(z, 0), p + Vector2(0, z), p + Vector2(-z, 0)]), col)
		"camp", "bunker":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -z), p + Vector2(z, z * 0.8), p + Vector2(-z, z * 0.8)]), col)
		"crash":
			ci.draw_line(p - Vector2(z, z) * 0.8, p + Vector2(z, z) * 0.8, col, 3.0)
			ci.draw_line(p + Vector2(-z, z) * 0.8, p + Vector2(z, -z) * 0.8, col, 3.0)
		_:
			ci.draw_circle(p, z * 0.8, col)

## A disc fading from its middle to its edge.
static func _disc(ci: CanvasItem, c: Vector2, r: float, mid: Color, edge: Color):
	var n := 28
	for i in n:
		ci.draw_primitive(PackedVector2Array([c, c + Vector2.from_angle(TAU * i / n) * r, c + Vector2.from_angle(TAU * (i + 1) / n) * r]),
			PackedColorArray([mid, edge, edge]), PackedVector2Array())

## The light from the ground to your height: brightest at the foot and along
## its middle, with voxel motes riding up it.
func _shaft(ci: CanvasItem, a: Vector2, b: Vector2, ra: float, rb: float, col: Color, t: float):
	var along := b - a
	if along.length() < 6.0:
		return
	var n := along.normalized().orthogonal()
	var off := Color(col, 0.0)
	var tip := Color(col, col.a * 0.25)
	for side in [-1.0, 1.0]:
		ci.draw_polygon(PackedVector2Array([a, b, b + n * rb * side, a + n * ra * side]), PackedColorArray([Color(col, minf(1.0, col.a * 2.2)), tip, off, off]))
	for i in 14:
		var k := fposmod(float(i) * 0.618 + t * 0.12, 1.0)
		var w := lerpf(ra, rb, k) * 0.7 * sin(float(i) * 2.4 + t * 0.4)
		var s := lerpf(7.0, 16.0, k)
		var p := a + along * k + n * w
		ci.draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(col.lerp(Color.WHITE, 0.4), col.a * 3.0 * sin(k * PI)))
