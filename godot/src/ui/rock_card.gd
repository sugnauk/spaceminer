extends CanvasLayer
## Breaking a rock (flight/fracture.gd) on screen: the scan of a big rock beside
## it, as soon as you point at one or fly within reach, and the charge under it
## while you work it. Drawn straight onto one control: it moves with the rock.

const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")

const Odd := preload("res://src/galaxy/odd_rocks.gd")

const SCAN := Vector2(236, 0)
const BAR := Vector2(330, 74)
const NEWS := Vector2(430, 345)
const BLOCKS := 40
const TONE := {"cold": Style.CYAN, "green": Style.GOOD, "hot": Style.BAD}
const SAY := {"cold": "HOLD TO HEAT IT", "green": "HOLD IT IN THE GREEN", "hot": "LET GO"}

var g
var face: Control
var seen := {}                 # the rock on the card, and how it stands
var fade := 0.0
var look_t := 0.0

func _init(game):
	g = game
	layer = 5
	name = "RockCard"

func _ready():
	face = Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.draw.connect(_paint)
	add_child(face)

## The big rock to show: the one with a charge in it, or the one your laser
## would take now.
func subject() -> Dictionary:
	var r: Dictionary = g.crack.rock()
	if not r.is_empty():
		return r
	if not g.ship.can_mine() or g.ship.cruising() or g.pilot.engaged():
		return {}
	var mouse: Vector2 = g.get_local_mouse_position()
	var reach := float(g.ship.st.range) + 60.0
	if not g.touch and g.controls.shown_device() != "pad":
		r = g.rocks.nearest(int(g.S.current), mouse, 90.0)
		if g.crack.big(r) and mouse.distance_to(r.p) < float(r.size) * 1.1 and g.S.player.distance_to(r.p) < float(r.size) + 700.0:
			return r
	r = g.rocks.nearest(int(g.S.current), g.S.player, reach)
	return r if g.crack.big(r) else {}

func _process(dt: float):
	if g.ui == null or g.S.is_empty():
		return
	var on: bool = not g.ui.menu and not g.ui.blocking() and not g.scenes.in_mode() and not g.wristlink.is_open() \
		and not (g.ui.win != null and g.ui.win.is_visible_in_tree()) and not g.combat.flag_down()
	visible = on
	if not on:
		return
	look_t -= dt
	if g.crack.rid >= 0 or look_t <= 0.0:
		look_t = 0.12
		var r := subject()
		if not r.is_empty():
			seen = r
		fade = maxf(fade, 0.01) if not r.is_empty() else -absf(fade)
	fade = minf(1.0, fade + dt * 6.0) if fade > 0.0 else minf(0.0, fade + dt * 4.0)
	face.queue_redraw()

static func size_word(s: float) -> String:
	return "Giant" if s >= 80.0 else ("Huge" if s >= 58.0 else ("Large" if s >= 48.0 else "Big"))

## How tough it is for the laser you carry: [word, colour].
func tough_word(r: Dictionary) -> Array:
	var t: float = float(r.max) / maxf(0.01, float(g.ship.st.dmg) * g.rocks.toughness(r, 1 if g.ship.st.kind in ["lance", "graviton"] else 0) * g.crack.GREEN)
	return ["Low", Style.GOOD] if t < 7.0 else (["Medium", Style.TEXT] if t < 16.0 else ["High", Style.GOLD])

## What is in it: [name, colour, share of its weight].
func makeup(r: Dictionary) -> Array:
	var ore := clampf(float(r.a0) / (float(r.size) * 0.9), 0.12, 0.9)
	var sec := int(r.get("sec", -1))
	var out: Array = [[str(g.db.res(int(r.type)).name), g.res_color(int(r.type)), ore * (0.75 if sec >= 0 else 1.0)]]
	if sec >= 0:
		out.append([str(g.db.res(sec).name), g.res_color(sec), ore * 0.25])
	out.append(["Plain rock", Color("#8d857c"), 1.0 - ore])
	return out

func _text(p: Vector2, s: String, col: Color, right := false, bold := false, w := 0.0):
	var f: Font = g.ui.ui_bold if bold else g.ui.ui_font
	face.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, w if w > 0.0 else -1.0, g.ui.fs(8), col)

func _box(r: Rect2, col: Color):
	face.draw_style_box(HudKit.neon_box(col, true, 0.82), r)

func _paint():
	if seen.is_empty() or fade == 0.0:
		return
	var s: float = g.ui.ui_scale
	var full: Vector2 = face.get_viewport_rect().size / s
	var r: Dictionary = seen
	var up := Vector2(0, float(r.size) * 0.45 * g.vworld.layer.view_tan) if g.vworld else Vector2.ZERO
	var cam: Transform2D = g.get_global_transform_with_canvas()
	var c: Vector2 = cam * (r.p - up) / s
	var you: Vector2 = cam * Vector2(g.S.player) / s
	var rad: float = float(r.size) * cam.get_scale().x / s
	face.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * s)
	face.modulate.a = absf(fade)
	_scan(r, c, you, rad, full)
	if g.crack.rid == int(r.id):
		_bar(r, c, you, rad, full)

## The scan, on the side of the rock away from your ship.
func _scan(r: Dictionary, c: Vector2, you: Vector2, rad: float, full: Vector2):
	var rows := makeup(r)
	var odd: Dictionary = Odd.info(r)
	var h := 104.0 + rows.size() * 20.0 + (0.0 if odd.is_empty() else 22.0)
	var x := c.x + rad * 1.35 + 18.0 if c.x >= you.x else c.x - rad * 1.35 - 18.0 - SCAN.x
	if x + SCAN.x > full.x - 12.0:
		var other := c.x - rad * 1.35 - 18.0 - SCAN.x
		if absf(other + SCAN.x * 0.5 - you.x) > SCAN.x * 0.5 + 60.0 or absf(c.y - you.y) > h * 0.5 + 60.0:
			x = other                     # not over your own ship
	elif x < 12.0:
		x = c.x + rad * 1.35 + 18.0
	var at := Vector2(clampf(x, 12.0, full.x - SCAN.x - 12.0), clampf(c.y - h * 0.5, 90.0, maxf(90.0, full.y - h - 130.0))).round()
	if at.x + SCAN.x > full.x - NEWS.x and at.y < NEWS.y:
		at.y = NEWS.y                     # clear of the messages down the right side
	var hue: Color = odd.get("col", Style.CYAN)
	_box(Rect2(at, Vector2(SCAN.x, h)), hue)
	var L := at.x + 12.0
	var W := SCAN.x - 24.0
	var y := at.y + 21.0
	_text(Vector2(L, y), str(odd.get("name", r.get("name", "Scanned rock"))).to_upper(), hue, false, true, W)
	var tp: Dictionary = g.crack.temper(r)
	var ti: int = g.crack.temper_of(r)
	var tw := tough_word(r)
	for e in [["Size", size_word(float(r.size)), Style.TEXT], ["Toughness", tw[0], tw[1]],
			["Temper", str(tp.name), [Style.GOOD, Style.GOLD, Style.BAD][ti]]]:
		y += 19.0
		_text(Vector2(L, y), e[0], Style.DIM)
		_text(Vector2(L, y), e[1], e[2], true, true, W)
	y += 9.0
	face.draw_line(Vector2(L, y), Vector2(L + W, y), Color(Style.CYAN, 0.35), 1.0)
	for e in rows:
		y += 20.0
		_text(Vector2(L, y - 1.0), e[0], Style.TEXT)
		var bx := L + 88.0
		face.draw_rect(Rect2(bx, y - 9.0, 62.0, 6.0), Color(1, 1, 1, 0.09))
		face.draw_rect(Rect2(bx, y - 9.0, 62.0 * float(e[2]), 6.0), e[1])
		_text(Vector2(L, y - 1.0), "%d%%" % roundi(float(e[2]) * 100.0), Style.TEXT, true, true, W)
	if not odd.is_empty():
		_text(Vector2(L, y + 21.0), str(odd.tip), hue, false, false, W)

## The charge, under the rock: blocks up to where it stands, the green band and
## the red past it.
func _bar(r: Dictionary, c: Vector2, you: Vector2, rad: float, full: Vector2):
	var k = g.crack
	var z: String = k.zone()
	var tone: Color = TONE.get(z, Style.CYAN)
	var beat := 0.55 + 0.45 * absf(cos(float(g.time) * (9.0 + 9.0 * k.over)))
	if z != "hot" or g.settings.get("motion", false):
		beat = 1.0
	var y := c.y + rad * 1.25 + 14.0
	if you.y > c.y and absf(you.x - c.x) < BAR.x * 0.5 + 40.0 and you.y - y < BAR.y + 40.0:
		y = c.y - rad * 1.25 - 14.0 - BAR.y          # not over your own ship
	var at := Vector2(clampf(c.x - BAR.x * 0.5, 12.0, full.x - BAR.x - 12.0), clampf(y, 90.0, full.y - BAR.y - 110.0)).round()
	_box(Rect2(at, BAR), Color(tone, beat))
	var L := at.x + 12.0
	var W := BAR.x - 24.0
	_text(Vector2(L, at.y + 20.0), "CHARGE", Style.CYAN, false, true)
	var gas: float = Odd.gas(r)
	var say: String = "IT STRIKES: LET GO" if g.odd.flaring() else "KEEP IT LOW: GAS" if gas > 0.0 and z != "hot" else "IT IS SURGING" if k.flaring() and z != "hot" else str(SAY.get(z, ""))
	_text(Vector2(L, at.y + 20.0), say, Color(tone, beat), true, true, W)
	var b: Vector2 = k.band(r)
	var bw := W / BLOCKS
	var top := at.y + 31.0
	for i in range(BLOCKS):
		var u := (i + 0.5) / BLOCKS
		var col: Color = Style.CYAN if u < b.x else (Style.GOOD if u <= b.y else Style.BAD)
		face.draw_rect(Rect2(L + i * bw, top, bw - 1.5, 15.0), Color(col, 0.95 if u <= k.charge else 0.2))
	var mx: float = L + W * clampf(k.charge, 0.0, 1.0)
	face.draw_colored_polygon(PackedVector2Array([Vector2(mx - 6, top - 8), Vector2(mx + 6, top - 8), Vector2(mx, top)]), Color.WHITE)
	if k.over > 0.0:
		_text(Vector2(L, at.y + 64.0), "It blows", Style.BAD, false, true)
		face.draw_rect(Rect2(L + 62.0, at.y + 55.0, W - 62.0, 7.0), Color(Style.BAD, 0.2))
		face.draw_rect(Rect2(L + 62.0, at.y + 55.0, (W - 62.0) * minf(1.0, k.over), 7.0), Color(Style.BAD, beat))
	elif gas > 0.0:
		_text(Vector2(L, at.y + 64.0), "Gas", Odd.KINDS.gas.col, false, true)
		face.draw_rect(Rect2(L + 62.0, at.y + 55.0, W - 62.0, 7.0), Color(Odd.KINDS.gas.col, 0.2))
		face.draw_rect(Rect2(L + 62.0, at.y + 55.0, (W - 62.0) * gas, 7.0), Odd.KINDS.gas.col)
	else:
		_text(Vector2(L, at.y + 64.0), "Hold the trigger to heat it, let go to cool it", Style.DIM)
