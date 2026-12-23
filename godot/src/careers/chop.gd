extends RefCounted
## The Shears' tug and the yard at Splitrock (galaxy/dens.gd "split"). Reached
## as g.chop. The only buyers of a whole ship: cripple one, stay near it and
## call the tug (E). It hooks the hull and tows it to the cutting floor, and
## you settle up at Greta Cutler's table (stations/lair_desk.gd): sell it whole,
## or have it cut and take the parts for crafting.
##
##  * What they take: lock() says why not. Nothing with a price on its captain,
##    nothing a mission needs, no Swarm hulls, and only within reach of the
##    yard, further as they come to trust you (REACH).
##  * Handing over a lawful ship is piracy, like boarding it.
##  * tug() also flies for the Shears' own two jobs (side_jobs.gd "prize" and
##    "lift"), where it waits on its hook until the job lets it go.
##
## Save (stores "chop"): {yard: [{name, cls, model, lawful}], sold, earned}. The
## tugs themselves are only for show and are not saved.

const DEN := "split"
const CALL_R := 320.0          # this near a hulk the tug will come
const REACH := [0, 2, 2, 3, 4, 5]     # jumps from Splitrock, by standing
const CUT := [0.0, 0.30, 0.34, 0.40, 0.46, 0.52]     # of what the hull cost to build
const HOT_K := 1.25            # a lawful ship is newer and better kept
const MAX_MIN := 8.0           # no hull pays more than this many minutes of work
const PARTS_K := 1.2           # cut up, it is worth this much more, in materials
const PARTS := [["Hull plating", 0.45], ["Steel", 0.2], ["Electronics", 0.2], ["Machinery", 0.15]]
const FLOOR := 3               # ships the floor has room for
const TUG := "vx_pirate_grapnel"
const FROM := 1200.0           # how far off the tug drops in
const IN_T := 3.2
const HOOK_T := 6.0
const OUT_T := 4.0
const COL := Color("#ff7a5a")

var g
var store_key := "chop"
var tugs: Array = []           # {wi, p, a, model, t, st "in" "hook" "out", from, hold, job}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"yard": [], "sold": 0, "earned": 0.0}

func clear():
	tugs.clear()

func st() -> Dictionary:
	return g.stores.section(self)

func yard() -> Array:
	return st().yard

func rank() -> int:
	return g.dens.rank(DEN)

## They know you and you know them.
func open() -> bool:
	return g.dens.found(DEN) and not g.dens.hostile(DEN)

# ------------------------------------------------------------- handing one over

func in_reach(si := -1) -> bool:
	return g.galaxy.local(g.dens.si_of(DEN), int(REACH[rank()])).has(g.db.system_of(int(g.S.current)) if si < 0 else si)

## Could this ever be theirs? A hulk nobody else has a use for.
func wants(o: Dictionary) -> bool:
	if not o.get("disabled", false) or o.get("looted", false) or str(o.fac) in ["you", "vharr"] or g.combat.cls(str(o.cls)).get("static", false):
		return false
	for k in ["boardjob", "ghost", "boss_key", "sjob", "pact", "ev", "boss", "flagship", "ally_job"]:
		if o.has(k) and not (o[k] is bool and o[k] == false):
			return false
	return int(o.get("bounty", -1)) < 0 and int(o.get("job", -1)) < 0

## The hulk you are near, or {}.
func target() -> Dictionary:
	if not open() or not in_reach():
		return {}
	var best := {}
	var bd := CALL_R
	for o in g.S.worlds[int(g.S.current)].get("warships", []):
		var d: float = (o.p as Vector2).distance_to(g.S.player)
		if d < bd and wants(o):
			bd = d
			best = o
	return best

## "" or why the tug won't come just now.
func lock() -> String:
	if yard().size() >= FLOOR:
		return "The floor at Splitrock is full: settle up there first"
	return "Hostiles close by: the tug won't come into a fight" if g.pilot.engaged() else ""

## interact.gd: the E prompt.
func prompt() -> Dictionary:
	var o := target()
	if o.is_empty():
		return {}
	return {"kind": "tow", "text": "Call the Shears' tug for the " + g.boarding.ship_name(o), "short": "TUG", "pos": o.p, "held": lock(), "run": func(): return hand_over(o)}

func hand_over(o: Dictionary) -> bool:
	if not wants(o) or lock() != "":
		return false
	var wi := int(g.S.current)
	var law: bool = g.boarding.lawful(o)
	if law and not o.get("pirated", false):
		o.pirated = true
		g.law.report("piracy", wi, o.p, {"victim": str(o.fac)})
	var m: String = g.boarding.model_of(o)
	yard().append({"name": g.boarding.ship_name(o), "cls": str(o.cls), "model": m, "lawful": law})
	g.S.worlds[wi].warships.erase(o)
	g.bus.emit_event("ship_destroyed", {"who": str(o.fac), "crew": str(o.get("crew", "")), "cls": str(o.cls), "p": o.p, "wi": wi, "by": "you", "looted": true})
	tug(wi, o.p, float(o.a), m, HOOK_T)
	if not g.smoke:
		g.comms.say("Shears tug", "NO TRANSPONDER", "I see it. Stand off, I'll take it from here. She'll settle up with you at the table.", COL)
	return true

# ---------------------------------------------------------------- the table

## What prize i is worth whole, in credits.
func price(i: int) -> float:
	var y: Dictionary = yard()[i]
	var v: float = float(g.combat.cls(str(y.cls)).cost) * float(CUT[rank()]) * g.pay.found_mult() * (HOT_K if y.lawful else 1.0)
	return g.pay.tidy(minf(v, g.pay.job_pay(g.pay.flying_rank(), MAX_MIN)))

## What it comes to in parts: {resource index: units}.
func parts(i: int) -> Dictionary:
	return g.crafting.apart.yield_of(price(i) * PARTS_K, PARTS)

func sell(i: int) -> float:
	var v := price(i)
	_done(i)
	st().earned = float(st().earned) + v
	g.earn(v)
	return v

func cut_up(i: int) -> Dictionary:
	var back := parts(i)
	_done(i)
	g.crafting.apart.pay_out(back)
	return back

func _done(i: int):
	yard().remove_at(i)
	st().sold = int(st().sold) + 1
	g.orgs.change(str(g.dens.DENS[DEN].org), 12.0, "a ship brought in")

## The model of the last one in, for the deck (lair_deck.gd).
func on_floor() -> String:
	return "" if yard().is_empty() else str(yard().back().model)

# ------------------------------------------------------------------ the tug

## Send one for the hull at p. It holds on for `hold` seconds; with a job it
## waits for let_go(). `side` is where it comes from, when only one way is clear.
func tug(wi: int, p: Vector2, a: float, model: String, hold: float, job := -1, side := Vector2.ZERO) -> Dictionary:
	var away: Vector2 = side if side != Vector2.ZERO else (p - (g.rocks.ring(wi).c as Vector2)).normalized()
	var t := {"wi": wi, "p": p, "a": a, "model": model, "t": 0.0, "st": "in", "from": away if away != Vector2.ZERO else Vector2.RIGHT, "hold": hold, "job": job}
	tugs.append(t)
	return t

func tug_of(job: int) -> Dictionary:
	for t in tugs:
		if int(t.job) == job:
			return t
	return {}

func let_go(job: int):
	var t := tug_of(job)
	if not t.is_empty():
		t.st = "out"
		t.t = 0.0
		t.job = -1

func drop(job: int):
	tugs = tugs.filter(func(t): return int(t.job) != job)

func step(dt: float):
	for t in tugs.duplicate():
		if int(t.wi) != int(g.S.current):
			tugs.erase(t)
			continue
		t.t = float(t.t) + dt
		match str(t.st):
			"in":
				if float(t.t) >= IN_T:
					t.st = "hook"
					t.t = 0.0
					if not g.smoke:
						g.audio.play("wash_clunk", t.p, -4.0)
			"hook":
				if int(t.job) < 0 and float(t.t) >= float(t.hold):
					t.st = "out"
					t.t = 0.0
			"out":
				if float(t.t) >= OUT_T:
					tugs.erase(t)
					if not g.smoke:
						g.rings.append({"p": _spot(t)[1], "r": 6.0, "max": 60.0, "life": 0.4, "col": Color("#bfe6ff")})
						g.audio.play("warp", t.p, -8.0)

## How far ahead of the hull the tug pulls, clear of its nose or its side.
func _gap(t: Dictionary) -> float:
	return 62.0 + _half(t)

## Half the hull's extent towards the tug.
func _half(t: Dictionary) -> float:
	var sz: Vector2 = g.vworld.layer.size_of(str(t.model)) if g.vworld != null else Vector2(80, 50)
	var d: Vector2 = (t.from as Vector2).rotated(-float(t.a))
	return absf(d.x) * sz.x * 0.5 + absf(d.y) * sz.y * 0.5

## [the tug, the hull] in space now.
func _spot(t: Dictionary) -> Array:
	var d: Vector2 = t.from
	var by: Vector2 = t.p + d * _gap(t)
	match str(t.st):
		"in":
			var k := 1.0 - float(t.t) / IN_T
			return [by + d * FROM * k * k, t.p]
		"out":
			var o := d * 26.0 * float(t.t) * float(t.t) * float(t.t)
			return [by + o, (t.p as Vector2) + o]
	return [by, t.p]

func draw_voxel(v, wi: int):
	for t in tugs:
		if int(t.wi) != wi:
			continue
		var at := _spot(t)
		if not g.drawer.visible(at[1], FROM):
			continue
		var d: Vector2 = t.from
		var on := str(t.st) != "in"
		# it backs up to the hull and pulls the way it came
		var turn := clampf(float(t.t) / IN_T, 0.0, 1.0) if not on else 1.0
		v.put(str(t.model), at[1], lerp_angle(float(t.a), d.angle(), 0.0 if str(t.st) != "out" else minf(1.0, float(t.t) * 0.5)), 1.0, Color(0, 0, 0, 1), 0.0, (at[1] as Vector2).y)
		v.put(TUG, at[0], lerp_angle((-d).angle(), d.angle(), smoothstep(0.45, 1.0, turn)), 0.55, v.engines(Color(0, 0, 0, 1), 1.0 if str(t.st) != "hook" else 0.3), 0.0, (at[0] as Vector2).y + 1.0)
		if on:
			for s in [-1.0, 1.0]:
				var a: Vector2 = at[0] - d * 22.0 + d.orthogonal() * s * 9.0
				var b: Vector2 = at[1] + d * _half(t) * 0.7 + d.orthogonal() * s * 15.0
				g.add_beam(a, b, Color("#c9a27a"), 1.0, "unit")
			if str(t.st) == "hook" and fmod(float(g.time) * 2.0, 1.0) < 0.5:
				v.add_light(at[1], 40.0, 110.0, Color("#ff5a30"), 1.4)
