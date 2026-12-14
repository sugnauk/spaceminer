extends Control
## Strategic galaxy map (stage 6). Two levels in one control:
##   galaxy  every star system at its seeded position, jump lanes, fog of war,
##           owners, the route to the selected system and one of ten
##           strategic overlays (territory, diplomacy, military, trade,
##           resources, industry, colonies, fleets, contested, threats);
##           wheel zooms about the cursor, right-drag pans.
##   system  the planets of one system with thumbnails, clearance, vehicles,
##           installations and resources (double-click a system, or scroll
##           in fully on it; scroll out to return).
## View state lives in g.ui.gmap so it survives window rebuilds. Orders are
## given from the side panel (ui.gd fill_galaxy_side).
## Dev: --map-overlay <name>, --map-zoom <z>, --map-system, --reveal (every
## system surveyed), --map-sim <seconds> (fast-forward faction strategy).

const P = preload("res://src/galaxy/planet_palettes.gd")

const OVERLAYS := ["territory", "danger", "diplomacy", "military", "trade", "resources", "industry", "colonies", "fleets", "contested", "threats"]
const Tiers := preload("res://src/careers/tiers.gd")
const OVERLAY_NAMES := {"territory": "Territory", "danger": "Danger", "diplomacy": "Diplomacy", "military": "Military", "trade": "Trade", "resources": "Resources",
	"industry": "Industry", "colonies": "Colonies", "fleets": "Fleets", "contested": "Contested", "threats": "Threats"}
const C_YOU := Color("#f39a2b")
const C_FREE := Color("#8d99a8")
const TIER_COLORS := {"Hostile": Color("#ff4a3a"), "Unfriendly": Color("#ff9a4a"), "Neutral": Color("#c9d3dc"), "Friendly": Color("#3ee8d8"), "Trusted": Color("#8fe07a"), "Honoured": Color("#ffd27a")}
const GZ_MIN := 0.7
const GZ_MAX := 4.0

var g
var st: Dictionary            # persistent view state (g.ui.gmap)
var zoom := 0.0               # 0 = galaxy, 1 = system (blend)
var zoom_target := 0.0
var sys_sel := 0
var planet_sel := -1
var thumbs := {}
var on_select: Callable
var dust: Array = []
var hover := -1
var last_click := 0

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if not g.ui.get("gmap") is Dictionary:
		g.ui.gmap = {}
	st = g.ui.gmap
	if st.is_empty():
		st.overlay = "territory"
		st.gz = 1.0
		st.pan = Vector2.ZERO
		st.sys = g.db.system_of(int(g.S.current))
		st.planet = int(g.S.current)
		st.level = 0.0
		var args := OS.get_cmdline_user_args()
		for i in range(args.size()):
			if args[i] == "--map-overlay" and i + 1 < args.size() and OVERLAYS.has(args[i + 1]):
				st.overlay = args[i + 1]
			if args[i] == "--map-zoom" and i + 1 < args.size():
				st.gz = clampf(float(args[i + 1]), GZ_MIN, GZ_MAX)
			if args[i] == "--map-system":
				st.level = 1.0
			if args[i] == "--map-sim" and i + 1 < args.size():
				# dev: fast-forward faction strategy so fleets and battles exist for renders
				# (stops early once a fleet or battle exists for those overlays)
				for k in range(int(float(args[i + 1]) / 2.0)):
					g.gsim.strategy(2.0, true)
					var gst: Dictionary = g.galaxy.state()
					if (st.overlay == "fleets" and not gst.fleets.is_empty() and float(gst.fleets[0].eta) < float(gst.fleets[0].total) * 0.5) or (st.overlay == "contested" and not gst.contested.is_empty()):
						break
			if args[i] == "--reveal":
				for si in range(g.db.systems.size()):
					g.galaxy.reveal(si, 2)
	sys_sel = clampi(int(st.sys), 0, g.db.systems.size() - 1)
	planet_sel = int(st.planet)
	zoom = float(st.level)
	zoom_target = zoom
	_make_dust()

func overlay() -> String:
	return str(st.overlay)

func set_overlay(o: String):
	st.overlay = o

## Faint spiral-arm dust behind the systems, following the generator's arms.
func _make_dust():
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.S.get("galaxy", {}).get("seed", 1))
	var k0: Vector2 = g.db.systems[0].pos
	var arm0 := k0.angle() - k0.length() * 2.6
	var arms := 3 if g.db.systems.size() < 80 else 4
	for i in range(900):
		var r := pow(rng.randf(), 0.7)
		var a: float
		if i < 160:
			a = rng.randf() * TAU
			r *= 0.35
		else:
			a = arm0 + (i % arms) * TAU / arms + r * 2.6 + rng.randf_range(-0.28, 0.28) * (1.2 - r)
		dust.append([Vector2.from_angle(a) * r * 1.05, rng.randf(), rng.randf()])

func _process(dt):
	zoom = lerpf(zoom, zoom_target, minf(1.0, dt * 6.0))
	st.level = zoom_target
	queue_redraw()

func thumb(pi: int) -> Texture2D:
	if not thumbs.has(pi):
		var p: Dictionary = g.db.planets[pi]
		thumbs[pi] = ImageTexture.create_from_image(P.planet_thumb(p.type, int(p.seed), 40, Color(p.color)))
	return thumbs[pi]

# ---------------------------------------------------------------- geometry

## Fit: the galaxy's bounding box fills the map at zoom 1, leaving room for
## the header above and the legend below.
var fit_c := Vector2.ZERO
var fit_k := 1.0
var fit_size := Vector2.ZERO

func refit():
	if fit_size == size:
		return
	fit_size = size
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for sy in g.db.systems:
		lo = lo.min(sy.pos)
		hi = hi.max(sy.pos)
	fit_c = (lo + hi) * 0.5
	var ext := (hi - lo).max(Vector2(0.2, 0.2))
	fit_k = minf((size.x - 120.0) / ext.x, (size.y - 130.0) / ext.y)

func gscale() -> float:
	return fit_k * float(st.gz)

func to_screen(p: Vector2) -> Vector2:
	refit()
	return size * 0.5 + Vector2(0, 4) + (p - fit_c) * gscale() + st.pan

func sys_screen(si: int) -> Vector2:
	return to_screen(g.db.systems[si].pos)

func planet_screen(pi: int) -> Vector2:
	var p: Dictionary = g.db.planets[pi]
	var s: Dictionary = g.db.systems[int(p.system)]
	var k := pi - int(s.first)
	var n := int(s.count)
	var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, n - 1)
	var a = k * 2.1 + g.time * 0.03 / (1.0 + k * 0.4)
	return size * 0.5 + Vector2(cos(a) * r * 1.35, sin(a) * r * 0.75)

func system_at(pos: Vector2) -> int:
	var best := -1
	var bd := 16.0
	for si in range(g.db.systems.size()):
		var d := pos.distance_to(sys_screen(si))
		if d < bd:
			bd = d
			best = si
	return best

func select_system(si: int):
	sys_sel = si
	st.sys = si
	var pi: int = g.galaxy.entry_planet(si)
	planet_sel = pi if pi >= 0 else int(g.db.systems[si].first)
	if g.db.system_of(int(g.S.current)) == si:
		planet_sel = int(g.S.current)
	st.planet = planet_sel
	if on_select.is_valid():
		on_select.call()

func open_system(si: int):
	if si != sys_sel:
		select_system(si)
	zoom_target = 1.0
	st.level = 1.0
	if on_select.is_valid():
		on_select.call()

func close_system():
	zoom_target = 0.0
	st.level = 0.0
	if on_select.is_valid():
		on_select.call()

func zoom_about(at: Vector2, f: float):
	var old := float(st.gz)
	var nz := clampf(old * f, GZ_MIN, GZ_MAX)
	# keep the galaxy point under the cursor fixed
	var c := size * 0.5
	st.pan = at - c - (at - c - st.pan) * (nz / old)
	st.gz = nz

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			if zoom_target > 0.5:
				pass
			elif float(st.gz) >= GZ_MAX - 0.01:
				var si := system_at(e.position)
				if si >= 0:
					open_system(si)
			else:
				zoom_about(e.position, 1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if zoom_target > 0.5:
				close_system()
			else:
				zoom_about(e.position, 1.0 / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if zoom_target < 0.5:
				var si := system_at(e.position)
				if si >= 0:
					if e.double_click:
						open_system(si)
					else:
						select_system(si)
			else:
				var s: Dictionary = g.db.systems[sys_sel]
				for pi in range(int(s.first), int(s.first) + int(s.count)):
					if e.position.distance_to(planet_screen(pi)) < 24.0:
						planet_sel = pi
						st.planet = pi
						if on_select.is_valid():
							on_select.call()
		accept_event()
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT and zoom_target < 0.5:
			st.pan = st.pan + e.relative
			accept_event()
		hover = system_at(e.position) if zoom_target < 0.5 else -1

# ----------------------------------------------------------------- drawing

func fnt() -> Font:
	return g.ui.ui_bold

func txt(p: Vector2, s: String, col: Color, size_k := 8, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	var f := fnt()
	var fz: int = g.ui.fs(size_k)
	if align == HORIZONTAL_ALIGNMENT_CENTER and w > 0.0:
		draw_string_outline(f, p + Vector2(-w * 0.5, 0), s, align, w, fz, 4, Color(0, 0, 0, col.a * 0.85))
		draw_string(f, p + Vector2(-w * 0.5, 0), s, align, w, fz, col)
	else:
		draw_string_outline(f, p, s, align, w, fz, 4, Color(0, 0, 0, col.a * 0.85))
		draw_string(f, p, s, align, w, fz, col)

func text_w(s: String, size_k := 8) -> float:
	return fnt().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(size_k)).x

func dashed(a: Vector2, b: Vector2, col: Color, w := 1.0, dash := 5.0):
	var d := a.distance_to(b)
	if d < 1.0:
		return
	var dir := (b - a) / d
	var t := 0.0
	while t < d:
		draw_line(a + dir * t, a + dir * minf(d, t + dash), col, w)
		t += dash * 2.0

func owner_color(o: String) -> Color:
	if o == "player":
		return C_YOU
	if o == "":
		return C_FREE
	return g.factions.color(o)

func owner_name(o: String) -> String:
	if o == "player":
		return "You"
	if o == "":
		return "Unclaimed"
	return str(g.factions.def(o).get("short", o))

func anim() -> float:
	return Time.get_ticks_msec() / 1000.0

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.05))
	var a := 1.0 - zoom
	if a > 0.02:
		draw_galaxy(a)
	if zoom > 0.02:
		draw_system(zoom)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.29, 0.35, 0.8), false, 1.0)

func draw_galaxy(a: float):
	var t := anim()
	# backdrop: core glow and arm dust
	var c := to_screen(Vector2.ZERO)
	refit()
	for k in range(6):
		draw_circle(c, gscale() * (0.42 - k * 0.065), Color(0.55, 0.45, 0.75, 0.025 * a))
	draw_circle(c, gscale() * 0.05, Color(1.0, 0.9, 0.75, 0.10 * a))
	for d in dust:
		var p := to_screen(d[0])
		if p.x < 0 or p.y < 0 or p.x > size.x or p.y > size.y:
			continue
		var tw: float = 0.25 + 0.35 * float(d[1])
		draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if float(d[2]) > 0.93 else 1.0)), Color(0.75, 0.78, 1.0, tw * 0.5 * a))
	var ov := overlay()
	var here: int = g.db.system_of(int(g.S.current))
	# territory and diplomacy halos sit under the lanes
	if ov in ["territory", "diplomacy"]:
		for si in range(g.db.systems.size()):
			if g.galaxy.known(si) < 1:
				continue
			var o: String = g.galaxy.owner(si)
			if o == "":
				continue
			var col := owner_color(o) if ov == "territory" else diplo_color(o)
			var p := sys_screen(si)
			draw_circle(p, 26.0, Color(col, 0.10 * a))
			draw_circle(p, 17.0, Color(col, 0.12 * a))
	draw_lanes(a, ov)
	# route preview
	if sys_sel != here and g.galaxy.known(sys_sel) >= 1:
		var r: Array = g.galaxy.route(here, sys_sel, false)
		for i in range(r.size() - 1):
			dashed(sys_screen(int(r[i])), sys_screen(int(r[i + 1])), Color(1.0, 0.82, 0.4, 0.9 * a), 2.0, 4.0)
	draw_mission_route(a, t)
	draw_overlay_under(a, ov, t)
	place_labels(here)
	for si in range(g.db.systems.size()):
		draw_star(si, a, ov, here, t)
	draw_overlay_over(a, ov, t)
	draw_mission_systems(a, t)
	# header and legend
	txt(Vector2(10, 18), "GALAXY  •  " + str(OVERLAY_NAMES[ov]).to_upper(), Color(0.85, 0.92, 1.0, a))
	txt(Vector2(10, 34), "Wheel: zoom   Right-drag: pan   Double-click: open system", Color(0.55, 0.62, 0.72, a))
	draw_legend(a, ov)

# ------------------------------------------------------------ missions (v0.55)

const MM = preload("res://src/ui/mission_marks.gd")

## The tracked job's route from here (mission_marks.gd): a solid line in the
## mission colour with chevrons running toward its system.
func draw_mission_route(a: float, t: float):
	if g.get("marks") == null:
		return
	var r: Array = g.marks.route()
	for i in range(r.size() - 1):
		var p1 := sys_screen(int(r[i]))
		var p2 := sys_screen(int(r[i + 1]))
		draw_line(p1, p2, Color(MM.MISSION, 0.35 * a), 5.0)
		draw_line(p1, p2, Color(MM.MISSION, 0.9 * a), 2.0)
		var d := p1.distance_to(p2)
		if d < 30.0:
			continue
		var dir := (p2 - p1) / d
		var n := dir.orthogonal() * 4.0
		var off := fposmod(t * 22.0, 18.0)
		var s := 12.0 + off
		while s < d - 12.0:
			var q := p1 + dir * s
			draw_polyline(PackedVector2Array([q - dir * 4.0 + n, q, q - dir * 4.0 - n]), Color(1, 1, 1, 0.85 * a), 1.5)
			s += 18.0

## Diamonds by every system with a job in it; the tracked job's system gets
## a pulsing ring and its label.
func draw_mission_systems(a: float, t: float):
	if g.get("marks") == null:
		return
	var by := {}
	for m in g.marks.targets():
		by[int(m.si)] = (by.get(int(m.si), []) as Array) + [m]
	var tr: Dictionary = g.marks.tracked()
	for si in by:
		var p := sys_screen(int(si))
		if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
			continue
		var list: Array = by[si]
		var is_t: bool = not tr.is_empty() and int(tr.si) == int(si)
		var col: Color = MM.MISSION if is_t else list[0].col
		var dp := p + Vector2(-14, -12)
		MM.diamond(self, dp, 5.0, Color(col, a), true, 1.0)
		if list.size() > 1:
			txt(dp + Vector2(-16, 4), str(list.size()), Color(col, a), 8)
		if is_t:
			var pr := 22.0 + 3.0 * sin(t * 4.0)
			for q in range(4):
				var ang := q * PI * 0.5 + t * 0.6
				draw_arc(p, pr, ang, ang + 0.9, 8, Color(MM.MISSION, 0.9 * a), 2.0)
			# a small tag above the ring: the full label is in the side panel
			var lab := "MISSION"
			var tw := text_w(lab) + 10.0
			var tp := p + Vector2(0, -pr - 14.0)
			draw_rect(Rect2(tp - Vector2(tw * 0.5, 9), Vector2(tw, 13)), Color(0.05, 0.02, 0.06, 0.85 * a))
			draw_rect(Rect2(tp - Vector2(tw * 0.5, 9), Vector2(tw, 13)), Color(MM.MISSION, 0.9 * a), false, 1.0)
			txt(tp + Vector2(0, 2), lab, Color(MM.MISSION, a), 7, HORIZONTAL_ALIGNMENT_CENTER, tw)

## System view: a diamond by each planet with a job, the tracked planet
## ringed with the job's label above it.
func draw_mission_planets(z: float):
	if g.get("marks") == null:
		return
	var tr: Dictionary = g.marks.tracked()
	var seen := {}
	for m in g.marks.in_system(sys_sel):
		var pi := int(m.wi)
		if pi < 0:
			continue
		var p := planet_screen(pi)
		var is_t: bool = not tr.is_empty() and str(tr.key) == str(m.key)
		var k: int = int(seen.get(pi, 0))
		seen[pi] = k + 1
		MM.diamond(self, p + Vector2(-27 - k * 9, -20), 4.0, Color(MM.MISSION if is_t else m.col, z), true, 1.0)
		if is_t:
			var pr := 33.0 + 2.5 * sin(anim() * 4.0)
			MM.diamond(self, p, pr, Color(MM.MISSION, 0.9 * z), false, 2.0)
			var lab := str(tr.label)
			txt(p + Vector2(0, -38), lab, Color(MM.MISSION, z), 8, HORIZONTAL_ALIGNMENT_CENTER, maxf(120.0, text_w(lab) + 10.0))

## Place system names so they never overlap each other or a star: the most
## important systems pick first, each tries below, above, right, then left;
## a name with no free spot is left out (hover or select it to see it).
var labels := {}
func place_labels(here: int):
	labels.clear()
	var order: Array = []
	var stars: Array = []
	for si in range(g.db.systems.size()):
		if g.galaxy.known(si) < 1:
			continue
		var p := sys_screen(si)
		if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
			continue
		order.append(si)
		# overlays that mark the space above a star keep labels out of it
		var up := 30.0 if overlay() in ["resources", "industry", "trade", "colonies", "contested", "threats", "military", "danger"] else 11.0
		stars.append(Rect2(p - Vector2(11, up), Vector2(22, 11.0 + up)))
	var prio := func(si: int) -> float:
		var v := float(g.db.systems[si].value)
		if si == here or si == sys_sel or si == hover:
			v += 1e6
		if bool(g.db.systems[si].capital):
			v += 1e4
		return v
	order.sort_custom(func(x, y): return prio.call(x) > prio.call(y))
	var h := float(g.ui.fs(8))
	var used: Array = [Rect2(0, 0, 420, 40), Rect2(0, size.y - h - 14.0, size.x, h + 14.0)]
	for si in order:
		var p := sys_screen(si)
		var w := text_w(str(g.db.systems[si].name)) + 4.0
		for off in [Vector2(0, 26), Vector2(0, -16), Vector2(14 + w * 0.5, 5), Vector2(-14 - w * 0.5, 5)]:
			var base: Vector2 = p + off
			var r := Rect2(base + Vector2(-w * 0.5, -h + 2), Vector2(w, h))
			var ok := r.position.x >= 2 and r.end.x <= size.x - 2
			if ok:
				for u in used:
					if r.intersects(u):
						ok = false
						break
			if ok:
				for sr in stars:
					if r.intersects(sr):
						ok = false
						break
			if ok:
				used.append(r)
				labels[si] = base
				break

func diplo_color(o: String) -> Color:
	if o == "player":
		return Color("#8fe07a")
	if o == "":
		return C_FREE
	return TIER_COLORS.get(g.factions.tier(o), C_FREE)

func draw_lanes(a: float, ov: String):
	var bmax := 1.0
	for s in g.db.systems:
		bmax = maxf(bmax, float(s.betweenness))
	for l in g.db.lanes:
		var i: int = l[0]
		var j: int = l[1]
		var ki: int = g.galaxy.known(i)
		var kj: int = g.galaxy.known(j)
		if ki < 1 and kj < 1:
			continue
		var p1 := sys_screen(i)
		var p2 := sys_screen(j)
		if ki < 1 or kj < 1:
			dashed(p1, p2, Color(0.5, 0.6, 0.8, 0.22 * a), 1.0, 3.0)
			continue
		var col := Color(0.5, 0.62, 0.85, 0.42 * a)
		var w := 1.5
		if ov == "territory":
			var oi: String = g.galaxy.owner(i)
			if oi != "" and oi == g.galaxy.owner(j):
				col = Color(owner_color(oi), 0.6 * a)
				w = 2.5
		elif ov == "trade":
			var k := (float(g.db.systems[i].betweenness) + float(g.db.systems[j].betweenness)) / (2.0 * bmax)
			col = Color(1.0, 0.78, 0.35, (0.25 + 0.65 * k) * a)
			w = 1.0 + 4.0 * k
		draw_line(p1, p2, col, w)

func draw_star(si: int, a: float, ov: String, here: int, t: float):
	var sy: Dictionary = g.db.systems[si]
	var p := sys_screen(si)
	if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
		return
	var kn: int = g.galaxy.known(si)
	var star := Color(sy.star)
	if kn < 1:
		draw_circle(p, 3.0, Color(star, 0.12 * a))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(star, 0.6 * a))
		return
	var o: String = g.galaxy.owner(si)
	var oc := owner_color(o)
	# owner ring (all overlays): territory is never lost from view
	draw_circle(p, 9.0, Color(0.02, 0.03, 0.06, 0.9 * a))
	draw_arc(p, 9.0, 0, TAU, 28, Color(oc, (0.95 if o != "" else 0.45) * a), 2.0)
	if bool(sy.protected) and not g.db.is_home(si):
		draw_arc(p, 12.5, 0, TAU, 32, Color(oc, 0.55 * a), 1.0)
	draw_circle(p, 4.0, Color(star, a))
	draw_circle(p, 6.0, Color(star, 0.25 * a))
	if bool(sy.capital):
		# crown
		var cp := p + Vector2(0, -15)
		var pts := PackedVector2Array([cp + Vector2(-6, 3), cp + Vector2(-6, -3), cp + Vector2(-3, 0), cp + Vector2(0, -5), cp + Vector2(3, 0), cp + Vector2(6, -3), cp + Vector2(6, 3)])
		draw_colored_polygon(pts, Color(C_YOU if si == 0 else Color("#ffc457"), a))
	draw_glyph(p + Vector2(13, -11), str(sy.archetype), a)
	if si == here:
		var pr := 15.0 + 2.0 * sin(t * 3.0)
		draw_arc(p, pr, 0, TAU, 36, Color(0.5, 1.0, 0.8, 0.9 * a), 2.0)
	if si == sys_sel:
		for q in range(4):
			var ang := q * PI * 0.5 + PI * 0.25
			var cpos := p + Vector2.from_angle(ang) * 19.0
			draw_line(cpos, cpos + Vector2.from_angle(ang + PI * 0.75) * 6.0, Color(1, 0.85, 0.45, a), 2.0)
			draw_line(cpos, cpos + Vector2.from_angle(ang - PI * 0.75) * 6.0, Color(1, 0.85, 0.45, a), 2.0)
	var name_col := Color(1, 1, 1, a) if (si == sys_sel or si == hover or si == here) else Color(0.82, 0.86, 0.92, 0.85 * a)
	if labels.has(si):
		txt(labels[si], str(sy.name), name_col, 8, HORIZONTAL_ALIGNMENT_CENTER, 220)

## Small archetype marks beside a star.
func draw_glyph(p: Vector2, arch: String, a: float):
	var col := Color(0.8, 0.88, 1.0, 0.85 * a)
	match arch:
		"industrial":
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), col, false, 1.0)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
		"junction":
			draw_line(p + Vector2(-4, 0), p + Vector2(4, 0), Color("#ffc457", a), 2.0)
			draw_line(p + Vector2(0, -4), p + Vector2(0, 4), Color("#ffc457", a), 2.0)
		"chokepoint":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -4), p + Vector2(4, -4), p, ]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(4, 4), p]), col)
		"relic":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4, 0), p + Vector2(0, 5), p + Vector2(-4, 0)]), Color("#c77dff", a))
		"stronghold":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 4), p + Vector2(-3, -4), p + Vector2(0, 1), p + Vector2(3, -4), p + Vector2(5, 4)]), Color("#ff6b4a", a))
		"frontier":
			draw_arc(p, 3.5, 0, TAU, 12, col, 1.0)
		"commercial":
			draw_circle(p, 4.0, Color("#ffc457", a))
			draw_circle(p, 2.0, Color(0.1, 0.08, 0.02, a))
		"abandoned":
			draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), Color(0.7, 0.6, 0.45, a), 1.5)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color(0.7, 0.6, 0.45, a), false, 1.0)

func gal() -> Dictionary:
	return g.galaxy.state()

func fleet_pos(fl: Dictionary) -> Vector2:
	var k := clampf(1.0 - float(fl.eta) / maxf(0.01, float(fl.total)), 0.0, 1.0)
	return sys_screen(int(fl.from)).lerp(sys_screen(int(fl.to)), k)

func industry_of(si: int) -> Vector2:
	var rate := 0.0
	var n := 0
	for pi in g.galaxy.planets_of(si):
		var w: Dictionary = g.S.worlds[pi]
		if w.get("stub", false):
			continue
		rate += float(g.industry.flow_of(pi).get("r_delivered", 0.0))
		n += w.structures.size()
	return Vector2(rate, n)

func player_warships(si: int) -> int:
	var n := 0
	for pi in g.galaxy.planets_of(si):
		for s in g.S.worlds[pi].get("warships", []):
			if str(s.get("fac", "")) == "you" and float(s.get("hp", 1.0)) > 0.0:
				n += 1
	return n

func draw_overlay_under(a: float, ov: String, t: float):
	match ov:
		"danger":
			# v0.60: the tiers missions are posted at in each system (no jump
			# permits, so this is how you tell safe space from deadly)
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var b: Vector2i = g.universe.mission_band(si)
				var col: Color = Tiers.col_of(b.y)
				var p := sys_screen(si)
				var r := 13.0 + 3.0 * b.y
				draw_circle(p, r, Color(col, 0.16 * a))
				draw_arc(p, r, 0, TAU, 40, Color(col, 0.7 * a), 1.5)
		"military":
			var mx := 1.0
			for k in gal().strength:
				mx = maxf(mx, float(gal().strength[k]))
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var o := str(gal().owner.get(str(si), ""))
				if o == "":
					continue
				var s := float(gal().strength.get(str(si), 0.0))
				var col := owner_color(o)
				var r := 11.0 + 13.0 * sqrt(s / mx)
				var p := sys_screen(si)
				draw_circle(p, r, Color(col, 0.12 * a))
				draw_arc(p, r, 0, TAU, 40, Color(col, 0.6 * a), 1.5)
		"threats":
			for si in range(g.db.systems.size()):
				var mine: bool = g.galaxy.owner(si) == "player" or si == g.db.system_of(int(g.S.current))
				if not mine:
					continue
				var th: float = g.gsim.threat(si)
				if th <= 0.5:
					continue
				var p := sys_screen(si)
				var r := 14.0 + sqrt(th) * 2.5
				for k in range(4):
					draw_circle(p, r * (1.0 - k * 0.2), Color(1.0, 0.2, 0.1, (0.08 + 0.03 * sin(t * 3.0)) * a))
		"contested":
			for k in gal().contested:
				var si := int(k)
				if g.galaxy.known(si) < 1:
					continue
				var p := sys_screen(si)
				var pr := 20.0 + 4.0 * sin(t * 4.0)
				draw_circle(p, pr, Color(1.0, 0.15, 0.1, 0.18 * a))
		"colonies":
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var sh: float = g.galaxy.player_sector_share(si)
				if sh <= 0.0:
					continue
				var p := sys_screen(si)
				draw_arc(p, 15.0, -PI * 0.5, -PI * 0.5 + TAU * sh, 32, Color(C_YOU, a), 3.0)

func draw_overlay_over(a: float, ov: String, t: float):
	match ov:
		"danger":
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var b: Vector2i = g.universe.mission_band(si)
				var lbl := Tiers.name_of(b.x).to_upper() if b.x == b.y else "%s-%s" % [Tiers.name_of(b.x).to_upper(), Tiers.name_of(b.y).to_upper()]
				txt(sys_screen(si) + Vector2(0, -18), lbl, Color(Tiers.col_of(b.y), a), 8, HORIZONTAL_ALIGNMENT_CENTER, 160)
		"military":
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var s := float(gal().strength.get(str(si), 0.0))
				var p := sys_screen(si)
				var o := str(gal().owner.get(str(si), ""))
				if o != "":
					txt(p + Vector2(-74, 6), str(int(round(s))), owner_color(o).lightened(0.35), 8, HORIZONTAL_ALIGNMENT_RIGHT, 60)
				var pw := player_warships(si)
				if pw > 0:
					draw_shield(p + Vector2(15, 10), a)
					txt(p + Vector2(22, 15), str(pw), C_YOU, 8)
			draw_fleets(a, t)
		"trade":
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 1:
					continue
				var arch := str(g.db.systems[si].archetype)
				if arch in ["junction", "commercial"]:
					var p := sys_screen(si)
					draw_arc(p, 14.0, 0, TAU, 32, Color("#ffc457", a), 2.0)
					var b: float = g.galaxy.sell_bonus(int(g.db.systems[si].first))
					if b > 0.0:
						txt(p + Vector2(0, -16), "+%d%%" % int(b * 100), Color("#ffe08a", a), 8, HORIZONTAL_ALIGNMENT_CENTER, 60)
		"resources":
			for si in range(g.db.systems.size()):
				if g.galaxy.known(si) < 2:
					continue
				var res := {}
				for pi in g.galaxy.planets_of(si):
					for r in g.db.planets[pi].resources:
						res[int(r)] = true
				var keys: Array = res.keys()
				keys.sort_custom(func(x, y): return g.db.rarity(x) > g.db.rarity(y))
				var p := sys_screen(si) + Vector2(-((mini(6, keys.size()) * 6) / 2.0), -20)
				for j in range(mini(6, keys.size())):
					var rc: Color = g.db.rarity_color(g.db.rarity(int(keys[j])))
					draw_rect(Rect2(p + Vector2(j * 6, 0), Vector2(4, 4)), Color(rc, a))
		"industry":
			var mx := 1.0
			var vals := {}
			for si in range(g.db.systems.size()):
				var v := industry_of(si)
				vals[si] = v
				mx = maxf(mx, v.x)
			for si in vals:
				var v: Vector2 = vals[si]
				if v.x <= 0.0 and v.y <= 0:
					continue
				var p := sys_screen(si) + Vector2(-16, -24)
				draw_rect(Rect2(p, Vector2(32, 5)), Color(0.08, 0.1, 0.14, a))
				draw_rect(Rect2(p, Vector2(32.0 * v.x / mx, 5)), Color("#8fe07a", a))
				txt(p + Vector2(16, -3), "%.1f/s  %d bld" % [v.x, int(v.y)], Color(0.8, 0.95, 0.8, a), 8, HORIZONTAL_ALIGNMENT_CENTER, 140)
		"colonies":
			var col = g.get("colonies")
			if col != null and col.has_method("stage"):
				for si in range(g.db.systems.size()):
					if g.galaxy.known(si) < 1:
						continue
					var j := 0
					for pi in g.galaxy.planets_of(si):
						var stg := int(col.stage(pi))
						if stg <= 0:
							continue
						var q := sys_screen(si) + Vector2(-14 + j * 9, -24)
						if stg >= 2:
							draw_rect(Rect2(q - Vector2(3, 3), Vector2(7, 7)), Color(C_YOU, a))
						else:
							draw_circle(q, 3.0, Color(C_YOU, a))
						j += 1
		"fleets":
			draw_fleets(a, t)
		"contested":
			for k in gal().contested:
				var si := int(k)
				if g.galaxy.known(si) < 1:
					continue
				var c: Dictionary = gal().contested[k]
				var p := sys_screen(si)
				var ca := owner_color(str(c.att))
				var cd := owner_color(str(c.get("def", "")))
				draw_line(p + Vector2(-9, -25), p + Vector2(1, -15), ca.lightened(0.2), 2.5)
				draw_line(p + Vector2(9, -25), p + Vector2(-1, -15), cd.lightened(0.2), 2.5)
				var ds := float(gal().strength.get(k, 0.0))
				txt(p + Vector2(0, 42), "%d vs %d" % [int(c.s), int(ds)], Color(1, 0.6, 0.5, a), 8, HORIZONTAL_ALIGNMENT_CENTER, 120)
		"threats":
			for si in range(g.db.systems.size()):
				var mine: bool = g.galaxy.owner(si) == "player" or si == g.db.system_of(int(g.S.current))
				if not mine:
					continue
				var th: float = g.gsim.threat(si)
				if th > 0.5:
					txt(sys_screen(si) + Vector2(0, -18), "THREAT %d" % int(th), Color(1, 0.45, 0.35, a), 8, HORIZONTAL_ALIGNMENT_CENTER, 120)
				# hostile neighbours marked
				for j in g.db.systems[si].lanes:
					var o := str(gal().owner.get(str(int(j)), ""))
					if o != "" and float(gal().strength.get(str(int(j)), 0.0)) > 0.5 and g.galaxy.known(int(j)) >= 1 and g.factions.tier(o) in ["Hostile", "Unfriendly"]:
						var p1 := sys_screen(si)
						var p2 := sys_screen(int(j))
						var mid := p2.lerp(p1, 0.35)
						var dir := (p1 - p2).normalized()
						draw_colored_polygon(PackedVector2Array([mid + dir * 6.0, mid - dir * 3.0 + dir.orthogonal() * 4.0, mid - dir * 3.0 - dir.orthogonal() * 4.0]), Color(1, 0.3, 0.2, a))

func draw_shield(p: Vector2, a: float):
	draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -4), p + Vector2(4, -4), p + Vector2(4, 1), p + Vector2(0, 5), p + Vector2(-4, 1)]), Color(C_YOU, a))

func draw_fleets(a: float, t: float):
	for fl in gal().fleets:
		if g.galaxy.known(int(fl.from)) < 1 and g.galaxy.known(int(fl.to)) < 1:
			continue
		var col := owner_color(str(fl.fac))
		var p1 := sys_screen(int(fl.from))
		var p2 := sys_screen(int(fl.to))
		dashed(p1, p2, Color(col, 0.7 * a), 2.0, 3.0)
		var p := fleet_pos(fl)
		var dir := (p2 - p1).normalized()
		var n := dir.orthogonal()
		var arrow := PackedVector2Array([p + dir * 10.0, p - dir * 7.0 + n * 7.0, p - dir * 3.0, p - dir * 7.0 - n * 7.0])
		draw_colored_polygon(arrow, Color(0, 0, 0, 0.8 * a))
		draw_colored_polygon(PackedVector2Array([p + dir * 8.0, p - dir * 5.0 + n * 5.0, p - dir * 2.0, p - dir * 5.0 - n * 5.0]), Color(col.lightened(0.25), a))
		txt(p + Vector2(0, -12), "%s %d" % [owner_name(str(fl.fac)), int(fl.strength)], Color(col.lightened(0.35), a), 8, HORIZONTAL_ALIGNMENT_CENTER, 140)

func legend_items(ov: String) -> Array:
	match ov:
		"danger":
			var outd: Array = []
			for i in range(Tiers.COUNT):
				outd.append([Tiers.col_of(i), Tiers.name_of(i)])
			outd.append([Color(0.8, 0.85, 0.9), "Mission tiers posted in each system"])
			return outd
		"territory", "military":
			var out: Array = [[C_YOU, "You"]]
			for d in g.factions.DEFS:
				out.append([g.factions.color(d.key), str(d.short)])
			out.append([C_FREE, "Unclaimed"])
			if ov == "military":
				out.append([Color(0.8, 0.85, 0.9), "Circle = garrison strength, shield = your warships, arrow = fleet"])
			else:
				out.append([Color(0.8, 0.85, 0.9), "Double ring = protected home region, crown = capital"])
			return out
		"diplomacy":
			var out2: Array = [[Color("#8fe07a"), "Yours"]]
			for k in ["Hostile", "Unfriendly", "Neutral", "Friendly", "Trusted", "Honoured"]:
				out2.append([TIER_COLORS[k], k])
			return out2
		"trade":
			return [[Color("#ffc457"), "Junctions and free ports (+sale price)"], [Color(1.0, 0.78, 0.35), "Lane width = traffic through it"]]
		"resources":
			var out3: Array = []
			for r in range(6):
				out3.append([g.db.rarity_color(r), str(g.db.data.RARITY[r])])
			out3.append([Color(0.7, 0.75, 0.8), "Surveyed systems only"])
			return out3
		"industry":
			return [[Color("#8fe07a"), "Ore delivered per second and buildings, reached planets"]]
		"colonies":
			return [[C_YOU, "Arc = your share of ring sectors"], [C_YOU, "Dot = colony, square = hub"]]
		"fleets":
			var out4: Array = []
			for d in g.factions.DEFS:
				out4.append([g.factions.color(d.key), str(d.short) + " fleet"])
			out4.append([Color(0.8, 0.85, 0.9), "%d fleets in flight" % gal().fleets.size()])
			return out4
		"contested":
			return [[Color(1, 0.3, 0.2), "%d battles between factions" % gal().contested.size()], [Color(0.8, 0.85, 0.9), "Swords: attacker / defender colours"]]
		"threats":
			return [[Color(1, 0.3, 0.2), "Hostile strength next to your systems"], [Color(1, 0.3, 0.2), "Arrow = hostile neighbour"]]
	return []

func draw_legend(a: float, ov: String):
	var items := legend_items(ov)
	var x := 10.0
	var y := size.y - 12.0
	var h: float = g.ui.fs(8) + 8.0
	var tot := 0.0
	for it in items:
		tot += 16.0 + text_w(str(it[1])) + 14.0
	draw_rect(Rect2(Vector2(4, y - h + 2), Vector2(minf(size.x - 8, tot + 8), h)), Color(0.02, 0.03, 0.06, 0.8 * a))
	for it in items:
		draw_rect(Rect2(Vector2(x, y - 10), Vector2(9, 9)), Color(it[0], a))
		txt(Vector2(x + 14, y), str(it[1]), Color(0.82, 0.86, 0.92, a))
		x += 16.0 + text_w(str(it[1])) + 14.0

func draw_system(z: float):
	var s: Dictionary = g.db.systems[sys_sel]
	var c := size * 0.5
	var surveyed: bool = g.galaxy.known(sys_sel) >= 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.05, z))
	draw_circle(c, 18.0, Color(Color(s.star), z))
	draw_circle(c, 34.0, Color(Color(s.star), 0.2 * z))
	for pi in range(int(s.first), int(s.first) + int(s.count)):
		var k := pi - int(s.first)
		var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, int(s.count) - 1)
		var pts := PackedVector2Array()
		for j in range(49):
			var ang := j * TAU / 48.0
			pts.append(c + Vector2(cos(ang) * r * 1.35, sin(ang) * r * 0.75))
		draw_polyline(pts, Color(0.4, 0.5, 0.7, 0.25 * z), 1.0)
	for pi in range(int(s.first), int(s.first) + int(s.count)):
		var p := planet_screen(pi)
		if not surveyed:
			draw_circle(p, 14.0, Color(0.3, 0.35, 0.45, 0.6 * z))
			txt(p + Vector2(0, 5), "?", Color(0.9, 0.95, 1.0, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 20)
			continue
		var open: bool = g.progress.planet_open(pi)
		var w: Dictionary = g.S.worlds[pi]
		var tex := thumb(pi)
		draw_texture_rect(tex, Rect2(p - Vector2(20, 20), Vector2(40, 40)), false, Color(1, 1, 1, z if open else 0.35 * z))
		if pi == int(g.S.current):
			draw_arc(p, 26.0, 0, TAU, 24, Color(0.5, 1, 0.8, z), 2.0)
		if pi == planet_sel:
			draw_arc(p, 30.0, 0, TAU, 24, Color(1, 0.88, 0.54, z), 1.0)
		var clear: float = g.rocks.clearance(pi)
		txt(p + Vector2(0, 34), g.db.planets[pi].name, Color(1, 1, 1, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 140)
		if open or w.done:
			draw_rect(Rect2(p + Vector2(-20, 40), Vector2(40, 3)), Color(0.1, 0.15, 0.2, z))
			draw_rect(Rect2(p + Vector2(-20, 40), Vector2(40 * clear, 3)), Color(0.48, 0.88, 0.48, z))
			var units: int = w.units.size()
			if units > 0:
				txt(p + Vector2(22, -12), str(units) + "v", Color(0.46, 0.9, 0.8, z))
			if not w.structures.is_empty():
				txt(p + Vector2(22, 2), str(w.structures.size()) + "s", Color(0.75, 0.62, 0.97, z))
			var j := 0
			for r in g.db.planets[pi].resources:
				draw_rect(Rect2(p + Vector2(-20 + j * 6, 46), Vector2(4, 4)), Color(Color(g.db.res(int(r)).color), z))
				j += 1
		else:
			txt(p + Vector2(0, 50), "LOCKED", Color(1, 0.6, 0.5, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 100)
	if surveyed:
		draw_mission_planets(z)
	txt(Vector2(10, 18), str(s.name).to_upper() + "  •  " + g.galaxy.archetype_label(sys_sel).to_upper(), Color(0.85, 0.92, 1.0, z))
	txt(Vector2(10, 34), ("Scroll out for the galaxy" if surveyed else "Not surveyed: jump here to see its planets"), Color(0.55, 0.62, 0.72, z))
