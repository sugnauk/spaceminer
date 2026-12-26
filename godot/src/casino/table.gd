extends Control
## A table of the casino up close: the cloth, your chips along the foot, your
## credits at the top, and what is common to all games. orbit_table.gd is the
## pattern for one: it lays out its `spots` (where a chip can go), draws, and
## plays. Opened as a modal by the hall (stations/casino_deck.gd).
##
## Tap a chip to hold it and a spot to put it there; the black one is all you have
## left. Keys: 1 to 6 for the chips, space or enter for the lit button.

signal closed

const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const House := preload("res://src/casino/casino.gd")
const FACE: Font = Look.FACE
const GOLD := Color("#f0c274")
const PALE := Color("#f7efe0")
const DIM := Color("#b9a893")
const EMBER := Color("#c4352f")
const ICE := Color("#2c5f9e")
const NIGHT := Color("#0d0a14")
const CHIP_COLS := ["#d9d2c4", "#c4453a", "#3f79c9", "#3d9a63", "#8a55c0"]
const SEATS := {"redline": Vector2(0, 40)}         # the games played at their table in the hall, and where you sit there
const TOP := 20.3                 # how high a table is
const CHIP_H := 1.5               # and a chip on it
const FINE := 10.0                # what is drawn on a table: so many pixels to a unit of the hall
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const LOW := 520.0                # a screen this high (a phone) shows things at their own size, a higher one larger

var g
var house                        # casino.gd
var id := ""
var room = null                  # the hall, when you sit in it
var place := Vector2.ZERO        # and the middle of your table there
var desk: Node2D                 # lies on the table: back, live and what the game adds
var hud: Control                 # your chips and credits, on the screen
var cloth: ColorRect
var back: Control                # drawn when the size changes
var live: Control                # drawn every frame
var out: Button
var bar: HBoxContainer
var seen := Vector2.ZERO
var k := 1.0                     # how much larger
var top := 44.0                  # the bar at the top
var foot := 72.0                 # and the rail your chips lie on
var inset := Vector3.ZERO
var area := Rect2()              # what is left for the game itself
var spots := {}                  # key -> Rect2
var bets := {}                   # key -> credits put down and not yet played
var before := {}                 # what you played last
var chip := 0                    # which one you hold; 5: everything
var chips: Array = []
var owed := 0.0                  # won already, but the wheel still turns
var words := ""
var words_col := PALE
var words_t := 0.0
var pops: Array = []             # {p, text, col, t}
var main := Callable()           # the lit button
var t := 0.0
var _last := []                  # the buttons as they are

func _init(game, id_: String):
	g = game
	house = g.casino
	id = id_
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, GOLD)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it
	cloth = ColorRect.new()
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloth.material = ShaderMaterial.new()
	cloth.material.shader = preload("res://shaders/card_table.gdshader")
	var c := felt()
	cloth.material.set_shader_parameter("fill", c)
	cloth.material.set_shader_parameter("lamp", Color("#ffb869"))
	cloth.material.set_shader_parameter("thread", Color("#c89a54"))
	add_child(cloth)
	if SEATS.has(id):
		desk = Node2D.new()
		add_child(desk)
	back = _layer(_draw_back, desk)
	live = _layer(_draw_live, desk)
	hud = _layer(_draw_hud) if desk != null else live
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 7)
	add_child(bar)
	out = Look.action_bar(g, "Leave", close, GOLD, "", false)
	add_child(out)
	chips = house.chips()
	chip = clampi(chips.find(float(house.st().chip)), 0, 4) if chips.has(float(house.st().chip)) else mini(1, chips.size() - 1)

func felt() -> Color:
	return Color("#4c1420")

func _layer(draw: Callable, on: Node = null) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draw)
	(self if on == null else on).add_child(c)
	return c

## Sit down at the table at p in the hall: what lies on it is drawn there.
func sit(hall, p: Vector2):
	room = hall
	place = p
	remove_child(desk)
	room.world.add_child(desk)
	cloth.visible = false

## Where a point of the screen is on the table, and the other way round.
func on_desk(p: Vector2) -> Vector2:
	return desk.get_global_transform_with_canvas().affine_inverse() * p

func on_screen(p: Vector2) -> Vector2:
	return desk.get_global_transform_with_canvas() * p

func _put_desk():
	if room == null:                 # no hall about it (dev, tests)
		desk.position = seen * 0.5 - Vector2(0, 20.0 * k)
		desk.scale = Vector2(0.9, 0.9) * k
		return
	var low: float = room.floor_z(place)
	desk.position = place - Vector2(0, (low + TOP) * room.vox.view_tan)
	desk.scale = Vector2.ONE / FINE
	room.gaze = place - Vector2(0, low * room.vox.view_tan - 2.0)
	FootZoom.level = minf(seen.x * 0.48 / 94.0, (seen.y - foot) * 0.68 / 66.0) / room.ZOOM

func _ready():
	Notch.ask(true)
	_place()
	begin()

func _exit_tree():
	Notch.ask(false)
	if room != null and is_instance_valid(desk):
		desk.queue_free()

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	k = clampf(minf(seen.y / LOW, seen.x / 900.0), 0.8, 2.0)
	top = 44.0 * k
	foot = 70.0 * k
	area = Rect2(inset.x + 14.0, top + 6.0, seen.x - inset.x - inset.y - 28.0, seen.y - inset.z - top - foot - 14.0)
	cloth.size = seen
	cloth.material.set_shader_parameter("px", seen * 2.0)
	cloth.material.set_shader_parameter("rail", foot + inset.z)
	for c in [back, live, hud]:
		c.size = seen
	if desk != null:
		_put_desk()
	out.custom_minimum_size = Vector2(66, 34) * k
	out.add_theme_font_size_override("font_size", int(15.0 * k))
	out.size = out.get_combined_minimum_size()
	out.position = Vector2(inset.x + 12.0, (top - out.size.y) * 0.5)
	bar.position = Vector2(chip_at(5).x + 34.0 * k, seen.y - inset.z - foot + 14.0 * k)
	bar.size = Vector2(seen.x - inset.y - 14.0 - bar.position.x, 44.0 * k)
	_last = []
	refresh()
	lay()
	back.queue_redraw()

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	dt = minf(dt, 0.05)
	if room != null:
		_put_desk()
	t += dt
	words_t += dt
	for p in pops:
		p.t += dt
	pops = pops.filter(func(p): return p.t < 1.6)
	play(dt)
	if room != null:
		room.piles.clear()
	live.queue_redraw()
	hud.queue_redraw()

# ------------------------------------------------------- what a game fills in

func begin():
	pass

func lay():
	pass

func play(_dt: float):
	pass

func draw_back(_ci: Control):
	pass

func draw_live(_ci: Control):
	pass

## May a chip go on this spot now?
func takes(_key: String) -> bool:
	return true

## A tap that was on no chip and no spot (to hurry things along).
func tapped(_p: Vector2):
	pass

## Something changed: put up the buttons that fit.
func refresh():
	pass

# ---------------------------------------------------------------------- bets

func put_down() -> float:
	var n := 0.0
	for b in bets:
		n += float(bets[b])
	return n

## What you have left to put down.
func left() -> float:
	return maxf(0.0, house.purse() - owed - put_down())

func lay_chip(key: String):
	if not takes(key):
		g.audio.play("dry", Vector2.ZERO)
		return
	var n: float = left() if chip == 5 else float(chips[chip])
	if n <= 0.0 or n > left():
		say("You have %s cr left" % House.full(left()), Color("#ff9a7a"))
		g.audio.play("dry", Vector2.ZERO)
		return
	bets[key] = float(bets.get(key, 0.0)) + n
	g.audio.play("place", Vector2.ZERO)
	refresh()

func clear():
	bets.clear()
	g.audio.play("tick", Vector2.ZERO)
	refresh()

## The same bets as last time, or as much of them as the rules allow now.
func again():
	var sum := 0.0
	for b in before:
		sum += float(before[b])
	if sum <= 0.0 or sum > house.purse() - owed:
		say("You have %s cr left" % House.full(left()), Color("#ff9a7a"))
		return
	bets = before.duplicate()
	g.audio.play("place", Vector2.ZERO)
	refresh()

func say(text: String, col := PALE):
	words = text
	words_col = col
	words_t = 0.0

func pop(p: Vector2, text: String, col := GOLD):
	pops.append({"p": p, "text": text, "col": col, "t": 0.0})

## What came of it, said and heard. put: what was on it, got: what came back.
func result(what: String, put: float, got: float, p: Vector2):
	owed = 0.0
	if got > put:
		say("%s. You win %s cr" % [what, House.full(got - put)], GOLD)
		pop(p, "+" + House.full(got - put))
		g.audio.play("achievement" if got >= put * 8.0 else "deliver", Vector2.ZERO)
	elif got == put and put > 0.0:
		say("%s. Your bet comes back" % what)
	elif put > 0.0:
		say("%s. %s" % [what, "%s cr come back" % House.full(got) if got > 0.0 else "The house takes %s cr" % House.full(put)], DIM)
	else:
		say(what)
	chips = house.chips()
	chip = chip if chip == 5 else mini(chip, chips.size() - 1)

## [text, what it does, lit, off]
func buttons(list: Array):
	var now := list.map(func(b): return [b[0], b.size() > 2 and b[2], b.size() > 3 and b[3]])
	main = Callable()
	for b in list:
		if b.size() > 2 and b[2] and not (b.size() > 3 and b[3]):
			main = b[1]
	if now == _last:
		return
	_last = now
	for c in bar.get_children():
		bar.remove_child(c)
		c.queue_free()
	for b in list:
		var w: Button = Look.action_bar(g, b[0], b[1], GOLD, "", b.size() > 2 and b[2], b.size() > 3 and b[3])
		w.size_flags_horizontal = Control.SIZE_SHRINK_END
		w.custom_minimum_size = Vector2(116.0 if b.size() > 2 and b[2] else 74.0, 44.0) * k
		w.add_theme_font_size_override("font_size", int(15.0 * k))
		w.focus_mode = Control.FOCUS_NONE
		bar.add_child(w)

# --------------------------------------------------------------------- input

func chip_at(i: int) -> Vector2:
	return Vector2(inset.x + 14.0 + (24.0 + i * 50.0) * k, seen.y - inset.z - foot * 0.5 + (2.0 - (5.0 if i == chip else 0.0)) * k)

func _gui_input(e: InputEvent):
	if not (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	accept_event()
	if e.button_index == MOUSE_BUTTON_LEFT:
		for i in range(6):
			if (i == 5 or i < chips.size()) and e.position.distance_to(chip_at(i)) < 25.0 * k:
				hold(i)
				return
	var p: Vector2 = on_desk(e.position) if desk != null else e.position
	for s in spots:
		if (spots[s] as Rect2).has_point(p):
			if e.button_index == MOUSE_BUTTON_RIGHT:
				bets.erase(s)
				refresh()
			else:
				lay_chip(s)
			return
	tapped(e.position)

func hold(i: int):
	chip = i
	if i < 5:
		house.st().chip = chips[i]
	g.audio.play("tick", Vector2.ZERO)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
	elif g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		if main.is_valid():
			main.call()
		else:
			tapped(Vector2(-1, -1))
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_6:
		get_viewport().set_input_as_handled()
		var i: int = e.keycode - KEY_1
		if i == 5 or i < chips.size():
			hold(i)

func close():
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()

# ------------------------------------------------------------------- drawing

## Words with their middle at the height of p. px is their size on a phone.
func write(ci: CanvasItem, p: Vector2, text: String, px: float, col := PALE, align := HORIZONTAL_ALIGNMENT_CENTER, w := 0.0, line := 0):
	var fs := roundi(px * k)
	var tw := w if w > 0.0 else FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 4.0
	var x := p.x - (tw * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (tw if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	var at := Vector2(x, p.y + fs * 0.34)
	if line > 0:
		ci.draw_string_outline(FACE, at, text, align, tw, fs, roundi(line * k), Color(0.03, 0.02, 0.05, 0.9 * col.a))
	ci.draw_string(FACE, at, text, align, tw, fs, col)

## A line sewn into the cloth, with something written in it.
func box(ci: CanvasItem, r: Rect2, text := "", px := 14, fill := Color(0, 0, 0, 0.16), ink := PALE, line := Color(0.94, 0.76, 0.45, 0.55)):
	ci.draw_style_box(Look.box(fill, line, 1, 9), r)
	if text != "":
		write(ci, r.get_center(), text, px, ink)

func draw_chip(ci: CanvasItem, p: Vector2, i: int, text: String, r := 21.0):
	Look.chip(ci, p, Color("#17141f") if i == 5 else Color(CHIP_COLS[i % 5]), r * k)
	write(ci, p, text, int(r * (0.62 if text.length() < 4 else 0.52)), GOLD if i == 5 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 3)

## Chips for n credits, a little pile with the sum beside it.
func stack(ci: CanvasItem, p: Vector2, n: float, r := 12.0):
	var e := clampi(int(log(maxf(n, 1.0)) / log(10.0) + 0.001), 0, 9)
	var high := clampi(1 + int(n / pow(10.0, e)) / 3, 1, 4)
	if room != null:                 # real ones, in the hall
		room.piles.append([place + p / FINE, e % 5, high + 1])
		write(ci, p - Vector2(0, (high + 1) * CHIP_H * 9.0 + 6.0), House.short(n), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 6)
		return
	for i in range(high):
		Look.chip(ci, p - Vector2(0, i * 3.0 * k), Color(CHIP_COLS[e % 5]), r * k)
	write(ci, p - Vector2(0, (high - 1) * 3.0 * k), House.short(n), int(r * 0.95), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 4)

func _draw_back():
	if desk != null:
		_flat(draw_back.bind(back))
		return
	back.draw_rect(Rect2(0, 0, seen.x, top), Color(0.03, 0.02, 0.04, 0.62))
	back.draw_rect(Rect2(0, top - 1.0, seen.x, 1.0), Color(GOLD, 0.6))
	write(back, Vector2(seen.x * 0.5, top * 0.5), str(house.GAMES[id].name).to_upper(), 24, GOLD)
	draw_back(back)

## The game's own drawing on the table, in the table's measure.
func _flat(draw: Callable):
	var was := k
	k = 1.0
	draw.call()
	k = was

func _draw_live():
	if desk != null:
		_flat(draw_live.bind(live))
		return
	draw_live(live)
	_draw_rail(live)

func _draw_hud():
	var y := chip_at(5).y
	_plate(Rect2(inset.x + 8.0, y - 60.0 * k, 316.0 * k, 93.0 * k))
	_chips(hud)
	write(hud, Vector2(inset.x + 22.0 * k, y - 45.0 * k), House.full(house.purse() - owed - put_down()) + " CR", 18, PALE, HORIZONTAL_ALIGNMENT_LEFT)
	if put_down() > 0.0:
		write(hud, Vector2(inset.x + 312.0 * k, y - 45.0 * k), "Bet: " + House.full(put_down()), 14, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	if words != "":
		var w := FACE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * k)).x + 40.0 * k
		var p := Vector2(seen.x * 0.5, top * 0.5 + 6.0 * k)
		_plate(Rect2(p - Vector2(w * 0.5, 17.0 * k), Vector2(w, 34.0 * k)))
		write(hud, p, words, 18.0 + 2.0 * maxf(0.0, 1.0 - words_t * 5.0), words_col)

func _plate(r: Rect2):
	hud.draw_style_box(Look.box(Color(0.05, 0.03, 0.05, 0.74), Color(GOLD, 0.4), 1, 12), r)

func _draw_rail(live: Control):
	var r := seen.x - inset.y - 16.0
	write(live, Vector2(r, top * 0.34), House.full(house.purse() - owed - put_down()) + " CR", 19, PALE, HORIZONTAL_ALIGNMENT_RIGHT)
	var down := put_down()
	write(live, Vector2(r, top * 0.76), "On the table: " + House.full(down) if down > 0.0 else "Your credits", 12, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_chips(live)

func _chips(live: Control):
	for i in range(6):
		if i == 5 or i < chips.size():
			if i == chip:
				live.draw_arc(chip_at(i), 25.0 * k, 0, TAU, 32, Color(1.0, 0.85, 0.55, 0.9), 2.0, true)
			draw_chip(live, chip_at(i), i, "ALL" if i == 5 else House.short(chips[i]))
	for p in pops:
		var f: float = p.t / 1.6
		write(live, p.p - Vector2(0, 46.0 * k * (1.0 - pow(1.0 - f, 3.0))), p.text, 30, Color(p.col, 1.0 - f * f), HORIZONTAL_ALIGNMENT_CENTER, 0.0, 6)

## The line that says what is going on.
func draw_words(ci: CanvasItem, p: Vector2, px := 17.0):
	if words != "":
		write(ci, p, words, px + 3.0 * maxf(0.0, 1.0 - words_t * 5.0), words_col, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 5)
