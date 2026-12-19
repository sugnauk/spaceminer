## Fuel logistics: refuelling at the station, low-fuel warnings, stranding
## and the paid rescue tug, and the refuelling drone (tanker) behaviour.
extends RefCounted

const DOCK_R := 200.0         # refuel within this distance of the station (its hull is solid)
const REFUEL_RATE := 60.0     # fuel per second at the station
const TUG_SPEED := 650.0
const TOW_SPEED := 380.0
const PUMP_RATE := 22.0       # tanker to ship, fuel per second
const TANKER_REFILL := 30.0   # station to tanker, fuel per second
const HOSE_R := 70.0

var g
var rescue := {}              # {phase: "out" | "tow", p: tug position, fee}
var warned_low := false
var warned_bingo := false
var warned_dry := false
var was_debt := false

func _init(game):
	g = game

func cap() -> float:
	return float(g.ship.st.get("fuel_cap", 100.0))

func frac() -> float:
	return clampf(float(g.S.fuel) / maxf(1.0, cap()), 0.0, 1.0)

## Refuelling points: the station, and (at half rate) every field drop-off
## (depots and sector outposts), so the whole ring can be worked.
const DEPOT_R := 70.0

func pump() -> Dictionary:
	return g.fleet.dropoff(g.world(), g.S.player)

func pump_dist() -> float:
	return g.S.player.distance_to(pump().p)

func at_station() -> bool:
	var pm := pump()
	if str(pm.key) == "none":
		return false
	# the pumps reach as far as the ore drop zone, so unloading always tops you up
	return g.S.player.distance_to(pm.p) < (DOCK_R if str(pm.key) == "hub" or str(pm.key) == "station" else DEPOT_R) or g.industry.in_drop_zone(pm, g.S.player)

func pump_rate() -> float:
	var k := str(pump().key)
	return REFUEL_RATE if k == "hub" or k == "station" else REFUEL_RATE * 0.5

func stranded() -> bool:
	return float(g.S.fuel) <= 0.0 and not at_station() and rescue.is_empty()

## Rescue fee: a base that grows with the planet plus a twentieth of your
## credits (capped). If you cannot pay, the tug comes anyway and you go into debt,
## which your mining and sales pay off (nothing can be bought meanwhile).
func rescue_fee() -> int:
	var base := 300.0 * pow(g.db.rank(int(g.S.current)) + 1.0, 1.3)
	# v0.86: a twentieth of your credits, at most four times the base (it was
	# a fifth of everything you had, uncapped)
	var far: float = 1.0 if g.get("rfx") == null or g.rfx.rescue_ok() else g.rfx.RESCUE_FAR
	return int(round((base + minf(maxf(0.0, float(g.S.credits)) * 0.05, base * 4.0)) * (1.0 + g.fmod("rescue_fee")) * far))

func in_debt() -> bool:
	return float(g.S.credits) < 0.0

func step(dt: float):
	var S: Dictionary = g.S
	var c := cap()
	if at_station() and rescue.is_empty() and float(S.fuel) < c:
		var before := float(S.fuel)
		S.fuel = minf(c, before + pump_rate() * dt)
		if before < c * 0.98 and float(S.fuel) >= c and not g.smoke:
			g.notify("Refuelled", Color("#9be37a"))
	var f := float(S.fuel)
	if f > c * 0.5:
		warned_low = false
		warned_bingo = false
	if f > 0.0:
		warned_dry = false
	if f < c * 0.25 and f > 0.0 and not warned_low:
		warned_low = true
		g.notify("Fuel low: refuel at the station or a field depot (R)", Color("#ffb347"))
		g.audio.play("overheat", S.player)
	if f > 0.0 and not warned_bingo and pump_dist() > DOCK_R * 3.0 and f < g.ship.fuel_to_home():
		warned_bingo = true
		g.notify("Bingo fuel: not enough to fly home at cruise. Turn back now (R)", Color("#ff8a4a"))
	if stranded() and not warned_dry:
		warned_dry = true
		g.notify("Out of fuel: you are drifting. Call a rescue tug (R) or wait for a refuelling drone", Color("#ff8a6a"))
	if in_debt():
		was_debt = true
	elif was_debt:
		was_debt = false
		g.notify("Debt paid off. You can buy again", Color("#7be07b"))
	step_rescue(dt)
	step_courier(dt)
	step_dry()

func call_rescue():
	if not stranded():
		return
	var fee := rescue_fee()
	g.S.credits = float(g.S.credits) - fee
	g.S.stats["rescues"] = int(g.S.stats.get("rescues", 0)) + 1
	rescue = {"phase": "out", "p": Vector2(0, -30), "fee": fee}
	g.ship.autopilot = false
	if g.get("rfx") != null and not g.rfx.rescue_ok():
		g.notify("No local tug out here: a long-haul tug is coming, %d CR" % fee, Color("#ffb347"))
	else:
		g.notify("Rescue tug launched: " + str(fee) + " CR", Color("#ffe08a"))
	if in_debt():
		was_debt = true
		g.notify("In debt: " + g.fmt(-float(g.S.credits)) + " CR. Purchases are frozen until mining pays it off", Color("#ff8a6a"))
	g.audio.play("warp", g.S.player)

func step_rescue(dt: float):
	if rescue.is_empty():
		return
	var S: Dictionary = g.S
	var pl: Vector2 = S.player
	if rescue.phase == "out":
		var latch: Vector2 = pl + pl.direction_to(Vector2.ZERO) * 60.0
		rescue.p = rescue.p.move_toward(latch, TUG_SPEED * dt)
		S.velocity = Vector2(S.velocity) * exp(-2.0 * dt)
		if rescue.p.distance_to(latch) < 2.0:
			rescue.phase = "tow"
	else:
		var dir := pl.direction_to(Vector2.ZERO)
		S.player = pl.move_toward(Vector2.ZERO, TOW_SPEED * dt)
		S.velocity = dir * TOW_SPEED
		S.facing = lerp_angle(float(S.facing), dir.angle(), minf(1.0, dt * 4.0))
		rescue.p = S.player + dir * 60.0
		if S.player.length() < DOCK_R * 0.6:
			S.velocity = Vector2.ZERO
			S.fuel = cap()
			rescue = {}
			g.notify("Towed home. Tank refilled.", Color("#9be37a"))

# ------------------------------------------------------------ tanker drone

## Escort the player and top up their fuel from a limited tank; fly home to
## refill when dry. Off the player's planet it just parks and refills.
func tanker(wi: int, w: Dictionary, u: Dictionary, dt: float, vis: bool):
	var fl = g.fleet
	var tank := float(fl.spec(u).get("tank", 120))
	if not u.has("fuel"):
		u.fuel = tank
	var r: Dictionary = fl.R(u)
	r.hose = false
	r.lvl = float(u.fuel) / tank
	var spd: float = fl.speed(u, wi)
	var here := wi == int(g.S.current)
	var S: Dictionary = g.S
	var dock := Vector2.from_angle(float(u.uid) * 2.4) * 46.0
	if not here or u.state == "refill":
		if fl.move(u, dock, spd, dt):
			u.fuel = minf(tank, float(u.fuel) + TANKER_REFILL * dt)
			if float(u.fuel) >= tank:
				u.state = "escort"
		return
	if float(u.fuel) <= 0.5:
		u.state = "refill"
		r.pumping = false
		if vis:
			g.notify("Refuelling drone empty: flying home to refill", Color("#9be37a"))
		return
	var need: float = cap() - float(S.fuel)
	if need > cap() * 0.35 or float(S.fuel) <= 0.0:
		r.pumping = true
	if need < 1.0 or not rescue.is_empty():
		r.pumping = false
	var pl: Vector2 = S.player
	if r.get("pumping", false):
		var spot: Vector2 = (pl + pl.direction_to(u.p) * 40.0) if u.p.distance_to(pl) > 1.0 else (pl + Vector2(40, 0))
		fl.move(u, spot, spd * 1.2, dt)
		if u.p.distance_to(pl) < HOSE_R:
			var amt := minf(minf(PUMP_RATE * dt, float(u.fuel)), need)
			u.fuel = float(u.fuel) - amt
			S.fuel = float(S.fuel) + amt
			r.hose = amt > 0.0
	else:
		var fwd := Vector2.from_angle(float(S.facing))
		var side := Vector2(-fwd.y, fwd.x) * (1.0 if int(u.uid) % 2 == 0 else -1.0)
		var spot2: Vector2 = pl - fwd * 70.0 + side * 34.0
		fl.move(u, spot2, spd * clampf(u.p.distance_to(spot2) / 80.0, 0.2, 1.2), dt)

# ------------------------------------------------- fuel economy (galaxy 4.5)

## Drive fuel is priced by system: a multiplier on universe.DRIVE_PRICE from
## the system's security, with a few places that differ (Glacier Drift
## refines it cheaply, the far outposts mark it up). The Eastern Gulf sells
## none, so a trip there means carrying fuel cells or hydrogen to burn, or
## calling a fuel courier. Thruster fuel stays free at every pump.
const PRICE_SEC := {"core": 1.0, "frontier": 1.2, "outer": 1.4}
const PRICE_AT := {"glacier": 0.6, "free_port": 0.85, "haven": 0.9, "crossroads": 1.1,
	"outlaw_port": 1.8, "vharr_gate": 1.7, "broodfall": 1.8, "eidolon": 2.2}
const DRY_REGIONS := ["gulf"]
## Remote depots: the station planet of these systems always has a Fuel stop
## (universe.gd sites()), the last pumps before the long hauls.
const DEPOTS := ["outlaw_port", "crossroads", "vharr_gate", "broodfall", "narrows", "abandoned_works"]
## Hold cargo that burns as drive fuel: resource index -> drive fuel per unit
## (Fuel cells, Hydrogen).
const HARVEST := {39: 20.0, 10: 4.0}
const COURIER_T := 20.0       # seconds for a fuel courier to arrive (twice that past local tugs)

var courier := {}             # runtime {t: seconds left, s: the game state it serves}
var dry_seen := -1            # last system you were told sells no drive fuel

func _key(si: int) -> String:
	return str(g.db.systems[si].get("key", "")) if si >= 0 and si < g.db.systems.size() else ""

## Price multiplier for drive fuel in a system (0 = none sold).
func price(si: int) -> float:
	if si < 0 or si >= g.db.systems.size():
		return 1.0
	if DRY_REGIONS.has(str(g.db.systems[si].get("region", ""))):
		return 0.0
	var k := _key(si)
	if PRICE_AT.has(k):
		return float(PRICE_AT[k])
	return float(PRICE_SEC.get(g.universe.security(si), 1.2))

## Whether a system sells drive fuel at all (never asks security: orbital
## sites read this while security is worked out from them).
func sells(si: int) -> bool:
	if si < 0 or si >= g.db.systems.size():
		return true
	if DRY_REGIONS.has(str(g.db.systems[si].get("region", ""))):
		return false
	return float(PRICE_AT.get(_key(si), 1.0)) > 0.0

func is_depot(si: int) -> bool:
	return DEPOTS.has(_key(si))

## Credits per unit of drive fuel at a system's station, for your hull.
func unit_price(si: int, markup := 1.0) -> float:
	var om: float = g.orgs.buy_mult(si, "fuel") if g.get("orgs") != null else 1.0
	return g.universe.DRIVE_PRICE * markup * price(si) * g.pay.cost_mult() * om

## For the galaxy map's system panel.
func price_text(si: int) -> String:
	if not sells(si):
		return "None sold: carry fuel cells or hydrogen"
	var p := price(si)
	var word := "Cheap" if p < 0.95 else ("Dear" if p > 1.5 else ("Fair" if p <= 1.05 else "Pricey"))
	var t := "%s: %s CR a unit" % [word, String.num(unit_price(si), 1)]
	return t + (", remote depot" if is_depot(si) else "")

## Cheapest drive fuel to jump out of a system on a usable route (INF if
## there is none).
func exit_cost(si: int) -> float:
	var best := INF
	for n in g.routes.neighbours(si):
		var r: Dictionary = g.routes.between(si, int(n))
		var m: float = g.routes.fuel_mult(r) if not r.is_empty() else 1.0
		best = minf(best, g.universe.DRIVE_JUMP * m * g.rfx.jump_fuel(si, int(n)))
	if best == INF and g.routes.drive_tier() > 0:
		# no known route out: a fitted jump drive jumps straight to a system in range
		for sj in range(g.db.systems.size()):
			if sj != si and g.routes.drive_lock(si, sj) == "":
				best = minf(best, g.universe.DRIVE_JUMP * g.routes.drive_fuel(si, sj) * g.rfx.jump_fuel(si, sj))
	return best

## Drive fuel the hold's fuel cells and hydrogen would give.
func harvest_value() -> float:
	var v := 0.0
	var cargo: Array = g.S.cargo
	for i in HARVEST:
		if int(i) < cargo.size():
			v += floorf(float(cargo[int(i)])) * float(HARVEST[i])
	return v

## Burn hold fuel into the drive tank, whole units, until it is full.
## Returns the drive fuel gained.
func harvest() -> float:
	var u = g.universe
	var cargo: Array = g.S.cargo
	var got := 0.0
	for i in [39, 10]:
		if int(i) >= cargo.size():
			continue
		var per := float(HARVEST[i])
		while floorf(float(cargo[i])) >= 1.0 and u.drive() + per <= u.DRIVE_TANK + per * 0.5 and u.drive() < u.DRIVE_TANK - 0.5:
			cargo[i] = float(cargo[i]) - 1.0
			u.st().drive = minf(u.DRIVE_TANK, u.drive() + per)
			got += per
	if got > 0.0 and not g.smoke:
		g.notify("Burned hold fuel: +%d drive fuel" % int(got), Color("#9fe8ff"))
	return got

## A drive pump on this planet that you can pay for.
func can_buy_here() -> bool:
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	if not sells(si) or float(g.S.credits) <= 0.0:
		return false
	if wi == 0 or g.universe.station_planet(si) == wi:
		return true
	for s in g.universe.sites(wi):
		if str(s.kind) == "fuel":
			return true
	return false

## Stuck for drive fuel: nowhere to buy it that you can reach or pay for,
## and not enough to jump out. Burning hold fuel or a courier gets you out
## (the courier comes on credit, like the tug), so this never softlocks.
func drive_stranded() -> bool:
	if not courier.is_empty() or not rescue.is_empty() or stranded():
		return false
	var u = g.universe
	var si: int = g.db.system_of(int(g.S.current))
	if can_buy_here():
		return false
	if sells(si) and float(g.S.credits) > 0.0 and u.drive() + 0.001 >= u.DRIVE_LIGHTSPEED:
		return false
	return u.drive() + 0.001 < exit_cost(si)

func courier_fee() -> int:
	return int(round(rescue_fee() * 0.8))

func call_courier():
	if not drive_stranded():
		return
	var fee := courier_fee()
	g.S.credits = float(g.S.credits) - fee
	g.S.stats["couriers"] = int(g.S.stats.get("couriers", 0)) + 1
	var far: bool = g.get("rfx") != null and not g.rfx.rescue_ok()
	courier = {"t": COURIER_T * (2.0 if far else 1.0), "s": g.S}
	g.notify("Fuel courier on its way (%d s): %d CR" % [int(courier.t), fee], Color("#ffe08a"))
	if in_debt():
		was_debt = true
		g.notify("In debt: " + g.fmt(-float(g.S.credits)) + " CR. Purchases are frozen until mining pays it off", Color("#ff8a6a"))

func step_courier(dt: float):
	if courier.is_empty():
		return
	if not is_same(courier.s, g.S):
		courier = {}          # a new or loaded game
		return
	courier.t = float(courier.t) - dt
	if float(courier.t) > 0.0:
		return
	courier = {}
	g.universe.st().drive = g.universe.DRIVE_TANK
	g.notify("Fuel courier delivered: drive tank full", Color("#9be37a"))
	g.audio.play("warp", g.S.player)

## Arriving in a system that sells no drive fuel: say so once.
func step_dry():
	var si: int = g.db.system_of(int(g.S.current))
	if si == dry_seen:
		return
	dry_seen = si
	if not sells(si) and not g.smoke:
		g.notify("No drive fuel sold in %s: %d left. Burn fuel cells or hydrogen from the hold if you run short" % [str(g.db.systems[si].name), int(g.universe.drive())], Color("#ffb347"))
