extends Node2D
## A walkable trade exchange: a neutral commercial concourse with shop bays
## along the back wall, NPC traffic and your pilot. Fixed angled camera
## (40 degrees from straight down) over voxel rooms drawn with the same
## voxel shader as space. Mounted by g.scenes (or the exchange dock's own
## fallback host) and freed whole on exit, so nothing lingers in space play.
##
## Room space: world units, +x east, +y south (toward the camera). Tiles are
## 16 voxels = 24 wu. The back (north) wall is full height; side and front
## walls are low cutaways so the floor always shows.

const Voxel := preload("res://src/voxel.gd")
const Items := preload("res://interior/shop_items.gd")
const ShopPanel := preload("res://interior/shop_panel.gd")

const T := 24.0                 # tile size (wu)
const W := 30                   # hall width in tiles
const H := 16                   # hall depth in tiles
const DECK_D := 6               # upper deck depth (rows 0..5), raised DECK_Z
const DECK_Z := 36.0            # upper floor height (24 voxels)
const STAIR_X := [1, 28]        # stair columns (tiles), rising north onto the deck
const VIEW_DEG := 40.0
const ZOOM := 3.2
const REACH := 24.0             # how close you must stand to a display
const SPEED := 92.0             # walking speed (wu/s)
const ZONE_SLOT := 48           # livery tint slots: 48 + zone index
const HALL_SLOT := 56           # concourse livery
## Shop rooms: zone index, x0, y0, width, depth (tiles). Ground rooms sit
## against the deck facade with their doors on the south; deck rooms against
## the back wall with doors onto the deck walkway.
const ROOMS := [
	[0, 3, 6, 7, 6], [1, 11, 6, 7, 6], [2, 19, 6, 7, 6],
	[3, 3, 0, 8, 4], [4, 13, 0, 8, 4],
]

var g
var opts := {}
var vox
var world: Node2D
var bg: ColorRect
var panel
var items
var t := 0.0
var player := {"p": Vector2(1.5 * T, 1.4 * T), "face": PI * 0.5, "walk": 0.0, "moving": false}
var cam := Vector2.ZERO
var displays: Array = []        # {p, item, zone, info, t}
var solids: Array = []          # Rect2 blockers
var props: Array = []           # [model, pos, angle, tint slot, lift]
var npcs: Array = []
var keepers: Array = []         # {p, zone, room: Rect2, face, state, st, inside}
var lamps: Array = []           # light positions
var door := Vector2.ZERO        # dock door (exit) floor point
var near = null                 # display or "door"
var flash := 0.0
var leaving := false
var rng := RandomNumberGenerator.new()

func setup(game, o := {}):
	g = game
	opts = o
	items = Items.new(g)
	rng.seed = 4242 + int(o.get("wi", 0))
	bg = ColorRect.new()
	bg.color = Color("#07090d")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	world.add_child(vox)
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.3, -0.5, 0.82))
	vox.material.set_shader_parameter("sun_power", 1.15)
	vox.material.set_shader_parameter("amb_col", Color(0.3, 0.32, 0.38))
	for i in range(Items.ZONES.size()):
		vox.set_tint(ZONE_SLOT + i, Items.ZONES[i].livery)
	vox.set_tint(HALL_SLOT, Color("#c9a24a"))
	build()
	panel = ShopPanel.new(g, self)
	add_child(panel)
	# auto-routed here for a shop: walk in at its door
	var zone := str(o.get("zone", ""))
	for zi in range(Items.ZONES.size()):
		if Items.ZONES[zi].id == zone:
			for r in ROOMS:
				if r[0] == zi:
					player.p = Vector2((r[1] + r[3] / 2 + 0.5) * T, (r[2] + r[4]) * T + 20.0)
					player.face = -PI * 0.5
	# dev: stand at display N (renders)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--ex-at")
	if i >= 0 and i + 1 < args.size() and int(args[i + 1]) < displays.size():
		player.p = displays[int(args[i + 1])].p + Vector2(0, 18)
		player.face = -PI * 0.5
		for k in keepers:
			if k.room.has_point(player.p):
				k.state = "wave"
				k.st = 0.4
				k.inside = true
	cam = player.p
	_process(0.0)

func _ready():
	if g == null:
		return

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## Floor height at a point: the deck, the ground, or partway up a stair.
func floor_z(p: Vector2) -> float:
	for sx in STAIR_X:
		if absf(p.x - (sx + 0.5) * T) <= T * 0.5 and p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T:
			return DECK_Z * clampf(1.0 - (p.y - DECK_D * T) / (2.0 * T), 0.0, 1.0)
	return DECK_Z if p.y < DECK_D * T else 0.0

func on_stairs(p: Vector2) -> bool:
	var z := floor_z(p)
	return z > 0.5 and z < DECK_Z - 0.5

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, solid := Vector2.ZERO, lift := -1.0):
	var z := floor_z(p) if lift < 0.0 else lift
	props.append([nm, p, ang, slot, z])
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))

func build():
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))            # back wall
	solids.append(Rect2(-40, 0, 40, rh))                   # west
	solids.append(Rect2(rw, 0, 40, rh))                    # east
	solids.append(Rect2(-40, rh, rw + 80, 40))             # front
	# the deck edge: facade below, railing above, open only at the stairs
	var dy := DECK_D * T
	for x in range(W):
		if x in STAIR_X:
			continue
		solids.append(Rect2(x * T, dy - 4.0, T, 10.0))
	for sx in STAIR_X:
		solids.append(Rect2(sx * T - 6.0, dy, 6.0, 2.0 * T))        # stair stringers
		solids.append(Rect2((sx + 1) * T, dy, 6.0, 2.0 * T))
	# dock gate on the deck's back wall (west end), windows in the lounge
	door = Vector2(1.5 * T, 10.0)
	# shop rooms
	for r in ROOMS:
		build_room(r)
	# deck lounge (east): benches, plants, a kiosk, under the big windows
	var lz := DECK_Z
	add_prop("vx_int_bench", Vector2(23.5 * T, 2.2 * T), HALL_SLOT, 0.0, Vector2(20, 10))
	add_prop("vx_int_plant", Vector2(22.3 * T, 1.0 * T), HALL_SLOT, 0.0, Vector2(12, 12))
	add_prop("vx_int_plant", Vector2(26.7 * T, 1.0 * T), HALL_SLOT, 0.0, Vector2(12, 12))
	add_prop("vx_int_bench", Vector2(25.6 * T, 2.2 * T), HALL_SLOT, 0.0, Vector2(20, 10))
	add_prop("vx_int_terminal", Vector2(27.6 * T, 3.4 * T), HALL_SLOT, PI, Vector2(10, 10))
	add_prop("vx_int_crates", Vector2(0.9 * T, 3.6 * T), HALL_SLOT, 0.0, Vector2(20, 16))
	lamps.append(Vector2(24.5 * T, 1.5 * T))
	lamps.append(Vector2(2.0 * T, 1.0 * T))
	# ground plaza (south): benches, planters, lamps, kiosks, ad boards
	for k in range(4):
		var x := (4.0 + k * 7.0) * T
		var y := 13.6 * T
		if k % 2 == 0:
			add_prop("vx_int_bench", Vector2(x, y), HALL_SLOT, 0.0, Vector2(20, 10))
			add_prop("vx_int_plant", Vector2(x + 22, y), HALL_SLOT, 0.0, Vector2(12, 12))
		else:
			add_prop("vx_int_terminal", Vector2(x, y), HALL_SLOT, PI, Vector2(10, 10))
			add_prop("vx_int_lamp", Vector2(x - 20, y + 6), HALL_SLOT)
		lamps.append(Vector2(x, y - 20))
	add_prop("vx_dec_billboard", Vector2(14.5 * T, 15.0 * T), ZONE_SLOT + 2, 0.0, Vector2(38, 18))
	add_prop("vx_int_crates", Vector2(28.4 * T, 14.6 * T), HALL_SLOT, 0.0, Vector2(20, 16))
	add_prop("vx_int_plant", Vector2(0.7 * T, 9.0 * T), HALL_SLOT, 0.0, Vector2(12, 12))
	add_prop("vx_int_plant", Vector2(29.3 * T, 9.0 * T), HALL_SLOT, 0.0, Vector2(12, 12))
	# ambient NPCs, on both floors
	for k in range(14):
		var crew := k % 3 != 0
		var up := k % 4 == 0
		var p0 := rand_spot(up)
		npcs.append({"p": p0, "to": rand_spot(up), "up": up, "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if crew else "pilot", "slot": ZONE_SLOT + rng.randi() % Items.ZONES.size(),
			"speed": rng.randf_range(38.0, 62.0), "face": 0.0, "walk": rng.randf() * 10.0})

## One walled shop: low walls, a doorway with a mat, a counter and its keeper
## against the back, and a grid of displays.
func build_room(r: Array):
	var z: int = r[0]
	var x0: int = r[1]
	var y0: int = r[2]
	var w: int = r[3]
	var d: int = r[4]
	var slot := ZONE_SLOT + z
	var up := y0 < DECK_D
	var y1 := y0 + d                      # south edge (front wall, with the door)
	var mid := x0 + w / 2
	for x in range(x0, x0 + w):
		var p := Vector2((x + 0.5) * T, y1 * T)
		if x == mid:
			add_prop("vx_int_doorway", p, slot)
			solids.append(Rect2(p.x - T * 0.5, p.y - 3.0, 4.0, 6.0))
			solids.append(Rect2(p.x + T * 0.5 - 4.0, p.y - 3.0, 4.0, 6.0))
			add_prop("vx_int_mat", p + Vector2(0, 12), slot)
		else:
			add_prop("vx_int_wall_low", p, slot, 0.0, Vector2(T, 6))
	for y in range(y0, y1):
		for sx in [x0, x0 + w]:
			if up or y > y0:
				add_prop("vx_int_wall_low_side", Vector2(sx * T, (y + 0.5) * T), slot, 0.0, Vector2(6, T))
	var top := y0 * T
	if up:
		# back wall of the deck
		for x in range(x0, x0 + w):
			add_prop("vx_int_wall_back", Vector2((x + 0.5) * T, -4.5), slot, 0.0, Vector2.ZERO, DECK_Z)
		add_prop("vx_int_sign_outfitter", Vector2((x0 + w * 0.5) * T, -2.0), slot, 0.0, Vector2.ZERO, DECK_Z + 14.0 * 1.5)
	else:
		add_prop("vx_int_sign_outfitter", Vector2((x0 + w * 0.5) * T, top + 4.0), slot, 0.0, Vector2.ZERO, 14.0 * 1.5)
	# counter and keeper against the back
	var cp := Vector2((x0 + w * 0.5) * T, top + 22.0)
	add_prop("vx_int_counter", cp, slot, 0.0, Vector2(50, 18))
	add_prop("vx_int_rack", Vector2((x0 + 1.0) * T, top + 10.0), slot, 0.0, Vector2(24, 12))
	add_prop("vx_int_plant", Vector2((x0 + w - 0.7) * T, top + 10.0), slot, 0.0, Vector2(12, 12))
	keepers.append({"p": cp + Vector2(0, -15), "zone": z, "room": Rect2(x0 * T, y0 * T, w * T, d * T),
		"face": PI * 0.5, "state": "idle", "st": 0.0, "inside": false})
	lamps.append(Vector2((x0 + w * 0.5) * T, (y0 + d * 0.5) * T))
	# displays: rows in front of the counter
	var stock: Array = items.stock(Items.ZONES[z].id)
	var cols := 3 if d >= 6 else 5
	var rows := int(ceil(stock.size() / float(cols)))
	for i in range(stock.size()):
		var c := i % cols
		var row := i / cols
		var n_in_row := mini(cols, stock.size() - row * cols)
		var span := (w - 2.2) * T
		var px := (x0 + 1.1) * T + (span * (c + 0.5) / n_in_row if n_in_row > 0 else span * 0.5)
		var py := top + 2.15 * T + row * (1.05 * T if d >= 6 else 0.95 * T)
		var dp := Vector2(px, py)
		displays.append({"p": dp, "item": stock[i], "zone": z, "info": {}, "t": -1.0})
		solids.append(Rect2(dp - Vector2(8, 6), Vector2(16, 12)))

## A free spot for NPCs on one floor (the deck walkway or the ground plaza).
func rand_spot(up: bool) -> Vector2:
	for _i in range(30):
		var p: Vector2
		if up:
			p = Vector2(rng.randf_range(2.5, W - 2.5) * T, rng.randf_range(4.3, 5.6) * T)
		else:
			p = Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(12.4, H - 0.6) * T)
		if not blocked(p, 8.0):
			return p
	return Vector2(W * 0.5 * T, (H - 2) * T if not up else 5.0 * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	return false

## Where the panel puts a zone's name: over its sign.
func zone_tag(z: int) -> Array:
	for r in ROOMS:
		if r[0] == z:
			var up: bool = r[2] < DECK_D
			var p := Vector2((r[1] + r[3] * 0.5) * T, -2.0 if up else r[2] * T + 4.0)
			return [p, (DECK_Z if up else 0.0) + 26.0 * 1.5]
	return [Vector2.ZERO, 0.0]

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	flash = maxf(0.0, flash - dt * 2.5)
	if not leaving and not (g.get("scenes") != null and g.scenes.busy()):
		walk(dt)
	for n in npcs:
		step_npc(n, dt)
	update_near()
	for k in keepers:
		step_keeper(k, dt)
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, floor_z(player.p) * vt)
	cam = cam.lerp(focus, minf(1.0, dt * 5.0)) if dt > 0.0 else focus
	var hw := vs.x * 0.5 / ZOOM
	var hh := vs.y * 0.5 / (ZOOM * sy)
	cam.x = clampf(cam.x, minf(hw - 30.0, W * T * 0.5), maxf(W * T - hw + 30.0, W * T * 0.5))
	cam.y = clampf(cam.y, hh - 90.0, maxf(H * T - hh + 40.0, hh - 90.0))
	world.scale = Vector2(ZOOM, ZOOM * sy)
	world.position = vs * 0.5 - cam * world.scale
	bg.size = vs
	bg.position = Vector2.ZERO
	vox.view_tan = vt
	vox.queue_redraw()
	panel.refresh()

func walk(dt: float):
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.moving = dir.length() > 0.1
	if not player.moving:
		return
	var p: Vector2 = player.p
	if on_stairs(p):
		dir.x *= 0.3          # stairs run north-south
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var sp := SPEED * (0.75 if on_stairs(p) else 1.0)
	var step: Vector2 = dir * sp * dt
	if not blocked(p + Vector2(step.x, 0), 7.0):
		p.x += step.x
	if not blocked(p + Vector2(0, step.y), 7.0):
		p.y += step.y
	player.p = p
	player.walk = float(player.walk) + step.length()

func step_npc(n: Dictionary, dt: float):
	if n.wait > 0.0:
		n.wait -= dt
		return
	var d: Vector2 = n.to - n.p
	if d.length() < 4.0:
		n.wait = rng.randf_range(1.0, 5.0)
		n.to = rand_spot(n.up)
		return
	var v: Vector2 = d.normalized() * n.speed * dt
	var np: Vector2 = n.p + v
	if blocked(np, 5.0) or np.distance_to(player.p) < 12.0:
		np = n.p + v.orthogonal()
		if blocked(np, 5.0):
			n.to = rand_spot(n.up)
			return
	n.face = lerp_angle(float(n.face), v.angle(), minf(1.0, dt * 10.0))
	n.p = np
	n.walk += v.length()

## Shopkeepers: breathe while idle, wave when you walk in, turn to follow
## you, point at the display you're looking at, bow when you buy.
func step_keeper(k: Dictionary, dt: float):
	k.st += dt
	var inside: bool = k.room.grow(-4.0).has_point(player.p)
	if inside and not k.inside and k.state != "bow":
		k.state = "wave"
		k.st = 0.0
	k.inside = inside
	var want: float = PI * 0.5
	if inside:
		want = (player.p - k.p).angle()
	k.face = lerp_angle(float(k.face), want, minf(1.0, dt * 6.0))
	match str(k.state):
		"wave":
			if k.st > 1.6:
				k.state = "idle"
				k.st = 0.0
		"bow":
			if k.st > 0.9:
				k.state = "idle"
				k.st = 0.0
		_:
			k.state = "point" if inside and near is Dictionary and near.zone == k.zone else "idle"

func keeper_frame(k: Dictionary) -> String:
	match str(k.state):
		"wave":
			return "vx_chr_keeper_wave" + str(int(k.st * 5.0) % 2)
		"bow":
			return "vx_chr_keeper_bow"
		"point":
			return "vx_chr_keeper_point"
	return "vx_chr_keeper_idle" + str(int((t + k.p.x * 0.01) * 1.4) % 2)

func update_near():
	near = null
	var best := REACH
	for d in displays:
		var dist: float = player.p.distance_to(d.p + Vector2(0, 10))
		if dist < best:
			best = dist
			near = d
	if player.p.distance_to(door + Vector2(0, 12)) < 26.0:
		near = "door"

func _unhandled_input(e: InputEvent):
	if g == null or leaving:
		return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_E or e.keycode == KEY_ENTER or e.keycode == KEY_SPACE):
		interact()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and near != null:
		interact()
		get_viewport().set_input_as_handled()

func interact():
	if near == null:
		return
	if near is String:
		leave()
		return
	var d: Dictionary = near
	var inf: Dictionary = items.info(d.item)
	if str(inf.lock) != "" or inf.get("short", false):
		g.audio.play("tick", Vector2.ZERO)
		panel.nope(d)
		return
	if items.buy(d.item):
		d.t = t
		flash = 1.0
		for k in keepers:
			if k.zone == d.zone:
				k.state = "bow"
				k.st = 0.0
		g.notify(str(inf.name) + (" fitted" if inf.verb == "Fit" else " purchased"), Color("#8fe07a"))
		# the shipyard and fleet shelves restock with what's next
		if str(d.item.kind) == "hull":
			restock(d.zone)
	else:
		panel.nope(d)

func restock(z: int):
	var stock: Array = items.stock(Items.ZONES[z].id)
	var k := 0
	for d in displays:
		if d.zone == z:
			if k < stock.size():
				d.item = stock[k]
			k += 1

func leave():
	if leaving:
		return
	var host = g.get("exchange")
	if host != null and host.has_method("undock"):
		leaving = host.undock()

# ----------------------------------------------------------------- draw

func draw_room(v):
	var t0 := t
	var dy := DECK_D * T
	# ground floor (only south of the deck), deck slabs (solid raised floor)
	for y in range(DECK_D, H):
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var nm := "vx_int_floor_grate" if y == H - 4 and x % 3 == 1 else "vx_int_floor"
			v.put(nm, p, 0.0, 1.0, tint(HALL_SLOT), 0.0, -10000.0 + p.y)
	for y in range(DECK_D):
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			v.put("vx_int_deck_slab", p, 0.0, 1.0, tint(HALL_SLOT), 0.0, -9000.0 + p.y)
	# deck back wall outside the shops: dock gate and lounge windows
	for x in range(W):
		var inshop := false
		for r in ROOMS:
			if r[2] < DECK_D and x >= r[1] and x < r[1] + r[3]:
				inshop = true
		if not inshop:
			var nm := "vx_int_wall_back_door" if x == 1 else "vx_int_wall_back_window"
			v.put(nm, Vector2((x + 0.5) * T, -4.5), 0.0, 1.0, tint(HALL_SLOT), DECK_Z, -4.5)
	# deck edge: facade below, railing on top, stairs at the ends
	for x in range(W):
		var p := Vector2((x + 0.5) * T, dy + 3.0)
		if x in STAIR_X:
			v.put("vx_int_stairs", Vector2((x + 0.5) * T, dy + T), 0.0, 1.0, tint(HALL_SLOT), 0.0, dy + 2.0 * T - 1.0)
			continue
		v.put("vx_int_deck_front", p, 0.0, 1.0, tint(HALL_SLOT), 0.0, p.y)
		v.put("vx_int_rail", Vector2(p.x, dy - 2.0), 0.0, 1.0, tint(HALL_SLOT), DECK_Z, dy - 2.0)
	# hall walls: low cutaways at the sides and front
	for x in range(W):
		v.put("vx_int_wall_front", Vector2((x + 0.5) * T, H * T + 3.0), 0.0, 1.0, tint(HALL_SLOT), 0.0, H * T + 3.0)
	for y in range(H):
		var z := DECK_Z if y < DECK_D else 0.0
		v.put("vx_int_wall_side", Vector2(-3.0, (y + 0.5) * T), 0.0, 1.0, tint(HALL_SLOT), z)
		v.put("vx_int_wall_side", Vector2(W * T + 3.0, (y + 0.5) * T), 0.0, 1.0, tint(HALL_SLOT), z)
	v.put("vx_int_wall_corner", Vector2(-3, -3), 0.0, 1.0, tint(HALL_SLOT), DECK_Z)
	v.put("vx_int_wall_corner", Vector2(W * T + 3, -3), 0.0, 1.0, tint(HALL_SLOT), DECK_Z)
	for pr in props:
		v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[1].y)
	# displays and their holograms
	for d in displays:
		var inf: Dictionary = items.info(d.item)
		d.info = inf
		var dz := floor_z(d.p)
		v.put("vx_int_pedestal", d.p, 0.0, 1.0, tint(ZONE_SLOT + d.zone), dz)
		var m := str(inf.model)
		if m != "" and v.has_sprite(m):
			var sc := float(inf.scale)
			if sc < 0.0:
				var s = v.sprite(m)
				sc = -sc / maxf(float(s.w), float(s.h))
			var bob := sin(t0 * 2.0 + d.p.x * 0.05) * 1.5
			var pop := 1.0 + 0.4 * maxf(0.0, 1.0 - (t0 - float(d.t)) * 2.0) if d.t >= 0.0 else 1.0
			var spin: float = t0 * 0.9 + d.p.x * 0.1
			var fl := 0.0 if near != d else 0.25 + 0.25 * sin(t0 * 8.0)
			v.put(m, d.p, spin, sc * pop, Color(0, 0, fl, 1), dz + 13.5 + bob, d.p.y + 0.2)
	# people
	for k in keepers:
		v.put(keeper_frame(k), k.p, k.face, 1.0, tint(ZONE_SLOT + k.zone), floor_z(k.p))
	for n in npcs:
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(n.slot), floor_z(n.p) + bounce(n.walk, n.wait <= 0.0))
	var pm := frame("vx_chr_player", player.walk, player.moving)
	if on_stairs(player.p) and player.moving and v.has_sprite("vx_chr_player_climb0"):
		pm = "vx_chr_player_climb" + str(int(player.walk / 9.0) % 2)
	v.put(pm, player.p, player.face, 1.0, Color(0, 0, 0, 1), floor_z(player.p) + bounce(player.walk, player.moving), player.p.y + 0.1)
	# lights: the nearest few lamps around the player, plus the active display
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(9, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 34.0, 160.0, Color(1.0, 0.86, 0.62), 0.8)
	v.add_light(door + Vector2(0, 6), DECK_Z + 20.0, 70.0, Color(0.4, 0.9, 1.0), 0.8)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 60.0, Color(0.45, 0.95, 1.0), 1.0 + flash)

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return base + ("_walk0" if int(dist / 9.0) % 2 == 0 else "_walk1")

func bounce(dist: float, moving: bool) -> float:
	return absf(sin(dist / 9.0 * PI)) * 1.2 if moving else 0.0

## Screen position of a room point at a height above the plane (for the panel).
func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale
