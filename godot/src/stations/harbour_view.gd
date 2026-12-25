extends RefCounted
## The harbour round your home base as you see it from your ship
## (g.harbour.view): a ring of quays on spokes, a tower where its sections
## meet, and your ships moored outside it, nose out. careers/harbour.gd says
## which ship lies where. Nothing of it is solid: you fly over it.
##
## Models: art/voxel/pipeline/harbour.py, in the materials of your base's kit.
##
## A hull's voxels take about 8 MB of graphics memory, so the ships at their
## berths are pictures, taken one at a time (_shoot) and a twentieth of that.
## Only from LIVE zoom on, where a few are in sight and the camera tilts, are
## they drawn from their voxels, let go again once you fly on.

const Voxel := preload("res://src/art/voxel.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const Refit := preload("res://src/core/refit.gd")
const Hull := preload("res://src/stations/base_hull.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const DIR := "res://assets/voxel/"

const QUAY := 240.0                 # a length of quay, world units
const HALF_W := 30.0                # half its width
const SIZES := [24, 32, 40, 48]     # quays round the whole ring; the first that clears the base
const CLEAR := 140.0                # from the base's corner to the ring
## The order the eight sections go up in, by the eighth they start at (0 is
## east, clockwise): from the south spoke out both ways, so the ends meet north.
const BUILD := [2, 1, 3, 0, 4, 7, 5, 6]
const ARMS := {"s": 100.0, "m": 168.0, "l": 252.0, "xl": 352.0}      # how long a berth's arms are
const TRAMS := 2
const TRAM_V := 46.0
const UNDER := Hull.ORDER - 2.0e5   # spokes run in under the base
const DECK := Hull.ORDER - 1.0e5
const SHIPS := Hull.ORDER + 8.5e5   # over the base's roofs, under whoever flies

const LIVE := 1.2                   # zoom from which moored ships are voxels
const KEEP := 6.0                   # s an unseen one keeps them
const SLOTS := [48, 49, 50, 51, 53, 55, 56, 57]     # tints for their paint (voxel.gd set_tint)
const PX := 2.0                     # picture pixels to a world unit
const PIC_ANGLE := 28.0             # the camera's in ordinary play (game.gd play_angle)
const REST := 0.12                  # s between two pictures

var g
var _lay := {}
var _lay_sig := 0
var _dims := {}                     # model -> its size, world units at scale 1
var _pics := {}                     # key -> {tex, rect: about the ship's middle, z}
var _job := {}                      # the picture being taken
var _next := 0.0
var _live := {}                     # model -> when it was last in sight
var _slots := {}                    # tint slot -> "<paint>@<hull>" in it

func _init(game):
	g = game

func model(piece: String) -> String:
	return "vx_hb_%s_%s" % [g.base_hull.kit(), piece]

# ------------------------------------------------------ where things stand

static func radius(n: int) -> float:
	return QUAY * 1.02 / (2.0 * tan(PI / n))

## Everything about the ring, worked out again only when it changes:
##   c, r, n           its middle, radius and how many quays go right round
##   quays, spokes     [{p, a}]
##   knees             where two quays of a section meet
##   towers            the ends of its sections
##   berths            [{p: the quay's middle, o: the way out, a, arms, hull, ship: the middle of the ship}]
##   track             points the tram passes, end to end
func layout() -> Dictionary:
	var pl: Dictionary = g.base_hull.plan()
	var hb = g.harbour
	hb.sync()
	var b: Array = hb.st().berths
	var sig := hash([pl.box, b])
	if sig == _lay_sig:
		return _lay
	_lay_sig = sig
	var box: Rect2 = pl.box
	var n: int = SIZES[-1]
	for k in SIZES:
		if radius(k) > box.size.length() * 0.5 + CLEAR:
			n = k
			break
	var r := radius(n)
	var c := box.get_center()
	var out := {"c": c, "r": r, "n": n, "quays": [], "spokes": [], "knees": [], "towers": [], "berths": [], "track": []}
	_lay = out
	var step := TAU / n
	var per: int = n / hb.SECTIONS
	var corner := r / cos(step * 0.5)
	var ends := {}
	var stand: int = hb.sections()
	for i in range(stand):
		var s: int = BUILD[i]
		ends[s] = true
		ends[(s + 1) % 8] = true
		for q in range(per):
			var t: float = step * (s * per + q + 0.5)
			var o := Vector2.from_angle(t)
			out.quays.append({"p": c + o * r, "a": t - PI * 0.5})
			if q > 0:
				out.knees.append(c + Vector2.from_angle(step * (s * per + q)) * corner)
		for j in range(hb.PER):
			var t: float = step * (s * per + (per - hb.PER) / 2 + j + 0.5)
			var k: int = i * hb.PER + j
			out.berths.append(_berth(c + Vector2.from_angle(t) * r, t, int(b[k]) if k < b.size() else -1))
	for e in ends:
		var o := Vector2.from_angle(e * TAU / 8.0)
		out.towers.append(c + o * corner)
		if e % 2 == 0:
			var d := r - QUAY * 0.5
			while d > -QUAY:                    # in to where it meets the base's body
				out.spokes.append({"p": c + o * d, "a": o.angle()})
				if g.base_hull.ground(c + o * (d - QUAY * 0.4)) >= 0.0:
					break
				d -= QUAY
	# the tram's way, from one end of the arc to the other, on the inner rails
	if stand > 0:
		var from := 0
		if stand < 8:
			while not ends.has(from) or _stands((from + 7) % 8, stand):
				from += 1
		for q in range(stand * per + 1):
			out.track.append(c + Vector2.from_angle(step * (from * per + q)) * (corner - 18.0))
	return out

func _stands(s: int, sections: int) -> bool:
	return BUILD.find(s) < sections

func _berth(p: Vector2, t: float, hull: int) -> Dictionary:
	var o := Vector2.from_angle(t)
	var e := {"p": p, "o": o, "a": t, "hull": hull, "arms": "m", "ship": p + o * 130.0, "size": Vector2(120, 110)}
	if hull < 0:
		return e
	var s: Vector2 = dims(ship_model(hull)) * scale_of(hull)
	e.size = s
	for k in ARMS:
		e.arms = k
		if s.x <= ARMS[k] + 40.0:
			break
	e.ship = p + o * (HALF_W + 12.0 + s.x * 0.5)
	return e

func berth(k: int) -> Dictionary:
	var l: Array = layout().berths
	return l[k] if k >= 0 and k < l.size() else {}

## The moored ship you are beside ({} with none).
func beside(at: Vector2) -> Dictionary:
	var best := {}
	var near := INF
	for e in layout().berths:
		if e.hull < 0 or not g.harbour.lies(e.hull):
			continue
		var d := at.distance_to(e.ship)
		if d < near and d < maxf(e.size.x, e.size.y) * 0.5 + 40.0:
			near = d
			best = {"hull": e.hull, "p": e.ship, "a": e.a}
	return best

## How far it reaches from the hub, ships and all.
func reach() -> float:
	return (layout().c as Vector2).length() + float(_lay.r) + 460.0 if g.harbour.sections() > 0 else 0.0

func scale_of(hull: int) -> float:
	var h: Dictionary = g.db.hull(hull)
	return float(g.flagship.FLIGHT_K.get(str(h.get("cls", "S")), 1.0)) * float(ShipLayout.GROWN.get(str(h.key), {}).get("k", 1.0))

func ship_model(hull: int) -> String:
	return Refit.model_of(g.S, hull, g.db)

## A model's length and width, from its data file alone.
func dims(m: String) -> Vector2:
	if not _dims.has(m):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + m + ".json"))
		_dims[m] = Vector2(float(d.w), float(d.h)) * Voxel.VOXEL * float(d.get("fine", 1.0)) if d is Dictionary else Vector2(100, 80)
	return _dims[m]

# ------------------------------------------------------------- drawing

func draw(v, liv: Color):
	if g.harbour.sections() == 0 or not v.has_sprite(model("quay")):
		return
	var l := layout()
	var see: Callable = g.drawer.visible
	for q in l.spokes:
		if see.call(q.p, 140.0):
			v.put(model("quay"), q.p, q.a, 1.0, liv, -Hull.THICK, UNDER + q.p.y)
	for q in l.quays:
		if see.call(q.p, 140.0):
			v.put(model("quay"), q.p, q.a, 1.03, liv, -Hull.THICK, DECK + q.p.y)
	for p in l.knees:
		if see.call(p, 60.0):
			v.put(model("knee"), p, 0.0, 1.0, liv, -Hull.THICK, DECK + 2.0e4 + p.y)
	for e in l.berths:
		var n: float = ARMS[e.arms]
		if see.call(e.p, n + 160.0):
			for s in [-1, 1]:
				var at: Vector2 = e.p + e.o * (HALF_W - 6.0 + n * 0.5) + e.o.orthogonal() * s * (e.size.y * 0.5 + 20.0)
				v.put(model("arm_%s%s" % [e.arms, "l" if s > 0 else "r"]), at, e.a + PI * 0.5, 1.0, liv, -Hull.THICK, DECK - 2.0e4 + at.y)
	for p in l.towers:
		if see.call(p, 180.0):
			v.put(model("tower"), p, 0.0, 1.0, liv, -Hull.THICK, DECK + 4.0e4 + p.y)
	for i in range(TRAMS):
		var at := _tram(l.track, i)
		if see.call(at[0], 40.0):
			v.put(model("tram"), at[0], at[1], 1.0, liv, 0.0, DECK + 1.0e4 + at[0].y)
	_ships(v, l)

## Where tram i is, and which way it points: up and down the arc, or right
## round once the ring is closed.
func _tram(track: Array, i: int) -> Array:
	var n := track.size() - 1
	var leg: float = track[0].distance_to(track[1])
	var whole := n * leg
	var d := float(g.time) * TRAM_V + whole * i / TRAMS
	d = fposmod(d, whole) if g.harbour.sections() == g.harbour.SECTIONS else pingpong(d, whole)
	var k := clampi(int(d / leg), 0, n - 1)
	return [(track[k] as Vector2).lerp(track[k + 1], d / leg - k), (track[k + 1] - track[k]).angle()]

func _ships(v, l: Dictionary):
	var live: bool = g.zoom >= LIVE
	var now := float(g.time)
	var c: Vector2 = g.S.player
	var want := {}                    # the nearest one without a picture
	var near := INF
	for e in l.berths:
		if e.hull < 0 or not g.harbour.lies(e.hull) or not g.drawer.visible(e.ship, maxf(e.size.x, 120.0) * 0.6 + 40.0):
			continue
		var order: float = SHIPS + e.ship.y
		var key := _key(e)
		if live and _voxels(v, e, now, order):
			continue
		if _pics.has(key):
			var p: Dictionary = _pics[key]
			var r: Rect2 = p.rect
			r.position += e.ship
			v.put_picture(p.tex, r, Rect2(Vector2.ZERO, p.tex.get_size()), order)
		elif c.distance_to(e.ship) < near:
			near = c.distance_to(e.ship)
			want = e
	for m in _live.keys():
		if now - float(_live[m]) > KEEP or now < float(_live[m]):
			_live.erase(m)
			if OS.has_feature("web") and m != ship_model(int(g.S.hull_id)):
				v.sprites.erase(m)
	_step(want)

func _key(e: Dictionary) -> String:
	return "%s|%s|%.3f" % [ship_model(e.hull), Refit.paint_of(g.S, e.hull), e.a]

## Draw a ship from its voxels. False while they load, one ship a frame, or
## when no tint is left for its paint.
var _loaded_at := -1
func _voxels(v, e: Dictionary, now: float, order: float) -> bool:
	var m := ship_model(e.hull)
	if not v.sprites.has(m):
		if _loaded_at == Engine.get_process_frames() or not ResourceLoader.exists(DIR + m + ".png"):
			return false
		_loaded_at = Engine.get_process_frames()
		v.adopt(m, load(DIR + m + ".png"))      # not by put(): the loader would learn to fetch it at every start
	var tint := Color(0, 0, 0, 1)
	var paint := Refit.paint_of(g.S, e.hull)
	var def := Refit.paint_def(paint)
	if not def.is_empty() and not def.has("model"):
		var slot := _slot("%s@%d" % [paint, e.hull], v, e.hull)
		if slot < 0:
			return false
		tint.r = float(slot) / 255.0
	_live[m] = now
	Parts.put_hull(v, m, e.ship, e.a, scale_of(e.hull), v.engines(tint, Voxel.ENGINES_OFF), 0.0, order, Parts.state())
	return true

func _slot(id: String, v, hull: int) -> int:
	for s in _slots:
		if _slots[s] == id:
			return s
	var used := {}
	for e in _lay.berths:
		if e.hull >= 0 and g.drawer.visible(e.ship, 300.0):
			used["%s@%d" % [Refit.paint_of(g.S, e.hull), e.hull]] = true
	for s in SLOTS:
		if not used.has(_slots.get(s, "")):
			_slots[s] = id
			Refit.paint_into(v, s, g.S, hull)
			return s
	return -1

# ------------------------------------------------------------ the pictures

func _step(want: Dictionary):
	if not _job.is_empty():
		if Engine.get_process_frames() - int(_job.at) >= 3:
			_develop()
		return
	if want.is_empty() or g.smoke or float(Time.get_ticks_msec()) / 1000.0 < _next:
		return
	_shoot.call_deferred(want)
	_job = {"at": Engine.get_process_frames()}

## Set a ship up in front of the camera.
func _shoot(e: Dictionary):
	var m := ship_model(e.hull)
	var sc := scale_of(e.hull)
	var s: Vector2 = dims(m) * sc
	var box := Vector2(absf(s.x * cos(e.a)) + absf(s.y * sin(e.a)), absf(s.x * sin(e.a)) + absf(s.y * cos(e.a))) + Vector2(24, 24)
	var tall := minf(s.y, 120.0)                 # what stands up shows higher on the picture
	var rect := Rect2(-box * 0.5 - Vector2(0, tall), box + Vector2(0, tall))
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i((rect.size * PX).ceil())
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var vox = Voxel.new(null)
	vox.view_tan = tan(deg_to_rad(PIC_ANGLE))
	vox.scale = Vector2(PX, PX)
	vox.position = -rect.position * PX
	var tint := Color(0, 0, 0, 1)
	var def := Refit.paint_def(Refit.paint_of(g.S, e.hull))
	if not def.is_empty() and not def.has("model"):
		Refit.coat(vox, Refit.PAINT_SLOT, def, e.hull)
		tint.r = float(Refit.PAINT_SLOT) / 255.0
	vox.draw_fn = func(v):
		Parts.put_hull(v, m, Vector2.ZERO, e.a, sc, v.engines(tint, Voxel.ENGINES_OFF), 0.0, 0.0, Parts.state())
	vp.add_child(vox)
	g.add_child(vp)
	_job = {"at": Engine.get_process_frames(), "vp": vp, "key": _key(e), "rect": rect}

func _develop():
	var vp: SubViewport = _job.get("vp")
	if vp == null:
		return
	var im: Image = vp.get_texture().get_image()
	if im != null and not im.is_empty():
		var used := im.get_used_rect()
		if used.has_area():
			im = im.get_region(used)
			im.fix_alpha_edges()
			_pics[_job.key] = {"tex": ImageTexture.create_from_image(im), "rect": Rect2(_job.rect.position + Vector2(used.position) / PX, Vector2(used.size) / PX)}
	vp.queue_free()
	_job = {}
	_next = float(Time.get_ticks_msec()) / 1000.0 + REST
	var on := {}
	for e in _lay.berths:
		if e.hull >= 0:
			on[_key(e)] = true
	for k in _pics.keys():
		if not on.has(k):
			_pics.erase(k)

## Away from home the pictures go.
func away():
	if not _pics.is_empty() and _job.is_empty():
		_pics.clear()

## Warning lights on the towers.
func draw_fx(vw):
	if g.harbour.sections() == 0:
		return
	var n := 0
	for p in layout().towers:
		n += 5
		if g.drawer.visible(p, 200.0):
			g.exchange._blink(vw, model("tower"), p, 0.0, 1.0, -Hull.THICK, n)
