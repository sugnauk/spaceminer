extends RefCounted
## Bounty captains, named outlaws and enemy flagships as boss fights in three
## phases. Reached as g.sboss.
##
##  * Who: is_boss(). begin() makes one of a ship the first time it fights you:
##    a hull that lasts (TOUGH) and s.bf = {ph, t}, saved with the ship.
##  * The phases are stretches of its hull (END), and on a ship with parts
##    (foe_parts.gd) each is about one kind of them (KIND): the shield emitter,
##    the guns, the engines. SHIELD: the shield won't break, only the emitter
##    behind it does (_strain). GUNS: over when they are all off, or its hull is
##    down to the end of the stretch. ENGINES: engines off and it drifts, ready to
##    board, or its hull goes. Engines can't be shot out before that.
##  * No hit takes it past the end of a phase (floor_hit), and a turn of phase
##    (_turn) staggers it: STAGGER s without an attack.
##  * Every phase has a big attack of its own (BIG), with a longer wind-up (WIND)
##    in which it turns no faster than SWING, so you can get off its line. A
##    second one comes from its own kit. After a big one it is spent: guns silent,
##    every hit worse (gun_heat.gd vent) for SPENT s. That is your opening.
##  * A captain who isn't beaten RUN_T s into the last phase jumps out (away):
##    an outlaw to the hideout. Engines shot off slow that down.
##  * A fleet battle's flagship has its pylons for a shield (battle_goals.gd) and
##    starts at the guns once they are down.
##
## Name, bar and parts on the screen: ui/boss_bar.gd.

const CLASSES := ["gunship", "corvette", "frigate", "destroyer", "cruiser", "battleship", "carrier", "dreadnought"]
const SHIELD := 0
const GUNS := 1
const ENGINES := 2
const END := [0.72, 0.32, 0.0]
const KIND := ["shields", "weapons", "engines"]
const BIG := ["broadside", "lance", "ram"]
const BIG_SMALL := ["rockets", "lance", "ram"]      # a gunship or corvette has no broadside
const WIND := {"broadside": 1.5, "lance": 2.0, "ram": 1.3, "rockets": 0.9}
const SWING := {"small": 3.0, "light": 2.4, "medium": 2.0, "heavy": 1.6, "capital": 1.2}      # rad/s while it winds up
const NEVER := ["overcharge", "cloak", "dash", "hook"]      # a hook pulls you straight into its hull
const EVERY := [8.5, 8.0, 6.5]                # s between big ones, by phase
const SECOND := [13.0, 12.0, 11.0]
const TOUGH := {"gunship": 11.0, "corvette": 9.0, "frigate": 7.0, "destroyer": 4.6, "cruiser": 2.3, "battleship": 1.2, "carrier": 1.2, "dreadnought": 1.0}
const EMITTER_SH := 0.5                       # what the emitter takes: shares of its shields and hull
const EMITTER_HP := 0.25
const OTHER := 0.3                            # of a shot that strikes the shield anywhere else
const EMP_K := 2.0
const STAGGER := 2.6
const SPENT := 1.8
const LOCK := 0.6                            # s before it fires that its aim stands still
const CAP := 0.18                             # the most one attack takes: this share of your hull and shields
const FIRE := 0.7                             # its ordinary rounds: the fight is long
const RAMMED := 0.04                          # of its hull, when you fly into it
const RUN_T := 45.0
const RUN_WARN := 12.0
const SEEN_R := 900.0

var g
var stats := {"begun": 0, "turns": 0, "beaten": 0, "fled": 0}

func _init(game):
	g = game

# --------------------------------------------------------------------- who

func is_boss(s: Dictionary) -> bool:
	if str(s.get("fac", "")) == "you" or s.has("deep") or not str(s.get("cls", "")) in CLASSES:
		return false
	return s.has("outlaw_id") or int(s.get("bounty", -1)) >= 0 or s.get("cmdr", false)

## Is this ship in its boss fight?
func on(s: Dictionary) -> bool:
	return s.has("bf") and not s.get("disabled", false)

func phase(s: Dictionary) -> int:
	return int(s.bf.ph)

## The kind of part this phase is about, "" for a ship without any.
func wants(s: Dictionary) -> String:
	return KIND[phase(s)] if on(s) and g.fparts.has(s) else ""

func begin(s: Dictionary):
	var flag: bool = s.get("cmdr", false)
	if not flag:
		var share := clampf(float(s.hp) / maxf(1.0, maxf(float(s.get("max_hp", 0.0)), g.combat.hp_cap(s))), 0.05, 1.0)
		if not s.has("max_hp") and float(s.hp) > g.combat.hp_cap(s):
			share = 1.0
		s.tough = maxf(float(s.get("tough", 1.0)), float(TOUGH[str(s.cls)]))
		s.hp = g.combat.hp_cap(s) * share
		s.max_hp = g.combat.hp_cap(s)
	s.bf = {"ph": GUNS if flag else SHIELD, "t": 0.0}
	stats.begun = int(stats.begun) + 1
	# one that got away hurt goes on where it was
	while phase(s) < ENGINES and float(s.hp) < g.combat.hp_cap(s) * float(END[phase(s)]) - 0.5:
		s.bf.ph = phase(s) + 1
	if phase(s) > SHIELD and not flag:
		_drop_shield(s, false)
	if phase(s) == SHIELD:
		s.sh = g.combat.sh_cap(s)
	g.foeab.cds.erase(int(s.id))

## Ready to fight you: engaged, near, and a flagship's pylons down.
func _due(s: Dictionary) -> bool:
	if s.get("disabled", false) or not is_boss(s) or not g.combat.foe_of_player(s) or (s.p as Vector2).distance_to(g.S.player) > SEEN_R:
		return false
	if s.get("cmdr", false):
		var d: Dictionary = g.battle.cur.get("bt", {}).get("duel", {})
		return g.battle.live(g.battle.cur) and not d.is_empty() and int(d.left.get(str(s.ev_side), 0)) <= 0
	return str(s.get("state", "")) == "engage"

# ----------------------------------------------------------------- your hits

## A hit of yours of amt on part kind `part`: what of it goes on to the hull.
func struck(s: Dictionary, amt: float, part: String) -> float:
	if not on(s) or phase(s) != SHIELD or not g.fparts.has(s):
		return amt
	_strain(s, amt * (1.0 if part == "shields" else OTHER) * (EMP_K if g.abilities.emp_locked(s) else 1.0))
	return 0.0

## The part a hit may wear: engines not before their time.
func wears(s: Dictionary, part: String) -> String:
	return "" if part == "engines" and on(s) and phase(s) != ENGINES else part

func emitter(s: Dictionary) -> int:
	var d: Array = g.fparts.defs(s)
	for i in range(d.size()):
		if str(d[i].k) == "shields":
			return i
	return -1

func _strain(s: Dictionary, amt: float):
	var i := emitter(s)
	if i < 0:
		return
	var b: Array = g.fparts.bits(s)
	b[i] = maxf(0.0001, float(b[i]) - amt / maxf(1.0, g.combat.sh_cap(s) * EMITTER_SH + g.combat.hp_cap(s) * EMITTER_HP))
	_sub(s).shields = float(b[i])
	s.calm = 0.0
	s.hp = minf(float(s.hp), g.combat.hp_cap(s) * lerpf(float(END[SHIELD]), 1.0, float(b[i])))
	if float(b[i]) <= 0.001:
		_turn(s)

func _sub(s: Dictionary) -> Dictionary:
	if not s.has("sub"):
		s.sub = {"engines": 1.0, "weapons": 1.0, "shields": 1.0}
	return s.sub

## Anybody's hit: no further than the end of this phase.
func floor_hit(s: Dictionary, amt: float) -> float:
	if not on(s):
		return amt
	return clampf(amt, 0.0, maxf(0.0, float(s.hp) - g.combat.hp_cap(s) * float(END[phase(s)]))) if phase(s) < ENGINES else amt

# ------------------------------------------------------------------- phases

func _drop_shield(s: Dictionary, seen := true):
	s.sh = 0.0
	if not g.fparts.has(s):
		return
	var i := emitter(s)
	var b: Array = g.fparts.bits(s)
	var there := float(b[i]) > 0.0
	b[i] = 0.0
	_sub(s).shields = 0.0
	if seen and there:
		g.fparts._off(s, i)

func _turn(s: Dictionary):
	var was := phase(s)
	s.hp = minf(float(s.hp), g.combat.hp_cap(s) * float(END[was]))
	if was == SHIELD:
		_drop_shield(s)
	s.bf.ph = was + 1
	s.bf.t = 0.0
	stats.turns = int(stats.turns) + 1
	var fe = g.foeab
	var id := int(s.id)
	fe.winding.erase(id)
	fe.ram.erase(id)
	fe.therm.erase(id)
	fe.cds.erase(id)
	g.gheat.vent(s, STAGGER)
	if g.smoke:
		return
	var h: Vector2 = g.dogfight.half(s)
	for k in range(4):
		var at: Vector2 = (s.p as Vector2) + (Vector2(lerpf(-0.75, 0.75, k / 3.0), 0.35 * (1 if k % 2 else -1)) * h).rotated(float(s.a))
		g.blasts.add(at, h.y * 0.5, 0.0, 10.0)
	g.blasts.shock(s.p, h.x * 2.2)
	g.shake(5.0)
	g.audio.play("explode", s.p)

func step(wi: int, dt: float):
	for s in g.S.worlds[wi].get("warships", []):
		if not s.has("bf"):
			if _due(s):
				begin(s)
			continue
		if not on(s) or g.combat.flag_down():
			continue
		var ph := phase(s)
		if (s.p as Vector2).distance_to(g.S.player) < SEEN_R:
			s.bf.t = float(s.bf.t) + dt * (lerpf(0.4, 1.0, g.combat.esub(s, "engines")) if ph == ENGINES else 1.0)
		if ph == SHIELD and g.fparts.has(s):
			s.sh = g.combat.sh_cap(s) * maxf(0.12, g.combat.esub(s, "shields"))
		var at_end: bool = float(s.hp) <= g.combat.hp_cap(s) * float(END[ph]) + 0.5
		if ph < ENGINES and (at_end or g.fparts.has(s) and g.combat.esub(s, KIND[ph]) <= 0.0):
			_turn(s)
		elif ph == ENGINES and s.has("outlaw_id"):
			var left := RUN_T - float(s.bf.t)
			if left < RUN_WARN and not s.bf.get("warned", false):
				s.bf.warned = true
				g.combat.alert("%s is about to jump out: stop those engines" % name_of(s), Color("#ffd27a"))

## Has this outlaw had long enough to jump out? (careers/outlaws.gd)
func away(s: Dictionary) -> bool:
	if not on(s) or phase(s) != ENGINES or float(s.bf.t) < RUN_T:
		return false
	stats.fled = int(stats.fled) + 1
	return true

func name_of(s: Dictionary) -> String:
	if s.has("outlaw_id"):
		var o: Dictionary = g.outlaws.get_outlaw(int(s.outlaw_id))
		if not o.is_empty():
			return g.outlaws.title(o)
	if s.get("cmdr", false):
		return str(g.battle.commander(str(s.ev_side))) if s.has("ev_side") else "%s flagship" % str(g.factions.def(str(s.fac)).get("short", str(s.fac)))
	var j: Dictionary = g.merc.job(int(s.get("bounty", -1)))
	if not j.is_empty() and j.has("name"):
		return str(j.name)
	return str(s.get("wanted", "")) if str(s.get("wanted", "")) != "" else str(g.combat.cls(str(s.cls)).name)

# ------------------------------------------------------------------ attacks

func small(s: Dictionary) -> bool:
	return g.dogfight.size_of(s) in ["small", "light"]

func big(s: Dictionary) -> String:
	return (BIG_SMALL if small(s) else BIG)[phase(s)]

## What it attacks with in this phase: the big one, and one of its own kit.
func moves(s: Dictionary, kit: Array) -> Array:
	var out: Array = [big(s)]
	var rest: Array = kit.filter(func(k): return not k in BIG and not k in BIG_SMALL and not k in NEVER)
	if not rest.is_empty():
		out.append(rest[phase(s) % rest.size()])
	return out

## Seconds until it can do move k again, and before the first in a phase.
func cd(s: Dictionary, k: String) -> float:
	return float((EVERY if k == big(s) else SECOND)[phase(s)])

func first_cd(s: Dictionary, k: String) -> float:
	return STAGGER + 0.6 if k == big(s) else STAGGER + 5.0

func wind(s: Dictionary, k: String, usual: float) -> float:
	return float(WIND.get(k, usual)) if on(s) else usual

## In the middle of an attack on you: it does nothing else (fleet_battle.gd).
func busy(s: Dictionary) -> bool:
	return on(s) and (g.foeab.winding.has(int(s.id)) or g.foeab.ram.has(int(s.id)))

## Turning its nose towards `to` while it winds up.
func swing(s: Dictionary, to: float, dt: float) -> float:
	var r: float = float(SWING.get(g.dogfight.size_of(s), 2.0)) * dt
	var a := float(s.get("a", 0.0))
	return a + clampf(wrapf(to - a, -PI, PI), -r, r)

## A big attack is out: spent for a moment.
func spent(s: Dictionary, k: String):
	if on(s) and k == big(s):
		g.gheat.vent(s, SPENT)

## An attack of amt, held to what your ship can take.
func fair(s: Dictionary, amt: float) -> float:
	return minf(amt, (g.combat.flag_max() + g.pilot.shield_max()) * CAP) if on(s) else amt

## How hard its abilities hit: the guns shot off don't matter to them.
func force(s: Dictionary) -> float:
	var w: float = g.combat.esub_guns(s)
	if w > 0.0:
		return g.combat.dps(s) / w
	s.sub.weapons = 1.0
	var d: float = g.combat.dps(s)
	s.sub.weapons = 0.0
	return d

# -------------------------------------------------------------------- looks

## The shield you have to get through (ability_fx.gd), fainter as the emitter goes.
func shell_of(s: Dictionary) -> float:
	if not on(s) or phase(s) != SHIELD or not g.fparts.has(s):
		return 0.0
	return lerpf(0.35, 0.95, g.combat.esub(s, "shields"))

## The boss you are fighting, or {}.
func now() -> Dictionary:
	var best: Dictionary = {}
	var bd := SEEN_R
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if s.has("bf") and on(s):
			var d: float = (s.p as Vector2).distance_to(g.S.player)
			if d < bd:
				bd = d
				best = s
	return best
