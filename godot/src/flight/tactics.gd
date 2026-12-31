extends RefCounted
## Enemy tactics (space combat overhaul stage 3). dogfight.gd's attack runs
## and combat.gd's AI call in here; it decides how hostile ships work
## together and when they give up.
##
##  * Wings: hostile fighters engaging you near each other fly as a wing. The
##    lowest id leads and pins you from the front; every second ship is a
##    flanker that swings out to the side your weaker shield faces before it
##    turns in.
##  * Defensive breaks: a fighter with you on its tail and your guns firing
##    tries to lose you (the tricks are foe_pilots.gd's, and so is getting on yours).
##  * Running: a ship whose hull drops under 25%, or whose wing lost its
##    leader, may run. It limps away (FLEE_K) and spools a jump; after SPOOL seconds
##    it jumps out (no wreck, no bounty). Hits on its engines (under half)
##    stop the spool. Mission targets run but never jump out, so no job is
##    left without its target: their drive burns out and they crawl.
##  * Aces: now and then a hostile fighter is a named ace: tougher, faster to
##    turn, quicker to break.
##  * Taking turns (Angus, "3v1 there's no way to outplay them"): only
##    ATTACKERS fighters make attack runs on you at once; the rest of the
##    wing circles at HOLD_R waiting their turn and doesn't fire. A ship
##    that breaks off hands its turn on, so outnumbered fights are hard but
##    winnable: kill or chase off the ones on their run, dodge, keep moving.
##    The more of them there are, the slower each turn comes round.
##  * Heavy ships fire missiles in volleys and their point defence can shoot
##    down your missiles (pilot.gd calls volley() and intercept()).
##
## Ship flags it saves on the warship: ace (name), flee, spool, morale_done.

const FLEE_HULL := 0.25
const FLEE_ODDS := 0.6          # chance a ship under FLEE_HULL runs
const SHAKEN_ODDS := 0.5        # chance a wingman runs when its leader dies
const SPOOL := 7.0              # seconds to spool a jump while running
const SPOOL_ENGINES := 0.5      # engines under this can't spool
const FLEE_K := 0.8             # share of your own top speed a running ship makes at most
const WING_R := 900.0
const FLANK_R := 260.0
const EVADE_R := 380.0
const EVADE_CONE := 0.3         # radians off your nose that counts as "on its tail"
const ATTACKERS := 2            # fighters on an attack run at you at once
const HOLD_R := 440.0           # where the others circle while they wait
const ACE_ODDS := 0.06
const ACE_TOUGH := 1.6
const ACE_TURN := 1.35
const ACES := ["Kade Voss", "Mira Sorn", "Talos Reyne", "Juno Hask", "Brann Kell", "Sable Orrin", "Iko Varra", "Desh Malin",
	"Rook Tamsin", "Vela Crane", "Oskar Thule", "Nyx Arden"]
const VOLLEY := {"light": 1, "medium": 2, "heavy": 3, "capital": 4}
const PD_SIZES := ["heavy", "capital"]
const PD_R := 150.0
const PD_RATE := 0.6            # chance a second a point-defence ship downs a missile in range
## Ships these keys mark are part of a job: they run but never jump out.
const MISSION_KEYS := ["job", "outlaw_id", "ev", "site", "hunter", "story", "prey", "wing_of", "guard_of", "boss", "flagship", "hauler",
	"police", "foe", "jumper", "convoy"]

var g
var rng := RandomNumberGenerator.new()
var stats := {"flank": 0, "evade": 0, "fled": 0, "jumped": 0, "aces": 0, "pd": 0, "held": 0}

func _init(game):
	g = game
	rng.seed = 7311

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

# ----------------------------------------------------------------- wings

## The hostile fighters on attack runs near s (s included), lowest id first.
func wing(w: Dictionary, s: Dictionary) -> Array:
	var out := []
	var df = g.dogfight
	for o in w.get("warships", []):
		if o.get("disabled", false) or str(o.fac) != str(s.fac) or not df.fixed(o) or o.get("flee", false):
			continue
		if str(o.get("state", "")) != "engage" and o != s:
			continue
		if o.p.distance_squared_to(s.p) < WING_R * WING_R:
			out.append(o)
	out.sort_custom(func(a, b): return int(a.id) < int(b.id))
	return out

## "lead", "flank" or "pin" for s in its wing.
func role(w: Dictionary, s: Dictionary) -> String:
	var wg := wing(w, s)
	var i := wg.find(s)
	if i <= 0 or wg.size() < 2:
		return "lead"
	return "flank" if i % 2 == 1 else "pin"

## Where your shields are weaker: the direction (from you) a flanker heads for.
func weak_dir() -> Vector2:
	var face := Vector2.from_angle(float(g.S.facing))
	var pl = g.pilot
	return face if pl.shield("f") < pl.shield("r") else -face

## The point a ship on its attack run aims for this frame: a flanker first
## swings round to your weak side; everyone else leads you directly.
## Returns Vector2.INF when the plain lead point should be used.
func run_point(wi: int, s: Dictionary, st: Dictionary) -> Vector2:
	if st.get("flanked", false):
		return Vector2.INF
	var w: Dictionary = g.S.worlds[wi]
	if role(w, s) != "flank":
		st.flanked = true
		return Vector2.INF
	if not st.get("flank_n", false):
		st.flank_n = true
		stats.flank = int(stats.flank) + 1
	var me: Vector2 = g.S.player
	var spot: Vector2 = me + weak_dir().rotated(0.5 * float(st.side)) * FLANK_R
	if s.p.distance_to(spot) < 90.0 or float(st.t) > 4.0:
		st.flanked = true
		return Vector2.INF
	return spot

## True when you are on s's tail with your guns firing: it should break.
func threatened(s: Dictionary) -> bool:
	var df = g.dogfight
	if not df.trigger_held:
		return false
	var me: Vector2 = g.S.player
	var to: Vector2 = s.p - me
	if to.length() > EVADE_R * (1.25 if s.has("ace") else 1.0):
		return false
	return absf(wrapf(to.angle() - float(g.S.facing), -PI, PI)) < EVADE_CONE

## Start a defensive break: a hard boosted turn to one side, scissoring.
func start_evade(s: Dictionary, st: Dictionary):
	st.phase = "evade"
	st.t = 0.0
	st.dur = rng.randf_range(1.2, 2.2)
	st.side = -float(st.side) if rng.randf() < 0.5 else float(st.side)
	st.ecd = rng.randf_range(4.0, 7.0) * (0.7 if s.has("ace") else 1.0)
	stats.evade = int(stats.evade) + 1
	g.fpilots.start(s, st)

## The point an evading ship turns for: across your nose, side to side.
func evade_point(s: Dictionary, st: Dictionary) -> Vector2:
	var flip := 1.0 if int(float(st.t) / 0.55) % 2 == 0 else -1.0
	var me: Vector2 = g.S.player
	var away: Vector2 = (s.p - me).normalized()
	return s.p + away.rotated(PI * 0.5 * float(st.side) * flip) * 220.0 + away * 80.0

# ------------------------------------------------------------ taking turns

## May s start an attack run on you? Only ATTACKERS ships are on their run
## at once; an ace always may.
func may_run(wi: int, s: Dictionary) -> bool:
	if s.has("ace"):
		return true
	var df = g.dogfight
	var w: Dictionary = g.S.worlds[wi]
	var n := 0
	for id in df.ai:
		if int(id) == int(s.id):
			continue
		var st: Dictionary = df.ai[id]
		var ph := str(st.get("phase", ""))
		if not (ph == "evade" or ((ph == "run" or ph == "tail") and st.get("ok", false))):
			continue
		var o: Dictionary = g.combat.find(w, int(id))
		if o.is_empty() or o.get("disabled", false) or o.get("flee", false) or str(o.get("state", "")) != "engage":
			continue
		n += 1
	return n < ATTACKERS

## Where a waiting ship circles: round you at HOLD_R, drifting with time.
func hold_point(s: Dictionary, st: Dictionary) -> Vector2:
	var me: Vector2 = g.S.player
	var a: float = (s.p - me).angle() + 0.6 * float(st.side)
	return me + Vector2.from_angle(a) * HOLD_R

# ----------------------------------------------------------------- aces

## First sight of a hostile fighter: now and then it's an ace.
func roll_ace(s: Dictionary):
	if s.has("ace_rolled"):
		return
	s.ace_rolled = true
	if not g.combat.foe_of_player(s) or not g.dogfight.fixed(s) or rng.randf() >= ACE_ODDS:
		return
	make_ace(s)

func make_ace(s: Dictionary):
	s.ace = ACES[rng.randi() % ACES.size()]
	s.tough = float(s.get("tough", 1.0)) * ACE_TOUGH
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)
	stats.aces = int(stats.aces) + 1
	if not g.smoke:
		g.float_text(s.p + Vector2(0, -34), "ACE: " + str(s.ace).to_upper(), Color("#ff9a4a"))
	g.notify("Ace pilot %s is flying with the %s" % [str(s.ace), {"Pirate": "pirates"}.get(g.combat.whose(s), g.combat.whose(s))], Color("#ff9a4a"))

func turn_k(s: Dictionary) -> float:
	return ACE_TURN if s.has("ace") else 1.0

# --------------------------------------------------------------- running

func mission(s: Dictionary) -> bool:
	if int(s.get("bounty", -1)) >= 0:
		return true
	for k in MISSION_KEYS:
		if s.has(k) and not (s[k] is bool and not s[k]):
			return true
	return false

## A wing that lost its leader may break: survivors nearby are shaken.
func _on_destroyed(info: Dictionary):
	if int(info.get("wi", -1)) != int(g.S.current) or g.S.is_empty():
		return
	var fac := str(info.get("who", ""))
	if fac == "" or fac == "you":
		return
	var w: Dictionary = g.S.worlds[int(info.wi)]
	var p: Vector2 = info.get("p", Vector2.INF)
	if p == Vector2.INF:
		return
	for o in w.get("warships", []):
		if str(o.fac) == fac and not o.get("flee", false) and not o.get("disabled", false) and o.p.distance_to(p) < WING_R \
				and g.dogfight.fixed(o) and str(o.get("state", "")) == "engage" and int(o.id) > 0:
			if rng.randf() < SHAKEN_ODDS * (0.4 if o.has("ace") else 1.0):
				run(o, "WING BROKEN")

## Decide whether s gives up now (hull under FLEE_HULL, once).
func check_morale(s: Dictionary):
	if s.get("flee", false) or s.get("morale_done", false) or g.sboss.on(s):
		return
	if float(s.hp) >= g.combat.hp_cap(s) * FLEE_HULL:
		return
	s.morale_done = true
	if rng.randf() < FLEE_ODDS * (0.4 if s.has("ace") else 1.0):
		run(s, "RUNNING")

func run(s: Dictionary, why: String):
	if g.combat.cls(str(s.cls)).get("static", false) or s.has("row"):
		return               # a fleet battle's line runs when its side breaks
	s.flee = true
	s.spool = 0.0
	stats.fled = int(stats.fled) + 1
	if not g.smoke:
		g.float_text(s.p + Vector2(0, -30), why, Color("#ffd27a"))

## A running ship's frame: away from you at full speed, spooling its jump.
## Returns true while it is running (the AI skips its fight).
func step_flee(wi: int, w: Dictionary, s: Dictionary, dt: float) -> bool:
	if not s.get("flee", false):
		return false
	if s.get("disabled", false):
		s.flee = false
		return false
	var me: Vector2 = g.S.player
	var away: Vector2 = (s.p - me).normalized() if s.p.distance_squared_to(me) > 1.0 else Vector2.RIGHT
	var spd: float = float(g.combat.cls(str(s.cls)).spd) * lerpf(0.35, 1.1, g.combat.esub(s, "engines"))
	# hurt ships limp: slower than you, so the one you beat is yours to finish
	spd = minf(spd, float(g.ship.st.top) * FLEE_K)
	if s.get("burnt", false):
		spd *= 0.3
	away = (g.cover.way(s.p, s.p + away * 300.0, g.dogfight.half(s).y) - s.p).normalized()
	var a := float(s.get("a", away.angle()))
	var turn: float = g.dogfight.TURN.get(g.dogfight.size_of(s), 2.0)
	a += clampf(wrapf(away.angle() - a, -PI, PI), -turn * dt, turn * dt)
	s.a = a
	s.p = g.cover.keep_out(s.p + Vector2.from_angle(a) * spd * dt, g.dogfight.half(s).y)
	s.state = "flee"
	if g.combat.esub(s, "engines") < SPOOL_ENGINES:
		# a damaged drive won't spool; what it had bleeds away
		s.spool = maxf(0.0, float(s.get("spool", 0.0)) - dt * 0.5)
		return true
	s.spool = float(s.get("spool", 0.0)) + dt
	if float(s.spool) >= SPOOL and not mission(s):
		jump_out(wi, w, s)
	elif float(s.spool) >= SPOOL:
		s.spool = SPOOL      # a mission target can't get its jump away: it burns its drive out trying
		if not s.get("burnt", false):
			s.burnt = true
			if not g.smoke:
				g.float_text(s.p + Vector2(0, -30), "DRIVE BURNT OUT", Color("#ffd27a"))
	return true

func spool_frac(s: Dictionary) -> float:
	return clampf(float(s.get("spool", 0.0)) / SPOOL, 0.0, 1.0)

func jump_out(wi: int, w: Dictionary, s: Dictionary):
	w.warships.erase(s)
	stats.jumped = int(stats.jumped) + 1
	if wi == int(g.S.current) and not g.smoke:
		g.rings.append({"p": s.p, "r": 6.0, "max": 60.0, "life": 0.4, "col": Color("#bfe6ff")})
		g.float_text(s.p + Vector2(0, -30), "JUMPED OUT", Color("#bfe6ff"))
		g.audio.play("warp", s.p, -8.0)

# ------------------------------------------------------- missiles and PD

func volley(s: Dictionary) -> int:
	return int(VOLLEY.get(g.dogfight.size_of(s), 1))

## Your missile at `p` this frame: does a heavy enemy's point defence shoot
## it down?
func intercept(w: Dictionary, p: Vector2, dt: float) -> bool:
	for o in w.get("warships", []):
		if not g.dogfight.size_of(o) in PD_SIZES or o.get("disabled", false) or not g.combat.foe_of_player(o):
			continue
		if g.combat.esub(o, "weapons") <= 0.0 or o.p.distance_squared_to(p) > PD_R * PD_R:
			continue
		if rng.randf() < PD_RATE * dt:
			stats.pd = int(stats.pd) + 1
			if not g.smoke:
				g.add_beam(o.p, p, Color("#ffb347"), 1.5, "unit")
				g.float_text(p + Vector2(0, -18), "INTERCEPTED", Color("#ffb347"))
			return true
	return false

# ---------------------------------------------------------------- drawing

## Over a running ship: its jump spool filling.
func draw(ci: CanvasItem, w: Dictionary, lw: float):
	for s in w.get("warships", []):
		if not s.get("flee", false):
			continue
		var r: float = g.dogfight.HIT_R.get(g.dogfight.size_of(s), 14.0) * 1.9
		var k := spool_frac(s)
		var dead: bool = g.combat.esub(s, "engines") < SPOOL_ENGINES
		var col := Color("#ff6a5a") if dead else Color("#bfe6ff")
		ci.draw_arc(s.p, r, -PI * 0.5, -PI * 0.5 + TAU * k, 24, Color(col, 0.85), lw * 2.2)
		ci.draw_arc(s.p, r, 0.0, TAU, 24, Color(col, 0.18), lw)
