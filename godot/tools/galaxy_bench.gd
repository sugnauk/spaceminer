extends SceneTree
## Dev tool: generate galaxies and print their shape and timing.
##   godot --headless --path godot --script res://tools/galaxy_bench.gd -- [total] [seeds]
func _init():
	var args := OS.get_cmdline_user_args()
	var total := int(args[0]) if args.size() > 0 else 25
	var seeds := int(args[1]) if args.size() > 1 else 5
	var db = load("res://src/core/db.gd").new()
	for s in range(seeds):
		var t0 := Time.get_ticks_usec()
		db.galaxy_seed = -1
		db.build_galaxy(1000 + s, total)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var arch := {}
		var fac := {}
		for si in range(db.systems.size()):
			var sy: Dictionary = db.systems[si]
			arch[sy.archetype] = int(arch.get(sy.archetype, 0)) + 1
			if sy.faction != "":
				fac[sy.faction] = int(fac.get(sy.faction, 0)) + 1
		var vals: Array = []
		for sy in db.systems:
			vals.append(float(sy.value))
		vals.sort()
		print("seed %d: %d systems, %d planets, %d lanes, %.1f ms  arch=%s fac=%s  value median %.1f max %.1f" % [1000 + s, db.systems.size(), db.planets.size(), db.lanes.size(), ms, arch, fac, vals[vals.size() / 2], vals[-1]])
		if s == 0 and total <= 40:
			for si in range(db.systems.size()):
				var sy: Dictionary = db.systems[si]
				print("  %2d %-22s %-11s fac=%-8s tier=%d rank=%.1f val=%.1f lanes=%s planets=%d" % [si, sy.name, sy.archetype, sy.faction, sy.tier, sy.rank, sy.value, sy.lanes, sy.count])
	quit()
