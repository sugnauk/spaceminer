extends SceneTree
## Dev tool: the vault (onfoot/vault.gd) and cover (onfoot/tuck.gd) on a
## contract site, a strip of moments cut out round you.
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/vault_shot.gd -- out.png vault|tuck|wall|room [job type] [seed] [dx dy] [armour set] [n]
## job type picks the kind of site (site_shot.gd). dx dy: which way you go over
## it. n: which of the site's low things. room: the whole view, standing by it.

const AT := [0.0, 0.14, 0.32, 0.5, 0.68, 0.84, 0.97, 1.1]
const HOLD := [0.0, 0.1, 0.5, 0.75, 0.85, 1.2, 1.55, 1.9]

var game: Node
var frame := 0
var a: PackedStringArray
var room
var way := Vector2.RIGHT
var strip: Array = []
var t0 := -1.0
var was := {}

func _arg(i: int, or_else: String) -> String:
	return a[i] if a.size() > i else or_else

func _initialize():
	a = OS.get_cmdline_user_args()
	way = Vector2(float(_arg(4, "1")), float(_arg(5, "0"))).normalized()
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = _arg(6, "marine")
	for k in [g.devmode.KEY, g.devmode.GOD]:
		was[k] = g.settings.get(k, false)
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	var m: Dictionary = g.ground.make_offer(false)
	for k in ["run", "named", "mtwist"]:
		m.erase(k)
	m.merge({"type": _arg(2, "vault"), "foe": "guard", "tier": 3, "seed": int(_arg(3, "4242")), "wi": int(g.S.current)}, true)
	g.ground.st().active = m
	g.ground.board()

## The settings file is the player's own, and the tests read it: god mode goes back.
func _quit():
	game.settings.merge(was, true)
	game.saver.save_settings()
	OS.kill(OS.get_process_id())

func _place():
	for e in room.enemies:
		e.stagger = 999.0
		e.p = room.exit_p
	var lows: Array = room.props.filter(func(q): return str(q[0]).begins_with("vx_int_low_"))
	var skip := int(_arg(7, "0"))
	for q in lows:
		var o: Dictionary = room.vaults.ahead((q[1] as Vector2) - way * 44.0, way, 40.0)
		if o.is_empty() or room.blocked((q[1] as Vector2) - way * 60.0, 7.0):
			continue
		if skip > 0:
			skip -= 1
			continue
		room.player.p = (q[1] as Vector2) - way * (60.0 if a[1] != "room" else 30.0)
		room.aim = way
		room.player.face = way.angle()
		return
	print("nothing to vault that way")

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = false
	if frame == 40:
		_board()
	if frame < 140:
		return false
	if room == null:
		room = game.scenes.mode_node
		_place()
	if frame < 200:
		return false
	if a[1] == "room":
		_shoot()
		strip[0].save_png(a[0])
		_quit()
		return true
	if t0 < 0.0:
		if a[1] == "vault":
			var v = room.vaults
			var o: Dictionary = v.ahead(room.player.p, way, 60.0)
			room.player.p += way * maxf(0.0, float(o.near) - 5.0)
			v._start(v.ahead(room.player.p, way, 60.0), way, true)
			t0 = room.t
		else:
			room.player.since_hit = 0.0
			room.rolls.begin(way)
			t0 = room.t
	root.warp_mouse(room.world.position + room.player.p * room.world.scale + way * 260.0)
	var u: float = (room.t - t0) / float(room.vaults.dur) if a[1] == "vault" else room.t - t0
	if a[1] != "vault":
		var up: bool = u > 0.6 and u < 1.4
		if up:
			Input.action_press("ads")
		else:
			Input.action_release("ads")
		if up or u > 1.4:
			room.player.last_shot = -99.0
	var at: Array = AT if a[1] == "vault" else HOLD
	if strip.size() < at.size() and u >= float(at[strip.size()]):
		_shoot()
	if strip.size() == at.size():
		var sheet := Image.create(480 * 4, 440 * 2, false, strip[0].get_format())
		for i in range(strip.size()):
			var im: Image = strip[i]
			var centre: Vector2 = centres[i]
			im = im.get_region(Rect2i(clampi(int(centre.x) - 120, 0, 1040), clampi(int(centre.y) - 110, 0, 580), 240, 220))
			im.resize(480, 440, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(im, Rect2i(0, 0, 480, 440), Vector2i(480 * (i % 4), 440 * (i / 4)))
		sheet.save_png(a[0])
		print("vaults ", room.vaults.count, " tucked ", room.tuck.on, " low ", room.tuck.low)
		_quit()
		return true
	return false

var centres: Array = []                        # cut round you in each
func _shoot():
	RenderingServer.render_loop_enabled = true
	RenderingServer.force_draw(false)
	strip.append(root.get_texture().get_image())
	centres.append(room.world.position + (room.player.p - Vector2(0, 12)) * room.world.scale)
