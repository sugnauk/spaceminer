extends RefCounted
## Titans: the giant warships of a full siege, and the wrecks a battlefield is
## strewn with. Reached as g.titans; fleet_battle.gd steps and draws it.
##
##  * A siege (big()) has one titan a side, six times a flagship's length, on
##    opposite flanks with the fleets fighting across them. Their batteries
##    pound each other and lob slow heavy rounds at you when you come close.
##    Smaller clashes have a wreck field instead.
##  * You take theirs apart. Four heavy batteries: each one gone is one fewer
##    firing. Two launch hangars: their fighters come out of these, and each
##    one gone leaves them fewer ships in the air. Every part takes strength off
##    that side, whoever shot it.
##  * With all six down the reactor's lid blows. Fly in at the trench's mouth by
##    the bow and follow it aft: the gates under the arches switch on and off
##    (gate_on()), and at the end your bomb goes into the reactor (run, bomb).
##    The titan breaks up and stays as a wreck. Leave it too long and your own
##    side's bombers finish it, without the pay.
##  * Your side's titan loses parts to their line too, but never its reactor.
##  * Wrecks are cover (cover()): no missiles, and half of what is fired at you
##    hits the hulk.
##
## State, saved on the event: e.bt.titan = {side: {g: [4 flags], b: [2 flags],
## mine: parts you had a hand in, open: seconds the reactor has been bare,
## dead: seconds since it blew (-1: it lives)}}. The parts are warships with a
## `goal` ("tgun", "tbay") and a `slot`, put out again from the flags.
## Models and where everything sits on them: art/voxel/pipeline/titans.py
## (assets/voxel/vx_titan_<fleet>.json). A titan flies below the ships: its
## deck is level with their plane.

const Blasts := preload("res://src/art/blasts.gd")

const PARTS := ["tgun", "tbay"]
const FLEETS := ["concord", "vharr", "rust"]
const FAR_HULKS := [Vector2(-820.0, -430.0), Vector2(820.0, 430.0)]     # a ship graveyard has these as well
const ALONG := [560.0, 450.0, 360.0]   # how far its own side of the middle, by phase
const ASIDE := 590.0                   # and out on its flank
const CREEP := 9.0
const LEAN := 0.05

const TOUGH := {"tgun": 0.15, "tbay": 0.21}      # of a line ship's
const LINE_K := 0.16                   # what the line's guns do to a part
const PART_W := {"tgun": 3.0, "tbay": 5.0}      # ship weight a part takes off its side
const KILL_W := 32.0                   # and the whole ship
const BAY_AIR := 0.15                  # fewer of their ships in the air for each hangar gone
const PAY := {"tgun": 0.25, "tbay": 0.35, "titan": 2.2}
const MERIT := {"tgun": 2.0, "tbay": 3.0, "titan": 15.0}
const CHARGE := {"tgun": 5.0, "tbay": 6.0, "titan": 30.0}
const STAND_AT := 3                    # parts of theirs you took: they stand by it
const STAND := 120.0                   # this long after they would have broken
const LEFT_OPEN := 110.0               # your side's bombers do it after this long

const SHELL_R := 640.0                 # a battery fires on you from here
const SHELL_V := 250.0
const SHELL_GAP := 2.6                 # between rounds at you, from all of them
const SHELL_BLAST := 34.0
const SHELL_HIT := 0.07               # of your hull and shields
const SALVO := 2.4                     # between salvos at the other titan

const MOUTH := 90.0                    # start a run this near the trench's mouth
const WALL := 34.0                     # you are out of it this far past its edge
const GATE_T := 2.4
const GATE_ON := 1.0
const GATE_HIT := 0.12
const GATE_AHEAD := 34.0               # its bars, on the bow side of the arch
const DROP := 150.0                    # the bomb goes this far from the reactor
const BOMB_T := 1.0
const FUSE := 2.8                      # from the bomb to the break-up
const COVER_K := 0.5
const COVER_R := 120.0
const COL := Color("#ffd24a")

var g
var maps := {}                         # fleet -> its layout file
var rng := RandomNumberGenerator.new()
var shots: Array = []                  # {a, b, t, dur, side, at_you}
var run: Dictionary = {}               # {side, x: how far along, gate, hit}
var bomb: Dictionary = {}              # {t, a, side}
var shell_t := 0.0
var salvo_t := 0.0
var pops := 0.0
var along := {}                        # side -> where it is now
var stats := {"parts": 0, "runs": 0, "out": 0, "gates": 0, "kills": 0, "shells": 0, "hits": 0}

func _init(game):
	g = game
	rng.seed = 7171

func clear():
	shots.clear()
	run = {}
	bomb = {}
	along = {}

# ---------------------------------------------------------------- which, where

## Is this battle a full siege? Raids on a protected home, the war arc's waves
## and a story's finale are not.
func big(e: Dictionary) -> bool:
	if e.has("siege"):
		return bool(e.siege)
	if e.has("arc") or e.has("story"):
		return false
	return not g.galaxy.protected(int(e.si)) or not g.msiege.base_here(e).is_empty()

func has(e: Dictionary) -> bool:
	return e.has("bt") and (e.bt as Dictionary).has("titan")

func fleet(side: String) -> String:
	return side if side in FLEETS else "concord"

func layout(side: String) -> Dictionary:
	var f := fleet(side)
	if not maps.has(f):
		maps[f] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/vx_titan_%s.json" % f))
	return maps[f]

func st(e: Dictionary, side: String) -> Dictionary:
	return e.bt.titan[side]

## A side whose mothership or war base has come (mother_siege.gd) has no titan.
func owns(e: Dictionary, side: String) -> bool:
	return has(e) and (e.bt.titan as Dictionary).has(side)

func sides(e: Dictionary) -> Array:
	return [str(e.att), str(e.def)].filter(func(s): return owns(e, s))

func alive(e: Dictionary, side: String) -> bool:
	return owns(e, side) and float(st(e, side).dead) < 0.0

func ang(e: Dictionary, side: String) -> float:
	return (-g.battle.OUT * g.battle.sgn(e, side)).angle() + LEAN

func pos(e: Dictionary, side: String) -> Vector2:
	var sg: float = g.battle.sgn(e, side)
	var x := float(along.get(side, ALONG[int(e.bt.ph)]))
	return e.p + g.battle.OUT * sg * x - g.battle.OUT.orthogonal() * sg * ASIDE * g.msiege.flank(e)

## A place on a titan (its own axes, bow at +x) on the map, and back.
func on(e: Dictionary, side: String, q: Vector2) -> Vector2:
	return pos(e, side) + q.rotated(ang(e, side))

func local(e: Dictionary, side: String, p: Vector2) -> Vector2:
	return (p - pos(e, side)).rotated(-ang(e, side))

func spot(side: String, goal: String, i: int) -> Vector2:
	var q: Array = layout(side)["guns" if goal == "tgun" else "bays"][i]
	return Vector2(q[0], q[1])

func parts(e: Dictionary, side: String) -> Array:
	return g.bgoals.all(e).filter(func(s): return str(s.get("goal", "")) in PARTS and str(s.ev_side) == side)

func left(e: Dictionary, side: String, k: String) -> int:
	var n := 0
	for x in st(e, side)[k]:
		n += int(x)
	return n

func bare(e: Dictionary, side: String) -> bool:
	return alive(e, side) and left(e, side, "g") + left(e, side, "b") == 0

## A beaten fleet stands by its titan a while longer once you have most of it
## in pieces, so the run at the reactor is there to be flown.
func holds(e: Dictionary, side: String) -> bool:
	if not has(e) or not e.joined or side != str(e.foe) or not alive(e, side):
		return false
	var s := st(e, side)
	return int(s.mine) >= STAND_AT and float(s.get("stand", 0.0)) < STAND

## Share of their usual number a side keeps in the air.
func air_k(e: Dictionary, side: String) -> float:
	return 1.0 if not owns(e, side) else 1.0 - BAY_AIR * (2 - left(e, side, "b"))

## Where a new fighter of `side` comes from: a hangar of its titan, or INF.
func launch(e: Dictionary, side: String) -> Vector2:
	if not alive(e, side) or left(e, side, "b") == 0:
		return Vector2.INF
	var i := rng.randi() % 2
	if int(st(e, side).b[i]) == 0:
		i = 1 - i
	return on(e, side, spot(side, "tbay", i))

# ------------------------------------------------------------------ stepping

## Every frame of a live battle, over or not (fleet_battle.step).
func step(e: Dictionary, dt: float):
	if not has(e):
		if not big(e):
			return
		e.bt.titan = {}
		for side in [str(e.att), str(e.def)]:
			if g.msiege.has(e, side):
				continue
			e.bt.titan[side] = {"g": [1, 1, 1, 1], "b": [1, 1], "mine": 0, "open": 0.0, "dead": -1.0}
	for side in sides(e):
		var to: float = ALONG[int(e.bt.ph)]
		along[side] = move_toward(float(along.get(side, to)), to, CREEP * dt)
		var s := st(e, side)
		if float(s.dead) >= 0.0:
			s.dead = float(s.dead) + dt
			_dying(e, side, dt)
			continue
		if str(e.bt.over) == "":
			_parts(e, side)
			if g.battle.frac(e, side) <= g.battle.BREAK and holds(e, side):
				s.stand = float(s.get("stand", 0.0)) + dt
				if float(s.stand) >= STAND:
					g.battle.check(e)
			if bare(e, side):
				s.open = float(s.open) + dt
	_step_shots(e, dt)
	if str(e.bt.over) != "":
		run = {}
		return
	_salvos(e, dt)
	if e.joined:
		_shell(e, dt)
		_step_run(e)
		_step_bomb(e, dt)
		var foe := str(e.foe)
		if bare(e, foe) and float(st(e, foe).open) > LEFT_OPEN and run.is_empty() and bomb.is_empty():
			blow(e, foe, false)

func _parts(e: Dictionary, side: String):
	var s := st(e, side)
	var have := {}
	for p in parts(e, side):
		have[str(p.goal) + str(int(p.slot))] = p
	for goal in PARTS:
		var flags: Array = s["g" if goal == "tgun" else "b"]
		for i in range(flags.size()):
			if int(flags[i]) == 0:
				continue
			var p: Dictionary = have.get(goal + str(i), {})
			if p.is_empty():
				p = g.bgoals._spawn(e, side, g.bgoals.PYLON_CLS, goal, 2, TOUGH[goal])
				p.slot = i
				p.hit_as = "medium" if goal == "tgun" else "heavy"
				p.model = "vx_tpart_%s_%s" % [fleet(side), "gun" if goal == "tgun" else "bay"]
				p.a = ang(e, side)
			var q := spot(side, goal, i)
			p.p = on(e, side, q)
			if goal == "tbay":
				p.a = ang(e, side) + (PI if q.y < 0.0 else 0.0)

## A battery's frame (battle_goals.ai): it turns on you when you are near, on
## the other titan when you are not, and its light guns work on the line.
func ai(e: Dictionary, s: Dictionary, dt: float):
	if str(s.goal) != "tgun":
		return
	var side := str(s.ev_side)
	var at := _aim(e, side)
	var me: Vector2 = g.S.player
	if side == str(e.foe) and e.joined and me.distance_to(s.p) < SHELL_R and not g.combat.flag_down():
		at = me
	var turn := clampf(wrapf((at - (s.p as Vector2)).angle() - float(s.a), -PI, PI), -0.9 * dt, 0.9 * dt)
	s.a = float(s.a) + turn
	var t: Dictionary = g.combat.find(g.world(), int(s.tid))
	if g.combat.needs_target(s, t, dt):
		s.tid = int(g.combat.nearest_enemy(g.world(), s, s.p, g.combat.reach(s)).get("id", -1))

func _aim(e: Dictionary, side: String) -> Vector2:
	if g.msiege.has(e, g.battle.other(e, side)):
		return g.msiege.place(e, g.battle.other(e, side))
	return pos(e, g.battle.other(e, side))

func _muzzle(s: Dictionary) -> Vector2:
	return (s.p as Vector2) + Vector2.from_angle(float(s.a)) * 66.0

## The titans' duel, for show: the parts wear down by the line's guns.
func _salvos(e: Dictionary, dt: float):
	salvo_t -= dt
	if salvo_t > 0.0 or g.smoke:
		return
	salvo_t = SALVO * rng.randf_range(0.5, 1.0)
	for side in sides(e):
		var foe: String = g.battle.other(e, side)
		var great: bool = g.msiege.alive(e, foe)
		var guns := parts(e, side).filter(func(p): return str(p.goal) == "tgun")
		if guns.is_empty() or not (great or alive(e, foe)):
			continue
		var s: Dictionary = guns[rng.randi() % guns.size()]
		if side == str(e.foe) and e.joined and (g.S.player as Vector2).distance_to(s.p) < SHELL_R:
			continue
		for k in range(2):
			var q := Vector2(rng.randf_range(-560.0, 480.0), rng.randf_range(-70.0, 70.0))
			var b: Vector2 = g.msiege.place(e, foe) + q * 2.0 if great else on(e, foe, q)
			var a := _muzzle(s) + Vector2.from_angle(float(s.a) + PI * 0.5) * (k * 20.0 - 10.0)
			shots.append({"a": a, "b": b, "t": -0.12 * k, "dur": a.distance_to(b) / 620.0, "side": side, "at_you": false})
		g.audio.play("sw_capital", s.p, -10.0)

## One battery at a time, one round every SHELL_GAP: slow enough to fly out of.
func _shell(e: Dictionary, dt: float):
	shell_t -= dt
	var me: Vector2 = g.S.player
	if shell_t > 0.0 or g.combat.flag_down() or g.battle.in_safe(e) or g.battle.running() or g.battle.pod_on():
		return
	if g.get("abilities") != null and g.abilities.cloaked():
		return
	for s in parts(e, str(e.foe)):
		var d: float = me.distance_to(s.p)
		if str(s.goal) != "tgun" or d > SHELL_R or d < 60.0:
			continue
		var b: Vector2 = me + (g.S.velocity as Vector2) * minf(d / SHELL_V, 1.6) * 0.75
		if absf(wrapf((b - (s.p as Vector2)).angle() - float(s.a), -PI, PI)) > 0.6:
			continue           # not round to you yet
		shell_t = SHELL_GAP
		stats.shells = int(stats.shells) + 1
		var a := _muzzle(s)
		shots.append({"a": a, "b": b, "t": 0.0, "dur": maxf(0.7, a.distance_to(b) / SHELL_V), "side": str(e.foe), "at_you": true})
		if not g.smoke:
			g.audio.play("sw_capital", s.p, -3.0)
		return

func _step_shots(e: Dictionary, dt: float):
	var keep: Array = []
	for m in shots:
		m.t = float(m.t) + dt
		if float(m.t) < float(m.dur):
			keep.append(m)
			continue
		if not g.smoke:
			g.blasts.add(m.b, SHELL_BLAST if m.at_you else 46.0 if m.has("big") else 24.0, 0.0, 6.0)
			g.msiege.landed(e, m)
			if m.at_you:
				g.audio.play("explode", m.b, -8.0)
		if m.at_you and not g.combat.flag_down() and (g.S.player as Vector2).distance_to(m.b) < SHELL_BLAST + 12.0:
			stats.hits = int(stats.hits) + 1
			_hurt(SHELL_HIT, m.a, str(m.side))
	shots = keep

## A share of your ship's hull and shields, whatever you fly.
func _hurt(share: float, from: Vector2, side: String):
	g.pilot.take_hit((g.combat.flag_max() + g.pilot.shield_max()) * share * (COVER_K if cover() else 1.0), from, side)
	if not g.smoke:
		g.shake(6.0)

# ------------------------------------------------------------------ the parts

## A part is gone (galaxy_events, on ship_destroyed).
func on_down(e: Dictionary, side: String, goal: String, yours: bool, assist: bool, at: Vector2):
	if not alive(e, side):
		return
	var s := st(e, side)
	var flags: Array = s["g" if goal == "tgun" else "b"]
	var best := -1
	for i in range(flags.size()):
		if int(flags[i]) == 1 and (best < 0 or on(e, side, spot(side, goal, i)).distance_to(at) < on(e, side, spot(side, goal, best)).distance_to(at)):
			best = i
	if best < 0:
		return
	flags[best] = 0
	stats.parts = int(stats.parts) + 1
	_cost(e, side, float(PART_W[goal]))
	if not g.smoke:
		g.blasts.add(at, 58.0, 1.2, 20.0)
		g.blasts.shock(at, 190.0)
		g.blasts.scraps(at, 40.0, 16)
	var theirs: bool = e.joined and side == str(e.foe)
	if theirs and (yours or assist):
		s.mine = int(s.mine) + 1
		_reward(e, goal, 1.0 if yours else 0.5, "Heavy battery destroyed" if goal == "tgun" else "Launch hangar destroyed")
	if str(e.bt.over) != "":
		return
	if bare(e, side):
		if theirs:
			g.bgoals._say("REACTOR EXPOSED", "Fly into the trench at the bow and follow it to the reactor")
		else:
			g.notify("Your titan's guns and hangars are gone", Color("#ff8a4a"))
	elif theirs and goal == "tbay":
		g.notify("Hangar gone: fewer %s fighters will launch" % g.battle.fac(side), COL)

func _cost(e: Dictionary, side: String, w: float):
	g.battle.set_strength(e, side, g.battle.strength(e, side) - w * float(e.bt.u[side]))
	g.battle.check(e)

func _reward(e: Dictionary, k: String, share: float, text: String):
	if k == "titan":
		e.goals = int(e.get("goals", 0)) + 1
	g.gevents.bank(e, roundf(g.merc.tier_pay(int(e.tier), float(PAY[k])) * share * g.wranks.pay_mult(str(e.ally))), text)
	g.wranks.add(str(e.ally), float(MERIT[k]) * share)
	g.ults.add(float(CHARGE[k]) * share)

# -------------------------------------------------------------- the trench run

func mouth(e: Dictionary, side: String) -> Vector2:
	return on(e, side, Vector2(float(layout(side).trench[0]), 0.0))

func gate_on(i: int) -> bool:
	return fposmod(float(g.time) + i * 0.83, GATE_T) < GATE_ON

func gate_warn(i: int) -> bool:
	return fposmod(float(g.time) + i * 0.83, GATE_T) > GATE_T - 0.45

func _step_run(e: Dictionary):
	var side := str(e.foe)
	if not bare(e, side) or g.combat.flag_down() or not bomb.is_empty():
		run = {}
		return
	var m := layout(side)
	var q := local(e, side, g.S.player)
	if run.is_empty():
		if absf(q.y) < float(m.half) + 16.0 and absf(q.x - float(m.trench[0])) < MOUTH:
			run = {"x": q.x, "gate": 0}
			stats.runs = int(stats.runs) + 1
			if not g.smoke:
				g.audio.play("alert", g.S.player, -8.0)
				g.notify("In the trench: go through the gates while they are dark", COL)
		return
	if absf(q.y) > float(m.half) + WALL or q.x > float(m.trench[0]) + MOUTH * 2.0:
		run = {}
		stats.out = int(stats.out) + 1
		g.notify("You pulled out of the trench: start again at the bow", Color("#ff8a4a"))
		return
	while int(run.gate) < m.arches.size() and q.x < float(m.arches[int(run.gate)]) + GATE_AHEAD:
		if gate_on(int(run.gate)):
			stats.gates = int(stats.gates) + 1
			_hurt(GATE_HIT, g.S.player + Vector2.from_angle(ang(e, side)) * 40.0, side)
			if not g.smoke:
				g.blasts.add(g.S.player, 20.0, 0.0, 8.0)
		run.gate = int(run.gate) + 1
		if g.combat.flag_down():
			run = {}
			return
	run.x = q.x
	if q.x < float(m.core[0]) + DROP and int(run.gate) >= m.arches.size():
		bomb = {"t": 0.0, "a": g.S.player, "side": side}
		run = {}
		if not g.smoke:
			g.audio.play("ab_torpedo", g.S.player, -2.0)
			g.notify("Bomb away: get clear!", COL)

func _step_bomb(e: Dictionary, dt: float):
	if bomb.is_empty():
		return
	bomb.t = float(bomb.t) + dt
	if float(bomb.t) >= BOMB_T:
		var side := str(bomb.side)
		bomb = {}
		blow(e, side, true)

## The reactor goes. `yours`: your bomb.
func blow(e: Dictionary, side: String, yours: bool):
	if not alive(e, side):
		return
	var s := st(e, side)
	s.dead = 0.0
	pops = 0.0
	stats.kills = int(stats.kills) + 1
	if not g.smoke:
		var c := on(e, side, Vector2(float(layout(side).core[0]), 0.0))
		g.blasts.add(c, 70.0, 1.4, 30.0)
		g.blasts.shock(c, 320.0, 1.2)
		g.shake(10.0)
		g.audio.play("ship_break", c, 0.0)
		g.progress.show_banner("%s TITAN DESTROYED" % g.battle.fac(side).to_upper(), "Your bomb went into its reactor" if yours else "Your side's bombers reached its reactor", g.factions.color(side), 5)
	if e.joined and side == str(e.foe):
		if yours:
			e.flag = "titan"
			_reward(e, "titan", 1.0, "Titan destroyed")
		elif int(s.mine) > 0:
			_reward(e, "titan", 0.3, "Titan destroyed")
	_cost(e, side, KILL_W)

## The minute after: fires run along the hull, then it comes apart.
func _dying(e: Dictionary, side: String, dt: float):
	var t := float(st(e, side).dead)
	if g.smoke or t > 16.0:
		return
	var half: float = float(layout(side).length) * 0.5
	if t >= FUSE and t - dt < FUSE:
		for k in range(4):
			var c := on(e, side, Vector2(-half + (k + 1) * half * 0.4, 0.0))
			g.blasts.add(c, 120.0, 2.0, 30.0)
			g.blasts.shock(c, 420.0, 1.6)
			g.blasts.scraps(c, 90.0, 26)
		g.shake(16.0)
		g.flash(Color("#ffe2b0"), 0.35)
		g.audio.play("ship_break", pos(e, side), 3.0)
		g.audio.score.sting("titan")
		g.audio.play("explode", pos(e, side), 3.0)
	pops -= dt
	if pops > 0.0:
		return
	pops = rng.randf_range(0.07, 0.16) if t < FUSE else rng.randf_range(0.25, 0.8)
	# the first fires spread out from the reactor
	var core := float(layout(side).core[0])
	var x := core + rng.randf_range(-1.0, 1.0) * half * 1.6 * (t / FUSE if t < FUSE else 1.0)
	g.blasts.add(on(e, side, Vector2(clampf(x, -half * 0.92, half * 0.8), rng.randf_range(-70.0, 70.0))), rng.randf_range(18.0, 52.0), 0.0, 14.0)
	if rng.randf() < 0.4:
		g.audio.play("explode", pos(e, side), -10.0)

## A side broke: its parts go with it; a titan still whole jumps out.
func on_rout(e: Dictionary, side: String):
	run = {}
	if not has(e):
		return
	for s in parts(e, side):
		g.S.worlds[int(e.wi)].warships.erase(s)

# --------------------------------------------------------------- the wrecks

## The dead hulls round this battle: [{name, p, a}]. The same ones every time
## you come back to it.
func hulks(e: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 400 + int(e.id) * 31
	var out: Array = []
	var graves: bool = g.bfields.has(e, "graves") or not e.has("land")
	var flip := 1.0 if r.randf() < 0.5 else -1.0
	var siege := big(e)
	for i in range(1 if siege else 2):
		# a siege's lies on the flank of the attackers' side the titans leave free
		var side := -1.0 if i == 1 else 1.0
		var q := Vector2(-1250.0, 640.0 * g.msiege.flank(e)) if siege else Vector2(r.randf_range(-260.0, 260.0), side * flip * r.randf_range(560.0, 680.0))
		out.append({"name": ["vx_warhulk", "vx_warhulk_b"][(i + r.randi()) % 2], "p": (e.p as Vector2) + q, "a": r.randf_range(-0.7, 0.7) + (PI if r.randf() < 0.5 else 0.0)})
	if not siege and not graves:
		return []
	if not siege and e.has("land"):
		for q in FAR_HULKS:
			out.append({"name": ["vx_warhulk", "vx_warhulk_b"][r.randi() % 2], "p": (e.p as Vector2) + q + Vector2(r.randf_range(-90.0, 90.0), r.randf_range(-70.0, 70.0)), "a": r.randf() * TAU})
	return out

## You are over a dead hull: hits are halved and nothing gets a missile lock.
func cover() -> bool:
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e):
		return false
	var me: Vector2 = g.S.player
	if (e.p as Vector2).distance_to(me) > 2200.0:
		return false
	for h in hulks(e):
		var ax := Vector2.from_angle(float(h.a)) * 250.0
		if Geometry2D.get_closest_point_to_segment(me, h.p - ax, h.p + ax).distance_to(me) < COVER_R:
			return true
	for side in sides(e):
		if float(st(e, side).dead) > 8.0:
			var ax2 := Vector2.from_angle(ang(e, side)) * 560.0
			var c := pos(e, side)
			if Geometry2D.get_closest_point_to_segment(me, c - ax2, c + ax2).distance_to(me) < COVER_R:
				return true
	return false

# -------------------------------------------------------------------- on screen

## The objective line (battle_goals.hud): {} for none.
func hud(e: Dictionary) -> Dictionary:
	if not has(e) or not alive(e, str(e.foe)):
		return {}
	var side := str(e.foe)
	var m := layout(side)
	if not bomb.is_empty():
		return {"text": "BOMB AWAY", "sub": "Get clear of the titan", "f": 1.0 - float(bomb.t) / BOMB_T}
	if not run.is_empty():
		var far := maxf(0.0, float(run.x) - float(m.core[0]) - DROP)
		return {"text": "TRENCH RUN", "sub": "Reactor %d m  ·  pass the gates while they are dark" % int(far), "f": clampf(1.0 - far / (float(m.trench[0]) - float(m.core[0]) - DROP), 0.0, 1.0)}
	if bare(e, side):
		return {"text": "BOMB THE REACTOR", "sub": "Enter the trench at the bow  ·  %d m" % int((g.S.player as Vector2).distance_to(mouth(e, side))), "f": clampf(1.0 - float(st(e, side).open) / LEFT_OPEN, 0.0, 1.0)}
	var a := left(e, side, "g")
	var b := left(e, side, "b")
	return {"text": "TAKE THE %s TITAN APART" % g.battle.fac(side).to_upper(), "sub": "%d of 4 batteries  ·  %d of 2 hangars still up" % [a, b], "f": (a + b) / 6.0}

func draw_voxel(v):
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e):
		return
	_draw_wrecks(v, e)
	if not has(e):
		return
	for side in sides(e):
		_draw_titan(v, e, side)
	for m in shots:
		if float(m.t) < 0.0:
			continue
		var f := float(m.t) / float(m.dur)
		var a: Vector2 = m.a
		var b: Vector2 = m.b
		var p := a.lerp(b, f)
		if not g.drawer.visible(p, 60.0):
			continue
		var up := sin(f * PI) * 46.0 + 8.0
		v.put("vx_tpart_shell_" + fleet(str(m.side)), p, (b - a).angle(), 1.3 if m.at_you else 1.9 if m.has("big") else 1.0, Color(0, 0, 0, 1), up, p.y + 200.0)
		g.vworld._defer_fx("halo", [p - Vector2(0, up * v.view_tan), 42.0 if m.at_you else 30.0, g.combat_view.glow(str(m.side)), 0.4])
	if not bomb.is_empty():
		var side := str(bomb.side)
		var c := on(e, side, Vector2(float(layout(side).core[0]), 0.0))
		var f := clampf(float(bomb.t) / BOMB_T, 0.0, 1.0)
		var p: Vector2 = (bomb.a as Vector2).lerp(c, f)
		v.put("vx_tpart_bomb", p, (c - (bomb.a as Vector2)).angle(), 1.2, Color(0, 0, 0, 1), 18.0 + sin(f * PI) * 26.0 - f * 30.0, p.y + 60.0)
		g.vworld._defer_fx("halo", [p, 26.0, Color("#ffb35a"), 0.6])

func _draw_titan(v, e: Dictionary, side: String):
	var s := st(e, side)
	var m := layout(side)
	var f := fleet(side)
	var a := ang(e, side)
	var c := pos(e, side)
	var t := float(g.time)
	var dead := float(s.dead)
	var torn := dead >= FUSE
	var deck := float(m.deck)
	var gone: bool = str(e.bt.over) != "" and str(e.bt.over) != side and dead < 0.0
	if gone:
		# beaten, not broken: it runs for the jump
		var u: float = clampf(1.0 - float(e.bt.end) / g.battle.ROUT_T, 0.0, 1.0)
		c += Vector2.from_angle(a) * 5200.0 * pow(u, 4.0)
	var n := int(m.pieces)
	var spread := 1.0 - exp(-maxf(0.0, dead - FUSE) / 7.0)
	for k in range(n):
		var mid := k - (n - 1) * 0.5
		var q := Vector2(mid * float(m.piece), 0.0)
		var turn := 0.0
		var sink := 0.0
		if torn:
			q += Vector2(mid * 78.0, [34.0, -26.0, 14.0, -38.0, 30.0][k % 5]) * spread
			turn = [0.16, -0.1, 0.05, 0.12, -0.24][k % 5] * spread
			sink = [30.0, 6.0, 44.0, 14.0, 36.0][k % 5] * spread
		var p := c + q.rotated(a)
		if not g.drawer.visible(p, 420.0):
			continue
		v.put("vx_titan_%s_%s%d" % [f, "brk_" if torn else "", k], p, a + turn, 1.0, Color(0, 0, 0, 1), -deck - sink, -1.0e6 + p.y)
		if torn:
			for w in [-1.0, 1.0]:
				if (k == 0 and w < 0.0) or (k == n - 1 and w > 0.0):
					continue
				for i in range(3):
					var o := p + Vector2(w * float(m.piece) * 0.44, (i - 1) * 46.0).rotated(a + turn)
					Blasts.flame(v, o, t + i * 0.21 + k * 0.37, 1.5 + 0.4 * sin(t * 3.0 + i * 2.0 + k), i * 1.9, -30.0 - sink, -9.0e5 + o.y)
	if torn:
		return
	# burnt-out seats and fires
	for goal in PARTS:
		var flags: Array = s["g" if goal == "tgun" else "b"]
		for i in range(flags.size()):
			if int(flags[i]) == 1:
				if str(e.bt.over) != "":
					var q := spot(side, goal, i)      # the ships are gone: drawn here
					v.put("vx_tpart_%s_%s" % [f, "gun" if goal == "tgun" else "bay"], c + q.rotated(a), a + (PI if goal == "tbay" and q.y < 0.0 else 0.0), 1.0, Color(0, 0, 0, 1), 0.0, -8.0e5)
				continue
			var q := spot(side, goal, i)
			var p := c + q.rotated(a)
			if not g.drawer.visible(p, 100.0):
				continue
			v.put("vx_tpart_%s_%s_x" % [f, "gun" if goal == "tgun" else "bay"], p, a + (PI if goal == "tbay" and q.y < 0.0 else q.y * 0.004), 1.0, Color(0, 0, 0, 1), 0.0, -8.0e5 + p.y)
			for j in range(2 if goal == "tgun" else 3):
				var o := p + Vector2((j - 1) * 24.0, 6.0 * (j % 2)).rotated(a)
				Blasts.flame(v, o, t + j * 0.27 + i * 0.4, 1.2 + 0.3 * sin(t * 2.6 + j * 2.0 + i), j * 1.7, 6.0, -7.0e5 + o.y)
			v.add_light(p, 30.0, 150.0, Color(1.0, 0.55, 0.2), 1.3 + 0.3 * sin(t * 11.0 + i))
	# more fires the worse its side is doing
	var hurt: int = int((1.0 - g.battle.frac(e, side)) * 9.0) + (4 if dead >= 0.0 else 0)
	for i in range(hurt):
		var o := c + Vector2(fposmod(i * 397.0 + 130.0, 1040.0) - 560.0, (fposmod(i * 0.618, 1.0) - 0.5) * 120.0).rotated(a)
		if g.drawer.visible(o, 60.0):
			Blasts.flame(v, o, t + i * 0.31, 0.9 + 0.3 * fposmod(i * 0.37, 1.0), i * 1.3, 0.0, -7.5e5 + o.y)
	# the reactor, the arches over the trench and their gates
	var open := left(e, side, "g") + left(e, side, "b") == 0
	var core := c + Vector2(float(m.core[0]), 0.0).rotated(a)
	v.put("vx_tpart_%s_core%s" % [f, "_x" if open else ""], core, a, 1.0 + (0.03 * sin(t * 9.0) if open else 0.0), Color(0, 0, 0, 1), -10.0, -8.0e5 + core.y)
	if open:
		var col: Color = g.combat_view.glow(side)
		v.add_light(core, 30.0, 320.0, col, 2.2 + 0.6 * sin(t * 7.0))
		g.vworld._defer_fx("halo", [core, 110.0 + 14.0 * sin(t * 7.0), col, 0.5])
	for i in range(m.arches.size()):
		var p := c + Vector2(float(m.arches[i]), 0.0).rotated(a)
		if not g.drawer.visible(p, 120.0):
			continue
		v.put("vx_tpart_%s_arch" % f, p, a, 1.0, Color(0, 0, 0, 1), 0.0, p.y + 44.0)
		if open and dead < 0.0 and (gate_on(i) or (gate_warn(i) and fposmod(t, 0.12) < 0.05)):
			var q := p + Vector2(GATE_AHEAD, 0.0).rotated(a)
			v.put("vx_tpart_%s_gate" % f, q, a, 1.0, Color(0, 0, 0, 1), 0.0, q.y + 46.0)
			for k in [-22.0, 0.0, 22.0]:
				g.vworld._defer_fx("halo", [q + Vector2(0.0, k).rotated(a), 34.0, g.combat_view.glow(side), 0.4])
	# engines
	for q in m.engines:
		var p := c + Vector2(-float(m.length) * 0.5 + 8.0, float(q[0])).rotated(a) + Vector2(0, (deck - float(q[1])) * v.view_tan)
		if dead < 0.0 and g.drawer.visible(p, 200.0):
			g.vworld._defer_fx("plume", [p, -Vector2.from_angle(a), 0.75 + 0.1 * sin(t * 6.0 + float(q[0])), g.combat_view.glow(side), float(q[2]) * 0.16])

func _draw_wrecks(v, e: Dictionary):
	var t := float(g.time)
	for h in hulks(e):
		if not g.drawer.visible(h.p, 620.0):
			continue
		var a: float = float(h.a) + sin(t * 0.03) * 0.03
		for k in range(2):
			var p: Vector2 = h.p + Vector2.from_angle(a) * (k - 0.5) * 288.0
			v.put("%s_%d" % [h.name, k], p, a, 1.0, Color(0, 0, 0, 1), -62.0, -1.1e6 + p.y)
		for i in range(3):
			var o: Vector2 = h.p + Vector2(-190.0 + i * 150.0, 34.0 * (i - 1)).rotated(a)
			Blasts.flame(v, o, t + i * 0.4, 1.1 + 0.2 * i, i * 2.0, -14.0, -1.0e6 + o.y)
		# loose plating drifting round it
		var r := RandomNumberGenerator.new()
		r.seed = int((h.p as Vector2).x)
		for i in range(20):
			var ba := r.randf() * TAU
			var o: Vector2 = h.p + Vector2.from_angle(ba + t * 0.006 * r.randf_range(-1.0, 1.0)) * r.randf_range(230.0, 520.0)
			var spin := r.randf() * TAU + t * r.randf_range(-0.3, 0.3)
			var low := r.randf_range(-60.0, -20.0)
			var sc := r.randf_range(0.8, 1.9)
			if not g.drawer.visible(o, 90.0):
				continue
			if i < 5:
				v.put("vx_wreck_" + ["large", "medium", "small"][i % 3], o, spin * 0.3, sc, Color(0, 0, 0, 1), low, -1.0e6 + o.y)
			else:
				Blasts.plate(v, i, o, spin, sc, low, -1.0e6 + o.y)

## 2D pass (battle_goals.draw): the way into the trench.
func draw(d):
	var e: Dictionary = g.battle.cur
	if not has(e) or not e.joined or str(e.bt.over) != "" or not bare(e, str(e.foe)) or not run.is_empty() or not bomb.is_empty():
		return
	var px := 1.0 / maxf(0.25, float(g.zoom))
	var side := str(e.foe)
	var at := mouth(e, side)
	var a := ang(e, side)
	var ci: CanvasItem = d.ci
	if d.visible(at, 40.0):
		for i in range(4):
			var k := fposmod(float(g.time) * 1.4 - i * 0.25, 1.0)
			var p := on(e, side, Vector2(float(layout(side).trench[0]) + 120.0 - i * 46.0, 0.0))
			var w := Vector2.from_angle(a + PI * 0.5) * 24.0
			var tip := p - Vector2.from_angle(a) * 22.0
			ci.draw_polyline(PackedVector2Array([p + w, tip, p - w]), Color(COL, 0.35 + 0.6 * (1.0 - k)), 3.5 * px)
		d.label(at + Vector2(0, 74.0), "TRENCH RUN", COL, 11)
		return
	var to := (at - (g.S.player as Vector2)).normalized()
	var q: Vector2 = g.S.player + to * 112.0 * px
	var n := to.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([q + to * 12.0 * px, q + n * 7.0 * px, q - n * 7.0 * px]), COL)
	d.label(q + to * 28.0 * px, "TRENCH", COL, 9)

## Where a pilot who follows orders would fly for the reactor (the mission
## bot): INF when there is nothing to bomb.
func bot_to(e: Dictionary) -> Vector2:
	if not has(e) or not e.joined or not bare(e, str(e.foe)) or not bomb.is_empty():
		return Vector2.INF
	var side := str(e.foe)
	var m := layout(side)
	if run.is_empty():
		var q := local(e, side, g.S.player)
		var x0 := float(m.trench[0])
		# round to the front first, then in
		return on(e, side, Vector2(x0 + 230.0, 0.0)) if q.x < x0 + 60.0 or absf(q.y) > 30.0 and q.x < x0 + 170.0 else mouth(e, side)
	var i := int(run.gate)
	if i < m.arches.size() and float(run.x) - float(m.arches[i]) - GATE_AHEAD < 70.0 and (gate_on(i) or gate_warn(i)):
		return on(e, side, Vector2(float(m.arches[i]) + GATE_AHEAD + 45.0, 0.0))     # wait for it
	return on(e, side, Vector2(maxf(float(run.x) - 160.0, float(m.core[0])), 0.0))
