extends RefCounted
## Battle objectives and the capital duel (war battles stage 6): things to do
## in a fleet battle (fleet_battle.gd) besides shooting whoever is nearest.
## Reached as g.bgoals; g.battle steps it for the battle you are in. Plan:
## https://claude.ai/artifact/65Ht6FDUDqWE84hHPzChog sections 3 and 5.
##
##  * Objectives come one at a time from the second phase on, with a clock:
##    `bombers`: four torpedo bombers cross to your flagship and each that gets
##    within TORP_R looses a torpedo at it. Stopped when no more than one does.
##    `tender`: a repair frigate close behind their front patches their line;
##    let it finish and their side gets TENDER_W ship weight back. Each that
##    fails costs them WON_W on top of the ships.
##  * The capital duel, from the third phase: both flagships come forward
##    (DUEL_OFF), each behind three shield pylons. While one stands almost
##    nothing gets through (guard()); with all three down the flagship is open
##    and takes extra from everyone. Both lines wear the other's pylons down by
##    themselves, slowly: you decide whose go first.
##  * Paid at once into the banked total (gevents.bank), only if you had a hand
##    in it. They also fill the war charge and count for your war rank.
##
## State on the event, so a save or a trip away carries on: e.bt.goals = {t:
## seconds to the next one, n, last, won, lost, cur}, cur = {k, t, max, n, got,
## thru, mine, to}; e.bt.duel = {left: pylons by side, mine, over}. Ship keys:
## goal ("bomb", "tender", "pylon"), slot (a pylon's place).

const Energy = preload("res://src/art/energy.gd")
const FIRST := 14.0            # seconds into the second phase
const GAP := [28.0, 45.0]
const PAY := {"bombers": 0.9, "tender": 0.8, "pylon": 0.25, "flagship": 1.5}    # minutes of tier pay
const BLOW := 1.4              # the flagship's pay if the last shot was yours
const MERIT := {"bombers": 5.0, "tender": 5.0, "pylon": 2.0, "flagship": 10.0}
const CHARGE := {"bombers": 12.0, "tender": 10.0, "pylon": 4.0, "flagship": 15.0}
const COL := Color("#ffd24a")

const BOMBERS := 4
const BOMB_CLS := "gunship"
const BOMB_TOUGH := 0.12       # of a line ship's: they are built to be caught
const BOMB_V := 36.0
const BOMB_BACK := 720.0       # they start this far their side of the middle
const BOMB_MAX := 60.0         # a clock for the HUD; it ends when the last one is gone
const TORP_R := 250.0
const TORP_T := 1.3            # seconds a torpedo flies
const TORP_HIT := 0.04         # of the flagship's hull
const TENDER_T := 85.0
const TENDER_TOUGH := 0.2
const TENDER_OFF := 250.0
const TENDER_R := 620.0
const TENDER_HEAL := 0.012     # hull a second to the ships near it
const TENDER_W := 4.0
const WON_W := 4.0            # ship weight their side is out when one of theirs fails
const LINE_K := 1.5           # what the other line's guns do to an objective ship

const PYLONS := 3
const PYLON_CLS := "pdturret"
const PYLON_TOUGH := 0.17
const PYLON_R := 165.0
const PYLON_LINE := 0.5
const DUEL_OFF := 330.0
const GUARD := 0.06            # of a hit that gets through a pylon shield
const OPEN_LINE := 1.6         # an open flagship, to the line's guns
const OPEN_YOU := 1.5          # and to yours
const FOCUS_R := 560.0         # an open flagship this near their place in the line draws the heavier ships
const LANCE_K := 0.25          # what a flagship's lance does to objective ships

const NAMES := {"bomb": "TORPEDO BOMBER", "tender": "REPAIR FRIGATE", "pylon": "SHIELD PYLON", "tgun": "HEAVY BATTERY", "tbay": "LAUNCH HANGAR"}
const PARTS := ["pylon", "tgun", "tbay"]      # goal ships that are not ships of the line

var g
var rng := RandomNumberGenerator.new()
var torps: Array = []          # {a, to: ship id, side, t}: only drawn, the hit lands at the end
var stats := {"set": 0, "won": 0, "lost": 0, "pylons": 0, "torps": 0}

func _init(game):
	g = game
	rng.seed = 6666

func clear():
	torps.clear()

# --------------------------------------------------------------- the ships

func all(e: Dictionary) -> Array:
	return (g.S.worlds[int(e.wi)].get("warships", []) as Array).filter(func(s): return int(s.get("ev", -1)) == int(e.id) and not s.get("disabled", false))

func flagship_of(e: Dictionary, side: String) -> Dictionary:
	for s in g.battle.ships(e, side):
		if s.get("cmdr", false):
			return s
	return {}

func pylons(e: Dictionary, side: String) -> Array:
	return all(e).filter(func(s): return str(s.get("goal", "")) == "pylon" and str(s.ev_side) == side)

## What of a hit gets through to ship s: a flagship's pylons, or the lack of
## them. `yours`: fired by you.
func guard(s: Dictionary, yours: bool) -> float:
	if not s.get("cmdr", false) or not g.battle.live(g.battle.cur):
		return 1.0
	var d: Dictionary = g.battle.cur.bt.get("duel", {})
	if d.is_empty():
		return 1.0
	if int(d.left.get(str(s.ev_side), 0)) > 0:
		return GUARD
	return OPEN_YOU if yours else OPEN_LINE

## The line's guns on an objective ship (fleet_battle.vs_mult).
func line_k(t: Dictionary) -> float:
	var k := str(t.get("goal", ""))
	if k in g.titans.PARTS:
		return g.titans.LINE_K
	return 1.0 if k == "" else (PYLON_LINE if k == "pylon" else LINE_K)

func _spawn(e: Dictionary, side: String, cls: String, goal: String, row: int, tough: float) -> Dictionary:
	var s: Dictionary = g.battle.add(e, side, cls, row, true)
	s.goal = goal
	s.tough = float(s.tough) * tough
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)
	return s

# ---------------------------------------------------------------- stepping

## Every frame of a live battle nobody has won yet (fleet_battle.step).
func step(e: Dictionary, dt: float):
	_step_torps(e, dt)
	if str(e.bt.over) != "" or not e.joined:
		return
	if int(e.bt.ph) >= 2 and not g.titans.big(e):
		_step_duel(e)          # a siege has its titans instead
	if int(e.bt.ph) < 1:
		return
	if not e.bt.has("goals"):
		e.bt.goals = {"t": FIRST, "n": 0, "last": "", "won": 0, "lost": 0, "cur": {}}
	var b: Dictionary = e.bt.goals
	if (b.cur as Dictionary).is_empty():
		b.t = float(b.t) - dt
		if float(b.t) <= 0.0:
			start(e, "tender" if str(b.last) == "bombers" else "bombers")
		return
	b.cur.t = float(b.cur.t) - dt
	if str(b.cur.k) == "tender":
		_step_tender(e, dt)
	else:
		_step_bombers(e)

## Post the next objective. False when there is nothing to make it from.
func start(e: Dictionary, k: String) -> bool:
	var b: Dictionary = e.bt.goals
	var foe := str(e.foe)
	var to := flagship_of(e, str(e.ally))
	if k == "bombers" and to.is_empty():
		k = "tender"           # nothing left worth a torpedo
	b.last = k
	var need: float = g.battle.weight(BOMB_CLS) * BOMBERS if k == "bombers" else g.battle.weight("frigate")
	if g.battle.reserve(e, foe) < need:
		b.t = GAP[1]           # their last wave is out
		return false
	b.n = int(b.n) + 1
	stats.set = int(stats.set) + 1
	var out: Vector2 = g.battle.OUT * g.battle.sgn(e, foe)
	var across: Vector2 = g.battle.OUT.orthogonal()
	var mid := rng.randf_range(-260.0, 260.0)
	if k == "bombers":
		b.cur = {"k": k, "t": BOMB_MAX, "max": BOMB_MAX, "n": BOMBERS, "got": 0, "thru": 0, "mine": 0, "to": int(to.id)}
		for i in range(BOMBERS):
			var s := _spawn(e, foe, BOMB_CLS, "bomb", 0, BOMB_TOUGH)
			s.p = e.p + out * (BOMB_BACK + 60.0 * (i % 2)) + across * (mid + (i - (BOMBERS - 1) * 0.5) * 95.0)
			s.a = (-out).angle()
			_arrive(s.p)
		_say("TORPEDO BOMBERS", "Stop them before they reach %s's flagship" % g.battle.commander(str(e.ally)))
	else:
		b.cur = {"k": k, "t": TENDER_T, "max": TENDER_T, "n": 1, "got": 0, "thru": 0, "mine": 0, "to": -1}
		var s := _spawn(e, foe, "frigate", "tender", 1, TENDER_TOUGH)
		s.lat = mid
		s.p = e.p + out * TENDER_OFF + across * mid
		s.home = s.p
		_arrive(s.p)
		_say("REPAIR FRIGATE", "It is patching up the %s line: destroy it" % g.battle.fac(foe))
	return true

func _arrive(p: Vector2):
	if not g.smoke:
		g.rings.append({"p": p, "r": 6.0, "max": 90.0, "life": 0.6, "col": COL})

func _say(title: String, sub: String):
	if g.smoke:
		return
	g.progress.show_banner(title, sub, COL, 4)
	g.audio.play("alert", g.S.player, -8.0)

func _step_bombers(e: Dictionary):
	var c: Dictionary = e.bt.goals.cur
	var to: Dictionary = g.combat.find(g.world(), int(c.to))
	var left := 0
	for s in all(e):
		if str(s.get("goal", "")) != "bomb":
			continue
		if to.is_empty():
			s.erase("goal")    # nothing to torpedo any more: into the line
			continue
		if (s.p as Vector2).distance_to(to.p) < TORP_R:
			c.thru = int(c.thru) + 1
			stats.torps = int(stats.torps) + 1
			torps.append({"a": s.p, "to": int(to.id), "side": str(s.ev_side), "t": TORP_T})
			if not g.smoke:
				g.audio.play("ab_torpedo", s.p, -4.0)
			s.erase("goal")
		else:
			left += 1
	if to.is_empty():
		_next(e)               # the flagship fell to something else: no fault of yours
	elif left == 0:
		settle(e, int(c.thru) <= 1)

func _step_tender(e: Dictionary, dt: float):
	var c: Dictionary = e.bt.goals.cur
	var s: Dictionary = {}
	for x in all(e):
		if str(x.get("goal", "")) == "tender":
			s = x
			break
	if s.is_empty():
		settle(e, true)
		return
	for o in g.battle.ships(e, str(e.foe)):
		if o != s and (o.p as Vector2).distance_to(s.p) < TENDER_R:
			o.hp = minf(g.combat.hp_cap(o), float(o.hp) + g.combat.hp_cap(o) * TENDER_HEAL * dt)
	if float(c.t) <= 0.0:
		s.erase("goal")
		var foe := str(e.foe)
		g.battle.set_strength(e, foe, minf(float(e.bt.s0[foe]), g.battle.strength(e, foe) + TENDER_W * float(e.bt.u[foe])))
		settle(e, false)

## The objective is over. Pays only if you had a hand in it.
func settle(e: Dictionary, won: bool):
	var b: Dictionary = e.bt.goals
	var c: Dictionary = b.cur
	var k := str(c.k)
	var bomb := k == "bombers"
	b["won" if won else "lost"] = int(b["won" if won else "lost"]) + 1
	stats["won" if won else "lost"] = int(stats["won" if won else "lost"]) + 1
	if won:
		var foe := str(e.foe)
		g.battle.set_strength(e, foe, g.battle.strength(e, foe) - WON_W * float(e.bt.u[foe]))
	if won and int(c.mine) > 0:
		reward(e, k, 1.0, "Bombers stopped" if bomb else "Repair frigate destroyed")
	elif won:
		g.notify("Your line %s without you" % ("stopped the bombers" if bomb else "destroyed the repair frigate"), COL)
	else:
		g.notify("%d torpedoes away at your flagship" % int(c.thru) if bomb else "The %s line is patched up" % g.battle.fac(str(e.foe)), Color("#ff8a4a"))
	_next(e)

func _next(e: Dictionary):
	var b: Dictionary = e.bt.goals
	b.cur = {}
	b.t = rng.randf_range(GAP[0], GAP[1])

func reward(e: Dictionary, k: String, share: float, text: String):
	e.goals = int(e.get("goals", 0)) + (0 if k == "pylon" else 1)
	g.gevents.bank(e, roundf(g.merc.tier_pay(int(e.tier), float(PAY[k])) * share * g.wranks.pay_mult(str(e.ally))), text)
	g.wranks.add(str(e.ally), float(MERIT[k]))
	g.ults.add(float(CHARGE[k]))

func _step_torps(e: Dictionary, dt: float):
	for m in torps.duplicate():
		m.t = float(m.t) - dt
		if float(m.t) > 0.0:
			continue
		torps.erase(m)
		var s: Dictionary = g.combat.find(g.world(), int(m.to))
		if s.is_empty():
			continue
		if not g.smoke:
			g.fx_explosion(s.p, 46.0, -1)
			g.shake(5.0)
		if g.combat.hit(int(e.wi), s, g.combat.hp_cap(s) * TORP_HIT):
			g.combat.destroy(int(e.wi), s)

# ------------------------------------------------------------ the capital duel

func _step_duel(e: Dictionary):
	var wi := int(e.wi)
	if not e.bt.has("duel"):
		e.bt.duel = {"left": {str(e.att): PYLONS, str(e.def): PYLONS}, "mine": 0, "over": false}
		if not flagship_of(e, str(e.foe)).is_empty():
			_say("CAPITAL DUEL", "Break the three pylons shielding %s's flagship" % g.battle.commander(str(e.foe)))
	var d: Dictionary = e.bt.duel
	for side in [str(e.att), str(e.def)]:
		var f := flagship_of(e, side)
		var ps := pylons(e, side)
		if f.is_empty():
			for s in ps:
				_pop(s)
				g.S.worlds[wi].warships.erase(s)
			continue
		# put out (again, when you come back to the battle) what is left of them
		var have := {}
		for s in ps:
			have[int(s.slot)] = true
		var i := 0
		while ps.size() < int(d.left[side]) and i < PYLONS:
			if not have.has(i):
				var s := _spawn(e, side, PYLON_CLS, "pylon", 2, PYLON_TOUGH)
				s.slot = i
				s.model = "vx_war_pylon_" + (side if side in ["concord", "rust", "vharr"] else "concord")
				s.p = _pylon_at(e, f, i)
				ps.append(s)
				_arrive(s.p)
			i += 1
		for s in ps:
			s.p = (s.p as Vector2).lerp(_pylon_at(e, f, int(s.slot)), 0.12)
			s.a = float(g.time) * 0.25 + int(s.slot) * TAU / 3.0

## Two in front of the flagship and one behind it.
func _pylon_at(e: Dictionary, f: Dictionary, i: int) -> Vector2:
	var fwd: Vector2 = -g.battle.OUT * g.battle.sgn(e, str(f.ev_side))
	return f.p + fwd.rotated([-0.9, 0.9, PI][i % 3]) * PYLON_R

func _pop(s: Dictionary):
	if not g.smoke:
		g.fx_explosion(s.p, 34.0, -1)

## An objective ship is gone (gevents, on ship_destroyed, or drifting).
func on_down(e: Dictionary, side: String, goal: String, yours: bool, assist: bool):
	if not g.battle.live(e):
		return
	if goal == "pylon":
		var d: Dictionary = e.bt.get("duel", {})
		if d.is_empty():
			return
		d.left[side] = maxi(0, int(d.left[side]) - 1)
		stats.pylons = int(stats.pylons) + 1
		var theirs: bool = side == str(e.foe)
		if theirs and (yours or assist):
			d.mine = int(d.mine) + 1
			reward(e, "pylon", 1.0 if yours else 0.5, "Shield pylon down")
		if int(d.left[side]) == 0 and str(e.bt.over) == "":
			_say("%s FLAGSHIP EXPOSED" % g.battle.fac(side).to_upper(), ("Fire your boarding pod" if e.has("story") else "Its shields are gone: hit it with everything") if theirs else "Your flagship's pylons are gone: keep them off it")
		return
	var c: Dictionary = (e.bt.get("goals", {}) as Dictionary).get("cur", {})
	if c.is_empty() or side != str(e.foe):
		return
	c.got = int(c.got) + 1
	if yours or assist:
		c.mine = int(c.mine) + 1

## A flagship is gone (fleet_battle.on_down).
func on_flagship(e: Dictionary, side: String, yours: bool, assist: bool):
	var d: Dictionary = e.bt.get("duel", {})
	if d.is_empty() or side != str(e.foe) or d.over:
		return
	d.over = true
	if yours or assist or int(d.mine) > 0:
		e.flag = "blow" if yours else "helped"
		reward(e, "flagship", BLOW if yours else 1.0, "Enemy flagship destroyed")

## You left, or it is over: a running objective is dropped, the pylons go
## with the ships (their number is kept).
func drop(e: Dictionary):
	torps.clear()
	if e.has("bt") and e.bt.has("goals") and not (e.bt.goals.cur as Dictionary).is_empty():
		_next(e)

## A side broke: its generators die with its line.
func on_rout(e: Dictionary):
	drop(e)
	for s in all(e):
		match str(s.get("goal", "")):
			"tgun", "tbay":
				pass           # titans.gd
			"pylon":
				_pop(s)
				g.S.worlds[int(e.wi)].warships.erase(s)
			"":
				pass
			_:
				s.erase("goal")

# --------------------------------------------------------------------- AI

## An objective ship's frame (fleet_battle.ai).
func ai(e: Dictionary, s: Dictionary, dt: float):
	s.state = "line"
	if str(s.goal) in g.titans.PARTS:
		g.titans.ai(e, s, dt)
		return
	s.tid = -1                 # their minds are on the job
	match str(s.goal):
		"bomb":
			var c: Dictionary = (e.bt.get("goals", {}) as Dictionary).get("cur", {})
			var to: Dictionary = g.combat.find(g.world(), int(c.get("to", -1)))
			if not to.is_empty():
				g.battle.steer(s, to.p, dt, BOMB_V / float(g.combat.cls(str(s.cls)).spd))
		"tender":
			var a := float(g.time) * 0.25
			g.battle.steer(s, (s.home as Vector2) + Vector2(cos(a), sin(a)) * 60.0, dt, 0.15)

## What a pilot who follows orders would go for (the mission bot): {} for none.
func wanted(e: Dictionary) -> Array:
	return all(e).filter(func(s): return str(s.ev_side) == str(e.foe) and (s.has("goal") or (s.get("cmdr", false) and open(e, str(e.foe)))))

## The heavier ships turn on an open flagship ({}: nothing to turn on).
func focus(e: Dictionary, s: Dictionary) -> Dictionary:
	if int(e.bt.ph) < 2:
		return {}
	var side: String = g.battle.other(e, str(s.ev_side))
	if not open(e, side):
		return {}
	var f := flagship_of(e, side)
	return f if (f.p as Vector2).distance_to(g.battle.post(e, s)) < FOCUS_R else {}

func open(e: Dictionary, side: String) -> bool:
	return e.bt.has("duel") and int(e.bt.duel.left[side]) == 0 and not flagship_of(e, side).is_empty()

# --------------------------------------------------------------------- UI

## The objective line under the front bar: {} for none.
func hud(e: Dictionary) -> Dictionary:
	if not e.joined or str(e.bt.over) != "":
		return {}
	var c: Dictionary = (e.bt.get("goals", {}) as Dictionary).get("cur", {})
	if not c.is_empty():
		if str(c.k) == "tender":
			return {"text": "DESTROY THE REPAIR FRIGATE", "sub": "%d s before their line is patched up" % ceili(maxf(0.0, float(c.t))), "f": clampf(float(c.t) / float(c.max), 0.0, 1.0)}
		var to: Dictionary = g.combat.find(g.world(), int(c.to))
		var near := INF
		for s in all(e):
			if str(s.get("goal", "")) == "bomb" and not to.is_empty():
				near = minf(near, maxf(0.0, (s.p as Vector2).distance_to(to.p) - TORP_R))
		var secs := ceili(near / BOMB_V) if near < INF else 0
		return {"text": "STOP THE TORPEDO BOMBERS", "sub": "%d of %d down  ·  in range of your flagship in %d s" % [int(c.got), int(c.n), secs], "f": clampf(float(secs) * BOMB_V / 1300.0, 0.0, 1.0)}
	if g.titans.has(e):
		return g.titans.hud(e)
	if int(e.bt.ph) < 2 or not e.bt.has("duel"):
		return {}
	var f := flagship_of(e, str(e.foe))
	if f.is_empty():
		return {}
	var left := int(e.bt.duel.left[str(e.foe)])
	if left <= 0 and e.has("story"):
		return g.finale.hud(e)
	if left > 0:
		return {"text": "BREAK THE SHIELD PYLONS", "sub": "%d of %d still shield %s's flagship" % [left, PYLONS, g.battle.commander(str(e.foe))], "f": float(left) / PYLONS}
	return {"text": "DESTROY THE FLAGSHIP", "sub": "%s is exposed" % g.battle.commander(str(e.foe)), "f": clampf(float(f.hp) / g.combat.hp_cap(f), 0.0, 1.0)}

## Voxel pass: torpedoes, the tender's repair beams, the flagships' duel.
func draw_voxel(v):
	var e: Dictionary = g.battle.cur
	for m in torps:
		var s: Dictionary = g.combat.find(g.world(), int(m.to))
		if s.is_empty():
			continue
		var f := 1.0 - clampf(float(m.t) / TORP_T, 0.0, 1.0)
		var p: Vector2 = (m.a as Vector2).lerp(s.p, f * f)
		v.add_light(p, 8.0, 90.0, Color("#ffb35a"), 2.0)
		if g.strikes.on():
			g.strikes.torpedo(v, p, ((s.p as Vector2) - m.a).angle(), Color("#ff8a3a"))
		g.part(p, Vector2.from_angle(rng.randf() * TAU) * 14.0, 0.5, Color("#ffb35a"), 3.4, 1)
	if not g.battle.live(e):
		return
	var t := float(g.time)
	if e.bt.has("duel") and str(e.bt.over) == "":
		var a := flagship_of(e, str(e.att))
		var b := flagship_of(e, str(e.def))
		if not a.is_empty() and not b.is_empty():
			for x in [[a, b, 0.0], [b, a, 1.3]]:
				if fposmod(t + float(x[2]), 2.6) < 0.35:
					g.vworld.faction_beam(str(x[0].ev_side), x[0].p, x[1].p, 2.4)
	for s in all(e):
		if str(s.get("goal", "")) == "pylon":
			v.add_light(s.p, 30.0, 120.0, _glow(str(s.ev_side)), 1.4)
	if g.strikes.on():
		_links(v, e, t)

## The shield a flagship's pylons hold up, and the tender's repair beams.
func _links(v, e: Dictionary, t: float):
	for side in [str(e.att), str(e.def)]:
		var ps := pylons(e, side)
		var f := flagship_of(e, side)
		if f.is_empty() or ps.is_empty() or not g.drawer.visible(f.p, 500.0):
			continue
		var tint: Color = v.energy(_glow(side))
		var r: float = g.strikes.bubble(f, g.abilities._r(f) * 1.7)
		for s in ps:
			var to: Vector2 = f.p + ((s.p as Vector2) - f.p).normalized() * r * 0.85
			Energy.beam(v, s.p, to, tint, t, 6.0, 30.0, "beam", 90000.0)
		Energy.shell(v, f.p, r, tint, t, 14.0, (f.p as Vector2).y - r)   # behind her, so she stays in view
	for q in _mends(e):
		Energy.beam(v, q[0], q[1], v.energy(Color("#7fe0a8")), t, 4.0, 8.0, "beam", 90000.0)

## [tender, ship] pairs being repaired.
func _mends(e: Dictionary) -> Array:
	var out: Array = []
	for s in all(e):
		if str(s.get("goal", "")) != "tender":
			continue
		var n := 0
		for o in g.battle.ships(e, str(s.ev_side)):
			if o != s and n < 5 and (o.p as Vector2).distance_to(s.p) < TENDER_R * 0.6 and float(o.hp) < g.combat.hp_cap(o) * 0.999:
				n += 1
				out.append([s.p, o.p])
	return out

func _glow(side: String) -> Color:
	return g.factions.def(side).get("glow", COL)

## Over the ships, in the abilities' 3D helpers (ultimates.draw).
func draw_fx(ci: CanvasItem, lw: float):
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or int(e.wi) != int(g.S.current) or g.strikes.on():
		return                       # models: _links
	var ab = g.abilities
	var t := float(g.time)
	for side in [str(e.att), str(e.def)]:
		var ps := pylons(e, side)
		var f := flagship_of(e, side)
		if f.is_empty() or ps.is_empty():
			continue
		var col := _glow(side)
		var r: float = ab._r(f) * 1.7
		for s in ps:
			var top: Vector2 = ab._pj(s.p, Vector3(0, 0, 42))
			var hub: Vector2 = ab._pj(f.p, Vector3(0, 0, 20)) + (top - (f.p as Vector2)).normalized() * r * 0.8
			var pts := PackedVector2Array()
			for j in range(9):
				var k := j / 8.0
				pts.append(top.lerp(hub, k) + (hub - top).normalized().orthogonal() * sin(k * 9.0 - t * 9.0) * 4.0 * sin(k * PI))
			ci.draw_polyline(pts, Color(col, 0.35), lw * 5.0)
			ci.draw_polyline(pts, Color(col.lightened(0.5), 0.9), lw * 1.6)
		ab._ball(ci, f.p, 14.0, r, col, 0.55 + 0.08 * sin(t * 3.0), lw, true)
		ab._wire(ci, f.p, 14.0, r, t * 0.3, col, 0.4, lw, false, 4, 2)
	for q in _mends(e):
		ci.draw_line(q[0], q[1], Color("#7fe0a8", 0.3), lw * 2.0)

## 2D pass (fleet_battle.draw): a gold bracket on every ship that matters, and
## pointers at the screen's edge to the ones you can't see.
func draw(d):
	var e: Dictionary = g.battle.cur
	if not g.battle.live(e) or not e.joined or str(e.bt.over) != "":
		return
	var ci: CanvasItem = d.ci
	var px := 1.0 / maxf(0.25, float(g.zoom))
	var me: Vector2 = g.S.player
	var far: Dictionary = {}
	g.titans.draw(d)
	for s in wanted(e):
		if not d.visible(s.p, 30.0):
			if far.is_empty() or (s.p as Vector2).distance_to(me) < (far.p as Vector2).distance_to(me):
				far = s
			continue
		var r: float = float(g.dogfight.HIT_R.get(g.dogfight.size_of(s), 14.0)) * 1.25 + 6.0 * px
		var l := 8.0 * px
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var c: Vector2 = s.p + q * r
			ci.draw_line(c, c - Vector2(q.x * l, 0), COL, 2.2 * px)
			ci.draw_line(c, c - Vector2(0, q.y * l), COL, 2.2 * px)
		if s.has("goal"):
			d.label(s.p + Vector2(0, r + 15.0 * px), str(NAMES[str(s.goal)]), COL, 9)
	if not far.is_empty():
		var to := ((far.p as Vector2) - me).normalized()
		var at := me + to * 112.0 * px
		var n := to.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([at + to * 12.0 * px, at + n * 7.0 * px, at - n * 7.0 * px]), COL)
		d.label(at + to * 28.0 * px, str(NAMES.get(str(far.get("goal", "")), "FLAGSHIP")), COL, 9)
