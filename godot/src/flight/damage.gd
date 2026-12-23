extends RefCounted
## Ship damage model (v0.24, ticket #107).
##
##  * Visible damage: as the hull wears down your ship trails smoke, throws
##    sparks and embers, its nav lamps flicker and soot builds up on the
##    plating; a badly hit engine bay sputters. voxel_world.gd calls the
##    draw_* hooks; the particles here are the ship's own (smoke draws over
##    the hull, sparks in the additive layer).
##  * Component failures: a subsystem at 0 fails outright instead of working
##    at 40% (pilot.sub_factor):
##      engines  limp mode: 35% thrust, no boost
##      weapons  the fixed guns are offline (turrets keep their own crews)
##      shields  no recharge
##      power    brownouts: engines, guns and shields cut out in bursts
##  * Structural damage ("scar"): part of every hit that reaches the hull is
##    structural. The hull's slow self-repair in flight stops short of it, so
##    that damage stays with the ship until it is repaired.
##  * Repairs in person: docked in the hangar, each damaged subsystem shows as
##    a sparking panel in your ship and structural damage as one or two hull
##    breaches. E fixes one for 60% of its share of the station bill
##    (pilot.repair_cost); the station's full repair still works.
##  * Collisions (v0.28): hitting a rock, a station or another ship hurts in
##    proportion to how fast you were closing on it (crash_damage). Docking
##    nudges and slow scrapes while mining do nothing; a cruise-speed knock
##    mostly lands on the shields; a boosted head-on crash is serious. It
##    goes through pilot.take_hit like gunfire, so shields, hull, structural
##    damage and subsystem failures all apply.
##
##  * Wounds: structural damage is holes torn where the shots landed
##    (art/hull_marks.gd cuts them into the hull's own voxels). Each holds a
##    share of the scar: a hit on or by one makes it bigger, one elsewhere
##    opens another, up to MAX_WOUNDS. They vent air, then smoke and burn
##    while the hull is low. Mended in space (your own hands, repair in a
##    fleet battle) a wound gets a riveted plate; a station yard or your base
##    makes the hull like new.
##
## State: S.damage (store): {"scar": 0..SCAR_MAX, "wounds": [{x, y, k, s, t,
## c, p}]} (hull_marks.gd; c = its share of the scar). Repairs in progress
## and particles are runtime only.

const HullMarks := preload("res://src/art/hull_marks.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")

var g
var store_key := "damage"

const SCAR_SHARE := 0.35        # share of hull damage that is structural
const SCAR_MAX := 0.6           # the hull always flies back up to 40%
const HULL_PRICE := 1000.0      # CR to repair a fully scarred hull (station rate)
const SUB_PRICE := 400.0        # CR per fully wrecked subsystem (pilot.repair_cost)
const LIMP := 0.35              # engines failed: thrust share
const FIX_SHARE := 0.6          # fixing it yourself costs this share of the station price
const FIX_TIME := 2.5           # seconds per repair spot
const SPOT_R := 20.0            # how close you stand to work on a spot
const BREACH_TWO := 0.15        # structural damage past this shows two breaches
const MAX_PUFFS := 220
const MAX_WOUNDS := 8
const WOUND_FULL := SCAR_MAX / 8.0      # scar that makes a wound as big as they get
const WOUND_MIN := 0.012        # scar it takes to tear a new one
const PLATE_PRICE := 60.0       # CR a yard asks to swap a field plate for new plating
const VENT_T := 7.0             # seconds air streams out of a new hole

## Repair spots fore to aft: each subsystem has one, the hull up to two.
const SPOT_ORDER := ["power", "weapons", "hull0", "shields", "hull1", "engines"]
const SPOT_NAMES := {"power": "power core", "weapons": "gun feeds", "shields": "shield emitter", "engines": "engine bay"}

var puffs: Array = []           # {p, v, life, max, s, k: 0 smoke, 1 spark, 2 ember}
var smoke_t := 0.0
var spark_t := 0.0
var fixing := {}                # {id, t}: the repair you are working on
var rng := RandomNumberGenerator.new()
var marks                       # art/hull_marks.gd
var pend := 0.0                 # scar from hits too light to tear a hole yet

func _init(game):
	g = game
	rng.seed = 4407
	marks = HullMarks.new(game)

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"scar": 0.0, "wounds": []}

func store_migrate(s: Dictionary, _from_version: int):
	var d = s.get(store_key)
	if d is Dictionary:
		d.scar = clampf(float(d.get("scar", 0.0)), 0.0, SCAR_MAX)
		var keep: Array = []
		for w in (d.wounds if d.get("wounds") is Array else []):
			if w is Dictionary and w.has_all(["x", "y", "k", "s", "t", "c", "p"]) and keep.size() < MAX_WOUNDS:
				w.s = int(w.s)
				keep.append(w)
		d.wounds = keep

func st() -> Dictionary:
	return g.stores.section(self)

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) == "player":
		st().scar = 0.0
		wounds().clear()
		pend = 0.0
		fixing = {}

# --------------------------------------------------------------- failures

func sub(k: String) -> float:
	return float(g.pilot.sub(k)) if g.get("pilot") != null else 1.0

## A subsystem at zero has failed outright.
func failed(k: String) -> bool:
	return sub(k) <= 0.001

## A failed power core browns the ship out in bursts: about a third of the
## time engines, guns and shields all cut out.
func power_cut() -> bool:
	return failed("power") and cut_phase(float(g.time))

static func cut_phase(t: float) -> bool:
	var c := fmod(t, 3.4)
	return c < 0.75 or (c > 1.9 and c < 2.25)

func engines_limp() -> bool:
	return failed("engines") or power_cut()

func guns_offline() -> bool:
	return failed("weapons") or power_cut()

func shields_offline() -> bool:
	return failed("shields") or power_cut()

func boost_ok() -> bool:
	return not engines_limp()

## Thrust share left to the engines (pilot.engine_mult).
func engine_k() -> float:
	return LIMP if engines_limp() else 1.0

## Short HUD warnings, one per failed system.
func failures() -> Array:
	var out: Array = []
	if failed("engines"):
		out.append("ENGINES FAILED  •  limp mode, no boost")
	if failed("weapons"):
		out.append("GUNS OFFLINE")
	if failed("shields"):
		out.append("SHIELDS FAILED  •  no recharge")
	if failed("power"):
		out.append("POWER FAILING  •  brownouts")
	return out

# --------------------------------------------------------------- the hull

func scar() -> float:
	return float(st().get("scar", 0.0))

## Highest the hull repairs itself to in flight.
func hull_cap() -> float:
	return g.combat.flag_max() * (1.0 - scar())

## Hit past the shields: part of it is structural. Sparks fly either way.
func on_hull_hit(amt: float, from := Vector2.INF):
	var mx: float = g.combat.flag_max()
	if amt <= 0.0 or mx <= 0.0:
		return
	var was := scar()
	sync()
	st().scar = minf(SCAR_MAX, was + amt * SCAR_SHARE / mx)
	pend += scar() - was
	if pend >= WOUND_MIN:
		tear(pend, from)
		pend = 0.0
	if g.get("smoke") != true:
		var p: Vector2 = g.S.player
		for i in range(clampi(int(amt / 6.0), 2, 10)):
			_puff(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 9.0), Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 170.0), rng.randf_range(0.15, 0.4), 1.4, 1)

## Station price of the structural damage.
func hull_cost() -> float:
	return scar() * HULL_PRICE * g.pay.cost_mult()

## Station price of one subsystem's damage.
func sub_cost(k: String) -> float:
	return (1.0 - clampf(sub(k), 0.0, 1.0)) * SUB_PRICE * g.pay.cost_mult()

func hull_frac() -> float:
	return clampf(g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()), 0.0, 1.0)

## How battered the ship looks, 0 (fine) to 1 (falling apart): it starts to
## show below 80% hull.
func wear() -> float:
	if g.get("combat") == null or g.combat.flag_down():
		return 0.0
	return clampf((0.8 - hull_frac()) / 0.65, 0.0, 1.0)

## Station repairs clear the structural damage too (pilot.repair_all).
func repaired():
	st().scar = 0.0
	wounds().clear()
	pend = 0.0

# ---------------------------------------------------------------- wounds

func wounds() -> Array:
	var d := st()
	if not (d.get("wounds") is Array):
		d.wounds = []
	return d.wounds

func open_wounds() -> Array:
	return wounds().filter(func(w): return not w.p)

## Station price of swapping the plates you welded on for new plating.
func plate_cost() -> float:
	return (wounds().size() - open_wounds().size()) * PLATE_PRICE * g.pay.cost_mult()

## A hit worth `share` of scar lands: from is where it came from (a world
## position; INF: anywhere). It opens a new hole there or tears an old one.
func tear(share: float, from := Vector2.INF):
	var way := Vector2.from_angle(rng.randf() * TAU)
	if from != Vector2.INF and from.distance_to(g.S.player) > 0.1:
		way = (from - (g.S.player as Vector2)).rotated(-float(g.S.facing))
	var side := rng.randf_range(-1.0, 1.0)
	var at := Vector2.ZERO
	var body := body_name()
	if body != "" and marks.ready(body):
		at = HullMarks.entry(marks.src[body], way, side, rng.randf_range(0.2, 0.6))
	else:
		at = (way.normalized() * 0.6 + way.normalized().orthogonal() * side * 0.4).limit_length(0.9)
	var list := wounds()
	var best = null
	var bd := 0.3
	for w in list:
		var d := Vector2(float(w.x), float(w.y)).distance_to(at)
		if d < bd:
			bd = d
			best = w
	if best == null and list.size() >= MAX_WOUNDS:
		bd = INF
		for w in list:                       # nowhere left whole: the nearest one takes it
			var d2 := Vector2(float(w.x), float(w.y)).distance_to(at)
			if d2 < bd:
				bd = d2
				best = w
	if best == null:
		best = {"x": at.x, "y": at.y, "k": 0.0, "s": rng.randi() % 100000, "t": 0.0, "c": 0.0, "p": false}
		list.append(best)
	elif best.p:
		best.p = false                       # the plate is blown off
		best.c = 0.0
	best.c = float(best.c) + share
	best.k = clampf(maxf(float(best.k), float(best.c) / WOUND_FULL), 0.0, 1.0)
	best.t = 0.0

## Keep the wounds' shares in step with the scar, which others change too
## (a repair in battle, a hull worn down by the Crucible, an old save).
func sync():
	var sum := 0.0
	for w in wounds():
		if not w.p:
			sum += float(w.c)
	var off := scar() - pend - sum
	if off > WOUND_MIN:
		while off > 0.001:
			var n := minf(off, WOUND_FULL)
			tear(n)
			off -= n
	elif off < -0.0005:
		pend = maxf(0.0, minf(pend, scar()))
		off = -off
		var list := wounds()
		for i in range(list.size() - 1, -1, -1):
			var w: Dictionary = list[i]
			if w.p or off <= 0.0:
				continue
			var n2 := minf(off, float(w.c))
			w.c = float(w.c) - n2
			off -= n2
			if float(w.c) <= 0.0005:
				w.p = true                   # a plate goes over it
				w.c = 0.0

## The model your hull is drawn from ("" with nothing to draw it).
func body_name() -> String:
	if g.get("vworld") == null or g.vworld == null or not g.vworld.has_hull():
		return ""
	return g.vworld.fit.parts.body_of(g.vworld.layer, g.vworld.hull_name())

## Open wounds in the world, where they show on screen: [place, wound, how wide].
func wound_spots() -> Array:
	var out: Array = []
	var body := body_name()
	if body == "":
		return out
	var sc: float = g.vworld.hull_scale()
	for w in wounds():
		if not w.p:
			var q: Vector3 = marks.spot(body, w) * sc
			var up: float = (q.z - 9.0) * g.vworld.layer.view_tan      # the effects draw 9 above the plane
			out.append([(g.S.player as Vector2) + Vector2(q.x, q.y).rotated(float(g.S.facing)) - Vector2(0, up), w, marks.width(body, w) * sc])
	return out

# ------------------------------------------------------------- collisions

const CRASH_SAFE := 70.0        # closing speed below this does no harm
const CRASH_LETHAL := 400.0     # closing speed that costs a whole hull's worth...
const CRASH_TOP_K := 1.9        # ...or this times your cruise speed, if faster
const CRASH_MAX := 1.6          # cap, in hulls
const CRASH_KILL_K := 1.2       # only a crash faster than this times cruise can destroy the ship
var crash_lethal := false       # set for the crash being applied (pilot.take_hit)

## Share of the ship's full hull (before shields) a crash at closing speed
## `into` costs: nothing up to CRASH_SAFE, then rising with the square of
## the excess. The lethal speed scales with your ship's cruise speed so fast
## hulls aren't punished just for flying at cruise. Starter (cruise 200):
## 100 -> 1%, 200 -> 16%, boosted 360 -> 77%.
func crash_frac(into: float, top: float) -> float:
	if into <= CRASH_SAFE:
		return 0.0
	var lethal := maxf(CRASH_LETHAL, top * CRASH_TOP_K)
	var x := (into - CRASH_SAFE) / (lethal - CRASH_SAFE)
	return minf(CRASH_MAX, x * x)

## Apply a crash: `k` scales it (small rocks, ship sizes), `at` is the
## contact point (picks the shield face). Returns the damage dealt.
func crash(into: float, k: float, at: Vector2) -> float:
	if g.combat.flag_down():
		return 0.0
	if g.get("guided") != null and g.guided.active():
		k *= 0.2                # still learning: bumps in the tutorial are only bumps
	var amt: float = crash_frac(into, float(g.ship.st.top)) * k * g.combat.flag_max()
	if amt < 0.5:
		return 0.0
	# cruise-speed knocks always leave the ship 1 hull; boosted crashes can kill
	crash_lethal = into > float(g.ship.st.top) * CRASH_KILL_K
	g.pilot.take_hit(amt, at, "collision", true)
	crash_lethal = false
	var mx: float = g.combat.flag_max()
	if amt > mx * 0.12 and not g.combat.flag_down():
		g.notify("Hard impact: hull %d%%" % roundi(hull_frac() * 100.0), Color("#ff9a4a"))
	return amt

## Real plating in place of wounds until only `after` of scar is left open.
func _mend_like_new(after: float):
	var list := wounds()
	var sum := 0.0
	for w in open_wounds():
		sum += float(w.c)
	for i in range(list.size() - 1, -1, -1):
		if list[i].p or after <= 0.0:
			list.remove_at(i)
		elif sum - float(list[i].c) >= after - 0.0005:
			sum -= float(list[i].c)
			list.remove_at(i)
	pend = 0.0

# ----------------------------------------------------------- repair spots

func breaches() -> int:
	var sc := scar()
	if sc <= 0.004:
		return 0
	return 2 if sc > BREACH_TWO else 1

## What needs fixing: [{id, key, kind ("panel" / "breach"), name, share}],
## share = its part of the station bill.
func spots() -> Array:
	var out: Array = []
	var nb := breaches()
	for id in SPOT_ORDER:
		if str(id).begins_with("hull"):
			if int(str(id).substr(4)) < nb:
				out.append({"id": id, "key": "hull", "kind": "breach", "name": "hull breach", "share": hull_cost() / float(nb)})
		elif sub(id) < 0.995:
			out.append({"id": id, "key": id, "kind": "panel", "name": SPOT_NAMES[id], "share": sub_cost(id)})
	return out

func fix_cost(spot: Dictionary) -> float:
	return maxf(1.0, roundf(float(spot.share) * FIX_SHARE))

func spot_by_id(id: String) -> Dictionary:
	for s in spots():
		if str(s.id) == id:
			return s
	return {}

## Where each spot sits in a ship's interior (ShipLayout): down the centre
## aisle, fore (power under the helm) to aft (the engine bay by the ramp),
## nudged either side of the aisle so close spots don't stack.
func spot_pos(layout, id: String) -> Vector2:
	var i := SPOT_ORDER.find(id)
	var b0: int = maxi(0, layout.first_row("bridge"))
	var r0 := float(b0) + 2.0
	var r1 := float(layout.deck) - 1.2
	if r1 - r0 < 1.0:
		r0 = maxf(float(b0) + 1.6, r1 - 1.0)
	var r := r0 + (float(i) + 0.5) * (r1 - r0) / float(SPOT_ORDER.size())
	# keep clear of the bulkhead hatches on the row lines
	var off := r - roundf(r)
	if absf(off) < 0.3:
		r = roundf(r) + (0.3 if off >= 0.0 else -0.3)
	var dx := -0.28 if i % 2 == 0 else 0.28
	return layout.tile(layout.cc + dx, r)

func layout_spots(layout) -> Array:
	var out: Array = []
	if layout == null:
		return out
	for s in spots():
		s.p = spot_pos(layout, str(s.id))
		s.cost = fix_cost(s)
		out.append(s)
	return out

## The spot you're standing at, as a hangar "near" entry, or null.
func near_spot(layout, p: Vector2):
	var best = null
	var bd := SPOT_R
	for s in layout_spots(layout):
		var d: float = p.distance_to(s.p)
		if d < bd:
			bd = d
			best = s
	if best == null:
		return null
	return {"kind": "repair", "id": best.id, "p": best.p, "cost": best.cost,
		"label": g.controls.fill("{interact} Repair the %s: %s CR" % [str(best.name), g.fmt(float(best.cost))])}

func busy() -> bool:
	return not fixing.is_empty()

## Start working on a spot (checks you can pay; pays when the work is done).
func start_fix(id: String) -> bool:
	var s := spot_by_id(id)
	if s.is_empty() or busy():
		return false
	if float(g.S.credits) < fix_cost(s):
		g.notify("Not enough credits for the parts (%s CR)" % g.fmt(fix_cost(s)), Color("#ff8a4a"))
		return false
	fixing = {"id": id, "t": 0.0}
	g.audio.play("clamp", Vector2.ZERO, -6.0)
	return true

## The holes cool and run out of air.
func _age(dt: float):
	for w in wounds():
		w.t = minf(float(w.t) + dt, 1000.0)

## Work on the current repair; true on the frame it finishes.
func step_fix(dt: float) -> bool:
	_age(dt)
	if fixing.is_empty():
		return false
	fixing.t = float(fixing.t) + dt
	if float(fixing.t) < FIX_TIME:
		return false
	var id := str(fixing.id)
	fixing = {}
	return fix(id)

func fix_progress() -> float:
	return clampf(float(fixing.get("t", 0.0)) / FIX_TIME, 0.0, 1.0) if busy() else 0.0

## Pay for and apply one repair spot.
func fix(id: String) -> bool:
	var s := spot_by_id(id)
	if s.is_empty():
		return false
	var c := fix_cost(s)
	if float(g.S.credits) < c:
		g.notify("Not enough credits for the parts (%s CR)" % g.fmt(c), Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - c
	if str(s.key) == "hull":
		var before := scar()
		var after := 0.0 if breaches() <= 1 else before * 0.5
		st().scar = after
		if g.get("aboard") == null or not g.aboard.active():
			_mend_like_new(after)     # in a hangar the plating is replaced
		sync()
		var mx: float = g.combat.flag_max()
		g.S.flag_hp = minf(mx * (1.0 - after), g.combat.flag_hp() + (before - after) * mx)
	else:
		g.pilot.st().sub[str(s.key)] = 1.0
	g.notify("Repaired the %s: -%s CR" % [str(s.name), g.fmt(c)], Color("#8fe07a"))
	g.audio.play("upgrade", Vector2.ZERO, -4.0)
	return true

# ---------------------------------------------------------------- effects

func _puff(p: Vector2, v: Vector2, life: float, s: float, k: int):
	if g.settings.get("motion", false) and k == 0 and rng.randf() < 0.5:
		return
	if puffs.size() >= MAX_PUFFS:
		puffs.remove_at(0)
	puffs.append({"p": p, "v": v, "life": life, "max": life, "s": s, "k": k})

## Hull-local damage points (fractions of the hull's half length / beam).
const HOT := [Vector2(-0.35, 0.3), Vector2(0.1, -0.35), Vector2(-0.6, -0.15), Vector2(0.35, 0.2)]

func half_size() -> Vector2:
	if g.get("vworld") != null and g.vworld != null and g.vworld.has_hull():
		return g.vworld.layer.size_of(g.vworld.hull_name()) * g.vworld.hull_scale() * 0.5
	return Vector2(14, 9)

func hot_points() -> Array:
	var out: Array = wound_spots().map(func(q): return q[0])
	if not out.is_empty():
		return out
	var hs := half_size()
	var a := float(g.S.facing)
	var n := clampi(int(ceil(wear() * HOT.size())), 0, HOT.size())
	for i in range(n):
		out.append((g.S.player as Vector2) + (HOT[i] * hs).rotated(a))
	return out

## Engines stutter while the engine bay is badly damaged (or failed, or the
## power is cutting out): 1 = steady, down to 0.05 when it coughs.
func sputter() -> float:
	var e := sub("engines")
	if e >= 0.35 and not power_cut():
		return 1.0
	var t := float(g.time)
	var n := sin(t * 23.0) + sin(t * 37.7 + 1.3) + sin(t * 5.1)
	var bad := 1.0 - clampf(e / 0.35, 0.0, 1.0)
	if power_cut() or n > 1.6 - bad * 1.4:
		return 0.05
	return LIMP + (1.0 - LIMP) * (1.0 - bad) if failed("engines") else 1.0

## Nav lamp i: 1 lit, down to 0 when it flickers out.
func lamp_k(i: int) -> float:
	var w := wear()
	if power_cut():
		return 0.0
	if w <= 0.2 and not failed("power"):
		return 1.0
	var t := float(g.time) * 9.0 + float(i) * 3.7
	var n := sin(t) * sin(t * 2.3 + 0.7)
	return 0.0 if n > 0.8 - w * 0.9 else 1.0

## Per frame (game.sim_step): emit and move the ship's damage particles.
func step(dt: float):
	sync()
	marks.step()
	_age(dt)
	if g.get("smoke") == true:
		puffs.clear()
		return
	var w := wear()
	var p: Vector2 = g.S.player
	var vel: Vector2 = g.S.velocity
	if w > 0.0 and not g.combat.flag_down():
		var pts := hot_points()
		smoke_t -= dt
		if smoke_t <= 0.0 and not pts.is_empty():
			smoke_t = lerpf(0.12, 0.03, w)
			var q: Vector2 = pts[rng.randi() % pts.size()]
			var dark := Color(0.36, 0.35, 0.38) if w > 0.5 else Color(0.55, 0.54, 0.58)
			_puff(q, vel * 0.25 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 14.0), rng.randf_range(1.0, 2.0) * (0.7 + w * 0.6), rng.randf_range(2.5, 4.5) * (0.8 + w), 0)
			puffs.back().col = dark
		spark_t -= dt
		if spark_t <= 0.0 and not pts.is_empty():
			spark_t = rng.randf_range(0.25, 1.1) * lerpf(1.6, 0.5, w)
			var sq: Vector2 = pts[rng.randi() % pts.size()]
			for i in range(rng.randi_range(2, 5)):
				_puff(sq, vel + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 140.0), rng.randf_range(0.12, 0.35), 1.2, 1)
			if w > 0.55:
				_puff(sq, vel * 0.6 + Vector2.from_angle(rng.randf() * TAU) * 10.0, rng.randf_range(0.3, 0.7), 2.2, 2)
	# a coughing engine spits soot
	if sputter() < 0.1 and g.get("vworld") != null and g.vworld != null and g.vworld.has_hull() and rng.randf() < 0.5:
		var back := Vector2.from_angle(float(g.S.facing) + PI)
		for e in g.vworld.layer.anchor(g.vworld.hull_name(), "engine", p, float(g.S.facing), g.vworld.hull_scale()):
			_puff(e + back * 4.0, vel * 0.5 + back * rng.randf_range(20.0, 50.0), rng.randf_range(0.5, 0.9), 2.5, 0)
			puffs.back().col = Color(0.1, 0.1, 0.11)
	var i := puffs.size() - 1
	while i >= 0:
		var pf: Dictionary = puffs[i]
		pf.life = float(pf.life) - dt
		if float(pf.life) <= 0.0:
			puffs.remove_at(i)
		else:
			pf.p = (pf.p as Vector2) + (pf.v as Vector2) * dt
			pf.v = (pf.v as Vector2) * exp(-(1.2 if int(pf.k) == 0 else 3.0) * dt)
		i -= 1

## Voxel layer (after the hull): fires light the plating from inside.
func draw_voxel(v):
	var w := wear()
	if not g.combat.flag_down():
		var holes := wound_spots()
		g.strikes.damage(v, puffs, holes.map(func(q): return q[0]) if not holes.is_empty() else hot_points(), w, holes.map(func(q): return q[2]))
		if g.strikes.on():
			_vent(v)
	if w <= 0.35:
		return
	var t := float(g.time)
	var k := 0
	for q in hot_points():
		var fl := 0.55 + 0.45 * sin(t * (17.0 + k * 5.0) + k)
		v.add_light(q, 8.0, 26.0 + 20.0 * w, Color(1.0, 0.45, 0.15), fl * w * 1.4)
		k += 1

## Air streaming out of new holes, thinning as the compartment empties.
func _vent(v):
	var me: Vector2 = g.S.player
	var i := 0
	for q in wound_spots():
		var t := float(q[1].t)
		i += 1
		if t >= VENT_T:
			continue
		var out: Vector2 = (q[0] as Vector2) - me
		var a := out.angle() if out.length() > 2.0 else float(g.S.facing) + PI
		var k: float = float(q[2]) / 26.0 * (1.0 - t / VENT_T)
		if k > 0.08:
			v.put("vx_fx_vent_%d" % (2 + posmod(int(float(g.time) * 12.0) + i, 3)), (q[0] as Vector2) + Vector2.from_angle(a) * 22.0 * k, a, k, Color(0, 0, 0, 1), 9.0, me.y + 41.0)

## Normal-blend overlay just above the hull: soot on the plating and the
## smoke trail (dark smoke can't be drawn in the additive layer).
func draw_over(ci: CanvasItem, vw):
	var w := wear()
	if w > 0.0 and vw.has_hull() and not g.combat.flag_down() and not marks.shown(body_name()):
		var hs := half_size()
		var a := float(g.S.facing)
		var tex: Texture2D = vw.disc_tex()
		for j in range(SOOT.size()):
			var s: Vector3 = SOOT[j]
			var amt := clampf(w * 1.6 - float(j) * 0.18, 0.0, 1.0)
			if amt <= 0.0:
				continue
			var c: Vector2 = (g.S.player as Vector2) + (Vector2(s.x, s.y) * hs).rotated(a)
			var r := s.z * minf(hs.x, hs.y) * (0.6 + 0.4 * amt)
			ci.draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(0.06, 0.05, 0.05, 0.42 * amt))
	for pf in ([] if g.strikes.on() else puffs):
		if int(pf.k) != 0:
			continue
		var f := clampf(float(pf.life) / float(pf.max), 0.0, 1.0)
		var r2 := float(pf.s) * (2.2 - f * 1.2)
		var col: Color = pf.get("col", Color(0.3, 0.3, 0.32))
		ci.draw_circle(pf.p, r2, Color(col, 0.5 * f))
		ci.draw_circle(pf.p, r2 * 0.55, Color(col.lightened(0.15), 0.35 * f))

## Soot patches: hull-local centre (x, y) and radius share (z).
const SOOT := [Vector3(-0.3, 0.25, 0.55), Vector3(0.15, -0.3, 0.5), Vector3(-0.6, -0.1, 0.45), Vector3(0.4, 0.15, 0.4), Vector3(-0.1, 0.0, 0.6)]

## Additive layer: sparks and embers.
func draw_fx(vw):
	var ci: CanvasItem = vw.fx
	for pf in ([] if g.strikes.on() else puffs):
		var f := clampf(float(pf.life) / float(pf.max), 0.0, 1.0)
		match int(pf.k):
			1:
				var tail: Vector2 = (pf.v as Vector2) * 0.04
				ci.draw_line(pf.p - tail, pf.p, Color(1.0, 0.75, 0.35, f * 0.5), 2.6)
				ci.draw_line(pf.p - tail * 0.6, pf.p, Color(1.0, 0.95, 0.75, f), 1.1)
			2:
				vw.halo(pf.p, float(pf.s) * (1.5 + f), Color(1.0, 0.5, 0.15), 0.7 * f)
	var w := wear()
	if w > 0.35 and not g.combat.flag_down():
		var t := float(g.time)
		var k := 0
		for q in hot_points():
			var fl := 0.5 + 0.5 * sin(t * (19.0 + k * 7.0) + k * 2.0)
			vw.halo(q, 4.0 + 5.0 * w * fl, Color(1.0, 0.5, 0.2), 0.35 + 0.4 * w * fl)
			k += 1

# ----------------------------------------------------------------- hangar

## Hangar voxel pass: an opened deck panel or a torn plate at each spot, lit
## by flickering sparks (red for a breach).
func draw_hangar(v, layout, t: float):
	for s in layout_spots(layout):
		var p: Vector2 = s.p
		var breach: bool = str(s.kind) == "breach"
		var working: bool = busy() and str(fixing.id) == str(s.id)
		v.put("vx_int_floor_hazard" if breach else "vx_int_floor_grate", p, 0.6 if breach else 0.0, 0.62 if breach else 0.55, Color(56.0 / 255.0, 0, 0, 1), ShipLayout.DECK_Z + 0.4, p.y - 6.0)
		var fl := 0.5 + 0.5 * sin(t * (13.0 if breach else 21.0) + p.x)
		if fmod(t * 3.0 + p.y * 0.1, 1.7) < 0.25:
			fl = 0.1
		var col := Color(1.0, 0.3, 0.2) if breach else Color(0.55, 0.85, 1.0)
		v.add_light(p, ShipLayout.DECK_Z + 10.0, 46.0, col, (0.9 if working else 0.5) + 0.8 * fl)

## Hangar overlay (screen space): sparks over each spot, a tag, and the
## repair progress bar while you work.
func draw_hangar_fx(c: CanvasItem, room, font: Font):
	var t := float(room.t)
	for s in layout_spots(room.ship):
		var p: Vector2 = s.p
		var sp: Vector2 = room.to_screen(p, ShipLayout.DECK_Z + 2.0)
		var breach: bool = str(s.kind) == "breach"
		var z: float = room.zoom_now
		var seedf := p.x * 0.37 + p.y * 0.11
		for j in range(6):
			var ph := fmod(t * (1.6 + 0.3 * j) + seedf + j * 0.41, 1.0)
			if breach and j > 3:
				continue
			var a := (seedf * 7.0 + j * 1.9 + floorf(t * (1.6 + 0.3 * j) + seedf + j * 0.41) * 2.3)
			var dir := Vector2.from_angle(a) * Vector2(1.0, 0.6) + Vector2(0, -0.8)
			var q := sp + dir * ph * 26.0 * z * 0.4 + Vector2(0, ph * ph * 14.0 * z * 0.4)
			var col := Color(1.0, 0.55, 0.3) if breach else Color(1.0, 0.92, 0.6)
			c.draw_line(q, q - dir * 3.0 * z * 0.4, Color(col, 1.0 - ph), maxf(1.0, z * 0.5))
		if breach:
			var puff := fmod(t * 0.8 + seedf, 1.0)
			c.draw_circle(sp + Vector2(0, -puff * 22.0 * z * 0.4), (3.0 + puff * 6.0) * z * 0.4, Color(0.75, 0.8, 0.85, 0.25 * (1.0 - puff)))
		var tag := ("BREACH" if breach else str(s.name).to_upper())
		c.draw_string(font, sp + Vector2(-40, -14.0 * z * 0.4 - 6.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(1.0, 0.55, 0.35) if breach else Color(1.0, 0.85, 0.45))
		if busy() and str(fixing.id) == str(s.id):
			var bw := 64.0
			var bp := sp + Vector2(-bw * 0.5, 10.0)
			c.draw_rect(Rect2(bp, Vector2(bw, 6)), Color(0.02, 0.04, 0.07, 0.85))
			c.draw_rect(Rect2(bp, Vector2(bw * fix_progress(), 6)), Color(0.55, 0.95, 0.6))
			c.draw_rect(Rect2(bp, Vector2(bw, 6)), Color(0.4, 0.9, 1.0, 0.8), false, 1.0)
