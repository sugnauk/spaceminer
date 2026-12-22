extends Node
## The card a story decision is made on (careers/story.gd pending() /
## choose()): who is asking, what they say, and two options side by side (three when the question is
## who to go to war with, careers/war_side.gd), each
## with everything it changes: standing with every faction, credits, and who
## flies with you next. It uses ui.modal, so the game waits while it is up and
## pads, Esc and the scale setting work as on the console card.
##
## It opens by itself once things are calm (nobody shooting, nobody talking on
## the radio, no reward card, no window). Esc puts it off: the decision then
## waits in the Contracts app (story.entries()) and nothing is lost.

const Kit = preload("res://src/ui/page_kit.gd")
const W := 330.0
const W3 := 380.0                         # with three options
const CALM := 1.2                         # seconds of quiet before it opens
const SPACES := ["", "station_interior"]  # scenes it may open over by itself

var g
var quiet := 0.0
var put_off := ""                         # the decision you closed without answering

func _init(game):
	g = game
	name = "StoryChoice"

static func sig(q: Dictionary) -> String:
	return "%s:%d:%s" % [q.chain, int(q.step), str(q.get("stop", ""))]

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
	if str(q.get("note", "")) != "":
		say.add_child(ui.lbl(str(q.note), 9, Color("#ffce69")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for i in range((q.options as Array).size()):
		row.add_child(_option(q, i))
	v.add_child(ui.lbl(later(), 8, ui.C_DIM))
	ui.modal.show()
	g.controls.focus_idx = 0
	g.controls.focus_surf = null

func _option(q: Dictionary, i: int) -> Control:
	var ui = g.ui
	var b: Dictionary = q.options[i]
	var w := W if (q.options as Array).size() < 3 else W3
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box(g.factions.color(str(b.war)) if b.has("war") else (Color("#7fd0ff") if i == 0 else Color("#f6e3a6"))))
	p.size_flags_vertical = Control.SIZE_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(w, 0)
	p.add_child(v)
	v.add_child(ui.lbl(str(b.label), 12, Color.WHITE))
	v.add_child(ui.wrap_lbl(str(b.text), 9, ui.C_TEXT, w))
	if b.has("war"):
		for t in g.war.terms(str(b.war), b.get("stand", {})):
			v.add_child(ui.wrap_lbl(("+  " if bool(t[1]) else "–  ") + str(t[0]), 9, Color("#8fe07a") if bool(t[1]) else Color("#ff8a7a"), w))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var chips := Kit.flow()
	chips.custom_minimum_size.x = w
	v.add_child(chips)
	for e in g.story.effects(b):
		chips.add_child(Kit.chip(ui, "%s %+d" % [e[0], int(e[1])], e[2]))
	if float(b.get("credits", 0.0)) > 0.0:
		chips.add_child(Kit.chip(ui, "+%s CR" % g.fmt(float(b.credits)), Color("#f6e3a6")))
	for t in g.story.promises(b):
		chips.add_child(Kit.chip(ui, t, Color("#7fd0ff")))
	var pick: Button = ui.btn(str(b.label), func():
		ui.modal.hide()
		g.story.choose(str(q.chain), i), false, "", 10)
	v.add_child(pick)
	return p

## What backing out of the card means, at its foot.
func later() -> String:
	var here: bool = g.wfinale.asker != ""      # face to face: they stand there and wait
	if g.controls.device == "pad":
		return "[B] decide later"
	return "Esc decides later. They will wait here for your answer." if here else "Esc decides later. It waits for you in Contracts."
