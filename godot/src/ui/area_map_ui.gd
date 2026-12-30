extends RefCounted
## Map > Area: where you are on foot, as a picture of the real place taken from
## above (map_photo.gd) on a board you zoom and drag (map_board.gd). Shops,
## lifts, docks and stops are pins; a list beside it finds them by kind. Pick
## one, or any spot of floor, and the way there is drawn round what stands in
## between, by tube or lift where it takes one. The floors of a station (its
## hangar and its deck) share one map. The data is onfoot/area_map.gd
## (g.area_map); a floor you aren't on, or a place that can't be photographed,
## shows its drawn plan.
##   preload("res://src/ui/area_map_ui.gd").build(ui, body)

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const Board := preload("res://src/ui/map_board.gd")
const Path := preload("res://src/onfoot/area_path.gd")
const T := 24.0
const SIDE := 292.0
const ROUTE := Color("#7fe9ff")

static func build(ui, body: VBoxContainer):
	var g = ui.g
	var am = g.get("area_map")
	var info: Dictionary = am.current() if am != null else {}
	if info.is_empty():
		var w: float = clampf(ui.content_size().x - 30.0, 360.0, 640.0)
		body.add_child(Kit.text(ui, "title", "NO AREA MAP HERE", Style.DIM))
		body.add_child(ui.wrap_lbl("The area map shows wherever you are on foot: a station's hangar and deck, the ship sales hall, your base, your ship, a city or an outpost on a planet, or a derelict as you explore it. You're flying: the Local and System tabs show where you are.", 8, Style.DIM, w))
		body.add_child(ui.btn("Local map", func(): ui.open("local"), false, "", 8))
		return
	if am.view_venue != str(info.venue) or am.view_floor < 0 or am.view_floor >= (info.floors as Array).size():
		am.view_venue = str(info.venue)
		am.view_floor = int(info.fl)
		am.view_group = ""
		am.view_at = {}
	var fi: int = am.view_floor
	var f: Dictionary = info.floors[fi]
	var cs: Vector2 = ui.content_size()
	var narrow := cs.x < 760.0
	# where you are, and the floors of it
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(Kit.text(ui, "title", str(info.title).to_upper(), Color.WHITE))
	var sub: Label = ui.lbl(str(info.get("sub", "")), 8, Style.DIM)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.clip_text = true
	head.add_child(sub)
	if (info.floors as Array).size() > 1:
		for i in range((info.floors as Array).size()):
			var ii := i
			var fd: Dictionary = info.floors[i]
			head.add_child(_tab(ui, str(fd.name) + ("  ·  YOU" if i == int(info.fl) else ""), i == fi, func():
				am.view_floor = ii
				am.view_group = ""
				am.view_at = {}, str(fd.get("sub", ""))))
	body.add_child(head)
	var pl: Array = am.places(info, fi)
	var row: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var high := maxf(280.0, cs.y - 50.0)
	var view := View.new(ui, fi, pl)
	view.custom_minimum_size = Vector2(cs.x - 12.0, high * 0.62) if narrow else Vector2(cs.x - SIDE - 26.0, high)
	row.add_child(view)
	row.add_child(_side(ui, am, info, fi, pl, view, SIDE if not narrow else cs.x - 12.0, high))

static func _tab(ui, text: String, on: bool, cb: Callable, tip := "") -> Button:
	var b: Button = ui.btn(text, cb, false, tip, 8)
	if on:
		b.add_theme_color_override("font_color", Style.INK)
		b.add_theme_color_override("font_hover_color", Style.INK)
		b.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, true))
		b.add_theme_stylebox_override("hover", Style.tab_line(Style.ACCENT, true))
	return b

static func _side(ui, am, info: Dictionary, fi: int, pl: Array, view, w: float, high: float) -> Control:
	var f: Dictionary = info.floors[fi]
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(w, 0)
	side.add_theme_constant_override("separation", 6)
	# the route: where to, how, and how far
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Kit.sheet(not am.dest.is_empty()))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	card.add_child(cv)
	var gd: Dictionary = am.guide(info)
	if gd.is_empty():
		cv.add_child(Kit.text(ui, "heading", "No route set", Style.CYAN))
		cv.add_child(ui.wrap_lbl("Pick a pin, a place below, or any spot on the floor.", 8, Style.DIM, w - 30.0))
	else:
		cv.add_child(Kit.text(ui, "heading", str(gd.name), ROUTE))
		var how: Label = ui.wrap_lbl("", 8, Style.TEXT, w - 30.0)
		var say := func() -> String:
			var now: Dictionary = am.current()
			var d: Dictionary = am.guide(now) if not now.is_empty() else {}
			if d.is_empty():
				return "You're there."
			if not d.has("walk"):
				return str(d.get("how", str(d.text).split("  ·  ", true, 1)[-1]))
			if str(d.how) == "":
				return str(d.walk)
			# the walk there, the ride, and what is left to walk after it
			var on: Array = am.ride_on(now)
			var then := "" if on.is_empty() else ", then %d m" % int(round(Path.length(on[1]) * am.WU_M))
			return "%s. On foot: %s%s." % [str(d.how), str(d.walk), then]
		how.text = say.call()
		ui.add_live(how, say)
		cv.add_child(how)
		cv.add_child(ui.btn("Clear route", func(): am.clear_dest(), false, "", 8))
	side.add_child(card)
	# kinds of places: lights them on the map and leaves only them in the list
	var groups: Array = []
	for p in pl:
		if not groups.has(p.group):
			groups.append(p.group)
	if groups.size() > 2:
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 4)
		fl.add_theme_constant_override("v_separation", 4)
		fl.add_child(_tab(ui, "All", am.view_group == "", func(): am.view_group = ""))
		for gn in groups:
			var name_ := str(gn)
			fl.add_child(_tab(ui, {"Arms and armour": "Arms", "Food and supplies": "Food", "Ship parts": "Ship", "Fleet and base": "Fleet", "Getting around": "Ways"}.get(name_, name_), am.view_group == name_,
				func(): am.view_group = "" if am.view_group == name_ else name_, name_))
		side.add_child(fl)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(w, maxf(150.0, high - card.get_combined_minimum_size().y - (88.0 if groups.size() > 2 else 10.0) - 8.0))
	sc.add_child(list)
	side.add_child(sc)
	if pl.is_empty():
		list.add_child(ui.lbl("Nothing mapped here yet.", 8, Style.DIM))
	for gn in groups:
		if am.view_group != "" and am.view_group != gn:
			continue
		list.add_child(Kit.text(ui, "label", str(gn), Style.DIM))
		for p in pl:
			if p.group == gn:
				list.add_child(_place(ui, am, f, fi, p, view, w - 14.0))
	return side

static func _place(ui, am, f: Dictionary, fi: int, p: Dictionary, view, w: float) -> Button:
	var on: bool = not am.dest.is_empty() and str(am.dest.name) == str(p.name) and str(am.dest.floor) == str(f.id)
	var b: Button = ui.btn(str(p.name), func(): am.set_dest(am.current(), fi, p.p, str(p.name)), false, str(p.sub), 8)
	b.icon = Style.icon(str(p.icon), p.col, 2)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(w, 32)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_color_override("font_color", ROUTE if on else (p.col as Color).lerp(Color.WHITE, 0.6))
	b.mouse_entered.connect(func(): view.point(p))
	b.mouse_exited.connect(func(): view.point({}))
	return b

## The board with this floor on it.
class View extends Board:
	const TUBE := Color("#ff6a5c")
	const STAIR := Color("#f3e2b0")
	var am
	var fi := 0
	var info := {}
	var names: Array = []
	var at_name := ""
	var back := {}                # a place in the list -> its pin
	var hill = null               # a planet site: the picture stands on its terraces
	var vt := 0.0

	func _init(owner_ui, floor_i: int, places: Array):
		super(owner_ui)
		am = g.area_map
		fi = floor_i
		info = am.current()
		var f: Dictionary = info.floors[fi]
		var ph = am.photo(info, fi)
		span((f.rect as Rect2).grow(T * 1.5), ph.sy if ph != null else 1.0)
		k_max = 1.6
		if f.has("ground") and ph != null:
			hill = ph.n
			vt = ph.vt
		_init_fog()
		name_k = 0.42
		under = _under
		over = _over
		on_pick = _pick
		dim = func(pin): return am.view_group != "" and pin.group != am.view_group
		for p in places:
			if p.kind == "room" and p.id == "" and (f.get("areas", []) as Array).is_empty() and ph != null:
				names.append(p)             # a landmark or a room: its name on the ground, no pin
				continue
			var pin := {"p": p.p, "name": p.name, "sub": p.sub, "icon": p.icon, "col": p.col, "group": p.group, "z": rise(p.p) * sy, "big": p.kind in ["exit", "objective", "ship"],
				"pri": {"objective": 9.0, "box": 8.5, "exit": 8.0, "ship": 8.0, "lift": 5.0, "tram": 4.5, "train": 5.0, "door": 4.0}.get(str(p.kind), 3.0 if p.id != "" else 2.0), "kind": p.kind}
			for rm in f.rooms:
				if rm.has("id") and str(rm.id) == str(p.id) and str(rm.id) != "":
					pin.p = (rm.r as Rect2).get_center()      # a shop's pin stands in it, its route ends at the door
					pin.z = rise(pin.p) * sy
					pin["to"] = p.p
			pins.append(pin)
			back[p.name] = pin

		_jobs(f)

	## How far up the picture a point on the ground stands, for its terrace.
	func rise(p: Vector2) -> float:
		return hill.ground_lift(p) * vt if hill != null and is_instance_valid(hill) else 0.0

	## A walk laid on that ground: it climbs where the stairs do.
	func laid(pts: PackedVector2Array) -> PackedVector2Array:
		if hill == null or pts.size() < 2:
			return pts
		var out := PackedVector2Array()
		for i in range(pts.size() - 1):
			var n := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / T))
			for j in range(n):
				var p := pts[i].lerp(pts[i + 1], float(j) / n)
				out.append(p - Vector2(0, rise(p)))
		out.append(pts[-1] - Vector2(0, rise(pts[-1])))
		return out

	## Stairs: their steps, lighter toward the top, and an arrow up them.
	func _stairs(ci: CanvasItem, f: Dictionary, on: Array):
		var see := seen().grow(120.0)
		for st in f.get("stairs", []):
			var r: Rect2 = st.r
			var used: bool = on.has(st)
			if not see.intersects(r) or not am.seen_at(info, f, r.get_center()) or k * minf(r.size.x, r.size.y) < (3.0 if used else 6.0):
				continue
			var up: Vector2 = st.up
			var side := up.orthogonal().abs()
			var half := r.size * 0.5
			var col: Color = ROUTE if used else STAIR
			var c := r.get_center()
			var foot := c - up * half
			var wide := side * half * 0.86
			var steps := 4
			for i in range(steps):
				var q := foot + up * half * 2.0 * ((i + 0.5) / steps)
				var z := Vector2(0, rise(q))
				ci.draw_line(px(q - wide - z), px(q + wide - z), Color(0.01, 0.03, 0.05, 0.6), 4.0, true)
				ci.draw_line(px(q - wide - z), px(q + wide - z), Color(col, 0.45 + 0.5 * i / (steps - 1.0)), 2.0, true)
			var m := px(c - Vector2(0, rise(c)))
			var d := Vector2(up.x, up.y * sy).normalized() * clampf(k * 14.0, 4.0, 9.0)
			var e := d.orthogonal()
			ci.draw_colored_polygon(PackedVector2Array([m + d * 1.3, m - d * 0.8 + e * 1.1, m - d * 0.8 - e * 1.1]), Color(0.01, 0.03, 0.05, 0.75))
			ci.draw_colored_polygon(PackedVector2Array([m + d, m - d * 0.6 + e * 0.8, m - d * 0.6 - e * 0.8]), Color.WHITE if used else col)

	## Jobs that want you in a room of this station (src/ui/mission_marks.gd).
	func _jobs(f: Dictionary):
		if g.get("marks") == null or not str(info.venue).begins_with("station:"):
			return
		for m in g.marks.station_marks(g.db.system_of(int(str(info.venue).substr(8)))):
			for rm in f.rooms:
				if str(rm.get("id", "")) == str(m.zone):
					var c := (rm.r as Rect2).get_center()
					pins.append({"p": Vector2(c.x, (rm.r as Rect2).position.y), "to": rm.get("entry", c), "name": str(m.title), "sub": str(m.label), "icon": "alert", "col": g.marks.MISSION if m.tracked else m.col,
						"group": "Jobs", "pri": 12.0 if m.tracked else 7.0, "big": bool(m.tracked), "kind": "job"})

	func point(p: Dictionary):
		mark = back.get(p.get("name", ""))
		at_name = str(p.get("name", ""))

	func _process(dt: float):
		var now: Dictionary = am.current()
		if not now.is_empty() and str(now.venue) == am.view_venue and fi < (now.floors as Array).size():
			info = now
		var first := _fit and size.x > 2.0
		super(dt)
		if first and not _fit:
			var v: Dictionary = am.view_at
			if v.get("fi", -1) == fi:
				look(v.at, v.k, true)
			elif fi == int(info.fl) and whole() < 0.16:
				look(info.player, whole() * 1.7, true)      # a big place: open near you
		elif not _fit:
			am.view_at = {"fi": fi, "at": to_at, "k": to_k}

	func _pick(pin: Dictionary, p: Vector2):
		var f: Dictionary = info.floors[fi]
		if not pin.is_empty():
			am.set_dest(info, fi, pin.get("to", pin.p), str(pin.name))
		else:
			p.y += rise(p)               # the ground you see there, on its terrace
			for rm in f.rooms:
				if str(rm.get("id", "")) != "" and (rm.r as Rect2).has_point(p):
					am.set_dest(info, fi, rm.get("entry", p), str(rm.name))
					ui.refresh()
					return
			var img: Image = f.img
			var q := ((p - (f.rect as Rect2).position) / float(f.cell)).floor()
			if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height() or img.get_pixel(int(q.x), int(q.y)).a < 0.5 or not am.seen_at(info, f, p):
				return
			am.set_dest(info, fi, p, "Marker")
		ui.refresh()

	func _init_fog():
		if info.get("fog", false):
			_ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _under(ci: CanvasItem, _b):
		var f: Dictionary = info.floors[fi]
		var fr: Rect2 = f.rect
		var box := Rect2(px(fr.position), fr.size * Vector2(k, k * sy))
		var ph = am.photo(info, fi)
		var there: float = ph.done() if ph != null else 0.0
		if there < 1.0:
			ci.draw_texture_rect(f.get("tex_fog", f.tex) if info.get("fog", false) else f.tex, box, false, Color(1, 1, 1, 1.0 if ph == null else 0.6))
		if ph != null:
			ph.draw(ci, self, Color(1.25, 1.27, 1.3))
			if info.get("fog", false) and f.has("tex_dark"):
				ci.draw_texture_rect(f.tex_dark, box, false)
				for r in [Rect2(0, 0, size.x, box.position.y), Rect2(0, box.end.y, size.x, size.y - box.end.y), Rect2(0, 0, box.position.x, size.y), Rect2(box.end.x, 0, size.x - box.end.x, size.y)]:
					if r.size.x > 0.0 and r.size.y > 0.0:
						ci.draw_rect(r, am.DARK)

	func _over(ci: CanvasItem, b):
		var f: Dictionary = info.floors[fi]
		var line: PackedVector2Array = f.get("line", PackedVector2Array())
		if line.size() > 2:
			var q := PackedVector2Array()
			for p in line:
				q.append(px(p))
			ci.draw_polyline(q, Color(0.02, 0.03, 0.05, 0.8), 8.0, true)
			ci.draw_polyline(q, TUBE, 4.0, true)
		for l in f.get("lines", []):            # trams and the mag-train
			var q := PackedVector2Array()
			for p in l.pts:
				q.append(px(p - Vector2(0, rise(p))))
			ci.draw_polyline(q, Color(0.02, 0.03, 0.05, 0.8), 7.0, true)
			ci.draw_polyline(q, TUBE, 3.0, true)
		# rooms: a shop lights its floor when you point at it or pick its kind
		for rm in f.rooms:
			if not am.seen_at(info, f, (rm.r as Rect2).get_center()):
				continue
			var rr := Rect2(px((rm.r as Rect2).position), (rm.r as Rect2).size * Vector2(k, k * sy))
			if not rr.intersects(Rect2(Vector2.ZERO, size)):
				continue
			var shop: bool = str(rm.get("id", "")) != ""
			var lit: bool = shop and am.view_group != "" and str(rm.get("group", "")) == am.view_group
			for pin in [hot, mark]:
				lit = lit or (pin != null and str(pin.name) == str(rm.name))
			if lit:
				ci.draw_rect(rr, Color(rm.col, 0.28 + 0.08 * sin(t * 4.0)))
				ci.draw_rect(rr, rm.col, false, 2.0)
			elif shop or f.get("photo_rooms", false):
				ci.draw_rect(rr, Color(rm.col, 0.55), false, 1.0)
			elif str(rm.name) != "" and not rm.get("minor", false):
				ci.draw_rect(rr, Color(rm.col, 0.35), false, 1.0)
		var wrote: Array = []
		for p in names:
			var c := px(p.p)
			var wide: float = str(p.name).length() * ui.fs(8) * 0.72
			var tag := Rect2(c - Vector2(wide * 0.5, 16.0), Vector2(wide, 22.0))
			if wrote.any(func(r): return (r as Rect2).intersects(tag)):
				continue                      # crowded: it comes when you are closer
			wrote.append(tag)
			var on: bool = mark == null and str(at_name) == str(p.name) or str(am.dest.get("name", "")) == str(p.name)
			caption(ci, p.p, str(p.name), Color(1, 1, 1, 1.0 if on else 0.8), 0.9 if k < name_k else 1.15)
		var gd: Dictionary = am.guide(info) if int(info.fl) == fi else {}
		var way: PackedVector2Array = am.way(info, gd) if not gd.is_empty() else PackedVector2Array()
		var on: Array = am.ride_on(info) if not gd.is_empty() else []
		var over_: Array = []
		if not info.get("fog", false):
			for leg in [way, on[1] if not on.is_empty() else way]:
				over_.append_array(_over_stairs(f, leg))
		_stairs(ci, f, over_)
		if int(info.fl) != fi:
			return
		if not gd.is_empty():
			b.run(ci, laid(way), ROUTE, 3.5)
			if not on.is_empty():
				b.run(ci, laid(on[0]), Color("#ffd0c8"), 4.0)
				b.run(ci, laid(on[1]), ROUTE, 3.5)
			if int(gd.floor) == fi and not am.dest.is_empty():
				var e := px(am.dest.p, rise(am.dest.p) * sy)
				var beat := fmod(t * 0.9, 1.0)
				ci.draw_circle(e, 5.0, ROUTE, true, -1.0, true)
				ci.draw_arc(e, 6.0 + beat * 12.0, 0, TAU, 32, Color(ROUTE, 1.0 - beat), 2.0, true)
		b.you(ci, info.player - Vector2(0, rise(info.player)), float(info.face))

	var _crossed := {}            # the ends of a walk -> the stairs on it

	func _over_stairs(f: Dictionary, pts: PackedVector2Array) -> Array:
		if pts.size() < 2 or (f.get("stairs", []) as Array).is_empty():
			return []
		var key := hash(pts.slice(1))
		if not _crossed.has(key):
			if _crossed.size() > 3:
				_crossed.clear()
			_crossed[key] = Path.stairs(f, pts)
		return _crossed[key]
