extends "res://src/careers/kith_jobs.gd"
## The two joint projects that make you a Partner (factions/kith.gd PROJECT):
## three missions with the Oruun and Corvane Systems, three with the Thessil and
## Tidewright Yards. Each is flown once, in order. Reached as g.jjobs; jobs.gd
## hands every call for these kinds over (mine()), as for oruun_jobs.gd.
##
##   cradle  drive pirates off a wrecked Corvane command ship, hold beside it
##           while the drone core is cut out, and take it to an Oruun skiff.
##   pitch   fly round a Tuner's skiff in formation with Corvane drones: keep to
##           your place by the lit one until it finds its note.
##   verse   the prototype projector is on your ship (loan()): bring two Corvane
##           ships and two skiffs through. They jump only once you have sung
##           over them.
##   iron    one of three contacts is the old Tidewright tug. Find it, then keep
##           scavengers off while a grower plants the graft.
##   feed    the tug follows you: lead it through patches of warm light.
##   proof   pirates come for the tug, which closes its own hull. Done when they
##           are gone and it is whole again.
##
## Job fields: spots [{p, t, st, ...}], got, need, wave, as in oruun_jobs.gd; ship:
## the tug's id; pitch: turn (how far round the drones have flown); verse: dest,
## sang; iron: found.

const KINDS := ["cradle", "pitch", "verse", "iron", "feed", "proof"]
const NAMES := {"cradle": "The heart", "pitch": "The tuning", "verse": "The first song", "iron": "Old iron", "feed": "Feeding it", "proof": "Sea trial"}
const MINUTES := {"cradle": 6.0, "pitch": 6.0, "verse": 6.5, "iron": 6.5, "feed": 6.5, "proof": 6.0}
const SKIFF := "vx_oruun_skiff"
const BOAT := "vx_thessil_boat"
const BRASS := Color("#e0b45a")
const TEAL := Color("#59d6bf")
const WARM := Color("#ffc470")
const NEAR := 1300.0                  # the work starts, or goes on, when you are this close

const GUARDS := 3                     # pirates at the wreck, and tier more
const CUT_R := 130.0
const CUT_T := 12.0
const HAND_R := 110.0
const HAND_T := 2.0
const CORE_D := 1500.0

const DRONES := 4
const RING_R := 230.0                 # the drones' ring round the Tuner
const OUT := 62.0                     # your place is this far outside the lit one
const PLACE_R := 58.0
const TURN_V := 0.22                  # rad/s
const NOTE_T := 8.0

const LANE := 5000.0
const SONG_WAVES := 3
const START_R := 1200.0
const SONG_NEED := 3
const FLEET := [["vx_ship_castellan", 0.9], [SKIFF, 1.0], ["vx_ship_halyard", 0.9], [SKIFF, 1.0]]

const FIND_R := 300.0
const PLANT_R := 260.0
const PLANT_T := 20.0
const WRECKS := ["vx_wreck_large", "vx_wreck_medium"]

const PATCHES := 4
const PATCH_R := 170.0
const PATCH_GAP := 900.0
const FEED_T := 6.0
const LEAD_R := 460.0                 # it follows you from this close
const LEAD_D := 150.0

const TRIAL_WAVES := 3
const HEAL := 0.012                   # share of its hull a second the graft closes
const START_HULL := 0.45
const WHOLE := 0.9
const TUG_TOUGH := {"feed": 6.0, "iron": 6.0, "proof": 6.0}

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

## Whether a Chorus projector is lent to your ship now (abilities.given): the
## prototype, or the one the Fermata's choir hands you (kin_jobs.gd).
func loan() -> bool:
	return g.S.contracts.active.any(func(o): return str(o.kind) in ["verse", "vigil"] and int(o.planet) == int(g.S.current))

# ------------------------------------------------------------------ posting

func make(o: Dictionary, reward: Dictionary):
	var tier := clampi(int(o.tier), 0, 4)
	o.site = g.jobs.rim_pos(int(o.planet))
	o.foe = "pirates"
	o.got = 0
	o.wave = 0
	o.n = 1
	reward.credits = g.pay.job_pay(tier, float(MINUTES[o.kind]) * g.jobs.travel_mult(int(o.planet)))
	var at: String = g.jobs.place_name(int(o.planet))
	match str(o.kind):
		"cradle":
			o.text = "Drive pirates off a wrecked Corvane command ship off %s and bring out its drone core" % at
		"pitch":
			o.n = DRONES
			o.text = "Fly in formation with %d Corvane drones off %s while an Oruun Tuner finds their note" % [DRONES, at]
		"verse":
			o.n = FLEET.size()
			o.text = "Take the first projector to %s and sing Corvane and Oruun ships through a pirate attack" % at
		"iron":
			o.text = "Find a retired Tidewright tug adrift off %s, and guard it while the graft is planted" % at
		"feed":
			o.n = PATCHES
			o.text = "Lead the tug through %d patches of warm light off %s" % [PATCHES, at]
		"proof":
			o.text = "Keep the tug alive off %s while its hull closes by itself" % at
	o.need = SONG_NEED if str(o.kind) == "verse" else o.n

# ------------------------------------------------------------------- set-up

func _friend(o: Dictionary, model: String, p: Vector2, a: float, sc := 1.0) -> Dictionary:
	var s := _ship(o, "concord", "frigate", p, "")
	s.merge({"model": model, "sc": sc, "scripted": true, "a": a}, true)
	return s

func _launch_tug(o: Dictionary, model: String, p: Vector2, a: float):
	var s := _friend(o, model, p, a)
	s.tough = float(TUG_TOUGH[o.kind])
	s.hp = g.combat.hp_cap(s) * (START_HULL if str(o.kind) == "proof" else 1.0)
	s.sh = 0.0
	s.convoy = true
	s.cripple = true                  # beaten, it goes dark: nobody dies aboard
	s.kept = true
	o.ship = int(s.id)

func tug(o: Dictionary) -> Dictionary:
	return g.combat.find(g.S.worlds[int(o.planet)], int(o.get("ship", -1)))

func setup(o: Dictionary):
	var wi := int(o.planet)
	var r := _rng(o)
	var site: Vector2 = o.site
	var out: Vector2 = (site - (g.rocks.ring(wi).c as Vector2)).normalized()
	o.spots = []
	match str(o.kind):
		"cradle":
			o.spots.append({"p": site, "t": 0.0, "st": "wait", "a": r.randf() * TAU})
			var q: Vector2 = g.jobs.near_site(wi, site, r.randf() * TAU, CORE_D)
			o.spots.append({"p": q.round(), "t": 0.0, "st": "later", "a": r.randf() * TAU})
			_raid(o, site, GUARDS + int(o.tier), "Pirates are stripping the wreck")
			for s in ships(o):        # at work on it, not on the way to it
				s.p = site + (s.p - site).normalized() * 170.0
				s.aggro = false
		"pitch":
			o.turn = r.randf() * TAU
			for i in range(DRONES):
				o.spots.append({"p": site, "t": 0.0, "st": "wait"})
			_place(o)
		"verse":
			var lane := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			var mid: Vector2 = g.rocks.ring(wi).c
			o.dest = mid + (site + lane * LANE - mid).limit_length(site.distance_to(mid))
			o.sang = false
			for i in range(FLEET.size()):
				var p := site + lane * (i * -95.0) + out * (85.0 * (i % 2))
				var s := _friend(o, FLEET[i][0], p, lane.angle(), FLEET[i][1])
				s.convoy = true
				o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id)})
		"iron":
			o.found = false
			var real := r.randi_range(0, 2)
			var a := r.randf() * TAU
			for i in range(3):
				var p: Vector2 = g.jobs.near_site(wi, site, a + TAU * i / 3.0, 900.0)
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "a": r.randf() * TAU, "real": i == real, "k": i % WRECKS.size()})
		"feed":
			var way := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			var p := site
			for i in range(PATCHES):
				p = g.jobs.near_site(wi, p, way.angle() + r.randf_range(-0.7, 0.7), PATCH_GAP)
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait"})
			_launch_tug(o, "vx_jt_tug0", site, way.angle())
		"proof":
			o.next = 4.0
			o.spots.append({"p": site, "t": 0.0, "st": "wait"})
			_launch_tug(o, "vx_jt_tug1", site, out.orthogonal().angle())
	o.spawned = true
	if not g.smoke:
		g.notify({"cradle": "The wreck is ahead, and it has company. Clear them off before you cut",
			"pitch": "Fall in outside the lit drone and turn with it. The Tuner is listening",
			"verse": "The prototype is on your ship: press %s to sing. They will not jump until they have heard it" % g.controls.label("ability_4"),
			"iron": "Three contacts, and nobody remembers which is the tug. Look at each",
			"feed": "The tug follows you when you are close. Lead it into the light and it stops there by itself",
			"proof": "The tug is on its own out there. Don't mend it, just keep it alive"}[str(o.kind)], _col(o))

func _col(o: Dictionary) -> Color:
	return BRASS if str(o.kith) == "oruun" else TEAL

# --------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	if not o.get("spawned", false):
		setup(o)
		return
	match str(o.kind):
		"cradle":
			_cradle(o, wi, pos, dt)
		"pitch":
			_pitch(o, pos, dt)
		"verse":
			_verse(o, wi, pos, dt)
		"iron":
			_iron(o, wi, pos, dt)
		"feed":
			_feed(o, wi, pos, dt)
		"proof":
			_proof(o, pos, dt)

func raiders(o: Dictionary) -> Array:
	return ships(o).filter(func(s): return str(s.fac) == "rust" and not s.get("disabled", false))

func _cradle(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var sp: Dictionary = o.spots[0]
	if str(sp.st) == "wait":
		var left := raiders(o)
		if pos.distance_to(sp.p) < 700.0:
			for s in left:
				s.aggro = true
		o.jam = not left.is_empty() and _raider_near(wi, sp.p)
		if pos.distance_to(sp.p) > CUT_R or not _slow(SLOW) or o.jam:
			return
		sp.t = float(sp.t) + dt
		_beam(pos, sp.p, BRASS, dt)
		if int(o.wave) == 0 and float(sp.t) > CUT_T * 0.5:
			o.wave = 1
			_raid(o, sp.p, 1 + int(o.tier), "Their friends are coming back for it")
		if float(sp.t) >= CUT_T:
			sp.st = "done"
			o.spots[1].st = "wait"
			_sound("or_hum", sp.p, 0.7)
			_say("The core is out, and still warm. An Oruun skiff is waiting for it", BRASS)
		return
	sp = o.spots[1]
	if pos.distance_to(sp.p) > HAND_R or not _slow(SLOW):
		return
	sp.t = float(sp.t) + dt
	_beam(pos, sp.p, GOLD, dt)
	if float(sp.t) >= HAND_T:
		sp.st = "done"
		o.got = 1
		_sound("or_ring", sp.p)
		_say("They have it. Somebody aboard is already humming at it", GOLD)
		_done(o)

## The drones' places on their ring.
func _place(o: Dictionary):
	for i in range(o.spots.size()):
		o.spots[i].p = (o.site as Vector2) + Vector2.from_angle(float(o.turn) + TAU * i / DRONES) * RING_R

## The drone being tuned, {} when all of them sing.
func lit(o: Dictionary) -> Dictionary:
	for sp in o.get("spots", []):
		if str(sp.st) == "wait":
			return sp
	return {}

## Your place: just outside the lit drone.
func place(o: Dictionary) -> Vector2:
	var sp := lit(o)
	return o.site if sp.is_empty() else (sp.p as Vector2) + ((sp.p as Vector2) - (o.site as Vector2)).normalized() * OUT

func _pitch(o: Dictionary, pos: Vector2, dt: float):
	if pos.distance_to(o.site) > NEAR:
		return
	o.turn = fmod(float(o.turn) + TURN_V * dt, TAU)
	_place(o)
	var sp := lit(o)
	sp.on = pos.distance_to(place(o)) < PLACE_R and not g.combat.flag_down()
	if not sp.on:
		sp.t = maxf(0.0, float(sp.t) - dt * 0.4)
		return
	var was := float(sp.t)
	sp.t = was + dt
	if int(was / 1.6) != int(float(sp.t) / 1.6):
		_sound("or_bell", sp.p, 0.7 + 0.6 * float(sp.t) / NOTE_T, -5.0)
	if float(sp.t) < NOTE_T:
		return
	sp.st = "done"
	sp.on = false
	o.got = int(o.got) + 1
	_sound("or_ring", sp.p, 0.9 + 0.08 * int(o.got))
	_say("That one sings. %d of %d" % [int(o.got), DRONES], GOLD)
	if int(o.got) == 2:
		o.wave = 1
		_raid(o, o.site, 1 + int(o.tier), "Pirates have heard the drones. Finish the tuning, or finish them")
	if int(o.got) >= DRONES:
		_done(o)

func _verse(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var live: Array = []
	var c := Vector2.ZERO
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "gone"
			_say("One of the ships is lost", HARD)
			continue
		sp.p = s.p
		live.append(s)
		c += s.p
	if live.size() + int(o.got) < int(o.need):
		g.jobs.fail(o, "too few of the ships got away")
		return
	if live.is_empty():
		_done(o)
		return
	c /= live.size()
	o.mid = c
	if not bool(o.sang) and g.abilities.chorus_t > 0.0 and live.any(func(s): return g.abilities.sung.has(int(s.id))):
		o.sang = true
		_say("They heard it. The whole line is humming with you", GOLD)
	var along := 1.0 - c.distance_to(o.dest) / LANE
	if int(o.wave) < SONG_WAVES and along >= float(int(o.wave) + 1) / (SONG_WAVES + 1.0):
		o.wave = int(o.wave) + 1
		_raid(o, c + ((o.dest as Vector2) - c).normalized() * 250.0, 2 + int(o.tier), "Pirates on the line (wave %d of %d). Stay close and sing" % [int(o.wave), SONG_WAVES], live)
	var calm := not _raider_near(wi, c, 1500.0)
	for i in range(live.size()):
		var s: Dictionary = live[i]
		var to := (o.dest as Vector2) + Vector2.from_angle(TAU * i / 4.0) * 70.0
		if pos.distance_to(c) < START_R:
			g.combat.fly(s, to, dt, 1.4 if calm else 0.7)
		if bool(o.sang) and (s.p as Vector2).distance_to(o.dest) < 110.0:
			w.warships.erase(s)
			o.got = int(o.got) + 1
			for sp in o.spots:
				if int(sp.ship) == int(s.id):
					sp.st = "done"

func _raider_near(wi: int, p: Vector2, r := JAM_R) -> bool:
	return g.S.worlds[wi].get("warships", []).any(func(x): return g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(p) < r)

func _iron(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if not bool(o.found):
		for sp in o.spots:
			if str(sp.st) != "wait" or pos.distance_to(sp.p) > FIND_R:
				continue
			if not bool(sp.real):
				sp.st = "done"
				_sound("rock_creak", sp.p, 0.8, -8.0)
				_say("Just a wreck. Not her", Color(TEAL, 0.8))
				continue
			o.found = true
			_launch_tug(o, "vx_jt_tug_cold", sp.p, float(sp.a))
			_sound("or_hum", sp.p, 0.6)
			_say("That's her: rusted through, and holding. A grower's boat is coming alongside", TEAL)
		return
	var s := tug(o)
	if _tug_lost(o, s):
		return
	var at: Dictionary = o.spots.filter(func(x): return bool(x.real))[0]
	var u := float(at.t) / PLANT_T
	if int(o.wave) < 2 and u >= [0.12, 0.6][int(o.wave)]:
		o.wave = int(o.wave) + 1
		_raid(o, s.p, 1 + int(o.tier), "Scavengers say she's theirs (wave %d of 2)" % int(o.wave), [s])
	o.jam = _raider_near(wi, s.p)
	if o.jam or pos.distance_to(s.p) > PLANT_R:
		return
	at.t = float(at.t) + dt
	_beam((s.p as Vector2) + Vector2(70, -46), s.p, TEAL, dt)
	if float(at.t) >= PLANT_T:
		at.st = "done"
		o.got = 1
		_sound("or_ring", s.p, 1.15)
		_say("It has taken hold. Look at her: one of her lights just came on", TEAL)
		_done(o)

## The tug shot dark: the mission is lost, and can be flown again.
func _tug_lost(o: Dictionary, s: Dictionary) -> bool:
	if not s.is_empty() and not s.get("disabled", false):
		return false
	g.jobs.fail(o, "the tug was shot dark. Tidewright will tow it home and try again")
	return true

func _feed(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var s := tug(o)
	if _tug_lost(o, s):
		return
	o.eat = -1
	for i in range(o.spots.size()):
		var sp: Dictionary = o.spots[i]
		if str(sp.st) != "wait" or (s.p as Vector2).distance_to(sp.p) > PATCH_R:
			continue
		o.eat = i                     # it knows what it needs, and stops there
		if (s.p as Vector2).distance_to(sp.p) > 12.0:
			g.combat.fly(s, sp.p, dt, 0.5)
		if int(o.wave) == 0 and int(o.got) >= 1:
			o.wave = 1
			_raid(o, s.p, 1 + int(o.tier), "Pirates have seen a slow old tug sitting still", [s])
		o.jam = _raider_near(wi, s.p)
		if o.jam:
			return
		sp.t = float(sp.t) + dt
		if float(sp.t) >= FEED_T:
			sp.st = "done"
			o.got = int(o.got) + 1
			if int(o.got) == 2:
				s.model = "vx_jt_tug1"
			_sound("or_ring", s.p, 0.9 + 0.1 * int(o.got), -4.0)
			_say("The graft is taking root. %d of %d" % [int(o.got), PATCHES], WARM)
			if int(o.got) >= PATCHES:
				_done(o)
		return
	var d := pos.distance_to(s.p)
	o.led = d < LEAD_R
	if o.led and d > LEAD_D:
		g.combat.fly(s, pos, dt, 1.1)

func hull(o: Dictionary) -> float:
	var s := tug(o)
	return 0.0 if s.is_empty() else clampf(float(s.hp) / g.combat.hp_cap(s), 0.0, 1.0)

func _proof(o: Dictionary, pos: Vector2, dt: float):
	var s := tug(o)
	if _tug_lost(o, s):
		return
	if not bool(o.get("on", false)):
		o.on = pos.distance_to(s.p) < NEAR
		return
	s.hp = minf(g.combat.hp_cap(s), float(s.hp) + g.combat.hp_cap(s) * HEAL * dt)
	if hull(o) >= 0.7:
		s.model = "vx_jt_tug2"
	if not g.smoke and randf() < dt * 6.0:
		g.fx_spark((s.p as Vector2) + Vector2(randf_range(-55, 55), randf_range(-40, 40)), WARM, 0.5)
	var left := raiders(o)
	if int(o.wave) < TRIAL_WAVES:
		if left.is_empty():
			o.next = float(o.next) - dt
		if float(o.next) <= 0.0:
			o.next = 5.0
			o.wave = int(o.wave) + 1
			_raid(o, s.p, 1 + int(o.wave), "Pirates want the tug that heals (wave %d of %d)" % [int(o.wave), TRIAL_WAVES], [s])
		return
	if left.is_empty() and hull(o) >= WHOLE:
		o.got = 1
		_sound("or_ring", s.p, 1.1)
		_say("Every hole closed, and nobody touched her", TEAL)
		_done(o)

# --------------------------------------------------------- where, what, how

func target(o: Dictionary) -> Dictionary:
	var p: Vector2 = o.site
	var tx := ""
	var here: bool = o.has("spots") and int(o.planet) == int(g.S.current)
	match str(o.kind):
		"cradle":
			var sp := next(o) if here else {}
			p = sp.p if not sp.is_empty() else o.site
			tx = "ORUUN SKIFF" if here and str(o.spots[0].st) == "done" else "CORVANE WRECK"
		"pitch":
			p = place(o) if here else p
			tx = "YOUR PLACE" if here else "THE TUNER"
		"verse":
			p = o.get("mid", o.site)
			tx = "THE LINE: %d OF %d AWAY" % [int(o.got), int(o.need)]
		"iron", "feed", "proof":
			tx = "THE TUG"
			if here and str(o.kind) == "iron" and not bool(o.found):
				var sp := next(o)
				p = sp.p if not sp.is_empty() else p
				tx = "CONTACT"
			elif here:
				var s := tug(o)
				p = s.get("p", p)
				if str(o.kind) == "feed" and bool(o.get("led", false)) and int(o.get("eat", -1)) < 0:
					var sp := next(o)
					p = sp.p if not sp.is_empty() else p
					tx = "WARM LIGHT"
	return {"planet": int(o.planet), "p": p, "label": tx}

func progress(o: Dictionary) -> float:
	if not o.has("spots"):
		return 0.0
	match str(o.kind):
		"cradle":
			return 0.8 if str(o.spots[0].st) == "done" else 0.8 * clampf(float(o.spots[0].t) / CUT_T, 0.0, 1.0)
		"verse":
			return clampf(1.0 - (o.get("mid", o.site) as Vector2).distance_to(o.dest) / LANE, 0.0, 1.0)
		"iron":
			var at: Dictionary = o.spots.filter(func(x): return bool(x.real))[0]
			return 0.0 if not bool(o.found) else 0.3 + 0.7 * clampf(float(at.t) / PLANT_T, 0.0, 1.0)
		"proof":
			return clampf(float(o.wave) / TRIAL_WAVES * 0.7 + 0.3 * hull(o), 0.0, 1.0) if int(o.wave) > 0 else 0.0
	return clampf(float(o.got) / maxf(1.0, float(o.need)), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var got := int(o.get("got", 0))
	var on: bool = here or progress(o) > 0.0
	match str(o.kind):
		"cradle":
			var cut: bool = o.has("spots") and str(o.spots[0].st) == "done"
			return [[go, on], ["Drive off the pirates and hold beside the wreck  %d%%" % (100 if cut else roundi(progress(o) * 125.0)), cut], ["Take the core to the Oruun skiff", false]]
		"pitch":
			return [[go, on], ["Keep your place beside the lit drone  %d/%d" % [got, DRONES], false]]
		"verse":
			return [[go, on], ["Sing over the ships with the prototype", bool(o.get("sang", false))], ["Get %d of %d away  %d so far" % [int(o.need), int(o.n), got], false]]
		"iron":
			return [[go, on], ["Find the tug among the contacts", bool(o.get("found", false))], ["Stay near and keep scavengers off while it is planted", false]]
		"feed":
			return [[go, on], ["Lead the tug into each patch of light  %d/%d" % [got, PATCHES], false]]
	return [[go, on], ["Beat back the pirates  wave %d/%d" % [int(o.get("wave", 0)), TRIAL_WAVES], int(o.get("wave", 0)) >= TRIAL_WAVES and raiders(o).is_empty()], ["Tug's hull  %d%% of %d%%" % [roundi(hull(o) * 100.0) if here else 0, int(WHOLE * 100.0)], false]]

# ------------------------------------------------------------------ drawing

func draw_voxel(v, wi: int):
	var d = g.drawer
	for o in g.S.contracts.active:
		if not mine(o) or int(o.planet) != wi or not o.get("spawned", false):
			continue
		var t := float(g.time)
		match str(o.kind):
			"cradle":
				var a: Dictionary = o.spots[0]
				if d.visible(a.p, 260.0):
					v.put("vx_jt_wreck", a.p, float(a.a) + sin(t * 0.12) * 0.05, 1.3, Color(0, 0, 0, 1), 0.0, (a.p as Vector2).y)
					if str(a.st) == "wait":
						v.add_light(a.p, 20.0, 130.0, Color("#6ff0ff"), 0.7 + 0.3 * sin(t * 2.1))
				var b: Dictionary = o.spots[1]
				if d.visible(b.p, 160.0):
					v.put(SKIFF, b.p, float(b.a), 1.0, Color(0, 0, 0, 1), 0.0, (b.p as Vector2).y)
					v.add_light(b.p, 20.0, 120.0, Color("#c79bff"), 0.8)
				if str(a.st) == "done":       # the core, on a line behind you
					var me: Vector2 = g.S.player
					var q: Vector2 = me - Vector2.from_angle(float(g.S.facing)) * 46.0
					if str(b.st) == "wait" and float(b.t) > 0.0:
						q = q.lerp(b.p, float(b.t) / HAND_T)
					v.put("vx_jt_core", q, t * 0.6, 1.0, Color(0, 0, 0, 1), 4.0, q.y)
					v.add_light(q, 14.0, 90.0, Color("#6ff0ff"), 1.0)
			"pitch":
				var c: Vector2 = o.site
				if d.visible(c, 160.0):
					v.put(SKIFF, c, float(o.turn) * 0.5, 1.0, Color(0, 0, 0, 1), 0.0, c.y)
					v.add_light(c, 22.0, 150.0, Color("#c79bff"), 0.9)
				var l := lit(o)
				for sp in o.spots:
					if not d.visible(sp.p, 90.0):
						continue
					var sings: bool = str(sp.st) == "done"
					var beat: bool = is_same(sp, l) and fmod(t, 0.9) < 0.45
					v.put("vx_jt_drone_on" if sings or beat else "vx_jt_drone", sp.p, ((sp.p as Vector2) - c).angle() + PI * 0.5, 1.2, Color(0, 0, 0, 1), 0.0, (sp.p as Vector2).y)
					if sings or beat:
						v.add_light(sp.p, 14.0, 80.0, GOLD, 0.9)
			"iron":
				for sp in o.spots:
					if d.visible(sp.p, 220.0) and not (bool(sp.real) and bool(o.found)):
						v.put("vx_jt_tug_cold" if bool(sp.real) else WRECKS[int(sp.k)], sp.p, float(sp.a), 1.0 if bool(sp.real) else 1.5, Color(0, 0, 0, 1), 0.0, (sp.p as Vector2).y)
				if bool(o.found):
					var s := tug(o)
					if s.is_empty():
						continue
					var u := clampf(progress(o) * 1.43 - 0.43, 0.0, 1.0)
					var q: Vector2 = (s.p as Vector2) + Vector2(96, -70)
					v.put(BOAT, q, PI * 0.8, 0.7, Color(0, 0, 0, 1), 0.0, q.y)
					v.add_light(q, 18.0, 90.0, TEAL, 0.8)
					if u > 0.02:
						_graft(v, s, 0, 0.6 + 0.4 * u)
			"feed", "proof":
				if str(o.kind) == "feed":
					for sp in o.spots:
						if str(sp.st) == "wait" and d.visible(sp.p, 320.0):
							v.add_light(sp.p, 40.0, PATCH_R * 1.5, WARM, 1.5 + 0.3 * sin(t * 0.9 + (sp.p as Vector2).x))
				var s := tug(o)
				if not s.is_empty():
					_graft(v, s, 2 if str(s.model) == "vx_jt_tug2" else 1, 1.0)

## The graft on the tug's winch drum.
func _graft(v, s: Dictionary, stage: int, k: float):
	var p: Vector2 = (s.p as Vector2) + Vector2.from_angle(float(s.a)) * -7.0
	v.put("vx_th_graft%d" % stage, p, float(s.a), 1.15 * k, Color(0, 0, 0, 1), 27.0, (s.p as Vector2).y + 1.0)
	v.add_light(p, 40.0, 80.0, Color("#ffa8c4"), 0.7 * k)

func _ring(d, p: Vector2, r: float, u: float, tx: String, col: Color, k: float):
	d.ci.draw_arc(p, r, 0, TAU, 56, Color(col, 0.45), 1.5 * k)
	if u > 0.0:
		d.ci.draw_arc(p, r, -PI / 2, -PI / 2 + TAU * clampf(u, 0.0, 1.0), 56, GOLD, 3.5 * k)
	if tx != "":
		d.label(p + Vector2(0, -r - 10.0 * k), tx, HARD if tx.begins_with("RAIDERS") else GOLD, 11)

func draw(d, o: Dictionary, _tier_col: Color, k: float):
	var me: Vector2 = g.S.player
	var col := _col(o)
	match str(o.kind):
		"cradle":
			var a: Dictionary = o.spots[0]
			if str(a.st) == "wait":
				if d.visible(a.p, 300.0):
					var u := float(a.t) / CUT_T
					_ring(d, a.p, CUT_R, u, "RAIDERS TOO CLOSE" if o.get("jam", false) else ("CUTTING THE CORE OUT  %d%%" % int(100.0 * u) if u > 0.0 else "HOLD BESIDE THE WRECK"), col, k)
			elif d.visible(o.spots[1].p, 300.0):
				_ring(d, o.spots[1].p, HAND_R, float(o.spots[1].t) / HAND_T, "HAND OVER THE CORE", col, k)
		"pitch":
			var c: Vector2 = o.site
			var sp := lit(o)
			if sp.is_empty() or not d.visible(c, RING_R + 300.0):
				return
			d.ci.draw_arc(c, RING_R + OUT, 0, TAU, 96, Color(col, 0.18), 1.2 * k)
			var q := place(o)
			var on: bool = sp.get("on", false)
			d.ci.draw_circle(q, PLACE_R, Color(GOLD, 0.12 if on else 0.05))
			d.ci.draw_line(sp.p, q, Color(GOLD, 0.4 if on else 0.15), 1.5 * k)
			for i in range(3):            # where the ring is going
				var a: float = (q - c).angle() + 0.26 + 0.09 * i
				var e := c + Vector2.from_angle(a) * (RING_R + OUT)
				var f := Vector2.from_angle(a + PI * 0.5)
				var n := Vector2.from_angle(a)
				d.ci.draw_polyline(PackedVector2Array([e - f * 8.0 + n * 8.0, e, e - f * 8.0 - n * 8.0]), Color(GOLD, 0.6 - 0.15 * i), 2.0 * k)
			var u := float(sp.t) / NOTE_T
			_ring(d, q, PLACE_R, u, "HOLD YOUR PLACE  %d%%" % int(100.0 * u) if on else ("FALL IN HERE" if u <= 0.0 else "LOSING THE NOTE"), col, k)
		"verse":
			if o.has("mid"):
				var r: float = g.abilities.CHORUS_R
				var c: Vector2 = o.mid
				d.ci.draw_arc(c, r, 0, TAU, 72, Color(GOLD, 0.45 if me.distance_to(c) < r else 0.2), 1.5 * k)
				var wait: bool = not bool(o.sang) and c.distance_to(o.dest) < 200.0
				if not bool(o.sang) and (wait or _raider_near(int(o.planet), c, 700.0)):
					d.label(c + Vector2(0, -r - 10.0 * k), "COME CLOSE AND SING  [%s]" % g.controls.label("ability_4"), GOLD, 12)
		"iron":
			if not bool(o.found):
				for sp in o.spots:
					if str(sp.st) == "wait" and d.visible(sp.p, 400.0):
						_ring(d, sp.p, 120.0, 0.0, "LOOK CLOSER", col, k)
				return
			var s := tug(o)
			if not s.is_empty() and d.visible(s.p, 400.0):
				var u := (progress(o) - 0.3) / 0.7
				_ring(d, s.p, PLANT_R, u, "RAIDERS TOO CLOSE" if o.get("jam", false) else ("COME CLOSER" if me.distance_to(s.p) > PLANT_R else "PLANTING  %d%%" % int(100.0 * u)), col, k)
				_bar(d, o, s, k)
		"feed":
			for sp in o.spots:
				if str(sp.st) != "wait" or not d.visible(sp.p, 400.0):
					continue
				for i in range(6):        # light, thicker in the middle, drifting
					var f := i / 6.0
					var w := Vector2.from_angle(float(g.time) * 0.15 + i * 1.7) * 14.0 * f
					d.ci.draw_circle((sp.p as Vector2) + w, PATCH_R * (1.0 - f * 0.8), Color(WARM, 0.045))
				for i in range(14):
					var a := i * 2.4 + float(g.time) * (0.05 + 0.02 * (i % 3))
					var e: Vector2 = (sp.p as Vector2) + Vector2.from_angle(a) * PATCH_R * sqrt((i + 0.5) / 14.0)
					d.ci.draw_circle(e, 1.8, Color(WARM, 0.45 + 0.35 * sin(float(g.time) * 1.3 + i)))
				var u := float(sp.t) / FEED_T
				_ring(d, sp.p, PATCH_R, u, "RAIDERS TOO CLOSE" if u > 0.0 and o.get("jam", false) else ("TAKING ROOT  %d%%" % int(100.0 * u) if u > 0.0 else "LEAD THE TUG IN HERE"), WARM, k)
			var s := tug(o)
			if not s.is_empty() and d.visible(s.p, 300.0):
				_bar(d, o, s, k)
				if int(o.get("eat", -1)) < 0 and not bool(o.get("led", false)):
					d.label((s.p as Vector2) + Vector2(0, -92.0), "COME CLOSER AND IT FOLLOWS YOU", TEAL, 11)
		"proof":
			var s := tug(o)
			if not s.is_empty() and d.visible(s.p, 300.0):
				_bar(d, o, s, k)

## The tug's hull over it.
func _bar(d, o: Dictionary, s: Dictionary, k: float):
	var u := hull(o)
	var p := (s.p as Vector2) + Vector2(-50, 84)
	d.ci.draw_rect(Rect2(p, Vector2(100, 5)), Color(0, 0, 0, 0.6))
	d.ci.draw_rect(Rect2(p, Vector2(100.0 * u, 5)), HARD if u < 0.35 else TEAL)
	d.label(p + Vector2(50, 5.0 + 14.0 * k), "TUG HULL  %d%%" % roundi(u * 100.0), HARD if u < 0.35 else TEAL, 11)
