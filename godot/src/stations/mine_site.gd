extends "res://src/stations/prison.gd"
## What the places of Deadweight share, the Clans' mine prison: hand-dug
## tunnels along lines of points, timber frames across them, cart track, a hole
## with galleries below it, and how rock and boards are laid. Scenes:
## mine_prison.gd (the ring and the workings), mine_drift.gd (the old drift,
## flooding), mine_ride.gd (the cart down the ore line, and the dock).
## Models: art/voxel/pipeline/deadweight.py (vx_dw_*).

const HI := 34.5
const CANVAS := "#a08a62"           # the prisoners' overalls
const RAILS := {"ew": "vx_dw_rail_ew", "ns": "vx_dw_rail_ns"}
const OIL := Color(1.0, 0.66, 0.3)

var hole := {}                      # tiles of the open shaft
var wet := {}                       # tiles under water
var track := {}                     # tile -> its rail model
var crowd: Array = []               # people drawn where they stand: [who, p, face, does, legs]
var glow: Array = []                # hot spots that light what is near: [p, height, r, colour, k]

func own_mission() -> Dictionary:
	return {"type": "prison", "foe": "rust", "tier": 1, "seed": 7702, "illegal": false, "name": "Deadweight", "site": "Deadweight", "wi": -1, "reward": 0}

func dress_up():
	read_city()
	side = "rust"
	bs = {"name": "", "hall": "#4a4038", "theme": "hulk", "posts": []}
	vox.set_tint(RUST_SLOT, Color("#5a4c3e"))
	vox.set_tint(PR_SLOT, Color("#8a7a5c"))
	vox.set_tint(g.personal.SLOT_SUIT, Color(CANVAS))

func _below():
	below = Node2D.new()
	below.show_behind_parent = true
	below.draw.connect(func(): below.draw_rect(Rect2(-600, -600, mw * T + 1200, mh * T + 1200), Color("#0c0a09")))
	world.add_child(below)

func at_tile(x: float, y: float) -> Vector2:
	return Vector2(x, y) * T

static func wob(x: float, y: float) -> float:
	return 0.7 * sin(x * 1.3 + 0.4 * y) + 0.6 * sin(y * 1.1 + x * 0.4)

# ---------------------------------------------------------------- digging

## A tunnel along points, `w` tiles to either side, with rough walls.
func dig(pts: Array, w: float, model: String, place: String):
	for i in range(pts.size() - 1):
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(w + 2.0)
		for y in range(int(r.position.y), int(r.end.y) + 1):
			for x in range(int(r.position.x), int(r.end.x) + 1):
				var c := Vector2(x + 0.5, y + 0.5)
				if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= w + 0.28 * wob(x, y) and gr.at(x, y) == Grid.VOID:
					gr.put(x, y, 0.0, model, place)

func chamber(cx: float, cy: float, rx: float, ry: float, model: String, place: String):
	for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			if Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length() <= 1.0 + 0.07 * wob(x, y) and not hole.has(Vector2i(x, y)):
				gr.put(x, y, 0.0, model, place)

func room(x0: int, y0: int, w: int, h: int, model: String, place: String):
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			if not hole.has(Vector2i(x, y)):
				gr.put(x, y, 0.0, model, place)

## Cart track from corner to corner along the tiles (straight runs only).
func rails(pts: Array):
	var list: Array = []
	for i in range(pts.size() - 1):
		var a := Vector2i(pts[i][0], pts[i][1])
		var b := Vector2i(pts[i + 1][0], pts[i + 1][1])
		var d := (b - a).sign()
		while a != b:
			list.append(a)
			a += d
	list.append(Vector2i(pts[-1][0], pts[-1][1]))
	for i in range(list.size()):
		var q: Vector2i = list[i]
		for k in range(9):                    # room either side of it
			var n := q + Vector2i(k % 3 - 1, k / 3 - 1)
			if gr.at(n.x, n.y) == Grid.VOID and gr.at(q.x, q.y) != Grid.VOID:
				gr.put(n.x, n.y, 0.0, gr.model(q.x, q.y), gr.place(q.x, q.y))
		var back: Vector2i = list[i - 1] - q if i > 0 else q - list[i + 1]
		var on: Vector2i = list[i + 1] - q if i < list.size() - 1 else -back
		if back.x == 0 and on.x == 0:
			track[q] = "vx_dw_rail_ns"
		elif back.y == 0 and on.y == 0:
			track[q] = "vx_dw_rail_ew"
		else:
			var s := back + on                    # y down here, north is up in the models
			track[q] = "vx_dw_rail_" + ("n" if s.y < 0 else "s") + ("e" if s.x > 0 else "w")

# ------------------------------------------------------------- laying it

func rock(q: Vector2i, z: float, order: float):
	lay(pick("vx_dw_top", 3, q.x, q.y, 60), at_tile(q.x + 0.5, q.y + 0.5), z, order)

## A face of cut rock going down from z along the south edge of tile q.
func face(q: Vector2i, z: float, order: float, n: int):
	for k in range(n):
		lay(pick("vx_dw_face", 4, q.x, q.y + k * 7, 50), at_tile(q.x + 0.5, q.y + 1.0) + Vector2(0, -5), z - 19.5 * (k + 1), order - k)

## Everything round and under the floors, once `gr` is settled.
func lay_rock():
	for x in range(-MARGIN, mw + MARGIN):
		for y in range(-MARGIN, mh + MARGIN):
			var q := Vector2i(x, y)
			if gr.at(x, y) != Grid.VOID or hole.has(q):
				continue
			mass[q] = true
			var hides: bool = gr.at(x, y - 1) != Grid.VOID or gr.at(x, y - 2) != Grid.VOID or hole.has(q + Vector2i(0, -1))
			rock(q, 8.0 if hides else HI, -5000.0 + y * T + (300.0 if not hides else 0.0))
			if gr.at(x, y + 1) != Grid.VOID or hole.has(q + Vector2i(0, 1)):
				for k in range(2 if not hides else 1):
					rise(pick("vx_dw_face", 4, x, y + k, 50), at_tile(x + 0.5, y + 1.0) + Vector2(0, -6), 0.0, RUST_SLOT, 17.0 * k)
	for q: Vector2i in tiles:
		var p := at_tile(q.x + 0.5, q.y + 0.5)
		if wet.has(q):
			lay("vx_dw_water", p, 0.5, -10000.0 + q.y * T)
			continue
		var nm: String = gr.model(q.x, q.y)
		lay(pick("vx_dw_plank", 4, q.x, q.y, 30) if nm in ["plank", "boards"] else Vary.tile("vx_dw_rock", q.x, q.y) if nm == "rock" else "vx_rn_walk", p, -2.0, -10000.0 + q.y * T)
	for q: Vector2i in track:
		lay(track[q], at_tile(q.x + 0.5, q.y + 0.5), 0.6, -9000.0 + q.y * T)

## A frame across a tunnel three (or four) tiles wide, its props on the walls.
func timber(x: float, y: float, w := 3):
	rise("vx_dw_set%d" % w, at_tile(x, y), 0.0)
	pools.append([at_tile(x - w * 0.22, y + 0.7), 3.0, OIL, 1.0])

func prop(x: float, y: float):
	rise("vx_dw_prop", at_tile(x, y), 2.0)
	pools.append([at_tile(x, y + 0.6), 3.4, OIL, 1.05])

func thing(nm: String, x: float, y: float, dy := 8.0, slot := RUST_SLOT):
	rise(nm, at_tile(x, y), dy, slot)

func ore(x: float, y: float, res: int, big := true):
	rise("vx_ter_ore_%d" % (1 if big else 0), at_tile(x, y), 6.0, res)
	glow.append([at_tile(x, y), 16.0, 62.0, Color(g.db.res(res).color), 0.9])

func who(job: String, x: float, y: float, facing: float, does := "wait", legs := "", cloth := -1):
	crowd.append([Folk3.make(job, hash([x, y, job]), cloth), at_tile(x, y), facing, does, legs])

func finish(place: Array, out: Vector2):
	names = place
	settle(names)
	for nm in names:
		bs.posts.append([nm, 0])
	hatch = out
	exit_p = hatch
	way_out = [{"k": "hatch", "p": hatch, "name": "", "go": ""}]
	objective = {"kind": "hulk", "p": hatch, "done": false, "taken": false}
	for r in range(1, 9):
		vox.set_tint(r, Color(g.db.res(r).color))

func light_mood() -> String:
	return "mine"

func draw_people(v):
	for f in crowd:
		if visible_at(f[1], 30.0):
			Folk3.draw(v, f[0], f[1], f[2], 0.0, f[1].y + 0.1, 0.0, false, Folk3.doing(f[0], f[3], t), f[4])
	for l in glow:
		if visible_at(l[0], 120.0):
			v.add_light(l[0], l[1], l[2], l[3], l[4])
