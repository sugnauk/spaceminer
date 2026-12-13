extends Node2D
## On-foot combat in a derelict or guarded station (v0.23). A twin-stick
## shooter in the same tilted voxel view as the exchange: WASD to move, the
## mouse to aim, left button to shoot, right button to aim down sights (tighter
## spread, slower walk, the camera leans out), Space to roll (a moment of
## invulnerability), R to reload, Q for a health shot, E to use things,
## mouse wheel or 1-5 to switch guns.
##
## The station is generated from the contract's seed: rooms on a 3x3 grid
## joined by corridors, cover (barricades and cases) in every room, loot
## crates, and the objective in the room farthest from the airlock. Cover
## halves the damage you take from the far side of it; armour adds health
## and cuts damage; the helmet's shield soaks hits and recharges.
##
## Guards patrol their room until they see or hear you, then take cover,
## shoot from it and now and then break out to flank. Husks just charge.
## Hired crew from a dropship (src/careers/roles.gd) fight beside you: they
## follow you, take cover near you and shoot what they can see. Guards shoot
## at them too; a downed crew member can be revived with E.
## Mounted by g.scenes ("derelict" mode, see src/onfoot/ground.gd) and freed on exit.
##
## v0.35 looting: crates and downed enemies hold items you take into your
## personal inventory yourself (a loot panel, win_inventory.LootPanel), as
## far as your suit's slots allow. Bulk cargo stacks (salvage, contraband,
## crated goods) are too big to carry: tag one (E) and your ship's loader
## robots walk in from the airlock, pick the crate up and carry it back
## into your hold. Die here and your gear stays in a body box where you
## fell (loadout.gd); come back while the contract is open to recover it.

const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Style := preload("res://src/ui/ui_style.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const SuitHud := preload("res://src/ui/suit_hud.gd")

const T := 24.0
const V := 1.5
const CW := 15                  # cell size in tiles (3x3 cells)
const CH := 11
const MW := CW * 3
const MH := CH * 3
const VIEW_DEG := FootZoom.VIEW_DEG   # same fixed on-foot camera as the high street
const ZOOM := 3.4
const SPEED := 112.0
const ROLL_T := 0.32
const ROLL_CD := 0.9
const ROLL_SPEED := 300.0
const GUN_H := 21.0             # muzzle height (wu)
const SHIELD_DELAY := 3.0
const SHIELD_RATE := 18.0
const SEE_R := 380.0
const HEAR_R := 330.0
const BULLET_SPEED := 900.0
const RUST_SLOT := 62
const SITE_SLOT := 63
const ALLY_DMG := 8.0
const ALLY_RATE := 1.3          # shots a second
const ALLY_RANGE := 320.0
const ALLY_SPEED := 104.0
const ALLY_FOLLOW := 46.0
const REVIVE_R := 34.0
const REVIVE_HP := 0.5          # share of health a revive brings back
const BOT_SPEED := 74.0         # loader robots (v0.35)
const SALVAGE := ["Electronics", "Machinery", "Hull plating", "Copper wire", "Steel", "Fuel cells"]

var g
var opts := {}
var mission := {}
var foe := {}
var vox
var floor_layer
var world: Node2D
var fx_node: Node2D
var bg: ColorRect
var hud: Control
var rng := RandomNumberGenerator.new()
var t := 0.0
var tiles := {}                 # Vector2i -> 1 floor
var rooms: Array = []           # Rect2i (tiles)
var start_room := 0
var goal_room := 0
var solids: Array = []          # Rect2 (props that block movement and shots)
var covers: Array = []          # Rect2 (cover: blocks movement, halves damage)
var statics: Array = []
var props: Array = []
var lamps: Array = []
var enemies: Array = []
var crates: Array = []          # {p, rare, open, items}
var drops: Array = []           # v0.35 lootable bodies and body boxes: {p, items, kind, box, name}
var cargo: Array = []           # v0.35 bulk cargo stacks: {i, p, k, n, size, tagged, gone}
var bots: Array = []            # v0.35 loader robots: {p, path, job, carry, face, k, wait}
var haul_jobs: Array = []       # tagged cargo waiting for a robot
var astar: AStarGrid2D
var walk_astar: AStarGrid2D     # v0.47 for people on foot: props and cover count as walls
var loot_ui = null              # the open loot panel
var bullets: Array = []         # {p, v, dmg, from_player, life}
var sparks: Array = []          # {p, t, col}
var objective := {}             # {kind, p, done, taken}
var crew := {}                  # rescue target {p, following}
## v0.47 mission objectives: hostages to walk out, the engineer you escort,
## the escape pod an assassination target runs for, defence waves.
var hostages: Array = []        # {p, following, face, walk, v, name}
var vip := {}                   # escorted engineer {p, hp, max_hp, face, walk, v, moving, dead}
var pod_p := Vector2.INF        # where the assassination target escapes
const HOSTAGE_NAMES := ["Pell Arno", "Dessa Wynn", "Corin Tal", "Mags Oduya", "Lio Brandt", "Suri Kaye"]
const VIP_HP := 90.0
const FLEE_SPEED := 0.62        # times your walking speed: you can always catch them
var allies: Array = []          # hired crew: {name, p, hp, max_hp, face, walk, moving, cool, to, down, slot}
var exit_p := Vector2.ZERO
var player := {"p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "hp": 100.0, "shield": 0.0,
	"since_hit": 99.0, "roll": 0.0, "roll_cd": 0.0, "roll_dir": Vector2.ZERO, "cool": 0.0, "reload": 0.0, "ammo": 0, "aim": false}
var aim := Vector2.RIGHT
var cam := Vector2.ZERO
var view_rect := Rect2()
var baked_scale := Vector2.ZERO
var dead := false
var leaving := false
var alarm := false
var loot_log: Array = []
var prompt := ""
var near = null                 # {kind, ...}
var hurt_flash := 0.0
var suit                          # the Suit HUD (src/ui/suit_hud.gd)
var suit_t := 1.0
var free_later := true            # scenes: we leave from inside our own calls

func setup(game, o := {}):
	g = game
	opts = o
	mission = o.get("mission", g.ground.active() if g.get("ground") != null else {})
	if mission.is_empty():
		mission = {"type": "clear", "foe": "bandit", "tier": 1, "seed": 7, "illegal": false, "name": "Training", "site": "Test site", "wi": int(g.S.current), "reward": 0}
	foe = g.ground.FOES.get(str(mission.foe), g.ground.FOES.bandit)
	rng.seed = int(mission.seed)
	bg = ColorRect.new()
	bg.color = Color("#040507")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	vox.material.set_shader_parameter("sun_power", 0.55)
	vox.material.set_shader_parameter("bands", 12.0)
	vox.material.set_shader_parameter("grain", 0.16)
	vox.material.set_shader_parameter("amb_col", Color(0.16, 0.16, 0.2))
	vox.set_tint(RUST_SLOT, Color("#6a4a36") if str(mission.foe) != "guard" else Color("#3a4a5a"))
	vox.set_tint(SITE_SLOT, Color("#c8303a") if bool(mission.get("illegal", false)) else Color("#d9a522"))
	g.personal.apply_tints(vox)
	generate()
	setup_loot()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -60, MW * T + 80, MH * T + 100), draw_statics)
	world.add_child(floor_layer)
	world.add_child(vox)
	fx_node = Node2D.new()
	fx_node.draw.connect(draw_fx)
	world.add_child(fx_node)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	add_child(hud)
	suit = SuitHud.new(g)
	hud.add_child(suit)
	player.hp = g.personal.max_hp()
	# injuries from an earlier site carry over until a med bay patches you up
	if g.get("roles") != null:
		player.hp = maxf(1.0, player.hp - g.roles.injury())
	spawn_allies()
	player.shield = g.personal.max_shield()
	player.ammo = int(stats().mag)
	cam = player.p
	_process(0.0)

func stats() -> Dictionary:
	return g.personal.gun_stats(g.personal.gun())

# ------------------------------------------------------------- generation

func room_centre(i: int) -> Vector2:
	var r: Rect2i = rooms[i]
	return (Vector2(r.position) + Vector2(r.size) * 0.5) * T

func carve(r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles[Vector2i(x, y)] = 1

func corridor(a: Vector2i, b: Vector2i):
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	carve(Rect2i(x0 - 1, a.y - 1, x1 - x0 + 3, 3))
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	carve(Rect2i(b.x - 1, y0 - 1, 3, y1 - y0 + 3))

func generate():
	# rooms: one per cell of a 3x3 grid, random size inside it
	for cy in range(3):
		for cx in range(3):
			var w := rng.randi_range(8, CW - 3)
			var h := rng.randi_range(6, CH - 3)
			var x := cx * CW + rng.randi_range(1, CW - w - 1)
			var y := cy * CH + rng.randi_range(1, CH - h - 1)
			rooms.append(Rect2i(x, y, w, h))
	for r in rooms:
		carve(r)
	# corridors: a snake through every cell, plus two shortcuts
	var order := [0, 1, 2, 5, 4, 3, 6, 7, 8]
	for i in range(order.size() - 1):
		corridor(Vector2i(room_centre(order[i]) / T), Vector2i(room_centre(order[i + 1]) / T))
	for k in range(2):
		var a := rng.randi_range(0, 5)
		corridor(Vector2i(room_centre(a) / T), Vector2i(room_centre(a + 3) / T))
	start_room = 6 if rng.randf() < 0.5 else 0
	goal_room = 2 if start_room == 6 else 8
	exit_p = room_centre(start_room)
	player.p = exit_p + Vector2(0, T)
	# floors (baked) and walls around them
	for key in tiles:
		var p := (Vector2(key) + Vector2(0.5, 0.5)) * T
		var roll := rng.randf()
		var nm := "vx_int_floor_dark" if roll < 0.9 else "vx_int_ship_floor"
		statics.append([Vary.tile(nm, key.x, key.y), p, 0.0, RUST_SLOT, 0.0, -10000.0 + p.y])
	for key in tiles:
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var n: Vector2i = key + d
			if tiles.has(n):
				continue
			var c := (Vector2(key) + Vector2(0.5, 0.5)) * T
			if d.y == -1:
				# the same wall fittings as ship hulls (vents, lamps, cables, signs)
				props.append([Vary.tile("vx_int_hull_ew", key.x, key.y), c + Vector2(0, -T * 0.5), 0.0, RUST_SLOT, 0.0, c.y - T * 0.5])
			elif d.y == 1:
				props.append(["vx_int_wall_low", c + Vector2(0, T * 0.5), 0.0, RUST_SLOT, 0.0, c.y + T * 0.5])
			elif d.x == -1:
				props.append(["vx_int_hull_ns", c + Vector2(-T * 0.5, 0), 0.0, RUST_SLOT, 0.0, c.y])
			else:
				props.append(["vx_int_hull_ns", c + Vector2(T * 0.5, 0), 0.0, RUST_SLOT, 0.0, c.y])
	# airlock
	props.append(["vx_int_bulkhead", exit_p + Vector2(0, -T * 1.2), 0.0, SITE_SLOT, 0.0, exit_p.y - T])
	lamps.append(exit_p)
	# every room: cover, junk, a lamp and its guards
	var tier := int(mission.tier)
	for i in range(rooms.size()):
		var r: Rect2i = rooms[i]
		var c := room_centre(i)
		lamps.append(c)
		if i == start_room:
			continue
		var nc := rng.randi_range(2, 4)
		for k in range(nc):
			var p := Vector2((r.position.x + rng.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + rng.randf_range(1.5, r.size.y - 1.5)) * T)
			if p.distance_to(c) < 30.0 and i == goal_room:
				continue
			var cases := rng.randf() < 0.4
			var sz := Vector2(32, 14) if not cases else Vector2(26, 20)
			covers.append(Rect2(p - sz * 0.5, sz))
			props.append(["vx_int_cover_cases" if cases else "vx_int_cover_barricade", p, 0.0, RUST_SLOT, 0.0, p.y])
		if rng.randf() < 0.6:
			var jp := Vector2((r.position.x + 1.0) * T, (r.position.y + 0.8) * T)
			solids.append(Rect2(jp - Vector2(12, 8), Vector2(24, 16)))
			props.append(["vx_int_crates" if rng.randf() < 0.5 else "vx_int_rack", jp, 0.0, RUST_SLOT, 0.0, jp.y])
		# loot crate in most rooms
		if rng.randf() < 0.65 or i == goal_room:
			var lp := Vector2((r.end.x - 1.2) * T, (r.position.y + 1.0) * T)
			crates.append({"p": lp, "rare": i == goal_room and str(mission.type) == "vault", "open": false})
			solids.append(Rect2(lp - Vector2(10, 7), Vector2(20, 14)))
		var n := rng.randi_range(1, 2) + tier - 1 + (2 if i == goal_room else 0)
		if str(mission.type) == "defend":
			n = 0      # a friendly outpost: the enemy comes in waves
		for k in range(n):
			spawn_enemy(Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T), i)
	# objective
	var gp := room_centre(goal_room)
	match str(mission.type):
		"core":
			objective = {"kind": "core", "p": gp, "done": false, "taken": false}
		"vault":
			objective = {"kind": "vault", "p": gp, "done": false, "taken": false}
			solids.append(Rect2(gp - Vector2(16, 10), Vector2(32, 20)))
		"rescue":
			objective = {"kind": "rescue", "p": gp, "done": false, "taken": false}
			crew = {"p": gp, "following": false, "face": 0.0, "walk": 0.0}
		"bounty":
			objective = {"kind": "bounty", "p": gp, "done": false, "taken": false}
			var b := spawn_enemy(gp, goal_room)
			b.boss = true
			b.hp = float(foe.hp) * 4.0 + 60.0 * tier
			b.max_hp = b.hp
			b.dmg = float(foe.dmg) * 1.5
			b.name = str(mission.get("boss", "The boss"))
		"raid", "strike":
			# plant a charge on three relay cores: the goal room and two more
			var spots: Array = [gp]
			var pool: Array = [1, 3, 4, 5, 7]
			for k in range(2):
				var ri: int = pool.pop_at(rng.randi() % pool.size())
				spots.append(room_centre(ri) + Vector2(0, -T * 0.5))
				spawn_enemy(room_centre(ri) + Vector2(T, 0), ri)
			var ch: Array = []
			for sp in spots:
				ch.append({"p": sp, "set": false})
			objective = {"kind": "raid", "p": gp, "done": false, "taken": false, "charges": ch}
		"defend":
			objective = {"kind": "defend", "p": exit_p, "done": false, "taken": false, "wave": 0, "waves": 3 + (1 if tier >= 3 else 0), "next": 6.0}
		"hostage":
			var hr: Array = [goal_room]
			var pool2: Array = [1, 3, 4, 5, 7]
			for k in range(1 + (1 if tier >= 3 else 0)):
				hr.append(pool2.pop_at(rng.randi() % pool2.size()))
			for k in range(hr.size()):
				hostages.append({"p": room_centre(int(hr[k])) + Vector2(-T, T * 0.5), "following": false, "face": 0.0, "walk": 0.0, "moving": false,
					"name": HOSTAGE_NAMES[(int(mission.seed) + k) % HOSTAGE_NAMES.size()]})
			objective = {"kind": "hostage", "p": gp, "done": false, "taken": false}
		"assassin":
			objective = {"kind": "assassin", "p": gp, "done": false, "taken": false, "failed": false}
			var v := spawn_enemy(gp, goal_room)
			v.boss = true
			v.vip = true
			v.hp = float(foe.hp) * 2.5 + 30.0 * tier
			v.max_hp = v.hp
			v.dmg = float(foe.dmg) * 0.6
			v.name = str(mission.get("boss", "The fixer"))
			# the escape pod: the corner room away from you and the target
			pod_p = room_centre(0 if goal_room == 2 else 6) if start_room != (0 if goal_room == 2 else 6) else room_centre(8)
		"escort":
			vip = {"p": player.p + Vector2(T * 0.6, 0), "hp": VIP_HP + 15.0 * tier, "max_hp": VIP_HP + 15.0 * tier, "face": 0.0, "walk": 0.0, "moving": false, "dead": false, "name": "the engineer"}
			objective = {"kind": "escort", "p": gp, "done": false, "taken": false, "failed": false, "stage": "lead", "work": 0.0, "need": 10.0 + 2.0 * tier}
		_:
			objective = {"kind": "clear", "p": gp, "done": false, "taken": false}

## Hired crew who came with you on a dropship start by the airlock.
func spawn_allies():
	if g.get("roles") == null:
		return
	var i := 0
	for c in g.roles.boarding():
		var p := exit_p + Vector2(-30.0 + 20.0 * i, T * 1.6)
		if blocked(p, 6.0):
			p = player.p
		allies.append({"name": str(c.name), "p": p, "hp": g.roles.SQUAD_HP, "max_hp": g.roles.SQUAD_HP, "face": -PI * 0.5, "walk": 0.0,
			"moving": false, "cool": rng.randf_range(0.2, 0.8), "to": p, "down": false, "slot": i})
		i += 1

func spawn_enemy(p: Vector2, room: int) -> Dictionary:
	var tier := int(mission.tier)
	var e := {"p": p, "room": room, "face": rng.randf() * TAU, "walk": 0.0, "hp": float(foe.hp) * (0.85 + 0.15 * tier), "max_hp": float(foe.hp) * (0.85 + 0.15 * tier),
		"dmg": float(foe.dmg) * (0.85 + 0.15 * tier), "state": "patrol", "to": p, "wait": rng.randf_range(0.5, 3.0), "cool": rng.randf_range(0.5, 1.5),
		"flank": rng.randf_range(4.0, 8.0), "hit": 0.0, "boss": false, "name": "", "dead": false, "moving": false}
	enemies.append(e)
	return e

# ------------------------------------------------------------- geometry

func floor_at(p: Vector2) -> bool:
	return tiles.has(Vector2i(floori(p.x / T), floori(p.y / T)))

func blocked(p: Vector2, r: float) -> bool:
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not floor_at(p + d):
			return true
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	for s in covers:
		if s.intersects(box):
			return true
	return false

## Clear line between two points (walls and big props block it; cover does not).
func los(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(d.length() / 8.0) + 1
	for i in range(1, n):
		var q := a + d * (float(i) / n)
		if not floor_at(q):
			return false
		for s in solids:
			if s.has_point(q):
				return false
	return true

## Damage scale for a target at p shot from `from`: cover between halves it.
func cover_mult(p: Vector2, from: Vector2) -> float:
	for c in covers:
		if c.grow(14.0).has_point(p):
			var cc: Vector2 = c.get_center()
			if (cc - p).dot(from - p) > 0.0:
				return 0.5
	return 1.0

func move(p: Vector2, step: Vector2, r: float) -> Vector2:
	if not blocked(p + Vector2(step.x, 0), r):
		p.x += step.x
	if not blocked(p + Vector2(0, step.y), r):
		p.y += step.y
	return p

# ------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	hurt_flash = maxf(0.0, hurt_flash - dt * 3.0)
	var busy: bool = g.get("scenes") != null and g.scenes.busy()
	if not dead and not leaving and not busy:
		step_player(dt)
	for e in enemies:
		if not e.dead:
			step_enemy(e, dt)
	step_allies(dt)
	step_bullets(dt)
	step_bots(dt)
	if not crew.is_empty() and crew.following:
		follow(crew, player.p, 26.0, dt)
	step_mission(dt)
	bump_bodies()
	for s in sparks:
		s.t -= dt
	sparks = sparks.filter(func(s): return s.t > 0.0)
	check_objective()
	update_near()
	# camera
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, GUN_H * vt) + (aim * 70.0 if player.aim else aim * 24.0)
	cam = cam.lerp(focus, minf(1.0, dt * 6.0)) if dt > 0.0 else focus
	var z := ZOOM * FootZoom.tick(dt)
	world.scale = Vector2(z, z * sy)
	world.position = (vs * 0.5 - cam * world.scale).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	vox.view_tan = vt
	if FootZoom.needs_bake(baked_scale, world.scale, FootZoom.settled()):
		baked_scale = world.scale
		floor_layer.bake(world.scale, vt)
	vox.queue_redraw()
	fx_node.queue_redraw()
	hud.queue_redraw()
	suit_t += dt
	if suit_t >= 0.1:
		suit_t = 0.0
		feed_suit()

func mouse_room() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var q: Vector2 = (m - world.position) / world.scale
	return q + Vector2(0, GUN_H * vox.view_tan)

func step_player(dt: float):
	var p: Vector2 = player.p
	player.since_hit = float(player.since_hit) + dt
	if float(player.since_hit) > SHIELD_DELAY:
		player.shield = minf(g.personal.max_shield(), float(player.shield) + SHIELD_RATE * dt)
	player.roll_cd = maxf(0.0, float(player.roll_cd) - dt)
	player.cool = maxf(0.0, float(player.cool) - dt)
	var gs := stats()
	if float(player.reload) > 0.0:
		player.reload = float(player.reload) - dt
		if float(player.reload) <= 0.0:
			player.ammo = int(gs.mag)
	var stick: Vector2 = g.controls.aim_vector()
	if stick.length() > 0.2:
		aim = stick.normalized()
	elif not g.smoke and g.controls.device != "pad" and not g.touch:
		var ma := mouse_room() - p
		if ma.length() > 4.0:
			aim = ma.normalized()
	player.aim = Input.is_action_pressed("ads") and not g.controls.ui_captures_any()
	var dir: Vector2 = g.controls.move_vector()
	if float(player.roll) > 0.0:
		player.roll = float(player.roll) - dt
		p = move(p, player.roll_dir * ROLL_SPEED * dt, 7.0)
	else:
		player.moving = dir.length() > 0.1
		if player.moving:
			var sp: float = SPEED * g.personal.speed_mult() * (0.6 if player.aim else 1.0)
			var step: Vector2 = dir * sp * dt
			p = move(p, step, 7.0)
			player.walk = float(player.walk) + step.length()
		elif g.controls.device == "pad" and stick.length() <= 0.2 and dir.length() > 0.1:
			aim = dir.normalized()
		player.face = aim.angle()
		if g.ui.touch_ctrl.fire_held() and not g.smoke and not g.controls.ui_captures_any():
			fire()
	player.p = p

func _unhandled_input(e: InputEvent):
	if dead or leaving or g == null or g.controls.ui_captures(e):
		return
	var c = g.controls
	# the wheel changes weapon here, so only the pad and a pinch zoom
	if FootZoom.handle(e, false):
		get_viewport().set_input_as_handled()
		return
	if c.hit(e, "roll"):
		roll()
	elif c.hit(e, "reload"):
		reload()
	elif c.hit(e, "medpen"):
		medpen()
	elif c.hit(e, "interact"):
		interact()
	elif c.hit(e, "gun_next") or c.hit(e, "gun_prev"):
		g.personal.cycle_gun(1 if c.hit(e, "gun_next") else -1)
		player.ammo = int(stats().mag)
		player.reload = 0.0
	else:
		for i in range(5):
			if c.hit(e, "gun_%d" % (i + 1)):
				if i < g.personal.st().guns.size():
					g.personal.st().gun = i
					player.ammo = int(stats().mag)
					player.reload = 0.0
				break

func roll():
	if float(player.roll_cd) > 0.0 or float(player.roll) > 0.0:
		return
	var dir: Vector2 = g.controls.move_vector()
	player.roll_dir = dir.normalized() if dir.length() > 0.1 else aim
	player.roll = ROLL_T
	player.roll_cd = ROLL_CD

func reload():
	if float(player.reload) > 0.0 or int(player.ammo) >= int(stats().mag):
		return
	player.reload = float(stats().reload)
	g.audio.play("clamp", Vector2.ZERO)

func medpen() -> bool:
	var s: Dictionary = g.personal.st()
	if int(s.medpens) <= 0 or float(player.hp) >= g.personal.max_hp():
		return false
	s.medpens = int(s.medpens) - 1
	player.hp = minf(g.personal.max_hp(), float(player.hp) + g.personal.MEDPEN_HEAL)
	sparks.append({"p": player.p, "t": 0.5, "col": Color(0.4, 1.0, 0.5)})
	g.audio.play("collect", Vector2.ZERO)
	return true

func fire() -> bool:
	if float(player.cool) > 0.0 or float(player.reload) > 0.0:
		return false
	var gs := stats()
	if int(player.ammo) <= 0:
		reload()
		return false
	player.ammo = int(player.ammo) - 1
	player.cool = 1.0 / float(gs.rate)
	var spread: float = float(gs.spread) * (0.4 if player.aim else 1.0)
	# v0.26 crafted guns: a charge rifle's capacitor fills between shots
	var dmg := float(gs.dmg)
	if gs.has("charge"):
		var idle: float = t - float(player.get("last_shot", -99.0))
		dmg *= 1.0 + float(gs.get("charge_k", 1.0)) * clampf(idle / float(gs.charge), 0.0, 1.0)
	player.last_shot = t
	for k in range(int(gs.pellets)):
		var a := aim.angle() + rng.randf_range(-spread, spread)
		var b := {"p": player.p + aim * 12.0, "v": Vector2.from_angle(a) * BULLET_SPEED, "dmg": dmg, "player": true,
			"life": float(gs.range) / BULLET_SPEED, "col": Color(gs.get("col", "#ffd27a"))}
		for f in ["bounce", "pierce", "leech"]:
			if gs.has(f):
				b[f] = gs[f]
		if gs.has("burst"):
			b.burst = float(gs.burst)
			b.frags = int(gs.get("frags", 6))
		bullets.append(b)
	g.audio.play("pulse", Vector2.ZERO, -6.0)
	alert_near(player.p, HEAR_R)
	if int(player.ammo) <= 0:
		reload()
	return true

func alert_near(p: Vector2, r: float):
	for e in enemies:
		if not e.dead and e.state == "patrol" and e.p.distance_to(p) < r:
			e.state = "fight"

func hurt_player(dmg: float, from: Vector2):
	if dead or float(player.roll) > 0.0:
		return
	dmg *= cover_mult(player.p, from) * (1.0 - g.personal.damage_cut())
	player.since_hit = 0.0
	var sh: float = minf(float(player.shield), dmg)
	player.shield = float(player.shield) - sh
	player.hp = float(player.hp) - (dmg - sh)
	hurt_flash = 1.0
	if float(player.hp) <= 0.0:
		die()

func die():
	if dead:
		return
	dead = true
	player.hp = 0.0
	close_loot()
	# v0.35: your gear stays here in a body box
	if g.get("loadout") != null and str(mission.get("id", "")) != "":
		var bx: Dictionary = g.loadout.make_box(mission, player.p)
		if not (bx.items as Array).is_empty():
			g.notify("Your gear is sealed in a body box at %s. Go back for it while the contract is open." % str(mission.site), Color("#ffcf4a"))
	if g.get("roles") != null:
		g.roles.squad_back(downed(), true)
		g.roles.set_injury(0.0)
	var where: String = g.ground.on_death()
	g.audio.play("explode", Vector2.ZERO)
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "PRISON" if where == "prison" else "MED BAY", "exit_sub": "Gravelock" if where == "prison" else "You were knocked out"})

# ------------------------------------------------------------- enemies

func sees(e: Dictionary) -> bool:
	return e.p.distance_to(player.p) < SEE_R and los(e.p, player.p)

## Who a guard goes for: the closest of you and your standing crew that it
## can see ({} = nobody in sight). {"p", "ally" (the crew dict, or null)}.
func target_of(e: Dictionary) -> Dictionary:
	var best := {}
	var bd := SEE_R
	if sees(e):
		best = {"p": player.p, "ally": null}
		bd = e.p.distance_to(player.p)
	for a in allies:
		if a.down:
			continue
		var d: float = e.p.distance_to(a.p)
		if d < bd and los(e.p, a.p):
			bd = d
			best = {"p": a.p, "ally": a}
	if not vip.is_empty() and not vip.dead:
		var dv: float = e.p.distance_to(vip.p)
		if dv < bd and los(e.p, vip.p):
			best = {"p": vip.p, "ally": null, "vip": true}
	return best

func step_enemy(e: Dictionary, dt: float):
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	e.cool = float(e.cool) - dt
	var melee: bool = float(foe.rate) <= 0.0
	e.moving = false
	if dead:
		return
	var tg := target_of(e)
	if e.state == "patrol":
		if not tg.is_empty() or alarm:
			e.state = "fight"
			g.audio.play("alert", Vector2.ZERO, -8.0)
			alert_near(e.p, 220.0)
		else:
			e.wait = float(e.wait) - dt
			if float(e.wait) <= 0.0:
				var r: Rect2i = rooms[int(e.room)]
				e.to = Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T)
				e.wait = rng.randf_range(2.0, 5.0)
			walk_to(e, e.to, float(foe.speed) * 0.5, dt)
			return
	if e.get("vip", false) and pod_p != Vector2.INF:
		flee(e, dt)
		return
	var tp: Vector2 = tg.p if not tg.is_empty() else player.p
	var d: Vector2 = tp - e.p
	var see := not tg.is_empty()
	if melee:
		if not see and e.get("hunt", false):
			hunt(e, dt)
			tp = e.to
		walk_to(e, tp, float(foe.speed), dt)
		if d.length() < float(foe.range) + 6.0 and float(e.cool) <= 0.0:
			e.cool = 0.8
			if not tg.is_empty() and tg.get("vip", false):
				hurt_vip(float(e.dmg), e.p)
			elif not tg.is_empty() and tg.ally != null:
				hurt_ally(tg.ally, float(e.dmg), e.p)
			else:
				hurt_player(float(e.dmg), e.p)
		return
	e.flank = float(e.flank) - dt
	# pick a spot: behind cover from you, or a flank now and then
	if float(e.flank) <= 0.0 or e.to.distance_to(e.p) < 4.0 and not see:
		e.flank = rng.randf_range(5.0, 9.0)
		e.to = flank_spot(e) if rng.randf() < 0.35 else cover_spot(e)
	if see and float(e.cool) <= 0.0 and d.length() < float(foe.range):
		e.cool = 1.0 / float(foe.rate) * rng.randf_range(0.8, 1.4)
		e.face = d.angle()
		var a := d.angle() + rng.randf_range(-0.12, 0.12)
		bullets.append({"p": e.p + Vector2.from_angle(a) * 12.0, "v": Vector2.from_angle(a) * BULLET_SPEED * 0.6, "dmg": float(e.dmg), "player": false,
			"life": float(foe.range) / (BULLET_SPEED * 0.6), "col": Color("#ff5a3a")})
	elif not see and e.get("hunt", false):
		hunt(e, dt)
	elif not see:
		e.to = player.p if e.to.distance_to(e.p) < 6.0 else e.to
	walk_to(e, e.to, float(foe.speed), dt)
	if see:
		e.face = d.angle()

# ------------------------------------------------------------- hired crew

func hurt_ally(a: Dictionary, dmg: float, from: Vector2):
	if a.down:
		return
	a.hp = float(a.hp) - dmg * cover_mult(a.p, from)
	if float(a.hp) <= 0.0:
		a.hp = 0.0
		a.down = true
		a.moving = false
		sparks.append({"p": a.p, "t": 0.6, "col": Color(1.0, 0.3, 0.3)})
		g.notify("%s is down: get to them and press %s to revive" % [str(a.name), g.controls.prompt("interact")], Color("#ff8a4a"))

func revive(a: Dictionary):
	a.down = false
	a.hp = float(a.max_hp) * REVIVE_HP
	sparks.append({"p": a.p, "t": 0.5, "col": Color(0.4, 1.0, 0.5)})
	if g.get("roles") != null:
		g.roles.st().revives = int(g.roles.st().revives) + 1
	g.notify("%s is back on their feet" % str(a.name), Color("#8fe07a"))

func downed() -> int:
	var n := 0
	for a in allies:
		if a.down:
			n += 1
	return n

## The closest living guard a crew member at p can see and reach.
func ally_target(p: Vector2) -> Dictionary:
	var best := {}
	var bd := ALLY_RANGE
	for e in enemies:
		if e.dead:
			continue
		var d: float = e.p.distance_to(p)
		if d < bd and los(p, e.p):
			bd = d
			best = e
	return best

## Cover near you, on the side away from the threat.
func ally_cover(a: Dictionary, from: Vector2) -> Vector2:
	var best: Vector2 = a.p
	var bd := 200.0
	for c in covers:
		var cc: Vector2 = c.get_center()
		var dd: float = cc.distance_to(a.p) + cc.distance_to(player.p) * 0.5
		if dd < bd:
			var away: Vector2 = (cc - from).normalized()
			var spot: Vector2 = cc + away * (maxf(c.size.x, c.size.y) * 0.5 + 12.0)
			if not blocked(spot, 6.0) and spot.distance_to(player.p) < 220.0:
				bd = dd
				best = spot
	return best

## Crew follow you in a loose fan, take cover and shoot what they see.
func step_allies(dt: float):
	for a in allies:
		if a.down:
			continue
		a.cool = float(a.cool) - dt
		a.moving = false
		var e := ally_target(a.p)
		var to: Vector2 = a.to
		if not e.is_empty():
			a.face = (e.p - a.p).angle()
			if cover_mult(a.p, e.p) >= 1.0 and a.to.distance_to(a.p) < 6.0:
				a.to = ally_cover(a, e.p)
			to = a.to
			if float(a.cool) <= 0.0:
				a.cool = 1.0 / ALLY_RATE * rng.randf_range(0.8, 1.3)
				var ang: float = (e.p - a.p).angle() + rng.randf_range(-0.1, 0.1)
				bullets.append({"p": a.p + Vector2.from_angle(ang) * 12.0, "v": Vector2.from_angle(ang) * BULLET_SPEED, "dmg": ALLY_DMG, "player": true,
					"from": a.p, "life": ALLY_RANGE / BULLET_SPEED, "col": Color("#8fd8ff")})
				if e.state == "patrol":
					e.state = "fight"
		else:
			var side := (float(int(a.slot) % 2) * 2.0 - 1.0) * (0.5 + 0.35 * float(int(a.slot) / 2))
			to = player.p + Vector2.from_angle(float(player.face) + PI + side) * (ALLY_FOLLOW + 14.0 * float(int(a.slot) / 2))
			a.to = to
		var d: Vector2 = to - a.p
		if d.length() > 6.0 and (not e.is_empty() or a.p.distance_to(player.p) > ALLY_FOLLOW * 0.7):
			var av: Vector2 = a.get("v", Vector2.ZERO)
			av = av.move_toward(d.normalized() * ALLY_SPEED * clampf(d.length() / 20.0, 0.35, 1.0), 500.0 * dt)
			a["v"] = av
			var np := move(a.p, av * dt, 6.0)
			a.walk = float(a.walk) + np.distance_to(a.p)
			a.moving = np.distance_to(a.p) > 0.01
			if e.is_empty():
				a.face = turn(float(a.face), av.angle(), dt)
			a.p = np
		else:
			a["v"] = (a.get("v", Vector2.ZERO) as Vector2).move_toward(Vector2.ZERO, 500.0 * dt)

## Walk like a person: ease into the stride, slow down to stop and
## turn smoothly instead of snapping to face where you're going.
func walk_to(e: Dictionary, to: Vector2, sp: float, dt: float):
	var d: Vector2 = to - e.p
	var v: Vector2 = e.get("v", Vector2.ZERO)
	var dl := d.length()
	var want: Vector2 = Vector2.ZERO if dl < 4.0 else d / dl * sp * clampf(dl / 20.0, 0.35, 1.0)
	v = v.move_toward(want, 420.0 * dt)
	e.v = v
	if v.length() < 2.0:
		return
	var np := move(e.p, v * dt, 6.0)
	if want != Vector2.ZERO and np.distance_to(e.p) < sp * dt * 0.3:
		e.to = e.p + Vector2.from_angle(rng.randf() * TAU) * 40.0
	e.walk = float(e.walk) + np.distance_to(e.p)
	e.face = turn(float(e.face), v.angle(), dt)
	e.p = np
	e.moving = true

## Ease round toward an angle, at most half a turn in a quarter second.
func turn(face: float, to: float, dt: float, rate := 10.0) -> float:
	var dd := angle_difference(face, to)
	return face + clampf(dd * minf(1.0, dt * rate), -12.0 * dt, 12.0 * dt)

## Bodies don't overlap: enemies, your hired crew and the crewman you came
## to rescue shuffle apart, and you push any of them aside as you walk.
func bump_bodies():
	var bodies: Array = []
	for e in enemies:
		if not e.dead:
			bodies.append(e)
	for a in allies:
		bodies.append(a)
	if not crew.is_empty():
		bodies.append(crew)
	for h in hostages:
		bodies.append(h)
	if not vip.is_empty() and not vip.dead:
		bodies.append(vip)
	var mind := 12.0
	for i in range(bodies.size()):
		var a: Dictionary = bodies[i]
		for j in range(i + 1, bodies.size()):
			var b: Dictionary = bodies[j]
			var d: Vector2 = (b.p as Vector2) - (a.p as Vector2)
			if absf(d.x) >= mind or absf(d.y) >= mind:
				continue
			var dl := d.length()
			if dl >= mind:
				continue
			var dir: Vector2 = d / dl if dl > 0.01 else Vector2.RIGHT
			var half := dir * (mind - dl) * 0.5
			a.p = move(a.p, -half, 6.0)
			b.p = move(b.p, half, 6.0)
		var pd: Vector2 = (a.p as Vector2) - player.p
		if pd.length() < 13.0:
			a.p = move(a.p, (pd.normalized() if pd.length() > 0.01 else Vector2.DOWN) * (13.0 - pd.length()), 6.0)

## A spot behind the nearest cover, on the side away from you.
func cover_spot(e: Dictionary) -> Vector2:
	var best: Vector2 = e.p
	var bd := 240.0
	for c in covers:
		var cc: Vector2 = c.get_center()
		var dd: float = cc.distance_to(e.p)
		if dd < bd:
			var away: Vector2 = (cc - player.p).normalized()
			var spot: Vector2 = cc + away * (maxf(c.size.x, c.size.y) * 0.5 + 12.0)
			if not blocked(spot, 6.0):
				bd = dd
				best = spot
	return best

## Swing round your side.
func flank_spot(e: Dictionary) -> Vector2:
	var d: Vector2 = player.p - e.p
	var side := d.orthogonal().normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
	var spot: Vector2 = player.p - d.normalized() * 110.0 + side * 120.0
	return spot if not blocked(spot, 6.0) else cover_spot(e)

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2):
	e.hp = float(e.hp) - dmg * cover_mult(e.p, from)
	e.hit = 1.0
	if e.state == "patrol":
		e.state = "fight"
	if float(e.hp) <= 0.0:
		e.dead = true
		g.audio.play("break", Vector2.ZERO)
		# v0.26: bosses can carry a crafting blueprint
		if e.boss and g.get("crafting") != null:
			var bk: String = g.crafting.roll("boss", int(mission.tier) + 1)
			if bk != "":
				loot_log.append(str(g.crafting.bp(bk).name) + " blueprint")
		sparks.append({"p": e.p, "t": 0.6, "col": Color(1.0, 0.6, 0.3)})
		# v0.35: what they carried stays on the body for you to search
		var its := body_loot(e)
		if not its.is_empty():
			drops.append({"p": e.p, "items": its, "kind": "body", "name": ("%s's body" % str(e.name)) if e.boss else str(foe.name).trim_suffix("s")})

func step_bullets(dt: float):
	var frags: Array = []
	for b in bullets:
		var np: Vector2 = b.p + b.v * dt
		b.life = float(b.life) - dt
		# flechette slug (Scatterhawk): bursts into fragments a short way out
		if float(b.get("burst", 0.0)) > 0.0:
			b.burst = float(b.burst) - dt
			if float(b.burst) <= 0.0:
				for k in range(int(b.frags)):
					var a: float = (b.v as Vector2).angle() + rng.randf_range(-0.3, 0.3)
					frags.append({"p": b.p, "v": Vector2.from_angle(a) * BULLET_SPEED, "dmg": float(b.dmg), "player": true, "life": minf(float(b.life), 0.3), "col": b.col})
				sparks.append({"p": b.p, "t": 0.2, "col": b.col})
				b.life = -1.0
				continue
		if not los(b.p, np):
			# ricochet rounds (Caromel) bounce off the wall instead
			if int(b.get("bounce", 0)) > 0:
				b.bounce = int(b.bounce) - 1
				var v: Vector2 = b.v
				if not los(b.p, b.p + Vector2(v.x * dt, 0)):
					v.x = -v.x
				if not los(b.p, b.p + Vector2(0, v.y * dt)):
					v.y = -v.y
				b.v = -v if v == b.v else v
				sparks.append({"p": b.p, "t": 0.15, "col": b.col})
				continue
			b.life = -1.0
			sparks.append({"p": b.p, "t": 0.2, "col": b.col})
			continue
		if b.player:
			for ei in range(enemies.size()):
				var e: Dictionary = enemies[ei]
				if not e.dead and not (b.get("hits", []) as Array).has(ei) and Geometry2D.get_closest_point_to_segment(e.p, b.p, np).distance_to(e.p) < 10.0:
					hurt_enemy(e, float(b.dmg), b.get("from", player.p))
					if float(b.get("leech", 0.0)) > 0.0:
						player.hp = minf(g.personal.max_hp(), float(player.hp) + float(b.dmg) * float(b.leech))
					# a charged Arc-9 slug punches through
					if int(b.get("pierce", 0)) > 0:
						b.pierce = int(b.pierce) - 1
						if not b.has("hits"):
							b.hits = []
						b.hits.append(ei)
					else:
						b.life = -1.0
					break
		else:
			for a in allies:
				if not a.down and Geometry2D.get_closest_point_to_segment(a.p, b.p, np).distance_to(a.p) < 9.0:
					hurt_ally(a, float(b.dmg), b.p - b.v.normalized() * 200.0)
					b.life = -1.0
					break
			if float(b.life) > 0.0 and not vip.is_empty() and not vip.dead and Geometry2D.get_closest_point_to_segment(vip.p, b.p, np).distance_to(vip.p) < 9.0:
				hurt_vip(float(b.dmg), b.p - b.v.normalized() * 200.0)
				b.life = -1.0
			if float(b.life) > 0.0 and Geometry2D.get_closest_point_to_segment(player.p, b.p, np).distance_to(player.p) < 9.0:
				hurt_player(float(b.dmg), b.p - b.v.normalized() * 200.0)
				b.life = -1.0
		b.p = np
	bullets.append_array(frags)
	bullets = bullets.filter(func(b): return float(b.life) > 0.0)

# ------------------------------------------------------------- objective

func alive() -> int:
	var n := 0
	for e in enemies:
		if not e.dead:
			n += 1
	return n

func charges_left() -> int:
	var n := 0
	for c in objective.get("charges", []):
		if not c.set:
			n += 1
	return n

## Bunker raid: a charge on a relay core. The first one trips the alarm.
func plant(c: Dictionary):
	if c.set:
		return
	c.set = true
	sparks.append({"p": c.p, "t": 0.6, "col": Color(1.0, 0.35, 0.2)})
	g.audio.play("tick", Vector2.ZERO)
	if not alarm:
		raise_alarm()
	g.notify("Charge planted: %d to go" % charges_left() if charges_left() > 0 else "Last charge planted: get out", Color("#ffb347"))

## The contract is lost here (the target ran, the engineer died). It ends at
## once; you still walk out by the airlock.
func fail_objective(why: String):
	if objective.get("failed", false) or objective.done:
		return
	objective.failed = true
	g.audio.play("alert", Vector2.ZERO)
	if g.get("ground") != null:
		g.ground.fail(why)

func hurt_vip(dmg: float, from: Vector2):
	if vip.is_empty() or vip.dead:
		return
	vip.hp = float(vip.hp) - dmg * cover_mult(vip.p, from)
	vip.hurt = 1.0
	if float(vip.hp) <= 0.0:
		vip.hp = 0.0
		vip.dead = true
		sparks.append({"p": vip.p, "t": 0.8, "col": Color(1.0, 0.3, 0.3)})
		fail_objective("the engineer was killed")

## Hostages, the engineer and the crew follow you in a line. Out of sight
## of whoever they follow they take the corridors (A*) instead of walking
## into a wall, so they never get left behind on a corner.
func follow(b: Dictionary, lead: Vector2, gap: float, dt: float):
	var d: Vector2 = lead - b.p
	var aim: Vector2 = lead
	b.stuck_t = maxf(0.0, float(b.get("stuck_t", 0.0)) - dt)
	if d.length() > gap and (float(b.stuck_t) > 0.0 or not los(b.p, lead)):
		b.fpath_t = float(b.get("fpath_t", 0.0)) - dt
		var path: Array = b.get("fpath", [])
		if float(b.fpath_t) <= 0.0 or path.is_empty():
			path = foot_path(b.p, lead)
			b.fpath_t = 0.6
		while path.size() > 1 and (path[0] as Vector2).distance_to(b.p) < 8.0:
			path.pop_front()
		b.fpath = path
		if not path.is_empty():
			aim = path[0]
	else:
		b.fpath = []
	var to: Vector2 = aim - b.p
	var cv: Vector2 = b.get("v", Vector2.ZERO)
	var want: Vector2 = Vector2.ZERO
	if d.length() > gap:
		want = to.normalized() * SPEED * 0.95 * (clampf((d.length() - gap) / 20.0, 0.0, 1.0) if aim == lead else 1.0)
	cv = cv.move_toward(want, 500.0 * dt)
	b["v"] = cv
	b.moving = cv.length() > 6.0
	if cv.length() > 2.0:
		b.face = turn(float(b.face), cv.angle(), dt)
		var np := move(b.p, cv * dt, 6.0)
		# walking into a prop: take the walking route for a while
		if want.length() > SPEED * 0.5 and np.distance_to(b.p) < cv.length() * dt * 0.3:
			b.stuck_t = 1.5
			b.fpath = []
		b.p = np
		b.walk = float(b.get("walk", 0.0)) + cv.length() * dt

## A wave of attackers comes in from the far rooms and hunts you down.
func spawn_wave():
	objective.wave = int(objective.wave) + 1
	var n := 2 + int(mission.tier) + int(objective.wave)
	var far: Array = []
	for i in range(rooms.size()):
		if i != start_room and room_centre(i).distance_to(exit_p) > T * 10.0:
			far.append(i)
	for k in range(n):
		var ri: int = far[k % far.size()]
		var r: Rect2i = rooms[ri]
		var e := spawn_enemy(Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T), ri)
		e.state = "fight"
		e.hunt = true
	g.audio.play("alert", Vector2.ZERO)
	g.notify("Wave %d of %d incoming" % [int(objective.wave), int(objective.waves)], Color("#ff8a4a"))

## Walk the corridors toward you when you're out of sight.
func hunt(e: Dictionary, dt: float):
	e.path_t = float(e.get("path_t", 0.0)) - dt
	var path: Array = e.get("path", [])
	if float(e.path_t) <= 0.0 or path.is_empty():
		path = foot_path(e.p, player.p)
		e.path_t = 1.2
	while path.size() > 1 and (path[0] as Vector2).distance_to(e.p) < 10.0:
		path.pop_front()
	e.path = path
	e.to = path[0] if not path.is_empty() else player.p

## The assassination target bolts for the escape pod once they know you're
## there. Reaching it ends the contract.
func flee(e: Dictionary, dt: float):
	if e.state != "fight" and not alarm:
		return
	var path: Array = e.get("path", [])
	if path.is_empty():
		path = foot_path(e.p, pod_p)
	while path.size() > 1 and (path[0] as Vector2).distance_to(e.p) < 10.0:
		path.pop_front()
	e.path = path
	var to: Vector2 = path[0] if not path.is_empty() else pod_p
	walk_to(e, to, SPEED * FLEE_SPEED, dt)
	if e.p.distance_to(pod_p) < 30.0:
		e.dead = true      # gone, not killed
		e.escaped = true
		sparks.append({"p": pod_p, "t": 1.0, "col": Color(0.5, 0.8, 1.0)})
		fail_objective("the target reached the escape pod")

## Per-frame work for the v0.47 objectives.
func step_mission(dt: float):
	match str(objective.get("kind", "")):
		"defend":
			if int(objective.wave) < int(objective.waves) and alive() == 0:
				objective.next = float(objective.next) - dt
				if float(objective.next) <= 0.0:
					objective.next = 8.0
					spawn_wave()
		"escort":
			if vip.is_empty() or vip.dead:
				return
			vip.hurt = maxf(0.0, float(vip.get("hurt", 0.0)) - dt * 3.0)
			match str(objective.stage):
				"lead":
					follow(vip, player.p, 30.0, dt)
					if vip.p.distance_to(objective.p) < 50.0:
						objective.stage = "work"
						g.notify("The engineer is at the relay. Hold them off", Color("#ffb347"))
						for k in range(2 + int(mission.tier)):
							var e := spawn_enemy(exit_p + Vector2(rng.randf_range(-30, 30), rng.randf_range(-10, 10)), start_room)
							e.state = "fight"
							e.hunt = true
				"work":
					vip.moving = false
					objective.work = float(objective.work) + dt
					if float(objective.work) >= float(objective.need):
						objective.stage = "return"
						g.notify("Relay fixed: get the engineer back to the airlock", Color("#8fe07a"))
				"return":
					follow(vip, player.p, 30.0, dt)
	for i in range(hostages.size()):
		var h: Dictionary = hostages[i]
		if h.following:
			var lead: Vector2 = player.p
			for j in range(i - 1, -1, -1):
				if hostages[j].following:
					lead = hostages[j].p
					break
			follow(h, lead, 22.0, dt)

func check_objective():
	if objective.done:
		return
	match str(objective.kind):
		"clear":
			objective.done = alive() == 0
		"bounty":
			for e in enemies:
				if e.boss and e.dead:
					objective.done = true
		"core", "vault":
			objective.done = objective.taken
		"rescue":
			objective.done = crew.following and crew.p.distance_to(exit_p) < 60.0
		"raid":
			objective.done = charges_left() == 0
		"defend":
			objective.done = int(objective.wave) >= int(objective.waves) and alive() == 0
		"hostage":
			var all_out := not hostages.is_empty()
			for h in hostages:
				if not h.following or h.p.distance_to(exit_p) > 70.0:
					all_out = false
			objective.done = all_out
		"assassin":
			if not objective.failed:
				for e in enemies:
					if e.get("vip", false) and e.dead and not e.get("escaped", false):
						objective.done = true
						g.ground.crime(mission)
		"escort":
			objective.done = not objective.failed and str(objective.stage) == "return" and vip.p.distance_to(exit_p) < 60.0
	if objective.done:
		g.audio.play("contract", Vector2.ZERO)

func objective_text() -> String:
	var done: bool = objective.done or (str(objective.kind) in ["core", "vault"] and objective.taken)
	if objective.get("failed", false):
		pass
	elif done:
		return "Done: return to the airlock (E) to finish the contract"
	match str(objective.kind):
		"clear":
			return "Clear the station: %d hostiles left" % alive()
		"bounty":
			return "Take down %s" % str(mission.get("boss", "the boss"))
		"core":
			return "Find the data core and take it (E)"
		"vault":
			return "Find the vault and crack it (E)"
		"rescue":
			return "Lead the crew to the airlock" if crew.following else "Find the trapped crew (%s to free them)" % g.controls.prompt("interact")
		"raid":
			return "Plant charges on the relay cores: %d of %d left (%s)" % [charges_left(), (objective.charges as Array).size(), g.controls.prompt("interact")]
		"defend":
			if int(objective.wave) == 0:
				return "Dig in: the first wave hits in %d s" % ceili(float(objective.next))
			if alive() == 0 and int(objective.wave) < int(objective.waves):
				return "Wave %d of %d beaten: next in %d s" % [int(objective.wave), int(objective.waves), ceili(float(objective.next))]
			return "Hold the outpost: wave %d of %d, %d hostiles left" % [int(objective.wave), int(objective.waves), alive()]
		"hostage":
			var freed := 0
			for h in hostages:
				if h.following:
					freed += 1
			if freed < hostages.size():
				return "Find and free the hostages: %d of %d freed (%s)" % [freed, hostages.size(), g.controls.prompt("interact")]
			return "Walk all %d hostages to the airlock" % hostages.size()
		"assassin":
			if objective.failed:
				return "Failed: the target escaped. Leave by the airlock"
			return "Eliminate %s before they reach the escape pod" % str(mission.get("boss", "the target"))
		"escort":
			if objective.failed:
				return "Failed: the engineer is dead. Leave by the airlock"
			match str(objective.stage):
				"lead":
					return "Lead the engineer to the relay (%d m)" % int(vip.p.distance_to(objective.p) / 10.0)
				"work":
					return "Hold them off while the engineer works: %d%%" % int(100.0 * float(objective.work) / float(objective.need))
			return "Get the engineer back to the airlock"
	return ""

func update_near():
	near = null
	prompt = ""
	var p: Vector2 = player.p
	# a downed crewmate comes first: it beats a crate, the exit or the objective
	for a in allies:
		if a.down and p.distance_to(a.p) < REVIVE_R:
			near = {"kind": "revive", "a": a}
			prompt = g.controls.prompt("interact") + " Revive %s" % str(a.name)
			return
	if p.distance_to(exit_p) < 40.0:
		near = {"kind": "exit"}
		prompt = g.controls.prompt("interact") + " Leave the station" + (" and finish the contract" if objective.done else (" (contract failed)" if objective.get("failed", false) else " (contract stays open)"))
		var busy := hauling()
		if busy > 0:
			prompt += "  ·  robots still hauling %d crate%s" % [busy, "" if busy == 1 else "s"]
		if objective.done and not drops.filter(func(d): return d.kind == "box" and not (d.items as Array).is_empty()).is_empty():
			prompt += "  ·  your body box is still here"
		return
	for c in crates:
		if p.distance_to(c.p) < 30.0 and (not c.open or not (c.get("items", []) as Array).is_empty()):
			near = {"kind": "crate", "c": c}
			prompt = g.controls.prompt("interact") + (" Open the %s" % ("vault" if c.rare else "crate") if not c.open else " Search the crate")
			return
	for d in drops:
		if p.distance_to(d.p) < 28.0 and not (d.items as Array).is_empty():
			near = {"kind": "drop", "d": d}
			prompt = g.controls.prompt("interact") + (" Open your body box" if d.kind == "box" else " Search the body")
			return
	for cg in cargo:
		if not cg.gone and p.distance_to(cg.p) < 30.0:
			near = {"kind": "cargo", "cg": cg}
			var nm: String = g.loadout.item_name(str(cg.k)).trim_suffix(" (cargo)")
			if cg.tagged:
				prompt = "%d %s: tagged, your robots are on it" % [int(cg.n), nm]
			elif tag_room(cg) <= 0:
				prompt = "%d %s: no room in your hold" % [int(cg.n), nm]
			else:
				prompt = g.controls.prompt("interact") + " Tag %d %s for your loader robots" % [int(cg.n), nm]
			return
	if not objective.taken and str(objective.kind) in ["core", "vault"] and p.distance_to(objective.p) < 34.0:
		near = {"kind": "objective"}
		prompt = g.controls.prompt("interact") + (" Take the data core" if objective.kind == "core" else " Crack the vault")
		return
	if str(objective.kind) == "raid":
		for c in objective.charges:
			if not c.set and p.distance_to(c.p) < 34.0:
				near = {"kind": "charge", "c": c}
				prompt = g.controls.prompt("interact") + " Plant a charge on the relay core"
				return
	for h in hostages:
		if not h.following and p.distance_to(h.p) < 34.0:
			near = {"kind": "hostage", "h": h}
			prompt = g.controls.prompt("interact") + " Cut %s loose" % str(h.name)
			return
	if not crew.is_empty() and not crew.following and p.distance_to(crew.p) < 34.0:
		near = {"kind": "crew"}
		prompt = g.controls.prompt("interact") + " Free the crew"
		return

func interact():
	if near == null:
		return
	match str(near.kind):
		"exit":
			leave()
		"crate":
			open_crate(near.c)
		"drop":
			open_drop(near.d)
		"cargo":
			tag_cargo(near.cg)
		"objective":
			objective.taken = true
			if objective.kind == "vault":
				var vi: Array = vault_loot()
				open_loot("THE VAULT", "Relic gear. Take what fits; the alarm is already ringing.", vi)
			g.ground.crime(mission)
			raise_alarm()
		"crew":
			crew.following = true
			g.notify("The crew is following you: get them to the airlock", Color("#8fe07a"))
		"charge":
			plant(near.c)
		"hostage":
			near.h.following = true
			g.notify("%s is free and following you" % str(near.h.name), Color("#8fe07a"))
		"revive":
			revive(near.a)

## Taking the prize trips the alarm: everyone hunts you and more arrive.
func raise_alarm():
	alarm = true
	for e in enemies:
		if not e.dead:
			e.state = "fight"
	for k in range(2 + int(mission.tier)):
		spawn_enemy(exit_p + Vector2(rng.randf_range(-40, 40), rng.randf_range(-20, 20)), start_room).state = "fight"
	g.audio.play("alert", Vector2.ZERO)

func roll_rarity(bonus := 0) -> int:
	var r := rng.randf() * 100.0 - 6.0 * (int(mission.tier) + bonus)
	if r < 2.0:
		return 3
	if r < 10.0:
		return 2
	if r < 32.0:
		return 1
	return 0

func open_crate(c: Dictionary):
	if not c.open:
		c.open = true
		g.audio.play("collect", Vector2.ZERO)
		c.items = crate_loot(c)
		save_crate(c)
	open_loot("SUPPLY CRATE" if not c.rare else "VAULT CRATE", "Take what fits in your inventory.", c.items, func(): save_crate(c))

## v0.35: a crate's contents, rolled when it's first opened.
func crate_loot(c: Dictionary) -> Array:
	var tier := int(mission.tier)
	var its: Array = [{"k": "cr", "n": rng.randi_range(80, 300) * tier}]
	if rng.randf() < 0.4:
		its.append({"k": "medpen", "n": 1})
	if rng.randf() < 0.35 or c.rare:
		var keys := ["pistol", "smg", "rifle", "shotgun"]
		var rar := roll_rarity(2 if c.rare else 0)
		var k: String = "energy" if rar >= 2 and rng.randf() < 0.4 else keys[rng.randi() % keys.size()]
		its.append({"k": "gun:%s:%d" % [k, rar], "n": 1})
	if rng.randf() < 0.3 or c.rare:
		var pc := roll_piece(true)
		if pc != "":
			its.append({"k": pc, "n": 1})
	var vals := ["chip", "cell", "parts", "meds"]
	for k2 in range(rng.randi_range(1, 2)):
		its.append({"k": vals[rng.randi() % vals.size()], "n": rng.randi_range(1, 2 + tier)})
	if rng.randf() < 0.2:
		its.append({"k": "food:ration", "n": 1})
	if c.rare:
		its.append_array(vault_loot())
	loot_log.append("a crate")
	return merge(its)

## A downed enemy's gear: often their gun, sometimes a suit piece, gang
## tags or data chips, and a few credits.
func body_loot(e: Dictionary) -> Array:
	var tier := int(mission.tier)
	var fk := str(mission.foe)
	var its: Array = []
	var guns := {"bandit": ["pistol", "smg", "shotgun"], "rust": ["shotgun", "rifle", "pistol"], "guard": ["rifle", "smg", "pistol"]}
	if guns.has(fk) and (rng.randf() < 0.45 or e.boss):
		var gl: Array = guns[fk]
		its.append({"k": "gun:%s:%d" % [gl[rng.randi() % gl.size()], roll_rarity(1 if e.boss else 0)], "n": 1})
	if rng.randf() < (0.6 if e.boss else 0.2):
		var pc := roll_piece(false)
		if pc != "":
			its.append({"k": pc, "n": 1})
	match fk:
		"bandit", "rust":
			if rng.randf() < 0.5:
				its.append({"k": "tags", "n": rng.randi_range(1, 3)})
		"guard":
			if rng.randf() < 0.4:
				its.append({"k": "chip", "n": rng.randi_range(1, 2)})
		"husk":
			if rng.randf() < 0.7:
				its.append({"k": "husk", "n": rng.randi_range(1, 2)})
	if rng.randf() < 0.25:
		its.append({"k": "cell", "n": 1})
	if rng.randf() < 0.15:
		its.append({"k": "medpen", "n": 1})
	if tier >= 3 and rng.randf() < 0.04 + (0.2 if e.boss else 0.0):
		its.append({"k": "relic", "n": 1})
	if rng.randf() < 0.5:
		its.append({"k": "cr", "n": rng.randi_range(20, 60) * tier})
	return its

## A suit piece fitting this site: what these foes wear (any maker's set
## of the site's tier for crates).
func roll_piece(any_maker: bool) -> String:
	var tier := int(mission.tier)
	var pool: Array = Suits.foe_sets(str(mission.foe), tier)
	if any_maker or pool.is_empty():
		pool = []
		for k in Suits.SET_ORDER:
			if int(Suits.SETS[k].tier) <= clampi(1 + tier / 2, 1, 3):
				pool.append(k)
	if pool.is_empty():
		return ""
	var sl: String = ["helmet", "torso", "legs", "legs", "helmet"][rng.randi() % 5]
	if any_maker and rng.randf() < 0.15:
		return "suit:pack:" + str(Suits.PACK_ORDER[mini(rng.randi() % 3, tier)])
	return "suit:%s:%s" % [sl, str(pool[rng.randi() % pool.size()])]

static func merge(its: Array) -> Array:
	var out: Array = []
	for e in its:
		var found := false
		for o in out:
			if str(o.k) == str(e.k):
				o.n = int(o.n) + int(e.n)
				found = true
				break
		if not found:
			out.append({"k": str(e.k), "n": int(e.n)})
	return out

## Opened crates keep what you left in them if you come back (a death, a
## second trip): stored on the contract.
func save_crate(c: Dictionary):
	if not mission.has("crates") or not mission.crates is Dictionary:
		mission["crates"] = {}
	mission.crates[str(crates.find(c))] = c.get("items", [])

func open_drop(d: Dictionary):
	if d.kind == "box":
		open_loot("YOUR BODY BOX", "Everything you had on you when you went down. Put it back on, or take it piece by piece.", d.items, Callable(), {"box": d.box})
	else:
		open_loot(str(d.get("name", "Body")).to_upper(), "Search them for anything useful.", d.items)

func open_loot(title: String, sub: String, items: Array, on_close := Callable(), o := {}):
	close_loot()
	loot_ui = InvWin.LootPanel.new(g, title, sub, items, o)
	add_child(loot_ui)
	loot_ui.closed.connect(func():
		loot_ui = null
		if on_close.is_valid():
			on_close.call())

func close_loot():
	if loot_ui != null and is_instance_valid(loot_ui):
		loot_ui.close()
	loot_ui = null

# ---------------------------------------------------------- loot and robots

## v0.35: restore what a second trip finds (opened crates, hauled cargo,
## your body box), add the site's bulk cargo stacks and the robots' paths.
func setup_loot():
	var saved = mission.get("crates", {})
	if saved is Dictionary:
		for k in saved:
			var i := int(k)
			if i >= 0 and i < crates.size():
				crates[i].open = true
				crates[i].items = saved[k]
	if g.get("loadout") != null and str(mission.get("id", "")) != "":
		for b in g.loadout.boxes_for(str(mission.id)):
			drops.append({"p": Vector2(float(b.p[0]), float(b.p[1])), "items": b.items, "kind": "box", "box": b, "name": "Body box"})
	gen_cargo()
	if "--loot-demo" in OS.get_cmdline_user_args():
		loot_demo.call_deferred()
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, MW, MH)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T * 0.5, T * 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for x in range(MW):
		for y in range(MH):
			if not tiles.has(Vector2i(x, y)):
				astar.set_point_solid(Vector2i(x, y), true)
	build_walk_astar()

## A grid for followers, hunters and runners that steers round props and
## cover too, so nobody walks into a crate and stays there.
func build_walk_astar():
	walk_astar = AStarGrid2D.new()
	walk_astar.region = Rect2i(0, 0, MW, MH)
	walk_astar.cell_size = Vector2(T, T)
	walk_astar.offset = Vector2(T * 0.5, T * 0.5)
	walk_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	walk_astar.update()
	var blocks: Array = solids + covers
	for x in range(MW):
		for y in range(MH):
			var c := Vector2i(x, y)
			if not tiles.has(c):
				walk_astar.set_point_solid(c, true)
				continue
			var r := Rect2(Vector2(x, y) * T, Vector2(T, T)).grow(-3.0)
			for b in blocks:
				if (b as Rect2).intersects(r):
					walk_astar.set_point_solid(c, true)
					break

## dev (-- --derelict --loot-demo [crate|robots|body]): a looting scene
## for renders: the guards near the first cargo stack are down, a body to
## search beside you, the stack tagged and a robot on its way back with it.
func loot_demo():
	var args := OS.get_cmdline_user_args()
	var i := args.find("--loot-demo")
	var what := args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "robots"
	if cargo.is_empty():
		return
	var cg: Dictionary = cargo[0]
	for e in enemies:
		e.dead = true
	player.p = cg.p + Vector2(36, 26)
	cam = player.p
	var dp: Vector2 = player.p + Vector2(-22, 14)
	if blocked(dp, 6.0):
		dp = player.p + Vector2(22, -10)
	drops.append({"p": dp, "items": [{"k": "gun:rifle:1", "n": 1}, {"k": "suit:helmet:scav", "n": 1}, {"k": "tags", "n": 2}], "kind": "body", "name": "Bandit"})
	match what:
		"crate":
			if not crates.is_empty():
				player.p = crates[0].p + Vector2(0, 24)
				cam = player.p
				open_crate(crates[0])
		"body":
			open_drop(drops.back())
		_:
			if cargo.size() > 1:
				tag_cargo(cargo[1])
			tag_cargo(cg)
			for k in range(1200):
				step_bots(1.0 / 30.0)
				if bots.any(func(b): return str(b.carry) != "" and b.p.distance_to(player.p) < 140.0):
					for b in bots:
						b.wait = 12.0         # hold the pose for the render
					break

## Bulk cargo on this site, from its own random stream so the rest of the
## layout doesn't change: salvage everywhere, contraband in bandit holds,
## crated corporate goods in guarded facilities.
func gen_cargo():
	var cr := RandomNumberGenerator.new()
	cr.seed = int(mission.seed) * 31 + 7
	var tier := int(mission.tier)
	var n := 1 + cr.randi() % 2 + (1 if bool(mission.get("illegal", false)) else 0)
	var hauled: Array = mission.get("hauled", []) if mission.get("hauled") is Array else []
	var used := {}
	# draw rooms until n stacks are placed (a draw that hits the start room or
	# a used room is redrawn; before v0.43 it was skipped, so an unlucky seed
	# left a site with no cargo at all)
	var tries := 0
	while cargo.size() < n and tries < 24:
		tries += 1
		var ri := cr.randi() % rooms.size()
		# a roll on the start room or a used one moves to the next free room
		# (it used to be dropped, so a site could come with no cargo at all)
		for step in range(rooms.size()):
			if ri != start_room and not used.has(ri):
				break
			ri = (ri + 1) % rooms.size()
		if ri == start_room or used.has(ri):
			continue
		used[ri] = true
		var r: Rect2i = rooms[ri]
		var p := Vector2((r.position.x + 1.3) * T, (r.end.y - 1.2) * T)
		var id := ""
		var fk := str(mission.foe)
		if fk == "guard":
			var gk: Array = ["cores", "meds", "parts", "textiles"]
			id = "goods:" + str(gk[cr.randi() % gk.size()])
		elif fk == "bandit" and cr.randf() < 0.45 and g.get("contraband") != null:
			var ck: Array = g.contraband.GOODS.keys()
			id = "illicit:" + str(ck[cr.randi() % ck.size()])
		else:
			var ri2: int = g.crafting.res_index(SALVAGE[cr.randi() % SALVAGE.size()]) if g.get("crafting") != null else 0
			id = "ore:%d" % maxi(0, ri2)
		var units := cr.randi_range(2, 4) + 2 * tier
		var cu := int(g.ship.CELL_UNITS) if g.get("ship") != null else 3
		var size := "1x1" if units <= cu else ("1x2" if units <= cu * 2 else "2x2")
		var idx := cargo.size()
		cargo.append({"i": idx, "p": p, "k": "cargo:" + id, "n": units, "size": size, "tagged": false, "gone": hauled.has(idx)})
		if not hauled.has(idx):
			# a cargo stack is waist-high cover: it halves fire and blocks
			# walking, but you (and the guards) can see and shoot over it
			covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))

## Room in your hold for a stack, after what's already tagged.
func tag_room(cg: Dictionary) -> int:
	if g.get("hold") == null:
		return 0
	var id := str(cg.k).substr(6)
	var pending := 0
	for c2 in cargo:
		if c2.tagged and not c2.gone and str(c2.k).substr(6).split(":")[0] == id.split(":")[0]:
			pending += int(c2.n)
	return g.hold.open_room(id) - pending

## You point, they carry: tag a stack and the next free robot fetches it.
func tag_cargo(cg: Dictionary) -> bool:
	if cg.tagged or cg.gone or tag_room(cg) < int(cg.n):
		if not cg.tagged and not cg.gone:
			g.notify("No room in your hold for that", Color("#ff8a4a"))
		return false
	cg.tagged = true
	haul_jobs.append(cg)
	if bots.is_empty():
		spawn_bots()
	g.audio.play("tick", Vector2.ZERO)
	g.notify("Tagged: your loader robots are coming for it", Color("#56d8ff"))
	return true

func spawn_bots():
	var n := 2
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	if str(h.get("cls", "S")) in ["L", "XL", "C"]:
		n = 3
	for i in range(n):
		bots.append({"p": exit_p + Vector2(-14.0 + 14.0 * i, -T * 0.6), "home": exit_p + Vector2(-14.0 + 14.0 * i, -T * 0.4), "path": [],
			"job": {}, "carry": "", "face": PI * 0.5, "k": rng.randf() * 3.0, "wait": 0.6 * i, "stage": ""})

func path_to(a: Vector2, b: Vector2) -> Array:
	var ta := Vector2i(clampi(floori(a.x / T), 0, MW - 1), clampi(floori(a.y / T), 0, MH - 1))
	var tb := Vector2i(clampi(floori(b.x / T), 0, MW - 1), clampi(floori(b.y / T), 0, MH - 1))
	var pts: Array = Array(astar.get_point_path(ta, tb)) if astar != null and not astar.is_point_solid(ta) and not astar.is_point_solid(tb) else []
	pts.append(b)
	return pts

## A walking route round props and cover (walk_astar). Ends on a blocked
## tile snap to the nearest open one.
func foot_path(a: Vector2, b: Vector2) -> Array:
	if walk_astar == null:
		return path_to(a, b)
	var ta := open_tile(a)
	var tb := open_tile(b)
	if ta.x < 0 or tb.x < 0:
		return path_to(a, b)
	var pts: Array = Array(walk_astar.get_point_path(ta, tb))
	if pts.is_empty():
		return path_to(a, b)
	pts.append(b)
	return pts

func open_tile(p: Vector2) -> Vector2i:
	var t0 := Vector2i(clampi(floori(p.x / T), 0, MW - 1), clampi(floori(p.y / T), 0, MH - 1))
	if not walk_astar.is_point_solid(t0):
		return t0
	for r in range(1, 4):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var c := t0 + Vector2i(dx, dy)
				if c.x < 0 or c.y < 0 or c.x >= MW or c.y >= MH or walk_astar.is_point_solid(c):
					continue
				var d := ((Vector2(c) + Vector2(0.5, 0.5)) * T).distance_to(p)
				if d < bd:
					bd = d
					best = c
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## Crates being fetched or waiting for a robot.
func hauling() -> int:
	var n := haul_jobs.size()
	for b in bots:
		if not (b.job as Dictionary).is_empty():
			n += 1
	return n

func step_bots(dt: float):
	for b in bots:
		b.k = float(b.k) + dt
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if (b.path as Array).is_empty():
			if (b.job as Dictionary).is_empty():
				if not haul_jobs.is_empty():
					b.job = haul_jobs.pop_front()
					b.stage = "fetch"
					b.path = path_to(b.p, b.job.p + Vector2(0, 12))
				elif b.p.distance_to(b.home) > 3.0:
					b.path = path_to(b.p, b.home)
			continue
		var to: Vector2 = b.path[0]
		var d: Vector2 = to - b.p
		var stp := BOT_SPEED * dt
		if d.length() <= stp:
			b.p = to
			b.path.pop_front()
			if (b.path as Array).is_empty():
				bot_arrived(b)
		else:
			b.p = b.p + d.normalized() * stp
			b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))

func bot_arrived(b: Dictionary):
	var j: Dictionary = b.job
	if j.is_empty():
		return
	if b.stage == "fetch":
		# lift the crate onto its back and head for the airlock
		b.stage = "deliver"
		b.carry = str(j.size)
		b.wait = 0.5
		j.gone = true
		for i in range(covers.size() - 1, -1, -1):
			if (covers[i] as Rect2).has_point(j.p):
				covers.remove_at(i)
		b.path = path_to(b.p, exit_p + Vector2(0, -T * 0.6))
		g.audio.play("clamp", Vector2.ZERO, -8.0)
	else:
		var id := str(j.k).substr(6)
		var put: int = g.hold.load_units(id, int(j.n))
		if not mission.get("hauled") is Array:
			mission["hauled"] = []
		mission.hauled.append(int(j.i))
		var nm: String = g.hold.item_info(id).name
		if put > 0:
			g.notify("Loader robot stowed %d %s in your hold" % [put, nm], Color("#56d8ff"))
			loot_log.append("%d %s" % [put, nm])
		if put < int(j.n):
			g.notify("Hold full: %d %s left on the dock" % [int(j.n) - put, nm], Color("#ff8a4a"))
		b.carry = ""
		b.job = {}
		b.stage = ""
		b.wait = 0.4
		b.path = []

## Relic gear only vaults and bosses carry (v0.35: as items to take).
func vault_loot() -> Array:
	var its: Array = []
	var pool := [["helmet", "bounty"], ["helmet", "relic"], ["torso", "stealth"]]
	var pick: Array = pool[rng.randi() % pool.size()]
	if g.personal.owns(pick[0], pick[1]):
		its.append({"k": "gun:energy:3", "n": 1})
		loot_log.append("Relic Voidcaster")
	else:
		its.append({"k": "suit:%s:%s" % [pick[0], pick[1]], "n": 1})
		loot_log.append(str(g.personal.info(pick[0], pick[1]).get("name", pick[1])))
	its.append({"k": "relic", "n": rng.randi_range(1, 2)})
	# v0.26: vaults hold crafting blueprints too
	if g.get("crafting") != null:
		var bk: String = g.crafting.roll("vault", int(mission.tier) + 1)
		if bk != "":
			loot_log.append(str(g.crafting.bp(bk).name) + " blueprint")
	return its

func leave():
	if leaving:
		return
	close_loot()
	var left := hauling()
	if left > 0:
		g.notify("%d tagged crate%s left behind" % [left, "" if left == 1 else "s"], Color("#ff8a4a"))
	var note := ""
	if g.get("roles") != null:
		g.roles.squad_back(downed(), objective.done)
		g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	if objective.done:
		if not loot_log.is_empty():
			note = " · loot: " + ", ".join(loot_log.slice(0, 4))
		g.ground.complete(note)
	leaving = true
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "UNDOCKING", "exit_sub": str(mission.site)})

# ------------------------------------------------------------- draw

func visible_at(p: Vector2, r: float) -> bool:
	return view_rect.grow(r).has_point(p)

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], 1.0, tint(st[3]), st[4], st[5])

func frame(base: String, e: Dictionary) -> String:
	if not e.moving:
		return base + "_aim" if e.state == "fight" else base + "_idle"
	return base + ("_walk0" if int(float(e.walk) / 9.0) % 2 == 0 else "_walk1")

func draw_room(v):
	for pr in props:
		if visible_at(pr[1], 60.0):
			v.put(pr[0], pr[1], pr[2], 1.0, tint(pr[3]), pr[4], pr[5])
	for d in drops:
		if visible_at(d.p, 30.0) and not (d.items as Array).is_empty():
			var hl := 0.3 if near is Dictionary and near.get("d") == d else 0.0
			if d.kind == "box":
				v.put("vx_int_body_box", d.p, 0.0, 1.0, Color(0, 0, hl, 1), 0.0, d.p.y)
				v.add_light(d.p, 14.0, 60.0, Color(0.3, 1.0, 0.9), 0.7 + 0.3 * sin(t * 3.0))
			else:
				v.put("vx_int_loot_drop", d.p, float(hash(d.p)) * 0.001, 1.0, Color(0, 0, hl, 1), 0.0, d.p.y - 2.0)
				v.add_light(d.p, 10.0, 34.0, Color(1.0, 0.75, 0.3), 0.45)
	for cg in cargo:
		if not cg.gone and visible_at(cg.p, 30.0):
			var hl2 := 0.3 if near is Dictionary and near.get("cg") == cg else 0.0
			v.put("vx_int_crate_" + str(cg.size), cg.p, 0.0, 1.0, Color(float(RUST_SLOT) / 255.0, 0, hl2, 1), 0.0, cg.p.y)
			if cg.tagged:
				v.add_light(cg.p, 18.0, 40.0, Color(0.35, 0.9, 1.0), 0.7)
	for b in bots:
		if visible_at(b.p, 30.0):
			var z := absf(sin(float(b.k) * 9.0)) * 0.4
			v.put("vx_int_loader_bot", b.p, float(b.face), 1.0, Color(float(SITE_SLOT) / 255.0, 0, 0, 1), z, b.p.y + 0.2)
			if str(b.carry) != "":
				v.put("vx_int_crate_" + str(b.carry), b.p, float(b.face), 0.8 if str(b.carry) == "2x2" else 1.0, Color(float(RUST_SLOT) / 255.0, 0, 0, 1), z + 13.5, b.p.y + 0.3)
			v.add_light(b.p + Vector2.from_angle(float(b.face)) * 8.0, z + 12.0, 24.0, Color(0.4, 0.95, 1.0), 0.5)
	for c in crates:
		if visible_at(c.p, 40.0):
			var nm := "vx_int_loot_crate_rare" if c.rare else "vx_int_loot_crate"
			v.put(nm, c.p, 0.0, 1.0 if not c.rare else 1.4, Color(0, 0, 0.3 if near is Dictionary and near.get("c") == c else 0.0, 1), 0.0, c.p.y)
			if not c.open:
				v.add_light(c.p, 20.0, 50.0, Color(1.0, 0.8, 0.3) if not c.rare else Color(0.8, 0.4, 1.0), 0.6)
	if str(objective.kind) == "core" and not objective.taken:
		v.put("vx_int_pedestal", objective.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, objective.p.y)
		if v.has_sprite("vx_holo_range"):
			v.put("vx_holo_range", objective.p, t * 1.5, 0.8, Color(0, 0, 0, 1), 14.0 + sin(t * 2.0) * 1.5, objective.p.y + 0.2)
		v.add_light(objective.p, 20.0, 80.0, Color(0.4, 0.9, 1.0), 1.0)
	if str(objective.kind) == "vault":
		v.put("vx_int_loot_crate_rare", objective.p, 0.0, 2.0, Color(0, 0, 0, 1), 0.0, objective.p.y)
		if not objective.taken:
			v.add_light(objective.p, 24.0, 90.0, Color(0.8, 0.4, 1.0), 1.0)
	for c in objective.get("charges", []):
		if visible_at(c.p, 40.0):
			v.put("vx_int_pedestal", c.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, c.p.y)
			var blink := 0.5 + 0.5 * float(int(t * 4.0) % 2)
			v.add_light(c.p, 18.0, 70.0, Color(1.0, 0.25, 0.15) if c.set else Color(1.0, 0.75, 0.3), blink if c.set else 0.8)
	if str(objective.kind) == "escort":
		v.put("vx_int_pedestal", objective.p, 0.0, 1.0, tint(SITE_SLOT), 0.0, objective.p.y)
		v.add_light(objective.p, 20.0, 80.0, Color(0.4, 1.0, 0.6) if str(objective.stage) != "lead" else Color(0.4, 0.8, 1.0), 0.9)
	if pod_p != Vector2.INF and visible_at(pod_p, 60.0):
		v.put("vx_int_bulkhead", pod_p + Vector2(0, -T * 0.6), 0.0, 1.0, tint(SITE_SLOT), 0.0, pod_p.y - T * 0.5)
		v.add_light(pod_p, 30.0, 90.0, Color(1.0, 0.3, 0.2), 0.5 + 0.5 * sin(t * 4.0))
	for h in hostages:
		if visible_at(h.p, 30.0):
			v.put("vx_chr_crew", h.p, float(h.face), 1.0, Color(0, 0, 0, 1), 0.0, h.p.y + 0.1)
	if not vip.is_empty() and not vip.dead and visible_at(vip.p, 30.0):
		v.put("vx_chr_crew", vip.p, float(vip.face), 1.0, Color(0, 0, 0.6 * float(vip.get("hurt", 0.0)), 1), 0.0, vip.p.y + 0.1)
		v.add_light(vip.p, 20.0, 40.0, Color(1.0, 0.8, 0.3), 0.5)
	var mdl := str(foe.model)
	for e in enemies:
		if not visible_at(e.p, 30.0):
			continue
		if e.dead:
			continue
		var tn := Color(0, 0, 0.6 * float(e.hit), 1)
		v.put(frame(mdl, e), e.p, e.face, 1.25 if e.boss else 1.0, tn, 0.0, e.p.y + 0.1)
	if not crew.is_empty():
		var cm := "vx_chr_crew"
		v.put(cm, crew.p, crew.face, 1.0, Color(0, 0, 0, 1), 0.0, crew.p.y + 0.1)
	for a in allies:
		if visible_at(a.p, 30.0):
			v.put("vx_chr_crew", a.p, float(a.face), 1.0, Color(0, 0, 0.45 if a.down else 0.0, 1), 0.0, a.p.y + 0.1)
	if not dead:
		var pose := "aim"
		if player.moving and float(player.roll) <= 0.0:
			pose = "walk0" if int(float(player.walk) / 9.0) % 2 == 0 else "walk1"
		var lift := 0.0
		if float(player.roll) > 0.0:
			lift = sin((1.0 - float(player.roll) / ROLL_T) * PI) * 6.0
		g.personal.draw(v, player.p, float(player.face), lift, player.p.y + 0.1, pose)
	# lights
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(6, ls.size())):
		v.add_light(ls[i], 50.0, 200.0, Color(1.0, 0.75, 0.55), 0.7)
	v.add_light(player.p, 30.0, 120.0, Color(0.7, 0.85, 1.0), 0.5)
	v.add_light(exit_p, 30.0, 90.0, Color(0.4, 1.0, 0.6) if objective.done else Color(0.4, 0.8, 1.0), 0.9)
	var nb := 0
	for b in bullets:
		if nb < 10 and visible_at(b.p, 20.0):
			v.add_light(b.p, GUN_H, 40.0, b.col, 0.8)
			nb += 1

## Bullets, muzzle sparks and the aim line, over the voxels (room space,
## lifted to gun height).
func draw_fx():
	var lift := Vector2(0, -GUN_H * vox.view_tan)
	for b in bullets:
		var tail: Vector2 = b.p - b.v.normalized() * 14.0
		fx_node.draw_line(tail + lift, b.p + lift, b.col, 2.0)
	for s in sparks:
		fx_node.draw_circle(s.p + lift, 10.0 * (1.0 - s.t), Color(s.col.r, s.col.g, s.col.b, s.t))
	draw_ally_fx(lift)
	for cg in cargo:
		if cg.tagged and not cg.gone and visible_at(cg.p, 20.0):
			var c: Vector2 = cg.p + Vector2(0, -26.0 * vox.view_tan - 4.0 + sin(t * 4.0) * 2.0)
			var pts := PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0), c + Vector2(0, -4)])
			fx_node.draw_polyline(pts, Color(0.35, 0.9, 1.0, 0.9), 1.5)
	if player.aim and not dead:
		fx_node.draw_line(player.p + lift + aim * 14.0, player.p + lift + aim * 140.0, Color(1.0, 0.3, 0.2, 0.35), 1.0)
	for e in enemies:
		if not e.dead and (e.boss or float(e.hp) < float(e.max_hp)) and visible_at(e.p, 20.0):
			var top: Vector2 = e.p + Vector2(-10, -40.0 * vox.view_tan - 6.0)
			fx_node.draw_rect(Rect2(top, Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top, Vector2(20.0 * float(e.hp) / float(e.max_hp), 2.5)), Color(1.0, 0.3, 0.2))

func draw_ally_fx(lift: Vector2):
	if not vip.is_empty() and not vip.dead and visible_at(vip.p, 20.0):
		var vt: Vector2 = vip.p + Vector2(-12, -40.0 * vox.view_tan - 6.0)
		fx_node.draw_rect(Rect2(vt, Vector2(24, 3)), Color(0, 0, 0, 0.6))
		fx_node.draw_rect(Rect2(vt, Vector2(24.0 * float(vip.hp) / float(vip.max_hp), 3)), Color(1.0, 0.8, 0.3))
	for a in allies:
		if not visible_at(a.p, 20.0):
			continue
		var top: Vector2 = a.p + Vector2(-10, -40.0 * vox.view_tan - 6.0)
		if a.down:
			var c: Vector2 = a.p + lift * 0.5
			var k := 4.0 + sin(t * 6.0)
			fx_node.draw_line(c - Vector2(k, 0), c + Vector2(k, 0), Color(1.0, 0.3, 0.3), 2.0)
			fx_node.draw_line(c - Vector2(0, k), c + Vector2(0, k), Color(1.0, 0.3, 0.3), 2.0)
		elif float(a.hp) < float(a.max_hp):
			fx_node.draw_rect(Rect2(top, Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top, Vector2(20.0 * float(a.hp) / float(a.max_hp), 2.5)), Color(0.4, 0.9, 1.0))

## The Suit HUD's combat block: contract and objective top-left, vitals
## bottom-left, gun and ammo bottom-right, squad line, the world prompt.
func feed_suit():
	if suit == null:
		return
	suit.set_place(str(mission.name), "%s  ·  %s" % [str(mission.get("site", "Derelict")), "weapons free" if not bool(mission.get("illegal", false)) else "illegal boarding"])
	suit.set_objective("CONTRACT", [[objective_text(), Style.GOLD if objective.done else Color("#a7e2d6")]])
	var gd: Dictionary = g.personal.gun()
	var ammo := "RELOADING" if float(player.reload) > 0.0 else "%d / %d" % [int(player.ammo), int(stats().mag)]
	var ng: int = g.personal.st().guns.size()
	var keys: String = g.controls.fill("{medpen} heal  ·  {roll} roll  ·  {reload} reload  ·  {ads} aim  ·  " + ("{gun_prev}/{gun_next} guns" if g.controls.shown_device() == "pad" else ("1-%d guns" % ng if ng > 1 else "one gun drawn")))
	if g.get("loadout") != null:
		var lo = g.loadout
		var inv_line: String = g.controls.fill("Inventory %d / %d slots  ·  {win_inventory} open" % [lo.used(), lo.capacity()]) + ("  ·  robots hauling %d" % hauling() if hauling() > 0 else "")
		suit.set_objective("CONTRACT", [[objective_text(), Style.GOLD if objective.done else Color("#a7e2d6")],
			[inv_line, Color("#ffc457") if lo.free_slots() > 0 else Color("#ff8a4a")]])
	var squad := ""
	if not allies.is_empty():
		squad = "SQUAD  %d/%d STANDING" % [allies.size() - downed(), allies.size()]
	suit.set_combat({"hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"gun": g.personal.gun_name(gd), "gun_col": Color(g.personal.RARITY_COL[int(gd.get("r", 0))]), "ammo": ammo, "keys": keys,
		"squad": squad, "squad_col": Style.CYAN if downed() == 0 else Color("#ffb347")})
	var at = null
	if near is Dictionary:
		var np: Vector2 = player.p
		match str(near.kind):
			"revive":
				np = near.a.p
			"exit":
				np = exit_p
			"crate":
				np = near.c.p
			"drop":
				np = near.d.p
			"cargo":
				np = near.cg.p
			"objective":
				np = objective.p
			"crew":
				np = crew.p
			"charge":
				np = near.c.p
			"hostage":
				np = near.h.p
		at = world.position + (np - Vector2(0, 30.0)) * world.scale
	suit.set_prompt(prompt, at)

## World-space marks only: the crosshair and the hurt flash. Every readout
## is on the Suit HUD (feed_suit).
func draw_hud():
	var vs := get_viewport_rect().size
	# crosshair
	var m := get_viewport().get_mouse_position()
	hud.draw_arc(m, 8.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
	if hurt_flash > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0, 0, 0.18 * hurt_flash))

## For tests: aim at a point and fire one shot.
func shoot_at(p: Vector2) -> bool:
	aim = (p - player.p).normalized()
	player.cool = 0.0
	return fire()
