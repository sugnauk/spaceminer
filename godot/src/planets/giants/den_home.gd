extends "res://src/planets/giants/old_stand.gd"
## Where the four giants with a ground of their own live (careers/haunts.gd; den_floor.gd has the
## ground): the hunt as it is everywhere, on ground somebody needs, with people beside it. The people
## and their day are old_stand.gd's; ROWS says who they are and what stands there.
##   worm     Shale. Herders whose goats won't set foot on the sand, and a row of empty boots out on
##            it. After: the herd crosses, drills run on the dunes and the camp has grown
##   kraken   Hoarfrost. An ice road whose dead lamps stop at a round hole. After: the lamps are lit
##            all the way over, and the crawler drives again
##   stone    Redmarch. Riggers beside two rigs pressed flat. After: two new rigs run, lit at night
##   spotted  Lyceum. An observatory that has shut its dome because the stars moved. After: it is
##            open, and shows your fight to whoever comes
## `props`: [model, where on the field, turned, how big, half its foot, light]. `jobs`: [what
## (job_chores.gd, old_stand.gd _own), where, looking where, haul: to where]; the first is the boss's.

const WARM := Color(1.0, 0.72, 0.34)
const COLD := Color(0.72, 0.88, 1.0)
const FIRE := ["vx_wd_fire", 0.415, 0.925, 0.0, 1.0, [9, 6], WARM]
const SIT := ["vx_bp_bench", 0.414, 0.955, 0.05, 1.0, [26, 6], null]
const ROWS := {
	"worm": {"place": "The Barefoot Sands", "boss": {"name": "Oda Marrick", "job": "flannel", "seed": 6112}, "hand": "Herder", "jobs": ["overalls", "flannel"], "load": "vx_wd_bags",
		"before": {"props": [["vx_ho_sand_low_tents", 0.375, 0.895, 0.0, 1.0, [34, 16], null], ["vx_ho_sand_low_tents", 0.470, 0.905, 0.0, 0.85, [30, 14], null], FIRE, SIT],
			"jobs": [["watch", [0.435, 0.905], [0.48, 0.5]], ["watch", [0.485, 0.872], [0.50, 0.5]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"props": [["vx_ho_sand_low_tents", 0.375, 0.895, 0.0, 1.0, [34, 16], null], ["vx_wd_tent", 0.455, 0.885, 0.0, 1.15, [30, 13], null], ["vx_ho_sand_low_tents", 0.325, 0.945, 0.0, 1.0, [34, 16], null], ["vx_ho_sand_low_tents", 0.270, 0.905, 0.0, 0.85, [30, 14], null], FIRE, SIT,
				["vx_ob_derrick", 0.24, 0.52, 0.0, 1.35, [44, 22], WARM], ["vx_ob_derrick", 0.73, 0.56, 0.0, 1.35, [44, 22], WARM], ["vx_dec_crates", 0.285, 0.55, 0.4, 1.0, [12, 8], null], ["vx_dec_crates", 0.69, 0.60, 0.2, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.435, 0.905], [0.48, 0.5]], ["chop", [0.258, 0.565], [0.24, 0.53]], ["haul", [0.292, 0.57], [0.4, 0.8], [0.335, 0.90]], ["chop", [0.712, 0.60], [0.73, 0.57]], ["watch", [0.52, 0.84], [0.5, 0.3]], ["sit", [0.410, 0.953], [0.416, 0.91]]]}},
	"kraken": {"place": "The Cold Road", "boss": {"name": "Marit Osk", "job": "dockhand", "seed": 5208}, "hand": "Driver", "jobs": ["dockhand", "overalls"], "load": "vx_wd_bags",
		"before": {"props": [["vx_wd_tent", 0.375, 0.905, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.900, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_os_crawler", 0.300, 0.935, 0.0, 1.0, [52, 18], null], ["vx_dec_crates", 0.340, 0.955, 0.4, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.432, 0.93], [0.60, 0.5]], ["chop", [0.318, 0.965], [0.305, 0.94]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"props": [["vx_wd_tent", 0.375, 0.905, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.900, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dec_crates", 0.300, 0.935, 0.4, 1.0, [12, 8], null], ["vx_dec_crates", 0.325, 0.955, 0.1, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.432, 0.93], [0.50, 0.6]], ["haul", [0.310, 0.955], [0.4, 0.8], [0.475, 0.925]], ["chop", [0.52, 0.665], [0.532, 0.60]], ["talk", [0.485, 0.955], [0.50, 0.955]], ["talk", [0.50, 0.955], [0.485, 0.955]], ["sit", [0.410, 0.953], [0.416, 0.91]]]}},
	"stone": {"place": "The Pressing Ground", "boss": {"name": "Dov Harrant", "job": "engineer", "seed": 7731}, "hand": "Rigger", "jobs": ["dockhand", "engineer"], "load": "vx_act_part",
		"before": {"props": [["vx_wd_tent", 0.375, 0.900, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.895, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_os_crawler", 0.300, 0.935, 0.0, 1.0, [52, 18], null], ["vx_dec_crates", 0.345, 0.955, 0.4, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.432, 0.92], [0.58, 0.2]], ["chop", [0.318, 0.965], [0.305, 0.94]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"props": [["vx_wd_tent", 0.375, 0.900, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.895, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dec_crates", 0.345, 0.955, 0.4, 1.0, [12, 8], null],
				["vx_ob_derrick", 0.40, 0.58, 0.0, 1.5, [50, 24], WARM], ["vx_ob_derrick", 0.76, 0.60, 0.0, 1.5, [50, 24], WARM], ["vx_pr_floodlight", 0.445, 0.63, 0.0, 1.3, [6, 5], COLD], ["vx_pr_floodlight", 0.355, 0.64, 0.0, 1.3, [6, 5], COLD], ["vx_pr_floodlight", 0.805, 0.65, 0.0, 1.3, [6, 5], COLD], ["vx_pr_floodlight", 0.715, 0.66, 0.0, 1.3, [6, 5], COLD]],
			"jobs": [["watch", [0.432, 0.92], [0.40, 0.6]], ["chop", [0.420, 0.625], [0.40, 0.59]], ["haul", [0.352, 0.94], [0.4, 0.8], [0.385, 0.64]], ["chop", [0.742, 0.645], [0.76, 0.61]], ["watch", [0.785, 0.65], [0.76, 0.60]], ["sit", [0.410, 0.953], [0.416, 0.91]]]}},
	"spotted": {"place": "The Quiet Glass", "boss": {"name": "Ilse Quenby", "job": "coat", "seed": 8846}, "hand": "Observer", "jobs": ["clerk", "coat"], "load": "vx_act_slate",
		"before": {"props": [["vx_om_observatory", 0.360, 0.900, 0.0, 1.0, [80, 34], null], ["vx_wd_tent", 0.470, 0.900, 0.0, 1.15, [30, 13], null], ["vx_dec_crates", 0.300, 0.945, 0.4, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.420, 0.935], [0.55, 0.3]], ["watch", [0.442, 0.715], [0.60, 0.2]], ["talk", [0.445, 0.955], [0.42, 0.935]]]},
		"after": {"props": [["vx_om_observatory", 0.360, 0.900, 0.0, 1.0, [80, 34], COLD], ["vx_wd_tent", 0.555, 0.900, 0.0, 1.15, [30, 13], null], ["vx_dec_crates", 0.300, 0.945, 0.4, 1.0, [12, 8], null], ["vx_bp_bench", 0.452, 0.958, 0.0, 1.0, [26, 6], null], ["vx_bp_bench", 0.492, 0.958, 0.0, 1.0, [26, 6], null]],
			"jobs": [["watch", [0.430, 0.905], [0.472, 0.885]], ["sit", [0.446, 0.953], [0.472, 0.88]], ["sit", [0.459, 0.953], [0.472, 0.88]], ["sit", [0.492, 0.953], [0.472, 0.88]], ["watch", [0.442, 0.715], [0.60, 0.2]], ["talk", [0.515, 0.92], [0.472, 0.89]]]}}}
const SAYS := {
	"worm": {"crull": {
			"before": ["Marrick. These are my goats, and that is my road, and one of the two has gone.", "They walked over that sand for eleven years. Since spring not one of them will put a foot on it.",
				"See the boots? A survey crew. We never found what was meant to be in them.", "It hears you walk. The goats worked that out before I did. Stay on the rock and it can't come up.", "If you wake it, I'll be behind the tents with my hands over their ears."],
			"awake": ["Get on the rock! The rock!", "Hold the herd! Hold them!"], "dead": ["Look at the goats. Go on, look. They're walking.", "Take what you want off it. The birds will have the rest."],
			"after": ["The herd went over the day after. The old one first, very slowly.", "The drill crews came back within the week. They took the boots in and stood them by the door.", "You can hear the drills all night. I never thought I'd sleep better for it."],
			"night": ["Goats asleep, drills awake. That's the right way round."]},
		"crew": {"before": ["Forty goats and not one of them will go first.", "I threw a stone out there. The sand moved the wrong way.", "I take my boots off now, if I have to go near. Don't laugh."],
			"awake": ["Don't run on the sand!", "It's under the camp! Is it under the camp?"], "dead": ["It's as long as our road.", "All that, and it was afraid of a rock."],
			"after": ["I lost two goats on the way over. They'd stopped to eat.", "The drill crew pay us for milk. Real money!", "You're the one who did it? Sit. Eat something."], "night": ["My turn to count them. Again."]}},
	"kraken": {"crull": {
			"before": ["Osk. I run the crawlers on this road. I ran them.", "Follow the lamps out and count. The last one stands beside a round hole, and the crawler's tracks go up to it.", "The hole froze over in a night. We cut it open to look. Something looked back.",
				"Ice cracks before an arm comes through it. If you see it go white under you, don't be there.", "We'll be behind the crawler. The other crawler."],
			"awake": ["Off the ice! Everybody off the ice!", "The lamps are going! It's under the lamps!"], "dead": ["Eleven winters I've driven over that thing's roof.", "It's still holding one of our lamps."],
			"after": ["Road's open. Lamps lit from shore to shore, every one.", "Keep to the lamps and give way to the crawler. It doesn't stop quickly.", "The new drivers ask why the road bends in the middle. I tell them it's scenic."],
			"night": ["You can see the whole road from here at night. That's my favourite part."]},
		"crew": {"before": ["I heard it knock. From below. Twice, like somebody being polite.", "The cargo's still out there. Nobody's paid enough to fetch it.", "Four metres of ice. That's what the book says is safe."],
			"awake": ["Which way? Which way's the shore?", "It's got a lamp!"], "dead": ["Is that all one animal?", "Somebody measure it. I'm not going to."],
			"after": ["Two runs a day, and nobody singing hymns on the way over.", "The frost flowers grow back in a week. I try to drive round them.", "First one's on us. It's coffee. It's always coffee."], "night": ["Last run's in. Listen to that. Nothing."]}},
	"stone": {"crull": {
			"before": ["Harrant. That was my rig. That was my other rig.", "Nine metres of steel, and you could post it under a door. With one hole, clean through the middle.", "It comes down out of the cloud. When its shadow goes dark, you've got about as long as it takes to say so.",
				"The hole's from the tail. It sticks in the rock after, for a moment. I'd use that moment.", "We build again when somebody has a word with it. Until then we drink tea."],
			"awake": ["Get out from under it!", "Not the crawler! Anything but the crawler!"], "dead": ["It fell off the sky, and this time it stayed down.", "I want that barb over my door."],
			"after": ["Two rigs up, and still up. I go out every morning and check.", "We left the flat ones where they are. The inspectors like to stand on them.", "It still rains. You can't shoot everything."],
			"night": ["Lamps on, both rigs turning. It's a beautiful noise."]},
		"crew": {"before": ["I was having my dinner. The rig went from there to there.", "Don't stand under the dark bit of the cloud. There, now you've had the training.", "The lightning leaves glass in the rock. It never quite goes out."],
			"awake": ["Shadow! Shadow!", "It's looking for something tall. Sit down!"], "dead": ["It's got rock growing on it. It's got moss on it!", "Heavier than the rig, I'd say. The rig would know."],
			"after": ["Ahead of target. We've never been ahead of target.", "Slippery out there. Mind the puddles.", "We named the drill after you. Well, we named it 'you know who'."], "night": ["Night shift's the best one now. Nobody looks up."]}},
	"spotted": {"crull": {
			"before": ["Doctor Quenby. The dome is shut because the sky has been misbehaving.", "I have eleven years of plates. On the last forty, the same nine stars are somewhere else.", "Then one night they all went out together, and there was a wind, on a world with no air to speak of.",
				"It puts out its lights before it comes. Look at the pools: its shadow is still in them.", "If you go looking for it, do wear something reflective. No. Don't."],
			"awake": ["The stars! Watch the stars!", "Note the time! Somebody note the time!"], "dead": ["So that's what they were. A hundred and six. I had counted a hundred and four.", "Eleven years I've been charting its back."],
			"after": ["Every night at the same hour, we show them how it went. You've got better at it since.", "The children sit at the front and shout at you to move.", "The dome is open, and the stars have stayed where we left them. Do come in."],
			"night": ["This is when I work. Look up. Nothing is moving at all."]},
		"crew": {"before": ["I had a star in the glass, and it blinked at me.", "Two of ours went out to look. They came back, but they don't do nights any more.", "Those crystals ring when you step on them. So it knows where you are."],
			"awake": ["Lights out! No, leave them on!", "That's not a star!"], "dead": ["Can I touch one of the spots? They're still warm.", "I'll have to do the whole chart again. All of it!"],
			"after": ["Best seat's on the left log. You can see its tail come round.", "They clap at the end. For the ray too, a little.", "I drew the new chart. It's got nine fewer stars and one very big footnote."], "night": ["Shh. She's got something in the glass."]}}}
const HERD := 13
const HERD_WAY := [[0.36, 0.70], [0.42, 0.56], [0.58, 0.44], [0.86, 0.46], [0.85, 0.70], [0.62, 0.73]]      # clear of the drills
const LAMP_STEP := 150.0
const ROAD_Y := 0.60                # the ice road, across the field
const SHOW := [0.472, 0.885]        # where the observatory shows your fight

var row: Dictionary
var herd: Array = []               # {p, a, ph, walk}
var boots: Array = []
var haul := 0.0                    # how far along the road the crawler is, 0..2 (there and back)
var haul_wait := 0.0

func _init(scene, at: Node):
	row = ROWS[str(scene.map.den_of)]
	yard = 0
	place = str(row.place)
	boss = row.boss
	hand = str(row.hand)
	says = SAYS[str(scene.map.den_of)]
	load_of = str(row.load)
	super(scene, at)
	stores = "the camp's"

func _spot(x: float, y: float) -> Vector2:
	return field.position + field.size * Vector2(x, y)

func hides(_p: Vector2) -> bool:
	return false

func _now() -> Dictionary:
	return row.after if after_it else row.before

func _site():
	for r in _now().props:
		var p := _spot(r[1], r[2])
		var half := Vector2(r[5][0], r[5][1])
		if "derrick" in str(r[0]) and sc.den_floor != null:      # on firm ground, the nearest there is
			for i in range(60):
				var q := p + Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0
				if not [Vector2.ZERO, Vector2(-40, 8), Vector2(40, 8), Vector2(0, -20)].any(func(o): return sc.den_floor.wet(q + o)) and rock(q, 60.0).is_empty():
					p = q
					break
		props.append([r[0], p, float(r[3]), float(r[4]), r[6], half])
		sc.solids.append(Rect2(p - half, half * 2.0))
	sc.map.lamps.append(_spot(FIRE[1], FIRE[2]))
	match own:
		"worm":
			for i in range(HERD):
				var q := _spot(0.50 + 0.012 * (i % 5) + rng.randf_range(-0.004, 0.004), 0.875 + 0.030 * (i / 5) + rng.randf_range(-0.006, 0.006))
				herd.append({"p": q, "home": q, "a": -PI * 0.5 + rng.randf_range(-0.7, 0.7), "ph": rng.randf() * 9.0, "walk": 0.0, "k": rng.randf_range(0.72, 1.0), "off": Vector2(-34 * (i / 3) + rng.randf_range(-9, 9), 26 * (i % 3) + rng.randf_range(-7, 7))})
			if after_it and _wants() == "work":            # already on its way
				haul = 0.6
				for x in herd:
					x.p = _lead() + x.off
			for i in range(0 if after_it else 11):
				boots.append([_spot(0.47 + 0.016 * (i % 6) + rng.randf_range(-0.002, 0.002), 0.645 + 0.045 * (i / 6) + rng.randf_range(-0.004, 0.004)), rng.randf_range(-0.35, 0.35), int(i in [3, 7, 8])])
		"kraken":
			var x := field.position.x + 50.0
			var far: float = field.end.x - 50.0 if after_it else _spot(0.70, 0.0).x
			while x < far:
				var q := Vector2(x, _spot(0.0, ROAD_Y).y - 30.0)
				if rock(q, 14.0).is_empty():
					lamps.append(q)
				x += LAMP_STEP

func _people():
	_logger(Folk.make(str(boss.job), int(boss.seed)), _spot(0.43, 0.92), "crull")
	for i in range((_now().jobs as Array).size() - 1):
		_logger(Folk.make(str(row.jobs[i % 2]), int(boss.seed) + 40 + i * 17), _spot(0.40 + 0.05 * (i % 2), 0.945), "crew")
	chores.dog_at(_spot(0.448, 0.945) if own != "spotted" else _spot(0.432, 0.955))

func _refuge(i: int) -> Vector2:
	var by: Array = props.filter(func(x): return str(x[0]) == "vx_os_crawler" or float((x[5] as Vector2).x) >= 30.0)
	return (by[0][1] as Vector2) + Vector2(-44 + i * 22, float(by[0][5].y) + 12.0 + 5.0 * (i % 2)) if not by.is_empty() else camp

func _bunk(i: int) -> Vector2:
	var tents: Array = props.filter(func(x): return "tent" in str(x[0]) or "observatory" in str(x[0]))
	var x: Array = tents[i % tents.size()]
	return (x[1] as Vector2) + Vector2(0, float(x[5].y) + 9.0)

func _post(at_night: bool) -> Vector2:
	return _spot(0.436, 0.935) if at_night else _bunk(0) + Vector2(30, 0)

func _bark() -> Vector2:
	return _spot(0.46, 0.85)

func rain() -> float:
	if after_it:
		return 0.5 if own == "stone" else -1.0
	return super()

## It always rains on the Pressing Ground, and nobody stops for that.
func _wants() -> String:
	var x := super()
	if x != "storm" or own != "stone":
		return x
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "work"

func _job(a: Dictionary, i: int):
	var j: Array = _now().jobs[mini(i, (_now().jobs as Array).size() - 1)]
	chores.give(a, str(j[0]), _spot(j[1][0], j[1][1]), _spot(j[2][0], j[2][1]), _spot(j[3][0], j[3][1]) if j.size() > 3 else Vector2.INF)

func walk(a: Dictionary, to: Vector2, pace: float, dt: float, _quiet := false) -> bool:
	return _pace(a, to, pace, dt)

func covered(p: Vector2) -> bool:
	return super(p) or props.any(func(x): return ((p - (x[1] as Vector2)) / ((x[5] as Vector2) + Vector2(12, 12))).length() < 1.2)

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	if not herd.is_empty():
		_graze(dt)
	if own == "kraken" and after_it:
		_drive(dt)

## Where the first of them is by now.
func _lead() -> Vector2:
	var i := int(haul)
	var a: Array = HERD_WAY[i]
	var b: Array = HERD_WAY[(i + 1) % HERD_WAY.size()]
	return _spot(a[0], a[1]).lerp(_spot(b[0], b[1]), haul - i)

## Before: they stand at the edge of the sand and won't. After: they walk over it, all day.
func _graze(dt: float):
	var day: bool = state == "work" and after_it
	haul = fmod(haul + dt * 0.05, float(HERD_WAY.size())) if day else haul
	var lead := _lead()
	for x in herd:
		var to: Vector2 = lead + x.off if day else x.home + (Vector2(0, 46.0) if state == "hide" else Vector2.ZERO)
		var d: Vector2 = to - x.p
		var fast := 46.0 if state != "hide" else 120.0
		if d.length() > (14.0 if x.get("on", false) == false else 3.0):
			x.on = true
			var go := d.limit_length(fast * dt)
			x.p += go
			x.walk = float(x.walk) + go.length()
			x.a = rotate_toward(float(x.a), d.angle(), dt * 4.0)
		else:
			x.on = false
			if not after_it:                            # all of them look the same way
				x.a = rotate_toward(float(x.a), (_spot(0.5, 0.5) - (x.p as Vector2)).angle() + 0.5 * sin(sc.t * 0.3 + float(x.ph)), dt)

func _drive(dt: float):
	if state != "work":
		return
	haul_wait = maxf(0.0, haul_wait - dt)
	if haul_wait > 0.0:
		return
	var was := haul
	var p := crawler()
	if sc.player.p.distance_to(p + Vector2(60.0 if haul < 1.0 else -60.0, 0)) > 58.0:      # it stops for you
		haul = fmod(haul + dt * 66.0 / (field.size.x - 260.0), 2.0)
	if int(was) != int(haul):
		haul_wait = 6.0

func crawler() -> Vector2:
	if own != "kraken" or not after_it:
		return _spot(0.300, 0.935)
	var k := haul if haul < 1.0 else 2.0 - haul
	return Vector2(lerpf(field.position.x + 130.0, field.end.x - 130.0, k), _spot(0.0, ROAD_Y).y)

func shed() -> Vector2:
	return camp

func _draw_site(v):
	var none := Color(0, 0, 0, 1)
	var dark := state == "night"
	for x in props:
		if not sc.visible_at(x[1], 180.0):
			continue
		var gz: float = sc.ground_lift(x[1])
		v.put(x[0], x[1], x[2], x[3], none, gz, x[1].y)
		if str(x[0]) == "vx_om_observatory":          # in two halves, as in a town (towns/kit.gd)
			v.put("vx_om_observatory_top" if after_it else "vx_om_observatory_shut_top", x[1], 0.0, x[3], none, gz + 28.0 * 1.5 * x[3], x[1].y + 0.1)
		if str(x[0]) == "vx_wd_fire":
			v.add_light(x[1] + Vector2(0, 8), gz + 14.0, 150.0, WARM, 0.95 + 0.12 * sin(sc.t * 9.0))
		elif x[4] != null:
			v.add_light(x[1] + Vector2(0, 34), gz + 46.0, 190.0, x[4], 1.25 if dark else 0.6)
		elif "tent" in str(x[0]) and dark:
			v.add_light(x[1] + Vector2(0, 22), gz + 16.0, 80.0, WARM, 0.6)
	for p in lamps:
		if sc.visible_at(p, 90.0) and (lake == null or not lake.hole(p)):
			var gz: float = sc.ground_lift(p)
			v.put("vx_os_lamp" if after_it else "vx_bp_lamp_out", p, 0.0, 1.0 if after_it else 1.2, none, gz, p.y)
			if after_it:
				v.add_light(p + Vector2(8, 8), gz + 40.0, 130.0, WARM, 1.1 if dark else 0.1)     # (more is only white on snow by day)
	for b in boots:
		if sc.visible_at(b[0], 40.0):
			v.put("vx_bp_boots_%d" % b[2], b[0], b[1], 1.0, none, sc.ground_lift(b[0]), b[0].y)
	for x in herd:
		if sc.visible_at(x.p, 40.0):
			var on: bool = x.get("on", false)
			var nm := "vx_an_goat_w%d" % (int(float(x.walk) / 6.0) % 4) if on else "vx_an_goat_e" if after_it and fmod(sc.t + float(x.ph) * 3.0, 14.0) > 7.0 else "vx_an_goat"
			v.put(nm, x.p, float(x.a), float(x.k), none, sc.ground_lift(x.p), x.p.y)
	if own == "kraken" and after_it and sc.visible_at(crawler(), 140.0):
		var c := crawler()
		v.put("vx_os_crawler", c, 0.0 if haul < 1.0 else PI, 1.0, none, sc.ground_lift(c) + 0.5 * absf(sin(sc.t * 7.0)) * float(haul_wait <= 0.0 and state == "work"), c.y)
		v.add_light(c + Vector2(80.0 if haul < 1.0 else -80.0, 12), sc.ground_lift(c) + 18.0, 120.0, COLD, 1.0)
	if own == "spotted" and after_it:
		_draw_show(v)

## What they saw that night, small, over a table: the ray goes round, and its stars fall.
func _draw_show(v):
	var p := _spot(SHOW[0], SHOW[1])
	if not sc.visible_at(p, 160.0):
		return
	var gz: float = sc.ground_lift(p)
	v.put("vx_int_holo_globe_bare", p, 0.0, 1.3, Color(0, 0, 0, 1), gz, p.y)
	var a: float = sc.t * 0.5
	var q := p + Vector2(cos(a) * 30.0, sin(a) * 13.0)
	var up := gz + 62.0 + 7.0 * sin(sc.t * 0.9)
	v.put("vx_bp_show", q, a + PI * 0.5, 0.9, Color(0, 0, 0.18, 1), up, p.y + 2.0 + sin(a) * 2.0)
	for i in range(9):
		var k := fposmod(sc.t * 0.35 + i * 0.37, 1.0)
		v.put("vx_gb_toy_firefly", p + Vector2(38.0 * sin(i * 2.4 + 0.3), 14.0 * cos(i * 1.7)), 0.0, 1.1, Color(0, 0, 0.3, 1), lerpf(up, gz + 26.0, k * k), p.y + 3.0)
	v.add_light(p + Vector2(0, 30), gz + 50.0, 170.0, Color(0.5, 0.85, 1.0), 1.0 + 0.15 * sin(sc.t * 2.3))

func _shade_site():
	for x in props:
		if float((x[5] as Vector2).x) > 28.0:
			sc._shadow((x[1] as Vector2) + Vector2(6, 4), float(x[5].x) * 1.3, 0.6)
	for x in herd:
		sc._shadow(x.p, 11.0, 0.55)
	if own == "kraken" and after_it:
		sc._shadow(crawler(), 58.0, 0.65)
