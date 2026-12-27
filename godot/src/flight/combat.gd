extends RefCounted
## Combat core (factions stage 3). Pure simulation: no drawing in the logic,
## so other views (a 3D cockpit later) can drive the same fights.
##
##  * Ten warship classes with a counter table, built at shipyards from
##    credits plus manufactured parts, in a visible construction queue.
##  * v0.79: your warships take one order per planet, Guard (hunt anything
##    hostile on the planet, raiders first, then hold by the station) or
##    Escort (stay with you). No doctrines or command points: each planet
##    bases up to MAX_BASED hulls (more at fortress and Great stations).
##    Badly damaged ships fall back to the station to repair, and losses are
##    replaced where a shipyard and parts allow.
##  * Raids by hostile factions, paid from their treasury, announced ahead,
##    escalating with the player's territory and progress. Raiders steal
##    cargo and disable civilian vehicles; they never destroy them and never
##    touch the station or home sectors (the protected foundation).
##  * Destroyed warships leave wrecks. Salvaging foreign wrecks yields tech
##    fragments; four unlock a faction module for all your warships.
##  * v0.79: sieges are gone. Sectors are only the layout of faction space
##    since v0.77, so a war fleet can no longer take one; old saves' siege
##    fleets turn aggressive (navy()).
##  * Battles are saved with the world and resume on return; offline time
##    never destroys ships or removes territory (raids are resolved as a
##    capped ore loss).

const SIZE := {"fighter": "small", "interceptor": "small", "gunship": "light", "corvette": "light", "frigate": "medium",
	"destroyer": "medium", "cruiser": "heavy", "battleship": "heavy", "carrier": "capital", "dreadnought": "capital", "pdturret": "light"}

## hp, shield, dps, range, speed, command points, build seconds, credits, parts {res index: n}
const CLASSES := {
	"fighter":     {"name": "Fighter", "hp": 60.0, "sh": 0.0, "dps": 9.0, "rng": 140.0, "spd": 240.0, "cp": 1, "time": 20.0, "cost": 1500.0, "mats": {32: 6, 34: 4}, "unlock": 1,
		"role": "Interception and cheap defence"},
	"interceptor": {"name": "Interceptor", "hp": 70.0, "sh": 10.0, "dps": 11.0, "rng": 150.0, "spd": 330.0, "cp": 1, "time": 28.0, "cost": 2400.0, "mats": {32: 6, 34: 6, 39: 1}, "unlock": 1,
		"role": "Pursuit and rapid response"},
	"gunship":     {"name": "Gunship", "hp": 160.0, "sh": 20.0, "dps": 16.0, "rng": 170.0, "spd": 180.0, "cp": 2, "time": 45.0, "cost": 4000.0, "mats": {33: 4, 34: 6}, "unlock": 1,
		"role": "Anti-fighter and civilian escort"},
	"corvette":    {"name": "Corvette", "hp": 220.0, "sh": 30.0, "dps": 20.0, "rng": 190.0, "spd": 200.0, "cp": 2, "time": 60.0, "cost": 6000.0, "mats": {33: 6, 37: 1, 39: 2}, "unlock": 2,
		"role": "Patrols and raiding"},
	"frigate":     {"name": "Frigate", "hp": 420.0, "sh": 90.0, "dps": 22.0, "rng": 220.0, "spd": 150.0, "cp": 3, "time": 90.0, "cost": 12000.0, "mats": {33: 10, 37: 3, 45: 4}, "unlock": 3,
		"role": "Fleet support: shields and repairs nearby ships"},
	"destroyer":   {"name": "Destroyer", "hp": 480.0, "sh": 60.0, "dps": 40.0, "rng": 260.0, "spd": 150.0, "cp": 3, "time": 110.0, "cost": 18000.0, "mats": {43: 4, 37: 4, 39: 4}, "unlock": 3,
		"role": "Anti-capital strike"},
	"cruiser":     {"name": "Cruiser", "hp": 1100.0, "sh": 200.0, "dps": 60.0, "rng": 260.0, "spd": 120.0, "cp": 5, "time": 180.0, "cost": 40000.0, "mats": {43: 10, 38: 4, 37: 6}, "unlock": 5,
		"role": "Versatile medium-heavy combat"},
	"battleship":  {"name": "Battleship", "hp": 2600.0, "sh": 500.0, "dps": 120.0, "rng": 300.0, "spd": 85.0, "cp": 8, "time": 300.0, "cost": 90000.0, "mats": {43: 24, 38: 8, 40: 4}, "unlock": 7,
		"role": "Sustained heavy firepower"},
	"carrier":     {"name": "Carrier", "hp": 2200.0, "sh": 400.0, "dps": 30.0, "rng": 320.0, "spd": 80.0, "cp": 8, "time": 320.0, "cost": 110000.0, "mats": {43: 18, 44: 6, 41: 2}, "unlock": 9, "foreign": true,
		"role": "Launches fighter wings"},
	"dreadnought": {"name": "Dreadnought", "hp": 7000.0, "sh": 1500.0, "dps": 300.0, "rng": 340.0, "spd": 60.0, "cp": 14, "time": 600.0, "cost": 300000.0, "mats": {46: 8, 43: 40, 42: 2, 41: 4}, "unlock": 12, "foreign": true,
		"role": "Capital-class superiority"},
	"pdturret":    {"name": "Point-defence battery", "hp": 300.0, "sh": 60.0, "dps": 14.0, "rng": 240.0, "spd": 0.0, "cp": 1, "time": 30.0, "cost": 3000.0, "mats": {33: 4, 34: 4}, "unlock": 1,
		"role": "Static defence at the station", "static": true},
}
const ORDER := ["fighter", "interceptor", "gunship", "corvette", "frigate", "destroyer", "cruiser", "battleship", "carrier", "dreadnought", "pdturret"]

## Damage multiplier by attacker class against target size.
const COUNTER := {
	"fighter":     {"small": 1.0, "light": 0.9, "medium": 1.0, "heavy": 1.3, "capital": 1.5},
	"interceptor": {"small": 2.0, "light": 1.2, "medium": 0.6, "heavy": 0.4, "capital": 0.4},
	"gunship":     {"small": 2.6, "light": 1.2, "medium": 0.6, "heavy": 0.4, "capital": 0.3},
	"corvette":    {"small": 1.2, "light": 1.5, "medium": 1.1, "heavy": 0.6, "capital": 0.5},
	"frigate":     {"small": 1.2, "light": 1.0, "medium": 1.0, "heavy": 0.8, "capital": 0.7},
	"destroyer":   {"small": 0.3, "light": 0.6, "medium": 1.2, "heavy": 2.2, "capital": 2.6},
	"cruiser":     {"small": 0.8, "light": 1.1, "medium": 1.3, "heavy": 1.0, "capital": 0.9},
	"battleship":  {"small": 0.25, "light": 0.6, "medium": 1.2, "heavy": 1.4, "capital": 1.3},
	"carrier":     {"small": 1.0, "light": 1.0, "medium": 1.0, "heavy": 1.0, "capital": 1.0},
	"dreadnought": {"small": 0.2, "light": 0.5, "medium": 1.2, "heavy": 1.5, "capital": 1.6},
	"pdturret":    {"small": 2.4, "light": 1.4, "medium": 0.7, "heavy": 0.4, "capital": 0.3},
}
## Orders for your warships at a planet (w.war_order).
const ORDERS := ["guard", "escort"]
const ORDER_NAMES := {"guard": "Guard station", "escort": "Escort me"}
const ORDER_TEXT := {"guard": "Hunt anything hostile on this planet, raiders on your vehicles first, then hold by the station.",
	"escort": "Fly with you while you're at this planet and fight what comes near. Elsewhere they guard the station."}
const RETREAT := 0.3          # ships fall back to repair below this share of hull
const MAX_BASED := 12         # warships (and turrets) a planet can base
const ESCORT_RANGE := 700.0

## Faction modules unlocked by salvage (four fragments each).
const TECH := {
	"vharr_lance":    {"fac": "vharr", "name": "Vharr lance emitters", "desc": "+25% warship damage (energy weapons)."},
	"vharr_regen":    {"fac": "vharr", "name": "Self-repairing armour", "desc": "Warships regenerate 1% hull a second out of combat."},
	"rust_scrap":     {"fac": "rust", "name": "Salvaged plating", "desc": "Repairs at the station are free and twice as fast."},
	"rust_salvage":   {"fac": "rust", "name": "Scavenger rigs", "desc": "+50% salvage from wrecks."},
	"concord_shield": {"fac": "concord", "name": "Concord shield lattice", "desc": "+40% warship shields."},
	"concord_focus":  {"fac": "concord", "name": "Precision focusing", "desc": "+30% weapon range."},
}
const FRAGMENTS := 4
const STATION_SAFE := 420.0   # raiders never enter this radius of the station
const REPAIR_RADIUS := 260.0
const WARNING := 45.0

## Classes each faction prefers in its raids (from cheap to heavy).
const FAC_MIX := {"vharr": ["fighter", "corvette", "destroyer", "fighter", "cruiser", "dreadnought"],
	"rust": ["gunship", "corvette", "fighter", "frigate", "cruiser", "battleship"],
	"concord": ["interceptor", "frigate", "cruiser", "battleship", "carrier"]}

var g
var retarget := 0.0

var slots := {}               # warship id -> its place in its world's list (find())

func _init(game):
	g = game

func cls(k: String) -> Dictionary:
	return CLASSES.get(k, CLASSES.fighter)

# ------------------------------------------------------------ player state

func navy() -> Dictionary:
	if not g.S.has("navy"):
		g.S.navy = {}
	var n: Dictionary = g.S.navy
	if not n.has("queue"):
		n.queue = []
		n.fleets = [{"name": "Warships", "retreat": RETREAT, "auto": true}]
		n.tech = {}
		n.frag = {}
		n.next = 1
	if n.fleets.size() > 1 or n.fleets[0].has("doctrine"):
		# v0.79: war fleets, doctrines and sector targets are gone; every
		# warship belongs to the one group and takes its planet's order
		n.fleets = [{"name": "Warships", "retreat": RETREAT, "auto": bool(n.fleets[0].get("auto", true))}]
		for w in g.S.worlds:
			for s in w.get("warships", []):
				if str(s.get("fac", "")) == "you":
					s.fleet = 0
	return n

## Your warships' order at planet wi: "guard" or "escort".
func war_order(wi: int) -> String:
	var o := str(g.S.worlds[wi].get("war_order", "guard"))
	return o if ORDERS.has(o) else "guard"

func set_war_order(wi: int, o: String):
	if ORDERS.has(o):
		g.S.worlds[wi].war_order = o

## How many warships planet wi can base: MAX_BASED, +6 at a fortress
## station, +4 at a Great station.
func based_cap(wi: int) -> int:
	var n := MAX_BASED
	if g.get("colonies") != null:
		n += g.colonies.based_bonus(wi)
	return n

## Your warships at planet wi, plus the hulls queued there.
func based(wi: int) -> int:
	var n := 0
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.fac) == "you" and not s.has("from"):
			n += 1
	for q in navy().queue:
		if int(q.wi) == wi:
			n += 1
	return n

## Combat effects need the tech active (integrated); build unlocks only
## need it owned. Foreign tech (stage 4) owns the store when present.
func _ftech():
	return g.get("ftech")

func has_tech(k: String) -> bool:
	var f = _ftech()
	if f != null:
		return f.active(k)
	return navy().tech.get(k, false)

func owns_tech(k: String) -> bool:
	var f = _ftech()
	if f != null:
		return f.owned(k)
	return navy().tech.get(k, false)

func foreign_count() -> int:
	var n := 0
	for k in TECH:
		if owns_tech(k):
			n += 1
	return n

## Diplomacy (stage 4) can forbid raids during truces and pacts.
func raids_allowed(fac: String, wi: int) -> bool:
	var d = g.get("diplomacy")
	return d == null or d.raids_allowed(fac, wi)

## Strength of a war fleet: summed hp+shields times dps, for escort risk.
func fleet_power(fi: int) -> float:
	var p := 0.0
	for w in g.S.worlds:
		for s in w.get("warships", []):
			if str(s.fac) == "you" and int(s.get("fleet", 0)) == fi:
				p += sqrt(float(s.hp + s.get("sh", 0.0)) * dps(s))
	return p

func shipyard(wi: int) -> Dictionary:
	for b in g.S.worlds[wi].structures:
		if b.key == "shipyard":
			return b
	return {}

func build_lock(k: String, wi: int) -> String:
	var c := cls(k)
	if k != "pdturret" and shipyard(wi).is_empty():
		return "Needs a shipyard on this planet"
	if int(g.S.unlocked) < int(c.unlock):
		return "Unlocks after charting %d planets" % int(c.unlock)
	if c.get("foreign", false) and foreign_count() == 0:
		return "Needs a faction technology (salvage foreign wrecks)"
	if based(wi) >= based_cap(wi):
		return "No room: %d of %d warships based here" % [based(wi), based_cap(wi)]
	return g.industry.missing_text(float(c.cost), mats(k))

func mats(k: String) -> Dictionary:
	var out := {}
	var m: Dictionary = cls(k).mats
	for i in m:
		out[str(i)] = int(m[i])
	return out

## Order a warship; it is built in the shipyard queue on this planet.
func order(k: String, wi: int, fleet_i := 0) -> bool:
	if build_lock(k, wi) != "":
		return false
	if not g.industry.pay(float(cls(k).cost), mats(k)):
		return false
	var n := navy()
	n.queue.append({"cls": k, "wi": wi, "prog": 0.0, "fleet": fleet_i})
	g.notify("%s ordered at %s" % [cls(k).name, g.db.planets[wi].name], Color("#ffc457"))
	return true

func step_queue(dt: float):
	var n := navy()
	var busy := {}
	for q in n.queue.duplicate():
		var wi := int(q.wi)
		if busy.has(wi):
			continue  # one hull at a time per shipyard
		busy[wi] = true
		var sp: float = g.colonies.yard_speed(wi) if g.get("colonies") != null else 1.0
		q.prog = float(q.prog) + dt * sp / float(cls(str(q.cls)).time)
		if float(q.prog) >= 1.0:
			n.queue.erase(q)
			var at: Vector2 = shipyard(wi).get("p", Vector2(0, -120)) if str(q.cls) != "pdturret" else turret_spot(wi)
			var s := spawn(wi, "you", str(q.cls), at)
			s.fleet = int(q.fleet)
			if wi == int(g.S.current):
				g.notify("%s launched" % cls(str(q.cls)).name, Color("#8fe07a"))

## The hull being built at a planet's shipyard, for the construction view.
func building(wi: int) -> Dictionary:
	for q in navy().queue:
		if int(q.wi) == wi:
			return q
	return {}

func turret_spot(wi: int) -> Vector2:
	var k := 0
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.cls) == "pdturret":
			k += 1
	return Vector2.from_angle(k * 2.4 + 0.6) * (230.0 + 40.0 * (k / 6))

# ------------------------------------------------------------------ ships

func spawn(wi: int, fac: String, k: String, p: Vector2) -> Dictionary:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("warships"):
		w.warships = []
	var c := cls(k)
	var n := navy()
	var s := {"id": int(n.next), "fac": fac, "cls": k, "p": p, "a": -PI / 2, "hp": max_hp(fac, k), "sh": max_sh(fac, k), "tid": -1, "fleet": 0, "state": "idle", "cool": 0.0, "kills": 0}
	n.next = int(n.next) + 1
	w.warships.append(s)
	return s

## A pirate: the Clans' ship stats and loot, in one of the pirates' own ships.
## Nothing a pirate does or suffers counts as the Clans' (is_pirate()).
func spawn_pirate(wi: int, k: String, p: Vector2) -> Dictionary:
	var s := spawn(wi, "rust", k, p)
	s.crew = "pirate"
	return s

func is_pirate(s: Dictionary) -> bool:
	return str(s.get("crew", "")) == "pirate"

## Pirates and freelance bounty hunters: their own crews, in ships with the
## Clans' stats (fac "rust"). Takes a ship or a ship_destroyed event.
func independent(s: Dictionary) -> bool:
	return str(s.get("crew", "")) in ["pirate", "hunter"]

## Whose ship this is, in a word: "Pirates", a renegade's crew, or a faction.
func whose(s: Dictionary) -> String:
	if s.has("band"):
		return str(s.band)
	if is_pirate(s):
		return "Pirate"
	if str(s.get("crew", "")) == "hunter":
		return "Bounty hunter"
	return str(g.factions.def(str(s.fac)).get("short", str(s.fac)))

func max_hp(fac: String, k: String) -> float:
	return float(cls(k).hp) * (1.15 if fac == "vharr" else 1.0)

## One ship's caps: mission raiders are toughened by tier (toughen()).
func hp_cap(s: Dictionary) -> float:
	return max_hp(str(s.fac), str(s.cls)) * float(s.get("tough", 1.0))

func sh_cap(s: Dictionary) -> float:
	return max_sh(str(s.fac), str(s.cls)) * float(s.get("tough", 1.0))

## v0.86 mission difficulty: raiders posted by a mission of tier 0-4 (Easy
## to Elite) carry more hull and shields and hit harder. Raider classes are
## fleet units (a fighter has 60 hull), and the ship each tier expects kills
## one in a second or two: the mission bot (tests/mission_bot.gd) had every
## ladder rung, the Elite warlord included, over in under a minute with the
## hull above 95%. Hunts (ladder rungs, claim-jumper bounties) take the full
## boost; raiders that come at you on the way through something else
## (convoy waves, blockade cordons, prize-rock guards, mining pirates) take
## its square root.
const TIER_TOUGH := [6.0, 14.0, 20.0, 6.0, 5.0]
const TIER_PUNCH := [1.0, 1.6, 2.0, 2.2, 2.4]
func toughen(s: Dictionary, tier: int, hunt := true) -> Dictionary:
	var t := clampi(tier, 0, TIER_TOUGH.size() - 1)
	var k := 1.0 if hunt else 0.5
	s.tough = pow(float(TIER_TOUGH[t]), k)
	s.punch = pow(float(TIER_PUNCH[t]), k)
	s.hp = hp_cap(s)
	s.sh = sh_cap(s)
	return s

func max_sh(fac: String, k: String) -> float:
	var m := 1.0
	if fac == "concord":
		m = 1.6
	elif fac == "you" and has_tech("concord_shield"):
		m = 1.4
	return float(cls(k).sh) * m

func dps(s: Dictionary) -> float:
	var d := float(cls(str(s.cls)).dps) * esub_guns(s) * float(s.get("punch", 1.0))
	if str(s.fac) == "vharr" or (str(s.fac) == "you" and has_tech("vharr_lance")):
		d *= 1.25
	if str(s.fac) == "you" and has_tech("rust_jury"):
		d *= 1.15
	return d

func reach(s: Dictionary) -> float:
	var r := float(cls(str(s.cls)).rng)
	if str(s.fac) == "concord" or (str(s.fac) == "you" and has_tech("concord_focus")):
		r *= 1.3
	return r

func hostile(a: String, b: String) -> bool:
	if a == b:
		return false
	if a == "you" or b == "you":
		var o := b if a == "you" else a
		return g.factions.standing(o) <= -50.0 or o == "vharr"
	return (a == "vharr") != (b == "vharr")  # everyone fights the Vharr

## True for a warship that fights your own ship: its faction is hostile to
## you, or it is an aggressive site defender or ambusher (pirates shoot at
## everyone; they are nobody's faction, so your Clan standing means nothing).
func foe_of_player(o: Dictionary) -> bool:
	if str(o.fac) == "you" or o.get("pact", false) or o.get("parley", false):
		return false         # yours, on your side of a fleet battle, or pirates still talking
	return o.get("aggro", false) or o.get("outlaw", false) or is_pirate(o) or hostile(str(o.fac), "you")

func _foes(a: Dictionary, b: Dictionary) -> bool:
	# the two sides of a galaxy event fight each other whatever their factions
	if a.has("ev_side") and b.has("ev_side") and int(a.get("ev", -1)) == int(b.get("ev", -2)):
		return str(a.ev_side) != str(b.ev_side)
	if str(a.fac) == "you":
		return foe_of_player(b)
	if str(b.fac) == "you":
		return foe_of_player(a)
	return hostile(str(a.fac), str(b.fac))

## Your guns (beam or missile) on a warship. Badly hurt ships may lose power
## and drift disabled instead of exploding, ready to be stripped.
func player_damage(wi: int, t: Dictionary, amt: float) -> bool:
	if t.has("deep"):
		g.deep.struck(t, amt)          # a giant's weak place (galaxy/deep/)
		return false
	if t.get("pact", false) and t.has("react") and not (g.pilot.weapons_free and int(g.pilot.lock_id) == int(t.id)):
		return false                   # a stray shot at somebody helping you (reactions.gd)
	# shooting police or a lawful ship is a crime (the law decides if anyone saw)
	var lawful_victim: bool = t.get("police", false) or not (foe_of_player(t) or t.get("parley", false))
	if lawful_victim and g.get("law") != null and not t.get("assaulted", false):
		t.assaulted = true
		g.law.report("police_assault" if t.get("police", false) else "assault", wi, t.p, {"victim": str(t.fac)})
		g.kith.harmed(t, "assault")
	if pilot_aim() != "":
		var g_k: float = g.bgoals.guard(t, true) if t.has("row") else 1.0
		amt = aimed_hit(t, amt * g_k, pilot_aim()) / g_k
	if g.get("abilities") != null:
		amt *= g.abilities.paint_mult(t)      # Target Painter
	if t.has("row"):
		amt *= g.bgoals.guard(t, true)        # a flagship behind its pylons (battle_goals.gd)
		g.battle.hurt(t, amt)
	if hit(wi, t, amt):
		# a ship with a prisoner cell fires to cripple a bounty target, not kill it
		if (int(t.get("bounty", -1)) >= 0 or t.has("outlaw_id")) and not t.get("disabled", false) and g.get("merc") != null and g.merc.cells() > 0:
			t.hp = 1.0
			disable(t)
			return false
		t.by_player = true
		if lawful_victim and g.get("law") != null:
			g.law.report("police_kill" if t.get("police", false) else "murder", wi, t.p, {"victim": str(t.fac)})
		destroy(wi, t)
		return true
	var c := cls(str(t.cls))
	if g.get("tactics") != null and foe_of_player(t) and wi == int(g.S.current):
		g.tactics.check_morale(t)
	if not c.get("static", false) and not t.get("disabled", false) and esub(t, "engines") <= 0.0:
		disable(t, "Engines knocked out! ")
	elif not c.get("static", false) and not t.get("disabled", false) and float(t.hp) < hp_cap(t) * 0.3 and randf() < 0.004 * amt:
		disable(t)
	return false

# ---------------------------------------------------- enemy subsystems
## Aimed targeting: enemy ships have engines, weapons and shields. Your
## hits only wear the part you aim at (pilot.aim_sub), and only with the
## damage that gets past its shields; a quarter of that damage goes into the
## part instead of the hull. Worn engines slow a ship and knock it out
## (disabled, ready to board) at zero; worn guns fire weaker and go silent
## at zero; a worn emitter holds and recharges less, none at zero.

const ENEMY_SUBS := ["engines", "weapons", "shields"]
const AIM_HULL := 0.75      # share of through-damage still dealt to the hull
const AIM_WEAR := 2.5       # part lost per max-hull of through-damage

func pilot_aim() -> String:
	return str(g.pilot.aim_sub) if g.get("pilot") != null else ""

## Condition of one part of a warship, 0..1 (1 until it is first hit).
func esub(s: Dictionary, k: String) -> float:
	return float((s.get("sub", {}) as Dictionary).get(k, 1.0))

## Gun output from the weapons part: 35% when nearly gone, none at zero.
func esub_guns(s: Dictionary) -> float:
	var w := esub(s, "weapons")
	return 0.0 if w <= 0.0 else lerpf(0.35, 1.0, w)

## Damage aimed at part `k`: wears it with what gets past the shields and
## returns the damage left for hit(). Static batteries have no engines.
func aimed_hit(t: Dictionary, amt: float, k: String) -> float:
	if not k in ENEMY_SUBS or t.get("disabled", false) or (k == "engines" and cls(str(t.cls)).get("static", false)):
		return amt
	var through := maxf(0.0, amt - float(t.get("sh", 0.0)))
	if through <= 0.0:
		return amt
	if not t.has("sub"):
		t.sub = {"engines": 1.0, "weapons": 1.0, "shields": 1.0}
	var was := esub(t, k)
	t.sub[k] = maxf(0.0, was - through / maxf(1.0, hp_cap(t)) * AIM_WEAR)
	if was > 0.0 and float(t.sub[k]) <= 0.0:
		var nm := str(cls(str(t.cls)).name)
		if k == "weapons":
			g.notify("%s weapons knocked out: its guns are silent" % nm, Color("#ffd27a"))
		elif k == "shields":
			t.sh = 0.0
			g.notify("%s shield emitter knocked out: no more shields" % nm, Color("#ffd27a"))
	return amt - through * (1.0 - AIM_HULL)

func disable(t: Dictionary, why := ""):
	if t.get("cmdr", false) and g.finale.holds(t):
		return
	t.disabled = true
	t.tid = -1
	t.sh = 0.0
	if t.get("kept", false):
		return           # one you were looking after (joint_jobs.gd): nothing to strip
	var take: bool = (int(t.get("bounty", -1)) >= 0 or t.has("outlaw_id")) and g.get("merc") != null and g.merc.cells() > 0
	var what := "take them prisoner" if take else "strip it"
	if not take and g.get("boarding") != null and g.boarding.boardable(t):
		what = "dock and board it, or crack its hold"
	g.notify("%s%s disabled: fly alongside to %s" % [why, str(cls(str(t.cls)).name), what], Color("#ffd27a"))

func enemies_present(wi: int, fac := "you") -> bool:
	for s in g.S.worlds[wi].get("warships", []):
		if hostile(fac, str(s.fac)):
			return true
	return false

## Apply damage: shields first, then hull. Returns true if destroyed.
func hit(wi: int, s: Dictionary, amt: float) -> bool:
	if g.get("abilities") != null:
		amt = g.abilities.covered(s, amt)      # the Chorus projector sings over it
	s.calm = 0.0
	var sh := float(s.sh)
	if sh > 0.0:
		var a := minf(sh, amt)
		s.sh = sh - a
		amt -= a
	s.hp = float(s.hp) - amt
	if s.get("cmdr", false) and g.finale.holds(s):
		s.hp = maxf(float(s.hp), hp_cap(s) * g.finale.FLOOR)      # you have to go aboard for this one
	if (s.get("boardjob", false) or s.get("cripple", false)) and float(s.hp) <= 0.0:
		s.hp = 1.0                    # a story ship you have to go aboard (story.gd), or a freighter to stop (side_jobs.gd)
		if not s.get("disabled", false):
			disable(s)
	return float(s.hp) <= 0.0

func destroy(wi: int, s: Dictionary):
	var w: Dictionary = g.S.worlds[wi]
	w.warships.erase(s)
	if s.get("hauler", false) and g.get("base") != null:
		g.base.on_lost(s)
	if s.has("captain"):
		g.captains.shot_down(wi, s)
	if s.get("flagship", false) and g.get("flagship") != null:
		g.flagship.on_lost(s)
	if s.has("bay_wing") and g.get("flagship") != null:
		g.flagship.on_wing_lost(s)
	if not w.has("wrecks"):
		w.wrecks = []
	# a fleet battle leaves its bigger wrecks, not two hundred of them
	var line: bool = s.has("row")
	if str(s.cls) != "pdturret" and not s.has("ally_job") and not (line and (w.wrecks.size() >= 14 or SIZE[str(s.cls)] in ["small", "light"])):
		w.wrecks.append({"p": s.p, "fac": str(s.fac), "cls": str(s.cls), "t": 0.0, "whose": whose(s)})
	if not line or s.get("by_player", false):
		g.S.stats["ships_lost" if str(s.fac) == "you" else "ships_destroyed"] = int(g.S.stats.get("ships_lost" if str(s.fac) == "you" else "ships_destroyed", 0)) + 1
	if g.get("bus") != null and not s.get("looted", false):
		g.bus.emit_event("ship_destroyed", {"who": str(s.fac), "crew": str(s.get("crew", "")), "cls": str(s.cls), "p": s.p, "wi": wi, "by": "you" if s.get("by_player", false) else "", "site": str(s.get("site", "")), "hunter": s.get("hunter", false), "licensed": s.get("licensed", false),
			"ev": int(s.get("ev", -1)), "side": str(s.get("ev_side", "")), "cmdr": s.get("cmdr", false), "goal": str(s.get("goal", "")), "assist": line and g.battle.assisted(s), "ulted": s.get("ulted", false), "outlaw": int(s.get("outlaw_id", -1)), "wing_of": int(s.get("wing_of", -1)), "wing_name": str(s.get("wing_name", ""))})
	if wi == int(g.S.current):
		if g.get("cfx") != null:
			g.cfx.break_up(s, float(g.dogfight.HIT_R.get(g.dogfight.size_of(s), 14.0)) if g.get("dogfight") != null else 14.0)
		# v0.38: a cargo ship blown apart scatters what survives as crates
		if g.get("haul") != null and not s.get("looted", false):
			var it: Dictionary = g.haul.ship_items(s)
			if not it.is_empty():
				g.haul.spill(wi, s.p, it, true, int(s.get("job", -1)))
	if s.get("assaulted", false):
		g.kith.harmed(s, "kill")
	if g.get("jobs") != null:
		g.jobs.on_kill(s)
	# automatic reinforcement: replace losses where a shipyard and parts allow
	if str(s.fac) == "you" and not s.has("from"):
		var fl: Dictionary = navy().fleets[clampi(int(s.fleet), 0, navy().fleets.size() - 1)]
		if fl.get("auto", true):
			for yi in range(g.S.worlds.size()):
				if not shipyard(yi).is_empty() and order(str(s.cls), yi, int(s.fleet)):
					break

# --------------------------------------------------------------- stepping

func step_world(wi: int, dt: float, vis: bool):
	var w: Dictionary = g.S.worlds[wi]
	if w.get("stub", false):
		return
	step_raids(wi, dt)
	var ships: Array = w.get("warships", [])
	if wi == int(g.S.current) and g.get("dogfight") != null:
		g.dogfight.step_world_bolts(wi, dt)
	w.erase("outpost_hp")      # sieges are gone (v0.79)
	if ships.is_empty():
		step_wrecks(wi, dt)
		return
	var fleets: Array = navy().fleets
	var dead: Array = []
	var ab = g.get("abilities")
	for s in ships:
		if float(s.hp) <= 0.0:
			continue
		var c := cls(str(s.cls))
		s.cool = maxf(0.0, float(s.cool) - dt)
		s.calm = float(s.get("calm", 0.0)) + dt
		# shields recharge out of combat; Vharr armour knits itself
		if float(s.calm) > 4.0 and not (ab != null and ab.emp_locked(s)):
			var shf := esub(s, "shields")    # a worn emitter holds and recharges less
			s.sh = minf(sh_cap(s) * shf, float(s.sh) + sh_cap(s) * 0.08 * shf * dt)
			if str(s.fac) == "vharr" or (str(s.fac) == "you" and has_tech("vharr_regen")):
				s.hp = minf(hp_cap(s), float(s.hp) + hp_cap(s) * 0.01 * dt)
		if s.get("disabled", false):
			s.tid = -1
			continue
		# stunned by a ship ability (abilities.gd): it drifts, nothing else
		if ab != null and wi == int(g.S.current) and ab.held(s, dt):
			continue
		var p_was: Vector2 = s.p
		if s.get("scripted", false):
			pass     # moved by merc.gd (convoys, traders, wingmen); still fires at its target
		elif str(s.fac) == "you":
			player_ship(wi, w, s, fleets[clampi(int(s.fleet), 0, fleets.size() - 1)], dt)
		elif ab != null and wi == int(g.S.current) and ab.decoy_on() and foe_of_player(s):
			# Decoy Holo: hostiles fly and fire at the copy as if it were you
			var real_p: Vector2 = g.S.player
			var real_v: Vector2 = g.S.velocity
			g.S.player = ab.lure()
			g.S.velocity = ab.lure_vel()
			ai_ship(wi, w, s, dt)
			g.S.player = real_p
			g.S.velocity = real_v
		else:
			ai_ship(wi, w, s, dt)
		# its engines stalled by an Ion Net (abilities.gd): it turns and fires, nothing more
		if ab != null and wi == int(g.S.current) and ab.stalled(s):
			s.p = p_was
		# fire at the current target
		var t: Dictionary = find(w, int(s.tid))
		var bear: float = g.bmoves.beam_k(s, t) if s.has("row") and not t.is_empty() else 1.0
		if bear > 0.0 and not t.is_empty() and s.p.distance_to(t.p) <= reach(s):
			var mult: float = bear * COUNTER[str(s.cls)][SIZE[str(t.cls)]]
			if s.has("row") or t.has("row"):
				mult *= g.battle.vs_mult(s, t)      # a fleet battle's line (fleet_battle.gd)
			if hit(wi, t, dps(s) * mult * dt):
				dead.append(t)
				s.kills = int(s.kills) + 1
				s.tid = -1
				s.rt = 0.0          # picks its next target straight away
			if vis and g.vworld != null and g.vworld.has_method("faction_beam"):
				s.fx_to = t.p
				s.fx_t = float(g.time)
			elif vis:
				var fc: Color = g.factions.def(str(s.fac)).get("glow", Color("#ffb347")) if str(s.fac) != "you" else Color("#ffb347")
				g.add_beam(s.p, t.p, fc, clampf(sqrt(dps(s)) * 0.35, 1.0, 5.0), "unit")
		# frigates shield and patch up nearby friends
		# (a few times a second: 3 hull a second each, however often it runs)
		if str(s.cls) == "frigate":
			s.aid = float(s.get("aid", 0.0)) + dt
			if float(s.aid) >= 0.15 + 0.1 * fposmod(int(s.id) * 0.618, 1.0):
				for o in ships:
					if o.p.distance_squared_to(s.p) < 250.0 * 250.0 and str(o.fac) == str(s.fac) and int(o.id) != int(s.id):
						o.hp = minf(hp_cap(o), float(o.hp) + 3.0 * float(s.aid) * (0.3 if s.has("row") else 1.0))
				s.aid = 0.0
		# carriers keep a wing of fighters in the air
		if str(s.cls) == "carrier" and float(s.cool) <= 0.0 and not enemies_near(w, s, 900.0):
			s.cool = 0.5       # nobody near: look again shortly
		elif str(s.cls) == "carrier" and float(s.cool) <= 0.0:
			s.cool = 20.0
			var wing := 0
			for o in ships:
				if str(o.get("from", -1)) == str(s.id):
					wing += 1
			if wing < 4:
				var f := spawn(wi, str(s.fac), "fighter", s.p)
				f.from = int(s.id)
				f.fleet = int(s.fleet)
	for t in dead:
		if ships.has(t):
			destroy(wi, t)
	if g.get("battle") != null and not g.battle.gone.is_empty():
		g.battle.sweep(w)
	step_wrecks(wi, dt)

## Warship `id` in world w, or {}. Called several times per ship per frame,
## so it goes through `slots` (id -> place in w.warships) instead of scanning.
## A slot is only a hint: every hit is checked against the list, and a stale or
## missing one rebuilds the hints, so code may add and erase warships freely.
func find(w: Dictionary, id: int) -> Dictionary:
	if id < 0:
		return {}
	var ws: Array = w.get("warships", [])
	var i := int(slots.get(id, -1))
	if i >= 0 and i < ws.size() and int(ws[i].id) == id:
		return ws[i]
	if slots.size() > 2048:
		slots.clear()          # ids of ships long gone
	i = -1
	for k in range(ws.size() - 1, -1, -1):
		var kid := int(ws[k].id)
		slots[kid] = k
		if kid == id:
			i = k
	return ws[i] if i >= 0 else {}

func enemies_near(w: Dictionary, s: Dictionary, r: float) -> bool:
	for o in w.warships:
		if o.p.distance_squared_to(s.p) < r * r and _foes(s, o):
			return true
	return false

## Nearest hostile warship within `r` of `centre` (r < 0: anywhere).
func nearest_enemy(w: Dictionary, s: Dictionary, centre: Vector2, r: float, prefer_raiders := false) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	var row: Dictionary = COUNTER[str(s.cls)]
	var r2 := r * r if r >= 0.0 else INF
	# the most the weights below can shorten a distance: anything further than
	# that can't win, so most ships are ruled out before the side check
	var edge: float = row.values().max() * (4.0 if prefer_raiders else 1.0)
	for o in w.warships:
		var d: float = o.p.distance_squared_to(centre)
		if d > r2 or d >= bd * edge:
			continue
		if o.get("disabled", false) or not _foes(s, o):
			continue
		if prefer_raiders and o.get("raid", false):
			d *= 0.25
		# counters: prefer what this class is good against
		d /= float(row[SIZE[str(o.cls)]])
		if d < bd:
			bd = d
			best = o
	return best

func fly(s: Dictionary, to: Vector2, dt: float, boost := 1.0) -> bool:
	var spd := float(cls(str(s.cls)).spd) * boost * lerpf(0.35, 1.0, esub(s, "engines"))
	if spd <= 0.0:
		return false
	var d: Vector2 = to - s.p
	if d.length() < 8.0:
		return true
	s.a = d.angle()
	s.p = s.p + d.normalized() * minf(d.length(), spd * dt)
	return false

func player_ship(wi: int, w: Dictionary, s: Dictionary, fl: Dictionary, dt: float):
	var c := cls(str(s.cls))
	var static_ship: bool = c.get("static", false)
	var frac := float(s.hp) / max_hp("you", str(s.cls))
	# retreat when badly damaged, repair at the station
	if not static_ship and (s.state == "retreat" or frac < float(fl.get("retreat", RETREAT))):
		s.state = "retreat"
		s.tid = -1
		if fly(s, Vector2(0, 120), dt) or s.p.length() < REPAIR_RADIUS:
			repair(s, dt)
			if float(s.hp) >= max_hp("you", str(s.cls)) * 0.98:
				s.state = "idle"
		return
	if s.p.length() < REPAIR_RADIUS and not enemies_near(w, s, 600.0):
		repair(s, dt)
	var escort := war_order(wi) == "escort" and wi == int(g.S.current)
	var t: Dictionary = find(w, int(s.tid))
	if needs_target(s, t, dt):
		if static_ship:
			t = nearest_enemy(w, s, s.p, reach(s))
		elif escort:
			t = nearest_enemy(w, s, g.S.player, ESCORT_RANGE)
		else:
			t = nearest_enemy(w, s, s.p, -1.0, true)
		s.tid = int(t.get("id", -1))
	if static_ship:
		return
	if not t.is_empty():
		s.state = "engage"
		if s.p.distance_to(t.p) > reach(s) * 0.8:
			fly(s, t.p, dt, 1.3 if t.get("raid", false) else 1.0)
		return
	s.state = "idle"
	if escort:
		fly(s, patrol_spot(s, g.S.player), dt, 1.4)
	else:
		fly(s, patrol_spot(s, Vector2(0, 160)), dt)

## Look for a target now? At once when the current one is gone, otherwise every
## RETARGET seconds, also for a ship with nobody in sight. The first wait
## differs by ship, so a fleet that arrives together doesn't search in step.
const RETARGET := 0.6
func needs_target(s: Dictionary, t: Dictionary, dt: float) -> bool:
	var first := not s.has("rt")
	s.rt = float(s.get("rt", 0.0)) - dt
	if float(s.rt) > 0.0 and not (t.is_empty() and int(s.tid) >= 0):
		return false
	s.rt = RETARGET * (0.4 + 0.6 * fposmod(int(s.id) * 0.618, 1.0)) if first else RETARGET
	return true

func patrol_spot(s: Dictionary, centre: Vector2) -> Vector2:
	var a := float(int(s.id) % 12) * TAU / 12.0
	return centre + Vector2.from_angle(a) * (60.0 + float(int(s.id) % 5) * 22.0)

func repair(s: Dictionary, dt: float):
	var mh := max_hp("you", str(s.cls))
	if float(s.hp) >= mh:
		return
	var rate := mh * 0.05 * (2.0 if has_tech("rust_scrap") else 1.0)
	var add := minf(mh - float(s.hp), rate * dt)
	var cost := 0.0 if has_tech("rust_scrap") else add * float(cls(str(s.cls)).cost) / mh * 0.15
	if float(g.S.credits) < cost:
		return
	g.S.credits = float(g.S.credits) - cost
	s.hp = float(s.hp) + add

# -------------------------------------------------------------------- AI

func ai_ship(wi: int, w: Dictionary, s: Dictionary, dt: float):
	if s.get("parley", false):
		g.travel_events.amb.escort(s, dt)      # pirates still talking, or on their way out
		return
	# raiders sent after a convoy go for it first
	if s.has("prey"):
		var pr: Dictionary = find(w, int(s.prey))
		if not pr.is_empty():
			s.tid = int(pr.id)
			if s.p.distance_to(pr.p) > reach(s) * 0.8:
				fly(s, pr.p, dt)
			return
		s.erase("prey")
	if s.has("row"):
		if g.battle.ai(wi, w, s, dt):
			return           # holding its place in a fleet battle
	else:
		var t: Dictionary = find(w, int(s.tid))
		if needs_target(s, t, dt):
			t = nearest_enemy(w, s, s.p, 1400.0)
			s.tid = int(t.get("id", -1))
		if not t.is_empty():
			if s.p.distance_to(t.p) > reach(s) * 0.8:
				fly(s, t.p, dt)
			return
	# your own ship is fair game when it comes close (site defenders and
	# ambushers see further and come looking)
	var sight := 750.0 if s.get("aggro", false) else 500.0
	if g.get("pilot") != null:
		sight *= g.pilot.signature()   # low-signature hulls are seen later
		sight *= g.bonds.deeds.sight_k(str(s.fac))      # and somebody among them may be on your side
	if g.get("rfx") != null:
		sight *= g.rfx.detect_mult()   # sensor fog hides you, chokepoints expose you
	# stage 3 (tactics.gd): a ship that gave up runs and spools a jump
	var tc = g.get("tactics")
	if tc != null and wi == int(g.S.current) and tc.step_flee(wi, w, s, dt):
		return
	if wi == int(g.S.current) and g.get("abilities") != null and g.abilities.cloaked():
		sight = 0.0      # cloaked: nobody can see you
	if wi == int(g.S.current) and not flag_down() and foe_of_player(s) and s.p.distance_to(g.S.player) < sight:
		s.state = "engage"
		var df = g.get("dogfight")
		if df != null and wi == int(g.S.current):
			# v0.71: fighters fly attack runs and must face you to fire;
			# turreted ships hold range and fire from any angle (dogfight.gd)
			if df.fixed(s):
				df.attack_run(wi, s, dt)
			elif s.p.distance_to(g.S.player) > reach(s) * 0.8:
				fly(s, g.S.player, dt)
			else:
				df.turret_fire(s, dt)
			return
		if s.p.distance_to(g.S.player) > reach(s) * 0.8:
			fly(s, g.S.player, dt)
		else:
			hit_player(dps(s) * float(COUNTER[str(s.cls)][flag_size()]) * dt, str(s.fac), s.p)
			if wi == int(g.S.current):
				g.add_beam(s.p, g.S.player, g.factions.def(str(s.fac)).get("glow", Color.RED), 2.0, "unit")
		return
	if s.get("raid", false):
		raid_civilians(wi, w, s, dt)
	else:
		fly(s, patrol_spot(s, s.get("home", s.p)), dt)

## Raiders go for vehicles outside the station's safe zone, steal their
## cargo and knock them out for a while; then they leave with the haul.
func raid_civilians(wi: int, w: Dictionary, s: Dictionary, dt: float):
	s.life = float(s.get("life", 0.0)) + dt
	var home: Vector2 = s.get("home", s.p)
	if float(s.life) > 150.0 or float(s.get("loot", 0.0)) >= 60.0 * float(cls(str(s.cls)).cp):
		if fly(s, home, dt):
			g.factions.econ(str(s.fac)).credits = float(g.factions.econ(str(s.fac)).credits) + float(s.get("loot_v", 0.0))
			w.warships.erase(s)
		return
	var best: Dictionary = {}
	var bd := INF
	for u in w.units:
		if float(u.get("transit", 0.0)) > 0.0 or u.p.length() < STATION_SAFE or u.get("disabled", 0.0) > 0.0:
			continue
		if g.claims.sectors(wi)[g.claims.sector_at(wi, u.p)].get("home", false) and u.p.length() < STATION_SAFE * 2.0:
			continue
		var d: float = u.p.distance_squared_to(s.p)
		if d < bd:
			bd = d
			best = u
	if best.is_empty():
		fly(s, patrol_spot(s, home), dt)
		return
	if s.p.distance_to(best.p) > 60.0:
		fly(s, best.p, dt)
		return
	var taken := 0
	var value := 0.0
	for i in range(best.cargo.size()):
		var n := int(best.cargo[i])
		if n > 0:
			taken += n
			value += n * float(g.db.res(i).value)
			best.cargo[i] = 0
	best.disabled = 40.0
	s.loot = float(s.get("loot", 0.0)) + taken
	s.loot_v = float(s.get("loot_v", 0.0)) + value
	g.S.stats["raided"] = int(g.S.stats.get("raided", 0)) + taken
	if wi == int(g.S.current) and taken > 0:
		g.notify("%s raiders stole %d ore from a %s" % [g.factions.def(str(s.fac)).short, taken, g.db.unit(int(best.kind)).name], g.factions.color(str(s.fac)))

## A raid's value in credits: grows with escalation, topped up from the
## faction's local treasury, and capped.
func raid_size(fac: String) -> float:
	var esc := escalation()
	return minf(2500.0 * pow(1.0 + esc, 1.6), 3000.0 * pow(1.0 + esc, 1.3) + budget(fac, 0.5))

## How much a faction can spend on an attack.
func budget(fac: String, share: float) -> float:
	return float(g.factions.econ(fac).credits) * share

## Send ships worth up to `credits` from `at`, paid from the treasury.
func launch(wi: int, fac: String, credits: float, at: Vector2, raid: bool) -> int:
	var e: Dictionary = g.factions.econ(fac)
	var mix: Array = FAC_MIX.get(fac, FAC_MIX.rust)
	var n := 0
	var spent := 0.0
	var i := 0
	while i < 24:
		var k: String = mix[i % mix.size()]
		i += 1
		var c := float(cls(k).cost)
		if spent + c > credits or c > float(e.credits):
			if c > credits:
				continue
			break
		spent += c
		e.credits = float(e.credits) - c
		var s := spawn(wi, fac, k, at + Vector2.from_angle(i * 1.7) * 40.0)
		s.raid = raid
		s.home = at
		n += 1
	return n

## Hostile factions plan raids on planets where they have a base, or
## (when the player has grown large) from deep space. Escalation follows
## the player's territory and progress; early planets stay quiet.
func threat(wi: int) -> Array:
	var out: Array = []
	var secs: Array = g.claims.sectors(wi)
	var present := {}
	for s in secs:
		if g.factions.is_ai(str(s.owner)):
			present[str(s.owner)] = true
	for d in g.factions.DEFS:
		var k: String = d.key
		var angry: bool = k == "vharr" or g.factions.standing(k) <= -50.0
		if angry and raids_allowed(k, wi) and (present.has(k) or (k == "vharr" and escalation() >= 3.0)):
			out.append(k)
	return out

func escalation() -> float:
	var owned := 0
	var visited := 0
	for wi in range(g.S.worlds.size()):
		if not g.S.worlds[wi].get("stub", false):
			owned += g.claims.owned_count(wi) - 3
			visited += 1
	# v0.77: each station you own counts like three claimed sectors used to.
	# Planets you have actually worked, not how far you could fly: the whole
	# home cluster is open from the start
	owned += g.colonies.count(1) * 3 if g.get("colonies") != null else 0
	return float(owned) / 4.0 + float(maxi(0, visited - 1)) / 5.0

func step_raids(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var foes := threat(wi)
	if foes.is_empty():
		w.erase("raid")
		return
	if not w.has("raid"):
		w.raid = {"t": 600.0 / (1.0 + escalation() * 0.15), "warned": false}
	var r: Dictionary = w.raid
	r.t = float(r.t) - dt
	if not r.warned and float(r.t) <= WARNING:
		r.warned = true
		r.fac = foes[randi() % foes.size()]
		# raids are funded from the faction's home space: its treasury here
		# tops them up, but a raid never needs local income to launch
		r.size = raid_size(str(r.fac))
		r.at = raid_origin(wi, str(r.fac))
		if true:
			alert("%s raid inbound at %s in %ds" % [g.factions.def(str(r.fac)).name, g.db.planets[wi].name, int(r.t)], g.factions.color(str(r.fac)))
	if float(r.t) <= 0.0:
		var n := 0
		if r.has("fac") and raids_allowed(str(r.fac), wi):
			var fe: Dictionary = g.factions.econ(str(r.fac))
			fe.credits = maxf(float(fe.credits), float(r.size))  # home space pays the rest
			n = launch(wi, str(r.fac), float(r.size), r.at, true)
			if n > 0:
				allies_defend(wi)
		g.S.stats["raids"] = int(g.S.stats.get("raids", 0)) + (1 if n > 0 else 0)
		w.raid = {"t": randf_range(600.0, 1000.0) / (1.0 + escalation() * 0.15), "warned": false}

## Allies (stage 4 alliance treaties) send a small defence wing.
func allies_defend(wi: int):
	var d = g.get("diplomacy")
	if d == null:
		return
	var base: Vector2 = g.rocks.ring(wi).c + Vector2.from_angle(g.rocks.base_angle()) * 300.0
	for fac in d.allies_defend(wi):
		var mix: Array = FAC_MIX.get(str(fac), FAC_MIX.rust)
		for i in range(3):
			var s := spawn(wi, str(fac), mix[i % mix.size()], base + Vector2.from_angle(i * 2.1) * 40.0)
			s.ally = true
		alert("The %s send ships to help defend %s" % [g.factions.def(str(fac)).name, g.db.planets[wi].name], g.factions.color(str(fac)), false)

func raid_origin(wi: int, fac: String) -> Vector2:
	var secs: Array = g.claims.sectors(wi)
	for k in range(secs.size()):
		if str(secs[k].owner) == fac:
			return g.claims.centre(wi, k)
	return g.claims.centre(wi, 6, float(g.rocks.ring(wi).w))

## Urgent alerts stand apart from routine notices. `big` is a shorter line for
## the banner when the notice itself is long.
func alert(text: String, col: Color, urgent := true, big := ""):
	g.notify(("⚠ " if urgent else "") + text, col)
	if urgent:
		g.progress.show_banner((big if big != "" else text).to_upper(), "Military alert", col, 4)
		g.S.stats["alerts"] = int(g.S.stats.get("alerts", 0)) + 1

# ---------------------------------------------------------------- salvage

func step_wrecks(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var wrecks: Array = w.get("wrecks", [])
	if wrecks.is_empty():
		return
	var calm := not enemies_present(wi)
	for x in wrecks.duplicate():
		x.t = float(x.t) + dt
		if str(x.fac) == "you":
			# holding the field recovers half the cost of your losses
			if calm and float(x.t) > 20.0:
				var back := float(cls(str(x.cls)).cost) * 0.5
				g.earn(back)
				wrecks.erase(x)
				if wi == int(g.S.current):
					g.notify("Recovered ₢%s from a lost %s" % [g.fmt(back), cls(str(x.cls)).name], Color("#8fe07a"))
		elif wi == int(g.S.current) and g.S.player.distance_to(x.p) < 70.0:
			if g.get("salvage") == null or g.salvage.can_salvage():
				salvage(wi, x)
			else:
				g.salvage.warn_no_gear()
		elif float(x.t) > 900.0:
			wrecks.erase(x)

func salvage(wi: int, x: Dictionary):
	var w: Dictionary = g.S.worlds[wi]
	w.wrecks.erase(x)
	var c := cls(str(x.cls))
	var mult := 1.5 if has_tech("rust_salvage") else 1.0
	if g.get("salvage") != null:
		mult *= g.salvage.rating()   # the Scrapjaw strips far more than other hulls
	g.earn(float(c.cost) * 0.2 * mult)
	for i in c.mats:
		var n := int(round(int(c.mats[i]) * 0.3 * mult))
		g.S.stock[int(i)] = int(g.S.stock[int(i)]) + n
	g.S.stats["salvaged"] = int(g.S.stats.get("salvaged", 0)) + 1
	if g.get("salvage") != null:
		g.salvage.on_wreck(x)
	var fac := str(x.fac)
	var n2 := navy()
	var gain := 2 if SIZE[str(x.cls)] in ["heavy", "capital"] else 1
	if _ftech() != null:
		_ftech().add_salvage(fac, gain)
		g.notify("Salvaged a %s %s: parts and %s goods recovered" % [str(x.get("whose", g.factions.def(fac).short)), c.name, g.factions.def(fac).short], g.factions.color(fac))
		return
	n2.frag[fac] = int(n2.frag.get(fac, 0)) + gain
	g.notify("Salvaged a %s %s: parts recovered, +%d %s tech fragment%s" % [str(x.get("whose", g.factions.def(fac).short)), c.name, gain, g.factions.def(fac).short, "" if gain == 1 else "s"], g.factions.color(fac))
	check_fragments(fac)

## Four fragments of a faction unlock its next technology.
func check_fragments(fac: String):
	var n2 := navy()
	while int(n2.frag.get(fac, 0)) >= FRAGMENTS:
		var next := ""
		for k in TECH:
			if TECH[k].fac == fac and not has_tech(k):
				next = k
				break
		if next == "":
			break
		n2.frag[fac] = int(n2.frag[fac]) - FRAGMENTS
		n2.tech[next] = true
		alert("Reverse-engineered %s: %s" % [TECH[next].name, TECH[next].desc], g.factions.color(fac), false)

# ---------------------------------------------------------------- offline

## Offline time never destroys ships or territory. Each planet under threat
## compares its defence to the raid threat; the shortfall costs ore,
## capped at a tenth of what was earned offline.
func offline(t: float, earned: float) -> Dictionary:
	var rep := {"raids": 0, "repelled": 0, "lost": 0.0}
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		var w: Dictionary = g.S.worlds[wi]
		if w.get("stub", false) or threat(wi).is_empty():
			continue
		var raids := int(t / 480.0)
		var defence := 0.0
		for s in w.get("warships", []):
			if str(s.fac) == "you":
				defence += float(cls(str(s.cls)).cost)
		var att := 2500.0 * pow(1.0 + escalation(), 1.6)
		for i in range(raids):
			rep.raids = int(rep.raids) + 1
			if defence >= att:
				rep.repelled = int(rep.repelled) + 1
			else:
				rep.lost = float(rep.lost) + att * 0.05 * (1.0 - defence / att)
	rep.lost = minf(float(rep.lost), maxf(0.0, earned) * 0.1)
	g.S.credits = float(g.S.credits) - float(rep.lost)
	return rep

# ---------------------------------------------------------- your flagship

## Your own ship is a remotely piloted drone too: it can be shot down in
## live play. You relaunch at the station after a short reconnect and pay
## a replacement fee: a quarter of the hull price, capped at a fifth of
## your credits so a loss never spirals. Offline time never touches it.
const RELAUNCH := 8.0
const GUN_REACH := 380.0      # your guns pick a target this close (dogfight.BOLT_RANGE)

func flag_size() -> String:
	return {"S": "small", "M": "light", "L": "medium", "XL": "heavy", "X": "capital"}.get(str(g.db.hull(int(g.S.hull_id)).get("cls", "S")), "light")

func flag_max(hull := -1) -> float:
	var i := hull if hull >= 0 else int(g.S.hull_id)
	return 240.0 * float(g.db.hull(i).hp) * g.ship.Refit.mult(g.S, i, "hull")

func flag_hp() -> float:
	return float(g.S.get("flag_hp", flag_max()))

func flag_down() -> bool:
	return float(g.S.get("relaunch", 0.0)) > 0.0

func replacement_fee() -> float:
	var price := float(g.db.hull(int(g.S.hull_id)).price)
	return minf(maxf(100.0, price * 0.25), maxf(0.0, float(g.S.credits)) * 0.2)

## pierce: share of the hit that goes past the shield into the hull
## (ballistic rounds, ship_guns.gd).
func hit_player(amt: float, from: String, at := Vector2.INF, pierce := 0.0):
	if g.get("battle") != null:
		amt *= g.battle.hit_k()
	if g.get("pilot") != null:
		var sh0: float = g.pilot.shield("f") + g.pilot.shield("r")
		var hp0 := flag_hp()
		g.pilot.take_hit(amt, at, from, false, pierce)
		if g.get("cfx") != null and not flag_down():
			g.cfx.took(at, maxf(0.0, sh0 - g.pilot.shield("f") - g.pilot.shield("r")), maxf(0.0, hp0 - flag_hp()))
		return
	if flag_down():
		return
	g.S.flag_calm = 0.0
	g.S.flag_hp = flag_hp() - amt
	if float(g.S.flag_hp) > 0.0:
		return
	var fee := replacement_fee()
	g.S.credits = float(g.S.credits) - fee
	if not g.blasts.kill_player():
		g.fx_explosion(g.S.player, 40.0, -1)
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	if g.get("jobs") != null:
		g.jobs.on_drone_lost()
	g.S.relaunch = RELAUNCH
	g.S.flag_hp = flag_max()
	g.S.stats["drones_lost"] = int(g.S.stats.get("drones_lost", 0)) + 1
	alert("Drone link lost to the %s: relaunching a replacement (₢%s)" % [g.factions.def(from).short, g.fmt(fee)], Color("#ff6b4a"))

## Damage per second of your crewed turrets against a class: each turret's
## gun times its crew's aim (idle turrets add nothing).
func turret_dps(cls: String) -> float:
	var t := 0.0
	for c in g.pilot.turret_crew():
		t += g.ship.gun_dps([c.size], cls) * float(c.aim)
	return t

## Per frame on the current planet: relaunch timer, hull recovery, and your
## weapon turning on enemy warships while you hold fire.
func step_player(wi: int, dt: float, trigger: bool):
	if flag_down():
		if g.get("battle") != null and g.battle.pod_on():
			g.battle.step_pod(dt)      # shot down in a fleet battle
			return
		if g.epod.on():
			g.epod.step(dt, g.input_dir)      # the way out of a lost ship
			return
		g.S.relaunch = float(g.S.relaunch) - dt
		g.S.player = Vector2(0, 60)
		g.S.velocity = Vector2.ZERO
		if not flag_down():
			g.notify("Insurance claim approved: your replacement ship is ready", Color("#8fe07a"))
		return
	g.S.flag_calm = float(g.S.get("flag_calm", 99.0)) + dt
	# the hull patches itself up in flight, but not its structural damage
	var cap: float = g.damage.hull_cap() if g.get("damage") != null else flag_max()
	if float(g.S.flag_calm) > 5.0 and flag_hp() < cap and g.damage.spread.crit() <= 0.0:
		g.S.flag_hp = minf(cap, flag_hp() + flag_max() * 0.05 * dt)
	var w: Dictionary = g.S.worlds[wi]
	# crewed turrets (companion bots, rented robot pilots) fire on their own
	if g.get("pilot") != null and g.pilot.crewed():
		var foe: Dictionary = {}
		var fd := 320.0 * 320.0
		for s in w.get("warships", []):
			if foe_of_player(s) and g.pilot.targetable(s):
				var d2: float = s.p.distance_squared_to(g.S.player)
				if d2 < fd:
					fd = d2
					foe = s
		if not foe.is_empty():
			player_damage(wi, foe, turret_dps(str(foe.cls)) * dt)
			if int(g.time * 6.0) % 2 == 0:
				g.add_beam(g.vworld.fit.turret_muzzle(foe.p) if g.vworld != null else g.S.player, foe.p, Color("#8fd8ff"), 1.5, "unit")
	# the ship your guns are on: the locked one while it is in range,
	# otherwise the nearest (the lead marker sits on it)
	var best: Dictionary = {}
	var bd := GUN_REACH * GUN_REACH
	var lk: Dictionary = find(w, int(g.pilot.lock_id))
	if not lk.is_empty() and g.pilot.targetable(lk) and lk.p.distance_squared_to(g.S.player) < bd:
		best = lk
	else:
		for s in w.get("warships", []):
			if g.pilot.targetable(s):
				var d: float = s.p.distance_squared_to(g.S.player)
				if d < bd:
					bd = d
					best = s
	if best.is_empty():
		best = g.life.aim()        # no ship in reach: an animal (space_life.gd)
	var df = g.get("dogfight")
	if df != null:
		df.target_id = int(best.get("id", -1))
		df.trigger_held = trigger
	if trigger:
		_fire_guns(wi, best, dt)
	elif g.get("sguns") != null:
		g.sguns.idle(dt)
	if df != null:
		df.step(wi, dt)

## Your fixed guns on the trigger: real shots along the nose (dogfight.gd).
func _fire_guns(wi: int, best: Dictionary, dt: float):
	if g.get("damage") != null and g.damage.guns_offline():
		return
	if g.get("abilities") != null and g.abilities.guns_jammed():
		return               # your own EMP jolted them
	if best.is_empty() and not g.pilot.engaged() and not g.deep.inside() and not g.tjobs.guns_free() and not g.drifter.takes() and not g.gentle.hunting():
		return
	var cls_k := str(best.get("cls", "fighter"))
	var dmg: float = g.ship.gun_dps(g.ship.guns(), cls_k)
	if dmg <= 0.0:
		dmg = float(g.ship.st.get("dmg", 10.0)) * 0.3   # mining beam only
	if g.get("pilot") != null:
		dmg *= g.pilot.weapon_mult()
	if g.get("crafting") != null and not best.is_empty():
		dmg = g.crafting.round_damage(wi, best, dmg, dt)
	if g.deep.battery(dmg, dt):
		return               # a broadside (galaxy/deep/old_ram.gd)
	var df = g.get("dogfight")
	if df != null and g.get("sguns") != null:
		g.sguns.fire(best, dmg, dt)       # stage 2: each hardpoint fires its own gun type
	elif df != null:
		df.fire_guns(best, dmg, dt)
	elif not best.is_empty():
		player_damage(wi, best, dmg * dt)
		g.add_beam(g.vworld.fit.gun_muzzle(best.p) if g.vworld != null else g.S.player, best.p, Color("#ffb347"), 2.5, "unit")
