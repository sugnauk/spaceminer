extends RefCounted
## What the work of the peaceful races has in common (factions/kith.gd): the
## ships a job brings, pirates who come for it, holding still beside something.
## oruun_jobs.gd and thessil_jobs.gd are built on it.
##
## Job fields: spots [{p, t, st, ...}] (st "wait": still to do), got, need, as
## in side_jobs.gd. Ships a job brings carry ojob = its id.

const GOLD := Color("#ffcf7a")
const HARD := Color("#ff6a5a")
const SLOW := 80.0                    # slower than this counts as holding still
const JAM_R := 330.0                  # raiders this close stop the work

var g

func _init(game):
	g = game

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func _rng(o: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(o.id) * 6151 + 17
	return r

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

## Pirates: they know what this work sells for.
func _raid(o: Dictionary, at: Vector2, n: int, why: String, prey: Array = []):
	var a := _rng(o).randf() * TAU + float(o.got) * 1.7 + float(o.get("wave", 0))
	for i in range(maxi(1, n + g.jobs.grudge(o))):
		var s := _ship(o, "rust", ["fighter", "fighter", "gunship", "corvette"][i % 4], at + Vector2.from_angle(a + i * 0.35) * 800.0, "pirate")
		s.aggro = true
		s.home = at
		if not prey.is_empty():
			s.prey = int(prey[i % prey.size()].id)
	g.combat.alert(why, HARD, true, "Pirates")

func _slow(v: float) -> bool:
	return (g.S.velocity as Vector2).length() < v and not g.combat.flag_down()

func _done(o: Dictionary):
	if o.has("kith"):                     # a crew story's belongs to nobody
		g.kith.did(str(o.kith), str(o.kind))
	g.economy.complete(o)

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

func next(o: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for sp in o.get("spots", []):
		var d: float = (g.S.player as Vector2).distance_to(sp.p)
		if str(sp.st) == "wait" and d < bd:
			bd = d
			best = sp
	return best
