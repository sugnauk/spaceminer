extends RefCounted
## The ship workshop's hologram (home_base.gd service_bay(), ship_editor.gd):
## your own ship as a live voxel model, turning in the light of the table.
##   Rig       the model on its turntable, drawn into a small picture;
##             pin() says where any point of the hull is in that picture
##   Hologram  what stands over the table: the ship is laid down slice by
##             slice under a scanning frame, its guns, radiators and mast
##             drop into place, its fitted parts lift out one at a time, then
##             it breaks up for the next ship you own
## Both only draw; what is fitted is read from the save.

const HoloHull := preload("res://shaders/holo_hull.gdshader")
const Voxel := preload("res://src/art/voxel.gd")
const HullFit := preload("res://src/art/hull_fit.gd")
const ShopItems := preload("res://src/stations/shop_items.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const INK := Color("#5ce6ff")
const PALE := Color("#d8f8ff")
## Where a system sits when the hull has no mount for it: along the length
## and across the beam (0..1, nose at 1), and how far up.
const SPOTS := {"engine": Vector3(0.12, 0.5, 0.4), "cooling": Vector3(0.30, 0.3, 0.5), "reactor": Vector3(0.50, 0.36, 0.6),
	"weapon": Vector3(0.90, 0.5, 0.35), "scanner": Vector3(0.74, 0.5, 0.6), "aux": Vector3(0.26, 0.66, 0.5),
	"bay": Vector3(0.40, 0.72, 0.4), "cargo": Vector3(0.52, 0.70, 0.45), "tractor": Vector3(0.66, 0.52, 0.3),
	"guns": Vector3(0.78, 0.66, 0.45)}
## The mount a system shows at, where the hull has one: [anchor, which].
const MOUNTS := {"cooling": [["fit_rad", 0]], "scanner": [["fit_dish", 0]], "guns": [["fit_gun", 0], ["fit_turret", 0], ["muzzle", -1]]}

## Shared by the page and the room.
class Kit:
	static func ink_material(col := INK, body := 0.55, deep := 0.0) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = HoloHull
		m.set_shader_parameter("ink", col)
		m.set_shader_parameter("body", body)
		m.set_shader_parameter("deep", deep)
		return m

	## Every ship you own, the one you fly first.
	static func ships(g) -> Array:
		var out: Array = [int(g.S.hull_id)]
		for i in g.S.hull_owned:
			if not out.has(int(i)):
				out.append(int(i))
		return out

	## The model of the part in a slot, "" for one with none to show.
	static func part_model(slot: String) -> String:
		return ShopItems.PART + str(ShopItems.SLOT_PART[slot]) if ShopItems.SLOT_PART.has(slot) else ""

	## A flat ring of light on the table or the page: a circle seen at the
	## model's angle, with ticks that turn.
	static func ring(ci: CanvasItem, c: Vector2, r: float, squash: float, t: float, a := 1.0, w := 1.0):
		for k in [[1.0, 0.55], [0.86, 0.25]]:
			var pts := PackedVector2Array()
			for i in range(65):
				pts.append(c + Vector2.from_angle(TAU * i / 64.0) * Vector2(1.0, squash) * r * float(k[0]))
			ci.draw_polyline(pts, Color(INK, float(k[1]) * a), w)
		for i in range(36):
			var d := Vector2.from_angle(TAU * i / 36.0 + t * 0.35) * Vector2(1.0, squash)
			ci.draw_line(c + d * r * (0.90 if i % 3 else 0.86), c + d * r * 0.98, Color(INK, (0.8 if i % 9 == 0 else 0.35) * a), w * (2.0 if i % 9 == 0 else 1.0))
		for i in range(3):          # arcs running the other way
			var pts := PackedVector2Array()
			for j in range(9):
				pts.append(c + Vector2.from_angle(-t * 0.6 + TAU * i / 3.0 + j * 0.07) * Vector2(1.0, squash) * r * 1.08)
			ci.draw_polyline(pts, Color(PALE, 0.6 * a), w * 1.5)

class Rig extends SubViewport:
	const FRAME := 1.0 / 30.0    # the model is drawn anew this often
	var g
	var vox
	var model := ""
	var hull := -1               # index of the ship on it, -1 for a part
	var yaw := 0.0
	var tilt := 1.1              # tan of the camera's angle from straight down
	var cut := 1.0               # how much of it is laid down, keel to top
	var drop := 0.0              # its fittings, this far above their mounts
	var bare := false            # no fittings yet
	var t := 0.0
	var wait := 0.0
	var dim := Vector3(100, 60, 30)      # length, beam and height, world units
	var fit := 1.0               # picture pixels to a world unit
	var snug := false            # fill the picture at this turn, not at every turn
	var foot := Vector2.ZERO     # where the turntable's middle is in the picture

	func _init(game, px: Vector2i):
		g = game
		transparent_bg = true
		disable_3d = true
		size = px
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		vox = Voxel.new(null)
		if g.get("vworld") != null:
			vox.material = g.vworld.layer.material.duplicate()
		vox.draw_fn = paint
		add_child(vox)

	func show_hull(i: int):
		hull = i
		show_model("vx_ship_" + str(g.db.hull(i).key))

	func show_model(nm: String):
		model = nm
		var s = vox.sprite(nm)
		if s != null:
			var f := float(s.get("fine", 1.0)) * Voxel.VOXEL
			dim = Vector3(float(s.w), float(s.h), float(s.get("depth", 32))) * f
		wait = 0.0
		frame()

	## Fit the picture round the model at any turn, so it never changes size
	## (snug: as big as it goes the way it is turned now).
	func frame():
		var cs := 1.0 / sqrt(1.0 + tilt * tilt)
		var sn := tilt * cs
		var r := maxf(dim.x, dim.y) * 0.53
		var half := Vector2(r, r)
		if snug:
			var d := Vector2(dim.x, dim.y) * 0.53
			half = Vector2(Vector2(d.x * cos(yaw), d.y * sin(yaw)).length(), Vector2(d.x * sin(yaw), d.y * cos(yaw)).length())
		fit = minf(size.x / (2.0 * half.x), size.y / (2.0 * half.y * cs + dim.z * sn))
		foot = Vector2(size) * 0.5 + Vector2(0, dim.z * sn * 0.5 * fit)
		vox.view_tan = tilt
		vox.scale = Vector2(fit, fit * cs)
		vox.position = foot

	func resize(px: Vector2i):
		if px != size:
			size = px
			wait = 0.0
			frame()

	## A point of the model (world units from its middle, z up) in the picture.
	func pin(p: Vector3) -> Vector2:
		var q := Vector2(p.x, p.y).rotated(yaw)
		var cs := 1.0 / sqrt(1.0 + tilt * tilt)
		return foot + Vector2(q.x, q.y * cs - p.z * tilt * cs) * fit

	func squash() -> float:
		return 1.0 / sqrt(1.0 + tilt * tilt)

	## Where a system sits on this hull.
	func spot(slot: String) -> Vector3:
		var s = vox.sprite(model)
		for m in MOUNTS.get(slot, []):
			var at: Array = s.anchors.get(m[0], []) if s != null else []
			if not at.is_empty():
				var a: Array = at[m[1]]
				return Vector3(a[0], a[1], float(a[2]) if a.size() > 2 else dim.z * 0.4)
		var u: Vector3 = SPOTS.get(slot, Vector3(0.5, 0.5, 0.5))
		return Vector3((u.x - 0.5) * dim.x, (u.y - 0.5) * dim.y, u.z * dim.z)

	func step(dt: float):
		t += dt
		wait -= dt
		if wait <= 0.0 and model != "":
			wait = FRAME
			if snug:
				frame()
			vox.queue_redraw()
			render_target_update_mode = SubViewport.UPDATE_ONCE

	func paint(v):
		if model == "" or not v.has_sprite(model):
			return
		var tint := Color(0, 0, 0, 1)
		var low := 0.0
		if hull < 0:
			low = -float(v.sprite(model).get("base", 0)) * Voxel.VOXEL * float(v.sprite(model).get("fine", 1.0))
		HullFit.Parts.put_hull(v, model, Vector2.ZERO, yaw, 1.0, Voxel.cut(tint, cut) if cut < 0.999 else tint, low, null, HullFit.Parts.state())
		if hull >= 0 and not bare:
			var kit := {"equipment": g.S.equipment, "hull_id": hull, "sguns": {"fit": {str(hull): g.sguns.fit(hull)}}}
			HullFit.draw_on(v, kit, g.db.hull(hull), model, Vector2.ZERO, yaw, 1.0, drop, 0.0, tint, [], [], 0.0, t)
		v.add_light(Vector2(-dim.x, -dim.y) * 0.6, 60.0, maxf(dim.x, dim.y) * 2.0, Color(0.75, 0.85, 1.0), 0.5)

# --------------------------------------------------------- in the room

class Hologram extends Node2D:
	const PX := Vector2i(420, 330)
	const WIDE := 136.0          # room units its picture covers
	const BUILD := 2.2           # laid down slice by slice
	const SETTLE := 0.7          # the fittings drop on
	const PULL := 3.4            # one part lifted out, shown and put back
	const FADE := 0.9            # breaks up
	const PARTS := ["engine", "reactor", "cooling", "weapon", "scanner", "cargo", "tractor"]
	const SHOWN := 3             # parts a ship, the next ones the time after
	const SPIN := 0.4
	var g
	var t := 0.0                 # into this ship's turn on the table
	var clock := 0.0
	var hull := -1
	var part := ""               # the system lifted out now
	var out := 0.0               # how far, 0..1
	var first := 0
	var held := 0.0              # a part picked in the editor: how long
	var held_slot := ""
	var table := 30.0            # how far below its middle the table's glass is
	var rig: Rig
	var bit: Rig
	var ship := Sprite2D.new()
	var piece := Sprite2D.new()
	var over := Node2D.new()

	func _init(game):
		g = game
		rig = Rig.new(g, PX)
		bit = Rig.new(g, Vector2i(150, 130))
		bit.tilt = 1.0
		rig.yaw = -0.5
		add_child(rig)
		add_child(bit)
		for q in [[ship, rig, INK, 0.62], [piece, bit, PALE, 0.75]]:
			q[0].texture = q[1].get_texture()
			q[0].material = Kit.ink_material(q[2], q[3], 0.78)
			q[0].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			add_child(q[0])
		ship.scale = Vector2.ONE * WIDE / PX.x
		piece.visible = false
		add_child(over)
		over.draw.connect(draw_over)

	## How long this ship stays: with only one to show, it stays for good.
	func stay() -> float:
		return BUILD + SETTLE + PULL * SHOWN + 1.0

	func swap(i: int):
		if hull >= 0:
			first = (first + SHOWN) % PARTS.size()
		hull = i
		t = 0.0
		held_slot = ""
		rig.show_hull(i)

	## at: where its middle is, in the room; below: the table's glass, that
	## much further down; editing: the ship open in the editor, pick: the
	## system chosen there.
	func step(dt: float, at: Vector2, below: float, editing := -1, pick := ""):
		if not visible:
			return
		var sy: float = g.tilt_sy()
		position = at
		scale = Vector2(1.0, 1.0 / sy)      # it faces the camera, not the floor
		table = below * sy
		var all: Array = Kit.ships(g)
		var many := all.size() > 1 and editing < 0
		if editing >= 0:
			if hull != editing:
				swap(editing)
		elif not all.has(hull) or (many and t > stay() + FADE):
			swap(int(all[(all.find(hull) + 1) % all.size()]))
		elif not many and t > stay():
			t = BUILD + SETTLE               # the same ship: on to its next parts
			first = (first + SHOWN) % PARTS.size()
		t += dt
		clock += dt
		var k := clampf(t / BUILD, 0.0, 1.0)
		rig.cut = k * k * (3.0 - 2.0 * k)
		rig.bare = k < 1.0
		rig.drop = pow(1.0 - clampf((t - BUILD) / SETTLE, 0.0, 1.0), 2.0) * 60.0
		rig.yaw = fposmod(rig.yaw + dt * SPIN, TAU)
		rig.step(dt)
		lift_out(dt, editing >= 0, pick)
		var gone := clampf((t - stay()) / FADE, 0.0, 1.0) if many else 0.0
		var m: ShaderMaterial = ship.material
		m.set_shader_parameter("gone", gone)
		# a flicker now and then, and as it starts and goes
		var tick := fposmod(clock, 6.3)
		m.set_shader_parameter("slip", 1.0 if tick < 0.09 or (tick > 0.16 and tick < 0.2) or t < 0.12 else gone * 0.6)
		ship.self_modulate.a = 0.92 + 0.06 * sin(clock * 7.0)
		queue_redraw()
		over.queue_redraw()

	## Which part is out: the one picked in the editor, else each in turn.
	func lift_out(dt: float, editing: bool, pick: String):
		var was := part
		var u := t - BUILD - SETTLE
		out = 0.0
		part = ""
		if editing:
			held = held + dt if held_slot == pick else 0.0
			held_slot = pick
			if u > 0.0 and Kit.part_model(pick) != "":
				part = pick
				out = clampf(minf(held, u) / 0.6, 0.0, 1.0)
		elif u > 0.0 and u < PULL * SHOWN:
			part = PARTS[(first + int(u / PULL)) % PARTS.size()]
			var f := fposmod(u, PULL)
			out = clampf(minf(f, PULL - f) / 0.6, 0.0, 1.0)
		out = out * out * (3.0 - 2.0 * out)
		piece.visible = part != "" and out > 0.02
		if part == "":
			return
		if part != was:
			bit.show_model(Kit.part_model(part))
		bit.yaw += dt * 1.3
		bit.step(dt)
		piece.scale = Vector2.ONE * lerpf(0.08, 0.30, out)
		piece.position = from().lerp(rest(), out)
		piece.modulate.a = out

	## A point of the hull, in this node's units.
	func on_hull(p: Vector3) -> Vector2:
		return (rig.pin(p) - Vector2(PX) * 0.5) * ship.scale

	func from() -> Vector2:
		return on_hull(rig.spot(part))

	## Where a part hangs once out: over its place on the hull, clear of it.
	func rest() -> Vector2:
		var a := from()
		return Vector2(clampf(a.x * 1.15, -60.0, 60.0), minf(a.y - 30.0, -36.0))

	## Under the ship: the table's light, the ring it stands on, motes going up.
	func _draw():
		var on := clampf(clock / 0.6, 0.0, 1.0)
		var base := on_hull(Vector3.ZERO) + Vector2(0, 7)
		var r := 54.0
		var sq := rig.squash()
		var foot := Vector2(0, table)
		var flick := 1.0 + 0.12 * sin(clock * 9.0)
		var low := Color(INK, 0.42 * on * flick)
		var top := Color(INK, 0.06 * on)
		draw_polygon(PackedVector2Array([foot + Vector2(-26, 0), foot + Vector2(26, 0), base + Vector2(r, 0), base + Vector2(-r, 0)]), PackedColorArray([low, low, top, top]))
		for i in range(7):          # the light in shafts, swinging round
			var a := clock * 0.35 + TAU * i / 7.0
			var x := cos(a) * r
			var w := 5.0 * absf(sin(a)) + 1.0
			draw_polygon(PackedVector2Array([foot + Vector2(cos(a) * 24.0 - 1.0, 0), foot + Vector2(cos(a) * 24.0 + 1.0, 0), base + Vector2(x + w, sin(a) * r * sq), base + Vector2(x - w, sin(a) * r * sq)]),
				PackedColorArray([Color(PALE, 0.4 * on), Color(PALE, 0.4 * on), Color(INK, 0.0), Color(INK, 0.0)]))
		var disc := PackedVector2Array()
		for i in range(48):
			disc.append(base + Vector2.from_angle(TAU * i / 48.0) * Vector2(1.0, sq) * r)
		draw_colored_polygon(disc, Color(0.01, 0.07, 0.11, 0.42 * on))
		Kit.ring(self, base, r, sq, clock, on, 0.9)
		for i in range(26):
			var h := fposmod(sin(i * 91.7) * 4375.5, 1.0)
			var h2 := fposmod(sin(i * 37.3) * 9173.1, 1.0)
			var u := fposmod(clock * (0.12 + 0.12 * h) + h2, 1.0)
			var d := Vector2.from_angle(TAU * h + u) * Vector2(1.0, sq) * r * (0.35 + 0.6 * h2)
			var s := 0.8 + 1.1 * h
			draw_rect(Rect2(base + d - Vector2(0, u * 62.0) - Vector2(s, s) * 0.5, Vector2(s, s)), Color(PALE, sin(u * PI) * 0.7 * on))

	## Over it: the frame that lays it down, the part's line, the names.
	func draw_over():
		if t < BUILD and hull >= 0:
			var z := rig.cut * rig.dim.z
			var hx := rig.dim.x * 0.52
			var hy := rig.dim.y * 0.55
			var pts := PackedVector2Array()
			for q in [Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy), Vector2(-hx, -hy)]:
				pts.append(on_hull(Vector3(q.x, q.y, z)))
			over.draw_colored_polygon(pts.slice(0, 4), Color(INK, 0.10))
			over.draw_polyline(pts, Color(PALE, 0.95), 0.9)
			var s := fposmod(clock * 1.7, 2.0)      # the head running up and down the frame
			var x := lerpf(-hx, hx, s if s < 1.0 else 2.0 - s)
			over.draw_line(on_hull(Vector3(x, -hy, z)), on_hull(Vector3(x, hy, z)), Color.WHITE, 1.2)
		if hull < 0:
			return
		var foot := Vector2(0, on_hull(Vector3.ZERO).y + 54.0 * rig.squash() + 24.0)
		write(foot, str(g.db.hull(hull).name).to_upper(), 6.0, Color(PALE, clampf(t / 0.5, 0.0, 1.0)))
		if part == "" or out <= 0.02:
			return
		var a := from()
		var b := piece.position + Vector2(0, 9.0 * out)
		over.draw_line(a, b, Color(PALE, 0.8 * out), 0.6)
		over.draw_arc(a, 2.6 + 0.8 * sin(clock * 5.0), 0.0, TAU, 16, Color(PALE, out), 0.7)
		over.draw_rect(Rect2(a - Vector2(0.9, 0.9), Vector2(1.8, 1.8)), Color(1, 1, 1, out))
		if out > 0.85:
			var k := (out - 0.85) / 0.15
			write(piece.position - Vector2(0, 20), str(ShopItems.SLOT_NAME[part]).to_upper(), 4.2, Color(INK, k))
			write(piece.position - Vector2(0, 14.5), Kiosk.fitted_name(g, part), 5.0, Color(1, 1, 1, k))

	## Text centred on p, tall room units high (drawn big and shrunk, so it
	## stays sharp when the camera is close).
	func write(p: Vector2, s: String, tall: float, col: Color):
		var f: Font = g.ui.ui_bold
		var k := tall / 32.0
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		over.draw_set_transform(p - Vector2(w * 0.5 * k, 0), 0.0, Vector2(k, k))
		over.draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 10, Color(0.0, 0.06, 0.1, 0.8 * col.a))
		over.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, col)
		over.draw_set_transform(Vector2.ZERO)
