extends SceneTree
## Dev tool: your ship rolling over, and the same moment of a fight from other
## camera angles. Run under xvfb-run:
##   godot --fixed-fps 60 --path godot -s res://tools/roll_shot.gd -- out_dir hulls [face] [zoom] [pitches] [lead] [x:y]
## hulls: comma list; each gets out_dir/<hull>_<n>.png at STEPS of its roll.
## face: the nose, degrees (0 right, -90 up). pitches: comma list of camera
## angles in degrees from straight down; when given, one picture of a fight at
## each instead (out_dir/pitch_<n>.png). lead: how far ahead of the ship the
## camera looks, screen heights. x:y: where,
## from the system's station.

const STEPS := [0.0, 0.2, 0.35, 0.5, 0.65, 0.8]
const SETTLE := 14

var game: Node
var frame := 0
var out := "/tmp/roll"
var hulls: Array = ["talon"]
var face := -25.0
var zoom := 1.6
var pitches: Array = []
var lead := 0.0
var AT := Vector2(-2600, 2200)
var near := Vector2.INF
var h := 0
var n := 0
var wait := 0
var ready_at := -1

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: hulls = Array(a[1].split(","))
	if a.size() > 2: face = float(a[2])
	if a.size() > 3: zoom = float(a[3])
	if a.size() > 4 and a[4] != "-": pitches = Array(a[4].split(","))
	if a.size() > 5: lead = float(a[5])
	if a.size() > 6: near = Vector2(float(a[6].get_slice(":", 0)), float(a[6].get_slice(":", 1)))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _put(g):
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == str(hulls[h]):
			g.S.hull_id = i
	g.rebuild_all()
	g.S.player = AT
	g.S.velocity = Vector2.ZERO
	g.S.facing = deg_to_rad(face)
	g.camera.position = AT

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	# only the pictures are drawn (run with --fixed-fps 60)
	RenderingServer.render_loop_enabled = wait >= SETTLE - 5
	if frame == 30:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		if near != Vector2.INF:
			AT = g.exchange.bodies(int(g.S.current))[0][0] + near
		_put(g)
		if not pitches.is_empty():
			var ahead := Vector2.from_angle(g.S.facing)
			var side := ahead.orthogonal()
			var list := [["fighter", 330.0, 60.0], ["interceptor", 420.0, -190.0], ["gunship", 560.0, 120.0], ["corvette", 700.0, -60.0]]
			for q in list:
				var s: Dictionary = g.combat.spawn(int(g.S.current), "vharr", q[0], AT + ahead * q[1] + side * q[2])
				s.aggro = true
				s.a = (-ahead).angle() + q[2] * 0.002
		ready_at = frame
	if ready_at < 0:
		return false
	g.S.fuel = 1e6
	g.S.flag_hp = g.combat.flag_max()
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	g.zoom = zoom
	g.zoom_target = zoom
	if frame < ready_at + (40 if pitches.is_empty() else 6):
		g.S.player = AT
		g.S.facing = deg_to_rad(face)
		return false
	if not g.paused and not pitches.is_empty():
		_stage(g)
	g.paused = true
	if pitches.is_empty():
		# held still at one point of the roll
		var k: Dictionary = g.sroll.row()
		g.sroll.kind = k
		g.sroll.side = 1.0
		g.sroll.t0 = float(g.time) - float(k.secs) * float(STEPS[n])
	else:
		g.dev_angle = float(pitches[n])
		g.scale = Vector2(1.0, g.tilt_sy())
		g.camera.position = g.S.player + Vector2.from_angle(deg_to_rad(face)) * lead * 900.0 / zoom / (g.tilt_sy() if absf(face + 90.0) < 45.0 else 1.0)
	wait += 1
	if wait < SETTLE:
		return false
	wait = 0
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out, "pitch_" + str(pitches[n]) if not pitches.is_empty() else "%s_%d" % [hulls[h], n]])
	n += 1
	if n < (STEPS.size() if pitches.is_empty() else pitches.size()):
		return false
	n = 0
	h += 1
	if h >= hulls.size() or not pitches.is_empty():
		quit()
		return true
	_put(g)
	return false

## A moment of a fight, with nothing of the screen in front of it.
func _stage(g):
	g.S.velocity = Vector2.from_angle(deg_to_rad(face)) * 150.0
	g.ship.thrust_vis = 1.2
	for i in range(8):
		var d := Vector2.from_angle(deg_to_rad(face))
		g.dogfight.spawn(AT + d * (70.0 + 34.0 * (i / 2)) + d.orthogonal() * (12.0 if i % 2 == 0 else -12.0), d * 700.0, 1.0, 0.0, 0, "you")
	for c in g.get_children():
		if c is CanvasLayer and not c in [g.scenes, g.exchange, g.bg.get_parent()]:
			c.visible = false
