extends RefCounted
## What is round the homes of the giants in space (g.dhomes), before and after
## you beat them. HOMES in haunts.gd says where each is, how you hear of it and
## what crowds say; the fight is galaxy/deep/; the place itself is a picture
## (deep_hunts.gd look()). This is the rest, all but the Moon worm's, which is
## in haunts.gd:
##
##   boats   who waits near by while it lives, and who comes once it is dead.
##           They keep their distance, fewer of them at night, and run when
##           there is shooting (haunts.gd fear). A row as in haunts.gd fleet():
##           [hull, how far off, where round it, how fast it goes round]
##   lane    ships that go through the place once it is safe: [hull, half as
##           long as their way, how wide it is, where on it, how fast]
##   drift() what floats there: the clue you can follow in from the belt, and
##           what is left afterwards
##   wrecks  hulls to cut up afterwards (hulks(), for salvage.gd)
##   lines   what they say when you hail them, before, in a fight and after
##
## Nothing here is saved. How to add one: docs/SYSTEMS.md, `haunts`.

const Energy := preload("res://src/art/energy.gd")
const COL := Color("#d9b48a")
const GOLD := Color(1.0, 0.80, 0.42)
const RED := Color(1.0, 0.26, 0.16)
const CYAN := Color(0.45, 0.92, 1.0)
const WARM := Color(1.0, 0.78, 0.48)
const MELT := Color(1.0, 0.50, 0.16)
const SEEN := 2300.0
## Hulls left there once it is dead: [model, from its middle, turned, name].
const WRECKS := {
	"grave": [["vx_wreck_medium", Vector2(-250, 150), 0.5, "The Marigold"], ["vx_wreck_medium", Vector2(40, 235), 2.2, "The Second Helping"], ["vx_wreck_medium", Vector2(275, 60), 3.9, "The Dear Prudence"], ["vx_wreck_medium", Vector2(-60, -120), 5.2, "The Early Riser"]],
	"squat": [["vx_wreck_large", Vector2(0, -20), -0.35, "Tasker's warship"]],
}
const FEW := [1, 2]               # boats that stay out at night, before and after
const OF := {
	"nebula": {"calls": "stuck hauler", "calls_after": "convoy's lead ship",
		"boats": [["mule", 455.0, 0.62, 0.0], ["packhorse", 640.0, 1.15, 0.0], ["lifeline", 760.0, 2.2, -0.006]],
		"later": [["lifeline", 520.0, 1.5, 0.006]], "way": -0.30,
		"lane": [["mule", 1050.0, 120.0, 0.0, 0.075], ["packhorse", 1050.0, 120.0, 1.3, 0.075], ["bullock", 1050.0, 120.0, 2.9, 0.075], ["dray", 1050.0, 120.0, 4.4, 0.075]],
		"before": ["Banks, Long Patience. We've food for a week and a hull with a rib through it.", "It comes up when the cloud goes bright. Count to three and be somewhere else.",
			"I've hauled for thirty years. I never once wondered what the bones in a place died of.", "Its lamps go out when you shoot them. My gunner found that out. Then it found my gunner's window."],
		"fight": ["It's awake! Everybody hold on to something!"],
		"after": ["Convoy to pilot, you're welcome to join the line. Mind the third rib, it's low.", "Half a day off the run. I'll be home on a weekday for once.", "We blow the horn when we pass the skull. I don't know who started it."],
		"later_who": {"who": "Teodor Banks", "from": "Hauler Long Patience, Borealis", "job": "pilot", "seed": 9210}},
	"ring": {"calls": "ice crew", "calls_after": "ice cutters",
		"boats": [["cutter", 610.0, 1.25, 0.0], ["skiff", 700.0, 1.85, 0.004]],
		"later": [["cutter", 330.0, 1.1, 0.0], ["cutter", 350.0, 1.95, 0.0], ["forge", 420.0, 1.5, 0.0], ["mule", 560.0, 0.8, 0.0]], "work": 3,
		"before": ["Sorlie. We've stopped cutting. You don't make noise next to that thing.", "It never stops. Four minutes, round again. My boy times it.", "Get in behind it and the wake pulls you along. A lump of ice taught me that, going past at that speed.",
			"When it's cold it's all ice, and nothing marks it. Wait until it glows."],
		"fight": ["It's coming round! Get back from the edge!"],
		"after": ["Never seen ice this clean. We'll be cutting it for years.", "My boy still times it. Four minutes, then he looks up. Nothing comes.", "There's a lump of the old tug in a block we cut. We're keeping that one."],
		"later_who": {"who": "Ragna Sorlie", "from": "Ice crew, Whiteout", "job": "puffer", "seed": 9225}},
	"storm": {"calls": "weather boat", "calls_after": "weather boat",
		"boats": [["seeker", 620.0, 1.0, 0.005], ["prospector", 740.0, 2.3, -0.004]],
		"later": [["seeker", 470.0, 1.35, 0.005]], "way": 0.10,
		"lane": [["mule", 1100.0, 36.0, 0.4, 0.085], ["dray", 1100.0, 36.0, 2.1, 0.085], ["packhorse", 1100.0, 36.0, 3.9, 0.085]],
		"before": ["Fair Warning. We log the wind here every hour. Every hour for sixty years it has said the same thing.", "The wall is thinnest in the south, where it flickers. That's where the buoy got in.",
			"It gets under you. The buoy's last picture was from above, and then the picture was all wing.", "Weather doesn't turn round to look at you. I've put that in the log."],
		"fight": ["All that lightning, and none of it's ours! Pull back!"],
		"after": ["Fair Warning. Winds light, no lightning, and I have nothing to write down. It's wonderful.", "Ships wave when they go through. I've started waving back.", "I rang my grandfather. He asked if I was sure. Then he asked who's going to fetch his buoys."],
		"later_who": {"who": "Imogen Quist", "from": "Weather boat Fair Warning, Quench", "job": "engineer", "seed": 9240}},
	"hole": {"calls": "relic order's boat", "calls_after": "relic order's boat",
		"boats": [["pilgrim", 800.0, 1.3, 0.003], ["pilgrim", 890.0, 2.0, 0.003]],
		"later": [["pilgrim", 680.0, 1.2, 0.004], ["pilgrim", 740.0, 1.9, 0.004], ["seeker", 820.0, 0.5, -0.004]],
		"before": ["Peace. Turn your engine down a little. We are listening.", "The lamps hold it up. When one goes dark, it sinks, and then it climbs again. We have watched for a year.", "Do not stop out there. Whatever stops, falls.",
			"Brother Amias went closer than he should. An arm came for his boat. It was quite gentle, until it wasn't."],
		"fight": ["Go home, all of you. This is not a day for watching."],
		"after": ["We have eleven pieces on the list. Each comes round once in the night, and we ring for it.", "So it was only an animal. I find that I'm not disappointed. An animal, and it lived there.", "The dark is still the dark, pilot. Don't go closer because it's quiet."],
		"later_who": {"who": "Sister Oriel", "from": "Relic order's boat, Null", "job": "kaftan", "seed": 9255}},
	"wound": {"calls": "miners' boat", "calls_after": "miners",
		"boats": [["mule", 690.0, 1.15, 0.0], ["lifeline", 760.0, 1.75, 0.004], ["skiff", 620.0, 2.4, 0.0]],
		"later": [["cutter", 268.0, 0.75, 0.0], ["cutter", 262.0, 2.55, 0.0], ["forge", 330.0, 1.65, 0.0], ["mule", 460.0, 0.35, 0.0], ["skiff", 520.0, 2.95, 0.0]], "work": 3,
		"before": ["Achterberg. Thirty people and a goat in a boat for twelve. Yes, that noise is the goat.", "It's drinking. I don't know a better word. There's fire going up through its arms, and the moon's going cold under our boots.", "Cut the arms before the light on top fills up. That's what I'd do. I'd do it from here, mind.",
			"When it's full, it lets go all at once. The safe place was right underneath. Don't ask how we know."],
		"fight": ["Stones! Stones coming off! Turn us round!"],
		"after": ["Back on shift. The melt set hard, and it's the best seam I've ever put a cutter in.", "We hung lamps in the crack where it stood. The goat won't go near it. Clever goat.", "No shaking for days now. The new ones think I made it up."],
		"later_who": {"who": "Gideon Achterberg", "from": "The diggings, Coldlamp", "job": "overalls", "seed": 9270}},
	"sun": {"calls": "sun watchers", "calls_after": "sun watchers",
		"boats": [["seeker", 700.0, 1.2, 0.003], ["prospector", 780.0, 1.9, 0.003]],
		"later": [["seeker", 560.0, 1.1, 0.004], ["pilgrim", 640.0, 1.75, 0.004], ["skiff", 600.0, 2.6, 0.004], ["lifeline", 720.0, 0.5, -0.003]],
		"before": ["Moen. Lamps off, please. It came for our heater on Thursday.", "Those panels are our shade. Go from one to the next. You cook in between, but not for long.", "There's no shade near the star but its own. Stay behind the wings, if you can stand to.",
			"It turned round once, and all four eyes were looking at us. I've drawn it. I don't like the drawing."],
		"fight": ["Engines off! Lamps off! Everything off!"],
		"after": ["We've taken the shutters down. The whole boat's gold inside.", "The blue ones came the same day. If you lie still they come and look at your lamps. It does no good to the science.", "Somebody asked me what we study out here. Today I said: being warm."],
		"later_who": {"who": "Halvard Moen", "from": "Sun watchers, Driftbone", "job": "puffer", "seed": 9310}},
	"grave": {"calls": "search boat", "calls_after": "search boat",
		"boats": [["lifeline", 720.0, 1.35, 0.004]],
		"later": [["lifeline", 560.0, 1.15, 0.003], ["scrapjaw", 640.0, 1.75, 0.0], ["mule", 700.0, 2.5, 0.0], ["pilgrim", 780.0, 0.45, 0.0]],
		"before": ["Any Word. I have fourteen names on my list, and one of them is my sister's ship.", "Watch the lights. Real ones move when the ship moves. Those only move when you do.", "It holds on to them, I think. The ones it catches. Put the lights out on its arms and it might let go.",
			"I won't go in. I want to. That's how it works, isn't it?"],
		"fight": ["Back! All of you, back! I'm not writing down another name today!"],
		"after": ["We read the list every evening, at the hour each one was due in.", "Take what you can use from the hulls. The families have said so. They'd rather it flew.", "My sister's ship was the third one out. Her lamp was still on. Hers, I mean. A real one."],
		"later_who": {"who": "Constance Adair", "from": "Search boat Any Word, Signal", "job": "officer", "seed": 9325}},
	"ram": {"calls": "buoy tender", "calls_after": "buoy tender",
		"boats": [["packhorse", 800.0, 1.3, 0.003]],
		"later": [["packhorse", 620.0, 1.2, 0.003], ["bullock", 720.0, 2.3, 0.0], ["skiff", 560.0, 1.8, 0.003], ["lifeline", 760.0, 0.4, 0.0]],
		"before": ["Horne. I keep the lamps. That's all we do now, my family. We keep the lamps.", "It comes with its head down and it doesn't turn. So be beside it, and give it the whole broadside.", "They put forty irons in it, my great-grandmother's fleet. It took the irons and the ropes and the fleet.",
			"Put a wreck between you and it. It never did learn about wrecks."],
		"fight": ["It's running! Get out from in front of it!"],
		"after": ["Eighteen ships and one animal. A lamp each.", "People come and tie things to the buoys. Ribbons. A spoon, once. I don't ask.", "I had a speech ready for the day somebody killed it. I've thrown it away. It was just very old, wasn't it?"],
		"later_who": {"who": "Dagny Horne", "from": "Buoy tender, Wakefall", "job": "poncho", "seed": 9340}},
	"squat": {"calls": "scrap tug", "calls_after": "scrap crew",
		"boats": [["scrapjaw", 740.0, 1.25, 0.0], ["cutter", 800.0, 1.75, 0.004]],
		"later": [["scrapjaw", 470.0, 1.1, 0.0], ["cutter", 430.0, 1.75, 0.0], ["mule", 560.0, 2.3, 0.0], ["dray", 640.0, 0.6, 0.0]],
		"before": ["Tasker. That's my ship in there. I've got the receipt. I don't want to go in with the receipt.", "She was facing the other way an hour ago. I took a picture. Here's the picture. See?", "Its front end's all claws. The soft bit's inside my warship, and it sticks out of the holes.",
			"Bring something big. It looked at my tug the way you'd look at a hat."],
		"fight": ["Not my tug! It's not even your size!"],
		"after": ["There's your half of nothing, pilot, and my half of a warship. Help yourself, I mean it.", "We found four old hulls at the back of that cave, one inside the other. It never threw anything away.", "I've put up a sign. NO PARKING. The lads think it's funny. I'm serious."],
		"later_who": {"who": "Wim Tasker", "from": "Scrap tug Finders Keepers, Lastshift", "job": "engineer", "seed": 9355}},
}

var g
var hailed := 0

func _init(game):
	g = game

func dead(key: String) -> bool:
	return g.haunts.beaten(key)

## You are where the hole in the Rift's sky is (background.gd).
func by_hole() -> bool:
	return int(g.S.current) == g.haunts.planet("hole") and not g.deep.inside()

# ----------------------------------------------------------------- the boats

func calls(key: String) -> String:
	return str(OF[key].calls_after if dead(key) else OF[key].calls)

func hail(key: String) -> bool:
	var row: Dictionary = OF[key]
	var l: Array = row.fight if g.haunts.fear > 0.3 else row.after if dead(key) else row.before
	var r: Dictionary = row.later_who if dead(key) else g.haunts.HOMES[key].radio
	g.comms.say(str(r.who), str(r.from), str(l[hailed % l.size()]), COL, false, true, "", g.haunts._face(r))
	hailed += 1
	return true

## Who is out there now, as haunts.gd boats().
func boats(key: String) -> Array:
	var row: Dictionary = OF[key]
	if g.haunts.fear >= 1.0:
		return []
	var done := dead(key)
	var out: Array = g.haunts.fleet(key, row.later if done else row.boats, FEW[int(done)])
	for i in range(out.size()):
		out[i].work = out[i].work and i < int(row.get("work", 0))
	if done and row.has("lane") and g.haunts.fear < 0.3:
		out = _lane(key) + out
	return out

## Ships on their way through and back again.
func _lane(key: String) -> Array:
	var out: Array = []
	var along := Vector2.from_angle(float(OF[key].way))
	var over := along.orthogonal()
	for q in OF[key].lane:
		var a := float(q[3]) + float(q[4]) * float(g.time)
		var way := along * -sin(a) * float(q[1]) + over * cos(a) * float(q[2])
		out.append({"m": "vx_ship_" + str(q[0]), "p": g.haunts.spot(key) + along * cos(a) * float(q[1]) + over * sin(a) * float(q[2]), "a": way.angle(), "sc": 0.72, "work": false, "on": true})
	return out

# --------------------------------------------------------- what drifts there

## [model, from its middle, turned, size, its light (or none), how strong].
func drift(key: String) -> Array:
	var out: Array = []
	var home: Vector2 = g.haunts.spot(key)
	var ring: Dictionary = g.rocks.ring(g.haunts.planet(key))
	var in_: Vector2 = ((ring.c as Vector2) - home).normalized()      # towards the belt
	var side := in_.orthogonal()
	var gone := dead(key)
	match key:
		"nebula":                                     # what the haulers lost, back along the way they came
			for i in range(0 if gone else 9):
				var p := in_ * (440.0 + i * 135.0) + side * sin(i * 1.9) * 130.0
				out.append(["vx_junk_container" if i % 3 != 2 else "vx_junk_bit_%d" % (i % 6), p, i * 1.3, 1.0] + ([RED, 0.7] if i % 3 == 0 else []))
			for i in range(6 if gone else 0):         # lamps along the road through
				var along := Vector2.from_angle(float(OF.nebula.way))
				out.append(["vx_hm_buoy_ok", along * (-900.0 + i * 360.0) + along.orthogonal() * (190.0 if i % 2 == 0 else -190.0), 0.0, 1.0, WARM, 1.5])
		"ring":                                       # ice it threw out, and the tug that went to look
			for i in range(16 if gone else 13):
				var p := in_ * (470.0 + i * (28.0 if gone else 88.0)) + side * sin(i * 2.3) * (330.0 if gone else 170.0)
				out.append(["vx_dp_eel_berg_%d" % (i % 6) if i % 4 == 0 else "vx_dp_eel_chip_%d" % (i % 3), p, i * 1.1, 0.42 if i % 4 == 0 else 1.0])
			for i in range(0 if gone else 4):
				out.append(["vx_junk_" + ["engine", "plate_a", "truss", "bit_2"][i], in_ * (560.0 + i * 210.0) + side * sin(i * 1.7 + 0.6) * 110.0, i * 0.9, 1.2, RED, 0.9 - i * 0.18])
		"storm":                                      # the weather service's buoys, one a decade
			for i in range(4 if gone else 7):
				var lit := not gone and i > 1
				out.append(["vx_junk_sat_weather_" + ("on" if lit or gone else "off"), in_ * (470.0 + i * 190.0) + side * sin(i * 1.4) * 90.0, i * 0.8, 1.0] + ([CYAN if not gone else WARM, 0.8] if lit or gone else []))
			for i in range(6 if gone else 0):
				var along := Vector2.from_angle(float(OF.storm.way))
				out.append(["vx_hm_buoy_ok", along * (-950.0 + i * 380.0) + along.orthogonal() * (120.0 if i % 2 == 0 else -120.0), 0.0, 1.0, WARM, 1.5])
		"hole":                                       # stones on their way down, and afterwards its shell
			for i in range(0 if gone else 12):
				out.append(["vx_dp_naut_world_%d" % (i % 3), in_ * (520.0 + i * 90.0) + side * sin(i * 1.8) * 170.0, i * 1.7, 0.24 + 0.16 * absf(sin(i * 2.6))])
			for i in range(11 if gone else 0):
				var a := i * TAU / 11.0 + 0.12 * sin(i * 5.0) + float(g.time) * 0.05
				var far := 330.0 + 60.0 * sin(i * 2.9)
				# (as the fire round it lies: flat, leaning a little)
				var p := (Vector2(cos(a), sin(a) * 0.44) * far).rotated(0.22)
				out.append(["vx_dp_naut_chip_%d" % (i % 3) if i % 3 != 0 else "vx_dp_naut_shell_%d" % (1 + i % 4), Vector2(p.x, p.y / g.tilt_sy()), a * 3.0 + i, 0.9 if i % 3 != 0 else 0.55])
		"wound":                                      # what came off the moon, and what they left behind
			for i in range(0 if gone else 13):
				var p := in_ * (330.0 + i * 92.0) + side * sin(i * 2.1) * (90.0 + i * 9.0)
				out.append(["vx_dp_drinker_slab_%d" % (i % 3), p, i * 1.4, 0.85 - 0.45 * absf(sin(i * 1.9))] + ([MELT, 0.8 - i * 0.05] if i < 8 else []))
			for i in range(0 if gone else 3):
				out.append(["vx_junk_" + ["truss", "container", "tank"][i], in_ * (480.0 + i * 260.0) + side * (150.0 - i * 120.0), i * 1.2, 1.0])
			for i in range(5 if gone else 0):
				out.append(["vx_int_crates", Vector2(285.0 + (i % 2) * 44.0, -40.0 + i * 32.0), 0.3 * i, 1.0])
		"sun":                                        # the watchers' shades, one after the other, to fly between
			for i in range(3 if gone else 7):
				out.append(["vx_junk_panel" if i % 2 == 0 else "vx_junk_sat_power", in_ * (500.0 + i * 170.0) + side * sin(i * 1.6) * 110.0, in_.angle() + PI * 0.5, 1.5, GOLD, 0.9 - i * 0.08])
		"grave":                                      # what is left of ships that were nearly past it
			for i in range(4 if gone else 11):
				out.append(["vx_junk_" + ["plate_a", "hab", "bit_1", "container", "truss", "bit_3", "plate_b", "tank", "bit_4", "container", "arc"][i], in_ * (470.0 + i * 110.0) + side * sin(i * 2.2) * 190.0, i * 0.9, 1.2])
			for i in range(9 if gone else 0):         # a lamp for each ship nobody has found
				out.append(["vx_hm_buoy_ok", Vector2.from_angle(0.5 + i * 0.27) * 520.0, 0.0, 0.9, WARM, 1.4])
		"ram":                                        # the whalers' buoys: two lines of them in, and afterwards all round
			for i in range(0 if gone else 12):
				out.append(["vx_dp_ram_float", in_ * (470.0 + (i / 2) * 190.0) + side * (150.0 if i % 2 == 0 else -150.0), i * 0.7, 1.0, WARM, 1.5])
			for i in range(0 if gone else 6):
				out.append(["vx_dp_ram_bit_%d" % (i % 2), in_ * (560.0 + i * 190.0) + side * sin(i * 2.6) * 80.0, i * 1.2, 1.0])
			for i in range(19 if gone else 0):
				out.append(["vx_dp_ram_float", Vector2.from_angle(i * TAU / 19.0 + 0.1) * (500.0 + 26.0 * sin(i * 2.4)), i * 0.7, 1.0, WARM, 1.9])
		"squat":                                      # a tow chain, and all that it has outgrown
			for i in range(0 if gone else 10):
				out.append(["vx_dp_squat_bit_%d" % (i % 3) if i % 3 != 1 else "vx_junk_plate_%s" % ("a" if i % 2 == 0 else "b"), in_ * (500.0 + i * 115.0) + side * sin(i * 1.8) * 150.0, i * 1.3, 1.1] + ([MELT, 0.7] if i % 4 == 0 else []))
			for i in range(5 if gone else 0):
				out.append(["vx_int_crates" if i % 2 == 0 else "vx_junk_container", Vector2(330.0 + (i % 2) * 60.0, 60.0 + i * 42.0), 0.4 * i, 1.0])
	return out

# --------------------------------------------- hulls you can cut up afterwards

## The wrecks left at a home round planet wi, for salvage.gd hulks(): there
## once, like any derelict in deep space, and gone for good once stripped.
func hulks(wi: int) -> Array:
	var out: Array = []
	for key in WRECKS:
		if g.haunts.planet(key) == wi and dead(key):
			var list: Array = WRECKS[key]
			for i in range(list.size()):
				var q: Array = list[i]
				out.append({"id": "deep:home:%s:%d" % [key, i], "p": g.haunts.spot(key) + (q[1] as Vector2), "a": float(q[2]), "model": str(q[0]), "name": str(q[3]), "deep": true, "sig": ""})
	return out

## The model of one of those, by its id.
static func model_of(id: String) -> String:
	return str(WRECKS[id.get_slice(":", 2)][int(id.get_slice(":", 3))][0])

func draw_voxel(v, key: String):
	var at: Vector2 = g.haunts.spot(key)
	if not g.drawer.visible(at, SEEN):
		return
	var none := Color(0, 0, 0, 1)
	var i := 0
	for x in drift(key):
		i += 1
		var p: Vector2 = at + (x[1] as Vector2) + Vector2(sin(g.time * 0.23 + i * 1.9), cos(g.time * 0.19 + i)) * 5.0
		if not g.drawer.visible(p, 140.0) or not v.has_sprite(x[0]):
			continue
		if str(x[0]).begins_with("vx_hm_buoy") or x[0] == "vx_dp_ram_float":
			Energy.orb(v, p, 7.0, v.energy(x[4]), float(g.time) + i * 1.7, 26.0, p.y + 1.0)
		v.put(x[0], p, float(x[2]) + 0.07 * sin(g.time * 0.13 + i), float(x[3]), none, 0.0, p.y)
		if x.size() > 4:
			v.add_light(p + Vector2(0, 14), 18.0, 95.0, x[4], float(x[5]) * (0.9 + 0.1 * sin(g.time * 5.0 + i)))
	_lamps(v, key, at)
	g.haunts.draw_fleet(v, key, boats(key))

## The leviathan's own lamps, seen through the cloud it swims under: a row of
## them going round, on the picture of the place (deep_hunts.gd look()).
func lamps_under() -> Node2D:
	var n := Node2D.new()
	var soft := GradientTexture2D.new()
	soft.width = 24
	soft.height = 24
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	soft.gradient.colors = PackedColorArray([Color(1.0, 0.93, 0.70), Color(1.0, 0.72, 0.30, 0.55), Color(1.0, 0.55, 0.15, 0.0)])
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.material = CanvasItemMaterial.new()
	n.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	n.draw.connect(func():
		for i in range(11):
			var a := float(g.time) * 0.16 - i * 0.13
			var p := Vector2(cos(a) * (178.0 + 14.0 * sin(a * 3.0)), 34.0 + sin(a) * 92.0)
			var q := (44.0 - 2.4 * i) * (0.92 + 0.08 * sin(g.time * 2.0 + i))
			n.draw_texture_rect(soft, Rect2(p - Vector2(q, q) * 0.5, Vector2(q, q)), false, Color(1, 1, 1, 0.95 - i * 0.05)))
	return n

## Lights that belong to the place: the false running lights on the Ship
## eater's arms, and the miners' in the crack once the Moon drinker is dead.
func _lamps(v, key: String, at: Vector2):
	if key == "grave" and not dead(key):        # what everybody takes for ships
		for i in range(5):
			var p := at + Vector2(-300.0 + i * 150.0, 170.0 * sin(i * 2.1)) + Vector2(sin(g.time * 0.21 + i), cos(g.time * 0.17 + i * 2.0)) * 22.0
			if fmod(g.time * 0.55 + i * 0.37, 1.0) < 0.55:
				Energy.orb(v, p, 6.0, v.energy(RED), float(g.time) + i, 18.0, p.y)
				Energy.orb(v, p + Vector2(64, 10), 5.0, v.energy(Color(0.95, 0.97, 1.0)), float(g.time) + i, 18.0, p.y)
	elif key == "wound" and dead(key):
		for i in range(6):
			var p := at + Vector2(-62.0 + i * 25.0, -92.0 + 16.0 * sin(i * 1.3))
			Energy.orb(v, p, 3.6, v.energy(WARM), float(g.time) + i * 1.7, 4.0, p.y)
			v.add_light(p, 12.0, 70.0, WARM, 0.9)
