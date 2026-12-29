extends RefCounted
## Bosses that live somewhere (g.haunts). A home is a place in the universe that
## is always there: a giant beast's on the ground, or a giant's in space. No
## marker shows it until you have found it, and no lock keeps you out: you can go
## in far too early, run, and come back stronger. HOMES has a row for each. The
## outlaws among them (bosses.gd) live in places you walk through: what is round
## those in space, the way in and what happens inside is holds (strongholds.gd).
## Who and what is round the giants in space, but for the Moon worm, is dhomes
## (deep_homes.gd).
##
## Finding one: people near by talk about it (gossip(), and one call on the radio
## when you are in its planet's space, _call()); fly over it, ping your scanner
## in range, or go there with a contract, and it is on your maps for good.
##
## The fight needs no contract. visit() gives surface.gd the terms for a landing
## at a home on the ground, prompt() is the way in at one in space. The first win
## there gives what the boss always drops, but nobody pays for it. From then on
## it is beaten: the boss stays dead and the place has changed (`after`). A
## contract for one sends you to its home (giants.gd places(), deep_hunts.gd
## make()), and there is none once it is beaten: each dies once (once.gd).
## Leave it alive and it has healed when you come back. It never moves away.
##
## A row: planet (its key), and for a home on the ground `site` (a story site in
## tools/content.py, which has the same key in its `home`), `scene` (surface.gd
## HuntScenes) and `called` (its own name); for one in space `turn` and `out`
## (where, from the station's side of the belt), `label`, `boats`; for one inside
## a faction's war base `base` (whose), and it is where that base is. All: name, col, found and beaten
## (what you are told), radio (who calls, once), talk and after (what crowds say
## before and after: [line, answer]). Its key is the boss's own, in giants.gd
## KINDS or FORMS, deep_hunts.gd BEASTS or bosses.gd TABLE (one in space has `theme`, what
## it is like inside). How to add one: docs/SYSTEMS.md, `haunts`.
##
## Store haunts: {heard {key: 1}, found {key: play time}, beaten {key: play time},
## visit {} (the landing you are on), inside {key: {crates}} (an outlaw's place in
## space: what you have emptied there, strongholds.gd)}.

const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Lights := Color(1.0, 0.86, 0.6)
const Energy := preload("res://src/art/energy.gd")
const COL := Color("#d9b48a")
const HOMES := {
	"stilt": {"planet": "terra", "site": "old_stand", "scene": "stand", "called": "The Wrong Tree", "name": "The Old Stand", "col": Color("#9fd08a"),
		"found": "The Old Stand: a wood nobody has ever finished cutting. It's on your map now",
		"beaten": "The Old Stand is quiet. The loggers can go back to work",
		"radio": {"who": "Bettany Crull", "from": "Logging camp, Terra", "job": "dockhand", "seed": 4177,
			"say": "Is that a ship? Crull here, what's left of the logging crew at the Old Stand, %s of Greenfall. If you're passing, set down and tell me I'm not mad. The biggest tree in this wood was on the other side of the clearing yesterday."},
		"talk": [["My cousin quit logging. Good money, too. He says the biggest tree in the Old Stand moves.", "Trees don't move. How far?"],
			["Three crews have walked out of that wood on Terra. Nobody will go back for the saws.", "I saw the crawler. Something went through it from above."],
			["You want timber? Then somebody has to go and ask that tree nicely.", "I'm not going. You go."]],
		"after": [["They're cutting at the Old Stand again. There's a road right through the wood.", "So the tree stopped walking?"],
			["Have you seen what they've put up beside the logging road? It's a leg.", "Off a tree?"]]},
	"worm": {"planet": "shale", "site": "barefoot_sands", "scene": "den", "called": "Old Patience", "name": "The Barefoot Sands", "col": Color("#e8b36a"),
		"found": "The Barefoot Sands: a row of empty boots, and dunes no animal will cross. It's on your map now",
		"beaten": "The Barefoot Sands are only sand. The herds can cross again",
		"radio": {"who": "Oda Marrick", "from": "Herders' camp, Shale", "job": "flannel", "seed": 6112,
			"say": "Anybody up there with a gun and an hour to spare? Marrick, herder, down on Shale. My goats have stopped at the edge of the dunes and won't take another step. There are eleven pairs of boots standing out on that sand, and I can't find who they belong to."},
		"talk": [["Goat's gone up again. The herds on Shale go the long way round now.", "Round what?"],
			["They found a survey crew's boots on Shale. Laced up. In a row.", "And the crew?"],
			["My aunt keeps goats on Shale. She says take your shoes off if you have to walk there, and don't.", "Don't what?"]],
		"after": [["The herds are going straight over the sands on Shale again.", "Good. I like cheese."],
			["They've got drills on those dunes now. Same place the boots were.", "Did anybody ever come for the boots?"]]},
	"kraken": {"planet": "hoarfrost", "site": "cold_road", "scene": "den", "called": "The Ferryman", "name": "The Cold Road", "col": Color("#9fdcf2"),
		"found": "The Cold Road: an ice road whose lamps stop half way over the lake. It's on your map now",
		"beaten": "The Cold Road is open. They're lighting the lamps",
		"radio": {"who": "Marit Osk", "from": "Ice road camp, Hoarfrost", "job": "dockhand", "seed": 5208,
			"say": "Osk here, ice road, Hoarfrost. If you're carrying for the far shore, go round. We've lost a crawler and nine lamps in the middle of the lake. The ice there is four metres thick. It was four metres thick then, too."},
		"talk": [["There's an ice road on Hoarfrost that only goes half way.", "What's the point of half a road?"],
			["The drivers on Hoarfrost say something under the lake knocks.", "Ice makes noises. Everybody knows that."],
			["I had a parcel on that crawler. The one that went through the ice.", "They found the hole. It was very round."]],
		"after": [["You can see the ice road on Hoarfrost from the air now. Lamps all the way over.", "I'd still walk round."],
			["Parcels from Hoarfrost are on time again.", "Mine was wet."]]},
	"stone": {"planet": "redmarch", "site": "press_floor", "scene": "den", "called": "The Anvil", "name": "The Pressing Ground", "col": Color("#a9b7c4"),
		"found": "The Pressing Ground: two drilling rigs, as flat as plates. It's on your map now",
		"beaten": "Nothing hangs over the Pressing Ground but rain. The riggers can build again",
		"radio": {"who": "Dov Harrant", "from": "Drilling crew, Redmarch", "job": "engineer", "seed": 7731,
			"say": "Harrant, drilling crew, Redmarch. We're looking for a second opinion. We had two rigs on the slate here, nine metres tall. Now they're about as thick as my hand, and each one has a hole in it. There's a cloud up there that hasn't moved in a week."},
		"talk": [["Somebody's flattening rigs on Redmarch.", "A rival?"],
			["My brother's a rigger. He says never stand under a cloud that isn't going anywhere.", "How do you know where a cloud's going?"],
			["They sent an inspector to look at those rigs on Redmarch. He signed for them as sheet metal.", "Well, he's not wrong."]],
		"after": [["The rigs on Redmarch are up again. You can see the lights from the road.", "How tall?"],
			["That crew on Redmarch has a barb over the door as long as a truck.", "Off what?"]]},
	"spotted": {"planet": "lyceum", "site": "quiet_glass", "scene": "den", "called": "The Wandering Star", "name": "The Quiet Glass", "col": Color("#a8c8ff"),
		"found": "The Quiet Glass: an observatory with its dome shut, under stars that move. It's on your map now",
		"beaten": "The stars over the Quiet Glass stay where they are. They're opening the dome",
		"radio": {"who": "Ilse Quenby", "from": "The Quiet Glass, Lyceum", "job": "coat", "seed": 8846,
			"say": "This is the observatory at the Quiet Glass, on Lyceum. I would be grateful if any passing ship could look at the sky above us and count the stars in it. I make it a different number every night, and last night some of them came lower."},
		"talk": [["The observatory on Lyceum has shut. They say the stars have moved.", "Stars do move."],
			["I took the children to the Quiet Glass. They wouldn't open the dome. The Doctor was holding it shut.", "From the inside?"],
			["Nine stars over Lyceum went out together last month.", "Clouds."]],
		"after": [["Have you been to the show at the Quiet Glass? They play the fight every night.", "I know somebody who was in it."],
			["The dome's open again on Lyceum. You can look at a star, and it just sits there.", "Dull. I like it."]]},
	"hill": {"planet": "waymark", "site": "long_bend", "scene": "den", "called": "Old Obstinate", "name": "The Long Bend", "col": Color("#b4d284"),
		"found": "The Long Bend: a straight road that goes round a hill no map has. It's on your map now",
		"beaten": "The Long Bend is a straight road again. There's room on the plain for the herders",
		"radio": {"who": "Hester Pruett", "from": "Road crew, Waymark", "job": "overalls", "seed": 3371,
			"say": "Pruett, road crew, Waymark. Would somebody with eyes please fly over my road and tell me what shape it is? I built it straight. This morning it goes round a hill. There is no hill there. I have the map in my hand."},
		"talk": [["The road on Waymark has a bend in it now. It didn't last month.", "Roads don't bend by themselves."],
			["My cousin's on the road crew on Waymark. They had to go round a hill. He says it was warm.", "The day?"],
			["I've two maps of Waymark, a year apart, and one of the hills is missing.", "Which one?"]],
		"after": [["They've straightened the road on Waymark. I saved four minutes, and I miss the view.", "What view?"],
			["Herders have moved in where that hill was. There's a wool shed and everything.", "Where did they put the hill?"]]},
	"crab": {"planet": "emberlode", "site": "last_survey", "scene": "den", "called": "Old Elsewhere", "name": "The Last Survey", "col": Color("#ff9a5a"),
		"found": "The Last Survey: a lava lake, a row of flags, and a small volcano beside none of them. It's on your map now",
		"beaten": "The volcano on Emberlode has stopped moving. The surveyors can finish their map",
		"radio": {"who": "Rufus Amblin", "from": "Survey camp, Emberlode", "job": "poncho", "seed": 7046,
			"say": "Amblin, planetary survey, on Emberlode. A simple question for any ship overhead. How many volcanoes can you see beside the lava lake, and where exactly is the small one? Please don't say where it was yesterday. Everybody tells me where it was yesterday."},
		"talk": [["They're mapping that lake on Emberlode again. That's nine times.", "Is it a hard lake?"],
			["I flew by the small volcano on Emberlode, steered by it, and missed the port by a mile.", "It moves, that one. Ask anybody."],
			["My sister does surveys on Emberlode. She's stopped drawing the volcano. She just writes: somewhere.", "That's honest."]],
		"after": [["You can steer by the volcano on Emberlode now. It stays where it is.", "What did they do, nail it down?"],
			["We went to see the shell on Emberlode. The children climbed all over it.", "All over what's left of it, you mean."]]},
	"stag": {"planet": "lattice", "site": "tally_meadow", "scene": "den", "called": "The Long Evening", "name": "The Tally Meadow", "col": Color("#ffa8dc"),
		"found": "The Tally Meadow: flowers as far as you can see, and trees scored high above your head. It's on your map now",
		"beaten": "The Tally Meadow is quiet. The herds can come home",
		"radio": {"who": "Yara Sundholm", "from": "Ranger camp, Lattice", "job": "poncho", "seed": 1825,
			"say": "Sundholm, herd ranger, Lattice. If you see antlers from up there, any at all, would you tell me how many? I count this meadow every evening, and it's been nothing since the thaw. Then after dark there are lights between the trees, and I don't count those."},
		"talk": [["There used to be herds on Lattice. You'd hear them before you saw them.", "What happened to them?"],
			["The rangers on Lattice say something's been scratching the trees. Up where a man can't reach.", "A tall man?"],
			["We camped in the flowers on Lattice. Two lights came and stood at the edge of the wood until morning.", "Another camp?"]],
		"after": [["The herds are back on Lattice. My mother cried.", "She likes animals?"],
			["Two hundred and something, they counted, on Lattice. In one evening.", "And how many lights?"]]},
	"moon": {"planet": "nyx", "turn": 2.35, "out": 760.0, "name": "The Split Moon", "label": "THE SPLIT MOON", "col": Color("#ff86d6"), "boats": true,
		"found": "The Split Moon: a dead moon, cracked down one side, and the crack glows. It's on your map now",
		"beaten": "The light in the Split Moon has gone out",
		"radio": {"who": "Ines Tolland", "from": "Survey boat, Nyx", "job": "pilot", "seed": 9120,
			"say": "Survey boat Second Look to anyone. We've a dead moon here past the belt, %s of the station, and there is a light in the crack. It gets brighter and dimmer. Slowly. Like something asleep. We are not going closer."},
		"talk": [["There's a moon off Nyx that's been dead since before anybody looked at it. It glows.", "Lava?"],
			["The survey boats out at Nyx have stopped answering jokes about that moon.", "One of their crew flew in for a look. Only as far as the first bend."],
			["If you ever go into the crack in that moon, take something small. Big ships don't fit, and small ones don't come back.", "That's not an argument for either."]],
		"after": [["Miners have moved into the Split Moon. It's hollow all the way through, they say.", "And who hollowed it?"],
			["That moon off Nyx went dark. Now there are work lamps in it.", "I liked it better when it was lamps."]]},
	"nebula": {"planet": "borealis", "turn": -2.3, "out": 860.0, "name": "The Old One's Bones", "label": "THE OLD ONE'S BONES", "col": Color("#ffd27a"), "boats": true,
		"found": "The Old One's Bones: a skeleton as long as a station, lying in a cloud, and gold lamps moving underneath. It's on your map now",
		"beaten": "The lamps under the cloud have gone out. The haulers can cross again",
		"radio": {"who": "Teodor Banks", "from": "Hauler Long Patience, Borealis", "job": "pilot", "seed": 9210,
			"say": "Long Patience, stuck fast. We took the short way through the cloud, %s of the station, and there are bones in it. Ribs. My ship's wedged between two of them. And there's something swimming under us with its lights on. It has been round four times."},
		"talk": [["Don't take the cloud road at Borealis. Two haulers went in this month. One's still in there.", "Broken down?"],
			["You can see the lamps at night, they say. Gold ones, in a row, under the cloud. Going round.", "Somebody's convoy."],
			["Those bones off Borealis are longer than this station.", "I'd worry more about what's still got meat on it."]],
		"after": [["The cloud road's open. Saves half a day, and you fly right through the ribs.", "You didn't touch them?"],
			["The Long Patience is out of those bones. Banks kept a splinter for the galley wall.", "It's bigger than the galley."]]},
	"ring": {"planet": "whiteout", "turn": 2.6, "out": 900.0, "name": "The Eel's Gap", "label": "THE EEL'S GAP", "col": Color("#ff7a5a"), "boats": true,
		"found": "The Eel's Gap: a clean black lane through the ice, with something red going down it. It's on your map now",
		"beaten": "Nothing keeps the gap open any more. The ice is drifting back in",
		"radio": {"who": "Ragna Sorlie", "from": "Ice crew, Whiteout", "job": "puffer", "seed": 9225,
			"say": "Sorlie, ice crew at Whiteout. We cut ice, %s of the station, and there's a gap in the ring there that wasn't on my father's chart. Black as a boot. A red light comes down it every few minutes. Our tug went to look. It came back out in the ice, in pieces, warm."},
		"talk": [["They've lost another tug at Whiteout. The crew that saw it said a train went by.", "There aren't any trains out there."],
			["A moon sweeps a gap in a ring. That's what they teach you. Where's the moon, then?", "Maybe it's a small one."],
			["If you want to see it, sit still at the edge of the gap and wait. It always comes round.", "And then what?"]],
		"after": [["The gap at Whiteout is closing. I could see across it last week. Not now.", "I'll miss it. A bit."],
			["Best ice in years, out of that gap. It's been scraped clean on both sides.", "By what?"]]},
	"storm": {"planet": "quench", "turn": 2.2, "out": 880.0, "name": "The Standing Storm", "label": "THE STORM THAT NEVER MOVES", "col": Color("#7fe0f4"), "boats": true,
		"found": "The Standing Storm: sixty years in one place, with blue light in the eye of it. It's on your map now",
		"beaten": "The Standing Storm is coming apart, and there's a clear lane through the middle",
		"radio": {"who": "Imogen Quist", "from": "Weather boat Fair Warning, Quench", "job": "engineer", "seed": 9240,
			"say": "Fair Warning, weather service. We keep a line of buoys on a storm %s of the station. My grandfather put the first one out. It has never moved, not by a mile, and storms move. Last night the inside of it lit up, and something with wings went across the light."},
		"talk": [["The storm off Quench is on every chart we have. Same place on all of them.", "So it's an old chart."],
			["You can set your clock by that storm. It flashes, you count nine, it flashes.", "Storms don't count."],
			["A tanker cut the corner through it once. It has a hole through both sides you could walk a dog through.", "What did they hit?"]],
		"after": [["There's a lane through the Standing Storm. I flew it with my eyes shut. Well. One eye.", "Sixty years, and it just stopped?"],
			["They'll have to reprint every chart in Anvil. That storm's on the cover.", "Leave it on. It's a nice storm."]]},
	"hole": {"planet": "null", "turn": -2.45, "out": 1000.0, "name": "The Lit Shell", "label": "THE LIT SHELL", "col": Color("#8fd8ff"), "boats": true,
		"found": "The Lit Shell: the black hole you can see from all over the Rift, and blue lamps far too close to it. It's on your map now",
		"beaten": "The blue lamps have gone into the dark. Only pieces of the shell are left, going round",
		"radio": {"who": "Sister Oriel", "from": "Relic order's boat, Null", "job": "kaftan", "seed": 9255,
			"say": "Peace to you, pilot. We keep a watch on the dark, %s of the station. Nothing can stay so near to it. That is what it teaches. But there are lamps beside it, blue ones, and they do not fall. Last week they came to look at us. We would like to know what we have been praying to."},
		"talk": [["You've seen the hole from here. Everyone has. Have you seen the lamps next to it?", "It's a trick of the light."],
			["The relic order lost a boat at Null. An arm took it, the others say. They're very calm about it.", "They're calm about everything."],
			["Nothing gets that close and stays there. So what's it standing on?", "Its own light, my cousin says. He isn't well."]],
		"after": [["The lamps by the hole are out. It looks smaller without them.", "Or closer."],
			["There are bits of shell going round the hole at Null. The order counts them every night.", "Why?"]]},
	"wound": {"planet": "coldlamp", "turn": 2.4, "out": 840.0, "name": "The Dying Moon", "label": "THE DYING MOON", "col": Color("#ffb347"), "boats": true,
		"found": "The Dying Moon: it's cracked open, and something sits on top of it, shining. It's on your map now",
		"beaten": "The shaking has stopped on the Dying Moon. The miners are going home",
		"radio": {"who": "Gideon Achterberg", "from": "Miners' boat, Coldlamp", "job": "overalls", "seed": 9270,
			"say": "Achterberg, for the diggings on the little moon %s of Coldlamp station. We're off it, all thirty of us, and one goat. The ground shook for a week and then it opened. There's a light standing on the pole now. It gets brighter. The moon gets colder. We left our tools."},
		"talk": [["Thirty miners came in from Coldlamp with nothing but their boots. And a goat.", "What happened to the mine?"],
			["He says the ground shook every night at the same hour, like something drinking.", "Moons don't get drunk."],
			["Put your hand on the deck when you're out by Coldlamp. You can feel it from here.", "That's the engine."]],
		"after": [["They're back at the diggings on Coldlamp's moon. The melt set hard. It's full of metal.", "And the goat?"],
			["It's quiet up there now. My brother says he can't sleep for the quiet.", "Tell him to buy a clock."]]},
	"sun": {"planet": "driftbone", "turn": -2.5, "out": 1000.0, "name": "The Lost Star", "label": "THE LOST STAR", "col": Color("#ffa04a"), "boats": true,
		"found": "The Lost Star: a small sun with no system of its own, and a black spot on it that has eyes. It's on your map now",
		"beaten": "The black spot is gone, and the Lost Star burns brighter than anyone remembers",
		"radio": {"who": "Halvard Moen", "from": "Sun watchers, Driftbone", "job": "puffer", "seed": 9310,
			"say": "Moen, sun watchers. We came out to the Reach for a little star nobody owns, %s of the station. It's the only warm thing out here. It has a spot on it. Spots drift. This one crossed the whole face in an hour, stopped, and folded itself up. We have turned our lamps off. I'd do the same."},
		"talk": [["There's a little sun loose off Driftbone. People fly out there just to get warm.", "And they come back?"],
			["Keep your lamps off past Driftbone. Something out there likes a light.", "What sort of something?"],
			["He said the spot on that star opened its eyes. Four of them. Then he asked me to leave the light off.", "Did you?"]],
		"after": [["The Lost Star's got brighter. You can see it from the bar now, if you lean.", "I leaned. It's lovely."],
			["There are butterflies out there. Blue ones, as big as a freighter. They don't do anything.", "That's my favourite thing they could do."]]},
	"grave": {"planet": "signal", "turn": 2.45, "out": 960.0, "name": "The Lost Ships", "label": "THE LOST SHIPS", "col": Color("#ff6a6a"), "boats": true,
		"found": "The Lost Ships: a fog bank where the lanes meet, and running lights in it that never get any closer. It's on your map now",
		"beaten": "The lights in the fog have gone out. The lost ships can be fetched, and their names read out",
		"radio": {"who": "Constance Adair", "from": "Search boat Any Word, Signal", "job": "officer", "seed": 9325,
			"say": "Search boat Any Word, looking for the freighter Marigold, eleven days late. There's a fog bank %s of the station that isn't on the chart, and I can see running lights in it. Red and white. I've called them for two hours. They blink back. They don't answer. If those are ships, why don't they move?"},
		"talk": [["The Marigold's eleven days late. Signal to here is four hours.", "Maybe she's waiting for a load."],
			["If you see lights in the fog off Signal, somebody's in trouble. Don't go and help.", "That's a terrible thing to say."],
			["Every lane in Crossroads goes past that fog. And every one of them is a ship short.", "Who's counting?"]],
		"after": [["They're bringing the ships out of the fog, one at a time. There's a list up in the hall.", "Is the Marigold on it?"],
			["You can salvage out there now. Just mind the search boat, and take your hat off.", "I don't wear a hat."]]},
	"ram": {"planet": "wakefall", "turn": -2.35, "out": 1000.0, "name": "The Old Whaling Ground", "label": "THE OLD WHALING GROUND", "col": Color("#6fe0cc"), "boats": true,
		"found": "The Old Whaling Ground: broken whalers in green gas, holed from the side, and their buoys still lit. It's on your map now",
		"beaten": "The Old Ram is down among the ships it sank. The whalers' buoys will burn for all of them",
		"radio": {"who": "Dagny Horne", "from": "Buoy tender, Wakefall", "job": "poncho", "seed": 9340,
			"say": "Horne, on the buoy tender. My family lit the buoys on the old whaling ground, %s of the station, and nobody has worked it since my great-grandmother. So I'd like to know who's moving them. One went by me this morning, still lit, going faster than I can. There was a rope on it. It was tight."},
		"talk": [["Every whaler on that ground has a hole in her side. Every one. Same height.", "Bad steel?"],
			["You don't take a small ship to the old ground. My grandmother didn't, and she wasn't afraid of anything.", "What was she hunting?"],
			["The buoys off Wakefall are moving again.", "Then somebody left a rope on something."]],
		"after": [["They light the buoys at the old ground every night now. For the whalers. And for him.", "For the animal?"],
			["Dagny Horne reads the names out there. The last one on the list is just: the Old Ram.", "That's fair."]]},
	"squat": {"planet": "lastshift", "turn": 2.35, "out": 980.0, "name": "The Dead Dock", "label": "THE OLD OUTLAW BASE", "col": Color("#ff9a5a"), "boats": true,
		"found": "The Dead Dock: an outlaw base dug into a rock, empty for years, and a warship in it that won't stay parked. It's on your map now",
		"beaten": "The warship in the Dead Dock lies still. It won't be moving again unless somebody tows it",
		"radio": {"who": "Wim Tasker", "from": "Scrap tug Finders Keepers, Lastshift", "job": "engineer", "seed": 9355,
			"say": "Finders Keepers, scrap tug. We bought a dead warship, fair and square, in an old outlaw base %s of the station. On Monday she lay by the crane. On Tuesday she lay by the cave. Nobody has towed her. We put a chain on her, and now we haven't got a chain. Does anybody know how you give a ship back?"},
		"talk": [["Wim Tasker bought a warship for scrap, and he can't find it. It's in a dock. The dock has one door.", "Has he looked behind it?"],
			["The outlaws left that base in one night. Left their dinner, left their guns, left a warship.", "What makes an outlaw leave a warship?"],
			["There's a cave at the back of the dead dock. Nobody dug it.", "Something did."]],
		"after": [["Tasker's cutting up his warship at last. Says the inside smells of low tide.", "What's low tide?"],
			["They found the shell of another ship in that cave. And a smaller one behind it. And a smaller one.", "It was growing."]]},
	"doukas": {"planet": "steadfast", "site": "kettle", "name": "The Kettle", "col": Color("#ffb067"),
		"found": "The Kettle: the deepest canyon on Steadfast, and one man who won't let anyone along its edge. It's on your map now",
		"beaten": "The road past the Kettle is open. Farside Mine can go back to work",
		"radio": {"who": "Hob Marrin", "from": "Farside Mine, Steadfast", "job": "dockhand", "seed": 6120,
			"say": "Marrin here, day shift at Farside Mine. We're stuck at the Kettle, %s of Greenfall, with six carts of ore and a madman on the road. He has a chariot. I'm not joking, two animals and everything. If you've a gun and a free hour, we've a hot stove."},
		"talk": [["Farside hasn't shipped ore in a fortnight. They say a general has closed the road.", "Whose general?"],
			["My brother drives a cart at the Kettle. A spear went past his ear, stopped, and went back.", "Spears don't go back."],
			["An army came home from Steadfast without its commander, years ago. Nobody asked where he was.", "Somebody should have asked."]],
		"after": [["The road at the Kettle is open again. First ore from Farside came in this morning.", "Is it true about the chariot?"],
			["Farside's miners kept his two woolbacks. They pull the carts now.", "Better than what they were doing."]]},
	"malo": {"planet": "ashfall", "site": "twocoat", "name": "Two-Coat Camp", "col": Color("#e0a070"),
		"found": "Two-Coat Camp: one gate, two flags, and a toll for each of them. It's on your map now",
		"beaten": "Two-Coat Camp has no toll any more. The traders are already unloading",
		"radio": {"who": "Odile Farrant", "from": "Trade caravan, Ashfall", "job": "poncho", "seed": 7340,
			"say": "Farrant, with nine carts on Ashfall. There's a camp across the road between the Concord side and the Clan side, and it flies both flags. We paid the Concord toll. Then the same man changed his coat and we paid the Clan toll. If anyone feels like having a word with him, we'll be at his gate."},
		"talk": [["I paid the toll on Ashfall. Then I paid it again to the same man in another coat.", "Which side was he on?"],
			["There's a camp on Ashfall with a Concord flag on one post and a Clan flag on the other.", "So who shoots at it?"],
			["Malo sold my cousin's unit to the Clans. Then he sold the Clans to my cousin's unit.", "What did he get for it?"]],
		"after": [["There's a market on Ashfall now, right where the double toll was. Both sides trade there.", "Without shooting?"],
			["I bought Clan boots from a Concord sergeant at Two-Coat. Good boots.", "They kept the name?"]]},
	"ivy": {"planet": "lumen", "turn": 2.05, "out": 820.0, "name": "Sorrow's Hollow", "label": "SORROW'S HOLLOW", "col": Color("#ff6a6a"), "theme": "cave",
		"found": "Sorrow's Hollow: open graves on a dead rock, and a red mask over the way in. It's on your map now",
		"beaten": "Nobody digs at Sorrow's Hollow any more. The families can bring them home",
		"radio": {"who": "Brother Anselm", "from": "Burial barge, Lumen", "job": "kaftan", "seed": 3311,
			"say": "This is the burial barge at Lumen. We are finding coffins, one after the other, in a line, each with a lantern on it. They are empty. The line goes %s of the station. We buried those people ourselves."},
		"talk": [["They dug up my grandmother. Out past Lumen. Took the ring and left the box open.", "Who does that?"],
			["There's a line of coffins off Lumen with lanterns on them. Somebody wants to be found.", "Or wants somebody to come."],
			["Ivy Sorrow pays gravediggers double. You only get the first half.", "What happens to the second?"]],
		"after": [["The graves at Sorrow's Hollow are closed again. My mother went out with flowers.", "Is it safe?"],
			["They found forty names in Ivy Sorrow's boxes. The archive is writing to all the families.", "That's a lot of letters."]]},
	"dax": {"planet": "squeeze", "turn": -2.2, "out": 900.0, "name": "The Long Count", "label": "THE LONG COUNT", "col": Color("#7fb0ff"), "theme": "derelict",
		"found": "The Long Count: a big freighter with no lights on, and cables out of its side that hum. It's on your map now",
		"beaten": "The Long Count has its lights on. The wardens are moving in",
		"radio": {"who": "Marisol Venn", "from": "Freighter Honest Weight, Squeeze", "job": "pilot", "seed": 4402,
			"say": "Honest Weight to anyone at Squeeze. We're adrift. He cut our power, took the cargo and counted it out loud. There are more of us out here, and the dark ship he went back to is %s of the station. Don't fly near it with anything you want to keep."},
		"talk": [["Three freighters came out of the Narrows on a tow this week. No power in any of them.", "The tolls are bad enough."],
			["He counts. That's what they all say. He stands in your hold and counts it out loud.", "Who does?"],
			["There's a ship parked off Squeeze with no lights on. It's been there a year.", "So somebody pays its berth."]],
		"after": [["Wardens have a post off Squeeze now. I flew past it with a full hold and nobody took it.", "First time for everything."],
			["They painted the Long Count blue. The marks on its side are still under there.", "How many marks?"]]},
	"tinman": {"planet": "keelhaven", "turn": 2.5, "out": 860.0, "name": "The Old Smelter", "label": "THE OLD SMELTER", "col": Color("#ffa060"), "theme": "bunker",
		"found": "The Old Smelter: it was shut down forty years ago, and its furnace is lit. It's on your map now",
		"beaten": "The Old Smelter has gone cold. Kell's people want it back",
		"radio": {"who": "Juno Pratt", "from": "Salvage tug Second Wind, Keelhaven", "job": "engineer", "seed": 5150,
			"say": "Second Wind, out of Keelhaven. Somebody's melting shipyards. I mean it: cranes, cradles, half a dock, gone soft like candles. There's a trail of slag, still warm, going %s of the station. I'm following it as far as I dare, and that's about here."},
		"talk": [["The old smelter off Keelhaven has smoke coming out of it. It hasn't got a crew.", "Then who's stoking it?"],
			["He came for the breaker's yard with a ladle. Not a gun. A ladle.", "And the yard?"],
			["Nobody's seen the Tinman out of his plate. My uncle says there isn't an out.", "Your uncle says a lot."]],
		"after": [["Kell's lot have relit the Old Smelter. Cheapest steel in Foundry.", "Is it any good?"],
			["I bought two loads of plate at the Old Smelter. One ingot had a rivet in it the size of my fist.", "Keep that one."]]},
	"keeper": {"planet": "severance", "turn": -2.6, "out": 940.0, "name": "The Tolling Bell", "label": "THE TOLLING BELL", "col": Color("#9fe0a8"), "theme": "derelict",
		"found": "The Tolling Bell: a wreck with a bell hung in its ribs, and helmets on posts round it. It's on your map now",
		"beaten": "The bell has stopped. The Wreckwrights will look after the graves",
		"radio": {"who": "Ruta Holm", "from": "Wreckwrights' boat, Severance", "job": "overalls", "seed": 6604,
			"say": "Holm, for the Wreckwrights. Is anybody else getting a bell on this channel? It's stronger %s of the station. We've lost two salvage boats that went to look. Their helmets are on posts out there. I can see them from here."},
		"talk": [["Turn your radio down at Severance and you still hear it. A bell. Every ten seconds.", "It's a beacon."],
			["Salvagers don't go out past Severance any more. The dead there have already been buried twice.", "Twice?"],
			["He says a prayer first. The one who got away told me. He says it with your name in it.", "How does he know your name?"]],
		"after": [["The Wreckwrights keep the Tolling Bell now. They ring it once for every ship that comes home.", "I'd like to hear that."],
			["My brother's helmet was out there. They've given it a place of its own.", "That's kind of them."]]},
	"vale": {"planet": "tradewind", "turn": -2.05, "out": 780.0, "name": "The Quiet Ledger", "label": "THE QUIET LEDGER", "col": Color("#b9a0ff"), "theme": "facility",
		"found": "The Quiet Ledger: a small office with its blinds down and no name on the door. It's on your map now",
		"beaten": "The blinds are up at the Quiet Ledger, and people have started to talk",
		"radio": {"who": "A stranger", "from": "No name given, Tradewind", "job": "blazer", "seed": 7718,
			"say": "You didn't hear this from me. There's an office %s of Tradewind, with the blinds down. If a judge ever changed his mind about you, that's where he did it. I have to go. Somebody's sat down at the next table."},
		"talk": [["My case was going well. Then the judge took a holiday, and he came back richer.", "Who paid for it? ... Forget I asked."],
			["You want it fixed, you go and see Orrin V-", "Not here."],
			["They were talking about somebody in the bar. I sat down and they stopped. All of them.", "Good. Leave it like that."]],
		"after": [["Orrin Vale had a drawer on every judge in the free ports. It's all being read out.", "Say his name again. I like that we can."],
			["I got my licence back. The clerk at the Quiet Ledger handed it to me and said sorry.", "Did they have anything on me?"]]},
	"vesna": {"planet": "vigil", "site": "last_marker", "name": "Last Marker", "col": Color("#9fc4ff"),
		"found": "Last Marker: a road on Vigil that ends at somebody's camp, and wrecks all along it. It's on your map now",
		"beaten": "The signs on Vigil point the right way again. The Gulf Pact wants to keep a light on out there",
		"radio": {"who": "Arlo Penhale", "from": "Road crew, Vigil", "job": "puffer", "seed": 8120,
			"say": "Penhale, road crew on Vigil. Don't trust the markers down here. I put those signs up myself, and somebody has turned every one of them. Follow them now and you end up out on the ice with a scope on you. We've two crawlers down that road and no way to fetch them."},
		"talk": [["The road crew on Vigil put a sign up on Monday. By Tuesday it was pointing at a cliff.", "Wind?"],
			["Three armies had the same scout. All three lost, in the same week.", "What did she get for it?"],
			["If a marker on Vigil says town, go the other way.", "And if I'm coming from town?"]],
		"after": [["There's hot soup at Last Marker now. And fuel, which is more than the Gulf ever had.", "Who runs it?"],
			["I followed the signs on Vigil and I got where I was going.", "You say that like it's news."]]},
	"greenwing": {"planet": "scaffold", "turn": 2.2, "out": 880.0, "name": "The Lantern Trap", "label": "THE LANTERN TRAP", "col": Color("#7dffae"), "theme": "cave",
		"found": "The Lantern Trap: a green light, a landing pad, and nobody home but wrecks. It's on your map now",
		"beaten": "The green light is out. Haven's settlers mean to put up a real one",
		"radio": {"who": "Hester Lune", "from": "Settler ship Good Harvest, Scaffold", "job": "flannel", "seed": 8230,
			"say": "Good Harvest, two families aboard. We can see harbour lights %s of the station. Green ones, a whole row of them. It looks so kind out there. Only it isn't on our chart, and the ship that went in ahead of us has stopped talking. Would somebody look, before we have to?"},
		"talk": [["There's a harbour out past Scaffold. Green lights, all in a row. Nobody built it.", "Then who lights it?"],
			["My sister's ship steered for a light in the dust. That was the last thing she said. I can see a light.", "I'm sorry."],
			["You know why moths fly into lamps?", "Because somebody left one on."]],
		"after": [["The Lantern Trap's got a proper lighthouse on it now. White light, red stripes, the lot.", "And it's really a harbour?"],
			["Four families came in through the dust last week. They all said the same thing: we saw the light.", "It's a good thing to be able to say."]]},
	"marshal": {"planet": "coffer", "turn": -2.3, "out": 840.0, "name": "The Glassworks", "label": "THE GLASSWORKS", "col": Color("#8fdcff"), "theme": "facility",
		"found": "The Glassworks: a great lens over the door, and it's looking at you. It's on your map now",
		"beaten": "The lens at the Glassworks is dark. Customs is sending its own people in",
		"radio": {"who": "Dov Anselmi", "from": "Tug Patience, Coffer", "job": "engineer", "seed": 8344,
			"say": "Tug Patience at Coffer. I've a freighter on the line with one hole in her. In one side, out of the other, neat as a coin. There are more like her %s of the station, and glass all round them, glittering. No one heard a shot. If you go to look, don't fly in a straight line."},
		"talk": [["They towed in a freighter with a hole right through it. You could see the station from the other side.", "What makes a hole like that?"],
			["She kept the badge. That's what I can't get over. She still signs the warrants.", "And then what?"],
			["The old glassworks off Coffer is running again. All that glass, and nobody buys any.", "Maybe it isn't for selling."]],
		"after": [["Customs has the Glassworks now. Two lanes, ten minutes, and nobody shoots you.", "I'll take the ten minutes."],
			["They hung a traffic light where her lens was.", "That's the best thing I've heard all week."]]},
	"thorn": {"planet": "cradle", "site": "motherwood", "name": "The Motherwood", "col": Color("#c7e08a"),
		"found": "The Motherwood: dead Vharr hunters under the trees, and something walking behind you. It's on your map now",
		"beaten": "The pack in the Motherwood has nobody to follow. Ilith's hunters are coming home",
		"radio": {"who": "Wren Adeyi", "from": "Seed collector, Cradle", "job": "poncho", "seed": 8451,
			"say": "Adeyi here. I collect seeds on Cradle. There are dead hunters in the old wood, the Swarm's own, and something did that. And there's a pack behind me. It has been there since morning. It stops when I stop. It hasn't touched me. I think it's waiting to be told."},
		"talk": [["The Vharr won't go into the old wood on Cradle. Their own wood. They won't say why.", "Ask one."],
			["Something followed me all the way back to my ship on Cradle. Six of them. They just watched.", "What did they want?"],
			["Hunters are bred to obey one smell. Somebody human is wearing it.", "That can't be healthy."]],
		"after": [["Ilith's hunters are back in the Motherwood. They nodded to me. I think it was a nod.", "Did you nod back?"],
			["There's a woman on Cradle who picks seeds with a Vharr hunter carrying the basket.", "I'd pay to see that."]]},
	"king": {"planet": "terminus", "turn": 2.45, "out": 960.0, "name": "The Last Throne", "label": "THE LAST THRONE", "col": Color("#c08aff"), "theme": "derelict",
		"found": "The Last Throne: a dead station with a crown of iron horns, and people on their knees at its door. It's on your map now",
		"beaten": "The voice off Terminus has stopped, in the middle of a word",
		"radio": {"who": "Corporal Edda Voss", "from": "Lifeboat Nine, Terminus", "job": "officer", "seed": 8560,
			"say": "Lifeboat Nine. Whoever you are, turn your radio down when you hear him. There's a voice coming from the dead station, %s of here. It tells you to kneel. Nine of us got off. Four went back. They weren't dragged. They just got up and went."},
		"talk": [["Did you hear it? On the way in. Somebody said kneel.", "It's static. It's always static."],
			["My mate turned his ship round, off Terminus. Middle of a sentence. He said, he's calling me.", "Who was?"],
			["He was a man once, they say. He climbed into a Vharr vat, and he came out taller.", "And with horns?"]],
		"after": [["People are living on the Last Throne. They've got tomatoes.", "On the Last Throne?"],
			["It's quiet off Terminus now. I kept my radio down for a week before I believed it.", "What's on it instead?"]]},
	"warden": {"planet": "resinhold", "base": "vharr", "name": "The Hatchery", "col": Color("#c08aff"),
		"found": "The Hatchery: something is singing in the tail of the Vharr war base. It's on your map now",
		"beaten": "The singing has stopped, and the light in the hatchery is out. The Swarm has nobody to wake its young",
		"radio": {"who": "Scout Bram Kettering", "from": "Clan scout, at the war base", "job": "bomber", "seed": 8673,
			"say": "Kettering, Clan scout. I'm sitting behind the Vharr war base with my engine off, and it's singing. I swear to you. It's a lullaby. It comes out of the hatch in the tail, %s of the station. Its guns can't turn back here, so come in slow, from behind, and listen."},
		"talk": [["You hear it on the long nights. The war base. It hums.", "All ships hum."],
			["When that song stops, the young ones wake. And then they fly at us.", "So who's singing it?"],
			["Our scouts say there's one hatch the guns don't cover. It's in the tail.", "And what's behind it?"]],
		"after": [["No song from the war base for days now. And no raids to speak of.", "Don't say it out loud."],
			["The hatchery's dark. The Swarm will grow another one, I expect.", "Another hatchery, or another singer?"]]},
}
const EVERY := 0.5                # s between looks
const SEEN := 1500.0              # this near a home in space you have found it
const JUMPS := 3                  # contracts send you to a home this far off (giants.gd)
const CALL_T := 14.0              # s in a planet's space before somebody calls
const HAIL := 170.0
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
## The boats round a home in space: [hull, how far from its middle, where round it, how fast it goes round]
const WATCHERS := [["seeker", 560.0, 0.5, 0.010], ["prospector", 660.0, 2.5, -0.008], ["seeker", 610.0, 4.4, 0.009]]
const MINERS := [["cutter", 235.0, 0.35, 0.0], ["forge", 330.0, 1.35, 0.0], ["cutter", 300.0, 2.75, 0.0], ["mule", 470.0, 5.3, 0.0]]
## Where the miners' lamps hang in the split moon's crack (assets/deep/moon_off.webp).
const LAMPS := [Vector2(-138, 34), Vector2(-86, 26), Vector2(-34, 8), Vector2(18, -22), Vector2(72, -26), Vector2(124, -20)]
const HAILS := {
	"moon": {
		"before": ["Second Look here. Keep your distance, it doesn't like lamps.", "It's hollow, and there's one way in: the crack. We sent a probe. The probe sent us eleven seconds.",
			"The walls light up before it comes through them. That's all we learned, and it cost a boat.", "Something small might get round the bends. We're surveyors. We measure things and we go home."],
		"fight": ["We're leaving! We are leaving!", "Get that away from us!"],
		"after": ["It's quiet in there now. Good rock, too. Something polished it.", "We've lamps up as far as the first bend. Nobody wants to be the one who hangs the next.",
			"You're the one who went in? Your drinks are free here. We've only got coffee."]}}

var g
var store_key := "haunts"
var auto := true                  # people call you and talk of homes by themselves (off in tests)
var wait := EVERY
var near_t := 0.0                 # s you have been in this planet's space
var near_wi := -1
var hailed := 0
var fear := 0.0                   # 0 the boats go about their work .. 1 they have run
var _on := {}                     # key -> the planet it is at
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"heard": {}, "found": {}, "beaten": {}, "visit": {}, "inside": {}}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	near_t = 0.0
	near_wi = -1
	fear = 0.0
	hailed = 0
	g.holds.clear()

# -------------------------------------------------------------- where they are

static func on_ground(key: String) -> bool:
	return HOMES[key].has("site")

func planet(key: String) -> int:
	if HOMES[key].has("base"):                    # wherever that faction built its war base
		var at := int(g.mothers.st().base.get(str(HOMES[key].base), -1))
		if at >= 0:
			return int(g.universe.station_planet(at))
	if not _on.has(key):
		_on[key] = range(g.db.planets.size()).filter(func(i): return g.sites.capitals.planet_key(str(g.db.planets[i].name)) == str(HOMES[key].planet))[0]
	return _on[key]

func site(key: String) -> Dictionary:
	return g.sites.site(str(HOMES[key].site))

## Where it is over its planet: the zone it is landed from, or the place itself.
func spot(key: String) -> Vector2:
	var h: Dictionary = HOMES[key]
	if h.has("site"):
		return g.landing.beacons.spot(str(h.site))
	var wi := planet(key)
	if h.has("base"):
		return g.wjobs.hatch(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	return g.mothers.clear_spot(wi, ((rg.c as Vector2) + Vector2.from_angle(float(g.rocks.base_angle()) + float(h.turn)) * (float(rg.out) + float(h.out))).round())

## Is the place there at all? Only a war base can be lost, and it is built again.
func there(key: String) -> bool:
	return not HOMES[key].has("base") or not g.mothers.by_id("base:" + str(HOMES[key].base)).is_empty()

## Dead: killed here, or anywhere else before it had a home (once.gd).
func beaten(key: String) -> bool:
	return st().beaten.has(key) or g.once.st().dead.has(key)      # (killed somewhere else, before they lived here)

func found(key: String) -> bool:
	return st().found.has(key)

## Does this landing site show on your maps, and can you land there? Only a
## home you haven't found says no (explore.gd cave_known()).
func known(s: Dictionary) -> bool:
	var key := str(s.get("home", ""))
	return not HOMES.has(key) or found(key) or str(g.ground.active().get("site_key", "")) == str(s.key)

func find(key: String):
	if found(key):
		return
	st().found[key] = float(g.S.play_time)
	st().heard[key] = 1
	g.notify(str(HOMES[key].found), HOMES[key].col)
	g.audio.play("scan_done" if g.audio.streams.has("scan_done") else "collect", Vector2.ZERO, -6.0)

## A scanner ping from p that reaches this far (explore.gd). How many it found.
func swept(wi: int, p: Vector2, reach: float) -> int:
	var n := 0
	for key in HOMES:
		if planet(key) == wi and there(key) and not found(key) and p.distance_to(spot(key)) < reach:
			find(key)
			n += 1
	return n

## The homes in space round planet wi that go on your maps: [{p, name, col}].
func marks(wi: int) -> Array:
	return HOMES.keys().filter(func(k): return not on_ground(k) and there(k) and found(k) and planet(k) == wi).map(func(k):
		return {"p": spot(k), "name": str(HOMES[k].name), "col": Color("#9fb3c8") if beaten(k) else HOMES[k].col})

## Which way q lies from p, in words.
static func way(p: Vector2, q: Vector2) -> String:
	return WAYS[posmod(roundi((q - p).angle() / (TAU / 8.0)), 8)]

# ------------------------------------------------------------------ each step

func step(dt: float):
	wait -= dt
	near_t += dt
	if wait > 0.0:
		return
	wait = EVERY
	var wi := int(g.S.current)
	if wi != near_wi:
		near_wi = wi
		near_t = 0.0
		fear = 0.0
	if g.scenes.in_mode() or g.scenes.busy() or g.lightspeed.busy() or g.deep.inside() or g.guided.active():
		return
	var me: Vector2 = g.S.player
	for key in HOMES:
		if planet(key) != wi or not there(key):
			continue
		var d := me.distance_to(spot(key))
		if d < (float(g.landing.beacons.R) if on_ground(key) else SEEN):
			find(key)
		elif auto and near_t > CALL_T and not st().heard.has(key) and _quiet():
			_call(key)
	g.holds.step(EVERY)
	if here() != "" or g.holds.here() != "":
		var hot: bool = g.pilot.engaged() or not g.S.worlds[wi].get("warships", []).is_empty() and g.combat.flag_down()
		fear = move_toward(fear, 1.0 if hot else 0.0, EVERY * (0.5 if hot else 0.08))

func _quiet() -> bool:
	return not g.combat.flag_down() and not g.pilot.engaged() and not g.law.in_prison() and not g.paused

## Somebody near by tells you, once, that something isn't right there.
func _call(key: String):
	st().heard[key] = 1
	var r: Dictionary = HOMES[key].radio
	var from := Vector2.ZERO
	var to := spot(key)
	if on_ground(key):
		var on: Dictionary = g.landing.beacons.on_disc(str(site(key).body))
		from = on.get("greenfall", Vector2.ZERO)
		to = on.get(str(HOMES[key].site), Vector2.ZERO)
	g.comms.say(str(r.who), str(r.from), str(r.say) % way(from, to) if str(r.say).contains("%s") else str(r.say), COL, false, false, "", _face(r))

static func _face(r: Dictionary) -> Dictionary:
	return Portrait.make({"name": str(r.who), "out": str(r.job), "seed": int(r.seed), "cloth": int(Folk.make(str(r.job), int(r.seed)).cloth)})

## What crowds near by say about them (galaxy/legacy.gd gossip()).
func gossip(si: int) -> Array:
	var out: Array = []
	for key in HOMES:
		if g.db.system_of(planet(key)) == si and there(key):
			for l in HOMES[key].after if beaten(key) else HOMES[key].talk:
				out.append({"line": l[0], "back": l[1], "tone": "any", "k": "home", "v": 0.9})
	return out

# ---------------------------------------------------------------- the fights

## It is dead, at home. For good.
func beat(key: String):
	if not HOMES.has(key) or st().beaten.has(key):
		return
	if g.once.kill(key):                          # (which comes back here)
		return
	find(key)
	st().beaten[key] = float(g.S.play_time)
	if HOMES[key].has("base"):
		g.holds.hush(str(HOMES[key].base))
	g.notify(str(HOMES[key].beaten), HOMES[key].col)

## It is alive, at home, and you can go there.
func stands(key: String) -> bool:
	return HOMES.has(key) and not beaten(key) and there(key) and g.progress.planet_open(planet(key))

## ... and near enough to system si for a contract on foot given out there.
func waits(key: String, si: int) -> bool:
	return stands(key) and g.legacy.jumps_to(si, g.db.system_of(planet(key))) <= JUMPS

## Terms for a giant's contract at its home (giants.gd make()).
func terms(key: String, m: Dictionary):
	var h: Dictionary = HOMES[key]
	m.hunt.merge({"home": key, "scene": str(h.scene), "name": str(h.called)}, true)
	m.seed = int(site(key).seed)                  # the same wood every time

## You land at a home on the ground with no contract there: the boss, asleep, or
## what became of the place. {} for any other site.
func visit(s: Dictionary) -> Dictionary:
	var key := str(s.get("home", ""))
	if not HOMES.has(key):
		return {}
	find(key)
	var was: Dictionary = st().visit
	if g.once.outlaw(key):
		return _call_on(key, s, was)
	if str(was.get("site_key", "")) == str(s.key) and bool(was.hunt.get("done", false)):
		return was                                # a save made beside it, dead: its parts are still there
	var m: Dictionary = g.giants.make(g.giants.kind_of(key), g.db.system_of(planet(key)), s)
	m.reward = 0
	m.erase("from")
	m.id = "h" + str(m.id)
	m.name = str(HOMES[key].name)
	m.hunt.stray = true
	if beaten(key):
		m.hunt.after = true
	st().visit = m
	return m

## The same for a person (bosses.gd): the terms of a bounty nobody pays.
func _call_on(key: String, s: Dictionary, was: Dictionary) -> Dictionary:
	if str(was.get("site_key", "")) == str(s.key) and was.has("spoils"):
		return was                                # dead, and what they wore may still lie there
	if beaten(key):
		return {}
	var end: Dictionary = g.holds.run_end(key)
	if not end.is_empty():
		return end
	var m: Dictionary = g.bosses.make(key, g.db.system_of(planet(key)))
	if m.is_empty():
		return {}
	m.id = "h" + str(m.id)
	g.holds.unpaid(key, m)
	st().visit = m
	return m

## You lift off from one (big_hunts.gd left_stray(), surface.gd leave()).
func left(_m: Dictionary):
	st().visit = {}

# ------------------------------------------------------------------ in space

## The giant's home in space round this planet, or "" (an outlaw's: strongholds.gd).
func here() -> String:
	var wi := int(g.S.current)
	for key in HOMES:
		if g.dhunts.BEASTS.has(key) and planet(key) == wi:
			return key
	return ""

## interact.gd: at the way in, or beside one of the boats.
func prompt() -> Dictionary:
	var key := here()
	if g.guided.active():
		return {}
	if key == "":
		return g.holds.prompt()
	var at := spot(key)
	var me: Vector2 = g.S.player
	if not beaten(key) and str(g.dhunts.active().get("home", "")) != key and me.distance_to(at) <= g.dhunts.REACH:
		var of: Dictionary = g.dhunts.BEASTS[key]
		var o := {"beast": key}
		var small: bool = g.dhunts.fits({"beast": key})
		var big: bool = g.dhunts.big(key)             # it takes a big ship, and nobody lends you one
		var lent: bool = not small and not big and bool(g.bhunts.st().met)
		return {"kind": "deep", "text": str(of.enter) if small else "Take Hedda's %s into %s" % [g.dhunts.loan_name(o), of.into] if lent else "%s: your ship is too %s" % [str(HOMES[key].name), "small" if big else "big"], "short": "GO IN", "pos": at,
			"held": "Lose whoever is after you first" if g.pilot.engaged() else "" if small or lent else "Too small for this. Bring a ship of L class or up" if big else "Too big for %s. Come back in a small ship" % of.into, "run": func(): return go_in(key)}
	for b in boats():
		if me.distance_to(b.p) < HAIL:
			return {"kind": "hail", "text": "Hail the %s" % (g.dhomes.calls(key) if key != "moon" else "mining crew" if beaten(key) else "survey boat"), "short": "HAIL", "pos": b.p, "held": "", "run": func(): return hail(key)}
	return {}

func go_in(key: String) -> bool:
	if g.deep.inside() or beaten(key) or g.dhunts.big(key) and not g.dhunts.fits({"beast": key}):
		return false
	find(key)
	g.deep.enter(key, {"tier": clampi(1 + int(g.dhunts.st().done), 1, g.jobs.TOP) + 1, "hull": -1 if g.dhunts.fits({"beast": key}) else g.dhunts.loan({"beast": key}), "on_end": func(how: String): came_out(key, how)})
	return true

## Out again. Won: what it always drops, a blueprint with it, and no pay.
func came_out(key: String, how: String):
	if how != "won":
		if bool(g.bhunts.st().met):
			g.bhunts.say(str(g.dhunts.BEASTS[key].back))
		else:
			g.notify("You're out. It will have healed by the time you go back in", HOMES[key].col)
		return
	var o: Dictionary = g.dhunts.make(-1, key)
	g.dhunts.killed(o)
	var got: Array = []
	for k in o.reward.items:
		g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(o.reward.items[k])
		got.append("%d x %s" % [int(o.reward.items[k]), str(g.db.data.RES[int(k)].name)])
	if not got.is_empty():
		g.notify("Out of the wreck of it: %s" % ", ".join(got), Color("#8fe07a"))
	if o.reward.has("blueprint"):
		g.goals.grant_blueprint(str(o.reward.blueprint), str(HOMES[key].name))
	if bool(g.bhunts.st().met):
		g.bhunts.say(str(g.dhunts.BEASTS[key].done))

# ----------------------------------------------------------------- the boats

func hail(key: String) -> bool:
	if key != "moon":
		return g.dhomes.hail(key)
	var row: Dictionary = HAILS[key]
	var l: Array = row.fight if fear > 0.3 else row.after if beaten(key) else row.before
	var r: Dictionary = HOMES[key].radio
	if beaten(key):
		r = {"who": "Pell Abara", "from": "Mining crew, Nyx", "job": "engineer", "seed": 5521}
	g.comms.say(str(r.who), str(r.from), str(l[hailed % l.size()]), COL, false, true, "", _face(r))
	hailed += 1
	return true

## Who is out there now: [{m (hull), p, a, sc, work}]. Fewer at night; in a fight they run.
func boats() -> Array:
	var key := here()
	if key == "" or not bool(HOMES[key].get("boats", false)) or fear >= 1.0:
		return []
	var done := beaten(key)
	if key != "moon":
		return g.dhomes.boats(key)
	return fleet(key, MINERS if done else WATCHERS, 2 if done else 1)

## Boats round a home (rows as WATCHERS), so many of them at night.
func fleet(key: String, list: Array, late: int) -> Array:
	var h: float = g.routines.hour()
	var at := spot(key)
	var done := beaten(key)
	if h < 6.0 or h > 22.0:
		list = list.slice(0, late)
	var out: Array = []
	for i in range(list.size()):
		var q: Array = list[i]
		var a := float(q[2]) + float(q[3]) * float(g.time)
		var run := fear * fear * 1500.0
		var p := at + Vector2.from_angle(a) * (float(q[1]) + run) + Vector2(sin(g.time * 0.31 + i * 2.0), cos(g.time * 0.27 + i)) * 7.0
		var face := a if fear > 0.02 else (a + PI if done else a + PI * 0.5 * signf(float(q[3])))
		out.append({"m": "vx_ship_" + str(q[0]), "p": p, "a": face, "sc": 0.72, "work": done and i < 3 and fear < 0.02})
	return out

func draw_voxel(v):
	var key := here()
	if key == "":
		g.holds.draw_voxel(v)
		return
	if key != "moon":
		g.dhomes.draw_voxel(v, key)
		return
	var at := spot(key)
	if not g.drawer.visible(at, 1100.0):
		return
	draw_fleet(v, key, boats())
	if beaten(key) and fear < 0.5:
		_diggings(v, at)

func draw_fleet(v, key: String, list: Array):
	var none := Color(0, 0, 0, 1)
	for b in list:
		if not v.has_sprite(b.m) or not g.drawer.visible(b.p, 120.0):
			continue
		var fwd := Vector2.from_angle(b.a)
		v.put(b.m, b.p, b.a, b.sc, none, 0.0, b.p.y + 40.0)
		for e in v.anchor(b.m, "engine", b.p, b.a, float(b.sc)):
			g.strikes.plume(v, e, -fwd, 0.7 if fear > 0.02 else 0.1, g.strikes.ENGINE, 0.6)
		if b.work or not beaten(key):               # its lamps on the rock
			v.add_light(b.p + fwd * 60.0, 26.0, 130.0, Lights, 1.1)

## Lamps up the crack, and what they have cut out of it.
func _diggings(v, at: Vector2):
	for i in range(LAMPS.size()):
		var p: Vector2 = at + LAMPS[i]
		Energy.orb(v, p, 5.5, v.energy(Lights), float(g.time) + i * 1.7, 4.0, p.y)
	var none := Color(0, 0, 0, 1)
	for i in range(4):
		var p := at + Vector2(300 + (i % 2) * 44, -60 + i * 30)
		v.put("vx_int_crates", p, 0.3 * i, 1.0, none, 0.0, p.y)

## The miners' cutters, for traffic.beams_now().
func beams(now: float) -> Array:
	var out: Array = []
	if here() == "" or not beaten(here()):
		return out
	for b in boats():
		if b.work and fmod(now * 0.5 + (b.p as Vector2).x * 0.01, 1.0) < 0.7:
			var d := Vector2.from_angle(b.a)
			out.append([b.p + d * 34.0, b.p + d * 104.0 + d.orthogonal() * sin(now * 0.7) * 9.0, 3.0, Color(1.0, 0.55, 0.2), "jet"])
	return out
