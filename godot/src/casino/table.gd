extends Control
## A table of the casino from your seat: the hall and the dealer before you, the
## cloth, the rail with your chips on it, your credits at the top, and what is
## common to all games. orbit_table.gd is the pattern for one: it lays out its
## `spots` (where a chip can go), draws, and plays. Opened as a modal by the hall
## (stations/casino_deck.gd).
##
## A game draws flat, on `desk`, a picture of its own (`seen` is its size, not the
## screen's), and that picture lies on the table in the room (seat.gd). Three
## views before the same eye, from the back: `far` (the hall, drawn once), `near`
## (the dealer, the cloth, what moves), `fore` (the rail, your chips, drawn again
## when they change). `hud` is what is written on the screen itself.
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
const LOW := 520.0                # a screen this high (a phone) shows things at their own size, a higher one larger
const Seat := preload("res://src/casino/seat.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const T := 20.0                  # how high a table is
const CLOTH := Rect2(-66, -58, 132, 60)      # where the cloth lies
const FINE := 1.4                # its picture's points to one of `seen`

var g
var house                        # casino.gd
var id := ""
var cloth: ColorRect
var back: Control                # drawn when the size changes
var live: Control                # drawn every frame
var pane: SubViewport            # the picture on the table
var desk: Control                # all that is in it
var far: Seat
var near: Seat
var fore: Seat
var mine: Seat                   # your hand, over all of it
var views := {}                  # the two that are kept as pictures: seat -> [SubViewport, frames still to draw]
var hud: Control
var scr := Vector2.ZERO          # the screen
var sk := 1.0                    # how much larger what is written on it is
var hand := Vector3(11, 9, T + 3.6)           # where your hand lies
var goes := Vector3.ZERO         # what it reaches for
var reach := 9.0                 # s since it set out
var dealer := {}
var dealer_at := Vector3(0, -65, 5)
var dealer_does := ""
var out: Button
var bar: HBoxContainer
var seen := Vector2(1320, 600)      # the picture's size
var k := 1.0                     # how much larger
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
var piles: Array = []            # chips that lie on the cloth now: [where in the picture, credits]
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
	far = _view(true)
	near = _view(false)
	fore = _view(true)
	mine = _view(false)
	views[fore][2].z_index = 1600      # over all of near (seat.gd _order)
	mine.z_index = 1700
	seen = picture()
	pane = SubViewport.new()
	pane.size = Vector2i(seen * FINE)
	pane.size_2d_override = Vector2i(seen)
	pane.size_2d_override_stretch = true
	pane.transparent_bg = true
	pane.disable_3d = true
	pane.gui_disable_input = true
	pane.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(pane)
	desk = Control.new()
	desk.theme = theme
	desk.size = seen
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pane.add_child(desk)
	cloth = ColorRect.new()
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloth.material = ShaderMaterial.new()
	cloth.material.shader = preload("res://shaders/card_table.gdshader")
	cloth.material.set_shader_parameter("fill", felt())
	cloth.material.set_shader_parameter("lamp", Color("#ffb869"))
	cloth.material.set_shader_parameter("thread", Color("#c89a54"))
	cloth.material.set_shader_parameter("rail", 0.0)
	desk.add_child(cloth)
	back = _layer(_draw_back)
	live = _layer(_draw_live)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	hud.z_index = 3300
	add_child(hud)
	bar = HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 7)
	bar.z_index = 3400
	add_child(bar)
	out = Look.action_bar(g, "Leave", close, GOLD, "", false)
	out.z_index = 3400
	add_child(out)
	chips = house.chips()
	chip = clampi(chips.find(float(house.st().chip)), 0, 4) if chips.has(float(house.st().chip)) else mini(1, chips.size() - 1)

func felt() -> Color:
	return Color("#4c1420")

func picture() -> Vector2:
	return Vector2(1320, 600)

## One of the views of the room. kept: it is a picture, drawn when asked (redo).
func _view(kept: bool) -> Seat:
	var s := Seat.new(g, null if far == null else far.lib)
	if not kept:
		add_child(s)
		return s
	var v := SubViewport.new()
	v.transparent_bg = true
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(v)
	v.add_child(s)
	var pic := TextureRect.new()
	pic.texture = v.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	views[s] = [v, 2, pic]
	return s

func redo(s: Seat):
	views[s][1] = 2

func _layer(draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draw)
	desk.add_child(c)
	return c

func _ready():
	Notch.ask(true)
	_place()
	begin()

func _exit_tree():
	Notch.ask(false)

## The part of the picture a game may use: near you the cloth is wider than what
## you see of it, and its far corners are round.
func margin() -> Rect2:
	return Rect2(92, 20, seen.x - 184.0, seen.y - 66.0)

func _place():
	scr = get_viewport_rect().size
	inset = Notch.inset(scr)
	sk = clampf(minf(scr.y / LOW, scr.x / 900.0), 0.8, 2.0)
	k = minf(seen.y / 480.0, seen.x / 900.0)
	area = margin()
	cloth.size = seen
	cloth.material.set_shader_parameter("px", seen * 2.0)
	for c in [back, live]:
		c.size = seen
	hud.size = scr
	var px := get_viewport().get_final_transform().get_scale().x * (0.75 if g.touch else 1.0)
	for s in [far, near, fore, mine]:
		s.size = scr
		if views.has(s):
			var v: SubViewport = views[s][0]
			var at := (scr * px).min(Vector2(2400, 1350)).max(Vector2(64, 64)).round()
			v.size = Vector2i(at)
			v.size_2d_override = Vector2i(scr.round())
			v.size_2d_override_stretch = true
			views[s][2].size = scr
			redo(s)
	room()
	for s in [near, fore, mine]:
		s.eye = far.eye
		s.pitch = far.pitch
		s.wide = far.wide
	for s in [far, near, fore, mine]:
		s.again()
	out.custom_minimum_size = Vector2(66, 34) * sk
	out.add_theme_font_size_override("font_size", int(15.0 * sk))
	out.size = out.get_combined_minimum_size()
	out.position = Vector2(inset.x + 12.0, 8.0 * sk)
	bar.size = Vector2(scr.x * 0.5, 44.0 * sk)
	bar.position = Vector2(scr.x - inset.y - 14.0, scr.y - inset.z - 12.0 * sk) - bar.size
	_last = []
	refresh()
	lay()
	chips_out()
	back.queue_redraw()

func _process(dt: float):
	if get_viewport_rect().size != scr:
		_place()
	dt = minf(dt, 0.05)
	t += dt
	words_t += dt
	reach += dt
	for p in pops:
		p.t += dt
	pops = pops.filter(func(p): return p.t < 1.6)
	play(dt)
	_people()
	_hand()
	_piles()
	move_room(dt)
	for s in views:
		var v: Array = views[s]
		if v[1] > 0:
			v[1] -= 1
			v[0].render_target_update_mode = SubViewport.UPDATE_ONCE
	live.queue_redraw()
	hud.queue_redraw()

# ------------------------------------------------------------------ the room

## Set up the room for this screen. The usual one: a table with a dealer, others
## playing at both ends, the hall behind.
func room():
	table_room([["coat", 31, Vector3(-59, -40, 11), 0.30], ["racer", 52, Vector3(60, -38, 11), PI - 0.30]])

func table_room(others: Array):
	far.eye = Vector3(0, 27, 53)
	far.pitch = 0.49
	far.wide = 0.72
	hall()
	for i in range(others.size()):
		var q: Array = others[i]
		far.person("by%d" % i, Folk.make(q[0], q[1]), q[2], q[3], "", "sit", {"air": Vector3(1.0, 0.9, 0.82)})
	dealer = Folk.make("blazer", 21, 9)
	near.plane("cloth", pane.get_texture(), Vector3(CLOTH.position.x, CLOTH.position.y, T), Vector3(CLOTH.size.x, 0, 0), Vector3(0, CLOTH.size.y, 0), {"order": 20.0, "edge": 0.24})
	fore.put("rail", "vx_seat_rail", Vector3(0, 6.6, T - 1.2))
	fore.put("glass", "vx_seat_glass", Vector3(45, -4, T), {"order": 20.0})

## The hall behind the table, darker the further off: carpet, columns, other
## tables, the great wheel, and the window with the star in it.
func hall():
	far.sky = true
	far.plane("floor", null, Vector3(-500, -430, 0), Vector3(1000, 0, 0), Vector3(0, 700, 0), {"kind": 1, "far": 520.0, "order": -3000.0})
	for q in [["vx_cas_orbit_0", -14, -300], ["vx_cas_orbit_1", 40, -300], ["vx_cas_orbit_2", 94, -300], ["vx_cas_column", -122, -170], ["vx_cas_column", 118, -170], ["vx_cas_column", -170, -330], ["vx_cas_column", 210, -330],
			["vx_cas_lamp", -80, -150], ["vx_cas_lamp", 176, -150], ["vx_cas_redline", -120, -270], ["vx_int_planter_big", -190, -190], ["vx_int_planter_big", 170, -200]]:
		far.put("%s%d%d" % q, q[0], Vector3(q[1], q[2], 0), {"air": air(-q[2])})
	var l := [["jacket", 71, Vector3(-58, -205, 0), 0.4, "talk0"], ["officer", 75, Vector3(-36, -208, 0), 2.7, ""], ["blazer", 13, Vector3(-122, -290, 0), PI * 0.5, ""], ["coat", 17, Vector3(-138, -248, 0), -PI * 0.5, ""], ["bomber", 18, Vector3(-108, -246, 0), -PI * 0.5, ""],
		["puffer", 22, Vector3(12, -262, 0), -1.2, ""], ["coat", 27, Vector3(44, -254, 0), -PI * 0.5, ""], ["racer", 33, Vector3(72, -260, 0), -1.9, ""], ["coat", 41, Vector3(100, -180, 0), 2.6, "talk1"], ["jacket", 43, Vector3(80, -186, 0), 0.2, ""]]
	for i in range(l.size()):
		var q: Array = l[i]
		far.person("f%d" % i, Folk.make(q[0], q[1]), q[2], q[3], q[4], "", {"air": air(-q[2].y)})

func air(d: float) -> Vector3:
	return Vector3(1.0, 0.86, 0.76) * clampf(1.15 * exp(-d / 420.0), 0.3, 1.0)

func _people():
	if dealer.is_empty():
		return
	near.person("dealer", dealer, dealer_at + Vector3(0, 0, 0.25 * sin(t * 1.7)), PI * 0.5 + 0.10 * sin(t * 0.5), Folk.doing(dealer, dealer_does, t) if dealer_does != "" else "", "", {"k": 1.2})

func _piles():
	for i in range(maxi(piles.size(), _piled)):
		var q: Array = piles[i] if i < piles.size() else [Vector2.ZERO, 0.0]
		var e := _worth(q[1])
		var high := 0 if q[1] <= 0.0 else clampi(1 + int(q[1] / pow(10.0, e)) / 2, 1, 5)
		for j in range(5):
			if j < high:
				near.put("pile%d_%d" % [i, j], "vx_seat_chip_%d" % (e % 5), in_room(q[0]) + Vector3(0.15 * sin(j * 2.3 + i), 0.15 * cos(j * 3.1), j * 0.96), {"order": 90.0 + j * 0.4, "yaw": j * 0.7 + i, "k": 0.86})
			else:
				near.drop("pile%d_%d" % [i, j])
	_piled = piles.size()

var _piled := 0

static func _worth(n: float) -> int:
	return clampi(int(log(maxf(n, 1.0)) / log(10.0) + 0.001) - 1, 0, 9)

## Your hand goes to p and comes back.
func touch(p: Vector3):
	goes = p
	reach = 0.0

func _hand():
	var f := sin(clampf(reach / 0.55, 0.0, 1.0) * PI)
	var p := hand.lerp(goes, f * f * (3.0 - 2.0 * f)) if reach < 0.55 else hand
	mine.put("hand", "vx_seat_hand", p + Vector3(0, 0, 3.0 * f + 0.12 * sin(t * 1.3)), {"order": 400.0, "k": 0.85, "yaw": 0.12 - 0.25 * f})

## For what else moves in it.
func move_room(_dt: float):
	pass

## A point of the picture, in the room, and the other way round.
func in_room(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(CLOTH.position.x + p.x / seen.x * CLOTH.size.x, CLOTH.position.y + p.y / seen.y * CLOTH.size.y, T + z)

func in_picture(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.y) - CLOTH.position) / CLOTH.size * seen

func on_screen(p: Vector2) -> Vector2:
	return near.at(in_room(p))

## Where on the rail (or the desk) the chips of value i are.
func chip_spot(i: int) -> Vector3:
	return Vector3(-33.0 + i * 5.7, 6.4, T + 3.2)

func chips_out():
	for i in range(6):
		var high: int = [5, 4, 4, 3, 3, 1][i] if i == 5 or i < chips.size() else 0
		for j in range(5):
			var key := "chip%d_%d" % [i, j]
			if j < high:
				fore.put(key, "vx_seat_chip_%d" % i, chip_spot(i) + Vector3(0.18 * sin(j * 2.3 + i), 0.18 * cos(j * 3.1 + i), j * 0.96 + (1.8 if i == chip and j == high - 1 else 0.0)), {"order": 30.0 + j * 0.4, "yaw": j * 0.7 + i, "k": 0.86})
			else:
				fore.drop(key)
	redo(fore)

func _chip_top(i: int) -> Vector3:
	return chip_spot(i) + Vector3(0, 0, [5, 4, 4, 3, 3, 1][i] * 0.96 + (1.8 if i == chip else 0.0))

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
	touch(reach_for(key))
	g.audio.play("place", Vector2.ZERO)
	refresh()

func reach_for(key: String) -> Vector3:
	return in_room((spots[key] as Rect2).get_center()) + Vector3(0, 7, 2) if spots.has(key) else hand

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
	dealer_does = "clap" if got > put else ""
	chips_out()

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
		w.custom_minimum_size = Vector2(116.0 if b.size() > 2 and b[2] else 74.0, 44.0) * sk
		w.add_theme_font_size_override("font_size", int(15.0 * sk))
		w.focus_mode = Control.FOCUS_NONE
		bar.add_child(w)

# --------------------------------------------------------------------- input

func chip_at(i: int) -> Vector2:
	return near.at(_chip_top(i))

func _gui_input(e: InputEvent):
	if not (e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	accept_event()
	if e.button_index == MOUSE_BUTTON_LEFT:
		for i in range(6):
			if i == 5 or i < chips.size():
				var r := maxf(22.0 * sk, 3.0 * near.scale_at(chip_spot(i)))
				if Rect2(chip_at(i) - Vector2(r, r), Vector2(r * 2.0, r * 2.0 + 12.0 * sk)).has_point(e.position):
					hold(i)
					return
	var p := near.on_plane("cloth", e.position)
	if p != Vector2.INF:
		p *= seen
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
	chips_out()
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

## Chips for n credits lie at p of the picture: real ones, with the sum over them.
func stack(_ci: CanvasItem, p: Vector2, n: float, _r := 12.0):
	if n > 0.0:
		piles.append([p, n])

func _draw_back():
	draw_back(back)

func _draw_live():
	piles.clear()
	draw_live(live)

## Does its name stand at the top?
func named() -> bool:
	return true

func says() -> bool:
	return true

## On the screen itself.
func draw_hud(_ci: Control):
	pass

func _draw_hud():
	var was := k                 # write() and draw_chip() go by k
	k = sk
	if named():
		for i in range(3):           # so that it can be read on any hall
			hud.draw_rect(Rect2(0, 0, scr.x, (50.0 - i * 14.0) * sk), Color(0.03, 0.01, 0.02, 0.24))
		write(hud, Vector2(scr.x * 0.5, 24.0 * sk), str(house.GAMES[id].name).to_upper(), 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 5)
	draw_hud(hud)
	for q in piles:
		write(hud, near.at(in_room(q[0], 1.0 + 0.96 * clampi(1 + int(q[1] / pow(10.0, _worth(q[1]))) / 2, 1, 5))), House.short(q[1]), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 5)
	if says() and words != "":       # the dealer says it
		var at_ := near.at(dealer_at + Vector3(0, 0, 17.0))
		var wide_ := FACE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * k)).x + 34.0 * k
		at_.x = clampf(at_.x, wide_ * 0.5 + 10.0, scr.x - wide_ * 0.5 - 10.0)
		hud.draw_style_box(Look.box(Color(0.05, 0.025, 0.04, 0.86), Color(GOLD, 0.55), 1, int(9.0 * k)), Rect2(at_ - Vector2(wide_ * 0.5, 16.0 * k), Vector2(wide_, 32.0 * k)))
		draw_words(hud, at_, 17)
	var r := scr.x - inset.y - 16.0
	write(hud, Vector2(r, 16.0 * sk), House.full(house.purse() - owed - put_down()) + " CR", 19, PALE, HORIZONTAL_ALIGNMENT_RIGHT, 0.0, 4)
	var down := put_down()
	write(hud, Vector2(r, 35.0 * sk), "On the table: " + House.full(down) if down > 0.0 else "Your credits", 12, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 0.0, 3)
	for i in range(6):
		if i == 5 or i < chips.size():
			var p := chip_at(i)
			write(hud, p, "ALL" if i == 5 else House.short(chips[i]), 15, GOLD if i == 5 or i == chip else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 6)
			if i == chip:
				hud.draw_arc(p, 2.9 * near.scale_at(chip_spot(i)), 0, TAU, 40, Color(1.0, 0.85, 0.55, 0.9), 2.0 * sk, true)
	for p in pops:
		var f: float = p.t / 1.6
		write(hud, on_screen(p.p) - Vector2(0, 46.0 * k * (1.0 - pow(1.0 - f, 3.0))), p.text, 34, Color(p.col, 1.0 - f * f), HORIZONTAL_ALIGNMENT_CENTER, 0.0, 6)
	k = was

## The line that says what is going on.
func draw_words(ci: CanvasItem, p: Vector2, px := 17.0):
	if words != "":
		write(ci, p, words, px + 3.0 * maxf(0.0, 1.0 - words_t * 5.0), words_col, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 5)
