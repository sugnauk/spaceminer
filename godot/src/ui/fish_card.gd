extends CanvasLayer
## Fishing on the flight screen (careers/fishing.gd): the strain on the line and
## what to do about it while a fish is on, and the card of what you landed, the
## fish itself swimming in it, with what to do with it.

const Style := preload("res://src/ui/ui_style.gd")
const Data := preload("res://src/careers/fishing_data.gd")
const FishBody := preload("res://src/art/fish_body.gd")
const Voxel := preload("res://src/art/voxel.gd")

const METER := Vector2(360, 74)
const CARD := Vector2(560, 268)
const GREEN := Color("#7fe3b4")

var g
var face: Control
var card: Control
var shown := {}

## A fish swimming on the spot, in a round window of its own water.
class Window3 extends Control:
	var vox
	var key := ""
	var t := 0.0
	var col := Color.WHITE
	var dark := false                  # not caught yet: only its outline
	var tilt := -0.32
	var fill := 0.82
	var still := false                 # moves only while pointed at
	var drawn := 0

	func _init(k: String, size_px: Vector2, water: Color, unknown := false):
		key = k
		col = water
		dark = unknown
		custom_minimum_size = size_px
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		t = float(hash(k) % 100) * 0.1
		vox = Voxel.new(null)
		vox.show_behind_parent = false
		vox.view_tan = 0.42
		vox.material.set_shader_parameter("amb_col", Color(0.66, 0.72, 0.82))
		vox.draw_fn = show_it
		add_child(vox)

	func _process(dt: float):
		if not is_visible_in_tree():
			return
		if still and drawn > 3 and not get_global_rect().has_point(get_global_mouse_position()):
			return
		drawn += 1
		t += dt
		var s = vox.sprite(FishBody.PRE + key + "_0")
		if s == null:
			return
		var span := FishBody.span(vox, key)
		var c := absf(cos(tilt))
		var n := absf(sin(tilt))
		var z := minf(size.x * fill / (span.x * c + span.y * n), size.y * fill / (span.x * n + span.y * c))
		vox.scale = Vector2(z, z * 0.92)
		vox.position = size * 0.5 - FishBody.middle(vox, key).rotated(tilt) * z + Vector2(0, sin(t * 0.9) * 3.0)
		vox.queue_redraw()
		queue_redraw()

	func show_it(v):
		var o := {"beat": t * 3.4, "bend": sin(t * 0.5) * 0.18}
		if dark:
			o.tint = v.energy(Color("#16384a"), -0.6, 0.0)
		FishBody.put(v, key, Vector2.ZERO, tilt, o)

	func _draw():
		for i in range(16):
			var h := fmod(i * 0.61803, 1.0)
			var p := Vector2(fposmod(h * size.x - t * (4.0 + 8.0 * h), size.x), fmod(i * 0.7548, 1.0) * size.y)
			draw_circle(p, 0.8 + 1.2 * h, Color(col, 0.16 + 0.22 * (0.5 + 0.5 * sin(t * (0.7 + h) + i))))

func _init(game):
	g = game
	layer = 6
	name = "FishCard"

func _ready():
	face = Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.draw.connect(_paint)
	add_child(face)

func _process(_dt: float):
	if g.ui == null or g.S.is_empty():
		return
	var f = g.fishing
	visible = f.fishing() and not g.ui.menu and not g.ui.blocking() and not g.scenes.in_mode() and not g.wristlink.is_open() \
		and not (g.ui.win != null and g.ui.win.is_visible_in_tree())
	if not visible:
		return
	face.queue_redraw()
	if f.phase == "landed":
		if card == null or not is_same(shown, f.on):
			_open(f.on)
	elif card != null:
		card.queue_free()
		card = null
		shown = {}

func _text(p: Vector2, s: String, col: Color, size := 8, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	face.draw_string(g.ui.ui_bold if bold else g.ui.ui_font, p, s, align, w, g.ui.fs(size), col)

## What to do now: [words, colour].
func advice() -> Array:
	var f = g.fishing
	var key := "REEL" if g.touch else str(g.controls.prompt("mine")).strip_edges()
	match f.phase:
		"throw":
			return ["", Style.DIM]
		"drift":
			return ["Let it lie. Something will come and look", Style.TEXT]
		"nibble":
			return ["It is nosing at it. Wait...", Style.TEXT]
		"bite":
			return ["STRIKE!" if g.touch else "STRIKE!  " + key, Style.WARN]
		"lost":
			return [f.why, Style.BAD]
		"fight":
			if f.strain >= f.GREEN.y:
				return ["LET GO: the line is about to part", Style.BAD]
			if f.running():
				return ["It is running: give it line", Style.WARN]
			if f.strain <= f.GREEN.x:
				return ["HOLD " + key + " to wind in", Style.CYAN]
			if absf(f.side) > 0.5:
				return ["It breaks to one side: steer the other way", GREEN]
			return ["Good. Keep it there", GREEN]
	return ["", Style.TEXT]

func _paint():
	var f = g.fishing
	if f.phase == "landed":
		return
	var s: float = g.ui.ui_scale
	var full: Vector2 = face.get_viewport_rect().size / s
	face.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * s)
	var at := Vector2((full.x - METER.x) * 0.5, minf(full.y * 0.70, full.y - 58.0 - METER.y)).round()      # clear of the cargo strip
	var say := advice()
	if f.phase != "fight":
		if str(say[0]) != "":
			var w := 300.0
			face.draw_style_box(_soft(Color(0.03, 0.09, 0.14, 0.82), Color(say[1], 0.6), 16), Rect2(at + Vector2((METER.x - w) * 0.5, 20), Vector2(w, 32)))
			_text(at + Vector2((METER.x - w) * 0.5, 41), str(say[0]), say[1], 10 if f.phase == "bite" else 8, f.phase == "bite", HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	var beat := 1.0 if f.strain < f.GREEN.y or g.settings.get("motion", false) else 0.6 + 0.4 * absf(cos(float(g.time) * 8.0))
	face.draw_style_box(_soft(Color(0.03, 0.09, 0.14, 0.86), Color(f.strain_colour(), 0.75 * beat), 18), Rect2(at, METER))
	var L := at.x + 18.0
	var W := METER.x - 36.0
	_text(Vector2(L, at.y + 20), str(say[0]), say[1], 8, true)
	# the strain, the green stretch marked under it
	var bar := Rect2(L, at.y + 30, W, 14)
	face.draw_style_box(_soft(Color(0.01, 0.04, 0.07, 0.95), Color(1, 1, 1, 0.12), 7), bar)
	face.draw_rect(Rect2(L + W * f.GREEN.x, bar.position.y + 1, W * (f.GREEN.y - f.GREEN.x), 12), Color(GREEN, 0.20))
	face.draw_rect(Rect2(L + W * f.GREEN.y, bar.position.y + 1, W * (1.0 - f.GREEN.y) - 5, 12), Color(Style.BAD, 0.22))
	var x := L + W * clampf(f.strain, 0.0, 1.0)
	face.draw_style_box(_soft(Color(f.strain_colour(), 0.85), Color(0, 0, 0, 0), 5), Rect2(L + 2, bar.position.y + 3, maxf(8.0, x - L - 4), 8))
	face.draw_style_box(_soft(Color.WHITE, Color(0, 0, 0, 0), 3), Rect2(x - 2.5, bar.position.y - 3, 5, 20))
	# how much fight it has left, and how far off it is
	var tw := W * 0.56
	face.draw_style_box(_soft(Color(1, 1, 1, 0.10), Color(0, 0, 0, 0), 3), Rect2(L, at.y + 54, tw, 6))
	face.draw_style_box(_soft(Color("#ffd27a"), Color(0, 0, 0, 0), 3), Rect2(L, at.y + 54, maxf(6.0, tw * f.stam), 6))
	_text(Vector2(L + tw + 8, at.y + 61), "%d m" % int(f.lure.distance_to(g.S.player)), Style.TEXT, 8, true, HORIZONTAL_ALIGNMENT_RIGHT, W - tw - 8)

static var softs := {}
static func _soft(bg: Color, edge: Color, r: int) -> StyleBoxFlat:
	var k := "%s%s%d" % [bg.to_html(), edge.to_html(), r]
	if not softs.has(k):
		if softs.size() > 200:
			softs.clear()
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = edge
		s.set_border_width_all(2 if edge.a > 0.0 else 0)
		s.set_corner_radius_all(r)
		s.set_content_margin_all(14)
		softs[k] = s
	return softs[k]

func choices(on: Dictionary) -> Array:
	var out := [["keep", "Keep  ·  %d cr" % g.fishing.price(on.k, float(on.kg)), true]]
	if g.fishing.can_tank(on.k):
		out.append(["tank", "For the tank", false])
	out.append(["free", "Let it go", false])
	return out

func _open(on: Dictionary):
	if card != null:
		card.queue_free()
	shown = on
	var d: Dictionary = Data.FISH[on.k]
	var water: Dictionary = Data.WATERS[d.water]
	var hue := Color(Data.RANK_COL[int(d.rank)])
	var ui = g.ui
	card = PanelContainer.new()
	card.theme = ui.theme if ui.get("theme") is Theme else null
	card.scale = Vector2.ONE * ui.ui_scale
	card.custom_minimum_size = CARD
	card.add_theme_stylebox_override("panel", _soft(Color(0.035, 0.09, 0.14, 0.95), Color(hue, 0.8), 22))
	add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	card.add_child(h)
	var pane := PanelContainer.new()
	var ps := _soft(Color(water.col).darkened(0.86), Color(water.col, 0.35), 18).duplicate()
	ps.set_content_margin_all(4)
	pane.add_theme_stylebox_override("panel", ps)
	pane.add_child(Window3.new(on.k, Vector2(240, 230), Color(water.col)))
	h.add_child(pane)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	h.add_child(v)
	v.add_child(ui.lbl("%s  ·  %s" % [Data.RANKS[int(d.rank)], str(water.name)], 8, hue))
	v.add_child(ui.lbl(str(d.name), 14, Style.WHITE))
	var kg := "%.1f kg  ·  %d cm" % [float(on.kg), int(on.cm)]
	v.add_child(ui.lbl(kg, 10, Style.GOLD))
	if on.first:
		v.add_child(ui.lbl("First one you have caught", 8, Style.GOOD))
	elif float(on.kg) > float(on.best):
		v.add_child(ui.lbl("Your biggest, by %.1f kg" % (float(on.kg) - float(on.best)), 8, Style.GOOD))
	else:
		v.add_child(ui.lbl("Your best is %.1f kg" % float(on.best), 8, Style.DIM))
	v.add_child(ui.wrap_lbl(str(d.about), 8, Style.TEXT, 262))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	for b in choices(on):
		var btn := Button.new()
		btn.text = b[1]
		btn.custom_minimum_size = Vector2(0, 38)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_override("font", ui.ui_bold)
		btn.add_theme_font_size_override("font_size", ui.fs(8))
		var c: Color = Color("#7fe3b4") if b[2] else Color("#24465a")
		btn.add_theme_color_override("font_color", Style.INK if b[2] else Style.WHITE)
		btn.add_theme_color_override("font_hover_color", Style.INK if b[2] else Style.WHITE)
		btn.add_theme_stylebox_override("normal", _soft(c, Color(0, 0, 0, 0), 14))
		btn.add_theme_stylebox_override("hover", _soft(c.lightened(0.15), Color(0, 0, 0, 0), 14))
		btn.add_theme_stylebox_override("pressed", _soft(c.darkened(0.15), Color(0, 0, 0, 0), 14))
		btn.pressed.connect(func(): g.fishing.settle(b[0]))
		row.add_child(btn)
	(func():
		if card != null:
			card.position = ((face.get_viewport_rect().size - card.size * card.scale) * 0.5).round()).call_deferred()
