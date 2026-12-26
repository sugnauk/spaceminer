extends HFlowContainer
## The things in the crate, body or box you're searching, a card each
## (inv_screen.gd container_strip()). In a crate you've just opened, and on
## any body you haven't searched (your own body box is never covered), they are
## covered (entries carry "hid", crate_loot.gd cover()): the search goes
## through them one at a time, best last, and lingers longer the rarer the
## thing under the cover is. A card turns over with its tier's flash and note,
## then keeps its glow. Epic and Relic things turn slowly as 3D models.
##
## What's found stays found: closing the screen halfway and coming back goes on
## where you left off. Covered things can't be taken.

const CrateLoot := preload("res://src/onfoot/crate_loot.gd")
const Floor := preload("res://src/onfoot/floor_items.gd")
const ItemView := preload("res://src/ui/item_view.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const SlotGrid := preload("res://src/ui/slot_grid.gd")
const Style := preload("res://src/ui/ui_style.gd")

const SIZE := Vector2(176, 172)
const ART := Vector2(156, 84)
const FIRST := 0.35                            # before the search starts, seconds
const LOOK := [0.38, 0.60, 1.00, 1.45]         # looking at a covered thing, by tier
const FLASH := 0.7

## Over a card: the cover and what the search shows on it, then the flash.
class Veil extends Control:
	var tier := 0
	var k := -1.0            # how far through this one the search is; -1 waiting
	var shown := -1.0        # seconds since it turned over; -1 still covered
	var covered := false

	func _draw():
		var r := Rect2(Vector2.ZERO, size)
		if covered:
			draw_rect(r, Color(0.035, 0.06, 0.085, 1.0))
			for i in range(-4, 12):
				var x := i * 22.0
				draw_colored_polygon(_clip([Vector2(x, r.end.y), Vector2(x + 9.0, r.end.y), Vector2(x + 9.0 + r.end.y * 0.6, 0), Vector2(x + r.end.y * 0.6, 0)]), Color(0.09, 0.14, 0.18, 0.55))
			var on := k >= 0.0
			var edge := Color(Style.NEON, 0.85 if on else 0.25)
			draw_rect(r.grow(-1.0), edge, false, 1.5 if on else 1.0)
			var c := size * 0.5 + Vector2(0, -6)
			if on:
				var y := lerpf(4.0, size.y - 4.0, 0.5 - 0.5 * cos(k * TAU * 1.5))
				draw_rect(Rect2(2, y - 12.0, size.x - 4.0, 24.0), Color(Style.NEON, 0.07))
				draw_line(Vector2(2, y), Vector2(size.x - 2.0, y), Color(Style.NEON, 0.55), 1.5)
				draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(k, 0.0, 1.0), 40, Style.NEON, 3.5, true)
				c += Vector2(cos(k * 9.0), sin(k * 9.0)) * 3.0
			var g2 := Color(0.75, 0.9, 0.98, 0.95 if on else 0.3)
			draw_arc(c - Vector2(2, 2), 8.0, 0.0, TAU, 24, g2, 2.5, true)
			draw_line(c + Vector2(4, 4), c + Vector2(11, 11), g2, 3.5, true)
		elif shown >= 0.0 and shown < FLASH:
			var f := 1.0 - shown / FLASH
			var col := Rarity.col(tier)
			draw_rect(r, Color(col.lerp(Color.WHITE, f * f * 0.7), f * f * [0.35, 0.6, 0.85, 1.0][tier]))
			var g3: float = (1.0 - f) * [6.0, 12.0, 20.0, 30.0][tier]
			draw_rect(r.grow(g3), Color(col, f), false, 2.0 + tier)
			if tier >= Rarity.EPIC:
				var x2 := lerpf(-40.0, size.x + 40.0, 1.0 - f)
				draw_colored_polygon(_clip([Vector2(x2 - 26.0, r.end.y), Vector2(x2, r.end.y), Vector2(x2 + 30.0, 0), Vector2(x2 + 4.0, 0)]), Color(1, 1, 1, 0.55 * f))
				for i in range(14 if tier == 2 else 26):
					var a := i * 2.399
					var d := (0.35 + 0.65 * fposmod(i * 0.618, 1.0)) * (1.0 - f * f) * (90.0 + 30.0 * tier)
					var p := size * 0.5 + Vector2(cos(a) * 1.15, sin(a)) * (46.0 + d)
					draw_rect(Rect2(p - Vector2.ONE * (1.0 + 2.5 * f), Vector2.ONE * (2.0 + 5.0 * f)), Color(col.lightened(0.35), f))

	func _clip(pts: Array) -> PackedVector2Array:
		var got := Geometry2D.intersect_polygons(PackedVector2Array(pts), PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))
		return got[0] if not got.is_empty() else PackedVector2Array([Vector2.ZERO, Vector2(0.1, 0), Vector2(0, 0.1)])

var scr                  # the inv_screen.gd this is part of
var g
var items: Array
var opts: Dictionary
var cards: Array = []    # {e, card, veil, body}
var on_change := Callable()

func _init(screen, its: Array, o: Dictionary, changed := Callable()):
	scr = screen
	g = screen.g
	items = its
	opts = o
	on_change = changed
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 14)
	for e in items:
		_add(e)
	if items.is_empty():
		add_child(g.ui.lbl("Empty. Drag your own things here to leave them.", 8, g.ui.C_DIM))

## The entries you can see and take.
static func found(its: Array) -> Array:
	return its.filter(func(e): return not e.has("hid"))

func _add(e: Dictionary):
	var card := PanelContainer.new()
	card.custom_minimum_size = SIZE
	card.set_meta("loot", e)
	var veil := Veil.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.tier = Rarity.of(str(e.k))
	veil.covered = e.has("hid")
	var c := {"e": e, "card": card, "veil": veil}
	if veil.covered:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.08)
		card.add_theme_stylebox_override("panel", sb)
	else:
		_fill(c)
	card.add_child(veil)
	cards.append(c)
	add_child(card)

func _fill(c: Dictionary):
	var lo = g.loadout
	var ui = g.ui
	var card: PanelContainer = c.card
	var e: Dictionary = c.e
	var k := str(e.k)
	var n := int(e.n)
	var kind: String = lo.kind_of(k)
	var r := Rarity.of(k)
	var sb := StyleBoxFlat.new()
	sb.set_content_margin_all(0)
	card.add_theme_stylebox_override("panel", Rarity.card(sb, r))
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(art(g, k, ART, r >= Rarity.EPIC))
	var nl: Label = ui.lbl(("%s CR" % g.fmt(n)) if k == "cr" else lo.item_name(k) + (" x%d" % n if n > 1 else ""), 8, Color.WHITE)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nl)
	var worth: float = lo.value_of(k) * n
	var sub: Label = ui.lbl(" ", 8, ui.C_DIM)
	if not kind in ["cr", "cargo"]:
		sub.text = Rarity.title(r) + ("  ·  sells for %s" % g.fmt(worth) if worth > 0.0 else "")
		sub.add_theme_color_override("font_color", Rarity.col(r))
	v.add_child(sub)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)
	var b: Button
	if kind == "cargo":
		var is_tagged: bool = (opts.get("tagged", []) as Array).has(e)
		var cb: Callable = opts.get("on_tag", func(_x): pass)
		b = ui.btn("Tagged" if is_tagged else "Tag for robots", func():
			cb.call(e)
			scr._redo(), is_tagged or not opts.has("on_tag"))
	else:
		var why: String = lo.take_lock(k, 1)
		b = ui.btn("Take", func():
			lo.take(e)
			g.audio.play("collect", Vector2.ZERO, -6.0)
			scr._redo(), why != "", why)
		card.tooltip_text = why
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.set_drag_forwarding(func(_at): return scr._drag_preview(card, {"inv": "loot", "e": e, "k": k}, SlotGrid.icon_for(k), Rarity.col(r)), Callable(), Callable())
	v.add_child(b)
	m.add_child(v)
	card.add_child(m)

## An item as a 3D model, or its icon for what has none.
static func art(game, k: String, px: Vector2, turning := false) -> Control:
	var lo = game.loadout
	var parts := k.split(":")
	var vw = game.get("vworld")
	var layer = vw.layer if vw != null else null
	var view: Control = null
	if layer != null:
		if parts[0] == "suit" and parts.size() > 2 and preload("res://src/onfoot/suits.gd").is_set(parts[2]) or parts[0] == "suit" and parts[1] == "pack":
			view = ItemView.new(game, "", {parts[1]: parts[2]}, px, turning)
		else:
			var mdl := Floor.model_of(k)
			if mdl != "vx_int_loot_drop" and layer.has_sprite(mdl):
				view = ItemView.new(game, mdl, {}, px, turning)
				view.turn = 0.0 if mdl.begins_with("vx_gun_") else -PI * 0.5 + 0.35
				view.zoom = 1.75 if mdl.begins_with("vx_find_") or mdl.begins_with("vx_boost_") else 1.0
				view._fit()
	if view != null:
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return view
	var tr := TextureRect.new()
	tr.custom_minimum_size = px
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = Style.icon(SlotGrid.icon_for(k), lo.item_col(k), 4)
	return tr

func _process(dt: float):
	for c in cards:
		var vl: Veil = c.veil
		if vl.shown >= 0.0 and vl.shown < FLASH:
			vl.shown += dt
			vl.queue_redraw()
	search(dt)

## One step of the search. The time spent on the thing under your hand is kept
## with the container's options, so a rebuilt screen carries on.
func search(dt: float):
	for c in cards:
		if not c.veil.covered:
			continue
		var t: float = float(opts.get("look", -FIRST)) + dt
		var need: float = LOOK[c.veil.tier]
		if float(opts.get("look", -FIRST)) <= 0.0 and t > 0.0:
			g.audio.play(sounds() + "search", Vector2.ZERO, -8.0)
		opts["look"] = t
		c.veil.k = clampf(t / need, 0.0, 1.0) if t > 0.0 else -1.0
		c.veil.queue_redraw()
		if t >= need:
			uncover(c)
		return

## A crate lets go of its seal; anything else is read by your scanner.
func sounds() -> String:
	return "case_" if opts.get("sealed", false) else "loot_"

func uncover(c: Dictionary):
	opts["look"] = 0.0
	c.e.erase("hid")
	c.veil.covered = false
	c.veil.shown = 0.0
	c.veil.z_index = 2
	_fill(c)
	c.card.move_child(c.veil, -1)
	g.audio.play(sounds() + str(c.veil.tier), Vector2.ZERO, [-9.0, -6.0, -2.0, 0.0][c.veil.tier])
	if cards.any(func(x): return x.veil.covered):
		g.audio.play(sounds() + "search", Vector2.ZERO, -8.0)
	if on_change.is_valid():
		on_change.call()
