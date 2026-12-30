extends RefCounted
## What the walls say about you (g.aftermath). After a big deed the painted
## things in cities and stations change, for as long as the deed stands:
##
##  * Murals: you, for what you are known for, and the named outlaws and giants
##    you beat. You are set into yours here, block by block, from how you look
##    today (you()); the others come ready built.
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
## a board from art/voxel/pipeline/mural_boards.py.

const Banners := preload("res://src/art/banners.gd")
const PRE := "vx_ad#shrine#"
const FLAMES := 3                # vx_mem_lights_0..2
const SIZE := 1.2                # of a shrine
const PICTURE := [28.0, 17.5]    # its picture: how wide, how high over the ground
const PX := 640                  # you, before you are blocks

## Bosses with a mural: bosses.gd TABLE keys (mural_boards.py MURALS).
const BOSSES := ["ivy", "dax", "tinman", "vesna", "king", "keeper", "malo", "vale", "marshal", "greenwing", "thorn", "warden"]
## Giant beasts with one: giants.gd KINDS -> the story flags that kill one too.
const GIANTS := {"worm": ["worm_slain"], "hill": ["hill_dead"], "kraken": ["lodger_slain", "ravager_killed"], "ray": [], "stilt": [], "crab": []}
const NEWEST := 2                # go up everywhere; the older ones take turns, other ones in each system
## What you are known for, best first: flag, the board you_<n>, and the scene's
## light on you: on your left edge and your right.
const YOU := [
	{"flag": "light_all", "n": "light", "rim_l": "#ffcc66", "rim_r": "#8cc8ff"},
	{"flag": "light_trade", "n": "trade", "rim_l": "#ffd9a0", "rim_r": "#ff4c50"},
	{"flag": "song_home", "n": "home", "rim_l": "#ffa04c", "rim_r": "#8cc8ff"},
	{"flag": "song_lure", "n": "lure", "rim_l": "#ff7a3c", "rim_r": "#a08cff"},
]
const CELLS := Vector2i(120, 66) # how wide and how high you may be in it, in half blocks
## New posters: flag -> the poster.
const POSTERS := {"light_all": "after_light", "light_trade": "after_nolight", "song_home": "after_home", "song_lure": "after_bells"}
## Old ones sprayed over: flag -> {poster: what hangs in its place}.
const SPOILED := {"light_trade": {"vote_concord_3": "spoiled_vote_concord_3"}, "light_all": {"vote_concord_3": "spoiled_lit_concord_3"}}
## The dead: flag -> who (a face of assets/cast) and the systems that knew them.
const DEAD := {
	"roake_dead": {"who": "roake", "at": ["kepler", "outlaw_port"]},
	"corran_dead": {"who": "corran", "at": ["kepler", "outlaw_port", "free_port"]},
	"fenn_dead": {"who": "fenn", "at": ["crossroads", "foundry"]},
	"marr_dead": {"who": "marr", "at": ["narrows", "crossroads"]},
	"teague_killed": {"who": "teague", "at": ["outlaw_port", "clan_hold"]},
	"sorrel_killed": {"who": "sorrel", "at": ["concord_prime", "highbank"]},
}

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
	var t := {}
	for k in BOSSES:
		if g.bosses.wins(k) > 0:
			t[k] = _when("outlaw", str(g.bosses.TABLE[k].name))
	for k in GIANTS:
		if g.giants.kills(k) > 0 or GIANTS[k].any(_flag):
			t[k] = (g.giants.KINDS[k].names.map(func(n): return _when("giant", n)) + GIANTS[k].map(func(f): return _when("story", f)) + [0.0]).max()
	var beaten: Array = t.keys()
	beaten.sort_custom(func(a, b): return float(t[a]) > float(t[b]))
	var older := beaten.slice(NEWEST)
	beaten = beaten.slice(0, NEWEST)
	for i in range(older.size()):
		beaten.append(older[(i + absi(hash(si))) % older.size()])
	for k in beaten:
		out.murals.append("mural_" + str(k))
	for f in POSTERS:
		if _flag(f):
			out.posters.append(POSTERS[f])
	for f in SPOILED:
		if _flag(f):
			for n in SPOILED[f]:
				out.spoiled[n] = SPOILED[f][n]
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
	Banners.hang(v, "mem_" + who, p + Vector2(0, -4.0), up + float(PICTURE[1]), PICTURE[0], order + 0.1)
	var k := absi(hash(int(t * 7.0) + int(p.x))) % FLAMES
	v.put("vx_mem_lights_%d" % k, p, 0.0, SIZE, Color(0, 0, 0, 1), up, order + 0.2)
	v.add_light(p + Vector2(0, 16), lift + 14.0, 96.0, Color(1.0, 0.66, 0.30), 1.15 + 0.14 * sin(t * 9.0 + p.x) + 0.08 * sin(t * 23.0))

# -------------------------------------------------------------- your mural

## The mural of you as a banner's name. Its scene is there at once; you are
## set into it over the next few frames, and again when you have changed.
func you(y: Dictionary) -> String:
	var nm := "you_" + str(y.n)
	var now := "%s %s %s" % [nm, JSON.stringify(g.personal.look()), g.personal.bareheaded()]
	if now != likeness and not painting and DisplayServer.get_name() != "headless":
		likeness = now
		_paint(nm, y)
	return nm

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
	var z := PX / 58.0
	l.draw_fn = func(v):
		v.add_light(Vector2(16, 30), 44.0, 150.0, Color(1.0, 0.95, 0.88), 1.3)
		v.add_light(Vector2(-26, 20), 30.0, 130.0, Color(0.75, 0.85, 1.0), 0.8)
		g.personal.draw(v, Vector2.ZERO, 1.25, 0.0, 0.0, "idle", {})
	l.scale = Vector2(z, z * cos(deg_to_rad(68.0)))
	l.position = Vector2(PX * 0.5, PX * 0.5 + 20.0 * sin(deg_to_rad(68.0)) * z)
	a.add_child(l)
	var im: Image = await _shot(a, 3)
	var used := im.get_used_rect()
	if used.size.x < 8 or used.size.y < 8:
		painting = false
		return
	Banners.who[nm] = ImageTexture.create_from_image(blocks(im.get_region(used), y))
	painting = false

## A picture of somebody as blocks: a pixel for each, lit from the scene's two
## sides, their upper edges bright and a shadow behind them on the wall.
static func blocks(im: Image, y: Dictionary) -> Image:
	var k := minf(float(CELLS.x) / im.get_width(), float(CELLS.y) / im.get_height())
	im.resize(maxi(1, roundi(im.get_width() * k)), maxi(1, roundi(im.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var w := im.get_width()
	var h := im.get_height()
	var on := func(a: int, b: int) -> bool: return a >= 0 and b >= 0 and a < w and b < h and im.get_pixel(a, b).a > 0.5
	var out := Image.create(w + 4, h, false, Image.FORMAT_RGBA8)       # room for the shadow, as much on the other side
	for b in range(h):
		for a in range(w + 2):
			if on.call(a, b):
				var c := im.get_pixel(a, b)
				c = Color(snappedf(c.r, 0.05), snappedf(c.g, 0.05), snappedf(c.b, 0.05))
				if not on.call(a - 1, b):
					c = c.lerp(Color(y.rim_l), 0.45)
				elif not on.call(a + 1, b):
					c = c.lerp(Color(y.rim_r), 0.4)
				elif not on.call(a, b - 1):
					c = c.lightened(0.25)
				out.set_pixel(a + 2, b, c)
			elif on.call(a - 1, b - 1) or on.call(a - 2, b - 2):
				out.set_pixel(a + 2, b, Color(0.03, 0.02, 0.06, 0.6))
	return out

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
