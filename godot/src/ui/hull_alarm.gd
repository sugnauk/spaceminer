extends CanvasLayer
## Damage control: the card that is up while something aboard can still cost you
## the ship (flight/spread.gd). The ship's rooms from the bow to the reactor,
## with the air in each, what burns and how soon it moves on; the clock; and the
## keys that put it right. In the seat and while you walk your ship.
##   damage_control  X   vents the ship, or shuts the reactor down
##   eject           U   twice, once the reactor is critical
## A pad has both at the top of its pilot console.

const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")

const W := 460.0
const FLIGHT_LAYER := 6
const SCENE_LAYER := 63

var g
var root: Control
var card: PanelContainer
var title: Label
var line: Label
var clock: Label
var plan: Control
var act_btn: Button
var out_btn: Button
var hint: Label
var tint := Color.TRANSPARENT
var t := 0.0

func _init(game):
	g = game
	layer = FLIGHT_LAYER
	name = "HullAlarm"

func _ready():
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.ui != null and g.ui.get("theme_res") != null:
		root.theme = g.ui.theme_res
	add_child(root)
	var ui = g.ui
	card = PanelContainer.new()
	root.add_child(card)
	card.hide()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	card.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	title = ui.title_lbl("", 14, Color.WHITE)
	tv.add_child(title)
	line = ui.lbl("", 8, Style.TEXT)
	tv.add_child(line)
	clock = ui.title_lbl("", 24, Color.WHITE)
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(clock)
	plan = Plan.new(self)
	plan.custom_minimum_size = Vector2(W, 46)
	v.add_child(plan)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	act_btn = ui.btn("", func(): sp().act(), false, "", 8)
	row.add_child(act_btn)
	out_btn = ui.btn("", func(): sp().eject(), false, "", 8)
	row.add_child(out_btn)
	hint = ui.lbl("", 8, Style.DIM)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)

func sp():
	return g.damage.spread

func up() -> bool:
	return not g.S.is_empty() and sp().live() and sp().trouble() and not sp().rooms.is_empty()

func _unhandled_input(e: InputEvent):
	if g.S.is_empty() or g.ui == null or g.ui.blocking() or not up():
		return
	for a in ["damage_control", "eject"]:
		if g.controls.hit(e, a):
			g.do_action(a)
			get_viewport().set_input_as_handled()

func _process(dt: float):
	if g.ui == null or root == null:
		return
	var on: bool = up() and not g.ui.blocking() and not (g.ui.win != null and g.ui.win.is_visible_in_tree()) and not g.wristlink.is_open()
	card.visible = on
	if not on:
		return
	t += dt
	layer = SCENE_LAYER if g.scenes.in_mode() else FLIGHT_LAYER
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	var q = sp()
	var hd: Array = q.headline()
	if hd.is_empty():
		card.hide()
		return
	var c := Style.BAD if q.crit() > 0.0 or q.heat() > 0.0 else Color("#ff8a4a")
	if q.dark() or q.vent_t > 0.0:
		c = Style.CYAN
	if c != tint:
		tint = c
		card.add_theme_stylebox_override("panel", HudKit.Kit.card_box(c))
		title.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.25))
		clock.add_theme_color_override("font_color", c.lerp(Color.WHITE, 0.4))
	title.text = str(hd[0])
	line.text = str(hd[1])
	clock.text = "" if float(hd[2]) < 0.0 else "%d:%02d" % [ceili(float(hd[2])) / 60, ceili(float(hd[2])) % 60]
	var beat: bool = q.crit() > 0.0 and not q.dark() and not g.settings.get("motion", false)
	clock.modulate.a = 0.55 + 0.45 * absf(cos(t * 4.0)) if beat else 1.0
	var can: String = q.can()
	act_btn.visible = can != ""
	if can != "":
		act_btn.text = _key("damage_control") + ("Vent the ship  (%d left)" % q.vents() if can == "vent" else "Shut the reactor down")
	out_btn.visible = q.can_eject()
	out_btn.text = _key("eject") + ("Again to eject" if q.sure_t > 0.0 else "Eject")
	hint.text = _hint(q, can)
	hint.visible = hint.text != ""
	plan.queue_redraw()
	card.reset_size()
	var x := roundf((root.size.x - card.size.x) * 0.5)
	if g.comms.view.visible:             # beside whoever is on the radio
		x = maxf(x, (16.0 + g.comms.W * clampf(root.size.y * s / 900.0, 0.8, 1.6)) / s + 8.0)
	card.position = Vector2(x, _top())

func _key(a: String) -> String:
	if g.touch:
		return ""
	if g.controls.shown_device() == "pad":
		return g.controls.prompt("quick_menu") + "  "
	return g.controls.prompt(a) + "  "

func _hint(q, can: String) -> String:
	if can == "" and not g.damage.fires().is_empty() and not q.dark() and q.vent_t <= 0.0:
		return "No vent charges left: put it out by hand" if not g.aboard.active() else "Put it out by hand"
	if q.crit() > 0.0:
		return "Eject and you keep your gear. Go down with her and it burns"
	if can == "vent":
		return "or put it out by hand"
	return ""

## Under whatever else is asking for you at the top of the screen.
func _top() -> float:
	var y: float = g.law_card.top_y(g) if not g.scenes.in_mode() else 64.0
	var ev = g.get_node_or_null("EventPrompt")
	if ev != null and ev.card != null and ev.card.visible:
		y = ev.card.position.y + ev.card.size.y + 10.0
	if g.law_card.card != null and g.law_card.root.visible:
		y = maxf(y, g.law_card.card.position.y + g.law_card.card.size.y + 10.0)
	return y

## The rooms in a row, bow to stern, and the reactor behind them.
class Plan extends Control:
	var hub
	func _init(h):
		hub = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var q = hub.sp()
		var rooms: Array = q.rooms
		if rooms.is_empty():
			return
		var f: Font = hub.g.ui.ui_caps if hub.g.ui.get("ui_caps") != null else ThemeDB.fallback_font
		var t: float = hub.t
		var h := size.y
		var rw := 46.0                    # the reactor
		var w := size.x - rw - 10.0
		var burning := {}                 # room -> how far its fire has got
		for fi in hub.g.damage.fires():
			var r: int = q.room_of(fi)
			burning[r] = maxf(float(burning.get(r, 0.0)), clampf(float(fi.get("b", 0.0)) / q.SPREAD_T, 0.0, 1.0))
		var holes := {}
		for wd in hub.g.damage.open_wounds():
			holes[q.room_of(wd)] = int(holes.get(q.room_of(wd), 0)) + 1
		var n := rooms.size()
		var gap := 8.0
		var cw := (w - gap * (n - 1)) / n
		for i in range(n):
			var b := Rect2(i * (cw + gap), 0, cw, h)
			var air := float(rooms[i].air)
			draw_rect(b, Color(0.02, 0.05, 0.08, 0.85))
			draw_rect(Rect2(b.position.x, b.end.y - h * air, cw, h * air), Color(0.33, 0.7, 0.85, 0.22))
			if burning.has(i):
				var k: float = burning[i]
				var fl := 0.75 + 0.25 * sin(t * 13.0 + i)
				draw_rect(b, Color(1.0, 0.35, 0.1, 0.16 + 0.1 * fl))
				draw_rect(Rect2(b.position.x, b.end.y - 5.0, cw * k, 5.0), Color(1.0, 0.45, 0.15, 0.95))
				_flame(Vector2(b.end.x - 13.0, 13.0), 7.5 * (0.9 + 0.1 * fl), t + i)
			draw_rect(b, Color(1.0, 0.5, 0.25, 0.9) if burning.has(i) else Color(0.4, 0.75, 0.85, 0.6), false, 1.5)
			draw_string(f, b.position + Vector2(7, 16), str(rooms[i].name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, cw - (30.0 if burning.has(i) else 10.0), 11, Color.WHITE)
			var sub := "AIR %d%%" % roundi(air * 100.0)
			if holes.has(i):
				sub += "  ·  %d HOLE%s" % [holes[i], "" if holes[i] == 1 else "S"]
			draw_string(f, b.position + Vector2(7, 32), sub, HORIZONTAL_ALIGNMENT_LEFT, cw - 10.0, 10, Color(1.0, 0.5, 0.45) if air < q.THIN else Color(0.62, 0.78, 0.86))
			if i < n - 1:
				var x := b.end.x + gap * 0.5
				if q.doors[i].shut:
					draw_rect(Rect2(x - 2.0, 2.0, 4.0, h - 4.0), Color(0.5, 0.9, 1.0))
				else:
					for y in [2.0, h - 12.0]:
						draw_rect(Rect2(x - 1.0, y, 2.0, 10.0), Color(0.4, 0.75, 0.85, 0.7))
		var c := Vector2(size.x - rw * 0.5, h * 0.5)
		var hot: float = 1.0 if q.crit() > 0.0 else q.heat()
		var beat := 0.6 + 0.4 * sin(t * 9.0)
		var col := Color(0.45, 0.85, 1.0).lerp(Color(1.0, 0.25, 0.2), hot)
		if q.dark():
			col = Color(0.35, 0.45, 0.5)
		draw_line(Vector2(w, h * 0.5), Vector2(c.x - 18.0, h * 0.5), Color(col, 0.7), 2.0)
		draw_circle(c, 18.0, Color(col, 0.14 + (0.3 * beat if hot > 0.0 and not q.dark() else 0.0)))
		draw_arc(c, 18.0, 0.0, TAU, 32, Color(col, 0.35), 3.0)
		if hot > 0.0:
			draw_arc(c, 18.0, -PI * 0.5, -PI * 0.5 + TAU * hot, 32, col, 3.0)
		for i in range(3):               # the core
			var a := i * TAU / 3.0 + (0.0 if q.dark() else t * (0.8 + 4.0 * hot))
			draw_line(c, c + Vector2.from_angle(a) * 10.0, col, 3.0)
		draw_circle(c, 4.0, col.lightened(0.4))

	func _flame(c: Vector2, r: float, s: float):
		var lean := sin(s * 7.0) * r * 0.18
		for e in [[1.0, Color(1.0, 0.4, 0.1)], [0.58, Color(1.0, 0.8, 0.3)]]:
			var k: float = e[0] * r
			var b := c + Vector2(0, r * 0.75)
			draw_colored_polygon(PackedVector2Array([b + Vector2(-k * 0.55, 0), b + Vector2(-k * 0.72, -k * 0.6), b + Vector2(-k * 0.3, -k * 1.05), b + Vector2(lean, -k * 1.9),
				b + Vector2(k * 0.35, -k * 1.1), b + Vector2(k * 0.72, -k * 0.6), b + Vector2(k * 0.55, 0)]), e[1])
