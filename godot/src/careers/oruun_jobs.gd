extends RefCounted
## Work the Oruun ask for at the Envoy's desk (factions/kith.gd), and nobody
## else posts. Reached as g.ojobs; jobs.gd hands every call for these kinds over
## (mine()), the same way as side_jobs.gd.
##
##   bells  carry a rack of glass bells out to a skiff. They crack when your hull
##          is hit or you slam into something, and pay by how many still ring.
##          The first one makes you a Guest.
##   choir  fly with singing skiffs to their jump point. Inside the ring of their
##          song your shields come back, even under fire.
##   hush   a ship has gone silent, and nothing marks it. Your set picks up its
##          hum, quicker as you close in, and its crew has dropped lamps on the
##          way it drifted. Then hold beside it while it is mended.
##   tune   lane chimes have drifted off their note. Sit on the gold ring round
##          each one, which breathes in and out, until it rings.
##
## Job fields: spots [{p, t, st, ...}], got, need, as in side_jobs.gd; bells:
## left (whole bells), hull (when last looked); choir: dest, wave; hush: embers
## [[x, y, lit]]. Ships carry ojob = the job's id.
## State: S.ojobs = {lit: {planet: [[x, y]]}}: chimes you tuned, which stay.

var g
var store_key := "ojobs"
var gone: Array = []                  # skiffs flying home after a job: {wi, p, a, t}
var hum_t := 0.0                      # s to the next hum, and the last one's age
var hummed := 9.0
var near_k := 0.0                     # how close the silent ship is, 0..1

const KINDS := ["bells", "choir", "hush", "tune"]
const NAMES := {"bells": "Glass bells", "choir": "Singing escort", "hush": "A ship gone silent", "tune": "Lane chimes"}
const MINUTES := {"bells": 4.5, "choir": 6.0, "hush": 6.5, "tune": 6.0}
const SKIFF := "vx_oruun_skiff"
const GOLD := Color("#ffcf7a")
const LILAC := Color("#c79bff")
const HARD := Color("#ff6a5a")
const BELLS := 6
const BELL_HULL := 0.07               # hull share that cracks one
const GIVE_R := 110.0
const GIVE_T := 1.3                   # s a bell takes to hand over
const SLOW := 80.0
const CHOIR := [2, 3, 3, 4, 4]
const CHOIR_NEED := [1, 2, 2, 3, 3]
const WAVES := [1, 2, 2, 3, 3]
const LANE := 5200.0
const START_R := 1200.0               # the choir waits for you
const SONG_R := 360.0
const SONG_K := 0.035                 # share of a shield face a second
const HUSH_D := Vector2(1700.0, 2500.0)
const HEAR_R := 3200.0
const FIND_R := 260.0
const EMBERS := 4
const EMBER_R := 230.0
const MEND_R := 105.0
const MEND_T := 14.0
const JAM_R := 330.0
const CHIMES := [2, 3, 3, 4, 4]
const NOTE_R := 170.0                 # the middle of the gold ring, and how far it breathes
const NOTE_BREATH := 55.0
const NOTE_W := [34.0, 32.0, 29.0, 26.0, 24.0]
const NOTE_T := 7.0
const LIT_MAX := 6
const CHIME_D := Vector2(900.0, 1300.0)

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"lit": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	gone = []
	hum_t = 0.0
	hummed = 9.0
	near_k = 0.0

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

# ------------------------------------------------------------------ posting

func make(o: Dictionary, reward: Dictionary):
	var tier := clampi(int(o.tier), 0, 4)
	o.site = g.jobs.rim_pos(int(o.planet))
	o.foe = "pirates"
	o.got = 0
	reward.credits = g.pay.job_pay(tier, float(MINUTES[o.kind]) * g.jobs.travel_mult(int(o.planet)))
	var at: String = g.jobs.place_name(int(o.planet))
	match str(o.kind):
		"bells":
			o.n = BELLS
			o.need = 1
			o.left = BELLS
			o.text = "Carry %d glass bells to an Oruun skiff off %s, whole" % [BELLS, at]
		"choir":
			o.n = CHOIR[tier]
			o.need = CHOIR_NEED[tier]
			o.waves = WAVES[tier]
			o.wave = 0
			o.text = "Fly with %d singing skiffs off %s and see at least %d away" % [int(o.n), at, int(o.need)]
		"hush":
			o.n = 1
			o.need = 1
			o.text = "Find an Oruun ship that went silent off %s, and mend it" % at
		"tune":
			o.n = CHIMES[tier]
			o.need = o.n
			o.text = "Tune %d lane chimes that have drifted off their note off %s" % [int(o.n), at]

# ------------------------------------------------------------------- set-up

func _rng(o: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(o.id) * 6151 + 17
	return r

func setup(o: Dictionary):
	var wi := int(o.planet)
	var r := _rng(o)
	var site: Vector2 = o.site
	var out: Vector2 = (site - (g.rocks.ring(wi).c as Vector2)).normalized()
	o.spots = []
	match str(o.kind):
		"bells":
			o.hull = g.damage.hull_frac()
			o.spots.append({"p": site, "t": 0.0, "st": "wait", "a": out.angle() + PI * 0.5})
		"choir":
			var lane := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			var mid: Vector2 = g.rocks.ring(wi).c
			o.dest = mid + (site + lane * LANE - mid).limit_length(site.distance_to(mid))      # round the rim, not out past it
			for i in range(int(o.n)):
				var p := site + lane * (i * -80.0) + out * (52.0 * (i % 2))
				var s := _ship(o, "concord", "frigate", p, "")
				s.model = SKIFF
				s.scripted = true
				s.convoy = true
				s.a = lane.angle()
				o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id)})
		"hush":
			var q: Vector2 = g.jobs.near_site(wi, site, r.randf() * TAU, r.randf_range(HUSH_D.x, HUSH_D.y))
			o.spots.append({"p": q.round(), "t": 0.0, "st": "lost", "a": r.randf() * TAU, "wave": false})
			o.embers = []
			var way := q - site
			for i in range(EMBERS):
				var u := (i + 0.75) / (EMBERS + 1.0)
				var e: Vector2 = site + way * u + way.orthogonal().normalized() * sin(u * PI) * r.randf_range(-380.0, 380.0)
				o.embers.append([roundf(e.x), roundf(e.y), false])
		"tune":
			for i in range(int(o.n)):
				var p: Vector2 = site if i == 0 else g.jobs.near_site(wi, site, TAU * i / float(o.n) + r.randf() * 0.6, r.randf_range(CHIME_D.x, CHIME_D.y))
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "wave": false})
	o.spawned = true
	if not g.smoke:
		g.notify({"bells": "The skiff is waiting. Come alongside gently: they hand the bells across one at a time",
			"choir": "The choir is ready. Stay inside their song and your shields come back",
			"hush": "This is where they were last heard. Listen: the hum quickens as you get closer",
			"tune": "The first chime is ahead. Sit on its gold ring and move with it"}[str(o.kind)], LILAC)

func _ship(o: Dictionary, fac: String, cls: String, p: Vector2, crew: String) -> Dictionary:
	var s: Dictionary = g.combat.toughen(g.combat.spawn(int(o.planet), fac, cls, p), int(o.get("tier", 0)), false)
	s.ojob = int(o.id)
	if crew != "":
		s.crew = crew
	return s

func ships(o: Dictionary) -> Array:
	var wi := int(o.get("planet", -1))
	if not g.jobs.world_ok(wi):
		return []
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(x): return int(x.get("ojob", -1)) == int(o.id))

func cleanup(o: Dictionary):
	for s in ships(o):
		g.S.worlds[int(o.planet)].warships.erase(s)

## Pirates: they know what Oruun work sells for.
func _raid(o: Dictionary, at: Vector2, n: int, why: String, prey: Array = []):
	var a := _rng(o).randf() * TAU + float(o.got) * 1.7 + float(o.get("wave", 0))
	for i in range(maxi(1, n + g.jobs.grudge(o))):
		var s := _ship(o, "rust", ["fighter", "fighter", "gunship", "corvette"][i % 4], at + Vector2.from_angle(a + i * 0.35) * 800.0, "pirate")
		s.aggro = true
		s.home = at
		if not prey.is_empty():
			s.prey = int(prey[i % prey.size()].id)
	g.combat.alert(why, HARD, true, "Pirates")

# --------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	g.jobs.send_help(o)
	if not o.get("spawned", false):
		setup(o)
		return
	match str(o.kind):
		"bells":
			_bells(o, wi, pos, dt)
		"choir":
			_choir(o, wi, pos, dt)
		"hush":
			_hush(o, wi, pos, dt)
		"tune":
			_tune(o, wi, pos, dt)

func _slow(v: float) -> bool:
	return (g.S.velocity as Vector2).length() < v and not g.combat.flag_down()

func _done(o: Dictionary):
	g.kith.did(str(o.get("kith", "oruun")), str(o.kind))
	g.economy.complete(o)

func _bells(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var h: float = g.damage.hull_frac()
	if h > float(o.hull):
		o.hull = h                    # patched up on the way
	while float(o.hull) - h >= BELL_HULL and int(o.left) > int(o.got):
		o.hull = float(o.hull) - BELL_HULL
		o.left = int(o.left) - 1
		_sound("or_crack", Vector2.ZERO)
		_say("A bell cracked. %d still ring" % int(o.left), HARD)
	if int(o.left) <= 0:
		g.jobs.fail(o, "every bell broke")
		return
	var sp: Dictionary = o.spots[0]
	if pos.distance_to(sp.p) < 1500.0 and int(o.get("wave", 0)) == 0:
		o.wave = 1
		_raid(o, pos + (pos - (sp.p as Vector2)).normalized() * 100.0, 1 + int(o.tier), "Somebody has heard what glass bells sell for")
	if pos.distance_to(sp.p) > GIVE_R or not _slow(SLOW) or _raider_near(wi, sp.p):
		return
	sp.t = float(sp.t) + dt
	_beam(pos, sp.p, GOLD, dt)
	if float(sp.t) >= GIVE_T:
		sp.t = 0.0
		o.got = int(o.got) + 1
		_sound("or_bell", sp.p, 0.9 + 0.08 * int(o.got))
	if int(o.got) >= int(o.left):
		o.reward.credits = g.pay.tidy(float(o.reward.credits) * (0.6 + 0.4 * float(o.left) / BELLS))
		_away(wi, sp)
		_say("All %d, and every one in tune" % BELLS if int(o.left) == BELLS else "%d of %d bells made it" % [int(o.left), BELLS], GOLD)
		_done(o)

func _choir(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var live: Array = []
	var c := Vector2.ZERO
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "gone"
			_say("One of the voices has stopped", HARD)
			continue
		sp.p = s.p
		live.append(s)
		c += s.p
	if not live.is_empty():
		c /= live.size()
		o.mid = c
		if pos.distance_to(c) < SONG_R:
			_sing(dt)
		var calm: bool = not w.warships.any(func(x): return g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(c) < 1500.0)
		for s in live:
			if pos.distance_to(c) < START_R:
				g.combat.fly(s, o.dest, dt, 1.5 if calm else 0.7)
			if (s.p as Vector2).distance_to(o.dest) < 90.0:
				w.warships.erase(s)
				o.got = int(o.got) + 1
				for sp in o.spots:
					if int(sp.ship) == int(s.id):
						sp.st = "done"
		var along := 1.0 - c.distance_to(o.dest) / LANE
		if int(o.wave) < int(o.waves) and along >= float(int(o.wave) + 1) / (int(o.waves) + 1.0):
			o.wave = int(o.wave) + 1
			_raid(o, c + ((o.dest as Vector2) - c).normalized() * 250.0, 2 + int(o.tier), "Pirates want the choir (wave %d of %d)" % [int(o.wave), int(o.waves)], live)
		return
	if int(o.got) >= int(o.need):
		_done(o)
	else:
		g.jobs.fail(o, "too few of the choir got away")

## Their song mends your shields, whoever is shooting.
func _sing(dt: float):
	var p = g.pilot
	for f in ["f", "r"]:
		var v: float = p.shield(f)
		if v < p.shield_max():
			p.st()["sh_" + f] = minf(p.shield_max(), v + p.shield_max() * SONG_K * dt)

func _hush(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var sp: Dictionary = o.spots[0]
	var d := pos.distance_to(sp.p)
	if str(sp.st) == "lost":
		near_k = clampf(1.0 - (d - FIND_R) / (HEAR_R - FIND_R), 0.0, 1.0)
		hummed += dt
		hum_t -= dt
		if hum_t <= 0.0 and near_k > 0.0:
			hum_t = lerpf(2.6, 0.45, near_k)
			hummed = 0.0
			_sound("or_hum", Vector2.ZERO, lerpf(0.8, 1.35, near_k), lerpf(-14.0, -3.0, near_k))
		for e in o.embers:
			if not bool(e[2]) and pos.distance_to(Vector2(e[0], e[1])) < EMBER_R:
				e[2] = true
				_sound("or_bell", Vector2(e[0], e[1]), 0.8, -8.0)
				_say("One of their lamps. They came this way", GOLD)
		if d < FIND_R:
			sp.st = "wait"
			_sound("or_ring", sp.p)
			_say("There. No lights, no song, but somebody is knocking on the hull", LILAC)
		return
	if d > MEND_R:
		return
	if not bool(sp.wave) and float(sp.t) > MEND_T * 0.25:
		sp.wave = true
		_raid(o, sp.p, 1 + int(o.tier), "Scavengers heard you find it")
	o.jam = _raider_near(wi, sp.p)
	if o.jam or not _slow(SLOW):
		return
	sp.t = float(sp.t) + dt
	_beam(pos, sp.p, Color("#7fffd0"), dt)
	if float(sp.t) >= MEND_T:
		o.got = 1
		_away(wi, sp)
		_sound("or_ring", sp.p)
		_say("They're singing again, all of them, badly", GOLD)
		_done(o)

func note_r(sp: Dictionary) -> float:
	return NOTE_R + NOTE_BREATH * sin(float(g.time) * 0.55 + (sp.p as Vector2).x * 0.01)

func note_w(o: Dictionary) -> float:
	return float(NOTE_W[clampi(int(o.get("tier", 0)), 0, 4)])

func _tune(o: Dictionary, wi: int, pos: Vector2, dt: float):
	for sp in o.spots:
		if str(sp.st) == "done":
			continue
		var d := pos.distance_to(sp.p)
		if d > 600.0:
			continue
		sp.on = absf(d - note_r(sp)) < note_w(o) and not g.combat.flag_down()
		if not sp.on:
			sp.t = maxf(0.0, float(sp.t) - dt * 0.5)
			continue
		var was := float(sp.t)
		sp.t = was + dt
		if int(was / 1.4) != int(float(sp.t) / 1.4):
			_sound("or_bell", sp.p, 0.75 + 0.5 * float(sp.t) / NOTE_T, -5.0)
		if not bool(sp.wave) and int(o.got) > 0 and int(o.got) % 2 == 1 and float(sp.t) > NOTE_T * 0.4:
			sp.wave = true
			_raid(o, sp.p, 1 + int(o.tier), "Pirates like these lanes dark and quiet")
		if float(sp.t) >= NOTE_T:
			sp.st = "done"
			sp.on = false
			o.got = int(o.got) + 1
			_keep(wi, sp)
			_sound("or_ring", sp.p)
			_say("It rings true: %d of %d" % [int(o.got), int(o.need)], GOLD)
	if int(o.got) >= int(o.need):
		_done(o)

func _raider_near(wi: int, p: Vector2) -> bool:
	return g.S.worlds[wi].get("warships", []).any(func(x): return g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(p) < JAM_R)

func _beam(a: Vector2, b: Vector2, col: Color, dt: float):
	if g.smoke or randf() > dt * 30.0:
		return
	g.add_beam(a, b, col, 1.5, "unit")
	g.fx_spark(b + Vector2(randf_range(-12, 12), randf_range(-9, 9)), col, 0.6)

func _sound(k: String, p: Vector2, pitch := 1.0, db := -4.0):
	if not g.smoke:
		g.audio.play(k, p, db, pitch)

func _say(text: String, col: Color):
	if not g.smoke:
		g.notify(text, col)

func _away(wi: int, sp: Dictionary):
	if not g.smoke:
		gone.append({"wi": wi, "p": sp.p, "a": float(sp.a), "t": float(g.time)})

func _keep(wi: int, sp: Dictionary):
	var lit: Dictionary = st().lit
	var a: Array = lit.get(str(wi), [])
	a.append([(sp.p as Vector2).x, (sp.p as Vector2).y])
	lit[str(wi)] = a.slice(maxi(0, a.size() - LIT_MAX))

# --------------------------------------------------------- where, what, how

func next(o: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for sp in o.get("spots", []):
		var d: float = (g.S.player as Vector2).distance_to(sp.p)
		if str(sp.st) == "wait" and d < bd:
			bd = d
			best = sp
	return best

func target(o: Dictionary) -> Dictionary:
	var sp := next(o) if int(o.planet) == int(g.S.current) else {}
	var p: Vector2 = o.get("mid", o.site) if str(o.kind) == "choir" else (sp.p if not sp.is_empty() else o.site)
	return {"planet": int(o.planet), "p": p, "label": {"bells": "ORUUN SKIFF", "choir": "THE CHOIR: %d OF %d AWAY" % [int(o.got), int(o.need)],
		"hush": "SILENT SHIP" if not sp.is_empty() else "LAST HEARD HERE", "tune": "LANE CHIME"}[str(o.kind)]}

func progress(o: Dictionary) -> float:
	match str(o.kind):
		"bells":
			return clampf(float(o.got) / maxf(1.0, float(o.left)), 0.0, 1.0)
		"choir":
			return clampf(1.0 - (o.get("mid", o.site) as Vector2).distance_to(o.dest) / LANE, 0.0, 1.0) if o.has("dest") else 0.0
		"hush":
			var sp: Dictionary = o.spots[0] if o.has("spots") else {}
			return 0.0 if sp.is_empty() or str(sp.st) == "lost" else 0.5 + 0.5 * clampf(float(sp.t) / MEND_T, 0.0, 1.0)
	return clampf(float(o.got) / maxf(1.0, float(o.need)), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var got := int(o.get("got", 0))
	var on: bool = here or got > 0
	match str(o.kind):
		"bells":
			return [[go, on], ["Keep the bells whole  %d/%d" % [int(o.left), BELLS], false], ["Hold beside the skiff and hand them over  %d" % got, false]]
		"choir":
			return [[go, on], ["Stay with the choir to its jump point  %d%%" % roundi(progress(o) * 100.0), false], ["Get %d of %d away  %d so far" % [int(o.need), int(o.n), got], got >= int(o.need)]]
		"hush":
			var found: bool = progress(o) > 0.0
			return [[go, on], ["Follow the hum and the lamps to the ship", found], ["Hold beside it while it is mended", false]]
	return [[go, on], ["Hold on the gold ring of each chime  %d/%d" % [got, int(o.need)], got >= int(o.need)]]

# ------------------------------------------------------------------ drawing

func _chime(v, p: Vector2, on: bool):
	v.put("vx_or_buoy" + ("_on" if on else ""), p, sin(g.time * 0.3 + p.x) * 0.15, 1.0)
	if on:
		v.add_light(p, 26.0, 110.0, GOLD, 0.8 + 0.25 * sin(g.time * 1.7 + p.x))

func _skiff(v, p: Vector2, a: float, lit: float):
	v.put(SKIFF, p, a, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
	if lit > 0.0:
		v.add_light(p, 20.0, 120.0, LILAC, 0.9 * lit)

func draw_voxel(v, wi: int):
	var d = g.drawer
	for e in st().lit.get(str(wi), []):
		var p := Vector2(float(e[0]), float(e[1]))
		if d.visible(p, 90.0) and not d.behind(p):
			_chime(v, p, true)
	for x in gone.duplicate():
		var u := (float(g.time) - float(x.t)) / 9.0
		if u >= 1.0 or int(x.wi) != wi:
			gone.erase(x)
			continue
		var p: Vector2 = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * 1800.0 * u * u
		if d.visible(p, 120.0):
			_skiff(v, p, float(x.a), 1.0)
	for o in g.S.contracts.active:
		if not mine(o) or int(o.planet) != wi or not o.get("spawned", false):
			continue
		for e in o.get("embers", []):
			var p := Vector2(e[0], e[1])
			if d.visible(p, 60.0):
				v.put("vx_or_ember", p + Vector2(0, sin(g.time * 0.8 + p.x) * 3.0), g.time * 0.2 + p.x, 1.0)
				v.add_light(p, 12.0, 90.0 if e[2] else 50.0, GOLD, (1.2 if e[2] else 0.5) * (0.8 + 0.2 * sin(g.time * 5.0 + p.y)))
		for sp in o.spots:
			if not d.visible(sp.p, 160.0) or d.behind(sp.p):
				continue
			match str(o.kind):
				"bells":
					_skiff(v, sp.p, float(sp.a), 1.0)
					if float(sp.t) > 0.0:               # the next one on its way across
						v.put("vx_or_bells", (g.S.player as Vector2).lerp(sp.p, float(sp.t) / GIVE_T), 0.0, 0.8, Color(0, 0, 0, 1), 14.0)
				"hush":
					var k := clampf(float(sp.t) / MEND_T, 0.0, 1.0)
					var knock: float = 1.0 if fmod(g.time, 2.4) < 0.12 else 0.0
					_skiff(v, sp.p, float(sp.a) + sin(g.time * 0.35) * 0.12 * (1.0 - k), maxf(k, knock * 0.6))
				"tune":
					if str(sp.st) != "done":
						_chime(v, sp.p, bool(sp.get("on", false)) and fmod(g.time, 0.5) < 0.3)

func draw(d, o: Dictionary, col: Color, k: float):
	var me: Vector2 = g.S.player
	match str(o.kind):
		"choir":
			if o.has("mid"):
				var c: Vector2 = o.mid
				for i in range(3):
					var u := fposmod(g.time * 0.25 + i / 3.0, 1.0)
					d.ci.draw_arc(c, SONG_R * u, 0, TAU, 64, Color(LILAC, 0.28 * (1.0 - u)), 2.0 * k)
				d.ci.draw_arc(c, SONG_R, 0, TAU, 72, Color(GOLD, 0.5 if me.distance_to(c) < SONG_R else 0.25), 1.5 * k)
				if me.distance_to(c) > SONG_R and me.distance_to(c) < 900.0:
					d.label(c + Vector2(0, -SONG_R - 10.0 * k), "INSIDE THE SONG YOUR SHIELDS COME BACK", GOLD, 11)
			return
		"hush":
			if str(o.spots[0].st) == "lost":
				var u := hummed / 1.1
				if near_k > 0.0 and u < 1.0:
					d.ci.draw_arc(me, (60.0 + 90.0 * near_k) * (0.4 + 0.6 * u), 0, TAU, 48, Color(LILAC, (0.25 + 0.6 * near_k) * (1.0 - u)), (1.5 + 3.0 * near_k) * k)
				var words := "NO SONG HERE" if near_k <= 0.0 else ("A FAINT HUM" if near_k < 0.35 else ("LOUDER" if near_k < 0.7 else "VERY CLOSE"))
				d.label(me + Vector2(0, -72.0 * k), words, LILAC, 11)
				return
	for sp in o.get("spots", []):
		if str(sp.st) != "wait" or not d.visible(sp.p, 300.0):
			continue
		var tx := ""
		var r := MEND_R
		var u := 0.0
		match str(o.kind):
			"bells":
				r = GIVE_R
				u = float(o.got) / maxf(1.0, float(o.left))
				tx = "RAIDERS TOO CLOSE" if _raider_near(int(o.planet), sp.p) else ("HANDING OVER  %d OF %d" % [int(o.got), int(o.left)] if int(o.got) > 0 else "COME ALONGSIDE GENTLY")
			"hush":
				u = float(sp.t) / MEND_T
				tx = "RAIDERS TOO CLOSE" if o.get("jam", false) and me.distance_to(sp.p) < r else "MENDING  %d%%" % int(100.0 * u)
			"tune":
				r = note_r(sp)
				u = float(sp.t) / NOTE_T
				var on: bool = sp.get("on", false)
				d.ci.draw_arc(sp.p, r, 0, TAU, 64, Color(GOLD, 0.13 if on else 0.07), note_w(o) * 2.0)
				tx = "HOLD IT  %d%%" % int(100.0 * u) if on else ("SIT ON THE GOLD RING" if u <= 0.0 else "LOSING THE NOTE")
		d.ci.draw_arc(sp.p, r, 0, TAU, 48, Color(GOLD if str(o.kind) == "tune" else col, 0.5), 1.5 * k)
		if u > 0.0:
			d.ci.draw_arc(sp.p, r, -PI / 2, -PI / 2 + TAU * clampf(u, 0.0, 1.0), 48, GOLD, 3.5 * k)
		d.label((sp.p as Vector2) + Vector2(0, -r - 10.0 * k), tx, GOLD, 11)
