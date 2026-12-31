extends RefCounted
## Enemy ship abilities (ship abilities stage 4, plan:
## https://claude.ai/artifact/QLfvvEV1CGZL71d8CoRX2X). Hostile ships use
## abilities too, each with a wind-up you can see and answer:
##
##  * Kits by class (CLASS_KIT) and faction style (FAC_KIT). An ordinary ship
##    carries one class ability (fighters only now and then); interceptors
##    get Ion Net and Vector Dash only as aces or tier 3+ raiders. Aces add a
##    faction ability; bosses (faction flagships, outlaw captains, story and
##    bounty targets, `boss` ships) carry up to three and change tactics at
##    half hull: their cooldowns reset and run faster, and an outlaw captain
##    cloaks and seeds mines as it runs. A Vharr Mantle cloaks to attack.
##  * Fair: at most MAX_WINDING ships wind up at once and casts are spaced
##    GAP apart. Every wind-up shows on the ship itself, with lights and a
##    sound of its own (foe_tells.gd) and never a name, and the lance shows
##    its aim line, locking just before it fires.
##  * Counters: Vector Dash phases through lances, torpedoes and blasts;
##    your Flak Screen eats their rockets, torpedoes and drones; your EMP
##    cancels their wind-ups and fizzles their projectiles; their EMP strips
##    your Shield Overcharge; Ion Net or Grav Hook stops a runner (tactics);
##    a cloaked ship shows within REVEAL_R, when painted, or when an ability
##    blast catches it (reveal_near()).
##
## Hooks: rate() (dogfight enemy cadence, Overdrive), hidden() (pilot
## targetable and combat_view: cloaked), player_stalled() (their Ion Net
## on you: step() bleeds off your speed), step() from dogfight.step;
## ability_fx.gd draws it all; abilities.gd calls emp_hit(), flak_hit() and
## reveal_near().
## All runtime: nothing saved.

const Tells = preload("res://src/flight/foe_tells.gd")

var g
var rng := RandomNumberGenerator.new()

## name, cooldown, wind-up, range (to start a cast), colour.
const DEFS := {
	"rockets": {"name": "Swarm Rockets", "cd": 16.0, "wind": 0.6, "rng": 520.0, "col": Color("#ffb347")},
	"ion": {"name": "Ion Net", "cd": 20.0, "wind": 0.5, "rng": 450.0, "col": Color("#5fb8ff")},
	"dash": {"name": "Vector Dash", "cd": 7.0, "wind": 0.0, "rng": 400.0, "col": Color("#7fe6ff")},
	"overdrive": {"name": "Overdrive", "cd": 22.0, "wind": 0.5, "rng": 450.0, "col": Color("#ff5a3a")},
	"mines": {"name": "Mine Trail", "cd": 20.0, "wind": 0.4, "rng": 500.0, "col": Color("#ff6a5a")},
	"overcharge": {"name": "Shield Overcharge", "cd": 24.0, "wind": 0.7, "rng": 700.0, "col": Color("#ffd24a")},
	"torpedo": {"name": "Plasma Torpedo", "cd": 26.0, "wind": 1.0, "rng": 700.0, "col": Color("#9dffb0")},
	"emp": {"name": "EMP Burst", "cd": 30.0, "wind": 1.3, "rng": 240.0, "col": Color("#b78cff")},
	"arc": {"name": "Arc Wave", "cd": 20.0, "wind": 0.9, "rng": 200.0, "col": Color("#8fd8ff")},
	"lance": {"name": "Lance Shot", "cd": 22.0, "wind": 1.6, "rng": 750.0, "col": Color("#ffffff")},
	"broadside": {"name": "Full Salvo", "cd": 24.0, "wind": 1.1, "rng": 600.0, "col": Color("#ffd27a")},
	"flak": {"name": "Flak Screen", "cd": 28.0, "wind": 0.5, "rng": 600.0, "col": Color("#ffe08a")},
	"drones": {"name": "Hunter Drones", "cd": 26.0, "wind": 0.6, "rng": 800.0, "col": Color("#ff4a4a")},
	"gravity": {"name": "Gravity Well", "cd": 34.0, "wind": 1.3, "rng": 600.0, "col": Color("#a050ff")},
	"hook": {"name": "Grav Hook", "cd": 18.0, "wind": 0.6, "rng": 300.0, "col": Color("#c08cff")},
	"ram": {"name": "Shield Ram", "cd": 16.0, "wind": 0.7, "rng": 320.0, "col": Color("#ffd24a")},
	"thermal": {"name": "Thermal Lance", "cd": 24.0, "wind": 0.8, "rng": 380.0, "col": Color("#ff7a2a")},
	"cloak": {"name": "Cloak", "cd": 30.0, "wind": 0.4, "rng": 900.0, "col": Color("#9a6cff")},
}

## By class, from the plan (frigates overcharge an ally, fitting their role).
const CLASS_KIT := {
	"fighter": ["rockets"], "interceptor": ["ion", "dash"], "gunship": ["overdrive"], "corvette": ["mines"],
	"frigate": ["overcharge"], "destroyer": ["torpedo", "emp"], "cruiser": ["arc", "lance"],
	"battleship": ["broadside", "flak"], "carrier": ["drones"], "dreadnought": ["gravity", "emp", "broadside"],
}
## Faction style: what aces and bosses add.
const FAC_KIT := {
	"vharr": ["emp", "arc", "gravity"], "rust": ["hook", "ram", "thermal"], "concord": ["lance", "overcharge", "flak"],
	"pirate": ["rockets", "mines"], "outlaw": ["rockets", "mines"],
}
const FIGHTER_ODDS := 0.35     # ordinary fighters carrying their rockets
const MAX_WINDING := 2
const GAP := 1.5               # seconds between enemy casts
const REVEAL_R := 180.0
const CLOAK_T := 6.0
const OD_T := 5.0
const OD_RATE := 1.6
const STALL_T := 1.5           # your engines, after their Ion Net
const LANCE_LEN := 900.0
const LANCE_LOCK := 0.35       # the aim stops tracking you this long before it fires
const THERM_T := 2.5
const THERM_LEN := 420.0
const WELL_T := 2.5
const WELL_R := 180.0
const FLAK_T := 5.0
const FLAK_R := 220.0

var kits := {}           # warship id -> its abilities
var cds := {}            # warship id -> {ability: seconds}
var winding := {}        # warship id -> {k, t, max, aim}
var gap := 0.0
var od := {}             # warship id -> Overdrive seconds left
var shell := {}          # warship id -> overcharged-shield seconds (drawn gold)
var cloak := {}          # warship id -> seconds cloaked
var flak := {}           # warship id -> Flak Screen seconds
var therm := {}          # warship id -> {t, a}: Thermal Lance sweeping
var ram := {}            # warship id -> {t, dir, hit}
var shots: Array = []    # {kind, p, v, t, fac, dmg, id}
var wells: Array = []    # {p, t, fac, dmg}
var tethers: Array = []  # {id, t}
var stall_t := 0.0
var enraged := {}        # boss id -> true once past half hull
var stats := {"casts": 0, "fizzled": 0, "enraged": 0}

func _init(game):
	g = game
	rng.seed = 6161

func clear():
	kits.clear(); cds.clear(); winding.clear(); od.clear(); shell.clear(); cloak.clear(); flak.clear()
	therm.clear(); ram.clear(); shots.clear(); wells.clear(); tethers.clear(); enraged.clear()
	gap = 0.0
	stall_t = 0.0

func def(k: String) -> Dictionary:
	return DEFS.get(k, {})

# ------------------------------------------------------------------ kits

func boss(s: Dictionary) -> bool:
	return s.get("boss", false) or s.get("flagship", false) or s.has("outlaw_id") or s.has("story") or int(s.get("bounty", -1)) >= 0

## A ship's abilities, rolled once when you first meet it.
func kit(s: Dictionary) -> Array:
	var id := int(s.get("id", -1))
	if kits.has(id):
		return kits[id]
	if s.has("kit"):
		return s.kit           # what it was sent with (ambush.gd)
	var c := str(s.get("cls", "fighter"))
	var fac := str(s.get("fac", ""))
	var cl: Array = CLASS_KIT.get(c, [])
	var fk: Array = FAC_KIT.get(fac, [])
	var out: Array = []
	var ace: bool = s.has("ace")
	var bs := boss(s)
	var r := RandomNumberGenerator.new()
	r.seed = id * 7919 + 13
	if c == "interceptor":
		if ace or bs or float(s.get("punch", 1.0)) >= 2.2:
			out = cl.duplicate()
	elif c == "fighter":
		if ace or bs or r.randf() < FIGHTER_ODDS:
			out = cl.duplicate()
	elif c in ["carrier", "dreadnought", "battleship", "cruiser", "destroyer"]:
		out = cl.duplicate()
	elif not cl.is_empty():
		out = [cl[0]]
	if (ace or bs) and not fk.is_empty():
		for k in fk:
			if out.size() >= (3 if bs else 2):
				break
			if not out.has(k):
				out.append(k)
	if _mantle(s) and not out.has("cloak"):
		out.append("cloak")    # the Swarm's stealth ship comes at you cloaked
	if bs and fac == "outlaw" and not out.has("cloak"):
		out.append("cloak")    # a fleeing outlaw captain cloaks and mines (plan)
	kits[id] = out
	return out

func _mantle(s: Dictionary) -> bool:
	return g.combat_view != null and g.combat_view.crew_ship_name(s) == "Mantle"

# ------------------------------------------------------------------ hooks

## Enemy Overdrive: its guns cycle faster (dogfight attack_run / turret_fire).
func rate(s: Dictionary) -> float:
	return OD_RATE if od.has(int(s.get("id", -1))) else 1.0

## A cloaked ship you can't see or target yet.
func hidden(s: Dictionary) -> bool:
	var id := int(s.get("id", -1))
	if not cloak.has(id):
		return false
	if (s.p as Vector2).distance_to(g.S.player) < REVEAL_R:
		return false
	return not (g.get("abilities") != null and g.abilities.painted.has(id))

## Their Ion Net on you: your engines are stalled (ship.gd thrust).
func player_stalled() -> bool:
	return stall_t > 0.0

## Your ability blast at p: cloaked ships in it are shown and lose the cloak.
func reveal_near(p: Vector2, r: float):
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	for id in cloak.keys():
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and (s.p as Vector2).distance_to(p) < r:
			cloak.erase(id)
			g.abilities._ring(s.p, 10.0, 60.0, 0.3, def("cloak").col, 2.0)

## Your EMP: wind-ups in the pulse are cancelled and their projectiles fizzle.
func emp_hit(p: Vector2, r: float):
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	for id in winding.keys():
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and (s.p as Vector2).distance_to(p) < r:
			winding.erase(id)
			stats.fizzled = int(stats.fizzled) + 1
			if not g.smoke:
				g.float_text(s.p + Vector2(0, -44), "CHARGE BROKEN", Color("#d8c0ff"))
	for e in shots.duplicate():
		if (e.p as Vector2).distance_to(p) < r:
			g.abilities._sparks(e.p, Color("#b78cff"), 5)
			shots.erase(e)
	g.ults.emp_hit(p, r)
	reveal_near(p, r)

## Your Flak Screen eats their rockets, torpedoes and drones (abilities.gd).
func flak_hit(p: Vector2, r: float):
	for e in shots.duplicate():
		if str(e.kind) in ["torp", "drone", "ion"] and (e.p as Vector2).distance_to(p) < r:
			g.abilities._burst(e.p, 24.0, 0.25, Color("#ffe08a"))
			shots.erase(e)

# ------------------------------------------------------------------ step

func _can_act(s: Dictionary) -> bool:
	var ab = g.get("abilities")
	if s.get("disabled", false) or not g.combat.foe_of_player(s):
		return false
	if ab != null and (ab.stunned(s) or ab.stalled(s)):
		return false
	return str(s.get("state", "")) == "engage" or s.get("flee", false) or s.get("cmdr", false) and g.sboss.on(s) and not g.ults.cmd_winding(s)

func step(wi: int, dt: float):
	gap = maxf(0.0, gap - dt)
	stall_t = maxf(0.0, stall_t - dt)
	if stall_t > 0.0:
		g.S.velocity = (g.S.velocity as Vector2) * pow(0.08, dt)
	var w: Dictionary = g.S.worlds[wi]
	var me: Vector2 = g.S.player
	var down: bool = g.combat.flag_down()
	for s in w.get("warships", []):
		var id := int(s.id)
		var ks := kit(s)
		var lord: bool = g.sboss.on(s)
		if lord:
			ks = g.sboss.moves(s, ks)
		if ks.is_empty():
			continue
		var cd: Dictionary = cds.get(id, {})
		if cd.is_empty():
			for k in ks:
				cd[k] = g.sboss.first_cd(s, k) if lord else rng.randf_range(2.0, 6.0)      # nobody opens with everything
			cds[id] = cd
		var fast := 1.6 if enraged.has(id) else 1.0
		for k in cd:
			cd[k] = maxf(0.0, float(cd[k]) - dt * fast)
		# bosses change tactics at half hull
		if boss(s) and not lord and not enraged.has(id) and float(s.get("hp", 0.0)) < g.combat.hp_cap(s) * 0.5 and _can_act(s):
			_enrage(s, cd)
		if winding.has(id):
			_wind(s, winding[id], dt)
			continue
		if down or not _can_act(s):
			continue
		var d: float = (s.p as Vector2).distance_to(me)
		for k in ks:
			if float(cd.get(k, 0.0)) > 0.0 or d > float(def(k).rng):
				continue
			if k == "dash":
				if g.get("tactics") != null and g.tactics.threatened(s):
					cd[k] = float(def(k).cd)
					_dash(s)
				continue
			if k == "cloak" and not (s.get("flee", false) or enraged.has(id) or _mantle(s)):
				continue
			if k == "overcharge" and _ally(w, s).is_empty():
				continue
			if (gap > 0.0 or winding.size() >= MAX_WINDING) and not lord:      # a boss waits for nobody
				break
			cd[k] = g.sboss.cd(s, k) if lord else float(def(k).cd)
			_start(s, k)
			break
	for id in winding.keys():
		if g.combat.find(w, int(id)).is_empty():
			winding.erase(id)
	_step_timers(w, dt)
	_step_shots(w, dt)

func _enrage(s: Dictionary, cd: Dictionary):
	var id := int(s.id)
	enraged[id] = true
	stats.enraged = int(stats.enraged) + 1
	for k in cd:
		cd[k] = 0.0
	gap = 0.0
	if not g.smoke:
		var who := str(s.get("ace", s.get("name", g.combat.cls(str(s.cls)).name)))
		g.float_text(s.p + Vector2(0, -52), "%s CHANGES TACTICS" % who.to_upper(), Color("#ff6a4a"))
		g.abilities._ring(s.p, 20.0, 160.0, 0.5, Color("#ff6a4a"), 5.0, 20.0)
		g.shake(3.0)

## Its aim stands still, and shows red, this long before it fires.
func lock_t(s: Dictionary) -> float:
	return g.sboss.LOCK if g.sboss.on(s) else LANCE_LOCK

func _start(s: Dictionary, k: String):
	var w: float = g.sboss.wind(s, k, float(def(k).wind))
	stats.casts = int(stats.casts) + 1
	gap = g.battle.CAST_GAP if s.has("row") else GAP      # a whole line has a lot of casters
	var aim: float = ((g.S.player as Vector2) - s.p).angle()
	if w <= 0.0:
		_fire(s, k, aim)
		return
	winding[int(s.id)] = {"k": k, "t": w, "max": w, "aim": aim}
	if not g.smoke:
		g.audio.play(Tells.SOUND % k, s.p, -6.0, float(def(k).wind) / w)

func _wind(s: Dictionary, e: Dictionary, dt: float):
	e.t = float(e.t) - dt
	# the aim follows you until just before the shot
	if float(e.t) > LANCE_LOCK:
		e.aim = ((g.S.player as Vector2) - s.p).angle()
	if g.sboss.on(s):
		_wind_boss(s, e, dt)
	elif str(e.k) in ["lance", "thermal", "ram", "broadside"]:
		s.a = float(e.aim) if str(e.k) != "broadside" else float(e.aim) - PI * 0.5
	if float(e.t) <= 0.0:
		winding.erase(int(s.id))
		_fire(s, str(e.k), float(e.aim))
		g.sboss.spent(s, str(e.k))

## A boss turns no faster than its size lets it: what comes out of the bow goes
## where the bow points.
func _wind_boss(s: Dictionary, e: Dictionary, dt: float):
	var k := str(e.k)
	var to: float = ((g.S.player as Vector2) - s.p).angle()
	if k in ["lance", "thermal", "ram"]:
		if float(e.t) > lock_t(s):
			s.a = g.sboss.swing(s, to, dt)
		else:
			s.a = float(e.get("lock", s.a))
		e.lock = float(s.a)
		e.aim = float(s.a)
	elif k == "broadside":
		var side := PI * 0.5 if wrapf(to - float(s.a), -PI, PI) > 0.0 else -PI * 0.5
		s.a = g.sboss.swing(s, to - side, dt)

func _dmg(s: Dictionary, secs: float) -> float:
	return g.sboss.fair(s, (g.sboss.force(s) if g.sboss.on(s) else g.combat.dps(s)) * float(s.get("punch", 1.0)) * secs)

func _ally(w: Dictionary, s: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var bd := 400.0
	for o in w.get("warships", []):
		if str(o.fac) != str(s.fac) or o.get("disabled", false):
			continue
		var d: float = (o.p as Vector2).distance_to(s.p)
		var hurt: float = float(o.get("sh", 0.0)) / maxf(1.0, g.combat.sh_cap(o))
		if d < bd and (hurt < 0.6 or o == s):
			bd = d
			best = o
	return best

# ------------------------------------------------------------------ fire

func _fire(s: Dictionary, k: String, aim: float):
	var me: Vector2 = g.S.player
	var col: Color = def(k).col
	var ab = g.abilities
	var fac := str(s.fac)
	var dir := Vector2.from_angle(aim)
	var id := int(s.id)
	match k:
		"rockets":
			for i in range(2 if s.has("row") else 4):
				g.pilot.launch_missile(s.p + dir * 14.0, dir.rotated((i - 1.5) * 0.35) * 150.0, -1, 1)
			_sfx("ab_rockets", s.p)
		"ion":
			_shot("ion", s.p + dir * 14.0, dir * 700.0, 0.9, s, 0.0)
			_sfx("ab_ion", s.p)
		"overdrive":
			od[id] = OD_T
			ab._ring(s.p, 14.0, 50.0, 0.3, col, 3.0)
			_sfx("ab_overdrive", s.p)
		"mines":
			var back := -Vector2.from_angle(float(s.get("a", 0.0)))
			for i in range(3):
				_shot("mine", s.p + back * 20.0, back.rotated((i - 1) * 0.4) * 140.0, 18.0, s, _dmg(s, 2.0))
			_sfx("ab_mine", s.p)
		"overcharge":
			var o := _ally(g.S.worlds[int(g.S.current)], s)
			if not o.is_empty():
				o.sh = g.combat.sh_cap(o) * 1.5
				shell[int(o.id)] = 5.0
				ab._ring(o.p, 50.0, 20.0, 0.35, col, 5.0)
				ab._bolt(s.p, o.p, col, 0.35, 2.0)
			_sfx("ab_shield", s.p)
		"torpedo":
			_shot("torp", s.p + dir * 20.0, dir * 110.0, 7.0, s, _dmg(s, 4.0))
			_sfx("ab_torpedo", s.p)
		"emp":
			ab._dome(s.p, 20.0, 260.0, 0.55, col)
			ab._ring(s.p, 20.0, 260.0, 0.4, col, 10.0)
			_sfx("ab_emp", s.p)
			if me.distance_to(s.p) < 260.0 and not ab.phased():
				var ps: Dictionary = g.pilot.st()
				ps.sh_f = 0.0
				ps.sh_r = 0.0
				ab.overcharge_t = 0.0      # EMP beats Shield Overcharge
				ab.jam_t = maxf(ab.jam_t, 1.5)
				if not g.smoke:
					g.float_text(me + Vector2(0, -44), "SHIELDS DOWN", col.lightened(0.4))
					g.flash(col, 0.2)
					g.shake(4.0)
		"arc":
			ab._ring(s.p, 10.0, 200.0, 0.3, col, 7.0, 24.0)
			for i in range(8):
				ab._bolt(s.p, s.p + Vector2.from_angle(TAU * i / 8.0 + rng.randf()) * 200.0, col, 0.3, 1.6)
			_sfx("ab_arc", s.p)
			if me.distance_to(s.p) < 210.0:
				ab._bolt(s.p, me, col, 0.4, 3.0)
				g.combat.hit_player(_dmg(s, 1.8), fac, s.p)
		"lance":
			var b: Vector2 = s.p + dir * LANCE_LEN
			ab.beams.append({"a": s.p + dir * 20.0, "b": b, "t": 0.45, "max": 0.45, "col": Color("#ffb0a0"), "w": 8.0})
			_sfx("ab_lance", s.p)
			if not g.smoke:
				g.shake(3.0)
			if g.dogfight.crosses_me(s.p, b, 9.0):
				g.combat.hit_player(_dmg(s, 4.0), fac, s.p, 0.5)
		"broadside":
			var side := Vector2.from_angle(aim)
			for i in range(10):
				var f := lerpf(-1.0, 1.0, i / 9.0)
				var from: Vector2 = s.p + side.orthogonal() * f * 40.0
				var d := (me - from).normalized().rotated(rng.randf_range(-0.12, 0.12))
				g.dogfight.spawn(from, d * 700.0 + g.dogfight.vel(s) * 0.5, 1.2, _dmg(s, 3.5) / 10.0, 1, fac, 1)
				if not g.smoke:
					g.cfx.muzzle(from, d, 1, col, "", 1.2)
			_sfx("ab_broadside", s.p)
		"flak":
			flak[id] = FLAK_T
			ab._ring(s.p, 20.0, FLAK_R, 0.35, col, 4.0, 12.0)
			_sfx("ab_flak", s.p)
		"drones":
			for i in range(3):
				_shot("drone", s.p, Vector2.from_angle(aim + (i - 1) * 0.9) * 200.0, 7.0, s, _dmg(s, 1.0))
			_sfx("ab_drones", s.p)
		"gravity":
			wells.append({"p": me, "t": WELL_T, "fac": fac, "dmg": _dmg(s, 3.0)})
			ab._ring(me, WELL_R * 1.2, 20.0, 0.5, col, 5.0)
			_sfx("ab_gravity", me)
		"hook":
			tethers.append({"id": id, "t": 0.6})
			g.S.velocity = (g.S.velocity as Vector2) + (s.p - me).normalized() * 420.0
			_sfx("ab_hook", s.p)
			if not g.smoke:
				g.float_text(me + Vector2(0, -44), "HOOKED", col.lightened(0.4))
		"ram":
			ram[id] = {"t": 0.55, "dir": dir, "hit": false}
			_sfx("ab_ram", s.p)
		"thermal":
			therm[id] = {"t": THERM_T, "a": aim}
			_sfx("ab_thermal", s.p)
		"cloak":
			cloak[id] = CLOAK_T
			ab._ring(s.p, 60.0, 10.0, 0.4, col, 3.0)
			_sfx("ab_cloak", s.p)
			if g.dogfight.target_id == id:
				g.dogfight.target_id = -1
			if enraged.has(id) and kit(s).has("mines"):
				_fire(s, "mines", aim)      # and seeds mines as it slips away

func _dash(s: Dictionary):
	var away: Vector2 = (s.p - g.S.player).normalized()
	var side := away.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	var from: Vector2 = s.p
	s.p = from + side * 120.0
	g.abilities._ring(from, 20.0, 6.0, 0.25, def("dash").col, 2.0)
	g.abilities._bolt(from, s.p, def("dash").col, 0.2, 1.0)
	_sfx("ab_dash", s.p)

func _shot(kind: String, p: Vector2, v: Vector2, life: float, s: Dictionary, dmg: float):
	shots.append({"kind": kind, "p": p, "v": v, "t": life, "fac": str(s.fac), "dmg": dmg, "id": int(s.id), "age": 0.0})

func _sfx(n: String, p: Vector2):
	if g.get("audio") != null and not g.smoke:
		g.audio.play(n, p, -6.0)

func _hurt(amt: float, fac: String, from: Vector2, pierce := 0.0):
	if not g.combat.flag_down():
		g.combat.hit_player(amt, fac, from, pierce)

func _step_timers(w: Dictionary, dt: float):
	var me: Vector2 = g.S.player
	var ab = g.abilities
	for dct in [od, shell, cloak, flak]:
		for id in dct.keys():
			dct[id] = float(dct[id]) - dt
			if float(dct[id]) <= 0.0 or g.combat.find(w, int(id)).is_empty():
				dct.erase(id)
	# their flak bubble eats your missiles, rockets and drones
	for id in flak:
		var s: Dictionary = g.combat.find(w, int(id))
		var pl = g.pilot
		var i: int = pl.m_pos.size() - 1
		while i >= 0:
			if pl.m_own[i] == 0 and (pl.m_pos[i] as Vector2).distance_to(s.p) < FLAK_R:
				ab._burst(pl.m_pos[i], 20.0, 0.25, def("flak").col)
				pl._remove_missile(i)
			i -= 1
		for rk in ab.rockets.duplicate():
			if (rk.p as Vector2).distance_to(s.p) < FLAK_R:
				ab._burst(rk.p, 16.0, 0.2, def("flak").col)
				ab.rockets.erase(rk)
		for e in ab.shots.duplicate():
			if str(e.kind) in ["torp", "drone"] and (e.p as Vector2).distance_to(s.p) < FLAK_R:
				ab._burst(e.p, 22.0, 0.25, def("flak").col)
				ab.shots.erase(e)
	# the thermal lance sweeps after you
	for id in therm.keys():
		var s: Dictionary = g.combat.find(w, int(id))
		var e: Dictionary = therm[id]
		e.t = float(e.t) - dt
		if s.is_empty() or float(e.t) <= 0.0:
			therm.erase(id)
			continue
		var want: float = (me - s.p).angle()
		e.a = float(e.a) + clampf(wrapf(want - float(e.a), -PI, PI), -0.55 * dt, 0.55 * dt)
		s.a = float(e.a)
		var b: Vector2 = s.p + Vector2.from_angle(float(e.a)) * THERM_LEN
		if g.dogfight.crosses_me(s.p, b, 7.0):
			_hurt(_dmg(s, 1.4) * dt, str(s.fac), s.p)
	# the ram: it charges straight down its line
	for id in ram.keys():
		var s: Dictionary = g.combat.find(w, int(id))
		var e: Dictionary = ram[id]
		e.t = float(e.t) - dt
		if s.is_empty() or float(e.t) <= 0.0:
			ram.erase(id)
			continue
		s.p = (s.p as Vector2) + (e.dir as Vector2) * 620.0 * dt
		if not e.hit and g.dogfight.crosses(s, me, me, 20.0):
			e.hit = true
			ab._burst(me, 40.0, 0.3, def("ram").col)
			_hurt(_dmg(s, 3.0), str(s.fac), s.p)
			if not ab.phased():
				g.S.velocity = (g.S.velocity as Vector2) + (e.dir as Vector2) * 300.0
			if not g.smoke:
				g.shake(6.0)
			_sfx("ab_ram_hit", me)
	for e in tethers.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) <= 0.0:
			tethers.erase(e)
	# gravity wells drag you in, then implode
	for e in wells.duplicate():
		e.t = float(e.t) - dt
		var to: Vector2 = (e.p as Vector2) - me
		if to.length() < WELL_R * 1.3 and to.length() > 10.0:
			g.S.velocity = (g.S.velocity as Vector2) + to.normalized() * 420.0 * dt
		if float(e.t) <= 0.0:
			wells.erase(e)
			ab._burst(e.p, 60.0, 0.3, def("gravity").col)
			ab._ring(e.p, 10.0, WELL_R * 1.4, 0.5, def("gravity").col, 6.0, 20.0)
			_sfx("ab_implode", e.p)
			if me.distance_to(e.p) < WELL_R * 0.8:
				_hurt(float(e.dmg), str(e.fac), e.p)

func _step_shots(w: Dictionary, dt: float):
	var me: Vector2 = g.S.player
	var ab = g.abilities
	for e in shots.duplicate():
		e.t = float(e.t) - dt
		e.age = float(e.age) + dt
		var p: Vector2 = e.p
		var v: Vector2 = e.v
		match str(e.kind):
			"torp":
				var spd := minf(280.0, v.length() + 90.0 * dt)
				var ang := v.angle() + clampf(wrapf((me - p).angle() - v.angle(), -PI, PI), -1.3 * dt, 1.3 * dt)
				v = Vector2.from_angle(ang) * spd
			"drone":
				var spd := minf(330.0, v.length() + 300.0 * dt)
				var ang := v.angle()
				if float(e.age) > 0.3:
					ang += clampf(wrapf((me - p).angle() - ang, -PI, PI), -4.0 * dt, 4.0 * dt)
				v = Vector2.from_angle(ang) * spd
			"mine":
				v *= pow(0.15, dt)
		var np := p + v * dt
		e.v = v
		e.p = np
		# your Flak Screen
		if ab.flak_t > 0.0 and str(e.kind) in ["torp", "drone"] and np.distance_to(me) < ab.FLAK_R:
			ab._burst(np, 22.0, 0.25, Color("#ffe08a"))
			shots.erase(e)
			continue
		var near: bool = g.dogfight.crosses_me(p, np, 27.0 if str(e.kind) == "mine" else (3.0 if str(e.kind) == "torp" else 0.0))
		if str(e.kind) == "mine" and float(e.age) < 0.8:
			near = false
		if near and not g.combat.flag_down():
			_land(e, np)
			shots.erase(e)
		elif float(e.t) <= 0.0:
			if str(e.kind) == "torp":
				ab._burst(np, 30.0, 0.3, def("torpedo").col)
			shots.erase(e)

func _land(e: Dictionary, at: Vector2):
	var ab = g.abilities
	match str(e.kind):
		"ion":
			if not ab.phased():
				stall_t = STALL_T
				if not g.smoke:
					g.float_text(g.S.player + Vector2(0, -44), "ENGINES STALLED", def("ion").col.lightened(0.4))
			ab._ring(at, 40.0, 10.0, 0.3, def("ion").col, 3.0)
		"torp":
			ab._burst(at, 70.0, 0.4, def("torpedo").col)
			ab._ring(at, 10.0, 140.0, 0.4, def("torpedo").col, 6.0, 18.0)
			_sfx("ab_torp_hit", at)
			if not g.smoke:
				g.shake(6.0)
			_hurt(float(e.dmg), str(e.fac), at - (e.v as Vector2).normalized() * 30.0)
		"drone":
			ab._burst(at, 28.0, 0.25, def("drones").col)
			_sfx("explode", at)
			_hurt(float(e.dmg), str(e.fac), at - (e.v as Vector2).normalized() * 30.0)
		"mine":
			ab._burst(at, 50.0, 0.3, def("mines").col)
			ab._ring(at, 6.0, 90.0, 0.3, Color("#ffd0a0"), 3.0, 8.0)
			_sfx("ab_mine_blast", at)
			_hurt(float(e.dmg), str(e.fac), at)
