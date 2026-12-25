extends "res://src/careers/kith_jobs.gd"
## The Bride's song: two of Solenne's missions (onfoot/crew_tales_own.gd), ways
## of the kind "shadow". mate_jobs.gd hands them over.
##
##   song   a string of stones that each hold a bit of it. Lie still beside one
##          and Solenne hears where it goes next. She comes up at the last.
##   night  she sings, and rings go out from her with a gap in each. Be in the
##          gap as it passes you. Three rings are a verse; miss one and she
##          begins the verse again. Nothing here can hurt you.
##
## Job fields: st "wait" | "run" | "rise", done (0..1); song: spots [{p, t, st}];
## night: ring {t, r, gap}, n (rings kept).

const FishBody := preload("res://src/art/fish_body.gd")

const COL := Color("#e08af0")
const NEAR := 1500.0
const STONES := 5
const STONE_GAP := 720.0
const LISTEN_R := 150.0
const LISTEN_T := 6.0
const RISE_T := 5.0

const VERSES := 5
const RINGS := 3                      # to a verse
const BREATH := 1.7                   # s she shows you the gap before she sings
const RING_V := 135.0
const GAP := 0.5                      # half of it, rad
const IN_R := 150.0                   # nearer than this and she has no room to sing
const OUT_R := 640.0
const BODY := 1.35

func mine(o: Dictionary) -> bool:
	return str(o.get("way", "")) in ["song", "night"]

func setup(o: Dictionary):
	var r := _rng(o)
	o.spawned = true
	o.spots = []
	if str(o.way) == "night":
		o.merge({"n": 0, "ring": {}}, true)
		return
	var wi := int(o.planet)
	var out: Vector2 = ((o.site as Vector2) - (g.rocks.ring(wi).c as Vector2)).normalized()
	var way := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
	var p: Vector2 = o.site
	for i in range(STONES):
		if i > 0:
			p = g.jobs.near_site(wi, p, way.angle() + r.randf_range(-0.6, 0.6), STONE_GAP)
		o.spots.append({"p": p.round(), "t": 0.0, "st": "wait"})

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	if not o.get("spawned", false):
		setup(o)
	o.ran = float(o.ran) + dt
	if str(o.st) == "rise":
		o.up = float(o.get("up", 0.0)) + dt
		if float(o.up) >= RISE_T:
			g.economy.complete(o)
	elif str(o.way) == "song":
		_song(o, pos, dt)
	else:
		_night(o, pos, dt)

func _rise(o: Dictionary, line: String):
	o.st = "rise"
	o.up = 0.0
	o.done = 1.0
	_say(line, COL)
	_sound("giant_far", g.S.player)

func _song(o: Dictionary, pos: Vector2, dt: float):
	var sp := next(o)
	if str(o.st) == "wait":
		if pos.distance_to(o.site) > NEAR:
			return
		o.st = "run"
		_say("Go up to the stone and lie still. She says it is holding a note", COL)
	if sp.is_empty():
		return
	var here := pos.distance_to(sp.p) < LISTEN_R
	var still := here and _slow(SLOW)
	o.hears = still
	var was := float(sp.t)
	sp.t = clampf(was + (dt if still else -dt * 0.6), 0.0, LISTEN_T)
	if still and int(was / 1.5) != int(float(sp.t) / 1.5):
		_sound("or_bell", sp.p, [1.0, 1.12, 1.33, 1.5, 1.33][int(float(sp.t) / 1.5) % 5] * (1.0 - 0.06 * int(o.got)), -6.0)
	if float(sp.t) < LISTEN_T:
		return
	sp.st = "done"
	o.got = int(o.got) + 1
	o.done = float(o.got) / STONES
	_sound("or_ring", sp.p, 0.8 + 0.08 * int(o.got))
	if int(o.got) >= STONES:
		o.at = sp.p
		_rise(o, "The stone has stopped. Something is coming up to see who is there")
	else:
		_say(["It goes on from here. That way", "Louder. She has noticed", "She has changed the words. I think we are in it now", "One more. She is waiting for us"][int(o.got) - 1], COL)

## Where on her ring you are, as she sees it.
func _bearing(o: Dictionary, pos: Vector2) -> float:
	return (pos - (o.site as Vector2)).angle()

func in_gap(o: Dictionary, pos: Vector2) -> bool:
	return not (o.ring as Dictionary).is_empty() and absf(angle_difference(_bearing(o, pos), float(o.ring.gap))) < GAP

func _night(o: Dictionary, pos: Vector2, dt: float):
	var d := pos.distance_to(o.site)
	if str(o.st) == "wait":
		if d > OUT_R:
			return
		o.st = "run"
		_say("She has seen you. Look for the gap in the ring, and be there when it comes by", COL)
	var ring: Dictionary = o.ring
	if ring.is_empty():
		if d < IN_R or d > OUT_R:
			return                        # she waits until there is somebody to sing to
		var r := RandomNumberGenerator.new()
		r.seed = hash([int(o.id), int(o.n), int(float(o.ran) * 10.0)])
		var turn := r.randf_range(0.45, 1.0) * (1.0 if r.randf() < 0.5 else -1.0)
		o.ring = {"t": 0.0, "r": 0.0, "gap": wrapf(_bearing(o, pos) + turn, -PI, PI)}
		return
	ring.t = float(ring.t) + dt
	if float(ring.t) < BREATH:
		return
	if float(ring.r) <= 0.0:
		_sound("or_bell", o.site, [0.75, 0.84, 1.0][int(o.n) % RINGS])
	var was := float(ring.r)
	ring.r = was + RING_V * dt
	if float(ring.r) < d and float(ring.r) < OUT_R * 1.3:
		return
	var kept := was <= d and in_gap(o, pos) and d <= OUT_R
	o.ring = {}
	if kept:
		o.n = int(o.n) + 1
		_sound("or_ring", pos, 0.8 + 0.1 * (int(o.n) % RINGS), -6.0)
		if int(o.n) >= VERSES * RINGS:
			_rise(o, "The song is finished, and nobody was singing it alone")
		elif int(o.n) % RINGS == 0:
			_say("That was a verse. %s" % ["She has never got further than this", "She is singing to you now", "Three. Solenne is crying, a little. She says it is allowed", "One more verse"][int(o.n) / RINGS - 1], COL)
	else:
		if int(o.n) % RINGS > 0 or d <= OUT_R:
			_say("You were not in the gap. She begins the verse again", GOLD)
		o.n = int(o.n) - int(o.n) % RINGS
	o.done = float(o.n) / (VERSES * RINGS)

# --------------------------------------------------------- where, what, how

func target(o: Dictionary) -> Dictionary:
	var sp := next(o)
	return {"planet": int(o.planet), "p": sp.p if not sp.is_empty() else o.get("at", o.site), "label": "THE SONG" if str(o.way) == "song" else "THE BRIDE"}

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var on: bool = here or str(o.st) != "wait"
	if str(o.way) == "song":
		return [[go, on], ["Lie still beside each stone that sings  %d/%d" % [int(o.got), STONES], int(o.got) >= STONES], ["See who comes", false]]
	var v := int(o.get("n", 0)) / RINGS
	return [[go, on], ["Stay near the Bride", str(o.st) != "wait"], ["Be in the gap as each ring passes: verse %d of %d" % [mini(v + 1, VERSES), VERSES], v >= VERSES]]

# ------------------------------------------------------------------ drawing

func draw_voxel(v, o: Dictionary):
	var d = g.drawer
	var now := float(g.time)
	if str(o.way) == "song":
		for sp in o.get("spots", []):
			if d.visible(sp.p, 120.0) and not d.behind(sp.p):
				var on: bool = str(sp.st) == "wait" and is_same(sp, next(o))
				v.put("vx_th_rock0", sp.p, fmod(absf(sp.p.x) * 0.013, TAU), 1.0, Color(0, 0, 0, 1), 0.0, sp.p.y)
				if on or str(sp.st) == "done":
					v.add_light(sp.p, 30.0, 150.0, COL, (0.9 + 0.5 * sin(now * 2.2)) if on else 0.4)
		if str(o.st) != "rise":
			return
	var c: Vector2 = o.get("at", o.site)
	if not d.visible(c, 420.0) or not o.get("spawned", false):
		return
	var rise := clampf(float(o.get("up", 0.0)) / (RISE_T * 0.6), 0.0, 1.0) if str(o.way) == "song" else 1.0
	var a := now * 0.16
	var at := c + Vector2.from_angle(a) * 46.0 + (Vector2(0, 90) if str(o.way) == "song" else Vector2.ZERO)
	FishBody.put(v, "bride", at, a + PI * 0.5, {"beat": now * 3.0, "bend": 0.3, "scale": BODY, "lift": lerpf(-150.0, -8.0, rise), "order": at.y})
	v.add_light(at, 40.0, 260.0, COL, 1.1 * rise)

func draw(d, o: Dictionary, _col: Color, k: float):
	var me: Vector2 = g.S.player
	if str(o.way) == "song":
		var sp := next(o)
		if sp.is_empty():
			return
		var p: Vector2 = sp.p
		var far := me.distance_to(p)
		if str(o.st) == "run" and far > LISTEN_R * 1.6:      # which way it comes from
			var a := (p - me).angle()
			for i in range(3):
				d.ci.draw_arc(me, (70.0 + 16.0 * i) * maxf(1.0, k), a - 0.22, a + 0.22, 12, Color(COL, 0.6 * (0.35 + 0.65 * absf(sin(float(g.time) * 2.0 - i * 0.7)))), 2.0 * k)
		if not d.visible(p, 500.0):
			return
		var u := fmod(float(g.time) / 3.0, 1.0)
		d.ci.draw_arc(p, 40.0 + 420.0 * u, 0, TAU, 72, Color(COL, 0.45 * (1.0 - u)), 1.6 * k)
		d.ci.draw_arc(p, LISTEN_R, 0, TAU, 56, Color(COL, 0.4), 1.5 * k)
		if float(sp.t) > 0.0:
			d.ci.draw_arc(p, LISTEN_R - 8.0, -PI / 2, -PI / 2 + TAU * float(sp.t) / LISTEN_T, 56, COL, 4.0 * k)
		d.label(p + Vector2(0, -LISTEN_R - 10.0 * k), "LISTENING" if o.get("hears", false) else ("LIE STILL" if far < LISTEN_R else "A STONE THAT SINGS"), COL, 11)
		return
	var c: Vector2 = o.site
	if not d.visible(c, OUT_R * 1.3):
		return
	var ring: Dictionary = o.get("ring", {})
	var off := me.distance_to(c)
	var words := "VERSE %d OF %d" % [mini(int(o.get("n", 0)) / RINGS + 1, VERSES), VERSES]
	if str(o.st) == "rise":
		words = "SHE HAS FINISHED"
	elif off < IN_R:
		words = "GIVE HER ROOM"
	elif off > OUT_R:
		words = "COME CLOSER"
	elif in_gap(o, me):
		words += "  ·  THERE"
	d.label(c + Vector2(0, -130.0 - 10.0 * k), words, COL if off > IN_R and off < OUT_R else GOLD, 11)
	for i in range(RINGS):
		var lit: bool = int(o.get("n", 0)) % RINGS > i
		d.ci.draw_circle(c + Vector2((i - 1) * 14.0, -118.0), 3.5, Color(COL, 0.95 if lit else 0.25))
	if ring.is_empty():
		return
	var gap := float(ring.gap)
	var glow := clampf(float(ring.t) / 0.4, 0.0, 1.0)
	var at := clampf(off, IN_R, OUT_R)
	for s in [-1.0, 1.0]:                 # the way through
		var way := Vector2.from_angle(gap + GAP * s)
		d.ci.draw_line(c + way * 110.0, c + way * OUT_R, Color(COL, 0.45 * glow), 2.0 * k)
	d.ci.draw_arc(c, at, gap - GAP, gap + GAP, 24, Color(GOLD, 0.75 * glow), 2.5 * k)      # stand here
	if float(ring.r) > 0.0:
		d.ci.draw_arc(c, float(ring.r), gap + GAP, gap + TAU - GAP, 96, Color(COL, 0.85), 4.0 * k)
