extends RefCounted
## A Broadside match to look on at: two people play it for real (rules.gd, each
## with their own head, ai.gd), while their ships fly over the table in small
## and do what the cards decide. A battle that is settled is fired out, a ship
## with no hull left breaks in two, and the hand that won it hangs over the table
## with its name. At a cup (cup_deck.gd) and, smaller, at a station's own table
## (stations/deck_courts.gd).
##
## start() a match, then draw() it every frame it can be seen: it only goes on
## while it is looked at. `over` says who won, once the last ship is down. The
## cards and the words are drawn by `sign_`, a node over the room's models.
## Models: art/voxel/pipeline/table_ships.py.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")
const People := preload("res://src/broadside/people.gd")
const Card := preload("res://src/broadside/card.gd")
const Energy := preload("res://src/art/energy.gd")
const Blasts := preload("res://src/art/blasts.gd")
const NONE := Color(0, 0, 0, 1)
const SIDES := [Color(0.35, 0.95, 1.0), Color(1.0, 0.62, 0.3)]
const EMBER := Color(1.0, 0.42, 0.12)
const STEP := 1500               # usec of thinking a frame
const FIRST := 1.2               # s for the ships to appear
const BEAT := 4.6                # s a battle is shown
const READ := 1.3                # of those, before the winner is known
const FIRE := 1.7                # and when it fires
const SHOTS := 5
const HIT := 0.5                 # s a shot flies
const WRECK := 2.6               # s the pieces are there
const PAUSE := {"pick": 0.1, "change": 0.9, "lay": 0.8, "open": 1.4, "move": 2.6, "raise": 1.9, "stay": 1.3, "fold": 1.6, "round": 1.5}
const END := 9.0                 # s the winner is up
const HEAR := 300.0              # world units from which you hear it
const GAP := 28.5                # between the lanes

var room
var m: Rules
var who := ["", ""]              # people.gd
var over := -2                   # who won: 0, 1, -1 nobody; -2 it is still on
var up: Array = [[], []]         # the ships as they are shown: {id, hull, t0 (up since), dead (at, or -1)}
var flip := false                # the first player is on the right
var clock := 0.0
var beat := {}                   # the battle being shown: rules.gd's settle, and {t0, cards, hit}
var sign_: Sign
var words := ""                  # what somebody just did
var small := false
var _ai: Array = []
var _wait := 0.0                 # until the next move is made
var _next: Array = []            # battles still to show
var _last := -1.0
var _thinking := false
var _seen := -100.0              # clock at the last end

func _init(r, small_ := false):
	room = r
	small = small_
	_ai = [AI.new(), AI.new()]

func start(a: String, b: String, sd: int):
	who = [a, b]
	m = Rules.new()
	m.start(sd)
	for p in range(2):
		_ai[p].stop()
		_ai[p].rng.seed = sd * 2 + p
	over = -2
	beat = {}
	_next = []
	words = ""
	_thinking = false
	_wait = 0.4
	up = [[], []]

## Ships that only hang there: those of a match somebody got up from.
func still(of: Rules):
	m = of
	who = ["", ""]
	over = -1
	beat = {}
	_next = []
	words = ""
	up = [[], []]
	for p in range(2):
		for s in of.fleets[p]:
			up[p].append({"id": s.id, "hull": s.hull, "t0": -9.0, "dead": -1.0 if s.hull > 0 else -9.0})

func ended() -> bool:
	return over != -2 and clock - _seen > END

# ------------------------------------------------------------------- the match

func step(dt: float):
	clock += dt
	if not beat.is_empty():
		_beat()
		return
	if over != -2 or m == null:
		return
	_wait -= dt
	if not _next.is_empty():
		if _wait <= 0.0:
			beat = _next.pop_front()
			beat.t0 = clock
			beat.hit = false
			words = ""
		return
	if m.over:
		over = m.winner()
		_seen = clock
		return
	var p := m.turn
	if not _thinking:
		var q: Dictionary = People.who(who[p])
		_ai[p].think(m.view(p), str(q.level), str(q.way))
		_thinking = true
	if _ai[p].step(STEP) and _wait <= 0.0:
		_thinking = false
		if not m.play(_ai[p].best):
			over = -1                    # never seen; better a level match than a stuck one
			_seen = clock
			return
		for e in m.told:
			_told(e)

func _told(e: Array):
	_wait = maxf(_wait, float(PAUSE.get(e[0], 0.0)))
	match str(e[0]):
		"pick":
			up[e[1]] = m.fleets[e[1]].map(func(s): return {"id": s.id, "hull": s.hull, "t0": clock + 0.12 * randf(), "dead": -1.0})
			_wait = FIRST
		"round":
			words = ""
		"change":
			if e[2].size() > 0:
				words = "%s changes %d" % [name_(e[1]), e[2].size()]
		"move":
			var s = m.fleets[e[1]][e[2]]
			words = "%s: %s" % [Ships.card(str(e[4])).name, Ships.card(str(e[4])).short]
			if s != null:
				_flash(e[1], e[2])
		"raise":
			words = "%s raises" % name_(e[1])
			_flash(e[1], e[2])
		"stay":
			words = "%s stays in" % name_(e[1])
		"fold":
			words = "%s folds" % name_(e[1])
		"settle":
			var r: Dictionary = e[1].duplicate(true)
			r.cards = [m.laid[0][r.lane].duplicate(), m.laid[1][r.lane].duplicate()]
			r.board = m.board.duplicate()
			_next.append(r)
	_sync()

## A special move or a new round can change where the ships stand; they fly there.
func _sync():
	for p in range(2):
		if up[p].size() == m.fleets[p].size():
			up[p] = m.fleets[p].map(func(s): return up[p].filter(func(u): return u.id == s.id)[0])

func _flash(p: int, i: int):
	if i >= 0 and i < up[p].size():
		up[p][i].lit = clock

func name_(p: int) -> String:
	return People.short(who[p]) if who[p] != "" else ""

func _beat():
	var u: float = clock - beat.t0
	if u > FIRE + HIT and not beat.hit:
		beat.hit = true
		for p in range(2):
			_hurt(p, beat.lane, beat.hits[p])
			if beat.who == 1 - p:
				for i in beat.beside:
					_hurt(p, i, 1)
		if shooter() >= 0:
			_sound("explode", -13.0)
	elif u > FIRE and shooter() >= 0 and not beat.has("shot"):
		beat.shot = true
		_sound("sw_laser", -15.0)
	var long: float = BEAT if beat.who >= 0 or beat.folded >= 0 else READ + 1.4
	if u > long:
		beat = {}
		_wait = 0.15

## Who fires: whoever won, or at a ship that folds the one it leaves.
func shooter() -> int:
	return beat.who if beat.folded < 0 else 1 - beat.folded

func _hurt(p: int, i: int, n: int):
	var s: Dictionary = up[p][i]
	if n <= 0 or s.dead >= 0.0:
		return
	s.hull = maxi(0, s.hull - n)
	s.struck = clock
	if s.hull == 0:
		s.dead = clock
		_sound("ship_break", -12.0)

func _sound(nm: String, db: float):
	var d: float = room.player.p.distance_to(_at)
	if d < HEAR and room.modal == null:
		room.g.audio.play(nm, Vector2.ZERO, db - 14.0 * d / HEAR - (6.0 if small else 0.0))

## How many of theirs p has sunk, as far as it has been shown.
func sunk(p: int) -> int:
	return up[1 - p].filter(func(s): return s.dead >= 0.0 or s.hull <= 0).size()

# ------------------------------------------------------------------ drawing

static func model(id: String) -> String:
	return "vx_table_" + id.replace(".", "_")

var _at := Vector2.ZERO
var _z := 0.0
var _k := 1.0

func side(p: int) -> float:
	return -1.0 if (p == 0) != flip else 1.0

func berth(p: int, i: int) -> Vector2:
	var y: float = up[p][i].get("y", float(i))
	return _at + Vector2(side(p) * (50.0 + 16.0 * pingpong(y, 1.0)) + 1.6 * sin(clock * 0.7 + i), (y - 1.5) * GAP) * _k

## at: under the middle of it, z: how high it flies, k: how large.
func draw(v, at: Vector2, z: float, k := 1.0):
	_at = at
	_z = z
	_k = k
	var t: float = room.t
	step(clampf(t - _last, 0.0, 0.1) if _last >= 0.0 else 0.0)
	_last = t
	for p in range(2):
		for i in range(up[p].size()):
			up[p][i].y = move_toward(float(up[p][i].get("y", i)), i, 0.03)
			_ship(v, p, i)
	if not beat.is_empty() and shooter() >= 0:
		_shots(v)
	for p in range(2):
		v.add_light(at + Vector2(side(p) * 50.0 * k, 0), z, 150.0 * k, SIDES[p], 0.7)
	if sign_ == null:
		sign_ = Sign.new()
		sign_.w = self
		room.world.add_child(sign_)
	sign_.visible = true
	sign_.seen = Engine.get_process_frames()
	sign_.queue_redraw()

func _order(p: Vector2) -> float:
	return _at.y + 200.0 + p.y * 0.01

func _ship(v, p: int, i: int):
	var s: Dictionary = up[p][i]
	var at := berth(p, i)
	var z := _z + 3.0 * _k * sin(clock * 1.3 + i * 1.7 + p)
	var ang := 0.0 if side(p) < 0.0 else PI
	var nm := model(s.id)
	var o := _order(at)
	var tint := NONE
	if s.dead >= 0.0:
		_wreck(v, s, at, z, ang, o)
		return
	if s.dead < -1.0:
		return
	var age: float = clock - s.t0
	if age < 0.0:
		return
	if age < FIRST:                      # it forms out of its side's light
		tint = v.energy(SIDES[p], 0.0, 1.0 - age / FIRST)
	if not beat.is_empty() and beat.lane == i:
		at += Vector2(-side(p) * 7.0 * _k * clampf((clock - beat.t0) * 2.0, 0.0, 1.0), 0)      # those two face up to each other
	var hit: float = clock - float(s.get("struck", -9.0))
	if hit < 0.5:
		at += Vector2(side(p) * 5.0 * sin(hit * PI * 2.0) * (1.0 - hit * 2.0), 0) * _k
	v.put(nm, at, ang, _k, tint, z, o)
	if s.hull == 1 and age > FIRST:      # and burns when one more would do it
		Blasts.flame(v, at + Vector2(side(p) * 5.0, 1.0) * _k, clock + i, 0.2 * _k, 0.0, z + 5.0 * _k, o + 0.002)
	var lit: float = clock - float(s.get("lit", -9.0))
	if lit < 1.2:
		v.add_halo(at, z + 4.0, 34.0 * _k * (0.6 + 0.4 * minf(1.0, lit * 4.0)), Color(SIDES[p], 1.0 - lit / 1.2), clock)
	else:
		v.add_halo(at, z, 26.0 * _k, Color(SIDES[p], 0.2), clock)       # whose it is

## What is left of it drifts apart, burning, and goes out.
func _wreck(v, s: Dictionary, at: Vector2, z: float, ang: float, o: float):
	var u: float = clock - s.dead
	if u > WRECK:
		return
	var tint: Color = NONE if u < WRECK - 1.0 else v.energy(EMBER, 0.0, u - WRECK + 1.0)
	var l := cut(v, model(s.id))
	for n in range(l.size()):
		var way := -1.0 if n == 0 else 1.0
		var ax := Vector2.from_angle(ang)
		var go := 1.0 - exp(-u * 1.6)
		var p := at + (ax * (float(v.sprite(l[n]).off) + way * 13.0 * go) + ax.orthogonal() * way * 5.0 * go) * _k
		v.put(l[n], p, ang + way * 0.75 * go, _k, tint, z - 9.0 * u * _k, o + n * 0.001)
		if u < WRECK - 0.8:
			Blasts.flame(v, p, clock + n, 0.26 * _k, 0.0, z + (4.0 - 9.0 * u) * _k, o + 0.003)
	if u < 0.8:
		Blasts.fire(v, at, u / 0.8, 21.0 * _k, 0.0, z + 4.0 * _k, o + 0.005)
	for n in range(3):
		var w := (u - 0.25 - n * 0.22) / 0.45
		if w > 0.0 and w < 1.0:
			Blasts.burn(v, "pop", at + Vector2.from_angle(n * 2.2 + at.y) * 12.0 * _k, w, 9.0 * _k, 0.0, z + 3.0 * _k, o + 0.006)
	v.add_light(at, z + 6.0, 90.0 * _k, Color(1.0, 0.6, 0.25), 2.0 * (1.0 - u / WRECK))

## A ship's two halves, cut from it the first time and kept (art/blasts.gd).
static func cut(v, nm: String) -> Array:
	var out := [nm + "~half_0", nm + "~half_1"]
	if v.sprites.get(out[0]) != null and v.sprites.get(out[1]) != null:
		return out
	var s = v.sprite(nm)
	if s == null:
		return []
	var img: Image = Blasts.Packed.pixels(s.tex)
	if img == null or img.is_empty():
		return []
	var made: Array = Blasts.slice(img, int(s.w), int(s.h), int(s.depth), 2, nm.hash())
	for k in range(2):
		v.sprites[out[k]] = {"tex": Blasts.Packed.of(made[k].img, made[k].w, int(s.h), int(s.depth)), "w": made[k].w, "h": int(s.h), "depth": int(s.depth), "volume_atlas": true, "fine": float(s.fine),
			"anchors": {}, "off": (float(made[k].x) + float(made[k].w) * 0.5 - float(s.w) * 0.5) * v.VOXEL * float(s.fine)}
	return out

## The winner of a battle fires: a big gun one long beam, the rest a volley.
func _shots(v):
	var u: float = clock - beat.t0 - FIRE
	if u < 0.0 or u > HIT + 0.9:
		return
	var w := shooter()
	var from := berth(w, beat.lane) + Vector2(-side(w) * 22.0, 0) * _k
	var ang := 0.0 if side(w) < 0.0 else PI
	var z := _z + 5.0 * _k
	var tint: Color = v.energy(SIDES[w], 0.2)
	var lanes: Array = [beat.lane] + beat.beside
	if u < 0.25:
		Energy.flash(v, from, ang, u / 0.25, 0.3 * _k, tint, z, _order(from) + 0.01)
	for i in lanes:
		var to := berth(1 - w, i)
		if Ships.card(up[w][beat.lane].id).cls == "XL":
			if u < HIT + 0.35:
				Energy.beam(v, from, to, tint, clock, 3.2 * _k * minf(1.0, (HIT + 0.35 - u) * 5.0), z, "beam", _order(from) + 0.008)
				Energy.once(v, "impact", to, z, ang + PI, 0.26 * _k, fposmod(u * 4.0, 1.0), tint, _order(to) + 0.009)
			continue
		for n in range(SHOTS):
			var f := (u - n * 0.09) / HIT
			var end := to + Vector2(sin(n * 2.4) * 6.0, cos(n * 3.1) * 4.0) * _k
			if f > 0.0 and f < 1.0:
				var q := from.lerp(end, f)
				Energy.mid(v, "vx_fx_round", q, z, (end - from).angle(), 0.75 * _k, tint, _order(q) + 0.008)
				v.add_halo(q, z, 5.0 * _k, SIDES[w], clock)
			elif f >= 1.0 and f < 1.7:
				Blasts.burn(v, "pop", end, (f - 1.0) / 0.7, 6.0 * _k, n * 1.3, z, _order(to) + 0.009)

# ---------------------------------------------------------- the cards over it

const CW := 15.0                 # a card
const CH := 21.6
const RISE := 72.0               # behind the middle, and up from there
const INK := Color("#eaf4ff")

class Sign extends Node2D:
	var w
	var seen := 0
	var f: Font

	func _process(_dt):
		if visible and Engine.get_process_frames() - seen > 2:
			visible = false              # nobody can see the table

	func _draw():
		if f == null:
			f = w.room.g.ui.ui_bold if w.room.g.get("ui") != null and w.room.g.ui.get("ui_bold") != null else ThemeDB.fallback_font
		w.paint(self, f)

## How large the cards and words are: at a small table no smaller than can be read.
func _s() -> float:
	return maxf(_k, 0.8)

## Words at p (its middle), upright to the camera and sharp at any zoom.
func _text(ci: CanvasItem, f: Font, p: Vector2, tall: float, s: String, px: float, col: Color):
	var k: float = maxf(1.0, room.world.scale.x * _s())
	var n := roundi(px * k)
	var wd := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	ci.draw_set_transform(p, 0.0, Vector2(1.0, tall) * _s() / k)
	ci.draw_string_outline(f, Vector2(-wd * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, roundi(3.0 * k), Color(0.02, 0.04, 0.09, 0.85 * col.a))
	ci.draw_string(f, Vector2(-wd * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)

func _cards(ci: CanvasItem, l: Array, x: float, y: float, a := 1.0, line := Color(0, 0, 0, 0)):
	for i in range(l.size()):
		var c: int = l[i]
		var r := Rect2(x + i * (CW + 1.4), y, CW, CH)
		if line.a > 0.0:
			ci.draw_rect(r.grow(1.0), line)
		ci.draw_texture_rect_region(Card.ART, r, Rect2((c % 13) * Card.W, (c / 13) * (Card.H + Card.SIDE), Card.W, Card.H) if c >= 0 else Rect2(Card.back_rect(0).position, Vector2(Card.W, Card.H)), Color(1, 1, 1, a))

func paint(ci: CanvasItem, f: Font):
	if m == null or who[0] == "":
		return
	var tan_: float = room.vox.view_tan
	var tall := sqrt(1.0 + tan_ * tan_)
	var base := _at + Vector2(0, -RISE * _k - _z * tan_)
	var l := 0 if side(0) < 0.0 else 1
	var line := "%s  %d : %d  %s" % [name_(l), sunk(l), sunk(1 - l), name_(1 - l)]
	if over != -2:
		_text(ci, f, base, tall, "%s wins" % People.who(who[over]).name if over >= 0 else "Nobody wins", 11.0, SIDES[over] if over >= 0 else INK)
		ci.draw_set_transform(Vector2.ZERO)
		return
	_text(ci, f, base, tall, line, 7.0, INK)
	if m.board.is_empty():
		ci.draw_set_transform(Vector2.ZERO)
		return
	var step_ := CW + 1.4
	var top := -10.0 - CH
	var over_ := base
	if beat.is_empty():
		ci.draw_set_transform(over_, 0.0, Vector2(1.0, tall) * _s())
		_cards(ci, m.board, -1.5 * step_, top)
		if words != "":
			_text(ci, f, over_ + Vector2(0, (top - 4.0) * tall) * _s(), tall, words, 7.5, INK)
		ci.draw_set_transform(Vector2.ZERO)
		return
	var u: float = clock - beat.t0
	var known := u > READ
	var win: int = beat.who
	ci.draw_set_transform(over_, 0.0, Vector2(1.0, tall) * _s())
	if known and win >= 0:               # the five that won it, in a row
		var k := smoothstep(0.0, 1.0, clampf((u - READ) * 3.0, 0.0, 1.0))
		var gold := Color(1.0, 0.8, 0.4, k)
		var x := -2.5 * step_
		_cards(ci, beat.board, lerpf(-1.5 * step_, x + (2.0 * step_ if side(win) < 0.0 else 0.0), k), top, 1.0, gold)
		_cards(ci, beat.cards[win], lerpf(_pair_x(win), x + (0.0 if side(win) < 0.0 else 3.0 * step_), k), top, 1.0, gold)
		_cards(ci, beat.cards[1 - win], _pair_x(1 - win), top + 14.0 * k, 1.0 - k)
		_text(ci, f, over_ + Vector2(0, (top - 3.5) * tall) * _s(), tall, Rules.KINDS[Rules.kind_of(beat.sc[win])], 13.0, SIDES[win])
	else:
		_cards(ci, beat.board, -1.5 * step_, top)
		for p in range(2):
			_cards(ci, beat.cards[p] if beat.folded != p else [-1, -1], _pair_x(p), top)
		if beat.folded >= 0:
			_text(ci, f, over_ + Vector2(0, (top - 3.5) * tall) * _s(), tall, "%s folds" % name_(beat.folded), 9.0, INK)
		elif known:
			_text(ci, f, over_ + Vector2(0, (top - 3.5) * tall) * _s(), tall, "Level", 11.0, INK)
	ci.draw_set_transform(Vector2.ZERO)

func _pair_x(p: int) -> float:
	var step_ := CW + 1.4
	return -1.5 * step_ - 8.0 - 2.0 * step_ if side(p) < 0.0 else 1.5 * step_ + 8.0
