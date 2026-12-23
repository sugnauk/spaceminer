extends "res://src/tests/relay_bot.gd"
## Dev probe: a bot plays "The hill gets up" (planets/giants/hill_walk.gd)
## from its landing to its end, and says how it went. Run:
##   godot --headless --path godot -- --smoke --walk-bot --gb-way lead|fight [--gb-kit light|mid|late] [--gb-reps 2] [--gb-seed 0] [--gb-care 0..1] [--gb-trace]

func play(way: String, kit: String, seed_v: int) -> String:
	if g.scenes.in_mode():
		g.scenes.exit({})
	t.fresh()
	kind = "hill"
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, kit)
	var wi: int = g.sites.planet_of(g.sites.site("barrow_hill"))
	var m: Dictionary = g.story.land_contract({"id": 900, "planet": wi, "cname": "The hill gets up"}, g.story.steps("higher_ground")[2])
	m.seed = seed_v
	g.ground.st().active = m
	g.S.current = wi
	g.sites.enter("barrow_hill", 0, {})
	sc = g.sites.scene()
	sc.pfly = null
	h = sc.giant
	w = h.beast
	sc.bot = self
	flows = {}
	room = 11.0
	pens = 0
	rng.seed = seed_v
	last_hp = float(sc.player.hp) + float(sc.player.shield)
	var time := 0.0
	var marks := {}
	var ph := ""
	var lost := {}
	var trace := "--gb-trace" in OS.get_cmdline_user_args()
	while time < LIMIT and not sc.dead and not h.phase in ["dead", "over"]:
		if h.phase in ["doors", "walk"]:
			_herd(way)
		else:
			think()
		sc._process(DT)
		time += DT
		var now: float = float(sc.player.hp) + float(sc.player.shield)
		if now < last_hp - 1.0:
			lost[h.phase] = int(lost.get(h.phase, 0)) + int(last_hp - now)
			if trace:
				print("   %5.1f lost %d while it was at %s" % [time, int(last_hp - now), w.st])
		last_hp = now
		if h.phase != ph:
			ph = h.phase
			marks[ph] = int(time)
		if trace and fmod(time, 5.0) < DT:
			print("  %5.1f %s/%s you %d+%d at %s it %s doors %d houses %d freed %s" % [time, h.phase, w.st, int(sc.player.hp), int(sc.player.shield), Vector2i(sc.player.p - h.field.position), Vector2i(w.p - h.field.position), h.at_home(), h.standing(), h.freed])
	return "%s %s: %s after %d s, you %d of %d, hill %.0f%%, %d houses stand, pens %d, lost by phase %s, phases %s" % [way, kit, "DONE" if h.phase in ["dead", "over"] else "died" if sc.dead else "ran out of time",
		int(time), int(sc.player.hp), int(g.personal.max_hp()), w.frac() * 100.0, h.standing(), pens, str(lost), str(marks)]

func _near(list: Array) -> Vector2:
	return list.reduce(func(a, b): return a if sc.player.p.distance_to(a) < sc.player.p.distance_to(b) else b)

## The doors, a horn, the rope, and then the long horn or the hunters'.
func _herd(way: String):
	_start()
	if _dodge():
		return
	var feet: Vector2 = sc.player.p - w.p
	if w.up() and w.speed > 14.0 and feet.length() < 210.0:       # out from under it
		move_dir = feet.normalized()
		sprint = true
		return
	var at: Vector2 = sc.ramp_p
	if h.phase == "doors":
		if h.at_home() > 0:
			at = _near(h.homes.filter(func(x): return not x.out).map(func(x): return x.door))
	elif h.climbing or w.st in ["stir", "settle", "balk"]:
		return
	elif not h.freed:
		at = w.rope_p() if w.low() else _near(h.horns.map(func(q): return q + Vector2(0, 24)))
		if w.st == "come":
			return
	elif way == "fight":
		at = h.baits[0].p
	else:
		at = h.switch + Vector2(0, 24) if h.fence_on else h.long_horn + Vector2(0, 26)
		if w.st == "come" and w.far_call:                         # clear of where it is going
			at = h._spot(0.05, 0.9)
	if sc.player.p.distance_to(at) < 14.0:
		if h.work.is_empty() and sc.near is Dictionary:
			sc.interact()
		return
	_walk(at)
	sprint = true
