extends RefCounted
## Ship special abilities (v0.194, stage 1 of the abilities plan:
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
##  * Depth: effects are drawn in 3D under the game's tilted camera
##    (g.tilt_sy()): the EMP is a rotating hemisphere, the overcharge a
##    spinning wire sphere, small bursts are lit balls, the arc wave throws a
##    wall of light up from its ring, lightning and rockets arc above the
##    plane, the lance is a lit cylinder wrapped in a helix, debris tumbles
##    out with lit and dark faces, and stunned ships are knocked up off the
##    plane (lift(), used by combat_view.gd). Helpers: _pj(), _ball(), _wire().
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
var rings: Array = []       # {p, r0, r1, t, max, col, w, h}: h raises a wall of light
var arcs: Array = []        # {a, b, t, max, col, w, seed}
var beams: Array = []       # {a, b, t, max, col, w}
var bursts: Array = []      # {p, r, t, max, col}: a filled glow that swells and fades
var rockets: Array = []     # {p, v, t, wait}
var ghosts: Array = []      # {p, a, t}
var domes: Array = []       # {p, r0, r1, t, max, col}: an expanding hemisphere
var shards: Array = []      # {p, v, z, vz, t, max, col, sp, w, sz}: tumbling debris
var nums: Array = []        # {p, txt, t, col, s}
var kill_t: Array = []      # clock times of recent ability kills
var callout := {}           # {txt, t, col}
var clock := 0.0
var ghost_cd := 0.0
var font: Font
var sy := 1.0               # camera squash this frame (g.tilt_sy())
var vt := 0.0               # world-y offset per unit of height
var cam := Vector3(0, 0, 1) # toward the camera
const LIGHT := Vector3(-0.45, -0.55, 0.70)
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
	domes.clear(); shards.clear()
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
	_ring(me, 14.0, ARC_R, 0.32, col, 9.0, 34.0)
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
		_shards(s.p, Color("#9aa6b8"), 4, 160.0)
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
	_dome(me, 20.0, EMP_R, 0.55, col)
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
		if had > 0.0:
			_shards(s.p, Color("#cfe8ff"), 9, 200.0, r)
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
		rockets.append({"p": me + Vector2.from_angle(face) * 12.0, "v": Vector2.from_angle(a) * 240.0 + (g.S.velocity as Vector2), "t": 1.8, "wait": i * 0.035, "fired": false, "h": 6.0, "age": 0.0})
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
			_shards(c, Color("#9aa6b8"), 6, 220.0)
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

func _ring(p: Vector2, r0: float, r1: float, life: float, col: Color, w: float, h := 0.0):
	if not g.smoke and rings.size() < 24:
		rings.append({"p": p, "r0": r0, "r1": r1, "t": life, "max": life, "col": col, "w": w, "h": h})

func _dome(p: Vector2, r0: float, r1: float, life: float, col: Color):
	if not g.smoke and domes.size() < 6:
		domes.append({"p": p, "r0": r0, "r1": r1, "t": life, "max": life, "col": col})

## Debris that tumbles up out of a hit: each shard turns its lit face and
## its dark face to the camera as it spins.
func _shards(p: Vector2, col: Color, n: int, spd: float, r := 0.0):
	if g.smoke:
		return
	for i in range(n):
		if shards.size() >= 60:
			return
		var a := rng.randf() * TAU
		var life := rng.randf_range(0.5, 0.9)
		shards.append({"p": p + Vector2.from_angle(a) * r, "v": Vector2.from_angle(a) * rng.randf_range(0.4, 1.0) * spd,
			"z": 4.0, "vz": rng.randf_range(60.0, 180.0), "t": life, "max": life, "col": col,
			"sp": rng.randf() * TAU, "w": rng.randf_range(-14.0, 14.0), "sz": rng.randf_range(2.5, 5.0)})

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

## How far a stunned ship is knocked up off the plane (combat_view.gd draws
## its sprite raised by this): it bobs while dazed and settles as it recovers.
func lift(s: Dictionary) -> float:
	var id := int(s.get("id", -1))
	if not stun.has(id):
		return 0.0
	var left := float(stun[id])
	var mx := maxf(0.01, float(stun_max.get(id, 1.0)))
	var up := clampf((mx - left) / 0.15, 0.0, 1.0) * clampf(left / 0.25, 0.0, 1.0)
	return up * (10.0 + 3.0 * sin(clock * 7.0 + float(id)))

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
	for sh in shards:
		sh.p = (sh.p as Vector2) + (sh.v as Vector2) * dt
		sh.v = (sh.v as Vector2) * pow(0.25, dt)
		sh.z = maxf(0.0, float(sh.z) + float(sh.vz) * dt)
		sh.vz = float(sh.vz) - 200.0 * dt
		sh.sp = float(sh.sp) + float(sh.w) * dt
	for arr in [rings, arcs, beams, bursts, ghosts, nums, domes, shards]:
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
		# they climb off the rails, then dive on to their mark
		rk.age = float(rk.get("age", 0.0)) + dt
		var hh := minf(34.0, 6.0 + float(rk.age) * 160.0)
		if not best.is_empty():
			hh *= clampf((p.distance_to(best.p) - _r(best)) / 150.0, 0.0, 1.0)
		rk.h = hh
		var np := p + v * dt
		rk.v = v
		rk.p = np
		if not g.smoke and rng.randf() < 0.6:
			g.part(_pj(p, Vector3(0, 0, float(rk.h))), -v * 0.05, 0.4, Color(0.75, 0.75, 0.8, 0.6), 2.0, 0)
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
	sy = clampf(float(g.tilt_sy()), 0.05, 1.0) if g.has_method("tilt_sy") else 1.0
	vt = tan(acos(sy))
	cam = Vector3(0.0, sqrt(maxf(0.0, 1.0 - sy * sy)), sy)
	# the wind-up: a lit ball of energy swelling on your hull
	if not charging.is_empty():
		var k: String = charging.k
		var col: Color = def(k).col
		var f := 1.0 - float(charging.t) / maxf(0.01, float(charging.max))
		var c := me + (Vector2.from_angle(float(g.S.facing)) * 16.0 if k == "lance_shot" else Vector2.ZERO)
		var pulse := 0.5 + 0.5 * sin(clock * 30.0)
		ci.draw_circle(c, (6.0 + 22.0 * f) * (0.9 + 0.1 * pulse), Color(col, 0.12 + 0.18 * f))
		_ball(ci, c, 8.0, 3.0 + 9.0 * f, col, 0.6 + 0.4 * f, lw)
		# rings that close in, stacked up the hull like a coil
		for i in range(3):
			var z := 4.0 + i * 7.0
			var r := (_me_r() + 10.0 - 14.0 * f) * (1.0 - i * 0.18)
			ci.draw_arc(_pj(me, Vector3(0, 0, z)), r, 0.0, TAU, 28, Color(col, 0.7 * f * (1.0 - i * 0.25)), lw * (2.0 - i * 0.4))
		if k == "lance_shot":
			var a := _pj(c, Vector3(0, 0, 8.0))
			ci.draw_line(a, a + Vector2.from_angle(float(g.S.facing)) * LANCE_LEN, Color(col, 0.08 + 0.12 * f), lw * (1.0 + 2.0 * f))
	# overcharged shields: a spinning gold wire sphere round the hull
	if overcharge_t > 0.0:
		var col: Color = def("shield_overcharge").col
		var k := minf(1.0, overcharge_t / 0.5)
		var r := _me_r() * 1.05 + sin(clock * 9.0) * 1.2
		_ball(ci, me, 6.0, r, col, 0.35 * k, lw, true)
		_wire(ci, me, 6.0, r, clock * 0.9, col, 0.9 * k, lw * 1.6, false, 6, 3)
	# ground glows first, then what stands up off the plane
	for e in bursts:
		var f := 1.0 - float(e.t) / float(e.max)
		var r := float(e.r) * (0.35 + 0.65 * sqrt(f))
		var col: Color = e.col
		if float(e.r) > 100.0:
			ci.draw_circle(e.p, r, Color(col, 0.28 * (1.0 - f)))
			ci.draw_circle(e.p, r * 0.6, Color(col.lightened(0.5), 0.3 * (1.0 - f) * (1.0 - f)))
		else:
			# a lit fireball that rises as it swells
			ci.draw_circle(e.p, r * 1.3, Color(col, 0.12 * (1.0 - f)))
			_ball(ci, e.p, 4.0 + r * 0.5 * f, r, col, 1.0 - f, lw)
	for e in rings:
		var f := 1.0 - float(e.t) / float(e.max)
		var r := lerpf(float(e.r0), float(e.r1), 1.0 - pow(1.0 - f, 2.0))
		var col: Color = e.col
		var a := col.a * (1.0 - f)
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col, a * 0.22), lw * float(e.w) * 3.0)
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col, a * 0.6), lw * float(e.w) * 1.2)
		ci.draw_arc(e.p, r, 0.0, TAU, 64, Color(col.lightened(0.7), a), lw * float(e.w) * 0.45)
		# a wall of light thrown up off the ring, fading with height
		var hh := float(e.get("h", 0.0)) * (1.0 - f * 0.5)
		if hh > 0.0:
			for i in range(1, 6):
				var z := hh * i / 5.0
				ci.draw_arc(_pj(e.p, Vector3(0, 0, z)), r * (1.0 - 0.03 * i), 0.0, TAU, 64, Color(col.lightened(0.2 * i), a * 0.5 * (1.0 - i / 6.0)), lw * float(e.w) * (0.9 - i * 0.12))
	# the EMP: a hemisphere of force that swells over everything near
	for e in domes:
		var f := 1.0 - float(e.t) / float(e.max)
		var r := lerpf(float(e.r0), float(e.r1), 1.0 - pow(1.0 - f, 2.5))
		var col: Color = e.col
		var a := 1.0 - f
		ci.draw_colored_polygon(_dome_shape(e.p, r), Color(col, 0.16 * a))
		_wire(ci, e.p, 0.0, r, clock * 1.4, col.lightened(0.3), a, lw * 2.0, true, 8, 3)
		# lit cap toward the light
		var cap := _pj(e.p, Vector3(LIGHT.x, LIGHT.y, LIGHT.z).normalized() * r * 0.6)
		ci.draw_set_transform(cap, 0.0, Vector2(1.0, 1.0 / sy))
		ci.draw_circle(Vector2.ZERO, r * 0.22, Color(col.lightened(0.7), 0.25 * a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var drng := RandomNumberGenerator.new()
	for e in arcs:
		var k := float(e.t) / float(e.max)
		drng.seed = int(e.seed) + int(clock * 30.0)
		var flat := _jag(e.a, e.b, drng)
		var col: Color = e.col
		# the light it throws on the plane, then the bolt arcing up above it
		ci.draw_polyline(flat, Color(col, 0.14 * k), lw * float(e.w) * 3.0)
		var pts := _arch(flat, minf(48.0, (e.a as Vector2).distance_to(e.b) * 0.2), 6.0)
		ci.draw_polyline(pts, Color(col, 0.2 * k), lw * float(e.w) * 5.0)
		ci.draw_polyline(pts, Color(col, 0.95 * k), lw * float(e.w) * 1.3)
		ci.draw_polyline(pts, Color(1, 1, 1, k), lw * float(e.w) * 0.5)
		# a fork off the top
		var mid: Vector2 = pts[int(pts.size() / 2.0)]
		var fork := mid + ((e.b as Vector2) - (e.a as Vector2)).rotated(drng.randf_range(-0.9, 0.9)) * 0.25
		ci.draw_polyline(_jag(mid, fork, drng), Color(col, 0.6 * k), lw * float(e.w) * 0.6)
	for e in beams:
		_beam3d(ci, e, lw)
	for rk in rockets:
		if float(rk.wait) > 0.0:
			continue
		var d: Vector2 = (rk.v as Vector2).normalized()
		var h := float(rk.get("h", 0.0))
		var hp := _pj(rk.p, Vector3(0, 0, h))
		var sc := 1.0 + h / 60.0
		ci.draw_circle(rk.p, lw * 3.0, Color(1.0, 0.6, 0.25, 0.12))      # its glow on the plane
		ci.draw_line(hp - d * 26.0 * sc, hp, Color(1.0, 0.55, 0.2, 0.25), lw * 6.0 * sc)
		ci.draw_line(hp - d * 14.0 * sc, hp, Color("#ffb347"), lw * 2.4 * sc)
		ci.draw_circle(hp, lw * 4.0 * sc, Color(1.0, 0.7, 0.3, 0.35))
		ci.draw_circle(hp, lw * 2.2 * sc, Color("#fff2c8"))
	for e in ghosts:
		var k := float(e.t) / 0.35
		var a := float(e.a)
		var p: Vector2 = _pj(e.p, Vector3(0, 0, 6.0 * k))
		var tri := PackedVector2Array([p + Vector2.from_angle(a) * 22.0, p + Vector2.from_angle(a + 2.5) * 16.0, p + Vector2.from_angle(a - 2.5) * 16.0])
		ci.draw_colored_polygon(tri, Color(0.5, 0.9, 1.0, 0.3 * k))
		tri.append(tri[0])
		ci.draw_polyline(tri, Color(0.8, 0.97, 1.0, 0.7 * k), lw * 1.4)
	# tumbling debris: each shard flips between its lit and dark face
	for sh in shards:
		var k := float(sh.t) / float(sh.max)
		var z := float(sh.z)
		var p := _pj(sh.p, Vector3(0, 0, z))
		var spin := float(sh.sp)
		var face := cos(spin)
		var sz := float(sh.sz) * (1.0 + z / 80.0)
		var ax := Vector2.from_angle(spin * 0.7)
		var side := Vector2(-ax.y, ax.x) * absf(face) * sz * 0.6
		var col: Color = sh.col
		var fc := Color(col.lightened(0.3) if face > 0.0 else col.darkened(0.55), k)
		if absf(face) < 0.1:
			ci.draw_line(p - ax * sz, p + ax * sz, fc, lw)      # edge on
		else:
			ci.draw_colored_polygon(PackedVector2Array([p + ax * sz, p + side, p - ax * sz, p - side]), fc)
		if face > 0.6:
			ci.draw_circle(p, sz * 0.5, Color(1, 1, 1, 0.5 * k))      # a glint as it catches the light
	# stunned ships: stars circling above them, behind ones dimmer
	for id in stun:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var r := _r(s) * 1.3
		var top: Vector2 = s.p
		for i in range(3):
			var a := clock * 4.0 + i * TAU / 3.0
			var front := sin(a)
			var sp := _pj(top, Vector3(cos(a) * r, sin(a) * r, r * 0.9 + lift(s)))
			var sz := 3.5 * (1.0 + 0.3 * front)
			var col := Color("#fff2a0", 0.55 + 0.45 * front)
			ci.draw_line(sp - Vector2(sz, 0), sp + Vector2(sz, 0), col, lw * 1.4)
			ci.draw_line(sp - Vector2(0, sz), sp + Vector2(0, sz), col, lw * 1.4)
		if emp.has(id):
			drng.seed = int(id) * 31 + int(clock * 20.0)
			var a0 := drng.randf() * TAU
			var c := _pj(s.p, Vector3(0, 0, lift(s)))
			ci.draw_polyline(_jag(c + Vector2.from_angle(a0) * r * 0.4, c + Vector2.from_angle(a0 + 2.0) * r, drng), Color("#c8a0ff"), lw * 1.4)
	# damage numbers and the multi-kill callout, in raised lettering
	if font != null:
		for n in nums:
			var k := float(n.t) / 0.9
			var pop := float(n.s) * (1.0 + 0.6 * pow(maxf(0.0, k - 0.75) * 4.0, 2.0))
			var fs := int(14.0 * pop / zk)
			var col: Color = n.col
			var p: Vector2 = (n.p as Vector2) - Vector2(30.0 / zk, 0)
			ci.draw_string_outline(font, p, str(n.txt), HORIZONTAL_ALIGNMENT_CENTER, 60.0 / zk, fs, int(4.0 / zk), Color(0, 0, 0, 0.7 * k))
			_extrude(ci, p, str(n.txt), 60.0 / zk, fs, col, minf(1.0, k * 2.0), 2, zk)
		if not callout.is_empty():
			var k := float(callout.t) / 1.4
			var pop := 1.0 + 0.5 * pow(maxf(0.0, k - 0.8) * 5.0, 2.0)
			var fs := int(30.0 * pop / zk)
			var p := me + Vector2(-150.0 / zk, -110.0 / zk)
			var col: Color = callout.col
			var a := minf(1.0, k * 3.0)
			ci.draw_string_outline(font, p + Vector2(0, 5.0 / zk), str(callout.txt), HORIZONTAL_ALIGNMENT_CENTER, 300.0 / zk, fs, int(6.0 / zk), Color(0, 0, 0, 0.8 * a))
			_extrude(ci, p, str(callout.txt), 300.0 / zk, fs, col, a, 5, zk)

# ------------------------------------------------------------------ 3D

## Your hull's half length (the size of the shell round it).
func _me_r() -> float:
	var vw = g.get("vworld")
	if vw != null and g.get("voxel") and vw.get("layer") != null:
		return maxf(30.0, float(vw.hull_half_length()))
	return 30.0

## A world point at height v.z above the plane, offset (v.x, v.y) from c,
## where the tilted camera sees it (the same lift as voxel.gd put_tex).
func _pj(c: Vector2, v: Vector3) -> Vector2:
	return c + Vector2(v.x, v.y - v.z * vt)

## A lit ball of radius r at height h over c: dark body, a lit cap toward
## the light, a hot glint and a rim. Drawn round on screen whatever the tilt.
func _ball(ci: CanvasItem, c: Vector2, h: float, r: float, col: Color, a: float, lw: float, glass := false):
	if r <= 0.5 or a <= 0.01:
		return
	ci.draw_set_transform(_pj(c, Vector3(0, 0, h)), 0.0, Vector2(1.0, 1.0 / sy))
	var body := 0.1 if glass else 0.45
	ci.draw_circle(Vector2.ZERO, r, Color(col.darkened(0.4), body * a))
	ci.draw_circle(Vector2(-0.16, -0.2) * r, r * 0.74, Color(col, (0.08 if glass else 0.4) * a))
	ci.draw_circle(Vector2(-0.3, -0.36) * r, r * 0.4, Color(col.lightened(0.5), (0.18 if glass else 0.5) * a))
	ci.draw_circle(Vector2(-0.38, -0.44) * r, r * 0.13, Color(1, 1, 1, 0.7 * a))
	ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(col.lightened(0.4), 0.6 * a), lw * 1.2)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A wire sphere (or the dome of one) of radius r at height h over c,
## turned by rot about the upright axis: meridians and latitude rings, the
## near side bright and the far side faint, brighter where the light falls.
func _wire(ci: CanvasItem, c: Vector2, h: float, r: float, rot: float, col: Color, a: float, lw: float, hemi: bool, n_lon: int, n_lat: int):
	var o := Vector3(0, 0, h)
	var lt := LIGHT.normalized()
	var seg := 20
	for i in range(n_lon):
		var phi := rot + PI * i / n_lon
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var t0 := 0.0 if hemi else -PI
		var t1 := PI
		for j in range(seg + 1):
			var t := lerpf(t0, t1, float(j) / seg)
			# a great circle through the poles (its upper half for a dome)
			var n := Vector3(cos(t) * cos(phi), cos(t) * sin(phi), sin(t))
			pts.append(_pj(c, o + n * r))
			cols.append(_shade(n, col, a, lt))
		ci.draw_polyline_colors(pts, cols, lw)
	for j in range(n_lat):
		var lat := (PI * 0.5 * j / n_lat) if hemi else (-PI * 0.5 + PI * (j + 1) / (n_lat + 1))
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in range(seg * 2 + 1):
			var t := TAU * i / (seg * 2)
			var n := Vector3(cos(lat) * cos(t), cos(lat) * sin(t), sin(lat))
			pts.append(_pj(c, o + n * r))
			cols.append(_shade(n, col, a, lt))
		ci.draw_polyline_colors(pts, cols, lw)

func _shade(n: Vector3, col: Color, a: float, lt: Vector3) -> Color:
	var facing := n.dot(cam)
	var lit := maxf(0.0, n.dot(lt))
	return Color(col.lightened(0.5 * lit), a * (0.18 + 0.82 * smoothstep(-0.25, 0.35, facing)))

## The outline of a dome of radius r on the plane at c, as the camera sees it.
func _dome_shape(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(33):
		var t := PI * i / 32.0
		pts.append(c + Vector2(cos(t) * r, -sin(t) * r / sy))
	for i in range(1, 32):
		var t := PI + PI * i / 32.0
		pts.append(c + Vector2(cos(t) * r, -sin(t) * r))
	return pts

## Lifts a path on the plane into an arch: h0 at both ends, peak at the middle.
func _arch(flat: PackedVector2Array, peak: float, h0: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := flat.size()
	for i in range(n):
		var f := float(i) / maxf(1.0, float(n - 1))
		out.append(_pj(flat[i], Vector3(0, 0, h0 + peak * sin(PI * f))))
	return out

## The lance: a lit cylinder above the plane, a helix of light wound round
## it (the near turns bright, the far turns faint) and its glow on the plane.
func _beam3d(ci: CanvasItem, e: Dictionary, lw: float):
	var k := float(e.t) / float(e.max)
	var col: Color = e.col
	var wd := float(e.w) * (0.6 + 0.4 * k)
	var h := 8.0
	var ga: Vector2 = e.a
	var gb: Vector2 = e.b
	ci.draw_line(ga, gb, Color(col, 0.1 * k), lw * wd * 5.0)
	var a := _pj(ga, Vector3(0, 0, h))
	var b := _pj(gb, Vector3(0, 0, h))
	var dir := (gb - ga).normalized()
	var side := Vector2(-dir.y, dir.x)
	ci.draw_line(a, b, Color(col, 0.18 * k), lw * wd * 4.0)
	ci.draw_line(a, b, Color(col.darkened(0.2), 0.75 * k), lw * wd * 1.8)
	# the lit upper edge and the hot core
	var up := Vector2(0, -lw * wd * 0.35)
	ci.draw_line(a + up, b + up, Color(col.lightened(0.6), 0.9 * k), lw * wd * 0.7)
	ci.draw_line(a, b, Color(1, 1, 1, k), lw * wd * 0.4)
	var rr := wd * 2.2
	var length := ga.distance_to(gb)
	for strand in range(2):
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var steps := int(length / 10.0)
		for i in range(steps + 1):
			var d := length * i / steps
			var t := d * 0.06 - clock * 30.0 + PI * strand
			var off := Vector3(side.x * cos(t) * rr, side.y * cos(t) * rr, h + sin(t) * rr)
			pts.append(_pj(ga + dir * d, off))
			var n := Vector3(side.x * cos(t), side.y * cos(t), sin(t))
			cols.append(Color(col.lightened(0.5), k * (0.15 + 0.85 * smoothstep(-0.3, 0.4, n.dot(cam)))))
		ci.draw_polyline_colors(pts, cols, lw * 1.3)
	ci.draw_circle(a, wd * 2.0 * k, Color(1, 1, 1, k))

## Lettering raised off the screen: darker layers stacked under the face.
func _extrude(ci: CanvasItem, p: Vector2, txt: String, wd: float, fs: int, col: Color, a: float, depth: int, zk: float):
	for i in range(depth, 0, -1):
		ci.draw_string(font, p + Vector2(0, i * 1.2 / zk), txt, HORIZONTAL_ALIGNMENT_CENTER, wd, fs, Color(col.darkened(0.45 + 0.08 * i), a))
	ci.draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, wd, fs, Color(col, a))
	ci.draw_string(font, p - Vector2(0, 0.6 / zk), txt, HORIZONTAL_ALIGNMENT_CENTER, wd, fs, Color(col.lightened(0.45), a * 0.35))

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
