extends ImageTexture
## A voxel model on the graphics card at a quarter of the size. A volume atlas
## (shaders/voxel.gdshader) is RGBA, but its slices only use red, so the browser
## build keeps it as one byte a texel. Phones take the graphics away from a page
## that uses too much of their memory ("Starting in a browser", docs/SYSTEMS.md).
##
## Laid out in panels as wide as the model: the data map takes four, its bytes
## in a row (r, g, b, a of the first column, then of the next), then one a slice.
## Too wide for one row, the panels go in two, and a few empty texels at the
## right end tell the shader so: its width is then no multiple of the panels.
## The shader knows a packed model by its corner, which reads (x, 0, 0, 1).

const DIR := "res://assets/voxel/"
const WIDE := 8192               # wider than this goes in two rows

static var on := OS.has_feature("web") or "--pack" in OS.get_cmdline_user_args()
## Little graphics memory: let go of what isn't on screen (phones; --pack to try).
static func lean() -> bool:
	return "--pack" in OS.get_cmdline_user_args() or load("res://src/core/render_scale.gd").phone()

static var _open := {}           # model name -> WeakRef of its texture: every layer shares one

var w := 0                       # the model: data map size and slices
var h := 0
var d := 0
var file := ""                   # the model it was read from ("" for one made in play)

## The texture of a model's file, packed where that is on.
static func open(name: String, s: Dictionary) -> Texture2D:
	var path := DIR + name + ".png"
	if not on or not s.get("volume_atlas", false):
		return load(path)
	var old = _open[name].get_ref() if _open.has(name) else null
	if old != null:
		return old
	var im := read_file(path)
	var t: Texture2D = of(im, int(s.w), int(s.h), int(s.depth), true) if im != null else load(path)
	if t is ImageTexture and "file" in t:
		t.file = path
		_open[name] = weakref(t)
	return t

## A texture of an RGBA volume atlas made in play. clean: for pack(), which
## may then use the picture up.
static func of(im: Image, w_: int, h_: int, d_: int, clean := false) -> Texture2D:
	var made: Image = pack(im, w_, h_, d_, clean) if on else null
	if made == null:
		return ImageTexture.create_from_image(im)
	var t = new()
	t.w = w_
	t.h = h_
	t.d = d_
	t.set_image(made)
	return t

## clean: im's empty texels hold nothing in red, and im may be changed. The
## models' files are like that (tools/voxel_imports.py), and packing one then
## takes a fraction of the time.
static func pack(im: Image, w_: int, h_: int, d_: int, clean := false) -> Image:
	if im.get_width() != w_ * (1 + d_) or im.get_height() != h_ or d_ < 1:
		return null
	if im.is_compressed() or im.has_mipmaps() or im.get_format() != Image.FORMAT_RGBA8:
		im = im.duplicate()
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
	var whole := Rect2i(0, 0, w_ * (1 + d_), h_)
	var map := im.get_region(Rect2i(0, 0, w_, h_))
	var red := im
	if not clean:
		# only the solid: the import left the colour of what is near in empty texels
		red = Image.create_empty(whole.size.x, h_, false, Image.FORMAT_RGBA8)
		red.blit_rect_mask(im, im, whole, Vector2i.ZERO)
	red.convert(Image.FORMAT_R8)
	var n := 4 + d_
	var bytes := Image.create_from_data(w_ * 4, h_, false, Image.FORMAT_R8, map.get_data())
	if w_ * n <= WIDE:
		var one := Image.create_empty(w_ * n, h_, false, Image.FORMAT_R8)
		one.blit_rect(bytes, Rect2i(0, 0, w_ * 4, h_), Vector2i.ZERO)
		one.blit_rect(red, Rect2i(w_, 0, w_ * d_, h_), Vector2i(w_ * 4, 0))
		return one
	var cols := (n + 1) / 2
	var pad := 1 if (w_ * cols + 1) % n else 2
	if cols < 4 or pad >= cols:
		return null
	var two := Image.create_empty(w_ * cols + pad, h_ * 2, false, Image.FORMAT_R8)
	two.blit_rect(bytes, Rect2i(0, 0, w_ * 4, h_), Vector2i.ZERO)
	two.blit_rect(red, Rect2i(w_, 0, w_ * (cols - 4), h_), Vector2i(w_ * 4, 0))
	two.blit_rect(red, Rect2i(w_ * (cols - 3), 0, w_ * (n - cols), h_), Vector2i(0, h_))
	return two

## The RGBA atlas a texture was made from, for code that works on a model's
## voxels. Use this, not get_image(): that gives the packed bytes.
static func pixels(t: Texture2D) -> Image:
	if t == null:
		return null
	if not "file" in t:
		return t.get_image()
	if t.file != "":
		var im := read_file(t.file)
		if im != null:
			return im
	return unpack(t.get_image(), t.w, t.h, t.d)

## How big an imported picture is, without loading it. Zero if it can't tell.
static func size_of_file(path: String) -> Vector2i:
	var cfg := ConfigFile.new()
	if cfg.load(path + ".import") != OK:
		return Vector2i.ZERO
	var f := FileAccess.open(str(cfg.get_value("remap", "path", "")), FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return Vector2i.ZERO
	f.seek(8)
	var w_ := f.get_32()
	return Vector2i(w_, f.get_32())

## The pixels of a picture's file, by way of the graphics card if need be.
static func source(path: String) -> Image:
	var im := read_file(path)
	return im if im != null else (load(path) as Texture2D).get_image()

static func unpack(im: Image, w_: int, h_: int, d_: int) -> Image:
	if im == null or im.is_empty():
		return null
	im.convert(Image.FORMAT_R8)
	var n := 4 + d_
	var red := Image.create_empty(w_ * (1 + d_), h_, false, Image.FORMAT_R8)
	if im.get_height() == h_:
		red.blit_rect(im, Rect2i(w_ * 4, 0, w_ * d_, h_), Vector2i(w_, 0))
	else:
		var cols := (n + 1) / 2
		red.blit_rect(im, Rect2i(w_ * 4, 0, w_ * (cols - 4), h_), Vector2i(w_, 0))
		red.blit_rect(im, Rect2i(0, h_, w_ * (n - cols), h_), Vector2i(w_ * (cols - 3), 0))
	red.convert(Image.FORMAT_RGBA8)
	# the same bytes three further on: every texel's red is then its alpha,
	# which is what picks the solid ones
	var by := PackedByteArray([0, 0, 0])
	by.append_array(red.get_data())
	by.resize(by.size() - 3)
	var solid := Image.create_from_data(red.get_width(), h_, false, Image.FORMAT_RGBA8, by)
	var out := Image.create_empty(red.get_width(), h_, false, Image.FORMAT_RGBA8)
	out.blit_rect_mask(red, solid, Rect2i(Vector2i.ZERO, red.get_size()), Vector2i.ZERO)
	out.blit_rect(Image.create_from_data(w_, h_, false, Image.FORMAT_RGBA8, im.get_region(Rect2i(0, 0, w_ * 4, h_)).get_data()), Rect2i(0, 0, w_, h_), Vector2i.ZERO)
	return out

## How tall the model's data map is: a packed texture can be two of them.
static func height(t: Texture2D) -> float:
	return float(t.h) if "file" in t else t.get_size().y

## Bytes of graphics memory the models read from files take now.
static func total() -> int:
	var n := 0
	for k in _open.keys():
		var t = _open[k].get_ref()
		if t == null:
			_open.erase(k)
		else:
			n += t.bytes_used()
	return n

func bytes_used() -> int:
	return get_width() * get_height()

## The picture in an imported file, without a trip over the graphics card
## (load() puts it there whole first). null if it is not the lossless kind.
static func read_file(path: String) -> Image:
	# (as text: a ConfigFile takes ten times as long)
	var txt := FileAccess.get_file_as_string(path + ".import")
	var f := FileAccess.open(txt.get_slice("\npath=\"", 1).get_slice("\"", 0), FileAccess.READ) if txt.contains("\npath=\"") else null
	if f == null or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return null
	f.seek(36)
	var kind := f.get_32()        # 1 PNG, 2 WebP (CompressedTexture2D.DataFormat)
	f.seek(52)
	var data := f.get_buffer(f.get_32())
	var im := Image.new()
	var err := im.load_webp_from_buffer(data) if kind == 2 else (im.load_png_from_buffer(data) if kind == 1 else FAILED)
	if err != OK or im.is_empty():
		return null
	im.convert(Image.FORMAT_RGBA8)
	return im
