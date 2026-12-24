extends RefCounted
## What a thing for sale looks like in a shop's screens, as a live 3D model
## (stage3d.gd): large over a projector on its card, where it can be dragged
## round, and small on its row. The shop card (stations/shop_card.gd), the
## counters (planets/city_shop.gd, stations/sales_ui.gd, paint_shop.gd,
## decor_shop.gd) and the cards in the world all show it from here.
##
##   of(g, item, inf)   item: a shop item {kind, key}; inf: its card info
##                      (shop_items.gd info()). Gives {model, spec} for
##                      show_item(), or {} when there is nothing to show
##
## The model's name says how it stands, so a new thing for sale only needs
## its "model" in info(). test_ware_models fails on one that has no model.

const Stage3D := preload("res://src/ui/stage3d.gd")
const Refit := preload("res://src/core/refit.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

const SHIP := {"lie": "up", "yaw": 0.95, "pitch": 0.42, "room": 0.98, "fit": true}
const THING := {"lie": "up", "yaw": 0.6, "pitch": 0.38, "room": 0.76, "fit": true}
const GUN := {"lie": "flat", "yaw": -0.32, "pitch": 0.16, "room": 0.88, "fit": true}
const WORN := {"lie": "worn", "yaw": 0.45, "pitch": 0.1, "room": 0.84}
const BODY := {"lie": "up", "yaw": 0.4, "pitch": 0.14, "room": 0.92, "fit": true, "stand": true, "you": true}
const PIECES := ["helmet", "torso", "legs", "pack"]
const SHIPS := ["vx_ship_", "vx_unit_", "vx_merc_", "vx_war_"]
const FLAT := ["vx_gun_", "vx_gmod_"]

static func of(g, item: Dictionary, inf := {}) -> Dictionary:
	var kind := str(item.get("kind", ""))
	var key := str(item.get("key", ""))
	if kind == "suitset":                        # the whole set, on you
		var look: Dictionary = g.personal.look().duplicate()
		for s in PIECES:
			look[s] = key
		return {"model": "", "spec": BODY.merged({"look": look})}
	if kind in PIECES:
		return {"model": "%s:%s" % [kind, key], "spec": WORN.duplicate()}
	var m := str(inf.get("model", ""))
	if m == "":
		return {}
	var d := {"model": m, "spec": THING.duplicate()}
	if SHIPS.any(func(p): return m.begins_with(p)):
		d.spec = SHIP.duplicate()
		if kind == "paint":
			d.spec.paint = key
		elif kind == "hull":
			d.spec.paint = Refit.paint_of(g.S, int(item.key))
	elif FLAT.any(func(p): return m.begins_with(p)):
		d.spec = GUN.duplicate()
	return d

## Whether there is anything to show.
static func has(g, item: Dictionary, inf: Dictionary) -> bool:
	return not of(g, item, inf).is_empty()

## Put a thing on a stage, in the rectangle of a control.
static func show(g, stage, key: String, at: Control, item: Dictionary, inf: Dictionary, col: Color, small := false):
	var d := of(g, item, inf)
	if d.is_empty():
		return
	var s: Dictionary = d.spec
	s.glow = Color(col, 0.5 if small else 0.8)
	if small:
		s.life = false
		s.stand = false
		s.room = minf(1.05, float(s.room) * 1.12)
	else:
		s.merge({"base": true, "drag": true, "clip": true}, true)
	if str(s.get("paint", "")) != "":
		s.li = paint(stage, str(s.paint), str(d.model))
	stage.show_item(key, at, str(d.model), s)

## A ship's paint scheme in the stage's own colours. A stage with more than
## one painted ship gives each a slot of its own.
static func paint(stage, key: String, model: String, slot := Refit.PAINT_SLOT) -> int:
	var p := Refit.paint_def(key)
	if p.is_empty():
		return 0
	var hulls: Array = stage.g.db.data.HULLS
	var i := hulls.find_custom(func(h): return model == "vx_ship_" + str(h.key))
	Refit.coat(stage.vox, slot, p, maxi(i, 0))
	return slot

## The ship on a plate in another scheme ("": as it left the yard).
static func repaint(stage, key: String):
	if stage != null and is_instance_valid(stage) and stage.items.has("ware"):
		stage.items["ware"].li = paint(stage, key, str(stage.items["ware"].model))

## Pointing at a scheme's button shows the ship on the plate in it. to_ship():
## the plate's stage; cur: what the ship wears.
static func try_on(b: Control, to_ship: Callable, key: String, cur: String):
	b.mouse_entered.connect(func(): repaint(to_ship.call(), key))
	b.mouse_exited.connect(func(): repaint(to_ship.call(), cur))

## A stage for a card or a panel kept across rebuilds: the one it has, or a
## new one once that went with the card it was in.
static func stage_of(g, had):
	return had if had != null and is_instance_valid(had) else Stage3D.new(g)

## The large picture of a card: a framed plate with the thing in it, on a
## stage of its own. tier: its rarity, whose colour it stands in.
static func plate(g, stage, item: Dictionary, inf: Dictionary, px: Vector2, tint: Color, tier := -1) -> Control:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(tint.r * 0.10, tint.g * 0.10, tint.b * 0.10, 0.85)
	s.border_color = Color(tint, 0.45)
	s.border_width_bottom = 2
	if tier > 0:
		Rarity.card(s, tier, 0.7)
	p.add_theme_stylebox_override("panel", s)
	p.clip_contents = true
	var at := Control.new()
	at.custom_minimum_size = px
	at.set_meta("ware", str(inf.get("name", "")))
	p.add_child(Stage3D.under(stage, at, true))
	stage.begin()
	show(g, stage, "ware", at, item, inf, Rarity.col(tier) if tier > 0 else tint)
	stage.finish()
	return p
