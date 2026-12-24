extends RefCounted
## The way up (street_jobs.gd types "rooftop" and "afterhours"): what these
## two are while you are still down in the city.
##
##   rooftop      a lift in a side street of the Market Plaza goes up to the
##                roofs (rooftops.gd)
##   afterhours   three ways into the same tower (after_hours.gd): the front
##                door, which wants a pass; the service door round the back;
##                and a lift to the roof next to its skylight. The pass hangs
##                on a clerk who is out among the stalls: come up behind them
##
## You come back down where you went up (surface.gd spot "lift"). Going up
## and coming back empty-handed keeps the contract open.

const T := 24.0
const REACH := 44.0
const BEHIND := 1.9              # rad off the way they look: they can't see you there
const PICK_R := 30.0
const PICK_T := 0.9
const SHY_T := 9.0
const TRIES := 3
const DOORS := {
	"front": {"name": "Front door", "text": "Show the pass and go in", "col": Color(0.5, 0.9, 1.0)},
	"service": {"name": "Service door", "text": "Take the service lift up", "col": Color(1.0, 0.75, 0.35)},
	"roof": {"name": "Lift to the roof", "text": "Go up, then down through the skylight", "col": Color(0.75, 0.6, 1.0)},
	"lift": {"name": "Lift to the roofs", "text": "Go up to the roofs", "col": Color(0.5, 0.9, 1.0)}}

var h                            # street_jobs.gd
var s
var ways: Array = []             # [{k, p (where you stand), at (the lift itself)}]
var clerk := {}
var stroll := Vector2.INF
var idle := 0.0
var shy := 0.0
var misses := 0
var pick := 0.0                  # how far your hand is in
var up := false

func _init(hub):
	h = hub
	s = h.s

func start():
	var kinds: Array = ["lift"] if str(h.m.type) == "rooftop" else ["front", "service", "roof"]
	var mk: Rect2 = h.area("market")
	if mk.size == Vector2.ZERO:
		mk = Rect2(Vector2.ZERO, Vector2(s.map.w, s.map.h) * T)
	for k in kinds:
		var p := _door(mk)
		var at := p + Vector2(0, -6)
		ways.append({"k": k, "p": p + Vector2(0, 18), "at": at})
		s.solids.append(Rect2(at + Vector2(-30, -14), Vector2(60, 24)))
	misses = int(h.m.get("misses", 0))
	if kinds.size() > 1 and not has_pass() and misses < TRIES:
		var c: Vector2 = h.nav.spot(Rect2(way("front").p - Vector2(330, 240), Vector2(660, 480)), h.rng, true, way("front").p, 90.0)
		if c == Vector2.INF:
			c = h.nav.at(h.nav.near(way("front").p + Vector2(80, 50), 20))
		clerk = h.person(c, h.Folk.make("blazer", int(h.m.seed) % 77777), {"aloof": true, "doing": "browse"})
	s.objective = {"kind": "street", "p": ways[0].p, "done": false, "taken": false}

## The foot of a house: open ground in front of it on one level, not too far
## from the market and away from the other doors.
func _door(area: Rect2) -> Vector2:
	var best := Vector2.INF
	var bv := -INF
	for hs: Rect2i in s.map.get("houses", []):
		var i: int = h.nav.near(Vector2(hs.position.x + hs.size.x * 0.5, hs.end.y + 0.5) * T, 1)
		if i < 0:
			continue
		var p: Vector2 = h.nav.at(i)
		if p.y < hs.end.y * T or absf(p.x - (hs.position.x + hs.size.x * 0.5) * T) > T:
			continue
		var v: float = h.rng.randf() * 4.0 - 0.01 * p.distance_to(p.clamp(area.position, area.end))
		for x in [-1, 0, 1]:
			for y in [0, 1, 2]:
				var q := p + Vector2(x, y) * T
				v += 1.0 if h.nav.is_open(q) and h.nav.level(q) == h.nav.level(p) else -2.0
		for w in ways:
			var d: float = (w.p as Vector2).distance_to(p)
			v += -40.0 if d < 170.0 else (-0.01 * maxf(0.0, d - 420.0))
		if v > bv:
			bv = v
			best = p
	return best if best != Vector2.INF else h.nav.at(h.nav.near(area.get_center(), 60))

func way(k: String) -> Dictionary:
	for w in ways:
		if str(w.k) == k:
			return w
	return ways[0]

func has_pass() -> bool:
	return bool(h.m.get("pass", false))

func heat() -> float:
	return 1.0 if pick > 0.0 else 0.0

func pace() -> float:
	return 1.0

func shot(b: Dictionary, q: Vector2):
	if not clerk.is_empty() and Geometry2D.get_closest_point_to_segment(clerk.p, b.p, q).distance_to(clerk.p) < 9.0:
		b.life = -1.0
		_lose("They ran. The front door is out", true)

func strike() -> bool:
	return false

# -------------------------------------------------------------------- step

func step(dt: float):
	var best: Dictionary = ways[0]
	for w in ways:
		if (str(w.k) != "front" or has_pass()) and (str(best.k) == "front" and not has_pass() or (w.p as Vector2).distance_to(h.me()) < (best.p as Vector2).distance_to(h.me())):
			best = w
	if h.m.has("plan"):          # settled at the table (careers/heists.gd)
		best = way(str(h.m.plan))
	s.objective.p = best.p
	if clerk.is_empty() or has_pass():
		return
	shy = maxf(0.0, shy - dt)
	if pick > 0.0:
		if not behind() or clerk.p.distance_to(h.me()) > PICK_R + 10.0:
			pick = 0.0
			_caught()
			return
		pick += dt / PICK_T
		if pick >= 1.0:
			pick = 0.0
			h.m["pass"] = true
			h.g.audio.play("purchase", Vector2.ZERO, -8.0)
			h.g.notify("You have the pass. Keep your gun away and the front door is yours", h.GOOD)
			h.send_off(clerk)
			clerk = {}
		return
	if stroll == Vector2.INF:
		idle -= dt
		clerk.moving = false
		if idle <= 0.0:
			stroll = h.nav.spot(Rect2(way("front").p - Vector2(360, 260), Vector2(720, 520)), h.rng, true, clerk.p, 80.0)
			if stroll == Vector2.INF:
				idle = 2.0
	elif h.walk(clerk, stroll, 74.0 if shy > 0.0 else 44.0, dt):
		stroll = Vector2.INF
		idle = h.rng.randf_range(4.0, 8.0)

## Are you where they can't see you?
func behind() -> bool:
	return absf(angle_difference(float(clerk.face), (h.me() - (clerk.p as Vector2)).angle())) > BEHIND

func _caught():
	misses += 1
	h.m["misses"] = misses
	shy = SHY_T
	stroll = Vector2.INF
	idle = 0.0
	clerk["eyes"] = h.me()
	if misses >= TRIES:
		_lose("They've had enough and gone home. The front door is out: use one of the others", false)
	else:
		h.say("A clerk", str(s.site.name), ["Can I help you?", "Hands to yourself, thank you."][misses % 2], h.WARN)

func _lose(why: String, scared: bool):
	h.g.notify(why, h.WARN)
	h.m["misses"] = TRIES
	misses = TRIES
	if scared:
		h.scare(clerk.p, 220.0)
	h.send_off(clerk)
	clerk = {}

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	if up or h.hot:
		return {}
	for w in ways:
		if (w.p as Vector2).distance_to(h.me()) < REACH:
			if str(w.k) == "front" and not has_pass():
				return {"at": w.at, "do": "locked", "text": h.key() + " Front door: staff passes only"}
			return {"at": w.at, "do": "up", "ref": w, "text": "%s %s" % [h.key(), str(DOORS[w.k].text)]}
	if not clerk.is_empty() and pick <= 0.0 and clerk.p.distance_to(h.me()) < PICK_R:
		return {"at": clerk.p, "do": "pick", "text": h.key() + (" Lift their pass" if behind() else " Lift their pass (they can see you)")}
	return {}

func use(what: String, ref):
	match what:
		"locked":
			h.g.audio.play("tick", Vector2.ZERO)
			h.g.notify("A clerk from upstairs is out among the stalls. Come up behind them and take their pass" if misses < TRIES else "No pass, no door. Try the service door or the roof", h.WARN)
		"pick":
			if behind():
				pick = 0.01
			else:
				_caught()
		"up":
			go(ref)

func go(w: Dictionary):
	var roofs: bool = str(h.m.type) == "rooftop"
	var o := {"mission": h.m, "site_key": str(s.opts.get("site_key", s.site.get("key", ""))), "pad": int(s.opts.get("pad", 1)), "lift_p": w.p, "way": str(w.k),
		"label": "UP TO THE ROOFS" if roofs else "THE TOP FLOOR", "sub": str(s.site.name)}
	h.g.ground.ensure_mode()
	if h.g.scenes.switch("roofs" if roofs else "afterhours", o):
		up = true
		s.leaving = true
		h.g.audio.play("clamp", Vector2.ZERO)

func text() -> String:
	if str(h.m.type) == "rooftop":
		return "Take the lift at the foot of the housing up to the roofs"
	if h.m.has("plan"):
		return {"front": "Go in by the front door. Your pass is good", "service": "Take the service door, they've cleared it for you", "roof": "Take the lift to the roof. The skylight is open"}[str(h.m.plan)]
	if has_pass():
		return "Go in by the front door with your pass, or by the service door or the roof"
	return "Find a way up: the service door, the lift to the roof, or a clerk's pass for the front door"

func hud() -> Array:
	return []

# ----------------------------------------------------------------- drawing

func draw(v):
	for w in ways:
		var at: Vector2 = w.at
		if not s.visible_at(at, 80.0):
			continue
		var gz: float = s.ground_lift(w.p)
		v.put("vx_rf_streetlift", at, 0.0, 1.0, Color(0, 0, 0, 1), gz, at.y + 8.0)
		v.add_light(w.p, gz + 26.0, 95.0, DOORS[w.k].col, 0.9)

func fx():
	for w in ways:
		if s.visible_at(w.p, 40.0):
			h.ring(w.p, 1.0 if str(w.k) != "front" or has_pass() else 0.0, DOORS[w.k].col, 15.0)
	if not clerk.is_empty() and s.visible_at(clerk.p, 30.0) and clerk.p.distance_to(h.me()) < 260.0:
		h.ring(clerk.p, pick, h.GOOD if behind() else h.WARN, 12.0)

func over_hud():
	for w in ways:
		var d: float = (w.p as Vector2).distance_to(h.me())
		if s.visible_at(w.p, 40.0) and d < 420.0:
			h.label(w.p, str(DOORS[w.k].name), DOORS[w.k].col, 78.0)
	if not clerk.is_empty() and s.visible_at(clerk.p, 40.0) and clerk.p.distance_to(h.me()) < 300.0:
		h.label(clerk.p, "Clerk with a pass", h.TEAL)
