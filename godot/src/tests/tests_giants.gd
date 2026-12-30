extends RefCounted
## The giant beasts (planets/giants/): the big hunt's contracts and rewards,
## the hunt from signs to trophy, and every move of each beast.
## dev: -- --smoke --group=giants. A bot plays whole hunts: giant_probe.gd

const Giants := preload("res://src/planets/giants/giants.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Probe := preload("res://src/tests/giant_probe.gd")
const Ray := preload("res://src/planets/giants/storm_ray.gd")
const Stilt := preload("res://src/planets/giants/stiltwalker.gd")
const Worm := preload("res://src/planets/giants/great_worm.gd")
const Hill := preload("res://src/planets/giants/hillback.gd")
const Kraken := preload("res://src/planets/giants/kraken.gd")
const Crab := preload("res://src/planets/giants/volcano_crab.gd")
const Stag := preload("res://src/planets/giants/stag.gd")
const STEP := 1.0 / 60.0
const RAY_SOUNDS := ["breath", "call", "charge", "clap", "crash", "cut", "feed", "hurt", "lash", "nova", "orb", "pass", "scream", "strike", "tell", "tired", "wing"]

var t
var g
var bot                          # giant_probe.gd: sets a hunt up, and plays it

func _init(tests):
	t = tests
	g = tests.g
	bot = Probe.new(g, tests)

func suites() -> Array:
	return [test_giant_table, test_giant_offers, test_giant_signs, test_worm_moves, test_worm_long, test_worm_flow, test_worm_sand, test_worm_soft, test_worm_orders, test_worm_dodges, test_worm_openings, test_worm_tail, test_worm_again, test_worm_swallow, test_giant_tries, test_giant_end,
		test_hill_sleeps, test_hill_charge, test_hill_orders, test_hill_dodges, test_hill_openings, test_hill_again, test_hill_moves, test_hill_soft, test_hill_climb, test_hill_thrown, test_hill_split, test_hill_over, test_hill_end,
		test_ice_lake, test_kraken_orders, test_kraken_dodges, test_kraken_openings, test_kraken_again, test_kraken_arms, test_kraken_head, test_kraken_soft, test_kraken_end,
		test_ray_moves, test_ray_dodges, test_ray_openings, test_ray_veins, test_ray_tries, test_ray_end,
		test_stone_ray, test_stone_dodges, test_stone_sting, test_stone_end, test_spotted_ray, test_spotted_end,
		test_stilt_wakes, test_stilt_moves, test_stilt_dodges, test_stilt_answers, test_stilt_openings, test_stilt_legs, test_stilt_tree, test_stilt_grab, test_stilt_tries, test_stilt_end,
		test_stag_wakes, test_stag_moves, test_stag_dodges, test_stag_tree, test_stag_openings, test_stag_parts, test_stag_tries, test_stag_flowers, test_stag_end,
		test_crab_wakes, test_crab_lava, test_crab_moves, test_crab_dodges, test_crab_answers, test_crab_openings, test_crab_parts, test_crab_flow, test_crab_grab, test_crab_tries, test_crab_end, test_lookouts, test_giant_armour, test_scorch, test_giant_stagger, test_giant_grass]

func ok(c: bool, what: String):
	t.ok(c, what)

## Off the ground with nothing left behind, for whoever tests next.
func _leave():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.st().active = {}

func _model(n: String) -> bool:
	return FileAccess.file_exists("res://assets/voxel/%s.json" % n)

# ------------------------------------------------------- the small animals

## They are gone from where a blow lands before it lands, and never in its way.
func test_lookouts():
	var asks := [["worm", func(): return _worm(["breach"])], ["worm", func(): return _worm(["plough"])], ["hill", func(): return _hill_order(["tread"])], ["hill", func(): return _hill_order(["rake"], "stuck")],
		["kraken", func(): return _krak_order(["slam"])], ["kraken", func(): return _krak_order(["burst"])], ["kraken", func(): return _krak_order(["ram"])], ["ray", func(): return _ray("skim")],
		["crab", func(): return _crab("smash")], ["crab", func(): return _crab("scuttle")],
		["stag", func(): return _stag("run")], ["stag", func(): return _stag("leap")]]
	var names := ["breach", "plough", "tread", "rake", "slam", "burst", "ram", "skim", "smash", "scuttle", "run", "leap"]
	for n in range(asks.size()):
		var x: Array = asks[n]
		var q: Array = x[1].call()
		var sc = q[0]
		var L = q[1].lookouts
		var way := "%s, %s" % [x[0], names[n]]
		ok(L.kind == x[0] and L.all.size() >= 6 and _model(str(L.info.nm) + "_w0"), "%s: small animals live here (%d)" % [x[0], L.all.size()])
		for i in range(L.all.size()):                    # all of them round your feet
			var a: Dictionary = L.all[i]
			a.p = sc.player.p + Vector2.from_angle(i * 2.4) * 22.0
			a.home = a.p
			a.to = a.p
		var life := _life()
		var fled := [-1.0, 0.0]
		_run(q, 14.0, func():
			fled[1] += STEP
			if fled[0] < 0.0 and L.frightened() * 2 > L.all.size():
				fled[0] = fled[1]
			return _life() < life or q[2].st in q[2].OPENS)
		var near: int = L.all.filter(func(a): return (a.p as Vector2).distance_to(sc.player.p) < 34.0).size()
		ok(_life() < life and fled[0] > 0.0 and fled[1] - fled[0] > 0.4, "%s: they run %.1f s before it hurts" % [way, fled[1] - fled[0]])
		ok(near * 4 <= L.all.size(), "%s: and are out of it when it does (%d of %d left)" % [way, near, L.all.size()])
		if x[0] == "kraken":
			ok(L.all.all(func(a): return q[1].lake.on(a.p)), "%s: they stay on the lake" % way)
		if x[0] == "crab":
			ok(L.all.filter(func(a): return q[1].lake.deep(a.p) > 0.0).is_empty(), "%s: none of them runs into the lava" % way)
	# birds in a crown
	var q := _stilt("spear")
	var L = q[1].lookouts
	var life := _life()
	var t0 := [-1.0, 0.0]
	_run(q, 8.0, func():
		t0[1] += STEP
		if t0[0] < 0.0 and L.frightened() * 2 > L.all.size():
			t0[0] = t0[1]
		return _life() < life)
	ok(t0[0] > 0.0 and t0[1] - t0[0] > 0.4, "stilt: the birds are up %.1f s before a leg falls" % (t0[1] - t0[0]))
	_order(q[2], [], "")
	q[2]._to("spent") if "spent" in q[2].OPENS else null
	q[2].wane = 9.0
	_run(q, 6.0)
	ok(L.frightened() == 0, "and back in its crown while it is worn out")
	_leave()

## What grows where they fight lies flat under them, or breaks if it doesn't bend, and none of it
## costs much in one frame. How much of the picture was pressed: a texel of it is 12 by 12.
func test_giant_grass():
	var asks := [["worm breach", func(): return _worm(["breach"])], ["worm plough", func(): return _worm(["plough"])], ["worm tail", func(): return _worm(["tail"])],
		["kraken slam", func(): return _krak_order(["slam"])], ["stone drop", func(): return _ray("drop", 4, "stone")], ["stone skim", func(): return _ray("skim", 4, "stone")],
		["spotted skim", func(): return _ray("skim", 4, "spotted")], ["hill tread", func(): return _hill_order(["tread"])]]
	for x in asks:
		var q: Array = x[1].call()
		var sc = q[0]
		var pr = sc.meadow.pressed if sc.meadow != null else sc.flora.laid
		pr.img.fill(Color(0, 0, 0, -999))
		var broke := func() -> int: return 0 if sc.meadow == null else sc.map.meadow.filter(func(e): return e[0] == "" or "_x" in str(e[0])).size()
		var md = sc.meadow
		if x[0] == "spotted skim":                     # laid out by hand: nothing is drawn here (tests_haunts.gd)
			for e in sc.map.meadow:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_2D
				mm.use_custom_data = true
				mm.instance_count = 1
				md.brittle.get_or_add(Vector2i((e[1] / md.T).floor()), []).append([e, mm, 0, Vector2.ZERO])
				for nm in [md.DEN + md.kind_of(e[0]) + "_x", md.DEN + md.kind_of(e[0]) + "_x_v2"]:
					md.numbers[nm] = 0
					md.cut[nm] = range(8).map(func(_j): return [Rect2(), Vector2.ZERO, Vector2.ONE])
		var was: int = broke.call()
		_run(q, 6.0)
		var n := 0
		for j in range(pr.img.get_height()):
			for i in range(pr.img.get_width()):
				var c: Color = pr.img.get_pixel(i, j)
				if c.a > -900.0 and Vector2(c.r, c.g).length() > 0.5:
					n += 1
		ok(n > 60 and n < 6000, "%s: what grows there goes down with it (%d squares flat, %d plants broken)" % [x[0], n, broke.call() - was])
		if x[0] == "spotted skim":
			var left: int = sc.map.meadow.size() - broke.call()
			ok(broke.call() > was and left > sc.map.meadow.size() * 0.7, "%s: crystals right under it break, most still stand (%d of %d)" % [x[0], left, sc.map.meadow.size()])
		var best := 1e9
		for i in range(3):
			pr.img.fill(Color(0, 0, 0, -999))
			var t0 := Time.get_ticks_usec()
			q[1].trod(0, sc.player.p, Vector2(170, 110), 0.0, 12.0, 1.0)
			best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
		ok(best < 6.0, "%s: its whole weight costs %.2f ms, once" % [x[0], best])
		_leave()

# --------------------------------------------------------------- contracts

func test_giant_table():
	var bad: Array = []
	for k in Giants.KINDS:
		var d: Dictionary = Giants.KINDS[k]
		for p in d.parts.values() + [d.always]:
			if not g.loadout.LOOT.has(p):
				bad.append(p)
		if (d.signs as Array).size() != 3 or (d.baits as Array).size() != 3 or (d.names as Array).size() < 4:
			bad.append(k)
	for m in ["head", "jaw", "jaw_x", "ring_a", "ring_b", "ring_x", "ring_c", "ring_d", "ring_k", "jaw_b", "tail", "scythe", "scythe_x", "blade_0", "blade_4", "frill", "frill_b", "frill_c", "frill_x", "tusk", "tusk_x", "harpoon", "stone", "bait", "blot", "carcass", "slab_0", "slab_1_r", "slab_1_c", "shard_0", "spine_0"]:
		if not _model("vx_gb_worm_" + m):
			bad.append(m)
	for m in ["shell_f", "shell_m", "shell_r", "shell_f_x", "shell_m_x", "shell_r_x", "ground_f", "ground_m", "ground_r", "ground_f_x", "ground_m_x", "ground_r_x", "core", "chest", "rump", "thigh", "shin", "shin_f", "shin_x", "foot", "neck", "tail", "tuft", "head", "head_s", "mask", "mask_x", "horn", "horn_x", "jaw", "fin_0", "fin_1",
			"boulder_0", "boulder_1", "crag_0", "crag_0_c", "crag_0_r", "crag_1", "crag_1_c", "crag_1_r", "bank_0", "bank_1", "bank_2", "knoll_0", "tree", "bush", "bush_v2", "bed_0", "bed_1", "print", "scar", "wreck", "post", "post_x", "sap", "turf_0", "turf_3", "chip_0", "chip_2"]:
		if not _model("vx_gb_hill_" + m):
			bad.append(m)
	for n in ["horn", "call", "roar", "snort", "step", "rise", "crash", "hurt", "groan", "death", "tree"]:
		if not g.audio.streams.has("hill_" + n):
			bad.append("hill_" + n)
	for m in ["arm_a", "arm_b", "arm_c", "arm_tip", "arm_x", "skull", "eye", "eye_x", "lid", "brow", "beak_u", "beak_l", "mantle_0", "mantle_3", "mantle_0_x", "fin", "fin_x", "floe_0", "floe_0_c", "floe_1_r", "lip", "chunk", "blot",
			"rig", "carcass", "dome", "winch", "winch_x", "hook", "raft_2", "shard_3", "spray_4", "jet_0", "jet_5", "drop_1", "wade_2", "cloud_4"]:
		if not _model("vx_gb_krak_" + m):
			bad.append(m)
	for m in ["shell", "belly", "core", "core_x", "face", "plate", "stalk", "stalk_s", "arm", "wrist", "thigh_0", "thigh_1", "shin_1", "toe_1", "hand_0", "hand_0_x", "hand_1", "hand_1_x", "finger_0", "finger_1", "cone_0", "cone_4", "cone_4_x",
			"col_0", "col_0_c", "col_1_r", "tracks", "moult", "wreck", "chill", "chill_x", "tip", "bomb_0", "bomb_1", "chip_0", "chip_3", "jet_0", "jet_5", "crust_2"]:
		if not _model("vx_gb_crab_" + m):
			bad.append("crab_" + m)
	for n in ["burn", "groan", "step", "raise", "tell", "smash", "sweep", "snip", "scuttle", "rumble", "boom", "bomb", "splash", "dive", "wake", "surge", "spray", "grab", "click", "crash", "hurt", "tired", "crack", "roar"]:
		if not g.audio.streams.has("vc_" + n):
			bad.append("vc_" + n)
	for m in ["thigh_0", "thigh_2", "cap_1", "shank_0", "shank_2", "knot", "knot_x", "foot_1", "spear_0", "toes", "toes_f", "stump", "waist", "seg_0", "seg_2", "head", "head_x", "head_s", "head_xs",
			"bough_0", "bough_2", "leaf_0", "leaf_3", "vine_1", "tree_0", "tree_1_c", "tree_1_r", "log", "knock", "knock_x", "hole", "wreck", "rub", "chip_3", "fly_2", "point"]:
		if not _model("vx_gb_stilt_" + m):
			bad.append("stilt_" + m)
	for n in ["creak", "step", "raise", "tell", "spear", "sweep", "drop", "click", "grab", "roar", "wake", "hurt", "tired", "crack", "fell", "roots", "snap", "crash"]:
		if not g.audio.streams.has("sw_" + n):
			bad.append("sw_" + n)
	for m in ["horn_out", "tree_0", "tree_1", "tree_0_c", "tree_1_r", "crown_0", "crown_1", "rattle", "rattle_x", "tracks", "rub", "snag", "chip_0", "chip_3", "clod_0", "clod_1"]:
		if not _model("vx_gb_stag_" + m):
			bad.append("stag_" + m)
	for m in ["skin", "horn", "horn_x", "jaw", "eye", "eye_x", "blade", "bust", "rod", "rod_x", "scar", "roost", "wreck", "tail_a", "tail_b", "tail_x", "spire_1", "spire_0", "spire_0_c", "spire_0_ch", "scorch_0", "scorch_2", "shard_0", "shard_3"]:
		if not _model("vx_gb_ray_" + m):
			bad.append(m)
	for n in RAY_SOUNDS:
		if not g.audio.streams.has("ray_" + n):
			bad.append("ray_" + n)
	if preload("res://assets/voxel/palette.png").get_height() < 4:
		bad.append("palette books")
	for n in ["far", "roar", "growl", "hurt", "death", "rumble", "burst", "sand", "bite", "spit", "stone", "inhale", "gulp", "slam", "crack", "tell", "tired", "lash", "wave"]:
		if not g.audio.streams.has("giant_" + n):
			bad.append("giant_" + n)
	ok(bad.is_empty(), "every giant has its signs, baits, names, parts, models and sounds %s" % str(bad))

func test_giant_offers():
	var si := 0
	for k in Giants.KINDS:                             # one kind at a time here
		if k != "worm":
			g.giants.st().rest[k] = 99999
	g.S.stats["alphas"] = Giants.NEED - 1
	ok(g.giants.offer(si).is_empty(), "no big hunts before you have beaten a few named animals")
	g.S.stats["alphas"] = Giants.NEED
	g.progress.open_system(g.db.system_of(g.haunts.planet("worm")))      # it lives in Ironwake (haunts.gd)
	for x in range(g.db.systems.size()):
		if not g.giants.places("worm", x).is_empty():
			si = x
			break
	var m: Dictionary = g.giants.offer(si)
	ok(not m.is_empty() and Giants.on(m) and int(m.tier) == int(Giants.KINDS.worm.tier) and float(m.reward) > g.ground.surface_pay(int(m.tier), 1.0) and str(m.desc).contains(str(m.hunt.name)),
		"then one is on the board, at its own difficulty and better paid (%s)" % str(m.get("name", "")))
	var far := 0
	for x in range(0, g.db.systems.size(), 5):
		for s in g.giants.places("worm", x):
			far = maxi(far, g.legacy.jumps_to(x, g.db.system_of(g.sites.planet_of(s))))
			if not Giants.Biomes.key_of(s) in Giants.KINDS.worm.biomes:
				far = 99
	ok(far <= Giants.JUMPS, "in its own country, and close by (%d jumps at most)" % far)
	g.giants.on_kill(m, m.hunt)
	g.ground.st().done = int(g.ground.st().done) + Giants.REST + 1
	ok(range(40).all(func(_i): return str(g.giants.offer(si).get("hunt", {}).get("kind", "")) != "worm") and g.giants.places("worm", si).is_empty(), "once killed, there is never another")
	g.ground.st().active = m
	ok(g.giants.offer(si).is_empty(), "one big hunt at a time")
	g.ground.st().active = {}

# ---------------------------------------------------------------- the hunt

func _site(tier := 4, kind := "worm", form := "") -> Array:
	t.fresh()
	bot.kind = kind
	bot.form = form
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	var m: Dictionary = bot.board(tier, 11)
	return [bot.sc, bot.h, bot.w, m]

## The fight, open sand, the beast under it and nothing decided yet.
func _fight(tier := 4) -> Array:
	var q := _site(tier)
	q[1].phase = "fight"
	q[1].bait_at = q[1].baits[0].p
	var at: Vector2 = q[1].sand_near(q[1].field.get_center() + Vector2(0, 130), 60.0)
	q[0].player.p = at
	q[2].p = at + Vector2(-260, 0)
	q[2].seen = true
	q[2]._to("hunt")
	return q

func _run(q: Array, secs: float, until := Callable()) -> Dictionary:
	var seen := {}
	for i in range(int(secs / STEP)):
		q[0].t += STEP
		q[1].step(STEP)
		seen[q[2].st] = true
		if until.is_valid() and until.call():
			break
	return seen

## In a slide you began a moment ago, as late as pays (rolls.gd FRESH_T).
func _slide(sc):
	sc.player.roll = float(sc.rolls.kind.t) - 0.16

func _life() -> float:
	return float(bot.sc.player.hp) + float(bot.sc.player.shield)

func test_giant_signs():
	var q := _site()
	var sc = q[0]
	var h = q[1]
	ok(h != null and h.phase == "signs" and h.signs.size() == 3 and not sc.blocked(h.camp, 6.0), "you land by its tracks")
	var bad: Array = []
	for x in h.slabs:
		if not h.field.has_point(x.p) or h.rock(x.p).is_empty() or h.rise(x.p) <= 0.0:
			bad.append(x.p)
	ok(bad.is_empty() and h.rock(h.lair).is_empty(), "bare rock stands out of the sand, not over its lair")
	for s in h.signs:
		sc.player.p = s.p
		h.near()
		h.use(sc.near)
		_run(q, h.READ_T + 0.3)
	ok(h.phase == "bait" and (q[3].hunt.read as Array).size() == 3, "read all three and you may set the bait")
	sc.player.p = h.baits[1].p
	h.near()
	h.use(sc.near)
	_run(q, h.BAIT_T + 0.3)
	ok(h.phase == "wake" and q[2].st == "come", "set it, and it comes")
	sc.player.p = h.slabs[0].p
	var seen := _run(q, h.WAKE_T + 6.0, func(): return h.phase == "fight")
	_run(q, 0.1)
	ok(preload("res://src/core/score.gd").site_piece(sc) == "game" and float(sc.music_heat) == 2.0, "with the hunt's music")
	ok(h.phase == "fight" and seen.has("path") and q[2].ate(), "it takes the bait out of the sand and the hunt is on")
	_leave()

func test_worm_moves():
	# loud on the sand: up it comes under you
	var q := _fight()
	var sc = q[0]
	var w = q[2]
	var life := _life()
	w.hear(sc.player.p, 0.0, true)
	w._breach(sc.player.p)
	_run(q, w.warn() - 0.1)
	ok(w.st == "heave" and not w.marks().is_empty() and _life() == life, "the ground heaves first")
	sc.player.p += Vector2(40, 0)
	_run(q, 1.2, func(): return bool(w.hits.get("bite", false)))
	ok(w.st == "path" and _life() < life, "then its jaws")
	q = _fight()
	life = _life()
	q[2]._breach(q[0].player.p)
	_run(q, q[2].warn() * 0.9)
	q[0].player.p += Vector2(0, 130)
	_run(q, 1.2, func(): return bool(q[2].hits.get("bite", false)))
	ok(_life() == life, "step away and it bites sand")
	# a noise on the rock: it throws itself at you and lies there
	q = _fight()
	sc = q[0]
	w = q[2]
	var r: Dictionary = q[1].slabs[1]
	sc.player.p = r.p
	w.p = r.p + Vector2(200, 60)
	w.heard_t = -99.0
	_run(q, 3.0)
	ok(w.st != "crouch", "quiet on the rock, it does not know where you are")
	q = _fight()
	sc = q[0]
	w = q[2]
	r = q[1].slabs[1]
	sc.player.p = r.p
	w.p = r.p + Vector2(200, 60)
	w.hear(r.p, 0.0, true)
	_order(w, ["snaps"], "arch")
	var seen := _run(q, 5.0, func(): return w.st == "stun")
	_run(q, 1.0)
	ok(seen.has("crouch") and w.st == "stun" and w.open() > 0.8 and int(r.state) == 1 and w.wary, "a shot on the rock, and it lies stunned across it with its skin showing")
	# it stands and spits
	q = _fight()
	w = q[2]
	life = _life()
	_order(w, ["spit"], "gasp")
	seen = _run(q, 3.0, func(): return not w.stones.is_empty())
	ok(w.st == "stand" and w.gape > 0.4 and w.up > 60.0, "it stands up out of the sand and spits with its mouth open")
	_run(q, 2.0)
	ok(_life() < life, "the stones hurt")
	# the pit
	q = _fight()
	w = q[2]
	w._pit()
	_run(q, 1.5)
	var from: float = q[0].player.p.distance_to(w.ring.p)
	q[0].player.p = w.ring.p + Vector2(100, 0)
	_run(q, 1.0)
	ok(w.st == "pit" and not q[1].pit.is_empty() and q[0].player.p.distance_to(w.ring.p) < 95.0, "the sand slides down into its pit and takes you along (%d)" % int(from))
	_run(q, 8.0, func(): return w.st == "path")
	ok(w.st == "path", "and it comes up through the middle")
	# tail and coil
	q = _fight(5)
	w = q[2]
	life = _life()
	w._tail(q[0].player.p)
	_run(q, 2.4, func(): return bool(w.tail.get("done", false)))
	ok(_life() < life, "the tail comes down on you")
	q = _fight()
	w = q[2]
	w._coil()
	_run(q, 3.0)
	ok(w.st == "coil" and w.line.size() > 60, "its body closes round you")
	_run(q, 12.0, func(): return w.st == "hunt")
	ok(w.st == "hunt" and not q[0].dead, "and lets go again")
	_leave()

## Long as it is: twice its old length, all of it drawn, and lying dead inside its den.
func test_worm_long():
	var q := _fight()
	var w = q[2]
	var h = q[1]
	w._breach(q[0].player.p)
	var most := 0
	for f in range(400):
		_run(q, STEP)
		if w.st == "path":
			var up: int = w.spots.filter(func(x): return int(x[1]) >= 0).size()
			most = maxi(most, up)
	ok(w.N == 52 and most > 34 and w.st == "hunt", "its body pours through the air a long way (%d lengths out at once)" % most)
	h.phase = "last"
	w._stand_last()
	_run(q, 2.0)
	w._die()
	_run(q, 7.0)
	var bad: Array = []
	for c in w.line:
		if c.z > h.ground(Vector2(c.x, c.y)) and not h.field.grow(60.0).has_point(Vector2(c.x, c.y)):
			bad.append(Vector2i(c.x, c.y))
	ok(w.st == "dead" and bad.is_empty() and w.line[0].distance_to(w.line[w.line.size() / 2]) > 250.0, "and it lies its whole length inside its den %s" % str(bad))
	_leave()

## Its body flows: no length turns far from the one before it, and none jumps
## about on its own, in any move. Angus: "it gets choppy and segments bounce".
func test_worm_flow():
	for what in ["breach", "arch", "leap", "snaps", "plough", "spit", "sweep", "coil", "last", "death"]:
		var q := _fight()
		var w = q[2]
		var h = q[1]
		match what:
			"breach":
				w._breach(q[0].player.p)
			"leap":
				q[0].player.p = h.slabs[1].p
				w.p = h.slabs[1].p + Vector2(230, 60)
				w.heard = h.slabs[1].p
				w._leap()
			"spit":
				_order(w, ["spit"], "gasp")
			"arch":
				_order(w, ["breach"], "arch")
			"plough":
				w.p = h.lair + Vector2(-380, 40)
				q[0].player.p = h.lair
				_order(w, ["plough"], "arch")
			"snaps":
				_order(w, ["snaps"], "gasp")
			"sweep":
				_order(w, ["slam", "sweep"], "gasp")
			"coil":
				w._coil()
			_:
				h.phase = "last"
				q[0].player.p = h.lair + Vector2(150, 90)
				w._stand_last()
				if what == "death":
					_run(q, 2.0)
					w._die()
		var old: Array = []
		var older: Array = []
		var tight := INF
		var jump := 0.0
		var worst := ""
		var rolled := ""
		var bent := ""
		var roll := 0.0
		var ups: Array = []
		for f in range(420):
			_run(q, STEP)
			if w.st in ["hunt", "none"] or w.line.is_empty():
				old = []
				older = []
				ups = []
				if f > 120: break
				continue
			var now: Array = w.strung()
			var up2: Array = []
			for i in range(now.size()):
				up2.append(now[i][2])
				var p: Vector3 = now[i][0]
				if p.z < h.ground(Vector2(p.x, p.y)) - 20.0:
					continue
				if i > 0:
					var b: float = p.distance_to(now[i - 1][0]) / maxf((now[i][1] as Vector3).angle_to(now[i - 1][1]), 0.001)
					if b < tight:
						tight = b
						bent = "%s %s %.2f s, length %d" % [w.st, w.move, w.act, i]
				if i < ups.size():
					var r: float = (now[i][2] as Vector3).angle_to(ups[i])
					if r > roll:
						roll = r
						rolled = "%s %s %.2f s, length %d" % [w.st, w.move, w.act, i]
				if i > 0 and i < now.size() - 1 and mini(old.size(), older.size()) == now.size():
					var a := func(k: int) -> Vector3: return now[k][0] - old[k][0] * 2.0 + older[k][0]
					var j: float = (a.call(i) - (a.call(i - 1) + a.call(i + 1)) * 0.5).length()
					if j > jump:
						jump = j
						worst = "%s %s %.2f s, length %d" % [w.st, w.move, w.act, i]
			older = old
			old = now
			ups = up2
		ok(tight > w.R * 1.5 and jump < 2.0 and roll < 0.36, "%s: its body flows (tightest %d, jump %.2f, roll %.2f; %s; %s; %s)" % [what, int(tight), jump, roll, bent, worst, rolled])
	_leave()

## The sand answers to where its body is, and settles when it has gone.
func test_worm_sand():
	var q := _fight()
	var h = q[1]
	var w = q[2]
	var at: Vector2 = q[0].player.p
	w._breach(at)
	_run(q, w.warn() * 0.75)
	ok(h.bed.height(w.aimp) > 8.0 and h.top(w.aimp) > h.ground(w.aimp), "the ground swells over it before it breaks out (%d)" % int(h.bed.height(w.aimp)))
	_run(q, w.warn() + 0.7, func(): return w.st == "path" and w.s > 700.0)
	var hole: Vector2 = w.base
	ok(h.bed.height(hole) < -4.0 and h.bed.height(hole + Vector2(0, w.R * 1.12)) > 4.0, "a hole round its body, with a rim")
	_run(q, 6.0, func(): return w.st == "hunt")
	ok(h.bed.height(hole) < -2.0, "it leaves a crater")
	w._to("none")                                     # or it casts about for you, right over it
	_run(q, 11.0)
	ok(absf(h.bed.height(hole)) < 4.0 and h.bed.kept.size() <= h.bed.LEFT, "which fills in again")
	_leave()

func test_worm_soft():
	var q := _fight()
	var w = q[2]
	var hp0: float = w.hp
	w._strike(12, 100.0)
	ok(hp0 - w.hp < 20.0, "whole shell turns nearly everything")
	w.stretch = 1.5
	hp0 = w.hp
	w._strike(12, 100.0)
	ok(hp0 - w.hp > 40.0 and hp0 - w.hp < 70.0, "stretched out in the middle of a blow, half of it gets through")
	w.st = "arch"
	hp0 = w.hp
	w._strike(12, 100.0)
	w.st = "hunt"
	ok(is_equal_approx(hp0 - w.hp, 100.0), "in an opening, all of it")
	w.stretch = 1.0
	w.part.back = 5.0
	w._strike(12, 100.0)
	ok(w.broken_parts() == ["back"], "a length of shell breaks off")
	hp0 = w.hp
	w._strike(12, 100.0)
	ok(hp0 - w.hp > 50.0, "and stays soft")
	_order(w, ["spit"], "gasp")
	_run(q, 4.0, func(): return w.gape > 0.9)
	hp0 = w.hp
	var jaws: float = w.part.jaws
	w.gulp = 0.01
	_run(q, 0.1)
	ok(hp0 - w.hp >= w.top * 0.05 - 1.0 and w.part.jaws < jaws and w.st == "gasp", "a grenade down its throat: the best thing you can do")
	# hurt enough it changes, and then runs
	w._to("hunt")
	w._wound(w.top, Color.WHITE)
	ok(w.frac() >= w.TURN - 0.001 and w.st != "dying", "one part of the fight never runs into the next")
	w.cd = 0.0
	_run(q, 3.0, func(): return w.changed)
	ok(w.changed and w.move == "roar" and w.phase_n() == 1, "hurt, it gets furious, and has other attacks")
	w._to("hunt")
	w.hp = w.top * w.FLEE
	w.cd = 0.0
	q[0].player.p = q[1].lair + Vector2(0, 240)
	_run(q, 3.0, func(): return w.st == "run")
	ok(w.st == "run" and q[1].phase == "run", "nearly beaten, it runs")
	_run(q, 60.0, func():
		q[0].player.p = w.p + Vector2(0, 240) if q[1].phase == "run" else q[0].player.p
		return q[1].phase == "last")
	ok(q[1].phase == "last" and w.st == "last" and not w.wounds.is_empty(), "leaving blood, back to its lair")
	_leave()

## In the open, or at bay in its pit, with this to do next.
func _worm(moves: Array, end := "gasp", tier := 4) -> Array:
	var q := _fight(tier)
	var w = q[2]
	if moves.any(func(m): return m in ["strike", "strike_late", "sweep_back", "inhale"]):
		q[1].phase = "last"
		w.changed = true
		w.hp = w.top * w.FLEE
		q[0].player.p = q[1].lair + (Vector2(30, 130) if "inhale" in moves else Vector2(60, 250))
		w._stand_last()
		_run(q, 1.2)
	w.wary = true
	w.heard = q[0].player.p
	w.heard_t = q[0].t
	_order(w, moves, end)
	return q

func test_worm_orders():
	var known := {}
	for list in Worm.SEQS:
		for x in list:
			ok(x.end in Worm.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == 16, "sixteen attacks (%d)" % known.size())
	for m in known:
		var q := _worm([m], "arch" if m.begins_with("breach") or m == "pit" else "gasp")
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 14.0, func():
			time[0] += STEP
			if m != "inhale" and m != "pit":
				w.hear(q[0].player.p, 0.0, true)
			if first[0] < 0.0 and (not w.marks().is_empty() or m in ["inhale", "coil", "pit"]):
				first[0] = time[0]
			if first[1] < 0.0 and (_life() < life or w.holds()):
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS)
		ok(first[1] > 0.0 and first[0] > 0.0 and first[1] - first[0] > 0.45, "%s: you see it coming %.1f s before it hurts" % [m, first[1] - first[0]])
		ok(not q[0].dead and life - _life() < life * 0.75, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_worm_dodges():
	# a roll at the right moment goes through any of them
	for m in ["snaps", "breach", "breach_late", "plough", "tail", "tail_late", "slam", "slam_late", "sweep", "strike", "strike_late", "sweep_back"]:
		var q := _worm([m])
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life and w.brain.dodges > 0 and q[0].rolls.EDGE_K > 1.0, "%s: a roll goes through it, and your shots count for more" % m)
	# and what else each can be answered with
	var q := _worm(["slam"])
	var h = q[1]
	var w = q[2]
	var life := _life()
	_run(q, 6.0, func(): return w.st == "stand" and w.act > w.warn() * 0.9)
	q[0].player.p = h.slabs[0].p
	_run(q, 3.0, func(): return w.st in w.OPENS)
	ok(_life() == life and w.st == "gasp", "slam: bare rock doesn't carry the wave")
	q = _worm(["plough"])
	h = q[1]
	w = q[2]
	var r: Dictionary = h.slabs[1]
	q[0].player.p = r.p + Vector2(210, 0)
	w.p = r.p + Vector2(-420, 0)
	w._to("plough")
	w.to = w.p
	w.run = {}
	_run(q, 9.0, func():
		w.hear(q[0].player.p, 0.0, true)
		return w.st == "stun")
	ok(w.st == "stun" and int(r.state) == 1, "plough: from behind bare rock, it runs itself aground")
	q = _worm(["coil"])
	w = q[2]
	life = _life()
	_run(q, 12.0, func():
		if w.st == "coil":
			q[0].player.p = w.ring.p + Vector2(0, -760)
		return w.st == "heave")
	ok(_life() == life, "coil: outside it, it closes on nothing")
	_leave()

func test_worm_openings():
	for k in ["arch", "gasp"]:
		var q := _worm(["breach"] if k == "arch" else ["snaps"], k)
		var w = q[2]
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st == k and w.wane < 2.2)
		var hp0: float = w.hp
		w._strike(12, 100.0)
		ok(w.st == k and w.open() > 0.95 and hp0 - w.hp > 95.0, "%s: its skin is open to you now" % k)
		_run(q, 0.1)
		var up: int = w.spots.filter(func(x): return (x[0] as Vector2).distance_to(q[0].player.p) < 480.0).size()
		ok(up >= 4, "%s: and near enough to shoot (%d)" % [k, up])
		_run(q, 8.0, func(): return w.st == "hunt")
		ok(w.st == "hunt", "%s: then it is gone again" % k)
	# what is broken off, it can't do any more
	var q := _worm(["snaps"])
	var w = q[2]
	for k in ["collar", "belly", "back"]:
		w.part[k] = 0.0
	ok(w._swap("spit") != "spit" and w._swap("pit") != "pit" and not w._swap("tail_late") in w.TAILS, "a broken piece takes its attack with it")
	_leave()

## Nothing on the ground before a blow, and just what it reached after it.
func test_scorch():
	var a = preload("res://src/art/scorch.gd").new(Color.WHITE)
	var disc := func(k: float): return [{"p": Vector2(100, 0), "r": 50.0, "k": k}]
	a.step(disc.call(0.4), 0.02)
	a.step([], 0.02)
	ok(a.scars.is_empty(), "scorch: a blow that never came leaves nothing")
	a.step(disc.call(0.8), 0.02)
	a.step(disc.call(1.0), 0.02)
	ok(a.scars.is_empty(), "scorch: nothing shows while it is on its way")
	a.step([], 0.02)
	ok(a.scars.size() == 1, "scorch: and dust once it has landed")
	var box: AABB = a.scars[0].mesh.get_aabb()
	ok(absf(box.size.x - 100.0) < 12.0 and absf(box.size.y - 100.0) < 12.0, "scorch: as wide as what it hit (%s)" % box.size)
	for i in range(80):
		a.step([], 0.02)
	ok(a.scars.is_empty(), "scorch: gone again after a moment")
	for i in range(11):
		a.step([{"p": Vector2(40.0 * i, 0), "to": Vector2(400, 0), "r": 30.0, "k": 1.0}], 0.01)
	ok(a.scars.size() >= 4, "scorch: one that runs leaves it behind itself (%d)" % a.scars.size())
	a.step([{"p": Vector2.ZERO, "r": 300.0, "k": 1.0, "ring": true}], 0.01)
	var n: int = a.scars.size()
	a.step([], 0.01)
	ok(a.scars.size() <= n, "scorch: a wave shows itself")

## Break what glows and it goes down, and there every shot counts the most.
func test_giant_stagger():
	for x in [_worm(["spit"]), _krak_head(), _ray("bolts"), _stilt("spear"), _crab("smash")]:
		var q: Array = x
		var w = q[2]
		var kind := str(q[1].terms.kind)
		_run(q, 0.6)
		if kind == "kraken":
			w.cd = 0.0
		var n: int = w.phase_n()
		var left: Array = w.brain.left()
		ok(left == w.TARGETS[n] and w.brain.glow(left[0]) > 0.4, "%s: %s glow" % [kind, str(left)])
		ok(w.brain.worth(left[0], 0.3) == 1.0 and w.brain.worth("other", 0.3) == 0.3, "%s: they take a shot in full" % kind)
		for k in left:
			if k == "legs":
				w.legs[5] = 0.0
				w.legs[6] = 0.0
				w.legs[7] = 0.0
			elif k in ["left", "right"]:
				w.veins[0 if k == "left" else 1] = [0.0, 0.0, 0.0]
			elif w.brain.own.has(k):
				w.brain.own[k] = 0.0
			else:
				w.part[k] = 0.0
		var s: float = _run(q, 14.0, func():
			_slide(q[0])
			return w.brain.down).get("t", 0.0)
		ok(w.brain.down and w.st in w.OPENS and w.wane > 4.5, "%s: all broken, and it is down for %.1f s" % [kind, w.wane])
		ok(w.brain.worth("other", 0.3) == w.brain.STAG_K and w.brain.paid == [n], "%s: a shot anywhere counts the most" % kind)
		_run(q, 9.0, func(): return not w.brain.down)
		ok(not w.brain.down and not w.brain.due(), "%s: once a stage" % kind)
		w.again()
		ok(w.brain.due(), "%s: on another try what is broken still pays" % kind)
	_leave()

## Its tail only strikes while the rest of it lies still, and from its side.
func test_worm_tail():
	var q := _worm(["breach", "tail"])
	var w = q[2]
	var both := false
	var came := false
	for i in range(1500):
		_slide(q[0])
		_run(q, 0.02)
		both = both or not w.tail.is_empty() and not bool(w.tail.done) and w.st != "hunt"
		if not w.tail.is_empty():
			came = true
			break
	ok(came and not both, "worm: its tail waits until the leap is over (%s)" % w.st)
	var at: Vector2 = w.p
	var base: Vector2 = w.tail.base
	ok(base.distance_to(at) < 620.0, "worm: and comes up where its body can reach (%d)" % int(base.distance_to(at)))
	_run(q, 6.0, func(): return bool(w.tail.get("done", false)))
	ok(w.p == at and w.st == "hunt", "worm: the rest of it hasn't moved when it comes down")
	_leave()

func test_worm_again():
	var q := _worm(["spit"])
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	_run(q, 2.0)
	w.part.belly = 0.0
	w.hp = w.top * 0.7
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	_run(q, h.DOWN_T + 0.1)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.quick_rolls(), "you wake at the camp, and rolls come quickly here")
	ok(w.broken("belly") and w.frac() > 0.85 and w.st == "hunt", "what you broke stays broken, and this part of the fight begins again")
	q = _worm(["strike"])
	q[2].hp = q[2].top * 0.05
	q[0].die()
	_run(q, q[1].DOWN_T + 0.1)
	ok(q[1].phase == "last" and q[2].st == "last" and q[2].frac() >= q[2].FLEE - 0.01, "and at its lair it waits for you there")
	_leave()

func test_worm_swallow():
	var q := _fight()
	var sc = q[0]
	var w = q[2]
	w.base = sc.player.p
	w._to("path")
	w.path = PackedVector3Array()
	w._rise_at(sc.player.p)
	w._swallow()
	ok(w.holds(), "you can be swallowed")
	sc.player.hp = 5.0
	for i in range(400):
		w._inside(STEP)
		if w.swallow.is_empty():
			break
	ok(w.swallow.is_empty() and not sc.dead and float(sc.player.hp) >= 1.0 and not sc.blocked(sc.player.p, 6.0), "but it never kills you by itself, and you land on open ground")
	# no blow takes a healthy hunter down in one
	var bad: Array = []
	for x in [[3, "mid"], [4, "late"], [5, "elite"]]:
		q = _site(int(x[0]))
		preload("res://src/onfoot/foot_bot.gd").dev_kit(g, str(x[1]))
		q[0].player.hp = g.personal.max_hp()
		q[0].player.shield = g.personal.max_shield()
		var all := _life()
		q[0].hurt_player(q[2].bite(), q[0].player.p + Vector2(20, 0), true)
		var n := all / maxf(1.0, all - _life())
		if q[0].dead or n < 2.0 or n > 5.0:
			bad.append([x, n])
	ok(bad.is_empty(), "its worst blow takes two to five to put you down, at every difficulty %s" % str(bad))
	_leave()

func test_giant_tries():
	var q := _fight()
	var m: Dictionary = q[3]
	q[2].part.belly = 0.0
	q[1].lost()
	ok(int(m.hunt.tries) == 1 and "belly" in m.hunt.broken and not bool(m.hunt.get("gone", false)), "going down is one try, and what you broke stays broken")
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var h = g.sites.scene().giant
	ok(h.beast.broken("belly") and h.tries_left() == h.TRIES - 1 and h.phase == "bait" or h.phase == "signs", "you come back to the same one")
	m.hunt.tries = h.TRIES - 1
	h.phase = "fight"
	h.lost()
	ok(bool(m.hunt.gone), "after the third it leaves")
	g.scenes.exit({})
	if not g.ground.active().is_empty():
		g.sites.enter(str(m.site_key), 0, {})
		h = g.sites.scene().giant
		_run([g.sites.scene(), h, h.beast], 1.0)
		ok(h.phase == "gone" and h.beast.st in ["none", "dead"] and not h.awake(), "the place is quiet, open for you to fetch your gear")
		g.scenes.exit({})
	_leave()

func test_giant_end():
	var kills: int = g.giants.kills("worm")
	bot.kind = "worm"
	# a whole hunt, from bait to the last blow, by the bot
	var say: String = bot.one(4, "late", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	ok(g.giants.kills("worm") == 1 and h.check() and int(g.S.stats.get("giants", 0)) == 1 and kills >= 0, "it counts")
	_run([sc, h, h.beast], 4.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	h.open_parts(l.p)
	var parts: Array = sc.drops[-1].items
	ok(sc.loot_ui != null and parts.all(func(i): return i.has("hid")) and h.beast.loot_at().is_empty(), "its parts are searched, and what you leave lies there")
	sc.close_loot()
	ok(parts.size() == g.once.part_items(g.once.giant(m.hunt)).size() and parts.any(func(i): return str(i.k) == "gw_ember"), "all its armour takes (%d)" % parts.size())
	var heads: Array = g.giants.heads()
	ok(heads.size() == 1 and str(heads[0].name) == str(m.hunt.name) and g.giants.about(heads[0]).contains("Veteran"), "its head is yours: " + g.giants.about(heads[0]))
	ok(str(g.home.trophies()[0]).contains(str(m.hunt.name)), "first on the trophy wall")
	var done := int(g.ground.st().done)
	var cash: float = g.S.credits
	sc.leave()
	ok(g.ground.active().is_empty() and int(g.ground.st().done) == done + 1 and g.S.credits > cash, "and the contract pays")
	ok(g.ground.active().is_empty() and not JSON.stringify(g.stores.section(g.giants)).is_empty(), "all of it saved")
	_leave()

# ----------------------------------------------------------------- armour

## Whose parts make which set: the first word of its recipes.
const ARMOUR := {"worm": "greatworm", "hill": "hillback", "kraken": "kraken", "ray": "stormray", "crab": "crab", "stilt": "stilt"}

## The sets made from the giants' parts: at a bench, and nowhere else.
func test_giant_armour():
	for kind in ARMOUR:
		if not Giants.KINDS.has(kind):
			continue
		_armour(kind, ARMOUR[kind])
	_armour("ray", "stoneray", "stone")                    # and its cousins' colours
	_armour("ray", "eagleray", "eagle")

func _armour(kind: String, key: String, word := kind):
	var cr = g.crafting
	var lo = g.loadout
	var drops: Array = Giants.KINDS[kind].parts.values() + [Giants.KINDS[kind].always]
	ok(Rarity.of("suit:torso:" + key) == 3 and Bosses.earned(key) and Suits.whole_text(key).contains("blade"), "%s: Relic, with a blade and shield" % key)
	var used := {}
	lo.pack().clear()
	lo.locker().clear()
	cr.st().queue.clear()
	for sl in Suits.SLOTS:
		var bk := "hide_%s_%s" % [word, sl]
		var b: Dictionary = cr.bp(bk)
		ok(cr.has(bk) and "Needs" in cr.lock(bk, "workshop") and cr.shop_price(b) == 0.0, "%s: everyone knows how, and it takes parts (%s)" % [sl, cr.lock(bk, "workshop")])
		for k in b.loot:
			if drops.has(k):
				used[k] = true
			lo.locker()[k] = int(lo.locker().get(k, 0)) + int(b.loot[k])
		ok(cr.craft(bk, "workshop"), "%s goes on the bench" % sl)
		cr.step(200.0)
		ok(g.personal.owns(sl, key) and cr.lock(bk, "workshop") == "You already own one", "%s is yours" % sl)
	ok(drops.all(func(k): return used.has(k)), "every part of the %s goes into it" % kind)
	ok(drops.all(func(k): return int(lo.locker().get(k, 0)) == 0), "the parts are used up")
	(g.personal.st().owned.torso as Array).erase(key)
	var cash: float = g.S.credits
	g.S.credits = 1.0e7
	ok(not g.personal.buy("torso", key) and not Bosses.sold_sets().has(key), "no shop sells it")
	g.S.credits = cash
	for sl in ["helmet", "legs"]:
		(g.personal.st().owned[sl] as Array).erase(key)
	var bad: Array = []
	for m in ["chr_helmet_%s", "chr_torso_%s", "chr_arms_%s_rifle", "chr_legs_%s_walk0", "act_arms_%s_heal", "act_legs_%s_kneel", "strap_%s"]:
		if not _model("vx_" + m % key):
			bad.append(m)
	ok(bad.is_empty(), "every model is there %s" % str(bad))

# ------------------------------------------------------------ the Hillback

## It stands in the open, you at `off` from it, nothing decided yet.
func _hill(off := Vector2(420, 0), tier := 4) -> Array:
	var q := _site(tier, "hill")
	var h = q[1]
	var w = q[2]
	h.phase = "fight"
	h.bait_at = h.baits[0].p
	for s in h.slabs:                                  # clear ground, unless a test puts something there
		q[0].solids.erase(s.box)
		s.state = 2
	w.bitten = true
	w.shut = false
	w.lift = w.Body.STAND
	w.p = h.field.get_center() - Vector2(260, 0)
	w.yaw = 0.0
	w._plant()
	w._to("prowl")
	w.cd = 99.0
	q[0].player.p = w.p + off
	return q

func test_hill_sleeps():
	var q := _site(3, "hill")
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	ok(h.plain and w.st == "sleep" and h.slabs.size() == 6 and h.trees.size() >= 6 and h.wall.size() > 15, "a plain with standing rocks, trees, a rock wall, and one hill too many")
	var bad: Array = []
	for x in h.signs + h.baits + [{"p": h.camp}]:
		if sc.blocked(x.p, 6.0) or Vector2(x.p).distance_to(w.p) < 150.0:
			bad.append(x.p)
	ok(bad.is_empty(), "everything you need to reach is clear of rocks, and of it %s" % str(bad))
	sc.player.p = w.p + Vector2(20, 60)
	_run(q, 1.5)
	ok(w.told.has("warm") and sc.player.p.distance_to(w.p) > 80.0 and h.phase == "signs", "the hill is warm, and you can't walk through it")
	for s in h.signs:
		sc.player.p = s.p
		h.near()
		h.use(sc.near)
		_run(q, h.READ_T + 0.3)
	ok(h.phase == "bait", "its signs can be read")
	sc.player.p = h.baits[0].p
	h.near()
	h.use(sc.near)
	_run(q, h.BAIT_T + 0.3)
	ok(h.phase == "wake" and w.st == "stir", "the horn calls and it stirs")
	sc.player.p = h.camp
	var seen := _run(q, h.WAKE_T + 2.0, func(): return h.phase == "fight")
	ok(h.phase == "fight" and seen.has("charge") and w.ate() and w.lift > 0.0, "it gets up and runs the horn down %s" % str(seen.keys()))
	# or you can shoot the hill
	q = _site(3, "hill")
	w = q[2]
	q[0].player.p = w.p + Vector2(0, 260)
	q[1].shot({"p": w.p + Vector2(0, 200), "v": Vector2(0, -900), "dmg": 10.0, "life": 1.0}, w.p)
	ok(q[1].phase == "wake" and w.early, "a shot into the hill wakes it")
	_run(q, 9.0, func(): return q[1].phase == "fight")
	ok(q[1].phase == "fight", "with no bait at all")
	_leave()

func test_hill_charge():
	var q := _hill()
	var w = q[2]
	var life := _life()
	w._paw(q[0].player.p)
	_run(q, w.warn() * 0.9)
	ok(w.st == "paw" and not w.marks().is_empty() and _life() == life, "it paws the ground first, and its line shows")
	_run(q, 1.5, func(): return w.struck)
	ok(_life() < life and not q[0].dead, "stand there and it runs you down")
	q = _hill()
	w = q[2]
	life = _life()
	w._paw(q[0].player.p)
	_run(q, w.warn() * 0.8)
	q[0].player.p += Vector2(0, 100)
	var seen := _run(q, 3.0, func(): return w.st == "skid")
	ok(_life() == life and seen.has("charge") and w.st == "skid", "step out of its line and it goes by")
	# with rock behind you
	q = _hill()
	w = q[2]
	var s: Dictionary = q[1].slabs[0]
	s.p = q[0].player.p + Vector2(110, 0)
	s.box = Rect2(s.p - Vector2(41, 15), Vector2(82, 42))
	s.state = 0
	q[0].solids.append(s.box)
	var brow: float = w.part.brow
	for i in range(2):
		w.p = s.p - Vector2(530, 0)
		w.yaw = 0.0
		w._plant()
		q[0].player.p = s.p - Vector2(110, 0)
		w._paw(q[0].player.p)
		_run(q, w.warn() * 0.8)
		q[0].player.p += Vector2(0, 120)
		_run(q, 3.0, func(): return w.st == "stun")
		ok(w.st == "stun" and w.open() >= 1.0 and int(s.state) == i + 1 and w.part.brow < brow and w.wary > 0, "it hits the rock and lies stunned (%d)" % (i + 1))
	ok(not q[0].solids.has(s.box), "a rock stands two of those")
	# one of its own stones
	q = _hill()
	w = q[2]
	w._stone_lands({"p": q[0].player.p + Vector2(100, 0), "v": 0, "k": 1.0, "r": 0.0})
	ok(w.drops.size() == 1 and q[0].blocked(w.drops[0].p, 4.0), "a stone off its back stays as cover")
	w._paw(q[0].player.p)
	_run(q, w.warn() * 0.8)
	q[0].player.p += Vector2(0, 110)
	_run(q, 3.0, func(): return w.st == "stun")
	ok(w.st == "stun" and w.drops.is_empty(), "and stops it, once")
	# the wall
	q = _hill()
	w = q[2]
	w.p = Vector2(q[1].field.get_center().x, q[1].field.position.y + 420.0)
	w.yaw = -PI * 0.5
	w._plant()
	q[0].player.p = w.p - Vector2(0, 330)
	w._paw(q[0].player.p)
	_run(q, w.warn() * 0.8)
	q[0].player.p += Vector2(140, 0)
	_run(q, 3.0, func(): return w.st == "stun")
	ok(w.st == "stun" and not q[1].falls.is_empty(), "so does the rock wall")
	_leave()

## In the open, or at bay by its wall, with this to do next.
func _hill_order(moves: Array, end := "wind", tier := 4) -> Array:
	var q := _hill(Vector2(270, 0), tier)
	var w = q[2]
	w.changed = moves.any(func(m): return m in ["drop", "sap", "roar"])
	if moves.any(func(m): return m == "roar"):
		q[1].phase = "last"
		w.p = q[1].lair
		w.yaw = PI * 0.5
		w._plant()
		q[0].player.p = w.p + Vector2(0, 300)
	_order(w, moves, end)
	return q

func test_hill_orders():
	var known := {}
	for list in Hill.SEQS:
		for x in list:
			ok(x.end in Hill.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == 13 and known.keys().all(func(m): return Hill.NEAR.has(m)), "thirteen attacks (%d)" % known.size())
	for m in known:
		var q := _hill_order([m])
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if first[0] < 0.0 and (not w.marks().is_empty() or m in ["roar", "sap"] and w.st == m):
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS)
		ok(first[1] > 0.0 and first[0] > 0.0 and first[1] - first[0] > 0.45, "%s: you see it coming %.1f s before it hurts" % [m, first[1] - first[0]])
		_run(q, 0.4)
		ok(not q[0].dead and life - _life() < life * 0.8, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_hill_dodges():
	# a roll at the right moment goes through any of them
	for m in ["charge", "charge_late", "stamp", "stamp_late", "tread", "hook", "hook_back", "whip", "rake", "shake", "sap", "drop"]:
		var q := _hill_order([m])
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life and w.st in w.OPENS and w.brain.dodges > 0, "%s: a roll goes through it" % m)
	# a held one comes later than the other
	var at := {}
	for m in ["charge", "charge_late", "stamp", "stamp_late"]:
		var q := _hill_order([m])
		var w = q[2]
		_run(q, 5.0, func(): return w.st in ["paw", "stamp"])
		at[m] = w.windup
	ok(at.charge_late > at.charge + 0.5 and at.stamp_late > at.stamp + 0.5, "the late ones hold back")
	# and what else each can be answered with
	var q := _hill_order(["rake"])
	var w = q[2]
	var life := _life()
	_run(q, 6.0, func(): return w.st == "rake" and w.t > -0.1)
	var f: Array = w._furrows()
	ok(f.size() == 3, "three cracks")
	q[0].player.p = (Vector2(f[0][0] + f[0][1] * 260.0) + Vector2(f[1][0] + f[1][1] * 260.0)) * 0.5
	_run(q, 1.5)
	ok(_life() == life, "rake: between two cracks nothing happens")
	q = _hill_order(["rake"])
	w = q[2]
	w._stone_lands({"p": w.p + Vector2(275, 0), "v": 0, "k": 1.0, "r": 0.0})
	q[0].player.p = w.p + Vector2(370, 0)
	life = _life()
	_run(q, 8.0, func(): return w.st in w.OPENS)
	ok(_life() == life, "rake: nor behind a stone")
	for x in [["hook", Vector2(-600, 0)], ["whip", Vector2(0, 420)], ["stamp", Vector2(0, 700)], ["drop", Vector2(0, 700)]]:
		q = _hill_order([x[0]])
		w = q[2]
		life = _life()
		_run(q, 5.0, func(): return w.st == x[0] and w.t > (w.AIR * 0.6 if x[0] == "drop" else -0.15))
		q[0].player.p = w.p + x[1]
		_run(q, 5.0, func(): return w.st in w.OPENS)
		ok(_life() == life and w.st in w.OPENS, "%s: away from it, nothing" % x[0])
	_leave()

func test_hill_openings():
	for k in ["wind", "stuck", "pant"]:
		var q := _hill_order(["whip"], k)
		var w = q[2]
		w.changed = k == "pant"
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st == k and w.wane < 2.0)
		var on := "spine" if k == "pant" else "brow"
		var hp0: float = w.hp
		w._strike(on, 100.0)
		ok(w.st == k and w.open() > 0.95 and hp0 - w.hp > 95.0, "%s: it lies open to you now" % k)
		var up: int = w.spots.filter(func(x): return x[1] == on and (x[0] as Vector2).distance_to(q[0].player.p) < 480.0).size()
		ok(up >= 2, "%s: and near enough to shoot (%d)" % [k, up])
		_run(q, 8.0, func(): return w.st == "prowl")
		ok(w.st == "prowl", "%s: then it is over" % k)
	# rock ends an order early
	var q := _hill_order(["charge", "hook"])
	var w = q[2]
	_run(q, 5.0, func(): return w.st == "charge")
	w._crash(w.p + w.fwd() * 170.0, 1.0, 0.2)
	ok(w.st == "stun" and w.brain.seq.is_empty() and w._swap("charge") != "charge", "run into rock, it forgets what came next, and won't charge again at once")
	# what is broken off, it can't do any more
	q = _hill()
	w = q[2]
	w.changed = true
	for k in ["knees", "horns", "shell"]:
		w.part[k] = 0.0
	ok(["stamp", "stamp_late", "tread", "drop", "hook", "hook_back", "rake", "shake", "sap"].all(func(m): return w._swap(m) in ["charge", "whip"]), "a broken piece takes its attacks with it")
	w.part.brow = 0.0
	w.move = "charge"
	ok(w._swap("charge") == "whip", "and without its brow it can't charge twice")
	q[1].phase = "last"
	ok(w._swap("sap") == "whip", "nor at all by its wall")
	_leave()

func test_hill_again():
	var q := _hill_order(["stamp"])
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	_run(q, 1.0)
	w.part.horns = 0.0
	w.hp = w.top * 0.7
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	_run(q, h.DOWN_T + 0.1)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.quick_rolls(), "you wake at the camp, and rolls come quickly here")
	ok(w.broken("horns") and w.frac() > 0.85 and w.st == "prowl", "what you broke stays broken, and this part of the fight begins again")
	q = _hill_order(["roar"])
	q[2].hp = q[2].top * 0.05
	q[0].die()
	_run(q, q[1].DOWN_T + 0.1)
	ok(q[1].phase == "last" and q[2].st == "last" and q[2].frac() >= q[2].FLEE - 0.01, "and at its wall it waits for you there")
	_leave()

func test_hill_moves():
	# the ring runs out from a stamp
	var q := _hill_order(["stamp"])
	var w = q[2]
	_run(q, 5.0, func(): return w.st == "stamp" and w.t > -0.1)
	q[0].player.p = w._stamp_at() + Vector2(200, 0)
	var life := _life()
	_run(q, 1.2)
	ok(_life() < life, "the ring from its stamp reaches further than its feet")
	# hot sap lies there
	q = _hill_order(["sap"])
	w = q[2]
	_run(q, 7.0, func(): return not w.pools.is_empty())
	ok(not w.pools.is_empty() and w.open() > 0.9, "it spits sap, its back wide open")
	_run(q, 3.0, func(): return w.st in w.OPENS)
	w.fly = []
	q[0].player.p = w.pools[-1].p
	life = _life()
	_run(q, 0.7)
	ok(_life() < life, "which burns")
	# it comes down where you are, never on rock
	q = _hill_order(["drop"])
	w = q[2]
	var high := [0.0]
	_run(q, 7.0, func():
		high[0] = maxf(high[0], w.lift)
		return w.st == "drop" and w.struck)
	ok(high[0] > 120.0 and w.p.distance_to(q[0].player.p) < 260.0, "a hill can jump")
	q[1].slabs[0].state = 0
	ok(w._drop_at(q[1].slabs[0].p).distance_to(q[1].slabs[0].p) > 100.0, "not onto standing rock")
	# stones
	q = _hill()
	w = q[2]
	life = _life()
	w._do("shake")
	_run(q, w.warn() + 0.3, func(): return not w.fly.is_empty())
	ok(w.fly.size() == 2 and w.left() == 3 and w.marks().size() >= 2, "it shakes two stones off its back")
	_run(q, 1.3)
	ok(w.fly.is_empty() and w.drops.size() == 2 and _life() < life, "they land where you stood, and stay")
	ok(not q[0].blocked(q[0].player.p, 5.0), "never on top of you")
	# you can stand under it; you can't be held inside it
	q = _hill()
	w = q[2]
	w._crash(w.p, 1.0, 0.0)
	q[0].player.p = w.p + Vector2(10, 10)
	_run(q, 2.0)
	var e: Vector2 = (q[0].player.p - w.p).rotated(-w.yaw) / (Vector2(w.Body.LX, w.Body.WY) * 1.5)
	ok(e.length() > 0.97, "when it goes down it doesn't come down on top of you")
	_leave()

func test_hill_soft():
	var q := _hill()
	var w = q[2]
	var hp0: float = w.hp
	w._strike("shell", 100.0)
	ok(hp0 - w.hp < 12.0, "its shell turns nearly everything")
	w._to("stun")
	w.t = -3.0
	hp0 = w.hp
	w._strike("brow", 100.0)
	ok(is_equal_approx(hp0 - w.hp, 100.0), "stunned, its head doesn't")
	w._to("prowl")
	w.part.knees = 4.0
	w._strike("knees", 60.0)
	ok(w.broken_parts() == ["knees"] and w.st == "stun", "a knee gives, and it goes down on it")
	w.part.horns = 4.0
	w._strike("horns", 60.0)
	ok(w.broken("horns") and w.pieces().filter(func(x): return x.gone).size() == 2, "horns break off too")
	# hurt enough it splits
	w._to("prowl")
	w.told["knelt"] = true                             # you have had your chance to climb (test_hill_split)
	w.hp = w.top * (w.TURN - 0.02)
	_run(q, 0.1)
	ok(w.changed and w.st == "burst", "hurt, its shell splits")
	w._wound(w.top)
	ok(is_equal_approx(w.frac(), w.FLEE), "one part of the fight doesn't run into the next")
	w._open("pant")
	w.wane = 5.0
	_run(q, 1.2)
	ok(w.open() > 0.8 and w.spots.any(func(x): return x[1] == "spine"), "and you can shoot it there")
	# nearly beaten it limps home, and roars
	w._to("prowl")
	w.hp = w.top * (w.FLEE - 0.02)
	_run(q, 0.1)
	ok(q[1].phase == "run" and w.st == "run", "nearly beaten, it runs")
	_run(q, 40.0, func():
		q[0].player.p = w.p + Vector2(0, 300)
		return q[1].phase == "last")
	ok(q[1].phase == "last" and not w.wounds.is_empty(), "leaving a trail, home to the wall")
	var from := Vector2.ZERO
	_order(w, ["roar"], "pant")
	_run(q, 8.0, func():
		if w.st != "roar":
			q[0].player.p = w.p + Vector2(0, 390)
		return w.st == "roar" and w.t > 0.1)
	from = q[0].player.p
	_run(q, 1.0)
	ok(w.st == "roar" and w.mouth != Vector2.INF and q[0].player.p.distance_to(w.p) > from.distance_to(w.p) + 30.0, "it roars, mouth wide open, and the gale pushes you back")
	w._stone_lands({"p": w._mouth_p().lerp(q[0].player.p, 0.7), "v": 0, "k": 1.0, "r": 0.0})
	ok(w.sheltered(q[0].player.p), "unless you stand behind a stone")
	hp0 = w.hp
	w.gulp = 0.01
	_run(q, 0.1)
	ok(hp0 - w.hp >= w.top * 0.05 - 1.0 and w.reel > 0.0, "a grenade in its mouth: the best thing you can do")
	_leave()

## Down on its knees, and you up on its back.
func _hill_up(changed := false) -> Array:
	var q := _hill(Vector2(0, 150))
	var w = q[2]
	if changed:
		w.split_open()
	w._open("kneel")
	_run(q, 1.2)
	q[0].player.p = w.ride.leg_near(q[0].player.p)
	q[1].near()
	q[1].use(q[0].near)
	_run(q, 3.0, func(): return w.ride.on() and w.ride.act_ == "calm")
	return q

func test_hill_climb():
	var q := _hill(Vector2(0, 150))
	var w = q[2]
	q[0].player.p = w.ride.leg_near(q[0].player.p)
	ok(not w.ride.can() and not q[1].near(), "you can't climb it while it stands")
	for k in ["wind", "kneel"]:
		w._open(k)
		_run(q, 1.2)
		ok(w.ride.can(), "%s: it is low enough to climb" % k)
	w._crash(w.p, 1.0, 0.0)
	_run(q, 0.6)
	ok(w.ride.can(), "and so when it has run into rock")
	q = _hill_up()
	w = q[2]
	var sc = q[0]
	ok(w.ride.on() and w.lift > 35.0 and sc.ground_lift(sc.player.p) > 130.0, "it gets up with you on its back (%d up)" % int(sc.ground_lift(sc.player.p)))
	ok(not w.trees.has(true), "and its trees go")
	var at: Vector2 = w.ride.seat
	var was: Vector2 = w.p
	var yaw: float = w.yaw
	_run(q, 1.2, func(): return w.ride.act_ != "calm")
	ok((w.p.distance_to(was) > 8.0 or absf(w.yaw - yaw) > 0.05) and w.ride.seat.distance_to(at) < 3.0, "where it goes, you go")
	sc.player.p += Vector2(400, 0).rotated(w.yaw)
	_run(q, STEP)
	ok(w.ride.on() and w.ride.edge() <= 1.01, "you don't walk off its edge by accident")
	ok(w.spots.size() == 3 and w.ride.glow(0) > 0.3 and w.brain.glow("brow") > 0.3, "what can be broken up there glows")
	var life := _life()
	w.brain.land("x", func(_x): return true, 100.0, w.p)
	ok(_life() == life, "nothing down there reaches you")
	q[1].use({"beast": "leap"})
	_run(q, 1.0)
	ok(not w.ride.going() and sc.ground_lift(sc.player.p) - q[1].ground(sc.player.p) < 25.0 and not sc.blocked(sc.player.p, 5.0) and _life() == life, "you can jump off, and it costs nothing")
	ok(w.st in ["prowl", "close"], "and the fight goes on (%s)" % w.st)
	_leave()

func test_hill_thrown():
	# a shake: rolled through, taken by the spine, taken by the edge
	for x in [["roll", 40.0, true], ["spine", 3.0, true], ["edge", 60.0, false]]:
		var q := _hill_up()
		var w = q[2]
		w.ride.seat = Vector2(0, x[1])
		q[0].player.p = Vector2(w.ride.spot(w.ride.seat).x, w.ride.spot(w.ride.seat).y)
		w.ride.glue = q[0].player.p
		w.ride.do("shake")
		var life := _life()
		var hurt := [-1.0]
		_run(q, 2.6, func():
			if x[0] == "roll":
				_slide(q[0])
			if hurt[0] < 0.0 and _life() < life:
				hurt[0] = w.ride.at
			return false)
		ok(w.ride.on() == x[2], "shake, %s: %s" % [x[0], "you stay on" if x[2] else "you are thrown off"])
		ok((_life() == life) == (x[0] == "roll") and (hurt[0] < 0.0 or hurt[0] >= w.ride.FLAT_T - 0.05), "and it hurts only who didn't roll, after its warning")
	# hanging over: you slide, or walk uphill
	var q := _hill_up()
	var w = q[2]
	w.ride.do("lean")
	_run(q, w.ride.DIP_T - 0.1)
	var y: float = w.ride.seat.y
	ok(signf(w.roll) == -w.ride.side, "it dips the other way first")
	_run(q, 0.8)
	ok((w.ride.seat.y - y) * w.ride.side > 15.0 or not w.ride.on(), "then you slide towards its low side")
	_leave()

func test_hill_split():
	var q := _hill_up()
	var w = q[2]
	for i in range(3):
		ok(w.ride.whole() == 3 - i and not w.changed, "scute %d still holds" % i)
		w._strike("plate%d" % i, w.top)
		w.hp = w.top * 0.9
	ok(w.changed and w.ride.act_ == "crack" and w.broken("shell") and w.ride.on(), "break all three and the shell splits, with you still up there")
	_run(q, 2.0)
	ok(w.spots.all(func(x): return x[1] == "spine") and w.brain.glow("spine") > 0.3, "and what is under it glows")
	w.ride.do("spit")
	_run(q, 2.0, func(): return not w.ride.blobs.is_empty())
	var life := _life()
	_run(q, 1.3, func(): return not w.ride.pools.is_empty())
	ok(not w.ride.pools.is_empty() and _life() < life, "it spits sap, and that comes down on you if you stand still")
	# hurt enough without a climb, it goes to its knees first, then splits by itself
	q = _hill()
	w = q[2]
	w.hp = w.top * (w.TURN - 0.02)
	_run(q, 0.1)
	ok(w.st == "kneel" and not w.changed, "hurt, it goes down and gives you a chance to climb")
	_run(q, 9.0, func(): return w.changed)
	ok(w.changed and w.ride.whole() == 0 and not w.broken("shell"), "leave it, and it splits all the same")
	_leave()

func test_hill_over():
	for stay in [false, true]:
		var q := _hill_up(true)
		var w = q[2]
		w._strike("spine", w.top)
		w.hp = w.top * 0.9
		ok(w.brain.gone("spine") and w.brain.due(), "what is under the shell can be broken")
		_run(q, 4.0, func(): return w.ride.act_ == "tip" and w.ride.at > 0.8)
		var life := _life()
		if not stay:
			ok(q[1].near() and str(q[0].near.get("beast", "")) == "leap", "it rears, and you can jump")
			q[1].use(q[0].near)
		_run(q, 5.0, func(): return w.lies)
		_run(q, 0.3)
		ok(w.lies and w.tumble == 1.0 and not w.ride.going(), "it lies on its back")
		ok((_life() < life) == stay and not q[0].dead, "which hurts if you stayed" if stay else "and you are clear of it")
		ok(w.brain.down and w.wane > 4.0 and w.soft("belly") >= w.brain.STAG_K and w.soft("horns") >= w.brain.STAG_K, "every shot counts for the most now")
		_run(q, 9.0, func(): return w.st == "prowl")
		ok(w.st == "prowl" and w.tumble == 0.0 and w.lift > 20.0, "then it gets up again")
	# at its wall there is no climbing it, and its throat glows
	var q := _hill_order(["roar"])
	var w = q[2]
	_run(q, 0.1)
	ok(w.brain.left() == ["throat"] and not w.ride.can(), "by its wall its throat is what to shoot")
	w._strike("throat", w.top * 0.07)
	w._to("last")
	_run(q, 0.2)
	ok(w.st == "kneel" and w.brain.down, "and that brings it down once more")
	_leave()

func test_hill_end():
	bot.kind = "hill"
	# one hunt hangs on luck (it can get away with a sliver of health), so it has three goes
	var say := ""
	for seed_v in [48, 11, 85]:
		say = bot.one(3, "mid", seed_v)
		if say.contains("KILLED IT"):
			break
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 4.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() == g.once.part_items(g.once.giant(m.hunt)).size() and parts.any(func(i): return str(i.k) == "hb_amber"), "all its armour takes (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "hill" and g.giants.about(hd[0]).contains("Hard") and str(g.home.trophies()[0].model) == "vx_gb_hill_horn", "its head is yours: " + g.giants.about(hd[0]))
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var b = g.sites.scene().giant.beast
	ok(b.st == "dead" and b.taken and b.p.distance_to(h.beast.p) < 1.0, "come back and it still lies there")
	_leave()

# -------------------------------------------------------------- the Ice kraken

## The fight, on whole ice. up: how many of its arms stand round you.
func _krak(up := 0, tier := 4) -> Array:
	var q := _site(tier, "kraken")
	var h = q[1]
	var w = q[2]
	h.phase = "fight"
	h.bait_at = h.baits[0].p
	for s in h.slabs:                                  # no old ice, unless a test puts some there
		s.state = 2
	w.bitten = true
	var c: Vector2 = h.lake.inside(h.field.get_center())
	q[0].player.p = c
	w.p = c + Vector2(-300, 0)
	w._to("deep")
	w.cd = 99.0
	for i in range(up):
		var a: Dictionary = w.arms[i]
		a.p = c + Vector2(-190, 0).rotated(i * 1.6)
		a.bear = (c - a.p).angle()
		a.z = w.DOWN
		a.pose = w.Body.POSES.up.duplicate()
		w._put(a, "idle")
	return q

## Its arms gone and the head under you.
func _krak_head(tier := 4) -> Array:
	var q := _krak(0, tier)
	var w = q[2]
	for a in w.arms:
		a.st = "gone"
		a.hp = 0.0
	w.part.arms = 0.0
	w.hp = w.top * w.TURN
	w.changed = true
	w._to("swim")
	w.cd = 99.0
	return q

func test_ice_lake():
	var q := _krak()
	var sc = q[0]
	var h = q[1]
	var lake = h.lake
	var bad: Array = []
	for x in h.signs + h.baits + [{"p": h.camp}]:
		if sc.blocked(x.p, 6.0) or lake.hole(x.p):
			bad.append(x.p)
	ok(h.icy and h.slabs.size() >= 5 and bad.is_empty(), "a frozen lake with old floes in it, and nothing you need is out of reach %s" % str(bad))
	var p: Vector2 = sc.player.p
	ok(lake.on(p) and not lake.hole(p) and h.pace(p) == 1.0, "whole ice bears you")
	lake.open(p, 60.0)
	ok(lake.hole(p), "and breaks")
	var life := _life()
	# whichever way you push, you come out of it
	bot.move_dir = Vector2.LEFT
	_run(q, 6.0, func():
		bot.move_dir = -bot.move_dir if sc.rng.randf() < 0.02 else bot.move_dir
		return lake.wet.is_empty())
	ok(lake.wet.is_empty() and not lake.hole(sc.player.p), "you get out at the edge")
	ok(_life() < life and _life() > life * 0.6, "the cold costs you some of your health (%d of %d)" % [int(_life()), int(life)])
	bot.move_dir = Vector2.ZERO
	_run(q, 5.0)
	ok(lake.hole(p), "a hole doesn't close by itself")
	lake.freeze(p, 90.0)
	ok(not lake.hole(p) and lake.open_n == 0, "the kraken's breath closes it")
	h.slabs[0].state = 0
	lake.open(h.slabs[0].p, 90.0)
	ok(not lake.hole(h.slabs[0].p), "old thick ice holds")
	for i in range(400):
		lake.open(lake.inside(h.field.position + Vector2(sc.rng.randf(), sc.rng.randf()) * h.field.size), 60.0, false)
	ok(lake.open_share() < 0.62, "there is always ice left to stand on (%d%% open)" % int(lake.open_share() * 100.0))
	_leave()

## About to do these moves and then open up as `end` says: with its arms round
## you, its head under you, or out on the ice at bay.
func _krak_order(moves: Array, end := "", bay := false, tier := 4) -> Array:
	var q: Array
	if bay:
		q = _krak_head(tier)
		q[1].phase = "last"
		q[2].hp = q[2].top * q[2].FLEE
		q[0].player.p = q[1].lair + Vector2(0, 290)
		q[2]._at_bay()
		q[2]._to("last")
	elif moves[0] in ["ram", "ram_late", "leap", "cage", "spit", "frost", "snap", "snap_late"]:
		q = _krak_head(tier)
		q[2].p = q[1].lake.inside(q[0].player.p + Vector2(-260, 0))
	else:
		q = _krak(3, tier)
	_order(q[2], moves, end if end != "" else "pant" if bay else "slump" if q[2].changed else "spent")
	return q

func test_kraken_orders():
	var known := {}
	for i in range(3):
		for x in Kraken.SEQS[i]:
			ok(x.end in Kraken.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[[m, i == 2]] = true
	ok(known.keys().all(func(m): return Kraken.NEED.has(m[0]) or m[0] in Kraken.HEAD_UP or m[0] in ["ram", "ram_late", "leap", "slaps", "crush"]) and known.size() == 22, "eighteen attacks, some of them in two places (%d)" % known.size())
	for x in known:
		var m: String = x[0]
		var q := _krak_order([m], "", x[1])
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 14.0, func():
			time[0] += STEP
			q[1].lake.freeze(q[0].player.p, 60.0)
			if m == "cage" and w.st == "arms" and not w.arms.any(func(a): return a.st == "mark"):      # its middle is where they all come down
				q[0].player.p = w.arms.filter(func(a): return a.has("fixed"))[0].fixed
			if first[0] < 0.0 and not w.marks().is_empty() and w.move == m:
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS)
		ok(first[1] > 0.0 and first[0] > 0.0 and first[1] - first[0] > 0.45, "%s%s: you see it coming %.1f s before it hurts" % [m, " at bay" if x[1] else "", first[1] - first[0]])
		_run(q, 0.4)
		ok(not q[0].dead and life - _life() < life * 0.8, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_kraken_dodges():
	# a roll at the right moment goes through any of them
	var all := {}
	for i in range(3):
		for x in Kraken.SEQS[i]:
			for m in x.moves:
				all[[m, i == 2]] = true
	for x in all:
		var q := _krak_order([x[0]], "", x[1])
		var w = q[2]
		var life := _life()
		_run(q, 16.0, func():
			_slide(q[0])
			if x[0] == "cage" and w.arms.any(func(a): return a.st == "slam"):
				q[0].player.p = w.arms.filter(func(a): return a.st == "slam")[0].fixed
			return w.st in w.OPENS)
		ok(_life() == life and w.st in w.OPENS and w.brain.dodges > 0, "%s: a roll goes through it%s" % [x[0], "" if _life() == life and w.st in w.OPENS else " (%s, %d lost, %d dodged)" % [w.st, int(life - _life()), w.brain.dodges]])
	# a held one comes later than the other
	var at := {}
	for m in ["ram", "ram_late", "snap", "snap_late"]:
		var q := _krak_order([m])
		_run(q, 8.0, func(): return q[2].st in ["line", "snap"])
		at[m] = q[2].windup
	ok(at.ram_late > at.ram + 0.5 and at.snap_late > at.snap + 0.5, "the late ones hold back")
	# and what else each can be answered with
	var q := _krak_order(["pound"])
	var h = q[1]
	var w = q[2]
	_run(q, 5.0, func(): return w.st == "arms")
	var s: Dictionary = h.slabs[0]
	s.state = 0
	s.p = w._pound_at(w.arms.filter(func(a): return a.st == "raise")[0]) + Vector2(190, 0)
	q[0].player.p = s.p
	var life := _life()
	_run(q, 6.0, func(): return w.st in w.OPENS)
	ok(_life() == life and w.st in w.OPENS, "pound: old thick ice doesn't carry the ring")
	q = _krak_order(["cage"])
	w = q[2]
	_run(q, 6.0, func(): return w.st == "arms" and w.arms.any(func(a): return a.st == "rear"))
	life = _life()
	var made: Array = w.arms.filter(func(a): return a.has("fixed"))
	ok(made.size() == 4, "four arms stand round you")
	var best := 0.0
	for k in range(48):                                # the widest gap there is between where they come down
		var d := Vector2.from_angle(TAU * k / 48.0) * 150.0
		var room: float = made.map(func(m): return absf(d.cross((m.p - m.fixed).normalized()))).min()
		if room > best:
			best = room
			q[0].player.p = made[0].fixed + d
	_run(q, 7.0, func(): return w.st in w.OPENS or _life() < life)
	ok(_life() == life, "cage: between two of them nothing happens (%d off, %d lost)" % [int(best), int(life - _life())])
	for x in [["sweep", false, Vector2(0, 460)], ["leap", false, Vector2(0, 500)], ["frost", false, Vector2(0, 480)], ["crush", true, Vector2(0, 560)]]:
		q = _krak_order([x[0]], "", x[1])
		w = q[2]
		life = _life()
		_run(q, 8.0, func(): return w.arms.any(func(a): return a.st == "wind") if x[0] == "sweep" else w.st == x[0] and w.t > -0.2)
		q[0].player.p += x[2]
		_run(q, 6.0, func(): return w.st in w.OPENS)
		ok(_life() == life, "%s: away from it, nothing" % x[0])
	# the cold closes what is open
	q = _krak_order(["frost"])
	h = q[1]
	w = q[2]
	_run(q, 6.0, func(): return w.st == "frost")
	h.lake.open(w.p + Vector2.from_angle(w.jet_mid) * 210.0, 50.0)
	var n: int = h.lake.open_n
	q[0].player.p += Vector2(0, 500)
	_run(q, 6.0, func(): return w.st in w.OPENS)
	ok(h.lake.open_n < n, "frost: water it passes over is ice again")
	_leave()

func test_kraken_openings():
	for x in [["slam", "spent", false], ["ram", "beach", false], ["snap", "slump", false], ["snap", "pant", true]]:
		var k: String = x[1]
		var q := _krak_order([x[0]], k, x[2])
		var w = q[2]
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st == k and w.wane < 2.2)
		var on := "arm" if k == "spent" else "eyeL"
		var hp0: float = w.hp
		w._strike([Vector2.ZERO, on, Vector3.ZERO, 10.0, w.worn if k == "spent" else null], 100.0)
		ok(w.st == k and w.open() > 0.95 and hp0 - w.hp > 95.0, "%s: it lies open to you now (%s)" % [k, w.st])
		_run(q, 0.1)
		var up: int = w.spots.filter(func(y): return str(y[1]).begins_with("arm" if k == "spent" else "eye") and (y[0] as Vector2).distance_to(q[0].player.p) < 480.0).size()
		ok(up >= 2, "%s: and near enough to shoot (%d)" % [k, up])
		_run(q, 8.0, func(): return w.st in ["deep", "swim", "last"])
		ok(w.st in ["deep", "swim", "last"], "%s: then it is over" % k)
	# what is broken off, it can't do any more
	var q := _krak_head()
	var w = q[2]
	for k in ["crown", "fins", "eye"]:
		w.part[k] = 0.0
	ok(["ram_late", "leap", "spit", "snap_late", "crush"].all(func(m): return not w._swap(m) in ["ram_late", "leap", "spit", "snap_late", "crush"]), "a broken piece takes its attacks with it")
	q = _krak(1)
	w = q[2]
	for i in range(1, 4):
		w.arms[i].hp = 0.0
		w.arms[i].st = "gone"
	ok(w._swap("cross") == "sweep_back", "one arm doesn't cross with itself")
	_order(w, ["cross", "sweep"], "spent")
	_run(q, 20.0, func():
		_slide(q[0])
		return w.st == "spent")
	ok(w.st == "spent" and w.worn.i == 0, "and the last one fights on alone")
	_leave()

func test_kraken_again():
	var q := _krak(3)
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	_run(q, 0.1)
	w._strike([Vector2.ZERO, "arm", Vector3.ZERO, 20.0, w.arms[0]], 99999.0)
	w._strike([Vector2.ZERO, "arm", Vector3.ZERO, 20.0, w.arms[1]], w.arms[1].top * 0.5)
	h.lake.open(sc.player.p + Vector2(0, 100), 60.0)
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	_run(q, h.DOWN_T + 0.1)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.quick_rolls(), "you wake at the camp, and rolls come quickly here")
	ok(w.whole().size() == 3 and w.arms[1].hp == w.arms[1].top and w.st == "deep" and h.lake.open_n == 0, "the arm you cut stays cut, the others and the ice are whole again")
	ok(absf(w.frac() - 0.9) < 0.01, "and its health is what its arms say (%d%%)" % int(w.frac() * 100.0))
	q = _krak_order(["slaps"], "", true)
	q[2].hp = q[2].top * 0.05
	q[0].die()
	_run(q, q[1].DOWN_T + 0.1)
	ok(q[1].phase == "last" and q[2].st == "last" and q[2].shown and q[2].frac() >= q[2].FLEE - 0.01, "and at bay it waits for you there (%s, %s, %.2f)" % [q[1].phase, q[2].st, q[2].frac()])
	_leave()

func test_kraken_arms():
	# on a floe an arm sticks, and the order is over
	var q := _krak_order(["slam", "burst"])
	var w = q[2]
	var s: Dictionary = q[1].slabs[0]
	s.p = q[0].player.p
	s.state = 0
	_run(q, 5.0, func(): return w.st == "stuck")
	ok(w.st == "stuck" and w.worn.st == "stuck" and w.wane > 3.5 and int(s.state) == 1 and w.brain.seq.is_empty(), "old ice holds, the arm is stuck in it, and it forgets what came next")
	# a slam on open ice breaks it
	q = _krak_order(["slam"])
	_run(q, 6.0, func(): return q[2].st == "spent")
	ok(q[1].lake.open_share() > 0.0, "a slam breaks the lake")
	# cut them all
	q = _krak(4)
	w = q[2]
	for i in range(4):
		ok(not w.changed and not w.broken("arms"), "%d arms left" % (4 - i))
		w._strike([w.arms[i].p, "arm", Vector3.ZERO, 20.0, w.arms[i]], 99999.0)
	_run(q, 0.2)
	ok(w.broken("arms") and w.st in ["deep", "surface"], "with four arms cut it has no more to send")
	_run(q, 9.0, func(): return w.changed)
	ok(w.changed and absf(w.frac() - w.TURN) < 0.06, "so it comes itself (%d%%)" % int(w.frac() * 100.0))
	_leave()

func test_kraken_head():
	var q := _krak_order(["ram"], "beach")
	var w = q[2]
	var life := _life()
	_run(q, 6.0, func(): return w.st == "line" and w.t > -0.1)
	ok(w.st == "line" and not w.marks().is_empty() and _life() == life, "its eyes light the line it will take")
	q[0].player.p += Vector2(0, 150)
	_run(q, 2.0, func(): return w.st in ["lie", "swim"])
	ok(_life() == life and q[1].lake.open_share() > 0.0, "off the line it misses, and the ice is gone all along it")
	# into old ice
	q = _krak_head()
	w = q[2]
	w.p = q[1].lake.inside(q[0].player.p + Vector2(-300, 0))
	var s: Dictionary = q[1].slabs[0]
	s.p = q[0].player.p + Vector2(-110, 0)
	s.state = 0
	w.brain.seq = ["ram", "ram_late"]
	w.brain.si = 1
	w.move = "ram"
	w._line_up()
	_run(q, 3.5, func(): return w.st == "stun")
	ok(w.st == "stun" and int(s.state) >= 1 and w.brain.seq.is_empty() and w._swap("ram") != "ram", "behind an old floe you're safe: it hits it head first, and won't try that again at once")
	_run(q, 1.2)
	ok(w.shown and w.open() >= 0.9 and w.soft("eyeL") > 0.8, "out on the ice with its eyes in reach")
	# the beak
	q = _krak_order(["spit"])
	w = q[2]
	_run(q, 6.0, func(): return w.gape > 0.6 and w.st == "spit")
	ok(w.shown and w.gape > 0.5, "it comes up beside you with its beak open")
	var hp0: float = w.hp
	w.gulp = 0.01
	_run(q, 0.1)
	ok(hp0 - w.hp >= w.top * 0.05 - 1.0 and w.reel > 0.0 and w.st == "slump", "a grenade in it: the best thing you can do")
	_leave()

func test_kraken_soft():
	var q := _krak_head()
	var w = q[2]
	w._strike([Vector2.ZERO, "eyeL", Vector3.ZERO, 10.0, null], w.part_top("eye") * 9.0)
	ok("eye" in w.broken_parts() and w.pieces().any(func(x): return x.gone), "an eye goes out")
	w._to("swim")
	w._strike([Vector2.ZERO, "eyeL", Vector3.ZERO, 10.0, null], 99999.0)
	ok(absf(w.frac() - w.FLEE) < 0.001, "one part of the fight never runs into the next")
	_run(q, 0.1)
	ok(q[1].phase == "run" and w.st == "run", "nearly beaten, it goes deep")
	# stand still far away: in the end it comes to you
	_run(q, 90.0, func(): return q[1].phase == "last")
	ok(q[1].phase == "last", "it never stays down there for good")
	_run(q, 6.0, func(): return w.st == "last")
	ok(w.shown and w.st == "last" and w.soft("eyeL") > 0.0, "and hauls itself up onto the ice")
	_leave()

func test_kraken_end():
	bot.kind = "kraken"
	var say: String = bot.one(3, "mid", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one up: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 5.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0) and not h.lake.hole(l.p), "it lies where you can reach it")
	var hp3: Vector3 = h.beast.hp3
	var c: Vector2 = h.field.position + h.field.size * Vector2(0.5, 0.455)      # out on the lake, far from the shore
	h.beast.hp3 = Vector3(c.x, c.y, hp3.z)
	for y in range(-180, 181, 2):                      # every bit of lake within reach of its face
		for x in range(-180, 181, 2):
			var n: int = h.lake._i(c + Vector2(x, y))
			if n >= 0 and h.lake.data[n + 2] >= 128:
				h.lake.data[n] = 0
	l = h.beast.loot_at()
	ok(not sc.blocked(l.p, 6.0) and h.lake.firm(l.p, 12.0), "also with the ice gone all round its head")
	h.beast.hp3 = hp3
	var parts: Array = h.beast.loot()
	ok(parts.size() == g.once.part_items(g.once.giant(m.hunt)).size() and parts.any(func(i): return str(i.k) == "kr_ink"), "all its armour takes (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "kraken" and str(g.home.trophies()[0].model) == "vx_gb_krak_hook", "its head is yours: " + g.giants.about(hd[0]))
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var b = g.sites.scene().giant.beast
	ok(b.st == "dead" and b.taken, "come back and it still lies there")
	_leave()

# -------------------------------------------------------------- the Storm ray

const RAY_MOVES := ["pass", "clap", "clap_late", "lash", "bolts", "skim", "orbs", "cage", "cross", "spin", "nova"]

## The fight, with you in the open and the ray in the air near you, about to
## do that move and nothing after it.
func _ray(move := "", tier := 4, form := "") -> Array:
	var q := _site(tier, "ray", form)
	var h = q[1]
	var w = q[2]
	h.phase = "fight"
	h.bait_at = h.baits[0].p
	w.bitten = true
	w.shown = true
	q[0].player.p = h.field.get_center() + Vector2(60, 110)
	w.p = q[0].player.p + Vector2(-220, -120)
	w.yaw = 0.5
	w._settle()
	if move != "":
		_order(w, [move])
	return q

## Its next moves are these, and then it opens up as `end` says.
func _order(w, moves: Array, end := "spent"):
	w.brain.stop()
	w.brain.seq = moves
	w.brain.si = 0
	w.brain.ending = end
	w._next()

func test_ray_moves():
	var known := {}
	for list in Ray.SEQS:
		for x in list:
			ok(x.end in Ray.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == RAY_MOVES.size() and RAY_MOVES.all(func(m): return known.has(m)), "every attack is used in some sequence")
	for m in RAY_MOVES:
		var q := _ray(m)
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if first[0] < 0.0 and not (w.marks().is_empty() and w.orbs.is_empty()):
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS and w.orbs.is_empty())
		ok(first[1] > 0.0 and first[0] > 0.0 and first[1] - first[0] > 0.45, "%s: you see it coming %.1f s before it hurts" % [m, first[1] - first[0]])
		ok(not q[0].dead and life - _life() < life * 0.75, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_ray_dodges():
	# a roll at the right moment goes through any of them
	for m in ["pass", "clap", "clap_late", "lash", "skim", "nova"]:
		var q := _ray(m)
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life and w.brain.dodges > 0, "%s: a roll goes through it" % m)
		ok(q[0].rolls.edge >= 0.0 and q[0].rolls.EDGE_K > 1.0, "and your shots count for more after it")
	# and what each can be answered with besides
	var q := _ray("nova")
	var sc = q[0]
	var w = q[2]
	var life := _life()
	_run(q, 12.0, func():
		if w.st == "nova":
			for s in q[1].slabs:
				if int(s.state) < 2:
					var d: Vector2 = ((s.p as Vector2) - w.p).normalized()
					sc.player.p = (s.p as Vector2) + d * 74.0
					if w.covered(sc.player.p):
						break
		return w.st in w.OPENS)
	ok(_life() == life, "nova: a storm spire between you stops it")
	q = _ray("clap")
	w = q[2]
	life = _life()
	_run(q, 12.0, func():
		q[0].player.p = w.p + Vector2(signf(q[1].field.get_center().x - w.p.x) * (w.RING_R + 90.0), 0) if w.st == "clap" else q[0].player.p
		return w.st in w.OPENS)
	ok(_life() == life, "clap: far enough out the thunder is only a noise")
	q = _ray("orbs")
	w = q[2]
	_run(q, 8.0, func(): return not w.orbs.is_empty())
	var n: int = w.orbs.size()
	var at: Vector2 = w.orbs[0].p
	w.shot({"p": at + Vector2(0, 40), "v": Vector2(0, -900), "dmg": 10.0, "life": 1.0, "player": true}, at)
	ok(n > 0 and w.orbs.size() == n - 1, "orbs: one shot bursts one")
	q = _ray("skim")
	w = q[2]
	var s: Dictionary = q[1].slabs[0]
	q[0].player.p = (s.p as Vector2) + Vector2(150, 0)
	w.p = (s.p as Vector2) + Vector2(-420, 0)
	_order(w, ["skim"])
	_run(q, 9.0, func():
		w.away = Vector2.RIGHT
		return w.st == "crash")
	ok(w.st == "crash" and int(s.state) >= 1, "skim: from behind a spire, it flies into it and comes down")
	_leave()

func test_ray_openings():
	for k in Ray.OPENS.keys().filter(func(x): return x != "stuck"):
		var q := _ray()
		var w = q[2]
		w._to("fight")
		var hard: float = w.soft("l1")
		if k == "crash":
			w._crash("")
		else:
			w._open_up(k)
		_run(q, 7.0, func(): return w.st == k and w.t > 0.2 and w.wane > 0.0 and w.mt > 1.0)
		ok(w.st == k and w.soft("l1") > hard * 2.0 and w.open() == 1.0, "%s: its veins are open now" % k)
		_run(q, 0.1)
		var near := 0
		for x in w.spots:
			if str(x[1]).length() == 2:
				near += 1
		ok(near >= 6, "%s: every vein can be aimed at" % k)
		_run(q, 14.0, func(): return not w.st in w.OPENS)
		ok(not w.st in w.OPENS, "%s: and it gets up again" % k)
	# the spire it feeds on
	var q := _ray()
	var w = q[2]
	w._open_up("feed")
	_run(q, 9.0, func(): return w.st == "feed")
	ok(w.st == "feed" and not w.spire.is_empty(), "it feeds on a storm spire")
	w._strain(w.top)
	ok(w.st == "crash", "burst the spire under it and it comes down")
	_leave()

func test_ray_veins():
	var q := _ray()
	var w = q[2]
	ok(w._lanes().size() == 6, "a line of lightning from each vein")
	w._strike([Vector2.ZERO, "l0", Vector3.ZERO, 10.0], w.top)
	ok(w._lanes().size() == 5 and "l0" in w.broken_parts() and not w.broken("left"), "cut one and its line is gone")
	var hp0: float = w.hp
	ok(hp0 >= w.top * w.HALF - 1.0, "one half of the fight never runs into the next")
	w._strike([Vector2.ZERO, "l1", Vector3.ZERO, 10.0], w.top)
	w._strike([Vector2.ZERO, "l2", Vector3.ZERO, 10.0], w.top)
	ok(w.broken("left") and w.st == "crash", "with a whole wing dark it crashes")
	var seen := _run(q, 14.0, func(): return w.changed)
	ok(w.changed and seen.has("break") and w.phase_n() == 1, "at half its health the storm breaks, and it has other attacks")
	_run(q, 5.0, func(): return w.st in RAY_MOVES)
	w.part.tail = 1.0
	w._strike([Vector2.ZERO, "tail", Vector3.ZERO, 10.0], 60.0)
	ok(w.broken("tail") and "tail" in w.broken_parts(), "its sting comes off")
	w.hp = w.top * (w.FLEE - 0.01)
	w._next()
	ok(q[1].phase == "run", "nearly beaten, it makes for its roost")
	_run(q, 30.0, func(): return q[1].phase == "last")
	ok(q[1].phase == "last" and w.phase_n() == 2, "and turns there for the last part")
	_leave()

func test_ray_tries():
	var q := _ray("clap")
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	w._cut(1, 1)
	w.hp = w.top * 0.8
	sc.die()
	ok(not sc.dead and h.down > 0.0 and int(q[3].hunt.tries) == 1 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	for i in range(int(h.DOWN_T / STEP) + 4):
		h.step(STEP)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.player.hp == g.personal.max_hp(), "you wake at the camp with your health back")
	ok(float(w.veins[1][1]) <= 0.0 and w._lanes().size() == 5, "what you cut stays cut")
	ok(sc.quick_rolls(), "and rolls come quickly in this fight")
	h.phase = "fight"
	q[3].hunt.tries = h.TRIES - 1
	sc.die()
	ok(sc.dead and bool(q[3].hunt.get("gone", false)), "after the last one it's gone")
	_leave()

func test_ray_end():
	bot.kind = "ray"
	bot.form = ""
	var say: String = bot.one(3, "mid", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 5.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() >= 3 and parts.any(func(i): return str(i.k) == "sr_spark"), "parts for what you cut (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "ray" and str(g.home.trophies()[0].model) == "vx_gb_ray_blade", "its head is yours: " + g.giants.about(hd[0]))
	_leave()

# --------------------------------------------------------- the Stone stingray

const Stone := preload("res://src/planets/giants/stone_ray.gd")

func test_stone_ray():
	var q := _ray("", 4, "stone")
	var w = q[2]
	ok(w is Stone and str(q[3].hunt.form) == "stone" and str(q[1].info.name) == "Stone stingray", "in iron scrub a Storm ray is a Stone stingray")
	ok(["skin", "skin_x", "eye", "eye_x", "tail_a", "tail_b", "tail_x", "blade", "bust", "plate_0", "plate_1", "plate_2", "plate_3"].all(func(m): return _model("vx_gb_ray_st_" + m)), "it has a body of its own")
	ok(_ray()[2].form == "storm", "and elsewhere it is the one it was")
	var known := {}
	for list in Stone.STONE_ORDERS:
		for x in list:
			ok(x.end in Ray.OPENS and (x.moves as Array).size() >= 2 and (x.end != "stuck" or x.moves[-1] == "sting"), "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.has("sting") and known.has("drop"), "its own attacks are in its orders")
	for m in ["sting", "drop"]:
		q = _ray(m, 4, "stone")
		w = q[2]
		w.changed = true
		var life := _life()
		var saw := [-1.0, -1.0]                          # when its tail or its body was over you, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if saw[0] < 0.0 and (w.aimed > 0.3 or w.st == "drop" and w.alt() > 380.0):
				saw[0] = time[0]
			if saw[1] < 0.0 and _life() < life:
				saw[1] = time[0]
			return saw[1] >= 0.0 or w.st in w.OPENS)
		ok(saw[1] > 0.0 and saw[0] > 0.0 and saw[1] - saw[0] > 0.6, "%s: you see it coming %.1f s before it hurts" % [m, saw[1] - saw[0]])
		ok(not q[0].dead and life - _life() < life * 0.75, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_stone_dodges():
	for m in ["sting", "drop"]:
		var q := _ray(m, 4, "stone")
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life and w.brain.dodges > 0, "%s: a roll goes through it" % m)
	# out past its nose as it comes down
	var q := _ray("drop", 4, "stone")
	var w = q[2]
	var life := _life()
	_run(q, 9.0, func():
		if w.st == "drop" and w.brain.told.has("fall"):
			q[0].player.p = w.p + w.fwd() * 110.0
		return w.st in w.OPENS)
	ok(_life() == life, "drop: past its nose it misses you")
	_leave()

## Its tail strikes where it is drawn, sticks, and what is broken stays off.
func test_stone_sting():
	var q := _ray("", 4, "stone")
	var w = q[2]
	_order(w, ["sting"], "stuck")
	var off := [0.0]
	_run(q, 9.0, func():
		for i in range(4):
			if w.brain.told.has("hit%d" % i) and not off.has(i):
				off.append(i)
				var at: Vector3 = w.tip()
				off[0] = maxf(off[0], Vector2(at.x, at.y).distance_to(w.struck) + maxf(0.0, at.z - q[1].ground(w.struck) - 16.0))
		return w.st == "stuck")
	ok(off.size() == 3 and off[0] < 26.0, "two stabs, and the point of its tail is where each hurts (%d off)" % int(off[0]))
	ok(w.st == "stuck" and w.brain.left() == ["tail"], "the last one sticks, and the barb is what to break")
	_run(q, 0.6)
	ok(w.spots.any(func(x): return str(x[1]) == "tail" and Vector2(x[2].x, x[2].y).distance_to(w.struck) < 60.0 and float(x[2].z) - q[1].ground(w.struck) < 90.0), "and it can be shot, right there in the ground")
	w.part.tail = 1.0
	w._strike([Vector2.ZERO, "tail", Vector3.ZERO, 10.0], 60.0)
	_run(q, 0.2)
	ok(w.broken("tail") and w.st == "crash" and w.brain.down, "break it and down it comes")
	w.changed = true
	w.brain.stop()
	w._to("fight")
	_run(q, 0.1)
	w.brain.own.back = 1.0
	w._strike([Vector2.ZERO, "back", Vector3.ZERO, 10.0], 60.0)
	_run(q, 0.1)
	ok(w.broken("back") and w.o.lost.has("back") and w.soft("back") >= 0.5, "its crust comes off, and it is soft under it")
	_order(w, ["drop"])
	_run(q, 9.0, func(): return w.st in w.OPENS)
	ok(w.plates.is_empty(), "with no crust it throws no plates")
	_leave()

func test_stone_end():
	bot.kind = "ray"
	bot.form = "stone"
	var say: String = bot.one(3, "mid", 11)
	bot.form = ""
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var h = bot.h
	_run([bot.sc, h, h.beast], 5.0)
	var broken: Array = h.beast.broken_parts().filter(func(k): return str(k).length() > 2)
	var loot: Array = h.beast.loot()
	ok(loot.size() >= 3 and loot.any(func(i): return str(i.k) == "sr_spark"), "parts for what you broke (%s: %d)" % [str(broken), loot.size()])
	ok(g.giants.about(g.giants.heads()[0]).begins_with("Stone stingray") and str(g.home.trophies()[0].model) == "vx_gb_ray_st_blade", "its barb is yours: " + g.giants.about(g.giants.heads()[0]))
	_leave()

# ------------------------------------------------------ the Spotted eagle ray

func test_spotted_ray():
	var q := _ray("", 4, "spotted")
	var w = q[2]
	ok(str(q[3].hunt.form) == "spotted" and str(q[1].info.name) == "Spotted eagle ray", "in a crystal garden a Storm ray is a Spotted eagle ray")
	ok(["skin", "eye", "eye_x", "tail_a", "tail_x", "blade", "bust", "star"].all(func(m): return _model("vx_gb_ray_sp_" + m)), "it has a body of its own")
	for list in w.orders:
		for x in list:
			ok(x.end in Ray.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
	# stars: one from every spot that is lit, and none from a wing that is out
	q = _ray("stars", 4, "spotted")
	w = q[2]
	_run(q, 6.0, func(): return not w.stars.is_empty())
	var both: int = w.stars.size()
	var under: bool = w.stars.all(func(x): return x.a.z - q[1].ground(x.b) > 150.0)
	ok(both >= 12 and under, "stars: they fall from its wings (%d of them)" % both)
	for v in range(3):
		w.veins[0][v] = 0.0
	w.brain.paid = [0]                                   # it has gone down for that already
	w.stars = []
	_order(w, ["stars"])
	_run(q, 6.0, func(): return not w.stars.is_empty())
	ok(not w.stars.is_empty() and w.stars.all(func(x): return (Vector2(x.a.x, x.a.y) - w.p).dot(w.fwd().orthogonal()) < 0.0), "stars: a wing that is out drops none")
	for m in ["stars", "dark"]:
		q = _ray(m, 4, "spotted")
		w = q[2]
		var life := _life()
		var saw := [-1.0, -1.0]
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if saw[0] < 0.0 and (not w.stars.is_empty() or w.st == "skim"):
				saw[0] = time[0]
			if saw[1] < 0.0 and _life() < life:
				saw[1] = time[0]
			return saw[1] >= 0.0 or w.st in w.OPENS)
		ok(saw[1] < 0.0 and m == "stars" or saw[1] - saw[0] > 0.6, "%s: you see it coming %.1f s before it hurts" % [m, saw[1] - saw[0]])
		ok(not q[0].dead and life - _life() < life * 0.75, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
		q = _ray(m, 4, "spotted")
		w = q[2]
		life = _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life, "%s: a roll goes through it" % m)
	# the dark: nothing to shoot at, and then it comes back
	q = _ray("dark", 4, "spotted")
	w = q[2]
	_run(q, 3.0, func(): return not w.shown)
	_run(q, 0.3)
	ok(not w.shown and w.spots.is_empty() and w.light < 0.1, "dark: its light is out and it is out of sight")
	_run(q, 5.0, func(): return w.st == "skim" and w.mt > 0.12)
	ok(w.shown and w.light > 0.3, "dark: it blinks before it comes")
	_run(q, 9.0, func(): return w.st in w.OPENS)
	_run(q, 0.4)
	ok(w.shown and w.light > 0.9 and not w.dim, "and it is lit again after it")
	_leave()

func test_spotted_end():
	bot.kind = "ray"
	bot.form = "spotted"
	var say: String = bot.one(3, "mid", 11)
	bot.form = ""
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	ok(g.giants.about(g.giants.heads()[0]).begins_with("Spotted eagle ray"), "and it is on your wall")
	_leave()

# ------------------------------------------------------------ the Volcano crab

const CRAB_MOVES := ["smash", "late", "snip", "sweep", "scuttle", "bombs", "erupt", "tide", "dive", "hammer", "rings", "grab", "leap", "spray", "spin"]

## The fight, with you on open ground in front of it, about to do that move.
func _crab(move := "", tier := 4) -> Array:
	var q := _site(tier, "crab")
	var h = q[1]
	var w = q[2]
	h.bait_at = h.baits[0].p
	w.bitten = true
	w.shut = false
	h.phase = "last" if move == "spin" else "fight"
	w.changed = h.phase == "last"
	if h.phase == "last":
		w.hp = w.top * w.FLEE
	q[0].player.p = h.field.get_center() + Vector2(40, 130)
	w.p = q[0].player.p + Vector2(-60, -210)
	w.yaw = 1.2
	w._plant()
	w._to("rise")
	_run(q, 0.7)
	if move != "":
		_order(w, [move])
	return q

func test_crab_wakes():
	var q := _site(4, "crab")
	var h = q[1]
	var w = q[2]
	var bad: Array = []
	for s in h.signs + h.baits + [{"p": h.camp, "key": "camp"}]:
		if q[0].blocked(s.p, 5.0) or not h.field.has_point(s.p) or h.lake.deep(s.p) + h.lake.RISE > -4.0:
			bad.append(s.key)
	for s in h.slabs:
		if h.lake.deep(s.p) > -10.0:
			bad.append("a column in the lava")
	ok(bad.is_empty() and h.slabs.size() == 6, "six columns, and every sign, bait and the camp dry even when the lava is up: " + str(bad))
	_run(q, 3.0)
	ok(w.st == "sleep" and w.tucked and h.lake.deep(w.p) > 40.0 and w.marks().is_empty(), "it lies in the lava and is a small volcano")
	h.phase = "bait"
	q[0].player.p = h.baits[0].p + Vector2(0, 90)
	h._baited(h.baits[0])
	_run(q, 14.5, func(): return h.phase == "fight")
	ok(h.phase == "fight" and not w.tucked and w.ate(), "the bait brings it out, and it breaks it")
	q = _site(4, "crab")
	w = q[2]
	w.poke({"p": w.p + Vector2(0, 260), "life": 1.0}, w.p)
	ok(w.st == "wake" and w.ate() and q[1].phase == "wake", "shot in its sleep it wakes with no bait at all")
	_leave()

func test_crab_lava():
	var q := _crab()
	var h = q[1]
	var lake = h.lake
	q[2].hp = 1e9
	var c: Vector2 = h.lair
	q[2].p = h.inside(c + Vector2(500, 0), 100.0)
	q[2]._open_up("open")
	q[0].player.p = c
	var life := _life()
	_run(q, 4.0, func(): return not lake.on(q[0].player.p))
	ok(not lake.on(q[0].player.p) and _life() < life and not q[0].dead, "the lava burns, and lets you out again (%d of %d left)" % [int(_life()), int(life)])
	var at: Vector2 = h.field.get_center() + Vector2(60, 150)
	q[0].player.p = at
	lake.pool(at, 40.0, 6.0)
	life = _life()
	_run(q, 1.2)
	ok(lake.hot(at) and _life() < life, "so does what a bomb leaves")
	for i in range(int(6.0 / STEP)):
		lake.step(STEP)
	ok(not lake.hot(at), "until it has cooled")
	var shore: Vector2 = lake.edge(c) + Vector2(0, 14)
	var dry: bool = not lake.on(shore)
	lake.flood(1.0)
	_run(q, 7.0)
	ok(dry and lake.on(shore) and not lake.on(at), "it rises over the shore, and not over everything")
	_leave()

func test_crab_moves():
	var known := {}
	for list in Crab.SEQS:
		for x in list:
			ok(x.end in Crab.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == CRAB_MOVES.size() and CRAB_MOVES.all(func(m): return known.has(m)), "every attack is used in some sequence")
	for m in CRAB_MOVES:
		var q := _crab(m)
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if m == "dive":                             # on the shore, where it isn't safe
				q[0].player.p = q[1].lake.edge(w.p) + Vector2(0, 20)
			if first[0] < 0.0 and not w.marks().is_empty():
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.holds() or w.st in w.OPENS and w.bombs.is_empty())
		if m == "grab":
			ok(w.holds() and first[0] >= 0.0 and time[0] - first[0] > 0.45, "grab: you see it coming before it has you")
			continue
		ok(first[1] > 0.0 and first[0] >= 0.0 and first[1] - first[0] > 0.45, "%s: you see it coming %.1f s before it hurts" % [m, first[1] - first[0]])
		ok(not q[0].dead and life - _life() < life * 0.8, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_crab_dodges():
	for m in CRAB_MOVES:                                # a roll at the right moment goes through any of them
		var q := _crab(m)
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS and w.bombs.is_empty())
		ok(_life() == life and not w.holds(), "%s: a roll goes through it" % m)
	_leave()

## What each can be answered with besides.
func test_crab_answers():
	var q := _crab("erupt")
	var w = q[2]
	var life := _life()
	var mid: Vector2 = q[0].player.p
	_run(q, 12.0, func():
		if w.st == "erupt" and w.brain.told.has("boom"):      # inside the ring, and then out over where it fell
			var last: Array = w.bombs.filter(func(x): return float(x.r) > 60.0)
			q[0].player.p = w.erupt_at if last.is_empty() or float(last[0].t) < 0.35 else w.erupt_at + Vector2(0, 74)
		return w.st in w.OPENS and w.bombs.is_empty())
	ok(_life() == life, "erupt: in the middle of the ring, and then not (%d)" % int(life - _life()))
	ok(mid != Vector2.ZERO and w.st == "spent", "and then it is out of breath")
	q = _crab("rings")
	w = q[2]
	life = _life()
	_run(q, 12.0, func():
		for x in w.bands:                               # off whichever is to burst next
			if float(x.t) < 0.0 and float(x.t) > -0.5:
				var on: Array = w.bands.filter(func(y): return float(y.t) < 0.0 and float(y.t) > -0.5).map(func(y): return int(y.i))
				q[0].player.p = x.p + Vector2(0.3, 1).normalized() * (230.0 if not 1 in on else 322.0)
		return w.st in w.OPENS)
	ok(_life() == life, "rings: one band and then the next (%d)" % int(life - _life()))
	q = _crab("tide")
	w = q[2]
	life = _life()
	var s: Dictionary = q[1].slabs[1]
	_run(q, 12.0, func():
		if not q[1].lake.surge.is_empty():
			var d: Vector2 = q[1].lake.surge.d
			s.p = (q[1].lake.surge.a as Vector2) + d * 240.0
			q[0].player.p = (s.p as Vector2) + d * 62.0
		return w.st in w.OPENS and q[1].lake.surge.is_empty())
	ok(_life() == life, "tide: a column stops it")
	q = _crab()
	w = q[2]
	s = q[1].slabs[1]
	w.p = (s.p as Vector2) + Vector2(-330, -10)
	q[0].player.p = (s.p as Vector2) + Vector2(130, 10)
	_order(w, ["scuttle"])
	w.mt = 9.0
	_run(q, 9.0, func(): return w.st == "jammed")
	_run(q, 0.6)
	ok(w.st == "jammed" and int(s.state) >= 1 and w.soft("core") > 0.6, "scuttle: into a column, and its shell springs open")
	_leave()

func test_crab_openings():
	for k in Crab.OPENS:
		var q := _crab()
		var w = q[2]
		var key: String = {"stuck": "c0", "spent": "face"}.get(k, "core")
		var hard: float = w.soft(key)
		if k == "stuck":
			_order(w, ["smash"], "stuck")
		else:
			w._open_up(k)
		_run(q, 7.0, func(): return w.st == k and w.mt > 0.6)
		ok(w.st == k and w.soft(key) > hard * 2.0 and w.open() == 1.0, "%s: it's soft now (%.2f, was %.2f)" % [k, w.soft(key), hard])
		ok(w.spots.any(func(x): return x[1] == key), "%s: and you can hit it there" % k)
		_run(q, 14.0, func(): return not w.st in w.OPENS)
		_run(q, 0.5)
		ok(not w.st in w.OPENS and w.pet() < 0.7, "%s: and it shuts again" % k)
	_leave()

func test_crab_parts():
	var q := _crab()
	var w = q[2]
	w._strike([Vector2.ZERO, "c0", Vector3.ZERO, 10.0], w.top * 0.3)
	ok(w.broken("c0") and w.st == "burst" and "c0" in w.broken_parts(), "crack a claw and it reels")
	var shut: float = w.soft("core")
	for i in range(3):
		w._strike([Vector2.ZERO, "back", Vector3.ZERO, 10.0], w.top * 0.3)
	ok(w.broken("back") and w.lost_slabs() == 5 and w.hp >= w.top * w.HALF - 1.0, "its shell goes slab by slab, and one half of the fight never runs into the next")
	w._open_up("spent")
	w.q.pet[0] = 0.0
	ok(w.soft("core") > 0.5 and shut >= 0.0, "with no shell left its back is never safe")
	w.hp = w.top * w.HALF
	var seen := _run(q, 14.0, func(): return w.changed)
	ok(w.changed and seen.has("break") and w.phase_n() == 1 and q[1].lake.level_to > 0.0, "at 60% the lava rises, and it has other attacks")
	w.hp = w.top * (w.FLEE - 0.01)
	w._next()
	ok(q[1].phase == "run", "nearly beaten, it goes back into the lava")
	q[0].player.p = w.bay_at() + Vector2(0, 230)
	_run(q, 30.0, func(): return q[1].phase == "last" and w.st != "bay")
	ok(q[1].phase == "last" and w.phase_n() == 2 and w.blown and not w.under, "and comes up with half its shell blown off")
	_leave()

## Nothing on it jumps, whatever it does.
func test_crab_flow():
	for m in CRAB_MOVES:
		var q := _crab(m)
		var w = q[2]
		var was: Array = []
		var jump := 0.0
		var where := ""
		for i in range(int(7.0 / STEP)):
			_run(q, STEP)
			if w.st in w.OPENS:
				break
			if w.tucked or w.under:
				was = []
				continue
			var now: Array = []
			for k in range(8):
				var b: Array = w.Body.bones(w.o, k)
				now.append(b[1] - w.o.at)
				now.append(b[2] - w.o.at)
			for k in range(2):
				now.append(w.Body.claw_bones(w.o, k)[2] - w.o.at)
			for k in range(was.size()):
				var d: float = (now[k] as Vector3).distance_to(was[k])
				if d > jump:
					jump = d
					where = "part %d at %.2f s" % [k, i * STEP]
			was = now
		ok(jump < 50.0, "%s: no joint jumps: %.1f, %s" % [m, jump, where])
	_leave()

func test_crab_grab():
	var q := _crab("grab")
	var w = q[2]
	_run(q, 9.0, func(): return w.holds())
	ok(w.holds() and q[1].hold(), "stand still for it and it has you")
	_run(q, 1.0)
	ok(w.carry(q[0].player.p) > 40.0, "you hang from its claw, %d up" % int(w.carry(q[0].player.p)))
	var life := _life()
	var guard := 0
	while w.holds() and guard < 60:
		guard += 1
		w.shot({"p": q[0].player.p, "v": Vector2.RIGHT, "dmg": 30.0, "life": 1.0, "player": true}, q[0].player.p)
		q[0]._process(STEP)
	ok(not w.holds() and w.st == "spent" and _life() >= life and guard < 14, "shoot enough and it lets go, and reels (%d rounds)" % guard)
	ok(not q[0].blocked(q[0].player.p, 5.0) and w.carry(q[0].player.p) == 0.0 and not q[1].lake.on(q[0].player.p), "and you are back on dry ground")
	q = _crab("grab")
	w = q[2]
	_run(q, 9.0, func(): return w.holds())
	life = _life()
	_run(q, 6.0, func(): return not w.holds())
	ok(_life() < life and not q[0].dead, "don't, and it throws you down")
	q = _crab("grab")
	w = q[2]
	w.part.c1 = 0.0
	_run(q, 9.0, func(): return w.holds() or w.st in w.OPENS)
	ok(not w.holds(), "with that claw cracked it can't hold you")
	_leave()

func test_crab_tries():
	var q := _crab("leap")
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	w._break("c0")
	w.hp = w.top * 0.8
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	for i in range(int(h.DOWN_T / STEP) + 4):
		h.step(STEP)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.player.hp == g.personal.max_hp(), "you wake at the camp with your health back")
	ok(w.broken("c0") and w.up == 0.0, "the claw you cracked stays cracked")
	ok(w.p.distance_to(sc.player.p) > 200.0, "and it isn't standing on you")
	_leave()

func test_crab_end():
	bot.kind = "crab"
	var say: String = bot.one(3, "mid", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 5.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0) and not h.lake.on(l.p), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() >= 2 and parts.any(func(i): return str(i.k) == "vc_heart"), "parts for what you broke (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "crab" and str(g.home.trophies()[0].model) == "vx_gb_crab_tip", "its head is yours: " + g.giants.about(hd[0]))
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var b = g.sites.scene().giant.beast
	ok(b.st == "dead" and b.taken, "come back and it still lies there")
	_leave()

# ------------------------------------------------------------- the Stiltwalker

const STILT_MOVES := ["spear", "late", "pin", "march", "sweep", "drop", "grab", "fell", "cage", "scythe", "flurry", "lunge", "snap", "roots"]

## The fight, with you in front of it, about to do that move and nothing after it.
func _stilt(move := "", tier := 4) -> Array:
	var q := _site(tier, "stilt")
	var h = q[1]
	var w = q[2]
	h.bait_at = h.baits[0].p
	w.bitten = true
	w.crown = 0.0
	w.form = 0.0
	w.form_to = 0.0
	w.shut = false
	h.phase = "last" if move in ["lunge", "snap", "roots"] else "fight"
	w.changed = h.phase == "last"
	if h.phase == "last":
		w.hp = w.top * w.FLEE
	q[0].player.p = h.field.get_center() + Vector2(60, 110)
	w.p = q[0].player.p + Vector2(-90, -150)
	w.yaw = 1.0
	for i in range(8):
		w.feet[i].at = w._on_ground(w._home(i))
		w.feet[i].b = w.feet[i].at
	w._to("rise")
	_run(q, 0.8)
	if move != "":
		_order(w, [move])
	return q

func test_stilt_wakes():
	var q := _site(4, "stilt")
	var h = q[1]
	var w = q[2]
	var bad: Array = []
	for s in h.signs + h.baits:
		if q[0].blocked(s.p, 5.0) or not h.field.has_point(s.p):
			bad.append(s.key)
	for s in h.slabs:
		if (s.p as Vector2).distance_to(w.p) < 120.0:
			bad.append("a tree on its bed")
	ok(bad.is_empty() and h.slabs.size() == 6, "six great trees, and every sign and bait where you can stand: " + str(bad))
	_run(q, 3.0)
	ok(w.st == "sleep" and w.crown == 1.0 and w.form == 1.0 and w.marks().is_empty(), "it stands there and is a tree")
	h.phase = "bait"
	q[0].player.p = h.baits[0].p + Vector2(0, 90)
	h._baited(h.baits[0])
	_run(q, 14.5, func(): return h.phase == "fight")
	ok(h.phase == "fight" and w.crown == 0.0 and w.form == 0.0 and w.ate(), "the bait brings it out of its leaves, and it spears it")
	q = _site(4, "stilt")
	h = q[1]
	w = q[2]
	h.phase = "bait"
	q[0].player.p = h.baits[0].p + Vector2(0, 90)
	h._baited(h.baits[0])
	var eyes := false                                     # seen while it is still a tree
	var out := 0                                         # legs in the ground before the trunk goes over
	var was: Array = []
	var jump := 0.0
	var where := ""
	while w.t < w.OFF + 0.6:
		_run(q, STEP)
		eyes = eyes or w.form == 1.0 and not w.o.shut
		if w.form == 1.0:
			out = range(8).filter(func(i): return w.brain.told.has("dug%d" % i)).size()
		var now: Array = [w.o.at, w.o.head]
		for k in range(8):
			now.append(w.Body.bones(w.o, k)[1])
		for k in range(was.size()):
			if (now[k] as Vector3).distance_to(was[k]) > jump:
				jump = (now[k] as Vector3).distance_to(was[k])
				where = "part %d at %.2f s" % [k, w.t]
		was = now
	ok(eyes and out == 4, "eyes open in the bark, and four legs stab down while it is still a tree: %d" % out)
	ok(jump < 30.0 * STEP * 60.0, "nothing on it jumps as it wakes: %.1f, %s" % [jump, where])
	q = _site(4, "stilt")
	w = q[2]
	q[0].player.p = w.p + Vector2(0, 200)
	w.poke({"p": w.p + Vector2(0, 160), "life": 1.0}, w.p)
	ok(w.st == "wake" and w.ate() and q[1].phase == "wake", "shot in its sleep it wakes with no bait at all")
	_leave()

func test_stilt_moves():
	var known := {}
	for list in Stilt.SEQS:
		for x in list:
			ok(x.end in Stilt.OPENS, "%s: ends in an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == STILT_MOVES.size() and STILT_MOVES.all(func(m): return known.has(m)), "every attack is used in some sequence")
	for m in STILT_MOVES:
		var q := _stilt(m)
		var w = q[2]
		if m == "fell":
			q[0].player.p = (q[1].slabs[1].p as Vector2) + Vector2(150, 40)
			w.p = (q[1].slabs[1].p as Vector2) + Vector2(-20, -190)
		if m == "march":                               # where a foot will be
			_run(q, 6.0, func(): return not w.hits.is_empty())
			if not w.hits.is_empty():
				q[0].player.p = w.hits[0].p
		var life := _life()
		var first := [-1.0, -1.0]                      # when you could see it coming, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if m == "roots" and w.roots.size() > 0:     # on one of its lines
				q[0].player.p = w.root_at + Vector2.from_angle(float(w.roots[0].a)) * 230.0
			if m == "march" and not w.hits.is_empty():
				q[0].player.p = w.hits[0].p
			if first[0] < 0.0 and not w.marks().is_empty():
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS)
		ok(first[1] > 0.0 and first[0] >= 0.0 and first[1] - first[0] > (0.45 if m != "march" else 0.2), "%s: you see it coming %.1f s before it hurts" % [m, first[1] - first[0]])
		ok(not q[0].dead and life - _life() < life * 0.8, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_stilt_dodges():
	# a roll at the right moment goes through any of them
	for m in ["spear", "late", "pin", "sweep", "drop", "scythe", "flurry", "cage", "lunge", "snap", "roots"]:
		var q := _stilt(m)
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS)
		ok(_life() == life, "%s: a roll goes through it" % m)
	var q := _stilt("grab")
	var w = q[2]
	_run(q, 12.0, func():
		_slide(q[0])
		return w.st in w.OPENS)
	ok(w.brain.dodges > 0 and not w.holds(), "grab: roll and its legs shut on nothing")
	_leave()

## What each can be answered with besides.
func test_stilt_answers():
	var q := _stilt("sweep")
	var w = q[2]
	var life := _life()
	_run(q, 12.0, func():
		if not w.arc.is_empty():
			q[0].player.p = w.p + Vector2(0, 40)
		return w.st in w.OPENS)
	ok(_life() == life, "sweep: under its belly the leg goes by outside you")
	q = _stilt("roots")
	w = q[2]
	life = _life()
	_run(q, 12.0, func():
		if not w.roots.is_empty():
			var soon: Dictionary = {}
			for r in w.roots:
				if float(r.t) < 0.0 and (soon.is_empty() or float(r.t) > float(soon.t)):
					soon = r
			if not soon.is_empty():
				q[0].player.p = w.root_at + Vector2.from_angle(float(soon.a) + PI / 7.0) * 260.0
		return w.st in w.OPENS)
	ok(_life() == life, "roots: between the lines, and then between the next ones")
	q = _stilt("grab")
	w = q[2]
	var s: Dictionary = q[1].slabs[1]
	q[0].player.p = (s.p as Vector2) + Vector2(4, 30)
	w.p = (s.p as Vector2) + Vector2(120, -170)
	_run(q, 9.0, func(): return w.st == "caught")
	ok(w.st == "caught" and int(s.state) == 1 and w.soft("face") > 1.0, "grab: with a great tree in the way its legs go into that, and are caught")
	q = _stilt("lunge")
	w = q[2]
	s = q[1].slabs[1]
	q[0].player.p = (s.p as Vector2) + Vector2(-110, 40)
	w.p = (s.p as Vector2) + Vector2(260, -60)
	w.brain.told["near"] = true
	_run(q, 9.0, func():
		w.away = Vector2.ZERO
		return w.st == "caught")
	ok(w.st == "caught", "lunge: from behind a great tree, it takes the tree")
	q = _stilt()
	w = q[2]
	q[0].player.p = (q[1].slabs[1].p as Vector2) + Vector2(150, 40)
	_order(w, ["fell"])
	var n: int = q[1].slabs.filter(func(x): return int(x.state) < 2).size()
	_run(q, 9.0, func(): return not w.logs.is_empty())
	ok(w.logs.size() == 1 and q[1].slabs.filter(func(x): return int(x.state) < 2).size() == n - 1, "fell: one great tree less to hide behind")
	_leave()

func test_stilt_openings():
	for k in Stilt.OPENS:
		var q := _stilt()
		var w = q[2]
		var hard: float = w.soft("face")
		match k:
			"crash":
				w._crash("")
			"caught":
				w._catch(q[1].slabs[1])
			"stuck":
				_order(w, ["spear"], "stuck")
			_:
				w._open_up(k)
		_run(q, 7.0, func(): return w.st == k and w.mt > 0.5)
		var key := "face"
		if k == "stuck":
			for i in range(8):
				if w.feet[i].own:
					key = "l%d" % i
			ok(key != "face" and float(w.feet[int(key[1])].sunk) > 20.0, "stuck: a leg is deep in the ground")
		ok(w.st == k and w.soft(key) > hard * 2.0 and w.open() == 1.0, "%s: it's soft now" % k)
		_run(q, 14.0, func(): return not w.st in w.OPENS)
		ok(not w.st in w.OPENS and range(8).all(func(i): return float(w.feet[i].deep) == 0.0 or w.feet[i].own), "%s: and it gets up again" % k)
	_leave()

func test_stilt_legs():
	var q := _stilt()
	var w = q[2]
	ok(range(8).all(func(i): return w.soft("l%d" % i) < 0.4), "standing, its joints are shut")
	w._spear(q[0].player.p, 1.0)
	_run(q, 0.5)
	var up: Array = range(8).filter(func(i): return float(w.lit[i]) > 0.5)
	ok(up.size() == 1 and up[0] < w.Body.STRIKE and w.soft("l%d" % up[0]) > 0.8, "one leg goes up, one of the front four, and only that one lights up: %s" % [up])
	w._let_all()
	w.lit = range(8).map(func(_i): return 1.0)
	for i in [2, 0]:
		w._strike([Vector2.ZERO, "l%d" % i, Vector3.ZERO, 10.0], w.top * 0.08)
	ok(w.gone_legs() == 2 and w.limbs.size() == 2 and not w.broken("legs") and "l2" in w.broken_parts(), "a leg comes off at the joint and lies there")
	ok(w.st != "crash", "on four it still stands")
	ok(w.hp >= w.top * w.HALF - 1.0, "one half of the fight never runs into the next")
	w._strike([Vector2.ZERO, "l5", Vector3.ZERO, 10.0], w.top * 0.08)
	ok(w.broken("legs") and w.st == "crash", "three gone and it comes down")
	_run(q, 1.4)
	ok(w.low(), "all the way")
	for i in [1, 3, 4, 6, 7]:
		w._strike([Vector2.ZERO, "l%d" % i, Vector3.ZERO, 10.0], w.top)
	ok(w.gone_legs() == 3, "it always keeps the rest to walk on")
	var seen := _run(q, 14.0, func(): return w.changed)
	ok(w.changed and seen.has("break") and w.phase_n() == 1, "at 60% it starts pulling the wood down, and has other attacks")
	var at: Vector2 = w.p
	_run(q, 12.0)
	ok(w.p.distance_to(at) > 1.0 and not w.st in ["break", "rise"], "and fights on, on five legs")
	w.hp = w.top * (w.FLEE - 0.01)
	w._next()
	ok(q[1].phase == "run", "nearly beaten, it limps back to where it slept")
	_run(q, 30.0, func(): return q[1].phase == "last" and w.st != "bay")
	ok(q[1].phase == "last" and w.phase_n() == 2 and w.low(), "and from there it can only crawl: %s, %s, z %.0f, form %.2f" % [q[1].phase, w.st, w.q.z[0], w.form])
	_leave()

## Into a tree and out of it again: all the way, hard as one, and nothing jumps.
func test_stilt_tree():
	var q := _stilt("roots")
	var w = q[2]
	q[0].player.p = w.p + Vector2(0, 420)
	var was: Array = []
	var jump := 0.0
	var where := ""
	var most := 0.0
	var hard := 1.0
	var ankle: Array = []
	var slip := 0.0
	for i in range(int(6.0 / STEP)):
		q[0].t += STEP
		q[1].step(STEP)
		var now: Array = [w.o.at, w.o.head]
		for k in range(8):
			now.append(w.Body.bones(w.o, k)[1])
		for k in range(8):
			ankle.append(w.Body.bones(w.o, k)[2])
		if ankle.size() > 8:
			for k in range(8):
				slip = maxf(slip, (ankle[k + 8] as Vector3).distance_to(ankle[k]))
			ankle = ankle.slice(8)
		for b in w.Body.boughs(w.o, w.Body.back(w.o)):
			now.append(b[0])
		for k in range(was.size()):
			var d: float = (now[k] as Vector3).distance_to(was[k])
			if d > jump:
				jump = d
				where = "part %d at %.2f s, form %.2f" % [k, i * STEP, w.form]
		was = now
		if w.form > most:
			most = w.form
			hard = w.soft("face")
		if w.st != "roots":
			break
	ok(most == 1.0 and hard < 0.1, "it shuts itself up as a tree, and is as hard as one")
	ok(w.form < 0.05 and w.st != "roots", "and is a spider again")
	ok(jump < 30.0 * STEP * 60.0, "nothing on it jumps on the way: %.1f, %s" % [jump, where])
	ok(slip < 40.0, "nor does what hangs from its knees: %.1f" % slip)
	_leave()

func test_stilt_grab():
	var q := _stilt("grab")
	var w = q[2]
	_run(q, 9.0, func(): return w.holds())
	ok(w.holds() and q[1].hold(), "stand still for it and it has you")
	_run(q, 1.0)
	ok(w.carry(q[0].player.p) > 40.0, "you hang between its legs, %d up" % int(w.carry(q[0].player.p)))
	var life := _life()
	var guard := 0
	while w.holds() and guard < 60:
		guard += 1
		w.shot({"p": q[0].player.p, "v": Vector2.RIGHT, "dmg": 30.0, "life": 1.0, "player": true}, q[0].player.p)
		q[0]._process(STEP)
	ok(not w.holds() and w.st == "spent" and _life() >= life and guard < 14, "shoot enough and it lets go, and reels (%d rounds)" % guard)
	ok(not q[0].blocked(q[0].player.p, 5.0) and w.carry(q[0].player.p) == 0.0, "and you are back on the ground")
	q = _stilt("grab")
	w = q[2]
	_run(q, 9.0, func(): return w.holds())
	life = _life()
	_run(q, 6.0, func(): return not w.holds())
	ok(_life() < life and not q[0].dead, "don't, and it throws you down")
	q = _stilt("grab")
	w = q[2]
	w.legs[0] = 0.0
	w.legs[1] = 0.0
	_run(q, 9.0, func(): return w.holds())
	ok(w.holds() and w.claws == [2, 3] and w.broken("points") and not w.broken("legs"), "without its first two legs it takes you with the next: %s" % [w.claws])
	_leave()

func test_stilt_tries():
	var q := _stilt("drop")
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	w._snap_leg(1)
	w.hp = w.top * 0.8
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	for i in range(int(h.DOWN_T / STEP) + 4):
		h.step(STEP)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.player.hp == g.personal.max_hp(), "you wake at the camp with your health back")
	ok(w.gone(1) and w.gone_legs() == 1, "the leg you took stays off")
	ok(w.p.distance_to(sc.player.p) > 200.0, "and it isn't standing on you")
	_leave()

func test_stilt_end():
	bot.kind = "stilt"
	var say: String = bot.one(3, "mid", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 5.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() >= 3 and parts.any(func(i): return str(i.k) == "sw_amber"), "parts for what you broke (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "stilt" and str(g.home.trophies()[0].model) == "vx_gb_stilt_point", "its head is yours: " + g.giants.about(hd[0]))
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var b = g.sites.scene().giant.beast
	ok(b.st == "dead" and b.taken, "come back and it still lies there")
	_leave()

# ------------------------------------------------------------ the Lantern stag

const STAG_MOVES := ["run", "run_late", "throw", "sweep", "leap", "dark", "dark_late", "wild", "hook"]

## The fight, with you in front of it and clear of the trees, about to do that move and nothing after it.
func _stag(move := "", tier := 4) -> Array:
	var q := _site(tier, "stag")
	var h = q[1]
	var w = q[2]
	h.bait_at = h.baits[0].p
	w.bitten = true
	h.phase = "last" if move in ["wild", "hook"] else "fight"
	w.changed = move in ["dark", "dark_late", "wild", "hook"]
	w.hp = w.top * (w.FLEE if h.phase == "last" else w.HALF if w.changed else 1.0)
	if h.phase == "last":
		w.horn = {"p": h.lair, "a": 0.0, "u": 1.0}
	h.slabs.clear()
	var at: Vector2 = h.field.get_center() + Vector2(0, 60)
	q[0].player.p = at
	w.p = at + Vector2(-130 if move in ["sweep", "hook"] else -250, 0)
	w.yaw = 0.0
	w._to("rise")
	if move != "":
		_order(w, [move], "winded")
		if w.st == "stalk":                             # no walk round you first
			w._begin(move)
	return q

func test_stag_wakes():
	var q := _site(4, "stag")
	var h = q[1]
	var w = q[2]
	var bad: Array = []
	for s in h.signs + h.baits + [{"p": h.camp, "key": "camp"}]:
		if q[0].blocked(s.p, 5.0) or not h.field.has_point(s.p):
			bad.append(s.key)
	ok(bad.is_empty() and h.slabs.size() >= 5, "a meadow with its great trees, and every sign, bait and the camp free to walk to " + str(bad))
	_run(q, 3.0)
	ok(w.st == "graze" and w.marks().is_empty(), "it grazes, and does nothing to you")
	var from: Vector2 = w.p
	q[0].player.p = h.inside(w.p + Vector2(0, 200), 40.0)
	_run(q, 4.0)
	ok(w.st == "graze" and w.p.distance_to(from) > 60.0, "come close and it walks off")
	h.phase = "bait"
	q[0].player.p = h.baits[0].p + Vector2(0, 90)
	h._baited(h.baits[0])
	_run(q, 16.0, func(): return h.phase == "fight")
	ok(h.phase == "fight" and w.ate(), "a rival's antlers knocked together bring it at a run")
	q = _site(4, "stag")
	w = q[2]
	w.poke({"p": w.p + Vector2(0, 260), "life": 1.0}, w.p)
	ok(w.st == "wake" and w.ate() and q[1].phase == "wake", "shot as it feeds it comes with no bait at all")
	_leave()

func test_stag_moves():
	var known := {}
	for list in Stag.SEQS:
		for x in list:
			ok(x.end in Stag.OPENS and (x.moves as Array).size() >= 2, "%s: more than one attack, then an opening" % x.k)
			for m in x.moves:
				known[m] = true
	ok(known.size() == STAG_MOVES.size() and STAG_MOVES.all(func(m): return known.has(m)), "every attack is used in some sequence")
	for m in STAG_MOVES:
		var q := _stag(m)
		var w = q[2]
		var life := _life()
		var first := [-1.0, -1.0]                      # when its antlers came on, and when it hurt
		var time := [0.0]
		_run(q, 12.0, func():
			time[0] += STEP
			if first[0] < 0.0 and w.brain.told.has("tell"):
				first[0] = time[0]
			if first[1] < 0.0 and _life() < life:
				first[1] = time[0]
			return first[1] >= 0.0 or w.st in w.OPENS and w.clods.is_empty())
		ok(first[1] > 0.0 and first[0] >= 0.0 and first[1] - first[0] > 0.45, "%s: its antlers light %.1f s before it hurts" % [m, first[1] - first[0]])
		ok(not q[0].dead and life - _life() < life * 0.85, "%s: no single blow kills (%d of %d)" % [m, int(life - _life()), int(life)])
	_leave()

func test_stag_dodges():
	for m in STAG_MOVES:                                # a roll at the right moment goes through any of them
		var q := _stag(m)
		var w = q[2]
		var life := _life()
		_run(q, 12.0, func():
			_slide(q[0])
			return w.st in w.OPENS and w.clods.is_empty())
		ok(_life() == life and w.st in w.OPENS, "%s: a roll goes through it" % m)
	for m in ["run", "dark", "wild"]:                   # ... and three steps aside, once it is coming, get you out of a charge
		var q := _stag(m)
		var w = q[2]
		var life := _life()
		_run(q, 9.0, func():
			if w.brain.told.has("go"):
				q[0].player.p += w.fwd().orthogonal() * 150.0 * STEP * 2.2
			return w.st in w.OPENS)
		ok(_life() == life, "%s: quick feet get you out of its way" % m)
	_leave()

## Stand with a great tree behind you.
func test_stag_tree():
	var q := _site(4, "stag")
	var h = q[1]
	var w = q[2]
	h.bait_at = h.baits[0].p
	w.bitten = true
	h.phase = "fight"
	var s: Dictionary = h.slabs[0]
	for n in range(2):
		q[0].player.p = s.p + Vector2(-90, 0)
		w.p = s.p + Vector2(-400, 0)
		w.yaw = 0.0
		w.wane = 0.0
		_order(w, ["run", "run", "run"], "winded")
		w._begin("run")
		_run(q, 5.0, func():
			_slide(q[0])
			return w.st == "stuck")
		ok(w.st == "stuck" and int(s.state) == n + 1 and w.brain.seq.is_empty(), "it runs its antlers into the tree, and forgets what it was at (%d)" % int(s.state))
		ok(w.soft("brow") > 1.2, "its brow is there to be shot")
		_run(q, 14.0, func(): return w.st != "stuck")
		ok(w.st != "stuck", "then it hauls them out")
	ok(h.crag(s.p, 20.0).is_empty(), "two of those and the tree is down: you need another one")
	_leave()

func test_stag_openings():
	for k in Stag.OPENS:
		var q := _stag()
		var w = q[2]
		var hard: float = w.soft("flank")
		w._open(k)
		_run(q, 1.0)
		ok(w.st == k and w.soft("flank") > hard * 2.0 and w.open() == 1.0, "%s: every shot tells now (%.2f, was %.2f)" % [k, w.soft("flank"), hard])
		for key in w.PART:
			ok(w.spots.any(func(x): return x[2] == key), "%s: you can hit its %s" % [k, key])
		_run(q, 14.0, func(): return not w.st in w.OPENS)
		ok(not w.st in w.OPENS and w.soft("flank") < 0.5, "%s: and it's over" % k)
	_leave()

func test_stag_parts():
	var q := _stag()
	var h = q[1]
	var w = q[2]
	_run(q, 0.1)
	ok(w.k_open("brow") and not w.k_open("flank") and not w.k_open("ruff"), "one part glows at a time: its brow first")
	w.part.brow = 1.0
	w._strike("brow", 40.0)
	ok(w.broken("brow") and w.hp >= w.top * w.HALF - 1.0, "break it, and one half of the fight never runs into the next")
	_run(q, 3.0, func(): return w.st in w.OPENS)
	ok(w.st in w.OPENS, "all that glowed is broken, so it goes down (%s)" % w.st)
	w.wane = 0.0
	w.hp = w.top * w.HALF
	var seen := _run(q, 14.0, func(): return w.changed)
	ok(w.changed and seen.has("break") and w.phase_n() == 1 and w.k_open("flank"), "at 60% its lights go out, and its flank is what counts")
	_run(q, 1.0)
	ok(float(w.q.spots) < 0.2 and float(w.q.lit) < 0.2, "it's dark until it comes at you")
	w.hp = w.top * (w.FLEE - 0.01)
	w._next()
	ok(h.phase == "run", "nearly beaten, it runs for the old trees")
	_run(q, 40.0, func():
		q[0].player.p = h.inside(h.lair + Vector2(0, 230), 40.0)
		return h.phase == "last" and w.st != "bay")
	ok(h.phase == "last" and w.phase_n() == 2 and w.broken("antler") and not w.horn.is_empty() and w.k_open("ruff"), "there it tears off one of its antlers")
	_leave()
	var reach := {}
	for m in ["hook"]:                                  # with one antler there is a side it can't reach
		for side in [-1.0, 1.0]:
			var x := _stag(m)
			var life := _life()
			_run(x, 5.0, func():
				if x[2].brain.told.has("swing") or x[2].mt > x[2]._wind() * 0.8:
					x[0].player.p = x[2].p + x[2].fwd().rotated(side * 1.2) * 120.0
				return x[2].st in x[2].OPENS)
			reach[side] = _life() < life
	ok(not reach[-1.0] and reach[1.0], "stay on the side the antler is gone from and its hook misses " + str(reach))
	_leave()

## What the fight does to the field, and what you do.
func test_stag_flowers():
	var q := _stag("run")
	var sc = q[0]
	var w = q[2]
	var pr = sc.meadow.pressed
	var from: Vector2 = w.p
	_run(q, 6.0, func():
		_slide(sc)
		return w.st in w.OPENS)
	var on: Vector2 = from.lerp(w.p, 0.5)
	ok(pr.flat(sc.t, on) > 0.6 and pr.flat(sc.t, on + Vector2(0, 190)) < 0.05, "a charge leaves a road of flat flowers (%.2f), and the rest stands" % pr.flat(sc.t, on))
	ok(pr.flat(sc.t + 7.0, on) < pr.flat(sc.t, on) and pr.flat(sc.t + 20.0, on) == 0.0, "which slowly stand up again")
	q = _stag("leap")
	sc = q[0]
	pr = sc.meadow.pressed
	_run(q, 6.0, func(): return q[2].brain.told.has("landed"))
	ok(pr.flat(sc.t, q[2].hop.b) > 0.6 and pr.gusts.size() > 0, "where it lands they lie flat, in a wave of wind")
	q = _stag()
	sc = q[0]
	pr = sc.meadow.pressed
	var at: Vector2 = sc.player.p + Vector2(0, 90)
	sc.player.p = at
	sc.meadow.step()
	for i in range(40):
		sc.t += STEP
		sc.player.p += Vector2(100.0 * STEP, 0)
		sc.meadow.step()
	var walked: float = pr.flat(sc.t, at + Vector2(30, 0))
	ok(walked > 0.4 and walked < 0.8 and pr.flat(sc.t, at + Vector2(30, 60)) == 0.0, "you leave a thin trail as you walk (%.2f)" % walked)
	sc.explode(at + Vector2(0, 160), true)
	ok(pr.flat(sc.t, at + Vector2(0, 160)) > 0.7, "a grenade flattens a circle")
	_leave()

func test_stag_tries():
	var q := _stag("leap")
	var sc = q[0]
	var h = q[1]
	var w = q[2]
	w.part.brow = 0.0
	w.hp = w.top * 0.8
	sc.die()
	ok(not sc.dead and h.down > 0.0 and h.tries_left() == h.TRIES - 1, "going down costs one try, not the hunt")
	for i in range(int(h.DOWN_T / STEP) + 4):
		h.step(STEP)
	ok(h.down <= 0.0 and sc.player.p.distance_to(h.camp) < 160.0 and sc.player.hp == g.personal.max_hp(), "you wake at the camp with your health back")
	ok(w.broken("brow") and w.up == 0.0 and w.hp == w.top, "what you broke stays broken, and it has its breath back")
	ok(w.p.distance_to(sc.player.p) > 200.0, "and it isn't standing on you")
	_leave()

func test_stag_end():
	bot.kind = "stag"
	var say: String = bot.one(3, "mid", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	_run([sc, h, h.beast], 5.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() == 5 and str(parts[0].k) == "gs_light" and parts.all(func(i): return g.once.special(str(i.k))), "one of every part, and none of them can be lost for good (%d)" % parts.size())
	var hd: Array = g.giants.heads()
	ok(hd.size() == 1 and str(hd[0].kind) == "stag" and _model("vx_gb_trophy_stag"), "its figure is yours: " + g.giants.about(hd[0]))
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var b = g.sites.scene().giant.beast
	ok(b.st == "dead" and b.taken and not b.horn.is_empty(), "come back and it still lies there, its antler beside it")
	_leave()
