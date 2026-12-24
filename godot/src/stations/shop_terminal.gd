extends RefCounted
## The shop terminal, open from anywhere inside a shop: the interact key when
## nothing is in reach, or the shop_terminal key (T, pad D-pad up) even when
## you stand at an item, so whatever is on show still comes first.
## The scene answers shop_here() (the shop you are in, or nothing) and has
## open_terminal(); Bar is the prompt on screen while you are in one.
##   Stations, motherships: exchange.gd (panel_for() picks the screen).
##   Capital cities, outposts: surface.gd (the "room" of a counter's kiosk).
##   Ship Sales Hall: sales_hall.gd (the sales desk's list of every hull).

const Kiosk := preload("res://src/ui/kiosk.gd")
const CityShop := preload("res://src/planets/city_shop.gd")
const Creator := preload("res://src/stations/creator.gd")

## Shops whose terminal is the character screen (creator.gd): the mode and
## section it opens in. Outposts keep their short list.
const LOOK := {"barber": ["barber", ""], "threads": ["threads", ""], "armour": ["armour", ""], "helmets": ["helmets", "helmet"]}
## Displays that are a terminal already: the shop's terminal is that one.
const DESKS := ["catalogue", "decor_cat", "paintshop", "lawdesk", "missions", "kith"]

## A station shop's screen, when it has no desk() of its own: the character
## screen, or a list of what stands on its shelves (city_shop.gd `shelf`).
static func panel_for(g, room, z: int):
	var id := str(room.items.ZONES[z].id)
	if LOOK.has(id):
		return Creator.new(g, room, str(LOOK[id][0]), "", str(LOOK[id][1]))
	return CityShop.new(g, room, id, {}, false, false, room.items)

## The display in a station shop that is its terminal, or {}.
static func desk(room, z: int) -> Dictionary:
	for d in room.displays:
		if int(d.zone) == z and DESKS.has(str(d.item.kind)):
			return d
	return {}

## The prompt while you are in a shop: its name and the key, clickable. On
## touch the SHOP button (ui/touch.gd) stands in for it.
class Bar extends PanelContainer:
	var g
	var cb: Callable
	var sig := ""

	func _init(game, on_press: Callable):
		g = game
		cb = on_press
		mouse_filter = Control.MOUSE_FILTER_PASS
		visible = false

	func show_for(title: String, tint: Color, what := "Shop terminal"):
		visible = title != "" and not g.touch
		if not visible:
			return
		var s: String = title + str(tint) + g.controls.shown_device() + g.controls.label("shop_terminal")
		if s != sig:
			sig = s
			for c in get_children():
				remove_child(c)
				c.queue_free()
			add_theme_stylebox_override("panel", Kiosk.frame(tint, 6.0))
			var b := Kiosk.action_bar(g, title + "  ·  " + what, cb, tint, Kiosk.key_for(g, "shop_terminal"), false)
			b.focus_mode = Control.FOCUS_NONE      # Enter is the interact key here
			b.custom_minimum_size.x = b.get_combined_minimum_size().x + 72.0      # clear of the key chip
			add_child(b)
		reset_size()
		var vs := get_viewport_rect().size
		position = Vector2((vs.x - size.x) * 0.5, vs.y - 104.0 - size.y).round()
