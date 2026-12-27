extends RefCounted
## The jukebox in a station's bar (exchange.gd `jukebox`; showroom.gd _food()
## stands it there): pay PRICE, choose a song, and it is what you hear until it
## ends or you walk away from the bar. Every bar has SONGS of its own out of the
## one list (core/discs.gd DISCS), yours at home or not.
## Models: records.py vx_jb_*, in its fine voxels (UNIT world units each).

const CharPanels := preload("res://src/stations/char_panels.gd")
const Discs := preload("res://src/core/discs.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")

const PRICE := 5
const SONGS := 6
const UNIT := 0.75
const SIZE := Vector2(32, 18)
const REACH := 30.0
const EARSHOT := 300.0                  # how far from it you still hear it
const DISC := Vector3(0, -3, 29)
const TUBES := [-17.6, 17.6]
const TUBE := [30.0, 43.0]              # where the bubbles rise from and to
const TURN := 3.4                       # radians a second
const SLOT := 39                        # its colour, a livery slot of the room's live layer
const REST := Color("#c8783a")

var room
var p: Vector2
var fl := 0
var on := ""                            # the song playing, "" for the station's own music
var songs: Array = []
var ang := 0.0
var speed := 0.0                        # 0..1, it takes a moment to get going and to stop
var t := 0.0

func _init(r, at: Vector2):
	room = r
	p = at
	fl = room.floor_of(p)
	songs = pick(str(room.g.db.systems[room.g.db.system_of(int(room.opts.get("wi", room.g.S.current)))].key))
	room.solids.append(Rect2(p - SIZE * 0.5, SIZE))

## What the bar of a system has: the record that comes from there, and others by its name.
static func pick(place: String) -> Array:
	var all: Array = Discs.DISCS.keys()
	var out: Array = all.filter(func(k): return str(Discs.DISCS[k].at) == place)
	var r := RandomNumberGenerator.new()
	r.seed = hash([place, "jukebox"])
	while out.size() < SONGS:
		var k: String = all[r.randi() % all.size()]
		if not k in out:
			out.append(k)
	return out

func close() -> bool:
	return room.fl == fl and room.player.p.distance_to(p + Vector2(0, 16)) < REACH

## What you hear of it where you stand: a key of DISCS or "".
func heard() -> String:
	return on if room.fl == fl and room.player.p.distance_to(p) < EARSHOT else ""

func play(k: String) -> bool:
	var S: Dictionary = room.g.S
	if float(S.credits) < PRICE:
		return false
	S.credits = float(S.credits) - PRICE
	on = k
	return true

func stop():
	on = ""

func step(dt: float):
	t += dt
	speed = move_toward(speed, 1.0 if on != "" else 0.0, dt * 1.6)
	ang = fposmod(ang + TURN * speed * dt, TAU)

func draw(v):
	if room.fl != fl or not room.view_rect.grow(70.0).has_point(p):
		return
	var lift: float = room.floor_z(p)
	var c := Color(str(Discs.DISCS[on].col)) if on != "" else REST
	v.set_tint(SLOT, c)
	var mine := Color(SLOT / 255.0, 0, 0, 1)
	v.put("vx_jb_body", p, 0.0, 1.0, mine, lift, p.y)
	v.put("vx_rp_disc", p + Vector2(DISC.x, -DISC.y) * UNIT, ang, 1.0, mine, lift + (DISC.z + speed) * UNIT, p.y + 0.2)
	for i in range(TUBES.size()):
		for n in range(3):
			var k := fposmod(t * 0.45 * speed + n / 3.0 + i * 0.17, 1.0)
			v.put("vx_jb_bubble", p + Vector2(TUBES[i], 1.0) * UNIT, 0.0, 0.8, Color(0, 0, 0, 1), lift + lerpf(TUBE[0], TUBE[1], k) * UNIT, p.y + 0.3)
	v.add_light(p + Vector2(0, 10), lift + 34.0, 86.0, c.lerp(Color(1.0, 0.85, 0.6), 0.35), 0.45 + speed * (0.4 + 0.12 * sin(t * 5.0)))

# ------------------------------------------------------------ choosing a song

class Songs extends CharPanels.Base:
	const LOOK := {"lie": "up", "yaw": 1.32, "pitch": 0.08, "room": 0.96, "fit": true, "life": false, "wake": true}

	func accent() -> Color:
		return Color("#e0a860")

	func icon_name() -> String:
		return "play"

	func leave_text() -> String:
		return "Step away"

	func rebuild():
		var box_ = room.jukebox
		clear()
		var stage = list_stage()
		stage.begin()
		heading("JUKEBOX", "₢%s a song" % g.fmt(PRICE))
		var grid := GridContainer.new()
		grid.columns = 1
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for k in box_.songs:
			grid.add_child(_card(stage, k, box_.on == k))
		box.add_child(grid)
		stage.finish()
		if box_.on != "":
			action("Stop the music", func(): choose(""))

	func _card(stage, k: String, playing: bool) -> Button:
		var d: Dictionary = Discs.DISCS[k]
		var b: Button = g.ui.btn("", func(): choose(k), playing or float(g.S.credits) < PRICE)
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var look := Kiosk.bar("sel" if playing else "off", accent())
		b.add_theme_stylebox_override("normal", look)
		b.add_theme_stylebox_override("disabled", look)
		b.set_meta("song", k)
		var line := HBoxContainer.new()
		line.set_anchors_preset(Control.PRESET_FULL_RECT)
		line.add_theme_constant_override("separation", 6)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(64, 42)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_theme_constant_override("separation", 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(g.ui.wrap_lbl(str(d.title), 8, g.ui.C_TEXT, 120))
		words.add_child(g.ui.wrap_lbl(str(d.by) + ("  ·  playing now" if playing else ""), 7, g.ui.C_DIM, 120))
		line.add_child(pic)
		line.add_child(words)
		b.add_child(line)
		stage.show_item(k, pic, "vx_rec_" + k, LOOK)
		return b

	func choose(k: String):
		if k == "":
			room.jukebox.stop()
		elif not room.jukebox.play(k):
			return
		g.audio.play("tick" if k == "" else "purchase", Vector2.ZERO, -6.0)
		rebuild()
