extends RefCounted
## Freight charters (g.freight): a train of containers towed behind your ship
## from one station's freight yard to another's, up to two jumps away, and paid
## for each one that arrives.
##
##   load   fly up to the containers in the yard: they hook on one by one. How
##          many you can tow goes by the size of your hold (slots()).
##   tow    each hangs on a chain behind the one before and swings wide in turns.
##          A train makes the ship slower and heavier (drag(), ship.gd).
##   raid   pirates come for the last container, not for you: a cutter flies up
##          to it, cuts the chain and makes off with it. A loose one can be hooked
##          up again by flying the tail of the train past it.
##   drop   fly the train slowly into the other yard.
##
## In the yard you can hire two fighters to fly along. jobs.gd hands every call
## for this kind over (mine()). Fields of a job: from, to (planets), goods, load,
## per (CR a container), cars [{k, st, p}], esc (hired fighters left), waves.
## st: wait (in the yard), on, loose, gone. Where the towed ones are is worked
## out as you fly (sim) and isn't saved. Models: art/voxel/pipeline/freight.py.

const E := preload("res://src/art/energy.gd")

const KIND := "freight"
const MAX_CARS := 8
const LOAD := [3, 4, 5, 6, 8]          # containers offered, by tier
const PER := [3.0, 3.6, 4.2, 5.0, 6.0]     # how many of them earn a standard job's pay
const MINUTES := 6.0
const GOODS := [["dry", "machine parts"], ["cold", "frozen food"], ["tank", "coolant"], ["ore", "refined ore"], ["frame", "engine sections"], ["dry", "household goods"], ["cold", "medicine"]]
const YARD := Vector2(-1250, 950)      # from the station
const LOAD_R := 260.0
const HOOK_T := 0.7                    # s to hook up one container
const DROP_R := 230.0
const SLOW := 170.0
const LEN := 62.0                      # a container and its bars
const CHAIN := 16.0
const LEAD := 40.0                     # the first chain is longer: clear of the engines
const STEADY := 1.6                    # how soon a swing dies down
const HOOK_R := 85.0                   # a loose one this near the tail hooks up
const CUT_T := 6.0                     # s a cutter needs at the chain
const GRAB_T := 7.0                    # and then to make fast to its prize
const CUT_R := 95.0
const WAVES := [1, 1, 2, 2, 3]
const PARTY := [2, 3, 3, 4, 5]
const FIRST := 9.0                     # s of towing before the first pirates
const EVERY := 26.0
const ESCORTS := 2
const ESC_FEE := 0.18                  # of the whole load's pay
const COL := Color("#7fd3ff")
const GOOD := Color("#8fe07a")
const BAD := Color("#ff5468")
const GOLD := Color("#ffd27a")

var g
var sim: Array = []                    # the towed ones: {c (its car), p, v, a}
var sim_o := {}                        # ... of this job
var sim_id := -1
var sim_wi := -1
var hook_t := 0.0
var cuts: Array = []                   # chains being cut this frame: [cutter, joint, 0..1]

func _init(game):
	g = game

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) == KIND

# ------------------------------------------------------------------ the offer

## How many containers this ship can tow.
func slots() -> int:
	return clampi(2 + int(g.hold.cells()) / 9, 2, MAX_CARS)

func can_take(o: Dictionary) -> int:
	return mini(int(o.load), slots())

func yard(wi: int) -> Vector2:
	return g.mothers.clear_spot(wi, YARD)

func _name(wi: int) -> String:
	return str(g.universe.station_name(g.db.system_of(wi)))

func make(o: Dictionary, reward: Dictionary) -> bool:
	var tier := clampi(int(o.get("tier", 0)), 0, 4)
	var here: int = g.db.system_of(int(g.S.current))
	var from: int = g.universe.station_planet(here)
	var to: Array = []
	for si in g.galaxy.local():
		var wi: int = g.universe.station_planet(int(si))
		if int(si) != here and wi >= 0 and wi < g.S.worlds.size() and g.galaxy.reach_open(wi):
			to.append(wi)
	if from < 0 or from >= g.S.worlds.size() or to.is_empty():
		return false
	o.tier = tier
	o.from = from
	o.to = int(to.pick_random())
	o.planet = from
	o.site = yard(from)
	var goods: Array = GOODS.pick_random()
	o.box = goods[0]
	o.cargo = goods[1]
	o.load = LOAD[tier]
	o.per = g.pay.tidy(g.pay.job_pay(tier, MINUTES * (1.35 + 0.6 * g.jobs.jumps(from, int(o.to)))) / PER[tier])
	reward.credits = float(o.per) * can_take(o)
	o.text = "Tow up to %d containers of %s from %s to %s: %s CR for each that arrives" % [int(o.load), str(o.cargo), _name(from), _name(int(o.to)), g.fmt(float(o.per))]
	return true

func cars(o: Dictionary, st := "on") -> Array:
	return (o.get("cars", []) as Array).filter(func(c): return str(c.st) == st)

## The charter you have a train for now, or {}.
func towing() -> Dictionary:
	for o in g.S.contracts.active:
		if mine(o) and o.get("left", false):
			return o
	return {}

## What the train leaves of the ship's speed (ship.gd fly()) ...
func drag() -> float:
	_check()
	return 1.0 - 0.035 * sim.size()

## ... and of how fast it turns.
func helm() -> float:
	return 1.0 - 0.045 * sim.size()

## Another save was loaded: its train isn't this one.
func _check():
	if sim_id >= 0 and not g.S.contracts.active.any(func(o): return is_same(o, sim_o)):
		clear()

func clear():
	sim.clear()
	cuts.clear()
	sim_o = {}
	sim_id = -1
	sim_wi = -1
	hook_t = 0.0

# ------------------------------------------------------------------- flying it

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	_check()
	if not o.has("cars"):
		_lay_out(o)
	if not o.get("left", false):
		if not cars(o).is_empty() and (wi != int(o.from) or pos.distance_to(o.site) > LOAD_R * 3.0):
			_depart(o)          # off with only some of them
		else:
			if wi == int(o.from):
				_load(o, pos, dt)
				if sim_id == int(o.id):
					_tow(dt)
			return
	if sim_id != int(o.id) or sim_wi != wi:
		_arrive(o, wi)
	_tow(dt)
	_loose(o, wi, dt)
	_raid(o, wi, pos, dt)
	if cars(o).is_empty() and cars(o, "loose").is_empty():
		g.jobs.fail(o, "every container was lost")
		return
	if wi == int(o.to) and pos.distance_to(yard(wi)) < DROP_R and Vector2(g.S.velocity).length() < SLOW and not cars(o).is_empty():
		_deliver(o)

## The load waits in the yard's slips.
func _lay_out(o: Dictionary):
	o.cars = []
	for i in range(can_take(o)):
		o.cars.append({"k": o.box, "st": "wait", "p": slip(int(o.from), i)})

## Where container i stands in a yard.
func slip(wi: int, i: int) -> Vector2:
	return (yard(wi) + Vector2(-20 + 74 * (i / 4), (i % 4 - 1.5) * 40.0)).round()

func _load(o: Dictionary, pos: Vector2, dt: float):
	# another ship tows more, or fewer
	if cars(o).is_empty() and cars(o, "wait").size() != can_take(o):
		_lay_out(o)
	if pos.distance_to(o.site) > LOAD_R or Vector2(g.S.velocity).length() > SLOW:
		return
	var other := towing()
	if not other.is_empty() or (sim_id >= 0 and sim_id != int(o.id) and not sim.is_empty()):
		return
	hook_t += dt
	if hook_t < HOOK_T:
		return
	hook_t = 0.0
	var w := cars(o, "wait")
	if w.is_empty():
		return
	if sim_id != int(o.id):
		sim.clear()
	sim_o = o
	sim_id = int(o.id)
	sim_wi = int(g.S.current)
	var c: Dictionary = w[0]
	c.st = "on"
	sim.append({"c": c, "p": c.p, "v": Vector2.ZERO, "a": 0.0})
	g.audio.play("clamp", c.p, -4.0)
	if w.size() == 1:
		_depart(o)

func _depart(o: Dictionary):
	var n := cars(o).size()
	for c in cars(o, "wait"):
		c.st = "gone"
	o.left = true
	o.clock = 0.0
	o.waves = 0
	o.planet = int(o.to)
	o.site = yard(int(o.to))
	o.reward.credits = float(o.per) * n
	if not g.smoke:
		g.notify("%d containers in tow. Take them to %s, and keep an eye on the last one" % [n, _name(int(o.to))], COL)

## The tail of the ship, where the first chain is made fast.
func _hook() -> Vector2:
	return (g.S.player as Vector2) - Vector2.from_angle(float(g.S.facing)) * (g.vworld.hull_half_length() * 0.9 if g.get("vworld") != null else 34.0)

## A new place: the train is behind you, hired ships beside it, and what was
## left loose is gone.
func _arrive(o: Dictionary, wi: int):
	if sim_wi != wi:
		if sim_wi >= 0 and sim_id == int(o.id):
			_leave(o, sim_wi)
		for c in cars(o, "loose"):
			c.st = "gone"
	sim.clear()
	cuts.clear()
	sim_o = o
	sim_id = int(o.id)
	sim_wi = wi
	for c in cars(o):
		sim.append({"c": c, "p": Vector2.ZERO, "v": Vector2.ZERO, "a": 0.0})
	_line_up()
	_escort_ships(o, wi)

func _line_up():
	var b := Vector2.from_angle(float(g.S.facing))
	var p := _hook()
	p -= b * (LEAD - CHAIN)
	for s in sim:
		p -= b * (CHAIN + LEN)
		s.p = p + b * LEN * 0.5
		s.a = b.angle()
		s.v = Vector2(g.S.velocity)

## Each container is pulled by its nose and keeps going the way it was: that is
## the swing.
func _tow(dt: float):
	var hook := _hook()
	if not sim.is_empty() and (sim[0].p as Vector2).distance_to(hook) > 700.0:
		_line_up()              # lightspeed, a gate, a dock: it was never off the chain
		return
	var reach := LEAD
	var back_to := -Vector2.from_angle(float(g.S.facing))
	for s in sim:
		var was: Vector2 = s.p
		s.p += (s.v as Vector2) * dt
		var nose: Vector2 = s.p + Vector2.from_angle(float(s.a)) * LEN * 0.5
		var gap: Vector2 = hook - nose
		if gap.length() > reach:
			nose = hook - gap.normalized() * reach
		var into := (nose - hook).dot(back_to)      # never up against the one ahead
		if into < reach * 0.5:
			nose += back_to * (reach * 0.5 - into)
		var back: Vector2 = nose - (s.p as Vector2)
		s.a = lerp_angle(float(s.a), back.angle(), minf(1.0, dt * 9.0)) if back.length() > 1.0 else float(s.a)
		s.p = nose - Vector2.from_angle(float(s.a)) * LEN * 0.5
		if dt > 0.0:
			# the end of a whip goes faster than the hand, but not by this much
			s.v = (((s.p as Vector2) - was) / dt * exp(-0.35 * dt)).limit_length(maxf(140.0, Vector2(g.S.velocity).length() * 1.35))
			var side := Vector2.from_angle(float(s.a)).orthogonal()     # its small jets steady it
			s.v -= side * (s.v as Vector2).dot(side) * (1.0 - exp(-STEADY * dt))
		s.c.p = s.p
		back_to = -Vector2.from_angle(float(s.a))
		hook = s.p + back_to * LEN * 0.5
		reach = CHAIN

func tail() -> Vector2:
	if sim.is_empty():
		return _hook()
	var s: Dictionary = sim.back()
	return (s.p as Vector2) - Vector2.from_angle(float(s.a)) * LEN * 0.5

## Containers cut off drift, and hook up again when the tail comes by.
func _loose(o: Dictionary, wi: int, dt: float):
	for c in cars(o, "loose"):
		c.p = (c.p as Vector2) + Vector2(c.get("v", Vector2.ZERO)) * dt
		c.v = Vector2(c.get("v", Vector2.ZERO)) * exp(-0.5 * dt)
		if float(c.get("free", 0.0)) > 0.0:
			c.free = float(c.free) - dt
			continue
		if c.has("by"):         # the pirate that cut it off has a line on it
			if pirates(o, wi).any(func(s): return int(s.id) == int(c.by)):
				continue
			c.erase("by")
		if (c.p as Vector2).distance_to(tail()) < HOOK_R + (LEN if sim.is_empty() else 0.0):
			c.st = "on"
			sim.append({"c": c, "p": c.p, "v": Vector2(g.S.velocity), "a": (tail() - (c.p as Vector2)).angle()})
			g.audio.play("clamp", c.p, -2.0)
			g.float_text(c.p, "HOOKED UP", GOOD)

# --------------------------------------------------------------------- pirates

func pirates(o: Dictionary, wi: int) -> Array:
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(s): return int(s.get("frt", -1)) == int(o.id) and float(s.hp) > 0.0 and not s.get("disabled", false))

func _raid(o: Dictionary, wi: int, pos: Vector2, dt: float):
	cuts.clear()
	if g.lightspeed.busy() or g.gates.busy() or g.scenes.in_mode() or g.combat.flag_down():
		return
	var tier := clampi(int(o.get("tier", 0)), 0, 4)
	o.clock = float(o.get("clock", 0.0)) + dt
	if int(o.waves) < WAVES[tier] and float(o.clock) > FIRST + EVERY * int(o.waves) and not (wi == int(o.to) and pos.distance_to(yard(wi)) < 500.0):
		o.waves = int(o.waves) + 1
		_spawn(o, wi, tier)
	for s in pirates(o, wi):
		if s.get("cutter", false) and not g.abilities.emp_locked(s):
			_cutter(o, wi, s, dt)

func _spawn(o: Dictionary, wi: int, tier: int):
	var a := randf() * TAU
	var n: int = PARTY[tier]
	for i in range(n):
		var cut := i < (1 if tier < 2 else 2)
		var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, "rust", "gunship" if cut else ["fighter", "fighter", "corvette"][i % 3], (g.S.player as Vector2) + Vector2.from_angle(a + 0.35 * i) * 820.0), tier, false)
		s.crew = "pirate"
		s.frt = int(o.id)
		s.aggro = true
		if cut:
			s.cutter = true
			s.scripted = true
			s.t_cut = 0.0
	if not g.smoke:
		g.combat.alert("Pirates, after your containers. Shoot the one at the chain first", BAD, true, "They want the train")

func _cutter(o: Dictionary, wi: int, s: Dictionary, dt: float):
	# one it has cut off is its own business until it is made fast
	var prize: Array = cars(o, "loose").filter(func(c): return int(c.get("by", -1)) == int(s.id))
	if not prize.is_empty():
		var c: Dictionary = prize[0]
		if g.combat.fly(s, c.p, dt, 1.2) or (s.p as Vector2).distance_to(c.p) < 45.0:
			s.t_cut = float(s.t_cut) + dt
			if float(s.t_cut) > GRAB_T:
				c.st = "gone"
				(g.S.worlds[wi].warships as Array).erase(s)
				g.notify("A pirate made off with a container: %d left" % (cars(o).size() + cars(o, "loose").size()), BAD)
		return
	if sim.is_empty():
		s.scripted = false
		return
	var last: Dictionary = sim.back()
	var b := Vector2.from_angle(float(last.a))
	var joint: Vector2 = (last.p as Vector2) + b * (LEN * 0.5 + CHAIN * 0.5)
	var side := b.orthogonal() * (1.0 if int(s.id) % 2 == 0 else -1.0)
	var spot := joint + side * 62.0
	if (s.p as Vector2).distance_to(joint) > CUT_R:
		s.t_cut = maxf(0.0, float(s.t_cut) - dt)
		g.combat.fly(s, spot, dt, 1.0 + clampf((s.p as Vector2).distance_to(spot) / 260.0, 0.0, 2.2))
		return
	g.combat.fly(s, spot, dt, 2.4)
	s.a = (joint - (s.p as Vector2)).angle()
	s.t_cut = float(s.t_cut) + dt
	cuts.append([s.p, joint, float(s.t_cut) / CUT_T])
	if float(s.t_cut) >= CUT_T:
		s.t_cut = 0.0
		cut_last(int(s.id))

## The last container comes off the chain.
func cut_last(by := -1):
	if sim.is_empty():
		return
	var s: Dictionary = sim.pop_back()
	var c: Dictionary = s.c
	c.st = "loose"
	c.p = s.p
	c.a = s.a
	c.v = Vector2(s.v) * 0.25
	c.free = 1.5
	if by >= 0:
		c.by = by
	g.fx_spark(s.p, GOLD, 1.4)
	g.audio.play("rock_creak", s.p, 0.0, 1.3)
	if not g.smoke:
		g.notify("Container cut loose! Stop the pirate, then swing the train past it to hook it up", BAD)

# --------------------------------------------------------------------- escorts

func escort_fee(o: Dictionary) -> float:
	return g.pay.tidy(float(o.per) * can_take(o) * ESC_FEE)

## The offer in the yard, for the interact key (flight/interact.gd).
func interact() -> Dictionary:
	for o in g.S.contracts.active:
		if mine(o) and not o.get("left", false) and not o.has("esc") and int(o.from) == int(g.S.current) and (g.S.player as Vector2).distance_to(o.site) < LOAD_R + 120.0:
			var fee := escort_fee(o)
			return {"kind": "escort", "text": "Hire two fighters to fly along: %s CR" % g.fmt(fee), "short": "ESCORT", "pos": null,
				"held": "" if float(g.S.credits) >= fee else "Not enough credits", "run": func(): return hire(o)}
	return {}

func hire(o: Dictionary) -> bool:
	var fee := escort_fee(o)
	if o.has("esc") or float(g.S.credits) < fee:
		return false
	g.S.credits = float(g.S.credits) - fee
	o.esc = ESCORTS
	_escort_ships(o, int(g.S.current))
	g.notify("Two fighters are with you as far as %s" % _name(int(o.to)), GOOD)
	return true

func escorts(o: Dictionary, wi: int) -> Array:
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(s): return int(s.get("ally_job", -1)) == int(o.id))

func _escort_ships(o: Dictionary, wi: int):
	for k in range(escorts(o, wi).size(), int(o.get("esc", 0))):
		var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, "you", "interceptor", (g.S.player as Vector2) + Vector2(-80, 70 if k % 2 == 0 else -70)), int(o.get("tier", 0)), false)
		s.ally_job = int(o.id)       # merc.gd step_wing() flies them
		s.scripted = true
		s.from = "ally"

## Out of planet wi: its pirates give up, and the hired ships come along.
func _leave(o: Dictionary, wi: int):
	if wi < 0 or not g.jobs.world_ok(wi):
		return
	if o.has("esc"):
		o.esc = escorts(o, wi).size()
	var w: Array = g.S.worlds[wi].get("warships", [])
	for s in w.duplicate():
		if int(s.get("ally_job", -1)) == int(o.id) or int(s.get("frt", -1)) == int(o.id):
			w.erase(s)

# ------------------------------------------------------------------------ ends

func _deliver(o: Dictionary):
	var n := cars(o).size()
	o.got = n
	o.reward.credits = float(o.per) * n
	var st: Dictionary = g.S.stats
	st["containers"] = int(st.get("containers", 0)) + n
	var all: int = o.cars.size()
	g.notify("%d of %d containers delivered" % [n, all] if n < all else "The whole train delivered: %d containers" % n, GOOD)
	g.economy.complete(o)

## The charter is over, one way or another (economy.complete, jobs.on_abandon).
func cleanup(o: Dictionary):
	_leave(o, int(g.S.current))
	if sim_id == int(o.id):
		clear()

## Your ship was lost: so is what it towed.
func on_ship_lost():
	var o := towing()
	if not o.is_empty():
		g.jobs.fail(o, "the train was lost with your ship")

func target(o: Dictionary) -> Dictionary:
	if not o.get("left", false):
		return {"planet": int(o.from), "p": o.site, "label": "FREIGHT YARD"}
	var l := cars(o, "loose")
	if not l.is_empty() and sim_wi == int(g.S.current):
		return {"planet": sim_wi, "p": l[0].p, "label": "LOOSE CONTAINER"}
	return {"planet": int(o.to), "p": o.site, "label": "DROP OFF: %d OF %d" % [cars(o).size(), o.cars.size()]}

func progress(o: Dictionary) -> float:
	return 0.5 if o.get("left", false) else 0.0

## briefing.objectives(): [text, done] in order.
func steps(o: Dictionary, _here: bool, _go: String) -> Array:
	var left: bool = o.get("left", false)
	var n := cars(o).size()
	return [["Hook up %d containers at %s" % [(o.cars as Array).size() if o.has("cars") else can_take(o), _name(int(o.from))], left],
		["Tow them to %s%s" % [_name(int(o.to)), "  %d of %d still on" % [n, o.cars.size()] if left else ""], false]]

# --------------------------------------------------------------------- drawing

func _box(v, c: Dictionary, p: Vector2, a: float):
	v.put("vx_fr_box_" + str(c.k), p, a, 1.0, Color(0, 0, 0, 1), 3.0, p.y)

func draw_voxel(v, wi: int):
	var d = g.drawer
	for o in g.S.contracts.active:
		if not mine(o):
			continue
		for e in [int(o.from), int(o.to)]:
			var y := yard(e)
			if e == wi and d.visible(y, 260.0) and not d.behind(y):
				v.put("vx_fr_yard", y, 0.0, 1.3, Color(0, 0, 0, 1), -14.0, y.y - 160.0)
				v.add_light(y + Vector2(-60, 0), 40.0, 230.0, Color("#ffe0b0"), 0.9)
		for c in o.get("cars", []):
			if (str(c.st) == "wait" and wi == int(o.from)) or (str(c.st) == "loose" and wi == sim_wi):
				if d.visible(c.p, 60.0) and not d.behind(c.p):
					_box(v, c, c.p, float(c.get("a", 0.0)))
	if sim.is_empty() or sim_wi != wi:
		return
	var hook := _hook()
	for s in sim:
		var b := Vector2.from_angle(float(s.a)) * LEN * 0.5
		E.chain(v, hook, (s.p as Vector2) + b, Color("#c9ced6"), 8.0)
		_box(v, s.c, s.p, float(s.a))
		hook = (s.p as Vector2) - b
	for k in cuts:
		E.beam(v, k[0], k[1], v.energy(Color("#ff7a3a")), float(g.time), 5.0, 10.0)
		v.add_light(k[1], 12.0, 70.0, Color("#ffb060"), 1.2 + 0.6 * sin(float(g.time) * 30.0))
		if randf() < 0.3:
			g.fx_spark(k[1], GOLD, 0.7)

## The ring to stop in, and how far a chain is cut.
func draw_marks(ci: CanvasItem, wi: int):
	for o in g.S.contracts.active:
		if not mine(o):
			continue
		var left: bool = o.get("left", false)
		if wi == int(o.to if left else o.from):
			ci.draw_arc(o.site, DROP_R if left else LOAD_R, 0, TAU, 80, Color(COL, 0.35), 2.0)
	for k in cuts:
		var p: Vector2 = k[1]
		ci.draw_arc(p, 30.0, 0, TAU, 40, Color(BAD, 0.3), 4.0)
		ci.draw_arc(p, 30.0, -PI / 2, -PI / 2 + TAU * float(k[2]), 40, BAD, 4.0)
