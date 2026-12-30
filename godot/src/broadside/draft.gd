extends RefCounted
## The ships are dealt (board.gd): your four lie on the table, one of every size,
## each with its special move written on it. Tap one to throw it back for the
## spare ship of its size, unseen, or keep them all. Then theirs show too.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const ShipView := preload("res://src/broadside/ship_view.gd")
const Look := preload("res://src/broadside/look.gd")
const Card := preload("res://src/broadside/card.gd")
const HEAD := 13.0               # the line over a ship
const BIG := Vector2(230, 260)   # a ship card at most

var b                            # board.gd
var views: Array = []            # a ShipView by size
var back := -1                   # the one you throw back

func _init(board):
	b = board
	for i in range(Rules.FLEET):
		views.append(_view(i))
	(func():
		if b.draft == self:
			place(true)).call_deferred()

func _view(i: int) -> ShipView:
	var v := ShipView.new(b.g, b.m.fleets[0][i], false, i)
	v.bare = true
	v.pressed.connect(func(): tap(i))
	b.ships.add_child(v)
	return v

## The new ship lies where the one you threw back was.
func got():
	var i := back
	back = -1
	views[i].queue_free()
	views[i] = _view(i)
	views[i].flash = 1.0
	place(true)

func drop_all():
	for v in views:
		v.queue_free()
	views = []

func tap(i: int):
	if b.m == null or not b.m.picking() or b.m.turn != 0 or b.over_ != null:
		return
	back = -1 if back == i else i
	views[i].flash = 0.4
	b.g.audio.play("tick", Vector2.ZERO)
	place()
	b._words()

func take():
	b.go({"k": "pick", "ship": back})

## Where the ship of a size lies.
func spot(n: int) -> Rect2:
	var w: float = (b.board_w() - 14.0) / Rules.FLEET
	var h: float = b.hand_y() + 30.0 - b.far_y()
	var z := Vector2(minf(w - 12.0, BIG.x), minf(h - HEAD - 10.0, BIG.y))
	return Rect2(Vector2(5.0 + w * n + (w - z.x) * 0.5, b.far_y() + HEAD + (h - HEAD - z.y) * 0.5), z)

func place(at_once := false):
	for n in range(views.size()):
		var v = views[n]
		var r := spot(n)
		v.k = b.k
		v.to = r.position - Vector2(0, 6.0 if back == n else 0.0)
		v.goal = r.size
		v.set_mood("can" if back == n else "")
		if at_once:
			v.position = v.to
			v.size = v.goal
		v.queue_redraw()

func words() -> Array:
	if b.m.turn == 1:
		return ["Their ships", "%s looks at theirs." % b.who_name()]
	return ["Your ships", "Tap one to throw it back for another of its size, unseen. Each has one special move a match."]

## What the tile by your hand says.
func act() -> Array:
	if back < 0:
		return ["Keep all four", "and deal the cards", take]
	return ["Throw it back", "%s, for another" % views[back].d.name, take]

func draw(c: Control):
	for n in range(Rules.FLEET):
		var r := spot(n)
		Look.tray(c, Rect2(r.position - Vector2(5, HEAD + 2.0), r.size + Vector2(10, HEAD + 8.0)), 11)
		Card.ink(c, Look.FACE, r.position + Vector2(0, -4.0), Ships.SIZES[Ships.ORDER[n]], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Look.col("head"), b.k)

func done():
	drop_all()
