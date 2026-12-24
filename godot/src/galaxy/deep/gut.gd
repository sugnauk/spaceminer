extends "res://src/galaxy/deep/hollow.gd"
## The inside of the Nebula leviathan (galaxy/deep/deep.gd): its throat and the
## room its heart hangs in, a picture like hollow.gd's (gullet_*.webp, made by
## art/voxel/pipeline/nebula_places.py). Wet and warm where the sea is cold.

func _init(name: String, o: Vector2):
	super(name, o)
	night = Color(0.03, 0.008, 0.02)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.86, 0.62, 0.62), "rim_col": Color(1.0, 0.52, 0.32), "amb_col": Color(0.26, 0.13, 0.18), "fill_col": Color(0.56, 0.34, 0.36)}

func nodes(name: String) -> Dictionary:
	var o := {"tone": Vector3(0.82, 0.56, 0.52), "mist": Vector3(0.10, 0.03, 0.045)}
	made = [_picture(name, false, o), _picture(name, true, o)]
	return {"low": [made[0]], "mid": [], "top": [made[1]]}
