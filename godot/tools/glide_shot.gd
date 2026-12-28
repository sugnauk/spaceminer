extends SceneTree
## The gun up in a real site, as stills: walking with it, and shooting from the
## hip against down the sights. Run under xvfb-run with --fixed-fps 60:
##   godot --path godot --fixed-fps 60 -s res://tools/glide_shot.gd -- out.png walk|hip|aimed|raise|load [armour set] [gun] [way to go from your aim, degrees] [zoom] [aim, degrees] [warbase|planet: where, else a derelict]

class Hands extends RefCounted:      # stands in for the player (derelict.gd `bot`)
	var ads := false
	var sprint := false
	var aim_dir := Vector2.RIGHT
	var move_dir := Vector2.ZERO
	var nade_to := Vector2.ZERO

var game: Node
var frame := 0
var a: PackedStringArray
var what := "walk"
var room
var me := Hands.new()
var strip: Array = []
var from := Vector2.ZERO
var held := 0

func _arg(i: int, d: String) -> String:
	return a[i] if a.size() > i else d

func _initialize():
	a = OS.get_cmdline_user_args()
	what = a[1]
	root.size = Vector2i(1280, 800)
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
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = _arg(2, "marine")
	g.personal.look()["pack"] = ""
	g.personal.st().guns = [{"key": _arg(3, "rifle"), "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	if _arg(7, "") == "planet":
		var o := {}
		for i in range(mini(60, g.db.planets.size()) * 30):
			g.S.current = i / 30
			o = g.ground.surface_offer()
			if str(o.get("type", "")) == "clear":
				break
		o.foe = "bandit"
		o.tier = 1
		g.S.current = int(o.wi)
		g.ground.st().active = o
		g.sites.enter(str(o.site_key), 0, {})
		return
	if _arg(7, "") == "warbase":
		var o := {"id": 77, "kind": "warbase", "mother": "base:rust", "mname": "", "cname": "War base raid", "text": "", "tier": 1, "planet": int(g.mothers.by_id("base:rust").wi), "faction": "concord", "foe": "rust"}
		g.ground.st().active = g.wjobs.contract(o, "raid", ["a", "b", "c"])
		g.S.current = int(o.planet)
		print("aboard ", g.ground.board())
		return
	var m: Dictionary = g.ground.make_offer(false)
	m.type = "clear"
	m.foe = "bandit"
	m.tier = 1
	m.seed = 4242
	m.wi = int(g.S.current)
	g.ground.st().active = m
	g.ground.board()

func _process(_dt: float) -> bool:
	frame += 1
	# only the moments kept are drawn: software rendering is the slow part
	RenderingServer.render_loop_enabled = false
	if frame == 40:
		board()
	if frame == 260 and held < 3000 and (game.scenes.busy() or (game.sites.scene() if _arg(7, "") == "planet" else game.scenes.mode_node) == null):
		held += 1                 # still loading
		frame = 259
	if frame < 260:
		return false
	if frame == 260:
		room = game.scenes.mode_node if _arg(7, "") != "planet" else game.sites.scene()
		if room == null or not "acts" in room:
			print("no on-foot scene")
			OS.kill(OS.get_process_id())
			return true
		for e in room.enemies:
			e.p = Vector2(-900, -900)
			e.state = "patrol"
		room.bot = me
		if what == "walk":
			room.player.p += Vector2(0, -60)
		from = room.player.p
	room.FootZoom.level = 1.6
	var walk := what == "walk"
	me.aim_dir = Vector2.RIGHT.rotated(deg_to_rad(float(_arg(6, "20"))))
	me.ads = not what in ["hip", "load"] and (what != "raise" or frame >= 331)
	if what in ["raise", "load"]:
		room.player.last_shot = room.t                 # you have just fired: the gun is up
	me.move_dir = me.aim_dir.rotated(deg_to_rad(float(_arg(4, "0")))) if walk else Vector2.ZERO
	if walk and room.player.p.distance_to(from) > 70.0:
		room.player.p = from
	var win: Transform2D = root.get_final_transform()
	if not walk:
		var at: Vector2 = room.world.position + (room.player.p + me.aim_dir * (52.0 if what in ["raise", "load"] else 75.0) - Vector2(0, 21.0 * room.vox.view_tan)) * room.world.scale
		for sh in room.enemies:
			sh.p = Vector2(-900, -900)
		root.warp_mouse(win * at)
		if what != "load":
			room.player.ammo = 30
		elif frame == 330:
			room.player.ammo = 3
			room.reload()
		if frame > 290 and not what in ["raise", "load"]:
			room.fire()
	var shots := 6 if walk else (5 if what == "raise" else (10 if what == "load" else 1))
	if frame >= 330 and (frame - 330) % (3 if what == "raise" else (int(room.stats().reload * 6.0) if what == "load" else 7)) == 0 and strip.size() < shots:
		RenderingServer.render_loop_enabled = true
		room.hud.visible = not walk
		if room.get("suit") != null and room.suit is CanvasItem:
			room.suit.visible = false
		RenderingServer.force_draw(false)
		var im := root.get_texture().get_image()
		var zoom := float(_arg(5, "5" if walk else ("2.2" if what == "raise" else ("5" if what == "load" else "1.6"))))
		var w := int(1280 / zoom)
		var h := int((1000 if walk else 800) / zoom)
		var c: Vector2 = room.world.position + (room.player.p - Vector2(0, 14)) * room.world.scale
		c = win * c
		if not walk and what != "load":
			c += me.aim_dir * w * 0.26
		im = im.get_region(Rect2i(clampi(int(c.x) - w / 2, 0, 1280 - w), clampi(int(c.y) - h / 2, 0, 800 - h), w, h))
		im.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
		im.adjust_bcs(1.7, 1.0, 1.0)      # sites are dark: brighter, for looking at only
		strip.append(im)
	if strip.size() < shots:
		return false
	var w: int = strip[0].get_width()
	var sheet := Image.create(w * strip.size(), strip[0].get_height(), false, strip[0].get_format())
	for i in range(strip.size()):
		sheet.blit_rect(strip[i], Rect2i(Vector2i.ZERO, strip[i].get_size()), Vector2i(w * i, 0))
	sheet.save_png(a[0])
	OS.kill(OS.get_process_id())
	return true
