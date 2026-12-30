extends RefCounted
## Mothership sieges: the great ships and war bases (motherships.gd) in a full
## siege, and what becomes of them. Reached as g.msiege; fleet_battle.gd steps
## it for the battle you are in.
##
##  * In a full siege each side's mothership jumps in when it is within HOPS
##    lanes of the fight, in place of that side's titan (titans.gd). At a system
##    with a war base the base is what is fought over (base_here()): the battle
##    is laid out beside it, and it can be broken though the home system holds.
##  * They lie broadside on, one on each flank. You can dock at your own side's
##    throughout. Theirs is taken apart: three shield projectors, then the three
##    reactor vents under them. Its six batteries are optional, and quieter once
##    gone.
##  * It is lost when its vents are gone or its fleet breaks (stand()): shields
##    fail, alarms sound, and CRIT_T later it breaks up. With you aboard you have
##    ABOARD_T to reach your ship and launch, or a pod throws you clear, with
##    your ship. The fight goes on while you walk its decks (aboard()).
##  * Lost for good (motherships.gd lose()): its docks and work are gone and its
##    faction fights weaker until it has built the next. Only a battle you are
##    at can kill one.
##
## State on the event: e.bt.giants = {side: {id, g: [6 flags], s: [3], v: [3],
## mine: parts you had a hand in, crit: seconds since it began to fail (-1: no),
## t: seconds it has, dead, from: the system it came from, in: s since it came}}.
## Parts are warships with a `goal` ("mgun", "mshd", "mvent") and a `slot`. Their
## places come from the models' json, key "siege" (art/voxel/pipeline/
## mother_wrecks.py, which also builds the broken hulls).
##
## A story starts one with begin(); g.bus mothership_lost and siege_over say
## how it went.

const Blasts := preload("res://src/art/blasts.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Energy := preload("res://src/art/energy.gd")

const PARTS := ["mgun", "mshd", "mvent"]
const KEY := {"mgun": "g", "mshd": "s", "mvent": "v"}
const SEAT := {"mgun": "guns", "mshd": "shields", "mvent": "vents"}
const COUNT := {"g": 6, "s": 3, "v": 3}
const WHAT := {"mgun": "Mothership battery destroyed", "mshd": "Shield projector down", "mvent": "Reactor vent destroyed"}
const HOPS := 2                        # lanes a mothership comes to a siege
const ASIDE := 1180.0                  # its middle, off the line between the fleets
const AHEAD := 280.0                   # and towards its own side of the field
const OLD_FIELD := Vector2(-2800.0, -600.0)      # battles in saves from before battlefields.gd
const UP := Vector2(0, -620)           # a siege with giants is fought this far off the usual field, clear of the belt
const ROOM := 2700.0                   # extra flight space beyond a war base under siege
const TOUGH := {"mgun": 0.15, "mshd": 0.2, "mvent": 0.24}      # of a line ship's
const LINE_K := 0.13
const LAST_K := 1.7               # shield projectors in the last battle of a story (war_finale.gd)
const PART_W := {"mgun": 2.0, "mshd": 4.0, "mvent": 5.0}       # ship weight a part takes off its side
const PAY := {"mgun": 0.25, "mshd": 0.4, "mvent": 0.6, "giant": 3.5}   # minutes of tier pay
const MERIT := {"mgun": 2.0, "mshd": 4.0, "mvent": 5.0, "giant": 25.0}
const CHARGE := {"mgun": 5.0, "mshd": 7.0, "mvent": 8.0, "giant": 35.0}

const ABOARD_T := 90.0
const CRIT_T := 45.0
const JUMP_T := 2.6
const SALVO := 7.5                     # between a giant's broadsides
const SHELL_R := 760.0                 # its batteries fire on you from here
const SHELL_V := 270.0
const SHELL_GAP := 2.4
const BLAST_R := 700.0                 # this near its hull when it goes, you are hurt
const BLAST_HIT := 0.35                # of your hull, never the last of it
const POD_T := 9.0
const CHUNKS := [[0, 1, 2], [3, 4, 5], [6, 7]]      # how a hull breaks
const BREAKS := [2, 3, 5, 6]
const SPARK_T := 0.55
const RATE := 1.0 / 560.0              # share of its opening strength a side loses a second while you are aboard
const THUD := [14.0, 30.0]             # between hits you feel aboard
const COL := Color("#ffd24a")
const RED := Color("#ff4a3a")

var g
var rng := RandomNumberGenerator.new()
var salvo_t := {}
var shell_t := 0.0
var sparks: Array = []                 # shells stopped by a shield: {p, a, t, side}
var pops := 0.0
var slow_t := 0.0
var leaving: Array = []                # jumping out: {m, p, t}
var thud_t := 18.0
var jolt := 0.0
var beep := 0
var zoom_was := -1.0
var see := Vector2.INF                 # the break-up the camera leans to from the pod

func _init(game):
	g = game
	rng.seed = 9393

func clear():
	rng.seed = 9393
	salvo_t.clear()
	sparks.clear()
	leaving.clear()
	slow_t = 0.0
	jolt = 0.0
	thud_t = 18.0
	zoom_was = -1.0
	see = Vector2.INF

# ---------------------------------------------------------------- who joins

func giants(e: Dictionary) -> Dictionary:
	return e.bt.get("giants", {}) if e.has("bt") else {}

func has(e: Dictionary, side: String) -> bool:
	return giants(e).has(side)

func alive(e: Dictionary, side: String) -> bool:
	return has(e, side) and not bool(giants(e)[side].dead)

## Failing, and not gone yet.
func failing(e: Dictionary, side: String) -> bool:
	return alive(e, side) and float(giants(e)[side].crit) >= 0.0

## One is failing, or breaking up, where you are.
func breaking(wi: int) -> bool:
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or int(e.wi) != wi:
		return false
	for side in giants(e):
		if failing(e, side):
			return true
	return false

## The battle a mothership or war base is in: [event, side], [] for none.
func fight(id: String) -> Array:
	if g.get("gevents") == null:
		return []
	for e in g.gevents.live():
		var gs := giants(e)
		for side in gs:
			if str(gs[side].id) == id and not bool(gs[side].dead):
				return [e, side]
	return []

## The defenders' standing war base, when this battle is over its system.
func base_here(e: Dictionary) -> Dictionary:
	if e.has("arc") or e.has("story") or not bool(e.get("siege", true)) or not bool(e.get("giants", true)):
		return {}
	return base_at(int(e.si), int(e.wi), str(e.def))

func base_at(si: int, wi: int, f: String) -> Dictionary:
	if not f in g.mothers.FLEETS or wi != int(g.universe.station_planet(si)):
		return {}
	var b: Dictionary = g.mothers.by_id("base:" + f)
	return b if not b.is_empty() and int(b.si) == si else {}

func hops(a: int, b: int) -> int:
	if a == b:
		return 0
	var seen := {a: 0}
	var q: Array = [a]
	while not q.is_empty():
		var u: int = q.pop_front()
		for j in g.db.systems[u].lanes:
			if not seen.has(int(j)):
				seen[int(j)] = int(seen[u]) + 1
				if int(j) == b:
					return seen[int(j)]
				q.append(int(j))
	return 99

## Which giant a side would bring ({}: none in reach). e.giants true brings
## the motherships from anywhere, false keeps them all out of it.
func pick(e: Dictionary, side: String) -> Dictionary:
	if not side in g.mothers.FLEETS or not bool(e.get("giants", true)):
		return {}
	if side == str(e.def):
		var b := base_here(e)
		if not b.is_empty():
			return b
	var m: Dictionary = g.mothers.by_id("ship:" + side)
	if m.is_empty():
		return {}
	var f := fight(str(m.id))
	if not f.is_empty() and int(f[0].id) != int(e.id):
		return {}
	return m if e.has("giants") or hops(int(m.si), int(e.si)) <= HOPS else {}

## The fleets have formed up (fleet_battle.muster).
func join(e: Dictionary):
	if e.bt.has("giants"):
		g.mothers.near_wi = -1
		return
	e.bt.giants = {}
	if not g.titans.big(e):
		return
	for side in [str(e.att), str(e.def)]:
		var m := pick(e, side)
		if m.is_empty():
			continue
		e.bt.giants[side] = {"id": str(m.id), "g": [1, 1, 1, 1, 1, 1], "s": [1, 1, 1], "v": [1, 1, 1], "mine": 0, "crit": -1.0, "t": CRIT_T,
			"dead": false, "from": int(m.si), "in": 0.0 if str(m.kind) == "ship" else JUMP_T}
		if str(m.kind) == "ship":
			g.mothers.station(side, int(e.si))
	g.mothers.near_wi = -1
	var names: Array = giants(e).values().map(func(x): return g.mothers.name_of(str(x.id)))
	if not names.is_empty() and not g.smoke:
		g.notify("%s in the line of battle" % (" and ".join(names) + (" are" if names.size() > 1 else " is")), COL)

## A story's battle between two motherships (or against a war base, with
## opts.base): it waits for you at planet wi and you fight for `ally`. opts:
## {tag: comes back in g.bus siege_over, str_a, str_d, ally}. A lost
## mothership is put back first, so the story can always be told.
func begin(wi: int, att: String, def: String, opts := {}) -> Dictionary:
	for f in [att, def]:
		g.mothers.restore("ship:" + f)
	var e: Dictionary = g.gevents.open_arc(wi, float(opts.get("str_a", 130.0)), float(opts.get("str_d", 125.0)), att, def)
	e.siege = true
	e.giants = true
	e.tag = str(opts.get("tag", ""))
	e.ally = str(opts.get("ally", def))
	e.foe = att if str(e.ally) == def else def
	return e

## What the board says about a battle's giants, before it is fought.
func note(e: Dictionary) -> String:
	if not g.titans.big(e):
		return ""
	var out: Array = []
	for side in [str(e.att), str(e.def)]:
		var gs := giants(e)
		var id := str(gs[side].id) if gs.has(side) else str(pick(e, side).get("id", ""))
		if id != "" and (not gs.has(side) or not bool(gs[side].dead)):
			out.append("%s fights for the %s" % [g.mothers.name_of(id), g.gevents.fac_short(side)])
	return "" if out.is_empty() else " " + ". ".join(out) + ". The side that loses, loses it for good."

# ------------------------------------------------------------------- where

## Which flank the attackers' giant takes: 1 north, -1 south (at a war base,
## which has the belt on its north side).
func flank(e: Dictionary) -> float:
	return -1.0 if _base_side(e) != "" else 1.0

func _base_side(e: Dictionary) -> String:
	if giants(e).has(str(e.def)):
		return str(e.def) if str(giants(e)[str(e.def)].id).begins_with("base:") else ""
	return "" if e.has("bt") or base_here(e).is_empty() else str(e.def)

## The middle of a battle's field.
func field(e: Dictionary) -> Vector2:
	if _base_side(e) != "":
		return base_field(int(e.wi))
	return (e.get("spot", OLD_FIELD) as Vector2) + (UP if not giants(e).is_empty() else Vector2.ZERO)

func base_field(wi: int) -> Vector2:
	return (g.mothers.pos(wi, "base") as Vector2) + Vector2(0, ASIDE)

## Where the line will be at a system before the battle is on.
func field_at(wi: int) -> Vector2:
	var si: int = g.db.system_of(wi)
	return g.bfields.spot(wi, g.bfields.fought(si)) if base_at(si, wi, str(g.galaxy.owner(si))).is_empty() else base_field(wi)

func place(e: Dictionary, side: String) -> Vector2:
	if str(giants(e)[side].id).begins_with("base:"):
		return g.mothers.pos(int(e.wi), "base")
	var sg: float = g.battle.sgn(e, side)
	return field(e) + Vector2(-sg * AHEAD, -sg * flank(e) * ASIDE)

## Room to fly round a battle out past the belt (ship.border()).
func margin(wi: int) -> float:
	var e: Dictionary = g.battle.cur
	return ROOM if g.battle.live(e) and int(e.wi) == wi else 0.0

func layout(e: Dictionary, side: String) -> Dictionary:
	return g.mothers.layout(g.mothers.model_of(str(giants(e)[side].id)))

func seat(e: Dictionary, side: String, goal: String, i: int) -> Vector2:
	var q: Array = layout(e, side).siege[SEAT[goal]][i]
	return place(e, side) + Vector2(q[0], q[1])

func near_hull(e: Dictionary, side: String, p: Vector2) -> float:
	return _off_hull(place(e, side), p)

func _off_hull(c: Vector2, p: Vector2) -> float:
	var ax := Vector2(1150.0, 0.0)
	return maxf(0.0, Geometry2D.get_closest_point_to_segment(p, c - ax, c + ax).distance_to(p) - 330.0)

func parts(e: Dictionary, side: String) -> Array:
	return g.bgoals.all(e).filter(func(s): return str(s.get("goal", "")) in PARTS and str(s.ev_side) == side)

func left(e: Dictionary, side: String, k: String) -> int:
	var n := 0
	for x in giants(e)[side][k]:
		n += int(x)
	return n

## A new fighter comes out of a mothership's harbour (INF: not from here).
func launch(e: Dictionary, side: String) -> Vector2:
	if not alive(e, side) or failing(e, side) or rng.randf() < 0.4:
		return Vector2.INF
	var h: Dictionary = layout(e, side).harbour
	return place(e, side) + Vector2(h.mouth[0], h.mouth[1])

# ---------------------------------------------------------------- stepping

## Every frame of a live battle, over or not (fleet_battle.step).
func step(e: Dictionary, dt: float):
	for m in leaving:
		m.t = float(m.t) + dt
	leaving = leaving.filter(func(m): return float(m.t) < JUMP_T)
	for m in sparks:
		m.t = float(m.t) + dt
	sparks = sparks.filter(func(m): return float(m.t) < SPARK_T)
	for side in giants(e):
		var s: Dictionary = giants(e)[side]
		if bool(s.dead):
			continue
		s["in"] = float(s["in"]) + dt
		if float(s.crit) >= 0.0:
			s.crit = float(s.crit) + dt
			_burning(e, side, dt)
			if float(s.crit) >= float(s.t):
				kill(e, side)
			continue
		if str(e.bt.over) != "" or float(s["in"]) < JUMP_T:
			continue
		_seat_parts(e, side)
		_broadside(e, side, dt)
	if e.joined and str(e.bt.over) == "" and alive(e, str(e.foe)) and not failing(e, str(e.foe)):
		_shell(e, dt)

func _seat_parts(e: Dictionary, side: String):
	var s: Dictionary = giants(e)[side]
	var have := {}
	for p in parts(e, side):
		have[str(p.goal) + str(int(p.slot))] = p
	var f: String = g.titans.fleet(side)
	for goal in PARTS:
		if goal == "mvent" and (left(e, side, "s") > 0 or g.wfinale.spares(e, side)):
			continue               # under armour until the shields are down
		var flags: Array = s[KEY[goal]]
		for i in range(flags.size()):
			if int(flags[i]) == 0:
				continue
			var p: Dictionary = have.get(goal + str(i), {})
			if p.is_empty():
				p = g.bgoals._spawn(e, side, g.bgoals.PYLON_CLS, goal, 2, float(TOUGH[goal]) * (LAST_K if e.has("last") and goal == "mshd" else 1.0))
				p.slot = i
				p.hit_as = "heavy" if goal == "mgun" else "capital"
				p.model = {"mgun": "vx_tpart_%s_gun", "mshd": "vx_war_pylon_%s", "mvent": "vx_tpart_%s_core"}[goal] % f
				p.sc = {"mgun": 1.35, "mshd": 1.7, "mvent": 1.0}[goal]
				p.a = _aim(e, side, seat(e, side, goal, i)) if goal == "mgun" else 0.0
			p.p = seat(e, side, goal, i)

func _aim(e: Dictionary, side: String, from: Vector2) -> float:
	return (_target(e, side, from) - from).angle()

## What a battery shoots at across the field: the other giant, or their titan.
func _target(e: Dictionary, side: String, from: Vector2) -> Vector2:
	var foe: String = g.battle.other(e, side)
	if alive(e, foe):
		return Vector2(from.x * 0.5 + place(e, foe).x * 0.5, place(e, foe).y)
	if g.titans.alive(e, foe):
		return g.titans.pos(e, foe)
	return e.p - g.battle.OUT * g.battle.sgn(e, side) * 400.0

## A part's frame (battle_goals.ai): only the batteries have anything to do.
func ai(e: Dictionary, s: Dictionary, dt: float):
	if str(s.goal) != "mgun":
		s.tid = -1
		if str(s.goal) == "mshd":
			s.a = float(g.time) * 0.3 + int(s.slot) * 2.0
		return
	var side := str(s.ev_side)
	var me: Vector2 = g.S.player
	var want := _aim(e, side, s.p)
	if side == str(e.foe) and e.joined and me.distance_to(s.p) < SHELL_R and not g.combat.flag_down():
		want = (me - (s.p as Vector2)).angle()
	s.a = float(s.a) + clampf(wrapf(want - float(s.a), -PI, PI), -0.8 * dt, 0.8 * dt)
	var t: Dictionary = g.combat.find(g.world(), int(s.tid))
	if g.combat.needs_target(s, t, dt):
		s.tid = int(g.combat.nearest_enemy(g.world(), s, s.p, g.combat.reach(s)).get("id", -1))

func _muzzle(s: Dictionary) -> Vector2:
	return (s.p as Vector2) + Vector2.from_angle(float(s.a)) * 86.0

## All its guns at once, at the other one: only to look at, the parts wear
## down by the line's guns.
func _broadside(e: Dictionary, side: String, dt: float):
	salvo_t[side] = float(salvo_t.get(side, rng.randf_range(2.0, 5.0))) - dt
	if float(salvo_t[side]) > 0.0 or g.smoke:
		return
	salvo_t[side] = SALVO * rng.randf_range(0.8, 1.2)
	var foe: String = g.battle.other(e, side)
	var there := alive(e, foe)
	if not there and not g.titans.alive(e, foe):
		return
	var n := 0
	for s in parts(e, side):
		if str(s.goal) != "mgun" or absf(wrapf(_aim(e, side, s.p) - float(s.a), -PI, PI)) > 0.5:
			continue
		for k in range(2):
			var a := _muzzle(s) + Vector2.from_angle(float(s.a) + PI * 0.5) * (k * 26.0 - 13.0)
			var b: Vector2
			if there:
				b = place(e, foe) + Vector2(rng.randf_range(-1150.0, 1150.0), rng.randf_range(-230.0, 230.0))
			else:
				b = g.titans.on(e, foe, Vector2(rng.randf_range(-520.0, 460.0), rng.randf_range(-60.0, 60.0)))
			g.titans.shots.append({"a": a, "b": b, "t": -0.16 * n - 0.07 * k, "dur": a.distance_to(b) / 760.0, "side": side, "at_you": false, "big": true, "on": foe})
		n += 1
	if n > 0:
		g.audio.play("sw_capital", place(e, side), 1.0)

## A shell of a broadside lands (titans._step_shots).
func landed(e: Dictionary, m: Dictionary):
	var foe := str(m.get("on", ""))
	if not alive(e, foe):
		return
	if not failing(e, foe) and left(e, foe, "s") > 0:
		sparks.append({"p": m.b, "a": ((m.a as Vector2) - (m.b as Vector2)).angle(), "t": 0.0, "side": foe})

func _shell(e: Dictionary, dt: float):
	shell_t -= dt
	var me: Vector2 = g.S.player
	if shell_t > 0.0 or g.combat.flag_down() or g.battle.in_safe(e) or g.battle.running() or g.battle.pod_on():
		return
	if g.get("abilities") != null and g.abilities.cloaked():
		return
	for s in parts(e, str(e.foe)):
		var d: float = me.distance_to(s.p)
		if str(s.goal) != "mgun" or d > SHELL_R or d < 80.0:
			continue
		var b: Vector2 = me + (g.S.velocity as Vector2) * minf(d / SHELL_V, 1.7) * 0.75
		if absf(wrapf((b - (s.p as Vector2)).angle() - float(s.a), -PI, PI)) > 0.6:
			continue
		shell_t = SHELL_GAP
		var a := _muzzle(s)
		g.titans.shots.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.7, a.distance_to(b) / SHELL_V), "side": str(e.foe), "at_you": true})
		if not g.smoke:
			g.audio.play("sw_capital", s.p, -2.0)
		return

# --------------------------------------------------------------- the parts

## What of a hit gets through to a part (battle_goals.guard): the line's guns
## never finish a reactor, and nothing more is needed on one that is failing.
func guard(s: Dictionary, yours: bool) -> float:
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or failing(e, str(s.ev_side)):
		return 0.0
	return 0.0 if str(s.goal) == "mvent" and not yours else 1.0

## A part is gone (galaxy_events, on ship_destroyed).
func on_down(e: Dictionary, side: String, goal: String, yours: bool, assist: bool, at: Vector2):
	if not alive(e, side) or failing(e, side):
		return
	var s: Dictionary = giants(e)[side]
	var flags: Array = s[KEY[goal]]
	var best := -1
	for i in range(flags.size()):
		if int(flags[i]) == 1 and (best < 0 or seat(e, side, goal, i).distance_to(at) < seat(e, side, goal, best).distance_to(at)):
			best = i
	if best < 0:
		return
	flags[best] = 0
	g.battle.set_strength(e, side, g.battle.strength(e, side) - float(PART_W[goal]) * float(e.bt.u[side]))
	if not g.smoke:
		g.blasts.add(at, 76.0, 1.3, 24.0)
		g.blasts.shock(at, 260.0)
		g.blasts.scraps(at, 50.0, 18)
	var theirs: bool = e.joined and side == str(e.foe)
	if theirs and (yours or assist):
		s.mine = int(s.mine) + 1
		_reward(e, goal, 1.0 if yours else 0.5, WHAT[goal])
	if goal == "mshd" and left(e, side, "s") == 0:
		var nm: String = g.mothers.name_of(str(s.id))
		if g.wfinale.spares(e, side):
			g.bgoals._say("%s'S SHIELDS ARE DOWN" % nm.to_upper(), "Its harbour mouth is open: fly in")
		elif theirs:
			g.bgoals._say("%s'S SHIELDS ARE DOWN" % nm.to_upper(), "Its reactor vents are open: destroy all three")
		else:
			g.notify("%s's shields are down" % nm, Color("#ff8a4a"))
	elif goal == "mvent" and left(e, side, "v") == 0:
		fail(e, side, yours)
		return
	g.battle.check(e)

func _reward(e: Dictionary, k: String, share: float, text: String):
	if k == "giant":
		e.goals = int(e.get("goals", 0)) + 1
	g.gevents.bank(e, roundf(g.merc.tier_pay(int(e.tier), float(PAY[k])) * share * g.wranks.pay_mult(str(e.ally))), text)
	g.wranks.add(str(e.ally), float(MERIT[k]) * share)
	g.ults.add(float(CHARGE[k]) * share)

# ----------------------------------------------------------- losing a giant

## A side is about to break (fleet_battle.rout). True: not yet, its giant goes
## first, or the other side's is going already.
func stand(e: Dictionary, side: String) -> bool:
	for x in giants(e):
		if failing(e, x):
			return true
	if not alive(e, side):
		return false
	fail(e, side, false)
	return true

## Shields gone, reactor running away: nothing stops it now.
func fail(e: Dictionary, side: String, _yours: bool):
	if not alive(e, side) or failing(e, side):
		return
	var s: Dictionary = giants(e)[side]
	var here: bool = on_deck() == str(s.id)
	s.crit = 0.0
	s.t = ABOARD_T if here else CRIT_T
	for p in parts(e, side):
		g.S.worlds[int(e.wi)].warships.erase(p)
	g.bgoals.drop(e)
	beep = int(s.t)
	var nm: String = g.mothers.name_of(str(s.id))
	if g.smoke:
		return
	var c := place(e, side)
	if here:
		jolt = 1.4
		g.audio.play("alert", Vector2.ZERO, 0.0)
		g.audio.play("break_big", Vector2.ZERO)
		g.comms.say(nm, "ALL DECKS", "Reactor containment is gone. Abandon ship! All hands to your berths, you have ninety seconds!", RED, true, true, "", _voice(e, side))
		return
	for i in range(3):
		var p := seat(e, side, "mvent", i)
		g.blasts.add(p, 90.0, 1.6, 30.0)
		g.blasts.shock(p, 380.0, 1.3)
	g.shake(10.0)
	g.audio.play("ship_break", c, 1.0)
	g.audio.play("alert", g.S.player, -4.0)
	var mine: bool = e.joined and side == str(e.ally)
	g.progress.show_banner("%s IS BREAKING UP" % nm.to_upper(), "Get clear of its hull: %d seconds" % int(s.t), RED if mine else COL, 5)

## While it burns: blasts run along the hull, faster towards the end.
func _burning(e: Dictionary, side: String, dt: float):
	if g.smoke:
		return
	var s: Dictionary = giants(e)[side]
	var k := clampf(float(s.crit) / float(s.t), 0.0, 1.0)
	pops -= dt
	if pops > 0.0:
		return
	pops = lerpf(0.7, 0.09, k * k)
	var p := place(e, side) + Vector2(rng.randf_range(-1280.0, 1280.0), rng.randf_range(-300.0, 300.0))
	if not g.drawer.visible(p, 200.0):
		return
	g.blasts.add(p, rng.randf_range(24.0, 60.0 + 40.0 * k), 0.0, 16.0)
	if rng.randf() < 0.35:
		g.audio.play("explode", p, -8.0)

## It breaks up. The rest of its fleet runs.
func kill(e: Dictionary, side: String, quiet := false):
	if not alive(e, side):
		return
	var s: Dictionary = giants(e)[side]
	var id := str(s.id)
	var nm: String = g.mothers.name_of(id)
	var c := place(e, side)
	var here := on_deck() == id
	var theirs: bool = e.joined and side == str(e.foe)
	for p in parts(e, side):
		g.S.worlds[int(e.wi)].warships.erase(p)
	s.dead = true
	g.mothers.lose(id, g.battle.other(e, side), int(e.wi), c)
	var foe: String = g.battle.other(e, side)
	g.news.report("you" if e.joined and not quiet else "territory", "%s of the %s was destroyed at %s. The %s will be weaker until they have built another" % [nm, g.gevents.fac_short(side), g.battle.place(e), g.gevents.fac_short(side)],
		[int(e.si)], {"hist": true, "mine": e.joined and not quiet, "fac": foe})
	g.bus.emit_event("mothership_lost", {"id": id, "name": nm, "fac": side, "by": foe, "wi": int(e.wi), "you": e.joined and side == str(e.foe), "tag": str(e.get("tag", ""))})
	if theirs and int(s.mine) > 0 and not quiet:
		e.flag = "giant"
		e.giant = nm
		_reward(e, "giant", 1.0 if int(s.mine) >= 3 else 0.4, "%s destroyed" % nm)
	if here:
		throw_clear(e, c)
	elif not quiet:
		_near_blast(c)
	if not g.smoke and not quiet:
		_spectacle(c, nm, side)
	g.battle.set_strength(e, side, minf(g.battle.strength(e, side), float(e.bt.s0[side]) * g.battle.BREAK * 0.9))
	if str(e.bt.over) == "" and not quiet:
		g.battle.rout(e, side)

func _spectacle(c: Vector2, nm: String, side: String):
	slow_t = 3.0
	for k in range(9):
		var p := c + Vector2((k - 4) * 300.0, rng.randf_range(-120.0, 120.0))
		g.blasts.add(p, rng.randf_range(120.0, 190.0), rng.randf_range(1.8, 2.8), 34.0)
		if k % 2 == 0:
			g.blasts.shock(p, 620.0, 2.0)
		g.blasts.scraps(p, 120.0, 14)
	g.blasts.shock(c, 1900.0, 3.4)
	g.shake(24.0)
	g.flash(Color("#fff0d0"), 0.9)
	g.audio.play("ship_break", c, 4.0)
	g.audio.score.sting("titan")
	g.audio.play("break_big", Vector2.ZERO)
	g.audio.play("explode", c, 4.0)
	g.progress.show_banner("%s IS GONE" % nm.to_upper(), "The %s will need a long time to build another" % g.gevents.fac_short(side), g.factions.color(side), 6)

## Too close when it went: hurt and pushed off, never killed.
func _near_blast(c: Vector2):
	var me: Vector2 = g.S.player
	var d := _off_hull(c, me)
	if d > BLAST_R or g.combat.flag_down() or (g.get("devmode") != null and g.devmode.god()):
		return
	var mx: float = g.combat.flag_max()
	var hp: float = g.combat.flag_hp()
	g.S.flag_hp = maxf(minf(hp, mx * 0.2), hp - mx * BLAST_HIT * (1.0 - d / BLAST_R))
	var out := me - Vector2(clampf(me.x, c.x - 1150.0, c.x + 1150.0), c.y)
	g.S.velocity = (g.S.velocity as Vector2) + (out.normalized() if out.length() > 1.0 else Vector2.DOWN) * 260.0
	g.notify("Caught in the blast", Color("#ff8a4a"))

## You left while one was going (fleet_battle.pause): it goes without you.
func on_pause(e: Dictionary):
	for side in giants(e):
		if failing(e, side):
			kill(e, side, true)

## The battle is over (galaxy_events.close): those that lived go home.
func on_close(e: Dictionary, win: String):
	on_pause(e)
	for side in giants(e):
		var s: Dictionary = giants(e)[side]
		if bool(s.dead):
			continue
		if str(s.id).begins_with("ship:"):
			if int(g.S.current) == int(e.wi) and not g.smoke:
				leaving.append({"m": g.mothers.by_id(str(s.id)), "p": place(e, side), "t": 0.0})
			if str(g.galaxy.owner(int(e.si))) != side:
				g.mothers.station(side, int(s.from))
	if e.has("tag"):
		g.bus.emit_event("siege_over", {"tag": str(e.tag), "win": win, "won": win == str(e.ally), "wi": int(e.wi), "ev": int(e.id)})
	g.mothers.near_wi = -1

# ------------------------------------------------------------- with you aboard

## The mothership or war base you are inside, hangar or decks ("" for none).
func on_deck() -> String:
	var ex = g.get("exchange")
	if ex == null or ex.node == null or not "opts" in ex.node:
		return ""
	return str(ex.node.opts.get("mother", ""))

## Seconds until the ship you are aboard goes (-1: it is sound).
func countdown() -> float:
	var f := fight(on_deck())
	if f.is_empty() or not failing(f[0], f[1]):
		return -1.0
	var s: Dictionary = giants(f[0])[f[1]]
	return maxf(0.0, float(s.t) - float(s.crit))

## The game outside stands still while you are docked, so the battle is worked
## out in the large here (exchange_dock._process).
func aboard(dt: float):
	jolt = maxf(0.0, jolt - dt)
	if on_deck() == "":
		return
	_mood()
	var f := fight(on_deck())
	if f.is_empty():
		return
	var e: Dictionary = f[0]
	var side: String = f[1]
	if not g.battle.live(e):
		return
	var b: Dictionary = e.bt
	b.t = float(b.t) + dt
	if failing(e, side):
		var s: Dictionary = giants(e)[side]
		s.crit = float(s.crit) + dt
		_alarm(float(s.t) - float(s.crit), dt)
		if float(s.crit) >= float(s.t) and g.exchange.tr.is_empty():
			kill(e, side)
		return
	_thuds(e, side, dt)
	if str(b.over) != "":
		b.end = float(b.end) - dt
		if float(b.end) <= 0.0:
			g.battle.finish(e)
		return
	var foe: String = g.battle.other(e, side)
	if failing(e, foe):
		var o: Dictionary = giants(e)[foe]
		o.crit = float(o.crit) + dt
		if float(o.crit) >= float(o.t):
			g.comms.say(g.mothers.name_of(str(giants(e)[side].id)), "BRIDGE", "%s is breaking up! They are finished!" % g.mothers.name_of(str(o.id)), COL, false, false, "", _voice(e, side))
			kill(e, foe, true)
			g.battle.rout(e, foe)
		return
	for x in [side, foe]:
		var o: String = g.battle.other(e, x)
		var odds := clampf(g.battle.frac(e, o) * float(b.n[o]) / maxf(1.0, g.battle.frac(e, x) * float(b.n[x])), 0.5, 1.8)
		g.battle.set_strength(e, x, g.battle.strength(e, x) - float(b.s0[x]) * RATE * odds * dt)
	g.battle.check(e)
	if str(b.over) == "" and float(b.t) > g.battle.LIVE_MAX:
		g.battle.rout(e, side if g.battle.frac(e, side) <= g.battle.frac(e, foe) else foe)

## The light aboard: a dip at every hit, red and beating once it is failing.
func _mood():
	var k := 1.0 - 0.35 * clampf(jolt, 0.0, 1.0)
	var c := Color(k, k, k)
	if countdown() >= 0.0:
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		c = Color(0.95, 0.42, 0.36) * (0.62 + 0.38 * beat) * k
		c.a = 1.0
	var w = g.exchange.node.get("world")      # the decks, not the HUD over them
	if w is CanvasItem:
		w.modulate = c

## Hits on the hull: you feel them, and it loses parts.
func _thuds(e: Dictionary, side: String, dt: float):
	thud_t -= dt
	if thud_t > 0.0 or str(e.bt.over) != "":
		return
	thud_t = rng.randf_range(THUD[0], THUD[1])
	jolt = 0.7
	if not g.smoke:
		g.audio.play("explode", Vector2.ZERO, -5.0)
	var k: String = ["g", "g", "s"][rng.randi() % 3]
	var flags: Array = giants(e)[side][k]
	var i := rng.randi() % flags.size()
	if int(flags[i]) == 1 and rng.randf() < 0.45:
		flags[i] = 0
		g.comms.say(g.mothers.name_of(str(giants(e)[side].id)), "DAMAGE CONTROL", "Battery out! Seal that deck." if k == "g" else "We have lost a shield projector!", Color("#ff8a4a"), true, false, "", _voice(e, side))

## Whoever speaks for her on the radio.
func _voice(e: Dictionary, side: String) -> Dictionary:
	return Portrait.officer(side, g.mothers.name_of(str(giants(e)[side].id)))

func _alarm(t: float, _dt: float):
	var n := ceili(t)
	if n == beep:
		return
	beep = n
	if g.smoke:
		return
	if n % 2 == 0 or n <= 10:
		g.audio.play("alert", Vector2.ZERO, -9.0)
	if n % 7 == 0 or n <= 12:
		jolt = 0.6 if n > 12 else 0.9
		g.audio.play("explode", Vector2.ZERO, -6.0)
	if n == 45:
		g.comms.say("Damage control", "ALL DECKS", "Forty-five seconds. If you are not at your berth, run!", RED, true, true)
	elif n == 15:
		g.comms.say("Damage control", "ALL DECKS", "Fifteen seconds! The pods are going!", RED, true, true)

## Out of time: a pod throws you clear and your ship is towed out with you.
func throw_clear(e: Dictionary, c: Vector2):
	var ex = g.exchange
	ex.tr = {}
	ex._unmount()
	var from: Vector2 = g.S.player
	var to: Vector2 = field(e) + Vector2(1500.0 if from.x > c.x else -1500.0, 0.0)
	if g.battle.live(e) and e.joined:
		to = g.battle.safe_pos(e)
	g.S.velocity = Vector2.ZERO
	g.S.relaunch = 0.1
	g.battle.pod = {"t": 0.0, "dur": POD_T, "from": from, "to": to, "a": 0.0, "home": false, "who": "", "lost": "", "clear": true}
	see = c
	g.combat.alert("An escape pod has thrown you clear. Your ship is under tow", Color("#ff8a4a"))
	if not g.smoke:
		zoom_was = float(g.zoom_target)
		g.zoom_target = 0.34
		g.zoom = 0.5

## The pod has stopped (fleet_battle.step_pod): you are at your own helm.
func picked_up():
	g.S.relaunch = 0.0
	g.S.velocity = Vector2.ZERO
	see = Vector2.INF
	if zoom_was > 0.0:
		g.zoom_target = zoom_was
	zoom_was = -1.0
	g.notify("You are back in your own ship", Color("#8fe07a"))

## The game runs slower as one goes (game.gd).
func time_scale(dt: float) -> float:
	if slow_t <= 0.0:
		return 1.0
	slow_t -= dt
	return lerpf(1.0, 0.3, clampf(slow_t / 0.8, 0.0, 1.0))

func look() -> Vector2:
	if see == Vector2.INF or g.S.is_empty() or not g.battle.pod_on():
		return Vector2.ZERO
	return (see - (g.S.player as Vector2)) * 0.5

# ------------------------------------------------------------------ on screen

## The objective line (battle_goals.hud): {} for none.
func hud(e: Dictionary) -> Dictionary:
	for side in giants(e):
		if failing(e, side):
			var s: Dictionary = giants(e)[side]
			var t := maxf(0.0, float(s.t) - float(s.crit))
			var near := near_hull(e, side, g.S.player) < BLAST_R
			var own: Dictionary = g.wfinale.hud(e)
			if not own.is_empty():
				return own
			return {"text": "%s IS BREAKING UP" % g.mothers.name_of(str(s.id)).to_upper(), "sub": ("GET CLEAR  ·  %d s" if near else "It goes in %d s  ·  you are clear") % ceili(t), "f": t / float(s.t)}
	var foe := str(e.foe)
	if not alive(e, foe):
		return {}
	if g.wfinale.spares(e, foe) and left(e, foe, "s") == 0:
		return g.wfinale.hud(e)
	var nm: String = g.mothers.name_of(str(giants(e)[foe].id)).to_upper()
	var sh := left(e, foe, "s")
	if sh > 0:
		return {"text": "BREAK %s'S SHIELDS" % nm, "sub": "%d of 3 projectors  ·  %d of 6 batteries still up" % [sh, left(e, foe, "g")], "f": sh / 3.0}
	var v := left(e, foe, "v")
	return {"text": "DESTROY THE REACTOR VENTS", "sub": "%d of 3 left on %s" % [v, nm.capitalize()], "f": v / 3.0}

## How far a mothership still is from its place as it jumps in (motherships
## draws it), and out.
func slide(m: Dictionary) -> float:
	var f := fight(str(m.id))
	if f.is_empty():
		return 0.0
	var k := clampf(float(giants(f[0])[f[1]]["in"]) / JUMP_T, 0.0, 1.0)
	return -7000.0 * pow(1.0 - k, 4.0)

## Over the hull: shields, burnt-out seats, fires and, at the end, the pods.
func draw_giant(v, m: Dictionary, c: Vector2):
	var f := fight(str(m.id))
	if f.is_empty():
		return
	var e: Dictionary = f[0]
	var side: String = f[1]
	var s: Dictionary = giants(e)[side]
	var l: Dictionary = g.mothers.layout(str(m.model))
	var t := float(g.time)
	var fl: String = g.titans.fleet(side)
	var glow: Color = g.combat_view.glow(side)
	var bad := float(s.crit) >= 0.0
	var k := clampf(float(s.crit) / float(s.t), 0.0, 1.0) if bad else 0.0
	for goal in PARTS:
		var flags: Array = s[KEY[goal]]
		for i in range(flags.size()):
			var q: Array = l.siege[SEAT[goal]][i]
			var p := c + Vector2(q[0], q[1])
			if not g.drawer.visible(p, 460.0):
				continue
			if int(flags[i]) == 1 and not bad:
				if goal == "mshd":
					Energy.shell(v, p, 112.0 + 5.0 * sin(t * 2.0 + i), v.energy(glow), t + i, 40.0, -7.0e5 + p.y)
					v.add_light(p, 60.0, 420.0, glow, 1.3 + 0.2 * sin(t * 2.0 + i))
				elif goal == "mvent" and left(e, side, "s") > 0:
					v.put("vx_tpart_%s_core" % fl, p, 0.0, 0.8, Color(0, 0, 0, 1), 0.0, -8.0e5 + p.y)
				continue
			if goal != "mshd":
				v.put("vx_tpart_%s_%s_x" % [fl, "gun" if goal == "mgun" else "core"], p, i * 0.7, 1.3 if goal == "mgun" else 1.0, Color(0, 0, 0, 1), 0.0, -8.0e5 + p.y)
			for j in range(3):
				var o := p + Vector2((j - 1) * 34.0, 8.0 * (j % 2))
				Blasts.flame(v, o, t + j * 0.27 + i * 0.4, 1.7 + 0.4 * sin(t * 2.6 + j * 2.0 + i), j * 1.7, 8.0, -7.0e5 + o.y)
			v.add_light(p, 40.0, 220.0, Color(1.0, 0.55, 0.2), 1.4 + 0.3 * sin(t * 11.0 + i))
	for x in sparks:
		if str(x.side) == side and g.drawer.visible(x.p, 200.0):
			Energy.impact(v, (x.p as Vector2) - Vector2.from_angle(float(x.a)) * 150.0, 170.0, float(x.a), float(x.t) / SPARK_T, v.energy(glow.lerp(Color.WHITE, 0.3)), 60.0, -6.5e5 + (x.p as Vector2).y)
	var hurt := int((1.0 - g.battle.frac(e, side)) * 10.0) + int(k * 26.0) + (6 if bad else 0)
	for i in range(hurt):
		var o := c + Vector2(fposmod(i * 997.0 + 310.0, 2560.0) - 1280.0, (fposmod(i * 0.618, 1.0) - 0.5) * 540.0)
		if g.drawer.visible(o, 90.0):
			Blasts.flame(v, o, t + i * 0.31, 1.3 + 0.8 * fposmod(i * 0.37, 1.0) + k, i * 1.3, 0.0, -7.5e5 + o.y)
	if not bad:
		return
	# red alarm lights along the hull, and pods streaming off both sides
	var beat := pow(maxf(0.0, sin(t * 5.0)), 3.0)
	for i in range(8):
		var p := c + Vector2((i - 3.5) * 340.0, 120.0 if i % 2 == 0 else -120.0)
		if g.drawer.visible(p, 400.0):
			v.add_light(p, 60.0, 420.0, Color(1.0, 0.16, 0.1), 0.4 + 2.2 * beat)
			g.vworld._defer_fx("halo", [p, 90.0, RED, 0.6 * beat])
	for i in range(22):
		var u := fposmod(t * 0.13 + i * 0.381, 1.0)
		var up := -1.0 if i % 2 == 0 else 1.0
		var p := c + Vector2(fposmod(i * 613.0, 2400.0) - 1200.0, up * (260.0 + 900.0 * u * u))
		if u * float(s.t) < float(s.crit) * 4.0 and g.drawer.visible(p, 60.0):
			v.put("vx_cargo_pod_%d" % (1 + i % 3), p, up * PI * 0.5, 1.5, Color(0, 0, 0, 1), 10.0, p.y + 300.0)
			g.vworld._defer_fx("plume", [p - Vector2(0, up * 16.0), Vector2(0, -up), 0.5, Color("#ffb35a"), 1.2])

## The broken halves of one that is gone (motherships.gd keeps the list).
func draw_wreck(v, w: Dictionary):
	var l: Dictionary = g.mothers.layout(str(w.model))
	var c := Vector2(float(w.p[0]), float(w.p[1]))
	if not g.drawer.visible(c, 2300.0):
		return
	var age := maxf(0.0, float(g.S.get("play_time", 0.0)) - float(w.t))
	var spread := 1.0 - exp(-age / 16.0)
	var hot := clampf(1.0 - age / 420.0, 0.25, 1.0)
	var t := float(g.time)
	var piece := float(l.piece)
	var mid := (int(l.pieces) - 1) * 0.5
	# three lengths of hull, turning away from each other; the pieces at a
	# break are the torn ones
	for h in range(CHUNKS.size()):
		var ks: Array = CHUNKS[h]
		var m := (float(ks[0]) + float(ks[-1])) * 0.5
		var turn: float = [-0.2, 0.1, 0.34][h] * spread + 0.01 * sin(t * 0.07 + h * 2.0)
		var hub := c + Vector2((m - mid) * piece + (h - 1) * 330.0 * spread, [120.0, -80.0, 210.0][h] * spread)
		var sink: float = [34.0, 6.0, 48.0][h] * spread
		for k in ks:
			var p := hub + Vector2((k - m) * piece, 0.0).rotated(turn)
			if not g.drawer.visible(p, 460.0):
				continue
			var torn: bool = k in BREAKS
			v.put("%s_%s%d" % [w.model, "brk_" if torn else "", k], p, turn, 1.0, Color(0, 0, 0, 1), -float(l.harbour.deck) - sink, g.mothers.ORDER + k)
			for i in range(int(round((5.0 if torn else 2.0) * hot))):
				# at the torn end, or here and there on the plating
				var x := piece * 0.46 * (1.0 if k == ks[-1] else -1.0) if torn else (fposmod(i * 0.618 + k * 0.37, 1.0) - 0.5) * piece * 0.8
				var o: Vector2 = p + Vector2(x, (i - 2) * 88.0 if torn else (fposmod(i * 0.41 + k * 0.23, 1.0) - 0.5) * 400.0).rotated(turn)
				Blasts.flame(v, o, t + i * 0.21 + k * 0.37, (1.6 + 0.6 * sin(t * 3.0 + i * 2.0 + k)) * hot, i * 1.9, -20.0, -9.0e5 + o.y)
			if torn:
				v.add_light(p, 40.0, 360.0, Color(1.0, 0.5, 0.2), 1.6 * hot)
	for i in range(40):
		var ba := i * 2.399
		var o := c + Vector2(cos(ba) * (300.0 + i * 34.0), sin(ba) * (180.0 + i * 17.0)) * (0.35 + 0.65 * spread)
		if g.drawer.visible(o, 90.0):
			Blasts.plate(v, i, o, ba + t * 0.12 * (1.0 if i % 2 == 0 else -1.0), 1.2 + 0.9 * fposmod(i * 0.37, 1.0), -10.0, -6.0e5 + o.y)

## Over the decks and the hangar while you are aboard (exchange_dock.draw_veil).
func draw_veil(ci: Control):
	var f := fight(on_deck())
	if f.is_empty():
		return
	var e: Dictionary = f[0]
	var side: String = f[1]
	var sz := ci.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var t := Time.get_ticks_msec() / 1000.0
	var left_t := countdown()
	if left_t < 0.0:
		if not g.battle.live(e):
			return
		# how the battle outside goes
		var bx := Rect2(sz.x * 0.5 - 170.0, 12.0, 340.0, 40.0)
		ci.draw_rect(bx, Color(0.02, 0.04, 0.07, 0.8))
		var head := "THE BATTLE OUTSIDE" if str(e.bt.over) == "" else "THE %s HOLD THE FIELD" % g.gevents.fac_short(str(e.bt.over)).to_upper()
		ci.draw_string(font, bx.position + Vector2(0, 15), head, HORIZONTAL_ALIGNMENT_CENTER, bx.size.x, 11, Color("#dfe8f2"))
		var w := (bx.size.x - 36.0) * 0.5
		for i in range(2):
			var x: String = side if i == 0 else g.battle.other(e, side)
			var k := clampf((g.battle.frac(e, x) - g.battle.BREAK) / (1.0 - g.battle.BREAK), 0.0, 1.0)
			var o := bx.position + Vector2(12.0 + i * (w + 12.0), 24.0)
			ci.draw_rect(Rect2(o, Vector2(w, 7.0)), Color(1, 1, 1, 0.12))
			ci.draw_rect(Rect2(o + Vector2(0.0 if i == 1 else w * (1.0 - k), 0), Vector2(w * k, 7.0)), g.factions.color(x))
		if jolt > 0.0:
			ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.6, 0.3, 0.10 * jolt))
		return
	var beat := 0.5 + 0.5 * sin(t * 5.0)
	var edge := minf(sz.x, sz.y) * 0.16
	for i in range(8):
		var u := i / 8.0
		var c := Color(1.0, 0.08, 0.04, (0.05 + 0.07 * beat) * (1.0 - u))
		var d := edge * u
		var th := edge / 8.0 + 0.5
		ci.draw_rect(Rect2(0, d, sz.x, th), c)
		ci.draw_rect(Rect2(0, sz.y - d - th, sz.x, th), c)
		ci.draw_rect(Rect2(d, 0, th, sz.y), c)
		ci.draw_rect(Rect2(sz.x - d - th, 0, th, sz.y), c)
	if jolt > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.75, 0.5, 0.16 * jolt))
	var bx := Rect2(sz.x * 0.5 - 200.0, 14.0, 400.0, 74.0)
	ci.draw_rect(bx, Color(0.09, 0.01, 0.01, 0.86))
	ci.draw_rect(bx, Color(RED, 0.5 + 0.5 * beat), false, 2.0)
	ci.draw_string(font, bx.position + Vector2(0, 21), "ABANDON SHIP", HORIZONTAL_ALIGNMENT_CENTER, bx.size.x, 15, Color(1.0, 0.72, 0.62))
	ci.draw_string(font, bx.position + Vector2(0, 49), "%d:%02d" % [ceili(left_t) / 60, ceili(left_t) % 60], HORIZONTAL_ALIGNMENT_CENTER, bx.size.x, 26, Color.WHITE if left_t > 15.0 or beat > 0.5 else RED)
	var where := "Board your ship and launch" if g.exchange.in_hangar() else "Take the lift to the hangar, then launch"
	ci.draw_string(font, bx.position + Vector2(0, 67), where, HORIZONTAL_ALIGNMENT_CENTER, bx.size.x, 11, Color(1.0, 0.85, 0.8))
