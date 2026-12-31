extends RefCounted
## What enemies on foot make of you before and after a fight (scene.wits, one
## per on-foot scene: derelict.gd and every scene built on it).
##
##   notice   seeing you takes them a moment: e.notice fills (the ring over
##            their head), quickly up close, slowly far off or tucked behind
##            cover. Half full they walk over to look. Behind them they only
##            hear you. Scenes with their own notice (visible_to(): war base,
##            decks, prison) keep it and share the rest
##   lose     nobody has seen you for LOSE_T: the fight stops and up to
##            SEARCHERS of them search round the last place they saw you, by
##            torchlight; the others go back, warier than before
##   hear     something clatters (a thrown can): the nearest two go and look
##   bodies   one lying in plain sight is found, and that brings two more.
##            Drag it off or hide it (lug.gd)
##   radio    somebody who stops answering is asked for, and two go to look
##            at the post they stood at
##
## While they look or search e.state is still "patrol", so a takedown works on
## them and everything that asks whether they know about you gets the right
## answer. e.look = {p, t, at}, e.search = {p, t, spots, i, at}, e.back = on the
## way home. An alarm, a boss, wave attackers and people with a job of their own
## (can_lose()) never lose you. Its own dice: the site's seed is untouched.

const Lug := preload("res://src/onfoot/lug.gd")

const FRONT := 1.15              # rad either side of where they face
const NEAR := 60.0               # behind them, they hear you walk this near
const NEAR_RUN := 125.0          # and run
const FAST := 0.22               # s to be sure of you, close by
const SLOW := 1.5                # and at the end of their sight
const CURIOUS := 0.45            # this full, they come to look
const FORGET := 0.3              # how much of it goes in a second
const LOOK_T := 9.0              # s they give a look before going back
const LOSE_T := 6.5              # s out of everyone's sight
const SEARCH_T := 20.0
const SEARCHERS := 4
const SEARCH_R := 230.0
const HOLD := 1.7                # s at each place they look
const BODY_R := 200.0            # how far off they see somebody lying there
const BODY_DARK := 70.0          # in the dark
const HELP_T := 1.4              # s until the call for help goes out
const MISS_T := 32.0             # s until somebody is asked for on the radio
const ANSWER_T := 4.5            # s they wait for an answer
const TORCHES := 4
const TORCH_R := 190.0
const TORCH_HALF := 0.36
const DARK := 0.3                # light below which they put a torch on
const ICE := Color(0.62, 0.9, 1.0)
const RED := Color(1.0, 0.36, 0.32)
const HUMAN := ["guard", "bandit", "rust", "wrecker"]
const SAY := {
	"see": ["Who's there?", "Did you see that?", "Something moved.", "Hello?"],
	"hear": ["What was that?", "You hear that?", "I'll take a look."],
	"search": ["Check behind the crates.", "They can't be far.", "Spread out and look.", "Look everywhere."],
	"gone": ["They're gone.", "Lost them. Back to your posts.", "Nobody here. Stay sharp."],
	"nothing": ["Nothing.", "Must have been the pipes.", "Just my nerves."],
	"body": ["Man down! Send two more!", "Somebody got one of ours! Over here!"],
	"dark": ["Who killed the lights?", "Lights are out. Torches on."],
	"ask": ["Post %s, answer me.", "Post %s, are you there?"],
	"go": ["No answer. Two of you, go and look.", "Nothing from post %s. Go and check."]}
const POST := ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var on := true
var last := Vector2.INF          # where any of them last saw you
var last_t := -99.0
var bodies: Array = []           # {e, f, p0, t, found, missed, hidden}; f: acts.fallen's entry
var asking := {}                 # {b, e, t}: a radio call nobody has answered
var help := {}                   # {p, t}: two more, on their way soon
var tick := 0.0
var floor_n = null               # torches on the floor, and the rings
var rings: Array = []            # {p, r, t, d}
var lost_ring := 0.0
var out := false                 # somebody pulled the breaker

func _init(scene):
	s = scene
	rng.seed = 0x517e

# ---------------------------------------------------------------- who, and when

func human(e: Dictionary) -> bool:
	return str(e.get("brood", "")) == "" and str(e.get("bot", "")) == "" and s.FoeLook.crew_of(str(e.get("model", s.foe.model))) in HUMAN

## Do they have senses of their own to work with?
func minds(e: Dictionary) -> bool:
	return on and not e.dead and not str(e.get("role", "")) in ["drone", "turret"] and not e.has("dog") and not e.has("perch") and not e.has("street") \
		and not e.get("surrendered", false) and not e.get("asleep", false) and not s.flies(e) and not s.duel.owns(e)

## A scene that decides itself when you have been noticed?
func own() -> bool:
	return s.has_method("visible_to")

func calm(e: Dictionary) -> bool:
	return minds(e) and str(e.state) == "patrol" and not (s.life != null and s.life.doing(e) == "sleep")

func can_lose(e: Dictionary) -> bool:
	if not minds(e) or s.alarm or e.boss or s.duel.live() or s.get("giant") != null:
		return false
	for k in ["hunt", "vip", "captain", "runner", "rival", "turned", "caller"]:
		if e.get(k, false):
			return false
	return not e.has("goal") and not e.has("march") and not e.has("leader")

## Are you getting about unnoticed, with somebody near enough to matter?
func sneaking() -> bool:
	return on and not s.alarm and not s.enemies.any(func(e): return not e.dead and str(e.state) == "fight") \
		and s.enemies.any(func(e): return minds(e) and e.p.distance_to(s.player.p) < 620.0)

func light_at(p: Vector2) -> float:
	return s.lmap.at(p).get_luminance() if s.lmap != null else 1.0

func _say(e: Dictionary, what: String, always := false):
	if not human(e) or s.dead:
		return
	if not always and s.t - float(s.tactics.call_t) < 2.0:
		return
	var l: Array = SAY[what]
	var line := str(l[rng.randi() % l.size()])
	if line.contains("%s"):
		line = line % POST[posmod(int(asking.b.e.get("n", 0)), POST.size())]
	s.tactics.call_t = s.t
	s.tactics.calls = [{"e": e, "line": line, "t": s.t, "col": RED if what == "body" else ICE, "long": 2.4}]
	s.feel.sound("radio_crackle", s.feel.far_db(e.p, -14.0))

# ------------------------------------------------------------------- noticing

## step_enemy(), on patrol: do they know it is you now? tg: whom they can see.
func sure(e: Dictionary, tg: Dictionary, dt: float) -> bool:
	e.wit = "patrol"
	if own() or not minds(e):
		return not tg.is_empty()
	var was := float(e.get("notice", 0.0))
	if tg.is_empty():
		e.notice = maxf(0.0, was - dt * FORGET)
		return false
	if tg.ally != null or tg.has("vip") or tg.has("foe") or tg.has("beast"):
		return true
	var d: Vector2 = tg.p - e.p
	var l := d.length()
	var quiet: bool = s.tuck.on or s.lug.on()
	if absf(angle_difference(float(e.face), d.angle())) > FRONT:
		var hears := NEAR_RUN if bool(s.player.get("sprint", false)) else NEAR
		if quiet or not bool(s.player.moving) or l > hears:
			e.notice = maxf(0.0, was - dt * FORGET)
			return false
		e.face = s.turn(float(e.face), d.angle(), dt, 3.0)      # steps behind them
	var k := 1.0 / lerpf(FAST, SLOW, clampf((l - 50.0) / maxf(60.0, s.see_r() - 50.0), 0.0, 1.0))
	if bool(s.player.get("sprint", false)):
		k *= 1.4
	elif not bool(s.player.moving):
		k *= 0.75
	if s.tuck.on and float(s.tuck.out) <= 0.0:
		k *= 0.35
	if s.t - float(s.player.get("last_shot", -99.0)) < 0.6:
		k *= 4.0
	if e.get("wary", false):
		k *= 1.4
	e.notice = was + dt * k
	if was < 0.12 and float(e.notice) >= 0.12:
		s.g.audio.play("tick", Vector2.ZERO, -4.0)
		_hint()
	if float(e.notice) >= 1.0:
		_forget(e)
		return true
	if float(e.notice) >= CURIOUS:
		if e.has("search"):
			e.search.spots = [tg.p]
			e.search.i = 0
			e.search.at = 0.0
			e.search.t = maxf(float(e.search.t), 5.0)
		else:
			if not e.has("look"):
				_say(e, "see")
			look(e, tg.p)
	elif float(e.notice) > 0.12:
		e.moving = false
		e.face = s.turn(float(e.face), d.angle(), dt, 5.0)
	return false

func _hint():
	var st: Dictionary = s.g.personal.st()
	if st.get("sneak_told", false) or s.g.smoke:
		return
	st.sneak_told = true
	s.g.notify("The ring over their head fills while they work out who you are. Get out of sight before it's full", ICE)

func _forget(e: Dictionary):
	e.notice = 0.0
	for k in ["look", "search", "home_t", "path"]:
		e.erase(k)

## Go and see what is at p.
func look(e: Dictionary, p: Vector2):
	if e.has("look"):
		e.look.p = p
		return
	if s.life != null and e.has("life"):
		s.life.leave(e)
	e.look = {"p": p, "t": LOOK_T, "at": 0.0}

## A noise at p that isn't a shot: the nearest two go to look, the others turn.
func hear(p: Vector2, r: float):
	rings.append({"p": p, "r": r * 0.4, "t": 0.0, "d": 1.1})
	var l: Array = s.enemies.filter(func(e): return calm(e) and e.p.distance_to(p) < r)
	l.sort_custom(func(a, b): return a.p.distance_to(p) < b.p.distance_to(p))
	for i in range(l.size()):
		if i < 2 and not l[i].has("search"):
			look(l[i], p)
			l[i].look.t = LOOK_T
			if i == 0:
				_say(l[i], "hear", true)
		else:
			l[i].turn_p = p
			l[i].turn_t = 1.6

# --------------------------------------------------------------- losing you

## Where someone in a fight believes you are.
func mark(e: Dictionary) -> Vector2:
	return s.player.p if last == Vector2.INF or not can_lose(e) else last

## You have given yourself away at p (a shot, a blast).
func gave_away(p: Vector2):
	last = p
	last_t = s.t

## step_enemy(), in a fight. True: that was their turn.
func fighting(e: Dictionary, tg: Dictionary) -> bool:
	if str(e.get("wit", "")) != "fight":
		e.wit = "fight"
		_forget(e)
		if s.t - last_t > 1.0:
			gave_away(s.player.p)
	if not tg.is_empty():
		if tg.get("ally") == null and not tg.has("foe") and not tg.has("beast"):
			last = tg.p
		last_t = s.t
		return false
	if not can_lose(e):
		return false
	var gone: float = s.t - last_t
	if gone > LOSE_T and (e.p.distance_to(last) < 70.0 or gone > LOSE_T * 1.7):
		lose()
		return true
	return false

## Nobody has you any more: the nearest search, the others go back.
func lose():
	var l: Array = s.enemies.filter(func(e): return str(e.state) == "fight" and can_lose(e))
	l.sort_custom(func(a, b): return a.p.distance_to(last) < b.p.distance_to(last))
	for i in range(l.size()):
		var e: Dictionary = l[i]
		e.state = "patrol"
		e.wit = "patrol"
		e.wary = true
		e.erase("seen_t")
		e.erase("path")
		e.pin = 0.0
		e.volley = 0
		e.snipe = 0.0
		e.to = e.p
		if i < SEARCHERS:
			search(e, last, i)
		else:
			e.home_t = 25.0
	if not l.is_empty():
		_say(l[0], "search", true)
		lost_ring = SEARCH_T

func search(e: Dictionary, p: Vector2, nr := 0):
	if s.life != null and e.has("life"):
		s.life.leave(e)
	e.erase("look")
	e.search = {"p": p, "t": SEARCH_T, "spots": places(p, nr), "i": 0, "at": 0.0, "stuck": 0.0}

## Where someone could be hiding near p: behind things, in corners. Each
## searcher starts at another one.
func places(p: Vector2, nr: int) -> Array:
	var out: Array = []
	for l: Array in [s.covers, s.solids]:
		for c: Rect2 in l:
			var m := c.get_center()
			if m.distance_to(p) > SEARCH_R or c.size.x > 120.0 or c.size.y > 120.0:
				continue
			var off := (m - p).normalized() if m.distance_to(p) > 4.0 else Vector2.RIGHT
			var q: Vector2 = m + off * (maxf(c.size.x, c.size.y) * 0.5 + 16.0)
			if s.floor_at(q) and not s.blocked(q, 7.0):
				out.append(q)
	for i in range(6):
		var q: Vector2 = p + Vector2.from_angle(TAU * i / 6.0 + rng.randf() * 0.8) * rng.randf_range(60.0, 150.0)
		if s.floor_at(q) and not s.blocked(q, 7.0):
			out.append(q)
	out.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
	var mine: Array = [p] if nr == 0 else []
	for i in range(out.size()):
		if i % SEARCHERS == nr % SEARCHERS:
			mine.append(out[i])
	return mine if not mine.is_empty() else [p]

## Go to q, stand and look about there. True once done.
func _visit(e: Dictionary, st: Dictionary, q: Vector2, sp: float, dt: float) -> bool:
	if e.p.distance_to(q) > 16.0 and float(st.at) <= 0.0:
		var was: Vector2 = e.p
		if s.los(e.p, q) and not s.blocked_line(e.p, q):
			s.walk_to(e, q, sp, dt)
		else:
			s.walk_path(e, q, sp, dt)
		st.stuck = maxf(0.0, float(st.get("stuck", 0.0)) + (dt if e.p.distance_to(was) < sp * dt * 0.25 else -dt))
		if float(st.stuck) < 1.6:
			return false
	if float(st.at) <= 0.0:
		st.from = float(e.face)
	st.at = float(st.at) + dt
	e.moving = false
	e.face = s.turn(float(e.face), float(st.from) + 0.9 * sin(float(st.at) / HOLD * TAU), dt, 6.0)
	if float(st.at) < HOLD:
		return false
	st.at = 0.0
	st.stuck = 0.0
	return true

## step_enemy(), on patrol, before their pastimes. True: that was their turn.
func act(e: Dictionary, sp: float, dt: float) -> bool:
	if not minds(e):
		return false
	if not e.has("base_p"):
		e.base_p = e.p                 # where they belong
	if e.has("search"):
		var q: Dictionary = e.search
		q.t = float(q.t) - dt
		if _visit(e, q, q.spots[int(q.i)], sp * 0.62, dt):
			q.i = int(q.i) + 1
		if float(q.t) <= 0.0 or int(q.i) >= (q.spots as Array).size():
			e.erase("search")
			e.home_t = 25.0
			if not s.enemies.any(func(o): return not o.dead and o.has("search")):
				_say(e, "gone", true)
				lost_ring = 0.0
		return true
	if e.has("look"):
		var k: Dictionary = e.look
		k.t = float(k.t) - dt
		if _visit(e, k, k.p, sp * 0.5, dt) or float(k.t) <= 0.0:
			e.erase("look")
			e.home_t = 25.0
			_say(e, "nothing")
		return true
	if float(e.get("notice", 0.0)) > 0.12:
		return not e.has("life")     # stopped, looking your way
	if float(e.get("turn_t", 0.0)) > 0.0 and not e.has("life"):
		e.turn_t = float(e.turn_t) - dt
		e.moving = false
		e.face = s.turn(float(e.face), ((e.turn_p as Vector2) - e.p).angle(), dt, 5.0)
		return true
	if e.has("home_t"):
		e.home_t = float(e.home_t) - dt
		if e.p.distance_to(e.base_p) < 24.0 or float(e.home_t) <= 0.0:
			e.erase("home_t")
			e.to = e.p
			return false
		s.walk_path(e, e.base_p, sp * 0.5, dt)
		return true
	return false

# ------------------------------------------------------------------- bodies

## acts.gd fell(): somebody is lying there.
func fell(e: Dictionary, f: Dictionary):
	if minds_of_dead(e):
		bodies.append({"e": e, "f": f, "p0": e.get("base_p", e.p), "t": s.t, "found": false, "missed": false, "hidden": false, "heard": str(e.state) == "fight"})

func minds_of_dead(e: Dictionary) -> bool:
	return on and not e.has("dog") and not str(e.get("role", "")) in ["drone", "turret"]

func hidden(e: Dictionary) -> bool:
	return bodies.any(func(b): return is_same(b.e, e) and bool(b.hidden))

func _spots(e: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = p - e.p
	var r := BODY_R if light_at(p) > DARK or torch(e) else BODY_DARK
	return d.length() < r and (d.length() < 26.0 or absf(angle_difference(float(e.face), d.angle())) < FRONT) and s.los(e.p, p) and not s.smoked(e.p, p)

func _look_for_bodies():
	if not s.sec.is_empty():
		return                       # a company's guards run for the alarm instead (site_stealth.gd)
	for e in s.enemies:
		if not calm(e) or not human(e) or s.life != null and s.life.doing(e) != "":
			continue
		for b in bodies:
			if bool(b.found) or bool(b.hidden) or not _spots(e, b.f.p):
				continue
			for o in bodies:
				if (o.f.p as Vector2).distance_to(b.f.p) < 160.0:
					o.found = true
			for o in s.enemies:
				if not o.dead:
					o.wary = true
			_say(e, "body", true)
			s.g.audio.play("alert", Vector2.ZERO, -8.0)
			search(e, b.f.p, 1)
			help = {"p": b.f.p, "t": HELP_T}
			return

## Two more of them, from wherever they are, to look round p.
func send_two(p: Vector2, but = null):
	var l: Array = s.enemies.filter(func(e): return calm(e) and not e.boss and not e.has("search") and not is_same(e, but))
	l.sort_custom(func(a, b): return a.p.distance_to(p) < b.p.distance_to(p))
	for i in range(mini(2, l.size())):
		search(l[i], p, i)
		l[i].search.t = SEARCH_T + l[i].p.distance_to(p) / 40.0
		l[i].wary = true

## Somebody doesn't answer. Dragging them off doesn't help here, being quick does.
func _radio(dt: float):
	if not asking.is_empty():
		asking.t = float(asking.t) - dt
		if asking.e.dead or not calm(asking.e):
			asking.b.missed = false
			asking = {}
		elif float(asking.t) <= 0.0:
			_say(asking.e, "go", true)
			send_two(asking.b.p0, asking.e)
			asking = {}
		return
	if s.alarm or s.enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
		return
	for b in bodies:
		if bool(b.found) or bool(b.missed) or bool(b.heard) or not human(b.e) or s.t - float(b.t) < MISS_T:
			continue
		var l: Array = s.enemies.filter(func(e): return calm(e) and human(e) and not e.has("search"))
		if l.size() < 2:
			return
		l.sort_custom(func(p, q): return p.p.distance_to(s.player.p) < q.p.distance_to(s.player.p))
		b.missed = true
		asking = {"b": b, "e": l[0], "t": ANSWER_T}
		_say(l[0], "ask", true)
		s.g.notify("Radio: \"%s\"" % str(s.tactics.calls[0].line), ICE)
		return

# --------------------------------------------------------------- each frame

func step(dt: float):
	if dt <= 0.0 or not on:
		return
	lost_ring = maxf(0.0, lost_ring - dt)
	for r in rings:
		r.t = float(r.t) + dt
	rings = rings.filter(func(r): return float(r.t) < float(r.d))
	tick -= dt
	if tick <= 0.0 and not s.dead:
		tick = 0.25
		var dark_now: bool = s.life != null and not s.life.breaker.is_empty() and bool(s.life.breaker.off)
		if dark_now and not out and s.t > s.GRACE:
			for e in s.enemies:
				if calm(e) and e.p.distance_to(s.player.p) < 420.0:
					_say(e, "dark", true)
					break
		out = dark_now
		if not bodies.is_empty() and not s.alarm and s.t > s.GRACE:
			_look_for_bodies()
			_radio(0.25)
	if not help.is_empty():
		help.t = float(help.t) - dt
		if float(help.t) <= 0.0:
			send_two(help.p)
			help = {}
	if (s.enemies as Array).is_empty():
		return
	_floor()

# ---------------------------------------------------------------- what you see

func torch(e: Dictionary) -> bool:
	return human(e) and str(e.state) == "patrol" and (e.has("search") or e.has("look") or not e.has("life") and light_at(e.p) < DARK and minds(e))

func _lit() -> Array:
	var l: Array = s.enemies.filter(func(e): return not e.dead and s.visible_at(e.p, TORCH_R) and torch(e))
	if l.size() > TORCHES:
		l.sort_custom(func(a, b): return a.p.distance_to(s.player.p) < b.p.distance_to(s.player.p))
		l.resize(TORCHES)
	return l

func draw(v):
	for e in _lit():
		var d := Vector2.from_angle(float(e.face))
		v.add_light(e.p + d * 60.0, s.ground_lift(e.p) + 22.0, 85.0, Color(1.0, 0.94, 0.82), 0.8)

func _floor():
	if floor_n == null:
		if s.fx_node == null:
			return
		floor_n = Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		floor_n.material = mat
		floor_n.draw.connect(_draw_floor)
		s.world.add_child(floor_n)
		s.world.move_child(floor_n, s.fx_node.get_index())
	floor_n.queue_redraw()

func _draw_floor():
	if s.dead:
		return
	for e in _lit():
		_cone(e)
	for r in rings:
		var u := float(r.t) / float(r.d)
		for k in range(3):
			var w := u * 1.5 - k * 0.22
			if w > 0.0 and w < 1.0:
				floor_n.draw_arc(_up(r.p), float(r.r) * w, 0.0, TAU, 48, Color(ICE, 0.55 * (1.0 - w)), 1.4, true)
	if lost_ring > 0.0 and last != Vector2.INF:
		var k := minf(1.0, lost_ring / 3.0)
		for i in range(3):
			var w := fposmod(s.t * 0.45 + i / 3.0, 1.0)
			floor_n.draw_arc(_up(last), 4.0 + 13.0 * w, 0.0, TAU, 32, Color(ICE, 0.5 * (1.0 - w) * k), 1.2, true)

func _up(p: Vector2) -> Vector2:
	return p - Vector2(0, s.floor_rise(p) * s.vox.view_tan)

## A torch beam on the floor, soft at its sides and its end.
func _cone(e: Dictionary):
	var o: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 9.0
	var far: Array = []
	for k in range(13):
		var d := Vector2.from_angle(float(e.face) + lerpf(-TORCH_HALF, TORCH_HALF, k / 12.0))
		var ln := 8.0
		while ln < TORCH_R and s.floor_at(o + d * ln):
			ln += 9.0
		far.append(d * minf(ln, TORCH_R))
	var at := _up(o)
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for k in range(13):
		var side := 0.34 * smoothstep(0.0, 0.85, 1.0 - absf(k - 6.0) / 6.0)
		for j in range(6):
			var q: Vector2 = far[k] * (j / 5.0)
			verts.append(at + q)
			cols.append(Color(1.0, 0.93, 0.78, side * pow(maxf(0.0, 1.0 - q.length() / TORCH_R), 1.1)))
			if k > 0 and j > 0:
				var i := k * 6 + j
				idx.append_array([i - 7, i - 6, i, i - 7, i, i - 1])
	RenderingServer.canvas_item_add_triangle_array(floor_n.get_canvas_item(), idx, verts, cols)

## The ring and the eye over whoever is working you out.
func draw_hud(ci: CanvasItem):
	if s.dead or not on:
		return
	var sc := clampf(ci.get_viewport_rect().size.y / 900.0, 0.8, 1.6)
	for e in s.enemies:
		if e.dead or str(e.state) != "patrol" or own() or not s.visible_at(e.p, 0.0) or s.tactics.calls.any(func(c): return is_same(c.e, e)):
			continue
		var u := float(e.get("notice", 0.0))
		if u > 0.03 or e.has("search") or e.has("look"):
			_eye(ci, s.world.position + (e.p - Vector2(0, (s.ground_lift(e.p) + 47.0) * s.vox.view_tan)) * s.world.scale, u, sc)

func _eye(ci: CanvasItem, c: Vector2, u: float, sc: float):
	var col := Color(1, 1, 1).lerp(RED, clampf((u - 0.5) * 2.0, 0.0, 1.0))
	ci.draw_circle(c, 12.0 * sc, Color(0.025, 0.045, 0.07, 0.85))
	ci.draw_arc(c, 10.5 * sc, 0.0, TAU, 32, Color(1, 1, 1, 0.16), 3.0 * sc, true)
	if u > 0.0:
		ci.draw_arc(c, 10.5 * sc, -PI * 0.5, -PI * 0.5 + TAU * minf(u, 1.0), 32, col, 3.0 * sc, true)
	var lid := PackedVector2Array()
	for k in range(9):
		lid.append(c + Vector2(lerpf(-6.0, 6.0, k / 8.0), -3.4 * sin(PI * k / 8.0)) * sc)
	for k in range(9):
		lid.append(c + Vector2(lerpf(6.0, -6.0, k / 8.0), 3.4 * sin(PI * k / 8.0)) * sc)
	ci.draw_polyline(lid, col, 1.4 * sc, true)
	ci.draw_circle(c, 1.9 * sc, col)
