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
const W := 36                   # room width in tiles
const H := 13                   # room depth in tiles
const BAY_X0 := 5               # first shop bay's west edge (tiles)
const BAY_W := 6                # bay width (tiles)
const BAY_D := 5                # bay depth (tiles)
const VIEW_DEG := 40.0
const ZOOM := 3.2
const REACH := 26.0             # how close you must stand to a display
const SPEED := 92.0             # walking speed (wu/s)
const ZONE_SLOT := 48           # livery tint slots: 48 + zone index
const HALL_SLOT := 56           # concourse livery

var g
var opts := {}
var vox
var world: Node2D
var bg: ColorRect
var panel
var items
var t := 0.0
var player := {"p": Vector2(3.0 * T, 2.2 * T), "face": PI * 0.5, "walk": 0.0, "moving": false}
var cam := Vector2.ZERO
var displays: Array = []        # {p, item, zone, info, t}
var solids: Array = []          # Rect2 blockers
var props: Array = []           # [model, pos, angle, tint slot, lift]
var npcs: Array = []
var keepers: Array = []         # [pos, zone]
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
	# dev: stand at display N (renders)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--ex-at")
	if i >= 0 and i + 1 < args.size() and int(args[i + 1]) < displays.size():
		player.p = displays[int(args[i + 1])].p + Vector2(0, 20)
		player.face = -PI * 0.5
	cam = player.p
	_process(0.0)

func _ready():
	if g == null:
		return

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func build():
	var rw := W * T
	var rh := H * T
	# room bounds
	solids.append(Rect2(-40, -40, rw + 80, 40))            # back wall
	solids.append(Rect2(-40, 0, 40, rh))                   # west
	solids.append(Rect2(rw, 0, 40, rh))                    # east
	solids.append(Rect2(-40, rh, rw + 80, 40))             # front
	# dock alcove (west): door, windows
	for x in range(BAY_X0):
		var nm := "vx_int_wall_back_door" if x == 2 else "vx_int_wall_back_window"
		props.append([nm, Vector2((x + 0.5) * T, -4.5), 0.0, HALL_SLOT, 0.0])
	var ds = vox.sprite("vx_int_wall_back_door")
	door = Vector2(2.5 * T, 10.0)
	# shop bays
	for z in range(Items.ZONES.size()):
		var x0 := BAY_X0 + z * BAY_W
		var slot := ZONE_SLOT + z
		for x in range(BAY_W):
			var nm := "vx_int_wall_back"
			props.append([nm, Vector2((x0 + x + 0.5) * T, -4.5), 0.0, slot, 0.0])
		# sign on the back wall, over the counter
		props.append(["vx_int_sign_outfitter", Vector2((x0 + 3.0) * T, -2.0), 0.0, slot, 14.0 * 1.5])
		# dividing low walls
		for y in range(BAY_D - 1):
			var p := Vector2((x0 + BAY_W) * T, (y + 0.5) * T)
			if z < Items.ZONES.size() - 1:
				props.append(["vx_int_wall_side", p, 0.0, slot, 0.0])
				solids.append(Rect2(p - Vector2(3, T * 0.5), Vector2(6, T)))
		if z == 0:
			for y in range(BAY_D - 1):
				var p2 := Vector2(x0 * T, (y + 0.5) * T)
				props.append(["vx_int_wall_side", p2, 0.0, slot, 0.0])
				solids.append(Rect2(p2 - Vector2(3, T * 0.5), Vector2(6, T)))
		# counter at the back right, keeper behind it
		var cp := Vector2((x0 + 4.7) * T, 1.15 * T)
		props.append(["vx_int_counter", cp, 0.0, slot, 0.0])
		solids.append(Rect2(cp - Vector2(25, 9), Vector2(50, 18)))
		keepers.append([cp + Vector2(0, -16), z])
		props.append(["vx_int_rack", Vector2((x0 + 0.9) * T, 0.55 * T), 0.0, slot, 0.0])
		solids.append(Rect2(Vector2((x0 + 0.9) * T, 0.55 * T) - Vector2(12, 6), Vector2(24, 12)))
		# displays: 3 x 3 grid in front of the counter
		var stock: Array = items.stock(Items.ZONES[z].id)
		for i in range(stock.size()):
			var col := i % 3
			var row := i / 3
			var p3 := Vector2((x0 + 0.9 + col * 1.35) * T, (1.85 + row * 1.15) * T)
			displays.append({"p": p3, "item": stock[i], "zone": z, "info": {}, "t": -1.0})
			solids.append(Rect2(p3 - Vector2(8, 6), Vector2(16, 12)))
		lamps.append(Vector2((x0 + 3.0) * T, 1.0 * T))
	# floors
	# (drawn in draw_room: bays plain deck, concourse deck with grate runs)
	# concourse furniture
	var cy := (BAY_D + 3.2) * T
	for k in range(6):
		var x := (BAY_X0 + 2.0 + k * 5.0) * T
		if k % 2 == 0:
			props.append(["vx_int_bench", Vector2(x, cy), 0.0, HALL_SLOT, 0.0])
			solids.append(Rect2(Vector2(x, cy) - Vector2(10, 5), Vector2(20, 10)))
			props.append(["vx_int_plant", Vector2(x + 22, cy), 0.0, HALL_SLOT, 0.0])
			solids.append(Rect2(Vector2(x + 22, cy) - Vector2(6, 6), Vector2(12, 12)))
		else:
			props.append(["vx_int_terminal", Vector2(x, cy), PI, HALL_SLOT, 0.0])
			solids.append(Rect2(Vector2(x, cy) - Vector2(5, 5), Vector2(10, 10)))
			props.append(["vx_int_lamp", Vector2(x - 20, cy + 6), 0.0, HALL_SLOT, 0.0])
			lamps.append(Vector2(x - 20, cy + 6))
	for k in range(3):
		var bp := Vector2((BAY_X0 + 4.5 + k * 9.0) * T, (H - 1.6) * T)
		props.append(["vx_dec_billboard", bp, 0.0, ZONE_SLOT + (k * 2) % Items.ZONES.size(), 0.0])
		solids.append(Rect2(bp - Vector2(19, 9), Vector2(38, 18)))
		lamps.append(bp)
	props.append(["vx_int_crates", Vector2(1.2 * T, 6.5 * T), 0.0, HALL_SLOT, 0.0])
	solids.append(Rect2(Vector2(1.2 * T, 6.5 * T) - Vector2(11, 9), Vector2(22, 18)))
	props.append(["vx_int_plant", Vector2(4.3 * T, 0.6 * T), 0.0, HALL_SLOT, 0.0])
	lamps.append(Vector2(2.5 * T, 1.5 * T))
	# ambient NPCs
	for k in range(14):
		var crew := k % 3 != 0
		npcs.append({"p": rand_spot(), "to": rand_spot(), "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if crew else "pilot", "slot": ZONE_SLOT + rng.randi() % Items.ZONES.size(),
			"speed": rng.randf_range(38.0, 62.0), "face": 0.0, "walk": rng.randf() * 10.0})

## A free spot for NPCs: the concourse, or the front of a shop bay.
func rand_spot() -> Vector2:
	for _i in range(20):
		var p: Vector2
		if rng.randf() < 0.7:
			p = Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(BAY_D + 0.6, H - 0.8) * T)
		else:
			var z := rng.randi() % Items.ZONES.size()
			p = Vector2((BAY_X0 + z * BAY_W + rng.randf_range(0.6, 4.0)) * T, rng.randf_range(4.2, 4.8) * T)
		if not blocked(p, 8.0):
			return p
	return Vector2(W * 0.5 * T, (H - 2) * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	return false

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
	cam = cam.lerp(player.p, minf(1.0, dt * 5.0))
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var hw := vs.x * 0.5 / ZOOM
	var hh := vs.y * 0.5 / (ZOOM * sy)
	cam.x = clampf(cam.x, minf(hw - 30.0, W * T * 0.5), maxf(W * T - hw + 30.0, W * T * 0.5))
	cam.y = H * T * 0.5 + 6.0 if hh * 2.0 >= H * T + 60.0 else clampf(cam.y, hh - 60.0, H * T - hh + 30.0)
	bg.size = vs
	bg.position = Vector2.ZERO
	world.scale = Vector2(ZOOM, ZOOM * sy)
	world.position = vs * 0.5 - cam * world.scale
	vox.view_tan = tan(deg_to_rad(VIEW_DEG))
	vox.queue_redraw()
	panel.refresh()

func walk(dt: float):
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.moving = dir.length() > 0.1
	if not player.moving:
		return
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var step: Vector2 = dir * SPEED * dt
	var p: Vector2 = player.p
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
		n.to = rand_spot()
		return
	var v: Vector2 = d.normalized() * n.speed * dt
	var np: Vector2 = n.p + v
	if blocked(np, 5.0) or np.distance_to(player.p) < 12.0:
		# sidestep, and give up on a blocked target now and then
		np = n.p + v.orthogonal()
		if blocked(np, 5.0):
			n.to = rand_spot()
			return
	n.face = lerp_angle(float(n.face), v.angle(), minf(1.0, dt * 10.0))
	n.p = np
	n.walk += v.length()

func update_near():
	near = null
	var best := REACH
	for d in displays:
		var dist: float = player.p.distance_to(d.p + Vector2(0, 10))
		if dist < best:
			best = dist
			near = d
	if player.p.distance_to(door) < 30.0:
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
	# floors: bays deck plate, concourse deck with grate runs, hazard at the dock
	for y in range(H):
		for x in range(W):
			var nm := "vx_int_floor"
			if y == BAY_D:
				nm = "vx_int_floor_grate"
			if x >= 1 and x <= 3 and y == 0:
				nm = "vx_int_floor_hazard"
			var slot := HALL_SLOT
			if y < BAY_D and x >= BAY_X0:
				slot = ZONE_SLOT + mini((x - BAY_X0) / BAY_W, Items.ZONES.size() - 1)
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			v.put(nm, p, 0.0, 1.0, tint(slot), 0.0, -10000.0 + p.y)
	# front and side cutaway walls
	for x in range(W):
		v.put("vx_int_wall_front", Vector2((x + 0.5) * T, H * T + 3.0), 0.0, 1.0, tint(HALL_SLOT), 0.0, H * T + 3.0)
	for y in range(H):
		v.put("vx_int_wall_side", Vector2(-3.0, (y + 0.5) * T), 0.0, 1.0, tint(HALL_SLOT))
		v.put("vx_int_wall_side", Vector2(W * T + 3.0, (y + 0.5) * T), 0.0, 1.0, tint(HALL_SLOT))
	v.put("vx_int_wall_corner", Vector2(-3, -3), 0.0, 1.0, tint(HALL_SLOT))
	v.put("vx_int_wall_corner", Vector2(W * T + 3, -3), 0.0, 1.0, tint(HALL_SLOT))
	v.put("vx_int_wall_corner_low", Vector2(-3, H * T + 3), 0.0, 1.0, tint(HALL_SLOT))
	v.put("vx_int_wall_corner_low", Vector2(W * T + 3, H * T + 3), 0.0, 1.0, tint(HALL_SLOT))
	for pr in props:
		v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[1].y)
	# displays and their holograms
	for d in displays:
		var inf: Dictionary = items.info(d.item)
		d.info = inf
		v.put("vx_int_pedestal", d.p, 0.0, 1.0, tint(ZONE_SLOT + d.zone))
		var m := str(inf.model)
		if m != "" and v.has_sprite(m):
			var sc := float(inf.scale)
			if sc < 0.0:
				var s = v.sprite(m)
				sc = -sc / maxf(float(s.w), float(s.h))
			var bob := sin(t0 * 2.0 + d.p.x * 0.05) * 1.5
			var pop := 1.0 + 0.4 * maxf(0.0, 1.0 - (t0 - float(d.t)) * 2.0) if d.t >= 0.0 else 1.0
			var lift := (6.0 + 3.0) * 1.5 + bob
			var spin: float = t0 * 0.9 + d.p.x * 0.1
			var fl := 0.0 if near != d else 0.25 + 0.25 * sin(t0 * 8.0)
			v.put(m, d.p, spin, sc * pop, Color(0, 0, fl, 1), lift, d.p.y + 0.2)
	# people
	for k in keepers:
		var kp: Vector2 = k[0]
		v.put("vx_chr_keeper", kp, PI * 0.5 + sin(t0 * 0.7 + kp.x) * 0.5, 1.0, tint(ZONE_SLOT + k[1]))
	for n in npcs:
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(n.slot), bounce(n.walk, n.wait <= 0.0))
	v.put(frame("vx_chr_player", player.walk, player.moving), player.p, player.face, 1.0, Color(0, 0, 0, 1), bounce(player.walk, player.moving))
	# lights: the nearest few lamps around the camera, plus the active display
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(cam) < b.distance_to(cam))
	for i in range(mini(9, ls.size())):
		v.add_light(ls[i], 34.0, 150.0, Color(1.0, 0.86, 0.62), 0.8)
	v.add_light(door + Vector2(0, -6), 20.0, 70.0, Color(0.4, 0.9, 1.0), 0.8)
	if near is Dictionary:
		v.add_light(near.p, 16.0, 60.0, Color(0.45, 0.95, 1.0), 1.0 + flash)

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return base + ("_walk0" if int(dist / 9.0) % 2 == 0 else "_walk1")

func bounce(dist: float, moving: bool) -> float:
	return absf(sin(dist / 9.0 * PI)) * 1.2 if moving else 0.0

## Screen position of a room point at a height (for the shop panel).
func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale
