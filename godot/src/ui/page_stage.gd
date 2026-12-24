extends MarginContainer
## 3D models on a Wristlink page made of cards. A page builds itself as usual
## and puts slots where its pictures go; every slot is then drawn live, in 3D
## (stage3d.gd):
##
##   body = PageStage.page(ui, body)                  # build the page in what it gives back
##   card.add_child(PageStage.slot("vx_ship_skiff", PageStage.SHIP, Vector2(120, 80)))
##   var plate = PageStage.plate(ui, slot, Style.CYAN)    # a framed plate with the slot in it
##
## Two kinds of slot, on a stage each, so a page is cheap to keep open:
##   still (slot)       a card's picture. It is drawn once and turns only while
##                      you point at its card (spec "card") or at itself
##   lively (showpiece) the page's one or two big ones: on a projector, leaning
##                      toward the mouse, turned by dragging
## Models are read only once they are scrolled into sight.

const Stage3D := preload("res://src/ui/stage3d.gd")
const Ware := preload("res://src/ui/ware_model.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

const SHIP := Ware.SHIP
const THING := Ware.THING
const BODY := {"lie": "up", "yaw": 0.4, "pitch": 0.14, "room": 0.92, "fit": true, "stand": true, "you": true}
const PAINTS := [54, 55, 56, 48, 49, 50, 51, 52, 53, 62, 63]      # colour slots for painted ships, one each (57 to 61 are your suit)
const META := "slot3d"

var g
var inner: VBoxContainer
var calm                         # the stage of the cards' pictures
var lively                       # the stage of the showpieces

## The box to build a page in, instead of its body. The Wristlink keeps its
## two stages from one page to the next.
static func page(ui, body: Container) -> VBoxContainer:
	var me = load("res://src/ui/page_stage.gd").new()
	me.g = ui.g
	var kept: Array = ui.get_meta("page_stages", []) if body == ui.body else []
	if kept.size() < 2 or not is_instance_valid(kept[0]) or not is_instance_valid(kept[1]):
		kept = [Stage3D.new(ui.g), Stage3D.new(ui.g)]
		kept[0].calm = true
		if body == ui.body:
			ui.set_meta("page_stages", kept)
	me.calm = kept[0]
	me.lively = kept[1]
	me.inner = VBoxContainer.new()
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	me.add_child(me.inner)
	for s in kept:
		if s.get_parent() != null:
			s.get_parent().remove_child(s)
		s.begin()
		s.finish()                    # the last page's models go
		s.hide()
		me.add_child(s)
	body.add_child(me)
	me.gather.call_deferred()
	return me.inner

static func slot(model: String, spec: Dictionary, px: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = px
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta(META, {"model": model, "spec": {"life": false, "wake": true, "stand": false}.merged(spec)})
	return c

static func showpiece(model: String, spec: Dictionary, px: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = px
	c.mouse_filter = Control.MOUSE_FILTER_PASS      # the wheel still scrolls the page
	c.set_meta(META, {"model": model, "spec": {"base": true, "drag": true, "clip": true}.merged(spec), "lively": true})
	return c

## Your own character, as you are dressed now.
static func you(px: Vector2, spec := {}) -> Control:
	return showpiece("", BODY.merged(spec, true), px)

## A hull in its paint.
static func hull(g_, i: int, spec := {}) -> Dictionary:
	var s := SHIP.merged(spec, true)
	var key: String = Ware.Refit.paint_of(g_.S, i) if g_.S.hull_owned.has(i) else ""
	if key != "":
		s.paint = key
	return {"model": "vx_ship_" + str(g_.db.hull(i).key), "spec": s}

## Put the slots on their stages: once the page is built, and again when a
## part of it changed.
func gather():
	if not is_inside_tree():
		return
	for s in [calm, lively]:
		s.begin()
	var n := 0
	var painted := 0
	for c in inner.find_children("*", "Control", true, false):
		if not c.has_meta(META):
			continue
		var d: Dictionary = c.get_meta(META)
		var s = lively if d.get("lively", false) else calm
		var spec: Dictionary = d.spec
		if str(spec.get("paint", "")) != "":
			spec.li = Ware.paint(s, str(spec.paint), str(d.model), PAINTS[painted % PAINTS.size()])
			painted += 1
		s.show_item("%s#%d" % [d.model, n] if s == calm else "show%d" % n, c, str(d.model), spec)
		n += 1
	for s in [calm, lively]:
		s.finish()
		s.visible = not s.items.is_empty()

## A plate for a slot: dark glass with a floor line in its colour.
static func plate(pic: Control, col: Color, on := true) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(col.r * 0.10, col.g * 0.10, col.b * 0.10, 0.75)
	s.border_color = Color(col, 0.45 if on else 0.2)
	s.border_width_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(pic)
	return p
