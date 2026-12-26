extends RefCounted
## v0.153 cosy sci-fi interiors: one lighting look for every on-foot place
## (home base, hangars, your ship, boarded ships, derelicts, the prison).
## Each place keeps its dark, cool-blue ambient low and gets its light from
## pools under the ceiling lamps (warm amber by default) and thin cool
## accents along walls and consoles, the way a lived-in ship reads at night.
## Station shop levels (exchange.gd, sales_hall.gd) keep their own bright
## retail look and do not use this.
##
##     InteriorLight.mood(vox.material, "home")
##     var lm := InteriorLight.Map.new(Rect2(0, 0, w, h))
##     lm.pool(lamp_p, 150.0, InteriorLight.WARM)
##     lm.strip(a, b, 18.0, InteriorLight.CYAN, 0.4)
##     lm.apply(vox.material)      # before any Voxel.Baked layer bakes
##
## The map is painted once into a small texture the voxel shader samples in
## world space (voxel.gdshader `lightmap`), so a deck can have a hundred
## lamps where live lights stop at twelve.

const WARM := Color(1.0, 0.74, 0.46)       # amber ceiling pool (about 2700 K)
const SOFT := Color(1.0, 0.82, 0.6)        # paler warm white for big halls
const CYAN := Color(0.3, 0.82, 1.0)        # console and wall-strip accent
const TEAL := Color(0.25, 0.95, 0.8)
const RED := Color(1.0, 0.24, 0.14)        # emergency light
const SODIUM := Color(1.0, 0.58, 0.22)     # prison and mine sodium lamps
const COLD := Color(0.62, 0.78, 1.0)       # starlight through a hull breach
const WHITE := Color(0.88, 0.95, 1.0)      # clean corporate panel light
const TACTICAL := Color(0.45, 1.0, 0.45)   # bunker console green
const HAZARD := Color(1.0, 0.5, 0.12)      # outpost work-light orange
const LANTERN := Color(1.0, 0.66, 0.3)     # strung cave lanterns
const GLOW := Color(0.3, 1.0, 0.85)        # cave fungus and crystal glow

## Shader look per place: sun (here a soft key light from above), ambient,
## fill and rim, plus how strong the light map reads (k).
const MOODS := {
	# your base: warm and homely, deep blue shadows between lamps
	"home": {"sun_col": Color(1.0, 0.86, 0.7), "sun_power": 0.55, "amb": Color(0.12, 0.14, 0.2),
		"fill": Color(0.26, 0.3, 0.4), "rim": Color(1.0, 0.62, 0.32), "k": 1.7},
	# v0.175 the hub base (atelier): white panels, bright clean light, a
	# warm rim so it stays cosy, cyan from the holograms
	# v0.184 warmer: a golden key light, a warm fill and ambient
	"atelier": {"sun_col": Color(1.0, 0.9, 0.76), "sun_power": 0.62, "amb": Color(0.18, 0.15, 0.13),
		"fill": Color(0.44, 0.37, 0.31), "rim": Color(1.0, 0.66, 0.38), "k": 1.4},
	# hangar halls: brighter work light, amber pools
	# warmer (Angus: cosy everywhere): a warm key light, fill and ambient
	"hangar": {"sun_col": Color(1.0, 0.9, 0.78), "sun_power": 0.55, "amb": Color(0.15, 0.13, 0.12),
		"fill": Color(0.38, 0.33, 0.28), "rim": Color(1.0, 0.6, 0.3), "k": 1.25},
	# your own ship: a dim cabin, warm lamps; the maker's lights are painted
	# by stations/ship_layout.gd
	"ship": {"sun_col": Color(1.0, 0.86, 0.7), "sun_power": 0.42, "amb": Color(0.1, 0.1, 0.13),
		"fill": Color(0.27, 0.27, 0.32), "rim": Color(1.0, 0.62, 0.34), "k": 1.25},
	# someone else's ship you board: cold, half-powered, emergency light
	"boarded": {"sun_col": Color(0.85, 0.9, 1.0), "sun_power": 0.36, "amb": Color(0.08, 0.09, 0.13),
		"fill": Color(0.2, 0.24, 0.32), "rim": Color(1.0, 0.45, 0.25), "k": 1.45},
	# derelict sites and on-foot jobs: dark, a few working lamps
	"derelict": {"sun_col": Color(0.9, 0.88, 0.85), "sun_power": 0.34, "amb": Color(0.08, 0.085, 0.11),
		"fill": Color(0.2, 0.22, 0.28), "rim": Color(1.0, 0.5, 0.28), "k": 1.15},
	# missions pass 2: each kind of contract site its own look
	# deserted station: power long gone, cold blue dark, a few lamps left
	"deserted": {"sun_col": Color(0.7, 0.8, 1.0), "sun_power": 0.13, "amb": Color(0.03, 0.04, 0.065),
		"fill": Color(0.1, 0.13, 0.2), "rim": Color(0.55, 0.7, 1.0), "k": 1.6},
	# deserted station with its breaker thrown (stations/site_power.gd):
	# cold work light back on, still a dead station's shadows
	"restored": {"sun_col": Color(0.84, 0.92, 1.0), "sun_power": 0.44, "amb": Color(0.09, 0.105, 0.14),
		"fill": Color(0.22, 0.27, 0.36), "rim": Color(0.6, 0.8, 1.0), "k": 1.35},
	# corporate facility: clean, bright, cool white panels
	"facility": {"sun_col": Color(0.95, 0.98, 1.0), "sun_power": 0.62, "amb": Color(0.14, 0.17, 0.22),
		"fill": Color(0.34, 0.4, 0.5), "rim": Color(0.6, 0.9, 1.0), "k": 1.1},
	# facility with the alarm up (stations/site_stealth.gd): the panels dim,
	# red emergency light
	"lockdown": {"sun_col": Color(1.0, 0.5, 0.46), "sun_power": 0.38, "amb": Color(0.15, 0.04, 0.05),
		"fill": Color(0.4, 0.12, 0.14), "rim": Color(1.0, 0.25, 0.18), "k": 1.25},
	# military bunker: low, harsh caged lamps, olive shadows
	"bunker": {"sun_col": Color(1.0, 0.86, 0.6), "sun_power": 0.32, "amb": Color(0.08, 0.09, 0.06),
		"fill": Color(0.22, 0.24, 0.17), "rim": Color(1.0, 0.35, 0.2), "k": 1.3},
	# frontier outpost: floodlit work yards
	"outpost": {"sun_col": Color(1.0, 0.9, 0.74), "sun_power": 0.5, "amb": Color(0.11, 0.11, 0.13),
		"fill": Color(0.3, 0.28, 0.27), "rim": Color(1.0, 0.55, 0.2), "k": 1.25},
	# outlaw cave hideout in an asteroid: black rock, lantern pools, glow
	"cave": {"sun_col": Color(0.7, 0.66, 0.6), "sun_power": 0.12, "amb": Color(0.032, 0.029, 0.03),
		"fill": Color(0.14, 0.12, 0.11), "rim": Color(1.0, 0.6, 0.3), "k": 1.5},
	# roofs over a capital at night: city glow from below, neon edges (planets/high_place.gd)
	"rooftop": {"sun_col": Color(0.86, 0.76, 1.0), "sun_power": 0.46, "amb": Color(0.12, 0.105, 0.19),
		"fill": Color(0.28, 0.24, 0.4), "rim": Color(0.95, 0.45, 0.9), "k": 1.35},
	# the top floor of a tower after hours: lamps left on low, city light through the glass
	"penthouse": {"sun_col": Color(0.8, 0.82, 1.0), "sun_power": 0.36, "amb": Color(0.085, 0.085, 0.14),
		"fill": Color(0.24, 0.23, 0.33), "rim": Color(1.0, 0.74, 0.46), "k": 1.4},
	# a prison ship: tired tubes over grey paint, and the same with the lights cut (stations/prison_ship.gd)
	"hulk": {"sun_col": Color(0.9, 0.96, 0.88), "sun_power": 0.36, "amb": Color(0.08, 0.092, 0.088),
		"fill": Color(0.22, 0.25, 0.24), "rim": Color(1.0, 0.68, 0.36), "k": 1.35},
	"hulk_dark": {"sun_col": Color(0.55, 0.68, 1.0), "sun_power": 0.12, "amb": Color(0.03, 0.04, 0.065),
		"fill": Color(0.09, 0.12, 0.19), "rim": Color(1.0, 0.3, 0.22), "k": 1.6},
	# Deadweight, the Clans' mine prison: oil lamps on timber and dust; and its flooding old drift (stations/mine_site.gd)
	"mine": {"sun_col": Color(1.0, 0.88, 0.72), "sun_power": 0.36, "amb": Color(0.092, 0.08, 0.07),
		"fill": Color(0.26, 0.21, 0.17), "rim": Color(1.0, 0.62, 0.28), "k": 1.35},
	"mine_deep": {"sun_col": Color(0.76, 0.84, 1.0), "sun_power": 0.36, "amb": Color(0.085, 0.095, 0.112),
		"fill": Color(0.16, 0.19, 0.25), "rim": Color(1.0, 0.6, 0.3), "k": 1.45},
	# a refinery: the melt lights everything from below (stations/refinery.gd)
	"melt": {"sun_col": Color(0.86, 0.86, 0.94), "sun_power": 0.3, "amb": Color(0.085, 0.07, 0.075),
		"fill": Color(0.36, 0.17, 0.1), "rim": Color(1.0, 0.5, 0.16), "k": 1.35},
	# a station's storage deck: warm strip lights over painted concrete, and with the breaker pulled (stations/store_deck.gd)
	"store": {"sun_col": Color(1.0, 0.92, 0.8), "sun_power": 0.44, "amb": Color(0.115, 0.1, 0.09),
		"fill": Color(0.3, 0.26, 0.22), "rim": Color(1.0, 0.72, 0.42), "k": 1.3},
	"store_dark": {"sun_col": Color(0.55, 0.68, 1.0), "sun_power": 0.12, "amb": Color(0.032, 0.036, 0.055),
		"fill": Color(0.09, 0.11, 0.17), "rim": Color(1.0, 0.42, 0.25), "k": 1.6},
	# a Vharr nest: next to no light but what grows there; awake, and with its heart gone (stations/vharr_nest.gd)
	"nest": {"sun_col": Color(0.95, 0.72, 0.8), "sun_power": 0.17, "amb": Color(0.062, 0.036, 0.055),
		"fill": Color(0.24, 0.12, 0.17), "rim": Color(1.0, 0.36, 0.3), "k": 1.55},
	"nest_awake": {"sun_col": Color(1.0, 0.56, 0.52), "sun_power": 0.2, "amb": Color(0.08, 0.026, 0.036),
		"fill": Color(0.3, 0.09, 0.11), "rim": Color(1.0, 0.24, 0.18), "k": 1.55},
	"nest_dying": {"sun_col": Color(0.6, 0.56, 0.8), "sun_power": 0.1, "amb": Color(0.034, 0.024, 0.045),
		"fill": Color(0.11, 0.07, 0.12), "rim": Color(0.8, 0.3, 0.35), "k": 1.6},
	# Gravelock: sodium-lit rock and cold cell blocks
	"prison": {"sun_col": Color(0.88, 0.9, 0.95), "sun_power": 0.36, "amb": Color(0.08, 0.09, 0.12),
		"fill": Color(0.2, 0.23, 0.3), "rim": Color(1.0, 0.52, 0.24), "k": 1.0},
}

## Range kept in the 8-bit texture: painted light up to this bright.
const RANGE := 1.6

## Set the place's shader look on a voxel material. Keeps `bands`, `grain`
## and the palette as each place set them.
static func mood(mat: ShaderMaterial, key: String):
	var m: Dictionary = MOODS.get(key, MOODS.home)
	mat.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	mat.set_shader_parameter("sun_col", m.sun_col)
	mat.set_shader_parameter("sun_power", float(m.sun_power))
	mat.set_shader_parameter("amb_col", m.amb)
	mat.set_shader_parameter("fill_col", m.fill)
	mat.set_shader_parameter("rim_col", m.rim)
	mat.set_meta("interior_k", float(m.k))

## Light map painted in world units. Cell is world units per texel; the
## texture is filtered, so 8-12 is plenty for pools 100+ wide.
class Map:
	var rect: Rect2
	var cell: float
	var w: int
	var h: int
	var buf: PackedFloat32Array   # rgb per texel
	var tex: ImageTexture
	var img: Image

	func _init(r: Rect2, c := 8.0):
		cell = c
		# no bigger than 512 a side (very large halls get coarser cells)
		cell = maxf(cell, maxf(r.size.x, r.size.y) / 512.0)
		w = maxi(2, ceili(r.size.x / cell))
		h = maxi(2, ceili(r.size.y / cell))
		rect = Rect2(r.position, Vector2(w, h) * cell)
		buf = PackedFloat32Array()
		buf.resize(w * h * 3)

	## A round pool of light under a lamp: radius r (world units), smooth
	## falloff with a soft bright core.
	func pool(p: Vector2, r: float, col: Color, k := 1.0):
		_paint(p, p, r, col, k)

	## A strip of light along a wall, rail or console row: w wide each side.
	func strip(a: Vector2, b: Vector2, wd: float, col: Color, k := 0.5):
		_paint(a, b, wd, col, k)

	func _paint(a: Vector2, b: Vector2, r: float, col: Color, k: float):
		if r <= 0.0 or k <= 0.0:
			return
		var lo := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(r, r) - rect.position) / cell
		var hi := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(r, r) - rect.position) / cell
		var x0 := maxi(0, floori(lo.x))
		var y0 := maxi(0, floori(lo.y))
		var x1 := mini(w - 1, ceili(hi.x))
		var y1 := mini(h - 1, ceili(hi.y))
		var ab := b - a
		var ll := ab.length_squared()
		var cr := col.r * k
		var cg := col.g * k
		var cb := col.b * k
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var q := rect.position + Vector2(x + 0.5, y + 0.5) * cell
				var d: float
				if ll < 1e-4:
					d = q.distance_to(a)
				else:
					var tt := clampf((q - a).dot(ab) / ll, 0.0, 1.0)
					d = q.distance_to(a + ab * tt)
				if d >= r:
					continue
				var f := 1.0 - d / r
				f = f * f * (0.7 + 0.3 * f)
				var i := (y * w + x) * 3
				buf[i] += cr * f
				buf[i + 1] += cg * f
				buf[i + 2] += cb * f

	## The same map again, to paint on without touching this one.
	func copy() -> Map:
		var m := Map.new(rect, cell)
		m.buf = buf.duplicate()
		return m

	## Turn the light in a rect down to k of what it was: a deck under its own
	## hull gets little of the hall's lamps.
	func dim(r: Rect2, k: float):
		var a := ((r.position - rect.position) / cell).round()
		var b := ((r.end - rect.position) / cell).round()
		for y in range(maxi(0, int(a.y)), mini(h, int(b.y))):
			for x in range(maxi(0, int(a.x)), mini(w, int(b.x))):
				var i := (y * w + x) * 3
				buf[i] *= k
				buf[i + 1] *= k
				buf[i + 2] *= k

	## Bake the painted light into a texture.
	func texture() -> ImageTexture:
		if tex != null:
			return tex
		var bytes := PackedByteArray()
		bytes.resize(w * h * 4)
		bytes.fill(255)
		for i in range(buf.size()):
			# soft shoulder so overlapping pools never clip hard
			var v := buf[i]
			v = v / (1.0 + v * 0.25)
			bytes[i + i / 3] = clampi(int(v / RANGE * 255.0 + 0.5), 0, 255)
		img = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
		tex = ImageTexture.create_from_image(img)
		return tex

	## Paint a rect of the texture again after dim() on a map already in use.
	func touch_up(r: Rect2):
		if tex == null:
			return
		var a := ((r.position - rect.position) / cell).round()
		var b := ((r.end - rect.position) / cell).round()
		for y in range(maxi(0, int(a.y)), mini(h, int(b.y))):
			for x in range(maxi(0, int(a.x)), mini(w, int(b.x))):
				var i := (y * w + x) * 3
				var c := Color(0, 0, 0)
				for j in range(3):
					c[j] = minf(1.0, buf[i + j] / (1.0 + buf[i + j] * 0.25) / RANGE)
				img.set_pixel(x, y, c)
		tex.update(img)

	## Light a voxel material with this map (call before Voxel.Baked bakes:
	## it copies the material).
	func apply(mat: ShaderMaterial, k := -1.0):
		if k < 0.0:
			k = float(mat.get_meta("interior_k", 1.0))
		mat.set_shader_parameter("lightmap", texture())
		mat.set_shader_parameter("lightmap_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
		mat.set_shader_parameter("lightmap_k", k * RANGE)
		mat.set_shader_parameter("room_lights", true)

	## Brightness of the map at a world point (tests, and placing props).
	func at(p: Vector2) -> Color:
		var c := ((p - rect.position) / cell).floor()
		if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
			return Color(0, 0, 0)
		var i := (int(c.y) * w + int(c.x)) * 3
		return Color(buf[i], buf[i + 1], buf[i + 2])
