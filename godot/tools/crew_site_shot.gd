extends SceneTree
## One of your crew beside you on foot, at a dead station's breaker, before and
## after the power is on.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_site_shot.gd -- OUT.png <who> <seed> <dark|lit> [zoom]
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const CrowdTalk := preload("res://src/stations/crowd_talk.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
var game: Node
var frame := 0
var a := []
var room
var c := {}
var p := Vector2.ZERO
var talk

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 12:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var m: Dictionary = g.ground.make_offer(false)
		m.merge({"type": "clear", "foe": "bandit", "tier": 1, "seed": int(a[2]), "wi": int(g.S.current), "site": "The Time Office"}, true)
		for k in ["run", "named", "mtwist", "dil"]:
			m.erase(k)
		g.ground.st().active = m
		g.ground.board()
	if room == null and frame > 12 and g.scenes.mode == "derelict" and g.scenes.mode_node != null:
		room = g.scenes.mode_node
		for e in room.enemies:
			e.dead = true
		c = Gen.special(a[1])
	if frame == 160:
		if room.power.is_empty():
			print("no breaker in this one")
			quit()
			return false
		room.enemies.clear()
		if room.fauna != null:
			room.fauna.beasts.clear()
		FootZoom.level = 1.45
		FootZoom.shown = 1.45
		if a[3] == "lit":
			room.SitePower.restore(room, true)
		room.player.p = room.clear_spot(room.power.breaker + Vector2(-40, room.T * 2.6))
		p = room.clear_spot(room.power.breaker + Vector2(4, room.T * 1.9))
		room.aim = (p - room.player.p).normalized()
		var was: Callable = room.vox.draw_fn
		room.vox.draw_fn = func(v):
			was.call(v)
			Look.draw(v, c, p, -PI * 0.5, room.deck_z, p.y + 0.1, {"work": true, "t": 1.0, "gear": true})
			v.add_light(p + Vector2(0, 6), 26.0, 90.0, Color(1.0, 0.86, 0.6), 0.9)
		talk = CrowdTalk.new(g, 0, func(q): return room.world.position + (q - Vector2(0, (room.deck_z + 30.0) * room.vox.view_tan)) * room.world.scale)
		room.add_child(talk)
	if frame > 160:
		g.goals.toasts.clear()
		g.ui.notes.visible = false
		root.warp_mouse(room.world.position + p * room.world.scale)
		talk.cur = {"who": {"p": p}, "line": "Nineteen years, and nobody switched it off. They just went home." if a[3] == "dark" else "There. Every light in the Works. Somebody should be told their shift is over.", "t": 1.0, "len": 9.0, "tone": "any", "back": "", "mate": null}
		talk.tag = str(c.name)
		talk.queue_redraw()
	if frame >= 230:
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
