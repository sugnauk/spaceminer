extends RefCounted
## Ship special abilities (plan: https://claude.ai/artifact/QLfvvEV1CGZL71d8CoRX2X).
## Every hull has its own abilities built in (HULL, by hull key): keys 1, 2
## and 3 in flight (actions ability_1..3; D-pad left, up and right on a pad).
## Each runs on a cooldown and costs a share of the capacitor (DEFS cd, cost).
## Stage 1 built Arc Wave, EMP Burst, Swarm Rockets, Lance Shot, Shield
## Overcharge and Vector Dash. Stage 2 (the attack pack) adds Plasma Torpedo,
## Gravity Well, Thermal Lance, Ion Net, Shield Ram, Hunter Drones, Nova
## Burst, Broadside, Overdrive, Mine Trail and Seismic Pulse, plus the combo
## meter. Stage 3 adds the defence and utility set: Repair Drones, Flak
## Screen, Cloak, Decoy Holo, Grav Hook, Drone Wing and Target Painter, and
## the ability cards in ship shops (kiosk.gd ability_box()). An ability with
## built: false keeps its slot empty (none left after stage 3).
##
##  * Combo: every ability you use and every ship it kills adds a point
##    while the chain stays alive (COMBO_GAP); a full meter (COMBO_MAX)
##    cuts every running cooldown by COMBO_REFUND with a COMBO callout.
##  * Projectiles (torpedo, gravity bomb, ion shot, drones, mines, broadside
##    shells) share one list, `shots`, stepped and drawn here; the torpedo
##    can be shot down by heavy ships' point defence (tactics.intercept).
##  * Hooks added in stage 2: stalled() (Ion Net: combat.step_world keeps
##    the ship where it was, it still turns and fires), held() also pulls
##    ships caught in a gravity well, fire_rate() (Overdrive, ship_guns.fire
##    and dogfight.fire_guns) and heat_mult() (ship.power).
##  * Hooks added in stage 3: cloaked() (combat.ai_ship can't see you,
##    pilot missiles lose you, launching or firing calls uncloak()),
##    decoy_on()/lure() (combat.step_world runs hostile AI as if you were at
##    the decoy; enemy missiles chase it; voxel_world draws the copy),
##    paint_mult() (combat.player_damage) and painted_id() (pilot.update_lock).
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
##  * War charge (S.abilities.charge): saved here, filled and spent by
##    ultimates.gd (g.ults). Shots marked `ult` are its shells and drones.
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
	"plasma_torpedo": {"name": "Plasma Torpedo", "short": "TRP", "kind": "attack", "cd": 30.0, "cost": 0.35, "wind": 0.4, "col": Color("#9dffb0"), "built": true,
		"desc": "A slow, glowing torpedo that curves on to your target and hits very hard, harder still on big ships. Point defence can shoot it down."},
	"gravity_well": {"name": "Gravity Well", "short": "GRV", "kind": "attack", "cd": 35.0, "cost": 0.4, "wind": 0.5, "col": Color("#a050ff"), "built": true,
		"desc": "A singularity bomb: it drags every ship within 200 m into a knot for 3 s, then implodes."},
	"thermal_lance": {"name": "Thermal Lance", "short": "THM", "kind": "attack", "cd": 22.0, "cost": 0.3, "wind": 0.4, "col": Color("#ff7a2a"), "built": true,
		"desc": "Sweep a burning beam for 3 s; hulls it touches keep burning for 5 s."},
	"ion_net": {"name": "Ion Net", "short": "ION", "kind": "attack", "cd": 18.0, "cost": 0.2, "wind": 0.0, "col": Color("#5fb8ff"), "built": true,
		"desc": "A shot that stalls one ship's engines for 3 s: it can't dodge, boost or flee."},
	"shield_ram": {"name": "Shield Ram", "short": "RAM", "kind": "attack", "cd": 16.0, "cost": 0.25, "wind": 0.25, "col": Color("#ffd24a"), "built": true,
		"desc": "Charge forward wrapped in your shields; ships you hit take damage by your mass and spin away."},
	"hunter_drones": {"name": "Hunter Drones", "short": "HNT", "kind": "attack", "cd": 25.0, "cost": 0.25, "wind": 0.0, "col": Color("#ff4a4a"), "built": true,
		"desc": "Three kamikaze drones seek the nearest hostiles and explode."},
	"nova_burst": {"name": "Nova Burst", "short": "NOV", "kind": "attack", "cd": 60.0, "cost": 0.6, "wind": 1.2, "col": Color("#fff2c0"), "built": true,
		"desc": "Overload the reactor: a huge blast all round you. Costs 15% hull and all your energy. A last stand."},
	"broadside": {"name": "Broadside", "short": "BRD", "kind": "attack", "cd": 25.0, "cost": 0.35, "wind": 0.5, "col": Color("#ffd27a"), "built": true,
		"desc": "Every turret fires one massive volley to the side with the most hostiles."},
	"overdrive": {"name": "Overdrive", "short": "OVR", "kind": "attack", "cd": 20.0, "cost": 0.15, "wind": 0.0, "col": Color("#ff5a3a"), "built": true,
		"desc": "Guns fire 60% faster for 5 s, but weapon heat builds twice as fast."},
	"mine_trail": {"name": "Mine Trail", "short": "MIN", "kind": "attack", "cd": 20.0, "cost": 0.2, "wind": 0.0, "col": Color("#ff6a5a"), "built": true,
		"desc": "Drops 4 proximity mines behind you that last 20 s."},
	"seismic_pulse": {"name": "Seismic Pulse", "short": "SEI", "kind": "attack", "cd": 14.0, "cost": 0.25, "wind": 0.3, "col": Color("#e0b070"), "built": true,
		"desc": "A shockwave knocks ships back about 200 m, does light damage, and cracks nearby rocks into ore."},
	"shield_overcharge": {"name": "Shield Overcharge", "short": "SHD", "kind": "defence", "cd": 25.0, "cost": 0.3, "wind": 0.0, "col": Color("#ffd24a"), "built": true,
		"desc": "Both shield faces refill and hold double strength for 5 s."},
	"repair_drones": {"name": "Repair Drones", "short": "REP", "kind": "defence", "cd": 45.0, "cost": 0.3, "wind": 0.0, "col": Color("#7fe6a0"), "built": true,
		"desc": "Drones weld your hull back, 20% over 8 s. They stop if you fire."},
	"flak_screen": {"name": "Flak Screen", "short": "FLK", "kind": "defence", "cd": 30.0, "cost": 0.3, "wind": 0.2, "col": Color("#ffe08a"), "built": true,
		"desc": "For 6 s a 200 m bubble of flak shoots down every missile and chips nearby fighters."},
	"vector_dash": {"name": "Vector Dash", "short": "DSH", "kind": "move", "cd": 6.0, "cost": 0.1, "wind": 0.0, "col": Color("#7fe6ff"), "built": true,
		"desc": "A burst the way you're steering; shots pass through you for a moment."},
	"cloak": {"name": "Cloak", "short": "CLK", "kind": "move", "cd": 35.0, "cost": 0.4, "wind": 0.3, "col": Color("#9a6cff"), "built": true,
		"desc": "Vanish for 5 s: hostiles lose you and missile locks drop. Firing breaks it."},
	"decoy_holo": {"name": "Decoy Holo", "short": "DCY", "kind": "utility", "cd": 22.0, "cost": 0.2, "wind": 0.0, "col": Color("#7fd8ff"), "built": true,
		"desc": "A copy of your ship flies on for 6 s; hostiles and their missiles chase it."},
	"grav_hook": {"name": "Grav Hook", "short": "HOK", "kind": "utility", "cd": 15.0, "cost": 0.2, "wind": 0.0, "col": Color("#c08cff"), "built": true,
		"desc": "Yanks the nearest small ship and loose ore within 260 m toward you, and stops a running ship's jump spool."},
	"drone_wing": {"name": "Drone Wing", "short": "DRN", "kind": "utility", "cd": 40.0, "cost": 0.3, "wind": 0.3, "col": Color("#7fe6ff"), "built": true,
		"desc": "Combat drones fight beside you for 20 s: 2, or 4 on large ships."},
	"target_painter": {"name": "Target Painter", "short": "PNT", "kind": "utility", "cd": 16.0, "cost": 0.15, "wind": 0.0, "col": Color("#ff5a5a"), "built": true,
		"desc": "Marks one target for 8 s: it takes 30% more damage and your missiles lock on at once."},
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
const CALLOUTS := ["", "", "DOUBLE KILL", "TRIPLE KILL", "WIPEOUT"]
# stage 2: the attack pack (damage in seconds of your guns, as above)
const TORP_DMG := 14.0
const TORP_BIG := 1.5           # extra on heavy and capital ships
const TORP_SPLASH := 70.0
const WELL_R := 200.0
const WELL_T := 3.0
const WELL_PULL := 260.0        # m/s at the rim, the knot tightens toward the middle
const WELL_DMG := 10.0
const WELL_THROW := 300.0       # how far ahead the bomb flies at most
const THERM_T := 3.0
const THERM_LEN := 520.0
const THERM_DPS := 1.6          # a second, to each ship the beam touches
const BURN_T := 5.0
const BURN_DPS := 0.5
const ION_STALL := 3.0
const ION_RANGE := 700.0
const RAM_T := 0.55
const RAM_KICK := 2.8
const RAM_DMG := 3.0            # times sqrt(your mass / 10)
const DRONES := 3
const DRONE_DMG := 3.5
const NOVA_R := 340.0
const NOVA_DMG := 12.0
const NOVA_HULL := 0.15         # share of your own hull it burns
const BROAD_SHELLS := 14
const BROAD_DMG := 1.4          # per shell, from your turrets
const OD_T := 5.0
const OD_RATE := 1.6
const OD_HEAT := 2.0
const MINES := 4
const MINE_T := 20.0
const MINE_ARM := 0.6
const MINE_TRIG := 55.0
const MINE_R := 90.0
const MINE_DMG := 4.0
const SEIS_R := 260.0
const SEIS_PUSH := 300.0        # knock speed: a stunned drift of about 200 m
const SEIS_DMG := 1.5
const SEIS_ROCK := 0.35         # share of a rock's toughness it cracks off
# stage 3: defence and utility
const REP_T := 8.0
const REP_SHARE := 0.2          # of your hull, over REP_T
const FLAK_T := 6.0
const FLAK_R := 200.0
const FLAK_DPS := 0.5
const CLOAK_T := 5.0
const DECOY_T := 6.0
const HOOK_R := 260.0
const WING_T := 20.0
const WING_CAD := 0.45
const WING_DMG := 0.3
const WING_LEASH := 500.0
const PAINT_T := 8.0
const PAINT_R := 900.0
const PAINT_MULT := 1.3
# the combo meter
const COMBO_MAX := 5
const COMBO_GAP := 4.0
const COMBO_REFUND := 0.5
## Hulls that take less of Overdrive's extra heat (the plan's heat-proof Forge).
const OD_COOL_HULLS := ["forge"]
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
var shots: Array = []       # stage 2 projectiles: {kind, p, v, t, ...}
var wells: Array = []       # {p, t, max}: gravity wells pulling ships in
var therm_t := 0.0          # Thermal Lance firing
var therm_tick := 0.0
var therm_acc := {}         # warship id -> damage waiting to land (numbers every 0.25 s)
var burns := {}             # warship id -> seconds left burning
var stall := {}             # warship id -> seconds its engines stay stalled (Ion Net)
var stall_max := {}
var ram_t := 0.0
var rammed: Array = []      # ids hit this charge
var od_t := 0.0             # Overdrive
var nova_glow := 0.0
var rep_t := 0.0           # stage 3: Repair Drones welding
var flak_t := 0.0
var flak_tick := 0.0
var cloak_t := 0.0
var decoy := {}             # {p, v, a, t} while the holo copy flies
var tethers: Array = []     # Grav Hook lines: {tid, p, t, max}
var painted := {}           # warship id -> seconds left marked
var combo := 0
var combo_t := 0.0
var combo_pop := 0.0
var stats := {"used": 0, "denied": 0, "hits": 0, "kills": 0, "callouts": 0, "combos": 0, "downed": 0}   # for the tests

func _init(game):
	g = game
	rng.seed = 5150
	font = ThemeDB.fallback_font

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
	shots.clear(); wells.clear(); therm_acc.clear(); burns.clear(); stall.clear(); stall_max.clear(); rammed.clear()
	therm_t = 0.0; ram_t = 0.0; od_t = 0.0; nova_glow = 0.0
	combo = 0; combo_t = 0.0; combo_pop = 0.0
	rep_t = 0.0; flak_t = 0.0; cloak_t = 0.0; decoy = {}; tethers.clear(); painted.clear()
	callout = {}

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
	var why := busy_why()
	if why != "":
		return why
	if cooldown(k) > 0.0:
		return "%s ready in %ds" % [def(k).name, ceili(cooldown(k))]
	if float(g.S.energy) < cost(k):
		return "Low energy"
	if k == "target_painter" and _paint_target().is_empty():
		return "No target in range"
	return ""

## Why no ability at all, the ultimate included, can be used now.
func busy_why() -> String:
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
	if not g.ults.wind.is_empty():
		return "Ultimate charging"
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
	if k != "cloak":
		uncloak()
	stats.used = int(stats.used) + 1
	_combo_add()
	var wind := float(def(k).get("wind", 0.0))
	if wind > 0.0:
		charging = {"k": k, "t": wind, "max": wind}
		_sfx("ab_lance_charge" if k in ["lance_shot", "nova_burst"] else "ab_charge", g.S.player, -6.0)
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
		"plasma_torpedo":
			_torpedo()
		"gravity_well":
			_gravity()
		"thermal_lance":
			_thermal()
		"ion_net":
			_ion()
		"shield_ram":
			_ram()
		"hunter_drones":
			_drones()
		"nova_burst":
			_nova()
		"broadside":
			_broadside()
		"overdrive":
			_overdrive()
		"mine_trail":
			_mines()
		"seismic_pulse":
			_seismic()
		"repair_drones":
			_repair()
		"flak_screen":
			_flak()
		"cloak":
			_cloak()
		"decoy_holo":
			_decoy()
		"grav_hook":
			_hook()
		"drone_wing":
			_wing()
		"target_painter":
			_paint()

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
	_combo_add()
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
	if g.get("foeab") != null:
		g.foeab.reveal_near(me, ARC_R)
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
	# enemy missiles in the pulse fizzle out, and their wind-ups break
	if g.get("foeab") != null:
		g.foeab.emp_hit(me, EMP_R)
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

# ------------------------------------------------------- stage 2: attack pack

## The ship your guns are on, else the nearest hostile ahead within r, else
## the nearest at all.
func _target(r: float) -> Dictionary:
	var w: Dictionary = g.S.worlds[_wi()]
	var t: Dictionary = g.combat.find(w, int(g.dogfight.target_id))
	if not t.is_empty() and g.pilot.targetable(t) and t.p.distance_to(g.S.player) < r:
		return t
	var face := float(g.S.facing)
	var best: Dictionary = {}
	var bd := INF
	for s in foes(r):
		var to: Vector2 = s.p - g.S.player
		var d := to.length() * (1.0 if absf(wrapf(to.angle() - face, -PI, PI)) < 0.8 else 3.0)
		if d < bd:
			bd = d
			best = s
	return best

func _nose() -> Vector2:
	return g.S.player + Vector2.from_angle(float(g.S.facing)) * 16.0

func _shot(kind: String, p: Vector2, v: Vector2, life: float, extra := {}) -> Dictionary:
	var e := {"kind": kind, "p": p, "v": v, "t": life, "max": life, "age": 0.0, "tid": -1, "trail": []}
	e.merge(extra, true)
	shots.append(e)
	return e

func _torpedo():
	var t := _target(1400.0)
	var dir := Vector2.from_angle(float(g.S.facing))
	_shot("torp", _nose(), dir * 120.0 + (g.S.velocity as Vector2) * 0.5, 7.0, {"tid": int(t.get("id", -1))})
	_boom("ab_torpedo", 0.1, def("plasma_torpedo").col, 2.5)
	g.S.velocity = (g.S.velocity as Vector2) - dir * 40.0

func _gravity():
	var me: Vector2 = g.S.player
	var dir := Vector2.from_angle(float(g.S.facing))
	var t := _target(WELL_THROW + 200.0)
	var to := me + dir * WELL_THROW
	if not t.is_empty() and absf(wrapf((t.p - me).angle() - float(g.S.facing), -PI, PI)) < 1.0:
		to = t.p
	var d := maxf(60.0, me.distance_to(to))
	_shot("grav", _nose(), (to - me).normalized() * d / 0.6, 0.6)
	_sfx("ab_gravity", me, -3.0)
	g.shake(2.0)

func _open_well(p: Vector2):
	wells.append({"p": p, "t": WELL_T, "max": WELL_T})
	var col: Color = def("gravity_well").col
	_ring(p, WELL_R * 1.2, 20.0, 0.5, col, 6.0)
	_burst(p, 40.0, 0.25, col)
	_sfx("ab_gravity", p, -6.0)

func _implode(e: Dictionary):
	var p: Vector2 = e.p
	var col: Color = def("gravity_well").col
	_burst(p, 70.0, 0.3, Color.WHITE)
	_burst(p, WELL_R, 0.5, col)
	_ring(p, 10.0, WELL_R * 1.3, 0.5, Color.WHITE, 10.0, 28.0)
	_ring(p, 10.0, WELL_R * 1.6, 0.8, col, 4.0)
	_dome(p, 10.0, WELL_R * 0.7, 0.35, Color.WHITE)
	_sfx("ab_implode", p, 0.0)
	if not g.smoke:
		g.flash(Color("#e8d0ff"), 0.3)
		g.shake(8.0)
	var n := 0
	for s in foes(WELL_R, p):
		n += 1
		var k := 1.0 if s.p.distance_to(p) < WELL_R * 0.5 else 0.5
		_shards(s.p, Color("#9aa6b8"), 5, 260.0)
		stun_ship(s, 0.6, 0.0)
		knock[int(s.id)] = (s.p - p).normalized() * 220.0
		_hit(s, power(s) * WELL_DMG * k, s.p, col, "laser", true)
	if n > 0:
		_hitstop(0.08)
		slow_t = maxf(slow_t, 0.4)

func _thermal():
	therm_t = THERM_T
	therm_acc.clear()
	_boom("ab_thermal", 0.12, def("thermal_lance").col, 3.0)

func _ion():
	var t := _target(ION_RANGE)
	var dir := Vector2.from_angle(float(g.S.facing))
	if not t.is_empty():
		dir = (g.dogfight.lead(g.S.player, t.p, g.dogfight.vel(t), 800.0, g.S.velocity) - g.S.player).normalized()
	_shot("ion", _nose(), dir * 800.0 + (g.S.velocity as Vector2), ION_RANGE / 800.0 + 0.2, {"tid": int(t.get("id", -1))})
	_sfx("ab_ion", g.S.player, -3.0)
	g.shake(1.2)

func net(s: Dictionary):
	var id := int(s.id)
	var t := ION_STALL * clampf(float(STUN_K.get(g.dogfight.size_of(s), 0.7)) * 1.2, 0.5, 1.0)   # big engines shake it off sooner
	stall[id] = t
	stall_max[id] = t
	var col: Color = def("ion_net").col
	_ring(s.p, _r(s) * 3.0, _r(s) * 1.2, 0.3, col, 4.0)
	_burst(s.p, _r(s) * 1.8, 0.3, col)
	for i in range(5):
		_bolt(s.p + Vector2.from_angle(rng.randf() * TAU) * _r(s) * 1.6, s.p + Vector2.from_angle(rng.randf() * TAU) * _r(s) * 1.6, col, 0.3, 1.4)
	g.float_text(s.p + Vector2(0, -30), "ENGINES STALLED", col.lightened(0.4))
	_hit(s, power(s) * 0.5, s.p, col)

func _ram():
	var dir := Vector2.from_angle(float(g.S.facing))
	var top := float(g.ship.st.get("top", 200.0))
	g.S.velocity = dir * top * RAM_KICK
	ram_t = RAM_T
	rammed.clear()
	ghost_cd = 0.0
	var col: Color = def("shield_ram").col
	_ring(g.S.player, 20.0, 70.0, 0.25, col, 5.0)
	_boom("ab_ram", 0.08, col, 3.0)

func _ram_step():
	var me: Vector2 = g.S.player
	var reach := _me_r() * 0.8
	var col: Color = def("shield_ram").col
	var mass := sqrt(maxf(1.0, float(g.ship.st.get("mass", 10.0))) / 10.0)
	for s in foes(reach):
		var id := int(s.id)
		if rammed.has(id):
			continue
		rammed.append(id)
		var at: Vector2 = s.p.lerp(me, 0.4)
		_burst(at, _r(s) * 2.4, 0.3, col)
		_ring(at, 10.0, _r(s) * 4.0, 0.35, Color.WHITE, 5.0, 14.0)
		_sparks(at, col, 14)
		_shards(at, Color("#9aa6b8"), 6, 240.0)
		stun_ship(s, 1.0, 0.0)
		var side := Vector2.from_angle(float(g.S.facing)).orthogonal()
		if side.dot(s.p - me) < 0.0:
			side = -side
		knock[id] = (side + Vector2.from_angle(float(g.S.facing))).normalized() * 260.0 * float(STUN_K.get(g.dogfight.size_of(s), 0.7))
		_sfx("ab_ram_hit", at, -2.0)
		g.shake(5.0)
		_hitstop(0.07)
		_hit(s, power(s) * RAM_DMG * mass, at, col, "cannon", true)
		g.S.velocity = (g.S.velocity as Vector2) * 0.75     # you lose a little speed through each

func _drones():
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var picked: Array = []
	var fs := foes(1000.0)
	fs.sort_custom(func(a, b): return a.p.distance_squared_to(me) < b.p.distance_squared_to(me))
	for i in range(DRONES):
		var tid := -1
		if not fs.is_empty():
			tid = int(fs[i % fs.size()].id)
		picked.append(tid)
		var a := face + PI + (float(i) - 1.0) * 0.9
		_shot("drone", me + Vector2.from_angle(a) * 14.0, Vector2.from_angle(a) * 220.0 + (g.S.velocity as Vector2), 6.0, {"tid": tid, "wait": i * 0.08, "spin": rng.randf() * TAU})
	_sfx("ab_drones", me, -3.0)
	g.shake(1.0)

func _nova():
	var me: Vector2 = g.S.player
	var col: Color = def("nova_burst").col
	nova_glow = 0.0
	_burst(me, NOVA_R, 0.8, col)
	_burst(me, 120.0, 0.4, Color.WHITE)
	_dome(me, 30.0, NOVA_R, 0.7, col)
	_ring(me, 20.0, NOVA_R, 0.45, Color.WHITE, 16.0, 46.0)
	_ring(me, 20.0, NOVA_R * 1.3, 0.8, col, 6.0)
	_ring(me, NOVA_R * 0.6, NOVA_R * 1.7, 1.1, Color(col, 0.6), 3.0)
	_sfx("ab_nova", me, 2.0)
	if not g.smoke:
		g.flash(Color.WHITE, 0.75)
		g.shake(14.0)
	var n := 0
	for s in foes(NOVA_R):
		n += 1
		var k := 1.0 - 0.5 * clampf(s.p.distance_to(me) / NOVA_R, 0.0, 1.0)
		_shards(s.p, Color("#ffe8b0"), 6, 280.0)
		_burst(s.p, _r(s) * 2.0, 0.35, col)
		stun_ship(s, 1.2, 240.0)
		_hit(s, power(s) * NOVA_DMG * k, s.p, col, "laser", true)
	# the cost: your reactor vents through the hull and the capacitor empties
	var cb = g.combat
	g.S.flag_hp = maxf(1.0, cb.flag_hp() - cb.flag_max() * NOVA_HULL)
	g.S.energy = 0.0
	_hitstop(0.12)
	slow_t = maxf(slow_t, 0.6)

func _broadside():
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var side := Vector2.from_angle(face + PI * 0.5)
	var l := 0
	var rr := 0
	for s in foes(900.0):
		if side.dot(s.p - me) >= 0.0:
			rr += 1
		else:
			l += 1
	if l > rr:
		side = -side
	var half := _me_r() * 0.8
	var nose := Vector2.from_angle(face)
	for i in range(BROAD_SHELLS):
		var f := lerpf(-1.0, 1.0, float(i) / float(BROAD_SHELLS - 1))
		var from := me + nose * f * half + side * _me_r() * 0.3
		var d := side.rotated(rng.randf_range(-0.12, 0.12))
		_shot("shell", from, d * 950.0 + (g.S.velocity as Vector2), 0.95, {"wait": absf(f) * 0.12 + rng.randf() * 0.03})
	_boom("ab_broadside", 0.15, def("broadside").col, 7.0)
	g.S.velocity = (g.S.velocity as Vector2) - side * 120.0     # the recoil rocks the hull
	slow_t = maxf(slow_t, 0.25)

func _overdrive():
	od_t = OD_T
	var col: Color = def("overdrive").col
	_ring(g.S.player, 18.0, 60.0, 0.3, col, 4.0)
	_burst(_nose(), 26.0, 0.3, col)
	_sfx("ab_overdrive", g.S.player, -3.0)
	g.shake(1.5)

func _mines():
	var me: Vector2 = g.S.player
	var back := -Vector2.from_angle(float(g.S.facing))
	for i in range(MINES):
		var spread := back.rotated((float(i) - 1.5) * 0.35)
		_shot("mine", me + back * _me_r() * 0.6, spread * 170.0 + (g.S.velocity as Vector2) * 0.2, MINE_T, {"wait": i * 0.18, "blink": rng.randf()})
	_sfx("ab_mine", me, -4.0)

func _mine_blast(e: Dictionary):
	var p: Vector2 = e.p
	var col: Color = def("mine_trail").col
	_burst(p, MINE_R * 0.6, 0.35, col)
	_ring(p, 6.0, MINE_R * 1.1, 0.35, Color("#ffd0a0"), 4.0, 10.0)
	_shards(p, Color("#b0a090"), 8, 260.0)
	_sparks(p, Color("#ffb070"), 12)
	if not g.smoke:
		g.fx_explosion(p, 22.0, -1)
		g.shake(3.0)
	_sfx("ab_mine_blast", p, -2.0)
	for s in foes(MINE_R, p):
		_hit(s, power(s) * MINE_DMG, p, col, "cannon")

func _seismic():
	var me: Vector2 = g.S.player
	var col: Color = def("seismic_pulse").col
	for i in range(4):
		_ring(me, 16.0 + i * 10.0, SEIS_R * (1.0 - i * 0.12), 0.45 + i * 0.12, Color(col, 1.0 - i * 0.2), 8.0 - i * 1.5, 12.0 - i * 2.0)
	_burst(me, SEIS_R * 0.8, 0.4, col)
	_boom("ab_seismic", 0.1, col, 7.0)
	if g.get("foeab") != null:
		g.foeab.reveal_near(me, SEIS_R)
	for i in range(24):
		if g.smoke:
			break
		var a := rng.randf() * TAU
		g.part(me + Vector2.from_angle(a) * rng.randf_range(30.0, SEIS_R), Vector2.from_angle(a) * rng.randf_range(60, 160), rng.randf_range(0.4, 0.8), Color("#c8a878", 0.8), 3.0, 0)
	for s in foes(SEIS_R):
		stun_ship(s, 1.0, SEIS_PUSH)
		_sparks(s.p, col, 6)
		_hit(s, power(s) * SEIS_DMG, s.p, col, "cannon")
	# rocks in the wave crack and spill ore (handy while mining)
	var rk = g.get("rocks")
	if rk != null:
		var n := 0
		for r in rk.query(_wi(), me, SEIS_R):
			if float(r.get("hp", 0.0)) <= 0.0 or n >= 12:
				continue
			n += 1
			rk.damage(_wi(), r, float(r.get("max", r.hp)) * SEIS_ROCK, me, not g.smoke, 1, true)
			if not g.smoke:
				g.fx_debris(r.p, (r.p - me).normalized(), int(r.type), 3)
		stats["rocks"] = n

## The combo meter: abilities and their kills inside COMBO_GAP of each other.
func _combo_add():
	combo += 1
	combo_t = COMBO_GAP
	combo_pop = 1.0
	if combo < COMBO_MAX:
		return
	combo = 0
	combo_t = 0.0
	stats.combos = int(stats.combos) + 1
	for k in cds.keys():
		cds[k] = float(cds[k]) * (1.0 - COMBO_REFUND)
	callout = {"txt": "COMBO!  COOLDOWNS -50%", "t": 1.6, "col": Color("#7fe6ff")}
	_ring(g.S.player, 20.0, 110.0, 0.4, Color("#7fe6ff"), 4.0, 18.0)
	_sfx("ab_combo", g.S.player, -3.0)

func combo_frac() -> float:
	return float(combo) / float(COMBO_MAX)

func _step_shots(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var ws: Array = w.get("warships", [])
	for e in shots.duplicate():
		if float(e.get("wait", 0.0)) > 0.0:
			e.wait = float(e.wait) - dt
			if float(e.wait) <= 0.0 and not g.smoke:
				match str(e.kind):
					"shell":
						g.cfx.muzzle(e.p, (e.v as Vector2).normalized(), 0, def("broadside").col, "sw_cannon", 1.6)
					"mine":
						_sfx("ab_mine", e.p, -12.0)
			continue
		e.age = float(e.age) + dt
		e.t = float(e.t) - dt
		var p: Vector2 = e.p
		var v: Vector2 = e.v
		var kind := str(e.kind)
		var tgt: Dictionary = g.combat.find(w, int(e.tid)) if int(e.tid) >= 0 else {}
		if not tgt.is_empty() and not g.pilot.targetable(tgt):
			tgt = {}
		match kind:
			"torp":
				# slow off the rails, then it builds speed and curves on to its mark
				var spd := minf(330.0, v.length() + 120.0 * dt)
				var ang := v.angle()
				if tgt.is_empty():
					tgt = _near(p, 900.0, v.angle(), 1.2)
					e.tid = int(tgt.get("id", -1))
				if not tgt.is_empty():
					ang += clampf(wrapf((tgt.p - p).angle() - ang, -PI, PI), -1.8 * dt, 1.8 * dt)
				v = Vector2.from_angle(ang) * spd
				if g.get("tactics") != null and g.tactics.intercept(w, p, dt):
					stats.downed = int(stats.downed) + 1
					_burst(p, 30.0, 0.3, def("plasma_torpedo").col)
					if not g.smoke:
						g.fx_explosion(p, 14.0, -1)
					shots.erase(e)
					continue
			"drone":
				if tgt.is_empty():
					tgt = _near(p, 1000.0, v.angle(), PI)
					e.tid = int(tgt.get("id", -1))
				var spd := minf(420.0, v.length() + 500.0 * dt)
				var ang := v.angle()
				if not tgt.is_empty() and float(e.age) > 0.25:
					ang += clampf(wrapf((tgt.p - p).angle() - ang, -PI, PI), -6.0 * dt, 6.0 * dt)
				else:
					spd = maxf(120.0, v.length() * pow(0.2, dt))
				v = Vector2.from_angle(ang) * spd
				e.spin = float(e.spin) + dt * 8.0
			"mine":
				v *= pow(0.15, dt)
			"wing":
				v = _step_wing(e, dt)
			"ion":
				if not tgt.is_empty():
					var ang := v.angle()
					ang += clampf(wrapf((tgt.p - p).angle() - ang, -PI, PI), -3.0 * dt, 3.0 * dt)
					v = Vector2.from_angle(ang) * v.length()
		var np := p + v * dt
		e.v = v
		e.p = np
		var tr: Array = e.trail
		tr.push_front(p)
		if tr.size() > (14 if kind == "torp" else 6):
			tr.pop_back()
		# what it hits
		var hit_s: Dictionary = {}
		if kind == "mine":
			if float(e.age) > MINE_ARM:
				for s in ws:
					if g.pilot.targetable(s) and s.p.distance_to(np) < MINE_TRIG + _r(s):
						hit_s = s
						break
		elif kind != "grav" and kind != "wing":
			for s in ws:
				if g.pilot.targetable(s) and Geometry2D.get_closest_point_to_segment(s.p, p, np).distance_to(s.p) < _r(s) + (8.0 if kind == "torp" else 4.0):
					hit_s = s
					break
		if not hit_s.is_empty():
			_land(e, hit_s, np)
			shots.erase(e)
		elif float(e.t) <= 0.0:
			match kind:
				"grav":
					_open_well(np)
				"mine":
					_burst(np, 14.0, 0.2, def("mine_trail").col)
				"wing":
					_burst(np, 16.0, 0.25, def("drone_wing").col)
				"torp":
					_land(e, {}, np)
			shots.erase(e)

## The nearest hostile to p within r, inside a cone of half-angle `cone` about `ang`.
func _near(p: Vector2, r: float, ang: float, cone: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := r * r
	for s in g.S.worlds[_wi()].get("warships", []):
		if not g.pilot.targetable(s):
			continue
		var to: Vector2 = s.p - p
		if to.length_squared() < bd and absf(wrapf(to.angle() - ang, -PI, PI)) < cone:
			bd = to.length_squared()
			best = s
	return best

func _land(e: Dictionary, s: Dictionary, at: Vector2):
	match str(e.kind):
		"torp":
			var col: Color = def("plasma_torpedo").col
			_burst(at, 80.0, 0.45, col)
			_burst(at, 34.0, 0.25, Color.WHITE)
			_ring(at, 10.0, 150.0, 0.45, col, 7.0, 22.0)
			_ring(at, 10.0, 210.0, 0.7, Color(1, 1, 1, 0.6), 2.5)
			_shards(at, Color("#b8ffc8"), 8, 240.0)
			_sfx("ab_torp_hit", at, 0.0)
			if not g.smoke:
				g.fx_explosion(at, 30.0, -1)
				g.shake(7.0)
				g.flash(col, 0.15)
			_hitstop(0.09)
			for o in foes(TORP_SPLASH, at):
				var k := 1.0 if o == s else 0.4
				if g.dogfight.size_of(o) in ["heavy", "capital"]:
					k *= TORP_BIG
				_hit(o, power(o) * TORP_DMG * k, at, col, "cannon", true)
		"drone":
			var col: Color = def("hunter_drones").col
			_burst(at, 34.0, 0.3, col)
			_ring(at, 6.0, 60.0, 0.3, Color("#ffb0a0"), 3.0)
			_sparks(at, col, 10)
			if not g.smoke:
				g.fx_explosion(at, 14.0, -1)
				g.shake(2.0)
			_sfx("explode", at, -8.0)
			_hit(s, power(s) * DRONE_DMG, at, col, "cannon")
		"ion":
			net(s)
		"shell" when e.has("ult"):
			g.ults.land(s, at)
		"shell":
			_sparks(at, def("broadside").col, 6)
			if not g.smoke:
				g.fx_explosion(at, 10.0, -1)
			_hit(s, maxf(power(s), turret_power(s)) * BROAD_DMG, at, def("broadside").col, "cannon")
		"mine":
			_mine_blast(e)

## Your turrets' damage a second against s (Broadside fires them all).
func turret_power(s := {}) -> float:
	return g.ship.gun_dps(g.ship.guns(true), str(s.get("cls", "fighter"))) * g.pilot.weapon_mult()

func _step_attack(wi: int, dt: float):
	_step_shots(wi, dt)
	var w: Dictionary = g.S.worlds[wi]
	# gravity wells pull (held() moves the ships), then implode
	for e in wells.duplicate():
		e.t = float(e.t) - dt
		if not g.smoke and rng.randf() < 0.8:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(WELL_R * 0.5, WELL_R)
			g.part(e.p + Vector2.from_angle(a) * rr, Vector2.from_angle(a + 2.0) * rr * 1.4, 0.5, Color("#c8a0ff", 0.8), 2.0, 1)
		if float(e.t) <= 0.0:
			wells.erase(e)
			_implode(e)
	# the thermal lance sweeps with your nose
	if therm_t > 0.0:
		therm_t -= dt
		var a := _nose()
		var b := a + Vector2.from_angle(float(g.S.facing)) * THERM_LEN
		var col: Color = def("thermal_lance").col
		for s in w.get("warships", []).duplicate():
			if not g.pilot.targetable(s):
				continue
			var c := Geometry2D.get_closest_point_to_segment(s.p, a, b)
			if c.distance_to(s.p) < _r(s) + 6.0:
				var id := int(s.id)
				burns[id] = BURN_T
				therm_acc[id] = float(therm_acc.get(id, 0.0)) + power(s) * THERM_DPS * dt
				if not g.smoke and rng.randf() < 0.5:
					g.part(c, Vector2.from_angle(rng.randf() * TAU) * 90.0, 0.35, Color("#ffd080"), 2.2, 1)
		# the damage lands four times a second, so the numbers stay readable
		therm_tick -= dt
		if therm_tick <= 0.0 or therm_t <= 0.0:
			therm_tick = 0.25
			for id in therm_acc.keys():
				var s: Dictionary = g.combat.find(w, int(id))
				if not s.is_empty():
					_hit(s, float(therm_acc[id]), s.p, col, "laser")
			therm_acc.clear()
	# burning hulls: damage twice a second, fire trailing off them
	for id in burns.keys():
		var was := float(burns[id])
		burns[id] = was - dt
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or float(burns[id]) <= 0.0:
			burns.erase(id)
			continue
		if not g.smoke and rng.randf() < 0.5:
			g.part(s.p + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * _r(s) * 0.6, Vector2(0, -50).rotated(rng.randf_range(-0.6, 0.6)), 0.5, Color("#ff8a2a"), 2.6, 1)
		if int(was * 2.0) != int(float(burns[id]) * 2.0):
			_hit(s, power(s) * BURN_DPS * 0.5, s.p, Color("#ff9a4a"), "laser")
	# stalled engines
	for id in stall.keys():
		stall[id] = float(stall[id]) - dt
		if float(stall[id]) <= 0.0:
			stall.erase(id)
			stall_max.erase(id)
		elif not g.smoke and rng.randf() < 0.3:
			var s: Dictionary = g.combat.find(w, int(id))
			if not s.is_empty():
				g.part(s.p - Vector2.from_angle(float(s.get("a", 0.0))) * _r(s), Vector2.from_angle(rng.randf() * TAU) * 60.0, 0.3, Color("#9fd0ff"), 1.8, 1)
	if ram_t > 0.0:
		ram_t -= dt
		_ram_step()
		ghost_cd -= dt
		if ghost_cd <= 0.0:
			ghost_cd = 0.04
			ghosts.append({"p": g.S.player, "a": float(g.S.facing), "t": 0.35, "col": def("shield_ram").col})
	od_t = maxf(0.0, od_t - dt)
	if od_t > 0.0 and not g.smoke and rng.randf() < 0.5:
		g.part(_nose() + Vector2(rng.randf_range(-8, 8), rng.randf_range(-8, 8)), Vector2(0, -40), 0.5, Color(1.0, 0.6, 0.4, 0.35), 3.0, 0)
	if not charging.is_empty() and str(charging.k) == "nova_burst":
		nova_glow = 1.0 - float(charging.t) / maxf(0.01, float(charging.max))
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0:
			combo = 0
	combo_pop = maxf(0.0, combo_pop - dt * 3.0)

# --------------------------------------------- stage 3: defence and utility

func _repair():
	rep_t = REP_T
	var col: Color = def("repair_drones").col
	_ring(g.S.player, 20.0, _me_r() * 1.4, 0.35, col, 4.0, 10.0)
	_sfx("ab_repair", g.S.player, -4.0)

func _flak():
	flak_t = FLAK_T
	flak_tick = 0.0
	var col: Color = def("flak_screen").col
	_ring(g.S.player, 20.0, FLAK_R, 0.35, col, 5.0, 16.0)
	_dome(g.S.player, 20.0, FLAK_R, 0.4, col)
	_boom("ab_flak", 0.06, col, 2.5)

func _cloak():
	cloak_t = CLOAK_T
	var col: Color = def("cloak").col
	_ring(g.S.player, _me_r() * 1.6, _me_r() * 0.6, 0.4, col, 3.0, 12.0)
	_sfx("ab_cloak", g.S.player, -3.0)
	# every hostile on you loses the track
	for s in g.S.worlds[_wi()].get("warships", []):
		if str(s.get("state", "")) == "engage" and g.combat.foe_of_player(s):
			s.state = "patrol"
	g.pilot.lock_id = -1

## Cloak broken by your own guns, missiles or another ability.
func uncloak():
	if cloak_t <= 0.0:
		return
	cloak_t = 0.0
	_ring(g.S.player, _me_r() * 0.5, _me_r() * 1.8, 0.35, def("cloak").col, 3.0)
	_sfx("ab_cloak", g.S.player, -8.0)

func _decoy():
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var v: Vector2 = g.S.velocity
	if v.length() < 120.0:
		v = Vector2.from_angle(face) * 160.0
	decoy = {"p": me, "v": v.rotated(rng.randf_range(-0.5, 0.5)), "a": v.angle(), "t": DECOY_T}
	_ring(me, 10.0, _me_r() * 1.5, 0.3, def("decoy_holo").col, 3.0, 10.0)
	_sfx("ab_decoy", me, -3.0)

func decoy_on() -> bool:
	return not decoy.is_empty()

## Where hostiles think you are: the decoy while it flies, else you
## (combat.step_world and pilot.step_missiles ask).
func lure() -> Vector2:
	return decoy.p if not decoy.is_empty() else Vector2.INF

func lure_vel() -> Vector2:
	return decoy.v if not decoy.is_empty() else Vector2.ZERO

func _hook():
	var me: Vector2 = g.S.player
	var col: Color = def("grav_hook").col
	var best: Dictionary = {}
	var bd := INF
	for s in foes(HOOK_R):
		if not g.dogfight.size_of(s) in ["small", "light"]:
			continue
		var d := (s.p as Vector2).distance_to(me) * (0.5 if int(s.id) == int(g.dogfight.target_id) else 1.0)
		if d < bd:
			bd = d
			best = s
	var to := me + Vector2.from_angle(float(g.S.facing)) * HOOK_R
	if not best.is_empty():
		to = best.p
		var d: float = (best.p as Vector2).distance_to(me)
		stun_ship(best, 1.0, 0.0)
		knock[int(best.id)] = (me - best.p).normalized() * maxf(0.0, d - _me_r() - 40.0) * 1.25
		if best.get("flee", false):
			best.spool = 0.0
			g.float_text(best.p + Vector2(0, -30), "JUMP SPOOL BROKEN", col.lightened(0.4))
		_sparks(best.p, col, 10)
		_hit(best, power(best) * 0.5, best.p, col)
	tethers.append({"tid": int(best.get("id", -1)), "p": to, "t": 0.6, "max": 0.6})
	# loose ore in reach is reeled in too
	var w: Dictionary = g.S.worlds[_wi()]
	var n := 0
	for o in w.get("ore", []):
		if n >= 40:
			break
		if (o.p as Vector2).distance_to(me) < HOOK_R:
			n += 1
			o.v = (me - o.p).normalized() * 260.0
	stats["hooked_ore"] = n
	_sfx("ab_hook", me, -3.0)
	g.shake(1.5)

func _wing():
	var big := str(g.db.hull(int(g.S.hull_id)).get("cls", "S")) in ["L", "XL", "X"]
	var n := 4 if big else 2
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	for i in range(n):
		var a := face + PI + (float(i) - (n - 1) * 0.5) * 0.6
		_shot("wing", me + Vector2.from_angle(a) * _me_r() * 0.5, Vector2.from_angle(a) * 180.0 + (g.S.velocity as Vector2), WING_T,
			{"wait": i * 0.15, "slot": i, "n": n, "gun": rng.randf_range(0.0, WING_CAD)})
	_sfx("ab_wing", me, -3.0)

## The painter's target: as _target(), or a cloaked enemy in range (the
## painter's scan finds it and shows it).
func _paint_target() -> Dictionary:
	var t := _target(PAINT_R)
	var fe = g.get("foeab")
	if not t.is_empty() or fe == null:
		return t
	var bd := PAINT_R
	for id in fe.cloak:
		var s: Dictionary = g.combat.find(g.S.worlds[_wi()], int(id))
		if not s.is_empty() and (s.p as Vector2).distance_to(g.S.player) < bd:
			bd = (s.p as Vector2).distance_to(g.S.player)
			t = s
	return t

func _paint():
	var t := _paint_target()
	var col: Color = def("target_painter").col
	if t.is_empty():
		return
	painted[int(t.id)] = PAINT_T
	beams.append({"a": _nose(), "b": t.p, "t": 0.3, "max": 0.3, "col": col, "w": 3.0})
	_ring(t.p, _r(t) * 3.0, _r(t) * 1.3, 0.3, col, 3.0)
	g.float_text(t.p + Vector2(0, -34), "TARGET PAINTED", col.lightened(0.3))
	g.dogfight.target_id = int(t.id)
	_sfx("ab_paint", g.S.player, -4.0)

## Target Painter: how much more a marked ship takes (combat.player_damage).
func paint_mult(s: Dictionary) -> float:
	return PAINT_MULT if painted.has(int(s.get("id", -1))) else 1.0

func painted_id() -> int:
	for id in painted:
		return int(id)
	return -1

func cloaked() -> bool:
	return cloak_t > 0.0

func repairing() -> bool:
	return rep_t > 0.0

func _step_support(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var me: Vector2 = g.S.player
	var firing: bool = g.dogfight.trigger_held
	# Repair Drones: the hull knits back, unless you fire
	if rep_t > 0.0:
		if firing:
			rep_t = 0.0
			g.float_text(me + Vector2(0, -40), "REPAIRS STOPPED", Color("#ff8a6a"))
		else:
			rep_t -= dt
			var cb = g.combat
			g.S.flag_hp = minf(cb.flag_max(), cb.flag_hp() + cb.flag_max() * REP_SHARE / REP_T * dt)
			if not g.smoke and rng.randf() < 0.6:
				var a := rng.randf() * TAU
				g.part(me + Vector2.from_angle(a) * _me_r() * 0.5, Vector2.from_angle(a) * 40.0, 0.25, Color("#d8fff0"), 1.6, 1)
	# Flak Screen: missiles in the bubble pop, fighters near get chipped
	if flak_t > 0.0:
		flak_t -= dt
		var pl = g.pilot
		var i: int = pl.m_pos.size() - 1
		while i >= 0:
			if pl.m_own[i] == 1 and (pl.m_pos[i] as Vector2).distance_to(me) < FLAK_R:
				_burst(pl.m_pos[i], 22.0, 0.25, def("flak_screen").col)
				_sparks(pl.m_pos[i], Color("#ffe08a"), 6)
				pl._remove_missile(i)
				stats.flak = int(stats.get("flak", 0)) + 1
			i -= 1
		if not g.smoke and rng.randf() < 0.5:
			var p := me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(FLAK_R * 0.4, FLAK_R)
			_burst(p, rng.randf_range(10.0, 18.0), 0.2, Color("#ffe08a"))
		flak_tick -= dt
		if g.get("foeab") != null:
			g.foeab.flak_hit(me, FLAK_R)
		if flak_tick <= 0.0:
			flak_tick = 0.5
			_sfx("ab_flak_pop", me, -14.0)
			for s in foes(FLAK_R):
				if g.dogfight.size_of(s) in ["small", "light"]:
					_burst(s.p + Vector2(rng.randf_range(-8, 8), rng.randf_range(-8, 8)), 14.0, 0.2, Color("#ffe08a"))
					_hit(s, power(s) * FLAK_DPS * 0.5, s.p, def("flak_screen").col)
	# Cloak: your guns break it
	if cloak_t > 0.0:
		cloak_t -= dt
		if firing:
			uncloak()
	# the decoy flies on, then fizzles
	if not decoy.is_empty():
		decoy.t = float(decoy.t) - dt
		decoy.p = (decoy.p as Vector2) + (decoy.v as Vector2) * dt
		if float(decoy.t) <= 0.0:
			_burst(decoy.p, 30.0, 0.3, def("decoy_holo").col)
			_ring(decoy.p, 10.0, 60.0, 0.3, def("decoy_holo").col, 2.0)
			decoy = {}
	for e in tethers.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) <= 0.0:
			tethers.erase(e)
	for id in painted.keys():
		painted[id] = float(painted[id]) - dt
		if float(painted[id]) <= 0.0 or g.combat.find(w, int(id)).is_empty():
			painted.erase(id)

## Drone Wing: each drone picks the nearest hostile to you, circles it and fires.
func _step_wing(e: Dictionary, dt: float) -> Vector2:
	var me: Vector2 = g.S.player
	var t: Dictionary = g.combat.find(g.S.worlds[_wi()], int(e.tid)) if int(e.tid) >= 0 else {}
	var ult: bool = e.has("ult")          # the Swarm Launch (ultimates.gd): faster, and it hunts further out
	if t.is_empty() or not g.pilot.targetable(t) or (t.p as Vector2).distance_to(me) > (g.ults.DRONE_LEASH if ult else WING_LEASH):
		t = g.ults.hunt(e) if ult else _near(me, WING_LEASH, 0.0, PI)
		e.tid = int(t.get("id", -1))
	var slot := float(e.slot) / float(e.n) * TAU + clock * 0.8
	var goal: Vector2 = me + Vector2.from_angle(slot + float(g.S.facing)) * (_me_r() + 40.0)
	if not t.is_empty():
		goal = (t.p as Vector2) + Vector2.from_angle(slot) * 110.0
	var v: Vector2 = e.v
	var fast: float = g.ults.DRONE_K if ult else 1.0
	var want := (goal - (e.p as Vector2)).limit_length(360.0 * fast)
	v = v.lerp(want * 2.0, minf(1.0, dt * 3.0)).limit_length(380.0 * fast)
	e.gun = float(e.gun) - dt
	if not t.is_empty() and float(e.gun) <= 0.0 and (t.p as Vector2).distance_to(e.p) < 300.0:
		e.gun = WING_CAD
		var col: Color = def("drone_wing").col
		beams.append({"a": e.p, "b": t.p, "t": 0.12, "max": 0.12, "col": col, "w": 1.6})
		if not g.smoke:
			g.cfx.muzzle(e.p, ((t.p as Vector2) - e.p).normalized(), 0, col, "sw_laser", 0.5)
		if ult:
			g.ults.hit(t, g.ults.share("swarm", t), t.p, col)
		else:
			_hit(t, power(t) * WING_DMG, t.p, col)
	return v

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

## Ion Net: combat.step_world keeps a stalled ship where it was (it still
## turns and fires, but can't dodge, boost or run).
func stalled(s: Dictionary) -> bool:
	return stall.has(int(s.get("id", -1)))

## Overdrive: how much faster your guns cycle (ship_guns.fire, dogfight.fire_guns).
func fire_rate() -> float:
	return maxf(OD_RATE if od_t > 0.0 else 1.0, g.ults.rate())

## Overdrive: weapon heat builds faster (ship.power); the Forge takes half the extra.
func heat_mult() -> float:
	if g.ults.surging():
		return 0.0           # the Ace Surge (ultimates.gd)
	if od_t <= 0.0:
		return 1.0
	var key := str(g.db.hull(int(g.S.hull_id)).get("key", ""))
	return 1.0 + (OD_HEAT - 1.0) * (0.5 if OD_COOL_HULLS.has(key) else 1.0)

func burning(s: Dictionary) -> bool:
	return burns.has(int(s.get("id", -1)))

func stunned(s: Dictionary) -> bool:
	return stun.has(int(s.get("id", -1)))

func emp_locked(s: Dictionary) -> bool:
	return emp.has(int(s.get("id", -1)))

## From combat.step_world: a stunned ship drifts and turns, and does
## nothing else this frame.
func held(s: Dictionary, dt: float) -> bool:
	var id := int(s.get("id", -1))
	# caught in a gravity well: dragged into the knot, spinning, helpless
	for e in wells:
		var to: Vector2 = (e.p as Vector2) - s.p
		var d := to.length()
		if d < WELL_R + _r(s):
			var k := float(STUN_K.get(g.dogfight.size_of(s), 0.7))
			var pull := WELL_PULL * k * (0.6 + 0.4 * d / WELL_R)
			if d > 18.0:
				s.p = (s.p as Vector2) + (to / d) * minf(d - 18.0, pull * dt) + to.orthogonal().normalized() * pull * 0.35 * dt
			s.a = float(s.get("a", 0.0)) + dt * 3.0
			return true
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
		return sin(clock * 9.0 + float(id)) * 0.2 if stall.has(id) else 0.0
	var k := clampf(float(stun[id]) / maxf(0.01, float(stun_max.get(id, 1.0))), 0.0, 1.0)
	return sin(clock * 13.0 + float(id)) * 0.55 * (0.4 + 0.6 * k)

## How far a stunned ship is knocked up off the plane (combat_view.gd draws
## its sprite raised by this): it bobs while dazed and settles as it recovers.
## Ships in a gravity well float up into the knot.
func lift(s: Dictionary) -> float:
	var id := int(s.get("id", -1))
	for e in wells:
		if (e.p as Vector2).distance_to(s.p) < WELL_R:
			return 14.0 * (1.0 - (e.p as Vector2).distance_to(s.p) / WELL_R) + 4.0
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
	_step_attack(wi, dt)
	_step_support(wi, dt)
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
		var gc: Color = e.get("col", Color(0.5, 0.9, 1.0))
		ci.draw_colored_polygon(tri, Color(gc, 0.3 * k))
		tri.append(tri[0])
		ci.draw_polyline(tri, Color(gc.lightened(0.6), 0.7 * k), lw * 1.4)
	_draw_attack(ci, w, lw)
	_draw_support(ci, w, lw)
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

## Stage 2 effects, in 3D under the tilted camera like the rest.
func _draw_attack(ci: CanvasItem, w: Dictionary, lw: float):
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var nose := Vector2.from_angle(face)
	# Nova wind-up: the reactor glows white through the hull
	if nova_glow > 0.0 and not charging.is_empty():
		var f := nova_glow
		ci.draw_circle(me, _me_r() * (1.0 + 2.5 * f), Color(1, 0.95, 0.8, 0.1 + 0.2 * f))
		_ball(ci, me, 10.0, _me_r() * (0.5 + 0.7 * f), Color("#fff2c0"), 0.4 + 0.5 * f, lw)
	# Overdrive: red-hot barrels and a heat shimmer round the guns
	if od_t > 0.0:
		var k := minf(1.0, od_t / 0.5)
		var col: Color = def("overdrive").col
		var n := _pj(_nose(), Vector3(0, 0, 6.0))
		ci.draw_circle(n, 9.0 + 2.0 * sin(clock * 40.0), Color(col, 0.25 * k))
		ci.draw_circle(n, 4.0, Color(1.0, 0.85, 0.6, 0.8 * k))
		ci.draw_arc(_pj(me, Vector3(0, 0, 4.0)), _me_r() * 0.9, face - 0.7, face + 0.7, 16, Color(col, 0.5 * k), lw * 2.0)
	# Shield Ram: your shields folded into a golden spearhead
	if ram_t > 0.0:
		var col: Color = def("shield_ram").col
		var k := minf(1.0, ram_t / 0.15)
		var r := _me_r()
		var tip := _pj(me + nose * r * 1.5, Vector3(0, 0, 8.0))
		var l := _pj(me + nose * r * 0.3 + nose.orthogonal() * r * 0.9, Vector3(0, 0, 4.0))
		var rr := _pj(me + nose * r * 0.3 - nose.orthogonal() * r * 0.9, Vector3(0, 0, 4.0))
		var top := _pj(me + nose * r * 0.4, Vector3(0, 0, r * 0.7))
		ci.draw_colored_polygon(PackedVector2Array([tip, l, top]), Color(col.darkened(0.2), 0.35 * k))
		ci.draw_colored_polygon(PackedVector2Array([tip, top, rr]), Color(col.lightened(0.3), 0.45 * k))
		for e in [[tip, l], [tip, rr], [tip, top], [l, top], [rr, top]]:
			ci.draw_line(e[0], e[1], Color(col.lightened(0.5), 0.9 * k), lw * 1.6)
		for i in range(4):
			var o := nose.orthogonal() * (i - 1.5) * r * 0.35
			ci.draw_line(me + o - nose * r * 0.5, me + o - nose * r * (1.5 + rng.randf() * 0.8), Color(col, 0.4 * k), lw)
	# gravity wells: a black orb with a purple rim, space spiralling into it
	for e in wells:
		var col: Color = def("gravity_well").col
		var f := 1.0 - float(e.t) / float(e.max)
		var p: Vector2 = e.p
		ci.draw_circle(p, WELL_R, Color(col, 0.06 + 0.04 * sin(clock * 6.0)))
		for i in range(6):
			var a0 := clock * (2.0 + f * 3.0) + TAU * i / 6.0
			var pts := PackedVector2Array()
			for j in range(16):
				var t := float(j) / 15.0
				var rr := WELL_R * (1.0 - t) + 14.0 * t
				pts.append(_pj(p, Vector3(cos(a0 + t * 2.6) * rr, sin(a0 + t * 2.6) * rr, 18.0 * t)))
			ci.draw_polyline(pts, Color(col.lightened(0.2), 0.35), lw * 1.4)
		for i in range(3):
			var rr := WELL_R * fmod(1.0 - clock * 0.8 - i / 3.0, 1.0)
			ci.draw_arc(p, absf(rr), 0.0, TAU, 48, Color(col, 0.35 * absf(rr) / WELL_R), lw * 2.0)
		var core := 16.0 + 6.0 * f + 2.0 * sin(clock * 20.0)
		var c := _pj(p, Vector3(0, 0, 18.0))
		ci.draw_set_transform(c, 0.0, Vector2(1.0, 1.0 / sy))
		ci.draw_circle(Vector2.ZERO, core * 1.8, Color(col, 0.3))
		ci.draw_circle(Vector2.ZERO, core, Color(0.02, 0.0, 0.05, 1.0))
		ci.draw_arc(Vector2.ZERO, core, 0.0, TAU, 32, Color(col.lightened(0.4), 0.95), lw * 2.5)
		ci.draw_arc(Vector2.ZERO, core * 1.25, clock * 4.0, clock * 4.0 + 2.0, 16, Color(1, 1, 1, 0.6), lw * 1.2)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the Thermal Lance: a roaring orange beam from the nose
	if therm_t > 0.0:
		var k := minf(1.0, therm_t / 0.3)
		var flick := 0.85 + 0.15 * sin(clock * 47.0)
		_beam3d(ci, {"a": _nose(), "b": _nose() + nose * THERM_LEN, "t": k * flick, "max": 1.0, "col": def("thermal_lance").col, "w": 7.0}, lw)
		var end := _pj(_nose() + nose * THERM_LEN, Vector3(0, 0, 8.0))
		ci.draw_circle(end, 10.0 * flick, Color(1.0, 0.6, 0.2, 0.35 * k))
	# molten scars on burning hulls
	for id in burns:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var k := minf(1.0, float(burns[id]) / 1.0)
		var r := _r(s)
		var c := _pj(s.p, Vector3(0, 0, lift(s) + 4.0))
		for i in range(3):
			var o := Vector2.from_angle(float(id) * 1.7 + i * 2.1) * r * 0.45
			ci.draw_circle(c + o, r * 0.28, Color(1.0, 0.45, 0.1, 0.35 * k))
			ci.draw_circle(c + o, r * 0.12, Color(1.0, 0.85, 0.4, 0.8 * k * (0.7 + 0.3 * sin(clock * 15.0 + i))))
	# ion nets: a crackling blue wire cage on the ship
	var drng := RandomNumberGenerator.new()
	for id in stall:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var col: Color = def("ion_net").col
		var k := clampf(float(stall[id]) / 0.3, 0.0, 1.0)
		var r := _r(s) * 1.35
		_wire(ci, s.p, lift(s) + 4.0, r, clock * 0.6, col, 0.8 * k, lw * 1.2, false, 4, 2)
		drng.seed = int(id) * 17 + int(clock * 24.0)
		var c := _pj(s.p, Vector3(0, 0, lift(s) + 4.0))
		var a0 := drng.randf() * TAU
		ci.draw_polyline(_jag(c + Vector2.from_angle(a0) * r, c + Vector2.from_angle(a0 + 2.4) * r, drng), Color(col.lightened(0.4), k), lw * 1.2)
	# projectiles
	for e in shots:
		if float(e.get("wait", 0.0)) > 0.0:
			continue
		var p: Vector2 = e.p
		var v: Vector2 = e.v
		var d := v.normalized() if v.length() > 1.0 else nose
		match str(e.kind):
			"torp":
				var col: Color = def("plasma_torpedo").col
				var pulse := 0.8 + 0.2 * sin(clock * 22.0)
				var i := 0
				for q in e.trail:
					var f := 1.0 - float(i) / 14.0
					ci.draw_circle(_pj(q, Vector3(0, 0, 10.0)), 7.0 * f, Color(col, 0.12 * f))
					i += 1
				ci.draw_circle(p, 12.0, Color(col, 0.12))
				ci.draw_circle(_pj(p, Vector3(0, 0, 10.0)), 16.0 * pulse, Color(col, 0.18))
				_ball(ci, p, 10.0, 8.0 * pulse, col, 1.0, lw)
				ci.draw_circle(_pj(p, Vector3(0, 0, 10.0)), 3.5, Color.WHITE)
			"grav":
				var col: Color = def("gravity_well").col
				var c := _pj(p, Vector3(0, 0, 12.0))
				ci.draw_circle(c, 11.0, Color(col, 0.3))
				ci.draw_circle(c, 7.0, Color(0.02, 0.0, 0.05))
				ci.draw_arc(c, 7.0, 0.0, TAU, 20, col.lightened(0.4), lw * 2.0)
			"ion":
				var col: Color = def("ion_net").col
				var c := _pj(p, Vector3(0, 0, 8.0))
				ci.draw_line(c - d * 22.0, c, Color(col, 0.4), lw * 5.0)
				ci.draw_line(c - d * 12.0, c, col.lightened(0.4), lw * 2.0)
				ci.draw_circle(c, 5.0, Color(col, 0.5))
				ci.draw_circle(c, 2.5, Color.WHITE)
			"drone":
				var col: Color = def("hunter_drones").col
				var c := _pj(p, Vector3(0, 0, 14.0))
				ci.draw_circle(p, 5.0, Color(col, 0.12))
				var i := 0
				for q in e.trail:
					ci.draw_circle(_pj(q, Vector3(0, 0, 14.0)), 3.0 * (1.0 - i / 6.0), Color(col, 0.3 * (1.0 - i / 6.0)))
					i += 1
				var tri := PackedVector2Array([c + d * 15.0, c + d.rotated(2.5) * 11.0, c - d * 3.0, c + d.rotated(-2.5) * 11.0])
				ci.draw_colored_polygon(tri, Color("#2a3038"))
				tri.append(tri[0])
				ci.draw_polyline(tri, Color("#9aa6b8"), lw)
				ci.draw_circle(c + d * 5.0, 6.0, Color(col, 0.3))
				ci.draw_circle(c + d * 5.0, 3.0, col.lightened(0.2 + 0.3 * sin(float(e.spin))))
			"mine":
				var col: Color = def("mine_trail").col
				var on := fmod(clock * 2.5 + float(e.blink), 1.0) < 0.35
				var c := _pj(p, Vector3(0, 0, 5.0))
				_ball(ci, p, 5.0, 8.0, Color("#59606a"), 1.0, lw)
				for j in range(4):
					var a := clock * 0.5 + j * PI * 0.5
					ci.draw_line(c + Vector2.from_angle(a) * 6.0, c + Vector2.from_angle(a) * 9.0, Color("#8a929c"), lw * 1.4)
				if on:
					ci.draw_circle(c, 2.6, col.lightened(0.3))
					ci.draw_circle(c, 7.0, Color(col, 0.25))
				if float(e.age) > MINE_ARM:
					ci.draw_arc(p, MINE_TRIG, 0.0, TAU, 32, Color(col, 0.08 if not on else 0.16), lw)
			"shell":
				var col: Color = def("broadside").col
				var c := _pj(p, Vector3(0, 0, 8.0))
				ci.draw_line(c - d * 30.0, c, Color(col, 0.3), lw * 5.0)
				ci.draw_line(c - d * 18.0, c, col, lw * 2.4)
				ci.draw_circle(c, lw * 2.2, Color("#fff4d8"))

## Stage 3 effects: repair drones, the flak bubble, the cloak's haze, the
## decoy's scan lines, hook tethers, painted targets and the drone wing.
func _draw_support(ci: CanvasItem, w: Dictionary, lw: float):
	var me: Vector2 = g.S.player
	var mr := _me_r()
	# Repair Drones: four little drones circle the hull, welding
	if rep_t > 0.0:
		var col: Color = def("repair_drones").col
		for i in range(4):
			var a := clock * 2.2 + i * TAU / 4.0
			var p := _pj(me, Vector3(cos(a) * mr * 0.75, sin(a) * mr * 0.75, 14.0 + 4.0 * sin(clock * 5.0 + i)))
			var hull_pt := _pj(me, Vector3(cos(a) * mr * 0.35, sin(a) * mr * 0.35, 4.0))
			ci.draw_line(p, hull_pt, Color(1, 1, 1, 0.7 if fmod(clock * 9.0 + i, 1.0) < 0.5 else 0.15), lw * 1.2)
			ci.draw_circle(hull_pt, 3.0, Color(1.0, 0.95, 0.8, 0.8))
			_ball(ci, me + Vector2(cos(a), sin(a)) * mr * 0.75, 14.0 + 4.0 * sin(clock * 5.0 + i), 4.5, col, 1.0, lw)
	# Flak Screen: a faint wire dome round you
	if flak_t > 0.0:
		var col: Color = def("flak_screen").col
		var k := minf(1.0, flak_t / 0.4)
		_wire(ci, me, 0.0, FLAK_R, clock * 0.3, col, 0.35 * k, lw, true, 6, 2)
		ci.draw_arc(me, FLAK_R, 0.0, TAU, 64, Color(col, 0.35 * k), lw * 2.0)
	# Cloak: the hull ripples away into a faint heat-haze outline
	if cloak_t > 0.0:
		var col: Color = def("cloak").col
		var k := minf(1.0, cloak_t / 0.4)
		ci.draw_circle(me, mr * 1.1, Color(0.02, 0.03, 0.08, 0.55 * k))
		for i in range(5):
			var r := mr * (0.4 + 0.15 * i) + 3.0 * sin(clock * 7.0 + i)
			ci.draw_arc(_pj(me, Vector3(0, 0, 4.0 + i * 2.0)), r, clock * (1.0 + i * 0.3), clock * (1.0 + i * 0.3) + 4.0, 24, Color(col.lightened(0.3), 0.25 * k), lw)
	# Decoy Holo: scan lines sweep the copy and it flickers
	if not decoy.is_empty():
		var col: Color = def("decoy_holo").col
		var p: Vector2 = decoy.p
		var fl := 0.5 + 0.5 * sin(clock * 31.0)
		for i in range(6):
			var y := fmod(clock * 60.0 + i * mr / 3.0, mr * 2.0) - mr
			ci.draw_line(p + Vector2(-mr * 0.8, y), p + Vector2(mr * 0.8, y), Color(col, 0.25 + 0.2 * fl), lw)
		ci.draw_arc(p, mr * 0.9, 0.0, TAU, 32, Color(col, 0.3 * fl), lw * 1.2)
	# Grav Hook: a glowing tether that snaps taut, then reels in
	for e in tethers:
		var col: Color = def("grav_hook").col
		var k := float(e.t) / float(e.max)
		var t: Dictionary = g.combat.find(w, int(e.tid)) if int(e.tid) >= 0 else {}
		var to: Vector2 = t.p if not t.is_empty() else e.p
		var a := _pj(me, Vector3(0, 0, 8.0))
		var b := _pj(to, Vector3(0, 0, 8.0 + (lift(t) if not t.is_empty() else 0.0)))
		var sag := (1.0 - minf(1.0, (1.0 - k) * 4.0)) * 30.0
		var pts := PackedVector2Array()
		for i in range(13):
			var f := float(i) / 12.0
			pts.append(a.lerp(b, f) + Vector2(0, sin(PI * f) * sag))
		ci.draw_polyline(pts, Color(col, 0.3 * k), lw * 6.0)
		ci.draw_polyline(pts, Color(col.lightened(0.4), k), lw * 2.0)
		ci.draw_circle(b, 6.0, Color(col.lightened(0.5), k))
	# Target Painter: a red reticle turning round the marked ship
	for id in painted:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var col: Color = def("target_painter").col
		var r := _r(s) * 1.8
		var c := _pj(s.p, Vector3(0, 0, lift(s)))
		for i in range(4):
			var a := clock * 1.5 + i * PI * 0.5
			ci.draw_arc(c, r, a, a + 0.9, 10, col, lw * 2.0)
			ci.draw_line(c + Vector2.from_angle(a + 0.45) * r * 1.15, c + Vector2.from_angle(a + 0.45) * r * 0.8, col, lw * 2.0)
		ci.draw_circle(c, 2.5, col.lightened(0.4))
	# Drone Wing: cyan fighter drones with engine streaks
	for e in shots:
		if str(e.kind) != "wing" or float(e.get("wait", 0.0)) > 0.0:
			continue
		var col: Color = def("drone_wing").col
		var v: Vector2 = e.v
		var d := v.normalized() if v.length() > 1.0 else Vector2.RIGHT
		var c := _pj(e.p, Vector3(0, 0, 16.0))
		ci.draw_circle(e.p, 6.0, Color(col, 0.1))
		ci.draw_line(c - d * 20.0, c - d * 4.0, Color(col, 0.35), lw * 3.0)
		var tri := PackedVector2Array([c + d * 12.0, c + d.rotated(2.4) * 9.0, c - d * 3.0, c + d.rotated(-2.4) * 9.0])
		ci.draw_colored_polygon(tri, Color("#2c3a48"))
		tri.append(tri[0])
		ci.draw_polyline(tri, col.lightened(0.3), lw * 1.2)
		ci.draw_circle(c, 2.0, Color.WHITE)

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

## The combo meter under the ability tiles (visor.gd).
func hud_combo() -> Dictionary:
	return {"n": combo, "max": COMBO_MAX, "t": combo_t / COMBO_GAP, "pop": combo_pop}
