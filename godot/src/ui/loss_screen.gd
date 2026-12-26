extends Node
## Your ship is gone (careers/losses.gd tell()): what finished her, what you did
## wrong on the way, in order, what would have saved her, what went with her and
## what is safe. It waits until the wreck has burnt out and you have woken up,
## then holds the game until you close it. It uses ui.modal, like story_choice.gd.
##   g.loss_screen.queue({title, how, ship, model, slips: [{icon, text, ago}],
##       tip, you, aboard, extra: [[icon, text]], out})

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Law := preload("res://src/ui/law_kit.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Slips := preload("res://src/flight/slips.gd")

const WAIT := 2.2                # seconds after the end, for the explosion
const LEFT_W := 330.0
const RIGHT_W := 520.0

var g
var next := {}
var last := {}                   # what the screen shows, or showed
var wait := 0.0

func _init(game):
	g = game
	name = "LossScreen"

func queue(d: Dictionary):
	last = d
	next = {} if g.smoke else d
	wait = WAIT
	if g.ui != null:
		g.ui.log_note("%s: %s" % [str(d.title), str(d.how)], Style.BAD)

func _process(dt: float):
	if next.is_empty():
		return
	wait -= dt
	if wait > 0.0 or g.ui == null or g.ui.blocking() or g.scenes.busy() or g.scenes.jumping():
		return
	var d := next
	next = {}
	open(d)

func open(d: Dictionary):
	var ui = g.ui
	last = d
	for c in ui.modal.get_children():
		c.queue_free()
	var red := Style.BAD
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("%s  ·  %s" % ["ESCAPE POD" if d.get("out", false) or str(d.get("pod", "killed")) != "killed" else "MED BAY", str(d.ship).to_upper()], 9, ui.C_DIM))
	v.add_child(ui.title_lbl(str(d.title).to_upper(), 26, red))
	v.add_child(ui.wrap_lbl(str(d.how), 10, Style.TEXT, LEFT_W + RIGHT_W))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	# the ship as she was
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size.x = LEFT_W
	row.add_child(left)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(LEFT_W, 210)
	left.add_child(pic)
	var stage := Stage3D.new(g)
	stage.begin()
	stage.show_item("ship", pic, str(d.model), {"lie": "up", "drag": true, "yaw": -0.6, "pitch": 0.5, "spin": 0.12, "room": 0.92, "clip": true, "glow": Color(red, 0.9)})
	stage.finish()
	for e in d.get("extra", []):
		left.add_child(Law.fact(ui, str(e[0]), str(e[1]), Style.GOLD, LEFT_W))
	left.add_child(Law.fact(ui, "shield", "Safe: your credits and everything at your base", Style.GOOD, LEFT_W))
	# what went wrong
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = RIGHT_W
	row.add_child(right)
	var slips: Array = d.get("slips", [])
	if not slips.is_empty():
		right.add_child(ui.lbl("WHAT WENT WRONG", 9, red))
		for i in range(slips.size()):
			right.add_child(_slip(i, slips[i]))
	right.add_child(_tip(str(d.get("tip", ""))))
	for e in [["armour", "LEFT IN THE WRECK, %d MINUTES TO GO BACK FOR IT" % int(g.losses.BOX_TIME / 60.0) if d.get("wreck", false) else "LOST WITH YOU", str(d.get("you", ""))], ["crate", "LOST ABOARD", str(d.get("aboard", ""))]]:
		if str(e[2]) != "":
			right.add_child(ui.lbl(str(e[1]), 8, ui.C_DIM))
			right.add_child(Law.fact(ui, str(e[0]), str(e[2]), red, RIGHT_W))
	if d.get("out", false):
		right.add_child(Law.fact(ui, "armour", "You got out with everything on you", Style.GOOD, RIGHT_W))
	v.add_child(Stage3D.under(stage, row))
	var go: Button = ui.btn("Continue", func(): ui.modal.hide(), false, "", 10)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(go)
	ui.modal.show()
	g.controls.focus_idx = 0
	g.controls.focus_surf = null

func _slip(i: int, s: Dictionary) -> Control:
	var ui = g.ui
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Page.box(Style.BAD))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(ui.title_lbl(str(i + 1), 16, Style.BAD.lerp(Color.WHITE, 0.3)))
	var ago := float(s.ago)
	var l: Label = ui.wrap_lbl(str(s.text), 8, Color.WHITE, RIGHT_W - 130.0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(gap)
	var when: Label = ui.lbl("at the end" if ago < 3.0 else "%s before" % Slips.clock(ago), 8, ui.C_DIM)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(when)
	return p

func _tip(text: String) -> Control:
	var ui = g.ui
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Page.box(Style.CYAN))
	var v := VBoxContainer.new()
	v.add_child(ui.lbl("WHAT WOULD HAVE SAVED HER", 8, Style.CYAN))
	v.add_child(ui.wrap_lbl(text, 8, Style.TEXT, RIGHT_W - 24.0))
	p.add_child(v)
	return p
