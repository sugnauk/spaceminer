extends RefCounted
## Flies a giant's whole job by itself (the Moon worm, or --mb-kind), over and over, and says how it
## went (galaxy/deep/):
##   godot --headless --path godot -- --smoke --moon-bot [--mb-kind moon|nebula|ring|storm|hole|sun|grave|wound|chain|ram] [--mb-tier 1-5] [--mb-hull sparrow] [--mb-reps 3] [--mb-most 600] [--mb-care 0..1] [--mb-guns 1.0] [--mb-trace]

const DT := 1.0 / 60.0
var g
var t

func _init(game, tests):
	g = game
	t = tests

func arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d

func setup(hull := "sparrow"):
	t.fresh()
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == hull:
			g.S.hull_id = i
	g.rebuild_all()
	g.ship.compute()
	g.S.player = Vector2(-2600, 2200)

## One run: {won, how, sec, way (seconds on the way in), falls, hurts, moves, dodged}
func fly(tier: int, hull: String, care: float, sd := 0, most := 600.0, trace := false, kind := "moon") -> Dictionary:
	setup(hull)
	var end := {"how": ""}
	g.deep.auto = true
	g.deep.care = care
	g.deep.enter(kind, {"tier": tier, "on_end": func(how): end.how = how})
	g.deep.w.rng.seed = 90210 + sd * 77
	var way := 0.0
	var sec := 0.0
	var o := {}
	while end.how == "" and sec < most:
		g.sim_step(DT)
		sec += DT
		if g.deep.inside():
			var w = g.deep.w
			if w.stage == "tunnel":
				way = sec
			o = {"falls": g.deep.falls, "hurts": g.deep.hurts, "moves": w.trace, "dodged": g.deep.dodged, "hp": w.frac(), "bands": w.left()}
			if trace and int(sec / 5.0) != int((sec - DT) / 5.0):
				print("  %5.0f %s/%d hp %.2f bands %d me %s v %d hull %.2f open %.1f" % [sec, w.move, w.ms, w.frac(), w.left(), str(w.me().round()), (g.S.velocity as Vector2).length(), g.combat.flag_hp() / g.combat.flag_max(), w.open_t])
	o.merge({"how": end.how, "sec": sec, "way": way, "won": end.how == "won"})
	if g.deep.inside():
		g.deep._go_out("left")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	return o

func run():
	var tier := int(arg("--mb-tier", "2"))
	var hull := arg("--mb-hull", "sparrow")
	var won := 0
	var reps := int(arg("--mb-reps", "2"))
	for i in range(reps):
		var o := fly(tier, hull, float(arg("--mb-care", "1.0")), i + int(arg("--mb-seed", "0")), float(arg("--mb-most", "600")), "--mb-trace" in OS.get_cmdline_user_args(), arg("--mb-kind", "moon"))
		won += 1 if o.won else 0
		print("tier %d %s: %s in %.0f s (way in %.0f), %d falls, hp %.2f, %d bands, %d dodged, met by %s" % [tier, hull, o.how, o.sec, o.way, o.falls, o.hp, o.bands, o.dodged, str(o.hurts.map(func(q): return "%s/%s" % [q[1], q[0]]))])
	print("moon bot: %d of %d won" % [won, reps])
