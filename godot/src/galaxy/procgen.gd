extends RefCounted
## Seeded pixel-art generators for asteroids, planets and space backdrops.
## Every output is quantised to a small palette with ordered dithering so it
## matches the hand-drawn sprites (one shared light direction: upper left).

const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LIGHT := Vector3(-0.55, -0.6, 0.58)
const ROCK_SIZES := [10, 14, 18, 22, 28, 34, 42, 52, 64, 80, 100, 128, 160] # sprite diameters (px)
const SHAPES := 8

static func dither(x: int, y: int) -> float:
	return (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0

## Quantise a 0..1 value into n bands with ordered dithering.
static func band(v: float, n: int, x: int, y: int) -> int:
	var f := clampf(v, 0.0, 0.999) * n
	var i := int(f)
	if f - i > dither(x, y):
		i += 1
	return clampi(i, 0, n - 1)

static func ramp(cols: Array, v: float, x: int, y: int) -> Color:
	return cols[band(v, cols.size(), x, y)]

static func size_class(radius: float) -> int:
	var d := radius
	var best := 0
	for i in range(ROCK_SIZES.size()):
		if absf(ROCK_SIZES[i] - d) < absf(ROCK_SIZES[best] - d):
			best = i
	return best

## Radius profile of an asteroid outline (0..1 of the sprite radius).
static func _profile(seed_v: int, ang: float) -> float:
	var r := 0.8
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + 13
	for k in range(2, 7):
		r += rng.randf_range(-0.12, 0.12) / (k * 0.55) * cos(k * ang + rng.randf() * TAU)
	return clampf(r, 0.55, 0.98)

## Base rock tones by planet environment.
const ROCK_TONES := {
	"temperate": ["#2b2a30", "#4a4750", "#6d6873", "#958f99", "#bdb6bf"],
	"volcanic": ["#1e1416", "#3b2525", "#5c3a33", "#82553f", "#a9765a"],
	"frozen": ["#2d3e52", "#4f6a85", "#7c9ab4", "#aac6db", "#dcecf5"],
	"crystalline": ["#241c33", "#3d3052", "#5c4a75", "#7f6c99", "#a693bb"],
	"gas": ["#2e2a26", "#4d463d", "#6f6656", "#958a73", "#bcb093"],
	"rogue": ["#15171e", "#272a35", "#3c4150", "#555c6e", "#737b8e"],
	"metallic": ["#2c261c", "#4e4330", "#766548", "#9e8962", "#c8b383"],
	"anomalous": ["#1c1226", "#33213f", "#4d3159", "#6a4677", "#8d6399"],
	"desert": ["#33241a", "#58402b", "#7d5c3d", "#a47e54", "#c9a571"],
	"ocean": ["#1f2c38", "#33485a", "#4e6a80", "#7290a6", "#9fbccd"],
	"toxic": ["#1f2418", "#363f26", "#515c34", "#707c47", "#949f62"],
	"magnetic": ["#1a1d2e", "#2c3150", "#434a73", "#5f6896", "#838cb8"],
}

## Generate an asteroid sprite. cat = mineral category of the primary ore.
static func rock(shape: int, sc: int, primary: Color, cat: String, secondary: Color, tone: String, rare: bool) -> Image:
	var d: int = ROCK_SIZES[sc]
	var img := Image.create(d + 4, d + 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tones: Array = []
	for t in ROCK_TONES.get(tone, ROCK_TONES["temperate"]):
		tones.append(Color(t))
	if cat == "ice" or cat == "gas":
		tones = [Color("#34506b"), Color("#5a83a3"), Color("#8db4cf"), Color("#bcdbee"), Color("#eaf7ff")]
	var noise := FastNoiseLite.new()
	noise.seed = shape * 131 + sc
	noise.frequency = 0.09 * 24.0 / d
	noise.fractal_octaves = 3
	var vein := FastNoiseLite.new()
	vein.seed = shape * 71 + 5
	vein.frequency = 0.07 * 24.0 / d
	vein.fractal_octaves = 2
	var spot := FastNoiseLite.new()
	spot.seed = shape * 53 + 11
	spot.frequency = 0.32 * 24.0 / d
	var rng := RandomNumberGenerator.new()
	rng.seed = shape * 977 + sc * 31
	var craters: Array = []
	for i in range(1 + d / 16):
		craters.append([Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * d * 0.5, rng.randf_range(0.08, 0.2) * d])
	var c := Vector2(d / 2.0 + 2, d / 2.0 + 2)
	var R := d / 2.0
	var mask := {}
	for y in range(d + 4):
		for x in range(d + 4):
			var p := Vector2(x + 0.5, y + 0.5) - c
			var ang := p.angle()
			var edge := _profile(shape, ang) * R
			var dist := p.length()
			if dist > edge:
				continue
			mask[Vector2i(x, y)] = true
			var nx := p.x / R
			var ny := p.y / R
			var nz := sqrt(maxf(0.05, 1.0 - minf(1.0, (dist / edge) * (dist / edge))))
			var n := noise.get_noise_2d(x, y)
			var nrm := Vector3(nx + n * 0.5, ny + n * 0.5, nz).normalized()
			var lit := clampf(nrm.dot(LIGHT.normalized()) * 0.75 + 0.35 + n * 0.25, 0.0, 1.0)
			for cr in craters:
				var cd: float = p.distance_to(cr[0])
				if cd < cr[1]:
					var q: float = cd / cr[1]
					var side: float = (p - cr[0]).normalized().dot(Vector2(LIGHT.x, LIGHT.y).normalized())
					lit += (0.25 if side > 0 else -0.25) * q - 0.12 * (1.0 - q)
			var col := ramp(tones, lit, x, y)
			# mineral surface treatment
			var v := vein.get_noise_2d(x, y)
			var ridge := 1.0 - absf(v)
			var sp := spot.get_noise_2d(x, y)
			match cat:
				"metal":
					if sp > 0.42:
						col = primary.darkened(0.3) if lit < 0.5 else primary
						if sp > 0.6 and lit > 0.55:
							col = primary.lightened(0.55)
				"precious":
					if ridge > 0.9:
						col = primary if lit > 0.3 else primary.darkened(0.45)
						if ridge > 0.97 and dither(x, y) > 0.6:
							col = Color.WHITE
				"crystal":
					if v > 0.38:
						col = primary.lightened((v - 0.38) * 1.2) if lit > 0.45 else primary.darkened(0.3)
				"ice", "gas":
					if v > 0.25:
						col = primary.lerp(Color.WHITE, 0.15 + lit * 0.45)
				"exotic":
					if ridge > 0.88:
						col = primary.lightened(0.3 * lit)
					elif ridge > 0.8:
						col = primary.darkened(0.5)
				"radioactive":
					if sp > 0.5:
						col = primary.lightened(0.25)
					elif sp > 0.38:
						col = primary.darkened(0.35)
				_:
					if absf(v) < 0.04:
						col = col.lightened(0.12)
			if secondary.a > 0 and spot.get_noise_2d(x + 97, y - 53) > 0.55:
				col = secondary if lit > 0.4 else secondary.darkened(0.4)
			if rare and dist < R * 0.32 and sp > 0.1:
				col = Color("#fff3c4") if dither(x, y) > 0.5 else Color("#ffcf6a")
			img.set_pixel(x, y, col)
	# crystalline outcrops poke out past the silhouette
	if cat == "crystal" and d >= 16:
		for i in range(2 + d / 20):
			var a := rng.randf() * TAU
			var base := c + Vector2.from_angle(a) * _profile(shape, a) * R * 0.85
			var length := rng.randi_range(2, 3 + d / 12)
			for s in range(length):
				var q := base + Vector2.from_angle(a) * s
				var w := maxi(0, (length - s) / 2)
				for o in range(-w, w + 1):
					var pp := q + Vector2.from_angle(a + PI / 2) * o
					var pi := Vector2i(int(pp.x), int(pp.y))
					if pi.x >= 0 and pi.y >= 0 and pi.x < d + 4 and pi.y < d + 4:
						img.set_pixelv(pi, primary.lightened(0.35 if o < 0 else 0.0))
						mask[pi] = true
	_outline(img, mask, Color("#0c0f16"))
	return img

static func _outline(img: Image, mask: Dictionary, col: Color):
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			if mask.has(Vector2i(x, y)):
				continue
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if mask.has(Vector2i(x, y) + dv):
					img.set_pixel(x, y, col)
					break

## Damage overlay for a rock shape: stage 1..3. Returns [cracks, glints].
## Cracks are dark; glints are white and drawn modulated by the mineral colour
## so exposed veins show the ore inside.
static func cracks(shape: int, sc: int, stage: int) -> Array:
	var d: int = ROCK_SIZES[sc]
	var a := Image.create(d + 4, d + 4, false, Image.FORMAT_RGBA8)
	var b := Image.create(d + 4, d + 4, false, Image.FORMAT_RGBA8)
	a.fill(Color(0, 0, 0, 0))
	b.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = shape * 313 + sc * 17
	var c := Vector2(d / 2.0 + 2, d / 2.0 + 2)
	var R := d / 2.0
	var lines := stage * (1 + d / 24)
	for i in range(lines):
		var ang := rng.randf() * TAU
		var p := c + Vector2.from_angle(ang) * _profile(shape, ang) * R * 0.95
		var dir := (c - p).normalized().rotated(rng.randf_range(-0.6, 0.6))
		var length := R * (0.35 + 0.25 * stage) * rng.randf_range(0.6, 1.1)
		var s := 0.0
		while s < length:
			var q := Vector2i(int(p.x), int(p.y))
			if q.x >= 0 and q.y >= 0 and q.x < d + 4 and q.y < d + 4:
				a.set_pixelv(q, Color(0.03, 0.03, 0.05, 0.95))
				if stage >= 2 and rng.randf() < 0.45:
					var side: Vector2i = q + Vector2i(int(sign(dir.y)), int(-sign(dir.x)))
					if side.x >= 0 and side.y >= 0 and side.x < d + 4 and side.y < d + 4:
						b.set_pixelv(side, Color(1, 1, 1, 0.95))
			p += dir
			dir = dir.rotated(rng.randf_range(-0.5, 0.5))
			s += 1.0
	if stage >= 3:
		# chunks starting to break away: dark gaps near the rim
		for i in range(2 + d / 16):
			var ang := rng.randf() * TAU
			var p := c + Vector2.from_angle(ang) * _profile(shape, ang) * R * 0.8
			for k in range(3):
				var q := Vector2i(int(p.x) + rng.randi_range(-1, 1), int(p.y) + rng.randi_range(-1, 1))
				if q.x >= 0 and q.y >= 0 and q.x < d + 4 and q.y < d + 4:
					a.set_pixelv(q, Color(0.02, 0.02, 0.04, 1))
	return [a, b]

# ------------------------------------------------------------------ planets

const PLANET_PALETTES := {
	"temperate": {"deep": "#173a63", "sea": "#2a6b9c", "shore": "#4fa3c4", "land": ["#3d6b3e", "#5c8f4a", "#8fae5d", "#c7b97a"], "ice": "#e8f4f8", "cloud": "#f4fbff", "rim": "#7fd0ff"},
	"volcanic": {"crust": ["#1c1214", "#33201f", "#4d2d25", "#6e3f2c"], "lava": ["#ff5a1f", "#ffb347", "#fff0a0"], "cloud": "#5a4a4a", "rim": "#ff8a4a"},
	"frozen": {"ice": ["#5d86b0", "#8fb6d6", "#c3dcee", "#eef8ff"], "crack": "#3a5f8f", "cloud": "#ffffff", "rim": "#bdf0ff"},
	"crystalline": {"facets": ["#2e1f47", "#4b3270", "#734ca0", "#a274c8", "#d9a9f0"], "glow": ["#f0c0ff"], "rim": "#d79bff"},
	"gas": {"bands": ["#7a5038", "#a8764a", "#d4a96a", "#ecd29b", "#f6ead0"], "storm": "#c2563d", "rim": "#ffd9a0"},
	"rogue": {"crust": ["#151821", "#232838", "#353c52", "#4f5870"], "aurora": ["#58ffc4", "#8affea"], "rim": "#6b7da8"},
	"metallic": {"plates": ["#3d321f", "#6a5532", "#9c7f4a", "#c8a866", "#f0d99a"], "rim": "#ffe0a0"},
	"anomalous": {"swirl": ["#1d1030", "#3c1d5a", "#6a2c80", "#a8429c", "#e872b0"], "glow": ["#ff9ee0", "#ffe0f6"], "rim": "#ff8fd8"},
	"desert": {"dunes": ["#6b3d22", "#94582f", "#c07d44", "#e0a661", "#f4d08f"], "cloud": "#f7e3c0", "rim": "#ffc890"},
	"ocean": {"deep": "#0f2d5c", "sea": "#1d58a0", "shore": "#3e92d0", "land": ["#c9b98a", "#6e9e5a", "#4c7a44", "#2e5a3a"], "ice": "#e8f4f8", "cloud": "#ffffff", "rim": "#8fd8ff"},
	"toxic": {"bands": ["#2c3618", "#4c5a20", "#7b8a2a", "#b4bf45", "#e2e87a"], "cloud": "#d0e060", "rim": "#c8ff60"},
	"magnetic": {"crust": ["#1a1f3d", "#2b3466", "#3f4d8f", "#5f72b8"], "aurora": ["#7a8cff", "#c08aff", "#f0c0ff"], "rim": "#9fa8ff"},
}

static func _cols(a: Array) -> Array:
	var out: Array = []
	for s in a:
		out.append(Color(s))
	return out

## Returns {base: Image, lights: Image (city lights), glow: Image (lava/aurora)}.
static func planet(kind: String, seed_v: int, size: int, tint: Color = Color.TRANSPARENT) -> Dictionary:
	var pal: Dictionary = PLANET_PALETTES.get(kind, PLANET_PALETTES["temperate"])
	var base := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var lights := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var glow := Image.create(size, size, false, Image.FORMAT_RGBA8)
	base.fill(Color(0, 0, 0, 0))
	lights.fill(Color(0, 0, 0, 0))
	glow.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 1.6
	n.fractal_octaves = 5
	var n2 := FastNoiseLite.new()
	n2.seed = seed_v + 99
	n2.frequency = 2.6
	n2.fractal_octaves = 3
	var cell := FastNoiseLite.new()
	cell.seed = seed_v + 7
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.frequency = 3.2
	cell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var R := size / 2.0 - 3
	var c := Vector2(size / 2.0, size / 2.0)
	var light := LIGHT.normalized()
	var storm := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
	var rim := Color(pal.get("rim", "#9fd0ff"))
	for y in range(size):
		for x in range(size):
			var p := (Vector2(x + 0.5, y + 0.5) - c) / R
			var dd := p.length_squared()
			if dd > 1.0:
				# atmospheric glow halo
				var dist := sqrt(dd)
				if dist < 1.0 + 3.0 / R and kind != "rogue":
					var a := 1.0 - (dist - 1.0) * R / 3.0
					if 0.5 < a * 0.8:
						base.set_pixel(x, y, Color(rim, 0.55 * a))
				continue
			var z := sqrt(1.0 - dd)
			var nrm := Vector3(p.x, p.y, z)
			var lit := clampf(nrm.dot(light) * 0.9 + 0.25, 0.0, 1.0)
			var h := n.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
			var h2 := n2.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
			var col := Color.BLACK
			var is_land := false
			match kind:
				"temperate", "ocean":
					var sea := 0.52 if kind == "temperate" else 0.64
					if absf(p.y) > 0.86 - h * 0.12:
						col = Color(pal.ice)
					elif h < sea - 0.08:
						col = Color(pal.deep)
					elif h < sea:
						col = Color(pal.sea) if h < sea - 0.025 else Color(pal.shore)
					else:
						col = _flat(_cols(pal.land), (h - sea) / (1.0 - sea) * 1.6 + h2 * 0.2, x, y)
						is_land = true
					if h2 > 0.62 and 0.5 < (h2 - 0.62) * 5.0:
						col = Color(pal.cloud)
				"volcanic":
					col = _flat(_cols(pal.crust), h * 0.9 + h2 * 0.2, x, y)
					var crack := absf(n2.get_noise_3d(p.x * 1.4, p.y * 1.4, z * 1.4))
					if crack < 0.05:
						glow.set_pixel(x, y, _flat(_cols(pal.lava), 1.0 - crack * 20.0, x, y))
						col = Color(pal.lava[0])
					if h > 0.72:
						col = Color(pal.cloud) if 0.5 < 0.5 else col
					is_land = h > 0.4
				"frozen":
					col = _flat(_cols(pal.ice), h * 0.8 + 0.25, x, y)
					if absf(n2.get_noise_3d(p.x, p.y, z)) < 0.035:
						col = Color(pal.crack)
					is_land = h > 0.5
				"crystalline":
					var cv := cell.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
					col = _flat(_cols(pal.facets), cv * 0.7 + h * 0.4, x, y)
					if cv > 0.92 and lit > 0.5:
						glow.set_pixel(x, y, Color(pal.glow[0]))
					is_land = true
				"gas", "toxic":
					var warp := n.get_noise_3d(p.x * 0.6, p.y * 2.0, z) * 0.18
					var bandv := sin((p.y + warp) * (9.0 + rng.randf() * 0.0)) * 0.5 + 0.5
					col = _flat(_cols(pal.bands), bandv * 0.75 + h2 * 0.3, x, y)
					if kind == "gas" and (p - storm).length() < 0.16 * (1.0 + warp):
						col = Color(pal.storm).lightened(0.15 if h2 > 0.5 else 0.0)
					if kind == "toxic" and h2 > 0.6 and 0.5 < 0.6:
						col = Color(pal.cloud)
				"rogue", "magnetic":
					col = _flat(_cols(pal.crust), h, x, y)
					if absf(p.y) > 0.62 and h2 > 0.45:
						var aur: Array = _cols(pal.aurora)
						glow.set_pixel(x, y, aur[int(h2 * 10) % aur.size()])
					is_land = true
				"metallic":
					var cv := cell.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
					col = _flat(_cols(pal.plates), cv * 0.6 + h * 0.4, x, y)
					if absf(cv - 0.5) < 0.02:
						col = col.darkened(0.4)
					is_land = true
				"anomalous":
					var sw := n.get_noise_3d(p.x + h2 * 0.6, p.y - h2 * 0.6, z)
					col = _flat(_cols(pal.swirl), sw * 0.5 + 0.5, x, y)
					if absf(sw) < 0.03:
						glow.set_pixel(x, y, Color(pal.glow[0]))
					is_land = true
				"desert":
					var dune := sin((p.x * 3.0 + h * 4.0)) * 0.5 + 0.5
					col = _flat(_cols(pal.dunes), dune * 0.5 + h * 0.5, x, y)
					if h2 > 0.7 and 0.5 < 0.4:
						col = Color(pal.cloud)
					is_land = true
			if tint.a > 0:
				col = col.lerp(tint, 0.18)
			# terminator lighting with dithered night side
			var shade := clampi(int(lit * 5.0 + 0.35), 0, 4)
			col = col.darkened([0.72, 0.5, 0.28, 0.1, 0.0][shade])
			if z < 0.22 and lit > 0.3:
				col = col.lerp(rim, 0.35)
			base.set_pixel(x, y, col)
			if is_land and lit < 0.55 and rng.randf() < 0.07:
				lights.set_pixel(x, y, Color("#ffd27a") if rng.randf() < 0.7 else Color("#fff2c8"))
	return {"base": base, "lights": lights, "glow": glow}

static func _flat(cols: Array, v: float, _x: int, _y: int) -> Color:
	return cols[clampi(int(clampf(v, 0.0, 0.999) * cols.size()), 0, cols.size() - 1)]

## Planetary ring sprite (drawn as two halves around the planet).
static func ring(size: int, seed_v: int, col: Color) -> Image:
	var w := size * 2
	var h := size
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var bands: Array = []
	for i in range(24):
		bands.append(rng.randf())
	var c := Vector2(w / 2.0, h / 2.0)
	for y in range(h):
		for x in range(w):
			var p := Vector2(x + 0.5, y + 0.5) - c
			var e := Vector2(p.x / (w * 0.5), p.y / (h * 0.5 * 0.32)).length()
			if e < 0.62 or e > 0.98:
				continue
			var t := (e - 0.62) / 0.36
			var bv: float = bands[int(t * 23.0)]
			if bv < 0.25:
				continue
			var a := 0.35 + bv * 0.6
			var cc := col.darkened(0.3 * (1.0 - bv))
			if p.y < 0:
				cc = cc.darkened(0.2)
			if dither(x, y) < a:
				img.set_pixel(x, y, Color(cc, 0.9))
	return img

## Nebula backdrop for a star system.
static func nebula(cols: Array, seed_v: int, w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 0.012
	n.fractal_octaves = 5
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 40.0
	var n2 := FastNoiseLite.new()
	n2.seed = seed_v + 3
	n2.frequency = 0.02
	n2.fractal_octaves = 3
	for y in range(h):
		for x in range(w):
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			var u := n2.get_noise_2d(x, y) * 0.5 + 0.5
			var edge := minf(minf(x, w - x), minf(y, h - y)) / 40.0
			v *= clampf(edge, 0.0, 1.0)
			if v < 0.42:
				continue
			var idx := band((v - 0.42) / 0.4, 3, x, y)
			var col: Color = cols[clampi(idx, 0, cols.size() - 1)]
			col = col.lerp(cols[(idx + 1) % cols.size()], u * 0.4)
			var a := clampf((v - 0.42) * 2.2, 0.0, 0.85)
			if dither(x, y) < a * 1.3:
				img.set_pixel(x, y, Color(col, a))
	return img

## Small spiral galaxy sprite for distant backdrop.
static func galaxy(seed_v: int, size: int, col: Color) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var c := Vector2(size / 2.0, size / 2.0)
	var tilt := rng.randf_range(0.35, 0.8)
	for i in range(size * 14):
		var arm := i % 2
		var t := rng.randf()
		var ang := t * 5.0 + arm * PI + rng.randf_range(-0.3, 0.3)
		var r := t * size * 0.46
		var p := c + Vector2(cos(ang) * r, sin(ang) * r * tilt)
		var q := Vector2i(int(p.x), int(p.y))
		if q.x < 0 or q.y < 0 or q.x >= size or q.y >= size:
			continue
		var a := (1.0 - t) * 0.9
		img.set_pixelv(q, Color(col.lerp(Color.WHITE, 1.0 - t), a))
	for y in range(-2, 3):
		for x in range(-2, 3):
			if absi(x) + absi(y) <= 2:
				img.set_pixel(int(c.x) + x, int(c.y) + y, Color(1, 0.95, 0.85, 1.0 - (absi(x) + absi(y)) * 0.3))
	return img
