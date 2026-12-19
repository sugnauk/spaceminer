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
