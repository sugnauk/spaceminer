extends "res://src/tests/relay_bot.gd"
## Dev probe: a bot plays "What the shaft woke" (planets/giants/lake_hunt.gd)
## from its landing to its end, and says how it went. Run:
##   godot --headless --path godot -- --smoke --lake-bot --gb-way fire|pull [--gb-kit light|mid|late] [--gb-reps 2] [--gb-seed 0] [--gb-care 0..1] [--gb-trace]

var was := Vector2.ZERO           # where it was, a moment ago
var was_t := 0.0
var wade := -1.0

func play(way: String, kit: String, seed_v: int) -> String:
	if g.scenes.in_mode():
		g.scenes.exit({})
	t.fresh()
	kind = "kraken"
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, kit)
	var wi: int = g.sites.planet_of(g.sites.site("stillwater"))
	var m: Dictionary = g.story.land_contract({"id": 900, "planet": wi, "cname": "What the shaft woke"}, g.story.steps("white_ravager")[2])
	m.seed = seed_v
	g.ground.st().active = m
	g.S.current = wi
	g.sites.enter("stillwater", 0, {})
	sc = g.sites.scene()
	sc.pfly = null
	h = sc.giant
	w = h.beast
	sc.bot = self
	flows = {}
	pens = 0
	was_t = 0.0
	wade = -1.0
	rng.seed = seed_v
	last_hp = float(sc.player.hp) + float(sc.player.shield)
	var time := 0.0
	var marks := {}
	var ph := ""
	var lost := {}
	var trace := "--gb-trace" in OS.get_cmdline_user_args()
	while time < LIMIT and not sc.dead and not h.phase in ["dead", "over"]:
		if h.phase == "reach":
			_cross(way)
		else:
			think()
		sc._process(DT)
		time += DT
		var now: float = float(sc.player.hp) + float(sc.player.shield)
		if now < last_hp - 1.0:
			lost[h.phase] = int(lost.get(h.phase, 0)) + int(last_hp - now)
			if trace:
				print("   %5.1f lost %d arms %s wet %s" % [time, int(last_hp - now), str(w.arms.map(func(a): return a.st)), str(not h.lake.wet.is_empty())])
		last_hp = now
		if h.phase != ph:
			ph = h.phase
			marks[ph] = int(time)
		if trace and fmod(time, 5.0) < DT:
			print("  %5.1f %s/%s you %d+%d at %s it %s live %d beat %.1f arms %s" % [time, h.phase, w.st, int(sc.player.hp), int(sc.player.shield), Vector2i(sc.player.p - h.field.position), Vector2i(w.p - h.field.position), h.live(), h.beat, str(w.arms.map(func(a): return a.st))])
	return "%s %s: %s after %d s, you %d of %d, kraken %.0f%%, lake %.0f%% open, in the water %d times, pens %d, lost by phase %s, phases %s" % [way, kit, "DONE" if h.phase in ["dead", "over"] else "died" if sc.dead else "ran out of time",
		int(time), int(sc.player.hp), int(g.personal.max_hp()), w.frac() * 100.0, h.lake.open_share() * 100.0, h.lake.falls, pens, str(lost), str(marks)]

## Get off whatever is about to come down.
func _heed() -> bool:
	for m in w.marks():
		var c: Vector2 = m.p if not m.has("to") else Geometry2D.get_closest_point_to_segment(sc.player.p, m.p, m.to)
		if sc.player.p.distance_to(c) < float(m.r) + 14.0 and float(m.k) > 1.0 - care * 0.8:
			move_dir = (sc.player.p - c).normalized() if sc.player.p.distance_to(c) > 2.0 else Vector2.RIGHT
			sprint = true
			return true
	return false

func _cross(way: String):
	_start()
	if _heed():
		return
	if h.lake.wet.is_empty() and w.seeks() and w.by_you and h.rock(sc.player.p).is_empty() and w.p.distance_to(sc.player.p) < 260.0 and rng.randf() < care:
		return                                             # stands still
	var at: Vector2 = h.clock + Vector2(0, 24)
	if way == "pull":
		var best := INF
		for x in h.charges:
			if x.on and sc.player.p.distance_to(x.p) < best:
				best = sc.player.p.distance_to(x.p)
				at = x.p + Vector2(0, 24)
	if sc.player.p.y > h.field.end.y - 30.0:            # up from the landing
		_walk(h._spot(0.5, 0.94))
		return
	go(at, 12.0)
	sprint = false
	if sc.t - was_t > 4.0:                              # going back and forth at a hole: through it, then
		wade = sc.t + 3.0 if was.distance_to(sc.player.p) < 30.0 else wade
		was = sc.player.p
		was_t = sc.t
	if sc.t > wade:
		_keep_dry(sc.player.p)
	if sc.player.p.distance_to(at) < 14.0:
		move_dir = Vector2.ZERO
		if h.work.is_empty():
			sc.interact()
