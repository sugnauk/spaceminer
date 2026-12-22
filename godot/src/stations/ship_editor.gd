extends "res://src/stations/base_panels.gd".Workshop
## The holographic ship editor (home_base.gd, kinds "workshop"): a blueprint
## outline of each ship you own, its systems marked on the hull. Pick a system
## to see what is fitted and swap in a part you own; pick the guns, hull mods
## or (in a station you own) the paint. Q / E or the arrows turn to the next
## ship. Repairs are for the ship you fly.
##
## System parts (S.equipment) are one set that goes with you to whatever you
## fly, so they read the same on every hull; mods, guns and paint are each
## ship's own.
##
## hologram() is the same outline for the drafting table in the room.

const HoloHull := preload("res://shaders/holo_hull.gdshader")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Refit := preload("res://src/core/refit.gd")
const TEX := Vector2i(440, 220)
const PLAN_H := 270.0
const INK := Color("#5ce6ff")
## slot, name, icon, where it sits on the hull (0..1, nose to the right),
## row its tag is in (0 above, 1 below).
const MARKS := [
	["engine", "Engine", "ship", Vector2(0.14, 0.42), 0],
	["cooling", "Cooling", "canister", Vector2(0.30, 0.38), 0],
	["reactor", "Reactor", "module", Vector2(0.45, 0.44), 0],
	["weapon", "Mining tool", "gem", Vector2(0.70, 0.40), 0],
	["scanner", "Scanner", "map", Vector2(0.86, 0.48), 0],
	["aux", "Auxiliary", "chip", Vector2(0.24, 0.62), 1],
	["bay", "Drone bay", "fleet", Vector2(0.38, 0.62), 1],
	["cargo", "Hold", "crate", Vector2(0.52, 0.56), 1],
	["tractor", "Tractor", "ore", Vector2(0.66, 0.60), 1],
	["guns", "Guns", "combat", Vector2(0.78, 0.60), 1]]

## Shared by the page and the room's hologram.
class Blueprint:
	## Every ship you own, the one you fly first.
	static func ships(g) -> Array:
		var out: Array = [int(g.S.hull_id)]
		for i in g.S.hull_owned:
			if not out.has(int(i)):
				out.append(int(i))
		return out

	## The hull from straight above, nose to the right.
	static func outline(g, i: int) -> Texture2D:
		return g.vworld.thumb("vx_ship_" + str(g.db.hull(i).key), TEX, 0.0, Color(0, 0, 0, 1), 0.0, 1.04) if g.get("vworld") != null else null

	## Where the hull really is in its picture (0..1), read once it has been
	## drawn: the marks sit on it and the page zooms to it.
	static var found := {}
	static func bounds(tex: Texture2D, i: int) -> Rect2:
		if found.has(i):
			return found[i]
		var img: Image = tex.get_image() if tex != null else null
		var used := img.get_used_rect() if img != null and not img.is_empty() else Rect2i()
		if used.size.x < 8:
			return Rect2(0.1, 0.1, 0.8, 0.8)
		var s := Vector2(img.get_size())
		found[i] = Rect2(Vector2(used.position) / s, Vector2(used.size) / s)
		return found[i]

	static func ink_material() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = HoloHull
		return m

var hull := 0
var pick := "engine"
var plan: Plan
var fly_changed := false       # another ship flown: the gallery is laid out again on closing

func _init(game, r, m := "workshop"):
	hull = int(game.S.hull_id)
	var sp := spares(game)
	if not sp.is_empty():
		pick = str(sp.keys()[0])          # open on something you can change
	super(game, r, m)
	panel.custom_minimum_size.x = 620.0

func accent() -> Color:
	return INK

func icon_name() -> String:
	return "ship"

## Systems you own another part for: slot -> how many.
static func spares(game) -> Dictionary:
	var out := {}
	for m in MARKS:
		var cur := int(game.S.equipment.get(m[0], 0))
		var n: int = game.S.owned.get(m[0], []).filter(func(i): return int(i) != cur).size()
		if n > 0:
			out[m[0]] = n
	return out

# ------------------------------------------------------------ browsing

func kiosk_tabs() -> Array:
	return Blueprint.ships(g).map(func(i): return [str(i), str(g.db.hull(i).name)])

func kiosk_tab() -> String:
	return str(hull)

func pick_tab(id: String):
	hull = int(id)
	rebuild()

## A fleet's worth of tabs won't fit: the arrows by the name do it.
func build_tabs():
	tab_row.visible = false

func turn(d: int):
	var all: Array = Blueprint.ships(g)
	pick_tab(str(all[posmod(all.find(hull) + d, all.size())]))
	g.audio.play("tick", Vector2.ZERO)

func choose(k: String):
	pick = k
	rebuild()

func close():
	super()
	if fly_changed and room != null and room.has_method("relayout"):
		room.relayout.call_deferred()

# ------------------------------------------------------------- the page

func rebuild():
	clear()
	var h: Dictionary = g.db.hull(hull)
	var flown: bool = hull == int(g.S.hull_id)
	heading("SHIP EDITOR", "Pick a system on the hull to see what fits it")
	var nm := Kiosk.caps(g, str(h.name), Color.WHITE, 16)
	var sub: Label = g.ui.lbl("%s  ·  %s%s" % [str(h.brand), str(h.role), "  ·  the ship you fly" if flown else ""], 8, INK if flown else g.ui.C_DIM)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	for l in [nm, sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(l)
	var one: bool = Blueprint.ships(g).size() < 2
	row([g.ui.btn("<", func(): turn(-1), one, "Previous ship"), mid, g.ui.btn(">", func(): turn(1), one, "Next ship")])
	var same: bool = plan != null and is_instance_valid(plan) and plan.shown == hull
	plan = Plan.new(g, self)
	plan.quiet = same
	plan.custom_minimum_size.y = PLAN_H      # room for the parts under it without scrolling
	box.add_child(plan)
	var tabs := [["mods", "Hull mods"]]
	if mode == "all":
		tabs.append(["paint", "Paint"])
	var strip := HFlowContainer.new()
	for tb in tabs:
		var b: Button = g.ui.btn(tb[1], func(): choose(tb[0]), false, "", 8)
		b.add_theme_color_override("font_color", INK if pick == tb[0] else g.ui.C_DIM)
		strip.add_child(b)
	var sp := spares(g)
	if not sp.is_empty():
		strip.add_child(g.ui.lbl("  You own spares for:", 8, g.ui.C_DIM))
		for m in MARKS:
			if sp.has(m[0]):
				var k: String = m[0]
				var b2: Button = g.ui.btn("%s  %d" % [m[1], sp[k]], func(): choose(k), false, "Other parts you own for this system", 8)
				b2.add_theme_color_override("font_color", INK if pick == k else Color.WHITE)
				strip.add_child(b2)
	box.add_child(strip)
	match pick:
		"mods":
			mod_rows(hull)
		"paint":
			paint_rows(hull)
		"guns":
			gun_rows()
		_:
			part_rows(pick)
	if not flown:
		action("Fly the %s" % str(h.name), func():
			if g.select_hull(hull):
				g.notify("%s readied: board it in its bay" % str(h.name), Color("#8fe07a"))
			fly_changed = fly_changed or hull == int(g.S.hull_id)
			rebuild(), false, "", false)
	var rc: float = g.home.repair_cost()
	if rc > 0.0:
		action("Repair the %s: %s CR" % [str(g.db.hull(int(g.S.hull_id)).name), g.fmt(rc)], func():
			if g.home.repair():
				g.notify("Repaired in your own workshop", Color("#8fe07a"))
			rebuild(), float(g.S.credits) < rc)

func title(t: String, note: String):
	box.add_child(Kiosk.caps(g, t, INK))
	box.add_child(para(note, g.ui.C_DIM))

func part_rows(slot: String):
	var nm := slot
	for m in MARKS:
		if m[0] == slot:
			nm = m[1]
	title(nm, "Parts go with you to whichever ship you fly.")
	var cur := int(g.S.equipment.get(slot, 0))
	var list: Array = g.S.owned.get(slot, []).map(func(i): return int(i))
	if not list.has(cur):
		list.push_front(cur)
	for i in list:
		var e: Dictionary = g.db.eq(slot, i)
		var kids: Array = [Kiosk.caps(g, str(e.name) + ("  ·  fitted" if i == cur else ""), INK if i == cur else Color.WHITE), para(str(e.get("desc", "")), g.ui.C_DIM)]
		if i != cur:
			kids.append(Kiosk.stat_sheet(g, Kiosk.equipment_rows(g, slot, i)))
			kids.append(g.ui.btn("Fit it", func():
				if g.equip(slot, i):
					g.notify("Fitted: " + str(e.name), Color("#8fe07a"))
				rebuild()))
		box.add_child(plate(INK if i == cur else Color("#4a6a80"), kids))
	if list.size() < 2:
		box.add_child(para("You own no other part for this slot. Shipworks sell them, and the crafting bench makes some.", g.ui.C_DIM))

func gun_rows():
	title("Guns", "Each ship keeps its own guns. An Ordnance Depot fits new ones to the ship you fly.")
	var f: Array = g.sguns.fit(hull)
	if f.is_empty():
		box.add_child(para("This hull carries no guns.", g.ui.C_DIM))
	for i in range(f.size()):
		box.add_child(g.ui.lbl("Hardpoint %d:  %s" % [i + 1, str(g.sguns.t(str(f[i])).name)], 8, Color.WHITE))

func mod_rows(hi: int):
	title("Hull mods", "Built into this hull for good.")
	if not g.home.can_paint() and mode != "all":
		for mk in Refit.mods_of(g.S, hi):
			box.add_child(g.ui.lbl("✓ " + str(Refit.mod_def(mk).name), 8, INK))
		box.add_child(para("To fit more, build a paint and mods bay in the east wing (base planner, %s CR), or use a station's paint shop." % g.fmt(g.home.cost_of("paint")), g.ui.C_DIM))
		return
	mod_btns(hi)

# ------------------------------------------------------- the blueprint

## Ruled paper, the hull's outline and a tag for each system with a line to
## where it sits.
class Plan extends Control:
	const TAG := Vector2(110, 50)
	const GAP := 5.0
	var g
	var ed
	var shown := -1           # the hull on the page
	var pic: TextureRect
	var t0 := 0.0
	var seen := false
	var quiet := false        # same ship as before: no redraw sweep
	var used := Rect2(0.1, 0.1, 0.8, 0.8)      # the hull inside its picture
	var tags := {}            # slot -> Button

	func _init(game, e):
		g = game
		ed = e
		shown = ed.hull
		custom_minimum_size = Vector2(5 * TAG.x + 4 * GAP, 350)
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pic = TextureRect.new()
		pic.texture = Blueprint.outline(g, ed.hull)
		pic.material = Blueprint.ink_material()
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(pic)
		for m in ed.MARKS:
			var key: String = m[0]
			var on: bool = key == ed.pick
			var b: Button = g.ui.btn("", func(): ed.choose(key), false, "", 8)
			b.clip_contents = true
			var v := VBoxContainer.new()
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_theme_constant_override("separation", 0)
			v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
			for q in [[m[1], INK if on else g.ui.C_DIM], [fitted(key), Color.WHITE]]:
				var l: Label = g.ui.lbl(str(q[0]), 8, q[1])
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				v.add_child(l)
			b.add_child(v)
			add_child(b)
			tags[key] = b
		resized.connect(place)

	func fitted(key: String) -> String:
		if key == "guns":
			var n: int = g.sguns.fit(ed.hull).size()
			return "%d fitted" % n if n > 0 else "None"
		return ed.Kiosk.fitted_name(g, key)

	func hull_rect() -> Rect2:
		var room := Rect2(24, TAG.y + 22.0, size.x - 48.0, size.y - TAG.y * 2.0 - 44.0)
		var s := Vector2(TEX) * used.size
		s *= minf(room.size.x / s.x, room.size.y / s.y)
		return Rect2(room.get_center() - s * 0.5, s)

	func place():
		var r := hull_rect()
		pic.size = r.size / used.size
		pic.position = r.position - used.position * pic.size
		var w := (size.x - GAP * 4.0) / 5.0
		var n := [0, 0]
		for m in ed.MARKS:
			var b: Button = tags[m[0]]
			var rw: int = m[4]
			b.position = Vector2(n[rw] * (w + GAP), 0.0 if rw == 0 else size.y - TAG.y)
			b.size = Vector2(w, TAG.y)
			n[rw] += 1
		queue_redraw()

	func _process(dt: float):
		var ready_now: bool = Blueprint.found.has(ed.hull) or t0 > 0.1
		if ready_now and not seen:
			used = Blueprint.bounds(pic.texture, ed.hull)
			seen = Blueprint.found.has(ed.hull) or t0 > 0.5
			place()
		t0 += dt
		(pic.material as ShaderMaterial).set_shader_parameter("reveal", 1.0 if quiet else clampf(t0 / 0.7, 0.0, 1.0))
		queue_redraw()

	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.05, 0.08, 0.75))
		var x := fposmod(size.x * 0.5, 20.0)
		while x < size.x:
			draw_line(Vector2(x, 0), Vector2(x, size.y), Color(INK, 0.06), 1.0)
			x += 20.0
		var y := fposmod(size.y * 0.5, 20.0)
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(INK, 0.06), 1.0)
			y += 20.0
		var r := hull_rect()
		for m in ed.MARKS:
			var b: Button = tags[m[0]]
			var on: bool = m[0] == ed.pick
			var p: Vector2 = r.position + (m[3] as Vector2) * r.size
			var q := Vector2(b.position.x + b.size.x * 0.5, b.size.y if m[4] == 0 else b.position.y)
			var col := Color(1, 1, 1, 0.95) if on else Color(INK, 0.45)
			var knee := Vector2(p.x, q.y + (12.0 if m[4] == 0 else -12.0))
			draw_polyline(PackedVector2Array([q, Vector2(q.x, knee.y), knee, p]), col, 2.0 if on else 1.0)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), col, on, -1.0 if on else 1.0)
			if on:
				draw_arc(p, 11.0 + sin(t0 * 4.0) * 2.0, 0.0, TAU, 24, col, 1.5)

# --------------------------------------------------------- in the room

## The outline standing over the drafting table: a sprite that turns the
## page to your next ship every PAGE seconds, or shows the one being edited.
class Hologram extends Sprite2D:
	const PAGE := 7.0
	const WIDE := 132.0       # the hull's length on the table
	const TALL := 60.0
	var g
	var t := 0.0
	var hull := -1
	var fitted := false

	func _init(game):
		g = game
		material = Blueprint.ink_material()
		(material as ShaderMaterial).set_shader_parameter("edge", 6.0)      # it is drawn small
		(material as ShaderMaterial).set_shader_parameter("gain", 1.7)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func step(dt: float, at: Vector2, editing := -1):
		position = at
		var all: Array = Blueprint.ships(g)
		if hull < 0 or (editing < 0 and t > PAGE) or (editing >= 0 and editing != hull) or not all.has(hull):
			var i := all.find(hull)
			hull = editing if editing >= 0 else int(all[(i + 1) % all.size()])
			t = 0.0
			texture = Blueprint.outline(g, hull)
			fitted = false
		if not fitted and texture != null and (t > 0.1 or Blueprint.found.has(hull)):
			var b: Rect2 = Blueprint.bounds(texture, hull)
			fitted = Blueprint.found.has(hull) or t > 0.5
			var px: Vector2 = b.size * texture.get_size()
			scale = Vector2.ONE * minf(WIDE / px.x, TALL / px.y)
			offset = (Vector2(0.5, 0.5) - b.get_center()) * texture.get_size()
		t += dt
		# drawn tail to nose, and wiped the same way before the next
		(material as ShaderMaterial).set_shader_parameter("reveal", minf(clampf(t / 1.2, 0.0, 1.0), clampf((PAGE - t) / 0.5, 0.0, 1.0) if all.size() > 1 and editing < 0 else 1.0))
		self_modulate.a = 0.85 + 0.08 * sin(g.time * 7.0)
