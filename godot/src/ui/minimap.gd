extends Control
## The flight radar: the planet, its ring and the real rocks round you
## (ui/belt_stage.gd), station and structures, fleet vehicles by role,
## formations, the player and the waypoint. Click to set a waypoint
## (autopilot engages). The full map is Map > Local (ui/belt_map.gd).

const Stage := preload("res://src/ui/belt_stage.gd")

var g
var t := 0.0
var stage: Node2D
var inner: Control     # the map contents, clipped to the disc this node draws

const ROLE_COL := {"miner": "#76e4ca", "collector": "#6fbcff", "robot": "#f6a573", "transport": "#e1cf82", "minehauler": "#bc9ef9",
	"capital": "#f48389", "refiner": "#f3b778", "platform": "#b8f0ff"}

func _init(game):
	g = game
	custom_minimum_size = Vector2(176, 176)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Minimap: click to set a waypoint (autopilot). Q resumes autopilot."
	# everything inside is clipped to the smooth disc drawn in _draw
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	inner = Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.draw.connect(_draw_inner)
	add_child(inner)

## The picture under the marks, for the planet you're at.
func _picture(dt: float):
	if g.smoke or g.get("vworld") == null or g.get("planet_view") == null or g.planet_view.ring_rect == null:
		return
	var wi := int(g.S.current)
	if stage == null or stage.wi != wi or stage.rock_list != g.S.worlds[wi].rocks:
		if stage != null:
			stage.queue_free()
		stage = Stage.new(g, wi)
		stage.small = 0.72
		add_child(stage)
		move_child(stage, 0)
	stage.visible = is_visible_in_tree()
	if stage.visible:
		stage.show_at(size, focus(), scale_f(), dt)

func _process(dt):
	_picture(dt)
	t += dt
	if t > 0.1:
		t = 0.0
		queue_redraw()
		inner.queue_redraw()

func scale_f() -> float:
	# the map shows the station's stretch of ring: about the band width around it
	var rg: Dictionary = g.rocks.ring(int(g.S.current))
	return (size.x * 0.5 - 6.0) / (float(rg.w) + 900.0)

## The map follows the player, so it works anywhere in the (large) system.
func focus() -> Vector2:
	return Vector2(g.S.player)

func to_map(p: Vector2) -> Vector2:
	return size * 0.5 + (p - focus()) * (sc if sc > 0.0 else scale_f())

var sc := 0.0          # scale_f() while the map draws: every rock in the system asks

func _gui_input(e):
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		g.set_waypoint(focus() + (e.position - size * 0.5) / scale_f())
		accept_event()

func inside(p: Vector2) -> bool:
	return p.distance_to(size * 0.5) < size.x * 0.5 - 5.0

func _draw():
	var c := size * 0.5
	var R := size.x * 0.5 - 2.0
	draw_circle(c, R, Color(0.02, 0.04, 0.06, 0.97), true, -1.0, true)
	draw_arc(c, R, 0, TAU, 64, Color("#4b5768"), 2.0, true)
	# bezel ticks at the cardinal points, like the concept sheet gauges
	for k in range(4):
		var ang := k * PI / 2.0 - PI / 4.0
		draw_arc(c, R - 0.5, ang - 0.12, ang + 0.12, 8, Color("#dff2fa"), 3.0, true)

## The map itself, clipped to the disc: smooth planet and ring band, a soft
## asteroid heat map, and anti-aliased markers.
func _draw_inner():
	sc = scale_f()
	_draw_map()
	sc = 0.0

func _draw_map():
	var ci: Control = inner
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var c := size * 0.5
	var R := size.x * 0.5 - 2.0
	var magnetic: bool = g.db.planets[wi].env.has("magnetic") and not g.ship.st.get("shielded", false)
	var s := scale_f()
	var rg: Dictionary = g.rocks.ring(wi)
	var cc := to_map(rg.c)
	var rin := float(rg["in"]) * s
	var rout := float(rg.out) * s
	if cc.distance_to(c) < rout + R and cc.distance_to(c) > rin - R:
		for r in [rin, rout]:
			ci.draw_arc(cc, r, 0, TAU, 256, Color(0.35, 0.8, 0.95, 0.35), 1.0, true)
	if magnetic:          # a sensor storm: static over the picture
		for i in range(26):
			ci.draw_circle(c + Vector2.from_angle(randf() * TAU) * R * sqrt(randf()), randf_range(1.0, 4.0), Color(0.75, 0.8, 0.9, randf_range(0.08, 0.3)), true, -1.0, true)
	for r in w.rocks:
		if not inside(to_map(r.p)):
			continue
		if r.has("layers"):
			var p := to_map(r.p)
			ci.draw_arc(p, 5.0, 0, TAU, 16, Color("#f6e3a6"), 2.0, true)
		elif r.rare and (g.ship.st.get("reveal", false) or g.ship.spec("hunting") >= 2 or (g.ship.st.get("beacon", false) and g.S.player.distance_to(r.p) <= float(g.ship.st.scan))):
			ci.draw_circle(to_map(r.p), 1.6, Color("#f6e3a6"), true, -1.0, true)
	for o in w.ore:
		var p := to_map(o.p)
		if not inside(p):
			continue
		ci.draw_circle(p, 0.8, Color(g.db.res(int(o.type)).color), true, -1.0, true)
	var hub := to_map(Vector2.ZERO)
	if inside(hub):
		ci.draw_circle(hub, 3.2, Color("#75d8c2"), true, -1.0, true)
	else:
		# edge pointer back to the station
		var hp := c + (hub - c).normalized() * (R - 6.0)
		ci.draw_circle(hp, 3.0, Color("#75d8c2"), true, -1.0, true)
	# trade exchanges at their real size and shape: the body, tower and docks
	if g.get("exchange") != null:
		for xc in g.exchange.spots(wi):
			var xm := to_map(xc)
			var xr: float = g.exchange.RING_R * s
			if xm.distance_to(c) < R - xr * 0.5:
				for q in g.exchange.Shapes.SHAPES[g.exchange.shape(wi)].solid:
					ci.draw_circle(to_map(xc + Vector2(q[0], q[1])), maxf(1.5, float(q[2]) * s), Color("#f6e3a6"), true, -1.0, true)
				for pt in g.exchange.all_ports(wi):
					ci.draw_circle(to_map(pt.piece), maxf(1.5, 120.0 * s), Color("#f6e3a6"), true, -1.0, true)
	# motherships and war bases, at their real size
	for m in g.mothers.here(wi):
		for q in g.mothers.layout(str(m.model)).solid.slice(0, 24):
			var mq := to_map((m.p as Vector2) + Vector2(q[0], q[1]))
			if inside(mq):
				ci.draw_circle(mq, maxf(1.5, float(q[2]) * s), g.factions.color(str(m.fac)), true, -1.0, true)
	if g.fermata.here(wi):
		for q in g.fermata.bodies(wi).slice(0, 30):
			var fq := to_map(q[0])
			if inside(fq):
				ci.draw_circle(fq, maxf(1.5, float(q[1]) * s), g.fermata.COL, true, -1.0, true)
	for q in g.casino.space.bodies(wi).slice(0, 30):
		var cq := to_map(q[0])
		if inside(cq):
			ci.draw_circle(cq, maxf(1.5, float(q[1]) * s), g.casino.space.COL, true, -1.0, true)
	for m in g.yards.here(wi):
		for q in g.yards.layout(str(m.model)).solid.slice(0, 30):
			var yq := to_map((m.p as Vector2) + Vector2(q[0], q[1]))
			if inside(yq):
				ci.draw_circle(yq, maxf(1.5, float(q[2]) * s), g.yards.COL if m.open else Color(g.yards.COL, 0.45), true, -1.0, true)
	for m in g.dens.here(wi):
		if g.dens.found(str(m.id)):
			for q in g.dens.layout(str(m.model)).solid.slice(0, 24):
				var dq := to_map((m.p as Vector2) + Vector2(q[0], q[1]))
				if inside(dq):
					ci.draw_circle(dq, maxf(1.5, float(q[2]) * s), Color("#c2343a"), true, -1.0, true)
	for b in w.structures:
		if not inside(to_map(b.p)):
			continue
		ci.draw_circle(to_map(b.p), 2.2, Color(g.db.struct_by_key[b.key].color), true, -1.0, true)
	var n := 0
	for u in w.units:
		if float(u.get("transit", 0.0)) > 0.0:
			continue
		n += 1
		if n > 500:
			break
		var role: String = g.fleet.role(u)
		var p := to_map(u.p)
		if not inside(p):
			continue
		var sz := 2.0 if role in ["capital", "platform"] else 1.0
		ci.draw_circle(p, sz * 0.5 + 0.6, Color(ROLE_COL.get(role, "#ffffff")), true, -1.0, true)
	# open points of interest: hollow diamonds, edge pips when off the map
	for poi in g.discoveries.shown(wi):
		var q := to_map(poi.p)
		var pc2 := Color(g.discoveries.KINDS[poi.kind].col)
		if not inside(q):
			q = c + (q - c).normalized() * (R - 5.0)
			pc2.a = 0.55
		ci.draw_polyline(PackedVector2Array([q + Vector2(0, -3), q + Vector2(3, 0), q + Vector2(0, 3), q + Vector2(-3, 0), q + Vector2(0, -3)]), pc2, 1.0, true)
	g.watch.draw_map(self, wi)
	# charted debris fields (orbit_junk.gd): small hollow squares
	for f in g.junk.marks(wi):
		var fq := to_map(f.p)
		if inside(fq):
			ci.draw_rect(Rect2(fq - Vector2(2, 2), Vector2(4, 4)), g.junk.COL, false, 1.0)
	# herds whose trail you have (flight/space_life.gd): a small fish, big for a giant
	for f in g.life.marks(wi):
		var fq := to_map(f.p)
		if inside(fq):
			var fk := 1.7 if f.big else 1.0
			ci.draw_circle(fq, 1.8 * fk, f.col, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([fq + Vector2(-1.2, 0) * fk, fq + Vector2(-4.2, -2.2) * fk, fq + Vector2(-4.2, 2.2) * fk]), f.col)
	# the Chain, once you have met it (flight/drifter.gd): a ring
	for p in g.drifter.marks(wi):
		var dq := to_map(p)
		if inside(dq):
			ci.draw_arc(dq, 3.2, 0.6, TAU, 14, g.drifter.COL, 1.4, true)
	# giants whose homes in space you have found (careers/haunts.gd): a ring round a dot
	for h in g.haunts.marks(wi):
		var hq := to_map(h.p)
		if inside(hq):
			ci.draw_arc(hq, 3.8, 0.0, TAU, 18, h.col, 1.3, true)
			ci.draw_circle(hq, 1.3, h.col, true, -1.0, true)
	# gentle animals you have seen (flight/gentle.gd): a small open ring
	for f in g.gentle.marks(wi):
		var gq := to_map(f.p)
		if inside(gq):
			ci.draw_arc(gq, 2.4, 0, TAU, 12, f.col, 1.2, true)
	# active jobs (every board): diamonds, edge pips when off the map; the
	# tracked one is bigger, pulses and has a line from you (mission_marks.gd)
	var MM = preload("res://src/ui/mission_marks.gd")
	var tk: String = g.marks.tracked_key()
	var mk := maxf(1.0, size.x / 176.0)     # the Local tab shows this map much bigger
	var tr: Dictionary = {}
	for js in g.marks.on_planet(wi):
		if js.p == null:
			continue
		if str(js.key) == tk:
			tr = js
			continue
		var jq := to_map(js.p)
		var jc: Color = js.col
		if not inside(jq):
			jq = c + (jq - c).normalized() * (R - 5.0)
			jc.a = 0.6
		MM.diamond(ci, jq, 3.5 * mk, jc, true, 1.0)
	if not tr.is_empty():
		var tq := to_map(tr.p)
		var pl := to_map(g.S.player)
		var off := not inside(tq)
		if off:
			tq = c + (tq - c).normalized() * (R - 6.0)
		if inside(pl):
			ci.draw_line(pl, tq, Color(MM.MISSION, 0.35), 1.0)
		var pulse := 1.0 + 0.5 * sin(g.time * 5.0)
		MM.diamond(ci, tq, (5.0 + pulse) * mk, Color(MM.MISSION, 0.75 if off else 1.0), false, 1.5)
		MM.diamond(ci, tq, 2.0 * mk, MM.MISSION, true, 1.0)
	else:
		var tt: Dictionary = g.marks.tracked()
		if not tt.is_empty() and int(tt.wi) != wi:
			# tracked job on another planet: say where along the bottom of the disc
			var nm := str(g.db.planets[int(tt.wi)].name).to_upper()
			ci.draw_string(g.ui.ui_bold, Vector2(0, size.y - 18), "MISSION: " + nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(MM.MISSION, 0.9))
	var trd: Dictionary = g.travel_events.trader.now      # parked for a few minutes (flight/trader.gd)
	if not trd.is_empty() and int(trd.wi) == wi:
		var tq2 := to_map(trd.p)
		if not inside(tq2):
			tq2 = c + (tq2 - c).normalized() * (R - 5.0)
		MM.diamond(ci, tq2, 3.0 * mk, g.travel_events.trader.COL, true, 1.0)
	# a call for help or a storm on its way (flight/travel_events.gd)
	var tev: Dictionary = g.travel_events.ev if g.travel_events.active() else {}
	if not tev.is_empty() and str(tev.kind) != "ambush":
		var ep := to_map(tev.p)
		var ecol: Color = g.travel_events.COLORS.storm if str(tev.kind) == "storm" else g.travel_events.calls.col()
		if tev.has("r"):
			ci.draw_arc(ep, float(tev.r) * s, 0, TAU, 40, Color(ecol, 0.8), 1.5, true)
		if not inside(ep):
			ep = c + (ep - c).normalized() * (R - 5.0)
		ci.draw_circle(ep, (2.6 + sin(g.time * 5.0)) * mk, ecol, true, -1.0, true)
	# landing sites on this planet and its moons (planets/site_beacons.gd)
	for b in g.landing.bodies(wi):
		for st in g.landing.sites_on(b.key):
			var sq := to_map(g.landing.site_pos(str(st.key)))
			if g.landing.beacons.known(st) and inside(sq):
				ci.draw_circle(sq, 2.2 * mk, g.landing.beacons.COLS.get(str(st.kind), Color("#7fd3ff")), true, -1.0, true)
	if g.waypoint != null:
		var wp := to_map(g.waypoint)
		ci.draw_arc(wp, 4.0, 0, TAU, 16, Color("#f6e3a6"), 1.5, true)
	# v0.68: lightspeed targets past the disc's edge are pinned on the rim
	var ls = g.get("lightspeed")
	if ls != null:
		var FM = preload("res://src/ui/visor.gd").FarMarkers
		for o in ls.targets():
			var mp := to_map(o.p)
			if inside(mp):
				continue
			var dir := (mp - c).normalized()
			var e := c + dir * (size.x * 0.5 - 9.0)
			var col: Color = FM.KIND_COL.get(str(o.kind), Color("#56d8ff"))
			ci.draw_colored_polygon(PackedVector2Array([e + dir * 4.0, e - dir * 3.0 + dir.orthogonal() * 3.5, e - dir * 3.0 - dir.orthogonal() * 3.5]), Color(col, 0.85))
	var pp := to_map(g.S.player)
	if not inside(pp):
		pp = c + (pp - c).normalized() * (size.x * 0.5 - 7.0)
	var f := float(g.S.facing)
	var tri := PackedVector2Array([pp + Vector2.from_angle(f) * 6.0, pp + Vector2.from_angle(f + 2.5) * 4.0, pp + Vector2.from_angle(f - 2.5) * 4.0])
	ci.draw_colored_polygon(tri, Color.WHITE)
	if magnetic:
		ci.draw_string(g.ui.ui_bold, Vector2(8, size.y - 6), "SENSOR STORM", HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(8), Color(1, 0.6, 0.6, 0.6 + 0.4 * sin(g.time * 6)))
