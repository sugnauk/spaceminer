extends RefCounted
## Space chess: the rules of ordinary chess and a computer to play against,
## with no scene in them (stations/chess_table.gd is the table and the board
## you see). The computer thinks in slices: think() starts a search, step()
## carries it on for a few milliseconds, so the web version, which has no
## threads, never stops for it.
##
## The board is 0x88: a square is row * 16 + file, row 0 is white's own (rank 1).
## A man is 1 to 6 (PAWN .. KING), negative for black. A move is one int: from,
## to << 7, what a pawn becomes << 14, and its kind << 17.

enum {NONE, PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING}
enum {PLAIN, PASSING, CASTLE, DOUBLE}

const START := [ROOK, KNIGHT, BISHOP, QUEEN, KING, BISHOP, KNIGHT, ROOK]
const HOPS := [-33, -31, -18, -14, 14, 18, 31, 33]
const ROUND := [-17, -16, -15, -1, 1, 15, 16, 17]
const DIAG := [-17, -15, 15, 17]
const LINE := [-16, -1, 1, 16]
const WORTH := [0, 100, 320, 330, 500, 900, 0]
const MATE := 100000
const BIG := 1000000

## Where each man likes to stand, for white, rank 8 first, hundredths of a pawn.
const SPOTS := {
	PAWN: [0, 0, 0, 0, 0, 0, 0, 0, 50, 50, 50, 50, 50, 50, 50, 50, 10, 10, 20, 30, 30, 20, 10, 10, 5, 5, 10, 25, 25, 10, 5, 5,
		0, 0, 0, 20, 20, 0, 0, 0, 5, -5, -10, 0, 0, -10, -5, 5, 5, 10, 10, -20, -20, 10, 10, 5, 0, 0, 0, 0, 0, 0, 0, 0],
	KNIGHT: [-50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30, -30, 5, 15, 20, 20, 15, 5, -30,
		-30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30, -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50],
	BISHOP: [-20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10, -10, 5, 5, 10, 10, 5, 5, -10,
		-10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10, -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20],
	ROOK: [0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5,
		-5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 5, 5, 0, 0, 0],
	QUEEN: [-20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10, -5, 0, 5, 5, 5, 5, 0, -5,
		0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10, -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20],
	KING: [-30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30,
		-20, -30, -30, -40, -40, -30, -30, -20, -10, -20, -20, -20, -20, -20, -20, -10, 20, 20, 0, 0, 0, 0, 20, 20, 20, 30, 10, 0, 0, 10, 30, 20]}

## How each level plays: how far it looks ahead (half moves), whether it sees
## an exchange through to its end, how much worse than the best a move may be
## for it to be played anyway, and the longest it thinks, seconds.
const LEVELS := {
	"easy": {"name": "Easy", "depth": 1, "deep": false, "slack": 70, "time": 2.0},
	"normal": {"name": "Normal", "depth": 2, "deep": true, "slack": 20, "time": 4.0},
	"hard": {"name": "Hard", "depth": 5, "deep": true, "slack": 4, "time": 4.0}}

static var spot := {}            # man (signed) -> what each square of the 128 adds, for white

var b := PackedInt32Array()
var turn := 1                    # 1 white, -1 black
var rights := 15                 # castling still open: 1 white short, 2 white long, 4 and 8 black
var passing := -1                # the square a pawn just jumped over
var quiet := 0                   # half moves since a pawn moved or a man was taken
var kings := {1: 4, -1: 116}
var score := 0                   # men and their places, for white, kings left out
var heavy := 0                   # what the men but pawns and kings are worth, both sides
var undo: Array = []
var played: Array = []           # the moves of the game so far
var seen: Array = []             # each position it has been in, as text

# the search under way
var busy := false
var best := 0
var nodes := 0
var rng := RandomNumberGenerator.new()
var _level := {}
var _me := 1
var _spent := 0                  # microseconds
var _depth := 0
var _root: Array = []            # [move, score] a move, best first
var _ply := 0
var _value := 0                  # what came back from below
var _back := false
var _stack: Array = []
var _killers := {}

func _init():
	if spot.is_empty():
		for m in SPOTS:
			var up := PackedInt32Array()
			var down := PackedInt32Array()
			up.resize(128)
			down.resize(128)
			for r in range(8):
				for f in range(8):
					up[r * 16 + f] = int(WORTH[m]) + int(SPOTS[m][(7 - r) * 8 + f])
					down[r * 16 + f] = -(int(WORTH[m]) + int(SPOTS[m][r * 8 + f]))
			spot[m] = up
			spot[-m] = down
	reset()

func reset():
	b.resize(128)
	b.fill(0)
	for f in range(8):
		b[f] = START[f]
		b[16 + f] = PAWN
		b[96 + f] = -PAWN
		b[112 + f] = -int(START[f])
	turn = 1
	rights = 15
	passing = -1
	quiet = 0
	_fresh()

func _fresh():
	undo.clear()
	played.clear()
	busy = false
	score = 0
	heavy = 0
	for s in range(128):
		var m := b[s]
		if s & 0x88 or m == 0:
			continue
		if absi(m) == KING:
			kings[signi(m)] = s
		else:
			score += spot[m][s]
			if absi(m) != PAWN:
				heavy += int(WORTH[absi(m)])
	seen = [_sign()]

## A position in the usual notation (FEN), for tests and puzzles.
func set_up(fen: String):
	var p := fen.split(" ")
	b.fill(0)
	var r := 7
	var f := 0
	for c in p[0]:
		if c == "/":
			r -= 1
			f = 0
		elif c.is_valid_int():
			f += int(c)
		else:
			b[r * 16 + f] = " PNBRQK".find(c.to_upper()) * (1 if c == c.to_upper() else -1)
			f += 1
	turn = 1 if p[1] == "w" else -1
	rights = 0
	for i in range(4):
		if p[2].contains("KQkq"[i]):
			rights |= 1 << i
	passing = square(p[3]) if p[3] != "-" else -1
	quiet = int(p[4]) if p.size() > 4 else 0
	_fresh()

static func square(nm: String) -> int:
	return (nm.unicode_at(1) - 49) * 16 + nm.unicode_at(0) - 97

static func square_name(s: int) -> String:
	return char(97 + (s & 7)) + str((s >> 4) + 1)

static func from(m: int) -> int:
	return m & 127

static func to(m: int) -> int:
	return (m >> 7) & 127

static func becomes(m: int) -> int:
	return (m >> 14) & 7

static func kind(m: int) -> int:
	return m >> 17

static func move_name(m: int) -> String:
	return square_name(from(m)) + square_name(to(m)) + ["", "", "n", "b", "r", "q", ""][becomes(m)]

func _sign() -> String:
	return "%s %d %d %d" % [b.to_byte_array().hex_encode().md5_text(), turn, rights, passing if _can_pass() else -1]

## Whether a pawn could really take in passing: else the position is the same without it.
func _can_pass() -> bool:
	if passing < 0:
		return false
	for d in [-1, 1]:
		var s: int = passing - 16 * turn + d
		if not s & 0x88 and b[s] == PAWN * turn:
			return true
	return false

# ------------------------------------------------------------------- moves

## Is a square attacked by a side?
func hit(s: int, by: int) -> bool:
	for d in [-1, 1]:
		var p: int = s - 16 * by + d
		if not p & 0x88 and b[p] == PAWN * by:
			return true
	for d in HOPS:
		var p: int = s + d
		if not p & 0x88 and b[p] == KNIGHT * by:
			return true
	for d in ROUND:
		var p: int = s + d
		var far := false
		var man := QUEEN * by
		var other := (ROOK if d in LINE else BISHOP) * by
		while not p & 0x88:
			var m := b[p]
			if m != 0:
				if m == man or m == other or (not far and m == KING * by):
					return true
				break
			far = true
			p += d
	return false

func in_check() -> bool:
	return hit(kings[turn], -turn)

## Every move of the side to move, without asking whether it leaves its king
## in check. takes: only captures and pawns that turn into a queen.
func moves(takes := false) -> PackedInt32Array:
	var out := PackedInt32Array()
	var me := turn
	var last := 7 if me > 0 else 0
	for r in range(0, 128, 16):
		for s in range(r, r + 8):
			var m := b[s] * me
			if m <= 0:
				continue
			if m == PAWN:
				var p := s + 16 * me
				if b[p] == 0:
					if p >> 4 == last:
						for q in ([QUEEN] if takes else [QUEEN, KNIGHT, ROOK, BISHOP]):
							out.append(s | p << 7 | q << 14)
					elif not takes:
						out.append(s | p << 7)
						if s >> 4 == (1 if me > 0 else 6) and b[p + 16 * me] == 0:
							out.append(s | (p + 16 * me) << 7 | DOUBLE << 17)
				for q in [p - 1, p + 1]:
					if q & 0x88:
						continue
					if b[q] * me < 0:
						if q >> 4 == last:
							for w in ([QUEEN] if takes else [QUEEN, KNIGHT, ROOK, BISHOP]):
								out.append(s | q << 7 | w << 14)
						else:
							out.append(s | q << 7)
					elif q == passing:
						out.append(s | q << 7 | PASSING << 17)
				continue
			var ways: Array = HOPS if m == KNIGHT else (DIAG if m == BISHOP else (LINE if m == ROOK else ROUND))
			var slides := m == BISHOP or m == ROOK or m == QUEEN
			for d in ways:
				var p: int = s + d
				while not p & 0x88:
					var o := b[p] * me
					if o > 0:
						break
					if o < 0:
						out.append(s | p << 7)
						break
					if not takes:
						out.append(s | p << 7)
					if not slides:
						break
					p += d
			if m == KING and not takes:
				var open := rights if me > 0 else rights >> 2
				if open & 1 and b[s + 1] == 0 and b[s + 2] == 0 and not hit(s, -me) and not hit(s + 1, -me):
					out.append(s | (s + 2) << 7 | CASTLE << 17)
				if open & 2 and b[s - 1] == 0 and b[s - 2] == 0 and b[s - 3] == 0 and not hit(s, -me) and not hit(s - 1, -me):
					out.append(s | (s - 2) << 7 | CASTLE << 17)
	return out

func legal() -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in moves():
		if _do(m):
			out.append(m)
		_undo()
	return out

## Make a move on the board. False when it leaves its own king in check (it
## is made all the same: take it back).
func _do(m: int) -> bool:
	var s := m & 127
	var e := (m >> 7) & 127
	var q := (m >> 14) & 7
	var k := m >> 17
	var man := b[s]
	var at := e if k != PASSING else e - 16 * turn
	var took := b[at]
	undo.append([m, man, took, rights, passing, quiet, score, heavy])
	quiet += 1
	if took != 0:
		score -= spot[took][at]
		if absi(took) != PAWN:
			heavy -= int(WORTH[absi(took)])
		b[at] = 0
		quiet = 0
	b[s] = 0
	var lands := q * turn if q != 0 else man
	b[e] = lands
	if man == KING * turn:
		kings[turn] = e
		rights &= 12 if turn > 0 else 3
		if k == CASTLE:
			var rook := ROOK * turn
			var a := e + 1 if e > s else e - 2
			var z := e - 1 if e > s else e + 1
			b[a] = 0
			b[z] = rook
			score += spot[rook][z] - spot[rook][a]
	else:
		score += spot[lands][e] - spot[man][s]
		if q != 0:
			heavy += int(WORTH[q])
		if man == PAWN * turn:
			quiet = 0
	if rights != 0:
		for c in [[7, 1], [0, 2], [119, 4], [112, 8]]:
			if s == c[0] or e == c[0]:
				rights &= ~int(c[1])
	passing = e - 16 * turn if k == DOUBLE else -1
	turn = -turn
	return not hit(kings[-turn], turn)

func _undo():
	var u: Array = undo.pop_back()
	turn = -turn
	var m: int = u[0]
	var s := m & 127
	var e := (m >> 7) & 127
	var k := m >> 17
	b[e] = 0
	b[s] = u[1]
	b[e if k != PASSING else e - 16 * turn] = u[2]
	if u[1] == KING * turn:
		kings[turn] = s
		if k == CASTLE:
			var a := e + 1 if e > s else e - 2
			var z := e - 1 if e > s else e + 1
			b[z] = 0
			b[a] = ROOK * turn
	rights = u[3]
	passing = u[4]
	quiet = u[5]
	score = u[6]
	heavy = u[7]

## Play a move of the game itself. False when it isn't allowed.
func play(m: int) -> bool:
	if busy or not legal().has(m):
		return false
	_do(m)
	played.append(m)
	seen.append(_sign())
	return true

func take_back() -> bool:
	if busy or played.is_empty():
		return false
	_undo()
	played.pop_back()
	seen.pop_back()
	return true

## The man taken by the last move (0: none).
func last_taken() -> int:
	return undo.back()[2] if not undo.is_empty() else 0

## "" while the game goes on, else how it ended: "mate" (the side to move has
## lost), "stalemate", "fifty", "three" or "bare" (nothing left to mate with).
func over() -> String:
	if legal().is_empty():
		return "mate" if in_check() else "stalemate"
	if quiet >= 100:
		return "fifty"
	if seen.count(seen.back()) >= 3:
		return "three"
	var men := 0
	for s in range(128):
		var m := absi(b[s])
		if s & 0x88 or m == 0 or m == KING:
			continue
		if m == PAWN or m >= ROOK:
			return ""
		men += 1
	return "bare" if men <= 1 else ""

# ------------------------------------------------------------ the computer

## Start looking for the side to move's move. step() until it says true, then
## read `best`.
func think(level := "normal"):
	_level = LEVELS[level]
	_me = turn
	_spent = 0
	_depth = 0
	nodes = 0
	_killers.clear()
	_root = []
	for m in legal():
		_root.append([m, 0])
	for i in range(_root.size() - 1, 0, -1):      # equal moves in no set order
		var j := rng.randi_range(0, i)
		var x = _root[i]
		_root[i] = _root[j]
		_root[j] = x
	best = _root[0][0] if not _root.is_empty() else 0
	busy = _root.size() > 1
	if busy:
		_deeper()

## Give up a search and leave the board as the game has it.
func stop():
	while undo.size() > played.size():
		_undo()
	busy = false

## Carry on for up to this many microseconds. True once the move is chosen.
func step(budget: int) -> bool:
	if not busy:
		return true
	var t0 := Time.get_ticks_usec()
	while busy:
		for i in range(8):
			_tick()
			if not busy:
				break
		var gone := Time.get_ticks_usec() - t0
		if busy and _spent + gone > float(_level.time) * 1e6 and _depth > 1:
			stop()                     # out of time: the last full look decides
		if gone >= budget:
			break
	_spent += Time.get_ticks_usec() - t0
	return not busy

func _deeper():
	_depth += 1
	var l := PackedInt32Array()
	for r in _root:
		l.append(r[0])
	_stack = [{"l": l, "i": 0, "a": -BIG, "z": BIG, "best": -BIG, "d": _depth, "any": true, "mv": 0, "all": []}]
	_back = false

## One step of the search: a move tried, or one judged.
func _tick():
	var f: Dictionary = _stack.back()
	if _back:
		_back = false
		_undo()
		_judge(f, -_value)
		if f.a >= f.z:
			if _stack.size() > 1 and undo.size() > 0 and b[to(f.mv)] == 0:
				_killers[_stack.size()] = f.mv
			_leave(f.best)
			return
	if f.i >= f.l.size():
		if _stack.size() == 1:
			_finish(f)
		elif not f.any:
			_leave(-MATE + _stack.size() if in_check() else 0)
		else:
			_leave(f.best)
		return
	var m: int = f.l[f.i]
	f.i += 1
	f.mv = m
	if not _do(m):
		_undo()
		return
	f.any = true
	nodes += 1
	if _stack.size() == 1 and (quiet >= 100 or seen.count(_sign()) >= 2):
		_value = 0                 # this would be a draw
		_back = true
		return
	_enter(-int(f.z), -int(f.a), int(f.d) - 1)

func _judge(f: Dictionary, v: int):
	if _stack.size() == 1:
		f.all.append([f.mv, v])
		f.best = maxi(f.best, v)
		f.a = maxi(f.a, f.best - int(_level.slack) - 1)      # near misses are wanted too
		return
	if v > f.best:
		f.best = v
	if v > f.a:
		f.a = v

func _leave(v: int):
	_stack.pop_back()
	_value = v
	_back = true

func _enter(a: int, z: int, d: int):
	var stay := false
	if d <= 0 and _stack.size() < _depth + 4 and in_check():
		d = 1                      # a check is always answered: that is how mate is seen
	if d <= 0:
		var v := judge()
		if not _level.deep or v >= z or _stack.size() > _depth + 8:
			_value = v
			_back = true
			return
		a = maxi(a, v)
		stay = true
		_stack.append({"l": _sorted(moves(true)), "i": 0, "a": a, "z": z, "best": v, "d": 0, "any": stay, "mv": 0})
		return
	_stack.append({"l": _sorted(moves()), "i": 0, "a": a, "z": z, "best": -BIG, "d": d, "any": stay, "mv": 0})

## A full look at one depth is done: keep its order, and choose or go deeper.
func _finish(f: Dictionary):
	_root = f.all
	_root.sort_custom(func(x, y): return x[1] > y[1])
	var near: Array = _root.filter(func(r): return r[1] >= int(_root[0][1]) - int(_level.slack))
	if absi(int(_root[0][1])) > MATE - 100:
		near = [_root[0]]
	best = near[rng.randi_range(0, near.size() - 1)][0]
	if _depth >= int(_level.depth) or absi(int(_root[0][1])) > MATE - 100:
		busy = false
	else:
		_deeper()

## Captures first, the biggest catch by the smallest man; then what cut the
## search short at this height before.
func _sorted(l: PackedInt32Array) -> PackedInt32Array:
	var keys := PackedInt64Array()
	var k: int = _killers.get(_stack.size() + 1, 0)
	for m in l:
		var took := absi(b[(m >> 7) & 127])
		var man := absi(b[m & 127])
		var key := 0
		if took != 0:
			key = 10000 + int(WORTH[took]) * 10 - int(WORTH[man])
		elif m == k:
			key = 9000
		else:
			key = 4000 + (spot[b[m & 127]][(m >> 7) & 127] - spot[b[m & 127]][m & 127]) * turn if man != KING else 4000
		if (m >> 14) & 7 == QUEEN:
			key += 9000
		keys.append(key << 24 | m)
	keys.sort()
	var out := PackedInt32Array()
	for i in range(keys.size() - 1, -1, -1):
		out.append(keys[i] & 0xffffff)
	return out

## How good the board looks for the side to move, hundredths of a pawn.
func judge() -> int:
	var v := score
	var w: int = kings[1]
	var k: int = kings[-1]
	if heavy > 2600:
		v += spot[KING][w] + spot[-KING][k]
	else:                          # few men left: kings come out, and a lone one is driven to the edge
		v += (_edge(w) - _edge(k)) * 10
		if absi(score) > 300:
			var apart := absi((w >> 4) - (k >> 4)) + absi((w & 7) - (k & 7))
			v += (14 - apart) * 4 * signi(score)
	return v * turn

static func _edge(s: int) -> int:
	var r := s >> 4
	var f := s & 7
	return mini(mini(r, 7 - r), 3) + mini(mini(f, 7 - f), 3)
