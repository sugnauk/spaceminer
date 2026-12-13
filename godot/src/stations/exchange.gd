extends Node2D
## A walkable trade exchange laid out as a high street on two floors
## (v0.23). Each floor is a street running east-west with open shopfronts on
## both sides: no walls, just a lit sign frame over each shop's edge and a
## carpet in its sector's colour, so it's easy to see and walk into every
## shop. The upper floor, the Promenade, has the fun things (barber,
## clothes, armour, helmets, guns, health shots, food, the contract hub and
## the back room); the lower floor, Industrial Row, has ship upgrades,
## mining tools, the shipyard, drones, base kits and hauler hire. Wide stairs
## join the floors; a glowing lift at the west end of each street goes down
## to the hangar.
## Fixed angled camera (40 degrees from straight down) over voxel models drawn
## with the same voxel shader as space. Static floors are baked once into a
## texture (Voxel.Baked); only what moves or overlaps people is drawn live,
## and only on screen. Mounted by g.scenes and freed on exit.
##
## Room space: world units, +x east, +y south (toward the camera). Tiles are
## 16 voxels = 24 wu.

const Voxel := preload("res://src/art/voxel.gd")
const Items := preload("res://src/stations/shop_items.gd")
const ShopPanel := preload("res://src/stations/shop_panel.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const DecorShop := preload("res://src/stations/decor_shop.gd")

const T := 24.0                 # tile size (wu)
const V := 1.5                  # wu per voxel
const W := 56                   # hall width in tiles
const H := 35                   # hall depth in tiles
const DECK_D := 15              # upper floor: rows 0..14
const DECK_Z := 36.0            # upper floor height (24 voxels)
const STAIR_X := [22, 46]       # wide stairs (2 tiles) rising north onto the upper floor
const LOW0 := 17                # lower floor's first row (below the stairs)
const SHOP_W := 8               # shop width (tiles)
const SHOP_D := 5               # shop depth (tiles)
## Street rows per floor: [north shops first row, street first row, south shops first row]
const ROWS_UP := [0, 5, 10]
const ROWS_DOWN := [17, 22, 29]
var VIEW_DEG := 65.0          # low, close fixed camera (v0.23, Angus picked 65°)
var ZOOM := 4.2
const REACH := 24.0             # how close you must stand to a display
const SPEED := 104.0            # walking speed (wu/s)
const ZONE_SLOT := 48           # sector livery slots: 48 + sector index
const HALL_SLOT := 56           # hall livery
## Lifts down to the hangar, one at the west end of each street.
const LIFTS := [Vector2(1.6, 7.5), Vector2(1.6, 25.0)]

var g
var opts := {}
var vox
var floor_layer
var world: Node2D
var bg: ColorRect
var panel
var items
var modal = null                # wardrobe / contracts panel while open
var t := 0.0
var player := {"p": Vector2(3.2 * T, 25.6 * T), "face": 0.0, "walk": 0.0, "moving": false}
var cam := Vector2.ZERO
var displays: Array = []        # {p, item, zone, info, t, base, h, sc, spin}
var solids: Array = []          # Rect2 blockers
var props: Array = []           # [model, pos, angle, tint slot, lift, order]
var statics: Array = []         # baked: [model, pos, angle, tint slot, lift, order]
var npcs: Array = []
var keepers: Array = []         # {p, zone, room: Rect2, face, state, st, inside}
var lamps: Array = []           # light positions (ground)
var door := Vector2.ZERO        # the lower lift (kept for older callers)
var near = null                 # display, or {"kind": "lift", "p"}
var hero = null                 # unused since v0.23 (the showroom has the hero hulls)
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var flash := 0.0
var leaving := false
var white := false           # bright Concord showroom variant
var rng := RandomNumberGenerator.new()
var buddy                       # your companion bot on foot (companion_follow.gd)

func setup(game, o := {}):
	g = game
	opts = o
	items = Items.new(g)
	rng.seed = 4242 + int(o.get("wi", 0))
	white = str(o.get("style", "")) == "white" or OS.get_cmdline_user_args().has("--ex-white")
	var va := OS.get_cmdline_user_args().find("--ex-view")
	if va >= 0:
		VIEW_DEG = float(OS.get_cmdline_user_args()[va + 1])
		ZOOM = float(OS.get_cmdline_user_args()[va + 2])
	bg = ColorRect.new()
	bg.color = Color("#d8dcdc") if white else Color("#05070a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	vox.material.set_shader_parameter("sun_power", 0.95)
	vox.material.set_shader_parameter("bands", 14.0)
	vox.material.set_shader_parameter("grain", 0.03 if white else 0.12)
	vox.material.set_shader_parameter("amb_col", Color(0.74, 0.76, 0.78) if white else Color(0.26, 0.27, 0.32))
	for i in range(Items.SECTORS.size()):
		vox.set_tint(ZONE_SLOT + i, Items.SECTORS[i].livery)
	var cu: Dictionary = items.culture()
	vox.set_tint(HALL_SLOT, Color(str(cu.get("hall", "#c9a24a"))))
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	build()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -90, W * T + 80, H * T + 130), draw_statics)
	world.add_child(floor_layer)
	world.add_child(vox)
	panel = ShopPanel.new(g, self)
	add_child(panel)
	door = LIFTS[1] * T
	player.p = door + Vector2(1.6 * T, 0.6 * T)
	# auto-routed here for a shop: walk in at its till
	var zone := str(o.get("zone", ""))
	var zi := Items.zone_index(zone)
	if zi >= 0:
		player.p = shop_entry(zi)
		player.face = -PI * 0.5 if Items.ZONES[zi].row == "n" else PI * 0.5
	# dev: stand somewhere for renders
	var args := OS.get_cmdline_user_args()
	var j := args.find("--ex-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
		player.moving = true
	var i := args.find("--ex-at")
	if i >= 0 and i + 1 < args.size() and int(args[i + 1]) < displays.size():
		player.p = displays[int(args[i + 1])].p + Vector2(0, 18)
		player.face = -PI * 0.5
	if g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	cam = player.p
	_process(0.0)

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## A shop's floor rectangle (world units).
func shop_rect(z: int) -> Rect2:
	var zd: Dictionary = Items.ZONES[z]
	var rows: Array = ROWS_UP if zd.floor == "up" else ROWS_DOWN
	var r0: int = rows[0] if zd.row == "n" else rows[2]
	return Rect2(float(zd.col) * T, r0 * T, SHOP_W * T, SHOP_D * T)

func shop_centre(z: int) -> Vector2:
	return shop_rect(z).get_center()

## The shop's edge on the street (where its sign frame stands).
func shop_front(z: int) -> Vector2:
	var r := shop_rect(z)
	var y: float = r.end.y if Items.ZONES[z].row == "n" else r.position.y
	return Vector2(r.get_center().x, y)

## Where a pilot routed to a shop arrives: just inside its open front.
func shop_entry(z: int) -> Vector2:
	var f := shop_front(z)
	return f + Vector2(0, -0.8 * T if Items.ZONES[z].row == "n" else 0.8 * T)

func is_up(p: Vector2) -> bool:
	return p.y < DECK_D * T

## Floor height at a point: upper floor, stairs or the lower floor.
func floor_z(p: Vector2) -> float:
	for sx in STAIR_X:
		if p.x >= sx * T and p.x <= (sx + 2) * T and p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T:
			return DECK_Z * clampf(1.0 - (p.y - DECK_D * T) / (2.0 * T), 0.0, 1.0)
	return DECK_Z if p.y < DECK_D * T else 0.0

func on_stairs(p: Vector2) -> bool:
	var z := floor_z(p)
	return p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T and z > 0.5 and z < DECK_Z - 0.5

## The hall kit model to use: its white twin in a Concord showroom.
func sk(nm: String) -> String:
	if white and vox.has_sprite(nm + "_white"):
		return nm + "_white"
	return nm

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, solid := Vector2.ZERO, lift := -1.0, order = null):
	var z := floor_z(p) if lift < 0.0 else lift
	props.append([sk(nm), p, ang, slot, z, p.y if order == null else float(order)])
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))

func add_static(nm: String, p: Vector2, slot: int, ang := 0.0, lift := 0.0, order := 0.0):
	statics.append([sk(nm), p, ang, slot, lift, order])

func build():
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	solids.append(Rect2(-40, rh, rw + 80, 40))
	var dy := DECK_D * T
	for x in range(W):
		var stair := false
		for sx in STAIR_X:
			if x == sx or x == sx + 1:
				stair = true
		if not stair:
			solids.append(Rect2(x * T, dy - 4.0, T, 10.0))
	for sx in STAIR_X:
		solids.append(Rect2(sx * T - 6.0, dy, 6.0, 2.0 * T))
		solids.append(Rect2((sx + 2) * T, dy, 6.0, 2.0 * T))
	# ---- floors (baked): streets in dark plating with light lines down the
	# middle, each shop carpeted in its sector colour
	var carpet := {}
	for z in range(Items.ZONES.size()):
		var r := shop_rect(z)
		for yy in range(int(r.position.y / T), int(r.end.y / T)):
			for xx in range(int(r.position.x / T), int(r.end.x / T)):
				carpet[Vector2i(xx, yy)] = int(Items.ZONES[z].sector)
	for y in range(H):
		if y == DECK_D or y == DECK_D + 1:
			continue
		var up := y < DECK_D
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var key := Vector2i(x, y)
			if carpet.has(key):
				add_static("vx_int_floor_shop", p, ZONE_SLOT + int(carpet[key]), 0.0, DECK_Z if up else 0.0, (-9000.0 if up else -10000.0) + y * T)
				continue
			var rows: Array = ROWS_UP if up else ROWS_DOWN
			var nm := "vx_int_floor_dark"
			if y == int(rows[1]) + 2 or y == int(rows[1]) + (3 if up else 4):
				nm = "vx_int_floor_line"
			add_static(nm, p, HALL_SLOT, 0.0, DECK_Z if up else 0.0, (-9000.0 if up else -10000.0) + y * T)
	for y in [DECK_D, DECK_D + 1]:
		for x in range(W):
			add_static("vx_int_floor_dark", Vector2((x + 0.5) * T, (y + 0.5) * T), HALL_SLOT, 0.0, 0.0, -10000.0 + y * T)
	# ---- back wall: windows onto space along the upper floor
	for x in range(W):
		add_prop("vx_int_wall_back_window" if x % 4 == 1 else "vx_int_wall_back", Vector2((x + 0.5) * T, -4.5), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	# ---- shops
	for z in range(Items.ZONES.size()):
		build_shop(z)
	# ---- lifts down to the hangar: big glowing shafts, hard to miss
	for lp in LIFTS:
		var p2: Vector2 = lp * T
		add_prop("vx_int_lift", p2, HALL_SLOT, 0.0, Vector2(40, 22))
		lamps.append(p2 + Vector2(T, 0))
	# ---- plaza dressing: planters and benches at the street ends
	for fl in [ROWS_UP, ROWS_DOWN]:
		var sy: float = (float(fl[1]) + 0.6) * T
		var ey: float = (float(fl[1]) + 4.4) * T
		add_prop("vx_int_planter_big", Vector2(54.0 * T, sy), HALL_SLOT, 0.0, Vector2(28, 20))
		add_prop("vx_int_planter_big", Vector2(54.0 * T, ey), HALL_SLOT, 0.0, Vector2(28, 20))
		add_prop("vx_int_bench", Vector2(53.0 * T, (float(fl[1]) + 2.5) * T), HALL_SLOT, PI * 0.5, Vector2(10, 20))
		for k in range(6):
			lamps.append(Vector2((4.0 + k * 9.0) * T, (float(fl[1]) + 2.5) * T))
	for sx2 in [20.5, 26.5, 44.5, 50.5]:
		for py in [12.0, 19.5]:
			var pp := Vector2(sx2 * T, py * T)
			var in_shop := false
			for z in range(Items.ZONES.size()):
				if shop_rect(z).grow(8.0).has_point(pp):
					in_shop = true
			if not in_shop:
				add_prop("vx_int_planter_big", pp, HALL_SLOT, 0.0, Vector2(26, 18))
	add_greenery()
	for sx3 in [11.0, 33.0]:
		add_prop("vx_int_screen", Vector2(sx3 * T, -2.0), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	# ---- people on both streets
	for k in range(30):
		var crew := k % 3 != 0
		var up := k % 2 == 0
		npcs.append({"p": rand_spot(up), "to": rand_spot(up), "up": up, "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if crew else "pilot", "slot": ZONE_SLOT + rng.randi() % Items.SECTORS.size(),
			"speed": rng.randf_range(38.0, 62.0), "face": 0.0, "walk": rng.randf() * 10.0})

## One open shop: the sign frame over its street edge, its counter at the
## back with the keeper behind, and up to six displays in two rows.
func build_shop(z: int):
	var zd: Dictionary = Items.ZONES[z]
	var slot := ZONE_SLOT + int(zd.sector)
	var r := shop_rect(z)
	var north: bool = zd.row == "n"
	var up: bool = zd.floor == "up"
	var fz := DECK_Z if up else 0.0
	var front := shop_front(z)
	var fname := "vx_int_shopfront_" + str(zd.front)
	add_prop(fname, front, slot, 0.0 if north else PI, Vector2.ZERO, fz, front.y + (0.5 if north else -0.5))
	for sgn in [-1.0, 1.0]:
		solids.append(Rect2(front + Vector2(sgn * 3.6 * T - 5.0, -5.0), Vector2(10, 10)))
	# counter and keeper at the back of the shop
	var back_y: float = r.position.y + 0.9 * T if north else r.end.y - 0.9 * T
	var till := Vector2(r.get_center().x, back_y)
	var ctr := "vx_int_noodlebar" if str(zd.sector) == "2" or int(zd.sector) == 2 else "vx_int_counter"
	add_prop(ctr, till, slot, 0.0 if north else PI, Vector2(60 if ctr == "vx_int_noodlebar" else 50, 16), fz)
	var kp := till + Vector2(0, -15 if north else 15)
	keepers.append({"p": kp, "zone": z, "room": r.grow(-2.0), "face": PI * 0.5 if north else -PI * 0.5, "state": "idle", "st": 0.0, "inside": false, "z": fz})
	solids.append(Rect2(kp - Vector2(10, 6), Vector2(20, 12)))
	add_prop("vx_int_kiosk_brand", till + Vector2(-3.0 * T, 0), slot, 0.0, Vector2(12, 10), fz)
	lamps.append(r.get_center())
	# displays: two rows of three across the shop floor
	var stock: Array = items.stock(str(zd.id))
	for i in range(stock.size()):
		var row := i / 3
		var col := i % 3
		var dyy: float = (2.3 + row * 1.5) if north else (SHOP_D - 2.3 - row * 1.5)
		var p := Vector2(r.position.x + (1.6 + col * 2.4) * T, r.position.y + dyy * T)
		var it: Dictionary = stock[i]
		var big := str(it.kind) == "hull"
		if str(it.kind) == "wardrobe":
			add_prop("vx_int_mirror", p, slot, 0.0, Vector2(18, 8), fz)
			add_display(p + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			continue
		add_display(p, it, z, "pedestal", 9.0, 18.0 if big else 0.0, true, Vector2(16, 12))

## v0.25 greenery (decor.gd models, factory colours): palms at the west
## end of both streets, a sofa corner by the upper stairs, and GREEN THUMB
## (the Decor & Plants shop) dressed with its own stock.
func add_greenery():
	for fl in [ROWS_UP, ROWS_DOWN]:
		var r1: float = float(fl[1])
		add_prop("vx_decor_palm", Vector2(3.2 * T, (r1 + 0.7) * T), 0, 0.0, Vector2(14, 12))
		add_prop("vx_decor_palm", Vector2(3.2 * T, (r1 + (4.3 if fl == ROWS_UP else 6.3)) * T), 0, 0.0, Vector2(14, 12))
	add_prop("vx_decor_sofa", Vector2(24.0 * T, 10.9 * T), 0, 0.0, Vector2(42, 14))
	add_prop("vx_decor_table_coffee", Vector2(24.0 * T, 12.2 * T), 0, 0.0, Vector2(20, 10))
	var zi := Items.zone_index("decor")
	if zi < 0:
		return
	var r := shop_rect(zi)
	var fz := DECK_Z if Items.ZONES[zi].floor == "up" else 0.0
	var back := r.position.y + 0.9 * T if Items.ZONES[zi].row == "n" else r.end.y - 0.9 * T
	var dir := 1.0 if Items.ZONES[zi].row == "n" else -1.0
	add_prop("vx_decor_tree_big", Vector2(r.end.x - 1.4 * T, back), 0, 0.0, Vector2(40, 28), fz)
	add_prop("vx_decor_palm", Vector2(r.position.x + 0.4 * T, back + dir * 1.1 * T), 0, 0.0, Vector2(14, 12), fz)
	add_prop("vx_decor_bloom", Vector2(r.end.x - 0.5 * T, back + dir * 2.0 * T), 0, 0.0, Vector2(12, 12), fz)
	add_prop("vx_decor_bamboo", Vector2(r.position.x + 0.4 * T, back + dir * 2.4 * T), 0, 0.0, Vector2(14, 10), fz)
	var edge := r.end.y - 0.6 * T if dir > 0.0 else r.position.y + 0.6 * T
	add_prop("vx_decor_flowers", Vector2(r.position.x + 0.7 * T, edge), 0, 0.0, Vector2(20, 8), fz)
	add_prop("vx_decor_flowers", Vector2(r.end.x - 0.7 * T, edge), 0, 0.0, Vector2(20, 8), fz)
	lamps.append(Vector2(r.end.x - 1.4 * T, back + T))

## Displays: {p, item, zone} plus how they are shown (base, hover h in
## voxels, model size sc in voxels across, spin).
func add_display(p: Vector2, item: Dictionary, z: int, base := "pedestal", h := 9.0, sc := 0.0, spin := true, solid := Vector2(16, 12)) -> Dictionary:
	var d := {"p": p, "item": item, "zone": z, "info": {}, "t": -1.0, "base": base, "h": h, "sc": sc, "spin": spin}
	displays.append(d)
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))
	return d

## A free spot for NPCs on one floor's street.
func rand_spot(up: bool) -> Vector2:
	var rows: Array = ROWS_UP if up else ROWS_DOWN
	for _i in range(30):
		var p := Vector2(rng.randf_range(4.0, W - 4.0) * T, rng.randf_range(float(rows[1]) + 0.6, float(rows[1]) + (4.4 if up else 6.4)) * T)
		if not blocked(p, 8.0):
			return p
	return Vector2(W * 0.5 * T, (float(rows[1]) + 2.5) * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	return false

## Where the panel puts a shop's sign: over its shopfront.
func zone_tag(z: int) -> Array:
	var up: bool = Items.ZONES[z].floor == "up"
	return [shop_front(z), (DECK_Z if up else 0.0) + 50.0 * V]

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	flash = maxf(0.0, flash - dt * 2.5)
	if not leaving and modal == null and not (g.get("scenes") != null and g.scenes.busy()):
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
	world.position = (vs * 0.5 - cam * world.scale).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	bg.position = Vector2.ZERO
	vox.view_tan = vt
	if world.scale != baked_scale:
		baked_scale = world.scale
		floor_layer.bake(world.scale, vt)
	vox.queue_redraw()
	panel.refresh()

func walk(dt: float):
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.moving = dir.length() > 0.1
	if not player.moving:
		return
	var p: Vector2 = player.p
	if on_stairs(p):
		dir.x *= 0.3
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
	var inside: bool = k.room.has_point(player.p) and absf(floor_z(player.p) - float(k.z)) < 4.0
	if inside and not k.inside and k.state != "bow":
		k.state = "wave"
		k.st = 0.0
	k.inside = inside
	var want: float = float(k.get("rest", k.face))
	if not k.has("rest"):
		k["rest"] = k.face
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
			k.state = "point" if inside and near is Dictionary and near.has("zone") and near.zone == k.zone else "idle"

func keeper_frame(k: Dictionary) -> String:
	match str(k.state):
		"wave":
			return "vx_chr_keeper_wave" + str(int(k.st * 5.0) % 2)
		"bow":
			return "vx_chr_keeper_bow"
		"point":
			return "vx_chr_keeper_point"
	return "vx_chr_keeper_idle" + str(int((t + k.p.x * 0.01) * 1.4) % 2)

func nearest_lift() -> Vector2:
	var best: Vector2 = LIFTS[0] * T
	for lp in LIFTS:
		var q: Vector2 = lp * T
		if absf(floor_z(q) - floor_z(player.p)) < absf(floor_z(best) - floor_z(player.p)) or (absf(floor_z(q) - floor_z(player.p)) < 1.0 and q.distance_to(player.p) < best.distance_to(player.p)):
			best = q
	return best

func update_near():
	near = null
	var best := REACH
	var pz := floor_z(player.p)
	for d in displays:
		if absf(floor_z(d.p) - pz) > 4.0:
			continue
		var dist: float = player.p.distance_to(d.p + Vector2(0, 10))
		if dist < best:
			best = dist
			near = d
	for lp in LIFTS:
		var q: Vector2 = lp * T + Vector2(1.2 * T, 0)
		if player.p.distance_to(q) < 30.0 and absf(floor_z(q) - pz) < 4.0:
			near = {"kind": "lift", "p": lp * T}

func _unhandled_input(e: InputEvent):
	if g == null or leaving or modal != null:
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
	var d: Dictionary = near
	if str(d.get("kind", "")) == "lift":
		leave()
		return
	var kind := str(d.item.kind)
	if kind == "wardrobe":
		open_modal(CharPanels.Wardrobe.new(g, self))
		return
	if kind == "decor_cat":
		open_modal(DecorShop.new(g, self))
		return
	if kind == "missions":
		var inf0: Dictionary = items.info(d.item)
		if str(inf0.lock) != "":
			g.notify(str(inf0.lock), Color("#ff8a4a"))
			panel.nope(d)
			return
		open_modal(CharPanels.Missions.new(g, self, str(d.item.key)))
		return
	var inf: Dictionary = items.info(d.item)
	if (str(inf.lock) != "" and not (inf.owned and str(inf.lock) == "")) or inf.get("short", false):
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
		g.notify(str(inf.name) + (" fitted" if inf.verb == "Fit" else (" equipped" if inf.verb in ["Wear", "Equip"] else (" enjoyed" if inf.verb == "Eat" else " purchased"))), Color("#8fe07a"))
		if g.get("personal") != null:
			g.personal.apply_tints(vox)
		# shelves restock with what's next
		if kind == "hull" or kind == "unit":
			restock(d.zone)
	else:
		panel.nope(d)

func open_modal(m):
	if modal != null:
		modal.queue_free()
	modal = m
	add_child(m)
	m.closed.connect(func():
		modal = null
		if g.get("personal") != null:
			g.personal.apply_tints(vox))

## Unused since v0.23 (kept for older callers).
func browse(_step: int):
	pass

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

## Baked once: the floors.
func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	for l in lamps:
		v.add_light(l, floor_z(l) + 40.0, 190.0, Color(0.9, 0.97, 1.0) if white else Color(1.0, 0.86, 0.66), 0.35 if white else 0.6)

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

func draw_room(v):
	var t0 := t
	var dy := DECK_D * T
	# upper floor edge: facade below, railing on top, wide stairs
	for x in range(W):
		var p := Vector2((x + 0.5) * T, dy + 3.0)
		if not visible_at(p, 40.0, DECK_Z):
			continue
		var stair := false
		for sx in STAIR_X:
			if x == sx:
				v.put(sk("vx_int_stairs_wide"), Vector2((x + 1) * T, dy + T), 0.0, 1.0, tint(HALL_SLOT), 0.0, dy + 2.0 * T - 1.0)
			if x == sx or x == sx + 1:
				stair = true
		if stair:
			continue
		v.put(sk("vx_int_deck_front"), p, 0.0, 1.0, tint(HALL_SLOT), 0.0, p.y)
		v.put(sk("vx_int_rail"), Vector2(p.x, dy - 2.0), 0.0, 1.0, tint(HALL_SLOT), DECK_Z, dy - 2.0)
	for x in range(W):
		var fp := Vector2((x + 0.5) * T, H * T + 3.0)
		if visible_at(fp, 30.0):
			v.put(sk("vx_int_wall_front"), fp, 0.0, 1.0, tint(HALL_SLOT), 0.0, fp.y)
	for y in range(H):
		var z := DECK_Z if y < DECK_D else 0.0
		for wx in [-3.0, W * T + 3.0]:
			var sp := Vector2(wx, (y + 0.5) * T)
			if visible_at(sp, 30.0, z):
				v.put(sk("vx_int_wall_side"), sp, 0.0, 1.0, tint(HALL_SLOT), z)
	for pr in props:
		if visible_at(pr[1], 90.0, pr[4]):
			v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[5])
	# displays
	for d in displays:
		if not visible_at(d.p, 60.0, floor_z(d.p)):
			continue
		var inf: Dictionary = items.info(d.item)
		d.info = inf
		var dz := floor_z(d.p)
		if d.base == "pedestal":
			v.put("vx_int_pedestal", d.p, 0.0, 1.0, tint(ZONE_SLOT + int(Items.ZONES[d.zone].sector)), dz)
		var m := str(inf.model)
		if m == "" or not v.has_sprite(m):
			continue
		var s = v.sprite(m)
		var sc := float(inf.scale)
		if float(d.sc) > 0.0:
			sc = float(d.sc) / maxf(float(s.w), float(s.h))
		elif sc < 0.0:
			sc = -sc / maxf(float(s.w), float(s.h))
		var bob := sin(t0 * 2.0 + d.p.x * 0.05) * 1.2
		var pop := 1.0 + 0.3 * maxf(0.0, 1.0 - (t0 - float(d.t)) * 2.0) if d.t >= 0.0 else 1.0
		var ang: float = t0 * 0.6 + d.p.x * 0.1 if d.spin else -PI * 0.5 + sin(t0 * 0.3) * 0.35
		var hl: bool = near is Dictionary and near == d
		var fl := 0.25 + 0.25 * sin(t0 * 8.0) if hl else 0.0
		var dtint := Color(0, 0, fl, 1)
		var kind := str(d.item.kind)
		if kind in ["hair", "helmet", "torso"]:
			var slot: int = {"hair": g.personal.SLOT_HAIR, "helmet": g.personal.SLOT_HELMET, "torso": g.personal.SLOT_TORSO}[kind] if g.get("personal") != null else HALL_SLOT
			dtint = Color(float(slot) / 255.0, 0, fl, 1)
		v.put(m, d.p, ang, sc * pop, dtint, dz + float(d.h) * V + bob, d.p.y + 0.2)
	# people
	for k in keepers:
		if visible_at(k.p, 30.0, float(k.z)):
			v.put(keeper_frame(k), k.p, k.face, 1.0, tint(ZONE_SLOT + int(Items.ZONES[k.zone].sector)), float(k.z), k.p.y + 0.1)
	for n in npcs:
		if not visible_at(n.p, 30.0, floor_z(n.p)):
			continue
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(n.slot), floor_z(n.p) + bounce(n.walk, n.wait <= 0.0), char_order(n.p))
	if buddy != null:
		buddy.draw(v)
	var pose := "idle" if not player.moving else ("walk0" if int(player.walk / 9.0) % 2 == 0 else "walk1")
	if on_stairs(player.p) and player.moving:
		pose = "climb" + str(int(player.walk / 9.0) % 2)
	var pz := floor_z(player.p) + bounce(player.walk, player.moving)
	if g.get("personal") != null:
		g.personal.draw(v, player.p, player.face, pz, char_order(player.p), pose)
	else:
		v.put("vx_chr_player_idle", player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, char_order(player.p))
	# lights: the nearest lamps, the lifts, the display you're at
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(8, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 40.0, 190.0, Color(0.9, 0.97, 1.0) if white else Color(1.0, 0.86, 0.66), 0.4 if white else 0.75)
	for lp in LIFTS:
		var q: Vector2 = lp * T
		var pulse := 0.8 + 0.4 * sin(t0 * 3.0)
		v.add_light(q, floor_z(q) + 30.0, 150.0, Color(0.35, 0.85, 1.0), pulse)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 60.0, Color(0.45, 0.95, 1.0), 1.0 + flash)

func char_order(p: Vector2) -> float:
	if on_stairs(p) or (floor_z(p) >= DECK_Z - 0.5 and p.y > DECK_D * T - 8.0):
		return (DECK_D + 2) * T + 0.5
	return p.y + 0.1

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return base + ("_walk0" if int(dist / 9.0) % 2 == 0 else "_walk1")

func bounce(dist: float, moving: bool) -> float:
	return absf(sin(dist / 9.0 * PI)) * 1.2 if moving else 0.0

## Screen position of a room point at a height above the plane (for the panel).
func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale
