extends CanvasLayer
## A load that needs looking after (careers/special_cargo.gd) on the flight
## screen: its crate, a meter with the part to stay out of in red, and what to do.
## Down the left side, one card a load.

const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Special := preload("res://src/careers/special_cargo.gd")

const SIZE := Vector2(268, 82)
const BLOCKS := 24

var g
var face: Control
var pics := {}

func _init(game):
	g = game
	layer = 5
	name = "CareCard"

func _ready():
	face = Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.draw.connect(_paint)
	add_child(face)

func _process(_dt: float):
	if g.ui == null or g.S.is_empty():
		return
	visible = not g.ui.menu and not g.ui.blocking() and not g.scenes.in_mode() and not g.wristlink.is_open() \
		and not (g.ui.win != null and g.ui.win.is_visible_in_tree()) and not g.combat.flag_down() and not g.special.carried().is_empty()
	if visible:
		face.queue_redraw()

func _pic(tw: String) -> Texture2D:
	if not pics.has(tw):
		pics[tw] = load("res://assets/ui/cargo/%s_1x1.png" % tw)
	return pics[tw]

func _text(p: Vector2, s: String, col: Color, bold := false, right := false, w := 0.0):
	face.draw_string(g.ui.ui_bold if bold else g.ui.ui_font, p, s, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, w if w > 0.0 else -1.0, g.ui.fs(8), col)

func _paint():
	var s: float = g.ui.ui_scale
	var full: Vector2 = face.get_viewport_rect().size / s
	face.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * s)
	var y := full.y * 0.42
	for j in g.special.carried().slice(0, 3):
		_card(j, Vector2(14.0, y).round())
		y += SIZE.y + 8.0

func _card(j: Dictionary, at: Vector2):
	var tw := str(j.twist)
	var k: Dictionary = Special.KINDS[tw]
	var hue := Color(str(k.col))
	var care := float(j.get("care", 0.0))
	var line := 0.85 if tw == "hot" else Special.SORE
	var hot := care > line
	var beat := 1.0 if not hot or g.settings.get("motion", false) else 0.55 + 0.45 * absf(cos(float(g.time) * 6.0))
	face.draw_style_box(HudKit.neon_box(Color(Style.BAD if hot else hue, beat), true, 0.82), Rect2(at, SIZE))
	face.draw_texture_rect(_pic(tw), Rect2(at + Vector2(10, 17), Vector2(48, 48)), false)
	var L := at.x + 68.0
	var W := SIZE.x - 80.0
	_text(Vector2(L, at.y + 20.0), str(k.name).to_upper(), hue, true, false, W)
	var fig := ""
	if tw == "hot":
		var t := maxi(0, int(g.special.time_left(j)))
		fig = "%d:%02d" % [t / 60, t % 60]
	elif tw == "live":
		fig = "%d%% pay" % roundi(g.special.pay_k(j) * 100.0)
	else:
		fig = "%d%%" % roundi(care * 100.0)
	_text(Vector2(L, at.y + 20.0), fig, Color(Style.BAD if hot else Color.WHITE, beat), true, true, W)
	var bw := W / BLOCKS
	for i in range(BLOCKS):
		var u := (i + 0.5) / BLOCKS
		face.draw_rect(Rect2(L + i * bw, at.y + 31.0, bw - 1.5, 12.0), Color(Style.BAD if u > line else hue, 0.95 if u <= care else 0.2))
	_text(Vector2(L, at.y + 64.0), "EASE OFF" if hot and tw != "hot" else ("HURRY" if hot else {"hot": "Avoid any hits", "live": "Turn gently", "core": "Go easy on the boost"}[tw]), Color(Style.BAD, beat) if hot else Style.DIM)
