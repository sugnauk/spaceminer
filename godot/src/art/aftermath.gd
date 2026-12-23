extends RefCounted
## What the walls say about you (g.aftermath). After a big deed the painted
## things in cities and stations change, for as long as the deed stands:
##
##  * Murals: you, for what you are known for, and the named outlaws you beat.
##    Yours is painted here in the game from how you look today (you()), over
##    parts from tools/murals.py; the bosses come ready painted.
##  * Posters: new ones go up (after_*), and some old ones get sprayed over
##    (spoiled_*, in place of the poster of that name).
##  * Memorials: a shrine with a picture, candles and flowers for somebody who
##    died in one of your stories, where they were known. Its model name is
##    shrine(who); art/adverts.gd draws it anywhere a model name goes.
##
## Nothing is saved: it all follows from the story's flags (careers/story.gd),
## the bosses you beat (onfoot/bosses.gd) and when each was heard of
## (galaxy/legacy.gd). ad_picks.gd asks here() for a place; city_adverts.gd and
## hall_adverts.gd hang what it gets. A new one is a row in a table below and
## a picture from tools/murals.py or tools/posters_ads.py AFTER.

const Banners := preload("res://src/art/banners.gd")
const PRE := "vx_ad#shrine#"
const FLAMES := 3                # vx_mem_lights_0..2
const SIZE := 1.2                # of a shrine
const PICTURE := [29.0, 14.5]    # its picture: how wide, how high over the ground
const PX := 420                  # you, before you are paint

## Bosses with a mural: bosses.gd TABLE keys (tools/murals.py BOSSES).
const BOSSES := ["ivy", "tinman"]
## What you are painted for, best first: flag, the painted parts you_<n>_back
## and _front, your six coats dark to light and the neon round you.
const YOU := [
	{"flag": "song_home", "n": "home", "coats": ["#181642", "#5c1460", "#a050ff", "#ff3caa", "#ff8228", "#ffecc8"], "neon": "#ffe03c"},
]
## New posters: flag -> the poster.
const POSTERS := {"song_home": "after_home"}
## Old ones sprayed over: flag -> posters.
const SPOILED := {"light_trade": ["vote_concord_3"]}
## The dead: flag -> who (a face of assets/cast) and the systems that knew them.
const DEAD := {"roake_dead": {"who": "roake", "at": ["kepler", "outlaw_port"]}}

var g
var likeness := ""               # how you looked when you were last painted
var painting := false

func _init(game):
	g = game

func _flag(f: String) -> bool:
	return g.get("story") != null and g.story.flag(f)

## When people heard of it, for the newest first: 0 for long ago.
func _when(k: String, a: String) -> float:
	for d in g.legacy.st().deeds:
		if str(d.k) == k and str(d.a) == a:
			return float(d.t)
	return 0.0

## For the walls of a system: {murals: [banner], posters: [banner], spoiled:
## {poster: what hangs in its place}, dead: [who]}, the newest first.
func here(si: int) -> Dictionary:
	var out := {"murals": [], "posters": [], "spoiled": {}, "dead": []}
	if g.get("bosses") == null or g.get("legacy") == null:
		return out
	for y in YOU:
		if _flag(y.flag):
			out.murals.append(you(y))
			break
	var beaten: Array = BOSSES.filter(func(k): return g.bosses.wins(k) > 0)
	var t := {}
	for k in beaten:
		t[k] = _when("outlaw", str(g.bosses.TABLE[k].name))
	beaten.sort_custom(func(a, b): return float(t[a]) > float(t[b]))
	for k in beaten:
		out.murals.append("mural_" + str(k))
	for f in POSTERS:
		if _flag(f):
			out.posters.append(POSTERS[f])
	for f in SPOILED:
		if _flag(f):
			for n in SPOILED[f]:
				out.spoiled[n] = "spoiled_" + str(n)
	for f in DEAD:
		if _flag(f) and str(g.db.systems[si].key) in DEAD[f].at:
			out.dead.append(DEAD[f].who)
	return out

# --------------------------------------------------------------- memorials

static func shrine(who: String) -> String:
	return PRE + who

## From adverts.gd hang(): the slab, the picture on it, then what stands before it.
static func draw_shrine(v, who: String, p: Vector2, lift: float, order: float, t: float):
	var up: float = lift - (float(v.rise.call(p)) if v.rise.is_valid() else 0.0)
	v.put("vx_mem_shrine", p, 0.0, SIZE, Color(0, 0, 0, 1), up, order)
	Banners.hang(v, "mem_" + who, p + Vector2(0, -4.0), lift + float(PICTURE[1]), PICTURE[0], order + 0.1)
	var k := absi(hash(int(t * 7.0) + int(p.x))) % FLAMES
	v.put("vx_mem_lights_%d" % k, p, 0.0, SIZE, Color(0, 0, 0, 1), up, order + 0.2)
	v.add_light(p + Vector2(0, 16), lift + 14.0, 96.0, Color(1.0, 0.66, 0.30), 1.15 + 0.14 * sin(t * 9.0 + p.x) + 0.08 * sin(t * 23.0))

# -------------------------------------------------------------- your mural

## The mural of you as a banner's name. The words are there at once; you are
## painted in over the next few frames, and again when you have changed.
func you(y: Dictionary) -> String:
	var nm := "you_" + str(y.n)
	var now := "%s %s %s" % [nm, JSON.stringify(g.personal.look()), g.personal.bareheaded()]
	if Banners.kept.get(nm) == null:
		var im := _part(nm + "_back")
		var top := _part(nm + "_front")
		im.blend_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i.ZERO)
		Banners.kept[nm] = ImageTexture.create_from_image(im)
	if now != likeness and not painting and DisplayServer.get_name() != "headless":
		likeness = now
		_paint(nm, y)
	return nm

static func _part(nm: String) -> Image:
	var im: Image = (load(Banners.DIR + nm + ".webp") as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	return im

func _paint(nm: String, y: Dictionary):
	painting = true
	var a := _viewport(Vector2i(PX, PX))
	var Doll = load("res://src/art/voxel.gd")
	var l = Doll.new(null)
	var lay = g.vworld.layer
	l.material = lay.material.duplicate()
	l.tints_img.copy_from(lay.tints_img)
	l.tints_tex.update(l.tints_img)
	l.material.set_shader_parameter("tints", l.tints_tex)
	g.personal.apply_tints(l)
	l.view_tan = tan(deg_to_rad(68.0))      # near eye level, as cast_portraits.gd
	var z := PX / 24.0
	l.draw_fn = func(v):
		v.add_light(Vector2(16, 30), 44.0, 150.0, Color(1.0, 0.95, 0.88), 1.3)
		v.add_light(Vector2(-26, 20), 30.0, 130.0, Color(0.75, 0.85, 1.0), 0.8)
		g.personal.draw(v, Vector2.ZERO, 1.25, 0.0, 0.0, "idle", {})
	l.scale = Vector2(z, z * cos(deg_to_rad(68.0)))
	l.position = Vector2(PX * 0.5, PX * 0.52 + 23.0 * sin(deg_to_rad(68.0)) * z)
	a.add_child(l)
	var im: Image = await _shot(a, 3)
	var used := im.get_used_rect()
	if used.size.x < 8 or used.size.y < 8:
		painting = false
		return
	im = im.get_region(used)
	var back := _part(nm + "_back")
	var size := Vector2(back.get_size())
	var k := minf(size.y * 0.69 / used.size.y, size.x * 0.75 / used.size.x)
	var fig := TextureRect.new()
	fig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var edge := 34.0                        # room round you for the outline and its light
	var big := Image.create(used.size.x + int(edge * 2.0 / k), used.size.y + int(edge * 2.0 / k), false, Image.FORMAT_RGBA8)
	big.blit_rect(im, Rect2i(Vector2i.ZERO, used.size), Vector2i.ONE * int(edge / k))
	fig.texture = ImageTexture.create_from_image(big)
	fig.size = Vector2(big.get_size()) * k
	fig.position = Vector2((size.x - fig.size.x) * 0.5, size.y * 0.815 - fig.size.y + edge)
	fig.material = _coat(big, y, Vector2.ONE / fig.size)
	fig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var b := _viewport(Vector2i(size))
	for part in [ImageTexture.create_from_image(back), fig, ImageTexture.create_from_image(_part(nm + "_front"))]:
		if part is TextureRect:
			b.add_child(part)
			continue
		var r := TextureRect.new()
		r.texture = part
		b.add_child(r)
	im = await _shot(b, 2)
	Banners.kept[nm] = ImageTexture.create_from_image(im)
	for id in Banners.small.keys():         # the smaller copies of the old one
		if str(id).begins_with(nm + " "):
			Banners.small.erase(id)
	painting = false

func _viewport(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	g.add_child(vp)
	return vp

func _shot(vp: SubViewport, frames: int) -> Image:
	for i in range(frames):
		await g.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im: Image = vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	return im

## The paint for a picture: its light and dark measured, so any armour comes
## out in all six coats.
func _coat(im: Image, y: Dictionary, px: Vector2) -> ShaderMaterial:
	var s: Image = im.duplicate()
	s.resize(96, 96, Image.INTERPOLATE_BILINEAR)
	var l := PackedFloat32Array()
	l.resize(96 * 96)
	var mid := 0.0
	var n := 0
	for i in range(96 * 96):
		var c := s.get_pixel(i % 96, i / 96)
		l[i] = c.get_luminance() if c.a > 0.5 else -1.0
		if c.a > 0.5:
			mid += l[i]
			n += 1
	mid /= maxi(1, n)
	var soft := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for i in range(96 * 96):
		var q := l[i] if l[i] >= 0.0 else mid
		soft.set_pixel(i % 96, i / 96, Color(q, q, q))
	soft.resize(9, 9, Image.INTERPOLATE_LANCZOS)
	soft.resize(96, 96, Image.INTERPOLATE_CUBIC)
	var all: Array = []
	for i in range(96 * 96):
		if l[i] >= 0.0:
			all.append(l[i] - 0.62 * soft.get_pixel(i % 96, i / 96).r)
	all.sort()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mural.gdshader")
	m.set_shader_parameter("soft", ImageTexture.create_from_image(soft))
	var lo: float = all[int(all.size() * 0.04)]
	var hi: float = all[int(all.size() * 0.985)]
	var half := clampf((float(all[all.size() / 2]) - lo) / maxf(0.01, hi - lo), 0.05, 0.9)
	m.set_shader_parameter("range", Vector2(lo, maxf(hi, lo + 0.01)))
	m.set_shader_parameter("lift", clampf(log(0.54) / log(half), 0.35, 1.4))      # half of you in the darker coats, half in the lighter
	m.set_shader_parameter("coats", PackedColorArray((y.coats as Array).map(func(c): return Color(c))))
	m.set_shader_parameter("neon", Color(y.neon))
	m.set_shader_parameter("px", px)
	return m
