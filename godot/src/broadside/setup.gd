extends Control
## Before a match of Broadside: who you play, for how much, and the ships.

const People := preload("res://src/broadside/people.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")
const Tile := preload("res://src/broadside/album_tile.gd")
const Card := preload("res://src/broadside/card.gd")
const Look := preload("res://src/broadside/look.gd")
const Style := preload("res://src/ui/ui_style.gd")

var b                            # board.gd
var g
var who := "pip"
var stake := 0
var frame: PanelContainer

func _init(board):
	b = board
	g = b.g
	who = str(b.table.st().who)
	if b.host != "" and not who in b.hosts:
		who = b.host
	if not who in names():           # last played at a cup, or not aboard any more
		who = names()[0] if b.host != "" else "pip"
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.03, 0.5))

func layout():
	build()

## Who there is to play: those at this table, or anybody, your crew first when they live here.
func names() -> Array:
	if b.host != "":
		return b.hosts
	var life = b.room.get("mates") if b.room != null else null
	return (life.folk.map(func(x): return People.mate(x.c)) if life != null else []) + People.LIST.keys()

func pick(w: String):
	who = w
	stake = 0
	g.audio.play("tick", Vector2.ZERO)
	build()

func _list(box: Control, w: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size.x = w
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	sc.add_child(v)
	box.add_child(sc)
	return v

func build():
	var keep := [0, 0]
	if frame != null:
		var i := 0
		for sc in frame.find_children("*", "ScrollContainer", true, false):
			if i < 2:
				keep[i] = sc.scroll_vertical
			i += 1
		frame.queue_free()
		remove_child(frame)
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.frame(b.TINT))
	add_child(frame)
	frame.size = Vector2(minf(size.x - 16.0, 760.0 if g.touch else 1080.0), minf(size.y - 14.0, 440.0 if g.touch else 620.0))
	frame.position = ((size - frame.size) * 0.5).round()
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	frame.add_child(cols)
	var w := frame.size.x - 28.0
	var one := VBoxContainer.new()
	cols.add_child(one)
	one.add_child(Look.caps(g, "WHO TO PLAY" if b.host == "" else "AT THIS TABLE", b.TINT))
	var l1 := _list(one, w * 0.25)
	for k in names():
		var o: Dictionary = People.who(k)
		l1.add_child(Look.list_row(g, str(o.name), "%s  ·  %s" % [AI.LEVELS[o.level].name, o.job], g.ui.C_DIM, b.TINT, k == who, func(): pick(k)))
	var two := VBoxContainer.new()
	cols.add_child(two)
	two.add_child(Look.caps(g, "THE SHIPS: YOU EACH TAKE ONE OF EVERY SIZE", b.TINT))
	var sw := w * 0.38
	var l2 := _list(two, sw)
	var tile := floorf((sw - 22.0) / 3.0)
	for cls in Ships.ORDER:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 5)
		l2.add_child(line)
		for id in Ships.of(cls):
			var x := Tile.new(g, Ships.card(id), b.table.album.look(id), tile, str(Ships.SIZES[cls]), true)
			x.mouse_filter = Control.MOUSE_FILTER_PASS       # so the list scrolls under a thumb
			x.pressed.connect(func():
				b.album_page()
				b.over_.card = id
				b.over_.build())
			line.add_child(x)
	var three := VBoxContainer.new()
	three.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	three.add_theme_constant_override("separation", 6)
	cols.add_child(three)
	var tw := w * 0.37 - 28.0
	var o: Dictionary = People.who(who)
	three.add_child(Look.caps(g, "BROADSIDE", b.TINT, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	three.add_child(row)
	var face := Control.new()
	face.custom_minimum_size = Vector2(46, 80)
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.draw.connect(func():
		face.draw_texture_rect_region(Card.ART, Rect2(0, 0, 44, 83), Rect2((int(o.face) % 13) * Card.W + 17, (int(o.face) / 13) * (Card.H + Card.SIDE) + 4, 42, 79))
		Look.corners(face, Rect2(0, 0, 44, 83), Look.col("page"), 7.0))
	row.add_child(face)
	var ab := VBoxContainer.new()
	row.add_child(ab)
	ab.add_child(g.ui.wrap_lbl(str(o.name), 16, Color.WHITE, tw - 60.0))
	ab.add_child(g.ui.wrap_lbl(str(o.about), 8, g.ui.C_TEXT, tw - 60.0))
	var ta: Array = b.table.tally(who)
	ab.add_child(g.ui.wrap_lbl("Won %d, lost %d, drawn %d" % ta if ta != [0, 0, 0] else "You haven't played yet", 8, g.ui.C_DIM, tw - 60.0))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	three.add_child(gap)
	var can: Array = b.table.stakes(who)
	if not can.has(stake):
		stake = 0
	var top := HBoxContainer.new()
	top.add_child(Look.action_bar(g, "Lesson", b.teach, b.TINT, "", not bool(b.table.st().get("taught", false)) and ta == [0, 0, 0], false, "Learn to play"))
	var fresh: int = b.table.st().fresh.size()
	top.add_child(Look.action_bar(g, "Cards" if fresh == 0 else "Cards: %d new" % fresh, b.album_page, b.TINT, "", fresh > 0, false, "Your collection"))
	three.add_child(top)
	three.add_child(Look.action_bar(g, "For fun" if stake == 0 else "For %d cr each" % stake, func():
		stake = can[(can.find(stake) + 1) % can.size()]
		g.audio.play("tick", Vector2.ZERO)
		build(), b.TINT, "", false, can.size() < 2, "Tap to change what you both put in"))
	three.add_child(Look.action_bar(g, "Deal", func(): b.deal(who, stake), b.TINT))
	var last := HBoxContainer.new()
	last.add_child(Look.action_bar(g, "Rules", b.rules_page, b.TINT, "", false))
	last.add_child(Look.action_bar(g, "Leave", b.close, b.TINT, "", false))
	three.add_child(last)
	Look.dress(self)
	var i := 0
	for sc in [l1.get_parent(), l2.get_parent()]:
		var at: int = keep[i]
		(func(): sc.scroll_vertical = at).call_deferred()
		i += 1
