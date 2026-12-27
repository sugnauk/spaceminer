extends SceneTree
## Dev tool: moments of the Lantern stag's fight (planets/giants/stag.gd), as you would see them. Under xvfb-run:
##   godot --rendering-driver opengl3 --path godot --fixed-fps 60 -s res://tools/stag_fight_shot.gd -- out_ moment[,moment...]
## Moments: graze, sign, bait, paw, run, stuck, break, dark, coming, skid, throw, leap, sweep, tear, hook, wild, down, dead.
## NOUI=1 leaves the health bar and the rest of the screen's furniture off.
const Probe := preload("res://src/tests/giant_probe.gd")
const DT := 1.0 / 60.0
var game: Node
var frame := 0
var out := "/tmp/stagf_"
var names: Array = ["paw"]
var sc = null
var h
var w
var i := -1
var since := 0
var ran := 0
var bot

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: names = Array(a[1].split(","))
	root.size = Vector2i(1920, 1200)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func board():
	var G = Probe.G
	var st: Dictionary = game.sites.all().filter(func(q): return bool(q.get("wild", false)) and G.Biomes.key_of(q) == "glowwild")[0]
	var m: Dictionary = game.giants.make("stag", game.db.system_of(game.sites.planet_of(st)), st)
	m.tier = 4
	m.seed = 7
	game.ground.st().active = m
	game.S.current = game.sites.planet_of(st)
	game.sites.enter(str(st.key), 0, {})

func fight(at: Vector2, from: Vector2, second := 0):
	h.phase = "last" if second == 2 else "fight"
	h.cam_k = 1.0
	w.changed = second > 0
	w.bitten = true
	w.brain.stop()
	w.brain.said = true
	w.hp = w.top * [0.9, 0.5, 0.2][second]
	if second == 2 and w.horn.is_empty():
		w.horn = {"p": h.field.get_center() + Vector2(-190, 120), "a": 0.8, "u": 1.0}
	if second < 2:
		w.horn = {}
	w.clods = []
	w.up = 0.0
	w.speed = 0.0
	sc.player.p = at
	sc.player.hp = 999.0
	w.p = from
	w.yaw = (at - from).angle()
	w.after = ""
	for k in w.q:
		w.q[k] = 0.0
	w.q.spots = [1.0, 0.0, 0.35][second]
	w.brain.seq = ["dark"]
	w.brain.si = 1

## Sets the moment up, and says when it is there.
func begin(n: String) -> Callable:
	var c: Vector2 = h.field.get_center()
	var open: Vector2 = c + Vector2(-30, 30)
	match n:
		"graze":
			h.phase = "signs"
			w.p = c + Vector2(40, -210)
			w.to = w.p
			w.wait = 9.0
			w.yaw = 0.5
			w.t = 3.0
			sc.player.p = c + Vector2(-190, 20)
			return func(): return since > 150
		"sign", "sign0", "sign2":
			h.phase = "signs"
			sc.player.p = h.signs[{"sign": 1, "sign0": 0, "sign2": 2}[n]].p + Vector2(-50, 40)
			return func(): return since > 40
		"bait":
			h.phase = "bait"
			h.baits[1].set = true
			sc.player.p = h.baits[1].p + Vector2(-60, 60)
			return func(): return since > 40
		"dead":
			fight(open, open + Vector2(160, -60), 2)
			w._die()
			return func(): return w.st == "dead" and w.mt > 1.0
		"break":
			fight(open, open + Vector2(190, -120), 0)
			w._to("break")
			return func(): return w.mt > 1.9
		"down":
			fight(open, open + Vector2(170, -70), 1)
			w._open("down")
			return func(): return w.mt > 1.0
		"stuck":
			var s: Dictionary = h.slabs[2]
			fight((s.p as Vector2) + Vector2(-90, 90), (s.p as Vector2) + Vector2(190, 50), 0)
			w.yaw = ((s.p as Vector2) - w.p).angle()
			w.held = s
			h.hit_crag(s, w.fwd())
			w.p = (s.p as Vector2) - w.fwd() * 170.0
			w._open("stuck")
			return func(): return w.mt > 0.9
		"tear":
			fight(open, open + Vector2(190, -80), 2)
			w.horn = {}
			w._to("bay")
			return func(): return w.mt > 2.3
		"skid":
			fight(open, open + Vector2(210, -60), 1)
			w.yaw = 1.2
			w._open("skid")
			return func(): return w.mt > 1.2
		"dark":
			fight(open, open + Vector2(330, -120), 1)
			w._begin("dark")
			return func(): return w.speed > 440.0
		"trail":                                          # what a charge leaves behind it
			fight(open + Vector2(-60, 130), open + Vector2(330, -60), 0)
			w._begin("run")
			return func(): return w.st != "run"
		"walked", "grenade":                              # what you do to them yourself
			h.phase = "signs"
			w.p = open + Vector2(420, -230)
			w.to = w.p
			sc.player.p = open + Vector2(-170, 60)
			var from: Vector2 = sc.player.p
			return func():
				if since < 100:
					sc.player.p = from + Vector2(since * 2.6, 40.0 * sin(since * 0.05))
				if n == "grenade" and since == 100:
					sc.explode(from + Vector2(330, 95), true)
				if n == "grenade" and since > 100 and since < 160:
					sc.bullets.append({"p": sc.player.p, "o": sc.player.p, "v": Vector2(-900, -260), "dmg": 1.0, "player": true, "from": sc.player.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})
				return since > (108 if n == "walked" else 165)
		"landed":
			fight(open, open + Vector2(330, -110), 0)
			w._begin("leap")
			return func(): return w.brain.told.has("landed") and w.mt > w._wind() + 1.0
		"swept":
			fight(open, open + Vector2(150, -70), 0)
			w._begin("sweep")
			return func(): return w.brain.told.has("swung")
	var move: String = {"paw": "run", "coming": "dark"}.get(n, n)
	var two := 1 if n == "coming" else 2 if n in ["hook", "wild"] else 0
	var near: Vector2 = Vector2(150, -70) if n in ["sweep", "hook"] else Vector2(330, -110)
	fight(open, open + near, two)
	w._begin(move)
	if n == "coming":
		w.brain.once("turned")
	match n:
		"paw":
			return func(): return w.mt > w._wind() * 0.8
		"run", "wild", "coming":
			return func(): return w.p.distance_to(sc.player.p) < 215.0
		"throw":
			return func(): return not w.clods.is_empty() and float(w.clods[0].t) > 0.42
		"leap":
			return func(): return w.up > 70.0
	return func(): return w.mt > w._wind() + 0.12

var there: Callable
func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame in [70, 78, 86] or i >= 0 and ran > 0
	if frame == 40:
		if game.ui.get("front") != null and game.ui.front != null:
			game.ui.front.visible = false
		game.ui.menu = false
		game.S = game.new_state(true)
		game.rebuild_all()
		preload("res://src/onfoot/foot_bot.gd").dev_kit(game, "late")
		board()
	if frame < 60 or sc == null:
		sc = game.sites.scene()
		return frame > 900
	if sc.pfly != null:
		sc.pfly.queue_free()
		sc.pfly = null
	h = sc.giant
	w = h.beast
	w.Body.style = int(OS.get_environment("WEAK"))     # 0, 1, 2
	if OS.get_environment("NOUI") != "":
		sc.hud.visible = false
		for c in game.ui.find_children("*", "Control", true, false):
			c.modulate.a = 0.0
	if frame < 330:
		return false
	if i < 0 or ran > 5:
		if ran > 5:
			print(names[i], " ", w.st, " it ", w.p - sc.player.p, " phase ", h.phase)
			root.get_texture().get_image().save_png(out + str(names[i]) + ".png")
		i += 1
		ran = 0
		since = 0
		if i >= names.size():
			return true
		there = begin(names[i])
		return false
	since += 1
	if ran > 0 or there.call() or since > 900:
		ran += 1
		Engine.time_scale = 0.05
	else:
		Engine.time_scale = 1.0
	return false
