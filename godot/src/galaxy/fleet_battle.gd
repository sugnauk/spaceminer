extends RefCounted
## Fleet battles (war battles stage 3): when you are at the battle line of a
## galaxy event (galaxy_events.gd), the sim's siege is fought out as two fleets
## of warships, and what happens there is what happens to the siege. Reached
## as g.battle; gevents steps it for the event you are at. Plan:
## https://claude.ai/artifact/65Ht6FDUDqWE84hHPzChog sections 2 and 3.
##
##  * Size. Each side's sim strength (the attacking fleet, the garrison) sets
##    how many ships it has for the whole battle (force()). Only cap() ships
##    fly at once (60, 40 on the web; Settings > Display can change it), the
##    stronger side with more of them, and the rest arrive in waves.
##  * Lines. Three rows a side: a fighter screen in front, frigates and
##    destroyers behind it, the heavy ships and the commander's flagship at
##    the back. The rows close in with each phase (OFF): screen clash, the
##    line moves, capital clash.
##  * The sim is the score. A ship lost, whoever shot it, takes its weight
##    (WT) off its side's sim strength; while the battle is live the sim's own
##    attrition and garrison building there stop (c.pace 0, c.live). Leave and
##    the sim carries on from the strengths you left.
##  * A side at BREAK of its opening strength routs: its ships run and jump,
##    and outcome() hands the sim the result (galaxy_sim.battles applies it):
##    the attack is broken, or the system falls. Protected home regions never
##    fall, their attackers just go home.
##  * You are a small cog: line ships fight the line, and only budget() of
##    their screen come for you at once (2, up to 4 as your kills mount).
##
## State: e.bt on the event = {s0, u, cmd: per side; t, ph, wave, over, end}.
## s0 is the opening sim strength, u the sim strength per point of ship
## weight. Ship keys: ev, ev_side (galaxy_events), row (0 screen, 1 line, 2
## heavies), lat (place along the line), cmdr (a flagship), duel (after you),
## pact (your side), inb (jumping in), rout.
## The war arc's battles (factions/endgame.gd) have no siege behind them:
## their strengths are kept on the event (e.arc).

const FStyle := preload("res://src/factions/faction_style.gd")

const CAP := 60                # warships in the air at once
const CAP_WEB := 40
const FORCE_MIN := 24.0        # ships a side brings to the whole battle
const FORCE_MAX := 125.0
const FORCE_PER := 0.85        # ships per point of sim strength
const CLASH := 0.5             # a border clash at a protected home is this big
const WT := {"small": 1.0, "light": 1.6, "medium": 3.0, "heavy": 6.0, "capital": 10.0}
const AVG_WT := 2.0            # weight of an average ship in the mix
const CMD_WT := 8.0            # extra weight a flagship takes with it
const BREAK := 0.25            # a side routs at this share of its opening strength
const LIVE_MAX := 960.0        # the weaker side breaks off after this long
const WAVE_T := 16.0
const ROUT_T := 9.0            # seconds the losers run before they are gone
const PHASES := ["SCREEN CLASH", "THE LINE MOVES", "CAPITAL CLASH"]
const PHASE_SUB := ["The fighter screens meet in the middle", "Frigates and destroyers push forward", "The heavy ships and flagships close in"]
const PH_T := [170.0, 400.0]   # phase 2 and 3 start here, or sooner by losses
const PH_S := [0.74, 0.5]
const OFF := [[190.0, 560.0, 920.0], [150.0, 330.0, 760.0], [130.0, 270.0, 430.0]]   # row distance from the middle, by phase
const LAT := [640.0, 520.0, 360.0]
const HUNT := [560.0, 380.0, 360.0]    # how far from its place a row chases
const ROWS := [[24, 5, 1], [18, 9, 3], [17, 8, 5]]    # ships per row of 30, by phase
const SCREEN := ["fighter", "fighter", "interceptor", "gunship", "fighter", "corvette"]
const LINE := ["frigate", "destroyer", "destroyer", "frigate", "destroyer"]
const HEAVY := ["cruiser", "battleship", "cruiser", "carrier"]
const VS := [0.055, 0.06, 0.08]         # ship-to-ship damage by phase: stretches the battle to minutes
const TOUGH := 0.6              # of a mission raider's toughness: there are a lot of them
const PUNCH := 0.8
## The sim counts strength, not whose hulls: this evens out the Vharr's heavier
## guns and Concord shields between line ships, so equal strengths fight even.
const QUAL := {"vharr": 0.7, "concord": 0.95}
const FIELD := Vector2(-2800.0, -600.0)   # the middle, from the station (0, 0)
const OUT := Vector2(-1.0, 0.0)        # the attackers' side
const NEAR := 2600.0                   # this close to the middle, the battle is live
const FAR := 4200.0                    # further out than this, you have left it
const DUEL_R := 700.0

var g
var cur: Dictionary = {}       # the event being fought where you are
var rng := RandomNumberGenerator.new()
var duel_t := 0.0

func _init(game):
	g = game
	rng.seed = 6060

func cap() -> int:
	var n := int(g.settings.get("battle_ships", 0))
	if n <= 0:
		n = CAP_WEB if OS.has_feature("web") else CAP
	return clampi(n, 20, 150)

func field_pos(_wi: int) -> Vector2:
	return FIELD

# ------------------------------------------------------------- the score

func contested(e: Dictionary) -> Dictionary:
	return g.galaxy.state().contested.get(str(e.si), {})

func other(e: Dictionary, side: String) -> String:
	return str(e.def) if side == str(e.att) else str(e.att)

## A side's strength in the sim now.
func strength(e: Dictionary, side: String) -> float:
	if e.has("arc"):
		return float(e.arc.get(side, 0.0))
	if side == str(e.att):
		return float(contested(e).get("s", 0.0))
	return float(g.galaxy.state().strength.get(str(e.si), 0.0))

func set_strength(e: Dictionary, side: String, v: float):
	v = maxf(0.0, v)
	if e.has("arc"):
		e.arc[side] = v
	elif side == str(e.att):
		var c := contested(e)
		if not c.is_empty():
			c.s = v
	else:
		g.galaxy.state().strength[str(e.si)] = v

## Ships a side brings to the whole battle.
func force(e: Dictionary, side: String) -> float:
	var s := strength(e, side) * FORCE_PER
	if side == str(e.def) and not e.has("arc"):
		s *= sqrt(float(g.galaxy.defence_mult(int(e.si))))    # dug in on home ground
	if not e.has("arc") and g.galaxy.protected(int(e.si)):
		s *= CLASH
	return clampf(s, FORCE_MIN, FORCE_MAX)

## Share of its opening strength a side has left, 0..1.
func frac(e: Dictionary, side: String) -> float:
	if not e.has("bt"):
		return 1.0
	return clampf(strength(e, side) / maxf(0.01, float(e.bt.s0[side])), 0.0, 1.0)

func ships(e: Dictionary, side := "") -> Array:
	return (g.S.worlds[int(e.wi)].get("warships", []) as Array).filter(func(s): return int(s.get("ev", -1)) == int(e.id) and not s.get("disabled", false) \
		and (side == "" or str(s.ev_side) == side))

func weight(cls: String) -> float:
	return float(WT.get(str(g.combat.SIZE.get(cls, "small")), 1.0))

## Ship weight a side still has to send.
func reserve(e: Dictionary, side: String) -> float:
	var w := strength(e, side) / maxf(0.0001, float(e.bt.u[side]))
	for s in ships(e, side):
		w -= weight(str(s.cls)) + (CMD_WT if s.get("cmdr", false) else 0.0)
	return maxf(0.0, w)

## Ships a side keeps in the air: up to half the cap for the stronger one.
func in_air(e: Dictionary, side: String) -> int:
	var mine := float(e.bt.n[side])
	var n := cap() * 0.5 * clampf(mine / maxf(1.0, maxf(mine, float(e.bt.n[other(e, side)]))), 0.3, 1.0)
	return maxi(8, int(round(minf(n, mine * 0.5))))      # a small fleet holds half back

func waves(e: Dictionary, side: String) -> int:
	return int(ceil(reserve(e, side) / (maxf(1.0, in_air(e, side) * 0.3) * AVG_WT)))

func live(e: Dictionary) -> bool:
	return not e.is_empty() and e.has("bt") and bool(e.bt.get("live", false))

# ------------------------------------------------------------ the muster

## You reached the line: the fleets form up (or carry on where the sim left
## them, if you had been here before).
func muster(e: Dictionary):
	if not e.has("bt"):
		e.bt = {"s0": {}, "u": {}, "n": {}, "cmd": {}, "t": 0.0, "ph": 0, "wave": WAVE_T, "over": "", "end": 0.0}
		for side in [str(e.att), str(e.def)]:
			var s := maxf(1.0, strength(e, side))
			var n := force(e, side)
			set_strength(e, side, s)
			e.bt.s0[side] = s
			e.bt.n[side] = n
			e.bt.u[side] = s / (n * AVG_WT)
			e.bt.cmd[side] = true
	e.bt.live = true
	e.p = field_pos(int(e.wi))
	freeze(e, true)
	cur = e
	for side in [str(e.att), str(e.def)]:
		fill(e, side, true)
	flag(e)
	if not g.smoke:
		g.progress.show_banner("THE BATTLE OF " + str(place(e)).to_upper(), "%s · %d ships against %d" % [PHASES[int(e.bt.ph)].capitalize(), int(e.bt.n[str(e.att)]), int(e.bt.n[str(e.def)])], g.gevents.COL, 6)

func place(e: Dictionary) -> String:
	return str(g.db.planets[int(e.wi)].name) if e.has("arc") else str(g.db.systems[int(e.si)].name)

## While you fight it out, the sim leaves this battle alone.
func freeze(e: Dictionary, on: bool):
	var c := contested(e)
	if c.is_empty() or e.has("arc"):
		return
	c.pace = 0.0 if on else g.gevents.pace(e)
	if on:
		c.live = true
	else:
		c.erase("live")

## You left (or the event closed): the ships go, the sim takes it from here.
func pause(e: Dictionary):
	if not live(e):
		return
	e.bt.live = false
	freeze(e, false)
	g.gevents.clear_ships(e)
	if not cur.is_empty() and int(cur.id) == int(e.id):
		cur = {}

func sgn(e: Dictionary, side: String) -> float:
	return 1.0 if side == str(e.att) else -1.0

## Where a ship belongs in its line now.
func post(e: Dictionary, s: Dictionary) -> Vector2:
	var off: float = OFF[int(e.bt.ph)][int(s.row)]
	return e.p + OUT * sgn(e, str(s.ev_side)) * off + OUT.orthogonal() * float(s.lat)

func pick(e: Dictionary, side: String, row: int) -> String:
	if row == 0:
		return str(SCREEN[rng.randi() % SCREEN.size()])
	if row == 1:
		return str(LINE[rng.randi() % LINE.size()])
	# a small fleet has no battleships to send
	return str(HEAVY[rng.randi() % HEAVY.size()]) if float(e.bt.n[side]) >= 60.0 else "cruiser"

## Bring a side up to strength in the air. `first`: already formed up.
func fill(e: Dictionary, side: String, first := false) -> int:
	var have := ships(e, side)
	var rows := [0, 0, 0]
	for s in have:
		rows[int(s.get("row", 0))] += 1
	var want := in_air(e, side)
	var pool := reserve(e, side)
	var n := 0
	if have.is_empty() and first and bool(e.bt.cmd[side]):
		# the commander's own ship, by the size of the fleet
		var f := float(e.bt.n[side])
		var s := add(e, side, "dreadnought" if f >= 105.0 else ("battleship" if f >= 60.0 else "cruiser"), 2, first)
		s.cmdr = true
		s.lat = 0.0
		s.p = post(e, s)
		rows[2] += 1
		pool -= weight(str(s.cls)) + CMD_WT
		n += 1
	while have.size() + n < want and pool > 0.0:
		var row := 0
		for r in [2, 1]:
			if rows[r] < int(round(float(ROWS[int(e.bt.ph)][r]) * want / 30.0)):
				row = r
				break
		var k := pick(e, side, row)
		if weight(k) > pool + 1.0:
			row = 0
			k = "fighter"
		add(e, side, k, row, first)
		rows[row] += 1
		pool -= weight(k)
		n += 1
	return n

func add(e: Dictionary, side: String, k: String, row: int, first: bool) -> Dictionary:
	var s: Dictionary = g.combat.spawn(int(e.wi), side, k, e.p)
	g.combat.toughen(s, int(e.tier), false)
	s.tough = maxf(1.0, float(s.tough) * TOUGH)
	s.punch = maxf(1.0, float(s.punch) * PUNCH)
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)
	s.ev = int(e.id)
	s.ev_side = side
	s.row = row
	s.lat = rng.randf_range(-LAT[row], LAT[row])
	s.cool = 1.0e9            # carriers: the waves are its fighters
	s.state = "line"
	s.p = post(e, s)
	if not first:
		s.p += OUT * sgn(e, side) * rng.randf_range(700.0, 900.0)
		s.inb = 5.0
		if not g.smoke:
			g.rings.append({"p": s.p, "r": 6.0, "max": 70.0, "life": 0.5, "col": Color("#bfe6ff")})
	s.a = (-OUT * sgn(e, side)).angle()
	s.home = s.p
	flag_ship(e, s)
	return s

## Who is on whose side, as your guns and the law see it.
func flag_ship(e: Dictionary, s: Dictionary):
	s.erase("pact")
	s.erase("aggro")
	if e.joined:
		if str(s.ev_side) == str(e.foe):
			s.aggro = true
		else:
			s.pact = true
			s.erase("duel")

func flag(e: Dictionary):
	for s in ships(e):
		flag_ship(e, s)

## Damage between line ships (combat.step_world): their hull and guns are
## toughened for your sake, so this evens that out and sets the pace.
func vs_mult(s: Dictionary) -> float:
	var ph := int(cur.bt.ph) if live(cur) else 0
	return float(VS[ph]) * float(QUAL.get(str(s.fac), 1.0)) * float(s.get("tough", 1.0)) / maxf(0.1, float(s.get("punch", 1.0)))

# ------------------------------------------------------------- the losses

## A ship of this battle is gone (destroyed, or left drifting).
func on_down(e: Dictionary, side: String, cls: String, cmdr := false):
	if not e.has("bt") or not e.bt.u.has(side):
		return
	var w := weight(cls) + (CMD_WT if cmdr else 0.0)
	set_strength(e, side, strength(e, side) - w * float(e.bt.u[side]))
	if cmdr:
		e.bt.cmd[side] = false
		if not g.smoke:
			g.progress.show_banner("%s FLAGSHIP DOWN" % fac(side).to_upper(), commander(side), g.factions.color(side), 4)
	check(e)

func check(e: Dictionary):
	if str(e.bt.over) != "":
		return
	for side in [str(e.att), str(e.def)]:
		if frac(e, side) <= BREAK:
			rout(e, side)
			return

func fac(f: String) -> String:
	return g.gevents.fac_short(f)

func commander(f: String) -> String:
	var pp = g.get("people")
	var k: String = pp.admiral_of(f) if pp != null else ""
	return str(pp.name_of(k)) if k != "" else fac(f) + " commander"

## A side breaks: its ships run for their own edge and jump.
func rout(e: Dictionary, side: String):
	e.bt.over = other(e, side)
	e.bt.end = ROUT_T
	for s in ships(e, side):
		s.rout = rng.randf_range(3.5, ROUT_T - 1.0)
		s.erase("duel")
		s.tid = -1
	if not g.smoke:
		var mine: bool = e.joined and side == str(e.ally)
		g.progress.show_banner("THE %s FLEET BREAKS" % fac(side).to_upper(), "Your side is pulling out" if mine else "The %s hold the field" % fac(str(e.bt.over)), Color("#ff8a4a") if mine else Color("#8fe07a"), 5)

## Hand the result to the sim. The next galaxy_sim.battles() pass (run here
## with no time in it) breaks off the attack or changes the system's holder.
func outcome(e: Dictionary):
	var win := str(e.bt.over)
	freeze(e, false)
	if e.has("arc"):
		return
	var s: Dictionary = g.galaxy.state()
	var k := str(e.si)
	var c := contested(e)
	if c.is_empty():
		return
	c.erase("pace")
	if win == str(e.att):
		if g.galaxy.protected(int(e.si)):
			c.t = 999.0        # a home region holds: the raiders go home
		else:
			s.strength[k] = 0.0
			c.s = maxf(1.0, float(c.s))
	else:
		var back := str(c.get("from", -1))
		if str(s.owner.get(back, "")) == str(e.att):
			s.strength[back] = float(s.strength.get(back, 0.0)) + float(c.s)
		c.s = 0.0
	g.gsim.battles(0.0, false)

# ----------------------------------------------------------------- stepping

## Every frame for the event at the planet you are at.
func step(e: Dictionary, dt: float):
	var d: float = (g.S.player as Vector2).distance_to(field_pos(int(e.wi)))
	if not live(e):
		if d < NEAR:
			muster(e)
		return
	cur = e
	if d > FAR and not g.combat.flag_down():
		pause(e)
		return
	var b: Dictionary = e.bt
	b.t = float(b.t) + dt
	if str(b.over) != "":
		b.end = float(b.end) - dt
		if float(b.end) <= 0.0:
			finish(e)
		return
	var low := minf(frac(e, str(e.att)), frac(e, str(e.def)))
	var ph := int(b.ph)
	if ph < 2 and (float(b.t) > float(PH_T[ph]) or low < float(PH_S[ph])):
		b.ph = ph + 1
		b.wave = 0.0
		if not g.smoke:
			g.progress.show_banner(PHASES[ph + 1], PHASE_SUB[ph + 1], g.gevents.COL, 4)
	b.wave = float(b.wave) - dt
	if float(b.wave) <= 0.0:
		b.wave = WAVE_T
		for side in [str(e.att), str(e.def)]:
			fill(e, side)
	duel_t -= dt
	if duel_t <= 0.0:
		duel_t = 0.5
		duels(e)
		adrift(e)
		check(e)      # contracts and other work here can break a side too
	if float(b.t) > LIVE_MAX and str(b.over) == "":
		rout(e, str(e.att) if frac(e, str(e.att)) <= frac(e, str(e.def)) else str(e.def))

func finish(e: Dictionary):
	var win := str(e.bt.over)
	outcome(e)
	if not g.smoke:
		for s in ships(e):
			g.rings.append({"p": s.p, "r": 6.0, "max": 60.0, "life": 0.4, "col": Color("#bfe6ff")})
		g.audio.play("warp", e.p, -6.0)
	e.bt.live = false
	cur = {}
	g.gevents.close(e, win)

## Ships knocked out rather than destroyed are out of the battle: they count
## as lost, and as your kill, and stay behind to strip or board.
func adrift(e: Dictionary):
	for s in g.S.worlds[int(e.wi)].get("warships", []):
		if int(s.get("ev", -1)) != int(e.id) or not s.get("disabled", false):
			continue
		var side := str(s.ev_side)
		for k in ["ev", "ev_side", "row", "duel", "pact"]:
			s.erase(k)
		on_down(e, side, str(s.cls), s.get("cmdr", false))
		g.gevents.credit(e, side, str(s.cls))

# -------------------------------------------------------------- after you

## How many enemies may come for you at once: more as you make a name.
func budget(e: Dictionary) -> int:
	return 2 + (1 if int(e.kills) >= 3 else 0) + (1 if int(e.kills) >= 7 else 0)

func duels(e: Dictionary):
	var me: Vector2 = g.S.player
	var hide: bool = not e.joined or g.combat.flag_down() or (g.get("abilities") != null and g.abilities.cloaked())
	var n := 0
	var pool: Array = []
	for s in ships(e, str(e.foe)):
		var d: float = (s.p as Vector2).distance_to(me)
		if s.has("duel"):
			if hide or d > DUEL_R * 1.6 or n >= budget(e):
				s.erase("duel")
				s.state = "line"
			else:
				n += 1
		elif d < DUEL_R and int(s.get("row", 0)) == 0 and not s.has("rout") and not s.has("inb"):
			pool.append([d, s])
	if hide or n >= budget(e):
		return
	pool.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for x in pool.slice(0, budget(e) - n):
		x[1].duel = true
		x[1].tid = -1

# --------------------------------------------------------------------- AI

## A line ship's frame (combat.ai_ship). False: it is after you, and flies
## and fires like any hostile.
func ai(_wi: int, w: Dictionary, s: Dictionary, dt: float) -> bool:
	if not live(cur) or int(s.ev) != int(cur.id):
		return true
	if s.has("rout"):
		s.rout = float(s.rout) - dt
		steer(s, s.p + OUT * sgn(cur, str(s.ev_side)) * 900.0, dt, 1.4)
		s.tid = -1
		if float(s.rout) <= 0.0:
			if not g.smoke:
				g.rings.append({"p": s.p, "r": 6.0, "max": 60.0, "life": 0.4, "col": Color("#bfe6ff")})
			gone.append(s)
		return true
	if s.has("duel"):
		return false
	s.state = "line"
	var at := post(cur, s)
	if s.has("inb"):
		s.inb = float(s.inb) - dt
		steer(s, at, dt, 2.6)
		if float(s.inb) <= 0.0 or (s.p as Vector2).distance_to(at) < 120.0:
			s.erase("inb")
		return true
	var row := int(s.row)
	var t: Dictionary = g.combat.find(w, int(s.tid))
	if g.combat.needs_target(s, t, dt):
		t = g.combat.nearest_enemy(w, s, s.p, float(HUNT[row]) + 200.0)
		s.tid = int(t.get("id", -1))
	if t.is_empty() or (t.p as Vector2).distance_to(at) > float(HUNT[row]) + g.combat.reach(s):
		if (s.p as Vector2).distance_to(at) > 60.0:
			steer(s, at, dt, 1.0)
		else:
			steer(s, s.p + OUT * -sgn(cur, str(s.ev_side)) * 60.0, dt, 0.12)
		return true
	var d: float = (t.p as Vector2).distance_to(s.p)
	if row == 0:
		# fighters make passes: in on the nose, past it, out and round again
		s.pass_t = float(s.get("pass_t", 0.0)) - dt
		if float(s.pass_t) > 0.0:
			steer(s, s.p + Vector2.from_angle(float(s.get("pass_a", s.a))) * 200.0, dt, 1.0)
		else:
			steer(s, t.p, dt, 0.9)
			if d < 70.0:
				s.pass_t = rng.randf_range(0.8, 1.5)
				s.pass_a = float(s.a) + (0.9 if int(s.id) % 2 == 0 else -0.9)
	elif d > g.combat.reach(s) * 0.75:
		steer(s, t.p, dt, 0.8)
	else:
		s.a = lerp_angle(float(s.a), ((t.p as Vector2) - s.p).angle(), minf(1.0, dt * 0.8))
	return true

var gone: Array = []           # ships that jumped this frame (sweep())

## Take out the ships that jumped, once combat.step_world is off the list.
func sweep(w: Dictionary):
	for s in gone:
		w.warships.erase(s)
	gone.clear()

func steer(s: Dictionary, to: Vector2, dt: float, k: float):
	var turn: float = g.dogfight.TURN.get(g.dogfight.size_of(s), 2.0)
	var a := float(s.a)
	a += clampf(wrapf((to - s.p).angle() - a, -PI, PI), -turn * dt, turn * dt)
	s.a = a
	s.p = s.p + Vector2.from_angle(a) * float(g.combat.cls(str(s.cls)).spd) * k * lerpf(0.35, 1.0, g.combat.esub(s, "engines")) * dt

# ------------------------------------------------------------------ hailing

## Close to a fleet you have not joined: enlist with its commander (the
## interact key). {} when there is nobody to hail.
func hail() -> Dictionary:
	if not live(cur) or cur.joined or str(cur.bt.over) != "" or int(cur.wi) != int(g.S.current):
		return {}
	var best: Dictionary = {}
	var bd := 900.0
	for s in ships(cur):
		var d: float = (s.p as Vector2).distance_to(g.S.player)
		if d < bd and g.gevents.can_join(str(s.ev_side)):
			bd = d
			best = s
	if best.is_empty():
		return {}
	var side := str(best.ev_side)
	var id := int(cur.id)
	return {"kind": "enlist", "text": "Hail %s: fight for the %s" % [commander(side), fac(side)], "short": "ENLIST", "pos": best.p, "held": "",
		"run": func(): return g.gevents.join(id, side)}

# --------------------------------------------------------------------- UI

## The front bar's numbers ({} when no battle is on): your side on the left.
func front() -> Dictionary:
	if not live(cur) or int(cur.wi) != int(g.S.current):
		return {}
	var l := str(cur.ally) if cur.joined else str(cur.def)
	var out := {"phase": PHASES[int(cur.bt.ph)] if str(cur.bt.over) == "" else "%s ROUTED" % fac(other(cur, str(cur.bt.over))).to_upper(), "joined": bool(cur.joined),
		"kills": int(cur.kills), "cr": g.fmt(float(cur.bonds)), "sides": []}
	for side in [l, other(cur, l)]:
		out.sides.append({"name": fac(side).to_upper(), "col": g.factions.color(side), "frac": clampf((frac(cur, side) - BREAK) / (1.0 - BREAK), 0.0, 1.0),
			"ships": ships(cur, side).size(), "waves": waves(cur, side)})
	return out

## Voxel pass: the rest of the war, far out beyond both flanks. Only drawn.
func draw_voxel(v):
	if not live(cur):
		return
	var t := float(g.time)
	for i in range(12):
		var side := str(cur.att) if i % 2 == 0 else str(cur.def)
		var sg := sgn(cur, side)
		var flank := 1.0 if i % 4 < 2 else -1.0
		var q: Vector2 = cur.p + OUT * sg * (260.0 + 90.0 * (i % 3)) + OUT.orthogonal() * flank * (980.0 + 130.0 * (i / 4))
		q += Vector2(sin(t * 0.05 + i) * 40.0, cos(t * 0.04 + i * 2.0) * 25.0)
		if not g.drawer.visible(q, 260.0) or g.drawer.behind(q):
			continue
		var k: String = ["battleship", "destroyer", "cruiser"][i % 3]
		var nm: String = FStyle.ship(side, k)
		if v.has_sprite(nm):
			v.put(nm, q, (-OUT * sg).angle(), 0.45)
		if fposmod(t * 0.7 + i * 0.37, 1.0) < 0.16:
			g.vworld.faction_beam(side, q, q - OUT * sg * (440.0 + 60.0 * (i % 4)) + Vector2(0, 40.0 * sin(i * 3.0 + floorf(t * 0.7))), 0.9)

## 2D pass: a mark over every ship so you can tell the sides apart, the
## flagships named.
func draw(d):
	if not live(cur):
		return
	var ci: CanvasItem = d.ci
	var px := 1.0 / maxf(0.25, float(g.zoom))
	for s in ships(cur):
		if not d.visible(s.p, 60.0) or d.behind(s.p):
			continue
		var side := str(s.ev_side)
		var col: Color = g.factions.color(side)
		if cur.joined:
			col = Color("#6fe0a0") if side == str(cur.ally) else (Color("#ff4a3a") if s.has("duel") else Color("#ff8a6a"))
		var r: float = g.dogfight.HIT_R.get(g.dogfight.size_of(s), 14.0)
		var top: Vector2 = s.p + Vector2(0, -r * 1.3 - 12.0 * px)
		var k := (7.0 if s.has("duel") or s.get("cmdr", false) else 4.5) * px
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-k, -k), top + Vector2(k, -k), top + Vector2(0, k * 0.6)]), Color(col, 0.85))
		if s.get("cmdr", false):
			d.label(top + Vector2(0, -14.0 * px), "%s · FLAGSHIP" % commander(side).to_upper(), col, 10)
