extends RefCounted
## The Vharr's soldiers (onfoot/brood.gd) and the animals that hunt their own
## way (planets/beasts.gd): who turns up where, that every move has its
## frames, and what each does in a fight. dev: -- --smoke --group=beasts

const Brood := preload("res://src/onfoot/brood.gd")
const Kin := preload("res://src/onfoot/brood_kin.gd")
const Beasts := preload("res://src/planets/beasts.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const Wildlife := preload("res://src/planets/wildlife.gd")
const Quiet := preload("res://src/planets/quiet_life.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const HerdLife := preload("res://src/planets/herd_life.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_brood_table, test_brood_places, test_brood_moves, test_brood_kin, test_brood_people, test_beast_table, test_beast_moves, test_beasts_at_work, test_herds, test_herd_hunters, test_quiet, test_quiet_ways, test_kept, test_dens, test_den_hunt, test_story_beasts, test_living_land, test_trodden]

func ok(c: bool, what: String):
	t.ok(c, what)

func _model(n: String) -> bool:
	return FileAccess.file_exists("res://assets/voxel/%s.json" % n)

func _start():
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false

# -------------------------------------------------------------- the soldiers

func test_brood_table():
	var used := {"gunner": ["jab"], "brute": ["maul", "bash"], "leaper": ["crouch", "leap", "land", "slash"], "spitter": ["spit", "stab"], "officer": ["sweep", "call"],
		"broodling": ["gather", "hop", "nip"], "thorn": ["loose", "prick"], "carrier": ["hatch", "stomp"], "sketh": ["cleave"]}
	var bad: Array = []
	for k in Brood.KINDS:
		for f in ["", "_w0", "_w1", "_w2", "_w3"] + (["_fall0", "_fall1", "_down"] if k != "sketh" else ["_a", "_k"]):     # Sketh kneels
			if not _model(Brood.model(k, f)):
				bad.append(k + f)
		for mv in used[k]:
			for fr in Brood.MOVES[mv].f:
				if not _model(Brood.model(k, str(fr[0]))):
					bad.append(k + str(fr[0]))
			for at in Brood.MOVES[mv].at:
				if float(at) > Brood.length(mv):
					bad.append("%s lands late" % mv)
	for n in ["vx_vh_gunner_f0", "vx_vh_gunner_a", "vx_vh_gunner_f2", "vx_vh_gunner_r0", "vx_vh_gunner_r1", "vx_vh_brute_o", "vx_vh_glob", "vx_gfx_vh_spine_m0", "vx_gfx_vh_spine_m4", "vx_gfx_vh_spine_r0", "vx_gfx_vh_spine_h0", "vx_gfx_vh_spine_h4", "vx_an_clod_0", "vx_an_clod_3", "vx_vh_pool_0", "vx_vh_pool_1", "vx_vh_pool_2", "vx_vh_hole",
			"vx_vh_thorn_f0", "vx_vh_pod", "vx_vh_pod_o", "vx_vh_pod_b", "vx_vh_voice", "vx_vh_voice_a", "vx_vh_trader", "vx_vh_trader_a",
			"vx_vh_worker_p0", "vx_vh_worker_p1", "vx_vh_worker_c", "vx_vh_worker_cw0", "vx_vh_worker_cw3", "vx_vh_tender_a", "vx_vh_tender_w3"]:
		if not _model(n):
			bad.append(n)
	ok(bad.is_empty(), "every soldier has its walk, its fall and a frame for each part of every move %s" % str(bad))
	var moves: Array = used.values().reduce(func(a, b): return a + b, [])
	ok(moves.size() == Brood.MOVES.size(), "no move goes unused")

func _site(tier: int, seed_v: int, foe := "husk"):
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": "clear", "illegal": false, "foe": foe, "tier": tier, "seed": seed_v, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	return g.scenes.mode_node

func _kinds(room) -> Dictionary:
	var n := {}
	for e in room.enemies:
		var k: String = room.brood.kind(e)
		n[k] = int(n.get(k, 0)) + 1
	return n

func test_brood_places():
	_start()
	var easy := {}
	var hard := {}
	for sd in [3, 7, 11, 19]:
		easy.merge(_kinds(_site(1, sd)))
		var n := _kinds(_site(4, sd))
		hard.merge(n)
		ok(int(n.get("officer", 0)) == 1, "a hard Vharr site has one officer (%s)" % str(n))
		ok(int(n.get("", 0)) > 0, "husks still swarm round them")
	ok(easy.keys().all(func(k): return k in ["", "gunner"]), "easy sites get gunners at most (%s)" % str(easy.keys()))
	for sd in range(40, 56):
		if Brood.KINDS.keys().all(func(k): return hard.has(k) or k == "sketh"):
			break
		hard.merge(_kinds(_site(4, sd)))
	ok(Brood.KINDS.keys().all(func(k): return hard.has(k) or k == "sketh"), "hard ones bring every kind (%s)" % str(hard.keys()))
	ok(_kinds(_site(4, 3, "bandit")).keys() == [""], "bandits stay bandits")

## An open floor with only one enemy on it, of kind k, l away from you.
func _duel(k: String, l: float):
	var room = _site(3, 7)
	room.enemies.clear()
	room.t = 10.0
	room.solids.clear()
	room.covers.clear()
	var r: Rect2i = room.rooms[room.goal_room]
	for i in range(room.rooms.size()):
		if room.rooms[i].size.x > r.size.x:
			r = room.rooms[i]
	var c: Vector2 = (Vector2(r.position) + Vector2(r.size) * 0.5) * 24.0
	room.player.p = c - Vector2(l * 0.5, 0)
	var e: Dictionary = room.spawn_enemy(c + Vector2(l * 0.5, 0), 0, "heavy" if k == "brute" else "")
	e.brood = ""
	if k != "":
		room.brood._become(e, k)
	e.state = "fight"
	e.face = PI
	e.cool = 0.0
	e.next = 0.0
	return [room, e]

func _life(room) -> float:
	return float(room.player.hp) + float(room.player.shield)

## Runs only the enemy and what it leaves about, you standing still.
func _run(room, e: Dictionary, secs: float, until := Callable()) -> Dictionary:
	var seen := {}
	for i in range(int(secs / STEP)):
		room.t += STEP
		if not e.dead:
			room.step_enemy(e, STEP)
		room.step_bullets(STEP)
		room.feel.step(STEP)
		room.brood.step(STEP)
		seen[room.brood.frame(e)] = true
		if until.is_valid() and until.call():
			break
	return seen

func test_brood_moves():
	_start()
	# the gunner: a burst from range, a reload, a bayonet
	var q: Array = _duel("gunner", 150.0)
	var room = q[0]
	var e: Dictionary = q[1]
	room.player.hp = 1.0e5            # a whole magazine can kill you, and then nobody reloads
	var seen := _run(room, e, 14.0, func(): return float(e.get("load", 0.0)) > 0.0 and float(e.load) < 0.8)
	ok(seen.has("_f0") and seen.has("_a") and seen.has("_f2") and seen.has("_r0") and seen.has("_r1"), "a gunner aims, fires, kicks and grows new spines (%s)" % str(seen.keys()))
	q = _duel("gunner", 24.0)
	seen = _run(q[0], q[1], 0.8)
	ok(seen.has("_b0") and seen.has("_b1"), "and uses the bayonet up close")
	# the brute: a shield in front, open from behind, both its blows
	q = _duel("brute", 30.0)
	room = q[0]
	e = q[1]
	var hp0 := float(e.hp)
	room.hurt_enemy(e, 20.0, room.player.p)
	var front := hp0 - float(e.hp)
	room.hurt_enemy(e, 20.0, e.p + Vector2(60, 0))
	ok(front < (hp0 - front - float(e.hp)) * 0.7, "a brute's shield takes the shots from in front")
	var was: Vector2 = room.player.p
	var life := _life(room)
	seen = _run(room, e, 1.0)
	ok(seen.has("_s1") and room.player.p.distance_to(was) > 15.0, "its bash throws you back")
	room.player.p = e.p + Vector2(-26, 0)
	e.next = 0.0
	seen = _run(room, e, 1.6)
	ok(seen.has("_m0") and seen.has("_m2") and _life(room) < life, "and the maul comes down")
	# the leaper: warns, then covers the ground through the air
	q = _duel("leaper", 130.0)
	room = q[0]
	e = q[1]
	life = _life(room)
	seen = _run(room, e, 1.5, func(): return str(e.get("mv", "")) == "land")
	ok(seen.has("_c") and seen.has("_a") and e.p.distance_to(room.player.p) < 40.0 and _life(room) < life, "a leaper crouches, jumps and lands on you (%s)" % str(seen.keys()))
	q = _duel("leaper", 130.0)
	room = q[0]
	e = q[1]
	life = _life(room)
	_run(room, e, 1.5, func(): return str(e.get("mv", "")) == "leap")
	room.player.p += Vector2(0, 60)
	_run(room, e, 0.6)
	ok(_life(room) == life, "step aside and it misses")
	# the spitter: a ring first, then acid that stays; the sac
	q = _duel("spitter", 150.0)
	room = q[0]
	e = q[1]
	life = _life(room)
	seen = _run(room, e, 3.0, func(): return not room.brood.pools.is_empty())
	ok(seen.has("_c") and seen.has("_a") and not room.brood.pools.is_empty(), "a spitter lobs acid that lies where it lands")
	room.brood.globs.clear()
	room.player.p = room.brood.pools[0].p
	life = _life(room)
	room.brood.step(0.5)
	ok(_life(room) < life, "standing in it burns")
	hp0 = float(e.hp)
	room.hurt_enemy(e, 10.0, e.p - Vector2.from_angle(float(e.face)) * 60.0)
	ok(is_equal_approx(hp0 - float(e.hp), 20.0), "its sac takes double")
	var by: Dictionary = room.spawn_enemy(e.p + Vector2(20, 0), 0, "")
	by.brood = ""
	hp0 = float(by.hp)
	room.hurt_enemy(e, 999.0, e.p + Vector2(60, 0))
	ok(e.dead and float(by.hp) < hp0, "and bursts over whoever is beside it")
	# the officer: calls, unless you break it off
	q = _duel("officer", 150.0)
	room = q[0]
	e = q[1]
	seen = _run(room, e, 5.0, func(): return room.enemies.size() > 1)
	ok(seen.has("_k0") and seen.has("_a") and seen.has("_k1") and room.enemies.size() == 1 + Brood.CALL_N, "an officer opens its wings and husks come up (%d)" % (room.enemies.size() - 1))
	q = _duel("officer", 150.0)
	room = q[0]
	e = q[1]
	_run(room, e, 5.0, func(): return str(e.get("mv", "")) == "call" and float(e.mt) > 0.6)
	e.stagger = 0.5
	_run(room, e, 2.5)
	ok(room.enemies.size() == 1, "knock it about and nobody comes")
	# too many about to call more: it hangs back a while, then comes itself
	q = _duel("officer", 150.0)
	room = q[0]
	e = q[1]
	for i in range(Brood.CROWD):
		room.spawn_enemy(e.p + Vector2(30, 0), 0, "").brood = ""
	_run(room, e, Brood.PATIENCE + 6.0, func(): return e.p.distance_to(room.player.p) < 60.0)
	ok(e.p.distance_to(room.player.p) < 60.0 and int(e.calls) == Brood.CALLS, "an officer with no room to call comes at you itself")
	room.player.p = e.p + Vector2(-34, 0)
	e.next = 0.0
	seen = _run(room, e, 1.0)
	ok(seen.has("_s0") and seen.has("_s") and seen.has("_s2"), "up close it sweeps its glaive")
	g.scenes.exit({})

func test_brood_kin():
	_start()
	# broodlings: a litter, a hop, and a bite that slows you until you roll
	var q: Array = _duel("broodling", 70.0)
	var room = q[0]
	var e: Dictionary = q[1]
	ok(room.enemies.size() == Kin.LITTER and room.enemies.all(func(o): return str(o.brood) == "broodling"), "broodlings come %d at a time" % Kin.LITTER)
	ok(room.body_loot(e) is Array and room.enemies.filter(func(o): return o.get("bare", false)).size() == Kin.LITTER - 1, "and only one of them carries anything")
	var life := _life(room)
	var full: float = room.pace_mult()
	var seen := _run(room, e, 3.0, func(): return _life(room) < life)
	ok(seen.has("_c") and seen.has("_a") and _life(room) < life and room.pace_mult() < full * 0.7, "one gathers itself, hops and bites your legs (%s)" % str(seen.keys()))
	room.player.roll = 0.3
	room.brood.step(STEP)
	ok(is_equal_approx(room.pace_mult(), full), "a roll shakes it off")
	# the thorn: a line first, then the shot; out of sight it starts again
	q = _duel("thorn", 250.0)
	room = q[0]
	e = q[1]
	life = _life(room)
	seen = _run(room, e, 4.0, func(): return _life(room) < life)
	ok(seen.has("_f0") and seen.has("_a") and _life(room) < life, "a thorn kneels, aims and hits you standing still (%s)" % str(seen.keys()))
	_run(room, e, 6.0, func(): return float(e.snipe) > 0.4)
	room.brood.act(e, {}, 50.0, STEP)
	ok(float(e.snipe) == 0.0 and e.has("perch"), "break its view and it finds another place")
	q = _duel("thorn", 30.0)
	seen = _run(q[0], q[1], 0.8)
	ok(seen.has("_b0") and seen.has("_b1"), "it stabs with its gun up close")
	# the carrier
	q = _duel("carrier", 150.0)
	room = q[0]
	e = q[1]
	seen = _run(room, e, 6.0, func(): return room.enemies.size() > 1)
	ok(seen.has("_h0") and room.enemies.size() == 1 + Kin.HATCH_N and not room.shielded(e, room.player.p), "a pod opens and young drop out")
	var ahead: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 80.0
	var side: Vector2 = e.p + Vector2.from_angle(float(e.face) + PI * 0.5) * 80.0
	var hp0 := float(e.hp)
	room.hurt_enemy(e, 10.0, ahead)
	ok(hp0 - float(e.hp) < 6.0 and room.brood.kin.alive_pods(e).size() == 6, "its head is all shell")
	for i in range(60):
		if room.brood.kin.alive_pods(e).size() <= 3:
			break
		room.hurt_enemy(e, 8.0, side)
	ok(room.brood.kin.alive_pods(e).size() == 3 and room.brood.kin.alive_pods(e).all(func(p): return p.at.y < 0.0), "shots from one side burst the pods on that side")
	for p in e.pods:
		p.hp = 0.0
	var n: int = room.enemies.size()
	e.hatch = 0.0
	_run(room, e, 5.0)
	ok(room.enemies.size() == n, "with every pod burst nothing more comes")
	q = _duel("carrier", 40.0)
	life = _life(q[0])
	seen = _run(q[0], q[1], 1.2)
	ok(seen.has("_m0") and seen.has("_m1") and _life(q[0]) < life, "up close it rears and comes down on you")
	g.scenes.exit({})

func test_brood_people():
	_start()
	var room = _site(2, 7)
	var kin = room.brood.kin
	room.brood.step(STEP)
	kin.people.clear()
	room.alarm = false
	for o in room.enemies:
		o.state = "patrol"
		o.p = Vector2(room.rooms[0].position) * 24.0
	room.player.p = Vector2(room.rooms[0].position) * 24.0
	var w: Dictionary = kin.put("worker", room.goal_room)
	ok(not w.is_empty(), "there is room for a worker")
	if w.is_empty():
		return
	var seen := {}
	for i in range(1500):
		kin.step(STEP)
		seen[Kin.person_frame(w)] = true
	ok(seen.has("_cw0") and seen.has("_w0") and str(w.st) == "work", "it hauls its load one way and comes back empty (%s)" % str(seen.keys()))
	room.bullets.append({"p": w.p + Vector2(10, 0), "v": Vector2.ZERO, "player": true, "life": 1.0})
	for i in range(300):
		kin.step(STEP)
		seen[Kin.person_frame(w)] = true
	ok(seen.has("_p0") and kin.people.is_empty(), "a shot and it cowers, runs and is gone")
	room.bullets.clear()
	var d: Dictionary = kin.put("tender", room.goal_room)
	room.enemies[0].p = d.p + Vector2(100, 0)
	room.enemies[0].state = "patrol"
	room.player.p = d.p + Vector2(30, 0)
	for i in range(80):
		kin.step(STEP)
		seen[Kin.person_frame(d)] = true
	ok(seen.has("_a") and str(room.enemies[0].state) == "fight", "a tender cries out, and the nearest soldier hears")
	g.scenes.exit({})

# --------------------------------------------------------------- the animals

const FRAMES := {"burrower": ["_e", "_b0", "_a", "_b1", "_b2"], "rimeclaw": ["_e", "_a", "_s1", "_s2", "_r"], "mirejaw": ["_l", "_e", "_a", "_s1", "_t0", "_t1"],
	"razorwing": ["_e", "_a", "_s1", "_u"]}

func test_beast_table():
	var bad: Array = []
	var homes := {}
	for land in Hunting.HUNTERS:
		homes[Hunting.HUNTERS[land][0]] = true
	for k in Beasts.KINDS:
		if not homes.has(k) or not Wildlife.SPEC.has(k) or not Hunting.GAME.has(k) or not g.loadout.LOOT.has(Hunting.GAME[k][4][0][0]):
			bad.append(k)
		for skin in ["", Hunting.ALPHA_SKIN[k]]:
			for f in ["", "_w0", "_w1", "_w2", "_w3", "_d", "_d2"] + FRAMES[k]:
				if not _model("vx_an_%s%s%s" % [k, skin, f]):
					bad.append(k + skin + f)
	ok(bad.is_empty(), "each has its own country, its own hide and all its frames, alphas too %s" % str(bad))

## A landing in country kind's: [scene, the animal], the rest of the pack gone.
func _wild(kind: String, l: float) -> Array:
	var sites: Array = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and Hunting.HUNTERS.get(Biomes.key_of(q), [""])[0] == kind)
	if sites.is_empty():
		ok(false, "there is country for a %s" % kind)
		return []
	var st: Dictionary = sites[0]
	var m := {"id": "gtest", "type": "hunt", "illegal": false, "foe": "bandit", "tier": 1, "wi": g.sites.planet_of(st), "reward": 1000.0, "seed": 7, "site": str(st.name),
		"site_key": str(st.key), "name": "Hunt", "desc": "", "hunt": {"mode": "cull", "kind": kind, "n": 1, "got": 0}}
	var gr = g.ground
	if not gr.active().is_empty():
		gr.abandon()
	if g.scenes.in_mode():
		g.scenes.exit({})
	gr.st().active = m
	g.sites.enter(str(m.site_key), 0, {})
	var sc = g.sites.scene()
	var a: Dictionary = sc.fauna.hunt.quarry()[0]
	sc.fauna.beasts = [a]
	sc.solids.clear()
	# open ground for it: the first clear stretch
	for i in range(300):
		var p: Vector2 = sc.fauna._spot(100.0)
		if p != Vector2.ZERO and sc.los(p, p + Vector2(l, 0)) and sc.fauna._ok(p + Vector2(l, 0), 12.0) and sc._move(p, Vector2(l * 0.5, 0), 12.0).x > p.x + l * 0.4:
			a.p = p
			break
	sc.player.p = a.p + Vector2(l, 0)
	a.home = a.p
	a.cd = 0.0
	a.face = 0.0
	return [sc, a]

func _hunt(sc, a: Dictionary, secs: float, until := Callable()) -> Dictionary:
	var seen := {}
	for i in range(int(secs / STEP)):
		sc.t += STEP
		sc.fauna.hunt.step(a, STEP)
		seen[sc.fauna.frame(a).trim_prefix(a.nm)] = true
		if until.is_valid() and until.call():
			break
	return seen

func test_beast_moves():
	_start()
	var q := _wild("burrower", 60.0)
	if not q.is_empty():
		var sc = q[0]
		var a: Dictionary = q[1]
		var h = sc.fauna.hunt
		h._rouse(a)
		a.cd = 0.0
		var life := _life(sc)
		var seen := _hunt(sc, a, 4.0, func(): return a.st == "wind")
		ok(a.st == "wind" and h.on_line(a.p - Vector2(30, 0), a.p + Vector2(30, 0)).is_empty(), "a burrower comes under the ground, out of reach")
		seen.merge(_hunt(sc, a, 8.0, func(): return a.st == "hunt"))
		ok(seen.has("_e") and seen.has("_b0") and seen.has("_b1") and seen.has("_b2") and _life(sc) < life, "the ground heaves, it breaks out, bites and dives (%s)" % str(seen.keys()))
		a.cd = 0.0
		a.p = sc.player.p
		_hunt(sc, a, 1.0, func(): return a.st == "wind")
		sc.player.p += Vector2(0, 70)
		life = _life(sc)
		_hunt(sc, a, 1.4, func(): return a.st == "up")
		ok(a.st == "up" and _life(sc) == life and not h.on_line(a.p - Vector2(30, 0), a.p + Vector2(30, 0)).is_empty(), "keep moving and it comes up open to fire")
	q = _wild("rimeclaw", 90.0)
	if not q.is_empty():
		var sc = q[0]
		var a: Dictionary = q[1]
		var life := _life(sc)
		sc.fauna.hunt._rouse(a)
		var seen := _hunt(sc, a, 14.0, func(): return int(a.get("blow", 0)) > 3)
		ok(["_r", "_e", "_a", "_s1", "_s2"].all(func(f): return seen.has(f)) and _life(sc) < life, "a rimeclaw roars, rears, rakes and slams (%s)" % str(seen.keys()))
	q = _wild("mirejaw", 150.0)
	if not q.is_empty():
		var sc = q[0]
		var a: Dictionary = q[1]
		var seen := _hunt(sc, a, 1.0)
		ok(seen.keys() == ["_l"] and a.st == "calm", "a mirejaw lies like a log")
		sc.player.p = a.p + Vector2(60, 0)
		var life := _life(sc)
		seen = _hunt(sc, a, 2.0, func(): return a.st == "hunt")
		ok(seen.has("_e") and seen.has("_a") and seen.has("_s1") and _life(sc) < life, "until you are close enough (%s)" % str(seen.keys()))
		sc.player.p = a.p - Vector2.from_angle(a.face) * 36.0
		a.cd = 0.0
		life = _life(sc)
		seen = _hunt(sc, a, 0.7)
		ok(seen.has("_t0") and seen.has("_t1") and _life(sc) < life, "its tail finds you behind it")
	q = _wild("razorwing", 100.0)
	if not q.is_empty():
		var sc = q[0]
		var a: Dictionary = q[1]
		var h = sc.fauna.hunt
		h._rouse(a)
		_hunt(sc, a, 6.0, func(): return a.st == "wind")
		ok(a.st == "wind" and h.on_line(a.p - Vector2(30, 0), a.p + Vector2(30, 0)).is_empty(), "a razorwing circles out of reach")
		_hunt(sc, a, 1.0, func(): return a.st == "dive")
		ok(not h.on_line(a.p - Vector2(30, 0), a.p + Vector2(30, 0)).is_empty(), "and can be shot as it dives")
		sc.player.p += Vector2(0, 80)
		var life := _life(sc)
		_hunt(sc, a, 1.0, func(): return a.st == "down")
		ok(a.st == "down" and _life(sc) == life, "a miss leaves it on the ground")
	if g.scenes.in_mode():
		g.scenes.exit({})

## On harder planet jobs they come for you and for the people holding the site.
func test_beasts_at_work():
	_start()
	var came := {"hard": 0, "easy": 0}
	var tried := {"hard": 0, "easy": 0}
	var both = null
	for i in range(700):
		var o: Dictionary = g.ground.surface_offer()
		if not str(o.get("type", "")) in ["salvage", "rescue"]:
			continue
		var how := "easy" if tried.easy < 3 else "hard"
		if tried[how] >= (3 if how == "easy" else 12):
			break
		tried[how] += 1
		var gr = g.ground
		if not gr.active().is_empty():
			gr.abandon()
		if g.scenes.in_mode():
			g.scenes.exit({})
		var m: Dictionary = o.duplicate(true)
		m.tier = 1 if how == "easy" else 4
		gr.st().active = m
		g.sites.enter(str(m.site_key), 0, {})
		var sc = g.sites.scene()
		var wild: Array = sc.fauna.beasts.filter(func(a): return a.has("hp") and a.temper == "hunter")
		if not wild.is_empty():
			came[how] += 1
			if came[how] == 1:
				_hunted_music(sc, wild[0])
			if how == "hard" and not sc.enemies.is_empty():
				both = [sc, wild[0]]
				if tried.hard >= 6:
					break
	ok(came.easy == 0 and came.hard > 0, "animals come hunting on harder planet jobs, never on Easy ones (%s of %s)" % [str(came), str(tried)])
	if both == null:
		ok(false, "no hard job had both animals and enemies")
		return
	var sc = both[0]
	var a: Dictionary = both[1]
	var e: Dictionary = sc.enemies.filter(func(q): return not q.dead and not q.role in ["drone", "turret"])[0]
	sc.player.p = sc.ramp_p
	e.p = a.p + Vector2(60, 0)
	var tg: Dictionary = sc.fauna.hunt.prey(a, false)
	ok(tg.has("foe") and not tg.p.is_equal_approx(sc.player.p), "a hunter goes for the nearest, friend or foe of yours")
	var hp0 := float(e.hp)
	sc.fauna.hunt.maul(a, e.p, 30.0, 1.0)
	ok(float(e.hp) < hp0, "and hurts them")
	sc.fauna.hunt._rouse(a)
	a.deep = false
	a.z = 0.0
	hp0 = a.hp
	sc.fauna.hunt.grazed({"p": a.p - Vector2(20, 0), "v": Vector2(600, 0), "dmg": 5.0}, a.p + Vector2(20, 0))
	ok(a.hp < hp0 and int(a.hits) == 0, "their rounds hurt it and don't spoil your hide")
	g.scenes.exit({})

## The ground's music, and the hunt's once something is after you (core/score.gd).
func _hunted_music(sc, a: Dictionary):
	var sr = g.audio.score
	var k: String = sr.place_theme()
	ok(k.begins_with("land_") or k in sr.MISSIONS, "the ground or the job has music (%s)" % k)
	var old: Array = [a.p, a.st, sc.enemies]
	sc.enemies = []
	ok(sr.stalked(sc) == 0.0 or a.st != "calm", "a calm animal doesn't stir it")
	a.p = sc.player.p + Vector2(100, 0)
	a.st = "hunt"
	var r: Dictionary = sr.read()
	ok(str(r.foe) == "game" and float(r.heat) >= 2.0, "one that hunts you does (%s)" % str(r))
	a.p = old[0]
	a.st = old[1]
	sc.enemies = old[2]

# -------------------------------------------------------- herds left alone

## A wild landing with no job, in this kind of country.
func _wilds(land: String, plan := ""):
	if g.scenes.in_mode():
		g.scenes.exit({})
	if not g.ground.active().is_empty():
		g.ground.abandon()
	g.bhunts.auto = false
	var s: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and not q.get("story", false) and Biomes.key_of(q) == land and (plan == "" or str(q.get("plan", "")) == plan))[0]
	g.S.current = g.sites.planet_of(s)
	g.sites.enter(str(s.key), 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	sc.fauna.beasts = sc.fauna.beasts.filter(func(a): return a.get("temper", "") != "hunter")
	return sc

## The biggest herd of a kind there, and you far off.
func _herd_of(sc, kind: String) -> Array:
	var best: Array = []
	for a in sc.fauna.beasts:
		if a.kind == kind:
			var h: Array = sc.fauna.life.herd(a)
			if h.size() > best.size():
				best = h
	return best

func _live(sc, h: Array, secs: float):
	var f = sc.fauna
	for i in range(int(secs * 30.0)):
		f.threats = [[sc.player.p, 0.0]]
		f.life.tick(1.0 / 30.0)
		for a in f.beasts.duplicate():
			if h.any(func(b): return is_same(a, b)) or a.get("temper", "") == "hunter":
				if not f.hunt.step(a, 1.0 / 30.0) and not f.life.step(a, 1.0 / 30.0):
					f._step(a, 1.0 / 30.0)

## The small peaceful animals (planets/quiet_life.gd).
func test_quiet():
	var bad: Array = []
	for k in Biomes.LANDS:
		if not Quiet.LAND.has(k):
			bad.append(k)
	var kinds := {"raccoon": true}
	for k in Quiet.LAND:
		for row in Quiet.LAND[k]:
			kinds[row[0]] = true
	for k in kinds:
		if not Wildlife.SPEC.has(k) or not Hunting.GAME.has(k):
			bad.append(k)
		for f in ["_w0", "_w1", "_w2", "_w3", "_d", str(Quiet.HEAD.get(k, "_e"))] + ([] if k in Hunting.ON_BACK else ["_d2"]) + (["_z"] if Quiet.WAY.get(k, "") == "curl" else []) + (["_swim"] if Quiet.WAY.get(k, "") == "swim" else []):
			if not _model("vx_an_" + k + f):
				bad.append(k + f)
	for k in ["bird", "bird_v2", "bird_v3", "cat", "cat_v2", "dog", "dog_v2", "rat", "duck_v2", "duckling", "goat", "pig"]:
		if not _model("vx_an_%s_d" % k) or not _model("vx_an_%s_d2" % k):
			bad.append(k)
	ok(bad.is_empty(), "every country has its small animals, and each has all its poses %s" % str(bad))

## Every one of these, for secs, with you at p.
func _pass(sc, h: Array, secs: float, p: Vector2):
	var f = sc.fauna
	sc.player.p = p
	for i in range(int(secs * 20.0)):
		sc.t += 0.05
		f.threats = [[p, 0.0]]
		f.life.tick(0.05)
		for a in h:
			if not f.hunt.step(a, 0.05) and not f.quiet.step(a, 0.05) and not f.life.step(a, 0.05):
				f._step(a, 0.05)

func test_quiet_ways():
	_start()
	var sc = _wilds("meadow", "falls")
	var f = sc.fauna
	var far := Vector2(-3000, -3000)
	var of := func(k: String) -> Array: return f.beasts.filter(func(a): return a.kind == k)
	for k in ["hedgehog", "squirrel", "otter", "duck", "bird"]:
		ok(not of.call(k).is_empty() and of.call(k).all(func(a): return a.has("hp")), "the meadow has %ss, and they can be hurt" % k)
	var hog: Dictionary = of.call("hedgehog")[0]
	_pass(sc, [hog], 0.2, hog.p + Vector2(20, 0))
	ok(f.frame(hog) == "vx_an_hedgehog_z", "come close and a hedgehog rolls up")
	_pass(sc, [hog], 3.0, far)
	ok(f.frame(hog) != "vx_an_hedgehog_z", "leave it alone and it goes on")
	var sq: Dictionary = of.call("squirrel")[0]
	var tree: Array = f.quiet.trees.filter(func(q): return range(3, 9).all(func(k): return f._ok(q[0] + Vector2(0, float(q[1]) + k * 7.0), 5.0)))[0]
	sq.p = tree[0] + Vector2(0, float(tree[1]) + 40.0)
	_pass(sc, [sq], 5.0, sq.p + Vector2(0, 50))
	ok(sq.get("hid", false) or sq.has("up"), "a squirrel runs up a tree")
	_pass(sc, [sq], 40.0, far)
	ok(not sq.get("hid", false) or sq.has("up"), "and comes down again")
	var water: Array = of.call("otter") + of.call("duck")
	_pass(sc, water, 30.0, water[0].p + Vector2(50, 0))
	ok(water.all(func(a): return f.quiet.wet.has(Gen.tile_of(a.p)) and f.frame(a).ends_with("_swim")), "otters and ducks stay on the water")
	# shot in the air: aim where it is drawn
	var bird: Dictionary = of.call("bird")[0]
	bird.z = 90.0
	bird.fly = 5.0
	var at: Vector2 = bird.p - Vector2(0, (90.0 - sc.GUN_H) * sc.vox.view_tan)
	ok(is_same(f.hunt.on_line(at - Vector2(60, 0), at + Vector2(60, 0)), bird), "a bird on the wing is hit where you see it")
	for a in [bird, water[0], hog]:
		var n: int = sc.drops.size()
		f.hunt.hurt(a, 999.0, a.p + Vector2(50, 0))
		ok(sc.drops.size() == n + 1 and _model(sc.drops[-1].an.nm) and not f.beasts.any(func(b): return is_same(a, b)), "a dead %s lies there" % a.kind)
		ok(f._ok(sc.drops[-1].p, 4.0), "where you can reach it")
	sc = _wilds("snowfield")
	f = sc.fauna
	var ib: Array = f.beasts.filter(func(a): return a.kind == "ibex")
	ok(ib.size() > 3 and not f.quiet.rocks.is_empty(), "ibex live in the snow (%d, %d boulders)" % [ib.size(), f.quiet.rocks.size()])
	if not f.quiet.rocks.is_empty():
		var o: Dictionary = f.quiet.rocks[0]
		o.by = ib[0]
		ib[0].p = o.foot
		ib[0].merge({"climb_to": o, "climb_t": 9.0}, true)
		_pass(sc, [ib[0]], 1.0, far)
		ok(absf(float(ib[0].z) - float(o.z)) < 0.1, "one gets up on a boulder")
		_pass(sc, [ib[0]], 45.0, far)
		ok(ib[0].p != o.p or not ib[0].has("up") or float(ib[0].up.way) == 0.0, "and down again")
	sc = _wilds("marsh")                       # this one has no open water
	f = sc.fauna
	var tall: Array = f.beasts.filter(func(a): return a.kind == "heron")
	ok(not tall.is_empty() and f.beasts.any(func(a): return a.kind == "capybara"), "herons and capybaras live in a marsh")
	_pass(sc, [tall[0]], 0.1, tall[0].p + Vector2(30, 0))
	ok(float(tall[0].fly) > 0.0 and _model("vx_an_fly_heron_w0"), "a startled heron flies off")
	_pass(sc, [tall[0]], 16.0, far)
	ok(float(tall[0].fly) <= 0.0 and f._ok(tall[0].p, 2.0), "and comes down on open ground")
	sc = _wilds("savanna")
	ok(sc.fauna.beasts.any(func(a): return a.kind == "meerkat") and sc.fauna.homes.LIVES.meerkat == "burrow", "meerkats live by a burrow")
	g.scenes.exit({})

## The animals people keep can be killed where weapons are free.
func test_kept():
	_start()
	g.S.current = int(g.sites.planet_of(g.sites.site("outpost_coffer")))
	g.sites.enter("outpost_coffer", 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	var pets = sc.pets
	if sc.nofire:
		ok(pets.list.all(func(a): return not a.has("hp")), "nothing to hurt in a no-fire zone")
		sc.fauna.hunt = Hunting.new(sc.fauna, false)
	pets.step(0.02)
	ok(pets.list.any(func(a): return a.kind == "goat" and a.places.any(func(q): return float(q.get("z", 0.0)) > 0.0)), "goats have something to climb on")
	ok(pets.list.size() > 3 and pets.list.all(func(a): return a.has("hp")), "kept animals can be hurt (%s)" % str(pets.list.map(func(a): return a.kind)))
	for a in pets.list.duplicate():
		if not pets.list.any(func(b): return is_same(a, b)):
			continue
		a.in = true
		var n: int = pets.list.size()
		sc.fauna.hunt.hurt(a, 1.0, a.p + Vector2(30, 0))
		ok(a.owner == null and float(a.flee) > 0.0, "a hurt %s runs" % a.kind)
		pets.step(0.05)
		sc.fauna.hunt.hurt(a, 9999.0, a.p + Vector2(30, 0))
		ok(pets.list.size() == n - 1 and _model(str(sc.drops[-1].an.nm).get_slice("@", 0)), "and can be killed")
	g.scenes.exit({})
	g.S.current = int(g.sites.planet_of(g.sites.site("city_terra")))
	g.sites.enter("city_terra", 0, {"district": "port"})
	sc = g.sites.scene()
	var f = sc.fauna
	ok(["raccoon", "squirrel"].all(func(k): return f.beasts.any(func(a): return a.kind == k)), "a city has raccoons and squirrels (%d on the water)" % f.beasts.filter(func(a): return a.kind == "duck").size())
	sc.pfly = null
	sc.nofire = false
	f.step(0.02)
	ok(f.hunt != null and f.beasts.all(func(a): return a.has("hp")), "and none is safe once weapons are free")
	for i in range(40):
		f.step(0.05)
	g.scenes.exit({})

func test_herds():
	_start()
	var sc = _wilds("meadow", "falls")          # it has a stream
	var f = sc.fauna
	var h := _herd_of(sc, "antler")
	ok(f.life != null and h.size() > 2, "a herd lives in the meadow (%d)" % h.size())
	var bank: Vector2 = f.life.banks[0][0]
	for a in h:
		a.p = bank + Vector2(20, 0)
		a.home = a.p
	sc.player.p = h[0].p + Vector2(700, 0)
	var did := {}
	for i in range(40):
		h[0].at_t = 0.0
		_live(sc, h, 2.0)
		did[str(h[0].act)] = true
	ok(f.life.banks.size() > 0 and did.has("drink"), "it goes down to the stream to drink (%d places)" % f.life.banks.size())
	ok(did.has("feed") and h.filter(func(a): return f.life.on_guard(a)).size() == 1, "it feeds, and one keeps watch (%s)" % str(did.keys()))
	h[0].act = ""
	sc.player.p = h[0].p + Vector2(90, 0)
	f.life.still = 0.0
	var from: Vector2 = sc.player.p
	_live(sc, h, 0.1)
	ok(h.all(func(a): return a.act == "cover" or a.run > 0.0), "walk up to one and all of them run")
	_live(sc, h, 2.5)
	ok(h.all(func(a): return a.p.distance_to(from) > 95.0), "well away from you")
	# standing still
	f.life.still = 9.0
	var came := false
	for i in range(30):
		for a in h:
			a.run = 0.0
			a.act = ""
		sc.player.p = h[0].p + Vector2(200, 0)
		f.life.still = 9.0
		f.life.was = sc.player.p
		h[0].at_t = 0.0
		f.life._choose(h[0])
		if h[0].act == "look":
			came = h[0].at.distance_to(sc.player.p) < 150.0
			break
	ok(came, "stand still, and they come for a look")
	var key: String = str(sc.site.key)
	var n: int = f.beasts.filter(func(a): return a.kind == "antler").size()
	f.hunt._die(h[0], sc.player.p)
	f.hunt._die(h[1], sc.player.p)
	g.scenes.exit({})
	g.sites.enter(key, 0, {})
	sc = g.sites.scene()
	var left: int = sc.fauna.beasts.filter(func(a): return a.kind == "antler").size()
	ok(left == n - 2, "a hunted herd is smaller when you come back (%d of %d)" % [left, n])
	g.scenes.exit({})
	g.S.play_time = float(g.S.get("play_time", 0.0)) + 1300.0
	g.sites.enter(key, 0, {})
	left = g.sites.scene().fauna.beasts.filter(func(a): return a.kind == "antler").size()
	ok(left >= n, "and whole again in time (%d)" % left)
	g.scenes.exit({})

func test_herd_hunters():
	_start()
	var sc = _wilds("woodland")
	var f = sc.fauna
	var h := _herd_of(sc, "antler")
	sc.player.p = h[0].p + Vector2(900, 0)
	f._add("stalker", "", h[0].p + Vector2(200, 0), 10.0)
	var a: Dictionary = f.beasts[-1]
	f.hunt.arm(a)
	a.at_t = 0.0
	_live(sc, h, 0.2)
	ok(str(a.act) == "chase" and a.has("prey"), "a stalker goes after the herd by itself")
	var q: Dictionary = a.prey
	var bodies: int = sc.drops.size()
	f.life._fell(a, q)
	ok(sc.drops.size() == bodies + 1 and not f.beasts.any(func(b): return is_same(b, q)), "what it brings down lies there")
	ok(str(a.act) == "eat" and HerdLife.missing(sc, "antler") == 0, "it eats, and the kill isn't yours")
	f._add("bird", "", a.p + Vector2(300, 0), 5.0)
	var b: Dictionary = f.beasts[-1]
	for i in range(40):
		f.life._birds()
	ok(b.has("perch") and b.perch.distance_to(q.p) < 60.0, "and birds come down to it")
	for i in range(200):
		f._step(b, 1.0 / 30.0)
	ok(b.p.distance_to(q.p) < 60.0 and b.fly <= 0.0, "right beside it (%d)" % int(b.p.distance_to(q.p)))
	f._add("woolback", "", h[0].p, 30.0)
	f._add("woolback", "", h[0].p, 30.0)
	for w in f.beasts.slice(-2):
		f.hunt.arm(w)
	var w1: Dictionary = f.beasts[-2]
	var w2: Dictionary = f.beasts[-1]
	w2.den = w1.den
	w2.p = w1.p + Vector2(40, 0)
	f.hunt.hurt(w1, 5.0, sc.player.p)
	ok(w1.st == "hunt" and w2.st == "hunt", "hurt one woolback and its herd turns on you")
	g.scenes.exit({})

# --------------------------------------------------------------------- dens

## On a contract's site with a den of `kind` in it, whatever the odds.
func _lair(ty: String, tier: int, seed_v: int, patch := {}):
	var gr = g.ground
	if g.scenes.in_mode():
		g.scenes.exit({})
	if not gr.active().is_empty():
		gr.abandon()
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": ty, "foe": "bandit", "tier": tier, "seed": seed_v, "wi": int(g.S.current)}, true)
	for k in ["mtwist", "named", "run"]:
		m.erase(k)
	m.merge(patch, true)
	gr.st().active = m
	gr.ensure_mode()
	g.scenes.enter("derelict", {"mission": m})
	return g.scenes.mode_node

func _hunters(sc) -> Array:
	return [] if sc.fauna == null else sc.fauna.beasts.filter(func(a): return a.get("temper", "") == "hunter")

func test_dens():
	_start()
	for n in ["vx_dn_nest", "vx_dn_bones_0", "vx_dn_bones_1", "vx_dn_bones_2"]:
		ok(_model(n), "%s is there" % n)
	var got := {"easy": 0, "hard": 0}
	var bad: Array = []
	for ty in ["clear", "bounty", "hostage", "rescue"]:
		for i in range(3):
			for how in ["easy", "hard"]:
				var sc = _lair(ty, 1 if how == "easy" else 4, 100 + i * 7)
				var n := _hunters(sc).size()
				got[how] += 1 if n > 0 else 0
				for a in sc.fauna.beasts:
					if not sc.floor_at(a.p) or sc.blocked(a.p, 3.0):
						bad.append("%s %d: a %s in a wall" % [ty, i, a.kind])
				if n > 0:
					if sc.fauna.den.p.distance_to(sc.exit_p) < 150.0:
						bad.append("%s %d: a den at the door" % [ty, i])
					if sc.foot_path(sc.exit_p, sc.fauna.den.p).size() < 3:
						bad.append("%s %d: no way to the den" % [ty, i])
					if sc.enemies.any(func(e): return int(e.room) == int(sc.fauna.den.room)):
						bad.append("%s %d: guards living in the den" % [ty, i])
					if (sc.hostages as Array).any(func(h): return sc.in_room(h.p, int(sc.fauna.den.room))):
						bad.append("%s %d: hostages in the den" % [ty, i])
	ok(bad.is_empty(), "dens are placed where they should be %s" % str(bad))
	ok(got.easy == 0 and got.hard > 2, "hunters den in harder derelicts and caves, not Easy ones %s" % str(got))
	for patch in [{"tutorial": true}, {"run": "ivy", "run_step": 0}]:
		var sc = _lair("clear", 1, 5, patch)
		ok(sc.fauna == null, "no animals in %s" % str(patch.keys()))
	ok(_lair("vault", 4, 5, {"foe": "guard", "illegal": true}).fauna == null, "none in a corporate facility")
	g.scenes.exit({})

## Is there a way from a to b for someone on foot, 4 px at a time?
func _walkable(sc, a: Vector2, b: Vector2) -> bool:
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var p := a + Vector2(c) * 4.0
		if p.distance_to(b) < 24.0:
			return true
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not seen.has(c + d) and not sc.blocked(a + Vector2(c + d) * 4.0, 7.0):
				seen[c + d] = true
				todo.append(c + d)
	return false

func test_den_hunt():
	_start()
	var none: Array = []
	for i in range(8):
		if _hunters(_lair("bounty", 3, 4246 + i, {"wild": 2, "wild_kind": "stalker"})).size() != 2:
			none.append(4246 + i)
	ok(none.is_empty(), "asked for, they are always there %s" % str(none))
	# caves whose way out was once closed by a row of lockers
	var shut: Array = []
	for sd in [10, 24, 36, 2009, 4243]:
		var c = _lair("bounty", 3, sd, {"wild": -1})
		for i in range(c.rooms.size()):
			if not _walkable(c, c.player.p, c.clear_spot(c.room_centre(i))):
				shut.append([sd, i])
	ok(shut.is_empty(), "every room of a cave can be walked to %s" % str(shut))
	# it runs once when nearly dead, not over and over out of reach
	var wary = _lair("bounty", 3, 4242, {"wild": 1, "wild_kind": "burrower"})
	var b: Dictionary = _hunters(wary)[0]
	for e in wary.enemies:
		e.dead = true
	wary.player.p = b.p + Vector2(40, 0)
	wary.fauna.hunt._rouse(b)
	b.hp = b.max * 0.1
	var ran := 0
	var was := ""
	for q in range(2400):
		wary.player.hp = 99999.0
		wary.fauna.hunt.step(b, STEP)
		ran += 1 if b.st == "flee" and was != "flee" else 0
		was = b.st
	ok(ran == 1, "a hurt burrower runs once and comes back to finish it (%d)" % ran)
	for row in [["bounty", "burrower"], ["bounty", "ravager"], ["bounty", "stalker"], ["clear", "rimeclaw"], ["clear", "stalker"]]:
		var sc = _lair(row[0], 3, 4242, {"wild": 2, "wild_kind": row[1]})
		var pack := _hunters(sc)
		ok(pack.size() == 2 and pack[0].kind == row[1], "two %ss in the %s site" % [row[1], row[0]])
		if pack.size() < 2:
			continue
		for e in sc.enemies:
			e.dead = true
		var a: Dictionary = pack[0]
		sc.fauna.beasts = [a, pack[1]]
		# from round a corner, out of sight, it finds its way to you
		sc.player.p = sc.exit_p
		for q in sc.foot_path(a.p, sc.exit_p):
			if not sc.los(a.p, q) and a.p.distance_to(q) > 130.0 and not sc.blocked(q, 12.0):
				sc.player.p = q
				break
		ok(not sc.los(a.p, sc.player.p) and a.p.distance_to(sc.player.p) < 600.0, "you are out of its sight (%d away)" % int(a.p.distance_to(sc.player.p)))
		sc.player.hp = 99999.0
		sc.fauna.hunt._rouse(a)
		var close := INF
		for q in range(2400):
			sc.fauna.hunt.step(a, STEP)
			close = minf(close, a.p.distance_to(sc.player.p))
			if sc.player.hp < 99999.0:
				break
		ok(sc.player.hp < 99999.0, "a %s tracks you down through the corridors and bites (came to %d)" % [row[1], int(close)])
		a.deep = false
		a.z = 0.0
		sc.fauna.hunt.shot({"p": a.p - Vector2(20, 0), "v": Vector2(900, 0), "dmg": a.hp + 1.0, "life": 1.0, "from": sc.player.p}, a.p + Vector2(20, 0))
		ok(_hunters(sc).size() == 1 and int(sc.mission.get("den_dead", 0)) == 1, "it dies to a shot, and the site remembers")
		var body: Array = sc.drops.filter(func(d): return d.has("an"))
		ok(body.size() == 1 and not (body[0].items as Array).is_empty(), "and leaves a body to skin")
		if not body.is_empty():
			sc.player.p = body[0].p
			sc.update_near()
			ok("Skin" in str(sc.prompt) or sc.near == null or not sc.near.has("d"), "the prompt says so")
		sc = _lair(row[0], 3, 4242, {"wild": 2, "wild_kind": row[1], "den_dead": 1})
		ok(_hunters(sc).size() == 1, "one fewer when you come back")
	g.scenes.exit({})

func test_story_beasts():
	_start()
	var n := 0
	for k in g.story.keys():
		for sd in g.story.steps(k):
			if int(sd.get("wild", 0)) <= 0:
				continue
			n += 1
			if str(sd.kind) == "aboard":
				var short: Array = []
				for i in range(12):              # the site's seed is the job's id x 97
					var sc = _lair(str(sd.job), int(sd.tier) + 1, 97 * (i + 1), {"foe": str(sd.held), "wild": int(sd.wild), "wild_kind": str(sd.wild_kind), "story_job": 7})
					if _hunters(sc).size() != int(sd.wild) or sc.enemies.is_empty():
						short.append(i + 1)
				ok(short.is_empty(), "%s: hunters and people, whatever the layout %s" % [str(sd.name), str(short)])
			else:
				var s: Dictionary = g.sites.site(str(sd.site))
				var h: Array = Hunting.HUNTERS.get(Biomes.key_of(s), ["", ""])
				ok(h[0] != "", "%s has a hunter in its country (%s)" % [str(sd.name), h[0]])
	ok(n >= 3, "animals turn up in %d story steps" % n)
	g.scenes.exit({})

## What stays behind in the grass: whoever passed, a shot, a blast, a giant's foot.
func test_trodden():
	_start()
	var sc = _wilds("savanna")
	var fl = sc.flora
	sc.npcs = []
	sc.enemies = []
	sc.allies = []
	sc.fauna.beasts = []
	sc.pets = null
	var e: Array = []
	for c in fl.by:
		for q in fl.by[c]:
			if q[5] > 0.7 and e.is_empty():
				e = q
	var p: Vector2 = e[1]
	sc.view_rect = Rect2(p - Vector2(300, 200), Vector2(600, 400))
	sc.player.p = p + Vector2(0, 500)
	fl._feet()
	ok(not fl._parts(e, 0.05), "grass nobody touches costs nothing")
	var flat := func(age := 0.0): return fl.laid.lie(sc.t + age, e[8]).length()
	var pass_by := func(speed: float, roll: float):
		sc.t += 60.0
		var who := {"roll": roll}
		for i in range(21):
			fl.tread(who, p + Vector2(-100 + i * 10, 0))
			sc.t += 10.0 / speed
		return flat.call()
	var walked: float = pass_by.call(100.0, 0.0)
	var ran: float = pass_by.call(200.0, 0.0)
	var slid: float = pass_by.call(200.0, 0.3)
	ok(walked > 0.1 and ran > walked + 0.1 and slid > ran, "a faint trail walking, a clearer one running, clearest sliding (%.2f, %.2f, %.2f)" % [walked, ran, slid])
	for i in range(30):
		fl._parts(e, 0.05, true)
	ok(e[7] > 0.6 and flat.call(2.0) > 0.6, "it lies there with nobody on it")
	ok(flat.call(8.0) < slid and flat.call(20.0) == 0.0, "and slowly stands up again")
	sc.t += 60.0
	sc.bullets = [{"p": p + Vector2(80, 0), "o": p - Vector2(80, 0), "v": Vector2.ZERO, "life": 1.0}]
	fl.shots()
	ok(flat.call() > 0.2, "a shot clips it (%.2f)" % flat.call())
	sc.bullets = []
	sc.t += 60.0
	sc.wild_blast(p + Vector2(30, 0), 90.0, 0.0)
	ok(flat.call() > 0.7 and fl.laid.lie(sc.t, e[8]).x < 0.0, "a blast lays it flat, away from it")
	ok(fl.laid.waves(sc.t + 0.3).size() == 1 and fl.laid.waves(sc.t + 2.0).is_empty(), "with one wave of wind")
	sc.t += 60.0
	var n := 0
	for c in fl.by:
		n += fl.by[c].size()
	fl.trample(p, 60.0)
	var left := 0
	for c in fl.by:
		left += fl.by[c].filter(func(q): return q[5] > 0.0 and (q[1] as Vector2).distance_to(p) < 60.0).size()
	ok(flat.call() > 0.7 and left > 0, "a giant's foot too, and it is still there to stand up")
	g.scenes.exit({})

## The land itself: tracks, grass that parts, dens and the hours animals keep.
func test_living_land():
	_start()
	const Daylight := preload("res://src/planets/daylight.gd")
	var at := func(h: float): g.S.play_time = fposmod(h - g.routines.FIRST, 24.0) * g.routines.HOUR + 24.0 * g.routines.HOUR
	at.call(12.0)
	var sc = _wilds("meadow")
	var f = sc.fauna
	var hm = f.homes
	ok(sc.hours != null and sc.hours.sun == 1.0, "wild country has the hour's light")
	ok(hm.list.any(func(o): return o.kind == "burrow") and hm.list.all(func(o): return _model(o.nm)), "small animals have a burrow (%d homes)" % hm.list.size())
	var foxes: Array = f.beasts.filter(func(a): return a.kind == "fox")
	ok(foxes.size() == 2 and foxes.all(func(a): return a.get("hid", false)), "the foxes are in their den at noon")
	# a scare
	var h: Dictionary = f.beasts.filter(func(a): return a.kind == "hopper" and a.has("hole"))[0]
	h.merge({"hid": false, "deep": false, "act": "", "p": h.hole.mouth + Vector2(0, 45), "turn": 1.0, "no_dive": 0.0}, true)
	sc.player.p = h.p + Vector2(0, 60)
	h.run = 1.5
	for i in range(90):
		hm.step(h, 1.0 / 30.0)
	ok(h.get("hid", false) and Beasts.safe(h), "a scared hopper dives into its burrow, out of reach")
	h.hid_t = 0.0
	hm.step(h, 0.1)
	ok(h.hid, "and stays there while you stand over it")
	sc.player.p = h.p + Vector2(0, 700)
	h.hid_t = 0.0
	hm.step(h, 0.1)
	ok(not h.hid and h.peek > 0.0, "then looks out")
	# tracks
	var tk = sc.tracks
	var from := Vector2.ZERO
	for i in range(3000):
		var p: Vector2 = f._spot(100.0)
		if range(12).all(func(k): return not tk.ground(p + Vector2(k * 10.0, 0)).is_empty()):
			from = p
			break
	tk.mine = {}
	var n: int = tk.made
	for i in range(41):
		sc.player.p = from + Vector2(i * 2.5, 0)
		tk.tick = 0.0
		tk.step(0.1)
	ok(tk.made - n == 8, "you leave a print every step (%d)" % (tk.made - n))
	for i in range(tk.MOST * 2):
		tk.press(from, 0.0, "person", 1.0)
	ok(tk.next >= tk.TRAILS and tk.next < tk.MOST and tk.trails > 20, "old ones make room, and the animals' paths stay (%d)" % tk.trails)
	var slope: int = range(sc.Gen.W * sc.Gen.H).filter(func(i): return sc.map.ramp[i] != 0)[0]
	ok(tk.ground(Vector2(slope % sc.Gen.W + 0.5, floorf(float(slope) / sc.Gen.W) + 0.5) * sc.Gen.T).is_empty(), "none on a ramp")
	# grass
	var e: Array = []
	for c in sc.flora.by:
		for q in sc.flora.by[c]:
			if q[5] > 0.7:
				e = q
	sc.player.p = e[1] - Vector2(8, 0)
	sc.view_rect = Rect2(sc.player.p - Vector2(300, 200), Vector2(600, 400))
	for i in range(10):
		sc.flora._feet()
		sc.flora._parts(e, 0.05)
	ok(e[6] > 0.3 and e[7] > 0.3, "grass leans away from you (%.2f, %.2f)" % [e[6], e[7]])
	sc.player.p += Vector2(-400, 0)
	for a in f.beasts:
		a.p = sc.player.p
	for i in range(100):
		sc.flora._feet()
		sc.flora._parts(e, 0.05)
	ok(absf(e[6]) < 0.05 and e[7] < 0.05, "and stands up again")
	# the evening
	g.scenes.exit({})
	at.call(19.7)
	sc = _wilds("meadow")
	ok(sc.fauna.beasts.filter(func(a): return a.kind == "fox" and not a.get("hid", false)).size() == 2, "at dusk they are out")
	ok(sc.hours.sun < 0.9 and sc.hours.low > 0.3 and sc.fauna.homes.bats.size() > 5 and sc.fauna.homes.low > 0.3, "in warm light, with bats up")
	g.scenes.exit({})
	at.call(1.0)
	sc = _wilds("meadow")
	ok(sc.hours.sun <= Daylight.MOON + 0.01, "nights are dark, never black")
	var l: Array = _herd_of(sc, "antler")
	var lay := false
	for i in range(30):
		l[0].at_t = 0.0
		_live(sc, l, 0.5)
		for a in l:
			lay = lay or sc.fauna.frame(a) == "vx_an_antler_r"
	ok(lay, "and the herd lies down")
	g.scenes.exit({})
	for k in ["antler", "loper", "woolback", "tapir", "fox", "fox_v2", "fox_v3"]:
		ok(_model("vx_an_%s_r" % k), "%s can lie down" % k)
