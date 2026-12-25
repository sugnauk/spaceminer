extends RefCounted
## Each great station's own layout inside the hull it shares with the rest of
## its faction: hall, side streets, shops, housing. Drawn by hand in
## art/voxel/pipeline/station_layouts.py; station_plans.py writes them to
## layouts/<system key>.json, one file a station, read when you go there.
## A station that changed hands and wears another hull has that hull's plain
## plan (station_plans.gd).

const Plans := preload("res://src/stations/station_plans.gd")
const FILE := "res://src/stations/layouts/%s.json"

static func plan(shape: String, key: String) -> Dictionary:
	var f := FILE % key
	if key != "" and FileAccess.file_exists(f):
		var own = JSON.parse_string(FileAccess.get_file_as_string(f))
		if own is Dictionary and str(own.shape) == shape:
			return own
	return Plans.PLANS[shape]
