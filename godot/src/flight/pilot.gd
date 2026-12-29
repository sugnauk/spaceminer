extends RefCounted
## Piloted combat (rework milestone 2). You fly your own ship into fights;
## there is no remote drone any more.
##
##  * Shields in two faces (front and rear). A hit lands on the face turned
##    towards the attacker; what gets through hits the hull.
##  * Power is even across weapons, shields and engines and can't be moved
##    (v0.192: power routing removed; keys 1, 2, 3 are ship abilities now,
##    abilities.gd).
##  * Subsystems (engines, weapons, shields, power) take damage when the hull
##    is hit and work worse until repaired at a station.
##  * Missiles lock on over 1.5 s and home in; flares spoof incoming ones.
##    Enemy gunships and heavier fire missiles at you.
##  * Hostile orbital sites (pirate hideouts, Vharr nests) send defenders
##    when you come close. Clear them all for a bounty; they return in 20 min.
##  * Arriving by lightspeed can drop you into an ambush away from core space.
##  * Badly hurt enemy ships can be disabled instead of destroyed; fly over a
##    disabled ship to strip it (boarding comes later in the rework).
##  * Aimed subsystem targeting: pick a part of the enemy ship to
##    aim at (T, or the pilot console). Hits that get past its shields wear
##    that part down (combat.gd aimed_hit): knock out its engines and it
##    drifts disabled, ready to board.
##  * Dying: your cargo is lost, you wake in the med bay at the last station
##    you docked at and your insurer replaces the ship after a claim wait
##    (or now, for an expedite fee).
##
## State: S.pilot (store). Missiles in flight are runtime only.

var g
var store_key := "pilot"

const SUBSYSTEMS := ["engines", "weapons", "shields", "power"]
const SHIELD_DELAY := 3.0          # seconds without hits before shields recharge
const CLAIM_TIME := 90.0           # med bay wait before your next ship launches, seconds (v0.196: the ship's own insurance claim is ownership.gd)
const CLAIM_REPEAT := 45.0         # extra wait per recent death (cooldown fades)
const MISSILE_LOCK := 1.5
const MISSILE_RANGE := 700.0
const MISSILE_SPEED := 420.0
const MISSILE_DMG := 90.0          # your missiles, against warships
const ENEMY_MISSILE_DMG := 40.0
const MISSILE_PRICE := 350.0
const FLARE_PRICE := 60.0
const FLARE_TIME := 1.6
const SITE_TRIGGER := 1100.0       # defenders launch when you come this close
const SITE_RESPAWN := 1200.0       # 20 minutes
## Minutes a hostile site takes to clear, by security (payscale.gd prices
## them at the rank of the ship you fly)
const SITE_MINUTES := {"core": 2.5, "frontier": 3.5, "outer": 5.0}
const AMBUSH := {"core": 0.0, "frontier": 0.12, "outer": 0.25}
const MISSILE_CLASSES := ["gunship", "corvette", "destroyer", "cruiser", "battleship"]

# runtime ----------------------------------------------------------------
var m_pos := PackedVector2Array()
var m_vel := PackedVector2Array()
var m_life := PackedFloat32Array()
var m_tgt := PackedInt32Array()      # warship id, -1 = the player, -2 = spoofed
var m_own := PackedByteArray()       # 0 = yours, 1 = enemy
var m_kind := PackedByteArray()      # 0 = standard, 1 = EMP, 2 = cluster (crafting.gd)
var flare_t := 0.0
var flare_cd := 0.0
var lock_id := -1
var lock_t := 0.0
var ambush_t := -1.0                 # seconds to a pending ambush
var site_t := 0.0
var shield_flash := Vector2.ZERO     # x = front, y = rear (fades)
var docked_rearm := false
var weapons_free := false           # fire on lawful ships too (a crime)
var aim_sub := ""                   # part of the enemy you aim at ("" = the hull)
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 7731

## Hooked up once the bus exists (game.gd calls this after creating us).
func connect_bus():
	g.bus.location_entered.connect(_on_enter)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"sh_f": -1.0, "sh_r": -1.0, "missiles": 2, "flares": 6,
		"sub": {"engines": 1.0, "weapons": 1.0, "shields": 1.0, "power": 1.0}, "calm": 99.0,
		"med_wi": 0, "deaths": 0, "heat": 0.0, "kills": 0, "sites_cleared": 0, "claim_fee": 0.0}

func store_migrate(s: Dictionary, _from_version: int):
	# v0.192: power routing is gone
	if s.get("pilot") is Dictionary:
		s.pilot.erase("pips")

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------- aimed targeting

## What you can aim at on an enemy ship; "" is the hull (full damage).
const AIM_SUBS := ["", "engines", "weapons", "shields"]
const AIM_NAMES := {"": "Hull", "engines": "Engines", "weapons": "Weapons", "shields": "Shields"}

func aim_name() -> String:
	return str(AIM_NAMES.get(aim_sub, "Hull"))

## Next part to aim at: hull, engines, weapons, shields.
func cycle_aim():
	aim_sub = AIM_SUBS[(AIM_SUBS.find(aim_sub) + 1) % AIM_SUBS.size()]
	var tip := {"": "full damage to the hull", "engines": "knock them out to disable the ship for boarding",
		"weapons": "silence its guns and missiles", "shields": "bring its shields down for good"}
	g.notify("Aiming at %s: %s" % [aim_name().to_lower(), tip[aim_sub]], Color("#ffd27a"))

func sub(k: String) -> float:
	return float(st().sub.get(k, 1.0))

## A damaged subsystem still works, but worse (40% at zero).
func sub_factor(k: String) -> float:
	return 0.4 + 0.6 * clampf(sub(k), 0.0, 1.0)

func weapon_mult() -> float:
	return sub_factor("weapons") * lerpf(0.8, 1.0, sub(("power")))

## Failed engines (damage.gd) limp along at 35% thrust.
func engine_mult() -> float:
	if g.get("damage") != null and g.damage.spread.dark():
		return 0.0                 # the reactor is shut down: adrift
	if g.get("damage") != null and g.damage.engines_limp():
		return g.damage.LIMP
	return sub_factor("engines")

# ---------------------------------------------------------------- shields

func hull_mass() -> float:
	return float(g.db.hull(int(g.S.hull_id)).mass)

## Each shield face; heavier hulls carry bigger generators.
func shield_max() -> float:
	var ab = g.get("abilities")
	return 60.0 * float(g.db.hull(int(g.S.hull_id)).get("shield", 1.0)) * g.ship.Refit.lot_k(g.S, int(g.S.hull_id), "shield") * sub_factor("shields") * (1.15 if g.ship.spec("gunnery") >= 3 else 1.0) * (ab.shield_mult() if ab != null else 1.0)

func shield(face: String) -> float:
	var v := float(st().get("sh_" + face, -1.0))
	return shield_max() if v < 0.0 else minf(v, shield_max())

## Agile hulls slip part of incoming fire: a Sparrow (agility 5.8) takes
## about 72%, a Worldbreaker (0.9) about 120%. Big guns against small hulls
## are handled by combat.COUNTER on top of this.
func evade() -> float:
	return clampf(1.3 - 0.1 * float(g.db.hull(int(g.S.hull_id)).turn), 0.7, 1.2)

## Low-signature hulls ("stealth" in HULLS: Wraith, Eclipse, Ghostrunner)
## are seen from closer in: hostile ships and police scanners detect you at
## this fraction of the usual range.
const STEALTH_SIGNATURE := 0.55

func signature() -> float:
	return (STEALTH_SIGNATURE if bool(g.db.hull(int(g.S.hull_id)).get("stealth", false)) else 1.0) * g.drops.sig_k()      # (lights off at a drop-off)

## Which face an attacker at `from` hits: "f" if it is ahead of the nose.
func face_towards(from: Vector2) -> String:
	var fwd := Vector2.from_angle(float(g.S.get("facing", 0.0)))
	return "f" if fwd.dot(from - (g.S.player as Vector2)) >= 0.0 else "r"

## Damage to the player ship. Shields first (the facing side), then the hull
## (combat.gd keeps the hull value), with a chance to hurt a subsystem.
## Returns true if the ship was destroyed. crash: a collision (damage.gd),
## which agility can't dodge and which may not be allowed to kill.
func take_hit(amt: float, from: Vector2, fac: String, crash := false, pierce := 0.0) -> bool:
	if g.combat.flag_down() or amt <= 0.0:
		return false
	if g.get("devmode") != null and g.devmode.god():
		return false               # developer mode god mode
	if g.deep.inside():
		g.deep.hurt(amt / (g.combat.flag_max() + shield_max()), from)      # no ship is ever lost in there
		return false
	if g.get("entrances") != null and g.entrances.on():
		return false               # you are watching something huge arrive
	if g.get("lightspeed") != null and g.lightspeed.jumping():
		return false               # nothing touches a ship mid-hop
	if g.get("scenes") != null and g.scenes.jumping():
		return false               # or in the lightspeed tunnel
	if not crash and g.get("abilities") != null and g.abilities.phased():
		return false               # mid Vector Dash: shots pass through
	if not crash:
		amt *= evade() * g.sroll.eased()       # a big ship rolling spreads the hit
		g.aboard.struck()
	var s := st()
	s.calm = 0.0
	var face := face_towards(from) if from != Vector2.INF else "f"
	var sh := shield(face)
	var was_down := sh <= 0.5
	# ballistic rounds put part of the hit straight through the shield
	var through := amt * clampf(pierce, 0.0, 1.0) if sh > 0.0 else 0.0
	amt -= through
	var absorbed := minf(sh, amt)
	s["sh_" + face] = sh - absorbed
	# v0.71: the moment a face breaks, say which one (turn the other to them)
	if sh > 0.0 and sh - absorbed <= 0.0 and not crash:
		g.float_text(g.S.player + Vector2(0, -30), "FRONT SHIELD DOWN" if face == "f" else "REAR SHIELD DOWN", Color("#8fd8ff"))
	if face == "f":
		shield_flash.x = 1.0
	else:
		shield_flash.y = 1.0
	amt -= absorbed
	amt += through
	amt = g.aboard.brace(amt)          # you are out of the seat: the hull holds for a while
	if amt <= 0.0:
		return false
	g.S.flag_calm = 0.0
	g.S.flag_hp = g.combat.flag_hp() - amt
	if g.get("damage") != null:
		g.damage.on_hull_hit(amt, from)
		if not crash:
			g.damage.spread.slips.struck(was_down, amt / g.combat.flag_max())
	# a fraction of hull damage lands on a subsystem
	if rng.randf() < clampf(amt / 25.0, 0.05, 0.6):
		var k: String = SUBSYSTEMS[rng.randi() % SUBSYSTEMS.size()]
		s.sub[k] = maxf(0.0, float(s.sub[k]) - clampf(amt / g.combat.flag_max() * 2.5, 0.03, 0.35))
	var sp = g.damage.spread
	if sp.crit() > 0.0:
		# already going: it takes time off the clock (spread.gd)
		if float(g.S.flag_hp) <= 0.0:
			g.S.flag_hp = 1.0
			sp.st().cause = "hull"
		if not sp.hit(amt, fac):
			return false
		die(fac)
		return true
	if float(g.S.flag_hp) > 0.0:
		return false
	var over: float = -float(g.S.flag_hp) / g.combat.flag_max()
	g.S.flag_hp = 1.0
	if not crash or g.damage.crash_lethal:
		sp.critical(fac, "hull", over)     # not lost yet: the reactor starts to go
	return false

# ------------------------------------------------------------------ death

## None while the tutorial runs (guided_start.gd free_ship()).
func claim_time() -> float:
	if g.get("guided") != null and g.guided.free_ship():
		return 0.0
	return CLAIM_TIME + CLAIM_REPEAT * minf(4.0, float(st().get("heat", 0.0)))

func expedite_fee() -> float:
	var hh: Dictionary = g.db.hull(int(g.S.hull_id))
	var price := float(hh.get("value", hh.price))
	return roundf(maxf(250.0, price * 0.12))

## Ship destroyed (`out`: you ejected, with what is on you): everything aboard is gone and what is on you stays in the wreck (careers/losses.gd); a pod gets you out (escape_pod.gd) to the last station
## you docked at, and the insurer replaces the hull after the claim wait.
func die(by: String, out := false):
	var s := st()
	var sp = g.damage.spread
	var tale: Dictionary = sp.slips.story(out)      # before the ship is cleared away
	var who0: String = "a collision" if by == "collision" else (g.factions.def(by).get("short", by) if by != "" else "enemy fire")
	var how: String = sp.how(who0) + (" You ejected." if out else "")
	if not g.blasts.kill_player():
		g.fx_explosion(g.S.player, 40.0, -1)
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	if g.get("jobs") != null:
		g.jobs.on_drone_lost()
	s.deaths = int(s.deaths) + 1
	g.S.relaunch = 0.0
	if g.get("guided") == null or not g.guided.free_ship():      # a tutorial loss never lengthens a later wait
		s.heat = float(s.get("heat", 0.0)) + 1.0
		g.S.relaunch = claim_time()
	if g.get("guided") != null:
		g.guided.on_ship_lost()
	g.S.stats["drones_lost"] = int(g.S.stats.get("drones_lost", 0)) + 1
	g.S.stats["deaths"] = int(g.S.stats.get("deaths", 0)) + 1
	g.S.flag_hp = g.combat.flag_max()
	s.sh_f = -1.0
	s.sh_r = -1.0
	for k in SUBSYSTEMS:
		s.sub[k] = 1.0
	# the stock-up goes down with the ship: missiles, flares, rented crew
	s.missiles = 0
	s.flares = 0
	s.crew = false
	clear_missiles()
	if g.get("aboard") != null:
		g.aboard.force_exit()      # you were walking the ship when it went
	var on_ship: Array = g.losses.sink()
	var pods: Array = g.crew.wrecked(g.S.player)      # your crew get out
	var flown: String = str(g.db.hull(int(g.S.hull_id)).name)
	tale.merge({"ship": flown, "model": "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key), "out": out})
	g.damage.wrecked()
	var claims: int = g.ownership.st().claims.size()
	var lost: String = g.purchases.lose_uninsured()
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": g.S.player, "wi": int(g.S.current), "by": by})
	if g.get("law") != null and g.law.on_player_death(by):
		g.losses.tell("Ship destroyed", "The guards pulled you out of the wreck.", g.losses.strip(), on_ship)
		return
	# in a fleet battle the pod takes you out first (fleet_battle.gd), then wake()
	# with what you are wearing
	if g.get("battle") != null and g.battle.eject(who0, lost):
		if not on_ship.is_empty():
			g.losses.tell("Ship destroyed", how + " Your pod got out. What was aboard did not.", [], on_ship)
		return
	var extra: Array = (([["ship", "Insurance claim on your %s: %s" % [flown, claim_line()]]] if g.ownership.st().claims.size() > claims else [])
		+ ([["rescue", "Your crew got out in %s near the wreck. Pick them up, or pay for a rescue at a station" % ("a pod" if pods.size() == 1 else "%d pods" % pods.size())]] if not pods.is_empty() else []))
	if g.epod.can():
		g.epod.start({"who": who0, "lost": lost, "how": how, "out": out, "aboard": on_ship, "extra": extra, "tale": tale, "flown": flown, "model": tale.model})
		return
	g.losses.tell("Ship lost" if out else "Ship destroyed", how, [] if out else g.losses.strip(), on_ship, extra, {}, tale)
	# v0.47: med bay aboard your parked capital set as where you wake
	if g.get("flagship") != null and g.flagship.respawn_aboard():
		g.combat.alert("Ship destroyed by %s. You wake in the %s's med bay%s" % [who0, str(g.db.hull(int(g.S.hull_id)).name),
			(" (your %s is in an insurance claim)" % lost) if lost != "" else ""], Color("#ff6b4a"), false)
		return
	wake(who0, lost)

## The last station you docked at. `lost`: your ship in a claim. `by_pod`: how you got there (escape_pod.gd).
func wake(who: String, lost: String, by_pod := ""):
	var s := st()
	var med := int(s.get("med_wi", 0))
	if med != int(g.S.current) and med >= 0 and med < g.S.worlds.size() and g.progress.planet_open(med):
		g.travel(med)
	g.S.player = Vector2(0, 60)
	g.S.velocity = Vector2.ZERO
	if lost != "":
		g.S.relaunch = 0.0
		if by_pod != "":
			g.combat.alert("%s Your %s is in an insurance claim (%s); you have your %s" % [by_pod, lost, claim_line(), g.db.hull(int(g.S.hull_id)).name], Color("#ff6b4a"), false)
			return
		g.combat.alert("Ship destroyed by %s. Your %s is in an insurance claim (%s); you wake in the med bay with your %s" % [who, lost, claim_line(), g.db.hull(int(g.S.hull_id)).name], Color("#ff6b4a"), false)
		return
	if by_pod != "" and float(g.S.relaunch) > 0.0:
		g.combat.alert("%s Your next ship is prepped in %ds (or expedite for ₢%s)" % [by_pod, ceili(float(g.S.relaunch)), g.fmt(expedite_fee())], Color("#ff6b4a"), false)
		return
	if float(g.S.relaunch) <= 0.0:
		g.combat.alert("Ship destroyed by %s. No harm done: a new one is ready for you, free of charge" % who, Color("#ff6b4a"), false)
		return
	g.combat.alert("Ship destroyed by %s. You wake in the med bay; your next ship is prepped in %ds (or expedite for ₢%s)" % [who, int(claim_time()), g.fmt(expedite_fee())], Color("#ff6b4a"), false)

## The newest insurance claim, for the loss alert ("back in 5:00" / "unpaid").
func claim_line() -> String:
	var cl: Array = g.ownership.st().claims if g.get("ownership") != null else []
	if cl.is_empty():
		return "filed"
	var c: Dictionary = cl[cl.size() - 1]
	return ("₢%s paid, back in %s" % [g.fmt(float(c.fee)), g.ownership.clock(float(c.left))]) if bool(c.paid) else ("pay ₢%s to start it" % g.fmt(float(c.fee)))

# ------------------------------------------------------- turret crew

## Turret crew (v0.24): each turret is crewed by one of your companion bots
## (its own aim, for good), by a rented robot pilot (ship.ROBOT_AIM, until
## you next dock; rental covers only the turrets without a bot) or idle.
## [{size, aim, by: "bot"/"rent"/"idle", bot: id}] for the current hull.
func turret_crew() -> Array:
	var ts: Array = g.ship.guns(true)
	var cm = g.get("companions")
	var bm: Array = cm.turret_map() if cm != null else []
	var rent := bool(st().get("crew", false))
	var hands: Array = g.crew.gunners() if g.get("crew") != null else []
	var out: Array = []
	for i in range(ts.size()):
		var bid: int = int(bm[i]) if i < bm.size() else -1
		if bid >= 0:
			out.append({"size": ts[i], "aim": cm.aim(cm.by_id(bid)), "by": "bot", "bot": bid})
		elif not hands.is_empty():
			var m: Dictionary = hands.pop_front()      # your crew (crew.gd)
			out.append({"size": ts[i], "aim": m.aim, "by": "crew", "bot": -1, "name": m.name})
		elif rent:
			out.append({"size": ts[i], "aim": g.ship.ROBOT_AIM, "by": "rent", "bot": -1})
		else:
			out.append({"size": ts[i], "aim": 0.0, "by": "idle", "bot": -1})
	return out

## Any turret crewed (by a bot or a rented pilot)?
func crewed() -> bool:
	for c in turret_crew():
		if str(c.by) != "idle":
			return true
	return false

## Rented pilots aboard (for the turrets without a bot)?
func rented() -> bool:
	return bool(st().get("crew", false))

func rent_crew() -> bool:
	if g.ship.guns(true).is_empty():
		g.notify("This ship has no turrets to crew")
		return false
	if rented():
		return false
	var n := 0
	for c in turret_crew():
		if str(c.by) == "idle":
			n += 1
	if n == 0:
		g.notify("Your bots already crew every turret")
		return false
	var fee: float = g.ship.crew_fee()
	if float(g.S.credits) < fee:
		g.notify("Not enough credits to rent turret pilots", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - fee
	st().crew = true
	g.notify("Robot pilots are manning %d turret%s until you dock (₢%s)" % [n, "" if n == 1 else "s", g.fmt(fee)], Color("#8fd8ff"))
	return true

func claim_pending() -> bool:
	return g.combat.flag_down()

## Pay to have the replacement hull delivered now.
func expedite() -> bool:
	if not claim_pending():
		return false
	var fee := expedite_fee()
	if float(g.S.credits) < fee:
		g.notify("Not enough credits to expedite the claim", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - fee
	g.S.relaunch = 0.0
	g.notify("Claim expedited: your replacement ship is on the pad", Color("#8fe07a"))
	return true

# ------------------------------------------------------------- missiles

func missiles_max() -> int:
	if not g.first_ship.has("guns"):      # the racks come with the guns
		return 0
	return 2 + int(hull_mass() / 12.0)

## A smaller ship's rack holds fewer: a new game showed "Missiles 4/2".
func clamp_rack():
	var s := st()
	s.missiles = mini(int(s.missiles), missiles_max())

func flares_max() -> int:
	return 6

func launch_missile(from: Vector2, vel: Vector2, target: int, own: int, kind := 0):
	m_pos.append(from)
	m_vel.append(vel)
	m_life.append(6.0)
	m_tgt.append(target)
	m_own.append(own)
	m_kind.append(kind)

func clear_missiles():
	if g.get("dogfight") != null:
		g.dogfight.clear()
	m_pos.clear()
	m_vel.clear()
	m_life.clear()
	m_tgt.clear()
	m_own.clear()
	m_kind.clear()

func _remove_missile(i: int):
	m_pos.remove_at(i)
	m_vel.remove_at(i)
	m_life.remove_at(i)
	m_tgt.remove_at(i)
	m_own.remove_at(i)
	m_kind.remove_at(i)

func locked() -> bool:
	return lock_id >= 0 and lock_t >= MISSILE_LOCK

## Fire a missile at the locked target.
func fire_missile() -> bool:
	var s := st()
	if missiles_max() == 0:
		return false
	# a crafted special missile (EMP, cluster) fires instead while selected
	var kind: int = g.crafting.missile_kind_ready() if g.get("crafting") != null else 0
	if claim_pending() or (kind == 0 and int(s.missiles) <= 0) or not locked():
		if kind == 0 and int(s.missiles) <= 0:
			g.notify("Missile racks empty: rearm at a station", Color("#ff8a4a"))
		elif not locked():
			g.notify("No missile lock", Color("#ffd27a"))
		return false
	var rail: Array = g.vworld.fit.parts.launch_from() if g.get("vworld") != null else []     # off its own rail
	if kind == 0:
		s.missiles = int(s.missiles) - 1
	else:
		g.crafting.use_missile(kind)
	var fwd := Vector2.from_angle(float(g.S.facing))
	if not rail.is_empty():
		g.vworld.fit.parts.fired_t = g.time
	g.audio.play("sw_missile", Vector2.ZERO)
	launch_missile(rail[0] if not rail.is_empty() else g.S.player + fwd * 16.0, (g.S.velocity as Vector2) + fwd * 160.0, lock_id, 0, kind)
	if g.get("abilities") != null:
		g.abilities.uncloak()     # a launch gives you away
	return true

func drop_flares() -> bool:
	var s := st()
	if claim_pending() or flare_cd > 0.0 or int(s.flares) <= 0:
		return false
	s.flares = int(s.flares) - 1
	flare_t = FLARE_TIME
	flare_cd = 2.5
	# every enemy missile already chasing you has a good chance to bite
	for i in range(m_pos.size()):
		if m_tgt[i] == -1 and rng.randf() < 0.75:
			m_tgt[i] = -2
	return true

## A hard roll: missiles within r of you fly on past.
func shake_off(r: float):
	for i in range(m_pos.size()):
		if m_tgt[i] == -1 and m_pos[i].distance_to(g.S.player) < r:
			m_tgt[i] = -2

## Ships your weapons may engage: hostiles, or anything but your own when
## weapons are free.
func targetable(o: Dictionary) -> bool:
	if o.get("disabled", false) or str(o.fac) == "you":
		return false
	if g.get("foeab") != null and g.foeab.hidden(o):
		return false               # a cloaked enemy (foe_abilities.gd)
	return weapons_free or g.combat.foe_of_player(o) or o.get("parley", false)      # you may shoot first (ambush.gd)

## Keep a lock on the hostile closest to the nose, within range.
func update_lock(dt: float):
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	var fwd := Vector2.from_angle(float(g.S.facing))
	var best := -1
	var bd: float = MISSILE_RANGE * g.bfields.sight()      # a storm hides them
	for o in w.get("warships", []):
		if not targetable(o):
			continue
		var d: Vector2 = o.p - g.S.player
		var l := d.length()
		if l < bd and fwd.dot(d / maxf(1.0, l)) > 0.7:
			bd = l
			best = int(o.id)
	# a target marked by Target Painter (abilities.gd) is locked at once
	var ab = g.get("abilities")
	var pid: int = ab.painted_id() if ab != null else -1
	if pid >= 0:
		var pt: Dictionary = g.combat.find(w, pid)
		if not pt.is_empty() and targetable(pt) and (pt.p as Vector2).distance_to(g.S.player) < MISSILE_RANGE:
			best = pid
			lock_id = pid
			lock_t = MISSILE_LOCK
	if best != lock_id:
		lock_id = best
		lock_t = 0.0
	elif best >= 0:
		lock_t += dt

func step_missiles(dt: float):
	if m_pos.is_empty():
		return
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var i := m_pos.size() - 1
	while i >= 0:
		m_life[i] -= dt
		var tp := Vector2.INF
		if m_tgt[i] != -2 and g.bfields.loses(dt):
			m_tgt[i] = -2      # lost in the storm
		var t: Dictionary = {}
		if m_tgt[i] == -1:
			tp = g.S.player
			# ship abilities: a cloak drops their lock, a decoy pulls them off you
			var ab = g.get("abilities")
			if ab != null and ab.cloaked():
				tp = Vector2.INF
			elif ab != null and ab.decoy_on():
				tp = ab.lure()
		elif m_tgt[i] >= 0:
			t = g.combat.find(w, m_tgt[i])
			if not t.is_empty():
				tp = t.p
		var v: Vector2 = m_vel[i]
		if tp != Vector2.INF:
			var want := (tp - m_pos[i]).normalized() * MISSILE_SPEED
			v = v.lerp(want, minf(1.0, dt * 2.6))
		m_vel[i] = v
		var was: Vector2 = m_pos[i]
		m_pos[i] += v * dt
		var wall: Vector2 = g.bfields.stop(was, m_pos[i])
		if wall != Vector2.INF:
			g.fx_explosion(wall, 9.0, -1)
			_remove_missile(i)
			i -= 1
			continue
		# stage 3: a heavy ship's point defence can shoot your missile down
		# and your own line's stops theirs behind it (fleet_battle.gd)
		if (m_tgt[i] >= 0 and g.get("tactics") != null and g.tactics.intercept(w, m_pos[i], dt)) \
				or (m_tgt[i] == -1 and g.get("battle") != null and g.battle.covers(m_pos[i], dt)):
			g.fx_explosion(m_pos[i], 8.0, -1)
			_remove_missile(i)
			i -= 1
			continue
		var hit := false
		if tp != Vector2.INF and ((g.dogfight.crosses_me(was, m_pos[i], 3.0) if tp == g.S.player else m_pos[i].distance_to(tp) < 16.0) if t.is_empty() else g.dogfight.crosses(t, was, m_pos[i], 3.0)):
			hit = true
			var at := skin(t, tp, v)
			if m_tgt[i] == -1:
				g.damage.spread.slips.missile()
				g.combat.hit_player(ENEMY_MISSILE_DMG, "rust", m_pos[i] - v)   # with the hit feedback (combat_fx.gd)
			elif not t.is_empty():
				var had := float(t.get("sh", 0.0))
				var hp0 := float(t.get("hp", 0.0))
				var killed := false
				if m_kind[i] > 0 and g.get("crafting") != null:
					g.crafting.missile_hit(wi, t, m_kind[i])
				else:
					killed = g.combat.player_damage(wi, t, MISSILE_DMG)
				if not killed and g.get("cfx") != null and g.combat.find(w, int(t.get("id", -1))) == t:
					g.cfx.landed(t, at, had > 0.0, float(t.get("hp", 0.0)) < hp0, false, g.dogfight.HIT_R.get(g.dogfight.size_of(t), 14.0))
			if i >= m_pos.size():
				break      # the hit destroyed your ship and cleared every missile
			g.fx_explosion(at, 14.0, -1, false, true, g.strikes.LIFT * (2.0 if at.y < tp.y else 1.0))
		if hit or m_life[i] <= 0.0:
			_remove_missile(i)
		i -= 1

## Where a missile flying along v meets the hull of ship t ({}: yours) at tp:
## it goes off there and not on the middle of the ship. Looks only.
func skin(t: Dictionary, tp: Vector2, v: Vector2) -> Vector2:
	var half := Vector2(14.0, 9.0)
	var a := float(g.S.facing) if t.is_empty() else float(t.get("a", 0.0))
	if g.strikes.on():
		var m: Array = [g.vworld.hull_name(), g.vworld.hull_scale()] if t.is_empty() else g.blasts._hull(t)
		var size: Vector2 = g.vworld.layer.size_of(str(m[0])) * float(m[1]) * 0.5
		if size.x > 0.0:
			half = size
	var d := -v.normalized().rotated(-a)
	# the edge of an ellipse as long and wide as the hull: a little inside it,
	# or just clear on the far side, where the hull would hide it
	return tp + (-v.normalized()) * (1.05 if v.y > 0.0 and absf(v.y) > absf(v.x) else 0.75) / sqrt(pow(d.x / half.x, 2) + pow(d.y / half.y, 2))

## Gunships and heavier ships fire missiles at you from medium range.
func enemy_missiles(w: Dictionary, dt: float):
	for o in w.get("warships", []):
		if o.get("disabled", false) or not g.combat.foe_of_player(o) or not str(o.cls) in MISSILE_CLASSES or g.combat.esub(o, "weapons") <= 0.0 or (g.get("abilities") != null and (g.abilities.stunned(o) or g.abilities.cloaked())):
			continue
		if o.has("row") and not g.battle.may_missile(o):
			continue         # busy with the line, not you
		o.mcool = float(o.get("mcool", rng.randf_range(2.0, 6.0))) - dt
		if float(o.mcool) > 0.0:
			continue
		var d: float = o.p.distance_to(g.S.player)
		if d < 650.0 and d > 120.0:
			o.mcool = rng.randf_range(8.0, 12.0)
			# stage 3: heavier ships fire volleys (tactics.gd VOLLEY)
			var n: int = g.tactics.volley(o) if g.get("tactics") != null else 1
			if o.has("row"):
				n = g.battle.missile_away(n)
			for k in range(n):
				launch_missile(o.p, Vector2.from_angle(float(o.a) + (k - (n - 1) * 0.5) * 0.45) * 120.0, -1, 1)
		else:
			o.mcool = 1.0

## Rearm missiles and flares at a station, paying for what you take.
func rearm() -> float:
	var s := st()
	var need_m: int = maxi(0, missiles_max() - int(s.missiles))
	var need_f: int = maxi(0, flares_max() - int(s.flares))
	var spent := 0.0
	while need_m > 0 and float(g.S.credits) >= MISSILE_PRICE:
		g.S.credits = float(g.S.credits) - MISSILE_PRICE
		s.missiles = int(s.missiles) + 1
		spent += MISSILE_PRICE
		need_m -= 1
	while need_f > 0 and float(g.S.credits) >= FLARE_PRICE:
		g.S.credits = float(g.S.credits) - FLARE_PRICE
		s.flares = int(s.flares) + 1
		spent += FLARE_PRICE
		need_f -= 1
	if g.get("sguns") != null:
		spent += g.sguns.rearm()     # cannon rounds (ship_guns.gd)
	return spent

## Repairs at a station: 400 CR for a fully wrecked subsystem, plus the
## hull's structural damage (damage.gd). Fixing a spot yourself in the
## hangar costs 60% of its share.
func repair_cost() -> float:
	var c := 0.0
	for k in SUBSYSTEMS:
		c += (1.0 - sub(k)) * 400.0 * g.pay.cost_mult()
	if g.get("damage") != null:
		c += g.damage.hull_cost() + g.damage.plate_cost()
	return roundf(c)

func repair_all() -> bool:
	var c := repair_cost()
	if c <= 0.0 or float(g.S.credits) < c:
		return false
	g.S.credits = float(g.S.credits) - c
	repair_now()
	return true

## Fix every subsystem and the hull, already paid for (the hangar's repair
## crew, hangar_ops.gd).
func repair_now():
	for k in SUBSYSTEMS:
		st().sub[k] = 1.0
	if g.get("damage") != null:
		g.damage.repaired()

# ------------------------------------------------------- site encounters

func _sec(wi: int) -> String:
	return g.universe.security_of_planet(wi)

## Ambushes go by the danger to you (task 6.3), sites by the system's own.
func _danger(wi: int) -> String:
	return g.authority.danger_key_of_planet(wi) if g.get("authority") != null else _sec(wi)

## Hostile site defenders still alive for `id`.
func defenders(w: Dictionary, id: String) -> int:
	var n := 0
	for o in w.get("warships", []):
		if str(o.get("site", "")) == id and float(o.hp) > 0.0:
			n += 1
	return n

func site_cleared(id: String) -> bool:
	var ss: Dictionary = g.universe.site_state(id)
	var t := float(ss.get("cleared_t", -1.0))
	return t >= 0.0 and float(g.S.play_time) - t < SITE_RESPAWN

func site_fac(site: Dictionary) -> String:
	var f := str(g.universe.SITES[site.kind].fac)
	return "rust" if f == "bandits" else f      # pirates (_defender())

## One defender of a site: a pirate at a hideout, else the holder's ship.
func _defender(wi: int, site: Dictionary, k: String, p: Vector2) -> Dictionary:
	if str(g.universe.SITES[site.kind].fac) == "bandits":
		return g.combat.spawn_pirate(wi, k, p)
	return g.combat.spawn(wi, site_fac(site), k, p)

## Launch a site's defenders.
func spawn_defenders(wi: int, site: Dictionary):
	var sec := _sec(wi)
	var fac := site_fac(site)
	var n: int = {"core": 2, "frontier": 3, "outer": 4}.get(sec, 3) + int(g.combat.escalation())
	var mix: Array = ["fighter", "gunship", "fighter", "corvette", "gunship", "frigate"] if fac == "rust" else ["fighter", "fighter", "corvette", "fighter", "destroyer", "fighter"]
	for i in range(mini(n, 6)):
		var p: Vector2 = site.p + Vector2.from_angle(TAU * i / float(n)) * 90.0
		var o: Dictionary = _defender(wi, site, mix[i % mix.size()], p)
		o.site = str(site.id)
		o.aggro = true
		o.home = site.p
	# a turret on the site itself
	var tur: Dictionary = _defender(wi, site, "pdturret", site.p + Vector2(0, -30))
	tur.site = str(site.id)
	tur.aggro = true
	tur.home = site.p
	var ss: Dictionary = g.universe.site_state(str(site.id))
	ss.engaged = true
	g.combat.alert("%s defenders launching" % str(site.name), Color("#ff6a5a"), false)

func step_sites(wi: int):
	var w: Dictionary = g.S.worlds[wi]
	for site in g.universe.sites(wi):
		if not site.hostile:
			continue
		var id := str(site.id)
		var ss: Dictionary = g.universe.site_state(id)
		var alive := defenders(w, id)
		if ss.get("engaged", false):
			if alive == 0:
				ss.engaged = false
				ss.cleared_t = float(g.S.play_time)
				var pay: float = site_bounty(_sec(wi))
				g.earn(pay)
				st().sites_cleared = int(st().get("sites_cleared", 0)) + 1
				g.notify("%s cleared: +₢%s bounty" % [str(site.name), g.fmt(pay)], Color("#8fe07a"))
				g.bus.emit_event("contract", {"id": id, "kind": "site", "state": "done", "wi": wi, "pay": pay})
			elif (g.S.player as Vector2).distance_to(site.p) > SITE_TRIGGER * 2.5:
				# you left: the defenders go back inside and wait
				for o in w.warships.duplicate():
					if str(o.get("site", "")) == id:
						w.warships.erase(o)
				ss.engaged = false
		elif not site_cleared(id) and not claim_pending() and (g.S.player as Vector2).distance_to(site.p) < SITE_TRIGGER:
			spawn_defenders(wi, site)

# ---------------------------------------------------------------- ambush

func _on_enter(info: Dictionary):
	# v0.26: arrival ambushes are rolled by the travel event director
	# (travel_events.gd) with its own table and rate limits
	if g.get("travel_events") != null:
		return
	if str(info.get("how", "")) in ["lightspeed", "jump"]:
		var chance: float = AMBUSH.get(_danger(int(info.get("wi", g.S.current))), 0.0)
		if rng.randf() < chance:
			ambush_t = 4.0

func spring_ambush(wi: int):
	var n := 2 + (1 if _danger(wi) == "outer" else 0)
	var a := rng.randf() * TAU
	for i in range(n):
		var p: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(a + i * 0.4) * 520.0
		var o: Dictionary = g.combat.spawn_pirate(wi, ["fighter", "gunship", "corvette"][i % 3], p)
		o.aggro = true
		o.ambush = true
		o.home = p
	g.combat.alert("Interdicted! %s raiders dropping in" % "Pirate", Color("#ff6a5a"))

# ------------------------------------------------------------ disable/loot

## Strip a disabled ship you fly over: credits and parts, then it is scuttled.
## A bounty target taken by a ship with a prisoner cell is captured instead.
func loot(wi: int, o: Dictionary):
	if g.get("merc") != null and g.merc.capture(wi, o):
		return
	if g.get("merc") != null:
		g.merc.board(o)
	var c: Dictionary = g.combat.cls(str(o.cls))
	var pay := roundf(float(c.cost) * rng.randf_range(0.08, 0.16) * g.pay.found_mult())
	g.earn(pay)
	g.notify("Stripped the disabled %s: +₢%s in components" % [str(c.name).to_lower(), g.fmt(pay)], Color("#ffd27a"))
	g.bus.emit_event("ship_destroyed", {"who": str(o.fac), "crew": str(o.get("crew", "")), "cls": str(o.cls), "p": o.p, "wi": wi, "by": "you", "looted": true})
	o.looted = true
	g.combat.destroy(wi, o)

# ------------------------------------------------------------------ step

func step(dt: float, docked: bool):
	var s := st()
	var wi := int(g.S.current)
	shield_flash = shield_flash.move_toward(Vector2.ZERO, dt * 2.0)
	flare_t = maxf(0.0, flare_t - dt)
	flare_cd = maxf(0.0, flare_cd - dt)
	s.heat = maxf(0.0, float(s.get("heat", 0.0)) - dt / 600.0)
	if docked:
		s.med_wi = wi
		if not docked_rearm:
			docked_rearm = true
			if rented():
				s.crew = false
				g.notify("Robot turret pilots signed off at the dock", Color("#8fd8ff"))
			var spent := rearm()
			# v0.24: repairs are no longer automatic: walk to the damage in
			# your hangar (cheaper) or pay for the full station repair
			if repair_cost() > 0.0 and g.bonds.deeds.mended(int(g.S.current)):
				repair_now()
				g.notify("The families of Lights-On have mended your ship. They won't hear of money", Color("#8fe07a"))
			elif repair_cost() > 0.0:
				g.notify("Ship damaged: fix it aboard in the hangar, or pay the station repair (₢%s)" % g.fmt(repair_cost()), Color("#ffb347"))
			if spent > 0.0:
				g.notify("Rearmed: -₢%s" % g.fmt(spent), Color("#ffd27a"))
	else:
		docked_rearm = false
	if claim_pending():
		clear_missiles()
		return
	# shields recharge after a quiet spell
	s.calm = float(s.calm) + dt
	if float(s.calm) > SHIELD_DELAY and not (g.get("damage") != null and g.damage.shields_offline()):
		var rate: float = shield_max() * 0.12 * float(g.db.hull(int(g.S.hull_id)).get("regen", 1.0)) * g.ship.Refit.mult(g.S, int(g.S.hull_id), "regen") * (1.25 if g.ship.spec("gunnery") >= 2 else 1.0) * dt
		for f in ["f", "r"]:
			s["sh_" + f] = minf(shield_max(), shield(f) + rate)
	update_lock(dt)
	# v0.71 crew jobs: the engineer patches subsystems, the co-pilot flares
	if g.get("companions") != null:
		g.companions.step_crew(dt)
	var w: Dictionary = g.S.worlds[wi]
	enemy_missiles(w, dt)
	step_missiles(dt)
	if ambush_t >= 0.0:
		ambush_t -= dt
		if ambush_t < 0.0:
			spring_ambush(wi)
	site_t += dt
	if site_t >= 1.0:
		site_t = 0.0
		step_sites(wi)
	# fly over a disabled ship to strip it (v0.48: one with a load and room
	# to walk asks first: board it on foot or crack its hold, boarding.gd)
	for o in w.get("warships", []).duplicate():
		if o.get("disabled", false) and not o.get("pact", false) and o.p.distance_to(g.S.player) < 50.0:
			if g.get("boarding") != null and g.boarding.boardable(o):
				continue
			loot(wi, o)

## True while a hostile ship is close enough that your guns take priority
## over the mining laser.
func engaged() -> bool:
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	for o in w.get("warships", []):
		# passive outlaws (Clan runners on their lane) don't take over the trigger
		var threat: bool = o.get("aggro", false) or (str(o.fac) != "you" and g.combat.hostile(str(o.fac), "you"))
		if threat and not o.get("disabled", false) and o.p.distance_squared_to(g.S.player) < 320.0 * 320.0:
			return true
	return false

# ---------------------------------------------------------------- drawing

func draw(dr, _wi: int):
	var ci: CanvasItem = dr.ci
	var lw := 1.5 / maxf(0.25, g.zoom)
	var solid: bool = g.strikes.on()       # drawn as models (art/strikes.gd)
	for i in range(0 if solid else m_pos.size()):
		var col := Color("#ffd27a") if m_own[i] == 0 else Color("#ff5a4a")
		var tail: Vector2 = m_pos[i] - m_vel[i].normalized() * 14.0
		ci.draw_line(tail, m_pos[i], Color(col, 0.6), lw * 1.5)
		ci.draw_rect(Rect2(m_pos[i] - Vector2(2, 2), Vector2(4, 4)), col)
	if claim_pending():
		return
	var p: Vector2 = g.S.player
	var face := float(g.S.facing)
	if shield_flash.x > 0.01 and not solid:
		ci.draw_arc(p, 30.0, face - 1.2, face + 1.2, 16, Color(0.5, 0.85, 1.0, shield_flash.x * 0.8), lw * 2.0)
	if shield_flash.y > 0.01 and not solid:
		ci.draw_arc(p, 30.0, face + PI - 1.2, face + PI + 1.2, 16, Color(0.5, 0.85, 1.0, shield_flash.y * 0.8), lw * 2.0)
	if flare_t > 0.0 and not solid:
		var k := FLARE_TIME - flare_t
		for j in range(4):
			var fp := p - Vector2.from_angle(face + (j - 1.5) * 0.5) * (20.0 + k * 90.0)
			ci.draw_rect(Rect2(fp - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.8, 0.4, flare_t / FLARE_TIME))
	# the missile lock ring is drawn by the visor's target box (src/ui/visor.gd)

## One line for the HUD: shields and ordnance.
func hud_line() -> String:
	var s := st()
	var worst := ""
	for k in SUBSYSTEMS:
		if sub(k) < 0.7:
			worst += " %s %d%%" % [k.substr(0, 3).to_upper(), int(sub(k) * 100.0)]
	var special: String = g.crafting.hud_text() if g.get("crafting") != null else ""
	return "SHD F%d R%d  MSL %d  FLR %d%s%s" % [int(shield("f")), int(shield("r")), int(s.missiles), int(s.flares), ("  DMG" + worst) if worst != "" else "", ("  " + special) if special != "" else ""]

## The bounty for clearing a hostile group in space of this security level
## (hostile sites; travel_events.gd pays a share of it for an ambush).
func site_bounty(sec: String) -> float:
	return g.pay.job_pay(g.pay.flying_rank(), float(SITE_MINUTES.get(sec, 3.5)))
