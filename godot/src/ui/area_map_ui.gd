extends RefCounted
## Map > Area (v0.55): the floor plan of wherever you are on foot, on the
## Wristlink. Floor tabs down the side (a station's hangar and its four
## exchange floors share one map), every shop, room, lift and kiosk in a
## list, and the plan itself: click a shop or a spot to set a route, and the
## minimap (src/onfoot/foot_map.gd) walks you there, lifts included. The
## data comes from src/onfoot/area_map.gd (g.area_map).
##   preload("res://src/ui/area_map_ui.gd").build(ui, body)
## The drawing itself (src/ui/area_plan.gd) is shared with the minimap.

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const AM := preload("res://src/onfoot/area_map.gd")
const Plan := preload("res://src/ui/area_plan.gd")

static func build(ui, body: VBoxContainer):
	var g = ui.g
	var am = g.get("area_map")
	var info: Dictionary = am.current() if am != null else {}
	var w: float = clampf(ui.content_size().x - 30.0, 360.0, 1300.0)
	if info.is_empty():
		body.add_child(Kit.text(ui, "title", "NO AREA MAP HERE", Style.DIM))
		body.add_child(ui.wrap_lbl("The area map shows the floor plan of wherever you are on foot: a station's hangar and exchange floors, the ship sales hall, your base, your ship's decks, a city or an outpost on a planet, or a derelict as you explore it. You're flying: the Local and System tabs show where you are.", 8, Style.DIM, minf(w, 640.0)))
		body.add_child(ui.btn("Local map", func(): ui.open("local"), false, "", 8))
		return
	if am.view_venue != str(info.venue) or am.view_floor < 0 or am.view_floor >= (info.floors as Array).size():
		am.view_venue = str(info.venue)
		am.view_floor = int(info.fl)
	var fi: int = am.view_floor
	var f: Dictionary = info.floors[fi]
	var head := VBoxContainer.new()
	head.add_child(Kit.text(ui, "display", str(info.title).to_upper(), Color.WHITE))
	var here: Dictionary = info.floors[int(info.fl)]
	head.add_child(ui.lbl("%s  ·  you are on %s" % [str(info.get("sub", "")), str(here.label)] if (info.floors as Array).size() > 1 else str(info.get("sub", "")), 8, Style.GOLD))
	body.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	# floor tabs, top floor first (like a lift panel)
	var floors := VBoxContainer.new()
	floors.add_theme_constant_override("separation", 4)
	if (info.floors as Array).size() > 1:
		for i in range((info.floors as Array).size() - 1, -1, -1):
			var ii := i
			var fd: Dictionary = info.floors[i]
			var lab := str(fd.name) + ("  ·  YOU" if i == int(info.fl) else "")
			var b: Button = ui.btn(lab, func():
				am.view_floor = ii
				ui.refresh(), false, str(fd.get("sub", "")), 8)
			b.custom_minimum_size.x = 190
			if i == fi:
				b.add_theme_color_override("font_color", Style.NEON)
				b.add_theme_stylebox_override("normal", preload("res://src/ui/hud_kit.gd").neon_box(Style.NEON, false, 0.8, 6.0))
			floors.add_child(b)
		row.add_child(floors)
	# the plan
	var side_w := 300.0
	var avail := Vector2(w - side_w - (206.0 if floors.get_child_count() > 0 else 0.0), ui.content_size().y - 90.0)
	var rs: Vector2 = (f.rect as Rect2).size
	var k := minf(avail.x / rs.x, maxf(260.0, avail.y) / rs.y)
	var view := MapView.new(ui, fi)
	view.custom_minimum_size = rs * k
	row.add_child(view)
	# route and places
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = side_w
	side.add_theme_constant_override("separation", 4)
	row.add_child(side)
	side.add_child(Kit.text(ui, "heading", "Route", Style.CYAN))
	var rl: Label = ui.wrap_lbl("", 8, Style.TEXT, side_w)
	var route_text := func() -> String:
		var gd: Dictionary = am.guide(am.current())
		return str(gd.text) if not gd.is_empty() else "No route set. Pick a place below or click the map."
	rl.text = route_text.call()
	ui.add_live(rl, route_text)
	side.add_child(rl)
	side.add_child(ui.btn("Clear route", func():
		am.clear_dest()
		ui.refresh(), am.dest.is_empty(), "", 8))
	side.add_child(ui.spacer(4))
	side.add_child(Kit.text(ui, "heading", str(f.label), Style.CYAN))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(side_w, clampf(rs.y * k - 150.0, 160.0, 620.0))
	sc.add_child(list)
	side.add_child(sc)
	var pl: Array = am.places(info, fi)
	if pl.is_empty():
		list.add_child(ui.lbl("Nothing mapped here yet.", 8, Style.DIM))
	for p in pl:
		var pp: Dictionary = p
		var on: bool = not am.dest.is_empty() and str(am.dest.name) == str(pp.name) and str(am.dest.floor) == str(f.id)
		var b: Button = ui.btn(("▸ " if on else "") + str(pp.name), func():
			am.set_dest(am.current(), fi, pp.p, str(pp.name))
			ui.refresh(), false, str(pp.sub) if str(pp.sub) != "" else "Set a route here", 8)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", (pp.col as Color).lerp(Color.WHITE, 0.35))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(b)
	side.add_child(ui.wrap_lbl("Click a shop, room or spot on the plan to route there. The minimap points the way, lifts included." + (" Rooms appear as you explore." if info.get("fog", false) else ""), 8, Style.DIM, side_w))

## The plan at full size: rooms, lifts and kiosks, you, the route. Click
## to route; hover names what's under the pointer.
class MapView extends Control:
	var ui
	var g
	var fi := 0
	var t := 0.0
	var hover := {}

	func _init(owner_ui, floor_i: int):
		ui = owner_ui
		g = owner_ui.g
		fi = floor_i
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _process(dt: float):
		t += dt
		queue_redraw()

	func _xf(info: Dictionary) -> Array:
		var f: Dictionary = info.floors[fi]
		var r: Rect2 = f.rect
		var k := minf(size.x / r.size.x, size.y / r.size.y)
		var off := (size - r.size * k) * 0.5
		return [r, k, off]

	func _gui_input(e: InputEvent):
		var am = g.area_map
		var info: Dictionary = am.current()
		if info.is_empty() or fi >= (info.floors as Array).size():
			return
		if e is InputEventMouseMotion:
			hover = _pick(info, e.position)
			tooltip_text = str(hover.get("name", ""))
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var hit := _pick(info, e.position)
			if hit.is_empty():
				return
			am.set_dest(info, fi, hit.p, str(hit.name))
			accept_event()
			ui.refresh()

	## What's under a point of the view: a place, or the floor as a marker.
	func _pick(info: Dictionary, at: Vector2) -> Dictionary:
		var am = g.area_map
		var x := _xf(info)
		var r: Rect2 = x[0]
		var k: float = x[1]
		var wp: Vector2 = r.position + (at - x[2]) / k
		var best := {}
		var bd := 22.0 / k
		for p in am.places(info, fi):
			var d: float = (p.p as Vector2).distance_to(wp)
			if p.kind != "room" and d < bd:
				bd = d
				best = p
		if not best.is_empty():
			return best
		var f: Dictionary = info.floors[fi]
		for rm in f.rooms:
			if str(rm.name) != "" and (rm.r as Rect2).has_point(wp) and am.seen_at(info, f, wp):
				return {"name": str(rm.name), "p": rm.get("entry", (rm.r as Rect2).get_center())}
		var img: Image = f.img
		var q := ((wp - r.position) / float(f.cell)).floor()
		if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(int(q.x), int(q.y)).a > 0.5 and am.seen_at(info, f, wp):
			return {"name": "Marker", "p": wp}
		return {}

	func _draw():
		var am = g.area_map
		var info: Dictionary = am.current()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.06, 0.9))
		if info.is_empty() or fi >= (info.floors as Array).size():
			return
		var x := _xf(info)
		Plan.draw_plan(self, g, info, fi, x[0], Rect2(x[2], (x[0] as Rect2).size * x[1]), t, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.78, 0.92, 0.5), false, 1.0)
		if not hover.is_empty():
			var hp: Vector2 = x[2] + ((hover.p as Vector2) - (x[0] as Rect2).position) * x[1]
			draw_arc(hp, 9.0, 0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
