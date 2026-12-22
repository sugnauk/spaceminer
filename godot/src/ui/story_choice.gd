extends Node
## The card a story decision is made on (careers/story.gd pending() /
## choose()): who is asking, what they say, and two options side by side, each
## with everything it changes: standing with every faction, credits, and who
## flies with you next. It uses ui.modal, so the game waits while it is up and
## pads, Esc and the scale setting work as on the console card.
##
## It opens by itself once things are calm (nobody shooting, nobody talking on
## the radio, no reward card, no window). Esc puts it off: the decision then
## waits in the Contracts app (story.entries()) and nothing is lost.

const Kit = preload("res://src/ui/page_kit.gd")
const W := 330.0
const CALM := 1.2                         # seconds of quiet before it opens
const SPACES := ["", "station_interior"]  # scenes it may open over by itself

var g
var quiet := 0.0
var put_off := ""                         # the decision you closed without answering

func _init(game):
	g = game
	name = "StoryChoice"

static func sig(q: Dictionary) -> String:
	return "%s:%d" % [q.chain, int(q.step)]

func calm() -> bool:
	if g.smoke or g.paused or g.entrances.on() or g.ui == null or g.ui.blocking() or g.ui.win.visible or not (str(g.scenes.mode) in SPACES) or g.scenes.busy():
		return false
	if g.scenes.in_mode() and g.scenes.mode_node != null and g.scenes.mode_node.get("modal") != null:
		return false                 # a shop card is open
	if not g.comms.cur.is_empty() or not g.comms.queue.is_empty() or g.rewards.card != null:
		return false
	return g.scenes.in_mode() or not g.pilot.engaged()

func _process(dt: float):
	if not calm():
		quiet = 0.0
		return
	quiet += dt
	if quiet < CALM:
		return
	quiet = 0.0
	var q: Dictionary = g.story.waiting()
	if not q.is_empty() and sig(q) != put_off:
		open(q)

func open(q: Dictionary):
	var ui = g.ui
	put_off = sig(q)             # set now, so Esc needs no hook of its own
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("%s  ·  YOUR DECISION" % str(q.title).to_upper(), 9, ui.C_DIM))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var pd: Dictionary = g.people.def(str(q.key))
	var side := str(pd.get("side", q.side))
	head.add_child(Kit.plate(Kit.face(str(q.who), str(pd.get("role", "")), side, 9), Kit.side_col(side), Vector2(96, 96)))
	var say := VBoxContainer.new()
	say.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(say)
	say.add_child(ui.lbl(str(q.who), 14, Kit.side_col(side)))
	say.add_child(ui.lbl(str(q.from), 8, ui.C_DIM))
	say.add_child(ui.wrap_lbl("\"%s\"" % str(q.line), 10, ui.C_TEXT, W * 2.0 - 96.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in range((q.options as Array).size()):
		row.add_child(_option(q, i))
	v.add_child(ui.lbl("[B] decide later" if g.controls.device == "pad" else "Esc decides later. It waits for you in Contracts.", 8, ui.C_DIM))
	ui.modal.show()
	g.controls.focus_idx = 0
	g.controls.focus_surf = null

func _option(q: Dictionary, i: int) -> Control:
	var ui = g.ui
	var b: Dictionary = q.options[i]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(Color("#7fd0ff") if i == 0 else Color("#ffb35a")))
	p.size_flags_vertical = Control.SIZE_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(W, 0)
	p.add_child(v)
	v.add_child(ui.lbl(str(b.label), 12, Color.WHITE))
	v.add_child(ui.wrap_lbl(str(b.text), 9, ui.C_TEXT, W))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var chips := Kit.flow()
	chips.custom_minimum_size.x = W
	v.add_child(chips)
	for e in g.story.effects(b):
		chips.add_child(Kit.chip(ui, "%s %+d" % [e[0], int(e[1])], e[2]))
	if float(b.get("credits", 0.0)) > 0.0:
		chips.add_child(Kit.chip(ui, "+%s CR" % g.fmt(float(b.credits)), Color("#ffce69")))
	if str(b.get("help", "")) != "":
		chips.add_child(Kit.chip(ui, "%s ship flies with you next" % str(g.factions.def(str(b.help)).get("short", b.help)), Color("#7fd0ff")))
	var pick: Button = ui.btn(str(b.label), func():
		ui.modal.hide()
		g.story.choose(str(q.chain), i), false, "", 10)
	v.add_child(pick)
	return p
