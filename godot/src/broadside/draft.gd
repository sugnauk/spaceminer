extends RefCounted
## Picking the fleets of a Broadside match (board.gd): ten ships lie on the
## table, and below them the four battles. One of you puts a ship into a battle,
## the other answers it. Tap a ship to read it and see it in its battle, tap it
## again (or "Take it") and it is yours. Your hand lies open to you all along.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const ShipView := preload("res://src/broadside/ship_view.gd")
const Look := preload("res://src/broadside/look.gd")
const Card := preload("res://src/broadside/card.gd")
const LOW := 74.0                # a ship in its battle, before the match
const PREY := {"S": "capital ships", "M": "small ships", "L": "medium ships", "XL": "large ships"}

var b                            # board.gd
var views: Array = []            # ShipView by its place in the pool
var chosen := -1

func _init(board):
	b = board
	for i in range(b.m.pool.size()):
		var v = null
		var id := _id(i)
		var at := _taken(id)
		if id != "":
			v = ShipView.new(b.g, Rules.make(id), false, i)
			v.bare = true
			v.ed = "standard"
			v.pressed.connect(func(): tap(i))
			b.ships.add_child(v)
			if at[0] >= 0:
				v.own(at[0] == 1, at[1])
		views.append(v)
	(func(): place(true)).call_deferred()

## The ship at a place, also when it is taken: the log knows.
func _id(i: int) -> String:
	return b.dealt[i]

func _taken(id: String) -> Array:
	for p in range(2):
		for i in range(b.m.fleets[p].size()):
			if b.m.fleets[p][i].id == id:
				return [p, i]
	return [-1, -1]

## The ship you answer, or null when you go first in this battle.
func foe():
	var n: int = b.m.fleets[0].size()
	return b.m.fleets[1][n] if b.m.fleets[1].size() > n else null

func top() -> float:
	return b.far_y()

func low_y() -> float:
	return b.hand_y() - 16.0 - LOW

func tap(i: int):
	if not b.m.picking() or b.m.pool[i] == "":
		b.inspect(views[i])
		return
	if chosen == i:
		take()
		return
	chosen = i
	b.g.audio.play("tick", Vector2.ZERO)
	place()
	b._words()

func take():
	if chosen >= 0 and b.my_move():
		b.go({"k": "pick", "cards": [], "id": _id(chosen)})

func took(p: int, id: String):
	var i: int = b.dealt.find(id)
	chosen = -1
	views[i].own(p == 1, b.m.fleets[p].size() - 1)
	views[i].flash = 0.6
	views[i].move_to_front()
	b.g.audio.play("slam", Vector2.ZERO, -7.0)

## Where a side's ship lies in battle i: theirs left, yours right.
func cell(p: int, i: int) -> Rect2:
	var x: Vector2 = b.lane_x(i, Rules.FLEET)
	var w := (x.y - 5.0) * 0.5
	return Rect2(x.x + (0.0 if p == 1 else w + 5.0), low_y(), w, LOW)

func place(at_once := false):
	var w: float = (b.board_w() - 8.0) / 5.0
	var h := (low_y() - 17.0 - top()) * 0.5
	var against = foe()
	for i in range(views.size()):
		var v = views[i]
		var at := _taken(_id(i))
		v.k = b.k
		if at[0] >= 0:
			var c := cell(at[0], at[1])
			v.to = c.position
			v.goal = c.size
			v.set_mood("")
			v.tell = ""
		else:
			v.to = Vector2(7.0 + w * (i % 5), top() + h * (i / 5) - (3.0 if i == chosen else 0.0))
			v.goal = Vector2(w - 5.0, h - 6.0)
			v.words = i == chosen
			var preys: bool = against != null and Rules.hunts(v.s, against)
			var feared: bool = against != null and Rules.hunts(against, v.s)
			v.tell = "Hunts it +%d" % Rules.HUNT if preys else ("Its prey" if feared else str(Ships.SIZES.get(v.s.cls, "")))
			v.tint_ = "mine" if preys else ("theirs" if feared else "dim")
			v.set_mood("can" if i == chosen else "")
		if at_once:
			v.position = v.to
			v.size = v.goal
		v.queue_redraw()

func words() -> Array:
	if b.m.turn == 1:
		return ["Their pick", "They look over what is left."]
	if chosen >= 0:
		var s = views[chosen].s
		return [str(Ships.card(s.id).name), "%s: hunts %s, +%d. Tap it again to take it." % [Ships.SIZES.get(s.cls, ""), PREY[s.cls], Rules.HUNT]]
	if foe() != null:
		return ["Answer it", "Pick the ship that faces %s." % Ships.card(foe().id).name]
	return ["Your pick", "You go first in this battle. They will answer it."]

## The four battles, with who picks now.
func draw(c: Control):
	var f: Font = Look.FACE
	var now: int = mini(b.m.fleets[0].size(), b.m.fleets[1].size())
	for i in range(Rules.FLEET):
		var x: Vector2 = b.lane_x(i, Rules.FLEET)
		Look.tray(c, Rect2(x.x - 3, low_y() - 14.0, x.y + 6, LOW + 18.0), 11)
		Card.ink(c, f, Vector2(x.x, low_y() - 3.5), "Battle %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, x.y, 8.5, Look.col("head") if i == now else Look.col("dim"), b.k)
		for p in range(2):
			if b.m.fleets[p].size() > i:
				continue
			var r := cell(p, i)
			var on: bool = i == now and b.m.turn == p and b.m.picking()
			var tint: Color = Look.col("mine") if p == 0 else Look.col("theirs")
			Look.plate(c, r, Color(tint, 0.14 if on else 0.03), Color(tint, 0.9 if on else 0.22), 1, 8)
			Card.ink(c, f, r.position + Vector2(0, LOW * 0.5 + 3.0), "You" if p == 0 else "Them", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, Color(tint.lightened(0.3), 1.0 if on else 0.5), b.k)

## Both fleets stand: the ships that nobody took go, the others take their places.
func done():
	for i in range(views.size()):
		var at := _taken(_id(i))
		if at[0] < 0:
			views[i].queue_free()
	var l := [[], []]
	for p in range(2):
		for s in b.m.fleets[p]:
			var v = views[b.dealt.find(s.id)]
			v.s = s
			v.bare = false
			v.words = false
			v.tell = ""
			v.pressed.connect(func(): b.tap_ship(v))
			l[p].append(v)
	return l
