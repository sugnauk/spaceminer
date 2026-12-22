extends SceneTree
## Dev tool: an on-foot gunfight moment by moment. Boards a site, puts you
## in a room with a crew that shoots back, holds the trigger, and saves a
## strip of frames zoomed in on the fight. Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/fight_film.gd -- out.png <gun> [crew: guard, bandit, rust, husk] [zoom] [frames, e.g. 2,6,12,20] [reload]
## reload: puts a fresh magazine in instead of firing. calm: they don't
## shoot back. An out ending in / is a folder that gets every frame of a span
## (frames "0-80", every other one) as pictures, for a clip.

var game: Node
var frame := 0
var out := "/tmp/film.png"
var gun := "rifle"
var crew := "guard"
var zoom := 2.4
var times: Array = [2, 7, 14, 26, 40, 58]
var strip: Array = []
var reload := false
var calm := false
var room
var stand: Array = []            # they hold their ground, so the frames compare

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		gun = a[1]
	if a.size() > 2:
		crew = a[2]
	if a.size() > 3:
		zoom = float(a[3])
	reload = a.size() > 5 and "reload" in a[5]
	calm = a.size() > 5 and "calm" in a[5]
	if a.size() > 4 and "-" in a[4]:
		times = range(int(a[4].get_slice("-", 0)), int(a[4].get_slice("-", 1)), 2)
	elif a.size() > 4:
		times = Array(a[4].split(",")).map(func(x): return int(x))
	root.size = Vector2i(960, 600)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = false
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": gun, "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var m: Dictionary = g.ground.make_offer(false)
	m.type = "vault"
	m.foe = crew
	m.tier = 2
	m.seed = 4242
	m.wi = int(g.S.current)
	g.ground.st().active = m
	g.ground.board()

func setup():
	room = game.scenes.mode_node
	var r: Rect2 = Rect2(room.rooms[int(room.enemies[0].room)])
	var mid: Vector2 = r.get_center() * room.T
	room.player.p = room.clear_spot(mid + Vector2(-70, 26))
	room.player.hp = 9000.0
	var k := 0
	for e in room.enemies:
		if k >= 3 or str(e.role) in ["drone", "turret"]:
			e.p = Vector2(-900, -900)
			continue
		e.p = room.clear_spot(room.player.p + [Vector2(92, -34), Vector2(120, 6), Vector2(84, 46)][k])
		e.state = "fight"
		e.cool = 0.12 * k
		e.hp = float(e.max_hp) * [0.35, 1.0, 0.6][k]
		e.to = e.p
		e.flank = 9.0
		k += 1
	room.cam = room.player.p + Vector2(40, -20)
	stand = room.enemies.map(func(e): return e.p)

func _process(_dt: float) -> bool:
	frame += 1
	# only the moments kept are drawn: software rendering is the slow part
	var f := frame - 262
	RenderingServer.render_loop_enabled = times.has(f)
	if frame == 40:
		board()
	if frame < 260:
		return false
	if frame == 260:
		setup()
	var tg: Vector2 = room.player.p + Vector2(100, 0)
	for i in range(stand.size()):
		room.enemies[i].p = stand[i]
		if calm:
			room.enemies[i].cool = 9.0
	for e in room.enemies:
		if not e.dead and e.p.x > 0:
			tg = e.p
			break
	root.warp_mouse(room.world.position + tg * room.world.scale)
	room.aim = (tg - room.player.p).normalized()
	game.controls.device = "pad"      # the mouse has no say in where you aim
	room.player.face = room.aim.angle()
	if reload and f >= 0:
		if f == 0:
			room.player.ammo = 0
			room.player.reload = float(room.stats().reload)
	elif f >= 0:
		room.player.ammo = maxi(int(room.player.ammo), 2)
		room.fire()
	if times.has(f - 1):
		var im := root.get_texture().get_image()
		var c := Vector2i(root.size) / 2
		var w := Vector2i(int(960 / zoom), int(600 / zoom))
		strip.append(im.get_region(Rect2i(c - w / 2 + Vector2i(40, 0), w)))
		if out.ends_with("/"):
			strip[-1].save_jpg(out + "%03d.jpg" % (strip.size() - 1), 0.95)
	if strip.size() == times.size():
		var w: int = strip[0].get_width()
		var h: int = strip[0].get_height()
		var cols := mini(3, strip.size())
		var sheet := Image.create(w * cols, h * int(ceil(float(strip.size()) / cols)), false, strip[0].get_format())
		for i in range(strip.size()):
			sheet.blit_rect(strip[i], Rect2i(0, 0, w, h), Vector2i(w * (i % cols), h * (i / cols)))
		if not out.ends_with("/"):
			sheet.save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
