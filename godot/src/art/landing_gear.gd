extends RefCounted
## Landing gear, thrusters and engine burns on any hull, as voxel models.
## Static and visual only: every scene that draws a ship near the ground
## calls these beside its own v.put() of the hull (stations/hangar.gd,
## stations/bay_fly.gd, stations/home_base.gd, planets/pad_fly.gd,
## planets/surface.gd, planets/dropships.gd, planets/descent.gd).
##
##  * draw()   gear that drops out of the belly and takes the weight: the
##             hull sinks onto it over the last sink() of its descent. Each
##             ship maker has its own design (STYLES), and the big classes
##             (HEAVY) stand on six feet instead of four;
##  * jets()   hover thrusters over the feet;
##  * burn()   the main engines.
##
## Nothing is needed per ship: spec() finds its edges and the engine bells
## in the hull's own voxels once and keeps them, so a redrawn hull just works.
## A model can still say where its legs go with a "gear" anchor list
## ([x, y, height], like fit_gun). Models: art/voxel/pipeline/gear_legs.py
## (gear), docking.py (fire).

const Packed := preload("res://src/art/packed_tex.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const Energy := preload("res://src/art/energy.gd")

const LEG_FINE := 0.75           # world units per leg voxel at scale 1
const SINK := 8.0                # leg voxels the hull sinks onto its legs
const DOWN := 7                  # the frame with the leg down and hanging
const LOADED := 11               # with the ship's weight on it
const ENGINE_MATS := [12, 13, 98, 99, 100, 108, 109, 110, 111, 112, 113]

## A maker's word in content.json `brand` -> its leg design; the lead maker's
## on a joint ship. DEFAULT for a hull of nobody's in particular.
const STYLES := {"optimus": "opt", "wartech": "war", "helix": "hlx", "atlas": "atl", "corvane": "crv", "umbra": "umb",
	"tidewright": "tid", "halcyon": "hal", "security": "sec", "unregistered": "gaf", "thessil": "ths", "oruun": "oru"}
const DEFAULT := "opt"
## Every design drops out of the belly: half the foot's length along the ship
## and half its width, in leg voxels. The outer half of most shows past the
## hull's edge, lights and all, where _edge() finds hull enough over the rest;
## a HIDDEN one stands where _tuck() finds the hull covers all of it.
const FEET := {"umb": Vector2(23, 8), "opt": Vector2(17, 9), "war": Vector2(23, 7), "hlx": Vector2(16, 9.5), "atl": Vector2(18, 9),
	"crv": Vector2(22, 8.6), "tid": Vector2(18, 8.4), "hal": Vector2(25, 7.6), "sec": Vector2(19, 9), "gaf": Vector2(17, 9), "ths": Vector2(18, 8.4), "oru": Vector2(25, 7.6)}
const HIDDEN := ["umb"]
const INSET := 1.5               # how far inside the hull's edge the middle of a foot stands (leg voxels)
const OVER := [1.0, 4.0, 7.0, 10.0, 13.0]       # where the hull must cover a foot: in from its edge,
const ALONG := [-11.0, -5.5, 0.0, 5.5, 11.0]    # and along it (leg voxels)
const LEAN := 9.0                # world units a foot shows past the hull's stern, seen at the camera's angle
const HEAVY := ["L", "XL", "X"]  # size classes on six legs
const SPANS := [Vector2(0.12, 0.27), Vector2(-0.34, -0.16)]      # bow and stern pairs, shares of the length
const SPANS_HEAVY := [Vector2(0.14, 0.27), Vector2(-0.07, 0.03), Vector2(-0.36, -0.24)]     # and a pair amidships

static var specs := {}           # model -> {legs, feet, engines, k, style}
static var hulls := {"vx_rust_frigate": {"style": "gaf", "heavy": false}}  # model -> its design and size

## Who made each hull (content.json HULLS), told once by core/db.gd.
static func learn(table: Array):
	for h in table:
		hulls["vx_ship_" + str(h.key)] = {"style": style_of(str(h.get("brand", ""))), "heavy": str(h.get("cls", "S")) in HEAVY}
	for p in preload("res://src/core/refit.gd").PAINTS:      # and the one-off ships made from them
		if p.has("model"):
			hulls[str(p.model)] = hulls.get("vx_ship_" + str(p.hull), {"style": DEFAULT, "heavy": false})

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
	if Parts.has_wings(v, model):          # it stands on what is left when the wings fold
		s = v.sprite(Parts.body_of(v, model))
	var u: float = Voxel.VOXEL * float(s.get("fine", 1.0))
	var k := clampf(sz.y / (84.0 * Voxel.VOXEL), 0.45, 0.8)
	var img: Image = Packed.pixels(s.tex) if s.get("volume_atlas", false) else null
	if img != null and img.is_compressed():
		img.decompress()
	var legs: Array = []
	for m in s.anchors.get("gear", []):
		legs.append([float(m[0]), float(m[1]), float(m[2]) if m.size() > 2 else 8.0])
	var lf := LEG_FINE * k
	var hidden: bool = made.style in HIDDEN
	if legs.is_empty():
		for span in SPANS_HEAVY if made.heavy else SPANS:
			for side: float in [-1.0, 1.0]:
				legs.append(_flank(img, s, u, span, side, sz) if hidden else _edge(img, s, u, span, side, sz, lf))
	var feet: Array = []         # where the middle of each foot stands
	for l in legs:
		feet.append(_tuck(img, s, u, l, FEET[made.style] * lf, sz) if hidden
			else Vector2(float(l[0]), float(l[1]) - signf(float(l[1])) * INSET * lf))
	var out := {"legs": legs, "feet": feet, "engines": _bells(img, s, u, sz, ENGINE_MATS + KithShips.bells(model)), "k": k, "style": made.style}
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

## The outermost edge of the hull along a stretch of its length with enough
## of it above to hide the inner half of a foot (lf: a leg voxel in
## world units), so none hangs off a gun barrel or an aerial. Read from the
## plan of the hull, the atlas's first tile.
static func _edge(img: Image, s: Dictionary, u: float, span: Vector2, side: float, sz: Vector2, lf: float) -> Array:
	var w := int(s.w)
	var h := int(s.h)
	if img == null or img.is_empty():
		return [sz.x * (span.x + span.y) * 0.5, side * sz.y * 0.36, 9.0]
	var best := []
	var most := 0
	var reach := -1.0
	var step := maxi(1, int(2.0 / u))
	for x in range(int(w * (0.5 + span.x)), int(w * (0.5 + span.y)), step):
		for j in range(0, int(h * 0.44), 2):
			var r := (h * 0.5 - j) * u
			if most == OVER.size() * ALONG.size() and r <= reach:
				break            # already as good, further out
			var n := 0
			for i: float in OVER:
				for a: float in ALONG:
					var px := x + int(a * lf / u)
					var py := j + int(i * lf / u)
					if px >= 0 and px < w and py < h and img.get_pixel(px, h - 1 - py if side > 0.0 else py).a > 0.5:
						n += 1
			if n > most or n == most and r > reach:
				most = n
				reach = r
				best = [(x + 0.5 - w * 0.5) * u, side * r, 9.0]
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
static func _bells(img: Image, s: Dictionary, u: float, sz: Vector2, mats: Array) -> Array:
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
						if c.a > 0.5 and int(round(c.r * 255.0)) in mats:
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

## Every foot of a hull at pos, turned ang: [its middle, the angle out from
## the ship, the hull's edge over it], on the ground plane. clear: a deck laid
## open inside the hull; feet that would show through it are left out.
static func stand(v, model: String, pos: Vector2, ang: float, sc: float, clear := Rect2()) -> Array:
	var sp := spec(v, model)
	var out: Array = []
	if clear.has_area():
		clear = clear.grow(float(FEET[sp.style].y) * LEG_FINE * sc * float(sp.k))
	for i in range(sp.legs.size()):
		var l: Array = sp.legs[i]
		var foot: Vector2 = pos + (Vector2(sp.feet[i]) * sc).rotated(ang)
		if not clear.has_point(foot):
			out.append([foot, ang + signf(float(l[1])) * PI * 0.5, pos + (Vector2(l[0], l[1]) * sc).rotated(ang)])
	return out

## The gear. k: 0 folded away .. 1 down. up: how high the hull is over where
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
		v.put(leg % f, l[0], float(l[1]), sc_l, tint, lift, order - 0.5)

## Hover thrusters over the feet, burning down to the ground. power 0..1.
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
		var fr := posmod(int(t * 16.0) + i * 2, 6)
		v.put(("vx_fx_hover_%d" if ground else "vx_fx_thrust_%d") % fr, l[0], i * 1.3, js, Color(0, 0, 0, 1), base + maxf(0.0, top - full * js), order - 0.6)
		i += 1
	v.add_light(pos, base + 6.0, v.size_of(model).x * sc * 0.75, Color(0.4, 0.68, 1.0), 1.1 * power)

## What the main engines burn at while the jets under a hull carry it: straight
## up, straight down or holding a hover. They build up only as it moves off ahead.
const IDLE := 0.12
const LIT := 0.25                # more than this and the bells glow as running

## The engine state (voxel.gd ENGINES_*) of a hull whose main engines burn at power.
static func bells(power: float) -> int:
	return Voxel.ENGINES_RUN if power > LIT else Voxel.ENGINES_IDLE

## The main engines burning, power 0..1.5: a pilot flame at IDLE. z: the hull's height.
static func burn(v, model: String, pos: Vector2, ang: float, sc: float, z: float, order: float, power: float, t: float):
	if power <= 0.05 or not v.has_sprite("vx_fx_plume_0"):
		return
	var dir := Vector2.from_angle(ang)
	var i := 0
	for e in spec(v, model).engines:
		var ps: float = float(e[3]) * sc / 5.25 * (0.18 + 0.88 * power) * (1.0 + 0.05 * sin(t * 41.0 + i * 2.0))
		var p: Vector2 = pos + (Vector2(e[0], e[1]) * sc).rotated(ang)
		var mid := p - dir * 41.0 * LEG_FINE * ps
		var over := order + (0.6 if dir.y < 0.0 else -0.6)
		if KithShips.has(model):              # the blue model can't take their colour
			Energy.exhaust(v, p, ang, 82.0 * LEG_FINE * ps / 27.0, t + i * 0.13, v.energy(KithShips.flame(model, Color.WHITE)), z + float(e[2]) * sc, over)
		else:
			v.put("vx_fx_plume_%d" % posmod(int(t * 18.0) + i * 2, 6), mid, ang, ps, Color(0, 0, 0, 1),
				z + float(e[2]) * sc - 11.0 * LEG_FINE * ps, over)
		if i < 3:
			v.add_light(p - dir * 24.0 * ps, z + 10.0, 90.0 * ps, KithShips.flame(model, Color(0.42, 0.7, 1.0)), 0.8 * minf(1.0, power + 0.2))
		i += 1

## Someone else's ship landing on or leaving a pad: gear and thrusters from
## its height alone.
static func fly_by(v, model: String, pos: Vector2, ang: float, sc: float, up: float, base: float, order: float, live: bool, t: float):
	draw(v, model, pos, ang, sc, 1.0 - smoothstep(90.0, 200.0, up), up, base, order)
	if live:
		jets(v, model, pos, ang, sc, up, base, order, 1.0, t)
