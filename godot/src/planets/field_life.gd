extends "res://src/onfoot/foe_life.gd"
## Life where a contract sends you on open ground: raider camps, old bunkers,
## caves, ore fields and crash sites (clear, bounty, rescue, salvage). The generic
## half is onfoot/foe_life.gd; the walled base has base_life.gd.
##
##   watch    "late" at night (half of them asleep), "supper" at first light or by
##            the seed, "idle"; in a storm they keep to the fire
##   fires    the ones the site has get logs to sit on
##   strip    at a wreck they kneel along the hull and take it apart
##   workers  dig at the ore, or carry crates in a camp. Talk to one: the first
##            cuts the siren, the second the lights (night), then they go aboard
##            your ship
##   siren    camps, bunkers and caves: whoever notices you runs for it
##   herds    animals that bolt turn their heads (startled() in foe_life.gd)
##   crew     the survivors of a crash call to you when you come near
##
## Hooks in surface.gd: make() at the end of setup(), step(), near(), use(),
## hud(), draw_place(), fx().

const Folk := preload("res://src/onfoot/folk.gd")
const Nav := preload("res://src/planets/street_nav.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Daylight := preload("res://src/planets/daylight.gd")
const NightOps := preload("res://src/planets/night_ops.gd")
const KINDS := ["camp", "bunker", "cave", "ore", "crash"]
const EXTRA := 3                 # off duty, over and above the garrison
const ON_FEET := 0.25
const HURRY := 5
const ROAM := 620.0
const HIDE_R := 170.0            # survivors hide away from where they sit
const DOOR_R := 420.0            # nobody camps this near your ship
const CUT_T := 2.4
const CALL_R := 230.0
const RED := Color(1.0, 0.18, 0.12)
const FIRE := Color(1.0, 0.56, 0.24)
const PLAN := {"late": [["cots", 3], ["fire", 3], ["cards", 2], ["strip", 1]], "supper": [["fire", 5], ["cards", 2], ["strip", 2], ["mend", 1], ["talk", 2]],
	"idle": [["cards", 4], ["strip", 3], ["fire", 2], ["talk", 2], ["mend", 1]], "storm": [["fire", 4], ["strip", 1], ["mend", 1]]}
const TELLS := {"late": "Low fires and snoring: most of them are asleep", "supper": "Smoke and soup on the wind: they are eating", "idle": "Laughter ahead: nobody is expecting you", "storm": "They are keeping their heads down in this weather"}
const CALLS := ["Over here! By the wreck!", "Somebody came! Over here!", "Mind yourself, they're all round us!"]

var kind := "camp"
var watch := "idle"
var c0 := Vector2.ZERO           # the middle of it
var nav: Nav
var fires: Array = []
var lamps: Array = []
var things: Array = []           # standing about: [model, p, face, order]
var cutting := {}
var doused: Array = []
var told := false
var called := false

static func make(s):
	var m: Dictionary = s.contract
	if str(m.get("type", "")) == "fallen" and s.street != null:
		return load("res://src/planets/fallen_life.gd").new(s, int(m.get("seed", 7)) ^ 0x51f5)
	if m.is_empty() or s.life != null or s.street != null or s.giant != null or s.enemies.is_empty() or m.has("item") or m.has("quiet") or m.has("tutorial") \
			or not str(s.map.get("kind", "")) in KINDS and not s.site.has("lair") or not str(m.get("type", "")) in ["clear", "bounty", "rescue", "salvage"] or not str(m.get("foe", "")) in CREWS:
		return null
	return load("res://src/planets/field_life.gd").new(s, int(m.get("seed", 7)) ^ 0x51f3)

func _init(scene, seed_: int):
	super(scene, seed_)
	_begin()

func _begin():
	kind = str(s.map.kind) if not s.site.has("lair") else "camp"      # an outlaw's own (haunts.gd)
	roam = ROAM
	c0 = s.map.boss_p if s.map.boss_p != Vector2.ZERO and not s.site.has("lair") else s.map.focus
	var m: Dictionary = s.contract
	watch = str(m.get("watch", "late" if NightOps.is_night(s) else "supper" if bool(m.get("dawn", false)) else ["supper", "idle"][rng.randi() % 2]))
	if rain() > 0.5 and str(m.get("watch", "")) == "":
		watch = "storm"
	if not s.map.has("reached"):
		s.map.reached = Gen.reach(s.map, Gen.tile_of(s.map.spawn))
	_lay_out()
	nav = Nav.new(s.map, s.solids + s.covers, [])      # the ways round the site (surface.gd path_to)
	_workers()
	_people()
	if NightOps.is_night(s):         # enough of the light reaches people to tell who they are
		s.vox.material.set_shader_parameter("amb_col", (s.look.amb_col as Color) * 1.5)
		s.vox.material.set_shader_parameter("fill_col", (s.look.fill_col as Color) * 1.3)
	_pools()

# ------------------------------------------------------------------- places

## Level open ground for something this big, as near the wanted spot as can be.
func _room(want: Vector2, half: Vector2, far := 330.0) -> Vector2:
	for i in range(240):
		var p := want + Vector2.from_angle(i * 2.4) * far * sqrt(i / 240.0)
		if p.distance_to(s.ramp_p) < DOOR_R or _taken(p, half):
			continue
		var fine := true
		for y in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for x in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var q := p + Vector2(x, y) * half
				if not s.floor_at(q) or s.blocked(q, 7.0) or absf(s.ground_lift(q) - s.ground_lift(p)) > 1.0 or _wet(q):
					fine = false
		if fine and _reached(p):
			return p
	return Vector2.INF

## In a stream or on the ice of a pond.
func _wet(p: Vector2) -> bool:
	if not s.map.has("nat_pre"):              # an outlaw's own ground is dry
		return false
	return int(s.map.get("nat", s.map.nat_pre)[floori(p.y / Gen.T) * int(Gen.W) + floori(p.x / Gen.T)]) == Gen.NAT_GULLY

## Can you walk there from your ship?
func _reached(p: Vector2) -> bool:
	return s.map.reached[floori(p.y / Gen.T) * int(Gen.W) + floori(p.x / Gen.T)] == 1

## Something stands there, or it is hidden behind a hut from where you look.
func _taken(p: Vector2, half: Vector2) -> bool:
	var r := Rect2(p - half, half * 2.0).grow(8.0)
	if s.map.get("survivors", []).any(func(q): return p.distance_to(q) < HIDE_R):
		return true
	for q in [s.map.boss_p] + s.crates.map(func(c): return c.p) + s.salvage_pts.map(func(c): return c.p) + s.ore_nodes.map(func(c): return c.p):
		if r.grow(16.0).has_point(q):
			return true
	for q: Rect2 in s.solids:
		if q.size.x > 50.0 and r.intersects(Rect2(q.position - Vector2(4, 44), q.size + Vector2(8, 60))):
			return true
	return nooks.any(func(n): return r.intersects(Rect2(n.p - n.half, n.half * 2.0)))

func _put(model: String, p: Vector2, face := 0.0, solid := Vector2.ZERO, order := 0.0):
	things.append([model, p, face, order])
	if solid != Vector2.ZERO:
		s.covers.append(Rect2(p - solid * 0.5, solid))

func _nook(k: String, want: Vector2, half: Vector2, seats: Array) -> Dictionary:
	var p := _room(want, half)
	if p == Vector2.INF:
		return {}
	var n := nook(k, p, seats)
	n.half = half
	return n

func _lay_out():
	yards()
	var hot: Array = s.map.get("fires", []).duplicate()
	hot.sort_custom(func(a, b): return a.distance_to(c0) < b.distance_to(c0))
	hot = hot.filter(func(p): return not s.map.get("survivors", []).any(func(q): return p.distance_to(q) < HIDE_R))
	for p: Vector2 in hot.slice(0, 2):          # the fires they have, and somewhere to sit at them
		_round(p)
	if fires.is_empty() and kind != "ore":
		var p := _room(c0 + Vector2(-60, 70), Vector2(48, 42))
		if p != Vector2.INF:
			_put("vx_cl_fire", p, 0.0, Vector2(22, 18))
			_round(p)
			s.terrain.lamps.append([p, 20.0, 210.0, Color(1.0, 0.42, 0.12), 1.6])
	if kind == "crash":
		_wreck()
	var at := func() -> Vector2: return c0 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 260.0)
	var n: Dictionary
	if watch != "storm":
		n = _nook("cards", at.call(), Vector2(34, 30), [[Vector2(-20, 0), 0.0, "cards"], [Vector2(20, 0), PI, "cards"], [Vector2(0, -19), PI * 0.5, "cards"], [Vector2(0, 19), -PI * 0.5, "cards"]])
		if not n.is_empty():
			_put("vx_pt_table", n.p, 0.0, Vector2(18, 16))
			for q in n.seats:
				_put("vx_pt_stool", q.p, 0.0, Vector2.ZERO, -0.3)
			_lamp(n.p + Vector2(0, 10))
		n = _nook("cots", at.call(), Vector2(56, 34), [[Vector2(-29, -13), 0.0, "sleep", 4.6], [Vector2(-27, 17), 0.0, "sleep", 4.6], [Vector2(27, 1), 0.0, "sleep", 4.6]])
		if not n.is_empty():
			for q in n.seats:
				_put("vx_cl_cot", q.p, 0.0, Vector2.ZERO, -2.0)
	n = _nook("mend", at.call(), Vector2(44, 28), [[Vector2(-32, 6), 0.0, "work"]])
	if not n.is_empty():
		_put("vx_fo_cart", n.p + Vector2(4, 0), 0.0, Vector2(36, 18))
		_put("vx_pt_tools", n.p + Vector2(-32, 20))
	n = _nook("talk", at.call(), Vector2(26, 14), [[Vector2(-13, 0), 0.0, "talk"], [Vector2(13, 0), PI, "talk"]])
	for i in range(n.get("seats", []).size()):
		n.seats[i].nr = i
	if kind in ["crash", "ore"]:
		return
	var p := _room(at.call(), Vector2(34, 22))
	if p != Vector2.INF:
		_put("vx_cl_kennel", p, 0.0, Vector2(28, 24))
		_put("vx_cl_bowl", p + Vector2(27, 13))
		nooks.append({"k": "kennel", "p": p, "half": Vector2(34, 22), "seats": []})
	p = _room(at.call(), Vector2(14, 12))
	if p != Vector2.INF:
		siren = {"p": p, "cut": false, "wail": 0.0, "runner": null, "crank": 0.0}
		s.covers.append(Rect2(p - Vector2(6, 5), Vector2(12, 10)))
		nooks.append({"k": "siren", "p": p, "half": Vector2(14, 12), "seats": []})
	if NightOps.is_night(s):
		p = _room(at.call(), Vector2(14, 14))
		if p != Vector2.INF:
			breaker = {"p": p, "off": false, "fixer": null, "fix": 0.0}
			s.covers.append(Rect2(p - Vector2(5, 9), Vector2(10, 18)))
			nooks.append({"k": "breaker", "p": p, "half": Vector2(14, 14), "seats": []})

func _lamp(p: Vector2):
	lamps.append(p)
	s.terrain.lamps.append([p, 24.0, 90.0, Color(1.0, 0.74, 0.46), 0.9])

## Logs round a fire, wherever there is room for one.
func _round(p: Vector2):
	var seats: Array = []
	for q in [[Vector2(-34, 3), 0.0, "eat"], [Vector2(34, 3), PI, "eat"], [Vector2(-13, -30), PI * 0.5, "warm"], [Vector2(13, -30), PI * 0.5, "eat"]]:
		var at: Vector2 = p + (q[0] as Vector2)
		if s.floor_at(at) and not s.blocked(at, 6.0) and absf(s.ground_lift(at) - s.ground_lift(p)) < 1.0:
			seats.append(q)
	if seats.size() < 2:
		return
	fires.append(p)
	for q in seats:
		if absf((q[0] as Vector2).x) > 20.0:
			_put("vx_cl_log", p + (q[0] as Vector2), 0.0, Vector2.ZERO, -3.0)
	if seats.any(func(q): return (q[0] as Vector2).y < -20.0):
		_put("vx_cl_log", p + Vector2(0, -31), PI * 0.5, Vector2.ZERO, -3.0)
	nook("fire", p, seats).half = Vector2(48, 42)

## Along the near side of the hull, then at what lies thrown about.
func _wreck():
	var hull: Vector2 = s.map.wreck.p if s.map.has("wreck") else s.map.focus
	var hulls: Array = []
	for q in s.map.marks:
		if str(q.get("model", "")).begins_with("vx_ww_") and not q.p in hulls:
			hulls.append(q.p)
	for q in s.map.props:
		if str(q[0]) == "vx_wreck_large":
			hulls.append(q[1])
	hulls.sort_custom(func(a, b): return a.distance_to(hull) < b.distance_to(hull))
	for x in [-34.0, 52.0]:
		for h: Vector2 in hulls.slice(0, 3):
			var hit := false
			for y in range(-60, 230, 6):
				var at := h + Vector2(x, y)
				if not s.floor_at(at) or s.blocked(at, 8.0):
					hit = true
				elif hit:
					_strip(at + Vector2(0, 3), -PI * 0.5 + (0.7 if x < 0.0 else -0.7))
					break
	var parts: Array = s.salvage_pts.duplicate()
	parts.sort_custom(func(a, b): return (a.p as Vector2).distance_to(hull) < (b.p as Vector2).distance_to(hull))
	for q in parts:
		for x in [-30.0, 30.0]:
			if _strip((q.p as Vector2) + Vector2(x, 8), 0.0 if x < 0.0 else PI):
				break

func _strip(at: Vector2, face: float) -> bool:
	if not s.floor_at(at) or s.blocked(at, 7.0) or not _reached(at) or _wet(at) or nooks.filter(func(n): return str(n.k) == "strip").size() >= 4 or s.map.get("survivors", []).any(func(q): return at.distance_to(q) < HIDE_R) \
			or nooks.any(func(n): return Rect2(n.p - n.half, n.half * 2.0).has_point(at)):
		return false
	nook("strip", at, [[Vector2.ZERO, face, "work"]]).half = Vector2(14, 12)
	_put("vx_pt_tools", at + Vector2(18.0 if cos(face) < 0.0 else -18.0, 6))
	return true

# ------------------------------------------------------------------- people

func _able(e: Dictionary) -> bool:
	for k in ["cast", "outfit", "named", "asleep", "lair", "vip", "rival", "pact"]:
		if e.has(k) and str(e[k]) != "" and str(e[k]) != "false":
			return false
	return not e.dead and str(e.state) == "patrol" and fits(e)

func _people():
	mind_yards()
	var guards: Array = s.enemies.filter(func(e): return _able(e) and not e.has("life"))
	var spare: Array = []
	for i in range(EXTRA):
		var e: Dictionary = s.spawn_enemy(c0, 0, "")
		e.merge({"brood": "", "bot": "", "wr": "", "co": ""}, true)
		if fits(e):
			spare.append(e)
		else:
			e.dead = true
	var most := spare.size() + int(guards.size() * (1.0 - ON_FEET))
	var seats: Array = []
	for i in range(5):               # one at each place before the second
		for q in PLAN[watch]:
			var free := free_seats(str(q[0]))
			var pair: bool = str(q[0]) in ["cards", "talk"]       # nobody plays or chats alone
			if pair and i == 0:
				seats.append_array(free.slice(0, 2))
			elif i < int(q[1]) and i < free.size() and not (pair and i == 1):
				seats.append(free[i])
	for q in seats.slice(0, most):
		var e = null
		if not spare.is_empty():
			e = spare.pop_back()
		else:
			var l: Array = guards.filter(func(o): return not o.has("life"))
			if l.is_empty():
				break
			l.sort_custom(func(a, b): return a.p.distance_to(q.p) < b.p.distance_to(q.p))
			e = l[0]
		settle(e, q)
	for e in spare:
		e.dead = true
	s.enemies = s.enemies.filter(func(e): return not e.dead)
	# two alone have nothing to say, and one no game to play
	for n in nooks:
		if str(n.k) in ["cards", "talk"] and n.seats.filter(func(q): return q.who != null).size() == 1:
			for q in n.seats:
				if q.who != null:
					leave(q.who)
	var kn: Array = nooks.filter(func(n): return str(n.k) == "kennel")
	if kn.is_empty() or s.tier_n() < 2 and rng.randf() < 0.5:
		return
	var rest: Vector2 = kn[0].p + Vector2(34, 2)
	var of: Array = guards.filter(func(e): return not e.has("life"))
	if not of.is_empty():
		hound(of[0].p + Vector2(18, 8), of[0])
	if of.is_empty() or s.tier_n() >= 3:
		hound(rest, null, rest)

# ------------------------------------------------------------------ workers

func _workers():
	if kind == "crash":
		return
	var ore: Array = s.ore_nodes.filter(func(o): return (o.p as Vector2).distance_to(c0) < 420.0 and (o.p as Vector2).distance_to(s.ramp_p) > DOOR_R)
	ore.sort_custom(func(a, b): return a.p.distance_to(c0) < b.p.distance_to(c0))
	for i in range(3 if ore.size() > 2 else 2):
		var a := {"walk": 0.0, "moving": false, "arms": "", "folk": Folk.make(["overalls", "dockhand", "flannel"][i], int(s.contract.get("seed", 7)) % 7919 + i * 53), "face": 0.0,
			"temper": TEMPER[(i + int(s.contract.get("seed", 7))) % TEMPER.size()], "mood": "", "t": rng.randf() * 4.0, "leg": 0}
		if ore.size() > i:
			a.rock = ore[i].p
			a.at = s.clear_spot((a.rock as Vector2) + Vector2(18 if i % 2 else -18, 16))
			a.job = "dig"
		else:
			var from := _room(c0 + Vector2.from_angle(rng.randf() * TAU) * 180.0, Vector2(16, 14))
			var to := _room(c0 + Vector2.from_angle(rng.randf() * TAU) * 220.0, Vector2(16, 14))
			if from == Vector2.INF or to == Vector2.INF or from.distance_to(to) < 60.0:
				continue
			a.ends = [from, to]
			a.at = from
			a.job = "haul"
			for q in a.ends:
				_put("vx_int_clut_sacks", q + Vector2(0, -16))
				nooks.append({"k": "sacks", "p": q, "half": Vector2(16, 18), "seats": []})
		a.p = a.at
		if _reached(a.p):
			workers.append(a)

func go(a: Dictionary, to: Vector2, sp: float, dt: float) -> bool:
	s.walk_path(a, to, sp, dt)
	return (a.p as Vector2).distance_to(to) < 16.0

func _toil(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	if str(a.job) == "haul":
		var to: Vector2 = a.ends[int(a.leg)]
		a.arms = "carry" if int(a.leg) == 1 else ""
		if (a.p as Vector2).distance_to(to) > 14.0:
			s.walk_path(a, to, 44.0, dt)
			if float(a.t) > 30.0:            # no way through: the other way then
				a.t = 0.0
				a.leg = 1 - int(a.leg)
			elif float(a.t) > 3.0 and a.has("there"):
				a.erase("there")
				a.t = 0.0
			return
		if not a.has("there"):
			a.there = true
			a.t = 0.0
		face_to(a, to + Vector2(0, -16), dt)
		a.arms = "reach%d" % (int(float(a.t) * 1.4) % 2)
		if float(a.t) > 3.0:
			a.erase("there")
			a.t = 0.0
			a.leg = 1 - int(a.leg)
		return
	if (a.p as Vector2).distance_to(a.at) > 10.0:
		a.arms = ""
		s.walk_path(a, a.at, 44.0, dt)
		return
	face_to(a, a.rock, dt)
	a.arms = "dig%d" % (int(float(a.t) * 1.5) % 2) if fmod(float(a.t), 17.0) < 13.0 else "rub%d" % (int(float(a.t) * 2.0) % 2)

func _flee(a: Dictionary, dt: float):
	a.kneel = false
	a.arms = ""
	if go(a, s.ramp_p, 104.0, dt) or (a.p as Vector2).distance_to(s.ramp_p) < 40.0:
		a.gone = true
		lost += 1

func can_cut() -> bool:
	return not siren.is_empty() and not bool(siren.cut)

func can_douse() -> bool:
	return not breaker.is_empty() and not bool(breaker.off)

func ask(a: Dictionary):
	a.kneel = false
	a.arms = ""
	a.t = 0.0
	asked += 1
	if can_cut() and not workers.any(func(o): return str(o.mood) == "siren"):
		a.mood = "siren"
		_says("You're not with them? They have a siren that gets every one of them up. Give me a minute with it.")
	elif can_douse() and not workers.any(func(o): return str(o.mood) == "lights"):
		a.mood = "lights"
		_says("I can put their lamps out. They'll send someone to look, so be quick.")
	else:
		a.mood = "run"
		_says("Is that your ship? We'll be aboard. Thank you.")

func _says(line: String):
	g.comms.say("A worker", str(s.site.name), line, TEAL, false, true)

func _help(a: Dictionary, dt: float):
	var it: Vector2 = breaker.p if str(a.mood) == "lights" else siren.p
	var to := it + (Vector2(16, 0) if str(a.mood) == "lights" else Vector2(0, 16))
	if (a.p as Vector2).distance_to(to) > 16.0 and (a.p as Vector2).distance_to(it) > 24.0:
		s.walk_path(a, to, 74.0, dt)
		a.t = 0.0
		return
	face_to(a, it, dt)
	a.t = float(a.t) + dt
	a.arms = "reach%d" % (int(float(a.t) * 2.4) % 2)
	if float(a.t) < 2.4:
		return
	if str(a.mood) == "lights":
		douse(true)
	elif can_cut():
		_cut()
	a.mood = "run"

# --------------------------------------------------------------- each frame

func fighting() -> bool:
	return s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and str(e.role) != "turret" and not e.get("surrendered", false))

func step(dt: float):
	super(dt)
	if dt <= 0.0 or s.dead:
		return
	var war := fighting()
	if war:
		on = false
	elif not told and s.player.p.distance_to(c0) < 700.0:
		told = true
		g.notify(str(TELLS[watch]), TEAL)
	_siren(war, dt)
	_breaker(dt)
	startled(s.fauna.beasts, dt)
	for a in workers:
		_worker(a, war, dt)
	if not cutting.is_empty():
		cutting.t = float(cutting.t) + dt
		if bool(siren.cut) or s.player.p.distance_to(siren.p) > 50.0:
			cutting = {}
		elif float(cutting.t) >= CUT_T:
			cutting = {}
			_cut()
	if not called and kind == "crash" and not s.crew.is_empty() and not bool(s.crew.get("following", false)) and s.player.p.distance_to(s.crew.p) < CALL_R:
		called = true
		g.notify("\"%s\"" % CALLS[int(s.contract.get("seed", 7)) % CALLS.size()], TEAL)

func wail():
	siren.wail = WAIL
	siren.done = true
	beep = 0.0
	on = false
	g.notify("The siren! They're all up", Color("#ff6b4a"))
	var most := HURRY
	var up: Array = s.enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and str(e.role) != "turret")
	up.sort_custom(func(a, b): return a.p.distance_to(s.player.p) < b.p.distance_to(s.player.p))
	for e in up:
		if most > 0 and not e.boss:
			most -= 1
			e.state = "fight"
			e.hunt = true
		elif e.has("life"):
			leave(e)

func douse(off: bool):
	if breaker.is_empty() or bool(breaker.off) == off:
		return
	breaker.off = off
	breaker.fix = 0.0
	if off:                          # a fire burns on; what hangs on a wire doesn't
		var hot: Array = fires + s.look.get("fires", [])
		doused = s.terrain.lamps.filter(func(l): return not hot.any(func(f): return (l[0] as Vector2).distance_to(f) < 4.0))
		s.terrain.lamps = s.terrain.lamps.filter(func(l): return not l in doused)
	else:
		s.terrain.lamps.append_array(doused)
		doused = []
	_pools()
	g.audio.play("clamp", Vector2.ZERO, -3.0)
	g.notify("Every lamp they have is out: with your suit light off they only see you up close" if off else "They have the lights back on", GOOD if off else Color("#ffd27a"))

## The pools their lamps and fires throw on the ground (daylight.gd).
func _pools():
	var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGB8)
	if breaker.is_empty() or not bool(breaker.off):
		for l in s.map.lamps + lamps:
			Daylight._pour(s, img, l, 150.0, s.look.lamp)
	if rain() < 0.6:
		for p in fires:
			Daylight._pour(s, img, p, 190.0, FIRE)
	var m: ShaderMaterial = s.terrain.liquid
	m.set_shader_parameter("tone", Vector3(0.995, 0.995, 0.995))      # (the pools need one)
	m.set_shader_parameter("pools", ImageTexture.create_from_image(img))
	m.set_shader_parameter("pools_size", Vector2(Gen.W, Gen.H) * Gen.T)
	m.set_shader_parameter("pools_k", 4.0 if NightOps.is_night(s) else 0.5)

# --------------------------------------------------------- near, use, words

func near() -> bool:
	var me: Vector2 = s.player.p
	var k: String = g.controls.prompt("interact")
	if can_cut() and me.distance_to(siren.p) < 32.0:
		s.near = {"kind": "life", "do": "siren", "at": siren.p}
		s.prompt = k + " Cut the siren's wire" if cutting.is_empty() else "Cutting the wire... %d%%: stay by it" % int(100.0 * float(cutting.t) / CUT_T)
		return true
	if can_douse() and me.distance_to(breaker.p) < 32.0:
		s.near = {"kind": "life", "do": "lights", "at": breaker.p}
		s.prompt = k + " Pull the breaker: every lamp they have"
		return true
	for a in workers:
		if not a.has("gone") and str(a.mood) in ["", "hide", "beg"] and me.distance_to(a.p) < 34.0:
			s.near = {"kind": "life", "do": "worker", "ref": a, "at": a.p}
			s.prompt = k + " Speak to the worker"
			return true
	return false

func use(nr: Dictionary):
	match str(nr.get("do", "")):
		"siren":
			if cutting.is_empty():
				cutting = {"t": 0.0}
				g.audio.play("tick", Vector2.ZERO, -4.0)
		"lights":
			douse(true)
		"worker":
			ask(nr.ref)

func hud() -> Array:
	var l: Array = []
	if wailing():
		l.append(["The siren is sounding: %d s, or cut it" % ceili(float(siren.wail)), Color("#ff6b4a")])
	elif not siren.is_empty() and siren.runner != null:
		l.append(["One of them is running for the siren", Color("#ffb347")])
	if not breaker.is_empty() and bool(breaker.off):
		l.append(["Their lights are out" + (", someone is coming to see" if breaker.fixer != null else ""), GOOD])
	return l

# ------------------------------------------------------------------ drawing

func _light(v, p: Vector2, up: float, r: float, col: Color, k: float):
	v.add_light(p - Vector2(0, s.ground_lift(p) * float(v.view_tan)), up, r, col, k)

func fx():
	if wailing() and s.visible_at(siren.p, 130.0):
		var k := 0.5 + 0.5 * sin(s.t * 5.0)
		var c: Vector2 = siren.p - Vector2(0, s.ground_lift(siren.p) * s.vox.view_tan)
		for i in range(10):
			s.fx_node.draw_circle(c, 12.0 + 11.0 * i, Color(RED, 0.03 * k))

func draw_place(v):
	var t: float = s.t
	for q in things:
		if s.visible_at(q[1], 60.0):
			v.put(q[0], q[1], q[2], 1.0, Color(0, 0, 0, 1), s.ground_lift(q[1]), (q[1] as Vector2).y + float(q[3]))
			if str(q[0]) == "vx_cl_fire" and rain() < 0.6:
				Blasts.flame(v, q[1], t, 0.34, 0.0, s.ground_lift(q[1]) + 2.0, (q[1] as Vector2).y + 0.3)
	for p: Vector2 in fires:
		if s.visible_at(p, 160.0) and rain() < 0.6:
			_light(v, p + Vector2(0, 6), 22.0, 130.0, FIRE, 1.2 + 0.18 * sin(t * 11.0) + 0.1 * sin(t * 23.0))
	for p: Vector2 in lamps:
		if s.visible_at(p, 90.0) and not (not breaker.is_empty() and bool(breaker.off)):
			_light(v, p, 40.0, 100.0, Color(1.0, 0.78, 0.52), 0.4)
	if not siren.is_empty() and s.visible_at(siren.p, 60.0):
		v.put("vx_cl_siren", siren.p, 0.4, 1.0, Color(0, 0, 0, 1), s.ground_lift(siren.p), siren.p.y)
		if wailing():
			_light(v, siren.p, 52.0, 190.0, RED, 1.9 * maxf(0.0, sin(t * 5.0)))
	if not breaker.is_empty() and s.visible_at(breaker.p, 40.0):
		v.put("vx_cl_breaker" + ("_off" if bool(breaker.off) else ""), breaker.p, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(breaker.p), breaker.p.y)
	for a in workers:
		if a.has("gone") or not s.visible_at(a.p, 40.0):
			continue
		var z: float = s.ground_lift(a.p)
		if a.get("kneel", false):
			Folk.draw(v, a.folk, a.p, float(a.face), z, a.p.y + 0.1, 0.0, false, "bound", "kneel", 0.0, 0.0, 1.0)
			continue
		var arms := str(a.arms)
		if arms == "" and not a.moving:
			arms = Folk.doing(a.folk, "idle", t)
		Folk.draw(v, a.folk, a.p, float(a.face), z, a.p.y + 0.1, float(a.walk), bool(a.moving), arms)
	draw_loose(v)
