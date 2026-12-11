extends Node2D
## A walkable trade exchange: a big showroom hall. A hero ship turns on the
## central pad under a ring light; each brand has a compact shop on its own
## round platform with one big display and the till at the front; the upper
## deck holds the dock gate, a noodle bar and a lounge under giant screens.
## Fixed angled camera (40 degrees from straight down) over voxel models drawn
## with the same voxel shader as space. Static floors and platforms are baked
## once into a texture (Voxel.Baked); only what moves or overlaps people is
## drawn live, and only on screen. Mounted by g.scenes and freed on exit.
##
## Room space: world units, +x east, +y south (toward the camera). Tiles are
## 16 voxels = 24 wu.

const Voxel := preload("res://src/voxel.gd")
const Items := preload("res://interior/shop_items.gd")
const ShopPanel := preload("res://interior/shop_panel.gd")

const T := 24.0                 # tile size (wu)
const V := 1.5                  # wu per voxel
const W := 44                   # hall width in tiles
const H := 28                   # hall depth in tiles
const DECK_D := 6               # upper deck depth (rows 0..5)
const DECK_Z := 36.0            # upper floor height (24 voxels)
const STAIR_X := [8, 34]        # wide stairs (2 tiles) at these columns, rising north onto the deck
const VIEW_DEG := 40.0
const ZOOM := 3.0
const REACH := 24.0             # how close you must stand to a display
const SPEED := 104.0            # walking speed (wu/s)
const ZONE_SLOT := 48           # livery tint slots: 48 + zone index
const HALL_SLOT := 56           # hall livery
## Brand shops: zone index -> platform centre (tiles). The shipyard is the
## hero platform in the middle of the hall.
const SHOPS := {0: Vector2(9.5, 12.5), 1: Vector2(34.5, 12.5), 2: Vector2(22.0, 13.0), 3: Vector2(9.5, 22.0), 4: Vector2(34.5, 22.0)}
const PLAT_R := 46.0            # brand platform walkable radius (wu)
const HERO_R := 68.0
const PLAT_Z := 4.5             # platform top (3 voxels)
const HERO_Z := 6.0

var g
var opts := {}
var vox
var floor_layer
var world: Node2D
var bg: ColorRect
var panel
var items
var t := 0.0
var player := {"p": Vector2(2.5 * T, 1.6 * T), "face": PI * 0.5, "walk": 0.0, "moving": false}
var cam := Vector2.ZERO
var displays: Array = []        # {p, item, zone, info, t, base, h, sc, spin}
var solids: Array = []          # Rect2 blockers
var props: Array = []           # [model, pos, angle, tint slot, lift]
var statics: Array = []         # baked: [model, pos, angle, tint slot, lift, order]
var npcs: Array = []
var keepers: Array = []         # {p, zone, room: Rect2, face, state, st, inside}
var lamps: Array = []           # light positions (ground)
var door := Vector2.ZERO        # dock door (exit) floor point
var near = null                 # display or "door"
var hero = null                 # shipyard hero display
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var flash := 0.0
var leaving := false
var white := false           # bright Concord showroom variant
var rng := RandomNumberGenerator.new()

func setup(game, o := {}):
	g = game
	opts = o
	items = Items.new(g)
	rng.seed = 4242 + int(o.get("wi", 0))
	white = str(o.get("style", "")) == "white" or OS.get_cmdline_user_args().has("--ex-white")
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
	for i in range(Items.ZONES.size()):
		vox.set_tint(ZONE_SLOT + i, Items.ZONES[i].livery)
	vox.set_tint(HALL_SLOT, Color("#c9a24a"))
	build()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -90, W * T + 80, H * T + 130), draw_statics)
	world.add_child(floor_layer)
	world.add_child(vox)
	panel = ShopPanel.new(g, self)
	add_child(panel)
	# auto-routed here for a shop: walk in at its till
	var zone := str(o.get("zone", ""))
	for zi in range(Items.ZONES.size()):
		if Items.ZONES[zi].id == zone:
			player.p = shop_entry(zi)
			player.face = -PI * 0.5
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
	cam = player.p
	_process(0.0)

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func shop_centre(z: int) -> Vector2:
	return SHOPS[z] * T

## Where a pilot routed to a shop arrives: in front of its till.
func shop_entry(z: int) -> Vector2:
	var r := (HERO_R if z == 2 else PLAT_R)
	return shop_centre(z) + Vector2(0, r + 46.0)

## Floor height at a point: deck, stairs, a platform top or the hall floor.
func floor_z(p: Vector2) -> float:
	for sx in STAIR_X:
		if p.x >= sx * T and p.x <= (sx + 2) * T and p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T:
			return DECK_Z * clampf(1.0 - (p.y - DECK_D * T) / (2.0 * T), 0.0, 1.0)
	if p.y < DECK_D * T:
		return DECK_Z
	for z in SHOPS:
		var r := HERO_R if z == 2 else PLAT_R
		if p.distance_to(shop_centre(z)) < r:
			return HERO_Z if z == 2 else PLAT_Z
	return 0.0

func on_stairs(p: Vector2) -> bool:
	var z := floor_z(p)
	return p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T and z > 0.5 and z < DECK_Z - 0.5

## The hall kit model to use: its white twin in a Concord showroom.
func sk(nm: String) -> String:
	if white and vox.has_sprite(nm + "_white"):
		return nm + "_white"
	return nm

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, solid := Vector2.ZERO, lift := -1.0):
	var z := floor_z(p) if lift < 0.0 else lift
	props.append([sk(nm), p, ang, slot, z])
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
	# ---- floors (baked): dark hall, glowing walkway lines, the deck
	for y in range(DECK_D, H):
		for x in range(W):
			var nm := "vx_int_floor_dark"
			if y == 9 or y == 18 or y == 26:
				nm = "vx_int_floor_line"
			add_static(nm, Vector2((x + 0.5) * T, (y + 0.5) * T), HALL_SLOT, 0.0, 0.0, -10000.0 + y * T)
	for y in range(DECK_D):
		for x in range(W):
			var nm2 := "vx_int_floor_line" if y == DECK_D - 2 else "vx_int_floor_dark"
			add_static(nm2, Vector2((x + 0.5) * T, (y + 0.5) * T), HALL_SLOT, 0.0, DECK_Z, -9000.0 + y * T)
	# ---- deck: dock gate, giant screens, noodle bar, cafe, lounge
	door = Vector2(2.5 * T, 10.0)
	for x in range(W):
		var nm3 := "vx_int_wall_back_door" if x == 2 else ("vx_int_wall_back_window" if x < 6 or x > 39 else "vx_int_wall_back")
		add_prop(nm3, Vector2((x + 0.5) * T, -4.5), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	for sx in [11.0, 33.0]:
		add_prop("vx_int_screen", Vector2(sx * T, -2.0), HALL_SLOT, 0.0, Vector2.ZERO, DECK_Z)
	add_prop("vx_int_noodlebar", Vector2(22.0 * T, 1.0 * T), HALL_SLOT, 0.0, Vector2(72, 20))
	for k in range(6):
		var tp := Vector2((17.0 + k * 2.0) * T, (3.0 + (k % 2) * 0.8) * T)
		add_prop("vx_int_table", tp, HALL_SLOT, 0.0, Vector2(20, 12))
	for px in [15.0, 29.0, 5.0, 39.5]:
		add_prop("vx_int_planter_big", Vector2(px * T, 1.6 * T), HALL_SLOT, 0.0, Vector2(28, 20))
	add_prop("vx_int_bench", Vector2(41.0 * T, 3.4 * T), HALL_SLOT, 0.0, Vector2(20, 10))
	add_prop("vx_int_bench", Vector2(4.5 * T, 3.4 * T), HALL_SLOT, 0.0, Vector2(20, 10))
	lamps.append(Vector2(22.0 * T, 2.5 * T))
	lamps.append(Vector2(3.0 * T, 1.5 * T))
	lamps.append(Vector2(40.0 * T, 2.0 * T))
	# ---- shops
	for z in SHOPS:
		build_shop(z)
	# ---- hall dressing: planters and cafe tables in the south plaza
	for k in range(4):
		var pp := Vector2((17.0 + k * 3.3) * T, 24.0 * T)
		add_prop("vx_int_planter_big" if k % 3 == 0 else "vx_int_table", pp, HALL_SLOT, 0.0, Vector2(26, 16))
	for px2 in [2.0, 42.0]:
		for py2 in [11.0, 20.0]:
			add_prop("vx_int_planter_big", Vector2(px2 * T, py2 * T), HALL_SLOT, 0.0, Vector2(26, 18))
	add_prop("vx_int_terminal", Vector2(16.0 * T, 9.8 * T), HALL_SLOT, PI, Vector2(10, 10))
	add_prop("vx_int_terminal", Vector2(28.0 * T, 9.8 * T), HALL_SLOT, PI, Vector2(10, 10))
	for k in range(5):
		lamps.append(Vector2((4.0 + k * 9.0) * T, 26.5 * T))
	# ---- people
	for k in range(26):
		var crew := k % 3 != 0
		var up := k % 5 == 0
		npcs.append({"p": rand_spot(up), "to": rand_spot(up), "up": up, "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if crew else "pilot", "slot": ZONE_SLOT + rng.randi() % Items.ZONES.size(),
			"speed": rng.randf_range(38.0, 62.0), "face": 0.0, "walk": rng.randf() * 10.0})

## One brand shop: its platform (baked), one big display in the middle, the
## rest of its range on small plinths round the back of the platform, banners
## and a kiosk, and the till at the front edge with its keeper.
func build_shop(z: int):
	var slot := ZONE_SLOT + z
	var c := shop_centre(z)
	var heroz := z == 2
	var r := HERO_R if heroz else PLAT_R
	var top := HERO_Z if heroz else PLAT_Z
	add_static("vx_int_platform_hero" if heroz else "vx_int_platform", c, slot, 0.0, 0.0, -8000.0 + c.y)
	var stock: Array = items.stock(Items.ZONES[z].id)
	# till at the front: counter on the platform's south rim, keeper behind it
	var till := c + Vector2(0, r + 10.0)
	add_prop("vx_int_counter", till, slot, 0.0, Vector2(50, 16))
	keepers.append({"p": till + Vector2(0, -15), "zone": z, "room": Rect2(c - Vector2(r + 40, r + 30), Vector2(2 * r + 80, 2 * r + 110)),
		"face": PI * 0.5, "state": "idle", "st": 0.0, "inside": false})
	add_prop("vx_int_kiosk_brand", till + Vector2(46, 4), slot, 0.0, Vector2(12, 10))
	for sgn in [-1.0, 1.0]:
		add_prop("vx_int_banner", c + Vector2(sgn * (r + 14.0), -r * 0.4), slot, 0.0, Vector2(12, 8))
	lamps.append(c)
	lamps.append(till + Vector2(0, 20))
	if heroz:
		# Concord Yards: one hero hull on the pad, the catalogue kiosk beside the till
		var hd := add_display(c, stock[0] if not stock.is_empty() else {"kind": "hull", "key": 0}, z, "none", 4.0, 70.0, false, Vector2(90, 56))
		hd["cat"] = 0
		hero = hd
		var tp := till + Vector2(-48, 2)
		add_prop("vx_int_terminal", tp, slot, PI, Vector2(10, 10))
		var bd := add_display(tp + Vector2(0, 4), {"kind": "browse", "key": z}, z, "none", 0.0, 0.0, false, Vector2.ZERO)
		bd["browse"] = true
		return
	if stock.is_empty():
		return
	# the big display: the first item, large, turning in the middle
	add_display(c + Vector2(0, 2), stock[0], z, "none", 2.0, 30.0, true, Vector2(34, 24))
	# the rest on small plinths round the left and right rims
	var n := stock.size() - 1
	var per := int(ceil(n / 2.0))
	for i in range(n):
		var side := i % 2
		var k := i / 2
		var f := (k + 0.5) / float(per) - 0.5
		var a := (PI if side == 0 else 0.0) + (f * 1.6 if side == 0 else -f * 1.6)
		var p := c + Vector2(cos(a) * (r - 9.0), sin(a) * (r - 14.0))
		add_display(p, stock[i + 1], z, "emitter", 5.0, 11.0, true, Vector2(10, 8))

## Displays: {p, item, zone} plus how they are shown (base, hover h in
## voxels, model size sc in voxels across, spin).
func add_display(p: Vector2, item: Dictionary, z: int, base := "pedestal", h := 9.0, sc := 0.0, spin := true, solid := Vector2(16, 12)) -> Dictionary:
	var d := {"p": p, "item": item, "zone": z, "info": {}, "t": -1.0, "base": base, "h": h, "sc": sc, "spin": spin}
	displays.append(d)
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))
	return d

## A free spot for NPCs on one floor (the deck walkway or the hall floor).
func rand_spot(up: bool) -> Vector2:
	for _i in range(30):
		var p: Vector2
		if up:
			p = Vector2(rng.randf_range(3.0, W - 3.0) * T, rng.randf_range(4.2, 5.6) * T)
		else:
			p = Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(8.5, H - 0.6) * T)
		if not blocked(p, 8.0) and floor_z(p) == (DECK_Z if up else 0.0):
			return p
	return Vector2(W * 0.5 * T, (H - 2) * T if not up else 5.0 * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	return false

## Where the panel puts a shop's name: over its platform.
func zone_tag(z: int) -> Array:
	var c := shop_centre(z)
	var r := HERO_R if z == 2 else PLAT_R
	return [c - Vector2(0, r * 0.75), 20.0 * V]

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
		var reach: float = REACH + (30.0 if d.base == "none" and float(d.sc) > 20.0 else 0.0)
		var dist: float = player.p.distance_to(d.p + Vector2(0, 10))
		if dist < reach and dist - (reach - REACH) < best:
			best = dist - (reach - REACH)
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
	if d.get("browse", false):
		browse(1)
		return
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

## Shipyard catalogue: show the next hull for sale on the hero pad.
func browse(step: int):
	if hero == null:
		return
	var stock: Array = items.stock("yard")
	if stock.is_empty():
		return
	hero.cat = (int(hero.cat) + step + stock.size()) % stock.size()
	hero.item = stock[hero.cat]
	hero.t = t
	g.audio.play("tick", Vector2.ZERO)

func restock(z: int):
	var stock: Array = items.stock(Items.ZONES[z].id)
	if Items.ZONES[z].id == "yard" and hero != null:
		if not stock.is_empty():
			hero.cat = mini(int(hero.cat), stock.size() - 1)
			hero.item = stock[hero.cat]
		return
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

## Baked once: floors, the deck floor and the shop platforms.
func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	for l in lamps:
		v.add_light(l, floor_z(l) + 40.0, 190.0, Color(0.9, 0.97, 1.0) if white else Color(1.0, 0.86, 0.66), 0.35 if white else 0.7)

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

func draw_room(v):
	var t0 := t
	var dy := DECK_D * T
	# deck edge: facade below, railing on top, wide stairs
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
		if visible_at(pr[1], 60.0, pr[4]):
			v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[1].y)
	# the ring light over the hero pad
	var hc := shop_centre(2)
	if visible_at(hc, 120.0, 70.0):
		v.put(sk("vx_int_ringlight"), hc, 0.0, 1.0, Color(0, 0, 0, 1), 74.0, hc.y - HERO_R)
	# displays
	for d in displays:
		if d.get("browse", false) or not visible_at(d.p, 60.0, floor_z(d.p)):
			continue
		var inf: Dictionary = items.info(d.item)
		d.info = inf
		var dz := floor_z(d.p)
		if d.base == "pedestal":
			v.put("vx_int_pedestal", d.p, 0.0, 1.0, tint(ZONE_SLOT + d.zone), dz)
		elif d.base == "emitter":
			v.put("vx_int_pedestal", d.p, 0.0, 0.6, tint(ZONE_SLOT + d.zone), dz)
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
		v.put(m, d.p, ang, sc * pop, Color(0, 0, fl, 1), dz + float(d.h) * V + bob, d.p.y + 0.2)
	# people
	for k in keepers:
		if visible_at(k.p, 30.0):
			v.put(keeper_frame(k), k.p, k.face, 1.0, tint(ZONE_SLOT + k.zone), floor_z(k.p))
	for n in npcs:
		if not visible_at(n.p, 30.0, floor_z(n.p)):
			continue
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(n.slot), floor_z(n.p) + bounce(n.walk, n.wait <= 0.0), char_order(n.p))
	var pm := frame("vx_chr_player", player.walk, player.moving)
	if on_stairs(player.p) and player.moving and v.has_sprite("vx_chr_player_climb0"):
		pm = "vx_chr_player_climb" + str(int(player.walk / 9.0) % 2)
	v.put(pm, player.p, player.face, 1.0, Color(0, 0, 0, 1), floor_z(player.p) + bounce(player.walk, player.moving), char_order(player.p))
	# lights: the nearest lamps, the ring light, the display you're at
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(8, ls.size())):
		v.add_light(ls[i], floor_z(ls[i]) + 40.0, 190.0, Color(0.9, 0.97, 1.0) if white else Color(1.0, 0.86, 0.66), 0.4 if white else 0.75)
	v.add_light(hc, 90.0, 260.0, Color(0.9, 0.95, 1.0), 1.1)
	v.add_light(door + Vector2(0, 6), DECK_Z + 20.0, 70.0, Color(0.4, 0.9, 1.0), 0.8)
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
