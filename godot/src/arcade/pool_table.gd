extends Control
## A pool table from above, and a game of eight-ball (pool.gd) against somebody
## who stands round it. Opened as a modal by the place you stand in. Costs
## nothing, pays nothing; get up whenever you like.
##
## Put a finger or the mouse down anywhere and pull back, away from where the
## white should go: how far is how hard. Pull in again to call it off. With the
## white in hand, drag it first. Keys: left and right turn the cue (up and down
## finely), hold space or interact to draw it back, let go to shoot.

signal closed

const Pool := preload("res://src/arcade/pool.gd")
const Blocks := preload("res://src/arcade/blocks.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const TINT := Color("#9fe0b4")
const RIM := 15.0                # the wooden edge, in the table's own lengths
const PANEL := 104.0
const PULL := 130.0              # px of pull for the hardest shot
const NEAR := 11.0               # a finger this near the white, when you may move it, moves it
const COLS := {1: "#f2c230", 2: "#3f6fe0", 3: "#e0483c", 4: "#8a55d0", 5: "#ee8a35", 6: "#3da765", 7: "#a03a3a", 8: "#20232e"}
const LINES := {"hello": ["Rack's set. You break.", "Winner stays on. That's usually me.", "Mind the cloth, it's older than the station."],
	"pot": ["That's how it's done.", "One more.", "Thank you very much."], "miss": ["The table's crooked.", "Tch.", "Somebody bumped the deck."],
	"foul": ["Don't say a word.", "I meant that."], "yours": ["Nice one.", "Lucky.", "Not bad at all."],
	"won": ["Good game. Rack them again?", "Next time I'll use the other hand."], "lost": ["You got me. Again?", "All right, that was good."]}

var g
var arcade
var place := ""
var who: Dictionary              # {name, skill}
var game := Pool.new()
var bed: Control                 # the table, drawn once
var play: Control                # balls, cue, line
var top: Control                 # words
var out: Button
var more: Button
var seen := Vector2.ZERO
var inset := Vector3.ZERO
var u := 2.0
var at := Vector2.ZERO           # the cloth's own corner on the screen
var dir := Vector2.RIGHT
var pull := 0.0                  # 0 to 1
var grab := {}                   # {i: finger or -1, from, on: "aim" or "ball"}
var charging := false            # with a key
var think_t := 0.0
var shot := {}                   # theirs, lined up
var drawn := 0.0                 # their cue going back
var strike := 0.0                # the cue going through, just after a shot
var was := Vector2.ZERO          # where the white stood then
var sinks: Array = []            # {id, hole, t, p}
var say := ""
var say_t := 0.0
var seen_turn := 0
var t := 0.0
var counted := false

func _init(game_, place_: String, seed_ := -1):
	g = game_
	arcade = g.arcade
	place = place_
	who = arcade.player(place)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
	for d in [_draw_bed, _draw_play, _draw_top]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(d)
		add_child(c)
	bed = get_child(0)
	play = get_child(1)
	top = get_child(2)
	out = Look.action_bar(g, "Leave", close, TINT, "", false)
	more = Look.action_bar(g, "Rack them again", func(): rack(randi()), TINT)
	add_child(out)
	add_child(more)
	rack(seed_ if seed_ >= 0 else randi())

func rack(seed_: int):
	var last := game.winner
	game = Pool.new()
	game.start(seed_, 0 if last < 0 else last)
	dir = Vector2.RIGHT
	counted = false
	sinks.clear()
	shot = {}
	think_t = 0.0
	seen_turn = game.turn
	more.visible = false
	_say("hello")

func _say(k: String):
	say = LINES[k][randi() % LINES[k].size()]
	say_t = 3.4

func _ready():
	Notch.ask(true)
	_place()

func _exit_tree():
	Notch.ask(false)

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	var free := Vector2(seen.x - inset.x - inset.y - PANEL * 2.0, seen.y - inset.z - 62.0)
	u = minf(free.x / (Pool.L + RIM * 2.0), free.y / (Pool.W + RIM * 2.0))
	at = Vector2(inset.x + (seen.x - inset.x - inset.y) * 0.5, 6.0 + free.y * 0.5) - Vector2(Pool.L, Pool.W) * u * 0.5
	for c in [bed, top]:
		c.size = seen
		c.queue_redraw()
	play.position = at
	play.scale = Vector2(u, u)
	out.position = Vector2(inset.x + 12.0, 10.0)
	out.size = out.get_combined_minimum_size()
	more.size = more.get_combined_minimum_size()
	more.position = Vector2(at.x + Pool.L * u * 0.5 - more.size.x * 0.5, at.y + Pool.W * u * 0.5 + 26.0)

func yours() -> bool:
	return game.turn == 0 and not game.moving and game.winner < 0 and strike <= 0.0

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	dt = minf(dt, 0.05)
	t += dt
	say_t -= dt
	strike = maxf(0.0, strike - dt)
	for s in sinks:
		s.t += dt
	sinks = sinks.filter(func(s): return s.t < 0.35)
	var busy: bool = game.moving
	game.step(dt)
	_hear()
	if busy and not game.moving:
		_settled()
	if yours():
		_keys(dt)
	elif game.turn == 1 and not game.moving and game.winner < 0 and strike <= 0.0:
		_theirs(dt)
	play.queue_redraw()
	top.queue_redraw()

func _hear():
	var loud := {}
	for h in game.heard:
		loud[h[0]] = maxf(float(loud.get(h[0], 0.0)), h[1])
	for k in loud:
		if loud[k] > 0.015:
			g.audio.play("pl_" + k, Vector2.ZERO, lerpf(-20.0, 0.0, sqrt(loud[k])), 0.0)
	game.heard.clear()
	for id in game.potted:
		if not game.balls[id].on and game.balls[id].has("hole"):
			sinks.append({"id": id, "hole": game.balls[id].hole, "t": 0.0, "p": game.balls[id].p})
			game.balls[id].erase("hole")

func _settled():
	if game.winner >= 0:
		if not counted:
			counted = true
			arcade.pooled(game.winner == 0)
		_say("lost" if game.winner == 0 else "won")
		more.visible = true
		return
	var foul: bool = game.said.begins_with("Foul")
	var before := seen_turn
	seen_turn = game.turn
	if before == 1:
		_say("foul" if foul else ("pot" if game.turn == 1 else "miss"))
	elif not game.potted.is_empty() and not foul:
		_say("yours")
	shot = {}
	think_t = 0.0
	if game.turn == 0:
		dir = _toward()

## Where your cue points when your turn comes: at the nearest ball of yours.
func _toward() -> Vector2:
	var best := dir
	var d := INF
	for i in game.allowed(0):
		var o: Vector2 = game.balls[i].p - game.balls[0].p
		if o.length() < d:
			d = o.length()
			best = o.normalized()
	return best

func _keys(dt: float):
	if not grab.is_empty():
		return
	var a := Input.get_axis("move_left", "move_right") * 1.3 + Input.get_axis("move_up", "move_down") * 0.12
	if a != 0.0:
		dir = dir.rotated(a * dt)
	var held: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_action_pressed("interact")
	if charging:
		if held:
			pull = minf(1.0, pull + dt * 0.75)
		else:
			_shoot()

func _shoot():
	charging = false
	grab = {}
	if pull > 0.03 and yours():
		_hit(dir, pull)
	pull = 0.0

func _hit(d: Vector2, power: float):
	was = game.balls[0].p
	strike = 0.22
	dir = d
	game.shoot(d, power)

func _theirs(dt: float):
	think_t += dt
	if shot.is_empty():
		if think_t > 0.7:
			shot = game.think(who.skill)
			think_t = 0.0
		return
	dir = dir.slerp(shot.dir, minf(1.0, dt * 5.0)) if dir.dot(shot.dir) > -0.95 else shot.dir
	drawn = clampf((think_t - 0.9) / 0.5, 0.0, 1.0) * shot.power
	if think_t > 1.6:
		drawn = 0.0
		_hit(shot.dir, shot.power)
		shot = {}
		think_t = 0.0

# -------------------------------------------------------------------- hands

func _table(p: Vector2) -> Vector2:
	return (p - at) / u

func _down(i: int, p: Vector2):
	if not yours() or not grab.is_empty():
		return
	grab = {"i": i, "from": p, "on": "ball" if game.hand and _table(p).distance_to(game.balls[0].p) < NEAR else "aim"}
	pull = 0.0
	charging = false

func _move(i: int, p: Vector2):
	if grab.is_empty() or grab.i != i:
		return
	if grab.on == "ball":
		game.place(_table(p).clamp(Vector2(Pool.R, Pool.R), Vector2(Pool.L - Pool.R, Pool.W - Pool.R)))
		return
	var d: Vector2 = grab.from - p
	if d.length() > 9.0:
		dir = d.normalized()
	pull = clampf((d.length() - 9.0) / PULL, 0.0, 1.0)

func _up(i: int):
	if grab.is_empty() or grab.i != i:
		return
	if grab.on == "aim":
		_shoot()
	grab = {}

func _input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventScreenTouch:
		var on_button: bool = [out, more].any(func(b): return b.visible and b.get_global_rect().grow(6.0).has_point(e.position))
		if e.pressed and on_button:
			return
		get_viewport().set_input_as_handled()
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index)
	elif e is InputEventScreenDrag:
		_move(e.index, e.position)

func _gui_input(e: InputEvent):
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			_down(-1, e.position)
		else:
			_up(-1)
	elif e is InputEventMouseMotion:
		_move(-1, e.position)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
	elif g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		if game.winner >= 0:
			rack(randi())
		elif yours() and grab.is_empty() and not charging:
			charging = true
			pull = 0.0

func close():
	if is_queued_for_deletion():
		return
	Blocks.clear()
	closed.emit()
	queue_free()

# ------------------------------------------------------------------ drawing

## The table and the floor round it, in blocks like the one you walked up to.
func _draw_bed():
	var b := 2.0 * u                 # a block of it
	bed.draw_rect(Rect2(Vector2.ZERO, seen), Color("#1b1512"))
	var plank := 26.0
	for y in range(ceili(seen.y / plank)):
		for x in range(-1, ceili(seen.x / 150.0) + 1):
			var h := absi(hash([x, y])) % 100 / 100.0
			bed.draw_rect(Rect2(x * 150.0 + (y % 3) * 50.0, y * plank, 149.0, plank - 1.0), Color("#3a2619").lerp(Color("#4a3120"), h))
	var mid := at + Vector2(Pool.L, Pool.W) * u * 0.5
	for i in range(7):               # the lamp over it
		bed.draw_circle(mid, Pool.L * u * (0.9 - i * 0.09), Color(1.0, 0.75, 0.42, 0.028))
	for y in [0.0, seen.y * 0.72]:
		bed.draw_rect(Rect2(0, y, seen.x, seen.y * 0.28), Color(0, 0, 0, 0.12))
	var r := Rect2(at - Vector2(RIM, RIM) * u, Vector2(Pool.L + RIM * 2.0, Pool.W + RIM * 2.0) * u)
	bed.draw_rect(Rect2(r.position + Vector2(0, 10), r.size).grow(3.0), Color(0, 0, 0, 0.4))
	bed.draw_rect(Rect2(r.position + Vector2(0, 6), r.size), Color("#5b3820"))
	var nx := roundi(r.size.x / b)
	var ny := roundi(r.size.y / b)
	var s := r.size / Vector2(nx, ny)
	for y in range(ny):
		for x in range(nx):
			var inner := x > 5 and y > 5 and x < nx - 6 and y < ny - 6
			if inner or (x in [0, nx - 1] and y in [0, ny - 1]):
				continue
			var c := Color("#a8693c").lerp(Color("#b97847"), absi(hash([x / 5, y, 3])) % 100 / 100.0 if y < 6 or y > ny - 7 else absi(hash([x, y / 5, 4])) % 100 / 100.0)
			_block(bed, Rect2(r.position + Vector2(x, y) * s, s), c.lightened(0.12) if y == 0 or x == 0 else c)
	var cloth := Rect2(at, Vector2(Pool.L, Pool.W) * u)
	bed.draw_rect(cloth.grow(3.2 * u), Color("#1f5a3c"))
	for k in [[Rect2(cloth.position.x, cloth.position.y - 3.2 * u, cloth.size.x, 3.2 * u), 0.0], [Rect2(cloth.position.x, cloth.end.y, cloth.size.x, 3.2 * u), 0.14]]:
		bed.draw_rect(k[0], Color("#2a7550").lightened(k[1]))
	for x in [cloth.position.x - 3.2 * u, cloth.end.x]:
		bed.draw_rect(Rect2(x, cloth.position.y, 3.2 * u, cloth.size.y), Color("#2a7550").lightened(0.06))
	bed.draw_rect(cloth, Color("#358a5f"))
	for y in range(int(Pool.W / 2.0)):   # the weave
		for x in range(int(Pool.L / 2.0)):
			if (x + y) % 2 == 0:
				bed.draw_rect(Rect2(at + Vector2(x, y) * 2.0 * u, Vector2(2, 2) * u), Color(1, 1, 1, 0.012 + 0.018 * (absi(hash([x, y])) % 3)))
	bed.draw_rect(Rect2(cloth.position, Vector2(cloth.size.x, 1.6 * u)), Color(0, 0, 0, 0.2))      # the cushions' shade
	bed.draw_rect(Rect2(cloth.position, Vector2(1.6 * u, cloth.size.y)), Color(0, 0, 0, 0.12))
	bed.draw_rect(Rect2(at + Vector2(Pool.HEAD, 0) * u, Vector2(0.5 * u, cloth.size.y)), Color(1, 1, 1, 0.13))
	bed.draw_rect(Rect2(at + (Vector2(Pool.FOOT, Pool.W * 0.5) - Vector2(0.8, 0.8)) * u, Vector2(1.6, 1.6) * u), Color(1, 1, 1, 0.3))
	for i in [1, 2, 3, 5, 6, 7]:     # the marks along the rim
		for y in [-RIM * 0.62, Pool.W + RIM * 0.62]:
			_block(bed, Rect2(at + (Vector2(Pool.L * i / 8.0, y) - Vector2(1, 1)) * u, Vector2(2, 2) * u), Color("#f1e8d2"))
	for i in [1, 2, 3]:
		for x in [-RIM * 0.62, Pool.L + RIM * 0.62]:
			_block(bed, Rect2(at + (Vector2(x, Pool.W * i / 4.0) - Vector2(1, 1)) * u, Vector2(2, 2) * u), Color("#f1e8d2"))
	for k in range(6):
		var p: Vector2 = Pool.POCKETS[k] + (Vector2(0, signf(Pool.POCKETS[k].y - 50.0) * 2.0) if k in [1, 4] else (Pool.POCKETS[k] - Vector2(Pool.L, Pool.W) * 0.5).sign() * 1.0)
		for y in range(-5, 6):
			for x in range(-5, 6):
				var d := Vector2(x, y).length()
				var q := Rect2(at + (p + Vector2(x, y) * 1.6 - Vector2(0.8, 0.8)) * u, Vector2(1.6, 1.6) * u)
				if d <= 3.7:
					bed.draw_rect(q, Color("#07080c") if y > -2 else Color("#12141c"))
				elif d <= 5.1 and not Rect2(0, 0, Pool.L, Pool.W).grow(-0.5).has_point(p + Vector2(x, y) * 1.6):
					_block(bed, q, Color("#c89548"))
	# what the words stand on
	for x in [inset.x + 8.0, seen.x - inset.y - PANEL + 2.0]:
		bed.draw_rect(Rect2(x, 58.0, PANEL - 10.0, seen.y - inset.z - 58.0 - 62.0), Color(0.05, 0.04, 0.04, 0.72))

func _block(ci: CanvasItem, r: Rect2, c: Color):
	ci.draw_rect(r, c.darkened(0.3))
	ci.draw_rect(Rect2(r.position, r.size - Vector2(0.8, 0.8)), c)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x - 0.8, 0.8)), c.lightened(0.18))

const DISC := 9                  # blocks across a ball
static var _discs := {}

## A ball of blocks, lit from above left, without its marks.
static func disc(c: Color) -> Array:
	var key := c.to_html()
	if not _discs.has(key):
		var rows: Array = []
		for y in range(DISC):
			var row: Array = []
			for x in range(DISC):
				var q := Vector2(x + 0.5, y + 0.5) / DISC * 2.0 - Vector2.ONE
				if q.length() > 1.03:
					row.append(null)
					continue
				var n := Vector3(q.x, q.y, sqrt(maxf(0.0, 1.0 - q.length_squared())))
				var l := n.dot(Vector3(-0.42, -0.55, 0.72))
				row.append(c.darkened(clampf(0.5 - l * 0.55, 0.0, 0.6)).lightened(clampf(l - 0.72, 0.0, 0.3)))
			rows.append(row)
		_discs[key] = rows
	return _discs[key]

static var _faces := {}

## The same with what shows of its white (a cap at either end of a striped one,
## a spot on a plain one), as a small texture; how it lies is told to 1 part in 8.
static func face(id: int, q: Basis) -> ImageTexture:
	var ax := q.z
	if ax.z < 0.0:
		ax = -ax
	var way := Vector3i((ax * 8.0).round())
	var key := [id, way] if id > 0 else [0, Vector3i.ZERO]
	if not _faces.has(key):
		if _faces.size() > 700:
			_faces.clear()
		var n := Vector3(way).normalized()
		var col := Color("#f4f0e4") if id == 0 else Color(COLS[id if id < 9 else id - 8])
		var a := disc(col)
		var w := disc(Color("#f4f0e4"))
		var img := Image.create(DISC, DISC, false, Image.FORMAT_RGBA8)
		for y in range(DISC):
			for x in range(DISC):
				if a[y][x] == null:
					continue
				var p := Vector2(x + 0.5, y + 0.5) / DISC * 2.0 - Vector2.ONE
				var s := Vector3(p.x, p.y, sqrt(maxf(0.0, 1.0 - p.length_squared())))
				var k := absf(s.dot(n))
				var white: bool = id > 8 and k > 0.62 or id > 0 and id < 9 and s.dot(n) > 0.9
				img.set_pixel(x, y, w[y][x] if white else a[y][x])
		_faces[key] = ImageTexture.create_from_image(img)
	return _faces[key]

func _ball(ci: CanvasItem, id: int, p: Vector2, q: Basis, r := Pool.R, dim := 1.0):
	ci.draw_texture_rect(face(id, q), Rect2(p - Vector2(r, r) * 1.06, Vector2(r, r) * 2.12), false, Color(dim, dim, dim))

func _draw_play():
	play.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for s in sinks:
		var k: float = s.t / 0.35
		_ball(play, s.id, (s.p as Vector2).lerp(Pool.POCKETS[s.hole], minf(1.0, k * 2.0)), game.balls[s.id].q, Pool.R * (1.0 - 0.45 * k), 1.0 - k * 0.85)
	var w: Vector2 = game.balls[0].p
	var mine := yours()
	if mine or not shot.is_empty():
		_line(w, mine)
	for b in game.balls:
		if b.on:
			play.draw_circle(b.p + Vector2(0.9, 1.5), Pool.R * 1.02, Color(0, 0.05, 0.02, 0.32))
	if mine:                         # yours, ringed
		for i in game.allowed(0):
			if game.kind[0] >= 0:
				play.draw_arc(game.balls[i].p, Pool.R + 1.0, 0, TAU, 24, Color(1, 1, 1, 0.34 + 0.12 * sin(t * 4.0)), 0.5)
	for i in range(15, -1, -1):
		if game.balls[i].on:
			_ball(play, i, game.balls[i].p, game.balls[i].q)
	if mine and game.hand:
		play.draw_arc(w, Pool.R + 2.6 + 0.5 * sin(t * 5.0), 0, TAU, 28, Color("#ffce5c"), 0.7)
	if mine or not shot.is_empty() or strike > 0.0:
		var from := was if strike > 0.0 else w
		var back: float = (pull if mine else drawn) * 24.0 + 1.2
		if strike > 0.0:
			back = -4.0 * (1.0 - strike / 0.22)
		_cue(from - dir * (Pool.R + back), 1.0 if strike <= 0.0 else strike / 0.22)

## Where it would go: the white's way to what it meets, and where that goes then.
func _line(w: Vector2, mine: bool):
	var hit := game.ray(w, dir)
	var far: float = hit[0]
	var end := w + dir * far
	var fade := 0.75 if mine else 0.3
	var d := Pool.R + 2.0
	while d < far:
		play.draw_rect(Rect2(w + dir * d - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), Color(1, 1, 1, fade))
		d += 3.6
	if not mine:
		return
	play.draw_arc(end, Pool.R, 0, TAU, 24, Color(1, 1, 1, 0.65), 0.5)
	if hit[1] > 0:
		var b: Vector2 = game.balls[hit[1]].p
		var n := (b - end).normalized()
		var ok: bool = game.allowed(0).has(hit[1])
		play.draw_line(b + n * (Pool.R + 1.0), b + n * (Pool.R + 1.0 + 20.0 * maxf(0.25, n.dot(dir))), Color("#fff2c4") if ok else Color("#ff8a6a"), 0.8)

func _cue(tip: Vector2, fade: float):
	var long := 118.0
	play.draw_line(tip - dir * 2.0 + Vector2(1.5, 3.0), tip - dir * long + Vector2(3.0, 5.0), Color(0, 0, 0, 0.22 * fade), 2.0)
	for q in [[0.0, 1.6, "#5b8fd6", 1.2], [1.6, 4.0, "#f3ecd8", 1.3], [4.0, 62.0, "#d9b483", 1.7], [62.0, 66.0, "#f3ecd8", 2.0], [66.0, long, "#6a2f2a", 2.4]]:
		play.draw_line(tip - dir * q[0], tip - dir * q[1], Color(Color(q[2]), fade), q[3])
		play.draw_line(tip - dir * q[0] + dir.orthogonal() * q[3] * 0.25, tip - dir * q[1] + dir.orthogonal() * q[3] * 0.25, Color(1, 1, 1, 0.16 * fade), q[3] * 0.3)

func _draw_top():
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var x0 := [inset.x + 8.0, seen.x - inset.y - PANEL + 2.0]
	var w := PANEL - 10.0
	for p in range(2):
		var on: bool = game.turn == p and game.winner < 0
		if on:
			top.draw_rect(Rect2(x0[p], 58.0, w, 3.0), Color("#ffce5c"))
		_words(["You", who.name][p], Vector2(x0[p], 82), w, 17, Color.WHITE if on else Color("#a9b2c2"))
		_words("any ball" if game.kind[p] < 0 else ["plain", "stripes"][game.kind[p]], Vector2(x0[p], 99), w, 13, Color("#a9b2c2"))
		if game.kind[p] >= 0:            # what is left to pot
			var l := game.left_of(p)
			if l.is_empty():
				l = [8]
			for i in range(l.size()):
				_ball(top, l[i], Vector2(x0[p] + w * (0.3 + 0.4 * (i % 2)), 122.0 + 24.0 * (i / 2)), Basis(Vector3(1, 0, 0), 0.5) , 9.0)
	if say_t > 0.0:
		var f := Look.FACE
		top.draw_multiline_string(f, Vector2(x0[1] + 6.0, seen.y - inset.z - 124.0), "\"%s\"" % say, HORIZONTAL_ALIGNMENT_LEFT, w - 10.0, 13, 4, Color(1.0, 0.86, 0.6, clampf(say_t * 2.0, 0.0, 1.0)))
	var line := ""
	if game.winner >= 0:
		line = game.said
	elif yours():
		line = "Drag the white where you want it, then pull back to shoot" if game.hand else "Pull back anywhere, let go to shoot"
		if not g.touch:
			line += "  ·  or turn with left and right and hold space"
	elif game.turn == 1 and not game.moving:
		line = who.name + " is lining up"
	if game.said != "" and game.winner < 0 and not game.moving:
		line = game.said + ".  " + line
	_words(line, Vector2(inset.x, seen.y - inset.z - 22.0), seen.x - inset.x - inset.y, 15, Color("#f3eee4"))
	if pull > 0.0 and yours():           # how hard
		var r := Rect2(x0[0] + w * 0.5 - 8.0, seen.y - inset.z - 210.0, 16.0, 80.0)
		top.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.6))
		for i in range(10):
			if pull * 10.0 > i:
				_block(top, Rect2(r.position.x, r.end.y - (i + 1) * 8.0, 16.0, 7.0), Color("#5fe08a").lerp(Color("#f2604f"), i / 9.0))
	if game.winner >= 0:
		var c := at + Vector2(Pool.L, Pool.W) * u * 0.5
		top.draw_rect(Rect2(at.x, c.y - 62.0, Pool.L * u, 142.0), Color(0.03, 0.03, 0.04, 0.8))
		Blocks.text(top, "YOU WIN" if game.winner == 0 else "YOU LOSE", c - Vector2(0, 42), 6.0, Color("#ffce5c") if game.winner == 0 else Color("#a9b2c2"), 1)
		var s: Array = arcade.st().pool
		_words("Won %d, lost %d" % [s[0], s[1]], Vector2(at.x, c.y + 10.0), Pool.L * u, 14, Color("#a9b2c2"))

func _words(s: String, p: Vector2, w: float, px: int, c: Color):
	top.draw_string(Look.FACE, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, px, c)
