extends Node2D
## A station hangar deck: a row of landing bays along the space doors, a
## walkway along the south side and a lift up to the exchange concourse.
## Your ship lands on its assigned bay; if its hull has a walkable interior
## it is drawn as a cutaway (bridge, crafting room, cargo bay, stern ramp)
## and you start in the pilot seat: walk aft, down the ramp and over to the
## lift. To leave, walk back aboard, sit down and launch. Smaller hulls park
## whole and you board them at the bay. The other bays hold traffic that
## lands, parks and launches, with ground crew on the walkway. Same fixed
## 40-degree camera and voxel shader as the exchange; static floors are
## baked once (Voxel.Baked). Hosted by exchange_dock.gd.
##
## v0.24: your active companion bot follows you (companion_follow.gd).
## v0.24: loader robots wait by your bay and carry cargo crates between the
## ship's ramp and a pile on the hangar floor whenever the crates aboard
## change (selling, buying, loading: hold.gd take_moves()); they roll out to
## meet the ship when it lands. Storage fittings aboard open the inventory
## panel (win_inventory.gd).
##
## Room space: world units, +x east, +y south. Tiles are 16 voxels = 24 wu.

const Voxel := preload("res://src/art/voxel.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Refit := preload("res://src/core/refit.gd")
const Dock := preload("res://src/stations/exchange_dock.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const DecorMode := preload("res://src/stations/decor_mode.gd")

const T := 24.0
const V := 1.5
const W := 46                   # deck width (tiles)
const H := 35                   # deck depth (tiles)
const BAYS := 4
const BAY_W := 11               # bay width (tiles)
const BAY_X0 := 1               # first bay's west column
const BAY_D := 26               # bays run rows 0..25; walkway below
const VIEW_DEG := 40.0
const ZOOM := 3.0
const SPEED := 104.0
const SLOT := 56
const LIFT_P := Vector2(41.5, 31.0)   # concourse lift (tiles)
const ARRIVE_T := 5.0           # seconds of landing inside the hangar
const LAUNCH_T := 4.0
const TRAFFIC := ["vx_ship_leviathan", "vx_ship_packhorse", "vx_ship_nomad", "vx_ship_mule", "vx_ship_lodestar", "vx_ship_tender"]

var g
var opts := {}
var vox
var floor_layer
var world: Node2D
var bg: ColorRect
var hud
var t := 0.0
var zoom := ZOOM
var zoom_now := 1.7             # eases from the wide landing view to zoom
var player := {"p": Vector2.ZERO, "face": -PI * 0.5, "walk": 0.0, "moving": false, "seated": false}
var cam := Vector2.ZERO
var solids: Array = []
var props: Array = []           # [model, pos, angle, slot, lift, order]
var statics: Array = []
var lamps: Array = []
var npcs: Array = []
var traffic: Array = []         # one per other bay: {bay, model, state, k, wait}
var bay := 1                    # your bay
var hull_key := ""
var ship                        # ShipLayout of your hull (null = no interior)
var near = null                 # {"kind", "p"}
var arrive := -1.0              # landing 0..1 (-1: landed)
var arrive_hold := -1.0         # dev: freeze the landing here
var launch := -1.0              # launch 0..1 (-1: not launching)
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var outside                     # hides anything beyond the space doors
var bots: Array = []            # loader robots: {p, home, path, job, carry, face, wait, k}
var jobs: Array = []            # crates to move: {dir: "off"/"on", size}
var pile: Array = []            # crate sizes on the floor pile by your bay
var poll_t := 0.0
var modal = null                # inventory panel while open
var buddy                       # your companion bot on foot (companion_follow.gd)
var decor_ui                    # v0.25: decor in your ship and the Decorate mode (decor_mode.gd)
const BOT_SPEED := 64.0
var rng := RandomNumberGenerator.new()

func setup(game, o := {}):
	g = game
	opts = o
	rng.seed = 777 + int(o.get("wi", 0)) * 13
	bay = clampi(int(o.get("bay", 1)), 0, BAYS - 1)
	bg = ColorRect.new()
	bg.color = Color("#05070a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	vox.material.set_shader_parameter("sun_power", 0.9)
	vox.material.set_shader_parameter("bands", 14.0)
	vox.material.set_shader_parameter("grain", 0.1)
	vox.material.set_shader_parameter("amb_col", Color(0.24, 0.26, 0.32))
	vox.set_tint(SLOT, Color("#e0823a"))
	if g != null and g.get("db") != null:
		# crate labels: ore colours, freight and contraband livery
		for i in range(mini(g.db.res_count, 48)):
			vox.tints_img.set_pixel(i, 0, Color(str(g.db.res(i).color)))
		vox.tints_img.set_pixel(62, 0, Color("#2ab8a0"))
		vox.tints_img.set_pixel(63, 0, Color("#8a4ad0"))
		vox.tints_tex.update(vox.tints_img)
	if g != null and g.get("S") != null:
		vox.set_tint(Refit.PAINT_SLOT, Refit.paint_color(g.S, int(g.S.hull_id)))
	if g != null and g.get("personal") != null:
		g.personal.apply_tints(vox)
	build()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -90, W * T + 80, H * T + 130), draw_statics)
	world.add_child(floor_layer)
	world.add_child(vox)
	outside = OutsideMask.new(self)
	world.add_child(outside)
	hud = Hud.new(self)
	add_child(hud)
	if g != null:
		decor_ui = DecorMode.new(self)
		add_child(decor_ui)
	# where you start: at the helm after a landing, at the lift coming down
	# from the concourse, beside a whole-parked hull otherwise
	if bool(o.get("from_lift", false)):
		player.p = LIFT_P * T + Vector2(0, 14)
		player.face = -PI * 0.5
	elif ship != null:
		player.p = ship.seat_p
		player.seated = true
	else:
		player.p = board_p() + Vector2(0, 10)
	if bool(o.get("arrive", false)) and not g.smoke:
		arrive = 0.3
	var args := OS.get_cmdline_user_args()
	var zi := args.find("--hg-zoom")
	if zi >= 0 and zi + 1 < args.size():
		zoom = float(args[zi + 1])
	var j := args.find("--hg-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
		player.seated = false
		player.moving = true
	var ai := args.find("--hg-arrive")
	if ai >= 0 and ai + 1 < args.size():
		arrive_hold = float(args[ai + 1])
		arrive = arrive_hold
	var li := args.find("--hg-launch")
	if li >= 0 and li + 1 < args.size():
		launch = float(args[li + 1])
	if args.has("--hg-bench"):
		open_bench.call_deferred()
	if args.has("--hg-stock") and g.get("gear") != null:
		# dev: stock the ship's storage for renders
		var gp = g.personal
		for k in ["light", "medium", "heavy"]:
			gp.grant("torso", k)
		gp.grant("helmet", "combat")
		gp.wear("helmet", "")
		g.gear.st().rack = [{"key": "rifle", "r": 0}, {"key": "shotgun", "r": 1}, {"key": "smg", "r": 0}, {"key": "energy", "r": 3}]
		g.gear.st().fridge = {"noodles": 4, "tea": 3, "skewers": 2}
	if args.has("--hg-inv"):
		open_inventory.call_deferred(args[args.find("--hg-inv") + 1] if args.find("--hg-inv") + 1 < args.size() else "")
	if args.has("--hg-robots"):
		# dev: robots busy carrying crates both ways
		for sz in ["2x2", "1x2", "1x1", "2x2", "1x1"]:
			jobs.append({"dir": "off" if jobs.size() % 2 == 0 else "on", "size": sz})
			if jobs.back().dir == "on":
				pile.append(sz)
		for k in range(5):
			pile.append(["2x2", "1x1", "1x2"][k % 3])
	if g != null and g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	cam = player.p
	_process(0.0)

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func bay_centre(b: int) -> Vector2:
	return Vector2((BAY_X0 + b * BAY_W + BAY_W * 0.5) * T, 11.5 * T)

## Where you board a hull that parks whole: the foot of its bay.
func board_p() -> Vector2:
	return ship.ramp_foot() + Vector2(0, 0.6 * T) if ship != null else bay_centre(bay) + Vector2(0, 7.5 * T)

# --------------------------------------------------------------- layout

func build():
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	solids.append(Rect2(-40, rh, rw + 80, 40))
	# floors: bays (plating, yellow pad edges), walkway (hall floor, light line)
	for y in range(H):
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var nm := "vx_int_floor_dark"
			var ang := 0.0
			if y < BAY_D:
				nm = "vx_int_bay_floor"
				var bx := (x - BAY_X0) % BAY_W
				if y == BAY_D - 1:
					nm = "vx_int_floor_hazard"
					ang = PI
				elif x >= BAY_X0 and (bx == 0 or bx == BAY_W - 1):
					nm = "vx_int_bay_edge"
					ang = -PI * 0.5 if bx == 0 else PI * 0.5
			elif y == BAY_D + 2:
				nm = "vx_int_floor_line"
			statics.append([nm, p, ang, SLOT, 0.0, -10000.0 + y * T])
	# wall panels between the space doors (the doors are drawn live: they open)
	for b in range(BAYS):
		var c := bay_centre(b)
		props.append(["vx_int_bay_console", c + Vector2(-4.6 * T, 13.0 * T), 0.0, SLOT, 0.0, c.y + 13.0 * T])
		solids.append(Rect2(c + Vector2(-4.6 * T - 6, 13.0 * T - 5), Vector2(12, 10)))
		lamps.append(c + Vector2(0, -6.0 * T))
		lamps.append(c + Vector2(0, 0.0))
		lamps.append(c + Vector2(0, 7.0 * T))
	for x in [0, W - 1]:
		props.append(["vx_int_wall_back", Vector2((x + 0.5) * T, -4.5), 0.0, SLOT, 0.0, -4.5])
	# bay dividers: low walls with pillars, open at the walkway end
	for b in range(BAYS + 1):
		var dx := (BAY_X0 + b * BAY_W) * T
		for y in range(1, BAY_D - 3):
			props.append(["vx_int_wall_low_side", Vector2(dx, (y + 0.5) * T), 0.0, SLOT, 0.0, (y + 0.5) * T])
		solids.append(Rect2(dx - 4, 0, 8, (BAY_D - 3) * T))
		props.append(["vx_int_wall_corner", Vector2(dx, (BAY_D - 2.8) * T), 0.0, SLOT, 0.0, (BAY_D - 2.8) * T])
	# walkway: the lift up to the concourse, benches and crates
	var lp := LIFT_P * T
	statics.append(["vx_int_floor_grate", lp, 0.0, SLOT, 0.0, -9000.0])
	props.append(["vx_int_wall_corner", lp + Vector2(-14, -12), 0.0, SLOT, 0.0, lp.y - 12])
	props.append(["vx_int_wall_corner", lp + Vector2(14, -12), 0.0, SLOT, 0.0, lp.y - 12])
	props.append(["vx_int_terminal", lp + Vector2(-26, 0), PI, SLOT, 0.0, lp.y])
	solids.append(Rect2(lp + Vector2(-32, -5), Vector2(12, 10)))
	lamps.append(lp)
	for k in range(4):
		var cp := Vector2((4.0 + k * 10.0) * T, 33.4 * T)
		props.append(["vx_int_crates" if k % 2 == 0 else "vx_int_bench", cp, 0.0, SLOT, 0.0, cp.y])
		solids.append(Rect2(cp - Vector2(12, 8), Vector2(24, 16)))
		lamps.append(cp + Vector2(0, -2 * T))
	# your ship
	hull_key = str(opts.get("hull", ""))
	if hull_key == "" and g != null and g.get("db") != null:
		hull_key = str(g.db.hull(int(g.S.hull_id)).key)
	if ShipLayout.has_interior(hull_key):
		var hd: Dictionary = {}
		if g != null and g.get("db") != null:
			for h in g.db.data.HULLS:
				if str(h.key) == hull_key:
					hd = h
		ship = ShipLayout.new(hull_key, bay_centre(bay), hull_dims("vx_ship_" + hull_key), hd)
		ship.build(self, hold_fill())
	else:
		var c1 := bay_centre(bay)
		solids.append(Rect2(c1 - Vector2(3.0 * T, 6.0 * T), Vector2(6.0 * T, 12.0 * T)))
	# clamps and a fuel cart on every bay; traffic on the others
	for b in range(BAYS):
		var c2 := bay_centre(b)
		for cl in [Vector2(-5.0, -6), Vector2(5.0, -6), Vector2(-5.0, 6), Vector2(5.0, 6)]:
			props.append(["vx_int_clamp", c2 + cl * T, 0.0, SLOT, 0.0, c2.y + cl.y * T])
		props.append(["vx_int_fuel_cart", c2 + Vector2(4.4 * T, 12.6 * T), 0.0, SLOT, 0.0, c2.y + 12.6 * T])
		solids.append(Rect2(c2 + Vector2(4.4 * T - 12, 12.6 * T - 7), Vector2(24, 14)))
		if b == bay:
			continue
		var st := "parked" if rng.randf() < 0.7 else "empty"
		traffic.append({"bay": b, "model": TRAFFIC[rng.randi() % TRAFFIC.size()], "state": st, "k": 0.0,
			"wait": rng.randf_range(6.0, 40.0)})
		solids.append(Rect2(c2 - Vector2(4.6 * T, 10.5 * T), Vector2(9.2 * T, 21 * T)))
	setup_bots()
	# ground crew and pilots
	for k in range(10):
		npcs.append({"p": rand_spot(), "to": rand_spot(), "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if k % 3 else "pilot", "speed": rng.randf_range(34.0, 56.0), "face": 0.0, "walk": rng.randf() * 10.0})

## How full your hold is (0..1): the cargo bay shows that many containers.
func hold_fill() -> float:
	if g == null or g.get("ship") == null:
		return 0.0
	var cap := float(g.ship.st.get("cap", 0))
	return clampf(float(g.total(g.S.cargo)) / cap, 0.0, 1.0) if cap > 0.0 else 0.0

func rand_spot() -> Vector2:
	for _i in range(30):
		var p := Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(BAY_D - 1.0, H - 2.2) * T)
		if not blocked(p, 8.0):
			return p
	return Vector2(W * 0.5 * T, (H - 3) * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	if ship != null and ship.blocked(box, p):
		return true
	if decor_ui != null and decor_ui.blocks(box):
		return true
	return false

func floor_z(p: Vector2) -> float:
	return ship.floor_z(p) if ship != null else 0.0

func door_open(b: int) -> bool:
	if b == bay:
		return arrive >= 0.0 or launch >= 0.0
	for tr in traffic:
		if int(tr.bay) == b:
			return tr.state == "landing" or tr.state == "launching"
	return false

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	if arrive >= 0.0:
		arrive = arrive_hold if arrive_hold >= 0.0 else arrive + dt / ARRIVE_T
		if arrive >= 1.0:
			arrive = -1.0
			baked_scale = Vector2.ZERO      # re-bake with the cutaway deck
			g.audio.play("tick", Vector2.ZERO)
	if launch >= 0.0:
		launch += dt / LAUNCH_T
		if launch >= 1.0 and not g.smoke:
			launch = 1.0
			var host = g.get("exchange")
			if host != null and host.has_method("launch_done"):
				host.launch_done()
	if bench_layer >= 0 and not g.rewards.is_open():
		g.rewards.layer = bench_layer
		bench_layer = -1
	var busy: bool = g.get("exchange") != null and g.exchange.busy()
	# repairing a damage spot aboard (damage.gd): you stay put until it's done
	var fixing: bool = g.get("damage") != null and g.damage.busy()
	if fixing:
		player.moving = false
		g.damage.step_fix(dt)
	if arrive < 0.0 and launch < 0.0 and not player.seated and not busy and modal == null and not fixing:
		walk(dt)
	for n in npcs:
		step_npc(n, dt)
	step_bots(dt)
	for tr in traffic:
		step_traffic(tr, dt)
	update_near()
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, floor_z(player.p) * vt)
	var wide := arrive >= 0.0 or launch >= 0.0
	if wide:
		focus = bay_centre(bay) - Vector2(0, 2.0 * T)
	var zt := minf(zoom, 1.15) if wide else zoom
	zoom_now = lerpf(zoom_now, zt, minf(1.0, dt * 2.5)) if dt > 0.0 else zt
	if absf(zoom_now - zt) < 0.01:
		zoom_now = zt
	cam = cam.lerp(focus, minf(1.0, dt * 4.0)) if dt > 0.0 else focus
	var hw := vs.x * 0.5 / zoom_now
	var hh := vs.y * 0.5 / (zoom_now * sy)
	cam.x = clampf(cam.x, minf(hw - 30.0, W * T * 0.5), maxf(W * T - hw + 30.0, W * T * 0.5))
	cam.y = clampf(cam.y, hh - 200.0, maxf(H * T - hh + 40.0, hh - 200.0))
	world.scale = Vector2(zoom_now, zoom_now * sy)
	world.position = (vs * 0.5 - cam * world.scale).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	vox.view_tan = vt
	if world.scale != baked_scale:
		baked_scale = world.scale
		floor_layer.bake(world.scale, vt)
	vox.queue_redraw()
	hud.queue_redraw()

func walk(dt: float):
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.moving = dir.length() > 0.1
	if not player.moving:
		return
	var p: Vector2 = player.p
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var step: Vector2 = dir * SPEED * dt
	if not blocked(p + Vector2(step.x, 0), 6.0):
		p.x += step.x
	if not blocked(p + Vector2(0, step.y), 6.0):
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
		n.to = rand_spot()
		return
	n.face = lerp_angle(float(n.face), v.angle(), minf(1.0, dt * 10.0))
	n.p = np
	n.walk += v.length()

## Station traffic: parked hulls launch out of the space door after a while,
## empty bays take the next arrival.
func step_traffic(tr: Dictionary, dt: float):
	match str(tr.state):
		"parked", "empty":
			tr.wait -= dt
			if tr.wait <= 0.0:
				tr.state = "launching" if tr.state == "parked" else "landing"
				tr.k = 0.0
				if tr.state == "landing":
					tr.model = TRAFFIC[rng.randi() % TRAFFIC.size()]
		"landing", "launching":
			tr.k += dt / 6.0
			if tr.k >= 1.0:
				tr.state = "parked" if tr.state == "landing" else "empty"
				tr.wait = rng.randf_range(20.0, 60.0)

func update_near():
	near = null
	if arrive >= 0.0 or launch >= 0.0:
		return
	if ship != null:
		near = ship.near(player.p, bool(player.seated))
		# battle damage aboard takes priority over the fittings beside it
		if not player.seated and g != null and g.get("damage") != null:
			var ds = g.damage.near_spot(ship, player.p)
			if ds != null:
				near = ds
	elif player.p.distance_to(board_p()) < 30.0:
		near = {"kind": "board", "p": board_p()}
	if player.p.distance_to(LIFT_P * T) < 26.0:
		near = {"kind": "lift", "p": LIFT_P * T}

func _unhandled_input(e: InputEvent):
	if g == null or arrive >= 0.0 or launch >= 0.0:
		return
	if g.rewards.has_method("is_open") and g.rewards.is_open():
		return
	if modal != null:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_E or e.keycode == KEY_ENTER:
			interact()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_SPACE and player.seated:
			start_launch()
			get_viewport().set_input_as_handled()

func interact():
	if player.seated:
		player.seated = false
		player.p = ship.seat_p + Vector2(0, 14)
		player.face = PI * 0.5
		return
	if near == null or (g.get("damage") != null and g.damage.busy()):
		return
	match str(near.kind):
		"repair":
			if g.damage.start_fix(str(near.id)):
				var to: Vector2 = near.p - player.p
				if to.length() > 1.0:
					player.face = to.angle()
		"seat":
			player.seated = true
			player.p = ship.seat_p
			player.face = -PI * 0.5
		"board":
			start_launch()
		"bench":
			open_bench()
		"cargo":
			open_inventory("hold")
		"storage":
			open_inventory(InvWin.focus_for(str(near.get("what", ""))))
		"lift":
			var host = g.get("exchange")
			if host != null and host.has_method("to_concourse"):
				host.to_concourse()

## The crafting bench aboard: the game's bench card, lifted above the
## hangar (its layer normally sits under the scene layer) until it closes.
var bench_layer := -1

func open_bench():
	if bench_layer < 0:
		bench_layer = g.rewards.layer
	g.rewards.layer = 70
	g.rewards.open_bench()

func _exit_tree():
	if bench_layer >= 0 and g != null:
		g.rewards.layer = bench_layer

## Request launch: the bay door opens, the hull lifts and leaves through it.
func start_launch():
	if launch >= 0.0:
		return
	launch = 0.0
	player.seated = true
	if g.get("hold") != null:
		g.hold.seen = {}                # next dock starts a fresh count
	baked_scale = Vector2.ZERO          # the cutaway deck goes with the ship
	g.audio.play("tick", Vector2.ZERO)
	if g.smoke:
		launch = 1.0

# ------------------------------------------------------------ inventory

func open_inventory(focus := ""):
	if modal != null:
		return
	modal = InvWin.SidePanel.new(g, focus)
	add_child(modal)
	modal.closed.connect(func():
		modal = null
		if ship != null and g.get("hold") != null:
			ship.refresh_crates(g.hold))

# --------------------------------------------------------- loader robots

## Where the robots park, pick crates up and drop them.
func bot_home(i: int) -> Vector2:
	return bay_centre(bay) + Vector2((-2.2 - 0.9 * i) * T, 12.4 * T)

func pile_p() -> Vector2:
	return bay_centre(bay) + Vector2(-3.6 * T, 11.0 * T)

func ramp_top() -> Vector2:
	return ship.tile(ship.cc, ship.deck + 0.25) if ship != null else board_p()

func ramp_low() -> Vector2:
	return ship.ramp_foot() + Vector2(0, 0.5 * T) if ship != null else board_p()

func setup_bots():
	if g == null or g.get("hold") == null:
		return
	g.hold.settle()                     # after a hull change
	var n := 2
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	if ShipLayout.size_rank(str(h.get("cls", "M"))) >= 2:
		n = 3
	for i in range(n):
		bots.append({"p": bot_home(i), "home": bot_home(i), "path": [], "job": {}, "carry": "", "face": -PI * 0.5, "wait": 0.0, "k": 0.0})
	poll_bots(true)
	if bool(opts.get("arrive", false)):
		# roll out to meet the ship at its ramp
		for i in range(bots.size()):
			bots[i].wait = ARRIVE_T + 0.4 * i
			bots[i].path = [ramp_low() + Vector2((i - 1) * 14.0, 6.0), bots[i].home]

## Check the crates aboard against the last look and queue the difference.
func poll_bots(first := false):
	var mv: Dictionary = g.hold.take_moves()
	for sz in mv.off:
		jobs.append({"dir": "off", "size": sz})
	for sz in mv.on:
		jobs.append({"dir": "on", "size": sz})
		pile.append(sz)                  # bought goods wait on the floor
	if not first and ship != null:
		ship.refresh_crates(g.hold)

func step_bots(dt: float):
	if bots.is_empty():
		return
	poll_t -= dt
	if poll_t <= 0.0:
		poll_t = 0.5
		poll_bots()
	for b in bots:
		b.k = float(b.k) + dt
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if (b.path as Array).is_empty():
			_next_leg(b)
			continue
		var to: Vector2 = b.path[0]
		var d: Vector2 = to - b.p
		var stp := BOT_SPEED * dt
		if d.length() <= stp:
			b.p = to
			b.path.pop_front()
			if (b.path as Array).is_empty():
				_arrived(b)
		else:
			b.p = b.p + d.normalized() * stp
			b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))

## A robot with nothing to do takes the next crate job.
func _next_leg(b: Dictionary):
	if not (b.job as Dictionary).is_empty() or jobs.is_empty() or arrive >= 0.0 or launch >= 0.0:
		if (b.job as Dictionary).is_empty() and b.p.distance_to(b.home) > 2.0:
			b.path = [b.home]
		return
	var j: Dictionary = jobs.pop_front()
	b.job = {"dir": j.dir, "size": j.size, "stage": "fetch"}
	if j.dir == "off":
		b.path = [ramp_low(), ramp_top()]
	else:
		b.path = [pile_p() + Vector2(10, 4)]

func _arrived(b: Dictionary):
	var j: Dictionary = b.job
	if j.is_empty():
		return
	if j.stage == "fetch":
		j.stage = "deliver"
		b.wait = 0.5
		if j.dir == "off":
			b.carry = j.size
			b.path = [ramp_low(), pile_p() + Vector2(10, 4)]
		else:
			var i := pile.find(j.size)
			if i >= 0:
				pile.remove_at(i)
			b.carry = j.size
			b.path = [ramp_low(), ramp_top()]
	else:
		b.wait = 0.4
		if j.dir == "off":
			pile.append(b.carry)
			while pile.size() > 18:
				pile.pop_front()
		b.carry = ""
		b.job = {}
		b.path = [ramp_low(), b.home] if j.dir == "on" else [b.home]

func draw_bots(v):
	var pp := pile_p()
	for i in range(pile.size()):
		var lay := i / 6
		var q := i % 6
		var cp := pp + Vector2(float(q % 3 - 1) * 13.0, float(q / 3) * 13.0)
		v.put("vx_int_crate_" + str(pile[i]), cp, 0.0, 0.85 if str(pile[i]) == "2x2" else 1.0, tint(SLOT), lay * 14.0, cp.y + lay * 0.5)
	for b in bots:
		if not visible_at(b.p, 30.0):
			continue
		var z := floor_z(b.p) + absf(sin(float(b.k) * 9.0)) * 0.4
		v.put("vx_int_loader_bot", b.p, float(b.face), 1.0, tint(SLOT), z, b.p.y + 0.2)
		if str(b.carry) != "":
			v.put("vx_int_crate_" + str(b.carry), b.p, float(b.face), 0.8 if str(b.carry) == "2x2" else 1.0, tint(SLOT), z + 13.5, b.p.y + 0.3)
		v.add_light(b.p + Vector2.from_angle(float(b.face)) * 8.0, z + 12.0, 24.0, Color(0.4, 0.95, 1.0), 0.5)

# ----------------------------------------------------------------- draw

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	if ship != null and arrive < 0.0 and launch < 0.0:
		ship.draw_statics(v)
	for l in lamps:
		v.add_light(l, 40.0, 200.0, Color(1.0, 0.86, 0.66), 0.6)

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

## Every hull is drawn at the same scale, SHIP_K times its flight model, so
## ships in the hangar are to scale with each other and with people: a
## scout is a few strides long, a capital hull fills its bay.
func fit_scale(_m: String) -> float:
	return ShipLayout.SHIP_K

## A hull model's footprint in voxels: [length, beam].
func hull_dims(m: String) -> Vector2:
	var s = vox.sprite(m) if vox != null else null
	if s == null:
		return Vector2(72, 40)
	return Vector2(float(s.w), float(s.h))

func hull_len(m: String) -> float:
	return hull_dims(m).x * V * ShipLayout.SHIP_K

## The space door (vx_int_bay_door_tall): 11 tiles wide, its opening 160 x
## 88 voxels, so every hull at SHIP_K fits through it.
const DOOR_SCALE := 1.0
const HOVER_Z := 2.0
const DOOR_Y := -4.5

## A whole hull on a bay: k = 0 parked, 1 gone out through the door. It
## lifts just off the deck and slides north through the door opening; from
## the moment its nose meets the doorway the door frame and the atmosphere
## field are drawn over it, so it passes through, never over, the door.
## Your own hull wears its paint scheme (refit.gd); everyone else's is factory.
func paint_tint() -> Color:
	if g == null or g.get("S") == null or Refit.paint_color(g.S, int(g.S.hull_id)).a <= 0.0 or hull_key != str(g.db.hull(int(g.S.hull_id)).key):
		return Color(0, 0, 0, 1)
	return tint(Refit.PAINT_SLOT)

func draw_hull(v, m: String, b: int, k: float, _sc := 1.0, paint := Color(0, 0, 0, 1)):
	var c := bay_centre(b)
	var half := hull_len(m) * 0.5
	var slide := smoothstep(0.3, 1.0, k)
	var p := c + Vector2(0, -slide * (c.y + half + 2.0 * T))
	var z := lerpf(1.0, HOVER_Z, smoothstep(0.0, 0.3, k))
	if k > 0.0:
		for ex in [-1.6, 1.6]:
			v.add_light(p + Vector2(ex * T, half), z + 10.0, 110.0, Color(1.0, 0.55, 0.25), 1.4 * minf(1.0, k * 4.0))
	var order: float = c.y + half if p.y - half > DOOR_Y + 0.5 * T else DOOR_Y - 6.0
	if visible_at(p, half + 60.0, z) and p.y + half > DOOR_Y - 2.0 * T:
		v.put(m, p, -PI * 0.5, fit_scale(m), paint, z, order)

func draw_room(v):
	for b in range(BAYS):
		var c := bay_centre(b)
		v.put("vx_int_bay_door_tall" if door_open(b) else "vx_int_bay_door_tall_shut", Vector2(c.x, DOOR_Y), 0.0, DOOR_SCALE, tint(SLOT), 0.0, DOOR_Y)
		if door_open(b):
			v.add_light(Vector2(c.x, 6.0), 30.0, 160.0, Color(0.4, 0.75, 1.0), 0.9)
	for pr in props:
		if visible_at(pr[1], 120.0, pr[4]):
			v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[5])
	for tr in traffic:
		match str(tr.state):
			"parked":
				draw_hull(v, str(tr.model), int(tr.bay), 0.0)
			"launching":
				draw_hull(v, str(tr.model), int(tr.bay), float(tr.k))
			"landing":
				draw_hull(v, str(tr.model), int(tr.bay), 1.0 - float(tr.k))
	# your ship: landing and launching as a whole hull, the cutaway between
	var mine := "vx_ship_" + hull_key
	if arrive >= 0.0:
		draw_hull(v, mine, bay, 1.0 - smoothstep(0.0, 0.9, arrive), 1.05, paint_tint())
		v.add_light(bay_centre(bay), 4.0, 160.0, Color(1.0, 0.75, 0.3), 0.6 + 0.4 * sin(t * 6.0))
	elif launch >= 0.0:
		draw_hull(v, mine, bay, launch, 1.05, paint_tint())
	elif ship != null:
		ship.draw_live(v, self)
		if decor_ui != null:
			decor_ui.draw(v)
		if g != null and g.get("damage") != null:
			g.damage.draw_hangar(v, ship, t)
	else:
		draw_hull(v, mine, bay, 0.0, 1.0, paint_tint())
	for n in npcs:
		if not visible_at(n.p, 30.0):
			continue
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(SLOT), floor_z(n.p) + bounce(n.walk, n.wait <= 0.0), n.p.y + 0.1)
	draw_bots(v)
	if buddy != null:
		buddy.draw(v)
	if arrive < 0.0 and launch < 0.0:
		var pm := "vx_chr_player_idle" if player.seated else frame("vx_chr_player", player.walk, player.moving)
		var order: float = player.p.y + 0.1
		var pz := floor_z(player.p) + bounce(player.walk, player.moving and not player.seated)
		if player.seated:
			order = player.p.y - 1.0
			pz += 3.0
		if g != null and g.get("personal") != null:
			g.personal.draw(v, player.p, player.face, pz, order, pm.trim_prefix("vx_chr_player_"))
		else:
			v.put(pm, player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, order)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(5, ls.size())):
		v.add_light(ls[i], 40.0, 200.0, Color(1.0, 0.86, 0.66), 0.7)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 50.0, Color(0.45, 0.95, 1.0), 1.0)

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return base + ("_walk0" if int(dist / 9.0) % 2 == 0 else "_walk1")

func bounce(dist: float, moving: bool) -> float:
	return absf(sin(dist / 9.0 * PI)) * 1.2 if moving else 0.0

func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale

## Bay numbers, the docking card while landing, the prompt for what you're at.
## Beyond the space doors is open space: anything out there (a ship halfway
## out of a door) is hidden above the door tops, so ships always read as
## passing through the doors, never over them.
class OutsideMask extends Node2D:
	var room
	func _init(r):
		room = r
	func _process(_dt):
		queue_redraw()
	func _draw():
		var vt: float = room.vox.view_tan
		var top: float = room.DOOR_Y - 90.0 * room.V * vt - 2.0
		draw_rect(Rect2(-400, top - 4000, room.W * room.T + 800, 4000), room.bg.color)

class Hud extends Control:
	var room
	var font: Font
	func _init(r):
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font = ThemeDB.fallback_font
		if r.g != null and r.g.get("ui") != null and r.g.ui.get("ui_caps") != null:
			font = r.g.ui.ui_caps

	func _draw():
		var f := ThemeDB.fallback_font
		for b in range(room.BAYS):
			var c: Vector2 = room.bay_centre(b)
			var sp: Vector2 = room.to_screen(c + Vector2(-4.6 * room.T, 10.2 * room.T), 22.0)
			var col := Color("#ffb347") if b == room.bay else Color(0.6, 0.75, 0.9)
			draw_string(font, sp + Vector2(-30, 0), "BAY 0" + str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
		var lp: Vector2 = room.to_screen(room.LIFT_P * room.T, 30.0)
		draw_string(font, lp + Vector2(-60, -10), "CONCOURSE LIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.5, 0.95, 1.0))
		var vs := get_viewport_rect().size
		if room.arrive >= 0.0:
			_card(f, room.arrive)
			return
		if room.ship != null and room.arrive < 0.0 and room.launch < 0.0 and room.g.get("damage") != null:
			room.g.damage.draw_hangar_fx(self, room, f)
		var msg := ""
		if room.launch >= 0.0:
			msg = "Launching  ·  bay door open"
		elif room.g.get("damage") != null and room.g.damage.busy():
			msg = "Repairing…  %d%%" % int(room.g.damage.fix_progress() * 100.0)
		elif room.player.seated:
			msg = "[E] Leave pilot seat     [Space] Launch"
		elif room.near is Dictionary:
			msg = str(room.near.label) if str(room.near.kind) == "repair" else {"seat": "[E] Take the pilot seat", "bench": "[E] Crafting bench", "cargo": "[E] Cargo hold and crates", "storage": "[E] Ship storage",
				"lift": "[E] Lift to the concourse", "board": "[E] Board and launch"}.get(str(room.near.kind), "")
		else:
			msg = "WASD walk"
		var w := 380.0
		draw_rect(Rect2(vs.x * 0.5 - w * 0.5, vs.y - 64, w, 32), Color(0.02, 0.04, 0.07, 0.85))
		draw_rect(Rect2(vs.x * 0.5 - w * 0.5, vs.y - 64, w, 32), Color(0.4, 0.9, 1.0, 0.8), false, 1.5)
		draw_string(f, Vector2(vs.x * 0.5 - w * 0.5, vs.y - 42), msg, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color.WHITE)
		draw_string(font, Vector2(18, 32), str(room.opts.get("label", "EXCHANGE")) + "  ·  HANGAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffb347"))
		draw_string(f, Vector2(18, 52), "Bay 0%d  ·  %s" % [room.bay + 1, str(room.g.db.hull(int(room.g.S.hull_id)).name)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.8, 0.9))

	func _card(f: Font, a: float):
		var steps: Array = room.Dock.dock_steps(room.bay)
		var bx := Rect2(18, 18, 380, 30 + steps.size() * 24)
		draw_rect(bx, Color(0.02, 0.04, 0.07, 0.88))
		draw_rect(bx, Color(1.0, 0.7, 0.3, 0.9), false, 1.5)
		draw_string(f, Vector2(30, 40), "DOCKING  ·  " + str(room.opts.get("label", "HANGAR")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffb347"))
		for i in range(steps.size()):
			var st0: float = steps[i][1]
			var st1: float = steps[i + 1][1] if i + 1 < steps.size() else 1.0
			var done: bool = a >= st1 or i == 0
			var cur: bool = a >= st0 and not done
			var mark := "✓" if done else ("›" if cur else "·")
			var col := Color(0.55, 0.95, 0.6) if done else (Color.WHITE if cur else Color(0.5, 0.55, 0.65))
			draw_string(f, Vector2(32, 66 + i * 24), mark + "  " + str(steps[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
