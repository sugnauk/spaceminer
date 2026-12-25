extends SceneTree
## Dev tool: the street plans of city_plans.gd from the air (city_air.gd), and
## what doesn't fit in them: stairs without a wall, shops without room, places
## you can't walk to. Seconds a city, no models drawn.
##   godot --headless --path godot -s res://tools/plan_shot.gd -- out_dir [city_terra ...]

func _initialize():
	var args := OS.get_cmdline_user_args()
	var Form = load("res://src/planets/city_form.gd")
	var Air = load("res://src/planets/city_air.gd")
	var Gen = load("res://src/planets/surface_gen.gd")
	var keys: Array = args.slice(1) if args.size() > 1 else load("res://src/planets/city_plans.gd").PLANS.keys()
	for key in keys:
		var site := {"key": key, "kind": "city", "ptype": "temperate", "seed": 5, "name": key}
		var form: Dictionary = Form.of(site)
		var kit = Form.kit(str(form.own))
		var G: Dictionary = kit.ground()
		var at: Dictionary = kit.places(G)
		var bad: Array = kit.problems.duplicate()
		Gen.W = kit.W
		Gen.H = kit.H
		var m := {"lv": G.lv, "ramp": G.ramp, "surf": G.surf, "block": PackedByteArray(Array(G.open).map(func(o): return 1 - o))}
		var stop: int = kit.AREAS.map(func(a): return a.d).find("port")
		var seen: PackedByteArray = Gen.reach(m, Vector2i(kit.row.stops[stop], int(kit.LINE) + 4))
		var spots := {}
		for s in at.shops + at.sellers:
			spots[s[0]] = Vector2(s[1]) + Vector2(4, 5.5)
		for i in range(at.pads.size()):
			spots["pad %d" % (i + 1)] = Vector2(at.pads[i].get_center())
		for i in range(at.hulls.size()):
			spots["ship %d" % i] = at.hulls[i]
		for s in spots:
			if seen[int(spots[s].y) * kit.W + int(spots[s].x)] == 0:
				bad.append("nobody can walk to " + s)
		print("PLAN ", key, " ", "fine" if bad.is_empty() else "\n  ".join(bad))
		Air.paint(site).save_png("%s/air_%s.png" % [args[0], key])
	quit()
