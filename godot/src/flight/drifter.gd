extends RefCounted
## The Chain in open space (g.drifter): a giant jellyfish made of a hundred small
## ones, curled round on itself, drifting past a planet for a while and then past
## another. It hunts nothing and no job is about it. You can fly over it, follow the
## lights that run down its body, and lie still beside it: its light fills your
## shields and energy, and once each time it leaves you a pearl.
##
## Only if you shoot it, and go on shooting (ANGER hits), does it draw its ring round
## you: galaxy/deep/chain.gd, in a place of its own. Round a ship too big
## to hold it sinks away instead. Whatever came of it, it is gone from there afterwards.
##
## Where it is follows from the planet and the clock (where()), so only little is
## saved. Store drifter: {met, gone (the stay it left early), gave (the stay it gave
## you a pearl in), won, calm (how often)}. Drawn by galaxy/deep/chain_body.gd.

const Body := preload("res://src/galaxy/deep/chain_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const STAY := 1800.0              # s of play it stays by one planet
const ODDS := 0.2                 # of it being by a planet
const SEE := 2300.0
const MEET := 1150.0
const SIZE := 0.60                # against the one you fight in: you see it from further off
const RX := 600.0
const RY := 640.0
const DEPTH := -95.0              # it hangs under the ships' plane
const NEAR := 230.0               # this near its body you are beside it
const STILL := 2.5
const REST := 7.0                 # s beside it until it leaves you a pearl
const ANGER := 6
const COL := Color("#c79aff")
const WAY := -1.0

var g
var store_key := "drifter"
var at := ""                      # the stay it is here for, "" if it isn't
var c := Vector2.ZERO
var t := 0.0
var a0 := 0.0
var line: Array = []
var hq := Vector3.ZERO
var face := Vector3(0, 1, 0)
var glow := {}
var lit := {}                     # `glow` as you see it
var soft: Array = []              # its body a moment ago
var hq_soft := Vector3.ZERO
var pose := {"reach": 1.1, "open": 0.45}
var vel := {}
var neck := {}
var face_mid := Vector3(0, 1, 0)
var run := 0.0                    # the light on its way down it
var still := 0.0
var rest := 0.0
var hits := 0
var hurt_t := 0.0                 # it draws in its threads
var sink := 0.0                   # 0 here .. 1 gone
var sinking := false
var off := INF                    # how far you are from its body

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"met": false, "gone": "", "gave": "", "won": 0, "calm": 0}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	at = ""
	line = []
	glow = {}
	lit = {}
	soft = []
	pose = {"reach": 1.1, "open": 0.45}
	vel = {}
	neck = {}
	still = 0.0
	rest = 0.0
	hits = 0
	hurt_t = 0.0
	sink = 0.0
	sinking = false
	off = INF

func here() -> bool:
	return at != ""

## {id, p} if it is by planet wi now, else {}.
func where(wi: int) -> Dictionary:
	if g.guided.active():
		return {}
	var slot := int(float(g.S.get("play_time", 0.0)) / STAY)
	var r := RandomNumberGenerator.new()
	r.seed = hash("chain%d:%d" % [wi, slot])
	if r.randf() >= ODDS:
		return {}
	var id := "%d:%d" % [wi, slot]
	if id == str(st().gone):
		return {}
	var p: Vector2 = g.mothers.clear_spot(wi, Vector2.from_angle(r.randf() * TAU) * r.randf_range(2100.0, 3000.0))
	for i in range(8):                          # not on top of the other animals (gentle.gd)
		if g.gentle.homes(wi).all(func(h): return h.k == "whale" or p.distance_to(h.p) > 1600.0):
			break
		p = g.mothers.clear_spot(wi, Vector2.from_angle(r.randf() * TAU) * r.randf_range(2100.0, 3000.0))
	return {"id": id, "p": p}

## For the maps: where it is, once you know of it.
func marks(wi: int) -> Array:
	if not bool(st().met):
		return []
	if here() and int(at.get_slice(":", 0)) == wi:
		return [] if sinking else [c]
	var w := where(wi)
	return [] if w.is_empty() else [w.p]

func come(id: String, p: Vector2):
	clear()
	at = id
	c = p
	a0 = float(hash(id) % 628) / 100.0
	face = Vector3(-cos(a0), -sin(a0), 0.22).normalized()
	face_mid = face
	_lay()
	hq_soft = hq

func _lay(dt := 0.0):
	var o := {"c": c, "rx": RX, "ry": RY, "a0": a0, "way": WAY, "gap": 1.05, "curl": 880.0, "t": t, "high": 34.0}
	line = Body.lie(o)
	var a := a0 - WAY * 0.16
	var from := c + Vector2(cos(a) * RX, sin(a) * RY)
	var inn := (c - from).normalized()
	hq = Vector3(from.x + inn.x * 210.0, from.y + inn.y * 210.0, 20.0)
	Body.lead(line, hq, face, SIZE, neck, dt)
	var down := Vector3(0, 0, DEPTH - 900.0 * sink * sink)
	hq += down
	for i in range(line.size()):
		line[i] = (line[i] as Vector3) + down

func step(dt: float):
	t += dt
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	if g.lightspeed.busy() or g.deep.inside():
		clear()
		return
	if here() and int(at.get_slice(":", 0)) != wi:
		clear()
	if not here():
		var w := where(wi)
		if not w.is_empty() and me.distance_to(w.p) < SEE:
			come(w.id, w.p)
		return
	if me.distance_to(c) > SEE * 1.3 or sink >= 1.0:       # (it doesn't go while you look)
		if sink >= 1.0:
			st().gone = at
		clear()
		return
	hurt_t = maxf(0.0, hurt_t - dt)
	if hurt_t <= 0.0:
		hits = 0
	if sinking:
		sink = minf(1.0, sink + dt / 5.0)
	a0 = wrapf(a0 + 0.028 * dt, 0.0, TAU)
	var look := me - Vector2(hq.x, hq.y)
	var inn := (c - Vector2(hq.x, hq.y)).normalized()
	var to := look.normalized() if look.length() < 700.0 and look.normalized().dot(inn) > 0.2 else inn
	face_mid = face_mid.slerp(Vector3(to.x, to.y, 0.22).normalized(), 1.0 - exp(-dt * 1.8)).normalized()
	face = face.slerp(face_mid, 1.0 - exp(-dt * 1.8)).normalized()
	_lay(dt)
	Body.trail(soft, line, dt)
	hq_soft = hq_soft.lerp(hq, 1.0 - exp(-dt * 3.0))
	Body.glide(pose, vel, "reach", 0.35 if hurt_t > 0.0 else 1.1, 3.0, dt)
	Body.glide(pose, vel, "open", 0.15 if hurt_t > 0.0 else 0.75 if rest > 0.0 else 0.45, 2.0, dt)
	off = _off(me)
	_lights(dt)
	Body.kindle(lit, glow, dt)
	_beside(dt, me)
	if not bool(st().met) and me.distance_to(c) < MEET:
		st().met = true
		g.notify("The Chain: a hundred jellyfish on one body. It hurts nobody who leaves it alone. Lie still beside it", COL)
		g.audio.play("warp", Vector2.ZERO, -8.0, 0.5)

func _off(p: Vector2) -> float:
	var best := INF
	for i in range(0, line.size() - 4, 4):
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, _flat(line[i]), _flat(line[i + 4])).distance_squared_to(p))
	return sqrt(best)

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y)

func _lights(dt: float):
	for k in glow.keys():
		glow[k] = float(glow[k]) - dt * 1.1
		if float(glow[k]) <= 0.0:
			glow.erase(k)
	if hurt_t > 0.0 or sinking:
		return
	run += dt * (0.34 if rest > 0.0 else 0.14)
	if run > 1.25:
		run = 0.0
	if run <= 1.0:
		glow[int(run * (Body.BELLS - 1))] = 1.0

## You lie still by it, and it gives you some of its light.
func _beside(dt: float, me: Vector2):
	var pace: float = (g.S.velocity as Vector2).length()
	still = still + dt if pace < 45.0 else 0.0
	if still < STILL or off > NEAR and me.distance_to(c) > RX * 0.8 or sinking or hurt_t > 0.0 or g.pilot.engaged():
		rest = 0.0
		return
	rest += dt
	g.S.energy = minf(float(g.ship.st.capacitor), float(g.S.energy) + float(g.ship.st.capacitor) * 0.10 * dt)
	var sh: Dictionary = g.pilot.st()
	for k in ["sh_f", "sh_r"]:
		sh[k] = minf(g.pilot.shield_max(), float(sh.get(k, 0.0)) + g.pilot.shield_max() * 0.06 * dt)
	if rest > REST and str(st().gave) != at:
		st().gave = at
		var b := nearest_bell(me)
		glow[b] = 1.0
		drop(_flat(Body.bell(line, b, WAY, SIZE)), 1)
		g.notify("The Chain has let go of a pearl for you", COL)
		g.audio.play("loot_2", Vector2.ZERO)

func nearest_bell(p: Vector2) -> int:
	var best := 0
	for i in range(Body.BELLS):
		if _flat(Body.bell(line, i, WAY, SIZE)).distance_to(p) < _flat(Body.bell(line, best, WAY, SIZE)).distance_to(p):
			best = i
	return best

## Pearls that drift to you (odd_rocks.gd picks them up).
func drop(p: Vector2, n: int):
	for i in range(n):
		g.odd.loose.append({"k": "chainpearl", "p": p, "v": (g.S.player - p).normalized().rotated((i - (n - 1) * 0.5) * 0.5) * 130.0, "t": g.odd.GONE, "wi": int(g.S.current)})

# --------------------------------------------------------------- if you shoot it

## Your trigger is for it: what your pointer, or else your nose, is on. Never in a fight.
func takes() -> bool:
	if not here() or sinking or not g.dogfight.trigger_held or g.pilot.engaged():
		return false
	var me: Vector2 = g.S.player
	if g.dogfight.face_at != null:
		return me.distance_to(g.dogfight.face_at) < 700.0 and _off(g.dogfight.face_at) < 85.0
	return off < 420.0 and _off(me + Vector2.from_angle(float(g.S.facing)) * minf(off, 420.0)) < 70.0

## A shot of yours from a to b: does it meet it? (dogfight.gd)
func struck(a: Vector2, b: Vector2, _dmg: float) -> bool:
	if not here() or sinking or g.pilot.engaged() or off > 1100.0:
		return false
	var on := false
	for i in range(0, line.size() - 4, 4):
		var q := Geometry2D.get_closest_points_between_segments(a, b, _flat(line[i]), _flat(line[i + 4]))
		if q[0].distance_to(q[1]) < 30.0:
			on = true
			break
	on = on or Geometry2D.get_closest_point_to_segment(_flat(hq - face * 80.0), a, b).distance_to(_flat(hq - face * 80.0)) < 95.0
	if on:
		_hit()
	return on

func _hit():
	hits += 1
	hurt_t = 5.0
	rest = 0.0
	for i in range(Body.BELLS):
		glow[i] = maxf(float(glow.get(i, 0.0)), 0.8)
	if hits == 1:
		g.notify("The Chain felt that. Leave it be, or it will close its ring on you", Color("#ff8ac8"))
		g.audio.play("warp", Vector2.ZERO, -4.0, 0.4)
	if hits < ANGER:
		return
	if str(g.db.hull(int(g.S.hull_id)).cls) != g.deep.CLS:
		sinking = true
		g.notify("Your ship is too big for it to hold. The Chain sinks away", COL)
		return
	var id := at
	g.deep.enter("chain", {"tier": 2 + int(st().won), "on_end": func(how: String): came_out(how, id)})

func came_out(how: String, id: String):
	st().gone = id
	clear()
	match how:
		"won":
			st().won = int(st().won) + 1
			drop(g.S.player + Vector2(0, -150), 3)
			g.notify("The Chain is in pieces, and every piece is alive. They have left you their pearls", COL)
		"calm":
			st().calm = int(st().calm) + 1
			drop(g.S.player + Vector2(0, -150), 1)
			g.notify("The Chain has let you go, and it has left you something", COL)
		_:
			g.notify("The Chain has gone on its way", COL)

# --------------------------------------------------------------------- drawing

## How it lies now, for Body.draw().
func look() -> Dictionary:
	var bright := {}
	for i in range(0, Body.BELLS, 4):
		bright[i] = true
	return {"line": line, "way": WAY, "scale": SIZE, "t": t, "reach": pose.reach, "glow": lit, "soft": soft, "bright": bright,
		"head": {"p": hq, "face": face, "open": pose.open, "drag": ((hq_soft - hq) * 0.6).limit_length(70.0), "sq": 0.6 * sin(t * 1.8)}}

func draw_voxel(v):
	if not here() or line.is_empty() or not g.drawer.visible(c, 1500.0):
		return
	var see := func(p: Vector3) -> bool: return g.drawer.visible(Vector2(p.x, p.y - p.z * 0.8), 170.0)
	var q := look()
	q.see = see
	q.head_off = not see.call(hq) and not see.call(hq - face * 150.0)
	Body.draw(v, q)
	var k := 1.0 - sink
	v.add_light(_flat(hq + face * 30.0), hq.z + 40.0, 260.0, Body.PINK, 0.9 * k)
	for i in range(4):
		var b := Body.bell(line, 6 + i * 8, WAY, SIZE)
		v.add_light(_flat(b), b.z + 60.0, 260.0, Body.VIOLET, 0.7 * k)
