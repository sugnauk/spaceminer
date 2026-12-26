extends SceneTree
## Dev tool: the flight camera's moments (src/core/cameras.gd), a picture each.
## Run under xvfb-run:
##   godot --fixed-fps 60 --path godot -s res://tools/cam_shot.gd -- out_dir moment,moment... [moves|low|still] [hull] [zoom]
## moment: open (nothing near), dock (coming up to the station), cruise, won
## (the last foe just down), turn (hard over). With still each shows the view as
## it would be without the camera moving.

const SETTLE := 4.5             # s given to each

var g: Node
var frame := 0
var out := "/tmp/cam"
var jobs: Array = ["dock"]
var how := "moves"
var hull := "talon"
var zoom := 0.85
var t0 := -1.0
var at := Vector2.ZERO
var face := 0.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: jobs = Array(a[1].split(","))
	if a.size() > 2: how = a[2]
	if a.size() > 3: hull = a[3]
	if a.size() > 4: zoom = float(a[4])
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	var left: float = SETTLE - (g.time - t0) if t0 >= 0.0 else 9.0
	# only the pictures are drawn (needs --fixed-fps 60)
	RenderingServer.render_loop_enabled = left < 0.15
	if frame == 30:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.settings.space_cam = how
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		_begin()
	if t0 < 0.0:
		return false
	g.S.fuel = 1e6
	g.S.flag_hp = g.combat.flag_max()
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	g.zoom = zoom
	g.zoom_target = zoom
	g.S.player = at
	g.S.velocity = Vector2.ZERO
	g.S.facing = face
	g.camera.position = at
	match str(jobs[0]):
		"cruise":
			g.ship.cruise_k = 1.0
		"won":
			g.cams.won = 1.0
		"turn":
			g.ship.cruise_k = 1.0
			g.ship.turn_vis = 1.0
	if left <= 0.0:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, jobs[0], how])
		jobs.pop_front()
		if jobs.is_empty():
			OS.kill(OS.get_process_id())
			return true
		_begin()
	return false

func _begin():
	t0 = g.time
	var hub: Vector2 = g.exchange.spots(int(g.S.current))[0]
	at = hub + (Vector2(-120, 760) if str(jobs[0]) == "dock" else Vector2(-2600, 2200))
	face = -1.35 if str(jobs[0]) == "dock" else -0.45
