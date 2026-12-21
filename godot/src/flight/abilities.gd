extends RefCounted
## Ship special abilities (v0.192, stage 1 of the abilities plan:
## https://claude.ai/artifact/QLfvvEV1CGZL71d8CoRX2X). Every hull has its own
## abilities built in (HULL, by hull key): keys 1, 2 and 3 in flight
## (actions ability_1..3; D-pad left, up and right on a pad). Each runs on a
## cooldown and costs a share of the capacitor (DEFS cd, cost). Stage 1
## builds six: Arc Wave, EMP Burst, Swarm Rockets, Lance Shot, Shield
## Overcharge and Vector Dash. The others are listed for the later stages
## (built: false); their slots stay empty until then.
##
##  * Feel: a wind-up (the hull glows, sparks are drawn in, a rising tone),
##    then a flash, a shockwave ring, camera shake, hit-stop on big hits
##    (mining_fx.gd hitstop) and a moment of slow motion on the biggest
##    (time_scale(), used by game.gd _process).
##  * Stuns (EMP, the arc's shock): the ship drifts off its heading, can't
##    steer, fire or launch missiles (combat.gd step_world calls held(),
##    pilot.gd enemy_missiles asks stunned()), and its sprite rocks and spins
##    under a ring of sparks (wobble(), used by combat_view.gd); it snaps back
##    upright with a jolt. EMP'd shields can't recharge (emp_locked()).
##  * Rewards: damage numbers that pop on ability hits, DOUBLE / TRIPLE /
##    WIPEOUT callouts when abilities kill several ships in quick
##    succession, a chime and a pulse on the HUD when one is ready again.
##  * Charge (S.abilities.charge): every kill of yours adds to it. Kept for
##    capital-ship ultimates in faction wars (a later stage, not built).
##
## Only the charge is saved; cooldowns, effects and stuns are runtime.

var g
var store_key := "abilities"
var rng := RandomNumberGenerator.new()

## kind: attack, defence, move, utility. cd: seconds. cost: share of the
## capacitor. wind: wind-up seconds before it fires. built: in the game yet.
const DEFS := {
	"arc_wave": {"name": "Arc Wave", "short": "ARC", "kind": "attack", "cd": 18.0, "cost": 0.35, "wind": 0.3, "col": Color("#8fd8ff"), "built": true,
		"desc": "A ring of lightning hits every hostile within 180 m (double against shields) and jumps to 3 more."},
	"emp_burst": {"name": "EMP Burst", "short": "EMP", "kind": "attack", "cd": 30.0, "cost": 0.4, "wind": 0.35, "col": Color("#b78cff"), "built": true,
		"desc": "Knocks out shields and stuns ships within 220 m, fizzles missiles. Your own shields halve and guns jam briefly."},
	"lance_shot": {"name": "Lance Shot", "short": "LNC", "kind": "attack", "cd": 20.0, "cost": 0.3, "wind": 1.1, "col": Color("#ffffff"), "built": true,
		"desc": "Charge, then one piercing beam through every ship in a line."},
	"swarm_rockets": {"name": "Swarm Rockets", "short": "RKT", "kind": "attack", "cd": 14.0, "cost": 0.2, "wind": 0.0, "col": Color("#ffb347"), "built": true,
		"desc": "Eight micro-rockets in a spread cone that home in on what's ahead."},
	"plasma_torpedo": {"name": "Plasma Torpedo", "short": "TRP", "kind": "attack", "cd": 30.0, "cost": 0.35, "col": Color("#9dffb0"), "built": false},
	"gravity_well": {"name": "Gravity Well", "short": "GRV", "kind": "attack", "cd": 35.0, "cost": 0.4, "col": Color("#a050ff"), "built": false},
	"thermal_lance": {"name": "Thermal Lance", "short": "THM", "kind": "attack", "cd": 22.0, "cost": 0.3, "col": Color("#ff7a2a"), "built": false},
	"ion_net": {"name": "Ion Net", "short": "ION", "kind": "attack", "cd": 18.0, "cost": 0.2, "col": Color("#5fb8ff"), "built": false},
	"shield_ram": {"name": "Shield Ram", "short": "RAM", "kind": "attack", "cd": 16.0, "cost": 0.25, "col": Color("#ffd24a"), "built": false},
	"hunter_drones": {"name": "Hunter Drones", "short": "HNT", "kind": "attack", "cd": 25.0, "cost": 0.25, "col": Color("#ff4a4a"), "built": false},
	"nova_burst": {"name": "Nova Burst", "short": "NOV", "kind": "attack", "cd": 60.0, "cost": 0.6, "col": Color("#fff2c0"), "built": false},
	"broadside": {"name": "Broadside", "short": "BRD", "kind": "attack", "cd": 25.0, "cost": 0.35, "col": Color("#ffd27a"), "built": false},
	"overdrive": {"name": "Overdrive", "short": "OVR", "kind": "attack", "cd": 20.0, "cost": 0.15, "col": Color("#ff5a3a"), "built": false},
	"mine_trail": {"name": "Mine Trail", "short": "MIN", "kind": "attack", "cd": 20.0, "cost": 0.2, "col": Color("#ff6a5a"), "built": false},
	"seismic_pulse": {"name": "Seismic Pulse", "short": "SEI", "kind": "attack", "cd": 14.0, "cost": 0.25, "col": Color("#e0b070"), "built": false},
	"shield_overcharge": {"name": "Shield Overcharge", "short": "SHD", "kind": "defence", "cd": 25.0, "cost": 0.3, "wind": 0.0, "col": Color("#ffd24a"), "built": true,
		"desc": "Both shield faces refill and hold double strength for 5 s."},
	"repair_drones": {"name": "Repair Drones", "short": "REP", "kind": "defence", "cd": 45.0, "cost": 0.3, "col": Color("#7fe6a0"), "built": false},
	"flak_screen": {"name": "Flak Screen", "short": "FLK", "kind": "defence", "cd": 30.0, "cost": 0.3, "col": Color("#ffe08a"), "built": false},
	"vector_dash": {"name": "Vector Dash", "short": "DSH", "kind": "move", "cd": 6.0, "cost": 0.1, "wind": 0.0, "col": Color("#7fe6ff"), "built": true,
		"desc": "A burst the way you're steering; shots pass through you for a moment."},
	"cloak": {"name": "Cloak", "short": "CLK", "kind": "move", "cd": 35.0, "cost": 0.4, "col": Color("#9a6cff"), "built": false},
	"decoy_holo": {"name": "Decoy Holo", "short": "DCY", "kind": "utility", "cd": 22.0, "cost": 0.2, "col": Color("#7fd8ff"), "built": false},
	"grav_hook": {"name": "Grav Hook", "short": "HOK", "kind": "utility", "cd": 15.0, "cost": 0.2, "col": Color("#c08cff"), "built": false},
	"drone_wing": {"name": "Drone Wing", "short": "DRN", "kind": "utility", "cd": 40.0, "cost": 0.3, "col": Color("#7fe6ff"), "built": false},
	"target_painter": {"name": "Target Painter", "short": "PNT", "kind": "utility", "cd": 16.0, "cost": 0.15, "col": Color("#ff5a5a"), "built": false},
}

## Each hull's abilities in key order (1, 2, 3), from the approved plan.
const HULL := {
	"skiff": ["swarm_rockets"],
	"prospector": ["seismic_pulse", "swarm_rockets"],
	"mule": ["mine_trail", "shield_overcharge"],
	"cutter": ["seismic_pulse", "thermal_lance"],
	"sparrow": ["vector_dash", "ion_net"],
	"pilgrim": ["hunter_drones", "repair_drones"],
	"kestrel": ["overdrive", "swarm_rockets"],
	"hound": ["ion_net", "target_painter"],
	"talon": ["vector_dash", "lance_shot"],
	"swift": ["vector_dash", "arc_wave"],
	"vesper": ["cloak", "lance_shot"],
	"gemini": ["overdrive", "shield_ram"],
	"nomad": ["decoy_holo", "repair_drones"],
	"wraith": ["cloak", "seismic_pulse"],
	"packhorse": ["mine_trail", "flak_screen"],
	"lodestar": ["grav_hook", "gravity_well"],
	"seeker": ["target_painter", "emp_burst"],
	"eclipse": ["cloak", "decoy_holo"],
	"halberd": ["overdrive", "plasma_torpedo"],
	"scrapjaw": ["grav_hook", "shield_ram"],
	"ghostrunner": ["cloak", "mine_trail"],
	"lifeline": ["repair_drones", "shield_overcharge"],
	"lancer": ["arc_wave", "swarm_rockets"],
	"nightjar": ["cloak", "plasma_torpedo"],
	"dreadminer": ["seismic_pulse", "gravity_well", "drone_wing"],
	"forge": ["thermal_lance", "overdrive", "nova_burst"],
	"tender": ["drone_wing", "hunter_drones", "flak_screen"],
	"harrow": ["shield_ram", "swarm_rockets", "flak_screen"],
	"paragon": ["lance_shot", "emp_burst", "shield_overcharge"],
	"leviathan": ["mine_trail", "flak_screen", "shield_overcharge"],
	"bastion": ["broadside", "arc_wave", "seismic_pulse"],
	"monarch": ["drone_wing", "hunter_drones", "flak_screen"],
	"worldbreaker": ["broadside", "gravity_well", "emp_burst"],
}

const SLOTS := 3
const ARC_R := 180.0
const ARC_DMG := 5.0            # seconds of your guns, to each ship in the ring
const ARC_CHAIN := 3
const ARC_CHAIN_R := 160.0
const EMP_R := 220.0
const EMP_SHIELD_T := 4.0       # seconds EMP'd shields can't recharge
const EMP_STUN := 2.0
const EMP_JAM := 1.5            # your own guns, after the pulse
const ROCKETS := 8
const ROCKET_DMG := 1.0         # seconds of your guns, per rocket
const LANCE_LEN := 900.0
const LANCE_DMG := 8.0
const OVERCHARGE_T := 5.0
const DASH_T := 0.3             # shots pass through you this long
const DASH_KICK := 2.0          # share of top speed
const MULTI_GAP := 1.6          # seconds between kills that still chain a callout
const CHARGE_MAX := 100.0
const CALLOUTS := ["", "", "DOUBLE KILL", "TRIPLE KILL", "WIPEOUT"]
## Stuns are shorter on bigger ships.
const STUN_K := {"small": 1.0, "light": 0.9, "medium": 0.7, "heavy": 0.5, "capital": 0.35}

var cds := {}               # ability -> seconds left
var ready_pulse := {}       # ability -> 1..0 HUD pulse after it came ready
var charging := {}          # {k, t, max} while one winds up
var overcharge_t := 0.0
var phase_t := 0.0
var jam_t := 0.0
var slow_t := 0.0
var stun := {}              # warship id -> seconds left
var stun_max := {}
var emp := {}               # warship id -> seconds its shields stay down
var knock := {}             # warship id -> drift velocity while stunned
var rings: Array = []       # {p, r0, r1, t, max, col, w}
var arcs: Array = []        # {a, b, t, max, col, w, seed}
var beams: Array = []       # {a, b, t, max, col, w}
var bursts: Array = []      # {p, r, t, max, col}: a filled glow that swells and fades
var rockets: Array = []     # {p, v, t, wait}
var ghosts: Array = []      # {p, a, t}
var nums: Array = []        # {p, txt, t, col, s}
var kill_t: Array = []      # clock times of recent ability kills
var callout := {}           # {txt, t, col}
var clock := 0.0
var ghost_cd := 0.0
var font: Font
var stats := {"used": 0, "denied": 0, "hits": 0, "kills": 0, "callouts": 0}   # for the tests

func _init(game):
	g = game
	rng.seed = 5150
	font = ThemeDB.fallback_font

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

func store_default() -> Dictionary:
	return {"charge": 0.0}

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	charging = {}
	overcharge_t = 0.0
	phase_t = 0.0
	jam_t = 0.0
	slow_t = 0.0
	stun.clear(); stun_max.clear(); emp.clear(); knock.clear()
	rings.clear(); arcs.clear(); beams.clear(); bursts.clear(); rockets.clear(); ghosts.clear(); nums.clear(); kill_t.clear()
	callout = {}

func _on_destroyed(info: Dictionary):
	if str(info.get("by", "")) == "you":
		st().charge = minf(CHARGE_MAX, float(st().get("charge", 0.0)) + 1.0)

# ---------------------------------------------------------------- slots

func def(k: String) -> Dictionary:
	return DEFS.get(k, {})

## The ship's abilities in key order; "" where a slot's ability isn't built yet.
func slots(hull_id := -1) -> Array:
	var h: Dictionary = g.db.hull(int(g.S.hull_id) if hull_id < 0 else hull_id)
	var out: Array = []
	for k in HULL.get(str(h.get("key", "")), []):
		out.append(k if bool(def(k).get("built", false)) else "")
	return out

## Every ability a hull lists, built or not (shops and cards).
func listed(hull_id: int) -> Array:
	return HULL.get(str(g.db.hull(hull_id).get("key", "")), [])

func cost(k: String) -> float:
	return float(def(k).get("cost", 0.0)) * float(g.ship.st.get("capacitor", 100.0))

func cooldown(k: String) -> float:
	return float(cds.get(k, 0.0))

## Why ability k can't be used now ("" when it can).
func blocked(k: String) -> String:
	if k == "":
		return "Not fitted yet"
	if g.combat.flag_down() or g.pilot.claim_pending():
		return "No ship"
	if g.scenes != null and (g.scenes.in_mode() or g.scenes.busy() or g.scenes.jumping()):
		return "Not now"
	if g.get("lightspeed") != null and g.lightspeed.jumping():
		return "Not at lightspeed"
	if float(g.ship.get("cruise_k")) > 0.0:
		return "Not while cruising"
	if not charging.is_empty():
		return "Charging"
	if cooldown(k) > 0.0:
		return "%s ready in %ds" % [def(k).name, ceili(cooldown(k))]
	if float(g.S.energy) < cost(k):
		return "Low energy"
	return ""

## Key 1, 2 or 3 (slot 0..2).
func use(slot: int) -> bool:
	var ks := slots()
	if slot < 0 or slot >= ks.size():
		_deny("This ship has no ability %d" % (slot + 1))
		return false
	var k: String = ks[slot]
	if k == "":
		var nm: String = def(listed(int(g.S.hull_id))[slot]).get("name", "")
		_deny("%s arrives in a coming update" % nm)
		return false
	var why := blocked(k)
	if why != "":
		_deny(why)
		return false
	g.S.energy = float(g.S.energy) - cost(k)
	cds[k] = float(def(k).cd)
	stats.used = int(stats.used) + 1
	var wind := float(def(k).get("wind", 0.0))
	if wind > 0.0:
		charging = {"k": k, "t": wind, "max": wind}
		_sfx("ab_charge" if k != "lance_shot" else "ab_lance_charge", g.S.player, -6.0)
	else:
		fire(k)
	return true

func _deny(why: String):
	stats.denied = int(stats.denied) + 1
	g.float_text(g.S.player + Vector2(0, -40), why.to_upper(), Color("#ff8a6a"))
	_sfx("ab_deny", g.S.player, -10.0)

func fire(k: String):
	match k:
		"arc_wave":
			_arc_wave()
		"emp_burst":
			_emp()
		"swarm_rockets":
			_rockets()
		"lance_shot":
			_lance()
		"shield_overcharge":
			_overcharge()
		"vector_dash":
			_dash()

# ----------------------------------------------------------------- damage

func _wi() -> int:
	return int(g.S.current)

## Hostiles (or anyone, weapons free) within r of p.
func foes(r: float, p := Vector2.INF) -> Array:
	if p == Vector2.INF:
		p = g.S.player
	var out: Array = []
	for s in g.S.worlds[_wi()].get("warships", []):
		if g.pilot.targetable(s) and s.p.distance_to(p) < r + _r(s):
			out.append(s)
	return out

func _r(s: Dictionary) -> float:
	return float(g.dogfight.HIT_R.get(g.dogfight.size_of(s), 14.0))

## Your guns' damage a second against ship s (a floor for hulls with
## turrets only, so every ability lands with weight).
func power(s := {}) -> float:
	var c := str(s.get("cls", "fighter"))
	var d: float = g.ship.gun_dps(g.ship.guns(), c) + 0.6 * g.ship.gun_dps(g.ship.guns(true), c)
	return maxf(d, g.ship.GUN_DPS * 0.8) * g.pilot.weapon_mult()

## An ability hit on ship s; true if it died.
func _hit(s: Dictionary, dmg: float, at: Vector2, col: Color, kind := "laser", big := false) -> bool:
	var wi := _wi()
	var hp0 := float(s.get("hp", 0.0))
	var sh0 := float(s.get("sh", 0.0))
	g.dogfight.player_hit(wi, s, dmg, at, kind)
	stats.hits = int(stats.hits) + 1
	var dealt := maxf(0.0, hp0 - maxf(0.0, float(s.get("hp", 0.0)))) + maxf(0.0, sh0 - float(s.get("sh", 0.0)))
	var dead: bool = float(s.get("hp", 0.0)) <= 0.0 or not g.S.worlds[wi].get("warships", []).has(s)
	_num(s.p, dealt, col, big or dead)
	if dead:
		_on_kill(s)
	return dead

func _on_kill(_s: Dictionary):
	stats.kills = int(stats.kills) + 1
	var keep: Array = []
	for t in kill_t:
		if clock - float(t) < MULTI_GAP:
			keep.append(t)
	keep.append(clock)
	kill_t = keep
	var n := kill_t.size()
	if n >= 2:
		stats.callouts = int(stats.callouts) + 1
		callout = {"txt": CALLOUTS[mini(n, CALLOUTS.size() - 1)], "t": 1.4, "col": Color("#ffd24a") if n < 4 else Color("#ff5a3a")}
		_sfx("ab_multi", g.S.player, -4.0 + n)
		if n >= 3:
			slow_t = maxf(slow_t, 0.45)

func stun_ship(s: Dictionary, secs: float, push := 90.0):
	var id := int(s.id)
	var t := secs * float(STUN_K.get(g.dogfight.size_of(s), 0.7))
	stun[id] = maxf(float(stun.get(id, 0.0)), t)
	stun_max[id] = maxf(float(stun_max.get(id, 0.0)), t)
	var away: Vector2 = (s.p - g.S.player)
	knock[id] = (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * push * float(STUN_K.get(g.dogfight.size_of(s), 0.7))

func _num(p: Vector2, v: float, col: Color, big: bool):
	if v < 0.5 or nums.size() > 40:
		return
	nums.append({"p": p + Vector2(rng.randf_range(-10, 10), -18), "txt": str(int(round(v))), "t": 0.9, "col": col.lightened(0.3), "s": 1.6 if big else 1.0})

# ---------------------------------------------------------------- the six

func _arc_wave():
	var me: Vector2 = g.S.player
	var col: Color = def("arc_wave").col
	_ring(me, 14.0, ARC_R, 0.32, col, 9.0)
	_ring(me, 8.0, ARC_R * 1.2, 0.55, Color(1, 1, 1, 0.9), 3.0)
	_burst(me, ARC_R * 0.9, 0.35, col)
	_burst(me, 46.0, 0.2, Color.WHITE)
	# lightning lashes out to the edge of the ring all round
	for i in range(10):
		var a := TAU * i / 10.0 + rng.randf_range(-0.2, 0.2)
		_bolt(me, me + Vector2.from_angle(a) * ARC_R * rng.randf_range(0.8, 1.05), col, 0.3, 2.0)
	_boom("ab_arc", 0.22, col, 5.5)
	var hit: Array = []
	for s in foes(ARC_R):
		hit.append(s)
		var dmg := power(s) * ARC_DMG
		s.sh = maxf(0.0, float(s.get("sh", 0.0)) - dmg)     # double against shields
		_bolt(me, s.p, col, 0.45, 4.0)
		_burst(s.p, _r(s) * 2.2, 0.25, col)
		stun_ship(s, 0.6, 140.0)
		_sparks(s.p, col, 8)
		_hit(s, dmg, s.p, col)
	# then the lightning jumps on to a few just outside the ring
	var n := 0
	for s in foes(ARC_R + ARC_CHAIN_R):
		if n >= ARC_CHAIN or hit.has(s) or hit.is_empty():
			continue
		var src: Vector2 = hit[0].p
		for h in hit:
			if h.p.distance_squared_to(s.p) < src.distance_squared_to(s.p):
				src = h.p
		if src.distance_to(s.p) > ARC_CHAIN_R + _r(s):
			continue
		n += 1
		_bolt(src, s.p, col, 0.45, 3.0)
		_burst(s.p, _r(s) * 1.8, 0.25, col)
		stun_ship(s, 0.4, 80.0)
		_sparks(s.p, col, 5)
		_hit(s, power(s) * ARC_DMG * 0.5, s.p, col)
	if not hit.is_empty():
		_hitstop(0.06)

func _emp():
	var me: Vector2 = g.S.player
	var col: Color = def("emp_burst").col
	_ring(me, 20.0, EMP_R, 0.4, col, 14.0)
	_ring(me, 10.0, EMP_R * 1.15, 0.7, Color(col.lightened(0.5), 0.8), 3.0)
	_ring(me, EMP_R * 0.5, EMP_R * 1.35, 0.9, Color(col, 0.5), 2.0)
	_burst(me, EMP_R, 0.5, col)
	_burst(me, 60.0, 0.25, Color.WHITE)
	for i in range(14):
		var a := TAU * i / 14.0 + rng.randf_range(-0.15, 0.15)
		_bolt(me + Vector2.from_angle(a) * EMP_R * 0.3, me + Vector2.from_angle(a) * EMP_R * rng.randf_range(0.85, 1.1), col, 0.4, 1.6)
	_boom("ab_emp", 0.32, col, 6.5)
	var n := 0
	for s in foes(EMP_R):
		n += 1
		var had := float(s.get("sh", 0.0))
		s.sh = 0.0
		emp[int(s.id)] = EMP_SHIELD_T
		stun_ship(s, EMP_STUN, 110.0)
		# the shield shatters like glass
		var r := _r(s) * 1.5
		for i in range(10 if had > 0.0 else 4):
			var a := rng.randf() * TAU
			g.part(s.p + Vector2.from_angle(a) * r, Vector2.from_angle(a) * rng.randf_range(60, 180), rng.randf_range(0.3, 0.6), Color("#cfe8ff"), 2.2, 1)
		g.float_text(s.p + Vector2(0, -30), "EMP" if had <= 0.0 else "SHIELDS SHATTERED", col.lightened(0.4))
		_ring(s.p, r * 0.6, r * 2.2, 0.4, Color("#d8c0ff"), 4.0)
		_burst(s.p, r * 1.6, 0.3, col)
		_hit(s, 1.0, s.p, col)
	# enemy missiles in the pulse fizzle out
	var pl = g.pilot
	var i: int = pl.m_pos.size() - 1
	while i >= 0:
		if pl.m_own[i] == 1 and (pl.m_pos[i] as Vector2).distance_to(me) < EMP_R:
			_sparks(pl.m_pos[i], col, 4)
			pl._remove_missile(i)
		i -= 1
	# and your own systems take a jolt
	var ps: Dictionary = pl.st()
	ps.sh_f = pl.shield("f") * 0.5
	ps.sh_r = pl.shield("r") * 0.5
	jam_t = EMP_JAM
	if n > 0:
		_hitstop(0.08)

func _rockets():
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	for i in range(ROCKETS):
		var a := face + lerpf(-0.55, 0.55, float(i) / float(ROCKETS - 1)) + rng.randf_range(-0.05, 0.05)
		rockets.append({"p": me + Vector2.from_angle(face) * 12.0, "v": Vector2.from_angle(a) * 240.0 + (g.S.velocity as Vector2), "t": 1.8, "wait": i * 0.035, "fired": false})
	_sfx("ab_rockets", me, -3.0)
	g.shake(1.5)

func _lance():
	var me: Vector2 = g.S.player
	var col: Color = def("lance_shot").col
	var dir := Vector2.from_angle(float(g.S.facing))
	var a := me + dir * 16.0
	var b := me + dir * LANCE_LEN
	beams.append({"a": a, "b": b, "t": 0.45, "max": 0.45, "col": Color("#9fe8ff"), "w": 9.0})
	_boom("ab_lance", 0.25, Color.WHITE, 7.0)
	g.S.velocity = (g.S.velocity as Vector2) - dir * 140.0    # recoil
	var killed := false
	for s in g.S.worlds[_wi()].get("warships", []).duplicate():
		if not g.pilot.targetable(s):
			continue
		var c := Geometry2D.get_closest_point_to_segment(s.p, a, b)
		if c.distance_to(s.p) < _r(s) + 6.0:
			_sparks(c, col, 12)
			g.fx_explosion(c, _r(s) * 0.8, -1)
			if _hit(s, power(s) * LANCE_DMG, c, Color("#9fe8ff"), "rail", true):
				killed = true
	_hitstop(0.08)
	if killed:
		slow_t = maxf(slow_t, 0.35)

func _overcharge():
	var pl = g.pilot
	overcharge_t = OVERCHARGE_T
	var s: Dictionary = pl.st()
	s.sh_f = pl.shield_max()
	s.sh_r = pl.shield_max()
	var col: Color = def("shield_overcharge").col
	_ring(g.S.player, 60.0, 28.0, 0.35, col, 7.0)
	_ring(g.S.player, 20.0, 90.0, 0.5, Color(col, 0.7), 3.0)
	_burst(g.S.player, 40.0, 0.3, col)
	_boom("ab_shield", 0.08, col, 1.5)

func _dash():
	var dir: Vector2 = g.input_dir if (g.input_dir as Vector2).length() > 0.1 else Vector2.from_angle(float(g.S.facing))
	var top := float(g.ship.st.get("top", 200.0))
	g.S.velocity = (g.S.velocity as Vector2) + dir.normalized() * top * DASH_KICK
	phase_t = DASH_T
	ghost_cd = 0.0
	_ring(g.S.player, 30.0, 6.0, 0.2, def("vector_dash").col, 3.0)
	_sfx("ab_dash", g.S.player, -4.0)
	g.shake(1.0)

# ---------------------------------------------------------------- effects

func _ring(p: Vector2, r0: float, r1: float, life: float, col: Color, w: float):
	if not g.smoke and rings.size() < 24:
		rings.append({"p": p, "r0": r0, "r1": r1, "t": life, "max": life, "col": col, "w": w})

func _bolt(a: Vector2, b: Vector2, col: Color, life := 0.35, w := 2.4):
	if arcs.size() < 40:
		arcs.append({"a": a, "b": b, "t": life, "max": life, "col": col, "w": w, "seed": rng.randi()})

func _burst(p: Vector2, r: float, life: float, col: Color):
	if not g.smoke and bursts.size() < 24:
		bursts.append({"p": p, "r": r, "t": life, "max": life, "col": col})

func _sparks(p: Vector2, col: Color, n: int):
	if g.smoke:
		return
	for i in range(n):
		g.part(p, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50, 200), rng.randf_range(0.15, 0.4), col.lightened(0.4), 1.8, 1)

## The release: a flash, a shake and the sound.
func _boom(sfx: String, flash: float, col: Color, shake: float):
	_sfx(sfx, g.S.player, -2.0)
	if not g.smoke:
		g.flash(col, flash)
		g.shake(shake)

func _hitstop(t: float):
	if g.get("mfx") != null:
		g.mfx.hitstop = maxf(float(g.mfx.hitstop), t)

func _sfx(n: String, p: Vector2, db: float):
	if g.get("audio") != null and not g.smoke:
		g.audio.play(n, p, db)

# ------------------------------------------------------------- the hooks

func shield_mult() -> float:
	return 2.0 if overcharge_t > 0.0 else 1.0

func phased() -> bool:
	return phase_t > 0.0

func guns_jammed() -> bool:
	return jam_t > 0.0

func stunned(s: Dictionary) -> bool:
	return stun.has(int(s.get("id", -1)))

func emp_locked(s: Dictionary) -> bool:
	return emp.has(int(s.get("id", -1)))

## From combat.step_world: a stunned ship drifts and turns, and does
## nothing else this frame.
func held(s: Dictionary, dt: float) -> bool:
	var id := int(s.get("id", -1))
	if not stun.has(id):
		return false
	var v: Vector2 = knock.get(id, Vector2.ZERO)
	s.p = (s.p as Vector2) + v * dt
	knock[id] = v * pow(0.3, dt)
	s.a = float(s.get("a", 0.0)) + dt * 1.6 * (1.0 if id % 2 == 0 else -1.0)
	return true

## The sprite's rock and roll while stunned (combat_view.gd draws with it).
func wobble(s: Dictionary) -> float:
	var id := int(s.get("id", -1))
	if not stun.has(id):
		return 0.0
	var k := clampf(float(stun[id]) / maxf(0.01, float(stun_max.get(id, 1.0))), 0.0, 1.0)
	return sin(clock * 13.0 + float(id)) * 0.55 * (0.4 + 0.6 * k)

## game.gd _process: slow motion for a moment after the biggest hits.
func time_scale(dt: float) -> float:
	if slow_t <= 0.0:
		return 1.0
	slow_t -= dt
	return 0.3

# ------------------------------------------------------------------ step

func step(wi: int, dt: float):
	clock += dt
	var ks := slots()
	for k in cds.keys():
		var was := float(cds[k])
		cds[k] = maxf(0.0, was - dt)
		if was > 0.0 and float(cds[k]) <= 0.0:
			cds.erase(k)
			if ks.has(k):
				ready_pulse[k] = 1.0
				_sfx("ab_ready", g.S.player, -12.0)
	for k in ready_pulse.keys():
		ready_pulse[k] = float(ready_pulse[k]) - dt * 1.5
		if float(ready_pulse[k]) <= 0.0:
			ready_pulse.erase(k)
	overcharge_t = maxf(0.0, overcharge_t - dt)
	phase_t = maxf(0.0, phase_t - dt)
	jam_t = maxf(0.0, jam_t - dt)
	if not charging.is_empty():
		charging.t = float(charging.t) - dt
		_charge_fx(dt)
		if float(charging.t) <= 0.0:
			var k: String = charging.k
			charging = {}
			fire(k)
	for id in stun.keys():
		stun[id] = float(stun[id]) - dt
		if float(stun[id]) <= 0.0:
			stun.erase(id)
			stun_max.erase(id)
			knock.erase(id)
			# it snaps back upright with a jolt
			var s: Dictionary = g.combat.find(g.S.worlds[wi], int(id))
			if not s.is_empty():
				_ring(s.p, _r(s) * 0.6, _r(s) * 1.8, 0.2, Color(1, 1, 1, 0.6), 2.0)
	for id in emp.keys():
		emp[id] = float(emp[id]) - dt
		if float(emp[id]) <= 0.0:
			emp.erase(id)
	_step_rockets(wi, dt)
	if phase_t > 0.0:
		ghost_cd -= dt
		if ghost_cd <= 0.0:
			ghost_cd = 0.04
			ghosts.append({"p": g.S.player, "a": float(g.S.facing), "t": 0.35})
	for arr in [rings, arcs, beams, bursts, ghosts, nums]:
		for e in arr.duplicate():
			e.t = float(e.t) - dt
			if float(e.t) <= 0.0:
				arr.erase(e)
	for n in nums:
		n.p = (n.p as Vector2) + Vector2(0, -40.0 * dt)
	if not callout.is_empty():
		callout.t = float(callout.t) - dt
		if float(callout.t) <= 0.0:
			callout = {}

## While an ability winds up: sparks drawn in to the hull (the nose for the lance).
func _charge_fx(_dt: float):
	if g.smoke or rng.randf() > 0.7:
		return
	var k: String = charging.k
	var col: Color = def(k).col
	var c: Vector2 = g.S.player
	if k == "lance_shot":
		c += Vector2.from_angle(float(g.S.facing)) * 16.0
	var a := rng.randf() * TAU
	var r := rng.randf_range(40.0, 70.0)
	g.part(c + Vector2.from_angle(a) * r, -Vector2.from_angle(a) * r * 3.2, 0.3, col.lightened(0.3), 1.6, 1)

func _step_rockets(wi: int, dt: float):
	var ws: Array = g.S.worlds[wi].get("warships", [])
	for rk in rockets.duplicate():
		if float(rk.wait) > 0.0:
			rk.wait = float(rk.wait) - dt
			if float(rk.wait) <= 0.0 and not g.smoke:
				g.cfx.muzzle(rk.p, (rk.v as Vector2).normalized(), 0, Color("#ffb347"), "sw_scatter", 0.6)
			continue
		rk.t = float(rk.t) - dt
		var v: Vector2 = rk.v
		var p: Vector2 = rk.p
		# home on the nearest hostile in a cone ahead
		var best: Dictionary = {}
		var bd := 450.0 * 450.0
		for s in ws:
			if not g.pilot.targetable(s):
				continue
			var to: Vector2 = s.p - p
			var d2 := to.length_squared()
			if d2 < bd and absf(wrapf(to.angle() - v.angle(), -PI, PI)) < 1.0:
				bd = d2
				best = s
		var spd := minf(680.0, v.length() + 900.0 * dt)
		var ang := v.angle()
		if not best.is_empty():
			var want: float = (best.p - p).angle()
			ang += clampf(wrapf(want - ang, -PI, PI), -4.5 * dt, 4.5 * dt)
		v = Vector2.from_angle(ang) * spd
		var np := p + v * dt
		rk.v = v
		rk.p = np
		if not g.smoke and rng.randf() < 0.6:
			g.part(p, -v * 0.05, 0.4, Color(0.75, 0.75, 0.8, 0.6), 2.0, 0)
		var hit := false
		for s in ws.duplicate():
			if g.pilot.targetable(s) and Geometry2D.get_closest_point_to_segment(s.p, p, np).distance_to(s.p) < _r(s) + 4.0:
				hit = true
				if not g.smoke:
					g.fx_explosion(np, 12.0, -1)
				_sfx("explode", np, -12.0)
				_hit(s, power(s) * ROCKET_DMG, np, Color("#ffb347"), "cannon")
				break
		if hit or float(rk.t) <= 0.0:
			if not hit and not g.smoke:
				g.fx_explosion(np, 6.0, -1)
			rockets.erase(rk)

# --------------------------------------------------------------- drawing

func draw(ci: CanvasItem, w: Dictionary, lw: float):
	var me: Vector2 = g.S.player
	var zk := maxf(0.25, float(g.zoom))
	# the wind-up glow on your hull
	if not charging.is_empty():
		var k: String = charging.k
		var col: Color = def(k).col
		var f := 1.0 - float(charging.t) / maxf(0.01, float(charging.max))
		var c := me + (Vector2.from_angle(float(g.S.facing)) * 16.0 if k == "lance_shot" else Vector2.ZERO)
		var pulse := 0.5 + 0.5 * sin(clock * 30.0)
		ci.draw_circle(c, (6.0 + 22.0 * f) * (0.9 + 0.1 * pulse), Color(col, 0.18 + 0.25 * f))
		ci.draw_circle(c, 3.0 + 8.0 * f, Color(col.lightened(0.6), 0.5 + 0.5 * f))
		ci.draw_arc(me, 40.0 - 14.0 * f, 0.0, TAU, 28, Color(col, 0.7 * f), lw * 2.0)
		if k == "lance_shot":
			ci.draw_line(c, c + Vector2.from_angle(float(g.S.facing)) * LANCE_LEN, Color(col, 0.08 + 0.12 * f), lw * (1.0 + 2.0 * f))
	# overcharged shields: a humming gold hex shell
	if overcharge_t > 0.0:
		var col: Color = def("shield_overcharge").col
		var k := minf(1.0, overcharge_t / 0.5)
		var hex := PackedVector2Array()
		for i in range(7):
			hex.append(me + Vector2.from_angle(clock * 0.8 + i * TAU / 6.0) * (30.0 + sin(clock * 9.0) * 1.5))
		ci.draw_colored_polygon(hex, Color(col, 0.08 * k))
		ci.draw_polyline(hex, Color(col, 0.8 * k), lw * 2.4)
		for i in range(6):
			ci.draw_line(me, hex[i], Color(col, 0.12 * k), lw)
	for e in bursts:
		var f := 1.0 - float(e.t) / float(e.max)
		var r := float(e.r) * (0.35 + 0.65 * sqrt(f))
		var col: Color = e.col
		ci.draw_circle(e.p, r, Color(col, 0.28 * (1.0 - f)))
		ci.draw_circle(e.p, r * 0.6, Color(col.lightened(0.5), 0.3 * (1.0 - f) * (1.0 - f)))
	for e in rings:
		var f := 1.0 - float(e.t) / float(e.max)
		var r := lerpf(float(e.r0), float(e.r1), 1.0 - pow(1.0 - f, 2.0))
		var col: Color = e.col
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col, col.a * 0.22 * (1.0 - f)), lw * float(e.w) * 3.0)
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col, col.a * 0.6 * (1.0 - f)), lw * float(e.w) * 1.2)
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col.lightened(0.7), col.a * (1.0 - f)), lw * float(e.w) * 0.45)
	var drng := RandomNumberGenerator.new()
	for e in arcs:
		var k := float(e.t) / float(e.max)
		drng.seed = int(e.seed) + int(clock * 30.0)
		var pts := _jag(e.a, e.b, drng)
		var col: Color = e.col
		ci.draw_polyline(pts, Color(col, 0.2 * k), lw * float(e.w) * 5.0)
		ci.draw_polyline(pts, Color(col, 0.95 * k), lw * float(e.w) * 1.3)
		ci.draw_polyline(pts, Color(1, 1, 1, k), lw * float(e.w) * 0.5)
		# a fork off the middle
		var mid: Vector2 = pts[int(pts.size() / 2.0)]
		var fork := mid + ((e.b as Vector2) - (e.a as Vector2)).rotated(drng.randf_range(-0.9, 0.9)) * 0.25
		ci.draw_polyline(_jag(mid, fork, drng), Color(col, 0.6 * k), lw * float(e.w) * 0.6)
	for e in beams:
		var k := float(e.t) / float(e.max)
		var col: Color = e.col
		var wd := float(e.w) * (0.6 + 0.4 * k)
		ci.draw_line(e.a, e.b, Color(col, 0.18 * k), lw * wd * 4.0)
		ci.draw_line(e.a, e.b, Color(col, 0.7 * k), lw * wd * 1.6)
		ci.draw_line(e.a, e.b, Color(1, 1, 1, k), lw * wd * 0.6)
		ci.draw_circle(e.a, wd * 2.0 * k, Color(1, 1, 1, k))
	for rk in rockets:
		if float(rk.wait) > 0.0:
			continue
		var d: Vector2 = (rk.v as Vector2).normalized()
		ci.draw_line(rk.p - d * 26.0, rk.p, Color(1.0, 0.55, 0.2, 0.25), lw * 6.0)
		ci.draw_line(rk.p - d * 14.0, rk.p, Color("#ffb347"), lw * 2.4)
		ci.draw_circle(rk.p, lw * 4.0, Color(1.0, 0.7, 0.3, 0.35))
		ci.draw_circle(rk.p, lw * 2.2, Color("#fff2c8"))
	for e in ghosts:
		var k := float(e.t) / 0.35
		var a := float(e.a)
		var p: Vector2 = e.p
		var tri := PackedVector2Array([p + Vector2.from_angle(a) * 22.0, p + Vector2.from_angle(a + 2.5) * 16.0, p + Vector2.from_angle(a - 2.5) * 16.0])
		ci.draw_colored_polygon(tri, Color(0.5, 0.9, 1.0, 0.3 * k))
		tri.append(tri[0])
		ci.draw_polyline(tri, Color(0.8, 0.97, 1.0, 0.7 * k), lw * 1.4)
	# stunned ships: a ring of sparks over them, a violet crackle if EMP'd
	for id in stun:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var r := _r(s) * 1.3
		for i in range(3):
			var a := clock * 4.0 + i * TAU / 3.0
			var sp: Vector2 = s.p + Vector2(cos(a) * r, sin(a) * r * 0.45) + Vector2(0, -r * 0.6)
			var sz := 3.5
			ci.draw_line(sp - Vector2(sz, 0), sp + Vector2(sz, 0), Color("#fff2a0"), lw * 1.4)
			ci.draw_line(sp - Vector2(0, sz), sp + Vector2(0, sz), Color("#fff2a0"), lw * 1.4)
		if emp.has(id):
			drng.seed = int(id) * 31 + int(clock * 20.0)
			var a0 := drng.randf() * TAU
			ci.draw_polyline(_jag(s.p + Vector2.from_angle(a0) * r * 0.4, s.p + Vector2.from_angle(a0 + 2.0) * r, drng), Color("#c8a0ff"), lw * 1.4)
	# damage numbers and the multi-kill callout
	if font != null:
		for n in nums:
			var k := float(n.t) / 0.9
			var pop := float(n.s) * (1.0 + 0.6 * pow(maxf(0.0, k - 0.75) * 4.0, 2.0))
			var fs := int(14.0 * pop / zk)
			var col: Color = n.col
			ci.draw_string_outline(font, (n.p as Vector2) - Vector2(30.0 / zk, 0), str(n.txt), HORIZONTAL_ALIGNMENT_CENTER, 60.0 / zk, fs, int(4.0 / zk), Color(0, 0, 0, 0.7 * k))
			ci.draw_string(font, (n.p as Vector2) - Vector2(30.0 / zk, 0), str(n.txt), HORIZONTAL_ALIGNMENT_CENTER, 60.0 / zk, fs, Color(col, minf(1.0, k * 2.0)))
		if not callout.is_empty():
			var k := float(callout.t) / 1.4
			var pop := 1.0 + 0.5 * pow(maxf(0.0, k - 0.8) * 5.0, 2.0)
			var fs := int(30.0 * pop / zk)
			var p := me + Vector2(-150.0 / zk, -110.0 / zk)
			var col: Color = callout.col
			ci.draw_string_outline(font, p, str(callout.txt), HORIZONTAL_ALIGNMENT_CENTER, 300.0 / zk, fs, int(6.0 / zk), Color(0, 0, 0, 0.8 * minf(1.0, k * 3.0)))
			ci.draw_string(font, p, str(callout.txt), HORIZONTAL_ALIGNMENT_CENTER, 300.0 / zk, fs, Color(col, minf(1.0, k * 3.0)))

## A jagged lightning path from a to b.
func _jag(a: Vector2, b: Vector2, r: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var d := b - a
	var n := clampi(int(d.length() / 22.0), 3, 12)
	var side := Vector2(-d.y, d.x).normalized()
	for i in range(1, n):
		var f := float(i) / float(n)
		pts.append(a + d * f + side * r.randf_range(-1.0, 1.0) * minf(18.0, d.length() * 0.12))
	pts.append(b)
	return pts

# ------------------------------------------------------------------- HUD

## The ability bar under your ship (visor.gd): one entry per slot.
func hud_slots() -> Array:
	var out: Array = []
	var ks := slots()
	var listed_ks := listed(int(g.S.hull_id))
	for i in range(ks.size()):
		var k: String = ks[i]
		var lk: String = listed_ks[i] if i < listed_ks.size() else ""
		var d := def(k if k != "" else lk)
		var cd := float(d.get("cd", 1.0))
		out.append({"key": g.controls.label("ability_%d" % (i + 1)) if g.get("controls") != null else str(i + 1),
			"short": str(d.get("short", "?")), "col": d.get("col", Color.WHITE), "built": k != "",
			"cd": clampf(cooldown(k) / maxf(0.01, cd), 0.0, 1.0) if k != "" else 0.0,
			"secs": ceili(cooldown(k)) if k != "" else 0,
			"pulse": float(ready_pulse.get(k, 0.0)), "charging": not charging.is_empty() and str(charging.k) == k,
			"low": k != "" and float(g.S.energy) < cost(k)})
	return out
