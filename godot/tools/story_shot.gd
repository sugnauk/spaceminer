extends SceneTree
## Dev tool: the missions of a main story act and their decision cards
## (careers/story.gd, content_story.py "dead_air"), one picture per view.
##   godot --path godot -s res://tools/story_shot.gd -- out_dir <view>
## views: ask0..ask3 (the decision after that step; ask3 is the act's last),
## hunt (the debris field), ship (Sela Roake's ship and your company), fall
## (the crash site as you land), crew (the Clan salvagers), wreck (stalkers at
## the wreck), auren (playing the recorder to Singer Auren). Run under xvfb-run. God mode is on.
const K := "dead_air"
var game: Node
var frame := 0
var out := "/tmp/story"
var view := "ask0"
var o: Dictionary = {}
var said := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: view = a[1]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

## Take step i of the act.
func _take(g, i: int):
	var r: Dictionary = g.story.rec(K)
	r.opened = true
	r.step = i
	if i == 1:
		r.help = "rust"
	g.story.sync()
	for x in g.S.contracts.offers:
		if str(x.get("story", "")) == K:
			o = x
	g.economy.accept(int(o.id))

## Walk to her place in the Listening Room and speak to her.
func _auren(g) -> bool:
	if said == 0:
		if g.exchange.busy() or g.exchange.node == null:
			return false
		var room = g.exchange.node
		if not room.has_method("open_modal"):
			g.exchange.to_concourse()
			return false
		var fl: int = room.floor_index(room.OruunQuarter.ID)
		room.enter_floor(fl)
		for d in room.displays:
			if str(d.item.get("key", "")) == "story":
				room.player.p = d.ap
				room.cam = d.ap
				room.quarter.use(d)
				print("talked ", int(g.story.rec(K).step))
		said = frame
	if frame < said + 40:
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, view])
	OS.kill(OS.get_process_id())
	return true

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		if view.begins_with("ask"):
			var i := int(view.substr(3))
			var r: Dictionary = g.story.rec(K)
			r.opened = true
			r.step = i + 1
			if i < 3:
				r.ask = i
			g.choice.open(g.story.waiting())
		else:
			_take(g, {"hunt": 0, "ship": 1, "auren": 3}.get(view, 2))
			if view == "auren":
				g.S.current = int(o.planet)
				for q in g.exchange.ports(int(o.planet)):
					if str(q.kind) == "exchange":
						g.S.player = q.entry
						g.exchange.dock(q)
						break
			elif view in ["hunt", "ship"]:
				if int(o.planet) != int(g.S.current):
					g.travel(int(o.planet))
			else:
				g.S.current = int(o.planet)
				g.sites.enter("choir_fall", 0, {})
	if frame > 45 and view in ["hunt", "ship"]:
		g.S.velocity = Vector2.ZERO
		g.zoom = 1.1
		g.zoom_target = 1.1
		var s: Dictionary = g.jobs.target_ship(o)
		if view == "hunt":
			g.S.player = (g.jobs.target(o).p as Vector2) + Vector2(30, 100)
		elif s.is_empty():
			g.S.player = o.site
		elif frame > 150:
			g.S.player = (s.p as Vector2) + Vector2(-130, 60)
	if frame > 45 and view == "auren":
		return _auren(g)
	if frame == 110 and g.sites.scene() != null:
		var sc = g.sites.scene()
		sc._dev_storm = 0.0
		var c: Vector2 = sc.map.wreck.p if sc.map.has("wreck") else sc.map.focus
		match view:
			"crew":
				sc.player.p = sc.clear_spot(sc.npcs[0].p + Vector2(14, 22))
			"wreck":
				sc.player.p = sc.clear_spot(c + Vector2(-60, 120))
				var k := 0
				for b in sc.fauna.beasts:
					if b.has("hp"):
						b.p = sc.clear_spot(c + [Vector2(60, 70), Vector2(110, 130), Vector2(20, 180), Vector2(-140, 60)][k % 4])
						b.st = "calm"
						b.wait = 99.0
						k += 1
				print("beasts ", k)
	if frame == 200:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, view])
		OS.kill(OS.get_process_id())
		return true
	return false
