extends Control
## The board of a cup, laid out on the table: the eight names on slips, brass
## lines that run to the middle, the trophy and the card that is played for.

const People := preload("res://src/broadside/people.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")
const Card := preload("res://src/broadside/card.gd")
const Look := preload("res://src/broadside/look.gd")
const Tile := preload("res://src/broadside/album_tile.gd")
const Cup := preload("res://src/broadside/cup.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const PAPER := Color("#e9dcc3")
const LIT := Color("#ffc46a")

var b                            # board.gd
var g
var cup                          # cup.gd
var felt: Control
var stage                        # the trophy
var stand: Control
var tile
var row: HBoxContainer
var trophy := "vx_cup_orbit"
var k := 1.0
var f := Vector2.ZERO            # the table's size in its own measures

func _init(board):
	b = board
	g = b.g
	cup = b.table.cup
	mouse_filter = Control.MOUSE_FILTER_STOP
	felt = Control.new()
	felt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	felt.draw.connect(_table)
	add_child(felt)
	stage = Stage3D.new(g)
	add_child(stage)
	stand = Control.new()
	stand.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stand)

func layout():
	k = b.k
	f = size / k
	felt.scale = Vector2(k, k)
	felt.size = f
	stage.size = size
	var mid := f.x * 0.5
	stand.position = Vector2(mid - 80.0, 38.0) * k
	stand.size = Vector2(160.0, f.y - 278.0) * k
	stage.begin()
	stage.show_item("cup", stand, trophy, {"lie": "up", "yaw": 0.45 - PI * 0.5, "pitch": 0.32, "room": 0.98, "fit": true, "drag": true, "glow": Color("#ffb75a")})
	stage.finish()
	for q in [tile, row]:
		if q != null:
			q.queue_free()
	tile = Tile.new(g, Ships.card(str(cup.cur().prize)), "cup", 148.0, "Champion, one a cup")
	add_child(tile)
	tile.scale = Vector2(k, k)
	tile.position = Vector2(mid - 74.0, f.y - 213.0) * k
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(8 * k))
	add_child(row)
	var who: String = cup.foe()
	row.add_child(Look.action_bar(g, "Play %s" % str(People.who(who).name) if who != "" else "Watch the final", func(): b.deal(who, str(cup.cur().deck), 0), b.TINT))
	row.add_child(Look.action_bar(g, "Get up", b.close, b.TINT, "", false))
	row.size = Vector2(272.0, 40.0) * k
	row.position = Vector2(f.x - 286.0, f.y - 54.0) * k
	for q in row.get_children():
		q.add_theme_font_size_override("font_size", int(11.0 * k))
	row.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	felt.queue_redraw()

const SLIP := Vector2(164, 45)
const NEXT := Vector2(112, 40)

func _top() -> float:
	return 62.0

func _step() -> float:
	return (f.y - 62.0 - 74.0) / 4.0

## Where slip i of round r lies.
func _at(r: int, i: int) -> Rect2:
	var n := 8 >> r
	var left := i < n / 2
	var j := i if left else i - n / 2
	var h := _step() * (1 << r)
	var s := SLIP if r == 0 else NEXT
	var y := _top() + h * (j + 0.5) - s.y * 0.5
	var x := 16.0 if r == 0 else 16.0 + SLIP.x + 22.0
	return Rect2(Vector2(x if left else f.x - x - s.x, y), s)

func _table():
	var c := felt
	var ft: Array = Look.felt(b.table.album.chosen("felt"))
	c.draw_rect(Rect2(Vector2.ZERO, f), Color("#0b0e16"))
	Look.bed(c, Rect2(3, 3, f.x - 6, f.y - 6), Color(ft[2]), Color(ft[3]), Color(ft[4]), b.glow_tex())
	var cu: Dictionary = cup.cur()
	var kind: Dictionary = Cup.KINDS[cu.kind]
	Look.shout(c, Vector2(18, 33), str(kind.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Look.col("head"), k)
	Card.ink(c, Look.FACE, Vector2(18, 48), "%s  ·  %s deck" % [g.universe.station_name(int(cu.si)), Ships.DECKS[cu.deck][0]], HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, Look.col("dim"), k)
	Card.ink(c, Look.FACE, Vector2(f.x - 218, 33), "%s cr to the winner" % _num(int(kind.purse)), HORIZONTAL_ALIGNMENT_RIGHT, 200, 12, Look.col("ink"), k)
	Card.ink(c, Look.FACE, Vector2(f.x - 218, 48), "and the card below the cup", HORIZONTAL_ALIGNMENT_RIGHT, 200, 9.5, Look.col("dim"), k)
	for r in range(3):               # the lines first
		var l: Array = cup.round_(r)
		for i in range(8 >> r):
			var q := _at(r, i) if r < 2 else Rect2()
			if r == 2:
				continue
			var on: bool = l.size() > i and cup.now() > r and str(cup.round_(r + 1)[i / 2]) == str(l[i])
			_wire(c, r, i, q, on)
	for r in range(2):
		var l: Array = cup.round_(r)
		for i in range(8 >> r):
			_slip(c, _at(r, i), str(l[i]) if l.size() > i else "", r, i)
	var pl := Rect2(f.x * 0.5 - 30.0, _top() + _step() * 2.0 - 8.0, 60.0, 16.0)      # where the lines meet
	Look.slab(c, pl, Color("#8a6430"), 1.5, 6, Color("#d9ac5c"))
	Card.ink(c, Look.FACE, pl.position + Vector2(0, 11.6), "Final", HORIZONTAL_ALIGNMENT_CENTER, pl.size.x, 10, Color("#fff0cf"), k)
	var who: String = cup.foe()       # what the next one says, on paper
	if who != "":
		var o: Dictionary = People.who(who)
		var w := f.x - 330.0
		c.draw_set_transform(Vector2(18, f.y - 58.0), -0.008)
		Look.plate(c, Rect2(1, 3, w, 46), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 5)
		Look.plate(c, Rect2(0, 0, w, 46), Color("#efe3cb"), Color("#fff8e6"), 1, 5)
		c.draw_set_transform(Vector2.ZERO)
		Card.ink(c, Look.FACE, Vector2(28, f.y - 40.0), "Your %s: %s" % [Cup.ROUNDS[cup.now()].to_lower(), o.name], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#7a3d1c"), k)
		Card.ink(c, Look.FACE, Vector2(28, f.y - 24.0), str(o.about), HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, 9.5, Color("#3d3022"), k)

static func _num(n: int) -> String:
	return "%d,%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)

func _wire(c: Control, r: int, i: int, q: Rect2, on: bool):
	var left := i < (8 >> r) / 2
	var s := 1.0 if left else -1.0
	var a := Vector2(q.end.x if left else q.position.x, q.get_center().y)
	var to: Rect2 = _at(1, i / 2) if r == 0 else Rect2(f.x * 0.5 - 30.0, _top() + _step() * 2.0, 60.0, 0.0)
	var e := Vector2(to.position.x if left else to.end.x, to.get_center().y)
	var x := a.x + s * (11.0 if r == 0 else 10.0)
	var pts := PackedVector2Array([a, Vector2(x, a.y), Vector2(x, e.y), e])
	c.draw_polyline(Transform2D(0, Vector2(0.5, 1.5)) * pts, Color(0, 0, 0, 0.5), 3.5)
	if on:
		c.draw_polyline(pts, Color(LIT, 0.22), 8.0, true)
	c.draw_polyline(pts, LIT if on else Color("#8a6430"), 2.4 if on else 1.6, true)
	for p in [pts[1], pts[2]]:
		c.draw_circle(p, 2.4 if on else 1.8, LIT if on else Color("#b08a4c"), true, -1.0, true)

func _slip(c: Control, r: Rect2, id: String, rnd: int, i: int):
	if id == "":
		Look.tray(c, r, 8)
		Card.ink(c, Look.FACE, r.position + Vector2(0, r.size.y * 0.5 + 3.0), "Semi-final" if rnd == 1 else "", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(Look.col("dim"), 0.7), k)
		return
	var you := id == Cup.YOU
	var o: Dictionary = People.who(id) if not you else {"name": "You", "face": Cup.FACE, "level": ""}
	var out: bool = cup.now() > rnd and str(cup.round_(rnd + 1)[i / 2]) != id
	var paper := PAPER if not out else Color("#5b5a60")
	if you and not out:
		Look.plate(c, r.grow(3.0), Color(Look.col("mine"), 0.9), Color(0, 0, 0, 0), 0, 11)
	Look.slab(c, r, paper, 2.5, 8)
	var n := r.size.y - 8.0
	var q := Rect2(r.position + Vector2(4, 4), Vector2(n, n))
	var face := int(o.face)
	c.draw_texture_rect_region(Card.ART, q, Rect2((face % 13) * Card.W + 17, (face / 13) * (Card.H + Card.SIDE) + 30, 42, 42), Color.WHITE if not out else Color(0.5, 0.5, 0.55))
	Look.corners(c, q, paper, 7.0)
	var w := r.size.x - n - 14.0
	var nm := str(o.name) if rnd == 0 else (str(o.name).get_slice(" ", 0) if id != "halloran" and id != "mother" else str(o.name).get_slice(" ", 1))
	Card.ink(c, Look.FACE, r.position + Vector2(n + 9.0, r.size.y * 0.5 - (1.0 if rnd == 0 else -4.0)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(Look.FACE, nm, w, 12.0 if rnd == 0 else 11.5), Color("#3a2a1c") if not out else Color("#c3beb6"), k)
	if rnd == 0:
		Card.ink(c, Look.FACE, r.position + Vector2(n + 9.0, r.size.y * 0.5 + 12.0), "Out" if out else (AI.LEVELS[o.level].name if not you else "Captain"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#8a5a34") if not out else Color("#9d99a0"), k)
