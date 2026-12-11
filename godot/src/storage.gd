## External cargo storage: every vehicle that carries ore shows its hold
## outside the hull, filling up visibly as it loads. Purely visual: the hold
## itself is still the vehicle's cargo array.
##
## Styles:
##   hopper - a chain of towed open hoppers (player ship, transports)
##   net    - a towed cargo net that swells as it fills (collector drones)
##   tank   - a towed round tank with a rising level (refinery ships)
##   skips  - side-slung skips fixed to the hull (mining barges)
##   rack   - rigid container racks behind the hull (capital ships, platforms)
extends RefCounted

const PX := 2.0
const FRAME := Color("#3a4350")
const FRAME_HI := Color("#66717f")
const BED := Color("#0d1117")
const TETHER := Color(0.62, 0.7, 0.8, 0.55)
const CELL := 6.0       # one ore chunk, in world units (3 sprite pixels)
const PAD := 3.0        # hopper wall thickness
const LUMPS := 2        # ore lumps per cell of bed

var g
var ci

func _init(game):
	g = game

## Which storage a unit kind uses: [style, count, cols, rows].
## cols x rows is the chunk grid of one hopper or container.
func unit_style(key: String, cap: int) -> Array:
	match key:
		"collector":
			return ["net", 1, 0, 0]
		"refinery":
			return ["tank", 1, 0, 0]
		"barge":
			return ["skips", 2, 3, 2]
		"shuttle":
			return ["hopper", 1, 4, 2]
		"freighter":
			return ["hopper", 3, 5, 3]
		"hauler":
			return ["hopper", 4, 6, 3]
		"crusher", "carrier", "excavator", "platform":
			return ["rack", clampi(cap / 120, 2, 6), 4, 2]
	return ["hopper", clampi(int(ceil(cap / 60.0)), 1, 4), 4, 2]

## The player's hopper train grows with the hold.
func player_style(cap: int) -> Array:
	var n := clampi(int(ceil(cap / 45.0)), 1, 6)
	return ["hopper", n, 5 if cap >= 200 else 4, 3 if cap >= 120 else 2]

## Colours of the filled lumps. Resources are interleaved in proportion
## (largest deficit first) so a mixed load reads as mixed rubble; the order
## is stable as the hold fills.
func cells(cargo: Array, cap: int, n: int) -> Array:
	var out: Array = []
	var tot := 0
	for v in cargo:
		tot += int(v)
	if tot <= 0 or cap <= 0 or n <= 0:
		return out
	var filled := clampi(int(ceil(float(tot) / cap * n)), 1, n)
	var types: Array = []
	for t in range(cargo.size()):
		if int(cargo[t]) > 0:
			types.append(t)
	var given := {}
	for i in range(filled):
		var best: int = types[0]
		var best_d := -INF
		for t in types:
			var d := float(cargo[t]) / tot * (i + 1) - float(given.get(t, 0))
			if d > best_d:
				best_d = d
				best = t
		given[best] = int(given.get(best, 0)) + 1
		out.append(g.res_color(best))
	return out

## cells() cached on the runtime dict until the hold changes.
func cached_cells(rt: Dictionary, cargo: Array, cap: int, n: int) -> Array:
	var key := [cargo.hash(), cap, n]
	if rt.get("ck", []) != key:
		rt.ck = key
		rt.cells = cells(cargo, cap, n)
	return rt.cells

## Draw the storage of a vehicle at `pos` facing `ang`; `back` is the
## distance from its centre to its stern; `rt` is a runtime dict that keeps
## the towed chain between frames.
func draw(rt: Dictionary, style: Array, pos: Vector2, ang: float, back: float, cargo: Array, cap: int, seed_v: int):
	var kind: String = style[0]
	var n: int = style[1]
	var cols: int = style[2]
	var rows: int = style[3]
	match kind:
		"hopper":
			var len_h := cols * CELL + PAD * 2.0
			var pts := chain(rt, pos, ang, back, n, len_h + 5.0)
			var fill := cached_cells(rt, cargo, cap, n * cols * rows * LUMPS)
			var prev := pos - Vector2.from_angle(ang) * back
			for i in range(n):
				var p: Vector2 = pts[i]
				var a := (prev - p).angle()
				var front := p + Vector2.from_angle(a) * (len_h * 0.5)
				ci.draw_line(prev, front, TETHER, 1.0)
				hopper(p, a, cols, rows, fill.slice(i * cols * rows * LUMPS, (i + 1) * cols * rows * LUMPS), seed_v + i)
				prev = p - Vector2.from_angle(a) * (len_h * 0.5)
		"net":
			var pts2 := chain(rt, pos, ang, back, 1, 14.0)
			var f := float(g.total(cargo)) / maxf(1.0, cap)
			net(pts2[0], pos - Vector2.from_angle(ang) * back, f, cargo, seed_v)
		"tank":
			var pts3 := chain(rt, pos, ang, back, 1, 30.0)
			var p3: Vector2 = pts3[0]
			var stern := pos - Vector2.from_angle(ang) * back
			ci.draw_line(stern, p3, TETHER, 1.0)
			tank(p3, float(rt.get("lvl", float(g.total(cargo)) / maxf(1.0, cap))), cargo)
		"skips":
			var fill2 := cached_cells(rt, cargo, cap, 2 * cols * rows * LUMPS)
			var side := Vector2.from_angle(ang + PI / 2)
			var mid := pos - Vector2.from_angle(ang) * back * 0.3
			for k in range(2):
				var s := -1.0 if k == 0 else 1.0
				var c2 := mid + side * s * (back * 0.55 + rows * CELL * 0.5 + PAD)
				ci.draw_line(mid + side * s * back * 0.35, c2, FRAME, 2.0)
				hopper(c2, ang, cols, rows, fill2.slice(k * cols * rows * LUMPS, (k + 1) * cols * rows * LUMPS), seed_v + k)
		"rack":
			var fill3 := cached_cells(rt, cargo, cap, n * cols * rows * LUMPS)
			var fwd := Vector2.from_angle(ang)
			var side2 := Vector2.from_angle(ang + PI / 2)
			var len_c := cols * CELL + PAD * 2.0
			var wid_c := rows * CELL + PAD * 2.0
			var per := int(ceil(n / 2.0))
			# spine
			ci.draw_line(pos - fwd * back, pos - fwd * (back + per * (len_c + 2.0) + 2.0), FRAME, 3.0)
			for i in range(n):
				var col_i := i / 2
				var s2 := -1.0 if i % 2 == 0 else 1.0
				var c3 := pos - fwd * (back + 4.0 + len_c * 0.5 + col_i * (len_c + 2.0)) + side2 * s2 * (wid_c * 0.5 + 2.0)
				hopper(c3, ang, cols, rows, fill3.slice(i * cols * rows * LUMPS, (i + 1) * cols * rows * LUMPS), seed_v + i, true)

## Rope-follow chain: each link keeps a fixed distance behind the one ahead.
func chain(rt: Dictionary, pos: Vector2, ang: float, back: float, n: int, gap: float) -> Array:
	var pts: Array = rt.get("tow", [])
	var stern := pos - Vector2.from_angle(ang) * back
	if pts.size() != n:
		pts = []
		for i in range(n):
			pts.append(stern - Vector2.from_angle(ang) * gap * (i + 0.7))
	var prev := stern
	for i in range(n):
		var d: Vector2 = pts[i] - prev
		if d.length() < 0.01:
			d = -Vector2.from_angle(ang)
		var want := gap * (0.7 if i == 0 else 1.0)
		pts[i] = prev + d.normalized() * want
		prev = pts[i]
	rt.tow = pts
	return pts

## An open hopper (or a lidless container when `boxy`) seen from above, its
## bed filled with ore chunks from the back forward.
func hopper(c: Vector2, a: float, cols: int, rows: int, fill: Array, seed_v: int, boxy := false):
	var L := cols * CELL + PAD * 2.0
	var W := rows * CELL + PAD * 2.0
	# the voxel look lights the hold steel so empty hoppers do not read as holes
	var vox: bool = g.voxel
	var frame := Color("#5d6878") if vox else FRAME
	var frame_hi := Color("#a3afbd") if vox else FRAME_HI
	var bed := Color("#2c333d") if vox else BED
	ci.draw_set_transform(c, a, Vector2.ONE)
	var o := Vector2(-L / 2.0, -W / 2.0)
	ci.draw_rect(Rect2(o - Vector2(1, 1), Vector2(L + 2, W + 2)), Color(0, 0, 0, 0.5))
	ci.draw_rect(Rect2(o, Vector2(L, W)), frame)
	ci.draw_rect(Rect2(o, Vector2(L, 2)), frame_hi)
	ci.draw_rect(Rect2(o, Vector2(2, W)), frame_hi)
	if boxy:
		# corner castings
		for k in [Vector2(0, 0), Vector2(L - 2, 0), Vector2(0, W - 2), Vector2(L - 2, W - 2)]:
			ci.draw_rect(Rect2(o + k, Vector2(2, 2)), Color("#8a6d3b"))
	else:
		# ribs across the bed
		for x in range(1, cols):
			ci.draw_rect(Rect2(o + Vector2(PAD + x * CELL - 1, 0), Vector2(2, PAD)), Color("#252c36"))
			ci.draw_rect(Rect2(o + Vector2(PAD + x * CELL - 1, W - PAD), Vector2(2, PAD)), Color("#252c36"))
	ci.draw_rect(Rect2(o + Vector2(PAD, PAD), Vector2(L - PAD * 2.0, W - PAD * 2.0)), bed)
	# lumps of ore heap up from the rear (low x) toward the tether end;
	# positions are seeded per hopper so the pile stays put as it grows
	var n := cols * rows * LUMPS
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 977 + 13
	var spots: Array = []
	for k in range(n):
		var t := (float(k) + rng.randf()) / n
		spots.append(Vector2(PAD + 2.0 + t * (L - PAD * 2.0 - 4.0), PAD + 2.0 + rng.randf() * (W - PAD * 2.0 - 4.0)))
	var r := CELL * 0.45
	for k in range(mini(fill.size(), n)):
		var col: Color = fill[k]
		var h := (seed_v * 7 + k * 13) % 5
		var base := col.darkened(0.18) if h == 0 else (col.lightened(0.08) if h == 1 else col)
		var p: Vector2 = (o + spots[k]).round()
		var rk := r + (1.0 if h == 2 else 0.0)
		ci.draw_circle(p + Vector2(0.5, 1), rk + 0.5, base.darkened(0.55))
		ci.draw_circle(p, rk, base)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(2, 2)), base.lightened(0.35))
	ci.draw_set_transform(Vector2.ZERO)

## A cargo net: chunks bunched in a mesh bag that grows as it fills.
func net(c: Vector2, stern: Vector2, f: float, cargo: Array, seed_v: int):
	var r := 4.0 + 7.0 * sqrt(clampf(f, 0.0, 1.0))
	var fill := cells(cargo, 1, 1) # dominant colour fallback
	var chunks := int(round(f * 14.0))
	var cl := cells(cargo, maxi(1, g.total(cargo)), maxi(1, chunks))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	for k in range(chunks):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * (r - 2.5)
		var p := (c + Vector2.from_angle(a) * d).floor()
		var col: Color = cl[k % cl.size()] if not cl.is_empty() else (fill[0] if not fill.is_empty() else Color.GRAY)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), col)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(2, 2)), col.lightened(0.25))
	# mesh: ring of knots and a few cords
	var knots := 10
	for k in range(knots):
		var p2 := (c + Vector2.from_angle(TAU * k / knots + 0.3) * r).floor()
		ci.draw_rect(Rect2(p2 - Vector2.ONE, Vector2(2, 2)), Color("#c9b98a"))
	ci.draw_arc(c, r, 0, TAU, 16, Color(0.79, 0.72, 0.54, 0.6), 1.0)
	for k in range(3):
		var p3 := c + Vector2.from_angle((stern - c).angle() + (k - 1) * 0.6) * r
		ci.draw_line(stern, p3, Color(0.79, 0.72, 0.54, 0.7), 1.0)

## A towed tank: the level rises as a disc of the dominant resource.
func tank(c: Vector2, f: float, cargo: Array):
	var r := 8.0
	ci.draw_circle(c, r + 2.0, FRAME)
	ci.draw_circle(c, r, BED)
	if f > 0.01:
		# molten ore: the dominant resource if any is aboard, else slag
		var col := Color("#ff9a3c") if not cargo.is_empty() or f < 0.0 else Color("#9be37a")
		var dom := -1
		for t in range(cargo.size()):
			if int(cargo[t]) > 0 and (dom < 0 or int(cargo[t]) > int(cargo[dom])):
				dom = t
		if dom >= 0:
			col = g.res_color(dom)
		var rr := maxf(1.0, floorf(r * sqrt(clampf(f, 0.0, 1.0))))
		var pulse := 0.85 + 0.15 * sin(g.time * 4.0 + c.x * 0.1)
		ci.draw_circle(c, rr, col.darkened(0.3) * pulse)
		ci.draw_circle(c, maxf(1.0, rr - 2.0), col * pulse)
		ci.draw_rect(Rect2(c + Vector2(-rr * 0.4, -rr * 0.4).floor(), Vector2(2, 2)), col.lightened(0.4))
	# filler caps and a level gauge on the rim
	ci.draw_rect(Rect2(c - Vector2(r + 2, 1), Vector2(2, 2)), FRAME_HI)
	ci.draw_rect(Rect2(c + Vector2(r, -1), Vector2(2, 2)), FRAME_HI)
	for k in range(4):
		var on := f > (k + 0.5) / 4.0
		ci.draw_rect(Rect2(c + Vector2(-4 + k * 2, r + 3), Vector2(1, 2)), Color("#7be07b") if on else Color("#1b222b"))
