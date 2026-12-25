extends "res://src/stations/char_panels.gd".Base
## The card that comes up when a part goes on your first ship (first_ship.gd,
## shown by guided_start.gd fit_part()): the ship as she is now with the new
## part ringed, what it is for and the control that works it, and the five
## places along the bottom, so it is plain what is new and what is to come.

const FirstJob := preload("res://src/progression/first_job.gd")
const Style := preload("res://src/ui/ui_style.gd")
const PIC := Vector2i(330, 380)
const ROOM := 1.0               # the whole model in the picture (voxel_world.gd thumb())
const LOOP := 1.6               # s a beat of the ring takes
## Where each part is on the picture, from its middle, in shares of the ship's
## length, and how big a ring it needs.
const SPOTS := {
	"scan": [[Vector2(0.0, 0.1), 0.075]],
	"mine": [[Vector2(0.0, -0.29), 0.1]],
	"guns": [[Vector2(-0.14, -0.04), 0.1], [Vector2(0.14, -0.04), 0.1]],
	"hold": [[Vector2(-0.09, 0.05), 0.085], [Vector2(0.09, 0.05), 0.085]],
	"engine": [[Vector2(0.0, 0.37), 0.075]],
}

var pic: Control
var t := 0.0

func accent() -> Color:
	return Style.GOLD

func icon_name() -> String:
	return "ship"

func leave_text() -> String:
	return "Close"

func part() -> Array:
	return g.first_ship.PARTS[maxi(0, g.first_ship.stage() - 1)]

## How the part is worked, with your own keys.
func how() -> String:
	var gs = g.guided
	var fire := "FIRE" if g.touch else str(gs.key("mine", "SPACE"))
	match str(part()[0]):
		"scan":
			return "%s sends out a ping. It shows what no map has: wrecks, rich rocks, lost satellites." % ("SCAN" if g.touch else gs.key("ping", "C"))
		"mine":
			return "Point at a rock and hold %s. Fly over the loose ore to pull it in, then sell it at any station." % fire
		"guns":
			return "Get close and hold %s: they aim by themselves. %s fires your ship's special ability." % [fire, gs.key("ability_1", "1")]
		"hold":
			return "Ore and crates go in by themselves. The CARGO bar says how full she is: fill it before you fly back."
	return "A higher top speed and a harder push. That was the last part: she's yours, all of her, and every other ship is for sale."

func layout():
	if frame == null or not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	frame.size = Vector2(minf(820.0, vs.x - 24.0), minf(box.get_combined_minimum_size().y + 130.0, vs.y - 24.0))
	frame.position = ((vs - frame.size) * 0.5).round()
	if foot_dev != dev_key():
		build_footer()

func rebuild():
	clear()
	var p := part()
	var done: bool = g.first_ship.complete()
	heading("YOUR CRUISER IS FINISHED" if done else "NEW PART FITTED", "Ship sales are open to you" if done else "Part %d of %d" % [g.first_ship.stage(), g.first_ship.DONE])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	box.add_child(h)
	pic = Control.new()
	pic.custom_minimum_size = Vector2(PIC)
	pic.draw.connect(_draw_ship)
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	var nm: Label = g.ui.lbl(str(p[1]).to_upper(), 24, Style.GOLD)
	nm.add_theme_font_override("font", g.ui.ui_bold)
	v.add_child(nm)
	v.add_child(g.ui.wrap_lbl("It " + str(p[2]) + "." if not str(p[0]) in ["guns", "hold"] else "They " + str(p[2]) + ".", 16, Color.WHITE, 420))
	v.add_child(g.ui.wrap_lbl(how(), 12, g.ui.C_TEXT, 420))
	var b: Button = g.ui.btn("Fly her" if done else "Got it", func(): close(), false, "", 12)
	b.custom_minimum_size = Vector2(160, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	for i in range(g.first_ship.DONE):
		row.add_child(_place(i))

## One of the five places: on her, or the job that earns it.
func _place(i: int) -> Control:
	var on: bool = i < g.first_ship.stage()
	var new_: bool = i == g.first_ship.stage() - 1
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", Style.panel(Style.GOLD if new_ else (Style.GOOD if on else Style.DIM), 6.0))
	c.modulate.a = 1.0 if on else 0.6
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	c.add_child(v)
	v.add_child(g.ui.lbl(str(g.first_ship.PARTS[i][1]), 9, Color.WHITE if on else g.ui.C_DIM))
	v.add_child(g.ui.lbl("NEW" if new_ else ("Fitted" if on else str(FirstJob.JOBS[i].name)), 8, Style.GOLD if new_ else (Style.GOOD if on else g.ui.C_DIM)))
	return c

func _process(dt: float):
	super(dt)
	t += dt
	if pic != null and is_instance_valid(pic):
		pic.queue_redraw()

func _draw_ship():
	var tex: Texture2D = g.vworld.thumb("vx_ship_" + str(g.db.hull(int(g.db.starter)).key), PIC, -PI * 0.5, Color(0, 0, 0, 1), 0.75, ROOM) if g.get("vworld") != null else null
	if tex == null:
		return
	pic.draw_texture_rect(tex, Rect2(Vector2.ZERO, Vector2(PIC)), false)
	var k := fposmod(t / LOOP, 1.0)
	for s in SPOTS[str(part()[0])]:
		var c: Vector2 = Vector2(PIC) * 0.5 + (s[0] as Vector2) * PIC.y
		var r: float = float(s[1]) * PIC.y
		pic.draw_arc(c, r, 0.0, TAU, 48, Style.GOLD, 2.5, true)
		pic.draw_arc(c, r * (1.0 + 0.5 * k), 0.0, TAU, 48, Color(Style.GOLD, 0.7 * (1.0 - k)), 2.0, true)
