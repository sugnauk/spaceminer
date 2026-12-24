extends SceneTree
## Dev tool: the skies of space (src/galaxy/background.gd) as flown under.
##   godot --path godot -s res://tools/sky_shot.gd -- <out dir> [system,system ...] [--at=x,y] [--zoom=z] [--do=eclipse|flare|storm|war] [--wait=s] [--ui] [--time]
## Systems by key (src/galaxy/skies.gd; default all). --at: where you are,
## from the middle of the belt (or --at=pole: over the planet's pole; --at=rocks: a big
## rock just off the star); the planet is only drawn if you give it. --burn:
## engines on. --air=off|light: Atmosphere set to that. --do sets something off, --wait lets that many seconds go by
## first (the sky's own clock, not real time). --time prints a frame's cost.
## Run under xvfb-run.

var game: Node
var out := "/tmp/sky"
var keys: Array = []
var at := Vector2(0, -15000)
var zoom := 1.0
var world := false
var pole := false
var rocks := false
var burn := false
var air := "full"
var todo := ""
var skip := 6.0
var ui := false
var timed := false
var i := -1
var step := 0
var frame := 0
var clock := 0

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			world = true
			pole = a.ends_with("pole")
			rocks = a.ends_with("rocks")
			world = not rocks
			at = Vector2(float(a.get_slice("=", 1).get_slice(",", 0)), float(a.get_slice(",", 1)))
		elif a.begins_with("--zoom="):
			zoom = float(a.get_slice("=", 1))
		elif a.begins_with("--do="):
			todo = a.get_slice("=", 1)
		elif a.begins_with("--wait="):
			skip = float(a.get_slice("=", 1))
		elif a == "--burn":
			burn = true
		elif a.begins_with("--air="):
			air = a.get_slice("=", 1)
		elif a == "--ui":
			ui = true
		elif a == "--time":
			timed = true
		elif a.begins_with("/"):
			out = a
		else:
			keys = Array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 20:
		return false
	if frame == 20:
		g.ui.front.visible = false
		g.ui.front.mode = ""
		g.ui.menu = false
		g.ui.visible = ui
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings["air"] = air
		if keys.is_empty():
			keys = g.bg.Skies.SKIES.keys()
	if i < 0 or step > 24:
		i += 1
		step = 0
		if i >= keys.size():
			quit()
			return true
		var si: int = g.db.system_by_key(str(keys[i]))
		g.explore.chart(si)
		g.travel(int(g.universe.station_planet(si)))
		g.bg.set_planet(int(g.S.current))
	step += 1
	g.entrances.stop()
	g.rewards.visible = false
	g.planet_view.visible = world
	if g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	g.S.player = Vector2(g.rocks.ring(int(g.S.current)).c) + at
	if pole:
		var up: Vector3 = Vector3(0, 0, 1) * (g.planet_view.hd.material.get_shader_parameter("pose") as Basis)
		var tl: float = g.planet_view.look_tilt()
		g.S.player = Vector2(g.rocks.ring(int(g.S.current)).c) + Vector2(up.x, (up.y * cos(tl) - up.z * sin(tl)) / g.tilt_sy()) * g.planet_view.radius / 0.85
	if rocks and not g.world().rocks.is_empty():
		var best: Dictionary = {}
		for r in g.world().rocks:
			if best.is_empty() or float(r.size) > float(best.size):
				best = r
		var vs := root.get_visible_rect().size
		g.S.player = Vector2(best.p) + Vector2(vs.x * 0.3 - float(best.size) * 0.55, vs.y * 0.26 - float(best.size) * 1.0) / zoom
	g.S.velocity = Vector2.from_angle(g.S.facing) * g.ship.st.top if burn else Vector2.ZERO
	g.zoom_target = zoom
	g.zoom = zoom
	g.camera.position = g.S.player
	if step == 6:
		if todo == "war":                    # two fleets over the horizon, war or not
			g.bg.life.war = {"p": Vector2(0.55, 0.25), "a": g.bg.life.SIDES.concord, "b": g.bg.life.SIDES.vharr}
			g.bg.life.war_t = 1e9
		elif todo == "storm":
			g.bg.weather.next_bolt = maxf(0.0, skip - 0.15)
		elif todo != "":
			g.bg.weather.start(todo)
		for k in range(int(skip * 10.0)):
			g.bg.weather.step(0.1)
			g.bg.life.step(0.1, root.get_visible_rect().size)
			g.bg.neb_t += 0.1
	if step == 12:
		clock = Time.get_ticks_usec()
	if step == 22:
		if timed:
			print("%s %.1f ms" % [keys[i], (Time.get_ticks_usec() - clock) / 10000.0])
		root.get_texture().get_image().save_png(out.path_join("%s%s.png" % [keys[i], "_" + todo if todo != "" else ""]))
	return false
