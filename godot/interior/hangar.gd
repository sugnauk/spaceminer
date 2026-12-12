extends Node2D
## A station hangar deck: a row of landing bays along the space doors, a
## walkway along the south side and a lift up to the exchange concourse.
## Your ship sits on its assigned bay; if its hull has a walkable interior it
## is drawn as a cutaway (bridge, crafting room, cargo bay, stern ramp) and
## you start in the pilot seat. Other bays hold traffic: ships parked,
## landing and launching, with ground crew. Same fixed 40-degree camera and
## voxel shader as the exchange; static floors are baked once (Voxel.Baked).
##
## Room space: world units, +x east, +y south. Tiles are 16 voxels = 24 wu.

const Voxel := preload("res://src/voxel.gd")
const ShipLayout := preload("res://interior/ship_layout.gd")

const T := 24.0
const V := 1.5
const W := 46                   # deck width (tiles)
const H := 30                   # deck depth (tiles)
const BAY_W := 11               # bay width (tiles)
const BAY_X0 := 1               # first bay's west column
const BAY_D := 21               # bays run rows 0..20; walkway below
const VIEW_DEG := 40.0
const ZOOM := 3.0
var zoom := ZOOM
const SPEED := 104.0
const SLOT := 56
const LIFT_P := Vector2(41.5, 26.0)   # concourse lift (tiles)

var g
var opts := {}
var vox
var floor_layer
var world: Node2D
var bg: ColorRect
var hud
var t := 0.0
var player := {"p": Vector2.ZERO, "face": -PI * 0.5, "walk": 0.0, "moving": false, "seated": true}
var cam := Vector2.ZERO
var solids: Array = []
var props: Array = []           # [model, pos, angle, slot, lift, order]
var statics: Array = []
var lamps: Array = []
var npcs: Array = []
var traffic: Array = []         # other bays: {bay, model, state, k, scale}
var bay := 1                    # your bay
var arrive := -1.0              # landing animation 0..1 (-1: done)
var arrive_hold := -1.0         # dev: freeze the landing at this point
var ship                        # ShipLayout of your hull (null = no interior)
var near = null                 # {"kind": "seat"|"bench"|"cargo"|"lift"|"helm", "p"}
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var rng := RandomNumberGenerator.new()

func setup(game, o := {}):
	g = game
	opts = o
	rng.seed = 777
	bay = int(o.get("bay", 1))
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
	build()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -90, W * T + 80, H * T + 130), draw_statics)
	world.add_child(floor_layer)
	world.add_child(vox)
	hud = Hud.new(self)
	add_child(hud)
	if ship != null:
		player.p = ship.seat_p
		player.seated = not bool(o.get("standing", false))
	else:
		player.p = bay_centre(bay) + Vector2(0, 8.5 * T)
		player.seated = false
	var args := OS.get_cmdline_user_args()
	var zi := args.find("--hg-zoom")
	if zi >= 0 and zi + 1 < args.size():
		zoom = float(args[zi + 1])
	var j := args.find("--hg-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
		player.seated = false
		player.moving = true
	if bool(o.get("arrive", true)) and ship != null:
		arrive = 0.0
	var ai := args.find("--hg-arrive")
	if ai >= 0 and ai + 1 < args.size():
		arrive_hold = float(args[ai + 1])
		arrive = arrive_hold
	cam = player.p
	_process(0.0)

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func bay_centre(b: int) -> Vector2:
	return Vector2((BAY_X0 + b * BAY_W + BAY_W * 0.5) * T, 9.0 * T)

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
				elif bx == 0 or bx == BAY_W - 1:
					nm = "vx_int_bay_edge"
					ang = -PI * 0.5 if bx == 0 else PI * 0.5
			elif y == BAY_D + 2:
				nm = "vx_int_floor_line"
			statics.append([nm, p, ang, SLOT, 0.0, -10000.0 + y * T])
	# space doors on the north wall, one per bay, wall panels between
	for b in range(4):
		var c := bay_centre(b)
		var open: bool = b == bay or b == 2
		props.append(["vx_int_bay_door" if open else "vx_int_bay_door_shut", Vector2(c.x, -4.5), 0.0, SLOT, 0.0, -4.5])
		for sx in [-5, 4]:
			var px: float = c.x + (sx + 0.5) * T
			props.append(["vx_int_wall_back", Vector2(px, -4.5), 0.0, SLOT, 0.0, -4.5])
		# bay console with its number, clamps on the pad
		props.append(["vx_int_bay_console", c + Vector2(-4.6 * T, 11.0 * T), 0.0, SLOT, 0.0, c.y + 11.0 * T])
		solids.append(Rect2(c + Vector2(-4.6 * T - 6, 11.0 * T - 5), Vector2(12, 10)))
		lamps.append(c + Vector2(0, -2.0 * T))
		lamps.append(c + Vector2(0, 6.0 * T))
	for x in [0, W - 1]:
		props.append(["vx_int_wall_back", Vector2((x + 0.5) * T, -4.5), 0.0, SLOT, 0.0, -4.5])
	# bay dividers: low walls with pillars, open at the walkway end
	for b in range(5):
		var dx := (BAY_X0 + b * BAY_W) * T
		for y in range(1, BAY_D - 3):
			props.append(["vx_int_wall_low_side", Vector2(dx, (y + 0.5) * T), 0.0, SLOT, 0.0, (y + 0.5) * T])
		solids.append(Rect2(dx - 4, 0, 8, (BAY_D - 3) * T))
		props.append(["vx_int_wall_corner", Vector2(dx, (BAY_D - 2.8) * T), 0.0, SLOT, 0.0, (BAY_D - 2.8) * T])
	# south wall of the walkway
	# walkway dressing: lift to the concourse, benches, crates, terminals
	var lp := LIFT_P * T
	statics.append(["vx_int_floor_grate", lp, 0.0, SLOT, 0.0, -9000.0])
	props.append(["vx_int_wall_corner", lp + Vector2(-14, -12), 0.0, SLOT, 0.0, lp.y - 12])
	props.append(["vx_int_wall_corner", lp + Vector2(14, -12), 0.0, SLOT, 0.0, lp.y - 12])
	props.append(["vx_int_terminal", lp + Vector2(-26, 0), PI, SLOT, 0.0, lp.y])
	lamps.append(lp)
	for k in range(4):
		var cp := Vector2((4.0 + k * 10.0) * T, 28.4 * T)
		props.append(["vx_int_crates" if k % 2 == 0 else "vx_int_bench", cp, 0.0, SLOT, 0.0, cp.y])
		solids.append(Rect2(cp - Vector2(12, 8), Vector2(24, 16)))
		lamps.append(cp + Vector2(0, -2 * T))
	# your ship and its interior
	var hull_key := str(opts.get("hull", ""))
	if hull_key == "" and g != null and g.get("db") != null:
		hull_key = str(g.db.hull(int(g.S.hull_id)).key)
	if ShipLayout.has_interior(hull_key):
		ship = ShipLayout.new(hull_key, bay_centre(bay) + Vector2(0, 0.5 * T))
		ship.build(self)
	else:
		traffic.append({"bay": bay, "model": "vx_ship_" + hull_key, "state": "parked", "k": 0.0, "scale": 3.0, "mine": true})
	# traffic in the other bays
	var others := [["vx_ship_leviathan", "parked", 2.2], ["vx_ship_packhorse", "landing", 3.0], ["vx_ship_nomad", "parked", 3.2]]
	var oi := 0
	for b in range(4):
		if b == bay:
			continue
		var o: Array = others[oi % others.size()]
		oi += 1
		traffic.append({"bay": b, "model": o[0], "state": o[1], "k": 0.35 if o[1] == "landing" else 0.0, "scale": o[2], "mine": false})
		var c2 := bay_centre(b)
		solids.append(Rect2(c2 - Vector2(3.5 * T, 6.5 * T), Vector2(7 * T, 12 * T)))
		for cl in [Vector2(-2.5, -4), Vector2(2.5, -4), Vector2(-2.5, 4), Vector2(2.5, 4)]:
			props.append(["vx_int_clamp", c2 + cl * T, 0.0, SLOT, 0.0, c2.y + cl.y * T])
		props.append(["vx_int_fuel_cart", c2 + Vector2(3.8 * T, 7.4 * T), 0.0, SLOT, 0.0, c2.y + 7.4 * T])
	# ground crew and pilots on the walkway and round the bays
	for k in range(10):
		npcs.append({"p": rand_spot(), "to": rand_spot(), "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if k % 3 else "pilot", "speed": rng.randf_range(34.0, 56.0), "face": 0.0, "walk": rng.randf() * 10.0})

func rand_spot() -> Vector2:
	for _i in range(30):
		var p := Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(BAY_D - 1.5, H - 2.2) * T)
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
	return false

func floor_z(p: Vector2) -> float:
	return ship.floor_z(p) if ship != null else 0.0

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	if arrive >= 0.0:
		arrive = arrive_hold if arrive_hold >= 0.0 else arrive + dt / 6.0
		if arrive >= 1.0:
			arrive = -1.0
			baked_scale = Vector2.ZERO      # re-bake with the cutaway deck
			g.audio.play("tick", Vector2.ZERO)
	if arrive < 0.0 and not player.seated and not (g.get("scenes") != null and g.scenes.busy()):
		walk(dt)
	for n in npcs:
		step_npc(n, dt)
	for tr in traffic:
		if tr.state == "landing":
			tr.k = fmod(float(tr.k) + dt * 0.08, 1.0)
	update_near()
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, floor_z(player.p) * vt)
	cam = cam.lerp(focus, minf(1.0, dt * 5.0)) if dt > 0.0 else focus
	var hw := vs.x * 0.5 / zoom
	var hh := vs.y * 0.5 / (zoom * sy)
	cam.x = clampf(cam.x, minf(hw - 30.0, W * T * 0.5), maxf(W * T - hw + 30.0, W * T * 0.5))
	cam.y = clampf(cam.y, hh - 120.0, maxf(H * T - hh + 40.0, hh - 120.0))
	world.scale = Vector2(zoom, zoom * sy)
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

func update_near():
	near = null
	if ship != null:
		near = ship.near(player.p, bool(player.seated))
	if player.p.distance_to(LIFT_P * T) < 26.0:
		near = {"kind": "lift", "p": LIFT_P * T}

func _unhandled_input(e: InputEvent):
	if g == null:
		return
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_E or e.keycode == KEY_ENTER):
		interact()
		get_viewport().set_input_as_handled()

func interact():
	if player.seated:
		player.seated = false
		player.p = ship.seat_p + Vector2(0, 14)
		player.face = PI * 0.5
		return
	if near == null:
		return
	match str(near.kind):
		"seat":
			player.seated = true
			player.p = ship.seat_p
			player.face = -PI * 0.5
		"bench":
			if g.ui.has_method("open"):
				g.ui.open("craft")

# ----------------------------------------------------------------- draw

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])
	if ship != null and arrive < 0.0:
		ship.draw_statics(v)
	for l in lamps:
		v.add_light(l, 40.0, 200.0, Color(1.0, 0.86, 0.66), 0.6)

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

func draw_room(v):
	for pr in props:
		if visible_at(pr[1], 120.0, pr[4]):
			v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[5])
	# traffic: hulls scaled up to hangar size, landing ones sink onto the pad
	for tr in traffic:
		var c := bay_centre(int(tr.bay))
		var lift := 0.0
		var pos := c
		if tr.state == "landing":
			var k: float = clampf(float(tr.k) * 1.6, 0.0, 1.0)
			pos = c + Vector2(0, -lerpf(7.0 * T, 0.0, k))
			lift = lerpf(60.0, 6.0, k)
			v.add_light(pos + Vector2(0, 3.5 * T), 6.0, 90.0, Color(1.0, 0.6, 0.3), 1.2 * (1.0 - k * 0.5))
		else:
			lift = 6.0
		if visible_at(pos, 260.0, lift):
			v.put(str(tr.model), pos, -PI * 0.5, fit_scale(str(tr.model)), Color(0, 0, 0, 1), lift, c.y + 6.0 * T)
	if ship != null and arrive >= 0.0:
		# landing: the closed hull glides in through the space door and
		# settles on the clamps, then the cutaway opens with you at the helm
		var c3 := bay_centre(bay) + Vector2(0, 0.5 * T)
		var k3 := smoothstep(0.0, 0.85, arrive)
		var p3 := c3 + Vector2(0, -lerpf(12.0 * T, 0.0, k3))
		var z3 := lerpf(70.0, 9.0, smoothstep(0.45, 0.9, arrive))
		var hm: String = "vx_ship_" + str(ship.hull)
		v.put(hm, p3, -PI * 0.5, fit_scale(hm) * 1.05, Color(0, 0, 0, 1), z3, c3.y + 8.0 * T)
		for ex in [-1.6, 1.6]:
			v.add_light(p3 + Vector2(ex * T, 6.5 * T), z3, 110.0, Color(1.0, 0.55, 0.25), 1.4)
		v.add_light(c3, 4.0, 160.0, Color(1.0, 0.75, 0.3), 0.6 + 0.4 * sin(t * 6.0))
	elif ship != null:
		ship.draw_live(v, self)
	for n in npcs:
		if not visible_at(n.p, 30.0):
			continue
		var mdl := "vx_chr_crew"
		if n.model == "pilot":
			mdl = frame("vx_chr_player", n.walk, n.wait <= 0.0)
		v.put(mdl, n.p, n.face, 1.0, tint(SLOT), floor_z(n.p) + bounce(n.walk, n.wait <= 0.0), n.p.y + 0.1)
	var pm := "vx_chr_player_idle" if player.seated else frame("vx_chr_player", player.walk, player.moving)
	var order: float = player.p.y + 0.1
	var pz := floor_z(player.p) + bounce(player.walk, player.moving and not player.seated)
	if player.seated:
		order = player.p.y - 1.0
		pz += 3.0
	v.put(pm, player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, order)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(6, ls.size())):
		v.add_light(ls[i], 40.0, 200.0, Color(1.0, 0.86, 0.66), 0.7)
	for b in range(4):
		if b == bay or b == 2:
			v.add_light(Vector2(bay_centre(b).x, 6.0), 30.0, 160.0, Color(0.4, 0.75, 1.0), 0.9)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 50.0, Color(0.45, 0.95, 1.0), 1.0)

## Hulls are modelled at flight scale; blow each up to fill a bay (its
## length runs north-south, at most 12 tiles long and 8 wide).
func fit_scale(m: String) -> float:
	var s = vox.sprite(m)
	if s == null:
		return 1.0
	return minf(12.0 * T / (float(s.w) * V), 8.0 * T / (float(s.h) * V))

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return base + ("_walk0" if int(dist / 9.0) % 2 == 0 else "_walk1")

func bounce(dist: float, moving: bool) -> float:
	return absf(sin(dist / 9.0 * PI)) * 1.2 if moving else 0.0

func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale

## Labels over the bays and the prompt for what you're standing at.
class Hud extends Control:
	var room
	func _init(r):
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		var f := get_theme_default_font()
		for b in range(4):
			var c: Vector2 = room.bay_centre(b)
			var sp: Vector2 = room.to_screen(c + Vector2(-4.6 * room.T, 10.2 * room.T), 22.0)
			var col := Color("#ffb347") if b == room.bay else Color(0.6, 0.75, 0.9)
			draw_string(f, sp + Vector2(-30, 0), "BAY 0" + str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		var lp: Vector2 = room.to_screen(room.LIFT_P * room.T, 30.0)
		draw_string(f, lp + Vector2(-60, -10), "CONCOURSE LIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 0.95, 1.0))
		if room.arrive >= 0.0:
			var a: float = room.arrive
			var steps := [["Docking request granted: BAY 0%d" % (room.bay + 1), 0.0], ["Autopilot approach", 0.15],
				["Through the atmosphere field", 0.4], ["Landing gear down, clamps locked", 0.85], ["Power down", 0.97]]
			var bx := Rect2(18, 18, 380, 30 + steps.size() * 24)
			draw_rect(bx, Color(0.02, 0.04, 0.07, 0.88))
			draw_rect(bx, Color(1.0, 0.7, 0.3, 0.9), false, 1.5)
			draw_string(f, Vector2(30, 40), "DOCKING  ·  " + str(room.opts.get("label", "HANGAR")), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffb347"))
			for i in range(steps.size()):
				var st0: float = steps[i][1]
				var st1: float = steps[i + 1][1] if i + 1 < steps.size() else 1.0
				var mark := "✓" if a >= st1 else ("›" if a >= st0 else "·")
				var col := Color(0.55, 0.95, 0.6) if a >= st1 else (Color.WHITE if a >= st0 else Color(0.5, 0.55, 0.65))
				draw_string(f, Vector2(32, 66 + i * 24), mark + "  " + str(steps[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			return
		var msg := ""
		if room.player.seated:
			msg = "[E] Leave pilot seat"
		elif room.near is Dictionary:
			msg = {"seat": "[E] Take the pilot seat", "bench": "[E] Crafting bench", "cargo": "[E] Cargo hold",
				"lift": "[E] Lift to the concourse", "helm": "[E] Flight console"}.get(str(room.near.kind), "")
		if msg != "":
			var vs := get_viewport_rect().size
			draw_rect(Rect2(vs.x * 0.5 - 150, vs.y - 70, 300, 34), Color(0.02, 0.04, 0.07, 0.85))
			draw_rect(Rect2(vs.x * 0.5 - 150, vs.y - 70, 300, 34), Color(0.4, 0.9, 1.0, 0.8), false, 1.5)
			draw_string(f, Vector2(vs.x * 0.5 - 140, vs.y - 47), msg, HORIZONTAL_ALIGNMENT_LEFT, 280, 16, Color.WHITE)
