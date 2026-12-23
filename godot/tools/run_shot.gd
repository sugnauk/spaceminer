extends SceneTree
## Dev tool: linked runs (src/careers/runs.gd). One picture a word, under
## xvfb-run:
##   godot --path godot -s res://tools/run_shot.gd -- out_dir call card board asleep charge turned lights
## call: the contact on the radio. card: a run halfway, in the Contracts app.
## board: the same on a station's contract board. The rest are what a run
## leaves for you at the end. call and card take a boss: card:malo.
## spoil:<boss>: the move your jobs ruined, going wrong in the fight.
const RES := {"asleep": ["vesna", [{}, {"alive": true}, {"heat": -1}]], "charge": ["tinman", [{}, {}, {}]], "turned": ["king", [{}, {}, {}]], "lights": ["dax", [{}, {"alive": true}, {}]]}
const Board := preload("res://src/stations/contract_board.gd").Board
var game: Node
var out := "/tmp"
var words: Array = []
var frame := 0
var n := -1
var word := ""
var key := ""
var room

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	words = Array(a.slice(1))
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func begin(key: String, res: Array):
	var g = game
	var si := int(g.bosses.homes(key)[0])
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) == si:
			g.S.current = i
			break
	g.runs.st().runs = {}
	g.runs.call_you(key, si)
	if word == "call":
		return
	g.runs.take(key)
	var r: Dictionary = g.runs.rec(key)
	for x in res:
		r.res.append({"ok": true, "heat": 0, "alive": false, "letgo": ""}.merged(x, true))
		r.step = int(r.step) + 1
		r.paid = float(r.paid) + 4200.0
		g.runs._reveal(key)

func fresh():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.close()
	for c in g.ui.get_children():      # the board of the word before
		if c is Board:
			c.queue_free()
	while g.scenes.in_mode():
		g.scenes._unmount()
	g.comms.clear()
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.S.hull_owned.append(6)
	g.ground.st().done = 40
	g.ground.st().veteran = 5
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]

func start():
	fresh()
	var g = game
	room = null
	if word in ["card", "board"]:
		begin(key if key != "" else "ivy", [{"heat": -1}, {"alive": true}])
	elif word == "call":
		g.comms.clear()
		begin(key if key != "" else "vesna", [])
	elif word == "spoil":
		begin(key, [{}, {}, {}])
		finale(key)
	elif RES.has(word):
		begin(RES[word][0], RES[word][1])
		finale(str(RES[word][0]))

func finale(k: String):
	var g = game
	var m: Dictionary = g.runs.finale(k)
	m.erase("mtwist")
	m.seed = 4242
	g.S.current = int(m.wi)
	g.ground.st().active = m
	if m.has("site_key"):
		g.sites.enter(str(m.site_key))
	else:
		g.ground.board()

func mid():
	var g = game
	if word in ["card", "board"]:
		var k := key if key != "" else "ivy"
		g.contracts_app.sel = "run:" + k
		if word == "card":
			g.ui.open("contracts")
		else:
			var b = Board.new(g, null, "legal")
			g.ui.add_child(b)
			b.layout()
			b.tab = "active"
			b.sel = "run:" + k
			b.rebuild()
		return
	if word == "spoil":
		room = g.scenes.mode_node
		var du = room.duel
		for e in room.enemies:
			e.dead = e.dead or not e.has("named")
		room.player.p = room.clear_spot(du.at + Vector2(-96, 52))
		room.cam = room.player.p
		du.begin("fight")
		while not du.b.SEQS[du.phase].any(func(q): return (q.moves as Array).has(du.spoil)):
			du.phase += 1
		du.rest = 9.0
		return
	if not RES.has(word):
		return
	room = g.scenes.mode_node
	var boss: Dictionary = room.SiteRun.boss(room)
	var at: Vector2 = boss.p
	if word == "turned":
		at = room.run.turned[0].p
	for e in room.enemies:
		if word in ["asleep", "charge"] and not is_same(e, boss):
			e.p = Vector2(-900, -900)
	room.player.p = room.clear_spot(at + Vector2(-86, 40))
	room.cam = room.player.p + Vector2(40, -20)

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 41:
		RenderingServer.render_loop_enabled = false
		return false
	var f := (frame - 41) % 200
	RenderingServer.render_loop_enabled = f >= 180
	if f == 0:
		n += 1
		if n >= words.size():
			OS.kill(OS.get_process_id())
			return true
		word = str(words[n]).get_slice(":", 0)
		key = str(words[n]).get_slice(":", 1) if ":" in str(words[n]) else ""
		start()
	if f == 120:
		mid()
	if room != null and f > 120:
		root.warp_mouse(room.world.position + (room.player.p + Vector2(86, -40)) * room.world.scale)
		if word == "charge" and f == 172:
			var b: Dictionary = room.SiteRun.boss(room)
			room.explode(b.p + Vector2(12, 6), true)
	if word == "spoil" and f == 176:
		room.duel.seq = [room.duel.spoil]
		room.duel.si = 0
		room.duel._begin(room.duel.spoil)
		room.duel.mt = room.duel.spoil_at - 0.01
	if f == 176:
		game.goals.cards.clear()
		if word == "call":
			game.comms.clear()
			game.runs.say(key if key != "" else "vesna", game.runs.call_line(key if key != "" else "vesna"))
	if f == 198:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(words[n]).replace(":", "_")])
	return false
