extends "res://src/stations/prison.gd"
## The air shafts under Gravelock: the second leg of the way out (prison.gd,
## the vent in the air plant). A maze of ducts two tiles wide:
##
##  * fans in pits across the duct. The blades run fast, then slow for a
##    moment (SLOW_T): dodge roll over the pit then. Walk in, or roll across
##    while they are fast, and you drop back to the start;
##  * steam from burst joints on a beat: wait it out, or roll through it;
##  * ends that go nowhere;
##  * what the fitters left in the ducts: vault it, or squeeze past.
##
## Slide into the grille at the far end, or stop and kick it, and you are out:
## out through the grille at the far end to planets/prison_run.gd. The same
## maze every time. Scene mode "prison_shafts".

const MAZE := ["#############################",
	"#S....#.......#.......#.....#",
	"#.###.#.#####.#.###.#.#.###.#",
	"#...#...#...#...#.#.#...#...#",
	"###.#####.#.#####.#.#####.###",
	"#...#.....#.......#...#.....#",
	"#.###.###########.###.#.###.#",
	"#.#...#.........#...#...#...#",
	"#.#.###.#######.###.#####.###",
	"#...#.....#...#.....#.......#",
	"#.#######.#.#.#######.#####.#",
	"#...........#.........#....E#",
	"#############################"]
## Pits, in cells, and the joints that steam.
const FANS := [[1, 6], [7, 11], [17, 11], [25, 9], [9, 5], [21, 6]]
const STEAM := [[2, 3], [4, 11], [12, 9], [20, 11], [23, 9], [16, 1], [25, 5]]
## Left in the ducts, on straight stretches: cell, and which way you pass.
const LEFT := [[1, 9, "y"], [3, 4, "y"], [2, 5, "x"], [10, 11, "x"], [13, 10, "y"], [15, 11, "x"], [21, 10, "y"]]
const FAST_T := 2.6
const SLOW_T := 1.7
const STEAM_GAP := 1.9
const STEAM_T := 1.1
const STEAM_HURT := 16.0
const DROP_HURT := 14.0

var fans: Array = []               # {p, r, a, t}
var jets: Array = []               # {p, t, hit}
var start_p := Vector2.ZERO

func cell_p(x: float, y: float) -> Vector2:
	return Vector2(x * 2.0 + 3.0, y * 2.0 + 3.0) * T

func generate():
	dress_up()
	names = ["The air shafts"]
	mw = MAZE[0].length() * 2 + 4
	mh = MAZE.size() * 2 + 4
	gr = Grid.new(mw, mh)
	for y in range(MAZE.size()):
		for x in range(MAZE[y].length()):
			if MAZE[y][x] != "#":
				for k in range(4):
					gr.put(x * 2 + 2 + k % 2, y * 2 + 2 + k / 2, 0.0, "duct", names[0])
	settle(names)
	bs.posts.append([names[0], 0])
	start_p = cell_p(1, 1)
	hatch = cell_p(27, 11)
	exit_p = hatch
	way_out = [{"k": "hatch", "p": hatch, "name": "", "go": ""}]
	objective = {"kind": "hulk", "p": hatch, "done": false, "taken": false}
	player.p = start_p
	var pit := {}
	for i in range(FANS.size()):
		var f: Array = FANS[i]
		for k in range(4):
			pit[Vector2i(f[0] * 2 + 2 + k % 2, f[1] * 2 + 2 + k / 2)] = true
		var p := cell_p(f[0], f[1])
		fans.append({"p": p, "r": Rect2(p - Vector2(T, T), Vector2(T, T) * 2.0), "a": float(i), "t": float(i) * 1.3})
		lay("vx_cd_fan", p, -16.0, -12000.0)
		pools.append([p, 2.6, Color(1.0, 0.5, 0.2), 1.0])
	for x in range(-MARGIN, mw + MARGIN):
		for y in range(-MARGIN, mh + MARGIN):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * T
			if gr.at(x, y) != Grid.VOID:
				if not pit.has(Vector2i(x, y)):
					lay("vx_ph_duct_v2" if (x * 7 + y * 3) % 5 == 0 else "vx_ph_duct", p, -1.5, -10000.0 + y * T)
				continue
			mass[Vector2i(x, y)] = true
			var hides: bool = gr.at(x, y - 1) != Grid.VOID
			lay(pick("vx_ph_hull", 3, x, y, 20), p, 6.0 if hides else 16.0, -5000.0 + y * T + (0.0 if hides else 400.0))
			if gr.at(x, y + 1) != Grid.VOID:
				rise("vx_ph_wall_steel_low", p, T * 0.4)
	for i in range(STEAM.size()):
		var p := cell_p(STEAM[i][0], STEAM[i][1])
		rise("vx_br_vent", p + Vector2(0, -17), 0.0)
		jets.append({"p": p, "t": float(i) * 0.7, "hit": false})
		pools.append([p, 2.4, Color(0.6, 0.85, 1.0), 0.9])
	for y in range(MAZE.size()):
		for x in range(MAZE[y].length()):
			if MAZE[y][x] != "#" and (x + y) % 4 == 0:
				pools.append([cell_p(x, y), 3.4, Color(0.9, 0.75, 0.5), 0.6])
	pools.append([start_p, 4.0, Color(0.4, 0.8, 1.0), 1.0])
	pools.append([hatch, 5.0, Color(0.7, 0.9, 1.0), 1.5])
	for l in LEFT:
		var up: bool = l[2] == "y"
		var p := cell_p(l[0], l[1]) + (Vector2(-10.0, 0) if up else Vector2(0, -12.0))
		var sz := Vector2(26, 19) if up else Vector2(19, 26)
		if _clears(p, sz, Vector2(0, 1) if up else Vector2(1, 0)):
			props.append(["vx_int_low_derelict_1", p, 0.0 if up else PI * 0.5, RUST_SLOT, 0.0, p.y + 4.0])
			covers.append(Rect2(p - sz * 0.5, sz))
	use("grille", hatch, 2.0, "Kick the grille out", "Kicking the grille", {"mark": true})

func can_use(u: Dictionary) -> bool:
	return str(u.k) == "grille" and fading.is_empty()

func used(_u: Dictionary):
	if leaving:
		return
	leaving = true
	g.audio.play("break", Vector2.ZERO)
	law().run_outside()

func offence() -> String:
	return ""

func raise_alarm():
	pass

static func slow(f: Dictionary) -> bool:
	return fposmod(float(f.t), FAST_T + SLOW_T) > FAST_T

static func blowing(j: Dictionary) -> bool:
	return fposmod(float(j.t), STEAM_GAP + STEAM_T) > STEAM_GAP

## Down a pit: hurt, and back where you came in.
func drop():
	if not fading.is_empty() or dead:
		return
	fading = {"t": 0.0, "sent": false}
	g.audio.play("crunch", Vector2.ZERO)
	shake = 0.6

func _step_fade(dt: float):
	if fading.is_empty():
		fade = maxf(0.0, fade - dt * 2.0)
		return
	fading.t = float(fading.t) + dt
	fade = minf(1.0, float(fading.t) * 4.0)
	if float(fading.t) > 0.45 and not fading.sent:
		fading.sent = true
		player.roll = 0.0
		player.p = start_p
		cam = player.p
		player.hp = float(player.hp) - DROP_HURT
		if float(player.hp) <= 0.0:
			die()
		else:
			g.notify("You dropped down the shaft and climbed back to where you came in", Color("#ffb347"))
	if float(fading.t) > 0.7:
		fading = {}

func step_site(dt: float):
	_step_fade(dt)
	if leaving or dead:
		return
	var p: Vector2 = player.p
	if float(player.roll) > 0.0 and p.distance_to(hatch) < 30.0:
		shake = maxf(shake, 0.6)         # feet first through the grille
		used({})
		return
	for f in fans:
		f.t = float(f.t) + dt
		f.a = float(f.a) + dt * (2.0 if slow(f) else 17.0)
		if (f.r as Rect2).grow(-5.0).has_point(p) and (float(player.roll) <= 0.0 or not slow(f)):
			drop()
	for j in jets:
		j.t = float(j.t) + dt
		if not blowing(j):
			j.hit = false
		elif not j.hit and absf(p.x - j.p.x) < 15.0 and absf(p.y - j.p.y) < 26.0 and fading.is_empty():
			j.hit = true
			hurt_player(STEAM_HURT, j.p, true)

func step_player(dt: float):
	if fading.is_empty():
		super(dt)
	else:
		player.moving = false

func resting() -> bool:
	return false

func objective_text() -> String:
	return "Find the way out of the shafts"

func hint() -> String:
	if (player.p as Vector2).distance_to(hatch) < 200.0:
		return "Slide into the grille to kick it out"
	return "Slide across a fan while its blades are slow. Sprint at a crate and you vault it"

func mood_line() -> String:
	return "out of your cell"

func draw_site(v):
	var wall := tint(RUST_SLOT)
	for f in fans:
		if visible_at(f.p, 70.0):
			v.put("vx_cd_fan_blades", f.p, float(f.a), 1.0, wall, -10.0, -9000.0)
			v.add_light(f.p, 6.0, 70.0, Color(0.4, 1.0, 0.5) if slow(f) else Color(1.0, 0.45, 0.15), 1.0)
	for j in jets:
		if blowing(j) and visible_at(j.p, 60.0):
			v.add_light(j.p, 16.0, 60.0, Color(0.8, 0.92, 1.0), 0.7)

func draw_fx():
	super()
	for j in jets:
		if not blowing(j) or not visible_at(j.p, 60.0):
			continue
		var u := fposmod(float(j.t), STEAM_GAP + STEAM_T) - STEAM_GAP
		for k in range(18):
			var life := fposmod(u * 2.2 + k / 18.0, 1.0)
			fx_node.draw_circle(up_at((j.p as Vector2) + Vector2(sin(k * 2.3 + u * 6.0) * (3.0 + 10.0 * life), -16.0 + 44.0 * life), 14.0), 3.0 + 9.0 * life, Color(0.85, 0.93, 1.0, 0.2 * (1.0 - life) * minf(1.0, u * 6.0)))

func step_text() -> Array:
	return []                         # the signs in here do it
