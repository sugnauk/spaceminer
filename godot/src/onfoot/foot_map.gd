extends CanvasLayer
## On-foot minimap (v0.55): the Area map (ui/area_map_ui.gd) in small, the
## floor round you as it really looks, bottom right, whenever you walk somewhere that has an area map
## (src/onfoot/area_map.gd). It names your floor, shows shops, lifts and
## your ship, and when a route is set (Wristlink Map > Area) it points the
## way: a dashed line on the plan, an arrow on the rim when the end is off
## the map, and a line of directions under it ("Ironhide · 42 m", "Take
## the lift to L3"). Click it for the full map. Settings > Interface turns
## it off (settings.foot_map).

const AreaMap := preload("res://src/ui/area_map_ui.gd")
const Style := preload("res://src/ui/ui_style.gd")
const SIDE := 190.0
const TOUCH_K := 0.62           # its size on touch
const SPAN := 820.0             # world units across the minimap

var g
var view: MiniView

func _init(game):
	g = game
	layer = 64

func _ready():
	view = MiniView.new(g)
	view.visible = false
	add_child(view)

func shown() -> bool:
	if g == null or g.S.is_empty() or g.get("area_map") == null or g.ui == null:
		return false
	if not bool(g.settings.get("foot_map", true)) or g.smoke or g.entrances.on():
		return false
	if g.ui.win.visible or g.ui.blocking():
		return false
	if g.get("scenes") != null and g.scenes.busy():
		return false
	var n: Node = g.area_map.scene()
	if n == null:
		return false
	for key in ["modal", "loot_ui"]:
		var m = n.get(key)
		if m != null and is_instance_valid(m) and (not (m is CanvasItem) or (m as CanvasItem).visible):
			return false
	if g.touch and n.get("beam_st") is Dictionary and not n.beam_st.is_empty():
		return false          # a Beam Relay chamber on a phone: the camera shows the room itself
	if n.get("leaving") == true or n.get("dead") == true:
		return false
	# UI overhaul stage 3: a shop's item card fills that corner
	var sp = n.get("panel")
	if sp is Object and is_instance_valid(sp) and sp.get("card") is CanvasItem and (sp.card as CanvasItem).visible and n.get("near") is Dictionary and (n.near as Dictionary).has("item"):
		return false
	return g.area_map.available()

func _process(_dt: float):
	if view == null:
		return
	var on := shown()
	view.visible = on and not (g.get("exchange") != null and g.exchange.covered())
	if not on:
		return
	var vs := get_viewport().get_visible_rect().size
	var s: float = g.ui.ui_scale if g.ui.get("ui_scale") != null else 1.0
	view.scale = Vector2.ONE * s
	view.size = Vector2(SIDE, SIDE + 58.0)
	# above the weapon card / Wristlink chip in the bottom-right corner
	view.position = Vector2(vs.x - (SIDE + 16.0) * s, vs.y - (SIDE + 58.0 + 112.0) * s)
	if g.touch:       # small, in the top corner, where the radar is in flight
		view.scale = Vector2.ONE * s * TOUCH_K
		view.size.y = SIDE + 20.0
		view.position = Vector2(vs.x - (SIDE * TOUCH_K + 8.0) * s, 4.0 * s)
	view.follow()
	view.queue_redraw()

class MiniView extends Control:
	var g
	var t := 0.0
	var mini: Mini
	var of := ""                  # the map and floor it was built for

	func _init(game):
		g = game
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "Area map: click for the full map and routes"

	func _process(dt: float):
		t += dt

	## The board for the floor you're on, over you.
	func follow():
		var info: Dictionary = g.area_map.current()
		if info.is_empty():
			return
		var f: Dictionary = info.floors[int(info.fl)]
		var jobs: Array = g.marks.station_marks(g.db.system_of(int(str(info.venue).substr(8)))) if str(info.venue).begins_with("station:") else []
		var key := "%s %s %d %d" % [info.venue, f.id, (f.pois as Array).size() + (f.rooms as Array).size(), hash(jobs.map(func(j): return [j.key, j.tracked]))]
		if key != of or mini == null:
			of = key
			if mini != null:
				mini.queue_free()
			mini = Mini.new(g.ui, int(info.fl), g.area_map.places(info, int(info.fl)))
			mini.position = Vector2(1, 19)
			mini.size = Vector2(SIDE - 2.0, SIDE - 2.0)
			mini.show_behind_parent = true
			add_child(mini)
		mini.on_me(info)

	func _gui_input(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			if g.get("wristlink") != null:
				g.wristlink.open_map()
			accept_event()

	func _draw():
		var am = g.area_map
		var info: Dictionary = am.current()
		if info.is_empty():
			return
		var f: Dictionary = info.floors[int(info.fl)]
		var font: Font = g.ui.ui_bold
		var fsz: int = g.ui.fs(8) - 2
		var box := Rect2(0, 18, SIDE, SIDE)
		# header: where you are
		var title := str(f.name) if (info.floors as Array).size() > 1 else str(info.title)
		draw_string(font, Vector2(2, 13), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, SIDE - 4, fsz, Color(0.34, 0.85, 1.0))
		if not g.touch:
			draw_string(font, Vector2(2, 13), g.controls.prompt("win_map"), HORIZONTAL_ALIGNMENT_RIGHT, SIDE - 4, fsz - 1, Color(0.55, 0.6, 0.66))
		var span: float = float(info.get("span", SPAN))
		var me: Vector2 = info.player
		var view := Rect2(me - Vector2(span, span) * 0.5, Vector2(span, span))
		# route: an arrow on the rim when its next step is off the map
		var gd: Dictionary = am.guide(info)
		if not gd.is_empty():
			var tp: Vector2 = gd.p
			for q in am.way(info, gd):         # where the way leaves the map, not where it ends
				if not view.grow(-30.0).has_point(q):
					tp = q
					break
			if not view.grow(-30.0).has_point(tp) and tp.distance_to(me) > 1.0:
				var dir := (tp - me).normalized()
				var c := box.get_center()
				var half := SIDE * 0.5 - 12.0
				var m := maxf(absf(dir.x), absf(dir.y))
				var at: Vector2 = c + dir / m * half
				var sd := dir.orthogonal()
				var pulse := 0.6 + 0.4 * sin(t * 6.0)
				draw_colored_polygon(PackedVector2Array([at + dir * 8.0, at - dir * 5.0 + sd * 7.0, at - dir * 5.0 - sd * 7.0]), Color(AreaMap.ROUTE, pulse))
		# keyline and corner brackets
		draw_rect(box, Color(0.25, 0.78, 0.92, 0.55), false, 1.0)
		var bl := 12.0
		var bc := Style.ACCENT
		for corner in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
			var sx := 1.0 if corner.x == box.position.x else -1.0
			var sy := 1.0 if corner.y == box.position.y else -1.0
			draw_line(corner, corner + Vector2(bl * sx, 0), bc, 2.0)
			draw_line(corner, corner + Vector2(0, bl * sy), bc, 2.0)
		# directions: where to, then how
		if gd.is_empty() and g.touch:
			return
		var y := box.end.y + 4.0
		draw_rect(Rect2(0, y, SIDE, 36), Color(0.02, 0.035, 0.06, 0.8))
		if gd.is_empty():
			draw_string(g.ui.ui_font, Vector2(6, y + 22), "Click to open the map and set a route", HORIZONTAL_ALIGNMENT_LEFT, SIDE - 10, fsz - 1, Color(0.55, 0.6, 0.66))
		else:
			var parts: PackedStringArray = str(gd.text).split("  ·  ", true, 1)
			_diamond(Vector2(10, y + 10), 4.0)
			draw_string(font, Vector2(20, y + 14), parts[0], HORIZONTAL_ALIGNMENT_LEFT, SIDE - 24, fsz, AreaMap.ROUTE.lerp(Color.WHITE, 0.4))
			if parts.size() > 1:
				draw_string(g.ui.ui_font, Vector2(20, y + 30), parts[1], HORIZONTAL_ALIGNMENT_LEFT, SIDE - 24, fsz - 1, Color(0.9, 0.93, 0.96))

	func _diamond(c: Vector2, r: float):
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), AreaMap.ROUTE)

## The Area map's board, small: no names, always over you, a click opens the
## full map (MiniView takes it).
class Mini extends AreaMap.View:
	func _init(owner_ui, floor_i: int, places: Array):
		super(owner_ui, floor_i, places)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		names.clear()
		name_k = 0.0
		pin_side = 18.0
		stem = 7.0
		lv_top = 1
		pace = 20              # you are walking: no two in a row
		dim = Callable()
		for pin in pins:
			pin.big = false
		_fit = false

	func on_me(now: Dictionary):
		info = now
		k = size.x / float(now.get("span", SPAN))
		at = now.player - Vector2(0, rise(now.player))

	func _process(dt: float):
		t += dt
		if is_visible_in_tree():
			_ground.queue_redraw()
			_pins.queue_redraw()
