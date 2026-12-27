extends SceneTree
## Dev tool: where every ship of a fleet battle flies. Stages one with nobody
## flying in it, steps it at a fixed rate and writes each ship's place four
## times a second as JSON, for godot/tools/battle_paths.py to measure (ships
## lying over each other, ships that stand still, fighters on a tail) and draw.
##   godot --headless --path godot --fixed-fps 30 -s res://tools/battle_paths.gd -- out.json [secs] [phase 0-2] [siege] [seed]

var game: Node
var frame := 0
var args: PackedStringArray
var e: Dictionary = {}
var t0 := 0.0
var next := 0.0
var rows: Array = []
var info := {}

func _initialize():
	args = OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _start():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.S.fuel = 1e6
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = 125.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 130.0, "from": si, "t": 0.0}
	e = g.gevents.open(si)
	e.siege = arg(3, "") == "siege"
	seed(int(arg(4, "1")))
	g.battle.rng.seed = int(arg(4, "1"))
	g.S.player = e.p + Vector2(0, 2000)
	g.S.velocity = Vector2.ZERO
	g.battle.muster(e)
	e.bt.ph = int(arg(2, "0"))
	for s in g.battle.ships(e):
		if e.bt.ph > 0:
			s.p = g.battle.post(e, s)
	t0 = float(g.time)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		_start()
		return false
	g.S.player = e.p + Vector2(0, 2000)
	g.S.velocity = Vector2.ZERO
	g.S.flag_hp = g.combat.flag_max()
	var t := float(g.time) - t0
	if t >= next:
		next += 0.25
		var row: Array = []
		for s in g.battle.ships(e):
			var id := int(s.id)
			if not info.has(id):
				var h: Vector2 = g.dogfight.half(s)
				info[id] = {"cls": s.cls, "row": int(s.get("row", 0)), "side": s.ev_side, "hx": h.x, "hy": h.y, "m": g.combat_view.styled(g.vworld.layer, s) if g.get("vworld") != null and g.vworld.get("layer") != null else ""}
			row.append([id, snappedf(s.p.x - e.p.x, 0.1), snappedf(s.p.y - e.p.y, 0.1), snappedf(float(s.a), 0.001), int(s.tid)])
		rows.append(row)
	if t >= float(arg(1, "60")) or e.get("done", false):
		var f := FileAccess.open(arg(0, "/tmp/paths.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"dt": 0.25, "info": info, "rows": rows, "station": [-e.p.x, -e.p.y], "left": [g.battle.frac(e, "vharr"), g.battle.frac(e, "concord")], "stats": g.bmoves.stats if g.get("bmoves") != null else {}}))
		f.close()
		quit()
		return true
	return false
