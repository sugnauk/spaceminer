extends Control
## You at a drone course (race_spot.gd), in the place itself. First the garage: your drone's
## body, blades, battery, paint and lights (race_kit.gd), how good the others are, and off.
## In the race (race.gd) the camera follows your drone; the lane and the drones are drawn on
## a layer of their own over the place, and what stands between you and yours thins out.
## Opened by spots.gd as the room's modal.
##
## Fly: the way you push (keys, stick, or hold the mouse where you want to go); boost and
## brake are held. Touch: the left thumb steers, two round buttons on the right.

signal closed

const Race := preload("res://src/arcade/race.gd")
const Courses := preload("res://src/arcade/race_courses.gd")
const Kit := preload("res://src/arcade/race_kit.gd")
const Spot := preload("res://src/arcade/race_spot.gd")
const Blocks := preload("res://src/arcade/blocks.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const Voxel := preload("res://src/art/voxel.gd")
const TINT := Color("#f0c274")
const PALE := Color("#f7efe0")
const BAD := Color("#ff8a6a")
const GOOD := Color("#8fe0a0")
const PARTS := ["body", "rotor", "pack", "paint", "light"]
const PLACES := ["1st", "2nd", "3rd", "4th"]
const SLOT := 48                 # paint slots of the race's own layer: yours, then the others
const CLEAR := 190.0             # this far round your drone houses thin out
const LEAD := 0.34               # s the camera looks ahead
const TRAIL := 16
const THUMB := 58.0              # how far a thumb moves for full tilt
const NEARLY := 0.5
const SAYS := {"launch": ["Flying start!", GOOD], "clean": ["Clean", GOOD], "ring": ["Boost!", TINT], "miss": ["Missed the gate", BAD], "drift": ["Drift", GOOD]}
const SOUNDS := {"count": "rd_count", "go": "rd_go", "launch": "rd_boost", "boost": "rd_boost", "bump": "rd_bump", "knock": "rd_bump", "clean": "rd_clean", "gate": "rd_gate", "miss": "rd_miss", "ring": "rd_ring", "drift": "rd_boost", "lap": "rd_go"}

var g
var room
var a: Dictionary
var kit
var course := ""
var race
var phase := "garage"            # garage, race, over
var cls := "easy"
var look := {}                   # what the garage shows: yours, or a part you have yet to win
var row := 0                     # the line of the garage your keys are on
var over                         # the layer the race is drawn on
var show                         # and the one your drone turns on in the garage
var out: Button
var go: Button
var back: Button
var hud: Control
var hum: AudioStreamPlayer
var seen := Vector2.ZERO
var inset := Vector3.ZERO
var k := 1.0
var t := 0.0
var ended := 0.0
var got := {}                    # what your race brought (race_kit.gd done())
var place := 0
var secs := -1.0
var high: Array = []             # each drone's height, eased
var trails: Array = []
var pops: Array = []             # {text, col, t, up}
var zones: Array = []            # what can be pressed in the garage: [rect, what]
var from := Vector2.ZERO
var thumb := -1                  # the finger that steers, where it came down and where it is
var thumb_at := [Vector2.ZERO, Vector2.ZERO]
var held := {}                   # finger -> "boost" or "brake"
var mouse := false
var bot := false                 # a test flies
var still := false               # and a picture is taken

func _init(game_, room_, spot: Dictionary):
	g = game_
	room = room_
	a = spot
	course = str(a.key)
	kit = g.racing
	look = kit.mine()
	for c in Kit.CLASSES:            # the hardest one you may fly
		if kit.open(course, c):
			cls = c
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	show = Voxel.new(null)
	show.show_behind_parent = false
	show.view_tan = 0.8
	show.material.set_shader_parameter("amb_col", Color(0.34, 0.34, 0.4))
	show.draw_fn = _draw_show
	add_child(show)
	out = Look.leave(g, close)
	go = Look.action_bar(g, "Race", begin, TINT)
	back = Look.action_bar(g, "Garage", garage, TINT, "", false)
	for b in [go, back, out]:
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
	hum = AudioStreamPlayer.new()
	hum.bus = "SFX"
	if not g.smoke and ResourceLoader.exists("res://assets/sfx/real/rd_hum.ogg"):
		var s = load("res://assets/sfx/real/rd_hum.ogg").duplicate()
		s.loop = true
		hum.stream = s
	add_child(hum)
	from = room.player.p
	room.player["path"] = []
	room.player.moving = false
	room.player.face = -PI * 0.5
	a.play = self

func _ready():
	Notch.ask(true)
	room.hud.visible = false
	_place()

func _exit_tree():
	Notch.ask(false)
	if over != null and is_instance_valid(over):
		over.queue_free()

# ------------------------------------------------------------------- garage

func has_all() -> bool:
	return PARTS.all(func(p): return kit.has(p, str(look[p])))

## One on or back in a line of the garage.
func turn(part: String, by: int):
	var l: Array = Kit.SETS[part].keys()
	var key: String = l[posmod(l.find(look[part]) + by, l.size())]
	look[part] = key
	kit.fit(part, key)
	g.audio.play("tick", Vector2.ZERO)
	_buttons()

func pick(c: String):
	if kit.open(course, c):
		cls = c
		g.audio.play("tick", Vector2.ZERO)
	_buttons()

func garage():
	if phase == "over" and ended > NEARLY:
		phase = "garage"
		_stop()
		look = kit.mine()
		_buttons()

func _press(what):
	match what[0]:
		"part":
			row = PARTS.find(what[1])
			turn(what[1], what[2])
		"class":
			row = PARTS.size()
			pick(what[1])

# --------------------------------------------------------------------- race

func begin():
	if phase == "race" or phase == "over" and ended < NEARLY:
		return
	if phase == "garage" and not has_all():
		g.audio.play("dry", Vector2.ZERO)
		return
	look = kit.mine()
	race = Race.new()
	race.course = a.course
	race.add(look, Kit.numbers(look))
	var l: Array = Kit.LOCALS[course]
	for i in range(l.size()):
		race.add(l[i], Kit.numbers(l[i]), float(Kit.CLASS[cls].skill[i]))
	phase = "race"
	got = {}
	secs = -1.0
	ended = 0.0
	pops = []
	trails = []
	high = []
	for r in race.racers:
		trails.append([])
		high.append(float(a.high[r.i]))
	if over == null:
		over = Voxel.new(null)
		over.sprites = room.vox.sprites
		over.show_behind_parent = false
		over.draw_fn = _draw_race
		over.material = room.vox.material.duplicate()
		over.material.set_shader_parameter("livery_from", SLOT)
		over.material.set_shader_parameter("tints", over.tints_tex)
		room.world.add_child(over)
	over.visible = true
	for i in range(race.racers.size()):
		Spot.paint(over, SLOT + i, race.racers[i].who)
	if hum.stream != null:
		hum.play()
	room.vox.material.set_shader_parameter("xray_r", CLEAR)
	g.audio.play("place", Vector2.ZERO)
	_buttons()

func _stop():
	hum.stop()
	if over != null:
		over.visible = false
	race = null
	room.gaze = null
	room.vox.material.set_shader_parameter("xray_r", 56.0)

func me() -> Dictionary:
	return race.racers[0]

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	advance(0.0 if still else minf(dt, 0.05))
	hud.queue_redraw()
	show.queue_redraw()

## What your hands ask for: [which way, boost, brake].
func hands() -> Array:
	if bot:
		return race.drive(me(), race.things(race.t))
	var pad: bool = g.controls.device == "pad"
	var want := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var boost: bool = Input.is_action_pressed("roll") and not pad
	var brake: bool = Input.is_action_pressed("sprint")
	if pad:
		boost = Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4
		brake = Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4
	if thumb >= 0:
		want = (thumb_at[1] - thumb_at[0]) / (THUMB * k)
	elif mouse and want == Vector2.ZERO:
		want = (get_viewport().get_mouse_position() - on_screen(0)) / (90.0 * k)
	if mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		brake = true
	return [want.limit_length(1.0), boost or held.values().has("boost"), brake or held.values().has("brake")]

func advance(dt: float):
	t += dt
	for q in pops:
		q.t += dt
	pops = pops.filter(func(q): return q.t < 1.1)
	if phase == "over":
		ended += dt
	if race == null:
		return
	if not race.over:
		var n := maxi(1, ceili(dt * 60.0 - 0.01))
		var m := hands()
		for i in range(n):
			race.step(dt / n, m[0], m[1], m[2])
	_hear()
	for i in range(race.racers.size()):
		var r: Dictionary = race.racers[i]
		high[i] = lerpf(high[i], a.high[r.i], minf(1.0, dt * 9.0))
		var tail: Array = trails[i]
		if tail.is_empty() or (tail[-1][0] as Vector2).distance_to(r.p) > 7.0:
			tail.append([r.p, high[i], r.boost or r.push > 0.0, r.tow])
			if tail.size() > TRAIL:
				tail.pop_front()
	if phase == "race" and (me().done >= 0.0 or race.over):
		_home()
	var r := me()
	var vt: float = room.vox.view_tan
	var see: Vector2 = r.p - Vector2(0, high[0] * vt)
	room.gaze = see + (r.v as Vector2) * LEAD if phase == "race" else see
	room.gaze_see = Courses.COURSES[course].see
	room.vox.xray_k = 1.0
	room.vox.xray_p = r.p - Vector2(0, (float(high[0]) - Courses.COURSES[course].fly) * vt)
	over.view_tan = vt
	over.queue_redraw()
	hum.pitch_scale = clampf(0.62 + (r.v as Vector2).length() / Race.TOP * 0.62 + (0.12 if r.boost else 0.0) + absf(r.bend) * 0.05, 0.4, 2.0)
	hum.volume_db = -19.0 + (3.0 if r.boost else 0.0) - (6.0 if phase == "over" else 0.0)

func _hear():
	for e in race.heard:
		if e[1] != 0:
			continue
		if phase == "over" and e[0] != "bump":
			continue
		if SOUNDS.has(e[0]):
			g.audio.play(SOUNDS[e[0]], Vector2.ZERO)
		if e[0] == "lap":
			var last: float = me().laps[-1]
			pops.append({"text": "Last lap  %s" % Kit.clock(last) if me().lap == int(a.course.laps) - 1 else "Lap %d  %s" % [me().lap + 1, Kit.clock(last)], "col": PALE, "t": -0.6, "big": true})
		elif SAYS.has(e[0]):
			pops.append({"text": SAYS[e[0]][0], "col": SAYS[e[0]][1], "t": 0.0, "big": false})
	race.heard.clear()

func _home():
	place = int(me().rank)
	secs = float(me().done)
	got = kit.done(course, cls, place, secs)
	phase = "over"
	ended = 0.0
	held.clear()
	thumb = -1
	g.audio.play("ar_best" if place == 1 or got.best else "deliver", Vector2.ZERO)
	_buttons()

## Where one of the three flies, for those who watch on the ground (race_spot.gd): [place, way, height].
func whereabouts(i: int) -> Array:
	if race == null:
		return []
	var r: Dictionary = race.racers[i + 1]
	return [r.p, r.a, high[i + 1]]

# ------------------------------------------------------------------ drawing

func _draw_race(v):
	if race == null:
		return
	var had := {}
	var r0 := me()
	for j in range(a.course.rings.size()):
		if r0.got.has(int(r0.lap) * 100000 + int(a.course.rings[j].i)):
			had[j] = true
	var q: Dictionary = race.next_gate(r0)
	Spot.lane(v, a, room.view_rect.grow(80.0), race.t, a.course.gates.find(q), had)
	for i in range(race.racers.size()):
		var r: Dictionary = race.racers[i]
		if not room.view_rect.grow(120.0).has_point(r.p):
			continue
		var col := Color(str(Kit.LIGHT[r.who.light].col))
		var hot: bool = r.boost or r.push > 0.0
		if i == 0 and r.hit > 0.0 and fmod(r.hit, 0.12) > 0.07:
			hot = true
		Spot.drone(v, r.who, r.p, r.a + float(r.bend) * 0.12, high[i] + 1.2 * sin(t * 6.0 + i), r.p.y, SLOT + i, 1.0, int(t * 30.0 + i) % 2, 0.7 if hot else (-0.4 if r.slow > 0.0 else 0.0))
		v.add_light(r.p - Vector2(14, 0).rotated(r.a), high[i], 80.0 if hot else 46.0, col, 1.5 if hot else 0.9)
		if i == 0:                   # you can always tell yours, however dark the place
			v.add_light(r.p + Vector2(0, 26), high[i] + 44.0, 90.0, Color(1.0, 0.95, 0.88), 0.75)
		var tail: Array = trails[i]
		var speed: float = clampf((r.v as Vector2).length() / Race.TOP, 0.0, 1.4)
		for j in range(tail.size()):
			var f := float(j + 1) / tail.size() * speed
			var e: Array = tail[j]
			for s in ([-1.0, 1.0] if e[2] else [0.0]):
				var at: Vector2 = e[0] + Vector2(-14.0, s * 7.0).rotated(r.a)
				v.put("vx_rd_spark", at, 0.6 * j, (2.2 if e[2] else 1.7) * f, v.energy(col, 0.1 if e[2] else -0.1, 0.0), e[1] + 1.0, at.y - 4.0)

## On the ground under them, on the room's own layer.
func draw_things(v):
	if race == null:
		return
	for i in range(race.racers.size()):
		var r: Dictionary = race.racers[i]
		if room.view_rect.grow(60.0).has_point(r.p):
			var low: float = room.games.level.call(r.p)
			v.shadow("vx_rd_%s_three_0" % r.who.body, r.p, r.a, 1.0, r.p.y - 60.0, low, high[i] - low)

func _draw_show(v):
	if phase != "garage":
		return
	Spot.paint(v, SLOT, look)
	var a_ := -0.7 + t * 0.35
	v.put("vx_rd_pad", Vector2.ZERO, 0.0, 1.0, Color(0, 0, 0, 1), -9.0, -10.0)
	v.add_light(Vector2(0, 24), 40.0, 120.0, Color(1.0, 0.9, 0.75), 0.9)
	Spot.drone(v, look, Vector2(0, 0), a_, 7.0 + 0.8 * sin(t * 1.6), 0.0, SLOT, 1.0, int(t * 20.0) % 2)
	v.add_light(Vector2(-14, 0).rotated(a_), 6.0, 40.0, Color(str(Kit.LIGHT[look.light].col)), 0.9)

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	k = clampf(minf(seen.y / 480.0, seen.x / 860.0), 0.72, 2.2)
	hud.size = seen
	Look.corner(out, seen, inset)
	_buttons()

func _page() -> Rect2:
	var s := Vector2(640, 396) * k
	return Rect2(Vector2(inset.x + (seen.x - inset.x - inset.y - s.x) * 0.5, maxf(6.0, (seen.y - inset.z - s.y) * 0.5)), s)

func _card() -> Rect2:
	var s := Vector2(400, 164 + 18 * (got.get("items", []) as Array).size()) * k
	return Rect2(Vector2(inset.x + (seen.x - inset.x - inset.y - s.x) * 0.5, seen.y - inset.z - s.y - 12.0 * k), s)

func _buttons():
	if seen == Vector2.ZERO:
		return
	go.visible = phase != "race"
	back.visible = phase == "over"
	show.visible = phase == "garage"
	for b in [go, back]:
		b.add_theme_font_size_override("font_size", roundi(13.0 * k))
	if phase == "garage":
		var r := _page()
		go.text = "Race" if has_all() else "Not yours yet"
		go.modulate.a = 1.0 if has_all() else 0.5
		go.size = Vector2(150, 38) * k
		go.position = r.end - go.size - Vector2(14, 12) * k
		show.position = r.position + Vector2(150, 146) * k
		show.scale = Vector2(3.8, 3.8 * cos(atan(show.view_tan))) * k
	else:
		var r := _card()
		go.modulate.a = 1.0
		go.text = "Again"
		go.size = Vector2(130, 36) * k
		back.size = go.size
		go.position = Vector2(r.get_center().x + 6.0 * k, r.end.y - 46.0 * k)
		back.position = Vector2(r.get_center().x - 6.0 * k - back.size.x, go.position.y)

func on_screen(i: int) -> Vector2:
	var p: Vector2 = race.racers[i].p - Vector2(0, high[i] * room.vox.view_tan)
	return room.world.get_global_transform_with_canvas() * p

func _words(p: Vector2, text: String, px: float, col := PALE, line := 0.0, align := 0, wide := 0.0):
	var fs := roundi(px * k)
	if wide > 0.0:
		fs = roundi(Look.fit(Look.FACE, text, wide, px * k, 8.0))
	var w: float = Look.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var q := p + Vector2(-w * 0.5 if align == 0 else (-w if align > 0 else 0.0), fs * 0.34)
	if line > 0.0:
		hud.draw_string_outline(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(line * k), Color(0.03, 0.02, 0.04, 0.9 * col.a))
	hud.draw_string(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_hud():
	if a.is_empty():
		return
	zones.clear()
	if phase == "garage":
		_draw_garage()
	elif race != null:
		if phase == "race":
			_draw_flight()
		else:
			_draw_over()

func _bar(r: Rect2, f: float, col: Color, was := -1.0):
	hud.draw_rect(r.grow(1.5 * k), Color(0.03, 0.02, 0.04, 0.8))
	hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0.0, 1.0), r.size.y)), col)
	if was >= 0.0:
		hud.draw_rect(Rect2(r.position + Vector2(r.size.x * was - k, -k), Vector2(2.0 * k, r.size.y + 2.0 * k)), PALE)

func _arrow(c: Vector2, way: float, col: Color, n := 6.0):
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(way * n, 0) * k, c + Vector2(-way * n * 0.7, -n) * k, c + Vector2(-way * n * 0.7, n) * k]), col)

func _draw_garage():
	var r := _page()
	Look.pane(hud, r)
	var o := r.position
	var c: Dictionary = Courses.COURSES[course]
	_words(o + Vector2(16, 24) * k, str(c.name), 22.0, TINT, 0.0, -1)
	var best: float = float(kit.st().best.get(course, 0.0))
	_words(o + Vector2(16, 46) * k, "%d laps. " % int(a.course.laps) + ("Your best: %s" % Kit.clock(best) if best > 0.0 else "You haven't flown it yet"), 13.0, Look.col("dim"), 0.0, -1)
	# what it can do
	var n := Kit.numbers(look)
	var plain := Kit.numbers(kit.mine())
	var y := 226.0
	for s in Kit.SHOWS:
		_words(o + Vector2(16, y) * k, Kit.SHOWS[s], 13.0, PALE, 0.0, -1)
		var span: Array = [0.88, 1.12] if s == "top" else [0.6, 1.8]
		_bar(Rect2(o + Vector2(92, y - 4) * k, Vector2(180, 8) * k), inverse_lerp(span[0], span[1], n[s]), TINT)
		if not is_equal_approx(n[s], plain[s]):
			_words(o + Vector2(280, y) * k, "+" if n[s] > plain[s] else "-", 15.0, GOOD if n[s] > plain[s] else BAD, 0.0, -1)
		y += 19.0
	# its parts
	var x := 312.0
	var w := 314.0
	y = 60.0
	for i in range(PARTS.size()):
		var part: String = PARTS[i]
		var item := str(look[part])
		var mine: bool = kit.has(part, item)
		var box := Rect2(o + Vector2(x, y) * k, Vector2(w, 40) * k)
		if row == i:
			Look.pane(hud, box, "hover")
		else:
			Look.tray(hud, box)
		for s in [-1, 1]:
			var z := Rect2(box.position + Vector2(0.0 if s < 0 else (w - 38.0) * k, 0), Vector2(38, 40) * k)
			_arrow(z.get_center(), s, TINT)
			zones.append([z, ["part", part, s]])
		var m := box.get_center()
		if part in ["paint", "light"]:
			hud.draw_rect(Rect2(box.position + Vector2(48, 12) * k, Vector2(16, 16) * k), Color(str(Kit.SETS[part][item].col)))
		_words(Vector2(m.x, m.y - 8.0 * k), "%s: %s" % [Kit.NAMES[part], Kit.SETS[part][item].name], 14.5, PALE if mine else BAD)
		var sub := str(Kit.SETS[part][item].get("text", ""))
		if not mine:
			sub = how_to(part + ":" + item)
		elif sub == "":
			sub = "%d of %d" % [Kit.SETS[part].keys().filter(func(q): return kit.has(part, q)).size(), Kit.SETS[part].size()] + " yours"
		_words(Vector2(m.x, m.y + 9.0 * k), sub, 11.5, Look.col("dim") if mine else TINT, 0.0, 0, (w - 84.0) * k)
		y += 45.0
	# who you race
	for i in range(Kit.CLASSES.size()):
		var key: String = Kit.CLASSES[i]
		var box := Rect2(o + Vector2(x + i * 106.0, y + 4.0) * k, Vector2(102, 30) * k)
		var free: bool = kit.open(course, key)
		Look.pane(hud, box, "lit" if key == cls else ("hover" if row == PARTS.size() else "normal"))
		_words(box.get_center(), str(Kit.CLASS[key].name), 14.0, (Color("#14161f") if key == cls else PALE) if free else Color(PALE, 0.35))
		zones.append([box, ["class", key]])
	y = 336.0
	_words(o + Vector2(16, y) * k, "Win ₢%s, second ₢%s, third ₢%s" % [g.fmt(kit.pay(cls, 1)), g.fmt(kit.pay(cls, 2)), g.fmt(kit.pay(cls, 3))], 13.0, PALE, 0.0, -1)
	var items: Array = [Kit.PRIZES, Kit.EXTRA].map(func(l): return str(l.get("%s/%s" % [course, cls], ""))).filter(func(q): return q != "" and not kit.st().won.has(q))
	var line := "First win: %s" % " and ".join(items.map(func(q): return Kit.title(q))) if not items.is_empty() else "You have everything this class gives"
	_words(o + Vector2(x, y) * k, line, 13.0, TINT if not items.is_empty() else Look.col("dim"), 0.0, -1, w * k)
	_words(o + Vector2(16, y + 24.0) * k, help(), 11.5, Look.col("dim"), 0.0, -1, 440.0 * k)
	_words(o + Vector2(16, y + 42.0) * k, "Brake in a turn to drift. Drifting, gates and flying close behind fill your boost.", 11.5, Look.col("dim"), 0.0, -1, 440.0 * k)

func help() -> String:
	if g.controls.device == "pad":
		return "Left stick steers, A boosts, X brakes."
	if g.touch:
		return "Left thumb steers. Boost and brake are on the right."
	return "%s steers, %s boosts, %s brakes. Or hold the mouse where you want to go." % [g.controls.label("move"), g.controls.label("roll"), g.controls.label("sprint")]

static func how_to(item: String) -> String:
	var q := Kit.prize_of(item).split("/")
	return "Win %s at %s to get it" % [Kit.CLASS[q[1]].name, Courses.COURSES[q[0]].place]

func _draw_flight():
	var r := me()
	var x: float = inset.x + 12.0 * k
	Look.pane(hud, Rect2(x, 12.0 * k, 138.0 * k, 88.0 * k))
	var c := x + 69.0 * k
	_words(Vector2(c, 38.0 * k), PLACES[int(r.rank) - 1] if r.has("off") else "-", 34.0, TINT if r.rank == 1 else PALE)
	_words(Vector2(c, 67.0 * k), "Lap %d of %d" % [mini(int(r.lap) + 1, int(a.course.laps)), int(a.course.laps)], 14.0)
	_words(Vector2(c, 86.0 * k), Kit.clock(maxf(0.0, race.t)), 14.0, Look.col("dim"))
	_map()
	var p := on_screen(0)
	# which way the next gate is
	var q: Dictionary = race.next_gate(r)
	var to: Vector2 = Spot.at(a, int(q.i), float(q.side))
	var way: Vector2 = (to - r.p) * room.world.scale
	if way.length() > 60.0 * k:
		var d := way.normalized()
		var m := p + d * 46.0 * k * Vector2(1.0, 0.8)
		var s := d.orthogonal()
		for e in [[1.5, Color(0, 0, 0, 0.5)], [0.0, TINT]]:
			hud.draw_colored_polygon(PackedVector2Array([m + d * (9.0 + e[0]) * k, m - d * (4.0 + e[0]) * k + s * (7.0 + e[0]) * k, m - d * k, m - d * (4.0 + e[0]) * k - s * (7.0 + e[0]) * k]), e[1])
	# boost
	var b := Rect2(Vector2(seen.x * 0.5 - 110.0 * k, seen.y - inset.z - 26.0 * k), Vector2(220, 11) * k)
	var on: bool = r.boost
	_bar(b, r.tank, Color("#ffe9b0") if on else (TINT if r.tank > 0.08 else BAD))
	_words(Vector2(b.get_center().x, b.position.y - 11.0 * k), "Slipstream" if r.tow else ("Drift" if r.slide > 0.1 else "Boost"), 13.0, GOOD if r.tow or r.slide > 0.1 else PALE, 4.0)
	for e in pops:
		var f: float = clampf(e.t / 1.1, 0.0, 1.0)
		if e.big:
			_words(Vector2(seen.x * 0.5, seen.y * 0.24), e.text, 28.0, Color(e.col, 1.0 - f * f), 6.0)
		else:
			_words(p - Vector2(0, (44.0 + 26.0 * (1.0 - pow(1.0 - f, 3.0))) * k), e.text, 18.0, Color(e.col, 1.0 - f * f), 5.0)
	if race.t < 0.9:
		var text := str(ceili(-race.t)) if race.t < 0.0 else "Go!"
		var f: float = fposmod(-race.t, 1.0) if race.t < 0.0 else 1.0 - race.t
		_words(Vector2(seen.x * 0.5, seen.y * 0.3), text, 58.0 + 22.0 * f, Color(TINT, minf(1.0, 0.3 + f * 1.4)), 8.0)
		if race.t < 0.0:
			_words(Vector2(seen.x * 0.5, seen.y * 0.3 + 52.0 * k), "Press boost right on Go", 15.0, PALE, 5.0)
	if g.touch:
		_glass()

## The lane from above, and who is where.
func _map():
	var box := Rect2(Vector2(seen.x - inset.y - 162.0 * k, out.position.y + out.size.y + 10.0 * k), Vector2(150, 74) * k)
	Look.pane(hud, box)
	var w: PackedVector2Array = a.course.way
	if not a.has("round"):
		var lo := w[0]
		var hi := w[0]
		for p in w:
			lo = lo.min(p)
			hi = hi.max(p)
		a.round = Rect2(lo, hi - lo)
	var b: Rect2 = a.round
	var s: float = minf((box.size.x - 24.0 * k) / b.size.x, (box.size.y - 20.0 * k) / b.size.y)
	var o := box.get_center() - b.get_center() * s
	var l := PackedVector2Array()
	for i in range(0, w.size(), 6):
		l.append(o + w[i] * s)
	l.append(l[0])
	hud.draw_polyline(l, Color(PALE, 0.45), 2.0 * k, true)
	hud.draw_circle(o + w[0] * s, 2.6 * k, PALE)
	for i in range(race.racers.size() - 1, -1, -1):
		var r: Dictionary = race.racers[i]
		hud.draw_circle(o + r.p * s, (4.6 if i == 0 else 3.4) * k, Color(0, 0, 0, 0.7))
		hud.draw_circle(o + r.p * s, (3.6 if i == 0 else 2.6) * k, Color(str(Kit.PAINT[r.who.paint].col)).lightened(0.15))

func _knobs() -> Dictionary:
	var e := Vector2(seen.x - inset.y, seen.y - inset.z)
	return {"boost": [e + Vector2(-66, -70) * k, 42.0 * k], "brake": [e + Vector2(-158, -48) * k, 34.0 * k]}

func _glass():
	var l := _knobs()
	for n in l:
		var on: bool = held.values().has(n)
		hud.draw_circle(l[n][0], l[n][1], Color(0.05, 0.06, 0.1, 0.35 if not on else 0.6))
		hud.draw_arc(l[n][0], l[n][1], 0, TAU, 40, Color(TINT if n == "boost" else PALE, 0.9 if on else 0.5), 2.5 * k, true)
		_words(l[n][0], n.capitalize(), 14.0, PALE)
	var c: Vector2 = thumb_at[0] if thumb >= 0 else Vector2(inset.x + 100.0 * k, seen.y - inset.z - 86.0 * k)
	hud.draw_arc(c, THUMB * k, 0, TAU, 40, Color(PALE, 0.3), 2.0 * k, true)
	hud.draw_circle(c + ((thumb_at[1] - thumb_at[0]).limit_length(THUMB * k) if thumb >= 0 else Vector2.ZERO), 20.0 * k, Color(PALE, 0.35))

func _draw_over():
	var r := _card()
	Look.pane(hud, r)
	var c := r.get_center().x
	var y := r.position.y
	if secs < 0.0:
		_words(Vector2(c, y + 28.0 * k), "Counted out", 26.0, BAD)
		_words(Vector2(c, y + 58.0 * k), "The others have been home for a while", 14.0)
	else:
		_words(Vector2(c, y + 26.0 * k), "You win!" if place == 1 else "%s place" % PLACES[place - 1], 26.0, TINT if place == 1 else PALE)
		_words(Vector2(c, y + 54.0 * k), Kit.clock(secs) + ("  your best yet" if got.best else "  your best is %s" % Kit.clock(got.was)), 15.0, GOOD if got.best else PALE)
		_words(Vector2(c, y + 76.0 * k), "Best lap %s, %d clean gates, %d missed" % [Kit.clock(me().laps.min()), me().clean, me().missed], 13.0, Look.col("dim"))
		_words(Vector2(c, y + 97.0 * k), "₢%s" % g.fmt(got.pay) if got.pay > 0 else "No money for last place", 16.0, TINT if got.pay > 0 else Look.col("dim"))
		for i in range(got.items.size()):
			_words(Vector2(c, y + (117.0 + i * 18.0) * k), "You won: %s" % Kit.title(got.items[i]), 15.0, GOOD)

# -------------------------------------------------------------------- hands

func _input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventScreenTouch:
		if e.pressed and [out, go, back].any(func(b): return b.visible and b.get_global_rect().grow(6.0).has_point(e.position)):
			return
		get_viewport().set_input_as_handled()
		if not e.pressed:
			held.erase(e.index)
			if e.index == thumb:
				thumb = -1
		elif phase == "garage":
			_tap(e.position)
		elif phase == "race":
			var l := _knobs()
			for n in l:
				if e.position.distance_to(l[n][0]) < l[n][1] * 1.25:
					held[e.index] = n
					return
			if e.position.x < seen.x * 0.6 and thumb < 0:
				thumb = e.index
				thumb_at = [e.position, e.position]
			elif e.position.x >= seen.x * 0.6:
				held[e.index] = "boost"
	elif e is InputEventScreenDrag and e.index == thumb:
		thumb_at[1] = e.position
		var d: Vector2 = thumb_at[1] - thumb_at[0]      # the ring comes along with a thumb that goes far
		if d.length() > THUMB * k * 1.4:
			thumb_at[0] = thumb_at[1] - d.normalized() * THUMB * k * 1.4

func _tap(p: Vector2):
	for z in zones:
		if z[0].has_point(p):
			_press(z[1])
			return

func _gui_input(e: InputEvent):
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton:
		accept_event()
		if e.button_index == MOUSE_BUTTON_LEFT:
			mouse = e.pressed and phase == "race"
			if e.pressed and phase == "garage":
				_tap(e.position)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
		return
	if phase == "race":
		return
	if g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_SPACE]):
		get_viewport().set_input_as_handled()
		begin()
	elif phase == "garage":
		for d in [["ui_up", "move_up", -1, 0], ["ui_down", "move_down", 1, 0], ["ui_left", "move_left", 0, -1], ["ui_right", "move_right", 0, 1]]:
			if e.is_action_pressed(d[0]) or e.is_action_pressed(d[1]):
				get_viewport().set_input_as_handled()
				row = posmod(row + d[2], PARTS.size() + 1)
				if d[3] != 0 and row < PARTS.size():
					turn(PARTS[row], d[3])
				elif d[3] != 0:
					pick(Kit.CLASSES[clampi(Kit.CLASSES.find(cls) + d[3], 0, 2)])
				return

func close():
	if is_queued_for_deletion():
		return
	_stop()
	a.play = null
	room.player.moving = false
	room.player.p = from
	room.hud.visible = true
	Blocks.clear()
	closed.emit()
	queue_free()
