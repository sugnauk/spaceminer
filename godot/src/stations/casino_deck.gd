extends "res://src/stations/deck_room.gd"
## The Perihelion, the only casino in the galaxy: a gilded hall in the shade of
## its own shield, close in round a star. One deck in three steps
## (casino_plans.gd) round the Orbit wheel, with the star in the north window.
## Models: art/voxel/pipeline/casino.py.

const Plans := preload("res://src/stations/casino_plans.gd")
const CardTable := preload("res://src/broadside/table.gd")
const Watch := preload("res://src/stations/casino_watch.gd")
const People := preload("res://src/broadside/people.gd")
const SUN := preload("res://shaders/sun.gdshader")
const STAR := Vector2(60, -6.4)           # where the star stands, tiles, and how wide
const STAR_R := 10.5
const NONE := Color(0, 0, 0, 1)
const LOOK := {"bg": "#0a0408", "amb": "#4a3630", "lamp": "#ffc474", "lamp_k": 0.8, "pool": "#ffb04a2c", "hall": "#8a6a3a", "sun": 0.5, "grain": 0.1,
	"crowd": {"plate": "vector", "guard": 0.05, "crew": 0.0, "helmet": 0.02, "bot": 0.04, "size": 1.0, "oruun": 0.1, "thessil": 0.08}}
## Where the players sit round a table (from its middle), and the one who deals.
const SEATS := {"redline": [Vector2(-44, 12), Vector2(-26, 31), Vector2(0, 40), Vector2(26, 31), Vector2(44, 12)],
	"dice": [Vector2(-50, 33), Vector2(-22, 35), Vector2(8, 35), Vector2(38, 34), Vector2(-68, 6), Vector2(68, 6), Vector2(-36, -31), Vector2(36, -31)],
	"bets": [Vector2(-28, 25), Vector2(4, 27), Vector2(32, 25)]}
const DEALER := {"redline": Vector2(0, -19), "dice": Vector2(0, -32), "bets": Vector2(0, -25)}

## What you play at each kind of table (casino/casino.gd GAMES), and how far round it you can stand.
const PLAYS := {"orbit": ["orbit", Vector2(200, 150)], "redline": ["redline", Vector2(94, 44)], "dice": ["meteors", Vector2(120, 44)],
	"reel": ["reels", Vector2(8, 36)], "house": ["broadside", Vector2(50, 30)]}
const AROUND := 30.0
const MINE := {"orbit": Vector2(0, 152), "redline": Vector2(0, 40), "meteors": Vector2(8, 35), "reels": Vector2(0, 26)}     # your own place at each, always free
const CLOTH := Vector2(0, 104)            # where the bets for the great wheel go down, from its middle
const SIGNS := {"bar": ["THE AFTERGLOW", "Bar · something cold beside a star"]}

var tables: Array = []          # {id, p, r: where it can be played from}
var folk: Array = []            # dealers and players: {p, who, face, sit, what}
var at_table = null             # the game you sit at (casino/table.gd)
var watch                       # the heist, up here (casino_watch.gd)
var star: ColorRect
var under: Node2D               # dark behind the floor, or the star shines through its joints

func pick_region(o: Dictionary, args: Array):
	super(o, args)
	rs = rs.duplicate()
	rs.merge(LOOK, true)
	rs["sub"] = "Under the star · credits only"
	lamp_col = Color(str(rs.lamp))
	lamp_k = float(rs.lamp_k)
	pool_col = Color(str(rs.pool))
	kit = "gilt"

func make_plan() -> Dictionary:
	return Plans.plan()

func setup(game, o := {}):
	super(game, o)
	star = ColorRect.new()
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SUN
	m.set_shader_parameter("tint", Color(1.0, 0.62, 0.28))
	m.set_shader_parameter("power", 0.6)
	star.material = m
	under = Node2D.new()
	under.show_behind_parent = true      # as the baked floor is
	under.draw.connect(_draw_under)
	world.add_child(under)
	world.move_child(under, 0)
	add_child(star)
	move_child(star, sky.get_index() + 1)
	watch = Watch.new(self)

func floor_name(f: int) -> String:
	return str(FLOORS[f].name)

## Its own sky: from here there is only the star.
func air_sky() -> Dictionary:
	return {}

func adverts() -> bool:
	return false

## The whole north side of the balcony is glass: nothing there but its ribs.
func wall_model(what: String, x: int, y: int) -> String:
	if what == "back" and y < 8:
		return "vx_cas_glass"
	return super(what, x, y)

func furnish(f: int):
	for m in deck.marks:
		_place(str(m[0]), at(f, m[1], m[2]), int(m[3]) if m.size() > 3 else 0)
	for l in deck.lamps:
		lamp(at(f, l[0], l[1]))

func shop_sign(z: int) -> Array:
	return SIGNS.get(str(Items.ZONES[z].id), super(z))

func map_pois(f: int) -> Array:
	var out: Array = []
	for m in [["orbit", "The Orbit wheel"], ["house", "The house's Broadside table"], ["cage", "The cashier"], ["dice", "Meteors"], ["redline", "Redline"], ["reel", "Ore Reels"]]:
		for q in deck.marks:
			if q[0] == m[0]:
				out.append({"p": at(f, q[1], q[2]) + Vector2(0, 2.0 * T), "kind": "service", "name": m[1], "minor": m[0] != "orbit"})
				break
	if g.bigjob.stage() == "go":
		var k := str(g.bigjob.st().way)
		out.append({"p": watch._at(Watch.SPOTS[k]) + Vector2(0, T), "kind": "service", "name": str(g.bigjob.WAYS[k].name), "minor": false})
	return out

func _place(kind: String, p: Vector2, k: int):
	if PLAYS.has(kind):
		var size: Vector2 = PLAYS[kind][1]
		var r := Rect2(p - size * 0.5, size)
		if kind == "orbit":
			r = r.merge(Rect2(p + CLOTH - Vector2(72, 33), Vector2(144, 66)))
		if kind != "reel" or not _taken(p):
			tables.append({"id": PLAYS[kind][0], "p": p, "r": r.grow(AROUND), "model": "vx_cas_reel_%d" % k if kind == "reel" else "vx_cas_" + kind})
	match kind:
		"orbit":
			for i in range(3):
				add_prop("vx_cas_orbit_%d" % i, p + Vector2((i - 1) * 54.0, 0), HALL_SLOT)
			solids.append(Rect2(p - Vector2(80, 58), Vector2(160, 116)))
			add_prop("vx_cas_cloth", p + CLOTH, HALL_SLOT, 0.0, Vector2(144, 60))
			add_prop("vx_cas_stool", p + MINE.orbit, HALL_SLOT)
			_person(p + CLOTH + Vector2(-88, -6), p + CLOTH, "barkeep", 5, false, 9)
			glow(p + CLOTH, 110.0, Color(1.0, 0.7, 0.34, 0.24))
			glow(p, 260.0, Color(1.0, 0.62, 0.22, 0.4))
			for i in range(18):
				var a := i * TAU / 18.0
				if i % 5 != 3 and (i < 2 or i > 7):          # your side of it is free
					_person(p + Vector2(cos(a) * 92.0, sin(a) * 74.0), p, ["coat", "jacket", "blazer", "pilot"][i % 4], i * 7, false)
		"redline", "dice", "bets":
			var size: Vector2 = {"redline": Vector2(94, 44), "dice": Vector2(120, 44), "bets": Vector2(74, 34)}[kind]
			add_prop("vx_cas_" + kind, p, HALL_SLOT, 0.0, size)
			glow(p, 80.0, Color(1.0, 0.7, 0.34, 0.22))
			_person(p + DEALER[kind], p + Vector2(0, 30), "barkeep", 3 + k, false, 9)
			var n := 0
			for s in SEATS[kind]:
				n += 1
				if kind == "redline":
					add_prop("vx_cas_stool", p + s, HALL_SLOT)
				if (hash([kind, k, n]) & 7) > 1 and s != MINE.get(PLAYS.get(kind, [""])[0]):
					_person(p + s, p, ["coat", "jacket", "bomber", "blazer", "puffer", "racer"][absi(hash([k, n])) % 6], 40 + k * 9 + n, kind == "redline")
		"reel":
			add_prop("vx_cas_reel_%d" % k, p, HALL_SLOT, 0.0, Vector2(30, 22))
			add_prop("vx_cas_stool", p + Vector2(0, 26), HALL_SLOT)
			glow(p + Vector2(0, 16), 40.0, Color([Color("#ff4a4a"), Color("#4a90ff"), Color("#3fe0c8")][k], 0.26))
			if _taken(p):
				_person(p + Vector2(0, 26), p, ["dockhand", "jacket", "hoodie", "engineer"][absi(hash(p)) % 4], absi(hash(p)) % 90, true)
		"house":
			add_prop("vx_decor_cards", p, HALL_SLOT, 0.0, Vector2(44, 18))
			glow(p, 80.0, Color(1.0, 0.72, 0.36, 0.3))
			var who: Dictionary = People.who(g.casino.HOST)
			folk.append({"p": p + Vector2(0, -20), "face": PI * 0.5, "who": Folk.make(str(who.folk), 21, 9), "sit": false, "deal": true})
			solids.append(Rect2(p - Vector2(8, 26), Vector2(16, 12)))
			add_prop("vx_cas_stool", p + Vector2(0, 24), HALL_SLOT)
			for s in [-1.0, 1.0]:
				_person(p + Vector2(46.0 * s, 10), p, "coat" if s < 0.0 else "officer", 61 + int(s), false)
		"cage":
			for i in range(2):
				add_prop("vx_cas_cage_%d" % i, p + Vector2((i - 0.5) * 90.0, 0), HALL_SLOT)
			solids.append(Rect2(p - Vector2(90, 24), Vector2(180, 44)))
			for s in [-40.0, 40.0]:
				_person(p + Vector2(s, -4), p + Vector2(s, 40), "clerk", int(s) + 50, false, 9)
		"column":
			add_prop("vx_cas_column", p, HALL_SLOT, 0.0, Vector2(28, 20))
		"lamp":
			add_prop("vx_cas_lamp", p, HALL_SLOT, 0.0, Vector2(12, 10))
			glow(p, 60.0, Color(1.0, 0.7, 0.34, 0.3))
		"rope":
			add_prop("vx_cas_rope", p, HALL_SLOT, 0.0, Vector2(70, 8))
		"plant":
			add_prop("vx_int_planter_big", p, HALL_SLOT, 0.0, Vector2(36, 20))
		"seats":
			add_prop("vx_ld_booth", p, HALL_SLOT, 0.0, Vector2(72, 44))

func _person(p: Vector2, to: Vector2, job: String, seed_: int, sit: bool, cloth := -1):
	folk.append({"p": p, "face": (to - p).angle(), "who": Folk.make(job, seed_, cloth), "sit": sit, "deal": cloth >= 0})
	solids.append(Rect2(p - Vector2(5, 4), Vector2(10, 8)))

## The table you stand at, if nothing else is nearer.
func update_near():
	super()
	if near != null:
		return
	near = watch.near() if watch != null else null
	if near != null:
		return
	var best := INF
	for q in tables:
		var d := (player.p as Vector2).distance_to(q.p)
		if (q.r as Rect2).has_point(player.p) and d < best and absf(floor_z(q.p) - floor_z(player.p)) < STEP:
			best = d
			near = {"kind": "tram", "p": q.p, "at": q, "play": q.id, "title": "BROADSIDE" if q.id == "broadside" else str(g.casino.GAMES[q.id].name).to_upper(),
				"what": "Play %s for the house's money" % People.short(g.casino.HOST) if q.id == "broadside" else str(g.casino.GAMES[q.id].what)}

func leave():
	watch.leaving()
	super()

func interact():
	if near is Dictionary and near.has("job"):
		watch.use(near)
		return
	if near is Dictionary and near.has("play"):
		if near.play == "broadside":
			open_modal(CardTable.Board.new(g, self, g.casino.HOST))
		else:
			play_at(near.at)
		return
	super()

## You sit down at the free place and play where you are: the table itself is the
## screen (casino/table.gd), the camera only comes nearer.
func play_at(q: Dictionary):
	var m = g.casino.screen(q.id)
	var was: Vector2 = player.p
	var level: float = FootZoom.level
	player.p = q.p + MINE[q.id]
	player.face = -PI * 0.5
	player.moving = false
	seated = q.id != "meteors"           # they throw standing up
	seat_z = 5.0
	at_table = m
	_swap_prop(q.p, q.model, q.model + "_mine")
	m.sit(self, q.p)
	open_modal(m)
	panel.visible = false
	m.closed.connect(func():
		seated = false
		at_table = null
		panel.visible = true
		gaze = null
		FootZoom.level = level
		player.p = was
		_swap_prop(q.p, q.model + "_mine", q.model))

## Does someone sit at this machine already?
func _taken(p: Vector2) -> bool:
	return (hash([p.x, p.y]) & 3) < 2

func _swap_prop(p: Vector2, from: String, to: String):
	for pr in props[fl]:
		if pr[1] == p and pr[0] == from:
			pr[0] = to

func _process(dt: float):
	super(dt)
	if star == null:
		return
	watch.step(dt)
	star.size = get_viewport_rect().size
	var m: ShaderMaterial = star.material
	var k: float = world.scale.x
	var c: Vector2 = world.get_global_transform_with_canvas() * (at(0, STAR.x, STAR.y) + Vector2((cam.x - STAR.x * T) * 0.3, 0.0))
	m.set_shader_parameter("centre", c)
	m.set_shader_parameter("radius", STAR_R * T * k)

func _draw_under():
	var gr = FLOORS[0].grid
	for y in range(gr.h):
		for x in range(gr.w):
			if gr.at(x, y) != Grid.VOID:
				under.draw_rect(Rect2(Vector2(x, y) * T - Vector2(0, gr.za[y * gr.w + x] * vox.view_tan), Vector2(T, T)), Color("#1b2038") if str(gr.model(x, y)) == Plans.MARBLE else Color("#430f16"))

func draw_more(v):
	if watch != null:
		watch.draw(v)
	if at_table != null:
		at_table.draw_things(v)
	for l in deck.lights:
		var p := at(0, l[0], l[1])
		if visible_at(p, float(l[3])):
			v.add_light(p, base_z(p) + float(l[2]), float(l[3]), Color(str(l[4])), float(l[5]))
	for i in range(folk.size()):
		var q: Dictionary = folk[i]
		if not visible_at(q.p, 60.0):
			continue
		var z := floor_z(q.p)
		if bool(q.sit):
			Folk.draw(v, q.who, q.p, float(q.face), z + 5.0, (q.p as Vector2).y + 0.6, 0.0, false, "", "sit")
		else:
			var what := "talk" if q.deal or Folk.dice(q.who, int(t / 7.0)) < 0.35 else "watch"
			Folk.draw(v, q.who, q.p, float(q.face), z, (q.p as Vector2).y + 0.1, 0.0, false, Folk.doing(q.who, what, t))
