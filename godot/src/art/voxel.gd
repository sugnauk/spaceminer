extends Node2D
## Voxel presentation layer: draws voxel objects from their top-down data maps
## with shaders/voxel.gdshader. Visual only; it reads the simulation state and
## never changes it. Assets come from the Python/Blender pipeline in
## art/voxel (godot/assets/voxel/<name>.png + .json).

const Packed := preload("res://src/art/packed_tex.gd")
const SHADER := preload("res://shaders/voxel.gdshader")
const Wardrobe := preload("res://src/art/wardrobe.gd")
const Cloth := preload("res://src/onfoot/cloth.gd")
const Layers := preload("res://src/art/layers.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const PetCoats := preload("res://src/art/pet_coats.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Adverts := preload("res://src/art/adverts.gd")
const Slant := preload("res://src/art/slant.gd")
const VOXEL := 1.5
const DIR := "res://assets/voxel/"
const MAX_LIGHTS := 12

var g                      # game node (may be null in tools)
var sprites := {}          # name -> {tex, w, h, anchors, parts, ...}
var ads := {}              # adverts painted for this layer (art/adverts.gd)
var ad_strip := {}         # the news ticker's running text
var lights: Array = []     # [Vector2 pos, height, radius, Color, intensity]
var draw_fn: Callable      # set by the owner: draws the frame's voxel objects
var queue: Array = []     # pending draws, sorted far-to-near before drawing
var view_tan := 0.0        # tan(camera angle from straight down)
var up := 0.0              # height of the ground whoever is drawing stands on, for drawings that count from it (onfoot/duel.gd)
var tints_img: Image
var energies := {"n": 0, "slot": {}, "key": {}}     # energy(): colour key -> slot on row 2 of the tints, and back
var tints_tex: ImageTexture
var lots := {}             # tint slot -> {of, model}: a paint that is a one-off ship of its own (refit.gd coat())
var rise: Callable         # optional: ground height at a point, added to every put() (raised platforms)
var on_miss: Callable      # set by the loader: told of every sprite loaded mid-frame
## v0.170 see-through walls (shaders/voxel.gdshader xray_*): 0 = off, up to 1
## where what stands between the camera and xray_p fades out. The scene sets
## both each frame (where something tall hides you); xray_p is in this node's own units.
var xray_k := 0.0
var xray_p := Vector2.ZERO
## Nothing standing above this line is drawn: the floor there has fallen away
## (stations/site_finale.gd). In this node's units.
var gone_y := -INF
## Draw only what stands in front of an upright plane on this ground line (a
## ship halfway through a hangar's shield, drawn again over the shield), and
## nothing further down the screen than front_end. INF: draw everything.
var front_y := INF
var front_end := INF
var front_lift := 0.0       # the lift of its energy draws (flames), which can't carry their own
const LIFT_MAX := 512.0      # shaders/voxel.gdshader: the most lift a front_y layer can tell it
var life = null            # what each model does to the air round it (art/room_life.gd): {known: name -> row, find}
var seen: Array = []       # and those that do something, drawn this frame, for art/air.gd: [row, pos, lift]
var mirrored: Callable     # given each frame's sorted draws, for the water to mirror (art/liquid.gd)

## Engine states for ship models, carried in the draw tint (see engines()).
## Running engines flicker at full glow; parked ships idle on a breathing
## pilot light with the injector ring cooling to an ember; off is cold metal.
const ENGINES_RUN := 0
const ENGINES_IDLE := 1
const ENGINES_OFF := 2

## The tint with the engine state packed in: tint.r carries the livery slot
## (0..63) and the state in its top bits (shaders/voxel.gdshader).
static func engines(tint: Color, state: int) -> Color:
	var li := int(round(tint.r * 255.0)) % 64
	tint.r = float(li + 64 * clampi(state, 0, 3)) / 255.0
	return tint

## v0.191 a tint that slices a model open (shaders/voxel.gdshader): every
## voxel at or above frac of its depth is gone, so a parked hull shows its
## deck (stations/hull_cut.gd). frac 1 (or more) draws it whole.
static func cut(tint: Color, frac: float) -> Color:
	tint.a = clampf(frac, 0.0, 1.0)
	return tint

## A tint that repaints a model's fire in any colour (row 2 of the tints; the
## shader's energy state): soot goes dark, white hot stays white. Anything
## else on the model turns into a hologram of that colour, so a hull put with
## this is a ghost ship. heat (-1..1) shifts the whole ramp cooler or hotter;
## melt (0..1) takes the model apart voxel by voxel. For volume atlases.
func energy(col: Color, heat := 0.0, melt := 0.0) -> Color:
	var ht := clampi(roundi(heat * 8.0), -8, 8)
	var key := ((((col.r8 >> 3) << 10) | ((col.g8 >> 3) << 5) | (col.b8 >> 3)) << 5) | (ht + 8)
	var at = energies.slot.get(key)
	if at == null:
		at = int(energies.n) % 64
		energies.n = int(energies.n) + 1
		energies.slot.erase(energies.key.get(at))     # the oldest makes room
		energies.key[at] = key
		energies.slot[key] = at
		tints_img.set_pixel(at, 2, Color(col.r, col.g, col.b, 0.5 + ht / 16.0))
		tints_tex.update(tints_img)
	return Color((192.0 + int(at)) / 255.0, 0.0, clampf(melt, 0.0, 0.99), 1.0)

## Draw with the tints of another layer (its liveries and energy colours).
func share_tints(from):
	tints_img = from.tints_img
	tints_tex = from.tints_tex
	energies = from.energies
	lots = from.lots
	material.set_shader_parameter("tints", tints_tex)

func _init(game = null):
	g = game
	add_to_group("voxel_layers")
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("palette", load(DIR + "palette.png"))
	material.set_shader_parameter("coats", load(DIR + "coats.png"))
	# row 0: mineral colours and livery main colours; row 1: livery trim
	# (the orange2 stripes; a darker shade of row 0 unless set_tint says);
	# row 2: energy colours, with their heat in alpha (energy());
	# rows 3 and 4: what people wear and their skin (wardrobe.gd)
	tints_img = Image.create(64, 5 + INKS, false, Image.FORMAT_RGBA8)
	tints_img.fill(Color(0.9, 0.6, 0.2))
	for i in range(64):
		tints_img.set_pixel(i, 1, Color(0.9 * 0.74, 0.6 * 0.74, 0.2 * 0.74))
	Wardrobe.fill(tints_img)
	if g != null and g.db != null:
		for i in range(mini(64, g.db.res_count)):
			tints_img.set_pixel(i, 0, Color(g.db.res(i).color))
	material.set_shader_parameter("cloths", Cloth.table())
	material.set_shader_parameter("limbs", Limbs.table())
	material.set_shader_parameter("skins", Bent.table())
	tints_tex = ImageTexture.create_from_image(tints_img)
	material.set_shader_parameter("tints", tints_tex)

## Set tint slot i. For livery slots (48+), trim is the colour on a model's
## orange2 stripes; left out it is a darker shade of c, as it always was.
## An alpha under 1 names the hull the paint is on (refit.gd coat()).
## pattern: how the paint of a hull is laid on (refit.gd PATTERNS; 0 = plain),
## with up to INKS more colours (shaders/ship_pattern.gdshaderinc).
const INKS := 4
func set_tint(i: int, c: Color, trim := Color(0, 0, 0, 0), pattern := 0, inks := []):
	var second := trim if trim.a > 0.0 else Color(c.r * 0.74, c.g * 0.74, c.b * 0.74)
	tints_img.set_pixel(i, 0, c)
	tints_img.set_pixel(i, 1, Color(second, float(255 - pattern) / 255.0))
	for n in range(mini(inks.size(), INKS)):
		tints_img.set_pixel(i, 5 + n, Color(str(inks[n])))
	tints_tex.update(tints_img)
	lots.erase(i)

## The model a hull is drawn by in this tint: its own, or the one-off ship's
## whose colours it wears.
func worn(name: String, tint: Color) -> String:
	if lots.is_empty() or tint.r8 >= 192:
		return name
	var l: Dictionary = lots.get(tint.r8 % 64, {})
	return name if l.is_empty() or not name.begins_with(l.of) else str(l.model) + name.trim_prefix(l.of)

## That tint for it: a one-off ship brings its own colours.
func bare(tint: Color) -> Color:
	if not lots.is_empty() and tint.r8 < 192 and lots.has(tint.r8 % 64):
		tint.r8 -= tint.r8 % 64
	return tint

## Is there such a model? Only looks for its file, so asking about many
## (which ship calls here next?) loads none of them.
func has_sprite(name: String) -> bool:
	var n: String = stands.get(name, name)
	if sprites.has(n) or n.contains("+") or n.begins_with("vx_gmod_") or n.begins_with(Adverts.PRE) or n.begins_with(Slant.PRE):
		return sprite(name) != null
	return has_file(n)

static var _files := {}          # model name -> is there a file
static func has_file(name: String) -> bool:
	if not _files.has(name):
		_files[name] = ResourceLoader.exists(DIR + name + ".png") and FileAccess.file_exists(DIR + name + ".json")
	return _files[name]

func sprite(name: String):
	if stands.has(name):
		name = stands[name]
	if sprites.has(name):
		var old = sprites[name]
		if Packed.on and old != null:
			old.used = now
		return old
	var s = null
	if name.contains("+") or name.begins_with("vx_gmod_"):
		s = GunMods.model(self, name)            # a gun with attachments on it
	elif name.begins_with(Adverts.PRE):
		s = Adverts.model(self, name)            # an advert, poster or news screen
	elif name.begins_with(Slant.PRE):
		s = Slant.model(self, name)              # a wall at a slant, or the floor cut along it
	elif name.begins_with(PetCoats.PRE):
		s = PetCoats.model(name)                 # a cat or dog in its coat, or a bed for one
	elif ResourceLoader.exists(DIR + name + ".png"):
		var f := FileAccess.open(DIR + name + ".json", FileAccess.READ)
		if f != null:
			s = JSON.parse_string(f.get_as_text())
			s.tex = Packed.open(name, s)
			if on_miss.is_valid():
				on_miss.call(name)
			if g != null and g.get("perf"):
				g.perf.note("sprite:" + name)
	if Packed.on and s != null:
		s.used = now
	sprites[name] = s
	return s

## Let go of models read from files that nothing has asked for since `before`
## (msec), the longest ago first, until `spare` bytes are free (core/loader.gd
## trim(), browser only). What was drawn last stays until the next drawing.
## Gives the names let go.
func forget(before: int, spare: int) -> Array:
	var old: Array = []
	for n in sprites:
		var s = sprites[n]
		if s != null and int(s.get("used", before)) < before and s.get("tex") is ImageTexture and "file" in s.tex and s.tex.file != "":
			old.append([int(s.used), n, s.tex.bytes_used()])
	old.sort_custom(func(a, b): return a[0] < b[0])
	var gone: Array = []
	for o in old:
		if spare <= 0:
			break
		sprites.erase(o[1])
		spare -= o[2]
		gone.append(o[1])
	return gone

## Register a sprite whose texture was loaded elsewhere (the background loader).
func adopt(name: String, tex: Texture2D = null):
	if sprites.get(name) != null:
		return
	var f := FileAccess.open(DIR + name + ".json", FileAccess.READ)
	if f == null:
		return
	var s = JSON.parse_string(f.get_as_text())
	if s is Dictionary:
		s.tex = tex if tex != null else Packed.open(name, s)
		s.used = now
		sprites[name] = s

## World-space footprint of a sprite.
func size_of(name: String) -> Vector2:
	var s = sprite(name)
	return dims(s) * VOXEL if s != null else Vector2.ZERO

## A model's footprint [length, beam] in world-grid voxels, from its manifest
## (or sprite()): a finer-voxel model counts at the size it is drawn. Use this
## rather than s.w / s.h for anything about how big a model is.
static func dims(s: Dictionary) -> Vector2:
	if s.has("whole"):                        # one drawn in lengths: all of them
		return Vector2(float(s.whole[0]), float(s.whole[1])) * float(s.get("fine", 1.0))
	return Vector2(float(s.w), float(s.h)) * float(s.get("fine", 1.0))

## The same by name, without loading the model. Zero if there is none.
static func dims_of(name: String) -> Vector2:
	if not _dims.has(name):
		_dims[name] = dims(JSON.parse_string(FileAccess.get_file_as_string(DIR + name + ".json"))) if has_file(name) else Vector2.ZERO
	return _dims[name]
static var _dims := {}

## How tall a model is in voxels, the same way.
static func tall_of(name: String) -> float:
	if not _tall.has(name):
		var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + name + ".json")) if has_file(name) else {}
		_tall[name] = float(s.get("depth", 0)) * float(s.get("fine", 1.0))
	return _tall[name]
static var _tall := {}

## Queue a voxel sprite centred at pos (ground plane). tint: r/g = mineral
## tint indices (/255), b = heat flash (0..1). lift raises it (world units)
## above the plane, e.g. machinery standing on a deck. order: sort key
## override (defaults to pos.y, so nearer objects draw over farther ones).
## A model built at a finer voxel than the world's (its manifest's "fine",
## e.g. 0.5 for the guns and suits at twice the body's resolution) is drawn
## at that scale on top of the one asked for, so callers needn't know.
func put(name: String, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1), lift := 0.0, order = null):
	if not lots.is_empty():
		name = worn(name, tint)
		tint = bare(tint)
	var s = sprite(name)
	if s == null:
		return
	if s.has("hang"):
		if rise.is_valid():
			lift += rise.call(pos)
		Adverts.hang(self, s, pos, lift, order, angle)
		return
	if s.has("ad"):
		s = Adverts.now(self, s)
		if s.is_empty():
			return
	if s.has("cuts"):
		# a building in slabs, south to north (art/voxel/pipeline/buildkit.py)
		var first: float = float(order) if order != null else pos.y
		var cuts: Array = s.cuts
		var mine := first
		for i in range(cuts.size()):
			var c: Array = cuts[i]
			var off := Vector2(c[1], c[2]).rotated(angle) * scale
			# a ship cut into lengths (sixth_ship.py) turns: the nearer length over the farther, and
			# side by side each over the one before it, which laps under
			var at_order := first + float(c[4]) if c.size() > 4 else (first + off.y * 0.001 + i * 0.0005 if s.has("whole") else first - 0.01 * i)   # finer.py export_cut() gives its own order
			if i > 0:
				put(c[0], pos + off, angle, scale, tint, lift + float(c[3]) * scale, at_order)
			else:
				mine = at_order
		pos += Vector2(cuts[0][1], cuts[0][2]).rotated(angle) * scale
		lift += float(cuts[0][3]) * scale
		order = mine
	if rise.is_valid():
		lift += rise.call(pos)
	if life != null:
		var row = life.known.get(name)
		if row == null:
			row = life.find.call(name)
		if not row.is_empty():
			seen.append([row, pos, lift])
	scale *= float(s.get("fine", 1.0))
	lift += float(s.get("base", 0)) * VOXEL * scale      # cropped model: its lowest slice is this high (heads.py)
	var atlas: bool = s.get("volume_atlas", false)
	if atlas:
		# tells the shader the texture is a volume atlas (and whether r is a
		# wardrobe column)
		if absf(tint.g - Wardrobe.WORN) > 0.01 and absf(tint.g - GOLD_PUT) > 0.002:
			tint.g = 1.0
	put_tex(s.tex, pos, angle, scale, tint, float(s.get("depth", 32)), lift, order, float(s.w) if atlas else -1.0, s.get("disc"))
	if s.has("ticker"):
		Adverts.ticker(self, s, pos, scale, lift, order)
	if group != null and pos.y >= gone_y:
		group.append([name, s, queue.back()])

## Models put between these two are one person in layers: each hides just what
## is really behind it (art/layers.gd).
var group = null
func begin_group():
	group = []

func end_group():
	var all = group
	group = null
	if all != null and view_tan > 0.0:
		Layers.settle(all, view_tan, g == null)

## A piece of cloth (onfoot/cloth.gd) as it hangs right now: slot is its row
## in the cloth table, box the texels of its map it covers.
const CLOTH_G := 0.82             # green of a cloth's tint (0.86: in wardrobe colours)
func put_cloth(name: String, pos: Vector2, angle: float, scale: float, tint: Color, lift: float, order: float, slot: int, box: Rect2):
	var s = sprite(name)
	if s == null or pos.y < gone_y:
		return
	if rise.is_valid():
		lift += rise.call(pos)
	lift += up
	tint.g = CLOTH_G + (0.04 if absf(tint.g - Wardrobe.WORN) < 0.01 else 0.0)
	queue.append([order, s.tex, pos - Vector2(0, lift * view_tan), angle, scale * float(s.get("fine", 1.0)), tint, float(s.depth), float(s.w), null, slot, box])

## A model turned any way in space (art/limbs.gd): a joint of a giant beast.
## at: where its pivot is (x, y on the ground, z above it, world units); way:
## which way its own x, y and z axes point, as columns (mirrored is fine);
## pivot: the point of the model that stands there, in its own voxels (before
## "fine") from its middle and its foot. order: how near the camera it is,
## near(at) when left out. ground: the height it is buried to.
## upto: leave out the model past this x (what the next part laps over).
## livery: the tint column of its painted parts, as put()'s tint.r.
## bent: from Bent.bend(), for a model that bends as a whole (art/bent.gd).
const LIMB_G := 0.81
const GOLD_BIG := 0.802      # the same for a giant's (gild): a red light inside, its own colours stay
const GLASS := 208.0 / 255.0         # green of a limb you see through (glass)
const GOLD_LIMB := 205.0 / 255.0     # green of a limb that glows gold (flash is how strongly: over 0.8 it goes white)
var gild := 0.0                      # every limb put while this is set glows this strongly: a part of a giant to shoot at
var gild_pale := false               # that light is yellow: for a beast on red ground
var starry := false           # put_limb(): the night sky shows through its NIGHT cells (shaders/starry.gdshader, laid over it in _flush())
var glass := false            # put_limb() draws what you can see through, where its colours are not metal (a jellyfish)
const GOLD_PUT := 251.0 / 255.0      # the same in put()'s tint: gold() below
func put_limb(name: String, at: Vector3, way: Basis, pivot := Vector3.ZERO, scale := 1.0, flash := 0.0, order = null, ground := -INF, upto := INF, livery := 0.0, bent := [], on := [], gold := 0.0):
	var s = sprite(name)
	if s == null:
		return
	if not spun.is_empty():
		at = _over(at)
		way = (spun[1] as Basis) * way
		order = _spun_order(at)
	var big := gold <= 0.0 and gild > 0.0
	if big:
		gold = gild
		livery = 2.0 / 255.0 if gild_pale else livery
	var f := float(s.get("fine", 1.0))
	var u := VOXEL * scale * f
	var row := Limbs.keep(Vector3(float(s.w), float(s.h), float(s.depth)), way, pivot / f, (ground - at.z) / u, upto / f, bent, on)
	if row.is_empty():
		return
	var ts := Vector2(float(s.w), float(s.h))
	var box: Rect2 = row[1]
	box.position += ts * 0.5
	queue.append([float(order) if order != null else near(at), s.tex, Vector2(at.x, at.y - (at.z + up - row[2] * u) * view_tan), 0.0, scale * f, Color(livery, GOLD_BIG if big else GOLD_LIMB, gold, 1) if gold > 0.0 else Color(livery, GLASS if glass else LIMB_G, flash, 1), float(row[3]), float(s.w), null, row[0], box, starry])

## While this is set everything put is turned about one line as a whole: [a
## point on it, the turn]. A ship rolling over, with all that is bolted to it
## (flight/ship_roll.gd). Flames and other energy move with it but stay upright.
var spun: Array = []

func _over(at: Vector3) -> Vector3:
	return (spun[0] as Vector3) + (spun[1] as Basis) * (at - (spun[0] as Vector3))

## Parts in front of the middle of what is turning go over it, the rest under.
func _spun_order(at: Vector3) -> float:
	var mid: Vector3 = spun[0]
	return mid.y + clampf((near(at) - near(mid)) * 0.02, -0.9, 0.9)

## The middle of a model at pos, turned; and the model itself, as a limb, when it can be.
func _put_spun(t: Texture2D, mid: Vector3, angle: float, scale: float, tint: Color, zmax: float, map_w: float) -> bool:
	if map_w <= 0.0 or tint.a < 0.999 or int(round(tint.r * 255.0)) >= 192:
		return false
	var size := Vector3(map_w, Packed.height(t), zmax)
	var row := Limbs.keep(size, (spun[1] as Basis) * Basis(Vector3(0, 0, 1), angle), Vector3(0, 0, zmax * 0.5), -INF, INF, [], [Vector3.ZERO, 1.0, size])
	if row.is_empty():
		return false
	var u := VOXEL * scale
	var box: Rect2 = row[1]
	box.position += Vector2(size.x, size.y) * 0.5
	queue.append([_spun_order(mid), t, Vector2(mid.x, mid.y - (mid.z + up - float(row[2]) * u) * view_tan), 0.0, scale, Color(tint.r, LIMB_G, tint.b, 1), float(row[3]), map_w, null, row[0], box])
	return true

## put()'s tint for a model that glows gold, k 0..1: something to shoot at.
static func gold(k: float) -> Color:
	return Color(0, GOLD_PUT, k, 1) if k > 0.0 else Color(0, 0, 0, 1)

## Sort key for something off the ground: how near the camera it is.
func near(at: Vector3) -> float:
	return at.y + at.z / maxf(view_tan, 0.05)

## The shade a volume-atlas model throws on the flat deck it stands on: the
## model's own voxels against the sun, so a crane's shadow looks like the
## crane. Put it with an order between the deck and what stands there. lift is
## the deck's height, drop how far above it the model floats; between keeps
## the shade within the model's own width (a crane over a dock with walls).
const SUN := Vector3(-0.55, -0.6, 0.58)      # shaders/voxel.gdshader sun_dir
func shadow(name: String, pos: Vector2, angle: float, scale: float, order: float, lift := 0.0, drop := 0.0, between := false):
	var s = sprite(name)
	if s == null or not s.get("volume_atlas", false):
		return
	scale *= float(s.get("fine", 1.0))
	drop += float(s.get("base", 0)) * VOXEL * scale
	var off := Vector2(SUN.x, SUN.y) * (-drop / SUN.z)
	var p := pos + off - Vector2(0, lift * view_tan)
	queue.append([order, s.tex, p, angle, scale, Color(0, SHADE_G, 0, 1), float(s.get("depth", 32)), float(s.w), null, off.rotated(-angle).y / (VOXEL * scale) if between else INF])

const SHADE_G := 254.0 / 255.0

## map_w: a volume atlas's data map width; minus the side of a rock's map
## (voxel_world.gd build_rock_image); -1 for a plain column map.
func put_tex(t: Texture2D, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1), zmax := 32.0, lift := 0.0, order = null, map_w := -1.0, disc = null):
	if pos.y < gone_y:
		return
	if not spun.is_empty():
		var half := zmax * VOXEL * scale * 0.5
		var mid := _over(Vector3(pos.x, pos.y, lift + half))
		if _put_spun(t, mid, angle, scale, tint, zmax, map_w):
			return
		pos = Vector2(mid.x, mid.y)
		lift = mid.z - half
		order = _spun_order(mid)
	lift += up
	var p := pos - Vector2(0, lift * view_tan)
	queue.append([float(order) if order != null else pos.y, t, p, angle, scale, tint, zmax, map_w, disc, lift])

## A ready-made picture of a model (planets/flora.gd draws its plants once
## each), in with the models by the same order. rect: where it goes, world
## units; src: its texels in t; front: it may hide the player (xray_*).
## turn: on a wall that runs at that angle, its middle where rect's is.
## bend: pushed over about its foot: [how far the top goes sideways for each unit of
## height, how tall it still stands (1 = upright), the foot, down from rect's top].
func put_picture(t: Texture2D, rect: Rect2, src: Rect2, order: float, front := false, turn := 0.0, bend: Variant = null):
	queue.append([order, t, rect, turn if bend == null else bend, 1.0, Color(1.0 if front else 0.0, 0, 0, 1), 0.0, -1.0, src])

## Ground pass: drawn before everything else, grouped by texture so quads
## that share a texture go out in one draw call. Used for rocks when zoomed
## out, where their exact overlap order cannot be seen.
var ground: Array = []
func put_ground(t: Texture2D, pos: Vector2, angle: float, tint: Color, zmax: float, scale := 1.0, map_w := -1.0):
	ground.append([t.get_rid().get_id(), t, pos, angle, scale, tint, zmax, map_w, null])

var drawn := 0              # voxel quads drawn last frame (dev stats)
var switches := 0           # texture changes between them (each one is a new draw call)
var unique := 0             # distinct textures among them
var showing := {}           # and those, kept as long as the drawing stands
static var stands := {}      # model -> the one drawn in its place (first_ship.gd: a ship still being built)
static var now := 0         # msec, once a drawing (sprite(), forget())

func _flush():
	queue.sort_custom(func(a, b): return a[0] < b[0])
	if not ground.is_empty():
		ground.sort_custom(func(a, b): return a[0] < b[0])
		ground.append_array(queue)
		queue = ground
		ground = []
	if mirrored.is_valid():
		mirrored.call(queue)
	Cloth.commit()
	Limbs.commit()
	Bent.commit()
	drawn = queue.size()
	switches = 0
	var last: Texture2D = null
	var seen := {}
	_paper = get_canvas_item()
	_papers_on = 0
	_edges_on = 0
	for q in queue:
		if q.size() == 4:                  # an outline: edge()
			_draw_edge(q)
			last = null
			continue
		seen[q[1]] = true
		var t: Texture2D = q[1]
		if t != last:
			switches += 1
			last = t
		var tint: Color = q[5]
		if q[2] is Rect2:
			if q[3] is Vector3:
				var fy: float = q[2].position.y + q[3].z
				RenderingServer.canvas_item_add_set_transform(_paper, Transform2D(Vector2.RIGHT, Vector2(-q[3].x, q[3].y), Vector2(q[3].x * fy, fy - q[3].y * fy)))
				t.draw_rect_region(_paper, q[2], q[8], tint)
				continue
			var mx: float = q[2].get_center().x
			RenderingServer.canvas_item_add_set_transform(_paper, Transform2D(Vector2.from_angle(q[3]), Vector2.DOWN, Vector2(mx - mx * cos(q[3]), -mx * sin(q[3]))))
			if q.size() > 9:               # a picture with a shader of its own (onfoot/duel_place.gd)
				_sheet(q[9])
				t.draw_rect_region(_paper, q[2], q[8], tint)
				_sheet(material)
				continue
			t.draw_rect_region(_paper, q[2], q[8], tint)
			continue
		var scale: float = q[4]
		var zmax: float = minf(q[6], 255.0)
		var ts := t.get_size()
		if q[7] > 0.0:
			ts = Vector2(q[7], Packed.height(t))
		elif q[7] < -1.0:
			ts = Vector2(-q[7], -q[7])      # a rock: a second map follows its square one
		var src := region(ts, zmax * view_tan, q[3])
		if tint.g > 0.994 and tint.g < 0.998:
			src = cast_region(ts, zmax, q[3])
			if q[9] != INF:
				src = src.intersection(Rect2(src.position.x, -q[9], src.size.x, ts.y))
				if not src.has_area():
					continue
		var u := VOXEL * scale
		RenderingServer.canvas_item_add_set_transform(_paper, Transform2D(q[3], q[2]))
		if q.size() > 10:
			# cloth: its row in the table stands where the depth bound goes
			var bx: Rect2 = q[10]
			src = region(bx.size, float(q[6]) * view_tan, q[3])          # (its height is in the table too: it may be over 255)
			src.position += bx.position
			var to := Rect2((src.position - ts / 2.0) * u, src.size * u)
			var how := Color(tint.r, tint.g, (int(q[9]) + 1) / 255.0, 1.0 - clampf(tint.b, 0.0, 1.0) * 0.5)
			t.draw_rect_region(_paper, to, src, how)
			if q.size() > 11 and q[11]:
				_sheet(_stars())
				RenderingServer.canvas_item_add_set_transform(_paper, Transform2D(q[3], q[2]))
				t.draw_rect_region(_paper, to, src, how)
				_sheet(material)
			continue
		# alpha: 1 - flash / 2, or under 0.495 a cut-open hull (cut())
		var a := 1.0 - clampf(tint.b, 0.0, 1.0) * 0.5 if tint.a > 0.999 else clampf(tint.a, 0.0, 0.999) * 0.49
		if front_y != INF and int(round(tint.r * 255.0)) < 192:
			a = 0.5 + 0.5 * clampf(q[9] / LIFT_MAX, 0.0, 1.0)
		if q[8] != null:
			_draw_disc(t, ts, q[8], zmax * view_tan, q[3], u, Color(tint.r, tint.g, zmax / 255.0, a))
			continue
		t.draw_rect_region(_paper, Rect2((src.position - ts / 2.0) * u, src.size * u), src,
			Color(tint.r, tint.g, zmax / 255.0, a))
	RenderingServer.canvas_item_add_set_transform(_paper, Transform2D())
	for i in range(_papers_on, _papers.size()):
		RenderingServer.canvas_item_clear(_papers[i])
	unique = seen.size()
	showing = seen
	queue.clear()

## A line of one colour round everything put since the queue was `from` long (its
## size before), as one shape: who you fight and you, clear of a busy floor
## (onfoot/duel.gd). `wide` in world units. Drawn as flat copies, a little aside.
func edge(from: int, col: Color, wide := 1.0):
	var of: Array = queue.slice(from).filter(func(q): return q.size() > 9 and not q[2] is Rect2 and _solid(q[5]))
	if of.is_empty():
		return
	var low := INF
	for q in of:
		low = minf(low, float(q[0]))
	queue.append([low - 0.01, of, col, wide])

## Not light, glass or a shadow.
static func _solid(tint: Color) -> bool:
	return int(round(tint.r * 255.0)) < 192 and absf(tint.g - GLASS) > 0.001 and absf(tint.g - SHADE_G) > 0.001 and tint.a > 0.999

const EDGE_AT := [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]
var _edges: Array[ShaderMaterial] = []
var _edges_on := 0

func _draw_edge(e: Array):
	if _edges_on == _edges.size():
		var made: ShaderMaterial = material.duplicate()
		made.set_shader_parameter("xray_k", 0.0)
		_edges.append(made)
	var m := _edges[_edges_on]
	_edges_on += 1
	m.set_shader_parameter("view_tan", view_tan)
	m.set_shader_parameter("edge_col", e[2])
	_sheet(m)
	var tall := sqrt(1.0 + view_tan * view_tan)          # the picture is squashed, the line isn't
	for way in EDGE_AT:
		for q in e[1]:
			var t: Texture2D = q[1]
			var ts := Vector2(float(q[7]), Packed.height(t)) if float(q[7]) > 0.0 else t.get_size()
			var u: float = VOXEL * float(q[4])
			RenderingServer.canvas_item_add_set_transform(_paper, Transform2D(q[3], (q[2] as Vector2) + way * Vector2(1.0, tall) * float(e[3])))
			var tint: Color = q[5]
			if q.size() > 10:
				var bx: Rect2 = q[10]
				var part := region(bx.size, float(q[6]) * view_tan, q[3])
				part.position += bx.position
				t.draw_rect_region(_paper, Rect2((part.position - ts / 2.0) * u, part.size * u), part, Color(tint.r, tint.g, (int(q[9]) + 1) / 255.0, 1.0))
			else:
				var zmax: float = minf(q[6], 255.0)
				var src := region(ts, zmax * view_tan, q[3])
				t.draw_rect_region(_paper, Rect2((src.position - ts / 2.0) * u, src.size * u), src, Color(tint.r, tint.g, zmax / 255.0, 1.0))
	_sheet(material)

## A shader of its own in the middle of the picture: what is drawn from here on goes
## on a further sheet over the last, under every child of this node.
var _paper: RID                 # the sheet being drawn on
var _papers: Array[RID] = []
var _papers_on := 0
var _star_skin: ShaderMaterial

func _sheet(m: Material):
	if _papers_on == _papers.size():
		var made := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(made, get_canvas_item())
		RenderingServer.canvas_item_set_draw_index(made, _papers_on - 1000)
		RenderingServer.canvas_item_set_default_texture_filter(made, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
		_papers.append(made)
	_paper = _papers[_papers_on]
	_papers_on += 1
	RenderingServer.canvas_item_clear(_paper)
	RenderingServer.canvas_item_set_material(_paper, m.get_rid())

func _stars() -> ShaderMaterial:
	if _star_skin == null:
		_star_skin = ShaderMaterial.new()
		_star_skin.shader = load("res://shaders/starry.gdshader")
		_star_skin.set_shader_parameter("palette", load(DIR + "palette.png"))
		_star_skin.set_shader_parameter("limbs", Limbs.table())
	_star_skin.set_shader_parameter("view_tan", view_tan)
	return _star_skin

func _notification(what: int):
	if what == NOTIFICATION_PREDELETE:
		for q in _papers:
			RenderingServer.free_rid(q)

## A big round effect (json "disc": inner and outer radius in texels): only
## the ring its voxels can show in is drawn, not the square round it. Its
## voxels show up to `reach` texels up the screen, so the ring sits half way
## there and is half of that wider both ways.
const DISC_N := 14
func _draw_disc(t: Texture2D, ts: Vector2, disc: Array, reach: float, a: float, u: float, col: Color):
	var c := ts * 0.5 + Vector2(-sin(a), -cos(a)) * reach * 0.5
	var ro := (float(disc[1]) + reach * 0.5) / cos(PI / DISC_N)
	var ri := maxf(0.0, float(disc[0]) - reach * 0.5)
	var full := t.get_size()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in range(DISC_N):
		var d := Vector2.from_angle(TAU * i / DISC_N)
		for p in [c + d * ro, c + d * ri]:
			pts.append((p - ts * 0.5) * u)
			uvs.append(p / full)
		var o := i * 2
		var n := (i + 1) % DISC_N * 2
		idx.append_array([o, n, o + 1, n, n + 1, o + 1])
	RenderingServer.canvas_item_add_triangle_array(_paper, idx, pts, PackedColorArray([col]), uvs, PackedInt32Array(), PackedFloat32Array(), t.get_rid())

## Source region (texels) a quad must cover for a sprite with data map
## size ts drawn at angle a. The shader marches each pixel's ray from the
## ground toward the camera, so a column's top shows up to `reach` texels
## (zmax * view_tan) toward the top of the screen and never sideways or
## down. Screen-up in the quad's own rotated frame is -(sin a, cos a): the
## parents' squash is axis-aligned, so it never turns it. The region is the
## footprint stretched that way, with a texel to spare all round.
## It used to be a square margin of `reach` on every side: a person 16
## texels wide then shaded a quad about seven times taller and wider than
## itself, almost all of it pixels that run the whole ray march only to be
## discarded. That was most of the shading cost of the crowded concourse
## and the hangars. Pixels outside this region can never reach a column,
## so the picture is the same.
static func region(ts: Vector2, reach: float, a: float) -> Rect2:
	var up := Vector2(-sin(a), -cos(a)) * maxf(reach, 0.0)
	# whole texels; the 1e-4 keeps sin/cos rounding (cos(PI / 2) is 6e-17,
	# not 0) from adding a texel the spare one already covers
	var lo := (Vector2(minf(0.0, up.x), minf(0.0, up.y)) - Vector2.ONE + Vector2(1e-4, 1e-4)).floor()
	var hi := (ts + Vector2(maxf(0.0, up.x), maxf(0.0, up.y)) + Vector2.ONE - Vector2(1e-4, 1e-4)).ceil()
	return Rect2(lo, hi - lo)

## The same for a cast shadow: the footprint stretched away from the sun as
## far as the tallest voxel throws. The sun is fixed on the screen, and the
## screen squashes the world (tilt), so the way there is worked out in that.
func cast_region(ts: Vector2, zmax: float, a: float) -> Rect2:
	var sq := cos(atan(view_tan))
	var sun := Vector2(SUN.x, SUN.y / sq).normalized().rotated(-a)
	var far := -sun * minf(zmax * Vector2(SUN.x, SUN.y).length() / SUN.z, 150.0)
	var lo := (Vector2(minf(0.0, far.x), minf(0.0, far.y)) - Vector2.ONE).floor()
	var hi := (ts + Vector2(maxf(0.0, far.x), maxf(0.0, far.y)) + Vector2.ONE).ceil()
	return Rect2(lo, hi - lo)

## Anchor points of a sprite in world space.
func anchor(name: String, key: String, pos: Vector2, angle: float, scale := 1.0) -> Array:
	var s = sprite(name)
	var out: Array = []
	if s == null:
		return out
	for a in s.anchors.get(key, []):
		out.append(pos + (Vector2(a[0], a[1]) * scale).rotated(angle))
	return out

func add_light(pos: Vector2, height: float, radius: float, col: Color, intensity := 1.0):
	if lights.size() < MAX_LIGHTS:
		lights.append([pos, height + up, radius, col, intensity])

## A soft glow in the air round something, with motes rising through it
## (onfoot/rarity.gd). Drawn over the models, and no lamp: the lights above
## are few, these cost next to nothing.
func add_halo(pos: Vector2, height: float, radius: float, col: Color, t: float):
	halos.append([pos, height, radius, col, t])

class Halos extends Node2D:
	static var disc: GradientTexture2D

	func _init():
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m
		if disc == null:
			disc = GradientTexture2D.new()
			disc.gradient = Gradient.new()
			disc.gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.52, 0.76, 1.0])
			disc.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.46), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])     # thin in the middle: it must not fog the thing itself
			disc.fill = GradientTexture2D.FILL_RADIAL
			disc.fill_from = Vector2(0.5, 0.5)
			disc.fill_to = Vector2(1.0, 0.5)
			disc.width = 128
			disc.height = 128

	func _draw():
		var vx = get_parent()
		var tall: float = sqrt(1.0 + vx.view_tan * vx.view_tan)      # the floor plan is squashed: stand up straight
		for h in vx.halos:
			var c: Vector2 = h[0] - Vector2(0, h[1] * vx.view_tan)
			var r := Vector2(h[2], h[2] * tall)
			draw_texture_rect(disc, Rect2(c - r, r * 2.0), false, h[3])
			for i in range(7):
				var u := fposmod(float(h[4]) * 0.32 + i * 0.618, 1.0)
				var a := i * 2.4 + (h[0] as Vector2).x
				var q := c + Vector2(cos(a) * r.x * 0.62, r.y * (0.55 - 1.25 * u))
				var s := Vector2(1.0, tall) * (1.5 if i % 3 else 2.2)
				draw_rect(Rect2(q - s * 0.5, s), Color((h[3] as Color).lightened(0.45), 1.4 * (h[3] as Color).a * sin(u * PI)))

var halos: Array = []
var halo_node: Halos

func _draw():
	now = Time.get_ticks_msec()
	lights.clear()
	halos.clear()
	queue.clear()
	ground.clear()
	if g != null and g.has_method("tilt_sy"):
		view_tan = tan(acos(clampf(g.tilt_sy(), 0.05, 1.0)))
	material.set_shader_parameter("view_tan", view_tan)
	var pt := Time.get_ticks_usec() if g != null and g.get("perf") else 0
	if draw_fn.is_valid():
		draw_fn.call(self)
	if pt: pt = g.perf.zone("voxel.draw_fn", pt)
	_flush()
	if pt: g.perf.zone("voxel.flush", pt)
	if not halos.is_empty() and halo_node == null:
		halo_node = Halos.new()
		add_child.call_deferred(halo_node)
	if halo_node != null:
		halo_node.queue_redraw()
	var lp := PackedVector4Array()
	var lc := PackedVector4Array()
	for l in lights:
		lp.append(Vector4(l[0].x, l[0].y, l[1], l[2]))
		lc.append(Vector4(l[3].r, l[3].g, l[3].b, l[4]))
	while lp.size() < MAX_LIGHTS:
		lp.append(Vector4.ZERO)
		lc.append(Vector4.ZERO)
	material.set_shader_parameter("xray_k", xray_k)
	material.set_shader_parameter("xray_p", xray_p)
	if front_y != INF:
		material.set_shader_parameter("front_on", true)
		material.set_shader_parameter("front_y", front_y)
		material.set_shader_parameter("front_end", front_end)
		material.set_shader_parameter("front_lift", front_lift)
	if material.get_shader_parameter("room_lights") == true or xray_k > 0.0 or front_y != INF:
		# the room light map (interior_light.gd) is in this node's own units
		var inv := get_global_transform().affine_inverse()
		material.set_shader_parameter("room_inv_basis", Vector4(inv.x.x, inv.x.y, inv.y.x, inv.y.y))
		material.set_shader_parameter("room_inv_origin", inv.origin)
	material.set_shader_parameter("light_count", lights.size())
	material.set_shader_parameter("light_pos", lp)
	material.set_shader_parameter("light_col", lc)

## Static voxel content (floors, walls, anything that never moves) ray-marched
## once into a texture instead of every frame. Add it to the same scaled parent
## as the live Voxel node, before it, so live objects draw on top:
##     floor = Voxel.Baked.new(vox, Rect2(-24, -24, 768, 432), draw_floors)
##     world.add_child(floor); world.move_child(floor, vox.get_index())
##     floor.bake(world.scale)          # again whenever world.scale changes
## draw_floors(v) is an ordinary draw_fn (v.put / v.add_light). The pixel
## shader is the costly part of the voxel look; a full-screen floor drawn live
## costs more than everything standing on it.
class Baked extends Node2D:
	const MAX_PX := 4096          # WebGL 2 guarantees at least this
	var vp: SubViewport
	var holder: Node2D
	var vox: Node2D
	var live: Node2D
	var rect: Rect2
	var baked_scale := Vector2.ZERO
	## v0.55 calm floors: set true on interior floor layers. Tile borders read
	## flush (no bevel grid between tiles), no per-voxel edge grid, smooth
	## light instead of pixel-art banding and less grain, so a floor is one
	## quiet HD surface under the characters and props.
	var calm := false
	## Liquids in this picture keep moving after the bake: 1 = open ground
	## (planets/terrain.gd), 2 = channels in a floor (every calm floor). See
	## art/liquid.gd.
	var liquid := 0
	## Last word on the bake's material (a floor lit by another light map than
	## the live layer's, e.g. a ship's deck): called with it before each bake.
	var tune := Callable()
	## A viewport keeps a depth buffer as big as its picture. With this on, a
	## phone moves the finished picture into a plain texture and lets both go.
	## Not for a layer whose vp others draw from.
	var thin := false
	var still: Texture2D
	var turn := 0
	## For a place of many pictures (thin as well): a phone draws one only as it
	## comes near the screen, and lets it go when it is far off.
	var roam := false
	var asked: Array = []        # [scale, view_tan] it should be drawn for
	var drawn := false           # and whether it is
	var far_t := 0.0
	var part := Rect2(0, 0, 1, 1)        # the part of rect that `still` shows
	static var made := [0, 0]    # [frame, pictures drawn in it]

	func _init(live_vox: Node2D, r: Rect2, draw: Callable):
		live = live_vox
		rect = r
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		show_behind_parent = live.show_behind_parent
		vp = SubViewport.new()
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.size = Vector2i(2, 2)
		add_child(vp)
		holder = Node2D.new()
		vp.add_child(holder)
		vox = live.get_script().new(null)
		vox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		vox.draw_fn = draw
		holder.add_child(vox)

	## Render at the scale the parent shows it (world units -> screen pixels).
	func bake(world_scale: Vector2, view_tan: float):
		if roam and Packed.lean():
			thin = true
			asked = [world_scale, view_tan]
			drawn = false
			set_process(true)
			return
		_bake(world_scale, view_tan)

	## On the screen, or within `more` screens of it.
	func _near(more: float) -> bool:
		var view := get_viewport_rect()
		return view.grow(view.size.x * more).intersects(get_global_transform_with_canvas() * rect)

	func _process(dt: float):
		if asked.is_empty():
			set_process(false)       # not one that roams
			return
		far_t = 0.0 if _near(0.8) else far_t + dt
		if far_t > 2.0 and still != null:
			still = null
			drawn = false
			queue_redraw()
		if drawn:
			return
		var now := Engine.get_process_frames()
		if made[0] != now:
			made = [now, 0]
		# one a frame, two when you would see the gap
		if made[1] < 1 and _near(0.3) or made[1] < 2 and _near(0.0):
			made[1] += 1
			drawn = true
			_bake(asked[0], asked[1])

	func _bake(world_scale: Vector2, view_tan: float):
		var mult := 1.0
		if is_inside_tree():
			mult = get_viewport().get_final_transform().get_scale().x
		var px := world_scale * maxf(mult, 0.25)
		var big := maxf(rect.size.x * px.x, rect.size.y * px.y)
		if big > MAX_PX:
			px *= MAX_PX / big
		baked_scale = world_scale
		# the live layer's look (sun, ambient, tints) as it is now; an own copy
		# because lights and the view angle are set per canvas item
		vox.material = live.material.duplicate()
		vox.material.set_shader_parameter("xray_k", 0.0)   # a bake is never see-through
		if calm:
			calm_floor(vox.material)
			liquid = 2
		vox.material.set_shader_parameter("liquid_bake", liquid)
		if liquid > 0 and material == null:
			material = load("res://src/art/liquid.gd").floor_material()
		if tune.is_valid():
			tune.call(vox.material)
		vp.size = Vector2i(ceili(rect.size.x * px.x), ceili(rect.size.y * px.y))
		px = Vector2(vp.size) / rect.size      # to the last pixel: a part-filled column shows as a dark seam between rooms
		holder.scale = px
		# a hair aside: a pixel whose middle is right on the edge of two floor tiles misses both
		holder.position = -rect.position * px + Vector2(0.013, 0.013)
		vox.view_tan = view_tan
		vox.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		still = null
		turn += 1
		if thin and Packed.lean() and DisplayServer.get_name() != "headless":
			RenderingServer.frame_post_draw.connect(_thin_down.bind(turn), CONNECT_ONE_SHOT)
		queue_redraw()

	func _thin_down(mine: int):
		if mine != turn or not is_inside_tree():
			return
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			return
		part = Rect2(Vector2.ZERO, Vector2.ONE)
		still = null
		if roam:                     # some pictures are mostly empty: keep what is in them
			var used := img.get_used_rect()
			var whole := Vector2(img.get_size())
			part = Rect2(Vector2(used.position) / whole, Vector2(used.size) / whole)
			img = img.get_region(used) if used.has_area() else null
		if img != null:
			still = ImageTexture.create_from_image(img)
		vp.size = Vector2i(2, 2)
		queue_redraw()

	func _draw():
		if still == null and vp.size.x <= 2:
			return                   # nothing drawn yet
		# half a pixel wide of its place, so two pictures side by side leave no gap
		var at := Rect2(rect.position + part.position * rect.size, part.size * rect.size) if still != null else rect
		draw_texture_rect(still if still != null else vp.get_texture(), at.grow_individual(0.0, 0.0, 0.6 / maxf(baked_scale.x, 0.1), 0.6 / maxf(baked_scale.y, 0.1)), false)

	static func calm_floor(m: ShaderMaterial):
		m.set_shader_parameter("flush_edges", true)
		m.set_shader_parameter("grid_k", 0.0)
		m.set_shader_parameter("bands", 32.0)
		m.set_shader_parameter("grain", 0.04)
