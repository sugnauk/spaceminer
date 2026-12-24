extends RefCounted
## The first mission of a final chapter (kind "muster", tools/content_act3.py):
## three spires close the jump lanes of a system, lightning strung between the
## ones that stand. Each you break opens its lane, and whoever waits behind it
## comes through to fight beside you, if they trust you enough to. The enemy
## answers every one, and comes in force once the last is down. Reached as
## g.muster through war_jobs.gd, which jobs.gd hands the kind to; the chain's
## step says whose lanes they are, so any enemy's final chapter can use it.
##
## What earlier decisions change is the step's: `more` brings a ship more through
## a lane, `guard` one more guard on every spire, `thin` one ship fewer in each
## answer. Whoever is in `quiet` comes, but doesn't fight: they wait by their lane.
##
## Job fields: lanes [{who, name, open, came}], wave (answers sent), last (the
## final force is out). Ships carry wjob = the job's id, spires also `spire`.

const Energy := preload("res://src/art/energy.gd")

const R := 640.0                 # the spires stand this far from the middle
const ROOM := 1500.0             # they rise when you come this near
const TOUGH := 0.34              # of a defence turret's hull and shields
const WEB_R := 26.0              # this near a strand it has you
const WEB_HIT := 0.045           # of your hull and shields a tick
const WEB_GAP := 0.5
const WEB_SLOW := 3.0
const SHIPS := 2                 # that come through a lane
const FAR := 900.0               # from where they come in
const LAST := ["destroyer", "gunship", "fighter", "fighter", "corvette"]
const FRIEND := 5.0              # how much tougher than a hired interceptor they are
const MEND := 0.35              # of your hull, from each friend who comes through
const GOOD := Color("#8fe07a")
const RED := Color("#ff5a4a")
## Lightning between the spires, and their glow: [strand, its second thread].
const WEB := {"vharr": [Color(1.0, 0.24, 0.32), Color(0.9, 0.32, 0.65)], "concord": [Color(0.35, 0.72, 1.0), Color(1.0, 0.82, 0.45)],
	"rust": [Color(1.0, 0.58, 0.20), Color(1.0, 0.86, 0.50)]}

var g
var web_t := 0.0
var strands := true              # the lightning is up (for drawing)

func _init(game):
	g = game

func site(o: Dictionary) -> Vector2:
	if o.has("mid"):
		return o.mid
	o.mid = g.jobs.rim_pos(int(o.planet))
	return o.mid

func size(o: Dictionary):
	o.erase("mid")
	o.lanes = []
	for l in g.story.step_def(o).get("lanes", []):
		o.lanes.append({"who": str(l[0]), "name": str(l[1]), "open": false, "came": false})
	o.wave = 0
	o.last = false

func spot(o: Dictionary, i: int) -> Vector2:
	return site(o) + Vector2.from_angle(-PI * 0.5 + TAU * i / 3.0) * R

func ships(o: Dictionary) -> Array:
	return g.wjobs.ships(o)

func spire(o: Dictionary, i: int) -> Dictionary:
	for s in ships(o):
		if int(s.get("spire", -1)) == i:
			return s
	return {}

func opened(o: Dictionary) -> int:
	return o.lanes.filter(func(l): return bool(l.open)).size()

func raiders(o: Dictionary) -> int:
	return ships(o).filter(func(s): return not s.has("spire") and not s.get("disabled", false)).size()

## Do they come when their lane opens? The Oruun come to anyone who is at war
## for them.
func will(who: String) -> bool:
	return true if who == "oruun" else g.war.will(who)

func force(o: Dictionary, who: String) -> int:
	var sd: Dictionary = g.story.step_def(o)
	if who in sd.get("quiet", []):
		return 0
	var n := SHIPS
	for f in sd.get("more", {}):
		if g.story.flag(str(f)) and str(sd.more[f]) in ["all", who]:
			n += 1
	return n

## How many of a step's flags you have.
func _count(o: Dictionary, k: String) -> int:
	return (g.story.step_def(o).get(k, []) as Array).filter(func(f): return g.story.flag(str(f))).size()

## What stands in the lanes.
func noun(o: Dictionary) -> String:
	return str(g.story.step_def(o).get("spire", "spire"))

# ------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	var mid := site(o)
	if not o.get("spawned", false):
		if pos.distance_to(mid) > ROOM:
			return
		o.spawned = true
		for i in range(3):
			_spire(o, wi, i)
			_answer(o, wi, spot(o, i), 1 + int(o.tier) / 2 + _count(o, "guard"))
		g.combat.alert("Three %ss hold the lanes shut. Break them" % noun(o), RED, true, "The lanes are shut")
		return
	for i in range(3):
		if not bool(o.lanes[i].open) and spire(o, i).is_empty():
			_open(o, wi, i)
	_web(o, pos, dt)
	if bool(o.last) and raiders(o) == 0:
		g.economy.complete(o)

func _spire(o: Dictionary, wi: int, i: int):
	var s: Dictionary = g.wjobs._raider(o, wi, "pdturret", spot(o, i))
	s.spire = i
	s.tough = float(s.tough) * TOUGH
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)
	s.model = "vx_lane_spire_" + str(o.foe)
	s.sc = 1.5
	s.hit_as = "heavy"

func _answer(o: Dictionary, wi: int, at: Vector2, n: int, cls := ["fighter", "gunship", "fighter", "corvette"]):
	for i in range(n):
		var s: Dictionary = g.wjobs._raider(o, wi, str(cls[i % cls.size()]), at + Vector2.from_angle(TAU * i / n + 0.6) * 150.0)
		s.a = (at - site(o)).angle()
		_ring(s.p)

func _ring(p: Vector2):
	if not g.smoke:
		g.rings.append({"p": p, "r": 6.0, "max": 90.0, "life": 0.5, "col": Color("#bfe6ff")})

## A spire has gone: its lane is a road again.
func _open(o: Dictionary, wi: int, i: int):
	var l: Dictionary = o.lanes[i]
	var who := str(l.who)
	var sd: Dictionary = g.story.step_def(o)
	l.open = true
	l.came = will(who)
	var at := spot(o, i)
	var out := (at - site(o)).normalized()
	if bool(l.came):
		var many := force(o, who)
		for k in range(many):
			var p := at + out * 260.0 + out.orthogonal() * (k - (many - 1) * 0.5) * 90.0
			var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, "you", "interceptor", p), int(o.tier), false)
			s.tough = float(s.tough) * FRIEND    # they came to stay
			s.hp = g.combat.hp_cap(s)
			s.sh = g.combat.sh_cap(s)
			s.ally_job = int(o.id)
			s.scripted = true
			s.from = "ally"
			s.model = g.jobs.HELP_CLS[who]
			s.a = (-out).angle()
			_ring(p)
		# their repair drones reach you too
		g.S.flag_hp = minf(g.combat.flag_max(), g.combat.flag_hp() + g.combat.flag_max() * MEND)
	g.story.speak([(sd.came if l.came else sd.alone)[who]])
	if not g.smoke:
		g.blasts.add(at, 90.0, 1.4, 26.0)
		g.blasts.shock(at, 420.0, 1.4)
		g.audio.play("warp", at, 2.0)
		g.audio.score.sting(who if bool(l.came) else "you")
		g.progress.show_banner("%s IS OPEN" % str(l.name).to_upper(), "Here they come: %s" % g.jobs.help_name(who) if bool(l.came) else "Nobody comes. They don't trust you enough yet", GOOD if bool(l.came) else Color("#c8d0da"), 5)
	var n := opened(o)
	o.wave = n
	var less := _count(o, "thin")
	if n < 3:
		_answer(o, wi, site(o) - out * FAR * 0.6, maxi(1, int(o.tier) + n - less))
		return
	o.last = true
	_answer(o, wi, site(o) + Vector2(0, FAR), maxi(3, LAST.size() + int(o.tier) - 2 - less), LAST)
	g.combat.alert("Every lane is open. Here comes all they have left", RED, true, "Their last force")

## The strands between the spires that stand burn you and hold you back.
func webs(o: Dictionary) -> Array:
	var out: Array = []
	for i in range(3):
		var j := (i + 1) % 3
		if not bool(o.lanes[i].open) and not bool(o.lanes[j].open):
			out.append([spot(o, i), spot(o, j)])
	return out

func _web(o: Dictionary, pos: Vector2, dt: float):
	web_t = maxf(0.0, web_t - dt)
	if g.combat.flag_down() or (g.get("abilities") != null and g.abilities.cloaked()):
		return
	for w in webs(o):
		if Geometry2D.get_closest_point_to_segment(pos, w[0], w[1]).distance_to(pos) > WEB_R:
			continue
		g.S.velocity = (g.S.velocity as Vector2) * exp(-WEB_SLOW * dt)
		if web_t <= 0.0:
			web_t = WEB_GAP
			g.pilot.take_hit(g.combat.flag_max() * WEB_HIT, w[0], str(o.foe))
			if not g.smoke:
				g.shake(4.0)
				g.audio.play("ab_emp", pos, -6.0)

# ------------------------------------------------------- what to do, where

func target(o: Dictionary) -> Dictionary:
	var wi := int(o.planet)
	if not o.get("spawned", false) or wi != int(g.S.current):
		return {"planet": wi, "p": site(o), "label": "THE CLOSED LANES"}
	var me: Vector2 = g.S.player
	if bool(o.last):
		var best := {}
		for s in ships(o):
			if not s.get("disabled", false) and (best.is_empty() or me.distance_to(s.p) < me.distance_to(best.p)):
				best = s
		return {"planet": wi, "p": best.get("p", site(o)), "label": "THEIR LAST FORCE  %d LEFT" % raiders(o)}
	var at := -1
	for i in range(3):
		if not bool(o.lanes[i].open) and (at < 0 or me.distance_to(spot(o, i)) < me.distance_to(spot(o, at))):
			at = i
	return {"planet": wi, "p": spot(o, maxi(0, at)), "label": "%s ACROSS " % noun(o).to_upper() + str(o.lanes[maxi(0, at)].name).to_upper()}

func progress(o: Dictionary) -> float:
	return 0.28 * opened(o) + (0.1 if bool(o.last) else 0.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var out: Array = [[go, here]]
	for l in o.lanes:
		var who: String = g.jobs.help_name(str(l.who))
		out.append(["Break the %s across %s  (%s)" % [noun(o), str(l.name), ("%s came" if bool(l.came) else "%s stayed away") % who if bool(l.open) else ("%s will come" if will(str(l.who)) else "%s won't come yet") % who], bool(l.open)])
	out.append(["Beat the last force they send", false])
	return out

# ----------------------------------------------------------------- drawing

func draw_voxel(v, o: Dictionary):
	if not o.get("spawned", false):
		return
	var t := float(g.time)
	var col: Color = WEB[str(o.foe)][0]
	var col2: Color = WEB[str(o.foe)][1]
	for w in webs(o):
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		if not g.drawer.visible((a + b) * 0.5, R):
			continue
		for k in range(2):
			Energy.bolt(v, a, b, v.energy(col2 if k == 1 else col), int(t * 11.0) + k * 17, 1.5 - 0.5 * k, 46.0, 14.0 * sin(t * 3.0 + k * 2.0), -5.0e5)
		for k in range(4):
			v.add_light(a.lerp(b, (k + 0.5) / 4.0), 40.0, 260.0, col, 0.7 + 0.4 * sin(t * 13.0 + k * 1.9))
	for i in range(3):
		var p := spot(o, i)
		if not g.drawer.visible(p, 400.0):
			continue
		if not bool(o.lanes[i].open):
			var beat := 0.5 + 0.5 * sin(t * 3.0 + i * 2.0)
			v.add_light(p, 70.0, 320.0, col, 1.0 + 0.8 * beat)
			Energy.orb(v, p, 13.0 + 3.0 * beat, v.energy(col), t + i, 96.0)
		else:
			# the open lane: a road of light the way they came
			var out := (p - site(o)).normalized()
			var c := Color(0.45, 0.85, 1.0)
			for k in range(7):
				var u := fposmod(t * 0.35 + k / 7.0, 1.0)
				var q := p + out * (720.0 - 820.0 * u)
				v.add_light(q, 20.0, 150.0, c, 1.1 * sin(u * PI))
				g.vworld._defer_fx("halo", [q, 46.0, c, 0.4 * sin(u * PI)])
			if bool(o.lanes[i].came) and force(o, str(o.lanes[i].who)) == 0:
				# the ones who came unarmed lie off their lane with their lamps lit
				var at := p + out * 190.0 + Vector2(0, 8.0 * sin(t * 0.7))
				v.put("vx_sixth_ship", at, (-out).angle(), 0.6, Color(0, 0, 0, 1), 10.0, at.y)
				v.add_light(at, 40.0, 260.0, Color(1.0, 0.82, 0.45), 1.1 + 0.3 * sin(t * 1.7))

func draw(d, o: Dictionary, k: float):
	if not o.get("spawned", false):
		return
	for i in range(3):
		if not bool(o.lanes[i].open) and d.visible(spot(o, i), 120.0):
			d.label(spot(o, i) + Vector2(0, 96.0 * k), str(o.lanes[i].name).to_upper(), RED, 10)
