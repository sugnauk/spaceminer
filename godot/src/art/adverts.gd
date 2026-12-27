extends RefCounted
## Adverts, campaign posters, wanted bills, graffiti and news screens, reached
## as g.adverts. Each is a real voxel model: an empty frame from the pipeline
## (art/voxel/pipeline/adverts.py) whose sheet of blank cells is filled in here
## with a picture and lettering, cell by cell. So an advert shows what the game
## really sells, an arrow points at the shop that is really there, and the news
## walls carry the real news (galaxy/news.gd).
##
## slot() files what one frame shows and gives back a model name ("vx_ad#...")
## that goes anywhere a model name does. voxel.gd sprite() knows it as the
## empty frame; put() asks now() for what is on it at this moment.
## art() names a board or a painting (banners.gd) the same way (ships, guns,
## dishes, shops and campaigns have a board each); the voxel sheets are for what changes: prices,
## notices, wanted bills, the news.
## Where they hang: planets/city_adverts.gd and stations/hall_adverts.gd.
## The words: ad_copy.gd.

const Packed := preload("res://src/art/packed_tex.gd")
const Copy := preload("res://src/art/ad_copy.gd")
const Banners := preload("res://src/art/banners.gd")
const WallPaint := preload("res://src/art/wall_paint.gd")
const Sheet := "res://assets/ui/adverts"
const PRE := "vx_ad#"
const NAMES := ["black", "night", "coal", "grey", "silver", "white", "cream", "sand", "brown", "bark", "maroon", "red", "coral", "rust", "orange", "yellow",
	"olive", "green", "lime", "pine", "teal", "cyan", "ice", "blue", "navy", "sky", "violet", "plum", "pink", "lilac", "skin"]
const BOOK0 := 192               # voxlib.py BOOK0: the first of a book's own colours
const NONE := 255
const CAPS := [21, 16, 12, 9, 7, 5]     # the heights the lettering comes in, in cells
const EVERY := 9.0               # seconds a lit frame shows one advert
const PAGE := 8.0                # and a news screen one story
const KEEP := 48                 # pictures a layer keeps
const BUDGET := 2                # new ones painted a frame
const CRAWL := 34.0              # the ticker's speed, cells a second
const NEWS := ["news", "tv"]
const Aftermath := preload("res://src/art/aftermath.gd")
const Holo := preload("res://src/art/ad_holo.gd")
const SPILL := 7                 # of a layer's lights, how many may be adverts

static var g = null
static var ink := {}             # colour name -> number
static var sheet := {}           # {w, data, at}
static var blanks := {}          # frame -> {man, data, tw, th}
static var slots := {}           # name -> {frame, list, off}
static var frame_no := -1
static var painted := 0

func _init(game):
	g = game

# ------------------------------------------------------------------- slots

## A frame that shows these in turn; the model name to put. list: specs (see
## paint()). A news frame ("news", "tv") with no list shows the bulletin.
static func slot(frame: String, list: Array = [], off := 0.0) -> String:
	var nm := "%s%s#%d" % [PRE, frame, hash([list, off])]
	slots[nm] = {"frame": frame, "list": list, "off": off, "last": null}
	return nm

## A board or a painting (art/banners.gd) `wide` across, as a model name: it
## hangs with its foot at the lift it is put at, or stands there on its legs.
static func art(poster: String, wide: float, stand := false) -> String:
	return "%sart#%s#%d%s" % [PRE, poster, roundi(wide), "#stand" if stand else ""]

## The thing itself as a hologram, a live model turning in the air over its
## lamp: `size` across, its middle `up` above where it is put.
static func show(what: String, size: float, up: float, col: Color) -> String:
	return "%sshow#%s#%d#%d#%s" % [PRE, what, roundi(size), roundi(up), col.to_html(false)]

## The model of a banner's goods, "" for one with none that looks right.
static func model_of(poster: String) -> String:
	var k := poster.get_slice("_", 0)
	var key := poster.trim_prefix(k + "_")
	return "vx_ship_" + key if k == "ship" else ("vx_int_food_" + key if k == "food" else "")

## Draw one of these three at pos (voxel.gd put()).
static func hang(v, s: Dictionary, pos: Vector2, lift: float, order, turn := 0.0):
	if s.hang == "show":
		_show(v, s, pos, lift, float(order) if order != null else pos.y)
		return
	if s.hang == "shrine":
		Aftermath.draw_shrine(v, s.who, pos, lift, float(order) if order != null else pos.y, clock())
		return
	if v.rise.is_valid() and Banners.board(s.hang):      # a model of its own: put() raises it again
		lift -= v.rise.call(pos)
	Banners.hang(v, s.hang, pos, lift, s.wide, order, turn, s.stand)
	if s.wide > 40.0 and v.lights.size() < SPILL:
		var c := Banners.tube(s.hang)
		if c != Color.BLACK:                  # its neon on the ground before it
			v.add_light(pos + Vector2(0, 22), minf(lift, 60.0) + 16.0, s.wide * 1.5, c, 0.4)

static func _show(v, s: Dictionary, pos: Vector2, lift: float, order: float):
	v.put("vx_ch_table" if s.wide < 200.0 else "vx_cd_globe_base", pos, 0.0, clampf(s.wide / 160.0, 0.5, 1.3), Color(0, 0, 0, 1), lift, order)
	Holo.draw(v, s.model, pos, lift + s.up + sin(clock() * 0.9 + pos.x) * 3.0, s.wide, s.col, order + 1.0, clock())
	if v.lights.size() < SPILL + 2:
		v.add_light(pos + Vector2(0, 10), lift + 30.0, s.wide * 1.4, s.col, 0.7)

static func is_ad(nm: String) -> bool:
	return nm.begins_with(PRE)

static func frame_of(nm: String) -> String:
	return nm.get_slice("#", 1)

static func size_of(frame: String) -> Vector2i:
	var f: Dictionary = blank(frame).man.face
	return Vector2i(int(f.w), int(f.h))

## The empty frame, as voxel.gd keeps a sprite. "ad" sends put() to now().
static func model(v, nm: String):
	if frame_of(nm) == "show":
		var size := float(nm.get_slice("#", 3))
		return {"name": nm, "w": size / v.VOXEL, "h": size / v.VOXEL, "depth": 40, "clear": true, "hang": "show", "model": nm.get_slice("#", 2), "wide": size, "up": float(nm.get_slice("#", 4)), "col": Color(nm.get_slice("#", 5)), "tex": null}
	if frame_of(nm) == "shrine":
		return {"name": nm, "w": 54.0 / v.VOXEL, "h": 26.0 / v.VOXEL, "depth": 36, "clear": true, "hang": "shrine", "who": nm.get_slice("#", 2), "tex": null}
	if frame_of(nm) in ["house", "course", "hand", "ground"]:
		return WallPaint.model(nm)
	if frame_of(nm) == "art":
		var wide := float(nm.get_slice("#", 3))
		var pic := nm.get_slice("#", 2)
		return {"name": nm, "w": wide / v.VOXEL, "h": 4, "depth": Banners.height(pic, wide) / v.VOXEL, "clear": true, "hang": pic, "wide": wide, "stand": nm.ends_with("#stand"), "tex": null}
	var s = v.sprite("vx_ad_" + frame_of(nm))
	if s == null or not slots.has(nm):
		return s
	s = (s as Dictionary).duplicate()
	s["ad"] = nm
	return s

## What that frame shows now, painted if need be: a few at most each frame, the
## rest keep their old picture (or none) until their turn.
static func now(v, s: Dictionary) -> Dictionary:
	var sl: Dictionary = slots[s.ad]
	var spec := showing(sl)
	if spec.is_empty():
		return s
	var key := "%s|%d" % [sl.frame, hash(spec)]
	var kept: Dictionary = v.ads
	if not kept.has(key):
		var n := Engine.get_process_frames()
		if n != frame_no:
			frame_no = n
			painted = 0
		if painted >= BUDGET:
			return kept.get(sl.last, _bare(s)) if sl.last != null else _bare(s)
		painted += 1
		var made := compose(str(sl.frame), spec)
		if made.is_empty():
			return s
		kept[key] = made
		if kept.size() > KEEP:
			kept.erase(kept.keys()[0])
	sl.last = key
	return kept[key]

## A frame whose turn hasn't come yet is a dark screen; paint isn't there at all.
static func _bare(s: Dictionary) -> Dictionary:
	return {} if s.get("clear", false) else s

static func still() -> bool:
	return g != null and g.get("settings") is Dictionary and bool(g.settings.get("motion", false))

static func clock() -> float:
	return 0.0 if still() else Time.get_ticks_msec() / 1000.0

static func showing(sl: Dictionary) -> Dictionary:
	if (sl.list as Array).is_empty():
		var b := bulletin()
		return b[int((clock() + float(sl.off)) / PAGE) % b.size()]
	return sl.list[int((clock() + float(sl.off)) / EVERY) % sl.list.size()]

# ---------------------------------------------------------------- the news

static var _news: Array = []
static var _news_t := -100.0
static var _crawl := ""

## The stories on air: the last few that reached you, then lighter items. The
## station that shows them belongs to whoever rules where you are.
static func bulletin() -> Array:
	var t := Time.get_ticks_msec() / 1000.0
	if not _news.is_empty() and t - _news_t < 4.0 and t >= _news_t:
		return _news
	_news_t = t
	_news = []
	var outlet := "FREE LANES BULLETIN"
	var words: Array = []
	if g != null and g.get("S") is Dictionary and not g.S.is_empty() and g.get("news") != null:
		var si: int = g.db.system_of(int(g.S.current))
		outlet = str(g.news.outlet(si)[0]).to_upper()
		for e in g.news.feed(5):
			_news.append({"t": "news", "outlet": outlet, "tag": g.news.kind_name(str(e.kind)).to_upper(), "text": str(e.text), "face": _face(str(e.get("who", ""))), "kind": str(e.kind)})
			words.append(str(e.text))
	var day := int(t / 600.0)
	for i in range(maxi(3, 6 - _news.size())):
		var f: Array = Copy.FILLER[(day * 5 + i * 7) % Copy.FILLER.size()]
		_news.append({"t": "news", "outlet": outlet, "tag": f[0], "text": f[1], "face": "", "kind": "filler"})
		words.append(f[1])
	_crawl = "   +   ".join(words).to_upper() + "   +   "
	return _news

static func reset_news():
	_news = []

static func _face(who: String) -> String:
	return who if who != "" and has("face:" + who) else ""

## The running text of a news wall, in the slot under its screen: a strip of
## its own, repainted as it moves. Called by voxel.gd put().
static func ticker(v, s: Dictionary, pos: Vector2, scale: float, lift: float, order):
	bulletin()
	var b := blank("ticker")
	if b.is_empty():
		return
	var face: Dictionary = b.man.face
	var w := int(face.w)
	var h := int(face.h)
	if v.ad_strip.is_empty() or v.ad_strip.text != _crawl:
		var long := width(_crawl, 9)
		var c := {"w": long, "h": h, "px": PackedByteArray()}
		c.px.resize(long * h)
		c.px.fill(int(inks().black))
		text(c, _crawl, 9, 0, 1, "yellow")
		var im: Image = Image.create_from_data(b.tw, b.th, false, Image.FORMAT_RGBA8, b.data)
		v.ad_strip = {"text": _crawl, "long": long, "cells": Image.create_from_data(long, h, false, Image.FORMAT_RGBA8, rgba(c)), "img": im, "tex": ImageTexture.create_from_image(im), "x": -1}
	var st: Dictionary = v.ad_strip
	var x := int(clock() * CRAWL) % int(st.long)
	if x != int(st.x):
		st.x = x
		for r in range(h):
			var q: Array = face.rows[r]
			var at := Vector2i(int(b.man.w) * (1 + int(q[0])) + int(q[2]), int(q[1]))
			var n := mini(w, int(st.long) - x)
			st.img.blit_rect(st.cells, Rect2i(x, r, n, 1), at)
			if n < w:
				st.img.blit_rect(st.cells, Rect2i(0, r, w - n, 1), at + Vector2i(n, 0))
		st.tex.update(st.img)
	var k0 := float(s.ticker[0]) * 2.0                       # its lowest layer, and how far south of the middle that stands
	var u: float = v.VOXEL * scale
	var south: float = (float(s.ticker[1]) + 1.0 - float(s.h) * 0.5 - (float(face.rows[h - 1][1]) - float(b.man.h) * 0.5)) * u
	v.put_tex(st.tex, pos + Vector2(0, south), 0.0, scale, Color(0, 1, 0, 1), float(b.man.depth), lift + k0 * u, (float(order) if order != null else pos.y) + 0.05, float(b.man.w))

# ------------------------------------------------------------------ assets

static func inks() -> Dictionary:
	if ink.is_empty():
		for i in range(NAMES.size()):
			ink[NAMES[i]] = i
	return ink

static func _pixels(path: String) -> Image:
	var tex: Texture2D = load(path)
	var im: Image = tex.get_image() if tex != null else null
	if im == null or im.is_empty():
		return null
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	return im

static func pics() -> Dictionary:
	if sheet.is_empty():
		var f := FileAccess.open(Sheet + ".json", FileAccess.READ)
		var im := _pixels(Sheet + ".png")
		if f == null or im == null:
			return {}
		sheet = {"w": im.get_width(), "data": im.get_data(), "at": JSON.parse_string(f.get_as_text()).at}
	return sheet

static func has(pic: String) -> bool:
	return not pics().is_empty() and pics().at.has(pic)

static func blank(frame: String) -> Dictionary:
	if not blanks.has(frame):
		var path := "res://assets/voxel/vx_ad_" + frame
		var f := FileAccess.open(path + ".json", FileAccess.READ)
		var im := _pixels(path + ".png") if f != null else null
		blanks[frame] = {} if im == null else {"man": JSON.parse_string(f.get_as_text()), "data": im.get_data(), "tw": im.get_width(), "th": im.get_height()}
	return blanks[frame]

# --------------------------------------------------------------- the canvas

static func canvas(w: int, h: int, col := "") -> Dictionary:
	var c := {"w": w, "h": h, "px": PackedByteArray()}
	c.px.resize(w * h)
	c.px.fill(int(inks()[col]) if col != "" else NONE)
	return c

static func rect(c: Dictionary, x: int, y: int, w: int, h: int, col: String):
	var n := int(inks()[col])
	for yy in range(maxi(0, y), mini(c.h, y + h)):
		for xx in range(maxi(0, x), mini(c.w, x + w)):
			c.px[yy * c.w + xx] = n

## One colour into another down the sheet, through a dithered band.
static func fade(c: Dictionary, a: String, b: String, from := 0.35, to := 0.95):
	var na := int(inks()[a])
	var nb := int(inks()[b])
	const D := [0.0, 0.5, 0.125, 0.625, 0.75, 0.25, 0.875, 0.375, 0.1875, 0.6875, 0.0625, 0.5625, 0.9375, 0.4375, 0.8125, 0.3125]
	for y in range(c.h):
		var k := clampf((float(y) / c.h - from) / (to - from), 0.0, 1.0)
		for x in range(c.w):
			c.px[y * c.w + x] = nb if k > D[(y % 4) * 4 + x % 4] else na

## Slanted bands from x on.
static func slash(c: Dictionary, x: int, wide: int, col: String, slant := 0.5):
	for y in range(c.h):
		rect(c, x + int((c.h - y) * slant), y, wide, 1, col)

## Rays from behind something at (x, y).
static func rays(c: Dictionary, x: int, y: int, col: String, n := 9):
	var i := int(inks()[col])
	for yy in range(c.h):
		for xx in range(c.w):
			if fposmod(atan2(yy - y, xx - x) / TAU * n, 1.0) < 0.42:
				c.px[yy * c.w + xx] = i

static func stars(c: Dictionary, n: int, col: String, sd: int):
	for i in range(n):
		var h := hash([sd, i])
		c.px[(absi(h) % int(c.h)) * int(c.w) + absi(h / 977) % int(c.w)] = int(inks()[col])

static func size(pic: String) -> Vector2i:
	if not has(pic):
		return Vector2i.ZERO
	var a: Array = pics().at[pic]
	return Vector2i(int(a[2]), int(a[3]))

## A picture with its top left at (x, y). col: all of it in one colour.
static func draw(c: Dictionary, pic: String, x: int, y: int, col := "", flip := false):
	if not has(pic):
		return
	var a: Array = pics().at[pic]
	var d: PackedByteArray = pics().data
	var sw := int(pics().w)
	var one := int(inks()[col]) if col != "" else -1
	for yy in range(maxi(0, -y), mini(int(a[3]), int(c.h) - y)):
		var from := (int(a[1]) + yy) * sw + int(a[0])
		var to := (y + yy) * int(c.w) + x
		for xx in range(maxi(0, -x), mini(int(a[2]), int(c.w) - x)):
			var i := (from + (int(a[2]) - 1 - xx if flip else xx)) * 4
			if d[i + 3] > 127:
				c.px[to + xx] = one if one >= 0 else d[i]

static func draw_mid(c: Dictionary, pic: String, x: int, y: int, col := "", flip := false):
	var s := size(pic)
	draw(c, pic, x - s.x / 2, y - s.y / 2, col, flip)

static func width(s: String, cap: int) -> int:
	var x := 0
	for ch in s:
		x += (maxi(2, cap / 3) if ch == " " else size("abc:%d:%s" % [cap, ch]).x) + gap(cap)
	return maxi(1, x - gap(cap)) if not s.ends_with(" ") else maxi(1, x)

static func gap(cap: int) -> int:
	return 1 if cap < 16 else 2

## Capital letters cap cells high, their top left at (x, y).
static func text(c: Dictionary, s: String, cap: int, x: int, y: int, col: String, shade := ""):
	if shade != "":
		text(c, s, cap, x + 1, y + 1, shade)
	for ch in s:
		if ch != " ":
			draw(c, "abc:%d:%s" % [cap, ch], x, y, col)
		x += (maxi(2, cap / 3) if ch == " " else size("abc:%d:%s" % [cap, ch]).x) + gap(cap)

## Only what the lettering has: capitals, figures, a few marks.
static func plain(s: String) -> String:
	var out := ""
	for ch in s.replace("’", "'").replace("–", "-").replace("·", "-").to_upper():
		out += ch if ch == " " or has("abc:5:" + ch) else ""
	return out

## s broken into lines no wider than w at this height, or [] if a word is.
static func lines_of(s: String, cap: int, w: int) -> Array:
	var out: Array = []
	var line := ""
	for q in plain(s).split(" ", false):
		if width(q, cap) > w:
			return []
		var more := q if line == "" else line + " " + q
		if width(more, cap) > w:
			out.append(line)
			line = q
		else:
			line = more
	if line != "":
		out.append(line)
	return out

## s as large as it goes in the box (at most `most` lines and `top` high):
## returns the height it took. ax: 0 left, 1 middle, 2 right. Words that would
## be cut short even at the smallest size are left out, unless they must show.
static func fit(c: Dictionary, s: String, box: Rect2i, col: String, ax := 0, top := 21, most := 3, shade := "", low := false, must := false) -> int:
	if s == "" or box.size.x < 8 or box.size.y < 5:
		return 0
	for cap: int in CAPS:
		if cap > top:
			continue
		var ls := lines_of(s, cap, box.size.x)
		var step: int = cap + maxi(2, cap / 4)
		if cap > 5 and (ls.is_empty() or ls.size() > most or ls.size() * step - (step - cap) > box.size.y):
			continue
		var room := mini(most, maxi(1, (box.size.y + step - cap) / step))
		if ls.size() > room or (ls.size() == 1 and width(ls[0], cap) > box.size.x):
			if not must:
				return 0
			ls = ls.slice(0, room)
			ls[-1] = str(ls[-1]) + ".."
		var high: int = ls.size() * step - (step - cap)
		var y: int = box.end.y - high if low else box.position.y
		for l in ls:
			var x: int = box.position.x + (box.size.x - width(l, cap)) * ax / 2
			text(c, l, cap, x, y, col, shade)
			y += step
		return high
	return 0

## An arrow r cells long either side of its middle, pointing along d.
static func arrow(c: Dictionary, x: int, y: int, d: Vector2, r: int, col: String):
	var n := int(inks()[col])
	var way := Vector2.from_angle(roundf(d.angle() / (PI / 4.0)) * PI / 4.0)
	for yy in range(-r, r + 1):
		for xx in range(-r, r + 1):
			var u := Vector2(xx, yy).dot(way)
			var s := absf(Vector2(xx, yy).cross(way))
			if ((u > -r and u <= 0.5 and s < r * 0.3) or (u > 0.0 and u <= r and s <= r - u)) and x + xx >= 0 and x + xx < c.w and y + yy >= 0 and y + yy < c.h:
				c.px[(y + yy) * c.w + x + xx] = n

# ----------------------------------------------------------------- painting

## A spec's picture on a sheet w by h. What there is, by "t":
##   ship {key, name, maker, line, price, where}    food {key, name, zone, line, price, where}
##   gun {key, name, house, line, price}            shop {pic, name, zone, line, dir, far}
##   vote {who, name, line, foot, col}              notice {line, foot, col}
##   wanted {pic, name, crime, pay}                 news {outlet, tag, text, face, kind}
##   tag {pic}
static func paint(spec: Dictionary, w: int, h: int) -> Dictionary:
	match str(spec.t):
		"ship": return _product(spec, w, h, "ship:" + str(spec.key), Copy.MAKERS.get(spec.maker, Copy.MAKERS.Optimus), str(spec.maker))
		"food": return _product(spec, w, h, "food:" + str(spec.key), Copy.FOOD_COL.get(spec.zone, Copy.FOOD_COL.cafe), str(spec.get("shop", Copy.FOOD_SHOPS.get(spec.zone, ""))))
		"gun": return _product(spec, w, h, "gun:" + str(spec.key), Copy.HOUSE_COL.get(spec.house, Copy.HOUSE_COL.kessler), str(spec.maker))
		"shop": return _shop(spec, w, h)
		"vote": return _vote(spec, w, h)
		"notice": return _notice(spec, w, h)
		"wanted": return _wanted(spec, w, h)
		"news": return _story(spec, w, h)
		"tag":
			var c := canvas(w, h)
			draw_mid(c, str(spec.pic), w / 2, h / 2)
			return c
	return canvas(w, h, "black")

static func _product(o: Dictionary, w: int, h: int, pic: String, col: Array, maker: String) -> Dictionary:
	var c := canvas(w, h, col[0])
	fade(c, col[0], col[1], 0.3, 1.0)
	var s := size(pic)
	var sd := absi(hash(o.name))
	var foot := str(o.get("where", ""))
	if plain(maker) == plain(str(o.name)):
		maker = "TODAY"
	if w > h * 1.3:                       # wide: words on the left, the thing itself on the right
		var small := h < 60
		var tw := mini(s.x + 4, int(w * 0.62))
		var mid := Vector2i(w - s.x / 2 - 3, h / 2 + (0 if small else 2))
		if small and s.x > w * 0.5:           # on a small sheet it runs off the edge, clear of its name
			mid.x = w - int(s.x * 0.3)
		if sd % 3 == 0:
			rays(c, mid.x, mid.y, col[1])
		elif sd % 3 == 1:
			slash(c, w - tw - 20, 16, col[3], 0.45)
			slash(c, w - tw + 2, 4, col[3], 0.45)
		else:
			stars(c, w * h / 260, col[3], sd)
		draw_mid(c, pic, mid.x, mid.y)
		var strip := 0 if foot == "" and not o.has("price") else (9 if small else 13)
		var x := 3 if small else 5
		var y := 3 if small else 5
		y += fit(c, maker, Rect2i(x, y, w - x * 2, 7), col[3], 0, 5 if small else 7, 1) + 2
		var room := mini(w - x * 2, w - int(s.x * 0.5))        # its name may reach over the thing, not across it
		var big := fit(c, str(o.name), Rect2i(x, y, room, 22), col[2], 0, 9 if small else 21, 1, col[1])
		if big == 0:
			big = fit(c, str(o.name), Rect2i(x, y, w - x * 2, 22), col[2], 0, 9 if small else 21, 2, col[1], false, true)
		y += big + (3 if small else 5)
		fit(c, str(o.line), Rect2i(x, y, maxi(30, w - s.x - 4 - x), h - y - strip - 2), col[2], 0, 7 if small else 9, 4, col[1])
		if strip > 0:
			rect(c, 0, h - strip, w, strip, "black")
			if o.has("price"):
				fit(c, "₢%s" % o.price, Rect2i(x, h - strip + 2, w / 2, strip - 3), "yellow", 0, 5 if small else 9, 1)
			fit(c, foot, Rect2i(w / 3, h - strip + (2 if small else 3), w - w / 3 - x, strip - 3), "white", 2, 5 if small else 7, 1)
		return c
	# tall: the thing in the middle, its name over it
	var my := int(h * 0.52)
	rays(c, w / 2, my, col[1], 11)
	fit(c, maker, Rect2i(2, 3, w - 4, 12), col[3], 1, 7, 1)
	if s.x > w:                           # too long for the sheet: its nose, coming in from the left
		draw(c, pic, w - s.x - 1, my - s.y / 2)
	else:
		draw_mid(c, pic, w / 2, my)
	fit(c, str(o.name), Rect2i(2, 12, w - 4, int(h * 0.26)), col[2], 1, 16, 2, col[1], false, true)
	var strip2 := 0
	if o.has("price"):
		strip2 = 11
		rect(c, 0, h - strip2, w, strip2, "black")
		fit(c, "₢%s" % o.price, Rect2i(2, h - strip2 + 2, w - 4, 9), "yellow", 1, 7, 1)
	fit(c, str(o.line), Rect2i(2, my + s.y / 2 + 1, w - 4, h - my - s.y / 2 - strip2 - 3), col[2], 1, 7, 3, col[1], true)
	return c

static func _shop(o: Dictionary, w: int, h: int) -> Dictionary:
	var look: Array = Copy.SHOPS.get(o.zone, Copy.SHOPS.contracts)
	var col: Array = look[0]
	var c := canvas(w, h, col[0])
	fade(c, col[0], col[1], 0.4, 1.0)
	var s := size(str(o.pic))
	var d: Vector2 = o.get("dir", Vector2.ZERO)
	if w > h * 1.3:
		var small := h < 60
		var strip := 11 if small else 17
		slash(c, int(w * 0.34), 10, col[1], 0.4)
		var x := 3
		if s.x > 0 and (not small or w > 80):
			var sy := mini(s.y, h - strip - 2)
			rect(c, 2, 2, s.x + 2, sy + 2, col[3])
			draw(c, str(o.pic), 3, 3)
			x = s.x + 8
		if small and s.x > 0:                # the emblem stands over the strip's left end
			strip = 11
		var y := 3 if small else 6
		y += fit(c, str(o.name), Rect2i(x, y, w - x - 3, 18 if small else 28), col[2], 0, 9 if small else 12, 2, col[1]) + (3 if small else 5)
		fit(c, str(o.line), Rect2i(x, y, w - x - 3, h - strip - y - 1), col[2] if col[3] == col[0] else col[3], 0, 5 if small else 9, 2, col[1])
		rect(c, 0, h - strip, w, strip, "black")
		var r := strip / 2 - 1
		if d != Vector2.ZERO:
			arrow(c, r + 3, h - strip / 2 - 1, d, r, "yellow")
		fit(c, str(o.get("far", "COME VISIT US")), Rect2i(r * 2 + 8, h - strip + (3 if small else 4), w - r * 2 - 11, strip - 3), "white", 0, 5 if small else 9, 1, "", false, true)
		return c
	var tiny := h < 60
	var bar := 13 if tiny else 20
	if s.x > 0 and s.x <= w - 2:
		rect(c, (w - s.x) / 2 - 1, 2, s.x + 2, mini(s.y, h) + 2, col[3])
		draw(c, str(o.pic), (w - s.x) / 2, 3)
	var top := s.y + 7 if s.x <= w - 2 else 4
	if h - bar - top < 20:                # little room under a tall emblem: the name goes over its foot
		top = h - bar - 21
		rect(c, 0, top - 2, w, 23, col[0])
	var got := fit(c, str(o.name), Rect2i(2, top, w - 4, mini(30, h - bar - top - 1)), col[2], 1, 9 if w > 45 else 7, 3, col[1], false, true)
	fit(c, str(o.line), Rect2i(2, top + got + 3, w - 4, h - bar - top - got - 5), col[2], 1, 5 if tiny else 7, 3, col[1])
	rect(c, 0, h - bar, w, bar, "black")
	if d != Vector2.ZERO:
		arrow(c, w / 2, h - bar / 2 - 1, d, bar / 2 - 2, "yellow")
	else:
		fit(c, "COME VISIT US", Rect2i(2, h - bar + 3, w - 4, bar - 4), "white", 1, 5, 2)
	return c

static func _vote(o: Dictionary, w: int, h: int) -> Dictionary:
	var col: Array = o.col
	var c := canvas(w, h, col[0])
	var s := size("face:" + str(o.who))
	if w > h * 1.3:
		rays(c, s.x / 2 + 2, h / 2, col[1], 13)
		var strip := 9 if h < 60 else 15
		var x := 4
		if s.x > 0:
			draw(c, "face:" + str(o.who), 2, h - strip - s.y)
			x = s.x + 6
		else:
			_crest(c, w - h / 2, h / 2 - strip / 2, h / 3, col[3])
		var y := 3 if h < 60 else 8
		y += fit(c, str(o.line), Rect2i(x, y, w - x - 2, h - strip - y - 10), col[2], 0, 9 if h < 60 else 16, 3, col[1]) + 4
		fit(c, str(o.name), Rect2i(x, y, w - x - 2, h - strip - y - 1), col[3], 0, 5 if h < 60 else 9, 1, col[1])
		rect(c, 0, h - strip, w, strip, col[3])
		fit(c, str(o.foot), Rect2i(3, h - strip + (2 if h < 60 else 3), w - 6, strip - 3), "black", 1, 5 if h < 60 else 9, 1, "", false, true)
		return c
	var tiny := h < 60
	rays(c, w / 2, h / 2, col[1], 13)
	var band := (12 if tiny else 18)
	if s.x > 0:
		draw(c, "face:" + str(o.who), (w - s.x) / 2, h - band - s.y if not tiny else 15)
	else:
		_crest(c, w / 2, h / 2 + 2, w / 3, col[3])
	fit(c, str(o.line), Rect2i(1, 2, w - 2, 13 if tiny else 24), col[2], 1, 5 if tiny else 9, 2 if tiny else 3, col[1])
	rect(c, 0, h - band, w, band, col[3])
	fit(c, str(o.foot if not tiny else o.name), Rect2i(2, h - band + 2, w - 4, band - 3), "black", 1, 5 if tiny else 7, 2, "", false, true)
	return c

static func _crest(c: Dictionary, x: int, y: int, r: int, col: String):
	var n := int(inks()[col])
	for yy in range(-r, r + 1):
		for xx in range(-r, r + 1):
			var p := Vector2(xx, yy)
			var a := fposmod(p.angle() + PI * 0.5, TAU / 5.0) - TAU / 10.0
			var star := p.length() * cos(absf(a)) + absf(p.length() * sin(a)) * 0.9 < r * 0.42 + absf(a) * r * 0.5
			var ring := p.length() < r and p.length() > r * 0.84
			if (star or ring) and x + xx >= 0 and x + xx < c.w and y + yy >= 0 and y + yy < c.h:
				c.px[(y + yy) * c.w + x + xx] = n

static func _notice(o: Dictionary, w: int, h: int) -> Dictionary:
	var col: Array = o.col
	var c := canvas(w, h, col[0])
	fade(c, col[0], col[1], 0.5, 1.3)
	var b := 4 if h >= 60 and w >= 60 else 3
	for y in range(h):                    # a hazard edge along the top and the bottom
		for x in range(w):
			if y < b or y >= h - b:
				c.px[y * w + x] = int(inks()[col[3] if (x + y) / 4 % 2 == 0 else "black"])
	var small := h < 60 or w < 50
	var got := fit(c, str(o.line), Rect2i(3, b + 4, w - 6, h - b * 2 - 16), col[2], 1, 9 if small else 16, 4, "", false, true)
	if got <= 0 and o.has("short"):          # a word wider than a small frame
		got = fit(c, str(o.short), Rect2i(3, b + 4, w - 6, h - b * 2 - 16), col[2], 1, 9, 4, "", false, true)
	fit(c, str(o.foot), Rect2i(3, b + 4 + got + 4, w - 6, h - b * 2 - got - 9), col[2], 1, 5 if small else 7, 3, "", true)
	return c

static func _wanted(o: Dictionary, w: int, h: int) -> Dictionary:
	var c := canvas(w, h, "cream")
	fade(c, "cream", "sand", 0.55, 1.5)
	var s := size(str(o.pic))
	var wide := w > h * 1.3
	var tiny := h < 60
	var tx := 3 if not wide else s.x + 9
	var tw := w - 6 if not wide else w - s.x - 12
	fit(c, "WANTED", Rect2i(tx if wide else 1, 2, tw + (0 if wide else 4), 18), "maroon", 1, 7 if tiny and not wide else 16, 1)
	if s.x > 0:
		var x := 4 if wide else (w - mini(s.x, w)) / 2
		var y := 3 if wide else (11 if tiny else 24)
		rect(c, x - 1, y - 1, s.x + 2, mini(s.y, h - y - (10 if tiny else 24)) + 2, "brown")
		rect(c, x, y, s.x, mini(s.y, h - y - (10 if tiny else 24)), "sand")
		draw(c, str(o.pic), x, y)
	if not wide:                          # the paper again under the picture, for the reward
		rect(c, 0, h - (11 if tiny else 25), w, 25, "cream")
	fit(c, ("" if w < 40 else "₢") + str(o.pay), Rect2i(2 if not wide else tx, h - (9 if tiny else 11), w - 4 if not wide else tw, 9), "red", 1, 7, 1)
	if not tiny or wide:
		fit(c, str(o.name), Rect2i(2 if not wide else tx, h - 22 if not wide else 22, w - 4 if not wide else tw, 10 if not wide else h - 34), "black", 1, 7, 2)
	return c

const KIND_COL := {"filler": ["teal", "navy"], "you": ["orange", "maroon"], "discovery": ["teal", "pine"], "economy": ["violet", "plum"], "diplomacy": ["blue", "navy"], "people": ["blue", "navy"], "colony": ["green", "pine"]}
const KIND_PIC := {"raid": "ship:kestrel", "siege": "ship:warhammer", "blockade": "ship:paragon", "liberation": "ship:lancer", "economy": "ship:packhorse", "discovery": "ship:seeker", "colony": "ship:albatross", "territory": "ship:harrow", "you": "ship:nomad", "diplomacy": "ship:monarch"}

static func _story(o: Dictionary, w: int, h: int) -> Dictionary:
	var col: Array = KIND_COL.get(o.kind, ["red", "maroon"])
	var c := canvas(w, h, col[1])
	fade(c, col[1], "black", 0.2, 1.2)
	var big := h >= 60
	var top := 12 if big else 9
	stars(c, w * h / 200, "grey", hash(o.tag))
	var pic := "face:" + str(o.face) if str(o.face) != "" else str(KIND_PIC.get(o.kind, ""))
	var s := size(pic)
	var x := 4 if big else 2
	var right := w - x
	if s.x > 0 and big:
		if str(o.face) != "":
			draw(c, pic, w - s.x, h - s.y)
			right = w - s.x - 2
		else:
			draw(c, pic, w - s.x - 2, h - s.y - 1)
	rect(c, 0, 0, w, top, col[0])
	if big:
		fit(c, str(o.outlet), Rect2i(x, 2, w - 24, top - 3), "white", 0, 7, 1, "", false, true)
		rect(c, w - 21, 0, 21, top, "white")
		fit(c, "LIVE", Rect2i(w - 20, 2, 19, top - 3), "red", 1, 7, 1)
	else:
		var by := str(o.outlet)
		if width(plain(by), 5) > w - 9:
			by = by.get_slice(" ", by.count(" "))
		fit(c, by, Rect2i(x, 2, w - 9, top - 3), "white", 0, 5, 1, "", false, true)
		rect(c, w - 6, 2, 4, 4, "white")
	if big:
		var tw := width(plain(str(o.tag)), 5) + 5
		rect(c, x, top + 3, tw, 9, "white")
		text(c, plain(str(o.tag)), 5, x + 3, top + 5, col[1])
	var y := top + 15 if big else top + 3
	fit(c, str(o.text), Rect2i(x, y, right - x, h - y - 1), "white", 0, 9 if big else 7, 5, "black", false, true)
	return c

# -------------------------------------------------------------- the model

static func rgba(c: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(c.px.size() * 4)
	for i in range(c.px.size()):
		var n: int = c.px[i]
		if n != NONE:
			out[i * 4] = BOOK0 + n
			out[i * 4 + 3] = 255
	return out

## The frame with this on it, as voxel.gd keeps a sprite; {} without assets.
static func compose(frame: String, spec: Dictionary) -> Dictionary:
	var b := blank(frame)
	if b.is_empty() or pics().is_empty():
		return {}
	var man: Dictionary = b.man
	var face: Dictionary = man.face
	var c := paint(spec, int(face.w), int(face.h))
	var data: PackedByteArray = (b.data as PackedByteArray).duplicate()
	var w := int(face.w)
	var tw := int(b.tw)
	var mw := int(man.w)
	var clear: bool = man.get("clear", false)
	var i := 0
	for q in face.rows:
		var layer := int(q[0])
		var at := (int(q[1]) * tw + mw * (1 + layer) + int(q[2])) * 4
		var top := (int(q[1]) * tw + int(q[2])) * 4
		for x in range(w):
			var n: int = c.px[i]
			i += 1
			if n != NONE:
				data[at] = BOOK0 + n
				if clear and data[top + 1] == BOOK0 + 31:      # the highest cell of its column: rows come from the top
					data[top] = layer + 1
					data[top + 1] = BOOK0 + n
			elif clear:
				data[at] = 0
				data[at + 3] = 0
			at += 4
			top += 4
	if clear:                             # columns nothing was sprayed in
		for q in face.rows:
			for x in range(w):
				var top := (int(q[1]) * tw + int(q[2]) + x) * 4
				if data[top + 1] == BOOK0 + 31:
					data[top] = 0
					data[top + 1] = 0
					data[top + 3] = 0
	var s: Dictionary = man.duplicate()
	s.tex = Packed.of(Image.create_from_data(tw, int(b.th), false, Image.FORMAT_RGBA8, data), mw, int(b.th), int(man.depth))
	return s
