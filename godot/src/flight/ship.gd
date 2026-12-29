extends RefCounted
## The player's spacecraft: derived statistics, flight model, reactor and
## capacitor, heat, mining weapons, tractor beam and cargo transfer.

const Refit := preload("res://src/core/refit.gd")
const Ups := preload("res://src/core/upgrades.gd")

## Gun sizes (v0.24). Bigger guns hit harder but track small targets worse.
const OVERHEAT := 0.4              # mining output while the weapon is overheated
const CELL_UNITS := 3              # cargo units per 1x1 hold cell
const GUN_DPS := 27.0              # an S gun against warships, before upgrades
const SIZE_DMG := {"S": 1.0, "M": 1.7, "L": 2.8, "XL": 4.5}
const SIZE_RANK := {"S": 0, "M": 1, "L": 2, "XL": 3}
const TARGET_RANK := {"fighter": 0, "interceptor": 0, "gunship": 1, "corvette": 1, "pdturret": 1, "frigate": 2,
	"destroyer": 2, "cruiser": 3, "battleship": 3, "carrier": 3, "dreadnought": 3}
const ROBOT_AIM := 0.8             # rented robot turret pilots hit 80% as well as you
const CREW_FEE := {"S": 400.0, "M": 800.0, "L": 1600.0, "XL": 3200.0}

var g
var st: Dictionary = {}          # cached derived statistics
var firing := false
var fire_time := 0.0             # seconds the trigger has been held (beam charge-up)
var pulse_cd := 0.0
var charge_cd := 0.0
var thrust_vis := 0.0            # 0..1, drives flame length
var throttle := 0.0              # 0..1, how hard the stick asks for it (the engine's sound, also at top speed)
var lateral_vis := Vector2.ZERO  # RCS puffs
var turn_vis := 0.0
var door := 0.0                  # cargo door opening 0..1
var target_id := -1
var brownout := 1.0
var overheated := false
var tractor_budget := 0.0
var pulled: Array = []           # ore chunks currently in the tractor beam
var transfer_to: Dictionary = {} # unit receiving a cargo transfer
var transfer_flow := 0.0
var autopilot := false
var boost := false

func _init(game):
	g = game

func E(slot: String) -> Dictionary:
	var e: Dictionary = g.db.eq(slot, int(g.S.equipment.get(slot, 0)))
	if slot == "weapon" and g.get("sites") != null:
		return g.sites.capitals.makes.fitted_eq(slot, e)      # v0.55 local makes
	return e

## Specialisation rank (0..3) of the active hull for a mastery path.
func spec(path: String) -> int:
	var m: Dictionary = g.progress.mastery()
	if str(m.get("spec", "")) != path:
		return 0
	var lvl := int(g.progress.mastery_level())
	return 3 if lvl >= 5 else (2 if lvl >= 3 else (1 if lvl >= 1 else 0))

const DIG_K := 1.4               # a drill's damage over a laser's
const DIG_MARK := 0.1            # and what a mark of range adds to it instead
const DIG_SLACK := 10.0          # px off its tip that still count as touching
const DIG_FACE := 0.9            # radians off the bow it still bites

func compute():
	var S: Dictionary = g.S
	if g.get("first_ship") != null:
		g.first_ship.apply()
	var h: Dictionary = g.db.hull(int(S.hull_id))
	var pi := int(S.current)
	var envd: Dictionary = g.db.planets[pi].env
	var s := {}
	var mass := float(h.mass)
	var draw := 0.0
	for slot in g.db.slots:
		var e := E(slot)
		mass += float(e.get("mass", 0))
		if slot in ["scanner", "bay", "cooling", "aux", "cargo"]:
			draw += float(e.get("energy", 0)) * 0.5
	s.mass = mass
	var eng := E("engine")
	var expl := spec("exploration")
	var hid := int(S.hull_id)
	var lvl_e := Ups.mult(S, hid, "engine")
	var accel_env := float(envd.get("accel", 1.0))
	if E("aux").has("frost") or eng.name == "Cryo-hardened drive":
		accel_env = 1.0
	s.thrust = 9000.0 * float(h.thrust) * float(eng.thrust) * lvl_e * accel_env * (1.2 if expl >= 2 else 1.0)
	s.top = 200.0 * float(h.spd) * float(eng.speed) * lvl_e * (1.1 if expl >= 1 else 1.0) * (1.2 if expl >= 3 else 1.0)
	s.turn = float(h.turn) * float(eng.turn)
	# small per-ship mods (refit.gd): a few percent each
	s.top *= Refit.mult(S, hid, "speed")
	s.turn *= Refit.mult(S, hid, "turn")
	s.engine_energy = float(eng.energy) * (0.7 if expl >= 2 else 1.0)
	var haul := spec("hauling")
	s.cells = int(h.get("cargo", 10))
	# a cargo part adds at most the ship's own hold again
	var own: int = s.cells * CELL_UNITS
	s.cap = int((own * Ups.mult(S, hid, "cargo") + mini(int(E("cargo").cap), own)) * (1.4 if haul >= 3 else (1.2 if haul >= 1 else 1.0)) * Refit.mult(S, hid, "cargo"))
	var cm := 0.05
	if E("cargo").name == "Ore compactor":
		cm *= 0.5
	if haul >= 2:
		cm *= 0.7
	s.cargo_mass = cm
	var w := E("weapon")
	var ext := spec("extraction")
	var dmg := 45.0 * Ups.mult(S, hid, "laser") * float(h.get("mining", 1.0)) * float(w.dmg)
	dmg *= (1.15 if ext >= 1 else 1.0) * (1.25 if ext >= 3 else 1.0)
	if E("aux").has("overclock"):
		dmg *= 1.3
	s.dmg = dmg * (1.0 + g.fmod("mining_dmg")) * Refit.mult(S, hid, "mining")
	s.kind = str(w.kind)
	s.range = float(w.range) + Ups.mark(S, hid, "range") * Ups.RANGE
	if h.has("dig"):
		# a drill or a digging wheel in place of a laser: the tool you fit
		# drives it, it only cuts what it touches, and it cuts faster
		s.kind = "drill"
		s.range = float(h.dig) * float(g.flagship.FLIGHT_K.get(str(h.cls), 1.0)) + DIG_SLACK
		s.dmg *= DIG_K * (1.0 + DIG_MARK * Ups.mark(S, hid, "range"))
	var envE := float(envd.get("energy", 1.0))
	s.w_energy = float(w.energy) * envE
	s.w_heat = float(w.heat) * (1.5 if E("aux").has("overclock") else 1.0) * (0.8 if ext >= 2 else 1.0) * float(envd.get("heat", 1.0))
	s.mounts = int(h.mounts)
	s.pulse_rate = 0.12
	var r := E("reactor")
	s.reactor = float(r.output) * float(h.energy) * (1.0 + g.fmod("reactor"))
	s.capacitor = float(r.capacitor) * float(h.energy) * (1.3 if g.has_plan("capacitors") else 1.0)
	s.reactor_heat = float(r.get("heat", 0))
	var c := E("cooling")
	var cool_env := float(envd.get("cool", 1.0))
	if envd.has("heat") and E("aux").has("frost"):
		cool_env *= 1.15
	s.cool = float(c.cool) * float(h.cool) * (1.2 if g.has_plan("thermal_reg") else 1.0) * cool_env
	s.heat_cap = float(c.buffer)
	s.recycle = float(c.get("recycle", 0.0))
	var t := E("tractor")
	var lode := float(h.get("tractor", 1.0))
	s.reach = (float(t.reach) + Ups.mark(S, hid, "tractor") * Ups.REACH) * lode
	s.rate = float(t.rate) * Ups.mult(S, hid, "tractor") * lode * (1.0 + g.fmod("tractor"))
	s.streams = int(t.streams) + (2 if lode >= 1.5 else (1 if lode >= 1.2 else 0))
	s.tractor_energy = float(t.energy)
	var sc := E("scanner")
	s.scan = float(sc.range) * float(h.get("scan", 1.0)) * Refit.lot_k(S, hid, "scan") * (0.75 if envd.has("dark") else 1.0)
	s.labels = int(sc.get("labels", 0))
	s.shielded = sc.has("shield")
	s.reveal = sc.has("reveal")
	s.beacon = E("aux").has("rare_bonus")      # marks rare cores within scanner range (minimap.gd)
	var hunt := spec("hunting")
	s.rare = float(sc.rare) + float(E("aux").get("rare_bonus", 0.0)) + 0.4 * maxf(0.0, float(h.get("scan", 1.0)) - 1.0) + (0.15 if hunt >= 1 else 0.0) + (0.2 if hunt >= 3 else 0.0)
	s.draw = draw
	s.boost = float(E("aux").get("boost", 1.0))
	s.free_boost = expl >= 3
	s.pump = E("aux").has("pump")
	s.sale = float(E("aux").get("sale", 0.0))
	# fuel: bigger hulls carry more and burn more, so range per tank is
	# set by the Fuel tanks upgrade rather than the hull
	var mf := sqrt(float(h.mass) / 10.0)
	s.fuel_cap = 60.0 * mf * float(h.get("fuel", 1.0)) * Ups.mult(S, hid, "fuel")
	s.burn = 1.0 * mf * Refit.lot_k(S, hid, "burn")
	st = s
	if float(S.get("fuel", -1.0)) < 0.0 or float(S.fuel) > s.fuel_cap:
		S.fuel = s.fuel_cap
	if float(S.energy) > s.capacitor:
		S.energy = s.capacitor

## Combat gun sizes on the current hull: fixed guns, or turrets. Mining
## mounts (suffix "m") are not combat guns.
func guns(turrets := false) -> Array:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var out := []
	for sz in h.get("turrets" if turrets else "guns", []):
		if not str(sz).ends_with("m"):
			out.append(str(sz))
	return out

## Damage per second of a set of guns against a warship class: an XL gun
## loses most of its punch against a fighter it can't track.
func gun_dps(sizes: Array, cls: String) -> float:
	var tr := int(TARGET_RANK.get(cls, 1))
	var t := 0.0
	for sz in sizes:
		var miss := maxi(0, int(SIZE_RANK.get(sz, 0)) - tr)
		t += float(SIZE_DMG.get(sz, 1.0)) * maxf(0.35, 1.0 - 0.25 * miss)
	return t * GUN_DPS * Ups.mult(g.S, int(g.S.hull_id), "guns") * Refit.mult(g.S, int(g.S.hull_id), "guns") * [1.0, 1.1, 1.1, 1.2][spec("gunnery")] * Refit.mult(g.S, int(g.S.hull_id), "rate")

## Rental for the turrets that none of your companion bots crews.
func crew_fee() -> float:
	var t := 0.0
	var free: Array = g.companions.free_turrets() if g.get("companions") != null else guns(true)
	if g.get("crew") != null:
		free = free.slice(g.crew.gunners().size())      # your crew take the first ones
	for sz in free:
		t += float(CREW_FEE.get(sz, 400.0))
	return t

func mass_now() -> float:
	return float(st.mass) + g.total(g.S.cargo) * float(st.cargo_mass)

## ---- Cruise (v0.65): the fast-travel tier between regular flight and
## quantum. Hold Cruise: the drive spools for CRUISE_SPOOL seconds, then the
## ship flies at CRUISE_MULT times its top speed. No weapons, no mining, no
## tractor while cruising, and it drops out near rocks, stations, other
## ships or hostiles. The autopilot cruises on its own on long legs.
const CRUISE_MULT := 5.0
const CRUISE_SPOOL := 1.5
const CRUISE_CLEAR := 320.0      # nothing solid this close (plus the look ahead)
## Field cruise (v0.191): rocks near no longer drop you out of cruise. In an
## asteroid field the drive runs at FIELD_MULT times top speed (cruise is 5x,
## lightspeed far more) behind a deflector: the nav computer steers round
## the rocks ahead, and a rock you still touch glances off the field (you
## slide past it, no crash damage). Stations, ships and hostiles still block.
const FIELD_MULT := 3.5
const FIELD_LOOK := 0.45         # seconds of flight the rock avoidance looks ahead
const FIELD_STEER := 1.8         # how hard it steers round a rock ahead
var cruise_field := false        # the cruise under way is a field cruise
var field_k := 0.0               # 0..1 blend from open cruise to field cruise
## v0.86: thrust outside cruise (manoeuvring, dogfights, escorts, mining)
## burns 15% of what it did: a tank used to hold about a minute of full
## thrust, so one fight or a convoy escort left you drifting and paying the
## tug. Cruise burns as before (travel is what the tank is for); lightspeed
## uses its own drive fuel (universe.gd).
const MANOEUVRE_BURN := 0.15
const CRUISE_AUTO_R := 2600.0    # autopilot legs longer than this cruise
var cruise_spool := 0.0          # 0..CRUISE_SPOOL while the drive winds up
var cruise_k := 0.0              # 0..1 how far into cruise the ship is
var cruise_why := ""             # why cruise can't engage right now ("" = clear)
var cruise_auto := false         # the autopilot asks for cruise
var cruise_toggle := false       # cruise left on from the quick menu (pads)

func cruising() -> bool:
	return cruise_k > 0.05

## Why cruise is blocked here, or "" when it is clear to engage. With
## field_ok, rocks don't block it (field cruise); lightspeed still asks
## without, so it never spools inside a field.
func cruise_block(v: Vector2, field_ok := false) -> String:
	if float(g.S.fuel) <= 0.0:
		return "no fuel"
	if docking() or g.rescue_active():
		return "docking"
	if g.get("deep") != null and g.deep.inside():
		return "no room"
	if g.combat.flag_down() or (g.get("pilot") != null and g.pilot.engaged()):
		return "hostiles near"
	var p: Vector2 = g.S.player
	var look := p + v * 0.6
	var wi := int(g.S.current)
	if not field_ok:
		for q in [p, look]:
			if not g.rocks.query(wi, q, CRUISE_CLEAR).is_empty():
				return "rocks near"
	for b in bodies(wi):
		if p.distance_to(b[0]) < float(b[1]) + CRUISE_CLEAR or look.distance_to(b[0]) < float(b[1]) + CRUISE_CLEAR:
			return "too close to a station"
	return ""

func step_cruise(dt: float, v: Vector2) -> void:
	if float(g.S.fuel) <= 0.0:
		cruise_toggle = false
	var want: bool = Input.is_action_pressed("cruise") or cruise_auto or cruise_toggle
	cruise_why = cruise_block(v, true) if want else ""
	if want and cruise_why == "":
		cruise_field = in_field(v)
		cruise_spool = minf(CRUISE_SPOOL, cruise_spool + dt)
		if cruise_spool >= CRUISE_SPOOL:
			cruise_k = minf(1.0, cruise_k + dt / 0.8)
	else:
		cruise_spool = 0.0
		cruise_k = maxf(0.0, cruise_k - dt / (0.25 if cruise_why != "" else 0.6))
	field_k = move_toward(field_k, 1.0 if cruise_field else 0.0, dt / 0.6)
	if cruise_k <= 0.0:
		cruise_field = false

## Rocks round the ship or along its path: cruise here is a field cruise.
func in_field(v: Vector2) -> bool:
	var p: Vector2 = g.S.player
	var wi := int(g.S.current)
	for q in [p, p + v * 0.6]:
		if not g.rocks.query(wi, q, CRUISE_CLEAR).is_empty():
			return true
	return false

## The nav computer's steer in a field cruise: a sideways push away from the
## nearest rock on the line ahead. Returns the change to the velocity.
func field_avoid(p: Vector2, v: Vector2, dt: float) -> Vector2:
	var sp := v.length()
	if sp < 1.0:
		return Vector2.ZERO
	var fwd := v / sp
	var ahead := sp * FIELD_LOOK
	var push := Vector2.ZERO
	var wi := int(g.S.current)
	for r in g.rocks.query(wi, p + fwd * ahead * 0.5, ahead * 0.5 + 60.0):
		var rel: Vector2 = Vector2(r.p) - p
		var along := rel.dot(fwd)
		if along <= 0.0 or along > ahead:
			continue
		var side := rel - fwd * along
		var clear := float(r.size) * ROCK_SOLID + solid_r() + 24.0
		var off := side.length()
		if off >= clear:
			continue
		var away := -side / off if off > 0.01 else fwd.orthogonal()
		push += away * (1.0 - off / clear) * (1.0 - along / ahead)
	if push == Vector2.ZERO:
		return Vector2.ZERO
	return push.limit_length(1.0) * sp * FIELD_STEER * dt * field_k * cruise_k

## Flight. dir = desired direction (input or autopilot), length 0..1.
func fly(dir: Vector2, dt: float):
	var S: Dictionary = g.S
	var v: Vector2 = S.velocity
	var accel := float(st.thrust) / mass_now()
	var top := float(st.top)
	var dry := float(S.fuel) <= 0.0
	if dry or g.rescue_active() or docking():      # the docking approach flies her, not you
		dir = Vector2.ZERO
	step_cruise(dt, v)
	if cruise_k > 0.0:
		var mult := lerpf(CRUISE_MULT, FIELD_MULT, field_k)
		top *= lerpf(1.0, mult, cruise_k)
		accel *= lerpf(1.0, mult * 0.8, cruise_k)
	boost = not dry and cruise_k <= 0.0 and Input.is_action_pressed("boost") and (g.controls == null or not g.controls.ui_captures_any()) and float(st.boost) > 1.0 and (float(S.energy) > 5.0 or st.free_boost) and (g.get("damage") == null or g.damage.boost_ok())
	var surge: bool = g.get("ults") != null and g.ults.surging()     # the Ace Surge (ultimates.gd)
	if surge:
		top *= g.ults.top_mult()
	if boost:
		top *= float(st.boost)
		accel *= 1.5
		if not st.free_boost and not surge:
			S.energy = float(S.energy) - 25.0 * dt
	accel *= brownout_factor()
	top *= g.freight.drag()         # a train of containers (freight.gd)
	var rfx = g.get("rfx")
	if rfx != null:
		top *= rfx.speed_mult()     # region effects (region_fx.gd)
	if g.get("gentle") != null:
		top *= g.gentle.wake_mult()      # behind a whale (gentle.gd)
	if g.get("pilot") != null:
		var em: float = g.pilot.engine_mult()
		accel *= em
		top *= lerpf(1.0, em, 0.5)
	if v.length() > top * 1.05:
		# dropping out of cruise sheds the extra speed fast
		v = v.limit_length(lerpf(v.length(), top, minf(1.0, dt * 2.5)))
	var turn_rate: float = float(st.turn) * 1.6 / sqrt(mass_now() / 12.0) * lerpf(1.0, 0.4, cruise_k) * g.freight.helm()
	throttle = 0.0 if dry else clampf(dir.length(), 0.0, 1.0)
	var facing := float(S.facing)
	var want_face := facing
	if dir.length() > 0.05:
		want_face = dir.angle()
	if firing and target_id >= 0:
		var r: Dictionary = g.rocks.by_id(int(S.current), target_id)
		if not r.is_empty():
			want_face = (r.p - S.player).angle()
	elif g.get("salvage") != null and g.salvage.jet.working:
		# the salvage laser is a heavy thing to swing (salvage_beam.gd)
		want_face = g.salvage.jet.face()
		turn_rate = g.salvage.jet.turn_rate(turn_rate)
	# v0.71: in a fight the nose follows the pointer (or the pip of the ship
	# you are shooting at) while WASD strafes; a tap of the afterburner
	# throws the ship sideways (dogfight.gd)
	var df = g.get("dogfight")
	var fight: bool = df != null and cruise_k <= 0.0 and not dry and (df.in_fight() or g.life.hunting() or g.drifter.takes() or g.gentle.hunting())
	if fight:
		var wf = df.want_face()
		if wf != null:
			want_face = float(wf)
			turn_rate *= 1.35
		if Input.is_action_just_pressed("boost"):
			v += df.try_dash(dir, top)
	if not autopilot and not dry:
		g.sroll.listen()
	var diff := wrapf(want_face - facing, -PI, PI)
	var step := clampf(diff, -turn_rate * dt, turn_rate * dt)
	facing += step
	turn_vis = lerpf(turn_vis, signf(step) if absf(diff) > 0.05 else 0.0, minf(1.0, dt * 8))
	S.facing = facing
	var assist: bool = g.settings.get("assist", true)
	var thrust_dir := Vector2.ZERO
	if dry:
		# no fuel, no thrust: the ship drifts and slowly loses way
		v *= exp(-0.25 * dt)
	elif assist:
		var target_v := dir.limit_length(1.0) * top
		var dv := target_v - v
		var maxdv := accel * dt * 1.6
		thrust_dir = dv.normalized() if dv.length() > 1.0 else Vector2.ZERO
		v += dv.limit_length(maxdv)
	else:
		# decoupled (assist off): momentum carries you on. The main engine
		# pushes along the nose; RCS pushes any way, weaker. To stop fast,
		# flip the nose against your drift and burn.
		var fwd := Vector2.from_angle(facing)
		if dir.length() > 0.05:
			var align := maxf(0.0, fwd.dot(dir.normalized()))
			v += fwd * accel * align * dt
			v += dir.normalized() * accel * (0.5 if fight else 0.35) * dt # lateral RCS
			thrust_dir = dir.normalized()
		v *= exp(-0.12 * dt)
		v = v.limit_length(top * 1.3)
	if field_k > 0.0 and cruise_k > 0.0:
		# field cruise: the nav computer bends the line round rocks ahead
		var spd := v.length()
		v = (v + field_avoid(S.player, v, dt)).limit_length(spd)
	S.velocity = v
	var fwdv := Vector2.from_angle(facing)
	thrust_vis = lerpf(thrust_vis, clampf(thrust_dir.dot(fwdv), 0.0, 1.0) * (1.5 if boost else 1.0), minf(1.0, dt * 10))
	lateral_vis = lateral_vis.lerp(thrust_dir.rotated(-facing) if thrust_dir.dot(fwdv) < 0.6 else Vector2.ZERO, minf(1.0, dt * 10))
	# fuel burns with thrust; boosting burns it three times as fast
	var used := thrust_dir.length()
	if not dry and used > 0.0:
		# cruise burns 1.5x per second at 5x the speed: far cheaper per distance
		S.fuel = maxf(0.0, float(S.fuel) - float(st.burn) * used * (3.0 * MANOEUVRE_BURN if boost else lerpf(MANOEUVRE_BURN, 1.5, cruise_k)) * (rfx.fuel_mult() if rfx != null else 1.0) * dt)
	# flight-control border: an invisible limit around the station that the
	# player ship cannot cross (vehicles can); it pushes back softly
	var p: Vector2 = S.player + v * dt + g.sroll.slide()
	var lim := border()
	var bc := border_centre()
	if p.distance_to(bc) > lim:
		var n := (p - bc).normalized()
		p = bc + n * lim
		var out := v.dot(n)
		if out > 0.0:
			v -= n * out * 1.6
		S.velocity = v
		border_hit = 1.0
	# while the docking approach flies you in along the lane, the hangar door
	# sits inside the solid hull: collisions would push you back out of the
	# door forever, so the approach owns the ship until the hangar takes over
	if not docking() and not g.deep.inside():     # (galaxy/deep/ has its own rock and its own bodies)
		p = collide(p, dt)
	S.player = p
	border_hit = maxf(0.0, border_hit - dt * 1.5)
	return used

# ------------------------------------------------------------ collisions
## The ship is solid: asteroids, your base, trade stations, buildings and
## other ships push it out, it loses the speed it had into them and bounces
## a little. The faster you were closing, the harder it hits (damage.crash):
## docking nudges do nothing, a boosted head-on crash is serious. Against a
## ship the closing speed is relative, so two ships ramming each other add up.
const SHIP_R := 13.0
const ROCK_SOLID := 0.8        # share of a rock's radius that is solid
const BOUNCE := 0.25
## Hulls against each other and rocks: this share of the half beam is solid.
## Yours counts less, and stays within these limits (stations keep SHIP_R, so
## every hull can still dock).
const BEAM_K := 0.8
const OWN_BEAM_K := 0.6
const SOLID_MAX := 24.0
## The step in damage per size apart (combat.SIZE): a fighter ramming a
## capital ship comes off worse.
const SHIP_SIZE_RANK := {"small": 0, "light": 1, "medium": 2, "heavy": 3, "capital": 4}
const SIZE_STEP := 1.6
var bump_t := 0.0
var ship_seen := {}            # warship id -> last position (runtime: their velocity)

## Solid round bodies at this planet other than rocks: [centre, radius].
func bodies(wi: int) -> Array:
	var out: Array = []
	if g.get("base") != null and g.base.hub_kind(wi) != "none":
		out.append([Vector2.ZERO, g.base_hull.CORE_R if g.base_hull.on(wi) else g.industry.HUB_BODY_R])
	if g.get("exchange") != null:
		out.append_array(g.exchange.bodies(wi))
	out.append_array(g.mothers.bodies(wi))
	out.append_array(g.dens.bodies(wi))
	out.append_array(g.fermata.bodies(wi))
	out.append_array(g.yards.bodies(wi))
	out.append_array(g.casino.space.bodies(wi))
	for b in g.S.worlds[wi].structures:
		out.append([b.p, 30.0 if g.db.struct_by_key.get(b.key, {}).has("field") else 36.0])
	return out

## The exchange's docking approach is flying the ship in (exchange_dock.gd).
func docking() -> bool:
	var ex = g.get("exchange")
	return ex != null and "appr" in ex and not (ex.appr as Dictionary).is_empty()

## How far your hull keeps rocks and other ships from its middle.
func solid_r() -> float:
	var df = g.get("dogfight")
	return clampf(df.my_half().y / df.OWN_K * OWN_BEAM_K, SHIP_R, SOLID_MAX) if df != null else SHIP_R

## Small rocks hurt less than big ones.
static func rock_k(size: float) -> float:
	return clampf(size / 30.0, 0.4, 1.0)

## Damage share for a ship of size `mine` hitting one of size `theirs`.
static func size_k(mine: String, theirs: String) -> float:
	return clampf(pow(SIZE_STEP, int(SHIP_SIZE_RANK.get(theirs, 1)) - int(SHIP_SIZE_RANK.get(mine, 1))), 0.4, 2.0)

## Ships you can hit: not your own fleet (it flies in formation round you)
## and not disabled hulks (you fly over those to strip them).
func solid_ship(s: Dictionary) -> bool:
	if s.has("row"):
		return false         # a fleet battle is too crowded to be a pinball table
	return str(s.fac) != "you" and not s.get("disabled", false)

func collide(p: Vector2, dt := 0.016) -> Vector2:
	var S: Dictionary = g.S
	var wi := int(S.current)
	var v: Vector2 = S.velocity
	var hit := 0.0            # hardest closing speed this frame
	var hit_k := 1.0
	var hit_at := p
	var rammed: Dictionary = {}
	var own := solid_r()
	for r in g.rocks.query(wi, p, own + 4.0):
		var rr := float(r.size) * ROCK_SOLID + own
		var d: Vector2 = p - r.p
		var dl := d.length()
		if dl < rr:
			var n := d / dl if dl > 0.01 else Vector2.DOWN
			p = r.p + n * rr
			var into := -v.dot(n)
			if into > 0.0 and cruise_field and cruise_k > 0.0:
				# the deflector: slide along the rock, no bounce, no damage
				v += n * into
				continue
			if into > 0.0:
				v += n * into * (1.0 + BOUNCE)
				if into > hit:
					hit = into
					hit_k = rock_k(float(r.size))
					hit_at = r.p
	for b in bodies(wi):
		var c: Vector2 = b[0]
		var rr2: float = float(b[1]) + SHIP_R
		var d2: Vector2 = p - c
		var dl2 := d2.length()
		if dl2 < rr2:
			var n2 := d2 / dl2 if dl2 > 0.01 else Vector2.DOWN
			p = c + n2 * rr2
			var into2 := -v.dot(n2)
			if into2 > 0.0:
				v += n2 * into2 * (1.0 + BOUNCE)
				if into2 > hit:
					hit = into2
					hit_k = 1.0
					hit_at = c
	# other ships: relative velocity (theirs from how far they moved)
	var seen := {}
	var mine: String = g.combat.flag_size()
	for s in S.worlds[wi].get("warships", []):
		var sp: Vector2 = s.p
		var sid := int(s.id)
		var sv := Vector2.ZERO
		if ship_seen.has(sid) and dt > 0.0:
			sv = (sp - (ship_seen[sid] as Vector2)) / dt
			if sv.length() > 1500.0:   # jumped (spawned, warped): not a speed
				sv = Vector2.ZERO
		seen[sid] = sp
		if not solid_ship(s):
			continue
		var theirs: String = g.combat.SIZE.get(str(s.cls), "light")
		# a hull is a long body: the nearest point of its spine, then its beam
		var hs: Vector2 = g.dogfight.half(s)
		var beam := minf(hs.x, hs.y) * BEAM_K
		var spine := (Vector2(hs.x - beam, 0.0) if hs.x >= hs.y else Vector2(0.0, hs.y - beam)).rotated(float(s.get("a", 0.0)))
		var mid := Geometry2D.get_closest_point_to_segment(p, sp - spine, sp + spine)
		var rr3: float = beam + own
		var d3: Vector2 = p - mid
		var dl3 := d3.length()
		if dl3 < rr3:
			var n3 := d3 / dl3 if dl3 > 0.01 else Vector2.DOWN
			p = mid + n3 * rr3
			var into3 := -(v - sv).dot(n3)
			if into3 > 0.0:
				v += n3 * into3 * (1.0 + BOUNCE)
				if into3 > hit:
					hit = into3
					hit_k = size_k(mine, theirs)
					hit_at = mid
					rammed = s
	ship_seen = seen
	S.velocity = v
	bump_t = maxf(0.0, bump_t - dt)
	if hit > g.damage.CRASH_SAFE and bump_t <= 0.0:
		bump_t = 0.4
		g.shake(minf(10.0, hit / 35.0))
		g.damage.crash(hit, hit_k, hit_at)
		if not rammed.is_empty() and rammed in S.worlds[wi].warships:
			_ram(wi, rammed, hit, mine)
	return p

## The ship you rammed takes the same share of its own hull, by size.
## Ramming counts as an attack (the law sees it like gunfire).
func _ram(wi: int, s: Dictionary, into: float, mine: String):
	var theirs: String = g.combat.SIZE.get(str(s.cls), "light")
	var frac: float = g.damage.crash_frac(into, float(st.top)) * size_k(theirs, mine)
	var amt: float = frac * g.combat.hp_cap(s)
	if amt >= 0.5:
		g.combat.player_damage(wi, s, amt)

## Autopilot: how far short of `dest` to stop. Docking targets sit at the
## centre of a solid station, so it parks just off the hull instead of
## flying into it.
func standoff(dest: Vector2) -> float:
	var best := 0.0
	for b in bodies(int(g.S.current)):
		if (b[0] as Vector2).distance_to(dest) < float(b[1]):
			best = maxf(best, float(b[1]) + SHIP_R + 30.0 - (b[0] as Vector2).distance_to(dest))
	return best

## Autopilot: steer the wanted direction round rocks ahead, so a long
## autopilot run across the belt doesn't end in a crash.
const AVOID_LOOK := 1.2         # seconds ahead
func avoid(dir: Vector2, dest := Vector2.INF) -> Vector2:
	if dir.length() < 0.05:
		return dir
	var S: Dictionary = g.S
	var p: Vector2 = S.player
	var fwd := dir.normalized()
	var look := clampf((S.velocity as Vector2).length() * AVOID_LOOK, 60.0, 360.0)
	var push := Vector2.ZERO
	# a station exchange is a ring of docks with pockets a ship can fly into
	# and wedge in: legs that pass it go round the whole thing
	var ex = g.get("exchange")
	if ex != null and not docking():
		var xr: float = float(ex.BODY_R) + 60.0
		for c in ex.spots(int(S.current)):
			var to_c: Vector2 = (c as Vector2) - p
			if to_c.length() < xr or (dest != Vector2.INF and (dest as Vector2).distance_to(c) < xr + float(ex.LANE)):
				continue
			var ahead_c := to_c.dot(fwd)
			if ahead_c <= 0.0 or to_c.length() - xr > 1500.0:
				continue
			var side_c := to_c - fwd * ahead_c
			var clear_c := xr + SHIP_R + 40.0
			if side_c.length() >= clear_c:
				continue
			var away_c := -side_c.normalized() if side_c.length() > 0.5 else fwd.orthogonal()
			# steer harder the closer the edge gets
			var near_k := clampf(1.0 - (to_c.length() - xr) / 1500.0, 0.15, 1.0)
			push += away_c * (1.0 - side_c.length() / clear_c + 0.35) * near_k * 3.0
	for r in g.rocks.query(int(S.current), p + fwd * look * 0.5, look * 0.5 + solid_r()):
		var to: Vector2 = r.p - p
		var ahead := to.dot(fwd)
		if ahead <= 0.0 or ahead > look:
			continue
		var side := to - fwd * ahead
		var clear := float(r.size) * ROCK_SOLID + solid_r() + 14.0
		if side.length() >= clear:
			continue
		var away := -side.normalized() if side.length() > 0.5 else fwd.orthogonal()
		push += away * (1.0 - side.length() / clear) * (1.0 - ahead / look) * 2.0
	# stations, the exchange's ring and docks, and structures are solid too:
	# without this the autopilot flew into the exchange and wedged itself
	# between its ring and a dock wall for good
	for b in bodies(int(S.current)):
		var to2: Vector2 = (b[0] as Vector2) - p
		var br := float(b[1])
		var ahead2 := to2.dot(fwd)
		if ahead2 <= -br or ahead2 > look + br:
			continue
		var side2 := to2 - fwd * ahead2
		var clear2 := br + SHIP_R + 24.0
		if side2.length() >= clear2:
			continue
		var away2 := -side2.normalized() if side2.length() > 0.5 else fwd.orthogonal()
		push += away2 * (1.0 - side2.length() / clear2) * clampf(1.0 - (ahead2 - br) / look, 0.2, 1.0) * 2.5
	if unstick_t > 0.0:
		push += unstick_dir * 3.0
	if push == Vector2.ZERO:
		return dir
	return (fwd + push).normalized() * dir.length()

## Autopilot stuck check: thrusting while the ship has hardly moved for a
## while means it is pinned against something (a collision keeps eating the
## speed, so the velocity alone doesn't show it); back off and slide out
## sideways for a moment.
var stuck_t := 0.0
var stuck_from := Vector2.INF
var unstick_t := 0.0
var unstick_dir := Vector2.ZERO
func step_unstick(dt: float, dir: Vector2):
	unstick_t = maxf(0.0, unstick_t - dt)
	if dir.length() < 0.5 or unstick_t > 0.0:
		stuck_t = 0.0
		stuck_from = Vector2.INF
		return
	if stuck_from == Vector2.INF or g.S.player.distance_to(stuck_from) > 40.0:
		stuck_from = g.S.player
		stuck_t = 0.0
		return
	stuck_t += dt
	if stuck_t > 1.5:
		stuck_t = 0.0
		stuck_from = Vector2.INF
		unstick_t = 1.6
		unstick_dir = (dir.normalized().orthogonal() * (1.0 if randf() < 0.5 else -1.0) - dir.normalized() * 1.2).normalized()

## Radius of the flight-control border around the station.
## The flight area is a circle round the planet: the whole ring and open
## space beyond it (it used to be a small circle round the station).
const BORDER_MARGIN := 3000.0   # 1400 before v0.65

func border() -> float:
	if g.get("deep") != null and g.deep.inside():
		return INF
	if g.get("law") != null and g.law.in_prison():
		return float(g.law.border_override()[1])
	return float(g.rocks.ring(int(g.S.current)).out) + BORDER_MARGIN + g.msiege.margin(int(g.S.current))

func border_centre() -> Vector2:
	if g.get("law") != null and g.law.in_prison():
		return g.law.yard()
	return g.rocks.ring(int(g.S.current)).c

var border_hit := 0.0      # 1 on contact, fades; drives the shimmer

## Fuel to fly home the way R does: the autopilot cruises legs longer than
## CRUISE_AUTO_R (5x the speed for 1.5x the burn) and flies the last
## CRUISE_AUTO_R at normal speed, with a 25% margin. Before v0.70 this
## assumed the whole trip at normal speed, so the bingo warning fired far
## too early in the bigger space.
func fuel_to_home() -> float:
	var d: float = g.fuel.pump_dist()
	var slow := minf(d, CRUISE_AUTO_R)
	var fast := maxf(0.0, d - CRUISE_AUTO_R)
	var per := float(st.burn) / maxf(1.0, float(st.top))
	return (slow * MANOEUVRE_BURN + fast * 1.5 / CRUISE_MULT) * per * 1.25 + 2.0

func brownout_factor() -> float:
	return brownout

## Reactor, capacitor, heat. demand_w = weapon fraction active this frame.
func power(dt: float, weapon_on: bool, thrusting: float, pulling: bool):
	var S: Dictionary = g.S
	var demand := float(st.draw)
	if weapon_on:
		demand += float(st.w_energy)
	demand += float(st.engine_energy) * thrusting * 1.5
	if pulling:
		demand += float(st.tractor_energy)
	var regen := float(st.reactor)
	var e := float(S.energy) + (regen - demand) * dt
	if e <= 0.0:
		brownout = clampf(regen / maxf(0.01, demand), 0.25, 1.0)
		e = 0.0
	else:
		brownout = 1.0
	var h := float(S.heat)
	if weapon_on:
		h += float(st.w_heat) * dt * (g.abilities.heat_mult() if g.get("abilities") != null else 1.0)   # Overdrive
	h += float(st.reactor_heat) * dt
	var removed := minf(h, float(st.cool) * dt)
	h -= removed
	e += removed * float(st.recycle)
	S.energy = clampf(e, 0.0, float(st.capacitor))
	S.heat = maxf(0.0, h)
	if h >= float(st.heat_cap):
		if not overheated:
			g.notify("Weapon overheated: output reduced until it cools", Color("#ff8a4a"))
			g.audio.play("overheat", S.player)
		overheated = true
	elif h < float(st.heat_cap) * 0.6:
		overheated = false

## What a mining tool does on this ship with the trigger held: its full
## damage a second, what it settles at once the reactor and cooling reach
## their limit, and the cheapest shop parts that would fix that. w: a weapon
## from content.json, the fitted one when left out.
func sustained(w := {}) -> Dictionary:
	var fit := E("weapon")
	var e: Dictionary = fit if w.is_empty() else w
	var peak := float(st.dmg) * float(e.dmg) / float(fit.dmg)
	var demand := float(st.draw) + float(st.w_energy) * float(e.energy) / float(fit.energy)
	var heat := float(st.reactor_heat) + float(st.w_heat) * float(e.heat) / float(fit.heat)
	var regen := float(st.reactor) + minf(heat, float(st.cool)) * float(st.recycle)
	var hold := peak
	var needs: Array = []
	if demand > regen:
		hold *= clampf(regen / demand, 0.25, 1.0)
		needs.append(_cheapest("reactor", "output", demand * float(E("reactor").output) / maxf(0.01, float(st.reactor)), "a stronger reactor"))
	if heat > float(st.cool):
		hold *= OVERHEAT
		needs.append(_cheapest("cooling", "cool", heat * float(E("cooling").cool) / maxf(0.01, float(st.cool)), "stronger cooling"))
	return {"peak": peak, "hold": hold, "needs": needs}

func _cheapest(slot: String, stat: String, want: float, none: String) -> String:
	var best := {}
	for e in g.db.data.EQUIPMENT[slot]:
		if not e.get("craft", 0) and float(e.get(stat, 0.0)) >= want and (best.is_empty() or float(e.cost) < float(best.cost)):
			best = e
	return none if best.is_empty() else str(best.name)

func weapon_factor() -> float:
	return brownout * (OVERHEAT if overheated else 1.0)

const BEAM_COLORS := {"beam": "#a1ffe1", "plasma": "#ff8a3d", "charge": "#ffd27a", "lance": "#ff7ad9", "pulse": "#9fe8ff", "pierce": "#e0a0ff", "chain": "#a0c8ff", "wide": "#ffe08a", "graviton": "#b38cff", "drill": "#ffc070"}

func beam_color() -> Color:
	var w := E("weapon")
	if digs():
		return Color(BEAM_COLORS.drill)
	if w.name == "Heavy mining laser":
		return Color("#7fd8ff")
	if w.name == "Thermal lance":
		return Color("#ffd27a")
	return Color(BEAM_COLORS.get(str(st.kind), "#a1ffe1"))

func muzzle_world(i: int) -> Vector2:
	if g.mfx != null and g.mfx.active():
		return g.mfx.tip(i)
	var S: Dictionary = g.S
	if g.vworld and g.vworld.has_hull():
		var vm: Array = g.vworld.layer.anchor(g.vworld.hull_name(), "muzzle", S.player, float(S.facing), g.vworld.hull_scale())
		if not vm.is_empty():
			return vm[i % vm.size()]
	return S.player + Vector2.from_angle(float(S.facing)) * 10.0

## The ship you fly has a mining laser (db.gd mines).
func can_mine() -> bool:
	return g.db.mines(int(g.S.hull_id))

## It mines with a drill or a wheel, up against the rock, and has no laser.
func digs() -> bool:
	return str(st.get("kind", "")) == "drill"

## The mining ships you own that you could fly instead, best first.
func miners() -> Array:
	var out: Array = g.S.hull_owned.filter(func(i): return g.db.mines(int(i)) and (g.get("ownership") == null or g.ownership.at_hand(int(i)) > 0))
	out.sort_custom(func(a, b): return float(g.db.hull(int(a)).get("mining", 1.0)) > float(g.db.hull(int(b)).get("mining", 1.0)))
	return out

## What to fly to mine, for a contract or a hint: "" when this ship can.
func mine_hint() -> String:
	if can_mine():
		return ""
	var own := miners()
	return "Needs a mining ship: fly your %s." % g.db.hull(int(own[0])).name if not own.is_empty() else "Needs a mining ship."

var told_t := -99.0              # when you were last told this ship can't mine

## Select a target: mouse aim or the nearest rock (sticky).
func pick_target(aim: bool, mouse: Vector2) -> Dictionary:
	return _rock_at(aim, mouse) if can_mine() else {}

func _rock_at(aim: bool, mouse: Vector2) -> Dictionary:
	var wi := int(g.S.current)
	var range_v := float(st.range)
	if aim:
		var r: Dictionary = g.rocks.nearest(wi, mouse, 90.0)
		if not r.is_empty() and g.S.player.distance_to(r.p) <= range_v + float(r.size):
			return r
		return {}
	var cur: Dictionary = g.rocks.by_id(wi, target_id)
	if not cur.is_empty() and g.S.player.distance_to(cur.p) <= range_v + float(cur.size) + 20.0:
		return cur
	return g.rocks.nearest(wi, g.S.player, range_v + 30.0)

func fire(dt: float, trigger: bool, aim: bool, mouse: Vector2) -> bool:
	pulse_cd = maxf(0.0, pulse_cd - dt)
	charge_cd = maxf(0.0, charge_cd - dt)
	if cruising() or g.lightspeed.busy():
		trigger = false              # no weapons or mining in cruise or at lightspeed
	elif trigger and g.crack.lets_go():
		trigger = false
	if not trigger:
		fire_time = 0.0
		firing = false
		target_id = -1
		g.crack.ease_off(dt)
		return false
	var r := pick_target(aim, mouse)
	if r.is_empty():
		if fire_time <= 0.0 and not can_mine() and float(g.time) - told_t > 20.0 and not _rock_at(aim, mouse).is_empty():
			told_t = float(g.time)
			g.notify("The %s can't mine. %s" % [g.db.hull(int(g.S.hull_id)).name, mine_hint()], Color("#ffd27a"))
		elif fire_time <= 0.0 and digs() and float(g.time) - told_t > 20.0 and not g.rocks.nearest(int(g.S.current), g.S.player, float(st.range) + 160.0).is_empty():
			told_t = float(g.time)
			g.notify("The %s digs. Fly right up to the rock." % g.db.hull(int(g.S.hull_id)).name, Color("#ffd27a"))
		firing = false
		fire_time = 0.0
		g.crack.ease_off(dt)
		return false
	firing = true
	target_id = int(r.id)
	fire_time += dt
	var wi := int(g.S.current)
	var charge := clampf(fire_time / 0.25, 0.15, 1.0)
	var dps := float(st.dmg) * weapon_factor()
	if g.get("jobs") != null:
		dps *= g.jobs.laser_jam()     # v0.47: pirates close by jam the laser
	var flags := 0
	if st.kind in ["lance", "graviton"]:
		flags |= 1
	if st.has("formation"):
		flags |= 2
	# a big rock is worked by its charge (fracture.gd)
	dps *= g.crack.push(dt, r, dps, flags)
	if dps <= 0.0:
		return true                   # it blew
	var col := beam_color()
	var origin := muzzle_world(0)
	var width := clampf(log(dps) * 0.55, 1.5, 9.0)
	match str(st.kind):
		"beam", "lance", "plasma", "graviton":
			var d := dps * dt * charge
			if st.kind == "plasma" and float(r.size) >= 30:
				d *= 1.4
			hit(wi, r, d, origin, flags)
			g.add_beam(origin, bite(r, origin), col, width * (1.6 if st.kind == "plasma" else 1.0) * charge, str(st.kind), true)
			if st.kind == "graviton":
				for o in g.rocks.query(wi, g.S.player, 220.0, true):
					o.v = o.get("v", Vector2.ZERO) + (g.S.player - o.p).normalized() * 220.0 * dt
			# extra weapon mounts fire secondary beams at neighbours
			var others: Array = g.rocks.query(wi, r.p, 140.0)
			var m := 1
			for o in others:
				if m >= int(st.mounts):
					break
				if o == r or g.S.player.distance_to(o.p) > float(st.range) + float(o.size):
					continue
				var mo := muzzle_world(m)
				hit(wi, o, d * 0.6, mo, flags)
				g.add_beam(mo, bite(o, mo), col, width * 0.7 * charge, str(st.kind), true)
				m += 1
		"drill":
			_dig(wi, r, dps * dt * charge, flags)
		"pulse":
			var rate := float(st.pulse_rate)
			while pulse_cd <= 0.0:
				pulse_cd += rate
				var n := int(st.mounts)
				for k in range(n):
					var crit := randf() < 0.15
					var dd := dps * rate * (2.0 if crit else 1.0) / n * (1.0 + 0.25 * (n - 1))
					g.add_shot({"p": muzzle_world(k), "t": int(r.id), "dmg": dd, "kind": "pulse", "col": col, "speed": 1400.0, "crit": crit, "flags": flags})
				g.audio.play("pulse", g.S.player, -8.0)
				g.mfx.kick()
		"charge":
			if charge_cd <= 0.0:
				charge_cd = 1.0
				g.add_shot({"p": origin, "t": int(r.id), "dmg": dps * 1.0 * (1.0 + 0.25 * (int(st.mounts) - 1)), "kind": "charge", "col": col, "speed": 620.0, "flags": flags})
				g.audio.play("launch", g.S.player)
				g.mfx.kick()
		"pierce":
			var dir = (r.p - origin).normalized()
			var end = origin + dir * float(st.range)
			var mult := 1.0 + 0.25 * (int(st.mounts) - 1)
			for o in g.rocks.query(wi, origin + dir * float(st.range) * 0.5, float(st.range) * 0.5 + 40.0):
				var q := Geometry2D.get_closest_point_to_segment(o.p, origin, end)
				if q.distance_to(o.p) <= float(o.size):
					hit(wi, o, dps * dt * charge * mult, origin, flags)
			g.add_beam(origin, end, col, width * charge, "pierce", true)
		"chain":
			var cur := r
			var from := origin
			var strength := 1.0 + 0.25 * (int(st.mounts) - 1)
			var hitset := {}
			for hop in range(5):
				hit(wi, cur, dps * dt * charge * strength, from, flags)
				g.add_beam(from, cur.p, col, width * strength * 0.8, "chain", true)
				hitset[int(cur.id)] = true
				strength *= 0.6
				var nxt: Dictionary = g.rocks.nearest(wi, cur.p, 120.0, func(o): return not hitset.has(int(o.id)))
				if nxt.is_empty():
					break
				from = cur.p
				cur = nxt
		"wide":
			var fwd = (r.p - origin).normalized()
			var mult := 1.0 + 0.25 * (int(st.mounts) - 1)
			var n := 0
			for o in g.rocks.query(wi, origin, float(st.range)):
				var to: Vector2 = o.p - origin
				if to.normalized().dot(fwd) > 0.82 and to.length() <= float(st.range) + float(o.size):
					hit(wi, o, dps * dt * charge * mult, origin, flags)
					if n < 6:
						g.add_beam(origin, o.p, col, width * 0.7, "wide", true)
					n += 1
			g.add_beam(origin, origin + fwd.rotated(0.6) * float(st.range), Color(col, 0.25), 1.0, "wide")
			g.add_beam(origin, origin + fwd.rotated(-0.6) * float(st.range), Color(col, 0.25), 1.0, "wide")
	return true

## The drill on rock r, and on the ones pressed up beside it.
func _dig(wi: int, r: Dictionary, d: float, flags: int):
	var S: Dictionary = g.S
	var off := absf(angle_difference(float(S.facing), (r.p - S.player).angle()))
	if off > DIG_FACE:
		return                    # still swinging round to it
	var from: Vector2 = S.player
	hit(wi, r, d, from, flags)
	if g.mfx != null and g.vworld != null:
		g.mfx.dig(r)
	var m := 1
	for o in g.rocks.query(wi, r.p, 140.0):
		if m >= int(st.mounts):
			break
		if o == r or S.player.distance_to(o.p) > float(st.range) + float(o.size) or absf(angle_difference(float(S.facing), (o.p - S.player).angle())) > DIG_FACE:
			continue
		hit(wi, o, d * 0.6, from, flags)
		if g.mfx != null and g.vworld != null:
			g.mfx.dig(o)
		m += 1

## Where a beam from `from` meets the rock: on its near face, not its centre.
## In the voxel view rocks have height, so the bite is raised onto their
## sunlit flank (purely where the beam is drawn; damage is unchanged).
func bite(r: Dictionary, from: Vector2) -> Vector2:
	var p: Vector2 = r.p + (from - r.p).normalized() * float(r.size) * 0.45
	if g.vworld:
		p.y -= float(r.size) * 0.45 * g.vworld.layer.view_tan
	return p

func hit(wi: int, r: Dictionary, d: float, from: Vector2, flags: int):
	var size := float(r.size)
	if int(r.id) != g.crack.rid and g.crack.big(r):
		d *= g.crack.COLD             # only the rock you work has a charge in it
	g.rocks.damage(wi, r, d, from, true, flags, true)
	if randf() < 0.35:
		var p: Vector2 = r.p + (from - r.p).normalized() * size * 0.85
		g.fx_spark(p, beam_color(), d)

## Tractor beam: pull up to `streams` chunks, accelerating them into the hold.
func tractor(dt: float) -> bool:
	var S: Dictionary = g.S
	if cruising() or g.lightspeed.busy():
		return false
	var wi := int(S.current)
	var room: int = int(st.cap) - g.total(S.cargo)
	pulled.clear()
	if room <= 0:
		door = maxf(0.0, door - dt * 2)
		return false
	tractor_budget = minf(float(st.rate), tractor_budget + float(st.rate) * dt)
	var near: Array = g.rocks.query(wi, S.player, float(st.reach), true)
	near.sort_custom(func(a, b): return S.player.distance_squared_to(a.p) < S.player.distance_squared_to(b.p))
	var hold: Array = S.cargo
	var any := false
	for o in near:
		if pulled.size() >= int(st.streams):
			break
		if int(o.n) <= 0:
			continue
		pulled.append(o)
		any = true
		var to: Vector2 = S.player - o.p
		var d := to.length()
		var pull := 260.0 + 900.0 * (1.0 - d / float(st.reach))
		var v: Vector2 = o.get("v", Vector2.ZERO)
		v += to.normalized() * pull * dt
		v = v.limit_length(520.0)
		o.v = v + S.velocity * minf(1.0, dt * 3) # match ship drift
		if d < 14.0 and tractor_budget >= 1.0:
			var n := mini(mini(int(o.n), room), int(tractor_budget))
			hold[int(o.type)] = int(hold[int(o.type)]) + n
			o.n = int(o.n) - n
			if o.has("c"):
				var pure := mini(n, int(o.c))
				o.c = int(o.c) - pure
				g.industry.add_clean(int(o.type), pure)
			room -= n
			tractor_budget -= n
			g.on_collect(int(o.type), n, S.player)
			if int(o.n) <= 0:
				S.worlds[wi].ore.erase(o)
			if room <= 0:
				break
	door = clampf(door + (dt * 4 if any else -dt * 2), 0.0, 1.0)
	return any

## Transfer cargo into a nearby transport vehicle (field logistics).
func transfer(dt: float, request: bool) -> bool:
	var S: Dictionary = g.S
	transfer_to = {}
	var amount = g.total(S.cargo)
	if amount <= 0:
		return false
	var auto = amount >= int(st.cap) * 0.9
	if not request and not auto:
		return false
	var reach := 170.0 if st.pump else 80.0
	var best: Dictionary = {}
	var bd := INF
	for u in S.worlds[int(S.current)].units:
		if not g.fleet.is_transport(u):
			continue
		var room: int = g.fleet.capacity(u) - g.total(u.cargo)
		var d: float = S.player.distance_to(u.p)
		if room > 0 and d < reach and d < bd:
			bd = d
			best = u
	if best.is_empty():
		return false
	transfer_to = best
	transfer_flow += (90.0 if st.pump else 30.0) * dt
	var moved = g.fleet.move_cargo(S.cargo, best.cargo, int(transfer_flow), g.fleet.capacity(best))
	transfer_flow -= moved
	if moved > 0:
		g.S.stats.transferred = int(g.S.stats.get("transferred", 0)) + moved
	return true
