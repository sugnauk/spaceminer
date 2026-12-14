extends RefCounted
## Draws an area map floor (src/onfoot/area_map.gd) into any CanvasItem:
## the plan image, rooms, lifts and kiosks, the route and you. Shared by the
## Wristlink's Map > Area page and the on-foot minimap.

const Style := preload("res://src/ui/ui_style.gd")
const AM := preload("res://src/onfoot/area_map.gd")

## Draw one floor's plan: the world rectangle `view` of floor fi into the
## control rectangle `dst` (same aspect). big: the full map (all labels).
## Labels never overlap (the first come, rooms before lifts and kiosks,
## win) and nothing is drawn outside `dst`.
static func draw_plan(ci: CanvasItem, g, info: Dictionary, fi: int, view: Rect2, dst: Rect2, t: float, big: bool):
	var am = g.area_map
	var f: Dictionary = info.floors[fi]
	var fr: Rect2 = f.rect
	var k: float = dst.size.x / view.size.x
	var to := func(p: Vector2) -> Vector2: return dst.position + (p - view.position) * k
	# the plan image (clipped to the view)
	var inter := view.intersection(fr)
	if inter.size.x > 0.0 and inter.size.y > 0.0:
		var tex: Texture2D = f.get("tex_fog", f.tex) if info.get("fog", false) else f.tex
		var cell: float = f.cell
		var src := Rect2((inter.position - fr.position) / cell, inter.size / cell)
		ci.draw_texture_rect_region(tex, Rect2(to.call(inter.position), inter.size * k), src)
	var font: Font = g.ui.ui_bold if g.ui != null else ThemeDB.fallback_font
	var fsz: int = g.ui.fs(8) - (0 if big else 3) if g.ui != null else 12
	var placed: Array = []
	# rooms: tinted, keylined, named
	for rm in f.rooms:
		var rr: Rect2 = rm.r
		if not rr.intersects(view) or not am.seen_at(info, f, rr.get_center()):
			continue
		var minor: bool = rm.get("minor", false)
		var col: Color = rm.col
		var box := Rect2(to.call(rr.position), rr.size * k).intersection(dst)
		if box.size.x <= 0.0 or box.size.y <= 0.0:
			continue
		ci.draw_rect(box, Color(col, 0.16 if not minor else 0.07))
		ci.draw_rect(box, Color(col, 0.75 if not minor else 0.35), false, 1.5 if big else 1.0)
		var nm := str(rm.name)
		if nm != "" and (big or not minor):
			var c: Vector2 = Rect2(to.call(rr.position), rr.size * k).get_center()
			_label(ci, font, fsz, nm, c, col.lerp(Color.WHITE, 0.45), dst, placed, 0)
	# jobs that want you in a room of this station (src/ui/mission_marks.gd):
	# the tracked one in the mission colour, pulsing; the rest in their own
	var mk = g.get("marks")
	if mk != null and str(info.venue).begins_with("station:"):
		var wi := int(str(info.venue).substr(8))
		for m in mk.station_marks(g.db.system_of(wi)):
			for rm in f.rooms:
				if str(rm.get("id", "")) == str(m.zone) and (rm.r as Rect2).intersects(view):
					var mp: Vector2 = to.call(Vector2((rm.r as Rect2).get_center().x, (rm.r as Rect2).position.y))
					if dst.grow(-6.0).has_point(mp):
						var tr: bool = m.tracked
						var r0 := (7.0 + 2.0 * sin(t * 5.0)) if tr else 5.0
						mk.diamond(ci, mp, r0, mk.MISSION if tr else m.col, true)
	# points of interest: every icon first (and kept clear), then their labels
	var tags: Array = []
	var icons: Array = []
	for poi in f.pois:
		var pp: Vector2 = poi.p
		var c: Vector2 = to.call(pp)
		if not dst.grow(-3.0).has_point(c) or not am.seen_at(info, f, pp):
			continue
		var minor: bool = poi.get("minor", false)
		if minor and not big:
			continue
		var col: Color = AM.POI_COL.get(str(poi.kind), Color.WHITE)
		var r := 6.5 if big else 4.5
		if minor:
			r = 4.0
		_icon(ci, c, r, str(poi.kind), col)
		icons.append(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))
		if poi.has("tag"):
			tags.append([str(poi.tag), c + Vector2(0, r + fsz * 0.75), col, 0, fsz - (2 if big else 1)])
		elif big and not minor:
			tags.append([str(poi.name), c + Vector2(r + 4, 0), col, 1, fsz - 2])
	placed.append_array(icons)
	for tg in tags:
		var lc: Color = (tg[2] as Color).lerp(Color.WHITE, 0.3)
		if not _label(ci, font, int(tg[4]), str(tg[0]), tg[1], lc, dst, placed, int(tg[3])) and int(tg[3]) == 1:
			# crowded: try above, then below the icon
			var ic: Vector2 = (tg[1] as Vector2) - Vector2(10.5, 0)
			if not _label(ci, font, int(tg[4]), str(tg[0]), ic - Vector2(0, fsz + 2.0), lc, dst, placed, 0):
				_label(ci, font, int(tg[4]), str(tg[0]), ic + Vector2(0, fsz + 2.0), lc, dst, placed, 0)
	# the route
	var gd: Dictionary = am.guide(info)
	if not gd.is_empty():
		var dfl: int = int(gd.floor)
		if dfl == fi and am.dest.has("p"):
			var dp: Vector2 = to.call(am.dest.p)
			if dst.has_point(dp):
				var pulse := 0.5 + 0.5 * sin(t * 5.0)
				ci.draw_circle(dp, 7.0 + pulse * 5.0, Color(1.0, 0.77, 0.34, 0.18))
				_diamond(ci, dp, 6.0, Style.GOLD)
		if int(info.fl) == fi:
			var a: Vector2 = to.call(info.player)
			var b: Vector2 = _clip_to(a, to.call(gd.p), dst.grow(-4.0))
			_dashes(ci, a, b, Color(1.0, 0.77, 0.34, 0.85), t)
	# you
	if int(info.fl) == fi:
		var me: Vector2 = to.call(info.player)
		var fw := Vector2.from_angle(float(info.face))
		var sd := fw.orthogonal()
		var s := 8.0 if big else 7.0
		ci.draw_circle(me, s + 4.0, Color(0.34, 0.85, 1.0, 0.18))
		ci.draw_colored_polygon(PackedVector2Array([me + fw * s, me - fw * s * 0.6 + sd * s * 0.7, me - fw * s * 0.25, me - fw * s * 0.6 - sd * s * 0.7]), Color.WHITE)

static func _icon(ci: CanvasItem, c: Vector2, r: float, kind: String, col: Color):
	ci.draw_circle(c, r + 2.0, Color(0, 0, 0, 0.55))
	match kind:
		"lift":
			ci.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), col.darkened(0.55))
			ci.draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), col, false, 1.5)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.75), c + Vector2(r * 0.5, -r * 0.1), c + Vector2(-r * 0.5, -r * 0.1)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.75), c + Vector2(r * 0.5, r * 0.1), c + Vector2(-r * 0.5, r * 0.1)]), col)
		"exit", "ship", "seat":
			ci.draw_circle(c, r, col.darkened(0.5))
			ci.draw_arc(c, r, 0, TAU, 16, col, 1.5)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.6, 0), c + Vector2(-r * 0.4, -r * 0.55), c + Vector2(-r * 0.4, r * 0.55)]), col)
		"objective":
			_diamond(ci, c, r + 1.0, col)
			ci.draw_circle(c, r * 0.35, Color.WHITE)
		"stairs":
			for i in range(3):
				ci.draw_line(c + Vector2(-r, -r * 0.6 + i * r * 0.6), c + Vector2(r, -r * 0.6 + i * r * 0.6), col, 1.5)
		_:
			ci.draw_circle(c, r, col.darkened(0.5))
			ci.draw_arc(c, r, 0, TAU, 16, col, 1.5)
			ci.draw_circle(c, r * 0.35, col)

static func _diamond(ci: CanvasItem, c: Vector2, r: float, col: Color):
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color.WHITE, 1.0)

static func _dashes(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, t: float):
	var d := a.distance_to(b)
	if d < 4.0:
		return
	var dir := (b - a) / d
	var s := fmod(t * 18.0, 12.0)
	while s < d:
		ci.draw_line(a + dir * s, a + dir * minf(d, s + 6.0), col, 2.0)
		s += 12.0

## A label that keeps clear of the ones already placed. align 0: centred
## on at; 1: starting at at.
static func _label(ci: CanvasItem, font: Font, fsz: int, text: String, at: Vector2, col: Color, clip: Rect2, placed: Array, align: int) -> bool:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
	var x := at.x - sz.x * 0.5 if align == 0 else at.x
	var r := Rect2(x - 2.0, at.y - fsz * 0.65, sz.x + 4.0, fsz * 1.2)
	if not clip.encloses(r):
		return false
	for q in placed:
		if (q as Rect2).intersects(r):
			return false
	placed.append(r)
	var base := Vector2(x, at.y + fsz * 0.35)
	ci.draw_string(font, base + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0, 0, 0, 0.75))
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col)
	return true

## Shorten the segment a-b (a inside) so it ends on the edge of r.
static func _clip_to(a: Vector2, b: Vector2, r: Rect2) -> Vector2:
	if r.has_point(b):
		return b
	var d := b - a
	var tmax := 1.0
	if d.x > 0.0:
		tmax = minf(tmax, (r.end.x - a.x) / d.x)
	elif d.x < 0.0:
		tmax = minf(tmax, (r.position.x - a.x) / d.x)
	if d.y > 0.0:
		tmax = minf(tmax, (r.end.y - a.y) / d.y)
	elif d.y < 0.0:
		tmax = minf(tmax, (r.position.y - a.y) / d.y)
	return a + d * maxf(0.0, tmax)
