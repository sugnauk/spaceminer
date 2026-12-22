extends SceneTree
## Dev tool: screenshots of everything the law shows you, on a pilot with a
## record (a warrant and fines in three systems).
##   xvfb-run -a godot --path godot -s res://tools/law_shot.gd -- out_dir shot [shot ...]
## Shots: page, page_low, page_clean (the Law page), factions (its record on
## the Reputation page), desk, desk_arrest, desk_standing (the Security
## office), fine, wanted, police, hunters, scan, hail, clear, seized, booked,
## prison (notices and cards in flight). Saves out_dir/<shot>.png.

var game: Node
var frame := 0
var out := "/tmp/law"
var shots: Array = []
var step := 0
var wait := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	shots = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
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
	g.rebuild_all()
	g.S.credits = 48200.0
	g.S.fuel = g.fuel.cap()
	g.travel(0)
	g.S.player = Vector2(1500, 600)

## A record: level lvl and fines here, fines and a small warrant elsewhere.
func _record(lvl: int):
	var g = game
	var lw = g.law
	var now := float(g.S.play_time)
	var si: int = lw.here()
	var s: Dictionary = lw.st()
	for k in ["wanted", "fines", "clean", "wide", "spread", "prison"]:
		s[k] = {}
	s.record = []
	if lvl > 0:
		lw.set_wanted(si, lvl)
		lw.queue_spread(si)
	s.fines[str(si)] = {"amount": 800.0, "since": now - 700.0}
	s.fines[str((si + 1) % 5)] = {"amount": 450.0, "since": now - 1500.0}
	lw.set_wanted((si + 3) % 5, 1)
	s.clean[str((si + 3) % 5)] = 520.0
	for e in [["reckless", si, "gate cameras"], ["illegal_mining", (si + 1) % 5, "a patrol sweep"], ["contraband", (si + 3) % 5, "customs"], ["trespass", si, "station sensors"], ["assault", si, "a passing pilot"], ["piracy", si, "a comms relay"]]:
		s.record.append({"kind": e[0], "si": e[1], "t": now, "by": e[2], "auth": g.authority.key_of(int(e[1]))})

func _process(_dt: float) -> bool:
	frame += 1
	# software renderers take seconds a frame: only draw the last few
	RenderingServer.render_loop_enabled = wait > 0 and wait <= 4
	if frame < 40:
		return false
	if frame == 40:
		_setup()
		return false
	if wait > 0:
		if game.get("rewards") != null:
			game.rewards.close_card()
		if game.scenes.busy():
			return false        # the ride to Gravelock
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, shots[step]])
			print("saved ", shots[step])
			step += 1
			if step >= shots.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	_show(str(shots[step]))
	return false

func _show(id: String):
	var g = game
	var lw = g.law
	g.ui.close()
	for c in g.ui.root.get_children():
		if c.has_meta("law_shot"):
			c.free()
	if lw.in_prison():
		lw.st().prison = {}
		if g.scenes.in_mode():
			g.scenes.exit({})
	if g.get("law_card") != null:
		g.law_card.clear()
	g.contraband.scan_t = -1.0
	lw.resp = {}
	for c in g.ui.notes.get_children():
		c.hide()
	g.smuggling.hail = {}
	g.S.worlds[int(g.S.current)].warships = []
	wait = 30
	match id:
		"page", "page_low":
			_record(2)
			g.contraband.st().hold = {"starsalt": 4}
			g.ui.open("law")
			if id == "page_low":
				g.ui.scroll.set_deferred("scroll_vertical", 620)
		"page_clean":
			_record(0)
			lw.st().fines = {}
			lw.st().wanted = {}
			lw.st().record = []
			g.contraband.st().hold = {}
			g.ui.open("law")
		"factions":
			_record(2)
			g.ui.dip_page("rep")
			g.ui.open("factions")
			g.ui.scroll.set_deferred("scroll_vertical", 100000)
		"desk", "desk_arrest", "desk_standing":
			_record(3 if id == "desk_arrest" else 1)
			g.law_card.clear()
			var d = load("res://src/stations/char_panels.gd").LawDesk.new(g, null)
			d.set_meta("law_shot", true)
			g.ui.root.add_child(d)
			if id == "desk_standing":
				d.pick_tab("standing")
		"fine":
			_record(0)
			lw.report("illegal_mining", -1, g.S.player, {"witnessed": true, "by": "station sensors", "amount": 60.0})
		"wanted":
			_record(0)
			lw.report("piracy", -1, g.S.player, {"witnessed": true, "by": "a comms relay", "victim": "concord"})
		"police":
			_record(2)
			g.law_card.clear()
			lw.dispatch(int(g.S.current))
		"hunters":
			_record(4)
			g.law_card.clear()
			lw.spawn_hunters(int(g.S.current))
		"scan":
			_record(0)
			g.contraband.st().hold = {}
			g.contraband.start_scan(g.S.player, "police")
			g.contraband.st().hold = {"starsalt": 4}
			wait = 12
		"hail", "clear", "seized":
			_record(0)
			g.contraband.st().hold = {} if id == "clear" else {"starsalt": 4, "burnrush": 2}
			g.contraband.start_scan(g.S.player, "police")
			if id != "hail":
				g.smuggling.hail = {}
				g.contraband.resolve_scan()
		"booked":
			lw.st().arrests = 1
			_record(4)
			g.contraband.st().hold = {"starsalt": 4}
			g.S.cargo[1] = 14
			lw.imprison()
			wait = 90
		"prison":
			_record(4)
			lw.imprison()
			lw.st().prison.merits = 34
			lw.st().prison.left *= 0.6
			g.law_card.clear()
			lw.st().prison.brk = {"t": 62.0, "to": lw.yard() + Vector2(1400, 0)}
			g.ui.prison_box.show()
