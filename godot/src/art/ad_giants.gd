extends RefCounted
## The giant adverts of the capitals, one design for each kind of city
## (planets/city_form.gd FORMS): parts from art/voxel/pipeline/ad_giants.py
## round a painted banner (banners.gd) or a live hologram (ad_holo.gd), with
## their flames and light. planets/city_adverts.gd says where they stand and
## what they show; surface.gd draws them each frame with draw().
##
## A giant is {kind, p (its foot)} and pic or pics (banners `wide` across), or
## model, name, line, col (a hologram): ad_picks.gd giant().

const Banners := preload("res://src/art/banners.gd")
const Holo := preload("res://src/art/ad_holo.gd")
const Blasts := preload("res://src/art/blasts.gd")
const V := 1.5                   # a voxel, world units
const REACH := Vector2(190, 290) # half its width, and how far up the screen it goes
const NONE := Color(0, 0, 0, 1)
const RIM := 128.0               # how high a blast stack's rim is, voxels (forge_stack, 166 less CUT)
## The form of a city -> the kind it has. Meridian has pieces of its own.
const OF_FORM := {"crater": "forge", "spire": "prism", "dome": "frost", "fort": "pavise", "island": "crane", "isles": "ribs", "moon": "globe", "river": "mast"}
## What each kind shows. room: a banner that fits it, `of` them; hue: from, to,
## the colour of its tubes; not: kinds it never takes; else: when none fits. Or
## holo: a hologram of a ship.
const SHOWS := {
	"forge": {"room": Vector2(130, 214), "hue": [-0.06, 0.13], "not": "food", "else": ["shop_guns", "gun_cinderjaw"]},
	"prism": {"holo": true},
	"frost": {"room": Vector2(124, 182), "hue": [0.38, 0.80], "else": ["shop_pharmacy", "shop_threads", "food_brew"]},
	"pavise": {"room": Vector2(234, 150), "else": ["ship_warhammer", "ship_culverin"]},
	"crane": {"room": Vector2(212, 134), "else": ["ship_packhorse", "ship_nightjar"]},
	"ribs": {"room": Vector2(118, 164), "hue": [-0.12, 0.12], "not": "food", "else": ["shop_guns", "shop_decor"]},
	"globe": {"holo": true},
	"mast": {"room": Vector2(188, 120), "of": 2, "else": ["ship_albatross", "ship_nightjar"]}}

static var words := {}           # a caption -> its picture

static func draw(v, a: Dictionary, lift: float, t: float):
	match str(a.kind):
		"forge": _forge(v, a, lift, t)
		"prism": _prism(v, a, lift, t)
		"frost": _frost(v, a, lift, t)
		"pavise": _pavise(v, a, lift, t)
		"crane": _crane(v, a, lift, t)
		"ribs": _ribs(v, a, lift, t)
		"globe": _globe(v, a, lift, t)
		"mast": _mast(v, a, lift, t)

static func _light(v, p: Vector2, h: float, r: float, col: Color, k: float):
	v.add_light(p, h, r, col, k)

## Two blast stacks with a low fire in each, either side of a banner in iron.
static func _forge(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	var top := lift + 14.0 * V
	v.put("vx_ag_forge_base", p, 0.0, 1.0, NONE, lift, o - 2.0)
	v.put("vx_ag_forge_frame", p + Vector2(0, 2), 0.0, 1.0, NONE, top, o - 1.0)
	if str(a.pic) != "":
		Banners.hang(v, a.pic, p + Vector2(0, 5), top + 6.0 * V, float(a.wide), o)
	for s in [-1.0, 1.0]:
		var q := p + Vector2(s * 107.0, 0)
		v.put("vx_ag_forge_stack", q, 0.0, 1.0, NONE, top, o + 1.0)
		Blasts.flame(v, q, t + s * 0.4, 1.1, 0.0, top + RIM * V, o + 2.0)
		_light(v, q + Vector2(0, 40), lift + 60.0, 130.0, Color(1.0, 0.56, 0.26), 0.5 + 0.05 * sin(t * 5.0 + s * 2.0))
	_light(v, p + Vector2(0, 46), lift + 40.0, 230.0, Color(1.0, 0.72, 0.5), 0.75)

## A hologram as big as a real ship among crystals taller than houses.
static func _prism(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	v.put("vx_ag_prism_back", p + Vector2(0, -34), 0.0, 1.0, NONE, lift, o - 34.0)
	for s in [-1.0, 1.0]:
		v.put("vx_ag_prism_side", p + Vector2(s * 138.0, -20), 0.0 if s < 0.0 else PI, 1.0, NONE, lift, o - 20.0)
	v.put("vx_ag_prism_front", p, 0.0, 1.0, NONE, lift, o - 10.0)
	var bob := sin(t * 0.7 + p.x) * 4.0
	Holo.draw(v, a.model, p + Vector2(0, -6), lift + 150.0 + bob, 270.0, a.col, o + 1.0, t)
	caption(v, a, p + Vector2(0, 2), lift + 34.0 + bob * 0.4, o + 2.0)
	_light(v, p + Vector2(0, 24), lift + 60.0, 260.0, a.col, 1.2)
	for s in [-1.0, 1.0]:
		_light(v, p + Vector2(s * 135.0, 10), lift + 50.0, 150.0, Color("#b46cff") if s < 0.0 else Color("#3ddcff"), 0.9)

## Two lines of lettering in the air: the name, and what they say of it.
static func caption(v, a: Dictionary, p: Vector2, up: float, order: float):
	var t := letters(str(a.name), str(a.line), a.col)
	if t == null:
		return
	var size := t.get_size() * 1.15
	v.put_picture(t, Rect2(p - Vector2(size.x * 0.5, up * float(v.view_tan) + size.y), size), Rect2(Vector2.ZERO, t.get_size()), order)

static func letters(nm: String, line: String, col: Color) -> Texture2D:
	var key := nm + "|" + line + col.to_html()
	if words.has(key):
		return words[key]
	var Ads = load("res://src/art/adverts.gd")
	nm = Ads.plain(nm)
	line = Ads.plain(line)
	var w: int = maxi(Ads.width(nm, 21), Ads.width(line, 9)) + 6
	var c: Dictionary = Ads.canvas(w, 40)
	Ads.text(c, nm, 21, (w - Ads.width(nm, 21)) / 2, 3, "white")
	Ads.text(c, line, 9, (w - Ads.width(line, 9)) / 2, 29, "white")
	var im := Image.create_empty(w, 40, false, Image.FORMAT_RGBA8)
	var none: int = Ads.NONE
	for y in range(40):
		for x in range(w):
			if c.px[y * w + x] != none:
				im.set_pixel(x, y, col.lerp(Color.WHITE, 0.75))
				continue
			var near := false            # a rim of its own colour round every letter
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				near = near or (q.x >= 0 and q.y >= 0 and q.x < w and q.y < 40 and c.px[q.y * w + q.x] != none)
			if near:
				im.set_pixel(x, y, Color(col.darkened(0.45), 0.85))
	words[key] = ImageTexture.create_from_image(im)
	return words[key]

static func _banner(v, a: Dictionary, foot: Vector2, up: float, order: float):
	if str(a.pic) != "":
		Banners.hang(v, a.pic, foot, up, float(a.wide), order)

## A banner frozen into a slab of ice, lit from under the floe.
static func _frost(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	var top := lift + 6.0 * V
	v.put("vx_ag_frost_base", p, 0.0, 1.0, NONE, lift, o - 2.0)
	v.put("vx_ag_frost_back", p, 0.0, 1.0, NONE, top, o - 1.0)
	_banner(v, a, p + Vector2(0, 6), top + 5.0 * V + (128.0 * V - Banners.height(a.pic, a.wide)) * 0.5, o)
	v.put("vx_ag_frost_rim", p + Vector2(0, 6), 0.0, 1.0, NONE, top, o + 1.0)
	_light(v, p + Vector2(0, 40), lift + 50.0, 260.0, Color(0.45, 0.85, 1.0), 1.0 + 0.1 * sin(t * 0.8))
	for s in [-1.0, 1.0]:
		_light(v, p + Vector2(s * 99.0, 40), lift + 20.0, 90.0, Color(1.0, 0.6, 0.25), 0.9)

## A war banner slung between two beacon towers.
static func _pavise(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	v.put("vx_ag_pavise_beam", p + Vector2(0, -4), 0.0, 1.0, NONE, lift + 92.0 * V, o + 0.5)
	_banner(v, a, p + Vector2(0, sin(t * 0.9) * 1.5), lift + 92.0 * V - Banners.height(a.pic, a.wide) + 18.0, o)
	for s in [-1.0, 1.0]:
		var q := p + Vector2(s * 146.0, 0)
		v.put("vx_ag_pavise_tower", q, 0.0, 1.0, NONE, lift, o + 1.0)
		for k in range(2):
			Blasts.flame(v, q + Vector2((k - 0.5) * 12.0, k * 3.0), t + k * 0.4 + s, 1.5, 0.0, lift + 136.0 * V, o + 2.0 + k * 0.01)
		_light(v, q + Vector2(0, 40), lift + 70.0, 200.0, Color(1.0, 0.66, 0.3), 0.9 + 0.1 * sin(t * 6.0 + s))
	_light(v, p + Vector2(0, 44), lift + 60.0, 220.0, Color(1.0, 0.8, 0.55), 0.8)

## A hoarding on the hook of a harbour crane, never quite still.
static func _crane(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	var run := sin(t * 0.22 + p.x) * 16.0                 # the trolley's
	var sway := sin(t * 0.22 + p.x - 0.5) * 16.0          # and the load a little behind it
	var top := lift + 14.0 * V
	v.put("vx_ag_crane_base", p, 0.0, 1.0, NONE, lift, o - 3.0)
	for s in [-1.0, 1.0]:
		v.put("vx_ag_crane_leg", p + Vector2(s * 128.0, 0), 0.0, 1.0, NONE, top, o - 2.0)
	v.put("vx_ag_crane_trolley", p + Vector2((run + sway) * 0.5, 0), 0.0, 1.0, NONE, top + 107.0 * V, o - 0.5)
	v.put("vx_ag_crane_board", p + Vector2(sway, 6), 0.0, 1.0, NONE, top + 14.0 * V, o + 0.5)
	_banner(v, a, p + Vector2(sway, 6), top + 14.0 * V + (97.0 * V - Banners.height(a.pic, a.wide)) * 0.5, o + 1.0)
	v.put("vx_ag_crane_beam", p, 0.0, 1.0, NONE, top + 134.0 * V, o + 2.0)
	_light(v, p + Vector2(sway, 50), lift + 60.0, 250.0, Color(1.0, 0.86, 0.66), 1.0)
	for s in [-1.0, 1.0]:
		_light(v, p + Vector2(s * 128.0, 30), lift + 90.0, 90.0, Color(1.0, 0.3, 0.25), 0.5 + 0.4 * float(fposmod(t + s * 0.5, 2.0) < 1.0))

## A banner on a plate of black shell between two ribs of bone, red light
## under it as slow as breathing.
static func _ribs(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	var top := lift + 8.0 * V
	v.put("vx_ag_ribs_base", p, 0.0, 1.0, NONE, lift, o - 3.0)
	v.put("vx_ag_ribs_back", p, 0.0, 1.0, NONE, top, o - 1.0)
	_banner(v, a, p + Vector2(0, 4), top + (122.0 * V - Banners.height(a.pic, a.wide)) * 0.5, o)
	for s in [-1.0, 1.0]:
		v.put("vx_ag_ribs_rib", p + Vector2(s * 57.0, 2), 0.0 if s < 0.0 else PI, 1.0, NONE, lift + 5.0 * V, o + 1.0)
	_light(v, p + Vector2(0, 44), lift + 60.0, 230.0, Color(1.0, 0.9, 0.78), 1.15)
	_light(v, p + Vector2(0, 40), lift + 12.0, 150.0, Color(1.0, 0.16, 0.14), 0.7 + 0.2 * sin(t * 1.1))

## A hologram turning inside a globe on landing legs.
static func _globe(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	var sc := 1.24
	var up := lift + 14.0 * V * sc
	v.put("vx_ag_globe_base", p, 0.0, sc, NONE, lift, o - 3.0)
	v.put("vx_ag_globe_back", p, 0.0, sc, NONE, up, o - 2.0)
	Holo.draw(v, a.model, p, up + 57.0 * V * sc, 196.0, a.col, o, t)
	v.put("vx_ag_globe_front", p, 0.0, sc, NONE, up, o + 1.0)
	caption(v, a, p + Vector2(0, 30), lift + 6.0, o + 2.0)
	_light(v, p + Vector2(0, 30), lift + 70.0, 270.0, a.col, 1.3)

## Two banners one over the other between a pair of slim masts, with nothing
## round them but the rails they hang on.
static func _mast(v, a: Dictionary, lift: float, t: float):
	var p: Vector2 = a.p
	var o := p.y
	v.put("vx_ag_mast_base", p, 0.0, 1.0, NONE, lift, o - 3.0)
	for s in [-1.0, 1.0]:
		v.put("vx_ag_mast_pole", p + Vector2(s * 100.5, 0), 0.0, 1.0, NONE, lift + 9.0 * V, o - 1.0)
	for k in range(2):
		var z := lift + (22.0 + 91.0 * k) * V
		var h := 80.0 * V
		if str(a.pics[k]) != "":
			h = Banners.height(a.pics[k], a.wide)
			Banners.hang(v, a.pics[k], p + Vector2(0, 2), z, a.wide, o + 1.0)
		for y in [z - 5.0 * V, z + h - 1.0 * V]:
			v.put("vx_ag_mast_rail", p, 0.0, 1.0, NONE, y, o)
	_light(v, p + Vector2(0, 44), lift + 60.0, 240.0, Color(0.9, 0.93, 1.0), 0.9)
