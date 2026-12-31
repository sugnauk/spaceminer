extends RefCounted
## Explosions as real 3D models. Reached as g.blasts. Visual only.
##
##  * ships: kill() blows a ship up by its size, five levels from a fighter's
##    quick pop to a flagship's reactor going (LEVELS). Bigger ships burn
##    along the hull first, break into more pieces and drift for longer;
##  * pieces are cut from whatever model the ship has when it is first seen
##    (cut_up), so a redrawn hull needs nothing here. A flagship has its own
##    drawn pieces instead (<model>_brk_0..2) with the decks open inside;
##  * fire: voxel frames, lighting what is near them (KINDS): ball, pop
##    (needles of metal), nova (burning fingers) and ring (rolls out flat);
##  * shocks: a textured pressure wave on the flight plane (shaders/shock).
##    wave() adds one for this frame only, for effects that keep their own time.
## Everything here burns orange unless it is given a colour (Voxel.energy).
##
## Models: art/voxel/pipeline/wreckage.py. fire(), flame() and plate() only
## put a model, so the on-foot scenes (derelict.gd, surface.gd) use them too.

const FRAMES := 10
const FLAMES := 8
const PLATES := 4
const BALL := 34.5             # world radius of a fireball model at scale 1
## kind: [model, frames, world radius at scale 1, how far the middle sits up]
const KINDS := {"ball": ["vx_fx_blast_%d", FRAMES, BALL, BALL], "pop": ["vx_fx_pop_%d", 7, 27.0, 28.5],
	"nova": ["vx_fx_nova_%d", 10, 52.0, 54.0], "ring": ["vx_fx_ring_%d", 8, 82.0, 9.0],
	"dome": ["vx_fx_dome_%d", 8, 73.0, 0.0], "crown": ["vx_fx_crown_%d", 8, 86.0, 0.0]}     # art/energy.gd
const MAX := 36                # fires at once: past this the smallest makes room
const FIRE := Color(0, 0, 0, 1)  # a shock's own burning gas
const MAX_SHOCKS := 8
const MAX_RINGS := 3
const MAX_HULKS := 40          # pieces of ships at once
const BUSY := 5                # ships dying within a second: small ones go simply

## How each size of ship goes. Lengths are shares of the hull's own length.
##  hold: s the hull burns before it breaks, with `hits` blasts along it
##  parts, drift, push, spin: pieces, s they last, how hard they part and turn
##  fire: the main blast [kind, radius, s]; ring and shock: radius (0 none)
##  after: blasts that follow the main one; burst: each piece's own end
##  flames: fires on each torn end; pops: pieces keep blowing as they drift
const LEVELS := [
	{"hold": 0.0, "hits": 0, "parts": 2, "drift": 0.45, "push": 46.0, "spin": 6.0, "fire": ["pop", 0.95, 0.42], "ring": 0.0, "shock": 0.0,
		"after": 0, "burst": 0.26, "flames": 1, "flame": 0.3, "pops": false, "scraps": 7, "shake": 1.2},
	{"hold": 0.0, "hits": 0, "parts": 2, "drift": 1.0, "push": 34.0, "spin": 2.4, "fire": ["ball", 0.62, 0.75], "ring": 0.0, "shock": 1.5,
		"after": 2, "burst": 0.3, "flames": 1, "flame": 0.45, "pops": false, "scraps": 14, "shake": 2.2},
	{"hold": 0.4, "hits": 4, "parts": 2, "drift": 2.2, "push": 27.0, "spin": 0.8, "fire": ["ball", 0.6, 1.05], "ring": 0.0, "shock": 1.9,
		"after": 4, "burst": 0.28, "flames": 2, "flame": 0.6, "pops": true, "scraps": 22, "shake": 3.6},
	{"hold": 0.9, "hits": 8, "parts": 3, "drift": 3.6, "push": 23.0, "spin": 0.3, "fire": ["nova", 0.55, 1.5], "ring": 0.95, "shock": 1.8,
		"after": 5, "burst": 0.24, "flames": 3, "flame": 0.8, "pops": true, "scraps": 34, "shake": 5.5},
	{"hold": 1.5, "hits": 14, "parts": 3, "drift": 5.5, "push": 20.0, "spin": 0.15, "fire": ["nova", 0.62, 2.1], "ring": 1.15, "shock": 2.2,
		"after": 8, "burst": 0.23, "flames": 3, "flame": 1.0, "pops": true, "scraps": 46, "shake": 8.0},
]
const LEVEL_OF := {"small": 0, "light": 1, "medium": 2, "heavy": 3, "capital": 4}
const HULL_LEVEL := {"S": 1, "M": 2, "L": 3, "XL": 4, "X": 4}      # your own ship's class

const Packed := preload("res://src/art/packed_tex.gd")
const FStyle = preload("res://src/factions/faction_style.gd")
const Voxel = preload("res://src/art/voxel.gd")

var g
var live: Array = []           # {kind, p, v, r, z, a, t0, dur}
var hulks: Array = []          # pieces of ships: {name, whole, k, n, lv, p, home, v, push, a, av, z, vz, sc, tint, t0, split, end, pop, len}
var cues: Array = []           # blasts still to come: {at, p, v, do, ...} (_cue)
var pieces := {}               # model|parts -> names of its pieces ([] = none)
var deaths: Array = []         # times of the last kills (BUSY)
var warm_t := 0.0
var shocks: Array = []         # {p, r, t0, dur, seed}
var waves: Array = []          # {p, r, u, seed, col}: this frame's (wave)
var layer                      # Node2D the shocks draw on
var last_t := -1.0
var wi := -1                   # the planet these are at

func _init(game):
	g = game

func clear():
	live.clear()
	hulks.clear()
	cues.clear()
	deaths.clear()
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

## A fire of one of the KINDS at u (0 to 1) of its life, r world units at its
## widest. lift is the height of its middle.
static func burn(v, kind: String, p: Vector2, u: float, r: float, a := 0.0, lift := 0.0, order = null, tint := Color(0, 0, 0, 1)):
	var K: Array = KINDS[kind]
	var sc := r / float(K[2])
	v.put(str(K[0]) % clampi(int(u * int(K[1])), 0, int(K[1]) - 1), p, a, sc, tint, lift - float(K[3]) * sc, order)

static func fire(v, p: Vector2, u: float, r: float, a := 0.0, lift := 0.0, order = null):
	burn(v, "ball", p, u, r, a, lift, order)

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

## seated: it goes off against something, so it sorts by where it struck: the
## thing hides the half behind it. Otherwise it is over all it reaches.
## A fire r units in radius. True if it is drawn (else the caller falls back).
func add(p: Vector2, r: float, dur := 0.0, z := 0.0, kind := "ball", vel := Vector2.ZERO, seated := false) -> bool:
	if not ready():
		return false
	if live.size() >= MAX:
		var least := 0
		for i in range(live.size()):
			if float(live[i].r) < float(live[least].r):
				least = i
		if float(live[least].r) > r:
			return true          # lost among bigger ones
		live.remove_at(least)
	live.append({"kind": kind, "p": p, "v": vel, "r": r, "z": z, "a": randf() * TAU, "t0": float(g.time), "dur": dur if dur > 0.0 else 0.5 + r * 0.007, "seat": seated})
	return true

func shock(p: Vector2, r: float, dur := 0.9, col := FIRE):
	if not ready():
		return
	if shocks.size() >= MAX_SHOCKS:
		shocks.pop_front()
	shocks.append({"p": p, "r": r, "t0": float(g.time), "dur": dur, "seed": randf(), "col": col})

## A shock at u (0 to 1) of its life, for this frame only.
func wave(p: Vector2, r: float, u: float, col := FIRE, sd := 0.0):
	if waves.size() < 40 and g.drawer.visible(p, r):
		waves.append({"p": p, "r": r, "u": clampf(u, 0.0, 1.0), "seed": sd, "col": col})

## voxel_world.gd, before and after the frame's effects.
func begin_waves():
	waves.clear()

func end_waves():
	if layer != null:
		layer.visible = not shocks.is_empty() or not waves.is_empty()
		layer.queue_redraw()

## A warship s dies: the level for its size. False if this can't draw it.
func kill(s: Dictionary, vel := Vector2.ZERO) -> bool:
	if not ready() or s.has("hit_as"):
		return false               # a titan's parts have their own (galaxy/titans.gd)
	var m := _hull(s)
	if not g.vworld.layer.has_sprite(str(m[0])):
		return false
	var lv: int = LEVEL_OF.get(str(g.combat.SIZE.get(str(s.cls), "light")), 1)
	blow(str(m[0]), float(m[1]), lv, s.p, float(s.a), vel, Color(0, 0, 0, 1), -1.0, str(s.cls) != "pdturret")
	var torn: String = g.fwounds.torn(s) if g.get("fwounds") != null else ""
	if torn != "":
		for h in hulks:
			if h.home == s.p and float(h.t0) == float(g.time):
				h.whole = torn         # with the holes you shot in it
	return true

## Your own ship goes, at once: there is no time to watch it burn first.
func kill_player() -> bool:
	if not ready() or not g.vworld.has_hull():
		return false
	var lv: int = HULL_LEVEL.get(str(g.db.hull(int(g.S.hull_id)).cls), 1)
	blow(g.vworld.hull_name(), g.vworld.hull_scale(), lv, g.S.player, float(g.S.facing), g.S.velocity, g.vworld.paint_tint(), 0.0)
	return true

## The model a warship is drawn with, and its scale (combat_view.gd).
func _hull(s: Dictionary) -> Array:
	var v = g.vworld.layer
	if s.has("model") and v.has_sprite(str(s.model)):
		return [str(s.model), float(s.get("sc", 1.0))]
	var cs: Array = g.combat_view.crew_ship(v, s)
	if not cs.is_empty():
		return cs
	var nm: String = g.combat_view.styled(v, s)
	return [nm, 1.0] if nm != "" else g.combat_view.model(s)

## Blow up a hull model at level lv (LEVELS). hold: s it burns first (-1: the
## level's own).
func blow(name: String, sc: float, lv: int, p: Vector2, ang: float, vel: Vector2, tint: Color, hold := -1.0, breaks := true):
	var L: Dictionary = LEVELS[lv]
	var t: float = g.time
	deaths = deaths.filter(func(d): return absf(t - float(d)) < 1.0)
	deaths.append(t)
	if not g.drawer.visible(p, 700.0):
		return
	var few: bool = deaths.size() > BUSY and lv < 3
	var ln: float = g.vworld.layer.size_of(name).x * sc
	var wd: float = g.vworld.layer.size_of(name).y * sc
	var ax := Vector2.from_angle(ang)
	var v := vel * 0.35
	if hold < 0.0:
		hold = float(L.hold)
	if breaks:
		_break(name, sc, lv, p, ang, v, tint, hold)
	# fires break out along the hull, quicker and bigger as the end nears
	if hold > 0.0:
		var n: int = int(L.hits) / (2 if few else 1)
		for i in range(n):
			var u := float(i) / n
			var at := p + ax * randf_range(-0.42, 0.42) * ln + ax.orthogonal() * randf_range(-0.3, 0.3) * wd
			_cue({"do": "fire", "kind": "ball" if randf() < 0.6 else "pop", "at": t + hold * (1.0 - pow(1.0 - u, 1.6)), "p": at, "v": v,
				"r": ln * randf_range(0.06, 0.1) * (0.8 + 0.8 * u), "z": randf_range(8.0, 24.0), "dur": 0.0, "snd": -14.0})
	var t1 := t + hold
	_cue({"do": "main", "at": t1, "p": p, "v": v, "lv": lv, "len": ln, "few": few})
	for i in range(0 if few else int(L.after)):
		var at := p + ax * randf_range(-0.6, 0.6) * ln + ax.orthogonal() * randf_range(-0.8, 0.8) * wd
		_cue({"do": "fire", "kind": "ball", "at": t1 + randf_range(0.1, 0.35 + 0.15 * lv), "p": at, "v": v, "r": ln * randf_range(0.12, 0.24),
			"z": randf_range(4.0, 26.0), "dur": 0.0, "snd": -8.0})

func _cue(c: Dictionary):
	if cues.size() < 160:
		cues.append(c)

func _go(c: Dictionary):
	var p: Vector2 = c.p
	if str(c.do) == "fire":
		add(p, float(c.r), float(c.dur), float(c.z), str(c.kind), c.v)
		g.audio.play("explode", p, float(c.snd))
		return
	var lv := int(c.lv)
	var L: Dictionary = LEVELS[lv]
	var ln := float(c.len)
	var f: Array = L.fire
	add(p, ln * float(f[1]), float(f[2]), 14.0 + ln * 0.05, str(f[0]), c.v)
	if lv > 0:
		add(p, ln * float(f[1]) * 0.7, 0.35, 14.0, "pop", c.v)       # metal thrown clear of the fire
	if float(L.ring) > 0.0 and live.filter(func(b): return str(b.kind) == "ring").size() < MAX_RINGS:
		add(p, ln * float(L.ring), float(f[2]) * 0.62, 6.0, "ring", c.v)
	if float(L.shock) > 0.0 and not c.few:
		shock(p, ln * float(L.shock), 0.6 + 0.25 * lv)
	if lv == 4:
		shock(p, ln * 1.2, 1.0)
	scraps(p, ln * 0.3, int(L.scraps) / (2 if c.few else 1))
	for i in range(4 + lv * 4):
		g.part(p, Vector2.from_angle(randf() * TAU) * randf_range(120, 220 + ln * 2.0), randf_range(0.2, 0.5), Color("#ffd58a"), 2.0, 1)
	g.audio.play("ship_break" if lv > 0 else "explode", p, -7.0 + lv * 1.75 if lv > 0 else -5.0)
	if lv >= 3:
		g.audio.play("break_big", p, -4.0 + (lv - 3) * 3.0)
	g.shake(float(L.shake) * (1.0 if p.distance_to(g.S.player) < 500.0 + ln else 0.4))

func _break(name: String, sc: float, lv: int, p: Vector2, ang: float, v: Vector2, tint: Color, hold: float):
	var L: Dictionary = LEVELS[lv]
	var n := int(L.parts)
	var names := cut_up(name, n)
	if names.is_empty():
		return
	while hulks.size() + n > MAX_HULKS:      # the least of the pieces make room
		var least := 0
		for i in range(hulks.size()):
			if int(hulks[i].lv) < int(hulks[least].lv):
				least = i
		if int(hulks[least].lv) > lv:
			return
		hulks.remove_at(least)
	var ax := Vector2.from_angle(ang)
	for k in range(n):
		var off: float = float(g.vworld.layer.sprite(names[k]).get("off", 0.0)) * sc
		var way := 0.0 if n == 3 and k == 1 else (-1.0 if k == 0 else 1.0)
		var push := float(L.push)
		hulks.append({"name": names[k], "whole": name, "k": k, "n": n, "lv": lv, "p": p + ax * off, "home": p, "v": v,
			"push": ax * way * push * randf_range(0.8, 1.15) + ax.orthogonal() * randf_range(-0.4, 0.4) * push,
			"a": ang, "av": (way if way != 0.0 else randf_range(-0.5, 0.5)) * float(L.spin) * randf_range(0.7, 1.3) * (1.0 if randf() < 0.5 else -1.0),
			"z": 0.0, "vz": randf_range(-4.0, 6.0) * (1.0 + 0.5 * (4 - lv)), "sc": sc, "tint": tint, "t0": float(g.time), "split": hold,
			"end": hold + float(L.drift) * randf_range(0.85, 1.1) + k * 0.1 * lv, "pop": hold + randf_range(0.2, 0.6), "len": g.vworld.layer.size_of(name).x * sc})

# ------------------------------------------------- pieces of any hull

## The pieces of a hull model, stern to bow: its own drawn ones if it has
## them, else cut from its voxels and kept.
func cut_up(name: String, n: int) -> Array:
	var key := "%s|%d" % [name, n]
	if pieces.has(key):
		return pieces[key]
	var v = g.vworld.layer
	var out: Array = []
	if n == 3 and v.has_sprite(name + "_brk_0"):
		for k in range(3):
			out.append("%s_brk_%d" % [name, k])
	else:
		var s = v.sprite(name)
		var img: Image = cutting.img if cutting.get("key", "") == key else (Packed.pixels(s.tex) if s != null and s.get("volume_atlas", false) else null)
		if img != null and not img.is_empty():
			var made: Array
			if cutting.get("key", "") == key:
				while cutting.out.size() < n:
					slice_next(cutting)
				made = cutting.out
				cutting = {}
			else:
				made = slice(img, int(s.w), int(s.h), int(s.depth), n, hash(name))
			for k in range(n):
				var nm := "%s~%d_%d" % [name, n, k]
				v.sprites[nm] = {"tex": Packed.of(made[k].img, made[k].w, int(s.h), int(s.depth)), "w": made[k].w, "h": int(s.h), "depth": int(s.depth), "volume_atlas": true,
					"fine": float(s.get("fine", 1.0)), "anchors": {}, "off": (float(made[k].x) + float(made[k].w) * 0.5 - float(s.w) * 0.5) * v.VOXEL * float(s.get("fine", 1.0))}
				out.append(nm)
	pieces[key] = out
	return out

const M_HOT := 155        # palette materials (voxlib.py): fire_yellow, fire_deep, soot
const M_BURN := 157
const M_SOOT := 101

## Cut a volume atlas (shaders/voxel.gdshader: the data map, then one slice
## per layer) across the hull into n pieces with ragged ends that glow.
## Whole runs of texels are copied at a time, so even a battleship is quick.
static func slice(img: Image, w: int, h: int, depth: int, n: int, sd: int) -> Array:
	var c := start_slice(img, w, h, depth, n, sd)
	while c.out.size() < n:
		slice_next(c)
	return c.out

## The same in steps, so a hull can be cut a piece at a time while you fly
## (_warm): start_slice() works out the cuts, each slice_next() adds a piece
## to its `out`.
static func start_slice(img: Image, w: int, h: int, depth: int, n: int, sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var used := img.get_region(Rect2i(0, 0, w, h)).get_used_rect()
	const STEP := 2                # rows per tooth
	var rows := ceili(float(h) / STEP)
	var cuts: Array = []           # per cut, a column for every tooth
	for c in range(1, n):
		var mid := used.position.x + used.size.x * (float(c) / n + rng.randf_range(-0.04, 0.04))
		var amp := maxf(1.0, used.size.x * 0.045)
		var x := 0.0
		var line := PackedInt32Array()
		for r in range(rows):
			x = clampf(x + rng.randf_range(-1.0, 1.0) * amp, -amp, amp)
			line.append(clampi(roundi(mid + x), 1, w - 1))
		cuts.append(line)
	var glow: Array = []
	for m in [M_HOT, M_BURN, M_SOOT]:
		var gi := Image.create(img.get_width(), h, false, img.get_format())
		gi.fill(Color8(m, 0, 0, 255))
		glow.append(gi)
	return {"img": img, "w": w, "h": h, "depth": depth, "n": n, "rng": rng, "cuts": cuts, "glow": glow, "rows": rows, "out": []}

static func slice_next(c: Dictionary):
	const STEP := 2
	var img: Image = c.img
	var w: int = c.w
	var h: int = c.h
	var depth: int = c.depth
	var n: int = c.n
	var rng: RandomNumberGenerator = c.rng
	var cuts: Array = c.cuts
	var glow: Array = c.glow
	var rows: int = c.rows
	var out: Array = c.out
	for k in [out.size()]:
		var x0: int = 0 if k == 0 else Array(cuts[k - 1]).min()
		var x1: int = w if k == n - 1 else Array(cuts[k]).max()
		var pw := x1 - x0
		var o := Image.create(pw * (depth + 1), h, false, img.get_format())
		for r in range(rows):
			var y := r * STEP
			var hh := mini(STEP, h - y)
			var lo: int = 0 if k == 0 else cuts[k - 1][r]
			var hi: int = w if k == n - 1 else cuts[k][r]
			for z in range(depth + 1):
				var sx := w * z
				var dx := pw * z - x0
				o.blit_rect(img, Rect2i(sx + lo, y, hi - lo, hh), Vector2i(dx + lo, y))
				if z == 0:
					continue
				# the torn face: decks as dark lines, the rooms between burning
				var face := [glow[1], glow[1], glow[2]] if z % 5 == 0 else [glow[0 if rng.randf() < 0.3 else 1], glow[0], glow[2]]
				var at := 0
				for i in range(3):
					var wide: int = [1, 1, 2][i]
					if at + wide > (hi - lo) / 2:
						break
					if k > 0:
						o.blit_rect_mask(face[i], img, Rect2i(sx + lo + at, y, wide, hh), Vector2i(dx + lo + at, y))
					if k < n - 1:
						o.blit_rect_mask(face[i], img, Rect2i(sx + hi - at - wide, y, wide, hh), Vector2i(dx + hi - at - wide, y))
					at += wide
		out.append({"img": o, "w": pw, "x": x0})

var cutting := {}             # start_slice() of the hull _warm() is on, and its key

## Cut the hulls of ships that are here before they are needed, a piece at a time.
func _warm():
	if warm_t > float(g.time):
		return
	warm_t = float(g.time) + 0.15
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if s.has("hit_as") or str(s.cls) == "pdturret":
			continue
		var n: int = LEVELS[LEVEL_OF.get(str(g.combat.SIZE.get(str(s.cls), "light")), 1)].parts
		var nm := str(_hull(s)[0])
		var key := "%s|%d" % [nm, n]
		if not pieces.has(key):
			var v = g.vworld.layer
			var m = v.sprite(nm)
			if m == null or not m.get("volume_atlas", false) or n == 3 and v.has_sprite(nm + "_brk_0"):
				cut_up(nm, n)
				return
			if cutting.get("key", "") != key:
				var img: Image = Packed.pixels(m.tex)
				if img == null or img.is_empty():
					cut_up(nm, n)
					return
				cutting = start_slice(img, int(m.w), int(m.h), int(m.depth), n, hash(nm))
				cutting.key = key
			elif cutting.out.size() < n:
				slice_next(cutting)
			else:
				cut_up(nm, n)       # all cut: make them models
			return

## A broken ship is still drifting here (its wreck is drawn once it has gone).
func hulk_at(p: Vector2) -> bool:
	return hulks.any(func(h): return (h.home as Vector2).distance_squared_to(p) < 4.0)

## The torn ends of a piece, in world units.
func _ends(h: Dictionary) -> Array:
	var half: float = g.vworld.layer.size_of(str(h.name)).x * float(h.sc) * 0.46
	var ax := Vector2.from_angle(float(h.a)) * half
	return [h.p + ax] if int(h.k) == 0 else ([h.p - ax] if int(h.k) == int(h.n) - 1 else [h.p + ax, h.p - ax])

func _step():
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	live = live.filter(func(b): return t - float(b.t0) < float(b.dur) and t >= float(b.t0))
	shocks = shocks.filter(func(b): return t - float(b.t0) < float(b.dur) and t >= float(b.t0))
	for b in live:
		b.p += (b.v as Vector2) * dt
	if not cues.is_empty():
		var due: Array = []
		var later: Array = []
		for c in cues:
			c.p += (c.v as Vector2) * dt
			(due if float(c.at) <= t else later).append(c)
		cues = later
		for c in due:
			_go(c)
	_warm()
	if dt <= 0.0 or hulks.is_empty():
		return
	var keep: Array = []
	for h in hulks:
		var age := t - float(h.t0)
		var lv := int(h.lv)
		h.p += (h.v as Vector2) * dt
		if age >= float(h.split):
			h.p += (h.push as Vector2) * dt
			h.a = float(h.a) + float(h.av) * dt
			h.z = float(h.z) + float(h.vz) * dt
		var ends := _ends(h)
		if LEVELS[lv].pops and age >= float(h.pop):
			h.pop = age + randf_range(0.35, 0.9)
			var q: Vector2 = ends[randi() % ends.size()]
			add(q + Vector2.from_angle(randf() * TAU) * randf() * 14.0, float(h.len) * randf_range(0.05, 0.09), 0.0, 14.0 + float(h.z), "ball", h.v)
			g.audio.play("explode", q, -14.0)
		if age < float(h.end):
			keep.append(h)
			continue
		var r := float(h.len) * float(LEVELS[lv].burst)
		add(h.p, r, 0.3 + r * 0.016, 12.0 + float(h.z), "pop" if lv == 0 else "ball", h.v)
		if lv >= 2:
			add(ends[0], r * 0.65, 0.0, 12.0 + float(h.z), "ball", h.v)
		if lv >= 3:
			shock(h.p, r * 3.0)
		g.audio.play("explode", h.p, -14.0 + lv * 2.5)
		scraps(h.p, r * 0.6, 2 + lv * 4)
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
		var broke: bool = t - float(h.t0) >= float(h.split)
		if not broke:
			# still whole and heating up; the breaks glow through near the end
			var near := (t - float(h.t0)) / float(h.split)
			var hot := Voxel.engines(h.tint, Voxel.ENGINES_IDLE)
			hot.b = near * (0.22 + 0.12 * sin(t * 31.0))
			if near > 0.65:
				v.put(str(h.name), h.p, float(h.a), float(h.sc), hot, float(h.z))
			elif int(h.k) == 0:
				v.put(str(h.whole), h.home + (h.v as Vector2) * (t - float(h.t0)), float(h.a), float(h.sc), hot, float(h.z))
			continue
		v.put(str(h.name), h.p, float(h.a), float(h.sc), Voxel.engines(h.tint, Voxel.ENGINES_OFF), float(h.z))
		var L: Dictionary = LEVELS[int(h.lv)]
		var nf := int(L.flames)
		var gap: float = v.size_of(str(h.name)).y * float(h.sc) * 0.22
		var i := 0
		for q in _ends(h):
			i += 1
			if int(h.lv) >= 1:
				v.add_light(q, 30.0, float(h.len) * 0.45, Color(1.0, 0.5, 0.18), 1.3 + 0.4 * sin(t * 13.0 + i * 2.0 + int(h.k)))
			for n in range(nf):
				var o: Vector2 = Vector2.from_angle(float(h.a) + PI * 0.5) * (n - (nf - 1) * 0.5) * gap
				flame(v, q + o, t + n * 0.21 + i * 0.13, (0.75 + 0.25 * sin(t * 3.0 + n * 2.0)) * float(L.flame), n * 1.9, 3.0 + 1.7 * int(h.lv) + float(h.z), q.y + o.y + 14.0)
	for b in live:
		if not g.drawer.visible(b.p, float(b.r) * 2.0):
			continue
		var u := (t - float(b.t0)) / float(b.dur)
		burn(v, str(b.kind), b.p, u, float(b.r), float(b.a) + u * 0.5, float(b.z), b.p.y + (0.0 if b.seat else float(b.r) if str(b.kind) != "ring" else -float(b.r) * 0.3))
		if float(b.r) > 10.0 and str(b.kind) != "ring":
			v.add_light(b.p, float(b.z) + 12.0, float(b.r) * 4.0, Color(1.0, 0.7, 0.38), 2.2 * (1.0 - u))

# ---------------------------------------------------------------- shocks

## Additive quads on the flight plane; every one carries its age and seed in
## its colour.
func _draw_shocks():
	var t: float = g.time
	for s in shocks:
		quad(layer, s.p, float(s.r), clampf((t - float(s.t0)) / float(s.dur), 0.0, 1.0), float(s.seed), s.col)
	for s in waves:
		quad(layer, s.p, float(s.r), float(s.u), float(s.seed), s.col)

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

static func quad(ci: CanvasItem, p: Vector2, r: float, u: float, sd: float, col := FIRE):
	if _white == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(im)
	ci.draw_texture_rect(_white, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(u, sd, maxf(col.h, 0.004), minf(1.0, col.s * 1.5)) if col != FIRE else Color(u, sd, 0.0, 1.0))
