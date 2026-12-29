extends RefCounted
## Planet palettes, rock size classes and the smooth galaxy-map planet
## thumbnails. Shared by the HD planet renderer, the planet view and the map.

const LIGHT := Vector3(-0.55, -0.6, 0.58)
const ROCK_SIZES := [10, 14, 18, 22, 28, 34, 42, 52, 64, 80, 100, 128, 160] # rock size classes (diameter in world units)

## Nearest rock size class for a collision radius.
static func size_class(radius: float) -> int:
	var best := 0
	for i in range(ROCK_SIZES.size()):
		if absf(ROCK_SIZES[i] - radius) < absf(ROCK_SIZES[best] - radius):
			best = i
	return best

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
	"toxic": {"bands": ["#2c3618", "#4c5a20", "#7b8a2a", "#b4bf45", "#e2e87a"], "cloud": "#c4c98a", "rim": "#b4d968"},
	"magnetic": {"crust": ["#1a1f3d", "#2b3466", "#3f4d8f", "#5f72b8"], "aurora": ["#7a8cff", "#c08aff", "#f0c0ff"], "rim": "#9fa8ff"},
}

static func _cols(a: Array) -> Array:
	var out: Array = []
	for s in a:
		out.append(Color(s))
	return out

## Smooth blend along a palette (no banding or dithering).
static func _ramp(cols: Array, v: float) -> Color:
	var n := cols.size()
	if n == 1:
		return cols[0]
	var t := clampf(v, 0.0, 1.0) * (n - 1)
	var i := mini(int(t), n - 2)
	return (cols[i] as Color).lerp(cols[i + 1], t - i)

## A small, smooth, anti-aliased planet for the galaxy map: soft lighting and
## terminator, blended surface colours, an atmosphere rim and a soft halo.
## Rendered at twice the size and filtered down so edges stay clean.
static func planet_thumb(kind: String, seed_v: int, size: int, tint: Color = Color.TRANSPARENT) -> Image:
	var pal: Dictionary = PLANET_PALETTES.get(kind, PLANET_PALETTES["temperate"]).duplicate()
	for k in pal:                    # read the colour codes once, not for every pixel
		pal[k] = _cols(pal[k]) if pal[k] is Array else Color(pal[k])
	var s2 := size * 2
	var img := Image.create(s2, s2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 1.4
	n.fractal_octaves = 4
	var n2 := FastNoiseLite.new()
	n2.seed = seed_v + 99
	n2.frequency = 2.4
	n2.fractal_octaves = 3
	var R := s2 / 2.0 - 5.0
	var c := Vector2(s2 / 2.0, s2 / 2.0)
	var light := LIGHT.normalized()
	var rim := Color(pal.get("rim", "#9fd0ff"))
	var halo := 5.0 if kind != "rogue" else 0.0
	for y in range(s2):
		for x in range(s2):
			var p := (Vector2(x + 0.5, y + 0.5) - c) / R
			var dist := p.length()
			if dist > 1.0:
				if halo > 0.0 and dist < 1.0 + halo / R:
					var a := 1.0 - (dist - 1.0) * R / halo
					img.set_pixel(x, y, Color(rim, 0.45 * a * a))
				continue
			var z := sqrt(maxf(0.0, 1.0 - dist * dist))
			var nrm := Vector3(p.x, p.y, z)
			var h := n.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
			var h2 := n2.get_noise_3d(p.x, p.y, z) * 0.5 + 0.5
			var col: Color
			match kind:
				"temperate", "ocean":
					var sea := 0.52 if kind == "temperate" else 0.64
					if h < sea:
						col = Color(pal.deep).lerp(Color(pal.shore), smoothstep(sea - 0.16, sea, h))
					else:
						col = _ramp(pal.land, (h - sea) / (1.0 - sea) * 1.5 + h2 * 0.15)
					var cap := smoothstep(0.78, 0.9, absf(p.y) + h * 0.08)
					col = col.lerp(Color(pal.ice), cap)
					col = col.lerp(Color(pal.cloud), smoothstep(0.6, 0.75, h2) * 0.8)
				"volcanic":
					col = _ramp(pal.crust, h * 0.9 + h2 * 0.2)
					var crack := absf(n2.get_noise_3d(p.x * 1.4, p.y * 1.4, z * 1.4))
					col = col.lerp(Color(pal.lava[1]), (1.0 - smoothstep(0.0, 0.06, crack)) * 0.9)
				"frozen":
					col = _ramp(pal.ice, h * 0.8 + 0.25)
					col = col.lerp(Color(pal.crack), (1.0 - smoothstep(0.0, 0.04, absf(n2.get_noise_3d(p.x, p.y, z)))) * 0.7)
				"crystalline":
					col = _ramp(pal.facets, h * 0.7 + h2 * 0.4)
				"toxic":
					# acid seas between dark, stained land
					col = _ramp([Color("#1f4a26"), Color("#5f8f34"), Color("#c9d66a")], h / 0.5) if h < 0.5 else _ramp([Color("#4c5a20"), Color("#4a3a20"), Color("#74502a"), Color("#6b3a55")], (h - 0.5) * 2.4 + (h2 - 0.5) * 0.8)
					col = col.lerp(Color(pal.cloud), smoothstep(0.62, 0.78, h2) * 0.6)
				"gas":
					var warp := n.get_noise_3d(p.x * 0.6, p.y * 2.0, z) * 0.18
					col = _ramp(pal.bands, (sin((p.y + warp) * 9.0) * 0.5 + 0.5) * 0.75 + h2 * 0.25)
				"rogue", "magnetic":
					col = _ramp(pal.crust, h)
					var aur: Array = pal.aurora
					col = col.lerp(aur[0], smoothstep(0.6, 0.8, absf(p.y)) * smoothstep(0.4, 0.6, h2) * 0.6)
				"metallic":
					col = _ramp(pal.plates, h * 0.7 + h2 * 0.3)
				"anomalous":
					col = _ramp(pal.swirl, n.get_noise_3d(p.x + h2 * 0.6, p.y - h2 * 0.6, z) * 0.5 + 0.5)
				"desert":
					col = _ramp(pal.dunes, (sin(p.x * 3.0 + h * 4.0) * 0.5 + 0.5) * 0.5 + h * 0.5)
				_:
					col = Color(0.5, 0.5, 0.55)
			if tint.a > 0:
				col = col.lerp(tint, 0.18)
			# soft lighting: smooth terminator, faint night side, rim glow on the limb
			var lit := smoothstep(-0.25, 0.65, nrm.dot(light))
			col = col.darkened(0.82 * (1.0 - lit))
			col = col.lerp(rim, pow(1.0 - z, 3.0) * 0.6 * (0.3 + 0.7 * lit))
			# anti-aliased edge
			col.a = clampf((1.0 - dist) * R, 0.0, 1.0)
			img.set_pixel(x, y, col)
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return img
