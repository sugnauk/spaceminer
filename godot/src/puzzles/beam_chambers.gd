## Beam Relay chambers: hand-picked from a generator and graded by a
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
