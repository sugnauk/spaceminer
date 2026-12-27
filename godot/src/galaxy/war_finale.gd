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
##     "heart"; vault_raid.gd, "vault", for the Concord; dock_raid.gd, "dock", for
##     the Clans). The battle outside stands still until you come out. Neither
##     side's line can break while you finish (hold_line()).
##  3. The room asks the chapter's last question (asking(), chosen()) and
##     on_leave() brings you out with the answer. One of two endings is then
##     played over the battlefield (ENDINGS): something is brought to your
##     side's mothership under your guns (`home`, `carry`), or every ship they
##     have stops for it: `lure`, they fly to her song and your line is waiting,
##     `beacon`, they stand down one by one and go. Then their mothership goes,
##     for good. The chain says which two (`ends`). `chains` is a `home` and
##     `moot` a `beacon` of the Clans' own: they argue (HECKLES), and then take
##     their mothership apart themselves (`strip`).
## Die inside, lose the battle or fly off and it is all still there to do again.
##
## State on the event: last (chain key), said (lines spoken), boarded, end = {i:
## the ending, t: s, p, a, hp: the ship you guard, st: how far it is}, asked for
## by _settle() once it is done. Everything here works on the battle of
## fleet_battle.gd and the giants of mother_siege.gd.

const Energy := preload("res://src/art/energy.gd")

const COL := Color("#ffce69")
const SONG := Color(0.62, 0.72, 1.0)
const LIGHT := Color(1.0, 0.80, 0.42)
const TIER := 4
const HOME_T := 58.0
const PAY := 34.0                # minutes of tier pay, on top of the ending's own
const GUARD_PAY := 8.0           # and for bringing her in whole
const HOLD := 0.27               # share of their strength a line that may not break stands at
const HEART := {"vharr": Vector2(-677.0, 0.0), "concord": Vector2(-990.0, 0.0), "rust": Vector2(-560.0, 150.0)}      # where the heart is, from the middle of theirs
const ROOMS := {"vharr": "heart", "concord": "vault", "rust": "dock"}      # the scene you fight your way through (onfoot/ground.gd)
const MOUTH_R := 320.0           # from the harbour mouth, once it is open
## How an ending goes and looks. kind: home (guard it across), lure (they come to
## it, and burn), beacon (they come to a stop, and leave). model: what is guarded,
## z: how it lies in the air, col: its light. words: HUD and banners as it goes.
const ENDINGS := {
	"home": {"kind": "home", "model": "vx_sixth_ship", "col": SONG, "v": 56.0, "size": 1.0, "words": {"tear": "SHE IS TEARING FREE", "guard": "GUARD HER WAY HOME", "free": "SHE IS FREE", "stay": "Stay beside her until she is under your side's guns"}},
	"lure": {"kind": "lure", "model": "", "col": SONG, "words": {"come": "THEY ARE FLYING TO THE SONG", "hold": "Hold your fire", "fire": "Every gun you have", "hear": "THEY HEAR HER", "turn": "Every ship they have is turning towards the song"}},
	"carry": {"kind": "home", "model": "vx_light_cradle", "col": LIGHT, "v": 50.0, "size": 0.34, "words": {"tear": "THE LIGHT IS COMING OUT", "guard": "GUARD THE LIGHT", "free": "THE LIGHT IS OUT", "stay": "Stay beside it until it reaches the Broodcrown"}},
	"beacon": {"kind": "beacon", "model": "vx_light_cradle", "col": LIGHT, "words": {"come": "THEY ARE STANDING DOWN", "hold": "Hold your fire", "fire": "Hold your fire", "hear": "EVERYONE CAN SEE IT", "turn": "One by one, the Concord's captains stop firing"}},
	"chains": {"kind": "home", "model": "vx_sixth_ship", "col": SONG, "v": 56.0, "size": 1.0, "words": {"tear": "SHE IS COMING OUT THROUGH THE ROOF", "guard": "GUARD HER WAY HOME", "free": "SHE IS LOOSE", "stay": "Stay beside her until she is under your side's guns"}},
	"moot": {"kind": "beacon", "model": "vx_sixth_ship", "col": SONG, "strip": true, "words": {"come": "A MOOT, IN THE MIDDLE OF A BATTLE", "hold": "Hold your fire, and listen", "fire": "Hold your fire", "hear": "EVERY CLAN SHIP IS LISTENING", "turn": "One by one they stop firing, and then they start to argue"}},
}
## What Clan captains shout at a moot.
const HECKLES := ["Say that again?", "Is that a hand mark?", "My cousin flew the Tin Kettle.", "It's the LAW!", "Then change the law!", "Aye.", "Nay!", "One at a time!", "Who's got the minutes?", "Aye, damn it.",
	"There was somebody home.", "Sit down, Rusk!", "Show of hands!", "Mine's up.", "And mine.", "Can we still have the engines?"]
const STRIP := 13.0              # s they take over their own mothership
const FRIENDS := {"rust": ["cruiser", "destroyer", "frigate", "fighter", "fighter", "corvette", "fighter"], "oruun": ["interceptor", "interceptor", "interceptor", "interceptor"],
	"lantern": ["destroyer", "gunship", "frigate", "fighter", "fighter", "corvette", "fighter"]}
## What a friend who is no faction flies, by class.
const HULLS := {"oruun": {"": "vx_oruun_skiff"}, "lantern": {"": "vx_pirate_gaff", "destroyer": "vx_pirate_undertow", "frigate": "vx_pirate_marlinspike", "gunship": "vx_pirate_gallowglass", "corvette": "vx_pirate_grapnel"}}
# home
const TEAR := 6.0                # s until she comes free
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
# beacon
const STOP := 20.0               # s over which they stop firing, one after another
const LEAVE := 12.0              # ... and then go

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
func keeps(id: String) -> bool:      # (Old Thunder also waits: you go aboard her the night before)
	for k in g.story.keys():
		var d := def(str(k))
		if not d.is_empty() and g.story.is_open(str(k)) and not g.story.held(str(k)) and int(g.story.rec(str(k)).step) >= 1 and (id == "ship:" + str(d.ally) or (str(d.foe) == "rust" and id == "ship:rust")):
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
	for f in d.get("swing", {}):
		if g.story.flag(str(f)):
			s[0] += float(d.swing[f][0])
			s[1] += float(d.swing[f][1])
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
	return g.msiege.place(e, str(e.foe)) + (HEART[str(e.foe)] as Vector2)

## Every frame of the battle (fleet_battle.step).
func step(e: Dictionary, dt: float):
	if not e.has("last"):
		return
	var foe := str(e.foe)
	var b: Dictionary = e.bt
	if g.msiege.has(e, foe) and g.story.flag(str(def(str(e.last)).get("early", ""))) and _once(e, "spear"):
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
				s.model = HULLS[f].get(k, HULLS[f][""])
				s.band = g.jobs.help_name(str(f))
			s.hp = g.combat.hp_cap(s)
			s.sh = g.combat.sh_cap(s)
		if f == str(def(str(e.last)).friends[0]):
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
		var w: Dictionary = how(e).words
		if _is(e) == "home":
			if str(x.st) == "tear":
				return {"text": w.tear, "sub": "Get to its side", "f": clampf(float(x.t) / TEAR, 0.0, 1.0)}
			return {"text": w.guard, "sub": "Hull %d%%  ·  %d of their fighters after her" % [int(round(float(x.hp) * 100.0)), hunters(e).size()], "f": float(x.hp)}
		if _is(e) == "beacon":
			var all: Array = g.battle.ships(e, str(e.foe))
			return {"text": w.come, "sub": "%s  ·  %d of %d" % [w.hold, all.filter(func(s): return down(s)).size(), all.size()], "f": clampf(float(x.t) / (STOP + LEAVE), 0.0, 1.0)}
		return {"text": w.come, "sub": w.hold if float(x.t) < GUNS else w.fire, "f": clampf(float(x.t) / GUNS, 0.0, 1.0)}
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
	return g.scenes.enter(str(ROOMS[str(e.foe)]), {"label": "THE MOUTH", "sub": str(m.site), "mission": m, "hold_sim": true})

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
	say(e, "clear_a" if outcome == 0 else "clear_b")

# ------------------------------------------------------------ the two endings

## How the ending you chose is played (ENDINGS), and which kind it is.
func how(e: Dictionary) -> Dictionary:
	return ENDINGS[str(def(str(e.last)).ends[int(e.end.i)])]

func _is(e: Dictionary) -> String:
	return str(how(e).kind)

## This ship of theirs has seen the light, and stopped.
func down(s: Dictionary) -> bool:
	return s.get("calm", false)

## They have stopped fighting: they only hear her.
func charmed(e: Dictionary) -> bool:
	return e.has("last") and e.has("end") and str(e.end.st) != "gone" and (_is(e) == "lure" or _is(e) == "beacon" or str(e.end.st) == "tear")

## Nobody else is coming for them.
func spent(e: Dictionary, side: String) -> bool:
	return e.has("last") and e.has("end") and side == str(e.foe) and (_is(e) != "home" or str(e.end.st) != "fly")

func hunters(e: Dictionary) -> Array:
	return g.battle.ships(e, str(e.foe)).filter(func(s): return s.get("song", false))

func _ending(e: Dictionary, dt: float):
	var x: Dictionary = e.end
	x.t = float(x.t) + dt
	if charmed(e):
		for s in g.battle.ships(e, str(e.foe)) + (g.battle.ships(e, str(e.ally)) if _is(e) == "beacon" else []):
			s.erase("duel")
			s.tid = -1
	if str(x.st) == "gone":
		if x.has("strip"):
			_strip(e, dt)
		_wrecked(e)
	else:
		match _is(e):
			"home":
				_home(e, x, dt)
			"beacon":
				_beacon(e, x, dt)
			_:
				_lure(e, x, dt)

func _home(e: Dictionary, x: Dictionary, dt: float):
	var hw := how(e)
	var big: float = hw.size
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
			g.blasts.shock(p, 700.0, 2.0, hw.col)
			g.blasts.scraps(p, 120.0, 30)
			g.audio.play("ship_break", p)
			g.shake(14.0)
			g.progress.show_banner(hw.words.free, hw.words.stay, COL, 5)
		return
	var d := to - p
	var v := float(hw.v) * clampf(d.length() / 160.0, 0.25, 1.0) * clampf((float(x.t) - TEAR) / 3.0, 0.1, 1.0)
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
				g.vworld.faction_beam(str(e.foe), s.p, p + Vector2.from_angle(rng.randf() * TAU) * 40.0 * big, 0.7)
	if d.length() > 24.0:
		return
	e.guard = float(x.hp)
	_done(e, "end_a", 6.0)

func _lure(e: Dictionary, x: Dictionary, dt: float):
	var t := float(x.t)
	if t > 3.0 and str(x.st) == "tear":
		x.st = "sing"
		if not g.smoke:
			g.progress.show_banner(how(e).words.hear, how(e).words.turn, COL, 5)
	if t < GUNS:
		return
	if str(x.st) != "burn":
		x.st = "burn"
		if not g.smoke:
			g.progress.show_banner("ALL SHIPS, FIRE", "", COL, 4)
			g.audio.play("sw_capital", g.S.player, 3.0)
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

## They see it, and one after another they stop. Nobody dies of this one.
func _beacon(e: Dictionary, x: Dictionary, dt: float):
	var t := float(x.t)
	if t > 3.0 and str(x.st) == "tear":
		x.st = "sing"
		if not g.smoke:
			g.progress.show_banner(how(e).words.hear, how(e).words.turn, COL, 6)
			g.audio.play("light_on" if not how(e).has("strip") else "discover", x.p, 2.0)
			g.flash(Color("#fff0c8"), 0.5 if not how(e).has("strip") else 0.2)
	if str(x.st) == "tear":
		return
	# out of the wreck and up over the field, where it will stay
	x.p = (x.p as Vector2).lerp(g.bfields.spot(int(g.S.current)) + Vector2(0, -300), minf(1.0, dt * 0.16))
	var all: Array = g.battle.ships(e, str(e.foe))
	var due := clampf((t - 3.0) / (STOP - 3.0), 0.0, 1.0) * all.size()
	var n: int = all.filter(func(s): return down(s)).size()
	for s in all:
		if n >= due:
			break
		if not down(s):
			s.calm = true
			n += 1
			if not g.smoke:
				g.rings.append({"p": s.p, "r": 8.0, "max": 70.0, "life": 0.9, "col": how(e).col})
	if t < STOP + LEAVE:
		return
	for s in all:                       # they go home, whole
		g.S.worlds[int(e.wi)].warships.erase(s)
		if not g.smoke and g.drawer.visible(s.p, 200.0):
			g.rings.append({"p": s.p, "r": 6.0, "max": 120.0, "life": 0.5, "col": Color("#bfe6ff")})
	_done(e, "end_b", 9.0)

## It is settled: now their mothership goes, and the battle with it.
func _done(e: Dictionary, line: String, secs: float):
	e.end.st = "gone"
	say(e, line)
	settle(e)
	for s in hunters(e):
		s.erase("song")
	var foe := str(e.foe)
	if how(e).has("strip"):
		e.end.strip = 0.0            # no blast: see _strip()
		if not g.smoke:
			g.progress.show_banner("FAIR SHARES FOR ALL", "The Clans are taking the %s apart themselves" % str(def(str(e.last)).ship), COL, 6)
		return
	if g.msiege.alive(e, foe):
		g.msiege.fail(e, foe, true)
		if g.msiege.failing(e, foe):
			g.msiege.giants(e)[foe].t = secs + 14.0
	_wrecked(e)

## Too badly hurt to save, so nobody wastes her: cutters all over the hull, and
## then there is nothing left to cut.
func _strip(e: Dictionary, dt: float):
	var x: Dictionary = e.end
	x.strip = float(x.strip) + dt
	var c: Vector2 = g.msiege.place(e, str(e.foe))
	boom_t -= dt
	if boom_t <= 0.0 and not g.smoke:
		boom_t = 0.16
		var p := c + Vector2(rng.randf_range(-1150.0, 1150.0), rng.randf_range(-240.0, 240.0))
		if g.drawer.visible(p, 200.0):
			g.blasts.add(p, rng.randf_range(10.0, 22.0), 0.0, 20.0)
			g.blasts.scraps(p, 20.0, 2)
	if float(x.strip) >= STRIP and g.msiege.alive(e, str(e.foe)):
		if not g.smoke:
			for i in range(9):
				g.blasts.scraps(c + Vector2((i - 4) * 270.0, rng.randf_range(-140.0, 140.0)), 150.0, 14)
			g.flash(Color("#fff0d0"), 0.35)
			g.audio.play("ship_break", c, -4.0)
		g.msiege.kill(e, str(e.foe), true)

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
	g.finale.weaken(str(d.foe), float(d.cut[i][0]), float(d.cut[i][1]))
	var pay: float = g.pay.job_pay(TIER, PAY + GUARD_PAY * float(e.get("guard", 0.0)))
	g.earn(pay)
	g.story.st().flags["paint_" + str(d.paint)] = true
	if not str(d.title) in g.finale.titles():
		g.finale.titles().append(str(d.title))
	var fin: Dictionary = g.story.def(k).finale[i]
	if fin.get("peace", false):
		g.war.peace()
		g.reputation.change(str(d.foe), float(fin.stand.get(str(d.foe), 0.0)), str(g.story.def(k).name))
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
		if _is(e) == "home" or _is(e) == "beacon" and not down(s):
			g.battle.steer(s, p, dt, 0.25)       # they drift, listening
			return true
		if _is(e) == "beacon":
			if float(e.end.t) > STOP + 2.0:       # and home
				g.battle.steer(s, (s.p as Vector2) - g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 600.0, dt, 2.2)
			else:
				g.battle.steer(s, p, dt, 0.05)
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
		var en: Dictionary = app._e("lastwar:" + k, "combat", "%s: the last battle" % str(s.name), "₢%s + a livery and a title" % g.fmt(g.pay.job_pay(TIER, PAY)),
			"Final mission · mothership battle and boarding", false)
		en.tier = TIER
		en.foot = true
		g.gevents._battle_entry(en, wi, str(d.ally), str(d.foe), {"story": true})
		var with: Array = friends(k).map(func(f): return g.jobs.help_name(str(f)))
		en.desc = "The %s is at %s and so is everyone you could bring. %sBreak its three shield projectors, fly into its harbour mouth, and finish it on foot at its heart. Bring a gun, armour and medpens. If you go down, you can try again." % [
			str(d.ship), str(g.db.systems[g.db.system_of(wi)].name), ("With you: %s. " % ", ".join(with)) if not with.is_empty() else ""]
		en.route = func(): app._route(wi, g.bfields.spot(wi))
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
			return [piece(str(o.story), "eve"), 0] if not o.is_empty() and def(str(o.get("story", ""))).size() > 0 else []
		return ["homecoming", 0] if _homecoming(hall) else []
	var e: Dictionary = g.battle.cur
	if not e.is_empty() and e.has("last") and g.battle.live(e):
		if e.has("end") and str(e.end.st) != "gone":
			# the choir comes in as she tears free; the guns answer at the same place
			return [piece(str(e.last), "home"), 0, 46.0 - TEAR] if _is(e) == "home" else [piece(str(e.last), "trap"), 0, 46.0 - (GUNS if _is(e) == "lure" else 6.0)]
		if not e.has("end"):
			return [piece(str(e.last), "crown"), 1 if shields(e) == 0 else 0]
		return [cue.get_slice(":", 0), 0] if cue != "" else []
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "muster" and o.get("spawned", false) and int(o.planet) == int(g.S.current) and g.muster.site(o).distance_to(g.S.player) < 2200.0:
			return [piece(str(o.get("story", "")), "lanes"), g.muster.opened(o)]
	return []

## The music of a scene: the Vharr war's own, or what the chapter says instead.
func piece(k: String, scene_: String) -> String:
	return str(def(k).get("score", {}).get(scene_, scene_))

## The first time you walk into the Oruun quarter after it (oruun_quarter.gd).
func _homecoming(hall) -> bool:
	if home_t > 0.0:
		return true
	var s: Dictionary = g.story.st()
	if s.get("welcomed", false) or not ["song_home", "song_lure", "light_trade", "light_all", "hands_home", "hands_moot"].any(func(f): return g.story.flag(f)) or not "floors" in hall or str(hall.floors[int(hall.fl)].get("id", "")) != "quarter":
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
	if _is(e) == "home":
		k = clampf(float(x.t) / 1.5, 0.0, 1.0) * clampf((TEAR + 2.5 - float(x.t)) / 1.5, 0.0, 1.0)
	elif _is(e) == "beacon":
		k = clampf(float(x.t) / 2.0, 0.0, 1.0) * clampf((11.0 - float(x.t)) / 3.0, 0.0, 1.0) * 0.8
	elif float(x.t) > GUNS - 5.0 and float(x.t) < GUNS + BURN:
		k = clampf((float(x.t) - GUNS + 5.0) / 2.0, 0.0, 1.0) * clampf((GUNS + BURN - float(x.t)) / 2.0, 0.0, 1.0)
	return ((x.p as Vector2) - (g.S.player as Vector2)) * k * k * (3.0 - 2.0 * k)

func draw_voxel(v):
	var e: Dictionary = g.battle.cur
	if e.is_empty() or not e.has("end"):
		var hp := beacon_at()
		if hp != Vector2.INF and g.drawer.visible(hp, 1400.0):
			_lighthouse(v, hp, 1.0)
		hp = berth_at()
		if hp != Vector2.INF and g.drawer.visible(hp, 500.0):
			_lit_ship(v, hp, 1.0)
	if e.is_empty() or not e.has("last") or not g.battle.live(e):
		return
	var t := float(g.time)
	var foe_l := LIGHT if str(e.foe) == "concord" else SONG
	if not e.has("end"):
		if not g.msiege.alive(e, str(e.foe)):
			return
		# you can see her through the hull, and hear her
		var h := heart(e)
		v.add_light(h, 120.0, 520.0, foe_l, 0.7 + 0.5 * sin(t * 1.6))
		if window(e):
			var m := mouth(e)
			for i in range(3):
				var u := fposmod(t * 0.5 + i / 3.0, 1.0)
				v.add_light(m + Vector2(200.0 * (1.0 - u), 0), 30.0, 240.0, COL, 1.6 * sin(u * PI))
				g.vworld._defer_fx("halo", [m + Vector2(220.0 * (1.0 - u), 0), 110.0, COL, 0.35 * sin(u * PI)])
		return
	var x: Dictionary = e.end
	var p: Vector2 = x.p
	var kind := _is(e)
	var hw := how(e)
	var tone: Color = hw.col
	var c: Color = v.energy(tone)
	if hw.has("strip"):
		_lit_ship(v, p, clampf(float(x.t) / 4.0, 0.0, 1.0))
		return
	if kind == "beacon":
		_lighthouse(v, p, clampf((float(x.t) - 1.0) / 5.0, 0.0, 1.0))
		return
	if str(x.st) == "gone" and kind == "lure":
		return
	var sing := 0.5 + 0.5 * sin(t * 2.1)
	if kind == "lure":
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
		v.add_light(p, 120.0, 700.0, tone, 1.0 + 3.0 * k)
		for i in range(5):
			Energy.bolt(v, p, p + Vector2.from_angle(i * 1.26 + floorf(t * 6.0) * 0.7) * (120.0 + 160.0 * k), c, int(t * 9.0) + i * 7, 1.4, 60.0, 10.0, 4.0e5)
		return
	var a := float(x.a)
	var big: float = hw.size
	v.put(hw.model, p, a, 1.0, Color(0, 0, 0, 1), 16.0, p.y + 400.0)
	v.add_light(p, 60.0, 380.0, tone, 1.2 + 0.6 * sing)
	for i in range(2):
		var q := p - Vector2.from_angle(a) * 150.0 * big + Vector2.from_angle(a).orthogonal() * (i * 44.0 - 22.0) * big
		Energy.exhaust(v, q, a + PI, 2.2 * lerpf(0.5, 1.0, big), t + i * 0.3, c, 16.0, p.y + 399.0)
	for i in range(3):
		var u := fposmod(t * 0.3 + i / 3.0, 1.0)
		g.vworld._defer_fx("halo", [p, 120.0 + 260.0 * u, tone, 0.22 * (1.0 - u)])
	if tone == LIGHT:
		_sweep(v, p, 0.5, 520.0, 16.0)
	if float(x.hp) < 0.7 and not g.smoke and rng.randf() < 0.2:
		g.part(p + Vector2(rng.randf_range(-70, 70), rng.randf_range(-20, 20)), Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)), 1.2, Color("#ffb35a"), 3.0, 1)

## Two arms of light going round, as a lighthouse's do.
func _sweep(v, p: Vector2, k: float, far: float, z: float):
	var t := float(g.time)
	for i in range(2):
		var a := t * 0.55 + PI * i
		var f := Vector2.from_angle(a)
		Energy.beam(v, p + f * 24.0, p + f * far, v.energy(LIGHT.lerp(Color.BLACK, 0.45)), t + i, 7.0 * k, z, "beam", p.y + 398.0)
		for j in range(6):
			var u := (j + 0.7) / 6.0
			v.add_light(p + f * far * u, 50.0, 190.0, LIGHT, 1.8 * k * (1.0 - 0.7 * u))

## The Light, lit for everyone: over the battle, and over Highbank ever after.
func _lighthouse(v, p: Vector2, k: float):
	var t := float(g.time)
	v.put("vx_light_cradle", p, t * 0.12, 1.3, Color(0, 0, 0, 1), 40.0, p.y + 500.0)
	if k <= 0.0:
		return
	v.add_light(p, 110.0, 1100.0 * k, LIGHT, 2.4 * k + 0.4 * sin(t * 1.7))
	Energy.orb(v, p, 26.0 * k + 2.0 * sin(t * 2.3), v.energy(LIGHT), t, 74.0, p.y + 501.0)
	_sweep(v, p, 0.4 + 1.1 * k, 1300.0 * k, 60.0)
	for i in range(3):
		var u := fposmod(t * 0.12 + i / 3.0, 1.0)
		g.vworld._defer_fx("halo", [p, (160.0 + 900.0 * u) * k, LIGHT, 0.16 * (1.0 - u)])

## The old Oruun ship with somebody home: every lamp aboard is on.
func _lit_ship(v, p: Vector2, k: float):
	var t := float(g.time)
	v.put("vx_sixth_ship", p, 0.12 * sin(t * 0.11), 1.0, Color(0, 0, 0, 1), 16.0, p.y + 400.0)
	v.add_light(p, 80.0, 420.0, SONG, (1.0 + 0.4 * sin(t * 1.7)) * k)
	for i in range(7):
		var q := p + Vector2(-180.0 + 60.0 * i, 34.0 * (1 if i % 2 == 0 else -1))
		var on := clampf(k * 9.0 - i, 0.0, 1.0)
		v.add_light(q, 40.0, 110.0, Color(1.0, 0.82, 0.5), 1.5 * on)
		Energy.orb(v, q, 4.0 * on + 0.1, v.energy(Color(1.0, 0.82, 0.5)), t + i, 44.0, p.y + 401.0)
	for i in range(2):
		var u := fposmod(t * 0.12 + i * 0.5, 1.0)
		g.vworld._defer_fx("halo", [p, (120.0 + 480.0 * u) * k, SONG, 0.14 * (1.0 - u)])

## Where she lies at Crossroads, when it was you who took her home.
func berth_at() -> Vector2:
	if not g.story.flag("hands_home"):
		return Vector2.INF
	return g.bfields.spot(int(g.S.current)) + Vector2(0, -300) if int(g.gevents.battle_planet(g.story._si("crossroads"))) == int(g.S.current) else Vector2.INF

## Where it hangs once the war is over.
func beacon_at() -> Vector2:
	var k := "patient_light"
	if not g.story.flag("light_all") or not bool(g.story.rec(k).closed):
		return Vector2.INF
	var wi := world(k)
	return g.bfields.spot(int(g.S.current)) + Vector2(0, -300) if wi == int(g.S.current) else Vector2.INF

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
	elif e.has("end") and how(e).has("strip") and str(e.end.st) == "sing":
		var i := 0
		for s in g.battle.ships(e, str(e.foe)):
			if down(s) and d.visible(s.p, 60.0) and fposmod(float(g.time) * 0.21 + int(s.id) * 0.377, 1.0) < 0.42:
				d.label((s.p as Vector2) + Vector2(0, -46.0), HECKLES[(int(s.id) + int(float(g.time) * 0.21 + int(s.id) * 0.377)) % HECKLES.size()], Color("#ffd9a0"), 11)
				i += 1
			if i >= 7:
				break
	elif e.has("end") and _is(e) == "home" and str(e.end.st) == "fly" and d.visible(e.end.p, 200.0):
		var q: Vector2 = (e.end.p as Vector2) + Vector2(-60.0, 100.0)
		d.ci.draw_rect(Rect2(q, Vector2(120.0, 5.0 * px)), Color(0, 0, 0, 0.6))
		d.ci.draw_rect(Rect2(q, Vector2(120.0 * float(e.end.hp), 5.0 * px)), Color("#8fe07a") if float(e.end.hp) > 0.5 else Color("#ff8a4a"))
		d.label((e.end.p as Vector2) + Vector2(0, 122.0), str(g.story.def(str(e.last)).name).to_upper(), COL, 11)

# --------------------------------------------------------------------- dev

## Dev (--lastwar [concord|clans] [lanes|eve|battle|door|inside|heart|home|lure]; for
## the Concord's the last two are carry and beacon, for the Clans' chains and moot).
func dev_start(k: String, at: String):
	g.S.unlocked = g.db.planets.size()
	for f in g.war.ALLIES[str(g.story.def(k).war)]:
		if not g.factions.is_ai(f):
			g.orgs.change(f, maxf(0.0, 150.0 - g.orgs.value(f)), "dev")
		elif g.factions.standing(f) < 40.0:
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
	g.S.player = e.p + g.battle.OUT * g.battle.sgn(e, str(e.ally)) * 900.0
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
		g.scenes.enter(str(ROOMS[str(e.foe)]), {"label": "THE MOUTH", "sub": str(m.site), "mission": m, "hold_sim": true})
	elif at in def(k).ends:
		on_leave(mission(e), (def(k).ends as Array).find(at), false)
