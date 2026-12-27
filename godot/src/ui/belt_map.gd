extends "res://src/ui/map_board.gd"
## Map > Local: the space round the planet you're at. The real globe, the dust
## of its ring and every asteroid of the belt as the rock it is, drawn by the
## game's own renderers (bigger than life when you are far out, so you can see
## what they are made of). Fields are named by the ore they hold; pick an ore
## in the list and its rocks light up. Pins mark stations, your base, gates,
## landing zones, finds and jobs. A click sets a waypoint.
##   preload("res://src/ui/belt_map.gd").build(ui, body)

const Kit := preload("res://src/ui/ui_kit.gd")
const Page := preload("res://src/ui/page_kit.gd")
const SIDE := 292.0
const Stage := preload("res://src/ui/belt_stage.gd")
const BIN := 520.0              # side of the squares fields are gathered from
const FIELD_ROCKS := 9          # fewer than this is no field
const NEAR := 5200.0            # the stretch it opens on, world units across half the map
const TWIN := {"exchange": ["exchange", 9.0], "home": ["home", 10.0], "gate": ["galaxy", 7.0], "land": ["map", 6.0], "waypoint": ["map", 0.0]}
const POI := {"derelict": "salvage", "cache": "crate", "vein": "gem", "warwreck": "salvage", "deposit": "gem", "hideout": "backroom", "rift": "galaxy"}

static var ore := -1            # the ore picked out in the list
static var place := {}          # where you left the map: {wi, k}

var stage: Node2D             # the planet, dust, rocks and stations (belt_stage.gd)
var wi := 0
var ring := {}
var fields: Array = []          # [{p, r, n, ore, tops}]

static func build(ui, body: VBoxContainer):
	var g = ui.g
	var cs: Vector2 = ui.content_size()
	var narrow := cs.x < 760.0
	var here := int(g.S.current)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(Kit.text(ui, "title", str(g.db.planets[here].name).to_upper(), Color.WHITE))
	var sub: Label = ui.lbl("%s  ·  %s  ·  %s" % [str(g.db.systems[g.db.system_of(here)].name), str(g.db.planets[here].env.get("label", "")), g.rocks.belt_name(here)], 8, Style.DIM)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	body.add_child(head)
	var row: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var high := maxf(280.0, cs.y - 50.0)
	var view = load("res://src/ui/belt_map.gd").new(ui)
	view.custom_minimum_size = Vector2(cs.x - 12.0, high * 0.62) if narrow else Vector2(cs.x - SIDE - 26.0, high)
	row.add_child(view)
	row.add_child(view.side(SIDE if not narrow else cs.x - 12.0, high))

func _init(owner_ui):
	super(owner_ui)
	wi = int(g.S.current)
	ring = g.rocks.ring(wi)
	var out: float = float(ring.out) + 900.0
	span(Rect2(ring.c - Vector2(out, out), Vector2(out, out) * 2.0).expand(Vector2(0, 900)), 1.0)
	k_max = 0.55
	name_k = 0.05
	over = _over
	on_pick = _pick
	_gather()
	if g.vworld != null and not g.smoke:
		stage = Stage.new(g, wi)
		add_child(stage)
		move_child(stage, 0)
	_pin_all()
	# what hangs outside the ring (a criminal base, you) is on the map too
	for p in pins.map(func(q): return q.p) + [g.S.player]:
		if not rect.has_point(p) and (p as Vector2).distance_to(ring.c) < float(ring.out) * 3.0:
			rect = rect.expand(p).grow(600.0)

# ------------------------------------------------------------------- fields

## Where the rocks bunch up: squares of the belt with enough of them, joined
## to their neighbours, each named by the ore there is most of.
func _gather():
	var bins := {}
	for r in g.S.worlds[wi].rocks:
		bins.get_or_add(Vector2i(((r.p as Vector2) / BIN).floor()), []).append(r)
	var done := {}
	for b in bins:
		if done.has(b) or bins[b].size() < 4:
			continue
		var got: Array = []
		var next: Array = [b]
		done[b] = true
		while not next.is_empty():
			var q: Vector2i = next.pop_back()
			got.append_array(bins[q])
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not done.has(q + d) and bins.has(q + d) and bins[q + d].size() >= 4:
					done[q + d] = true
					next.append(q + d)
		if got.size() < FIELD_ROCKS:
			continue
		var c := Vector2.ZERO
		var amt := {}
		var all := 0
		for r in got:
			c += r.p
			amt[int(r.type)] = int(amt.get(int(r.type), 0)) + int(r.amount)
			all += int(r.amount)
		c /= got.size()
		var far := 0.0
		for r in got:
			far = maxf(far, c.distance_to(r.p))
		var tops: Array = amt.keys()
		tops.sort_custom(func(x, y): return amt[x] > amt[y])
		fields.append({"p": c, "r": far, "n": got.size(), "ore": all, "tops": tops.slice(0, 3)})
	fields.sort_custom(func(x, y): return x.ore > y.ore)

## What the belt holds: [[ore, amount]], most first.
func _ores() -> Array:
	var amt := {}
	for r in g.S.worlds[wi].rocks:
		amt[int(r.type)] = int(amt.get(int(r.type), 0)) + int(r.amount)
	var out: Array = amt.keys().map(func(i): return [i, amt[i]])
	out.sort_custom(func(x, y): return x[1] > y[1])
	return out

# ------------------------------------------------------------------ the pins

func _pin_all():
	var add := func(p: Vector2, name_: String, icon: String, col: Color, pri: float, big := false):
		pins.append({"p": p, "name": name_, "icon": icon, "col": col, "pri": pri, "big": big})
	var F := preload("res://src/ui/visor.gd").FarMarkers.KIND_COL as Dictionary
	for o in g.lightspeed.targets():
		var tw = TWIN.get(str(o.kind))
		if tw != null and str(o.kind) != "waypoint":
			add.call(o.p, str(o.name), tw[0], F.get(str(o.kind), Style.CYAN), tw[1], tw[1] >= 7.0)
	for poi in g.discoveries.shown(wi):
		add.call(poi.p, str(g.discoveries.KINDS[poi.kind].name), POI.get(str(poi.kind), "scan"), Color(g.discoveries.KINDS[poi.kind].col), 5.0)
	for f in g.junk.marks(wi):
		add.call(f.p, str(f.get("name", "Debris field")), "salvage", g.junk.COL, 4.0)
	for f in g.life.marks(wi):
		add.call(f.p, f.name, "drop", f.col, 5.0 if f.big else 4.5)
	for h in g.haunts.marks(wi):
		add.call(h.p, h.name, "scan", h.col, 5.5)
	for b in g.S.worlds[wi].structures:
		var d: Dictionary = g.db.struct_by_key[b.key]
		add.call(b.p, str(d.name), "industry", Color(d.color), 3.0)
	for j in g.marks.on_planet(wi):
		if j.p != null:
			var on: bool = str(j.key) == g.marks.tracked_key()
			add.call(j.p, str(j.title), "jobs", g.marks.MISSION if on else j.col, 12.0 if on else 6.0, on)
	var td: Dictionary = g.travel_events.trader.now
	if not td.is_empty() and int(td.wi) == wi:
		add.call(td.p, "Parked trader", "coin", g.travel_events.trader.COL, 8.0)
	for b in g.landing.bodies(wi):
		for st in g.landing.sites_on(b.key):
			var sp: Vector2 = g.landing.site_pos(str(st.key))
			if g.landing.beacons.known(st) and not pins.any(func(q): return (q.p as Vector2).distance_to(sp) < 60.0):
				add.call(sp, str(st.name), "map", g.landing.beacons.COLS.get(str(st.kind), Style.CYAN), 2.0)
	for r in g.S.worlds[wi].rocks:
		if r.has("layers"):
			add.call(r.p, str(r.get("name", "Formation")), "gem", Color("#f6e3a6"), 6.5, true)

func _pick(pin: Dictionary, p: Vector2):
	g.set_waypoint(pin.p if not pin.is_empty() else p)
	if not pin.is_empty() and str(pin.icon) != "map":
		g.waypoint = pin.p          # just there: only a landing site or open ground snaps to a site

# ------------------------------------------------------------------- drawing

func _process(dt: float):
	var first := _fit and size.x > 2.0
	super(dt)
	if _fit:
		return
	if first:
		look(g.S.player, float(place.k) if int(place.get("wi", -1)) == wi else maxf(whole(), size.x * 0.5 / NEAR), true)
	elif moved:
		place = {"wi": wi, "k": to_k}
	if stage == null:
		return
	stage.ore = ore
	stage.show_at(size, at, k, dt)

func _draw_ground():
	if _fit:
		return
	super()

func _over(ci: CanvasItem, b):
	var c := px(ring.c)
	for r in [float(ring["in"]), float(ring.out)]:
		ci.draw_arc(c, r * k, 0, TAU, 220, Color(Style.NEON, 0.35), 1.2, true)
	if stage == null:
		for r in g.S.worlds[wi].rocks:
			ci.draw_circle(px(r.p), 1.5, g.res_color(int(r.type)))
	# the picked ore: a light on each of its rocks
	if ore >= 0:
		var col: Color = g.res_color(ore).lerp(Color.WHITE, 0.25)
		var beat := 0.55 + 0.25 * sin(t * 3.0)
		for r in g.S.worlds[wi].rocks:
			if Stage.holds(r, ore):
				var q := px(r.p)
				if Rect2(Vector2.ZERO, size).has_point(q):
					if k < 0.09:        # far out: a spark each, or the rings run together
						ci.draw_circle(q, 4.2, Color(col, 0.22), true, -1.0, true)
						ci.draw_circle(q, 1.7, Color(col, 0.6 + beat * 0.5), true, -1.0, true)
						continue
					ci.draw_arc(q, Stage.grown(float(r.size), k) * k + 3.0, 0, TAU, 20, Color(col, beat), 1.6, true)
	for i in range(fields.size()):
		var f: Dictionary = fields[i]
		if ore >= 0 and not (f.tops as Array).has(ore):
			continue
		var wide: float = f.r * k
		if wide < 26.0 or wide > size.x * 0.9:
			continue
		var top: Dictionary = g.db.res(int(f.tops[0]))
		var col := Color(top.color).lerp(Color.WHITE, 0.35)
		caption(ci, f.p + Vector2(0, f.r + 14.0 / k), "%s field" % str(top.name), Color(col, 0.95), 0.9, "%s ore in %d rocks" % [g.fmt(float(f.ore)), int(f.n)])
	# your vehicles, by role
	var Roles: Dictionary = ui.Minimap.ROLE_COL
	var n := 0
	for u in g.S.worlds[wi].units:
		if float(u.get("transit", 0.0)) > 0.0:
			continue
		n += 1
		if n > 500:
			break
		ci.draw_circle(px(u.p), 2.6, Color(0, 0, 0, 0.7), true, -1.0, true)
		ci.draw_circle(px(u.p), 1.8, Color(Roles.get(g.fleet.role(u), "#ffffff")), true, -1.0, true)
	var ev: Dictionary = g.travel_events.ev if g.travel_events.active() else {}
	if not ev.is_empty() and str(ev.kind) != "ambush":
		var ec: Color = g.travel_events.COLORS.storm if str(ev.kind) == "storm" else g.travel_events.calls.col()
		if ev.has("r"):
			ci.draw_circle(px(ev.p), float(ev.r) * k, Color(ec, 0.14))
			ci.draw_arc(px(ev.p), float(ev.r) * k, 0, TAU, 60, Color(ec, 0.8), 1.5, true)
		ci.draw_circle(px(ev.p), 4.0 + sin(t * 5.0), ec, true, -1.0, true)
	if g.waypoint != null:
		b.run(ci, PackedVector2Array([g.S.player, g.waypoint]), Color("#7fe9ff"), 2.5)
		ci.draw_arc(px(g.waypoint), 9.0, 0, TAU, 28, Color.WHITE, 2.0, true)
	b.you(ci, g.S.player, float(g.S.facing))
	_ruler(ci)

## How far is far: a bar of round length, in the units the HUD counts in.
func _ruler(ci: CanvasItem):
	var step := 1000.0
	for s in [200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0]:
		step = s
		if s * k > 90.0:
			break
	var a := Vector2(16.0, size.y - 16.0)
	var e := a + Vector2(step * k, 0)
	for w in [[4.0, Color(0, 0, 0, 0.7)], [2.0, Color(1, 1, 1, 0.8)]]:
		ci.draw_line(a, e, w[1], w[0])
		ci.draw_line(a - Vector2(0, 5), a + Vector2(0, 5), w[1], w[0])
		ci.draw_line(e - Vector2(0, 5), e + Vector2(0, 5), w[1], w[0])
	ci.draw_string(ui.ui_bold, a - Vector2(0, 9), "%s km" % str(snappedf(step / 1000.0, 0.1)), HORIZONTAL_ALIGNMENT_LEFT, -1, ui.fs(8) - 2, Color(1, 1, 1, 0.85))

# ---------------------------------------------------------- beside the map

func side(w: float, high: float) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(w, 0)
	col.add_theme_constant_override("separation", 6)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	for e in [["Here", func(): look(g.S.player, size.x * 0.5 / NEAR); moved = true], ["Whole ring", func(): look(rect.get_center(), whole()); moved = true], ["Close up", func(): look(g.S.player, 0.3); moved = true]]:
		var b := Button.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", ui.fs(8))
		b.pressed.connect(e[1])
		bar.add_child(b)
	col.add_child(bar)
	var world_: Dictionary = g.S.worlds[wi]
	var tg := GridContainer.new()
	tg.columns = 3
	tg.add_theme_constant_override("h_separation", 4)
	tg.add_theme_constant_override("v_separation", 4)
	var wg = ui.w_galaxy
	tg.add_child(wg._tile("ROCKS", str(world_.rocks.size()), -1.0, Style.TEXT))
	tg.add_child(wg._tile("VEHICLES", str(world_.units.size()), -1.0, Style.CYAN))
	tg.add_child(wg._tile("ORE / S", str(snappedf(float(g.industry.flow_of(wi).r_delivered), 0.1)), -1.0, Style.GOLD))
	var si: int = g.db.system_of(wi)
	if g.get("authority") != null:
		var n: Dictionary = g.authority.numbers(si)
		tg.add_child(wg._tile("SECURITY", str(g.authority.level_name(si)), float(n.coverage) / 100.0, Style.CYAN))
		tg.add_child(wg._tile("CRIME", str(int(n.crime)), float(n.crime) / 100.0, Style.BAD))
		tg.add_child(wg._tile("DANGER", str(g.authority.danger_name(si)), -1.0, g.authority.danger_col(si)))
	col.add_child(tg)
	var tr: Dictionary = g.marks.tracked() if g.get("marks") != null else {}
	if not tr.is_empty():
		col.add_child(Kit.text(ui, "label", "Tracked mission", g.marks.MISSION))
		col.add_child(ui.wrap_lbl("%s\n%s" % [str(tr.title), g.marks.where_text(tr)], 8, Style.TEXT, w - 10.0))
	var ores := _ores()
	if ores.is_empty():
		col.add_child(ui.wrap_lbl("This planet has no asteroid belt.", 8, Style.DIM, w - 10.0))
	else:
		col.add_child(Kit.text(ui, "label", "Ore: pick to light up", Style.DIM))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in ores:
		list.add_child(_ore_row(int(o[0]), int(o[1]), float(ores[0][1]), w - 14.0))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(w, maxf(140.0, high - 262.0 - (70.0 if not tr.is_empty() else 0.0)))
	sc.add_child(list)
	col.add_child(sc)
	col.add_child(ui.btn("Logistics overlay: %s  %s" % ["on" if g.overlay else "off", g.controls.hotkey("overlay")], func(): g.overlay = not g.overlay, false, "Industry routes over the belt", 8))
	return col

func _ore_row(i: int, n: int, most: float, w: float) -> Button:
	var r: Dictionary = g.db.res(i)
	var on := ore == i
	var b: Button = ui.btn("", func(): ore = -1 if ore == i else i, false, "Light up every %s rock" % str(r.name).to_lower(), 8)
	b.custom_minimum_size = Vector2(w, 36)
	if on:
		b.add_theme_stylebox_override("normal", Kit.sheet(true))
		b.add_theme_stylebox_override("hover", Kit.sheet(true))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -10
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic: Control = Page.res_pic(g, i, 28.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(pic)
	var nm: Label = ui.lbl(str(r.name), 8, Color(str(r.color)).lerp(Color.WHITE, 0.45))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	var bar = ui.bar(54.0, 5.0, Color(str(r.color)).lerp(Color.WHITE, 0.15))
	bar.value = float(n) / most
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	h.add_child(ui.lbl(g.fmt(float(n)), 8, Style.DIM))
	b.add_child(h)
	return b
