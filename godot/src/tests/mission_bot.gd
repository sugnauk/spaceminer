extends RefCounted
## Mission playtest bot (dev): plays space board missions and combat ladder
## rungs the way a player would, through the real simulation (sim_step with
## thrust, the trigger and the autopilot), instead of the suite's shortcuts.
## Each run starts fresh, flies the ship its tier expects (tiers.gd), takes
## one mission, travels there and then flies, mines and fights until the
## mission ends or a time limit passes. It prints one line per run: outcome,
## minutes, deaths, lowest hull, pay and pay per minute.
## Run: godot --headless --path godot -- --smoke --mission-bot [--mb-kinds extract,convoy] [--mb-tiers 0,1] [--mb-reps 2]

var g
var t
var deaths := 0
var min_hull := 1.0
var log_lines: Array = []
var trace := "--mb-trace" in OS.get_cmdline_user_args()
var free_fuel := "--mb-fuel" in OS.get_cmdline_user_args()   # refill the tank (to test the missions apart from fuel)
var dry_t := 0.0

## Ship each tier expects (tiers.gd SHIP_TEXT): starter, bought small,
## medium, large, large/proven.
const HULL_KEYS := ["prospector", "kestrel", "lancer", "paragon", "worldbreaker"]
const LIMIT := [480.0, 540.0, 600.0, 720.0, 840.0]   # seconds before a run counts as stuck
const DT := 1.0 / 20.0

func _init(game, tests):
	g = game
	t = tests

func _arg(name: String, def: String) -> String:
	var a := OS.get_cmdline_user_args()
	for i in range(a.size() - 1):
		if a[i] == name:
			return a[i + 1]
	return def

func run():
	g.damage.spread.auto = not "--mb-ignore" in OS.get_cmdline_user_args()      # it answers the damage alarms like a person, or flies on regardless
	if "--mb-dps" in OS.get_cmdline_user_args():
		for tier in range(5):
			setup(tier)
			print("  %-10s gun dps vs fighter %d, gunship %d, destroyer %d; hull %d" % [g.db.hull(int(g.S.hull_id)).name, int(g.ship.gun_dps(g.ship.guns(), "fighter")), int(g.ship.gun_dps(g.ship.guns(), "gunship")), int(g.ship.gun_dps(g.ship.guns(), "destroyer")), int(g.combat.flag_max())])
		return
	if "--mb-board" in OS.get_cmdline_user_args():
		board()
		return
	if "--mb-act3" in OS.get_cmdline_user_args():
		g.bus.ship_destroyed.connect(_on_destroyed)
		act3(int(_arg("--mb-tiers", "2")), int(_arg("--mb-act3", "0")))
		return
	var kinds: PackedStringArray = _arg("--mb-kinds", "ladder,extract,jumpers,salvage,prospect,convoy,blockade").split(",")
	var tiers: Array = Array(_arg("--mb-tiers", "0,1,2,3,4").split(",")).map(func(x): return int(x))
	var reps := int(_arg("--mb-reps", "1"))
	g.bus.ship_destroyed.connect(_on_destroyed)
	print("== mission bot")
	print("  %-9s %-9s %-10s %-8s %5s %6s %5s %8s %7s  %s" % ["kind", "tier", "hull", "result", "min", "deaths", "hull", "pay", "cr/min", "notes"])
	for kind in kinds:
		for tier in tiers:
			for rep in range(reps):
				seed(1000 + (rep + int(_arg("--mb-seed", "0"))) * 77 + tier * 13 + hash(kind) % 1000)
				var r: Dictionary = play(kind, tier)
				var pm: float = float(r.pay) / maxf(0.5, float(r.mins))
				print("  %-9s %-9s %-10s %-8s %5.1f %6d %4d%% %8s %7s  %s" % [kind, g.jobs.TIER_NAMES[tier], r.hull, r.result, r.mins, r.deaths, int(r.min_hull * 100), g.fmt(r.pay), g.fmt(pm), r.notes])

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) == "player":
		deaths += 1

func _hull(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).get("key", "")) == key or str(g.db.hull(i).name).to_lower() == key:
			return i
	return 0

func setup(tier: int):
	t.fresh()
	g.smoke = true
	g.S.credits = 5.0e6
	g.S.unlocked = maxi(int(g.S.unlocked), 3)
	for f in ["concord", "rust"]:
		g.S.standing[f] = 85.0
	var keys: PackedStringArray = _arg("--mb-hulls", ",".join(HULL_KEYS)).split(",")
	var h := _hull(keys[tier])
	if not g.S.hull_owned.has(h):
		g.S.hull_owned.append(h)
	g.S.hull_id = h
	g.ship.compute()
	g.S.flag_hp = g.combat.flag_max()
	g.S.fuel = g.fuel.cap()
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	g.S.worlds[int(g.S.current)].warships = []
	deaths = 0
	min_hull = 1.0
	dry_t = 0.0

func make(kind: String, tier: int) -> Dictionary:
	if kind == "ladder":
		var rung := clampi(tier, 0, g.ladder.RUNGS.size() - 1)
		return g.ladder.make_offer(rung)
	for attempt in range(40):
		var c: Dictionary = g.S.contracts
		var o := {"id": int(c.get("next", 1)), "faction": str("concord"), "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
		c.next = int(o.id) + 1
		var reward := {"credits": 0.0, "items": {}, "rep": 10.0}
		if g.jobs.make(o, reward, 2):
			o.reward = reward
			return o
	return {}

func foes() -> Array:
	var out: Array = []
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if g.combat.foe_of_player(s) and not s.get("disabled", false):
			out.append(s)
	return out

func nearest(list: Array, p: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for s in list:
		var d: float = p.distance_to(s.p)
		if d < bd:
			bd = d
			best = s
	return best

## Thrust toward a point, easing off as you arrive.
func steer_to(p: Vector2, stop := 30.0) -> Vector2:
	var to: Vector2 = p - g.S.player
	var d := to.length()
	if d < stop:
		# brake
		return -g.S.velocity.normalized() * clampf(g.S.velocity.length() / 80.0, 0.0, 1.0)
	if d > 2500.0:
		g.set_waypoint(p)
		g.ship.autopilot = true
		return Vector2.ZERO
	g.ship.autopilot = false
	var want: Vector2 = to.normalized() * clampf(d / 3.0, 60.0, 600.0)
	var dv: Vector2 = want - g.S.velocity
	return g.ship.avoid(dv.normalized() * clampf(dv.length() / 60.0, 0.0, 1.0))

## Dogfight: hold about 230 out, circle and fire.
func fight(s: Dictionary) -> Vector2:
	var to: Vector2 = s.p - g.S.player
	var d := to.length()
	g.dogfight.face_at = s.p
	var want: Vector2
	if d > 280.0:
		want = to.normalized() * clampf(d, 150.0, 500.0)
	elif d < 160.0:
		want = -to.normalized() * 200.0
	else:
		want = to.normalized().orthogonal() * 180.0
	var dv: Vector2 = want - g.S.velocity
	g.ship.autopilot = false
	return dv.normalized() * clampf(dv.length() / 50.0, 0.0, 1.0)

## A pirate ambush (flight/ambush.gd), refused: kind "ambush" fights it out,
## "snare" goes for the snare ship and hops away. Core for tier 0, frontier
## for 1, the Outer Rim above. --mb-crew pack|guns|boarders picks the crew.
func ambush(kind: String, tier: int) -> Dictionary:
	setup(tier)
	var te = g.travel_events
	te.rng.seed = randi()
	g.lightspeed.phase = ""
	g.S.play_time = 100000.0
	g.S.player = Vector2(0, -9000)
	g.S.velocity = Vector2.ZERO
	g.S.cargo[0] = 30
	te.queue("ambush", int(g.S.current))
	te.ev.sec = ["core", "frontier", "outer", "outer", "outer"][tier]
	var ks: Array = te.amb.CREWS.keys()
	for i in range(60):
		var was: int = te.rng.state
		if _arg("--mb-crew", "") in ["", str(ks[te.rng.randi() % ks.size()])]:
			te.rng.state = was
			break
	te.start()
	var crew := str(te.ev.crew)
	var n: int = te.ev.ships.size()
	te.last_result = {}
	var c0 := float(g.S.credits)
	var secs := 0.0
	while secs < 240.0 and not te.ev.is_empty():
		secs += DT
		if secs > 6.0 and str(te.ev.stage) == "prompt":
			te.answer(true)
		var list: Array = te.pirates_left() if str(te.ev.get("stage", "")) == "active" else []
		var s := nearest(list, g.S.player)
		if kind == "snare" and not te.amb.snare().is_empty():
			s = te.amb.snare()
		g.input_dir = Vector2.ZERO
		if kind == "snare" and str(te.ev.stage) == "active" and te.amb.drive_free():
			if not g.lightspeed.busy():
				g.lightspeed.press()
		elif not s.is_empty():
			g.input_dir = fight(s)
			g.bot_fire = true
		g.sim_step(DT)
		if "--mb-trace" in OS.get_cmdline_user_args() and fmod(secs, 2.0) < DT and not te.ev.is_empty():
			print("    %4.0f s  at %s going %d  " % [secs, (g.S.player as Vector2).round(), g.S.velocity.length()], te.pirates_left().map(func(o): return "%s %d%% %d m%s" % [o.cls, int(100.0 * float(o.hp) / g.combat.hp_cap(o)), int((o.p as Vector2).distance_to(g.S.player)), " runs" if o.get("flee", false) else ""]))
		min_hull = minf(min_hull, g.combat.flag_hp() / g.combat.flag_max())
	g.bot_fire = false
	g.input_dir = Vector2.ZERO
	return {"hull": str(g.db.hull(int(g.S.hull_id)).name), "result": str(te.last_result.get("outcome", "timeout")), "mins": secs / 60.0, "deaths": deaths, "min_hull": min_hull,
		"pay": float(g.S.credits) - c0, "notes": "%s, %d ships, %s%s" % [crew, n, str(te.last_result.get("text", "")).left(40), ", cargo stolen" if int(g.S.cargo[0]) < 30 else ""]}

func play(kind: String, tier: int) -> Dictionary:
	if kind in ["ambush", "snare"]:
		return ambush(kind, tier)
	setup(tier)
	if kind == "mine":
		return mine(tier)
	if kind == "battle":
		return battle(tier)
	var o := make(kind, tier)
	var res: Dictionary = {"hull": str(g.db.hull(int(g.S.hull_id)).name), "result": "nooffer", "mins": 0.0, "deaths": 0, "min_hull": 1.0, "pay": 0.0, "notes": ""}
	if o.is_empty():
		return res
	var notes: Array = []
	if int(o.tier) != tier:
		notes.append("tier fitted to %s" % g.jobs.TIER_NAMES[int(o.tier)])
	var pay := float(o.reward.credits)
	res.pay = pay
	var wi := int(o.planet)
	if wi != int(g.S.current):
		var j: int = g.jobs.jumps(int(g.S.current), wi)
		notes.append("%s, %d jump%s" % [g.db.planets[wi].name, j, "" if j == 1 else "s"])
		if not g.progress.planet_open(wi):
			g.progress.open_system(g.db.system_of(wi))
			notes.append("uncharted system")
		g.travel(wi)
		g.S.fuel = g.fuel.cap()      # you'd top up at the station you arrive at
		g.S.worlds[wi].warships = g.S.worlds[wi].get("warships", []).filter(func(s): return not g.combat.foe_of_player(s))
	g.S.contracts.active.append(o)
	g.jobs.on_accept(o)
	var cr0 := float(g.S.credits)
	var tt := 0.0
	var stuck_why := ""
	var limit: float = LIMIT[tier]
	var spawned_at := -1.0
	while tt < limit:
		if not g.S.contracts.active.has(o):
			break
		var trig := false
		var aim := false
		var aim_at := Vector2.ZERO
		var dir := Vector2.ZERO
		g.dogfight.face_at = null
		if g.combat.flag_down():
			g.sim_step(DT)
			tt += DT
			continue
		var tg: Dictionary = g.jobs.target(o)
		if not tg.is_empty() and int(tg.planet) != int(g.S.current) and g.progress.planet_open(int(tg.planet)):
			notes.append("flew to %s at %.1f min" % [g.db.planets[int(tg.planet)].name, tt / 60.0])
			g.travel(int(tg.planet))
			g.S.fuel = g.fuel.cap()
			continue
		var fs := foes()
		var near := nearest(fs, g.S.player)
		var near_d: float = INF if near.is_empty() else g.S.player.distance_to(near.p)
		match kind:
			"blockade":
				# run straight in, fight only what gets in the way
				dir = steer_to(o.site, 60.0)
				if g.S.player.distance_to(o.site) < g.jobs.DOCK_R * 1.2:
					dir = -g.S.velocity.normalized() * clampf(g.S.velocity.length() / 40.0, 0.0, 1.0)
				trig = near_d < 380.0
			"convoy":
				if near_d < 900.0:
					dir = fight(near)
					trig = near_d < 400.0
				else:
					dir = steer_to(tg.p + Vector2(0, 80) if not tg.is_empty() else o.site, 60.0)
			"extract":
				var cap := int(g.ship.st.cap)
				var full: bool = g.total(g.S.cargo) >= cap
				var have := int(g.S.cargo[int(o.res)])
				var need := int(o.n) - int(o.get("got", 0))
				var rock: Dictionary = g.jobs.prize_rock(o)
				if near_d < 600.0 and not full:
					dir = fight(near)
					trig = near_d < 400.0
				elif full or (have >= need) or (rock.is_empty() and have > 0 and g.rocks.nearest(wi, g.S.player, 500.0, Callable(), true).is_empty()):
					# head home to deliver
					dir = steer_to(tg.p if (str(tg.get("label", "")).begins_with("BRING") or str(tg.get("label", "")).begins_with("HAND IN")) else g.fleet.dropoff(g.world(), g.S.player).p, 20.0)
				else:
					var loose: Dictionary = g.rocks.nearest(wi, g.S.player, 500.0, Callable(), true)
					if not loose.is_empty():
						dir = steer_to(loose.p, 20.0)
					elif not rock.is_empty():
						var d: float = g.S.player.distance_to(rock.p)
						dir = steer_to(rock.p, float(rock.size) + 90.0)
						if d < float(g.ship.st.range) + float(rock.size):
							trig = true
							aim = true
							aim_at = rock.p
					elif not tg.is_empty():
						dir = steer_to(tg.p, 10.0 if str(tg.label).begins_with("LOOSE") else 40.0)
			_:
				# jumpers, ladder (combat), salvage, prospect
				if near_d < 700.0:
					dir = fight(near)
					trig = near_d < 400.0
				elif not tg.is_empty() and int(tg.planet) == int(g.S.current):
					dir = steer_to(tg.p, 30.0 if kind in ["salvage", "prospect"] else 200.0)
		g.input_dir = dir
		if dir != Vector2.ZERO:
			g.S.facing = dir.angle() if g.dogfight.face_at == null else g.S.facing
		g.sim_step(DT, trig, aim, aim_at)
		tt += DT
		if float(g.S.fuel) <= 0.0:
			dry_t += DT
			if free_fuel:
				g.S.fuel = g.fuel.cap()
		elif free_fuel and float(g.S.fuel) < g.fuel.cap() * 0.2:
			g.S.fuel = g.fuel.cap()
		if trace and fmod(tt, 15.0) < DT:
			for s2 in fs:
				print("      foe %s %s hp %d/%d d %d tgt %s dis %s fac %s" % [str(s2.id), str(s2.cls), int(s2.get("hp", 0)), int(s2.get("max", s2.get("hp_max", 0))), int(g.S.player.distance_to(s2.p)), str(g.pilot.targetable(s2)), str(s2.get("disabled", false)), str(s2.fac)])
			for b in g.ship.bodies(int(g.S.current)):
				if g.S.player.distance_to(b[0]) < float(b[1]) + 60.0:
					print("    touching body at %s r %d" % [str(b[0]), int(b[1])])
			for r in g.rocks.query(int(g.S.current), g.S.player, 80.0):
				print("    rock near size %d at %s" % [int(r.size), str(r.p)])
			print("    t=%3ds pos %s v %d tgt %s d %d ap %s wp %s foes %d near %d hull %d%% cruise %s fuel %s rescue %s in %s ring %s border %d bd %d" % [int(tt), str(g.S.player.round()), int(g.S.velocity.length()), str(tg.get("label", "")), int(g.S.player.distance_to(tg.get("p", g.S.player))), str(g.ship.autopilot), str(g.waypoint), fs.size(), int(near_d) if near_d < INF else -1, int(g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()) * 100), str(g.ship.cruising()), str(g.S.fuel), str(g.rescue_active()), str(g.input_dir), str(g.rocks.ring(int(g.S.current)).c), int(g.ship.border()), int(g.S.player.distance_to(g.ship.border_centre()))])
		min_hull = minf(min_hull, g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()))
	g.input_dir = Vector2.ZERO
	g.ship.autopilot = false
	var done: bool = not g.S.contracts.active.has(o)
	var failed: bool = done and g.mlog.count(g.jobs.log_key(o), "failed") > 0
	res.result = ("failed" if failed else "done") if done else "timeout"
	if not done:
		var tg2: Dictionary = g.jobs.target(o)
		notes.append("progress %d%%, %s" % [int(g.economy.progress_of(o) * 100), str(tg2.get("label", "?")) + " " + g.jobs.where_text(o)])
		if kind == "extract":
			notes.append("got %d/%d, cargo %d" % [int(o.get("got", 0)), int(o.n), int(g.S.cargo[int(o.res)])])
	res.mins = tt / 60.0
	res.deaths = deaths
	res.min_hull = min_hull
	res.pay = float(g.S.credits) - cr0 if done and not failed else pay
	if dry_t > 0.0:
		notes.append("OUT OF FUEL at %.1f min (%ds dry)" % [(tt - dry_t) / 60.0, int(dry_t)])
	res.notes = "; ".join(notes)
	return res

## What the Contracts app shows a new player, and after a few ship buys.
## A fleet battle (galaxy/fleet_battle.gd) where you are, on the defenders'
## side: how long it runs, who wins, your kills and losses. --mb-idle keeps
## you out of the fight, to see it without your help; --mb-str 110,100 sets
## the two sides' sim strengths. The pilot is a careful one: it falls back to
## the safe line at half hull and out again once patched up, and its battle
## ends when it is shot down; --mb-reckless never falls back and always comes
## back out. --mb-ph n starts in a later phase, --mb-secs stops early, --mb-nogoals ignores the objectives, --mb-siege makes it a full siege with titans (galaxy/titans.gd), --mb-giants one with motherships (galaxy/mother_siege.gd), --mb-trace lists them. --mb-ult starts with a full war charge. --mb-capital parks a Bastion with three Kestrels aboard behind
## the line and flies from it. Targets (plan section 4): 4 to 8 kills, under
## one ship lost a battle, the capital lost in under 1 in 10.
func battle(tier: int) -> Dictionary:
	var ss: PackedStringArray = _arg("--mb-str", "110,100").split(",")
	var idle := "--mb-idle" in OS.get_cmdline_user_args()
	var reckless := "--mb-reckless" in OS.get_cmdline_user_args()
	var capital := "--mb-capital" in OS.get_cmdline_user_args()
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = float(ss[1])
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": float(ss[0]), "from": si, "t": 0.0}
	var e: Dictionary = g.gevents.open(si)
	e.siege = "--mb-siege" in OS.get_cmdline_user_args() or "--mb-giants" in OS.get_cmdline_user_args()
	e.giants = "--mb-giants" in OS.get_cmdline_user_args()
	if _arg("--mb-land", "") != "":
		e.land = Array(_arg("--mb-land", "").split("+"))       # which battlefield (battlefields.gd)
	e.tier = mini(tier + 1, 4)       # what a battle in open space offers this ship
	seed(9000 + tier * 13 + int(_arg("--mb-seed", "0")) * 77)      # setup() starts every run on the same seed
	g.battle.rng.seed = randi()
	g.pilot.rng.seed = randi()
	if "--mb-ult" in OS.get_cmdline_user_args():
		g.abilities.st().charge = g.ults.FULL
	if not idle:
		g.gevents.join(int(e.id))
	g.S.player = e.p + (Vector2(300, 0) if not idle else Vector2(300, 1900))
	if capital:
		var kes := _hull("kestrel")
		var bas := _hull("bastion")
		for h in [kes, bas]:
			if not g.S.hull_owned.has(h):
				g.S.hull_owned.append(h)
		g.ownership.st().spares[str(kes)] = 2
		g.flagship.st().stowed[str(bas)] = [kes, kes, kes]
		g.S.hull_id = bas
		g.ship.compute()
		g.S.flag_hp = g.combat.flag_max()
		g.S.player = e.p - g.battle.OUT * 1150.0
		g.S.velocity = Vector2.ZERO
		g.flagship.launch(kes)
	if g.battle.cur.is_empty():
		g.battle.muster(e)
	e.bt.ph = int(_arg("--mb-ph", "0"))      # start later on
	var falls := 0
	var back := false
	var cap_low := 1.0
	var cap_lost := false
	var tt := 0.0
	var ph: Array = []
	var peak := 0
	var lows: Array = []
	var fr := [1.0, 1.0]
	var was_down := false
	var stick := -1
	var hull := int(g.S.hull_id)
	var first := -1.0
	var us := Time.get_ticks_usec()
	var stop := float(_arg("--mb-secs", "1200"))
	while not e.get("done", false) and tt < stop:
		var dir := Vector2.ZERO
		var trig := false
		g.dogfight.face_at = null
		if e.get("out", false) and not reckless and not g.battle.pod_on():
			break
		if capital:
			var cc: Dictionary = g.battle.my_capital()
			if not cc.is_empty():
				cap_low = minf(cap_low, float(cc.hp) / g.combat.hp_cap(cc))
			elif g.flagship.flying_capital() >= 0:
				cap_low = minf(cap_low, g.combat.flag_hp() / g.combat.flag_max())
			elif not g.combat.flag_down():
				cap_lost = true
		if g.aboard.active():
			# aboard after the pod: the next bay ship, or the helm
			var bay: Array = g.flagship.stowed(int(g.S.hull_id))
			if bay.is_empty():
				g.aboard.take_seat()
			elif g.flagship.launch_lock(int(bay[0])) == "" and g.flagship.launch(int(bay[0])):
				g.aboard.take_seat()
		elif not idle and not g.combat.flag_down():
			if was_down and reckless:
				# back out in the same ship, to go on measuring
				if first < 0.0:
					first = tt
				g.S.hull_id = hull
				g.ship.compute()
				g.S.flag_hp = g.combat.flag_max()
				g.S.player = e.p + Vector2(700, 0)
			# nobody sane chases them deep behind their own line
			var near := nearest(foes().filter(func(s): return (g.battle.OUT).dot(s.p - e.p) < 350.0), g.S.player)
			# the objective first, when it is in reach (battle_goals.gd)
			if g.battle.live(e) and not "--mb-nogoals" in OS.get_cmdline_user_args():
				var opts: Array = g.bgoals.wanted(e)
				var kept := opts.filter(func(s): return int(s.id) == stick)     # finish what you started
				var timed := opts.filter(func(s): return not str(s.get("goal", "")) in g.titans.PARTS + g.msiege.PARTS and g.titans.has(e))
				var want := nearest(timed if not timed.is_empty() else kept if not kept.is_empty() else opts, g.S.player)
				stick = int(want.get("id", -1))
				if not want.is_empty() and (g.S.player.distance_to(want.p) < 1100.0 or g.titans.has(e)):
					near = want
			if near.is_empty():
				dir = steer_to(e.p + Vector2(300, 0), 100.0)
			else:
				var d: float = g.S.player.distance_to(near.p)
				dir = fight(near) if d < 700.0 else steer_to(near.p, 100.0)
				if near.has("goal") or near.get("cmdr", false):
					# an objective gets a lock and a proper lead, as from a person
					g.pilot.lock_id = int(near.id)
					g.dogfight.face_at = g.dogfight.pip(near)
				trig = d < 400.0 and (reckless or fposmod(tt, 2.4) < 1.2)     # a person hits about half the time
			var hf: float = g.combat.flag_hp() / g.combat.flag_max()
			var bay: Vector2 = g.titans.bot_to(e) if g.battle.live(e) else Vector2.INF
			if bay != Vector2.INF:
				dir = steer_to(bay, 25.0)      # the trench run
			if not reckless and g.battle.live(e):
				if not back and hf < 0.5 and g.titans.run.is_empty():
					back = true
					falls += 1
				elif back and (hf > 0.85 or (hf > 0.78 and g.battle.in_safe(e))):
					back = false
				if back:
					dir = steer_to(g.battle.safe_pos(e), 120.0)
			# out of the red lane, and the ultimate as soon as it is ready
			var out: Vector2 = g.ults.dodge(g.S.player)
			if out != Vector2.ZERO:
				dir = out
			if g.ults.ready() and g.ults.blocked() == "":
				g.ults.use()
		was_down = g.combat.flag_down()
		g.input_dir = dir
		g.S.fuel = g.fuel.cap()
		g.sim_step(DT, trig)
		tt += DT
		if trace and g.battle.live(e) and int(tt / DT) % int(3.0 / DT) == 0:
			print("  %d s  hull %d%%  kills %d  %s  %s" % [int(tt), int(100.0 * g.combat.flag_hp() / g.combat.flag_max()), int(e.kills), "back" if back else "", str(g.battle.front().goal.get("text", "")) + " " + str(g.battle.front().goal.get("sub", ""))])
			for s in g.bgoals.wanted(e):
				print("      %s %d%% at %d" % [str(s.get("goal", "flagship")), int(100.0 * (float(s.hp) + float(s.sh)) / (g.combat.hp_cap(s) + g.combat.sh_cap(s))), int(g.S.player.distance_to(s.p))])
		if g.battle.live(e):
			if ph.size() <= int(e.bt.ph):
				ph.append(int(tt))
			if str(e.bt.over) == "":
				fr = [g.battle.frac(e, "vharr"), g.battle.frac(e, "concord")]
			if int(tt / DT) % 100 == 0:
				peak = maxi(peak, g.battle.ships(e).size())
		min_hull = minf(min_hull, g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()))
	g.input_dir = Vector2.ZERO
	return {"hull": str(g.db.hull(int(g.S.hull_id)).name), "result": "won" if e.get("won", false) else "lost", "mins": tt / 60.0, "deaths": deaths, "min_hull": min_hull,
		"pay": float(e.bonds) + float(e.get("bonus", 0.0)), "notes": "%d kills, %d assists, fell back %d times%s, bonus %d%%, phases at %s s, left Vharr %d%% / Concord %d%%, up to %d ships in the air, first loss %d s, %.1f ms a step, ults %s, goals %s flagship %s merit %d" % [
			int(e.kills), int(e.get("assists", 0)), falls, (", capital low %d%%%s" % [int(cap_low * 100), " LOST" if cap_lost else ""]) if capital else "", int(g.battle.bonus_share(e) * 100.0), str(ph), int(fr[0] * 100), int(fr[1] * 100), peak, int(first), (Time.get_ticks_usec() - us) / 1000.0 / (tt / DT), str(g.ults.stats), str(g.bgoals.stats) + " titans " + str(g.titans.stats) + " giants " + str(g.msiege.giants(e)) + (" siege %d s" % int(e.bt.t)), str(e.get("flag", "-")), int(g.wranks.merit("concord"))]}

func board():
	for stage in [["fresh", 0], ["bought small", 1], ["medium hull", 2], ["large hull", 3]]:
		t.fresh()
		g.smoke = true
		if int(stage[1]) > 0:
			var h := _hull(HULL_KEYS[int(stage[1])])
			g.S.hull_owned.append(h)
			g.S.hull_id = h
			g.ship.compute()
		for i in range(30):
			g.sim_step(1.0)
		var rows: Array = g.contracts_app.entries()
		print("== board: %s (rank %d) %d entries" % [stage[0], g.pay.rank(), rows.size()])
		for e in rows:
			print("  %-9s %-8s %-60s %-10s %-34s %s" % [str(e.get("cat", "")), g.jobs.TIER_NAMES[int(e.get("tier", 0))] if e.has("tier") else "-", str(e.get("title", "")).left(60), str(e.get("reward", "")), str(e.get("sub", "")).left(34), ("LOCKED: " + str(e.lock)) if str(e.get("lock", "")) != "" else ""])


## Plain mining for 8 minutes with the tier's ship at the home belt: what
## the game's namesake loop pays (ore sold through the station, credits
## earned per minute, fuel trips).
func mine(tier: int) -> Dictionary:
	var wi := int(g.S.current)
	var cr0 := float(g.S.earned)
	var ov0 := float(g.S.stats.get("ore_value", 0.0))
	var mu0 := int(g.S.stats.get("mined", 0))
	var tt := 0.0
	var trips := 0
	var was_full := false
	while tt < 480.0:
		var cap := int(g.ship.st.cap)
		var full: bool = g.total(g.S.cargo) >= cap or float(g.S.fuel) < g.fuel.cap() * 0.25
		var dir := Vector2.ZERO
		var trig := false
		var aim := false
		var aim_at := Vector2.ZERO
		var home: Dictionary = g.fleet.dropoff(g.world(), g.S.player)
		if full:
			was_full = true
			dir = steer_to(home.p, 20.0)
		else:
			if was_full:
				trips += 1
				was_full = false
			var loose: Dictionary = g.rocks.nearest(wi, g.S.player, 500.0, Callable(), true)
			if not loose.is_empty():
				dir = steer_to(loose.p, 15.0)
			else:
				var r: Dictionary = g.rocks.nearest(wi, g.S.player, 6000.0, func(x): return not x.has("layers"))
				if not r.is_empty():
					var d: float = g.S.player.distance_to(r.p)
					dir = steer_to(r.p, float(r.size) + 70.0)
					if d < float(g.ship.st.range) + float(r.size):
						trig = true
						aim = true
						aim_at = r.p
		g.input_dir = dir
		if dir != Vector2.ZERO:
			g.S.facing = dir.angle()
		g.sim_step(DT, trig, aim, aim_at)
		tt += DT
		if float(g.S.fuel) <= 0.0:
			dry_t += DT
		# v0.173: money ore sells only at a station; back home, count what the
		# drop-off left aboard as sold there (the station run isn't flown)
		if full and g.total(g.S.cargo) > 0 and g.industry.in_drop_zone(home, g.S.player):
			for i in range(g.S.cargo.size()):
				g.S.stats.ore_value = float(g.S.stats.get("ore_value", 0.0)) + float(g.db.res(i).value) * int(g.S.cargo[i])
				g.S.cargo[i] = 0
	var earned := float(g.S.earned) - cr0
	return {"hull": str(g.db.hull(int(g.S.hull_id)).name), "result": "mined", "mins": tt / 60.0, "deaths": deaths, "min_hull": min_hull, "pay": earned,
		"notes": "%d units mined (%.0f/min), ore value %s (%s/min), hold %d, %s" % [int(g.S.stats.get("mined", 0)) - mu0, (int(g.S.stats.get("mined", 0)) - mu0) / 8.0, g.fmt(float(g.S.stats.get("ore_value", 0.0)) - ov0), g.fmt((float(g.S.stats.get("ore_value", 0.0)) - ov0) / 8.0), int(g.ship.st.cap), ("dry %ds" % int(dry_t)) if dry_t > 0.0 else "never ran dry"]}

## The last chapter of the war story from end to end in one save, through the
## real simulation in space and on foot (foot_bot.gd): --mb-act3 0 flies the
## ship home, 1 leaves her singing. Saves and loads between the parts. Prints
## how each part went. --foot-kit mid|late sets what it wears. --mb-chain
## patient_light plays the war against the Concord instead: 0 trades the Light,
## 1 lights it.
func act3(tier: int, pick: int):
	var K := _arg("--mb-chain", "sixth_ship")
	var foe := str(g.story.def(K).war)
	setup(tier)
	seed(4000 + pick + int(_arg("--mb-seed", "0")) * 77)
	g.S.unlocked = g.db.planets.size()
	for h in ["kestrel", "lancer"]:
		if not g.S.hull_owned.has(_hull(h)):
			g.S.hull_owned.append(_hull(h))
	for k in ["dead_air", "the_hunt"]:
		g.story.rec(k).opened = true
		g.story.rec(k).closed = true
	g.war.declare(foe)
	if foe != "vharr":
		g.factions.change("vharr", -30.0 - g.factions.standing("vharr"), "test")
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, _arg("--foot-kit", "late"))
	g.story.sync()
	print("== act 3, ending %d, %s" % [pick, g.db.hull(int(g.S.hull_id)).name])
	var from := int(_arg("--mb-from", "0"))       # 2: straight to the battle, with what the first parts leave behind
	if from >= 2:
		g.story.rec(K).step = 2
		for f in _forks(K):
			g.story.st().flags[f[pick]] = true
		g.story.sync()
		_act3_battle(K, pick)
		return
	# 1: the lanes
	var o := _story_job(K)
	if o.is_empty() or not g.economy.accept(int(o.id)):
		print("  STOPPED: the first mission can't be taken: ", g.jobs.lock_text(o) if not o.is_empty() else "no offer")
		return
	g.progress.open_system(g.db.system_of(int(o.planet)))
	g.travel(int(o.planet))
	g.S.player = g.muster.site(o) + Vector2(0, 2400)      # the cruise there is left out
	if trace:
		print("    lanes: at %d, job at %d, site %s, target %s" % [int(g.S.current), int(o.planet), str(g.muster.site(o)), str(g.jobs.target(o))])
	var tt := 0.0
	while int(g.story.rec(K).step) == 0 and tt < 900.0:
		_refit(tt)
		if int(g.S.current) != int(o.planet) and not g.combat.flag_down():
			print("    shot down at %d s, lanes open %d: back again" % [int(tt), g.muster.opened(o)])
			g.S.hull_id = _hull(HULL_KEYS[tier])
			g.ship.compute()
			g.S.flag_hp = g.combat.flag_max()
			g.travel(int(o.planet))
			g.S.player = g.muster.site(o) + Vector2(0, 1400)
		var tg: Dictionary = g.jobs.target(o)
		var fs := foes().filter(func(s): return not s.has("spire"))
		var near := nearest(fs, g.S.player)
		var goal := nearest(foes().filter(func(s): return s.has("spire")), g.S.player)
		if near.is_empty() or g.S.player.distance_to(near.p) > 700.0:
			near = goal
		_space(near, tg.get("p", g.S.player), tt)
		if trace and fmod(tt, 15.0) < DT:
			print("      lanes %d, helpers %d, theirs %d" % [g.muster.opened(o), g.jobs.help_ships(o).size(), g.muster.raiders(o)])
		tt += DT
	print("  lanes    %s  %.1f min, shot down %d, lowest hull %d%%, lanes %s" % ["done" if int(g.story.rec(K).step) == 1 else "TIMEOUT", tt / 60.0, deaths, int(min_hull * 100), str(o.lanes.map(func(l): return l.came))])
	if not _reload(K, 1) or "--mb-lanes" in OS.get_cmdline_user_args():
		return
	# 2: the round aboard
	o = _story_job(K)
	if o.is_empty() or not g.economy.accept(int(o.id)):
		print("  STOPPED: the second mission can't be taken")
		return
	var n := 0
	for sp in g.story.stops_of(o):
		n += 1
		if sp.has("ask"):
			g.story.rec(K).stop = str(sp.key)
			g.story.choose(K, pick)
		elif not str(sp.key) in o.get("seen", []):
			g.story._seen(K, str(sp.key))
	var asked: bool = not g.story.pending(K).is_empty()
	g.story.choose(K, pick)
	print("  eve      %s  %d people, plan asked %s" % ["done" if g.wfinale.ready(K) else "STUCK", n, asked])
	if _reload(K, 2):
		_act3_battle(K, pick)

## The flags of the round aboard, as pairs in the order of their options.
func _forks(k: String) -> Array:
	var out := []
	for m in g.story.def(k).steps:
		for ask in [m.get("ask", {})] + (m.get("stops", []) as Array).map(func(sp): return sp.get("ask", {})):
			var fl: Array = (ask.get("options", []) as Array).map(func(op): return str(op.get("flag", "")))
			if fl.size() == 2 and fl[0] != "":
				out.append(fl)
	return out

func _act3_battle(k: String, pick: int):
	var foe := str(g.story.def(k).war)
	var tt := 0.0
	# 3: the battle, until the way in opens
	deaths = 0
	min_hull = 1.0
	var e: Dictionary = g.wfinale.begin(k)
	if e.is_empty():
		print("  STOPPED: the battle does not start")
		return
	g.S.current = int(e.wi)
	g.S.player = e.p + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 900.0
	tt = 0.0
	while not g.wfinale.window(e) and not e.get("done", false) and tt < 1200.0:
		_refit(tt)
		var parts: Array = g.msiege.parts(e, foe).filter(func(s): return str(s.goal) == "mshd")
		var shd := nearest(parts, g.S.player)
		var near := nearest(foes().filter(func(s): return not s.has("goal")), g.S.player)
		var pick_s := shd if not shd.is_empty() and (near.is_empty() or g.S.player.distance_to(near.p) > 260.0 or fposmod(tt, 12.0) < 8.0) else near
		_space(pick_s, e.p, tt)
		tt += DT
	print("  battle   %s  %.1f min, shot down %d, lowest hull %d%%, line %d%%" % ["way in open" if g.wfinale.window(e) else "NOT OPEN", tt / 60.0, deaths, int(min_hull * 100), int(g.battle.frac(e, str(e.ally)) * 100)])
	var t1 := 0.0
	while g.wfinale.prompt().is_empty() and t1 < 300.0:
		_refit(t1)
		_space({}, g.wfinale.mouth(e), t1)
		t1 += DT
	print("  mouth    %s after %d s" % ["reached" if not g.wfinale.prompt().is_empty() else "NOT REACHED", int(t1)])
	# 3b: on foot, again if it goes down
	for go in range(4):
		if e.get("boarded", false):
			break
		if go > 0:
			# patched up and flown back out
			g.S.current = int(e.wi)
			g.S.flag_hp = g.combat.flag_max()
			for i in range(10):
				g.S.player = g.wfinale.mouth(e)
				g.gevents.step(0.1)
		if not g.wfinale.enter():
			print("  heart    CAN'T ENTER (try %d): %s" % [go + 1, str(g.wfinale.prompt())])
			break
		var bot = preload("res://src/onfoot/foot_bot.gd").new(g)
		bot.pick = pick
		bot.limit = 900.0
		g.add_child(bot)
		var r = g.scenes.mode_node
		var ft := 0.0
		while ft < 900.0 and not bot.finished:
			bot._process(DT)
			if is_instance_valid(r) and r.is_inside_tree() and not r.leaving:
				r._process(DT)
				_hear()
			ft += DT
			if is_instance_valid(r) and r.dead and ft > 1.0 and not g.scenes.in_mode():
				break
			if trace and fmod(ft, 15.0) < DT and is_instance_valid(r):
				print("    %d s %s cuts %d stage %d at %s hp %d ammo %d+%d foes %d near %s goal %s" % [int(ft), r.ph, r.cuts(), r.stage, str((r.player.p / 24.0).round()), int(r.player.hp), int(r.player.ammo), r.spare_mags(), r.alive(), str(r.near.kind) if r.near != null else "-", str((bot._goal() / 24.0).round())])
				for x in r.enemies:
					if not x.dead and ft > 100.0:
						print("      foe %s at %s hp %d state %s role %s shocked %.1f seen %s blocked %s melee %s path %d" % [str(x.get("name", "")), str((x.p / 24.0).round()), int(x.hp), str(x.state), str(x.get("role", "")), float(x.get("shocked", 0.0)), r.los(r.player.p, x.p), r.blocked(x.p, 6.0), not x.get("ranged", false), r.path_to(x.p, r.player.p).size()])
		print("  heart    try %d, %s in %d s" % [go + 1, "out" if e.get("boarded", false) else "went down or stuck", int(ft)])
		if g.scenes.in_mode():
			g.scenes.exit({})
		if is_instance_valid(bot):
			bot.queue_free()
		g.personal.st().medpens = maxi(3, int(g.personal.st().medpens))
	if not e.has("end"):
		print("  STOPPED: no ending was chosen")
		return
	# 4: the ending
	deaths = 0
	tt = 0.0
	while not g.story.rec(k).closed and tt < 240.0:
		_refit(tt)
		var near := nearest(g.wfinale.hunters(e), g.S.player)
		if near.is_empty():
			near = nearest(foes().filter(func(s): return not s.has("goal")), g.S.player)
		_space(near, e.end.p + Vector2(0, 160), tt)
		if trace and fmod(tt, 5.0) < DT:
			print("      ship %d%%, after her: %s" % [int(float(e.end.get("hp", 0.0)) * 100), str(g.wfinale.hunters(e).map(func(s): return "%s %d" % [s.cls, int((s.p as Vector2).distance_to(e.end.p))]))])
		tt += DT
	print("  ending   %s  %d s, shot down %d, ship at %d%%" % ["closed" if g.story.rec(k).closed else "NOT CLOSED", int(tt), deaths, int(float(e.get("guard", e.end.get("hp", 0.0))) * 100)])
	while not e.get("done", false) and tt < 600.0:
		_space({}, g.battle.safe_pos(e), tt)
		tt += DT
	print("  after    battle over %s, their ship gone %s, branch %d, flags %s, Concord %d, Rustbanner %d" % [e.get("done", false), g.mothers.lost("ship:" + foe), int(g.story.rec(k).branch), str(g.story.st().flags.keys().filter(func(f): return str(f).begins_with("song_") or str(f).begins_with("light_") or str(f).begins_with("hands_") or str(f).begins_with("plan_") or str(f).begins_with("bench_") or str(f).begins_with("promise_"))), int(g.factions.standing("concord")), int(g.factions.standing("rust"))])
	print("  music    ", ", ".join(heard.keys()))
	_reload(k, -1)

## The music the scenes have asked for so far (war_finale.gd scene()), and
## whether there is such a piece.
var heard := {}

func _hear():
	var s: Array = g.wfinale.scene()
	if not s.is_empty():
		var parts: Array = g.audio.score.STORY.get(str(s[0]), [])
		heard["%s %d%s" % [s[0], int(s[1]), "" if int(s[1]) < parts.size() else " MISSING"]] = true

func _story_job(k: String) -> Dictionary:
	for o in g.S.contracts.offers + g.S.contracts.active:
		if str(o.get("story", "")) == k:
			return o
	return {}

## A player who was shot down comes back with a mended ship and a full tank.
func _refit(_tt: float):
	g.S.fuel = g.fuel.cap()

func _space(near: Dictionary, to: Vector2, tt: float):
	g.dogfight.face_at = null
	var dir := Vector2.ZERO
	var trig := false
	if not g.combat.flag_down():
		if near.is_empty() or g.S.player.distance_to(near.p) > 700.0:
			dir = steer_to(near.p if not near.is_empty() else to, 60.0)
		else:
			dir = fight(near)
			g.pilot.lock_id = int(near.id)
			g.dogfight.face_at = g.dogfight.pip(near)
			trig = g.S.player.distance_to(near.p) < 400.0 and fposmod(tt, 2.4) < 1.6
	g.input_dir = dir
	g.sim_step(DT, trig)
	_hear()
	if trace and fmod(tt, 15.0) < DT:
		print("    %d s at %s, near %s, to %d, foes %d, hull %d%%, autopilot %s, %d ms of real time" % [int(tt), str(g.S.player.round()), ("%s %d hp %d+%d" % [str(near.cls), int(g.S.player.distance_to(near.p)), int(near.hp), int(near.get("sh", 0))]) if not near.is_empty() else "-", int(g.S.player.distance_to(to)), foes().size(), int(100.0 * g.combat.flag_hp() / g.combat.flag_max()), g.ship.autopilot, Time.get_ticks_msec()])
	min_hull = minf(min_hull, g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()))

func _reload(k: String, step: int) -> bool:
	const PATH := "user://act3_bot.save"
	if not g.saver.save(PATH) or not g.saver.load_game(PATH):
		print("  STOPPED: save or load failed")
		return false
	g.story.sync()
	var r: Dictionary = g.story.rec(k)
	if step >= 0 and int(r.step) != step:
		print("  STOPPED: at step %d after loading, not %d" % [int(r.step), step])
		return false
	return true
