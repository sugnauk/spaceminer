extends SceneTree
## Dev tool: how far the floor round each great piece of a station, base or
## warship runs level and free, for the paving wonders_ground.py lays there.
## Writes art/voxel/pipeline/wonder_ground.json. Run it again when a plan or a
## place in deck_wonders.gd changes, then `wonders_ground.py`. About a minute.
##   godot --headless --path godot -s res://tools/wonder_ground.gd [-- PLACE ...]

const DeckWonders := preload("res://src/stations/deck_wonders.gd")
const OUT := "res://../art/voxel/pipeline/wonder_ground.json"
const NX := 9        # tiles looked at to each side
const NY := 7

var game: Node
var frame := 0

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 10:
		return false
	if frame == 10:
		var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
		var walk = load("res://src/tests/tests_station.gd").new({"g": game})
		var want := OS.get_cmdline_user_args()
		for key: String in DeckWonders.OF_STATION:
			if not want.is_empty() and not key in want:
				continue
			var room = enter(walk, key)
			for a in room.wonders.list:
				if str(a.kind) != "chess":
					out[str(a.kind)] = look(room, a)
			print(key)
		var f := FileAccess.open(OUT, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "\t", true) + "\n")
		f.close()
		quit()
	return false

func enter(walk, key: String):
	var g = game
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	if key.begins_with("lair:"):
		var o: Dictionary = g.dens.dock_opts(key.trim_prefix("lair:"))
		g.S.current = int(o.get("wi", 0))
		ex._swap(ex.LAIR, o)
	elif ":" in key:
		ex._swap(ex.MOTHER, g.mothers.dock_opts(key).merged({"wi": int(g.mothers.by_id(key).wi)}, true))
	elif key == "den":
		ex._swap(ex.DEN, {"wi": g.S.current, "label": "DEN", "style": "den"})
	else:
		return walk._enter(key)
	return ex.node

## {at: where the piece's middle is in its tile, rows: north to south, # where paving may lie,
## kit: the station's style, on: the floor most of it lies on}
static func look(room, a: Dictionary) -> Dictionary:
	var q: Vector2 = Vector2(a.p.x, a.p.y - room.oy(0)) / room.T
	var c := Vector2i(q.floor())
	var rows: Array = []
	var under := {}
	for y in range(-NY, NY + 1):
		var s := ""
		for x in range(-NX, NX + 1):
			var free: bool = DeckWonders.level(room, a.p, c.x + x, c.y + y)
			s += "#" if free else "."
			if free and "grid" in room.FLOORS[0]:
				var nm := str(room.FLOORS[0].grid.model(c.x + x, c.y + y))
				under[nm] = int(under.get(nm, 0)) + 1
		rows.append(s)
	return {"at": [snappedf(q.x - c.x, 0.001), snappedf(q.y - c.y, 0.001)], "rows": rows, "kit": str(room.kit),
		"on": under.keys().reduce(func(m, k): return k if m == "" or under[k] > under[m] else m, "")}
