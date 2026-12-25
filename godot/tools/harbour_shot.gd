extends SceneTree
## Dev tool: the harbour round your home base (careers/harbour.gd).
##   godot --path godot -s res://tools/harbour_shot.gd -- [--kit=yard|frost|forge|rock] [--rooms=a,b] [--ships=N] [--size=WxH] out.png:<zoom>:<x>:<y> [more]
## Each picture is taken x, y from the middle of the base. --ships: how many you
## own (--sets: all in the makers' own colours), spread over the makers (default 14), some in other colours. A zoom of
## "book" takes Ship > Collection, scrolled down by x.
const WAIT := 100
var game
var frame := 0
var shots: Array = []
var o := {"ships": "14", "rooms": "range,hydro,paint,storage,ore,hire,museum,obs", "size": "2560x1440"}

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			o[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			shots.append(a.split(":"))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.S.credits = 1e8
	g.rebuild_all()
	if o.has("kit"):
		for wi in range(g.S.worlds.size()):
			if g.vworld.deck().hub_key(wi) == str(o.kit):
				g.base.st().wi = wi
				break
	var by: Array = g.harbour.rows().map(func(m): return g.harbour.ships(m).duplicate())
	var n := int(o.ships)
	var k := 0
	while g.S.hull_owned.size() < n:
		var l: Array = by[k % by.size()]
		k += 1
		if not l.is_empty():
			var i: int = l.pop_at((k * 7) % l.size())
			if not g.S.hull_owned.has(i):
				g.S.hull_owned.append(i)
				if o.has("sets"):
					var sets: Array = g.purchases.refit.PAINTS.filter(func(p): return str(p.get("kind", "")) == "set")
					g.S.get_or_add("paint", {})[str(i)] = str(sets[k % sets.size()].key)
				elif k % 4 == 0:
					g.S.get_or_add("paint", {})[str(i)] = ["rare_pearl", "set_halcyon", "set_umbra", "rare_gold", "set_optimus", "set_tidewright"][(k / 4) % 6]
	for r in str(o.rooms).split(",", false):
		g.home.buy(r)
	g.travel(g.base.base_wi())

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		_setup()
	if frame <= 100:
		return false
	var n := (frame - 101) / WAIT
	if n >= shots.size():
		var mb := 0.0
		for k in g.harbour.view._pics:
			var sz: Vector2 = g.harbour.view._pics[k].tex.get_size()
			mb += sz.x * sz.y * 4.0 / 1.0e6
		print("saved pictures of %d ships: %.1f MB" % [g.harbour.view._pics.size(), mb])
		quit()
		return true
	var s: PackedStringArray = shots[n]
	var at := (frame - 101) % WAIT
	if at == 0:
		root.size = Vector2i(960, 540)        # quick frames while the ships have their pictures taken
	if at == WAIT - 12:
		root.size = Vector2i(int(str(o.size).get_slice("x", 0)), int(str(o.size).get_slice("x", 1)))
	if s[1] == "book":
		g.ui.visible = true
		if at == WAIT - 11:
			g.ui.open("collection")
		if at > WAIT - 9:
			g.ui.scroll.scroll_vertical = int(s[2])
	else:
		g.ui.visible = false
		g.S.player = g.base_hull.plan().box.get_center() + Vector2(float(s[2]), float(s[3]))
		g.S.velocity = Vector2.ZERO
		g.zoom = float(s[1])
		g.zoom_target = g.zoom
	if at == WAIT - 1:
		root.get_texture().get_image().save_png(s[0])
		print("saved ", s[0])
	return false
