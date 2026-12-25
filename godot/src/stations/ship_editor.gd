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
## The hull is the live model of holo_ship.gd, which also stands over the
## projector in the room: drag to turn it, click a mark on it (or its
## tag) to open that system.

const Holo := preload("res://src/stations/holo_ship.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Refit := preload("res://src/core/refit.gd")
const INK := Color("#5ce6ff")
## slot, name, icon, row its tag is in (0 above, 1 below). Where it sits on
## the hull: holo_ship.gd Rig.spot().
const MARKS := [
	["engine", "Engine", "ship", 0],
	["cooling", "Cooling", "canister", 0],
	["reactor", "Reactor", "module", 0],
	["weapon", "Mining tool", "gem", 0],
	["scanner", "Scanner", "map", 0],
	["aux", "Auxiliary", "chip", 1],
	["bay", "Drone bay", "fleet", 1],
	["cargo", "Hold", "crate", 1],
	["tractor", "Tractor", "ore", 1],
	["guns", "Guns", "combat", 1]]

## The marks of a hull: a ship that can't mine has no mining tool to change.
static func marks_of(game, hi: int) -> Array:
	return MARKS if game.db.mines(hi) else MARKS.filter(func(m): return m[0] != "weapon")

func marks() -> Array:
	return marks_of(g, hull)

var hull := 0
var pick := "engine"
var plan: Plan
var rig                          # the hull on its turntable (holo_ship.gd Rig)
var bit                          # the picked system's part on another
var fly_changed := false       # another ship flown: the gallery is laid out again on closing
var free_yaw := false            # turned by hand: it stays there until you pick a system
var built := 0.0                 # how long this ship has been on the page

func _init(game, r, m := "workshop"):
	hull = int(game.S.hull_id)
	var sp := spares(game)
	if not sp.is_empty():
		pick = str(sp.keys()[0])          # open on something you can change
	rig = Holo.Rig.new(game, Vector2i(860, 310))
	rig.yaw = -0.45
	rig.snug = true
	bit = Holo.Rig.new(game, Vector2i(150, 130))
	bit.tilt = 1.0
	bit.snug = true
	super(game, r, m)
	add_child(rig)
	add_child(bit)
	panel.custom_minimum_size.x = 620.0

func accent() -> Color:
	return INK

func icon_name() -> String:
	return "ship"

## Systems you own another part for: slot -> how many.
static func spares(game) -> Dictionary:
	var out := {}
	for m in marks_of(game, int(game.S.hull_id)):
		var cur := int(game.S.equipment.get(m[0], 0))
		var n: int = game.S.owned.get(m[0], []).filter(func(i): return int(i) != cur).size()
		if n > 0:
			out[m[0]] = n
	return out

# ------------------------------------------------------------ browsing

func kiosk_tabs() -> Array:
	return Holo.Kit.ships(g).map(func(i): return [str(i), str(g.db.hull(i).name)])

func kiosk_tab() -> String:
	return str(hull)

func pick_tab(id: String):
	hull = int(id)
	if pick == "weapon" and not g.db.mines(hull):
		pick = "engine"
	rebuild()

## A fleet's worth of tabs won't fit: the arrows by the name do it.
func build_tabs():
	tab_row.visible = false

func turn(d: int):
	var all: Array = Holo.Kit.ships(g)
	pick_tab(str(all[posmod(all.find(hull) + d, all.size())]))
	g.audio.play("tick", Vector2.ZERO)

func choose(k: String):
	pick = k
	free_yaw = false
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
	heading("SHIP EDITOR", "Click a system on the hull to see what fits it; drag to turn the ship")
	var nm := Kiosk.caps(g, str(h.name), Color.WHITE, 16)
	var sub: Label = g.ui.lbl("%s  ·  %s%s" % [str(h.brand), str(h.role), "  ·  the ship you fly" if flown else ""], 8, INK if flown else g.ui.C_DIM)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 0)
	for l in [nm, sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(l)
	var one: bool = Holo.Kit.ships(g).size() < 2
	row([g.ui.btn("<", func(): turn(-1), one, "Previous ship"), mid, g.ui.btn(">", func(): turn(1), one, "Next ship")])
	if rig.hull != hull:
		rig.show_hull(hull)
		built = 0.0
	plan = Plan.new(g, self)
	box.add_child(plan)
	var tabs := [["mods", "Upgrades and mods"]]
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
		for m in marks():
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
	for m in marks():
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
	title("Upgrades", "Marks fitted to this ship. Outfitters at a station sell the next one for the ship you fly.")
	for u in g.db.data.UP:
		if u.has("ship") and (g.db.mines(hi) or not str(u.key) in g.ups.MINING):
			var n: int = g.ups.level(str(u.key), hi)
			box.add_child(g.ui.lbl("%s:  mark %d of %d" % [str(u.name), n, int(u.max)], 8, INK if n > 0 else Color.WHITE))
	title("Hull mods", "Built into this hull for good. Craft them at a crafting bench.")
	var mods: Array = Refit.mods_of(g.S, hi)
	for mk in mods:
		box.add_child(g.ui.lbl("✓ " + str(Refit.mod_def(str(mk)).name), 8, INK))
	if mods.is_empty():
		box.add_child(para("None from the shops on this ship.", g.ui.C_DIM))
	var works: Dictionary = Refit.works_of(g.S, hi)
	if not works.have.is_empty():
		title("Built in by an earlier owner", "From the auction. %d work at once: pick them on the Wristlink's ship page." % Refit.WORKS_ON if works.have.size() > Refit.WORKS_ON else "From the auction. They stay with this hull.")
		for k in works.on:
			box.add_child(g.ui.lbl("✓ " + Refit.works_line(str(k)), 8, INK))

# ------------------------------------------------------- the blueprint

## The hull on its turntable, a mark on each system and a tag for it with a
## line between them. It swings the picked system round to face you.
class Plan extends Control:
	const TAG := Vector2(110, 50)
	const GAP := 5.0
	const BUILD := 0.9
	const REACH := 15.0       # how near a mark a click counts
	var g
	var ed
	var under: Control        # the page's ground, below the hull
	var pic: TextureRect
	var part: TextureRect
	var tags := {}            # slot -> Button
	var t0 := 0.0
	var hover := ""           # the mark under the pointer
	var press := Vector2.INF
	var dragging := false

	func _init(game, e):
		g = game
		ed = e
		custom_minimum_size = Vector2(5 * TAG.x + 4 * GAP, 350)
		clip_contents = true
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		under = Control.new()
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		under.show_behind_parent = true
		under.draw.connect(draw_under)
		add_child(under)
		pic = picture(ed.rig, Holo.INK, 0.6)
		part = picture(ed.bit, Holo.PALE, 0.75)
		part.visible = Holo.Kit.part_model(ed.pick) != ""
		if part.visible:
			ed.bit.show_model(Holo.Kit.part_model(ed.pick))
		for m in ed.marks():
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

	func picture(rig, col: Color, body: float) -> TextureRect:
		var p := TextureRect.new()
		p.texture = rig.get_texture()
		p.material = Holo.Kit.ink_material(col, body)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		p.show_behind_parent = true       # the marks and lines go over it
		add_child(p)
		return p

	func fitted(key: String) -> String:
		if key == "guns":
			var n: int = g.sguns.fit(ed.hull).size()
			return "%d fitted" % n if n > 0 else "None"
		return ed.Kiosk.fitted_name(g, key)

	func place():
		pic.position = Vector2(16, TAG.y + 14.0)
		pic.size = Vector2(size.x - 32.0, size.y - TAG.y * 2.0 - 28.0)
		ed.rig.resize(Vector2i((pic.size * 1.5).max(Vector2(64, 64))))
		part.size = Vector2(86, 74)
		part.position = Vector2(size.x - 96.0, size.y - TAG.y - 100.0)
		var w := (size.x - GAP * 4.0) / 5.0
		var n := [0, 0]
		for m in ed.marks():
			var b: Button = tags[m[0]]
			var rw: int = m[3]
			b.position = Vector2(n[rw] * (w + GAP), 0.0 if rw == 0 else size.y - TAG.y)
			b.size = Vector2(w, TAG.y)
			n[rw] += 1
		queue_redraw()

	## A point of the hull on the page.
	func on_page(p: Vector3) -> Vector2:
		return pic.position + ed.rig.pin(p) * pic.size / Vector2(ed.rig.size)

	func mark(slot: String) -> Vector2:
		return on_page(ed.rig.spot(slot))

	func mark_at(p: Vector2) -> String:
		var best := ""
		var near := REACH
		for m in ed.marks():
			var d := mark(m[0]).distance_to(p)
			if d < near:
				near = d
				best = m[0]
		return best

	func _gui_input(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				press = e.position
				dragging = false
			elif press != Vector2.INF:
				press = Vector2.INF
				var k := mark_at(e.position) if not dragging else ""
				if k != "":
					ed.choose.call_deferred(k)
			accept_event()
		elif e is InputEventMouseMotion:
			if press != Vector2.INF:
				if dragging or e.position.distance_to(press) > 5.0:
					dragging = true
					ed.free_yaw = true
					ed.rig.yaw -= e.relative.x * 0.012
			hover = mark_at(e.position) if not dragging else ""
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover != "" else Control.CURSOR_DRAG

	func _process(dt: float):
		t0 += dt
		ed.built += dt
		var rig = ed.rig
		var k := clampf(ed.built / BUILD, 0.0, 1.0)
		rig.cut = k * k * (3.0 - 2.0 * k)
		rig.bare = k < 1.0
		rig.drop = pow(1.0 - clampf((ed.built - BUILD) / 0.5, 0.0, 1.0), 2.0) * 60.0
		if not ed.free_yaw:
			# the picked system comes round to the near side; it sways a little
			var at: Vector3 = rig.spot(ed.pick)
			var to := (0.55 if at.x > 0.0 else -0.55) + sin(ed.built * 0.5) * 0.16
			rig.yaw = lerp_angle(rig.yaw, to, 1.0 - exp(-dt * 3.0))
		rig.step(dt)
		if part.visible:
			ed.bit.yaw += dt * 1.0
			ed.bit.step(dt)
		queue_redraw()
		under.queue_redraw()

	## Dark glass and the ring of light the ship turns on.
	func draw_under():
		under.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.05, 0.08, 0.75))
		var r: float = ed.rig.dim.x * 0.52 * ed.rig.fit * pic.size.x / float(ed.rig.size.x)
		Holo.Kit.ring(under, on_page(Vector3.ZERO) + Vector2(0, 8), r, ed.rig.squash(), t0, 0.8)

	func _draw():
		for m in ed.marks():
			var b: Button = tags[m[0]]
			var on: bool = m[0] == ed.pick
			var hot: bool = m[0] == hover
			var p := mark(m[0])
			var q := Vector2(b.position.x + b.size.x * 0.5, b.size.y if m[3] == 0 else b.position.y)
			var col := Color(1, 1, 1, 0.95) if on or hot else Color(INK, 0.4)
			var knee := Vector2(p.x, q.y + (12.0 if m[3] == 0 else -12.0))
			draw_polyline(PackedVector2Array([q, Vector2(q.x, knee.y), knee, p]), col, 2.0 if on else 1.0)
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.0, 0.08, 0.12, 0.8))
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(1, 1, 1, 0.95) if on or hot else INK, on, -1.0 if on else 1.5)
			if on:
				draw_arc(p, 12.0 + sin(t0 * 4.0) * 2.0, 0.0, TAU, 24, col, 1.5)
		if part.visible:
			var f := Rect2(part.position, part.size).grow(2.0)
			for c in [[f.position, Vector2(1, 1)], [Vector2(f.end.x, f.position.y), Vector2(-1, 1)], [f.end, Vector2(-1, -1)], [Vector2(f.position.x, f.end.y), Vector2(1, -1)]]:
				draw_line(c[0], c[0] + Vector2(10.0 * c[1].x, 0), Color(INK, 0.7), 1.0)
				draw_line(c[0], c[0] + Vector2(0, 10.0 * c[1].y), Color(INK, 0.7), 1.0)
