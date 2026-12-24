extends "res://src/careers/kith_jobs.gd"
## The missions round the Fermata (galaxy/home_ship.gd) that no other job kind
## covers: two steps of The Open Song (tools/content_kin.py). Reached as
## g.kjobs; jobs.gd hands every call for these kinds over (mine()), as for
## oruun_jobs.gd. Only stories post them.
##
##   attune  something in her hull is out of tune, and nothing marks where. Fly
##           round her slowly: Glimmer hums quicker the closer you are. Hold
##           still over each place until it settles.
##   vigil   the choir finishes the song beside her while pirates come for
##           them. It grows while no raider is close, and faster while you sing
##           over them with the Chorus projector.
##
## Job fields: spots [{p, t, st, ...}], got, need, as in oruun_jobs.gd; vigil:
## song (0 to 1), wave, spots[].ship.

var hum_t := 0.0                      # s to the next hum, and the last one's age
var hummed := 9.0
var near_k := 0.0                     # how close the nearest sour place is, 0..1

const KINDS := ["attune", "vigil"]
const MINUTES := {"attune": 5.0, "vigil": 6.0}
const SKIFF := "vx_oruun_skiff"
const LILAC := Color("#c79bff")
const SOUR := Color("#8f6bff")

const PLACES := 4                     # sour places round her hull
const HEAR_R := 900.0
const HEAR_V := 330.0                 # faster than this you hear only yourself
const FIND_R := 125.0
const HOLD_T := 4.5
const CLEAR := 95.0                   # how far off her plating a place floats

const CHOIR := 3
const CHOIR_NEED := 2
const CHOIR_TOUGH := 2.5
const SONG_T := 95.0
const SONG_R := 420.0                 # raiders this close to the choir stop it
const SUNG := 2.5                     # how much faster it grows under your song
const WAVES := [0.02, 0.32, 0.62, 0.84]
const START_R := 1300.0

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

func clear():
	hum_t = 0.0
	hummed = 9.0
	near_k = 0.0

# ------------------------------------------------------------------ posting

func make(o: Dictionary, reward: Dictionary):
	o.got = 0
	o.n = PLACES if str(o.kind) == "attune" else CHOIR
	o.need = PLACES if str(o.kind) == "attune" else CHOIR_NEED
	o.wave = 0
	o.song = 0.0
	reward.credits = g.pay.job_pay(clampi(int(o.tier), 0, 4), float(MINUTES[o.kind]) * g.jobs.travel_mult(int(o.planet)))

## Where it happens, once the story has said which planet.
func size(o: Dictionary):
	o.site = g.fermata.pos() if str(o.kind) == "attune" else off_hull(PI * 0.5, 260.0)

## The first place past her plating in this direction, `more` further out.
func off_hull(a: float, more := CLEAR) -> Vector2:
	var c: Vector2 = g.fermata.pos()
	var solid: Array = g.fermata.bodies(g.fermata.wi())
	var d := 0.0
	var way := Vector2.from_angle(a)
	for i in range(80):
		var p := c + way * i * 25.0
		if solid.any(func(b): return p.distance_to(b[0]) < float(b[1])):
			d = i * 25.0
	return (c + way * (d + more)).round()

# ------------------------------------------------------------------- set-up

func setup(o: Dictionary):
	var r := _rng(o)
	size(o)
	o.spots = []
	if str(o.kind) == "attune":
		var a := r.randf() * TAU
		for i in range(PLACES):
			o.spots.append({"p": off_hull(a + TAU * i / PLACES + r.randf_range(-0.35, 0.35)), "t": 0.0, "st": "wait"})
	else:
		for i in range(CHOIR):
			var p: Vector2 = (o.site as Vector2) + Vector2.from_angle(PI * 0.5 + TAU * i / CHOIR) * 70.0
			var s := _ship(o, "concord", "frigate", p, "")
			s.merge({"model": SKIFF, "scripted": true, "convoy": true, "a": (o.site - p).angle(), "tough": CHOIR_TOUGH}, true)
			s.hp = g.combat.hp_cap(s)
			o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id)})
	o.spawned = true
	if not g.smoke:
		g.notify("Fly round her slowly. Glimmer hums quicker as you get close to a sour place" if str(o.kind) == "attune" else "The choir is ready. Keep the pirates off them, and sing over them: press %s" % g.controls.label("ability_4"), LILAC)

# --------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	if not o.get("spawned", false):
		setup(o)
		return
	if str(o.kind) == "attune":
		_attune(o, pos, dt)
	else:
		_vigil(o, wi, pos, dt)

func too_fast() -> bool:
	return (g.S.velocity as Vector2).length() > HEAR_V

func _attune(o: Dictionary, pos: Vector2, dt: float):
	var sp := next(o)
	if sp.is_empty():
		return
	var d := pos.distance_to(sp.p)
	near_k = 0.0 if too_fast() else clampf(1.0 - (d - FIND_R) / (HEAR_R - FIND_R), 0.0, 1.0)
	hummed += dt
	hum_t -= dt
	if hum_t <= 0.0 and near_k > 0.0:
		hum_t = lerpf(2.4, 0.4, near_k)
		hummed = 0.0
		_sound("or_hum", Vector2.ZERO, lerpf(0.62, 0.95, near_k), lerpf(-14.0, -3.0, near_k))
	for x in o.spots:                 # what you moved away from slips back
		if not is_same(x, sp) and str(x.st) == "wait":
			x.t = maxf(0.0, float(x.t) - dt)
	if d > FIND_R or not _slow(SLOW):
		sp.t = maxf(0.0, float(sp.t) - dt * 0.5)
		return
	var was := float(sp.t)
	sp.t = was + dt
	_beam(pos, sp.p, GOLD, dt)
	if int(was / 1.1) != int(float(sp.t) / 1.1):
		_sound("or_bell", sp.p, 0.7 + 0.5 * float(sp.t) / HOLD_T, -6.0)
	if float(sp.t) < HOLD_T:
		return
	sp.st = "done"
	o.got = int(o.got) + 1
	_sound("or_ring", sp.p, 0.85 + 0.07 * int(o.got))
	_say("That one rings true. %d of %d" % [int(o.got), PLACES], GOLD)
	if int(o.got) >= PLACES:
		_done(o)

func raiders(o: Dictionary) -> Array:
	return ships(o).filter(func(s): return str(s.fac) == "rust" and not s.get("disabled", false))

func _vigil(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var live: Array = []
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		var s: Dictionary = g.combat.find(g.S.worlds[wi], int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "gone"
			_say("One of the voices has stopped", HARD)
			continue
		sp.p = s.p
		live.append(s)
	o.got = live.size()
	if live.size() < CHOIR_NEED:
		g.jobs.fail(o, "too few of the choir are left to finish the song")
		return
	if float(o.song) <= 0.0 and pos.distance_to(o.site) > START_R:
		return                        # they wait for you
	if int(o.wave) < WAVES.size() and float(o.song) >= float(WAVES[int(o.wave)]):
		o.wave = int(o.wave) + 1
		_raid(o, o.site, 1 + int(o.tier), "Pirates want the singers (wave %d of %d)" % [int(o.wave), WAVES.size()], live)
	o.jam = raiders(o).any(func(s): return (s.p as Vector2).distance_to(o.site) < SONG_R)
	o.sung = g.abilities.chorus_t > 0.0 and live.any(func(s): return g.abilities.sung.has(int(s.id)))
	if o.jam and not o.sung:
		return
	var was := float(o.song)
	o.song = minf(1.0, was + dt / SONG_T * (SUNG if o.sung else 1.0))
	if int(was * 12.0) != int(float(o.song) * 12.0):
		_sound("or_bell", o.site, 0.7 + 0.6 * float(o.song), -5.0)
	if float(o.song) >= 1.0 and raiders(o).is_empty():
		_sound("or_ring", o.site)
		_say("They have it all but the last line, and the last line is yours", GOLD)
		_done(o)

## Stories keep their own count (story.settle).
func _done(o: Dictionary):
	g.economy.complete(o)

# --------------------------------------------------------- where, what, how

func target(o: Dictionary) -> Dictionary:
	return {"planet": int(o.planet), "p": o.site, "label": "THE FERMATA: %d OF %d" % [int(o.got), PLACES] if str(o.kind) == "attune" else "THE CHOIR"}

func progress(o: Dictionary) -> float:
	return clampf(float(o.got) / PLACES if str(o.kind) == "attune" else float(o.get("song", 0.0)), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var on: bool = here or progress(o) > 0.0
	if str(o.kind) == "attune":
		return [[go, on], ["Fly slowly round the Fermata and follow Glimmer's hum", int(o.got) > 0], ["Hold still over each sour place  %d/%d" % [int(o.got), PLACES], false]]
	return [[go, on], ["Keep at least %d of the %d skiffs singing" % [CHOIR_NEED, CHOIR], false], ["The song  %d%%" % roundi(progress(o) * 100.0), progress(o) >= 1.0]]

# ------------------------------------------------------------------ drawing

func draw_voxel(v, wi: int):
	var d = g.drawer
	for o in g.S.contracts.active:
		if not mine(o) or int(o.planet) != wi or not o.get("spawned", false):
			continue
		var t := float(g.time)
		if str(o.kind) == "vigil":
			for sp in o.spots:
				if str(sp.st) == "wait" and d.visible(sp.p, 120.0):
					v.add_light(sp.p, 20.0, 130.0, GOLD if o.get("sung", false) else LILAC, 0.8 + 0.3 * sin(t * 2.0 + (sp.p as Vector2).x))
			continue
		for sp in o.spots:
			if str(sp.st) == "done" and d.visible(sp.p, 120.0):
				v.add_light(sp.p, 30.0, 170.0, GOLD, 0.8 + 0.15 * sin(t * 1.3 + (sp.p as Vector2).x))
		# Glimmer, out in front of you, leaning to what it hears
		var sp := next(o)
		if sp.is_empty() or (g.S.player as Vector2).distance_to(g.fermata.pos()) > 2600.0:
			continue
		var me: Vector2 = g.S.player
		var to: Vector2 = ((sp.p as Vector2) - me).limit_length(1.0)
		var idle := Vector2.from_angle(t * 0.7)
		var q := me + (idle.lerp(to, near_k)).limit_length(1.0) * (44.0 + 8.0 * near_k) + Vector2(0, sin(t * 2.3) * 4.0)
		v.put("vx_bot_glimmer", q, 0.0, 1.0, Color(0, 0, 0, 1), 14.0, q.y + 40.0)
		v.add_light(q, 20.0, 70.0 + 50.0 * near_k, LILAC.lerp(GOLD, near_k), 0.7 + 0.8 * maxf(0.0, 1.0 - hummed * 2.0))

func draw(d, o: Dictionary, col: Color, k: float):
	var me: Vector2 = g.S.player
	if str(o.kind) == "vigil":
		var c: Vector2 = o.site
		if not d.visible(c, 600.0):
			return
		var u := float(o.song)
		var tx := "RAIDERS TOO CLOSE TO SING" if o.get("jam", false) and not o.get("sung", false) else ("COME CLOSER AND THEY BEGIN" if u <= 0.0 else "THE SONG  %d%%" % int(100.0 * u))
		for i in range(3):
			var f := fposmod(g.time * 0.25 + i / 3.0, 1.0)
			d.ci.draw_arc(c, SONG_R * f, 0, TAU, 64, Color(GOLD if o.get("sung", false) else LILAC, 0.25 * (1.0 - f)), 2.0 * k)
		d.ci.draw_arc(c, SONG_R, 0, TAU, 72, Color(col, 0.35), 1.5 * k)
		if u > 0.0:
			d.ci.draw_arc(c, SONG_R, -PI / 2, -PI / 2 + TAU * u, 72, GOLD, 3.5 * k)
		d.label(c + Vector2(0, -SONG_R - 10.0 * k), tx, HARD if tx.begins_with("RAIDERS") else GOLD, 11)
		if u > 0.0 and not o.get("sung", false) and me.distance_to(c) < g.abilities.CHORUS_R and g.abilities.given() != "" and g.abilities.blocked("chorus") == "":
			d.label(me + Vector2(0, -72.0 * k), "SING WITH THEM  [%s]" % g.controls.label("ability_4"), GOLD, 11)
		return
	for sp in o.get("spots", []):
		if str(sp.st) == "done" and d.visible(sp.p, 200.0):
			d.ci.draw_arc(sp.p, 26.0, 0, TAU, 32, Color(GOLD, 0.4 + 0.2 * sin(g.time * 1.3)), 1.5 * k)
	var sp := next(o)
	if sp.is_empty() or me.distance_to(g.fermata.pos()) > 2600.0:
		return
	var u := hummed / 1.1
	if near_k > 0.0 and u < 1.0:
		d.ci.draw_arc(me, (60.0 + 90.0 * near_k) * (0.4 + 0.6 * u), 0, TAU, 48, Color(LILAC.lerp(GOLD, near_k), (0.25 + 0.6 * near_k) * (1.0 - u)), (1.5 + 3.0 * near_k) * k)
	var words := "SLOW DOWN TO LISTEN" if too_fast() else ("SHE SOUNDS RIGHT HERE" if near_k <= 0.0 else ("A SOUR NOTE, FAR OFF" if near_k < 0.4 else ("LOUDER" if near_k < 0.8 else "VERY CLOSE")))
	if me.distance_to(sp.p) < FIND_R:
		var f := float(sp.t) / HOLD_T
		d.ci.draw_arc(sp.p, 40.0 + 6.0 * sin(g.time * 9.0) * (1.0 - f), 0, TAU, 40, Color(SOUR.lerp(GOLD, f), 0.8), 2.5 * k)
		d.ci.draw_arc(sp.p, 54.0, -PI / 2, -PI / 2 + TAU * clampf(f, 0.0, 1.0), 40, GOLD, 3.5 * k)
		words = "HOLD STILL  %d%%" % int(100.0 * f) if _slow(SLOW) else "HERE. HOLD STILL"
	d.label(me + Vector2(0, -72.0 * k), words, GOLD if near_k > 0.8 else LILAC, 11)
