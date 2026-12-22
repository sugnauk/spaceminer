extends SceneTree
## Dev tool: the things you come across in open space (art/finds_fx.gd), one
## after another in one run: smuggled goods, escape pods, the relic site, a
## meteor storm and every kind of discovery.
##   godot --path godot -s res://tools/find_shot.gd -- out_dir [kinds] [zoom] [times]
## kinds: comma list of goods, pod, relic, relic_done, storm, claim (a cache),
## claim_vein and the
## keys of discoveries.gd KINDS (default all); times: seconds after arriving
## to save, as <out_dir>/<kind>_<n>.png. Run under xvfb-run.

var game: Node
var frame := 0
var out := "/tmp/finds"
var kinds: Array = ["goods", "pod", "relic", "relic_done", "storm", "cache", "vein", "derelict", "warwreck", "deposit", "hideout", "rift", "claim", "claim_vein"]
var zoom := 1.6
var times: Array = [0.5, 1.1]
var at := Vector2.ZERO
var wi := 0
var t0 := -1.0
var shot := 0
var settle := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1 and a[1] != "": kinds = Array(a[1].split(","))
	if a.size() > 2 and a[2] != "": zoom = float(a[2])
	if a.size() > 3: times = Array(a[3].split(",")).map(func(x): return float(x))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		wi = 4
		g.travel(wi)
	if frame < 60:
		return false
	var kind: String = kinds[0]
	if t0 < 0.0:
		if settle == 0:
			_place(kind)
		settle += 1
		if settle > 6:
			t0 = g.time
			if kind == "relic_done":
				g.endgame.relic(wi).prog = 0.9999
			if kind.begins_with("claim"):
				g.S.player = at
	if g.get("rewards") != null and g.rewards.card != null:
		g.rewards.card.modulate.a = 0.0          # claims level you up
	g.S.velocity = Vector2.ZERO
	if not kind.begins_with("claim") or t0 < 0.0:
		g.S.player = at + Vector2(0, 100 if kind != "storm" else 0)
	g.S.flag_hp = g.combat.flag_max()
	g.S.facing = -0.6
	g.zoom = zoom
	if t0 >= 0.0 and g.time - t0 >= float(times[shot]):
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [out, kind, shot])
		shot += 1
		if shot >= times.size():
			_clear()
			kinds.pop_front()
			if kinds.is_empty():
				quit()
				return true
			shot = 0
			settle = 0
			t0 = -1.0
	return false

func _place(kind: String):
	var g = game
	var rg: Dictionary = g.rocks.ring(wi)
	at = (rg.c as Vector2) + Vector2.from_angle(g.rocks.base_angle() + 1.2) * (float(rg.out) + 900.0)
	g.discoveries.cache[wi] = []
	match kind:
		"goods":
			var i := 0
			for k in g.contraband.GOODS:
				g.contraband.crates.append({"wi": wi, "p": at + Vector2((i - 2) * 70.0, 20.0 - 30.0 * (i % 2)), "goods": {k: 3}})
				i += 1
		"pod":
			for i in range(2):
				g.roles.rescues().append({"id": 900 + i, "wi": wi, "p": at + Vector2(-110.0 + 220.0 * i, 0), "n": 2, "pod": i == 0, "pay": 100.0, "aboard": false, "guarded": true, "tier": 0})
		"relic", "relic_done":
			g.endgame.state().relics.erase(wi)
			g.endgame.relic(wi).prog = 0.45
			at = g.endgame.relic_pos(wi)
		"storm":
			g.travel_events.ev = {"kind": "storm", "stage": "active", "wi": wi, "p": at, "r": 1100.0, "t": 5.0, "sec": "outer"}
		_:
			g.discoveries.found(wi).clear()
			g.discoveries.cache[wi] = [{"id": 0, "kind": {"claim": "cache", "claim_vein": "vein"}.get(kind, kind), "p": at, "outer": true}]
			if g.get("finds") != null:
				g.finds.reveal_places(wi, at, 500.0, "sighted")

func _clear():
	var g = game
	g.contraband.crates.clear()
	g.roles.rescues().clear()
	g.travel_events.ev = {}
