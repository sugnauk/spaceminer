extends "res://src/careers/kith_jobs.gd"
## A ship to stay with: the space mission that only the big crew stories have
## (onfoot/crew_tales_own.gd, kind "shadow"). Reached as g.mjobs; jobs.gd hands
## every call for this kind over (mine()), as for kin_jobs.gd.
##
##   chase   it bolts when you come near and turns to shake you off. Close behind
##           it, your mate reads the papers off its beacon. Hit it and it calls
##           for help: over.
##   follow  it goes somewhere, and must not notice. Hang back, and slow right
##           down when it stops to listen. Too close or too loud and it is gone.
##
##   slip    lie alongside while somebody comes aboard, and get away from the
##           ships that would rather they stayed: far enough, or all of them down.
##   pit     win any fight in the pit of the Last Call (careers/pit.gd says when).
##   song, night   the Bride's: mate_song.gd.
##
## Job fields: way, prey {name, model, cls}, ship (its id), st "wait" | "run",
## done (0..1), away (s out of touch), wary (0..1), ran (s since it set off), leg.

const Song := preload("res://src/careers/mate_song.gd")

const KINDS := ["shadow"]
const START_R := 850.0
const READ_R := 340.0                 # chase: near enough to read it
const READ_T := 32.0                  # s of that
const NEAR := 360.0                   # follow: nearer than this it notices
const FAR := 1000.0                   # and past this you are losing it
const LOST_R := 1700.0
const LOST_T := 9.0
const PACE := {"chase": 0.74, "follow": 0.5}      # of your own top speed
const WAY_LONG := 8200.0              # how far it leads you
const LISTEN := [13.0, 4.0]           # s between two stops, and how long one is
const LOUD := 130.0                   # faster than this it hears you when it listens
const TURN := 1.5                     # rad/s
const TOUGH := 6.0
const PICK_R := 170.0                 # slip: this near the barge, and still
const PICK_T := 5.0
const CLEAR_R := 2300.0               # from it, and nobody follows any more
const BUYERS := [3, 3, 4, 4, 5]

var song

func _init(game):
	super(game)
	song = Song.new(game)

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

func size(o: Dictionary, sd: Dictionary):
	o.merge({"way": str(sd.way), "prey": (sd.prey as Dictionary).duplicate(), "st": "wait", "done": 0.0, "away": 0.0, "wary": 0.0, "ran": 0.0, "leg": 0, "got": 0}, true)

func prey(o: Dictionary) -> Dictionary:
	var l := ships(o)
	return l[0] if not l.is_empty() else {}

func _pace(o: Dictionary) -> float:
	return clampf(float(g.ship.st.get("top", 400.0)), 180.0, 900.0) * float(PACE[str(o.way)])

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi or str(o.way) == "pit":
		return
	if song.mine(o):
		song.step(o, wi, pos, dt)
		return
	var s := prey(o)
	if s.is_empty() and str(o.way) == "slip" and str(o.st) == "run":
		s = {"p": o.site, "hp": 1.0}      # she is off the barge: it can look after itself
	if s.is_empty():
		if o.get("spawned", false):
			g.jobs.fail(o, "%s is gone" % str(o.prey.name).to_lower())
			return
		s = _ship(o, "vharr" if str(o.way) == "follow" else "concord", str(o.prey.cls), o.site, "")
		s.merge({"scripted": true, "pact": true, "tough": TOUGH, "a": _rng(o).randf() * TAU}, true)
		if str(o.prey.model) != "":
			s.model = str(o.prey.model)
		s.hp = g.combat.hp_cap(s)
		o.hp = s.hp
		o.spawned = true
	var d := pos.distance_to(s.p)
	if str(o.way) == "slip":
		_slip(o, s, pos, d, dt)
		return
	if s.get("disabled", false) or float(s.hp) < float(o.hp) * 0.97:
		_gone(o, "you fired on it")
		return
	s.hp = maxf(float(s.hp), 1.0)
	if str(o.st) == "wait":
		if d < START_R:
			o.st = "run"
			o.head = ((s.p as Vector2) - pos).angle()
			_say("It has seen you, and it's running. Stay close behind it" if str(o.way) == "chase" else "It's moving off. Hang back, and keep it in sight", GOLD)
		return
	o.ran = float(o.ran) + dt
	if str(o.way) == "chase":
		_chase(o, s, pos, d, dt)
	else:
		_follow(o, s, pos, d, dt)
	if not g.S.contracts.active.has(o):
		return
	o.away = float(o.away) + dt if d > LOST_R else maxf(0.0, float(o.away) - dt * 2.0)
	if float(o.away) > LOST_T:
		_gone(o, "you lost it")

func _fly(o: Dictionary, s: Dictionary, to: float, v: float, dt: float):
	s.a = rotate_toward(float(s.a), to, TURN * dt)
	s.v = Vector2.from_angle(float(s.a)) * v
	s.p = (s.p as Vector2) + (s.v as Vector2) * dt

func _chase(o: Dictionary, s: Dictionary, pos: Vector2, d: float, dt: float):
	# a new way every few seconds, never back over you
	var leg := int(float(o.ran) / 5.5)
	if leg != int(o.leg):
		o.leg = leg
		var r := _rng(o)
		for i in range(leg):
			r.randf()
		o.head = ((s.p as Vector2) - pos).angle() + r.randf_range(-1.15, 1.15)
		_sound("tick", s.p)
	_fly(o, s, float(o.head), _pace(o) * (1.12 if d < 200.0 else 1.0), dt)
	o.reading = d < READ_R
	if o.reading:
		var was := float(o.done)
		o.done = minf(1.0, was + dt / READ_T)
		_beam(pos, s.p, GOLD, dt * 0.5)
		if int(was * 4.0) != int(float(o.done) * 4.0) and float(o.done) < 1.0:
			_say(["", "That's who sold it. Keep close", "Halfway through. Whoever packed this can't spell", "Nearly. Don't lose it now"][int(float(o.done) * 4.0)], GOLD)
	if float(o.done) >= 1.0:
		cleanup(o)
		g.economy.complete(o)

func _slip(o: Dictionary, s: Dictionary, pos: Vector2, d: float, dt: float):
	g.jobs.send_help(o)
	if str(o.st) == "wait":
		if s.get("disabled", false) or float(s.hp) < float(o.hp) * 0.97:
			_gone(o, "you fired on the saleroom")
			return
		o.reading = d < PICK_R and _slow(SLOW)
		o.ran = clampf(float(o.ran) + (dt if o.reading else -dt), 0.0, PICK_T)
		if o.reading:
			_beam(pos, s.p, GOLD, dt * 0.3)
		if float(o.ran) >= PICK_T:
			o.st = "run"
			o.site = s.p
			o.barge = int(s.id)
			_raid(o, s.p, int(BUYERS[clampi(int(o.tier), 0, 4)]), "The buyers have noticed. Get clear of the saleroom")
			_say("She's aboard, with somebody else's umbrella. Go!", GOLD)
		return
	o.done = clampf(d / CLEAR_R, 0.0, 1.0)
	if float(o.done) >= 1.0 or buyers(o).is_empty():
		cleanup(o)
		g.economy.complete(o)

func buyers(o: Dictionary) -> Array:
	return ships(o).filter(func(x): return int(x.id) != int(o.get("barge", -1)) and not x.get("disabled", false))

## You won in the pit (careers/pit.gd settle()).
func pit_won():
	for o in g.S.contracts.active.duplicate():
		if mine(o) and str(o.way) == "pit":
			g.economy.complete(o)

func draw_voxel(v, wi: int):
	for o in g.S.contracts.active:
		if mine(o) and song.mine(o) and int(o.planet) == wi and o.get("spawned", false):
			song.draw_voxel(v, o)

func listening(o: Dictionary) -> bool:
	return str(o.way) == "follow" and fmod(float(o.ran), LISTEN[0] + LISTEN[1]) > LISTEN[0]

func _follow(o: Dictionary, s: Dictionary, pos: Vector2, d: float, dt: float):
	var still := listening(o)
	if still != bool(o.get("still", false)):
		o.still = still
		if still:
			_say("It has stopped to listen. Slow down", SOFT)
			_sound("or_hum", s.p, 0.6)
	if still:
		s.a = rotate_toward(float(s.a), (pos - (s.p as Vector2)).angle(), 0.7 * dt)
	else:
		_fly(o, s, float(o.head) + 0.55 * sin(float(o.ran) * 0.21), _pace(o), dt)
		o.done = minf(1.0, float(o.done) + _pace(o) * dt / WAY_LONG)
	var loud: bool = still and d < FAR and (g.S.velocity as Vector2).length() > LOUD
	o.seen = d < NEAR or loud
	o.wary = clampf(float(o.wary) + dt * ((0.5 if d < NEAR else 0.32) if o.seen else -0.12), 0.0, 1.0)
	if float(o.wary) >= 1.0:
		_gone(o, "it noticed you and jumped away")
	elif float(o.done) >= 1.0:
		cleanup(o)
		g.economy.complete(o)

const SOFT := Color("#ff9a6a")

func _gone(o: Dictionary, why: String):
	g.jobs.fail(o, why)

# --------------------------------------------------------- where, what, how

func target(o: Dictionary) -> Dictionary:
	if song.mine(o):
		return song.target(o)
	if str(o.way) == "slip" and str(o.st) == "run":      # out: straight on, away from it
		var out: Vector2 = (g.S.player as Vector2) - (o.site as Vector2)
		return {"planet": int(o.planet), "p": g.jobs.near_site(int(o.planet), o.site, out.angle(), CLEAR_R), "label": "GET CLEAR"}
	var s := prey(o)
	return {"planet": int(o.planet), "p": o.site if s.is_empty() else s.p, "label": str(o.prey.name).to_upper()}

func progress(o: Dictionary) -> float:
	return clampf(float(o.get("done", 0.0)), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	if song.mine(o):
		return song.steps(o, here, go)
	var on: bool = here or str(o.st) == "run"
	if str(o.way) == "pit":
		return [[go, on], ["Dock at the Last Call", g.dens.aboard() == "liner"], ["Win any fight in the pit", false]]
	if str(o.way) == "slip":
		return [[go, on], ["Hold still beside the saleroom barge", str(o.st) == "run"], ["Get clear of the buyers' ships, or beat them  %d%%" % (roundi(progress(o) * 100.0) if str(o.st) == "run" else 0), false]]
	if str(o.way) == "chase":
		return [[go, on], ["Come up behind the %s" % str(o.prey.name), str(o.st) == "run"], ["Stay close while its papers are read  %d%%" % roundi(progress(o) * 100.0), false], ["Don't fire on it", false]]
	return [[go, on], ["Find the %s" % str(o.prey.name), str(o.st) == "run"], ["Follow it, not too close  %d%%" % roundi(progress(o) * 100.0), false], ["Slow down when it stops to listen", false]]

# ------------------------------------------------------------------ drawing

func draw(d, o: Dictionary, _col: Color, k: float):
	if song.mine(o):
		song.draw(d, o, _col, k)
		return
	if str(o.way) == "pit":
		return
	var s := prey(o)
	if str(o.way) == "slip":
		if str(o.st) == "wait" and not s.is_empty() and d.visible(s.p, 400.0):
			var on: bool = o.get("reading", false)
			d.ci.draw_arc(s.p, PICK_R, 0, TAU, 56, Color(GOLD, 0.45), 1.5 * k)
			d.ci.draw_arc(s.p, PICK_R - 8.0, -PI / 2, -PI / 2 + TAU * float(o.ran) / PICK_T, 56, GOLD, 4.0 * k)
			d.label((s.p as Vector2) + Vector2(0, -PICK_R - 10.0 * k), "SHE'S SAYING HER GOODBYES" if on else "HOLD STILL HERE", GOLD, 11)
		return
	if s.is_empty() or not d.visible(s.p, 1200.0):
		return
	var at: Vector2 = s.p
	var u := progress(o)
	if str(o.st) == "wait":
		d.label(at + Vector2(0, -70.0 * k), str(o.prey.name).to_upper(), GOLD, 11)
		return
	var away := float(o.away) > 0.5
	if str(o.way) == "chase":
		var on: bool = o.get("reading", false)
		d.ci.draw_arc(at, READ_R, 0, TAU, 72, Color(GOLD if on else SOFT, 0.4 if on else 0.22), 1.5 * k)
		d.ci.draw_arc(at, 62.0, -PI / 2, -PI / 2 + TAU * u, 48, GOLD, 3.5 * k)
		d.label(at + Vector2(0, -78.0 * k), "LOSING IT" if away else ("READING  %d%%" % int(u * 100.0) if on else "GET CLOSER"), HARD if away else (GOLD if on else SOFT), 11)
		return
	var w := float(o.wary)
	var col := GOLD.lerp(HARD, w)
	d.ci.draw_arc(at, NEAR, 0, TAU, 72, Color(HARD if o.get("seen", false) else SOFT, 0.3), 1.5 * k)
	if w > 0.02:
		d.ci.draw_arc(at, 62.0, -PI / 2, -PI / 2 + TAU * w, 48, col, 3.5 * k)
	var words := "LOSING IT" if away else ("IT HEARS YOU" if o.get("seen", false) else ("LISTENING: SLOW DOWN" if listening(o) else "FOLLOWING  %d%%" % int(u * 100.0)))
	d.label(at + Vector2(0, -78.0 * k), words, col, 11)
