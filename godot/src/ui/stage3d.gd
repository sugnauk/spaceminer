extends Control
## One live 3D scene behind a whole page: any voxel model, turned any way in
## space, drawn in the rectangle of any control of that page. Everything
## leans a little toward the mouse, drifts, and swells when pointed at; each
## thing can stand in a glow of its own colour (its rarity). Used by the
## attachments page (gun_fit.gd), the loadout (inv_screen.gd), contracts
## (job_model.gd) and shops (ware_model.gd); any other page can do the same:
##
##   var stage := Stage3D.new(g)            # keep it across rebuilds
##   box.add_child(Stage3D.under(stage, row))        # row: the page, drawn over it
##   stage.begin()
##   stage.show_item("gun0", card, "vx_gun_rifle", {"glow": Color.GOLD})
##   stage.finish()                         # what was not shown again is gone
##
## show_item(key, control, model, spec). spec, all optional:
##   lie     "flat": a model lying on its side, as guns and parts do in shops
##           (default); "up": one standing on its feet (crates, ships, props);
##           "worn": a piece of armour, model "<slot>:<set>"
##   yaw, pitch   how it is turned to begin with, radians
##   spin    turned on by this much a second; drag: turned by dragging
##   glow    the colour it stands in; dim: 0..1, shown faint
##   card    the control whose edge glows with it
##   room    the share of the rectangle it fills (0.86)
##   fit     true: sized by how it looks from where you see it, not by its
##           length and height, so a deep model never spills out
##   base    a round projector under it; stand: it stands on it, not over it
##   clip    true: nothing of it shows outside its rectangle
##   life    whether it leans and drifts (true)
##   wake    with life false: turns a little while pointed at (it, or its hover:
##           the card it is on)
##
##   li      the colour slot of what it is made of or carries: an ore's index
##   extra   what stands by it: [{model, p (world units from its middle), k, li}]
##   you     true: your own character, dressed and armed as you are (up);
##           model "" and look, a look to show in place of yours; or figure
##           and draw: anyone else, by a name to keep them under and a
##           function that draws them on a voxel layer
##
## Each is drawn by shaders/voxel_free.gdshader, in perspective, so a gun can
## be tipped up to look down its barrel. pin() says where a point of a model
## is on the page. On a page that scrolls, only the part in sight is drawn.
## calm: a stage of still pictures, drawn again only when something moved
## (page_stage.gd builds whole pages of cards on one).

const Packed := preload("res://src/art/packed_tex.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")

const FREE := preload("res://shaders/voxel_free.gdshader")
const LEAN := Vector2(0.30, 0.16)   # turned this far when the mouse is at the edge
const PIECES := {"helmet": [27.0, 19.0, 17.0], "torso": [18.0, 24.0, 21.0], "legs": [7.0, 18.0, 16.0], "pack": [18.0, 25.0, 25.0]}     # a piece of armour: its middle, width, height
const BASE := "vx_at_projector"

var g
var vp: SubViewport
var vox                          # only to look models up, and for its colours
var holder: Node2D
var pic: TextureRect
var items := {}                  # key -> what is shown there
var order: Array = []
var mouse := Vector2.ZERO        # -1..1 over the page, eased
var t := 0.0
var held = null                  # the item being dragged
var step := Callable()           # called with the time passed, before anything is placed
var over := Callable()           # called with the stage to draw over the models: lines, sparks
var top: Control
var fine := 2.0                  # picture points to a page point
var part := Rect2()              # the part of the page that is drawn
var calm := false                # draw again only when something on it moved
var seen_as := 0                 # what was drawn last, as a number
var again := 0                   # frames still to draw whatever moved

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.touch:
		fine = 1.5
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	vox = Voxel.new(null)
	var lay = g.vworld.layer if g.get("vworld") != null and g.vworld != null else null
	if lay != null:
		vox.tints_img.copy_from(lay.tints_img)
	holder = Node2D.new()
	vp.add_child(holder)
	pic = TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	top = Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.draw.connect(func():
		if over.is_valid():
			over.call(top))
	add_child(top)
	resized.connect(_fit)

## The page over its stage: both fill the same box. front: the models over the
## page instead, for pages whose plates would hide them.
static func under(stage: Control, page: Control, front := false) -> MarginContainer:
	var m := MarginContainer.new()
	if stage.get_parent() != null:
		stage.get_parent().remove_child(stage)
	m.add_child(page if front else stage)
	m.add_child(stage if front else page)
	return m

## A long page is mostly out of sight: the picture is no bigger than the window
## it scrolls in, and goes along with it.
func _fit():
	var win := Rect2(Vector2.ZERO, size)
	var n := get_parent()
	while n is Control:
		if n is ScrollContainer:
			var r := Rect2(get_global_transform().affine_inverse() * (n as Control).global_position, (n as Control).size)
			win.size = Vector2(minf(size.x, r.size.x), minf(size.y, r.size.y))
			win.position = r.position.clamp(Vector2.ZERO, size - win.size)
			break
		n = n.get_parent()
	if win == part:
		return
	part = win
	var px := Vector2i(clampi(int(win.size.x * fine), 32, 4096), clampi(int(win.size.y * fine), 32, 4096))
	if vp.size != px:
		vp.size = px
	pic.position = win.position
	pic.size = win.size
	holder.scale = Vector2(px) / win.size.max(Vector2.ONE)
	holder.position = -win.position * holder.scale

func _notification(what: int):
	if what == NOTIFICATION_PREDELETE and is_instance_valid(vox):
		vox.free()

# ---------------------------------------------------------------- what is on it

func begin():
	order.clear()
	seen_as = 0

func finish():
	for k in items.keys():
		if not order.has(k):
			for c in items[k].get("cubes", []):
				c.queue_free()
			if items[k].has("frame"):
				items[k].frame.queue_free()
			items.erase(k)

func show_item(key: String, at: Control, model: String, spec := {}) -> Dictionary:
	var it: Dictionary = items.get(key, {"turn": Vector2.ZERO, "swell": 0.0, "born": t, "way": Basis.IDENTITY})
	if str(it.get("model", model)) != model:
		it.turn = Vector2.ZERO           # something else now stands there
	it.merge({"at": at, "model": model, "li": 0, "figure": "", "look": {}, "you": false, "lie": "flat", "yaw": 0.0, "pitch": 0.0, "spin": 0.0, "drag": false, "glow": Color(0, 0, 0, 0), "dim": 0.0, "card": null, "room": 0.86, "base": false, "stand": false, "clip": false, "life": true, "wake": false, "hover": null, "extra": []}, true)
	it.merge(spec, true)
	items[key] = it
	order.append(key)
	if it.drag and not at.has_meta("stage_drag"):
		at.set_meta("stage_drag", true)
		at.mouse_default_cursor_shape = Control.CURSOR_DRAG
		at.gui_input.connect(func(e): _drag(key, at, e))
	return it

func _drag(key: String, at: Control, e: InputEvent):
	if not items.has(key):
		return
	var it: Dictionary = items[key]
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = key if e.pressed else null
		it.idle = 0.0
		at.accept_event()
	elif e is InputEventMouseMotion and held == key:
		it.turn += Vector2(e.relative.x * 0.011, e.relative.y * 0.009)
		it.turn.y = clampf(it.turn.y, -1.25, 1.25)
		at.accept_event()

## The rectangle of an item on the page.
func rect(it: Dictionary) -> Rect2:
	var c = it.at
	if not is_instance_valid(c) or not c.is_inside_tree():
		return Rect2()
	return Rect2(get_global_transform().affine_inverse() * c.global_position, c.size)

# ------------------------------------------------------------------ how it turns

## Which way a model's own axes point when it faces you, as you see it: x to
## the right, y up, z towards you.
static func facing(lie: String) -> Basis:
	return Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1)) if lie == "flat" else Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 1, 0))

static func turned(lie: String, yaw: float, pitch: float) -> Basis:
	return Basis(Vector3(1, 0, 0), pitch) * Basis(Vector3(0, 1, 0), yaw) * facing(lie)

func _process(dt: float):
	if not is_visible_in_tree() or size.x < 4.0:
		return
	t += dt
	_fit()
	if step.is_valid():
		step.call(dt)
	var m := (get_global_transform().affine_inverse() * get_global_mouse_position()) / size * 2.0 - Vector2.ONE
	if g.touch or absf(m.x) > 1.3 or absf(m.y) > 1.3:
		m = Vector2.ZERO
	mouse = mouse.lerp(m, clampf(dt * 5.0, 0.0, 1.0))
	var here := get_global_mouse_position()
	var reads := 2                   # new models read from disk in one frame
	for k in order:
		var it: Dictionary = items[k]
		var r := rect(it)
		if calm and not part.intersects(r):
			it.erase("mid")              # out of sight: not even read yet
			continue
		if calm and not it.you and it.lie != "worn" and not vox.sprites.has(it.model):
			if reads <= 0:
				it.erase("mid")
				continue
			reads -= 1
		var under = it.hover if it.hover is Control and is_instance_valid(it.hover) else it.at
		var lit: bool = (it.life or it.wake) and not g.touch and r.has_area() and (not calm or part.has_point(get_global_transform().affine_inverse() * here)) and Rect2(under.global_position, under.size).has_point(here)
		it.swell = lerpf(it.swell, 1.0 if lit else 0.0, clampf(dt * 9.0, 0.0, 1.0))
		if it.swell < 0.004 and not lit:
			it.swell = 0.0
		it.idle = float(it.get("idle", 9.0)) + dt
		if held != k:
			if it.spin != 0.0:
				it.turn.x += dt * it.spin
			elif it.idle > 6.0:            # left alone it comes back to face you
				it.turn = it.turn.lerp(Vector2(roundf(it.turn.x / TAU) * TAU, 0.0), clampf(dt * 1.2, 0.0, 1.0))
		else:
			it.idle = 0.0
		var i := float(order.find(k))
		var lean := Vector2.ZERO
		if it.life:
			lean = Vector2(mouse.x * LEAN.x, mouse.y * LEAN.y) + Vector2(sin(t * 0.7 + i * 1.9) * 0.07, sin(t * 0.9 + i * 2.7) * 0.035)
		elif it.wake:
			it.woke = float(it.get("woke", 0.0)) + dt if it.swell > 0.0 else 0.0
			lean = Vector2(0.5 * sin(float(it.woke) * 1.3) * it.swell, 0.0)
		it.now = Vector2(float(it.yaw) + it.turn.x + lean.x, clampf(float(it.pitch) + it.turn.y + lean.y, -1.4, 1.4))
		_place(it, r, i)
	if calm:
		var now := _state()
		if now != seen_as:
			seen_as = now
			again = 2
		elif again <= 0:
			return
		again -= 1
		_models()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif not g.touch or Engine.get_process_frames() % 2 == 0:      # half as often on a phone
		_models()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	top.queue_redraw()

## Everything that shows, as a number: the same as last time means nothing moved.
func _state() -> int:
	var l: Array = [part, vp.size]
	for k in order:
		var it: Dictionary = items[k]
		if it.has("mid"):
			l.append([k, it.mid, it.k, it.way, it.dim, it.li, it.r, it.vol.is_empty()])
	return hash(l)

## Its scale and middle on the page.
func _place(it: Dictionary, r: Rect2, i: float):
	it.r = r
	if it.lie == "worn":
		var pc: Array = PIECES.get(str(it.model).get_slice(":", 0), [17.0, 20.0, 20.0])
		it.vol = worn(it.model)
		it.pivot = Vector3(0, 0, pc[0])
	elif it.get("you", false):
		it.vol = _lay(it.figure, it.draw) if str(it.figure) != "" else person(it.get("look", {}))
		it.pivot = Vector3(0, 0, 18.0)
	else:
		it.vol = volume(vox.worn(it.model, Color8(int(it.li), 0, 0)))
	var vol: Dictionary = it.vol
	var big := Vector3(20, 20, 20)
	if it.lie == "worn":
		var pc: Array = PIECES.get(str(it.model).get_slice(":", 0), [17.0, 20.0, 20.0])
		big = Vector3(pc[1], pc[1], pc[2])
	elif it.get("you", false):
		big = Vector3(24, 26, 40)
		if it.get("fit", false) and not vol.is_empty():
			var full := Vector3(vol.size) * float(vol.unit)
			big = Vector3(minf(full.x, 20.0), minf(full.y, 20.0), full.z)      # a gun held out doesn't make them small
			it.pivot = Vector3(0, 0, big.z * 0.5)
	elif not vol.is_empty():
		big = Vector3(vol.size) * float(vol.unit)
		it.pivot = Vector3(0, 0, float(it.deep) if it.has("deep") else big.z * 0.5)
	if it.has("big"):                # keep the scale of another size (a gun with nothing on it)
		big = it.big
	var wide := maxf(big.x, big.y * 0.6) if it.lie != "flat" else big.x
	var high := big.y if it.lie == "flat" else big.z
	var k := minf(r.size.x / wide, r.size.y / high) * float(it.room)
	if it.get("fit", false):
		var way := turned(it.lie, it.yaw, it.pitch)
		var box := _reach(way, Vector3.ZERO, big)
		for x in it.extra:
			if x.get("fit", true):
				var w := volume(x.model)
				if not w.is_empty():
					box = box.merge(_reach(way, x.p, Vector3(w.size) * float(w.unit) * float(x.get("k", 1.0))))
		wide = box.size.x
		high = box.size.y
		k = minf(r.size.x / wide, r.size.y / high) * float(it.room)
		it.off = Vector2(-box.get_center().x, box.get_center().y) * k
	k *= float(it.get("zoom", 1.0)) * (1.0 + 0.07 * it.swell)
	it.k = k
	it.tall = high * k
	it.wide = wide * k
	it.mid = r.get_center() + it.get("off", Vector2.ZERO)
	if it.life:
		it.mid.y += sin(t * 1.1 + i * 1.7) * minf(3.0, r.size.y * 0.012) - 3.0 * it.swell
	it.way = turned(it.lie, it.now.x, it.now.y)

## The room a box round p takes up as you look at it, y up.
static func _reach(way: Basis, p: Vector3, big: Vector3) -> Rect2:
	var c := way * p
	var h := (way.x.abs() * big.x + way.y.abs() * big.y + way.z.abs() * big.z) * 0.5
	return Rect2(c.x - h.x, c.y - h.y, h.x * 2.0, h.y * 2.0)

## Where a point of an item's model is on the page: p in world units from the
## model's middle, along its own axes.
func pin(key: String, p: Vector3) -> Vector2:
	var it = items.get(key)
	if it == null or not it.has("mid"):
		return Vector2.ZERO
	return it.mid + seen(it.way * p, _eye(it)) * it.k

## A step in space (right, up, towards you) as it looks from that far away.
static func seen(q: Vector3, eye: float) -> Vector2:
	return Vector2(q.x, -q.y) * eye / maxf(eye - q.z, 1.0)

## How far away you are, world units: near enough to see the depth.
func _eye(it: Dictionary) -> float:
	return maxf(maxf(it.r.size.x, it.r.size.y) / it.k, 30.0) * 1.9

# ------------------------------------------------------------------------ models

## A model as voxel_free.gdshader reads it: {tex, who, size (voxels), cols,
## first, unit (world units to a voxel)}. {} when there is no such model.
func volume(nm: String) -> Dictionary:
	var s = vox.sprite(nm)
	if s == null or not s.get("volume_atlas", false):
		return {}
	if "file" in s.tex:              # packed (art/packed_tex.gd): the data map takes four tiles, and it may stand in two rows
		var n := 4 + int(s.depth)
		return {"tex": s.tex, "who": null, "size": Vector3i(int(s.w), int(s.h), int(s.depth)), "cols": n if s.tex.get_height() == int(s.h) else (n + 1) / 2, "first": 4, "unit": Voxel.VOXEL * float(s.get("fine", 1.0))}
	return {"tex": s.tex, "who": null, "size": Vector3i(int(s.w), int(s.h), int(s.depth)), "cols": 1 + int(s.depth), "first": 1, "unit": Voxel.VOXEL * float(s.get("fine", 1.0))}

## People are many models worn on each other; here they are laid into one, so
## light, shade and turning treat them as one body.
static var _made := {}
static var _clean := {}

func person(look := {}) -> Dictionary:
	var p = g.personal
	var who := look if not look.is_empty() else p.look() as Dictionary
	var key := JSON.stringify([who, p.st().guns if look.is_empty() else [], p.st().gun if look.is_empty() else 0, p.bareheaded() if look.is_empty() else false])
	return _lay(key, func(v): p.draw(v, Vector2.ZERO, 0.0, 0.0, 0.0, "idle", look))

func worn(what: String) -> Dictionary:
	var slot := what.get_slice(":", 0)
	var key := what.get_slice(":", 1)
	var cloth := Color(61.0 / 255.0, 0, 0, 1)
	var put := func(v):
		match slot:
			"helmet":
				v.put("vx_chr_helmet_" + key, Vector2.ZERO, 0.0, 1.0, Color(60.0 / 255.0, 0, 0, 1))
			"torso":
				Suits.put_torso(v, key, Vector2.ZERO, 0.0, cloth, 0.0, 0.0)
				Personal.put_arms(v, key, "idle", Vector2.ZERO, 0.0, cloth, 0.0, 0.01)
			"legs":
				v.put("vx_chr_legs_%s_idle" % key, Vector2.ZERO, 0.0, 1.0, cloth)
			"pack":
				v.put("vx_chr_pack_" + key, Vector2.ZERO, 0.0, 1.0, cloth)
	return _lay(what, put)

const UNIT := 0.25               # the finest voxels people have (their heads)

## Lay everything draw puts down into one volume, the nearest last.
func _lay(key: String, draw: Callable) -> Dictionary:
	if _made.has(key):
		return _made[key]
	if _made.size() > 24:
		_made.clear()
	vox.view_tan = 0.0
	vox.queue.clear()
	draw.call(vox)
	var parts: Array = vox.queue.filter(func(q): return not q[2] is Rect2 and q[7] > 0.0)
	vox.queue.clear()
	parts.sort_custom(func(a, b): return a[0] < b[0])
	var cell := Voxel.VOXEL * UNIT
	var l: Array = []
	var lo := Vector3i(999, 999, 999)
	var hi := -lo
	for q in parts:
		var m := maxi(1, roundi(float(q[4]) / UNIT))
		var im := _solid(q[1])
		if im == null:
			continue
		var n := Vector3i(int(q[7]), im.get_height(), int(im.get_width() / int(q[7])) - 1)
		var o := Vector3i(roundi(q[2].x / cell - n.x * m * 0.5), roundi(q[2].y / cell - n.y * m * 0.5), roundi(float(q[9]) / cell) if q.size() <= 10 else 0)
		l.append([im, n, m, o, q[5]])
		lo = Vector3i(mini(lo.x, o.x), mini(lo.y, o.y), mini(lo.z, o.z))
		hi = Vector3i(maxi(hi.x, o.x + n.x * m), maxi(hi.y, o.y + n.y * m), maxi(hi.z, o.z + n.z * m))
	if l.is_empty():
		return {}
	# the middle stays the middle, and the feet the feet
	var hx := maxi(-lo.x, hi.x)
	var hy := maxi(-lo.y, hi.y)
	lo.z = mini(lo.z, 0)
	var sz := Vector3i(hx * 2, hy * 2, mini(hi.z - lo.z, 255))
	var cols := maxi(1, 2048 / sz.x)
	var rows := ceili(float(sz.z) / cols)
	var out := Image.create(cols * sz.x, rows * sz.y, false, Image.FORMAT_RGBA8)
	var own := Image.create(cols * sz.x, rows * sz.y, false, Image.FORMAT_RGBA8)
	for e in l:
		var im: Image = e[0]
		var n: Vector3i = e[1]
		var m: int = e[2]
		var tint: Color = e[4]
		if m > 1:
			im = im.duplicate()
			im.resize(im.get_width() * m, im.get_height() * m, Image.INTERPOLATE_NEAREST)
		var flat := Image.create(n.x * m, n.y * m, false, Image.FORMAT_RGBA8)
		flat.fill(Color(tint.r, 1.0 if absf(tint.g - 0.9) < 0.01 or absf(tint.g - 0.86) < 0.01 else 0.0, 0.0, 1.0))
		for z in range(n.z):
			var src := Rect2i(n.x * m * (1 + z), 0, n.x * m, n.y * m)
			var cut := im.get_region(src)
			if cut.is_invisible():
				continue
			for j in range(m):
				var h: int = e[3].z - lo.z + z * m + j
				if h >= sz.z:
					break
				var to := Vector2i(h % cols * sz.x + e[3].x + hx, h / cols * sz.y + e[3].y + hy)
				out.blit_rect_mask(cut, cut, Rect2i(Vector2i.ZERO, cut.get_size()), to)
				own.blit_rect_mask(flat, cut, Rect2i(Vector2i.ZERO, cut.get_size()), to)
	var book: Color = (l[0][0] as Image).get_pixel(0, 0)
	for e in l:                      # colours of one model's own (voxlib.py BOOKS)
		var b: Color = (e[0] as Image).get_pixel(0, 0)
		if b.a > 0.0 and b.a < 32.0 / 255.0:
			book = b
	if out.get_pixel(0, 0).a < 0.5:
		out.set_pixel(0, 0, Color(0, 0, 0, book.a if book.a < 32.0 / 255.0 else 0.0))
	_made[key] = {"tex": ImageTexture.create_from_image(out), "who": ImageTexture.create_from_image(own), "size": sz, "cols": cols, "first": 0, "unit": cell}
	return _made[key]

## A model's picture without the stand-ins that hide things behind it.
static func _solid(t: Texture2D) -> Image:
	var id := t.get_rid().get_id()
	if _clean.has(id):
		return _clean[id]
	if _clean.size() > 60:
		_clean.clear()
	var im := Packed.pixels(t)
	if im == null or im.is_empty():
		return null
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	var d := im.get_data()
	for m in [238, 239]:
		var i := d.find(m)
		while i >= 0:
			if i % 4 == 0:
				d[i + 3] = 0
			i = d.find(m, i + 1)
	im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, d)
	_clean[id] = im
	return im

# ------------------------------------------------------------------------ drawing

## One model on the page: a square of the picture, and the shader does the rest.
class Cube extends Node2D:
	var half := 10.0
	func _draw():
		draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), Color.WHITE)

func _cube(it: Dictionary, i: int) -> Cube:
	var l: Array = it.get_or_add("cubes", [])
	while l.size() <= i:
		var c := Cube.new()
		c.material = ShaderMaterial.new()
		c.material.shader = FREE
		c.material.set_shader_parameter("palette", load(Voxel.DIR + "palette.png"))
		c.material.set_shader_parameter("coats", load(Voxel.DIR + "coats.png"))
		c.material.set_shader_parameter("tints", vox.tints_tex)
		if it.clip and not it.has("frame"):
			it.frame = Control.new()
			it.frame.clip_contents = true
			it.frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(it.frame)
		(it.frame if it.clip else holder).add_child(c)
		l.append(c)
	return l[i]

func _models():
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	var z := 0
	for key in order:
		var it: Dictionary = items[key]
		var used := 0
		if it.has("mid") and (it.r as Rect2).has_area() and part.intersects(it.r):
			var eye := _eye(it)
			if it.has("frame"):
				it.frame.position = it.r.position
				it.frame.size = it.r.size
			if it.base:
				var b := volume(BASE)
				if not b.is_empty():
					_put(it, used, z, b, foot(it), turned("up", PI * 0.5 + it.now.x * 0.25, (it.now.y if it.stand else 0.24 + it.now.y * 0.4)), Vector3(0, 0, float(b.size.z) * b.unit), base_w(it) / (float(b.size.x) * b.unit), eye * it.k / base_w(it) * float(b.size.x) * b.unit, {})
					used += 1
			var behind: Array = []
			var ahead: Array = []
			for e in it.extra:
				((ahead if (it.way * (e.p as Vector3)).z > -1.0 else behind) as Array).append(e)
			for e in behind + [null] + ahead:
				if e == null:
					_put(it, used, z + used, it.vol, it.mid, it.way, it.pivot, it.k, eye, {"flash": it.get("flash", 0.0), "dim": it.dim, "li": 0 if vox.lots.has(int(it.li)) else it.li})
				else:
					var v := volume(e.model)
					if v.is_empty():
						continue
					var q: Vector3 = it.way * (e.p as Vector3)
					var near := eye / maxf(eye - q.z, 1.0)
					_put(it, used, z + used, v, it.mid + seen(q, eye) * it.k, it.way, Vector3(0, 0, float(v.size.z) * v.unit * 0.5), it.k * near * float(e.get("k", 1.0)), eye, e)
				used += 1
		z += used + 1
		var l: Array = it.get("cubes", [])
		for i in range(l.size()):
			l[i].visible = i < used

## pivot: the point of the model at `to` on the page, world units from its
## middle and its foot.
func _put(it: Dictionary, i: int, z: int, v: Dictionary, to: Vector2, way: Basis, pivot: Vector3, k: float, eye: float, e: Dictionary):
	var c := _cube(it, i)
	if v.is_empty():
		c.half = 0.0
		return
	c.z_index = mini(z, 4000)
	c.position = to - (it.r.position if it.has("frame") else Vector2.ZERO)
	var n := Vector3(v.size)
	var mid := Vector3(n.x * 0.5, n.y * 0.5, 0.0) + pivot / float(v.unit)
	var r := 0.0                 # the circle it can show in
	for a in range(8):
		var q: Vector3 = way * (Vector3(n.x * (a & 1), n.y * ((a >> 1) & 1), n.z * ((a >> 2) & 1)) - mid) * float(v.unit)
		r = maxf(r, maxf(absf(seen(q, eye).x), absf(seen(q, eye).y)) * k)
	r = ceilf(r) + 2.0
	if absf(c.half - r) > 0.5:
		c.half = r
		c.queue_redraw()
	var m: ShaderMaterial = c.material
	m.set_shader_parameter("atlas", v.tex)
	m.set_shader_parameter("mixed", v.who != null)
	if v.who != null:
		m.set_shader_parameter("who", v.who)
	m.set_shader_parameter("size", v.size)
	m.set_shader_parameter("cols", v.cols)
	m.set_shader_parameter("first", v.first)
	m.set_shader_parameter("way", way)
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("px", k * float(v.unit))
	m.set_shader_parameter("eye", eye / float(v.unit))
	var col: Color = it.glow
	m.set_shader_parameter("rim_col", Vector3(col.r, col.g, col.b) * 0.7 if col.a > 0.0 else Vector3(0.35, 0.6, 0.75))
	m.set_shader_parameter("li", int(e.get("li", 0)))
	m.set_shader_parameter("flash", e.get("flash", 0.0))
	m.set_shader_parameter("dim", e.get("dim", 0.0))
	m.set_shader_parameter("ghost", e.get("ghost", Color(0, 0, 0, 0)))

## Where the projector under an item is, and how wide.
func foot(it: Dictionary) -> Vector2:
	if it.stand:
		return it.mid + seen(it.way * -(it.pivot as Vector3), _eye(it)) * it.k + Vector2(0, 1.0)
	return Vector2(it.r.get_center().x, it.r.end.y - it.r.size.y * 0.16)

func base_w(it: Dictionary) -> float:
	return minf(it.r.size.x * 0.62, it.r.size.y * 0.95) if not it.stand else minf(it.r.size.x * 0.8, 34.0 * it.k)

## Behind the models: the glow each one stands in, and the projector's light.
func _draw():
	for key in order:
		var it: Dictionary = items[key]
		if not it.has("mid") or not (it.r as Rect2).has_area():
			continue
		var col: Color = it.glow
		if it.card is Control and is_instance_valid(it.card):
			var cr := Rect2(get_global_transform().affine_inverse() * it.card.global_position, it.card.size)
			for i in range(5):
				draw_rect(cr.grow(1.0 + i * 1.6), Color(col, (0.16 + 0.10 * it.swell + (0.0 if calm else 0.03 * sin(t * 1.6 + cr.position.y))) * (1.0 - i * 0.19)), false, 2.0)
		if col.a > 0.0:
			halo(self, it.mid, Vector2(minf(it.r.size.x * 0.5, maxf(it.wide * 0.75, it.tall * 1.3)), minf(it.r.size.y * 0.55, it.tall * 1.25)), col, (0.42 + (0.0 if calm else 0.05 * sin(t * 1.6 + it.mid.y)) + 0.16 * it.swell) * col.a)
		if it.base:
			var f := foot(it)
			var w := base_w(it) * 0.30
			var ray := col if col.a > 0.0 else Color(0.36, 0.9, 1.0)
			var top_y: float = maxf(it.r.position.y, f.y - it.r.size.y * 0.8)
			for i in range(6):       # a cone that fades out to its sides
				var s := 1.0 - i * 0.16
				var a := 0.035 + 0.004 * sin(t * 9.0 + i)
				draw_polygon(PackedVector2Array([Vector2(f.x - w * s, f.y), Vector2(f.x + w * s, f.y), Vector2(f.x + w * 2.0 * s, top_y), Vector2(f.x - w * 2.0 * s, top_y)]),
					PackedColorArray([Color(ray, a), Color(ray, a), Color(ray, 0.0), Color(ray, 0.0)]))

static var _soft: GradientTexture2D

## A soft oval of light.
static func halo(ci: CanvasItem, c: Vector2, half: Vector2, col: Color, a: float):
	if _soft == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = gr
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 128
		_soft.height = 128
	ci.draw_texture_rect(_soft, Rect2(c - half * 1.25, half * 2.5), false, Color(col, a))
