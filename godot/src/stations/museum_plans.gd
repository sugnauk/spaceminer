extends RefCounted
## Where everything stands in your museum (museum_hall.gd), one plan for each
## size of it: as bought, then each expansion of careers/museum.gd STEPS.
##
##   0  the hall, 34 x 28 tiles: every giant on one stage
##   1  the outlaws' wings, 58 x 28: the same hall with six alcoves each side
##   2  the great hall, 58 x 48: giants of space in a ring, those of planets in
##      a row, a plinth for the captain you beat in the last war, big shelves
##   3  the window: the middle of the ring is glass, with space under it
##
## Places are tiles from the hall's corner, inside its walls. racks: [the west
## end of the first run, the shelves in it], [the east end of the second, up to
## which shelf]. groups: the west end of each group of stories. A spot is where
## a visitor stops: [spot, what it looks at, points on its way out to the walk].
## The doors: east, in the first ten rows, or north in the middle; other rooms
## may join the east side at rows 12 to 15 and 22 to 25 (home.gd SHAPES).

const S0 := 25.9
const S2 := 45.9
const Y2 := 43.2                 # behind the long screen, in the great hall
const W2 := [Vector2(10.1, Y2), Vector2(10.1, 32.4)]
const E2 := [Vector2(47.9, Y2), Vector2(47.9, 32.4)]
const W1 := [Vector2(10.1, 39.8), Vector2(10.1, 32.4)]
const E1 := [Vector2(47.9, 39.8), Vector2(47.9, 32.4)]

const HALL := {"size": Vector2(34, 28), "racks": [[0.0, 4], [34.0, 9]], "stage": Vector2(17, 11.2), "screen": 18.7,
	"groups": {"line": 0.05, "war": 6.94, "main": 12.13, "people": 19.2, "kin": 29.4},
	"ore": Vector2(3.4, S0), "work": Vector2(17, S0), "board": Vector2(30.5, S0), "desk": Vector2(30.7, 8.0),
	"cases": [Vector2(8.6, S0), Vector2(11.5, S0), Vector2(22.5, S0), Vector2(25.4, S0)],
	"treasures": [Vector2(1.2, 7.2), Vector2(3.9, 7.2), Vector2(1.2, 9.6), Vector2(3.9, 9.6), Vector2(1.2, 12.0), Vector2(3.9, 12.0), Vector2(1.2, 14.4), Vector2(3.9, 14.4),
		Vector2(29.4, 12.4), Vector2(31.8, 12.4), Vector2(30.6, 15.2)],
	"benches": [Vector2(10, 22.9), Vector2(24, 22.9)],
	"plants": [Vector2(14.0, 0.8), Vector2(18.7, 0.8), Vector2(6.2, 26.0), Vector2(28.0, 23.2), Vector2(33.3, 17.6), Vector2(0.7, 23.2)],
	"ring": Rect2i(6, 5, 22, 12), "walk": Rect2(5.9, 4.7, 22.2, 16.6), "stand": Vector2(16.5, 4.5),
	"spots": [[Vector2(2.4, 4.1), Vector2(2.4, 1.5), []], [Vector2(7, 4.2), Vector2(7, 1.5), []], [Vector2(11.4, 4.2), Vector2(11.4, 1.5), []],
		[Vector2(21.6, 4.2), Vector2(21.6, 1.5), []], [Vector2(26, 4.2), Vector2(26, 1.5), []], [Vector2(30.6, 4.1), Vector2(30.6, 1.5), []],
		[Vector2(6.4, 8.4), Vector2(9, 8.4), []], [Vector2(6.4, 13.2), Vector2(9, 13.2), []], [Vector2(27.6, 8.4), Vector2(25, 8.4), []], [Vector2(27.6, 13.2), Vector2(25, 13.2), []],
		[Vector2(11, 17.0), Vector2(11, 14.0), [Vector2(5.9, 17.0)]], [Vector2(15.4, 17.0), Vector2(15.4, 14.0), [Vector2(5.9, 17.0)]], [Vector2(22, 17.0), Vector2(22, 14.0), [Vector2(28.1, 17.0)]],
		[Vector2(2.2, 20.4), Vector2(2.2, 18.7), []], [Vector2(9.4, 20.4), Vector2(9.4, 18.7), []], [Vector2(14, 20.4), Vector2(14, 18.7), []], [Vector2(17.8, 20.4), Vector2(17.8, 18.7), []], [Vector2(23, 20.4), Vector2(23, 18.7), []], [Vector2(30.8, 20.4), Vector2(30.8, 18.7), []],
		[Vector2(15.4, 24.2), Vector2(15.4, S0), []], [Vector2(18.6, 24.2), Vector2(18.6, S0), []], [Vector2(8.6, 24.4), Vector2(8.6, S0), []], [Vector2(25.4, 24.4), Vector2(25.4, S0), []], [Vector2(3.4, 24.0), Vector2(3.4, S0), []],
		[Vector2(2.55, 8.4), Vector2(1.2, 7.2), []], [Vector2(2.55, 13.2), Vector2(3.9, 14.4), []], [Vector2(30.6, 13.8), Vector2(30.6, 15.2), []]]}

const WINGS := {"size": Vector2(58, 28), "racks": [[0.0, 4], [58.0, 9]], "stage": Vector2(29, 11.2), "screen": 20.6,
	"groups": {"line": 12.05, "war": 18.94, "main": 24.13, "people": 31.2, "kin": 41.4},
	"ore": Vector2(15.4, S0), "work": Vector2(29, S0), "board": Vector2(42.5, S0), "desk": Vector2(51.4, 22.2),
	"cases": [Vector2(20.6, S0), Vector2(23.5, S0), Vector2(34.5, S0), Vector2(37.4, S0)],
	"treasures": [Vector2(1.3, 22.4), Vector2(3.9, 22.4), Vector2(6.5, 22.4), Vector2(9.1, 22.4), Vector2(1.3, 25.6), Vector2(3.9, 25.6), Vector2(6.5, 25.6), Vector2(9.1, 25.6),
		Vector2(48.6, 26.0), Vector2(51.4, 26.0), Vector2(54.2, 26.0)],
	"benches": [Vector2(22, 23.6), Vector2(36, 23.6)],
	"plants": [Vector2(20.4, 0.8), Vector2(26.0, 0.8), Vector2(32.0, 0.8), Vector2(37.6, 0.8), Vector2(0.7, 19.6), Vector2(57.3, 19.6), Vector2(46.6, 23.0)],
	"ring": Rect2i(18, 5, 22, 12), "walk": Rect2(17.9, 4.7, 22.2, 17.9), "stand": Vector2(28.5, 4.5),
	"outlaws": {"x": [2.6, 6.85, 11.1, 46.9, 51.15, 55.4], "wall": [8.0, 16.8], "y": [9.6, 18.4]}, "pillars": [[13.2, 44.8], [8.5, 17.3]],
	"spots": [[Vector2(3, 4.2), Vector2(3, 1.5), []], [Vector2(9, 4.2), Vector2(9, 1.5), []], [Vector2(48, 4.2), Vector2(48, 1.5), []], [Vector2(54, 4.2), Vector2(54, 1.5), []],
		[Vector2(18.4, 8.4), Vector2(21, 8.4), []], [Vector2(18.4, 13.2), Vector2(21, 13.2), []], [Vector2(39.6, 8.4), Vector2(37, 8.4), []], [Vector2(39.6, 13.2), Vector2(37, 13.2), []],
		[Vector2(23, 17.6), Vector2(23, 14.0), [Vector2(17.9, 17.6)]], [Vector2(27.4, 17.6), Vector2(27.4, 14.0), [Vector2(17.9, 17.6)]], [Vector2(34, 17.6), Vector2(34, 14.0), [Vector2(40.1, 17.6)]],
		[Vector2(4.7, 11.6), Vector2(2.6, 9.6), []], [Vector2(9.0, 11.6), Vector2(11.1, 9.6), []], [Vector2(49.0, 11.6), Vector2(46.9, 9.6), []], [Vector2(53.3, 11.6), Vector2(55.4, 9.6), []],
		[Vector2(4.7, 20.2), Vector2(6.85, 18.4), [Vector2(4.7, 20.2), Vector2(10.8, 20.2), Vector2(10.8, 22.6)]], [Vector2(51.15, 20.2), Vector2(51.15, 18.4), [Vector2(46.4, 20.2), Vector2(46.4, 21.7)]],
		[Vector2(14.6, 22.2), Vector2(14.6, 20.6), []], [Vector2(21.4, 22.2), Vector2(21.4, 20.6), []], [Vector2(26, 22.2), Vector2(26, 20.6), []], [Vector2(29.8, 22.2), Vector2(29.8, 20.6), []], [Vector2(35, 22.2), Vector2(35, 20.6), []], [Vector2(42.8, 22.2), Vector2(42.8, 20.6), []],
		[Vector2(27.4, 24.2), Vector2(27.4, S0), []], [Vector2(30.6, 24.2), Vector2(30.6, S0), []], [Vector2(15.4, 24.0), Vector2(15.4, S0), []], [Vector2(42.0, 24.2), Vector2(42.0, S0), []],
		[Vector2(5.2, 24.0), Vector2(6.5, 25.6), [Vector2(10.8, 24.0)]]]}

const GREAT := {"size": Vector2(58, 48), "racks": [[4.9, 4], [54.4, 9]], "big": true, "middle": Vector2(29, 20.5), "captain": Vector2(29, 4.6), "row": Vector2(29, 37.6), "screen": 41.4,
	"groups": {"line": 12.2, "war": 18.6, "main": 25.0, "people": 33.3, "kin": 42.2},
	"ore": Vector2(6.4, S2), "work": Vector2(29, S2), "board": Vector2(51.6, S2), "desk": Vector2(51.6, 32.2),
	"cases": [Vector2(14.5, S2), Vector2(19.5, S2), Vector2(38.5, S2), Vector2(43.5, S2)],
	"treasures": [Vector2(1.3, 30.6), Vector2(3.7, 30.6), Vector2(6.1, 30.6), Vector2(8.5, 30.6), Vector2(1.3, 34.2), Vector2(3.7, 34.2), Vector2(6.1, 34.2), Vector2(8.5, 34.2),
		Vector2(56, 29.0), Vector2(56, 32.2), Vector2(56, 35.4)],
	"benches": [Vector2(22, 44.3), Vector2(36, 44.3)],
	"plants": [Vector2(1.2, 0.9), Vector2(3.6, 0.9), Vector2(1.2, 5.4), Vector2(25.4, 6.6), Vector2(32.6, 6.6), Vector2(8.4, 40.8), Vector2(49.8, 40.8), Vector2(0.8, 27.0), Vector2(57.2, 26.6), Vector2(0.8, 41.6), Vector2(57.2, 41.6)],
	"walk": Rect2(14.15, 8.4, 29.7, 24.0), "stand": Vector2(29, 8.5),
	"outlaws": {"x": [2.6, 6.85, 11.1, 46.9, 51.15, 55.4], "wall": [12.2, 21.6], "y": [13.8, 23.2]}, "pillars": [[13.2, 44.8], [12.7, 17.4, 22.1, 26.8]],
	"spots": [[Vector2(7, 8.6), Vector2(7, 5), []], [Vector2(12, 8.6), Vector2(12, 5), []], [Vector2(38, 8.6), Vector2(38, 5), []], [Vector2(47, 8.6), Vector2(47, 5), []], [Vector2(52, 8.6), Vector2(52, 5), []],
		[Vector2(27.4, 8.2), Vector2(29, 5), []], [Vector2(21, 8.9), Vector2(24, 12), []], [Vector2(34.5, 8.9), Vector2(33, 12), []], [Vector2(20, 32.0), Vector2(20, 30), []], [Vector2(38, 32.0), Vector2(38, 30), []],
		[Vector2(4.7, 15.6), Vector2(2.6, 13.8), []], [Vector2(9.0, 15.6), Vector2(11.1, 13.8), []], [Vector2(49.0, 15.6), Vector2(51.15, 13.8), []], [Vector2(53.3, 15.6), Vector2(55.4, 13.8), []],
		[Vector2(4.7, 25.0), Vector2(6.85, 23.2), []], [Vector2(51.15, 25.0), Vector2(51.15, 23.2), []], [Vector2(7.3, 32.4), Vector2(8.5, 34.2), []], [Vector2(54.4, 33.9), Vector2(56, 32.2), [Vector2(48.4, 33.9), Vector2(47.9, 32.4)]],
		[Vector2(15.5, 39.8), Vector2(17, 37), W1], [Vector2(22, 39.8), Vector2(24, 37), W1], [Vector2(36.3, 39.8), Vector2(38, 37), E1], [Vector2(43, 39.8), Vector2(41, 37), E1],
		[Vector2(15, Y2), Vector2(15, 41.4), W2], [Vector2(21.4, Y2), Vector2(21.4, 41.4), W2], [Vector2(28, Y2), Vector2(28, 41.4), W2], [Vector2(37, Y2), Vector2(37, 41.4), E2], [Vector2(43.6, Y2), Vector2(43.6, 41.4), E2],
		[Vector2(6.4, 43.9), Vector2(6.4, S2), [Vector2(6.4, Y2)] + W2], [Vector2(51.6, 44.0), Vector2(51.6, S2), [Vector2(51.6, Y2)] + E2]]}

const PLANS := [HALL, WINGS, GREAT, GREAT]
