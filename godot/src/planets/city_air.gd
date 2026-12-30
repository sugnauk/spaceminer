extends RefCounted
## A capital city seen from high up: a small picture painted from the same
## outline, streets, river and districts you walk (city_form.gd), laid on the
## ground under your ship on the way down and up (descent.gd,
## descent_view.gdshader). One tile of the city is PX pixels.

const Form := preload("res://src/planets/city_form.gd")
const PX := 2
const KM := 0.021                   # one tile, seen from the air (stretched: you can make it out from orbit)

## Liquids by liquid.gd kind (what fills the river, moat or sea).
const LIQ := {0: Color("#0f3a5c"), 1: Color("#12415f"), 2: Color("#3a4428"), 4: Color("#2c4a66"), 5: Color("#7a2c10"), 7: Color("#7c4fd0")}
const ROOF := {"neon": Color("#262a3d"), "rust": Color("#3a2a26"), "hive": Color("#3a1c28"), "ice": Color("#55677a"), "glass": Color("#33304f"), "sand": Color("#5d4a34")}
const LIT := {"neon": [Color("#58e0ff"), Color("#ff6ad0"), Color("#ffb45a")], "hive": [Color("#ffb25a"), Color("#b99cff"), Color("#ff7a2a")], "rust": [Color("#ff8a3a"), Color("#ffc46a"), Color("#ff5a3a")], "ice": [Color("#bff0ff"), Color("#ffd9a0"), Color("#7cc8ff")],
	"glass": [Color("#c79bff"), Color("#7ce8ff"), Color("#ff9be8")], "sand": [Color("#ffc46a"), Color("#ffe2a8"), Color("#5ad8e0")]}
const GLOW := {"port": Color("#8a8f9c"), "market": Color("#ff5ab4"), "show": Color("#4cc4f0"), "food": Color("#ffb45a")}

static func size_km(site: Dictionary) -> Vector2:
	var form: Dictionary = Form.of(site)
	return Vector2(Form.width(form), Form.H) * KM

static func _own(form: Dictionary) -> Dictionary:
	return Form.kit(str(form.own)).ground() if form.has("own") else {}

static func at_sea(site: Dictionary) -> bool:
	return bool(Form.of(site).get("sea", false))

static func paint(site: Dictionary) -> Image:
	var form: Dictionary = Form.of(site)
	var ar := Form.areas(form)
	var W := Form.width(form)
	var H: int = Form.H
	var ins := Form.mask(form, W)
	var own := _own(form)                  # a city with streets of its own
	var street: PackedByteArray = own.open if not own.is_empty() else Form._streets(form, ar, ins, W)
	# how near the city a tile is, 0..1, for the sea or moat and its glow
	var near := Image.create_from_data(W, H, false, Image.FORMAT_L8, _white(ins))
	var reach := 26 if form.get("sea", false) else 12
	near.resize(maxi(2, W / reach), maxi(2, H / reach), Image.INTERPOLATE_BILINEAR)
	near.resize(W, H, Image.INTERPOLATE_CUBIC)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site.get("seed", 1)) ^ 0x3a1
	var roof: Color = ROOF[str(form.look)]
	var lit: Array = LIT[str(form.look)]
	var liq: Color = LIQ.get(int(form.liquid), LIQ[0])
	var wet := bool(form.get("sea", false)) or int(form.get("moat", 0)) > 0
	var img := Image.create(W * PX, H * PX, false, Image.FORMAT_RGBA8)
	for y in range(H):
		for x in range(W):
			var i := y * W + x
			var c := roof
			var spark := 0.0
			if ins[i] == 0 and street[i] == 0:
				var k := near.get_pixel(x, y).r
				if wet and k > 0.02:
					img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), Color(liq, smoothstep(0.02, 0.2, k)))
				continue
			if not own.is_empty() and (street[i] == 1 or int(own.surf[i]) == Form.SURF_RIVER):
				c = _paving(own, i, x, y, ar, liq)
				spark = 0.06 if street[i] == 1 else 0.0
			elif street[i] == 1:
				c = Color("#e8b070").lerp(lit[0], 0.35) * (0.62 if (x + y) % 3 != 0 else 0.95)
			else:
				# blocks of housing, a shade each, lit windows on them
				var b := hash(Vector2i(x / 5, y / 4)) % 100
				c = roof * (0.7 + 0.006 * float(b))
				if x % 5 == 0 or y % 4 == 0:
					c = roof * 0.45
				spark = 0.3
				if y < 9:
					c = lit[b % 3] * 0.5           # the skyline towers
			for px in range(PX):
				for py in range(PX):
					var q := c
					if spark > 0.0 and rng.randf() < spark:
						q = (lit[rng.randi() % 3] as Color) * rng.randf_range(0.6, 1.0)
					img.set_pixel(x * PX + px, y * PX + py, Color(q, 1.0))
	if not own.is_empty():
		var plan = Form.kit(str(form.own))
		for i in range(plan.PADS.size()):
			_pad(img, plan.DOCKS + Vector2(plan.PADS[i][0], plan.PADS[i][1]), 7 if i < 12 else 11)
		_rail(img, ins, W, int(plan.LINE))
		return img
	for r in Form._river(form, ar, W):
		_water(img, r, liq, ins, W)
	for a in ar:
		_district(img, a, liq, lit, rng)
	# the train line along the back
	_rail(img, ins, W, 10)
	return img

static func _rail(img: Image, ins: PackedByteArray, W: int, y: int):
	for x in range(W):
		if ins[(y + 1) * W + x] == 1:
			img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), Color("#e8f4ff") if x % 4 < 3 else Color("#5a6a80"))

## The open ground of a city with streets of its own: its district's light,
## brighter the higher it lies, a lit line along every wall and stair.
static func _paving(own: Dictionary, i: int, x: int, y: int, ar: Array, liq: Color) -> Color:
	if int(own.surf[i]) == Form.SURF_RIVER:
		return liq * 1.3
	var d := "market"
	for a in ar:
		if x >= a.r.position.x:
			d = str(a.d)
	var glow: Color = GLOW[d]
	var W: int = own.lv.size() / Form.H
	if own.ramp[i] != 0:
		return Color("#ffd98a")
	if y > 0 and int(own.lv[i - W]) > int(own.lv[i]):
		return glow.lightened(0.15)
	return glow.darkened(0.74 - 0.08 * int(own.lv[i]) + 0.05 * ((x / 5 + y / 5) % 2))

static func _pad(img: Image, at: Vector2, r: int):
	var c := Vector2i(at * PX)
	var k := r * PX
	for y in range(-k, k + 1):
		for x in range(-k, k + 1):
			var d := Vector2(x, y).length()
			if d <= float(k):
				img.set_pixelv(c + Vector2i(x, y), Color("#ffd45a") if d > float(k) - 2.5 else Color("#4a4d58"))

static func _white(ins: PackedByteArray) -> PackedByteArray:
	var out := ins.duplicate()
	for i in range(out.size()):
		out[i] = out[i] * 255
	return out

## Rivers: over the city and a little way out into the country.
static func _water(img: Image, r: Rect2i, liq: Color, ins: PackedByteArray, W: int):
	for y in range(maxi(0, r.position.y), mini(Form.H, r.end.y)):
		for x in range(maxi(0, r.position.x), mini(W, r.end.x)):
			var a := 1.0 if ins[y * W + x] == 1 else 0.8
			img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), Color(liq, a))

static func _district(img: Image, a: Dictionary, liq: Color, lit: Array, rng: RandomNumberGenerator):
	var r: Rect2i = a.r
	var glow: Color = GLOW[str(a.d)]
	var from := r.position + Vector2i(2, 14)
	var port := str(a.d) == "port"
	# roofs, stalls and lanes in the district's own light, terrace by terrace
	for y in range(from.y, r.end.y - 2):
		for x in range(from.x, r.end.x - 2):
			var b := hash(Vector2i(x / 6, y / 5)) % 100
			var c := glow.darkened(0.8 if port else 0.62 + 0.0025 * float(b))
			if (y - from.y) % 13 == 0:
				c = glow.darkened(0.35)
			elif not port and (x % 6 == 0 or y % 5 == 0):
				c = glow.darkened(0.82)
			for px in range(PX):
				for py in range(PX):
					var q := c
					if rng.randf() < (0.03 if port else 0.16):
						q = glow if rng.randf() < 0.5 else (lit[rng.randi() % 3] as Color)
					img.set_pixel(x * PX + px, y * PX + py, Color(q, 1.0))
	if port:
		# the same fourteen pads (city_gen.gd): two rows of six, two large
		for i in range(14):
			var at := Vector2(17.5 + 22.0 * (i % 6), 58.5 + 22.0 * (i / 6)) if i < 12 else Vector2(166.0, 60.0 + 27.0 * (i - 12))
			_pad(img, at + Vector2(r.position), 7 if i < 12 else 11)
	if str(a.d) == "market":
		img.fill_rect(Rect2i(Vector2i(r.position.x, Form.RIVER.x) * PX, Vector2i(r.size.x, Form.RIVER.y - Form.RIVER.x) * PX), Color(liq, 1.0))
