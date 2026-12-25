extends Control
## The album of Broadside cards at a table (album.gd holds them): every ship in
## the game sorted five ways, an outline for the ones you lack, one card with
## its editions, and packs for credits.

const Edition := preload("res://src/broadside/edition.gd")
const Album := preload("res://src/broadside/album.gd")
const Tile := preload("res://src/broadside/album_tile.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Card := preload("res://src/broadside/card.gd")
const ShipArt := preload("res://src/broadside/ship_art.gd")
const Look := preload("res://src/broadside/look.gd")
const Style := preload("res://src/ui/ui_style.gd")

const SORTS := [["yours", "Yours"], ["maker", "Maker"], ["class", "Class"], ["deck", "Deck"], ["rarity", "Rarity"], ["looks", "Table"]]

var b                            # board.gd
var g
var album
var by := "yours"
var group := ""
var frame: PanelContainer
var card := ""                   # the ship being looked at
var got: Array = []              # out of the pack just opened

func _init(board):
	b = board
	g = b.g
	album = b.table.album
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.03, 0.5))

func layout():
	build()

## The groups of a way to sort: [[name, [ship ids]]].
func groups(way: String) -> Array:
	var ids := Ships.ids()
	var l: Array = []
	match way:
		"yours":
			var mine: Array = g.S.hull_owned.map(func(h): return str(g.db.hull(int(h)).key))
			l = [["New", ids.filter(func(i): return album.st().fresh.has(i))],
				["Your cards", ids.filter(func(i): return album.has(i))],
				["Special editions", ids.filter(func(i): return album.owned(i).any(func(e): return e != "standard"))],
["Ships you own", ids.filter(func(i): return mine.has(i))],
				["Still missing", ids.filter(func(i): return not album.has(i))]]
			l = l.filter(func(q): return not q[1].is_empty() or q[0] == "Your cards")
		"maker":
			var m := {}
			for i in ids:
				m.get_or_add(str(Ships.card(i).brand), []).append(i)
			l = m.keys().map(func(k): return [k, m[k]])
		"class":
			for c in Ships.SIZES:
				l.append([str(Ships.SIZES[c]), ids.filter(func(i): return Ships.card(i).cls == c)])
		"deck":
			for k in Ships.DECKS:
				if k != "galactic":
					l.append([str(Ships.DECKS[k][0]), Ships.deck(k)])
		"rarity":
			for n in range(Album.RARITY.size()):
				l.append([Album.RARITY[n], ids.filter(func(i): return Album.rarity(Ships.card(i)) == n)])
	return l.filter(func(q): return q[0] == "Your cards" or not q[1].is_empty())

func _new_frame() -> VBoxContainer:
	if frame != null:
		remove_child(frame)
		frame.queue_free()
	frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.frame(b.TINT))
	add_child(frame)
	frame.size = Vector2(minf(size.x - 16.0, 760.0 if g.touch else 1080.0), minf(size.y - 14.0, 440.0 if g.touch else 620.0))
	frame.position = ((size - frame.size) * 0.5).round()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	frame.add_child(v)
	return v

func _tick():
	g.audio.play("tick", Vector2.ZERO)

func build():
	ShipArt.clear()
	Edition.clear()
	if not got.is_empty():
		_pack()
	elif card != "":
		_one()
	else:
		_grid()
	Look.dress(self)

func _pack_button() -> Button:
	return Look.action_bar(g, "Buy a pack: %d cr" % Album.PACK, func():
		got = album.buy()
		g.audio.play("achievement" if got.any(func(c): return c.ed != "standard") else "place", Vector2.ZERO)
		build(), b.TINT, "", false, not album.can_buy(), "Three cards. You have %d cr." % int(g.S.credits))

func _grid():
	var v := _new_frame()
	var w := frame.size.x - 28.0
	var ids := Ships.ids()
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(Look.caps(g, "YOUR CARDS", b.TINT, 16))
	var n: Label = g.ui.lbl("%d of %d ships" % [album.count(ids), ids.size()], 8, g.ui.C_TEXT)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(n)
	v.add_child(Look.tab_strip(g, SORTS, by, b.TINT, func(k):
		by = k
		group = ""
		_tick()
		build()))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	if by == "looks":
		_looks(cols, w)
		_foot(v)
		return
	var l := groups(by)
	if not l.any(func(q): return q[0] == group):
		group = l[0][0]
	var lw := w * 0.27
	var left := _scroll(cols, lw)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(col)
	var here: Array = []
	for q in l:
		if q[0] == group:
			here = q[1]
		var have: int = album.count(q[1])
		var x: Button = Look.list_row(g, str(q[0]), _how_many(q), g.ui.C_DIM if have < q[1].size() or have == 0 else Style.GOOD, b.TINT, q[0] == group, func():
			group = q[0]
			_tick()
			build())
		x.clip_text = true               # makers with long names don't widen the page
		x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		x.tooltip_text = str(q[0])
		col.add_child(x)
	var room := w - lw - 12.0 - 14.0
	var many := maxi(2, int((room + 8.0) / (118.0 if g.touch else 138.0)))
	var tw := floorf((room - (many - 1) * 8.0) / many)
	var right := _scroll(cols, 0.0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if here.is_empty():
		right.add_child(g.ui.wrap_lbl("No cards yet. Win a match, open a pack, or keep your eyes open out there: pirates, wrecks, contracts and landmarks all hold some.\n\nCards change how your ships look on the table. They never make you stronger.", 8, g.ui.C_TEXT, room))
	else:
		ShipArt.load_all(g, here.map(func(i): return Ships.card(i)))
		var grid := GridContainer.new()
		grid.columns = many
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		right.add_child(grid)
		for i in here:
			var x := Tile.new(g, Ships.card(i), album.look(i) if album.has(i) else "", tw, "", true)
			x.fresh = album.st().fresh.has(i)
			x.mouse_filter = Control.MOUSE_FILTER_PASS       # so the list scrolls under a thumb
			x.pressed.connect(func():
				card = i
				album.st().fresh.erase(i)
				_tick()
				build())
			grid.add_child(x)
	_foot(v)

func _foot(v: VBoxContainer):
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	foot.add_child(Look.action_bar(g, "Back", b.setup, b.TINT))
	foot.add_child(_pack_button())

## Card backs and tables, opened by how many ships you have a card of.
func _looks(cols: HBoxContainer, w: float):
	for q in [["back", "CARD BACKS", Album.BACKS], ["felt", "TABLES", Album.FELTS]]:
		var col := VBoxContainer.new()
		cols.add_child(col)
		col.add_child(Look.caps(g, q[1], b.TINT))
		var sc := _scroll(col, (w - 12.0) * 0.5)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(v)
		for i in range(q[2].size()):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			v.add_child(row)
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(34, 50)
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var can: bool = album.open(q[2], i)
			pic.draw.connect(func(): _swatch(pic, q[0], i, can))
			row.add_child(pic)
			var on: bool = album.chosen(q[0]) == i
			row.add_child(Look.list_row(g, str(q[2][i][0]), ("In use" if on else "Tap to use") if can else ("Every ship there is" if int(q[2][i][1]) < 0 else "With cards of %d ships" % int(q[2][i][1])), Style.GOLD if on else g.ui.C_DIM, b.TINT, on, func():
				album.choose(q[0], i)
				b.dress()
				_tick()
				build(), not can))

func _swatch(c: Control, what: String, i: int, can: bool):
	var r := Rect2(Vector2.ZERO, Vector2(34, 50))
	var dim := Color.WHITE if can else Color(0.4, 0.42, 0.48)
	if what == "back":
		c.draw_texture_rect_region(Card.ART, r, Card.back_rect(i), dim)
		return
	var f: Array = Album.FELTS[i]
	Look.plate(c, r, Color(f[2]).lightened(0.12) * dim, Color("#4b5468") * dim, 2, 8)
	Look.plate(c, r.grow(-4), Color(0, 0, 0, 0), Color(f[3]) * dim, 1, 5)

func _how_many(q: Array) -> String:
	var n: int = q[1].size()
	var have: int = album.count(q[1])
	if by == "yours" and q[0] != "Ships you own":
		return "None yet" if n == 0 else ("1 ship" if n == 1 else "%d ships" % n)
	return "All %d" % n if have == n else "%d of %d" % [have, n]

func _scroll(box: Control, w: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size.x = w
	box.add_child(sc)
	return sc

## One ship: the card large, and its ten editions.
func _one():
	var v := _new_frame()
	var w := frame.size.x - 28.0
	var d := Ships.card(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var lw := floorf(w * 0.47)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 5)
	row.add_child(left)
	var on: String = album.look(card) if album.has(card) else ""
	left.add_child(Tile.new(g, d, on, minf(lw, (frame.size.y - 150.0) / 0.6)))
	left.add_child(g.ui.wrap_lbl("%s  ·  %s  ·  %s" % [d.brand, Ships.SIZES[d.cls], d.role], 8, Tile.RARE[Album.rarity(d)], lw))
	left.add_child(g.ui.wrap_lbl("%s. %s" % [Ships.ABILITIES[d.ab].short, d.text], 8, Style.GOLD, lw))
	left.add_child(g.ui.wrap_lbl(str(d.words), 8, g.ui.C_DIM, lw))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	right.add_child(Look.caps(g, "EDITIONS", b.TINT))
	var sc := _scroll(right, 0.0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var chosen: Button = null
	for e in Album.EDITIONS:
		var have: bool = album.has(card, e)
		var x: Button = Look.list_row(g, str(Album.EDITIONS[e][0]), str(Album.EDITIONS[e][1]) if have else str(Album.EDITIONS[e][2]), Style.GOLD if e == on else g.ui.C_DIM, b.TINT, e == on, func():
			album.set_look(card, e)
			_tick()
			build(), not have)
		col.add_child(x)
		if e == on:
			chosen = x
	if chosen != null:
		(func():
			if is_instance_valid(chosen):
				sc.ensure_control_visible(chosen)).call_deferred()
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	foot.add_child(Look.action_bar(g, "Back to the album", func():
		card = ""
		_tick()
		build(), b.TINT))

func _pack():
	var v := _new_frame()
	v.add_child(Look.caps(g, "A PACK OF THREE", b.TINT, 16))
	for i in range(2):
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		if i == 0:
			v.add_child(Tile.row(g, got, minf(210.0 if g.touch else 290.0, (frame.size.x - 60.0) / 3.0)))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	foot.add_child(Look.action_bar(g, "Back to the album", func():
		got = []
		_tick()
		build(), b.TINT))
	foot.add_child(_pack_button())
