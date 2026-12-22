extends SceneTree
## Dev tool: the salvage laser at work in the running game (careers/salvage_beam.gd),
## with the ship turning as it does in play.
##   xvfb-run -a godot --path godot --fixed-fps 30 -s res://tools/wash_shot.gd -- outdir [auto|hand] [wreck|sat] [seconds] [every] [zoom] [hull]
## auto lets it sweep by itself, hand moves the pointer in rows over the hull.
## Saves a frame each `every` seconds and prints how the beam moved.

var game: Node
var out := "/tmp/wash"
var how := "auto"
var what := "wreck"
var secs := 20.0
var every := 4.0
var zoom := 2.0
var hull := "scrapjaw"
var frame := 0
var t := 0.0
var shots := 0
var jump := 0.0
var spin := 0.0
var lit := -1.0
var was = null
var hid := ""

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: how = a[1]
	if a.size() > 2: what = a[2]
	if a.size() > 3: secs = float(a[3])
	if a.size() > 4: every = float(a[4])
	if a.size() > 5: zoom = float(a[5])
	if a.size() > 6: hull = a[6]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(dt: float) -> bool:
	frame += 1
	var g = game
	var sv = g.salvage
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.data.HULLS[i].key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		for wi in range(g.db.home_planets):
			for h in sv.hulks(wi):
				if hid == "" and (str(h.id).begins_with("junk") == (what == "sat")):
					hid = str(h.id)
					g.travel(wi)
		var h: Dictionary = sv.hulk(hid)
		g.S.player = h.p + (Vector2(20, 135) if what == "wreck" else Vector2(20, 115))
		g.S.velocity = Vector2.ZERO
		g.S.facing = 0.0
		return false
	var h: Dictionary = sv.hulk(hid)
	g.zoom = zoom
	g.zoom_target = zoom
	g.S.fuel = 1e6
	g.S.flag_hp = g.combat.flag_max()
	t += dt
	if how == "auto" or h.is_empty():
		g.bot_fire = not h.is_empty()
	else:
		var p: Vector2 = h.p + Vector2(pingpong(t * 34.0, 90.0) - 45.0, 26.0 - fmod(floorf(t * 34.0 / 90.0) * 14.0, 56.0))
		root.warp_mouse(g.get_global_transform_with_canvas() * p)
		Input.action_press("fire_pointer")
	if sv.beam_on:
		if lit < 0.0:
			lit = t
		if was != null:
			jump = maxf(jump, (was[0] as Vector2).distance_to(sv.beam_to) / dt)
			spin = maxf(spin, absf(wrapf(sv.jet.ang - float(was[1]), -PI, PI)) / dt)
	was = [sv.beam_to, sv.jet.ang] if sv.beam_on else null
	if t >= shots * every:
		if shots > 0 and DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("%s/%s_%s_%02d.png" % [out, how, what, shots])
			print("pointer at %s, hulk at %s" % [g.get_local_mouse_position(), h.get("p")])
		print("%.1f s: on %s, biting %s, %d%% left, facing %.2f, beam %.2f" % [t, sv.beam_on, sv.jet.biting, 0 if h.is_empty() else ceili(sv.jet.left(h) * 100.0), g.S.facing, sv.jet.ang])
		shots += 1
	if t >= secs or (what == "wreck" and not h.is_empty() and sv.stripped(hid) and frame % 20 == 0) or (what == "sat" and h.is_empty() and frame % 20 == 0):
		print("lit after %.1f s, done at %.1f s, spot at most %.0f a second, beam %.2f rad/s" % [lit, t, jump, spin])
		quit()
		return true
	return false
