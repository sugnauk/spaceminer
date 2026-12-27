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
##  * Safety (stage 4). Behind your heavy ships lies the safe line
##    (safe_pos()): nobody hunts you there, and your side patches hull,
##    shields and subsystems. Lose your ship and an escape pod takes you out
##    untouched (eject(), step_pod()): back aboard your capital when it is
##    parked here, to fly it or launch another ship from its bay; otherwise to
##    the med bay, and the battle is over for you.
##  * Pay is banked as it happens: kills (gevents.credit) and assists
##    (gevents.assist), yours however it ends. The victory bonus takes a side
##    that wins and you still in the fight, or gone no sooner than the capital
##    clash; each ship you lose takes LOSS_CUT off it (bonus_share()).
##
##  * Objectives and the capital duel (stage 6) are in battle_goals.gd, war
##    ranks in factions/war_ranks.gd, a siege's giant ships and the wrecks
##    round every battle in titans.gd.
##
## Event keys (stage 4): assists, losses, out (shot down with no capital
## here), left_ph (the phase you flew off in).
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
const SIEGE_OFF := 1.3                 # a siege's field is this much deeper
const SIEGE_LAT := 1.7                 # and wider
const HUNT := [560.0, 380.0, 360.0]    # how far from its place a row chases
const ROWS := [[24, 5, 1], [18, 9, 3], [17, 8, 5]]    # ships per row of 30, by phase
const SCREEN := ["fighter", "fighter", "interceptor", "gunship", "fighter", "corvette"]
const LINE := ["frigate", "destroyer", "destroyer", "frigate", "destroyer"]
const HEAVY := ["cruiser", "battleship", "cruiser", "carrier"]
const VS := [0.055, 0.065, 0.11]         # ship-to-ship damage by phase: stretches the battle to minutes
## How much the line ships can take and how hard they hit, by the rank of the
## ship you fly (payscale.flying_rank): tuned with the mission bot so that a
## steady pilot gets 4 to 8 kills whatever they fly. Between line ships it
## cancels out (vs_mult).
const TOUGH := [1.6, 12.0, 15.0, 14.0, 8.0]
const PUNCH := [0.7, 1.3, 1.6, 1.8, 2.0]
const HIT_K := [0.55, 0.85, 1.0, 1.0, 1.0]     # what a hit on you counts for in a battle: small ships die to bursts
const OWN_HIT := 0.1           # their damage to other ships of yours (wingmen, a parked capital)
const OWN_TOUGH := 2.2         # and what those find a line ship's toughness to be
## The sim counts strength, not whose hulls: this evens out the Vharr's heavier
## guns and Concord shields between line ships, so equal strengths fight even.
const QUAL := {"vharr": 0.7, "concord": 0.95}
const FIELD := Vector2(-2800.0, -600.0)   # the middle, from the station (0, 0)
const OUT := Vector2(-1.0, 0.0)        # the attackers' side
const NEAR := 2600.0                   # this close to the middle, the battle is live
const FAR := 4200.0                    # further out than this, you have left it
const DUEL_R := 700.0
const LINE_MSL := 5.0          # their whole line sends you one missile, or a pair, this often
const CAST_GAP := 6.0          # seconds between their abilities on you (foe_abilities.gd)
const SAFE_PD := 2.5           # missiles a second your line's point defence stops, each
const EASE_HULL := 0.5         # below this hull only one presses you, and none once you hold fire and run
const SAFE_BACK := 230.0       # the safe line lies this far behind your heavy ships
const SAFE_R := 260.0
const SAFE_CALM := 1.5         # seconds without a hit before the patching starts
const SAFE_HULL := 0.06        # share of the hull patched a second
const SAFE_SH := 0.15
const SAFE_SCAR := 0.02        # structural damage mended a second, down to SCAR_LEFT:
const SCAR_LEFT := 0.15        # the rest is a dock's work
const SAFE_CAP := 0.012        # and of a capital parked there
const CAP_WARN := 0.25         # your capital at this hull: warned to pull back
const POD_HOME := 14.0         # seconds the pod flies to your capital
const POD_OUT := 6.0           # and to your side's line, without one
const PREP_T := 15.0           # then the next bay ship takes this long to ready
const LOSS_CUT := 0.2          # off the victory bonus for each ship you lose
const BONUS_MIN := 0.4
const CHARGE_KEEP := 0.75      # of the war charge left after losing a ship
const APART_T := 0.1           # seconds between looks at who lies over whom (part())
const APART_K := 1.15          # room kept round a hull, times its size
const APART_V := [150.0, 70.0, 55.0]   # at most this fast out of each other's way, by row
const ASSIST_T := 12.0         # your hits count as an assist for this long
const ASSIST_DMG := 0.1        # if they did this share of its hull

var g
var cur: Dictionary = {}       # the event being fought where you are
var rng := RandomNumberGenerator.new()
var duel_t := 0.0
var msl_t := 0.0
var msl_id := -1
var pod: Dictionary = {}       # your escape pod: {t, dur, from, a, home, who, lost}
var prep := 0.0                # until the capital's next bay ship is ready
var cap_warned := false
var apart_t := 0.0
var shoves: Array = []         # [ship, velocity]: easing out of another's hull

func _init(game):
	g = game
	rng.seed = 6060

func cap() -> int:
	var n := int(g.settings.get("battle_ships", 0))
	if n <= 0:
		n = CAP_WEB if OS.has_feature("web") else CAP
	return clampi(n, 20, 150)

## Where a battle at planet wi is fought (beside its war base, if it has one).
func field_pos(wi: int) -> Vector2:
	return g.msiege.field_at(wi)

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
	if not e.has("arc") and g.galaxy.protected(int(e.si)) and not g.titans.big(e):
		s *= CLASH
	if not e.has("arc"):
		s *= g.mothers.war_k(side)      # its mothership is lost
	return clampf(s, FORCE_MIN, FORCE_MAX)

## Share of its opening strength a side has left, 0..1.
func frac(e: Dictionary, side: String) -> float:
	if not e.has("bt"):
		return 1.0
	return clampf(strength(e, side) / maxf(0.01, float(e.bt.s0[side])), 0.0, 1.0)

## The ships of a battle, or of one side (not a flagship's pylons or a
## titan's parts: battle_goals.gd PARTS).
func ships(e: Dictionary, side := "") -> Array:
	return (g.S.worlds[int(e.wi)].get("warships", []) as Array).filter(func(s): return int(s.get("ev", -1)) == int(e.id) and not s.get("disabled", false) and not str(s.get("goal", "")) in g.bgoals.PARTS \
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
	n *= g.titans.air_k(e, side)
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
	e.erase("left_ph")
	g.msiege.join(e)
	e.p = g.msiege.field(e)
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
	if str(e.bt.over) == "":
		e.left_ph = int(e.bt.ph)
		if e.joined and not e.get("out", false) and int(e.kills) + int(e.get("assists", 0)) > 0:
			g.notify("You leave the battle with ₢%s banked. %s" % [g.fmt(float(e.bonds)), "The victory bonus is still yours if your side wins" if bonus_share(e) > 0.0 \
				else "Leave once the capital clash is on to keep a share in the victory bonus"], g.gevents.COL)
	g.msiege.on_pause(e)
	freeze(e, false)
	g.bgoals.drop(e)
	g.titans.clear()
	g.gevents.clear_ships(e)
	if not cur.is_empty() and int(cur.id) == int(e.id):
		cur = {}

func sgn(e: Dictionary, side: String) -> float:
	return 1.0 if side == str(e.att) else -1.0

## How far from the middle a row stands now. A siege is fought over a much
## bigger field, across the titans.
func off_at(e: Dictionary, row: int) -> float:
	return float(OFF[int(e.bt.ph)][row]) * (SIEGE_OFF if g.titans.big(e) else 1.0)

## Where a ship belongs in its line now.
func post(e: Dictionary, s: Dictionary) -> Vector2:
	var off := off_at(e, int(s.row))
	if s.get("cmdr", false) and int(e.bt.ph) >= 2 and not g.titans.big(e):
		off = g.bgoals.DUEL_OFF        # the flagships come forward for the capital duel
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
	if g.wfinale.spent(e, side):
		return 0
	var have := ships(e, side)
	var rows := [0, 0, 0]
	for s in have:
		rows[int(s.get("row", 0))] += 1
	var want := in_air(e, side)
	var pool := reserve(e, side)
	var n := 0
	if have.is_empty() and first and bool(e.bt.cmd[side]):
		# the commander's own ship, by the size of the fleet (a story's is the biggest there is)
		var f := float(e.bt.n[side]) if not e.has("story") else FORCE_MAX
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
	var rank := clampi(g.pay.flying_rank(), 0, TOUGH.size() - 1)
	s.tough = float(TOUGH[rank])
	s.punch = float(PUNCH[rank])
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)
	s.ev = int(e.id)
	s.ev_side = side
	if e.has("story") and side == str(e.foe) and g.finale.foe_name(str(e.story)) != "":
		s.band = g.finale.foe_name(str(e.story))
	s.row = row
	s.lat = free_lat(e, s, row)
	s.cool = 1.0e9            # carriers: the waves are its fighters
	s.state = "line"
	s.p = post(e, s)
	var bay: Vector2 = g.titans.launch(e, side) if not first and row == 0 else Vector2.INF
	if bay == Vector2.INF and not first and row == 0:
		bay = g.msiege.launch(e, side)
	if bay != Vector2.INF:
		s.p = bay              # out of its titan's hangar
		s.inb = 4.0
	elif not first:
		s.p += OUT * sgn(e, side) * rng.randf_range(700.0, 900.0)
		s.inb = 5.0
		if not g.smoke:
			g.rings.append({"p": s.p, "r": 6.0, "max": 70.0, "life": 0.5, "col": Color("#bfe6ff")})
	s.a = (-OUT * sgn(e, side)).angle()
	s.home = s.p
	flag_ship(e, s)
	return s

## A place along its row for a new ship: the roomiest of a few, so a row
## stands side by side and not in a heap.
func free_lat(e: Dictionary, s: Dictionary, row: int) -> float:
	var wide: float = LAT[row] * (SIEGE_LAT if g.titans.big(e) else 1.0)
	var u := rng.randf()
	var best := 0.0
	var room := -1.0
	var mates := ships(e, str(s.ev_side)).filter(func(o): return int(o.id) != int(s.id) and int(o.get("row", -1)) == row and o.has("lat"))
	for i in range(12):
		var at := lerpf(-wide, wide, fposmod(u + i * 0.382, 1.0))
		var near := INF
		for o in mates:
			near = minf(near, absf(float(o.lat) - at))
		if near > room:
			room = near
			best = at
	return best

## Ships of a kind keep out of each other: whoever lies over another's hull is
## eased aside, the smaller one more, a flagship not at all. Fighters still
## cross over the big ships. Looked at APART_T apart, moved every frame.
func part(e: Dictionary, dt: float):
	apart_t -= dt
	if apart_t <= 0.0:
		apart_t = APART_T
		shoves = _shoves(e)
	for x in shoves:
		x[0].p = (x[0].p as Vector2) + (x[1] as Vector2) * dt

func _shoves(e: Dictionary) -> Array:
	var all: Array = []            # [left edge, right edge, ship, half size, small, push]
	for s in ships(e):
		var h: Vector2 = g.dogfight.half(s) * APART_K
		var x: float = (s.p as Vector2).x
		all.append([x - h.length(), x + h.length(), s, h, int(s.get("row", 0)) == 0, Vector2.ZERO])
	all.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for i in range(all.size()):
		var a: Array = all[i]
		for j in range(i + 1, all.size()):
			var b: Array = all[j]
			if float(b[0]) > float(a[1]):
				break              # sorted by left edge: nobody further on reaches it
			if a[4] != b[4]:
				continue
			var off := _overlap(a[2], a[3], b[2], b[3])
			if off == Vector2.ZERO:
				continue
			var ma := INF if a[2].get("cmdr", false) else (a[3] as Vector2).x * (a[3] as Vector2).y
			var mb := INF if b[2].get("cmdr", false) else (b[3] as Vector2).x * (b[3] as Vector2).y
			var k := 0.5 if ma == mb else (0.0 if ma == INF else (1.0 if mb == INF else mb / (ma + mb)))
			a[5] -= off * k
			b[5] += off * (1.0 - k)
	var out: Array = []
	for a in all:
		if a[5] != Vector2.ZERO:
			out.append([a[2], ((a[5] as Vector2) * 3.0).limit_length(APART_V[clampi(int(a[2].get("row", 0)), 0, 2)])])
	return out

## The shortest way to move b clear of a's hull, ZERO when they are clear.
func _overlap(a: Dictionary, ha: Vector2, b: Dictionary, hb: Vector2) -> Vector2:
	var d: Vector2 = (b.p as Vector2) - (a.p as Vector2)
	if d.length_squared() > (ha.length() + hb.length()) * (ha.length() + hb.length()):
		return Vector2.ZERO
	if d.length_squared() < 1.0:
		d = Vector2.from_angle(float(int(a.id) * 2.4))      # one on top of the other
	var best := Vector2.ZERO
	var low := INF
	for ang in [float(a.a), float(a.a) + PI * 0.5, float(b.a), float(b.a) + PI * 0.5]:
		var ax := Vector2.from_angle(ang)
		var reach := 0.0
		for q in [[float(a.a), ha], [float(b.a), hb]]:
			reach += absf(q[1].x * cos(q[0] - ang)) + absf(q[1].y * sin(q[0] - ang))
		var gap := reach - absf(d.dot(ax))
		if gap <= 0.0:
			return Vector2.ZERO
		if gap < low:
			low = gap
			best = ax * gap * (1.0 if d.dot(ax) >= 0.0 else -1.0)
	return best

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
func vs_mult(s: Dictionary, t: Dictionary) -> float:
	if not s.has("row"):
		return g.bgoals.guard(t, t.has("goal")) * float(t.get("tough", 1.0)) / OWN_TOUGH      # yours, on a line ship
	if not t.has("row"):
		return OWN_HIT / maxf(0.1, float(s.get("punch", 1.0)))
	var ph := int(cur.bt.ph) if live(cur) else 0
	return g.bgoals.guard(t, false) * g.bgoals.line_k(t) * float(VS[ph]) * float(QUAL.get(str(s.fac), 1.0)) * float(s.get("tough", 1.0)) / maxf(0.1, float(s.get("punch", 1.0)))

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
		if g.finale.hold_line(e, side) or g.wfinale.hold_line(e, side):
			continue           # a story's flagship: they stand until you have been aboard
		if frac(e, side) <= BREAK and not g.titans.holds(e, side):
			rout(e, side)
			return

func fac(f: String) -> String:
	if live(cur):
		return g.gevents.side_name(cur, f)
	return g.gevents.fac_short(f)

func commander(f: String) -> String:
	if live(cur) and cur.has("story") and f == str(cur.foe):
		return g.finale.target_name(cur)
	var pp = g.get("people")
	var k: String = pp.admiral_of(f) if pp != null else ""
	return str(pp.name_of(k)) if k != "" else fac(f) + " commander"

## A side breaks: its ships run for their own edge and jump.
func rout(e: Dictionary, side: String):
	if g.msiege.stand(e, side):
		return                 # its mothership goes first
	e.bt.over = other(e, side)
	e.bt.end = ROUT_T
	e.bt.lost = 0          # ships gone on both sides: the wrecks left here (legacy.gd)
	for f in e.bt.n:
		e.bt.lost += int(float(e.bt.n[f]) * (1.0 - frac(e, str(f))))
	g.bgoals.on_rout(e)
	g.titans.on_rout(e, side)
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
	var d: float = (g.S.player as Vector2).distance_to(g.msiege.field(e))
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
	g.titans.step(e, dt)
	g.msiege.step(e, dt)
	g.wfinale.step(e, dt)
	if str(b.over) != "":
		b.end = float(b.end) - dt
		if float(b.end) <= 0.0:
			finish(e)
		return
	var low := minf(frac(e, str(e.att)), frac(e, str(e.def)))
	var ph := int(b.ph)
	if ph < 2 and (float(b.t) > float(PH_T[ph]) * g.finale.pace(e) or low < float(PH_S[ph])):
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
	msl_t -= dt
	if duel_t <= 0.0:
		duel_t = 0.5
		duels(e)
		cap_watch()
		adrift(e)
		check(e)      # contracts and other work here can break a side too
	safe_step(e, dt)
	part(e, dt)
	g.bgoals.step(e, dt)
	g.ults.step_cmd(e, dt)
	g.finale.step(e, dt)
	if float(b.t) > LIVE_MAX and not e.has("story") and not e.has("last") and str(b.over) == "":
		rout(e, str(e.att) if frac(e, str(e.att)) <= frac(e, str(e.def)) else str(e.def))

func finish(e: Dictionary):
	var win := str(e.bt.over)
	outcome(e)
	if not g.smoke:
		for s in ships(e):
			g.rings.append({"p": s.p, "r": 6.0, "max": 60.0, "life": 0.4, "col": Color("#bfe6ff")})
		g.audio.play("warp", e.p, -6.0)
	e.bt.live = false
	g.titans.clear()
	cur = {}
	g.gevents.close(e, win)

## Ships knocked out rather than destroyed are out of the battle: they count
## as lost, and as your kill, and stay behind to strip or board.
func adrift(e: Dictionary):
	for s in g.S.worlds[int(e.wi)].get("warships", []):
		if int(s.get("ev", -1)) != int(e.id) or not s.get("disabled", false):
			continue
		var side := str(s.ev_side)
		var goal := str(s.get("goal", ""))
		for k in ["ev", "ev_side", "row", "duel", "pact", "goal"]:
			s.erase(k)
		if goal != "":
			g.bgoals.on_down(e, side, goal, true, false)
		if s.get("cmdr", false):
			g.bgoals.on_flagship(e, side, true, false)
		on_down(e, side, str(s.cls), s.get("cmdr", false))
		g.gevents.credit(e, side, str(s.cls))

# -------------------------------------------------------------- after you

## How many enemies may come for you at once: more as you make a name.
func budget(e: Dictionary) -> int:
	if g.wfinale.charmed(e):
		return 0
	if g.combat.flag_hp() < g.combat.flag_max() * EASE_HULL:
		return 1
	var streak := int(e.kills) - int(e.get("streak0", 0))      # since you last lost a ship
	return 2 + (1 if streak >= 3 else 0) + (1 if streak >= 7 else 0)

func hit_k() -> float:
	return float(HIT_K[clampi(g.pay.flying_rank(), 0, HIT_K.size() - 1)]) * (g.titans.COVER_K if g.titans.cover() else 1.0) if live(cur) and cur.joined else 1.0

## Badly hurt and no longer shooting: they let you go and turn on the line.
func running() -> bool:
	return g.combat.flag_hp() < g.combat.flag_max() * EASE_HULL and not g.dogfight.trigger_held

## May this line ship work on a missile for you (pilot.enemy_missiles)? One at
## a time out of the whole line: with thirty of them each firing when it
## could, missiles killed you in half a minute.
func may_missile(s: Dictionary) -> bool:
	if s.has("goal") or not live(cur) or in_safe(cur) or running() or g.titans.cover():
		return false
	if msl_t > 0.0:
		return false
	var d: float = (s.p as Vector2).distance_to(g.S.player)
	if msl_id < 0 or g.combat.find(g.world(), msl_id).is_empty():
		msl_id = int(s.id) if d < DUEL_R else -1
	elif int(s.id) == msl_id and d > DUEL_R:
		msl_id = -1            # out of reach: someone else's turn
	return int(s.id) == msl_id

## It fires: the next one has to wait. Returns how many leave the tubes.
func missile_away(n: int) -> int:
	msl_t = LINE_MSL
	msl_id = -1
	return mini(n, 2)

func duels(e: Dictionary):
	var me: Vector2 = g.S.player
	var hide: bool = not e.joined or g.combat.flag_down() or (g.get("abilities") != null and g.abilities.cloaked()) \
		or in_safe(e) or running() or (g.get("aboard") != null and g.aboard.active())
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
		elif d < DUEL_R and int(s.get("row", 0)) == 0 and not s.has("rout") and not s.has("inb") and not s.has("goal"):
			pool.append([d, s])
	if hide or n >= budget(e):
		return
	pool.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for x in pool.slice(0, budget(e) - n):
		x[1].duel = true
		x[1].tid = -1

# ------------------------------------------------------------ the safe line

## The middle of your side's safe line, behind its heavy ships.
func safe_pos(e: Dictionary) -> Vector2:
	var to: float = off_at(e, 2) + SAFE_BACK
	return e.p + OUT * sgn(e, str(e.ally)) * float(e.bt.get("safe", to))

func in_safe(e: Dictionary) -> bool:
	return live(e) and bool(e.joined) and (g.S.player as Vector2).distance_to(safe_pos(e)) < SAFE_R

## Your side's crews patch you up behind the line, and a capital of yours
## parked there.
func safe_step(e: Dictionary, dt: float):
	# it follows the heavies as they move up
	var to: float = off_at(e, 2) + SAFE_BACK
	e.bt.safe = move_toward(float(e.bt.get("safe", to)), to, 40.0 * dt)
	if not e.joined:
		return
	var c := my_capital()
	if not c.is_empty() and (c.p as Vector2).distance_to(safe_pos(e)) < SAFE_R:
		c.hp = minf(g.combat.hp_cap(c), float(c.hp) + g.combat.hp_cap(c) * SAFE_CAP * dt)
	if not in_safe(e) or g.combat.flag_down():
		return
	var s: Dictionary = g.pilot.st()
	if float(s.calm) < SAFE_CALM:
		return
	g.damage.spread.calm(dt)
	if g.damage.scar() > SCAR_LEFT:
		g.damage.st().scar = maxf(SCAR_LEFT, g.damage.scar() - SAFE_SCAR * dt)
	var top: float = g.damage.hull_cap()
	if g.combat.flag_hp() < top:
		g.S.flag_hp = minf(top, g.combat.flag_hp() + g.combat.flag_max() * SAFE_HULL * dt)
	var mx: float = g.pilot.shield_max()
	if not g.damage.shields_offline():
		for f in ["f", "r"]:
			s["sh_" + f] = minf(mx, maxf(g.pilot.shield(f), g.pilot.shield(f) + mx * SAFE_SH * dt))
	for k in g.pilot.SUBSYSTEMS:
		s.sub[k] = minf(1.0, float(s.sub[k]) + SAFE_HULL * dt)

## Point defence over the safe line: is the missile at p coming for you shot
## down this frame (pilot.step_missiles)?
func covers(p: Vector2, dt: float) -> bool:
	if not in_safe(cur) or p.distance_to(safe_pos(cur)) > SAFE_R * 1.6 or rng.randf() > SAFE_PD * dt:
		return false
	if not g.smoke:
		g.add_beam(safe_pos(cur), p, Color("#6fe0a0"), 1.5, "unit")
		g.float_text(p + Vector2(0, -18), "INTERCEPTED", Color("#6fe0a0"))
	return true

## Your own capital parked in this system ({}: none).
func my_capital() -> Dictionary:
	if g.get("flagship") == null or not g.flagship.is_parked() or int(g.flagship.parked().wi) != int(g.S.current):
		return {}
	return g.flagship.carrier()

## Your capital is in trouble: said once, while there is time to act.
func cap_watch():
	var f := 1.0
	var c := my_capital()
	if not c.is_empty():
		f = float(c.hp) / maxf(1.0, g.combat.hp_cap(c))
	elif g.flagship.flying_capital() >= 0 and not g.combat.flag_down():
		f = g.combat.flag_hp() / maxf(1.0, g.combat.flag_max())
	if f > 0.4:
		cap_warned = false
	elif f < CAP_WARN and not cap_warned:
		cap_warned = true
		g.combat.alert("Your capital is down to a quarter of its hull: %s" % ("pull back behind the line or jump out" if c.is_empty() else "land aboard and pull it back, or jump out"), Color("#ff6b4a"))

# ----------------------------------------------------------- the escape pod

func pod_on() -> bool:
	return not pod.is_empty()

## Your ship is gone (pilot.die): in a battle you are in, the pod carries you
## out. `lost` is the ship in a claim, for the message. False: not in a battle.
func eject(who: String, lost: String) -> bool:
	if not live(cur) or not cur.joined or int(cur.wi) != int(g.S.current):
		return false
	var e := cur
	var home := not my_capital().is_empty()
	e.losses = int(e.get("losses", 0)) + 1
	e.streak0 = int(e.kills)
	if not home:
		e.out = true
	if g.get("abilities") != null:
		g.abilities.st().charge = float(g.abilities.st().get("charge", 0.0)) * CHARGE_KEEP
	var dur := POD_HOME if home else POD_OUT
	pod = {"t": 0.0, "dur": dur, "from": g.S.player, "a": 0.0, "home": home, "who": who, "lost": lost}
	g.S.relaunch = maxf(float(g.S.relaunch), dur + 0.1)
	g.combat.alert("Ejected: ₢%s stays banked" % g.fmt(float(e.bonds)), Color("#ff6b4a"))
	return true

func pod_to() -> Vector2:
	if pod.has("to"):
		return pod.to
	var c := my_capital()
	if bool(pod.home) and not c.is_empty():
		return c.p
	return safe_pos(cur) if live(cur) else pod.from

## Runs in place of the claim wait while the pod flies (combat.step_player).
func step_pod(dt: float):
	if pod.has("board"):
		g.finale.step_pod(dt)      # the boarding pod of a story's finale
		return
	pod.t = float(pod.t) + dt
	g.S.relaunch = maxf(float(g.S.relaunch) - dt, 0.05)
	var k := clampf(float(pod.t) / float(pod.dur), 0.0, 1.0)
	var to := pod_to()
	var p: Vector2 = (pod.from as Vector2).lerp(to, k * k * (3.0 - 2.0 * k))
	if p.distance_to(g.S.player) > 0.01:
		pod.a = (p - g.S.player).angle()
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	if k < 1.0:
		return
	var was := pod
	pod = {}
	if was.has("clear"):
		g.msiege.picked_up()      # thrown off a mothership, your ship with you
		return
	if bool(was.home) and g.flagship.respawn_aboard(true):
		prep = PREP_T
		var cap: String = str(g.db.hull(int(g.S.hull_id)).name)
		var more: bool = not g.flagship.stowed(int(g.S.hull_id)).is_empty()
		g.combat.alert("The pod is aboard the %s. %s" % [cap, "The next ship in the bay is being readied, or take the helm" if more else "The bay is empty: take the helm and fight on"], Color("#8fe07a"))
		if g.get("aboard") != null:
			g.aboard.enter({"at_bay": true})
		return
	if not cur.is_empty():
		cur.out = true         # the capital went while you were on the way
	g.pilot.wake(str(was.who), str(was.lost))

## Share of the victory bonus you have coming, 0..1.
func bonus_share(e: Dictionary) -> float:
	if e.get("out", false) or int(e.get("left_ph", 2)) < 2:
		return 0.0
	return maxf(BONUS_MIN, 1.0 - LOSS_CUT * int(e.get("losses", 0)))

## Your guns hurt a line ship (combat.player_damage): towards an assist.
func hurt(s: Dictionary, amt: float):
	s.my_dmg = float(s.get("my_dmg", 0.0)) + amt
	s.my_t = float(g.time)

## You did enough to a ship someone else finished to be paid for it.
func assisted(s: Dictionary) -> bool:
	return not s.get("by_player", false) and s.has("my_t") and float(g.time) - float(s.my_t) < ASSIST_T and float(s.my_dmg) >= g.combat.hp_cap(s) * ASSIST_DMG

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
	if s.has("goal"):
		g.bgoals.ai(cur, s, dt)
		return true
	if s.has("duel"):
		return false
	s.state = "line"
	if g.wfinale.lead(cur, s, dt):
		return true            # drawn to the sixth ship (war_finale.gd)
	if g.ults.cmd_winding(s):
		return true            # a flagship holds still for its Spinal Lance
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
		t = g.bgoals.focus(cur, s) if row > 0 else {}
		if t.is_empty():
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
		"kills": int(cur.kills), "assists": int(cur.get("assists", 0)), "bonus": int(round(bonus_share(cur) * 100.0)), "safe": in_safe(cur), "cover": g.titans.cover(), "pod": "" if not pod_on() else g.finale.pod_text() if pod.has("board") else "ESCAPE POD: %s IN %d s" % ["ABOARD YOUR CAPITAL" if pod.home else "CLEAR", ceili(float(pod.dur) - float(pod.t))], "cr": g.fmt(float(cur.bonds)), "goal": g.bgoals.hud(cur), "sides": []}
	for side in [l, other(cur, l)]:
		out.sides.append({"name": fac(side).to_upper(), "col": g.factions.color(side), "frac": clampf((frac(cur, side) - BREAK) / (1.0 - BREAK), 0.0, 1.0),
			"ships": ships(cur, side).size(), "waves": waves(cur, side)})
	return out

## Voxel pass: the rest of the war, far out beyond both flanks. Only drawn.
func draw_voxel(v):
	if pod_on():
		g.epod.draw_pod(v, g.S.player, float(pod.a), fmod(float(g.time), 0.9) < 0.18, 1.0, float(g.time), 5000.0)     # over every ship
	g.titans.draw_voxel(v)
	g.bgoals.draw_voxel(v)
	g.finale.draw_voxel(v)
	g.wfinale.draw_voxel(v)
	if not live(cur):
		return
	var t := float(g.time)
	for i in range(12):
		var side := str(cur.att) if i % 2 == 0 else str(cur.def)
		var sg := sgn(cur, side)
		var flank := 1.0 if i % 4 < 2 else -1.0
		var far := 980.0 if g.msiege.giants(cur).is_empty() else 2050.0      # beyond the motherships
		var q: Vector2 = cur.p + OUT * sg * (260.0 + 90.0 * (i % 3)) + OUT.orthogonal() * flank * (far + 130.0 * (i / 4))
		q += Vector2(sin(t * 0.05 + i) * 40.0, cos(t * 0.04 + i * 2.0) * 25.0)
		if not g.drawer.visible(q, 260.0) or g.drawer.behind(q):
			continue
		var k: String = ["battleship", "destroyer", "cruiser"][i % 3]
		var nm: String = FStyle.ship(side, k)
		if v.has_sprite(nm):
			v.put(nm, q, (-OUT * sg).angle(), 0.45)
		if fposmod(t * 0.7 + i * 0.37, 1.0) < 0.16:
			g.vworld.faction_beam(side, q, q - OUT * sg * (440.0 + 60.0 * (i % 4)) + Vector2(0, 40.0 * sin(i * 3.0 + floorf(t * 0.7))), 0.9)

## Your pod, and the safe line: a ring, and a pointer to it once you are hurt.
func draw_safety(d):
	var ci: CanvasItem = d.ci
	var px := 1.0 / maxf(0.25, float(g.zoom))
	var me: Vector2 = g.S.player
	if pod_on():
		ci.draw_arc(me, 26.0, 0.0, TAU, 40, Color("#8fd8ff", 0.6), 2.0 * px)
		return
	if not live(cur) or not cur.joined or str(cur.bt.over) != "":
		return
	var c := safe_pos(cur)
	var col := Color("#6fe0a0")
	var here := in_safe(cur)
	if d.visible(c, SAFE_R):
		for i in range(24):
			var a := TAU * i / 24.0 + float(g.time) * 0.05
			ci.draw_arc(c, SAFE_R, a, a + TAU / 40.0, 5, Color(col, 0.8 if here else 0.45), 2.0 * px)
		d.label(c + Vector2(0, -SAFE_R - 8.0 * px), "SAFE LINE · REPAIRS", col, 10)
	if not here and g.combat.flag_hp() < g.combat.flag_max() * 0.6:
		var to := (c - me).normalized()
		var at := me + to * 92.0 * px
		var n := to.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([at + to * 11.0 * px, at + n * 7.0 * px, at - n * 7.0 * px]), col)
		d.label(at + to * 26.0 * px, "SAFE LINE", col, 9)

## 2D pass: a mark over every ship so you can tell the sides apart, the
## flagships named.
func draw(d):
	draw_safety(d)
	g.bgoals.draw(d)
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
	g.finale.draw(d)
	g.wfinale.draw(d)
