extends RefCounted
## Ship gun types (space combat overhaul stage 2). Every combat hardpoint on
## your hull (ship.gd guns(): the hull's `guns` sizes, mining mounts left
## out) carries one gun type, bought and fitted at the Ordnance Depot
## (shop_items.gd kind "shipgun"), Star Citizen style:
##
##  * laser:   laser repeater. Fast fire, strong against shields, weak on bare
##             hull. Every hardpoint starts with one (works like the old gun).
##  * cannon:  ballistic cannon. Slow heavy rounds, part of each one goes
##             through the shield into the hull. Uses ammo, restocked with
##             missiles and flares (pilot.rearm(), the bay munitions cart).
##  * scatter: scattergun. A spread of pellets: brutal close, useless far.
##  * rail:    railgun. Hold the trigger to charge, one very fast long-range
##             slug when charged.
##  * distort: distortion cannon. No hull damage: drains shields and wears
##             engines, guns and emitter, so a ship is disabled, not killed.
##
## Damage keeps the old balance: a hardpoint's damage a second is its share
## of ship.gun_dps() times the type's `dps`. Enemy ships fly their faction's
## gun (FAC_GUN): Vharr lasers, Rustbanner cannons, Concord railguns on
## their heavies. Saved per hull in S.sguns.

const TYPES := {
	"laser":   {"name": "Laser repeater", "short": "Laser", "cad": 0.27, "spd": 1100.0, "rng": 380.0, "dps": 1.0, "sh": 1.25, "hull": 0.85,
		"col": Color("#ffd27a"), "sfx": "sw_laser", "price": 1.0,
		"desc": "Fast-firing energy repeater. Strong against shields, weaker on bare hull. No ammo."},
	"cannon":  {"name": "Ballistic cannon", "short": "Cannon", "cad": 0.6, "spd": 820.0, "rng": 420.0, "dps": 1.1, "sh": 0.6, "hull": 1.35, "pierce": 0.3,
		"ammo": 1, "col": Color("#ffb066"), "sfx": "sw_cannon", "price": 1.1,
		"desc": "Heavy slugs: a third of each hit goes through the shield into the hull. Uses ammo; restock with missiles."},
	"scatter": {"name": "Scattergun", "short": "Scatter", "cad": 0.8, "spd": 900.0, "rng": 230.0, "dps": 1.5, "sh": 1.0, "hull": 1.0, "pellets": 6, "spread": 0.2,
		"col": Color("#ffe9a8"), "sfx": "sw_scatter", "price": 1.0,
		"desc": "A spread of pellets. Devastating up close, nothing at range. No ammo."},
	"rail":    {"name": "Railgun", "short": "Rail", "cad": 1.5, "charge": 0.8, "spd": 2400.0, "rng": 650.0, "dps": 0.95, "sh": 0.9, "hull": 1.25, "pierce": 0.15,
		"col": Color("#9fe0ff"), "sfx": "sw_rail", "price": 1.6,
		"desc": "Hold the trigger to charge, then one very fast slug at long range. No ammo."},
	"distort": {"name": "Distortion cannon", "short": "Distortion", "cad": 0.36, "spd": 1000.0, "rng": 340.0, "dps": 1.0, "sh": 1.5, "hull": 0.0,
		"col": Color("#c09bff"), "sfx": "sw_distort", "price": 1.4,
		"desc": "Never kills: drains shields and knocks out engines, guns and emitters, leaving the ship to board or take prisoner. No ammo."},
}
const ORDER := ["laser", "cannon", "scatter", "rail", "distort"]
const KIND_ID := {"laser": 0, "cannon": 1, "scatter": 2, "rail": 3, "distort": 4}
const SIZE_PRICE := {"S": 1500.0, "M": 4000.0, "L": 10000.0, "XL": 25000.0}
const AMMO := {"S": 120, "M": 160, "L": 200, "XL": 240}    # cannon rounds per hardpoint
const ROUND_PRICE := 2.0
const TRADE_IN := 0.4          # share of the old gun's price you get back
const DISTORT_WEAR := 2.0      # subsystem wear per max-hull of distortion damage
## Enemy guns by faction (bolt look and damage profile against you).
const FAC_GUN := {"vharr": "laser", "rust": "cannon", "concord": "laser", "pirate": "cannon", "outlaw": "cannon"}

var g
var store_key := "sguns"
var cds: Array = []            # per hardpoint: seconds to the next shot (runtime)
var shots := 0                 # rounds fired, to take twin barrels in turn (runtime)
var charge := 0.0              # railgun charge, 0..charge time (runtime)

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"fit": {}, "ammo": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func t(k: String) -> Dictionary:
	return TYPES.get(k, TYPES.laser)

# ------------------------------------------------------------- the fit

## Combat hardpoint sizes on the hull you fly.
func hardpoints() -> Array:
	return g.ship.guns()

## The gun type on each hardpoint of hull `hid` (default: the hull you fly).
func fit(hid := -1) -> Array:
	if hid < 0:
		hid = int(g.S.hull_id)
	var sizes: Array = hardpoints() if hid == int(g.S.hull_id) else _sizes(hid)
	var f: Dictionary = st().fit
	var cur: Array = f.get(str(hid), [])
	var out := []
	for i in range(sizes.size()):
		var k := str(cur[i]) if i < cur.size() else "laser"
		out.append(k if TYPES.has(k) else "laser")
	return out

func _sizes(hid: int) -> Array:
	var out := []
	for sz in g.db.hull(hid).get("guns", []):
		if not str(sz).ends_with("m"):
			out.append(str(sz))
	return out

func kind(i: int) -> String:
	var f := fit()
	return str(f[i]) if i < f.size() else "laser"

func price(k: String, size: String) -> float:
	return float(SIZE_PRICE.get(size, 1500.0)) * float(t(k).price) * (g.pay.cost_mult() if g.get("pay") != null else 1.0)

## The hardpoint a new gun of type k goes on: the first one not already
## carrying k (-1: every hardpoint has it, or the hull has none).
func next_slot(k: String) -> int:
	var f := fit()
	for i in range(f.size()):
		if str(f[i]) != k:
			return i
	return -1

## Cost to put a k on hardpoint i, after the trade-in on the old gun.
func fit_cost(k: String, i: int) -> float:
	var sizes := hardpoints()
	if i < 0 or i >= sizes.size():
		return 0.0
	var old := kind(i)
	var back: float = 0.0 if old == "laser" else price(old, str(sizes[i])) * TRADE_IN
	return maxf(0.0, price(k, str(sizes[i])) - back)

## Buy a k and fit it to hardpoint i (default: next_slot(k)). Pays.
func buy(k: String, i := -1) -> bool:
	if not TYPES.has(k):
		return false
	if i < 0:
		i = next_slot(k)
	if i < 0:
		return false
	var c := fit_cost(k, i)
	if float(g.S.credits) < c:
		return false
	g.S.credits = float(g.S.credits) - c
	set_kind(i, k)
	return true

func set_kind(i: int, k: String):
	var f := fit()
	if i < 0 or i >= f.size():
		return
	f[i] = k
	st().fit[str(int(g.S.hull_id))] = f
	cds.clear()
	var a := ammo_list()
	a[i] = int(AMMO.get(str(hardpoints()[i]), 120)) if t(k).get("ammo", 0) else -1
	st().ammo[str(int(g.S.hull_id))] = a

# ------------------------------------------------------------------ ammo

func ammo_list() -> Array:
	var sizes := hardpoints()
	var f := fit()
	var cur: Array = st().ammo.get(str(int(g.S.hull_id)), [])
	var out := []
	for i in range(sizes.size()):
		if t(str(f[i])).get("ammo", 0):
			out.append(int(cur[i]) if i < cur.size() and int(cur[i]) >= 0 else int(AMMO.get(str(sizes[i]), 120)))
		else:
			out.append(-1)
	return out

func ammo_max(i: int) -> int:
	return int(AMMO.get(str(hardpoints()[i]), 120)) if t(kind(i)).get("ammo", 0) else -1

## Rounds still missing across your cannons.
func ammo_short() -> int:
	var a := ammo_list()
	var n := 0
	for i in range(a.size()):
		if int(a[i]) >= 0:
			n += ammo_max(i) - int(a[i])
	return n

func rearm_cost() -> float:
	return ammo_short() * ROUND_PRICE

## Refill every cannon you can pay for. Returns what it cost.
func rearm() -> float:
	var a := ammo_list()
	var spent := 0.0
	for i in range(a.size()):
		if int(a[i]) < 0:
			continue
		var need: int = ammo_max(i) - int(a[i])
		var can: int = mini(need, int(floor(maxf(0.0, float(g.S.credits)) / ROUND_PRICE)))
		if can <= 0:
			continue
		a[i] = int(a[i]) + can
		g.S.credits = float(g.S.credits) - can * ROUND_PRICE
		spent += can * ROUND_PRICE
	st().ammo[str(int(g.S.hull_id))] = a
	return spent

# ----------------------------------------------------------------- firing

## Your guns on the trigger, each hardpoint on its own cadence. dps: the
## whole fit's damage a second against the target before type multipliers
## (combat._fire_guns). Returns true if anything fired.
func fire(tgt: Dictionary, dps: float, dt: float) -> bool:
	var sizes := hardpoints()
	var f := fit()
	if sizes.is_empty():
		# a hull with no combat gun (mining mounts only) fires one weak laser
		sizes = ["S"]
		f = ["laser"]
	while cds.size() < sizes.size():
		cds.append(0.0)
	var total := 0.0
	for sz in sizes:
		total += float(g.ship.SIZE_DMG.get(str(sz), 1.0))
	var df = g.dogfight
	var face := float(g.S.facing)
	var nose := Vector2.from_angle(face)
	var fired := false
	if g.gheat.locked:            # too hot (gun_heat.gd)
		idle(dt)
		return false
	var a := ammo_list() if not hardpoints().is_empty() else [-1]
	if f.has("rail"):
		if charge <= 0.0:
			g.audio.play("sw_rail_charge", Vector2.ZERO, 0.0, 1.0)
		charge = minf(float(t("rail").charge), charge + dt)
	var rate: float = g.abilities.fire_rate() if g.get("abilities") != null else 1.0   # Overdrive
	for i in range(sizes.size()):
		var k := str(f[i])
		var d := t(k)
		cds[i] = minf(float(cds[i]), float(d.cad)) - dt * rate   # (a cooldown left by another gun type never outlasts this one's)
		if float(cds[i]) > 0.0:
			continue
		if k == "rail" and charge < float(d.charge):
			continue
		if int(a[i]) == 0:
			continue          # cannon dry
		var share: float = float(g.ship.SIZE_DMG.get(str(sizes[i]), 1.0)) / maxf(0.01, total)
		var per: float = dps * share * float(d.dps) * float(d.cad) * g.ftech.gun_k(k) * g.gheat.GUN_K
		var spd := float(d.spd)
		# out of the gun's own barrels, taken in turn; a set spot by the nose
		# when the hull isn't drawn
		var tips: Array = g.vworld.fit.tips("fit_gun", i) if g.get("vworld") != null and not hardpoints().is_empty() else []
		var off := Vector2.from_angle(face + PI * 0.5) * (5.0 + 3.0 * int(i / 2.0)) * (1.0 if i % 2 == 0 else -1.0)
		var from: Vector2 = tips[shots % tips.size()] if not tips.is_empty() else g.S.player + nose * 14.0 + off
		var dir := nose
		if not tgt.is_empty():
			var at: Vector2 = df.lead(g.S.player, tgt.p, df.vel(tgt), spd, g.S.velocity)
			if absf(wrapf((at - g.S.player).angle() - face, -PI, PI)) < df.GIMBAL:
				# wide guns toe in on the target, unless it is right on the nose
				dir = (at - (from if not tips.is_empty() and (at - from).dot(nose) > 40.0 else g.S.player)).normalized()
		var life: float = float(d.rng) * g.ftech.reach_k() / spd
		var kid := int(KIND_ID[k])
		if d.has("pellets"):
			var n := int(d.pellets)
			for p in range(n):
				var pd := dir.rotated(lerpf(-float(d.spread), float(d.spread), (p + df.rng.randf()) / n))
				df.spawn(tips[p % tips.size()] if not tips.is_empty() else from, pd * spd * df.rng.randf_range(0.92, 1.05) + (g.S.velocity as Vector2), life, per / n, 0, "you", kid)
		else:
			df.spawn(from, dir * spd + (g.S.velocity as Vector2), life, per, 0, "you", kid)
		g.cfx.muzzle(from, dir, 0, d.col, report(k), 1.8 if k == "rail" else 1.0,
			g.vworld.fit.gun_lift(i) if not tips.is_empty() else 0.0)
		shots += 1
		if not tips.is_empty():
			g.vworld.fit.fired(i)
		cds[i] = float(d.cad)
		g.gheat.shot(k, float(d.cad), share)
		if k == "rail":
			charge = 0.0
		if int(a[i]) > 0:
			a[i] = int(a[i]) - 1
		fired = true
	if not hardpoints().is_empty():
		st().ammo[str(int(g.S.hull_id))] = a
	return fired

## Trigger released: the railgun's charge bleeds off.
func idle(dt: float):
	charge = maxf(0.0, charge - dt * 2.0)
	for i in range(cds.size()):
		cds[i] = maxf(0.0, float(cds[i]) - dt)

func report(k: String) -> String:
	var n := str(t(k).sfx)
	return "sw_laser_heavy" if n == "sw_laser" and str(g.db.hull(int(g.S.hull_id)).get("cls", "M")) in ["L", "XL", "X"] else n

## How far the railgun's charge has come, 0..1.
func charge_frac() -> float:
	return charge / float(t("rail").charge) if fit().has("rail") else 0.0

# ----------------------------------------------------------------- damage

## Your bolt of type `k` hit ship s for dmg: apply its profile. Returns
## true if it killed the ship.
func apply(wi: int, s: Dictionary, dmg: float, k: String) -> bool:
	var d := t(k)
	var c = g.combat
	if k == "distort":
		# shields first, then the parts; never the hull
		if g.sboss.shell_of(s) > 0.0:
			return c.player_damage(wi, s, dmg * float(d.sh))      # a boss's emitter (space_boss.gd)
		var sh := float(s.get("sh", 0.0))
		var drain := dmg * float(d.sh)
		s.sh = maxf(0.0, sh - drain)
		var left := maxf(0.0, drain - sh)
		if left > 0.0 and not s.get("disabled", false):
			if not s.has("sub"):
				s.sub = {"engines": 1.0, "weapons": 1.0, "shields": 1.0}
			var wear: float = left / maxf(1.0, c.hp_cap(s)) * DISTORT_WEAR
			for part in ["engines", "weapons", "shields"]:
				if g.sboss.wears(s, part) == "":
					continue
				s.sub[part] = maxf(0.0, float(s.sub[part]) - wear * (1.3 if part == "engines" else 1.0))
		return c.player_damage(wi, s, 0.0)
	var pierce := float(d.get("pierce", 0.0))
	var killed := false
	var sh := float(s.get("sh", 0.0))
	if pierce > 0.0 and sh > 0.0:
		# part of the round goes straight through to the hull
		s.sh = 0.0
		killed = c.player_damage(wi, s, dmg * pierce * float(d.hull))
		if killed:
			return true
		s.sh = sh
		dmg *= 1.0 - pierce
	sh = float(s.get("sh", 0.0))
	var on_sh := dmg * float(d.sh)
	var amt: float
	if sh >= on_sh:
		amt = on_sh
	else:
		var left := 1.0 - sh / maxf(0.001, on_sh)
		amt = sh + left * dmg * float(d.hull)
	return c.player_damage(wi, s, amt) or killed

# ----------------------------------------------------------------- enemies

func enemy_kind(fac: String, size: String) -> String:
	if fac == "concord" and size in ["heavy", "capital"]:
		return "rail"
	return str(FAC_GUN.get(fac, "laser"))

## Share of an enemy round of type k that goes through your shield.
func enemy_pierce(k: String) -> float:
	return float(t(k).get("pierce", 0.0)) * 0.8

# ------------------------------------------------------------------ text

## "2x Laser repeater, Railgun" for the HUD and shop cards.
func fit_text(hid := -1) -> String:
	var f := fit(hid)
	if f.is_empty():
		return "No combat guns"
	var counts := {}
	for k in f:
		counts[k] = int(counts.get(k, 0)) + 1
	var parts := []
	for k in ORDER:
		if counts.has(k):
			parts.append(("%dx " % int(counts[k]) if int(counts[k]) > 1 else "") + str(t(k).short))
	return ", ".join(parts)

func ammo_text() -> String:
	var a := ammo_list()
	var n := 0
	var m := 0
	for i in range(a.size()):
		if int(a[i]) >= 0:
			n += int(a[i])
			m += ammo_max(i)
	return "" if m <= 0 else "Rounds %d/%d" % [n, m]
