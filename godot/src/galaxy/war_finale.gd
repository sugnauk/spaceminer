extends RefCounted
## The last mission of a final chapter: a siege with both motherships in it that
## ends inside theirs. Reached as g.wfinale. One for each war you can choose
## (careers/war_side.gd); the words, the sides and the two endings come from the
## chain's `lastwar` (tools/content_act3.py). The first mission of a chapter is
## careers/muster.gd, the second a round of talks aboard your side's ship.
##
##  1. Begun from the Contracts app (entries()). Whoever trusts you enough joins
##     the line (_friends()), and what you decided on the way shows: strengths(),
##     one shield projector already down after a night strike.
##  2. Their mothership has no vents to shoot out (spares()): with its three
##     projectors gone its harbour mouth is open, and flying into it (prompt(),
##     enter()) puts you inside, on foot (stations/heart_raid.gd, scene mode
##     "heart"). The battle outside stands still until you come out. Neither
##     side's line can break while you finish (hold_line()).
##  3. The room asks the chapter's last question (asking(), chosen()) and
##     on_leave() brings you out with the answer. One of two endings is then
##     played over the battlefield (ENDINGS): `home`, she flies to your side's
##     mothership under your guns, and `lure`, every ship they have flies to her
##     song and your line is waiting. Then their mothership goes, for good.
## Die inside, lose the battle or fly off and it is all still there to do again.
##
## State on the event: last (chain key), said (lines spoken), boarded, end = {i:
## the ending, t: s, p, a, hp: the ship you guard, st: how far it is}, asked for
## by _settle() once it is done. Everything here works on the battle of
## fleet_battle.gd and the giants of mother_siege.gd.

const Energy := preload("res://src/art/energy.gd")

const COL := Color("#ffce69")
const SONG := Color(0.62, 0.72, 1.0)
const TIER := 4
const HOME_T := 58.0
const PAY := 34.0                # minutes of tier pay, on top of the ending's own
const GUARD_PAY := 8.0           # and for bringing her in whole
const HOLD := 0.27               # share of their strength a line that may not break stands at
const HEART := Vector2(-677.0, 0.0)      # where the old ship is, from the middle of theirs
const MOUTH_R := 320.0           # from the harbour mouth, once it is open
const ENDINGS := ["home", "lure"]
const FRIENDS := {"rust": ["cruiser", "destroyer", "frigate", "fighter", "fighter", "corvette", "fighter"], "oruun": ["interceptor", "interceptor", "interceptor", "interceptor"]}
const SKIFF := "vx_oruun_skiff"
const CUT := [[0.25, 0.1], [0.7, 0.3]]   # fleets and garrisons they lose, by ending
# home
const TEAR := 6.0                # s until she comes free
const FLY_V := 56.0
const BERTH := Vector2(0, -400)  # beside your side's mothership
const HUNTERS := 5
const HUNT_R := 170.0
const HUNT_DPS := 0.007          # of her hull, from each of them in reach
const HUNT_GAP := 6.0            # s before another takes the place of one you shot down
const FLOOR := 0.25              # she never goes under this
const HULL_R := 90.0
# lure
const GUNS := 26.0               # s until the line opens up
const BURN := 9.0                # and this long to finish them
const RING := 560.0              # they circle this near to the song

var g
var rng := RandomNumberGenerator.new()
var asker := ""                  # the chain whose last question is being asked
var room = null                  # the room that asks it (heart_raid.gd)
var picked := -1
var boom_t := 0.0
var home_t := 0.0                # s of the homecoming left to play
var cue := ""                    # the music asked for last

func _init(game):
	g = game
	rng.seed = 6006

func clear():
	rng.seed = 6006
	asker = ""
	room = null
	picked = -1
	boom_t = 0.0
	cue = ""
	home_t = 0.0

# ------------------------------------------------------------------- data

func def(k: String) -> Dictionary:
	return g.story.def(k).get("lastwar", {})

func ready(k: String) -> bool:
	return g.story.is_open(k) and not def(k).is_empty() and not g.story.held(k) and int(g.story.rec(k).step) >= g.story.steps(k).size()

func event(k: String) -> Dictionary:
	for e in g.gevents.live():
		if str(e.get("last", "")) == k:
			return e
	return {}

func world(k: String) -> int:
	return g.gevents.battle_planet(g.story._si(str(def(k).at)))

func title(e: Dictionary) -> String:
	return "%s: the last battle" % str(g.story.def(str(e.last)).name)

## A mothership a chapter needs to stay where it was called to (motherships.gd).
func keeps(id: String) -> bool:
	for k in g.story.keys():
		var d := def(str(k))
		if not d.is_empty() and g.story.is_open(str(k)) and not g.story.held(str(k)) and int(g.story.rec(str(k)).step) >= 1 and id == "ship:" + str(d.ally):
			return true
	return false

## Their mothership in this battle can't be finished off from outside.
func spares(e: Dictionary, side: String) -> bool:
	return e.has("last") and side == str(e.foe)

## The two endings, with the promises you made on the way counted in.
func endings(k: String) -> Array:
	var out: Array = []
	for b in g.story.def(k).get("finale", []):
		var o: Dictionary = b.duplicate(true)
		var kept: Dictionary = o.get("kept", {})
		for f in kept:
			if not g.story.flag(str(f)):
				continue
			for s in kept[f]:
				o.stand[s] = float(o.stand.get(s, 0.0)) + float(kept[f][s])
		out.append(o)
	return out

## Who joins the line, of the friends a chapter can have.
func friends(k: String) -> Array:
	return (def(k).get("friends", []) as Array).filter(func(f): return g.muster.will(str(f)))

## [theirs, yours] at the start.
func strengths(k: String) -> Array:
	var d := def(k)
	var s: Array = [float(d.fleet[0]), float(d.fleet[1])]
	for f in friends(k):
		s[1] += 14.0 if str(f) != "oruun" else 6.0
	if g.war.standing(str(d.ally)) >= 50.0:
		s[1] += 10.0
	if g.story.flag("clans_pledged"):
		s[1] += 6.0
	if g.story.flag("plan_wall"):
		s[1] += 18.0
	if g.story.flag("plan_spear"):
		s[1] -= 6.0
	if g.story.flag("hunt_fleet"):
		s[0] -= 6.0
	return s

# ------------------------------------------------------------------ begin

func begin(k: String) -> Dictionary:
	var wi := world(k)
	if not ready(k) or not event(k).is_empty() or wi < 0 or not g.jobs.world_ok(wi):
		return {}
	if not g.gevents.event_at(wi).is_empty():
		g.notify("Another battle is being fought there. Wait until it is over", Color("#ff8a4a"))
		return {}
	var d := def(k)
	var s := strengths(k)
	var e: Dictionary = g.msiege.begin(wi, str(d.foe), str(d.ally), {"tag": k, "ally": str(d.ally), "str_a": s[0], "str_d": s[1]})
	e.last = k
	e.said = {}
	e.tier = TIER
	g.marks.track("event:%d" % int(e.id))
	say(e, "brief")
	g.notify("%s: the fleets are waiting for you at %s" % [str(g.story.def(k).name), str(g.db.planets[wi].name)], COL)
	return e

## The war is off (story.gd _hold): the fleets go home, unless it is won.
func call_off(k: String):
	var e := event(k)
	if e.is_empty():
		return
	if e.get("boarded", false):
		wrap_up(e)
	g.gevents.close(e, str(e.ally) if e.get("boarded", false) else "")

func say(e: Dictionary, key: String):
	var l: Array = def(str(e.last)).lines.get(key, [])
	if not l.is_empty():
		g.story.speak([l])

func _once(e: Dictionary, key: String) -> bool:
	if not e.get("said") is Dictionary:
		e.said = {}
	if e.said.has(key):
		return false
	e.said[key] = true
	return true

# -------------------------------------------------------------- the battle

func hold_line(e: Dictionary, side: String) -> bool:
	if not e.has("last") or e.get("done", false):
		return false
	var mine := side == str(e.ally)
	if mine and not e.get("boarded", false):
		return false           # yours can still be beaten, until you are in
	if not mine and not g.msiege.alive(e, side):
		return false
	var low: float = float(e.bt.s0[side]) * HOLD
	if g.battle.strength(e, side) < low:
		g.battle.set_strength(e, side, low)
	return true

func shields(e: Dictionary) -> int:
	return g.msiege.left(e, str(e.foe), "s")

## The way in is open.
func window(e: Dictionary) -> bool:
	return e.has("last") and g.battle.live(e) and str(e.bt.over) == "" and not e.get("boarded", false) and g.msiege.alive(e, str(e.foe)) and shields(e) == 0

func mouth(e: Dictionary) -> Vector2:
	var h: Dictionary = g.msiege.layout(e, str(e.foe)).harbour
	return g.msiege.place(e, str(e.foe)) + Vector2(h.mouth[0], h.mouth[1])

func heart(e: Dictionary) -> Vector2:
	return g.msiege.place(e, str(e.foe)) + HEART

## Every frame of the battle (fleet_battle.step).
func step(e: Dictionary, dt: float):
	if not e.has("last"):
		return
	var foe := str(e.foe)
	var b: Dictionary = e.bt
	if g.msiege.has(e, foe) and g.story.flag("plan_spear") and _once(e, "spear"):
		g.msiege.giants(e)[foe].s[2] = 0
		for p in g.msiege.parts(e, foe):
			if str(p.goal) == "mshd" and int(p.slot) == 2:
				g.S.worlds[int(e.wi)].warships.erase(p)
	if str(b.over) != "":
		return
	if e.get("boarded", false):
		if not e.has("end"):
			_wrecked(e)
		else:
			_ending(e, dt)
		return
	if float(b.t) > 4.0 and _once(e, "hail"):
		say(e, "hail")
	if float(b.t) > 9.0 and _once(e, "allies"):
		_friends(e)
	if window(e) and _once(e, "bare"):
		say(e, "bare")

## Those who came: their own ships, in your line.
func _friends(e: Dictionary):
	var ally := str(e.ally)
	for f in friends(str(e.last)):
		if f == ally:
			continue
		for k in FRIENDS.get(f, []):
			var size := str(g.combat.SIZE.get(k, "small"))
			var s: Dictionary = g.battle.add(e, ally, k, 0 if size in ["small", "light"] else (2 if size in ["heavy", "capital"] else 1), false)
			if g.factions.is_ai(str(f)):
				s.fac = f
			else:
				s.model = SKIFF
				s.band = g.jobs.help_name(str(f))
			s.hp = g.combat.hp_cap(s)
			s.sh = g.combat.sh_cap(s)
		if f == "rust":
			say(e, "allies")
		if not g.smoke:
			g.audio.play("warp", g.S.player, -2.0)
	var names := friends(str(e.last)).filter(func(f): return f != ally).map(func(f): return g.jobs.help_name(str(f)))
	if not names.is_empty() and not g.smoke:
		g.progress.show_banner("%s JOIN THE LINE" % " AND ".join(names).to_upper(), "They came because you asked", COL, 5)

func hud(e: Dictionary) -> Dictionary:
	if not e.has("last"):
		return {}
	if e.has("end"):
		var x: Dictionary = e.end
		if str(x.st) == "gone":
			return {}
		if _is(x) == "home":
			if str(x.st) == "tear":
				return {"text": "SHE IS TEARING FREE", "sub": "Get to her side", "f": clampf(float(x.t) / TEAR, 0.0, 1.0)}
			return {"text": "GUARD HER WAY HOME", "sub": "Hull %d%%  ·  %d of their fighters after her" % [int(round(float(x.hp) * 100.0)), hunters(e).size()], "f": float(x.hp)}
		return {"text": "THEY ARE FLYING TO THE SONG", "sub": "Hold your fire" if float(x.t) < GUNS else "Every gun you have", "f": clampf(float(x.t) / GUNS, 0.0, 1.0)}
	if window(e):
		return {"text": "FLY INTO ITS HARBOUR MOUTH", "sub": g.controls.fill("Its shields are down. {interact} at the mouth takes you in"), "f": 1.0}
	return {}

func prompt() -> Dictionary:
	var e: Dictionary = g.battle.cur
	if e.is_empty() or not window(e) or int(e.wi) != int(g.S.current) or g.battle.pod_on() or g.combat.flag_down() or g.scenes.busy():
		return {}
	var m := mouth(e)
	if m.distance_to(g.S.player) > MOUTH_R:
		return {}
	return {"kind": "maw", "text": "Fly into the %s" % str(def(str(e.last)).ship), "short": "FLY IN", "pos": m, "held": "", "run": func(): return enter()}

# --------------------------------------------------------------- going in

func enter() -> bool:
	var e: Dictionary = g.battle.cur
	if not window(e):
		return false
	say(e, "enter")
	g.ground.ensure_mode()
	g.S.velocity = Vector2.ZERO
	g.ship.autopilot = false
	var m := mission(e)
	if not g.smoke:
		g.audio.play("warp", Vector2.ZERO, -2.0)
	return g.scenes.enter("heart", {"label": "THE MOUTH", "sub": str(m.site), "mission": m, "hold_sim": true})

func mission(e: Dictionary) -> Dictionary:
	var k := str(e.last)
	var d := def(k)
	return {"type": "sabotage", "id": "", "warbase": str(d.foe), "foe": {"vharr": "husk", "rust": "rust"}.get(str(d.foe), "guard"), "tier": clampi(int(g.pay.flying_rank()) + 1, 2, 4), "seed": 6006 + k.hash() % 5000,
		"illegal": false, "outlaw": true, "name": str(g.story.def(k).name), "site": "The " + str(d.ship), "wi": int(e.wi), "reward": 0, "job": -1, "last": k, "ev": int(e.id), "inside": e.get("inside", {})}

## The room has got to the last question.
func ask(k: String, by):
	asker = k
	room = by
	picked = -1
	g.comms.clear()      # nobody talks over the card

func asking(k: String) -> bool:
	return k != "" and asker == k

func chosen(i: int):
	picked = i
	asker = ""
	if room != null and is_instance_valid(room):
		room.chose(i)
	room = null

## Back out of it (heart_raid.gd). outcome: the ending you chose, -1 none.
func on_leave(m: Dictionary, outcome: int, died: bool):
	asker = ""
	room = null
	var e: Dictionary = g.gevents.get_event(int(m.ev))
	if e.is_empty() or e.get("done", false):
		return
	if died:
		g.battle.pause(e)      # the med bay has you; the fleets hold until you come back
		g.notify("The %s is still open. The fleets will hold until you are back" % str(def(str(m.last)).ship), COL)
		return
	g.S.player = mouth(e) + Vector2(240.0, 0.0)
	g.S.velocity = Vector2.ZERO
	if outcome < 0:
		return
	e.boarded = true
	g.bgoals.drop(e)
	e.end = {"i": outcome, "t": 0.0, "p": heart(e), "a": 0.0, "hp": 1.0, "st": "tear"}
	say(e, "clear_a" if _is(e.end) == "home" else "clear_b")

# ------------------------------------------------------------ the two endings

func _is(x: Dictionary) -> String:
	return str(ENDINGS[int(x.i)])

## They have stopped fighting: they only hear her.
func charmed(e: Dictionary) -> bool:
	return e.has("last") and e.has("end") and str(e.end.st) != "gone" and (_is(e.end) == "lure" or str(e.end.st) == "tear")

## Nobody else is coming for them.
func spent(e: Dictionary, side: String) -> bool:
	return e.has("last") and e.has("end") and side == str(e.foe) and (_is(e.end) == "lure" or str(e.end.st) != "fly")

func hunters(e: Dictionary) -> Array:
	return g.battle.ships(e, str(e.foe)).filter(func(s): return s.get("song", false))

func _ending(e: Dictionary, dt: float):
	var x: Dictionary = e.end
	x.t = float(x.t) + dt
	if charmed(e):
		for s in g.battle.ships(e, str(e.foe)):
			s.erase("duel")
			s.tid = -1
	if str(x.st) == "gone":
		_wrecked(e)
	elif _is(x) == "home":
		_home(e, x, dt)
	else:
		_lure(e, x, dt)

func _home(e: Dictionary, x: Dictionary, dt: float):
	var p: Vector2 = x.p
	var to: Vector2 = g.msiege.place(e, str(e.ally)) + BERTH if g.msiege.alive(e, str(e.ally)) else g.battle.safe_pos(e)
	if str(x.st) == "tear":
		x.a = lerp_angle(float(x.a), (to - p).angle(), minf(1.0, dt))
		boom_t -= dt
		if boom_t <= 0.0 and not g.smoke:
			boom_t = 0.32
			g.blasts.add(p + Vector2(rng.randf_range(-210, 210), rng.randf_range(-120, 120)), rng.randf_range(26.0, 70.0), 0.0, 20.0)
			g.audio.play("explode", p, -6.0)
			g.shake(3.0)
		if float(x.t) < TEAR:
			return
		x.st = "fly"
		if not g.smoke:
			g.blasts.add(p, 170.0, 2.0, 30.0)
			g.blasts.shock(p, 700.0, 2.0, SONG)
			g.blasts.scraps(p, 120.0, 30)
			g.audio.play("ship_break", p)
			g.shake(14.0)
			g.progress.show_banner("SHE IS FREE", "Stay beside her until she is under your side's guns", COL, 5)
		return
	var d := to - p
	var v := FLY_V * clampf(d.length() / 160.0, 0.25, 1.0) * clampf((float(x.t) - TEAR) / 3.0, 0.1, 1.0)
	x.a = lerp_angle(float(x.a), d.angle(), minf(1.0, dt * 0.8))
	x.p = p + d.normalized() * minf(d.length(), v * dt)
	# five of their fighters are after her at most
	var on := hunters(e)
	if on.size() < int(x.get("on", 0)):
		x.gap = HUNT_GAP                    # you got one: a moment of peace
	x.gap = maxf(0.0, float(x.get("gap", 0.0)) - dt)
	x.on = on.size()
	if on.size() < HUNTERS and float(x.gap) <= 0.0:
		var pool: Array = g.battle.ships(e, str(e.foe)).filter(func(s): return str(s.cls) in ["fighter", "interceptor"] and not s.get("song", false) and not s.has("inb") and not s.has("duel"))
		pool.sort_custom(func(a, b): return (a.p as Vector2).distance_to(p) < (b.p as Vector2).distance_to(p))
		if not pool.is_empty():
			pool[0].song = true
		elif float(x.t) > TEAR + 2.0:
			var s: Dictionary = g.battle.add(e, str(e.foe), "fighter", 0, false)
			s.song = true
	for s in on:
		if (s.p as Vector2).distance_to(p) < HUNT_R:
			x.hp = maxf(FLOOR, float(x.hp) - HUNT_DPS * dt)
			if not g.smoke and rng.randf() < dt * 2.2:
				g.vworld.faction_beam(str(e.foe), s.p, p + Vector2.from_angle(rng.randf() * TAU) * 40.0, 0.7)
	if d.length() > 24.0:
		return
	e.guard = float(x.hp)
	_done(e, "end_a", 6.0)

func _lure(e: Dictionary, x: Dictionary, dt: float):
	var t := float(x.t)
	if t > 3.0 and str(x.st) == "tear":
		x.st = "sing"
		if not g.smoke:
			g.progress.show_banner("THEY HEAR HER", "Every ship they have is turning towards the song", COL, 5)
	if t < GUNS:
		return
	if str(x.st) != "burn":
		x.st = "burn"
		if not g.smoke:
			g.progress.show_banner("ALL SHIPS, FIRE", "", COL, 4)
			g.audio.play("sw_cannon", g.S.player, 3.0)
			g.flash(Color("#fff0d0"), 0.4)
	boom_t -= dt
	var all: Array = g.battle.ships(e, str(e.foe))
	if boom_t <= 0.0 and not all.is_empty():
		boom_t = maxf(0.05, (GUNS + BURN - t) / (all.size() + 1.0))
		var s: Dictionary = all[rng.randi() % all.size()]
		if not g.smoke:
			for i in range(2):
				var from: Vector2 = e.p + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * rng.randf_range(200.0, 700.0) + Vector2(0, rng.randf_range(-500.0, 500.0))
				g.vworld.faction_beam(str(e.ally) if i == 0 or friends(str(e.last)).size() < 2 else "rust", from, s.p, 1.4)
		g.combat.destroy(int(e.wi), s)
	if t > GUNS + BURN:
		for s in g.battle.ships(e, str(e.foe)):
			g.combat.destroy(int(e.wi), s)
		_done(e, "end_b", 9.0)

## It is settled: now their mothership goes, and the battle with it.
func _done(e: Dictionary, line: String, secs: float):
	e.end.st = "gone"
	say(e, line)
	settle(e)
	for s in hunters(e):
		s.erase("song")
	var foe := str(e.foe)
	if g.msiege.alive(e, foe):
		g.msiege.fail(e, foe, true)
		if g.msiege.failing(e, foe):
			g.msiege.giants(e)[foe].t = secs + 14.0
	_wrecked(e)

## Nothing holds their line together any more once she is gone.
func _wrecked(e: Dictionary):
	if not g.msiege.alive(e, str(e.foe)) and str(e.bt.over) == "":
		g.battle.rout(e, str(e.foe))

## You have flown off with it all but over: it ends without you.
func wrap_up(e: Dictionary):
	if not e.has("last") or not e.get("boarded", false):
		return
	settle(e)
	if g.msiege.alive(e, str(e.foe)):
		g.msiege.kill(e, str(e.foe), true)

func settle(e: Dictionary):
	var k := str(e.last)
	if bool(g.story.rec(k).closed):
		return
	var d := def(k)
	var i := int(e.end.i)
	g.story.settle({"story": k, "sstep": g.story.steps(k).size(), "branch": i, "faction": str(d.ally), "tier": TIER, "planet": int(e.wi)}, str(d.foe))
	g.finale.weaken(str(d.foe), float(CUT[i][0]), float(CUT[i][1]))
	var pay: float = g.pay.job_pay(TIER, PAY + GUARD_PAY * float(e.get("guard", 0.0)))
	g.earn(pay)
	g.story.st().flags["paint_" + str(d.paint)] = true
	if not str(d.title) in g.finale.titles():
		g.finale.titles().append(str(d.title))
	var fin: Dictionary = g.story.def(k).finale[i]
	if g.get("goals") != null:
		g.goals.push_card({"kind": "debrief", "title": str(g.story.def(k).name), "from": g.people.name_of(str(g.story.def(k).who)), "credits": pay, "bonus": float(fin.get("credits", 0.0)),
			"lines": ["✓ " + str(fin.label), "★ %s livery, free on any hull" % str(g.purchases.refit.paint_def(str(d.paint)).name), "★ Title: %s" % str(d.title)], "thanks": str(fin.result)})

## Their ships, while she sings or flies (fleet_battle.ai). True: it is led.
func lead(e: Dictionary, s: Dictionary, dt: float) -> bool:
	if not e.has("end") or str(s.ev_side) != str(e.foe):
		return false
	var p: Vector2 = e.end.p
	if charmed(e):
		s.tid = -1
		if _is(e.end) == "home":
			g.battle.steer(s, p, dt, 0.25)       # they drift, listening
			return true
		var a := TAU * fposmod(int(s.id) * 0.618, 1.0) + float(g.time) * 0.05
		var r := RING * (0.45 + 0.55 * fposmod(int(s.id) * 0.37, 1.0))
		var to := p + Vector2(cos(a) * r * 1.3, 150.0 + absf(sin(a)) * r)
		g.battle.steer(s, to, dt, clampf((s.p as Vector2).distance_to(to) / 260.0, 0.3, 4.0))
		return true
	if not s.get("song", false):
		return false
	s.tid = -1
	s.pass_t = float(s.get("pass_t", 0.0)) - dt
	if float(s.pass_t) > 0.0:
		g.battle.steer(s, (s.p as Vector2) + Vector2.from_angle(float(s.pass_a)) * 200.0, dt, 1.0)
	else:
		g.battle.steer(s, p, dt, 1.0)
		if (s.p as Vector2).distance_to(p) < 80.0:
			s.pass_t = rng.randf_range(0.8, 1.4)
			s.pass_a = float(s.a) + (0.9 if int(s.id) % 2 == 0 else -0.9)
	return true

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
		var en: Dictionary = app._e("lastwar:" + k, "combat", "%s: the last battle" % str(s.name), "%s CR + a livery and a title" % g.fmt(g.pay.job_pay(TIER, PAY)),
			"Final mission · mothership battle and boarding", false)
		en.tier = TIER
		en.foot = true
		g.gevents._battle_entry(en, wi, str(d.ally), str(d.foe))
		var with: Array = friends(k).map(func(f): return g.jobs.help_name(str(f)))
		en.desc = "The %s is at %s and so is everyone you could bring. %sBreak its three shield projectors, fly into its harbour mouth, and finish it on foot at its heart. Bring a gun, armour and medpens. If you go down, you can try again." % [
			str(d.ship), str(g.db.systems[g.db.system_of(wi)].name), ("With you: %s. " % ", ".join(with)) if not with.is_empty() else ""]
		en.route = func(): app._route(wi, g.battle.field_pos(wi))
		en.accept = func(): begin(k)
		out.append(en)
	return out

# ------------------------------------------------------------------- music

## A scene of a chapter takes the music (core/score.gd stage()). Asked for once
## a change, by scene and by how far it has got.
func tick(dt: float):
	home_t = maxf(0.0, home_t - dt)
	if g.smoke:
		return
	var s := scene()
	var key := "" if s.is_empty() else "%s:%d:%s" % [s[0], int(s[1]), str(g.scenes.mode)]
	# asked for once, and again if the place changed under it (a save loaded)
	if key == cue and (s.is_empty() or str(s[0]) in g.audio.score.ONCE or g.audio.score.on_stage == str(s[0])):
		return
	cue = key
	if s.is_empty():
		g.audio.score.stage("")
	else:
		g.audio.score.stage(str(s[0]), int(s[1]), float(s[2]) if s.size() > 2 else 0.0)

## [piece, part, seconds into it] for where you are, [] for none.
func scene() -> Array:
	if g.S.is_empty():
		return []
	if g.scenes.in_mode():
		var n = g.scenes.mode_node
		return n.score_scene() if n != null and n.has_method("score_scene") else []
	var hall = g.exchange.node
	if hall != null:
		var ship: String = g.msiege.on_deck()
		if ship != "":
			var o: Dictionary = g.story.round_at(ship)
			return ["eve", 0] if not o.is_empty() and def(str(o.get("story", ""))).size() > 0 else []
		return ["homecoming", 0] if _homecoming(hall) else []
	var e: Dictionary = g.battle.cur
	if not e.is_empty() and e.has("last") and g.battle.live(e):
		if e.has("end") and str(e.end.st) != "gone":
			# the choir comes in as she tears free; the guns answer at the same place
			return ["home", 0, 46.0 - TEAR] if _is(e.end) == "home" else ["trap", 0, 46.0 - GUNS]
		if not e.has("end"):
			return ["crown", 1 if shields(e) == 0 else 0]
		return [cue.get_slice(":", 0), 0] if cue != "" else []
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "muster" and o.get("spawned", false) and int(o.planet) == int(g.S.current) and g.muster.site(o).distance_to(g.S.player) < 2200.0:
			return ["lanes", g.muster.opened(o)]
	return []

## The first time you walk into the Oruun quarter after it (oruun_quarter.gd).
func _homecoming(hall) -> bool:
	if home_t > 0.0:
		return true
	var s: Dictionary = g.story.st()
	if s.get("welcomed", false) or not (g.story.flag("song_home") or g.story.flag("song_lure")) or not "floors" in hall or str(hall.floors[int(hall.fl)].get("id", "")) != "quarter":
		return false
	s.welcomed = true
	home_t = HOME_T
	return true

# ------------------------------------------------------------------ drawing

## The camera leans to where she comes free.
func look() -> Vector2:
	var e: Dictionary = g.battle.cur
	if e.is_empty() or not e.has("end") or g.S.is_empty():
		return Vector2.ZERO
	var x: Dictionary = e.end
	var k := 0.0
	if _is(x) == "home":
		k = clampf(float(x.t) / 1.5, 0.0, 1.0) * clampf((TEAR + 2.5 - float(x.t)) / 1.5, 0.0, 1.0)
	elif float(x.t) > GUNS - 5.0 and float(x.t) < GUNS + BURN:
		k = clampf((float(x.t) - GUNS + 5.0) / 2.0, 0.0, 1.0) * clampf((GUNS + BURN - float(x.t)) / 2.0, 0.0, 1.0)
	return ((x.p as Vector2) - (g.S.player as Vector2)) * k * k * (3.0 - 2.0 * k)

func draw_voxel(v):
	var e: Dictionary = g.battle.cur
	if e.is_empty() or not e.has("last") or not g.battle.live(e):
		return
	var t := float(g.time)
	var c: Color = v.energy(SONG)
	if not e.has("end"):
		if not g.msiege.alive(e, str(e.foe)):
			return
		# you can see her through the hull, and hear her
		var h := heart(e)
		v.add_light(h, 120.0, 520.0, SONG, 0.7 + 0.5 * sin(t * 1.6))
		if window(e):
			var m := mouth(e)
			for i in range(3):
				var u := fposmod(t * 0.5 + i / 3.0, 1.0)
				v.add_light(m + Vector2(200.0 * (1.0 - u), 0), 30.0, 240.0, COL, 1.6 * sin(u * PI))
				g.vworld._defer_fx("halo", [m + Vector2(220.0 * (1.0 - u), 0), 110.0, COL, 0.35 * sin(u * PI)])
		return
	var x: Dictionary = e.end
	var p: Vector2 = x.p
	if str(x.st) == "gone" and _is(x) == "lure":
		return
	var sing := 0.5 + 0.5 * sin(t * 2.1)
	if _is(x) == "lure":
		v.add_light(p, 130.0, 900.0, SONG, 1.6 + 1.2 * sing)
		# the song going out of her: rings of notes that widen and fade
		for i in range(4):
			var u := fposmod(t * 0.14 + i * 0.25, 1.0)
			var r := 150.0 + 950.0 * u
			var tint: Color = v.energy(SONG.lerp(Color.BLACK, u * 0.85))
			for j in range(24):
				var a := TAU * j / 24.0 + i * 0.13 + t * 0.1
				Energy.orb(v, p + Vector2.from_angle(a) * (r + 14.0 * sin(a * 6.0 + t * 3.0)), 11.0 - 6.0 * u, tint, t + j, 90.0, 4.0e5)
			g.vworld._defer_fx("halo", [p, r, SONG, 0.16 * (1.0 - u)])
		return
	if str(x.st) == "tear":
		var k := clampf(float(x.t) / TEAR, 0.0, 1.0)
		v.add_light(p, 120.0, 700.0, SONG, 1.0 + 3.0 * k)
		for i in range(5):
			Energy.bolt(v, p, p + Vector2.from_angle(i * 1.26 + floorf(t * 6.0) * 0.7) * (120.0 + 160.0 * k), c, int(t * 9.0) + i * 7, 1.4, 60.0, 10.0, 4.0e5)
		return
	var a := float(x.a)
	v.put("vx_sixth_ship", p, a, 1.0, Color(0, 0, 0, 1), 16.0, p.y + 400.0)
	v.add_light(p, 60.0, 380.0, SONG, 1.2 + 0.6 * sing)
	for i in range(2):
		var q := p - Vector2.from_angle(a) * 150.0 + Vector2.from_angle(a).orthogonal() * (i * 44.0 - 22.0)
		Energy.exhaust(v, q, a + PI, 2.2, t + i * 0.3, c, 16.0, p.y + 399.0)
	for i in range(3):
		var u := fposmod(t * 0.3 + i / 3.0, 1.0)
		g.vworld._defer_fx("halo", [p, 120.0 + 260.0 * u, SONG, 0.22 * (1.0 - u)])
	if float(x.hp) < 0.7 and not g.smoke and rng.randf() < 0.2:
		g.part(p + Vector2(rng.randf_range(-70, 70), rng.randf_range(-20, 20)), Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)), 1.2, Color("#ffb35a"), 3.0, 1)

func draw(d):
	var e: Dictionary = g.battle.cur
	if e.is_empty() or not e.has("last"):
		return
	var px := 1.0 / maxf(0.25, float(g.zoom))
	if window(e):
		var m := mouth(e)
		if d.visible(m, 200.0):
			var r := 130.0 + 6.0 * sin(float(g.time) * 4.0)
			for i in range(4):
				var a := float(g.time) * 0.9 + TAU * i / 4.0
				d.ci.draw_arc(m, r, a, a + 0.9, 14, Color(COL, 0.9), 3.0 * px)
			d.label(m + Vector2(0, r + 20.0 * px), "THE WAY IN", COL, 11)
	elif e.has("end") and _is(e.end) == "home" and str(e.end.st) == "fly" and d.visible(e.end.p, 200.0):
		var q: Vector2 = (e.end.p as Vector2) + Vector2(-60.0, 100.0)
		d.ci.draw_rect(Rect2(q, Vector2(120.0, 5.0 * px)), Color(0, 0, 0, 0.6))
		d.ci.draw_rect(Rect2(q, Vector2(120.0 * float(e.end.hp), 5.0 * px)), Color("#8fe07a") if float(e.end.hp) > 0.5 else Color("#ff8a4a"))
		d.label((e.end.p as Vector2) + Vector2(0, 122.0), str(g.story.def(str(e.last)).name).to_upper(), COL, 11)

# --------------------------------------------------------------------- dev

## Dev (--lastwar [lanes|eve|battle|door|inside|heart|home|lure]).
func dev_start(k: String, at: String):
	g.S.unlocked = g.db.planets.size()
	for f in ["concord", "rust"]:
		if g.factions.standing(f) < 40.0:
			g.factions.change(f, 40.0 - g.factions.standing(f), "dev")
	g.war.declare(str(g.story.def(k).war))
	var r: Dictionary = g.story.rec(k)
	r.opened = true
	r.closed = false
	r.step = {"lanes": 0, "eve": 1}.get(at, g.story.steps(k).size())
	var wi := world(k)
	if wi != int(g.S.current):
		g.progress.open_system(g.db.system_of(wi))
		g.travel(wi)
	if at in ["lanes", "eve"]:
		g.story.sync()
		for o in g.S.contracts.offers.duplicate():
			if str(o.get("story", "")) == k and g.economy.accept(int(o.id)):
				g.S.player = g.jobs.target(o).get("p", g.S.player) + Vector2(0, 500)
		return
	var e := begin(k)
	if e.is_empty():
		return
	g.S.player = g.battle.field_pos(wi) + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 900.0
	for i in range(30 if at != "battle" else 1):
		g.gevents.step(0.1)
	if at == "battle":
		return
	for s in g.msiege.parts(e, str(e.foe)).duplicate():
		if str(s.goal) == "mshd":
			g.combat.destroy(int(e.wi), s)
	g.gevents.step(0.1)
	g.S.player = mouth(e) + Vector2(260.0, 0.0)
	if at in ["inside", "heart"]:
		var m := mission(e)
		m.at = at
		g.ground.ensure_mode()
		g.scenes.enter("heart", {"label": "THE MOUTH", "sub": str(m.site), "mission": m, "hold_sim": true})
	elif at in ENDINGS:
		on_leave(mission(e), ENDINGS.find(at), false)
