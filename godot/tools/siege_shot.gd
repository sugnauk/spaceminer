extends SceneTree
## Dev tool: a siege with motherships or a war base in it (src/galaxy/
## mother_siege.gd), played from the line-up to the break-up, one picture each.
##   xvfb-run -s "-screen 0 1600x900x24" godot --fixed-fps 20 --path godot -s res://tools/siege_shot.gd -- out_dir att def [base] [steps,with,commas]
## Steps: field, mine, theirs, guns, vents, fail, blow, gone, wreck, deck, late, pod.
## `base` fights over the defenders' war base. The defenders are your side.

const STEPS := ["field", "mine", "theirs", "guns", "vents", "fail", "blow", "gone", "wreck"]
const SHOT := {"field": [4.5, 0.2], "mine": [4.0, 0.42], "theirs": [1.5, 0.42], "guns": [1.5, 1.0], "vents": [2.0, 0.6], "fail": [3.0, 0.42],
	"blow": [1.0, 0.3], "gone": [3.5, 0.3], "wreck": [3.0, 0.34], "deck": [3.0, 1.0], "late": [2.0, 1.0], "pod": [2.4, 0.0]}

var game: Node
var frame := 0
var args: PackedStringArray
var steps: Array = []
var at := -1
var t0 := 0.0
var e: Dictionary = {}
var ms: Array = []
var last := 0

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(320, 180)
	steps = Array(args[4].split(",")) if args.size() > 4 else (Array(args[3].split(",")) if args.size() > 3 and args[3] != "base" else STEPS)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func stage(att: String, def: String, base: bool):
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.fuel = 1e6
	g.S.credits = 1e6
	g.settings[g.devmode.GOD] = true
	var gs: Dictionary = g.galaxy.state()
	var si: int = int(g.mothers.by_id("base:" + def).si)
	if not base:
		for i in range(g.db.systems.size()):
			if not g.galaxy.protected(i) and not g.db.is_home(i) and g.gevents.battle_planet(i) >= 0:
				si = i
				break
	gs.owner[str(si)] = def
	gs.strength[str(si)] = 125.0
	gs.contested[str(si)] = {"att": att, "def": def, "s": 130.0, "from": si, "t": 0.0}
	e = g.gevents.open(si)
	e.siege = true
	e.giants = true
	g.gevents.join(int(e.id), def)
	g.S.worlds[int(e.wi)].stub = false
	g.S.current = int(e.wi)
	g.rebuild_all()
	g.S.player = e.p

func now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0 if game.paused else float(game.time)

func begin(k: String):
	var g = game
	var q = g.msiege
	var foe := str(e.foe)
	match k:
		"vents":
			for s in q.parts(e, foe):
				if str(s.goal) == "mshd" or int(s.slot) < 2:
					s.by_player = true
					g.combat.destroy(int(e.wi), s)
		"fail":
			q.fail(e, foe, true)
			q.giants(e)[foe].crit = 28.0
		"blow":
			q.giants(e)[foe].crit = 999.0
		"deck", "late":
			if q.on_deck() == "":
				var o: Dictionary = g.mothers.dock_opts(str(q.giants(e)[str(e.ally)].id))
				o["wi"] = int(e.wi)
				g.exchange.last_port = g.mothers.ports(int(e.wi)).filter(func(p): return str(p.mother) == str(o.mother))[0]
				g.exchange._swap(g.exchange.MOTHER, o)
				q.fail(e, str(e.ally), false)
			q.giants(e)[str(e.ally)].crit = 20.0 if k == "deck" else 76.0
			g.exchange.node.alarm = 1.0 if k == "deck" else 60.0
		"pod":
			q.giants(e)[str(e.ally)].crit = 999.0

func hold(k: String):
	var g = game
	var q = g.msiege
	if g.exchange.inside() or k in ["pod", "deck", "late"]:
		return
	g.zoom = float(SHOT[k][1])
	g.zoom_target = g.zoom
	var p: Vector2 = e.p
	if k in ["wreck", "gone", "blow"]:
		p = see
	elif k == "guns":
		p = q.seat(e, str(e.foe), "mgun", 4) + Vector2(60, 120)
	elif k != "field":
		p = q.place(e, str(e.ally) if k == "mine" else str(e.foe)) + Vector2(0, 60)
		see = p
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	g.S.flag_hp = g.combat.flag_max()
	g.camera.position = p

var see := Vector2.ZERO

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 30:
		return false
	if frame == 30:
		stage(args[1], args[2], args.size() > 3 and args[3] == "base")
		root.size = Vector2i(1600, 900)
		return false
	if at < 0 or now() - t0 >= float(SHOT[steps[at]][0]):
		if at >= 0:
			if DisplayServer.get_name() != "headless":
				root.get_texture().get_image().save_png("%s/%s_%s_%d_%s.png" % [args[0], args[1], args[2], at, steps[at]])
			ms.sort()
			print("%s: %d ships, median frame %.0f ms" % [steps[at], g.battle.ships(e).size(), ms[ms.size() / 2] if not ms.is_empty() else 0.0])
			ms.clear()
		at += 1
		if at >= steps.size():
			OS.kill(OS.get_process_id())
			return true
		if steps[at] in ["wreck"]:
			g.S.play_time = float(g.S.get("play_time", 0.0)) + 30.0
		begin(str(steps[at]))
		t0 = now()
		last = 0
	hold(str(steps[at]))
	var us := Time.get_ticks_usec()
	if last > 0:
		ms.append((us - last) / 1000.0)
	last = us
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible:
		g.rewards.close_card()
	return false
