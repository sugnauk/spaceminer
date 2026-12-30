extends RefCounted
## The place an outlaw is fought in (duel.gd): one picture of the whole room, built block by block and lit beforehand
## from the on-foot camera (art/voxel/pipeline/lairs, one script a boss), laid over the floor and walls the site has
## there. Drawing it is drawing a picture; duel_place.gdshader does what moves in it:
##   what stands up in it hides whoever is behind it: _hide() lays a quad over each of them, just after they are drawn
##   what lies loose (petals, pages, weeds, dust) is trodden down or blown away (tread(), blown()), and grows back
##   where it grows (HEAL)
##   still water makes rings; what glows beats a little; the lamps of the frame light it; the stages dim it (_tone())
## The Gravekeeper's helmets are pieces of their own (`posts`): they rock when somebody passes and stay down when
## something heavy hits them. What the boss's own file stands in the room (cover, lamps) is not in the picture: the
## place's script leaves room for it at the same shares of the floor.

const LOOK := preload("res://shaders/duel_place.gdshader")
const DIR := "res://assets/places/duel_"
const PX := 0.375                 # game units to a pixel across
const CY := 0.74314483            # cos of the on-foot camera's 42 degrees
const MID := Vector2(371.25, 390.0)      # the middle of the floor, from the picture's corner
const TROD := 6.0                 # units to a square of what has been trodden
const ROUND := 36.0               # and how far past the floor it goes
const RING_T := 1.4
const FAR := 1024.0               # _hide(): what the shader takes a full colour for
## Seconds until it stands again (none: it stays as it is until the fight starts over), and what flies up.
const HEAL := {"ivy": 26.0, "malo": 40.0, "thorn": 30.0, "vesna": 40.0}
const FLY := {"ivy": ["vx_dl_petal"], "malo": ["vx_dl_petal", "vx_dl_weed"], "thorn": ["vx_dl_leaf"], "vale": ["vx_dl_page"], "vesna": ["vx_act_ice"]}
## The lamps other people hang up there afterwards (careers/strongholds.gd).
const AFTER := {"keeper": Vector3(1.55, 1.12, 0.80), "dax": Vector3(1.45, 1.15, 0.85), "vale": Vector3(1.15, 1.12, 1.05), "ivy": Vector3(1.2, 1.1, 1.0)}
const OPEN := ["malo", "thorn", "vesna"]
const THINGS := ["lamps", "candles", "trees", "masts", "fires", "breakers", "pillars", "chutes"]      # what the bosses' files keep standing
const POST := Vector2(96, 144)    # a helmet on its sheet, its foot 12 pixels from the bottom

var d                             # duel.gd
var s
var key := ""
var box: Rect2
var up := 0.0
var node := ColorRect.new()
var mat := ShaderMaterial.new()
var skin: ShaderMaterial          # the same, for what goes over people
var plate: Texture2D
var origin := Vector2.ZERO
var size := Vector2.ZERO
var wet := PackedByteArray()      # the map, 3 bytes a texel; empty without a screen
var wet_n := Vector2i.ZERO
var trod: Image
var trod_tex: ImageTexture
var stale := false
var rings: Array = []             # {p, t, k}
var was := {}                     # who -> where they last left a mark
var posts: Array = []             # {p, k, a: lean, v, down}
var posts_tex: Texture2D
var tone := Vector3.ONE
var glow := 1.0

static func has(of: String) -> bool:
	return ResourceLoader.exists(DIR + of + ".webp")

func _init(duel, own_up: float):
	d = duel
	s = d.s
	key = d.key
	box = d.box
	up = own_up
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + key + ".json"))
	plate = load(DIR + key + ".webp")
	size = Vector2(info.size[0], info.size[1]) * Vector2(PX, PX / CY)
	origin = box.get_center() - Vector2(MID.x, MID.y)
	for x in info.solids:
		s.solids.append(Rect2(box.get_center() + Vector2(x[0] - x[2], x[1] - x[3]), Vector2(x[2], x[3]) * 2.0))
	var map: Texture2D = load(DIR + key + "_map.png")
	var img := map.get_image() if map != null else null
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGB8)
		wet = img.get_data()
		wet_n = img.get_size()
	trod = Image.create(ceili((box.size.x + 2.0 * ROUND) / TROD), ceili((box.size.y + 2.0 * ROUND) / TROD), false, Image.FORMAT_RGF)
	trod_tex = ImageTexture.create_from_image(trod)
	mat.shader = LOOK
	for q in [["plate", plate], ["plate_map", map], ["here", ImageTexture.create_from_image(_where())], ["trod", trod_tex], ["size", size], ["open_air", key in OPEN],
			["heal", float(HEAL.get(key, 1e9))], ["trod_box", _v4(box.position - Vector2(ROUND, ROUND) - origin, Vector2(trod.get_size()) * TROD)]]:
		mat.set_shader_parameter(q[0], q[1])
	if ResourceLoader.exists(DIR + key + "_bare.webp"):
		var whole := Vector2(info.size[0], info.size[1])
		mat.set_shader_parameter("bare", load(DIR + key + "_bare.webp"))
		mat.set_shader_parameter("bare_box", _v4(Vector2(info.bare[0], info.bare[1]) / whole, Vector2(info.bare[2], info.bare[3]) / whole))
	else:
		mat.set_shader_parameter("wiped", true)
	skin = mat.duplicate()
	skin.set_shader_parameter("over", true)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.material = mat
	node.size = size
	for x in info.get("posts", []):
		var p := box.get_center() + Vector2(x[0], x[1])
		if box.has_point(p) and not s.solids.any(func(r): return (r as Rect2).grow(5.0).has_point(p)):
			posts.append({"p": p, "k": int(x[2]), "a": 0.0, "v": 0.0, "down": 0.0})
	if not posts.is_empty():
		posts_tex = load(DIR + key + "_posts.webp")

static func _v4(a: Vector2, b: Vector2) -> Vector4:
	return Vector4(a.x, a.y, b.x, b.y)

func _tile(p: Vector2) -> Vector2i:
	return Vector2i((p / float(s.T)).floor())

## Is the picture shown on this tile? Not over the way in, nor down where the rest of the site begins.
func shows(q: Vector2i) -> bool:
	var r := Rect2i(_tile(box.position + Vector2(1, 1)), Vector2i((box.size / float(s.T)).round()))
	if r.has_point(q):
		return true
	if q.y > r.end.y + 1:
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			var o := q + Vector2i(x, y)
			if not r.has_point(o) and (o in d.ways if key in OPEN else s.tiles.has(o)):
				return false
	return true

func _where() -> Image:
	var T := float(s.T)
	var img := Image.create(ceili(size.x / T), ceili(size.y / T), false, Image.FORMAT_L8)
	# a texel is a tile, but the picture's corner need not be on one: read at the middle of each
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var p := origin + Vector2((x + 0.5) / img.get_width() * size.x, (y + 0.5) / img.get_height() * size.y)
			img.set_pixel(x, y, Color.WHITE if shows(_tile(p)) else Color.BLACK)
	return img

## The site's own pieces go from under it (once everybody has put theirs down).
func clear(list: Array) -> Array:
	return list.filter(func(x): return not (x[1] is Vector2 and _under(x[1])))

func _under(p: Vector2) -> bool:
	return Rect2(origin, size).grow_individual(0, 30, 0, 0).has_point(p) and shows(_tile(p))

## The scene is up: the picture goes under everything that moves.
func _lay():
	var over: Node = s.sdepth.live if s.get("sdepth") != null and s.sdepth.get("live") != null else s.vox
	if over.get_parent() == null:
		return
	node.show_behind_parent = over.show_behind_parent
	over.get_parent().add_child(node)
	over.get_parent().move_child(node, over.get_index())

# ---------------------------------------------------------------- what happens to it

func _texel(p: Vector2, of: int) -> int:
	if wet.is_empty():
		return 0
	var q := (p - origin) / size * Vector2(wet_n)
	if q.x < 0.0 or q.y < 0.0 or q.x >= wet_n.x or q.y >= wet_n.y:
		return 0
	return wet[(int(q.y) * wet_n.x + int(q.x)) * 3 + of]

func water(p: Vector2) -> bool:
	return _texel(p, 1) > 127

func ring(p: Vector2, k: float):
	rings.append({"p": p, "t": float(s.t), "k": k})
	if rings.size() > 12:
		rings.pop_front()

## Something of size r came down here, or went off: 0 is gently, 1 leaves nothing.
func blown(p: Vector2, r: float, hard := 1.0):
	var o := box.position - Vector2(ROUND, ROUND)
	var lo := Vector2i(((p - Vector2(r, r) - o) / TROD).floor()).clamp(Vector2i.ZERO, trod.get_size() - Vector2i.ONE)
	var hi := Vector2i(((p + Vector2(r, r) - o) / TROD).floor()).clamp(Vector2i.ZERO, trod.get_size() - Vector2i.ONE)
	var now := float(s.t)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var far := (o + (Vector2(x, y) + Vector2(0.5, 0.5)) * TROD).distance_to(p) / r
			var k := hard * clampf(1.8 * (1.0 - far), 0.0, 1.0)
			var old := trod.get_pixel(x, y)
			if k > 0.05 and (k >= old.g or now - old.r > 4.0):
				trod.set_pixel(x, y, Color(now, maxf(k, old.g if now - old.r < float(HEAL.get(key, 1e9)) * 0.5 else 0.0), 0))
				stale = true
	if water(p):
		ring(p, clampf(r / 18.0, 0.5, 2.2) * hard)
	elif FLY.has(key) and _texel(p, 2) > 40 and s.visible_at(p, 20.0):
		for i in range(clampi(int(r * hard * 0.22), 1, 9)):
			var v := Vector2.from_angle(randf() * TAU) * randf_range(8.0, 26.0 + r)
			s.acts.bit("", p + v * 0.15, up + 3.0, v, randf_range(40.0, 70.0 + 2.0 * r), randf_range(0.4, 0.9), randf_range(0.6, 1.0), FLY[key][randi() % FLY[key].size() if key != "malo" else int(p.x > box.get_center().x)])
	for x in posts:
		var to: Vector2 = x.p - p
		if to.length() < r + 4.0:
			x.v = clampf(float(x.v) + (4.0 if hard < 0.9 else 13.0) * (1.0 if to.x >= 0.0 else -1.0), -14.0, 14.0)
			if hard >= 0.9 and to.length() < r * 0.8:
				x.down = signf(x.v)

func _tread(who: Variant, p: Vector2, r: float, hard: float):
	var old: Vector2 = was.get(who, Vector2.INF)
	if old != Vector2.INF and old.distance_to(p) < r * 0.6:
		return
	was[who] = p
	if old != Vector2.INF and old.distance_to(p) < 90.0 and box.grow(20.0).has_point(p):
		blown(p, r, hard)

## Somebody has cleared up: nothing lies loose any more.
func sweep():
	trod.fill(Color(0, 1, 0))
	stale = true

## The fight starts over: everything is as you found it.
func reset():
	trod.fill(Color(0, 0, 0))
	stale = true
	rings = []
	for x in posts:
		x.down = 0.0

func step(dt: float):
	if node.get_parent() == null:
		return
	var pl: Dictionary = s.player
	var rolls := float(pl.get("roll", 0.0)) > 0.0
	_tread("you", pl.p, 11.0 if rolls else 7.5, 0.85 if rolls else 0.5)
	for i in range(s.allies.size()):
		if not s.allies[i].down:
			_tread(i, s.allies[i].p, 7.5, 0.5)
	if d.ph != "off" and not d.away():
		_tread("boss", d.at, float(d.b.WIDE) * 0.95, 0.8)
	for x in posts:
		var to := float(x.down) * 1.25
		x.v = float(x.v) + ((to - float(x.a)) * 90.0 - float(x.v) * 5.0) * dt
		x.a = clampf(float(x.a) + float(x.v) * dt, -1.35, 1.35)

## How light it is: the stages take the light away, as they do for whoever stands in it.
func _tone() -> Vector3:
	var b = d.b
	if d.quiet:
		return AFTER.get(key, Vector3.ONE)
	if key in OPEN:
		var k: float = b.dusk() / (0.8 if key == "malo" else 0.72)
		return Vector3(k, k, lerpf(k, 1.0, 0.15))
	if key == "tinman":
		return Vector3.ONE
	var lc: Array = b.light([Color(1.0, 0.86, 0.7), 1.0, 1.0], box.get_center())
	if lc.is_empty():
		return Vector3.ONE
	var c: Color = (lc[0] as Color) / Color(1.0, 0.86, 0.7)
	var most := maxf(c.r, maxf(c.g, c.b))
	var k := pow(float(lc[1]), 0.6)
	return Vector3(lerpf(1.0, c.r / most, 0.6), lerpf(1.0, c.g / most, 0.6), lerpf(1.0, c.b / most, 0.6)) * k

# ---------------------------------------------------------------------------- draw

func draw(v):
	if node.get_parent() == null:
		_lay()
	for x in posts:
		if s.visible_at(x.p, 40.0):
			var to := Rect2((x.p as Vector2) - Vector2(POST.x * PX * 0.5, (POST.y - 12.0) * PX / CY), POST * Vector2(PX, PX / CY))
			var bend: Variant = null
			if absf(x.a) > 0.01:
				bend = Vector3(sin(x.a) * CY * 1.1, maxf(0.25, cos(x.a)), (POST.y - 12.0) * PX / CY)
			v.put_picture(posts_tex, to, Rect2(Vector2(POST.x * x.k, 0), POST), x.p.y, false, 0.0, bend)
	_hide(v, s.player.p, 16.0, 46.0)
	for a in s.allies:
		_hide(v, a.p, 16.0, 46.0)
	for e in s.enemies:
		if not e.dead and not d.owns(e) and box.grow(30.0).has_point(e.p):
			_hide(v, e.p, 18.0, 50.0)
	if not d.away():
		_hide(v, d.at, 74.0, 120.0, 14.0)
	for x in d.b.get("blocks") if d.b.get("blocks") != null else []:
		_hide(v, x.p, 34.0, 40.0)
	for x in d.b.stand:
		_hide(v, x[1], 40.0, 70.0)
	for k in THINGS:
		var list: Variant = d.b.get(k)
		for x in list if list is Array else []:
			_hide(v, x if x is Vector2 else x.p, 20.0, 60.0)

## What stands in the picture in front of somebody at p goes over them: half as wide as `half`, up to `tall` high.
func _hide(v, p: Vector2, half: float, tall: float, after := 0.4):
	if not s.visible_at(p, tall) or not Rect2(origin, size).has_point(p):
		return
	var h := tall * float(v.view_tan)
	var south := (p.y - box.position.y) / FAR
	v.queue.append([p.y + after, plate, Rect2(p.x - half, p.y - h - up * float(v.view_tan), half * 2.0, h + 14.0), 0.0, 1.0, Color(clampf(south, 0.0, 1.0), 0, 0, 1), 0.0, -1.0, Rect2(Vector2.ZERO, plate.get_size()), skin])

## Once a frame, when everything has been drawn (`list`: the lights of the frame).
func light(v):
	if node.get_parent() == null:
		return
	node.position = origin - Vector2(0, up * float(v.view_tan))
	var to := _tone()
	tone = to if tone == Vector3.ONE and d.ph == "wait" else tone.lerp(to, 0.04)
	if stale:
		trod_tex.update(trod)
		stale = false
	rings = rings.filter(func(x): return s.t - float(x.t) < RING_T)
	var at := PackedVector4Array()
	for x in rings:
		at.append(Vector4(x.p.x - origin.x, x.p.y - origin.y, (s.t - float(x.t)) / RING_T, x.k))
	var lamps := PackedVector4Array()
	var cols := PackedVector4Array()
	for l in v.lights.slice(0, 8):
		var c: Color = l[3]
		lamps.append(Vector4(l[0].x - origin.x, l[0].y - origin.y, maxf(1.0, float(l[2])), float(l[4])))
		cols.append(Vector4(c.r, c.g, c.b, 1))
	for q in [["t", float(s.t)], ["rings_n", at.size()], ["rings", at], ["lamp_n", lamps.size()], ["lamps", lamps], ["lamp_cols", cols], ["tone", tone], ["hush", d.hush],
			["still", 1.0 if s.g.settings.get("motion", false) else 0.0]]:
		mat.set_shader_parameter(q[0], q[1])
		skin.set_shader_parameter(q[0], q[1])
	skin.set_shader_parameter("corner", node.position)
	if not posts.is_empty():
		s.vox.material.set_shader_parameter("picture_tone", Vector3.ONE.lerp(tone, 0.7) * (1.0 - 0.5 * d.hush))
