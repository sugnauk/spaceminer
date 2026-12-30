extends RefCounted
## v0.84 ground kit and surface weather: the mech your ship carries down,
## handheld mining tools, and sandstorms, blizzards and ash fall. Run as part
## of the headless suite in tests.gd (dev: -- --smoke --group=ground).

const Weather := preload("res://src/planets/weather.gd")
const Kit := preload("res://src/planets/ground_kit.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Glide := preload("res://src/onfoot/glide.gd")
const Acts := preload("res://src/onfoot/acts.gd")
const Personal := preload("res://src/onfoot/personal.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_weather_cycle, test_storm_sight, test_hand_tools, test_mech_landing, test_mech_walk, test_machine_models, test_foe_looks, test_act_models, test_gun_feel, test_rolls, test_tackle, test_quick_reload, test_site_doors, test_walls, test_cliffs, test_skid, test_motion, test_glide, test_foe_tactics]

func ok(c: bool, what: String):
	t.ok(c, what)

## A wild site of this weather kind (the first ore field if there is one).
func wild_with(kind: String) -> Dictionary:
	var best := {}
	for s in g.sites.all():
		if bool(s.get("wild", false)) and Weather.kind_of(s) == kind:
			if str(s.kind) == "ore":
				return s
			if best.is_empty():
				best = s
	return best

func hull(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return -1

## An L hull with a mech bay.
func l_hull() -> int:
	return hull("dreadminer")

## Fly to the site's planet with hull hid and land there on foot.
func land(s: Dictionary, hid: int):
	var wi: int = g.sites.planet_of(s)
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = maxi(int(g.S.unlocked), wi + 1)
	if not g.S.hull_owned.has(hid):
		g.S.hull_owned.append(hid)
	g.S.hull_id = hid
	g.ship.compute()
	g.S.current = wi
	g.landing.choose(str(s.key))

func lift_off(sc):
	if sc != null:
		sc.leave()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

func test_weather_cycle():
	var sand := wild_with("sandstorm")
	var snow := wild_with("blizzard")
	var ash := wild_with("ashfall")
	ok(not sand.is_empty() and not snow.is_empty() and not ash.is_empty(), "wild sites get sandstorms, blizzards and ash fall (%s, %s, %s)" % [str(sand.get("ptype", "-")), str(snow.get("ptype", "-")), str(ash.get("ptype", "-"))])
	ok(Weather.kind_of({"ptype": "desert", "biome": "lunar"}) == "" and Weather.kind_of({"ptype": "temperate"}) == "", "airless and mild sites stay clear")
	var phases := {}
	var lo := 1.0
	var hi := 0.0
	for i in range(300):
		var w: Dictionary = Weather.state(sand, float(i))
		phases[str(w.phase)] = true
		lo = minf(lo, float(w.strength))
		hi = maxf(hi, float(w.strength))
	ok(phases.size() == 4 and lo == 0.0 and hi == 1.0, "a sandstorm builds, blows, clears and calms over a cycle (%s)" % str(phases.keys()))
	ok(Weather.see_mult("sandstorm", 1.0) < 0.5 and Weather.see_mult("ashfall", 0.0) == 1.0, "a full storm cuts how far you see by more than half")
	ok(Weather.walk_mult("blizzard", 1.0) < 1.0 and Weather.walk_mult("sandstorm", 1.0) == 1.0, "only blizzards slow you on foot")
	ok(Weather.forecast(sand, 0.0) != "" and Weather.forecast(snow, 100.0) != "", "the Landing page has a forecast (%s)" % Weather.forecast(sand, 0.0))
	# the same site and time always give the same weather
	ok(Weather.state(ash, 1234.0).strength == Weather.state(ash, 1234.0).strength, "weather is the same for the same site and time")

func test_storm_sight():
	var s := wild_with("sandstorm")
	if s.is_empty():
		ok(false, "a sandstorm site to land at")
		return
	land(s, 0)
	var sc = g.sites.scene()
	ok(sc != null, "land at %s on foot" % str(s.name))
	if sc == null:
		return
	sc._dev_storm = 0.0
	sc._process(0.016)
	var clear: float = sc.see_r()
	sc._dev_storm = 1.0
	sc._process(0.016)
	var storm: float = sc.see_r()
	ok(storm < clear * 0.5, "guards see less than half as far in a full sandstorm (%d vs %d)" % [int(storm), int(clear)])
	ok(sc.veil != null and sc.veil.visible, "the storm is drawn over the site")
	lift_off(sc)

func test_hand_tools():
	g.S.credits = 100000.0
	var si = preload("res://src/stations/shop_items.gd").new(g)
	var stock: Array = si.stock("gear")
	ok(stock.has({"kind": "groundkit", "key": "pulse"}), "Rustbanner Works sells the pulse cutter")
	var info: Dictionary = si.info({"kind": "groundkit", "key": "pulse"})
	ok(float(info.price) > 0.0 and str(info.lock) == "", "the pulse cutter has a price (%s CR)" % g.fmt(float(info.price)))
	var s := wild_with("sandstorm")
	land(s, 0)
	var sc = g.sites.scene()
	if sc == null or sc.ore_nodes.is_empty():
		ok(false, "an ore node to drill")
		lift_off(sc)
		return
	var o: Dictionary = sc.ore_nodes[0]
	o.n = 9999
	g.sites.st().backpack = {}
	var hand: int = sc.drill(o, 30.0)
	g.sites.st().backpack = {}
	ok(si.buy({"kind": "groundkit", "key": "pulse"}), "buy the pulse cutter")
	ok(g.sites.kit.tool_reach() > Kit.TOOLS[0].reach and not si.stock("gear").has({"kind": "groundkit", "key": "pulse"}), "it reaches further, and the shop moves on to the next tool")
	var pulse: int = sc.drill(o, 30.0)
	ok(pulse > hand, "the pulse cutter drills faster than the hand drill (%d vs %d units in 30 s)" % [pulse, hand])
	g.sites.st().backpack = {}
	lift_off(sc)

func test_mech_landing():
	var s := wild_with("blizzard")
	var hid := l_hull()
	ok(hid >= 0 and not s.is_empty(), "an L hull and a blizzard site")
	if hid < 0 or s.is_empty():
		return
	ok(g.landing.size_lock(s, hid) != "", "an L hull alone can't set down at a wild site")
	var si = preload("res://src/stations/shop_items.gd").new(g)
	ok(si.stock("fleet").has({"kind": "groundkit", "key": "mech"}), "Drone Fleets sells the mech")
	g.S.credits = 10.0
	ok(not g.sites.kit.buy("mech"), "the mech isn't free")
	g.S.credits = 100000.0
	ok(si.buy({"kind": "groundkit", "key": "mech"}) and g.sites.kit.has_mech(), "buy the mech")
	ok(not si.stock("fleet").has({"kind": "groundkit", "key": "mech"}), "the shop stops offering it once you own one")
	ok(g.landing.size_lock(s, hid) == "", "with a mech aboard, an L hull can set down at a wild site")
	ok(g.landing.size_lock(g.sites.site("drywell") if not g.sites.site("drywell").is_empty() else {"kind": "outpost", "max_cls": "M"}, hid) != "", "outposts still only take S and M hulls")
	ok(g.landing.size_lock(s, hull("tender")) != "", "an L hull with no mech bay still can't")
	var bays: Array = Kit.BAYS.filter(func(k): return hull(k) >= 0 and g.sites.kit.deploys(hull(k)))
	ok(bays.size() == Kit.BAYS.size(), "every ship with a mech bay carries it (%s)" % g.sites.kit.bay_names())
	g.S.hull_id = 0
	ok(not g.sites.kit.deploys(), "a small hull leaves the mech behind")
	# saves from the rover days: whoever owned the rover owns the mech
	g.sites.st().rover = {"owned": true, "hp": 1.0, "wrecked": false, "hopper": {"0": 5}}
	ok(g.sites.kit.has_mech() and g.sites.kit.hopper_units() == 5, "an old save's rover is now the mech, ore and all")
	g.sites.st().rover.hopper = {}

## Every frame, load, tool and pose a robot or vehicle can ask for is built.
func test_machine_models():
	var dir := "res://assets/voxel/"         # no voxel layer in a headless run
	var names: Dictionary = preload("res://src/art/voxel_world.gd").UNIT_SPRITES
	var gone: Array = []
	var need := func(nm: String):
		if not ResourceLoader.exists(dir + nm + ".png"):
			gone.append(nm)
	for k in range(g.db.data.UNITS.size()):
		var key := str(g.db.unit(k).key)
		var base := str(names.get(key, "vx_unit_" + key))
		need.call(base)
		if g.machines.FRAMES.has(key):
			for i in range(int(g.machines.FRAMES[key][0])):
				need.call("%s_%d" % [base, i])
		if g.machines.LOADS.has(key):
			for i in range(int(g.machines.LOADS[key])):
				need.call("%s_load%d" % [base, i])
		var spr: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + base + ".json"))
		for tl in spr.get("tools", []):
			for i in range(int(tl.frames)):
				need.call("%s_%d" % [tl.sprite, i])
	for m in g.machines.WALK:
		for pose in ["", "walk", "look", "cheer", "work"]:
			for i in range(120):
				need.call(g.machines.bot_pose(m, pose, i * 0.1, i * 1.7))
	for n in [["legs", 8], ["drill", 7], ["clamp", 7], ["dust", 5], ["back", 4]]:
		for i in range(int(n[1])):
			if str(n[0]) != "back" or i > 0:
				need.call("vx_veh_mech_%s_%d" % [n[0], i])
	for n in ["", "_legs", "_back", "_cage_p", "_cage_s", "_top", "_wreck"]:
		need.call("vx_veh_mech" + n)
	ok(gone.is_empty(), "every robot and mech part has a model (missing: %s)" % ", ".join(gone))
	# a machine shows its load and its work
	var u: Dictionary = g.fleet.new_unit(0, Vector2.ZERO, 0, false)
	for k in range(g.db.data.UNITS.size()):
		if str(g.db.unit(k).key) == "hauler":
			u = g.fleet.new_unit(k, Vector2.ZERO, 0, false)
	var base2 := "vx_unit_hauler"
	var empty: String = g.machines.unit_model(u, "hauler", base2)
	u.cargo[0] = int(g.fleet.capacity(u))
	ok(empty == base2 + "_load0" and g.machines.unit_model(u, "hauler", base2) == base2, "a hauler's bed fills as it loads")

func test_mech_walk():
	var s := wild_with("ashfall")
	var hid := l_hull()
	if s.is_empty() or hid < 0:
		ok(false, "an ash fall site and an L hull")
		return
	g.sites.kit.rv().owned = true
	g.S.credits = 100000.0
	land(s, hid)
	var sc = g.sites.scene()
	ok(sc != null and sc.mech != null, "the mech waits by your ramp at %s" % str(s.name))
	if sc == null or sc.mech == null:
		lift_off(sc)
		return
	var rv = sc.mech
	sc.player.p = rv.p + Vector2(10, 0)
	sc.update_near()
	ok(sc.near != null and str(sc.near.kind) == "sf_mech", "walk up to it and it lets you climb in (%s)" % sc.prompt)
	sc.interact()
	ok(sc.driving() and sc.player.p == rv.p, "strap in")
	# walk: a second at full stick, then let go
	var p0: Vector2 = rv.p
	var top := 0.0
	var far := 0.0
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		rv.p = p0
		rv.speed = 0.0
		rv.ang = d.angle()
		sc.bot = {"move_dir": d}
		var tp := 0.0
		for i in range(60):
			rv.drive(1.0 / 60.0)
			tp = maxf(tp, rv.speed)
		if rv.p.distance_to(p0) > far:
			far = rv.p.distance_to(p0)
			top = tp
	sc.bot = null
	ok(far > 90.0 and top > 112.0, "the mech walks off faster than you run (%d wu, top %d wu/s)" % [int(far), int(top)])
	ok(sc.player.p == rv.p, "you ride along")
	for i in range(90):
		rv.drive(1.0 / 60.0)
	ok(rv.speed < 1.0, "let go and it stands still")
	# the drill arm fills the bin far faster than a backpack
	if not sc.ore_nodes.is_empty():
		var o: Dictionary = sc.ore_nodes[0]
		o.n = 9999
		var got: int = rv.arm(o, 10.0)
		ok(got > g.sites.pack_cap(int(o.res)) / 2, "the drill cuts %d units into the bin in 10 s" % got)
		ok(g.sites.kit.hopper_cap(int(o.res)) == g.sites.pack_cap(int(o.res)) * Kit.HOPPER_PACKS, "the bin holds %d backpacks" % Kit.HOPPER_PACKS)
	# the clamp frees a part the way you do on foot, only faster
	rv.work = {}
	var part := {"p": rv.arm_tip(), "kind": "part", "label": "Test part", "t": 0.0, "done": false}
	sc.salvage_pts.append(part)
	sc.update_near()
	ok(sc.near != null and str(sc.near.kind) == "mech_part", "stop by a wreck and it offers to pull a part free (%s)" % sc.prompt)
	var cut0: int = int(g.sites.st().salvaged)
	sc.interact()
	var secs := 0.0
	while not rv.work.is_empty() and secs < 20.0:
		rv.step_work(0.05)
		secs += 0.05
	ok(part.done and int(g.sites.st().salvaged) == cut0 + 1, "the clamp pulls it free onto your salvage rack")
	ok(secs < sc.cut_time() * 0.6, "in well under the time by hand (%.1f s, %.1f s by hand)" % [secs, sc.cut_time()])
	# it is a work machine: walking into people does them no harm
	if not sc.enemies.is_empty():
		var e: Dictionary = sc.enemies[0]
		var ehp: float = e.hp
		e.p = rv.p + Vector2(8, 0)
		rv.speed = 160.0
		rv.drive(0.05)
		ok(float(e.hp) == ehp and e.p.distance_to(rv.p) > 8.0, "it nudges people aside unhurt")
	# shots hit the mech, not you
	var hp0: float = float(sc.player.hp)
	var r0: float = rv.hp
	sc.hurt_player(50.0, rv.p + Vector2(100, 0))
	ok(float(sc.player.hp) == hp0 and rv.hp < r0, "shots at you hit the mech while you are in it")
	sc.hurt_player(9999.0, rv.p + Vector2(100, 0))
	ok(rv.wrecked and not sc.driving() and g.sites.kit.rv().wrecked, "a wrecked mech throws you out")
	sc.update_near()
	ok(sc.near == null or str(sc.near.kind) != "sf_mech", "a wreck can't be used")
	# take off: the ore goes in the hold and the wreck is patched for a fee
	var held: int = g.sites.kit.hopper_units()
	var room: int = g.sites.hold_room()
	var cargo0: int = g.total(g.S.cargo)
	var cr0: float = float(g.S.credits)
	lift_off(sc)
	ok(g.total(g.S.cargo) - cargo0 == mini(held, room), "taking off unloads the bin into the hold (%d units)" % mini(held, room))
	ok(not g.sites.kit.rv().wrecked and float(g.S.credits) < cr0, "and the crew patch up the wreck for a fee")

## Every crew's troopers, heavy, sniper and boss have a model for every pose
## a fight can ask for, and the gun they hold exists.
func test_foe_looks():
	var missing: Array = []
	var art := func(n: String):
		if not ResourceLoader.exists("res://assets/voxel/%s.png" % n) and not missing.has(n):
			missing.append(n)
	for crew in g.ground.FOES:
		ok(FoeLook.LOOKS.has(crew), "%s: has its looks" % crew)
		for look in FoeLook.LOOKS[crew]:
			var gun := str(FoeLook.LOOKS[crew][look])
			for state in ["patrol", "fight"]:
				for step in range(9):
					var e := {"walk": Gait.STRIDE / 8.0 * step, "moving": step < 8, "state": state}
					art.call(FoeLook.base(crew, look) + "_" + FoeLook.pose(e, "claws" if gun == "" else look))
			if gun != "":
				art.call("vx_chr_gun_" + gun)
				art.call(("vx_chr_gunhip_" if str(Personal.WEAPONS[gun].cls) == "side" else "vx_chr_gunback_") + gun)
				art.call("vx_foot_shield_" + crew)
	ok(missing.is_empty(), "every enemy look has its models (missing %s)" % str(missing.slice(0, 4)))
	ok(FoeLook.look_of({"boss": true, "role": "heavy"}, "rust") == "boss", "a boss looks like the boss")
	ok(FoeLook.look_of({"role": "heavy", "n": 1}, "guard") == "heavy", "a heavy looks like a heavy")
	ok(FoeLook.look_of({"role": "", "n": 1}, "bandit") == "b" and FoeLook.look_of({"role": "", "n": 2}, "bandit") == "", "troopers alternate between two looks")
	ok(FoeLook.look_of({"role": "sniper"}, "husk") == "", "a look the crew lacks falls back to the trooper")

## The slide in a fight (onfoot/rolls.gd): safe while you're down, not while you get
## up; a late one pays; armour says how far, and heavy armour bowls people over.
## The assault walk: planted feet stay put, legs reach no further than they
## can and never cross, at every speed and in every direction.
func test_glide():
	const DT := 1.0 / 60.0
	for speed in [30.0, 67.0, 112.0]:
		for deg in [0, 45, 90, 135, 180, 270]:
			var w := Glide.new()
			var p := Vector2(50, 50)
			var skate := 0.0
			var far := 0.0
			var apart := 99.0
			var steps := 0
			w.step(p, 0.0, DT)
			for i in range(150):
				var at := [w.feet[0].at, w.feet[1].at]
				var down := [w.feet[0].down, w.feet[1].down]
				p += Vector2.from_angle(deg_to_rad(deg)) * speed * DT
				w.step(p, 0.0, DT)
				for k in range(2):
					if down[k] and w.feet[k].down:
						skate = maxf(skate, w.feet[k].at.distance_to(at[k]))
					steps += int(w.feet[k].down and not down[k])
					far = maxf(far, w.feet[k].at.distance_to(p) / Glide.PX)
				var f := Vector2.from_angle(w.hips)
				apart = minf(apart, (w.feet[0].at - w.feet[1].at).dot(Vector2(f.y, -f.x)))
			var how := " at %d, %d degrees" % [int(speed), deg]
			ok(steps > 5 and skate < 0.01, "a planted foot stays put" + how)
			ok(far < 17.0 and apart > 0.0, "the feet stay within reach and never cross (%.1f, %.1f)" % [far, apart] + how)
			ok(absf(w.hips) <= Glide.TWIST + 0.01, "the waist twists no further than it can" + how)
			for i in range(60):
				w.step(p, 0.0, DT)
			ok(w.feet[0].down and w.feet[1].down and not w.going, "you come to a stop on both feet" + how)
	var still := Glide.new()
	still.step(Vector2.ZERO, 0.0, DT)
	for i in range(90):
		still.step(Vector2.ZERO, PI * 0.5, DT)
	ok(absf(angle_difference(still.feet[0].turn, PI * 0.5)) < Glide.LATE, "turn on the spot and your feet step round after you")

func test_rolls():
	const Rolls := preload("res://src/onfoot/rolls.gd")
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "guard", "tier": 2, "seed": 77, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a site")
	var room = g.scenes.mode_node
	var look: Dictionary = g.personal.look()
	var was: Dictionary = look.duplicate()
	var wear := func(k: String):
		for sl in ["helmet", "torso", "legs"]:
			look[sl] = k
		look["pack"] = ""
	for e in room.enemies:
		e.p = Vector2(-900, -900)
		e.stagger = 99.0
	var home: Vector2 = room.player.p
	var dir := Vector2.RIGHT
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:       # the way with room to roll
		var q: Vector2 = room.move(home, d * 60.0, 7.0)
		var clear := true
		for i in range(15):
			clear = clear and not room.blocked(home + d * 10.0 * i, 7.0)
		if clear and q != home:
			dir = d
	var far := {}
	var whole := {}
	for k in [["light", "nightblade"], ["medium", "marine"], ["heavy", "colossus"]]:
		wear.call(k[1])
		ok(Rolls.key_for(g.personal.suit_weight()) == k[0], "%s rolls %s" % [k[1], k[0]])
		room.player.p = home
		room.player.roll = 0.0
		room.player.roll_cd = 0.0
		room.rolls.begin(dir)
		var p := home
		var first := 0.0
		var sec := 0.0
		while room.rolls.busy() and sec < 2.0:
			var q := p
			room.player.roll_cd = maxf(0.0, float(room.player.roll_cd) - 0.02)
			p = room.rolls.move(p, 0.02)
			sec += 0.02
			if first == 0.0:
				first = p.distance_to(q)
		far[k[0]] = p.distance_to(home)
		whole[k[0]] = sec
		ok(first > far[k[0]] / sec * 0.02 * 1.3, "%s: hardest off the mark" % k[0])
	ok(far.light > far.medium and far.medium > far.heavy, "light goes furthest (%.0f, %.0f, %.0f)" % [far.light, far.medium, far.heavy])
	ok(whole.heavy > whole.medium and whole.medium > whole.light, "heavy takes longest (%.2f, %.2f, %.2f s)" % [whole.light, whole.medium, whole.heavy])
	# a blow
	wear.call("marine")
	var r = room.rolls
	var from: Vector2 = home + Vector2(40, 0)
	var life := func() -> float: return float(room.player.hp) + float(room.player.shield)
	room.player.p = home
	r.begin(dir)
	room.player.stam = 40.0
	var hp: float = life.call()
	room.hurt_player(20.0, from, true)
	ok(life.call() == hp and r.cleans == 1 and r.bonus() > 1.0 and float(room.player.stam) == 40.0 + r.BACK, "a roll at the last moment pays")
	room.hurt_player(20.0, from, true)
	ok(r.cleans == 1, "once")
	r.edge = 0.0
	room.player.roll = 0.05
	room.hurt_player(20.0, from, true)
	ok(life.call() == hp and r.cleans == 1, "an early one only keeps you safe")
	room.player.roll = 0.0
	ok(r.getting_up() and not room.melee(), "getting up, you can't strike")
	room.player.reload = 0.0
	room.player.ammo = 5
	r.begin(dir)
	var shots: int = room.bullets.size()
	ok(room.shoot_at(home - dir * 90.0) and room.bullets.size() > shots and int(room.player.ammo) == 4, "you can shoot in a slide")
	for i in range(10):
		r.move(home, 0.02)
	ok(absf(angle_difference(r.face, (-dir).angle())) < 0.3 and room.player.roll_dir == dir, "turned to your aim, sliding on the way you went")
	ok(not room.melee() and not room.grenade(), "but not strike or throw")
	room.player.last_shot = -99.0
	room.player.roll = 0.0
	room.player.roll_cd = 0.1
	room.roll()
	ok(float(room.player.roll) == 0.0 and r.keep > 0.0, "a roll asked for early waits")
	room.hurt_player(20.0, from, true)
	ok(life.call() < hp, "and a blow lands then")
	room.player.roll_cd = 0.0
	room.player.stam = 60.0
	r.step(0.01)
	ok(r.going(), "then it comes")
	# nobody left to fight
	room.player.roll = 0.0
	room.player.roll_cd = 0.0
	room.player.since_hit = 99.0
	ok(not r.at_ease(), "with hostiles about, a slide costs")
	var run := func() -> Array:        # what half a second of sprinting costs, and how far it takes you
		room.player.p = home
		room.player.stam = 50.0
		room.player.stam_t = room.t
		Input.action_press("sprint")
		Input.action_press("move_right" if dir.x > 0.0 else "move_left" if dir.x < 0.0 else "move_down" if dir.y > 0.0 else "move_up")
		for i in range(25):
			room.player.since_hit = 99.0
			room.step_player(0.02)
		for a in ["sprint", "move_right", "move_left", "move_down", "move_up"]:
			Input.action_release(a)
		return [50.0 - float(room.player.stam), room.player.p.distance_to(home)]
	var hard: Array = run.call()
	ok(hard[0] > 5.0 and hard[1] > 50.0, "and so does a sprint (%.1f stamina, %.0f units)" % hard)
	for x in room.enemies:
		x.dead = true
	var easy: Array = run.call()
	ok(easy[0] <= 0.0 and easy[1] > 50.0, "with nobody left you run for free (%.1f, %.0f)" % easy)
	room.player.stam = 50.0
	room.roll()
	ok(r.at_ease() and r.going() and float(room.player.stam) == 50.0 and r.whole() < 0.6, "with nobody after you it is free and quick")
	look.clear()
	look.merge(was)
	g.scenes.exit()

## A site of this type with your slide's armour on, and a way to go in it.
func _site(type: String, foe := "guard", sd := 77) -> Array:
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": type, "foe": foe, "tier": 2, "seed": sd, "wi": int(g.S.current)}, true)
	m.erase("theme")
	gr.st().active = m
	ok(gr.board(), "board a site")
	return [g.scenes.mode_node, m]

## Sliding into people (tackle.gd): down they go, once.
func test_tackle():
	var room = _site("clear")[0]
	var tk = room.tackles
	var home: Vector2 = room.room_centre(room.start_room)
	var dir := Vector2.RIGHT
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		if not room.blocked(home + d * 60.0, 7.0) and room.los(home, home + d * 60.0):
			dir = d
	var plain: Array = room.enemies.filter(func(x): return str(x.role) == "" and not x.boss)
	ok(plain.size() >= 3, "three plain guards to slide into")
	if plain.size() < 3:
		g.scenes.exit()
		return
	for e in room.enemies:
		e.p = Vector2(-900, -900)
	for e in plain:
		for k in ["co", "bot", "wr", "brood"]:
			e.erase(k)
	var look: Dictionary = g.personal.look()
	var was := look.duplicate()
	var falls := {}
	for w in [["light", "nightblade"], ["medium", "marine"], ["heavy", "colossus"]]:
		for sl in ["torso", "legs", "helmet"]:
			look[sl] = w[1]
		for i in range(3):
			plain[i].merge({"hp": 500.0, "p": home + dir * (10.0 + 4.0 * i), "stagger": 0.0, "shield_down": 0.0, "face": (-dir).angle()}, true)
			plain[i].erase("down_t")
		room.player.p = home
		room.rolls.begin(dir)
		room.rolls.move(home, 0.02)
		falls[w[0]] = plain.slice(0, 3).filter(func(e): return tk.down(e)).size()
	ok(falls.light == 1 and falls.medium == 2 and falls.heavy == 3, "heavier armour takes more of them down (%s)" % str(falls))
	var e: Dictionary = plain[0]
	room.t += 0.4
	ok(room.rolls.fallen(e) == 1.0, "flat on their back")
	var hp := float(e.hp)
	room.hurt_enemy(e, 10.0, e.p - dir * 40.0, true)
	ok(is_equal_approx(hp - float(e.hp), 10.0 * tk.DOWN_K), "a hit on somebody down is worth more")
	room.t += 2.0
	e.stagger = 0.0
	e.p = home + dir * 12.0
	ok(room.rolls.fallen(e) == 0.0, "and up again")
	room.rolls.begin(dir)
	room.rolls.move(home, 0.02)
	ok(float(e.stagger) == 0.0 and not tk.down(e), "with their feet planted: no second time so soon")
	# a riot shield, met from the front in light armour
	for sl in ["torso", "legs", "helmet"]:
		look[sl] = "nightblade"
	e.erase("down_t")
	e.merge({"role": "heavy", "p": home + dir * 12.0, "face": (-dir).angle(), "stagger": 0.0, "shield_down": 0.0}, true)
	for q in plain.slice(1):
		q.p = Vector2(-900, -900)
	room.rolls.begin(dir)
	room.rolls.move(home, 0.02)
	ok(not tk.down(e) and float(e.shield_down) > 0.0, "a riot shield stops you, and swings aside")
	look.clear()
	look.merge(was)
	g.scenes.exit()

## Reload again at the right moment (quick_load.gd).
func test_quick_reload():
	var room = _site("clear")[0]
	for e in room.enemies:
		e.dead = true
	var ld = room.loader
	var full: float = ld.full()
	var begin := func():
		room.player.ammo = 1
		room.player.reload = 0.0
		room.reload()
		ok(ld.going(), "a reload begins")
	begin.call()
	room.reload()
	ok(not ld.tried, "a nervous second press doesn't count")
	room.player.reload = full * (1.0 - float(ld.window()[0]) - 0.03)
	ok(ld.now(), "the moment comes")
	room.reload()
	ok(ld.got == 1 and float(room.player.reload) <= ld.REST, "and it is as good as done")
	var going_in: Dictionary = Glide.refill(ld.FROM + 0.02)
	ok(float(going_in.belt) < 0.05 and float(going_in.slam) > 0.3 and Glide.refill(0.3).belt > 0.95, "your hand is at your belt, and home as the moment comes")
	ok(Glide.refill(0.0).over == 0.0 and Glide.refill(1.0).over == 0.0 and Glide.refill(1.0).bolt == 0.0, "from and back to how you hold it")
	for n in range(12):
		room.rolls.animate(1.0 / 60.0)
	var q: Dictionary = room.rolls.joints("aim")
	ok(room.rolls.loads() == q.has("gun") and room.gfx.muzzle_at().is_finite(), "with the gun in your hands")
	room.step_player(ld.REST + 0.01)
	ok(int(room.player.ammo) == int(room.stats().mag), "loaded")
	begin.call()
	room.player.reload = full * 0.7
	room.reload()
	ok(ld.got == 1 and is_equal_approx(float(room.player.reload), full * 0.7), "too early costs you nothing")
	room.player.reload = full * (1.0 - float(ld.window()[0]) - 0.03)
	room.reload()
	ok(ld.got == 1 and float(room.player.reload) > ld.REST, "but the chance")
	for k in Personal.WEAPONS:
		var secs := maxf(0.05, float(Personal.WEAPONS[k].get("reload", 1.0)))
		var w := clampf(ld.LEAST / secs, ld.WIDE, ld.MOST)
		ok(ld.FROM + w < 0.8, "%s leaves something to gain" % k)
	g.scenes.exit()

## Doors you push open or kick in (stations/site_doors.gd).
func test_site_doors():
	var had := 0
	for q in [["clear", "bandit"], ["vault", "guard"], ["defend", "bandit"], ["bounty", "bandit"]]:
		for sd in [5, 77]:
			var room = _site(q[0], q[1], sd)[0]
			var dw = room.doorways
			var cave: bool = str(room.plan.get("theme", "")) == "cave"
			ok(not cave or dw.list.is_empty(), "no doors in a cave")
			had += 0 if dw.list.is_empty() else 1
			var locked: Dictionary = dw._locked()
			for d in dw.list:
				var tile := Vector2i(((d.p as Vector2) / 24.0).floor())
				ok(not locked.has(tile), "never where there is a lock")
				ok(room.vox.has_sprite("vx_kd_%s_%d" % [dw.look, int(round(float(d.half) / 12.0))]), "with a leaf that fits")
			g.scenes.exit()
	ok(had >= 4, "most sites with rooms have some (%d of 6)" % had)
	var room = null
	for sd in [5, 77, 78, 79, 80]:
		room = _site("clear", "bandit", sd)[0]
		if not room.doorways.list.is_empty():
			break
		g.scenes.exit()
	var dw = room.doorways
	var d: Dictionary = dw.list[0]
	var p: Vector2 = d.p
	var n: Vector2 = d.n
	var foes: Array = room.enemies.filter(func(x): return str(x.role) == "" and not x.boss)
	for e in room.enemies:
		e.p = Vector2(-900, -900)
		e.state = "patrol"
	var a := p - n * 20.0
	var b := p + n * 20.0
	ok(not room.los(a, b) and dw.at(p), "shut, you can't see through")
	ok(not room.blocked(p, 6.0), "but it bars nobody's way")
	# walking in is quiet
	room.player.p = p - n * 40.0
	dw.step(0.02)
	for i in range(30):
		room.player.p += n * 2.0
		dw.step(0.02)
	ok(float(d.k) > 0.5 and float(d.burst) < 0.0 and room.los(a, b), "walk up and it opens")
	ok(foes[0].state == "patrol", "and nobody hears")
	room.player.p = p - n * 200.0
	for i in range(120):
		dw.step(0.02)
	ok(float(d.k) == 0.0 and not room.los(a, b), "then it swings shut")
	# a kick
	var near: Dictionary = foes[0]
	var far: Dictionary = foes[1]
	for k in ["co", "bot", "wr", "brood", "dog"]:
		near.erase(k)
		far.erase(k)
	near.merge({"p": p + n * 14.0, "hp": 500.0, "stagger": 0.0}, true)
	far.merge({"p": p + n * 52.0, "hp": 500.0, "stagger": 0.0}, true)
	room.player.p = p - n * 26.0
	room.aim = -n
	ok(not dw.kick(), "not with your back to it")
	room.aim = n
	room.melee_cd = 0.0
	room.melee()
	ok(not dw.boot.is_empty(), "the strike key kicks it")
	for i in range(6):
		dw.step(0.02)
	ok(float(d.burst) >= 0.0 and room.los(a, b), "and it bursts")
	ok(room.tackles.down(near), "whoever stood behind it is flat")
	ok(is_equal_approx(float(far.stagger), dw.STUN_T) or not room.los(p + n * 8.0, far.p), "whoever is further in is stunned for a second")
	ok(near.state == "fight", "and knows about you")
	# a slide
	if dw.list.size() > 1:
		var d2: Dictionary = dw.list[1]
		room.player.p = (d2.p as Vector2) - (d2.n as Vector2) * 12.0
		room.rolls.begin(d2.n)
		dw.step(0.02)
		ok(float(d2.burst) >= 0.0, "a slide goes through one")
	g.scenes.exit()

## Rounds stop at walls thinner than a frame's flight, at any frame rate, and
## nobody pokes a gun through one.
func test_walls():
	var room = _site("clear")[0]
	room.enemies.clear()
	room.allies.clear()
	room.doorways.list.clear()
	var at: Vector2 = room.room_centre(room.start_room)
	room.solids.clear()
	room.covers.clear()
	var wall := Rect2(at + Vector2(30, -40), Vector2(6, 80))
	room.solids.append(wall)
	room.player.p = at - Vector2(40, 0)
	for hz in [30.0, 60.0, 120.0, 240.0]:
		for mine in [true, false]:
			var from: Vector2 = at if mine else at + Vector2(66, 0)
			var way := Vector2.RIGHT if mine else Vector2.LEFT
			var through := false
			for k in range(8):
				var b := {"p": from + way * k, "v": way * room.BULLET_SPEED, "dmg": 1.0, "player": mine, "life": 0.2, "col": Color.WHITE}
				room.bullets = [b]
				while not room.bullets.is_empty():
					room.step_bullets(1.0 / hz)
					through = through or (b.p.x - wall.get_center().x) * way.x > 4.0
			ok(not through, "a thin wall stops %s round at %d frames a second" % ["your" if mine else "their", int(hz)])
	# an enemy hard against the far side: the muzzle is through, the round isn't
	room.player.p = Vector2(wall.position.x - 8.0, at.y)
	var hp: float = room.player.hp
	room.bullets = [{"p": Vector2(wall.position.x - 1.0, at.y), "v": Vector2.LEFT * room.BULLET_SPEED, "dmg": 5.0, "player": false, "life": 0.2, "col": Color.WHITE}]
	room.step_bullets(1.0 / 120.0)
	ok(room.bullets.is_empty() and float(room.player.hp) == hp, "nobody shoots you with a gun poked through a wall")
	# someone standing against a wall can still be hit
	var e: Dictionary = room.spawn_enemy(Vector2(wall.position.x - 7.0, at.y), room.start_room)
	var had: float = e.hp
	room.bullets = [{"p": at - Vector2(20, 0), "v": Vector2.RIGHT * room.BULLET_SPEED, "dmg": 1.0, "player": true, "life": 0.3, "col": Color.WHITE}]
	while not room.bullets.is_empty():
		room.step_bullets(1.0 / 30.0)
	ok(float(e.hp) < had, "and whoever leans on it is still hit")
	g.scenes.exit()

## On a planet a round stops at the face of higher ground, unless it is meant
## for whoever stands at the top of it. Downhill it flies.
func test_cliffs():
	var s := wild_with("ashfall")
	var hid := l_hull()
	g.sites.kit.rv().owned = true
	g.S.credits = 100000.0
	land(s, hid)
	var sc = g.sites.scene()
	ok(sc != null, "down at %s" % str(s.name))
	if sc == null:
		return
	sc.enemies.clear()
	sc.allies.clear()
	var low := Vector2.INF
	var high := Vector2.INF
	for y in range(4, 200):
		for x in range(4, 200):
			var a := (Vector2(x, y) + Vector2(0.5, 0.5)) * 24.0
			var b := a - Vector2(0, 24)
			if low == Vector2.INF and sc.floor_at(a) and sc.floor_at(b) and sc.elev(b) - sc.elev(a) > 0.95:
				low = a
				high = b
	ok(low != Vector2.INF, "a ledge to shoot at on %s" % str(s.name))
	if low != Vector2.INF:
		sc.solids.clear()
		sc.player.p = low + Vector2(0, 600)
		ok(sc.walled(low, high + Vector2(0, -48), sc.elev(low)), "a round from below stops at the cliff")
		ok(not sc.walled(high, low, sc.elev(high)), "from the top it flies down")
		sc.player.p = high
		ok(not sc.walled(low, high, sc.elev(low)), "somebody at the edge can be hit from below")
	lift_off(sc)

## The slide in a station (skid.gd): faster than walking, one into the next,
## up again at a wall.
func test_skid():
	g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "TEST", "sub": ""})
	var x = g.exchange.node
	ok(x != null and "skid" in x, "aboard a station")
	if x == null:
		return
	var sk = x.skid
	x.player.seated = false
	x.player.face = 0.0
	sk.press()
	ok(sk.going() and sk.dir.is_equal_approx(Vector2.RIGHT), "you slide the way you face")
	ok(sk.lead(Vector2.ZERO, 0.02).length() > 2.0, "twice as fast as a walk")
	for i in range(12):
		x.player.p += Vector2(20, 0)
		sk.lead(Vector2.ZERO, 0.02)
	sk.press()
	ok(sk.count == 1 and sk.keep > 0.0, "asked for early, the next waits")
	for i in range(10):
		x.player.p += Vector2(20, 0)
		sk.lead(Vector2.ZERO, 0.02)
	ok(sk.count == 2 and sk.on and sk.going(), "and follows straight on")
	for i in range(6):
		sk.lead(Vector2.ZERO, 0.02)
	ok(not sk.going() and sk.lead(Vector2.RIGHT, 0.02) == Vector2.RIGHT, "a wall stops you, and you walk on")
	Input.action_press("sprint")
	for i in range(12):
		sk.lead(Vector2.RIGHT, 0.02)
	ok(is_equal_approx(sk.lead(Vector2.RIGHT, 0.02).x, g.personal.SPRINT_MULT), "sprint held: you run")
	sk.press()
	ok(sk.lead(Vector2.RIGHT, 0.02).x > sk.FAST, "a slide out of a run is faster")
	Input.action_release("sprint")
	for i in range(12):
		sk.lead(Vector2.RIGHT, 0.02)
	sk.stop()
	ok(sk.lead(Vector2.RIGHT, 0.02) == Vector2.RIGHT, "let go, and you walk again")
	g.exchange._unmount()

## Your joints (rig.gd) and the moves they play (motion.gd): never a jump
## from one frame to the next, whatever follows what.
func test_motion():
	var Rig = load("res://src/onfoot/rig.gd")
	var o: Dictionary = Rig.joints({})
	var stands := true
	for k in o:
		stands = stands and ((o[k][0] as Vector3) - (o[k][1] as Vector3)).length() < 0.6
	ok(stands, "with nothing asked, every joint is where it stands")
	var Heft = load("res://src/onfoot/heft.gd")
	var into := {}                        # how far each has got into a slide two frames after the key
	for w in Heft.KINDS:
		var m = load("res://src/onfoot/motion.gd").new()
		m.heft = Heft.KINDS[w]
		var was := {}
		var worst := 0.0
		var i := 0
		var steps := 0
		var walk = load("res://src/onfoot/glide.gd").new()
		walk.heft = Heft.KINDS[w]
		for step in [["", 0], ["run", 30], ["slide", 21], ["slide", 21], ["run", 20], ["glide", 20], ["run", 15], ["glide", 15], ["slide", 21], ["glide", 15], ["kick", 21], ["glide", 15], ["", 24]]:
			for n in range(int(step[1])):
				i += 1
				walk.step(Vector2(i * 1.2, 0), 0.6, 1.0 / 60.0)
				m.tread = walk.pose(Vector2(i * 1.2, 0), 0.6)
				m.play(step[0], i * 2.6 if step[0] == "run" else float(n) / 21.0, 0.6 if step[0] == "glide" else 0.0, 1.0 / 60.0, 0.6)
				steps += int(m.landed())
				if step[0] == "slide" and n == 1 and not into.has(w):
					into[w] = m.k
				var j: Dictionary = Rig.joints(m.pose())
				for k in j:
					if was.has(k):
						# (a kicking foot may have come from right behind you: it is the fastest thing you do)
						worst = maxf(worst, (j[k][1] as Vector3).distance_to(was[k][1]) * (0.75 if step[0] == "kick" else 1.0))
				was = j
		ok(worst > 0.5 and worst < 10.0, "%s: run, slide, slide, run, aim, run, aim, slide, aim, kick, aim, walk without a jump (%.1f)" % [w, worst])
		ok(steps >= 3 and m.pose().is_empty(), "%s: feet land, and then you stand as ever (%d)" % [w, steps])
		var low := INF
		var top := 0.0
		for n in range(32):
			var z: float = (Rig.joints(m.Moves.run(n / 32.0, false, Heft.KINDS[w])).head[1] as Vector3).z
			low = minf(low, z)
			top = maxf(top, z)
		ok(top - low < 3.5, "%s: your head stays level in a run (%.1f)" % [w, top - low])
	ok(into.light == into.heavy and into.medium == into.heavy, "heavy answers the key as fast as light")
	# the gun: from low to the hip to the sights and back, your hands on it all the way
	for long in [true, false]:
		var walk = load("res://src/onfoot/glide.gd").new()
		var gun := Vector3.INF
		var jump := 0.0
		var off := 0.0
		var sights := 0.0
		for n in range(90):
			sights = move_toward(sights, 1.0 if n > 20 and n < 50 else 0.0, 1.0 / 9.0)
			walk.carry(1.0 / 60.0, n < 75, sights)
			var j: Dictionary = Rig.joints(walk.hold({}, long, 1.0))
			if gun != Vector3.INF:
				jump = maxf(jump, gun.distance_to(j.gun[1]))
			gun = j.gun[1]
			var fore: Array = j.forer
			off = maxf(off, ((fore[1] as Vector3) + (fore[2] as Basis) * Vector3(0, 0, Rig.HAND - Rig.ELBOW)).distance_to(gun))
			if n == 49:
				ok(gun.distance_to(walk.HOLDS[long].eye[0]) < 1.6, "aiming, it is where the gun's model has it")
		ok(jump > 0.3 and jump < 3.0, "a gun comes up and goes down without a jump (%.1f)" % jump)
		ok(off < 4.0, "and stays in your hand (%.1f)" % off)

## Recoil, hits, near misses and their sounds (gun_feel.gd): they answer
## what happens and never touch the site's dice.
func test_gun_feel():
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "guard", "tier": 2, "seed": 77, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a site")
	var room = g.scenes.mode_node
	var feel = room.feel
	for n in ["foe_light", "foe_smg", "foe_rifle", "foe_shotgun", "foe_dmr", "foot_hit", "foot_squelch", "foot_kill", "foot_ward", "foot_hurt", "foot_wall", "foot_ricochet", "foot_whizz", "foot_roll", "foot_land", "mag_out", "mag_in", "bolt", "dry"]:
		ok(g.audio.streams.has(n), "%s has its sound" % n)
	for n in ["vx_act_pock", "vx_act_plate", "vx_act_ichor"]:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % n), "%s is built" % n)
	for crew in FoeLook.LOOKS:
		for look in FoeLook.LOOKS[crew]:
			var k := str(FoeLook.LOOKS[crew][look])
			ok(k == "" or feel.FOE_SFX.has(feel.kin(k)), "%s %s: its gun has a report" % [crew, look])
	var W: Dictionary = Personal.WEAPONS
	ok(feel.weight(W.shotgun) > feel.weight(W.rifle) and feel.weight(W.rifle) > feel.weight(W.pistol), "heavier guns kick harder")
	# an enemy's beam that is never drawn (out of sight) still ends cleanly
	room.bullets = [{"p": room.player.p + Vector2(4000, 0), "v": Vector2(100, 0), "dmg": 1.0, "player": false, "life": 0.001, "col": Color.RED, "shot": "beam"}]
	var trails: int = room.trails.size()
	room.step_bullets(0.02)
	ok(room.bullets.is_empty() and room.trails.size() == trails + 1, "a beam fired out of sight leaves its trail")
	# a shot kicks and shoves the view back
	room.aim = Vector2.RIGHT
	room.player.ammo = 5
	room.player.cool = 0.0
	ok(room.fire() and feel.kick > 0.0 and feel.offset().x < 0.0, "a shot kicks the gun and shoves the view back")
	for i in range(60):
		feel.step(1.0 / 60.0)
	ok(feel.kick == 0.0 and feel.offset().length() < 0.1, "and both settle")
	# hits: flinch away, and a marker that tells a hit from a kill
	var e: Dictionary = {}
	for q in room.enemies:
		if str(q.role) == "":
			e = q
			break
	ok(not e.is_empty(), "a trooper to shoot")
	if e.is_empty():
		return
	e.boss = false
	e.hp = float(e.max_hp)
	var dice: int = room.rng.state
	room.hurt_enemy(e, 5.0, e.p - Vector2(100, 0))
	ok((e.flinch as Vector2).x > 0.0 and str(feel.marks[0].k) == "hit", "a hit rocks them away from you and marks the crosshair")
	feel.marks = []
	room.hurt_enemy(e, 1.0, e.p - Vector2(100, 0), false, false)
	ok(feel.marks.is_empty(), "your crew's hits don't mark your crosshair")
	feel.wall(room.player.p, Vector2.UP * 900.0, 21.0, "tracer")
	feel.hurt(room.player.p + Vector2(100, 0), 10.0, false)
	feel.other_shot(e, 0.0, "rifle", Color.RED)
	ok(feel.hurts.size() == 1 and absf(float(feel.hurts[0].a)) < 0.01, "you see which side you were hit from")
	ok(room.rng.state == dice, "none of it rolls the site's dice")
	room.hurt_enemy(e, 9999.0, e.p - Vector2(100, 0))
	ok(e.dead and str(feel.marks[0].k) == "kill", "a kill has its own marker")
	ok(feel.slow(0.1) == 0.1, "the clock never holds in the tests")
	room.leave()

## Soldiers fight as a crew (foe_tactics.gd): bursts, reloads, one keeping
## you down, falling back hurt, ducking from your fire.
func test_foe_tactics():
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "guard", "tier": 3, "seed": 77, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a site")
	var room = g.scenes.mode_node
	var tac = room.tactics
	for crew in FoeLook.LOOKS:
		for look in FoeLook.LOOKS[crew]:
			var k := str(FoeLook.LOOKS[crew][look])
			ok(k == "" or room.feel.kin(k) == "dmr" or tac.GUNS.has(room.feel.kin(k)), "%s %s: knows how to fire a %s" % [crew, look, k])
	room.enemies.clear()
	room.covers.clear()
	room.t = 20.0
	var c: Vector2 = room.room_centre(room.start_room)
	room.player.p = room.clear_spot(c)
	room.player.hp = 1.0e6
	var e: Dictionary = room.spawn_enemy(c + Vector2(70, 0), room.start_room, "")
	e.n = 0
	e.state = "fight"
	ok(room.sees(e), "they see you")
	ok(room.feel.kin(room.feel.foe_gun(e)) == "rifle", "a trooper with a rifle")
	# same rounds a second as before, but in bursts, with reloads between
	var n := 0
	var pause := 0.0
	var loads := 0
	var was := false
	var secs := 60
	for i in range(secs * 60):
		room.t += 1.0 / 60.0
		e.p = c + Vector2(70, 0)
		room.bullets.clear()
		room.step_enemy(e, 1.0 / 60.0)
		n += room.bullets.size()
		var now: bool = float(e.get("load", 0.0)) > 0.0
		loads += int(now and not was)
		was = now
		pause = maxf(pause, float(e.cool))
	var want := float(e.rate) / 1.1 * secs
	ok(n > want * 0.75 and n < want * 1.2, "about as many rounds a minute as one at a time (%d, %d)" % [n, int(want)])
	ok(loads >= 2 and pause > 1.0, "in bursts, with reloads between")
	# badly hurt: falls back, once
	e.hp = float(e.max_hp) * 0.3
	e.load = 0.0
	tac.act(e, room.target_of(e), 58.0, 1.0 / 60.0)
	ok(float(e.back) > 0.0 and (e.to as Vector2).distance_to(room.player.p) > e.p.distance_to(room.player.p), "badly hurt, they fall back (%s, %s)" % [str(e.get("back")), str(e.to - e.p)])
	e.back = 0.0
	tac.act(e, room.target_of(e), 58.0, 1.0 / 60.0)
	ok(float(e.back) == 0.0, "but only once")
	# keeping you down takes a mate, and not on easy sites
	e.seen_t = room.t
	e.seen_p = room.player.p
	ok(not tac._may_pin(e), "nobody pins you alone")
	var o: Dictionary = room.spawn_enemy(c + Vector2(60, 30), room.start_room, "")
	o.state = "fight"
	ok(tac._may_pin(e), "with a mate they keep you down")
	m.tier = 1
	room.mission.tier = 1
	ok(room.tier_n() > 1 or not tac._may_pin(e), "easy sites don't")
	# your rounds beside someone in cover
	room.covers.append(Rect2(e.p - Vector2(16, 6), Vector2(8, 12)))
	ok(room.cover_mult(e.p, room.player.p) < 1.0, "in cover")
	tac.scare(room.player.p + Vector2(0, 14), e.p + Vector2(0, 14))
	ok(float(e.get("scared", 0.0)) > 0.0, "a near miss keeps his head down")
	e.scared = 0.0
	tac.scare(room.player.p + Vector2(0, 14), e.p + Vector2(0, 14))
	ok(float(e.scared) == 0.0, "but not again at once")
	room.leave()

## Every action pose has its models for each torso and pair of legs, every foe
## its falls, and what is in the hands exists.
func test_act_models():
	var missing: Array = []
	var art := func(n: String):
		if not ResourceLoader.exists("res://assets/voxel/%s.png" % n) and not missing.has(n):
			missing.append(n)
	var torsos: Array = []
	var trousers: Array = []
	for f in DirAccess.get_files_at("res://assets/voxel"):
		var n := f.trim_suffix(".import")
		if n.begins_with("vx_chr_arms_") and n.ends_with("_rifle.png"):
			torsos.append(n.trim_prefix("vx_chr_arms_").trim_suffix("_rifle.png"))
		elif n.begins_with("vx_chr_legs_") and n.ends_with("_idle.png"):
			trousers.append(n.trim_prefix("vx_chr_legs_").trim_suffix("_idle.png"))
	ok(torsos.size() > 20 and trousers.size() > 20, "found the suits to check")
	var steps := ["idle", "walk0", "walk0h", "walk1", "walk1h"]
	var poses: Array = ["act:swing1:slide", "act:swing1:kneel", "act:rifle:slide:gun", "act:aim:slide:gun", "act:low:slide:gun", "act:lowp:slide:gun", "act:rifle:kneel:gun", "act:work0:kneel:low_torch_0", "act:work1:kneel:low_torch_1", "act:work0:kneel:low_blade_0", "act:work1:kneel:low_blade_1"]
	for legs in steps:
		for a in ["type0", "type1", "swing0:baton_0", "swing1:baton_1", "heal:medpen", "heal:snack", "load:gun", "loadp:gun", "rifle:tool_cutter", "rifle:tool_drill_0", "rifle:tool_drill_1", "type1:slate"]:
			var w: PackedStringArray = a.split(":")
			poses.append("act:%s:%s%s" % [w[0], legs, ":" + w[1] if w.size() > 1 else ""])
	for ps in poses:
		var a: Dictionary = Acts.parse(ps)
		art.call(Acts.body_model(a))
		for tor in torsos:
			art.call(Acts.arms_model(a, tor))
		for lg in trousers:
			art.call(Acts.legs_model(a, lg))
		if str(a.tool) not in ["", "gun"]:
			art.call("vx_act_" + str(a.tool))
	for crew in FoeLook.LOOKS:
		for look in FoeLook.LOOKS[crew]:
			for k in ["fall0", "fall1", "down"]:
				art.call("vx_act_foe_%s%s_%s" % [crew, "" if look == "" else "_" + str(look), k])
	ok(missing.is_empty(), "every action pose and fall has its models (%d missing: %s)" % [missing.size(), str(missing.slice(0, 5))])
	# the slide: on your feet at both ends, leaning back between them, all of you, and your gun with you
	var Tumble := Acts.Tumble
	ok(absf(Tumble.angle(0.0)) < 0.01 and absf(Tumble.angle(1.0)) < 0.01 and Tumble.angle(0.5) < -0.4 and absf(Tumble.lift(0.0)) < 0.01 and absf(Tumble.lift(1.0)) < 0.01, "a slide leans you back and ends on your feet")
	var vox = preload("res://src/art/voxel.gd").new(g)
	vox.view_tan = 1.6
	var look := {"torso": "oni", "legs": "oni", "helmet": "oni", "pack": "fieldpack", "guns": [{"key": "rifle"}, {"key": "pistol"}], "gun": 0}
	g.personal.draw(vox, Vector2.ZERO, 0.0, 0.0, 0.0, Tumble.pose(0.5), look, 0.0, Tumble.angle(0.5))
	ok(vox.queue.size() > 6 and vox.queue.all(func(q): return q.size() > 10 and absf(q[5].g - vox.LIMB_G) < 0.001), "every piece you wear leans back with you")
	var had: Array = []
	for hands in ["", "rifle"]:
		vox.queue.clear()
		look.guns = [] if hands == "" else [{"key": "rifle"}]
		g.personal.draw(vox, Vector2.ZERO, 0.0, 0.0, 0.0, Tumble.pose(0.5, hands), look, 0.0, Tumble.angle(0.5))
		had.append(vox.queue.size())
	ok(had[1] == had[0] + 1, "and the gun in your hands (%s)" % str(had))
	vox.free()
	ok(Acts.parse("rifle_walk0").is_empty(), "an ordinary pose is left alone")
