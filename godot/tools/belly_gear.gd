extends SceneTree
## Dev tool: writes art/voxel/pipeline/belly_gear.json, where each ship's landing
## gear comes out of the belly, so that undersides.py draws the doors there. Run
## after a new hull or a change to landing_gear.gd (seconds, no import needed):
##   xvfb-run -a godot --path godot -s res://tools/belly_gear.gd
## A row: half the length and width of a door, then the feet, in hull units.

const Voxel := preload("res://src/art/voxel.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const OUT := "res://../art/voxel/pipeline/belly_gear.json"

func _initialize():
	var db = JSON.parse_string(FileAccess.get_file_as_string("res://content.json"))
	Gear.learn(db.HULLS)
	var layer := Voxel.new(null)
	root.add_child(layer)
	layer.on_miss = Callable()
	var rows := []
	for h in db.HULLS:
		var m := "vx_ship_" + str(h.key)
		for n in [m, m + "_bare"]:
			var p := ProjectSettings.globalize_path("res://assets/voxel/%s.png" % n)
			if FileAccess.file_exists(p):
				layer.adopt(n, ImageTexture.create_from_image(Image.load_from_file(p)))
		var s: Dictionary = Gear.spec(layer, m)
		var feet := []
		for f in s.feet:
			feet.append([snappedf(f.x / 1.5, 0.1), snappedf(-f.y / 1.5, 0.1)])
		var size: Vector2 = Gear.FEET[s.style]
		rows.append(' "%s": %s' % [h.key, [snappedf(size.x * 0.5 * s.k, 0.01), snappedf(size.y * 0.5 * s.k, 0.01), feet]])
	rows.sort()
	FileAccess.open(ProjectSettings.globalize_path(OUT), FileAccess.WRITE).store_string("{\n" + ",\n".join(rows) + "\n}\n")
	quit()
