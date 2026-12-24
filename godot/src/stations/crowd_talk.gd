extends Control
## What people say about you as you walk by: a bubble over someone's head, and
## what the person they are with says back. The lines come from what you have
## done (galaxy/legacy.gd gossip()); with nothing to talk about they stay quiet.
## Used by the walkable stations (exchange.gd) and the cities (surface.gd):
##   talk = CrowdTalk.new(g, si, func(p): return <screen point over a person at p>)
##   talk.step(dt, player.p, people, quiet)      every frame

const NEAR := 85.0              # wu: close enough to overhear
const CLEAR := 26.0             # and not right on top of you
const GAP := Vector2(9.0, 17.0)
const FIRST := 2.5
const CPS := 16.0
const W := 236.0
const TONE := {"pro": Color("#ffce69"), "con": Color("#ff7a68"), "any": Color("#7fd3e0")}

var g
var si := 0
var over: Callable              # room point -> screen point over their head
var pool: Array = []
var pool_t := 0.0
var wait := FIRST
var cur: Dictionary = {}        # {who, line, t, len, tone, back, mate}
var said := 0
var tag := ""                   # the name of who says hello (regulars.gd)

func _init(game, system: int, at: Callable):
	g = game
	si = system
	over = at
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func step(dt: float, me: Vector2, people: Array, quiet := false):
	pool_t -= dt
	if pool_t <= 0.0:
		pool_t = 60.0
		pool = g.legacy.gossip(si)
	if quiet and tag == "":
		_end()
		wait = maxf(wait, 2.0)
		return
	if not cur.is_empty():
		cur.t = float(cur.t) + dt
		if float(cur.t) >= float(cur.len) or (cur.who.p as Vector2).distance_to(me) > NEAR * 2.2 or str(cur.who.get("state", "")) == "gone":
			_next()
		queue_redraw()
		return
	wait -= dt
	if wait > 0.0 or pool.is_empty():
		return
	wait = 0.5
	var best = null
	var bd := INF
	for n in people:
		var d: float = (n.p as Vector2).distance_to(me)
		if d > NEAR or d < CLEAR or str(n.get("state", "")) == "gone" or not str(n.get("model", "folk")) in ["folk", "plate"]:
			continue
		d *= 0.5 if n.get("talk") != null else 1.0      # two together, for the answer
		if d < bd:
			bd = d
			best = n
	if best == null:
		return
	var x: Dictionary = g.legacy.pick(pool)
	if x.is_empty():
		wait = 30.0
		return
	_say(best, str(x.line), str(x.tone), str(x.back), best.get("talk") if best.get("talk") != null else _mate(best, people))

## Somebody you know says hello, whatever else was being said.
func hello(n: Dictionary, line: String, name_: String):
	_end()
	_say(n, line, "any")
	tag = name_
	wait = maxf(wait, GAP.x)

func greeting() -> bool:
	return tag != ""

## Somebody beside them to answer.
func _mate(n: Dictionary, people: Array):
	for m in people:
		if not is_same(m, n) and str(m.get("state", "")) != "gone" and (m.p as Vector2).distance_to(n.p) < 40.0:
			return m
	return null

func _say(n: Dictionary, line: String, tone: String, back := "", mate = null):
	n["heed"] = true
	said += 1
	cur = {"who": n, "line": line, "t": 0.0, "len": 1.8 + line.length() / CPS, "tone": tone, "back": back, "mate": mate}
	queue_redraw()

func _next():
	var was := cur
	_end()
	if str(was.back) != "" and was.mate != null and float(was.t) >= float(was.len):
		_say(was.mate, str(was.back), str(was.tone))
	else:
		wait = g.legacy.rng.randf_range(GAP.x, GAP.y)

func _end():
	tag = ""
	if not cur.is_empty():
		cur.who.erase("heed")
		cur = {}
		queue_redraw()

func _draw():
	if cur.is_empty() or g.ui == null:
		return
	var f: Font = g.ui.ui_bold if g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var vs := get_viewport_rect().size
	var sc := clampf(vs.y / 900.0, 0.8, 1.6)
	var fs := int(13 * sc)
	var w := W * sc
	var k := clampf(minf(float(cur.t) / 0.15, (float(cur.len) - float(cur.t)) / 0.25), 0.0, 1.0)
	var size_ := f.get_multiline_string_size(str(cur.line), HORIZONTAL_ALIGNMENT_LEFT, w, fs)
	var pad := Vector2(10, 7) * sc
	var small := int(10 * sc)
	var top := small * 1.5 if tag != "" else 0.0
	if tag != "":
		size_.x = maxf(size_.x, f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x)
	var box := Vector2(minf(w, size_.x), size_.y + top) + pad * 2.0
	var tip: Vector2 = over.call(cur.who.p)
	if not Rect2(Vector2.ZERO, vs).grow(30.0).has_point(tip):
		return
	var at := Vector2(clampf(tip.x - box.x * 0.5, 8.0, vs.x - box.x - 8.0), maxf(8.0, tip.y - box.y - 9.0 * sc + (1.0 - k) * 5.0)).round()
	var col: Color = TONE[str(cur.tone)]
	var bg := Color(0.025, 0.045, 0.07, 0.92 * k)
	draw_rect(Rect2(at, box), bg)
	draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 6.0 * sc, at.y + box.y), Vector2(tip.x + 6.0 * sc, at.y + box.y), Vector2(tip.x, at.y + box.y + 8.0 * sc)]), bg)
	draw_rect(Rect2(at, Vector2(box.x, 2.0)), Color(col, 0.9 * k))
	if tag != "":
		draw_string(f, at + pad + Vector2(0, f.get_ascent(small)), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(col, k))
	draw_multiline_string(f, at + pad + Vector2(0, top + f.get_ascent(fs)), str(cur.line), HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, Color(0.93, 0.96, 1.0, k))
