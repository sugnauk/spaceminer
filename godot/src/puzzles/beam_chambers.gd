## Beam Relay chambers: tiers 1 and 2 hand-picked from a generator, tiers 3
## to 5 drawn by hand and tuned by search, all graded by a
## breadth-first solver (scratch tool, not shipped). Each chamber's par is the
## solver's fewest actions (pick, place, turn); its solution is checked by
## tests_puzzles.gd through Beam.play(). Map key: see puzzles/beam.gd.
extends RefCounted

const CHAMBERS := [
	{"name": "Twin Locks", "tier": 1, "par": 4,
		"map": [
			"###########",
			"#S..gC....#",
			"#...g....A#",
			"#...#.....#",
			"#..cD.....#",
			"#...#.....#",
			"#B.c#\\....#",
			"#######X###",
			"######.U.##",
			"###########",
		],
		"parts": {"A": {"k": "emit", "dir": "w", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}, "X": {"k": "door", "by": ["C"]}},
		"solution": [["pick", [3, 4], [2, 4]], ["place", [1, 2], 0, [2, 2]], ["pick", [3, 6], [3, 5]], ["place", [5, 2], 1, [5, 3]]]},
	{"name": "Dog Leg", "tier": 1, "par": 4,
		"map": [
			"###########",
			"#S...#k...#",
			"#.c..g....#",
			"#....#C.B.#",
			"#....g../.#",
			"#../Ag....#",
			"#....D....#",
			"########X##",
			"#######.U.#",
			"###########",
		],
		"parts": {"A": {"k": "emit", "dir": "n", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}, "X": {"k": "door", "by": ["C"]}},
		"solution": [["pick", [2, 2], [2, 3]], ["place", [4, 4], 0, [3, 4]], ["pick", [6, 1], [7, 1]], ["place", [6, 4], 0, [7, 4]]]},
	{"name": "Crossfire", "tier": 1, "par": 8,
		"map": [
			"###########",
			"#S\\...#...#",
			"#.....#..A#",
			"#cC...D...#",
			"#.....g...#",
			"#....Bg...#",
			"#.....g..c#",
			"#######X###",
			"######.U.##",
			"###########",
		],
		"parts": {"A": {"k": "emit", "dir": "s", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}, "X": {"k": "door", "by": ["C"]}},
		"solution": [["pick", [1, 3], [1, 2]], ["place", [5, 6], 1, [4, 6]], ["pick", [9, 6], [8, 6]], ["place", [9, 5], 0, [8, 5]], ["pick", [5, 6], [4, 6]], ["place", [2, 4], 1, [3, 4]], ["pick", [9, 5], [8, 5]], ["place", [9, 4], 0, [8, 4]]]},
	{"name": "Shuttle Run", "tier": 2, "par": 8,
		"map": [
			"###########",
			"#S..#/....#",
			"#kA.g./...#",
			"#...D.....#",
			"#...g.....#",
			"#...#k....#",
			"#...gB..C.#",
			"#########X#",
			"########.U#",
			"###########",
		],
		"parts": {"A": {"k": "emit", "dir": "s", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}, "X": {"k": "door", "by": ["C"]}},
		"solution": [["pick", [1, 2], [1, 1]], ["place", [2, 6], 1, [2, 5]], ["pick", [5, 5], [5, 4]], ["place", [5, 4], 1, [5, 3]], ["pick", [2, 6], [3, 6]], ["place", [2, 4], 1, [3, 4]], ["pick", [5, 4], [5, 3]], ["place", [8, 4], 1, [8, 5]]]},
	{"name": "Borrowed Light", "tier": 2, "par": 7,
		"map": [
			"###########",
			"#S...D....#",
			"#....#...k#",
			"#....#..C.#",
			"#....g....#",
			"#..k.gB...#",
			"#..A.g../.#",
			"#########X#",
			"########.U#",
			"###########",
		],
		"parts": {"A": {"k": "emit", "dir": "n", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "recv", "need": "w"}, "D": {"k": "door", "by": ["B"]}, "X": {"k": "door", "by": ["C"]}},
		"solution": [["turn", [3, 5], [3, 4]], ["pick", [9, 2], [8, 2]], ["place", [6, 4], 1, [6, 3]], ["pick", [3, 5], [4, 5]], ["place", [3, 4], 0, [4, 4]], ["pick", [6, 4], [6, 3]], ["place", [8, 4], 0, [8, 5]]]},
	# colours and splitters (tier 3 up): hand-drawn plans, tuned by search until
	# every piece is needed
	{"name": "Prism Walk", "tier": 3, "par": 6,
		"map": [
			"#############",
			"#S....#.....#",
			"#.....#.....#",
			"#Ak...G.C../#",
			"#.....g.E..D#",
			"#.....g.....#",
			"#.....#./..F#",
			"#.....#.....#",
			"#.q..B#.....#",
			"##########H##",
			"#########.U.#",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "split", "o": 1}, "D": {"k": "filt", "col": "r"}, "E": {"k": "filt", "col": "b"}, "F": {"k": "recv", "need": "br"}, "G": {"k": "door", "by": ["B"]}, "H": {"k": "door", "by": ["F"]}},
		"solution": [["pick", [2, 3], [2, 2]], ["place", [3, 8], 1, [3, 7]], ["pick", [2, 8], [2, 7]], ["place", [3, 3], 3, [2, 3]], ["turn", [8, 6], [7, 6]], ["turn", [11, 3], [10, 3]]]},
	{"name": "Two Suns", "tier": 3, "par": 9,
		"map": [
			"#############",
			"#S....gc....#",
			"#....kf.B...#",
			"#.....E..D..#",
			"#.....#.....#",
			"#.....#.....#",
			"#A....g.../.#",
			"#.....C.....#",
			"##########F##",
			"#########.U.#",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "r"}, "B": {"k": "emit", "dir": "s", "col": "b"}, "C": {"k": "recv", "need": "r"}, "D": {"k": "recv", "need": "br"}, "E": {"k": "door", "by": ["C"]}, "F": {"k": "door", "by": ["D"]}},
		"solution": [["pick", [5, 2], [4, 2]], ["place", [4, 1], 1, [4, 2]], ["pick", [7, 1], [7, 2]], ["place", [10, 7], 0, [9, 7]], ["turn", [10, 6], [9, 6]], ["pick", [4, 1], [5, 1]], ["place", [8, 3], 1, [7, 3]], ["pick", [10, 7], [9, 7]], ["place", [9, 6], 0, [9, 7]]]},
	{"name": "Dead Weight", "tier": 4, "par": 10,
		"map": [
			"#############",
			"#S...#......#",
			"#....#.D....#",
			"#.A..Hk.C...#",
			"#....#......#",
			"#....###.#I##",
			"#....#..E...#",
			"#....#......#",
			"#.B.q#..GF..#",
			"######J######",
			"#####.U.#####",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "B": {"k": "plate"}, "C": {"k": "split", "o": 1}, "D": {"k": "recv", "need": "w"}, "E": {"k": "filt", "col": "b"}, "F": {"k": "emit", "dir": "w", "col": "r"}, "G": {"k": "recv", "need": "br"}, "H": {"k": "door", "by": ["B"]}, "I": {"k": "door", "by": ["D"]}, "J": {"k": "door", "by": ["G"]}},
		"solution": [["pick", [4, 8], [3, 8]], ["place", [2, 8], 3, [3, 8]], ["pick", [6, 3], [5, 3]], ["place", [4, 2], 1, [4, 3]], ["pick", [2, 8], [3, 8]], ["place", [3, 7], 3, [3, 8]], ["pick", [4, 2], [4, 3]], ["place", [2, 8], 1, [3, 8]], ["pick", [3, 7], [3, 8]], ["place", [7, 3], 2, [6, 3]]]},
	{"name": "Half Measures", "tier": 4, "par": 10,
		"map": [
			"#############",
			"#S..k#......#",
			"#....g.....q#",
			"#A...H..C..D#",
			"#....#......#",
			"#....g##E#I##",
			"#....#..G...#",
			"#.B..#......#",
			"#....#....F.#",
			"######J######",
			"#####.U.#####",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "split", "o": 1}, "D": {"k": "recv", "need": "w"}, "E": {"k": "filt", "col": "r"}, "F": {"k": "emit", "dir": "n", "col": "b"}, "G": {"k": "recv", "need": "br"}, "H": {"k": "door", "by": ["B"]}, "I": {"k": "door", "by": ["D"]}, "J": {"k": "door", "by": ["G"]}},
		"solution": [["pick", [4, 1], [3, 1]], ["place", [2, 3], 1, [3, 3]], ["pick", [11, 2], [10, 2]], ["place", [4, 2], 3, [4, 3]], ["pick", [2, 3], [3, 3]], ["place", [3, 2], 1, [3, 3]], ["pick", [4, 2], [4, 3]], ["place", [2, 3], 3, [3, 3]], ["pick", [3, 2], [3, 3]], ["place", [10, 6], 1, [10, 7]]]},
	{"name": "Counterweight", "tier": 5, "par": 10,
		"map": [
			"#############",
			"#SA..#......#",
			"#....#......#",
			"#....H..D...#",
			"#..C#f......#",
			"#..B.###E#I##",
			"#....#g.....#",
			"#q...#....k.#",
			"#..k.#..G.F.#",
			"######J######",
			"#####.U.#####",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "e", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "split", "o": 0}, "D": {"k": "plate"}, "E": {"k": "filt", "col": "r"}, "F": {"k": "emit", "dir": "w", "col": "b"}, "G": {"k": "recv", "need": "br"}, "H": {"k": "door", "by": ["B"]}, "I": {"k": "door", "by": ["D"]}, "J": {"k": "door", "by": ["G"]}},
		"solution": [["pick", [1, 7], [1, 6]], ["place", [3, 1], 3, [3, 2]], ["pick", [3, 8], [2, 8]], ["place", [8, 3], 1, [7, 3]], ["pick", [10, 7], [10, 6]], ["place", [4, 2], 1, [4, 3]], ["pick", [3, 1], [3, 2]], ["place", [3, 3], 3, [3, 2]], ["pick", [4, 2], [3, 2]], ["place", [3, 1], 1, [3, 2]]]},
	{"name": "White Room", "tier": 5, "par": 10,
		"map": [
			"#############",
			"#S....#.....#",
			"#..p..#.....#",
			"#A....G.CD.\\#",
			"#.....#.E...#",
			"#.c...#...c.#",
			"#.....#.\\..F#",
			"#...B.#.....#",
			"#.....#.....#",
			"##########H##",
			"#########.U.#",
			"#############",
		],
		"parts": {"A": {"k": "emit", "dir": "n", "col": "w"}, "B": {"k": "recv", "need": "w"}, "C": {"k": "split", "o": 1}, "D": {"k": "filt", "col": "r"}, "E": {"k": "filt", "col": "b"}, "F": {"k": "recv", "need": "br"}, "G": {"k": "door", "by": ["B"]}, "H": {"k": "door", "by": ["F"]}},
		"solution": [["pick", [3, 2], [2, 2]], ["place", [1, 2], 2, [2, 2]], ["pick", [2, 5], [2, 4]], ["place", [4, 2], 1, [3, 2]], ["pick", [10, 5], [9, 5]], ["place", [5, 2], 0, [5, 3]], ["pick", [1, 2], [2, 2]], ["place", [4, 3], 3, [3, 3]], ["pick", [5, 2], [5, 1]], ["place", [1, 2], 0, [2, 2]]]},
]


static func count() -> int:
	return CHAMBERS.size()


static func get_chamber(i: int) -> Dictionary:
	return CHAMBERS[posmod(i, CHAMBERS.size())]


## A chamber index for a contract tier, picked by seed. Tiers above the
## hardest chamber reuse the hardest set.
static func pick(tier: int, seed: int) -> int:
	var top := 1
	for ch in CHAMBERS:
		top = maxi(top, int(ch.tier))
	var want := clampi(tier, 1, top)
	var ids: Array = []
	for i in CHAMBERS.size():
		if int(CHAMBERS[i].tier) == want:
			ids.append(i)
	if ids.is_empty():
		return 0
	return ids[posmod(seed, ids.size())]
