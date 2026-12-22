extends Control
## Organic faction territory on the galaxy map (galaxy redesign 2.2).
##
## Every known system pours influence into a field for whoever holds it
## (g.galaxy.owner), weighted by capital and garrison strength. A system
## nobody holds still lends its atlas territory a weaker claim, so the
## starting region reads as Concord space. The fields are sampled on a coarse
## grid over the map's backdrop rect and packed into one RGBA texture: red,
## green and blue are the three factions (factions.gd DEFS order), alpha is
## you. A shader contours it into soft glowing blobs with a bright edge, and
## stripes where two factions' fields overlap (disputed space).
##
## The bake runs only when its key (owner, knowledge and garrison band of
## every system) changes, and takes a few ms (tests_galaxy test_borders).
## galaxy_map.gd adds this as a child drawn behind the map's lanes and stars,
## and draws the big faction names from `names` itself.

## Grid over galaxy_map.NEB_RECT (galaxy units): 0.025 units a cell.
const RECT := Rect2(-1.3, -0.85, 2.6, 1.7)
const GW := 104
const GH := 68
## Influence falloff radius (galaxy units) and the contour level.
const RADIUS := 0.175
const THRESHOLD := 0.5
## Fields are stored as f / FMAX in 8 bits.
const FMAX := 3.0
## A system held by nobody (or by you) still lends its atlas territory this
## much of a full claim.
const CLAIM := 0.7
const C_YOU := Color("#dff2fa")
## Rim colours; a faction without an entry uses its "glow" colour.
const TINT := {"concord": Color("#36d6ff"), "rust": Color("#b4e83c"), "vharr": Color("#ff3346")}
## Big map names; a faction without an entry uses its full name.
const MAP_NAME := {"concord": "CONCORD"}

var g
var tex: ImageTexture
var key := ""
var bake_ms := 0.0
var bakes := 0
var fade := 1.0
## [faction key, candidate centres (galaxy units), lines of the name] per
## faction that holds any territory.
var names: Array = []
var mask := PackedByteArray()
var factions: Array = []
var map_rect := Rect2()
var mat: ShaderMaterial

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for d in g.factions.DEFS:
		factions.append(str(d.key))
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	for i in range(3):
		var col := Color(0.6, 0.6, 0.6)
		if i < factions.size():
			col = tint(factions[i])
		mat.set_shader_parameter("c%d" % i, col)
	mat.set_shader_parameter("c3", C_YOU)
	mat.set_shader_parameter("thr", THRESHOLD)
	mat.set_shader_parameter("fmax", FMAX)
	material = mat

func tint(f: String) -> Color:
	if TINT.has(f):
		return TINT[f]
	return g.factions.def(f).get("glow", g.factions.color(f))

func map_name(f: String) -> String:
	return str(MAP_NAME.get(f, str(g.factions.def(f).get("name", f)).to_upper()))

## Influence weight of a system for its holder: capitals reach further, and a
## well garrisoned system pushes its border out (galaxy_sim.gd strength).
func weight(si: int) -> float:
	var sy: Dictionary = g.db.systems[si]
	var w := 1.5 if bool(sy.capital) else 1.0
	var cap: float = g.gsim.garrison_cap(si) if g.get("gsim") != null else 0.0
	if cap > 0.0:
		var r := clampf(float(g.galaxy.state().strength.get(str(si), 0.0)) / cap, 0.0, 1.5)
		w *= 0.8 + 0.3 * snappedf(r, 0.25)
	return w

## Who pours what into the fields, per system: [[channel, weight], ...].
func sources(si: int) -> Array:
	if g.intel.level(si) < 1:
		return []
	var o: String = g.galaxy.owner(si)
	var out: Array = []
	var w := weight(si)
	var fi := factions.find(o)
	# the home cluster is Concord space but no war front: it pours in only its
	# territory claim, so it never props up the border of a lost neighbour
	if fi >= 0 and fi < 3 and not g.db.is_home(si):
		out.append([fi, w])
		return out
	var terr := str(g.db.systems[si].get("territory", ""))
	var ti := factions.find(terr)
	if ti >= 0 and ti < 3:
		out.append([ti, w * CLAIM])
	return out

func current_key() -> String:
	var parts := PackedStringArray()
	for si in range(g.db.systems.size()):
		var s := sources(si)
		parts.append(str(s))
	return "%d|%s" % [g.db.systems.size(), "/".join(parts)]

## Rebake if anything that moves a border changed. True when it baked.
func ensure() -> bool:
	var k := current_key()
	if tex != null and k == key:
		return false
	bake()
	key = k
	return true

func bake():
	var t0 := Time.get_ticks_usec()
	var cell := Vector2(RECT.size.x / GW, RECT.size.y / GH)
	var fields := PackedFloat32Array()
	fields.resize(GW * GH * 4)
	var reach := RADIUS * 2.6
	var inv := 1.0 / (RADIUS * RADIUS)
	for si in range(g.db.systems.size()):
		var src := sources(si)
		if src.is_empty():
			continue
		var p: Vector2 = g.db.systems[si].pos
		var x0 := maxi(0, int((p.x - reach - RECT.position.x) / cell.x))
		var x1 := mini(GW - 1, int((p.x + reach - RECT.position.x) / cell.x))
		var y0 := maxi(0, int((p.y - reach - RECT.position.y) / cell.y))
		var y1 := mini(GH - 1, int((p.y + reach - RECT.position.y) / cell.y))
		for y in range(y0, y1 + 1):
			var dy := RECT.position.y + (y + 0.5) * cell.y - p.y
			for x in range(x0, x1 + 1):
				var dx := RECT.position.x + (x + 0.5) * cell.x - p.x
				var k := exp(-(dx * dx + dy * dy) * inv)
				if k < 0.01:
					continue
				for s in src:
					fields[(y * GW + x) * 4 + int(s[0])] += k * float(s[1])
	var bytes := PackedByteArray()
	bytes.resize(GW * GH * 4)
	for i in range(GW * GH * 4):
		bytes[i] = int(clampf(fields[i] / FMAX, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(GW, GH, false, Image.FORMAT_RGBA8, bytes)
	img.resize(GW * 4, GH * 4, Image.INTERPOLATE_CUBIC)
	if tex == null or tex.get_width() != img.get_width():
		tex = ImageTexture.create_from_image(img)
	else:
		tex.update(img)
	place_names(fields, cell)
	bake_ms = (Time.get_ticks_usec() - t0) / 1000.0
	bakes += 1

## Who holds each grid cell (faction index + 1, 0 for nobody), and for each
## faction the cells deep enough inside to centre its name on. galaxy_map.gd
## picks among those in screen space, clear of stars and system names.
func place_names(fields: PackedFloat32Array, cell: Vector2):
	names.clear()
	mask.resize(GW * GH)
	mask.fill(0)
	var cands: Array = []
	for c in range(3):
		cands.append(PackedVector2Array())
	for i in range(GW * GH):
		var best := -1
		var bf := THRESHOLD
		for c in range(3):
			if fields[i * 4 + c] > bf:
				bf = fields[i * 4 + c]
				best = c
		if best < 0:
			continue
		mask[i] = best + 1
		if bf > THRESHOLD + 0.1:
			cands[best].append(RECT.position + Vector2((i % GW + 0.5) * cell.x, (i / GW + 0.5) * cell.y))
	for c in range(mini(3, factions.size())):
		if not cands[c].is_empty():
			names.append([factions[c], cands[c], map_name(factions[c]).split(" ")])

## Faction index holding galaxy point q (-1 for nobody).
func holder(q: Vector2) -> int:
	if mask.is_empty():
		return -1
	var x := int((q.x - RECT.position.x) / RECT.size.x * GW)
	var y := int((q.y - RECT.position.y) / RECT.size.y * GH)
	if x < 0 or y < 0 or x >= GW or y >= GH:
		return -1
	return mask[y * GW + x] - 1

## Draw the baked field over `r` (screen rect of RECT) at opacity `a`.
func show_field(r: Rect2, a: float):
	map_rect = r
	fade = a
	queue_redraw()

func _draw():
	if tex == null or fade <= 0.01:
		return
	mat.set_shader_parameter("fade", fade)
	draw_texture_rect(tex, map_rect, false)

const SHADER := preload("res://shaders/territory.gdshader")
