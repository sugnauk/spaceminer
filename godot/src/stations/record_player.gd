extends RefCounted
## The record player of your base (home_base.gd `players`): the disc floats and
## turns over its lit ring, the arm swings over it, and what is playing stands
## beside it in its sleeve. Using it opens the shelf (Shelf), where you choose.
## What there is and what plays: core/discs.gd. Models: records.py, whose
## fine voxels (UNIT world units, x east, y north, z up) the places here are in.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Discs := preload("res://src/core/discs.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

const UNIT := 0.75
const SIZE := Vector2(66, 20)
const DISC := Vector3(-14, 0, 24)       # the middle of the ring
const PIVOT := Vector3(5, 6, 26)        # what the arm turns on
const LEDGE := Vector3(27, 4.5, 22)
const TURN := 3.4                       # radians a second (33 a minute)
const SLOT := 46                        # the label's colour, a livery slot of the base's live layer
const MORE := [3, 7, 12, 20]            # records on the shelf for each fuller model

var room
var p: Vector2
var ang := 0.0
var speed := 0.0                        # 0..1, it takes a moment to get going and to stop
var shown := ""                         # the disc lying on it

func _init(home_base, at: Vector2):
	room = home_base
	p = at
	shown = room.g.discs.on()
	speed = 1.0 if shown != "" else 0.0

## Its console, fuller the more you have found.
static func model(n: int) -> String:
	return "vx_rp_deck_%d" % (MORE.filter(func(k): return n >= k).size())

func step(dt: float):
	var on: String = room.g.discs.on()
	if on != "" and on != shown and speed <= 0.05:
		shown = on                      # the last one has stopped: change discs
	speed = move_toward(speed, 1.0 if on != "" and on == shown else 0.0, dt * 1.6)
	ang = fposmod(ang + TURN * speed * dt, TAU)

func _at(a: Vector3) -> Vector2:
	return p + Vector2(a.x, -a.y) * UNIT

func draw(v):
	var base: float = room.depth.rise(p) if room.depth != null else 0.0
	var plain := Color(0, 0, 0, 1)
	var on := speed > 0.5
	v.put("vx_rp_arm_%d" % int(on), _at(PIVOT), 0.0, 1.0, plain, base + PIVOT.z * UNIT, p.y + 0.4)
	if shown == "":
		return
	var c := Color(str(Discs.DISCS[shown].col))
	v.set_tint(SLOT, c)
	v.put("vx_rp_disc", _at(DISC), ang, 1.0, Color(SLOT / 255.0, 0, 0, 1), base + (DISC.z + 1.6 * speed) * UNIT, p.y + 0.2)
	v.put("vx_rec_" + shown, _at(LEDGE), 0.0, 0.42, plain, base + LEDGE.z * UNIT, p.y + 0.3)
	v.add_light(_at(DISC) + Vector2(0, 6), base + 34.0, 70.0, c.lerp(Color.WHITE, 0.35), 0.25 + 0.45 * speed)

# ------------------------------------------------------------ choosing one

class Shelf extends CharPanels.Base:
	const ACROSS := 4
	const BIG := {"lie": "up", "yaw": 1.25, "pitch": 0.12, "room": 0.96, "fit": true, "drag": true}
	const SMALL := {"lie": "up", "yaw": 1.32, "pitch": 0.08, "room": 0.96, "fit": true, "life": false, "wake": true}

	var pick := ""                   # the one the top of the page tells you about

	func _init(game, r):
		pick = game.discs.on()           # first: the frame builds the page
		if pick == "":
			pick = game.discs.mine()[0]
		super(game, r)

	func accent() -> Color:
		return Color("#e0a860")

	func icon_name() -> String:
		return "play"

	func leave_text() -> String:
		return "Step away"

	func rebuild():
		var re = g.discs
		var on: String = re.on()
		var keep := scroll.scroll_vertical
		clear()
		var stage = list_stage()
		stage.begin()
		heading("RECORD PLAYER", "%d of %d records" % [re.mine().size(), Discs.DISCS.size()])
		# the one you look at
		var d: Dictionary = Discs.DISCS[pick]
		var got: bool = re.has(pick)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(128, 104)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(Kiosk.caps(g, "Playing now" if pick == on else "On your shelf" if got else "Not found yet", accent().lightened(0.35)))
		words.add_child(g.ui.wrap_lbl(str(d.title), 10, g.ui.C_TEXT, 120))
		words.add_child(para("By %s" % d.by if got else re.clue(pick), g.ui.C_DIM))
		row([pic, words])
		stage.show_item("big", pic, "vx_rec_" + (pick if got else "blank"), BIG)
		# the shelf
		var grid := GridContainer.new()
		grid.columns = ACROSS
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for k in Discs.DISCS:
			grid.add_child(_card(stage, k, on))
		box.add_child(grid)
		stage.finish()
		action("Stop the music" if on != "" else "Play it", func(): choose("" if on != "" else pick), on == "" and not got)
		action("One after the other: %s" % ("on" if re.st().all else "off"), func():
			re.keep_going(not re.st().all)
			g.audio.play("tick", Vector2.ZERO)
			rebuild(), false, "", false)
		(func(): scroll.scroll_vertical = keep).call_deferred()

	func _card(stage, k: String, on: String) -> Button:
		var got: bool = g.discs.has(k)
		var b: Button = g.ui.btn("", func(): press(k), false, "%s, by %s" % [Discs.DISCS[k].title, Discs.DISCS[k].by] if got else g.discs.clue(k))
		b.custom_minimum_size = Vector2(66, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if k == on or k == pick else "off", accent()))
		b.set_meta("record", k)
		stage.show_item(k, b, "vx_rec_" + (k if got else "blank"), SMALL.merged({"dim": 0.0 if got else 0.35}))
		return b

	## One of yours plays at once; one you have not found says where it is.
	func press(k: String):
		pick = k
		if g.discs.has(k) and g.discs.on() != k:
			choose(k)
			return
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

	func choose(k: String):
		g.discs.play(k)
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

	## The next one came on by itself.
	func _process(dt: float):
		super(dt)
		var on: String = g.discs.on()
		if on != "" and on != heard:
			if heard != "":
				pick = on
				rebuild()
			heard = on

	var heard := ""
