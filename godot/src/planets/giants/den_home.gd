extends "res://src/planets/giants/old_stand.gd"
## Where seven of the giants live (careers/haunts.gd; den_floor.gd has the ground of the first
## four, the others keep the one they always had): the hunt as it is everywhere, on ground somebody
## needs, with people beside it. The people
## and their day are old_stand.gd's; ROWS says who they are and what stands there.
##   worm     Shale. Herders whose goats won't set foot on the sand, and a row of empty boots out on
##            it. After: the herd crosses, drills run on the dunes and the camp has grown
##   kraken   Hoarfrost. An ice road whose dead lamps stop at a round hole. After: the lamps are lit
##            all the way over, and the crawler drives again
##   stone    Redmarch. Riggers beside two rigs pressed flat. After: two new rigs run, lit at night
##   spotted  Lyceum. An observatory that has shut its dome because the stars moved. After: it is
##            open, and shows your fight to whoever comes
##   hill     Waymark. A road crew whose straight road now runs up against a hill no map has (it sleeps there: hillback.gd), and
##            round it. After: it runs straight, a lorry drives it, and herders have settled there
##   crab     Emberlode. Surveyors with a volcano that is somewhere else each time (_lay()), and a
##            flag wherever it stood. After: its cold shell is a landmark, and they map it
##   stag     Lattice. Rangers with no herds left to count. Its trees are scored high up, and by night
##            lights go about between them. After: the herds are back
## `props`: [model, where on the field, turned, how big, half its foot, light]. `jobs`: [what
## (job_chores.gd, old_stand.gd _own), where, looking where, haul: to where]; the first is the boss's.
## A prop whose foot is [0, 0] stops nobody, and is gone when the beast comes over it.
## `herd` (after): what grazes there, its way round, where it sleeps. `drive`: what goes up and down the road.

const WARM := Color(1.0, 0.72, 0.34)
const COLD := Color(0.72, 0.88, 1.0)
const Crab := preload("res://src/planets/giants/crab_body.gd")
const Energy := preload("res://src/art/energy.gd")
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
			"jobs": [["watch", [0.430, 0.905], [0.472, 0.885]], ["sit", [0.446, 0.953], [0.472, 0.88]], ["sit", [0.459, 0.953], [0.472, 0.88]], ["sit", [0.492, 0.953], [0.472, 0.88]], ["watch", [0.442, 0.715], [0.60, 0.2]], ["talk", [0.515, 0.92], [0.472, 0.89]]]}},
	"hill": {"place": "The Long Bend", "boss": {"name": "Hester Pruett", "job": "overalls", "seed": 3371}, "hand": "Road hand", "jobs": ["dockhand", "flannel"], "load": "vx_wd_bags",
		"herd": {"m": "woolback", "n": 11, "wide": [38, 34], "home": [0.60, 0.90], "way": [[0.690, 0.22], [0.755, 0.21], [0.770, 0.32], [0.700, 0.33]]},
		"drive": {"m": "vx_ob_roadtruck_0", "y": 0.43, "turn": PI},
		"before": {"roads": [[[-0.02, 0.43], [0.64, 0.43]], [[0.80, 0.43], [1.02, 0.43]], [[0.57, 0.43], [0.60, 0.46], [0.635, 0.59], [0.665, 0.635], [0.775, 0.635], [0.805, 0.59], [0.84, 0.46], [0.87, 0.43]]],
			"props": [["vx_wd_tent", 0.375, 0.900, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.895, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_st_cart", 0.335, 0.950, 0.0, 1.0, [26, 12], null], ["vx_ob_roadtruck_0", 0.270, 0.905, 0.0, 1.0, [92, 18], null],
				["vx_dh_bend", 0.545, 0.375, 0.0, 1.3, [0, 0], null], ["vx_dh_bend", 0.895, 0.375, 0.0, 1.3, [0, 0], null], ["vx_os_keepout", 0.628, 0.435, 0.0, 0.6, [0, 0], null], ["vx_os_keepout", 0.812, 0.435, 0.0, 0.6, [0, 0], null]],
			"jobs": [["watch", [0.410, 0.885], [0.72, 0.45]], ["chop", [0.352, 0.968], [0.338, 0.952]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"roads": [[[-0.02, 0.43], [1.02, 0.43]]],
			"props": [["vx_om_woolshed", 0.325, 0.885, 0.0, 1.0, [92, 32], WARM], ["vx_st_home_0", 0.460, 0.890, 0.0, 1.0, [50, 22], WARM], ["vx_st_home_1", 0.215, 0.905, 0.0, 1.0, [50, 22], WARM], ["vx_st_home_0", 0.700, 0.900, 0.0, 1.0, [50, 22], WARM], FIRE, SIT,
				["vx_st_well", 0.272, 0.955, 0.0, 1.0, [16, 10], null], ["vx_ob_woolbale_0", 0.378, 0.935, 0.0, 1.0, [22, 10], null], ["vx_st_line", 0.655, 0.945, 0.0, 1.0, [24, 4], null], ["vx_dh_straight", 0.545, 0.375, 0.0, 1.3, [7, 3], null], ["vx_dh_straight", 0.895, 0.375, 0.0, 1.3, [7, 3], null], ["vx_ob_trough", 0.655, 0.35, 0.0, 1.0, [20, 7], null]],
			"jobs": [["watch", [0.435, 0.945], [0.50, 0.4]], ["watch", [0.640, 0.30], [0.72, 0.28]], ["haul", [0.365, 0.955], [0.4, 0.8], [0.43, 0.50]], ["chop", [0.690, 0.945], [0.700, 0.91]], ["talk", [0.255, 0.965], [0.272, 0.96]], ["sit", [0.410, 0.953], [0.416, 0.91]]]}},
	"crab": {"place": "The Last Survey", "boss": {"name": "Rufus Amblin", "job": "poncho", "seed": 7046}, "hand": "Surveyor", "jobs": ["engineer", "overalls"], "load": "vx_act_slate",
		"before": {"props": [["vx_wd_tent", 0.375, 0.895, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.890, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dh_map", 0.337, 0.925, 0.0, 1.35, [26, 6], WARM], ["vx_at_telescope", 0.474, 0.925, 0.0, 1.0, [8, 6], null], ["vx_dec_crates", 0.300, 0.945, 0.4, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.460, 0.932], [0.50, 0.3]], ["watch", [0.337, 0.958], [0.337, 0.92]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"props": [["vx_wd_tent", 0.375, 0.895, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.890, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.290, 0.890, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dh_map", 0.337, 0.925, 0.0, 1.35, [26, 6], WARM], ["vx_dec_crates", 0.255, 0.945, 0.4, 1.0, [12, 8], null],
				["vx_dh_flag", 0.440, 0.535, 0.0, 1.2, [4, 3], null], ["vx_dh_flag", 0.562, 0.555, 0.0, 1.2, [4, 3], null], ["vx_dh_flag", 0.560, 0.690, 0.0, 1.2, [4, 3], null], ["vx_dh_flag", 0.436, 0.690, 0.0, 1.2, [4, 3], null],
				["vx_pr_floodlight", 0.415, 0.60, 0.0, 1.3, [6, 5], WARM], ["vx_pr_floodlight", 0.585, 0.62, 0.0, 1.3, [6, 5], WARM], ["vx_at_telescope", 0.575, 0.735, 0.0, 1.0, [8, 6], null], ["vx_bp_bench", 0.500, 0.775, 0.0, 1.0, [26, 6], null]],
			"jobs": [["watch", [0.470, 0.735], [0.50, 0.62]], ["chop", [0.545, 0.680], [0.52, 0.64]], ["watch", [0.563, 0.735], [0.50, 0.62]], ["sit", [0.500, 0.772], [0.50, 0.62]], ["haul", [0.450, 0.700], [0.4, 0.8], [0.350, 0.955]], ["watch", [0.325, 0.958], [0.337, 0.92]]]}},
	"stag": {"place": "The Tally Meadow", "boss": {"name": "Yara Sundholm", "job": "poncho", "seed": 1825}, "hand": "Ranger", "jobs": ["flannel", "overalls"], "load": "vx_wd_bags",
		"herd": {"m": "antler", "n": 14, "wide": [46, 44], "home": [0.70, 0.62], "way": [[0.50, 0.56], [0.74, 0.60], [0.79, 0.30], [0.50, 0.20], [0.25, 0.24], [0.24, 0.60]]},
		"before": {"props": [["vx_wd_tent", 0.375, 0.895, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.890, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dh_tally_0", 0.337, 0.925, 0.0, 1.35, [24, 6], WARM], ["vx_at_telescope", 0.474, 0.925, 0.0, 1.0, [8, 6], null]],
			"jobs": [["watch", [0.460, 0.932], [0.50, 0.3]], ["watch", [0.337, 0.958], [0.337, 0.92]], ["sit", [0.410, 0.953], [0.416, 0.91]]]},
		"after": {"props": [["vx_wd_tent", 0.375, 0.895, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.445, 0.890, 0.0, 1.25, [32, 14], null], ["vx_wd_tent", 0.290, 0.890, 0.0, 1.25, [32, 14], null], FIRE, SIT, ["vx_dh_tally_1", 0.337, 0.925, 0.0, 1.35, [24, 6], WARM], ["vx_at_telescope", 0.474, 0.925, 0.0, 1.0, [8, 6], null], ["vx_bp_bench", 0.560, 0.845, 0.0, 1.0, [26, 6], null], ["vx_dec_crates", 0.255, 0.945, 0.4, 1.0, [12, 8], null]],
			"jobs": [["watch", [0.460, 0.932], [0.52, 0.5]], ["watch", [0.337, 0.958], [0.337, 0.92]], ["sit", [0.553, 0.842], [0.56, 0.6]], ["sit", [0.567, 0.842], [0.56, 0.6]], ["watch", [0.420, 0.80], [0.50, 0.5]], ["sit", [0.410, 0.953], [0.416, 0.91]]]}}}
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
			"after": ["Best seat's on the left log. You can see its tail come round.", "They clap at the end. For the ray too, a little.", "I drew the new chart. It's got nine fewer stars and one very big footnote."], "night": ["Shh. She's got something in the glass."]}},
	"hill": {"crull": {
			"before": ["Pruett. I built this road, and I built it straight. Go and look at it now.", "I came back from a week off and there was a hill on it. My crew had gone round. Very neat work, too.", "It isn't on the map. I drew the map.",
				"There's a cart of mine under there. You can hear the bell on it when the hill breathes. Did I say breathes?", "If it gets up, get a standing rock between you. It doesn't turn well, for a hill."],
			"awake": ["It's getting up! The hill's getting up!", "Off the road! Off the road!"], "dead": ["So it had legs. All that time I was arguing with a thing with legs.", "Is my cart all right? No. No, I didn't think so."],
			"after": ["Dead straight, end to end. I walk it on Sundays, just to look.", "The herders asked if they could stop here a night. That was a while ago. Now they've got a wool shed.", "Best grass on Waymark, where it used to lie. Nothing had grown on that patch but hill."],
			"night": ["Lamps lit, flock in, road straight. Goodnight."]},
		"crew": {"before": ["We were told to go round it, so we went round it. Nobody told us to ask.", "I put my tea down on it once. It moved the tea.", "Grass on top, trees on top. You'd have built round it too."],
			"awake": ["I had lunch on that!", "Run! Not that way, that's its front!"], "dead": ["Do we have to put the bend back now?", "There's a tree on its back I'd got quite fond of."],
			"after": ["Mind the lorry. It hasn't had to slow down here before, and it likes it.", "They're good neighbours, woolbacks. They don't get up and walk off with the road.", "You're the one who moved the hill? Sit down. Have some cheese."], "night": ["Somebody has to stay up with the flock. It's never the flock."]}},
	"crab": {"crull": {
			"before": ["Amblin, planetary survey. This is our ninth map of one lake, and it's as wrong as the first eight.", "There's a small volcano out there. Every time we come back it's in another place. Each flag is somewhere it was.",
				"Volcanoes don't move. I've said that to head office nine times, and I'm beginning to hear how it sounds.", "Yesterday it had eyes. I haven't put that on the map.", "If it opens at the top, that's when to shoot. That's not a survey term. That's just how I feel about it."],
			"awake": ["It's on the move! Somebody write down the time!", "Leave the flags! Leave the flags!"], "dead": ["It's stopped. It has finally stopped. Quick, somebody measure it.", "I'm putting that on the map in ink."],
			"after": ["That's its shell. We dragged it clear before it sank. It took four days, and every winch we had.", "Finished the map. The volcano is a landmark now. It's the only thing here that holds still.", "Ships steer by it. You can see it before you can see the lake."],
			"night": ["We leave the lamps on it. People like to know where it is."]},
		"crew": {"before": ["I've moved that flag four times. I'm paid by the flag, so I don't complain.", "It was over there on Monday. I had my back to it for one minute.", "Go on, ask me where the volcano is. Everybody does."],
			"awake": ["It's got legs! I want that in the report!", "Behind the columns!"], "dead": ["Nine maps. All of them were right.", "It's still warm. Don't lean on it."],
			"after": ["It's cold right through. You can put your ear to it and hear the lake.", "We've had two weddings here. I don't know why. People like it.", "I chip a bit off for the school. They've got a shelf of it."], "night": ["Same place as this morning. I still check."]}},
	"stag": {"crull": {
			"before": ["Sundholm. I count the herds on Lattice. Look at the board. That's this season's number.", "There were four hundred head in this meadow. Something drove them off, and it wasn't us.",
				"Look up, at the trees. Those cuts are twice as high as I can reach. An antler did that.", "Keep a tree behind you, and be somewhere else when it comes. It can't pull out of an old one at once.", "It's lovely, isn't it? That's the worst of it. I could watch it all night, if it didn't watch back."],
			"awake": ["Get to a tree! A big one!", "Its lights are up! It's going to run!"], "dead": ["I don't know if I should be glad. Give me a minute.", "Listen. No, listen. There's something calling, over the ridge."],
			"after": ["They came over the ridge the next evening. The young ones first, which you never see.", "Two hundred and nine this morning. I had to get a bigger piece of chalk.", "Walk slowly and they'll let you quite near. Not all the way. Quite near."],
			"night": ["They lie down in the flowers at night. Mind your feet."]},
		"crew": {"before": ["At night there are lights between those trees. Two and two. I don't go and look any more.", "I walked out to one of the lights once. It went out, and then I heard it breathe.", "Zero again. I could do this job from home."],
			"awake": ["Don't run in the open! Don't run!", "Where did the light go?"], "dead": ["It's still shining, a little.", "The flowers have closed, all round it. I've never seen that."],
			"after": ["That one's called Biscuit. That one's Biscuit too. I ran out of names.", "I lost count at sixty. It was wonderful.", "The cuts in the trees are growing over. You can hardly find them now."], "night": ["Counting them asleep is cheating, she says. It's a lot easier."]}}}
const HERD := 13
const HERD_WAY := [[0.36, 0.70], [0.42, 0.56], [0.58, 0.44], [0.86, 0.46], [0.85, 0.70], [0.62, 0.73]]      # clear of the drills
const LAMP_STEP := 150.0
const ROAD_Y := 0.60                # the ice road, across the field
const SHELL := [0.5, 0.60]          # where the crab's shell lies
const BEDS := [0.36, 0.43, 0.50, 0.57, 0.64]      # where in the lava it may be today
const STOOD := [0.33, 0.45, 0.56, 0.67]           # ... and where the surveyors saw it before
const TIPS := [Vector3(12, 0, 3.4), Vector3(25, 7, 3.0), Vector3(37, 19, 2.4), Vector3(43, 34, 1.9)]      # lights by night: out, up, how big
const SHOW := [0.472, 0.885]        # where the observatory shows your fight

var key := ""                      # whose home: a row of ROWS
var row: Dictionary
var herd: Array = []               # {p, a, ph, walk}
var boots: Array = []
var haul := 0.0                    # how far round its way the herd is
var road_k := 0.0                  # how far along the road the crawler is, 0..2 (there and back)
var haul_wait := 0.0

func _init(scene, at: Node):
	key = str(scene.contract.hunt.home)
	row = ROWS[key]
	homely = true
	yard = 0
	place = str(row.place)
	boss = row.boss
	hand = str(row.hand)
	says = SAYS[key]
	load_of = str(row.load)
	super(scene, at)
	stores = "the camp's"
	if key == "stag" and not after_it:
		bark = "vx_dh_scored_%d"

## Rows of the field, in tiles, where nothing grows (surface.gd asks before the ground is made).
static func clear(terms: Dictionary) -> Array:
	var x: Dictionary = ROWS[str(terms.home)]
	return (x.after if bool(terms.get("after", false)) else x.before).props.filter(func(r): return float(r[5][0]) > 0.0).map(func(r):
		var at := Vector2(r[1] * 100.0, r[2] * 40.0)
		var half := Vector2(r[5][0], r[5][1]) / T + Vector2(1.0, 0.8)
		return Rect2i(Vector2i((at - half).floor()), Vector2i((half * 2.0).ceil())))

## The roads across it: lines of places on the field.
static func roads(terms: Dictionary) -> Array:
	var x: Dictionary = ROWS[str(terms.home)]
	return (x.after if bool(terms.get("after", false)) else x.before).get("roads", [])

## The crab lies somewhere else each time you come, and each time it has beaten you.
func _lay():
	super()
	if key == "crab" and not after_it:
		lair.x = _spot(BEDS[posmod(hash(str(sc.contract.id)) + int(terms.get("tries", 0)), BEDS.size())], 0.0).x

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
		if half.x > 0.0:
			sc.solids.append(Rect2(p - half, half * 2.0))
	if den_free():
		_fell(func(q: Vector2) -> bool: return props.any(func(x): return ((q - (x[1] as Vector2)) / ((x[5] as Vector2) + Vector2(50, 44))).length() < 1.0) or _by_road(q))
	sc.map.lamps.append(_spot(FIRE[1], FIRE[2]))
	match key:
		"hill", "stag":
			if after_it:
				_herd_of(row.herd)
			if key == "hill" and after_it:
				for i in range(9):
					var q := _spot(0.06 + 0.11 * i, 0.375)
					if crag(q, 24.0).is_empty():
						lamps.append(q)
						sc.solids.append(Rect2(q - Vector2(4, 3), Vector2(8, 6)))
		"crab":
			if after_it:
				var at := _spot(SHELL[0], SHELL[1])
				sc.solids.append(Rect2(at - Vector2(100, 62), Vector2(200, 116)))
			else:
				for x in STOOD:                        # as near the lava as it is safe to stand
					var q := _spot(x, 0.36)
					while lake_like(q) and q.y < _spot(0, 0.60).y:
						q.y += 8.0
					props.append(["vx_dh_flag", q + Vector2(0, 14), 0.0, 1.2, null, Vector2.ZERO])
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
	chores.dog_at(_spot(0.448, 0.945) if key != "spotted" else _spot(0.432, 0.955))

func _refuge(i: int) -> Vector2:
	var by: Array = props.filter(func(x): return str(x[0]) == "vx_os_crawler" or float((x[5] as Vector2).x) >= 30.0)
	return (by[0][1] as Vector2) + Vector2(-44 + i * 22, float(by[0][5].y) + 12.0 + 5.0 * (i % 2)) if not by.is_empty() else camp

func _bunk(i: int) -> Vector2:
	var tents: Array = props.filter(func(x): return "tent" in str(x[0]) or "observatory" in str(x[0]) or "st_home" in str(x[0]))
	var x: Array = tents[i % tents.size()]
	return (x[1] as Vector2) + Vector2(0, float(x[5].y) + 9.0)

func _post(at_night: bool) -> Vector2:
	return _spot(0.436, 0.935) if at_night else _bunk(0) + Vector2(30, 0)

func _bark() -> Vector2:
	return _spot(0.46, 0.85)

func rain() -> float:
	if after_it:
		return 0.5 if key == "stone" else -1.0
	return super()

## It always rains on the Pressing Ground, and nobody stops for that.
func _wants() -> String:
	var x := super()
	if x != "storm" or key != "stone":
		return x
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "work"

func _job(a: Dictionary, i: int):
	var j: Array = _now().jobs[mini(i, (_now().jobs as Array).size() - 1)]
	chores.give(a, str(j[0]), _spot(j[1][0], j[1][1]), _spot(j[2][0], j[2][1]), _spot(j[3][0], j[3][1]) if j.size() > 3 else Vector2.INF)

func walk(a: Dictionary, to: Vector2, pace: float, dt: float, _quiet := false) -> bool:
	return _pace(a, to, pace, dt)

func covered(p: Vector2) -> bool:
	return own != "" and super(p) or props.any(func(x): return ((p - (x[1] as Vector2)) / ((x[5] as Vector2) + Vector2(12, 12))).length() < 1.2)

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	if not herd.is_empty():
		_graze(dt)
	if after_it and (key == "kraken" or row.has("drive")):
		_drive(dt)
	if awake():
		_run_over()

func den_free() -> bool:
	return own == ""

func _by_road(q: Vector2) -> bool:
	for l in _now().get("roads", []):
		for i in range(l.size() - 1):
			if Geometry2D.get_closest_point_to_segment(q, _spot(l[i][0], l[i][1]), _spot(l[i + 1][0], l[i + 1][1])).distance_to(q) < 70.0:
				return true
	return false

## Is q in the lava, or where it comes to when it rises? (The lake itself is made after this.)
func lake_like(q: Vector2) -> bool:
	return ((q - _spot(0.5, 0.235)) / (field.size * Vector2(0.285, 0.225) + Vector2(80, 80))).length() < 1.0

## What the beast comes over isn't there any more: signs, flags, a barrier.
func _run_over():
	for x in props.duplicate():
		if x[5] == Vector2.ZERO and (beast.p as Vector2).distance_to(x[1]) < 105.0:
			props.erase(x)
			stones_fly(x[1], 5)

## A herd at rest, or on its way already if it is day.
func _herd_of(d: Dictionary):
	for i in range(int(d.n)):
		var young: bool = i % 4 == 3
		var q := _spot(d.home[0], d.home[1]) + Vector2(-44 + 44 * (i % 5) + rng.randf_range(-9, 9), 40 * (i / 5) + rng.randf_range(-7, 7))
		herd.append({"p": q, "home": q, "a": rng.randf() * TAU, "ph": rng.randf() * 9.0, "walk": 0.0, "k": rng.randf_range(0.62, 0.72) if young else rng.randf_range(0.95, 1.08),
			"off": Vector2(-float(d.wide[0]) * (i / 3) + rng.randf_range(-14, 14), float(d.wide[1]) * (i % 3 - 1) + rng.randf_range(-9, 9))})
	if _wants() == "work":
		haul = 0.4
		for x in herd:
			x.p = _lead() + x.off

func _way() -> Array:
	return row.herd.way if row.has("herd") else HERD_WAY

## Where the first of them is by now.
func _lead() -> Vector2:
	var l := _way()
	var i := int(haul)
	var a: Array = l[i]
	var b: Array = l[(i + 1) % l.size()]
	return _spot(a[0], a[1]).lerp(_spot(b[0], b[1]), haul - i)

## Before: they stand at the edge of the sand and won't. After: they walk over it, all day.
func _graze(dt: float):
	var day: bool = state == "work" and after_it
	var goes: bool = not row.has("herd") or fmod(float(sc.t), 26.0) < 11.0      # wild ones stop to eat
	haul = fmod(haul + dt * 0.05, float(_way().size())) if day and goes else haul
	var lead := _lead()
	var me: Vector2 = sc.player.p
	for x in herd:
		var to: Vector2 = lead + x.off if day else x.home + (Vector2(0, 46.0) if state == "hide" else Vector2.ZERO)
		var d: Vector2 = to - x.p
		var fast := 46.0 if state != "hide" else 120.0
		if row.has("herd") and me.distance_to(x.p) < 96.0:      # they let you near, and no nearer
			d = ((x.p as Vector2) - me).normalized() * 60.0
			fast = 104.0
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
	var was := road_k
	var p := crawler()
	var on := Vector2(60.0 if road_k < 1.0 else -60.0, 0)
	if sc.player.p.distance_to(p + on) > 58.0 and not herd.any(func(x): return (x.p as Vector2).distance_to(p + on) < 40.0):      # it stops for you
		road_k = fmod(road_k + dt * (66.0 if key == "kraken" else 92.0) / (field.size.x - 260.0), 2.0)
	if int(was) != int(road_k):
		haul_wait = 6.0

func crawler() -> Vector2:
	if not after_it or key != "kraken" and not row.has("drive"):
		return _spot(0.300, 0.935)
	var k := road_k if road_k < 1.0 else 2.0 - road_k
	return Vector2(lerpf(field.position.x + 130.0, field.end.x - 130.0, k), _spot(0.0, float(row.get("drive", {}).get("y", ROAD_Y))).y)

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
			var it: String = "vx_an_" + str(row.herd.m if row.has("herd") else "goat")
			var nm := it + "_w%d" % (int(float(x.walk) / 6.0) % 4) if on else it + "_e" if after_it and fmod(sc.t + float(x.ph) * 3.0, 14.0) > 7.0 else it
			if sc.meadow != null and key == "stag":
				sc.meadow.tread("herd%d" % herd.find(x), x.p, 15.0, true)
			v.put(nm, x.p, float(x.a), float(x.k), none, sc.ground_lift(x.p), x.p.y)
	if after_it and (key == "kraken" or row.has("drive")) and sc.visible_at(crawler(), 140.0):
		var c := crawler()
		var of: Dictionary = row.get("drive", {"m": "vx_os_crawler", "turn": 0.0})
		v.put(str(of.m), c, float(of.turn) + (0.0 if road_k < 1.0 else PI), 1.0, none, sc.ground_lift(c) + 0.5 * absf(sin(sc.t * 7.0)) * float(haul_wait <= 0.0 and state == "work"), c.y)
		v.add_light(c + Vector2(80.0 if road_k < 1.0 else -80.0, 12), sc.ground_lift(c) + 18.0, 120.0, COLD, 1.0)
	if key == "crab" and after_it:
		_draw_shell(v)
	if key == "stag" and not after_it and dark:
		_draw_lights(v)
	if key == "spotted" and after_it:
		_draw_show(v)

## The Volcano crab's shell, cold, where it lay down.
func _draw_shell(v):
	var p := _spot(SHELL[0], SHELL[1])
	if not sc.visible_at(p, 300.0):
		return
	var gz: float = sc.ground_lift(p)
	Crab.draw(v, {"at": Vector3(p.x, p.y, gz + 24.0), "way": Crab.axes(0.5, -0.05, 0.10), "tuck": true, "shut": true, "cold": true, "core": 0.0,
		"petal": [0.05, 0.42, 0.10, 0.75, 0.16], "ground": func(q: Vector2) -> float: return sc.ground_lift(q), "order": p.y})
	if state == "night":
		v.add_light(p + Vector2(0, 70), gz + 40.0, 230.0, WARM, 0.9)

## By night they go about between the trees at the back, like the tips of antlers, as high up, and
## there is nothing under them. Come near and they are out.
func _draw_lights(v):
	for i in range(4):
		var p := _spot(0.14 + 0.24 * i + 0.075 * sin(sc.t * 0.13 + i * 2.1), 0.13 + 0.06 * sin(sc.t * 0.17 + i * 1.3))
		var k: float = clampf((sc.player.p.distance_to(p) - 90.0) / 70.0, 0.0, 1.0) * (0.75 + 0.25 * sin(sc.t * 0.7 + i))
		if k < 0.05 or not sc.visible_at(p, 160.0):
			continue
		var gz: float = sc.ground_lift(p) + 84.0
		for sd in [-1.0, 1.0]:
			for q in TIPS:
				Energy.orb(v, p + Vector2(q.x * sd, 0), q.z * k, v.energy(Color(1.0, 0.58, 0.24)), float(sc.t) + q.x * sd + i, gz + q.y + 2.0 * sin(sc.t * 1.1 + q.x * sd), p.y)
		v.add_light(p + Vector2(0, 40), gz - 60.0, 130.0, Color(1.0, 0.6, 0.34), 0.45 * k)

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
	if after_it and (key == "kraken" or row.has("drive")):
		sc._shadow(crawler(), 58.0, 0.65)
	if key == "crab" and after_it:
		sc._shadow(_spot(SHELL[0], SHELL[1]) + Vector2(8, 10), 150.0, 0.8)
