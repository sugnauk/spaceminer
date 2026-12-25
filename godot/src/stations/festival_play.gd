extends RefCounted
## What you can do at a festival's ground (festival_deck.gd makes one, `play`):
##
##   the song     (Song Night) the choir sings a line on the lit steps, and you
##                walk it back: stand on each step in turn until it rings. Three
##                lines, each a note longer. A wrong step gives you the line again.
##   the pollen   (The Bloom) the flower breathes out pollen. Walk through the
##                motes and they follow you; bring them to her before they
##                settle. Three breaths, and after each she opens further.
##   a lantern    (Song Night) let one go with a wish in it
##
## The host and the stalls open festival_panel.gd. Everything counts once a
## festival (festivals.gd did()); after that it is for the fun of it.

const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const Panel_ := preload("res://src/stations/festival_panel.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const NONE := Color(0, 0, 0, 1)

const NOTES := [0.75, 0.84, 1.0, 1.125, 1.26]      # one a step, five that always sound well together
const LINES := [3, 4, 5]
const PAD_R := 19.0
const HOLD := 0.34                   # s on a step until it rings: walking across one is no wrong note
const BEAT := 0.62
const YOUR_T := 9.0                  # s for each of your notes
const TRIES := 3
const BREATHS := [4, 5, 6]
const SPARE := 2                     # motes over what she needs
const MOTE_T := 26.0
const CATCH_R := 21.0
const GIVE_Y := 128.0
const WISHES := [["For somebody far away", "It goes up slowly, and it goes a long way."], ["For the road ahead", "It turns once, as if it were looking for the door, and then it is off."],
	["For everyone who didn't get here", "The people round you go quiet until it is out of sight."]]

var fest
var room
var g
var kind := ""
var host := {}                       # {p, who, face}
var keepers: Array = []              # beside the stalls: {p, who, at}
var stand := Vector2.INF             # where lanterns are lit
var pads: Array = []                 # {p, lit}
var mode := ""                       # "", listen, you, breath, bring, pause
var line := 0                        # which of the three
var tune: Array = []
var i_note := 0
var clock := 0.0
var tries := 0
var on := -1                         # the step you stand on, since `held`
var held := 0.0
var rung := false
var motes: Array = []                # {p, v, t, got, k}
var given := 0
var flash := 0.0
var flown: Array = []                # lanterns you let go: {p, t, k}
var hud                              # the strip that says what to do
var rng := RandomNumberGenerator.new()

func _init(f):
	fest = f
	room = f.room
	kind = f.kind
	rng.seed = 41

## Once its ground is up.
func build():
	g = room.g
	var c: Vector2 = fest.c
	if c == Vector2.INF:
		return
	if kind == "song":
		for i in range(5):
			var x := (i - 2) * 50.0
			var q := c + Vector2(x, 93.0 * sqrt(1.0 - pow(x / 146.0, 2.0)) + 27.0)
			var best := INF
			var at := q
			for dy in range(0, 84, 7):      # further out where something of the deck's is in the way
				for dx in [0.0, 9.0, -9.0, 18.0, -18.0, 27.0, -27.0]:
					var o := Vector2(dx, dy)
					if o.length() < best and not room.blocked(q + o, 11.0) and pads.all(func(k): return (k.p as Vector2).distance_to(q + o) > 42.0):
						best = o.length()
						at = q + o
			q = at
			pads.append({"p": q, "lit": 0.0})
		stand = _free(c + Vector2(176, 78))
		if stand != Vector2.INF:
			room.add_prop("vx_or_plinth", stand, 0, 0.0, Vector2(26, 18))
			room.lamp(stand + Vector2(0, 20))
	var p := _free(c + Vector2(-172, 84))
	if p != Vector2.INF:
		host = {"p": p, "who": Oruun.in_role("singer", "elder") if kind == "song" else Thessil.in_role("grower", "grower"), "face": PI * 0.35}
		room.solids.append(Rect2(p - Vector2(8, 5), Vector2(16, 10)))
		room.glow(p + Vector2(0, 8), 58.0, Color(fest.row.glow, 0.42))
		for o in [Vector2(-27, -4), Vector2(27, -4), Vector2(-24, -18), Vector2(24, -18)]:
			if not room.blocked(p + o, 7.0):
				room.add_prop("vx_or_lantern" if kind == "song" else "vx_fest_pot", p + o, 0, 0.0, Vector2(16, 12))
				fest.lights.push_front([p + Vector2(0, 14), 34.0, 90.0, fest.row.glow, 0.7])
				break
	var r := RandomNumberGenerator.new()
	r.seed = 23
	for q in fest.stalls:
		for s in [58.0, -58.0]:
			var k: Vector2 = q + Vector2(s, 10)
			if not room.blocked(k, 7.0):
				keepers.append({"p": k, "at": q, "who": Oruun.make("kin", r) if kind == "song" else Thessil.make("kin", r), "t": r.randf() * 9.0, "face": PI * 0.5 + (0.35 if s > 0 else -0.35)})
				break

func _free(p: Vector2) -> Vector2:
	for side in [1.0, -1.0]:
		for i in range(40):           # round and round, further out each time
			var o := Vector2.from_angle(i * 2.4) * 9.0 * sqrt(float(i)) * 1.6
			var q := Vector2(fest.c.x + (p.x - fest.c.x) * side, p.y) + o
			if room.blocked(q, 12.0) or room.place_at(q) == "" or room.on_track(q) or pads.any(func(k): return (k.p as Vector2).distance_to(q) < 46.0):
				continue
			if host.is_empty() or q.distance_to(host.p) > 70.0:
				return q
	return Vector2.INF

# ------------------------------------------------------------------ using it

## What of it you stand at (station_deck.gd near), or null.
func near(p: Vector2):
	if g == null or fest.c == Vector2.INF or mode != "":
		return null
	if not host.is_empty() and p.distance_to(host.p + Vector2(0, 14)) < 32.0:
		return _near("host", host.p, str(g.festivals.HOST[kind]).to_upper(), "Work, and how the festival is going")
	if stand != Vector2.INF and p.distance_to(stand + Vector2(0, 14)) < 32.0:
		return _near("lantern", stand, "A LANTERN", "Let one go with a wish in it")
	for k in keepers:
		if p.distance_to(k.at + Vector2(0, 32)) < 40.0:
			return _near("stall", k.at, "FESTIVAL STALL", "Dishes, and things to take home")
	if absf(p.x - fest.c.x) < 150.0 and p.y > fest.c.y + 78.0 and p.y < fest.c.y + 190.0:
		return _near("play", fest.c + Vector2(0, 110), "SING WITH THE CHOIR" if kind == "song" else "HELP HER OPEN",
			"They sing a line, you walk it back on the steps" if kind == "song" else "Walk through the pollen and bring it to her")
	return null

func _near(what: String, p: Vector2, title: String, text: String) -> Dictionary:
	return {"kind": "tram", "p": p, "fest": what, "title": title, "what": text}

func use(what: String):
	match what:
		"host":
			room.open_modal(Panel_.new(g, room, kind, "work"))
		"stall":
			room.open_modal(Panel_.new(g, room, kind, "stall"))
		"lantern":
			room.open_modal(Panel_.new(g, room, kind, "wish", self))
		"play":
			start()

func let_go(i: int):
	flown.append({"p": room.player.p + Vector2(0, -8), "t": 0.0, "k": i % 3})
	for j in range(6):                 # others who were waiting for somebody to go first
		var a := j * 1.05 + 0.4
		flown.append({"p": fest.c + Vector2(cos(a) * 190.0, sin(a) * 125.0), "t": -1.2 - j * 0.5, "k": (i + j) % 3})
	_ring("or_bell", 0.9)
	g.festivals.did("lantern")

func start():
	line = 0
	tries = 0
	if kind == "song":
		_sing(true)
	else:
		_breathe()

func stop(why := ""):
	mode = ""
	motes.clear()
	if hud != null:
		hud.queue_free()
		hud = null
	if why != "" and not g.smoke:
		g.notify(why, g.festivals.COL[kind])

func _ring(k: String, pitch := 1.0, db := -4.0):
	if not g.smoke:
		g.audio.play(k, Vector2.ZERO, db, pitch)

func _tell(text: String):
	if g.smoke:
		return
	if hud == null:
		hud = PanelContainer.new()
		hud.add_theme_stylebox_override("panel", Kiosk.frame(g.festivals.COL[kind]))
		hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		hud.add_child(v)
		for i in range(2):
			var l: Label = Kiosk.caps(g, "", g.festivals.COL[kind]) if i == 0 else g.ui.lbl("", 8, Style.WHITE)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		hud.theme = Kiosk.skin(g, g.festivals.COL[kind])
		room.add_child(hud)
	var v = hud.get_child(0)
	v.get_child(0).text = "%s  ·  %d OF 3" % ["THE CHOIR'S SONG" if kind == "song" else "THE GREAT BLOOM", line + 1]
	v.get_child(1).text = text
	hud.reset_size()
	var vs: Vector2 = hud.get_viewport_rect().size
	hud.position = Vector2((vs.x - hud.size.x) * 0.5, vs.y * 0.16)

# ------------------------------------------------------------------- each frame

func step(dt: float):
	if g == null or fest.c == Vector2.INF:
		return
	flash = maxf(0.0, flash - dt * 0.7)
	for f in flown:
		f.t = float(f.t) + dt
	flown = flown.filter(func(f): return float(f.t) < 11.0)
	for q in pads:
		q.lit = maxf(0.0, float(q.lit) - dt * 1.7)
	if mode == "":
		return
	if room.modal != null:
		return
	var p: Vector2 = room.player.p
	if p.distance_to(fest.c) > 420.0:
		stop("You walked away. They don't mind: come back whenever you like")
		return
	clock += dt
	match mode:
		"listen":
			_listen()
		"you":
			_you(p, dt)
		"bring":
			_bring(p, dt)
		"pause":
			if clock > 2.2:
				if line >= 3:
					stop()
				elif kind == "song":
					_sing(true)
				else:
					_breathe()

# -------------------------------------------------------------------- the song

func _sing(fresh: bool):
	if fresh:
		tune.clear()
		while tune.size() < int(LINES[line]):
			var n := rng.randi() % 5
			if tune.is_empty() or n != int(tune[-1]):
				tune.append(n)
	mode = "listen"
	clock = -0.9
	i_note = 0
	_tell("Listen, and watch the steps")

func _listen():
	if i_note < tune.size() and clock >= i_note * BEAT:
		_note(int(tune[i_note]))
		i_note += 1
	elif i_note >= tune.size() and clock > tune.size() * BEAT + 0.25:
		mode = "you"
		clock = 0.0
		i_note = 0
		on = pad_at(room.player.p)
		held = 0.0
		rung = true                   # the step you happen to stand on doesn't count until you leave it
		_tell("Now you: stand on each step until it rings  0/%d" % tune.size())

func _note(i: int):
	pads[i].lit = 1.0
	_ring("or_bell", float(NOTES[i]))

func pad_at(p: Vector2) -> int:
	for i in range(pads.size()):
		if p.distance_to(pads[i].p) < PAD_R:
			return i
	return -1

func _you(p: Vector2, dt: float):
	var i := pad_at(p)
	if i != on:
		rung = false
		on = i
		held = 0.0
	held += dt
	if on >= 0 and not rung and held >= HOLD:
		rung = true
		_step_on(on)
	elif clock > YOUR_T:
		_wrong("Take your time. Here it is again")

func _step_on(i: int):
	_note(i)
	clock = 0.0
	if i != int(tune[i_note]):
		_wrong("Not quite. Nobody minds. Here it is again")
		return
	i_note += 1
	_tell("Now you: stand on each step until it rings  %d/%d" % [i_note, tune.size()])
	if i_note < tune.size():
		return
	line += 1
	tries = 0
	flash = 1.0
	_ring("or_ring")
	g.festivals.did("song")
	mode = "pause"
	clock = 0.0
	line -= 1
	_tell(["That's it! They heard it at the bar", "The whole hall came in on the last note", "All of it, back to them. The Bell Tree rang by itself"][line])
	line += 1

func _wrong(text: String):
	tries += 1
	if tries >= TRIES:
		stop("The choir laughs, kindly, and saves you a place for the next one")
		return
	_ring("or_crack", 0.8, -10.0)
	_sing(false)
	_tell(text)

# ------------------------------------------------------------------ the pollen

func _breathe():
	mode = "bring"
	clock = 0.0
	given = 0
	motes.clear()
	flash = 0.6
	_ring("or_hum", 1.2)
	var n: int = int(BREATHS[line]) + SPARE
	for i in range(n):
		var to := Vector2.INF
		for k in range(24):
			var a := rng.randf_range(-0.35, PI + 0.35)          # the side you walk on
			var q: Vector2 = fest.c + Vector2(cos(a) * rng.randf_range(185.0, 290.0), sin(a) * rng.randf_range(135.0, 215.0) + 10.0)
			if not room.blocked(q, 10.0) and room.place_at(q) != "" and not room.on_track(q) and motes.all(func(m): return (m.to as Vector2).distance_to(q) > 46.0):
				to = q
				break
		if to != Vector2.INF:
			motes.append({"p": fest.c + Vector2(0, 10), "to": to, "t": -i * 0.12, "got": false, "k": i})
	_tell("Walk through the pollen before it settles")

func need() -> int:
	return mini(int(BREATHS[clampi(line, 0, 2)]), motes.size() + given)

func held_motes() -> int:
	return motes.filter(func(m): return m.got).size()

func _bring(p: Vector2, dt: float):
	var before := held_motes()
	var behind := p
	for m in motes:
		m.t = float(m.t) + dt
		if m.got:
			m.p = (m.p as Vector2).lerp(behind + (m.p as Vector2).direction_to(behind) * -11.0, minf(1.0, dt * 7.0))
			behind = m.p
		elif float(m.t) > 0.0:
			m.p = (fest.c + Vector2(0, 10)).lerp(m.to, smoothstep(0.0, 1.0, minf(1.0, float(m.t) / 2.4))) + Vector2(sin(float(m.t) * 1.3 + m.k), cos(float(m.t) * 1.1 + m.k * 2.0)) * 7.0
			if float(m.t) > 0.8 and p.distance_to(m.p) < CATCH_R:
				m.got = true
				_ring("or_bell", 1.0 + 0.1 * before, -9.0)
	motes = motes.filter(func(m): return m.got or float(m.t) < MOTE_T)
	var have := held_motes()
	if have > 0 and p.y > fest.c.y - 20.0 and _edge(p) < 1.26:
		given += have
		motes = motes.filter(func(m): return not m.got)
		flash = maxf(flash, 0.7)
		_ring("or_bell", 0.8 + 0.08 * given)
		have = 0
	if have != before or int(clock) != int(clock - dt):
		_tell("Bring it to her  %d/%d   ·   %d s" % [given, int(BREATHS[line]), maxi(0, ceili(MOTE_T - clock))] if have > 0 else "Walk through the pollen before it settles  %d/%d   ·   %d s" % [given, int(BREATHS[line]), maxi(0, ceili(MOTE_T - clock))])
	if given >= int(BREATHS[line]):
		flash = 1.0
		_ring("or_ring")
		g.festivals.did("bloom")
		_tell(["She felt that. The outer leaves are moving", "Look at her! Somebody get Imbry", "Wide open, and everybody has stopped talking"][line])
		line += 1
		tries = 0
		fest.opened = maxi(fest.opened, line)
		motes.clear()
		mode = "pause"
		clock = 0.0
	elif clock > MOTE_T + 4.0 or given + motes.size() < int(BREATHS[line]):
		tries += 1
		if tries >= TRIES:
			stop("She'll breathe out again in a while. Come back and try then")
		else:
			_breathe()
			_tell("It settled. Never mind, she has plenty. Again")

## How far out from her bed, 1 at its edge.
func _edge(p: Vector2) -> float:
	return ((p - fest.c) / (fest.GROUND * 0.5)).length()

# --------------------------------------------------------------------- drawing

func draw(v):
	if g == null or fest.c == Vector2.INF:
		return
	var t: float = room.t
	var z: float = room.floor_z(fest.c)
	for q in pads:
		if room.visible_at(q.p, 40.0):
			var lit: float = q.lit
			v.put("vx_fest_or_pad" + ("_on" if lit > 0.12 else ""), q.p, 0.0, 1.0, NONE, room.floor_z(q.p), q.p.y - 200.0)
			if lit > 0.05:
				v.add_light(q.p, 14.0, 46.0 + 50.0 * lit, Color(1.0, 0.8, 0.5), 1.1 * lit)
				v.add_halo(q.p, 6.0, 34.0 * lit + 8.0, Color(1.0, 0.82, 0.5, 0.5 * lit), 0.0)
	if on >= 0 and mode == "you" and not rung:
		v.add_halo(pads[on].p, 6.0, 12.0 + 22.0 * held / HOLD, Color(0.8, 0.7, 1.0, 0.4), 0.0)
	if not host.is_empty() and room.visible_at(host.p, 40.0):
		_person(v, host, t, 0.0)
	for k in keepers:
		if room.visible_at(k.p, 40.0):
			_person(v, k, t, float(k.t))
	if stand != Vector2.INF and room.visible_at(stand, 40.0):
		v.put("vx_fest_or_float0", stand, sin(t * 0.4) * 0.2, 1.0, NONE, room.floor_z(stand) + 15.0, stand.y + 0.3)
		v.add_light(stand + Vector2(0, 10), 26.0, 70.0, Color(1.0, 0.78, 0.45), 0.6)
	for m in motes:
		if float(m.t) > 0.0:
			var k := 1.0 if m.got else clampf(MOTE_T - float(m.t), 0.0, 1.0)
			v.add_halo(m.p, 17.0 + 3.0 * sin(t * 2.0 + m.k), 15.0 * k, Color(1.0, 0.86, 0.4, 0.55 * k), 0.0)
			v.add_halo(m.p, 17.0 + 3.0 * sin(t * 2.0 + m.k), 5.0 * k, Color(1.0, 0.97, 0.8, 0.95 * k), 0.0)
	for f in flown:
		if float(f.t) > 0.0:
			var u := float(f.t) / 11.0
			var k := smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.86, 1.0, u))
			var up := 16.0 + 300.0 * u * (0.5 + 0.5 * u)
			v.put("vx_fest_or_float%d" % int(f.k), f.p + Vector2(10.0 * sin(float(f.t) * 0.8), 0), 0.3 * sin(float(f.t) * 0.6), k, NONE, up, f.p.y + 60.0)
			v.add_halo(f.p + Vector2(10.0 * sin(float(f.t) * 0.8), 0), up + 14.0, 19.0 * k, Color(1.0, 0.8, 0.45, 0.6 * k), 0.0)
	if flash > 0.02:
		v.add_light(fest.c + Vector2(0, 40), z + 90.0, 330.0, g.festivals.COL[kind], 1.6 * flash)
		for i in range(26):
			var a := i * 2.399
			var r := (1.0 - flash) * 170.0 + 26.0
			v.add_halo(fest.c + Vector2(cos(a) * r, sin(a) * r * 0.62), z + 50.0 + 80.0 * (1.0 - flash) + i * 2.0, 9.0 * flash, Color(g.festivals.COL[kind], 0.7 * flash), 0.0)

func _person(v, k: Dictionary, t: float, o: float):
	var u := sin(t * 1.1 + o)
	var talk := fposmod(t * 0.31 + o, 3.0) < 1.6
	var p: Vector2 = room.player.p
	var turn := clampf(angle_difference(float(k.face), ((p - (k.p as Vector2)) as Vector2).angle()), -0.7, 0.7) if p.distance_to(k.p) < 90.0 else 0.15 * u
	Oruun.put(v, k.who, "idle", k.p, float(k.face) + 0.04 * u, room.floor_z(k.p), k.p.y, 0.0, "talk%d" % (int(t * 1.6 + o) % 2) if talk else "", turn)
