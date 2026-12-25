extends RefCounted
## Visor HUD pieces drawn round the ship and the target (v0.28, issue #98).
## "Neon for light": thin cyan lines, no plates. Both controls are moved to
## their screen point every frame (a cheap position change) but only redraw
## at the HUD's 10 Hz text rate, or while a lock ring fills.

const Style := preload("res://src/ui/ui_style.gd")

## Two thin arc gauges round the ship: shield (outer) and hull (inner) on the
## left, energy (outer) and heat (inner) on the right; the ship's abilities
## (keys 1-4, abilities.gd) under the ship, speed and flight assist above.
class Gauges extends Control:
	const R := 82.0           # inner arc radius at the default zoom
	const SPAN := 0.62        # half-angle of each arc (radians)
	var font: Font
	var fsize := 12
	var radius := R
	var v := {"shield": 0.0, "hull": 1.0, "energy": 1.0, "heat": 0.0}
	var t := {"shield": "", "hull": "", "energy": "", "heat": ""}
	var warn := {"shield": false, "hull": false, "energy": false, "heat": false}
	var tiles := true         # off on touch: the abilities are buttons there
	var abil: Array = []      # abilities.gd hud_slots()
	var ult := {}             # ultimates.gd hud(): the war charge
	var combo := {}           # abilities.gd hud_combo(): {n, max, t, pop}
	var speed := ""
	var mode := ""

	func _init(f: Font):
		font = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ZERO

	func _arc(a0: float, a1: float, r: float, frac: float, col: Color, w: float, left: bool):
		# dim track, then the lit part growing from the bottom end upward
		draw_arc(Vector2.ZERO, r, a0, a1, 24, Color(col.r, col.g, col.b, 0.16), w)
		var f := clampf(frac, 0.0, 1.0)
		if f <= 0.001:
			return
		var lo: float = a1 if left else a0
		var hi: float = lerpf(a1, a0, f) if left else lerpf(a0, a1, f)
		draw_arc(Vector2.ZERO, r, minf(lo, hi), maxf(lo, hi), maxi(4, int(24.0 * f)), Color(col.r, col.g, col.b, 0.22), w + 4.0)
		draw_arc(Vector2.ZERO, r, minf(lo, hi), maxf(lo, hi), maxi(4, int(24.0 * f)), col, w)

	func _draw():
		var r := radius
		var cy := Style.CYAN
		var hot := Color("#ff5468")
		# left: shield outer, hull inner (angles round PI)
		_arc(PI - SPAN, PI + SPAN, r + 9.0, v.shield, Style.BAD if warn.shield else cy, 3.0, true)
		_arc(PI - SPAN, PI + SPAN, r, v.hull, Style.BAD if warn.hull else Color("#ff8a96"), 3.0, true)
		# right: energy outer, heat inner (angles round 0)
		_arc(-SPAN, SPAN, r + 9.0, v.energy, Style.BAD if warn.energy else cy, 3.0, false)
		_arc(-SPAN, SPAN, r, v.heat, Style.BAD if warn.heat else hot, 3.0, false)
		# end ticks, so an empty arc still reads as a gauge
		for a in [PI - SPAN, PI + SPAN, -SPAN, SPAN]:
			var d := Vector2.from_angle(a)
			draw_line(d * (r - 4.0), d * (r + 13.0), Color(Style.STEEL_LIGHT, 0.8), 1.0)
		var lx := (r + 18.0) * cos(SPAN)
		var ly := (r + 18.0) * sin(SPAN)
		_text(Vector2(-lx - 70.0, -ly), t.shield, Style.BAD if warn.shield else cy, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(Vector2(-lx - 70.0, ly + 12.0), t.hull, Style.BAD if warn.hull else Color("#ff8a96"), HORIZONTAL_ALIGNMENT_RIGHT)
		_text(Vector2(lx, -ly), t.energy, Style.BAD if warn.energy else cy, HORIZONTAL_ALIGNMENT_LEFT)
		_text(Vector2(lx, ly + 12.0), t.heat, Style.BAD if warn.heat else hot, HORIZONTAL_ALIGNMENT_LEFT)
		# speed and assist above
		if speed != "":
			draw_string_outline(font, Vector2(-60.0, -r - 30.0), speed, HORIZONTAL_ALIGNMENT_CENTER, 120.0, fsize + 4, 4, Color(0, 0, 0, 0.7))
			draw_string(font, Vector2(-60.0, -r - 30.0), speed, HORIZONTAL_ALIGNMENT_CENTER, 120.0, fsize + 4, Style.CYAN)
			draw_string(font, Vector2(-60.0, -r - 16.0), mode, HORIZONTAL_ALIGNMENT_CENTER, 120.0, fsize - 2, Style.DIM)
		# ship abilities under the ship: a tile per key with a cooldown sweep
		var bw := 34.0
		if not tiles:
			bw = 0.0
		var gap := 8.0
		var x0 := -(abil.size() * bw + (abil.size() - 1) * gap) * 0.5
		for i in range(abil.size() if tiles else 0):
			var a: Dictionary = abil[i]
			var rc := Rect2(x0 + i * (bw + gap), r + 14.0, bw, bw)
			var col: Color = a.col
			if not a.built:
				col = Color(Style.STEEL, 0.8)
			elif a.low and float(a.cd) <= 0.0:
				col = col.lerp(Color(Style.STEEL, 1.0), 0.6)
			var pulse := float(a.pulse)
			if pulse > 0.0:
				draw_rect(rc.grow(3.0 + 5.0 * (1.0 - pulse)), Color(col, 0.5 * pulse), false, 2.0)
			draw_rect(rc, Color(0.02, 0.04, 0.07, 0.72))
			draw_rect(Rect2(rc.position, Vector2(bw, bw * 0.4)), Color(col, 0.16))
			if float(a.cd) > 0.0:
				draw_rect(Rect2(rc.position, Vector2(bw, bw * float(a.cd))), Color(0, 0, 0, 0.55))
			var bc := col if float(a.cd) <= 0.0 else Color(col, 0.45)
			if a.charging:
				bc = Color.WHITE.lerp(col, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03))
			draw_rect(rc, bc, false, 2.0 if float(a.cd) <= 0.0 else 1.0)
			var label: String = str(a.short) if float(a.cd) <= 0.0 else str(a.secs)
			draw_string_outline(font, rc.position + Vector2(0, bw * 0.62), label, HORIZONTAL_ALIGNMENT_CENTER, bw, fsize - 1, 3, Color(0, 0, 0, 0.8))
			draw_string(font, rc.position + Vector2(0, bw * 0.62), label, HORIZONTAL_ALIGNMENT_CENTER, bw, fsize - 1, col.lightened(0.3) if float(a.cd) <= 0.0 else Style.DIM)
			draw_string(font, rc.position + Vector2(0, bw + 12.0), str(a.key), HORIZONTAL_ALIGNMENT_CENTER, bw, fsize - 3, Style.DIM)
		if not ult.is_empty() and (float(ult.frac) > 0.0 or ult.on):
			_ult(r + 14.0 + bw + 32.0)
		# the combo meter: a pip per link in the chain, draining as the chain runs out
		if not abil.is_empty() and int(combo.get("n", 0)) > 0:
			var mx := int(combo.get("max", 5))
			var pw := 10.0
			var cx := -(mx * pw + (mx - 1) * 3.0) * 0.5
			var cyy := r + 14.0 + bw + 18.0
			var ccol := Color("#7fe6ff")
			var pop := float(combo.get("pop", 0.0))
			for i in range(mx):
				var on := i < int(combo.n)
				var pr := Rect2(cx + i * (pw + 3.0), cyy, pw, 5.0)
				if on and i == int(combo.n) - 1 and pop > 0.0:
					draw_rect(pr.grow(2.0 * pop), Color(ccol, 0.5 * pop))
				draw_rect(pr, ccol if on else Color(Style.STEEL, 0.5))
			var tw := (mx * pw + (mx - 1) * 3.0) * clampf(float(combo.get("t", 0.0)), 0.0, 1.0)
			draw_rect(Rect2(cx, cyy + 7.0, tw, 1.5), Color(ccol, 0.7))
			draw_string(font, Vector2(cx - 60.0, cyy + 6.0), "COMBO", HORIZONTAL_ALIGNMENT_RIGHT, 56.0, fsize - 3, ccol)

	## The war charge: a bar that fills with kills and pulses gold, with its
	## key, once the ultimate is ready.
	func _ult(y: float):
		var w := 150.0
		var rc := Rect2(-w * 0.5, y, w, 7.0)
		var col: Color = ult.col
		var gold := Color("#ffe14d")
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		draw_rect(rc.grow(2.0), Color(0.02, 0.04, 0.07, 0.72))
		var full: bool = ult.full
		var f := float(ult.left) if float(ult.left) > 0.0 else float(ult.frac)
		var c := gold if full else (col if ult.on else Color(gold, 0.75))
		draw_rect(Rect2(rc.position, Vector2(w * clampf(f, 0.0, 1.0), rc.size.y)), c)
		for i in range(1, 4):
			draw_line(Vector2(rc.position.x + w * i / 4.0, y), Vector2(rc.position.x + w * i / 4.0, y + 7.0), Color(0, 0, 0, 0.5), 1.0)
		if full:
			draw_rect(rc.grow(3.0 + 2.0 * beat), Color(gold, 0.35 + 0.5 * beat), false, 2.0)
		if float(ult.pulse) > 0.0:
			draw_rect(rc.grow(4.0 + 26.0 * (1.0 - float(ult.pulse))), Color(gold, float(ult.pulse)), false, 2.0)
		var txt := "[%s]  %s" % [ult.key, ult.name] if full else (str(ult.name) if ult.on else "WAR CHARGE  %d%%" % int(float(ult.frac) * 100.0))
		var tc := gold.lerp(Color.WHITE, beat * 0.6) if full else (col if ult.on else Style.DIM)
		var fs := fsize if full else fsize - 3
		draw_string_outline(font, Vector2(-130.0, y + 11.0 + fs), txt, HORIZONTAL_ALIGNMENT_CENTER, 260.0, fs, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(-130.0, y + 11.0 + fs), txt, HORIZONTAL_ALIGNMENT_CENTER, 260.0, fs, tc)

	func _text(p: Vector2, s: String, col: Color, al: int):
		if s != "":
			draw_string_outline(font, p, s, al, 70.0, fsize, 4, Color(0, 0, 0, 0.7))
			draw_string(font, p, s, al, 70.0, fsize, col)

## A fleet battle's front bar, top centre (g.battle.front()): both sides'
## strength draining towards the middle, their ships in the air and waves to
## come, the phase, your kills and pay.
class FrontBar extends Control:
	const W := 250.0          # one side's bar
	const MID := 84.0
	var font: Font
	var fsize := 12
	var d := {}

	func _init(f: Font):
		font = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ZERO

	func _draw():
		if d.is_empty():
			return
		for i in range(2):
			var s: Dictionary = d.sides[i]
			var sg := -1.0 if i == 0 else 1.0
			var x0 := sg * MID
			var rc := Rect2(minf(x0, x0 + sg * W), 0.0, W, 12.0)
			draw_rect(rc.grow(3.0), Color(0.02, 0.04, 0.07, 0.72))
			draw_rect(rc, Color(s.col, 0.18))
			var fw := W * float(s.frac)
			draw_rect(Rect2(x0 if i == 1 else x0 - fw, 0.0, fw, 12.0), Color(s.col, 0.9))
			draw_rect(Rect2(x0 if i == 1 else x0 - fw, 0.0, fw, 4.0), Color(1, 1, 1, 0.22))
			for k in range(1, 4):
				var x := x0 + sg * W * k / 4.0
				draw_line(Vector2(x, 0), Vector2(x, 12), Color(0, 0, 0, 0.45), 1.0)
			var al := HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
			_t(Vector2(rc.position.x, -9.0), s.name, W, fsize + 3, (s.col as Color).lightened(0.25), al)
			_t(Vector2(rc.position.x, 30.0), "%d ships  ·  %s" % [int(s.ships), "last wave" if int(s.waves) <= 0 else "%d wave%s to come" % [int(s.waves), "" if int(s.waves) == 1 else "s"]], W, fsize, Style.DIM, al)
		_t(Vector2(-MID, 11.0), "VS", MID * 2.0, fsize + 4, Style.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
		_t(Vector2(-160.0, 49.0), str(d.phase), 320.0, fsize + 1, Color("#f6e3a6"), HORIZONTAL_ALIGNMENT_CENTER)
		_t(Vector2(-160.0, 66.0), ("%d kill%s  ·  %d assist%s  ·  %s CR banked" % [int(d.kills), "" if int(d.kills) == 1 else "s", int(d.assists), "" if int(d.assists) == 1 else "s", str(d.cr)]) if d.joined else "Fly close to a fleet and hail it to pick a side", 320.0, fsize, Style.CYAN, HORIZONTAL_ALIGNMENT_CENTER)

		if d.joined:
			var b := int(d.bonus)
			_t(Vector2(-160.0, 82.0), str(d.pod) if str(d.pod) != "" else "SAFE LINE: REPAIRING" if d.safe else "IN COVER: HALF DAMAGE, NO MISSILE LOCKS" if d.get("cover", false) else ("Victory bonus %d%%" % b if b > 0 else "No victory bonus: you were shot down"), 320.0, fsize - 1, Color("#8fd8ff") if str(d.pod) != "" else Color("#6fe0a0") if d.safe else Style.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		# the objective (battle_goals.gd): what, how far along, its clock
		var o: Dictionary = d.get("goal", {})
		if not o.is_empty():
			var gold := Color("#ffe14d")
			draw_rect(Rect2(-190.0, 92.0, 380.0, 40.0), Color(0.02, 0.04, 0.07, 0.92))
			draw_rect(Rect2(-190.0, 92.0, 3.0, 40.0), gold)
			_t(Vector2(-180.0, 107.0), str(o.text), 360.0, fsize + 1, gold, HORIZONTAL_ALIGNMENT_CENTER)
			_t(Vector2(-180.0, 122.0), str(o.sub), 360.0, fsize - 1, Style.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
			draw_rect(Rect2(-180.0, 127.0, 360.0, 3.0), Color(gold, 0.18))
			draw_rect(Rect2(-180.0, 127.0, 360.0 * float(o.f), 3.0), gold)

	func _t(p: Vector2, s: String, w: float, fs: int, col: Color, al: int):
		draw_string_outline(font, p, s, al, w, fs, 4, Color(0, 0, 0, 0.7))
		draw_string(font, p, s, al, w, fs, col)

## The target box: corner brackets on the target, its name, faction and
## distance, hull and shield bars, and the missile lock ring that fills.
class TargetBox extends Control:
	var font: Font
	var fsize := 12
	var box := 22.0
	var name_t := ""
	var sub_t := ""
	var hull := 1.0
	var shield := 0.0
	var has_shield := false
	var lock := 0.0           # 0..1 lock progress, -1 when not locking
	var locked := false
	var col := Style.BAD
	var subs := []            # [[label, 0..1], ...] engines, weapons, shields (empty: none shown)
	var aim := -1             # index into subs you aim at, -1 = the hull
	var nose := Vector2.RIGHT # the target's heading on screen (aim marker)

	func _init(f: Font):
		font = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2.ZERO

	func _draw():
		var b := box
		var c := col
		var l := 8.0
		for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p := Vector2(s.x * b, s.y * b)
			draw_line(p, p - Vector2(s.x * l, 0), c, 2.0)
			draw_line(p, p - Vector2(0, s.y * l), c, 2.0)
		if lock >= 0.0:
			var rc := Style.BAD if locked else Style.GOLD
			var r := b * 0.8
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(rc, 0.18), 2.0)
			draw_arc(Vector2.ZERO, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(lock, 0.0, 1.0), 32, rc, 3.0)
		var x := b + 10.0
		draw_string_outline(font, Vector2(x, -b + 8.0), name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize + 1, 4, Color(0, 0, 0, 0.7))
		draw_string_outline(font, Vector2(x, -b + 24.0), sub_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize - 1, 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(x, -b + 8.0), name_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize + 1, c.lerp(Color.WHITE, 0.3))
		draw_string(font, Vector2(x, -b + 24.0), sub_t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize - 1, Style.DIM)
		var w := 110.0
		var y := -b + 32.0
		draw_rect(Rect2(x, y, w, 5.0), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x, y, w * clampf(hull, 0.0, 1.0), 5.0), Color("#ff8a96"))
		draw_rect(Rect2(x, y, w, 5.0), Color(Style.CYAN, 0.35), false, 1.0)
		if has_shield:
			draw_rect(Rect2(x, y + 8.0, w, 3.0), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(x, y + 8.0, w * clampf(shield, 0.0, 1.0), 3.0), Style.CYAN)
		var ly := y + 26.0
		if not subs.is_empty():
			# engines, weapons, shields: a short bar each; the aimed one framed in gold
			for i in range(subs.size()):
				var bx := x + i * 38.0
				var v := clampf(float(subs[i][1]), 0.0, 1.0)
				var on := i == aim
				var tc: Color = Style.GOLD if on else (Style.BAD if v <= 0.0 else Style.DIM)
				draw_string(font, Vector2(bx, y + 24.0), str(subs[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize - 3, tc)
				draw_rect(Rect2(bx, y + 27.0, 34.0, 3.0), Color(0, 0, 0, 0.55))
				draw_rect(Rect2(bx, y + 27.0, 34.0 * v, 3.0), Color("#f6e3a6") if v > 0.35 else Color("#ff5468"))
				if on:
					draw_rect(Rect2(bx - 2.0, y + 14.0, 38.0, 19.0), Style.GOLD, false, 1.0)
			ly = y + 44.0
			# where on the hull you aim: a diamond at the nose (weapons) or
			# the tail (engines), a ring round the middle (shields)
			if aim >= 0:
				var k := str(subs[aim][0])
				if k == "SHD":
					draw_arc(Vector2.ZERO, b * 0.45, 0.0, TAU, 24, Color(Style.GOLD, 0.8), 1.5)
				else:
					var p := nose * b * (0.5 if k == "WPN" else -0.5)
					var d := 4.0
					draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)]), Style.GOLD)
		if lock >= 0.0:
			var lt := "LOCKED" if locked else "LOCKING %d%%" % int(lock * 100.0)
			draw_string(font, Vector2(x, ly), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize - 2, Style.BAD if locked else Style.GOLD)

## Far markers (v0.68): the lightspeed targets (lightspeed.gd) as diamonds
## with names and distances; off screen they ride the edge as arrows. The
## key's current pick is gold with its key chip. hud.gd hands over `items`
## at the 10 Hz text rate and screen points every frame.
class FarMarkers extends Control:
	const EDGE := 46.0
	const KIND_COL := {"exchange": Color("#f6e3a6"), "home": Color("#8fe07a"), "field": Color("#b8a0ff"),
		"land": Color("#7ad7ff"), "waypoint": Color("#e3e8ee"), "gate": Color("#c79bff")}
	var font: Font
	var fsize := 11
	var items: Array = []     # [{name, d, kind, pick, pt (screen point), far (>= hop range)}]
	var key_t := ""
	var ship_pt := Vector2.ZERO
	var _placed: Array = []   # label rects drawn this frame (labels step aside rather than overlap)

	func _init(f: Font):
		font = f
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw():
		var sz := size
		var c := sz * 0.5
		# clear of the header, the radar column and the bottom strip
		var box := Rect2(Vector2(EDGE, 130.0), Vector2(sz.x - EDGE - 250.0, sz.y - 130.0 - 120.0))
		_placed = []
		for it in items:
			var pt: Vector2 = it.pt
			var col: Color = Style.GOLD if it.pick else KIND_COL.get(str(it.kind), Style.CYAN)
			if not it.far and not it.pick and str(it.kind) != "waypoint":
				col = Color(col, 0.55)
			var dist := "%.1f km" % (float(it.d) / 1000.0) if float(it.d) >= 1000.0 else "%d m" % int(it.d)
			var label := str(it.name).to_upper() + "  " + dist + (("  [" + key_t + "]") if it.pick and key_t != "" else "")
			if box.has_point(pt):
				# a landing site has its own name plate (planets/site_beacons.gd)
				if pt.distance_to(ship_pt) < 110.0 or (str(it.kind) == "waypoint" and str(it.name) != "Waypoint"):
					continue
				var r := 7.0 if it.pick else 5.0
				var dia := PackedVector2Array([pt + Vector2(0, -r), pt + Vector2(r, 0), pt + Vector2(0, r), pt + Vector2(-r, 0), pt + Vector2(0, -r)])
				draw_polyline(dia, col, 2.0 if it.pick else 1.5)
				_text(pt + Vector2(r + 6.0, 4.0), label, col, HORIZONTAL_ALIGNMENT_LEFT)
				continue
			# off screen: clamp the line from the centre to the box edge
			var dir := (pt - c).normalized()
			var tx := INF
			var ty := INF
			if absf(dir.x) > 0.001:
				tx = ((box.end.x if dir.x > 0.0 else box.position.x) - c.x) / dir.x
			if absf(dir.y) > 0.001:
				ty = ((box.end.y if dir.y > 0.0 else box.position.y) - c.y) / dir.y
			var e := c + dir * minf(tx, ty)
			var n := dir.orthogonal()
			var s := 9.0 if it.pick else 7.0
			draw_colored_polygon(PackedVector2Array([e + dir * s, e - dir * s * 0.6 + n * s * 0.7, e - dir * s * 0.6 - n * s * 0.7]), col)
			if ty < tx:
				# top or bottom edge: the label sits centred inside the arrow
				_text(e + Vector2(0.0, 22.0 if dir.y < 0.0 else -14.0), label, col, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				var right := dir.x < 0.0
				_text(e + Vector2(14.0 if right else -14.0, 4.0), label, col, HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT)

	func _text(p: Vector2, s: String, col: Color, al: int):
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var at := p if al == HORIZONTAL_ALIGNMENT_LEFT else (p - Vector2(w * 0.5, 0) if al == HORIZONTAL_ALIGNMENT_CENTER else p - Vector2(w, 0))
		var step := 15.0 if at.y < size.y * 0.5 else -15.0
		for i in range(8):
			var rc := Rect2(at - Vector2(0, fsize), Vector2(w, fsize + 3.0))
			var hit := false
			for q in _placed:
				if (q as Rect2).intersects(rc):
					hit = true
					break
			if not hit:
				break
			at.y += step
		_placed.append(Rect2(at - Vector2(0, fsize), Vector2(w, fsize + 3.0)))
		draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(0, 0, 0, 0.7))
		draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
