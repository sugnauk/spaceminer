extends RefCounted
## Landing gear, thrusters and engine burns on any hull, as voxel models.
## Static and visual only: every scene that draws a ship near the ground
## calls these beside its own v.put() of the hull (stations/hangar.gd,
## stations/bay_fly.gd, stations/home_base.gd, planets/pad_fly.gd,
## planets/surface.gd, planets/dropships.gd, planets/descent.gd).
##
##  * draw()   legs that fold out from the flanks and take the weight: the
##             hull sinks onto them over the last sink() of its descent. Each
##             ship maker has its own design (STYLES), and the big classes
##             (HEAVY) stand on six legs instead of four. UNDER designs drop
##             out of the belly instead and stay hidden by the hull;
##  * clamps() the deck's own clamps shutting on the feet;
##  * jets()   hover thrusters under the legs' roots;
##  * burn()   the main engines.
##
## Nothing is needed per ship: spec() finds the flanks and the engine bells
## in the hull's own voxels once and keeps them, so a redrawn hull just works.
## A model can still say where its legs go with a "gear" anchor list
## ([x, y, height], like fit_gun). Models: art/voxel/pipeline/gear_legs.py
## (legs), docking.py (clamps, fire).

const Voxel := preload("res://src/art/voxel.gd")

const LEG_FINE := 0.75           # world units per leg voxel at scale 1
const SHOULDER := Vector2(-18.0, 16.0)      # out from the leg's middle, up (leg voxels)
const FOOT := 20.5
const SINK := 8.0                # leg voxels the hull sinks onto its legs
const DOWN := 7                  # the frame with the leg down and hanging
const LOADED := 11               # with the ship's weight on it
const CLAMP_F := 6
const SPLAY := 0.32              # radians the feet turn out to bow and stern
const ENGINE_MATS := [12, 13, 98, 99, 100, 108, 109, 110, 111, 112, 113]

## A maker's word in content.json `brand` -> its leg design; the lead maker's
## on a joint ship. DEFAULT for a hull of nobody's in particular.
const STYLES := {"optimus": "opt", "wartech": "war", "helix": "hlx", "atlas": "atl", "corvane": "crv", "umbra": "umb",
	"tidewright": "tid", "halcyon": "hal", "security": "sec", "unregistered": "gaf"}
const DEFAULT := "opt"
## Designs that drop out of the belly and stay under the hull: half the foot's
## length along the ship and half its width, in leg voxels. _tuck() finds
## where the hull covers all of it. They have no deck clamps.
const UNDER := {"umb": Vector2(23, 8)}
const LEAN := 9.0                # world units a foot shows past the hull's stern, seen at the camera's angle
const HEAVY := ["L", "XL", "X"]  # size classes on six legs
const SPANS := [Vector2(0.12, 0.27), Vector2(-0.34, -0.16)]      # bow and stern pairs, shares of the length
const SPANS_HEAVY := [Vector2(0.14, 0.27), Vector2(-0.07, 0.03), Vector2(-0.36, -0.24)]     # and a pair amidships

static var specs := {}           # model -> {legs, engines, k, style}
static var hulls := {"vx_rust_frigate": {"style": "gaf", "heavy": false}}  # model -> its design and size

## Who made each hull (content.json HULLS), told once by core/db.gd.
static func learn(table: Array):
	for h in table:
		hulls["vx_ship_" + str(h.key)] = {"style": style_of(str(h.get("brand", ""))), "heavy": str(h.get("cls", "S")) in HEAVY}

static func style_of(brand: String) -> String:
	var lead := brand.to_lower().get_slice(" x ", 0)
	for w in STYLES:
		if lead.contains(w):
			return STYLES[w]
	return DEFAULT

## Where a hull's legs and engines are: legs [x, y, height], engines
## [x, y, height, radius], all in world units at scale 1; k the legs' size;
## style their design.
static func spec(v, model: String) -> Dictionary:
	if specs.has(model):
		return specs[model]
	var made: Dictionary = hulls.get(model, {"style": DEFAULT, "heavy": false})
	var s = v.sprite(model)
	if s == null:
		return {"legs": [], "feet": [], "engines": [], "k": 1.0, "style": made.style}
	var sz: Vector2 = v.size_of(model)
	var u: float = Voxel.VOXEL * float(s.get("fine", 1.0))
	var k := clampf(sz.y / (84.0 * Voxel.VOXEL), 0.45, 0.8)
	var img: Image = s.tex.get_image() if s.get("volume_atlas", false) else null
	if img != null and img.is_compressed():
		img.decompress()
	var legs: Array = []
	for m in s.anchors.get("gear", []):
		legs.append([float(m[0]), float(m[1]), float(m[2]) if m.size() > 2 else 8.0])
	if legs.is_empty():
		for span in SPANS_HEAVY if made.heavy else SPANS:
			for side: float in [-1.0, 1.0]:
				legs.append(_flank(img, s, u, span, side, sz))
	var feet: Array = []         # where each foot of an UNDER design stands
	if UNDER.has(made.style):
		for l in legs:
			feet.append(_tuck(img, s, u, l, UNDER[made.style] * LEG_FINE * k, sz))
	var out := {"legs": legs, "feet": feet, "engines": _bells(img, s, u, sz), "k": k, "style": made.style}
	specs[model] = out
	return out

static func _solid(img: Image, s: Dictionary, x: int, y: int, z: int) -> bool:
	return img.get_pixel(int(s.w) * (z + 1) + x, y).a > 0.5

## The widest low point of the hull along a stretch of its length (shares of
## it, bow positive): where a leg's hinge sits.
static func _flank(img: Image, s: Dictionary, u: float, span: Vector2, side: float, sz: Vector2) -> Array:
	var w := int(s.w)
	var h := int(s.h)
	var best := [sz.x * (span.x + span.y) * 0.5, side * sz.y * 0.36, 9.0]
	if img == null or img.is_empty():
		return best
	var lo := int(3.0 / u)
	var hi := mini(int(s.depth) - 1, int(20.0 / u))
	var reach := -1.0
	var step := maxi(1, int(3.0 / u))
	for x in range(int(w * (0.5 + span.x)), int(w * (0.5 + span.y)), step):
		var found := false
		for j in range(h / 2):
			var y := h - 1 - j if side > 0.0 else j
			for z in range(lo, hi, maxi(1, int(1.5 / u))):
				# plating, not an aerial: the next voxel in is solid too
				if _solid(img, s, x, y, z) and _solid(img, s, x, y - int(side) * 2, z):
					var r := (h * 0.5 - j) * u
					if r > reach:
						reach = r
						best = [(x + 0.5 - w * 0.5) * u, side * r, z * u]
					found = true
					break
			if found:
				break
	return best

## The place nearest a leg's hinge where the hull hides a whole foot (half its
## size: foot) from above; well inboard when no place does.
static func _tuck(img: Image, s: Dictionary, u: float, leg: Array, foot: Vector2, sz: Vector2) -> Vector2:
	var side := signf(float(leg[1]))
	var best := Vector2(float(leg[0]) * 0.8, float(leg[1]) * 0.4)
	if img == null or img.is_empty():
		return best
	var near := INF
	for i in range(-8, 9):
		var x := float(leg[0]) + sz.x * 0.02 * i
		for j in range(2, 17):
			var y := side * sz.y * 0.03 * j
			var d := absf(x - float(leg[0])) * 1.5 + absf(y - float(leg[1]))
			if absf(y) <= foot.y or absf(y) > absf(float(leg[1])) or d >= near:
				continue
			var hid := true
			for q: Vector2 in [Vector2(foot.x, 0), Vector2(foot.x * 0.4, foot.y), Vector2(foot.x * 0.4, -foot.y),
					Vector2(-foot.x * 0.6, foot.y), Vector2(-foot.x * 0.6, -foot.y), Vector2(-foot.x - LEAN, 0)]:
				if not _covered(img, s, u, Vector2(x, y) + q):
					hid = false
					break
			if hid:
				near = d
				best = Vector2(x, y)
	return best

## Whether any of the hull is over a point of the ground under it.
static func _covered(img: Image, s: Dictionary, u: float, p: Vector2) -> bool:
	var x := int(p.x / u + int(s.w) * 0.5)
	var y := int(p.y / u + int(s.h) * 0.5)
	if x < 0 or y < 0 or x >= int(s.w) or y >= int(s.h):
		return false
	for z in range(int(s.depth)):
		if _solid(img, s, x, y, z):
			return true
	return false

## The engine bells: the "engine" anchors, with the height and size of the
## glowing metal behind each.
static func _bells(img: Image, s: Dictionary, u: float, sz: Vector2) -> Array:
	var out: Array = []
	var w := int(s.w)
	var h := int(s.h)
	for a in s.anchors.get("engine", []):
		var e := [float(a[0]), float(a[1]), float(s.depth) * u * 0.35, 5.0]
		if img != null and not img.is_empty():
			var cx := int(e[0] / u + w * 0.5)
			var cy := int(e[1] / u + h * 0.5)
			var far := maxi(3, int(9.0 / u))
			var n := 0
			var zs := 0.0
			var top := 0
			var low := 999
			for x in range(maxi(0, cx - far / 2), mini(w, cx + far)):
				for y in range(maxi(0, cy - 2), mini(h, cy + 3)):
					for z in range(int(s.depth)):
						var c := img.get_pixel(w * (z + 1) + x, y)
						if c.a > 0.5 and int(round(c.r * 255.0)) in ENGINE_MATS:
							n += 1
							zs += z + 0.5
							top = maxi(top, z)
							low = mini(low, z)
			if n > 0:
				e[2] = zs / n * u
				e[3] = clampf((top - low + 1) * u * 0.5, 3.0, 14.0)
		out.append(e)
	return out

## How far a hull at this scale sinks from its feet touching to standing.
static func sink(v, model: String, sc: float) -> float:
	return SINK * LEG_FINE * sc * float(spec(v, model).k)

## Every leg of a hull at pos, turned ang: [middle of its model, its angle,
## its foot, hinge], on the ground plane. clear: a deck laid open inside the
## hull, which the legs step out of (across it only) as far as they reach in.
static func stand(v, model: String, pos: Vector2, ang: float, sc: float, clear := Rect2()) -> Array:
	var sp := spec(v, model)
	var u: float = LEG_FINE * sc * float(sp.k)
	var out: Array = []
	for i in range(sp.legs.size()):
		var l: Array = sp.legs[i]
		var side := signf(float(l[1]))
		if UNDER.has(sp.style):
			var foot: Vector2 = pos + (Vector2(sp.feet[i]) * sc).rotated(ang)
			if not clear.has_point(foot):        # (nothing shows through a deck laid open)
				out.append([foot, ang + side * PI * 0.5, foot, pos + (Vector2(l[0], l[1]) * sc).rotated(ang)])
			continue
		var end := signf(float(l[0])) if absf(float(l[0])) > v.size_of(model).x * 0.1 else 0.0     # a middle leg points straight out
		var a: float = ang + side * PI * 0.5 - side * end * SPLAY
		var root: Vector2 = pos + (Vector2(l[0], l[1]) * sc).rotated(ang)
		var mid := root - Vector2.from_angle(a) * (SHOULDER.x + 5.0) * u
		if clear.has_area():
			var inner := mid + Vector2.from_angle(a) * (SHOULDER.x - 4.0) * u
			var off := Vector2.ZERO
			if clear.has_point(Vector2(clear.get_center().x, inner.y)):
				off.x = minf(0.0, clear.position.x - inner.x) if inner.x < clear.get_center().x else maxf(0.0, clear.end.x - inner.x)
			mid += off
			root += off
		out.append([mid, a, mid + Vector2.from_angle(a) * FOOT * u, root])
	return out

## The legs. k: 0 folded away .. 1 down. up: how high the hull is over where
## it stands when parked; base: the ground there; order: the hull's own.
static func draw(v, model: String, pos: Vector2, ang: float, sc: float, k: float, up: float, base: float, order: float, tint := Color(0, 0, 0, 1), clear := Rect2()):
	var sp := spec(v, model)
	var leg := "vx_gear_%s_%%d" % sp.style
	if k <= 0.02 or not v.has_sprite(leg % 0):
		return
	var sc_l: float = sc * float(sp.k)
	var s := sink(v, model, sc)
	var f := clampi(int(round(k * DOWN)), 0, DOWN)
	var load := 0.0
	if f == DOWN:
		var n := int(round(clampf(1.0 - up / maxf(s, 0.01), 0.0, 1.0) * (LOADED - DOWN)))
		f += n
		load = float(n) / (LOADED - DOWN)
	var lift := base + maxf(0.0, up - s * (1.0 - load))
	if sp.style == "umb":        # the field it floats on
		v.add_light(pos, base + 3.0, v.size_of(model).y * sc * 0.75, Color(0.62, 0.34, 1.0), 0.9 * k * clampf(1.0 - up / 60.0, 0.0, 1.0))
	for l in stand(v, model, pos, ang, sc, clear):
		var out := Vector2.from_angle(float(l[1]))
		if UNDER.has(sp.style):
			v.put(leg % f, l[0], float(l[1]), sc_l, tint, lift, order - 0.5)
			continue
		v.put(leg % f, l[0], float(l[1]), sc_l, tint, lift, order + (0.4 if out.y > 0.5 else -0.4))

## The deck clamps on the feet: k 0 open (flush in the deck) .. 1 shut.
static func clamps(v, model: String, pos: Vector2, ang: float, sc: float, k: float, base: float, order: float, tint := Color(0, 0, 0, 1), clear := Rect2()):
	if not v.has_sprite("vx_gear_clamp_0") or UNDER.has(spec(v, model).style):
		return
	var cs: float = sc * float(spec(v, model).k)
	var f := clampi(int(round(k * (CLAMP_F - 1))), 0, CLAMP_F - 1)
	for l in stand(v, model, pos, ang, sc, clear):
		v.put("vx_gear_clamp_0", l[2], 0.0, cs, tint, base, minf(order - 1.0, float(l[2].y) - 14.0 * cs))
		if f > 0:
			v.put("vx_gear_clamp_%d" % f, l[2], 0.0, cs, tint, base, order + 0.45)

## Hover thrusters at the legs' roots, burning down to the ground. power 0..1.
static func jets(v, model: String, pos: Vector2, ang: float, sc: float, up: float, base: float, order: float, power: float, t: float):
	if power <= 0.05 or not v.has_sprite("vx_fx_hover_0"):
		return
	var sp := spec(v, model)
	var i := 0
	for l in stand(v, model, pos, ang, sc):
		var top := up + float(sp.legs[i][2]) * sc * 0.6
		var full := 34.0 * LEG_FINE
		var js: float = sc * float(sp.k) * 1.1 * (0.6 + 0.4 * power)
		var ground := top <= full * js * 1.05
		if ground:
			js = maxf(top / full, js * 0.4)
		var under := UNDER.has(sp.style)
		var q: Vector2 = l[2] if under else l[3] + (l[0] - l[3]) * 0.12
		var fr := posmod(int(t * 16.0) + i * 2, 6)
		v.put(("vx_fx_hover_%d" if ground else "vx_fx_thrust_%d") % fr, q, i * 1.3, js, Color(0, 0, 0, 1), base + maxf(0.0, top - full * js), order - 0.6 if under or q.y < pos.y else order + 0.3)
		i += 1
	v.add_light(pos, base + 6.0, v.size_of(model).x * sc * 0.75, Color(0.4, 0.68, 1.0), 1.1 * power)

## The main engines burning, power 0..1.5. z: the hull's height.
static func burn(v, model: String, pos: Vector2, ang: float, sc: float, z: float, order: float, power: float, t: float):
	if power <= 0.05 or not v.has_sprite("vx_fx_plume_0"):
		return
	var dir := Vector2.from_angle(ang)
	var i := 0
	for e in spec(v, model).engines:
		var ps: float = float(e[3]) * sc / 5.25 * (0.45 + 0.75 * power) * (1.0 + 0.05 * sin(t * 41.0 + i * 2.0))
		var p: Vector2 = pos + (Vector2(e[0], e[1]) * sc).rotated(ang)
		var mid := p - dir * 41.0 * LEG_FINE * ps
		v.put("vx_fx_plume_%d" % posmod(int(t * 18.0) + i * 2, 6), mid, ang, ps, Color(0, 0, 0, 1),
			z + float(e[2]) * sc - 11.0 * LEG_FINE * ps, order + (0.6 if dir.y < 0.0 else -0.6))
		if i < 3:
			v.add_light(p - dir * 24.0 * ps, z + 10.0, 90.0 * ps, Color(0.42, 0.7, 1.0), 0.8 * minf(1.0, power + 0.2))
		i += 1

## Someone else's ship landing on or leaving a pad: gear and thrusters from
## its height alone.
static func fly_by(v, model: String, pos: Vector2, ang: float, sc: float, up: float, base: float, order: float, live: bool, t: float):
	draw(v, model, pos, ang, sc, 1.0 - smoothstep(90.0, 200.0, up), up, base, order)
	if live:
		jets(v, model, pos, ang, sc, up, base, order, 1.0, t)
