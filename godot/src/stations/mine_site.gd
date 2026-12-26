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
## Furniture you walk round, and how much of its picture stands on the floor.
const BULK := {"vx_dw_bunk": 0.6, "vx_dw_table": 0.6, "vx_dw_stove": 0.6, "vx_dw_scale": 0.55, "vx_dw_powder": 0.5, "vx_dw_cart": 0.6, "vx_dw_cart_full": 0.6, "vx_dw_keg": 0.6, "vx_dw_fall": 0.6, "vx_dw_boards": 0.4,
	"vx_ph_desk": 0.6, "vx_rn_pump": 0.6, "vx_rn_hopper": 0.6, "vx_int_crates": 0.6, "vx_int_clut_barrels": 0.6, "vx_int_bench": 0.5}

var hole := {}                      # tiles of the open shaft
var wet := {}                       # tiles under water
var track := {}                     # tile -> its rail model
var crowd: Array = []               # people drawn where they stand: [who, p, face, does, legs]
var roof: Array = []                # stones on their way down: {p, t, hit}
var roof_t := 4.0
var glow: Array = []                # hot spots that light what is near: [p, height, r, colour, k]

const ROOF_GAP := Vector2(5.0, 8.5)      # s between falls under a bad roof
const ROOF_T := 1.5                      # s it trickles before it comes down
const ROOF_HURT := 20.0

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
			if gr.at(n.x, n.y) == Grid.VOID and not hole.has(n) and gr.at(q.x, q.y) != Grid.VOID:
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

## Nobody has cargo lying about down here.
func gen_cargo():
	pass

func thing(nm: String, x: float, y: float, dy := 8.0, slot := RUST_SLOT):
	rise(nm, at_tile(x, y), dy, slot)
	if BULK.has(nm):
		var sz := _size(nm) * Vector2(0.86, float(BULK[nm]))
		covers.append(Rect2(at_tile(x, y) - sz * 0.5, sz))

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
	return "lockdown" if alarm else "mine"

## Which way the points of a line run, `s` along it: [place, direction].
static func along(pts: PackedVector2Array, s: float) -> Array:
	for i in range(pts.size() - 1):
		var l := pts[i].distance_to(pts[i + 1])
		var d := (pts[i + 1] - pts[i]) / maxf(l, 0.001)
		if s <= l or i == pts.size() - 2:
			return [pts[i] + d * s, d]
		s -= l
	return [pts[0], Vector2.RIGHT]

static func length_of(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(pts.size() - 1):
		l += pts[i].distance_to(pts[i + 1])
	return l

func line_of(l: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in l:
		out.append(at_tile(q[0] + 0.5, q[1] + 0.5))
	return out

## Stones and dust coming off the roof onto a spot; k 0..1 as they fall.
func draw_drop(p: Vector2, k: float):
	for i in range(14):
		var u := fposmod(i * 0.37 + k * (1.6 + 0.1 * i), 1.0)
		var q := p + Vector2(sin(i * 2.4) * 24.0, cos(i * 3.1) * 14.0)
		fx_node.draw_circle(up_at(q, 90.0 * (1.0 - u)), 1.0 + 1.2 * k, Color(0.62, 0.52, 0.42, 0.35 + 0.4 * k))
	for i in range(5):
		fx_node.draw_circle(up_at(p + Vector2(sin(i * 1.9 + k) * 20.0, cos(i * 2.7) * 10.0), 4.0 + 6.0 * i), 7.0 + 9.0 * k, Color(0.55, 0.47, 0.38, 0.09 + 0.1 * k))

## A bad roof: it trickles where you stand, then comes down there.
func step_roof(dt: float, bad: bool):
	for r in roof:
		r.t = float(r.t) + dt
		if float(r.t) >= ROOF_T and not r.hit:
			r.hit = true
			g.audio.play("keep_fall", Vector2.ZERO, -4.0)
			shake = maxf(shake, 0.4)
			if (player.p as Vector2).distance_to(r.p) < 30.0:
				hurt_player(ROOF_HURT, r.p, true)
	roof = roof.filter(func(r): return float(r.t) < ROOF_T + 4.0)
	if not bad:
		return
	roof_t -= dt
	if roof_t <= 0.0:
		roof_t = rng.randf_range(ROOF_GAP.x, ROOF_GAP.y)
		roof.append({"p": roof_spot(), "t": 0.0, "hit": false})
		g.audio.play("rock_creak", Vector2.ZERO, -2.0)

func roof_spot() -> Vector2:
	return (player.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 24.0)

func draw_roof(v):
	for r in roof:
		if float(r.t) >= ROOF_T and visible_at(r.p, 60.0):
			for k in range(3):
				v.put("vx_ter_ore_0", (r.p as Vector2) + Vector2.from_angle(k * 2.1 + r.p.x) * 13.0, float(k) * 1.7, 0.7, tint(RUST_SLOT), maxf(0.0, 60.0 - (float(r.t) - ROOF_T) * 700.0), r.p.y + k)

func draw_fx():
	super()
	for r in roof:
		if float(r.t) < ROOF_T + 0.4 and visible_at(r.p, 60.0):
			draw_drop(r.p, minf(1.0, float(r.t) / ROOF_T))

func draw_people(v):
	for f in crowd:
		if visible_at(f[1], 30.0):
			Folk3.draw(v, f[0], f[1], f[2], 0.0, f[1].y + 0.1, 0.0, false, Folk3.doing(f[0], f[3], t), f[4])
	for l in glow:
		if visible_at(l[0], 120.0):
			v.add_light(l[0], l[1], l[2], l[3], l[4])
