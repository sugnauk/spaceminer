extends SceneTree
## Dev tool: the stories' people as you meet them on a screen.
##   godot --path godot -s res://tools/cast_shot.gd -- out_dir view [view ...]
## views: radio:<name>[:foe] (a line over the radio), people (Home > People),
## deck:<floor>:<key> (aboard the Concord mothership the night before the last
## battle, beside brandt, ilu, haldane, solune or holt; deck:1:vharr is Sketh's own bridge).
## Run under xvfb-run.
var game: Node
var out := ""
var views: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	_run.call_deferred()

func _run():
	for i in range(50):
		await process_frame
	for i in range(views.size()):
		var w := str(views[i]).split(":")
		var frames := 14
		if w[0] == "radio":
			game.comms.say(w[1], "Open channel" if w.size() > 2 else "Kepler Reach", "I know your ship, pilot. I know what you have in the hold, too.", Color("#ff6b5a") if w.size() > 2 else Color("#ffce69"), w.size() > 2, true)
		elif w[0] == "deck":
			await _deck(int(w[1]), w[2])
			frames = 24
		else:
			game.ui.toggle("people")
		for k in range(frames):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%d.png" % [out, i])
	quit()

func _deck(fl: int, key: String):
	var g := game
	if key == "vharr":                   # Sketh on their own bridge
		g.S.unlocked = g.db.planets.size()
		var h: Dictionary = g.mothers.dock_opts("ship:vharr")
		h["wi"] = int(g.mothers.by_id("ship:vharr").wi)
		g.exchange._swap(g.exchange.MOTHER, h)
	elif g.exchange.node == null:
		g.S = g.new_state(true)
		for h in [3, 6]:
			if not g.S.hull_owned.has(h):
				g.S.hull_owned.append(h)
		g.S.hull_id = 6
		g.S.unlocked = g.db.planets.size()
		g.wfinale.dev_start("sixth_ship", "eve")
		var id := "ship:concord"
		for x in g.S.contracts.active:
			if str(x.get("mother", "")) != "":
				id = str(x.mother)
		if g.story.round_at(id).is_empty():
			print("NO ROUND ", g.S.contracts.active.size(), " ", g.S.contracts.offers.filter(func(x): return str(x.get("story", "")) == "sixth_ship").map(func(x): return g.jobs.lock_text(x)))
		var o: Dictionary = g.mothers.dock_opts(id)
		o["wi"] = int(g.mothers.by_id(id).wi)
		g.exchange._swap(g.exchange.MOTHER, o)
	var room = g.exchange.node
	if room.fl != fl:
		room.enter_floor(fl)
	for i in range(40):                  # out of the lift first
		await process_frame
	room.stops = room.StoryStops.new(room)
	room.stops.step(0.0)
	if key == "vharr":
		room.player.p = room.admiral + Vector2(-60, 40)
		room.cam = room.player.p
	for x in room.stops.spots:
		if str(x.sp.key) == key:
			room.player.p = (x.p as Vector2) + Vector2(-34, 26)
			room.cam = room.player.p
			print(key, " at ", x.p)
