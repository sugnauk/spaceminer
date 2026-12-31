extends RefCounted
## The photos you took (`g.pictures`) and hanging them at your base.
##
## Every photo of photo mode (core/photo.gd) also lands here, made small: LONG
## pixels on its longer side as WebP, under 40 KB. They are kept in the save
## itself (store "pictures"), so backups and a copy of your save hold them too.
## Never more than MOST: a new one takes the place of the oldest that isn't
## hanging, and with all of them hanging a new one isn't kept.
##
## A hanging photo is a decor entry (decor.gd) in a base room, whose key is its
## frame ("photo_<look>_<shape>_<s|l>", rows()) and whose `shot` is the photo's
## id. base_decor.gd hangs them. The frame is a model (vx_ph_*,
## photo_frames.py) and paint() lays the photo in its opening.

const Giants := preload("res://src/planets/giants/giants.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

const MOST := 24
const LONG := 480
const QUALITY := 0.72
const HEAVY := 36000             # bytes; over this it is packed harder
const LOOKS := [["oak", "Oak"], ["brass", "Brass"], ["steel", "Dark steel"]]
## The opening of each frame in cells (half a voxel), small and large, and how
## many tiles of wall it takes: photo_frames.py SHAPES.
const SHAPES := {
	"wide": [Vector2(26, 15), Vector2(56, 32), 1, 2],
	"pano": [Vector2(54, 24), Vector2(84, 38), 2, 3],
	"square": [Vector2(22, 22), Vector2(36, 36), 1, 2],
	"tall": [Vector2(20, 25), Vector2(28, 35), 1, 1],
}
const CELL := 0.75               # world units
const RIM := 3.0                 # the moulding, cells
const SHOWN := 224               # pixels across on the wall, at most
const REACH := 30.0              # how near you stand to look at one
const COL := Color("#f0c27a")

var g
var store_key := "pictures"
var small := {}                  # photo id -> its texture as it hangs
var full := {}                   # and as you look at it

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"shots": [], "next": 1}

func st() -> Dictionary:
	return g.stores.section(self)

## The frames, as decor rows (decor.gd CATALOGUE). Never sold or owned.
static func rows() -> Dictionary:
	var out := {}
	for l in LOOKS:
		for s in SHAPES:
			for i in range(2):
				out[key(l[0], s, i == 1)] = {"name": "Framed photo", "model": "vx_ph_%s_%s_%s" % [l[0], s, "sl"[i]], "price": 0, "cat": "photo", "prize": true,
					"layer": "wall", "size": [SHAPES[s][2 + i], 1], "sway": false, "desc": "A photo you took."}
	return out

static func key(look: String, shape: String, large: bool) -> String:
	return "photo_%s_%s_%s" % [look, shape, "l" if large else "s"]

static func is_key(k: String) -> bool:
	return k.begins_with("photo_")

## The frame a photo fits with the least cut off.
static func shape_for(aspect: float) -> String:
	var best := "wide"
	for s in SHAPES:
		if absf(log(_aspect(s) / aspect)) < absf(log(_aspect(best) / aspect)):
			best = s
	return best

static func _aspect(shape: String) -> float:
	var o: Vector2 = SHAPES[shape][1]
	return o.x / o.y

## The opening of a frame, in cells.
static func opening(k: String) -> Vector2:
	var part := k.split("_")
	return SHAPES[part[2]][1 if part[3] == "l" else 0]

# --------------------------------------------------------------- the photos

func shot(id: int) -> Dictionary:
	for s in st().shots:
		if int(s.id) == id:
			return s
	return {}

## Ids of the photos on a wall somewhere.
func hanging() -> Array:
	var out: Array = []
	for e in g.decor.st().placed:
		if e.has("shot"):
			out.append(int(e.shot))
	return out

## The ones in your album, newest first.
func loose() -> Array:
	var up := hanging()
	var out: Array = (st().shots as Array).filter(func(s): return not int(s.id) in up)
	out.reverse()
	return out

## Keep a photo. Its id, or -1 when every place is taken by one on a wall.
func add(img: Image) -> int:
	if img == null or img.is_empty():
		return -1
	var shots: Array = st().shots
	while shots.size() >= MOST:
		var free := loose()
		if free.is_empty():
			return -1
		_forget(int(free[-1].id))
	var im: Image = img.duplicate()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	var k := float(LONG) / maxf(im.get_width(), im.get_height())
	if k < 1.0:
		im.resize(maxi(1, roundi(im.get_width() * k)), maxi(1, roundi(im.get_height() * k)), Image.INTERPOLATE_LANCZOS)
	var q := QUALITY
	var pic := im.save_webp_to_buffer(true, q)
	while pic.size() > HEAVY and q > 0.05:      # very busy pictures
		q *= 0.7
		pic = im.save_webp_to_buffer(true, q)
	var id := int(st().next)
	st().next = id + 1
	shots.append({"id": id, "pic": pic, "shape": shape_for(float(im.get_width()) / im.get_height()),
		"t": int(Time.get_unix_time_from_system()), "wi": int(g.S.current)})
	return id

func _forget(id: int):
	st().shots.erase(shot(id))
	small.erase(id)
	full.erase(id)

func caption(s: Dictionary) -> String:
	var wi := int(s.get("wi", -1))
	return (str(g.db.planets[wi].name) + ", " if wi >= 0 and wi < g.db.planets.size() else "") + Giants.date(float(s.t))

func _image(id: int) -> Image:
	var s := shot(id)
	var im := Image.new()
	if s.is_empty() or im.load_webp_from_buffer(s.pic) != OK or im.is_empty():
		return null
	return im

## The whole photo, to look at.
func texture(id: int) -> Texture2D:
	if not full.has(id):
		var im := _image(id)
		full[id] = ImageTexture.create_from_image(im) if im != null else null
	return full[id]

## The photo as it hangs: cut to the shape of its frame, and small.
func hung(id: int) -> Texture2D:
	if not small.has(id):
		var im := _image(id)
		if im != null:
			var a := _aspect(str(shot(id).shape))
			var w := mini(im.get_width(), roundi(im.get_height() * a))
			var h := mini(im.get_height(), roundi(im.get_width() / a))
			im = im.get_region(Rect2i((im.get_width() - w) / 2, (im.get_height() - h) / 2, maxi(1, w), maxi(1, h)))
			if im.get_width() > SHOWN:
				im.resize(SHOWN, maxi(1, roundi(SHOWN / a)), Image.INTERPOLATE_LANCZOS)
		small[id] = ImageTexture.create_from_image(im) if im != null else null
	return small[id]

## You left the room: the card needs none of them.
func rest():
	small.clear()
	full.clear()

# ------------------------------------------------------------- on the wall

## Lay a photo in its frame, which decor.gd draw_entry() has just put at p, its foot z up.
func paint(v, e: Dictionary, p: Vector2, z: float, order: float):
	var tex := hung(int(e.get("shot", -1)))
	if tex == null:
		return
	var o := opening(str(e.key))
	var tan_ := float(v.view_tan)
	# it lies a cell back in the wall; the moulding over it hides as much of its top
	var foot := p.y + CELL - (z + RIM * CELL) * tan_
	var tall := o.y * CELL * tan_
	var hid := 2.0 * CELL
	var ts := tex.get_size()
	v.put_picture(tex, Rect2(p.x - o.x * CELL * 0.5, foot - tall + hid, o.x * CELL, tall - hid), Rect2(0, ts.y * hid / tall, ts.x, ts.y * (1.0 - hid / tall)), order + 0.02)

## The photo you stand before, for the room's prompt.
func near(ui, p: Vector2):
	if ui == null or ui.active or not ui.here():
		return null
	var best = null
	for e in g.decor.st().placed:
		if not e.has("shot") or not ui.mine(e):
			continue
		var c: Vector2 = g.decor.centre(e, ui.tiles_of(e)) + Vector2(0, 16)
		var d := absf(p.x - c.x) - float(g.decor.footprint(str(e.key), 0).x - 1) * 12.0
		if maxf(d, absf(p.y - c.y)) < REACH and (best == null or c.distance_to(p) < (best.p as Vector2).distance_to(p)):
			best = {"kind": "photo", "p": c, "label": "Look at the photo", "shot": int(e.shot), "entry": int(e.id)}
	return best

## Looking at one: the photo, where and when, and taking it down.
class View extends CharPanels.Base:
	var id := -1
	var entry := -1

	func _init(game, r, near_: Dictionary):
		id = int(near_.shot)
		entry = int(near_.entry)
		super(game, r)

	func accent() -> Color:
		return COL

	func icon_name() -> String:
		return "gem"

	func leave_text() -> String:
		return "Step back"

	func rebuild():
		clear()
		var s: Dictionary = g.pictures.shot(id)
		if s.is_empty():
			return
		heading("YOUR PHOTO", g.pictures.caption(s))
		var pic := TextureRect.new()
		pic.texture = g.pictures.texture(id)
		pic.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL if str(s.shape) == "tall" else TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pic.custom_minimum_size = Vector2(0, 360 if str(s.shape) == "tall" else 0)
		pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pic)
		action("Take it down", func():
			g.decor.remove(entry)
			room.decor_ui._changed()
			close(), false, "", false)
