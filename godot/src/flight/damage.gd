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
##  * Repairs in person: walk the ship, in space or docked, and mend it by
##    hand: weld a plate over each hole, put out the fires, swap burnt fuses.
##    The work on the deck is stations/ship_repair.gd; what there is to mend
##    (spots()), what it costs and what it does (fix()) is here. It costs 60%
##    of the station's bill for that part (pilot.repair_cost).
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
##  * What spreads if you leave it, the reactor's countdown and the ways out are
##    spread.gd (`spread`): a hull with nothing left doesn't blow up at once.
##
##  * Every ship keeps its own damage. Take another out and the hurt one waits
##    as you left it: holes, fuses, hull and shut doors (settle()).
##
## State: S.damage (store): {"scar": 0..SCAR_MAX, "wounds": [{x, y, k, s, t,
## c, p, f}], "shut": [deck rows], "ship": hull id, "others": {hull id:
## {scar, wounds, shut, sub, hp}}} and spread.gd's KEEP (hull_marks.gd; c = its share of the scar,
## f = 1 while the deck burns beside it, b and r its fire's clock and room). Repairs in progress and particles are
## runtime only.

const Spread := preload("res://src/flight/spread.gd")
const HullMarks := preload("res://src/art/hull_marks.gd")

var g
var store_key := "damage"

const SCAR_SHARE := 0.35        # share of hull damage that is structural
const SCAR_MAX := 0.6           # the hull always flies back up to 40%
const HULL_PRICE := 1000.0      # CR to repair a fully scarred hull (station rate)
const SUB_PRICE := 400.0        # CR per fully wrecked subsystem (pilot.repair_cost)
const LIMP := 0.35              # engines failed: thrust share
const FIX_SHARE := 0.6          # fixing it yourself costs this share of the station price
const MAX_PUFFS := 220
const MAX_WOUNDS := 8
const WOUND_FULL := SCAR_MAX / 8.0      # scar that makes a wound as big as they get
const WOUND_MIN := 0.012        # scar it takes to tear a new one
const PLATE_PRICE := 60.0       # CR a yard asks to swap a field plate for new plating
const VENT_T := 7.0             # seconds air streams out of a new hole
const FIRE_K := 0.35            # a wound this bad may set the deck alight...
const FIRE_HULL := 0.65         # ...once the hull is under this

## Where the fuse boxes stand, fore to aft (the gaps keep them apart).
const SPOT_ORDER := ["power", "weapons", "", "shields", "", "engines"]
const SPOT_NAMES := {"power": "power core", "weapons": "gun feeds", "shields": "shield emitter", "engines": "engine bay"}

var puffs: Array = []           # {p, v, life, max, s, k: 0 smoke, 1 spark, 2 ember}
var smoke_t := 0.0
var spark_t := 0.0
var places := {}                # spot id -> where it is on the deck you walk (ship_repair.gd)
var rng := RandomNumberGenerator.new()
var marks                       # art/hull_marks.gd
var spread                      # flight/spread.gd
var gone := false               # wrecked() has seen to it
var pend := 0.0                 # scar from hits too light to tear a hole yet

func _init(game):
	g = game
	rng.seed = 4407
	marks = HullMarks.new(game)
	spread = Spread.new(self)

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	var d := {"scar": 0.0, "wounds": [], "shut": [], "ship": -1, "others": {}}
	d.merge(Spread.defaults())
	return d

func store_migrate(s: Dictionary, _from_version: int):
	var d = s.get(store_key)
	if d is Dictionary:
		_clean(d)
		d.ship = int(d.get("ship", -1))
		if not (d.get("others") is Dictionary):
			d.others = {}
		for k in d.others.keys():
			if d.others[k] is Dictionary and d.others[k].get("sub") is Dictionary:
				_clean(d.others[k])
			else:
				d.others.erase(k)

static func _clean(d: Dictionary):
	Spread.clean(d)
	d.scar = clampf(float(d.get("scar", 0.0)), 0.0, SCAR_MAX)
	var keep: Array = []
	for w in (d.wounds if d.get("wounds") is Array else []):
		if w is Dictionary and w.has_all(["x", "y", "k", "s", "t", "c", "p"]) and keep.size() < MAX_WOUNDS:
			w.s = int(w.s)
			w.f = float(w.get("f", 0.0))
			w.r = int(w.get("r", -1))
			keep.append(w)
	d.wounds = keep
	d.shut = (d.shut as Array).map(func(r): return int(r)) if d.get("shut") is Array else []

func st() -> Dictionary:
	var d: Dictionary = g.stores.section(self)
	if int(d.get("ship", -1)) != int(g.S.hull_id):
		settle(d)
	return d

## You fly another ship than last time: the old one keeps its damage, this one
## has its own back.
func settle(d: Dictionary):
	var was := int(d.get("ship", -1))
	var now := int(g.S.hull_id)
	d.ship = now
	if was < 0 or g.get("pilot") == null or g.get("combat") == null:
		return
	var subs: Dictionary = g.pilot.st().sub
	var others: Dictionary = d.others
	var top: float = g.combat.flag_max(was)
	var hp := clampf(float(g.S.get("flag_hp", top)) / maxf(1.0, top), 0.0, 1.0)
	var whole: bool = hp > 0.995 and (d.blaze as Array).is_empty() and float(d.scar) <= 0.0 and (d.wounds as Array).is_empty() and subs.values().all(func(v): return float(v) >= 0.995)
	if whole:
		others.erase(str(was))
	else:
		others[str(was)] = {"scar": d.scar, "wounds": d.wounds, "shut": d.shut, "sub": subs.duplicate(), "hp": hp}
		for k in Spread.KEEP:
			others[str(was)][k] = d[k]
	var got: Dictionary = others.get(str(now), {})
	others.erase(str(now))
	for k in others.keys():
		if not g.S.hull_owned.has(int(k)):
			others.erase(k)                  # sold, or a rental gone back
	d.scar = float(got.get("scar", 0.0))
	d.wounds = got.get("wounds", [])
	d.shut = got.get("shut", [])
	var fresh := Spread.defaults()
	for k in Spread.KEEP:
		d[k] = got.get(k, fresh[k])
	spread.forget()
	pend = 0.0
	for k in subs:
		subs[k] = float(got.get("sub", {}).get(k, 1.0))
	g.S.flag_hp = float(got.get("hp", 1.0)) * g.combat.flag_max()

## She is lost: her damage goes with her, before you are in the next one
## (pilot.gd die()).
func wrecked():
	repaired()
	gone = true

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) == "player":
		if gone:
			gone = false
			st()                     # the next ship's own damage, from here on
			return
		st().scar = 0.0
		wounds().clear()
		st().shut = []
		pend = 0.0
		spread.reset()

# --------------------------------------------------------------- failures

func sub(k: String) -> float:
	return float(g.pilot.sub(k)) if g.get("pilot") != null else 1.0

## A subsystem at zero has failed outright.
func failed(k: String) -> bool:
	return sub(k) <= 0.001

## A failed power core browns the ship out in bursts: about a third of the
## time engines, guns and shields all cut out.
func power_cut() -> bool:
	return spread.dark() or (failed("power") and cut_phase(float(g.time)))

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
	var n := open_wounds().size()
	if n > 0:
		out.append("%d HOLE%s IN THE HULL  •  losing air" % [n, "" if n == 1 else "S"])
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
	st().shut = []
	pend = 0.0
	spread.reset()

# ---------------------------------------------------------------- wounds

func wounds() -> Array:
	var d := st()
	if not (d.get("wounds") is Array):
		d.wounds = []
	return d.wounds

func open_wounds() -> Array:
	return wounds().filter(func(w): return not w.p)

## Everything that burns aboard: beside the holes, and where it has spread to.
func fires() -> Array:
	return wounds().filter(func(w): return float(w.get("f", 0.0)) > 0.0) + (st().blaze as Array).filter(func(f): return float(f.f) > 0.0)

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
		best = {"x": at.x, "y": at.y, "k": 0.0, "s": rng.randi() % 100000, "t": 0.0, "c": 0.0, "p": false, "f": 0.0, "b": 0.0, "r": -1}
		list.append(best)
	elif best.p:
		best.p = false                       # the plate is blown off
		best.c = 0.0
	best.c = float(best.c) + share
	best.k = clampf(maxf(float(best.k), float(best.c) / WOUND_FULL), 0.0, 1.0)
	best.t = 0.0
	if from != Vector2.INF and float(best.k) >= FIRE_K and hull_frac() < FIRE_HULL and rng.randf() < 0.6 and float(best.f) <= 0.0 and spread.may_light():
		best.f = 1.0
		best.b = 0.0
		spread.lit_t = 0.0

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
				w.f = 0.0                    # and whoever did it saw to the fire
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
	if amt > mx * 0.05:
		spread.slips.crashed(amt / mx)
	if amt > mx * 0.12 and not g.combat.flag_down():
		g.notify("Hard impact: hull %d%%" % roundi(hull_frac() * 100.0), Color("#ff9a4a"))
	return amt

# ----------------------------------------------------------- repair spots

## What needs mending, worst first: [{id, key, kind, name, share, w}]. kind is
## "fire", "hole" or "fuse"; share its part of the station bill; w the wound.
func spots() -> Array:
	var out: Array = []
	sync()
	for w in fires():
		out.append({"id": "fire:%d" % int(w.s), "key": "hull", "kind": "fire", "name": "fire", "share": 0.0, "w": w})
	var sum := 0.0
	for w in open_wounds():
		sum += float(w.c)
	var per: float = hull_cost() / maxf(0.0001, sum)       # (the small dents too)
	for w in wounds():
		if not w.p:
			out.append({"id": "hole:%d" % int(w.s), "key": "hull", "kind": "hole", "name": "hull breach", "share": float(w.c) * per, "w": w})
	for id in SPOT_ORDER:
		if id != "" and sub(id) < 0.995:
			out.append({"id": id, "key": id, "kind": "fuse", "name": SPOT_NAMES[id], "share": sub_cost(id)})
	return out

func fix_cost(spot: Dictionary) -> float:
	return 0.0 if str(spot.kind) == "fire" else maxf(1.0, roundf(float(spot.share) * FIX_SHARE))

func spot_by_id(id: String) -> Dictionary:
	for s in spots():
		if str(s.id) == id:
			return s
	return {}

func spot_name(id: String) -> String:
	return "hull" if id.begins_with("hole:") else ("fire" if id.begins_with("fire:") else str(SPOT_NAMES.get(id, id)))

## Where a spot is in a ship's interior (ShipLayout). Holes and fires are
## where ship_repair.gd found room for them; the fuse boxes stand down the
## centre aisle, fore (power under the helm) to aft (the engine bay by the
## ramp), nudged either side of it so close ones don't stack.
func spot_pos(layout, id: String) -> Vector2:
	if places.has(id):
		return places[id]
	var i := maxi(0, SPOT_ORDER.find(id))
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
	return layout.clear_near(layout.tile(layout.cc + dx, r))

func in_space() -> bool:
	return g.get("aboard") != null and g.aboard.active()

## Why you can't mend this ("" = you can). Out in space you use what there is:
## nobody drifts with a hole in the hull for want of credits.
func fix_lock(s: Dictionary) -> String:
	var c := fix_cost(s)
	if not in_space() and float(g.S.credits) < c:
		return "Not enough credits for the parts (%s CR)" % g.fmt(c)
	return ""

## The holes cool and run out of air.
func _age(dt: float):
	for w in wounds():
		w.t = minf(float(w.t) + dt, 1000.0)

## Pay for and apply one repair. free: a companion bot did it, from what lay
## about (companions.gd).
func fix(id: String, free := false) -> bool:
	var s := spot_by_id(id)
	if s.is_empty():
		return false
	var why := "" if free else fix_lock(s)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	var c: float = 0.0 if free else minf(fix_cost(s), maxf(0.0, float(g.S.credits)))
	g.S.credits = float(g.S.credits) - c
	match str(s.kind):
		"fire":
			s.w.f = 0.0
		"hole":
			var mx: float = g.combat.flag_max()
			var part := float(s.w.c)
			s.w.c = 0.0
			s.w.f = 0.0
			if in_space() or free:
				s.w.p = true
			else:
				wounds().erase(s.w)          # in a hangar the plating is replaced
			if open_wounds().is_empty():
				part = scar()                # the dents too light to be holes go with the last one
				pend = 0.0
			st().scar = maxf(0.0, scar() - part)
			g.S.flag_hp = maxf(g.combat.flag_hp(), minf(hull_cap(), g.combat.flag_hp() + part * mx))
		_:
			g.pilot.st().sub[str(s.key)] = 1.0
	if not free:
		var what: String = {"fire": "Fire out", "hole": "Hull breach sealed"}.get(str(s.kind), "%s back on line" % str(s.name).capitalize())
		g.notify(what + (": -%s CR" % g.fmt(c) if c > 0.0 else ""), Color("#8fe07a"))
	g.audio.play("upgrade" if str(s.kind) != "fire" else "tick", Vector2.ZERO, -4.0)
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
	g.kith.mend(dt)
	spread.step(dt)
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
	var t := float(g.time)
	var bad: float = maxf(spread.heat(), 1.0 if spread.crit() > 0.0 else 0.0)
	if bad > 0.0 and not spread.dark() and not g.combat.flag_down():
		# the reactor glows through the plating aft, faster as it goes
		var aft: Vector2 = (g.S.player as Vector2) - Vector2.from_angle(float(g.S.facing)) * half_size().x * 0.5
		var beat := 0.5 + 0.5 * sin(t * (6.0 if spread.crit() <= 0.0 else (12.0 if spread.crit() > 8.0 else 24.0)))
		v.add_light(aft, 12.0, 60.0 + 90.0 * bad, Color(1.0, 0.22, 0.12), bad * (0.8 + 1.8 * beat))
	if w <= 0.35:
		return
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
