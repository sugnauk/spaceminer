extends RefCounted
## The peaceful races as friends (factions/kith.gd): trust, gifts, the Envoy's
## desk, the Oruun's four kinds of job flown to the end and failed
## (careers/oruun_jobs.gd), and what Glimmer and the resonance cutter do.

const Desk := preload("res://src/stations/kith_desk.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_trust, test_bells, test_choir, test_hush, test_tune, test_desk, test_glimmer, test_cutter, test_thessil, test_partner, test_chorus, test_graft]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []

func _take(kind: String) -> Dictionary:
	var o: Dictionary = g.kith.job("oruun", kind)
	ok(not o.is_empty() and str(o.faction) == "oruun", "the Envoy has a %s job" % kind)
	g.kith.offers("oruun")
	ok(g.kith.take("oruun", o) == "", "and you can take it")
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(4000, 0)
	_step(0.1)
	return o

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.time += dt
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _clear(o: Dictionary):
	for s in g.ojobs.ships(o):
		if str(s.fac) == "rust":
			g.S.worlds[int(o.planet)].warships.erase(s)

func _close(o: Dictionary, p: Vector2):
	for s in g.ojobs.ships(o):
		if str(s.fac) == "rust":
			s.p = p + Vector2(200, 0)

func test_trust():
	_setup()
	var k = g.kith
	ok(k.trust("oruun") == 0 and k.rank_name("oruun") == "Stranger", "you start as a stranger")
	ok(k.offers("oruun").size() == 1 and str(k.offers("oruun")[0].kind) == "bells" and int(k.offers("oruun")[0].tier) == 0, "a stranger is asked for one easy delivery")
	g.orgs.change("oruun", 500.0, "test")
	ok(k.trust("oruun") == 0 and g.orgs.value("oruun") == k.CAP, "points alone don't make a guest, and stop short of a Partner")
	k.did("oruun", "bells")
	ok(k.trust("oruun") == 2 and g.orgs.rank_name("oruun") == "Friend", "with the delivery done they count")
	ok(k.waiting("oruun") == ["glimmer", "cutter"] and not k.has("glimmer"), "and both gifts wait at the desk")
	var kinds: Array = k.offers("oruun").map(func(o): return str(o.kind))
	ok(kinds.has("choir") and kinds.has("hush") and kinds.has("tune"), "a guest is asked for every kind of work (%s)" % ", ".join(kinds))
	ok(k.offers("oruun").all(func(o): return g.galaxy.local().has(g.db.system_of(int(o.planet)))), "all of it close by")
	g.war.st().foe = "concord"
	ok(k.shut("oruun") != "" and k.offers("oruun").is_empty() and not k.give("oruun", "glimmer"), "at war with the Concord there is nothing for you")
	g.war.st().foe = ""
	ok(k.give("oruun", "glimmer") and str(g.companions.active().kind) == "glimmer" and not k.give("oruun", "glimmer"), "Glimmer comes with you, once")
	ok(not g.companions.ORDER.has("glimmer") and not g.companions.buy("glimmer"), "and no shop sells one")
	var v: float = g.orgs.value("oruun")
	k.harmed({"model": "vx_oruun_skiff"}, "assault")
	k.harmed({"model": "vx_concord_hauler"}, "assault")
	ok(is_equal_approx(g.orgs.value("oruun"), v - 40.0), "firing on an Oruun ship costs their trust")
	g.orgs.change("oruun", -900.0, "test")
	ok(k.shut("oruun") != "" and k.has("glimmer"), "you can lose their welcome, not their gifts")

func test_bells():
	_setup()
	var o := _take("bells")
	var sp: Dictionary = o.spots[0]
	g.S.player = (sp.p as Vector2) + Vector2(600, 0)
	_step(0.2)
	ok(g.ojobs.ships(o).any(func(s): return str(s.fac) == "rust"), "pirates come for the bells")
	g.S.player = (sp.p as Vector2) + Vector2(60, 0)
	_close(o, sp.p)
	_step(3.0)
	ok(int(o.got) == 0, "nothing is handed over with pirates close")
	_clear(o)
	o.hull = float(o.hull) + g.ojobs.BELL_HULL * 1.5
	_step(0.1)
	ok(int(o.left) == 5, "a hit on your hull cracks a bell")
	var full := float(o.reward.credits)
	g.S.velocity = Vector2(300, 0)
	_step(2.0)
	ok(int(o.got) == 0, "nor while you race past")
	g.S.velocity = Vector2.ZERO
	_step(12.0)
	ok(not _on(o) and float(o.reward.credits) < full, "handed over, and paid for the five that still ring")
	ok(g.kith.trust("oruun") == 1 and g.orgs.value("oruun") > 0.0, "and you are a Guest")
	o = _take("bells")
	o.hull = 9.0
	_step(0.1)
	ok(not _on(o), "with every bell broken the job is lost")

func test_choir():
	_setup()
	var o := _take("choir")
	ok(o.spots.size() == int(o.n) and g.ojobs.ships(o).all(func(s): return str(s.model) == "vx_oruun_skiff"), "the choir flies Oruun skiffs")
	g.S.player = o.site
	_step(0.1)
	g.pilot.st().sh_f = 0.0
	g.S.player = o.mid
	_step(2.0)
	ok(g.pilot.shield("f") > 0.0, "inside their song your shields come back")
	var waves := 0
	for i in range(1500):
		if not _on(o):
			break
		if o.has("mid"):
			g.S.player = o.mid
		_step(0.1)
		waves = maxi(waves, int(o.wave))
		_clear(o)
	ok(not _on(o) and int(o.got) == int(o.n), "they reach their jump point (%d of %d)" % [int(o.got), int(o.n)])
	ok(waves == int(o.waves), "with pirates on the way")
	o = _take("choir")
	for s in g.ojobs.ships(o):
		g.S.worlds[int(o.planet)].warships.erase(s)
	_step(0.2)
	ok(not _on(o), "and the job is lost with the choir")

func test_hush():
	_setup()
	var o := _take("hush")
	var sp: Dictionary = o.spots[0]
	ok((g.jobs.target(o).p as Vector2) == o.site and (sp.p as Vector2).distance_to(o.site) > 1000.0, "the marker shows where it was last heard, not where it is")
	g.S.player = o.site
	_step(0.1)
	var far: float = g.ojobs.near_k
	var e: Array = o.embers[o.embers.size() - 1]
	g.S.player = Vector2(e[0], e[1])
	_step(0.1)
	ok(g.ojobs.near_k > far and bool(e[2]), "the hum grows as you close in, and the lamps light as you pass")
	g.S.player = (sp.p as Vector2) + Vector2(50, 0)
	_step(0.2)
	ok(str(sp.st) == "wait" and (g.jobs.target(o).p as Vector2) == sp.p, "close by, you find it")
	_step(5.0)
	_close(o, sp.p)
	_step(0.1)
	ok(bool(o.get("jam", false)), "scavengers stop the mending")
	_clear(o)
	_step(15.0)
	ok(not _on(o), "and with them gone it sings again")

	var wi := int(o.planet)
	var rg: Dictionary = g.rocks.ring(wi)
	var out := 0
	for i in range(60):
		var p: Vector2 = g.jobs.near_site(wi, g.jobs.rim_pos(wi), i * 0.7, 2500.0)
		out += int(p.distance_to(rg.c) > float(rg.out) + g.ship.BORDER_MARGIN - 250.0)
	ok(out == 0, "nothing you are sent to find lies past the flight border")

func test_tune():
	_setup()
	var o := _take("tune")
	var before: int = (g.ojobs.st().lit as Dictionary).size()
	var sp: Dictionary = o.spots[0]
	g.S.player = (sp.p as Vector2) + Vector2(20, 0)
	_step(3.0)
	ok(float(sp.t) == 0.0, "too close, a chime can't hear you")
	for i in range(4000):
		if not _on(o):
			break
		var nx: Dictionary = g.ojobs.next(o)
		if not nx.is_empty():
			g.S.player = (nx.p as Vector2) + Vector2(g.ojobs.note_r(nx), 0)
		_step(0.05, 0.05)
	ok(not _on(o) and (g.ojobs.st().lit as Dictionary).size() > before, "held on their rings they ring true, and stay lit")

func test_desk():
	_setup()
	var room = Node.new()
	var d = Desk.new(g, room, "oruun")
	for k in ["work", "gifts", "you"]:
		d.pick_tab(k)
		ok(d.box.get_child_count() > 2, "the Envoy's %s page is filled" % k)
	d.free()
	g.kith.did("oruun", "bells")
	d = Desk.new(g, room, "oruun")
	ok(d.tab == "gifts", "with a gift waiting the desk opens on it")
	d.free()
	room.free()
	for k in g.kith.GIFTS:
		ok(ResourceLoader.exists("res://assets/voxel/%s.json" % g.kith.GIFTS[k].model), "%s has a model" % k)

func test_glimmer():
	_setup()
	g.kith.did("oruun", "bells")
	g.kith.give("oruun", "glimmer")
	var s := Site.new()
	s.g = g
	var gl = preload("res://src/onfoot/glimmer.gd").new(s)
	s.crates = [{"p": Vector2(100, 0), "open": true}, {"p": Vector2(0, 150), "open": false}]
	gl.step(0.1)
	ok(gl.on() and gl.find == Vector2(0, 150), "Glimmer leans towards the crate you haven't opened")
	s.dark = {"ambush": [{"sprung": false, "pk": {"mouth": Vector2(200, 0)}, "squad": [{"dead": false}]}]}
	gl.step(0.5)
	ok(gl.fear > 0.9 and gl.told, "and goes quiet with somebody lying in wait")
	s.dark.ambush[0].sprung = true
	gl.step(1.0)
	ok(gl.fear == 0.0, "until they are out")
	g.companions.st().active = -1
	gl.step(0.1)
	ok(gl.p == Vector2.INF, "left at home, it isn't there")

class Site extends RefCounted:
	var g
	var dead := false
	var crates: Array = []
	var dark := {}
	var deck_z := 0.0
	var player := {"p": Vector2.ZERO, "face": 0.0}

## The Thessil: every head, hand and robe has a model, and they are about where friends are.
func test_thessil():
	var T = preload("res://src/stations/thessil.gd")
	var O = preload("res://src/stations/oruun.gd")
	var v = load("res://src/art/voxel.gd").new(null)
	var bare: Array = []
	var all: Array = []
	for h in T.TONES:
		all.append(T.dressed("jacket", h))
		all.append(T.dressed("scav", h))
	for r in T.ROLES:
		for h in T.HEADS[r]:
			all.append(T.in_role(r, h))
	for j in T.JOBS:
		for h in T.JOBS[j].heads:
			all.append(T.dressed(T.JOBS[j].torso, h, 0, 0, j))
	for w in all:
		for m in O.models(w):
			if not v.has_sprite(m) and not bare.has(m):
				bare.append(m)
	ok(bare.is_empty(), "everything a Thessil wears has a model %s" % str(bare.slice(0, 6)))
	for key in ["concord_prime", "free_port", "vharr_hive"]:
		var mix: Dictionary = g.exchange.FactionStyle.station(key).get("crowd", {}) if "FactionStyle" in g.exchange else preload("res://src/factions/faction_style.gd").station(key).get("crowd", {})
		var keeps: Dictionary = T.shops(3, float(mix.get("thessil", 0.0)), {"cafe": "cook"})
		ok(not keeps.has("cafe") and keeps.size() <= 2, "%s: they keep shops the Oruun don't %s" % [key, str(keeps.keys())])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var own := 0
	for i in range(300):
		own += 1 if T.passer(rng).has("role") else 0
	ok(own > 30 and own < 110, "out among humans most wear what the shops sell (%d of 300 in their own dress)" % own)

func test_cutter():
	_setup()
	ok(g.kith.cut_k() == 1.0 and g.kith.ore(50) == 50, "without the cutter nothing changes")
	g.kith.did("oruun", "bells")
	g.orgs.change("oruun", 150.0, "test")
	ok(g.kith.give("oruun", "cutter") and g.kith.cut_k() == 2.0 and g.kith.ore(50) == 60, "with it you cut twice as fast and rocks give a fifth more")
	var wi := int(g.S.current)
	g.rocks.ensure(wi)
	var w: Dictionary = g.S.worlds[wi]
	var r: Dictionary = w.rocks[0]
	r.amount = 5
	r.size = 10.0
	var had := 0
	for o in w.ore:
		had += int(o.n)
	g.rocks.shatter(wi, r, r.p, false, true)
	var now := 0
	for o in w.ore:
		now += int(o.n)
	ok(now - had == 6, "a rock of 5 drops 6 (%d)" % (now - had))

func test_partner():
	_setup()
	var k = g.kith
	k.partner("oruun")
	ok(k.trust("oruun") == 0, "nobody is a Partner before the first delivery")
	k.did("oruun", "bells")
	g.orgs.change("oruun", 500.0, "test")
	ok(k.trust("oruun") == 2 and not k.waiting("oruun").has("chorus"), "all a Friend's points don't make a Partner")
	k.partner("oruun")
	ok(k.trust("oruun") == 3 and g.orgs.rank_name("oruun") == "Partner" and k.waiting("oruun").has("chorus"), "the joint project does, and the projector waits at the desk")
	ok(k.trust("thessil") == 0, "with that race only")
	g.orgs.change("oruun", 900.0, "test")
	ok(g.orgs.value("oruun") == k.CAP_PARTNER, "points go on to where Kin begins")
	for race in k.RACES:
		ok(k.RACES[race].calls.has(3) and k.GIFTS.has(str(k.RACES[race].gifts[3])), "the %s envoy rings about it" % race)

func _partners():
	for r in {"oruun": "bells", "thessil": "sow"}:
		g.kith.did(r, {"oruun": "bells", "thessil": "sow"}[r])
		g.kith.partner(r)

func test_chorus():
	_setup()
	var ab = g.abilities
	var c = g.combat
	ab.clear()
	ab.cds.clear()
	g.S.energy = 9999.0
	var n: int = ab.hud_slots().size()
	ok(ab.given() == "" and not ab.use(ab.GIVEN_SLOT), "key 4 does nothing until you have the projector")
	_partners()
	ok(g.kith.give("oruun", "chorus") and ab.given() == "chorus", "the projector is an ability of its own")
	ok(ab.hud_slots().size() == n + 1 and str(ab.hud_slots()[-1].short) == "CHO", "with a tile beside the ship's others")
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	var pal: Dictionary = c.spawn(wi, "concord", "frigate", me + Vector2(150, 0))
	var far: Dictionary = c.spawn(wi, "concord", "frigate", me + Vector2(2000, 0))
	var foe: Dictionary = c.spawn(wi, "rust", "fighter", me + Vector2(-150, 0))
	foe.aggro = true
	g.pilot.st().sh_f = 0.0
	ok(ab.use(ab.GIVEN_SLOT), "it can be used on any ship")
	for i in range(6):
		ab.step(wi, 0.1)
	ok(ab.chorus_t > 0.0 and g.pilot.shield("f") > 0.0, "it sings, and gives your shields back")
	ok(ab.sung.has(int(pal.id)) and not ab.sung.has(int(far.id)) and not ab.sung.has(int(foe.id)), "over allies close by, not far ones and not enemies")
	var hp := float(pal.hp) + float(pal.sh)
	c.hit(wi, pal, 5.0)
	ok(is_equal_approx(float(pal.hp) + float(pal.sh), hp), "a hit on an ally is taken by the song")
	c.hit(wi, pal, (c.hp_cap(pal) + c.sh_cap(pal)) * 0.8)
	ok(float(pal.hp) + float(pal.sh) < hp, "but it only holds so much")
	var f0 := float(foe.hp) + float(foe.sh)
	c.hit(wi, foe, 1.0)
	ok(float(foe.hp) + float(foe.sh) < f0, "enemies get none of it")
	for i in range(80):
		ab.step(wi, 0.1)
	ok(ab.chorus_t <= 0.0 and ab.sung.is_empty() and ab.cooldown("chorus") > 0.0, "then it rests")
	ab.clear()
	ab.cds.clear()

func test_graft():
	_setup()
	var c = g.combat
	var d = g.damage
	d.st().scar = 0.2
	d.sync()
	g.S.flag_hp = c.flag_max() * 0.4
	g.S.flag_calm = 0.0
	g.kith.mend(10.0)
	ok(is_equal_approx(c.flag_hp(), c.flag_max() * 0.4), "a hull without the graft doesn't heal in a fight")
	_partners()
	ok(g.kith.give("thessil", "graft"), "a Partner of the Thessil is given the graft")
	g.kith.mend(10.0)
	ok(absf(c.flag_hp() / c.flag_max() - 0.44) < 0.002, "with it the hull heals while they shoot at you")
	ok(absf(d.scar() - 0.19) < 0.001, "and so does the frame, slower")
	for i in range(400):
		g.kith.mend(1.0)
	ok(d.scar() <= 0.0 and d.open_wounds().is_empty() and is_equal_approx(c.flag_hp(), c.flag_max()), "in time every hole closes")
	g.S.flag_hp = 0.0
	g.S.relaunch = 5.0
	g.kith.mend(10.0)
	ok(float(g.S.flag_hp) <= 0.0, "it doesn't raise the dead")
	g.S.relaunch = 0.0
	g.S.flag_hp = c.flag_max()
