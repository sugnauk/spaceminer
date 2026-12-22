extends RefCounted
## Story finales aboard an enemy flagship (war battles stage 7). Reached as
## g.finale. Plan: https://claude.ai/artifact/65Ht6FDUDqWE84hHPzChog section 7.
##
## A story chain with a `flagship` (tools/content_story.py) has no board
## mission at the end. Its finale is posted in the Contracts app (entries()),
## and plays in five parts:
##  1. A fleet battle (fleet_battle.gd) that waits for you, with the chain's
##     side as your line. Its phases come PACE quicker. Both flagships are
##     dreadnoughts and neither can be destroyed (holds()); the enemy line
##     won't break (hold_line()) until you have been aboard.
##  2. The capital duel. With the last enemy pylon down the hull is open: the
##     interact key fires your boarding pod, from your own capital if it is
##     parked here, else from your side's flagship. The pod can't be hit and
##     your own ship waits behind the line.
##  3. The flagship on foot (stations/site_finale.gd over derelict.gd), with
##     the battle outside held still (scenes hold_sim).
##  4. The target on the bridge: take them prisoner or kill them. Those are
##     the chain's two finale branches, in that order.
##  5. The escape. Get out and the pod flies you clear while the flagship
##     comes apart behind you (step_pod "out"), and its fleet breaks.
## Lose the battle, go down aboard or fall back to the pod and the finale is
## still there to try again; a flagship whose pylons are down stays open.
##
## What it changes (settle_story()): the branch's own outcome (story.apply),
## the target's seat passes to a successor (people.oust), the enemy loses
## FLEET_CUT of its fleets and GARRISON_CUT of its garrisons (never a system:
## no faction is wiped out), a war with your side becomes a ceasefire, and
## you get PAY minutes of tier pay, the target's own gun, their colours for
## any hull, and a title.
## State: on the event, e.story (chain key), e.said (lines already spoken),
## e.boarded (they have been taken). S.story.flags holds "paint_<key>" and
## S.story.titles the titles you have earned.

const COL := Color("#ffce69")
const PACE := 0.6              # of a battle's usual time to the capital duel
const FLOOR := 0.35            # hull neither flagship goes below before the boarding
const HOLD := 0.27             # share of their strength the enemy line stands at until then
const POD_IN := 3.0            # s of flight to the flagship
const POD_OUT := 7.0           # s clear of it
const BLOW_AT := 0.5           # share of the way out when it goes
const BURN := 3.2               # s the wreck of the flagship burns
const SLOW := 0.28             # the launch and the break-up, in slow motion
const PAY := [30.0, 22.0]      # minutes of tier pay, by outcome (prisoner, killed)
const FLEET_CUT := 0.5
const GARRISON_CUT := 0.2
const TIER := 4

var g
var wreck := {}                # the flagship going up: {p, a, r, t0} (g.time)
var slow_t := 0.0              # real seconds of slow motion left
var blast_t := 0.0
var zoom_was := 0.0
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 7077

func clear():
	slow_t = 0.0
	wreck = {}
	blast_t = 0.0
	zoom_was = 0.0
	rng.seed = 7077

# ------------------------------------------------------------------- data

func def(k: String) -> Dictionary:
	return g.story.def(k).get("flagship", {})

func side(k: String) -> String:
	return str(g.story.def(k).get("side", ""))

func target_name(e: Dictionary) -> String:
	return g.people.name_of(str(def(str(e.story)).get("target", "")))

## The chain's steps are done and its finale is waiting.
func ready(k: String) -> bool:
	return g.story.is_open(k) and not def(k).is_empty() and int(g.story.rec(k).step) >= g.story.steps(k).size()

func event(k: String) -> Dictionary:
	for e in g.gevents.live():
		if str(e.get("story", "")) == k:
			return e
	return {}

func title(e: Dictionary) -> String:
	return "Board the %s" % str(def(str(e.story)).get("ship", "flagship"))

func world(k: String) -> int:
	return g.gevents.battle_planet(g.story.finale_si(k))

## Open the battle. {} when it can't be: not ready, or it is already on.
func begin(k: String) -> Dictionary:
	var wi := world(k)
	if not ready(k) or not event(k).is_empty() or wi < 0 or not g.jobs.world_ok(wi):
		return {}
	if not g.gevents.event_at(wi).is_empty():
		g.notify("Another battle is being fought there. Wait until it is over", Color("#ff8a4a"))
		return {}
	var d := def(k)
	var e: Dictionary = g.gevents.open_arc(wi, float(d.fleet[0]), float(d.fleet[1]), str(d.foe), side(k))
	e.story = k
	e.said = {}
	e.tier = TIER
	if g.get("marks") != null:
		g.marks.track("event:%d" % int(e.id))
	voice(k, "brief")
	g.notify("%s: the fleets are waiting for you at %s" % [str(g.story.def(k).name), str(g.db.planets[wi].name)], COL)
	return e

# ----------------------------------------------------------------- voices

func foe_col(k: String) -> Color:
	return g.factions.color(str(def(k).foe)).lerp(Color("#ff5a3c"), 0.35)

## The target on your channel.
func taunt(k: String, key: String, now := false):
	var d := def(k)
	g.comms.say(g.people.name_of(str(d.target)), str(d.ship), str(d.lines.get(key, "")), foe_col(k), true, now)

## Your side's voice: whoever gave you the job.
func voice(k: String, key: String, now := false):
	var s: Dictionary = g.story.def(k)
	g.comms.say(g.people.name_of(str(s.who)), "%s command" % g.gevents.fac_short(str(s.side)), str(def(k).side.get(key, "")), g.factions.color(str(s.side)).lightened(0.15), false, now)

## Say it once a battle.
func _once(e: Dictionary, key: String) -> bool:
	if not e.get("said") is Dictionary:
		e.said = {}
	if e.said.has(key):
		return false
	e.said[key] = true
	return true

# -------------------------------------------------------------- the battle

func pace(e: Dictionary) -> float:
	return PACE if e.has("story") else 1.0

## A flagship nobody may finish off yet (combat.hit, combat.disable).
func holds(s: Dictionary) -> bool:
	var e: Dictionary = g.battle.cur
	return g.battle.live(e) and e.has("story") and int(s.get("ev", -1)) == int(e.id) and not (e.get("boarded", false) and str(s.ev_side) == str(e.foe))

## The enemy line can't break before the boarding: at HOLD of its strength it
## stands, and the flagships come forward. True: leave this side alone.
func hold_line(e: Dictionary, sd: String) -> bool:
	if not e.has("story") or sd != str(e.foe) or e.get("boarded", false):
		return false
	var low: float = float(e.bt.s0[sd]) * HOLD
	if g.battle.strength(e, sd) < low:
		g.battle.set_strength(e, sd, low)
		e.bt.ph = 2
	return true

## Every frame of a live battle (fleet_battle.step).
func step(e: Dictionary, _dt: float):
	if not e.has("story"):
		return
	var k := str(e.story)
	if float(e.bt.t) > 5.0 and _once(e, "hail"):
		taunt(k, "hail")
	if int(e.bt.ph) >= 2 and _once(e, "forward"):
		taunt(k, "forward")
	if window(e) and _once(e, "open"):
		taunt(k, "open")
	if e.get("boarded", false) and not g.battle.pod_on():
		blow(e)                # you left the game on the way out: it is over all the same

## The flagship is open to your pod.
func window(e: Dictionary) -> bool:
	return g.battle.live(e) and e.has("story") and e.joined and str(e.bt.over) == "" and not e.get("boarded", false) and g.bgoals.open(e, str(e.foe))

## The objective line under the front bar, once the pylons are down.
func hud(e: Dictionary) -> Dictionary:
	if e.get("boarded", false):
		return {"text": "GET CLEAR", "sub": "The %s is coming apart" % str(def(str(e.story)).ship), "f": 1.0}
	if g.battle.pod_on():
		return {"text": "BRACE FOR IMPACT", "sub": "Boarding the " + str(def(str(e.story)).ship), "f": 1.0}
	return {"text": "BOARD THE FLAGSHIP", "sub": g.controls.fill("{interact} fires your boarding pod at the ") + str(def(str(e.story)).ship), "f": 1.0}

func prompt() -> Dictionary:
	var e: Dictionary = g.battle.cur
	if g.battle.cur.is_empty() or not window(e) or int(e.wi) != int(g.S.current) or g.battle.pod_on() or g.combat.flag_down():
		return {}
	var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe))
	return {"kind": "boardpod", "text": "Fire your boarding pod at the %s" % str(def(str(e.story)).ship), "short": "BOARD", "pos": f.p, "held": "",
		"run": func(): return launch()}

# ----------------------------------------------------------- the boarding pod

## Away: your ship is left behind the line and you cross the battle in a pod.
func launch() -> bool:
	var e: Dictionary = g.battle.cur
	if not window(e) or g.battle.pod_on() or g.combat.flag_down():
		return false
	var from: Vector2 = g.battle.safe_pos(e)
	var cap: Dictionary = g.battle.my_capital()
	if cap.is_empty():
		cap = g.bgoals.flagship_of(e, str(e.ally))
	if not cap.is_empty():
		from = cap.p
	g.battle.pod = {"t": 0.0, "dur": POD_IN, "from": from, "a": 0.0, "home": false, "who": "", "lost": "", "board": "in"}
	g.S.relaunch = maxf(float(g.S.get("relaunch", 0.0)), 0.1)
	g.S.velocity = Vector2.ZERO
	g.S.player = from
	g.ship.autopilot = false
	voice(str(e.story), "launch", true)
	if not g.smoke:
		slow_t = 2.2
		zoom_was = float(g.zoom_target)
		g.zoom_target = 1.5
		g.camera.position = from
		g.flash(Color("#ffffff"), 0.6)
		g.shake(9.0)
		g.audio.play("ab_torpedo", from)
		g.audio.play("launch", Vector2.ZERO)
		for i in range(26):
			g.part(from, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 120.0), rng.randf_range(0.4, 1.1), Color("#ffb35a"), 3.0, 1)
	return true

func _hull(f: Dictionary, from: Vector2) -> Vector2:
	var r: float = float(g.dogfight.HIT_R.get(g.dogfight.size_of(f), 40.0)) * 0.7
	return f.p + (from - (f.p as Vector2)).normalized() * r

## In place of the claim wait while the pod is out (fleet_battle.step_pod).
func step_pod(dt: float):
	var pod: Dictionary = g.battle.pod
	var e: Dictionary = g.battle.cur
	g.S.relaunch = 0.05
	g.S.velocity = Vector2.ZERO
	var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe)) if g.battle.live(e) else {}
	if str(pod.board) == "aboard":
		# the way in is still opening, or the game was closed with you in there
		if not g.scenes.in_mode() and not g.scenes.busy():
			if f.is_empty() or not _enter(e):
				_home()
		return
	if str(pod.board) == "in" and f.is_empty():
		_home()
		return
	if g.scenes.busy():
		return
	pod.t = float(pod.t) + dt
	var k := clampf(float(pod.t) / float(pod.dur), 0.0, 1.0)
	var to: Vector2 = _hull(f, pod.from) if str(pod.board) == "in" else (g.battle.safe_pos(e) if g.battle.live(e) else pod.from)
	var ek := k * k * (1.6 - 0.6 * k) if str(pod.board) == "in" else k * (2.0 - k)
	var p: Vector2 = (pod.from as Vector2).lerp(to, ek)
	if p.distance_to(g.S.player) > 0.01:
		pod.a = (p - g.S.player).angle()
	g.S.player = p
	if not g.smoke:
		var back := Vector2.from_angle(float(pod.a) + PI)
		for i in range(2):
			g.part(p + back * 14.0, back.rotated(rng.randf_range(-0.25, 0.25)) * rng.randf_range(40.0, 130.0), 0.7, Color("#ffcf8a") if i == 0 else Color("#8fd8ff"), 3.2, 1)
	if str(pod.board) == "out":
		_out(e, f, k, dt)
		return
	if k < 1.0:
		return
	# through the hull
	pod.board = "aboard"
	if not g.smoke:
		g.fx_explosion(p, 60.0, -1)
		g.flash(Color("#ffe0b0"), 0.8)
		g.shake(16.0)
		g.audio.play("break_big", Vector2.ZERO)
		g.audio.play("ab_torp_hit", Vector2.ZERO)
	_enter(e)

func pod_text() -> String:
	var pod: Dictionary = g.battle.pod
	match str(pod.board):
		"in":
			return "BOARDING POD: IMPACT IN %d s" % ceili(float(pod.dur) - float(pod.t))
		"out":
			return "GETTING CLEAR"
	return "ABOARD"

func _enter(e: Dictionary) -> bool:
	g.ground.ensure_mode()
	var m := mission(e)
	return g.scenes.enter("derelict", {"label": "BREACH", "sub": str(m.site), "mission": m, "hold_sim": true})

## The flagship as a boarding mission (stations/derelict.gd in ship mode).
func mission(e: Dictionary) -> Dictionary:
	var k := str(e.story)
	var d := def(k)
	var dims: Vector2 = preload("res://src/stations/ship_layout.gd").shuttle_dims(str(d.model))
	return {"ship": true, "type": "ship", "id": "", "foe": "rust" if str(d.foe) == "rust" else "guard", "tier": clampi(int(g.pay.flying_rank()) + 1, 2, 4),
		"seed": 9101 + k.hash() % 5000, "illegal": false, "outlaw": true, "name": title(e), "site": "The " + str(d.ship), "wi": int(e.wi), "reward": 0,
		"cls": "dreadnought", "model": str(d.model), "hull": {"key": "flagship", "cls": "L", "role": "Flagship", "arena": 9}, "dims": [dims.x, dims.y],
		"fac": str(d.foe), "items": {}, "captain": g.people.name_of(str(d.target)), "captain_state": "", "crew_left": -1, "crates": {}, "job": -1, "ship_id": -1,
		"breach": {}, "finale": {"k": k, "ev": int(e.id), "special": str(d.special), "ship": str(d.ship), "gun": str(d.gun), "ally": side(k),
			"mine": not g.battle.my_capital().is_empty()}}

## Back from the deck (derelict.finish_ship). `outcome`: 0 taken prisoner, 1
## killed, -1 neither.
func on_leave(m: Dictionary, outcome: int, died: bool):
	var e: Dictionary = g.gevents.get_event(int(m.finale.ev))
	g.battle.pod = {}
	g.S.relaunch = 0.0
	if zoom_was > 0.0:
		g.zoom_target = zoom_was
		zoom_was = 0.0
	if e.is_empty():
		return
	if died:
		# the med bay has you; the fleets hold until you come back
		g.battle.pause(e)
		g.notify("The %s is still there. The fleets will hold until you are back" % str(m.finale.ship), COL)
		return
	if outcome >= 0:
		e.boarded = true
		settle_story(str(m.finale.k), outcome, e)
	var from: Vector2 = g.S.player
	var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe)) if g.battle.live(e) else {}
	if not f.is_empty():
		from = f.p
	if g.smoke:
		if outcome >= 0:
			blow(e)
		_home()
		return
	g.battle.pod = {"t": 0.0, "dur": POD_OUT if outcome >= 0 else POD_IN, "from": from, "a": 0.0, "home": false, "who": "", "lost": "", "board": "out", "won": outcome >= 0}
	g.S.relaunch = 0.1
	zoom_was = float(g.zoom_target)
	g.zoom_target = 0.8

## The way out: the flagship burns from end to end behind you, then goes.
func _out(e: Dictionary, f: Dictionary, k: float, dt: float):
	var pod: Dictionary = g.battle.pod
	if bool(pod.get("won", false)) and not f.is_empty():
		blast_t -= dt
		if blast_t <= 0.0 and not g.smoke:
			blast_t = lerpf(0.4, 0.08, clampf(k / BLOW_AT, 0.0, 1.0))
			var r: float = float(g.dogfight.HIT_R.get(g.dogfight.size_of(f), 40.0))
			var q: Vector2 = f.p + Vector2.from_angle(float(f.a)) * rng.randf_range(-r, r) + Vector2.from_angle(float(f.a)).orthogonal() * rng.randf_range(-0.35, 0.35) * r
			g.fx_explosion(q, rng.randf_range(18.0, 42.0), -1)
			g.audio.play("explode", q, -4.0)
			g.shake(3.0)
		if k >= BLOW_AT:
			blow(e)
	if k >= 1.0:
		if bool(pod.get("won", false)):
			card(e)
		_home()

## You are back in your own ship, behind the line.
func _home():
	var e: Dictionary = g.battle.cur
	g.battle.pod = {}
	g.S.relaunch = 0.0
	if g.battle.live(e):
		g.S.player = g.battle.safe_pos(e)
	g.S.velocity = Vector2.ZERO
	if zoom_was > 0.0:
		g.zoom_target = zoom_was
		zoom_was = 0.0

## The flagship breaks apart and its fleet with it.
func blow(e: Dictionary):
	if not g.battle.live(e):
		return
	var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe))
	if not f.is_empty():
		if not g.smoke:
			slow_t = 2.6
			wreck = {"p": f.p, "a": float(f.a), "r": float(g.dogfight.HIT_R.get(g.dogfight.size_of(f), 40.0)) * 2.0, "t0": float(g.time)}
			g.flash(Color("#fff2d8"), 0.9)
			g.shake(22.0)
			g.audio.play("ship_break", f.p)
			g.audio.play("break_big", Vector2.ZERO)
		voice(str(e.story), "clear", true)
		f.by_player = true
		g.combat.destroy(int(e.wi), f)
	if str(e.bt.over) == "":
		g.battle.rout(e, str(e.foe))

# ----------------------------------------------------------- what it changes

func settle_story(k: String, outcome: int, e: Dictionary):
	if bool(g.story.rec(k).closed):
		return
	var d := def(k)
	var foe := str(d.foe)
	var mine := side(k)
	var o := {"story": k, "sstep": g.story.steps(k).size(), "branch": outcome, "faction": mine, "tier": TIER, "planet": int(e.wi)}
	g.story.settle(o, foe)
	var old: String = g.people.name_of(str(d.target))
	g.people.oust(str(d.target), [g.story.finale_si(k)], "%s %s aboard the %s." % [old, "taken prisoner" if outcome == 0 else "killed", str(d.ship)])
	weaken(foe)
	if g.get("diplomacy") != null and g.diplomacy.rel_state(mine, foe) == "war":
		g.diplomacy._rel_change(mine, foe, g.diplomacy.rel(mine, foe), "ceasefire", "The loss of the %s ends the fighting" % str(d.ship), false)
	# and what you walk away with
	var pay: float = g.pay.job_pay(TIER, float(PAY[outcome]))
	g.earn(pay)
	e.finale_pay = pay
	e.finale_out = outcome
	g.personal.add_gun(str(d.gun), 3)
	g.story.st().flags["paint_" + str(d.paint)] = true
	if not str(d.title) in titles():
		titles().append(str(d.title))
	if g.get("progress") != null and not g.smoke:
		g.progress.show_banner(str(d.title).to_upper(), "They will know you by it now", COL, 6)

## A beaten faction's fleets and garrisons shrink. It keeps every system.
func weaken(fac: String):
	var s: Dictionary = g.galaxy.state()
	for fl in s.get("fleets", []):
		if str(fl.get("fac", "")) == fac:
			fl.strength = float(fl.strength) * (1.0 - FLEET_CUT)
	for k in s.owner:
		if str(s.owner[k]) == fac and s.strength.has(k):
			s.strength[k] = float(s.strength[k]) * (1.0 - GARRISON_CUT)

func titles() -> Array:
	var s: Dictionary = g.story.st()
	if not s.get("titles") is Array:
		s.titles = []
	return s.titles

## The debrief, once you are clear.
func card(e: Dictionary):
	if g.get("goals") == null:
		return
	var k := str(e.story)
	var d := def(k)
	var fin: Dictionary = g.story.def(k).finale[int(e.get("finale_out", 0))]
	g.goals.push_card({"kind": "debrief", "title": str(d.ship), "from": g.people.name_of(str(g.story.def(k).who)),
		"credits": float(e.get("finale_pay", 0.0)), "bonus": float(fin.get("credits", 0.0)),
		"lines": ["✓ " + str(fin.label), "★ %s is in your gun rack" % str(g.personal.WEAPONS[str(d.gun)].name), "★ %s livery, free on any hull" % str(g.purchases.refit.paint_def(str(d.paint)).name), "★ Title: %s" % str(d.title)],
		"thanks": str(d.side.clear)})

# --------------------------------------------------------------------- UI

func entries(app) -> Array:
	var out: Array = []
	for key in g.story.keys():
		var k := str(key)
		if not ready(k) or not event(k).is_empty():
			continue           # a battle that is on is listed with the events
		var d := def(k)
		var wi := world(k)
		if wi < 0:
			continue
		var s: Dictionary = g.story.def(k)
		var en: Dictionary = app._e("finale:" + k, "combat", "%s finale: board the %s" % [str(s.name), str(d.ship)],
			"%s CR + the target's own gun, livery and a title" % g.fmt(g.pay.job_pay(TIER, float(PAY[0]))), "Story finale · fleet battle and boarding", false)
		en.tier = TIER
		en.foot = true
		g.gevents._battle_entry(en, wi, side(k), str(d.foe))
		en.desc = "%s: \"%s\" Fight in the line until the flagships meet, break the %s's three pylons, then cross in a boarding pod and take %s on the bridge. Bring a gun, armour and medpens. If you go down, you can try again." % [
			g.people.name_of(str(s.who)), str(d.side.brief), str(d.ship), g.people.name_of(str(d.target))]
		en.route = func(): app._route(wi, g.battle.field_pos(wi))
		en.accept = func(): begin(k)
		out.append(en)
	return out

func career_lines() -> Array:
	return [] if titles().is_empty() else ["Titles", ", ".join(titles())]

## Dev (--finale [warmaster|archivist] [open|aboard]): chain k at its finale
## with the battle on; `open` has the pylons down, `aboard` puts you on deck.
func dev_start(k: String, at: String):
	g.S.unlocked = g.db.planets.size()
	var r: Dictionary = g.story.rec(k)
	r.opened = true
	r.closed = false
	r.step = g.story.steps(k).size()
	var wi := world(k)
	if wi != int(g.S.current):
		g.progress.open_system(g.db.system_of(wi))
		g.travel(wi)
	var e := begin(k)
	if e.is_empty():
		return
	g.S.player = g.battle.FIELD + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 900.0
	g.gevents.step(0.1)
	if at == "":
		return
	e.bt.ph = 2
	g.gevents.step(0.1)
	for s in g.bgoals.pylons(e, str(e.foe)).duplicate():
		g.combat.destroy(int(e.wi), s)
	if at == "aboard":
		g.battle.pod = {"t": 0.0, "dur": POD_IN, "from": g.S.player, "a": 0.0, "home": false, "who": "", "lost": "", "board": "aboard"}
		_enter(e)

# ------------------------------------------------------------------- show

## Slow motion for the launch and the break-up (game._process).
func time_scale(dt: float) -> float:
	if slow_t <= 0.0:
		return 1.0
	slow_t -= dt
	return lerpf(1.0, SLOW, clampf(slow_t / 0.5, 0.0, 1.0))

## Where the camera leans: ahead of the pod, and back at the ship you left.
func look() -> Vector2:
	var pod: Dictionary = g.battle.pod
	if not pod.has("board") or g.S.is_empty():
		return Vector2.ZERO
	if str(pod.board) == "out":
		return ((pod.from as Vector2) - (g.S.player as Vector2)) * 0.55
	return Vector2.from_angle(float(pod.a)) * 90.0

func draw_voxel(v):
	var pod: Dictionary = g.battle.pod
	if pod.has("board") and str(pod.board) != "aboard":
		v.add_light(g.S.player, 20.0, 180.0, Color("#ffcf8a"), 1.4)

## The flagship's end: a white core, fire rolling out of it, hull plates
## thrown clear with their edges still burning, and the shock going past.
## Drawn over the smoke (art/draw.gd).
func draw_wreck(d):
	if wreck.is_empty():
		return
	var u := (float(g.time) - float(wreck.t0)) / BURN
	if u < 0.0 or u >= 1.0:
		wreck = {}
		return
	var c: Vector2 = wreck.p
	if not d.visible(c, 900.0):
		return
	var ci: CanvasItem = d.ci
	var r: float = wreck.r
	var ax := Vector2.from_angle(float(wreck.a))
	var open := 1.0 - pow(1.0 - u, 3.0)
	var fade := pow(1.0 - u, 1.4)
	for w in [[46.0, 0.10], [22.0, 0.2], [7.0, 0.75]]:
		ci.draw_arc(c, r * (0.6 + 7.0 * open), 0.0, TAU, 96, Color(1.0, 0.82, 0.55, float(w[1]) * fade), float(w[0]))
	# fire along the length of the hull, breaking in two
	for i in range(18):
		var sg := -1.0 if i < 9 else 1.0
		var j := i % 9
		var o := ax * sg * r * (0.12 * j + open * 0.9) + ax.orthogonal() * sin(i * 2.4) * r * (0.16 + 0.5 * open)
		var s := r * (0.5 - 0.03 * j) * (0.6 + 0.9 * open)
		ci.draw_circle(c + o, s, Color(1.0, 0.32 + 0.2 * fposmod(i * 0.618, 1.0), 0.08, 0.5 * fade))
		ci.draw_circle(c + o * 0.92, s * 0.55, Color(1.0, 0.75, 0.32, 0.8 * fade))
	var core := clampf(1.0 - u * 1.5, 0.0, 1.0)
	for w in [[1.9, 0.18], [1.2, 0.4], [0.7, 1.0]]:
		ci.draw_circle(c, r * float(w[0]) * (0.5 + open), Color(1.0, 0.95, 0.84, float(w[1]) * core))
	var fl := ax.orthogonal() * r * 9.0 * core
	ci.draw_colored_polygon(PackedVector2Array([c - fl, c + ax * r * 0.12, c + fl, c - ax * r * 0.12]), Color(1.0, 0.9, 0.75, 0.55 * core))
	for i in range(34):
		var a := i * 2.39996
		var far := r * (0.5 + open * (1.6 + 3.4 * fposmod(i * 0.377, 1.0)))
		var q := c + Vector2.from_angle(a) * far
		var sz := r * (0.05 + 0.13 * fposmod(i * 0.71, 1.0))
		var pts := PackedVector2Array()
		for n in range(5):
			pts.append(q + Vector2.from_angle(a + u * (3.0 + i % 4) + TAU * n / 5.0) * sz * (1.0 if n % 2 else 0.6))
		ci.draw_line(q - Vector2.from_angle(a) * r * 0.6 * fade, q, Color(1.0, 0.6, 0.25, 0.5 * fade), sz * 0.35)
		ci.draw_colored_polygon(pts, Color(0.16, 0.14, 0.15, minf(1.0, fade * 2.0)))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(1.0, 0.55, 0.2, fade), sz * 0.16)

## 2D pass: where the pod will hit, while the flagship is open.
func draw(d):
	var e: Dictionary = g.battle.cur
	if not window(e) or g.battle.pod_on():
		return
	var f: Dictionary = g.bgoals.flagship_of(e, str(e.foe))
	if f.is_empty() or not d.visible(f.p, 120.0):
		return
	var px := 1.0 / maxf(0.25, float(g.zoom))
	var r: float = float(g.dogfight.HIT_R.get(g.dogfight.size_of(f), 40.0)) * 1.5
	var t := float(g.time)
	for i in range(4):
		var a := t * 0.9 + TAU * i / 4.0
		d.ci.draw_arc(f.p, r + 5.0 * px * sin(t * 4.0), a, a + 0.9, 14, Color(COL, 0.9), 3.0 * px)
	d.label(f.p + Vector2(0, r + 20.0 * px), "BREACH OPEN", COL, 11)
