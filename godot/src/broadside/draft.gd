extends RefCounted
## Picking your fleet for a Broadside match (board.gd): the twelve ships lie on
## the table, three of a size together, each with its special move written on it.
## Take one of every size; the ones you had last time lie ready. The other player
## then takes theirs from what is left.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const ShipView := preload("res://src/broadside/ship_view.gd")
const Look := preload("res://src/broadside/look.gd")
const Card := preload("res://src/broadside/card.gd")
const HEAD := 13.0               # the line over three ships of a size

var b                            # board.gd
var views := {}                  # id -> ShipView
var fleet: Array = []            # the four you have now

func _init(board):
	b = board
	var last: Array = b.table.st().get("fleet", [])
	for i in range(Rules.FLEET):
		var l: Array = Ships.of(Ships.ORDER[i])
		fleet.append(str(last[i]) if i < last.size() and l.has(str(last[i])) else l[0])
		for id in l:
			var v := ShipView.new(b.g, Rules.Ship.new(id), false, i)
			v.bare = true
			v.pressed.connect(func(): tap(id))
			b.ships.add_child(v)
			views[id] = v
	(func():
		if b.draft == self:
			place(true)).call_deferred()

func drop_all():
	for id in views:
		views[id].queue_free()
	views = {}

func tap(id: String):
	if b.m == null or not b.m.picking() or b.m.turn != 0 or b.over_ != null:
		return
	var i: int = Ships.ORDER.find(Ships.CARDS[id].cls)
	if fleet[i] == id:
		b.inspect(views[id])
		return
	fleet[i] = id
	views[id].flash = 0.4
	b.g.audio.play("tick", Vector2.ZERO)
	place()
	b._words()

func take():
	b.go({"k": "pick", "ids": fleet.duplicate()})

## Where the three ships of a size lie, two sizes in a row.
func group(n: int) -> Rect2:
	var w: float = (b.board_w() - 14.0) * 0.5
	var h: float = (b.hand_y() + 36.0 - b.far_y()) * 0.5
	return Rect2(5.0 + (w + 4.0) * (n % 2), b.far_y() - 8.0 + h * (n / 2), w, h - 4.0)

func place(at_once := false):
	for n in range(Rules.FLEET):
		var l: Array = Ships.of(Ships.ORDER[n])
		var r := group(n)
		var w := (r.size.x - 4.0) / 3.0
		for i in range(3):
			var v = views[l[i]]
			v.k = b.k
			v.to = r.position + Vector2(4.0 + w * i, HEAD)
			v.goal = Vector2(w - 4.0, r.size.y - HEAD - 4.0)
			v.set_mood("can" if fleet[n] == l[i] else "")
			if at_once:
				v.position = v.to
				v.size = v.goal
			v.queue_redraw()

func words() -> Array:
	if b.m.turn == 1:
		return ["Their pick", "%s takes four of the others." % b.who_name()]
	return ["Your fleet", "Tap one ship of every size. Each has one special move a match."]

func draw(c: Control):
	for n in range(Rules.FLEET):
		var r := group(n)
		Look.tray(c, r, 11)
		Card.ink(c, Look.FACE, r.position + Vector2(0, HEAD - 3.5), "%s: take one" % Ships.SIZES[Ships.ORDER[n]], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Look.col("head"), b.k)

func done():
	drop_all()
