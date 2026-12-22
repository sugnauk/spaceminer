extends RefCounted
## Explosions as real 3D models. Reached as g.blasts. Visual only.
##
##  * fireballs: ten voxel frames (vx_fx_blast_0..9), from a white-hot ball
##    through burning rolls to drifting soot, lighting what is near them;
##  * broken ships: a flagship that dies comes apart into three pieces of its
##    own hull (<model>_brk_0..2), turning and drifting with their decks open
##    and burning, until each goes up in turn;
##  * shocks: a textured pressure wave on the flight plane (shaders/shock).
##
## Models: art/voxel/pipeline/wreckage.py. fire(), flame() and plate() only
## put a model, so the on-foot scenes (derelict.gd, surface.gd) use them too.

const FRAMES := 10
const FLAMES := 8
const PLATES := 4
const BALL := 34.5             # world radius of a fireball model at scale 1
const MAX := 28                # fireballs at once
const MAX_SHOCKS := 8
const HULK_T := 5.5            # s a broken ship drifts before its pieces go up

const FStyle = preload("res://src/factions/faction_style.gd")

var g
var live: Array = []           # {p, r, z, a, t0, dur}
var hulks: Array = []          # {name, k, p, v, a, av, z, vz, sc, t0, end, pop}
var shocks: Array = []         # {p, r, t0, dur, seed}
var layer                      # Node2D the shocks draw on
var last_t := -1.0
var wi := -1                   # the planet these are at

func _init(game):
	g = game

func clear():
	live.clear()
	hulks.clear()
	shocks.clear()
	last_t = -1.0

func attach(parent: Node):
	layer = Node2D.new()
	layer.visible = false
	layer.material = shock_material()
	layer.draw.connect(_draw_shocks)
	parent.add_child(layer)

func ready() -> bool:
	return g.vworld != null and not g.smoke and g.vworld.layer.has_sprite("vx_fx_blast_0")

# ---------------------------------------------------------------- one model

## A fireball at u (0 to 1) of its life, r world units at its widest. lift is
## the height of its middle.
static func fire(v, p: Vector2, u: float, r: float, a := 0.0, lift := 0.0, order = null):
	v.put("vx_fx_blast_%d" % clampi(int(u * FRAMES), 0, FRAMES - 1), p, a, r / BALL, Color(0, 0, 0, 1), lift - r, order)

## A deck fire, t seconds into its loop. sc 1 stands about 40 units tall.
static func flame(v, p: Vector2, t: float, sc := 1.0, a := 0.0, lift := 0.0, order = null):
	v.put("vx_fx_flame_%d" % posmod(int(t * 13.0), FLAMES), p, a, sc, Color(0, 0, 0, 1), lift, order)

## A torn piece of deck.
static func plate(v, k: int, p: Vector2, a: float, sc := 1.0, lift := 0.0, order = null):
	v.put("vx_fx_plate_%d" % posmod(k, PLATES), p, a, sc, Color(0, 0, 0, 1), lift, order)

## A spark off metal or a fire (hot), or off a shield or a circuit: a small
## glowing chip that flies up and burns out as k goes from 1 to 0.
static func spark(v, p: Vector2, k: float, col: Color, lift := 0.0):
	var up := sin(clampf(k, 0.0, 1.0) * PI) * 12.0
	v.put("vx_fx_spark" if col.r >= col.b else "vx_fx_spark_cold", p, k * 9.0 + p.x, 0.5 + 0.9 * clampf(k, 0.0, 1.0), Color(0, 0, 0, 1), lift + up, p.y + 8.0)

# ------------------------------------------------------------- in space

## A fireball r units wide. True if it is drawn (else the caller falls back).
func add(p: Vector2, r: float, dur := 0.0, z := 0.0) -> bool:
	if not ready():
		return false
	if live.size() >= MAX:
		live.pop_front()
	live.append({"p": p, "r": r, "z": z, "a": randf() * TAU, "t0": float(g.time), "dur": dur if dur > 0.0 else 0.5 + r * 0.007})
	return true

func shock(p: Vector2, r: float, dur := 0.9):
	if not ready():
		return
	if shocks.size() >= MAX_SHOCKS:
		shocks.pop_front()
	shocks.append({"p": p, "r": r, "t0": float(g.time), "dur": dur, "seed": randf()})

## A big ship s dies: its own hull in three pieces. False if its model has none.
func break_ship(s: Dictionary, vel := Vector2.ZERO) -> bool:
	if not ready() or str(s.cls) != "dreadnought" or s.has("model"):
		return false
	var name := FStyle.ship(str(s.fac), "dreadnought")
	var v = g.vworld.layer
	if not v.has_sprite(name + "_brk_0"):
		return false
	var sc := 1.0
	var ax := Vector2.from_angle(float(s.a))
	for k in range(3):
		var off: float = float(v.sprite("%s_brk_%d" % [name, k]).get("off", 0.0)) * sc
		var way := signf(off) if k != 1 else 0.0
		hulks.append({"name": "%s_brk_%d" % [name, k], "k": k, "p": (s.p as Vector2) + ax * off, "home": s.p,
			"v": vel * 0.3 + ax * way * randf_range(17.0, 24.0) + ax.orthogonal() * randf_range(-7.0, 7.0),
			"a": float(s.a), "av": (way if way != 0.0 else randf_range(-0.5, 0.5)) * randf_range(0.10, 0.2) * (1.0 if randf() < 0.5 else -1.0),
			"z": 0.0, "vz": randf_range(-4.0, 6.0), "sc": sc, "t0": float(g.time), "end": HULK_T + k * 0.55, "pop": randf_range(0.2, 0.6)})
	return true

## A broken ship is still drifting here (its wreck is drawn once it has gone).
func hulk_at(p: Vector2) -> bool:
	return hulks.any(func(h): return (h.home as Vector2).distance_squared_to(p) < 4.0)

## The torn ends of a piece, in world units.
func _ends(h: Dictionary) -> Array:
	var half: float = g.vworld.layer.size_of(str(h.name)).x * float(h.sc) * 0.46
	var ax := Vector2.from_angle(float(h.a)) * half
	return [h.p + ax] if int(h.k) == 0 else ([h.p - ax] if int(h.k) == 2 else [h.p + ax, h.p - ax])

func _step():
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	live = live.filter(func(b): return t - float(b.t0) < float(b.dur) and t >= float(b.t0))
	shocks = shocks.filter(func(b): return t - float(b.t0) < float(b.dur) and t >= float(b.t0))
	if dt <= 0.0 or hulks.is_empty():
		return
	var keep: Array = []
	for h in hulks:
		var age := t - float(h.t0)
		h.p += (h.v as Vector2) * dt
		h.a = float(h.a) + float(h.av) * dt
		h.z = float(h.z) + float(h.vz) * dt
		h.pop = float(h.pop) - dt
		var ends := _ends(h)
		if float(h.pop) <= 0.0:
			h.pop = randf_range(0.35, 0.9)
			var q: Vector2 = ends[randi() % ends.size()]
			add(q + Vector2.from_angle(randf() * TAU) * randf() * 14.0, randf_range(9.0, 20.0), 0.0, 24.0 + float(h.z))
			g.audio.play("explode", q, -14.0)
		if age < float(h.end):
			keep.append(h)
			continue
		add(h.p, 62.0, 1.3, 20.0 + float(h.z))
		add(ends[0], 40.0, 1.0, 20.0 + float(h.z))
		shock(h.p, 190.0)
		g.audio.play("explode", h.p, -4.0)
		scraps(h.p, 34.0, 18)
	hulks = keep

## Cubes of plating thrown out of a blast (voxel_world.gd's debris).
func scraps(p: Vector2, r: float, n: int):
	for i in range(n):
		var a := randf() * TAU
		var hot := randf() < 0.4
		g.vworld.add_debris({"p": p + Vector2.from_angle(a) * randf() * r * 0.6, "z": randf_range(4.0, 24.0), "v": Vector2.from_angle(a) * randf_range(30.0, 60.0 + r * 2.0),
			"vz": randf_range(-10.0, 60.0), "a": randf() * TAU, "av": randf_range(-14.0, 14.0), "m": 49 if hot else [5, 6, 7, 8, 9][randi() % 5], "tint": 0.0,
			"s": 1 + randi() % (3 if r > 20.0 else 2), "life": randf_range(0.8, 1.9), "max": 0.0, "ore": false, "hot": randf_range(0.2, 0.5) if hot else 0.0})

func draw_voxel(v):
	if int(g.S.current) != wi:
		wi = int(g.S.current)
		clear()
	_step()
	var t: float = g.time
	for h in hulks:
		if not g.drawer.visible(h.p, 220.0):
			continue
		v.put(str(h.name), h.p, float(h.a), float(h.sc), Color(0, 0, 0, 1), float(h.z))
		var i := 0
		for q in _ends(h):
			i += 1
			v.add_light(q, 30.0, 120.0, Color(1.0, 0.5, 0.18), 1.3 + 0.4 * sin(t * 13.0 + i * 2.0 + int(h.k)))
			for n in range(3):
				var o: Vector2 = Vector2.from_angle(float(h.a) + PI * 0.5) * (n - 1) * 24.0 * float(h.sc)
				flame(v, q + o, t + n * 0.21 + i * 0.13, (0.75 + 0.25 * sin(t * 3.0 + n * 2.0)) * float(h.sc), n * 1.9, 10.0 + float(h.z), q.y + o.y + 14.0)
	for b in live:
		if not g.drawer.visible(b.p, float(b.r) * 2.0):
			continue
		var u := (t - float(b.t0)) / float(b.dur)
		fire(v, b.p, u, float(b.r), float(b.a) + u * 0.5, float(b.z), (b.p as Vector2).y + float(b.r))
		if float(b.r) > 10.0:
			v.add_light(b.p, float(b.z) + 12.0, float(b.r) * 4.0, Color(1.0, 0.7, 0.38), 2.2 * (1.0 - u))
	if layer != null:
		layer.visible = not shocks.is_empty()
		layer.queue_redraw()

# ---------------------------------------------------------------- shocks

## Additive quads on the flight plane; every one carries its age and seed in
## its colour.
func _draw_shocks():
	var t: float = g.time
	for s in shocks:
		quad(layer, s.p, float(s.r), clampf((t - float(s.t0)) / float(s.dur), 0.0, 1.0), float(s.seed))

static var _mat: ShaderMaterial = null
static var _white: Texture2D = null
static func shock_material() -> ShaderMaterial:
	if _mat == null:
		var n := FastNoiseLite.new()
		n.seed = 7
		n.frequency = 0.035
		n.fractal_octaves = 4
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/shock.gdshader")
		_mat.set_shader_parameter("noise", ImageTexture.create_from_image(n.get_seamless_image(128, 128)))
	return _mat

static func quad(ci: CanvasItem, p: Vector2, r: float, u: float, sd: float):
	if _white == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(im)
	ci.draw_texture_rect(_white, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(u, sd, 0.0, 1.0))
