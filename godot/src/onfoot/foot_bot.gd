extends Node
## Dev playtest bot for on-foot combat (-- --foot-bot). Plays the current
## derelict or landing-site scene the way an ordinary player would: walks
## the station on a nav grid, fights whatever it can see (strafes, aims down
## sights at range, backs off from rushers, reloads, takes a health shot when
## low, rolls when it is getting hit), then does the contract's job (the
## data core, the vault, the crew, the boss, the black box) and walks out.
##
## It writes one JSON line per run (time, outcome, damage taken, health
## shots, kills, shots, hits) to --foot-bot-out <file> and quits when the run
## ends if --foot-bot-quit is given. Used for the ground-combat playtests and
## the difficulty sweep in tools/foot_sweep.sh (repo root); never loaded in a normal game.
##
## Over a city: --high <way> (front, service, roof or lift) with
## --g-type rooftop|afterhours and --g-sv <variation>.
## Mission flags (with --derelict or --surface <site>):
##   --g-type clear|rescue|bounty|core|vault|salvage  --g-foe bandit|rust|husk|guard
##   --g-choice <key> --g-answer keep|take  the offer partway (dilemmas.gd) and its answer
##   --g-wild N  --g-wild-kind <animal>  hunters on the site (site_beasts.gd, hunting.gd), -1 for none
##   --foot-bot-den  go for the den first; the run ends ("den") once nothing hunts there
##   --g-tier 1-5  --g-seed N  --foot-kit starter|light|mid|late|elite  --foot-bot-limit <s>

var g
var room: Node = null
var out_path := ""
var quit_after := false
var debug := false
var limit := 420.0
var rng := RandomNumberGenerator.new()

# what the room reads each frame
var move_dir := Vector2.ZERO
var charge_to := {}                # raid: the charge we're heading for
var aim_dir := Vector2.ZERO
var ads := false
var sprint := false               # shops stage 3: sprint between fights
var nade_to := Vector2.ZERO
var den_first := "--foot-bot-den" in OS.get_cmdline_user_args()
var use_kit := true               # throw grenades and strike (off: --foot-bot-guns-only)
var dodge_t := 0.0
var offer_side := 0               # what it answers when made an offer (site_offer.gd)

var nav: AStar2D
var covers_n := -1
var nav_w := 0
var nav_h := 0
var path: PackedVector2Array = PackedVector2Array()
var path_goal := Vector2.INF
var bunker_open := false        # a bunker's command doors (site_bunker.gd)
var marks_t := {}               # a flagship's phases: [seconds, health, medpens left]
var heart_ph := ""             # heart_raid.gd: the part of it and the cuts, for new paths
var pick := 0                   # the ending it chooses there
var fin_doors := -1             # a flagship's pressure doors cut so far
var nav_rev := 0                # a site whose floor comes and goes (deep_site.gd)
var doors_open := false          # a deserted station's blast doors (site_power.gd): new paths when they open
var path_t := 0.0
var stuck_t := 0.0
var last_p := Vector2.ZERO
var strafe := 1.0
var strafe_t := 0.0
var aim_err := 0.0
var work_wait := 0.0

# the report
var t := 0.0
var started := false
var finished := false
var stats := {"hp_lost": 0.0, "shield_lost": 0.0, "medpens": 0, "nades": 0, "strikes": 0, "kills": 0, "shots": 0, "hits": 0, "rolls": 0, "min_hp": 9999.0}
var last_hp := -1.0
var only_arena := false        # it only knows its way about a boss's arena yet
var last_shield := -1.0
var last_ammo := -1
var last_hit := -9.0
var foe_hp: Array = []
var kills := 0
var foes := 0
var mission := {}
var failed := false

func _init(game):
	g = game
	process_priority = -50
	rng.seed = 1234
	var args := OS.get_cmdline_user_args()
	quit_after = "--foot-bot-quit" in args
	debug = "--foot-bot-debug" in args
	use_kit = not "--foot-bot-guns-only" in args
	for i in range(args.size() - 1):
		if args[i] == "--foot-bot-out":
			out_path = args[i + 1]
		if args[i] == "--foot-bot-limit":
			limit = float(args[i + 1])
		if args[i] == "--g-answer":
			offer_side = 1 if args[i + 1] == "take" else 0

## dev: the contract the flags ask for (merged over a made offer).
static func dev_mission(g, base: Dictionary) -> Dictionary:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		match args[i]:
			"--g-type":
				base.type = args[i + 1]
				var td: Dictionary = g.ground.TYPES.get(base.type, g.ground.SURFACE_TYPES.get(base.type, {}))
				base.illegal = not bool(td.get("legal", true))
				base.name = "%s: %s" % [str(td.get("name", base.type)), str(base.get("site", "Test site"))]
				if base.type == "bounty" and not base.has("boss"):
					base.boss = "Old Teague"
			"--g-foe":
				base.foe = args[i + 1]
			"--g-choice":
				g.dilemmas.give(base, args[i + 1])
			"--g-tier":
				base.tier = int(args[i + 1])
			"--g-seed":
				base.seed = int(args[i + 1])
			"--g-named":            # a named boss's own contract (bosses.gd TABLE)
				var b: Dictionary = g.bosses.TABLE[args[i + 1]]
				for k in ["dil", "mtwist", "wild"]:
					base.erase(k)
				base.merge({"type": "bounty", "named": args[i + 1], "boss": str(b.name), "name": "Wanted: %s" % str(b.name), "tier": int(b.tier), "foe": str(b.foes[0]), "theme": str(b.theme)}, true)
			"--g-wild":
				base.wild = int(args[i + 1])
			"--g-wild-kind":
				base.wild_kind = args[i + 1]
			"--g-sv":
				base.sv = args[i + 1]
			"--g-map":              # 0 or 1: which of a big mission's two maps
				base.map = int(args[i + 1])
	base.desc = str(base.get("desc", ""))
	return base

## dev: --derelict --g-named for a boss who isn't in a derelict: on a planet, or
## inside a war base. False: they are, carry on.
static func dev_boss(g) -> bool:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--g-named")
	if i < 0 or not ["warbase", "kinds"].any(func(k): return g.bosses.TABLE[args[i + 1]].has(k)):
		return false
	g.S.unlocked = g.db.planets.size()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	for si in g.bosses.homes(args[i + 1]):
		var m: Dictionary = g.bosses.make(args[i + 1], si)
		if m.is_empty():
			continue
		if "--g-seed" in args:
			m.seed = int(args[args.find("--g-seed") + 1])
		g.S.current = int(m.wi)
		g.ground.st().active = m
		if m.has("site_key"):
			g.sites.enter(str(m.site_key))
		else:
			g.ground.board()
		return true
	return false

## dev: a surface contract at a landing site (needs --g-type).
static func dev_surface(g, site_key: String):
	var args := OS.get_cmdline_user_args()
	if not "--g-type" in args:
		return
	var s: Dictionary = g.sites.site(site_key)
	var m := {"id": "gdev", "type": "clear", "illegal": false, "foe": str(s.get("foe", "bandit")) if str(s.get("foe", "")) != "" else "bandit",
		"tier": 1, "wi": g.sites.planet_of(s), "reward": 1000.0, "seed": 99, "site": str(s.get("name", site_key)), "site_key": site_key, "name": "Dev"}
	g.ground.st().active = dev_mission(g, m)

## dev: up over a capital, straight in (rooftops.gd, after_hours.gd).
static func dev_high(g, way: String):
	var args := OS.get_cmdline_user_args()
	var m: Dictionary = g.ground.street_offer(0, 1, "afterhours" if "afterhours" in args else "rooftop")
	if m.is_empty():
		return
	m.erase("dil")
	m.tier = 1
	g.ground.st().active = dev_mission(g, m)
	g.ground.ensure_mode()
	g.scenes.enter("roofs" if str(m.type) == "rooftop" else "afterhours", {"mission": m, "way": way})

## dev: aboard a prison ship or a refinery (prison_ship.gd, refinery.gd).
static func dev_deep(g, ty: String):
	var sv := ""
	var args := OS.get_cmdline_user_args()
	if "--g-sv" in args:
		sv = args[args.find("--g-sv") + 1]
	var m: Dictionary = g.ground.deep_offer(g.ground.system_here(), 1, ty, false, sv)
	m.erase("dil")
	m.tier = 1
	g.ground.st().active = dev_mission(g, m)
	g.ground.board()

## dev: a gear set for the playtest (starter, mid or late game).
static func dev_kit(g, kit: String):
	var ps: Dictionary = g.personal.st()
	match kit:
		"light":
			for sl in [["torso", "light"], ["helmet", "visor"]]:
				g.personal.grant(sl[0], sl[1])
				g.personal.wear(sl[0], sl[1])
			ps.guns = [{"key": "smg", "r": 0}, {"key": "pistol", "r": 0}]
			ps.medpens = 3
		"elite":
			for sl in [["torso", "heavy"], ["helmet", "relic"]]:
				g.personal.grant(sl[0], sl[1])
				g.personal.wear(sl[0], sl[1])
			ps.guns = [{"key": "energy", "r": 3}, {"key": "arc9", "r": 2}]
			ps.medpens = 5
			ps.grenades = 4
		"mid":
			for sl in [["torso", "medium"], ["helmet", "combat"]]:
				g.personal.grant(sl[0], sl[1])
				g.personal.wear(sl[0], sl[1])
			ps.guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
			ps.medpens = 4
		"late":
			for sl in [["torso", "heavy"], ["helmet", "bounty"]]:
				g.personal.grant(sl[0], sl[1])
				g.personal.wear(sl[0], sl[1])
			ps.guns = [{"key": "rifle", "r": 2}, {"key": "shotgun", "r": 1}]
			ps.medpens = 5
	ps.gun = 0
	if g.get("loadout") != null:
		g.loadout.restock(false)
	# a player heads out fed with a meal or two to go (shops stage 3)
	if kit != "starter" and g.get("gear") != null:
		g.personal.apply_food("ration")
		g.needs.put("hunger", 100.0)
		g.needs.put("thirst", 100.0)
		g.gear.st().pouch = {"ration": 1, "coffee": 1}

func _process(dt: float):
	if finished:
		return
	var sc = g.get("scenes")
	var n: Node = sc.mode_node if sc != null else null
	if n == null or not is_instance_valid(n) or n.get("enemies") == null:
		if started:
			_end("done" if room_done() else ("dead" if last_hp < g.personal.max_hp() * 0.3 else "exit"))
		return
	if n != room:
		_bind(n)
	if room.get("started") == false or sc.busy():
		return
	t += dt
	_track()
	if room.dead:
		_end("dead")
		return
	if room.leaving:
		_end("done" if room.objective.done else "left")
		return
	var hub = room.get("street")
	if hub != null and hub.over and "toil" in hub:
		_end("done")             # a settlement or convoy pays on the spot
		return
	if t > limit:
		_end("timeout")
		return
	if den_first and room.fauna != null and _pack().is_empty():
		_end("den")
		return
	_think(dt)
	if debug and int((t - dt) / 5.0) != int(t / 5.0):
		var te := _target()
		if not te.is_empty():
			print("   target %s p=%s hp=%d state=%s dist=%d moving=%s floor=%s blocked=%s" % [str(te.get("brood", "")), str(te.p.round()), int(te.hp), str(te.state), int(te.p.distance_to(room.player.p)), str(te.moving), str(room.floor_at(te.p)), str(room.blocked(te.p, 6.0))])
		for h in room.hostages:
			print("   hostage p=%s following=%s" % [str(h.p.round()), str(h.following)])
		if room.get("fin") is Dictionary and not room.fin.is_empty():
			print("   king p=%s blocked=%s phase=%s" % [str(room.captain.p.round()), str(room.blocked(room.captain.p, 7.0)), str(room.fin.phase)])
		if room.duel.on():
			var dd = room.duel
			print("   duel %s phase=%d hp=%d mv=%s open=%s tries=%d at=%s" % [dd.ph, dd.phase, int(dd.e.hp), dd.mv, str(dd.opened.get("k", "")), dd.tries, str(dd.at.round())])
		print("BOT t=%d p=%s goal=%s path=%d near=%s hp=%d alive=%d obj=%s" % [int(t), str(room.player.p.round()), str(_goal().round()), path.size(), str(room.near.kind) if room.near != null else "-", int(room.player.hp), room.alive(), str(room.objective.kind)])

var _done_flag := false
func room_done() -> bool:
	return _done_flag

func _bind(n: Node):
	room = n
	room.set("bot", self)
	started = true
	mission = room.mission
	if "--g-duel" in OS.get_cmdline_user_args() and room.duel.on():      # straight to the boss
		for e in room.enemies:
			e.dead = not room.duel.owns(e)
		room.SiteBunker.quiet(room)
		room.SitePower.restore(room, true)
		room.player.p = room.duel.box.get_center() + Vector2(0, room.duel.box.size.y * 0.4)
	last_p = room.player.p
	_build_nav()

# ------------------------------------------------------------- the report

func _track():
	var p: Dictionary = room.player
	if debug and room.duel.on() and float(p.hp) + float(p.shield) < last_hp + last_shield - 1.0:
		print("   hit %d by %s/%s at %.2f" % [int(last_hp + last_shield - float(p.hp) - float(p.shield)), room.duel.mv, room.duel.opened, room.duel.mt])
	if only_arena and room.duel.ph == "won":
		_build_nav()
	if last_hp >= 0.0 and float(p.hp) < last_hp:
		stats.hp_lost += last_hp - float(p.hp)
		last_hit = t
	if last_shield >= 0.0 and float(p.shield) < last_shield:
		stats.shield_lost += last_shield - float(p.shield)
		last_hit = t
	var fin = room.get("fin")
	if fin is Dictionary and not fin.is_empty():
		var ph := "%s%d" % [str(fin.phase), int(fin.stage)]
		if not marks_t.has(ph):
			marks_t[ph] = [snappedf(t, 0.1), roundf(float(p.hp)), int(g.personal.st().medpens)]
	last_hp = float(p.hp)
	last_shield = float(p.shield)
	stats.min_hp = minf(stats.min_hp, last_hp)
	if last_ammo >= 0 and int(p.ammo) < last_ammo:
		stats.shots += last_ammo - int(p.ammo)
	last_ammo = int(p.ammo)
	var en: Array = room.enemies
	kills = 0
	foes = en.size()
	for i in range(en.size()):
		if i >= foe_hp.size():
			foe_hp.append(float(en[i].hp))
		if float(en[i].hp) < float(foe_hp[i]) - 0.01:
			stats.hits += 1
		foe_hp[i] = float(en[i].hp)
		if en[i].dead:
			kills += 1
	_done_flag = bool(room.objective.get("done", false))
	failed = bool(room.objective.get("failed", false))

func _end(outcome: String):
	finished = true
	if room != null and is_instance_valid(room):
		room.set("bot", null)
	if outcome == "done" and failed:
		outcome = "failed"
	var rep := {"type": str(mission.get("type", "")), "foe": str(mission.get("foe", "")), "tier": int(mission.get("tier", 1)),
		"site": str(mission.get("site_key", "derelict")), "seed": int(mission.get("seed", 0)), "outcome": outcome, "t": snappedf(t, 0.1),
		"kills": kills, "foes": foes, "hp_lost": roundf(stats.hp_lost), "shield_lost": roundf(stats.shield_lost),
		"min_hp": roundf(stats.min_hp), "medpens": stats.medpens, "nades": stats.nades, "strikes": stats.strikes, "shots": stats.shots, "hits": stats.hits, "rolls": stats.rolls,
		"kit": _arg("--foot-kit", "starter")}
	if mission.has("dil") or _arg("--g-choice", "") != "":
		rep["offer"] = "%s:%s" % [str(mission.get("dil", _arg("--g-choice", "") + " (gone)")), str(mission.get("dil_end", "-"))]
		rep["ok"] = bool(mission.get("dil_ok", false))
	for k in ["lived", "gone", "freed"]:
		if mission.has(k):
			rep[k] = int(mission[k])       # settlers alive, crawlers lost, prisoners out (planets/field_jobs.gd)
	if not marks_t.is_empty():
		rep["phases"] = marks_t
	for k in ["duel_s", "falls", "phase", "dodges"]:
		if stats.has(k):
			rep[k] = stats[k]              # a boss to learn (duel.gd)
	var line := JSON.stringify(rep)
	print("FOOT_BOT ", line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	if quit_after:
		get_tree().create_timer(1.5).timeout.connect(func(): get_tree().quit())

func _arg(k: String, d: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(k)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else d

# ------------------------------------------------------------- navigation

## The ways through have changed (a door shut, a pillar down).
func new_ways():
	_build_nav()
	path = PackedVector2Array()

func _build_nav():
	nav = AStar2D.new()
	var T: float = room.T
	if room.get("map") is Dictionary and not (room.map as Dictionary).is_empty():
		nav_w = room.Gen.W
		nav_h = room.Gen.H
	else:
		nav_w = room.mw
		nav_h = room.mh
	# straight to a boss: their arena is all of the ground there is
	var only := Rect2(0, 0, nav_w * T, nav_h * T)
	only_arena = "--g-duel" in OS.get_cmdline_user_args() and room.duel.on() and room.duel.ph != "won"
	if only_arena:
		only = (room.duel.box as Rect2).grow(T)
	for y in range(nav_h):
		for x in range(nav_w):
			var c := Vector2((x + 0.5) * T, (y + 0.5) * T)
			if not only.has_point(c):
				continue
			if room.floor_at(c) and not room.blocked(c, 7.0):
				nav.add_point(y * nav_w + x, c)
	for y in range(nav_h):
		for x in range(nav_w):
			var id := y * nav_w + x
			if not nav.has_point(id):
				continue
			var a: Vector2 = nav.get_point_position(id)
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or nx >= nav_w or ny >= nav_h:
					continue
				var nid := ny * nav_w + nx
				if not nav.has_point(nid):
					continue
				var b: Vector2 = nav.get_point_position(nid)
				if d.x != 0 and d.y != 0:
					# diagonals only where both sides are open
					if not nav.has_point(y * nav_w + nx) or not nav.has_point(ny * nav_w + x):
						continue
				if _walks(a, b) and _walks(b, a):
					nav.connect_points(id, nid)

## Can you walk from a to b in small steps (terraces only climb on ramps)?
func _walks(a: Vector2, b: Vector2) -> bool:
	var p := a
	var n := int(ceil(a.distance_to(b) / 3.0))
	var st := (b - a) / float(n)
	for i in range(n):
		var q: Vector2 = room.move(p, st, 7.0)
		if q.distance_to(p + st) > 0.5:
			return false
		p = q
	return true

func _path_to(to: Vector2) -> PackedVector2Array:
	if "nav_rev" in room:                    # it keeps its own grid up to date
		return PackedVector2Array(room.foot_path(room.player.p, to))
	var a := nav.get_closest_point(room.player.p)
	var b := nav.get_closest_point(to)
	if a < 0 or b < 0:
		return PackedVector2Array([to])
	var pts := nav.get_point_path(a, b)
	pts.append(to)
	return pts

func _go(to: Vector2, dt: float, sp := 1.0) -> Vector2:
	path_t -= dt
	if path_goal.distance_to(to) > 24.0 or path_t <= 0.0 or path.is_empty():
		path = _path_to(to)
		path_goal = to
		path_t = 1.0
	var p: Vector2 = room.player.p
	while path.size() > 1 and p.distance_to(path[0]) < 10.0:
		path.remove_at(0)
	if path.is_empty():
		return Vector2.ZERO
	var d: Vector2 = path[0] - p
	if path.size() == 1 and d.length() < 6.0:
		return Vector2.ZERO
	return d.normalized() * sp

# ------------------------------------------------------------- behaviour

func _target() -> Dictionary:
	var best := {}
	var bd: float = float(room.stats().range) * 1.05
	for e in room.enemies:
		if e.dead or e.get("surrendered", false) or room.duel.owns(e):
			continue
		var d: float = e.p.distance_to(room.player.p)
		if _shut(e) and d > 60.0:
			d = minf(d + 150.0, bd - 0.1)      # anyone else first (foe_robots.gd)
		if d < bd and room.los(room.player.p, e.p):
			bd = d
			best = e
	if room.fauna != null and room.fauna.hunt != null:
		for a in room.fauna.beasts:              # what is hunting us
			var l: float = a.p.distance_to(room.player.p)
			if a.get("temper", "") == "hunter" and not a.st in ["calm", "leave"] and not room.fauna.hunt.Beasts.safe(a) and l < bd and room.los(room.player.p, a.p):
				bd = l
				best = {"p": a.p, "hp": a.hp, "state": "fight", "role": "", "moving": a.going, "dead": false, "boss": false, "beast": a}
	return best

func _pack() -> Array:
	return room.fauna.beasts.filter(func(a): return a.get("temper", "") == "hunter")

## A warden behind its doors: not worth a round.
func _shut(e: Dictionary) -> bool:
	return str(e.get("bot", "")) == "warden" and not room.robots.open(e)

func _nearest_foe() -> Dictionary:
	var best := {}
	var bd := INF
	for e in room.enemies:
		if e.dead or e.get("surrendered", false):
			continue
		var d: float = e.p.distance_to(room.player.p)
		if e.get("boss", false) and str(room.objective.kind) in ["bounty", "assassin"]:
			d *= 0.25
		if d < bd:
			bd = d
			best = e
	return best

## Where the job is when nobody is in sight.
func _goal() -> Vector2:
	var ob: Dictionary = room.objective
	var p: Vector2 = room.player.p
	if den_first and room.fauna != null and not _pack().is_empty():
		return _pack()[0].p
	if room.get("offer") is Dictionary:
		var og: Vector2 = room.SiteOffer.bot_goal(room)
		if og != Vector2.INF:
			return og
	# the heart of a mothership (heart_raid.gd): the nearest roots, their
	# captain, the last roots, out
	if room.mission.has("last"):
		var left: Array = room.goals.filter(func(q): return not bool(q.done) and not bool(q.shut))
		if room.ph in ["in", "kneel"] and not left.is_empty():
			left.sort_custom(func(a, b): return p.distance_to(a.p) < p.distance_to(b.p))
			return left[0].p + Vector2(0, 12)
		if room.ph == "out":
			return room.exit_p
		if room.has_method("helm_at") and room.ph in ["helm", "ask"]:
			return room.helm_at()          # the dry dock (dock_raid.gd): Marune is at the wheel
		return room.goals[2].p + Vector2(0, 60)
	# a prison ship or a refinery (deep_site.gd) says itself what is next
	if room.has_method("bot_goal"):
		return room.bot_goal()
	# over a city (rooftops.gd, after_hours.gd): the work or the leader, then
	# the nearest way down; a facility's locks are further on
	if "way_out" in room and (bool(ob.done) or room.gone if "gone" in room else bool(ob.done)):
		return room.nearest_way().p
	if "leader" in room and not room.leader.is_empty() and not room.leader.dead and room.sv() != "jammers":
		return room.leader.p
	# an enemy flagship (site_finale.gd): the next sealed door, the target, out
	var fin = room.get("fin")
	if fin is Dictionary and not fin.is_empty():
		if str(fin.phase) == "escape":
			return room.exit_p
		for i in range(room.breach.doors.size() - 1, -1, -1):
			var dr: Dictionary = room.breach.doors[i]
			if not bool(dr.open):
				return dr.p + Vector2(0, room.T * 0.6)
		return room.captain.p + Vector2(0, 10)
	# a deserted station with sections sealed: the breaker first
	var pw = room.get("power")
	if pw is Dictionary and not pw.is_empty() and not bool(pw.on) and not (pw.seals as Array).is_empty() and pw.breaker != Vector2.INF:
		return pw.breaker + Vector2(0, room.T * 0.6)
	# a facility's keycard doors (site_stealth.gd): the access terminal first
	var sc = room.get("sec")
	if sc is Dictionary and not sc.is_empty() and not bool(sc.open) and not (sc.locks as Array).is_empty() and not bool(ob.get("done", false)) and not bool(ob.get("failed", false)):
		if bool(sc.card):
			# with a keycard, up to the nearest side of the door you can walk to
			var dr: Rect2 = sc.locks[0].rects[0]
			var q := p
			for d in [Vector2(0, 1.2), Vector2(0, -1.2), Vector2(1.2, 0), Vector2(-1.2, 0)]:
				var o: Vector2 = dr.get_center() + d * room.T
				if room.floor_at(o) and not room.blocked(o, 4.0) and room.path_to(room.exit_p, o).size() > 1:
					q = o
			return q
		for tm in sc.terms:
			if str(tm.kind) == "access" and not bool(tm.done):
				return room.SiteStealth._front(tm.p)
	# a bunker's command doors (site_bunker.gd): spare charges, then the
	# breach, then back off while it burns
	var bk = room.get("bunker")
	if not bool(ob.get("done", false)) and bk is Dictionary and not bk.is_empty() and not bool(bk.open) and not (bk.locks as Array).is_empty():
		for c in bk.armed:
			if c.get("lock") != null:
				return room.exit_p
		if int(bk.charges) <= 0 and not (bk.locker as Dictionary).is_empty() and not bool(bk.locker.taken):
			return room.SiteBunker._front(bk.locker.p)
		if int(bk.charges) > 0:
			var rc: Rect2 = bk.locks[0].rects[0]
			for d in [Vector2(0, 1.2), Vector2(0, -1.2), Vector2(1.2, 0), Vector2(-1.2, 0)]:
				var q: Vector2 = rc.get_center() + d * room.T
				if room.floor_at(q) and room.path_to(room.exit_p, q).size() > 1:
					return q
	if "way_out" in room:
		var todo: Array = room.goals.filter(func(q): return not bool(q.done))
		todo.sort_custom(func(a, b): return p.distance_to(a.p) < p.distance_to(b.p))
		return todo[0].p if not todo.is_empty() else room.exit_p
	# a settlement or a convoy (field_jobs.gd): the job says what is next
	var hub = room.get("street")
	if hub != null and not hub.over and hub.job.has_method("bot_goal"):
		return hub.job.bot_goal()
	if bool(ob.get("done", false)) or bool(ob.get("failed", false)) or (str(ob.kind) in ["core", "vault"] and bool(ob.taken)):
		return room.exit_p
	match str(ob.kind):
		"escort":
			return room.exit_p if str(ob.stage) == "return" else ob.p + Vector2(0, room.T)
		"clear", "bounty", "defend", "assassin":
			var e := _nearest_foe()
			return e.p if not e.is_empty() else room.exit_p
		"core", "vault":
			return ob.p
		"rescue":
			return room.exit_p if room.crew.following else room.crew.p
		"rob":
			return room.SiteRob.bot(room, p)
		"raid":
			# v0.56: the nearest charge still to plant, kept until it's set
			# (two at the same distance would have it turning back and forth)
			if charge_to.is_empty() or charge_to.set:
				charge_to = {}
				for c in ob.get("charges", []):
					if not c.set and (charge_to.is_empty() or p.distance_to(c.p) < p.distance_to(charge_to.p)):
						charge_to = c
			return charge_to.p if not charge_to.is_empty() else room.exit_p
		"hostage":
			for h in room.hostages:
				if not h.following and not h.get("dead", false):
					return h.p
			return room.exit_p
		"salvage":
			var best = null
			var bd := INF
			for s in room.salvage_pts:
				if not s.done and p.distance_to(s.p) < bd:
					bd = p.distance_to(s.p)
					best = s.p
			return best if best != null else room.exit_p
	return room.exit_p

func _think(dt: float):
	var p: Vector2 = room.player.p
	var pl: Dictionary = room.player
	var gs: Dictionary = room.stats()
	move_dir = Vector2.ZERO
	sprint = false
	ads = false
	# a dry gun with no spare magazines: draw the next one
	var ps: Dictionary = g.personal.st()
	if int(pl.ammo) <= 0 and float(pl.reload) <= 0.0 and room.has_method("spare_mags") and room.spare_mags() <= 0 and ps.guns.size() > 1:
		ps.gun = (int(ps.gun) + 1) % ps.guns.size()
		room.swapped()
	var pw = room.get("power")
	if pw is Dictionary and not pw.is_empty() and bool(pw.open) != doors_open:
		doors_open = bool(pw.open)
		_build_nav()
		path = PackedVector2Array()
	var sc = room.get("sec")
	if sc is Dictionary and not sc.is_empty() and bool(sc.open) != doors_open:
		doors_open = bool(sc.open)
		_build_nav()
		path = PackedVector2Array()
	if "nav_rev" in room and room.nav_rev != nav_rev:
		nav_rev = room.nav_rev
		path = PackedVector2Array()
	var bk = room.get("bunker")
	if bk is Dictionary and not bk.is_empty() and bool(bk.open) != bunker_open:
		bunker_open = bool(bk.open)
		_build_nav()
		path = PackedVector2Array()
	if room.get("street") != null and room.covers.size() != covers_n:      # dug through, shoved aside (field_jobs.gd block)
		covers_n = room.covers.size()
		_build_nav()
		path = PackedVector2Array()
	var fin = room.get("fin")
	if fin is Dictionary and not fin.is_empty():
		var n_open: int = room.breach.doors.filter(func(x): return bool(x.open)).size()
		if n_open != fin_doors:
			fin_doors = n_open
			_build_nav()
			path = PackedVector2Array()
		if not (room.breach.cutting as Dictionary).is_empty():
			return             # on the torch
	if room.mission.has("last"):
		var hk := "%s%d" % [room.ph, room.cuts()]
		if hk != heart_ph:
			marks_t[hk] = [snappedf(t, 0.1), roundf(float(pl.hp)), int(ps.medpens)]
			heart_ph = hk
			_build_nav()
			path = PackedVector2Array()
		if g.wfinale.asker != "":
			g.story.choose(str(room.mission.last), pick)
			return
	# health shot when low
	if float(pl.hp) < g.personal.max_hp() * 0.4 and int(g.personal.st().medpens) > 0:
		if room.medpen():
			stats.medpens += 1
	# job in progress (cutting salvage): stand still unless shot at
	if not (room.get("work") as Dictionary if room.get("work") != null else {}).is_empty() and t - last_hit > 0.6:
		return
	if room.has_method("using") and not room.using().is_empty() and t - last_hit > 0.6:
		return
	if room.duel.on() and room.duel.ph in ["intro", "fight", "turn", "fell"]:
		_duel(dt)
		return
	var e := _target()
	if room.mission.has("last") and room.ph in ["kneel", "helm", "ask", "out"]:
		e = {}                 # nothing matters but the way out
	var dry: bool = int(pl.ammo) <= 0 and float(pl.reload) <= 0.0 and room.has_method("spare_mags") and room.spare_mags() <= 0
	if dry and not e.is_empty() and str(e.get("role", "")) == "turret" and e.p.distance_to(p) > 60.0:
		e = {}                 # nothing to shoot it with: run past
	if dry and room.mission.has("last") and not e.is_empty() and e.p.distance_to(p) > 60.0:
		e = {}                 # on to the next lock: it has rounds
	if "nav_rev" in room and not e.is_empty() and (dry or e.p.distance_to(p) > float(gs.range) * 0.75) and not room.bot_reach(e.p):
		e = {}                 # nothing to shoot it with, or too far, and no way to it
	if not e.is_empty():
		var d: Vector2 = e.p - p
		var dist := d.length()
		strafe_t -= dt
		if strafe_t <= 0.0:
			strafe_t = rng.randf_range(0.8, 2.0)
			strafe = -strafe if rng.randf() < 0.6 else strafe
			aim_err = rng.randf_range(-0.06, 0.06)
		aim_dir = Vector2.from_angle(d.angle() + aim_err)
		var melee: bool = float(room.foe.rate) <= 0.0 and not e.get("ranged", false) or e.has("beast")
		ads = dist > 70.0 and not melee
		if dry and use_kit and dist > 26.0:
			move_dir = _go(e.p, dt)          # nothing left to shoot: fists
		elif melee and dist < 90.0:
			move_dir = (-d.normalized() + d.orthogonal().normalized() * strafe * 0.5).normalized()
		elif dist > float(gs.range) * 0.75:
			move_dir = _go(e.p, dt)
		else:
			move_dir = d.orthogonal().normalized() * strafe * 0.7
		if use_kit and room.has_method("melee") and dist < 36.0 and room.melee_cd <= 0.0:
			if room.melee():
				stats.strikes += 1
		elif use_kit and room.has_method("grenade") and room.grenades() > 0 and dist > 110.0 and dist < 250.0 and _nade_worth(e):
			nade_to = e.p
			if room.grenade():
				stats.nades += 1
		elif float(pl.cool) <= 0.0 and float(pl.reload) <= 0.0 and not _shut(e):
			room.fire()
		if float(pl.roll_cd) <= 0.0 and (room.enemies.any(func(o): return o.has("on")) or room.wreckers.roll_now(pl.p) or not room.company.pinned_by().is_empty()):
			room.roll()                      # a tick on its back, a line in it, a shell coming down
			stats.rolls += 1
		# a sniper's laser is on you: get out of the line
		dodge_t -= dt
		for s2 in room.enemies:
			if not s2.dead and float(s2.get("snipe", 0.0)) > 0.0 and float(s2.snipe) < 0.45 and dodge_t <= 0.0 and float(pl.roll_cd) <= 0.0:
				dodge_t = 1.5
				if rng.randf() < 0.6:
					var sd: Vector2 = (s2.p - p).orthogonal().normalized() * strafe
					move_dir = sd
					room.roll()
					stats.rolls += 1
		# an animal about to spring: most of the time we see it coming
		if e.has("beast") and str(e.beast.st) == "leap" and dist < 70.0 and dodge_t <= 0.0 and float(pl.roll_cd) <= 0.0:
			dodge_t = 1.0
			if rng.randf() < 0.6:
				move_dir = d.orthogonal().normalized() * strafe
				room.roll()
				stats.rolls += 1
		# roll out of trouble now and then
		if t - last_hit < 0.25 and float(pl.roll_cd) <= 0.0 and rng.randf() < 0.04:
			room.roll()
			stats.rolls += 1
		_unstick(dt, e.p)
		_heed(fin)
		_heed_heart()
		return
	# nobody in sight: top up the magazine and get on with the job; sprint
	# while there's stamina to spare, eat when hungry or thirsty
	sprint = float(pl.get("stam", 0.0)) > 50.0
	if g.needs.strength() < 0.8 and room.has_method("eat_food") and g.get("gear") != null and g.gear.count(g.gear.st().pouch) > 0:
		room.eat_food()
	if int(pl.ammo) < int(gs.mag) * 0.5 and float(pl.reload) <= 0.0:
		room.reload()
	var goal := _goal()
	move_dir = _go(goal, dt)
	if move_dir != Vector2.ZERO:
		aim_dir = move_dir
	# use things on the way
	if room.near != null:
		var k := str(room.near.kind)
		var ob: Dictionary = room.objective
		var want := false
		match k:
			"objective", "crew", "sf_survivor", "revive", "sf_revive", "charge", "hostage", "offer_cuff", "offer_lift", "breaker", "bk_locker":
				want = true
			"sf_salvage", "sf_scan":
				want = true
			"hack":
				want = str(room.near.term.kind) == "access" and (room.sec.hack as Dictionary).is_empty()
			"breach":
				want = room.near.get("lock") != null
			"br_door":
				want = fin is Dictionary and not fin.is_empty()
			"fin_take":
				want = true
			"warbase":
				want = (room.mission.has("last") or "way_out" in room) and not bool(room.near.q.get("on", false))
			"read":
				want = true
			"cargo":
				want = str(ob.kind) in ["rob", "store"] and room.near.cg.has("stash") and not room.near.cg.tagged and not bool(ob.done) and room.tag_room(room.near.cg) > 0
			"use":
				want = is_same(room.near.u, room.bot_use) and not bool(room.near.u.on)
			"street":
				want = room.street.job.has_method("bot_wants") and room.street.job.bot_wants(str(room.near.do))
			"exit", "sf_ship":
				want = bool(ob.get("failed", false)) or room.SiteOffer.bot_goal(room) == Vector2.INF and room.SiteOffer.behind(room) == "" and bool(ob.done) or (str(ob.kind) in ["core", "vault"] and bool(ob.taken))
		if want:
			room.interact()
			if k == "objective" and room.loot_ui != null:
				room.close_loot()
	_unstick(dt, goal)
	_heed(fin)
	_heed_heart()

## Moves that come down a line: out of it sideways.
const STRAIGHT := ["charge", "blast", "roar", "stab", "leech", "rail", "snap", "dash", "rites", "bowl",
	"point", "hush", "favours", "tip", "needles", "passes", "lance", "bank", "volley", "shards", "rise", "skewer", "horns", "fall",
	"gore", "saw", "fan", "carom", "spray", "haul", "whistle", "snare", "lurk", "bite", "guns", "broadside", "beam"]

## A boss to learn (duel.gd): keep off a way, shoot when something shows, and
## roll through what is about to land. `sharp` is how often it reads a blow
## right (--foot-bot-sharp 0..1).
var sharp := float(_arg("--foot-bot-sharp", "0.75"))
var read := {}                    # the blow it is looking at: {k, ok}

func _duel(dt: float):
	var d = room.duel
	var pl: Dictionary = room.player
	var p: Vector2 = pl.p
	var to: Vector2 = d.at - p
	var dist := to.length()
	aim_dir = to
	stats.falls = d.falls
	stats.phase = d.phase
	stats.dodges = d.dodges
	if d.ph != "fight":
		move_dir = -to.normalized() if dist < 90.0 else Vector2.ZERO
		if int(pl.ammo) < int(room.stats().mag) * 0.8 and float(pl.reload) <= 0.0:
			room.reload()
		return
	if t0 < 0.0:
		t0 = t
	stats.duel_s = snappedf(t - t0, 0.1)
	var open: bool = d.bare(p)
	# a target of theirs that shows is as good as an opening
	var see: Array = d.lures().filter(func(x): return room.los(p, x.p)) if d.learn and str(d.opened.get("k", "")) != "stagger" else []
	if not see.is_empty():
		see.sort_custom(func(a, b): return (a.p as Vector2).distance_to(p) < (b.p as Vector2).distance_to(p))
		aim_dir = (see[0].p as Vector2) - p
		open = true
	ads = open or dist > 150.0        # an opening is worth slowing down for
	strafe_t -= dt
	if strafe_t <= 0.0:
		strafe_t = rng.randf_range(0.9, 2.2)
		strafe = -strafe
	var want := 120.0 if not open else 95.0
	var side := to.orthogonal().normalized() * strafe
	move_dir = (side * 0.8 + to.normalized() * clampf((dist - want) / 40.0, -1.0, 1.0)).normalized()
	if not room.los(p, d.at):
		move_dir = _go(d.at, dt)
	if d.b._hot(p + move_dir * 16.0) or room.blocked(p + move_dir * 14.0, 7.0):
		strafe = -strafe
		move_dir = (d.box.get_center() - p).normalized()
	# shoot: all of it into an opening, a little at the plate otherwise
	if int(pl.ammo) > 0 and float(pl.reload) <= 0.0 and float(pl.cool) <= 0.0 and (not see.is_empty() or room.los(p, d.at)) and (open or int(pl.ammo) > int(room.stats().mag) * 0.6):
		room.fire()
	elif int(pl.ammo) < int(room.stats().mag) * 0.6 and float(pl.reload) <= 0.0 and not open:
		room.reload()
	var hide := _shelter(d, p)
	if hide != Vector2.INF:
		move_dir = _go(hide, dt) if p.distance_to(hide) > 7.0 else Vector2.ZERO
	elif d.post() != Vector2.INF:          # work to do that no gun does
		var go: Vector2 = d.post()
		move_dir = _go(go, dt) if p.distance_to(go) > 12.0 else Vector2.ZERO
	var due: float = d.due(p)
	var k := "%s%d%d" % [d.mv, d.si, int(d.falls)]
	if due < 9.0 and str(read.get("k", "")) != k:
		read = {"k": k, "ok": rng.randf() < sharp, "at": rng.randf_range(0.06, 0.20)}
	if due < float(read.get("at", 0.0)) and bool(read.get("ok", false)) and float(pl.roll) <= 0.0:
		var out := side if d.mv in STRAIGHT else (to.normalized() if dist < 60.0 and rng.randf() < 0.4 else side)
		if room.blocked(p + out * 60.0, 7.0):
			out = -out
		move_dir = out
		room.roll()
		stats.rolls += 1
	if hide == Vector2.INF or p.distance_to(hide) > 7.0:
		_unstick(dt, d.at)

## What only a wall stops (the Admiral's broadside and the turning Light): the
## far side of the nearest blast door that is up. Read right as often as a blow.
func _shelter(d, p: Vector2) -> Vector2:
	if not d.mv in ["broadside", "beam"]:
		return Vector2.INF
	var k := "hide%s%d%d" % [d.mv, d.si, int(d.falls)]
	if str(hidden.get("k", "")) != k:
		hidden = {"k": k, "ok": rng.randf() < sharp}
	if not bool(hidden.ok):
		return Vector2.INF
	var best := Vector2.INF
	for bl in d.b.blocks:
		if not bl.up:
			continue
		var c: Vector2 = Rect2(bl.r).get_center()
		var away: Vector2 = Vector2.DOWN if d.mv == "broadside" else (c - (d.b.centre as Vector2)).normalized()
		var q: Vector2 = c + away * (absf(away.x) * Rect2(bl.r).size.x * 0.5 + absf(away.y) * Rect2(bl.r).size.y * 0.5 + 12.0)
		if not room.blocked(q, 7.0) and p.distance_to(q) < p.distance_to(best):
			best = q
	return best

var hidden := {}

var t0 := -1.0

## On a flagship: out of whatever is marked on the deck, and once the decks go
## nothing matters but the way out.
func _heed(fin):
	if not fin is Dictionary or fin.is_empty():
		return
	var p: Vector2 = room.player.p
	if str(fin.phase) == "escape":
		move_dir = _go(room.exit_p, 0.0)
		sprint = true
	for h in fin.haz:
		if float(h.t) < 0.25:
			continue           # it takes a moment to notice
		if str(h.kind) == "lance":
			var a: Vector2 = h.p
			var q := Geometry2D.get_closest_point_to_segment(p, a, a + Vector2.from_angle(float(h.a)) * 420.0)
			if p.distance_to(q) < 24.0:
				move_dir = (p - q).normalized() if p.distance_to(q) > 1.0 else Vector2.from_angle(float(h.a)).orthogonal()
		elif p.distance_to(h.p) < float(h.r) + 10.0 and str(h.kind) != "fire":
			move_dir = (p - (h.p as Vector2)).normalized() if p.distance_to(h.p) > 1.0 else Vector2.DOWN

## Before a mothership's captain: off the marked floor, and roll through rings.
func _heed_heart():
	if not room.mission.has("last") or room.ph != "boss":
		return
	var p: Vector2 = room.player.p
	for h in room.hazards:
		var d := p.distance_to(h.p)
		if str(h.k) == "root" and float(h.t) > -0.8 and d < float(h.r) + 10.0:
			move_dir = (p - (h.p as Vector2)).normalized() if d > 1.0 else Vector2.DOWN
		elif str(h.k) == "ring" and float(h.t) > 0.0 and absf(d - float(h.r)) < 30.0 and float(room.player.roll_cd) <= 0.0:
			move_dir = ((h.p as Vector2) - p).normalized()
			room.roll()
			stats.rolls += 1

## Worth a grenade: a shield heavy facing you, or two or more bunched up.
func _nade_worth(e: Dictionary) -> bool:
	if room.shielded(e, room.player.p):
		return true
	var n := 0
	for o in room.enemies:
		if not o.dead and o.p.distance_to(e.p) < 70.0:
			n += 1
	return n >= 2

func _unstick(dt: float, _to: Vector2):
	var p: Vector2 = room.player.p
	if move_dir.length() > 0.1 and p.distance_to(last_p) < 0.5:
		stuck_t += dt
		if stuck_t > 0.8:
			move_dir = Vector2.from_angle(rng.randf() * TAU)
			path_t = 0.0
			if stuck_t > 1.4:
				stuck_t = 0.0
	else:
		stuck_t = 0.0
	last_p = p
