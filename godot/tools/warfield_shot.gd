extends SceneTree
## Dev tool: a look at the planned war battlefields: a real fleet battle posed
## round the giants of art/voxel/pipeline/titans.py. Nothing here is gameplay.
##   godot --path godot -s res://tools/warfield_shot.gd -- out.png [wide|beast|trench|hulk|fort] [hud]
## Run under xvfb-run.

const M_TEAL := 63
const M_RED := 57
const FIRE := [31, 30, 30, 49, 49, 101, 101]     # molten, furnace, ember, soot: a fire's cubes from its heart up

## Centre and angle of each giant, from the middle of the field.
const PLACE := {
	"vx_titan_vharr": [Vector2(-420, -560), 0.06],
	"vx_titan_concord": [Vector2(480, 620), PI + 0.05],
	"vx_warfort": [Vector2(1720, -420), 0.0],
	"vx_warhulk": [Vector2(-1350, 640), -0.5],
}
const VIEW := {
	"wide": [Vector2(140, 30), 0.36],
	"beast": [Vector2(-330, -470), 0.8],
	"trench": [Vector2(250, 640), 1.0],
	"hulk": [Vector2(-1130, 560), 0.8],
	"fort": [Vector2(1480, -230), 0.66],
}

var game: Node
var frame := 0
var args: PackedStringArray
var e: Dictionary = {}
var how := "wide"
var spots := {}
var rng := RandomNumberGenerator.new()
var t0 := 0.0

func _initialize():
	args = OS.get_cmdline_user_args()
	if args.size() > 1:
		how = args[1]
	rng.seed = 12
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func stage():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.S.fuel = 1e6
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = 125.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 130.0, "from": si, "t": 0.0}
	e = g.gevents.open(si)
	g.gevents.join(int(e.id), "concord")
	var old: Callable = g.vworld.layer.draw_fn
	g.vworld.layer.draw_fn = func(v):
		old.call(v)
		giants(v)

func at(nm: String) -> Vector2:
	return e.p + PLACE[nm][0]

## A point on a giant: x along its length, y across, in world units.
func on(nm: String, x: float, y: float) -> Vector2:
	return at(nm) + Vector2(x, y).rotated(PLACE[nm][1])

func giants(v):
	var g = game
	for nm in PLACE:
		var k := 0
		while v.has_sprite("%s_%d" % [nm, k]):
			var s: Dictionary = v.sprite("%s_%d" % [nm, k])
			var off := (k - (float(s.pieces) - 1.0) / 2.0) * (float(s.w) - 2.0) * 1.5 * float(s.fine)
			v.put("%s_%d" % [nm, k], on(nm, off, 0.0), PLACE[nm][1], 1.0, Color(0, 0, 0, 1), 0.0, -1e6 + at(nm).y)
			k += 1
	rng.seed = 40
	# heavy batteries trade fire: trains of glowing slabs
	for i in range(26):
		var ours := i % 2 == 0
		var a := on("vx_titan_concord" if ours else "vx_titan_vharr", rng.randf_range(-560, 300), rng.randf_range(20, 80) if ours else rng.randf_range(30, 90))
		var b := on("vx_titan_vharr" if ours else "vx_titan_concord", rng.randf_range(-520, 420), rng.randf_range(-60, 60))
		var f := fposmod(rng.randf() + float(g.time) * 0.5, 1.0)
		var dir := (b - a).normalized()
		var m := M_TEAL if ours else M_RED
		for q in range(18):
			var p := a.lerp(b, f) - dir * q * 4.0
			v.put_tex(g.vworld.cube(m, 3), p, dir.angle(), 1.4 - q * 0.05, Color(0, 0, 0, 1), 4.0, 90.0, 5e5)
		g.vworld._defer_fx("halo", [a.lerp(b, f) - dir * 24.0 - Vector2(0, 90.0 * v.view_tan), 46.0, Color("#3cf0e0") if ours else Color("#ff2a3a"), 0.4])
		if f > 0.86:
			fire(v, b, 26.0, i)
	# fires burning on the hulls
	for x in [[-330, 40], [-60, -50], [210, 34], [390, 10]]:
		fire(v, on("vx_titan_vharr", x[0], x[1]), 34.0, int(x[0]))
	for x in [[-420, 60], [120, -44], [330, 30]]:
		fire(v, on("vx_titan_concord", x[0], x[1]), 30.0, int(x[0]))
	for x in [[-150, 30], [-40, -60], [120, 40]]:
		fire(v, on("vx_warhulk", x[0], x[1]), 40.0, int(x[0]))
	# loose plating round the hulk and between the lines
	for i in range(46):
		var p := at("vx_warhulk") + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260, 620)
		if i < 12:
			v.put("vx_wreck_%s" % ["large", "medium", "small"][i % 3], p, rng.randf() * TAU, rng.randf_range(0.9, 1.8))
		else:
			v.put_tex(g.vworld.cube([2, 5, 6, 104][i % 4], rng.randi_range(2, 6)), p, rng.randf() * TAU, 1.6, Color(0, 0, 0, 1), 7.0, rng.randf_range(0, 60))

## A voxel fire: hot cubes at the heart, embers and black smoke drifting off it.
func fire(v, p: Vector2, r: float, seed_: int):
	var q := RandomNumberGenerator.new()
	q.seed = seed_ * 77 + 5
	for i in range(150):
		var f := fposmod(q.randf() + float(game.time) * 0.35, 1.0)
		var m: int = FIRE[clampi(int((f + q.randf_range(-0.12, 0.12)) * FIRE.size()), 0, FIRE.size() - 1)]
		var d := Vector2.from_angle(q.randf() * TAU) * r * sqrt(q.randf()) * (0.4 + f * 0.75) + Vector2(1.5, -0.4) * f * f * r
		v.put_tex(game.vworld.cube(m, q.randi_range(1, 3)), p + d, q.randf() * TAU, 1.5 * (1.3 - f * 0.6), Color(0, 0, 0, 1), 4.0, 45.0 + f * r * 2.2, 4e5 + f)
	v.add_light(p, 60.0, r * 5.0, Color("#ff9a4a"), 1.5)
	var up: Vector2 = p - Vector2(0, 60.0 * v.view_tan)
	game.vworld._defer_fx("halo", [up, r * 2.6, Color("#ff7a2a"), 0.35])
	game.vworld._defer_fx("halo", [up, r * 1.1, Color("#ffd08a"), 0.5])

## Hold every ship where the picture wants it.
func pose():
	var g = game
	for s in g.battle.ships(e):
		if not spots.has(int(s.id)):
			var mine := str(s.ev_side) == "concord"
			var row := int(s.row)
			var q := Vector2.ZERO
			if s.get("cmdr", false):
				q = Vector2(1180, 260) if mine else Vector2(-1330, -160)
			elif row == 2:
				q = Vector2(rng.randf_range(900, 1500), rng.randf_range(-250, 900)) if mine else Vector2(rng.randf_range(-1700, -950), rng.randf_range(-800, 100))
			elif row == 1:
				q = Vector2(rng.randf_range(150, 1100), rng.randf_range(-250, 330)) if mine else Vector2(rng.randf_range(-1150, -100), rng.randf_range(-300, 330))
			else:
				q = Vector2(rng.randf_range(-900, 1100), rng.randf_range(-420, 460)) + Vector2(150 if mine else -150, 0)
			if row == 0 and int(s.id) % 3 == 0 and how != "wide":
				q = VIEW[how][0] + Vector2(rng.randf_range(-620, 620), rng.randf_range(-330, 330))
			spots[int(s.id)] = [q, (PI if mine else 0.0) + rng.randf_range(-0.7, 0.7) * (1.6 if row == 0 else 0.5)]
		s.p = e.p + spots[int(s.id)][0]
		s.a = spots[int(s.id)][1]
		s.hp = maxf(float(s.hp), g.combat.hp_cap(s) * 0.7)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		stage()
		t0 = float(g.time)
	pose()
	g.S.player = e.p + VIEW[how][0]
	g.S.velocity = Vector2.ZERO
	g.S.facing = {"trench": PI + 0.05, "beast": 0.06}.get(how, -2.6)
	g.zoom = VIEW[how][1]
	g.zoom_target = g.zoom
	g.S.flag_hp = g.combat.flag_max()
	if g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	if args.size() < 3:
		hide_ui(root)
	if float(g.time) - t0 > 1.4:
		root.get_texture().get_image().save_png(args[0])
		quit()
	return false

func hide_ui(n: Node):
	for c in n.get_children():
		if c is CanvasLayer and c.layer <= 0:
			continue
		if c is CanvasLayer:
			c.visible = false
		elif not c is SubViewport:
			hide_ui(c)
